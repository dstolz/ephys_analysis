# Files on disk

This page lists every file the pipeline reads or writes, where it lives, and
its schema. JSON is written through `writeJsonFile` (pretty-printed, written to
a temporary file and renamed, so a reader never sees a half-written file).
`NaN` / `Inf` are written as `null` except where a schema says they are
written as the strings `"NaN"` / `"Inf"`. MATLAB's `jsonencode` writes a
one-element array as a scalar, so a list of one is written without its
brackets (`"files": "info.rhd"`, one manual period as `"manual_artifacts": [t0, t1]`);
the readers take both. Probe maps are the exception
([Kilosort4 probe JSON](#kilosort4-probe-json)).

<!-- wiki: What lands where, seen from the app: [Output files](Output-Files). -->

## Folder layout

```text
<Folder>/                               raw recording folder (its recording files are never modified)
├─ *.rhd                                Intan traditional layout, or
├─ info.rhd + amplifier.dat + ...       Intan one-file-per-signal, or
├─ info.rhd + amp-<native>.dat ...      Intan one-file-per-channel, or
├─ recording.json + <data>.bin          the universal binary format (any acquisition system), or
├─ <block>.tsq + .tev + .Tbk, *.sev     a TDT Synapse / OpenEx block (the folder is the block), or
├─ Record Node <id>/                    an Open Ephys GUI session (see below)
├─ <part name>/openephys-part.json      Open Ephys "separate" mode: one part folder per recording (a dataset)
├─ recording-stitch.json                recordings stitched into one dataset: the folder points at their files
│                                       and holds none of its own (stitchRecordings; see below)
├─ <session>.mat, or <first>_stitched.mat   the Epsych2 session the Copy tab put here
├─ <SUBJ>_<yyMMdd>_<HHmmss>_impedance.csv   the recording's Intan impedance file the Copy tab put here (readImpedance)
├─ session_manifest.json                where the Copy tab copied the session from (copySessions)
├─ session_copy_robocopy.log            the copy engine's robocopy log
├─ <Name>_manifest.json                 dataset manifest (writeManifest)
├─ <Name>_labdb.json                    the session's id for the lab database (LabCapture; only when it is used)
└─ <Name>_cleanup.json                  what Clean up removed, how and where to (runLocalCleanup)

<outputFolder>/                         = Folder, or OutputDir, or <OutputRoot>/<Name>
├─ <Name>_artifacts.json                artifact-interval cache (EphysPipeline)
├─ <Name>_favorites.json                the stars set on the dataset, its channels and units (DatasetFavorites)
├─ <Name>_notes.json                    the notes written on the dataset, its channels and units (DatasetNotes)
├─ <Name>_extract_<TYPE>.mat            derived signals, one file per type (toMat; the Signals step),
│                                       or <Name>_extract.mat with Signals.SeparateFiles off
├─ <Name>_spikes.mat                    detected spikes (spikesToMat; the Spikes step)
├─ <Name>_behavior.mat                  Epsych2 session data, the only copy (behaviorToMat; the behavior step)
├─ <Name>_events.mat                    digital-input events cache (digitalEvents; trial pairing)
├─ <Name>_ica.mat                       ICA model, a record of the components the manifest's ica block numbers
│                                       (prepareICA; ICA.Enabled)
├─ <Name>_ica_<key>.mat                 an older ICA model, kept with the components chosen on it by hand when a refit replaced it
├─ <Name>_envelope_<what>.dat           min / max envelope of one signal for the Visualize tab (EphysTraceEnvelope):
│                                       <what> recording[_ln][_ica][_local][_car / _cmr], bin, LFP, MUA, SPIKE, AUX or CSD;
│                                       components: the ICA components' activity, for the Artifacts tab's strip
├─ <Name>.nwb, <Name>_nwbinspector.json NWB export and its nwbinspector findings (exportNWB; the Export step)
├─ analysis/                            analysis figures (an analysis config's default Export.Folder)
├─ <Name>.bin + <Name>.json             EphysDataset.toBin (the Sorting step); <Name>_ks4.bin + <Name>_ks4.json
│                                       when <Name>.bin or <Name>.json is one of the recording's own files.
│                                       In Sorting.BinDir instead of here when that is set
└─ kilosort4/                           kilosortDir()
   ├─ settings.json, run_ks4.py         run settings (with bin_scale), copy of the driver used for this run
   ├─ ks4_launch.cmd                    the batch file a background run is started through (Windows)
   ├─ ks4_run.log                       captured stdout/stderr
   ├─ ks4_status.json                   {"state": "done"|"error", ...}
   ├─ ks4_exit.txt                      empty exit marker of a background run
   ├─ <probe>_excluded.json             derived probe when channels are excluded
   ├─ <probe>_spaced.json               derived probe with the shanks moved apart (shank_spacing)
   ├─ dryrun/                           a dry run's settings.json, run_ks4.py (and derived probe)
   ├─ previous_<yyyyMMdd_HHmmss>/       an earlier sort's curation, moved aside by a new sort (launchSorting)
   └─ params.py, spike_*.npy, templates.npy, cluster_*.tsv, ...
                                        Kilosort4 phy output (cluster_notes.tsv holds per-unit notes)
└─ si_<sorter>/                         sortRunDir(sorter): a SpikeInterface sorter's run (runSpikeInterface)
   ├─ settings.json, si_params.json,    run settings (sorter, reference, quality, n_jobs, bin_scale; nt0min
   │  run_si.py                         added by the run), the sorter's parameters as edited, the driver
   ├─ si_launch.cmd, si_run.log,        as kilosort4/'s ks4_launch.cmd, ks4_run.log, ks4_status.json
   │  si_status.json, ks4_exit.txt      ({"state", "num_units", "num_good", ...}) and exit marker
   ├─ <probe>_excluded.json, dryrun/,   as in kilosort4/
   │  previous_<yyyyMMdd_HHmmss>/
   └─ params.py, spike_*.npy, templates.npy, cluster_SILabel.tsv, ...
                                        phy output in Kilosort4's layout (run_si.py)

<OutputRoot, else Root>/
└─ pipeline_runs/<runId>_<name>.json    run record of each pipeline run (EphysPipeline.run; see Run records)

<analysis OutputRoot, else Root>/analysis/   an analysis config's default Report.Folder ({OutputRoot}\analysis)
├─ analysis_report.html, .pdf           analysis report (EphysAnalysisRunner; Report.FileName)
├─ sessions/                            session figures' pages (Export.SessionsFolder; Exported figure names)
├─ data/<name>.mat                      a session figure's data (Export.Data; see Session figure data .mat)
└─ analysis_runs/<runId>_<name>.json    run record of each analysis run (EphysAnalysisRunner.run)

<Root>/
└─ pipeline_<name>.m                    standalone script of the config, saved by each pipeline run while
                                        Project.SaveScript is on (EphysPipeline.writeScript); the next run replaces it

<anywhere>/
├─ <config>.json                        pipeline config (EphysPipelineConfig.save; File → Save),
│                                       or analysis config (EphysAnalysisConfig.save)
└─ <script>.m                           generated script (EphysPipelineScript, EphysAnalysisScript; File → Generate script)

<probe folder>/                         pipeline/probes by default
├─ <probe>.json                         Kilosort4 probe map
├─ <probe>.ks4.json                     its Kilosort4 parameters (writeKS4Params; Sorting → Optimize for probe)
└─ <probe>.chanmap.json                 the chain it was mapped from (ChannelMapperApp export)

pipeline/hardware/                      the channel mapper's hardware bank (HardwareBank)
├─ connectors/<name>.json               connector families
├─ headstages/<manufacturer>/<name>.json
├─ packages/<manufacturer>/<name>.json
├─ probes/<manufacturer>/<name>.json    probe designs (site geometry)
└─ mappings/<name>.json                 saved chains (ChannelMapperApp → Save mapping)
```

Output folders for the Signals, Spikes and Export steps can each be redirected
with their section's `OutputDir`. Sorted output can live anywhere: the manifest
records the folder that is associated with the dataset. Into a recording
folder the pipeline writes only the manifest, the Open Ephys part folders (in
`"separate"` mode) and, without an output root, the outputs; the Copy tab and
the Clean up tab write their own records there.

---

## Universal recording format (`recording.json`)

Any acquisition system can feed the pipeline by converting its recording to a
flat binary plus this descriptor; [`BinaryReader`](EphysDataset.md#acquisition-readers)
reads it. The data file is
**channel-major per sample** (all channels of sample 1, then sample 2, ...): the
Kilosort4 layout, and what `EphysDataset.toBin` writes.

```text
{
  "schema":        "ephys-recording/1",
  "name":          "subj1_day1",                (optional; default = folder leaf)
  "data_file":     "subj1_day1.bin",            relative to the folder
  "dtype":         "int16",                     int16 | uint16 | int32 | uint32 | single | float32 | double | float64
  "n_chan":        64,
  "fs":            30000,
  "n_samples":     18000000,                    (optional; else from the file size)
  "byte_order":    "little-endian",             little-endian (optional; default) | big-endian
  "gain_to_uV":    0.195,                       microvolts = (raw - offset) * gain_to_uV
  "offset":        0,                           raw units subtracted before the gain
  "channel_names": ["ch1", ...],                (optional; default "ch1".."chN")
  "native_names":  ["A-000", ...],              (optional; default = channel_names)
  "dig_in_names":  ["din0", ...],               (optional)
  "dig_in_file":   "digitalin.dat",             (optional) uint16 per sample, bit k = line k
  "events":        {"din0": [[t_on, t_off], ...]},   (optional) seconds, t = row/Fs
  "acq_date":      "2026-09-16 10:00:00",       (optional)
  "source":        {...}                        (optional free-form provenance)
}
```

`BinaryReader.writeDescriptor(folder, spec)` writes a validated descriptor.
`schema` (exactly `"ephys-recording/1"`), `data_file`, `dtype`, `n_chan` and
`fs` are required (`BinaryReader:BadDescriptor` otherwise); `gain_to_uV` and
`offset` default to 1 and 0. A `byte_order` other than `"little-endian"` or
`"big-endian"` is refused (`BinaryReader:BadDescriptor`). A data file that
holds fewer samples than `n_samples` (an incomplete copy) warns
`BinaryReader:ShortDataFile`, and the recording is as long as the whole
samples in the file. A `dig_in_file` takes precedence over `events`:
with both, the events are decoded from the file. Without a readable
`acq_date` the data file's modified time is the recording start.
Only `recording.json` marks a folder as a recording, so the `.bin` + sidecar
pairs that `toBin` writes into output folders are never mistaken for one.
`RecordingFormat` for these datasets is `"binary"`; the manifest's `reader` is
`"binary"`. The optional `"channel_numbers": [0, 1, ...]` gives each channel's
hardware number, reported with sorted units (default `0..n_chan-1`; a probe's
`chanMap` indexes `.bin` rows, not these). The reader's `Files` are
`recording.json`, `data_file` and `dig_in_file` (when named), so the clean-up
and `DatasetTracker` treat the digital-input file as part of the recording.

---

## Open Ephys GUI sessions

[`OpenEphysReader`](EphysDataset.md#open-ephys-sessions) reads the folders the
Open Ephys GUI writes; they are never modified. A session folder (named by the
GUI from its prepend text, start time and append text) holds one folder per
Record Node:

```text
SUBJ01_2026-09-17_10-30-00/                  the session folder = the dataset
└─ Record Node 101/
   │  -- Binary (the GUI default) --
   ├─ settings.xml                           signal chain (settings_<E>.xml for later experiments)
   └─ experiment1/recording1/
      ├─ structure.oebin                     JSON: streams (folder_name, sample_rate, num_channels,
      │                                      channels: channel_name, bit_volts, units, type 0/1/2),
      │                                      event channels (folder_name, initial_state)
      ├─ sync_messages.txt                   "Software Time (...): <ms since 1970 UTC>", "Start Time for ...: <sample>"
      ├─ continuous/<proc>-<id>.<stream>/    continuous.dat (int16, channels interleaved),
      │                                      sample_numbers.npy (int64), timestamps.npy (float64)
      └─ events/<proc>-<id>.<stream>/TTL/    states.npy (int16, +/- line), sample_numbers.npy,
                                             timestamps.npy, full_words.npy (uint64 TTL word)
   │  -- Open Ephys format --
   ├─ <proc>_<stream>_<channel>[_<E>].continuous   1024-byte text header (sampleRate, bitVolts,
   │                                         date_created), then 2070-byte records: int64 first
   │                                         sample, uint16 1024, uint16 recording (0-based),
   │                                         1024 big-endian int16, 10-byte marker
   ├─ <proc>_<stream>[_<E>].events           1024-byte header, then 16-byte records: int64 sample,
   │                                         int16, uint8 type (3 = TTL), uint8 processor, uint8
   │                                         state, uint8 line (0-based), uint16 recording
   ├─ messages[_<E>].events                  "<ms>, Software Time (...)" per recording
   ├─ structure[_<E>].openephys              XML (not needed to read)
   │  (GUI 0.4 / 0.5: <proc>_<channel>[_<E>].continuous and all_channels[_<E>].events)
   │  -- NWB 2 --
   └─ experiment<E>.nwb                      /acquisition/<proc>-<id>.<stream>: data [samples x
                                             channels] int16, sync (sample numbers), timestamps,
                                             channel_conversion (V/bit), channel_type, electrodes;
                                             <...>.TTL: data (+/- line), sync, full_word;
                                             sync_messages: data (text), sync
```

`RecordingFormat` is `"openephys-binary"`, `"openephys-legacy"` or
`"openephys-nwb"`; the manifest's `reader` is `"openephys"`. Experiment 1
files have no suffix; experiment *E* > 1 adds `_<E>` (Open Ephys format) or
its own `experiment<E>` folder / file. Recordings of one experiment share its
files in the Open Ephys and NWB formats and have their own folders in Binary.

### Open Ephys part folders

With `Acquisition.OpenEphys.Recordings = "separate"` the scan represents each
recording of a multi-recording session by a part folder inside the session
folder, named from the recording's start (see
[EphysDataset](EphysDataset.md#open-ephys-sessions)) and holding
`openephys-part.json`:

```text
{
  "schema":      "openephys-part/1",
  "record_node": "101",
  "experiment":  1,
  "recording":   2
}
```

A part folder is a dataset like any other: its manifest and (without an output
root) its outputs are written into it, and its `Files`, relative to it, start
with `..`. A part folder stays with its `record_node`: when
`Acquisition.OpenEphys.RecordNode` later chooses another node, the scan makes
new part folders for it, named `<part name>_node<id>`, and leaves the old
ones and their outputs alone. The scan creates missing part folders
and warns (`OpenEphysReader:PartFolder`) when the session is read-only. The
other modes ignore part folders.

---

### Stitched recordings

[`stitchRecordings`](../pipeline/stitchRecordings.m) (the pipeline app's
[Stitch...](EphysPipelineApp.md#stitching-recordings)) makes a folder
`<first recording>_stitched` that stands for several Intan `*.rhd`
recordings. It holds `recording-stitch.json`:

```text
{
  "schema":  "recording-stitch/1",
  "name":    <the stitched dataset's name>,
  "created": <"yyyy-MM-dd HH:mm:ss">,
  "parts": [                                   the recordings, in time order
    { "name": <recording folder name>, "folder": <relative, "../<recording>">,
      "start": <"yyyy-MM-dd HH:mm:ss">, "duration_s": <s>, "num_samples": <n>,
      "gap_before_s": <s from the end of the recording before it; null for the first>,
      "files": [<its *.rhd files, in order>], "behavior_file": <its ePsych .mat or ""> }, ... ],
  "behavior": { "file": <the dataset's ePsych .mat or "">, "sources": [<the files joined>],
                "recording_parts": [<the recording of each session, 1-based>] }
}
```

The folder is a dataset: its manifest and (without an output root) its outputs
are written into it, and its `Files` are relative to it (`../<recording>/<file>.rhd`).
A scan leaves out the recordings it names. The scan reads only the files the
JSON names: one that is missing is an error
(`IntanReader:StitchedFileMissing`), one added to a recording since is left out
with the warning `IntanReader:StitchedFilesNew`. `unstitchRecordings` renames
the JSON to `recording-stitch-undone.json`, which a scan ignores; stitching the
same recordings again takes that folder up again.
[`recordingStitch`](../pipeline/recordingStitch.m) reads the file.

---

## Copy manifest (`session_manifest.json`)

<a name="copied-session-folder"></a>

Path: `<Destination>/<SUBJ>/<recording folder name>/session_manifest.json`.
Written by `copySessions` (the app's Copy tab and each scheduled copy) in every
session folder it copies or finds already present (not by a dry run). A
manifest that records a finished copy (`copy.status` `"copied"` or
`"already_present"`) is kept while the batch finds the session complete and
takes no checksums; one left by a canceled or failed copy is replaced. With
`Verify="hash"`, a session found complete whose manifest records a finished
copy verified with checksums (`copy.verify` `"hash"`), matching
`sha256Source` / `sha256Destination` for every file and the sizes the files
have now, is `already_present` without its files being read again. A
scheduled run leaves a folder whose manifest records a finished copy (or that
holds a clean-up record) as it is, except a recording copied on its own
(`pairingStatus` `"recording_only"`) that now pairs: it gains its ePsych file.

```text
{
  "manifestVersion": 3,
  "subject": <subject ID>,
  "pairingStatus": "paired" | "stitched" | "recording_only" | "epsych_only" | "ambiguous",
  "deltaT_s": <ePsych start - recording start, s; null when unpaired>,
  "recording": {
    "reader": "intan" | "openephys" | "binary" | "tdt" | "",   the reader that read the folder (findCopySessions' Reader column)
    "sourceDir": <source recording folder>, "destDir": <session folder>,
    "time": <recording start from the folder name, ISO 8601>,
    "files": [ { "relativePath": <path below the folder, e.g. "Record Node 101\experiment1\...">,
                 "source": <source path>, "destination": <local path>,
                 "sizeBytes": <n at planning>, "sourceSizeBytes": <n>, "destSizeBytes": <n>,
                 "sha256Source": <hex or "">, "sha256Destination": <hex or ""> }, ... ]
  },
  "epsych": {
    "sourceFile": <ePsych file, "" for a stitched session>, "destFile": <local file>,
    "time": <ePsych start, ISO 8601>, "files": [ <as above> ],
    "stitch": null | { "file": <local ..._stitched.mat>, "sizeBytes", "nTrials", "sha256",
                       "parts": [ { "source", "name", "sizeBytes", "sourceSizeBytes",
                                    "nTrials", "sha256Source" }, ... ] }
  },
  "impedance": { "sourceFile": <the recording's *_impedance.csv, "" for none>,
                 "destFile": <local file, "" for none>, "files": [ <as above; none or one> ] },
  "copy": { "status": "copied" | "already_present" | "failed" | "canceled", "message",
            "verify": "size" | "hash", "ifExists", "numFiles",
            "totalBytes", "filesAlreadyPresent", "startedAt", "finishedAt",
            "host", "user", "robocopyLog" },
  "tool": { "name": "copySessions", "version": "3.0.0", "gitCommit": <hash or ""> }
}
```

`deltaT_s` is negative when the ePsych session started first. In each
`files` entry, `sizeBytes` is the size listed when the copy was planned,
`sourceSizeBytes` and `destSizeBytes` the sizes checked after the copy, and
`sha256Source` / `sha256Destination` the checksums taken with
`Verify="hash"` (empty with `"size"`). Next to the manifest, robocopy's log
is `session_copy_robocopy.log`.

The Clean up tab (`planLocalCleanup`) reads `recording.files`: a local file
listed there is a raw recording file with a known source.

**The stitched Epsych2 file.** For a stitched session the copy writes
`<first file name>_stitched.mat` into the session folder
([`stitchEpsychSessions`](../pipeline/stitchEpsychSessions.m); the source
files are only read), saved `-v7` to a temporary file and renamed. It holds
`Data`, one element per trial of every session in time order, plus
`StitchPart` (the session it came from, 1 = the earliest) and
`StitchPartTrial` (its place in that session), with `TrialIndex` renumbered
`1..N`; and `Info`, the earliest session's, plus `Info.Stitch` (`Tool`,
`Created`, and `Parts`: `File`, `Name`, `Bytes`, `StartTime`, `NTrials` and
each session's own `Info`).

---

## Clean-up record

Path: `<Folder>/<Name>_cleanup.json`. Written by `runLocalCleanup` (the app's
Clean up tab) in each dataset folder it removed files from; a later clean up
appends a run.

```text
{
  "schema":  "ephys-local-cleanup/3",
  "dataset": <dataset Name>,
  "folder":  <recording folder>,
  "runs": [
    { "time": <"yyyy-MM-dd HH:mm:ss">, "host": <computer>, "user": <user>,
      "method": "delete" | "recycle" | "move",
      "destination": <the folder files were moved into, "" unless "move">,
      "ifExists": "skip" | "overwrite" | "version" (what a move did with a file already
                  at a file's place; "" unless "move"),
      "bytesRemoved": <n>,
      "removed": [ { "file": <local path>,
                     "category": "raw" | "sorter_copy" | "bin" | "envelope" | "sorting" | "output",
                     "step": <the preprocessing step that wrote it: "sorting" | "signals" |
                              "spikes" | "behavior" | "artifacts" | "export", "" for a raw file
                              or an envelope>,
                     "bytes": <n>, "source": <source path for a raw file, else "">,
                     "to": <its new path ("move"), "Recycle Bin" ("recycle", found there
                            afterwards), else "">,
                     "replaced": <true when the moved file replaced one already there>,
                     "note": <e.g. not found in the Recycle Bin afterwards, else ""> }, ... ] }, ...
  ]
}
```

A raw file is only removed while its `source` is another file with the same
size and modified time (to 2 s),
so the record says where to copy each one back from. A moved file is at
`<destination>/<dataset key>/<its path in the dataset's recording or output
folder>`, as `to` says, or below `<destination>/<dataset key>_v<n>` when
`ifExists` was `"version"` and a file of the dataset was already there.

---

## Scheduled copy

Path: `%LOCALAPPDATA%\ephys_analysis\copy_schedule\`
([`CopySchedule`](../pipeline/CopySchedule.m); the Copy tab's
[Scheduled copy](EphysPipelineApp.md#scheduled-copy)). Besides
`schedule.json` and `last_run.json` below, the folder holds `task.xml` (the
Windows task as created), the empty `startup.m` MATLAB runs there,
`copy_schedule.log` (every run's lines, appended; the previous 5 MB in
`copy_schedule.1.log`) and `matlab.log` (MATLAB's own output of the last
run).

`schedule.json` holds the settings (`CopySchedule.defaults`): `Subjects`,
`EpsychRoot`, `RecordingRoots` (one or more roots of recording folders),
`DestRoot`, `MaxLeadMin`, `MaxLagMin`, `MarginSec`, `MinDurationMin`,
`Verify`, `IfExists`, `IncludeUnpaired`, `EveryMin`, `LookBackDays`,
`QuietMin`, `RunWhen`, and the precompute after copying: `Precompute` (the
steps, `SessionPrecompute.Steps`; none by default), `PrecomputeConfig` (the
pipeline config file it uses), `PrecomputeMaxMin` (no step started after this
many minutes, default 120) and `PrecomputeParallel`. Saving fills in `Start` (the first run), `Code`
(the pipeline folder the task runs), `Matlab` (the MATLAB it starts), `Saved`
and `SavedBy`. It is written as `schedule.json.new` and renamed once Windows
has accepted the task. A single subject or root comes back from JSON as a
string rather than a list; `CopySchedule.normalize` turns it back, and drops
fields that are not settings.

`last_run.json` describes the last run. It is written when the run starts and
again when it ends:

| Field | Contents |
| --- | --- |
| `State` | `running` while the run is under way; then `done`, or `failed` when a session failed or the run could not do its work |
| `Started`, `Finished` | local times, `yyyy-MM-ddTHH:mm:ss` |
| `Host`, `User`, `Pid` | where the run happened |
| `Days` | the first and last day searched, `yyyy-MM-dd` |
| `Errors` | what stopped a subject or the whole run (a destination or source that is not there) |
| `Sessions` | one entry per session found: `Subject`, `Session` (its folder name), `DestDir`, `Status` (one of `CopySchedule.Statuses`), `Message` |
| `Precompute` | with `Precompute` steps: one entry per dataset precomputed (`SessionPrecompute.run`'s table): `Session` (the session folder), `Dataset`, `Pairing`, `ICA`, `Artifacts`, `Envelope` (`computed`, `ready`, `skipped`, `waiting`, `failed`, `not reached`, or `""` for a step not asked for) and `Message` |
| `PrecomputeError` | why the precompute could not run at all (its config is not there, say); `""` otherwise. It does not make the run `failed` |

A `last_run.json` that still says `running` after the task has stopped
belongs to a run that was killed; `matlab.log` has MATLAB's own output of
that run.

---

## Dataset manifest

Path: `<Folder>/<Name>_manifest.json`. Written by `EphysDataset.writeManifest`;
`EphysProject.refresh()` (the GUI's Scan, `EphysPipeline`, generated scripts)
rewrites it after restoring the saved state with `applyManifest`. The GUI
also writes it on probe assignment, exclusion changes, manual artifact edits,
sorting and behavior associations, and each sorting launch / completion.
**Dataset → View manifest...** shows it in the
[`ManifestViewerApp`](ManifestViewerApp.md).

Schema `intan-dataset-manifest/2` (`null` where a value is `NaN`):

```text
{
  "schema":           "intan-dataset-manifest/2",
  "name":             <dataset Name>,
  "folder":           <recording folder>,
  "recording_format": "traditional" | "one-file-per-signal" | "one-file-per-channel" | "binary" |
                      "openephys-binary" | "openephys-legacy" | "openephys-nwb" | "unknown",
  "reader":           "intan" | "binary" | "openephys",
  "updated":          <"yyyy-MM-dd HH:mm:ss">,
  "metadata": {
    "fs": <Hz>, "num_channels": <n>, "channel_numbers": [<0-based hardware number per channel>],
    "duration_s": <s>, "num_files": <n>,
    "acq_date": <"yyyy-MM-dd HH:mm:ss" or "">, "files": [<file names>],
    "per_file": [{"name": <file>, "samples": <n>, "num_gaps": <n or null>, "gap_before": <samples or null>}, ...],
    "gaps":     [{"file": <file>, "row": <first row after the jump>, "samples": <missing (+) or back (-)>}, ...],
    "dropped_channels": [{"native": <native name>, "name": <custom name>, "file": <first file that differs>, "row": <its first row>}, ...]
  },
  "stitch": {                                        only for a dataset stitched from several recordings
    "file": <recording-stitch.json>, "created": <"yyyy-MM-dd HH:mm:ss">, "num_recordings": <n>,
    "parts": [{ "name": <recording>, "folder": <its folder>, "start": <"yyyy-MM-dd HH:mm:ss">,
                "first_sample": <1-based row in this dataset>, "num_samples": <n>,
                "start_s": <s in this dataset>, "duration_s": <s>,
                "gap_before_s": <s not recorded before it, null for the first>,
                "num_files": <n>, "behavior_file": <its ePsych .mat or ""> }, ... ],
    "behavior": { "file": <the dataset's ePsych .mat or "">, "sources": [<the files joined>],
                  "recording_parts": [<the recording of each session, 1-based>] }
  },
  "probe": {
    "file": <probe .json path or "">, "exists": <bool>, "num_channels": <n>, "num_shanks": <n>,
    "depth_um": <max(yc)-min(yc)>, "notes": <string>
  },
  "exclude_channels": <compact list, e.g. "5,17-18", or "">,
  "tags":             [<lowercase strings>],        the user's tags on the dataset, [] when none
  "variables": {                                     the user's variables, {} when none
    <name>: { "label": <string>, "value": <number or string>, "units": <string or "">,
              "description": <string or "">, "created": <"yyyy-MM-dd HH:mm:ss">,
              "updated": <"yyyy-MM-dd HH:mm:ss"> }, ... },
  "variable_history": [                              when each variable changed, oldest first, [] when none
    { "time": <"yyyy-MM-dd HH:mm:ss">, "action": "created" | "updated" | "renamed" | "removed",
      "name": <name>, "previous_name": <the name before a rename, else "">,
      "changed": [<"name" | "label" | "value" | "units" | "description">, ...], "user": <string> }, ... ],
  "reference_exclude": { "channels": <compact list or "">,   left out of the common reference
                         "source": "" | "suggested" | "manual" },
  "local_reference": { "enabled": <bool>,               Reference.Local: subtracted before the common reference
                       "probe": <probe file it was picked on, or "">,
                       "groups": [ { "reference": <channel>,              subtracted, as recorded,
                                     "channels": <compact list> }, ... ] },   from these channels; [] when none
  "bad_channels": { "enabled": <bool>,                  Artifacts.ExcludeBadChannels (found when never set)
                    "channels": <compact list or "">,   the dataset's bad channels
                    "source": "" | "suggested" | "manual",
                    "low": <x median>, "high": <x median>,   the noise band that suggests them
                    "excluded": <compact list or ""> },      every channel the steps leave out
  "ica": { "remove": <compact list or "">,              ICA components taken out of every read (ICA.Enabled)
           "source": "" | "suggested" | "manual",
           "model": <key of the model they were chosen on, or ""> },   only once one of them is set
  "manual_artifacts": [[<t0>, <t1>], ...],          seconds, recording-relative
  "artifact_adjustments": [[<det0>, <det1>, <t0>, <t1>], ...],   detected artifacts moved by hand, seconds
  "artifacts": {
    "file": <path of <Name>_artifacts.json>, "exists": <bool>, "created": <"yyyy-MM-dd HH:mm:ss" or "">,
    "detected": <n or null>, "detected_s": <total seconds or null>,
    "manual": <n>, "adjusted": <n>,
    "handling": [] | { "auto_detection": <bool>,
                       "sorting": { "periods": <p>, "treatment": "noise fill" | "zero fill" },
                       "spikes":  { "periods": <p>, "treatment": "events rejected" | "erased" | "none" },
                       "signals": { "periods": <p>, "treatment": "erased" | "none" },
                       "noise_band_hz": <Hz, 0 = broadband>, "noise_seed": <n or null> }
  },
  "bin":      { "file": <BinFile path>, "exists": <true|false> },
  "processing": {          how each output was made: every record is [] until written, else
                           { <file>, "created", "run_id", "options": { every option as run },
                             "options_hash", ..., "event_id", "created_at", "started_at",
                             "performer", "code_version", "outputs": [...], "exists" }
    "artifacts": { "file" (the interval cache, when kept), "options": <the detector settings>,
                   "reference": <ref>, "channels": <compact list detected on>, "detected": <n>, "detected_s": <s> },
    "bin":       { "file", "options": <toBin's>, "reference": <ref>, "filter": "none" | "<type> <cutoff> Hz, order <n>",
                   "artifacts": { "listed", "detected", "erased_s", "fill" }, "noise_fill": [] | { "bandHz", "seed",
                   "sigma": [...], "center": [...] }, "n_clipped" },
    "sorting":   { "results_dir", "options": <settings.json, and sorter_params for a SpikeInterface sorter>,
                   "sorter", "probe_file", "bin_file",
                   "bin_reference": "none" | "car" | "cmr" | "",   "" = unknown ("wcar" in an older record)
                   "bin_local_reference": true,   only when the .bin carries the local reference first
                   "own_reference": <bool>,   the sorter's own common reference on top (Kilosort4's do_CAR)
                   "exclude_channels": <compact list> },
    "signals":   { "files": [<paths>], "options": <deriveSignals' importOptions, MatVersion, SeparateFiles>,
                   "types": [<written>], "orig_fs", "reference": <ref, with "signals">,
                   "ica": <ICA record, with "signals">,   only when a signal took the ICA projection
                   "lfp_filter": <text>,
                   "csd": { "method", "layout", "grid", "step_um", "fs", "filter", "reference", "ica", "units", "skipped",
                            "bad_channels": <compact list>, "columns": [ { "shank", "x_um", "channels", "points", "bad", "kcsd_select", "kcsd_r_mm", "kcsd_lambda" } ] },   only when a CSD was made
                   "csd_hash": <the CSD file's own options hash>,   with "csd": the plan compares the _CSD file with it, the other files with options_hash
                   "bad_channels": { "channels", "method": [...] }, "artifacts": { "periods", "erased_s", "fill" } },
    "spikes":    { "file", "options": <detectSpikes' as run, ArtifactMode, MatVersion>, "reference": <ref>,
                   "channels": <compact list>, "threshold_input": <what Threshold stood for>,
                   "artifacts": { "mode", "periods", "rejected", "erased_s" } },
    "behavior":  { "file", "options", "source": <Epsych2 file or "">, "pairing": [] | {...},
                   "trial_config": <TrialConfig>, "n_trials", "derived_events", "derived_failed", "extract_files" },
    "nwb":       { "file", "options", "sources", "probe_file", "versions": <the Python packages> }
  },
  "kilosort": { "sorter": "kilosort4" | <SpikeInterface sorter>, "has_results": <bool>,
                "results_dir": <path or "">, "num_units": <n or null>, "state": <string> },
  "sorting":  { "results_dir": <SortingDir as recorded, else the folder holding params.py, or "">,
                "source": "auto" | "manual", "exists": <bool>, "curated": <bool>,
                "num_units": <n or null>, "updated": <"yyyy-MM-dd HH:mm:ss" or ""> },
  "behavior": { "file": <Epsych2 .mat or "">, "exists": <bool>, "subject": <string>,
                "start_time": <"yyyy-MM-dd HH:mm:ss" or "">, "n_trials": <n or null>,
                "pairing": [] | { "status": "unreviewed" | "approved", "auto_approved": <bool>,
                  "cut_trials": [<from start>, <from end>], "cut_intervals": [<from start>, <from end>],
                  "drop_intervals": [<index of a trial-line interval left out>, ...],
                  "fingerprint": <string>, "trial_line": <string>, "summary": <string>,
                  "updated": <"yyyy-MM-dd HH:mm:ss"> } },
  "custom": { <your own fields> }     only once addToManifest has added some
}
```

- `variables` holds the values the user recorded on the dataset (a probe
  depth, a dose: [EphysDataset: Variables](EphysDataset.md#variables)),
  keyed by a valid MATLAB name, each a number or text with its label,
  optional units and description, and when it was created and last
  updated. Only the latest value is kept: `variable_history` says when each
  variable was created, updated (and which part: `changed`), renamed or
  removed, and by whom, never what it held. The apps' **Variables...**
  windows and [`writeManifestVariables`](../pipeline/writeManifestVariables.m)
  change both, and both only (with `updated`), in the file's text; a dataset
  holds them as `Variables` (`setVariables`). The outputs carry the values
  (`variables`, `variableInfo`, `var_<name>` columns).
- `custom` holds the fields a script added with
  [`addToManifest`](EphysDataset.md#dataset-manifest), which changes this
  block and `updated` in the file's text and nothing else. A dataset holds it
  as `Custom`: `applyManifest()` reads it and `writeManifest` writes it, and no
  step uses it.
- `writeManifest` rewrites the whole file from the dataset, so it first reads
  back what another session saved since the dataset last read or wrote it (a
  different `updated` value or size): tags, manual periods, probe, exclusions,
  pairing, sorting folder, `custom` and the `processing` records stay as the
  other session saved them, unless this dataset changed the same thing since.
  A probe, sorting folder or behavior file the other session cleared stays
  cleared.
  The variables are merged one by one, and `variable_history` keeps the rows
  of both sessions.
- `options_hash` of a `processing` record is a hash of the options the output
  was made with: of the writer's own `options` when a script called it, or,
  for a pipeline run, `cfg-` and 16 hexadecimal digits of the config options
  the step ran with and what else decides its result for the dataset
  (`EphysPipeline.stepHash`). `plan()` compares it with the config as it
  stands: `exists: up to date` when equal, `exists: stale (options changed)`
  when not; a record without a `cfg-` hash cannot be compared.
- The associations (`probe.file`, `sorting.results_dir` when `"manual"`,
  `behavior.file`) are written as recorded, even while their file or folder is
  not there; `exists` says whether it is there now (for `sorting`: whether
  `results_dir` holds `params.py`).
- `sorting` is the sorted-output association (`EphysDataset.sortingResultsDir`):
  `source` is `"manual"` when `SortingDir` was set explicitly (GUI **Use
  folder...**), else `"auto"` (the dataset's `sortRunDir()`: `kilosort4/`, or
  `si_<sorter>/` for a SpikeInterface sorter). A reader without the pipeline
  config (`DatasetOutputs` of a folder) takes the sort from here when the
  dataset's `kilosort4/` holds none.
  `curated` is true when phy saved the unit labels: `cluster_group.tsv` with
  the header `cluster_id<TAB>group` (Kilosort4 writes its own copy of
  `cluster_KSLabel.tsv` there, header `cluster_id<TAB>KSLabel`, and
  `run_si.py` one of `cluster_SILabel.tsv`, header `cluster_id<TAB>SILabel`).
- `kilosort` describes the run in `sortRunDir()`
  (`DatasetTracker.kilosortRunAt`), kept for the tracker tables; `sorter` is
  the dataset's `Sorter` (the config's `Sorting.Sorter`), recorded and not read
  back; `state` comes from the run's `ks4_status.json` (`si_status.json`), and
  is empty when there is no status file.
- `exclude_channels` and `reference_exclude.channels` are compact lists
  (`formatChannelList`); they are read back with `parseChannelList`, which
  parses (never evaluates) numbers and ranges such as `"1 2 5-8"`,
  `"[1:4 9]"` or `N:S:M`.
- `tags` are the user's free-form labels on the dataset (`EphysDataset.Tags`;
  the rules live in `TagSet`): each 1 to 50 characters of lowercase letters,
  digits, `-`, `_` and `.`, at most 12 of them, written sorted and without
  duplicates, `[]` when there are none. They are metadata only: no step,
  export or figure reads them to decide anything. A manifest without the key
  (written before tags existed) has no tags. `applyManifest()` lowercases and
  de-duplicates what it reads, and drops an entry that is not a valid tag
  (or any past the twelfth) with a warning, `EphysDataset:applyManifest:Tags`;
  the Scan names it in its alert, and the next write leaves it out. The
  pipeline app's tag window writes them through the dataset; the dataset
  browser's, and scripts, with `writeManifestTags`, which changes only `tags`
  and `updated` in the file's text. The
  [metadata table](EphysProject.md) (`gatherMetadata`, a `Tags` column joined
  with `;`), the run record's `datasets` and the `.mat` and NWB outputs
  carry the same set: a cellstr in a `conversion` struct
  and a JSON array in the JSON.
- `reference_exclude` lists the channels (1-based) kept out of the common
  reference (the pipeline config's `Reference.Mode` `"car"` / `"cmr"`). `source` is
  `"suggested"` (by the noise-floor rule, `suggestReferenceExclude`),
  `"manual"` (typed on the Artifacts tab), or `""` (never set: the first
  referenced read suggests it).
- `ica` is the dataset's choice of [ICA denoising](EphysDataset.md#ica-denoising)
  components: `remove` the component numbers (a compact list), `source`
  `"suggested"` (by `icaSuggest`), `"manual"` (chosen by hand) or `""` (never
  chosen), and `model` the key of the model the numbers belong to (the `key` in
  [`<Name>_ica.mat`](#ica-model-name_icamat)). The block is written only once
  one of the three is set, so the manifest of a dataset that never used ICA is
  as it was. A block that is not complete is not applied.
- `bad_channels` lists the dataset's bad channels (1-based), always left out,
  and whether a run finds them for a dataset whose list was never set
  (`enabled`, the config's `Artifacts.ExcludeBadChannels`).
  `source` is `"suggested"` (by the noise-floor rule with the `low` / `high`
  band, `prepareBadChannels`), `"manual"` (typed on the Artifacts tab) or `""`
  (never set). `excluded` is what every step leaves out: `exclude_channels`
  plus the bad channels.
- `artifact_adjustments` lists the detected artifacts whose onset or offset
  was moved by hand (the GUI's Artifacts tab): the artifact as the detector
  found it, `[det0 det1)`, then the bounds used instead, `[t0 t1)`
  (`EphysDataset.ArtifactAdjustments`). A detection is matched by its bounds
  to a quarter of a sample; one the detector no longer finds is not applied.
  One adjustment is written as a flat `[det0, det1, t0, t1]`.
- `artifacts` says how many artifacts were found, how the steps treat them and
  which file holds their definitions. `file` is the artifact-interval file
  ([below](#artifact-cache), `<Name>_artifacts.json`, written only
  while `Artifacts.CacheIntervals` is on); `detected` and `detected_s` are the
  number and total length of the automatically detected artifacts in it, and
  `created` is when it was written (all three empty or null without the file:
  the intervals themselves live only there). `manual` and `adjusted` count
  `manual_artifacts` and `artifact_adjustments`. `handling` is the pipeline
  config as it stood when the manifest was written
  (`EphysPipelineConfig.artifactHandling`), `[]` until a config has been
  applied. `periods` is `"manual + automatic"` or `"manual only"` (the
  automatic ones apply to a step when detection is on and its
  `Artifacts.ApplyTo<Step>` is), `""` when the step leaves the periods alone.
  `treatment` is what the step does with them: the sorting `.bin` gets a line
  across the period plus Gaussian noise matched to each channel's own noise
  (`"noise fill"`, `noise_band_hz` and `noise_seed` from `Artifacts`) or zeros
  (`"zero fill"`); Spikes drops the events inside them (`"events rejected"`) or
  erases them before detection (`"erased"`); Signals erases them before
  deriving. The manifest is rewritten after each detection, so `detected`
  follows it; `applyManifest()` does not read this block.
- `processing` holds every detail of how each output on disk was made,
  where `artifacts.handling` gives the config as it stands. Each record is
  made by the output's writer as it writes it (`EphysDataset.Processing`):
  `artifacts` by `artifactIntervals` when it detects (or
  `EphysPipeline.artifactIntervalsFor` when it reads the detection from its
  cache), `bin` by `toBin` writing the dataset's `BinFile`, `sorting` by
  `runKilosort` / `runSpikeInterface` when they set the dataset's sort up
  (not in a dry run, nor in a `ResultsDir` of the caller's such as
  `sortSweep`'s), `signals` by `toMat`, `spikes` by `spikesToMat`,
  `behavior` by `behaviorToMat` and `nwb` by `exportNWB`; `[]`
  until that output is written. `created` is when it was written and
  `run_id` the pipeline run that wrote it (`""` for a writer called on its
  own; [Provenance](#provenance) has the run's whole config). `exists` says
  whether the file (`signals`: all of `files`; `sorting`: `results_dir`) is
  there now.
- Every writer stores its record with `EphysDataset.setProcessing`, which
  adds what the [lab database](database.md) needs, whether or not the
  database is used: `event_id` (the step's id, a uuid; a sort's is minted
  when it is launched), `created_at` and `started_at` (when the record was
  made and when the step started, `yyyy-MM-ddTHH:mm:ss.SSSSSS±hh:mm`;
  `started_at` `""` when the writer did not say), `performer` (`person_id`,
  `person_email` as set up in the Database window, `os_user`, `host`),
  `code_version` (the commit, with `-dirty` when the code had uncommitted
  changes) and `outputs`, one per file written: `{ "path", "bytes",
  "mtime" (to the millisecond, zoned), "artifact_id", "sha256" }`. `sha256`
  is `""` while the database is off here, and for a file too large to hash
  at once (its SHA-256 is then in the outbox's bundle). A file the step left
  as an earlier record had it keeps that record's `artifact_id`.
- `options` is every option the writer ran with, the defaults and the
  values it worked out included (`EphysDataset.optionsRecord`): toBin's
  scale, dtype, filter, detection and fill settings; settings.json, which
  carries every sorter parameter (with a SpikeInterface sorter's own
  `si_params.json` as `sorter_params`); deriveSignals' `importOptions` (the
  rates, bands, notch, reference choices, channels kept and interpolated,
  line names); detectSpikes' options with `Fs` and `EdgePadMs` resolved
  (`Threshold` `"NaN"` is the method's default; `threshold_input` is what it
  stood for); the NWB export's and the behavior file's options. Non-finite
  numbers are written `"Inf"` / `"-Inf"` / `"NaN"`, as a config file holds
  them (`"NaN"`: automatic; `"Inf"`: no limit). A value that is data rather
  than a setting (over 64 kB: an extract passed in, a units table, a
  pairing's per-trial columns) is a note of its class and size, such as
  `"<struct 1x1>"`.
- `<ref>` is the common reference applied: `{ "mode": "none" | "car" |
  "cmr", "channels": <compact list of the channels it was taken over> }`
  (a record made with the adaptive weighted CAR, since removed, says
  `"wcar"` and adds `"wcar": { "Order", "Alpha1k", "DriftPerSec",
  "HighpassHz", "Estimate", "Q", "QAuto" }`); the `signals` record adds `"signals": [...]`, the derived signals it was
  subtracted from. While [ICA](EphysDataset.md#ica-denoising) was on, `<ref>` also
  holds `"ica": { "enabled": true, "method", "key", "remove", "channels" }`: the
  model's key and the components taken out before both references (`remove` and
  `channels` compact lists), and `"taper_um"` while they were taken out with a
  [distance taper](EphysDataset.md#ica-denoising) (`ICA.TaperUm` above 0); it is absent while ICA is off. The `signals`
  record's own `ica` has the same fields plus `"signals": [...]`, the signals that
  took it, and is there only when one did. While the local reference was subtracted first
  (`Reference.Local`), `<ref>` also holds `"local": [ { "reference",
  "channels" }, ... ]` (as `local_reference.groups`), and `mode` is the
  common reference that followed it (`"none"` for the local reference alone).
  A sort sees the `.bin`'s reference (`bin_reference`), and
  Kilosort4's `do_CAR` or a SpikeInterface sorter's own only when the `.bin`
  has none (`own_reference`).
- The pipeline writes the manifest after each detection and each output it
  writes (and so do the generated scripts and the Trials tab's **Write
  behavior .mat**); a writer called on its own leaves that to its caller.
- `applyManifest()` restores `probe.file`, `exclude_channels`, `tags`,
  `reference_exclude`, `local_reference`, `ica`, `manual_artifacts`, `artifact_adjustments`, a `"manual"`
  `sorting.results_dir`, `behavior.file`, `behavior.pairing` and the
  `processing` records, the
  associations as recorded even while their file or folder is not there (the
  steps then report them missing rather than use something else).
  Detector and step settings are **not** stored here; they are
  in the pipeline config, and the `processing` records are never applied
  back. The header metadata is always read again from the
  recording. A scan then associates the one Epsych2 session file at the top
  of the recording folder when no behavior file is recorded
  (`associateFolderBehavior`; several such files: none, with a warning).
- `behavior.pairing` is `[]` until the trials have been paired;
  `auto_approved` is true when `Behavior.AutoApprove` approved the pairing
  (`autoApproveTrialPairing`) rather than a review. `drop_intervals` lists
  single trial-line intervals dropped from the middle of the list (a glitch
  pulse), numbered from 1 as in the line's intervals; `[]` for none.
  `fingerprint` names the session file, its trial count, start time and first
  computer timestamp, and the line's intervals: a pairing recorded for
  another session is not reused.
- Schema `/1` manifests (probe + exclusions only) are still read; `/2` is a
  superset. A manifest that is not valid JSON or has any other schema (a newer
  version's, say) is ignored with a warning and never overwritten:
  `writeManifest` leaves it for you to fix or delete
  (`EphysDataset:writeManifest:Kept`).

---

## Pipeline config JSON

Written by `EphysPipelineConfig.save` (GUI **File → Save config**). Default
folder for the GUI's dialogs: [`pipeline/pipeline_configs`](../pipeline/pipeline_configs),
which holds `H64LP_4x16.json` as a starting point.

```text
{
  "schema":      "ephys-pipeline-config",
  "version":     1,
  "name":        <string>,
  "description": <string>,
  "Project":   { "Root", "Recursive", "OutputRoot", "Selection", "Datasets", "NamePattern", "TokenColumns",
                 "SaveScript", "AutoTag", "NewDatasetTags" },
  "Acquisition": { "OpenEphys": { "Recordings", "RecordNode", "Stream" }, "TDT": { "Stream", "GainToMicrovolts" } },
  "Parallel":  { "Enabled", "MaxWorkers" },
  "Probe":     { "DefaultProbeFile", "WriteDefaultToManifest", "AutoAssign", "RuleSubjects", "RuleProbes" },
  "Reference": { "Mode", "BadLow", "BadHigh", "Local", "LocalAutoAssign", "LocalDefaultProbes", "LocalDefaultMaps" },
  "ICA":       { "Enabled", "Method", "Groups", "NumComponents", "FitHighpassHz", "FitLowpassHz", "FitSegmentSec", "FitSamples", "Tolerance", "MaxIterations", "KeepUnconverged",
                 "Device", "TaperUm", "Selection", "LineHz", "Suggest_Breadth", "Suggest_CarCorr", "Suggest_LineRatio", "Suggest_Kurtosis", "Suggest_ArtifactRatio" },
  "Behavior":  { "Enabled", "Search", "SearchDirs", "Match", "MaxStartOffsetMin", "Overwrite", "WriteFile",
                 "PairTrials", "AutoApprove", "TrialLine",
                 "DerivedEvents": [ { "Name", "Line", "Conditions", "Combine", "InDataset" }, ... ] },
  "Artifacts": { "Enabled", "Method", "Threshold", ... , "Fill", "NoiseBandHz", "NoiseSeed", "ApplyToSorting", "ApplyToSpikes", "ApplyToSignals", "CacheIntervals" },
  "Sorting":   { "Enabled", "PythonExe", "CondaEnv", "Execution", "MaxConcurrent", "Devices", "DryRun", "SkipExisting", "BinDir",
                 "BinFilter", "BinHighpassHz", "BinLowpassHz", "KS4": {...}, "KS4ExtraJSON" },
  "Signals":   { "Enabled", "OutputDir", "Suffix", ... , "BlankArtifacts", ... , "LabelField", "LineNames", "InvertedLines", ... ,
                 "ExcludeHandling" },
  "Spikes":    { "Enabled", ... , "ArtifactMode", "OutputDir", "Suffix", ... },
  "Export":    { "Enabled", "Formats", "Signals", "IncludeUnits", "UnitQuality", "IncludeEvents", "Groups", "NWB", "OutputDir", "Overwrite" },
  "Analysis":  { "Enabled", "ConfigFile", "Figures", "Report" },
  "Transfer":  { "Enabled", "Destination", "Method", "When", "IfExists", "Verify" },
  "AnalysisCopy": { "Enabled" }
}
```

The field lists are those of `EphysPipelineConfig.defaults(section)`
([EphysPipeline.md](EphysPipeline.md#sections)). `Inf` / `NaN` are written as
the strings `"Inf"` / `"NaN"` and read back as numbers; empty lists as `[]`.
`KS4` holds one **typed** value per Kilosort4 parameter; nullable parameters
left blank are `[]` and are omitted from the settings sent to Kilosort4.
Loading a file with another `schema` / `version` fails
(`EphysPipelineConfig:BadSchema`); unknown fields are dropped and listed in
`LoadWarnings`. A config that still ticks a retired Export format (`chronux`,
`fieldtrip`, `kcsd`, `epochs`) loads with it dropped and a `LoadWarnings` entry,
and the Export step is off when no format is left; the settings only those
formats used are dropped without a word.

<!-- wiki: Every section and field: [Pipeline configs](Pipeline-Configs#every-section-and-field). -->

---

## Artifact cache

Path: `<outputFolder>/<Name>_artifacts.json`. Written by
`EphysPipeline.artifactIntervalsFor` when `Artifacts.CacheIntervals` is on
and automatic detection runs (`Artifacts.Enabled`); with manual periods only,
nothing is written.

```text
{ "schema": "ephys-artifacts/3", "dataset": <Name>, "fingerprint": <string>,
  "intervals": [[t0, t1], ...], "nIntervals": <n>, "created": <timestamp>,
  "summary": { "method", "threshold", "rmsWindowMs", "mergeGapMs", "minChannels", "padMs",
               "fs", "nSamples", "durationSec", "nChan", "channelNames", "channelCounts",
               "channelPct", "nBlanked", "fraction", "pctDuration", "files" } }
```

`summary` is what the detection found, as `EphysDataset.analyzeArtifacts`
reports it, without the intervals: the settings it ran with, the size of the
recording, the samples each channel exceeded its threshold
(`channelCounts`, `channelPct`) and the samples the intervals cover
(`nBlanked`). The Artifacts tab shows it in place of a preview
([A kept detection](EphysPipelineApp.md#artifacts)); `null` where a value is
`NaN`. A cache written before the summary was kept has none: a run still uses
it, and the Artifacts tab detects again. Writing it does not change the
schema, since the fingerprint does not depend on it.

`intervals` are the automatic detection alone, in recording-relative seconds,
half-open on the 0-based sample clock: a period `[t0, t1)` covers samples
`round(t0*fs)` to `round(t1*fs) - 1`, the samples `toBin` erases in the `.bin`.
The manual periods are not stored here: they are merged in when the cache is
read. `fingerprint` is `jsonencode` of the schema, the detector settings (the
dataset's `ArtifactConfig`, its reference fields from the config's `Reference`
section included; the fill fields left out), the channels of the common reference, `ExcludeChannels`
and the recording files, and, while `ICA.Enabled` is on and components are taken out, the ICA model's key and those
components; a cache whose fingerprint differs from the current
settings (including one written under an earlier schema) is recomputed.
`EphysPipeline.cachedDetection` compares the same fingerprint without
detecting (the Visualize tab says whether the last run's periods are those the
current settings find; the Artifacts tab shows a matching detection without
reading the recording). The precompute after a copy (`SessionPrecompute`)
writes this file whatever `Artifacts.Enabled` and `CacheIntervals` say, with
detection on, as a run with detection on writes it.

---

## Favorites (`<Name>_favorites.json`)

Path: `<outputFolder>/<Name>_favorites.json`, beside the dataset's outputs, so
it moves with them. Written by `DatasetFavorites` (the analysis app's star
toggles: [Favorites](EphysFigGenApp.md#favorites)) through `writeJsonFile`
each time a star changes, and deleted when the last star is unset. No file
means no star.

```json
{
  "schema": "ephys-favorites/1",
  "dataset": "subj1_day1",
  "starred": true,
  "channels": [3, 17],
  "units": [
    { "sort": "kilosort4", "spikeTimesBytes": 1048576, "ids": [0, 12, 40] }
  ],
  "updated": "2026-10-20T14:03:11"
}
```

| Field | Contents |
| --- | --- |
| `schema` | `"ephys-favorites/1"`; a file of another schema, or one that is not JSON, is not read (no stars; `DatasetFavorites.Problem` says why) and is never written over |
| `dataset` | the dataset name (informative: the file is found by its name) |
| `starred` | the dataset itself is starred |
| `channels` | the starred recording channels, 1-based, ascending. A detection channel is starred as its channel |
| `units` | one entry per sort that has starred units: `sort`, the sorting (phy) folder relative to the output folder (`/`-separated; its full path when it is elsewhere), `spikeTimesBytes`, the size of its `spike_times.npy` (`null` when it has none), and `ids`, the starred cluster ids ascending. Only the entry whose `sort` (any case) and `spikeTimesBytes` are the sort in use now counts; the others are kept, so a sort that comes back brings its stars back |
| `updated` | when it was written, `yyyy-MM-ddTHH:mm:ss` local time |

---

## Notes (`<Name>_notes.json`)

Path: `<outputFolder>/<Name>_notes.json`, beside the dataset's outputs and its
[stars](#favorites-name_favoritesjson), so it moves with them. Written by
`DatasetNotes` (the analysis app's notepad:
[Notes](EphysFigGenApp.md#notes); the dataset's own note also the pipeline
app's Notes panel, [Dataset notes](EphysPipelineApp.md#dataset-notes))
through `writeJsonFile` each time a note
changes, and deleted when the last note is emptied. No file means no note.
These are not phy's notes: the "notes" label in `cluster_notes.tsv` (the
pipeline app's Review tab) is another file.

```json
{
  "schema": "ephys-notes/1",
  "dataset": "subj1_day1",
  "note": { "text": "good session\nreward line flaky after trial 200", "updated": "2026-10-21T10:02:11" },
  "channels": [
    { "id": 17, "text": "noisy after 20 min", "updated": "2026-10-21T10:05:40" }
  ],
  "units": [
    { "sort": "kilosort4", "spikeTimesBytes": 1048576,
      "notes": [ { "id": 12, "text": "bursty; drifts down", "updated": "2026-10-21T10:07:02" } ] }
  ],
  "updated": "2026-10-21T10:07:02"
}
```

| Field | Contents |
| --- | --- |
| `schema` | `"ephys-notes/1"`; a file of another schema, or one that is not JSON, is not read (no notes; `DatasetNotes.Problem` says why) and is never written over |
| `dataset` | the dataset name (informative: the file is found by its name) |
| `note` | the dataset's own note: `text` and `updated`; absent when it has none |
| `channels` | one note per recording channel, 1-based `id` ascending, with `text` and `updated`. A detection channel's note is its channel's |
| `units` | one entry per sort that has unit notes: `sort` and `spikeTimesBytes` as in the favorites file (the sorting folder relative to the output folder, and the size of its `spike_times.npy`, `null` when it has none), and `notes`, one per cluster `id` ascending with `text` and `updated`. Only the entry of the sort in use now counts for the units; the others are kept, so a sort that comes back brings its notes back |
| `text` | the note, any length; line breaks are `\n`, the ends trimmed |
| `updated` | when the note (or, at the top, the file) was written, `yyyy-MM-ddTHH:mm:ss` local time |

---

## Events cache (`<Name>_events.mat`)

Path: `<outputFolder>/<Name>_events.mat`. Written by
`EphysDataset.digitalEvents` (the Trials tab's **Load** and **Prefetch
ticked**, trial pairing, the Visualize tab's **Read events**) with a plain
`save`, since reading the digital inputs can mean reading the whole
recording. One variable, `digitalEvents`:

| Field | Contents |
| --- | --- |
| `events` | one field per line, keyed by the line's **native** name: `[k x 2]` `[t_on t_off]` seconds (`t = row/Fs`) of its **high** runs, as recorded (the polarity is applied later). Both ends are high rows: `t_on` the first, `t_off` the last, so a pulse of *n* rows lasts *n*/`Fs` |
| `Fs`, `nSamples` | the recording's rate and length |
| `digInNames`, `digInNativeNames` | the lines' names and native names |
| `fingerprint` | the reader, the recording files with their modified times, the sample count it was read from, and the reader's `eventFingerprint`: the event-decoding version, the options that choose the events (Open Ephys), and a split Intan recording's `digitalin.dat` / `board-*.dat` files with their sizes and times |

The cache is used while its fingerprint matches, so a recording written again
is read again. The lines are named (`LabelField`, `LineNames`) after loading,
so renaming a line never reads the recording again. Delete the file, or call
`digitalEvents(Refresh=true)`, to read it again anyway.

---

## ICA model (`<Name>_ica.mat`)

Path: `<outputFolder>/<Name>_ica.mat`. Written by `EphysDataset.prepareICA` with
a plain `save` when `ArtifactConfig.ICA.Enabled` is on and the model has been
fitted. Six variables: `icaState`, the full state described below, and, beside it,
`fingerprint`, `key`, `nComponents`, `converged` and `maxIterations` (the
iteration limit the fit ran under), which `icaProblems` reads without loading
the model (a file written before the last two holds a fit that converged). It is a record, not only a cache: the component
numbers in the manifest's [`ica` block](#dataset-manifest) are the model's, so
keep the file with the manifest. The fields are those of `icaFit`'s model plus
what `prepareICA` adds:

| Field | Contents |
| --- | --- |
| `schema` | `1` |
| `method`, `options` | `"picard"` or `"rica"`; the options as run: `Method`, `NumComponents`, `SegmentSamples`, `LineHz`, `MaxIterations`, `Tolerance`, `Device` (`"cpu"` or `"gpu"`: where the fit ran; models fitted before the option have none, and ran on the CPU), `RankTolerance`, `nExcluded` (rows left out of the fit) and `Solver` (the solver's settings: for Picard `function`, `mode`, `whiten`, `w_init`, `maxiter`, `tol`) |
| `Fs`, `nSamples`, `nChannels` | the sample rate, the rows the fit used (those not in a manual artifact period) and the channels fitted |
| `nComponents`, `rank` | the components kept, and the numerical rank of the sample (the directions above it were fitted) |
| `mean` | `[1 x nChannels]`, the fit rows' mean (subtracted by the fit, not by a read) |
| `U`, `A` | the unmixing matrix `[nComponents x nChannels]` and the mixing matrix `[nChannels x nComponents]`, `A = pinv(U)`; components ordered by `measures.varShare`, largest first |
| `converged`, `iterations`, `convergence` | `true`, or `false` for a fit kept though it did not converge (`ICA.KeepUnconverged` on; with it off such a fit is an error and is never saved); the iterations (`NaN` for Picard, which does not report them); `criterion`, `value` and `threshold` of the test applied, and `message`, why the fit did not converge (`""` when it did; a model fitted before the field has none) |
| `measures` | one `[nComponents x 1]` column each: `varShare`, `breadth`, `kurtosis`, `lineRatio`, `carCorr`, `artifactRatio`, `spikeBand` (a model fitted before `spikeBand` was added lacks it until it is fitted again) ([definitions](EphysDataset.md#the-measures-and-the-suggestion)) |
| `channelShare` | `[nChannels x nComponents]`: the share of each channel's variance each component carries |
| `groups`, `channelGroup`, `group`, `groupFits` | only for a model fitted shank by shank (`ICA.Groups` `"shank"`, more than one shank): the shank numbers (`[1 x nGroups]`, ascending; `NaN` last for the channels off the probe), each channel's and each component's shank as an index into `groups`, and each shank's fit (`label`, `channels`, `rank`, `nComponents`, `converged`, `convergence`, `iterations`, `solver`, `rankTolerance`). `U` and `A` are then 0 off each component's shank, and `options` adds `Groups` (each channel's shank) with `RankTolerance` one per shank |
| `key` | a hash (16 hexadecimal digits) of the fingerprint, how the model was made (`"fit"` or `"given"`), the channels fitted and the unmixing matrix `U`: what names the model itself. The manifest's `ica.model` is this |
| `fingerprint`, `inputs` | what the model depends on, as JSON text: the reader, the recording files, sample count, rate and channel count, the channels fitted, and `Method`, `NumComponents`, `FitHighpassHz`, `FitSegmentSec`, `FitSamples` and `Tolerance` (only when it is not `NaN`), `Groups` with the probe's path (`probe`) only while it is `"shank"`, and `FitLowpassHz` only while it is not 0; the fingerprint adds the files' modified times (and, by shank, each channel's shank, `shanks`), and `inputs` is the part without them |
| `channels` | the 1-based recording channels fitted: the columns of `U`, the rows of `A` |
| `fit` | the fit sample: `segments`, `segmentSamples`, `samplesWanted` (rows asked for), `starts` (each segment's first sample, 0-based), `excludedIntervals` (`[k x 2]` seconds: the manual periods in the sample, left out of the fit), `highpassHz` and `lowpassHz` (the sample's filter, Hz; 0 = none; a model fitted before the low-pass existed has no `lowpassHz`) |
| `seconds`, `created` | how long the fit took, and when |

For a dataset whose components were chosen by hand, the model is locked: its
`key` (the manifest's `ica.model`) alone decides, and the file is reused
whatever its fingerprint, until **Fit again** in the ICA components window
([EphysDataset](EphysDataset.md#the-model-file)). For every other dataset, the
fingerprint alone decides whether the file is reused without a fit. Another
method or fit option, other channels fitted, or a recording written again fit
again. The manual artifact periods, `TaperUm`, `Selection`, `LineHz` and the suggestion
rules are not in the fingerprint: changing them keeps the model. Nor are
`MaxIterations` and `KeepUnconverged`, but a model whose `converged` is `false`
is reused only while `KeepUnconverged` is on and `MaxIterations` is the limit it
ran under; otherwise it is fitted again. A model fitted
again (the file deleted, `prepareICA(Refresh=true)`, another machine or MATLAB
release) keeps its `key`, and the choice made on it, only if it reproduces `U`;
any other has another `key` and the choice made on the old one is voided. A model given to `prepareICA`
(`Model=`) is saved the same way, with `method` `"given"` and a `fit` of zero segments.

### A model kept with a choice by hand (`<Name>_ica_<key>.mat`)

Path: `<outputFolder>/<Name>_ica_<key>.mat`, `<key>` the old model's `key`.
Before `<Name>_ica.mat` is written over by another model (only **Fit again**, or
a model given, can do that to a model chosen on by hand) while components were
chosen by hand on the model it holds (the manifest's `ica.source` `"manual"` and
`ica.model` its `key`), `prepareICA` copies it here, so the model those
component numbers name survives the refit. It holds the variables of
`<Name>_ica.mat` and one more, `choice`:

| Field | Contents |
| --- | --- |
| `remove` | the components chosen (`ICARemove`) |
| `source` | `"manual"` |
| `model` | the key the choice was made on, this file's model |
| `replacedBy` | the key of the model written to `<Name>_ica.mat` in its place |
| `kept` | when the copy was made |

`prepareICA` reads it back while the manifest's `ica.model` names its key and
`<Name>_ica.mat` holds another model, so putting the `choice` back in the
manifest (`ica.remove`, `ica.source`, `ica.model`) restores both. A suggested
choice is not kept this way.

---

## Signal envelope (`<Name>_envelope_<what>.dat`)

Path: `<outputFolder>/<Name>_envelope_<what>.dat`, one file per signal the
Visualize tab shows: `<what>` is `recording` (as stored), `recording_car` /
`recording_cmr` (with the dataset's common reference, as every
step reads it), with `_ln` right after `recording` (`recording_ln`,
`recording_ln_ica_car`) while the read removes the
[line noise](EphysDataset.md#line-noise-removelinenoise), `_ica` next (`recording_ica`, `recording_ica_car`)
while the read takes out, or will take out, [ICA components](EphysDataset.md#ica-denoising), and
`_local` next (`recording_ica_local_car`) while it takes the local reference,
`bin` (the Sorting `.bin`), or `LFP` / `MUA` / `SPIKE` / `AUX` / `CSD`. A bare `.bin`
or extract file without a dataset gets `<stem>_envelope_<what>.dat` beside it.
Written by `EphysTraceEnvelope` (built in the background the first time the tab
shows the signal; `recording` also the first time the Artifacts tab shows the
dataset, for the strip under its plot); only those two tabs read it, and
deleting it costs only the time to build it again.

It holds, per channel, the min and max of every block of samples at several
block sizes ("levels"), so a view of any width is drawn from a few thousand
blocks. Little-endian throughout:

```text
bytes 0-7     "EPHYSENV"
bytes 8-15    uint64 H: the length of the header
bytes 16..    H bytes of UTF-8 JSON:
  { "schema": "ephys-envelope/1", "fingerprint": <string>,
    "source": { "kind", "name", "file", "dataset", "reference", "units" },
    "fs", "nSamples", "nChannels", "channelNames": [...],
    "factor": 4, "blocks": [B1, B2, ...], "nBlocks": [n1, n2, ...],
    "dtype": "single", "layout": <text>, "created": <timestamp> }
then          level 1 (n1 blocks), level 2 (n2 blocks), ...: per block
              nChannels float32 minima, then nChannels float32 maxima
```

Block k (0-based) of a level of B samples holds rows `k*B` to `k*B + B - 1`
(0-based) of every channel, the last block what is left; the viewer draws it at
its first sample, `k*B/fs` s. `blocks(1)` is a power of two picked from the
signal's length and channel count, and each further level is 4 times coarser,
down to the first of at most 4096 blocks (`EphysTraceEnvelope.blockSizes`).
The values are those `EphysTraceSource.read` returns (microvolts, volts for
AUX): the reference, and in the `.bin` the filled artifact periods, are those
of the full-rate view. `fingerprint` is `jsonencode` of the schema, the
signal's stamp (`EphysTraceSource.stamp`: the files read with their sizes and
modified times, rows, channels, rate, the reference and the channels it is
taken over, the ICA choice while components are, or will be, taken out (a hash of the model's key and the components, with the choice's source, the ICA options that decide the model, as its fingerprint takes them, the distance taper while `TaperUm` is above 0, and the channels fitted; while the first read is still to suggest the components, also `LineHz` and the `Suggest_*` rules. Not `MaxIterations`, `KeepUnconverged`, `Device`, `Selection`, or once a choice is made `LineHz` and the rules: changing them keeps the model and the choice, and so the envelope; a model kept though it did not converge is fitted again when the first two change, and its new key then changes the envelope's), the line noise's options while it is removed, the reader options that pick or scale the samples while they are not the defaults (`TDT.Stream`, `TDT.GainToMicrovolts`, `OpenEphys.RecordNode`, `OpenEphys.Stream`), the `.bin`'s
type / scale / offset) and the block sizes; a file
whose fingerprint differs, or that is not whole, is never read, and a new one
is built in its place. A build writes `<file>.<token>.partial` and renames it
when the last block is in; a partial file an hour old (a build MATLAB left) is
deleted by the next build of that file.

`<what>` is also `components`: `<Name>_envelope_components.dat`, the ICA
components' activity, which the Artifacts tab draws as the lines of its strip
that show where ICA is active. It has the same layout, with these differences.
Its channels are the model's components, named `IC1` to `ICn` (in the model's
order, as the `measures` rows). Its values are microvolts: component k's
contribution to the fitted channels as its RMS across them, signed, from the
recording as stored (`EphysTraceSource.components(ds, st)`; `EphysTraceEnvelope(src)`
builds it). It has one level of about 16,384 blocks, instead of levels 4 times
coarser than each other, since only the strip reads it. Its fingerprint holds
the ICA model's key, so a model fitted again (**Fit again**, new ICA settings
or channels) is not read from the old file; a new one is built in its place.
`EphysTraceSource.forDataset` does not list it, as it is not a signal to view.
It is a few MB, built in the background while the Artifacts tab shows (or by the
app's precompute after a copy, when the model is there).

The files are display caches, so Clean up removes them (`planLocalCleanup`
kind `"envelope"`, ticked by default on the app's Clean up tab, Category
`envelope` in the clean-up record), each found by its name in the dataset's
output folder. A partial file goes with them only once it is an hour old, as
above: a newer one may be being written. An envelope the Visualize tab shows
whose file is removed is noticed within a second (`isReady`) and built again
when the tab next draws.

---

## Kilosort4 probe JSON

Stored in [`pipeline/probes`](../pipeline/probes/README.md) by default. This is
the shape `kilosort.io.load_probe` accepts (checked against Kilosort 4.1.7):

```json
{
  "notes":   "optional free text",
  "chanMap": [0, 1, 2, 3],
  "xc":      [0, 0, 0, 0],
  "yc":      [0, 20, 40, 60],
  "kcoords": [0, 0, 0, 0],
  "n_chan":  4
}
```

- `chanMap`: **0-based** channel per site, integers. A map that runs from 1
  to the channel count (`1..64` for 64 channels) was counted from 1 and is
  reported as a problem: subtract 1 from every value. Throughout the MATLAB code (sorting,
  `readPhyUnits`, `channelLayout` and the analysis probe maps), the 1-based
  `.bin` channel of a site is `chanMap + 1`; sites are not matched to
  channels by hardware number (see
  [python-drivers.md](python-drivers.md#channel-numbering-caveat)).
- `xc`, `yc`: site positions in µm.
- `kcoords`: shank per site, **required**. Kilosort4 places its templates per
  `kcoords` value and has no default for a JSON probe (it stops with a
  `KeyError`); all zeros on a single shank. The readers (`channelLayout`,
  `DatasetTracker.probeMeta`, the analysis probe maps) still draw a map
  without it, as one shank.
- `n_chan`: total channels, a positive integer, required by Kilosort4. Every
  channel-count check in the code uses `max(n_chan, numel(chanMap))`. An
  `n_chan` smaller than the map length is treated as wrong.
- `notes`: optional text. The GUI Probe tab edits it in place with a minimal textual
  replacement, so the rest of the file's formatting is preserved.
- **No other list.** Kilosort4 turns every JSON array in the file into one
  value per site and then requires equal lengths, so a list of site names,
  say, stops the probe loading. Other text, a number or a nested object is
  left alone.
- Every site array is a JSON list, even for one site. MATLAB's `jsonencode`
  writes a one-element array as a bare number, which Kilosort4 rejects, so
  probe maps are written through [`writeProbeMap`](../pipeline/writeProbeMap.m)
  (`makeSyntheticProbe`, the designer's Save, the derived `_excluded` probe).

[`probeMapProblems`](../pipeline/probeMapProblems.m) checks all of this on a
file or a decoded struct and returns one line per problem, none when
Kilosort4 reads the probe. `runKilosort` refuses a probe with problems before
writing the `.bin` (`EphysDataset:runKilosort:BadProbe`), `writeProbeMap`
refuses to write one (`writeProbeMap:BadProbe`), and the Probe tab and
`DatasetTracker.probeMeta` report them.

---

## Kilosort4 probe parameters (`<probe>.ks4.json`)

Path: next to the probe map, `<folder>/<probe>.ks4.json` for
`<folder>/<probe>.json` (`EphysPipelineConfig.ks4ParamsFile`). Written by
`EphysPipelineConfig.writeKS4Params`, or by the app when **Optimize for probe**
generates it from the current parameters or from the probe layout. Read by
`EphysPipelineConfig.ks4ForProbe` (Sorting → Optimize for probe).

```json
{
  "schema":      "ephys-ks4-params/1",
  "probe":       "H64LP_4x16lin_probemap.json",
  "description": "Good defaults derived from the probe layout by EphysPipelineConfig.ks4ProbeDefaults. ...",
  "KS4": {
    "nblocks": 0, "dmin": 10, "dminx": 17.32, "nearest_chans": 10,
    "nearest_templates": 58, "min_template_size": 15, "x_centers": 4
  },
  "reasons": {
    "nblocks": "64 sites, at most 64: drift estimates are unreliable, so no drift correction",
    "...": "..."
  }
}
```

- `schema`: required; any other value is refused (`EphysPipelineConfig:BadParams`).
- `KS4`: the parameters to set, named as in `kilosortParamSpec` (any subset,
  at least one). Values are read as in a config file: `[]` or `null` is blank
  (Kilosort's own default) and `"Inf"` is `Inf`. An unknown name is refused.
  Parameters the file does not list keep their current values.
- `probe`, `description`, `reasons`: optional and informational. `reasons`
  holds one text per parameter, shown next to its value when the file is
  loaded. Other fields are ignored.
- Generated files hold `EphysPipelineConfig.KS4ProbeParams` (`nblocks`, `dmin`,
  `dminx`, `nearest_chans`, `nearest_templates`, `min_template_size`,
  `x_centers`).
- The Probe tab does not list `*.ks4.json` files (or `*.chanmap.json`
  sidecars) as probes.

---

## Channel-map sidecar (`<probe>.chanmap.json`)

Path: next to the probe map, `<folder>/<probe>.chanmap.json` for
`<folder>/<probe>.json` (`ChannelMap.sidecarFile`;
`EphysPipelineConfig.ChanMapSidecarSuffix`). Written with the probe map by
`ChannelMap.exportKS4` (**Export Kilosort4 probe .json...** in
[`ChannelMapperApp`](ChannelMapperApp.md)). Read by
`ChannelMapperApp.loadMapping`, which reopens the chain. The pipeline does not
read it.

```json
{
  "schema":    "ephys-channel-map/1",
  "probeFile": "A1x32-6mm-50-177_H32_RHD2132-32ch.json",
  "mapping":   { "...": "a saved mapping, as in pipeline/hardware/mappings" },
  "result": {
    "site":            [1, 2, "..."],
    "hardwareChannel": [16, 17, "..."],
    "recordingRow0":   [16, 17, "..."],
    "flag":            ["", "", "..."]
  },
  "trust":   "verified",
  "written": "2026-09-26T16:40:12",
  "app":     "ChannelMapperApp 0.1.0 (commit ... on main, ...)"
}
```

- `mapping`: the chain: probe design, package, headstages with their channel
  offsets, mates and orientations, and how the rows were chosen (see
  [Hardware bank](#hardware-bank-pipelinehardware)).
- `result`: one entry per site of the design. `recordingRow0` is the 0-based
  recording row (the probe map's `chanMap` for the sites it kept); `null` and
  a `flag` (`GND`, `REF`, `NC`, `unmated`, `not recorded` ...) for a site that
  reaches no recorded channel.
- `trust`: `verified`, `rule-derived` or `unverified` (see
  [ChannelMapperApp](ChannelMapperApp.md#workflow)).
- It never holds a top-level `chanMap`, `xc` or `yc`, so the dataset
  inventory (`DatasetTracker.classifyJson`) does not take it for a probe. The
  Probe tab does not list it, and **Import probe...**
  copies it along with its probe.

## Hardware bank (`pipeline/hardware`)

Path: `pipeline/hardware` (`HardwareBank.defaultFolder`), or any folder with
the same layout (the channel mapper's **Browse...**). One JSON file per entry,
`<kind folder>/<manufacturer>/<name>.json` (connectors and mappings have no
manufacturer folder). Read by `HardwareBank`, written by
`HardwareBank.saveEntry` (the channel mapper's editor and **Save mapping**).

Every file has `"schema": "ephys-hardware/1"`, a `kind` that matches its
folder (`connector`, `headstage`, `package`, `probe`, `mapping`; `adaptor`
is reserved), `manufacturer`, `name`, `channels`, `notes` and `source`.

- `connector`: `family`, `rows`, `cols`, `guides` (`[row, column]` of each
  guide post), `oneWay`, `pitchMm`.
- `headstage` / `package`: `faces`, each with an `id`, a `connector`, a
  `gender` (female headstage, male package) and `rows`. Each row is a line of
  text written as the vendor draws the connector looking into it, with the
  guide posts: `"GUIDE REF1 18 27 ... GND GUIDE"`.
  - A package's cells are site numbers, exactly `1..channels`. A headstage's
    cells are 0-based hardware channels.
  - A headstage adds `channelLabel` (`in%d`) and `hardwareChannels` (the first
    and last).
  - A package adds `verifiedHeadstages`, the headstages its chain has been
    checked against.
- `probe`: `shanks`, `sites` (the vendor's 1-based numbers), `x`, `y` (µm,
  y from the tip up), `shank` (from 1), `defaultPackage`, `template`,
  `pitchUm`, `geometrySource`.
- `mapping`: `probe`, `package`, `adaptors`, `headstages` (`id`,
  `channelOffset`), `mates` (`from` `package:<face>`, `to`
  `headstage[<i>]:<face>`, `orientation` `reference` or `rotated`), `rows`
  (`mode` `in-order`, `dataset` or `custom`, `channelNumbers`, `dataset`),
  `kcoords` (empty: each site's Kilosort4 group is its shank; else one whole
  number from 0 per site of the design, in its site order), `result`,
  `problems`, `trust`.

Every list is a JSON list, even with one element. The cell tokens, the
mating rule and full examples are in
[pipeline/hardware/README.md](../pipeline/hardware/README.md).

---

## `.bin` JSON sidecar

Path: `<outputFolder>/<Name>.json` (`<Name>_ks4.json` beside a
`<Name>_ks4.bin`), next to the `.bin`. Written by
`EphysDataset.toBin` (`WriteMeta=true`). Kilosort4 does not read it.
`runKilosort` reads `n_chan_bin` / `fs` (and, for a `.bin` it did not write,
`scale`) from it, and `DatasetTracker` reads
`n_chan_bin`, `fs`, `n_samples` and `source_folder`; the clean-up keeps a
`.bin` whose `source_folder` is another recording's.

| Field | Meaning |
| --- | --- |
| `n_chan_bin`, `fs`, `dtype`, `n_samples`, `byte_order`, `scale`, `offset` | what was written |
| `scale_source` | where `scale` came from: `set: ...` (given), `native: ...` (the recording's own resolution, nothing quantised again) or `default: <why>` (`EphysDataset.binScale`) |
| `bin_file`, `source_folder` | paths |
| `manual_artifacts` | `[k x 2]` seconds (the `ManualArtifacts` in effect) |
| `n_manual_blanked` | samples erased by manual periods |
| `artifact_fill` | `"noise"` or `"zero"`: what replaced the artifact samples |
| `noise_fill` | `bandHz`, `seed`, `sigma` (per channel, the SD of the fill's noise) and `center` (per channel, the level of a period with no clean sample on either side); `[]` for a zero fill |
| `auto_artifacts` | `enabled`, `method`, `threshold`, `rmsWindowMs`, `mergeGapMs`, `minChannels`, `padMs`, `nBlanked`, `fraction`, `pctDuration`, `nIntervals`, `channelCounts` |
| `reference` | `mode` (`"none"`, `"car"` or `"cmr"`) and `channels`, the 1-based channels the common reference was taken over (`[]` for none); a `.bin` written with the adaptive weighted CAR, since removed, says `"wcar"` and adds `wcar`: `Order`, `Alpha1k`, `DriftPerSec`, `HighpassHz`, `Estimate`, `Q` and `QAuto`. `runKilosort` reads `mode` and, for any but `"none"`, sets Kilosort4's `do_CAR = false` (`runSpikeInterface` passes it on as `reference`, and `run_si.py` keeps the sorter's own common reference out). While `ICA.Enabled` is on, also `ica`, the projection taken out at its place in the order of the denoising steps (before the references, by default), whose samples the `.bin` holds: `enabled`, `method`, `key`, `remove` (the component numbers), `source`, `channels` (the 1-based channels fitted), `UR` and `AR` (the removed components' rows of `U` and columns of `A`, so the file alone rebuilds the projection: a fitted channel's value is `x - (x(channels) * UR') * AR(row, :)'`), `options` (the ICA options) and `varianceRemoved` (per fitted channel, the share of the fit sample's variance the removed components carry). While `LineNoise.Enabled` is on, also `lineNoise`, its options (the `.bin` holds the recording with the line noise removed); while the denoising steps that act are not in their default order, also `order`, such as `"Reference>ICA>LineNoise"` ([The order of the denoising steps](EphysDataset.md#the-order-of-the-denoising-steps)). Kilosort4's `do_CAR` depends on `mode` alone |
| `filter` | the write filter in words, `"none"` for the broadband recording: for the sorting `.bin`, by default `"bandpass 300-6000 Hz, order 4, overlap <n> samples (look-ahead at the chunk ends)"` (`Sorting.BinFilter`) |
| `fingerprint` | a hash of the recording's files and sizes, the chunks, channel order, dtype, scale, offset, write filter, the periods erased (listed, automatic settings, fill, noise band and seed) and the common reference, with the ICA model's key and the components removed while ICA is on, the line noise's options while it is on and the order of the denoising steps when it is not the default: `toBin(Reuse=true)`, which `runKilosort` sets, keeps a `.bin` whose sidecar has the fingerprint of the call. Never reused when the fill's noise seed is `NaN` |
| `created` | timestamp |
| `provenance` | the code and config that wrote it ([Provenance](#provenance), as JSON) |

`toBin` deletes the sidecar of the `.bin` that is there before it writes the new one,
writes the `.bin` as `<Name>.bin.partial`, checks its size, renames it to
`<Name>.bin` and writes the sidecar last, so a sidecar always belongs to the
`.bin` beside it. `matrixToBin` delegates to [`matrix2kilosort`](../pipeline/matrix2kilosort.m), which
writes its own sidecar. See that function's help for its fields.

---

## `settings.json`

Path: `<ResultsDir>/settings.json` (a dry run's: `<ResultsDir>/dryrun/settings.json`,
which still names `ResultsDir` as `results_dir`). A SpikeInterface sorter's
run (`runSpikeInterface`) has `sorter`, `n_chan_bin`, `fs`, `data_dtype`,
`filename`, `probe`, `results_dir`, `sorter_params` (`"si_params.json"`, the
parameters as edited, beside it), `reference` (`"none"` / `"car"` /
`"cmr"`: what the `.bin` carries; an older `.bin`'s `"wcar"` is passed on as it is), `quality` (the good-unit criteria, `NaN`
as `"NaN"`), `n_jobs`, `bin_scale` and `provenance`; `run_si.py` adds
`nt0min` once it has written the templates
([`run_si.py`](python-drivers.md#run_sipy)). Kilosort4's fields: `n_chan_bin`, `fs`, `data_dtype`
(from `ds.Dtype`), `filename` (the `.bin`), `probe` (original or
`_excluded.json` / `_spaced.json` probe), `results_dir`, `bin_scale` (the `.bin`'s units per
µV, for `readPhyUnits`; `run_ks4.py` does not pass it to Kilosort4), with
[shank spacing](EphysDataset.md#shank-spacing) `shank_spacing` (µm) and
`true_probe` (the unspaced probe, whose positions `run_ks4.py` writes back
into the output), `provenance` (the code and config that wrote the run,
[Provenance](#provenance); `run_ks4.py` leaves it alone), plus any
`ExtraSettings` fields. Paths use forward slashes. A `torch_device` field picks the GPU; the `--device`
argument a run gets from `Sorting.Devices` overrides it (the device a run
used is in `ks4_run.log` and the manifest's `launchSorting` entry, not
here).

## `ks4_status.json`

Path: in the run folder. Written by the Python driver when it finishes.
A SpikeInterface sorter's run (`run_si.py`) writes `si_status.json` instead,
the same in every other way, with `num_good` (the units labeled `good`) and
`sorter` added.

| Success | Failure |
| --- | --- |
| `{"state":"done","num_units":N,"dropped_params":[...]}` | `{"state":"error","message":"...","traceback":"..."}` |

A run stopped from MATLAB (`EphysDataset.stopSortRun`, the app's **Stop
runs...**) gets `{"state":"canceled","message":"stopped by the user"}`,
written by MATLAB before it ends the run's processes, so a monitor that polls
while they are ended never sees a run that exited without a status.

`EphysDataset.launchSorting` deletes a stale status file before launching.
The GUI's background monitor polls this file every 3 s.

## `ks4_exit.txt`

Path: next to `ks4_status.json` (`si_status.json`). An empty file that the background launcher
(on Windows `ks4_launch.cmd`, or `si_launch.cmd`, in the run folder) writes once the Python process has
exited, however it ended; `launchSorting` writes it when the launch itself
fails. A run with this
file but no status file failed before the driver could report (a missing
Python or conda env, a crash). `EphysDataset.sortRunState(statusFile)`
reads the two together and returns `"running"`, `"done"`, `"error"` or
`"canceled"`, so such a run frees its slot instead of looking "running" for
ever. `stopSortRun` writes it too. Its name is `EphysDataset.SortExitMarker`.
Deleted before each launch.

## Kilosort4 / phy output

Read by `EphysDataset.readPhyUnits` (the one reader used by the Review tab,
`spikesToMat`, `ChronuxDataset.spikes` and the NWB exporter) from the folder
that holds `params.py`:

- Required: `spike_times.npy`, `spike_clusters.npy`.
- Optional: `amplitudes.npy`, `templates.npy`, `spike_templates.npy`,
  `channel_map.npy`, `channel_shanks.npy`, `channel_positions.npy`,
  `whitening_mat_inv.npy` (its transpose unwhitens the templates),
  `cluster_group.tsv` (preferred) else `cluster_KSLabel.tsv`, else
  `cluster_SILabel.tsv`, `cluster_Amplitude.tsv`, `cluster_ContamPct.tsv`.
  Kilosort4 writes its own `cluster_group.tsv`, a copy of
  `cluster_KSLabel.tsv` with the header `cluster_id<TAB>KSLabel`, and
  `run_si.py` a copy of `cluster_SILabel.tsv` (`good` / `mua` by the
  good-unit criteria) with the header `cluster_id<TAB>SILabel`
  (`groupSource` `"spikeinterface"`); only one with the header
  `cluster_id<TAB>group` holds phy's curated labels (`groupSource` `"phy"`,
  `curated`).
- Templates: `settings.json`'s `bin_scale` puts them in µV
  (`units.templateUnits`).
- Sample rate: `sample_rate` from `params.py`; otherwise the call errors
  unless `FsFallback=` is given (never a silent 30 kHz).
- Unit position: `channel_positions.npy` gives each unit's peak site and
  template center, `channel_shanks.npy` its shank.
- Spike waveforms: `EphysDataset.readPhyWaveforms` (the Review tab's shank
  plot) reads the binary file `params.py` names (`dat_path`, `n_channels_dat`,
  `dtype`, `offset`, `hp_filtered`), with `nt`, `nt0min`, `do_CAR`,
  `sorter` (a SpikeInterface sort: no median is subtracted),
  `highpass_cutoff` and `bin_scale` from `settings.json` when it has them.

### Unit notes (`cluster_notes.tsv`)

Written by `EphysDataset.writeUnitNotes` (the Review tab's Notes column) and by
phy, whose custom cluster labels use the same format; read into `units.notes`.

```text
cluster_id<TAB>notes
17<TAB>possibly two cells
42<TAB>clear refractory period; drifts after 40 min
```

One row per cluster with a note, sorted by id. Tabs and line breaks inside a
note are written as spaces; an empty note removes its row. In phy, label a
cluster with the field name `notes` to edit the same text.

`.npy` files are read with the built-in little-endian `readNPY` and written
(tests, fixtures) with `writeNPY`. No toolbox is needed.

---

## Derived-signal `.mat` (`EphysDataset.toMat`; the Signals step)

Default `<outputFolder>/<Name>_extract.mat`, or with `SeparateFiles` (the
Signals step's default) one `<outputFolder>/<Name>_extract_<TYPE>.mat` per
signal type (`LFP`, `MUA`, `SPIKE`, `AUX` when the recording has aux
inputs, and `CSD` when the probe gives it a column), each holding only that signal in `Y` and `info`:

| Variable | Contents |
| --- | --- |
| `Y` | struct with `LFP`, `MUA`, `SPIKE` (`single`, `[nSamples x nChan]`, µV) `AUX` (volts) and `CSD` (µA/mm³, one column per point, not per channel: [below](#the-csd-infocsd)); unrequested fields are `single([])`. Row k of a signal is at `(k-1)/info.<type>.Fs`. A file written before the CSD existed has no `Y.CSD`: it holds none |
| `events` | struct, one field per digital-input line, `[k x 2]` `[t_on t_off]` seconds; onset = rising edge, or falling edge for the lines in `info.invertedLines` (`Signals.InvertedLines`). Plus the [derived events](EphysPipeline.md#derived-events) marked `InDataset`, which `info.derivedEvents` lists (`name`, `line`, `conditions`, `combine`, `expression`, `description`); the behavior step keeps them up to date |
| `info` | per signal `Fs` and `nSamples` (the row count; there are no time vectors), `origFs`, `labels`, `invertedLines`, `badChannels` (the columns interpolated, their recording channels, the method per column and the weights), `reference` (the common reference: `mode`, `channels`, and `signals`, the ones it was subtracted from; each signal's own `info.<TYPE>.reference` says `"none"`, `"car"` or `"cmr"`), `artifacts` (the periods erased before any signal was derived: `intervals` `[k x 2]` `[tStart tEnd)` s on the continuous clock, `fill` `"line"`, `nSamples` replaced; in every file, combined or per type), `ica` (only when a signal took [ICA](EphysDataset.md#ica-denoising): the model's `key`, the components removed (`remove`) and their `source`, `channels`, `UR` and `AR`, which rebuild the projection, `options`, `varianceRemoved`, and `signals`, the signals that took it; each signal's own `info.<TYPE>.ica` is `true` or `false`; a run without it writes neither), `CSD` ([below](#the-csd-infocsd)), `importOptions`, ...; see [intan2matlab.md](intan2matlab.md#outputs) |
| `conversion` | `tool`, `created`, `dataset`, `tags` (the dataset's tags, a cellstr, `{}` when none), `variables` (the dataset's [variables](#dataset-manifest) as a struct of values, `struct()` when none) and `variableInfo` (the same as a table: `Name`, `Label`, `Value`, `Units`, `Description`, `Created`, `Updated`), `sourceFolder`, `recordingFormat`, `matFileVersion`, `matlabVersion`, `provenance` ([Provenance](#provenance)) |

### The CSD (`info.CSD`)

`Y.CSD` is `[nSamples x nPoints]` single, in **µA/mm³**, **positive for a
source** (current leaving the tissue) and negative for a sink. Row k is at
`(k-1)/info.CSD.Fs`. Its columns are the CSD's *points*, not amplifier
channels: `info.labels` stays the amplifier labels, and `info.CSD.labels`
names the points. `info.CSD` holds:

| Field | Contents |
| --- | --- |
| `Fs`, `nSamples`, `bpLoHi`, `NotchHz`, `NotchBW`, `filter` | the rate, the row count and the filters of the potentials the CSD was estimated from, as `info.LFP`'s; the potentials themselves are not saved |
| `reference`, `ica` | the common reference subtracted from the potentials (`"none"`, `"car"`, `"cmr"`, ...) and whether ICA components were removed from them (`true` / `false`) |
| `method`, `layout`, `grid` | as run: `"spline"`, `"delta"`, `"step"`, `"standard"` or `"kcsd"`; `"1d"` or `"2d"`; `"sites"` or `"step"` |
| `units`, `potentialUnits` | `"uA/mm^3"` and `"uV"` |
| `options` | the estimator's options as run, every default filled in (`csdOptions`: `Method`, `Layout`, `Columns`, `Grid`, `StepUm`, `Cond`, `CondTop`, `DiamMm`, `SmoothMm`, `ThreePoint`, `Vaknin`, `SurfaceMm`, `KSelect`, `KR`, `KLambda`, `KRs`, `KLambdas`, `KSampleN`, `KH`, `KNSources`, `KSrcType`, `KExtMm`); also `info.importOptions.csd` |
| `labels` | `[nPoints x 1]` cellstr, one unique label per column of `Y.CSD`: on the sites grid the label of the channel at the site (`"a+b"` for channels sharing a site, within 1 µm, which are averaged into one point), on the step grid `sh<shank> z<depth µm>`, plus ` x<x µm>` on a shank with several columns or a 2-D layout |
| `points` | a struct of `[nPoints x 1]` columns: `column` (the point's column in `columns`), `shank` (kcoords), `x_um`, `y_um` (the probe's coordinates, as the probe map gives them), `depth_mm` (below the top site of the point's column; negative above it, for kCSD extended past the sites) and `channel` (the recording channel at the point on the sites grid, the first of those sharing a site; `NaN` between sites, which is every point of the step grid) |
| `columns` | `[nColumns x 1]` struct array, one per column of sites estimated (below) |
| `skipped` | the recording channels in no column: off the probe, in a column of fewer than 3 sites, or in a column left with fewer than 3 good sites |

Each element of `columns` has `shank`, `x_um` and `dim` (1: a depth profile;
2: (x, depth) over the shank), `channels` (the column's recording channels,
top down), `cols` (their positions among the kept channels the potentials had
as columns), `depth_mm` and `pos_mm` (their depths, and positions, below the top
site), `h_mm` (the median spacing), `uniform` (every step within 1% of it) and `bad` (the recording channels whose potentials were left out as bad channels, `[]` for none: their columns of `W` are zero, and on the sites grid their sites are still points, estimated from the good sites; a file made before it existed lacks the field),
`step_um` (the step used on the step grid, `NaN` on the sites grid), `points`
(this column's columns of `Y.CSD`), `gridSize` (`[nz 1]`, or `[nx nz]` for a
2-D column on the step grid, the points running along x first, then down the
shank; `[nPoints 1]` for 2-D on the sites grid), and:

- `W`: `[numel(points) x numel(cols)]` double, the column's estimator. The CSD
  in µA/mm³ at the column's points is `W` times the column's potentials in
  µV: `Y.CSD(t, c.points).' = c.W * POT(t, c.cols).'`, with `c.cols` the
  position of each channel among the kept channels (`csdApply` applies it), so
  the estimator can be applied to other potentials of the same channels.
- `icsd`: `[]` for kCSD; else what `icsdEstimate` was run with (`options`),
  the depths it took (`depth_mm`) and its output grid (`z_mm`).
- `kcsd`: `[]` for iCSD; else `select` (`"cv"`, `"lcurve"`, `"fixed"`), the
  chosen `R` (mm) and `lambd`, `cv` (the lambdas and Rs tried, their errors
  and the criterion; `[]` for fixed values), `params` (kCSD's keyword
  arguments), `pos_mm`, `grid`, `seconds` and the `python` that ran it.

`recordingChannels(info, n, "CSD")` returns `info.CSD.points.channel`, the
recording channel of each point. The manifest's `processing.signals.csd`
record ([above](#dataset-manifest)) says how the CSD was made without the
matrices, with `bad_channels` (the channels left out as inputs, all columns) and
each column's `bad`; its `csd_hash` is the CSD file's own options hash (below).
`processing.signals.options_hash` is the hash of the LFP / MUA / SPIKE / AUX files and holds nothing of the CSD, so
ticking the CSD or changing a CSD-only setting stales none of them; the plan compares the `_CSD` file with
`csd_hash` and reads it "up to date" right after the step wrote it. A run that does not write the CSD file keeps
the earlier `csd` and `csd_hash`.

## Spikes `.mat` (`EphysDataset.spikesToMat`; the Spikes step)

Default `<outputFolder>/<Name>_spikes.mat`: threshold detections only. The file
is rewritten as a whole. Sorted units are not in it; they stay in the sorting folder.

| Variable | Contents |
| --- | --- |
| `detected` | `ts {1 x nChan}` spike times (s, `(index-1)/Fs`, recording-relative, `double`); `wf {1 x nChan}` `[nSpikes x nWin]` µV (`single`) or `[]`; `info` (`detectSpikes` info filtered to the kept events: `index {1 x nChan}` the 1-based sample of each event as `int32` - `double` for a recording of 2^31 samples or more - and `amplitude` `double`, so a reader that does arithmetic on `index` or `wf` casts with `double()`; `chunkThreshold`: per chunk the start time, threshold, noise, event count and rate, for a QC plot of the threshold over time (`plotThresholdStability`); `info.coincidence`: one spike's copies on neighboring sites, `mode` (`"remove"`, `"tag"` or `"none"`), `radiusUm`, `jitterMs`, `positions` (the sites, µm), `neighbors`, `nCopies` per channel; with `"tag"` also `info.eventId {1 x nChan}` (each event's spike number, shared by its copies) and `info.primary {1 x nChan}` (true for the deepest copy)); `channels` (1-based recording channels); `channelNames`; `reference` (the common reference detection ran on: `mode`, `channels`, and `ica` while ICA is on, as in the [`.bin` sidecar](#bin-json-sidecar)); `detection` (options used, `artifactMode` (`"reject"`, `"erase"` or `"none"`), artifact intervals applied, `nRejectedArtifact` per channel, `coincidence` (`requested`, `probeFile` the sites came from, `note` when it could not run, e.g. `"no probe"`); after an erase `info.artifacts` gives the periods and the samples erased) |
| `conversion` | `tool`, `created`, `dataset`, `tags`, `variables`, `variableInfo` (as in the extract's `conversion`), `sourceFolder`, `recordingFormat`, `fs`, `matFileVersion`, `matlabVersion`, `provenance` ([Provenance](#provenance)) |

## Behavior `.mat` (`EphysDataset.behaviorToMat`; the behavior step)

Default `<outputFolder>/<Name>_behavior.mat`: the one file that holds a
dataset's Epsych2 session data. No other output carries a `behavior` variable.
It is written as `-v7` (compressed; it loads in milliseconds even with the
struct-array columns `TrialEvents` and `TrialEventSamples`, which take
seconds to load as `-v7.3`) and as `-v7.3` only when a variable would exceed
2 GB, the limit of `-v7`.

| Variable | Contents |
| --- | --- |
| `behavior` | `EphysDataset.behaviorStruct`: `trials` (table, one row per trial), `info` (the Epsych2 `Info` snapshot), `meta`, `file`, `subject`, `startTime`, `nTrials`, `pairing` (`[]` when trials were not paired) |
| `pairing` | a copy of `behavior.pairing` (small, so a writer can tell what the file carries without loading the trials) |
| `conversion` | `tool`, `created`, `dataset`, `tags`, `variables`, `variableInfo` (as in the extract's `conversion`), `sourceFolder`, `behaviorFile` (the Epsych2 session), `provenance` ([Provenance](#provenance)) |

When trials were paired (`Behavior.PairTrials`), `behavior.trials` also has:

| Column | Contents |
| --- | --- |
| `TrialInterval` | index into the trial line's intervals (`NaN` = cut or unpaired); trials pair in order after the cuts |
| `TrialOnset`, `TrialOffset` | seconds on the recording clock, `t = row/Fs` |
| `TrialOnsetSample`, `TrialOffsetSample` | 1-based rows at the recording rate (first / last on sample) |
| `TrialOnsetSample_<SIG>`, `TrialOffsetSample_<SIG>` | `round((t - 1/Fs) * Fs_SIG) + 1` (`Fs` = `pairing.Fs`, the recording rate) for each enabled derived signal (LFP, MUA, resampled SPIKE): the row of that signal nearest the recording row; the rates are in `pairing.signalFs` |
| `PairingFlag` | `"ok"`, `"partial"` (the interval begins at the first or ends at the last sample of the recording), `"cut"` (dropped by the cuts), `"unpaired"` (no interval left for it) |
| `TrialEvents` | struct per trial: one field per other digital line and per derived event, `[n x 2]` seconds of its intervals that overlap the trial (polarity applied): one that begins at or before `TrialOffset + 1/Fs` (`TrialOffset` is the last high row, so the first low row after it still belongs to the trial) and ends at or after `TrialOnset` |
| `TrialEventSamples` | the same in rows at the recording rate |

`behavior.pairing` holds `status` (`"approved"` only after review, or
automatically with `Behavior.AutoApprove`), `autoApproved`, `trialLine`, `invertedLines`, `Fs`, `nSamples`, `signalFs`, `nTrials`,
`nIntervals`, `nPaired`, `cutTrials` and `cutIntervals` (`[start end]`
counts dropped before pairing), `dropIntervals` (single intervals dropped from
the middle), `countMismatch`, `timingMismatch` (the first trial whose end
disagrees with the Epsych2 timestamps, 0 for none), `warnings`,
`partialIntervals`, `unpairedTrials`, `unpairedIntervals`, `fingerprint`,
`summary` and `conventions`.

`behavior.derivedEvents` holds the derived events
([`Behavior.DerivedEvents`](EphysPipeline.md#derived-events)), one element
each: `index`, `name`, `line`, `conditions` (as typed), `combine`,
`inDataset`, `sourceLine` (`"Trial"` resolved), `expression` (the conditions
as one expression), `description`, `trials` (`[nTrials x 1]` logical: the
trial meets the conditions), `nTrials` (paired ones), `intervals` (`[k x 2]`
seconds) and `nIntervals`. Each one marked `inDataset` is also a logical
trials column of its name. `behavior.derivedEventsFailed` lists the
definitions this session could not meet (`index`, `name`, `identifier`,
`message`).

All three `.mat` writers save to `~<name>.partial.mat` and rename only after a
warning-free `save()` in which every variable is confirmed present
(`EphysDataset.saveAtomically`).

## NWB export (`EphysDataset.exportNWB`; the Export step)

Default `<outputFolder>/<Name>.nwb`, an [NWB 2](https://www.nwb.org) HDF5
file written by pynwb ([EphysDataset → NWB](EphysDataset.md#neurodata-without-borders-nwb)
lists what it holds). Read it with pynwb, MatNWB or `h5read`:

| Path | Contents |
| --- | --- |
| `/general/extracellular_ephys/electrodes` | `location`, `group` / `group_name`, `rel_x`, `rel_y` (µm; with a probe), `channel_name`, `recording_channel` (1-based), `interpolated` |
| `/processing/ecephys/LFP/LFP` | `data` `(samples, channels)` float32 µV, attribute `conversion` 1e-6 (volts); `electrodes` (rows of the table); `starting_time` 0 with `rate` |
| `/processing/ecephys/MUA/MUA`, `.../SPIKE/SPIKE` | the same for MUA and SPIKE (`FilteredEphys`) |
| `/acquisition/AUX` | `data` `(samples, channels)` volts |
| `/processing/ecephys/CSD` | the current source density, when the extract has one: a `TimeSeries` (no `electrodes`: it is no voltage at an electrode), `data` `(samples, points)` float32 as stored, in µA/mm³ with positive = source; `unit` `A/m^3` with `conversion` 1e3 (`data * conversion` is in the unit); `starting_time` 0 with `rate`. `description` says how it was made and `comments` holds the same, with the options, as JSON |
| `/processing/ecephys/CSD_points` | a table with a row per column of `CSD`: `label`, `column` (the CSD column's index, 1-based), `shank`, `x_um`, `y_um` (the frame of the electrodes' `rel_x` / `rel_y`), `depth_mm` (below the top site of the point's column) and `electrode` (the 0-based row of the electrodes table at the point; -1 between electrodes) |
| `/units` | `spike_times` + `spike_times_index`, `id`, `electrodes`, `class`, `sort_label`, `label`, `channel_name`, `peak_channel`, `shank`, `x_um`, `y_um`, `amplitude`, `contam_pct`, the quality metrics |
| `/intervals/trials` | `start_time`, `stop_time` (continuous clock) and the trial columns |
| `/intervals/<line>` | each digital line's pulses, `start_time` / `stop_time` (continuous clock) |
| `/intervals/invalid_times` | the artifact periods erased, with `reason` |
| `/general/notes` | JSON: `tool` (`EphysDataset.exportNWB`), `dataset`, `tags` (the dataset's tags, an array; never the NWB `keywords`, which stay the config's `Export.NWB.Keywords`), `variables` (the dataset's variables as the manifest keeps them: an object with a field per variable holding `label`, `value`, `units`, `description`, `created` and `updated`; `{}` when none), `sourceFolder`, `sources`, `probeFile`, `provenance` ([Provenance](#provenance)); `DatasetOutputs` finds the file by it |

Next to it, `<Name>_nwbinspector.json` holds every finding of nwbinspector
(`file`, `created`, `versions`, `messages`: `importance`, `check`, `message`,
`objectType`, `objectName`, `location`).

```matlab
lfp = h5read("<Name>.nwb", '/processing/ecephys/LFP/LFP/data').';   % [samples x channels] uV
st  = h5read("<Name>.nwb", '/units/spike_times');
ix  = h5read("<Name>.nwb", '/units/spike_times_index');            % unit k: st(ix(k-1)+1 : ix(k))
```

The CSD, as depth against time, in Python (pynwb, matplotlib):

```python
from pynwb import NWBHDF5IO
import numpy as np
import matplotlib.pyplot as plt

with NWBHDF5IO("<Name>.nwb", "r") as io:
    ecephys = io.read().processing["ecephys"]
    csd = ecephys["CSD"]                              # TimeSeries: (samples, points), uA/mm^3 as stored
    points = ecephys["CSD_points"].to_dataframe()     # label, column, shank, x_um, y_um, depth_mm, electrode
    data = csd.data[:]
    t = csd.starting_time + np.arange(data.shape[0]) / csd.rate

one = points.reset_index(drop=True).query("shank == 1 and column == 1")   # one shank's depth profile
one = one.sort_values("depth_mm")
cols = one.index.to_numpy()
lim = np.abs(data[:, cols]).max()
plt.imshow(data[:, cols].T, aspect="auto", cmap="RdBu_r", vmin=-lim, vmax=lim,
           extent=[t[0], t[-1], one["depth_mm"].iloc[-1], one["depth_mm"].iloc[0]])
plt.xlabel("Time (s)"); plt.ylabel("Depth below the top site (mm)")
plt.colorbar(label="CSD (uA/mm^3); red = source, blue = sink")
plt.show()
```

## Provenance

Every output records the code and the run that wrote it, as the struct
`ephysProvenance` returns: in the `.mat` files as the `provenance` field of
their `conversion` struct; in the JSON outputs (the `.bin`
sidecar, `settings.json`, the NWB file's `/general/notes`) and the run records as an object
whose non-finite numbers are written as the strings `"Inf"` / `"-Inf"` /
`"NaN"`, as a config file holds them (`provenanceForJson`).

| Field | Contents |
| --- | --- |
| `software` | `"ephys_analysis"` |
| `version` | the release number in `VERSION` |
| `commit`, `branch`, `dirty`, `describe` | the git commit checked out, its branch, whether tracked files had uncommitted changes, and `git describe --tags --always --dirty`; `""` / `false` when git cannot tell |
| `code` | all of it on one line, as **Help → About** shows it |
| `matlab`, `platform`, `host`, `user` | MATLAB's version string, `computer`, the machine and the user |
| `created` | when the provenance was made, `yyyy-MM-ddTHH:mm:ss` |
| `runId` | the pipeline run that wrote the output (`yyyyMMddTHHmmssSSS`, its start); `""` for a step called on its own or a writer called directly |
| `configFile`, `config` | the pipeline config's file and the config itself (`EphysPipelineConfig.toStruct`; `EphysPipelineConfig.fromStruct(p.config)` rebuilds it); `""` and empty for a writer called directly |

An output written in a run of `EphysPipeline` (the app's Run, a compact
script) carries the config; one written by a direct call to a writer (a
standalone script, `ds.toMat(...)`) carries the code version only. With
`dirty` true the commit alone does not reproduce the code.

## Unit quality metrics (quality_metrics.json)

Path: `<sort results folder>/quality_metrics.json`, written by
`EphysDataset.unitQuality` / `unitQualityOf` (and so by
`readSortedUnits(Quality=true)`, the NWB exporter, the Review tab and
`selectUnits` with a quality filter) as a cache. Schema `ephys-unit-quality/1`:

```text
{
  "schema":   "ephys-unit-quality/1",
  "inputs":   { "spike_times_npy": { "bytes", "modified" }, ... },   the files the metrics came from:
              spike_times, spike_clusters, amplitudes, spike_positions, templates, params.py,
              settings.json; "modified" in whole seconds (-1 / -1: the file is not there)
  "key":      { "numSamples", "firstSample", "fs", "metrics" },   the sorted span and unitQualityMetrics options
  "definitions": "SpikeInterface 0.105 quality metrics ...",
  "clusters": [ { "unitId", "firingRate", "isiViolationsRatio", "isiViolationsCount", "presenceRatio",
                  "amplitudeCutoff", "snr", "driftPtp", "driftStd", "driftMad" }, ... ],   every cluster of the
              folder; the metrics as "%.17g" strings, which read back to the same doubles ("NaN" for NaN);
              snr is not cached (it is the template over the noise below)
  "noise":    { "channels": [...], "uV": [...] },   the noise of each recording channel measured for SNR
  "provenance": { the code that wrote it }
}
```

The file is used only while every entry of `inputs` and `key` still holds; a
merge or split in phy rewrites `spike_clusters.npy` and so makes it stale.
Deleting it costs only the time to compute it again.

`quality_report.html` (same folder): the QC page `writeUnitQualityReport`
writes (the Review tab's **QC report**). `sortSweep` writes each variant's
sort to `<outputFolder>/kilosort4_sweep/<name>/`, each with its own
`quality_metrics.json` and `quality_report.html`.

The units struct carries the metrics as column fields and `quality` (the
settings, the span, how SNR was measured); the NWB file's `/units` table holds
them as columns.

## Run records

**Pipeline runs.** Path: `<Project.OutputRoot>/pipeline_runs/<runId>_<name>.json`,
or under `Project.Root` without an output root. Written by
`EphysPipeline.run` when the run ends, whether it finished, was canceled or
failed (not for a dry run). Schema `ephys-pipeline-run/1`:

```text
{
  "schema":   "ephys-pipeline-run/1",
  "runId":    <yyyyMMddTHHmmssSSS>,        the run's start; every output of the run names it
  "name":     <config name>,
  "outcome":  "finished" | "canceled" | "failed",
  "error":    <identifier: message of the error that stopped a failed run, else "">,
  "started", "finished": <yyyy-MM-ddTHH:mm:ss>,  "seconds": <n>,
  "steps":    [<steps run, in order>],
  "datasets": [ { "key", "name", "tags": [<the dataset's tags>], "variables": {<name>: <value>, ...}, "folder", "outputFolder" }, ... ],
  "results":  [ { "Step", "Dataset", "Status", "Message", "Output", "Seconds" }, ... ],   the Results table
  "backgroundRuns": [ { "name", "resultsDir", "device" }, ... ],   Kilosort4 runs started in the background
  "script":   <the pipeline script the run saved, <Root>/pipeline_<name>.m; "" when none (Project.SaveScript)>,
  "labEvents": [ { "name", "kind", "event_id" }, ... ],   the processing records the run wrote, by their event_id
  "provenance": { the Provenance fields above, without config },
  "config":   { the pipeline config, as its JSON file holds it }
}
```

`EphysPipeline.RunRecordFile` names the file the last run wrote. A record
that cannot be written is a warning (`EphysPipeline:RunRecord`); the run's
outputs are already on disk.

**Analysis runs.** Path: `<report folder>/analysis_runs/<runId>_<name>.json`,
the report folder being `Report.Folder` resolved for the first dataset
(whether or not a report was written). Written by `EphysAnalysisRunner.run`
when the run ends, whether it finished, was canceled or stopped with an error
(then before the error goes on to the caller);
schema `ephys-analysis-run/2`: `runId`, `name`, `outcome` (`finished` |
`canceled` | `failed`), `error` (`<identifier>: <message>` of the error that
stopped a failed run, the message alone when the error has no identifier,
else `""`; a pipeline run's record writes `<identifier>: <message>` even
then), `started`, `finished`, `seconds`, `datasets`,
`figures` (the figure ids the run drew per dataset; a figure drawn across the datasets is not among them), `sessionFigures` (the session figures run: figures with `sessions.enabled`, drawn across the datasets), `reportFiles` (each report file written, also those written before the error of a failed run), `results` (the runner's Results rows; a failed run's, the rows it finished; an `error` or `canceled` row's `Files` the files its figure wrote before it stopped), `fromDatabase` (per
dataset, `dataset` and `files`: the files, or a sort's folder, found in folders
the lab database named because they were not in the dataset's own folders;
`[]` when none), `provenance` and `config` (the analysis config the run
started with: the runner reads its `Config` once, so an edit made while the
run goes, in the analysis app or from a script, is not in the record, nor in
the figures, the report or the lab database's record of the run). A
`results` row of a figure whose pages' files were already on disk with
`Export.Overwrite` off lists those files in `Files` and says in `Message`
how many were kept (`"3 observation(s); 2 kept: files on disk from an
earlier run, not overwritten (Export.Overwrite off)"`); `EphysAnalysisRunner.KeptFiles`
lists them. `EphysAnalysisRunner.RunRecordFile` names it.
The pipeline's Analysis step writes one too (its `config.Source` is the
pipeline's project and selected datasets), and the pipeline run's record
lists the step's rows (`analysis:<figure id>`, `analysis:report`).

## Analysis config JSON

Written by `EphysAnalysisConfig.save` (the analysis app's **File → Save
config**); any name, e.g. `am_quicklook.json`. Schema `ephys-analysis-config`,
version 2; `Inf` / `NaN` are written as the strings `"Inf"` / `"NaN"`
(`writeJsonFile(NonFinite="string")`) and read back as numbers. A version 1
file (`Plots` and `SessionPlots` instead of `Figures`) is migrated when it is
loaded and written as version 2 when it is saved
([Loading a version 1 config](EphysAnalysisConfig.md#loading-a-version-1-config)); any other
version or schema fails (`EphysAnalysisConfig:BadSchema`); unknown fields
(`Plots` and `SessionPlots` of a version 2 file too) are dropped and listed in
`LoadWarnings`.

| Key | Contents |
| --- | --- |
| `schema`, `version`, `name`, `description` | identification |
| `Source` | `Mode` (`project` / `folders`), `Root`, `OutputRoot`, `NamePattern`, `Recordings` (the Open Ephys recording mode), `Selection`, `Datasets` (with `Selection` `list`: root-relative keys in project mode, the folders to run in folders mode), `Folders` |
| `Defaults` | `EventRef`, `Window` (`stop` is `[]` or an event reference), `Selection` |
| `Figures` | array of figures (a session figure has `sessions.enabled`): `id`, `autoId`, `enabled`, `title`, `size`, `observe` (`data`, `units`, `channels`, `starred`, `perGroup`), `layout` (`boxesMean`, `padding`), `ref` / `window` / `selection` (`"default"` or an object), `sessions` (`enabled`, `datasets`, `datasetKeys`, `facet`, `series`, `colorOrder`, `showMembers`, `error`, `match`, `mappingFile`, `minSessions`, `trialGroups`), `panels` (`id`, `type`, `title`, `box`, `rect` = `[x y width height]` on the page, 0-1 from the bottom left, `ref`, `window`, `selection`, `layers`, `options`, `note`, `overlays`), `style`, `aesthetics` (rules: `role`, `group`, `property`, `value`, `panel`; a file written before rules had `panel` reads as every panel) |
| `Export` | `Enabled`, `Formats`, `Folder`, `FilenamePattern`, `Dpi`, `FigureSizeCm`, `Overwrite`, `SessionsFolder`, `Data` (`Enabled`, `Folder`, `FilenamePattern`, `MatVersion`) |
| `Report` | `Enabled`, `Format`, `Title`, `Folder`, `FileName`, `PerDataset`, `Order`, `FiguresPerPage`, `PageSize`, `PageOrientation`, `EmbedFormat`, `Dpi`, `IncludeSummary`, `IncludeParameters`, `IncludeConfig` |

Every field, its type and default: [EphysAnalysisConfig](EphysAnalysisConfig.md).

## Exported figure names

`<Export.Folder>/<Export.FilenamePattern>.<format>`, one file per format
(`png`, `eps`, `svg`, `pdf`) for each observation of a figure (a sorted unit, a
channel of a signal, or the dataset). The folder pattern takes
`{OutputFolder}` (the dataset's output folder), `{OutputRoot}`, `{Root}`,
`{Name}` and `{Date}`; the default is `{OutputRoot}\analysis`, the report's
folder, so a run's figure files and its report are together
(`{OutputFolder}\analysis` would put them next to each dataset's other
outputs). The file-name pattern takes `{Name}` (the dataset),
`{Plot}` (the figure's id), `{Kind}` (`figure`), `{Group}` (the trial group's
label of a per-group observation, else `all`), `{Unit}` (the observation's short
label: `su12`, `ch7`, `dataset`), `{Index}` (the observation's number) and
`{Date}` (yyyyMMdd); token values are cleaned to `[A-Za-z0-9_.-]`. A figure
with several observations gets `_<Unit>` unless its pattern names `{Unit}` or
`{Index}`, and an observation of one trial group `_<Group>` after it unless the
pattern names `{Group}` or `{Index}`. With the default `{Name}_{Plot}`,

```
<outputRoot>/analysis/SYNTH-01_260918_101500_unit_card_su12.png
<outputRoot>/analysis/SYNTH-01_260918_101500_unit_card_su14.png
<outputRoot>/analysis/SYNTH-01_260918_101500_heat.svg                a dataset figure keeps <Name>_<id>
<outputRoot>/analysis/SYNTH-01_260918_101500_unit_card_su12_Depth___0.5.png   observe.perGroup, group "Depth = 0.5"
```

**Session figures' pages** (a [figure](EphysAnalysisConfig.md#session-figures)
with `sessions.enabled`, drawn across the datasets:
[Across sessions](EphysAnalysis.md#across-sessions)) go to `Export.SessionsFolder` (a
folder pattern, default `{OutputRoot}\analysis\sessions`, with the first
session's tokens), one file set per matched observation, named by the file-name
pattern as a figure's observations are: `{Name}` the facet (`all`, or the
subject of a figure per subject), `{Plot}` the figure's id and `{Unit}` the
observation: `site_ch<N>` for a unit
matched by site (`N` its recording channel), the mapping's cell name for
`match "mapping"`, `ch<N>` for a channel (an AUX channel: its label) and
`dataset` for the dataset. With several observations and a pattern that names
neither `{Unit}` nor `{Index}`, `_<Unit>` is added (a single observation, such
as the dataset's, keeps `all_card.png`); `_<trial group>` (characters outside
`A-Za-z0-9_.-` replaced by `_`) follows for `trialGroups "each"`, which makes a
figure per group. A name the run has already written (two mapping cells
that sanitize alike, `A/1` and `A_1`) gets `_2`, `_3`, ... after it, compared
case-blind, so no page overwrites another. The
default `{Name}_{Plot}` gives:

```
<output root>/analysis/sessions/all_card_site_ch7.png
<output root>/analysis/sessions/all_card_site_ch12.png
<output root>/analysis/sessions/SYNTH-01_card_site_ch7.png           facet "subject"
<output root>/analysis/sessions/all_card_cellA.png                    match "mapping"
<output root>/analysis/sessions/all_card_site_ch7_Depth___0.5.png    trialGroups "each", group "Depth = 0.5"
```

## Report files

`<Report.Folder>/<Report.FileName>.html` and / or `.pdf`
(`Report.Format`); with `Report.PerDataset` one pair per dataset,
`<FileName>_<dataset>.html` (`<FileName>_<dataset>_2.html`, ... for further
datasets of the same name in one run). The default folder is `{OutputRoot}\analysis`.

- **HTML**: one self-contained file. Under the title, when it was made and
  the code version, MATLAB and machine that made it. A contents list; per dataset its
  summary tables (recording, digital lines, trials by pairing flag and
  response, units by class and shank, the highest rates) and every figure:
  its pages (an image per observation) as `data:image/png;base64` images (or inline SVG with
  `EmbedFormat = "svg"`), made from the figures that were exported (an
  exported `.svg` is reused), the caption, links to the exported files
  (relative to the report's folder, each path segment percent-encoded as
  UTF-8; a `file://` URL on another drive or share) and the figure's parameters
  (folded); figures that were skipped or failed with
  the reason; the config JSON at the end (folded). A starred dataset
  ([favorites](#favorites-name_favoritesjson)) has a ★ after its name in the
  contents and over its section, and its recording table says **Starred**
  and lists its starred channels and units.
- **PDF**: a title page (with the code version, MATLAB and machine), a summary page per dataset (listing skipped and
  failed figures; a starred dataset is named *&lt;name&gt; (starred)* there and on the title page; a title or summary page's text too long for one page goes on over further pages, headed *(continued)*, long lines wrapped) and every figure's pages as vector pages
  (`exportgraphics(ContentType="vector")`), made from the figures that were
  exported (an exported `.pdf` is reused) and joined in that order with the
  Apache PDFBox library MATLAB ships.
- **Order** (`Report.Order`): `"figure"` keeps each figure's pages together;
  `"unit"` groups a dataset's pages by observation (a unit, a channel, or the
  dataset), every figure's pages of one observation together under its label
  -- in the HTML a heading per observation, the contents listing them; in the
  PDF the pages in that order, the summary page listing each observation's
  pages ([Report order](EphysAnalysisConfig.md#report-order)).
- **Figures per page** (`Report.FiguresPerPage` above 1): the PDF tiles up
  to that many figure pages, still vector, on each sheet of
  `Report.PageSize` (letter or A4), in the rows and orientation that draw
  them largest, all at one scale and never enlarged. A figure's pages, or
  with `Order "unit"` an observation's, stay on one sheet when they fit.
  The HTML sets the same pages side by side as tiles
  ([Figures per page](EphysAnalysisConfig.md#figures-per-page)).

**Across sessions.** A run with enabled session figures adds a section after
the datasets, *Across sessions*: in the HTML, a section of its own (counted
apart from the datasets in the header) with a *Sessions* table
(`Session`, `Subject`, `Date`, `Dataset`, `Key`, by date) and every session
figure; in the PDF, a summary page with the same table, then the figures' pages.
Each session figure is an entry per facet and trial group (listed under the
figure's id, followed by the facet or group in parentheses when there are
several), a page per matched observation, its caption *card: site ch 7 across 3
sessions (1 subject); panels: ...*, and its exported files and parameters; one
that could not be drawn is listed with the reason. With `Report.PerDataset`, the
section is a report of its own, `<FileName>_sessions.html` / `.pdf`.

## Session figure data `.mat`

Written by `writeAnalysisData` in a run (`EphysAnalysisRunner.runSessionFigure`
or the standalone script) with `Export.Data.Enabled`, for each
[session figure](EphysAnalysisConfig.md#session-figures), at
`<Export.Data.Folder>/<Export.Data.FilenamePattern>.mat` with `{Name}` `all`,
`{Plot}` the figure's id and `{Kind}` `figure` (default
`{OutputRoot}\analysis\data\all_<figure id>.mat`): one file per session figure,
holding every observation, facet and trial group; it is the only data export
(the per-session data and epoch tables of the retired session plots are gone).
Written only when at least one observation was drawn; a file that exists with
`Overwrite` off, or any other failure, goes into the first row's `Message`.
`-v7.3` (default) or `-v7`; `S = load(file)` gives the struct back. The
file can be large, since it holds the merged results and each session's own.

| Variable | Contents |
| --- | --- |
| `schema` | `"ephys-analysis-session-figure/1"` |
| `figure` | the figure's id |
| `spec` | the figure's spec (`figureFor`, with `enabled` true): the alignment, panels and `sessions` block every session was computed with |
| `sessions` | a table, one row per session in date order: `index` (the runner's dataset index), `key`, `name`, `folder`, `starred` (the dataset's star), `subject`, `date`, `dateText`, `label`, `status` (`done`, `skipped`, `error`) and `message`, as of the last observation computed |
| `observations` | the table `figureSessionObservations` returned, one row per matched observation: `kind`, `label`, `unitId`, `channel`, `column`, `shank`, `depth`, `meta`, `group`, `groupLabel`, `nSessions`, `unitIds` and `perSession` |
| `results` | a struct array, one element per observation and figure (facet x trial group): `index` (the row of `observations`), `observation` (its label), `facet`, `group`, `label`, `status` (`done`, `skipped`, `error`), `message` and `F`, the merged figure (`[]` unless `done`) |
| `perSession` | `{nObs x nSessions}`: row `i`, column `k` is session `k`'s own `figureCompute` result for observation `i` (`[]` where the session did not draw it) |
| `values` | the trial panels' per-trial values of every merged figure in `results`, one table (`TrialDataExport.resultsTable`: `observation`, `figure`, `panel`, `layer`, `measure`, `dataset`, `session`, `sessionKey`, `trial`, `group`, `groupLabel`, `category`, `categoryLabel`, `series`, `seriesLabel`, `value`, `x`, `tA`, `tB`, then the trial parameters; [the data table](EphysAnalysisConfig.md#the-data-table)); empty without trial panels |
| `config` | the analysis config as a struct (`EphysAnalysisConfig.toStruct`) |
| `created` | `yyyy-MM-dd HH:mm:ss` |

**`results(i).F`**, a merged figure, is shaped as `figureCompute`'s `F` (`kind`,
`id`, `spec`, `epochs`, `groups`, `skip`, `panels(k).layers(j)` with `R`, `skip`
and `meta`), with each layer's `R` the merged result of its kind
([the merged result](EphysAnalysis.md#the-merged-result): `R.groups` are the
series, `R.sessions`, `R.sessionSeries`, `R.members`), plus `observation` (the
matched observation as a struct, with the trial group's label in `groupLabel`),
`sessions` (the facet's rows of the sessions table with `status`, `message` and
`nEpochs`; a session that computed but lacks the trial group is `missing`),
`nSessions` (how many contributed), `mergeWhy` (`""`, or why no layer could be
merged), `perSession` (their indices in the sessions table), `sessionSeries` and
`dataset` (*3 sessions (SYNTH-01)*).
A layer that could not be merged has `skip` set and `R = []`.

## Unit mapping CSV

Read by `readUnitMapping`, written by `writeUnitMapping` and the analysis
app's mapping editor; the file a session figure with
`match "mapping"` names (`mappingFile`). UTF-8 text, a header row, comma-separated: a column `cell`
(the cell's name, any case of the header), then one column per dataset key
(the Data tab's **Key** column, e.g. `SYNTH-01/260908_103000`, kept as it is
since keys hold `/`) holding the unit id or ids the cell has in that dataset:

```text
cell,SYNTH-01/260908_103000,SYNTH-01/260909_101500
cellA,42,17
cellB,8,
cellC,3 7,5
```

An id is a number (`meta.unitId`), or text such as `3 7` or `"3,7"` for two
units (a comma parts two ids; it is never a thousands separator). A session
figure does not average them: it draws the first of the two, in probe order,
that the session keeps. `combineSessions(..., Match="mapping", Mapping=)`
called from a script averages them. An empty field means the cell was not
found in that dataset. A field holding a comma, a quote or a line break is quoted. Read back, a key
column of only numbers (and empty fields) is numeric with NaN for an empty
field; one with any text is a string column with `missing`. A file without
a `cell` column is `readUnitMapping:NoCell`. `writeUnitMapping` writes to a
temporary name and moves it into place.

## Run and sort locks (`<Name>_run.lock.json`, `<Name>_sort.lock.json`)

Path: the dataset's output folder. Written by [`RunLock`](../pipeline/RunLock.m)
so a second session (another MATLAB, another machine on the share) does not
write the same files: `<Name>_run.lock.json` for the whole of a pipeline run
(`EphysPipeline.run`, a dry run takes none), `<Name>_sort.lock.json` while a
sort is prepared and going (`runKilosort`, `runSpikeInterface`). Deleted when
the run or the sort ends.

| Field | Meaning |
| --- | --- |
| `kind`, `what` | `"run"` or `"sort"`, and a sentence ("pipeline run 'name'") |
| `host`, `pid`, `user` | the machine, process and user that hold it |
| `run_id` | the pipeline run's id (`""` for a sort started on its own) |
| `started`, `heartbeat`, `heartbeat_epoch` | local text, and seconds since 1970 UTC; a run refreshes the heartbeat as it reports progress |
| `status_file` | a sort lock: the run's `ks4_status.json` / `si_status.json`, set when the run launches |

A lock is live while its process is alive (this host), or while its heartbeat
(a sort: or its log) is less than 10 minutes (a sort: 30) old (another host); a
sort lock whose status file says the run ended is stale. A stale lock is
ignored and replaced.

## `sorting_record.json`

Path: the sort's run folder (`kilosort4/`, `si_<sorter>/`). Written by
`EphysDataset.launchSorting`: `status_file`, `sorter`, `host` (the computer
the run was launched on, the only one that can tell that its processes are
gone; files written before this field have none) and `record`, the
`processing.sorting` record `runKilosort` / `runSpikeInterface` made,
stamped at launch with its `event_id`, `started_at`, `performer` and
`code_version` (`LabCapture.launchStamp`), so the computer that settles the
run records it under that id.
`EphysDataset.writeManifest` moves it into the manifest once the run is
`"done"` and deletes it; a failed or stopped run records nothing.

## Lab database bundle (`caraslabdb-bundle/2`)

Path: `<labclient.DB.folder()>/tools/ephys_analysis/outbox/<state>/<bundle_id>.json`, `<state>` one of
`pending`, `claimed`, `held`, `failed`, `done`, `discarded`; `labclient.DB.folder()` is
`%LOCALAPPDATA%\caraslabdb\client` on Windows,
`~/Library/Application Support/caraslabdb/client` on macOS and
`$XDG_DATA_HOME/caraslabdb/client` (else `~/.local/share/caraslabdb/client`)
on Linux, or `CARASLABDB_CLIENT_DIR` when it is set. Written by
`LabCapture` when the [lab database](database.md) is turned on here, one per
record to send, and sent by `labclient.Sync`. Compact JSON, written by
`labclient.Bundles.encode` only (atomically, `writeJsonFile`):

```text
{
  "format":      "caraslabdb-bundle/2",
  "tool":        "ephys_analysis",
  "bundle_id":   <the event's id, a uuid>,
  "type":        "event" | "edges" | "files",
  "captured_at": <yyyy-MM-ddTHH:mm:ss.SSSSSS±hh:mm>,
  "captured_by": { "host", "os_user", "db_username", "person_id", "person_email" },
  "after":       [<bundle ids to send first>],
  "digest":      <SHA-256 of the record's JSON text; "" until every output's SHA-256 is known>,
  "record": {
    "dataset": { "name", "folder", "session_id", "subject_folder_id", "recording_start" },
                  a record with a folder is sent through the hooks its "tool" registered
    "subject_id": <the subject of an event of no dataset, left out while "">,
    "event":   { "event_id", "event_type": "analysis" | "recording" | "behavior" | "husbandry",
                 "occurred_at", "notes", "performer": { "person_id", "person_email" },
                 "attributes_json": <JSON object as text>,
                 "detail": { the event type's columns: analysis "pipeline_name", "code_version",
                             "parameters_json", "environment_json", "started_at", "finished_at",
                             "status"; recording "acquisition_system_code", "duration_s";
                             behavior "trials_completed" (only what is known);
                             husbandry "measure", "weight_g", "water_ml", "health_status" } },
    "inputs":  [ <item>, ... ],   the files it read
    "outputs": [ <item>, ... ]    the files it wrote
  }
}
<item> = { "artifact_id", "path", "root", "rel", "bytes", "mtime", "sha256", "role",
           "format", "kind", "replaces", "attributes_json" }
```

An `edges` bundle holds the inputs of an event already sent whose files were
not in the database yet: `"record": { "event_id", "inputs": [<item>, ...] }`.
`labclient.Sync` writes one when the database leaves inputs out, and sends it again
until every file is there, or for 14 days; then it is held.

A `files` bundle holds copies of files an event produced and what became of
files: `"record": { "event_id", "attributes_json", "outputs": [<item>, ...],
"dispositions": [ { "artifact_id", "disposition": "moved" | "deleted" |
"replaced" | "restored", "successor_artifact_id", "occurred_at", "note",
"attributes_json" }, ... ] }`. A copy's `attributes_json` names the file it
copies (`copied_from`, `copied_from_path`, `copied_from_sha256`) and says
whether it overwrote a file (`overwrote`). `OutputTransfer` (through the
pipeline) and `runLocalCleanup` write them.

An output's `attributes_json` has `dataset_rel` when the file is in its
dataset's output folder: its path inside that folder, with `/` between
folders (`kilosort4/spike_times.npy`). A copy made by the pipeline's output
transfer keeps it, since the transfer keeps each dataset's layout. A file
outside the output folder (a `.bin` in its own folder) has none, and neither
has a file a clean up moved. `LabLocator` takes a dataset's output folder
from it.

- Times carry their zone offset; a rig time written without one (a folder
  name, an old manifest, an ePsych file) is read in the lab's time zone. A
  copied ePsych session's `occurred_at` is its file's `Info.StartTime` (else,
  and for a stitched file, the time it was paired by).
- Numbers are written as MATLAB's `jsonencode` writes them: a size of
  5 GB is `5.0E+9`. In what the client encodes, a number 15 digits do not
  write exactly keeps every digit (`2/3` is `0.6666666666666666`); the JSON
  texts this toolbox writes itself (`parameters_json`, `environment_json`)
  are `jsonencode`'s. Any JSON reader reads whole numbers up to 2^53 back
  exactly.
- Whatever the database stores as JSON (`parameters_json`, the processing
  record's own JSON text; `environment_json`, the writer's provenance without
  its config; `attributes_json`) is kept as text, so it is sent exactly as
  captured and never decoded and encoded again.
- `root` and `rel` are the file's storage root and its path below it
  (`labclient.Roots`), `""` for a file under none of the roots mapped here.
  `artifact_id` of an output is minted at capture, or kept from an earlier
  record when the step left the file as it was; `replaces` is the id of the
  file it rewrote (`""` when none, or when the new bytes are the same). An
  input's `artifact_id` is known when this computer captured that file
  (`""` otherwise; it is resolved when the record is sent).
- `role` is the database's artifact role (`raw`, `spikes`, `lfp`,
  `waveforms`, `derived`, ...), `kind` what the file is to this toolbox
  (`raw`, `epsych`, `artifacts`, `bin`, `sorting`, `signals`,
  `threshold_spikes`, `behavior`, `nwb`).
- `digest` is the SHA-256 of `record` as `labclient.Bundles.encodeRecord` writes it.
  Sending the same bundle twice is harmless: the database keeps the digest
  with the event and answers "existing".
- A `<bundle_id>.note.json` beside a bundle says when and why it moved
  (`state`, `reason`, `at`, `host`, and `waiting_since`, when a record that
  waits was first found waiting) and what a person decided or the last
  try found (`flags`: `on_behalf` for "Send as me", `file_as_copy` for
  "File as copy", `needs_subject`, `needs_login`, `copy_differs` for a copy
  that says something else than its event, `not_sendable` for a record the
  database would refuse); a claimed bundle has a heartbeat,
  `<bundle_id>.claim.json`. The out-of-process hashes are in
  `<labclient.DB.folder()>/tools/ephys_analysis/hashing`.
- `tests/matlab/testdata/bundle_event_v2.json` of the CarasLabDB-client repository
  (`external/CarasLabDB-client`) is a complete example, checked byte for byte by its tests.

## Lab database session file (`<Name>_labdb.json`)

Path: the dataset's folder. Written by `LabCapture` the first time something
of the dataset is captured for the lab database, or by `copySessions` for a
session it copied: `format` (`ephys-labdb-session/1`), `session_id` (the
session's id in the database, the same on every record and every computer
that reads the folder), `created_at`, `subject_id` (the database subject a
person assigned the session to, `labclient.SubjectAssignDialog`; absent or `""`: the
one the folder's name gives), `recording_event_id` and
`behavior_event_id` (the copied session's events; `""` when none), `raw`
(the raw files as captured, bundle items with their ids), `phy_opened` (the
last 20 times phy was opened on the dataset's sort from the pipeline app:
`results_dir`, `at`, `person_id`, `person_email`, `os_user`, `host`) and
`curations` (what phy saved in a recorded sort, as captured:
`event_id`, `""` when the save changed no file's bytes; `sort_event_id`, the
sort's event; `results_dir`; `saved`, when phy saved; `files`, each file
looked at with its size, time, id, SHA-256 and the event that made those
bytes) and `copy_of_session_from` (the session id the folder had before
it was found to be a copy of a recording already in the database, whose
session it then took; `""` when it is not one). Not written while the
database is off here.

## Which writes are atomic

A file written atomically goes to a temporary name next to it and is renamed
once complete, so a reader never sees half of it and a crash leaves the
previous file as it was.

| Written atomically (temporary file + rename) | Written directly |
| --- | --- |
| the three `.mat` outputs (`toMat`, `spikesToMat`, `behaviorToMat`) and the session figures' data `.mat` (`writeAnalysisData`) via `EphysDataset.saveAtomically`; the unit-mapping CSV (`writeUnitMapping`); the stitched Epsych2 file; the `.nwb`; the Visualize envelopes; the `.bin` (written as `.bin.partial`, renamed once whole, `toBin`) | its JSON sidecar, `settings.json`, `<Name>_events.mat`, generated scripts, analysis figures and reports |
| through `writeJsonFile`: the dataset manifest, the artifact cache, the favorites (`<Name>_favorites.json`), `recording.json` (`writeDescriptor`), `openephys-part.json`, `recording-stitch.json`, probe maps and the derived `_excluded` / `_spaced` probes (`writeProbeMap`), `<probe>.ks4.json`, `<probe>.chanmap.json`, hardware bank entries, pipeline and analysis configs, run records, the lab database's bundles, notes and session files, `quality_metrics.json`, `<Name>_nwbinspector.json`, `<Name>_cleanup.json`, `session_manifest.json`, the scheduled copy's `schedule.json` and `last_run.json`, and the `ks4_status.json` of a run stopped from MATLAB | everything Python writes (`ks4_status.json`, `ks4_run.log`, the sorter output), and the logs appended a line at a time (`copy_schedule.log`) |
