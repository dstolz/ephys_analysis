# DatasetOutputs

`DatasetOutputs` ([source](../pipeline/@DatasetOutputs/DatasetOutputs.m)) is a
`handle` class that tracks **one dataset's processed files** and loads each
one only when you ask for it. It gives analysis scripts one way to reach the
preprocessed data, wherever the pipeline wrote it:

```matlab
out = ds.outputs();                          % from an EphysDataset
out = DatasetOutputs("D:\out\subj1_day1");   % or from a folder alone

S   = out.Extract;       % the extract files, merged (Y, info, events)
lfp = out.LFP;           % only the extract file that holds LFP
csd = out.CSD;           % the current source density, when the Signals step wrote one
u   = out.Units;         % Kilosort4 / phy sorted units
beh = out.Behavior;      % the Epsych2 session data
```

It reads no recording data. A folder of processed files copied to another
machine is enough.

`DatasetTracker` answers "what exists under this directory" for many
recordings (probe maps, `.bin` files, Kilosort4 runs). `DatasetOutputs` answers
"give me this dataset's data" for one.

## Construction

```matlab
out = DatasetOutputs(ds)                      % an EphysDataset
out = DatasetOutputs(folder)                  % Name = the folder leaf
out = DatasetOutputs(folder, Name="subj1_day1", SearchDirs="E:\exports")
out = ds.outputs(SearchDirs=..., Recursive=false, CacheData=true)
out = pipe.outputsFor(ds)                     % adds the config's step OutputDirs
out = DatasetOutputs()                        % empty; set Name / Folder, then refresh()
```

| Option | Default | Meaning |
| --- | --- | --- |
| `Name` | `ds.Name`, else the folder leaf | files must start with it |
| `SearchDirs` | none | extra folders to search |
| `Recursive` | `true` | search sub-folders of every root |
| `CacheData` | `false` | keep loaded data in memory; `clearCache()` frees it |
| `AutoRefresh` | `true` | scan on construction |

`EphysPipeline.outputsFor(d)` adds the config's `Signals.OutputDir`,
`Spikes.OutputDir` and `Export.OutputDir` to `SearchDirs`, so files written
by that config into shared folders are found as well.

## Discovery

`refresh()` scans the **roots**: `ds.outputFolder()` and `ds.Folder` for a
dataset, or the folder given, plus `SearchDirs`, listing each root once
(`listTree`; hidden folders such as phy's `.phy` caches are skipped). It lists every `*.mat` whose
name is `Name` followed by `_`, `-`, `.` or a space, skips `~*.partial.mat`
files, and classifies each file by the **variables it holds**. The suffix does
not matter, so configured `Suffix` values are found:

| Kind | Variables | Written by |
| --- | --- | --- |
| `extract` | `Y` + `info` | `toMat` (Signals step); `<...>_LFP.mat` etc. are per-type files |
| `spikes` | `detected` + `conversion` | `spikesToMat` |
| `behavior` | `behavior` + `conversion` | `behaviorToMat` (behavior step) |
| `nwb` | a `<Name>*.nwb` whose `/general/notes` JSON names `EphysDataset.exportNWB` (and this dataset), read with `h5read` | `exportNWB` (NWB 2) |
| `manifest` | `<Name>_manifest.json`, under the roots or in the recording folder the files' provenance names (`sourceFolder`) | `writeManifest` |
| `artifacts` | `<Name>_artifacts.json` | `EphysPipeline` artifact cache |

A file whose `conversion.dataset` (an `.nwb`'s notes) names a different dataset
is skipped. This separates `rec1` from `rec1_b` in a shared folder. Built from
a dataset, a file whose provenance `sourceFolder` is another recording's is
skipped too (`EphysDataset.isOwnSource`: the dataset's `Folder`, or a folder
ending with its `DatasetKey`, so the outputs of a project moved to another
drive or root still count), so of two recordings with the same name
(`mouse1/rec`, `mouse2/rec`) neither picks up the other's files. The skipped
files are listed in `Foreign`. Every file
found is listed in `Candidates` (`Kind`, `File`, `Signal`, `Modified`, `Bytes`).
When a kind has several files, **the newest wins**.

The manifest holds the dataset's tags. It lives beside the recording, and the
pipeline writes the outputs under `OutputRoot`. So `refresh()` also looks for
`<Name>_manifest.json` in each recording folder that the found files'
provenance names (`sourceFolder`). Opened alone, a folder of outputs (or an
`OutputRoot` given to the analysis app as its root) then has its tags and
associations, as long as the recording folder is on this machine. A copy of
the manifest in the output folder counts too, and the newer file wins, so a
tag edited in the pipeline app shows even when an older copy is there.

### Files that have moved: the lab database

With the [lab database](database.md) on, a kind the roots hold nothing of is
looked for in the folders the database names, when the dataset's manifest
records the step that made it (`processing.<step>`: the file was written,
and is no longer here). Those folders are the output folders of the
dataset's session (by its session file's id) that hold its present files,
copied or moved there by the pipeline's output transfer. They are searched by
the same rules as the roots: the name, the variables, the `Foreign` checks.
`pathSource` is then `"database"`, and `databaseFiles()` lists what was found
this way (the analysis run record's `fromDatabase`). A file there whose size
is not the one the database registered warns
(`DatasetOutputs:DatabaseSize`): it is not the file the database names.

The database is asked at most once a `refresh()`, for 2 s at most, and only
then. While it does not answer, nothing is added and nothing waits. It never
decides which file is read: a file found in the roots always wins.

### What was read: the read ledger

`Reads` lists every file a load read since `clearReads()` (the sort's result
files for `readUnits` and the `Units` property, the sorted data file for
`readWaveforms`), with its size and time as
first read; a read served from what `CacheData` kept counts too, once. The
manifest is left out. `EphysAnalysisRunner.run` clears it at each run and,
with the [lab database](database.md) on, gives it as the run's inputs.

Reading a file's variables and provenance opens it, which over a network
share costs a few tenths of a second a file. Two things keep that down:

- A `-v7.3` file (HDF5) is read for the variable names in its root group
  only, about ten times faster there than `whos('-file')`, which also sizes
  every variable. Other `.mat` files go to `whos`.
- **`OutputFileIndex`** keeps what was read from each file (its variable
  names, or an `.nwb`'s tool, and the dataset and `sourceFolder` its
  provenance names) on this machine, under the file's path, size and
  modification time. A later `refresh()`, in any MATLAB session, opens only
  the files that are new or have changed. The index is
  `%LOCALAPPDATA%\ephys_analysis\output_index.mat`, or the file the
  environment variable `EPHYS_OUTPUT_INDEX_FILE` names. It keeps the 20000
  files stored last. Deleting it costs only the next scan's time. A file
  that could not be read is not stored, so its warning comes again. The
  index is a [`FileFactIndex`](../pipeline/FileFactIndex.m), as is the
  index of the recordings' own files
  ([`RecordingFileIndex`](../pipeline/RecordingFileIndex.m), which keeps
  each Intan `*.rhd` header for the project scan).

The other two paths are resolved when they are read:

- **`SortingDir`**: the dataset's `sortingResultsDir()` when it holds
  `params.py`, else the manifest's `sorting.results_dir`, else the standard
  `kilosort4` layout under the roots. A hand-picked folder (the dataset's
  `SortingDir`, or `"manual"` in the manifest) stays the path in effect even
  while it is not there, so a discovered sort never replaces it; reading
  `Units` then raises `DatasetOutputs:Missing` (`not found at <path>`).
- **`BehaviorFile`**: the newest `<Name>_behavior.mat`. Until one has been
  written, it is the associated Epsych2 session: the dataset's `BehaviorFile`,
  else the manifest's `behavior.file`. Both load into the same struct.

The scan is a snapshot. Call `refresh()` after writing new outputs.

## Paths in effect, and pinning them

| Property | Kind |
| --- | --- |
| `ExtractFiles` | the newest file per signal type plus the newest combined file, newest first |
| `SpikesFile`, `NWBFile`, `BehaviorFile`, `ManifestFile`, `ArtifactsFile` | one file |
| `SortingDir` | a phy results folder |

Reading a path property returns the path in effect. **Assigning** one pins it.
Assigning `""` returns that kind to discovery.

```matlab
out.SpikesFile    = "E:\shared\subj1_spikes_v2.mat";
out.SortingDir    = "E:\curated\subj1_day1";
out.ExtractFiles  = ["D:\a\subj1_LFP.mat" "D:\b\subj1_MUA.mat"];
out.pathSource("spikes")        % "manual" | "discovered" | "dataset" | "manifest" | "database" | ""
```

## Loading

| Property | Returns |
| --- | --- |
| `Extract` | every `ExtractFiles` file merged into one `toMat`-shaped struct (`Y`, `info`, `events`, `conversion`); when two files hold the same signal the newer one wins |
| `LFP`, `MUA`, `SPIKE`, `AUX`, `CSD` | the `toMat`-shaped struct of the newest file holding that signal, with `Y` / `info` reduced to it. `out.CSD.Y.CSD` is `[nSamples x nPoints]`, µA/mm³, its points named by `out.CSD.info.CSD.labels` ([the fields](file-formats.md#the-csd-infocsd)); a file made before the CSD existed has no `Y.CSD`, and `out.has("CSD")` is false for it |
| `Spikes` | the file's variables as a struct |
| `NWB` | `file` and `notes` (the decoded JSON the exporter records); the data itself is read with pynwb, MatNWB or `h5read` ([file-formats](file-formats.md#nwb-export-ephysdatasetexportnwb-the-export-step)) |
| `Units` | `ds.readSortedUnits(ResultsDir=SortingDir)` (full unit labels), or without a dataset `EphysDataset.readPhyUnits(SortingDir)` (labels `<class><id>` only, no `subject` / `recordingStart` / `datasetKey`) |
| `Behavior` | `trials`, `info`, `meta`, `file`, `subject`, `startTime`, `nTrials` |
| `Manifest`, `Artifacts` | the decoded JSON |

Each read loads from disk again unless `CacheData` is on. A missing file
raises `DatasetOutputs:Missing`, and the message names the roots searched (or,
for a path in effect with nothing there, `not found at <path>`) and the
property to set.

| Method | Does |
| --- | --- |
| `has(kind)` | true when the file (or `params.py`) exists; `kind` is a `Kinds` value or `"LFP"` / `"MUA"` / `"SPIKE"` / `"AUX"` / `"CSD"` (`out.has("CSD")`; `out.load("CSD")` is `out.CSD`) |
| `load(kind, vars...)` | loads only the listed variables, e.g. `out.load("extract", "info", "events")` |
| `readUnits(Name=Value)` | `Units` with reader options (`Groups`, `IncludeNoise`, `Templates`, ...) |
| `readWaveforms(unitId, MaxSpikes=)` | `[W, info]`: at most `MaxSpikes` (100) of a sorted unit's spikes, picked at random (the same ones each time), on its peak channel, cut from the sorted `.bin` by `EphysDataset.readPhyWaveforms` (`W` `[nt x nSpikes]`); kept with `CacheData`. Its errors pass through (`...:NoDataFile` when the `.bin` is not there); `DatasetOutputs:NoUnit` for an unknown id |
| `signalFile(type)` | the extract file that holds a signal (`""` when none); a combined file's `info` is loaded once per path, size and modification time (until `refresh()`) |
| `analysisFiles(Signals=, Spikes=, Sorting=, SortedData=, Probe=)` | `[T, notes]`: the files [`EphysFigGenApp`](EphysFigGenApp.md) reads (see [below](#files-for-the-analysis-app)) |
| `probeFile()` | the probe `.json` of the manifest's `probe.file`; when no file is at that path (outputs copied to another machine), a file of the same name in the dataset's folder; `""` for none |
| `inventory()` | table per kind: `Property`, `Path`, `Source`, `Exists`, `Bytes`, `Modified`, `NumCandidates` |
| `prepared(signal, cols, Rate=, Filter=)` | `[Y, fs]`: columns `cols` (`[]` = all) of a signal as an analysis reads them: brought to `Rate` Hz first when it is below the rate on file (`resampled`), then filtered by `Filter`, a [`SignalFilter`](EphysAnalysisConfig.md#filtered-signals) or a list applied in order, over the whole recording. No filter on: `resampled`'s columns. With `CacheData` each filtered column is kept, by the signal's files, rate, filters and column, for the `MaxFiltered` (6) filter chains used last, an older chain's dropped (`selectChannels`' `Filter`, the analysis figures' `Source.SignalFilter` and panel `options.filter`). `DatasetOutputs:BadSignal`, `DatasetOutputs:BadColumns`, `SignalFilter:Unusable` |
| `resampled(signal, rate, cols)` | `[Y, fs]`: columns `cols` (`[]` = all) of a signal brought to `rate` Hz by `resampleSignal` (low-pass filtered first, zero phase: flat to 0.38 × `fs`, what could fold into that band at least 60 dB down); `fs` the rate reached. A rate at or above the one on file returns the columns as they are. With `CacheData` each column is kept once made, so a column read again is not filtered again (`selectChannels`' `Rate`, the analysis figures' `Source.Downsample`). `DatasetOutputs:BadSignal`, `DatasetOutputs:BadColumns` |
| `refresh()`, `clearCache()` | re-scan; free cached data |

Displaying the object shows the paths only. It never loads data.

## Files for the analysis app

`[T, notes] = out.analysisFiles(...)` lists what the analysis app needs to
analyze the dataset, for copying it to another machine (the pipeline app's
[Copy files for the analysis app](EphysPipelineApp.md#copying-files-for-the-analysis-app)
does). `T` has a row per file or folder: `Kind` (`manifest`, `behavior`,
`favorites`, `extract`, `spikes`, `sorting`, `sorted data`, `probe`), `Path`, `Base` (the
folder its place in a copy is counted from: the path below it is kept; `""`
keeps the name only, as the probe file does) and `Bytes`. `notes` says what
is missing.

| Option | Default | Lists |
| --- | --- | --- |
| `Signals` | `["LFP" "MUA" "AUX" "CSD"]` | the extract files holding them (any of `DatasetOutputs.SignalTypes`); a signal no file holds is a note, `no <TYPE> file` (AUX and CSD are signals many datasets lack: never an error); the smallest extract file is always there |
| `Spikes` | `true` | `<Name>_spikes.mat` |
| `Sorting` | `"essential"` | the sorting folder's files the unit readers use, `"all"` (the folder) or `"none"` |
| `SortedData` | `false` | the binary `params.py` names (where `readPhyWaveforms` looks for it) |
| `Probe` | `true` | `probeFile()` |

The manifest, `<Name>_behavior.mat` and, when it exists, `<Name>_favorites.json` are always listed.

## Example: a batch analysis script

```matlab
P = EphysProject("D:\experiments");
P.refresh();
for ds = P.Datasets
    out = ds.outputs();
    if ~out.has("extract") || ~out.has("behavior"); continue; end
    S   = out.load("extract", "info", "events");
    beh = out.Behavior;
    % ... S.events, beh.trials
end
```

## Tests

[`test_DatasetOutputs.m`](../pipeline/test_DatasetOutputs.m) covers classification
by variables, how decoys are rejected (name prefix, provenance, partial files),
newest-wins selection, merged and per-signal extracts, units, behavior from
the written file and from the session, pinning and `SearchDirs`, caching,
dataset mode on a small universal-format recording, and two recordings with
one name sharing an output folder (the recorded source folder decides, also
after the project moved), a hand-picked sort that is not there, and a combined
extract that changes; then `analysisFiles` (what it lists for each option, the notes, the sorted binary) and `probeFile` (the manifest's path, then the copy beside the outputs), and `readUnits` on a folder whose manifest names a probe file.
