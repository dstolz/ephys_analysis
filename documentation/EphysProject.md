# EphysProject

`EphysProject` ([source](../pipeline/@EphysProject/EphysProject.m))
is a `handle` class that discovers **many recordings** under one root folder,
wraps each one as an [`EphysDataset`](EphysDataset.md), and runs batch
operations over them. It holds shared configuration (probe, Python/conda, output
root, scale, dtype) and pushes it down into every dataset.

The GUI ([`EphysPipelineApp`](EphysPipelineApp.md)) builds one on
every **Scan**; [`EphysPipeline`](EphysPipeline.md) builds one from a config's
`Project.Root`. Both then call `refresh()`.

## Construction

```matlab
P = EphysProject(root)
P = EphysProject(root, ProbeFile=..., PythonExe=..., OutputRoot=...)
P = EphysProject(root, AutoDiscover=false)   % set config, call P.discover() later
```

| Option | Default | Meaning |
| --- | --- | --- |
| `ProbeFile`, `PythonExe`, `CondaEnv` | `""` | pushed to every dataset |
| `OutputRoot` | `""` | when set, each dataset's `OutputDir` = `OutputRoot/<Name>`; `""`: outputs next to each recording |
| `Scale` | `NaN` | pushed to every dataset; `NaN` leaves each its own recording's resolution (`EphysDataset.binScale`) |
| `Dtype` | `"int16"` | pushed to every dataset |
| `NamePattern` | `EphysDataset.DefaultNamePattern` | name pattern pushed to every dataset; its `SubjectID`, `Date` and `Time` tokens label sorted units (see [Unit labels](EphysDataset.md#unit-labels)) |
| `Recursive` | `true` | `discover()` searches every sub-folder of `root`; `false` = only `root` and the folders directly in it |
| `ReaderOptions` | `struct()` | reader options (a config's [`Acquisition` section](EphysPipeline.md#acquisition)): used by `discover()` and pushed to every dataset |
| `Manifest` | `[]` | optional shared provenance `Manifest` |
| `AutoDiscover` | `true` | run `discover()` in the constructor |

The constructor errors (`EphysProject:NoRoot`) if `root` does not exist.
`EphysProject()` with no arguments returns an empty object.

## Properties

| Property | Meaning |
| --- | --- |
| `Root` | root folder that was scanned |
| `Recursive` | whether `discover()` searches below the folders directly in `Root` |
| `Datasets` | `EphysDataset` row array, one per recording folder |
| `ProbeFile`, `PythonExe`, `CondaEnv`, `OutputRoot`, `Scale`, `Dtype`, `NamePattern`, `ReaderOptions`, `Manifest` | shared defaults |
| `NumDatasets` (dependent) | `numel(Datasets)` |

Changing a shared property after construction does **not** update existing
datasets by itself. Call `pushConfig(d)` for each dataset (or re-`discover()`).

## Methods

**`discover()`** finds every folder under `Root` that a registered
acquisition reader claims
(`EphysReader.findAllRecordingFolders`): folders that directly contain a
`*.rhd` file (Intan traditional and split layouts, since `info.rhd` matches),
folders holding a `recording.json` descriptor (the
[universal binary format](file-formats.md#universal-recording-format-recordingjson)),
Open Ephys GUI session folders (the folder holding `Record Node <id>`, found
by its `structure.oebin`, `*.continuous` or `experiment*.nwb` files; see
[Open Ephys sessions](EphysDataset.md#open-ephys-sessions)), and TDT Synapse /
OpenEx block folders (one `*.tsq` file, or `*.sev` files without one; see
[TDT Synapse blocks](EphysDataset.md#tdt-synapse-blocks)). With
`ReaderOptions.OpenEphys.Recordings = "separate"` a session with several
recordings is replaced by one part folder per recording, which the scan
creates inside the session folder.
With `Recursive` (the default) every sub-folder is searched; with
`Recursive=false` only `Root` itself and the folders directly in it can be
recordings, so `Root/mouse1/sess1` is not found.
The tree is listed once (`listTree`) and every reader picks its files from
that listing. Hidden folders (a name starting with `.`, such as phy's `.phy`
caches) are not searched, so sorted data under `Root` does not slow the scan.
One `EphysDataset` is created per folder with `AutoMetadata=false` (headers are
not parsed yet), and `pushConfig` is applied to each. When `Root` holds no
recording, its folders of pipeline outputs are the datasets instead (see
[Outputs without the recordings](#outputs-without-the-recordings)). If nothing is found,
`Datasets` is emptied and a warning is issued (`EphysProject:NoData`).

**`report = refresh(Name=Value)`** runs, for every dataset (or the
`Datasets=` indices):

1. `refreshMetadata()`: header-only metadata (Fs, channels, duration). What
   `IntanReader` reads from each `*.rhd` file is kept on this machine
   ([`RecordingFileIndex`](EphysDataset.md#the-index-of-recording-files)),
   so only the files new or changed since the last scan are opened;
2. `applyManifest()`: restore the probe, channel exclusions, tags, manual artifact
   periods, sorting and behavior associations from
   `<Folder>/<Name>_manifest.json`, as recorded, also while their files are
   not there; then, when no behavior file is recorded,
   `associateFolderBehavior()`: the dataset takes the one Epsych2 session file
   in its own folder, which is where the app's Copy tab puts it;
3. `writeManifest()`: rewrite the manifest with the fresh metadata.

A dataset without its recording (`hasRecording()` false: a folder of
pipeline outputs) takes its metadata from those outputs and is neither
searched for an Epsych2 file nor given a manifest: refreshing writes nothing
into a folder of outputs, which is often a backup.
A manifest that is there but cannot be read (not JSON, or an unknown schema)
is neither applied nor rewritten: it is left as it is, and the report says so.
This is what the GUI's Scan does and what `EphysPipeline` and generated scripts
call, so headless runs and the app agree on the state of each dataset. Options:
`Datasets` (indices, default all), `ApplyManifest`, `WriteManifest` (default
true), `Force` (re-parse cached
headers: those a dataset already holds, and those the `RecordingFileIndex`
holds of an unchanged file), `ProgressFcn(i, n, name)`, `CancelFcn()`, `NewTags` (tags given
to each dataset whose first manifest the refresh writes: one no refresh has
seen before; default none). `NewTags` is read like a manifest's tags: an
entry that is no valid tag, and those past 12, are left out with the warning
`EphysProject:refresh:NewTags`. The app's Scan, `EphysPipeline` and the
standalone script pass `Project.NewDatasetTags` when `Project.AutoTag` is on.
Failures warn and are
recorded in the returned table (`Dataset`, `Key`, `Metadata`, `Manifest`,
`New`, `Message`; one row per dataset refreshed; `New` is true for a dataset
that had no manifest and has one now) instead of interrupting the loop.
Tags in a manifest that are not valid are dropped by `applyManifest` with the
warning `EphysDataset:applyManifest:Tags`; its text goes into that row's
`Message` (the Scan alert lists it), the row's `Manifest` flag stays true,
and the file is rewritten without them ([Tags](EphysDataset.md#tags)).

**`pushConfig(d)`** copies `ProbeFile`, `PythonExe`, `CondaEnv`, `Scale`,
`Dtype`, `NamePattern`, `Manifest`, the dataset's key (`DatasetKey`, saved
with its sorted units) and `OutputDir` (`OutputRoot/<Name>`, or `""`,
outputs next to the recording, without an `OutputRoot` or for a dataset
without its recording, whose outputs are in its own folder)
into one dataset. This **overwrites** that dataset's `ProbeFile`. The GUI and
the pipeline deliberately avoid calling it after scanning so per-dataset probe
assignments survive (`EphysPipeline.applyConfigToDatasets` sets everything
except `ProbeFile`, `SortingDir` and `BehaviorFile`).

### Dataset keys

Dataset names are folder leaves and need not be unique (`mouse1/sess1` and
`mouse2/sess1`). Every place that has to name a dataset durably (the pipeline
config's selection, the refresh report, the GUI table) uses the
**root-relative key** with forward slashes instead.

| Method | Returns |
| --- | --- |
| `datasetKey(i)` | the key of dataset `i` (`"mouse1/sess1"`) |
| `datasetKeys()` | every key, in `Datasets` order |
| `findByKey(keys)` | the index of each key (0 when not found) |
| `EphysProject.relativeKey(root, folder)`, `EphysProject.normalizeKey(s)` | statics: build / normalize a key |
| `d = dataset(idxOrName)` | one dataset by index or by `Name` (the **first** match; `EphysProject:NoSuchDataset` if the name is not found) |
| `dt = tracker(idxOrName)` | `dataset(idxOrName).tracker()`, the [`DatasetTracker`](DatasetTracker.md) inventory of that dataset's output folder |
| `T = unitIdentities(Among=, NamePattern=)` | one row per dataset (`Key`, `Name`, `Subject`, `RecordingStart`, `LabelSuffix`, `Status`, `Message`): how its sorted units are labeled. `Status` is `ok`, why the name cannot label units (`pattern`, `nomatch`, `subject`, `datetime`), or `collision` when another dataset in `Among` (default: all) has the same subject and start minute. `NamePattern` overrides each dataset's own |

### Batch operations

**`T = gatherMetadata(Force=false)`** calls `refreshMetadata` on every dataset
whose `Fs` is still `NaN` (or on all of them with `Force=true`). It returns one
table row per dataset with `Name`, `Folder`, `NumFiles`, `NumChannels`, `Fs`,
`Duration`, `AcqDate`, `Tags`, a `var_<name>` column per dataset variable (see below), `ChannelNames`, `HasProbe` (`ProbeFile` is set and
exists), `BinExists`, `HasKilosort` (the dataset's tracker has a run with
`spike_clusters.npy`). `Tags` is the dataset's [tags](EphysDataset.md#tags) as one
string joined with `;` (`TagSet.ExportDelimiter`), `""` when it has none, so
the table writes to CSV unquoted; `TagSet.fromText(s, ";")` gives the set back.
The dataset's variables (`EphysDataset.Variables`) follow `Tags`, one column per
variable named `var_<name>` (`var_probeDepth`): a number column when every
dataset's value is a number, a string column otherwise, with the variable's label
and units in the table's `VariableDescriptions` and `VariableUnits`
(`DatasetVariables.columns`); no column when no dataset has a variable. When
datasets hold a variable in different units, the values are not converted: a
warning (`DatasetVariables:MixedUnits`) names it and `VariableUnits` lists
the units (`"µm, mm"`).

**`infos = toBinAll(Name=Value...)`** calls `toBin` on every dataset, passing
all arguments through to `EphysDataset.toBin`. An error on one dataset is caught,
reported as a warning (`EphysProject:toBinFailed`), and the batch continues.
Each element of `infos` has `Name`, `info` (the `toBin` struct, or `[]` on
failure) and `error` (`""` on success).

For everything else (sorting, derived signals, spikes,
exports) use [`EphysPipeline`](EphysPipeline.md), which loops over the
project's selected datasets with a config, or loop over `P.Datasets` yourself.

## Outputs without the recordings

A root that holds no recording but the pipeline's outputs, such as a copy or
backup of an `OutputRoot`, is a project of its own with no configuration:

```matlab
P = EphysProject("S:\backup\EXTRACT");   % warns EphysProject:OutputsOnly
P.refresh();                             % metadata from the outputs; writes nothing
T = P.gatherMetadata();
out = P.Datasets(1).outputs();           % DatasetOutputs
u = out.Units;  S = out.Extract;  b = out.Behavior;
```

When `discover()` finds no recording, it looks for folders laid out as the
pipeline writes `<OutputRoot>/<Name>`
(`EphysProject.findOutputFolders(root, recursive)`). Such a folder holds a
`.mat`, `.npz` or `.nwb` named after it (its name, then `_`, `-`, `.` or a
space), its `<name>_manifest.json` or `<name>_artifacts.json`, or a sort run
folder (`kilosort4` or `si_<sorter>`) with a `params.py`. Only names are
compared; no file is opened. Each folder becomes a dataset, with a warning
(`EphysProject:OutputsOnly`). A root that holds any recording is scanned as
usual, and its folders of outputs are not datasets.

A version folder `<name>_v<n>`, where the pipeline's output transfer puts a
dataset's copies beside an earlier copy
([Copying the outputs elsewhere](EphysPipeline.md#copying-the-outputs-elsewhere)),
counts too when its files are named after `<name>`: the dataset is `<name>`
(`EphysProject.outputFolderName(folder)`, which `DatasetOutputs(folder)` uses
as well), so its files are found and its units labeled from that name. Its
key keeps the folder's name (`m1/rec_v2`), so the two copies are two
datasets, and the source folder that its files' provenance names is matched
without the `_v<n>`. A folder whose own files carry the `_v<n>` keeps it.

These datasets have no reader (`hasRecording()` is false):

- `refreshMetadata()` takes `Fs`, `NumChannels`, `ChannelNames` and `Duration`
  from the `info` saved with the derived signals (only that variable is
  read). Without an extract file they stay `NaN`.
- Their `OutputDir` stays `""` whatever the `OutputRoot`, because their outputs
  are in their own folder.
- `refresh()` writes no manifest and looks for no Epsych2 file there.
- [`DatasetOutputs`](DatasetOutputs.md) still matches each file to its
  dataset. The source folder that the file's provenance names (on the original
  drive) ends with the dataset's key.
- Nothing that reads a recording can run on them. The pipeline's signals,
  spike and sorting steps skip them ("no recording files").

A sort in an `si_<sorter>` folder is the dataset's sorted output once its
`Sorter` names that sorter (`d.Sorter = "lupin"`); `kilosort4` is the default.

The analysis module's `"project"` source works the same way, so an analysis
config can use a copy of the output root as its `Root` too.

## Example

```matlab
P = EphysProject("D:\experiments", OutputRoot="D:\sorted");
P.refresh();                              % headers + manifests
T = P.gatherMetadata();                   % one row per dataset
i = P.findByKey("mouse1/sess1");
P.Datasets(i).ProbeFile = "C:\src\ephys_analysis\pipeline\probes\H64LP_4x16lin_probemap.json";
P.Datasets(i).writeManifest();

% run a config over the project (see EphysPipeline.md)
cfg = EphysPipelineConfig.load("D:\experiments\pipeline.json");
pipe = EphysPipeline(cfg, Project=P, Refresh=false);
pipe.run(Steps=["signals" "spikes"]);
```
