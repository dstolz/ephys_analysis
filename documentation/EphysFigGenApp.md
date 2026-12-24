# EphysFigGenApp

`EphysFigGenApp` ([source](../analysis/@EphysFigGenApp/EphysFigGenApp.m))
is the GUI for quick-look figures of datasets the pipeline has processed.
A *figure* puts panels of different types (a raster flush above its PSTH
above the LFP of the same unit, a heat map, a probe map, a unit-by-unit
correlation matrix, ...), each placed freely on the page, for one unit, a channel or the dataset.
Every figure can be aligned to any digital line, and trials can be filtered
and grouped by Epsych2 parameters such as `Depth`. The app previews a figure
one observation at a time (`figureCompute` and `renderFigure`), then
generates it for every observation of the ticked datasets, or once across
several datasets (a color per session or per subject, or a mean with an
error band across sessions): the [Figures tab](#figures-tab). The figures are
written as PNG / EPS / SVG / PDF files and collected into an HTML and / or
PDF report.

The app edits one [`EphysAnalysisConfig`](EphysAnalysisConfig.md) (saved as
JSON) and draws it with an `EphysAnalysisRunner`
([Analysis](EphysAnalysis.md#runner)). It computes nothing itself: its
previews, plans and runs are the runner's `computeFigure`,
`computeSessionFigure`, `plan` and `run`, so a preview is what a run or a
[generated script](EphysAnalysis.md#scripts) draws. Its
[spectral panels](EphysAnalysisConfig.md#spectral-panels) (power spectrum,
spectrogram, coherence) compute multitaper spectra and coherence of signals and
spike trains straight from the extracts and units, and its
[phase coherence panel](EphysAnalysisConfig.md#phase-coherence-panels) the
inter-trial phase coherence (ITPC) of a signal, and its
[STRF panel](EphysAnalysisConfig.md#strf-panels-torcs-and-dynamic-moving-ripples) a
unit's spectrotemporal receptive field from TORC or dynamic moving ripple
stimuli made by stimgen. For anything further, the
[EphysDatasetBrowser](EphysDatasetBrowser.md#the-post-processing-script) makes the inputs
of Chronux, FieldTrip and other toolboxes. There are five
tabs: Data, Alignment, Figures, Export and Log.

<!-- wiki: More on those toolbox inputs: [Analysis toolbox exports](Analysis-Toolbox-Exports). -->

<!-- wiki: ![The analysis app, Figures tab, previewing a unit's raster over its PSTH grouped by Depth](images/analysis-figures-tab.png) -->

This page is the reference for every control. New to the app? Start with
the [analysis app guide](analysis-app-guide.md).

## Quick start

On the [synthetic test project](EphysPipelineApp.md#synthetic-test-project)
after a pipeline run:

```matlab
addpath_nogit('C:\src\ephys_analysis')     % pipeline + analysis (see INSTALL.md)
EphysFigGenApp("D:\EPHYS_synthetic")     % a project root processed by the pipeline
```

1. **Data**: the project is scanned when the app opens; click a row in the
   datasets table to make it the **active dataset**.
2. **Alignment**: align to `Stim` onset (first per trial) and set **Group
   by** to `Depth`. The summary on the right counts the epochs in each
   group, and the epoch diagram beside it draws how they are cut.
3. **Figures**: press **Add** under the figure tree for a blank figure, and
   in the **New panel** window pick its first panel: the saved figure
   *Raster over PSTH* (a unit's raster flush above its PSTH), or a type (a *Raster*, say, following
   the observed unit). **New panel...** in the Layout section puts another
   panel next to the selected one (a *PSTH* **Below** the raster, an LFP
   trace of the unit's channel below that), the figure's id following what
   it holds (*Raster+PSTH+Continuous units+LFP*), and a
   panel's rows change what it draws: a firing rate panel over the response
   window (`RespWindow` onset → offset, set in the panel's own event
   reference and epoch window), a tuning curve (parameter `Depth`), a heat
   map, a probe map or a unit correlation. The preview draws the
   observation picked over it on the active dataset.
4. **Export**: tick png / svg / pdf, press **Run**, then **Open report**.
5. **File → Save config** keeps the setup; **File → Generate script →
   Standalone** writes a script that draws the same figures without the
   app.

A figure the dataset cannot draw shows a "cannot draw" sign instead of
drawing; point at it or click it to read why (no sorted units, no LFP
extract, no paired trials, ...): see
[Why is my figure skipped?](#why-is-my-figure-skipped)

## Launching

| Call | Opens |
| --- | --- |
| `EphysFigGenApp` | the last config (preference `LastConfigFile`), else the defaults |
| `EphysFigGenApp("D:\EPHYS")` | the last config with its source switched to project mode on that root, scanned (with no last config, a new quick look config) |
| `EphysFigGenApp("D:\EPHYS", OutputRoot="E:\out")` | the same with the project's output root. `NamePattern=` and `Recordings=` (`"concatenate"`, `"separate"`, `"single"`) are taken too |
| `EphysFigGenApp("D:\EPHYS", Datasets=["subj1/day1" "subj1/day2"])` | the same with only those datasets selected (root-relative keys; `Source.Selection = "list"`): every dataset is listed, but only these are ticked to run, and the first of them is active; one dataset names the config. The pipeline app's Tools panel opens it this way |
| `EphysFigGenApp("D:\out\subj1_day1")` | a folder holding `<Name>_manifest.json` or `<Name>_extract*.mat` is one dataset's output folder: the last config with its source switched to folders mode with that folder, scanned (with no last config, a new quick look config) |
| `EphysFigGenApp("am.json")` | that analysis config as it is (its source scanned when it exists) |
| `app = EphysFigGenApp(...)` | the same, keeping a handle |
| `app = EphysFigGenApp.current()` | nothing: the handle of the app that is open (empty when none is), for [the command line](#from-the-command-line) |
| `EphysFigGenApp(..., Splash=false)` | the same without the startup window |

The detection is in `openSource`. Opened on a folder, the app takes its
last config again (preference `LastConfigFile`), its figures, defaults and
export settings as they are, and puts the folder's source in place of the
config's own. The Data tab's filter, **Downsample...** rates and
**Filter...** settings stay with the config. The title marks the config
unsaved and the status bar says so, since **Save** would write the new
source to that file (**Save As** leaves the file as it was). With no last
config, or one that cannot be read or shown (the status bar and the Log say
why), it makes a new config named after the folder (`<folder> quick look`,
or after the one dataset of `Datasets=`) with no figures yet.

A config file that holds a value its control cannot take (`Export.Dpi`
outside 10 to 2400, `Report.Dpi` outside 10 to 1200, `Export.FigureSizeCm`
outside 2 to 200, for example) is not opened: an alert says so and the
window keeps the config it had (at startup, a new one). Correct the value
in the file and open it again. In a script, `cfg.validate()` warns of such
a `Dpi` or `FigureSizeCm`.

**Startup window.** While the app starts, a small window in the middle of
the screen shows its name, its version (the release, the commit and the
commit's date and time), whether a newer version is on GitHub (asked once a
session in the background: [Newer version](EphysPipelineApp.md#launching)),
the step under way (each tab
built, the preferences, the config opened, the scan, the first dataset
loaded) and a progress bar, above all other windows (MATLAB's included,
without taking the focus); the main window is built hidden and shows when
it is ready, and alerts raised meanwhile show on it then. `Splash=false`
starts without the small window, the default under `matlab -batch`. Most of
a start is MATLAB making the window's components (the Figures tab holds
three quarters of them), so the hidden window is laid out once, when it
shows, with the Data tab's contents alone: each other tab is laid out the
first time it is shown (the Figures tab takes a few seconds then), and the
Alignment tab's epoch count and diagram are drawn then too. A
config's project root on a network share that does not answer within 5 s
is not scanned when the config opens (the status bar says so): **Scan** it
once it can be reached. Until then the config keeps its own ticks: the
datasets listed are still the last scan's, and their **Run** ticks are not
taken into it (when they are the same root's, its own selection ticks them;
the datasets it ticks that the last scan did not list are named on the
status bar, *... are not among the datasets listed (the last scan) ...*, and
in the Log, and stay in its selection, so **Save** keeps them, until a
scan; meanwhile **Run**, **Plan**, **Generate selected figure** and **Test
report** stop with an alert to press **Scan**: a run would leave them out
while its record names them).

**From the pipeline app.** Its **File → Open analysis app...** opens this
app on the project root, output root, name pattern and Open Ephys recording
mode set there (its Tools panel, on the datasets chosen), with this app's
last config and figures as above; without a project root, on the last
config as it is.
The analysis app's **File → Open pipeline app** goes the other way. The two
apps share no state: each keeps its own config.

**On another computer.** The pipeline app's **File → Copy files for the
analysis app...** copies just the files this app reads (manifest, behavior,
signals, detected spikes, sorted units, probe file) for the ticked datasets
into `<folder>\<subject>\<session>`
([details](EphysPipelineApp.md#copying-files-for-the-analysis-app)). Open
that folder here as a project root: `EphysFigGenApp("<folder>")`.

## Tabs

### Data tab

<!-- wiki: ![Data tab: a scanned synthetic project and the active dataset's lines and parameters](images/analysis-data-tab.png) -->

The left side says where the datasets are; the right side describes the
active dataset.

| Control | Effect | Config field |
| --- | --- | --- |
| **Config name**, description | the config's name (the report's title by default) and a free-text description | `name`, `description` |
| **Datasets from** | *a pipeline project (root folder)* or *output folders* | `Source.Mode` |
| **Project root**, **Browse...** | the folder the pipeline scans (project mode) | `Source.Root` |
| **Output root**, **Browse...** | the project's output root; blank = outputs next to each recording | `Source.OutputRoot` |
| **Name pattern** | dataset-name tokens, as in the pipeline config | `Source.NamePattern` |
| Open Ephys drop-down | *join recordings*, *one dataset per recording* or *single recording*: what an Open Ephys session with several recordings is, as in the pipeline config's `Acquisition.OpenEphys.Recordings` | `Source.Recordings` |
| **Output folders**, **Add...** | one dataset output folder per line (folders mode), for a machine that holds only the processed files. A folder listed twice counts once | `Source.Folders` |
| **Signals**, **Downsample...** | the rate each signal (LFP, MUA, SPIKE, AUX, CSD) is brought to before any figure reads it ([below](#downsampling-signals)). The row says the rates set (*every signal at its rate on file*, or *downsampled: LFP 250 Hz, AUX 100 Hz*), and the button is amber while one is | `Source.Downsample` |
| **Filters**, **Filter...** | the filter each signal is read through by every figure: an EEG band, a line-noise notch, a low- or high-pass ([below](#filtering-signals)). The row says the filters on (*no signal filtered*, or *filtered: LFP Theta 4-8 Hz (the others as recorded)*), and the button is amber while one is | `Source.SignalFilter` |
| **Scan** | builds a new runner, which finds the datasets (and holds the data it loads). A modal dialog shows it after startup (the splash does at startup): the root, dataset i of n and the time left, then the favorites, the notes and the first dataset. **Cancel** stops it while the datasets are read; the old list stays. Datasets the config ticks that the scan does not find are named on the status bar (*1 dataset(s) ticked in the config were not found, so they are not ticked: ...*) and in the Log. A config of output folders saved by an older version may hold a project's dataset keys as its selection (they name no folder; such a config ran every folder): every folder is ticked, as it ran, and the status bar and the Log say so. A root with no processed recordings says *No processed recordings under ...* on the line under **Scan**, also when the source comes back to it. After a change of the root, output root, name pattern, Open Ephys mode or output folders, the line under it reads *The source changed: Scan to list its datasets.*, and **Run**, **Plan**, **Generate selected figure** and **Test report** stop with an alert that says to press **Scan** first: the datasets listed are the old source's. The Run ticks, the filter, **Downsample...** and **Filter...** are no change of the source. The line comes back when the source is the one scanned again | |

Match the project settings to the pipeline config that wrote the outputs,
or the datasets' files are not found. Opening the app from the pipeline app
copies them.

**The datasets table**, one row per dataset found:

| Column | Meaning |
| --- | --- |
| **Run** | tick the datasets a run uses. The ticks are saved in the config, in either mode: all ticked is `Selection = "all"`, otherwise `"list"` with the ticked keys (project mode: root-relative keys; folders mode: the folders). A scan ticks what the config's selection names (a key as `EphysProject.findByKey` finds it, case ignored on Windows; in folders mode a list of a project's keys, which names no folder, ticks every folder: `EphysAnalysisRunner.selectedFolders`), and a scan of the same source again keeps the ticks; the generated scripts run the ticked datasets alone. Switching between project and output folders starts again from every dataset ticked |
| **★** | the dataset is starred: tick it to star the dataset, clear it to unstar it ([Favorites](#favorites)). Written at once beside the data, never into the config |
| **✎** | the dataset has a note. Click it to make the dataset active and open its note in the notepad ([Notes](#notes)) |
| **Name**, **Key** | the dataset's name and key (the root-relative folder, or the output folder in folders mode) |
| **Subject**, **Date** | the dataset's `SubjectID` from the name pattern, and the day it was recorded (a project's recording start, else the date in the name) |
| **Tags** | the dataset's [tags](EphysDataset.md#tags), `, `-joined (read only: tags are edited in the pipeline app's Project tab). From the manifest beside the data, read once per dataset, not the whole source. They also appear in the report (after the dataset's name, and the *Recording* table's **Tags** row) and in the sessions and population exports ([Tags](EphysAnalysis.md#tags)) |
| **Variables** | the dataset's [variables](EphysDataset.md#variables) in one line (`probeDepth = 1200 µm; cohort = 3`). Click the cell to edit them (`VariableDialog`, a row per dataset and a column per variable); right-click the table, **Variables...**, for the selected rows' (else the active dataset's). OK writes what you edited to the manifests (a variable recorded or changed elsewhere since the dataset was read stays) and the sources loaded take the new values (`src.variables`, `src.variableInfo`). **View manifest...** (same menu) opens the dataset's manifest in the manifest viewer, where its Variables tab says when each changed |
| **LFP**, **MUA**, **Spike band**, **AUX**, **CSD** | ✓ when that signal's extract exists (**Spike band** is the `SPIKE` signal; **CSD** is the current source density the pipeline's Signals step estimated, which a dataset gets only when its probe has a column of 3 or more sites). Which files exist is checked once per scan (each check is a network round trip over a share, and the table is filled on every star, note, tick and filter edit): a file that appears or goes away is noticed at the next **Scan** |
| **Units**, **Detected** | the sorting folder holds sorted units; the spikes file holds threshold detections |
| **Behavior** | `<Name>_behavior.mat` exists |
| **Trials**, **Pairing**, **Duration (s)** | once the dataset has been loaded (making it active loads it): the number of trials, the pairing (its recorded status, `paired`, or `not paired`) and the recording's length |

Click a row to make it the **active dataset**: the Alignment and Figures tabs
preview it. After a scan the first ticked dataset is active. Their **Dataset**
drop-downs list the ticked datasets only (every dataset when none is ticked),
and the active one when it is not ticked, and follow the Run ticks. Click a header to
sort the rows (by Subject or Date, say); the sort is kept as the table is filled
again, for a tick or a new active dataset, until the app closes, and right-click
→ **Clear sort** returns to the scan order. Ticks and clicks go to the row's own
dataset in any order. Every other table in the app (the active dataset's
inventory, lines, parameters and units, the alignment's trials, the issues and
the results) sorts on a header click too.

**The filter**, the two rows above the table, shows only some datasets. It is
the [Dataset browser](EphysDatasetBrowser.md#the-filter)'s filter
([`datasetFilter`](../pipeline/datasetFilter.m)):

| Control | Effect |
| --- | --- |
| **Subject** | *(any)*, a subject from the list (the subjects in use), or several typed, comma-separated; `*` and `?` are wildcards and case is ignored; a term must match the whole subject. Any other character, a regular-expression one such as `.` or `(`, stands for itself. A dataset without a subject (its name does not match the name pattern) shows only under *(any)* |
| **not** (after Subject) | leave these subjects out (the same matching) |
| **Search** | words separated by spaces. Every word must appear, case ignored, in the dataset's name, key, subject or tags. Applied when you press Enter or leave the field |
| **Tags**, *any of* / *all of* | *(any)*, a tag from the list (the tags in use), or several typed, comma-separated: the datasets holding at least one of them (*any of*) or every one (*all of*). A term that is no valid tag matches nothing |
| **not** (after Tags) | leave out the datasets holding any of these tags. A dataset with no tags is never left out by it |
| **Tick shown only** | ticks **Run** for the datasets shown and clears it for those the filter hides; with no filter on, ticks every dataset |
| **Untick all** | clears **Run** for every dataset, shown or hidden |

With several set, a dataset must pass all of them. The filter is the table's view only:
a hidden dataset keeps its **Run** tick, and a run uses every ticked dataset,
shown or not. While a filter is on, the line above it (right of the scan's
count) says *showing k of n* and, when
hidden datasets are ticked, *(m ticked hidden)*; **Tick shown only** makes the
ticks match what shows. The filter is saved with the config
([`Source.Filter`](EphysAnalysisConfig.md#source)): a change to it marks the
config unsaved, and opening the config sets it again.

**Active dataset**, on the right:

- the size and rate of each signal extract (and the lower rate the figures
  read it at, when **Downsample...** sets one) and the recording's length; an extract
  larger than `PreviewMaxMB` (500 MB by default) is read for a preview only
  when **Preview** is pressed on the Figures tab;
- **Files**: what `DatasetOutputs.inventory` found (kind, exists, source,
  file);
- the digital lines: each line's interval count, mean length, first and
  last onset (s) and whether it is inverted. The event lines are these, or
  `Trial`;
- the behavior: subject, trials, the trial line they are paired with and
  the pairing flags, and the responses;
- the parameters: every trial column but the pairing's times and samples,
  with their values (the first 12). These are what trials can be grouped,
  filtered and tuned by;
- the sorted units by class and shank, with their spike counts.

#### Downsampling signals

**Downsample...** opens the *Downsample signals* window
([`DownsampleDialog`](../analysis/DownsampleDialog.m), the dataset
browser's): a row per signal with its rate on file in the active dataset
(after a scan), a field for the rate to bring it to (blank keeps the rate on
file), and the band that passes unchanged. The signals the enabled figures
read are in bold; the others say *(no figure reads it)*. **Rates on file**
clears every field; **OK** keeps the rates (the config is then unsaved),
**Cancel** changes nothing. No scan is needed: the figure preview computes
again at the new rate, and Run, Generate and the generated scripts use it.

Each signal is low-pass filtered before it is downsampled, so nothing above
the new Nyquist frequency folds back into it: content up to 0.38 × the new
rate passes unchanged. Pick a rate at least 2.6 × the highest frequency you
study (an LFP at 250 Hz is flat to 95 Hz). Only the channels a figure reads
are filtered, each once while the datasets stay scanned.
[Downsampled signals](EphysAnalysisConfig.md#downsampled-signals) has the
filter's details. **Validate** warns when a spectral panel's `fpass` runs
past the band a downsampled signal keeps unchanged.

#### Filtering signals

**Filter...** opens the *Filter signals* window
([`FilterDialog`](../analysis/FilterDialog.m)) on a filter per signal: the
**Signal** drop-down picks the one shown (each says its filter, and those no
enabled figure reads say so). Every figure then reads that signal through
it: **each channel's whole recording is filtered, and then cut into
epochs**, so no epoch has an edge of its own. A panel can add a filter of
its own (the Figures tab's Analysis section, **Filter...**), which runs
after this one.

The window, the same for a panel's filter:

| Part | What it does |
| --- | --- |
| **Start from** | *No filter*, *Custom (your settings)*, the EEG bands (*Delta* 1-4 Hz, *Theta* 4-8 Hz, *Alpha* 8-13 Hz, *Beta* 13-30 Hz, *Low gamma* 30-60 Hz, *High gamma* 60-150 Hz), *Ripple* 150-250 Hz, the line-noise notches (*60 Hz*, *50 Hz*) and your saved filters (*(saved)*). Picking one fills the settings; a change of its band makes it *Custom* |
| **Save** (with a name typed above it), **Delete saved filter** | keep the settings as one of your filters, listed in every config and app ([`SignalFilter.save`](EphysAnalysisConfig.md#filtered-signals)); a saved filter of the same name is replaced. Delete forgets the saved filter picked, and leaves its settings as *Custom* |
| **Passes**, **Cutoffs (Hz)** | *Band-pass*, *Band-stop (notch)*, *Low-pass* (the high cutoff) or *High-pass* (the low cutoff) |
| **Design**, **Order** | *Butterworth*, *Chebyshev I*, *Chebyshev II*, *Elliptic* or *FIR (Hamming window)*; an IIR order of 1 to 20 (a band filter has twice as many poles), an FIR's order (0 = automatic: 3 cycles at the low cutoff, or at the band's width when narrower) |
| **Ripple (dB)**, **Attenuation (dB)** | Chebyshev I and elliptic: the passband ripple; Chebyshev II and elliptic: the stopband attenuation (grayed out for the other designs) |
| **Phase** | *Zero-phase (acausal: no delay)*: an IIR filter runs forward then backward (its gain squared), an FIR once with its delay taken out. *Causal (forward only: delayed)*: as a recording system filters, each sample from the past alone |
| **Draw at (Hz)** | the rate the response is drawn at: the rate the figures read the signal at in the active dataset (after **Downsample...**), when the datasets are scanned; 1000 Hz otherwise |
| the plots | the gain as applied, in dB over a log frequency axis (the passband shaded, the cutoffs dashed, −3 dB dotted), and the impulse response: a causal filter's is 0 before the impulse, a zero-phase one's symmetric about it |
| under them | the filter in words, an FIR's taps, a causal filter's delay in its passband; in red what is wrong (a cutoff at or above the Nyquist frequency of the rate drawn at, a low cutoff above the high one) |

**OK** keeps the filters (the config is then unsaved) and refuses one that
cannot run at the active dataset's rate; **Cancel** changes nothing. No scan
is needed: the figure preview computes again, and Run, Generate and the
generated scripts use the filters. Only the channels a figure reads are
filtered, each once while the datasets stay scanned. A filter that cannot
run on a dataset (its rate is lower than the active one's, say) skips the
layer with the reason. [Filtered signals](EphysAnalysisConfig.md#filtered-signals)
has the details.

### Alignment tab

<!-- wiki: ![Alignment tab: Stim onset, first per trial, grouped by Depth, with the epoch count per group](images/analysis-alignment-tab.png) -->

Edits the config's **Defaults**: the event reference, epoch window and
trial selection that every figure uses unless it sets its own on the Figures
tab. [EphysAnalysisConfig](EphysAnalysisConfig.md#defaults) explains each
field; in short:

**Event reference (align to)** (`Defaults.EventRef`)

| Control | Meaning |
| --- | --- |
| **Line** | the digital line to align to: the active dataset's lines are listed, and one can be typed. `Trial` is the paired trial line (`TrialOnset` / `TrialOffset`) |
| **Edge** | `onset` or `offset` of each interval |
| **Which**, **n** | the `first`, `last`, `all` or `nth` interval: per trial in trial scope, over the whole recording in recording scope |
| **Scope** | `trial`: the line's intervals whose edge lies inside a selected trial; `recording`: every interval; `auto`: trial when the dataset has paired trials, else recording |
| **Offset (s)** | added to every event time |
| **Length (s)** | keep the intervals whose length lies in this range (`0` to `Inf`) |
| **Stitch gaps (s)** | intervals of the line at most this far apart become one, from the first onset to the last offset: a sensor's dropouts within one visit. `0` = off (`stitchGapSec`) |
| **Refractory** | seconds: an interval that starts less than this after the interval before it ends is dropped, so a brief re-entry is not a new event and the interval before keeps its offset. After the stitching, before **Length (s)**. The figure's event rows and marks of the same line are drawn the same way. `0` = off (`refractorySec`: [stitching and the refractory period](EphysAnalysisConfig.md#stitching-and-the-refractory-period)) |
| **Time range (s)** | keep the events in this range, from the trial onset (trial scope) or the recording start |
| **Shift by**, **unit** | a trial parameter whose value on each event's trial is added to the event, in ms (default, as Epsych2 stores times) or s: *RespWindow onset* shifted by *RespLatency* is the response. The trials without a value (misses) are left out, and the count says how many (`offsetParam`, `offsetParamUnit`) |
| **Sequence**, **Edit...** | the events that must (or must not) follow each event above, shown as e.g. *then Trough onset*; *none* by default (`sequence`, `alignStep`: [event sequences](EphysAnalysisConfig.md#event-sequences)). **Edit...** opens the *Event sequence* window (below) |

**Event sequence window.** It starts at the panel's **Line** and **Edge**
and lists the steps after it in a table: **Then** (*followed by* or *not
followed by*), **Line**, **Edge**, **n** (the nth such event), **Within
(s)** (how long after the event before; *Inf* = any time before the next
trial), **Min / Max length (s)** (count only intervals of this length),
**Stitch gaps (s)** and **Refractory (s)** (the step's line cleaned first,
as the panel's two fields of those names clean its own: a step *followed
by Platform offset* with **Refractory (s)** 0.5 does not take a re-entry
within 0.5 s of an exit as a new visit).
**Add step**, **Remove step**, **Up** and **Down** edit the list (select a
row first). **Align to** picks the epoch's event: the start, a *followed
by* step, or *the last step* (default). **Apply** checks the sequence and
keeps it; **Cancel** drops it. Each step looks for its event after the event
before it: the start, or the last *followed by* step's event. With paired
trials, no step looks past the next trial's onset. An event whose sequence
does not complete is left out, and the count on the right says how many
(*"; N the sequence did not follow"*).

To draw a PSTH around the first Trough onset after each CR trial: **Line**
*Trial*, **Edge** *offset*; **Sequence** *then Trough onset* (Edit...,
**Add step**, Line *Trough*, Edge *onset*); **Response** *CR* in the trial
selection. The trial selection goes by the trial that ended, so the epochs
are the CR trials that a Trough onset follows, each aligned to that
Trough onset.

**Epoch window** (`Defaults.Window`)

| Control | Meaning |
| --- | --- |
| **Mode** | `fixed: [t0+pre, t0+post]`, or `between: [t0+pre, stop+post]` for a period of varying length that ends at a stop event |
| **Pre (s)**, **Post (s)** | the window's edges, in seconds from the event: a negative **Pre** is before it (`-0.2`: 0.2 s before), **Post** after it (in between mode, `post` from the stop event). A hint under the two says so |
| **Stop event**, line, edge, **Stop which**, **n**, **Stop scope** | the event that ends each epoch, the first (or chosen) one after the epoch's event. Required in between mode; in fixed mode it is still marked on PSTHs and rasters and can mask a PSTH |
| **Stop shift by**, **unit** | a trial parameter added to the stop event, from the epoch's trial: with the event at Stim onset and the stop at *RespWindow onset* shifted by *RespLatency*, each raster row marks its response and can be sorted by it |
| **Stop sequence**, **Edit...** | the events that must follow the stop line's event, in the same *Event sequence* window: the stop at *RespWindow offset* then *Trough onset* is the first Trough onset after the response window |

**Trial selection** (`Defaults.Selection`)

| Control | Meaning |
| --- | --- |
| **Filter**, **?** | an expression over the trials table, e.g. `Depth > 0 & RespLatency < 500` or `Hit \| Miss`. **?** lists the trial columns, the response words and the functions a filter may use. The filter is compiled from its own tokens, never passed to `eval` |
| **Response** | keep the trials that are any of the selected response words, in a list (Ctrl or Shift selects several; none selected keeps every response) (`Hit`, `Miss`, `CR`, `FA`, `Abort`, `Reward`, `Punish`, `NoResponse`, `Response`: bits of `RespCode`) |
| **Pairing** | keep the trials with the selected `PairingFlag` values, in a list: `ok` (default), `partial`, `cut`, `unpaired`; none selected keeps every flag |
| **Group by**, **and** | up to two trial parameters: one group per value, or pair of values |
| **Order**, **Max groups** | the groups' order (`ascending`, `descending`, `appearance`); more groups than the maximum (100 by default; any whole number from 1 up, shown as it is) is an error |
| **Artifacts**: **Exclude epochs**, **at least (s)** | ticked (default): leave out the epochs whose window (or a panel's baseline) touches an artifact period, the stretches the Signals step erased; unticked: keep them (their signal is the erased stretch). Only periods at least **at least (s)** long count (0 = every one); the [epoch diagram](#epoch-diagram) draws the shorter ones paler |

The stop event's offset, interval length and time range, and the selection's
explicit trial rows, have no controls: they keep the config's values through
every edit.

On the right, for the active dataset (**Active dataset** picks another, the
**☆** beside it stars it, the **✎** opens its [note](#notes), and
**Favorites** under it goes to any [star](#favorites)):
*"N epochs from M of T trials in G groups (scope)"*, with the events
dropped for lacking the **Shift by** parameter's value or because their
**Sequence** did not follow, and the epochs
dropped for having no stop event, leaving the recording or touching an
artifact period (*"; N touch an artifact period"*), or why there are none;
a bar of epochs per group in the group colors the figures use, its count on
top of it; and the kept trials with their group and number of epochs.
A group with fewer than 5 kept epochs, or none, is marked (its count in red
and a dashed line at 5) and the count line says how many groups are below
that minimum: a screening aid, not a statistical test.
**Show the epochs Pairing and Artifacts exclude** (off by default) counts
the epochs of every pairing flag, with or without an artifact, and stacks
on each group's kept epochs those the **Pairing** selection leaves out (gray) and
those an artifact period excludes (red), with a legend; the count on top is
then the whole bar. Right of them, the
[epoch diagram](#epoch-diagram) draws how these defaults cut the active
dataset into epochs, and follows every edit.

A filter, response, group-by or trial scope needs paired trials: approve
the pairing on the pipeline app's [Trials tab](EphysPipelineApp.md#trials)
and write the behavior file. Without paired trials, align in recording
scope with no selection.

### Figures tab

A *figure* is a set of panels of different types, each placed on the page by its own rectangle, (a raster, a PSTH, a
signal trace, a probe map, ...) designed for **one observation**, a sorted
unit, a channel of a signal or the dataset, and drawn for it: each panel
holds *layers* of data that follow the observation or name fixed items, so a
raster flush above its PSTH above the LFP of the same unit's channel is one
figure. The tab edits the config's `Figures` list
([every field and the model](EphysAnalysisConfig.md#figures)) and previews
the figure for the observation you pick, reading only that unit's spikes or
that channel's column, so an edit redraws quickly. A figure with no panel (a
new one, before its first panel) previews without failing, so panels can be
added to it one by one. The three spectral panel types (*Power spectrum*, *Spectrogram* and
*Coherence*) call Chronux, which must be on the MATLAB path
(`toolboxes/chronux`); without it the panel says
*Chronux is not on the path* and the rest of the figure still draws
([Spectral panels](EphysAnalysisConfig.md#spectral-panels)). A *Phase
coherence (ITPC)* panel takes the same multitaper rows but needs no Chronux
([Phase coherence panels](EphysAnalysisConfig.md#phase-coherence-panels)).

The preview draws one observation. The Export tab's **Plan** and **Run**
draw every enabled figure for every observation of every ticked dataset, a
page each, exported and reported ([Export tab](#export-tab)), and so do the
generated scripts and the pipeline's Analysis step; Validate counts an enabled
figure as something to run, so a config that holds figures and nothing else is
accepted, and checks the figures themselves
([Validating figures](EphysAnalysisConfig.md#validating-figures)).
**File → Generate selected figure** (**Ctrl+G**) draws the selected figure
alone, from here (below), and the tab's **Redraw All** brings every enabled
figure's preview up to date.
A figure can be drawn **across several datasets** instead of once per
dataset: pick **Across datasets** in Observations › **Pages**, and its Sessions section ([below](#sessions-in-the-figures-tab))
holds the settings. Generate selected figure and Run draw it once over the ticked (or listed) datasets, a
page per matched site, cell or channel, and the preview does the same.
A figure can also be laid out **on the probe**: pick **On the probe** in Observations › **Pages**, and its
Probe layout section ([below](#probe-layout-in-the-figures-tab)) holds the settings; every
unit or channel it observes is a small tile of all its panels at its site on
the probe, one page per dataset, in the preview, Generate and Run alike.
**File → Save config**
keeps the figures, and **Help → Help for this tab** opens this section.

Three columns: the figures, the editor of the selected one, and the preview.

**The figure tree.** The figures are a tree under groups, headed *Figures (ticked = enabled)*. **Group by** (below) sorts
them by what each is drawn for, by enabled or off, or not at all. A group
header reads `Per unit  (2)` (*Per unit*, *Per channel* or *Per dataset*, the
kind of data its Observe row names, with a figure across sessions grouped by its
observation too, then *On the probe* for the figures laid out on the probe; or
*Enabled* and *Off*, with the number of figures in it);
only groups with a figure are listed, in that order. A figure reads
`<id>  (<n> panels)`, with `, per <kind>` added unless the groups are by what
the figures observe (the group says it; under *On the probe* it is added, and
under the other groupings a figure on the probe adds `, on the probe`) and *(off)* after it for a disabled
figure unless the groups are by status. Within a group the figures keep the
run order. A group collapses under its header (which are collapsed is
remembered), and the selected figure's group is always open: it opens when the
selection moves to a figure in it and when the tree is rebuilt. A gray hint
under the buttons says that File → Generate selected figure draws the figure for each observation and
that Run (Export tab) draws the enabled ones.

Every node has a check box, ticked while the figure is **Enabled** (`enabled`)
and, for a group, ticked when all its figures are, half-filled when some are,
empty when none. **Click the box** to tick or untick a figure; a click on a
group's box ticks all its figures, or unticks them when all are ticked. A click
anywhere else on a node only selects it: a figure opens in the editor, and a
group's header leaves the selected figure selected. (The boxes are icons: MATLAB's check-box tree selects one node at a time, and the
click's place is tested against where MATLAB draws a node's icon.) A change of
the box is a change of `enabled`: the editor's **Enabled** box follows, the
status bar says *"2 of 3 figures enabled."*, and the preview is not redrawn,
since being enabled changes the run, not what a figure draws. Under **Group by**
*Enabled / off* the figure moves to the other group.

The tree drives the preview: the figure selected in it is the one the editor
and the preview show, and a figure selected any other way (a favorite, **Go to
setting**, Undo or Redo, Add, Duplicate, Remove, a config opened) is selected in
the tree. The nodes are marked (`markFigureTree`): the figure shown is **bold**;
a figure whose kept preview is out of date is *amber and italic* (its figure,
the defaults it uses, the active dataset, its observation or its page changed
since it was drawn, or it waits for **Preview**); one whose preview failed is red; one not
drawn is gray (not shown yet, dropped from the kept previews, or the dataset
cannot draw it). An edit of one figure marks only that figure; another dataset,
or a scan, marks every figure, and the dataset chosen back makes the previews
drawn on it current again.

**Each figure keeps its preview.** The preview has a container per figure
(`syncFigureView`), so a figure you switch away from keeps its drawing, badge,
status line and *Figure:* pick, and switching back shows it at once, without
computing or drawing it again, unless it is out of date: then it is drawn as
after an edit (at once with **Auto**, else marked *Out of date*), or, when only
the Export tab's page changed since it was drawn, drawn again on the new page
from what it holds, nothing computed ([the page](#the-page-a-figure-is-exported-on)). The eight
figures shown last keep theirs (`EphysFigGenApp.MaxFigureViews`, a constant:
each holds its computed result and its graphics); a figure beyond them is drawn
again when it is shown. Removing a figure frees its container, and another
config drops them all. Choosing a design redraws every kept preview in it (no
computing). The editor too comes back as the figure left it: which sections and
supersections are open or collapsed, how far it is scrolled, and the selected
panel and layer (`saveFigureEditorState`). A figure shown for the first time
gets its first panel and the sections as they are; the collapsed sections the
app starts with are still the preferences `FigureSectionsCollapsed`,
`FigureSubheadingsCollapsed` and `FigureSupersectionsCollapsed`, and the editor states last until the app
closes. The observation picker comes back as the figure left it as well (its
list, count line and pick, `keepFigurePicker`): the list is not made again
unless what it is made from changed (the figure's observe block, event, trial
selection or sorting, the dataset or the ticked ones). A scan, another config
or a star or note set or cleared forgets the kept lists, so each is made again
when its figure is shown. The editor sets only what changes between the two
figures (its rows' places, lists and heights are compared first), so a switch
is mostly the rows that differ. While a preview computes, selecting another
figure shows it in the editor at once and in the preview once the running one
is drawn.

| Control | Effect |
| --- | --- |
| **Group by** | how the tree sorts the figures: *What it observes* (the default: per unit, per channel, per dataset), *Enabled / off* or *None* (one flat list). The choice is remembered (`FigureGroupBy`), and the selected figure stays selected |
| **All**, **None**, **Invert** | above the tree: tick every figure (enable them all), untick every figure (they stay in the config) or flip each. They act on every figure, whatever the groups; the status bar says how many are enabled |
| **Add** | adds a blank figure (no panel, observing the dataset) with an automatic id (*Blank dataset*), selects it and opens the [New panel window](#the-new-panel-window) on it: **OK** adds its first panel, which its id and its **Observe** choice then follow (*PSTH units*); **Cancel** leaves it blank, to fill with **New panel...** later. The empty preview, while there is no figure, has an **Add figure** button that does the same. The starting figures of `addFigure` ([EphysAnalysisConfig](EphysAnalysisConfig.md#figure-ids)) are for scripts; the raster flush over a PSTH is the New panel window's saved figure *Raster over PSTH* |
| **Save as panel type...** | under **Copy settings...**: keeps the figure shown as a [panel type of yours](#figures-as-panel-types), named and described in a small window (*Save the figure as a panel type*; its box **A panel type too** ticked): the New panel window then lists it under *Saved figures*, to place all its panels, arranged as they are, in any figure (in its free space, or beside the selected panel). It is a [figure template](#figure-templates) too (`onFigureTemplate("panel")`) |
| **Remove**, **Duplicate** | removes the selected figure; copies it, with its remembered looks and its observation, right after it as *&lt;id&gt; (2)* (the next free number: *PSTH units (3)* when *(2)* is taken), and selects the copy. An automatic id copies as automatic (the copy's id follows its own panels from then on), an id of your own as your own; a *(n)* the id ends in is not doubled (*unit_card (2)* copies as *unit_card (3)*) |
| **Up**, **Down** | swaps it with its neighbor in its group of the tree (the whole list when ungrouped), which shows as one step and moves it in the config's run order; a figure of another group between the two keeps its place. Off for a figure with no neighbor in its group |
| **Copy settings...** | under the list, on with a figure selected: copies a figure's settings, one by one, onto other figures (one or many) or into a plot design ([Copy settings to other figures or a design](#copy-settings-to-other-figures-or-a-design)). Each figure copied onto keeps its id (an automatic one follows), title and enabled, and every setting left unticked |

**The editor.** On top, always open: **Id** with **auto** beside it (unique among figures; it names the figure's files, `{Plot}`; `id`, `autoId`; below), **Title** (blank = automatic: the id, the
observation, the event and the epoch count; a title of your own names no
observation, so the top-left panel names it, unless the title has `{Unit}` or
`{Observation}`; `title`; it may use [label variables](#label-variables)), **Enabled** (a
disabled figure stays in the config and is still drawn by the preview and by
**Generate selected figure**, but the Export tab's **Run** and **Redraw All** skip it; `enabled`) and a gray summary (*"2 panels; per unit"*).

**The id.** A new figure's id is *automatic* (**auto** ticked, the id in
gray): it names the figure's active panel types, top to bottom, and the data it
draws, *Raster+PSTH units*, *Continuous LFP*, *Raster+PSTH+Continuous
units+LFP* ([the rule](EphysAnalysisConfig.md#figure-ids)), and follows every
edit of them: a panel added, removed or of another type, a layer's source, the
**Observe** choice. A second figure of the same content gets *(2)*, a third
*(3)*. Typing an id makes it yours (**auto** unticks, the id turns black): it
stays whatever the panels; ticking **auto** goes back to the automatic id
(the status bar names it). A typed id another figure has, or a blank one, is
refused. What refers to a figure by its id follows an automatic rename: the
observation it last showed, the right-click editor of its preview or of its
**Open in window** figure (looks remembered there reach it); runs, the Export tab, the pipeline's Analysis step and
**Copy settings...** read the ids when they run, and the tree and the editor hold
the figure itself, so none of them can point at a stale id. The figure's file
names (`{Plot}`) follow the id.

Then sections that collapse under their
colored headers (**▼** / **►**), grouped under three **supersections**, each a
dark full-width header in capitals that collapses all its sections at once. The
color of a section's header says which supersection it is in: the FIGURE
sections are blue, the PANEL sections green and the LOOK sections violet, each
section a shade of its supersection's color:
**FIGURE** (what the figure is drawn for and how its epochs are cut, and its
panels' places), **PANEL** (the selected panel; its header names it, *PANEL  psth_1
(PSTH)*, or says none is picked) and **LOOK**. The sections, in this order,
with the key of each in brackets:

| Section | Rows |
| --- | --- |
| **FIGURE** (Alt+1) | the sections below, down to Probe layout, indented under it |
| Observations (1) | what the figure is drawn for. **Observe** (`observe.data`): *Sorted units* (each sorted unit), *Detected spikes (per channel)* (each channel's threshold detections), *LFP*, *MUA*, *SPIKE*, *AUX* (each channel of that extract), *CSD* (each point of the current source density, [below](#the-csd-in-the-analysis-app)) or *The dataset* (one figure per dataset). The data types the active dataset holds come first, then *The dataset*, then the ones it lacks, each marked *(not in subj1_day1)*: those can still be picked (the figure is meant for other datasets too), and switching datasets never changes a figure's choice. A new figure (**Add**: blank) observes the dataset; a figure that observes the dataset and gets its first layer that follows the observation (its first panel from the New panel window, a heat map made a PSTH) observes what that layer reads from then on (when the active dataset holds it, else the first type the dataset holds, in the order above), since a following layer has nothing to follow in a dataset figure (the status bar says so; *The dataset* picked while layers already follow is kept). **Pages** (under Observe): how the figure is paged, *One per observation* (a page for each unit, channel or dataset observed, on the active dataset), *Across datasets (one per matched observation)* (a session figure: `sessions.enabled`; the Sessions section shows its settings) or *On the probe (one per dataset, a tile per observation)* (a probe figure: `probe.enabled`; the Probe layout section shows its settings). It is one choice, so the last two exclude each other. **Starred only** (`observe.starred`, under it, for every kind) keeps only what is [starred](#favorites): the starred units of the sort in use, the starred channels (a detection channel by its channel) or, for a figure of the dataset, a starred dataset; the picker, **<** **>**, Generate and Export runs then draw just the favorites, and a star set or cleared lists them again at once. Across sessions it keeps a matched observation starred on any of its sessions, still drawn on every session. The rows under it follow the choice. For a signal: **Signal channels** (the extract's columns, blank = all; **Probe...** at its right picks them by clicking the probe: [Picking channels on the probe](#picking-channels-on-the-probe)), right under Starred only (above the unit filter, so a signal figure shows no stray sub-heading). For sorted units, under the sub-heading **Unit filter**: unit classes, **Unit ids**, **Good units only**, **Responsive only** with its test (*vs baseline*, *tuned*, *either*, *both* or *auROC*) and direction, **Max units**, **Shanks** and **On channels** (the recording channels whose units are kept; **Probe...** at its right picks both by clicking the probe): the unit filter ([UnitSelection](EphysAnalysisConfig.md#unitselection)); under **Response test**, a group folded away until you click its title, the parameters of the response test run over the figure's epochs (`observe.units`): **Windows (s)** (the baseline and the response window), **Parameter** (the trial parameter of the tuning test), **Correction, alpha** (how the p values are adjusted, and the level a unit passes at), and the auROC rows. For detected spikes the same rows without classes and quality. For the dataset: nothing more. **Per trial group (one figure per group)** (`observe.perGroup`; hidden for a figure across sessions, whose trial groups follow its **Trial groups** row) draws each observation once per trial group of the figure's trial selection (its **Group by**): the picker lists every observation and group (the observation's label, a middle dot, the group's label), and each figure keeps that group's epochs only, with the group in its title, its caption and its file name (`{Group}`); it needs a **Group by**, and a panel with a trial selection of its own keeps its own groups ([One figure per trial group](EphysAnalysisConfig.md#panel-types)). A count line ends it (*"14 units on subj1_day1."*; with Per trial group, *"14 units x 3 trial groups on subj1_day1."*; with Starred only, *"3 units on subj1_day1, starred only."*, or *"subj1_day1 is not starred: no figure (Starred only)."* for a figure of the dataset) |
| Alignment (2) | the figure's alignment, in three groups under sub-headings: **Event reference**, **Epoch window** and **Trial selection**, the [Alignment tab](#alignment-tab)'s controls for this figure (`ref`, `window`, `selection`), each sub-heading with **Use default** at its right; **Epoch Diagram** sits under the epoch window. The event reference and epoch window are hidden when every panel of the figure is of a type that is not aligned to events (probe map, unit waveforms); the trial selection also shows with a trial panel, and the section hides when all three do |
| Layout (3) | **New panel...** (the [New panel window](#the-new-panel-window)); under the sub-heading **Page**, the page the figure is exported on and what its boxes mean: **Page size**, **Width x height** with the units and **Lock ratio** ([below](#the-page-a-figure-is-exported-on)), **Boxes mean** and **Padding**; under **App preferences (not saved in the config)**, **Units** and **Snap** with its step (preferences of the app: no undo step, not in the config); then a hint on Arrange |
| First-spike latency | the figure's [latency block](EphysAnalysisConfig.md#first-spike-latency) (`latency`), one for every panel that reads it: a note naming those panels (*read by raster_1 (marks), psth_1 (box plot, onset line)*), with a link to each (it selects the panel and goes to the section that sets its latency marks, box plot and onset line), **Method** (*First spike in the window*, *Poisson surprise (Legendy & Salcman 1985)*, *Baseline Poisson count (Chase & Young 2007)*), **Detect (ms)** from / to (blank: each panel's window's end), **Baseline** (*Before the event* or a **Window (ms)** of its own, its fields enabled with it), **Baseline rate** (*The unit's* or *Each trial's own*; the Poisson methods), **Burst** (the least surprise and the fewest spikes; *Poisson surprise*), **Alpha (p below)** (*Baseline Poisson count*), and, under the sub-heading **Response onset** (folded away until you click its title), the response onset's CUSUM: **Onset bins (ms)** with how long it must last, **Onset threshold** in baseline SDs with the allowance a bin. Each row is a named edit (*Undo Method*). Shown while the figure has a raster, PSTH or heat map panel; no key |
| Sessions | shown only with Observations › **Pages**: *Across datasets*; which datasets, how the sessions are colored, the error band, how the observed unit is matched, the minimum sessions and the trial groups: the figure drawn once over several datasets instead of once per dataset ([Sessions in the Figures tab](#sessions-in-the-figures-tab)); no key; collapsed until opened. Its place in the Figure supersection, after First-spike latency: it decides what the figure is drawn over |
| Probe layout | shown only with Observations › **Pages**: *On the probe*; the layout, the overlap strategy, which shanks, channels and depths are laid out, the most tiles and units per site, the tiles' size, scale and labels, shared y, the scale tile, the sites and the leaders: the figure drawn once per dataset, every unit or channel a tile at its site ([Probe layout in the Figures tab](#probe-layout-in-the-figures-tab)); no key; collapsed until opened. Below Sessions: it too decides what the figure is drawn over, and Pages lets only one of the two show |
| **PANEL** (Alt+2) | the sections below, down to Annotations: the selected panel's. Its header names the panel and its type |
| Panel (4) | the selected panel: its line (id, type, size and place in the Layout's **Units**: *psth_1 (PSTH): 10.2 x 6.0 cm at 0, 0*; with several selected, their ids), **Type** (a change starts the panel afresh: below), **Title** (blank = none; it may use [label variables](#label-variables)), **Position (x, y)** and **Size (w, h)** (its rect in those units, from the page's bottom-left corner), and the buttons **Set corners**, **Remove panel**, **Bring forward** and **Send back** (all below, under The arrangement) |
| Panel alignment (5) | the selected panel's own event reference and epoch window (an aligned type only), with **Same as the figure** in the header, and the panel's trial selection, the [Trial selection](#alignment-tab) rows under the **Trial selection as the figure** box (an aligned type and the trial panels, which take a trial selection but no event or window). **Apply to all panels** and **Re-link all panels** (below) |
| Layers (6) | the selected panel's layers: the list with **Add** (a source the type draws), **Remove**, **Up** and **Down**, and the rows of the layer picked (below) |
| Analysis (7) | what the panel computes (an edit computes the figure again), titled with the type (*Analysis — PSTH*): a signal panel's **Filter**, the bins, smoothing, measure and baseline with its window, the auROC rows (a collapsed group), normalization, the mask, the signal, the heat map's rows, the spectral panels' Chronux rows (the tapers a collapsed group), the trial panels' categories, series, bins, fit and correlation, **Trial group drawn** (heat map, unit correlation and spectrogram panels, and a coherence panel drawn over time: which of the figure's trial groups they draw, 1 = the first; `options.group`; a heat map of trials and a stacked panel draw every group, so the row hides), and under **Statistics** the error, summary and tests; **Apply to all panels** in its header ([Options](#options), below) |
| Display (8) | how the computed data are drawn (an edit only redraws), titled *Display — PSTH*: the trace or heat map, fill, stack, the raster's sort and ticks, the marks and boxes, the band's look, the event traces', trial panels' and legend panel's looks, the probe map's labels; **Apply to all panels** in its header |
| Axes (9) | the axes: **Axes box** (*auto (the design's)*, *on* or *off*: the frame around the panel's axes; *on* and *off* win over the design, the remembered looks and the figure's own rules; `box`), **X axis** and **Y axis** (every type: the axis' label, blank = the type's own, with [label variables](#label-variables) filled in, and its side, *bottom* or *top*, *left* or *right*; `xLabel`, `yLabel`, `xSide`, `ySide`; the y side grayed out on a stacked line panel (PSTH, continuous, spectrum, coherence, tuning), which has a y axis on each side; a stack of time panels with its x axes on top tells the time once, at its top; from the right-click menu's **Move every panel's X axis to top** too (*Axis labels*, below)), **Show (x, y)** (what each axis shows: *label and ticks*, *ticks, no label*, *label, no ticks* or *neither*, the axis line alone; a blanked label or ticks leave their room to the plot; a stacked line panel's two y axes go alike; `xShow`, `yShow`; each panel's own, not copied by **Apply to all panels**), the trial panels' **Scales (x, y)** and **X limits**, a spectrogram's **Frequency axis** (*linear* or *logarithmic*; `freqScale`), **Y limits**, **Colormap**, **Color limits** and **Color bar** (inside or outside the axes); a legend panel has no axes, so no Axes rows; **Apply to all panels** in its header copies the sides and the limits (and the frequency axis to the other spectrograms). Titled *Axes* (never the type) |
| Waveform | the selected panel's unit waveform (`options.waveform`), titled by what the waveform is on the panel: *Waveform inset on psth_1* (a raster, PSTH, firing rate or tuning curve panel), *Waveforms on wave_1* (a unit waveforms panel) or *Unit glyphs on probemap_1* (a probe map), with several panels *Waveform inset on 2 panels* ([The Waveform section](#the-waveform-section), below). Shown for every panel type whose layers may be spikes; on a heat map, probe map, unit correlation or spectral panel it holds only a note saying why that type draws no waveform. No key |
| Annotations (0) | what is written or drawn on the selected panel, titled *Annotations on psth_1*; collapsed until opened. Two groups under sub-headings: **Text note** and **Overlays (2)** (the count of the panel's overlays) |
| Annotations: Text note | the selected panel's `note`: a block of descriptive text on the panel ([Panel notes](EphysAnalysisConfig.md#panel-notes)). **Text** (a new line starts a new line; blank draws nothing; [label variables](#label-variables) are filled in), **Place** (*Below*, *Above*, *Right of* or *Left of the panel*, which give up a band of the panel's tile beside its axes; nine places *Over the panel*, in its axes; or *At x, y*), **At x, y** (0-1 across and up the panel's axes; on with *At x, y*), **Align** (across and up), **Rotation**, **Font** and its size, **Style** (*Bold*, *Italic*, *Outline*), **Colors** (text and ground) and **Interpreter** (*As typed* or *TeX*). Every row but the text is grayed out until the text has words. In the preview a note over the panel is a component the right-click editor lists; one in a band beside it is not (its looks still apply, and the figure's rules still reach it). |
| Annotations: Overlays | the selected panel's `overlays`, counted in the sub-heading's title, *Overlays (2)* ([Panel overlays](EphysAnalysisConfig.md#panel-overlays)). A list of the panel's lines and semitransparent patches, with **Add line**, **Add patch**, **Duplicate** (the picked one, look and all, named *name copy*) and **Remove**. A new or duplicated overlay gets a name no overlay of the figure has, on this panel or any other (*Line 1*, *Line 2*, ...: a look remembered for a name reaches every overlay of that name). The rows of the one picked: **Name** and **Enabled**; **Shape** (a vertical or horizontal line, a patch between two x or two y values); **At** or **From / to**; the **Stacking** (*Over* or *Under the data*); a line's **Color** and opacity, or a patch's **Fill** color and opacity and **Outline**; the **Line** style and width. There is no *Show on* row: a panel's overlays are all drawn on its own axes, in its axis' units. |
| **LOOK** (Alt+3) | the two sections below: how the figure looks |
| Style | the figure's `style` in four groups (below): *Text and lines*, *Colors*, *Legend* and *Labels and marks*; no key; collapsed until opened |
| Design and looks | every panel's look in one place; no key; open at the start. **Design:** (the design every figure is drawn in; the same list as the preview's **Design:**, which it stays equal to), **Save look as design...** and **Edit aesthetics...** (the right-click aesthetics editor, opened on the selected panel; grayed until the editor can be opened from here), how many looks are remembered for the figure (*"1 remembered look(s); right-click the preview to edit."*) with **Forget**, which drops them and redraws, and a gray line saying where a part's look comes from, in this order: the panel's own rows (Display, Axes), this figure's remembered looks, your looks for the panel type, the design |

**One scope per section.** A section writes one kind of thing, and its header color says which. A FIGURE section
writes the figure (what the config's figure holds: its observations, alignment, page, latency, sessions or probe
layout); a PANEL section writes the selected panel, or the panels selected (its type, place, alignment, layers,
options, waveform inset, note and overlays); a LOOK section writes what every panel of the figure shares (`style`,
the design, the remembered looks). The only rows that are not in the config are the two app preferences under
**App preferences (not saved in the config)** in Layout, **Units** and **Snap**: they have no undo step and stay as
you set them. The three **Apply to all panels** buttons (Analysis, Display, Axes) and **Re-link all panels** are the
only controls that reach panels other than the selected ones.

Each of the sixteen sections has a title color (a shade of its
supersection's, the three hues above) and ten a key: **Ctrl+1** to **Ctrl+9** and **Ctrl+0**
(**Cmd** on a Mac; the number pad too) go to the section of that number, in
the order above: Observations is 1, Alignment 2, Layout 3, Panel 4,
Panel alignment 5, Layers 6, Analysis 7, Display 8, Axes 9 and Annotations 0.
First-spike latency, Sessions, Probe layout, Waveform, Style and Design and looks have no key (the
search finds them). The key opens the section, and its supersection, if
collapsed, scrolls the editor to it and puts the keyboard focus on its
header. **Alt+1**, **Alt+2** and **Alt+3** (**Option** on a Mac) go the same
way to the FIGURE, PANEL and LOOK supersections. A click on a supersection's
header (or Space or Enter on it) collapses or expands every section under it;
each section keeps its own state inside. Keys work with the Figures tab
showing; for a section the figure does not show (no panel is picked, say) the
status bar says so and nothing moves. Which sections and supersections are
collapsed is remembered.

**Sub-headings.** A long section is cut into groups by sub-headings: a bold gray
title over the rows under it (up to the next sub-heading), such as **Unit filter**
and **Response test** in Observations. A sub-heading is not shown while every
row under it is hidden, so a group the figure does not use leaves no title. An
*Advanced* group, such as **Response test**, is folded away: its title is a
button reading **▸ Response test**, and a click shows the rows (**▾**) or folds
them away again. While folded the rows are hidden, so Tab skips them, but the
search still finds them and going to one opens its group. Which groups are
left open is remembered (the preference `FigureSubheadingsCollapsed`, a list of
*section.group* names); a group starts folded away.

**Finding a setting.** Over the editor, **Find a setting by name** (**Ctrl+F**
goes there) searches the editor's rows as you type: each word typed, in any
order and case, must be part of a row's label, its other words (a check box's
text, *opacity*, *resamples*) or its controls' tooltips; the supersections and
the sections' and sub-headings' titles are found too, so *layers* finds the Layers section
and *response test* the group of that name (a folded group also answers to
*advanced*). The
matches are listed under the field as *Supersection > Section > Row*, the
section named as its header reads now (*Panel > Analysis — PSTH > Bin width (ms)*), and
with the sub-heading a row is under between them (*Figure > Observations >
Response test > Windows (s)*): first
the labels that start with the text as a word (*bin* lists **Bin width (ms)** before
**Binding**), then those that start with it, then labels with every word, then
tooltip matches; within each, what the figure shows before what it hides, in
the editor's order (at most 40; the status bar counts them all). **Enter** goes
to the first match (**Down** and **Up** pick another while you type; **Tab**
moves into the list, where the arrows show each match in the editor and
**Enter** goes there), and so does a click on a match: its supersection,
section and (for a row under a folded sub-heading) group open, the editor scrolls to it, its control takes the keyboard focus
and its label is highlighted in yellow for a moment; the status bar names it,
adding *grayed out* when another setting switches it off. A row the figure,
the selected panel or the picked layer does not show is listed too, but going
there leaves the editor as it is and the status bar says why: *Bin width (ms) is an
option of PSTH, heat map and unit correlation panels, not of raster panels:
pick such a panel.*, *Unit classes is for sorted units: pick Sorted units in
Observe.*, *Marker is for an events layer drawn as marks.*, or for a panel's
section with no panel picked *... is a panel's: pick a panel: Ctrl+Click it in
the preview, or Ctrl+] steps through them.* **Escape** clears the search. The list is made
from the rows as the editor builds them, so a new row is found without more
work.

**Keyboard.** The Figures tab can be worked with the keyboard alone. **Tab**
and **Shift+Tab** move through the controls top to bottom: the figure list and
its buttons, the search field, then the editor in its order (the supersections'
and sections' headers among them; what is collapsed or hidden is skipped), then
the preview's controls. **F6** and **Shift+F6** jump to the next or previous
column (the figure list, the editor, the preview's Observation drop-down); the
section and supersection keys, **Ctrl+F**, and the panel and observation keys
below move within them. The **?** button right of the search field (also
**Help → Keyboard shortcuts and right-click menus**) lists every key in a window that stays on top;
**Escape** or **Close** closes it.

| Key | Does |
| --- | --- |
| **Alt+1**, **Alt+2**, **Alt+3** | the FIGURE, PANEL or LOOK supersection |
| **Ctrl+1** ... **Ctrl+9**, **Ctrl+0** | a section (above): Observations 1, Alignment 2, Layout 3, Panel 4, Panel alignment 5, Layers 6, Analysis 7, Display 8, Axes 9, Annotations 0 |
| **Ctrl+F** | the search field; then **Enter**, **Down** / **Up**, **Escape** |
| **F6**, **Shift+F6** | the next or previous column |
| **Ctrl+]**, **Ctrl+[** | the next or previous panel of the figure, in its panel order (round at the ends) |
| **Ctrl+Alt+arrows** | the panel above, below, left or right of the selected one: by the panels' rects: the nearest wholly on that side (touching or a gap away) whose width (height) shares some of its own, the one sharing most when several are as near, then the one most in line with it; with none there the status bar says so (*No panel below continuous_1.*). A graphics driver that turns the screen with Ctrl+Alt+arrows takes these keys: use Ctrl+] and Ctrl+[ |
| **Page Up**, **Page Down** | the previous or next observation (**<**, **>**) |
| **Ctrl+P**, **Ctrl+R** | **Preview**, **Redraw All** |
| **Ctrl+G** | **File → Generate selected figure** (the menu's accelerator, on any tab) |
| **Ctrl+U** | the Export tab's **Test report** |
| **Ctrl+T** | **Auto** off, or on again where its slider was |
| **Ctrl+K** | **Export preview** |
| **Ctrl+E**, **Ctrl+W** | **Export code**, **Open in window** |
| **Escape** | cancels an Arrange drag (the box goes back) or Set corners; clears the search; with several panels selected, keeps only the one the editor shows |
| **Shift+Click** a panel in the preview | adds it to the selected panels, or takes it out ([Several panels at once](#several-panels-at-once)) |
| **Arrows**, **Shift+Arrows**, **Ctrl+Arrows**, **Alt+Arrows** | with Arrange on, after a click on the preview: nudge the selected panel by the snap step, ten steps, one preview pixel; resize it (its right or top edge) by a step, **Alt+Shift** ten. A burst of presses is one undo step ([Arranging panels on the preview](#arranging-panels-on-the-preview)) |
| **Alt** held while dragging a box | no snapping (Arrange) |
| **Ctrl+Z** | undo the last edit of the figures (**Edit → Undo**: [Undo and redo](#undo-and-redo)) |
| **Ctrl+Y**, **Ctrl+Shift+Z** | redo the last edit undone |
| **Ctrl** held while you edit | the edit is made, then **Apply to figures** offers it to the other figures ([Apply a change to other figures](#apply-a-change-to-other-figures)) |
| **Ctrl+Shift+A** | the same for the last edit (**Edit → Apply last change to figures...**) |
| **Ctrl+Shift+D** | the Database window (**File → Lab Database...**), on any tab |

A panel picked with the keys is picked as a Ctrl+Click on it in the preview picks it:
the editor shows it, and the preview outlines it (below) without computing or
drawing the figure again.

**What shows.** Only what the figure, the selected panel and the picked layer
use is shown (`syncFigureEditor`). The Observations rows follow the data
the figure observes; the sections from Panel to Axes, and Waveform and
Annotations, need a panel picked (Waveform one whose type draws spikes); Panel alignment is grayed out, with a note, for a type that is not
aligned to events, and its trial selection rows are too while **Trial selection
as the figure** is ticked; a layer's rows follow its source and binding; the
Analysis, Display and Axes rows follow the panel's type. A section left with no row is hidden.
A linked panel's Panel alignment rows are locked and show the figure's
values while **Same as the figure** is ticked. The Analysis, Display and Axes rows are always the
panel's own.
Rows that another option switches off stay in place, grayed out: the binding
until the layer's source and the panel's type let it follow the observation,
*Draw as* on an event-trace panel (which draws its lines its own way; elsewhere
it offers a spike train only on a raster, PSTH or heat map), a span's line
until *Draw as* is a line from onset to offset, an event-trace panel's bar
outline until bars, its level line until a line, its group bands until a
sub-row per epoch and its row line's look until **Row line** is ticked, the
response test's rows until *Responsive only*, the baseline window until a
baseline mode, the fill's opacity until *Filled*, the sort event until the
sort is *event*, the jitter until the *points* **Draw as**, the waveform's rows
until its mode is not *Off*, a unit correlation's bins until its *peak*
rate, the mask until the window has a stop event, the stack spacing while
**Stack** is *Off*, the auROC
step until *sliding* windows, its threshold until the *fixed threshold* cutoff,
its resamples until the test is not *ranksum* (or the cutoff is
*shuffle-calibrated*), its test and correction until the *per-unit test*
cutoff, its **Calls** boxes until a
cutoff, and the error and legend rows until their boxes. The auROC rows show only
with the *auroc* baseline (the **Unit test** row only with the *per-unit test*
or the *shuffle-calibrated* cutoff, for its number of shuffles and alpha), in a
PSTH's or heat map's Analysis, under the folded **auROC** group.

**The arrangement.** Each panel has its own place on the page, a rectangle
(`rect`, [Placing panels](EphysAnalysisConfig.md#placing-panels)): its left and
bottom edges and its width and height, stored as 0-1 of the page from its
bottom-left corner, so a panel keeps its place when the page size changes.
Panels may overlap: the one drawn later is on top (**Bring forward**, **Send
back**). Two panels put flush, a raster over its PSTH, stay flush: their
plot areas share the edge and the raster's time labels are dropped. Pick a
panel with **Ctrl+Click** on it in the preview, **Ctrl+]** and **Ctrl+[**, or
**Ctrl+Alt+arrows** (the panel above, below, left or right, by the rects); the
sections from Panel to Axes then show it, and the preview outlines
it. A select fills only that panel's rows of the editor (the figure's own rows stay, and every row keeps its place: a
select changes the rows' heights, not the rows) and never draws the preview again, so it shows in a fraction of a
second. **Shift+Click** more panels to select several and edit them together
([Several panels at once](#several-panels-at-once)). The preview's **Arrange** button (on the template row) moves and resizes
the panels over the preview with the mouse, snapping them to one another
([Arranging panels on the preview](#arranging-panels-on-the-preview)).

| Control | Effect |
| --- | --- |
| **New panel...** | opens the [New panel window](#the-new-panel-window): the new panel's type, name, title, place and key parameters. *Largest empty space* puts it in the largest rectangle of the page no panel covers (`EphysAnalysisConfig.freeRect`; with none left, below the selected panel). *Below*, *Above*, *Right of* or *Left of* the selected panel cuts that panel in two flush halves: it keeps the half next to the new panel, which takes the other; nothing else moves. The first panel of a figure fills the page. The new panel holds the type's default layer, so it draws at once (a *Coherence* panel two, the observed unit and its channel's LFP, a spike-field coherence; a *Legend* panel none), and is selected ([Placing panels](EphysAnalysisConfig.md#placing-panels)) |
| **Panel** (the Panel section) | the panel's line, *psth_1 (PSTH): 10.2 x 6.0 cm at 0, 0*: its id, type, size and place in the units picked (its bottom-left corner, from the page's); with several selected, their ids (*2 panels: raster_1, psth_1*) |
| **Units** (Layout, under App preferences) | how the place, the padding and the snap step are shown and typed: *normalized* (0-1 of the page), *%* of the page, *cm*, *in* or *px* (at the Export tab's dpi). A preference for every figure, not part of the config: switching converts the fields shown, nothing else (`FigureRectUnits`) |
| **Position (x, y)**, **Size (w, h)** (the Panel section) | the selected panel's rect in those units, from the page's bottom-left corner. A value typed is one undo step named after its field (*Undo Panel x*, *Undo Panel width*); the rect is kept on the page: a position that would take the panel past an edge moves it back, a size is cut at the edge (*"... Kept on the page."*), and a width or height of 0 or less is refused. A field shows its value rounded (2 decimals in cm, whole px, ...); a value it cannot show is kept as stored until you type in the field (`rect`) |
| **Boxes mean** (Layout, under Page) | what a rect is, for the whole figure: *plot area (labels kept clear)*: the axes themselves, their labels kept clear of the neighbors and the page edge; *outer box (labels inside)*: the panel with its labels, as a box on a slide (`layout.boxesMean`) |
| **Padding** (Layout, under Page) | the clear space between a panel's labels and its neighbors or the page edge (outer box: between the rect's edge and the labels), in the units picked, stored in cm (`layout.padding`; 0.15 cm by default) |
| **Snap**, **every** (Layout, under App preferences) | Arrange snaps a panel moved or resized to the other panels' edges and centers, the page and a grid of this step; the arrow keys nudge the selected panel by the step (Shift: ten). Preferences, not part of the config: no undo step (`FigureSnap`, `FigureSnapStep`). The step keeps its exact length when the units are switched (0.5 cm shown in px and back is 0.5 cm again); the field shows it rounded, and a step typed as shown replaces nothing |
| **Set corners** (the Panel section) | sets the selected panel's rect with two clicks on the preview: one corner, then the opposite one (snapped as Arrange snaps; Escape or a click off the page cancels). Arrange switches on for it; on while the preview shows the figure. One undo step, *Set corners* |
| **Remove panel** (the Panel section) | removes the panel; the other panels keep their places, and the space it held is left free (*"Removed psth_1."*). It goes from the preview at once. With several panels selected it reads **Remove 3 panels** and removes them all, one undo step (*Remove panels*) |
| **Bring forward**, **Send back** (the Panel section) | the drawing order: the panel is drawn after the next panel (over it where they overlap) or before the one drawn before it; each is off at its end of the order. One undo step, *Reorder panel* |

Under the buttons a gray line recalls Arrange: *Arrange (over the preview)
drags and resizes the panels; arrows nudge the selected one by the snap step,
Shift x10.*

<a name="arranging-panels-on-the-preview"></a>

**Arranging panels on the preview.** Press **Arrange** (on the template row,
at its right) with the figure previewed: each panel gets a box over the
preview at its rect, the selected panel's blue (`syncArrangeOverlay`). The
boxes are the Image Processing Toolbox's `images.roi.Rectangle`: without the
toolbox installed and licensed (`toolboxAvailable`: a license alone is not an
installation) the button goes back off and the status bar says so. While
Arrange is on, the plot's data tips and right-click editors wait, the
selected panel's outline gives way to its blue box, and the gray line under
the preview lists the keys. The preview must show the figure, drawn or out of
date (the boxes then stand at the rects as edited, over the last drawing's
page); for another figure not drawn yet, or a probe figure (its panels are
drawn in every tile), there are no boxes and the status bar says why
(*"Arrange: preview psth units first (Ctrl+P)."*).

| Do | Effect |
| --- | --- |
| click a box | selects its panel alone: its box and its Position and Size fields change at once, and the rest of the editor shows the panel about 0.4 s after the release (at once when you press another box, press Escape, switch Arrange off or read the editor); its width and height show under the box (*9.00 x 6.00 cm*, in the Layout section's **Units**) for as long as it is selected; above the box when it sits on the page's bottom edge. During a drag the readout by the corner shows them instead |
| **Shift**+click a box | adds its panel to the selection (it becomes the one the editor shows), or takes a selected one out, as **Shift+Click** on the preview does ([Several panels at once](#several-panels-at-once): the editor then shows the settings they share). Every selected box is blue, the editor's panel's line thicker, each with its size under it; the selection stays when Arrange goes off. A drag of any selected box moves them all by the same amount (the group stays on the page); a resize changes every one's width or height by the same amount about the same edge (dragging the right edge widens each; a corner changes both); the arrow keys nudge them all; one undo step, *Move panels* or *Resize panels*. A plain click on one of them (without dragging) selects it alone; a click on the page between the boxes leaves the editor's panel alone. Esc, a Ctrl+Click on one panel, another figure, or a panel added or removed ends the selection (Arrange off keeps it) |
| drag a box | moves the panel: its plots go with the box; the readout by the corner is live, and the Position and Size fields follow on the first step and then about four times a second, exact when you let go; the figure takes the place when you let go, one undo step, *Move panel* (*"Moved psth_1: 9.0 x 6.0 cm at 0, 6."*) |
| drag a handle (a corner or an edge of the box) | resizes the panel: *Resize panel* |
| hold **Alt** while dragging | no snapping: the box goes exactly where the pointer puts it |
| **Escape** while dragging | the box and the plots go back (every selected one); letting go then changes nothing |
| right-click a box | **Set corners**, **Bring forward**, **Send back**, **Remove panel**, as the Layout section's buttons; with several panels selected, **Remove panel** removes them all (one undo step, *Remove panels*) and the others act on the box right-clicked |
| click the page, then the arrows | nudge the selected panel (below) |
| **Set corners** | click one corner on the preview, then the opposite one: the panel takes the rect between them (a dashed rectangle follows the pointer after the first click); Escape or a click off the page cancels |

**Snapping** (with **Snap** ticked and Alt not held), within 6 px of the
preview: a panel you move snaps to another panel's edge (lined up with the
same edge, or flush against the opposite one), to another panel's center or
the page's center, to the page's edges, or to an equal spacing (its gap to
the nearest panel the same as that panel's gap to the next one, or as the
gap on its other side); else the nearer of its edges goes to the grid of the
snap step. A panel you resize snaps only the edge you drag: to the other
panels' edges, the page's edge, or an equal size (as wide or as tall as
another panel), else to the grid. A corner clicked snaps as an edge does. A
press on a box that moves the pointer less than 3 px (no edge farther) is a
click: the panel stays exactly where it was, not snapped.

**Smart guides**, magenta, while you drag: a line through every edge or
center that lines up with another panel's, from that panel to yours; the
distance to the nearest panel (or the page's edge) on each side, under a
quarter of the page, in the Layout section's units (*0.50 cm*); with an
equal spacing both gaps read *= 0.50 cm*; with an equal size the other panel
is outlined and the readout says *= raster_1*; and, by the corner you drag,
where the panel is: *x 2.00, y 4.50 · 9.00 x 6.00 cm* (moving), *9.00 x 6.00
cm* (resizing). Nothing is drawn while you drag: the panel's axes, note band,
color bars (and the legend, in a legend panel) are only shifted or scaled
with the box. When you let go the preview is laid out at the new rects at
once, whatever **Auto** says, and also when it is out of date (it stays so). Only the panels that moved are laid out:
a flush neighbor keeps its place unless the edge they share moved. A release, an arrow nudge or **Set corners** never
draws the preview again while Arrange is on, so it takes a fraction of a second and shows no busy card. When the move
changes which panels touch which (a raster parted from its PSTH would get its time labels back) or which one is
top-left, the panels move all the same, but the time-stack labels and the ticks stay as drawn: the badge says **Out
of date** and the status bar *"... Laid out; the labels follow when Arrange is off."* Switching **Arrange** off draws
the preview again a moment after the toggle (so the toggle itself paints at once), but only when **Auto**'s slider
and limit allow it, as after any edit; the status bar says *"Arrange off: the preview is drawn again at the panels'
places when Auto allows it, the labels with it."* Else it stays out of date, and the status bar says *"... (Auto is
off); press Preview (Ctrl+P) to draw the labels again."* or *"... (over Auto's limit); press Preview (Ctrl+P) ..."*.
Arrange on again before that redraw leaves it due at the next Arrange off. A panel moved keeps the tick marks it had
until it is drawn again. The cannot-draw signs' hover tips are hidden while Arrange is on and come back when it is
off. The boxes are kept, hidden, while Arrange is off, so switching it on again is quick; the first Arrange on of a
session still takes a second or two on a big figure.

**The arrow keys** nudge the selected panel once you have clicked the
preview's page or a box; an edit in the editor, the search, F6, another tab, or
a click since in a field, the tree or a button (the window's `CurrentObject`,
`arrangeHasFocus`) gives the arrows back to the controls.

| Keys | Move the selected panel by |
| --- | --- |
| **Arrows** | one snap step (the Layout section's **every**, in its units) |
| **Shift+Arrows** | ten steps |
| **Ctrl+Arrows** | one pixel of the preview: the finest move the screen shows |
| **Alt+Arrows** | resize: its right edge (left and right arrows) or its top edge (up and down) by one step; **Alt+Shift** ten |

The panel stays on the page, and each press is laid out in place as a release is (the preview is not drawn again).

<a name="lining-panels-up-and-spacing-them-evenly"></a>

**Lining panels up and spacing them evenly.** While Arrange is on, its align bar takes the template controls' place
above the preview (the same row, so the preview keeps its size; the templates come back when Arrange is off). It acts
on the selected panels: click a box, then **Shift**+click the others.

| Control | What it does |
| --- | --- |
| **Align** *boxes* / *axes* / *axes + labels* | what is lined up or spaced. *Boxes*: the boxes Arrange shows, the panels' rects. *Axes*: the plot areas as the preview lays them out, which a panel's labels can move in from its box (by the page's edge or a neighbor). *Axes + labels*: the axes with their tick labels, axis labels, title and note band, as laid out: equal white space between them |
| **to** *selection* / *first selected* / *page* | what they are lined up with. *Selection*: all of them (left edges go to the leftmost; centers to the middle of all of them). *First selected*: the panel the editor shows (selected first), which stays put. *Page*: its edges or middle (for *axes + labels*, the padding in from its edge, as the layout keeps it). One panel selected is always lined up with the page |
| six buttons | line up the left edges, centers (one above another), right edges, top edges, middles (side by side) or bottom edges. One undo step, *Align panels* (*"Left edges lined up (axes, to the selection): raster_1, psth_1."*) |
| **Space**: across, up | equal gaps between the selected panels, across or up the page (two or more selected). Panels one above another move as one column (across), panels side by side as one row (up), so a grid keeps its columns or rows. With **Gap** blank, the outermost stay where they are and those between move (three columns or more; with *to page*, from the page's one edge to the other). One undo step, *Space panels* (*"Spaced 3 panels evenly across (axes + labels, 3 columns, 1.5 cm apart): ..."*) |
| **Gap** | blank: even gaps. A length, in the Layout section's **Units**: that gap between them, from the first in reading order (the leftmost; up the page, the topmost), from the first selected (*to first selected*), or the group centered on the page (*to page*) |

The panels only move, never change size, and stay on the page. By the axes or the labels, the app works out where
the layout would put them (the same rules as the preview: `figureAlign` over the last layout) and moves the boxes
until the axes or labels line up; a panel whose labels hold it against the page's edge or a neighbor goes as far as
it can, and the status bar names it. Each is laid out in place as a release is: nothing is drawn again while Arrange
is on. **Align**, **to** and **Gap** are preferences (`FigureAlignBy`, `FigureAlignTo`, `FigureAlignGap`), not part
of the config.
A burst of presses, each under a second after
the last, is one undo step (*Move panel* or *Resize panel*); the guides show
the nudged place and go a second after the last press. **Ctrl+Alt+arrows**
still select the panel above, below, left or right.

**The floating legend.** When the figure's legend floats in free space
(Style → **Legend** *Auto* and no legend panel), Arrange gives it a
dashed box too: drag or resize it, or right-click it and choose **Make it a
legend panel here**, and a legend panel takes that place (one undo step, *Add
panel*), so the legend stays where you put it instead of following the free
space; no plot area changes size. A click on the box, or a drag that ends
where it began, adds nothing.

A panel removed leaves its space free: New panel's *Largest empty space* fills
it, or drag a neighbor over it with Arrange.

<a name="the-new-panel-window"></a>

**The New panel window** (**New panel...**, and **Add** after it makes a blank
figure; *New panel*, modal) adds one panel to the selected figure. On the left a
tile per [panel type](EphysAnalysisConfig.md#panel-types), all nineteen
(`EphysAnalysisConfig.panelTypes()`: a type added there shows here too), each a
small representative plot of the type over its label (the type's description is
its tooltip): the type drawn by its real draw function on a small synthetic
dataset, its text stripped (`analysis/icons/panels/<type>.png`, made by
`tools/makePanelThumbnails`; a type without one, such as *Legend* until its picture is made, shows a gray placeholder).
Click a tile to pick the type (it turns amber; *PSTH* is picked when the window opens); the
right side follows it:

| Control | Effect |
| --- | --- |
| the type's label and description | what the type draws |
| **Name** | the panel's id (`<type>_<n>`, the first free, until you type one; another panel of the figure's name is refused with a red line, the window staying open; so is a second *Legend* panel: *"The figure already has a legend panel (legend_1)."*) |
| **Title** | the panel's own title (blank = none) |
| **Place** | *Largest empty space* (the largest rectangle of the page no panel covers; grayed, and refused with a red line, when the page has none), *Below*, *Above*, *Right of* or *Left of* the selected panel (named: *Below raster_2 (splits it)*, the selected panel keeping the half next to the new one), and *Draw it on the preview (two clicks)* (after **OK**, click one corner of its place on the preview, then the opposite one; Arrange switches on, Escape cancels; grayed until the preview shows the figure). *Fill the page*, and off, for a figure's first panel |
| **Key parameters** | **Reads** (the first layer's source, among the sources the type draws; a *Coherence* panel's **Seed** and **Partner**) and **Binding** (*Follows the observation* or *Fixed*; fixed and grayed out where the layer cannot follow), for every type but *Event traces*; then the type's own: *Raster* **Sort rows by** (trial order, the stop event or a trial parameter); *PSTH* **Bin width (ms)**, **Smooth SD (ms)**, **Measure**, **Draw as** (trace or heat map); *Continuous signal* **Stack** (overlaid lines or stacked rows), **Error band**; *Heat map* **Rows** (the layer's units or channels, or one unit's epochs: the binding then follows the observation), **Bin width (ms)**; *Unit waveforms* **Layout**; *Probe map* **Color by**; *Unit correlation* **Epoch rate**, **Correlation**; *Firing rate* **Measure**, **Draw as**; *Tuning curve* **Parameter**, **Series**; *Power spectrum* **Frequency (Hz)**, **Power scale**; *Spectrogram* **Frequency (Hz)**, **Moving window (s)**; *Coherence* **Frequency (Hz)**; *Phase coherence (ITPC)* **Frequency (Hz)**, **View** (*ITPC by frequency* or a *time/frequency coherogram*: `overTime`), **Moving window (s)**; *STRF (TORC / DMR)* **Stimuli from** (a stimgen presentation log, or a trial parameter naming the variant played: `stim.source`), **Stimulus file** (`stim.file`) and **Draw** (the STRF, its ripple transfer function or a DMR's conditioned response histogram: `view`); *Event traces* **Lines** (the active dataset's lines, several picked with Ctrl+click: an events layer and a row each) and **Draw as**; *Trial distribution*, *Trial histogram* and *Trial scatter* no **Reads** or **Binding** (a trials layer, always fixed) but their first layer's measure: **Trial measure** (*Delay from an event to another*, *Duration of an interval*, *Count of events after an event* or *A trial parameter*), **From (A)** (a line and its edge; grayed out for a parameter), **To (B)** (grayed out for a duration or a parameter), **Parameter** (the dataset's trial parameters; a parameter's only), then **Draw as** for a distribution (swarm, box, violin, points or line) or a histogram (bars, an outline or the ECDF) and a scatter's **Fit**; the [Trial measure window](#the-trial-measure-window) has the rest of the measure (which, scope, shifts, sequences, direction, gap, unit, label); *Legend* **Orientation** (auto, by the panel's shape; vertical; horizontal) and **Columns** (0 = automatic), and no source: it shows the figure's legend entries. Every other option keeps the type's default and is in the editor's sections |
| **OK**, **Cancel** | **OK** adds the panel (`onNewPanel`, `EphysAnalysisConfig.placePanel`) and selects it: the editor and the preview follow, a figure that observed the dataset observes what a following layer reads, and an automatic id follows the panel; the status bar says what was added and where, in the units picked (*"Added psth_1 (PSTH) in the free space, 9.0 x 6.0 cm at 0, 0. Its layer: units, follows the observation."*; *"... below raster_1 (raster_1 halved), ..."*; the first panel *"... filling the page, ..."*). **Cancel**, or closing the window, adds nothing |

The key parameters, and the panel's other options, start from the
[options you last set on a panel of the type](#remembered-panel-options)
rather than the type's defaults, when you have set some; the status bar
then names them.

<a name="figures-as-panel-types"></a>

**Saved figures as panel types.** Under the types, *Saved figures* has a tile
per figure you can place as one block (`FigureTemplate.panelTypes()`): first
the built-in **Raster over PSTH** (a unit's raster flush above its PSTH, both
following the observed unit), then each figure you kept with **Save as panel
type...** (under the figure list), by name. Its picture is the type pictures
of its panels, each painted into its rect. Picked, the right side shows its
name, description and shape (*2 panels: raster, psth; observes units*), the ids
its panels will have (**Name**, not editable: an id the figure has already
becomes the next free one, *psth_2*), **Place** (the same places as a
panel's), and one key parameter,
**Alignment**, when the saved figure has an event reference, window or trial
selection of its own: *This figure's* (its panels follow this figure's) or
*Its own, as saved* (each panel that followed the saved figure's takes the
saved figure's own; a panel's own stays). **OK** places all its panels as one
block, keeping their arrangement (`EphysAnalysisConfig.placeBlock`): the saved
figure's page is mapped onto the place picked (the free space, or the half of
the selected panel on that side), and every panel's rect with it, so Raster
over PSTH stays flush and in proportion. Each panel keeps its type, options,
layers, own alignment, note and overlays; the figure keeps its own
observations, page, layout, latency settings, Style and looks. The first
of the new panels is selected, the status bar says what came (*"Added Raster
over PSTH (raster_1, psth_1) below lfp_a (lfp_a halved)."*), and one **Undo**
takes the block off. The panels are copied, as a [template](#figure-templates) is: from
then on they are the figure's own, edited and moved one by one, and changing
the saved figure later changes no figure.

**Save as panel type...** asks for a name (the figure's id is offered) and a
description, and saves the figure shown as a figure template marked as a
panel type: it is in the **Template:** list with *(panel type)* after its name,
and can be applied, updated, exported, imported and removed as any template
(**Update** keeps it a panel type). The template window's **Save as...** has the
same box, **A panel type too**, unticked. A figure with no panel cannot be
saved as a panel type.

**Spacing** between panels is no setting of its own: the panels' rects place them, and **Padding** (above) keeps their labels clear of one another (with *Boxes mean* set to *plot area*).

**Changing a panel's type** (Panel → **Type**) starts its options afresh from
the new type's ([Panel options](EphysAnalysisConfig.md#panel-options)),
keeping the values both types have (bins, the baseline when the new type
takes its mode, measure, the mask after the stop event, y and color limits,
the trial group drawn, and the waveform inset from a raster, PSTH, firing rate or
tuning curve panel to another of them); a unit waveforms panel's waveform, or
an inset from or to one, starts over. It drops the
layers the new type cannot draw (a unit waveforms panel draws no LFP layer), makes the
layers it keeps fixed where the new type draws only fixed ones, and adds the
type's default layer when none is left. A type that is not aligned to events
(unit waveforms, probe map) goes back to the figure's event reference, epoch
window and trial selection; a trial distribution, histogram or scatter keeps
the panel's own trial selection (it takes one), its trials layer and that
layer's measures from one trial type to another, and starts the options the
new type cannot take from its defaults (a distribution's brackets become the
corner p on a histogram or scatter). The status bar says what changed (*"psth_2 is now a heat map
panel (was a PSTH panel): options reset; ..."*).

**Panel alignment.** With **Same as the figure** ticked the panel uses the
figure's event reference and epoch window and shares its time axis, so time
panels stacked in a column are labeled once, at the bottom
([shared time axis](EphysAnalysisConfig.md#shared-time-axis)). The rows then
show the figure's event and window, locked (grayed out). Unticking the box
copies the figure's current event reference and window into the panel as its
own, both, and opens the rows to edit: its own epochs, cut with its trial
selection (the figure's, unless the next box says otherwise), and an x axis of
its own; ticking the box goes back and drops the panel's own. The panel's title
then says what differs from the figure (*aligned to Stim offset, window [-0.1
0.3] s*), so nobody reads it as aligned like its neighbors. With the figure's
selection the panel's groups must match the figure's by label, or it is
skipped.

Under the event and window rows, the **Trial selection as the figure** box (an
aligned type only) does the same for the panel's trial selection, with the
Alignment tab's selection rows under it (**Group by**, **Filter**, the order,
...). Ticked, the panel uses the figure's groups, colors and legend, and the
rows show the figure's, locked. Unticking it copies the figure's selection (its
own, else the defaults') into the panel and opens the rows: the panel then cuts
its own epochs and groups, which are not matched to the figure's (and not cut by
**Per trial group**), colors them apart from the figure's and lists them in a
legend of its own inside the panel, titled with its grouping (*by Depth*, *all
trials* when it groups by nothing) when that differs from the figure's, or, with
another response, filter or set of trials than the figure's, with those (*its own
trials (Hit, groups by Depth)*). It still
shares the time axis while **Same as the figure** is ticked: the selection does
not change the event or window. Ticking the box again drops the panel's own;
an edit in the rows while it is ticked is not taken. Two buttons sit above the
rows: **Apply to all panels** (on while **Same as the figure** or **Trial
selection as the figure** is unticked) makes this panel's event reference, window
and trial selection the figure's and links every panel to them
(`adoptPanelAlignment`); **Re-link all panels** (on while any panel has its own
event, window or selection) sets every panel back to the figure's event,
window and trial selection; the panels' options stay their own
(`relinkPanels`). The status bar says what changed. A unit
correlation, firing rate or tuning curve panel's own window may also be a
*between* window (a fixed window is the only other mode).

A *Trial distribution*, *Trial histogram* or *Trial scatter* panel has no
event or window (its measure names its events): the section shows a note
(*"Trial panels use no event or window: they take the figure's trial
selection, or their own."*), **Trial selection as the figure** and the
selection rows only, without **Same as the figure**, the event rows or the
window rows. Unticked, the panel's own selection picks and groups its trials
(the panel keeps `ref` and `window` `"default"`). In the figure's **Alignment**
section the **Trial selection** group shows while the figure has an aligned panel or a trial
panel, and the **Event reference** and **Epoch window** groups only with an aligned one.

**Layers.** The list names the panel's layers (*units, follows the
observation*, *LFP, fixed: ch 3 5*, *events: Stim offset (marks)*; a name of
your own comes first, *(off)* ends an unticked one).
**Add** adds a layer of the source in the drop-down beside it, which offers
only what the panel's type draws
([source categories](EphysAnalysisConfig.md#source-categories), and *events
(a line)* only on a panel that shares the time axis: a raster, PSTH, continuous
signal, heat map or spectrogram, no longer a firing rate, tuning curve, power
spectrum, coherence or phase coherence panel); the layer is bound as the
type binds a new one, and fixed where it cannot follow the observation. **Remove**, **Up**
and **Down** edit the list; the order is the drawing order (the first
layer's first unit is a raster's top rows). A type that draws one layer
(heat map, unit waveforms, probe map, unit correlation) says in
red when it has more: only the first enabled one is drawn (a unit waveforms
panel in the *probe* layout takes more: the first layer is drawn, the others
frame their units in red). A *Spectrogram* is a one-layer type too (its first
signal or spike layer: LFP, MUA, SPIKE, AUX, CSD, sorted units or detected spikes),
and so is a *Phase coherence (ITPC)* panel (its first signal layer: LFP, MUA,
SPIKE or AUX; Validate warns of more).
A *Coherence* panel takes exactly two layers, the seed first and
its partner second (Validate refuses any other number): the seed's first
channel or unit is paired with each item of the partner, so *Up* and *Down*
swap their roles. A *probe* layout whose first layer follows the
observation draws one unit, and Validate warns: bind the first layer to fixed
units and add a layer that follows the unit to frame it. The rows below the
list edit the layer picked:

| Row | Effect |
| --- | --- |
| **Name**, **Enabled** | the legend and aesthetics label (blank = the unit's, channel's or event's own); unticked, the layer is kept and not drawn (`name`, `enabled`) |
| **Source** | what the layer reads: only the sources the type draws (`source`) |
| **Binding** | *Follows the observation*: reads the unit or channel picked over the preview (for the other spike source, the detections or units on its channel; for a signal, the column that records the unit's channel, or the observed column; AUX has no recording channel, so it can follow only a figure that observes AUX; a CSD layer follows by recording channel, so it draws the point at the site of the observed unit's or channel's channel, which only a CSD estimated at the electrode sites has: [The CSD](#the-csd-in-the-analysis-app)). *Fixed*: reads the items named below (a signal's **Signal channels** blank: every column, so an AUX layer fixed with no channels draws every AUX channel beside the unit's panels). Only spike and signal layers on a raster, PSTH, continuous signal, unit waveforms, firing rate or tuning curve panel (and a heat map's spike layer while its **Rows** are the unit's epochs) may follow; events layers, and any layer of the other types, are fixed, and so is an AUX layer under a figure that observes units or another signal (and any other layer under a figure that observes AUX): the editor sets it to *Fixed* and grays the binding out. A gray line says what the layer draws for the figure's observation ([What a layer reads](EphysAnalysisConfig.md#what-a-layer-reads); `binding`) |
| fixed units or detected spikes | unit classes (units), **Unit ids**, **Good units only**, **Responsive only**, **Max units**, **Shanks** and **On channels** (the recording channels kept; **Probe...** at its right picks both by clicking the probe, [below](#picking-channels-on-the-probe)): the Observations rows, for the layer's own units (`units`) |
| fixed LFP, MUA, SPIKE, AUX or CSD | **Signal channels**: the extract's columns drawn, blank = all, with **Probe...** at its right (not for AUX, which has no probe, nor the CSD, whose columns are its points: number them from 1, the top of each column first) (`channels`) |
| **Aggregate** | a fixed layer of a raster, PSTH, continuous signal, firing rate or tuning curve panel with several units or channels: *each* one on its own, or *their mean* with a band across them; a fixed LFP, MUA, SPIKE or AUX layer of a power spectrum, spectrogram or coherence panel (a CSD layer has *each point* only: its points are no vector's axes): *each channel*, or *their vector magnitude* as one item (each channel's 2 s running mean out first: e.g. a 3-axis accelerometer's movement, for a unit's coherence with it; [Spectral panels](EphysAnalysisConfig.md#spectral-panels)). Changing the panel's type sets an aggregate the new type does not offer to *each* (`aggregate`) |
| events | **Line** and **Edge** (the dataset's lines are listed; one can be typed), **Sequence** with **Edit...** (the *Event sequence* window), **Draw as** (*marks*: a mark at each event on a raster's rows, a line at each trial group's median latency on a PSTH or signal panel; *a spike train of its own*: the events drawn as a unit would be, on a raster, PSTH or heat map only; *a line from onset to offset*: on each raster row a line from each interval's onset to its offset, elsewhere a line per trial group from the median onset to the median offset, near the top; grayed out on an event-trace panel), for marks the **Marker**, its size and **Mark color**, and for a span **Mark color** (the line's color) and **Span line** (its style, width and opacity) (`event`, `eventsAs`; [Raster event marks](EphysAnalysisConfig.md#raster-event-marks)) |
| trials | **Trial measure**: the layer's measure by name (`trialMeasureLabel`, *Stim onset → Platform offset (ms)*) with **Edit...**, which opens the [Trial measure window](#the-trial-measure-window); a *Trial scatter*'s **Trial measure (x)** the same for its x (`measure`, `xMeasure`). The binding shows *Fixed*, grayed out. The list names the layer *trials: Stim onset → Platform offset (ms)* (a scatter's *... vs Trial onset → Stim onset (ms)*) |
| **Color**, **Line style** | *auto*: each trial group's color, and the line style by the layer's order (solid, dashed, dotted, dash-dot); or one color and line style for the layer's traces. On an event-trace panel, *auto* is a palette color per line and the panel's level line style. Event marks and spans have their own (`color`, `lineStyle`) |

<a name="options"></a>

**The panel type's rows.** A panel type's settings (`options`; the fields are in
[Panel options](EphysAnalysisConfig.md#panel-options)) are in three sections,
cut by what an edit costs, so the section tells you what a change will do:

| Section | Holds | An edit |
| --- | --- | --- |
| **Analysis** (*Analysis — PSTH*) | what is computed: an STRF panel's **Stimuli from**, **Stimulus file** (with **Browse...**), **Item, parameter**, **Tolerance (s), one STRF per**, **Grid (Hz), lags, skip (ms)**, **Significance p, RTF padding** and **CRH bins (Hz, c/o), lag (ms)** ([STRF panels](EphysAnalysisConfig.md#strf-panels-torcs-and-dynamic-moving-ripples): the Item's or Parameter's field and the Tolerance gray out where the source does not use them); **Filter** (a continuous, heat map, spectrum, spectrogram or coherence panel: the filter its signal layers are read through, in words, and **Filter...**, [below](#a-panels-filter)), **Bin width (ms)**, **Smooth SD (ms)**, **Measure**, **Baseline** and **Baseline span (s)**, the auROC rows (the folded **auROC** group), **Normalize**, **Mask after the stop event**, **Signal**, **Epoch rate**, **Correlation**, **Fisher z transform**, **Detrend over the session**, **Parameter** and **series**, **Rows**, **Row order**, **Trial group drawn**, **Color by** (a probe map's value), the spectral panels' **Time base**, **Range (s)**, **Segment (s)**, the folded **Tapers** group (**Tapers**, **TW, K**, **W (Hz), p**, **Pad**), **Frequency (Hz)**, **Detrend**, **Sampling (Hz)**, **Over time** and **Moving window (s)**, the trial panels' **Categories**, **Series**, **Bins**, **Fit** and **Correlation**, and under **Statistics** the trial panels' **Summary**, the **Error** row (*Off*, *mean ± SEM*, ..., with its **resamples**; a spectral panel's *Off*, *theoretical* or *jackknife* with its p-value), **Test** with its pairs and **P adjustment** with its alpha | computes the figure again (`figureCompute` reads the row) |
| **Display** (*Display — PSTH*) | how it is drawn: **Draw as** (a PSTH's trace or heat map, a firing rate panel's bars, boxes or points, an event-trace panel's bars or level, a distribution's swarm, box, violin, ... and a histogram's bars, outline or ECDF), **Trace**, **Fill**, **Smoothed line**, **Stack**, **Onset line**, **Trial count**, **First-spike marks**, **Latency box plot**, **Band fill**, **Band edge**, the raster's **Sort rows by**, **Sort event**, **Sort sequence**, **Rows by group first**, **Show y ticks**, **Tick color**, **Row bands** and **Tick width**, **Single trials** (a continuous panel's, with **at most**; an event-trace panel's), the waveforms panel's **Layout**, **Power scale**, **Show phase**, the event traces' **Color by**, **Height**, **Bar outline**, **Narrowest bar**, **Level line**, **Row line**, **Row line style** and **Row spacing**, the trial panels' **Points**, **Also show**, **Show tests**, **Opacity** and **Marginals**, a legend panel's **Entries** and **Place in panel**, a probe map's **Unit labels** and **Color waveforms by value**, and an STRF panel's **Draw** (the STRF, the ripple transfer function or the conditioned response histogram, with the CRH's spikes or spikes/s) and **STRF** (**Significant only**, **Outline**, **Statistics**) | redraws the plot, nothing computed again |
| **Axes** (*Axes*) | what sets an axis: **Axes box**, **X axis**, **Y axis**, **Show (x, y)**, the trial panels' **Scales (x, y)** and **X limits**, a spectrogram's, coherence's or phase coherence panel's **Frequency axis**, **Y limits**, **Colormap**, **Color limits**, **Color bar** | redraws |

A sub-heading cuts a section's long run of rows: **auROC** and **Tapers** in
Analysis are folded away until opened (a click on the **▸** opens them; the
choice is remembered), **Statistics** is plain. Each of the three sections has
**Apply to all panels** in its header ([below](#apply-to-all-panels)). The rows by
panel type, with every row's meaning:

| Panel type | Rows |
| --- | --- |
| Raster | **Sort rows by** (blank = trial order, *stop*, *event*, *latency* = the figure's first-spike latency (its **First-spike latency** section), none last, or a trial parameter) and its direction, **Sort event** and **Sort sequence** (with *event*), **Rows by group first**, **Tick color** (*groups* = each trial group's color, as the PSTH colors its traces, or one color for every tick, which a layer's own **Color** overrides) and **Row bands** (behind the rows: *none* (the default), *groups* (a pale band of each group's color) or one color for every group), **Tick width** (points; 0 = the plot design's width; `options.tickWidth`), **First-spike marks** (a summary beside **First-spike marks...**, below), **Onset line** (*Off*, *One line (every epoch)* or *A line per trial group*: the unit's response onset, `options.onsetLine`), **Show y ticks** (off by default: the y axis has no tick marks or epoch numbers, only its label; `options.yTicks`), **Mask after the stop event**; its waveform inset: the [Waveform section](#the-waveform-section) |
| PSTH | **Bin width (ms)**, **Smooth SD (ms)**, **Measure**, **Baseline** (with *auroc*) and its **Baseline span (s)**, the auROC rows (with the *auroc* baseline), **Mask after the stop event**, **Draw as** (*trace* or *heat map*), **Trace** (*bar* or *line*), **Fill** and its opacity, **Smoothed line** (**Draw**, its **SD (ms)**, 25 by default, and **Legend**, on by default, its entry in the legend: a line over each group's PSTH, smoothed on its own from the unsmoothed bins, so **Smooth SD (ms)** smooths the histogram alone; a change of the line's only redraws; [Smoothed line](EphysAnalysisConfig.md#smoothed-line)), **Normalize**, **Stack** (*Off (overlaid)* or *One row per group*, with its **spacing**, the row step in row heights), **Latency box plot** (a summary beside **Latency box plot...**, below), **Onset line** (as a raster's), **Trial count** (*Off*, *Text in the plot (n = 24)* or *In the legend entries*: the trials each group has, [Trial counts](EphysAnalysisConfig.md#trial-counts)), **Error** (the band over the epochs: *Off*, *mean ± SEM*, *mean ± SD* or *bootstrap 95% CI*, with its **resamples**, open with the bootstrap; `options.errorType`, `errorResamples`), **Band fill** (*auto*: the trace's color, or one color; its **opacity**, blank: opaque, paled) and **Band edge** (*none*, *auto* or a color, its style and width; grayed out while **Error** is *Off*) ([Error bands](EphysAnalysisConfig.md#error-bands)), **Y limits** (the mode, and in a stack the rows' scale); its waveform inset: the [Waveform section](#the-waveform-section); as a heat map, **Colormap**, **Color limits** and **Color bar** instead of **Trace**, **Fill**, **Smoothed line**, **Stack**, **Latency box plot**, **Error**, the band's rows and **Y limits** |
| Event traces | **Draw as** (*solid bars (onset to offset)* or *a logic level (a line)*), **Single trials** (*every epoch overlaid in the line's row*, translucent, or *a sub-row per epoch*, with **group bands**), the sub-rows sorted as a raster's rows by the raster's **Sort rows by** (and its order), **Sort event**, **Sort sequence** and **Rows by group first** (grayed out while overlaid), **Color by** (*line*: the layer's Color, else a palette color; or *trial group*), **Height** (a share of the row) with its **opacity** (blank: 0.3 overlaid, 1 in sub-rows), **Bar outline** and its width (bars), **Narrowest bar** (bars: points; a bar drawn narrower, a zero-length interval too, also gets a tick this wide through its middle; 0: none), **Level line** style and width (a line; a layer's own Line style wins), **Row line** (**Draw**, its color) and **Row line style** (style, width), **Row spacing**. Its layers are events layers only, one line each, a row each ([Event traces](EphysAnalysisConfig.md#event-traces)) |
| Trial distribution | **Categories** (the x axis: *trial groups*, *a trial parameter*, *session* or *measure (layer)*; with a parameter, its name and its bins beside it: blank, each value; *n*, n equal-width bins; ascending values, the edges), **Series** (the colors within a category, the same four, with a parameter's name and bins; not the categories' grouping), **Summary** (*mean* or *median*) with the **Error** row (*Off*, *mean ± SEM*, *mean ± SD*, *bootstrap 95% CI* or *interquartile range*, its **resamples**), **Test** (*auto*: rank-sum for 2 categories, Kruskal-Wallis for more; *none*; *Wilcoxon rank-sum*; *t-test*; *Kruskal-Wallis*; *one-way ANOVA*) with the **pairs** (*all pairs* or *each against the first*), **P adjustment** (Holm, Benjamini-Hochberg, Bonferroni, none) with **alpha** (`testAlpha`), **Show tests** (*brackets, stars and the p*, *the p in a corner*, *off (the caption only)*) with the pairs bracketed (*the significant pairs* or *every pair*), **Draw as** (*swarm*, *box*, *violin*, *points (jittered)*, *line (the summary per category)*) with **x at values** (points or a line: a parameter's levels at their values), **Points** (the size, and with points the **jitter**), **Also show** (*the summary*: its mark over a swarm, points or violin; *n in the tick labels*), **Scales (x, y)** (the y: linear or logarithmic), **Y limits**. The rows a value does not use are grayed out (a parameter's name and bins without *a trial parameter*, the test's rows with *none*). Its layers are trials layers, each with its measure ([Trial measures](EphysAnalysisConfig.md#trial-measures)) |
| Trial histogram | **Series**, **Summary** and **Error**, **Test**, **P adjustment**, **Show tests** (*the p in a corner* or *off*) as a distribution's; **Draw as** (*bars*, *an outline*, *the cumulative distribution (ECDF)*) with the **normalization** (*count*, *probability*, *density (pdf)*; grayed out for the ECDF), **Bins** (*automatic*, *a count* with its count, *a width* with its width in the measure's unit), **Opacity**, **Also show** (*the summary*: a dotted line at each series' summary), **Scales (x, y)** (the x), **X limits** (blank: automatic) |
| Trial scatter | **Series**, **Summary** and **Error**, **Test** (y across the series), **P adjustment**, **Show tests** (*the p in a corner* or *off*); **Fit** (*none*, *a line*, *a quadratic*, *a cubic*, *a moving mean*, *a moving median*) with its **95% band** (a line or polynomial) and its **window** (a moving one, in points), **Correlation** (*Pearson*, *Spearman*, *none*), **Marginals** (*histograms beside the plot*, with their **size**, 0.1 to 0.5 of the box), **Points** (the size), **Opacity**, **Scales (x, y)**, **X limits**, **Y limits**. Its layers' **X measure** is the x ([Layers](#figures-tab) above) |
| Continuous signal | **Filter** ([A panel's filter](#a-panels-filter)), **Baseline** and its window, **Stack** (*Off (overlaid)*, *One row per group* or *One row per channel*, with its **spacing**), **Signal** (mean or median; as recorded, rectified, or *Vector magnitude*: the layer's channels as one trace, √(x² + y² + z²) in each epoch after the baseline, e.g. a 3-axis accelerometer's AUX channels with Baseline *subtract*), **Error** (*Off*, *mean ± SEM*, *mean ± SD*, *bootstrap 95% CI* or *interquartile range*, with its **resamples**), **Band fill** (*auto*: the trace's color, or one color; its **opacity**, blank: opaque, paled) and **Band edge** (*none*, *auto* or a color, its style and width; grayed out while **Error** is *Off*), **Single trials** (*Off*, *Faint, behind the mean* or *Only the trials*) with **at most** (the most epochs drawn, 100 by default, picked evenly over their order; the traces sit under every band and mean; grayed out while *Off*), **Y limits** |
| Heat map | **Filter** (a signal layer: [A panel's filter](#a-panels-filter)), **Bin width (ms)**, **Smooth SD (ms)**, **Measure** and **Mask after the stop event** (a spike layer), **Baseline** (*auroc* for a spike layer, with the auROC rows; the map is then of auROCs in the diverging colormap), **Rows** (*the layer's units or channels*, or *one unit's epochs (trials)*), **Row order** (*probe*, *peak* or *modulation*, the last only with the auROC baseline), **Stack** (*One image row per group*: a block of rows per group, **Trial group drawn** hidden), **Color limits**, **Color bar**; the group drawn is **Trial group drawn** (Analysis). With *one unit's epochs (trials)* a row is an epoch of one unit, every group at once, sorted as a raster's rows: the raster's **Sort rows by** and its direction, **Sort event** and **Sort sequence** (with *event*) and **Rows by group first** show, **Row order** and **Trial group drawn** hide, and the layer may follow the observation (its Binding row opens for a spike layer; otherwise fix it to one unit). The map is one unit's epochs: a layer that follows the observation through a channel (a channel observation, or the other spike source) keeps every unit on it, which Validate refuses, and a layer that still keeps several is skipped with *A heat map of trials draws one unit: this layer keeps n*. The groups are a color strip along the left edge, the y label names the sort, and the auROC baseline is refused |
, **Band fill** (*auto*: the trace's color, or one color; its **opacity**, blank: opaque, paled) and **Band edge** (*none*, *auto* or a color, its style and width; grayed out while **Error** is *Off*) (the look of the means' bands), **Y limits** (what is drawn, its scales and label: the [Waveform section](#the-waveform-section)) |
| Probe map | **Color by** (*rate*, *nSpikes* or *nUnits*; the New panel window lists them as *rate (spikes/s)*, *spike count* and *units per site*), **Unit labels, with arrows** (each unit's name beside its shank, clear of the units, an arrow to each; the channel numbers are left off then), **Color waveforms by value** (`waveColor`: with the units drawn as waveforms, each glyph takes the color of its unit's rate or spike count in the color scale, with a color bar; **Band fill** (*auto*: the trace's color, or one color; its **opacity**, blank: opaque, paled) and **Band edge** (*none*, *auto* or a color, its style and width; grayed out while **Error** is *Off*) (the look of the glyphs' bands), **Color limits**; its units drawn as waveforms instead of circles: the [Waveform section](#the-waveform-section) |
| Unit correlation | **Epoch rate**, **Correlation**, **Fisher z transform**, **Detrend over the session** (`detrend`, on by default: each unit's responses less their moving mean over the epochs, so a drift both units share is not a correlation), **Baseline**, **Bin width (ms)** and **Smooth SD (ms)** (for the *peak* rate), **Color limits** |
| Firing rate | **Measure**, **Baseline** (*none*, *subtract*, *ratio* or *zscore*) and its **Baseline span (s)**, **Draw as** (*bars (mean, error bar)*, *boxes* or *points (each epoch)*), **Error** (the error bars, as the PSTH's; grayed out but with *bars*), **Y limits** (its waveform inset: the [Waveform section](#the-waveform-section)) |
| Tuning curve | **Measure**, **Baseline** (as the firing rate panel's) and its window, **Parameter** (the trial parameter on the x axis; blank: the figure's first group-by parameter, else the first numeric one) with **series** (one curve per value of another trial parameter; blank: one curve), **Stack** (*One row per series*), **Error** (the error bars, as the PSTH's), **Y limits** (its waveform inset: the [Waveform section](#the-waveform-section)) |
| Power spectrum | **Filter** (its signal layers: [A panel's filter](#a-panels-filter)), the Chronux rows: **Time base** (*the panel's epochs* or *segments of the recording*, with **Range (s)** and **Segment (s)**), **Tapers** (*TW and K* or *W (Hz) and p*, with **TW, K** or **W (Hz), p**), **Pad**, **Frequency (Hz)**, **Error** (*Off*, *theoretical* or *jackknife*) with its p-value, **Band fill** (*auto*: the trace's color, or one color; its **opacity**, blank: opaque, paled) and **Band edge** (*none*, *auto* or a color, its style and width; grayed out while **Error** is *Off*), **Detrend**, **Power scale** (*dB*, *log axis* or *linear*), **Sampling (Hz)** (with a spike layer), **Stack** (*One row per group*) and **Y limits** |
| Spectrogram | **Filter** (a signal layer), **Tapers** (as above), **Pad**, **Frequency (Hz)**, **Detrend**, **Power scale** (*dB* or *linear*), **Sampling (Hz)** (with a spike layer), **Moving window (s)** with its step, **Baseline** (*none*, *db*, *percent*, *zscore* or *ratio*) with **Baseline span (s)**, which must lie inside the panel's window and be at least one **Moving window** long (the baseline is the windows that lie wholly inside it), **Stack** (*One image row per group*, **Trial group drawn** hidden), **Frequency axis** (*linear* or *logarithmic*: the low frequencies spread out, ticks at 2, 5, 10, 20, 50 ... Hz, the 0 Hz row left out; a stack's rows too; nothing computed again), **Color limits** and **Color bar**; the group drawn is **Trial group drawn** (Analysis) |
| Coherence | **Filter** (its signal layers, both read through it), **Time base** with **Range (s)** and **Segment (s)**, the tapers, **Pad**, **Frequency (Hz)**, **Error** with its p-value (*jackknife* gives the band and the confidence level, *theoretical* the level), **Band fill** and **Band edge** (as a power spectrum's), **Detrend**, **Sampling (Hz)**, **Show phase (under the magnitude)**, **Stack** (*One row per group*: the magnitude's rows, or over time an image row each) and **Y limits** (blank: 0 to 1); **Over time (a coherogram)** swaps the error, phase and y limits for **Moving window (s)**, **Color limits** and **Color bar**, adds **Trial group drawn** and, on the panel's epochs, puts the image on the figure's time axis; it takes spike layers as well as signals (spike-field and unit-unit coherograms). Its two layers may be signals at different rates (an AUX layer and an LFP layer): the faster one is resampled to the slower one's rate |

#### A panel's filter

On a continuous, heat map (of a signal), spectrum, spectrogram or coherence
panel, the Analysis section's first row, **Filter**, says the filter the
panel's signal layers are read through (*none*, or *Theta 4-8 Hz*; its
tooltip the filter in full), and **Filter...** opens the
[Filter window](#filtering-signals) on it, drawn at the rate the panel's
first signal layer is read at in the active dataset (the window notes the
Data tab's filter of that signal, which runs first). **OK** is an edit of the
panel like any other: **Undo** takes it back, and with several panels
selected it goes to each that takes a filter. The figure computes again:
each channel's whole recording filtered, then cut into epochs. **Apply to
all panels** in the Analysis header copies the filter to every other panel
that takes one, so a figure can be filtered alike in one step; or draw one
channel raw in one panel and its theta band in the next. Spike layers are not
filtered (`options.filter`, [Filtered signals](EphysAnalysisConfig.md#filtered-signals)).

#### The CSD in the analysis app

The Signals step's current source density (CSD) is a signal like the LFP: the
**CSD** column of the datasets table shows ✓ when a dataset has it, **Observe**
and a layer's **Source** offer *CSD*, and **Downsample...** and **Filter...**
list it. Its columns are *points* along the probe, not channels, in µA/mm³,
positive for a source:

- With a CSD estimated **at the electrode sites**, each point is a site and
  acts as that site's channel: a layer that follows the observation draws the
  point at the observed unit's (or channel's) site, and the picker lists
  `CSD ch 7  -320 µm`. With one estimated **every N µm**, a point lies between
  sites and has no channel: it is named by its label (`sh1 z120`), cannot be
  starred, and neither follows nor is followed (the layer is skipped with the
  reason). A pick by shank, and the probe order, work from each point's own
  place on either.
- **Signal channels** and **On channels** number the points from 1, the top of
  each column first; **Probe...** is grayed out for the CSD.
- A **heat map** of a CSD layer shows each column of the CSD (a shank, and
  within it each x position) as one block of rows from the top of the probe down,
  whatever **Row order** and the sort looks say (*peak* is not used for it). A dark
  line separates the blocks, the y axis names each block (*sh0*, *sh1*, *sh0 x8*;
  *· <session>* after it across datasets) instead of a label per row, and
  pointing at a row gives that point's own label. The colors are symmetric about
  zero in blue-white-red (a sink blue, a source red) and the color bar is in
  µA/mm³. The dark line is the part *CSD column divider* in the aesthetics
  editor. The observation list and stacked traces follow the same order.
- A **continuous signal** panel draws each point, in *Amplitude (µA/mm³)*. When
  its layers have different units (an LFP and a CSD), the overlaid axis says
  *Amplitude (mixed units)*; stacked by items each row has its own scale, its
  unit in its name, and the label *Channel (each row on its own scale)*; stacked
  by groups the label is *<groups> (mixed units: no common scale)*. Validate
  warns of such a panel.
- A point whose site averages two channels is named *A+B* and is found when you
  pick or follow either channel.
- *Their vector magnitude* (a layer's **Aggregate**, a panel's *magnitude*
  transform) is refused for the CSD, with Validate naming the layer. The
  other aggregates work.
- A dataset without a CSD skips the layer with *No CSD: switch on CSD ...*
  ([Why is my figure skipped?](#why-is-my-figure-skipped)).

The details of the fields are in [The CSD](EphysAnalysisConfig.md#the-csd).

#### Picking channels on the probe

Each Channels row of the editor has a **Probe...** button at its right:
Observations' **On channels** (sorted units or detections) and **Signal
channels** (a signal's channels), a fixed layer's **On channels** and **Signal
channels**, and Probe layout's **Channels**. It opens the *Pick on the probe*
window (`ProbePickDialog`, modal), which draws the probe of the active dataset
at its true site positions, as the dataset browser's
[Channels tab](EphysDatasetBrowser.md#shanks-and-channels) does (`ProbePicker`):

- **Shanks** and **Channels** at the top hold the pick: the probe map's
  shanks (kcoords) and recording channels (1-based: the map's chanMap + 1),
  typed as `1:16`, `3 7 12` or `1:4 9`; blank = all. **All** blanks both.
- A click on a site picks or drops its channel; a click on a shank (its body
  or its name under the tip) picks or drops the shank. The fields follow, and a
  field typed redraws the probe. A site is kept when both lists hold it:
  kept sites are filled, a picked site on a shank left out is ringed, the rest
  gray. A line under the probe counts them (*"Kept: 12 of 64 sites."*), in red
  when none is kept, and names a pick this probe does not have (*"Not on
  this probe: channels 70 71."*): another dataset may have it, so it is kept.
- A pick of a signal's channels (Observations' or a layer's **Signal
  channels**) has no Shanks field, since a signal's columns have no shank
  filter: a click on a shank picks every channel of its sites (all the sites
  drawn on it, whatever their kcoords groups), or drops them
  all when they are all picked already, and a shank whose sites are all
  picked is tinted.
- **OK** writes the pick into the rows (a run of channels as `a:b`,
  *"1:16 33:48"*) and the figure, as one edit named after the row (*Undo On
  channels*, *Undo Probe layout: Channels*); with several panels selected a
  layer's goes to each, as a typed edit does. A bad field (*"Channels: "x" is
  not a number"*, a range typed backwards such as `32:17`, a channel under 1)
  shows why in red and keeps the window open. **Cancel** changes nothing. Another figure, panel or layer shown
  closes the window, as canceled.
- With no dataset open (before a scan), or a dataset without a probe map,
  the window says so and the fields still take numbers typed. AUX has no
  probe, and the CSD's channels are its points: their **Probe...** is grayed out, and their columns are typed.

Typed in the editor's own rows (channels, shanks, unit ids), a list is numbers
and ranges: `1 3 5`, `1, 3, 5`, `[1 3 5]`, `1:16` or `1:2:15` (every second
one). Only a blank row, or the word *all*, means all. Text that is not
understood (`1-16`, `16:1`) is not applied: the row goes back to what it held,
and the status bar says why. The other typed rows do the same: **Max units**,
**Depth range**, a trial panel's bins, an STRF's skip, **X limits**, **Y
limits** and **Color limits**.

In a script, set the fields: `observe.units.shanks`, `observe.units.channels`,
`observe.channels`, a layer's `units.shanks`, `units.channels` and `channels`,
and `probe.shanks`, `probe.channels`
([EphysAnalysisConfig](EphysAnalysisConfig.md#unitselection)).

<a name="the-trial-measure-window"></a>

**The Trial measure window** (a trials layer's **Trial measure** row, **Edit...**; a
trial scatter's **Trial measure (x)** row for its x; *Trial measure*, modal, one at a
time) edits the number each trial gives, the layer's `measure` (or
`xMeasure`), a [TrialMeasure](EphysAnalysisConfig.md#trial-measures):

| Row | Effect |
| --- | --- |
| **Kind** | *Delay from an event to another* (`delay`: from A to B), *Duration of an interval* (`duration`: A's interval, onset to offset), *Count of events after an event* (`count`: the B events after A, up to the trial's end), *A trial parameter* (`param`: a trial column) |
| **From (A)** | the event each trial's value starts from (`from`): the Alignment tab's event rows, **Line**, **Edge**, **Which**, **n**, **Scope**, **Offset (s)**, **Length (s)**, **Time range (s)**, **Shift by** and **Sequence** with **Edit...** (the *Event sequence* window, modal over this one). Hidden for a parameter |
| **To (B)** | the event the value is measured to, or the events counted (`to`): the same rows, shown for a delay and a count. **Which** *all* gives a value per B, several per trial |
| **Direction**, **Max gap (s)** | a delay's direction (*after*: the first B at or after A; *before*: the last B at or before A, a negative value); the gap (a delay: a B further from A is dropped and counted; a count: its window ends at A plus the gap at the latest; blank = no limit) (`direction`, `maxGapSec`) |
| **Parameter** | a trial parameter's column (the active dataset's parameters are listed; one can be typed) (`param`) |
| **Unit** | a delay's or a duration's *ms* or *s* (`unit`) |
| **Label** | blank: automatic. The gray line under it shows the label the measure gets (`trialMeasureLabel`, *Stim onset → Platform offset (ms)*), at every edit (`label`) |
| **OK**, **Cancel** | **OK** checks the events (`eventRef`), the gap and a parameter's name (what is wrong shows in red on the label's line, and the window stays), gives the layer the measure as one edit (*Undo Trial measure*, or *Trial measure (x)*) and closes the window; the Trial measure row and the layer's name in the list follow. **Cancel** closes it, changing nothing. Another figure, panel or layer shown closes it too |

#### The Waveform section

The **Waveform** section (in the PANEL supersection, under Axes) holds the
selected panel's unit waveform, `options.waveform`
([Panel options](EphysAnalysisConfig.md#panel-options)): on a raster, PSTH,
firing rate or tuning curve panel an inset, the panel's first unit's waveform
on its peak channel drawn in a corner of the panel, in the panel's data units
as the Review tab draws it (a layer drawn as its units' mean has none); on a
unit waveforms panel the panel itself; on a probe map each unit's glyph
(*Off*: a circle per unit, colored by its value). It shows for every panel type whose
layers may be spikes, titled by its role and the panel's id (*Waveform inset on psth_1*, *Waveforms on wave_1*, *Unit glyphs on probemap_1*), and starts with a note on
what it sets there. A heat map, unit correlation or spectral panel
draws no waveform: the section holds only the note, which says why and
suggests a Unit waveforms panel beside it (the search, asked for one of its
rows, says the same). A panel of signals or events only (continuous, event
traces) has no Waveform section.

| Row | What it sets |
| --- | --- |
| Waveform | *Off* (no inset; a probe map's circles; a unit waveforms panel cannot be off), *Mean*, *Individual spikes* (thin, pale), *Mean + individual spikes* or *Template* (a sorted unit's: no spikes read; `mode`: `off`, `mean`, `subsample`, `both`, `template`), and at its right the mean's error band, *No band*, *± SD* or *± SEM* (`band`: over the spikes the mean is over; open with *Mean* or *Mean + individual spikes*). A unit whose spikes cannot be read draws its template as the mean, and says so |
| Spikes drawn | how many of the unit's spikes are drawn one by one, at random but the same each time; a sorted unit's mean is over them, so it counts for *Mean* too (`maxSpikes`) |
| Time span (ms) | the x scale: the span drawn, from and to, ms from the spike; a blank field is the cut's edge, both blank the whole cut (`timeMs`: `[]`, or `[from to]` with `-Inf` / `Inf`). A span that misses the waveform draws all of it |
| Amplitude range | the y scale: *Each unit's own range* (the waveform fills its box or tile), *One range for the units drawn* (a unit waveforms panel: the units' sizes can be compared, with a scale bar on the probe), or *Fixed range* with the range at its right in the waveform's units, µV for most (`ampScale`: `unit`, `common`, `fixed`; `ampLim`); a fixed range is the same for every observation, and an inset or probe glyph cuts what lies beyond it at its edge. On a unit waveforms panel in the grid layout the panel's own **Y limits** (Axes), when not *Auto*, win |
| Inset size / Glyph size | the inset's **width** and **height**, each a factor of its default, a third of the panel's (0.25 to 3); on a probe map or a unit waveforms panel in the probe layout each glyph's (`width`, `height`). The row says what it sizes: **Inset size** on a raster, PSTH, firing rate or tuning curve panel, **Glyph size** on a probe map or a unit waveforms panel in the probe layout |
| Inset location | where the inset sits (a compass point; `location`) and **Axis box** (its outline and pale ground; `box`): an inset only |
| Labels | **Peak-to-peak** (the mean's, over the whole cut; `showPP`) and **Spike count** (the unit's spikes in the whole recording; `showCount`); not on a probe map (its **Unit labels**, in Display, name the units) |
| On the probe | **Sites** (the probe's sites behind the waveforms; `showSites`) and **Unit names** (`showNames`): a unit waveforms panel in the probe layout only |

Every row but **Waveform** is grayed out while it is *Off*, **Spikes drawn** with
*Template*. **Apply to all panels**
(in Display's header) copies the inset to every raster, PSTH, firing rate and tuning
curve panel of the figure, and a type change from one of these to another
keeps it. The inset's mean and spikes take their colors and line widths from
the right-click editor's looks (`waveMean`, `waveSpikes`).

**Y limits** (every panel with a y axis of values) is a drop-down beside the
limits' field, which is open only for *Fixed*: *Auto* (the axis fits the data;
in a stack each row fits itself), *Shared by rows* (a stack's rows on one
scale), *Shared by batch* (every observation of a **Generate selected figure** or Export
**Run** of the figure on one range, the union over the run's datasets: the
preview draws its own range, and its status line says so) or *Fixed* (the two
values typed: `yLimMode`, `yLim`; [Y limits](EphysAnalysisConfig.md#y-limits)).

**Color limits** (every panel drawn as an image or colored map) sets the color
scale: blank is automatic, else two ends, low then high. Each end is a number,
`min` or `max` (the smallest or largest value the panel draws), or a
percentage of either: `0 max`, `min 0.5`, `min 80%max` (the top fifth
saturates), `-max max` (symmetric about 0). The ends follow the data, so every
unit or channel of a run fills its own scale from the same rule. Ends that come
out in the wrong order (`min 0` on data all above 0) draw the automatic scale
([Color limits](EphysAnalysisConfig.md#color-limits)).

**Color bar** (a heat map, a PSTH drawn as one, a spectrogram, a coherence or
phase coherence panel over time) puts the color bar *inside the axes* at
their right edge, or *outside, on the right*. *auto* (the default) keeps it
inside when another time panel shares the column, so the plot keeps its
width and its time axis lines up with the panels above and below; else
outside. Outside, the panels lined up with this one narrow with it, so the
time axes still line up (`colorbar`;
[Color bar](EphysAnalysisConfig.md#color-bar)).

**Stack** draws a panel's trial groups in rows of their own instead of
overlaid, the first on top (as a raster lists them): a PSTH's, a continuous
panel's (or its channels: *One row per channel*), a heat map's, a tuning
curve's series, a spectrum's, a spectrogram's and a coherence panel's. Line rows
name their groups on the left axis and each row's top (a PSTH's peak) on the
right, so their **Y axis** side grays out; image rows (heat map, spectrogram,
coherogram) share the time axis and one color bar, each with its group's color
strip, and **Trial group drawn** hides. The **spacing** is the row step in row heights
(1: the rows touch). A single group is not stacked, a second layer is drawn into
the rows, and a raster panel above a PSTH shows the groups' rasters. A raster
(its groups are blocks already), a firing rate panel (its groups along x), and
waveforms, probe map, unit correlation and event-trace panels show no **Stack**
row; going to it from the search says why ([Stacks](EphysAnalysisConfig.md#stacks)).

**First-spike marks...** (a raster's **First-spike marks** row) and **Latency box
plot...** (a PSTH's **Latency box plot** row) open a modal window on the selected
panel's [first-spike latency](EphysAnalysisConfig.md#first-spike-latency)
look; the row beside each button sums it up (*off*, or e.g. *on, ◆ red*). How
the latencies are found -- the method, its window and baseline -- is the
figure's, in its **First-spike latency** section, one for every panel; the
window's note says it (*The latencies are the figure's ...: the first spike in
[0 ms to the window's end]*). Both windows have the on box (*Mark each
epoch's first spike*, *Draw the box plot of the first-spike latencies*) and the look: the raster's
**Marker** and its size, **Color** (*groups*: each trial group's color, or a
color name or #RRGGBB; its swatch opens the [color chooser](#picking-a-color)) and **Filled**; the PSTH's **Color**, **Line** (style and
width of the box's outline and whiskers), **Box height** (each box's lane, a
share of the PSTH's height), **Fill opacity** and **Outliers** (marker and size;
*none* hides them). The rows under the on box are grayed while it is off. **OK**
gives the panel the settings as one edit, named in the Edit menu (*Undo
First-spike marks*, *Undo Latency box plot*). **Cancel** changes
nothing. The raster then marks each epoch's first spike on its row, over the
ticks, in every block; the PSTH draws a box plot of the latencies per trial
group in a band above its traces, or with **Stack** in each row. **Apply to all
panels** takes them to the other panels of the same type.

**Draw as** *heat map* draws a PSTH panel's unit as an image instead: a row
per trial group, the first on top, labeled with the groups' values, each bin
colored by its rate (after measure, smoothing, baseline and normalize). The
colors span that unit's rows only, not the other units', so each unit's
preview fills the scale; **Color limits** fixes the scale (an auROC is on 0
to 1) or sets it from the unit's rows (`0 max`, `min 80%max`) and **Colormap** picks the colors (*auto*: **Heat colors** in
Style, else the design's; or a colormap function's name). A color bar
in the measure's unit is the legend. With several units or layers the first
is drawn and the others are noted on the panel. Switch back to *trace* to
see the bars or lines again; every other option is kept. A firing rate
panel draws the trial groups along x; a tuning curve draws the parameter's
values along x, a curve per series with error bars, and takes a
*between* window in Panel alignment as a unit correlation panel does. A
firing rate or tuning panel's layers may follow the observation, as a PSTH's
do, and a fixed layer may *aggregate* to its mean.

Every Analysis, Display and Axes row is the panel's own. The **Baseline** modes a type offers are
its own: a PSTH and a heat map of spikes *none*, *subtract*, *zscore*, *percent*
and *auroc*; a firing rate and a tuning panel *none*, *subtract*, *ratio* and
*zscore*; a continuous or unit correlation panel (and a heat map of a signal)
only *none* and *subtract*. With the *auroc* baseline the auROC rows show:
**auROC from** (the PSTH's bins or each epoch) with the windows (*tiled* or
*sliding*), the window, step, **Call window (s)** and **Modulated if** (the 95%
CI, a fixed threshold, *shuffle-calibrated* - beyond the (1 - alpha) quantile
of the units' modulation with each epoch's spikes shifted circularly, which
calls far fewer unresponsive units than the 95% CI -, a per-unit test or none;
**Unit test** with its resamples, correction and alpha for the test, and the
resamples and alpha for the shuffle), and **Calls** (*Mark them*,
*Modulated units only*); the windows must be whole numbers of the panel's bins,
which Validate checks.

<a name="apply-to-all-panels"></a>

**Apply to all panels**, in the header of each of Analysis, Display and Axes,
copies the selected panel's rows of that section to the other panels
(`adoptPanelOptions` with `Fields=`, the section's option names;
[Copying options between panels](EphysAnalysisConfig.md#copying-options-between-panels)),
and only those rows, so the three in turn do what the single button did
when the options were one section. **Analysis** gives the rows several types share -- **Bin width (ms)** and
**Smooth SD (ms)**, **Measure**, **Baseline** with its window and auROC rows,
**Mask after the stop event** -- to every other panel whose type has them, the
baseline only where that type takes the mode (a PSTH's *zscore* does not reach a
continuous panel, which keeps its own), and its other computed options (a
PSTH's **Normalize**, a spectrum's tapers, a trial panel's series, the **Error**
row, ...) to the other panels of its own type. **Display** gives the **Stack**
to the panels whose type takes it, the waveform inset (the Waveform section) to
every panel that has one, and its other drawn options (a PSTH's **Trace**,
**Fill**, a raster's sort and ticks, ...) to the panels of its own type.
**Axes** gives the **X axis** and **Y axis** sides to every other panel, of any
type (its label texts and what its axes show stay its own, like its title), and
the **Y limits** mode to every panel that has one, its **Y limits**,
**Colormap**, **Color limits**, scales and **X limits** to the panels of its own
type. The status bar names each panel that changed and the options (and `xSide`,
`ySide`) it took, and the panels that kept their baseline (*"psth_1's Analysis
settings went to raster_1 (waveform), heatmap_1 (bins, baseline); continuous_1
kept their own baseline (their type does not take "zscore")."*), likewise those
that kept their stack or Y limits mode and a trial distribution that kept its
series (its categories are that grouping already), or says that
the others have the values already; each press is one undo step, *Apply Analysis
to all panels* (or *Display*, *Axes*). A button is on when the figure has another panel
and one panel is selected. So a stack's time axis goes to the top in one step:
set the X axis side to *top* on one panel and press Apply to all panels in Axes
(or use **Move every panel's X axis to top**, below).

**Style** is the figure's `style`, in four groups. *Text and lines*: **Font size**,
**Line width** and **Site size** (probe maps). *Colors*: **Group colors** and **Heat colors**
(heat map, probe map and unit correlation panels, a PSTH drawn as a heat map).
*Legend*: one row, **Legend:** with **Show**, the legend's place (*Auto*, *Inside* or *None*),
its orientation and **Box**; the place, orientation and box are grayed while **Show** is not ticked.
*Labels and marks*: **Sort by** and **Label with** depth and shank (they
order and label the observation picker too), **Marks** (stop marks and
the artifact note: under the title, how many of the drawn epochs touch an
artifact period when **Artifacts: Exclude epochs** is off) and **Grid** (grid lines). The error a
panel draws and its bands' look are the panel's own (**Error**, **Band fill** and
**Band edge** in Analysis and Display: [Error bands](EphysAnalysisConfig.md#error-bands)). It has no tiles per page, tile spacing
or y and color limits: a figure is one observation, the spacing is the
Layout section's (the panels' rects and the padding), and each panel has its own y and color limits in its
Axes.

**The preview** draws the selected figure for the observation picked, on the
active dataset: `figureObservations` lists the observations,
`EphysAnalysisRunner.computeFigure` computes the one picked (no graphics;
only that unit's spikes or that channel's column are read) and
`renderFigure` draws it, so it is what a script calling them draws.

| Control | Effect |
| --- | --- |
| **Dataset** | the active dataset (the same one as on the other tabs, which list it the same way), among the datasets ticked on the Data tab (every dataset when none is ticked; the active one is listed even when it is not ticked), with what it holds of spikes: *subj1_day1  (14 units)* (its sorted units, counted the first time it is opened in the session: they are read for the Data tab then, so nothing more is read and a share's folders are never walked for the counts; until then the name alone), *(detected only)* (no sort, a spikes file) or *(no sorting)*. Grayed out for a figure across sessions, which is drawn over the ticked (or listed) datasets, not the active one |
| **Observation** | what the figure is drawn for: the units, channels or dataset the Observations section keeps, in probe order (*su12  ch 7  -320 µm  (5,210 spikes)*: a sorted unit ends in its number of spikes, a detection channel in its number of detections; a signal's channel and the dataset have no count). With **Per trial group** it lists a row for each unit and trial group (the unit's rows together, in group order, the label ending in a middle dot and the group's label, then the unit's count), the preview draws that group's epochs only, and **>** steps from a unit's group to its next one. Each figure remembers its pick until the app closes, by label (without the count), so it stays through a filter change or another dataset while that label is in the list, else the first is picked. Picking one draws it, whether or not Auto is on. For a figure across sessions it lists the sites, cells or channels matched across the sessions, each ending *(across 3 sessions)* ([below](#sessions-in-the-figures-tab)) |
| **Open in window** | (**Ctrl+W**) at the right of the status line under the preview, right of **Export code**: draws the figure as previewed into a new regular MATLAB figure window (`figure`), named *figure id: observation (dataset)* and the shape of the figure's export page at its true size on screen ([the page](#the-page-a-figure-is-exported-on); Ctrl+Click on a panel selects it in the editor), with the right-click aesthetics editor and its Design submenu (what it remembers for the figure reaches the config while the app is open). A drawn preview is used as it is when it is the figure as it is now (drawn from the figure, defaults, dataset, observation and page it has now: `figureViewFresh`, whatever the badge says); an *Out of date*, canceled or missing one is previewed first, and the status bar says why when that draws nothing (an edit made while it computed: preview again). So a result computed for another observation, dataset or version of the figure is never drawn with the figure as it is now. The window is independent of the app: later edits do not follow into it, and closing the app leaves it. Off with no figure selected |
| **Redraw All** | (**Ctrl+R**) computes and draws again the preview of every enabled figure (and the shown one, enabled or not), each for its own observation on the active dataset, so that every figure's kept preview is current after an edit of the defaults, a dataset or a scan (see **Redraw All** below). It sits under **Preview**, in the same colors, and is off with no figure selected, while a run goes and while it goes itself. Writing the selected figure's files for every observation is **File → Generate selected figure** (**Ctrl+G**, see **Generate selected figure** below) |
| **<**, **>** | the previous and next observation (**Page Up**, **Page Down**: a figure has no pages), side by side at the bottom of the column of buttons; off at either end of the list |
| **☆** / **★** | right of **Dataset**: stars the active dataset. Right of **Observation**: stars what the preview shows -- the sorted unit (with its sort), the channel (a detection channel's star is its channel's) or, for a figure of the dataset, the dataset; off for a figure across sessions. A starred dataset, unit or channel starts with **★** in its drop-down; the pick is still remembered by its label without the mark ([Favorites](#favorites)) |
| **✎** | right of each star: opens the notepad on the same thing, the active dataset or what the preview shows, and the notepad then follows it as you pick or step. Yellow when it has a note (its first line in the tooltip); a dataset, unit or channel with a note shows **✎** in its drop-down, after any **★** ([Notes](#notes)) |
| **Favorites** | under **Observation**: a filter field and a drop-down of every starred dataset, channel and unit of the scanned datasets. Picking one makes its dataset active and, when the selected figure observes units (for a unit) or channels or detection channels (for a channel), picks and draws it ([Favorites](#favorites)) |
| **Export code** | (**Ctrl+E**) left of **Open in window**, at the right of the status line under the preview: opens the code behind the preview in the MATLAB editor, as a new unsaved script (`EphysAnalysisScript.preview`, [Generated scripts](EphysAnalysis.md#a-previewed-figure-as-a-script)). It names the active dataset (a figure across sessions: the ticked or listed datasets), writes the figure's settings out as `spec` (`figureFor`'s, every *default* resolved), finds the observation picked again in `figureObservations` (by its unit id or the extract's column; with **Per trial group**, its group too; across sessions, by its label), loads the data as plain variables to analyze -- every event line, the trials, every spike train, the preview's epochs (`E`, `G`: `figureEpochs`), each unit's spikes and each line's onsets and offsets in every epoch (`spikesIn`, `onsets`, `offsets`), a figure of channels its signal cut into the epochs too; across sessions one `data(j)` per session -- then calls `figureCompute` (`figureSessionCompute` across sessions, keeping the **Figure:** pick) and `renderFigure` into a figure window the size of the preview, in the design chosen. Run it to load the data and draw the figure without the app; change `spec` or pick another row of `obsT` to make it your own. Nothing is computed when you press it, so the preview need not be drawn; the code holds the figure as the editor shows it then, and later edits do not follow into it. Without the desktop's editor (`matlab -batch`) it writes the script to `tempdir` and the status bar names the file. Off with no figure selected |
| **Export preview** | (**Ctrl+K**) under **Redraw All** in the column of buttons, and again left of **Export code**, at the right of the status line under the preview (its icon alone there). A spot check of the [Export tab](#export-tab)'s settings before a run: the selected figure, for the observation picked (a figure across sessions: the **Figure:** pick too), drawn as a run draws it -- the page at the export size, in the design chosen -- and written in each format ticked, at its dpi, under the name the file-name pattern gives it, but into a preview folder (`ExportPreviewFolder`, `tempdir\ephys_export_preview`, emptied each time), never the figure folder. The Export controls count as they are, saved or not, and **Write figure files** need not be ticked. A preview that is not the figure as it is now (*Out of date*, or drawn from another figure, dataset, observation or page: `figureViewFresh`) is computed first, as for **Open in window**, so the file named for the observation picked holds that observation; when an edit comes in while it computes, nothing is written and the status bar says to preview again. The *Export preview* window shows the PNG as written (one at the dpi is written for it alone when png is not ticked), under the files' names, the page's size in cm, the dpi and the pixels, and the folder a run writes them to (and whether files are there already: kept or replaced, as **Overwrite existing** says); **Open the files** opens each in its own program, **Open the folder** the preview folder. One window, reused by the next preview. Off with no figure selected and while a run goes |
| **Preview** | (**Ctrl+P**) computes now, also for a signal extract above `PreviewMaxMB`, which otherwise waits for it. It is the button at the top left, heading a column of buttons (**Preview**, **Redraw All**, **Export preview**, **Auto**, **<** **>**) left of **Dataset**, **Observation** and **Favorites**, and turns orange while the figure is *Out of date* |
| **Auto** | (**Ctrl+T**: off, or on again where it was) a slider from off (left end) to every edit (right end): how slow a redraw an edit may start. Left end: every edit waits for **Preview**. Right end: every edit redraws the preview, however long that takes. Between them an edit redraws when that is predicted to take less than the slider's limit: *0.67 s* a quarter of the way, *2 s* in the middle (the default), *6 s* at three quarters, *18 s* at 0.9; the tooltip says the limit, and so does the status bar while you drag (the slider goes in steps of 0.05). The prediction comes from the figure's last preview, timed in two parts: computing its data and drawing them. An edit of colors, fonts, labels, titles or places reuses the data computed, so only the drawing counts; an edit of what is computed (the event, the window, the bins, the trials, the layers) counts both. A figure too slow for the limit says so under the preview: *"slow to compute, so only edits of the look (colors, fonts, labels, places) redraw; the others wait for Preview"*, or *"slow to draw, so edits wait for Preview"*. Remembered (the preference `FigureAutoRedraw`). A figure across sessions, which computes every session, waits for **Preview** (or a pick in the observation list) whatever the setting; so does a preview that failed or was canceled (also when you come back to its figure from another, as long as the dataset, the observation, the scan and the settings are those it failed or was canceled on; after another dataset or a scan it is drawn again as after an edit). A figure just shown, a figure on another dataset and the first figure drawn after the app starts (which also loads the graphics) are drawn once, then timed. The limit is `AutoRedrawScale` x T / (1 - T) seconds at the slider's value T (`AutoRedrawScale` = 2, `AutoRedrawDefault` = 0.5: constants of the app) |
| **Design:** | the look every figure is drawn in (Default, Tufte, Journal, Night, Talk, Gray panel, and yours; the Design menu offers the same): picking one redraws the preview, and every other figure on screen, at once; runs draw their figures in it (a run going when you pick keeps the design it started with, and so do the looks you remember meanwhile: they are for the next run). It sits right of the **Dataset** drop-down. The Look section's **Design and looks** has the same list, equal to it: choose in either |
| **Template:** | the row above the preview: your figure templates ([Figure templates](#figure-templates)). The list (read again each time it opens; its tooltip gives the picked template's description, its shape -- *2 x 1: raster, psth; observes units* --, when it was saved and what reading it reported; *(!)* after a name that reported something; right-click it for **Open my templates folder**, **Keep my templates in...** and the template issue and feature items), then **Apply...** (green: into the figures you tick, or as a new figure), then as icons alone, each named in its tooltip: **Save as...** (a disk: the figure shown as a new template), **Update** (a page with an arrow into it: the template picked made again from the figure shown, after asking), **Remove** (a red bin, after asking), **Import...** (an arrow into a tray), **Export...** (an arrow out of one); and **Report issue** (a GitHub issue about templates, prefilled). Apply, Update, Remove and Export are off with no template |
| **Apply last change...** | at the top of the settings column, above **Find a setting by name**, in the same colors as **Preview**: **Edit → Apply last change to figures...** (**Ctrl+Shift+A**) as a button ([Apply a change to other figures](#apply-a-change-to-other-figures)). On and off with the menu item (with Undo, while that edit has something other figures can take; off for a panel moved), its tooltip naming the edit it would give (*Apply last change to figures: Font size (Ctrl+Shift+A)*), as the Undo tool's names its step |
| **Save look as design...** | (in the Look section **Design and looks**, not in the preview's column) keeps the preview's look -- every property of every component, its ground and its group colors -- as a design of yours, and picks it. The look is read per panel type, from the panels as the preview drew them (not the config, which may have changed since): the rules of a heat map, probe map, unit correlation or spectrogram panel's tile (those axes are drawn their own way) go under the design's `kinds` for that panel type, and those of the figure's other panels are common rules (the same attribution as the preview's right-click **Save this look as a design...**). It saves nothing while the preview is *Out of date* (the status bar says *Preview first: the drawing is out of date*) |
| **Edit aesthetics...** | in the Look section **Design and looks**, beside **Save look as design...**: opens the aesthetics editor (*Figure aesthetics*, see **Aesthetics** below) on the preview without a right-click, on the selected panel's axes (on the plot's first part for a probe figure, or a drawing without that panel). It is the editor the right-click menu's **Edit aesthetics...** opens: every part of the figure is in its list, so pick any of them there. With nothing drawn it asks you to preview first |

**The selected panel** is outlined in the preview: a blue frame, 3 px wide,
round its axes and the room their tick labels, axis labels and title take (a
coherence panel's phase strip too), a few pixels out. It moves at once when
another panel is picked (with **Ctrl+]** / **Ctrl+[**, a Ctrl+Click or
**Ctrl+Alt+arrows**), with nothing computed or drawn again, follows the figure
when it is laid out again (the window resized), and is hidden while the
preview shows another figure or an older drawing without that panel. It
belongs to the app, not the figure: **Open in window**, Generate selected figure, Run and the
exports never have it, and the aesthetics editor, **Save look as design...**
and the data tips do not see it. A redraw by the aesthetics editor leaves it
out until the next pick or preview.

**Ctrl+Click a panel** in the preview (or in an **Open in window** figure) to
select it: the figure editor picks that panel, the Panel supersection and its **Panel** section open
if they were collapsed, the editor scrolls to the section and the outline moves.
Cmd+Click on a Mac. A right-click still opens the aesthetics menu: MATLAB reports
a Ctrl+Click as the same button, so the click is told apart by the Ctrl key
(the figure's `CurrentModifier`, and the app's own record of the key). Picking a
panel is not an edit: no undo step is made, and the Ctrl held for the click does not
open **Apply to figures** (that follows an edit made with Ctrl down). In a
window of its own the click also brings the app forward on the Figures tab.

<a name="several-panels-at-once"></a>

**Several panels at once.** **Shift+Click** panels in the preview (or their
boxes with **Arrange** on, or in an **Open in window** figure) to select
several: each Shift+Click adds a panel, or takes a selected one out. The last
one added is the one the editor shows; the others are selected with it. You
can tell at once that several are selected:

- the preview outlines each one (the panel the editor shows with a wider
  frame); with Arrange on, their boxes are blue
- the Panel supersection's header turns blue and names them (*PANEL 2
  SELECTED: raster_1, psth_1*), and a blue banner over the Panel
  rows says what an edit does
- the section titles count them (*2 selected panels*, *Analysis — PSTH (2
  panels)*, *Display the 3 panels share*, *Waveform inset on 2 panels*), **Remove panel** reads **Remove 2
  panels**, and the status bar names them

The editor then shows only the settings every selected panel has, each judged
by its own type and values (`syncFigureEditor`: a raster and a PSTH share
their title, axis labels, axes box, **Onset line** and **Mask after the stop**, but
not the PSTH's bins or the raster's tick rows). The rows show the values of
the panel the editor shows. What belongs to one panel is hidden: its type, its
place (**Position**, **Size**; Arrange moves the selected panels together),
**Bring forward**, **Send back**, **Set corners**, the **Apply to all panels** buttons of
Analysis, Display and Axes (disabled) and of Panel alignment, and the Layers and Annotations
sections. Panel alignment shows while every selected panel is aligned to
events. The search says why a row is hidden (*"... is hidden while 2 panels
are selected"*).

An edit then goes to every selected panel (`private/spreadPanelEdit`): only
the setting you changed, so their other settings stay their own. It is one
undo step, named for the panels (*Undo Onset line (2 panels)*), and the status
bar says where it went (*"Onset line (2 panels) went to raster_1, psth_1."*).
A panel whose type does not take the value keeps its own, and the status bar
says so (*"continuous_1 kept its own: its type does not take it."*: a
continuous panel has no z-score baseline), by the rule of [Apply a change to
other figures](#apply-a-change-to-other-figures) (`EphysAnalysisConfig.changeTargets`).
The panel's title and axis labels go too.

**Escape**, a Ctrl+Click on one panel, **Ctrl+]** / **Ctrl+[**,
**Ctrl+Alt+arrows**, another figure, or a panel added or removed select one
panel again.

#### The page a figure is exported on

The **Page size** row (Layout › **Page**) sets the page the figure is exported on and
the shape of the preview. Its drop-down is editable: pick a suggestion or type
a size.

| Entry | Page |
| --- | --- |
| *Export tab size* (the default) | the Export tab's **Size (cm)**, taller when the figure's rows need it (`size.source` `"export"`) |
| *700 x 800 px* | the page the shared y range of a run is measured on |
| *Journal 1 column (3.5 x 3 in)*, *1.5 column (5 x 4 in)*, *2 column (7 x 4.5 in)* | common journal widths |
| *Slide 16:9 (13.33 x 7.5 in)*, *Square (4 x 4 in)* | |
| *Fit preview* | the preview area's shape and size as it is now (an own size in the units shown) |
| typed: `6 x 4 in`, `1200x800 px`, `15 x 10 cm`, `150 x 100 mm` | that size; with no unit, the units shown. Text that is no size is refused, and the status bar says so |

The **Width x height** row shows the page in **px**, **in** or **cm**, whichever
the units box says: **px** are pixels of the exported PNG (so inches at the
Export tab's **Dpi**: a *1200 x 800 px* page is 8 x 5.33 in at 150 dpi and its
PNG is exactly 1200 x 800), **in** and **cm** are print sizes. Editing the width
or the height gives the figure a size of its own (`size.source` `"own"`); with
**Lock ratio** ticked the other side follows, keeping the aspect ratio.
Changing the units converts the numbers and keeps the page the same size. A
figure with the Export tab size shows that page in the units, and follows the
Export tab when it changes: its preview is drawn again on the new page from the
figure it holds, nothing computed, when it was current (a figure across sessions
from its kept figures), else it waits as after any edit; the other figures'
previews kept on the old page are out of date (the tree marks them) until you
show one: a preview that was current on the old page is then drawn again on the
new one from what it holds, nothing computed and whatever **Auto** says (a
figure across sessions from its kept figures, which it keeps;
`figureViewFresh`, `previewFigureView`), any other as after an edit. While a
run goes a figure across sessions is not drawn again: it waits as after an
edit, its kept figures forgotten. Every export of the figure -- a run, Generate,
**Export preview**, the generated scripts -- draws on that page
(`figureExportSize`, `newExportFigure`).

The preview represents the page: it is drawn at the page's aspect ratio, as
large as fits the preview area and centered in it (the gray round it is the
ground). It is drawn as the export is and then scaled by the same factor as
the page (the width drawn over the page's width at 96 dpi, kept between 0.35
and 3; `renderFigure`'s `Scale`): every font size, line width, marker size,
error bar cap, probe-map site and legend token, and the layout's margin and
gaps, whatever set them -- the Style settings, the panel type's own
markers, the design, the remembered looks or the figure's own -- so everything
has the proportion to the page it has in the exported files and in the report
(which shows the exported pages). The aesthetics editor shows and sets the
sizes as exported, whatever the scale the preview is drawn at. A size edit is
one undo step (*Undo Page size*): the preview takes the new shape at once and, when
it was current, is drawn again from the figure it holds without
computing anything; an out-of-date one waits as after any edit. Edited with Ctrl
held it also offers **Apply to figures**. **Open in window** opens a figure of
the page's shape at its true size on screen (96 dpi; scaled down to fit when it is
larger than the screen). The y range a run shares (*Y limits: Shared by batch*) is
still measured on a 700 x 800 px page.

An edit draws only what it changed: what an earlier preview computed on the
same data is taken again (an edit of the looks -- titles, labels, places,
notes, colors, fonts, the grid -- computes nothing; an edit of one panel's data
computes that panel), and the panels the edit leaves as they were stay drawn,
the others drawn again around them (`EphysAnalysisRunner.computeFigure`
`Reuse=true`, `renderFigure` `Reuse=true`). A scan forgets what was computed.
An edit of text alone -- a panel's x or y label or title (its own, before and
after), the figure's own title -- with Auto on is set on the drawn preview
itself: nothing is computed or drawn again and no busy card shows, however
long the last preview took (`renderFigure` `InPlaceOnly=true`); the badge stays
**Drawn**. A label or title that shows nothing before or after (a panel's first
title of its own, one cleared) is drawn as any other edit.
A panel removed or reordered shows at once, whatever the **Auto** slider says
(about 0.2 s): **Remove panel** takes the panel off the preview and the other
panels stay where they were, and **Bring forward** / **Send back** restack
them. With Auto above 0 the preview then settles within about a second: the
tick labels, the time stack's labels, the observation's title and the legend
catch up, and nothing is computed, so no *Computing* card shows. The same
holds for any edit whose data was computed already (Undo and Redo of such an
edit, an axis side, an overlay): it is drawn from what the app has, the panels
the edit left alone kept. With the slider at 0 (off) the removed panel is gone
at once and the badge says *Out of date* until you press **Preview**. A panel
that is no longer alone in its column, or whose neighbor was removed, is drawn
again only when its own look depends on that (a heat map's color bar); the
others are kept. **Preview** and **Redraw all** always compute and draw, with
the card. A removal that changes what has to be computed (a panel that widened
the baseline window) computes with the card as before.

The line under the preview names the figure, the observation, the dataset and
the time taken (*"figure_1, su12  ch 7  -320 µm on subj1_day1 (0.4 s);
right-click to change colors, lines and fonts"*), or says why the figure
cannot be drawn: the runner's [skip reasons](#why-is-my-figure-skipped) (no
sorted units, no LFP extract, no paired trials, ...) in plain words with what
to do about it (*"No LFP signal: switch on LFP in the pipeline's Signals tab and
run it."*), or that no unit or channel passes the Observations filter. Under it
a gray line reminds you to *"Right-click the plot to change colors, fonts and
labels."* With no figure at all the preview is a card with **Add figure** (as **Add**).

**The "cannot draw" sign.** No reason is written over the figure, where a
long one would run past the panels. A figure that cannot be drawn, or that
failed, shows a sign in the middle of the preview instead: a gray square
struck through in red, with *Cannot draw this figure* or *The figure
failed* under it. Point at the sign to read the reason (its tooltip), or
click it to read it in a window over the app; the line under the preview
says it too. A panel works the same way: a panel with nothing to draw shows
the sign in its middle, and a panel that drew some of its layers shows a
small one at its bottom left that lists the layers left out and why.
Pointing at a panel's sign shows the reasons; a click shows them in a
window (`brokenGraphic`, `brokenGraphicTips`). A colored badge at its left says where the preview is:

| Badge | Means |
| --- | --- |
| **Computing** (amber, spinning) | the figure is being computed for the observation picked on the active dataset |
| **Drawing** (blue, spinning) | the result is being drawn |
| **Drawn** (green) | the preview is the figure as it is now, for the observation picked: drawn from the figure, the defaults, the dataset, the observation and the page they are now (`figureViewKey`) |
| **Out of date** (amber) | the figure, the defaults, the dataset, the observation or the page changed and the preview was not redrawn (you canceled the compute, or a signal extract is over `PreviewMaxMB`, with a drawing in the panel: see below the table; Auto is off, the redraw would take longer than the **Auto** slider allows, the edit was on another tab, another tab's preview was computing, the change came while this preview computed, or a run was going): press **Preview** |
| **Press Preview** (blue) | a layer, or the observed signal, reads an extract larger than `PreviewMaxMB`, and no drawing of the figure was in the panel (else the old drawing stays, *Out of date*) |
| **Cannot draw** (gray) | the active dataset cannot draw the figure, or no observation passes the filter; the line says why |
| **Failed** (red) | computing or drawing it failed; the line and the Log tab say why |
| **Canceled** (gray) | you pressed **Cancel** on the card while it computed, with no drawing of the figure in the panel before (else the old drawing stays, *Out of date*, and the line says it was canceled); auto-preview leaves it until you press **Preview** |
| **No preview** (gray) | no figure is selected, or nothing is scanned or active |

While it computes, a card over the last drawing says what (*"Computing
figure_1 (su12 ...) on subj1_day1 ..."*) and has a red **Cancel** button. The
compute stops at its next checkpoint, within about one unit's or one
channel's work; reading an extract finishes first, and drawing cannot be
stopped. **Cancel**, and a signal extract over `PreviewMaxMB`, keep the drawing that
was in the panel instead of emptying it: it stays, the badge says *Out of date*
(never *Drawn*: it is the figure as it was), the line under it says what was
canceled or what waits, and **Preview** computes it. Only a canceled compute
leaves it whole (nothing is drawn before the compute ends): a failure, or an
interrupt while it draws, empties the panel as before, and so does a
cancel with nothing drawn before (*Canceled*). A figure across sessions, which
forgets its kept figures on a cancel, is emptied too. A canceled, failed or
too-large preview waits for **Preview** also when you come back to its figure
from another (it is not computed again, and does not fail or get canceled
again, at each return); picking another dataset or opening a config while it shows computes it afresh. Edits made while it computes do not start a second preview; they
leave the one that finishes *Out of date*, whether **Auto** is on or off, and so
does another dataset or observation picked, a scan or a page changed
meanwhile: a preview ends **Drawn** only when what it was computed for is
still the figure as it is (`finishPreview`). An edit undone meanwhile leaves it
**Drawn** when the edit asked for no redraw (**Auto** off, or a redraw over
Auto's limit); with **Auto** on (the Figures tab shown, the redraw under its
limit) the edit asked for one, as a **Preview** press does, and the preview
ends *Out of date*, undone or not. Closing the app stops it too. An interrupt (Ctrl+C in the
Command Window) while it computes or draws -- a figure, a figure on the probe,
a figure across sessions, or one of its kept figures drawn after a **Figure:**
pick -- leaves it as **Cancel** does: *Canceled*, the panel empty but for why
(a figure across sessions forgets its kept figures too), **Preview** computes
it again. Each preview keeps a cleanup to its end (`refreshFigurePreview`'s
`previewInterrupted`), which stops the runner's polls and acts only while the
state is still *Computing* or *Drawing*, that is, when neither the tail nor
the catch ran: a preview that finished is never touched. A redraw from what
the app holds with no busy card (`quickFigurePreview`) goes back to the badge
it had instead.
A preview and a run share the runner's computing and refuse each other: **Run**
(and so Generate and Test report) and **Scan** do nothing while a preview computes or draws, and
the status bar says so (see
**Generate selected figure** below). The toolbar's **Preview** shows this tab first, lists the
selected figure's observations and previews it with **Preview** pressed (so a
slow preview is seen computing), whichever tab was showing.

**Redraw All** (**Ctrl+R**) makes every enabled figure's preview current in
one press: the shown figure first, then the others in the list's order, each
selected in turn (the editor and the observation picker follow it) and
computed for its own observation as **Preview** computes it (a large signal
extract is read too). A figure whose kept preview is still current (the tree
shows it plain, not *Out of date*) is left as it is, nothing computed, so a
second press costs next to nothing. The status bar counts it (*"Redrawing 3
of 7: figure_3 ..."*) and then sums it up (*"Redraw All: 4 drawn, 2 already
current, 1 not drawn (figure_5: the preview says why) (6.2 s)"*); the shown
figure is selected again at the end. Changing the **Design** needs no Redraw
All: it redraws every drawn preview in place. At most eight previews are kept
(`MaxFigureViews`), so with more enabled figures it draws the shown one and
those shown most recently (then the list's order) up to eight, and the status
bar adds *"; 2 more enabled figure(s) are drawn when shown (8 previews are
kept)"*. The toolbar's **Cancel** (and the Export tab's, or the card's
**Cancel** over the preview) stops it: the figure computing is canceled and no
other is drawn (*"Redraw All canceled: ..."*); picking another figure
meanwhile stops it too, and that figure stays shown.

**Generate selected figure** (**File** menu, **Ctrl+G**) draws the selected figure once per observation on every dataset
ticked on the Data tab, as the Export tab's **Run** would for this figure
alone: the same validation (errors in the config stop it, and the table on the
Export tab lists them; an error of another figure does not, since it is not
drawn: for this run it counts as off; its warnings are shown and it goes on; a source changed
since the scan stops it, with an alert to press **Scan** first), the same progress dialog and the same files, in the
Export tab's folder with its file-name pattern, a file set per observation
([Export tab](#export-tab)). It makes no report. A file that exists is kept unless **Overwrite existing** is on. It
reads the controls as they are, so unsaved edits are drawn. A figure that is
off (its **Enabled** box unticked) is drawn all the same, for that run only:
the config keeps it off and the status bar says so. **Cancel** on the
progress dialog, the Export tab's **Cancel** and the toolbar's **Cancel run**
stop it before the next observation; the observations left are *canceled*. One
run goes at a time: while Generate runs, Validate, Plan, Run, Generate selected figure, Redraw All and
Export preview are off, and the previews compute nothing: an edit, or an observation or dataset picked, marks a drawn preview *Out of date* (with **Auto** on, a label's or title's text alone is still set on the drawing); another of a figure across sessions' figures picked under **Figure:** is not drawn, so it is not taken: the drop-down goes back to the one drawn, which stays **Drawn**, and the line under the preview says to pick it when the run is done; an Export tab page of another size draws the shown figure's current preview again on it from what it holds, as at any time (it stays **Drawn**), but a figure across sessions is marked *Out of date* instead, its kept figures forgotten;
a preview that is computing (or Redraw All going) makes Generate wait too (the status bar says so).
When it ends, the Export tab's results table holds the
figure's rows (one per dataset, `Kind` `figure`, `<n> observation(s)` as the
`Message`, every file in `Files`), **Open figure folder** (also the
toolbar's) is on, and **Open report** is off, since no report was written.
The status bar then reads *"Generated figure_1: 12 observation(s) on 2
dataset(s), 24 file(s) in D:\EPHYS\...\analysis"* (with *"in 2 folders (the first: ...)"*
when the datasets' folders differ), or *"Generating figure_1 was canceled:
..."* with what was drawn before it stopped. After it come, when they apply,
*"; 1 dataset(s) skipped (no sorted units)"* (or no LFP extract, no
observation, ...), *"; n dataset(s) failed (the Export tab's results say
why)"* and *"; figure_1 is off, so it was switched on for this run only"*. With
no dataset ticked it says so and draws nothing. A figure across sessions is
the exception: Generate selected figure runs it as `run(SessionFigures=<id>)`, once across the
ticked (or listed) datasets rather than on each, into `Export.SessionsFolder`
([Sessions in the Figures tab](#sessions-in-the-figures-tab)). A figure on the
probe draws one page per dataset, every tile on it, and the status bar counts
pages and tiles: *"Generated Probe card: 2 pages (46 tiles) on 2 dataset(s), 2
file(s) in ..."* ([Probe layout in the Figures tab](#probe-layout-in-the-figures-tab)).

**Test report** (on the Export tab, between **Plan** and **Run**; **Ctrl+U**
on the Figures tab) is a spot check: the report for one unit without generating
the full report. It runs as the Export tab's **Run** does (the same
validation, progress dialog and **Cancel**, one run at a time), but on the
active dataset only, for the unit or channel picked over the preview only
(`run(Observation=)`), with no figure files. Each enabled figure (and the
selected one, even when it is off, for this report only) draws what matches
the pick: on a figure of the same data, the unit itself (with **Per trial
group**, each of its groups); on a figure of a signal's channels or of
detection channels, or of sorted units when a detection or a channel is
picked, what is on the same recording channel; a figure of the dataset draws
the dataset, as a run does. With a figure of the dataset selected (the
dataset picked) only the figures of the dataset draw. A figure with nothing on
that channel is left out: the report lists it as skipped with the reason
(*"no LFP channel on channel 7 (...)"*), and so does the status bar. The
figures across sessions are left out too -- each matches its observations
across the datasets, so one dataset's unit is not enough -- and listed as
skipped under *Across sessions* (*"it is drawn across the sessions, not for
one dataset's observation"*). The report is HTML whatever **Format** says, in
the report's **Order** (by unit: the unit's figures under its label, then the
dataset's figures under the dataset's name), titled *<config name>: test
report, <unit> on <dataset>*, and written to a new temporary folder
(`tempname`, its run record too), so the output folder is not touched, even
by an edit made while it is written (the run keeps the config it started
with). A source changed since the scan stops it, with an alert to press
**Scan** first. It
opens in the browser when it is written; the Export tab's results table then
shows its rows and **Open report** reopens it until the next run. The status
bar reads *"Test report for su12  ch 7  -320 µm: 4 figure(s) drawn; left out:
lfp (no LFP channel on channel 7 (...)). C:\...\test_report.html"*. With a
figure across sessions selected the button is off (its observations are
matched across the datasets): pick a figure drawn per dataset. It is off too
without a dataset or an observation picked, and while a run goes.

**Go to setting.** Right-click a part of the preview and pick **Go to setting** to
find what controls it: the error band goes to its panel's **Error** (Analysis > Statistics), the stop dots to
**Stop marks**, a tile's title to the panel's **Title**, the legend to **Legend**,
the colorbar to **Heat colors** (on a PSTH drawn as a heat map, to its **Colormap**). The part's panel is selected, its supersection and
section open, the editor scrolls to the row, the control takes the keyboard focus
and its label is highlighted for a moment. A part with no setting of its own goes
to the Style section; a setting the panel does not show (an option of another
panel type) is named in the status bar. A figure opened with **Open in window**
does the same while the app is open. On a panel's x or y label it goes to the
panel's **X axis** or **Y axis** row.

**Axis labels.** Right-click a panel's x or y label in the preview for its own
items: **Edit label text...** asks for the panel's own label (blank: the type's
automatic one; `xLabel`, `yLabel`), and **Move to top** / **Move to bottom** (an
x label) or **Move to right** / **Move to left** (a y label) puts that axis'
ticks and label on the other side (`xSide`, `ySide`; a stacked line panel's y label has
no side to move to). Each edit goes into the config as the editor's own do: the
panel is selected, its rows follow and the preview is drawn again (or marked out
of date), and it is a step of the Edit menu's undo (**Undo Label text**, **Undo
Axis side**). In a figure opened with **Open in window** the
window is drawn again with the edit, and while the app is open the edit reaches
its config too.

Each label's menu also has **Move every panel's X axis to top** (or *bottom*;
**Move every panel's Y axis to right** or *left* on a y label): that axis of every
panel of the figure goes to that side in one step (**Undo Every panel's axis
side**); the status bar names the panels that moved, or says they were there
already. A stack of time panels whose x axes all go on top tells the time once,
at its top.

The same items are on the menu of a panel's axes itself (right-click the plot
area, off any line), beside **Edit aesthetics...**, **Go to setting** and
**Design**: **Edit X label text...**, **Edit Y label text...**, **Move X axis to
top** / *bottom*, **Move Y axis to right** / *left* (not on a stacked line panel, which
has a y axis on each side) and the two every-panel moves. So a label that shows
nothing can be set too: a label the time stack hides (an inner panel's x label,
which has no menu of its own) keeps the text you give it, and the status bar says
the stack does not show it (the panel that tells the time is labeled with its own
text, *Time (s)* when that is blank). The axes' items work in a figure opened with
**Open in window** as the labels' do.

The dialog of **Edit label text...** starts from the label as you typed it, its
[label variables](#label-variables) in braces (an automatic label: as shown), and
its **Insert a variable...** list adds one at the end of the text.

**Aesthetics.** Right-click any part of the preview (a line, band, bar, text,
legend or axes) and pick **Edit aesthetics...** to change colors, line styles and
widths, markers, opacity and fonts in a modal window, *Figure aesthetics*; or press
the **Edit aesthetics...** button in Design and looks (the Look section), which opens it on the
selected panel's axes without a right-click. It
lists every component of the figure (a panel's by its id, `raster_1`, `psth_1`),
shows each change at once, applies it to that component, the same one in every
tile, every group of its role or the ticked rows, and has **Reset**, **Cancel** and
**OK**. **Remember for future figures** keeps the changes with *This figure
(saved in the config)* (its `aesthetics`, saved with the config so runs and reports
match the preview, and counted by the Design and looks section) or for *Every figure (my
preferences)* (group `PlotAesthetics`, one rule set per panel type and one for
`"figure"`); its **Remembered** tab lists both sets, *This figure* and *My figures*,
and forgets rules. A look remembered for PSTH panels dresses every PSTH panel of
every figure. See [Plot aesthetics](EphysAnalysis.md#plot-aesthetics). A look
remembered for *This figure* is an edit of the figure (*Undo Remember looks*):
the preview the editor draws with it stays **Drawn**, and the step undone leaves
it *Out of date* (it still shows the look), or draws it again with **Auto**
(`rememberFigureAesthetics`). Remembered from the editor of an **Open in
window** figure, the look redraws that window only: the preview follows as after
any edit (drawn again with **Auto**, else *Out of date*).

**Data tips.** Click a point of the preview (a PSTH line, a raster tick, a bar, a
heat map cell) for a data tip that says what it is, not a bare X and Y: the time
from the event (*Time from Stim onset: 0.125 s*), the panel's quantity in its unit
(*Rate: 42.1 Hz*, a z-score, µV, power), a heat map cell's value and its row (the
unit, channel or epoch; in a spectrogram, a coherogram or an ITPC map the row's
frequency, *Frequency: 28 Hz*, in every block of a stack too, with the block's
trial group; a correlation map's cell both its units, on a map of any size; a
row nothing names is left out), a raster tick's trial and trial group, a trial panel's
point's trial, trial group, category and parameters, a significance bracket's test
(*ranksum p = 0.004 (holm 0.012), n = 30 vs 12*), the unit or channel
the trace draws, the layer, the panel (*psth_1 (PSTH)*), the observation and the
dataset. Right-click the preview and pick **Data tip fields...** (also at the end of
the **Design** menu) to choose what the tips show: a check box per field, grouped as
*Point* (X value, Y value, Cell value, Row), *Trial* (Trial, Trial group, Trial
parameters: the trial's values) and *Source* (Unit / channel, Layer, Panel,
Observation, Dataset, Part: what was drawn), with **All**, **None** (MATLAB's X and Y
only), **Reset** (the defaults: all but Trial parameters and Part), **Cancel** and
**OK**. OK keeps the choice as your preference (group `FigureDataTips`) and shows it
at once on the preview and every other figure on screen; figures drawn after use it
too. The figures a run draws (invisible, for the files) have no tips; a figure you
draw yourself with `renderFigure` into a visible window has them.

**Trial data.** Right-click a trial panel (a trial distribution, histogram or
scatter: its plot area, a point, a bar or a scatter's marginal strip) and pick
**Copy data table** to put its values on the clipboard as tab-separated text with
a header, ready to paste into a spreadsheet, or **Export data (CSV)...** to save
them as a CSV file. One row per value: the figure, panel, layer and measure, the
dataset and session, the trial, its trial group, category and series, the value,
a scatter's x, the A and B events' times, and the trial parameters the panel
reads ([The data table](EphysAnalysisConfig.md#trial-measures)). A figure opened
with **Open in window** has the same items.

**Plot designs.** A design is a whole look: the ground behind the figure, the
group colors, the heat maps' colors, and fonts, axes, ticks, box, grid, lines and
marks. **Tufte** follows Edward Tufte's data-ink (an off-white page, serif type, no
box or grid, quiet axes, gray data with muted color); **Journal** is print-ready and
color-blind safe; **Night** is dark; **Talk** has big type and thick lines for slides;
**Gray panel** looks like ggplot2. Pick one in the **Design:** list above, the
**Design** menu, the Look section's **Design and looks**, or the right-click **Design** submenu of any figure. To make your
own, style the preview as you like (the Style rows, **Edit aesthetics...**) and
press **Save look as design...** (in **Design and looks**): the design keeps everything the preview shows, and
what it does not show (a tuning curve's marks, say, when the preview is a PSTH) comes
from the design it was drawn in. Your designs are JSON files in your designs folder
(**Design → Open my designs folder**); copy one to a colleague, who adds it with
**Import a design file...**, or keep them all in a shared folder (**Keep my designs
in...**). Your rules and the figure's own rules still win over a design, and a figure's
own group or heat colors win over the design's. The design you pick is your
preference, not part of the config. See [Plot designs](EphysAnalysis.md#plot-designs).

**Epoch Diagram**, under the figure's epoch window (Alignment), opens the
[epoch diagram](#epoch-diagram) in its figure mode: the figure's event reference,
epoch window and trial selection (its own or the defaults), cut as the
compute cuts the figure's epochs, with the incomplete ones and those that
touch an artifact period dropped and the baseline windows of the panels on
the figure's alignment tested too. A figure with no panel aligned to events
says it has no epochs. The window follows the selected figure and redraws on
every edit.

#### Undo and redo

**Edit → Undo** (**Ctrl+Z**) takes back the last edit of the figures, and
**Edit → Redo** (**Ctrl+Y** or **Ctrl+Shift+Z**) does it again. The items
name the edit: **Undo Add panel**, **Undo Remove figure**, **Undo Reorder
panel**, **Undo Panel x**, **Undo Padding**, and for a control of the editor its row's label
(**Undo Bin width (ms)**, **Undo Title**). Every edit of the figures counts: the
editor's controls, the panels' places (New panel, Remove panel, Bring forward,
Send back, a Position or Size field, Boxes mean, Padding), the panel type, the layers, Apply to all
panels and Re-link all panels, the figure list (Add, Remove, Duplicate, Up /
Down, Copy settings..., the tree's check boxes), a look remembered or forgotten
from the preview, and Pick... for a session figure. A quick run of edits of
one field (each under a second after the last) is one step; one typed back
to where it started is none. The toolbar's **Undo** and **Redo** tools do the
same, with the step in their tooltips. Every path names its step: the dialogs
and buttons that edit the figure outside a labeled row say what they did
(**Undo Event sequence**, **Undo Sort sequence**, **Undo Add overlay**,
**Undo Pick datasets**, **Undo Panel width**, **Undo Figure id**); a plain
**Undo Edit** is only the last resort.

Only the figures are kept (the config's `Figures`), so undoing a figure edit
leaves the Data tab's source, the Alignment tab's defaults, the Export tab
and the config's name and description as they are now. The editor goes back
to the figure, panel and layer the edit was made in (a figure or panel that
an undo brings back is selected), and the list, the observation picker, the
epoch diagram and, with Auto on, the preview follow, as after the edit
itself. Undone back to the figures as saved, the title loses its `*` (when
nothing else changed). A new edit after an undo drops what was undone; at most
100 steps are kept. Opening a config or starting a new one clears the
history; saving keeps it. Undo of **Duplicate** selects the figure that was
copied, not the figure after it (the step keeps the original's place); Redo
selects the copy.

The items work with the Figures tab showing: on another tab they are grayed,
so Ctrl+Z there does nothing in the app. Undo acts on edits entered: a value
typed in a field becomes a step once Enter, or leaving the field, enters it.

#### Apply a change to other figures

An edit of the editor changes the figure (and panel) it is made in, nothing
else. Hold **Ctrl** (**Cmd** on a Mac) while you make it, for example while
you pick *One row per group* in a PSTH's **Stack**, and the edit is made and
then the **Apply to figures** window opens: the other figures, or panels,
that can take the change, each with its value now, as the control shows it
(*Off (overlaid)*). Tick the ones to change and press **Apply**.

| Part | What it does |
| --- | --- |
| the table | one row per figure for a figure's setting (Style, Observations, the figure's event, window and selection, Sessions); one row per panel for a panel's (an Option, the box, the axis sides, the panel's own alignment, the text note's look), with the panel's id and type. Only those that can take it are listed: a panel whose type has the option and takes the value (a stack of *One row per channel* only on continuous panels; a baseline mode only where the type offers it; a type's own option, a PSTH's **Trace**, only on panels of that type; a panel's own event or window only on panels aligned to events, not on unit waveforms, a probe map, a legend or a trial panel, its own trial selection on trial panels too; a window that ends at a stop event only on a firing rate, tuning curve or unit correlation panel, or a spectral panel on a range of the recording), the selected figure's other panels too. A row that has the value already is gray, marked *(has it)*, and cannot be ticked |
| the column headers | click one to sort the table by it (again to reverse) |
| the filters | above the table: a text field (live; the figure's id or title, the panel's id or type, the value now), the **panel type**, the **figure type** (the panel types the figure holds, *psth + raster*) and **Show** (all rows, those that *Will change*, those that *Has it already*). A row a filter hides keeps its tick, as sorting does |
| **All**, **None** | tick every row shown that can change, or clear the rows shown (the rows a filter hides are left as they are); the count says how many of all will change |
| **Replot the changed figures now** | unticked (the default), nothing is drawn again: the changed figures, and the one shown, are marked out of date in the tree (amber), and each is drawn when you show it or press Preview. Ticked, the figure shown and the changed figures that have a kept drawing are drawn again at once, one after the other (each shown in turn, then the figure you were on); a session figure still waits for Preview |
| **Apply** | gives the ticked rows the value, as one step of the undo history (**Undo Stack to 3 panels**), its own apart from the edit itself; the status bar names each panel or figure changed |
| **Cancel** | the edit stays with its own figure, which is drawn as after any edit |

The ticks are remembered for the next time, with the Replot box (and kept
with the app's preferences): a figure or panel ticked last time is ticked
again, one unticked stays unticked, and one never listed before is ticked.

What stays with each figure is never offered: its id, title and enabled, a
panel's title, axis label texts, place and size, its layers, overlays and
note text, the panels' rects and what they mean, and the looks
remembered from the preview. An edit of one of those made with Ctrl held
opens no window; the status bar says it stays with its figure. A field of an
event reference, window or selection given to a figure (or panel) that uses
the Defaults' (or its figure's) makes it its own, the one it used with that
field changed, as editing the row in that figure would.

**Edit → Apply last change to figures...** (**Ctrl+Shift+A**), or the
**Apply last change...** button at the top of the settings column, opens the same
window for the last edit of the figures, so you can decide after the edit,
for a value typed in a field, or to give an edit already applied to more
figures (an Apply is skipped back over to the edit it gave). It says so on
the status bar when that edit was changed again since. The menu item and the
button are off when that edit has nothing another figure can take (a panel
moved or resized, a title, a layer: each figure's own), the button's tooltip
saying so.

`onApplyToFigures` does it: `EphysAnalysisConfig.figureEditChanges` names
what the edit changed, `changeTargets` lists the figures and panels that can
take it (`panelTakes`, the rule **Apply to all panels** follows too) and
`applyChanges` gives it to those ticked.

#### Copy settings to other figures or a design

**Copy settings...** under the figure list copies a figure's settings, as
many or as few as you tick, onto other figures, or its look into a plot
design. Where [Apply to figures](#apply-a-change-to-other-figures) gives one
edit to others, this gives a figure's settings as they are now.

| Part | What it does |
| --- | --- |
| **From** | the figure copied from, any of them (the one selected first), by id and panel count. Another one lists its settings and the other figures |
| **Copy to** | *The figures ticked* (the list at the right), a design of yours (*Design: Lab look*) or *A new design*, named in **New design's name** (one of yours of that name is replaced) |
| the settings | a tree of check boxes, one per setting, each with its value now (*Font size = 9*), under the parts: *Observations* (each field: the data observed, the unit filter, the channels, starred only, once per trial group), *Alignment* (event reference, epoch window, trial selection), *First-spike latency* (each field), *Arrangement and panels* (every panel with its type, place, options, own alignment and layers, panel ids too; *Boxes mean and padding*; *Page size*), *Panel settings* (per panel of the figure, its settings in groups: *Axes and limits*, the box, axis sides, y-limits mode, y and color limits, y ticks, scale; *Colors and lines*; *Display and stacks*; *Marks and insets*, first spike, latency box, unit waveform; *Data and analysis*, every other option; *Size and alignment*, its size and place in its cell, its own event, window and selection, its note's look), *Style* (the Style fields in groups: *Lines*, *Colors*, *Text and legend*, *Marks*, *Sorting and labels*), *Remembered looks* (each look, one by one; a look of one panel, set from [the command line](#from-the-command-line), says *[panel <id>]* and is copied with that panel's id, so it reaches the panel of that id in the figure copied onto) and *Across sessions* (each field). Ticking a part or a group ticks everything under it. Into a design only what a design holds is shown: the group colors (unless *lines*), the heat colors (when set) and each remembered look |
| **Find** | shows only the settings whose name, group or value holds the text (*limits*, *color*); the ticks of those it hides stay, and copy |
| **All**, **None**, **Expand**, **Collapse** | tick every setting shown or none; open or shut every part and group |
| **Copy onto** | a check box per other figure (the one selected is marked *shown*), with **All** and **None**: one or many. The count says how many settings go onto how many figures |
| **Copy** | gives the figures ticked the settings ticked, as one step of the undo history (**Undo Copy settings from PSTH units to 3 figures**); the status bar names them. Only the figure shown is drawn again, when it changed, as after any edit (Auto); the other figures changed are marked out of date in the tree (amber) and drawn when you show them |

A setting goes where it fits. The figure's settings go to each figure as
they are (an event reference the figure uses from the Defaults becomes its
own when one field of it is copied, as with Apply to figures). A remembered
look is added to the figure's own, replacing the look it covers. A panel's
setting goes to the panels of each figure that take it, as Apply to figures
decides it (an option the panel's type has and takes the value of: a PSTH's
y limits only to PSTHs; *fixed* y limits to another type only when it has
limits of its own; an event or window of its own only to panels aligned to
events): a panel takes the settings of the panel copied from
with its id and type, else of the first panel of its type, else of the
first panel that gives it one. With *Arrangement and panels* ticked too, the
panels are copied first and the panel settings then have nothing left to
change.

Into a design, the figure's group colors become the design's (a colormap's
name: its sequential colors and a palette of 7 sampled from it; one color:
its single color and palette), its heat colors the design's heat colors,
and each remembered look ticked a rule of the design's, for every plot. A
new design starts from the design chosen now. Nothing is drawn again unless
it is the design chosen; choose it in the Design list to draw in it.

The ticks are remembered while the app is open: a setting left unticked
starts unticked next time (a panel's setting by its panel type), and the
figures ticked are ticked again.

`onCopyFigureSettings` does it, with the window `private/copySettingsDialog`:
`analysis/figureSettingItems` lists a figure's settings (under
`figureSettingParts`), `analysis/copyFigureSettings` copies them over Apply
to figures' `changeTargets` and `applyChanges`, and
`analysis/figureLookToDesign` puts a figure's look into a design.

#### Figure templates

A *figure template* is a figure's settings kept under a name of yours, to give
to other figures, in this config or another: what it observes, its event
reference, epoch window and trial selection, its page size, every
panel (type, rect, options, own alignment, layers, text note, overlays,
waveform), what the rects mean (*Boxes mean*) and the padding, the Style, the looks remembered from the preview
and the Sessions settings. It leaves out what makes a figure that figure: its id
(and whether the id is automatic), its title and whether it is enabled. An
event reference, window or selection the figure takes from the Defaults stays
*default* in the template, so a figure it is applied to takes its own config's.

The controls are the **Template:** row above the preview. **Apply...** has
its name on it; the others but **Report issue** are icons, named in their
tooltips.

| Control | What it does |
| --- | --- |
| the list | your templates, by name (a panel type with *(panel type)* after it); pick the one the buttons act on |
| **Save as...** | asks for a name (the figure's id is offered) and a description, and keeps the figure shown as a template; **A panel type too** makes it one of the New panel window's [saved figures](#figures-as-panel-types) as well. A template of yours with that name is replaced only if you agree |
| **Apply...** | opens **Apply figure template**: every figure of the config with a box (the figure shown ticked; **All**, **None**), the parts of a figure's settings with a box each (*Observations*, *Alignment*, *Arrangement and panels*, *Panel settings*, *Appearance*, *Remembered looks*, *Across sessions*; all ticked: untick a part to keep the figures' own), and **Also add it as a new figure** (ticked when the config has none). **Apply** copies the template into the figures ticked as one step of the undo history (**Undo Apply template Unit card to 3 figures**) |
| **Update** | makes the template picked again from the figure shown (its description kept), after asking. The figures it was applied to keep their settings until you apply it to them again |
| **Remove** | deletes the template picked, after asking; the figures it was applied to keep their settings |
| **Export...**, **Import...** | Export writes the template picked to a `.json` file you name, to share it; Import copies one or more template files into your templates folder (asking before replacing one of yours of the same name), named by the name inside the file |
| **Report issue** | the [issue window](#reporting-an-issue), titled *Figure templates:*, with the system info, the template picked (its file) and the Log tab to send. **Help → Request a figure template feature...** (or the list's right-click menu) asks for what templates do not do yet |

**Applying copies once.** A template is not linked to the figures it was
applied to: changing or removing it later changes no figure. To give figures a
template's new settings, apply it to them again; ticking them all in the window
does that at once. Each figure keeps its id (an automatic one follows its new
panels), title and enabled. The parts copy as **Copy settings...** copies them
([Copy settings to other figures or a design](#copy-settings-to-other-figures-or-a-design)):
*Arrangement and panels* gives the template's panels, each at its rect, with *Boxes mean* and the padding, and
*Panel settings* alone gives each panel's settings to the panels of the figure
that take them, so a template's appearance or a PSTH's options can go to figures
whose panels you keep. The template's remembered looks replace the figure's own
(Copy settings adds them), so the figure looks as the template does. A new
figure is the whole template, with an automatic id, and is shown. The figure
shown is drawn again when it changed (Auto); the other figures changed are
marked out of date in the tree.

**Example: one look for every unit figure.** Set up a raster over a PSTH as you
want it (bins, the PSTH's *Shared by rows* y limits, a 6 x 4 in page, larger
fonts in Style), then **Save as...** *Unit card*, *raster over PSTH for the
lab meeting*. In another config, pick *Unit card*, press **Apply...**, tick
**Also add it as a new figure** and **Apply**: the figure is there, observing
units, its event reference the new config's default. Later, change the bins in
one figure, **Update** *Unit card* from it, then **Apply...** with every figure
that should follow it ticked: one step, one Undo. To share it, **Export...**
*Unit card.json* and send it; your colleague's **Import...** adds it to their
list.

Templates are files, one per template, in your templates folder:
`EphysFigureTemplates` beside MATLAB's preferences folder, next to your designs
folder (**Open my templates folder** in the list's right-click menu), or a
folder you choose (**Keep my templates in...**, one the lab shares say; the
preference `FigureTemplate`, `Folder`). The file is `<name>.json`:

```json
{
  "schema": "ephys-figure-template",
  "version": 1,
  "name": "Unit card",
  "description": "raster over PSTH for the lab meeting",
  "saved": "2026-10-26 14:05",
  "from": "Raster+PSTH units",
  "panel": false,
  "figure": { "size": {...}, "observe": {...}, "layout": {...}, "panels": [...], "ref": "default", ... }
}
```

`figure` is a `Figures` entry of the config as **Save config** writes it
([Figures](EphysAnalysisConfig.md#figures)), without `id`, `autoId`, `title` and
`enabled`; `panel` is true for a [panel type](#figures-as-panel-types) (left
out, it reads as false). A template is read through the code of the day: its figure is
normalized as a config's figures are, so a setting added to the figure editor
after the template was saved takes its default, and what the code no longer
knows -- a field dropped or renamed, a file from a newer version -- is dropped
and said (on the status bar and in the Log tab when it is applied or imported,
in the list's tooltip, the list marking it *(!)*), never an error. Import also
runs the config's checks of the template's figure (`FigureTemplate.check`) and
says its errors. Only a file that is not a template, or a value the config
itself refuses, cannot be read. Templates are a preference of yours, not part
of the config, like designs.

Templates here are yours, saved from figures; the starting figures
`cfg.addFigure("rasterPsth")` offers (`EphysAnalysisConfig.figureTemplates`)
are built in and separate (the New panel window's *Raster over PSTH* is the
first of them). In a script, `FigureTemplate` does the same
([Figure templates](EphysAnalysis.md#figure-templates)).

<a name="remembered-panel-options"></a>

#### Remembered panel options

The app remembers the options you set on a panel, per panel type: a PSTH's
**Y limits** *Shared by rows*, its stack spacing, a raster's **Tick width**,
every option of the Analysis, Display and Axes sections (and the first-spike and latency box
windows). A new panel of that type starts from them, over the type's
defaults: one from **New panel...** (its window's key parameters show them)
and so the first panel of a figure from **Add**. They are a preference of
yours, kept with the app's (`PanelOptions`), not part of any config: the
panels you have keep their options, and a config opened elsewhere is drawn
as saved. Only what you set is remembered (the other options keep the
type's defaults), and only by editing a panel: a panel added, removed or
given another type, Undo and Redo remember nothing, and a panel whose type
changes (**Type**) keeps its own values, not the remembered ones (it is not
new).

Options that name things of one dataset or one figure are left out: a
raster's sort by an event (and that event), the trial group shown (**Group
shown**) and a spectrum's or coherence's recording range. A sort by a trial
parameter (**Sort rows by**) and a tuning curve's **Parameter** and
**Series** are remembered, but a new panel takes them only when the active
dataset has that parameter; elsewhere they start blank. A remembered value
the type no longer has, or of another kind (a preference written by older
code), is not used.

**Edit → Reset panel options to defaults** gives the selected panel its
type's default options (its layers, place, title and note stay), as one
step of the undo history (*Undo Reset panel options*), and forgets what is
remembered for its type, so the next new panel of the type starts from the
defaults too. **Edit → Forget remembered panel options** forgets every
type's at once; it changes no panel. A script's `onNewPanel(Type=...)` uses
the type's defaults unless it passes `Remembered=true`.

<a name="label-variables"></a>

#### Label variables

A text that labels a figure may name variables in braces, filled in for each
figure drawn: **Time (s) re {Line} {Edge}** shows *Time (s) re Stim onset*,
**{Response} trials** shows *Hit trials*, **{Unit} ({Response})** names each
unit's line in the legend. So one label serves every unit, channel, trial group
and dataset a figure is drawn for. They work in the figure's **Title**, a
panel's **Title**, **X axis** and **Y axis** labels, a layer's **Name** (the
legend) and the **Text note**, and in the right-click **Edit label text...**.

| Variable | Is |
| --- | --- |
| `{Line}`, `{Edge}` | the event the epochs are aligned to (with a sequence, the step aligned to): *Stim*, *onset* |
| `{Event}` | the whole event reference in words, with its sequence: *Stim onset then Lick onset within 1 s* |
| `{Window}` | the epoch window: *-1 to 1 s* |
| `{Response}` | the response words the trial selection keeps: *Hit*, *Hit or FA*; *all* when none is picked |
| `{Filter}`, `{GroupBy}` | the trial filter expression and the grouping parameters (blank when there is none) |
| `{Group}` | the trial group drawn, in a figure drawn once per trial group (*all* otherwise) |
| `{Epochs}` | how many epochs (trials) the panel draws |
| `{Unit}`, `{Observation}` | the unit's or channel's short label (*su12*, *ch7*, as in file names) and its full label |
| `{Channel}`, `{Shank}`, `{Depth}` | its recording channel, shank and depth (µm) |
| `{Name}`, `{Subject}`, `{Sessions}` | the dataset's name, the subject, how many sessions a figure across sessions merges (1 otherwise) |
| `{Figure}`, `{Panel}` | the figure's and the panel's id |
| `{Bin}`, `{Smooth}` | the panel's bin width and smoothing, ms (blank for a type without bins) |
| `{Date}` | today, *2026-11-04* |
| `{probeDepth}`, `{cohort}`, ... | a [dataset variable](#data-tab): the value recorded on the figure's dataset, *1200* (without its units: type them after it, **Depth {probeDepth} µm**) |

**Dataset variables.** Every variable recorded on the scanned datasets (the
Data tab's **Variables** column) is a label variable too, named as the
variable is: **{probeDepth}** prints the dataset's value. A figure across
sessions prints the values of the sessions it merges, *1200, 1400*. A
dataset without the variable leaves **{probeDepth}** as typed, so the gap
shows. A variable named as one of the variables above (one named *Depth*) is
**{var_Depth}**. Edit a value (**Variables...**) and the preview prints the
new one.

Each panel's texts take its own values: a panel with an event, window or trial
selection of its own names its own `{Line}` or `{Response}`; the figure's title
takes the figure's. Names are case-sensitive, and a name not on the list is
drawn as typed, so TeX braces in a note (`x^{2}`, `f{word}`) are safe; in a TeX
note the values are escaped (an `_` stays an underscore). The Export tab's
**Validate** warns of a name that is no variable nor a variable of the scanned
datasets (*{line} ... did you mean {Line}?*; a double-click on the issue goes
to the field). A title that names `{Unit}` or `{Observation}` keeps the top-left
panel from naming the observation again, and one that names `{Group}` gets no
*· group* after it. In the report, where one heading serves every page of a
figure, the observation's variables stay as *&lt;Unit&gt;*.

**Finding them.** A **{x}** button sits at the right of each of these fields.
It opens a menu of the variables by topic (Alignment, Trials, Observation,
Data, Figure, and Dataset variables: those in use on the scanned datasets,
each with its label and units), each item saying what it means and its value
on the figure previewed now (*{Line} ... (now: Stim)*, *{probeDepth} Probe
Depth (µm) (now: 1200)*), at the selected panel. An item picked
is added at the end of the text (the note's: of its last line), one step of the
undo history. The menu's last item, **What each one means, with its value
now...**, and **Help → Label variables** open the full list in a window: each
variable, what it means, an example and its value now; a click on a row copies
the variable to the clipboard. The list is `figureLabelVariables` (with
`Variables=`, the datasets' variables: `datasetVariableSets`); the renderers
fill the texts in with `figureLabelFill`.

<a name="special-characters"></a>

#### Special characters

The same texts, and a trial measure's **Label** ([The Trial measure
window](#the-trial-measure-window)), print a TeX character name as the
character it names: **Amplitude (\muV)** shows *Amplitude (µV)*, **\Deltat
(ms)** shows *Δt (ms)*, **Phase (^\circ)** shows *Phase (°)*, **mean \pm SEM**
shows *mean ± SEM*. Everything else stays as typed: an `_` or `^` is no
subscript or power, so a unit's or a dataset's name filled in by a variable
reads as it is. The field keeps what you typed; the preview, the exported
files and the report's headings show the characters. A name runs as far as
it matches one on the list, the longest first, as MATLAB's TeX reads it:
**\muV** is µ then V. A backslash before anything else stays. The ones most
used:

| Type | Shows | Type | Shows | Type | Shows |
| --- | --- | --- | --- | --- | --- |
| `\mu` | µ | `\pm` | ± | `\circ`, `^\circ` | ° |
| `\alpha`, `\beta`, `\gamma` | α, β, γ | `\times` | × | `\leq`, `\geq` | ≤, ≥ |
| `\delta`, `\Delta` | δ, Δ | `\approx` | ≈ | `\neq` | ≠ |
| `\theta`, `\phi`, `\omega` | θ, φ, ω | `\cdot` | · | `\infty` | ∞ |
| `\sigma`, `\tau`, `\lambda` | σ, τ, λ | `\rightarrow` | → | `\leftarrow` | ← |

The whole list (the Greek letters and the other TeX characters MATLAB knows)
is in [Special characters](EphysAnalysisConfig.md#special-characters). A **Text
note** with **Interpreter** *TeX* reads the names itself, with powers and
subscripts (`x^2`, `x_i`) and bold runs.

<a name="picking-a-color"></a>

#### Picking a color

Every color field of the editor has a swatch at its right: a layer's
**Color** and an event's **Mark color**, a raster's **Tick color** and
**Row bands**, an event-trace panel's **Bar outline** and **Row line**, a text
note's **Colors** (text, ground), an overlay's **Color**, **Fill** and
**Outline**, the Style's **Group colors**, a panel's **Band
fill** and **Band edge**, and the **Color** of the First-spike latency and
Latency box plot windows. The swatch shows the field's color (a word such as
*groups*, *auto* or *none*, which names no one color, shows *...*) and is
grayed with the field. Click it to open MATLAB's color chooser
(`uisetcolor`) on that color: the color picked goes into the field as
`#rrggbb`, as if typed, one step of the undo history named after the row
(*Undo Colors*); Cancel changes nothing. The field still takes a name
(*red*, *gray*), a code or a word typed. The swatch is `private/colorSwatch`
(`syncColorSwatches` keeps it in step); the chooser is the app's
`ColorPicker` property (`@uisetcolor`; the tests put a function of their
own in its place, as the chooser is modal).

#### Sessions in the Figures tab

The **Sessions** section of the editor (in the FIGURE supersection, after First-spike latency; it shows only while
Observations › **Pages** is *Across datasets*; collapsed until opened, no key)
holds the settings of a figure that is a *session figure*: drawn **once across several
datasets** instead of once per dataset, an observation computed on every
session and each panel's layers merged, a color per session or subject. The model, the
matching and the merge are under
[Session figures](EphysAnalysisConfig.md#session-figures). The rows:

| Row | Effect | Config field |
| --- | --- | --- |
| **Pages** (Observations) | *Across datasets (one per matched observation)* makes the figure a session figure: Generate and Run draw it once across the datasets and write it to the sessions folder; the Export tab's Run no longer draws it per dataset. The row is in Observations, not here | `sessions.enabled` |
| **Datasets** | *The ticked datasets* (those ticked to run on the Data tab) or *These datasets*, a list of their own. **Generate selected figure** draws across the listed datasets whether or not they are ticked; the Export tab's **Run** still needs at least one ticked dataset before any session figure runs | `datasets` |
| **Keys**, **Pick...** | with *These datasets*: the keys (read-only), and the window that picks them from the scanned datasets (**Use**, **Name**, **Subject**, **Date**, **Key**, pre-ticked from the figure's keys: [Picking the datasets](#picking-the-datasets-and-editing-the-mapping)). **OK** writes the keys, and the observation list and the preview follow; **Cancel** changes nothing | `datasetKeys` |
| **One page per** (under **Drawing**) | *One for all the sessions* or *One per subject* | `facet` |
| **A color per** | *Session*, *Subject (its sessions averaged)* or *Nothing (all sessions averaged)* | `series` |
| **Colors** | *The design's palette*, or *By date (sequential)* | `colorOrder` |
| **Show each session faintly under its mean** | with a color per subject or one mean: each session's own trace, pale | `showMembers` |
| **Error band** | with a color per subject or one mean: *mean ± SEM*, *mean ± SD*, *95% CI* (Student's *t*; Statistics and Machine Learning Toolbox, else 1.96 × SEM) or *None* | `error` |
| **Units matched by** | for a unit observation: *Site* (the unit's recording channel; a session with several units on it draws the first in probe order) or *Mapping* (a table names each cell's units). A channel observation matches by recording channel and the dataset one needs no match, so the row hides | `match` |
| **Mapping file**, **Browse...**, **Edit...** | with *Mapping*: the CSV, the file dialog and the table editor ([below](#picking-the-datasets-and-editing-the-mapping)), for the figure (its columns are the keys the figure lists, or the ticked datasets'; saving sets the box and sends the preview *Out of date*) | `mappingFile` |
| **Min. sessions** | an observation is drawn only when at least this many sessions hold it, and each figure of a trial group only when at least this many hold that group | `minSessions` |
| **Trial groups** | *Pool them (a color per session)*, *A figure per group* or *Combine (a line style per group)* ([trial groups](EphysAnalysisConfig.md#trial-groups-in-a-session-figure)) | `trialGroups` |

The rows are in three groups under sub-headings: **Datasets** (Datasets, Keys), **Drawing** (Figures, A color per, Colors, the faint sessions, Error band) and
**Matching** (Units matched by, Mapping file, Min. sessions, Trial groups). A gray note under the rows says what Generate and Run draw it for (*each
recording channel with a unit (a site)*, *each cell of the mapping file*, *each
recording channel* or *the datasets together*) and which of the figure's panels
are not merged across sessions. The section shows with *Across datasets*, every row of it
(the keys with *These datasets*, **Units matched
by** for a unit observation, the mapping rows with *Mapping*); the error band
and the faint sessions are enabled unless there is a color per session, and
the Observations section's **Per trial group** row hides (the trial groups
follow **Trial groups**).

**The preview.** A session figure ignores the active dataset: the **Dataset**
drop-down is grayed out and the figure is drawn over the ticked (or listed)
datasets.

- The **Observation** list holds what is matched across them, each entry ending
  *(across 3 sessions)*, and the count line says how many (*"12 sites matched
  across 2 sessions (at least 1 each)"*; for a dataset figure *"The datasets
  together: one figure across 2 sessions."*; with no dataset ticked or listed, it
  asks you to tick some). A list that cannot be matched (an unreadable mapping
  file) says why there and in the preview.
- **Preview**, or a pick in the list, computes that observation on every
  session and merges it (`EphysAnalysisRunner.computeSessionFigure`), with the
  card and its **Cancel** as for any preview. An **edit does not recompute** it
  (the sessions are all read): the preview goes *Out of date* and says *"A
  figure across sessions computes every session: press Preview to draw it."*
  The Auto slider does not apply to it. Unticking (or ticking) a dataset on the Data tab,
  when the figure draws across *The ticked datasets*, builds its observation list
  again for the datasets ticked now and marks a drawn preview *Out of date* (it was
  drawn over the old datasets, and the kept figures are forgotten).
- **Figure:** a drop-down at the right end of the line under the preview, shown
  when the observation makes several figures (one per subject, or per trial
  group), picks which of them is drawn. They are all kept, so picking another
  draws it without computing; the pick is kept by its label through the next
  Preview. While a run goes a pick draws nothing and is not taken: the
  drop-down goes back to the figure drawn (pick it again when the run is done).
  The kept figures stay with the figure when another figure is selected (its
  own preview container), and an Export tab page of another size draws the one
  picked again on the new page from them, when it is shown. They are
  forgotten, and the drop-down hidden, when this figure is edited, so an entry
  never redraws a result that is no longer current (press **Preview** again). A figure that
  could not be made (too few sessions drew it, or hold the trial group) is
  *Cannot draw*, with the reason.
- The line under the preview reads *"card, site ch 7 -320 µm across sessions: 3
  merged, 1 skipped (SYNTH-02 2026-09-09: no site ch 7  -320 µm here) (4.2 s);
  right-click to change colors, lines and fonts"*. The right-click editor
  works as for any figure.
- A panel type that cannot be merged (probe map, unit correlation map, power
  spectrum, spectrogram, coherence) is noted in the preview and the rest of the
  figure is drawn; Validate refuses such a figure and Plan and Run skip it as a whole.
  An event-trace panel is merged: it draws every session's epochs (overlaid, or
  a sub-row each), the sessions (or subjects) as its groups.

**Generate and Run.** **File → Generate selected figure** draws the selected session figure as
`run(SessionFigures=<id>)`, with no per-dataset figures or report: a
page per matched observation (or per figure of a facet and trial group) into
`Export.SessionsFolder`, named as a figure's observations are, with `{Name}`
the facet (a name this run already wrote gets `_2`, `_3`, ...). With *These
datasets* it draws across the listed ones whether or not they are ticked (it
says so when none is scanned). The status bar reads *"Generated card across the
sessions: all: 12 observation(s); 24 file(s) in D:\EPHYS\...\sessions"*, with an
entry per facet (and trial group), such as *"SYNTH-01: 12 observation(s),
SYNTH-02: 9 observation(s); 36 file(s) in ..."*, followed by
*"; not drawn: ..."* with what was skipped or failed and *"; card is off, so it
was switched on for this run only"* when it was. The Export tab's results table
gets a row per figure (`Dataset` `sessions: all`, a subject, or a subject and
trial group; `Kind` `figure`; `<n> observation(s)`), and **Open figure
folder**'s tooltip names the sessions folder. The Export tab's **Plan** lists a
row per session figure and facet, and **Run** draws the enabled session figures
after the datasets' own figures.

#### Picking the datasets and editing the mapping

**Pick...** opens a window over the scanned datasets in date order: a table
of **Use**, **Name**, **Subject**, **Date** and **Key**, pre-ticked from the
figure's keys, with **All** and **None**. **OK** writes the keys (and
the **Keys** box) and the figure goes *Out of date*; keys the scan
lacks are dropped, and the window says how many. **Cancel** leaves them.

**Browse...** picks the mapping file; **Edit...** opens it in a table, a
row per cell. The window's columns are `cell` and one column per included
dataset, headed by its key: the keys the figure lists, or, with *The
ticked datasets*, the ticked ones in date order. Type a cell's name and,
under each dataset, the unit id(s) it has there (a number, or `3 7` for two
units; blank when the cell was not found). The figure does not average two
units: it draws the first of them in probe order, so enter the one you want
drawn. **Add row**
adds an empty cell, **Remove row** drops the rows of the selected fields,
**Save** writes the CSV and **Cancel** discards the edits. **Save** refuses a
row with ids but no name, and two rows of one name, and leaves the window
open. Columns of other datasets that the file already holds are kept, matched
to the rows by cell name (a cell renamed here loses its ids in those
columns). An empty **Mapping file** box asks for a path first
(`unit_mapping.csv` beside the config is offered). Saving sets the box and
sends the preview out of date. The format:
[Unit mapping CSV](file-formats.md#unit-mapping-csv).

#### Probe layout in the Figures tab

The **Probe layout** section of the editor (in the FIGURE supersection, below
Sessions; it shows only while Observations › **Pages** is *On the probe*; collapsed until opened, no key) holds the settings of a *probe
figure*: drawn **once per dataset**, every unit (or channel) it observes a
small *tile* of all the figure's panels, each at its rect, at that unit's
site on the probe. To lay out a figure you also want page by page, **Duplicate**
it and pick **On the probe** in Pages on the copy. The layouts, the overlap strategies
and what a page holds are under
[Probe figures](EphysAnalysisConfig.md#probe-figures). The rows:

| Row | Effect | Config field |
| --- | --- | --- |
| **Pages** (Observations) | *On the probe (one per dataset, a tile per observation)* makes the figure a probe figure: the preview, Generate and Run draw one page per dataset with every tile on it. The row is in Observations, not here | `probe.enabled` |
| **Layout** | *Schematic (rows of sites)*: each shank a column, its sites in rows equally spaced, the depth written at the rows, so the tiles never overlap; *Physical (µm)*: the tiles where the sites are, sized from the site pitch | `layout` |
| **Overlap** | physical: *Slide apart along the shank* (in order, a leader to the site), *Lanes beside the shank*, *Shrink the tiles* or *Allow* | `overlap` |
| **Lanes** | with *Lanes beside the shank*: how many lanes each shank's tiles alternate across | `lanes` |
| **Shanks** (under **Sites laid out**) | the shanks (kcoords) whose sites are laid out, a list as the Observations section's **Shanks** (`1 2`, `1:3`); blank = all | `shanks` |
| **Channels** | the recording channels whose sites are laid out, likewise; blank = all. **Probe...** at its right picks the shanks and channels by clicking the probe ([Picking channels on the probe](#picking-channels-on-the-probe)) | `channels` |
| **Depth range (µm)** | the probe y kept, `lo hi` (lo below hi); blank = all | `depthRange` |
| **Max tiles** (under **Tiles**) | the most tiles on the page: more observations keep every k-th in probe order | `maxTiles` |
| **Per site** | the most units drawn on one recording channel's site (the first in probe order) | `maxPerSite` |
| **Tile width**, **Tile height** | a tile's share (0.1-1) of its column's width and of its row's height (physical: of the median site pitch); a value under 0.1 set in the config is kept until the spinner is changed | `tileWidth`, `tileHeight` |
| **Tile scale** | physical: multiplies the tiles' size | `tileScale` |
| **Labels** | each tile's label: *Short* (the unit's short label, *ch 7*), *Full* (the observation's label) or *None* | `labels` |
| **Shared y** | every tile's panel of one id on one y range | `sharedY` |
| **Scale tile** | the bottom-left tile keeps its ticks, axis labels and color bar, as the page's scale. A heat map or spectrogram tile on another color range has a small color bar of its own; type two numbers in the panel's **Color limits** to put every tile on one color scale | `scaleTile` |
| **Show sites** | the shanks and their sites drawn pale behind the tiles | `showSites` |
| **Leaders** | physical: a line from a moved tile to its site | `leaders` |

A gray note under the rows says what the active dataset gives: *"23 tiles: 23
units on 2 shanks; 3 left out (1 without a position, 2 over 3 per site)."*
(`figureProbeTiles`; also *outside the shanks, channels or depth range* and
*over 64 tiles*), *"Scan and pick a dataset to count the tiles."* before one is
open, or why they cannot be counted. The section shows with *On the probe*, every row of it,
**Overlap**, **Tile scale** and **Leaders** enabled
with *Physical* and **Lanes** with *Lanes beside the shank*, and the
Observations section's **Per trial group** row hides (a probe figure has no
trial-group pages). Pages is one choice, so *On the probe* and *Across datasets* exclude each other. Each row is a
named edit: *Undo Pages* for the Pages row, *Undo Probe layout: Max tiles* for
a row of the section. The rows are in two groups under sub-headings, **Sites laid out** (Shanks, Channels, Depth range) and **Tiles**
(Max tiles to Leaders); Layout, Overlap and Lanes come first.

**The preview.** The **Observation** list holds one entry, *"the probe: 23
units on 2 shanks"*, and the count line reads *"Laid out on the probe: 23
tiles; 3 left out (1 without a position, 2 over 3 per site)."*; **<** and **>**
are off, and the entry has no star or note (the toggles beside it are off). A
dataset where nothing has a site laid out lists none and the preview says so.
**Preview** computes every tile on the active dataset
(`EphysAnalysisRunner.computeProbeFigure`): the card counts them, *"Computing
tile 3/23 (su12  ch 7  -320 µm) on subj1_day1 ..."*, and its **Cancel** stops
between two tiles. What earlier previews computed is taken again (the figure's
epochs are one step every tile shares, and a look-only edit computes nothing).
The page is then drawn whole (`renderFigure` hands it to `renderProbeFigure`),
and the line under the preview reads *"Probe card on subj1_day1: 23 tiles, 3
left out (4.2 s); right-click to change colors, lines and fonts"*. The
**Auto** slider applies as for any figure: a probe figure whose redraw would
take longer than its limit waits for **Preview**. The selected panel is not
outlined (it is in every tile). **Open in window** draws the page at its export
size (as tall as its rows of tiles need); **Export preview** writes it as a run
does, named with `{Unit}` *probe*; **Export code** writes the code for the
whole page, no observation picked. The Export tab's **Test report** is off for
a probe figure.

**Generate and Run.** **File → Generate selected figure** draws a probe figure
as any figure, one page per ticked dataset holding every tile, into the Export
folder; the status bar reads *"Generated Probe card: 2 pages (46 tiles) on 2
dataset(s), 2 file(s) in D:\EPHYS\..."*, and the results table's row says
*"23 tile(s)"*. A dataset without a probe map, or where nothing has a position
on it, is skipped with why.

### Epoch diagram

The epoch diagram draws how an event reference, epoch window and trial
selection cut the active dataset into epochs. It gets the epochs from
`epochTable`, as `figureCompute` does, so they are exactly the figure's
epochs. It redraws on every edit, on a change of the active dataset, and
when a config is opened. It shows in two places:

- the [Alignment tab](#alignment-tab) draws it right of the epoch count,
  for the defaults;
- **Epoch Diagram**, under the epoch window in the figure editor's Alignment section, opens it
  in a window for the selected figure (`onShowEpochs`): the figure's own
  values or the defaults, the baseline windows of its panels, and what it
  drops; a figure with no panel aligned to events says it has no epochs.
  The window is not modal: it stays above the app while you edit, follows
  a change of figure, and closes with the app.
Top to bottom:

| Part | What it shows |
| --- | --- |
| heading | the figure and the dataset, and whether the event, window and selection are the figure's own or the defaults |
| the rule | in words, e.g. *Time 0 is the first Stim onset in each trial. Each epoch runs from 0.2 s before it to 0.8 s after it. Trials kept: pairing ok; grouped by Depth.* |
| the count | how many epochs there are, from how many trials. It also gives how many trials the selection leaves out, and how many events are dropped and why: no stop event, outside the recording, or touching an artifact period; and how many were left out before, for lacking the **Shift by** value or because their sequence did not follow. When there are no epochs, the count is red and says why |
| **The recording** | a stretch of the recording, one row per digital line involved, each drawn as its TTL trace: **Trials** (each trial in its group's color, or blue without groups; the ones the selection leaves out gray), the event's line (**▲ event**) and the stop event's line (**▼ stop**). With an event **Sequence**, every line of it gets a row (*· sequence*), ▲ sits on the step time 0 is aligned to, and ○ marks where the sequence starts, joined to the ▲ by a dotted line. ▲ marks the edge each event is picked at. A line in the event's group color runs through every row at time 0. An event moved by **Offset** or **Shift by** has an arrow from its edge to time 0. The stop event is ▼ with a dotted line. Each epoch's window is shaded across the rows and drawn as a bar on the **Epochs** row, numbered `#1`, `#2`, ... as the figure numbers them. An epoch the figure drops is gray and dashed, with ✕ and the reason. Under each bar is the baseline; on the event's line, the **Time range** searched (yellow); behind everything, the artifact periods (red; paler when shorter than the selection's **at least (s)**, so they exclude nothing) and the stretches outside the recording (gray). A legend under the axes names each mark |
| **Aligned to the event** | the same epochs, one row each, on the time from their event: the window, the event's line as the epoch sees it, the stop event (▼) and the baseline, with dashed lines at *pre* and *post*. This is what the figure stacks and averages |
| **◀ Previous**, **Next ▶**, **Show** | step through the events, and set how many to draw at a time (5 by default). The axes' toolbars zoom and pan |

A value that gives no epochs is reported in red, and the lines are still
drawn, so you can see why. Examples: a fixed window with *pre* after
*post*, a line the dataset lacks, or a scope it cannot use.

### Export tab

<!-- wiki: ![Export tab: figure files, the report, and a finished run's results](images/analysis-export-tab.png) -->

**Figure files** (the config's `Export` section):

| Control | Meaning | Default |
| --- | --- | --- |
| **Write figure files** | export each [figure's](#figures-tab) observations (`Enabled`) | on |
| **Formats** | any of `png`, `eps`, `svg`, `pdf` | png, svg |
| **Folder**, **{x}**, **Browse...** | a folder pattern with `{OutputFolder}` (each dataset's output folder), `{OutputRoot}`, `{Root}`, `{Name}`, `{Date}`. The default is the report's folder, so the figure files and the report are together. **{x}** adds a token ([below](#tokens-from-the-x-button)) | `{OutputRoot}\analysis` |
| **File names**, **{x}** | a file-name pattern with `{Name}` `{Plot}` `{Kind}` `{Group}` `{Unit}` `{Index}` `{Date}`. A figure writes a file set per observation ([Exported figure names](file-formats.md#exported-figure-names)): `{Plot}` is its id, `{Unit}` the observation's short label (`su12`, `ch7`, `dataset`), `{Index}` its number, and `_<Unit>` is added when the pattern names neither ([Figures in an export](EphysAnalysisConfig.md#figures-in-an-export)). **{x}** adds a token | `{Name}_{Plot}` |
| **Resolution (dpi, PNG)** | the PNG resolution (`Export.Dpi`) | 150 |
| **Overwrite existing** | off: a page whose files all exist is kept, not written again. Its row in the results says how many pages were kept (*2 kept: files on disk from an earlier run, not overwritten*), and the report shows the page as this run draws it, its kept files listed apart (*Kept from an earlier run*) | on |
| **Size (cm)** | the figure's width and height (a page of many tiles is made taller; a figure's page is this size as it is, however many panels it holds); a figure with a [size of its own](#the-page-a-figure-is-exported-on) keeps that | 18 × 12 |

**Report** (the config's `Report` section):

| Control | Meaning | Default |
| --- | --- | --- |
| **Write a report**, format | *HTML (one self-contained file)*, *PDF (multi-page)* or *HTML and PDF* | on, HTML |
| **Title**, **{x}** | `{Name}` = the config's name, `{Date}` = today. **{x}** adds one | `{Name}` |
| **Folder**, **{x}**, **Browse...** | folder tokens as above | `{OutputRoot}\analysis` |
| **File name**, **One per dataset** | `.html` / `.pdf` is added; one report per dataset is named `<FileName>_<dataset>` | `analysis_report`, off |
| **HTML images**, **Resolution (dpi)** | PNG (base64) or inline SVG in the HTML; the PNG resolution, for a page whose PNG the figure files do not hold (with png ticked above, the HTML embeds the PNG the run just wrote, at its dpi, rather than write the page again; never a kept file of an earlier run) | png, 110 |
| **Summary tables**, **Figure parameters**, **The config** | what the report holds besides the figures | all on |
| **Order** | *By figure (a figure's units together)*: each figure with all its observations in turn; *By unit (a unit's figures together)*: each unit, channel or the dataset under a heading, with all the figures drawn for it in turn ([Report order](EphysAnalysisConfig.md#report-order)) | by figure |
| **Per page**, paper, orientation | figure pages on one sheet, 1 to 16; *Letter* or *A4*; *Best fit*, *Portrait* or *Landscape*. 1 gives each page its own, at the size it was drawn. More puts up to that many on each sheet of the PDF, in the rows and orientation that draw them largest, all at one scale and never enlarged, and sets them side by side in the HTML ([Figures per page](EphysAnalysisConfig.md#figures-per-page)) | 1, Letter, Best fit |

#### Tokens from the {x} button

The figure **Folder** and **File names**, and the report's **Title** and
**Folder**, each have a **{x}** button at their right, as the Figures tab's
labels do ([label variables](#label-variables)). It opens a menu of the
tokens that field takes (`figureFileTokens`), each with what it is and its
value now: a folder's for the active dataset, a file name's for the figure in
the Figures tab's editor and the observation picked over its preview, as a run
would fill them (*{Unit}   The unit's or channel's short label   (now: su12)*).
The one picked goes into the text where that field takes it, and counts as
typed:

| Field | Where a token goes |
| --- | --- |
| **File names** | at the end, after a `_`: `{Name}` and **{Plot}** give `{Name}_{Plot}` |
| **Folder** (both) | `{Name}` and `{Date}` at the end, as a subfolder: `{OutputRoot}\analysis\{Name}`. `{OutputFolder}`, `{OutputRoot}` and `{Root}` are whole folders: one goes at the start, in place of the one there (`{OutputRoot}\analysis` becomes `{OutputFolder}\analysis`), or in place of a full path such as `D:\out` |
| **Title** | at the end, after a space: `{Name} {Date}` |

The report's **File name** takes no tokens, so it has no button.

**Running**:

| Button | Effect |
| --- | --- |
| **Validate** | lists the config's issues (Section, Field, Severity, Message) in the table; errors stop a run. A problem of a figure whose **Enabled** box is off is listed as a warning (*this figure is off: it is not drawn*) and stops nothing; a run's own warnings leave it out. **Double-click a row** to go to the setting it is about: a Source issue to the Data tab's box, a Defaults issue to the Alignment tab, an Export or Report issue to its box, a Figures issue (`<figure>.<panel>.layers(2).source`) to the figure, panel and layer on the Figures tab, with the section or row of the editor that holds it |
| **Plan** | (stops, with an alert to press **Scan**, while the datasets listed are not the scan of the source the Data tab shows) one row per ticked dataset and [figure](#figures-tab) (Dataset, Subject, Date, Plot, Kind, Source, Enabled, Reason): `Plot` its id, Kind `figure`, Source what it is drawn for (`unit`, `channel` or `dataset`), Enabled whether it will run, the Reason, why not ([skip reasons](#why-is-my-figure-skipped): no sorted units, no LFP extract, no line X, ...), and **WhatToDo**, the reason in plain words with what to do about it (*No LFP signal: switch on LFP in the pipeline's Signals tab and run it*); a double click on a row shows that figure, and its dataset, on the Figures tab; then one row per [session figure](#sessions-in-the-figures-tab) (Dataset `sessions: all`, or `sessions: <subject>`; a figure with *Across datasets* ticked is listed there and not per dataset). Every figure is listed, enabled or not. Cheap: no signals or spikes are loaded, so a unit filter or channel list that leaves nothing to draw shows only when the figure runs. The status bar counts the rows that will draw: *"Plan: 4 of 6 figure run(s) and 2 of 2 session figure run(s) will draw."* (a row whose Dataset starts `sessions: ` is a session figure run; the session part is left out when the plan lists none) |
| **Test report** | a spot check of one unit (or channel): every enabled figure of the active dataset, drawn for the unit or channel picked over the Figures tab's preview only, and the figures of the dataset for the dataset, as an HTML report in a temporary folder that opens in the browser, in the report's **Order**; no figure files ([Figures tab](#figures-tab), **Test report**; **Ctrl+U** there). Off without a dataset or an observation picked, for a figure across sessions or on the probe, and while a run goes |
| **Run** | validates, then runs every enabled figure on every ticked dataset, and then every enabled [session figure](#sessions-in-the-figures-tab) over them, with its progress in the status bar (a bar, the message and **Cancel**, over any tab; nothing is modal): compute, export, report. The run uses the config as it was when you pressed **Run**: you can go on editing meanwhile, and the edits are for the next run (the figures, files, report, run record and the lab database's record are all the config the run started with). So does the plot design: every page of the run is drawn in the design and remembered looks as they were when it started, and a design chosen or a look remembered meanwhile is for the next run. What stops a run before it starts is an alert that names the first problem and takes you to the tab that fixes it: a source changed since the scan, or a config naming datasets the last scan did not list (the Data tab: press **Scan** first), a config error (the first one, on the Export tab's table), no dataset ticked or no project root (the Data tab). The config's warnings do not stop it: when it starts, the table lists them, the Log has each one, and an alert names them, those about where the files go first (*the datasets' pages get the same file names: a run writes the first dataset's and leaves the others' unwritten*), while the window stays usable, **Cancel** included; the status bar repeats the count when it ends. A warning about figure files counts only when the run writes them, one about the report only when it writes one. A run that fails part way still fills the results table with the rows it finished and says which dataset it stopped on. A figure is drawn once per observation (a unit, a channel or the dataset), a page each, and the status bar names the observation (`<dataset>: <figure> (3/12)`) and, once 1% of the run is done and 5 s have passed, the time left (`<dataset>: <figure> (3/12) · about 4 min left`); writing the report shows its sections and pages (*Writing the report: page 3/12*) in a share of the run of its own. A failing figure is an error row (its files those of the pages it wrote before it failed; a canceled one's likewise) and the rest still run. Two recordings whose figure files would have one name (no `{Name}` in the folder or file name) do not write over each other: the second row says *not written: this run already wrote a file at that path*. **File → Generate selected figure** is this run for one figure alone, with no report ([Figures tab](#figures-tab)); its rows land in this table |
| **Workers** | right of **Cancel**: how many process workers draw and write a run's pages (Parallel Computing Toolbox; `EphysAnalysisRunner.Workers`). They start once a run has 20 pages, which takes about half a minute once, and stay open for the next runs; the figures are computed here meanwhile, and the status bar shows `<dataset>: <figure> drawing page 3/12` while it waits for them. 0 draws every page in this MATLAB. Each worker takes about 1-2 GB of memory. 4 by default, remembered (preference `ReportWorkers`) |
| **Cancel** | stops before the next figure observation; what is left (the rest of that figure's observations too) is *canceled*. It also stops a Generate selected figure, which is a run, and the Figures tab's **Redraw All** |
| **Open report**, **Open figure folder** | after a run: the report files written, and the first dataset's figure folder. After a run with session figures the button's tooltip names the sessions folder (`Export.SessionsFolder`) too; the button itself still opens the first dataset's folder. After a run that stopped with an error, **Open report** opens only a report that run wrote before it stopped (off when there is none) and **Open figure folder** is off; the results table lists the files it wrote |

The results table has one row per dataset and figure: `Dataset`, `Subject`,
`Date`, `Plot`, `Kind`, `Status` (`done`, `skipped`, `error`, `canceled`), `Message`,
`Files`, `Seconds`. A figure's row has `Kind` `figure` and, when it is done,
`<n> observation(s)` as its `Message` (with **Overwrite existing** off, and
`; <k> kept: files on disk from an earlier run, not overwritten` when some
pages' files were there already) and every observation's files in `Files`;
it is `skipped` with the reason, or with `no observation` when its unit filter or
channel list leaves nothing. The label above it counts each status. A session figure's
rows read `sessions: all` (or `sessions: <subject>`, or `sessions: <subject> /
<trial group>`) in the `Dataset` column, with the Subject and Date blank, and
list its figure files and, with `Export.Data.Enabled`, its data file.

### Log tab

What the scans, previews and runs reported, one time-stamped line each
(the last 2000 lines are kept): the datasets found, each figure done with its
file count and time, the figures skipped with the reason, a version 1 config's migration notes, failures with the
error, and the report files written.

### Favorites

A plain star (on or off) marks a dataset, a channel or a sorted unit you want
to find again. Stars are kept **beside the data**, one small file per dataset,
`<Name>_favorites.json` in its output folder (where its `<Name>_*.mat` outputs
are; [the file](file-formats.md#favorites-name_favoritesjson)), so they travel
with the data to the lab's share, another PC or another user, and the config
holds none. **Scan** reads them; each toggle writes its file at once, and keeps
the stars someone else set in it since.

| Where | What it stars |
| --- | --- |
| Data tab, **★** column | the dataset of that row |
| **☆** right of **Dataset** (Alignment and Figures tabs) | the active dataset |
| **☆** right of **Observation** (Figures tab) | what the preview shows: a sorted unit, a channel (a detection channel is starred as its recording channel, so the star shows on its LFP, MUA and SPIKE channels and on its detections alike), or the dataset for a figure of the dataset |

A unit's star belongs to the **sort** it was set on: the file records the
sorting folder (relative to the output folder) and the size of its
`spike_times.npy` with the cluster ids. When the dataset is sorted again --
into another folder, or over the same one with other spike times -- the old
stars stay in the file but mark none of the new sort's units, so a star never
jumps to another unit; curating in phy keeps `spike_times.npy`, so units it
leaves alone keep their stars (merged or split units get new ids and none).

Starred items start with **★** in the Dataset and Observation drop-downs and
are ticked in the Data tab's **★** column. **Favorites** (Alignment and Figures
tabs) lists every star of the scanned datasets, in dataset order: *subj1_day1*,
*subj1_day1 · channel 5 · 850 µm*, *subj1_day1 · unit 12 · su · ch 5 · 850 µm*.
A unit's class, channel and depth and a channel's depth show once its dataset
has been opened this session (its units and probe map are then in memory;
nothing is read just to label the list), so a dataset not opened yet lists
*subj1_day1 · unit 12* until you open it. Type in the filter field
left of it to narrow the list as you type (every word must appear, in any
case: *day2 unit*). Picking an entry makes its dataset active; a unit or
channel is then picked in the Figures tab's **Observation** list when the
selected figure observes that kind -- drawn at once on the Figures tab, waiting
for it from the Alignment tab -- otherwise the status bar says why it is not
(the figure observes something else, or its Observations filter leaves it out).

A figure across sessions marks a matched observation **★** when it is starred
on any of its sessions (for a site, any unit on it). **Starred only** in the
Observations section draws a figure for the favorites alone, and the report
captions say how many observations are starred (*12 observations (sorted
units; 3 starred)*) or that the figure keeps the starred only. A star set or
cleared puts the preview of a **Starred only** figure on the probe *Out of
date*, since its tiles are the starred ones.

A dataset whose output folder cannot be written (a read-only share, a folder
that is gone) keeps its stars as they were: the toggle goes back and the status
bar and the Log say why. A favorites file that cannot be read gives no stars
and is never written over (the Log names it). Reports and data exports carry
the stars ([Favorites in exports](EphysAnalysis.md#favorites-stars)). Scripts
read and set them with `DatasetFavorites`. The pipeline app does not show them
yet.

### Notes

A note is free text you keep with a dataset, a channel or a sorted unit: what
went wrong in the session, why a channel is noisy, what a unit looked like.
Like the stars, notes are kept **beside the data**, one small file per dataset,
`<Name>_notes.json` in its output folder
([the file](file-formats.md#notes-name_notesjson)), so they travel with the
data and the config holds none. **Scan** reads them; the notepad writes them.
Opening a note reads the file again, and writing one changes that note only, so
notes written meanwhile in the pipeline app or on another computer are kept.
The pipeline app's Project tab shows and edits the note on the dataset itself
in its **Notes** panel ([Dataset notes](EphysPipelineApp.md#dataset-notes)).
They are not phy's notes: the pipeline app's Review tab writes those into
`cluster_notes.tsv`, a file of the sort's own.

| Where | What it opens |
| --- | --- |
| Data tab, **✎** column | the note of that row's dataset (the row becomes the active dataset) |
| **✎** right of the **☆** of **Dataset** (Alignment and Figures tabs) | the active dataset's note |
| **✎** right of the **☆** of **Observation** (Figures tab) | the note on what the preview shows: a sorted unit, a channel (a detection channel's note is its recording channel's), or the dataset for a figure of the dataset |

Each opens the **notepad**, a small window that stays above the app. It names
what the note is on (*subj1_day1 · unit 12*), holds the note in a text box and
says under it where the note is kept and when it was last written. It follows
the button that opened it: pick another dataset, or another observation (with
**<** and **>** too), and it moves there, so you can step through the units of a
dataset writing a line on each. When there is nothing to move to (the dataset
you pick lists no observation for the figure), it stays on the note it shows,
named at its top. The note is written when you leave the box,
press **Save** (or Ctrl+S), move to another note or close the window (or Esc):
nothing is lost by moving on. Empty the box to remove a note.

A unit's note belongs to the **sort** it was written on, as a star does: a new
sort shows none of the old notes on its units, but keeps them in the file, and
**Search notes** still finds them. A button with a note is **yellow**, with the
note's first line in its tooltip; datasets, units and channels with a note
show **✎** in the Dataset and Observation drop-downs (after any **★**), and the
Data tab's **✎** column marks the datasets.

**Search notes** (the toolbar) opens a window over every note of the scanned
datasets: on them, their channels and the units of their sorts. Type in its
search field and the list keeps the notes holding every word, in any case, in
the dataset's name, what the note is on (*unit 12*) or its text, as you type.
The **Note** column shows the line holding the first word; pick a row to read
the whole note under the list. **Go to** (or a double-click) opens the note's
dataset: it becomes the active dataset, and a unit's or channel's note picks
that unit or channel in the Figures tab's **Observation** list when the figure
selected there observes that kind (as **Favorites** does; the status bar says
why not, otherwise). A note on a unit of an older sort goes to its dataset only.
**Edit note** opens the note picked in the notepad, which then stays on it.

A **Scan** makes the notes' objects again; the notepad that is open first has
its note written, then moves onto the new object of the same file, so a note
written from the pad and one written from the app are both kept.

A note that cannot be written (a read-only share, a folder that is gone) stays
in the notepad's box, and the line under it says why; closing the window then
asks for a second close before the text is dropped. A notes file that cannot be
read cannot be edited (the Log names it) and is never written over. Scripts
read and write notes with `DatasetNotes`.

## Panel types

A figure's panels are of the nineteen types of `EphysAnalysisConfig.panelTypes()`;
the Figures tab's **New panel** window offers all of them, each with a small
representative plot, and the Analysis,
Display and Axes sections show the rows of the selected panel's type
([The panel type's rows](#options) above).

| Type (label) | Draws |
| --- | --- |
| `raster` (Raster) | a row per epoch for the observed unit, by trial group, with event marks |
| `psth` (PSTH) | the peri-event rate per trial group, overlaid or stacked, with an auROC baseline option |
| `continuous` (Continuous signal) | the epochs' mean of each LFP, MUA, SPIKE or AUX channel, or CSD point, with an error band |
| `heatmap` (Heat map) | units or channels (or one unit's epochs) by time in color |
| `waveforms` (Unit waveforms) | the observed unit's waveform, or every unit at its place on the probe |
| `probemap` (Probe map) | a value per probe site |
| `corrmap` (Unit correlation) | the pairwise correlation of the units' per-epoch rates |
| `rate` (Firing rate) | the rate in each epoch window per trial group: bars, boxes or points |
| `tuning` (Tuning curve) | the rate against a trial parameter, a curve per series |
| `spectrum`, `spectrogram`, `coherence` | multitaper power, spectrogram and coherence (Chronux) |
| `itpc` (Phase coherence (ITPC)) | the inter-trial phase coherence of a channel over the epochs, by frequency or over time and frequency (a coherogram), with the level random phases stay under |
| `eventTrace` (Event traces) | digital or derived lines as a logic analyzer shows them: a row per line, bars or a logic level from each onset to its offset, epochs overlaid or a sub-row each |
| `trialDist` (Trial distribution) | one value per trial (a delay, duration, count or parameter: its layer's [measure](#the-trial-measure-window)) by category, as a swarm, box, violin, points or a line, with group tests |
| `trialHist` (Trial histogram) | the distribution of one value per trial, per series: bars, an outline or the cumulative distribution |
| `trialScatter` (Trial scatter) | one value per trial against another, per series: points, fits and correlations, marginal histograms |
| `strf` (STRF (TORC / DMR)) | a unit's spectrotemporal receptive field from TORC or dynamic moving ripple stimuli (stimgen), its ripple transfer function and best ripple, or a DMR's conditioned response histogram, with its energy, phase-locking index, SNR and the comparison of two sets (DMR against ripple noise, say) |
| `legend` (Legend) | no data: the figure's legend in a panel of its own |

What each draws, its layers and its options are on the config page
([Panel types](EphysAnalysisConfig.md#panel-types),
[Panel options](EphysAnalysisConfig.md#panel-options)); how the numbers are computed:
[Compute](EphysAnalysis.md#compute). A figure of any of these panels can also be
laid out on the probe, its panels a small tile at each unit's or channel's site,
one page per dataset ([Probe layout in the Figures tab](#probe-layout-in-the-figures-tab)):
that is a figure's setting, not a panel type.

<!-- wiki: ![A unit's raster over its PSTH, groups by Depth](images/analysis-example-unit-card.png) -->

<!-- wiki: ![A heat map of the units' response, one tile per Depth group](images/analysis-example-heatmap.png) -->

<!-- wiki: ![Unit correlation matrices, one per Depth group, on the blueWhiteRed scale](images/analysis-example-corrmap.png) -->

## Menus

| Menu | Item | Effect |
| --- | --- | --- |
| File | **New config** (Ctrl+N) | an empty default config |
| | **Open config...** (Ctrl+O), **Open recent** | an analysis config JSON; the last 8 are listed (one not found now, on a share not mounted at the moment, say, stays in the list gray as *<file> (not found)* and cannot be picked; it is listed normally when the file is back). The config's load warnings (dropped unknown fields; for a version 1 file, the notes of its migration to figures) go to the status bar and, one line each, to the Log tab; the status bar's first line then reads *config version 1: N of M plot(s) and ... migrated to figures; saving writes version 2*, and saving writes version 2 ([Loading a version 1 config](EphysAnalysisConfig.md#loading-a-version-1-config)) |
| | **Save config** (Ctrl+S), **Save config as...** | writes the config JSON. The first save offers `analysis/analysis_configs` when that folder exists, else the `analysis` folder |
| | **Generate script → Compact (loads the saved config)...** | a short script that loads the saved JSON and runs the runner; unsaved changes are saved first (it asks) |
| | **Generate script → Standalone (every setting written out)...** | a script that needs no config file and never uses the runner ([Scripts](EphysAnalysis.md#scripts)) |
| | **Open pipeline app** | launches `EphysPipelineApp` |
| | **Lab Database...** (Ctrl+Shift+D) | the Database window: the [lab database](database.md) on this computer |
| | **Close** | asks about unsaved changes at once; once answered, the window disappears, then a preview computing is canceled, the preferences and the note in the notepad are written, and the app closes. A step that fails (preferences that cannot be written, say) is a warning and the others still go: the window is deleted whatever happens, and a **Close** stopped before the window is hidden (Cancel, a **Save** that fails) leaves it open to close again. During a run, **Close** cancels the run and hides the window; the run ends as any canceled one (its finished figures, report and records are written), and the window closes then (`CloseWhenRunEnds`) |
| Edit | **Undo** *edit* (Ctrl+Z) | takes back the last edit of the figures ([Undo and redo](#undo-and-redo)); the item names it (**Undo Add panel**, **Undo Bin width (ms)**) and is grayed with nothing to undo, or off the Figures tab |
| | **Redo** *edit* (Ctrl+Y, Ctrl+Shift+Z) | does the last edit undone again; grayed with none |
| | **Apply last change to figures...** (Ctrl+Shift+A) | offers the last edit of the figures to the other figures or panels that can take it ([Apply a change to other figures](#apply-a-change-to-other-figures)); on with Undo while that edit has something other figures can take. The Figures tab's **Apply last change...** button, at the top of the settings column, does the same |
| | **Reset panel options to defaults** | the selected panel takes its type's default options, as one undo step, and the options remembered for its type are forgotten ([Remembered panel options](#remembered-panel-options)) |
| | **Forget remembered panel options** | new panels start from their types' defaults again; no panel changes |
| Design | the designs | Default, the built-in designs, then yours (*(mine)*); the one chosen is ticked. Picking one redraws every figure on screen in it ([Plot designs](EphysAnalysis.md#plot-designs)); the Figures tab's **Design:** lists (the preview's, and the Look section's **Design and looks**) are the same choice |
| | **Save the preview's look as a design...** | asks for a name and a description, saves the Figures tab's figure preview's look in your designs folder (read per panel type) and picks it (asks before replacing one of yours) |
| | **Import a design file...** | copies a design `.json` into your designs folder and picks it |
| | **Delete one of my designs** | deletes the file of the one picked (asks first); Default is chosen if it was |
| | **Open my designs folder**, **Keep my designs in...** | opens the folder; or keeps your designs in another, such as one the lab shares |
| | **Data tip fields...** | what the data tips of every figure show ([Data tips](#figures-tab)): a check box per field; your preference |
| Help | **Help for this tab** | the wiki page of this app, at the section of the tab shown (`helpURL`) |
| | **Keyboard shortcuts and right-click menus** | a window listing every key of the Figures tab, as the **?** button over its editor does ([Keyboard](#figures-tab)), and what the right-click menus do (the preview, the datasets table, the Template list) |
| | **Label variables** | a window listing the variables a label may use (`{Line}`, `{Response}`, ...): what each means, an example and its value on the figure previewed ([Label variables](#label-variables)) |
| | **Documentation home**, **App guide**, **Analysis quick start**, **Analysis configs** | the wiki's Home, the page made from [analysis-app-guide.md](analysis-app-guide.md), [Quick start](#quick-start) on this page, the page made from [EphysAnalysisConfig.md](EphysAnalysisConfig.md) |
| | **Lab Database Help**, **Help: the lamp**, **Help: the Database window** | the wiki page made from [database.md](database.md); the lab database client's own wiki about its lamp and its window |
| | **Report an issue on GitHub...**, **Request a feature on GitHub...** | compose a GitHub issue from this session and open it prefilled ([Reporting an issue](#reporting-an-issue)) |
| | **Report a figure template issue...**, **Request a figure template feature...** | the same window about [figure templates](#figure-templates): titled *Figure templates:*, sending the system info, the template picked (its file) and the Log tab |
| | **About EphysFigGenApp** | the version and git commit of the code, the repository folder and the MATLAB release; **Copy** puts them on the clipboard |

The title shows `*` while the config has unsaved changes; closing, opening
or starting a new config asks to save them.

## Reporting an issue

**Help → Report an issue on GitHub...** and **Help → Request a feature on
GitHub...** compose a GitHub issue from the session you are in. Both open the
same dialog as in the pipeline app
([Reporting an issue](EphysPipelineApp.md#reporting-an-issue) there says how the buttons and
the address work): a title, a box for what happened (or what you would like
the app to do), tick boxes for what to send with it, and a preview of the
whole report exactly as it will be sent.

| Ticked | What it sends |
| --- | --- |
| System info | MATLAB release and platform, OS, compute threads, memory, GPUs, the installed toolboxes, the version of the code with its git commit, branch and whether it has uncommitted changes, and the repository folder |
| Analysis config | the working config as the controls hold it now (name, file, unsaved edits, source and its roots, how many figures, how many enabled, how many across sessions and how many on the probe, dataset counts, active dataset, selected tab, whether a run is going) and the whole config as JSON, written the way **Save config** writes it — **this carries your file paths** |
| Log tab | the last 60 lines of the Log tab, saying how many lines it had; a failed run's message is there |

A bug report starts with all three ticked and a feature request with only the
system info; untick anything you would rather not send. Nothing is filed until
you submit the form on GitHub.

Scripted, `app.issueReport("bug")` returns the same report (name-value
`Description`, `System`, `Config`, `Logs`, `MaxLogLines`) and
`app.issueURL("bug", title, body)` the prefilled address.

## Toolbar

Under the menu bar, the most used commands as icons, each calling the same
method as its menu item or tab button. A tool's tooltip names the menu
item's shortcut, if it has one (Ctrl, or Cmd on a Mac). In groups:

| Tool | Same as |
| --- | --- |
| New config, Open config, Save config | File (Ctrl+N, Ctrl+O, Ctrl+S) |
| Undo, Redo | Edit → **Undo** (Ctrl+Z) and **Redo** (Ctrl+Y) of the figure editor ([Undo and redo](#undo-and-redo)): the tooltip names the step (**Undo Add panel (Ctrl+Z)**), and a tool is on and off as its menu item, so on the Figures tab with a step to take |
| Scan for datasets | the Data tab's **Scan** |
| Search notes | opens the **Search notes** window over the notes of every scanned dataset ([Notes](#notes)) |
| Preview the selected figure | the Figures tab's **Preview**: shows the Figures tab first and lists the selected figure's observations, then previews the observation picked on the active dataset (a session figure over its datasets) with the preview forced, as **Preview** does; on the Figures tab it only redraws |
| Validate config, Plan, Run, Cancel run | the Export tab's buttons; Validate, Plan and Run show the Export tab first, where they list what they find. Cancel run also stops **File → Generate selected figure** and the Figures tab's **Redraw All** |
| Open the last run's report, Open the last run's figure folder | the Export tab's **Open report** and **Open figure folder** |
| Open pipeline app | File → **Open pipeline app** |
| Help for this tab | Help → **Help for this tab** |

Validate, Plan and Run are off while a run goes (a Generate selected figure included), and
Cancel run is on only then (and while Redraw All goes), as on the Export tab; the report and figure-folder tools come on when
a run has written a report or figures. The icons are
`analysis/icons/toolbar/<Tag>.svg`.

### Button icons

The buttons of the tabs show an icon left of their name, in the toolbar's
style, so an action is known at a glance: a plus adds, a bin removes, two
sheets duplicate, arrows move up and down, a folder browses, a funnel
filters, a pencil edits, an eye previews, circling arrows redraw, a play
arrow runs, a square stops. On a colored button (blue, green, red) the icon
is white. Each section of the Figures tab's editor has an icon of its own
in its header, left of its arrow (a target for Observations, a stack for
Layers, Σ for Analysis, a palette for Design and looks, ...). Where a row is
tight, a button shows its icon alone and its tooltip names it: the template
row's **Save as...**, **Update**, **Remove**, **Import...** and
**Export...**, and the **Export preview** under the preview.

## Outputs

A run writes, for each ticked dataset and enabled figure:

- **Figure files**: one file per observation and format in the Export folder, by
  default `<output root>\analysis\<Name>_<figure id>_<unit>.png` (and `.svg`),
  beside the report;
  a figure with one observation, such as a dataset's heat map, is
  `<Name>_<figure id>.png`. Each page is drawn into an invisible classic figure of
  the export size, as tall as the figure's rows need.
- **The report**, by default `<output root>\analysis\analysis_report.html`,
  over every dataset (or one per dataset). The HTML is one self-contained
  file with a contents list, each dataset's summary tables and every figure
  with its caption, parameters and links to its files; the PDF has a title
  page, a summary page per dataset (more than one when its text is long) and every figure as vector pages
  ([Report files](file-formats.md#report-files)).
- **Session figures**, for each enabled [session figure](#sessions-in-the-figures-tab): one
  file per matched observation and format in the sessions folder
  (`Export.SessionsFolder`, by default `<output root>\analysis\sessions`), named with
  the file-name pattern, `{Name}` being the facet (`all`, or the subject), by default
  `all_<figure id>_site_ch7.png`, plus `_<trial group>` for a figure per trial group
  ([Exported figure names](file-formats.md#exported-figure-names)). The report gets an
  *Across sessions* section after the datasets: a table of the sessions and these
  figures.
- **Session figure data**, when `Export.Data.Enabled` is on: one `.mat` file per
  session figure in `Export.Data.Folder` (by default
  `<output root>\analysis\data\all_<id>.mat`; [format](file-formats.md#session-figure-data-mat)).
- **A run record**, `<report folder>/analysis_runs/<runId>_<name>.json`: the
  config, the code version, the machine and the results
  ([Run records](file-formats.md#run-records)); also for a run that stops
  with an error (`outcome` `failed`, the error), which the lab database
  records as failed. With the lab database on, the Log tab says what the run's
  record holds and which files it left out (under no mapped storage root;
  kept from an earlier run).

Each figure's caption says what it shows, e.g. *unit_card: 12 observations (sorted
units: su, mua) of RAT1_260918; panels: raster, PSTH; aligned to Stim onset; window
[-0.2 0.8] s; groups by Depth.* The reports print it under each figure.

The app never changes the pipeline's outputs or manifests. The only file
it may write beside them is the units' quality-metrics cache
(`quality_metrics.json` in the sorting folder), when a figure keeps good
units only.

## Preferences

Group `EphysFigGenApp`, kept through [`AppPrefs`](../pipeline/AppPrefs.m): MATLAB preferences, or the file
named by the environment variable `EPHYS_APP_PREFS_FILE` (the tests' temporary store). Everything else
is in the config.

| Preference | Meaning |
| --- | --- |
| `FigurePosition` | window position and size |
| `LastConfigFile` | the last config file opened or saved (**New config** leaves it): reopened at launch, and the config the app starts from when opened on a folder |
| `RecentConfigs` | File → Open recent (8) |
| `ScriptFolder` | where Generate script offers to save |
| `PreviewMaxMB` | signal extracts larger than this (default 500 MB) are previewed only with the Preview button. Set it with `AppPrefs.setpref('EphysFigGenApp', 'PreviewMaxMB', 1000)` before opening the app |
| `FigureAutoRedraw` | the Figures tab's Auto slider, 0 to 1: 0 off, 1 every edit redraws; between, an edit redraws when that takes under 2 s x T / (1 - T) (0.5, the default when not set: 2 s) |
| `FigureGroupBy` | how the figure tree groups (`observe`, the default; `status`; `none`) |
| `FigureGroupsCollapsed` | the figure tree's collapsed groups, by key (`observe:unit`, `status:Off`, ...); the selected figure's group opens whatever is kept |
| `FigureSectionsCollapsed` | the figure editor's collapsed sections (Annotations, Style, Sessions and Probe layout start collapsed; Design and looks starts open) |
| `FigureSupersectionsCollapsed` | the figure editor's collapsed supersections (`figure`, `panel`, `look`; all start open) |
| `ApplyTicked`, `ApplySeen` | **Apply to figures**: the figures and panels ticked when it was last shown, and every one it has listed (`<figure id>`, `<figure id>/<panel id>`; one never listed is ticked) |
| `ApplyReplot` | **Apply to figures**: its **Replot the changed figures now** box (off by default) |
| `PanelOptions` | the options last set on a panel of each type, a struct by type (`psth`, `raster`, ...) of the options set: what a new panel starts from ([Remembered panel options](#remembered-panel-options)) |
| `FigureAlignBy`, `FigureAlignTo`, `FigureAlignGap` | Arrange's align bar: what it lines up (`box`, `axes`, `labels`), to what (`selection`, `first`, `page`), and Space's gap (`[]` even gaps, or a struct `value`, `units`) ([Lining panels up](#lining-panels-up-and-spacing-them-evenly)) |

The aesthetics editor keeps two more groups: `PlotAesthetics`, your
remembered rules, one per panel type (`psth`, `raster`, ...), one for `figure` and one per Chronux result kind, and
`PlotAestheticsDialog`, its **Remember** box and where it last remembered
(`Remember`, `Scope`). The plot designs keep `PlotDesign`: the design
chosen (`Design`) and your designs folder when you chose one (`Folder`); the
figure templates keep `FigureTemplate`: your templates folder when you chose
one (`Folder`). The data
tips keep `FigureDataTips`: the fields they show (`Fields`, the keys of
`FigureDataTips.fields`; missing = the defaults).

## Why is my figure skipped?

The runner's `figureSkipReason`, shown by the preview, Plan and the results (it
checks the figure, then each panel and enabled layer; a layer that cannot be drawn
is noted in its panel and the rest is drawn). The reasons below are the short,
exact words (the runner, the tests and generated scripts compare them); the
app shows each in plain words with what to do about it (`figureSkipRemedy`):
the preview's line, Plan's *WhatToDo* column and the results' *WhatToDo* column:

| Reason | Cause | Fix |
| --- | --- | --- |
| disabled | the figure's **Enabled** box is off (Generate selected figure and the preview still draw it) | tick it |
| no sorted units | the sorting folder holds no sorted units | sort the dataset, or associate its sorted-output folder ([Sorting](EphysPipelineApp.md#sorting)) |
| no detected spikes | the spikes file has no threshold detections | run the Spikes step ([Spikes](EphysPipelineApp.md#spikes)) |
| no CSD extract | the Signals step did not write the CSD: it is not switched on, or the dataset's probe has no column of 3 or more sites | switch on CSD in the pipeline's Signals tab and run it ([Signals](EphysPipelineApp.md#csd-current-source-density)); the app says *No CSD: switch on CSD in the pipeline's Signals tab and run it (a dataset whose probe has no column of 3 or more sites gets none).* |
| the CSD's points lie between the sites | a CSD layer follows a unit or a channel by its recording channel, and the CSD was estimated every N µm (or a layer follows an observed CSD point between sites) | make the layer fixed and number its points, or estimate the CSD *at the electrode sites* ([The CSD](#the-csd-in-the-analysis-app)) |
| the magnitude aggregate (or transform) has no meaning for the CSD's points | a CSD layer set to *their vector magnitude*, or a panel with the *magnitude* transform drawing a CSD layer | draw the points *each* (or their mean), with no transform or *rectify* |
| no LFP extract (MUA, SPIKE, AUX) | the Signals step did not write that signal | enable it in the pipeline's Signals step and run it ([Signals](EphysPipelineApp.md#signals)); the app says *No LFP signal: switch on LFP in the pipeline's Signals tab and run it.* |
| no paired trials | trial scope, the `Trial` line, a filter / response / trial list / group-by, an event or stop shifted by a trial parameter, or a tuning panel, on a dataset without paired trials | approve the pairing on the pipeline app's [Trials tab](EphysPipelineApp.md#trials) and write the behavior file; or align in recording scope without a selection |
| no line X | the event or stop line, or a line a raster or events layer marks, is not among the dataset's lines (in trial scope: among the lines seen in its trials) | check the line names on the Data tab |
| no trial parameter X | a group-by, shift-by, tuning, series or raster-sort parameter the trials lack | pick one from the dataset's parameters |
| no probe map | the manifest names no probe file and the dataset has no sort whose channel map could stand in (probe map and unit waveforms in the probe layout) | assign a probe on the pipeline app's [Probe tab](EphysPipelineApp.md#probe) |
| AUX has no recording channel: bind it to fixed channels | an AUX layer follows a unit, or a channel of another signal | make the layer fixed (the editor does so when the layer's source or the panel is edited) and name its channels, or leave them blank for every AUX channel |
| Chronux is not on the path | a spectrum, spectrogram or coherence panel | put `toolboxes/chronux` on the path |
| *The envelope of a TORC (or DMR) is rebuilt by stimgen.TORC, which is not on the MATLAB path* | an STRF panel | put stimgen's root (the folder holding `+stimgen`) on the path |
| *No stimulus file is named*, *... has N onsets of Stim ... but the presentation log ... holds M presentations*, *Onsets k and k+1 ... differ by ..., more than the tolerance* | an STRF panel whose log does not describe the run on this dataset | name the run's log; narrow the panel's event reference (its time range) to that run's part of the recording; check the stimulus line |
| no observation | the figure's unit filter or channel list leaves nothing on this dataset | loosen the Observations section |

A [session figure](#sessions-in-the-figures-tab) is skipped, in Plan and the preview, when
(`figureSessionSkipReason`): it is *disabled*; *X panels are not merged across
sessions* (probe map, unit correlation, power spectrum, spectrogram, coherence, phase coherence or STRF);
*an auROC baseline is not merged across sessions*; with *Mapping*, there is
*no mapping file* or the *mapping file is not found*; or *fewer than N
session(s) can draw it*, followed by each session that cannot and its own
reason from the table above (`session label: no sorted units`). A session
figure that passes can still draw nothing when no site or cell reaches
**Min. sessions**.

A figure that is not skipped can still fail when it runs, e.g. *no Stim onset
event is left after the selection* or *none of the N events makes a usable
epoch (M with a window outside the recording)*: the message is in the
results, on the Log tab and in the report.

## From the command line

Every open app has a console, `app.Plots` (a `PlotConsole`), that changes its
figures from the command window or a script. It does what the Figures tab's
editor and the right-click [aesthetics editor](EphysAnalysis.md#plot-aesthetics)
do, by typing: each change goes into the app's config as one step of
[Undo](#undo-and-redo), the preview follows, and **Save**, runs, reports and
generated scripts take it like any other edit.

### Start here

With the app open, type these lines in the command window, one at a time.
They are written for a *Raster over PSTH* figure that is first in the app's
list (its panels are `raster_1` and `psth_1`). For another figure, use the
ids and the parts that `p` and `f` list.

```matlab
app = EphysFigGenApp.current();     % the app open now (or keep the handle: app = EphysFigGenApp("D:\EPHYS"))
p = app.Plots;
p                                   % typed alone: the figures, their panels, how many looks each has
f = p.Figure(1);                    % the first figure in that list (or by its id: p.Figure("unit_card"))
f.show();                           % show it on the Figures tab and draw its preview
f                                   % typed alone: its panels and the parts drawn in it
pn = f.Panel("psth_1");             % one panel, by its id (or by its number: f.Panel(2))

pn.rateFill.FaceColor = "red";      % one color: the fill of this PSTH's bars
f.xlabel.FontSize = 11;             % one font size, in every panel: the x labels
pn.rateFill.FaceColor = [];         % forget the color: drawn as the design has it again
```

Each change is one step of the app's undo history, so **Edit → Undo** takes it
back. To make several changes as one step, keep them first:

```matlab
p.Immediate = false;                % from here on, a change is kept, not made
pn.axes.Box = "off";
f.ylabel.FontSize = 11;
p.Pending                           % the two changes kept
p.apply();                          % make them together: one undo step, one redraw
p.Immediate = true;                 % again, each change is made as it is typed
```

`EphysFigGenApp.current()` finds the app by its window, so an app opened
without keeping its handle (from the pipeline app, or `EphysFigGenApp` typed
alone) can be reached; it is empty when no app is open. The sections below
say what each object holds and what can be set.

### The objects

The figures are a tree of objects, as MATLAB's own graphics are. Each one,
typed alone, says what it holds and what can follow it.

| Object | Reached by | Holds |
| --- | --- | --- |
| the console | `app.Plots` | the figures; `Immediate`, `Pending`, `apply()`, `discard()` |
| a figure | `p.Figure("unit_card")`, `p.Figure(2)` (its place in the list), `p.Figure()` (the one shown) | its panels, its parts in every panel, its looks and settings |
| a panel | `f.Panel("psth_1")`, `f.Panel(2)` | the parts drawn in it, its looks and settings |
| a part | `pn.rateFill`, `pn.Part("rateFill")`; one group of it: `pn.rateFill("Go")` | its properties |

A *part* is what the aesthetics editor calls a component: everything a figure
draws with one role. `rate` is the PSTH's line, or the outline of its bars
when they are not filled, `rateFill` the fill of its bars (a new PSTH is
filled bars, so it draws `rateFill`), `sem` its error band, `rasterTicks`
the raster's ticks, `axes` a panel's axes (a raster's are `rasterAxes`),
`xlabel` and `ylabel` its labels,
`tileTitle` its title, `legend` the legend, `plotTitle` the figure's title;
`PlotAesthetics.roles()` lists every role with its name for people, and
`f.Parts` the ones a figure draws. A part
named on a panel is that panel's alone; named on the figure, `f.xlabel`, it is
that part in every panel (and the figure's own parts, such as `plotTitle`).
The *group* is a trial group's label, a tuning series, a channel: what the
legend names.

```matlab
f  = p.Figure("unit_card");
pn = f.Panel("psth_1");
f.Parts            % what the preview draws: a table Panel, Part, Group, Type, Label
pn.rateFill        % the fill of the PSTH's bars: each property, what it takes, as drawn, as remembered
pn.rateFill.Groups % the groups of it drawn
f.Looks            % the looks remembered with the figure
```

`Parts` and a part's drawn values are read from the app's preview of the
figure, so they are blank until the figure has been previewed
(`f.show()` shows the figure on the Figures tab and draws it). A part can be
named and set without a preview: the name must be a role, and the look shows
when the figure draws that part.

### Changing a look

Assign a property of a part. A color is a name, `"#1f77b4"` or `[r g b]`; a
choice is its word or its symbol (`"dashed"` or `"--"`); on / off is `true` /
`false` or `"on"` / `"off"`. Names are matched whatever the case.

```matlab
pn.rateFill.FaceColor = "red";                      % the fill of this panel's PSTH bars
pn.rateFill("Go").FaceAlpha = 0.4;                  % of the trial group "Go" only
pn.rate.LineWidth = 2;                              % the PSTH's line, when it is drawn as one
f.Panel("raster_1").rasterAxes.Box = "off";         % a raster's axes
f.xlabel.FontSize = 11;                             % every panel's x label
f.legend.FontSize = 8;
pn.sem.set(FaceAlpha=0.2, EdgeColor="none");        % several, as one change (the error band)
p.Figure("unit_card").Panel("psth_1").rateFill.FaceColor   % read one: as remembered, else as drawn
```

A property set this way is remembered with the figure as a look, exactly as
the aesthetics editor's **Remember for future figures → This figure** keeps
it: a rule in the figure's `aesthetics`
([Figure fields](EphysAnalysisConfig.md#figure-layout-and-observe-fields)), naming the panel when
the part was reached through one. It is saved with the config, drawn by
runs, reports and generated scripts, listed in the editor's **Remembered**
tab, and counted in the Look section's *remembered look(s)* line.

- A later, wider change replaces an earlier, narrower one: the x label of
  every panel, set after one panel's, replaces that panel's too. A panel's
  own, set after the figure's, wins in that panel alone.
- A value is checked as it is typed: a number outside the range the editor's
  control allows, an unknown choice or text that is no color is an error
  (`PlotAesthetics:BadValue`) and changes nothing. So is a property the
  part's objects do not have (`PlotConsole:NoProperty`: a line has no font).
- A part the preview does not draw is set all the same, with the warning
  `PlotConsole:NotDrawn`: the look shows nothing until the figure draws that
  part. `f.Parts` lists what is drawn. The two that come up first: a PSTH
  drawn as filled bars has no `rate` (its bars are `rateFill`), and a raster
  has no `axes` (its axes are `rasterAxes`; the warning says so).
- `pn.rateFill.FaceColor = []` forgets that look (the part is drawn as the
  [design](EphysAnalysis.md#plot-designs) has it again); `pn.rateFill.forget()`
  every look of that part, `pn.forget()` the panel's, `f.forget()` the
  figure's, as the editor's **Forget**.

### Changing a setting

`Settings` is a figure's or a panel's settings as the
[config](EphysAnalysisConfig.md#figures) holds them, under the config's
names. Read it as a struct; set one value at a time.

```matlab
f.Settings.title = "Unit {unit}";
f.Settings.style.FontSize = 9;
pn.Settings.yLabel = "Rate (sp/s)";
pn.Settings.options.histStyle = "line";
pn.Settings.options.yLimMode = "fixed";
pn.Settings.options.yLim = [0 50];
pn.Settings.rect(3) = 0.9;                % a piece of a setting: the panel's width
```

A name that is no setting is an error (`PlotConsole:NoSetting`), and so is a
value the config refuses: one of the wrong kind
(`EphysAnalysisConfig:BadValue`), or one its validation calls an error
(`PlotConsole:Invalid`, with the message **Validate** would show); a new
warning of the validation is passed on as the warning `PlotConsole:Check`. A
figure that is off is checked as if it were on: **Validate** only warns about
it, but a setting typed for it is refused all the same.
A figure's id, its panels and its looks, and a panel's id and type, are not
set through `Settings`: looks through the parts, the rest on the Figures tab.

### At once, or together

One switch chooses when a change reaches the app.

| `p.Immediate` | A change |
| --- | --- |
| `true` (the default) | is made as it is typed: one undo step, and the preview follows |
| `false` | is kept: nothing changes in the app until `p.apply()` |

```matlab
p.Immediate = false;
pn.rateFill.FaceColor = "black";
pn.axes.Box = "off";
f.Settings.style.FontSize = 8;
p.Pending          % the changes kept: a table Figure, Panel, Change
p.apply();         % all of them: one undo step ("Command line: 3 changes"), one redraw
p.Immediate = true;
```

`p.discard()` drops the changes kept instead. Turning `Immediate` on again
makes them. While changes are kept, what is read (a property, `Settings`,
`Looks`) is the figure as it will be with them. They are made on the config
as it is when `apply()` is called, so an edit made in the window meanwhile is
kept; a change whose figure or panel was removed meanwhile is left out with
the warning `PlotConsole:Skipped`.

### What the app shows after a change

- A look alone: the figure shown is drawn again at once from the result its
  preview holds, with nothing computed, whatever **Auto** says, when that
  preview was current; a preview that was out of date follows **Auto** as
  after an edit in the editor.
- A setting: the editor shows it, and the preview follows **Auto** (drawn
  again, or marked *Out of date*); `f.show()` draws it.
- A figure that is not shown is changed all the same; its kept preview is
  marked out of date in the figure tree.
- The Edit menu names the step (**Undo Command line: psth_1.rateFill.FaceColor =
  #FF0000**), and the title shows unsaved changes until **Save**.

```matlab
f2 = p.Figure(2);                   % a figure that is not the one shown
f2.Settings.style.FontSize = 9;     % changed all the same
f2.show();                          % show it on the Figures tab and draw it
f2.Id                               % its id now: f2 looks its figure up each time
```

An object kept in a variable holds no figure, only where it is (the figure's
and the panel's id, the part's role and group), and looks it up each time. So
it follows the app: an edit in the window, an Undo, a figure whose automatic
id followed an edit. Once its figure or panel is removed, using it is the
error `PlotConsole:Gone`. With the app's window closed, every use is
`PlotConsole:Closed`.

## Where the code is

| Part | Files |
| --- | --- |
| command line | `analysis/PlotConsole.m` (`app.Plots`, made in the constructor: the changes kept, `apply`, `discard`, what a change does to a figure), its objects `analysis/PlotFigureNode.m`, `analysis/PlotPanelNode.m` and `analysis/PlotPartNode.m`, and the syntax they share, `analysis/PlotNode.m` (`subsref`, `subsasgn`: a path read or assigned in one line); the app's side is `changeFigures` (a changed config taken as one undo step, the preview following), `figureIndexOf` (a figure by its id, through its renames: `private/followedFigureId`), `figureDrawing` (the preview container holding a figure's drawing) and the static `EphysFigGenApp.current()` (the app found by its window's appdata); a look is a `PlotAesthetics` rule with its `panel`, a value checked by `PlotAesthetics.typedValue` |
| building | `buildUI`, `buildMenus`, `buildToolbar` (its icons in `analysis/icons/toolbar`), `buttonIcon` (`analysis/buttonIcon.m`, shared with `EphysDatasetBrowser` and `AlignControls`: the buttons' and section headers' icons, `analysis/icons/buttons/<name>.svg` and their white twins in `light/`, all drawn by `tools/makeButtonIcons.py`; `pipeline/styleButton` swaps a button to the white twin while it is colored), `buildDataTab`, `buildAlignTab`, `buildFiguresTab`, `buildExportTab`, `buildLogTab`, `buildAlignControls`; the editor's collapsible sections in `private/` (`formSection`, `formRow`, `formSubheading`, `formShow`, `formLayout`, and `formGroup`, `formRowShown` for the sub-headings) |
| config model | `gatherConfig` / `applyConfig`, `gather*` / `apply*Section`, `gatherAlignControls` / `applyAlignControls`, `gatherFigureEditor` / `applyFigureEditor`, `onConfigChanged`, `updateTitle`, `confirmDiscard`; the undo history `onUndoRedo` (the Edit menu) over `analysis/FigureEditHistory`, fed by `private/recordFigureEdit` at each path that edits the figures, its labels `private/figureEditLabel`, its menu `private/refreshEditMenu` |
| data | `openSource`, `onScan`, `refreshDatasetsTable` (and the Subject / Tags filter; which files exist is `private/datasetFileMarks`, read once per scan), `onTickDatasets` (Tick shown only, Untick all), `selectDataset`, `refreshDatasetInfo`; what a scan reads `private/scannedSource`, whether the datasets listed are the source's `private/scanIsCurrent` (Run, Plan, Generate and Test report stop on it) and the scan line `private/showScanLabel`; the ticks a selection gives `private/selectionTicks` (on Scan), `private/tickConfigSelection` (a config opened without its scan), `private/scanOpened`, gathered by `gatherSourceSection`; **Downsample...** `onDownsample` (the window: `analysis/DownsampleDialog.m`) and the Signals row `showDownsample`; the figures read the rates through `EphysAnalysisConfig.figureFor` (a layer's `downsample`), `analysis/private/figureLayerRate`, `figureSignalLayer` and `figureChronuxLayer`, over `selectChannels`' `Rate` and `DatasetOutputs.resampled` (`resampleSignal`); **Filter...** `onSignalFilter` and the Filters row `showSignalFilter` (`private/sourceFilters`, the rates the dialogs draw at `private/signalReadRates`, the signals the figures read `private/figureSignals`), a panel's **Filter...** `editPanelFilter` (its row `private/showPanelFilter`, closed with another panel by `private/closePanelFilterDialog`); the window `analysis/FilterDialog.m`, the filters `pipeline/SignalFilter.m`; the figures read them through `figureFor` (a layer's `filters`), `analysis/private/figureLayerFilters`, over `selectChannels`' `Filter` and `DatasetOutputs.prepared` |
| favorites | `refreshFavorites`, `onStarToggled`, `onFavoritePicked`, `onFavoritesFilter`, `onDatasetsTableEdited` (the ★ column); `private/loadFavorites` (on Scan), `private/starItem`, `private/starButton`, `private/syncStarButtons`, `private/observedItem`, `private/buildFavorites`, `private/fillFavorites`, `private/favoriteMarks`, `private/markObservations`, `private/listFavorites` (the entries and their labels), `private/datasetSortKey`; the files: `analysis/DatasetFavorites.m` |
| notes | `refreshNotes`, `onNoteButton`, `onSearchNotes`, `onDatasetNoteClicked` (the ✎ column); `private/loadNotes` (on Scan), `private/noteButton`, `private/noteTip`, `private/syncNoteButtons` (from `syncStarButtons`; the notepad follows here), `private/openNotePad`, `private/noteMarks`, `private/noteEntries`, `private/goToNote` (over `goToFavorite`); the notepad `analysis/NotePad.m`, the search window `analysis/NoteSearch.m`, the files `analysis/DatasetNotes.m` (the sort a unit's note and star record: `analysis/private/sortIdentity.m`) |
| previews | `refreshAlignPreview` (the Alignment tab; its count line, bars and excluded epochs are `analysis/EpochGroupCounts.m`'s static `summary`, `drawBars` and `withExcluded`, shared with the dataset browser's *Epochs per group* window); the Figures tab's under its row below; `private/showPreviewState` (the badge and the busy card; its icons in `analysis/icons/status`) |
| epoch diagram | the window `onShowEpochs`, `refreshEpochDiagram`; the Alignment tab's `refreshAlignPreview`; the diagram itself is `analysis/EpochDiagram.m` (in a window, or `Parent=` a container) |
| Figures tab | `buildFiguresTab`; the tree `refreshFigureList` (over `private/figureGroups`; a new tree when its groups change, its local `freshTree`, as rows deleted before the tab first shows stayed drawn), `onFigureSelected`, `onFigureTreeSelected`, `onFigureTreeClicked` (the check boxes), `onFigureGroupToggled`, `onFigureCheck` (All / None / Invert), `setFiguresEnabled`, `onAddFigure`, `onRemoveFigure`, `onDuplicateFigure`, `onMoveFigure` (Up / Down within a group); the Id row's automatic id `private/showFigureId`, and the renames followed by `private/trackFigureIds` and `private/followedFigureId`; a panel's text note and overlays `onAddFigureOverlay`, `onDuplicateFigureOverlay`, `onRemoveFigureOverlay`, `onFigureOverlayPicked` (the rows are `applyFigureEditor`'s and `gatherFigureEditor`'s); the editor `gatherFigureEditor` / `applyFigureEditor`, `applyFigureEditorDefaults`, `syncFigureEditor` (what shows and what is enabled; what the drop-downs offer: `private/figureEditorChoices`), `layoutFigureEditor`, `onFigureSectionToggled`, `onFigureSubheadingToggled`, `gotoFigureSection`, `onFigureSuperToggled`, `gotoFigureSuper` and `onKeyPress` (Alt+1 ... Alt+3, Ctrl+1 ... Ctrl+0, F6: `focusFigurePane`), the search `onFigureSearch` and `gotoFigureRow` (over `private/figureSearchIndex`, `private/figureSearchPath`, `private/figureRowReason`), the keys window `onFigureKeys`, the panel keys `stepFigurePanel` and the preview's outline `markFigurePanel`, `onFigureAlignEdited`, `onFigureDefaultToggled`, `onPanelAlignEdited`, `onPanelDefaultToggled`, `onPanelSelectionToggled` (the Trial selection as the figure box; local to `buildFiguresTab`); the panels' places `onPanelSelected`, `onNewPanel` (the New panel window `private/newPanelDialog`, its pictures `analysis/icons/panels`, made by `tools/makePanelThumbnails`; its saved figures `FigureTemplate.panelTypes`, placed by `EphysAnalysisConfig.placeBlock`; Save as panel type... is `onFigureTemplate("panel")` with `private/askTemplateName`), `onRemovePanel`, `onPanelOrder` (Bring forward, Send back), `onPanelRectEdited` (the Position and Size fields, read back by `gatherFigureEditor`), `onRectUnitsChanged`, `onSnapChanged`, the rows shown by `private/showPanelPlace` (over `private/figurePage`, `private/unitsShown`, `private/rectText`, `private/snapStepIn` and `figureRectConvert`), `onPanelTypeChanged` (over `EphysAnalysisConfig.placePanel`, `placeBlock`, `removePanel`, `orderPanel` and `freeRect`; a structural edit ends in `private/commitFigureEdit`), the Arrange button `onArrangeToggled` and `cancelArrange` (also `onKeyPress`'s Escape), its overlay `syncArrangeOverlay` (called by `markFigurePanel` and `setFigurePreviewState`; `private/previewShowsFigure`), the boxes `private/arrangeWidget`, `arrangeWidgetSet`, `arrangeWidgetSelect`, `arrangeWidgetLock` and their menu `private/arrangeMenu`, a drag `onArrangeMoving` / `onArrangeMoved` (the plots moved along `private/arrangeParts`, `private/arrangePartsAt`; the preview laid out on release `private/arrangedPreview`, through `commitFigureEdit`'s `Arrange` and `renderFigure`'s `LayoutOnly`; over `private/arrangeContext`, the snapping `private/snapRect`, reached by the tests as `EphysFigGenApp.snapRectFor`, and the smart guides `private/arrangeCues`), the selected boxes' size labels `private/arrangeSizeLabels`, a click `onArrangeClicked`, Set corners `onSetCorners`, `startCornerMode` and `private/cornerClick` (`private/pageAtPointer`), the arrow keys `nudgePanel`, the align bar `onArrangeAlign` (over `figureAlign`; shown by `private/syncAlignBar`, built by `buildFiguresTab`'s `buildAlignBar`, its icons `analysis/icons/arrange`); the layers `onLayerSelected`, `onAddLayer`, `onRemoveLayer`, `onMoveLayer` (`private/layerLabel`), a trials layer's Trial measure window `private/trialMeasureDialog` (closed by `private/closeTrialMeasureDialog` when another layer shows: `applyFigureEditor`), a trial panel's rows `applyFigureEditor`'s `applyTrial`, `gatherFigureEditor`'s `gatherTrial` and `syncFigureEditor`'s `trialEnable`; the preview `refreshFigureObservations`, `onFigureObservationChanged`, `onFigureObservationStep` (and `onKeyPress`: Page Up, Page Down), `refreshFigurePreview`, `autoFigurePreview`, `onFigureAutoRedrawChanged` (the Auto slider: `private/autoRedrawLimit`, `private/previewCost`, `private/previewDataKey`, `private/showAutoRedraw`), `onCancelFigurePreview`, `onOpenFigureWindow`, the page size `onFigureSizeEdited`, `showFigureSize`, `fitFigureViews` (over `private/figureViewBox`), `redrawFigurePreview` and `private/previewScale` (over `figureExportSize`, `figureSizePresets`, `figureSizeParse`, `figureSizeText`, `figureSizeConvert`), a Ctrl+Click on a panel `onFigurePanelClicked`, `rememberFigureAesthetics`, `setFigurePreviewState` (over `private/showPreviewState`); each figure's own preview container `syncFigureView` (`private/newFigureView`, `private/previewFigureView`, `private/figureViewKey`, `private/figureViewFresh`, `private/clearFigureViews`, `private/showSessionPicker`), the preview's tail `private/finishPreview` (every preview's: its time, its key, the badge Drawn or Out of date by the key, the status line; a compute that throws is `refreshFigurePreview`'s local `previewFailed`) and `private/markStaleDrawing` (a drawing no longer current, nothing drawn: Out of date), the tree's marks `private/markFigureTree`, the editor as each figure left it `private/saveFigureEditorState`, `private/restoreFigureEditorState`, `private/scrollFigureEditor`, its observation list `private/keepFigurePicker`, `private/takeFigurePicker`, `private/forgetFigurePickers`; the Sessions section `onPickFigureDatasets`, `onBrowseFigureMapping`, `onEditUnitMapping` (`private/editUnitMapping`, `private/unitMappingTable`), `private/pickSessionDatasets` and `onFigureSessionPicked` (its preview is `refreshFigurePreview`'s session branch over `EphysAnalysisRunner.computeSessionFigure`, its picker `refreshFigureObservations`'s over `sessionFigureObservations`); the Probe layout section's rows (`gatherFigureEditor` / `applyFigureEditor`, `syncFigureEditor`) and its tile count `private/probeTileCount` (over `figureProbeTiles`; its picker is `refreshFigureObservations`' probe branch, its preview `refreshFigurePreview`'s over `EphysAnalysisRunner.computeProbeFigure` and `renderFigure`, which hands it to `renderProbeFigure`; the tree's *On the probe* group `private/figureGroups`; the edit's name `private/figureEditLabel`); the Design row `onDesignChosen` and `onSaveDesign` (below); the epoch diagram window is `onShowEpochs` (the Alignment tab's diagram is `refreshAlignPreview`'s); the figures themselves are `analysis/` functions and `EphysAnalysisConfig` / `EphysAnalysisRunner` methods (`figureObservations`, `figureSkipReason`, `computeFigure`, `renderFigure`: [Figures](EphysAnalysisConfig.md#figures)) |
| copying figures | `onCopyFigureSettings` (the Figures tab's **Copy settings...**: `private/copySettingsDialog`, then `analysis/copyFigureSettings` over `analysis/figureSettingItems` and `analysis/figureSettingParts`, or `analysis/figureLookToDesign` into a design) |
| remembered panel options, color swatches | `private/rememberPanelOptions` (called by `private/recordFigureEdit`), `private/rememberedPanelOptions` (read by `onNewPanel` and the New panel window), `onResetPanelOptions`, `onForgetPanelOptions`; `private/colorSwatch`, `private/syncColorSwatches` (`buildFiguresTab`, `syncFigureEditor`, `private/latencyDialog`) |
| label variables | the **{x}** buttons `private/labelVariableButton` (`buildFiguresTab`), their values `labelVariableValues`, the list window `onLabelVariables` (Help → Label variables); the variables themselves are `analysis/figureLabelVariables`, filled in by `analysis/private/figureLabelFill` in `renderFigure` and `renderProbeFigure`; the special characters (`\mu`: µ) `analysis/private/figureLabelSymbols`, called by `figureLabelFill`, `trialMeasureLabel`, `addReportFigure` and `figureCaption` |
| channels picked on the probe | the **Probe...** buttons `private/probeButton` (`buildFiguresTab`; enabled in `syncFigureEditor`), `pickChannels` (the rows each picks for; the window `analysis/ProbePickDialog.m`, drawing with `analysis/ProbePicker.m`, the dataset browser's), closed with another figure, panel or layer by `private/closeProbePickDialog` (`private/probePickShown`); the rows show a list through `analysis/numbersText.m`, which `analysis/parseNumbers.m` reads back |
| several panels selected | `private/togglePanelSelection` (Shift+Click: `onFigurePanelClicked`, from `renderFigure`'s `OnSelect` over `analysis/private/figurePickable`; `onArrangeClicked`), `private/selectedPanelIds` (`FigurePanelExtra`), the rows they share `syncFigureEditor` (its `panelRowsShown`), the outlines `markFigurePanel`, the header `layoutFigureEditor`, an edit given to each `private/spreadPanelEdit` (`onConfigChanged`, `private/latencyDialog`, the own trial selection) |
| one edit to other figures | `onApplyToFigures` (Ctrl held: `onKeyPress` / `onKeyRelease` and `onConfigChanged`; Edit → Apply last change and the Apply last change button: the undo history, the button's state and tooltip set by `private/refreshEditMenu`), its window `private/applyToFiguresDialog`, over `EphysAnalysisConfig.figureEditChanges`, `changeTargets`, `panelTakes` and `applyChanges` |
| figure templates | `refreshTemplates` (the Template list), `onApplyTemplate` (its window `private/applyTemplateDialog`, then `analysis/copyFigureSettings` from the template's figure), `onFigureTemplate` (Save as, Update, Remove, Import, Export, the folder, the issue window; the name window `private/askTemplateName`); the templates themselves: `analysis/FigureTemplate.m` |
| plot designs | `refreshDesigns` (the Design menu and the two lists, the preview's and the Look section's; `PlotDesign.listen` keeps them current), `onDesignChosen`, `onSaveDesign`, `onImportDesign`, `onDeleteDesign`, `onDesignsFolder`; the designs themselves: `PlotDesign`, `analysis/designs` |
| running | `onValidate`, `onPlan`, `onRunExport`, `onGenerateFigure` (**File → Generate selected figure**: `onRunExport` for the selected figure alone, then the status bar's text), `onCancelRun` (also stops a Generate and Redraw All) |
| files | `onNewConfig`, `onOpenConfig`, `openConfigFile`, `onSaveConfig`, `onSaveConfigAs`, `onGenerateScript`, `loadPreferences`, `savePreferences` |
| help | `onHelp`, `helpURL` (the wiki page and anchor of each tab; `tools/wiki/test_gen_pages.py` checks that the page made from this file has them) |
| issues | `onReportIssue`, `issueReport` (`Extra=`: a template's issue adds the template), `issueURL`; the template issue `onFigureTemplate`; the dialog, the address and the system lines are `pipeline/IssueReport.m`, shared with EphysPipelineApp |

## Tests

`test_EphysFigGenApp` builds the app headlessly on the analysis fixture
(a small synthetic project run through the pipeline) and drives it through
its methods, in sections 0 to 6: the startup (1: built hidden, each tab, the
scan and the first dataset a step of the splash, which `-batch` leaves
unshown); the five tabs (Data, Alignment, Figures,
Export, Log); the toolbar (1b: its tools in groups with their icons, Undo and Redo following the Edit menu (5k),
every File menu shortcut named in a tooltip, Preview and Plan clicked from another
tab, the run and results tools following the Export tab's buttons); the button icons (1b.icons: the main
buttons of every tab and each editor section's header show an icon, white on the colored buttons, styleButton
swapping it as a button's color changes, every icon with its white twin); the scan;
the datasets table's filter (Subject, Tags (any of / all of), their "not" lists and Search, together; a hidden
dataset keeping its tick; Tick shown only and Untick all); opening on a list of datasets (`Datasets=`, as the pipeline app's Tools panel
does); the active dataset's lines and parameters, and its sorted units counted
in the Dataset drop-downs (the same items on the three tabs: the ticked datasets and the active one, following the Run ticks);
**Downsample...** (1f: the Signals row and the active dataset's rates on file, the window on the config's rates in the
figures' words, OK into `Source.Downsample`, its gather and the runner with no scan asked for, the button amber,
Cancel, **Rates on file**, a config opened with a rate); **Filter...** (1g: the Filters row, the window on the config's
filters at the active dataset's rates, a preset and a causal phase, OK into `Source.SignalFilter`, its gather and the
runner with no scan asked for, the button amber, a cutoff past Nyquist refused, Cancel, a config opened with a filter);
a run's datasets and config (1h: a project root changed since the scan stopping Run, Plan, Generate and Test report
with an alert to press Scan, the scan line back with the root, a tick and a config applied with it no source change;
an Export folder typed from a timer while a run goes reaching the runner but not that run; a config whose files
would get the same names warned of at Run, which goes on; a config opened while its root is not there keeping its own
selection; a config's keys ticking what the runner finds and the keys not found said; folders mode's ticks in the
config, the runner, the standalone script and the config reopened; a folders-mode config whose selection is a
project's keys ticking every folder, said; a config opened without a scan of its own keeping the keys the listing
lacks in its selection, said, Run and Plan refused meanwhile, the keys forgotten when another config opens);
the **Probe...** buttons (5d.probepick: the window on the figure's pick and the active dataset's probe, clicks and OK
as one named undo step into `observe.units`, Cancel, a fixed LFP layer's channels only with a shank click picking its
channels, AUX grayed out, closed with another panel; the window itself in `test_ProbePickDialog`);
the Help menu's GitHub issue
and feature request (1c); what stops an action (1d: the alerts of Scan, Plan and Run
read through `AppDialog.captured`, the scan line of a root with no processed recordings back when the root is, the issues and plan tables' double click, the
empty preview's **Add figure** answered with the saved figure *Raster over PSTH*, no **Add Raster + PSTH**
button, the skip remedies, the run's bar in the status bar); grouping by Depth from the Alignment controls, with the tab's epoch diagram (2);
and section 3, the Figures tab: the toolbar's Preview, pressed from another
tab, showing the Figures tab and drawing the selected figure; the header (the
buttons in a column at the left, a row each -- Preview, Redraw All, Export preview,
Auto, **<** **>** -- beside the Dataset, Observation and Favorites rows, Design
right of Dataset; every button's
key named in its tooltip, and Ctrl+W, Ctrl+T and Ctrl+P pressing theirs); **Export code**
(left of Open in window under the preview: its script, run in a workspace of its
own, computes the same result as the preview, but for the time it was made,
and draws the same panels in a window of its own); the Design row
(the list and the menu, a design chosen redrawing the figure preview without
touching the config, the Look section's Design list kept equal to it, **Save look as design...** (the Look section's button) from the figure preview, the Legend row's enabling, a
heat map figure's axes rules kept under the design's heat map kind, deleting a
design); the epoch diagram window (opened for the figure, redrawn on an
edit of its pre, *Use default* again, an edit of the defaults, closing);
and an event sequence for the figure's own event from the Event sequence
window (a bad step refused). Section 4 is the gather / apply round trip,
keeping the fields without a control (the stop event's offset, length and time
range, trial rows) and the stop's *n*; Save As, New (`LastConfigFile` kept),
reopen; a version 1 config opened (its plot migrated to a figure, the status
bar and the Log saying so); opened on a folder (a project with `Datasets=`, one
output folder: the last config, its source switched, unsaved; a quick look
when the last config cannot be read); and generating scripts. Section 5 is Validate, Plan and a run of one figure
writing its pages and the report (its lines in the Log tab). Sections 5d to 5h are
the Figures tab again, below. Section 5i is the [favorites](#favorites): the
star toggles beside Dataset (writing `<Name>_favorites.json` in the output
folder) and the observation (a unit, with its sort in the file; an LFP channel; a
detection channel, starred as its channel; the dataset), the Data tab's **★**
column, a new scan reading the stars back, the **★** marks in the drop-downs
(the pick kept by label, **<** and **>** following), the Favorites lists (a
unit's class, channel and depth once its dataset is opened, the short label
before) and their filter, **Starred only** (the starred unit alone, listed
again as stars change; an unstarred dataset; across sessions the starred
site marked and kept), picking a unit from the Figures and the Alignment tabs, the last
star removing the file, and an output folder denied writing (`icacls`): no star,
the toggle back off, the status bar saying why. Section 5j is the
[notes](#notes): the notepad from the **✎** beside Dataset (writing
`<Name>_notes.json`) and following the active dataset, the note typed written
when it moves on, the **✎** beside the observation on a unit (with its sort)
following **<** and **>**, an LFP channel's note, the yellow buttons and **✎**
marks, **Search notes** with **Go to** on a unit's and a dataset's note and
**Edit note** (the notepad then staying), a note written showing in the open
search at once, the Data tab's **✎** column, an emptied note removing the file,
and a scan reading the notes back. Section 5k is
[undo and redo](#undo-and-redo): the Edit menu between File and Design, its
items grayed off the Figures tab and named after the edit (**Undo Add
figure**, **Undo Title**), two quick edits of one field one step, a
description edit no step and kept by an undo, a removed panel undone (back
and selected) and redone with Ctrl+Shift+Z, a new edit dropping the redo, the
figures undone back to the saved ones leaving the title saved, the history
cleared by another config, and `FigureEditHistory`'s depth. Section 5l is the
first-spike marks' and latency box's windows: a raster's **First-spike marks** row (not a PSTH's) and a
PSTH's **Latency box plot** row, **First-spike marks...** opening a modal window with
its rows grayed while off and its note naming the figure's rule, **OK** giving the raster its look as one
step (*Undo First-spike marks*, undone and redone), the row's summary, the
window opening on the panel's settings,
**Cancel** changing nothing, **Latency box plot...** likewise (*Undo Latency box
plot*), and the preview drawing the marks and the boxes, then the PSTH's **Trial count**
row (*Undo Trial count*, the texts drawn in the preview) and the raster's **Sort rows by**
offering *latency*. Section 5m is
[each figure's own preview](#figures-tab): a figure added gets a container
of its own, a switch back shows the same axes (not drawn again) with its badge
and status line, the tree selects the figure shown and makes it bold, an edit
of one figure marks only its preview out of date, another dataset marks every
one and the dataset back makes the hidden one current again, the editor's
sections and panel come back as each figure left them, so does the
observation picker (its list taken back, not made again, with its pick; a star
forgets the other figures' lists; an edit of the unit filter lists it again and
keeps that list), Remove frees the
container, the cap drops the container shown least recently (the figure drawn
again when shown), Redraw All draws the enabled figures out of date up to the
cap (the shown one kept, the one shown least recently left, the status bar
saying so), Ctrl+R then finds every one current, and the toolbar's Cancel
stops it while it computes, and Undo and Redo of an Add keep the tree, the containers
and the selection together. Section 5n is
[Apply to figures](#apply-a-change-to-other-figures): a PSTH's Stack edited
with Ctrl held opens the window with the other figures' PSTH and continuous
panels (not the raster), all ticked the first time; Apply gives it to the one
ticked as a step of its own, draws nothing again (with Auto on) and remembers
the ticks; Edit → Apply last change offers the same edit again (the panel
that has it gray, the ticks as left; All ticks the one that can change) and
Replot draws the figures changed; a figure setting (Font size) lists the
figures, and Cancel leaves it to its own; Ctrl+Shift+A and Undo; a title
edited with Ctrl opens no window. Section 5o is
a figure's page size and Ctrl+Click on a panel. Section 5p is
[remembered panel options](#remembered-panel-options) and the
[color swatches](#picking-a-color): the options set on a raster and a PSTH
remembered by type, only those set; a new panel made with `Remembered=true`
starting from them and one without from the defaults; a remembered sort by
a trial parameter the dataset lacks and a value of the wrong class not
taken; the New panel window's Measure starting at the remembered value;
Reset panel options to defaults as one named step forgetting its type's
only, and Undo; the preference written and Forget emptying it; a swatch
beside each color field, the search going to the field; a color picked
(the chooser replaced by a function) as one named step, Cancel, a color
typed and Undo followed by the swatch; and the First-spike marks
window's swatch. Section 5u is the figure's **First-spike latency** section:
shown in the Figure supersection with a raster and a PSTH, its note naming the
panels that read it, the rows of each method (*Undo Method*), **To (ms)** and a
baseline window of its own (its fields enabled, the values not edited kept
exactly), a PSTH's **Onset line**, the preview taking the latencies once for
both panels (one `F.latency` entry) and the onset for the PSTH, an edit of the
method computing the latencies again and nothing else, **Copy settings**
listing the block, and a figure without a raster, PSTH or heat map hiding the
section. Section 5y is the stuck and broken states: a figure, a figure on the probe, a figure across sessions and
its kept figure drawn again each previewed and left **Drawn** with its drawing and result by the cleanup that runs as
the preview returns (no cancel in the Log), and an interrupted preview (the check the cleanup runs, called by hand:
the suite cannot press Ctrl+C): computing with the polls on or off, or drawing (a figure across sessions forgetting
its kept figures), is *Canceled*, a drawn one is left alone; Run and Scan refused while a
preview computes, a Max groups of 150 shown and gathered unchanged, a config a control cannot show
leaving the config and the controls as they were, and the undo history and the drawing too (an edit of the figures
leaves no step, a config opened neither clears the history nor drops the drawing), the arrow keys given back after a
click in a field or the tree (the window's `CurrentObject`, set by the suite: when it cannot be set the check says
SKIP; whether a real click sets it is a manual check), the notepad written through the new object after a re-scan,
Apply last change after **Down** offering nothing, the Shift+click selection let go after Remove, an Undo and a Redo that show another figure, and a config opened,
Save and Close with preferences that cannot be written, and Close during a run, and a window deleted during a run (its
report still written). Section 5z is [the command line](#from-the-command-line): `app.Plots` and
`EphysFigGenApp.current()`; a figure by id, number or none, a panel by id or number, a part by its role whatever the
case, each typed alone saying what it holds (`Parts`, a part's `Properties` as drawn); a figure, panel, part,
property or setting that is not there and an assignment to what is read only each raising their own error;
`pn.axes.LineWidth = 2.5` remembered for that panel as one named undo step and drawn again at once with **Auto** off,
nothing computed, that panel's axes alone changed; a part of the whole figure set with `set(...)` (a color by name,
two properties one step), the panel's own look after it winning there alone and the figure's again replacing it;
a value out of range, text that is no color, an unknown property, a name that is no setting, a setting `Settings`
leaves out and one the config's validation refuses changing nothing; a look forgotten (`= []`), brought back by Undo,
and `forget()` of a panel and of the figure; `Immediate = false` keeping a look, a figure's setting, a panel's and a
piece of one (the app unchanged, `Pending` listing them, each read back as it will be), `apply()` making them as one
undo step the editor shows and `show()` draws, one Undo taking them all back; `discard()`; `Immediate` on again
making what was kept; a figure not shown changed all the same, and a removed figure's object saying it is gone.
Section 6 is the preferences remembered (the last
config, the collapsed sections and supersections of the figure editor; none of the retired plot
or session preferences is written) and closing. The test keeps the app's
preferences in a temporary file (`AppPrefs`), so the user's own are never read
or changed.

Its section 5d drives the Figures tab on the same fixture. With no figure
the editor shows only a hint, the preview is *No preview*, no template is
offered, the sections are titled *Layout* and *Panel*, and Help goes to
`#figures-tab`; a figure from the `rasterPsth` template (`onAddFigure("rasterPsth")`)
is *Raster+PSTH units* (**auto** ticked), listed *(2 panels, per unit)*, its
summary *2 panels; per unit*, and the config unsaved. The picker lists the
fixture's units in the order `figureObservations` gives, each with its
number of spikes, and the preview draws the first at once, in two axes; **>**
and Page Up step to the next and previous unit (the title names it, and the
figure remembers its pick). **Observe** lists the data types, what the
dataset holds first and a type it lacks marked; picking LFP shows the
channel rows only and lists the LFP channels (no counts), detected spikes
the filter without classes or quality and each channel's detections, the
dataset nothing more and one observation, and sorted units the units again. A
Continuous signal panel added **Below** the PSTH halves it and sits flush
under it, its LFP layer following the unit, and draws at once; the editor then shows that
type's rows only (and the raster's rows when the raster is picked, with the
binding grayed out for an events layer, which is always fixed); **Add** of an
events layer to the raster draws its marks. Ctrl+1 opens the collapsed
Observations section; Alignment is Ctrl+2 and Layout Ctrl+3 (each opens when
collapsed), Panel Ctrl+4,
Panel alignment Ctrl+5, Layers Ctrl+6, Analysis Ctrl+7, Display Ctrl+8, Axes
Ctrl+9, Annotations Ctrl+0 (each goes to its section, opening it), and
Waveform, Style, Design and looks, Sessions, Probe layout and First-spike latency have no key. The three supersections head their sections in order
(Figure, Panel naming the raster, Look); collapsing Panel hides its sections,
Ctrl+6 opens it again with Layers, Alt+2 opens it and Ctrl+Alt+2 (AltGr) does
nothing. Ctrl+F and *bin* list *Panel > Analysis — Raster > Bin width (ms)* first, and
the alignment rows are indexed too (*tick width* lists *Panel > Display —
Raster > Tick width*, *axes box* *Panel > Axes > Axes box*); Enter there leaves the editor alone and
the status bar says Bin width (ms) is an option of PSTH, heat map and unit
correlation panels, not of raster panels. The preview outlines raster_1 with
four strips round its axes and labels; Ctrl+Alt+Down picks psth_1, then
continuous_1 (none below it), the outline following with the same axes (no
redraw); Ctrl+Alt+Left finds no panel, Ctrl+Alt+Up goes back, and Ctrl+[ and
Ctrl+] step round the panel order. The app made 160 px wider and the preview
laid out again, the outline follows psth_1's moved axes; **Open in window**
has none. With psth_1 narrowed beside continuous_1, under raster_1,
Ctrl+Alt+Right and Left go between the two, Ctrl+Alt+Up from either to
raster_1, and nothing is right of raster_1. With the PSTH picked and the Panel supersection and Analysis
collapsed, Enter on *Bin width (ms)* opens both and highlights its label; Down picks
the next match of *line*, Escape clears the search, *layers* finds the Layers
section, and the **?** window lists the keys (once). With Auto off an edit leaves
the preview *Out of date* until **Preview**, and **Cancel** on the busy card
(clicked from a timer) leaves it *Canceled* with the
card and the polling gone. The Auto slider set to 0.92 goes to 0.9 and says
*under 18 s* (status bar and tooltip); Ctrl+T turns it off and on again at 0.9.
With the last preview's compute set to 100 s, a y axis moved to the right (a
look) is drawn again, the line under the preview saying *slow to compute*;
the figure's own event (the data) leaves it *Out of date*; undone, it is drawn
again. An edit in the figure's Event reference gives it
an event of its own (the Alignment tab's unchanged) that the title and the
panel alignment follow, and **Use default** goes back; an edit in Panel
alignment gives that panel a window of its own and its own time axis, and
**Same as the figure** goes back. While the box is ticked the panel's rows are
locked and show the figure's (an edit there is not taken); unticking copies the
figure's event and window into the panel and opens its rows, and **Apply to all
panels** and **Re-link all panels** make the panel's window the figure's and
link every panel again. A PSTH's bins row is its own: an edit reaches its
options and redraws the preview. **Apply to all panels** in the three headers
each copy only their rows: Analysis gives the PSTH's bins and baseline to a
heat map panel (the continuous panel keeps its baseline, it takes no *zscore*,
and the status bar says so), Display its stack to the heat map and its
waveform inset to the raster, Axes its axis sides to every panel, each one undo
step (*Apply Analysis to all panels*); a second Display press finds nothing to
copy; own options leave **Re-link all panels** off; Ctrl+5 and Ctrl+7 go to Panel
alignment and Analysis. Section 5d.multi selects several panels with
Shift+Click: the preview outlines each (8 strips for two, 12 for three), the
Panel header turns blue and names them, the banner, the section title, the
Panel line and the status bar say so; the editor shows the rows a
raster and a PSTH share (title, Y label, onset line, mask) and none of one's
own (type, bins, y ticks, place, Layers, Annotations), the three Apply to all
panels buttons off, the Analysis and Display titles *the 2 panels share*; an onset line
and a Y label edited go to both, one undo step each (*... (2 panels)*), the
continuous panel unchanged, and Undo puts them back with the selection kept;
a third panel narrows the rows, Shift+Click takes panels out (the shown one
too); a *zscore* baseline goes to the PSTH while the continuous panel keeps
its own and the status bar says so; the search says why the Type row is
hidden; Escape, Ctrl+Click and Ctrl+] select one panel again; Arrange shows
both boxes blue and keeps the selection when it goes off; **Remove 2 panels**
removes both, one undo step. *Max units* shrinks the picker and *Inf*
restores it. Changing a PSTH panel to a heat map keeps its units layer
(fixed) and the shared bins, shows the heat map's rows and says so in the
status bar, shows its Waveform section with only the note on why a heat map
draws no inset (the search, asked for *Show*, says the same), and changing it back lets the layer follow the unit again. A PSTH
shows its **Stack** row (*Off* or *One row per group*, the spacing grayed out
while *Off*) and no auROC rows without the auROC baseline; *One row per group*
and the spacing reach the panel's options and the preview stacks its groups (a
row baseline per group). Choosing the PSTH's *auroc* baseline shows its auROC rows;
editing the window and the cutoff reaches its options and the preview draws
auROC curves (the result holds `auroc`). The panel-type drop-down offers
*Firing rate* and *Tuning curve*; a *Firing rate*
panel added **Below** follows the unit, draws its bars at once and shows its
rows only (*Display*, *Measure*, *Baseline* with the rate modes, no bins or
stack), and *Display* *points* reaches the options and the drawing. Its
Waveform section (in Panel, no key) shows its note, Show, Time, Amplitude,
Size and place rows, grayed out while *Off*; *Mean*, a time span from -0.5 ms
(a blank end: `Inf`), a fixed range and a width reach `options.waveform` and
the preview reads the waveforms. A
continuous panel (no spikes) has no Waveform section. A *Tuning
curve* panel added **Below** draws at once over the figure's group-by parameter
(*Depth* on the fixture) and shows its **Parameter** rows and the Waveform
section's; its **Parameter** and **series** reach the options and the
drawing. Both are removed again with **Remove panel**. The gather / apply
round trip keeps the figure and the panel picked; a look
remembered from the preview's editor lands in the figure's `aesthetics` (and
the runner's config), and **Forget** drops it. A rect finer than the fields
show survives an edit elsewhere. **Remove panel** takes the
continuous panel away, the PSTH keeping its place and the space left free (the
automatic id follows back to *Raster+PSTH units*), **Duplicate** copies the
figure as *Raster+PSTH units (2)* and **Remove** takes the copy away. On a
blank figure the first panel fills the page; **New panel** *Above*, *Right of*
and *Left of* halve the selected panel, *Largest empty space* fills the space a
removed panel left, and *rect* puts one at the rect given, each saying where in
cm; the **Position** and **Size** fields take a width (*Undo Panel width*), an x
past the page moved back onto it (*Kept on the page*, *Undo Panel x*), refuse a
height of 0, and show the rect in %, px (at the Export dpi), in, 0-1 and cm
again (a y typed in %); **Boxes mean** and **Padding** reach the figure's
layout, the padding shown in px kept exact through another edit and typed in px
stored in cm; **Bring forward** and **Send back** reorder the panels (*Undo
Reorder panel*), off at the ends; **Snap** and its step are preferences (no
edit, no undo step), the step keeping its length in inches; the **Arrange**
button is noted on and off and Escape ends Set corners. **Add** makes a
blank figure (*Blank dataset*, automatic) and opens the New panel window, answered from a
timer: **Cancel** leaves the figure blank; then **New panel...** shows a tile with its
picture for every panel type (*Legend* a gray placeholder, with **Orientation**
and **Columns**), its one place *Fill the page*, picks *Continuous signal*, names it, titles it, sets its
display, and **OK** adds it (the id becomes *Continuous LFP* and **Observe** *LFP*). Every
panel type is then added at every place (the free space, below, right, above, left:
the page being full, the free space goes below) and undone; every
type with layers has its picture under `analysis/icons/panels`. A legend panel
is added, a second refused (the status bar, and the window's red line), and its
Options rows reach its options. The window's saved figures start with
*Raster over PSTH* (its picture made of its panels'); picked, it shows the ids its panels
get, and **OK** places them as one block in the lower half of the selected panel, flush,
the first selected; one Undo takes the block off, and `Set=` places it right of the panel,
on its right half. An id typed sticks (**auto** unticked)
through a panel added; ticking **auto** gives the automatic id back, and the observation
picked and a look remembered under the old id follow the figure. After a save and a reopen the
config keeps the figure, and a new app restores the Auto slider (0.35: *under 1.1 s*), the collapsed
section and the collapsed Look supersection, and the Layout section's Units,
Snap and step; the last **Remove** leaves the
editor (no supersection header) and preview (no outline) empty. The placing
(`placePanel`, `placeBlock`, `removePanel`, `orderPanel`), the compute and the
render are `test_EphysAnalysisFigures`
([Tests](EphysAnalysisConfig.md#tests)).

Section 5d.trialmeasure adds a *Trial distribution* figure: its Options rows
show (categories, display, the **Error** row offering the interquartile range,
**Y limits**; the parameter rows and the jitter grayed out), its trials layer's
**Trial measure** row names the measure and the binding is grayed out, Panel
alignment holds the trial selection alone with its note, the figure's Trial
selection section shows and its event and window sections do not; unticking
**Trial selection as the figure** gives the panel its own (its event and window
stay `"default"`). **Trial measure (x)** is refused on a distribution; the Trial measure
window opens modal on the layer, fits a 1280 x 740 screen, hides B for a
duration and follows every edit with its label line; *Stim onset* to *Platform
offset* and **OK** is one undo step, *Trial measure*, and the Trial measure row and the
layer list say so; a gap that is no number is refused in red, and **Cancel**
changes nothing. Every distribution row is set, reaches the options, is shown
back by `applyFigureEditor`, and Validate finds no error. A type change to a
*Trial scatter* keeps the layer, its measure and the selection, shows the Trial
measure (x) and the scatter's rows (the brackets become the corner p); the
Trial measure (x) set to the trial parameter *Depth* (A and B hidden) is one step,
*Trial measure (x)*; the fit, correlation, marginals, opacity and log x reach the
options. A *Trial histogram* shows its rows (no Y limits) and an ECDF of 25-ms
bins reaches its options. `onNewPanel(Type=..., Measure=...)` adds each trial
type with the measure given, and the New panel window (answered from a timer)
offers a trial panel **Trial measure**, **From (A)**, **To (B)** (grayed out for a
duration), **Parameter** and its display, without **Reads** or **Binding**.
After the trial draws are in (`TrialDataExport` on the path), a distribution
over the Depth groups with every pair bracketed is previewed: its points
(`distPoints`) and brackets (`sigBracket`) are drawn, its axes' right-click menu
has **Copy data table** and **Export data (CSV)...**, and
`TrialDataExport.export` writes its values to a CSV file.

Section 5d also sets the Auto slider, when on, to 1 (every edit) for its length
(back to the default after 5f), so a preview slowed by a loaded machine cannot
leave the next one *Out of date*. With **Per trial group** ticked the picker
lists every unit and trial group (the units times the groups, each label ending
in its group), the count line says *"N units x G trial groups"*, the preview
draws the first group's epochs alone (one group in the result, the group in the
title), **>** steps to the unit's next group, and unticked, the picker has one
observation per unit again. With the PSTH picked, **Trial selection as the
figure** is ticked and its rows locked (an edit in them is not taken); unticking
it copies the figure's selection into the panel, opens the rows and says so in
the status bar; **Group by** *(none)* then makes the preview draw the PSTH on its
own single group, titled *all trials*, beside the raster on the figure's groups;
**Re-link all panels** drops the panel's own selection and locks the rows again;
and with a selection of its own in the order *descending*, **Apply to all
panels** makes it the figure's and links every panel to it, until the figure is
set back to the default. On the continuous panel the **Trials** row shows (the
heat map's **Rows** does not) and **at most** is off until a mode is picked;
*Faint* with 4 reaches the options and the preview draws at most four trial
traces behind the mean. On a heat map, **Rows** *one unit's epochs (trials)*
shows the raster-sort rows, hides **Row order** and **Trial group drawn** and opens
the layer's Binding; following the unit with a descending sort reaches the
config and the preview draws an image with a row per epoch; back to *the
layer's units or channels* the layer is fixed again. Its spectral block
(with the bundled Chronux on the path for the checks only; skipped with a note
without it) starts from a *Blank* figure, which previews without failing, adds a
*Power spectrum* panel from the drop-down (the observed unit's spike spectrum,
previewed at once, its x axis *Frequency (Hz)*), checks that the Chronux rows
show (tapers, error, scale, time base, spike rate) and the range and moving-window
rows do not, and sets **TW, K**, the frequency range, the scale and the
*segments of the recording* time base, which reach the config and the preview.

Its section 5e drives the figures' **Copy settings...**. It is on with one
figure. With three, `From=` and `Settings="style.FontSize"` copy the font size
alone onto the figure selected (the panels and the rest stay, one undo step,
the preview follows); `To=` copies from the figure shown onto two others, one
of which has the value already: the other's kept preview is marked out of
date and nothing is drawn, and Undo takes it back. The window, answered from
a timer, picks the heat map figure in **From** (the figure selected is then
ticked to copy onto), ticks the Alignment part and *Arrangement and panels* after
**None**, shows the font size alone for **Find** *font*, and copies: the first
figure holds the heat map's panel, its bins included, its automatic id
follows, and the ticks are remembered. `Design=` copies the figure's group
colors into a new design of yours. Converting a version 1 config's plots is `test_ConfigMigration`
([Tests](EphysAnalysisConfig.md#tests)); figures in plans, runs, exports and
reports are `test_EphysAnalysisRunner`'s.

Its section 5f drives **File → Generate selected figure** and the figures on the
Export tab. With no figure, Redraw All sits under Preview in the same colors
and is off, as are Export preview under it, the Export tab's Test report (Ctrl+U then does nothing) and the
File menu's Generate selected figure (accelerator G); a figure from the `rasterPsth` template turns them on. `onGenerateFigure`
then draws the figure for every observation on both ticked datasets: one done
`figure` row per dataset in the results table (the observation counts add up to
the number `figureObservations` lists), every file `figureOutputName` names in
the Export folder, the status bar `Generated <id>: <n> observation(s) on <m>
dataset(s), <k> file(s) in ...`, **Open figure folder** and the toolbar's on, **Open
report** off, the buttons back, the tab unchanged and the figure still enabled.
A timer cancels a Generate while it draws (the files are deleted first):
Generate, Redraw All and Run are off, Cancel is on and the preview computes nothing (its
status says a run is going) while it runs, and afterwards every row is
*canceled*, the status bar says `Generating <id> was canceled`, and Generate
is on again. **Plan** lists the figure on each ticked dataset (`Kind`
`figure`, `Source` `unit`, enabled) and the status bar ends *and 2 of 2 figure
run(s) will draw*; **Run** draws the figure, a row per dataset, and the label counts them. Last, with the figure
switched off, Generate still draws it (every row done), the status bar says it
was switched on for this run only, the tree keeps *(off)* and the runner's
config keeps it off. **Test report** then, with a continuous and a heat map
figure added, the second unit picked (the button on, labeled *Test report*, left of Run on the Export tab)
and the report's **Order** (by figure by default) set to by unit: three rows,
all on the active dataset -- the selected figure done with one observation
though off, the figure of the dataset done for the dataset, the continuous one
drawn on the unit's channel or skipped with why -- an HTML report
`test_report.html` under `tempdir`, holding the figure's id, a heading for the
unit and one for the dataset, and the unit in its title, nothing written under
the output root, **Open report** pointing at it, the figure still off and the
ticks unchanged; the status bar names the unit, what was left out and the
figure that is off, and the buttons are back. The
figures are then removed and the config saved.

Its section 5g drives a figure across sessions on the same two datasets. The
Sessions section is hidden until Observations › **Pages** says *Across datasets*
(a search for its Datasets row says so in the status bar), and **Per trial
group** and the Dataset drop-down are as usual; with the page picked (Edit menu:
*Undo Pages*), the config holds `sessions.enabled` (and not `probe.enabled`),
the section and its three groups (Datasets, Drawing, Matching) show, the rows show (the keys and the mapping file not yet,
the error band off for a color per session), **Per trial group** hides, the
Dataset drop-down is off, the note says it is drawn once across the datasets
and the figure is a session figure, not a per-dataset one
(`enabledSessionFigures`). A color for all sessions, the faint sessions and
*Mapping* reach the config and open the error band and the mapping file row.
**Browse...** (given a file) and **Edit...** (given a table) set and write the
mapping file; **Pick...** (given keys) writes `datasetKeys` and the Keys box.
The observation list then holds the sites matched across both datasets, each
*(across 2 sessions)*, and its count line says so; **Preview** draws the
merged figure (a `nSessions` result over both sessions, the status line *"...
across sessions: 2 merged"*, the PSTH drawn, the "Figure:" drop-down hidden for
one figure). An edit (a figure per subject, a figure per trial group) leaves the
preview *Out of date* with the *press Preview* line; after **Preview** the
"Figure:" drop-down picks which figure is drawn without computing. Another
picked from a timer while a run of the figure goes is not taken (the drop-down
back on the figure drawn, **Drawn** during the run and after); with a PSTH
added and shown, an Export tab page 1.5 times larger, the figure across
sessions shown again is drawn on the new page from its kept figures, the pick
kept, no busy card. The
script of **Export code**, run, merges the observation over both datasets and
gives the figure picked there. **Generate selected figure**
then writes a page per matched site into the sessions folder
(`<facet>_<id>_site_ch<N>.png`), one `sessions: all` results row, and the status
bar reads `Generated <id> across the sessions: <n> observation(s), ...`.

Its section 5v drives a figure on the probe (a raster over a PSTH) on the
active dataset, Auto off. The Probe layout section sits in the Figure
supersection after Sessions, with no key, and is hidden until Observations ›
**Pages** says *On the probe* (a search for its Layout row says so in the
status bar); then the config holds `probe.enabled` (`isProbeFigure`), the
section and its groups (Sites laid out, Tiles) and rows show, **Overlap**,
**Lanes**, **Tile scale** and **Leaders** are off for a
schematic, **Per trial group** hides, the Dataset
drop-down stays on and the Edit menu reads *Undo Pages*. *Physical*
enables Overlap, Tile scale and Leaders, *Lanes beside the shank* Lanes too
(*Undo Probe layout: Overlap*). Every row, set and gathered, reaches its
`probe.*` field (the shanks and channels parsed as lists, the depth range
`lo hi`); a config's probe block applied reaches every row, a tile width under
the spinner's 0.1 is kept, and blank Depth range and Shanks are all. Pages is
one choice: *Across datasets* turns the probe block off and shows the Sessions
section instead, and the reverse. The picker then
lists one entry, *the probe: <n> units ...*, with **<**, **>** and its star
off, the count line *Laid out on the probe: <n> tiles* and the note *<n> tiles:
<n> units ...* (`figureProbeTiles`' count); **Preview** draws every tile, an
axes per tile and panel (appdata `ProbeTile`), the status line reading *"<id>
on <dataset>: <n> tiles ..."*; the tree groups the figure under *On the
probe*; and **Generate selected figure** writes one page for the dataset, a
`<n> tile(s)` results row, the status bar reading *Generated <id>: 1 page (<n>
tiles) on 1 dataset(s), 1 file(s) in ...*.

Its section 5w drives the label variables on a raster over a PSTH, Auto on: a **{x}** button (Tag
`labelVariables`, holding its field) sits beside the figure's Title, the panel's Title, X axis, Y axis, a
layer's Name and the Text note; its menu lists the variables under Alignment, Trials, Observation, Data and
Figure, each with its value on the preview at the selected panel (*{Line} ... (now: Stim)*); two items picked
on the PSTH's X axis make *Time (s) re {Line} {Edge}* in the field and the config, an undo step, and the
preview's x label shows it filled in; in the Text note the variable goes at the end of the last line. The menu's
last item and **Help → Label variables** open one list window, its rows the variables with their values now, and
a row clicked says it copied its variable. With a dataset variable on the active dataset's loaded source
(*probeDepth* = 1234), the menu has *Dataset variables* with *{probeDepth} Probe Depth (um) (now: 1234)*; picked
into the X axis it draws *Depth 1234*, and a new value (1500) set on the source, then `autoFigurePreview`, draws
*Depth 1500*.

Its section 5x drives the preview's badge on a raster over a PSTH: it says **Drawn** only for a drawing of the
figure as it is now. With Auto off, a title typed from a timer while the preview computes (the runner's polls let
it in) leaves the preview that finishes *Out of date*, the tree's mark too, its drawing without the title, and
**Preview** then draws it; another dataset picked while it computes leaves the drawing of the first *Out of date*,
and **Open in window** computes it again first, so the window is the active dataset's. A look remembered in the
preview's editor (its OK: `onRemember`, then the redraw) stays **Drawn**, the drawing's key holding the look
(`FigurePreviewDrawn`) and the tree, marked again, plain, and *Undo Remember looks* leaves the drawing that shows
it *Out of date*; one remembered in an **Open in window** figure's editor leaves the preview
*Out of date* too. An Export tab page 1.5 times larger draws the preview again at its new scale (`renderFigure`'s
`Scale`, as `previewScale` gives it) from the result it holds, nothing computed and no busy card, and marks the
other figure's kept preview out of date in the tree; shown again with Auto off, that one is drawn on the new page
from what it holds, nothing computed, no busy card: **Drawn**. While a run goes (one figure on one dataset, from a timer), an observation picked
draws nothing and leaves the drawing *Out of date*, and **Export preview** then computes the observation picked
first, its window naming it; with Auto on, a y axis moved to the right while a run goes leaves it *Out of date*.

Its section 5h drives the figure tree and a panel's note and overlays, from no figure (it, too, sets the Auto slider to 1
for its length). Three figures (two rasters over PSTHs, one continuous
panel) are grouped *Per unit (2)* and *Per channel (1)*, then *Enabled (3)*, then
flat, each leaf reading as the grouping says, and picking a leaf edits that
figure while picking a header leaves it selected. The check boxes are clicked at
the pixel where MATLAB draws a box (a click on a name changes nothing): a figure's
box unticks it in the config, the editor's **Enabled** box and the group's
half-filled box following, and a group's box ticks, then unticks, its figures
without touching the other group's. **All**, **Invert** and **None** act on every
figure. **Up** moves a unit figure past its group's other, not past the channel
figure between them; a figure alone in its group has neither button, and ungrouped
both go over the whole list. A new app restores **Group by** and a collapsed
group from the preferences, and expanding the group forgets it. On the PSTH
panel the Annotations section (Ctrl+0: the Text note and Overlays sub-headings) shows, the note's look rows
grayed out until it has text; text, a place and a color reach the panel's `note`
and the preview draws it (a `note` text in that color); **Add patch**, its edges,
**Add line**, **Duplicate** and **Remove** reach the panel's `overlays` (each with
`panel` `"all"`), the preview draws the patch, and the section titles count them;
the raster panel has none of its own, going back to the PSTH loses nothing, and
`gatherConfig` after the apply gives the panel's note and overlays back unchanged.
The **X axis** and **Y axis** rows set the PSTH's y label and side (the preview
draws them; the side is grayed out on a stacked PSTH), and `onFigureAxisEdited`
(the label's right-click menu) sets them through the editor's path, each edit a
step of the undo history (**Undo Label text**, **Undo Axis side**). The PSTH's
axes' own menu holds both labels' text, both sides and the every-panel moves;
**Move every panel's X axis to top** puts the raster's and the PSTH's x axes on
top (one time axis, on the raster) as one undo step; the raster's hidden x label
keeps a text given to it, the status bar saying the stack does not show it; an
every-panel move that changes nothing says so.

Its section 5h.arrange drives Arrange over the preview, with the Auto slider at 1
(every edit), on a Raster over PSTH figure grouped by
Depth. The button on gives a hidden overlay axes over the page (limits 0-1) and a
box per panel at its rect, the selected one blue, the outline hidden. A drag
is driven through the boxes' listeners with
`images.roi.ROIMovingEventData(prev, cur)`: a resize of the PSTH's right edge
moves its box and its fields only, the release is one undo step (*Resize
panel*) laid out in place (the same line handles); a panel added gets its box;
a move 2 px off a neighbor snaps flush, its axes moved along, with an
alignment line and the readout in cm, the config unchanged; Escape puts the box
and the axes back until the release, which changes nothing; Alt moves it
freely; a step of a drag is timed (median of 20, drawn; under 100 ms); three panels in a row snap to an equal
spacing (two *= ... cm* readouts) and to an equal width (*= raster_1*, the
outline); a resize that parts the PSTH from the raster is laid out in
place (the layout's box at the new height, the same lines, the raster where it was) and leaves the preview out of date
(*Laid out ...*), as does a move that snaps a panel flush against another, and a move over the out-of-date preview is
laid out too. Arrange off with Auto off leaves it so; with Auto on over its limit the settle timer leaves it so; with
Auto on and the drawing quick enough the timer draws it again (the panels moved drawn anew); Arrange on again shows the
same boxes, none made. A press on a box that was not selected changes its box and fields at once and fills the
editor's rows from a timer after the release. `EphysFigGenApp.snapRectFor` (the private `snapRect`) is checked on
unit cases: the same edge, abutting, a center, the page's edge, equal
spacing beyond a neighbor and between two, an equal size, only the dragged
edge, the grid, no reach (Alt), a corner. After a click on the page, three
arrows are one undo step of one snap step each, Shift ten, Ctrl a preview
pixel, Alt+Right a resize; the guides go after a second, an editor edit takes
the arrows back, Ctrl+Alt+Up still selects. Shift+click on psth_2 after a
click on psth_1 selects both (both blue, psth_2's line thicker); a drag of
psth_2 moves psth_1 by the same shift (its box and plot along the way), one
step *Move panels*; a resize widens both alike (*Resize panels*); Escape puts
both back; an arrow nudges both; a plain click on one keeps both until the
release (the window's `WindowButtonUpFcn` called), then selects it alone; a
box's Remove panel removes both (*Remove panels*). **Set corners** locks the boxes
and takes two clicks (the window's `CurrentPoint` set on the page, the
overlay's `ButtonDownFcn` called); Escape after the first, or a click off the
page, cancels. **New panel** with `Where="draw"` adds a panel at two clicks,
and its window offers *Draw it on the preview (two clicks)*, OK starting the
clicks. With the panels on the left 60 % of the page the legend floats: its
dashed box dragged makes `legend_1` there (*Add panel*), the PSTH's plot area
unchanged. With Auto off a typed x moves the box over the out-of-date
preview; another figure not drawn and a probe figure get no overlay and say
why; the button off takes the overlay away, the outline and Ctrl+Click back.

Its section 5h.align drives Arrange's align bar on a Raster over PSTH figure with the two panels apart. Arrange on
shows the bar in the template controls' cell (the preview the same size), its align buttons on with one panel
selected and Space's on with two. Left by the boxes puts the PSTH's rect at the raster's left edge, one undo step
*Align panels*, laid out in place (the same lines, no busy card); by the axes the two plot areas' left edges meet
(under a pixel), and by the axes and labels the labels' left edges (as laid out, and by the axes' `TightInset`);
one panel alone goes to the page, its labels the padding from its edge. Three panels in a row are spaced evenly by
their labels (the two gaps under a pixel apart, one undo step *Space panels*), then with a Gap of 0.5 cm by their
boxes from the leftmost. The choices are saved as preferences, the Gap reads 0.197 in inches, and Arrange off
brings the templates back. `figureAlign` itself is checked in `test_EphysAnalysisFigures` section 5.

Its section 5q drives the figure templates and the **Apply last change...**
button, from no figure, with Auto off and the templates folder (beside the
tests' temporary preferences) emptied, and a fresh undo history (the sections
before can fill its 100 steps). The template row sits above the preview,
every control in it, Apply in green and Remove in red, each button at least
30 px high, Apply, Update, Remove and Export off with no template. After a font
size edit of the first of three figures the button is on with the Edit menu's
item, its tooltip *Apply last change to figures: Font size (Ctrl+...)*, and
pressing it opens Apply to figures with the other two figures (canceled).
**Save as...** from a script keeps the figure as *Card* (listed, picked, its
shape in the tooltip, the buttons on), and from its window, answered from a
timer, under another name (the figure's id offered). **Save as panel type...**
under the figure list opens its window with **A panel type too** ticked and keeps
the figure as *Card panel*, marked *(panel type)* in the list and listed by
`FigureTemplate.panelTypes` after *Raster over PSTH*; `onNewPanel(Set="Card panel")`
places its panels below the third figure's panel in one undo step, the figure
keeping its font size; Undo, and the template is removed. **Apply...** in its window
lists the three figures with the one shown ticked; applied to the second and
third it gives both the raster over PSTH and the font size, the third keeping
its own title and being off, the first untouched, as one undo step
(**Apply template Card to 2 figures**), which Undo takes back. `New=true` adds
it as a fourth figure, selected, with an automatic id; `Parts="style"` gives a
figure the appearance alone, its panels kept. **Update** remakes *Card* from
the figure shown (its description kept; the figure it was applied to keeps its
font size); **Export**, **Remove** (the list then empty) and **Import** bring it
back by its own name; **Report issue** opens the issue window titled
*[Bug] Figure templates:* with the template's file in its report.
`test_FigureTemplate` checks `FigureTemplate` itself
([Tests](EphysAnalysis.md#tests)).

<!-- wiki
## Related

- [The analysis app from the command line](Analysis-App-Command-Line): `app.Plots`, the figures as objects
- [Analysis configs](Analysis-Configs): every field of the config the app edits
- [Analysis scripting](Analysis-Scripting): the runner, generated scripts and the compute / render functions
- [Output files](Output-Files) and [Loading outputs](Loading-Outputs): what the analysis reads
- API: [EphysFigGenApp](API-EphysFigGenApp), [EphysAnalysisConfig](API-EphysAnalysisConfig), [EphysAnalysisRunner](API-EphysAnalysisRunner), [EphysAnalysisScript](API-EphysAnalysisScript), [Analysis functions](API-Analysis-Functions)
-->
