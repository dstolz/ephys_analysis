# EphysDataset

`EphysDataset` ([source](../pipeline/@EphysDataset/EphysDataset.m)) is a `handle`
class that represents **one recording**: one folder of data recorded
contiguously. It is the core of the pipeline. The project, pipeline, tracker
and GUI classes all act on recordings through it.

The dataset knows nothing about any acquisition system. Reading goes through a
`Reader` ([`EphysReader`](#acquisition-readers)): `IntanReader` for Intan RHD
recordings, `OpenEphysReader` for Open Ephys GUI sessions (Binary, Open Ephys
and NWB formats), `TDTReader` for TDT Synapse / OpenEx blocks, `BinaryReader`
for the universal `recording.json` format, or a reader you register.
Everything above that layer (artifacts, spike detection, derived signals,
sorting, manifests, exports) works on the same in-memory schema.

An `EphysDataset` can:

- find the reader that claims the folder and inventory its files;
- parse header metadata cheaply (no amplifier data read);
- read amplifier data, digital-input events and (optionally) board ADC / aux
  input into memory;
- stream the recording one bounded chunk at a time (for `.bin` writing, artifact
  screening and plotting) so peak memory does not scale with recording length;
- filter, screen for artifacts, and erase them (Gaussian noise by default,
  or zeros);
- detect spikes by voltage thresholding, with waveforms;
- write a Kilosort4 `.bin` file (streaming or in-memory);
- launch Kilosort4 on that `.bin` (`runKilosort`);
- keep track of the sorted output (Kilosort4 / phy) that belongs to it and read
  the sorted units through one loader (`readSortedUnits`);
- derive LFP / MUA / spike-band signals and save them to `.mat` (the
  `intan2matlab` processing);
- detect spikes by threshold into a `.mat` (`spikesToMat`; the sorted units
  stay in the sorting folder);
- export an NWB 2 file (`exportNWB`);
- hold an associated Epsych2 behavior session (`BehaviorFile`, `readBehavior`);
- keep a JSON manifest of its state in the recording folder.

The source recording files are **never modified**. Every write goes to a new
file: `.bin`, JSON sidecar, manifest, Kilosort4 run folder, or `.mat`.

The diagram shows how one dataset ties its files together. It reads the
recording folder through its reader, keeps its state in the manifest, points
to associated files by path, and writes everything else to the output folder.
File names leave out the `<Name>` prefix, and each output names the method
that writes it.

```mermaid
flowchart TB
    subgraph REC["Recording folder (Folder)"]
        RAW[("source files, never modified<br/>*.rhd · info.rhd + *.dat<br/>Open Ephys session<br/>TDT block (*.tsq + *.tev, *.sev)<br/>recording.json + data file")]
        MAN[("_manifest.json<br/>saved state")]
    end

    subgraph ASSOC["Associated files (anywhere)"]
        direction TB
        PRB[("probe .json<br/>ProbeFile")]
        SES[("Epsych2 session .mat<br/>BehaviorFile")]
        PHY[("sorted output<br/>SortingDir")]
    end

    RD["EphysReader<br/>IntanReader / OpenEphysReader / TDTReader / BinaryReader"]

    subgraph DS["EphysDataset (one recording)"]
        ID["Identity<br/>Folder · Name · Files · Reader"]
        META["Metadata (refreshMetadata)<br/>RecordingFormat · Fs · NumChannels<br/>ChannelNames · DigInNames<br/>Duration · PerFile"]
        CONF["Configuration<br/>ProbeFile · ExcludeChannels · Tags · ReferenceExclude<br/>ManualArtifacts · ArtifactConfig<br/>TrialConfig · TrialPairing<br/>SortingDir · BehaviorFile"]
    end

    subgraph OUT["Output folder (Folder, OutputDir or OutputRoot/Name)"]
        direction TB
        BIN[(".bin + .json<br/>toBin")]
        KS[("kilosort4/<br/>runKilosort")]
        EXT[("_extract_TYPE.mat<br/>toMat")]
        SPK[("_spikes.mat<br/>spikesToMat")]
        BEHM[("_behavior.mat<br/>behaviorToMat")]
        EXP[(".nwb<br/>exportNWB")]
        EVC[("_events.mat<br/>digitalEvents")]
    end

    RAW --> RD
    RD -- "readData · streamPlan · readChunkUV" --> DS
    MAN <-->|"applyManifest / writeManifest"| DS
    ASSOC -. by path .-> CONF
    DS -- writes --> OUT
```

The sorted units are read (`readSortedUnits`) from `SortingDir` when it is
set, else from the Kilosort4 output under `kilosort4/`; see
[Sorted output](#sorted-output).

---

## Acquisition readers

`EphysReader` ([source](../pipeline/@EphysReader/EphysReader.m)) is the abstract
contract between an acquisition system and the pipeline. A reader knows one
on-disk format and answers five questions:

| Method | Returns |
| --- | --- |
| `discoverFiles()` | which files in `Folder` make up the recording (`Files`, `NumFiles`, `RecordingFormat`) |
| `refreshMetadata()` | header-only metadata: `Fs`, `NumChannels`, `ChannelNames`, `NativeNames`, `ChannelNumbers`, `DigInNames`, `DigInNativeNames`, `Duration`, `AcqDate`, `PerFile`, `Gaps` |
| `streamPlan(Files=, MaxChunkSamples=)` | how to read the recording one bounded chunk at a time (`kind`, `name`, `file`, `sampleOffset`, `nSamples`) |
| `readChunkUV(chunk)` | one chunk as `[nSamples x nChan]` double **microvolts** |
| `readData(...)` | the whole recording as the universal data struct below |

Optional: `readWindowUV(sampleOffset, nSamp)` with `supportsRandomAccess()`
true (bounded random access, used to carry context across chunks),
and `readDigitalEvents(ProgressFcn=)` (the digital lines without the amplifier
data; the default reads the recording keeping one channel). `IntanReader`,
`BinaryReader`, `OpenEphysReader` and `TDTReader` override it and decode only
the digital inputs, in bounded pieces: an Intan traditional file's digital
words, block by block; a split recording's `digitalin.dat` or per-line files,
window by window; a binary recording's `dig_in_file`, window by window; the
Open Ephys event files; a TDT block's epoc stores, from the `.tsq` alone.
Static: `claims(folder)`, `findRecordingFolders(root, recursive,
options, files)` (`files` is the dir struct of every file under `root`, from
one `listTree(root, recursive)` walk shared by all readers; a reader picks its
own with `matchFiles(files, patterns)` and, called alone, walks the tree
itself), and the helpers `EphysReader.highRuns` / `joinRuns` (a line's high
runs, block by block, joined across the block boundaries), `wordBit` (one line
of 16-bit digital words) and `planWindows` (a stream plan's sample windows).

**Registry.** `EphysReader.forFolder(folder, Options=)` asks each class in
`EphysReader.readerClasses()` whether it claims the folder and builds the
first that does as `Reader(folder, options)`;
`EphysReader.register("MyReader")` adds a class;
`EphysReader.findAllRecordingFolders(root, recursive, Options=)` is what
`EphysProject.discover` and `DatasetTracker` use.

**Reader options.** `options` is the pipeline config's
[`Acquisition` section](EphysPipeline.md#acquisition); each reader reads its
own sub-struct (`options.OpenEphys`, `options.TDT`) and ignores the rest.
Intan and binary recordings need none.

| Reader | `RecordingFormat` | Claims a folder with |
| --- | --- | --- |
| [`IntanReader`](../pipeline/@IntanReader/IntanReader.m) | `"traditional"`, `"one-file-per-signal"`, `"one-file-per-channel"` | `*.rhd` (see [layouts](#supported-recording-layouts)) |
| [`BinaryReader`](../pipeline/@BinaryReader/BinaryReader.m) | `"binary"` | `recording.json` next to a flat channel-major binary ([format](file-formats.md#universal-recording-format-recordingjson)). Any other system can be brought in by converting to this; `BinaryReader.writeDescriptor(folder, spec)` writes the descriptor |
| [`OpenEphysReader`](../pipeline/@OpenEphysReader/OpenEphysReader.m) | `"openephys-binary"`, `"openephys-legacy"`, `"openephys-nwb"` | a `Record Node <id>` folder with data in one of the Open Ephys GUI's record engines, or an `openephys-part.json` part folder (see [Open Ephys sessions](#open-ephys-sessions)) |
| [`TDTReader`](../pipeline/@TDTReader/TDTReader.m) | `"tdt"` | one `*.tsq` file (a TDT block), or `*.sev` files without one (see [TDT Synapse blocks](#tdt-synapse-blocks)) |

**Universal data struct** (what `readData` returns for every reader):
`amplifier` `[nSamples x nChan]` microvolts (double or single); `Fs`; `t`
(`(row-1)/Fs`); `channelNames`; `nativeNames`; `channelOrder`; `events`
(one field per digital-input line, `[k x 2]` `[t_on t_off]` seconds with
`t = row/Fs`, both ends high rows: `t_on` the first high row, `t_off` the
last, so a pulse of *n* rows lasts *n*/`Fs`); `digInNames`; `digInNativeNames`; `boardADC`; `aux`; `auxFs`;
`files`; `fileSampleCounts`; `units` (`"microvolts"`); `source`. A reader
keys `events` by each line's **native** name (`DIGITAL_IN_04`, `TTL4`);
[`EphysDataset.readData`](#reading-data) renames them (see
[Digital-line names](#digital-line-names)).

**Channel numbers.** `ChannelNumbers` holds the 0-based hardware number of each
amplifier channel. Intan: the trailing
digits of the native name (`A-012` is 12); Open Ephys: `CH13` is 12 (else the
trailing digits); TDT: the stream's channel `k` (`Ch13`) is `k-1` (12);
`recording.json`: its `channel_numbers`, else `0..n-1`. They
are unique: when the names do not give distinct numbers (a two-port Intan
recording with `A-000` and `B-000`), every channel is numbered by its position
`0..n-1` and `EphysReader:ChannelNumbersNotUnique` warns. A probe's `chanMap`
values are `.bin` rows (positions), for sorting and every probe display
alike. For a full recording these equal the hardware numbers. A recording
with channels disabled at acquisition has its probe sites matched to its
rows by hardware number, the sites not recorded left out
(`recordedProbe`, under [Probe layout](#probe-layout)). The numbers are
reported with the sorted units (`channelNumber`) and written to the manifest
(`metadata.channel_numbers`).

The dataset's `readData`, `streamPlan`, `readChunkUV`, `readWindowUV`,
`supportsRandomAccess`, `refreshMetadata`, `discoverFiles` and `detectFormat`
delegate to the reader; `ds.Reader` exposes it. The manifest records
`reader` (`"intan"`, `"binary"`, `"openephys"` or `"tdt"`).

---

## Supported recording layouts

`EphysDataset.detectFormat(folder)` asks the registry for the reader that claims
the folder and returns its format. `IntanReader` checks for these files, **in
this order**; the first match wins.

| `RecordingFormat` | Detected when the folder contains | Amplifier data on disk |
| --- | --- | --- |
| `"one-file-per-signal"` | `amplifier.dat` | `info.rhd` header + `amplifier.dat`, int16, `[nChan x nSamp]` with channel varying fastest |
| `"one-file-per-channel"` | any `amp-*.dat` | `info.rhd` header + one int16 file per channel, `amp-<native name>.dat` |
| `"traditional"` | any `*.rhd` | one or more `*.rhd` files with embedded data blocks |
| `"binary"` (`BinaryReader`) | `recording.json` | one flat channel-major file, any of int16 / uint16 / int32 / single / double, with `gain_to_uV` and `offset` from the descriptor |
| `"unknown"` | none of the above | none |

For the two split layouts, `Files` is set to `"info.rhd"`, `NumFiles` is `1`,
and the sample count comes from the `.dat` file size (see `splitLayout`).

A folder with `recording-stitch.json` is a dataset
[stitched](EphysPipeline.md#stitching-recordings) from several `"traditional"`
recordings: it holds no `*.rhd` file, and `Files` point at theirs
(`../<recording>/<file>.rhd`). The rows run on from one recording to the next;
the time between them is in `Gaps` and `Stitch`. RHX's notch filter
(`IntanReader`) starts afresh at each recording, and a digital line high on
both sides of a join gives two events.

### Scaling to microvolts

| Layout | Conversion used |
| --- | --- |
| traditional | µV = 0.195 × (uint16 − 32768), with the same values whether a whole file is read (`read_Intan_RHD2000_file_modified`) or a chunk or window straight from the data blocks (`readChunkUV`, `readWindowUV`, through `IntanReader.sliceDataBlocks`) |
| split (`*.dat`) | µV = 0.195 × int16 (no 32768 offset) |

Split-layout auxiliary signals (`readSplitAll`, one-file-per-signal only):

| Signal | File | Conversion |
| --- | --- | --- |
| board ADC | `analogin.dat` (uint16) | board mode 1: 152.59e-6 × (raw − 32768) V; mode 13: 312.5e-6 × (raw − 32768) V; otherwise 50.354e-6 × raw V |
| aux input | `auxiliary.dat` (uint16) | 37.4e-6 × raw V. The inputs are sampled at `Fs/4`; RHX writes the file at the full rate, each value held for 4 samples, and older writers at `Fs/4`, so `auxFs` is `Fs` when the file has as many samples as the amplifier data (within 4), else `Fs/4`. The samples are returned as stored |
| digital in | `digitalin.dat` (uint16, packed bits) | bit `native_order` of each enabled line |

For one-file-per-channel recordings, each digital input is read from
`board-<native name>.dat` (RHX: `board-DIGITAL-IN-01.dat`), else
`board-DIN-<native_order, 2 digits>.dat` (the older RHD2000 Interface). A line
with neither file is left out with the warning
`IntanReader:splitDigitalEvents:NoDigitalFile`, which a one-file-per-signal
recording without `digitalin.dat` gives too. Board ADC and aux are **not** read
for the one-file-per-channel layout (returned as `[]`).

### Open Ephys sessions

`OpenEphysReader` reads a session folder written by the
[Open Ephys GUI](https://open-ephys.github.io/gui-docs/) (0.6 and later, and
the older Open Ephys format of GUI 0.4 / 0.5) in each of its record engines:

| `RecordingFormat` | GUI record engine | Inside `Record Node <id>/` |
| --- | --- | --- |
| `"openephys-binary"` | Binary (the GUI default) | `experiment<E>/recording<R>/structure.oebin`, `continuous/<stream>/continuous.dat` (int16, channels interleaved) + `sample_numbers.npy`, `events/<stream>/TTL/states.npy` + `sample_numbers.npy` + `full_words.npy`, `sync_messages.txt` |
| `"openephys-legacy"` | Open Ephys format | one `<proc>_<stream>_<channel>[_<E>].continuous` per channel (1024-byte text header, then 2070-byte records of 1024 big-endian int16), `<proc>_<stream>[_<E>].events` (GUI 0.4 / 0.5: `<proc>_<channel>.continuous` and `all_channels.events`), `messages[_<E>].events` |
| `"openephys-nwb"` | NWB 2 (plugin) | `experiment<E>.nwb`: the stream's `ElectricalSeries` under `/acquisition`, its `.TTL` series and `sync_messages` |

The **session folder** is the folder the GUI creates for each recording
session: named from the prepend text, the start time and the append text
(`SUBJ01_2026-09-17_10-30-00`, or `SUBJ-ID-1219_2026-07-07_16-35-39_active`),
holding one `Record Node <id>` folder per Record Node. It is the dataset; the
Record Node, experiment and recording folders never are. A folder holding the
node's files directly (GUI 0.4, or a Record Node folder copied on its own) is
read too. [`OpenEphysReader.DefaultNamePattern`](../pipeline/@OpenEphysReader/OpenEphysReader.m),
`"{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*"`, matches these names.

**Several recordings.** The GUI starts a new *recording* each time recording
is stopped and restarted, and a new *experiment* each time acquisition is.
`Acquisition.OpenEphys.Recordings` decides what a dataset is:

| Mode | A session with several recordings is |
| --- | --- |
| `"concatenate"` (default) | one dataset: its recordings in (experiment, recording) order, joined end to end. `OpenEphysReader:Concatenated` warns at each boundary with the wall-clock time that is not in the data |
| `"separate"` | one dataset per recording, each in a **part folder** inside the session folder (`openephys-part.json`, created by the scan; see [file-formats](file-formats.md#open-ephys-part-folders)), named from the session folder with its GUI timestamp replaced by the recording's own start (`SUBJ01_2026-09-17_10-47-12`); without a timestamp, or for two recordings starting in the same second, `<name>_exp<E>_rec<R>`. A part folder keeps the Record Node it was made for: when `RecordNode` later chooses another, its recordings get part folders of their own, ending in `_node<id>` (warning `OpenEphysReader:PartOfOtherNode`). A session with one recording stays one dataset |
| `"single"` | refused: `refreshMetadata` throws `OpenEphysReader:MultipleRecordings` naming the recordings (a scan reports it per dataset) |

A part folder's `Files` start with `..` (the session's files). Two parts
started in the same minute share a unit-label identity, which
`EphysProject.unitIdentities` reports as a collision; use `"concatenate"` for
those. In `"separate"` mode the session's Epsych2 file is in the session
folder, not the part folder, so the behavior step finds it through
`Behavior.SearchDirs` by start time.

**Record node and stream.** `Acquisition.OpenEphys.RecordNode` picks a Record
Node by id; blank reads the only one, or the lowest id with a warning
(`OpenEphysReader:SeveralNodes`). `Acquisition.OpenEphys.Stream` picks a
continuous stream by name (`Rhythm Data`) or folder name; blank reads the
stream with the most headstage channels (`OpenEphysReader:SeveralStreams`
when more than one has any).

**TTL lines on another stream.** `Acquisition.OpenEphys.EventStream` (Binary
only) names the stream whose TTL events are read as the digital lines, by
its folder name (`NI-DAQmx-103.PXIe-6341`), its stream name or the part of
the folder name after the processor (`PXIe-6341`), case ignored. Neuropixels
data often has its TTLs on an NI-DAQ stream, not on the probe's: by default
only the selected stream's own TTL folders are read, and TTL folders of
another source processor are listed in the warning
`OpenEphysReader:TTLOtherStream` (so zero lines is no longer silent). With
`EventStream` the events' sample numbers, which count that stream's own
clock, are replaced by the continuous stream's sample numbers at the events'
`timestamps.npy` times: each event goes to the stored sample whose own time in
the continuous stream's `timestamps.npy` is nearest. The stream's measured
rate, which differs a little from the nominal one, and dropped samples are so
followed through the whole recording. Both streams must be synchronized in the
GUI so that the timestamps share a zero. An unknown name throws
`OpenEphysReader:NoEventStream`; a missing `timestamps.npy`, or a continuous
stream that was never synchronized (its timestamps do not advance), throws
`OpenEphysReader:EventTimestamps`. A TTL folder without `states.npy` or
`sample_numbers.npy` (an incomplete copy, or a session of a GUI before 0.6)
gives no lines and warns `OpenEphysReader:MissingTTL`.

**Recordings of one dataset.** Each recording's own `structure.oebin` is
parsed. Recordings joined into one dataset must have the selected stream with
the same sample rate and channels (names, types, `bit_volts`):
`OpenEphysReader:RecordingsDiffer` otherwise, naming what differs (`"separate"`
reads each recording with its own layout). `Gaps` lists the dropped samples
inside a recording and the wall-clock time between recordings, in samples.

**Channels.** The stream's headstage channels (`CH1..`) are the amplifier
channels, in microvolts (int16 × `bit_volts`, 0.195 for Intan headstages);
AUX channels are the accelerometer inputs and ADC channels the board ADC,
both in volts. The GUI's channel type decides (Binary `type`, NWB
`channel_type`); otherwise the name (`AUX`, `ADC`). NWB files carry no channel
names: channels are named `CH<n>` from their electrode index within the
stream, `AUX<k>` and `ADC<k>`, and their bit volts are the file's float32
`channel_conversion` (× 1e6, to 7 significant digits). The Acquisition Board
updates its AUX inputs every 4 samples and holds the value: when every AUX
channel holds each value for 4 samples (tested on the first 10 s) `readData`
returns them at `Fs/4`, as a traditional Intan `.rhd` file holds them. Open
Ephys stores AUX as (raw − 32768) × 37.4 µV, so its accelerometer volts are
1.2255 V below what Intan RHX writes for the same signal.

**Digital lines.** TTL lines are `TTL1..TTLn` (native = custom), up to the
highest line with an edge (or set in a TTL word); name them with
`Signals.LineNames` (`TTL4=InTrial`). A rising edge at sample *s* opens an
interval at *s*'s row and a falling edge closes it on the row before. A line
already high when a recording starts begins at its first row when the format
records that: Binary always (`initial_state` in `structure.oebin`); NWB when
the recording has any TTL edge (its TTL words); the Open Ephys format only
when the line's first edge in that recording is falling. A line high at the
start of a recording that never changes during it is therefore invisible in
the Open Ephys format. Intervals are split at recording boundaries
(`OpenEphysReader:LineAcrossBoundary` warns).

**Samples.** A recording's rows are its stored samples. When the GUI dropped
samples, `sample_numbers` (Binary), the record headers (Open Ephys format) or
`sync` (NWB) jump; the reader finds each jump by binary search on the sample
numbers, warns (`OpenEphysReader:Gaps`) and does not zero-fill, and TTL edges
land on the stored rows (an edge inside a gap moves to the next stored row).
The GUI fills the last 1024-sample record of each recording in the Open Ephys
format with zeros; those samples are part of the data.

**Start time (`AcqDate`)** is the first recording's start, from the GUI's
Software Time message (`sync_messages.txt`, `messages.events`, NWB
`sync_messages`: milliseconds since 1970 UTC, converted to local time); else
the `.continuous` header's `date_created` or the NWB `session_start_time`
(plus the recording's offset in its experiment); else the modification time
of `structure.oebin`. `PerFile` has one entry per recording (`name`
`"exp1/rec2"`, `experiment`, `recording`, `numAmplifierSamples`,
`recordTime`, `datenum`, `numGaps`).

### TDT Synapse blocks

`TDTReader` reads a block folder of a TDT tank as Synapse (or OpenEx) writes
it, from the files themselves (no TDT SDK). The parsing follows TDT's own
readers (`TDTbin2mat` / `SEV2mat`, and `tdt.read_block` in Python), and the
epocs come out as they return them.

| File | Holds |
| --- | --- |
| `<name>.tsq` | 40-byte event headers in time order: the block start and stop marks, one header per stream chunk, snippet, epoc event and scalar |
| `<name>.tev` | the samples of the stream chunks (and snippet waveforms) |
| `<name>.Tbk` | store notes: whether a store is enabled, a secondary epoc's primary (`HeadName`), the sampling rate |
| `*.sev` | one file per channel of a stream stored as discrete files (Synapse), with unique channel files (OpenEx) or by an RS4: a 40-byte header, then the samples; long recordings split by hour (`-1h`, `-2h`, ...) |

The **block folder** (one `*.tsq`, or `*.sev` files without one) is the
dataset; the tank folder is not. Synapse names blocks
`Subject-yymmdd-hhmmss`, which
[`TDTReader.DefaultNamePattern`](../pipeline/@TDTReader/TDTReader.m),
`"{SubjectID}-{Date:yyMMdd}-{Time:HHmmss}"`, matches.

**Amplifier stream.** One stream store is the amplifier channels.
`Acquisition.TDT.Stream` names it (`"Wav1"`); blank reads the stream with the
most channels, and among those the highest rate
(`TDTReader:SeveralStreams` warns when more than one stream has that many
channels, e.g. a raw and an LFP stream of the same headstage). Every stream is
listed in `ds.Reader.Streams`. Channels are named `Ch<k>` from the store's
channel number `k`. Microvolts = stored value × `Acquisition.TDT.GainToMicrovolts`;
`NaN` (default) is 1e6 for float32 / float64 streams, which TDT stores in
volts. A stream stored as integers carries no scale to volts in the block, so
it needs `GainToMicrovolts` (`TDTReader:NeedGain` otherwise). A stream in the
TEV file is read chunk by chunk through the chunk index in the TSQ; a SEV
stream file by file, hours in order.

**Samples.** Rows are the stored samples. The first row is at
`ds.Reader.StreamStart` seconds from the block start: the first chunk's time
(TEV), or the RS4 log's start sample (SEV; 0 otherwise). When the chunk times
of a TEV stream jump (samples the device did not store),
`TDTReader:Gaps` warns, `Gaps` lists each jump with the samples missing, and
the samples are not zero-filled; epocs are placed by the time of the chunk
they fall in. A SEV stream whose RS4 log reports gaps
is refused (`TDTReader:SevGaps`).

**Epocs.** Every epoc store is one line of `events`, named by the store
(native = custom, so `DigInNames` are the store names, `PC0_`, `Freq`, ...;
name them with `Signals.LineNames`, `"PC0_=InTrial"`). The epocs are built as
TDT's readers build them: times rounded to TDT's 195312.5 Hz tick; a store
with a buddy offset store takes its offsets from it (a first offset before the
first onset adds an onset at 0; a last onset without an offset gets `Inf`); an
onset-only store runs to the next onset (`Inf` for the last); a secondary
epoc (`HeadName` `Levl|Freq` in the `.Tbk`) takes its primary's offsets; a
store whose values are exactly 3 and 4 (iCon) has its value-3 events as
onsets and its value-4 events as offsets (an input already high at the block
start gets an onset at 0, and one still high at the stop an `Inf` offset;
TDT's own readers instead pair each onset with the offset before it when the
input starts high). Each epoc then covers the stream
rows from the first row at or after its onset to the last row before its
offset (`t = row/Fs`, as every reader's events); an `Inf` offset runs to the
last row; an epoc shorter than one sample keeps one row; an epoc that starts
after the last row, or ends before the first, is left out of the line.
`ds.Reader.readEpocs()` returns every epoc store as TDT's readers do
(`onset` / `offset` in seconds from the block start, `value`, `buddy`, `icon`)
with each epoc's `interval` on the recording clock (the numbers in `events`;
`NaN` for the epocs the line leaves out). Stores that did not pair one to one
warn `TDTReader:Epocs`.

**Epocs as trials.** Without an Epsych2 session, a block whose
`Behavior.TrialLine` is one of its epoc stores gets its trials from the epocs
(`ds.behaviorSource()` = `"epocs"`, `ds.readBehavior()`, built by
`ds.Reader.epocTrials(store)`). Each epoc of that store that lies on the
stream is one trial, in order, so trial *i* is interval *i* of the store's
line. The trials table has `TrialIndex`, the trial store's own values, and
one column per other epoc store (not `Tick`, Synapse's 1 s clock), named by
its final line name: the value the store holds at the trial's onset, from the
epoc active then (an epoc starting up to one sample after the trial's onset
still counts; the latest onset wins; an epoc without an offset counts only
within that sample of its onset); `NaN` when none is active, e.g. a strobe
that ended before the trial. `info.WriteParams` lists those columns (the
analysis module's parameters); `meta.file` is `""` and
`meta.responseCodeField` `""` (no response codes). `pairTrials` pairs them with
the store's line one to one and marks a new result `approved`
(`autoApproved`); the behavior step then writes `<Name>_behavior.mat` as for
an Epsych2 session.

**Start time (`AcqDate`)** is the block start from the TSQ start mark
(seconds since 1970, UTC, converted to local time). `PerFile` has one entry,
the block (`store`, `storage` `"tev"` / `"sev"`, `numAmplifierSamples`).

**Not read:** snippet stores (Synapse's online spike sorting), scalar stores,
`Notes.txt`, and the RS4 `"rawpacked"` format (`TDTReader:Unsupported`).
TSQ stores the `.Tbk` marks disabled (`Enabled = 2`) are skipped, as TDT's
readers skip them.

---

## Construction

```matlab
ds = EphysDataset(folder)                        % discover files + parse headers
ds = EphysDataset(folder, AutoMetadata=false)    % discover files only (cheap)
ds = EphysDataset(folder, ProbeFile=..., PythonExe=..., OutputDir=...)
ds = EphysDataset()                              % empty object (arrays/preallocation)
```

| Option | Default | Meaning |
| --- | --- | --- |
| `AutoMetadata` | `true` | call `refreshMetadata` after file discovery |
| `Name` | folder leaf name | dataset name; used for output file names |
| `ProbeFile` | `""` | Kilosort4 probe `.json` |
| `PythonExe` | `""` | Python executable used to launch Kilosort4 |
| `CondaEnv` | `""` | when set, commands are run via `conda run -n <env>` (sorting with `--no-capture-output`, conda 4.9 or later, so the log fills while it runs) |
| `Scale` | `NaN` | `.bin` units per µV; `NaN` = from the recording (`binScale`: its own resolution when that is lossless, else `1/0.195`) |
| `Dtype` | `"int16"` | `.bin` sample class |
| `OutputDir` | `""` | output folder; `""` means the recording folder |
| `Manifest` | `[]` | optional `Manifest` object ([vendor/tools/Manifest.m](../vendor/tools/Manifest.m)) that receives provenance entries |
| `ReaderOptions` | `struct()` | reader options (the config's `Acquisition` section) |

The constructor errors (`EphysDataset:NoFolder`) if the folder does not exist.

---

## Properties

### Identity (public)

| Property | Type | Meaning |
| --- | --- | --- |
| `Folder` | string | recording folder |
| `Files` | string row | traditional: every `*.rhd` in recording order (by the first sample's timestamp, which the RHX software numbers on through a session's files, then by `datenum`: a copy can reset the modification times and the names turn back at a DST change); split: `"info.rhd"`; binary: the descriptor, the data file and the `dig_in_file` when it names one; Open Ephys: the data and event files of the selected recordings, relative to `Folder` (`..\Record Node 101\...` for a part folder) |
| `Name` | string | dataset name (defaults to the folder leaf). Its `SubjectID`, `Date` and `Time` tokens label the sorted units; see [Unit labels](#unit-labels) |
| `Reader` | `EphysReader` | the acquisition reader (created by the constructor from the registry) |

### Metadata (read-only, filled by `refreshMetadata`)

| Property | Meaning |
| --- | --- |
| `RecordingFormat` | layout, see the table above (`"binary"` for the universal format) |
| `Fs` | amplifier sample rate (Hz) |
| `NumChannels` | amplifier channel count (Intan traditional: the channels every file holds, see `DroppedChannels`) |
| `ChannelNames` / `NativeNames` | amplifier custom / native (hardware) names: Intan `custom_channel_name` / `native_channel_name`; Open Ephys `CH1..` for both |
| `ChannelNumbers` | 0-based hardware numbers (see [channel numbers](#acquisition-readers)) |
| `DigInNames` / `DigInNativeNames` | digital-line custom / native names (Open Ephys: `TTL1..` for both) |
| `Duration` | total duration (s) = sum of per-file `recordTime` |
| `AcqDate` | recording start: the time in the RHX name `<prefix>_yyMMdd_HHmmss` (of the first `*.rhd` file, traditional; of the folder, split), else worked back from a modification time, which RHX sets when it closes a file: the first file's less that file's duration (traditional), `amplifier.dat`'s (the first `amp-*.dat`'s) less the recording's duration (split), to the second; the descriptor's `acq_date` (binary); the Software Time message (Open Ephys) |
| `NumFiles` | number of `*.rhd` files (1 for split layouts; Open Ephys: recordings) |
| `PerFile` | struct array, one element per file: `name`, `bytesPerBlock`, `numDataBlocks`, `numAmplifierSamples`, `recordTime`, `numAmplifierChannels`, `numBoardDigIn`, `headerBytes`, `datenum`, `partialBlock`, `dataPresent` (Open Ephys: one per recording, plus `experiment`, `recording`, `numGaps`; TDT: plus `store`, `storage`, `numGaps`) |
| `Gaps` | struct array, one element per jump of the acquisition clock the rows hide (`EphysReader.Gaps`): `file`, `row` (the first row after the jump) and `samples` (positive when samples are missing, negative when the clock went back); empty when there is none. Written to the manifest's `metadata.gaps` |
| `DroppedChannels` | struct array, one element per amplifier channel the recording's files do not all hold and so left out of every read (`EphysReader.DroppedChannels`; Intan traditional files, a channel switched off or on in RHX during the recording): `native`, `name`, `file` (the first file that differs on it) and `row` (that file's first recording row); empty when the files agree. Written to the manifest's `metadata.dropped_channels` |
| `Stitch` | for a dataset [stitched](EphysPipeline.md#stitching-recordings) from several recordings, the struct `recordingStitch` returns (`parts`, `files`, `part`, `behavior`, ...); `[]` for any other. Written to the manifest's `stitch` |

### Configuration (public)

| Property | Default | Meaning |
| --- | --- | --- |
| `ProbeFile` | `""` | Kilosort4 probe `.json`. Validated, never generated by this class |
| `DefaultProbeFile` | `""` | the probe the dataset is laid out on while `ProbeFile` is `""`: in a pipeline, its subject's probe rule, else the config's `Probe.DefaultProbeFile` (`EphysPipeline.fallbackProbe`, set by `applyConfigToDatasets`). Not saved in the manifest. `channelLayout` and the ICA (`ICA.Groups` `"shank"`, `ICA.TaperUm`) read it |
| `ExcludeChannels` | `[]` | 1-based channels to drop from sorting (see [Channel exclusions](#channel-exclusions)). They stay out of the common reference too |
| `Tags` | `{}` | the user's tags on the dataset, a cellstr row, unique, sorted and lowercase (`{}`, 0x0, when none); see [Tags](#tags). Saved to and restored from the manifest's `tags` array |
| `ReferenceExclude` | `[]` | 1-based channels left out of the common reference, though still referenced (see [Common reference](#common-reference-car--cmr)). Saved to and restored from the dataset manifest |
| `ReferenceExcludeSource` | `""` | where `ReferenceExclude` came from: `""` (never set: the first referenced read suggests it), `"suggested"` or `"manual"` |
| `LocalReferenceMap` | none | the [local reference](#local-reference-a-channel-per-shank-or-probe): a struct array, one element per reference channel, `reference` (the channel subtracted) and `channels` (the channels it is subtracted from). Used while `ArtifactConfig.LocalReference` is on. Saved to and restored from the dataset manifest |
| `LocalReferenceProbe` | `""` | the probe file `LocalReferenceMap` was drawn on; a run refuses a map drawn on another probe than the dataset's own |
| `BadChannels` | `[]` | 1-based bad channels, left out of every step as if they had not been recorded (see [Bad channels](#bad-channels)). Saved to and restored from the dataset manifest |
| `BadChannelsSource` | `""` | where `BadChannels` came from: `""` (never set: the first read with `ExcludeBadChannels` on finds them), `"suggested"` or `"manual"` |
| `ICARemove` | `[]` | the [ICA components](#the-choice-of-components-per-dataset) removed from every read while `ArtifactConfig.ICA.Enabled` is on: component numbers of the model `prepareICA` fitted, sorted, none = nothing removed. Saved to and restored from the manifest's `ica` block |
| `ICARemoveSource` | `""` | where `ICARemove` came from: `""` (never chosen), `"suggested"` or `"manual"` |
| `ICAModelKey` | `""` | the key of the model `ICARemove` was chosen on (`""` when there is no choice); a model with another key voids the choice |
| `PythonExe`, `CondaEnv` | `""` | Python launch configuration |
| `Scale` | `NaN` | `.bin` units per µV (`NaN` = `binScale`) |
| `Dtype` | `"int16"` | one of `int16`, `uint16`, `int32`, `single`, `float32` |
| `OutputDir` | `""` | output folder (`""` = `Folder`) |
| `BinDir` | `""` | folder for the sorting `.bin` and its `.json` sidecar (`""` = `outputFolder()`). Only the `.bin` moves: the sorter's results and every other output stay in `outputFolder()`. Set from the pipeline config's `Sorting.BinDir` |
| `BinFilter`, `BinHighpassHz`, `BinLowpassHz` | `true`, `300`, `6000` | write the sorting `.bin` (`writeSortBin`, which `runKilosort` and `runSpikeInterface` call) band-pass filtered from `BinHighpassHz` to `BinLowpassHz` Hz (`BinLowpassHz` 0 = a high-pass only): a zero-phase 4th-order Butterworth, each chunk filtered with its neighbors in view, so phy shows the spike band. The sorter filters again as it always does. A low-pass not below half the sample rate is refused (`EphysDataset:writeSortBin:LowpassAboveNyquist`). `BinFilter = false` writes the broadband recording, as before this option. Set from the pipeline config's `Sorting.BinFilter` / `BinHighpassHz` / `BinLowpassHz` |
| `Manifest` | empty | optional provenance `Manifest` object |
| `ManualArtifacts` | `zeros(0,2)` | manual artifact periods, `[tStart tEnd)` seconds (half-open), recording-relative. Saved to and restored from the dataset manifest |
| `ArtifactAdjustments` | `zeros(0,4)` | detected artifacts whose bounds were moved by hand: `[detStart detEnd tStart tEnd]` seconds, recording-relative; see [Moved bounds](#moved-bounds). Saved to and restored from the dataset manifest |
| `ArtifactConfig` | `defaultArtifactConfig()` | automatic artifact-detector settings |
| `SortingDir` | `""` | an explicit sorted-output folder (the one holding `params.py`). `""` = auto-discover under `kilosortDir()`; see [Sorted output](#sorted-output) |
| `BehaviorFile` | `""` | the associated Epsych2 session `.mat`; see [Behavior](#behavior-epsych2) |
| `TrialConfig` | `defaultTrialConfig()` | trial pairing and line naming: `TrialLine` (`"InTrial"`), `InvertedLines` (see [polarity](EphysPipeline.md#digital-line-polarity)), `SignalFs` (struct of derived-signal rates), `LabelField` (`"custom"` / `"native"`), `LineNames` (`"native=name"` entries) and `DerivedEvents` (the config's `Behavior.DerivedEvents`, see [Derived events](EphysPipeline.md#derived-events)); see [Digital-line names](#digital-line-names) |
| `ReaderOptions` | `struct()` | the config's `Acquisition` section, passed to the reader. Setting a different value drops the reader, so the next access rebuilds it (call `refreshMetadata` for fresh metadata) |
| `NamePattern` | `EphysDataset.DefaultNamePattern` = `"{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"` | [`parseNameTokens`](../pipeline/parseNameTokens.m) pattern that splits `Name` into the tokens labeling sorted units. Pushed from `EphysProject.NamePattern` / the config's `Project.NamePattern` |
| `DatasetKey` | `""` | folder relative to the project root, saved with every unit (`""` = the absolute folder). Pushed by `EphysProject` and the pipeline |
| `TrialPairing` | `struct([])` | the recorded pairing (manifest `behavior.pairing`): `status` (`"unreviewed"` / `"approved"`), `auto_approved` (approved by `autoApproveTrialPairing`, not by a review), `cut_trials` and `cut_intervals` (`[start end]` counts dropped before the in-order pairing), `drop_intervals` (indices of single trial-line intervals dropped from the middle of the list, e.g. a glitch pulse; none by default), `fingerprint`, `trial_line`, `summary`, `updated` |
| `Custom` | `struct()` | the manifest's `custom` block, the fields a script added with `addToManifest` ([Dataset manifest](#dataset-manifest)); `applyManifest` reads it and `writeManifest` writes it |
| `Variables` | `struct()` | (read-only) the user's variables on the dataset, a field per name (label, value, units, description, created, updated); see [Variables](#variables). Set with `setVariables` or `writeManifestVariables`. Saved to and restored from the manifest's `variables` object |
| `Processing` | `emptyProcessing()` | every detail of how each output was made, as its writer recorded it when it wrote it: `artifacts` (`artifactIntervals`), `bin` (`toBin`), `sorting` (`runKilosort`, `runSpikeInterface`), `signals` (`toMat`), `spikes` (`spikesToMat`), `behavior` (`behaviorToMat`), `nwb` (`exportNWB`), each `[]` until written. Saved to and restored from the manifest's `processing` block ([Dataset manifest](#dataset-manifest)) |

### Dependent

| Property | Value |
| --- | --- |
| `BinFile` | `<binFolder>/<Name>.bin`, or `<Name>_ks4.bin` when `<Name>.bin` or `<Name>.json` there is one of the recording's own files ([Writing a Kilosort4 `.bin`](#writing-a-kilosort4-bin)) |
| `NumSamples` | `sum([PerFile.numAmplifierSamples])`, or `NaN` before metadata is parsed |

---

## Typical use

```matlab
ds = EphysDataset("D:\rec\subj1_day1");
ds.PerFile                                   % per-file header summary

% --- Kilosort4 on a .bin (what the GUI does) ---
ds.ProbeFile = "C:\src\ephys_analysis\pipeline\probes\H64LP_4x16lin_probemap.json";
ds.PythonExe = "C:\Users\me\miniconda3\envs\kilosort\python.exe";
ds.ExcludeChannels = [5 17];
res = ds.runKilosort(DryRun=true);           % write settings.json + script only
res = ds.runKilosort();                      % write the .bin, run and wait

% --- Derived signals (intan2matlab processing) ---
[Y, ev, info] = ds.deriveSignals(dataTypeOut=["LFP" "MUA"]);
out = ds.toMat(File="D:\out\subj1.mat", SignalOptions=struct('dataTypeOut', "LFP"));

% --- Sorted units, spikes file, exports ---
U   = ds.readSortedUnits(Groups=["good" "mua"]);   % the associated Kilosort4 / phy output
out = ds.spikesToMat();                             % <Name>_spikes.mat: threshold detections
out = ds.exportNWB();                               % <Name>.nwb (needs a Python with pynwb)
```

For many datasets with one set of settings, use [`EphysPipeline`](EphysPipeline.md).

---

## Methods

### Discovery and metadata

**`discoverFiles()`** asks the reader to inventory the folder and fills
`Files`, `NumFiles`, `RecordingFormat` and `AcqDate` (the recording start). The
constructor calls it, and so does `refreshMetadata`.

**`refreshMetadata()`** re-runs `discoverFiles`, then (for `IntanReader`):

- **traditional**: parses every `*.rhd` header with the private static
  `parseIntanHeader` (header only, no amplifier matrix allocated). `Fs` and
  the digital lines come from the first file. The amplifier channels are
  those **every file holds** (by native name), in the first file's order:
  - RHX lets a channel be switched off, or on, while it records, and the
    files from then on lack it, or hold it. Such a channel is left out of
    every read (a flat `.bin` cannot hold a channel for part of a
    recording), the scan warns once
    (`IntanReader:refreshMetadata:ChannelsDropped`, naming the channels and
    the files they change at), and `DroppedChannels` lists each with its
    `native` and custom `name`, the `file` it changes at and that file's
    first recording `row`. A channel switched off during a recording is thus
    off for all of it, as RHX would have written it had it been off from the
    start; to keep the rows it recorded before, split the recording at that
    file. A file whose sample rate differs is refused
    (`IntanReader:refreshMetadata:RateMismatch`).
  - The digital lines of later files are matched to the first file's by
    native name: a line a file lacks is low there, and a line the first file
    lacks is left out. Files whose lines differ warn once
    (`IntanReader:refreshMetadata:DigitalLinesChange`, naming the lines).
  - A truncated trailing data block warns
    (`IntanReader:refreshMetadata:PartialBlock`), and only whole blocks are
    counted; every read (`readData`, `readChunkUV`, `readWindowUV`,
    `readDigitalEvents`) uses only those.
  - The acquisition clock is checked: the 32-bit sample timestamp at the
    start of each data block. A file that does not start where the one before
    it ended (a pause between files: 9e6 samples are 5 minutes at 30 kHz) or
    a jump between blocks of a file warns `IntanReader:TimestampGap`, saying
    how many samples. The rows stay the stored samples, read as contiguous,
    so a pause shows in no other time. Each jump is an element of the
    reader's `Gaps` (`file`, `row`, the first row after it, and `samples`,
    positive when samples are missing, negative when the clock went back),
    and `PerFile` has `firstTimestamp`, `endTimestamp` (where the next file
    should start), `numGaps` (jumps inside the file) and `gapBefore` (the
    samples between the file before it and this one; `NaN` for the first).
    A file whose first and last stamps span exactly its samples is not
    scanned further (two reads); one that does not is read stamp by stamp
    (a strided `fread` of 4 bytes a block) to place the jumps.
- **split layouts**: parses `info.rhd` and derives the sample count from the
  `.dat` size (`splitLayout`). `PerFile` gets a single entry named `"info.rhd"`.
  `time.dat` gets the same clock check, stamp by stamp when its first and last
  do not span the samples (`PerFile.numGaps`, `Gaps` with file `"time.dat"`).

With no files it warns (`EphysDataset:refreshMetadata:NoFiles`) and returns.
The exception is a folder that no reader claims but that holds this dataset's
pipeline outputs: a `.mat`, `.npz` or `.nwb` named after it, or a sort
(`kilosort4` or `si_<sorter>` with `params.py`). Its `Fs`, `NumChannels`,
`ChannelNames` and `Duration` come from the `info` saved with the derived
signals (`origFs`, the amplifier labels, a signal's `nSamples` / `Fs`; only
that variable is loaded). Without such a file they stay `NaN`, and nothing
warns.

For `BinaryReader`, everything comes from `recording.json` and the data file
size. A data file with fewer samples than `n_samples` says warns
(`BinaryReader:ShortDataFile`), and `Duration` and every read cover the
samples in the file.

**`tf = hasRecording()`** is true when a registered reader claims `Folder`.
It is false for a folder that holds only the dataset's pipeline outputs: a
copy of an output root, or a recording deleted after processing (see
[Outputs without the recordings](EphysProject.md#outputs-without-the-recordings)).
Such a dataset's outputs are still read (`outputs()`), and its metadata comes
from them. Nothing that reads the recording can run. The readers are asked
once for each `ReaderOptions` value.

**`L = splitLayout()`** (`IntanReader`, split layouts only) returns and caches a struct
describing the split recording. Fields: `format`, `folder`, `headerFile`, `Fs`,
`nChan`, `nSamp`, `boardMode`, `ampCustom`, `ampNative`, `digInNames`,
`digInNative`, `digInOrders`, `numADC`, `numAux`, `ampFile` / `ampFiles`,
`timeFile`, `digInFile` / `digInFiles`, `adcFile`, `auxFile`, `ampDatenum`.
`nSamp` is computed as follows:

- one-file-per-signal: `floor(bytes(amplifier.dat) / (2·nChan))`
- one-file-per-channel: `floor(bytes(first amp-*.dat) / 2)`, so only the
  **first** channel file is used for sizing

**`parseIntanHeader(ffn)`** (`IntanReader`, static) is a header-only extraction of the
RHD2000 reader. It returns sample rate, channel counts by type, amplifier and
digital-input names and `native_order`, bytes per data block, samples per block
(60 for file version 1, 128 otherwise), whole-block count, `partialBlock`,
`dataPresent`, board mode and file version, the first data block's first
timestamp (`firstTimestamp`, which orders a recording's files) and the
file's `bytes` and `datenum`, which the header is kept under
([the index of recording files](#the-index-of-recording-files)). It errors
on a wrong magic number or an unknown channel type.

#### The index of recording files

A project scan needs every recording's metadata, and for traditional Intan
recordings that means opening every `*.rhd` file: over a thousand files for
a hundred recordings, most of the scan's time. A finished recording's files
do not change, so `IntanReader` keeps what it reads from each file (the
parsed header, and the result of the clock check) on this machine, in
[`RecordingFileIndex`](../pipeline/RecordingFileIndex.m), under the file's
path, size and modification time. A file that has neither grown nor been
written since is not opened again, by any reader in any MATLAB session on
the machine. A new, longer or rewritten file is read; warnings (clock gaps,
dropped channels) are worked out from the kept values and come at every
scan as before.

```matlab
value = RecordingFileIndex.lookup(file, bytes, modified, kind)   % [] = not known, or changed since
RecordingFileIndex.store(file, bytes, modified, kind, value)
RecordingFileIndex.save()                 % EphysProject does this after discover and refresh
fresh = RecordingFileIndex.bypass();      % until fresh is cleared: every file is opened again
```

- `bytes` and `modified` are the file's `dir` `bytes` and `datenum`. `kind`
  names what the value is and carries a version (`IntanReader.HeaderFacts`,
  `"rhd-header/1"`; `IntanReader.ClockFacts`, `"rhd-clock/1"`), so a change
  to what a reader stores leaves the old entries unread.
- The index file is `%LOCALAPPDATA%\ephys_analysis\recording_index.mat`, or
  the file the environment variable `EPHYS_RECORDING_INDEX_FILE` names. It
  keeps the 50000 values stored last. Deleting it costs only the next
  scan's time. `RecordingFileIndex.useTemporary()` points it at a new, empty
  file until the object it returns is cleared (the tests do).
- A file whose content changes while its size and modification time (to the
  second) stay the same is not seen as changed. Acquisition software does
  not write such files; a script that rewrites a recording in place can.
  `EphysProject.refresh(Force=true)` and the pipeline app's **Refresh
  metadata** read every file again (`bypass`).
- Split Intan recordings, Open Ephys, TDT and binary recordings are read at
  every scan as before.

It is a [`FileFactIndex`](../pipeline/FileFactIndex.m), the engine
[`OutputFileIndex`](DatasetOutputs.md) uses for the output files.

### Reading data

**`data = readData(Name=Value)`** reads the whole recording into memory as the
[universal data struct](#acquisition-readers). For traditional Intan
recordings, each file is read with `read_Intan_RHD2000_file_modified` and
concatenated in time; split layouts go through `IntanReader.readSplitAll`;
binary recordings through `BinaryReader.readData`; Open Ephys sessions through
`OpenEphysReader.readData` (one read per recording). All return the same
struct, whose digital lines are then named (see
[Digital-line names](#digital-line-names)).

| Option | Default | Meaning |
| --- | --- | --- |
| `Files` | all | subset/order of `*.rhd` files (ignored for split layouts) |
| `KeepChannels` | all | 1-based amplifier channels to keep |
| `IncludeADC`, `IncludeAux` | `false` | also return board ADC / aux input |
| `Concatenate` | `true` | concatenate files in time (`false` returns per-file cells) |
| `ProgressFcn` | none | called as `ProgressFcn(i, nFiles, fileName)` before each file |
| `Precision` | `"double"` | `"single"` holds the samples in single precision (about half the peak memory) |
| `LabelField` | `TrialConfig.LabelField` | `"custom"` or `"native"`: each digital line's default name |
| `LineNames` | `TrialConfig.LineNames` | `"native=name"` entries naming lines (`"TTL4=InTrial"`) |

Output fields: `amplifier` `[nSamples x nChan]` µV; `Fs`; `t` = `(0:n-1)'/Fs`;
`channelNames`; `nativeNames`; `channelOrder`; `events` (one field per dig-in
line, `[k x 2]` `[t_on t_off]` seconds); `digInNames`; `digInNativeNames`;
`boardADC`; `aux`; `auxFs`; `files`; `fileSampleCounts`; `units` (`"microvolts"`);
`source`.

Behavior worth knowing:

- Only the `KeepChannels` are held, in the requested `Precision`: split and
  binary recordings are read one `streamPlan` window at a time into one
  preallocated matrix; traditional files and Open Ephys recordings are read
  one at a time, their kept channels cast as read.
- A traditional file with no amplifier data is skipped with a warning
  (`IntanReader:readData:NoData`). When it is the first file, the sample rate
  and the digital lines still come from its header.
- The digital-input lines are those of the **first** file (the same policy as
  the original `intan2matlab`), found in each later file by native name.
  Extra lines in later files are ignored; a line a later file lacks is low
  there.
- Events are the contiguous high runs of each line, found block by block
  (file by file, window by window) and joined across the boundaries, so a line
  high across a file boundary is one event. Onset and offset times are reported
  as **(1-based sample index) / Fs**. See
  [Time conventions](README.md#time-and-indexing-conventions).
- With `Concatenate=false`, `events` is empty and `t` is `[]`.

#### Digital-line names

Readers key `events` by each line's native name. `readData`,
`digitalEvents` and `deriveSignals` then name every line through
[`EphysDataset.relabelEvents`](../pipeline/@EphysDataset/relabelEvents.m):
its `LineNames` entry when there is one (`"native=name"`, the native name
matched without case), else its custom name (`LabelField = "custom"`) or its
native name (`"native"`). Their `LabelField` and `LineNames` (and
`deriveSignals`' `invertedLines`, the [polarity](EphysPipeline.md#digital-line-polarity))
default to the dataset's `TrialConfig`; explicit values win. Intan lines have both (`DIGITAL-IN-04` named
`InTrial` in RHX); Open Ephys lines have only `TTL1..`, so name them with
`LineNames = ["TTL4=InTrial" ...]`. `digInNames` holds the final names,
`TrialConfig.TrialLine` and `InvertedLines` refer to them, and two lines ending
with the same name throw `EphysDataset:relabelEvents:Duplicate`.
`EphysDataset.parseLineNames(list)` checks and splits a list
(`EphysDataset:LineNames`).

**`plan = streamPlan(Files=..., MaxChunkSamples=...)`** returns the list of
chunks to stream. Each element has `kind` (`"rhd"`, `"split"` or `"window"`),
`name`, `file`, `sampleOffset` and `nSamples`.

- traditional: each `*.rhd` file is one chunk, or, when it is bigger than
  `MaxChunkSamples`, windows of at most that many samples (a window never
  crosses a file; `name` is then `"<file> samples a-b"`). A chunk's
  `sampleOffset` is the offset in the recording (the samples of every file
  before it, whatever `Files` lists, plus the window's offset in its file).
- split, binary and Open Ephys: fixed-size sample windows over the recording
  (an Open Ephys window may span a recording boundary). The default chunk size
  is `max(round(Fs), floor(2.5e8 / (nChan·8)))` samples, about 250 MB of
  double but never less than about 1 s. A leftover last window shorter than
  1 s joins the one before it (`EphysReader.planWindows`), so the last chunk
  can hold up to `MaxChunkSamples` + 1 s − 1 samples and no chunk is too short
  for `filtfilt`.

**`X = readChunkUV(chunk)`** reads one `streamPlan` element and returns
`[nSamp x nChan]` double µV with **all** channels in header order. A
traditional chunk is read straight from the data blocks of its rows. An empty
result means the chunk held no amplifier data.

**`X = readWindowUV(sampleOffset, nSamp)`** reads a sample window directly from
the data file(s) when the reader supports random access
(`supportsRandomAccess()`: every Intan layout - traditional files block by
block, across files - plus binary recordings and Open Ephys sessions). It
returns `[nSamp x nChan]` double µV. A short final window returns only the rows
present. For one-file-per-channel, the result is trimmed to the shortest
channel read.

Both also take the dataset's [denoising steps](#the-order-of-the-denoising-steps)
(the line noise, [ICA](#ica-denoising) and the
[references](#common-reference-car--cmr), in `ArtifactConfig.DenoiseOrder`'s
order), unless asked for the recording as stored (`Reference=false`).
`Denoise=` keeps or drops the line noise and ICA on their own, and `Until=`
stops before the step it names. With the detection placed before a step
that acts, they fill the artifact periods at its place (`FillPeriods=`
gives the periods, by default `fillPeriods()`), reading the rows around a
period they cut. With the line noise on they read
`lineNoiseMargin()` more rows on either side and drop them; a reader without
random access reads a chunk alone, so near the chunk's ends the line noise is
fitted on that chunk only.

**Intan's software notch.** Traditional `.rhd` files saved before version
3.0 with the software 50 / 60 Hz notch on hold unfiltered data, and Intan's
reader applies its notch when it reads them. `IntanReader.notchFilter` is
that notch: Intan's per-sample loop (a second-order IIR, 10 Hz wide, that
passes the first two samples unchanged) as one `filter` call over every
channel, equal to the loop to rounding (about 1e-12 of the signal) and
several times faster. Intan's reader starts it again at every file, which
leaves a step and a ringing at each file boundary; the readers here filter
the recording's files as one stream instead, so the files join as if the
recording were one file (`read_Intan_RHD2000_file_modified` on a file of its
own still starts at its first sample). The notch forgets its state as
`exp(-pi*10/Fs)` per sample, so a read that starts further in starts the
filter `IntanReader.notchLeadIn` samples (1.76 s) before its first row
rather than at the recording's start: its rows equal the stream's to
rounding, and a window or chunk reads only its own rows and that lead-in,
wherever it falls. `readData` carries the filter's final state from each
file into the next. Where the notch setting changes between files, the
filter starts again with the file that changes it.

`toBin`, `analyzeArtifacts`, `artifactIntervals`, `detectSpikes` and the GUI's
Visualize tab all use `streamPlan` + `readChunkUV`, so they behave the same
across layouts and readers and hold one chunk in memory at a time.

### Filtering

**`Y = filterContinuous(X, Type=..., Cutoff=..., Order=..., Fs=...)`** applies a
zero-phase Butterworth filter (`butter` + `filtfilt`) column-wise to
`[nSamples x nChan]` data. It filters in double; the result has the class of
`X`. A cut-off below 0.5% of Nyquist (or `Order` > 4) is applied as
second-order sections, which stay stable at 1 Hz or for a `[1 300]` band at
20-30 kHz, where the transfer-function form loses precision or gives `NaN`;
above that the transfer function (from `sos2tf`) is exact to about 1e-6 µV and
about 3x faster, so it is used there.

| Option | Default |
| --- | --- |
| `Type` | `"highpass"` (or `"lowpass"`, `"bandpass"`) |
| `Cutoff` | `300` (scalar for high/low-pass, `[lo hi]` for bandpass) |
| `Order` | `4` |
| `Fs` | `ds.Fs` |

Every cutoff must be below Nyquist. Requires the Signal Processing Toolbox.

### The order of the denoising steps

Every read of the recording a step takes (`readChunkUV`, `readWindowUV`) goes
through up to three denoising steps, **`Y = applyDenoise(X)`**:

| Step | Acts while | Does |
| --- | --- | --- |
| `"LineNoise"` | `ArtifactConfig.LineNoise.Enabled` | removes mains interference ([`removeLineNoise`](#line-noise-removelinenoise), with the options in `ArtifactConfig.LineNoise`); the manual artifact periods are left out of its fits |
| `"ICA"` | `ArtifactConfig.ICA.Enabled` | takes out the chosen [ICA components](#ica-denoising) (`applyICA`) |
| `"Reference"` | `ArtifactConfig.Reference` is not `"none"`, or `LocalReference` is on | subtracts the [local reference](#local-reference-a-channel-per-shank-or-probe), then the [common reference](#common-reference-car--cmr) (`applyReference`) |
| `"Detection"` | the automatic detection is on and placed before a step that acts (`fillsAtDetection`) | fills the artifact periods (`fillPeriods`), so the steps after it read no artifact ([below](#where-the-automatic-detection-reads)) |

`ArtifactConfig.DenoiseOrder` sets their order, and also where the automatic
[artifact detection](#artifact-detection-and-blanking) reads (`"Detection"`, see
[below](#where-the-automatic-detection-reads)). The default is
`["LineNoise" "ICA" "Reference" "Detection"]`
(`EphysDataset.DefaultDenoiseOrder`): the detection reads the fully denoised
signal. Any order of the four, each once, is allowed. An order of the three
denoising steps alone (`EphysDataset.DenoiseSteps`, as configs saved before
Detection could move hold) puts `"Detection"` last. Anything else is the error
`EphysDataset:DenoiseOrder`; **`order = EphysDataset.checkDenoiseOrder(order)`**
checks an order and returns all four. A step that is off is skipped.
**`steps = denoiseSteps()`** lists the steps that act, in their
order. It holds `"Detection"` only while the detection is on and placed
before a step that acts: a read then fills the artifact periods there
([below](#where-the-automatic-detection-reads)). Last, the default, it
changes no read. The
pipeline sets the order from its config's
[`Denoise` section](EphysPipeline.md#sections), and the app from the
**Denoise order** list on its [Artifacts tab](EphysPipelineApp.md#artifacts).

```matlab
ds.ArtifactConfig.LineNoise.Enabled = true;               % 60 Hz and harmonics 1-3
ds.ArtifactConfig.Reference = "car";
ds.ArtifactConfig.DenoiseOrder = ["Reference" "LineNoise" "ICA" "Detection"];
ds.denoiseSteps()                                         % "Reference" "LineNoise" (ICA is off)
X = ds.readWindowUV(0, 30000);                            % referenced, then the line noise removed
```

So artifact detection, the noise level of the artifact fill, the sorting
`.bin`, spike detection and the app's views all see the same signal. These
reads differ:

- `readData` returns the recording as stored.
- `Reference=false` reads as stored too. The `"commonmode"` artifact test and
  the noise-floor measurement behind `suggestReferenceExclude` and the bad
  channels read this way.
- `Denoise` (default: the value of `Reference`) keeps or drops the line noise
  and ICA on their own: `Reference=false, Denoise=true` is the denoised
  recording with no reference. When the reference comes before ICA in the
  order, that read keeps the reference, because the ICA model is fitted on
  referenced data.
- `Until` (`""`, or a step's name) keeps only the steps placed before that
  step in the order, whether it acts or not. `Until="ICA"` reads the recording
  as the ICA model is fitted on and applied to, and `Until="Detection"` as
  the automatic artifact detection reads it.
- `deriveSignals` has its own read and takes the same steps in the same
  order: the line noise for every signal, ICA for the signals `icaSignals`
  names and the reference for those `referenceSignals` names
  ([below](#derived-signals-the-intan2matlab-processing)). When the
  reference comes before ICA, the signals `icaSignals` names take the
  reference too, even if `referenceSignals` leaves them out.

**Margins.** The line noise is fitted over windows of seconds. While it is on,
a read takes **`m = lineNoiseMargin()`** more rows of the recording on either
side (`removeLineNoise`'s `info.MarginRows`), takes them through every step,
and drops them. A window then reads what one run over the whole recording gives
(`Tracking` `"window"` or `"fixed"`; with `"global"` each read finds its own
frequency; a reader without random access reads a chunk without margins). `lineNoiseMargin` is 0 while the line noise is off, and
**`tf = lineNoiseOn()`** says whether it is on.

**The ICA model follows the order.** The model is fitted on the recording as
the steps placed before ICA leave it: `prepareICA` reads its fit sample
through them, so the components are taken out of data like the data they were
found in. Those steps, and the line noise's settings when it is one of them,
are part of the model's key. Moving a step across ICA, or changing the line
noise placed before it, therefore fits the model again, and the components
chosen on the old model must be chosen again. In the default order with the
line noise off no step comes before ICA, and a model keeps the key it had
before the order existed.

**What changes with the order.**

- Line noise first (the default): it is fitted on each channel as recorded,
  before anything mixes the channels, and neither ICA nor the reference sees
  it.
- The reference before the line noise: the reference has already taken out
  the share of the line that every channel carries, so the line noise fits
  what is left on each channel.
- The reference before ICA: the model is fitted on referenced data, so
  what every channel shares is gone before the fit. Its components can only
  be taken out of referenced data, so every signal that takes ICA takes the
  reference first, including one that is not ticked for the reference (the
  LFP, by default). Its `info.<TYPE>.reference` says so, and `validate`
  warns about it.
- ICA before the line noise: a component that holds the line can take it out
  first; the line noise then fits what is left.

**The outputs.** The outputs' hashes hold the order only when the steps that
act are not in the default order, so the outputs made before the order existed
stay current. A derived signal made in another order says so in
`info.denoiseOrder` (`"Reference>ICA>LineNoise"`). The reads work in double and
`deriveSignals` in single, so the two agree to single precision.

#### Where the automatic detection reads

`"Detection"` in the order is where the automatic artifact detection
(`artifactIntervals`, `analyzeArtifacts`, the pipeline's Artifacts step)
reads the recording: it takes the denoising steps placed before it and none
after (`readChunkUV(..., Until="Detection")`). Last, the default, it reads
the fully denoised signal, as it always did, and changes no read.

**Placed before a step that acts, it fills the periods there.** Every read
that reaches Detection's place (`readChunkUV`, `readWindowUV`, `applyDenoise`,
the ICA fit sample) replaces each artifact period, on every channel, by a
straight line between the signal's levels on either side (the 1 ms means
`deriveSignals` erases the periods with), so the steps after it read no
artifact: ICA does not spread an artifact over the channels, and the
reference does not carry one channel's artifact to the others. The periods
are **`[iv, source] = fillPeriods()`**: the detected ones over the whole
recording, with the bounds moved by hand (`adjustArtifacts`), and the
manual ones. The detection is not made on every read: `fillPeriods` takes
the one the dataset holds for the settings in force
(**`holdDetection(auto)`**; the pipeline calls it with each detection it
makes or reads, and the app with each it keeps), else the one in
`<Name>_artifacts.json`, and only then detects over the whole recording
(`source` is `"held"`, `"cache"` or `"detected"`). Which settings decide it is
**`[fp, referenced] = detectionFingerprint()`**, the key of the pipeline's
cache (`EphysPipeline.artifactFingerprint` returns it). A read cut inside a
period reads the rows around it, so a window gives what a read of the whole
recording gives. `readChunkUV`, `readWindowUV` and `applyDenoise` take the
periods with `FillPeriods=` instead; `toBin`, `detectSpikes` and
`noiseLevels` find them once on the client and pass them so, so no process
of the pool detects. A read with `Until="Detection"`, `Denoise=false` or
`Reference=false`, and `readData`, still return the artifacts as recorded.
The run's own erasure of the periods (the noise fill of the sorting `.bin`,
the spikes rejected, the line in the derived signals) is unchanged.

What this does to each step:

- **Before ICA.** The ICA fit leaves out the detected periods, as it leaves
  out the manual ones: `prepareICA` finds the periods first (`fillPeriods`,
  on the recording as the steps before Detection leave it), reads its fit
  sample with them filled and drops their rows from it, so a large artifact
  does not take a component of its own. Every read after ICA then takes the
  components out of the filled recording, so the components' time courses
  show no artifact, and the artifact ratio of the ICA components window
  says little of the detected periods. The model's key holds the
  detection's settings (method, threshold, filter, the rest) and the fill,
  so changing them fits the model again, and the components chosen on the
  old model must be chosen again. The fit's record says so (`fit.detected`,
  and `fit.excludedIntervals` lists every period left out).
  `prepareICA(ArtifactPeriods=...)` takes the periods (or a function that
  returns them) instead of finding them.
- **Before the reference.** The detection reads the unreferenced signal,
  and the reference is taken on the filled one. With ICA after it too, it
  reads the recording as stored, so "Also test the unreferenced signal"
  (`CommonModeUnreferenced`) has nothing more to read and does nothing; with
  ICA before it, that test still reads the recording as stored, without
  ICA.
- **Before the line noise.** The detection reads the line too. The line
  noise is fitted and removed on the filled recording, so its fits see no
  artifact.

The cache of the detected periods (`<Name>_artifacts.json`) and the outputs'
hashes hold the steps the detection reads, so they stay current while those
do; in the default order they are what they were before Detection could move.
Four static helpers say it for an `ArtifactConfig`:
**`a = EphysDataset.configBefore(acfg, step)`** is the config with the
denoising steps at or after `step` turned off (what a read with `Until=step`
takes); **`tf = EphysDataset.detectsBefore(acfg, step)`** is true when the
detection is on and placed before `step`;
**`k = EphysDataset.detectionOrderKey(acfg)`** is `""` while the detection is
off or after every step that acts, and otherwise the acting steps and
`"Detection+fill"` in their order (`"Detection+fill>ICA>Reference"`; outputs
made before the reads filled named `"Detection"` and are stale); and
**`tf = EphysDataset.fillsAtDetection(acfg)`** is true when the reads fill
the periods (the key is not `""`).

### Line noise (removeLineNoise)

**`[Y, info] = removeLineNoise(X, Fs=, Name=Value)`** (a function in
`pipeline/`; while `ArtifactConfig.LineNoise.Enabled` is on, every read of
the recording takes it, at its place in the
[order of the denoising steps](#the-order-of-the-denoising-steps), and so do
the derived signals) subtracts mains
interference from `[nSamples x nChan]` data: sinusoids at the line frequency
and its harmonics, refitted in every window. It does not filter, so the signal
beside the line keeps its phase and a transient does not ring as it does
through the LFP's Butterworth notch (`LFP_NotchHz`).

1. Windows of `WindowSec`, half overlapping, Hann-weighted. All sums run over
   blocks of whole line cycles, made in one pass over `X`. The harmonics and
   their mirror images fall on the nulls of a whole-cycle sum, so each
   harmonic is measured apart from the others.
2. **Frequency.** In each window, the fundamental within `LineHz ±
   MaxDeviationHz` at which the line power is largest. The power is summed
   over the harmonics and the channels, each term divided by its own
   background. A window whose peak does not stand clear of the noise takes its
   neighbors' frequency, and a running median over `SmoothWindows` windows
   steadies the track.
3. **Amplitude and phase**, per channel: the Hann-weighted projection onto each
   harmonic at that frequency. The background is the same projection 3–6
   frequency resolutions away, where the Hann taper has nulls, so a strong line
   does not raise it. A window with part of its data missing borrows the
   nearest whole window's background. `Gate` scales each fit by its SNR (line
   over background).
4. The fits are crossfaded window to window with the Hann taper (the weights
   sum to 1) and subtracted.

**Channels.** Channels recorded together see one mains frequency, so it is
estimated from all of them at once. The channels with the most line set it,
and a quiet channel never searches its own neural signal for a frequency.
Amplitude and phase are always per channel, so no channel is given another
channel's sinusoid. What is subtracted is the projection of the channel's own
signal, and with the default soft gate only as far as its line stands out of
its own background. A line-free channel keeps its signal, and a broadband
transient (no larger at the line than beside it) is not taken for line.
`PerChannel=true` gives each channel its own frequency, for channels not
recorded together. A channel whose background is a million times smaller, in
amplitude, than the largest in the same window holds nothing but rounding: a
channel that ICA or a reference emptied, such as the one a removed component
held alone. It takes no part in the shared frequency, which would otherwise
depend on that rounding. No recorded channel is that quiet: its noise is at
least the converter's step, about 0.2 µV.

| Option | Default | |
| --- | --- | --- |
| `Fs` | required | Hz |
| `LineHz` | `60` | the nominal line frequency (50 in Europe) |
| `Harmonics` | `1:3` | the harmonics removed (1 = `LineHz`); each below Nyquist |
| `WindowSec` | `2` | the fit window, stepping by half. Longer: finer estimates and a narrower band taken (about `2/WindowSec` Hz per harmonic), slower amplitude tracking. Rounded to whole blocks |
| `MaxDeviationHz` | `0.25` | how far the fundamental may be from `LineHz`; 0 = `LineHz` exactly |
| `Tracking` | `"window"` | a frequency per window; `"global"` one for all of `X` (short or quiet data); `"fixed"` `LineHz` |
| `SmoothWindows` | `5` | odd: the running median over the trusted windows' frequencies |
| `PerChannel` | `false` | each channel's own frequency (slower; weak on a quiet channel) |
| `Gate` | `"soft"` | each fit times `max(0, 1 - 1/SNR)`; `"hard"`: whole where SNR ≥ `MinSNR`, else none; `"none"`: always whole |
| `MinSNR` | `6` | dB, the hard gate's threshold |
| `Exclude` | none | `[k x 2]` rows of `X` left out of every fit (artifact periods); the line is still subtracted there, from the windows around them |
| `FirstRow` | `1` | the recording row of `X`'s first row, for running a recording in pieces |

`NaN` or `Inf` samples stay as they are and take no part in any fit. `Y` has
`X`'s class (single or double). Called as `X = removeLineNoise(X, ...)`, `X`
is overwritten in place.

**In pieces.** Windows and blocks lie on the recording's own grid. A piece read
with `info.MarginRows` extra rows on either side, and its `FirstRow`, gives
between the margins what one run over the whole recording gives (`Tracking`
`"window"` or `"fixed"`).

`info` holds the options as used (`WindowSec`, `HopSec`, `BlockSamples`), and
per window: `time` (the center, `(row-1)/Fs`), `frequency` (Hz, `[nWin x 1]`
or `[nWin x nChan]`), `trusted`, `fitted` (`[nWin x nChan]`), and `amplitude`
(the peak amplitude subtracted) and `snr` (dB), each `[nWin x nChan x
nHarmonics]`.

**Accuracy and speed.** The whole-cycle nulls sit at the nominal harmonics, so a
line `d` Hz off `LineHz` leaks at about `d/LineHz`. A steady line is removed
to about -80 dB on `LineHz` and -55 dB 0.1 Hz off. In recordings the limit is
the noise and the line's own changes within a window: a line whose amplitude
swings 30% over 7 s is removed to about 31 dB with 2 s windows, and to 40 dB
with 1 s. The work is one pass over `X` to sum the blocks and one to subtract,
in double a few hundred MB at a time; the search and fits use the block sums.
That is about 2 min per 64-channel hour at 30 kHz. Needs no toolbox.

### Common reference (CAR / CMR)

`ArtifactConfig.Reference` subtracts one global reference from every channel,
sample by sample, once, as each step reads the recording:

| `Reference` | Reference subtracted |
| --- | --- |
| `"none"` (default) | none: the recording as stored |
| `"car"` | common average reference: the mean across the reference channels (Ludwig et al. 2009, *J Neurophysiol* 101:1679) |
| `"cmr"` | common median reference: their median, which a large spike or artifact on a few channels cannot drag along |

It is applied in `readChunkUV` and `readWindowUV` (**`X = applyReference(X)`**),
so artifact detection, `noiseLevels` (the artifact fill), `toBin` (the
Kilosort4 `.bin`), `detectSpikes` and the app's views all see the referenced
signal, except the `"commonmode"` artifact detector, which looks for the very
mean the reference subtracts and so reads each chunk unreferenced. Each sample is referenced on its own, so chunk and window reads agree
exactly. **`mode = referenceMode()`** is `ArtifactConfig.Reference`. `readChunkUV(chunk, Reference=false)` and
`readWindowUV(offset, n, Reference=false)` return the recording as stored.
The reference is one of the
[denoising steps](#the-order-of-the-denoising-steps): by default it comes
last, after the line noise and the [ICA components](#ica-denoising).
`deriveSignals` computes the same reference (**`r = referenceTrace(X)`**, the
`[nSamples x 1]` trace `applyReference` subtracts) over the whole recording it
reads, a block of rows at a time, and subtracts it from the derived signals its
`referenceSignals` names: MUA and SPIKE by default, while the LFP is taken as
recorded, since the reference would take out the LFP every channel shares.
`toBin` writes the reference into the `.bin`, so `runKilosort` turns Kilosort4's
own `do_CAR` off (and `runSpikeInterface` keeps a sorter's own common reference
out), for `"car"` and `"cmr"` alike, and the recording is never
referenced twice. `readData` itself
returns the recording as stored.

#### Bad channels

A dataset's `BadChannels` are treated as if they had not been recorded. They
are left out of every step that works on the signals, as `ExcludeChannels` are,
and before any of them: the common reference, the ICA fit, artifact detection (and the
selection measure), spike detection (whatever `Spikes.Channels` says), the
sorter (dropped from the chanMap of Kilosort4 or a SpikeInterface sorter; they
stay in the `.bin`, so `n_chan_bin` is unchanged), and the Signals step, which
drops them from the kept channels (whatever `Signals.ExcludeHandling` says), so
no export holds them. The recording is never changed.
`ArtifactConfig.ExcludeBadChannels` does not decide this: it only lets a run
find the bad channels of a dataset whose list was never set (below).

**`[ch, bad] = excludedChannels()`**: `ExcludeChannels` and the bad channels,
sorted; `bad` alone is the bad channels. Every step reads its channels from
here.

**`[tf, info] = prepareBadChannels()`** settles them: with
`ExcludeBadChannels` on and the list never set (`BadChannelsSource ""`), it
takes the channels `suggestReferenceExclude(Excluded=ExcludeChannels)` finds
(the noise floor of the recording as it is, outside `ReferenceBadLow` to
`ReferenceBadHigh` times the median), marks them `"suggested"` and writes the
manifest. `prepareReference` calls it first, so every streaming entry point and
`deriveSignals` settle them before they read, whatever the reference; the
pipeline also calls it before it picks the Signals, Spikes and sorter channels.
A suggestion that would leave fewer than `MinReferenceChannels` (5) channels
is not applied (`EphysDataset:prepareBadChannels:SuggestionNotApplied`). A
dataset without its recording is left alone.

**`ch = referenceChannels(Exclude=)`**: the channels the reference is taken over,
which is every channel except `excludedChannels()` (`ExcludeChannels` and the
[bad channels](#bad-channels) in force) and `ReferenceExclude`; while the
[local reference](#local-reference-a-channel-per-shank-or-probe) is on, only
the channels of its groups. A channel
left out is still referenced; it only stays out of the average. `Exclude`
(recording channels, default none) leaves more out: `deriveSignals` passes the
columns the Signals step lists bad, which it replaces by interpolation.
`referenceTrace(X, Exclude=)` takes the same option. `X` must hold every
amplifier channel of the recording: a reference channel beyond its columns is
an error (`EphysDataset:applyReference:BadChannels`), not dropped silently.

**`[bad, info] = suggestReferenceExclude(Name=Value)`** applies the paper's
rule: a channel is good when its noise floor lies between
`ReferenceBadLow` (0.3) and `ReferenceBadHigh` (2) times the **median** noise
floor across the channels (not the paper's mean, which a few floating channels
could push up far enough to put every good channel below 0.3x). Dead or
shorted sites fall below that band; broken or
high-impedance sites (typically 3-6x) rise above it. The noise floor is the
robust SD (1.4826 x MAD) of the **unreferenced** signal above `CutoffHz`
(default `NoiseBandHz`, 300 Hz), measured on `MaxChunks` (default 8) chunks
spread over the recording. Spikes and artifacts barely move it, as with the
paper's SD after removing threshold crossings. The channels already out
(`Excluded`, default `excludedChannels()`) are neither
counted in the median nor suggested. Options: `Low`, `High`, `CutoffHz`,
`MaxChunks` (`Inf` = every chunk), `Excluded`, `ProgressFcn`. `info` holds `sigma`,
`ratio`, `medianSigma`, `low`, `high`, `cutoffHz`, `bad`, `excluded`,
`channelNames`, `nChunks` and a one-line `summary`. The function changes
nothing.

**`tf = prepareReference()`** runs at the start of every streaming entry
point (`toBin`, `artifactIntervals`, `analyzeArtifacts`, `noiseLevels`,
`detectSpikes`), before any chunk is read. With a reference on and
`ReferenceExcludeSource` still `""` (never set), it takes the suggestion,
marks it `"suggested"` and writes the manifest. A suggestion that would leave
fewer than `MinReferenceChannels` (5) channels in the reference is not
applied: it warns (`EphysDataset:prepareReference:SuggestionNotApplied`),
leaves no channel out, and still marks the list `"suggested"`, so it is not
worked out again on every read. A list set by hand
(`"manual"`) is never replaced. A reference over fewer than
`MinReferenceChannels` (5) channels warns
(`EphysDataset:prepareReference:FewChannels`), because one large unit can
then dominate the average. A reference over no channel at all is an error
(`EphysDataset:applyReference:NoChannels`), and so is one over a single
channel (`EphysDataset:applyReference:TooFewChannels`): that channel would be
subtracted from itself (zeros) and mirrored, inverted, onto every other.

**`r = referenceInfo()`** is the reference the streamed reads subtract:
`mode`, `channels`, `local` while the local reference is on, and `ica`
(`icaRecord`) while ICA is on. `referenceInfo(Until=step)` is what a read
with that `Until` takes: the steps placed at or after `step` are left out of
it. The automatic detection records `referenceInfo(Until="Detection")`.
`toBin` records it in `info.reference` and in the sidecar's `reference`,
`spikesToMat` in `detected.reference`, and both, with `toMat` and the sorters,
in the manifest's [processing block](#dataset-manifest). The pipeline's
artifact-interval cache is keyed on the reference channels as well as the
config.

The adaptive weighted CAR (`Reference` `"wcar"`) was removed. A dataset still
set to it stops in `prepareReference`, before anything is suggested or
written, and in any referenced read, with an error that says so
(`EphysDataset:applyReference:BadMode`); choose `"none"`, `"car"` or `"cmr"`.
Records made with it (a `.bin` sidecar, a manifest's processing block) still
read.

### Local reference (a channel per shank or probe)

With `ArtifactConfig.LocalReference` on (the pipeline config's
`Reference.Local`), every referenced read first subtracts a **local
reference**: for each group of `LocalReferenceMap`, the group's reference
channel, as recorded, from every channel of the group, sample by sample.
A group is normally a shank of the probe (one reference per shank) or the
whole probe (one reference for every shank); the reference channel can sit on
the shank, on another shank, or off the probe (a separate reference wire
recorded on an amplifier channel). The common reference of
`ArtifactConfig.Reference` (CAR or CMR) is then taken over
the locally referenced channels and subtracted after it; with `Reference`
`"none"` the local reference is the only one. A channel in no group (a site
that is not connected, a channel off the probe) keeps the recording's own
reference, so it stays out of the common average (`referenceChannels`),
though the common reference is still subtracted from it. With the local
reference alone, artifact detection also tests the recording as stored for
common-mode artifacts (`CommonModeUnreferenced`), since the local reference
cancels an artifact that a whole shank shares.

```matlab
ds.LocalReferenceMap = struct('reference', {17, 49}, 'channels', {1:32, 33:64});   % one per shank
ds.LocalReferenceProbe = ds.ProbeFile;
ds.ArtifactConfig.LocalReference = true;
X = ds.readChunkUV(plan(1));   % each shank minus its reference, then the common reference
```

**`X = applyLocalReference(X)`** subtracts it (nothing while
`LocalReference` is off). `X` holds every amplifier channel of the recording
in recording order. The reference columns are taken before any column is
changed, so a reference channel that is itself in another group is subtracted
as recorded. `applyReference` calls it first, so `readChunkUV`,
`readWindowUV` and `deriveSignals` (for the signals `referenceSignals`
names) all take it the same way. Each sample is referenced on its own, so
chunk and window reads agree exactly.

A reference channel in its own group becomes all zeros. **`ch =
localReferenceZeroed()`** lists those channels, and `excludedChannels()`
counts them as bad channels while `LocalReference` is on: they stay out of
the common reference, artifact
detection, spike detection, the sorter's chanMap and the derived signals (the
Signals step drops them). The recording is never changed.

**`[p, notes] = localReferenceProblems(ProbeFile=, Map=)`** says, a sentence
per problem, why the map cannot be used: no group assigned; a channel past the
recording's channel count; a reference channel that is excluded or bad (it
would carry its fault onto its whole group); a map drawn on another probe
(`LocalReferenceProbe` and `ProbeFile` name different files); a channel on
the probe, its site connected and not left out of every step, in no group
(every shank needs a reference; the channels are named with their shank,
`kcoords`). `notes` says what could not be checked (no readable probe).
`ProbeFile` defaults to the dataset's own, else `LocalReferenceProbe`; `Map`
checks a draft in place of the dataset's map. `prepareReference` calls it
while `LocalReference` is on and stops on a problem
(`EphysDataset:LocalReference:Problems`); `applyLocalReference` with no map
is an error (`EphysDataset:LocalReference:NotSet`). The pipeline's plan
stops on the same problems before any step (status `error: local
reference`).

**`M = EphysDataset.normalizeLocalReferenceMap(M)`** (static) gives a map
its one form (also from a cell array of groups, or channels as text such as
`"1-16"`): channels sorted, groups ordered by their first channel. A channel in
two groups, two groups with one reference, or a group without channels is an
error (`EphysDataset:LocalReference:Bad`); setting `LocalReferenceMap` runs
it.

`referenceInfo()` holds `local` (the map) while it is on, and its record
(`referenceRecord`) the groups as compact lists, so the `.bin` sidecar, the
spikes file, the derived signals' files and the manifest's processing block
say what was subtracted; `deriveSignals` writes `info.<TYPE>.reference` as
`"local"` or `"local+car"` (`"local+cmr"`). The sorting
record notes `bin_local_reference`. Kilosort4's `do_CAR` is turned off only
for a common reference in the `.bin`; with the local reference alone it stays
as configured.

### ICA denoising

With `ArtifactConfig.ICA.Enabled` on, every read of the recording takes out the
independent components you chose, at its place in the
[order of the denoising steps](#the-order-of-the-denoising-steps) (by default
after the line noise and before the local and the common reference).
The ICA model is fitted once per recording on a sample of it, and each dataset
keeps its own choice of components in its manifest. It is off by default; the
pipeline config's [`ICA` section](EphysPipeline.md#sections) and the
[Artifacts tab](EphysPipelineApp.md#artifacts) of the app (its ICA denoising
panel, and the [ICA components window](EphysPipelineApp.md#ica-components)) set it.

**Model.** `icaFit` finds an unmixing matrix `U` (components x channels) and a
mixing matrix `A` (channels x components), with `U * A = I`. Rows are samples.
Taking out the components `R` is

```text
X_clean = X - X * U_R' * A_R'          U_R = U(R, :),  A_R = A(:, R)
```

`icaProjection(model, R)` gives `U_R`, `A_R` and the matrix
`P = I - A_R * U_R`, so that `X_clean = X * P'`. No mean is subtracted: the
projection is linear and memoryless, so a sample's result depends on that
sample only, not on how the recording is cut into chunks. A channel the model
was not fitted on (an excluded or bad channel) passes through unchanged.

**Distance taper.** A component's mixing column `A(:, k)` says how much of it
each channel carries, and it is taken out of every channel in that amount.
`ICA.TaperUm` (0, the default: no taper) keeps a removal local instead: each
removed component is taken out in full at its peak site, the channel of its
largest mixing weight, and less with distance from there. Its column is
multiplied, channel by channel, by

```text
T(i, k) = exp(-d(i, p_k)^2 / (2 * TaperUm^2))      p_k: the peak channel of component k
```

where `d` is the distance in µm between the two sites on the probe the dataset
is laid out on (`ProbeFile`, else `DefaultProbeFile`). That is 61% of the share
at `TaperUm`, 14% at twice it and 1% at three times. A channel off the probe,
and every channel of a component whose peak is off it, loses the whole share
(`T` = 1). `U_R` is not changed. A tapered `P` is no longer a projection
(`P * P` is not `P`): it subtracts each component's estimate where it is
strong. The taper applies to every removed component, so a broad one (the
common reference, line noise) is left partly in place far from its peak; keep
the taper off, or wider than the probe, when you remove such components.
Changing it keeps the model and the components chosen; it changes `icaHash`,
the records and the outputs' hashes.

`icaProjection(model, R, TaperUm=t, Positions=xy)` gives the tapered `A_R`
and `T` (its fourth output), `xy` being `[nChannels x 2]` site positions of
the fitted channels (`NaN` off the probe). **`t = icaTaper(st)`** is what the
reads give it (`t.um`, `t.xy`); **`k = icaTaperKey()`** is what the hashes hold
(`TaperUm` and every channel's site; `[]` while there is no taper). Both read
the probe through **`[L, file] = probeLayout()`**, `channelLayout` of the probe
in use, read again only when the file changes.

**Order of operations.** ICA is one of the three
[denoising steps](#the-order-of-the-denoising-steps), with the line noise and
the reference, that every read takes in `ArtifactConfig.DenoiseOrder`'s order:
by default the line noise, then ICA (`applyICA`: the components `ICARemove`
taken out of the fitted channels), then the local and the common reference.
The model is fitted on the recording as the steps before ICA leave it, and
`readChunkUV(chunk, Until="ICA")` reads it so.

`applyICA` applies the projection with separate element-wise multiply and
subtract operations, never a matrix product, whose rounding can depend on the
number of rows. Its help says that a row of the result is the same, to the last
bit, whatever rows are read with it. That holds for this read path only, not
for `X * P'`, where `icaProjection`'s help says the rounding can differ. It has
not yet been confirmed by a MATLAB run; the test suites assert it with
`isequal`. `X = applyICA(X)` takes `[nSamples x nChannels]` double or single
data with every amplifier channel, in recording order, and gives it back in
the same class.

#### The fit

**`st = prepareICA(Name=Value)`** fits the model (`[]` while ICA is off) and
settles the choice of components. The streaming entry points (`toBin`,
`artifactIntervals`, `analyzeArtifacts`, `noiseLevels`, `detectSpikes`) and
`deriveSignals` call it before they read, so a process-pool worker gets the state
with the dataset (`ICAState`) and never fits it again. With the detection
placed before ICA, the detection the fit takes is held with the dataset
too (`HeldDetection`, [`fillPeriods`](#where-the-automatic-detection-reads)),
so no worker detects.

- **Channels.** All channels but `excludedChannels()`: `ExcludeChannels` and the
  [bad channels](#bad-channels), which are settled first. At least two
  must be left.
- **Shank by shank.** `ICA.Groups` `"shank"` (`"all"`, the default, fits every
  channel together) fits each shank of the probe the dataset is laid out on on
  its own (`ProbeFile`, else `DefaultProbeFile`; the shanks are its `kcoords`).
  A component is then made from one shank's channels and removed from those
  only, so an artifact on one shank cannot leak into the others. The model is
  the shanks' models side by side: `st.groups` (the shank numbers), `st.group`
  (each component's shank) and `st.channelGroup`, with `icaFit`'s other fields
  ([below](#the-two-methods)). The channels off the probe are fitted together
  as one more group; without a probe, or with one shank, every channel is
  fitted together. `NumComponents` then counts per shank, and the sample
  takes 30 x channels^2 rows of the largest shank.
- **The sample.** Segments of `ICA.FitSegmentSec` (2 s) spread evenly over the
  recording, enough of them for `max(ICA.FitSamples, 30 x channels^2)` rows
  (`FitSamples` 2^20, about 35 s at 30 kHz). A recording shorter than that is
  used whole, cut into whole segments. Each segment is read as stored (no ICA, no
  reference, the line noise still in), filtered with a zero-phase 4th-order
  Butterworth filter (`filterContinuous`) and trimmed back to the segment: a
  high-pass at `ICA.FitHighpassHz` (1 Hz; 0 = none), a low-pass at
  `ICA.FitLowpassHz` (0 = none, the default), or a band-pass between them when
  both are set (the low-pass must then be above the high-pass, and both below
  the Nyquist frequency). Each read is padded on both sides, where the filter's
  memory of an edge has fallen to 1e-6. The segments stay contiguous, so the
  spectra of the measures are taken within them.
- **Filtering the sample, not the data.** Only the fit sample is filtered: the
  components are removed from the broadband read. A high-pass keeps slow drifts
  from steering the fit. A low-pass fits the model on the slower activity only
  (LFP-band artifacts, movement, line noise), so that spikes do not steer it.
  The [measures](#the-measures-and-the-suggestion) are taken on the filtered
  sample, so a low-pass below 6 kHz lowers `spikeBand` (at 300 Hz or below it is
  about 0, and `icaSpikeLike` flags no component), and the line harmonics above
  it no longer count in `lineRatio`.
- **Artifact periods left out.** The rows inside `ManualArtifacts` are
  left out of the fit and used for the `artifactRatio` measure. The
  automatically detected periods are left out too while the detection is on
  and placed before ICA in the order
  ([Where the automatic detection reads](#where-the-automatic-detection-reads)):
  the fit then finds them first (`fillPeriods`: the detection held or
  cached, else a new one), reads its sample with them filled, and
  `fit.detected` is `true`. Every read after ICA takes the components out
  of the filled recording too, so `artifactRatio` says little of them. In
  the default order the detection reads the
  ICA-denoised recording, so it cannot come first, and only the manual
  periods are left out.
- **Memory.** On Windows, the rows x channels in double, four times over, are
  compared with 80% of the largest array MATLAB can make. A sample that does not
  fit is an error (`EphysDataset:prepareICA:Memory`) that names `ICA.FitSamples`.
  The model is never fitted on fewer rows than asked.
- **Random access.** Fitting needs a reader with `readWindowUV`
  (`EphysDataset:prepareICA:NoRandomAccess`). Reading with a model already held
  or kept in the file does not.
- **Start.** Nothing is random: `icaFit` starts from the identity, so the same
  sample gives the same model.
- **Convergence.** `ICA.Tolerance` is the fit's convergence threshold, `icaFit`'s
  `Tolerance` (`NaN`, the default: the method's own, 1e-7 for Picard and 1e-6
  for RICA, `icaSolverDefaults`). The method's own typed in, as the app stores
  it when **Method's default** is unticked and the number left as shown, is the
  same fit as `NaN`, so it keeps the model. A fit that does not get below it is the error
  `icaFit:NotConverged` ([below](#the-two-methods)); a larger value stops the
  fit sooner. `ICA.MaxIterations` is how many iterations the fit may take
  before it is that error, `icaFit`'s `MaxIterations` (`NaN`, the default: the
  method's own, 500 for Picard and 1000 for each of RICA's fits). A fit stops
  where it converges, so the limit changes no model that converged: it is not
  in the fingerprint, and changing it keeps the models already fitted.
- **A fit that did not converge.** `ICA.KeepUnconverged` (`false` by default)
  is `icaFit`'s `KeepUnconverged`. Off, such a fit is the error above and
  nothing is kept. On, its model is kept as the fit left it, with
  `st.converged` `false`, the reason in `st.convergence.message` and the warning
  `icaFit:NotConverged`; it is cached and used as any other. Its components may
  not be fully separated, so review them before removing any. Such a model is
  used only while `KeepUnconverged` stays on and `MaxIterations` is the limit it
  was fitted under: change the limit (it may then converge) or turn the option
  off, and it is fitted again, which gives a new model with a key of its own and
  voids the choice made on it. A model that converged is the same either way,
  so the option is in no fingerprint or hash.
- **CPU or GPU.** `ICA.Device` (`"cpu"`, the default, or `"gpu"`) is where
  Picard's fit runs, `icaFit`'s `Device` ([below](#on-the-gpu)). RICA always
  runs on the CPU. The model records where it ran (`options.Device`), and the
  pipeline's log says *on the GPU* for a model fitted there.

Options: `Refresh` (fit again), `Cache` (`true`: read and write `<Name>_ica.mat`),
`ProgressFcn(done, total, message)` before each segment, before the fit, during
it (every Picard iteration; rica only before each of its fits) and before the
components are measured (it may throw to abort; `done / total` never goes back,
the sample is its first quarter and the fit the rest; a `ProgressFcn` of four
arguments also gets `info`, with `info.phase` `"sample"` or `"fit"` and
`info.fraction`, 0 to 1 within that phase), and `Model`, a model fitted elsewhere (a struct with
`icaFit`'s `U` and `A` for the channels the fit would take), used in place of a
fit, and `ArtifactPeriods` (`[]`: detect), the automatic periods to leave out
while the detection is placed before ICA, as an `[n x 2]` list in seconds or
a function that returns one when a fit needs it (the pipeline passes its
cached detection). The ICA options are checked first (`EphysDataset.validateICA`: a value out
of range is `EphysDataset:ICA:Bad`). `st` holds `icaFit`'s model (below) plus `key`, `fingerprint`, `inputs`,
`channels` (the recording channels fitted, the columns of `U`), `fit` (`segments`,
`segmentSamples`, `samplesWanted`, `starts`, `excludedIntervals`, `detected`,
`highpassHz`), `seconds` and `created`.

#### The two methods

**`model = icaFit(X, Fs=, Method=, Name=Value)`** (a function in `pipeline/`)
fits the sample `X`, `[nSamples x nChannels]`, already high-passed. Some steps
are MATLAB's and some are this repository's:

1. Center and whiten to the numerical rank. `pca` is MATLAB's (Statistics and
   Machine Learning Toolbox); the centering, the scaling to unit variance and
   the rank cut are this repository's.
2. Rotate the whitened sample to independence, from the identity:
   - `"picard"` (the default): **Picard-O**, from Picard's MATLAB code, which is
     bundled (below). Picard is the maximum-likelihood ICA of Ablin,
     Cardoso & Gramfort 2018, "Faster independent component analysis by
     preconditioning with Hessian approximations", *IEEE Trans. Signal
     Process.* Its orthogonal mode, Picard-O ("Faster ICA under orthogonal
     constraint", ICASSP 2018), is the one meant for data whitened beforehand: the
     rotation stays orthogonal. The help of `icaFit` states its score function as
     `tanh` (the log-cosh density), with each component's sign of
     non-Gaussianity re-estimated at every iteration, so sub-Gaussian sources (a
     sinusoid) are found as well as super-Gaussian ones (spikes, movement
     artifacts). `icaFit` calls `picard` with `mode='ortho'`, `whiten=false`, the
     identity as start, 500 iterations at most and `tol` 1e-7.
   - `"rica"`: MATLAB's `rica` (Statistics and Machine Learning Toolbox;
     reconstruction ICA) with the `'logcosh'` contrast, `Lambda` 10, no
     standardizing and the identity as start, 1000 iterations at most and
     `GradientTolerance` 1e-6. `rica` is MATLAB's. Two steps are additions of this
     repository: `rica`'s contrast favors super-Gaussian sources only, so the fit is
     repeated from its own weights with `NonGaussianityIndicator` -1 on the
     features of kurtosis below 3, until those signs settle (5 fits at most); and
     `rica` does not keep its weights orthonormal, so they are replaced by the
     nearest orthonormal matrix (the polar factor, by SVD), as the components of
     whitened data are uncorrelated.
3. `U` is the rotation times the whitening, and `A = pinv(U)`. Components are
   ordered by the share of the sample's variance they explain, largest first, and
   the sign of each is such that its largest mixing weight is positive.

`"picard"` needs Picard on the path. Its MATLAB code is bundled in
`toolboxes/picard_matlab`, and `usePicard` puts it on the path. It looks in
`PICARD_DIR` first (the folder holding `picard.m`, or a checkout of the
repository), then in the bundled copy, then in a checkout named `picard` beside
this repository's folder (or beside the folder above it). Without it (the
bundled folder removed), `Method="picard"` is the error `icaFit:NoPicard`, which
says what to do; `"rica"` without the toolbox is `icaFit:NoRica`. See
[Dependencies](README.md#dependencies).

**Convergence is an error, unless kept.** A fit that did not converge is
`icaFit:NotConverged`, unless `KeepUnconverged=true`: then `icaFit` returns the
model as the fit left it (the rotation after the last iteration; RICA goes on
with its fits from the weights it reached), measured as any other, with
`model.converged` `false`, why in `model.convergence.message` and the warning
`icaFit:NotConverged`. RICA's weights singular stay an error either way: there is
no rotation to keep. Picard returns no flag, so `icaFit` works out Picard-O's
stopping quantity (the largest entry of the projected relative gradient) from the
returned solution and compares it with the tolerance; `model.convergence` holds
the value. For `rica` a convergence warning, the iteration limit, singular weights
or signs that did not settle are not converged. The iteration limit and tolerance
are options of `icaFit` (`MaxIterations`, `Tolerance`; `icaSolverDefaults(method)`
gives each method's own). The pipeline passes
`ICA.MaxIterations` and `ICA.Tolerance` (`NaN`: the method's own), so a fit
that does not converge is fixed there by a larger iteration limit (2000, say,
for a fit that was still getting closer), a larger tolerance (ten times at a
time: Picard 1e-6, then 1e-5) or a larger fit sample. Picard's progress names
the iteration and how close it is (*iteration 480 (at most 500), gradient
3.1e-07 (done below 1e-07)*), which tells the two apart. Or, to review the
components as the fit left them, set `ICA.KeepUnconverged` (above).

**Rank.** The numerical rank is the number of principal directions of the
centered sample whose RMS is above `RankTolerance` = `30 * nChan * eps` times the
size of the samples (the largest absolute value of the fit rows, or the largest
direction's RMS when larger), so rounding does not count as a direction. A recording of lower rank
(one channel the sum of the others, an average-referenced recording) is not an
error: the null directions are left out, `model.rank` says how many directions
were fitted, and `U` maps the null directions to 0, so every projection leaves
them as they are. `NumComponents` (`NaN`: the rank) can ask for fewer, never
more (`icaFit:NumComponents`). A sample with no variance is `icaFit:Rank`, and
`rica` weights that do not match its own transform are `icaFit:Rica`.

**Groups.** `icaFit(X, ..., Groups=g, GroupName="shank")`, `g` a number per
channel (`NaN` allowed: those channels together, as one more group), fits each
group's columns on its own: its own rank, whitening and rotation. `U` and `A`
are block-diagonal (exactly 0 off each component's group), `U * A = I` still
holds, and each group's rows are those a fit of its columns alone gives. The
components of all the groups are ordered together by variance explained.
`breadth` and `carCorr` are measured within the component's group (`NaN` for a
group of one channel, so the global rule never suggests it). `NumComponents` is
per group and capped at its rank; a group without variance has no component.
The model adds `groups`, `channelGroup`, `group` (each an index into `groups`)
and `groupFits` (each group's rank, convergence and solver), and a fit that does
not converge names its group (*Shank 2 (2 of 4): Picard did not converge ...*).
One group (or `Groups` `[]`) is the model without `Groups`, bit for bit.

**Picard's loop.** `icaFit` runs Picard-O through a copy of Picard's own loop
(`picardoProgress`, private to `pipeline/`). It differs from Picard's in three
ways: it reports every iteration (`ProgressFcn`), it runs on the CPU or the GPU
(below), and it sums the loss over the whole sample at once rather than one
component at a time. The loss is most of an iteration's time on the CPU (the line
search evaluates it at every try), and the whole-sample sum is about 1.7 times
faster (a 64-channel fit: 85 s instead of 107 s). It is the same loss up to
rounding, so the model is Picard's.

#### On the GPU

`ICA.Device = "gpu"` (`icaFit`'s `Device`) runs Picard's iterations on an NVIDIA
GPU through the Parallel Computing Toolbox (`gpuArray`), in double precision. The
whitening and the measures stay on the CPU. It is much faster: on an RTX 4090,
the fit of a 64-channel recording (2^20 rows) took 9 s, against 85 s on the CPU
(8 threads).

- **The same model, to rounding.** The GPU's `U` differs from the CPU's in the
  last digits (1.5e-14 of the largest weight for that recording); it is not the
  same bit for bit. On one device, a sample gives the same
  model every time. The key is a hash of `U`, so a model fitted again on the
  other device has another key and voids the choice made on the old one
  ([the model file](#the-model-file)), as a fit on another machine does.
  `Device` is not in the fingerprint: changing it keeps the models already
  fitted, and no output turns stale.
- **No GPU.** Where MATLAB finds no GPU it can use (`canUseGPU`: no Parallel
  Computing Toolbox, or no supported NVIDIA GPU), the fit runs on the CPU with
  the warning `icaFit:NoGPU`, and the config's `validate` warns as well. When the
  GPU fails during the fit (a `parallel:gpu` error, such as its memory running
  out), the warning is `icaFit:GPUFailed` and the fit runs again on the CPU. On
  Windows the NVIDIA driver may instead spill into the computer's memory when the
  card's is full: the fit slows down, with no error.
- **RICA** runs on the CPU whatever `Device` says (`rica` takes no `gpuArray`).
- **Memory.** About five copies of the whitened sample on the card (64 channels
  x 2^20 rows: about 3 GB). A Kilosort4 sort running at the same time shares the
  card.

#### The measures and the suggestion

`model.measures` has one value per component for:

| Measure | What it is |
| --- | --- |
| `varShare` | the share of the sample's total variance the component carries |
| `breadth` | the participation ratio of its mixing column, `(sum a^2)^2 / (nChan * sum a^4)`: 1 when every channel has the same weight, `1/nChan` when one channel holds it all |
| `kurtosis` | of its time course on the fit rows (3 for a Gaussian; larger is spikier) |
| `lineRatio` | its power at `LineHz` and each harmonic below Nyquist, over the mean power of the neighboring bins (3 to 10 bins away): about 1 to 2 for a source without line noise. Taken from `pwelch` spectra within each segment. `NaN` without a usable `LineHz` |
| `carCorr` | the correlation of its time course with the sample's mean across channels. `NaN` when that mean is zero to rounding (an average-referenced recording) |
| `artifactRatio` | the share of its energy inside the manual artifact periods, over the share of rows they make up: about 1 for a component that is the same in and out of them, large for one that lives in them. `NaN` without manual periods in the sample |
| `spikeBand` | the share of its power (from the same `pwelch` spectrum as `lineRatio`, the DC bin left out) between 300 Hz and 6 kHz, or half the sample rate when that is lower: 0 to 1. `NaN` when the sample rate is too low. A model fitted before this measure was added lacks it until it is fitted again (`prepareICA(Refresh=true)`); nothing is fitted again by itself, and the choices saved on that model stay valid |

`model.channelShare` (`[nChan x nComp]`) is the share of each channel's variance
that each component carries. The measures are those of the fit sample, as
filtered ([The fit](#the-fit)): with `ICA.FitLowpassHz` set, `spikeBand` and
`lineRatio` see only what the low-pass lets through. Changing
`LineHz` keeps the model, so its `lineRatio` stays that of the `LineHz` it was
fitted with (fit again with `Refresh=true` to change it).

**`[remove, why] = icaSuggest(model, rules)`** returns the components that pass
at least one rule, and for each a sentence naming the rule and the measures. The
rules, and the defaults the pipeline config holds (`ICA.Suggest_*`,
`EphysDataset.defaultICA()`), with `NaN` for a rule that is off:

| Rule | Passes when | Default |
| --- | --- | --- |
| `global` (`Suggest_Breadth`, `Suggest_CarCorr`) | `breadth >= Breadth` and `abs(carCorr) >= CarCorr`: a component spread evenly over the channels that follows their common average, as the reference electrode or volume-conducted movement or muscle noise does | 0.8 and 0.8 |
| `line` (`Suggest_LineRatio`) | `lineRatio >= LineRatio`: mains pickup | 10 |
| `kurtosis` (`Suggest_Kurtosis`) | `kurtosis >= Kurtosis`: a spiky source | off |
| `artifact` (`Suggest_ArtifactRatio`) | `artifactRatio >= ArtifactRatio`: a component that lives in the manual artifact periods | off |

These thresholds are starting values. The rules were checked on synthetic mixtures
only, so tune them on your recordings, and look at what they suggest before you
trust it. Every rule off suggests nothing; an average-referenced recording has
no `carCorr` (`NaN` when the mean's RMS is not above the rank's rounding level),
so the `global` rule never passes on it.

**`[k, why] = icaSpikeLike(model, Breadth=0.25, SpikeBand=0.5)`** returns the
components that look like a neuron rather than shared noise: local (`breadth`
at most `Breadth`, so on about a quarter of the channels or fewer) and with at
least `SpikeBand` of their power in the spike band. `k` is a sorted row vector
of their numbers (empty when there are none), and `why` has a sentence for each,
for example *local (breadth 0.13) and 96% of its power in the spike band*.
Removing such a component takes a unit's spikes out with it, so this is a list
to keep out of the removal, or to look at; it is not one of the rules above, and
`icaSuggest` is unchanged. A model without `spikeBand` flags nothing. The ICA
components window uses it for its amber warning.

```matlab
[k, why] = icaSpikeLike(st);                     % which look like neurons
drop = setdiff(icaSuggest(st, rules), k);        % keep them out of the removal
```

#### The choice of components, per dataset

Components are numbered per model, so the choice belongs to one dataset and one
model. Three properties hold it, and the manifest's [`ica`
block](file-formats.md#dataset-manifest) saves it:

| Property | Meaning |
| --- | --- |
| `ICARemove` | the component numbers removed from every read (sorted, unique; none = nothing removed) |
| `ICARemoveSource` | where it came from: `""` (never chosen), `"suggested"` (`icaSuggest` under `Selection` `"auto"`) or `"manual"` (chosen by hand: the app's **ICA components...** window, or a script) |
| `ICAModelKey` | the key of the model it was chosen on (`""` when there is no choice) |

`ICA.Selection` says what happens to a dataset whose components were never
chosen (`ICARemoveSource` `""`):

- `"manual"` (the default): nothing is removed until someone chooses. Reads
  return the recording without ICA, and no model is fitted for them. A step that
  writes an output (`toBin`, `artifactIntervals`, `detectSpikes` and
  `deriveSignals` when it derives a signal that takes ICA) checks before the fit
  and again after it, and stops before it writes anything
  (`EphysDataset:ICA:Problems`, from `icaProblems`). `analyzeArtifacts` and
  `noiseLevels` do not stop; they read without ICA.
- `"auto"`: the first read fits the model, `icaSuggest` fills `ICARemove` (marked
  `"suggested"`) and the manifest is written. A choice already made is kept.
  A suggestion that a refit voided is suggested again. A choice made by hand
  that a refit voided is never replaced by a suggestion: nothing is removed, and
  the dataset waits, with the writers refusing, until a person chooses again.

**Choosing from a script**, as `prepareICA`'s help gives it: fit first, then set
the three properties, then write the manifest:

```matlab
st = ds.prepareICA();
ds.ICARemove = [1 3];
ds.ICARemoveSource = "manual";
ds.ICAModelKey = st.key;          % the components are those of this model
ds.writeManifest();
```

`ICARemove` is sorted and made unique when set. To say that you looked and want
nothing removed, set `ICARemove = double.empty(1, 0)`, `ICARemoveSource =
"manual"` and `ICAModelKey = st.key`.

**`p = icaProblems()`** returns a sentence per problem a run would stop on: the
model is not fitted and the reader cannot read a window; components chosen on
another model than the one a run takes; a hand-made choice a refit voided under
`"auto"`; `Selection` `"manual"` and nothing chosen; a component number the
model does not have. It is cheap: it never fits or loads the model, and reads
only the small variables of `<Name>_ica.mat`. When the model must still be
fitted its key is not known, so a voided choice shows only after the fit, which
is why the writers check again then. It does not report an option out of range:
the config's `validate` does, and `prepareICA` refuses it. It is empty while ICA
is off. The pipeline's plan and run
check stop on the same problems (row `error: ICA`).

**`[p, notes] = icaProblems()`** also returns what stops nothing but you should
know, as sentences (the pipeline's plan adds them to the row's Note). With one
output it is a warning instead
(`EphysDataset:icaProblems:LocalReferenceNotCleaned`, once per MATLAB session
for a dataset as it stands). It says so when ICA comes before the reference in the
denoise order and a [local reference](#local-reference-a-channel-per-shank-or-probe) channel is not in the
model. A reference channel in its own group is left out of the fit, so ICA does
not clean it: what ICA removes from the group's other channels is still in the
reference channel, and comes back, inverted, when that channel is subtracted
from them. To avoid it, put `"Reference"` before `"ICA"` in
`ArtifactConfig.DenoiseOrder` (the app's **Denoise order**), then fit the model
again (**Fit again**, `prepareICA(Refresh=true)`) and choose its components
again: components chosen by hand otherwise keep the old model.

**`h = icaHash()`** is `""` while ICA is off or `ICARemove` is empty, else a hash of
`ICAModelKey` and `ICARemove`. It is a pure query of the properties: it fits and
settles nothing, so call `prepareICA` first where that matters. **`tf = icaOn()`** is `ArtifactConfig.ICA.Enabled`.
**`r = icaRecord()`** is the projection as it is recorded (`enabled`, `method`,
`key`, `remove`, `source`, `channels`, `UR`, `AR`, `options` and
`varianceRemoved`), which `referenceInfo()` carries.

#### The model file

`<outputFolder>/<Name>_ica.mat` ([format](file-formats.md#ica-model-name_icamat))
holds the model. It is not a disposable cache: it is the record of what the
component numbers in the manifest mean, so keep it with the manifest. It is
reused while its fingerprint matches: the reader, the recording files (names,
modified times), sample count, rate and channel count, the channels fitted, and
`ICA.Method`, `NumComponents`, `FitHighpassHz`, `FitSegmentSec`, `FitSamples`
and `Tolerance` (only when it is set: not `NaN` and not the method's own, which
fits the same model, so a model fitted before the option existed, with `NaN` or
with the method's own typed in, is reused and keeps its key), `Groups`
while it is `"shank"`, with the probe's path and each channel's shank (a probe
written again with other shanks is fitted again), and `FitLowpassHz` while it
is not 0 (so a model fitted before the option existed is reused and keeps its
key). Changing the manual artifact periods,
`MaxIterations`, `KeepUnconverged`, `Device`, `TaperUm`, `Selection`, `LineHz` or the
`Suggest_*` rules keeps the model, all but a model kept though its fit did not
converge: that one is reused only while `KeepUnconverged` is on and
`MaxIterations` is unchanged ([above](#the-fit)).

The fingerprint alone decides whether the file is reused without a fit. The
model's **key** names the model itself: a hash of the fingerprint, how the model
was made, the channels fitted and the unmixing matrix `U`. A model fitted again
(the file deleted, `Refresh`, another machine or MATLAB release) keeps its key,
and the choice made on it, only if it reproduces `U`. Any other model has
another key, and that **voids the choice**: `ICARemove` goes back to none and
`ICARemoveSource` to `""`, with the warning
`EphysDataset:prepareICA:ChoiceVoided`. Under `"manual"` the dataset is then not
reviewed; under `"auto"` see above. Choices are never carried from one model to
another, and the app does not offer to copy them to other datasets.

**Components chosen by hand lock their model.** Once a person has chosen a
dataset's components (`ICARemoveSource` `"manual"`, or components set without a
source, on the model `ICAModelKey` names), `prepareICA` uses that model as it is
on every call, held or read from `<Name>_ica.mat` (or `<Name>_ica_<key>.mat`),
whatever its fingerprint: changing an ICA option, the steps before ICA, the bad
channels or the code fits nothing, and the choice, the manifest and the files
stay as they are. A run, **Rerun current/ticked**, **Fit ticked**, the
precompute and the previews all leave it alone. If that model is missing or no
longer fits the recording's channels, `prepareICA` stops with
`EphysDataset:prepareICA:CuratedModelMissing` (and `icaProblems` says so, so a
run stops on the dataset before it starts): nothing is fitted and the choice is
kept. Only **Fit again** in the ICA components window
(`prepareICA(Refresh=true)`) or a model given (`Model=`) replaces the model; the
fingerprint and voiding rules above apply to every dataset not chosen by hand.

When a model chosen on by hand is replaced that way, it is not lost. Before
`<Name>_ica.mat` is written over by another model while components were chosen
by hand on the one it holds (`ICARemoveSource` `"manual"`, or components set
without a source), that file is copied to `<Name>_ica_<key>.mat` beside it, with
the choice added as the variable `choice` (`remove`, `source`, `model`: the key it
was made on, `replacedBy`: the new model's key, `kept`: when). The voided choice's
warning names the file. A suggested choice is not kept this way: `icaSuggest`
makes it again. When the copy cannot be made, `<Name>_ica.mat` is not written
over (the warning `EphysDataset:prepareICA:Keep`); the new model is used but
not cached.

#### Records

A denoised output says what was taken out: `referenceInfo()` holds `ica`
(`icaRecord`) while ICA is on; the `.bin`'s sidecar and the spikes file carry
it, and the manifest's `processing` records carry its compact form (method, key,
removed components, channels, and `taper_um` while there is a taper). With a
taper, `icaRecord`'s `AR` is the tapered one and `varianceRemoved` counts each
component's share times `T^2`. `toBin` does not reuse a `.bin` made with another
projection, and the artifact-interval cache is keyed on the model's key and the
components removed. See [Files on disk](file-formats.md).

#### Example

```matlab
ds = EphysDataset("D:\rec\subj1_day1");
a = ds.ArtifactConfig;
a.ICA.Enabled = true;
a.ICA.Method  = "rica";                  % runs without Picard
% a.ICA.Method = "picard";               % the default; Picard is bundled
ds.ArtifactConfig = a;

st = ds.prepareICA();                    % fits, or reads <Name>_ica.mat
struct2table(st.measures)                % one row per component
rules = struct('Breadth', 0.8, 'CarCorr', 0.8, 'LineRatio', 10);
[remove, why] = icaSuggest(st, rules);   % what the rules would take out
disp(why.')

ds.ICARemove = remove;                   % your choice, after looking at the table
ds.ICARemoveSource = "manual";
ds.ICAModelKey = st.key;                 % the numbers are those of this model
ds.writeManifest();                      % kept with the dataset
ds.icaProblems()                         % empty: a run can go on

X  = ds.readWindowUV(0, 30000);                    % denoised, then referenced as configured
X0 = ds.readWindowUV(0, 30000, Reference=false);   % as stored
```

#### Limits

- **Rank.** Removing `r` components takes `r` dimensions out of the kept
  channels. The common reference already takes one. What this does to Kilosort4's
  whitening has not been tested, and nothing here recommends ICA ahead of
  Kilosort4.
- **Fitted on the high-passed sample, applied to the broadband read.** A removed
  component's spatial filter also takes its share of slow drift and channel
  offsets, which it spreads over the channels of its mixing column. The common
  reference does the same with the mean.
- **A broad component takes its share of every spike**, as a reference does.
- **Line noise.** With the line noise off, or placed after ICA, the model is
  fitted on the recording with its line noise, and a component may hold it.
  With the line noise on and before ICA (the default order), the fit sample
  has it removed.
- **The methods.** `rica` is a feature-learning estimator (a reconstruction cost
  plus a sparsity penalty), not a classic ICA estimator; the sign refit and the
  orthonormalizing are additions of this repository. Neither method has been
  validated on real recordings here.
- **The evidence is for the LFP.** Whitmore & Lin 2016, "Unmasking local
  activity within local field potentials (LFPs) by removing distal electrical
  signals using independent component analysis", *NeuroImage* 132:79-92
  ([doi:10.1016/j.neuroimage.2016.02.032](https://doi.org/10.1016/j.neuroimage.2016.02.032)),
  identified components of the reference electrode and of volume-conducted
  (movement, muscle) noise in rodent recordings by their distributed spatial
  pattern and their power spectra; these accounted for 23-77% of the variance
  of unprocessed LFPs in awake rats. One PubMed search (not exhaustive) found no
  validation of ICA component removal before spike sorting.
- **Whatever is chosen is removed.** A component chosen wrongly takes neural
  signal with it. That is why the default is to review the components by hand.

### Artifact detection and blanking

**`[mask, intervals, stats] = detectArtifacts(X, Name=Value)`** flags samples
of an in-memory `[nSamples x nChan]` block.

| Method | A sample is flagged on a channel when… |
| --- | --- |
| `"rms"` (default) | the running RMS (window `RmsWindowMs`, default about 1 ms) is more than `Threshold` robust SDs (1.4826 × MAD of the RMS) above that channel's median RMS |
| `"mad"` | \|x − median\| / (1.4826 × MAD) > `Threshold` |
| `"microvolts"` | \|x\| > `Threshold` µV |
| `"commonmode"` | \|mean across channels\| > `Threshold` µV (applies to all channels at once); measured on the signal as recorded, since a common reference subtracts that very mean (`artifactIntervals`, `analyzeArtifacts` and `toBin` read it unreferenced) |

`Channels` (default: every column) lists the columns that take part: the others
never flag a sample, never count toward `MinChannels` or enter the common mode,
and report 0 in `channelExceedCounts`; `[]` flags nothing. The streaming
callers (`artifactIntervals`, `analyzeArtifacts`, `toBin`) leave
`ExcludeChannels` out this way, so a dead or broken site cannot erase a period
on every channel.

A sample is flagged overall when at least `min(MinChannels, n)` of the `n`
channels that take part exceed at once (ignored for `commonmode`). Flagged runs separated by at most
`MergeGapMs` of clean signal are then stitched together, and finally each run is
padded by `PadMs` on both sides (clipped at the block's ends). Both work on
the runs, not the samples. The baselines of `"rms"` and `"mad"` (median and
1.4826 × MAD of the running RMS, or of the signal) are taken over `X` unless
`Baseline` (a struct with `center` and `sigma`, a scalar or one value per
column) gives them; over a block of 2^17 rows or more the running RMS's are
taken from every 8th row. `Rows` (`[first last]`) names the rows that are
scored and returned: the others are context for the running RMS and the
baselines, and `intervals` count from row `first`. The streaming callers use
both, as [below](#artifact-detection-over-the-recording).

- Default `Threshold` when not given: rms 9, mad 8, microvolts/commonmode 1500.
- `stats` fields: `method`, `threshold`, `rmsWindowMs` (actual window after
  rounding), `minChannels`, `mergeGapMs`, `padMs`, `fraction`, `numIntervals`,
  and `channelExceedCounts` (per channel, before the `MinChannels` combination;
  0 for the channels `Channels` leaves out).
- `intervals` are `[k x 2]` seconds, one per flagged run, **half-open** on the
  0-based sample clock (sample `g` is at `g/Fs`): rows `a..b` give
  `[a-1, b)/Fs`, so a one-sample artifact is one sample long.

**`M = measureArtifacts(X, rows, Name=Value)`** scores a stretch of an
in-memory block with **every** method at once and writes nothing; the
Artifacts tab's **Measure** uses it. `rows` (logical, one per row of `X`, or
row indices) is the stretch. Each method computes its statistic exactly as
`detectArtifacts` does (the same code), with the baselines (median / MAD)
taken over all of `X` (detection over a recording takes them from the whole
recording). So a stretch scores as detection would see it when `X` is a window
that holds enough clean signal around it. Options:
`Fs`, `Thresholds` (`[rms mad microvolts commonmode]`; `NaN` entries take the
defaults above), `RmsWindowMs`, `MinChannels`, `Channels` (as in
`detectArtifacts`; the columns left out report `NaN`), `CommonModeX` (the same
samples unreferenced, for `commonmode`; default `X`) and `CommonMode` (`false`
leaves that method out, all `NaN`).

`M` holds `nSamples`, `durationSec`, `nChan`, the stretch's per-channel
`rmsUV`, `peakUV` (peak |x|) and `p2pUV`, `minChannels`, and `methods`, one
entry per method: `method`, `label`, `unit` (`"SD"` / `"uV"`), `threshold`,
`rmsWindowMs` (rms only), `channelPeak` (the peak statistic per channel),
`peak` (the largest of those), `channelsOver` (channels whose peak crosses
the threshold), `fraction` (share of the stretch's samples the method flags,
`MinChannels` applied, with no stitching or padding) and `flags` (any).
Errors: `EphysDataset:measureArtifacts:BadRows`, `:BadChannels`,
`:BadCommonModeX`, `:NoFs`.

**`Y = blankArtifacts(X, mask, Fill=...)`** replaces flagged rows on every
channel. `Fill` is `"zero"` (default), `"noise"`, `"hold"` (repeat the last
clean sample; 0 if the run starts at row 1) or `"nan"`.

`Fill="noise"` replaces each flagged run, per channel, with a straight line
from the mean of the 1 ms of clean samples before it to the mean of the 1 ms
after it, plus Gaussian noise. A run with clean samples on one side only is
held at that side's level; with none, at `NoiseCenter`. Kilosort4 reads a
block of zeros across every channel as a signal discontinuity, and its
whitening, thresholds and drift estimate all assume continuous noise; a fill
off the local level would leave a step at each edge that a sorter's high-pass
turns into spike-like transients. This is
what the pipeline uses (`ArtifactConfig.Fill`, default `"noise"`), for the
manual periods as much as the detected ones. Its options:

| Option | Default | Meaning |
| --- | --- | --- |
| `NoiseSigma` | `[]` | scalar or `[1 x nChan]` SD of the noise, in the units of `X` (microvolts). Empty: the robust SD (1.4826 x MAD) of the rows the mask leaves clean |
| `NoiseCenter` | `[]` | scalar or `[1 x nChan]` level of a run with no clean sample on either side. Empty: the median of those same rows (of every row when there are none) |
| `Context` | `[]` | `[k x nChan]` clean samples that came just before `X` (the end of the previous chunk of a stream): a run at `X`'s first row starts from their mean. Empty: such a run is held at the level after it |
| `Fs` | `ds.Fs` | the rate the 1 ms is counted in |
| `Stream` | `[]` | a `RandStream`, so a run repeats. Empty: the global stream |

A `NoiseSigma`/`NoiseCenter` that is neither scalar nor one value per channel
raises `EphysDataset:blankArtifacts:BadNoiseLevels`; no sample rate,
`EphysDataset:blankArtifacts:NoFs`; a `Context` whose columns are not the
channels, `EphysDataset:blankArtifacts:BadContext`.

**`nl = noiseLevels(Name=Value)`** measures that level over the recording,
streaming it one chunk at a time and writing nothing: every chunk by default,
or at most `MaxChunks` spread evenly over it. Every chunk read
contributes its per-channel median and robust SD; the levels returned are the
medians of those across the chunks. Both statistics are robust, so the
artifacts about to be replaced cannot inflate the noise replacing them, and no
detection is needed here.

Options: `Files`, `ChannelOrder`, `Filter` / `FilterType` / `FilterCutoff` /
`FilterOrder` (**the band to measure in** - see below), `Reference` (`true`:
the common-referenced signal the fill sits in; `false`: the recording as
stored), `MaxChunks` (`Inf`), `MaxChunkSamples`,
`UseParallel` / `MaxWorkers`, `ProgressFcn`. Output fields: `sigma`
`[1 x nChan]` and `center` `[1 x nChan]` (microvolts), `nChan`,
`channelNames`, `nChunks`, `nSamples`, `fs`, `filtered`, `filterType`,
`filterCutoff`, `filterOrder`, `method` (`"mad"`).

The fill is white, so the band matters: a broadband level is dominated by the
LFP and would put far more power into the spike band than the signal around it
carries. `toBin` therefore measures through its own write filter when it
filters, and otherwise on a high-pass view at `ArtifactConfig.NoiseBandHz`
(300 Hz, the band Kilosort4 filters down to; `0` = broadband).

#### Artifact detection over the recording

**`summary = analyzeArtifacts(Name=Value)`** streams the whole recording, runs
`detectArtifacts` on each chunk with `ArtifactConfig` (per-call options
override), and accumulates statistics **without writing anything**.
`ExcludeChannels` take no part in the detection (0 in `channelCounts`). The GUI's
Artifacts tab uses it for its preview. Options: `Files`, `ChannelOrder`, the
detection parameters, `Filter` / `FilterType` / `FilterCutoff` / `FilterOrder`
(detect on a filtered view; default from `ArtifactConfig`), `MaxChunkSamples`,
`CommonModeUnreferenced` / `CommonModeThreshold` (below),
`UseParallel` / `MaxWorkers` (run the chunks on a process pool; identical
result; the rules are those of [`detectSpikes`](#whole-recording-mode)) and
`ProgressFcn`. Output fields:
`method`, `threshold`, `rmsWindowMs`, `mergeGapMs`, `minChannels`, `padMs`,
`fs`, `nSamples`, `durationSec`, `nChan`, `channelNames`, `channelCounts`,
`channelPct`, `nBlanked`, `fraction`, `pctDuration`, `nIntervals`,
`intervals` (those `nIntervals` detections as `[tStart tEnd)` in
recording-relative seconds, stitched and padded, not combined with the manual
periods: `artifactIntervals`' automatic part, a run cut by a chunk boundary
being one row), `files`.

Detection runs per chunk but **does not depend on the chunks**: the same
periods come back whatever `MaxChunkSamples` is, and whether the chunks run
serially or on a pool (`artifactRun`, which `artifactIntervals` shares).

- **Baselines.** For `"rms"` and `"mad"` the median and robust SD that the
  score is taken against are the recording's own, not each chunk's: the whole
  recording when it is short (about 2^19 rows), else 32 pieces of 2^14 rows
  spread evenly along it (`artifactBaseline`), read the way the detection
  reads (reference, `ChannelOrder`, filter). Taken from a fixed sample of the
  recording rather than from the chunks, they are the same for any cut, and a
  chunk that is nearly all stimulation cannot set its own baseline (its median
  and MAD would be those of a mixture, and an artifact in it would go
  unflagged). With one chunk, or a reader without random access, the chunk's
  own are used.
- **Context.** Each chunk is read with context on either side (a window read,
  `readWindowUV`): the filter's settling time (to 1e-6, at most 10 s) and the
  running-RMS window, so the filter and the running RMS have no edge at the
  chunk's ends.
- **Stitching and padding** (`MergeGapMs`, `PadMs`) are applied once, to the
  whole list of runs, after the chunks' runs are joined at their offsets, so a
  run cut by a chunk boundary is one run and padding is clipped only at the
  recording's ends (with `Files`, at the ends of each stretch that was read;
  runs on either side of a file left out are never stitched).
- **A reference some signal does not take.** `deriveSignals` leaves the LFP
  unreferenced by default, and a broad artifact that the common reference
  cancels (the same on every channel) never shows in the referenced signal the
  detection reads. So under a reference (CAR, CMR, or the
  [local reference](#local-reference-a-channel-per-shank-or-probe), which
  cancels an artifact that a whole shank shares) the chunk is
  also read as recorded and scored with the `"commonmode"` test (|mean across
  the channels that take part| above `CommonModeThreshold`, 1500 µV), and the
  two masks are combined (`CommonModeUnreferenced`, default `true`; ignored for
  Reference `"none"` without the local reference, and for Method `"commonmode"`, which read it unreferenced
  already; the detection record in `Processing.artifacts.options` says which).
  Both options fall back to `ArtifactConfig`, so a direct call detects as the
  pipeline does.

**`iv = artifactIntervals(Name=Value)`** returns the merged `[k x 2]` list of
periods (seconds) that the pipeline passes to `runKilosort`, which erases them
in the `.bin`, to `deriveSignals` (`artifactIntervals`), which erases them
before any signal is derived, and to `spikesToMat`, which erases them before
detection or (`ArtifactMode="reject"`) rejects the events inside them:

- all `ManualArtifacts` (unless `IncludeManual=false`, which gives the
  automatic detection alone, as found and as the pipeline caches it), plus
- automatic intervals from the same chunked detector, when
  `ArtifactConfig.Enabled` is true (or `IncludeAuto=true`). Each chunk's intervals
  are shifted by the chunk's place in the recording (also with `Files`: the
  times count from the recording's first sample, as `toBin` and `deriveSignals`
  take them; `detectSpikes(Files=)` counts from the first sample it reads) and
  the list is stitched and padded
  once ([above](#artifact-detection-over-the-recording)); it has the options
  `CommonModeUnreferenced` and `CommonModeThreshold` too. `ExcludeChannels`
  take no part in the detection. The bounds moved by hand in `ArtifactAdjustments` are applied
  to them before the merge ([Moved bounds](#moved-bounds); not with
  `IncludeManual=false`).

Overlapping or touching periods are merged, so an artifact that runs across a
chunk boundary comes back as one period. Empty periods (`tEnd <= tStart`,
possible only for manual ones) are dropped. The
filter fields of `ArtifactConfig` apply here too, so the preview
(`analyzeArtifacts`) and a run detect on the same signal. `UseParallel`,
`MaxWorkers` and `MaxChunkSamples` work as for `analyzeArtifacts`, and the
intervals are the same in either mode. A second output,
`[iv, detected] = artifactIntervals(...)`, says what the automatic detection
found: `channelCounts` and `rmsWindowMs`, and `summary`, the struct
`analyzeArtifacts` returns for the same detection (`[]` when none ran). The
pipeline keeps that summary in its artifact cache, so the Artifacts tab can
show a cached detection as it shows a preview.

#### Manual periods

- `addArtifact(t0, t1)` appends `[t0 t1]` (seconds, recording-relative),
  clamps negatives to 0, ignores zero-width periods, then sorts and merges
  overlaps.
- `mask = manualArtifactMask(nSamp, sampleOffset, Fs, iv)` returns the per-block
  logical mask `toBin` uses, for the intervals `iv` (default `ManualArtifacts`). It covers samples `round(t0·Fs) … round(t1·Fs) − 1` as
  0-based absolute indices (`EphysDataset.artifactSamples`, mapped into the
  block).

#### Moved bounds

A detected artifact's onset or offset can be moved by hand (the GUI's
Artifacts tab: Ctrl+drag on its viewer). `ArtifactAdjustments` keeps each one
as `[detStart detEnd tStart tEnd]`: the artifact as the detector found it (one
row of `analyzeArtifacts`' `intervals`, stitched and padded), then the bounds
used instead.

- `setArtifactAdjustment(detected, bounds)` records `bounds` for the detected
  artifact `detected`, replacing an earlier adjustment of it. The bounds are
  put on the sample grid and inside the recording and must keep a sample
  (`EphysDataset:setArtifactAdjustment:Empty`). Bounds on the detected
  samples, or `[]`, put it back as detected. The caller writes the manifest.
- `[iv, adjusted, row] = adjustArtifacts(iv)` returns detected artifacts
  `iv` row for row, the moved ones with their new bounds. A row is matched by
  its detected bounds to a quarter of a sample, and nothing is merged.
  `adjusted` flags the moved rows and `row` gives their `ArtifactAdjustments`
  row.

`artifactIntervals`, `EphysPipeline.artifactIntervalsFor` (on the cached
detection, which stays as found) and the GUI's Visualize overlay apply them.
An adjustment whose artifact the detector no longer finds (other settings,
another common reference) is not applied. It stays in the list and applies
again if those settings come back. `toBin`'s own detection (`Blank`, or
`ArtifactConfig.Enabled` without `ArtifactIntervals`) applies them too.

Every artifact period, manual or detected, is **half-open** `[t0, t1)` on that
clock, and every route removes the same samples, `round(t0·Fs)` up to but not
including `round(t1·Fs)`: `.bin` blanking (`toBin`, `manualArtifactMask`), the
data the derived signals are computed from (`deriveSignals`' `artifactIntervals`,
[below](#derived-signals-the-intan2matlab-processing)) and spike rejection or
erasure in `spikesToMat` (an event at `t` is dropped when `round(t·Fs)` is in
that range, found with one sorted lookup over the merged ranges). Three static helpers state
the rule:

| Static | Returns |
| --- | --- |
| `rows = EphysDataset.artifactSamples(iv, Fs, nSamp)` | the `[first last]` 1-based rows a period replaces at the recording rate `Fs` (`nSamp` rows): 0-based `round(t0·Fs)` .. `round(t1·Fs) − 1`, merged where they touch |
| `rows = EphysDataset.intervalRows(iv, Fs, nRows)` | the `[first last]` rows of a signal at any rate (row r at `(r − 1)/Fs`, `nRows` rows) whose sample period `[(r − 1)/Fs, r/Fs)` overlaps a period, merged where they touch. At the recording rate that is `artifactSamples`' rows for periods on the sample grid; at a derived rate every row a period falls in is kept, so a period shorter than one row still marks one (`FieldTripExport.artifact`) |
| `tf = EphysDataset.overlapsIntervals(tStart, tStop, iv)` | which closed windows `[tStart tStop]` touch a period: `t0 <= tStop` and `t1 > tStart`, windows and periods on the same clock (the analysis `epochTable`) |

#### Default artifact configuration

`EphysDataset.defaultArtifactConfig()`:

| Field | Default | Meaning |
| --- | --- | --- |
| `Reference` | `"none"` | common reference subtracted once from every read of the recording (`deriveSignals`: from the `referenceSignals` only): `"none"`, `"car"` or `"cmr"` ([above](#common-reference-car--cmr)) |
| `LineNoise` | `defaultLineNoise()` | mains interference removed from every read ([removeLineNoise](#line-noise-removelinenoise)): `Enabled` (`false`), `Hz` (60), `Harmonics` (`1:3`), `WindowSec` (2), `MaxDeviationHz` (0.25), `Tracking` (`"window"`), `SmoothWindows` (5), `PerChannel` (`false`), `Gate` (`"soft"`), `MinSNR` (6). A value out of range is an error (`EphysDataset:LineNoise:Bad`, `EphysDataset.lineNoiseProblem`) |
| `DenoiseOrder` | `["LineNoise" "ICA" "Reference" "Detection"]` | the order the reads take the line noise, ICA and the reference in, and where the automatic artifact detection reads among them ([The order of the denoising steps](#the-order-of-the-denoising-steps)); the three steps alone put `"Detection"` last |
| `ReferenceBadLow`, `ReferenceBadHigh` | `0.3`, `2` | noise-floor band, as a multiple of the median across channels, outside which `suggestReferenceExclude` leaves a channel out of the reference, and `prepareBadChannels` marks it bad |
| `LocalReference` | `false` | subtract the dataset's `LocalReferenceMap` before `Reference` ([local reference](#local-reference-a-channel-per-shank-or-probe)) |
| `ExcludeBadChannels` | `false` | find the [bad channels](#bad-channels) of a dataset whose list was never set (`prepareBadChannels`). The bad channels a dataset has are left out of every step either way (`excludedChannels`) |
| `ICA` | `defaultICA()` | [ICA denoising](#ica-denoising), taken out of every read at its place in `DenoiseOrder`: `Enabled` (`false`), `Method` (`"picard"`), `Groups` (`"all"`; `"shank"`: each shank of the probe fitted on its own, [The fit](#the-fit)), `NumComponents` (`NaN`: the rank), `FitHighpassHz` (1), `FitLowpassHz` (0: none; above `FitHighpassHz` when both are set, [The fit](#the-fit)), `FitSegmentSec` (2), `FitSamples` (2^20), `Tolerance` (`NaN`: the method's own convergence threshold, 1e-7 for Picard, 1e-6 for RICA), `MaxIterations` (`NaN`: the method's own iteration limit, 500 for Picard, 1000 for RICA), `KeepUnconverged` (`false`; `true` keeps a fit that did not converge, [The fit](#the-fit)), `Device` (`"cpu"`; `"gpu"`: Picard's fit [on the GPU](#on-the-gpu)), `TaperUm` (0: no taper; µm, the [distance taper](#ica-denoising)), `Selection` (`"manual"`), `LineHz` (60) and the suggestion rules `Suggest_Breadth` (0.8), `Suggest_CarCorr` (0.8), `Suggest_LineRatio` (10), `Suggest_Kurtosis` and `Suggest_ArtifactRatio` (`NaN`: off). A value out of range is an error (`EphysDataset:ICA:Bad`, `EphysDataset.validateICA`) |
| `Enabled` | `false` | `toBin` blanks, and `artifactIntervals` includes auto detections, only when true |
| `Method` | `"rms"` | detector method |
| `Threshold` | `9` | robust SDs (µV for microvolts/commonmode) |
| `RmsWindowMs` | `NaN` | running-RMS window, ms; `NaN` = about 1 ms |
| `MergeGapMs` | `0` | stitch gaps up to this length |
| `MinChannels` | `2` | channels that must exceed simultaneously |
| `PadMs` | `0` | expand each run by this much on both sides |
| `Filter` | `false` | detect on a filtered view of each chunk |
| `FilterType`, `FilterCutoff`, `FilterOrder` | `"highpass"`, `300`, `4` | the filter used when `Filter` is on |
| `Fill` | `"noise"` | what replaces the artifact samples, manual periods included: `"noise"` (per-channel Gaussian noise at the recording's own level) or `"zero"` |
| `NoiseBandHz` | `300` | the band that level is measured in (`0` = broadband) |
| `NoiseSeed` | `0` | RNG seed for the fill, so a rerun writes the same `.bin`; `NaN` draws afresh each run |

The last three say how the flagged periods are erased rather than which ones
they are, so they apply whether or not `Enabled` is on (manual periods
included), and a change to them does not invalidate a cached interval list.

The pipeline sets the three reference fields from its config's `Reference`
section (`Mode`, `BadLow`, `BadHigh`), `ICA` from its `ICA` section,
`LineNoise` from its `LineNoise` section, `DenoiseOrder` from its `Denoise`
section and the rest from its `Artifacts` section
(`EphysPipelineConfig.artifactConfig(A, R, I, L, D)`, see
[EphysPipeline.md](EphysPipeline.md#sections)).

`normalizeArtifactConfig(cfg)` fills missing fields from these defaults and
drops unknown fields. `EphysDataset.resolveFilterOptions(cfg, opts)` merges
per-call filter options over the config's.

### Spike detection

**`[ts, wf, info] = detectSpikes(Name=Value)`** detects spikes over the **whole
recording**, streaming it one chunk at a time (see *Whole-recording mode*
below). **`[ts, wf, info] = detectSpikes(X, Name=Value)`** detects in an
in-memory `[nSamples x nChan]` microvolt block instead. Both run the same
detector — **simple voltage thresholding**, each channel independently — with
the same options; `X`, and the files on disk, are never modified.

- `ts` is a `{1 x nChan}` cell array of spike times in **seconds** — always a
  cell array, one column vector per channel, also for a single channel.
- `wf{c}` is `[nSpikes x nWin]` microvolts around each spike, rows in the same
  order as `ts{c}`. **Waveforms are extracted only when a second output is
  requested or `Waveforms=true`** — timestamps only is the default.
- `info` reports the parameters actually used plus the per-channel thresholds,
  noise estimates, sample indices, amplitudes and counts (see below).

The pipeline is: band-pass filter → per-channel threshold → threshold crossings
→ align each crossing to its extremum → enforce the minimum detection period →
optional amplitude ceiling → optional waveform extraction → optionally, one
spike's copies on neighboring sites removed or tagged (`Coincidence`).

| Option | Default | Meaning |
| --- | --- | --- |
| `Filter` | `true` | band-pass first (through `filterContinuous`) |
| `Band` | `[500 5000]` | band-pass edges in Hz; the upper edge must be below Nyquist |
| `FilterOrder` | `4` | Butterworth order |
| `Polarity` | `"negative"` | cross when `x < -thr`; `"positive"` uses `x > thr`, `"both"` uses \|x\| > thr |
| `ThresholdMethod` | `"mad"` | see the table below |
| `Threshold` | method-dependent | the number that goes with the method |
| `Align` | `"auto"` | the extremum `Polarity` looks for (the trough for `"negative"`, the peak for `"positive"`, the extremum for `"both"`); or `"trough"`, `"peak"`, `"extremum"` (largest \|x\|) or `"none"` (the crossing sample). `info.align` names the one used |
| `AlignWindowMs` | `1` | extremum search window, starting at the crossing |
| `MinPeriodMs` | `1` | minimum detection period (dead time after a kept event) |
| `MaxAmplitudeUV` | `Inf` | reject events whose amplitude exceeds this in absolute value |
| `Coincidence` | `"none"` | one spike seen on neighboring sites: `"remove"` keeps it once, on the site where it is largest; `"tag"` keeps every copy and numbers them (`info.eventId`, `info.primary`); see *Coincident events* below |
| `CoincidenceRadiusUm` | `50` | sites at most this far apart (µm) are neighbors |
| `CoincidenceJitterMs` | `0.5` | the most two copies' aligned samples may differ by; further apart, separate spikes |
| `SitePositions` | `[]` | `[nChan x 2]` x and y in µm of each channel's site (`channelLayout`), one row per column of `X` (per channel of `ChannelOrder`); `NaN` = off the probe; required unless `Coincidence` is `"none"` |
| `Waveforms` | `[]` | `[]`: waveforms are extracted when a second output is requested; `true` extracts them even with one output; `false` never extracts them |
| `WindowMs` | `[-0.5 1.5]` | waveform window relative to the aligned sample, `before <= after` |
| `WaveformSource` | `"filtered"` | or `"raw"` — which trace the snippets are cut from |
| `EdgeHandling` | `"nan"` | a window past the start/end of `X` is NaN-padded; `"drop"` removes the event from **both** `wf` and `ts` |
| `Fs` | `ds.Fs` | sample rate (Hz); block form only — in whole-recording mode the rate comes from the file headers (`EphysDataset:detectSpikes:FsNotAllowed`) |
| `TimeOffset` | `0` | seconds added to every timestamp (for detecting on one chunk of a longer recording) |
| `GroupChannels` | `NaN` (automatic) | channels filtered and detected at a time: about 64 MB of the block per group, at least 8 channels, never a lone column. The result does not depend on it (checked bit for bit for every group size); the memory does — see *Memory* below |

Thresholds are computed **per channel on the filtered trace** and are always
applied as a positive magnitude — `Polarity`, not the sign of `Threshold`, sets
the direction.

| `ThresholdMethod` | Threshold value | `Threshold` default |
| --- | --- | --- |
| `"mad"` | `Threshold` × robust SD, median(\|x − median(x)\|)/0.6745 | `4` |
| `"std"` | `Threshold` × `std(x)` | `4` |
| `"rms"` | `Threshold` × `sqrt(mean(x²))` | `4` |
| `"percentile"` | the `Threshold`-th percentile of \|x\|, in (0 100] | `99.9` |
| `"absolute"` | `Threshold` microvolts | none — **required** |

`"mad"` is the default because large spikes inflate `std` (and `rms`) and so
raise the threshold they should be measured against.

**Alignment.** For each crossing, the extremum is taken over the run of
above-threshold samples, extended to at least `AlignWindowMs` from the crossing.
That sample becomes both the timestamp and the waveform center. Two crossings
that align to one extremum collapse into a single event (the minimum detection
period is floored at one sample, so exact duplicates are always removed). The
minimum detection period is then applied greedily, keeping the **earlier** of
two events closer than `MinPeriodMs`.

**Coincident events.** A detector sees one spike on every site it reaches,
so neighboring channels report it several times, a sample or two apart.
With `Coincidence` `"remove"` or `"tag"`, two events are copies of one
spike when their sites lie within `CoincidenceRadiusUm` of each other (the
true distance between `SitePositions`, `siteNeighbors`) and their aligned
samples — the troughs, with `Align` `"trough"` — within
`CoincidenceJitterMs`. Going from the largest |amplitude| down (the deepest
trough first; ties: the earlier event, then the lower channel), an event no
larger one has claimed is the spike's *primary* and claims its copies. So
every copy lies within the radius and the jitter of its own primary, and a
chain of overlapping neighbors does not merge distinct spikes. `"remove"`
drops the copies from `ts`, `wf` and the per-event `info` fields and
recounts `count`, `rate` and `nEdgeWindows`. `"tag"` keeps them and adds
`info.eventId` (the spike's number, 1, 2, ... in time order over every
channel, shared by its copies) and `info.primary` (true for the primary).
`info.coincidence` holds `mode`, `radiusUm`, `jitterMs` / `jitterSamples`
(as rounded to samples), `positions`, `neighbors` (the channels within the
radius of each) and `nCopies` per channel. In whole-recording mode the
copies are found over the whole recording at once, after the chunks are
joined, so a spike that straddles a join is handled like any other. The
detector's default is `"none"`. The pipeline's `Spikes.Coincidence` is
`"remove"`, and `spikesToMat` takes the sites from the dataset's probe
(`ProbeFile`).

**Timestamps** are `t = (row − 1)/Fs + TimeOffset`: the convention used by
`readData`'s `t` vector and by Kilosort/phy sample indices, and one sample
earlier than the `t = row/Fs` convention of digital-input events. `info.index` holds the 1-based rows of `X`.

#### Whole-recording mode

`ds.detectSpikes()` — `X` omitted (or `[]`) — detects over the whole recording
without holding it all in memory. The recording is streamed in the same units
`toBin` and `analyzeArtifacts` use (`streamPlan` / `readChunkUV`: bounded sample
windows for every layout, a traditional file smaller than the chunk size being
one chunk), so every layout and reader works. `info.index` then holds **recording-global**
1-based sample indices and `ts` recording-relative seconds.

**Chunk boundaries are not detection boundaries.** Each chunk is detected
together with `EdgePadMs` of real data carried over from the previous chunk, and
the last `EdgePadMs` of each chunk is held back and reported with the next one.
Every returned event therefore has at least that much genuine signal on both
sides for filter settling, extremum search and its waveform window — only the
first and last samples of the recording can truncate one — the reported regions
tile the recording exactly, so nothing is detected twice, and `MinPeriodMs` is
re-applied across the joins.

**Thresholds are estimated per chunk by default** (`ThresholdScope="chunk"`,
`info.thresholdScope`): a chunk's noise estimate uses only that chunk's
samples, exactly as it does for a block, so the threshold tracks the noise from
chunk to chunk (and with how the recording is split into files), and
`info.threshold` / `info.noise` / `info.degenerate` are `[nChunks x nChan]`.

**`ThresholdScope="recording"`** gives each channel one threshold from its
noise over the whole recording. A first pass streams the recording as
detection does (the same chunks, context, artifact erasing and band-pass) and
counts every sample once, in the chunk that finalizes it; detection then runs
with those thresholds, so they follow neither the file layout nor each chunk's
noise, and a session's thresholds compare with another's. `info.threshold` /
`info.noise` / `info.degenerate` are then `[1 x nChan]`, and
`info.noiseEstimate` says how the noise was measured:

| Method | Recording-wide estimate |
| --- | --- |
| `std` | exact: per-chunk counts, means and sums of squared deviations merged (Chan, Golub & LeVeque) |
| `rms` | exact: the sum of squares over the count |
| `mad` | median and MAD from a histogram of 0.05 µV bins over ±2000 µV with a piecewise-linear CDF (the MAD by bisection on F(m+d) − F(m−d) = 0.5). The noise level comes within ~0.1% of the exact value on a band-passed trace, and within ~0.2 µV on an unfiltered one, whose samples sit on the recording's steps (0.195 µV for Intan) so that its exact median and MAD are quantized too |
| `percentile` | the same histogram of \|x\|: within one bin (0.05 µV) of the sample it estimates, the ⌈p·n⌉-th smallest \|x\| |
| `absolute` | nothing to measure; the same thresholds either way (`noiseEstimate` is `[]`) |

`noiseEstimate` fields: `method`, `estimator` (`"exact"` or `"histogram"`),
`binUV` and `rangeUV` (`NaN` when exact), and per channel `nSamples` (samples
counted), `nOutOfRange` (of them beyond ±`rangeUV`: counted, not placed),
`beyondRange` (the median, MAD or percentile lies beyond the range: warning
`EphysDataset:detectSpikes:NoiseBeyondRange`) and `belowResolution` (a MAD or
percentile within one bin of 0, a flat channel: `noise` is `NaN`, not 0). Both
leave the channel degenerate. The first pass reads the recording once more,
chunk by chunk (`UseParallel` applies to detection only); `ProgressFcn` then
counts both passes (`2 x nChunks` calls, the first `nChunks` named `noise
level: <chunk>`). `ThresholdMethod="absolute"` is one fixed threshold in
microvolts with either scope.

How well detection finds spikes, and how often it reports noise or the same
spike twice, is measured against synthetic ground truth by
[`benchmarkDetection`](../pipeline/benchmarkDetection.m)
([Detection benchmark](README.md#detection-benchmark)).

| Option (whole-recording mode only) | Default | Meaning |
| --- | --- | --- |
| `Files` | all | subset/order of `*.rhd` files (traditional format only); timestamps stay relative to the first sample read |
| `ChannelOrder` | all | 1-based reorder/subset of amplifier channels, applied to every chunk (as in `toBin`) |
| `ThresholdScope` | `"chunk"` | `"chunk"`: each chunk's own noise; `"recording"`: each channel's noise over the whole recording (above) |
| `MaxChunkSamples` | `streamPlan` default | cap on samples per chunk for the split and binary formats |
| `UseParallel` | `false` | detect the chunks on a process pool (Parallel Computing Toolbox): the open one, else one sized to the worker cap. Identical result; falls back to serial with `EphysDataset:detectSpikes:SerialFallback` when the toolbox, the pool or a chunk's sample count is missing, when a thread pool is open, or when memory allows fewer than two workers. A worker reads its chunk's context with `readWindowUV` when the plan's chunks follow each other in the recording (every built-in reader supports it); a `Files` list that skips or reorders files gives it the previous listed chunk, as the serial loop does |
| `MaxWorkers` | `NaN` (automatic) | cap on chunks in flight at once; always limited by free memory (the chunk plus a few channel-group copies of it per worker: about 2 to 2.6 chunks for 64 channels, 1.9 GB for a 60 s chunk), so memory rarely holds back a 12-worker pool |
| `EdgePadMs` | `10` | context carried across chunk boundaries; always at least the waveform window, the alignment window, the minimum detection period and, when filtering, 4 periods of `Band(1)`, over which the band-pass settles (40 ms at 100 Hz) |
| `ProgressFcn` | none | `ProgressFcn(i, nChunks, chunkName)`: before each chunk (serial), or on the client as each chunk finishes (parallel; `i` = chunks done). Throwing from it aborts the run and cancels the outstanding chunks |
| `ArtifactIntervals` | none | `[k x 2]` artifact periods, `[tStart tEnd)` seconds on the timestamps' clock (the recording's, `TimeOffset` aside; with `Files` that do not start at the recording's first file, subtract the start of the first file read from the periods `artifactIntervals` gives), erased before detection: the samples they cover (`artifactSamples`) are set to `NaN` in every chunk and the context carried into it, so they stay out of the thresholds, never cross one, and the band-pass runs a line across them (see below). `info.artifacts` reports `intervals` (merged) and `nSamples` (erased). `spikesToMat(ArtifactMode="erase")` passes them |

Passing any of these with a data block raises
`EphysDataset:detectSpikes:BlockOption`.

**Memory.** One chunk plus its padding is held at a time (per worker with
`UseParallel`), and the artifact erasing, the band-pass and the detector work on
a group of its channels at a time (`GroupChannels`), the context and the chunk
never joined into one array. The peak is the chunk plus a few group-sized
copies, whatever the channel count: measured on 64 channels × 20 s chunks, 2.2
chunk copies (5.2 before), 2.5 with artifact periods erased (7.3) and 2.5 with
`ThresholdScope="recording"` (8.4); a data block passed in costs 1.24 copies on
top of itself (3.27). The block stays in double: single would change the
amplitudes and could move a crossing. The timestamps — and the waveforms, when
asked for — accumulate for the whole recording.

**Noise and threshold estimates use the whole block**, so detect on windows long
enough to characterize the noise (a second or more) and expect chunk-to-chunk
variation if you stream. Non-finite samples (for example NaN from
`blankArtifacts(Fill="nan")`) are excluded from the estimates and never cross
threshold; the band-pass runs on a straight line across them (held flat at the
ends), so they do not ring into their neighbors, and they are `NaN` again in
the filtered trace. A channel whose threshold works out non-positive or non-finite (flat
or empty signal) gets `Inf` instead, so nothing is detected there rather than
everything; it is flagged in `info.degenerate` and warned about
(`EphysDataset:detectSpikes:DegenerateThreshold`).

`info` fields: `fs`, `nSamples`, `nChan`, `durationSec`, `channelNames` (when
`ChannelNames` matches the column count), `filterApplied`, `band`,
`filterOrder`, `polarity`, `thresholdMethod`, `thresholdInput`, `threshold`
`[1 x nChan]`, `noise` `[1 x nChan]` (NaN for `percentile` / `absolute`),
`degenerate`, `align`, `alignWindowMs`, `alignWindowSamples`, `minPeriodMs`,
`minPeriodSamples`, `windowMs`, `windowSamples`, `waveformTimeMs` `[1 x nWin]`,
`waveformSource`, `waveformsExtracted`, `edgeHandling`, `count` `[1 x nChan]`,
`rate` `[1 x nChan]` (Hz over `durationSec`), `index` `{1 x nChan}`,
`amplitude` `{1 x nChan}` (signed filtered microvolts at each aligned sample),
`rejectedIndex` / `droppedEdgeIndex` `{1 x nChan}` (the rows cut by
`MaxAmplitudeUV` and by `EdgeHandling="drop"`), `nEdgeWindows`,
`nRejectedAmplitude`, `maxAmplitudeUV`, `timeOffset`. The millisecond fields
report the values **after** rounding to samples.

Whole-recording mode drops `rejectedIndex` / `droppedEdgeIndex` (they are
chunk-local) and adds `source` (`"recording"`), `thresholdScope` (`"chunk"` or
`"recording"`), `noiseEstimate` (above; `[]` per chunk), `edgePadMs` /
`edgePadSamples`, `chunks` (a struct array of `name`,
`sampleOffset`, `nSamples` and `startSec` — the time of the chunk's first
sample on the timestamps' clock — for the chunks read), `chunkThreshold`,
`files` and `options` (every
option as run, but `ProgressFcn` and `ArtifactIntervals`, with `Fs` and
`EdgePadMs` resolved; what `spikesToMat` records in the manifest).

**`info.chunkThreshold`** is what each chunk was detected against and found, for
a QC plot of the threshold, the noise and the firing rate over time (the
steps at file boundaries show on `stairs(c.startSec, c.threshold)`):
`startSec` and `durationSec` `[nChunks x 1]`, and `[nChunks x nChan]`
`threshold` and `noise` (as applied in the chunk: the recording-wide ones,
repeated, with `ThresholdScope="recording"`; `Inf` for a degenerate channel),
`degenerate`, `count` (the events kept in the chunk's samples, after the
minimum period, the amplitude ceiling, `RejectIntervals` and `Coincidence`) and
`rate` (`count` over `durationSec`, Hz). `info.threshold` is the same matrix
with `ThresholdScope="chunk"`.

**Was the threshold steady?** A threshold or noise level that drifts or steps
over a recording, or a rate that collapses in some chunks, means its spikes are
not comparable over time.
[`thresholdStability(source)`](../pipeline/thresholdStability.m) summarizes
`info.chunkThreshold` in a table, one row per channel, and
[`plotThresholdStability(source)`](../pipeline/plotThresholdStability.m) draws the
threshold (µV), the noise (µV) and the event rate (Hz) over the recording.
`source` is the path of a `<Name>_spikes.mat`, `detectSpikes`' `info` or its
`chunkThreshold`.

```matlab
T = thresholdStability("D:\out\subj1_day1\subj1_day1_spikes.mat");
T(T.Flagged, :)                                   % the channels to look at
plotThresholdStability("D:\out\subj1_day1\subj1_day1_spikes.mat");
```

The columns are `Channel`, `Name`, the median, smallest and largest value over
the chunks of the threshold, the noise and the rate (`ThresholdMedian`,
`ThresholdMin`, `ThresholdMax`, `NoiseMedian`, ..., `RateMax`), the relative
range of the first two (`ThresholdRelRange`, `NoiseRelRange`: (max − min) /
median), `NumChunks`, `NumDegenerate` and `Flagged`. Each chunk counts once,
whatever its length. The chunks where a channel was degenerate are left out of
all its statistics and counted in `NumDegenerate`. The rate is over the chunk's
whole duration, erased artifact periods included. `Flagged` marks a
`ThresholdRelRange` above `MaxRelativeRange` (default 0.5): a screening aid, not
a criterion from the literature. With `ThresholdScope="recording"`, or the
`absolute` method, a channel has one threshold, so its range is 0 by
construction and nothing is flagged; look at the rate columns
then.

```matlab
ts = ds.detectSpikes();                                  % whole recording
ts = P.Datasets(4).detectSpikes();                       % straight off a project
[ts, wf, info] = ds.detectSpikes(ThresholdMethod="absolute", ...
    Threshold=60, ChannelOrder=1:16);

d  = ds.readData();                                      % or one in-memory block
ts = ds.detectSpikes(d.amplifier);                       % timestamps only
[ts, wf, info] = ds.detectSpikes(d.amplifier, ...        % + waveforms
    Band=[300 6000], Threshold=4.5, MinPeriodMs=1.5);
plot(info.waveformTimeMs, wf{1}(1:50,:).');
```

Any microvolt matrix works, with or without a real recording folder:

```matlab
ts = EphysDataset().detectSpikes(X, Fs=30000);
```

This is a threshold detector, not a sorter: it does not cluster, and a spike
seen on several channels is detected once per channel.

### Writing a Kilosort4 `.bin`

**`info = toBin(Name=Value)`** streams the recording to `BinFile` (or `BinFile=`
override). The file has no header, is little-endian, and has the channel index
varying fastest. It holds one chunk in memory at a time. Per chunk, in order:

1. read µV (`readChunkUV`; for `"commonmode"` detection the common mode of the
   channels that take part is taken before the reference is subtracted);
2. check the channel count (error `EphysDataset:toBin:ChannelMismatch` if it
   changes between chunks; an Intan recording whose files differ never gets
   here, its reader returns the channels every file holds);
3. reorder/subset (`ChannelOrder`);
4. filter, if `Filter=true` (default **off**; Kilosort4 filters internally). With
   `FilterEdgeMode="overlap"` the chunk is filtered behind the last `2K` raw rows
   of the one before it (`K = OverlapSamples`) and its own last `K` rows are held
   back, to be filtered again, with context after them, behind the next chunk
   (a look-ahead): neither the start nor the end of a chunk carries the filter's
   edge transient, only the recording's first and last rows do;
5. find the samples to erase: the automatic periods, if `Blank=true` **or**
   `ArtifactConfig.Enabled` and no `ArtifactIntervals` list is given, and those
   of `ArtifactIntervals` when given, else of `ManualArtifacts`. The automatic
   periods are `artifactIntervals`', found over the whole recording before the
   first chunk is written and with the bounds moved by hand applied, so they
   are the ones the Signals and Spikes steps erase, whatever `Files`,
   `ChannelOrder` and the write filter are (the detection reads through
   `ArtifactConfig`'s own filter, and `ExcludeChannels` take no part). All of
   them are mapped with the block's place in the recording, the chunk's
   `sampleOffset`, so a `Files` subset that does not start at the first file
   erases the right samples; the running count of written samples when the
   reader gives none;
6. erase them in one pass (`blankArtifacts`); a period cut by a chunk boundary
   is held at the level before it up to the boundary and continues from there
   in the next chunk;
7. compute `scale × x + Offset`, count out-of-range samples, cast, write.

| Option | Default |
| --- | --- |
| `Files`, `ChannelOrder` | all |
| `Scale` / `Dtype` | `ds.binScale(Dtype)` / `ds.Dtype` |
| `Offset` | `0` |
| `Filter`, `FilterType`, `FilterCutoff`, `FilterOrder` | off, `"highpass"`, `300`, `4` |
| `FilterEdgeMode` | `"independent"` (each chunk filtered on its own). `"overlap"` filters each chunk with `OverlapSamples` rows of context on both sides (step 4) |
| `Blank`, `ArtifactMethod`, `ArtifactThreshold`, `ArtifactRmsWindowMs`, `ArtifactMergeGapMs`, `ArtifactMinChannels`, `ArtifactPadMs` | fall back to `ArtifactConfig` |
| `ArtifactIntervals` | `NaN`: `ManualArtifacts` plus detection as above. A `[k x 2]` list of seconds replaces both, and `[]` erases nothing. `runKilosort` passes its intervals here |
| `ArtifactFill` | `""`: `ArtifactConfig.Fill` (`"noise"`). `"zero"` writes zeros instead |
| `NoiseBandHz`, `NoiseSeed` | `NaN`: `ArtifactConfig.NoiseBandHz` / `.NoiseSeed` |
| `NoiseLevels` | `struct([])`: measured by `noiseLevels(MaxChunks=16)` before the writing pass, on up to 16 chunks spread evenly over the recording (within about 1% of the whole recording's level). Pass measured ones (`sigma`, `center`) to skip it |
| `WriteMeta` | `true` (writes a `<name>.json` sidecar next to the `.bin`) |
| `BinFile` | `ds.BinFile`; a bare file name goes in `outputFolder()` |
| `Reuse` | `false`. `true` keeps the `.bin` that is there when its sidecar's `fingerprint` is this call's (below): nothing is written, `info.reused` is `true` and `info` is rebuilt from the sidecar. `runKilosort` and `runSpikeInterface` set it |

**Atomic.** The previous sidecar is deleted first, the `.bin` is written as
`<BinFile>.partial`, its size is checked, it is renamed to `BinFile` and the
sidecar is written last. A crash, a full disk or an error leaves no `.bin` that
looks whole (the partial is removed on an error), and a sidecar always belongs
to the `.bin` beside it. A reader that has the `.bin` open (a sort running)
keeps the rename from replacing it (`EphysDataset:toBin:MoveFailed`);
`EphysTraceSource` and the others read the final name and the sidecar as before.

**The fingerprint.** The sidecar's `fingerprint` is `EphysDataset.optionsHash`
of the recording (its files and their sizes, rate, channels, length), the
chunks, `ChannelOrder`, the excluded channels, the dtype, scale and offset as
resolved, the write filter, the periods erased (the listed ones, the detector's
resolved settings, the fill, the noise band and seed) and the common
reference. A fill with a new draw every time (`NoiseSeed` `NaN`) is never
reused.

**The scale.** Without `Scale=` the `.bin` gets `ds.binScale(Dtype)`:
`ds.Scale` when it is set, else the recording's own resolution, 1 / its µV
per stored unit (`EphysReader.storageFormat`), when every channel shares one
and one stored unit maps onto one unit of an int16 `.bin` without clipping
(int16 samples, Intan's uint16 less 32768, or int8). The `.bin` then holds
the recording's own integers and nothing is quantised again: Intan and Open
Ephys headstage data at 0.195 µV, and a `recording.json` recording at its
`gain_to_uV`. Otherwise (floating-point samples such as TDT's, channels at
different resolutions, wider integers, a float `.bin`, a reader that cannot
tell) the default `1/0.195` is used. `info.scaleSource` and the sidecar's
`scale_source` say which, and why. Filtering, a common reference and an
artifact fill change the values, so only an unprocessed `.bin` is lossless.

For integer dtypes, values outside the class range are **clipped** by the
cast. Clipping is counted (`info.nClipped`) and reported by a warning
(`EphysDataset:toBin:Clipping`).

A noise fill first reads up to 16 chunks spread over the recording
(`noiseLevels`), and only when the call has something to erase (the detector
is on, or a period list is in effect). The level is
measured once for the whole file and one seeded `RandStream` (`NoiseSeed`)
draws every period, so the same recording and settings write the same `.bin`
byte for byte.

`toBin` never writes over the recording: a `BinFile`, or its JSON sidecar, that
is one of the recording's own files is refused before anything is opened
(`EphysDataset:toBin:WouldOverwriteRecording`). `BinFile` is therefore
`<binFolder>/<Name>.bin`, or `<Name>_ks4.bin` when `<Name>.bin` or
`<Name>.json` there is one of the recording's files (a universal-format
recording whose data file is `<Name>.bin`, with its outputs next to it).
`binFolder()` is `BinDir`, or `outputFolder()` when `BinDir` is `""`: set
`BinDir` to keep the `.bin`, which is as large as the recording, out of the
output folder. A bare `BinFile` name goes in `binFolder()`.

`info` fields: `filename`, `dtype`, `nChan`, `nSamples`, `fs`, `scale`,
`offset`, `byteOrder`, `nClipped`, `nManualArtifacts`, `nManualBlanked`,
`nAutoBlanked`, `artifactFill`, `noiseFill` (`bandHz`, `seed`, `sigma`,
`center`; empty when filling with zeros), `autoArtifact` (settings used +
`nBlanked`, `fraction`, `pctDuration`, `nIntervals`, `channelCounts`),
`nBytes`, `metaFile`. The sidecar schema is in
[file-formats.md](file-formats.md#bin-json-sidecar).

**`info = matrixToBin(X, Name=Value)`** writes an in-memory
`[nSamples x nChan]` µV matrix by delegating to
[`matrix2kilosort`](../pipeline/matrix2kilosort.m), using the dataset's
`Scale`/`Dtype`/`Fs`. Options: `BinFile`, `Scale`, `Offset`, `Dtype`, `Fs`,
`ChannelOrder`, `ChannelsAreRows`, `WriteMeta`. The code comments state that,
for the same data and options, it produces a file byte-identical to `toBin`;
`test_EphysDataset` section 4 checks this. Like `toBin`, it refuses a
`BinFile` or sidecar that is one of the recording's own files
(`EphysDataset:matrixToBin:WouldOverwriteRecording`). A write that comes up
short, as on a full disk, is an error (`MATRIX2KILOSORT:ShortWrite`): the
incomplete `.bin` is deleted, no sidecar is left and nothing is recorded in the
manifest.

### Running Kilosort4

`runKilosort` writes the recording to a `.bin` and runs Kilosort4 on it. It
refuses to run when the artifact intervals cover more than
`EphysDataset.MaxSilencedFraction` (half) of the recording, because Kilosort4
would then find no spikes and fail inside its template SVD; the check runs in
MATLAB before the `.bin` is written.

It launches Python through `system()` (not MATLAB's `pyenv`) as either
`"<PythonExe>" "<script>" "<config>"` or
`conda run --no-capture-output -n <CondaEnv> "<PythonExe>" "<script>" "<config>"`, with
`--device <torch device>` appended when a device is given. It:

- copies the checked-in driver script into the run folder;
- with `Launch=false`, writes every file of the run (the `.bin` included) and
  returns without starting it. `result = ds.launchSorting(result)` starts it
  later. `EphysPipeline.runSorting` waits for a free slot in between, and the
  app's monitor starts queued runs this way
  ([Background Kilosort4 runs](EphysPipeline.md#background-kilosort4-runs));
- moves an earlier sort's curation out of the results folder and deletes any
  stale `ks4_status.json` and `ks4_exit.txt` before launching (`launchSorting`,
  below);
- takes a **sort lock** (`RunLock`, `<Name>_sort.lock.json` in the output
  folder) before it writes the `.bin`, so a second session cannot write the
  same files (`RunLock:Held`); `launchSorting` gives it up when a blocking run
  ends, a background run's ends with the run. A `.bin` the dataset already has
  is kept when its sidecar says it is of this recording and these settings
  (`toBin` `Reuse`), so a second sort does not write it again (the log says
  `Reused`);
- supports blocking (`Wait=true`, default) or detached background (`Wait=false`)
  execution.

#### `result = launchSorting(result, Wait=, Device=)`

Starts a run that `runKilosort` prepared with `Launch=false`. `runKilosort`
calls it itself unless `Launch=false`.

| Option | Default |
| --- | --- |
| `Wait` | `true`: block until Kilosort4 finishes; `false` launches it detached |
| `Device` | `""`: the torch device for this run (`"cuda:0"`, `"cuda:1"`, `"cpu"`), passed to the driver as `--device`. It overrides a `torch_device` in the run's settings. `""` leaves the device to those settings, or to Kilosort4 (the first GPU) |

Kilosort4 overwrites its own output in the results folder but not the curation
of an earlier sort there, and its cluster ids start again at 0, so that sort's
notes and phy labels would land on unrelated units. Before a run they are moved
into `<resultsDir>\previous_<yyyyMMdd_HHmmss>` (never deleted;
`result.previousDir`): `cluster_notes.tsv`, phy's `cluster_group.tsv` (header
`cluster_id<TAB>group`; Kilosort4's own copy of `cluster_KSLabel.tsv` stays),
`cluster_info.tsv`, any other `cluster_*.tsv` but Kilosort4's `cluster_KSLabel`
/ `ContamPct` / `Amplitude`, and phy's `.phy` cache. When a file cannot be moved
(phy has the folder open), those already moved go back and
`EphysDataset:launchSorting:SetAsideFailed` is thrown before anything starts;
a launch that does not start puts them back too. So does a blocking run that
fails before it touched the earlier sort (a missing Python, conda env or
package); `result.previousDir` is then `""`. After any other failure of a
blocking run they stay in `previous_*`, which the warning names. They move at
launch, not when the run ends, because `run_ks4.py` removes the old sort's
files at its start and Kilosort4 rewrites `cluster_group.tsv`: from then on the
old labels belong to nothing.

A **background** run that fails does not put them back. If it failed at
startup, the results folder still holds the earlier sort (its
`spike_clusters.npy` is older than the run), now read without its phy labels:
move the files of that run's `previous_*` folder back into the results folder
yourself. If `spike_clusters.npy` is gone or newer, leave them where they are.

How the run was set up (`result.processing`, made by `runKilosort`) goes into
`Processing.sorting` only once the run is `"done"`: `launchSorting` leaves it
in the run folder as `sorting_record.json`, and `settleSortRun` takes it into
the dataset at once after a blocking run that exited cleanly, or at the next
`writeManifest` after a background run is done (whoever writes it, also the
app's monitor). A run that fails or is stopped records nothing. The run's
status file goes into the sort lock, which a blocking run gives up when it ends.

On Windows a background run is started through a batch file written to the run
folder, `<runDir>\ks4_launch.cmd`, so paths with `&` or `^` in them work. A
launch that fails writes the exit marker (so the slot frees) and throws
`EphysDataset:launchSorting:LaunchFailed`.

`[stopped, message] = EphysDataset.stopSortRun(statusFile)` stops a
background run that is going. First `ks4_status.json` is written as
`{"state": "canceled", "message": "stopped by the user"}`, so `sortRunState`
returns `"canceled"` from then on and the slot frees (a monitor polling while
the processes are ended never sees a run that exited without a status). Then
every process whose command line names the run folder's driver (the
launcher's `cmd.exe`, conda, Python) is ended with its children
(`taskkill /T` on Windows, `pkill` elsewhere), and `ks4_exit.txt` is written.
`message` says how many processes were ended. It does nothing (`stopped`
false) when the run is not running; a run whose processes are already gone is
marked canceled all the same. What Kilosort4 wrote so far stays. A blocking
run cannot be stopped this way.

`n = EphysDataset.sortRunProcesses(statusFiles)` counts, per run, the
processes `stopSortRun` would end: those whose command line names the run
folder's driver. One search covers every run (`Win32_Process` through
PowerShell on Windows, `pgrep` elsewhere); `n(k)` is `NaN` where it failed. A
run whose launcher never ended, as when the computer restarted under it,
leaves no exit marker, so `sortRunState` still says `"running"`; it has 0
processes here. The app checks this before it follows the runs it kept at
Close again, and `sortRunLive(statusFiles)` does it for the slots: about every
30 seconds, for a run still `"running"` 30 seconds after it was first seen, one
search counts the processes of all of them, and a run with none left gets its
exit marker written and reads `"error"`. A run launched on another computer
(the `host` in its `sorting_record.json`, on a shared drive) stays `"running"`
until its own files say that it ended: its processes cannot be counted from
here. `sortingSlot` (so
`waitForSortingSlot`, the app's monitor), `EphysPipeline.activeRun` and the
output transfer's wait for a sort ask `sortRunLive`, so a run whose launcher was
killed frees its slot instead of holding it for ever.

`launchSorting` errors on a dry run's result (`EphysDataset:launchSorting:DryRun`) and on a
device that `EphysDataset.isTorchDevice` rejects (only `cpu`, `mps`, `cuda`
and `cuda:N`). It returns the result with `command` (as run, `--device`
included), `status`, `wait`, `background`, `device`, `launched` (`true`) and
`previousDir` (`""` when there was nothing to move)
set, and adds a `launchSorting` entry to the manifest.

In blocking mode, output is captured and written to `ks4_run.log` after the
process exits. In background mode, output is redirected to `ks4_run.log` with
`PYTHONUNBUFFERED=1`, and `result.status` is the **launcher's** status, not
Kilosort4's exit code. Either way the Python script writes `ks4_status.json`
(`state` `"done"` or `"error"`) when it finishes. A background run also
leaves an empty `ks4_exit.txt` (`EphysDataset.SortExitMarker`) next to it
once the process has exited, for any reason. `[state, message] =
EphysDataset.sortRunState(statusFile)` reads both. It returns `"running"`
until the status file is complete. It returns `"done"` / `"error"` (or
`"canceled"`, for a run ended by `stopSortRun`) from the status, and
`"error"` when the process exited without writing a status (a missing Python
or conda env, a crash).

#### `result = runKilosort(Name=Value)`

Unless `DryRun=true` or `BinFile` names an existing `.bin`, it first writes the
recording to `ds.BinFile` with `toBin(ArtifactIntervals=iv)`, erasing the
artifact intervals (`ArtifactIntervals`, else `artifactIntervals()`) as
`ArtifactConfig.Fill` says - with noise by default. It then
writes `settings.json` and a copy of
[`run_ks4.py`](../pipeline/@EphysDataset/run_ks4.py) into `ResultsDir` (default
`kilosortDir()`) and calls `kilosort.run_kilosort`. The phy output lands
directly in that folder. A dry run writes no `.bin` and puts its
`settings.json` and `run_ks4.py` only into `<ResultsDir>\dryrun`
(`result.runDir`), never over the files of a run already there, which record
how its results were made; its `settings.json` still names `ResultsDir` as
`results_dir`.

`settings.json` also records `bin_scale`, the `.bin`'s units per µV (`binScale()`
when this call writes the `.bin`, else the sidecar's `scale`), which
`readPhyUnits` needs to give templates in µV; `run_ks4.py` does not pass it to
Kilosort4. With [shank spacing](#shank-spacing) it also records
`shank_spacing` and `true_probe`, which are for `run_ks4.py` too.

- Kilosort4 high-passes the `.bin` itself. Its own reference (`do_CAR`, the
  median across the probe's channels) is turned off (`do_CAR = false` in
  `settings.json`, over `ExtraSettings`) whenever the `.bin` carries the common
  reference (`ArtifactConfig.Reference` `"car"` / `"cmr"`; for a `BinFile`
  given, the reference its sidecar records), so the recording is referenced
  once. With `"none"` it is Kilosort4's to apply, on by default.
- Computing `ArtifactIntervals` with `ArtifactConfig.Enabled` scans the **whole
  recording in MATLAB** before Python is launched, even for a background run.
- The probe's `chanMap` indexes `.bin` rows directly; sites are not matched to
  channels by their native number. So for a recording with a channel disabled
  at acquisition, the probe must already account for the gap.
- `run_ks4.py` passes `run_kilosort` arguments found in the settings
  (`do_CAR`, `invert_sign`, `bad_channels`, ...) as arguments, and drops and
  logs any other key Kilosort4 does not recognize. A `torch_device` in the
  settings, or `--device` on its command line (which wins), becomes
  `run_kilosort`'s `device`.

- `n_chan_bin` and `fs` resolve in this order: options, then the `.bin` JSON
  sidecar, then `NumChannels`/`Fs`.
- `data_dtype` in `settings.json` is `ds.Dtype`. If you wrote the `.bin` with a
  `Dtype=` override, pass a matching dataset `Dtype`.
- The probe is checked with [`probeMapProblems`](file-formats.md#kilosort4-probe-json)
  before the `.bin` is written: one Kilosort4 could not read (no `kcoords`,
  an extra list, site arrays of different lengths, ...) is refused with
  `EphysDataset:runKilosort:BadProbe`, the message listing every reason.
- The probe channel count is compared with `n_chan_bin`. A mismatch only warns
  (`EphysDataset:runKilosort:ProbeChannelMismatch`).
- Options: `PythonExe`, `CondaEnv`, `ProbeFile`, `ExcludeChannels`, `BinFile`
  (an existing `.bin` to sort as is), `ResultsDir`, `NChanBin`, `Fs`,
  `ExtraSettings` (merged into `settings.json`; its `shank_spacing` is taken
  out, see [Shank spacing](#shank-spacing)), `ArtifactIntervals` (`NaN` =
  `artifactIntervals()`, `[]` = none), `DryRun`, `Wait`, `Device`, `Launch`
  (`false` writes the `.bin` and `settings.json` and returns; see
  `launchSorting`).
- `result` fields: `status`, `command`, `driverCommand`, `stdoutLog`,
  `scriptPath`, `settingsPath`, `resultsDir` (where Kilosort4 writes its
  output), `runDir` (the folder holding `settings.json` and `run_ks4.py`:
  `resultsDir`, or `resultsDir\dryrun` for a dry run),
  `binFile`, `probeFile` (the probe Kilosort4 sorts with), `trueProbeFile`
  (the probe whose positions the output has: `probeFile` unless the shanks
  were spaced), `shankSpacing` (µm added between shanks, 0 when none),
  `excludeChannels`, `nExcludedChannels`, `dryRun`,
  `wait`, `statusFile`, `background`, `device`, `launched`, `previousDir`.

#### Channel exclusions

`ExcludeChannels` holds 1-based indices of the recording's amplifier channels
(the `.bin` row order). `runKilosort` writes `<probe>_excluded.json` into the
run folder (`result.runDir`) with every probe site whose `chanMap + 1` is in the list removed
from `chanMap`, `xc`, `yc` and `kcoords`. `n_chan` is unchanged (it equals
`n_chan_bin`), the channels stay in the `.bin`, and the original probe file is
not modified. The derived probe is written by `writeProbeMap`, so with one
site left its arrays are still JSON lists, as Kilosort4 needs; excluding every
site is refused (`EphysDataset:runKilosort:AllExcluded`). By default the list
is `excludedChannels()`: `ExcludeChannels` plus the
[bad channels](#bad-channels).

#### Shank spacing

`ExtraSettings.shank_spacing` (µm, from `Sorting.KS4.shank_spacing`; 0 = off)
moves the probe's shanks apart for the sort only. Kilosort4 picks a channel's
neighbors by distance alone, so this keeps whitening and its other
distance-based steps on one shank ([why and how much](kilosort4-notes.md#shank_spacing)).

- `runKilosort` writes `<probe>_spaced.json` into the run folder. The shanks
  (`kcoords` groups, in order of their mean `xc`) move 0, 1, 2, ... ×
  `shank_spacing` µm along x. With excluded channels, the `_excluded.json`
  probe is the one spaced (`<probe>_excluded_spaced.json`).
- The probe map itself is never modified, and a one-shank probe is sorted as
  it is.
- `settings.json`'s `probe` names the spaced copy. `true_probe` names the
  probe it came from, and `shank_spacing` records the distance. The run logs
  the nearest distance between shanks before and after, next to the farthest
  distance within one shank.
- After Kilosort4 finishes, `run_ks4.py` gives the output the true layout
  back. `channel_positions.npy` gets each site's position from `true_probe`,
  matched by `chanMap`. Each spike in `spike_positions.npy` moves back by the
  shift of its nearest site. `ops.npy` and Kilosort4's `spike_positions.png`
  keep the spaced layout.
- A negative or non-finite value is refused
  (`EphysDataset:runKilosort:BadShankSpacing`; the config's `validate` reports
  it too).

#### Sorted output

- `kilosortDir()` returns `<outputFolder>/kilosort4`, where `runKilosort`
  writes its bookkeeping and Kilosort4 its phy files.
- `kilosortResultsDir()` returns `kilosortDir()`.
- `Sorter` (property, default `"kilosort4"`) is the sorter whose run folder
  is the dataset's sorted output: `"kilosort4"`, or a SpikeInterface sorter
  name ([Running a SpikeInterface sorter](#running-a-spikeinterface-sorter)).
  `EphysPipeline.applyConfigToDatasets` sets it from the config's
  `Sorting.Sorter`. The manifest records it (`kilosort.sorter`) but does not
  set it.
- `sortRunDir()` is the run folder of `Sorter`, `sortRunDir(sorter)` that
  of another: `kilosortDir()` for Kilosort4, else
  `<outputFolder>/si_<sorter>`.
- `sortingResultsDir()` is the folder **associated** with the dataset:
  `SortingDir` when set (a folder you chose, anywhere; the GUI's **Use
  folder...**), else `sortRunDir()`. The manifest records it as
  `sorting` with `source` `"manual"` / `"auto"`, and a manual folder is
  restored on the next scan as recorded, even while it is not there (a disk
  that is not connected): `sortingMissing()` is then true, and the steps that
  read sorted units report it missing instead of using another sort.
- `hasPhyOutput()` is true when that folder has `params.py`;
  `hasKilosortResults()` when it has `spike_clusters.npy`.
- `EphysDataset.resolvePhyDir(folder)` (static) returns `folder` when it holds
  `params.py`, else `folder/kilosort4` when that does, else `folder`.

#### Reading sorted units

**`units = EphysDataset.readPhyUnits(resultsDir, Name=Value)`** (static) is the
one reader of phy-format sorter output; **`units = ds.readSortedUnits(...)`**
wraps it with the dataset's defaults (`sortingResultsDir()`, `Fs` as the
fallback rate, the channel numbers and native channel names, and `unitIdentity()` for the labels). The Review tab,
`ChronuxDataset.spikes`, `spikesToMat` and `exportNWB` all read through it,
so they agree on labels, times, channels and notes.

| Option | Default | Meaning |
| --- | --- | --- |
| `Groups` | `[]` (all) | keep only clusters with these labels, e.g. `["good" "mua"]` (errors when no label table exists) |
| `IncludeNoise` | `false` | keep clusters labeled `noise` |
| `Templates` | `true` | read `templates.npy` for the peak channel and waveform |
| `FullTemplates` | `false` | also return every unit's `[nS x nChan]` template |
| `ChannelMap` | `channel_map.npy + 1`, else the identity | `[1 x nChanSorted]` 1-based recording channel of each sorted channel |
| `ChannelNumbers` | dataset's | fill the `channelNumber` column |
| `ChannelNames` | dataset's native names | fill the `channelName` column |
| `FsFallback` | `NaN` (error) | rate to use, with a warning, when `params.py` has no `sample_rate`; never a silent 30 kHz |
| `Identity` | `struct([])` | `subject`, `recordingStart`, `labelSuffix`, `datasetKey` of the recording (`readSortedUnits` passes `unitIdentity()`); empty = labels without the recording |

`units` is one scalar struct with column-aligned fields, one row per unit:

| Field | Meaning |
| --- | --- |
| `unitId` | cluster id in `spike_clusters.npy` |
| `label` | `<class><id>_<subject>_<yyMMdd>T<HHmm>`, e.g. `su042_1255_260908T1039` (the id has at least 3 digits); just `<class><id>` without an `Identity` |
| `class` | `su` (phy `good`), `mua`, `noise`, `uns` (`unsorted` or blank), `other` (any other phy label; warning `EphysDataset:readPhyUnits:OtherGroup`) |
| `group` | the phy / Kilosort label as written (`good` / `mua` / `noise` / `unsorted` / other) |
| `notes` | text from `cluster_notes.tsv` next to the sort (`""` when none); see [Unit notes](#unit-notes) |
| `subject`, `recordingStart`, `datasetKey` | the recording the unit came from (`""` / `NaT` / `""` without an `Identity`) |
| `channel`, `channelName`, `channelNumber` | 1-based peak **recording** channel, its native name (`"A-012"`, `"CH13"`; `""` without `ChannelNames`) and its hardware number (`NaN` without `ChannelNumbers`; not the probe `chanMap` value, which is `channel − 1`, the `.bin` row) |
| `ksChannel` | peak channel among the sorted channels |
| `shank` | from `channel_shanks.npy` (0 when absent) |
| `peakX`, `peakY` | site position of the peak channel (probe units, µm) from `channel_positions.npy` |
| `x`, `y` | template center: site positions weighted by the template's peak-to-peak amplitude, over the channels on the peak channel's shank with at least 25% of the peak amplitude (`NaN` without templates or positions) |
| `nSpikes`, `samples`, `times` | spike count, 0-based int64 samples, `samples / fs` (recording-relative) |
| `amplitude`, `contamPct` | `cluster_Amplitude.tsv` (else median `amplitudes.npy`), not in µV: Kilosort4's units, from the whitened data; for a SpikeInterface sorter the spike magnitudes of the 300 Hz high-passed `.bin`, in its units. `cluster_ContamPct.tsv` |
| `templateWaveform`, `templateFull`, `templateTimeMs` | peak-channel template: `templates.npy`, Kilosort4's mean of the unit's spikes in the high-passed, whitened data it sorted, unwhitened with `whitening_mat_inv.npy` transposed and not scaled by the amplitude; every channel's template (`FullTemplates`); time axis, ms from the spike (0 is the template sample Kilosort4 puts on the spike time, `nt0min`) |
| `templateUnits` | what the template values are: `"uV"` (unwhitened and divided by the `.bin`'s units per µV, `bin_scale` in the run's `settings.json`), `"bin"` (unwhitened, in the `.bin`'s units: no `bin_scale`), `"whitened"` (as Kilosort4 stores them: no usable `whitening_mat_inv.npy`) or `""` (no templates read). Unwhitened templates also undo Kilosort4's `scale` and `invert_sign` settings |

Plus per-run scalars `fs`, `resultsDir`,
`groupSource` (`"phy"` only when `cluster_group.tsv`'s header is
`cluster_id<TAB>group`, as phy writes it; `"kilosort"` for Kilosort's own call,
`cluster_KSLabel.tsv`, which Kilosort4 also copies to `cluster_group.tsv` with
the header `cluster_id<TAB>KSLabel`; else `"none"`), `curated` (`groupSource`
is `"phy"`), `labelFile`, `durationSec`,
`nChannelsSorted`, `channelMap`, `channelMapSource` (`"manual"`,
`"channel_map.npy"` or `"identity"`), `readAt`. A second output carries the
per-spike arrays for plotting. Error identifiers:
`EphysDataset:readPhyUnits:NoResultsDir` / `NoOutput` / `NoSampleRate` /
`Mismatch` / `NoClusterLabels` / `NoGroupMatch` / `BadIdentity`.

The spikes are grouped by unit once, and the `.tsv` tables are parsed
directly rather than through `readtable`, so a large sort reads quickly.
`templateWaveform` is the template; the spikes themselves are cut by
`readPhyWaveforms` (below). A new sort of the same folder sets the earlier
sort's unit notes and phy labels aside (`launchSorting`, above).

**`[W, info] = EphysDataset.readPhyWaveforms(resultsDir, samples, Name=Value)`**
(static) cuts one window per spike from the binary file the sort's
`params.py` names (`dat_path`: the `.bin` `runKilosort` wrote), prepared the
way Kilosort4 saw the data before whitening. So the windows compare directly
with the templates: the same channels, time axis and units. The Review tab
draws them (see [Review](EphysPipelineApp.md#review)).

- `samples` are `spike_times.npy` values, e.g. `units.samples{u}`. Each window
  is `samples − nt0min + (0:nt−1)`, so `W(:, c, k)` lines up with
  `units.templateTimeMs` and `templateFull(:, c, u)`. `nt` and `nt0min` come
  from `settings.json`, else from `templates.npy`'s length and Kilosort4's
  default `floor(20·nt/61)`. A spike whose window leaves the file is skipped
  (`info.skipped`).
- The windows are the sorted channels (`channel_map.npy` rows of the file),
  with each window's channel means removed. The median across the sorted
  channels is subtracted when Kilosort4 did (`do_CAR` in `settings.json`, on
  by default; `runKilosort` turns it off when the `.bin` carries the common
  reference). It is never subtracted for a SpikeInterface sort, whose
  templates are taken from the `.bin` without a further reference. Kilosort4's zero-phase high-pass (a 3rd-order Butterworth at
  `highpass_cutoff`, 300 Hz by default) runs over each window plus 10 ms on
  either side.
- `W` is `[nt × nChannels × nSpikes]` in `info.units`: `"uV"` when
  `settings.json` has `bin_scale`, else `"bin"`. Kilosort4's own preprocessed
  copy (`hp_filtered = True`, `temp_wh.dat`) is used as it is and unwhitened
  like the templates (`"whitened"` without `whitening_mat_inv.npy`).
- A `dat_path` that is not there (the output folder moved) falls back to a
  file of the same name in the results folder or one of the two folders
  above it.

| Option | Default | Meaning |
| --- | --- | --- |
| `Channels` | all | sorted channels to return (1-based, as `units.ksChannel`) |
| `MaxSpikes` | `Inf` | read at most this many of the spikes whose window fits, picked at random with a fixed seed (the same call gives the same spikes) |
| `Filter` | `true` | apply the high-pass |
| `DataFile` | `""` | binary file to read instead of `dat_path` |

`info`: `samples` (the spikes read, in time order), `skipped`, `channels`,
`binRows` (their 1-based rows of the file), `timeMs`, `nt0min`, `units`,
`dataFile`, `fs`, `highpassHz` (`NaN` when not filtered here), `car`. Error
identifiers: `EphysDataset:readPhyWaveforms:NoResultsDir` / `NoParams` /
`BadParams` / `NoDataFile` / `BadChannels`. The high-pass needs the Signal
Processing Toolbox.
[`unitTable`](../pipeline/unitTable.m) turns one or more
`units` structs or `.mat` files holding a `units` variable into a table (see
[Unit labels](EphysPipeline.md#unit-labels)).

#### Unit labels

A unit label names the recording as well as the cluster, so a unit taken out of
its file still leads back to its recording:

```text
su042_1255_260908T1039
|  |   |    |      `-- recording start, to the minute (yyMMdd T HHmm)
|  |   |    `--------- date
|  |   `-------------- subject
|  `------------------ cluster id, at least 3 digits
`--------------------- class: su | mua | noise | uns | other
```

- **`id = EphysDataset.nameIdentity(name, pattern)`** (static, never throws)
  parses the name with [`parseNameTokens`](../pipeline/parseNameTokens.m). It
  returns `subject`, `recordingStart` (datetime, to the second), `labelSuffix`
  (`"<subject>_<yyMMdd>T<HHmm>"`), `ok`, `reason` (`""`, `"pattern"`,
  `"nomatch"`, `"subject"` or `"datetime"`) and `message`.
- The pattern needs a `SubjectID` token and `Date` + `Time` tokens whose
  datetime formats give year, month, day, hour (`H`) and minute. Two-digit
  years are 2000-2099. The subject may not contain `_` or white space.
- A lab-wide subject prefix is written as literal text so it stays out of the
  label: `"SUBJ-ID-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"` gives
  `SUBJ-ID-1255_260908_103949` the subject `1255`.
- **`id = ds.unitIdentity()`** applies `NamePattern` to `Name` and adds
  `datasetKey`. When the name cannot label units it throws
  `EphysDataset:unitIdentity:Pattern` / `NoMatch` / `Subject` / `DateTime`;
  `readSortedUnits` calls it before reading any sorter output, so units are
  never written without their recording.
- The recording time comes from the name (Intan RHX names files from the
  recording start), not from `AcqDate`.
- Two recordings of one subject that start in the same minute would share
  labels. `EphysProject.unitIdentities` reports them as `collision`, and the
  pipeline's `plan()` stops the steps that would write those units.

#### Unit notes

Per-unit notes live next to the sort in `cluster_notes.tsv`, phy's format for a
custom cluster label (a header `cluster_id<TAB>notes`, then one row per
cluster). Type them in phy (label a cluster with the field `notes`) or in the
Notes column of the app's Review tab; every read picks them up as
`units.notes`.

- **`file = EphysDataset.writeUnitNotes(resultsDir, unitIds, notes)`** sets the
  notes of those clusters, keeps the other rows, turns tabs and line breaks
  into spaces and removes the row of an empty note.
- **`[ids, notes, file] = EphysDataset.readUnitNotes(resultsDir)`** reads them
  (empty outputs when there is no file).

#### Unit quality metrics

**`[units, Q] = ds.unitQuality()`** (or `ds.readSortedUnits(Quality=true)`)
adds to each sorted unit the quality metrics of
[SpikeInterface](https://spikeinterface.readthedocs.io) 0.105's
`spikeinterface.metrics.quality`, with its default parameters, as column
fields of `units` (`Q` is the same as a table). [`unitQualityMetrics`](../pipeline/unitQualityMetrics.m)
computes them; `test_UnitQuality` checks every one against the values
SpikeInterface itself gives ([`tools/golden/unit_quality_golden.py`](../tools/golden/unit_quality_golden.py)):

| Field | Meaning | NaN when |
| --- | --- | --- |
| `firingRate` | spikes / the sorted span (Hz) | |
| `isiViolationsRatio`, `isiViolationsCount` | V T / (2 N² (1.5 ms − 0)): the rate of a hypothetical contaminating unit relative to the unit's (Hill et al. 2011); V the intervals under 1.5 ms | |
| `presenceRatio` | the fraction of the span's whole 60 s bins with a spike | the span is under 60 s |
| `amplitudeCutoff` | the fraction of spikes missed below the detection threshold, from the histogram of Kilosort4's per-spike amplitudes (`amplitudes.npy`): 500 bins, smoothed and truncated to whole counts as SpikeInterface does; at most 0.5 | under 2500 spikes |
| `snr` | the template's largest \|value\| on the peak channel (when `templateUnits` is `"uV"`) over the noise of the recording on that channel: `noiseLevels`, high-passed at the sort's `highpass_cutoff` (300 Hz) with a 3rd-order filter, as Kilosort4 filters, over 4 chunks | no uV templates |
| `driftPtp`, `driftStd`, `driftMad` | the unit's median depth (`spike_positions.npy`'s y) in each whole 60 s interval with 100 spikes or more, less its median over all spikes: range, SD, MAD (µm) | no positions; fewer than 2 intervals; over half lacking spikes |

The span is what Kilosort4 sorted: `tmin` to `tmax` of the sort's
`settings.json` (the whole recording by default) of the `.bin` it names, else
of the recording; spike times count from the recording's start, so the span's
start is subtracted first. `units.quality` records the settings, the span and
where its length came from, how SNR was measured and the cache. The metrics of
every cluster of the folder, and the noise of each channel measured, are
cached in `<resultsDir>/quality_metrics.json` ([format](file-formats.md#unit-quality-metrics-quality_metricsjson))
with the size and time of the files they came from: a merge or split in phy,
which rewrites `spike_clusters.npy`, makes it stale. **`EphysDataset.unitQualityOf(units,
info, NumSamples=)`** does the same without a dataset (and without SNR unless
given `NoiseFcn`).

**Criteria.** [`unitQualityPass(units, criteria)`](../pipeline/unitQualityPass.m)
says which units meet good-unit criteria ([`unitQualityCriteria`](../pipeline/unitQualityCriteria.m)):
by default `isiViolationsRatio < 0.5`, `presenceRatio > 0.9` and
`amplitudeCutoff < 0.1`, the Allen Institute's for its Visual Coding
Neuropixels units, strict as there; `snrMin`, `driftPtpMax` and
`firingRateMin` are off (NaN). A metric that is NaN is unknown and passes
unless `unknown = "fail"`; the second and third outputs list the criteria
each unit fails and those it could not be judged on. The pipeline config
keeps its criteria in `Sorting.Quality` (the Review tab's QC column and QC
report), the analysis config in `UnitSelection.quality` (`selectUnits`).

**QC page.** [`writeUnitQualityReport(units)`](../pipeline/writeUnitQualityReport.m)
writes `<resultsDir>/quality_report.html`: the units per class and how many
meet the criteria, the criteria, a histogram of each metric with its
threshold, a row per unit with the failed metrics marked, and each good
unit's mean waveform. The table lists the units labeled good first (those
meeting the criteria first among them), then the rest; a click on a column
header sorts it by that column (again: reversed; a third time: back to that
order), and a good unit's label links to its waveform. The waveform is the
mean, with its SD as a band, of up to `WaveformSpikes` (default 100) of the
unit's spikes on its peak channel, cut from the sorted `.bin` as
`readPhyWaveforms` cuts them; when that file is gone the unit's template is
drawn, and the page says why (`WaveformSpikes=0` draws the templates without
reading; `ProgressFcn=@(done, total, message)` hears each good unit first, as
the Review tab's **QC report** dialog counts them with the time left).
Under each waveform is the unit's firing rate over time: its spikes in each
of `RateBins` (default 60) equal bins of the recording, or of the part that
was sorted, over the bin width, in spikes/s. Each strip has its own scale,
its highest bin at the top; bins without a spike are shaded, so a unit that
fades in or drops out shows; the caption gives the highest rate, the bin
width and how many bins are empty. The presence ratio counts whole 60 s bins
instead and leaves the rest of the recording out, so the two can differ.
`RateBins=0` leaves the strips out; when the recording's length or the spike
times are missing, the page says so in their place. One
HTML file with one small inline script, no external files.

**Comparing sorter settings.** [`sortSweep(ds, variants)`](../pipeline/sortSweep.m)
sorts the dataset once per variant (`struct('name', ..., 'settings', ...)`,
the settings being `runKilosort`'s `ExtraSettings`) into
`<outputFolder>/kilosort4_sweep/<name>`, every variant on the same `.bin`, and
compares them: units per class, units meeting the criteria and the median of
each metric (`R.summary`), every unit with its variant (`R.units`), a QC page
per sort and, with `ReportFile=`, one page comparing them.
`sortSweep(ds, folders)` compares sorts that exist; `DryRun=true` writes each
variant's `settings.json` and `run_ks4.py` only.

```matlab
[units, Q] = ds.unitQuality();
pass = unitQualityPass(units);                    % the default criteria
writeUnitQualityReport(units);                    % kilosort4/quality_report.html
v = struct('name', {"th8", "th10"}, 'settings', {struct('Th_universal', 8), struct('Th_universal', 10)});
R = sortSweep(ds, v, ReportFile=fullfile(ds.outputFolder(), "sweep.html"));
```

`exportNWB` reads the
units with their metrics (`UnitQuality=true`, the default; the pipeline's
`Export.UnitQuality`); a sort whose metrics cannot be computed is exported
without them, with a warning (`EphysDataset:exportNWB:NoUnitQuality`).
`unitTable` has a column per metric (NaN for units without them).

### Running a SpikeInterface sorter

`runSpikeInterface` is `runKilosort` for the sorters
[SpikeInterface](https://spikeinterface.readthedocs.io) runs
(`spikeinterface.run_sorter`): `spykingcircus2`, `tridesclous2`, `lupin`,
`simple`, and any other installed in the Python env (`mountainsort5`, ...).
It writes the same `.bin` (the artifact intervals blanked, the common
reference applied once), and the same refusals apply (a probe that cannot be
read, more than half of the recording blanked). Then it writes
`settings.json`, the sorter's parameters as given (`si_params.json`) and a
copy of [`run_si.py`](python-drivers.md#run_sipy) into
`<outputFolder>/si_<sorter>` and starts it with `launchSorting`, as
`runKilosort` does: blocking or in the background (through `si_launch.cmd`),
or not at all with `Launch=false`. The run writes `si_run.log` and, when it
ends, `si_status.json` (`done` with `num_units` and `num_good`, or `error`),
so `sortRunState`, `stopSortRun` and the app follow it as they follow a
Kilosort4 run.

When the `.bin` carries the common reference (`car` / `cmr`), the sorter's
own is kept out: a `do_CAR` / `car` parameter is set false, and the median
reference SpikeInterface's internal sorters take on 32 channels or more is
skipped. With no common reference the sorter's own is the one.

`run_si.py` writes the sort as phy files straight into the run folder, in
the layout Kilosort4 leaves, so phy, `readPhyUnits`, the Review tab, the QC
report, the exports and the analysis read it unchanged:

- `channel_map.npy` holds `.bin` rows and `params.py` names the `.bin` (no
  copy of the recording);
- `templates.npy` is dense and not whitened (`whitening_mat_inv.npy` is the
  identity), from a 300 Hz high-pass of the `.bin`; with `bin_scale` in
  `settings.json` the templates come out in uV, and the template sample on
  the spike time is `nt0min` there;
- `amplitudes.npy` holds magnitudes and `spike_positions.npy` each spike's
  center of mass, so the [quality metrics](#unit-quality-metrics) (drift
  included) work as for Kilosort4;
- `cluster_SILabel.tsv` labels each unit `good` or `mua` by the good-unit
  criteria (`Quality`), with SpikeInterface's quality metrics and
  `unitQualityPass`'s rules (these sorters label nothing themselves), and
  `cluster_group.tsv` is its copy with the header `cluster_id<TAB>SILabel`,
  as Kilosort4 copies `cluster_KSLabel.tsv`. `readPhyUnits` says
  `groupSource` `"spikeinterface"` for them, `"phy"` once phy saved its own.

#### `result = runSpikeInterface(Name=Value)`

| Option | Default |
| --- | --- |
| `Sorter` | `Sorter` of the dataset; `"kilosort4"` is refused (`EphysDataset:runSpikeInterface:BadSorter`): `runKilosort` runs it |
| `Params` | `""`: the sorter's parameters as JSON text, an object (`""` = its defaults). `run_si.py` merges them over SpikeInterface's defaults (nested objects key by key) and drops, with a note in the log, top-level names the sorter does not have. Text that is not a JSON object: `EphysDataset:runSpikeInterface:BadParams` |
| `Quality` | `unitQualityCriteria()`: the good-unit criteria the labels follow |
| `NJobs` | the computer's cores: SpikeInterface's workers (threads) |
| `ResultsDir` | `sortRunDir(Sorter)` |
| `PythonExe`, `CondaEnv`, `ProbeFile`, `ExcludeChannels`, `BinFile`, `ArtifactIntervals`, `NChanBin`, `Fs`, `DryRun`, `Wait`, `Device`, `Launch`, `Provenance` | as for `runKilosort`; `Device` is passed on and not used |

`result` has `runKilosort`'s fields (`sorter` is the SpikeInterface sorter).
A dry run writes into `<run folder>/dryrun`.

#### `[sorters, info] = EphysDataset.spikeInterfaceSorters(PythonExe=, CondaEnv=)`

Runs [`si_sorters.py`](python-drivers.md#si_sorterspy) with that Python and
returns the installed SpikeInterface sorters (`name`, `version`, `params`:
the defaults as indented JSON text, `descriptions`: a table Parameter /
Default / Description). `info` has `spikeinterface` (its version), `python`
and `when`. The Sorting tab's **Find SpikeInterface sorters** calls it.
Throws `EphysDataset:spikeInterfaceSorters:Failed` with Python's output when
the script does not run.

Small static helpers: `isSpikeInterfaceSorter(name)` (an identifier other
than `kilosort4`), `sorterLabel(sorter)` (`"Kilosort4"` or `"<sorter>
(SpikeInterface)"`), `sorterOfRunDir(folder)` (the sorter of a
`si_<sorter>` folder, else `"kilosort4"`) and `sorterParamsProblem(text)`
(why the text is not a sorter's parameters, `""` when it is).

### Derived signals (the `intan2matlab` processing)

**`[Y, ev, info] = deriveSignals(Name=Value)`** reads the whole recording through
`readData` (single precision; any layout) and derives the requested signals.
The MUA and spike-band filters run in double through `filterContinuous`, a
block of channels at a time, into single outputs. Bad channels (`badChannels`,
columns of the kept data) are interpolated from the probe geometry
(`channelLayout`) of the `probeFile` option, else of `ProbeFile`;
`EphysPipeline` passes the probe it sorts with, so a dataset without a probe
of its own uses the config's default probe. `labelField`, `lineNames` and
`invertedLines` default to the dataset's `TrialConfig`. Row k of a signal is at
`(k − 1) / info.<type>.Fs`, and `info.<type>.nSamples` is its row count.
The dataset's common reference (`ArtifactConfig.Reference`, [above](#common-reference-car--cmr))
is subtracted, once, from the signals `referenceSignals` names (default
`["MUA" "SPIKE"]`; `[]` for none): the LFP is taken as recorded unless it is
listed. The reference is taken over every channel of the recording, so with
one every channel is read and `keepAmpChannels` picks from them. The signals
taken as recorded are derived first; then the reference is subtracted in
place and the referenced ones are derived, so a mix costs one read (and one
more copy of the recording only for a SPIKE band taken as recorded next to a
referenced signal). `info.reference` reports it: `mode`, `channels` (the
channels it was taken over) and `signals` (the signals it was subtracted
from; `mode` is `"none"` when there are none), and each signal's
`info.<TYPE>.reference` says `"none"`, `"car"` or `"cmr"`, so a
per-type file carries its own. While `ArtifactConfig.ICA` is on and the dataset removes
components (`ICARemove`), the signals `icaSignals` names (default
`["LFP" "MUA" "SPIKE"]`; the pipeline sets it from `Signals.LFP_ICA`, `MUA_ICA`
and `SPIKE_ICA`) take [ICA denoising](#ica-denoising) at its place in the
[order of the denoising steps](#the-order-of-the-denoising-steps): by default
after the line-noise removal and before the local and the common reference,
which are then taken over the cleaned channels. With the reference placed
before ICA, those signals take the reference first, even if
`referenceSignals` leaves them out, because the model is fitted on referenced
data. The projection spans
every fitted channel, so with it every channel is read and `keepAmpChannels`
picks from them. The removed components' time courses (`[nSamples x r]` double)
are held from the read until the kept columns are cleaned. A signal that takes the
reference but not ICA, next to one that takes ICA, costs a second read of the
recording (the removed share cannot be added back exactly in single precision),
and the progress names that read. `info.ica` holds `icaRecord` (method, key,
components removed, their source, channels, `UR` and `AR`, which rebuild the
projection, the ICA options and `varianceRemoved`) with `signals`, the signals
that took it, and `info.<TYPE>.ica` says per signal whether it did; all are
absent when no signal took it, so those files are as they were. A dataset ICA
cannot be applied to (`icaProblems`: components never chosen, or chosen on another
model) is the error `EphysDataset:ICA:Problems`; an unknown name in `icaSignals`
is `EphysDataset:deriveSignals:icaSignals`. With a reference, the automatic
bad-channel detection runs first, on the LFP as recorded (before ICA too); with
none, it waits for the finished LFP, which is ICA-cleaned when the LFP takes ICA.
With `artifactIntervals` (`[k x 2]` recording-relative seconds, half-open;
default none) the samples those periods cover (`artifactSamples`) are replaced
in the amplifier data, per channel, by a straight line from the mean of 1 ms
before the period to the mean of 1 ms after it, before any signal is
derived: LFP, MUA and SPIKE all derive from the filled data, so no filter or
resampler spreads an artifact into its neighbors. The two 1 ms windows lie
beyond a guard of 1 ms less `ArtifactConfig.PadMs` (none from 1 ms of padding
up), so an unpadded period's levels are not taken from the artifact's skirt.
AUX and the digital events
are not touched. `info.artifacts` reports it: `intervals` (merged; `zeros(0,2)`
for none), `fill` (`"line"`) and `nSamples` (recording samples replaced).
The recording is held whole in memory, so before the read
the need (samples × channels × 4 bytes × the copies at the peak) is compared
with the `memoryLimit` option (default 80% of MATLAB's largest array, Windows
only) and `EphysDataset:deriveSignals:Memory` says what it is and how to
reduce it, instead of failing after the long read; a NaN or Inf sample is an
error (`:NonFinite`). With a reference, the channels the Signals step lists
bad, or the automatic detection finds (on the LFP as recorded, before the
reference), are left out of the average, and the kept channels the dataset
excludes are no donors of any interpolation. The line noise is removed from
every signal, with [`removeLineNoise`](#line-noise-removelinenoise), at its
place in the order (by default first, before ICA and the reference, so from
the reference itself too); the artifact periods are left out of its fits
(`info.lineNoise`). The `lineNoise` option (`Enabled`, `Hz`, `Harmonics`, ...)
sets it; by default it is the dataset's own, `ArtifactConfig.LineNoise`,
which every read takes too.

**In another order.** In the default order the signals are made as described
above. When the steps that act are in another order
(`ArtifactConfig.DenoiseOrder`), the signals that take the same steps are
grouped, and each group is read on its own and taken through its steps, in
that order, over every channel: one more read of the recording per group
after the first, which the progress names. `info.denoiseOrder` holds the
order (`"Reference>ICA>LineNoise"`); a signal made in the default order has
no such field, so its files are as they were.
**The CSD.** `dataTypeOut` may hold `"CSD"`, the current source density
along the probe's columns of sites, and `referenceSignals` and `icaSignals` may
name it (`icaSignals` does by default, `referenceSignals` does not). Its
potentials are derived as the LFP is, with their own rate and filters
(`CSD_Fs`, `CSD_bpLoHi`, `CSD_NotchHz`, `CSD_NotchBW`), in the state of their own
ICA and reference entries and the artifact periods erased; a channel the step
interpolates as bad is left out of the estimate, not used (its site stays a
point, estimated from the good sites by the spline iCSD and kCSD; the delta, step
and standard iCSD stop with `csdEstimator:BadChannel`). Then one linear estimator per column of the probe
([`csdEstimator`](CSDEstimate.md#estimating-a-csd-from-a-script); the `csd`
option holds its options, the fields of `csdOptions`) is applied to the whole
session (`csdApply`), and the potentials are let go. `Y.CSD` is `[nSamples x
nPoints]` single, µA/mm³, positive = source, and `info.CSD` holds the potentials'
rate and filters and the estimator (`labels`, `points`, `columns` with each
column's matrix `W`; [the fields](file-formats.md#the-csd-infocsd)). The
columns come from the `probeFile` option, else `ProbeFile`, through
[`csdColumns`](#probe-layout); the channel remap does not apply to the CSD. A
dataset whose kept channels give no column (no probe positions, or no shank
column of 3 or more channels) gets none: `Y.CSD` empty, no `info.CSD`, the
warning `EphysDataset:deriveSignals:NoCSD`. `[Y, ev, info, csdError] = deriveSignals(...)`
has an optional fourth output: with it, an error of the CSD's estimate is returned
(`csdError`, an `MException`; the other signals are made all the same and `Y.CSD`
is empty), without it the error is raised. `toMat` returns it as `out.csdError`
and writes the other files; when the CSD's file was the only one to write the
error is raised. With the CSD not asked for, nothing
of it is in `info.importOptions`, so a run without it is as it was before.

`intan2matlab` is a thin wrapper around it. The full option list, processing
order and outputs are documented in [intan2matlab.md](intan2matlab.md).

**`out = toMat(Name=Value)`** runs `deriveSignals` and saves `Y`, `events`,
`info` and a `conversion` provenance struct to one MAT-file, or
with `SeparateFiles=true` to one MAT-file per signal type,
`<File without .mat>_<TYPE>.mat` (names from `EphysDataset.signalFiles`; `TYPE` is one of `DatasetOutputs.SignalTypes`: `LFP`, `MUA`, `SPIKE`, `AUX`, `CSD`; `AUX` and `CSD` files are written only when the recording has aux inputs, or the probe gives a column). Each
per-type file has the same variables, with `Y` / `info` holding only its signal.
Every file carries `info.artifacts`, so whatever reads one signal knows which
of its rows the erased periods cover.

| Option | Default |
| --- | --- |
| `File` | `<outputFolder>/<Name>_extract.mat` (the base name when `SeparateFiles`) |
| `SeparateFiles` | `false`: one file; `true`: one file per signal type |
| `Types` | all: with `SeparateFiles`, the signal types whose files are written. The others are derived all the same (the automatic bad channels come from the LFP), but not saved, so each file written is the one a write of them all gives. A type `dataTypeOut` does not derive is an error (`EphysDataset:toMat:Types`). Ignored without `SeparateFiles` |
| `SignalOptions` | `struct()`: `deriveSignals` options (omitted `labelField`, `lineNames` and `invertedLines`: `TrialConfig`) |
| `MatVersion` | `"-v7.3"` (or `"-v7"`) |
| `Overwrite` | `false`: error `EphysDataset:toMat:Exists` if any output file exists |
| `ProgressFcn` | none: `ProgressFcn(nDone, nTotal, message)`, with the save counted as one extra step |

`out` fields: `file`, `types` (the signal type(s) in each file) and `bytes` (one per file written), `seconds`, `matVersion`, `recordingFormat`,
`origFs`, `signals` (name, nSamples, nChannels, class, Fs), `events` (name,
count), `badChannels` (the columns interpolated; `info.badChannels` says how),
`reference` (`info.reference`), `artifacts` (`info.artifacts`: the periods
erased and the samples replaced).

**`EphysDataset.saveAtomically(file, S, matVersion)`** (static) is the writer
behind `toMat`, `spikesToMat`, `behaviorToMat` and
`stitchEpsychSessions`: the struct's fields are saved to `~<name>.partial.mat`, and the file is renamed to the target only
after `save()` finishes **without any warning** and every variable is confirmed
present with `whos -file`. Otherwise the partial file is deleted and an error is
raised (`EphysDataset:saveAtomically:SaveWarning` / `SaveIncomplete`, and
`MkdirFailed` / `MoveFailed` when the folder cannot be made or the file not
renamed), so a failed or canceled run leaves no complete-looking file.

### Spikes file

**`out = spikesToMat(Name=Value)`** writes `<outputFolder>/<Name>_spikes.mat`
with threshold detections over the whole recording, one entry per channel
([schema](file-formats.md#spikes-mat-ephysdatasetspikestomat-the-spikes-step)).
Sorted units are not copied into it; read them from the sorting folder with
`readSortedUnits`.

| Option | Default | Meaning |
| --- | --- | --- |
| `DetectOptions` | `struct()` | `detectSpikes` options (`Filter`, `Band`, `ThresholdMethod`, `Threshold`, `Waveforms`, `WindowMs`, `MaxChunkSamples`, `UseParallel`, `MaxWorkers`, `Coincidence`, ...); not `SitePositions`, which come from `ProbeFile` |
| `Channels` | `[]` (all) | 1-based recording channels to detect on, in order |
| `ProbeFile` | `""` (`ProbeFile` property) | the probe the sites `Coincidence` compares come from (`channelLayout`); the pipeline passes `EphysPipeline.probeFor`. With no readable probe every copy is kept, with the warning `EphysDataset:spikesToMat:NoProbe` and a note in `detected.detection.coincidence` |
| `ArtifactMode` | `"erase"` | what detection does with the artifact periods (`ArtifactIntervals`, else `artifactIntervals()`): `"erase"` erases the periods before detection (`detectSpikes`' `ArtifactIntervals`), so detection runs on the cleaned recording: the erased samples stay out of the thresholds, the band-pass runs a line across them, and no event lies inside a period or comes from an artifact ringing into its neighbors (the band-pass of an unerased artifact crosses threshold for milliseconds on either side of it); `"reject"` detects on the recording as read and drops the events inside a period (`detectSpikes`' `RejectIntervals`, before the coincident copies are found); `"none"` ignores them |
| `ArtifactIntervals` | computed | `[k x 2]` seconds |
| `File`, `MatVersion`, `Overwrite`, `ProgressFcn` | as `toMat` | |

To keep the file small, `wf` is saved as `single` and `info.index` as `int32`
(`double` past 2^31 − 1 samples); `ts` and `info.amplitude` stay `double`.
Everything in the repository that reads the file casts with `double()` or
takes either type, so no old file needs converting.

Variables: `detected` (`ts`, `wf`, `info` — with `info.chunkThreshold`, each
chunk's threshold, noise and rate over time —, `channels`, `channelNames`,
`reference`, the common reference detection ran on (`referenceInfo()`),
`detection` with the options, `artifactMode`, the intervals applied,
`nRejectedArtifact` per channel and `coincidence` (`requested`, `probeFile`,
`note`: why it did not run, `""` when it did); after an erase, `info.artifacts` holds the
periods and the number of samples erased; `info.coincidence` what ran and
found), `conversion`. The file is rewritten
as a whole. `out`: `file`, `bytes`, `seconds`, `nChannels`, `nDetected`,
`nRejectedArtifact`, `coincidence` (the mode that ran), `nCoincident` (copies
per channel), `coincidenceNote`, `matVersion`. Copies are found before the
events in artifact periods are rejected; with `"tag"`, `info.eventId`,
`info.primary` and `info.coincidence.nCopies` describe the events left.

### Exports

The one exporter, [`exportNWB`](#neurodata-without-borders-nwb), writes the dataset as
an NWB 2 file. The inputs of the analysis toolboxes (Chronux, FieldTrip,
kCSD-python, ...) and the data organized by event are made in the
[EphysDatasetBrowser](EphysDatasetBrowser.md#the-post-processing-script), not here.

#### Neurodata Without Borders (NWB)

**`out = exportNWB(Name=Value)`** writes `<outputFolder>/<Name>.nwb`, an
[NWB 2](https://www.nwb.org) file, through Python. MATLAB stages the data
in a folder next to the file: `stage.json` holds the structure and every
text, `stage.npz` every number as held (`writeNPZ`), and each signal gets its
own `.npy`. Then [`nwb_export.py`](python-drivers.md#nwb_exportpy) builds the
file with [pynwb](https://pynwb.readthedocs.io) and checks it with
[nwbinspector](https://nwbinspector.readthedocs.io), which runs pynwb's
schema validation and the NWB best practices. The file is written as
`~<name>.partial.nwb` and renamed when complete. The finished file is then
**reopened with pynwb and its units compared with the staged arrays**: the
number of units, the number of spike times and a SHA-256 of the spike times
(the bytes MATLAB staged against the bytes in the file), and with a CSD its
data (shape and a SHA-256 of the float32 samples), rate, unit, conversion and
point table. `out.verified` is
`"verified"` (`out.verifiedMessage` says what matched), or `"unchecked"` with
the warning `EphysDataset:exportNWB:Unchecked` when the file could not be read
back here (an installation without pynwb's reader; the export itself is not
undone). A difference is the error `EphysDataset:exportNWB:Mismatch`; the file
is left in place for a look and is not to be used. The staging folder, which
needs as much disk as the signals, is deleted afterwards. It needs a Python
with pynwb and nwbinspector ([INSTALL.md](../pipeline/INSTALL.md)); no
MATLAB toolbox.

The file holds:

| Where | What |
| --- | --- |
| `electrodes` | one row per amplifier channel the signals or units use, in recording order: the electrode group of its shank (`shank<k>`; `unmapped` off the probe; `electrodes` without a probe), `rel_x` / `rel_y` (µm on the probe, with a probe), `channel_name`, `recording_channel` (1-based), `interpolated` (a bad channel the Signals step replaced in a signal exported); `location` from `Metadata.Location`, else `"unknown"` |
| `processing/ecephys` | `LFP` (an `LFP` container), `MUA` and `SPIKE` (each a `FilteredEphys`): `ElectricalSeries` of the extract's float32 µV as they are, `conversion` 1e-6 (volts), the signal's `rate`, `starting_time` 0; `filtering` lists the `importOptions` that made it, exactly |
| `acquisition/AUX` | the accelerometer inputs, volts |
| `processing/ecephys/CSD` | the current source density, when the extract holds one (`Y.CSD`; an older extract without it exports as before). It is no voltage at an electrode, so no `ElectricalSeries` and no 1e-6: a `TimeSeries` of the extract's float32 samples as they are, one column per point, in µA/mm³ (positive = source), with `unit` `A/m^3` and `conversion` 1e3 (1 µA/mm³ = 1e3 A/m³), the CSD's `rate` and `starting_time` 0. Its `description` says how it was made (the method, layout and grid, with the step each column used, the potentials' rate, filter and reference, and which points were estimated without a bad channel's potentials: model estimates, not measurements) and its `comments` hold the same as JSON, with the CSD options, the columns (each with its `bad` channels) and kCSD's R and lambda |
| `processing/ecephys/CSD_points` | the CSD's points, a table with a row per column of `CSD`: `label`, `column` (1-based index of the CSD column), `shank`, `x_um`, `y_um` (the electrodes' `rel_x` / `rel_y` frame), `depth_mm` (below the top site of the point's column) and `electrode` (the 0-based row of the electrodes table at the point; -1 between electrodes, as for every point of the step grid). On the sites grid the channels under the points are in `electrodes` too |
| `units` | spike times (s), `id` = the cluster id, `electrodes` = the peak channel, `class`, `sort_label` (the phy / Kilosort label), `label`, `channel_name`, `peak_channel`, `shank`, `x_um` / `y_um`, `amplitude`, `contam_pct` and, with `UnitQuality`, the quality metrics under SpikeInterface's names (`firing_rate`, `isi_violations_ratio`, ...); `resolution` 1/Fs |
| `trials` | the paired Epsych2 trials of the behavior file: `start_time` / `stop_time` from `TrialOnset` / `TrialOffset`, plus every column with one number, logical or text per trial; trials without a paired interval are left out (`out.nTrialsLeftOut`), columns of other shapes are listed in `out.trialColumnsLeftOut`. `out.pairingStatus` and `out.countMismatch` say whether the pairing was approved and its counts agree |
| `intervals/<line>` | each digital line's pulses (`TimeIntervals`) |
| `invalid_times` | the artifact periods the Signals step erased |
| `general` | `session_description`, `session_start_time` (the recording's start in `Metadata.TimeZone`), `session_id` = `Name`, the subject, experimenter, lab and institution from `Metadata`, `notes` = the provenance as JSON, `source_script` = the code version |

NWB holds one clock. The digital inputs count rows (`t = row/Fs`), while
signals and spikes put row `r` at `(r − 1)/Fs`. So every trial and pulse
time is moved to the continuous clock, `(round(t·Fs) − 1)/Fs`, the time of
the recording sample that produced it (as `epochTable`'s `t0Continuous`).
Threshold-detected spikes are not exported: NWB has no table for them.
Nothing is made up for metadata that is not given. nwbinspector reports a
subject without species, sex or age as critical or as a best-practice
violation, so give them in `Metadata`.

| Option | Default | |
| --- | --- | --- |
| `File` | `<outputFolder>/<Name>.nwb` | |
| `Extract` | `""` | `<outputFolder>/<Name>_extract.mat`, else the `<Name>_extract_<TYPE>.mat` files present; other extract file(s) (several are merged; with `Signals`, the per-type files of other signals are not read), or a `toMat`-shaped struct (`Y`, `events`, `info`). See [Extract files of different runs](#extract-files-of-different-runs) |
| `Signals` | all present | subset of `["LFP" "MUA" "SPIKE" "AUX" "CSD"]`. `"CSD"` named with other signals, for an extract that holds none, is left out with the warning `EphysDataset:exportNWB:NoCSD`; named alone, it is an error |
| `Units` | the associated sorted units | a units struct, or `false` |
| `Groups` | `["good" "mua"]` | phy labels kept when reading units |
| `UnitQuality` | `true` | the units carry their [quality metrics](#unit-quality-metrics); a failure warns (`EphysDataset:exportNWB:NoUnitQuality`) and the units are written without them |
| `Sources` | `struct()` | provenance to record for inputs passed as structs (`extractFile`, `sortingDir`); what is read from files replaces it |
| `Events` | `true` | include the digital lines, with the behavior file's derived events |
| `Trials`, `Behavior` | `true`, `""` | the paired trials of `<outputFolder>/<Name>_behavior.mat` when it exists, of another behavior file, or of a `behaviorStruct`. The dataset's own file counts only while it was made from the session the dataset names now: after you clear or replace `BehaviorFile`, its trials and derived events are left out with the warning `EphysDataset:exportNWB:OtherSession`, until the behavior step (`behaviorToMat`) writes the file again. The same file name in another folder is taken as the same session, unless the start times differ |
| `ProbeFile` | `""` = the dataset's | the probe that places the electrodes (the pipeline passes `probeFor(d)`) |
| `Metadata` | `struct()` | the pipeline config's `Export.NWB` fields: `SessionDescription`, `ExperimentDescription`, `Experimenter`, `Lab`, `Institution`, `Keywords`, `Location`, `SubjectId` (`""` = the name pattern's SubjectID, else the behavior's), `Species`, `Sex`, `Age` (ISO 8601, `P90D`), `SubjectDescription`, `Strain`, `Genotype`, `TimeZone` (IANA; `""` = this computer's), `SessionStartTime` (`"yyyy-MM-dd HH:mm:ss"`; `""` = `AcqDate`, else the name pattern's) |
| `PythonExe`, `CondaEnv` | `""` = the dataset's | a Python with pynwb and nwbinspector |
| `Inspect` | `true` | run nwbinspector |
| `KeepStaging`, `StageOnly` | `false` | keep the staging folder; write it and stop (no Python; `out.stage`) |
| `Overwrite` | `false` | an error when `File` exists |
| `Provenance` | made here | `ephysProvenance()` of the run writing it |

`out` has `file`, `bytes`, `seconds`, `signals`, `nElectrodes`, `nUnits`,
`nTrials`, `nTrialsLeftOut`, `trialColumnsLeftOut`, `pairingStatus`,
`countMismatch`, `notes` (what to check before you use the file, a row of
texts: a pairing not approved, trials left out, a behavior file of another
session, extract files of different runs), `nEventLines`,
`sessionStartTime`, `inspector` (a table of nwbinspector's findings:
`importance`, `check`, `message`, `objectType`, `objectName`, `location`),
`inspectorFile` (`<name>_nwbinspector.json`, every finding), `versions`
(Python's packages), `sources` and `command`. Findings of importance
`ERROR`, `PYNWB_VALIDATION` or `CRITICAL` warn
(`EphysDataset:exportNWB:Inspector`). Errors: `EphysDataset:exportNWB:Exists`,
`:NoPython`, `:ScriptMissing`, `:NoStartTime`, `:BadTimeZone`,
`:NoBehavior`, `:BadCSD` (the extract's CSD has no table of its points: run the Signals step again), `:Python` (the driver's message).

```matlab
out = ds.exportNWB(PythonExe="C:\miniconda3\envs\nwb\python.exe", Metadata=struct( ...
    'Species', "Mus musculus", 'Sex', "F", 'Age', "P90D", 'Location', "AC", 'TimeZone', "America/New_York"));
lfp = h5read(out.file, '/processing/ecephys/LFP/LFP/data').';   % [samples x channels], uV x 1e-6 = V
```

##### Extract files of different runs

With one file per signal type, a run can write some files and keep others that
an earlier run made with other settings. Each signal's channels, labels and
filtering come from its own file, so its columns are linked to the right
electrodes whichever channels each run kept. Two tables hold one value for all
the signals. When the files disagree, they hold all of it, and `exportNWB`
warns:

- `interpolated` marks a channel that was replaced in any of the signals, and
  each signal's `description` lists its own
  (`EphysDataset:exportNWB:MixedBadChannels`);
- `invalid_times` holds the artifact periods of all the files, merged
  (`EphysDataset:exportNWB:MixedArtifacts`).

Run the Signals step again with Overwrite on to get one consistent set.

Why pynwb and not MatNWB: pynwb is NWB's reference implementation, and
nwbinspector, the format's validator, runs only in Python. The repository
already drives Python through `system()` for Kilosort4, so a Python
environment is part of the setup. MatNWB would add a MATLAB dependency
(installed, with its classes generated by `generateCore`) and still leave
validation to Python.

### Behavior (Epsych2)

- `BehaviorFile` is the associated session `.mat` (set by the GUI, by
  `EphysPipeline.checkBehavior`, by a scan, or by hand); it is recorded in the
  manifest (`behavior`: `file`, `exists`, `subject`, `start_time`, `n_trials`)
  and restored on the next scan as recorded, even while the file is not there
  (the behavior step then reports `behavior file missing`, and pairs and writes
  nothing).
- `tf = associateFolderBehavior()` sets `BehaviorFile` when none is associated
  (a recorded one is kept even while its file is not there) and the recording
  folder holds exactly one Epsych2
  session file at its top level (`findEpsychSessions(Folder, Recursive=false)`).
  That is where the app's Copy tab puts a session's ePsych file, or its
  stitched file. With none or several it changes nothing; several warn
  (`EphysDataset:associateFolderBehavior:SeveralBehaviorFiles`), naming them,
  since a session folder is meant to hold one. `EphysProject.refresh`
  calls it after `applyManifest`, so a scan associates copied sessions without
  any `Behavior.SearchDirs`. The behavior, signals, spikes and export outputs
  do not hold `Data` and `Info`, so they are never taken for a session.
  `refresh` does not call it for a folder without the recording
  (`hasRecording()` false).
- `[trials, info, meta] = readBehavior()` is
  [`readEpsychSession(BehaviorFile)`](EphysPipeline.md#epsych2-sessions), or,
  without a session, a TDT block's epoc trials when `TrialConfig.TrialLine` is
  one of its epoc stores (see below).
- `[src, store] = behaviorSource()` says where the trials come from:
  `"epsych2"` (a session is associated, also while its file is not there; it
  always wins), `"epocs"` (a TDT block whose trial line, by its final name, is
  the epoc store `store`) or `""`.
- `behaviorStruct()` returns `struct(trials, info, meta, file, subject,
  startTime, nTrials)` or `[]`.
- `out = behaviorToMat(File=, MatVersion=, Overwrite=)` saves that struct once,
  as the `behavior` variable of `<outputFolder>/<Name>_behavior.mat` (plus
  `conversion`, and `pairing`, a small copy of `behavior.pairing` that
  `setTrialPairing` reads to see what a file carries without loading the
  trials). It is the only output that carries behavior data: the extract
  and spikes files do not. It is written as `-v7` by default (loads in
  milliseconds even with struct-array columns such as `TrialEvents`; as
  `-v7.3` the same file took 1.79 s against 0.04 s at 2000 trials x 8
  lines) and as `-v7.3` only when a variable would exceed 2 GB, the limit of
  `-v7`; `MatVersion="-v7.3"` forces it. Errors
  `EphysDataset:behaviorToMat:NoFile` without an associated session and
  `:Exists` when the file exists and `Overwrite` is off. `out`: `file`,
  `bytes`, `seconds`, `behaviorFile`, `nTrials`, `paired`, `derivedEvents`,
  `derivedFailed`, `extractFiles`. With `Pairing=P`
  the trials table carries the pairing columns and `behavior.pairing` the summary,
  and the derived events of `TrialConfig.DerivedEvents` are made
  ([Derived events](EphysPipeline.md#derived-events)): `behavior.derivedEvents`,
  each line in every trial's `TrialEvents`, a logical trials column for each
  one marked `InDataset`; a definition the session cannot meet is left out
  with a warning (`EphysDataset:behaviorStruct:DerivedEvent`) and listed in
  `behavior.derivedEventsFailed`. With `UpdateExtract=true` (the default, for
  the default file) an existing extract's events follow (`writeExtractEvents`).
- `D = readDerivedEvents(File=)` returns `behavior.derivedEvents` of the
  behavior file (empty without one). The extract (`toMat`), every export
  (their events) and the analysis (`loadAnalysisSource`) take the derived
  events from there. The dataset's own file counts only while it is of the
  session the dataset names now (`BehaviorFile`); otherwise its derived events
  are left out with the warning
  `EphysDataset:readDerivedEvents:OtherSession`.
- `files = writeExtractEvents(D)` puts the derived events marked `InDataset`
  into the `events` of the dataset's existing extract files (the default
  combined and per-signal-type files, and those the Signals step last wrote
  with another suffix or folder, `Processing.signals.files`), takes out those it held before that are no longer marked, lists
  them in `info.derivedEvents`, and rewrites only `events` and `info`
  (`save -append`) of a file that changes, so the signals are not derived
  again. Without `D`, the behavior file's.
- `E = digitalEvents(LabelField=, LineNames=, Relabel=true, Cache=true, Refresh=false, ProgressFcn=)`
  returns the dig-in `events` (high runs), `Fs`, `nSamples`, `digInNames`
  (the final line names), `digInNativeNames` and `digInDefaultNames` (the
  names without `LineNames`) through `EphysReader.readDigitalEvents` (the
  built-in readers decode only the digital inputs, with bounded memory). The
  reader's native-keyed result is cached as `<outputFolder>/<Name>_events.mat`
  (keyed by the reader, the files with their times, the sample count, and the
  reader's `eventFingerprint`: the event-decoding version, so a later fix of
  the convention reads the events again, plus the Open Ephys options that
  choose the events and, for a split Intan recording, the names, sizes and
  times of `digitalin.dat` / the `board-*.dat` files) and the lines are
  named after loading, so renaming a line never re-reads the recording.
  `Relabel=false` returns the native-keyed events.
- `P = pairTrials(Cuts="recorded"|"none"|struct('trials', [s e], 'intervals', [s e], 'drop', k), Events=, Warn=, ProgressFcn=)`
  pairs the session's trials, in order, with `TrialConfig.TrialLine`
  ([`pairEpsychTrials`](EphysPipeline.md#pairing-trials-with-the-trial-line)).
  It reuses the cuts and drops of `TrialPairing` while the fingerprint still
  matches. The fingerprint names the session file, its trial count, start
  time and first `computerTimestamp`, and the trial line's intervals, so a
  different session with the same name and trial count does not inherit an
  approval. `Cuts.drop` (optional) lists single trial-line intervals to
  leave out of the pairing, numbered as in `P.intervals`: the way to remove a
  glitch pulse from the middle of the list (the Trials tab's spinners cut
  from the start or the end only, and keep the recorded drops when you change
  them; use `Cuts.drop=[]` to clear them). A glitch pulse followed by a missing last pulse
  leaves the counts equal and pairs every later trial with the wrong
  interval: `P.timingMismatch` names the first trial whose end disagrees
  with the Epsych2 timestamps, for example
  `P = ds.pairTrials(Cuts=struct('trials', [0 1], 'intervals', [0 0], 'drop', 41))`
  drops interval 41 and the trial that lost its pulse, and
  `ds.setTrialPairing(P, "approved")` records it.
  It adds `status`, `autoApproved`, `recorded`, `stale`, `fingerprint` and
  `source` (`behaviorSource`) to the result. Epoc trials pair one to one with
  their own line; a new such result is `approved` (`autoApproved`).
- `[file, saved] = setTrialPairing(P, "unreviewed"|"approved", Auto=false)` records
  the cuts and drops in the manifest (`Auto=true` marks an approval as automatic);
  `setTrialPairing([])` clears it. The manifest holds this call's record even
  when another session saved a different pairing since this object last read
  or wrote it (that session's other edits stay). An existing
  `<outputFolder>/<Name>_behavior.mat` that does not already carry this
  record (status, cuts, drops, fingerprint; read from the file's small
  `pairing` variable, not the trials) is rewritten with `P` (`behaviorToMat`),
  so the status read from that file by the analysis and the epochs follows
  every approval, automatic ones included. No behavior file is created.
  `file` is the file rewritten (`""` when none was); a failed rewrite warns
  (`EphysDataset:setTrialPairing:BehaviorFile`). `saved` says whether the
  manifest was written (`writeManifest`, which warns why when it is not).
- `[P, tf] = autoApproveTrialPairing(P)` approves and records `P` (marked
  automatic) when it is not approved yet, cuts and drops nothing, the session
  has as many trials as the trial line has intervals, the Epsych2 timestamps
  agree with the line's trial ends (`P.timingMismatch` is 0) and no trial is
  paired with an interval cut off by the recording start or end; anything
  else is left for review. `tf` says whether it did. The behavior step and the app call it
  when `Behavior.AutoApprove` is on.

### Tags

`ds.Tags` holds free-form labels the user puts on the dataset (`draft`,
`pilot`, `2-shank`) to sort datasets into groups, filter the pipeline app's
datasets table on them and read them in the NWB file. They are metadata only:
no step, export or figure reads them to decide anything, so every output is
the same with or without tags apart from the `tags` field written beside the
other per-dataset metadata.

Every rule lives in [`TagSet`](../pipeline/TagSet.m), a class of static methods
(`canon`, `parse`, `require`, `add`, `remove`, `matches`, `search`, `toText`,
`fromText`, ...) that works on cellstr rows and knows nothing of datasets, so
a later store for units or signals can use it unchanged. A tag is 1 to 50
characters of lowercase letters, digits, `-`, `_` and `.` (what is assigned is
trimmed and lowercased first), and a set holds at most `TagSet.MaxTags` = 12.

```matlab
ds.Tags = {'Pilot', 'draft'};          % stored as {'draft', 'pilot'}
ds.Tags = TagSet.add(ds.Tags, 'shared');
ds.Tags = TagSet.remove(ds.Tags, 'draft');
ds.Tags = {};                          % none
```

The `Tags` set method runs every assignment through `TagSet.require`, so the
property always equals what `TagSet.require` returns for it, `{}` (0x0, never
a 1x0 cell) included; the property is declared without a size for that
reason. An invalid tag errors with `TagSet:Invalid` (naming every bad entry)
and a set over the limit with `TagSet:TooMany`; the tags stay as they were.

The tags are saved in the manifest's `tags` array ([schema](file-formats.md#dataset-manifest))
by `manifestStruct` and restored by `applyManifest`, so they survive a Scan
and travel with an output transfer or an analysis copy. A manifest written
before tags existed has no `tags` key and leaves `{}`. `applyManifest`
lowercases and de-duplicates silently, drops an entry that is not a valid tag
(and any past the twelfth, as sorted) and warns with
`EphysDataset:applyManifest:Tags`; `EphysProject.refresh` puts that warning's
text in the row's `Message`, which the app's Scan alert lists, and the row's
`Manifest` flag stays true. The dropped entries are gone from the file at the
next write (a Scan rewrites the manifest of every dataset that has its
recording). Other places the tags appear:
[`EphysProject.gatherMetadata`](EphysProject.md) (a `Tags` column, `;`-joined),
the manifest viewer's Summary (a `Tags` row), the pipeline run record's
`datasets`, and the `.mat` and NWB outputs
([file-formats.md](file-formats.md#dataset-manifest) lists each field).

### Variables

`ds.Variables` holds values the user records on the dataset: the probe's
depth, a dose, a cohort number. Each has a **name** the data structures use
(`probeDepth`, a valid MATLAB name), a **label** people read
(`"Probe Depth"`), a **value** (one finite number or text), optional
**units** and **description**, and when it was created and last updated.
Like tags they are metadata only: no step reads them; they are written
beside the other per-dataset metadata in the outputs (`variables`, a struct
of the values, and `variableInfo`, a table of the definitions; a
`var_<name>` column in tables, [file-formats.md](file-formats.md)).

Every rule lives in [`DatasetVariables`](../pipeline/DatasetVariables.m), a
class of static methods (`suggestName`, `parseValue`, `entry`, `update`,
`values`, `info`, `columns`, `vocabulary`, ...). Change the set with
`setVariables`, which logs each change:

```matlab
s = ds.Variables;
s.probeDepth = DatasetVariables.entry("Probe Depth", 1200, Units="µm");
ds.setVariables(s);                  % created; ds.writeManifest() saves it
s.probeDepth.value = 1250;
ds.setVariables(s);                  % updated
ds.setVariables(struct('depth', s.probeDepth), Renamed=["probeDepth" "depth"]);
```

or, to change one variable and write the manifest in one call (an
`EphysDataset`, its folder or its manifest file):

```matlab
writeManifestVariables(ds, Name="probeDepth", Value=1200, Label="Probe Depth", Units="µm");
writeManifestVariables("S:\outputs\subjA_260101_120000", Name="probeDepth", Value=1250);
writeManifestVariables(ds, Remove="probeDepth");
```

Record a variable in the same units on every dataset. Values are never
converted: `DatasetVariables.columns` puts 1200 µm and 1.2 mm in one
`var_probeDepth` column, warns (`DatasetVariables:MixedUnits`) and lists the
units in `VariableUnits` (`"µm, mm"`).

Only the latest value is kept. The manifest's `variable_history` notes when
each variable was created, updated (and which part changed), renamed or
removed, and by whom, never what it held; the manifest viewer's
**Variables** tab shows it. `writeManifest` merges another writer's changes
variable by variable (a session that changed one variable keeps another
session's change to another), and the history keeps the rows of both. The
apps edit variables in [`VariableDialog`](../pipeline/VariableDialog.m), a
grid with a row per dataset and a column per variable: the pipeline app's
**Variables...**, the analysis app's Data tab and the dataset browser.

### Processed files (`DatasetOutputs`)

`out = ds.outputs(Name=Value)` returns a [`DatasetOutputs`](DatasetOutputs.md)
that finds this dataset's extract, spikes, behavior and NWB files, sorted
units and manifest, and loads each one when its property is read
(`S = out.Extract`).

### Dataset manifest

The manifest is a JSON state file at `<Folder>/<Name>_manifest.json`, i.e. in the
**recording folder**, not `OutputDir`. Its schema (`intan-dataset-manifest/2`)
is in [file-formats.md](file-formats.md#dataset-manifest).

- `manifestFile()` returns the path.
- `manifestStruct()` builds the snapshot: metadata (rate, channels, their
  hardware numbers `channel_numbers` from `ChannelNumbers`, duration,
  `files`, a `per_file` list of `name`, `samples`, `num_gaps` and `gap_before`
  from `PerFile` where the reader gives them, `gaps`, the jumps of the
  acquisition clock in `Gaps`, and `dropped_channels`, the channels left
  out in `DroppedChannels`), `stitch`, the recordings a stitched dataset
  was made from (from `Stitch`; only for such a dataset), reader, probe, exclusions,
  tags, manual artifact periods, `.bin` state, the Kilosort4 run in `kilosortDir()`
  (`DatasetTracker.kilosortRunAt`), the sorted-output association
  (`sortingStruct()`), how each output was made (`processingManifest()`,
  from `Processing`), the behavior association (`behaviorManifest()`). The
  associations (probe, sorting, behavior) are written as recorded, with
  `exists` saying whether their file or folder is there now.
- Every detail of how each output was made is recorded by its writer as it
  writes it, in `Processing` ([schema](file-formats.md#dataset-manifest)):
  `artifactIntervals` when it detects (`artifacts`, through
  **`recordDetection(settings, auto, ref)`**), `toBin` writing `BinFile`
  (`bin`), `runKilosort` / `runSpikeInterface` in the dataset's own run
  folder, not in a dry run (`sorting`: settings.json, the probe given, the
  `.bin`'s reference and whether the sorter adds its own), `toMat`
  (`signals`), `spikesToMat` (`spikes`), `behaviorToMat` (`behavior`) and
  `exportNWB` (`nwb`). Each record
  is built by **`r = EphysDataset.processingRecord(fileKey, file, prov,
  options)`** (static): the file, `created`, `run_id`, `options`, every
  option as run, and `options_hash`, a hash of them
  (**`EphysDataset.optionsHash(o)`**, two FNV-1a hashes of the JSON text,
  16 hexadecimal digits) or `prov.optionsHash` when the caller gives one: a
  pipeline run gives the hash of the config options the step ran with
  (`EphysPipeline.stepHash`, `"cfg-"` first), which `plan()` compares with the
  config as it stands. `optionsRecord(o)` leaves
  out `ProgressFcn` and `Provenance`, notes a value of over 64 kB (data, not
  a setting) by its class and size, and writes non-finite numbers as
  strings. The writer adds what it worked out: the reference
  (**`EphysDataset.referenceRecord(ref)`**, a compact form of
  `referenceInfo()` or `deriveSignals`' `info.reference`), the artifact
  periods erased, the inputs read. **`EphysDataset.detectionSettings(acfg)`**
  gives the fields of an `ArtifactConfig` that decide a detection. The
  records reach the file at the next `writeManifest`, which the pipeline
  calls after each detection and each output.
- `tf = writeManifest()` writes it atomically (`writeJsonFile`); `tf` is true
  when it did. A manifest file it cannot read (not JSON, or an unknown schema
  such as a newer version's) is never replaced: it warns
  (`EphysDataset:writeManifest:Kept`) and leaves the file for you to fix or
  delete. Other failures only warn (`EphysDataset:writeManifest:Failed`).
  The file is rewritten from the dataset, so a long run does not revert what
  another session saved meanwhile: the dataset notes the file's `updated`
  value and size, and the state it restored or wrote, whenever it reads
  (`applyManifest`) or writes the manifest. If at the next `writeManifest` the
  file's stamp is another, the file is read back first and every editable
  property this object did not change since - tags, manual periods, probe,
  exclusions, pairing, sorting folder, `Custom`, each record of `Processing` -
  takes the file's value; what it did change stays and is written. A probe,
  sorting folder or behavior file the other session cleared is cleared here
  too. A dataset
  that has never read or written the file overwrites it, but for the `custom`
  block. It also takes the record of a finished sort into `Processing.sorting`
  (see `launchSorting`).
- **`c = addToManifest(target, Name=Value, ...)`** adds your own fields to the
  manifest's `custom` block; `target` is a dataset, a folder holding one
  dataset manifest, or the file. `addToManifest(target, S)` takes them from a
  struct, and `addToManifest(target, S, Name=Value, ...)` adds the pairs to
  them; a pair wins over a field of `S` with its name. An array of datasets
  adds to each and returns a cell array of blocks; if one manifest cannot be
  read, none is changed. A name already there gets the new value, and a nested
  struct replaces the old one whole. Nothing else in the file changes but
  `updated`: the block is spliced into the file's text, so the rest of it is
  never decoded and encoded again (a `null` stays `null`, a list of one stays
  a list), and a dataset with no manifest yet gets one first.
  Every later `writeManifest` (a Scan, a pipeline step, the app) keeps the
  block, even from a dataset object made before the fields were added: the
  dataset holds it as `Custom`, `applyManifest` reads it, `writeManifest`
  writes it and reads back a block added since it last read the file. No
  step uses it. Read it with
  `m = EphysDataset.readManifest(file); m.custom`. The viewer lists it under
  Other. Adding to the manifest changes `outputsStamp`, so a `DatasetRuns`
  folder computes that dataset's results again, as after a tag edit. It errors
  and writes nothing on a bad name or value, a folder with no manifest or
  several (`addToManifest:NoManifest`, `:Ambiguous`) and a manifest it cannot
  read (`addToManifest:Unreadable`).

  ```matlab
  info.surgeon = "DS";
  info.depth_um = 1200;
  addToManifest("D:\EPHYS\subjA\subjA_260101_120000", info);
  addToManifest(P.Datasets, info, batch="pilot");
  ```

- **`t = writeManifestTags(target, tags)`** makes `tags` the dataset's tag set
  in its manifest, without the dataset: `target` is the manifest file or a
  folder holding one (the top-level `tags` array and `updated` are spliced
  into the file's text, as `addToManifest` splices its block, so nothing else
  changes and no recording is needed), or a dataset (its `Tags` set and its
  manifest written). `tags` is anything `TagSet.require` takes; the set
  written comes back trimmed, lowercase and sorted. A dataset object open on
  the same folder reads the new tags back at its next `writeManifest` (unless
  it changed its own tags since). The dataset browser edits tags this way
  ([Editing tags](EphysDatasetBrowser.md#editing-tags)). It errors and writes
  nothing on a bad tag or too many (`TagSet:Invalid`, `TagSet:TooMany`), a
  folder with no manifest or several (`writeManifestTags:NoManifest`,
  `:Ambiguous`) and a manifest it cannot read (`writeManifestTags:Unreadable`).

  ```matlab
  writeManifestTags("S:\outputs\subjA_260101_120000", ["ofc" "cohort-3"]);
  ```

- `ManifestViewerApp(ds)` shows it in a window
  ([ManifestViewerApp](ManifestViewerApp.md)).
- `[tf, why] = applyManifest()` restores `ProbeFile`,
  `ExcludeChannels`, `Tags` (`tags`; invalid ones dropped with the warning
  `EphysDataset:applyManifest:Tags`, see [Tags](#tags)),
  `ReferenceExclude` with its `ReferenceExcludeSource`
  (`reference_exclude`), `LocalReferenceMap` with its `LocalReferenceProbe`
  (`local_reference`; a map that cannot be read is left unset, with the
  warning `EphysDataset:applyManifest:LocalReference`), `ManualArtifacts`, `ArtifactAdjustments`
  (`artifact_adjustments`), `ICARemove` with its `ICARemoveSource` and
  `ICAModelKey` (`ica`), a manual `SortingDir`,
  `BehaviorFile`, `TrialPairing`, `Processing` and `Custom`. The probe, sorting folder and behavior
  file are restored as recorded even while they are not there (an unplugged
  disk, a share that is down): the steps then report them missing rather than
  use something else, and the next `writeManifest` keeps them. `why` says why
  a manifest was ignored (`"not valid JSON"`, `"unknown schema ..."`; warnings
  `EphysDataset:applyManifest:Unreadable` / `:Schema`). Header
  metadata is always re-parsed. The manifest's `artifacts` block (the
  interval file `artifactsFile()`, the number of detected / manual / moved
  artifacts, and `ArtifactHandling`: how sorting, spikes and signals treat
  the periods) is written by `artifactsManifest()` and not read back.
  `ArtifactConfig` is not stored
  here; it belongs to the [pipeline config](EphysPipeline.md). The
  `processing` records say what was applied to each output, and are never
  applied back. Only schema `/2` is read: a manifest of another schema is
  left as it is (`EphysDataset:writeManifest:Kept`) for you to fix or delete.
- `[m, why] = EphysDataset.readManifest(file)` (static) decodes a manifest, or
  says why it cannot be used (`"missing"`, `"not valid JSON"`,
  `"unknown schema ..."`).

### Probe layout

```matlab
L = ds.channelLayout();
L = ds.channelLayout(ProbeFile=f);   % another probe: the one used when the dataset has none
```

Places the amplifier channels on the probe in `ProbeFile` (else
`DefaultProbeFile`), or in the file given with `ProbeFile=` when it is not
`""`: the probe a dataset is used with when it has none of its own (the
pipeline config's default, `EphysPipeline.probeFor`). A Kilosort4 probe
`.json` gives `chanMap`, `xc`, `yc` and `kcoords`, matched to the recording's
channels by `recordedProbe` (below). The result has one entry
per channel, in recording order (the columns `readWindowUV` and `readChunkUV`
return):

| Field | Meaning |
| --- | --- |
| `hasProbe` | `true` when `ProbeFile` can be read and places at least one channel |
| `shank` | `[1 x nChan]` the channel's `kcoords` (1 when the probe has none). `NaN` when the channel is not on the probe |
| `x`, `y` | `[1 x nChan]` the site's `xc` / `yc` in µm. `NaN` off the probe |
| `order` | `[1 x nChan]` the channels as they sit on the probe: by shank, then from the top of the shank down (`yc` descending, as the Probe tab draws it), then left to right. Channels not on the probe come last, in recording order |
| `shanks` | the shanks holding at least one channel, ascending |
| `connected` | `[1 x nChan]` `true` where the channel's site is on the probe and connected (the probe's `connected` field; every site when it has none), `false` off the probe |

`chanMap` values are `.bin` rows, 0-based: channel `c` (in recording order)
sits at the site whose `chanMap` value is `c − 1`, as Kilosort4 and
`readPhyUnits` read the probe. Without a usable probe, every
channel is off it and `order` is `1:nChan`. The file is read on every call. The app's Artifacts tab uses this
to draw its lanes in probe order (a dataset without a probe on the config's
default probe), and `deriveSignals` to place the bad channels it
interpolates.

```matlab
[C, why] = ds.csdColumns(ProbeFile=f, Channels=1:32, Options=struct('Columns', "auto"));
```

`csdColumns` is the probe's laminar columns for a set of the recording's channels
(`[]` = every channel), from the probe file alone: the columns a current source density of
the dataset would be estimated along (`laminarColumns`: each shank's sites from the top down,
a column needing 3 or more channels with positions; `Options.Layout` `"2d"` takes one
column per shank and `Options.Columns` `"auto"`, `"separate"` or `"merged"` sets what a
shank with several x positions makes). `C` is empty when the dataset can have no CSD, and
`why` says so in words: no probe file, a probe file that is not there, a probe that places
none of the channels, or no shank with a column of 3 or more (of the `Channels` given). `deriveSignals`
asks it before the read, with the channels it keeps, and the Signals step's plan, with the channels the run
keeps, for each dataset whose `_CSD` file is missing or there (`skip: no probe column for CSD`).

#### Channels disabled at acquisition

```matlab
[P, info] = ds.recordedProbe(probe);                     % probe: decoded .json or its file
[P, info] = EphysDataset.probeOnChannels(probe, hw);     % hw: 0-based hardware numbers, one per channel
```

A probe's `chanMap` values are the hardware channel numbers of a full
recording, which are then its rows too. A recording with channels switched
off in RHX holds fewer channels than the probe has sites, so its rows no
longer match. When every recorded channel's hardware number
(`ChannelNumbers`) is a `chanMap` value, and they are not just `0..n-1`,
`recordedProbe` matches each site to the row that recorded its hardware
number. The sites of the channels not recorded are left out, as excluded
channels are (every per-site field), and `n_chan` is the recording's channel
count.

A probe can have fewer sites than its headstage has channels (a 16-site
probe on a 32-channel headstage), so a recording with a channel disabled
holds hardware numbers the probe does not have. Its sites are matched the
same way when the probe's `n_chan` is larger than the recording's channel
count and every recorded number is a whole number from 0 to `n_chan − 1`,
each once: such a probe was written for the full recording. A full
recording, a probe without `n_chan` or with an `n_chan` equal to the
recording's channel count (a probe written in this recording's rows), or a
recorded number outside that range, gets the probe as it is.

`info.remapped` says whether the sites were matched, `info.missing` lists the
`chanMap` values left out, and `info.probeChannel` gives each recording
channel's `chanMap` value in the probe as given (its hardware number when
matched, else its row − 1).

`channelLayout`, the app's Local reference window and its **Save to ticked
datasets**, the probe assignment's channel-count check, and the sorters use
it. `runKilosort` and `runSpikeInterface` sort such a recording with a derived
`<probe>_recorded.json` in the run folder; the probe's own file is never
changed. The analysis app does the same from the manifest's
`metadata.channel_numbers` (`loadAnalysisSource`).

### Other helpers

| Method | Returns |
| --- | --- |
| `outputFolder()` | `OutputDir`, or `Folder` when `OutputDir` is `""` |
| `binFolder()` | `BinDir`, or `outputFolder()` when `BinDir` is `""`: the folder `BinFile` is in |
| `tracker()` | a [`DatasetTracker`](DatasetTracker.md) of `outputFolder()` (an empty tracker if the folder does not exist yet; a `.bin` in a `BinDir` is not in it) |
| `EphysDataset.detectFormat(folder, ReaderOptions=)` | layout string (static; asks the reader registry) |
| `EphysDataset.relabelEvents(E, labelField, lineNames)` | events named as [above](#digital-line-names) (static) |
| `EphysDataset.parseLineNames(list)` | `[natives, names]` of `"native=name"` entries (static) |
| `EphysDataset.resolveFilterOptions(cfg, opts)` | filter options merged over an `ArtifactConfig` (static) |
| `ds.noiseLevels()` | per-channel noise level of the whole recording, for the artifact fill |
| `EphysDataset.parseChannelList(s)` | sorted, unique, positive integer row vector from a numeric vector or text of numbers and ranges separated by commas, semicolons or spaces, optionally in brackets: `"1 2 5-8"`, `"[1:4 9]"`, `N-M` / `N:M`, `N:S:M` (step `S`). The text is parsed, never evaluated; anything not of that form gives `[]` |
| `EphysDataset.formatChannelList(ch)` | compact `"1,3,5-8"` string |
| `ds.isRecordingFile(files)` | whether any of the full paths is one of the recording's own files (see `BinFile`) |
| `ds.isOwnSource(folder)` | whether the source folder an output recorded (its provenance's `sourceFolder`, a sidecar's `source_folder`) is this recording's: `Folder`, or a path ending with `DatasetKey`, so outputs still count after the project moved; false for another recording with the same name |
| `ds.sortingMissing()` | true when a hand-picked `SortingDir` holds no `params.py` now |
| `EphysDataset.phyCurated(resultsDir)` | true when phy saved the unit labels there: `cluster_group.tsv` with the header `cluster_id<TAB>group` (static) |
| `EphysDataset.phyStatus(resultsDir)` | what phy did there (static). `state` is `"none"`, `"opened"` (`phy.log` or `.phy/` only) or `"saved"` (`cluster_info.tsv`, or `phyCurated`). `modified` is true when a cluster was labeled, merged or split. `saved` is the time of the last save. `labels` / `counts` are the labels set in phy, `created` the clusters made by merges / splits (ids in `cluster_info.tsv` beyond `templates.npy`'s rows), and `clusters` the clusters at the save. Reads only the `.tsv` files and the `.npy` header. The Sorting tab's phy lamp, the Project table and the Review tab's Datasets table show it |
| `EphysDataset.phyHistory(resultsDir)` | the last save phy noted there (static): `session_id` and `saved_at` of the last `curation_saved` line of `phy_curation_history.jsonl`, as written (`""` both when the file is absent, cannot be read, has no such line or that line lacks one of them), and `noted`, the file's modification time (`NaT` when absent). Only the end of the file is read. The lab database's record of a phy save is named with it |
| `EphysDataset.labelCounts(resultsDir)` | how many clusters carry each label (static): `total`, `good`, `mua`, `noise` (NaN when no label file is there) and `source` (`"phy"`, `"sorter"` or `"none"`), from the labels `readPhyUnits` gives the units (phy's `cluster_group.tsv`, else `cluster_KSLabel.tsv` or `cluster_SILabel.tsv`). Reads one small `.tsv`; the Review tab's Datasets table counts every dataset's units with it |
| `EphysDataset.pathKey(p)` | paths as comparable keys: `/` separators, no trailing separator, lower case on Windows (static) |
| `EphysDataset.mergeIntervals(iv)` | the sorted union of half-open `[k x 2]` second intervals, the rule of `artifactIntervals` (static) |
| `EphysDataset.artifactSamples(iv, Fs, nSamp)`, `intervalRows(iv, Fs, nRows)`, `overlapsIntervals(tStart, tStop, iv)` | the rows a period replaces at the recording rate, the rows it touches on a signal at any rate, and which windows touch one ([Manual periods](#manual-periods)) (static) |

---

## Main error identifiers

| Identifier | Raised when |
| --- | --- |
| `EphysDataset:NoFolder` | constructor folder missing |
| `IntanReader:refreshMetadata:RateMismatch` | the sample rate changes between files |
| `EphysDataset:toBin:ChannelMismatch`, `EphysDataset:noiseLevels:ChannelMismatch` | the amplifier channel count changes between chunks (not an Intan recording whose files differ: its reader returns the channels every file holds, warning `IntanReader:refreshMetadata:ChannelsDropped`) |
| `IntanReader:splitLayout:NoHeader` / `NoAmplifier` / `NoChannels` | split recording incomplete |
| `EphysDataset:readData:NoFiles`, `EphysDataset:toBin:NoFiles` | no recording files |
| `EphysDataset:LineNames`, `EphysDataset:relabelEvents:Duplicate` | a malformed `LineNames` entry, or two lines with the same final name |
| `OpenEphysReader:MultipleRecordings` | `"single"` mode and a session with several recordings |
| `OpenEphysReader:NoNode` / `NoStream` / `NoRecording` | the configured Record Node or stream (or a part folder's recording) is not in the session |
| `TDTReader:NoStream` / `NeedGain` / `BadGain` | the configured stream is not in the block (or the block has none); an integer stream without `Acquisition.TDT.GainToMicrovolts`; a gain that is not `NaN` or positive |
| `TDTReader:BadTsq` / `BadSev` / `SevGaps` / `Unsupported` / `ChunkSize` / `TevTruncated` | a TSQ without the block start mark; SEV files without a usable header, of mixed formats or rates, or missing for a channel / hour; an RS4 log reporting gaps; the rawpacked format; stream chunks of different sizes; a TEV file shorter than its chunk index |
| `IntanReader:readData:BadKeepChannels` (`BinaryReader:BadKeepChannels`, `OpenEphysReader:BadKeepChannels`, `TDTReader:BadKeepChannels`), `EphysDataset:toBin:BadChannelOrder`, `EphysDataset:noiseLevels:BadChannelOrder`, `EphysDataset:detectArtifacts:BadChannels` | channel index out of range |
| `EphysDataset:blankArtifacts:BadNoiseLevels`, `EphysDataset:toBin:BadNoiseLevels` | a noise level per channel that does not cover every channel, or `NoiseLevels` without `sigma`/`center` |
| `EphysDataset:blankArtifacts:NoFs` / `BadContext` | a noise fill without a sample rate, or a `Context` whose columns are not the channels |
| `EphysDataset:toBin:WouldOverwriteRecording`, `EphysDataset:matrixToBin:WouldOverwriteRecording` | the `.bin` or its sidecar is one of the recording's own files |
| `EphysDataset:toBin:ShortWrite`, `MATRIX2KILOSORT:ShortWrite` | the `.bin` could not be written whole (a full disk); no incomplete file is left |
| `EphysDataset:deriveSignals:ChannelRemap` | `channelRemap` lists a column past the kept channels (checked before the read) |
| `EphysDataset:toBin:BadNoiseBand` | `NoiseBandHz` is negative or not finite |
| `EphysDataset:noiseLevels:NoFiles` / `NoData` | nothing to measure the noise level on |
| `EphysDataset:filterContinuous:CutoffAboveNyquist` | cutoff ≥ Fs/2 |
| `EphysDataset:detectSpikes:BandAboveNyquist` | spike-detection band upper edge ≥ Fs/2 |
| `EphysDataset:detectSpikes:NoThreshold` / `BadThreshold` / `BadPercentile` | `Threshold` missing or out of range for the chosen `ThresholdMethod` |
| `EphysDataset:detectSpikes:RowVector` / `BadWindow` / `BadBand` | `X` passed as a row vector, or a reversed `WindowMs` / `Band` |
| `EphysDataset:detectSpikes:BadGroupChannels` | `GroupChannels` is not a positive whole number |
| `EphysDataset:detectSpikes:NoData` / `NoFiles` / `NoAmplifierData` | `detectSpikes()` with no data block on a dataset with no folder, no Intan files, or no amplifier data |
| `EphysDataset:detectSpikes:BlockOption` / `FsNotAllowed` | a whole-recording option passed with a data block, or `Fs` passed without one |
| `EphysDataset:detectSpikes:BadChannelOrder` / `ChannelMismatch` | `ChannelOrder` out of range, or the channel count changes between chunks |
| `EphysDataset:runKilosort:NoPython` / `NoProbe` / `ProbeMissing` / `BinMissing` | run prerequisites missing |
| `EphysDataset:runKilosort:BadProbe` / `AllExcluded` | a probe Kilosort4 could not read (`probeMapProblems`, the message lists why), or exclusions that leave no site |
| `EphysDataset:runKilosort:MostlySilenced` | the artifact intervals cover more than `MaxSilencedFraction` of the recording |
| `EphysDataset:launchSorting:DryRun` / `LaunchFailed` / `SetAsideFailed` | a dry run's result, a background launch that did not start, or an earlier sort's curation that could not be moved aside |
| `EphysDataset:BadArtifactIntervals` | an `ArtifactIntervals` option that is not `[k x 2]` |
| `EphysDataset:toMat:Exists` / `MkdirFailed` / `Types` | `toMat` output refused: a file exists and `Overwrite` is off, the output folder cannot be made, or `Types` names a signal `dataTypeOut` does not derive |
| `EphysDataset:saveAtomically:SaveWarning` / `SaveIncomplete` / `MkdirFailed` / `MoveFailed` | a `.mat` output discarded (`save()` warned, a variable is missing) or not put in place |
| `EphysDataset:spikesToMat:Exists`, `behaviorToMat:Exists`, `exportNWB:Exists` | target file exists and `Overwrite` is off |
| `EphysDataset:readPhyUnits:NoResultsDir` / `NoOutput` / `NoSampleRate` / `Mismatch` / `NoClusterLabels` / `NoGroupMatch` | sorted output missing or inconsistent |
| `EphysDataset:readPhyUnits:BadIdentity` | an `Identity` struct without `subject`, `recordingStart`, `labelSuffix` and `datasetKey` |
| `EphysDataset:readPhyWaveforms:NoResultsDir` / `NoParams` / `BadParams` / `NoDataFile` / `BadChannels` | no sort, no usable `params.py`, the sorted `.bin` not found, or a channel that was not sorted |
| `EphysDataset:unitIdentity:Pattern` / `NoMatch` / `Subject` / `DateTime` | the dataset name cannot label sorted units (see [Unit labels](#unit-labels)) |
| `EphysDataset:writeUnitNotes:Size` / `NoResultsDir` / `Write` | notes and ids do not pair up, or the notes file cannot be written |
| `TagSet:Invalid` / `TooMany` (on assigning `Tags`) | a tag that breaks the rules (the message names every one), or more than `TagSet.MaxTags` tags |

## Tests

[`test_EphysDataset.m`](../pipeline/test_EphysDataset.m) builds synthetic `*.rhd`,
split-layout, binary, phy and Epsych2 fixtures in a temp folder (the fixture
builders in [`pipeline/private`](../pipeline/private) are shared by every suite) and
deletes them afterwards. It covers:

| Section (as printed by the test) | Covers |
| --- | --- |
| 1-2 | `refreshMetadata` + header-only parse |
| 3 | `readData` (concatenation + events) |
| 4 | `toBin` streaming vs `matrix2kilosort` byte identity |
| 5 | `.bin` → microvolts round-trip |
| 6 | `filterContinuous` (low cut-offs: a `[1 300]` Hz band and a 1 Hz high-pass at 20 kHz stay finite and exact; the spike band's transfer function matches its sections) + `detectArtifacts` (half-open intervals, `Channels`) + `measureArtifacts` (agrees with each detector) + `blankArtifacts` (zero and noise fills, the seed, the noise fill's line between the levels on either side, `Context`) + `noiseLevels` (every channel over the whole recording, `ChannelOrder`) |
| 7 | `EphysProject` discovery (recursive by default; `Recursive=false`: the root and the folders directly in it) |
| 8 | `runKilosort(DryRun=true)` (`settings.json`, `run_ks4.py`, the quoted command; `do_CAR` left alone, or off for a `.bin` that carries the common reference); a probe without `kcoords` refused (`BadProbe`) |
| 8b | explicit artifact intervals in the `.bin` (noise fill, seed, zero fill, `MostlySilenced` refusal) |
| 8d | `toBin` written whole (`.partial` renamed once complete; a failed write leaves no partial file, the old `.bin` and no sidecar), a `Files` subset erasing a period where it is in the recording, the overlap look-ahead (the chunk boundary within a few counts of filtering the whole recording), `Reuse` and the sidecar's `fingerprint`, `options_hash` in the records |
| 8c | `toBin` / `matrixToBin` refuse the recording's own files and leave it untouched; no step at a filled period's edges; a period cut by a chunk boundary carries on across it; the fill level from 16 chunks |
| 9 | `DatasetTracker` integration |
| 10 | split layouts (metadata, `readData`, byte-correct `toBin`; aux inputs: `auxiliary.dat` in volts with its names, `deriveSignals` `"AUX"`, the `_AUX` file, none for a recording without aux) |
| 11 | `artifactIntervals` (manual merge + automatic streaming; parallel == serial, `MaxWorkers=1` fall-back) and moved detections (`setArtifactAdjustment` / `adjustArtifacts`: on the sample grid, replaced, refused when they keep no sample, put back by the detected bounds) |
| 12 | `runKilosort(DryRun=true)` with excluded channels (derived probe; one site left is still written as lists; every site excluded is refused) |
| 12b | `runKilosort(DryRun=true)` with `shank_spacing` (a derived `<probe>_spaced.json` in the run folder with each shank moved along x, the probe map untouched, `settings.json` naming both probes; with excluded channels; one shank or 0 left alone; a negative value refused) and `restore_positions` (the true channel and spike positions) |
| 13 | `detectSpikes` (injected troughs: alignment, thresholds, polarity, minimum period, waveforms, edges, `NaN` samples, guards) |
| 13b | `detectSpikes`' channel groups and fast paths against the plain per-event loops they replaced (`refDetect`, written out in the test): indices, amplitudes, waveforms and thresholds bit for bit for four option sets (band-passed, unfiltered with a `NaN` gap, positive, `Align="none"`), and the identical result for any `GroupChannels`, in a block and in a 7-channel recording streamed in chunks (artifacts erased, recording-wide thresholds, rejected periods, coincident copies); `info.chunkThreshold` |
| 14 | `detectSpikes` over a whole recording (streamed in 6 chunks: identical to the single-block result, boundary-straddling waveforms, the longer context of a low band edge, `ChannelOrder`, `ProgressFcn`, guards, `UseParallel` / `MaxWorkers`, worker errors, cancel, parallel `artifactIntervals` / `analyzeArtifacts` over split chunks) |
| 15 | `writeJsonFile` / `readJsonFile`, `probeMapProblems` / `writeProbeMap` (every reason Kilosort4 could not read a probe; a one-site map written as lists; a bad map refused), manifest v2 round trip (manual periods, moved detections, sorting, behavior, tags: sorted, one tag, none, a manifest without the key, invalid and surplus tags dropped with a warning, a Scan reporting them) and its artifacts block (the interval file, counts, handling), v1 and unknown-schema manifests, `sortingResultsDir` precedence and `sortingStruct`, `EphysProject` keys and `refresh` (its `NewTags`: given once, to a dataset without a manifest; an invalid entry warned of), including `associateFolderBehavior` (one file associated, two left alone, an existing association kept). A project over outputs without the recordings is in `test_DatasetOutputs` section 6 |
| 16a-16b | the manifest is not reverted by a session that was open meanwhile (two objects on one folder: tags, manual periods, exclusions and the `processing` records merge; a property both changed takes the last writer's; a block `addToManifest` added survives); a sort record is taken into `Processing.sorting` once the run is done (a failed run records nothing) |
| 16 | the `ArtifactConfig` pre-detection filter (preview and `artifactIntervals` agree; single-chunk `UseParallel` is silent) |
| 17 | `readPhyUnits` / `readSortedUnits` (times = samples/fs, phy labels beat Kilosort labels, groups, channel mapping, `FsFallback`, a template as stored and not scaled by the amplitude) |
| 18 | `detectSpikes(ArtifactIntervals=)` (the periods erased in every chunk; refused for a data block); `spikesToMat` (the detections only: a sorted dataset's units stay in the sorting folder, labeled with their recording by `readSortedUnits`; artifact rejection - also over 200 overlapping, touching, reversed and empty periods -; `ArtifactMode` `"none"` / `"erase"`; explicit `ArtifactIntervals`; waveforms; the file's types - `wf` single, `info.index` int32, times and amplitudes double -; no partial file left); `toMat` saves no behavior variable |
| 19 | the reader registry, `BinaryReader` (same microvolts through `readData`, `streamPlan` / `readChunkUV` and `readWindowUV`), random access for every Intan layout, a short last window joined to the one before, discovery of both kinds, `runKilosort` dry-run settings on the universal format |
| 20 | `readBehavior` / `behaviorStruct` / `behaviorToMat` |
| 21 | `channelLayout` (`chanMap` values are `.bin` rows; without `kcoords` every site on shank 1; `ProbeFile=` places a dataset without a probe, and wins over its own) |
| 22 | channels disabled at acquisition: `recordedProbe` leaves out the sites not recorded and puts the others at their rows, `channelLayout` places them so, a full recording or numbers the probe lacks keep the probe as it is, `runKilosort(DryRun=true)` sorts with `<probe>_recorded.json`, the manifest's `channel_numbers`, `translateLocalReferenceMap` |

[`test_OpenEphysReader.m`](../pipeline/test_OpenEphysReader.m) writes Open
Ephys sessions in every record engine (and the GUI 0.5 file names) with the
synthetic writers and covers metadata, exact samples across recordings and
gaps, TTL intervals per format, AUX and ADC, discovery, record node / stream
selection, the three recording modes, line naming and the events cache, a
synthetic Open Ephys project through `EphysPipeline`, and (§7) 20 000
one-sample TTL pulses and a stream plan's short last chunk.

[`test_TDTReader.m`](../pipeline/test_TDTReader.m) writes TDT blocks with the
synthetic writer (`writeTDTBlock`: TSQ, TEV, Tbk and SEV files) and covers
discovery (block folders in a tank, SEV-only blocks), metadata, exact samples
from TEV chunks and SEV files, the stream choice and the gain, the epocs as
TDT's readers return them (buddy offsets, onset-only stores, a secondary
epoc, a strobe high at the start, iCon values, disabled stores) and their rows
on the stream grid (epocs outside the stream, a stream that starts late, gaps
between chunks), line naming and the events cache, the `Acquisition.TDT`
options, trials taken from the epocs of a block without an Epsych2 session
(one per epoc of the trial line with the other stores' values, paired with
their own line, `behaviorStruct` / `behaviorToMat` and the behavior step; an
associated session wins), and synthetic TDT recordings and projects
(`makeSyntheticRecording` / `makeSyntheticProject` with `"tdt"`) through the
pipeline.

[`test_IntanReader.m`](../pipeline/test_IntanReader.m) writes small RHD2000
recordings in every data-block layout (60 / 128 samples per block, aux,
supply, temperature, ADC, digital inputs and outputs, disabled channels, the
software notch) and every layout on disk, and covers whole-file reads, a
truncated last block (no file left open), window reads across files,
`readDigitalEvents` against `readData`'s events without the amplifier data
(digital lines that differ between files and a first file without data too),
the run helpers (`highRuns` / `joinRuns` / `planWindows`), the
one-file-per-channel digital file names and the warning for a missing one,
`AcqDate` from RHX names and from modification times (and the Epsych2 session
it matches), the `streamPlan` chunks, `readData`'s `KeepChannels` /
`Precision`, and the software notch: `notchFilter` against a copy of Intan's
per-sample loop (to rounding, the first two samples exactly, the hum
removed, at least twice as fast), the final state carried into a second
file against the loop restarted there, the lead-in, and the chunks, windows,
`readData` (`Files`, `KeepChannels`) and `toBin` of a recording longer than
the lead-in against the loop run over the whole recording, a notch that
changes between files included. Its last section covers the
`RecordingFileIndex`: a file with the size and time it was read at is not
opened again (its header overwritten, it still reads as before), one with
another size or time is, `bypass()` opens every file, and a new session
reads the index from its file.

[`test_BinaryReader.m`](../pipeline/test_BinaryReader.m) covers
`readDigitalEvents` from `dig_in_file` alone (named and unnamed lines, a line
high across a read window, the descriptor's `events` map, a missing
`dig_in_file`), `readData` (samples, `KeepChannels` / `Precision`, a data file
shorter than `n_samples`, with its warning and counts), `byte_order`, `Files` listing `dig_in_file` (so the clean-up
counts it as the recording's own), and `streamPlan`.

[`test_SortedUnits.m`](../pipeline/test_SortedUnits.m) covers `readPhyUnits`'
`.tsv` tables (phy's `cluster_group.tsv` against Kilosort4's copy of
`cluster_KSLabel.tsv`; CRLF, quoted and blank cells), its template units
(whitened / `bin` / µV, unwhitening with the transpose of
`whitening_mat_inv.npy`, Kilosort4's `scale` and `invert_sign`), its per-unit
grouping, `channelLayout`, `runKilosort(DryRun=true)` leaving an existing
run's files alone and `readPhyWaveforms` (alignment with the templates,
channels, µV, the median reference, the high-pass against filtering the whole
trace, `MaxSpikes`, a moved `.bin`, Kilosort4's preprocessed copy).

[`test_CommonReference.m`](../pipeline/test_CommonReference.m) covers the
common reference (no reference, the suggested channels, `prepareReference`
and the manifest, CAR and CMR, exclusions, `toBin`) and, in §7-10, the
pipeline config's `Reference` section (defaults, validation, carried into
`ArtifactConfig`), the `Artifacts` warning for a microvolt
threshold below 50 µV, floating channels against the median-based suggestion
(a suggestion that would leave too few channels is not applied), the
common-mode detector under a reference, with `ExcludeChannels` taking no part
in artifact detection, and the derived signals that take the reference (the
LFP as recorded by default, `referenceSignals`, `keepAmpChannels`, the
artifact periods erased after the reference, a channel the Signals step lists
bad left out of it, CMR); a reference over one channel or beyond the data's
columns is refused; and, in §12, artifact detection that does not depend on
the chunking (the same periods for one chunk and for chunks of 2, 2.7 and 1.3
s, also on a filtered view, with a chunk that is nearly half stimulation, a
pulse across a chunk boundary one period), the unreferenced common-mode test,
and stitching and padding by runs against the sample-by-sample rule; and, in
§13, the local reference: each shank minus its own reference in chunk and
window reads, a reference on another shank subtracted as recorded, the zeroed
references left out of every step, local then CAR / CMR, the problems that
stop a run (no map, a shank without a
reference, an excluded reference, another probe, a site not connected), the
manifest round trip, the records and their text, `deriveSignals` (the LFP as
recorded by default, `"local"` and `"local+car"`, `keepAmpChannels`, a
reference the Signals step lists bad refused), and `configHash` and the
artifact cache's fingerprint unchanged while it is off. `configHash` is also
unchanged by the adaptive weighted CAR's removal (a config hashes as it did
with the `Reference` section's `WCAR_*` fields at their defaults), and a
dataset still set to `"wcar"` stops before anything is suggested (§7).

[`test_RemoveLineNoise.m`](../pipeline/test_RemoveLineNoise.m) covers
`removeLineNoise`:

- a steady line removed to 50 dB, ends included, at 1 kHz, 30 kHz and
  24414.0625 Hz
- a drifting line: the track within 0.005 Hz, better than `Tracking`
  `"fixed"`, and `"global"`
- line-free channels kept by each gate, with nothing added to them
- a broadband transient not taken for line, and `Exclude`
- `NaN` samples
- three pieces against one run (`"window"`, `"fixed"`, `PerChannel`, short
  windows)
- `PerChannel` with a different line on each channel, and, without it, a
  channel of rounding left out of the shared frequency
- output class, `info`, and the input checks

It also prints a timing (minutes per 64-channel hour at 30 kHz).

[`test_DenoiseOrder.m`](../pipeline/test_DenoiseOrder.m) covers the line
noise in every read and [the order of the denoising steps](#the-order-of-the-denoising-steps):

- `readWindowUV` and `readChunkUV` with the line noise equal one run over the
  whole recording, between their margins (`lineNoiseMargin`)
- the line noise before and after CAR
- `denoiseSteps`, `Until`, `Reference` and `Denoise`; a bad order and bad
  line-noise options refused
- the ICA model's key and fit sample follow the steps placed before ICA
- `deriveSignals` in another order equals the reads (`info.denoiseOrder`),
  signals in two chains at once equal their single runs
- the outputs' hashes: unchanged in the default order
- the pipeline diagram draws the line noise and the order
- [where the automatic detection reads](#where-the-automatic-detection-reads):
  `checkDenoiseOrder`, `configBefore`, `detectsBefore`, `detectionOrderKey`; a pulse
  on every channel is found before the common reference and not after; the ICA
  key holds the detection's settings, and a fit leaves the detected periods out,
  only while it comes before ICA; the hashes and the cache's fingerprint
- the periods filled at Detection's place: a read placed after it (the
  reference, `Until="ICA"`) has none of the artifact, a window cut inside a
  period equals the whole read, `Until="Detection"` and the read as stored
  keep it; the manual periods are filled too; `fillPeriods` takes the
  pipeline's cache; the default order fills nothing

[`test_UnitLabels.m`](../pipeline/test_UnitLabels.m) covers unit labels:
`parseNameTokens` formats, `nameIdentity`, class and id padding, identity
columns, peak site and template center, notes, `readSortedUnits` identity
errors, `EphysProject` pattern push and collisions, and `unitTable`.

It needs no real recording data and no Kilosort4 install. Run every suite with
[`run_all_tests.m`](../pipeline/run_all_tests.m).
