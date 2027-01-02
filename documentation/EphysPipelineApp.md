# EphysPipelineApp

`EphysPipelineApp` ([source](../pipeline/@EphysPipelineApp/EphysPipelineApp.m)) is
a programmatic `uifigure` GUI (a `handle` class, not an App Designer `.mlapp`)
for the preprocessing pipeline. It edits **one pipeline config**
([`EphysPipelineConfig`](EphysPipeline.md)) and runs it with
[`EphysPipeline`](EphysPipeline.md#ephyspipeline) over an
[`EphysProject`](EphysProject.md). It is used to:

- pull a subject's sessions from the source (Intan or Open Ephys recording +
  ePsych file, paired by name) into local session folders, verified;
- scan a folder tree for recordings (Intan, Open Ephys GUI sessions, TDT
  Synapse blocks, or the universal binary format);
- assign probe maps and channel exclusions;
- mark manual artifact periods and configure automatic detection;
- run Kilosort4 (optional) and associate sorted output;
- derive LFP / MUA / spike-band `.mat` files;
- detect spikes by threshold into a `.mat` (sorted units stay in the sorting
  folder);
- export an NWB 2 file;
- run an analysis config (figures, figure files, a report) from the
  [analysis app](EphysFigGenApp.md) over the processed datasets;
- associate Epsych2 behavior sessions;
- review sorted units and open them in phy;
- write synthetic datasets of simple, exactly known units and evoked
  potentials around the events of a built-in task;
- free local disk space once datasets are preprocessed (raw recordings with a
  verified copy on the source, sorter copies of the recording);
- save the config, and generate scripts that reproduce the run.

Reading, filtering, sorting, conversion and export all happen in
[`EphysDataset`](EphysDataset.md) and `EphysPipeline`; the app edits the
config, chooses datasets, shows progress, and keeps the per-dataset
associations in each dataset's manifest. Anything the app runs can be run
without it from the saved config.

Installation (MATLAB, conda environments, GPU) is covered in
[INSTALL.md](../pipeline/INSTALL.md). This page is the reference for every
control; the [pipeline app guide](pipeline-app-guide.md) is the place to
start.

## Launching

<!-- wiki: This page and the tab pages are the reference for every control. New to the app? Start with the [pipeline app guide](pipeline-app-guide.md). -->

```matlab
EphysPipelineApp                 % open the window
app = EphysPipelineApp;          % open and keep a handle (app.Config, app.Project, ...)
EphysPipelineApp(Splash=false)   % no startup window
```

The constructor builds the UI, restores preferences, opens the last config
file if it still exists (else starts from defaults, "Untitled"), lists the
probe folder and scans the config's project when its root is there. The app
opens on the Project tab.

**Startup window.** While the app starts, a small window in the middle of
the screen shows its name, its version (the release, the commit and the
commit's date and time), whether a newer version is on GitHub, the step
under way (each tab built, the preferences, the config opened, the scan's
datasets) and a progress bar. It stays above all other windows, MATLAB's
included, without taking the focus. The main window is built hidden and
shows when it is ready;
the small one then closes. Alerts raised meanwhile (a config that cannot
be opened, datasets scanned with a problem) show on the main window once it
is up, and a [sorting queue kept](#queued-sorting-runs) for the scanned
root is offered then. `Splash=false` starts without the small window; that
is the default under `matlab -batch` (the test runs). The class is
`AppSplash` (`pipeline/AppSplash.m`), shared with the analysis app and the
channel mapper: on Windows a Windows Forms window on a thread of its own
(`pipeline/private/AppSplashHost.cs`, compiled once into `tempdir`; it
paints without `drawnow`, so the hidden main window is not pushed to the
screen piece by piece, and it answers Windows while MATLAB is busy),
elsewhere a uifigure kept on top (`WindowStyle` `"alwaysontop"`).

**Newer version.** The first startup window of a MATLAB session asks GitHub,
in the background (`backgroundPool`), whether the repository's `main` has
commits this copy lacks (`ephysUpdateCheck`, GitHub's compare API; a copy
without git compares the `VERSION` release numbers). The line under the
version reads *Checking GitHub for a newer version ...* until the answer is
in, then *This is the latest version on GitHub.* or *A newer version is on
GitHub: N commits newer. Update with git pull.*; offline it says GitHub
could not be reached. A newer version is also written in the Command Window,
with the `git pull` command for this folder. Later startups in the session
reuse the answer. Nothing is fetched or changed. `Splash=false` asks nothing.

Most of a start is MATLAB making the window's
components, so the hidden window is laid out once, when it shows (the
status bar is not painted before), with the Project tab's contents alone:
each other tab is laid out the first time it is shown.

**Startup scan.** The reopened config's project root is scanned as **Scan**
does, its progress on the startup window. **File > Scan the project at
startup** turns this on or off (on by default, remembered between launches);
off, the window opens at once and **Scan** is left to the Project tab. A root that is not there is not
scanned, and neither is one on a network share (a `\\server` path or a
mapped network drive) that does not answer within 5 s (`folderReachable`):
the status bar says which and why, and **Scan** waits for when it can be
reached. The config reopened is the last file opened or saved: after **New
config** (no file yet) the next launch still reopens that file. A scan opens
only the recording files that are new or changed since this computer last
read them ([What Scan does](#what-scan-does)), so the first scan of a
project on a computer is the slow one.

**New config**, **Open config...**, **Open recent**, **Create synthetic test
project...** and closing the window ask first when the config has unsaved
changes (**Save** / **Discard** / **Cancel**). While a field holds text that
cannot be read (**Max workers**, a Kilosort4 or Spikes number), none of these
goes on: an alert names the field, so that no change is lost unseen; correct
it, then try again. Closing also asks before it
leaves a copy running (**Close anyway** / **Stay open**): the copy finishes on
its own, but nothing is left to verify it or write its `session_manifest.json`;
**Copy selected** again later completes and checks it. It asks the same when
Kilosort4 runs are queued and not started, because closing drops them. Then it
cancels a running pipeline, stops the app's timers (the Kilosort4 and copy
monitors, the resource monitor) and saves the preferences. Python processes
that are already sorting keep running.

## Window layout

<!-- wiki: ![The Project tab of a scanned project](images/app-project-tab.png) -->

- **Menu bar**
  - **File**: New config (Ctrl+N), Open config... (Ctrl+O), Open recent (the
    last 8 files), Save config (Ctrl+S), Save config as..., Export copy of
    config..., Generate script (Compact (loads the saved config)... |
    Standalone (every parameter written out)...), Create synthetic test
    project... (see [Synthetic test project](#synthetic-test-project)), Open
    analysis app... (see [The analysis app](#the-analysis-app)), Channel
    mapper... ([`ChannelMapperApp`](ChannelMapperApp.md), as the Probe tab's
    **Map channels...**), Lab Database... (Ctrl+Shift+D; see
    [Lab database](database.md)), Close.
  - **Dataset**: one checkable item per scanned dataset; the checked one is
    the [active dataset](#which-dataset-does-an-action-act-on). **View
    manifest...** at the bottom opens the active dataset's manifest in the
    [manifest viewer](ManifestViewerApp.md); **View impedance...** its Intan
    impedance file in the [impedance viewer](ImpedanceViewer.md), on its
    probe: a sortable table, the probe colored by impedance and a histogram.
  - **Run**: Validate config, Show plan, Run pipeline (Ctrl+R), Rehearse (no
    files), Cancel, and the check item **Ask before running** (on by default:
    a run asks first, see [Validate, plan, run](#validate-plan-run)).
  - **Help**: opens the [GitHub wiki](https://github.com/dstolz/ephys_analysis/wiki)
    in the browser. Help for this tab (the page for the tab that is shown),
    Documentation home, **Keyboard shortcuts and right-click menus** (a window,
    not a wiki page: the menu shortcuts, the keys of the Visualize and
    Artifacts plots and the right-click menus), App guide, Quick start, App overview, Output files,
    Troubleshooting and FAQ, Scripting guide, Pipeline configs, Lab Database
    Help (the page made from [database.md](database.md)), and Help: the lamp and
    Help: the Database window (the lab database client's own wiki). If no
    browser opens, an alert shows the address.
    Its last two items file against the
    [repository](https://github.com/dstolz/ephys_analysis/issues) instead:
    **Report an issue on GitHub...** and **Request a feature on GitHub...**
    (see [Reporting an issue](#reporting-an-issue)). The very last,
    **About EphysPipelineApp**, shows the version and git commit of the
    code, the repository folder and the MATLAB release; **Copy** puts them
    on the clipboard.
- **Toolbar**, under the menu bar: the menus' most used commands as icons,
  each calling the same method as its menu item. Its tooltip names the
  item's shortcut, if it has one (Ctrl, or Cmd on a Mac). In groups:

  | Tool | Menu item |
  | --- | --- |
  | New config, Open config, Save config | File (Ctrl+N, Ctrl+O, Ctrl+S) |
  | Validate config, Show plan (runs nothing), Run pipeline, Rehearse (no files), Cancel run | Run (Run pipeline: Ctrl+R) |
  | View the active dataset's manifest | Dataset → View manifest... |
  | Open analysis app, Copy files for the analysis app, Channel mapper | File |
  | Help for this tab | Help |

  Run pipeline and Rehearse are off while a Run goes, and Cancel run is on
  only then, as on the Run tab. The icons are
  `pipeline/icons/toolbar/<Tag>.svg`.
- **Title**: `Ephys pipeline - <config name>  [<file>]`, with `*` in
  front while the config has unsaved changes.
- **Tab strip**: one button per tab, colored by the tab's state
  ([The tab strip](#the-tab-strip)), with a short bar between groups of tabs.
  The open tab's title is bold, with a blue underline.
- **Status bar** (bottom): the last action on the left, a suggested next step
  on the right ([The status bar](#the-status-bar)).

### The tab strip

The tabs, in workflow order:

| Tab | Use it to |
| --- | --- |
| [Copy](#copy) | copy subjects' sessions (a recording and its Epsych2 file) from the source to local session folders, by hand or at an interval ([scheduled copy](#scheduled-copy)); stitch restarted ePsych sessions |
| [Project](#project) | name the config, scan a folder for recordings, tick the datasets to process, set the output root and the source settings, associate Epsych2 sessions |
| [Trials](#trials) | review and approve how the trials pair with the trial digital line, name the digital lines, prefetch the lines of many datasets |
| [Probe](#probe) | pick probe maps, assign them, exclude bad channels |
| [Artifacts](#artifacts) | set the common reference, set up and preview automatic artifact detection, mark manual periods |
| [Sorting](#sorting) | configure Kilosort4, associate sorted output, open phy |
| [Signals](#signals) | derive LFP / MUA / SPIKE / AUX / CSD signals |
| [Spikes](#spikes) | detect spikes by threshold |
| [Export](#export) | write an NWB 2 file |
| [Analysis](#analysis) | run an analysis config from the analysis app over the selected datasets: its figures and report |
| [Diagram](#diagram) | see a diagram of what the config does; click a box to open its settings |
| [Run](#run) | validate, plan and run; watch progress, results and the computer's load |
| [Review](#review) | inspect sorted units and their quality metrics, add notes, open phy |
| [Visualize](#visualize) | plot the recording, the sorting `.bin` or a derived signal, with sorted units and detected spikes over it; open the Artifacts tab's plot to mark periods by hand |
| [Synthetic](#synthetic) | design, preview and write a synthetic dataset |
| [Clean up](#clean-up) | free local disk space once datasets are preprocessed, or remove what chosen steps wrote |

Each tab button shows an icon above its title
(`pipeline/icons/tabs/<title>.svg`, lower case without spaces) and is colored
by the tab's state. Its tooltip says why. A tab that needs attention also
carries a sign after its name, so the color is not the only cue: `!` for amber
(**Probe !**) and `x` for red (**Run x**), and while that tab is shown the
status bar's right side gives the first reason in place of the suggested next
step (`TabState`, `TabReason`; `syncTabStrip`, `showTabReason`). A short vertical bar separates the
groups: Copy | Project to Analysis | Diagram, Run | Review, Visualize |
Synthetic | Clean up.

| Color | State | When |
| --- | --- | --- |
| gray | disabled | Artifacts, Sorting, Signals, Spikes, Export, Analysis: the step is switched off. The Artifacts tab still turns amber or red for the common reference's (`Reference` section's) and ICA denoising's (`ICA` section's) problems, since every step reads them |
| green | ready | the step is enabled and its settings raise no issue. Project: datasets are scanned. Trials: every selected pairing is approved. Probe: every selected dataset has a probe: its own, a probe rule's or the default |
| amber | needs attention | config warnings for the tab. Project: no datasets scanned. Trials: some selected pairings are not approved. Probe: selected datasets without a probe, or whose probe file is not there |
| red | error | config errors for the tab; a run refuses to start |
| blue | busy | Run while the pipeline runs; Copy while a copy runs in the background |
| white | neutral | Copy, Diagram, Run, Review, Visualize, Synthetic and Clean up otherwise; Probe and Trials when there is nothing to judge |

### Button icons

The buttons of the tabs show an icon left of their name, in the toolbar's
style, so an action is found at a glance and means the same on every tab:

| Icon | Means |
| --- | --- |
| a play arrow | run: **Run this step**, **Run pipeline**, **Run now**. Dashed: **Rehearse (no files)** |
| a red square | stop or cancel a job that is running |
| an eye | preview: nothing is written |
| an open folder | browse for a folder or a file |
| a folder with an arrow | open a folder in the file explorer |
| two circling arrows | refresh or reload: read it again |
| an arrow turning back | reset to the defaults, or restore |
| a plus, a bin | add an entry, remove the selected one |
| a light bulb | suggest (bad channels, channels to leave out of the reference) |
| ticked rows with an arrow | apply to the ticked datasets |

On a colored button (blue, green, red) the icon is white. The colored
buttons, a tab's main actions, always keep their name.

A button shows its icon alone where the icon is one everybody knows and the
button sits beside what it acts on; its tooltip then starts with its name,
and this page calls it by that name:

| Button | Where |
| --- | --- |
| **Browse** (the open folder) | after a folder or file field, on every tab but Project |
| **Refresh** (the circling arrows) | the Probe tab's probe folder, the Sorting tab's phy line, the Diagram tab's bar |
| **Previous** and **Next** (`<` and `>`) | each Dataset box, the Artifacts plot's artifact stepper, the Visualize plot's event stepper |
| **Page back**, **Page forward**, **Zoom in**, **Zoom out**, **Taller**, **Shorter**, **Auto scale**, **Reset view** | the toolbar above the Visualize plot |
| **?** | the Artifacts and Visualize plots' help |
| **Hide controls** / **Show controls** (an arrow up to a line / down from it) | the Artifacts and Visualize plots: at the right end of the controls above the plot, and beside the note above the plot while they are hidden |

The icons are `analysis/icons/buttons/<name>.svg` (`buttonIcon`), shared
with the analysis app.

### The status bar

The left side of the status bar shows the last action. The right side
suggests the next one from the project's state: scan a project; assign probes
(while some datasets have none, their own or the default); enable steps; run
the pipeline (with the count of sorted datasets); once every dataset has
sorted output, run the remaining steps or open Review. Tabs post their own
hints there too.

### The analysis app

**File → Open analysis app...** opens [`EphysFigGenApp`](EphysFigGenApp.md),
a separate window for quick-look figures of this project's outputs (PSTHs,
rasters, evoked potentials, rates, tuning, probe maps). With a project root
set it opens on that root, output root, name pattern and Open Ephys recording
mode, with the analysis app's own last config and its figures, that config's
source switched to this project (so it is unsaved there, as its status bar
says); with no last config, on a new quick look config. Without a project
root it opens its own last config as it is. The Project tab's **Tools**
panel opens it on chosen datasets the same way. It reads the files the pipeline wrote and
changes nothing here. It lives in the repository's `analysis` folder: when
that folder is not on the path, an alert says so.

### Copying files for the analysis app

**File → Copy files for the analysis app...** (the folder-arrow tool on the
toolbar) copies just the files [`EphysFigGenApp`](EphysFigGenApp.md)
reads, for the ticked datasets (every dataset when none is ticked), to
another folder, so the analysis runs on another computer without the
recordings or the rest of the pipeline's outputs. The window
([`AnalysisCopyDialog`](../pipeline/AnalysisCopyDialog.m)) has the
destination, the choices below, and a table with a row per dataset (untick a
row to leave it out) showing its file count and size, the progress of the
copy and what is missing (no behavior file, no sorted units, ...).

| Choice | Copies |
| --- | --- |
| always | `<Name>_manifest.json`, `<Name>_behavior.mat`, `<Name>_favorites.json` (when the dataset has stars), and the smallest extract file (the digital events are in it) |
| Signal files | the extract files holding LFP, MUA, SPIKE, AUX and / or CSD (a box each; a file with several is copied once). Default: LFP, MUA, AUX and CSD. A dataset without one of the AUX or CSD files is copied without it, the note saying *no AUX file* or *no CSD file* (a preference saved earlier keeps its boxes) |
| Detected spikes | `<Name>_spikes.mat`, for figures that observe or read detected spikes |
| Sorted units | *Essential files* (default): spike times, clusters and templates, the channel files, `params.py`, `settings.json` and the `cluster_*.tsv` tables, without the large feature files; *Whole folder*; or *None* |
| Sorted binary | the `.bin` / `temp_wh.dat` the sort read (large). Without it the unit waveforms are drawn from the templates |
| Probe file | the probe `.json` the manifest names, put beside the manifest |
| If the folder has files | *Replace changed files* (default), *Keep existing files* (copy only the missing ones) or *Make a new `_v2` folder* |

Each dataset goes to `<folder>\<subject>\<session>` (its key, as the
[Transfer section](#copying-the-outputs-elsewhere) lays out), copied in the
background by `OutputTransfer` (robocopy, Windows only), so the window can
stay open while the copy runs; **Stop** ends it and keeps what is copied.
**Check the copies by checksum** adds a SHA-256 pass. The choices and the
destination are remembered (preference group `AnalysisCopyDialog`).

**After a Run.** The Run tab's **Copy files for the analysis app** box (the
config's `AnalysisCopy` section, saved with the config) does the same copy
without the window once a Run has made the files. It uses the choices and
the destination last used in the window, so choose them there once and close
the window (or press **Copy**) to keep them; a Run with the box ticked and no
destination ever chosen is refused up front. The box is read by the app, not
by `EphysPipeline.run`. A Run that ran to its end and was not a dry run
copies the datasets it processed, in the background, with their progress in
the last row of the Run tab and the details in the Run log (lines starting
`[analysis copy]`):

- a dataset with an error among its results is left out (its files may be
  incomplete);
- a dataset whose background sort is still going (`launched` or `queued`) is
  copied when that sort ends, and not at all when it fails or is stopped.
  This wait is lost when the app is closed, which asks first;
- what the window would list as missing (no behavior file, no sorted units,
  ...) is logged per dataset.

The config does not validate with **Copy outputs to** set to **move**: the
move removes the outputs here once they are copied, while the files for the
analysis app are read from them.

On the other computer, `EphysFigGenApp("<folder>")` finds the datasets
(a root of outputs without recordings is read as its datasets). The manifest
names the probe file by its path on the pipeline computer; the analysis uses
the file of the same name beside the manifest when that path is not there
(`DatasetOutputs.probeFile`), so probe maps and depth order work from the
copy. The list of files for a dataset is
[`DatasetOutputs.analysisFiles`](DatasetOutputs.md#files-for-the-analysis-app).

### The config model

Every control on the Project through Analysis tabs is bound to a section of
`app.Config`. Editing a control re-gathers the config
(`gatherConfig`), pushes the new settings into the scanned datasets, syncs the
enable states (tab strip colors and the Run tab's checklist) and updates the
unsaved marker. **Open** / **New** push a config into the controls
(`applyConfig`). Each step has an **Enabled** box on its own tab; the Run
tab's checklist shows the same boxes.

What the app holds lives in one of three places:

| Where | What | Saved |
| --- | --- | --- |
| the pipeline config (a `.json` file) | every step's settings and which steps are enabled, the project root, output root and name pattern, the source settings, the digital-line names and polarity, the dataset selection | by **File → Save config**; `*` in the title marks unsaved changes |
| each dataset's manifest (`<Name>_manifest.json` in its recording folder) | what belongs to one recording: its probe, excluded channels, manual artifact periods, ICA components, sorted-output folder, Epsych2 session and trial-pairing cuts | at once, when they change; a config never holds them |
| the app preferences ([Preferences](#preferences)) | what belongs to neither: the window, the probe folder, the phy command, recent configs, table layouts and sorts, display options, the Copy, Synthetic and Clean up tabs' settings | on close, and when some of them change |

So one config can run on another project, and what was decided about one
recording survives a rescan, a new config and a script that runs the same
recordings.

Opening a config whose values some fields cannot show (a number outside a
field's limits, an unknown dropdown value) lists them in an alert: those
fields show another value, the working config is what the controls show, and
the title marks it unsaved. A config the controls cannot show at all is
refused, and the one shown before stays (at startup: the defaults). A config
for another project root drops the scanned project, whose ticks do not become
the config's selection: **Run** and **Show plan** then need a **Scan** of the
config's root (`EphysPipelineApp:NoProject` /
`EphysPipelineApp:OtherProject`).

Text fields that hold channel lists and notch frequencies are kept as typed;
they are parsed when a run starts, and a run reports the first field it
cannot parse. The Kilosort4 parameter fields are parsed on every edit: while
one does not parse, the working config keeps its last good values, the status
bar says why (`EphysPipelineApp:SortingNumber`), and **Run**, **Save**,
**Save as**, **Export copy**, **Validate** and **Generate script** refuse.

Write a typed number with a decimal point and no thousands separator: `4.5`,
`1200`. In the Spikes tab's number fields, the Kilosort4 fields that take one
number and the good-unit criteria, text with a comma is refused, never read as
another number. **Preview** and **Neighbors...** on the Spikes tab then say why
and do nothing else.

While a run is under way, config edits are not pushed onto the datasets it is
processing (they are when it ends), **Scan** and **Refresh metadata** are
off, and the edits that change the datasets are refused: probe, exclusions,
**Left out** and **Suggest**, **Detect / Preview**, behavior **Associate
file** / **Clear**, manual periods, the sorted-output folder, the Trials
tab's approve, prefetch and write, and the Source settings (a rescan).

### Which dataset does an action act on?

There are two kinds of target. Batch work uses the **ticked** rows of the
Project table. Everything that works on one dataset uses the **active
dataset**. There is always exactly one active dataset once a project is
scanned (after a rescan, the one that was active, found again by its folder
when it is still there; else the first). You choose it in any of three
places, and all of them always show the same one:

- the **Dataset menu** (the active dataset is checked). It lists the datasets
  ticked in the Project table, including ticked rows the filters hide;
  every dataset, ticked or not, is under its **All datasets** submenu;
- a **Dataset** box on the Trials, Probe, Artifacts, Sorting, Spikes and
  Visualize tabs. It lists the same ticked datasets (every dataset
  when none is ticked), never an unticked one, each marked with how far
  that tab's work on it has gone, and has buttons to step through them ([The Dataset boxes](#the-dataset-boxes));
- a click on a row of the Review tab's **Datasets** table, which lists the
  same datasets with the state of their sorts (see [Review](#review));
- a click on a row of the **Project table** (the active row is bold on light
  blue; no row is highlighted while the filters hide it, but it stays
  active).

A click on an unticked row makes that dataset active on the Project tab
(its notes, source settings and tags), but the Dataset boxes and the Review
tab's **Datasets** table never list it. When you open a tab with one of them
while the active dataset is unticked, the next ticked dataset after it
becomes active, so the tab always works on the dataset its box shows.
Choosing an unticked dataset under **Dataset → All datasets** while such a
tab is shown opens the Project tab on it; tick it to work on it on the other
tabs.

When the active dataset changes, results shown for the previous one are
cleared: a loaded trial pairing, the Artifacts preview and the Spikes
preview. The Review tab names the new dataset's sort (at once when the tab
is open, else when you open it) and reads it when you press **Load dataset**;
the Visualize tab loads the new dataset itself. Until it does, a Visualize plot of the previous dataset stays on screen, the status
line names the dataset it shows. A plot stays tied to the dataset it was drawn from: a rescan finds
that recording again by its folder.

| Action | Target |
| --- | --- |
| Trials: every control but Prefetch ticked; Probe: Exclude channels, the channel-count check; Artifacts: Detect / Preview, Manual periods...; Sorting: Use folder / Use auto / Open in phy, Optimize for probe (a probe rule's probe, else the default probe, when the dataset has none); Spikes: Preview; Analysis: Open report / Open figures folder (the active dataset's first); Visualize (its **phy** button too); Review; Project: Associate file / Clear, the Tools panel set to **Active dataset** | the **active dataset** |
| Run pipeline, Dry run, Run this step, Plan, Signals / Export / Analysis target tables; Project: Match behavior for ticked, the Tools panel set to **Ticked datasets**; Clean up: Preview and the files it lists | the rows **ticked** in the Project table (`Project.Selection = "list"`), or **all** datasets when none are ticked (`"all"`) |
| Trials: Prefetch ticked; Probe and Artifacts: Apply to ticked datasets | the rows **ticked** in the Project table; with none ticked it asks you to tick some |
| Probe: Assign to ticked datasets | the rows **ticked** in the Project table, or the **active dataset** when none are ticked |
| Project: Tags... (and Dataset → Tags...) | the rows **selected** (highlighted) in the Project table, ticked or not, or the **active dataset** when none is selected |
| Project: Stitch... (and Dataset → Stitch recordings...) | the rows **selected** (highlighted) in the Project table, ticked or not: two or more recordings, or one stitched dataset to undo it |
| Project: a click on a Tags cell | that row's dataset (it becomes the active one) |
| Probe: Assign to all datasets | every dataset |

### The Dataset boxes

Each item of a tab's **Dataset** box is a mark, the dataset's name and a
note on what that tab is for, e.g. `✓ rat12_260101_120000  (prefetched,
pairing approved)` on the Trials tab. The mark:

| Mark | Means |
| --- | --- |
| ✓ | done: what the tab is for is done for this dataset |
| ○ | still to do |
| – | nothing to do there (e.g. no trial source, on the Trials tab) |

| Tab | ✓ when | The note |
| --- | --- | --- |
| Trials | the trial pairing is approved (– without a trial source) | `prefetched` (the digital lines are kept in `<Name>_events.mat`, or loaded on the tab) or `not prefetched`; then `pairing approved` (`(auto)` when **Auto approve when the counts match** did it), `pairing to review` (recorded, not approved) or `not paired` |
| Probe | the dataset has a probe whose file is there | the probe's file name, `default: ...` (the default probe), `rule: ...` (a probe rule's), `missing: ...` (its file is not there) or `no probe`; then `N excluded` when channels are excluded |
| Artifacts | the automatic detection (when on) is kept, and the ICA model (when ICA is on) is fitted with nothing for a run to stop on (– with both off and nothing detected) | `12 artifacts detected` (by a run or the precompute) or `not detected`; with ICA on, `ICA: 2 removed`, `ICA: none removed`, `ICA fitted` (no components chosen yet: the rules pick them on the first read), `ICA to review` or `ICA not fitted` |
| Sorting | the dataset is sorted | `sorted: 12 good units`, `curated in phy: 9 good units` (once phy changed the sort); or `not sorted`, `sorting now`, `queued to sort`, `sorted output missing` (a pinned folder that is not there) |
| Spikes | its spikes file is written | `detected 2026-12-01` (the day it was written) or `not detected` |
| Visualize | every step switched on (sorting, signals, spikes) has its output (– with none on and nothing to show) | what there is to show over the recording: `sorted`, `signals`, `spikes`; an output of a step switched on that is not there yet reads `not sorted`, `no signals`, `no spikes`; `recording only` when there is nothing else |

The box's tooltip says what its marks and notes mean. Beside the box (under
it on the Artifacts and Visualize tabs) are three buttons:

| Button | What it does |
| --- | --- |
| **Previous** (`<`) | makes the dataset above in the box active |
| **Next** (`>`) | makes the dataset below in the box active |
| **Next ○** (*Next* and an arrow at a circle) | makes active the next dataset in the box marked ○ (still to do on that tab); the search starts after the active dataset and wraps around. The status bar names it and how many more are left, or says none is |

A button is grayed out when it has nowhere to go: **Previous** on the first
dataset, **Next** on the last, **Next ○** when no other dataset is marked ○.
The Trials tab's **Approve, next** goes to the same dataset **Next ○** would.

The marks and notes come from what the datasets hold and from the files in
their output folders, read once for every dataset when the Project table is
built (one listing of each output folder), and again for the active dataset
when it changes, when you open its box, and after an action that writes one
of those files (**Load**, **Prefetch ticked**, an ICA fit or choice, **Read
events** on the Visualize tab). The end of a run rebuilds the table. A file
written outside the app shows when the table is next rebuilt (**Scan**, or a
change to its filters).

## Typical workflow

0. **Copy** (when the recordings are still on the source): find the subjects'
   sessions for the day, check the pairing, **Preview (dry run)**, then
   **Copy selected**. The copy runs in the background, so the rest of the app
   stays usable; the copied sessions open as the project when it finishes. If
   it is canceled or interrupted, **Copy selected** again completes it. A
   [Scheduled copy](#scheduled-copy) does the copying by itself, at an
   interval, without MATLAB open.
1. **File → New** (or open a saved config). Name it on the Project tab.
2. **Project**: set the project root, press **Scan**; set an output root and
   the name pattern (and the source settings, for Open Ephys or TDT
   recordings). Tick the datasets to process.
3. **Behavior** and **Trials**: a copied session's Epsych2 file is associated
   at the scan; otherwise point the Project tab's **Behavior files (Epsych2)** panel at the
   Epsych2 files. On the Trials tab, name the digital lines if needed (Open
   Ephys `TTL4` → `InTrial`), then review and approve each dataset's pairing,
   or let **Auto approve when the counts match** approve the clean ones.
4. **Probe**: pick a probe map, **Assign to all datasets** or set it as the
   config's default probe. Enter per-recording **Exclude channels**.
5. **Artifacts** (optional): set the common reference, and ICA denoising if
   many channels share noise ([ICA components](#ica-components)); tune and
   preview the detector; mark manual periods on its plot (**Manual periods...**).
6. Enable the steps you want on their tabs (**Sorting**, **Signals**,
   **Spikes**, **Export**, **Analysis**) and set their options. Each tab has **Run this
   step** for a single step over the selected datasets. For **Analysis**,
   make an analysis config in the analysis app first (**Open in the
   analysis app**) and choose it. The **Diagram** tab shows what the config
   does.
7. **Run**: **Validate**, **Show plan**, then **Run** (or **Rehearse (no files)**).
8. **File → Save config**. Each run has already saved its standalone script
   in the project root (**Save the pipeline script on each run**, Project
   tab); **Generate script** writes either form wherever you choose.
9. **Review**: inspect sorted units, or open them in phy. After curating in
   phy, run **Export** again (with **Overwrite**) so the NWB file carries the
   curated labels.
10. **Clean up** (optional): once the outputs are written, free the local
    disk space the raw recordings, the sorting copies of them and the
    Visualize tab's envelopes take.

No data at hand? **File → Create synthetic test project...** writes a
complete test project (recordings, Epsych2 sessions, sorted output, a
config) and opens it; see [Synthetic test project](#synthetic-test-project).

---

## Copy

Copies recording sessions from the source to local session folders: by hand,
or at an interval with a [scheduled copy](#scheduled-copy). Recordings that
are already local need no copy: start on the [Project](#project) tab. Each
session is two separate artifacts, written by different software (possibly on
different PCs and clocks):

| Artifact | Source path |
| --- | --- |
| ePsych behavior file | `<ePsych root>/<SUBJ>/<name>.mat`, e.g. `SUBJ-ID-1026_03-Jan-2026_4Hr.mat` |
| Intan RHX recording folder | `<recording root>/<SUBJ>/<SUBJ>_<yyMMdd>_<HHmmss>/` |
| Open Ephys GUI session folder | `<recording root>/<SUBJ>/<SUBJ>_<yyyy-MM-dd>_<HH-mm-ss>[<appended text>]/` (holding `Record Node <id>`) |
| TDT Synapse block | `<recording root>/<SUBJ>/<SUBJ>-<yyMMdd>-<HHmmss>/` (a tank named by the subject, holding the block's `.tsq` / `.tev`) |
| Intan impedance file (optional) | `<recording root>/<SUBJ>/<SUBJ>_<yyMMdd>_<HHmmss>_impedance.csv`, saved by RHX beside the recording folders |

An ePsych file's start time is read from the file (`Info.StartTime`), since
ePsych names its files by the day only; a file named
`<SUBJ>_<yyMMdd>T<HHmmss>.mat` starts at the time in its name instead. A
`.mat` in the subject's folder that is not an ePsych session, belongs to
another subject (`Info.Name`) or has no start time is skipped, and the log
says why. A file last written before the days asked for is not read: it
started before them. When the ePsych root has no folder for the subject, the
files named `<SUBJ>_*.mat` directly in the root are used.

A recording folder is recognized by its name, with the subject ID matched
exactly: first by the **Name pattern** (the [Project](#project) tab's, shown
on this tab too; so
`{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}` finds
`SUBJ-ID-1026_Psychometric_251231_113438`), then by the formats' own
patterns `{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}`,
`{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*` and
`{SubjectID}-{Date:yyMMdd}-{Time:HHmmss}` (TDT). A Name pattern without a
`SubjectID`, `Date` and `Time` is left out, and the log says so. A folder
that matches none is skipped, and the log names the patterns tried. The
folder is read by whichever reader claims it.

Each recording takes its impedance file, if it has one: of the files named
`*_impedance.csv` beside the recording folders, the one measured on the
recording's day nearest its start, before or after it (RHX saves the
impedances just before a recording, under its name, or just after it). Two
recordings of a day with one impedance file both take it. The time is the one
in the name, else the file's own. A file of the days searched that no
recording takes is named in the log. View a copied impedance file with
**Impedance** in the Project tab's Tools panel, or **Dataset → View impedance...**
([ImpedanceViewer](ImpedanceViewer.md)).

A session is copied to
`<Destination>/<SUBJ>/<recording folder name>/`: the recording folder's
whole contents (for Open Ephys, the Record Nodes and everything under them),
the ePsych file and the impedance file under their original names,
`session_manifest.json` and `session_copy_robocopy.log`. The impedance file is
checked like the recording's files, so a session copied before impedance files
were copied is completed with it by the next copy (**If it exists**
`resume`). [Clean up](#clean-up) keeps it when it removes the raw files. Scanning the
destination as a project associates that ePsych file with the recording
(`associateFolderBehavior`), so the **Behavior** column is filled without
any behavior search folders.

<!-- wiki: ![The Copy tab after Find sessions and Preview](images/app-copy-tab.png) -->

The tab only collects
settings and shows results. The pairing rules are in
[`findCopySessions`](../pipeline/findCopySessions.m) and the copy rules in
[`copySessions`](../pipeline/copySessions.m), which work the same from a
script:

```matlab
T = findCopySessions("SUBJ-ID-1255", "260916");                 % or [datetime datetime]
T = findCopySessions("SUBJ-ID-12*", "260916");                  % every subject whose folder matches
T = findCopySessions("", "260916");                             % every subject
R = copySessions(T(T.Status == "paired", :));               % dry run (the default)
R = copySessions(T(T.Status == "paired", :), DryRun=false, Verify="hash");
T = pairCopySessions(T, [2 3]);                                 % one recording, one ePsych file, by hand
T = stitchCopySessions(T, [4 5]);                               % one recording, two ePsych files

[R, job] = copySessions(T, DryRun=false, Background=true);   % returns at once
while ~job.Done
    [R, job] = copySessions(job);                           % poll; no waiting
end
```

`findCopySessions` errors with `findCopySessions:RootNotFound` when a root is
not a folder (the source drive is not mounted, say), and with
`findCopySessions:Canceled` once its `CancelFcn` (asked before each subject,
folder and header read) returns true. `copySessions` is a dry
run unless `DryRun=false`. It copies `recording_only` and `epsych_only` rows
only with `IncludeUnpaired=true` and `ambiguous` rows only with
`IncludeAmbiguous=true`, and with
`MinQuietTime` skips a row whose source changed less than that long ago.

| Control | Meaning |
| --- | --- |
| Subject ID, From, To | the subjects and an inclusive range of days (To blank = one day). **Subject ID** takes one or more IDs and patterns separated by spaces or commas. An ID is matched exactly: `SUBJ-ID-125` never matches `SUBJ-ID-1255_...`. In a pattern `*` stands for any run of characters and `?` for any one character, matched against the whole names of the subject folders under the roots (case sensitive, as the file names are): `SUBJ-ID-12*` is `SUBJ-ID-120`, `SUBJ-ID-1255`, ..., `SUBJ-ID-12?` only the 10-character ones. Blank (or `*`) is every subject, i.e. every folder directly under the ePsych root and the recording roots. Each subject is paired on its own, and the table lists one subject after another |
| ePsych root, Recording roots, Destination | defaults `S:/RIG3_Backup_2025/epsych_files/Data`, `S:/RIG3_Backup_2025/intan_files/Data`, `D:/EPHYS`. **Recording roots** is a list separated by `;` (e.g. an Intan share and an Open Ephys share); its **Browse** (the folder button) adds a folder to the list. Each box is an editable drop-down: type a folder or pick one of the last 10 entered in that box (typed, picked or browsed to; newest first, each folder once whatever its case or slashes; for Recording roots, whole `;` lists). **Forget...** opens that box's list to remove entries from it (the box keeps what it shows, and no folder is touched). The lists are kept with the other Copy tab preferences |
| Name pattern | the Project tab's [Name pattern](#name-pattern-and-token-columns), shown here too: one setting, saved with the config (not a Copy tab preference), so editing it on either tab changes both. **Find sessions** matches recording folder names with it first, then with the formats' own names (above); **Save schedule** saves it with the schedule |
| Max lead (min), Max lag (min) | an ePsych file is a candidate for a recording when it starts no more than *lead* before it (default 10) and no more than *lag* after it (default 2, for clock skew) |
| Ambiguity margin (s) | default 30; see below |
| Min duration (min) | default 2. A recording shorter than this is never paired; see below. 0 pairs every recording |
| Find sessions | pair by name, using the **Duration** of each recording (from its headers: Intan `.rhd` headers and `.dat` sizes, the Open Ephys sample counts of every recording in the session) for the minimum; then read the **Trials** (elements of the ePsych file's `Data`) of the listed sessions. A header that cannot be read is logged and leaves the cell blank. **Format** says which reader reads the folder (Intan, Open Ephys, Binary; blank when none does). **Cancel** in its progress window stops the search at the next subject, folder or header, and leaves the table as it was |
| Verify | checked once a session has been copied. `size`: every copy has its source's size and modified time (to 2 s): robocopy gives a file its full size as soon as it starts it and the source's time only once it has finished it, so the size alone would pass a file stopped part way; `hash`: also a SHA-256 checksum of the source and the copy (reads every file twice more, in the engine), not read again for a session whose manifest already records matching checksums |
| If it exists | a destination folder that exists, is not empty and does not match the source (by size and time): `resume` (default) completes it, copying only the files that are missing or differ, also over a file here that is newer than its source (so keep a changed file elsewhere first; the Preview says so); `skip` leaves it alone; `error` reports it as `failed`. One that already matches is reported `already_present`. A file that is not in the source is never touched. A row whose session folder already holds another behavior file (the other pairing's: stitched against not stitched) fails whatever this says: remove that file by hand to copy the row. So does a row whose session folder would be its own recording folder, or lie inside it: choose another **Destination** |
| Pair selected rows | makes the selected recording row and ePsych row (click, then Ctrl-click) one `paired` session, copied into one folder: exactly one recording folder and one ePsych file. See [Pairing by hand](#pairing-by-hand) |
| Stitch selected rows | merges the selected rows (click, then Ctrl- or Shift-click) into one `stitched` session: they must hold exactly one recording folder and at least two ePsych files. See [Stitching](#stitching-epsych-files) |
| Unpair / unstitch | puts the selected rows that you paired or stitched back as Find sessions listed them; a row it paired itself is left alone |
| Preview (dry run) | reports what a copy would do, including a free-space check, how much of a partial copy is already there and how much is left to copy; writes nothing |
| Copy selected | copies the ticked rows **in the background**: the app stays usable, a progress panel opens above the table and the table's **Result** column tracks each row (see [Watching a copy](#watching-a-copy)). The button becomes **Cancel copy**, which stops at once: robocopy is ended, or the SHA-256 being taken stops part way, and the row becomes `canceled`. The file being copied or checksummed is left part way; what has been copied is kept, and **Copy selected** (`resume`) completes it later. With steps ticked on the [Precompute for curation](#precompute-for-curation) panel, the copied sessions are then precomputed in the background |
| After copying, open the copied sessions as the project | after a batch in which no session failed, sets the Project root to the folder holding the copied (and already present) sessions, scans it and makes the first copied session the active dataset (for an Open Ephys session split into one dataset per recording, its first part folder). When the copy ends while a pipeline run is under way, the project stays as it is, and the status bar and the tab's log say which folder to set as the Project root and scan once the run has finished |

The table lists one row per recording, and one per ePsych file that has no
recording, one subject after another, each by time. The line above it counts
the rows:
`2 paired, 0 stitched, 1 recording only, 1 ePsych only, 3 ambiguous; 2 ticked.`
The log under the table records every step, including
the names in the subject folders that did not parse: those are skipped,
never guessed at.

| Column | Meaning |
| --- | --- |
| Copy | tick to include the row in **Preview** and **Copy selected** |
| Status | `paired`, `stitched`, `recording_only`, `epsych_only` or `ambiguous` (see **Pairing** below) |
| Subject, Date | the session's subject ID, and the day it was recorded (the recording's start, else the ePsych file's); a header click sorts the sessions ([Sorted tables](#sorted-tables)) |
| Recording folder, Format | the recording folder, and which reader reads it (`Intan`, `Open Ephys`, `Binary`; blank when none does) |
| Recording time, Duration | the start time in the folder name, and the length read from the headers |
| ePsych file, ePsych time, Trials | the behavior file, the start time in its name, and its number of trials (for a stitched row every file, joined by `+`, and the total) |
| ePsych - recording | the time between the two starts (negative: the behavior started first, which is normal) |
| Impedance | the recording's impedance file, copied with it (blank: none that day) |
| Destination | the local session folder |
| Result, Message | what Preview or the copy did with the row: `planned` (Preview), `copying`, `copied`, `already_present`, `skipped`, `failed` or `canceled` |
| Note | why a row is unpaired or ambiguous; for a stitched row, each file's start |

### Watching a copy

While a batch is in flight a progress panel sits between the options and the
table, and closes again when the batch is done:

| | |
|---|---|
| headline | what is being done to which session: `Copying session 2 of 4   SUBJ-ID-1255_260914_101756`, or `Verifying (SHA-256) ...` during the checksum pass and `Stitching ePsych files for ...` while a stitched row is written |
| bar + percentage | the whole batch, counting the checksum pass as the two extra reads it is (`Verify=hash` makes copying the first third of the work) |
| detail line | the bytes of the batch that have moved, then the file the engine is on: `4.9 GB of 11.2 GB   amplifier.dat` |
| rate + time left | measured from the bytes themselves over the last 15 s, and from the fraction and how long it has taken so far, smoothed so it counts down steadily (*about 3 min left*, the words every time left in both apps uses). Neither is shown until there is enough of the copy to measure (the time left: 1% and 5 s) |
| **Result** column | the session being copied shows its own percentage (`copying 42%`, `verifying 42%`), the sessions behind it in the batch show `waiting`, and each becomes `copied` / `already_present` / `failed` when the batch is verified, or `canceled` |
| **Copy** tab button | goes blue (busy) for as long as a copy is running, so it is visible from whichever tab the app has moved on to |

The copy percentage moves file by file, never ahead of what has been
copied: robocopy says nothing until it exits, so while it runs the engine
looks at the session's destination files about once a second and counts the
ones that are finished (the source's size and modified time). A large file
counts only once it is finished. The checksum percentage moves within a file,
as far as each SHA-256 has read. Closing the app stops the watching, not the
copy (see [`copySessions`](../pipeline/copySessions.m)).

**Pairing.** Names are parsed with strict, fully anchored patterns; any other
name in the subject folders is skipped and listed in the log. Candidate
pairs are resolved one-to-one across all of them at once, nearest |Δt| first,
so a file never goes to whichever session happened to be listed first. If a
file has a second candidate whose |Δt| is within the ambiguity margin of the
best one, every file linked to it by a candidate pair is marked **ambiguous**
and none of them is paired. Rows spanning midnight appear under either day.
A recording shorter than **Min duration** takes no part in the
pairing, so an aborted recording can neither claim the ePsych file nor make
the real recording ambiguous. It is listed as `recording_only` with the reason in
**Note**. A recording whose headers cannot be read has no known duration and
is paired as usual. An Open Ephys session is one row whatever its number of
recordings: it is copied whole, and its duration is that of all of them.

| Status | Row color | Ticked after Find | Copied |
| --- | --- | --- | --- |
| `paired` | white | yes (also when you pair it) | yes |
| `stitched` | blue | yes, when stitched | yes, with its ePsych files stitched into one |
| `recording_only`, `epsych_only` | orange | no (tick by hand) | only when ticked |
| `ambiguous` | red | no (tick by hand) | only when ticked |

A ticked `ambiguous` row is copied on its own, to the folder in its
**Destination** column: the recording without an ePsych file, and each ePsych
file into a folder of its own. The app does not choose between the candidates
named in **Note**. To copy the recording with one of them, [pair the two
rows](#pairing-by-hand) first. If the recording's ePsych files belong together,
[stitch them](#stitching-epsych-files) instead.

**Copying.** Nothing in the source tree is modified, renamed, moved or deleted.
Before anything is copied, the free space under Destination is checked against
what is left to copy (the whole size of each missing or unfinished file,
nothing for a finished one), and the copy stops if there is too little.

The copying itself does not happen in MATLAB. `copySessions` plans the batch,
writes it as a job file and launches
[`copy_engine.ps1`](../pipeline/copy_engine.ps1) detached (Windows PowerShell
5.1, which ships with Windows), which runs
`robocopy <src> <dest> [files] /E /Z /MT:8 /R:3 /W:5 /NP /LOG+:<log>` **once
per source folder** rather than once per file — a folder of 200 files costs one
robocopy call instead of 200, which is worth seconds to minutes per session.
`/MIR`, `/MOV` and `/PURGE` are never used, so a file in the destination that is
not in the source is left alone; `/E` keeps empty source subfolders. Exit codes
8 and above, and negative ones, are failures. A robocopy ended from Task
Manager or `taskkill` exits with code 1 as if all went well, so after each
session the engine checks every file whose source has not changed since
robocopy started: one that is not finished fails the session. The engine reports one JSON line per file, which the
app tails; MATLAB keeps the decisions (what may be copied, what counts as
verified, the ePsych stitching, the manifest).

Because the engine is a separate process, the copy is non-blocking: the app
polls it twice a second and everything else stays usable. A copy even survives
closing the app — it finishes on its own, and the app says so before it closes.

**Resuming.** `/Z` makes robocopy finish a partially transferred file instead of
starting again, and it skips a file that is already there with the same size and
timestamp. With `If it exists = resume` a destination that holds part of a
session is therefore completed rather than refused: the missing files are
copied, the short or mismatched ones finished, and the rest left untouched. A
file robocopy was stopped in has its full size but not the source's time, so
it is copied again. So is a file whose SHA-256 differed from its source's
(`hash`): `session_manifest.json` records it, and the next copy replaces it
whatever **Verify** says. This
is what makes a canceled copy, a full disk or a dropped network share
recoverable — press **Copy selected** again. `skip` and `error` keep the old
behavior and never write into such a folder.

**Verification.** A whole session is copied before any of it is checked, so a
session that fails verification keeps its complete partial copy and is marked
`failed`. MATLAB checks each destination file's size and modified time itself;
with `hash` the
engine is then run a second time to take the SHA-256 of every source and
destination file, except for a session found complete whose manifest records a
finished copy with matching checksums: it is `already_present` and its files
are not read again. Each session is handled separately, so one failure does not
stop the others. The failed sessions of a batch are listed, with the reason,
in one alert. `session_manifest.json` is written for every session copied
or found present (not by **Preview**); one that records a finished copy is kept
while the session is found complete, and one left by a canceled or failed
copy is replaced. The manifest
([schema](file-formats.md#copy-manifest-session_manifestjson)) records the
source and destination paths, the reader of the recording, both times and Δt,
the pairing status, every file's size (and hashes),
how many files were already present, `ifExists`, for a stitched session the
stitched file and each source ePsych file with its trial count
(`epsych.stitch`), the copy start and finish times, the host, the user, and the
function version and git commit.

### Pairing by hand

When the times do not decide which ePsych file belongs to a recording
(`ambiguous` rows), or lie too far apart to be paired (`recording_only` and
`epsych_only` rows), pair them yourself. Click the recording's row, Ctrl-click
the row of its ePsych file, and press **Pair selected rows**
([`pairCopySessions`](../pipeline/pairCopySessions.m)). The two rows become one
`paired` row, ticked, that is copied into one session folder like any other
pair. The times are not checked; **Note** says *paired by hand* and how far
apart they are. A candidate you did not pick keeps its own row, still
`ambiguous`.

Pairing only changes the table. **Unpair / unstitch** puts the rows back, and
so does **Find sessions**. A session folder that already holds another
behavior file fails the row: remove that file by hand first.

### Stitching ePsych files

When ePsych was stopped and started again during one recording, the
recording has several ePsych files, and pairing gives it at most one of them.
Select the recording's row and the rows holding its other ePsych files, and
press **Stitch selected rows**
([`stitchCopySessions`](../pipeline/stitchCopySessions.m)).
Rows of any status can be merged, including ambiguous rows and a row stitched
earlier. The files are always stitched in chronological order, whatever order
the rows are selected in. The stitched row keeps the recording folder and its
destination. **ePsych file** lists every file joined by `+`, **ePsych time**
and **ePsych - recording** belong to the earliest file, **Trials** is the total, and
**Note** gives each file's start relative to the recording. Stitching and
unstitching only change the table. **Preview** stitches the files in memory, so
files that cannot be stitched (different subjects, a session that starts
before the previous one's last trial, no start time) fail the row there,
before anything is copied.

The copy writes the ePsych files as one Epsych2 session,
`<earliest file name>_stitched.mat`, in place of the individual files
([`stitchEpsychSessions`](EphysPipeline.md#epsych2-sessions)). The session folder
therefore holds a single behavior file, which Scan associates with the recording
and the Trials tab pairs like any other. That file is checked right after it is
written. It must list the same source file names and sizes and hold as many
trials as they do. With `hash`, its `Data` and `Info` must also equal a fresh
stitch of the sources, and the SHA-256 of every source and of the file are
recorded. A destination that already holds a stitched file made from other
versions of the sources is `skipped` (or `failed`), like any other differing
copy. A session folder copied earlier with the other pairing (its ePsych file
unstitched, or stitched when this row is not) fails the row: remove that
behavior file by hand first.

### Precompute for curation

Curating a new session waits for a few slow things: the digital lines read
before the Trials tab pairs the trials, the ICA model fitted before the ICA
components window opens, the artifact detection behind the Artifacts tab's
**Detect / Preview**, and the envelope the strip under its plot (and the
Visualize tab's overview) draws. Each is kept in a file next to the dataset's
outputs and reused while what made it is unchanged, so the **Precompute for
curation** panel has them done right after a copy, while nobody waits
([`SessionPrecompute`](../pipeline/SessionPrecompute.m)):

| Control | Meaning |
| --- | --- |
| Trial pairing | read the digital lines once and keep them (`<Name>_events.mat`), for a dataset with an Epsych2 session (or a TDT block's epocs). With `Behavior.AutoApprove` in the config, a pairing whose trial and interval counts match without cuts is approved, as the Trials tab's **Prefetch** does; one that needs a person is left for the Trials tab |
| ICA fit | with ICA on in the config: the bad channels suggested and the ICA model fitted (`<Name>_ica.mat`), as the app and a run fit it: with the config's own settings, the steps placed before ICA in the **Denoise order** taken out of the fit sample first. With **Enable automatic detection** on and **Detection** before **ICA**, the fit leaves out the periods the detection finds: *Artifact detection* runs before *ICA fit* then, and the fit takes its periods; without that step ticked, the fit detects them and keeps them in `<Name>_artifacts.json` as that step would. With **Selection** `auto` the suggested components are chosen; with `manual` they are left for the ICA components window |
| Artifact detection | the automatic detection of the config's Artifacts, Reference and ICA settings, kept in `<Name>_artifacts.json` with its per-channel counts (whether or not the config's automatic detection is on). The reference channels and bad channels are settled first. With ICA on and placed before **Detection** in the **Denoise order**, and the components not chosen yet (`manual`), the detection waits: the next precompute of the session detects once they are chosen. With **Detection** before **ICA** it reads without ICA, never waits, and runs before *ICA fit* |
| Overview envelope | the envelope of the recording as stored (`<Name>_envelope_recording.dat`). With ICA on and the dataset's ICA model there (**ICA fit**), also the envelope of the ICA components' activity (`<Name>_envelope_components.dat`), the lines of the strip that show where ICA is active. It never fits a model itself: without one, the message says the components' activity waits for the ICA model |
| Config + **Browse** | the pipeline config (`.json`) the precompute uses. Use the one you curate with: each file is kept with the settings that made it, and one made with other settings is made again when you curate. Blank: this app's config file (save it first: the precompute reads the file, so unsaved edits do not count) |
| Time limit (min) | a scheduled run starts no precompute step after this many minutes (default 120, 1 to 720), so it does not hold up the next copies; the step under way finishes, and the next run does what is left. **Copy selected** has no limit |
| Use process pool | artifact detection on the config's process pool (its Parallel section): faster, but the computer is busier while you curate. Off (default): one chunk at a time |
| Stop | stops the precompute of the last **Copy selected**. What it has finished is kept; the step under way is dropped |

Nothing is ticked at first; the panel's settings are preferences. With a step
ticked:

- **Copy selected** precomputes, once the batch is done, every session it
  copied or found already present that holds a recording, oldest first. It
  runs in a hidden MATLAB of its own, at below-normal priority, so the app
  stays free: the panel's second row shows where it is
  (`Precomputing 2 session(s) in the background (40%): 1 of 2: ...`) and then
  how it went (`Precompute done at 15:42: 2 dataset(s): 6 computed, 2 ready.`,
  red when a step failed); its tooltip and the log list what each dataset's
  steps did. As each dataset is done, the open project's dataset of that
  recording reads its manifest again, so the bad channels, reference
  channels, ICA components and approved pairings are the app's too. Sessions
  copied while a precompute runs go in the next one. The job runs on if the
  app is closed; its files (settings, state, log) are under
  `%LOCALAPPDATA%\ephys_analysis\precompute_jobs` and are deleted after a
  week.
- **Save schedule** takes the steps, config, time limit and process pool
  with the other settings: each [scheduled run](#scheduled-copy) then
  precomputes after copying.

Each step's result is one of `computed` (done now), `ready` (already current:
only checked, which takes seconds), `skipped` (does not apply: no trial
source, ICA off, no recording, or a pipeline run is using the dataset),
`waiting` (artifact detection waits for the ICA components), `failed` or
`not reached` (the time limit, or **Stop**). A dataset a pipeline run is
using (its run lock) is left alone, and while the precompute works on a
dataset it holds that lock.

On the Artifacts tab, a detection kept with the tab's settings is shown at
once, without reading the recording: when the tab opens, when it shows
another dataset, and when **Detect / Preview** is pressed (see
[Artifacts](#artifacts)). The same from a script:

```matlab
R = SessionPrecompute.run(folders, Config="D:/configs/curate.json");      % in this MATLAB
R = SessionPrecompute.run(folders, Config=cfg, Steps=["pairing" "envelope"]);
job = SessionPrecompute.start(folders, Config="D:/configs/curate.json");  % in a hidden MATLAB
while ~job.Done
    pause(2);
    job = SessionPrecompute.poll(job);
end
SessionPrecompute.countText(job.Results)     % "2 dataset(s): 6 computed, 2 ready"
```

### Scheduled copy

The **Scheduled copy** panel sets up a Windows Task Scheduler task that copies
new sessions at an interval ([`CopySchedule`](../pipeline/CopySchedule.m)). The
task starts MATLAB in the background (`MATLAB.exe -batch`: no desktop, no
window), which finds and copies the new sessions and exits. Neither the app nor
MATLAB has to be open, so sessions keep arriving in the destination for as long
as the computer is on.

A schedule copies with the roots, destination, pairing options, **Verify** and
**If it exists** above, and the Project tab's **Name pattern**, as they are
when it is saved: after changing the Name pattern, save the schedule again.
The panel holds only what is its own:

| Control | Meaning |
| --- | --- |
| Subjects | subject IDs and patterns separated by spaces or commas, searched as **Find sessions** searches them; `*` alone is every subject. Each run looks at the subject folders on the source again, so a subject that matches is copied from the first run after its folder appears. Blank: the Subject ID above; blank there too: `*` |
| Every (min) | how often Windows starts a run, 5 to 1440 (default 60). Runs are on the clock: every 60 min is on the hour, every 15 min on the quarter hours |
| Days back | each run searches this many days, ending today (default 3; 1 = today only). A session already copied (its `session_manifest.json` records a finished copy, or Clean up has removed files from it) is left alone, so looking back costs little, and a run never copies files back; a recording copied on its own that now pairs still gains its ePsych file. It is how a run missed while the computer was off, or the source unreachable, is caught up |
| Quiet (min) | a session whose source changed within this many minutes is left for a later run (default 15), so a recording that is still being written, or still being synced to the source, is never copied half way. Every file and folder of the session counts |
| Run | **while I am signed in** (default): whenever you are signed in to Windows, with the screen locked too; no password. **even when I am signed out**: also after a restart or a sign-out. Windows asks for your password once, in a console window of its own, and keeps it with the task; the app never sees it. Save again after a password change. Some accounts are not allowed to run tasks while signed out: Windows then refuses, and the status line says so. Mapped drive letters do not exist outside a sign-in, so in this mode their paths are saved as UNC paths (`S:/...` becomes `\\server\share\...`) |
| Save schedule | saves the settings and creates (or replaces) the task |
| Remove | deletes the task. Copies already made, the log and the last run's summary are kept |
| Run now | has Windows start a run at once, in the background |
| Open log | the schedule's log: every run, every session |

The line under the controls says when the next run is and how the last one
went, e.g. `Every 60 min, while you are signed in: SUBJ-ID-1255 to D:/EPHYS.
Next run 15:00. Last run 14:00: 1 copied, 3 already present.` Its tooltip lists
the settings and what the last run did with each session it did not find
already copied. It is refreshed when the Copy tab is shown and, while a run is
under way, every few seconds. Problems are shown in red: a failed run, a
password Windows no longer accepts, a task disabled in Task Scheduler, or code
or a MATLAB that has moved.

**What a run copies**: the paired sessions of the days searched, with the same
checks as **Copy selected**. A run leaves these alone, and reports them in the
log and on the status line:

| Status | Session |
| --- | --- |
| `already_present` | a session copied before: its `session_manifest.json` records a finished copy, or Clean up removed files from it (`<Name>_cleanup.json`). It is left as it is even when files are missing from it: copying files back is done on the Copy tab. A recording copied on its own before its ePsych file existed is the exception: once it pairs, the run adds the ePsych file |
| `ambiguous` | an ambiguous pairing, never copied automatically: [pair it by hand](#pairing-by-hand) on the Copy tab |
| `unpaired` | recording only or ePsych only |
| `needs_stitching` | a paired recording with another ePsych file that starts during it: ePsych was restarted. Stitch the files on the Copy tab and copy it from there |
| `stitched_by_hand` | a session copied by hand with stitched ePsych files (its `session_manifest.json` says so), also when a later ePsych file starts during the recording: copying its paired row would add a second behavior file to the folder |
| `skipped` | its source changed within the quiet time, or another copy is writing it at that moment. A later run takes it |

**Precompute.** With steps ticked on the
[Precompute for curation](#precompute-for-curation) panel when the schedule
was saved, each run then precomputes the sessions of the days it searched
that hold a recording and are copied (`copied`, `already_present`,
`stitched_by_hand`), oldest first, with the config named there (read afresh
on each run). What is already current is only checked, so a session is
precomputed in full once and then costs seconds; one left by the time limit,
or waiting for ICA components chosen by hand, is done by a later run. A
precompute that fails, or cannot start (its config is not there), does not
fail the run: the status line adds `Precompute: 2 dataset(s): 6 computed,
2 ready.` (or why it did not run), and its tooltip what each dataset's steps
did.

**Two copies never write one session.** Every copy batch in flight (from the
app, a script or a scheduled run) keeps a job folder under
`%LOCALAPPDATA%\ephys_analysis\copy_jobs`, and a batch skips a session that
another batch is writing at that moment, saying so in its **Message**. This
matters when **Copy selected** runs while a scheduled run copies the same
session: copy it again once the other batch has finished.

**The task** is `\ephys_analysis\Copy sessions (<user>)` in Task Scheduler. It
never runs twice at once, runs on battery, starts a run missed while the
computer was off or asleep as soon as it is back, and stops a run after 12 h. It
runs the code and the MATLAB it was saved from, so save the schedule again after
moving either. MATLAB starts in the schedule's folder,
`%LOCALAPPDATA%\ephys_analysis\copy_schedule`, and runs the empty `startup.m`
kept there instead of yours. That folder also holds the settings, the log, the
last run's summary and MATLAB's own output of the last run (see
[What the app writes to disk](#what-the-app-writes-to-disk)). The same from a
script:

```matlab
sch = CopySchedule;                        % this Windows user's schedule
s = CopySchedule.defaults();               % roots, pairing, EveryMin=60, LookBackDays=3, QuietMin=15, ...
s.Subjects = ["SUBJ-ID-1255" "SUBJ-ID-13*"];   % or "*": every subject
s.Precompute = ["pairing" "ica" "artifacts" "envelope"];   % optional: after copying
s.PrecomputeConfig = "D:/configs/curate.json";              % needed with Precompute
s.PrecomputeMaxMin = 120;                  % no step started after 120 min
sch.save(s);                               % write the settings, create the task
st = sch.status();                         % next run, last run, problems
sch.startNow();                            % a run now, in the background
out = CopySchedule.copyNew(s);             % one run's work, in this MATLAB
sch.remove();
```

### After copying

A copied session folder is an ordinary recording folder: scan it on the
[Project](#project) tab (**After copying, open the copied sessions as the
project** does that). An Open Ephys session needs the Open Ephys name pattern
there ([Open Ephys sessions](#open-ephys-sessions)). Because
`session_manifest.json` records where each file came from and its size, the
[Clean up](#clean-up) tab can later remove the local raw recording of a
preprocessed session while the source still holds every file with the same
size and modified time, and the clean-up record says where to copy it back from. Copying it
again with **If it exists** = `resume` copies only the missing files.

The tab's settings (the subjects, roots, pairing and copy options and the
Precompute panel, not the dates) are preferences. The scheduled copy keeps its own settings file, which
its task reads.

## Project

The Project tab is where a config starts: name it, point it at a folder of
recordings and scan it, choose where the outputs go and how dataset names
split into tokens, tick the datasets to process, and associate each recording
with its Epsych2 session.

<!-- wiki: ![The Project tab of a scanned project](images/app-project-tab.png) -->

| Control | Meaning |
| --- | --- |
| Config name, Description | `cfg.Name`, `cfg.Description`. The name is in the title bar and in the name of the script a run saves |
| Project root + Browse... + Recursive + **Scan** | `Project.Root`, `Project.Recursive` (on by default: every subfolder of the root is searched; off: only the root and the folders directly in it, for a flat project or to keep deeper folders out). **Scan** finds the recordings and reads them ([What Scan does](#what-scan-does)). Off while a run is under way |
| Refresh metadata | re-parse all headers: every recording file is opened again, also those a scan leaves closed as unchanged ([What Scan does](#what-scan-does)). For a file that was written again in place (off while a run is under way). Datasets that cannot be read keep what was read before and are named in an alert; **Cancel** on the progress dialog stops before the next dataset |
| Save the pipeline script on each run | `Project.SaveScript` (default on): each run, not a dry run, saves the config's standalone script as `<project root>\pipeline_<config name>.m`, replacing the one the previous run saved; a file of that name that no run saved is left as it is ([details](EphysPipeline.md#run)) |
| Output root + Browse... | `Project.OutputRoot`: each dataset writes to `<root>/<Name>`, its **output folder**; blank = next to the recording, in the recording folder |
| Tag new datasets + Choose... | (under **Scan**) `Project.AutoTag` and `Project.NewDatasetTags`: each dataset a scan finds for the first time gets these tags ([Tags for new datasets](#tags-for-new-datasets)) |
| Name pattern + Columns | `Project.NamePattern`: how each dataset name splits into tokens ([Name pattern and token columns](#name-pattern-and-token-columns)); one checkbox per token, ticked tokens (`Project.TokenColumns`, default `SubjectID`) become table columns after Name. The label right of the **Tags:** filter shows how many names match, or the pattern error. After a scan that found Open Ephys sessions whose names do not match, the status bar suggests `{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*` |
| Filter | (right of **Tags...**) one editable dropdown per name-pattern token, listing the values found (`-` = the name does not match). Rows whose token does not match are hidden; type `*` / `?` wildcards or comma-separated alternatives (case-insensitive). Filters are a view only (no step reads them), [saved with the config](#saved-filters); ticks on hidden rows stay in the selection (the label shows `showing k of n (m ticked hidden)`) |
| **Tick Datasets**: **All Visible**, **All Selected**, **Clear all ticks** | **All Visible** ticks every shown row (the filters hide the others); **All Selected** ticks the rows selected in the table (Shift / Ctrl+click selects several; the active dataset's row when none is) and leaves every other tick as it is; **Clear all ticks** unticks every row, shown or hidden, and with no row ticked a run, a plan and every step take all the datasets. After a scan the panel's title counts the ticked datasets out of all of them, rows the filters hide included: **Tick Datasets (2 of 5)** |
| **Tags...** | edits the tags of the datasets on the selected rows (Shift / Ctrl+click selects several), ticked or not, or of the active dataset when no row is selected; also **Dataset → Tags...** ([Dataset tags](#dataset-tags)) |
| **Stitch...** | makes the recordings on the selected rows (Shift / Ctrl+click selects several) one dataset, for a session that was interrupted and restarted; with one stitched dataset selected, undoes it. Also **Dataset → Stitch recordings...** and **Unstitch recording...** ([Stitching recordings](#stitching-recordings)) |
| Tags: filter | (under the token filters) the tags picked or typed (**any of** / **all of** them), the tags to leave out (**not**) and a search over the name, key and tags, all applied, as in the [dataset browser](EphysDatasetBrowser.md) ([Dataset tags](#dataset-tags)). A view only, like the token filters, and [saved with the config](#saved-filters); ticks on hidden rows stay in the selection |
| Status: filter | (under the **Tags:** filter) a box per state a dataset can be in; ticked, only the datasets in that state show ([Status filter](#status-filter)). A view only, like the other filters, and [saved with the config](#saved-filters) |
| **Source settings** panel (under the table) | the reader options of the **active dataset's** recording system (the [`Acquisition` section](EphysPipeline.md#acquisition)); the panel's title names the system and only its controls show. They are the config's, so they apply to every dataset of that system in the project, and a change rescans the project. **Open Ephys** ([Open Ephys sessions](#open-ephys-sessions)): what a session with several recordings is (**join recordings** = one dataset, **one dataset per recording** = part folders created in the session folder, **single recording only** = refused), **Record node**, **Stream** and **Event stream** (blank = automatic; the event stream is the stream whose TTL events to use when they are recorded on another stream than the continuous data, an NI-DAQ beside Neuropixels). **TDT (Synapse)**: **Stream** (`Acquisition.TDT.Stream`: an editable list of the active block's stream stores, or a typed name; **automatic** = the stream with the most channels, the highest rate among those) and **Gain (µV per unit)** (`Acquisition.TDT.GainToMicrovolts`: blank = 1e6 for float streams, which TDT stores in volts; needed for a stream stored as integers; a value that is not a number is refused in the status bar), and a line saying what the active block reads (its tooltip lists the block's streams). Intan and binary recordings have no source settings; without an active dataset the panel says so. The Open Ephys options therefore show only once an Open Ephys dataset is scanned and active (a config file can set them before a scan) |
| **Tools** panel (beside the table) | opens datasets in another program. The box on top chooses which: **Active dataset** (the highlighted row) or **Ticked datasets** (the ticked rows, or every dataset when none is ticked, as a run takes them); the label under it names them, and how many of several have sorted output. **Manifest viewer**: each one's `<Name>_manifest.json` in a [manifest viewer](ManifestViewerApp.md), a window each, cascaded (the same as Dataset → View manifest...). **Copy manifests**: each one's `<Name>_manifest.json` on the Windows clipboard as files, as File Explorer's Copy puts them, to paste into a folder, an e-mail or a chat (a dataset without a manifest gets one written first); a message then lists the files the clipboard holds, read back from it, and any not copied with why (`copyFilesToClipboard`). **Impedance**: each one's Intan impedance file in an [impedance viewer](ImpedanceViewer.md), a window each, cascaded (the same as Dataset → View impedance...; on only when one of them has an impedance file, in its folder or beside it, and those without one are skipped). **Analysis app**: one [analysis app](EphysFigGenApp.md) on the project with those datasets selected (a new config in project mode with `Source.Selection = "list"` and their keys: it lists every dataset but ticks only these to run, the first of them active; `"all"` when they are every dataset); needs the repository's `analysis` folder on the path. **phy**: phy's template-gui on each one's associated sorted output, a window each (on only when one of them has `params.py`; the others are skipped). **Output folder**: each one's output folder in the file browser (an alert names those not written yet). Opening more than four windows at once asks first |
| **Notes** panel (under Tools) | the note on the **active dataset**, the analysis app's dataset note in `<Name>_notes.json` ([Dataset notes](#dataset-notes)); its title names the dataset |

### What Scan does

Until a project is scanned, the Project tab shows a card in place of the
table, "No project is loaded yet.", with **Choose project root...** (browse,
then scan), **Scan** (the project root already set above) and **Try with made-up data** (File → Create synthetic test
project). After a scan that finds nothing, the card reads "No recordings
found under *folder*" and says what to try. A scan with no project root, or with a folder that is not there,
says so by the one "No project is loaded" message. While the app starts, the
startup window has a **Skip scan** button for a slow network share: pressed,
the scan stops at the next dataset and the project stays unscanned (press
**Scan** later).

<!-- wiki: ![The Project tab before a project is scanned](images/app-project-empty.png) -->

1. It builds `EphysProject(root, Recursive=, ReaderOptions=)`: one dataset
   for every folder under the root that a registered reader
   ([readers](EphysDataset.md#acquisition-readers)) claims. That is a folder holding Intan
   `*.rhd` files (or `info.rhd` with its `.dat` files); an Open Ephys GUI
   session folder, the one holding `Record Node <id>` folders, in any of the
   GUI's record engines (Binary, Open Ephys format, NWB); a TDT Synapse block
   (a `*.tsq` file); or a folder with a `recording.json` descriptor (the
   [universal binary format](file-formats.md#universal-recording-format-recordingjson)).
   A dataset is named by its folder. An Open Ephys session read as **one
   dataset per recording** gives one dataset per recording instead
   ([Open Ephys sessions](#open-ephys-sessions)).
2. `P.refresh()` reads each dataset's header metadata (sample rate, channels,
   duration, files; no samples are read) and restores what its manifest,
   `<Name>_manifest.json`, records (`applyManifest`): its probe, excluded
   channels, manual artifact periods, sorted-output folder and Epsych2
   session. An Intan recording whose files do not all hold the same
   channels (one switched off or on in RHX while it recorded) keeps only the
   channels every file holds; the scan does not print
   `IntanReader:refreshMetadata:ChannelsDropped` in the Command Window. The
   channels left out are in the dataset's `DroppedChannels` and its
   manifest (**Dataset → View manifest...**, row *Channels left out*).

   What is read from each Intan `*.rhd` file (its header and the check of
   its clock) is kept on this computer, under the file's path, size and
   modification time
   ([`RecordingFileIndex`](../pipeline/RecordingFileIndex.m):
   `%LOCALAPPDATA%\ephys_analysis\recording_index.mat`, or the file the
   environment variable `EPHYS_RECORDING_INDEX_FILE` names). A later scan,
   in any MATLAB on the computer, opens only the files that are new or
   changed: the headers of 106 recordings (1,407 files, a local disk) took
   about 26 s to read and take about 3 s from the index. The first scan of a
   project on a computer
   is therefore the slow one. **Refresh metadata** opens every file again,
   and deleting the index file costs only the next scan's time.
3. A dataset with no Epsych2 session takes the one Epsych2 file (a `.mat`
   holding `Data` and `Info`) at the top of its own folder, when there is
   exactly one (`associateFolderBehavior`). That is where the [Copy](#copy)
   tab puts a session's behavior file, so copied sessions fill the
   **Behavior** column without any search folders. With none, or several,
   nothing is associated.
4. It rewrites each manifest with the fresh metadata (`writeManifest`). A
   dataset that had no manifest is new: with **Tag new datasets** on it first
   takes those tags ([Tags for new datasets](#tags-for-new-datasets)).

A progress dialog with **Cancel** follows the scan. **Cancel** stops at the
next dataset and leaves the project as it was listed before the scan; press
**Scan** again to read the folders. A dataset whose headers
cannot be read stays in the table with `NaN` metadata, and an alert lists the
datasets whose headers or manifest could not be read (a manifest that cannot
be read is left as it is).

When the config ticks datasets that the scan does not find (their folders were
renamed or moved, or the project root is another one), an alert names them and
they are no longer ticked, so the Run tab counts what the table shows. With
none left ticked, a run takes all datasets. The config file keeps its list
until you save it.

### Open Ephys sessions

A dataset can be a session folder written by the Open Ephys GUI, named from the
GUI's prepend text, start time and append text
(`SUBJ-ID-1219_2026-07-07_16-35-39`, or with a suffix such as `_active`). The
session folder is the dataset; the Record Node, experiment and recording
folders inside it never are ([details](EphysDataset.md#open-ephys-sessions)).
The **Source settings** panel shows the Open Ephys options while an Open
Ephys dataset is active:

- **Recordings**: a session with several recordings (recording stopped and
  restarted, or acquisition restarted) is one dataset, its recordings joined
  end to end with a warning at each join (**join recordings**, the default);
  one dataset per recording (**one dataset per recording**: the scan creates
  a part folder per recording inside the session folder, named from the
  recording's own start time); or refused, reported per dataset (**single
  recording only**). `Acquisition.OpenEphys.Recordings`.
- **Record node**: the Record Node id to read (`101`); blank = the only one,
  or the lowest id when there are several. With **one dataset per recording**,
  choosing another node after a scan lists new datasets ending in
  `_node<id>`; those of the first node keep their folders and outputs.
  `Acquisition.OpenEphys.RecordNode`.
- **Stream**: the continuous stream to read, by name (`Rhythm Data`); blank =
  the stream with the most headstage channels. `Acquisition.OpenEphys.Stream`.
- **Event stream**: the stream whose TTL events to use when they are recorded
  on another stream than the continuous data (an NI-DAQ beside Neuropixels);
  blank = the continuous stream's own TTLs. `Acquisition.OpenEphys.EventStream`.

Changing any of them rescans the project, because it changes which folders
are datasets. Things to know about Open Ephys datasets:

- **Name pattern.** The default pattern does not match Open Ephys names. Use
  `{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*` (the `*` takes an appended
  suffix), which the status bar suggests after such a scan.
- **Digital lines** are `TTL1`, `TTL2`, ... Name the trial line on the
  [Trials](#naming-digital-lines) tab (`TTL4` → `InTrial`).
- **Part folders.** With **one dataset per recording**, the session's Epsych2
  file is in the session folder, not in the part folder, so the behavior step
  finds it through the **Behavior** search folders, by start time. Two parts
  that start in the same minute would get the same unit labels: use **join
  recordings** for those.
- The **Format** column reads `openephys-binary`, `openephys-legacy` (the
  Open Ephys format) or `openephys-nwb`.

### Name pattern and token columns

Dataset names usually hold the subject and the recording's start, e.g.
`SUBJ-ID-1255_260908_103949`. **Name pattern** (`Project.NamePattern`) says
how a name splits into tokens; the default is
`{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}`. A `{Token}` matches any text, a
`{Token:yyMMdd}` that many digits, `*` any text that is not kept, and anything
else itself; the whole name must match
([syntax](EphysPipeline.md#dataset-name-tokens)). Fixed text belongs in the
pattern: `SUBJ-ID-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}` gives
`SubjectID = 1255` for that name, the default `SUBJ-ID-1255`.

The [Copy](#copy) tab shows the same **Name pattern**: editing it on either
tab changes both, and **Find sessions** finds recording folders named by it.

The tokens are used in two places:

- **Unit labels.** The `SubjectID`, `Date` and `Time` tokens label every
  sorted unit, e.g. `su042_1255_260908T1039` ([Unit labels](#unit-labels)).
  The Export step refuses to write units for a dataset whose name does not
  match.
- **The table.** Each token can be a column (**Columns**) and a filter
  (**Filter**).

### The Datasets table

Table columns (drag a header to reorder; the order is kept across refreshes
and saved in the app preferences; click a header to sort, and the sort is kept
the same way, see [Sorted tables](#sorted-tables)): **Select**, Name, the ticked name tokens
(`-` when the name does not match the pattern), **Key** (the folder relative to
the project root, e.g. `SYNTH-01/SYNTH-01_260914_131653`: what the config
stores, since folder names need not be unique), Acq date, Ch, Fs (Hz),
Dur (min), Format (`traditional`, `one-file-per-signal`,
`one-file-per-channel`, `openephys-binary`, `openephys-legacy`,
`openephys-nwb`, `tdt` or `binary`), Probe
(`rule: <file>` when the dataset has none of its own and a
[probe rule](#probe) gives it one, `default: <file>` when the config's
default probe applies), Exclude,
**Sorting** (the good units of the sort: `auto: 12 good units` while the
sorter's labels stand, `phy: 9 good units` once phy saved a label, merge or
split there, see [What phy changed](#what-phy-changed); `, manual folder`
when the folder was chosen on the Sorting tab rather than found where the
sorter writes it),
**Behavior** (subject, trial count and the recorded pairing status:
`pairing approved`, `pairing approved (auto)`, `pairing unreviewed`),
**Tags** (the dataset's tags, `draft, pilot`; a click on the cell edits them,
see [Dataset tags](#dataset-tags)). A probe,
hand-picked sorted-output folder or Epsych2 session that is associated but not
there now (a disk or share not connected) reads `missing: <file>`
(`missing: manual` for the sorted-output folder). Each column is as wide as
its contents (Tags has a fixed width, so an empty cell is easy to click), and
in a window narrower than the columns the table scrolls sideways. Ticks are written to
`Project.Datasets` as keys; with no ticks `Project.Selection` is `"all"`.
Clicking a row makes its dataset the active one; its row is highlighted.

### Dataset tags

A tag is a short label you put on a dataset to group it, filter on it and
find it again in the exports: `draft`, `pilot`, `2-shank`. Tags are
metadata only: no step reads them, and every output is the same with or
without them. A tag is 1 to 50 characters of letters, digits, `-`, `_` and
`.`, stored lowercase (`Pilot` is `pilot`); a dataset holds at most 12, kept
sorted ([tag rules](EphysDataset.md#tags)). They are saved in the dataset's manifest
(`tags`), written as soon as you press OK, so they survive a rescan and travel
with the outputs. They are not part of the config: an edit never marks it
unsaved.

The tag window opens two ways:

- **A click on a Tags cell** edits that one dataset (and makes it the active
  one), whatever is selected or ticked. **Available** lists the tags in use on the
  project's other datasets (select and **Add selected**, or double-click);
  **New tag** takes new ones, several separated by commas (an entry that is
  no valid tag is named in red and nothing is added); **Current** is the set
  you are building (**Remove selected**, **Clear all**). **OK** saves it.
- **Tags...** (beside the **Tick Datasets** buttons, and **Dataset → Tags...**) works on the
  rows **selected** in the table (click one, Shift / Ctrl+click for more),
  whether they are ticked or not: the ticks choose what a run processes,
  not what is tagged. With one row selected it is the same single edit,
  and with none it edits the active dataset. With two or more selected it
  is a bulk edit: **Add to all** or **Remove from all**, the tags on every
  selected dataset and on some of them shown above the list
  (`On some: draft (2 of 5)`). In Add to all, **Available** leaves out the
  tags every selected dataset already has and shows how many have each
  of the others (`draft (2 of 5)`). Remove from all takes the tags you pick off
  every dataset that has them.

When adding would take a dataset over 12 tags, **If a dataset would exceed
the limit** decides: **Cancel the whole edit** (the default) keeps the window
open and names each such dataset, so nothing is half done; **Skip that
dataset** first lists the datasets it will leave out and turns OK into
**Apply to N**, and the second press applies to the others. The status bar
then says how many were tagged, and its hint names each skipped dataset and
why (`rec3 (14 tags, 2 over the limit of 12)`). The choice is kept until the
app closes. A failed manifest write is reported as for any other per-dataset
edit (the change holds until the next scan). Tags cannot be edited while a
run is going.

The **Tags:** filter above the table, under the token filters, hides rows the same way the token
filters do. Pick a tag in the dropdown, or type several separated by commas,
and choose **any of** (a dataset with at least one of them) or **all of**
(with every one); a typed term that is no valid tag matches nothing. **not**
leaves out the datasets holding any of the tags picked or typed there (a
dataset with no tags is never left out by it). **search** keeps the datasets
whose name, key or tags hold every word typed, ignoring case. The parts are
combined: a row shows when it passes all of them, and an empty part passes
every row. It is the [dataset browser](EphysDatasetBrowser.md)'s filter
(`datasetFilter`) without the subject lists. Both dropdowns list the tags in
use, and follow every edit. The label counts the tag filter as one filter (`showing k of n (m ticked
hidden)`).

### Status filter

The **Status:** boxes under the **Tags:** filter show the datasets that still
need work. Tick a box and only the datasets in that state show:

| Box | The datasets shown |
| --- | --- |
| No behavior | no trial source: no Epsych2 session associated (or the one associated is not there now) and no TDT trial epocs |
| Not paired | a trial source, but no trial pairing recorded yet (the [Trials](#trials) tab, or the run's behavior step) |
| Not approved | a trial pairing recorded but not approved (Trials tab: **Approve pairing**) |
| Not sorted | no sorted output there: never sorted, or the folder associated is not there now |
| Not curated in phy | sorted, but phy has not saved a label, merge or split there yet (the **Sorting** cell reads `auto`, not `phy`) |
| No probe | no probe of its own, from a probe rule or the default, or its file is not there now |
| Has impedance | an Intan impedance file (`*_impedance.csv`) in the dataset's folder, or beside it measured on the recording's day: the file the **Impedance** tool would open ([ImpedanceViewer](ImpedanceViewer.md)). The [Copy](#copy) tab copies it into each session folder |

With several boxes ticked, a dataset in **any** of those states shows (tick
**Not paired** and **Not approved** for every pairing still to do). The
status filter and the token and tag filters are combined: a row shows when it
passes them all. Like them, it is a view only; ticks on hidden
rows stay in the selection, and the label counts it as one filter. A box is
looked at again on every refresh of the table, so a dataset leaves the view
as soon as it is sorted, paired or approved. **Has impedance** lists
each dataset's folder (and the folder above it when its own has none), so it
is looked at only while it is ticked.

### Saved filters

The config keeps what the filters above the table show (its
`Project.Filters`): the token filters, the tag filter with **any of** / **all
of**, the **not** list, the search and the **Status:** boxes. **Save** writes
them, and opening the config (or the app reopening the last one) sets them
again. Changing a filter therefore marks the config unsaved. They choose only
what the table shows, not what a run takes.

### Dataset variables

**Variables...** (under **Tags...**, and **Dataset → Variables...**) records
values on the datasets of the rows **selected** in the table, ticked or not,
or on the active dataset when none is selected; a click on a **Variables**
cell edits that dataset's alone. The window (`VariableDialog`) has a row per
dataset and a column per variable:

- **New variable** adds a column; type its **Label** (`Probe Depth`) and the
  **Name** follows it (`probeDepth`, the name data structures use) until you
  type one of your own (clear it to get the suggestion back). **Units** and
  **Description** are optional; **Type** is *Automatic* (a number when every
  value reads as one), *Number* or *Text*. A value with a comma (`1,5`) is
  never a number: *Automatic* keeps it as text, *Number* refuses it.
- When the datasets hold a variable in different units, the heading lists
  them (*Probe Depth (µm, mm)*) and a note under the definition says which
  dataset is saved in which. A value left alone keeps its own units, whatever
  **Units** says; one typed or filled takes **Units**. Nothing is converted.
- When the datasets' labels or descriptions of a variable differ, the fields
  show the first dataset's and the note says so. Each dataset keeps its own
  until you edit that field; then **OK** gives every dataset what you typed.
- Type each dataset's value in its cell; an empty cell means the dataset
  does not have the variable. **Same value for all** + **Fill column** fills
  every row, **Clear column** empties it, **Remove variable** takes the
  column out (the variable is removed from every dataset on OK).
- **Use a variable from other datasets...** adds a variable in use on the
  project's other datasets, with its name, label, units and description.

**OK** saves each changed dataset's set (`EphysDataset.setVariables`) and
writes its manifest; the status bar says what changed (*Variables of recA:
probeDepth updated.*). Only the latest values are kept; the manifest notes
when each variable changed. The **Variables** column shows them in one line
(`probeDepth = 1200 µm; cohort = 3`). Variables are not part of the config
and cannot be edited while a run is going. See
[EphysDataset: Variables](EphysDataset.md#variables).

### Stitching recordings

When a session was interrupted and both the recording and ePsych were
started again, the project lists two datasets for it. **Stitch...** makes
them one: every step, the Trials tab and the analysis then see a single
recording with a single ePsych session. (When only ePsych was restarted, the
Copy tab's [Stitch selected rows](#stitching-epsych-files) is the tool.)

Nothing is ever stitched on its own: no scan, run, copy or schedule does it.

1. **Scan**, then select the rows of the recordings (Ctrl+click), ticked or
   not, and press **Stitch...** (or **Dataset → Stitch recordings...**).
2. The window that opens lists the recordings in time order, whatever order
   you selected them in: when each started, how long it lasted, its ePsych
   file and the time between them. Under *Check first* it names what needs a
   look. Press **Stitch**, or **Cancel** to change nothing.
3. The project is scanned again. `<first recording>_stitched` is listed in
   place of the recordings, is active, and is ticked when one of them was.
4. Review its pairing on the Trials tab.

**What it writes.** A folder `<first recording>_stitched` next to the first
recording, with
[`recording-stitch.json`](file-formats.md#stitched-recordings) (which
recordings, their files and times), the joined ePsych session
`<first ePsych file>_stitched.mat`
([`stitchEpsychSessions`](EphysPipeline.md#epsych2-sessions)) and the dataset's
manifest. The recordings are not copied, moved or changed: the stitched
dataset reads their files where they are, so **keep their folders**. The
project can be moved as a whole. Outputs already made from the single
recordings are left alone and not used.

**In the manifest.** The `stitch` block names each recording with its folder,
start, length, first sample in the stitched dataset, the gap before it and
its ePsych file, and the files the joined session was made from
([schema](file-formats.md#dataset-manifest)). The
[manifest viewer](ManifestViewerApp.md) shows it under *Stitched recordings*.

**Time.** The samples run on from one recording to the next: the time between
them is not in the signals or the event times, and nothing is filled in. It
is in the manifest. A stretch of signal across a join is not continuous in
real time, and a filter may ring there; mark it under **Manual periods...**
when it matters.

**Trials.** Trials are paired within each recording: the first ePsych
session's with the first recording's intervals, and so on, so a miscount in
one cannot shift the trials of the next. Two cases need your eye on the
Trials tab:

- The trial that was going when the recording stopped has an interval but
  often no ePsych trial. It is left unpaired and the count mismatch says so;
  approve the pairing if that is all it says.
- Trials that ePsych ran before the second recording was started have no
  interval. The cuts drop trials from the start or the end of the whole
  session only, so these cannot be cut on the tab, and that recording's
  trials pair from its first interval, which is then wrong. Unstitch the
  recordings and process them as two datasets.

**Carried over**: the probe (when the recordings agree), the excluded
channels, the tags and the variables on which they do not disagree. Manual
artifact periods, ICA components, bad channels set by hand and local
references are not: they belong to one recording's own times and models, and
the window says which ones to set again.

**Refused**: recordings that are not Intan `*.rhd` files (the recordings of an
Open Ephys session are joined by the [Source settings](#open-ephys-sessions)),
that belong to different subjects, have different sample rates, share no
channel, overlap in time or are on different disks. A channel that only some
of the recordings have is left out of the stitched dataset, as for a channel
switched off during a recording. Nothing is stitched while a run is going.

**To undo it**, select the stitched dataset and choose **Dataset → Unstitch
recording...** (or **Stitch...**). The recordings are listed again. Nothing is
deleted: the stitched folder, its manifest and outputs stay, and stitching
the same recordings again brings them back.

[Clean up](#clean-up) does not list the recordings' raw files under the
stitched dataset. In scripts:
[`stitchRecordings`, `unstitchRecordings`](EphysPipeline.md#stitching-recordings).

#### Tags for new datasets

**Tag new datasets** (under **Scan**) tags every recording as it arrives,
`cohort-3` or `pilot` say, so you need not find and tag each one by hand.
Tick it and type the tags in the field beside it, separated by commas, or
press **Choose...** to pick them in the tag window from the tags in use (and
type new ones there). From then on, each dataset a scan finds for the first
time gets those tags. A dataset is new when it has no manifest yet, that is,
no scan has seen it before. The tags are written to its manifest at once, so
it gets them once: tags you take off later do not come back, and datasets
scanned before keep the tags they have.

The setting belongs to the config (`Project.AutoTag`, `Project.NewDatasetTags`),
so each project has its own and saving the config keeps it. The field takes
the tag rules: an entry that is no valid tag, or more than 12 tags, is
refused with an alert and the field keeps what it had; what it takes it
shows lowercase and sorted. The first tag you type ticks **Tag new
datasets**, and clearing the field unticks it; ticking it while the field is
empty opens **Choose...**. After a scan the status bar says how many new
datasets were tagged (`Tagged 3 new dataset(s) with cohort-3, pilot.`). Runs
outside the app do the same: `EphysPipeline` and the standalone script pass
the tags to `EphysProject.refresh` (`NewTags=`).

### Dataset notes

The **Notes** panel, under the Tools panel, holds the note on the **active
dataset** (the highlighted row): free text on what happened in the session,
why a recording looks odd. It is the analysis app's dataset note
([Notes](EphysFigGenApp.md#notes)), kept in `<Name>_notes.json` in the
dataset's output folder ([the file](file-formats.md#notes-name_notesjson),
written with `DatasetNotes`), so either app shows what the other wrote. The
panel's title names the dataset; click another row and it shows that
dataset's note. What you type is saved when you click anywhere else; the
status bar says *Saved the note on recA.* Text typed but not saved yet is
saved before the panel shows another dataset. The ends are trimmed, and an
empty box removes the note. The file's other notes, on channels and units,
stay as they are. An output folder not made yet is made for the file. Notes
are not part of the config, so an edit never marks it unsaved. When the
file cannot be written (a read-only share) an alert says why and the text
stays in the box. The box is off until a scan, over a notes file that
cannot be read (its placeholder says why) and when the repository's
`analysis` folder, which holds `DatasetNotes`, is not on the path.

### Behavior (Epsych2) sessions

The **Behavior (Epsych2)** panel associates each recording with its Epsych2
session file, a `.mat` holding `Data` (one element per trial) and `Info` (the
session snapshot). The association is saved in the dataset's manifest, and
the [Trials](#trials) tab reviews the trial-by-trial pairing. A recording
folder that holds exactly one Epsych2 file, as a folder the Copy tab wrote
does, is associated with it at the scan ([What Scan does](#what-scan-does)).
Nothing is plotted here.

| Control | Meaning |
| --- | --- |
| Behavior as a pipeline step | `Behavior.Enabled`: the run's behavior step |
| Search | `Behavior.Search` (on by default): look in the search folders for a session for each dataset that has none |
| search folders + **Add folder...** | `Behavior.SearchDirs`: folders searched recursively for Epsych2 `.mat` files, separated by `;` |
| Match | `Behavior.Match`: `prefix, then time` (default), `prefix only` or `time only` (below) |
| offset (min) | `Behavior.MaxStartOffsetMin` (default 30): the largest start-time difference the time rule accepts |
| **Match behavior for ticked** | runs the behavior step now on the ticked datasets (all when none are ticked) |
| Associate file... / Clear | picks a session `.mat` for the active dataset by hand, or removes its association. A `<Name>_behavior.mat` written for the session before stays on disk (the status bar says so); the NWB export does not use it until the behavior step is run again. The [Trials](#trials) tab is emptied, since the pairing it shows was made for the session before (cuts not yet approved go too): press **Load** there to pair the new session |
| Write behavior .mat | `Behavior.WriteFile` (default on): the step saves each associated session once as `<Name>_behavior.mat` in the dataset's output folder |
| Re-match existing | `Behavior.Overwrite`: the step also matches the datasets that already have a session |

The match rules ([`matchEpsychSession`](EphysPipeline.md#epsych2-sessions)):
**prefix**: the recording folder name, or one of its file names, starts with
the session file's name, which is how Epsych2 names Intan RHX recordings when
it controls the recorder; the longest name wins, and a tie is ambiguous.
A short name such as `M1.mat` does not match a recording of `M12`.
**time**: the session whose start is nearest the recording's, within the
offset, among the sessions of the recording's subject (a session whose
subject is not in the recording's name or file names is skipped: two animals
recorded at once start sessions within minutes of each other). **prefix, then
time**: prefix first, then time.

What the behavior step does for each ticked dataset:

1. **Matches a session.** A dataset that has one keeps it unless **Re-match
   existing** is ticked. Result statuses: `associated`, `matched (prefix)`,
   `matched (time)`, `ambiguous`, `unmatched`, and `behavior file missing`
   for an association whose file is not there now (it is kept).
2. **Pairs the trials** with the trial line, when **Pair trials in the
   behavior step** is ticked on the Trials tab. A recorded pairing that still
   fits is reused; otherwise a new one is recorded as unreviewed, or as
   approved when **Auto approve when the counts match** is on and the counts
   match without cuts.
3. **Writes `<Name>_behavior.mat`**, when **Write behavior .mat** is ticked,
   on every run.

`<Name>_behavior.mat` is the only output that holds behavior data: the
Signals, Spikes and Export outputs do not carry it.

With **Search** off the step searches no folder and matches nothing: it pairs
and writes only the sessions already associated (by hand, or the one session
file in the recording folder that a scan associates), and reports a dataset
without one as `no session`. The search folders, match rule, offset and
**Re-match existing** are grayed out, and the step button reads **Write
behavior for ticked**.

## Trials

Review how each trial is paired with an interval of the trial digital line,
and approve it ([How trials are paired](#how-trials-are-paired)). The
approved pairing gives every trial its onset and offset on the recording's
clock, in seconds and in samples, which `<Name>_behavior.mat` holds. The
trials come from the dataset's trial source: its Epsych2 session
([Behavior (Epsych2) sessions](#behavior-epsych2-sessions)), or, for a TDT
block without one, the epocs of the store named as the trial line
(`EphysDataset.behaviorSource`; those pair one to one with their own line and
are approved as paired). A dataset with neither has nothing to load.

With many datasets, **Prefetch ticked** reads the digital lines of every
ticked dataset in one go, and with **Auto approve when the counts match** on,
every pairing that needs no cuts is approved on the way. Only the ones left
need a look here.

<!-- wiki: ![The Trials tab with an approved pairing: as many trials as intervals](images/app-trials-clean.png) -->

The buttons take two rows. The first reads: the Dataset box, **Load** and
**Prefetch ticked**, and at the right end the two **... to workspace**
buttons. The second decides and writes: **Reset cuts**, **Approve pairing**,
**Approve, next**, **Mark unreviewed**, then, apart from them, **Write
behavior .mat**.

| Control | What it does |
| --- | --- |
| Dataset + **Load** | the active dataset. Load reads its digital lines (`digitalEvents`: cached on disk after the first read, kept in memory while it stays active) and pairs the trials in order, reusing the cuts recorded in the manifest when they still match. Choosing another dataset, or another Epsych2 session for this one (by hand on the Project tab, or by a run with **Re-match existing**), clears the pairing shown, including cuts not yet approved |
| **Prefetch ticked** | reads and caches the digital lines of every ticked dataset that has a trial source ([Prefetching many datasets](#prefetching-many-datasets)) |
| **Reset cuts** | shows the pairing without cuts: every trial with every interval in order. It writes nothing: the recorded cuts stay in the manifest until **Approve pairing** or **Mark unreviewed** |
| **Approve pairing** / **Mark unreviewed** | `setTrialPairing(P, "approved" / "unreviewed")`: saves the shown cuts in the manifest, and rewrites an existing `<Name>_behavior.mat` with them (the status bar says so). Without that file, run the behavior step or press **Write behavior .mat**. When the manifest cannot be written, an alert says why and the pairing stays *not recorded* here: fix the manifest, then press it again |
| **Approve, next** | approves like **Approve pairing**, then makes active the next dataset in the Dataset box (the ticked datasets, or all when none is ticked) that has a trial source and no approved pairing (the next one marked ○, as the box's **Next ○** finds it), and loads it. The search starts after the approved dataset and wraps around; when none is left, the approved dataset stays shown and the status bar says so |
| **Write behavior .mat** | `behaviorToMat(Pairing=P)` now, without running the step |
| **Trial source to workspace** | loads the trial source into the base workspace: the associated Epsych2 session file as saved (`Data`, `Info`) as `epsych_<Name>`, or a TDT block's epoc stores (`TDTReader.readEpocs`, one element per store) as `epocs_<Name>`; an alert and the status bar give the variable's name. A variable of that name is replaced |
| **Behavior to workspace** | loads the `behavior` struct of `<Name>_behavior.mat` (trials with the pairing columns, `info`, `meta`, `pairing`, ...) into the base workspace as `behavior_<Name>`, the same way. The file must exist: run the behavior step or press **Write behavior .mat** first |
| **Pair trials in the behavior step**, **Trial line** | `Behavior.PairTrials`, `Behavior.TrialLine` |
| **Auto approve when the counts match** | `Behavior.AutoApprove` (off by default): approve a pairing as soon as it is paired, when it needs no cuts ([Auto approval](#auto-approval)) |
| **Derived events...** | opens the Derived events window (`Behavior.DerivedEvents`: new lines from a line's intervals in the trials that meet conditions); the line beside it names them, with each one's interval count on the loaded pairing ([Derived events](#derived-events)) |
| Lines table (**Native**, **Name**, **Intervals**, **Inverted**) | one row per digital line: its native name (`DIGITAL-IN-04`, Open Ephys `TTL4`), its name, and its interval count. Edit **Name** to rename a line ([Naming digital lines](#naming-digital-lines)); tick **Inverted** for a line whose TTL logic is inverted ([Line polarity](#line-polarity)) |
| **Resolve a count mismatch** | four spinners: trials and trial-line intervals to cut from the start and from the end before pairing. They belong to the dataset (its manifest), not to the config; cuts that would drop more than there is are refused. They are enabled once a pairing is loaded |
| Trials table | trial, `TrialIndex`, interval, onset / offset (s), onset / offset sample, flag (orange = partial: the interval touches the recording start or end; gray = cut; red = unpaired), the other lines overlapping the trial. Click a header to sort, drag it to move the column. Right-click for **Parameter columns** (the loaded trials' parameters in alphabetical order: Epsych2 parameters, or the other epoc stores' values at each trial onset; tick one, e.g. `TrialType` or a response code, to show it after Flag), **Remove "*name*"** (on a parameter column) and **Reset column order**. The chosen parameters and the column order are preferences, so they apply to every dataset and the next session; a parameter a session lacks is not shown there (the menu lists it as *not in these trials*) and returns to its place for sessions that have it. Values that are not one number, text or date per trial are shown as text. A header click's sort is kept when the table refreshes (Load, a cut, a setting or a column change), for every dataset and the next session; the flag colors follow their rows, and right-click → **Clear sort** returns to trial order ([Sorted tables](#sorted-tables)) |
| Plot | the digital lines over the recording: one bar per event, from its onset to its offset. A normal line's bars run from each rising edge to the next falling edge; an inverted line's (row label `(inverted)`) from each falling edge to the next rising edge. The trial line's bars are colored by pairing state (paired, partial, cut, dropped from the middle by `DropIntervals`, unpaired), and dotted lines across every row mark its onsets and offsets. Right-click the plot to show or hide those lines (shown by default) and the grid lines (hidden by default), and for **Trial labels**: the loaded trials' parameters in alphabetical order (`TrialIndex` included). A ticked parameter writes each paired trial's value above the trial line, starting at the trial's onset; with several ticked, each label reads `name=value, name=value` in the order ticked, and the plot title names them. **No labels** clears them. Like the table's parameter columns, the choice is a preference: it applies to every dataset and the next session, and a parameter a session lacks is listed as *not in these trials* and not written. Zoom and pan are horizontal only: the mouse wheel zooms time in and out about the cursor, dragging pans time |

The summary line under the buttons says whether the pairing is
**APPROVED**, **APPROVED automatically (the counts match)**, **recorded, NOT
REVIEWED** or **NOT RECORDED - review, then Approve**; whether a recorded
pairing went stale (the session, the trial line, its polarity or its
intervals changed: its cuts are dropped); and, with a **WARNING**, when the
numbers of trials and intervals differ, naming any partial intervals.
Changing a setting or a cut re-pairs at once. Cuts are not saved until you
press **Approve pairing** (or **Mark unreviewed**).

<!-- wiki: ![The Trials tab with a count mismatch, before any cut](images/app-trials-mismatch.png) -->

### How trials are paired

Epsych2 holds a digital line on for the duration of every trial: `InTrial` by
default, recorded as an Intan digital input of that name (on Open Ephys, a TTL
line you [name](#naming-digital-lines) `InTrial`). The rule
([details](EphysPipeline.md#pairing-trials-with-the-trial-line)):

- **In order.** Trial 1 pairs with the first interval of the trial line,
  trial 2 with the second, and so on. The Epsych2 timestamps are not used:
  every interval is taken to be one trial.
- **Count check.** The only thing to check is that the numbers of trials and
  intervals are equal. When they differ, the first `min(trials, intervals)`
  still pair in order, and the summary warns.
- **Cuts resolve a mismatch.** Trials or intervals are dropped from the start
  or the end before pairing (**Resolve a count mismatch**). Cuts belong to the
  dataset: they are saved in its manifest, not in the config.
- **Stitched recordings.** In a [stitched dataset](#stitching-recordings) the
  trials of each ePsych session pair with the intervals of their own
  recording, and the counts and the timestamps are checked for each.
- **Edge intervals.** An interval that begins at the first sample of the
  recording, or ends at the last, is partial: the line was already on when
  the recording started, or still on when it stopped. Partial intervals are
  flagged, and the warning names them, because they are usually what has to
  be cut.
- **Timestamp check.** Equal counts do not prove the order right. When the
  session has its computer timestamps, each trial's must fall after the end
  of its paired interval and before the next trial's interval begins, since
  Epsych2 logs a trial once it is over and only then starts the next. The
  timestamp can be seconds late (a hit's reward, a busy computer), which is
  fine. The first trial whose timestamp cannot fit its interval, by the
  clock offset the trials before it agree on (to within half a second), is
  named in a warning: a stray pulse on the line plus a missing last pulse
  give equal counts but pair every later trial with the wrong interval, and
  a cut at the wrong end pairs every trial with its neighbor's. The tab's spinners cut only
  from the start or the end; to remove one pulse from the middle, drop it in
  a script, for example
  `P = ds.pairTrials(Cuts=struct('trials', [0 1], 'intervals', [0 0], 'drop', 41)); ds.setTrialPairing(P, "approved")`
  (drops interval 41 and the trial that lost its pulse; the tab keeps such a
  drop while you change the cuts).

| What happened | What you see | Cut |
| --- | --- | --- |
| the recording started after the session began | fewer intervals; the first may be partial | the trials that ran before the recording, from the start. A partial first interval is the trial the recording started in: cut it as well, or keep it paired with its trial |
| the recording stopped before the session ended | fewer intervals; the last may be partial | the last trials, and a partial last interval, from the end |
| the line pulsed once before the first trial | one extra short interval | one interval from the start |
| an inverted line was at its active level before Epsych2 started | an extra partial first interval | one interval from the start |

The [synthetic test project](#synthetic-test-project) has one dataset of each
of the first three kinds, and a clean one.

<!-- wiki: ![The Trials tab after the cuts that resolve the mismatch, approved](images/app-trials-resolved.png) -->

### Auto approval

With **Auto approve when the counts match** ticked (`Behavior.AutoApprove`,
off by default), a pairing is approved as soon as it is paired (**Load**, a
setting change, **Prefetch ticked**, the behavior step) when it is not
approved yet, it cuts and drops nothing, the trials and the trial-line
intervals are equal in number, at least one, the computer timestamps agree
with the line's trial ends and no trial is paired with a partial edge interval
(`EphysDataset.autoApproveTrialPairing`). The manifest marks the approval as
automatic (`auto_approved`), the summary reads *APPROVED automatically (the
counts match)* and the Project table *pairing approved (auto)*; an existing
`<Name>_behavior.mat` is rewritten with the approved pairing. A count
mismatch, and a pairing whose cuts resolved one, still need **Approve
pairing**: those cuts are yours to approve. **Reset cuts** and cut edits never
approve; approving by hand replaces the automatic mark.

Equal counts do not prove the pairing right: a missing trial at one end and a
spurious pulse at the other also give equal counts. The timestamp check
catches that when the session has computer timestamps, and then the pairing
is left for you. When it has none, the summary says *timing not checked*, and
only the counts vouch for the pairing. Leave the box off to look at every dataset.

### Derived events

**Derived events...** opens a window that defines new lines from the
existing ones: the intervals of a line in the trials that meet conditions on
the trial parameters. With a `Depth` parameter of `0 -2 ... -16`, an event
`Shallow` from `Depth >= -6` and an event `Mid` from `Depth < -6` and
`Depth >= -10` each become a line that the exports, the analysis app and
Visualize take like a recorded one
([how they are made](EphysPipeline.md#derived-events)).

| Control | What it does |
| --- | --- |
| List | one row per derived event: its name, the line it comes from, its conditions, whether it goes into the original dataset, and its trial and interval counts on the loaded pairing (red: it cannot be made there) |
| **Add**, **Duplicate**, **Remove**, **Up**, **Down** | a new event; a copy of the selected one, to write the next group; delete; reorder (events are made in order, so one can take its intervals from an earlier one) |
| **Name** | the new line's name: letters, digits and `_`, starting with a letter |
| **From line** | the line whose intervals are taken; **Trial** is the trial line. An interval counts for the trial that holds its onset |
| **Conditions** | one logical expression per line, over the trial parameters: `Depth >= -6`, `Depth < -6 & Depth >= -10`, `ismember(Level, [40 60])`, `Hit \| FA` ([the language](EphysAnalysis.md#trialselection-which-trials-in-which-groups)). They are kept as typed, so reopen the window to change `Depth >= -6` to `Depth >= -4` |
| **Combine** | **all** (a trial meets every condition) or **any** (at least one) |
| **Include in the original dataset** | also put the line in the extract's events and a true / false trials column of its name in the behavior file (the exports and the analysis app have it either way) |
| Result line | the selected event's counts on the loaded dataset, or what is wrong (a misspelled parameter, a name already taken) |
| Parameters table | the loaded trials' parameters and their values, to write conditions with |

Every edit goes into the config at once (save it as usual); the Trials plot
draws the events as purple rows labeled `(derived)`. The behavior step, or
**Write behavior .mat** and **Approve pairing**, writes them into the behavior
file, and with **Include in the original dataset** brings an existing
extract's events up to date without running the Signals step again.

### Naming digital lines

Every digital line has a native name, from the hardware (Intan
`DIGITAL-IN-04`, Open Ephys `TTL4`), and a name it goes by. Intan RHX names
the lines at acquisition (`InTrial`); Open Ephys does not, so its lines are
`TTL1`, `TTL2`, ... until you name them. Editing a line's **Name** in the
lines table writes a `Signals.LineNames` entry `native=name` (`TTL4=InTrial`),
which is part of the config, so it applies to every dataset. A name equal to
the line's default, or a blank cell, removes the entry. A name must be a valid
MATLAB name, and two lines cannot share one. The pairing is redone at once
from the lines already read, without reading the recording again, and the
trial line and the inverted lines follow the new name
([Digital-line names](EphysPipeline.md#digital-line-names)). Names apply to
the pairing and to the events the Signals step writes, and so to the exports.

### Line polarity

Readers return every digital line as its high runs. A line ticked
**Inverted** (`Signals.InvertedLines`) is on while low:

| Polarity | On while | Onset | Offset |
| --- | --- | --- | --- |
| normal (default) | high | rising edge | last high sample |
| inverted | low | falling edge | last low sample |

An inverted line's intervals are the complement of its high runs, so a low
stretch at either end of the recording counts as a (partial) interval. The
plot labels the line `(inverted)`. Polarity applies to the pairing and to the
events the Signals step writes, and so to the exports
([Digital-line polarity](EphysPipeline.md#digital-line-polarity)). Setting a
line's polarity back brings its approved pairing back.

### Prefetching many datasets

**Prefetch ticked** reads and caches the digital lines of every ticked
dataset (Project tab) that has a trial source (an Epsych2 session or TDT
epocs), one after the other (`digitalEvents` for each), so a later **Load**,
the pairing and the behavior step take them from `<Name>_events.mat` instead
of reading the recording. A dataset whose cache is still current is only
checked. With nothing ticked, it asks you to tick some.

- The progress dialog names the dataset and the file being read; **Cancel**
  stops before the next file and keeps what was cached.
- With **Auto approve when the counts match** on, each dataset is also paired,
  and a pairing that qualifies is approved.
- The status bar sums it up: read, already cached, skipped for want of a trial
  source, failed; with auto approval, approved automatically, already
  approved, need review. An alert lists the pairings that need review (with
  the reason, e.g. `12 trial(s) vs 10 interval(s)`) and any failures.

Reading the lines is the slow part of the Trials tab, so prefetching a day's
recordings first makes the review itself quick.

### What gets written

| Action | Writes |
| --- | --- |
| **Load**, **Prefetch ticked** | `<output folder>/<Name>_events.mat`: a cache of the raw digital lines |
| **Approve pairing** / **Mark unreviewed**, or an automatic approval | the dataset's manifest: the status, the cuts, whether the approval was automatic, a fingerprint of the session and the trial line, a summary |
| editing a line's **Name** or **Inverted** | the config (`Signals.LineNames`, `Signals.InvertedLines`): save it to keep the change |
| **Write behavior .mat**, or the behavior step with **Write behavior .mat** on | `<output folder>/<Name>_behavior.mat`: the trials with the pairing columns (`TrialOnset`, `TrialOffset`, sample columns at the recording rate and at each derived signal's rate, `PairingFlag`, `TrialEvents`, ...) and a `pairing` summary ([format](file-formats.md#behavior-mat-ephysdatasetbehaviortomat-the-behavior-step)) |

In a run, the behavior step reuses a recorded pairing that still matches
(result `approved` or `needs review`) and records any other as unreviewed, or
approves it (`auto-approved`) when **Auto approve when the counts match** is
on and it qualifies. A mismatch is a `count mismatch` result row and a
`WARNING` log line. Exports are never blocked by an unreviewed pairing: the
review is yours to do.

## Probe

The Probe tab manages Kilosort4 probe maps: it picks the probe of each
recording, sets the config's default probe and probe rules, and marks the bad
channels to leave out.

<!-- wiki: ![The Probe tab with a project's probe and one excluded channel](images/app-probe-tab.png) -->

### Probe maps

A probe map is a Kilosort4 probe `.json`
([format](file-formats.md#kilosort4-probe-json)): the site of every channel.
`chanMap` holds the 0-based recording channel of each site (a row of the
`.bin` Kilosort4 sorts), `xc` / `yc` its position in µm, `kcoords` its shank
(Kilosort4 places templates per shank), `n_chan` the channel count and
`notes` free text. The default folder,
[`pipeline/probes`](../pipeline/probes/README.md), holds
`H64LP_4x16lin_probemap.json` (64 channels, 4 shanks),
`Buzsaki64_5x12-H64LP_30mm.json` (64 channels, 5 shanks) and
`linear16_example.json` (16 channels, 1 shank), each with a
`<probe>.ks4.json` of Kilosort4 parameters for its layout
([Optimize for probe](#optimize-for-probe)).

### The probe list

- **Probe folder** + **Browse** + **Refresh** (the folder and the circling
  arrows after the field) list every probe `*.json` in the folder (not recursive; a probe's `<probe>.ks4.json` parameter file and
  `<probe>.chanmap.json` channel-map sidecar are not listed). The folder is a
  preference (`ProbeFolder`), and it is read again each time the tab is shown,
  so a probe saved there since (by a channel mapper opened on its own, or by
  hand) is listed; the selected probe stays selected. The **probe table** shows Probe, Ch, Shanks,
  Depth (µm, the span of `yc`) and Notes; the Notes cell is editable and
  written back into the file, where only the `notes` text changes.
- **Probe info** shows the file, `n_chan`, `chanMap` length, shank count,
  whether the probe has a Kilosort4 parameter file
  ([Optimize for probe](#optimize-for-probe)), and a channel-count check
  (`OK` / `MISMATCH`) against the active dataset. It is the run's check:
  `MISMATCH` only when the probe has more sites than the recording has
  channels. Fewer sites than channels is `OK`, and so is a recording with
  channels switched off during recording: its sites are matched by channel
  number, and the line says how many were not recorded. The number *sorted*
  counts the recording's sites less the excluded channels. When Kilosort4 could not
  read the probe (`probeMapProblems`: no `kcoords`, an extra list, a `chanMap`
  counted from 1 instead of 0, ...), the
  check line says why in red instead; `runKilosort` refuses the probe with the
  same reasons.
- The **preview plot** draws the probe as the ICA and Local reference windows
  do: each shank as a body with a tip, named under it (`Shank 1`), and each
  site as a dot colored by its `kcoords` group. When the probe has more than
  one group, a shank whose sites are all in one group is tinted that group's
  color. The active dataset's excluded channels are white, crossed out with a
  gray `x`; the check line above counts them. Sites the map marks as not
  connected are left out, and a map that cannot be drawn says why in the
  plot's place.
  **Show channel numbers** labels each site with its 1-based channel.
  **Show kcoords** labels each site with its `kcoords` group (`k1`), or
  `12 (k1)` with the channel number when both are ticked.
- Under the table, three buttons add a probe to the folder: **Design
  probe...** opens the [probe designer](#the-probe-designer) (probeinterface);
  **Map channels...** opens the channel mapper (below);
  **Import probe...** copies a probe map `.json` into the folder, and its
  `.ks4.json` parameter file and `.chanmap.json` sidecar too, when it has them
  (it asks before overwriting). Apart from them, **Edit probe .json...** opens
  the selected map in the MATLAB editor.
- **Map channels...** (also **File → Channel mapper...**) opens
  [`ChannelMapperApp`](ChannelMapperApp.md). It follows each site of a probe
  design through its package (NeuroNexus H32, H64LP ...) and headstage (Intan
  RHD2132, RHD2164 ...) to its recording row. It shows the map as a table you
  can copy and as pictures of the mated connectors. Its **Save to probe
  folder** writes the Kilosort4 probe `.json` (and its `.chanmap.json`
  sidecar) into this folder, no file dialog: the probe table lists the new
  probe at once and selects it, and the status bar says so. Recording rows
  can come from the active dataset's channel numbers.

### Assigning probes

- **Assign to ticked datasets** (the ticked rows, else the active dataset)
  / **Assign to all datasets** set `ProbeFile` (and, for all, the Exclude
  field) and write the manifests at once (**Assign to all datasets** first
  asks, **Replace** or **Cancel**, when a dataset would lose another probe of
  its own or its excluded channels would change), so the assignments survive a rescan
  and apply to scripts that run the same recordings. A channel-count mismatch
  (a probe with more sites than the recording has channels, checked as a run
  checks it: fewer sites than channels is none) is reported but never blocks.
- **Default probe** (`Probe.DefaultProbeFile`) + **Use selected probe**: the
  probe used for every dataset that has none of its own (the probe check,
  sorting, the derived signals' bad-channel geometry, the Artifacts viewer's
  lanes); it is not assigned to them. **Save to manifests**
  (`Probe.WriteDefaultToManifest`) makes the run's probe check assign it and
  save it in their manifests.
- **Probe rules (by subject)**: a table of *Subject* pattern → *Probe file*, its
  buttons in a row under it
  (`Probe.RuleSubjects` / `Probe.RuleProbes`). The subject is the `SubjectID`
  token of the dataset name (Project → Name pattern); the pattern takes `*`
  and `?`, is not case sensitive, and `*` matches every dataset in the project.
  The first matching rule gives a dataset its probe. **Add rule (selected
  probe)** adds a row for the active dataset's subject and the probe selected
  above; edit the cells for a group of subjects (`su04*`). **Apply rules now**
  assigns the probe of the matching rule to every dataset that has none of its
  own and saves it in the manifest. With **Assign automatically**
  (`Probe.AutoAssign`) the rules are applied on every Scan and in the run's
  probe check. A dataset's own probe is never replaced, and a rule whose probe
  file is missing assigns nothing (the probe check reports it). Rules go
  before the default probe, which still covers the datasets no rule matches.
  **Remove rule** deletes the selected row.

One probe for the whole project: make it the default probe. Different probes
per recording: assign them per dataset, or by rules. A dataset's own probe
always wins. The Probe button in the tab strip turns amber while a selected
dataset has no probe, or a probe file that is not there.

### Excluding channels

**Dataset** + **Exclude channels** (1-based recording channels, `1,5,32-40`)
holds the exclusions of the active dataset, written to its manifest when the
field is committed (Enter, or a click elsewhere). The list is parsed
strictly: text that does not parse changes nothing, an alert says why and
the field shows the list in force again. Channels beyond the dataset's
channel count are dropped, and the status bar says so. **Apply to ticked
datasets** gives every dataset ticked in the Project table the field's list,
in place of its own, and writes their manifests; with none ticked it asks you
to tick some. A click on it commits the field first, so the active dataset
takes the list too. The channels are matched by hardware channel number, not
by row: when recordings had different channels disabled at acquisition, each
one excludes the same electrodes at its own rows. A channel that a recording
did not record is not excluded there, and the status bar names it. **Assign
to all datasets** matches the list the same way. A recording whose hardware
numbers are not known, or repeat (an Intan recording from two or more ports),
is matched by row: when it has a channel disabled at acquisition, check its
list by hand. How exclusions reach each
step:

| Step | Excluded channels |
| --- | --- |
| Sorting | stay in the `.bin`; their sites are taken out of a copy of the probe map, `<probe>_excluded.json` in the run folder, and the probe map itself is never changed ([EphysDataset → Channel exclusions](EphysDataset.md#channel-exclusions)) |
| Signals | follow **Manifest exclusions** on the [Signals](#signals) tab (`Signals.ExcludeHandling`: `none`, `drop` or `interpolate`) |
| Spikes | are skipped when **Channels** is *all except manifest exclusions* on the [Spikes](#spikes) tab (`Spikes.Channels = "excludeManifest"`) |

### The probe designer

**Design probe...** opens
[`ProbeDesignerApp`](ProbeDesignerApp.md), which builds a probe map from
[probeinterface](https://github.com/SpikeInterface/probeinterface): from a
manufactured probe in its library, or from a generated geometry (linear,
multi-column, tetrode). You wire each contact to an amplifier channel and
save a plain Kilosort4 probe `.json` into the probe folder, so nothing
downstream depends on probeinterface. The designer runs
[`probe_tool.py`](python-drivers.md#probe_toolpy) with the Sorting tab's
**Python exe** (the `kilosort` environment has probeinterface).

<!-- wiki: ![The probe designer with a generated two-column probe](images/probe-designer.png) -->

## Artifacts

Artifact periods are stretches of a recording that the steps leave out:
Sorting erases them in the `.bin` Kilosort4 sorts, Signals in the data it
derives LFP / MUA / SPIKE / CSD from, and Spikes rejects the events inside them or
erases them before detection ([In a run](#in-a-run)). The recording files are
never changed. A period comes from one of two sources:

| Source | Where it comes from | Applies |
| --- | --- | --- |
| manual periods | marked by hand on this tab's plot (**Manual periods...**, then **Mark artifacts** in its window); saved in the dataset's manifest | always |
| automatic detections | the detector set up here, run over the whole recording by the pipeline's `artifacts` step | while **Enable automatic detection** is ticked, to the steps ticked under it |

<!-- wiki: ![The Artifacts tab after Detect / Preview](images/app-artifacts-tab.png) -->

The tab holds the automatic detector
([`EphysDataset.detectArtifacts`](EphysDataset.md#artifact-detection-and-blanking))
and the manual periods, after the common reference, in three columns: the
settings, on tabs, with **Detect / Preview** and **Manual periods...** below
them, the artifact viewer at full height (one plot, where the detected
artifacts are reviewed and the manual periods marked), and two tabs on the right:
**Preview** (the preview's summary with its per-channel table) and
**Selection** (a stretch measured with **Measure**, below). The right column is
hidden when the app opens, so the plot takes its width: press
**Preview / Selection**, at the right end of the row above the plot, to show
it, and again to hide it. A **Measure** drag shows it.

The left column, from the top:

| Part | Holds |
| --- | --- |
| **Dataset** | the active dataset: the one the tabs below show (its bad channels, its ICA components, the channels left out of its reference, its local reference), **Detect / Preview** analyzes and whose manual periods are marked |
| **Denoise order** | the order in which every read of the recording takes out the line noise, the ICA components and the reference, and where the automatic detection reads among them (`Denoise.Order`). It lists only the steps that are on (**Remove line noise**, **Enable ICA denoising**, a common reference other than *None* or **Local reference first**, and **Detection** while **Enable automatic detection** is ticked), in every order, the default order of them first: with all four on, *Line noise → ICA → Reference → Detection* and the 23 others. With one step on it names that step, and with none it says *No denoising step is on*; it is then grayed out. A step that is off keeps its place in the order, and takes it again when you turn it on; picking another order of the steps on leaves it there. The detection reads the recording as the steps placed before it leave it, and none after it; placed before a step that is on, it fills the periods it finds (and the manual ones) at its place, so the steps after it read no artifact. The ICA model is fitted on the recording as the steps placed before ICA leave it, so moving a step across ICA fits a new model, and its components are picked again. With **Detection** before **ICA**, the fit leaves out the detected periods too (as it does the manual ones), and ICA takes its components out of the recording with those periods filled, so the components' time courses show no artifact there; changing the detection settings also fits a new model ([Where the automatic detection reads](EphysDataset.md#where-the-automatic-detection-reads)) |
| **Bad channels**, **Line noise**, **ICA**, **Reference**, **Detection** | the settings, one tab each, in the order a read of the recording applies them: the **Line noise**, **ICA**, **Reference** and **Detection** tabs follow the **Denoise order** and move when it changes. **Detection** is shown when the app opens |
| **Detect / Preview** and the line under it | the preview of the active dataset with the settings of all five tabs (below) |
| **Rerun current**, **Rerun ticked** | do the denoising again with those settings, for the active dataset or every ticked one (Project tab), one after another under a progress dialog with **Cancel**. With automatic detection on, the recording is read again, whatever detection was kept, and the new one takes its place (in `<Name>_artifacts.json` while **Cache intervals** is ticked, and in the manifest). With ICA on, the model is fitted if its settings, channels, recording or the steps before it changed, else read back with the components chosen (**Fit again**, in the ICA components window, forces a new fit). Both go in the **Denoise order**; a dataset whose ICA components are not ready, with ICA before **Detection**, is not detected, and an alert names it. Line noise removal and the references keep nothing to work out: every read applies them. No signal, sorting `.bin` or spike file is written |
| **Manual periods (N)...** | how many manual periods the active dataset has; opens the Manual periods window, which lists them and holds **Mark artifacts** and **Clear all** (*Marking manual periods*, below) |

A settings tab that needs attention carries the sign the tab strip uses
after its name: *Reference x* for an error, *Detection !* for a warning.
Its tooltip says why. The sign comes from the config's problems with the
fields the tab edits (as on the tab strip, *Detection* is signed only while
automatic detection is on), and from a line on the tab shown in red, such as
the local reference's or ICA's when a run would stop. So a problem shows while
another tab is in front. A setting opened from the [Diagram](#diagram) or
from the Run tab's issues shows its tab.

The **Bad channels** tab lists the active dataset's bad channels. A bad
channel is treated as if it had not been recorded: it is left out of every
step that works on the signals, the common reference, the ICA fit, artifact
detection, spike detection, the sorter (dropped from its chanMap; they stay in
the `.bin`) and the Signals step, so the exports
([Bad channels](EphysDataset.md#bad-channels)). **Find bad channels
automatically** finds them for a dataset whose list was never set: the
channels whose noise floor lies outside the *Good noise* band on the
**Reference** tab, which stays live while the box is ticked.

| Control | Maps to |
| --- | --- |
| **Find bad channels automatically** | `Artifacts.ExcludeBadChannels` (off): a run or preview marks as bad, on a dataset whose list was never set, the channels outside the *Good noise* band, whatever the reference. Ticked or not, the channels on a dataset's Bad list are left out of every step |
| Bad, **Suggest** | the active dataset's `BadChannels` (written to its manifest). **Suggest** measures each channel's noise floor on a sample of the recording as it is and fills the field (each channel's ratio goes to the log); typing a list marks it set by hand. A list that does not parse changes nothing (an alert says why). Channels excluded on the Probe tab are not counted. When the list was set by hand and the suggestion differs, a question shows both lists first: **Use the suggestion** or **Keep my list** |
| **Apply to ticked datasets** | gives every dataset ticked in the Project table the Bad field's list, in place of its own, set by hand, and writes their manifests; with none ticked it asks you to tick some. A click on it commits the field first, so the active dataset takes the list too. The channels are matched by hardware channel number, not by row: when recordings had different channels disabled at acquisition, each one marks the same electrodes at its own rows. A channel that a recording did not record is not marked there, and the status bar names it |
| right-click a lane of the viewer's plot | **Mark ch *N* as bad** / **Unmark ch *N* as bad** adds the lane's channel to the Bad list or takes it off (set by hand, as typing it) |

The viewer draws the bad channels' lanes light gray, with *(bad)* after their
names; the Probe tab's exclusions are gray too, *(excluded)*.
The preview's per-channel table grays their rows.

The **Line noise** tab removes mains interference (hum at 60 Hz, or 50 Hz,
and its multiples) from every read of the recording: artifact detection, the
sorting `.bin`, spike detection, every signal of the Signals step, the ICA fit
when the line noise comes before ICA, and the Visualize tab's *As the
pipeline*. It does not filter: sinusoids at the line frequency and its
harmonics are fitted in each window of the recording and subtracted, so the
signal beside the line keeps its phase and a transient does not ring as it
does through a notch. It is the config's `LineNoise` section, not part of
`Artifacts`, and is off by default. The method is in
[Line noise (removeLineNoise)](EphysDataset.md#line-noise-removelinenoise).

| Control | Maps to |
| --- | --- |
| **Remove line noise** | `LineNoise.Enabled` (off). The settings below show only while it is ticked. The manual artifact periods take no part in the fit |
| Line frequency (Hz) | `LineNoise.Hz` (60; 50 in Europe and most of the world) |
| Harmonics | `LineNoise.Harmonics` (*1-3*: 60, 120 and 180 Hz at 60 Hz; *1,3,5* the odd ones). 1 is the line frequency itself. Each must stay below half the sample rate. Text that does not parse is put back as it was, and the status line says why |
| Window (s) | `LineNoise.WindowSec` (2): the fit window; windows overlap by half. Longer gives finer frequency estimates and takes a narrower band from the signal (about 2 / window Hz around each harmonic), but follows changes in the line's size more slowly |
| Frequency: *Tracked per window* / *One for the recording* / *Fixed at the line frequency* | `LineNoise.Tracking` (`"window"` / `"global"` / `"fixed"`). Tracked per window (the default): the line's frequency is found again in each window and smoothed over the windows. One for the recording: the best frequency over all the windows together (short or quiet recordings); a step that reads the recording in pieces then finds one per piece, and the tab carries a warning. Fixed: the line frequency exactly |
| Max deviation (Hz) | `LineNoise.MaxDeviationHz` (0.25): how far the line's frequency may be from the line frequency. Off while the frequency is fixed |
| Smoothing (windows) | `LineNoise.SmoothWindows` (5, odd; an even number is raised by one): the running median that steadies each window's frequency. Only while the frequency is tracked per window |
| **Each channel its own frequency** | `LineNoise.PerChannel` (off: one frequency for all the channels, found from all of them at once, since the mains is the same on every channel recorded together; each channel's amplitude and phase are still its own). On: for channels not recorded together; slower, and weak on a quiet channel |
| Removed: *As far as it stands out (soft)* / *Only above Min SNR (hard)* / *Always, whole* | `LineNoise.Gate` (`"soft"` / `"hard"` / `"none"`). As far as it stands out (the default): a strong line is removed whole, and a channel or window without one is barely touched |
| Min SNR (dB) | `LineNoise.MinSNR` (6): with *Only above Min SNR*, the line is removed where it stands at least this far above the background beside it. Only for that choice |

The line at the bottom of the tab says *Off: no line noise is removed.* while
the box is unticked. Otherwise it names the active dataset and what is
removed, *removes 60, 120, 180 Hz from every read, in 2 s windows.*, or, in
red, why a run would stop (a setting out of range, or a harmonic at or above
half the dataset's sample rate); the tab then carries *Line noise x*.

The **ICA** tab, ICA denoising in every step, is for noise that many
channels share. Movement, or the reference electrode's own signal, shows up on
all of them at once. ICA splits the recording into components; the ones you
mark are subtracted from every channel, at ICA's place in the **Denoise
order** (by default after the line noise and before the reference), and the
rest is kept. It is the config's `ICA` section, not part of `Artifacts`: every step
that reads the recording takes it, whether or not detection is on, and a
problem with it signs the tab, and colors the Artifacts tab even while detection is off. It is off by
default, and no components are then taken out. The method, the measures
and its limits are in [ICA denoising](EphysDataset.md#ica-denoising).

<!-- wiki: ![The ICA tab with ICA enabled, on a dataset whose components are picked](images/app-ica-panel.png) -->

| Control | Maps to |
| --- | --- |
| **Enable ICA denoising** | `ICA.Enabled` (off): fit a model once per dataset, on a sample of its recording as the steps placed before ICA in the **Denoise order** leave it, and remove the components chosen for the dataset from every read of the recording at ICA's place in that order (by default after the line noise and before the local and the common reference): artifact detection, the sorting `.bin`, spike detection, the signals ticked for it on the Signals tab and the Visualize tab's *As the pipeline*. Which components is each dataset's own, kept in its manifest. The fit leaves out the manual artifact periods, and the detected ones too while **Detection** comes before ICA in the **Denoise order**. The settings below show only while it is ticked |
| Method: *Picard (maximum likelihood)* / *RICA (MATLAB)* | `ICA.Method` (`"picard"` / `"rica"`). Picard is the default; it is a separate package (github.com/pierreablin/picard) that comes with this repository, in `toolboxes/picard_matlab`, so there is nothing to install (a copy on the MATLAB path, or one `PICARD_DIR` names, is used instead). RICA is MATLAB's `rica`, in the Statistics and Machine Learning Toolbox, with nothing to install. Another method fits another model, and its components are picked again |
| Components: number, **Automatic** | `ICA.NumComponents`: ticked (the default) is `NaN`, as many components as the rank of the fit sample (one per channel fitted when the channels are all independent); untick it to type a number, at most the channels fitted |
| Fit high-pass (Hz) | `ICA.FitHighpassHz` (1; 0 = none): a zero-phase high-pass of the sample the model is fitted on, so that slow drifts do not steer the fit. The recording itself is not filtered: the components are removed from the broadband read. Another value fits another model, and its components are picked again |
| Fit low-pass (Hz) | `ICA.FitLowpassHz` (0, the default: none): a zero-phase low-pass of the sample the model is fitted on, so that the fit is steered by the slower activity only (LFP-band artifacts, movement, line noise) and not by spikes. With **Fit high-pass**, the sample is band-passed between the two, so the low-pass must be above the high-pass (else the tab is signed, and a run stops), and below half the sample rate (else the fit stops and says so). The recording itself is not filtered: the components are removed from the broadband read. The components' measures in the [ICA components window](#ica-components) are taken on the filtered sample, so a low-pass below 6000 Hz lowers their *Spike band (%)* (at 300 Hz or below, no component looks like a neuron). Another value fits another model, and its components are picked again |
| Convergence tolerance: number, **Method's default** | `ICA.Tolerance`: the fit stops once its convergence measure is below it (Picard: the largest entry of its projected gradient; RICA: its gradient tolerance). Ticked (the default) is `NaN`, the method's own, which the field shows: 1e-7 for Picard, 1e-6 for RICA. Untick it to type a value. When a fit ends with *did not converge*, raise it ten times at a time (Picard: 1e-6, then 1e-5); a smaller value fits more closely and takes longer. Another value fits another model, and its components are picked again; the method's own, unticked and left as shown, is the same as ticked and keeps the model |
| Max iterations: number, **Method's default** | `ICA.MaxIterations`: the most iterations the fit may take before it ends with *did not converge*. Ticked (the default) is `NaN`, the method's own, which the field shows: 500 for Picard, 1000 for RICA (for each of its fits). Untick it to type a whole number. When a fit ends with *did not converge* while its progress showed the gradient still falling toward the tolerance, raise it (2000, say); when the gradient had stopped falling, raise the tolerance instead. A fit stops where it converges, so changing it keeps the models already fitted, and the components picked on them; it only lets a slow fit run longer (a model kept by the box below is fitted again) |
| **Keep a fit that did not converge** | `ICA.KeepUnconverged` (off by default). Off: a fit that ends with *did not converge* fails, and nothing is kept. On: its components are kept as the fit left them, with a warning, and reviewed and removed as any others; the **ICA components** window, the status line and **Fit ticked**'s alert say the fit did not converge. They may not be fully separated (one source split over two components, or two mixed in one), so check them before removing any. Such a model is fitted again when **Max iterations** changes or this is unticked; that gives a new model, and the components picked on the old one are picked again. A model that converged is the same either way |
| Fit on: *CPU* / *GPU (NVIDIA graphics card)* | `ICA.Device` (`"cpu"` / `"gpu"`): where the Picard fit runs. CPU is the default. GPU runs it on the computer's NVIDIA graphics card through the Parallel Computing Toolbox, many times faster (a fit of minutes takes seconds). Where MATLAB finds no GPU it can use, the fit runs on the CPU and a warning says so. Off for RICA, which always fits on the CPU (the choice is kept). Changing it keeps the models already fitted: the CPU and the GPU fit the same model, to rounding ([On the GPU](EphysDataset.md#on-the-gpu)) |
| Components picked: *By hand (a run stops until reviewed)* / *Automatically (suggestion rules)* | `ICA.Selection` (`"manual"` / `"auto"`). By hand: a run stops on a dataset whose components were never reviewed; open **ICA components...**, tick the ones to remove and **Save**. Automatically: a dataset never reviewed takes the components the suggestion rules pick (broad components that follow the average of the channels, and line noise, with the starting thresholds of the config's `ICA.Suggest_*` fields), saved in its manifest; a choice made by hand is kept. A model fitted again as another model (other settings, channels or recording) voids a choice made on the old one: with *By hand* the dataset is then not reviewed; with *Automatically* a voided suggestion is suggested again, but a voided choice made by hand is never replaced by a suggestion, and the dataset waits for you |
| Fit: *All channels together* / *Each shank on its own* | `ICA.Groups` (`"all"` / `"shank"`). All channels together (the default): one model over every channel fitted. Each shank on its own: a model per shank of the dataset's probe (its own, else its probe rule's or the default probe; the shanks are the probe's `kcoords`), so a component is made from, and removed from, one shank only, and an artifact on one shank cannot leak into the others. The [ICA components window](#ica-components) lists the components of every shank together, with their shank, and the line under these settings says how many shanks were fitted; **Components** is then per shank. Channels off the probe are fitted together, as one more group; without a probe, or with one shank, every channel is fitted together. Another choice fits another model, and its components are picked again |
| Distance taper (µm): number, *0 = off* | `ICA.TaperUm` (0, the default: off). Off, each removed component is taken out of every channel as fitted. A distance in micrometers: each removed component is taken out in full at the site where it is largest, and less with distance from there (61% at this distance, 14% at twice it, 1% at three times), on the dataset's probe, so its removal stays local. It applies to every removed component, so a broad one (the common reference, line noise) is then left partly in place far from its peak: keep it off, or wider than the probe, when you remove such components. Channels off the probe lose the full share. Changing it keeps the model and the components picked; the ICA components window's *Variance removed per channel* and the Artifacts plot show its effect ([distance taper](EphysDataset.md#ica-denoising)) |
| **ICA components...** (with **Fit ticked**, in a row of their own under **Enable ICA denoising**) | opens the [ICA components window](#ica-components) on the active dataset (on while ICA is enabled and a dataset is active) |
| **Fit ticked** | fits the model of every ticked dataset (Project tab) now, one after another, under one progress dialog, and keeps each in `<Name>_ica.mat`, so that reviewing a batch of datasets needs no fit between them: **ICA components...** then reads each model back. A model already kept for the settings in force is only read back. With **Enable automatic detection** on and **Detection** before **ICA** in the **Denoise order**, each dataset is taken through the steps in that order: its artifacts are found first (the detection **Detect / Preview** found, or the one in `<Name>_artifacts.json` for these settings, is taken as it is; otherwise it is detected under the same dialog and kept), and its fit leaves those periods out; the status line adds *Detection comes before ICA: N fit(s) left out the artifact periods it found*. What the first read does to the choice is done too: a choice made on another model is voided (an alert names those datasets), and with *Automatically* a dataset never reviewed takes the suggestion. The status line says how many models were fitted and how many were already kept, and how many datasets still need their components reviewed; failures are listed in an alert. **Cancel** stops the fit under way (nothing kept for it) and the datasets after it; the models finished stay kept. An open [ICA components window](#ica-components) whose dataset's model was fitted again is closed at the end, its unsaved ticks dropped (the status line adds *The ICA components window was closed: its dataset's model was fitted again, so its ticks no longer apply (nothing was saved).*); a window whose model is still the dataset's stays open. The Artifacts plot then takes the active dataset's new model. On while ICA is enabled and a project is scanned |
| the line under the settings | the active dataset's state, read from its properties and its files only; it never fits (see below) |

`ICA.FitSegmentSec`, `FitSamples`, `LineHz` and the `Suggest_*` rules have no
control and keep the config's values (a script or the config file sets them;
[the section](EphysPipeline.md#sections)). There is no **Apply to ticked
datasets**: components are numbered per model and do not carry from one
recording to another.

The line at the bottom of the tab says, for the active dataset: with ICA off, *Off:
no ICA components are taken out of the reads.* With it on, the dataset's name and
either *N components* (*N components (4 shanks, each fitted on its own)* for a
model fitted by shank), *model fitted (kept in `<Name>_ica.mat`)* or *not fitted
yet (fitted on the first read, by ICA components..., or for every ticked dataset
by Fit ticked)*; then *.* for a
dataset never reviewed (with *Automatically*, *; the suggestion rules pick the
components on the first read.*), *, none removed (reviewed).*, *, none removed
(suggested by the rules).*, or *, N removed (set by hand / suggested by the
rules): 1,4.* A choice made by hand that a refit voided shows as *; none
removed (the choice made by hand was voided by a new fit).* What a run would
stop on follows in red, *A run would stop:* and the reason, and signs the tab. The reasons are
that the components were never reviewed (*open ICA components..., tick the
ones to remove and Save*); that, with *Automatically*, the components chosen by
hand were voided when the model was fitted again and are not replaced by a
suggestion (*open ICA components..., tick the ones to remove and Save*); that
the components were chosen on another model (*fitted again since: review them
again in ICA components...*); that an ICA setting cannot be used; or that the
recording cannot be read from any sample, which the fit needs.

The **Reference** tab, the local and the common reference for every step,
is the config's `Reference` section, not part of `Artifacts`: every step that
reads the recording takes the reference, whether or not detection is on, and
a problem with it colors this tab even while detection is off. It sits here
because detection is the first of those reads, and the viewer shows the
referenced signal. The Signals tab picks which derived signals take it.

| Control | Maps to |
| --- | --- |
| **Local reference first** | `Reference.Local`, a setting for the whole pipeline: before the common reference, subtract from each channel its dataset's local reference channel, as recorded: one per shank, or one for the whole probe ([Local reference](#local-reference)). The line under it gives the active dataset's references and, while it is ticked, what a run would stop on, in red |
| **Give new datasets their probe's default** (under **Local reference first** and **Local reference...**) | `Reference.LocalAutoAssign`: a dataset without a local reference of its own takes its probe's default, on its own channels, and keeps it in its manifest, on Scan and when a run starts ([A probe's default](#a-probes-default)). **Save and use for new datasets** in the window makes a probe's default and ticks it |
| **Local reference...** | opens the [Local reference window](#local-reference) on the active dataset's probe |
| Reference: *None (as recorded)* / *CAR: common average* / *CMR: common median* | `Reference.Mode` (`"none"` / `"car"` / `"cmr"`), a setting for the whole pipeline: subtract, sample by sample, the mean or median of the good channels from every channel, once, as each step reads the recording - artifact detection, the noise level of the fill, the sorting `.bin` (Kilosort4's own `do_CAR`, or a SpikeInterface sorter's own common reference, is then turned off, so it is not referenced twice), spike detection, the derived signals ticked on the Signals tab (MUA and SPIKE by default, not the LFP), and the Visualize tab's *As the pipeline*. The preview and the viewer show the referenced signal. A config saved with the adaptive weighted CAR (`"wcar"`, since removed) keeps the reference shown and says so when it is opened. See [Common reference](EphysDataset.md#common-reference-car--cmr) |
| Good noise (x median): *low* to *high* | `Reference.BadLow`, `BadHigh` (0.3 and 2, Ludwig et al. 2009): a channel whose noise floor lies outside this band, relative to the median across channels, is suggested to stay out of the reference, and is marked bad while *Find bad channels automatically* is ticked |
| Left out, **Suggest** | the active dataset's `ReferenceExclude` (written to its manifest): channels kept out of the average, though still referenced. **Suggest** measures each channel's noise floor on a sample of the recording and fills the field (each channel's ratio goes to the log); typing a list marks it set by hand. A list that does not parse changes nothing (an alert says why). A dataset whose list was never set gets the suggestion on its first referenced run or preview. Channels excluded on the Probe tab, and the bad channels, stay out of the reference too. As for the bad channels, **Suggest** asks before it replaces a different list set by hand |

The **Detection** tab is the config's `Artifacts` section, after its bad
channels; the rows after *Order channels by probe layout* are the controls
outside the tabs.

| Control | Maps to |
| --- | --- |
| **Enable automatic detection** | `Artifacts.Enabled`: run automatic detection (manual periods always apply) |
| Method, Threshold, RMS window, Stitch gap, Pad, Min channels | `Artifacts.Method`, `Threshold`, `RmsWindowMs`, `MergeGapMs`, `PadMs`, `MinChannels` |
| High-pass before detecting, High-pass (Hz) | `Artifacts.Filter`, and `FilterCutoff`: a high-pass filter's cut-off, or a band-pass filter's lower edge. `FilterType`, `FilterOrder` and a band's upper edge have no control and keep the config's values; with a low-pass filter (a config written by hand or by a script) the field is off. They apply to runs as well as the preview. 0 Hz is not a cut-off: typing it puts the cut-off in force back and the status bar says so (untick the box for no filter) |
| Erase with: *Gaussian noise (recording level)* / *Zeros* | `Artifacts.Fill` (`"noise"` / `"zero"`): what replaces the artifact samples, manual periods included. Noise by default - Kilosort4 reads a block of zeros across every channel as a signal discontinuity. Each period becomes a straight line between the signal's levels on either side plus that noise; its level is measured on up to 16 chunks spread over the recording, above `Artifacts.NoiseBandHz` (300 Hz), and `Artifacts.NoiseSeed` makes a rerun repeat; neither has a control here |
| Erase in sorting (in the .bin the selected sorter sorts) / Apply in spike detection (reject or erase: Spikes tab) / Erase in the signals (LFP / MUA / SPIKE / CSD, before filtering) | `Artifacts.ApplyToSorting`, `ApplyToSpikes`, `ApplyToSignals`: whether the detected artifacts reach those steps (manual periods always do). The signals take any periods only while the Signals tab's *Erase the artifact periods first* is ticked, and spike detection only while the Spikes tab's *Artifact periods* does not ignore them |
| Cache intervals | `Artifacts.CacheIntervals` (`<Name>_artifacts.json`) |
| Order channels by probe layout | display only, not saved: the viewer's lanes and the per-channel table in probe order (below). Needs a probe (the dataset's, else a probe rule's or the config's default probe), and is ticked by default when there is one |
| Dataset (above the tabs) | the active dataset, the same choice as the Dataset menu and the other tabs' Dataset boxes |
| **Detect / Preview** | `analyzeArtifacts` over the active dataset (streamed, read-only; on the process pool when the Run tab's **Parallel** box is ticked): summary + per-channel table, and the detected artifacts in the viewer. With ICA on and placed before **Detection** in the **Denoise order** (the default), the model is worked out first, and with its components not chosen (*By hand*) an alert says so and nothing is previewed; if the fit replaces the model an open **ICA components...** window shows (an ICA setting changed), the window is closed, its unsaved ticks dropped, and the status bar says so. With **Detection** before **ICA**, the detection reads without ICA: nothing of ICA is fitted or asked, so the periods can be found before the components are chosen, and **ICA components...** then fits the model without them, taking the periods found here (it does not detect again while the detection settings and the dataset's channels are unchanged; nor does **Fit ticked**, the Spikes tab's **Preview** or the plot's ICA). Showing a detection the precompute kept counts the same |
| Detected artifacts: **<** / number / **>**, Go to (s), Context (ms), Channels, **Shanks** (with **All**), Color by shank, **Filter** with High-pass (Hz) and Low-pass (Hz), Scale; then the plot's buttons in a row of their own: **Measure**, **Shade artifacts**, **Reset view**, **?**, **Hide controls** | the artifact viewer (display only, below). **Hide controls** (or H over the plot) folds every row above the plot away, so that the plot takes their height; **Show controls**, then at the right of the note above the plot, brings them back. Not saved |
| **ICA**, **Follow component**, **Heatmap**, **Traces on top** (the row above the plot, under Channels / Shanks) | the viewer's ICA view and heatmap (display only; the *ICA* list and *Follow component* are kept between sessions, and so are *Heatmap* and *Traces on top*; *ICA and the heatmap*, below) |
| **Events**, **Lines** (at the right of the Scale row, under it) | display only: the dataset's digital lines on the plot, as on the Visualize tab; **Events** is kept between sessions (*Digital lines*, below) |
| The strip under the plot | display only: the whole recording, with lines that show where ICA is active; a click shows that time in the plot (*The whole recording*, below) |
| **Measure**, the **Selection** tab | display only: a stretch dragged over the plot, scored by every detection method (*Measuring a stretch*, below) |
| **Preview / Selection** | display only, not saved: shows or hides the right column, the **Preview** and **Selection** tabs (hidden when the app opens) |
| Ctrl+drag on the viewer, **Restore bounds** | the active dataset's `ArtifactAdjustments`: detected artifacts with their onset or offset moved by hand (written to its manifest; *Moving a detected artifact's bounds*, below) |
| **Manual periods...**: the window's periods table, **Mark artifacts**, **Clear all** | the active dataset's `ManualArtifacts` (written to its manifest); **Mark artifacts** marks them on the viewer's plot (*Marking manual periods*, below), **Clear all** removes them all, after asking (it cannot be undone). **Keep on top of the app** is display only |

Changing **Method** replaces the threshold with the new method's default
(*Running RMS* 9, *MAD* 8, *Absolute microvolts* / *Common-mode* 1500 µV) when the
field still holds the previous method's default; a threshold typed for the
previous method stays. `validate` warns about an *Absolute microvolts* or
*Common-mode* threshold below 50 µV.

**Detection methods.** Each method flags samples one channel at a time:

| Method | A sample is flagged on a channel when | Threshold in |
| --- | --- | --- |
| *Running RMS (per-channel SD)* (default) | its running RMS (over **RMS window**; 0 = about 1 ms) is more than *Threshold* robust SDs (1.4826 × MAD of the RMS) above the channel's median RMS | robust SDs |
| *MAD (per-channel SD)* | \|x − median\| / (1.4826 × MAD) > *Threshold* | robust SDs |
| *Absolute microvolts* | \|x\| > *Threshold* | µV |
| *Common-mode (mean)* | \|mean over the channels\| > *Threshold*, on every channel at once. It is measured on the signal as recorded, since a common reference subtracts that very mean | µV |

A sample is an artifact when at least **Min channels** channels flag it at
once (common mode aside). With a common or a local reference on, **Also test the unreferenced
signal for common-mode artifacts** (`Artifacts.CommonModeUnreferenced`, on by
default) runs the common-mode test on the signal as recorded too, so broad
artifacts the reference cancels (movement, chewing) are still flagged for the
unreferenced LFP. The detection reads the recording as the steps placed
before **Detection** in the **Denoise order** leave it (by default all of
them); placed before the reference and ICA, it reads the recording as stored,
and this test has nothing more to read. Runs of artifact samples separated by at most
**Stitch gap** of clean signal are joined, and each run is widened by **Pad**
on both sides. The channels excluded on the Probe tab take no part. The
detector works chunk by chunk as it streams the recording, but the result does
not depend on the chunks: the median and MAD are the recording's own, each
chunk is read with context beside it, and the runs are joined and widened once
over the whole list, so a run across a chunk boundary is one artifact. With a
common reference the unreferenced recording is also tested for a common mode
above 1500 µV, since the LFP is derived without the reference by default and
the reference cancels a broad artifact. See
[Artifact detection and blanking](EphysDataset.md#artifact-detection-and-blanking).

**The preview.** **Detect / Preview** fills the **Preview** tab on the right
(press **Preview / Selection** to show it).
Its summary gives the settings (method and threshold, RMS window, stitch gap
and pad, min channels), what was read (duration, channels, samples, rate),
the samples flagged and their share of the recording, the number of
intervals, the worst channel, and whether a run applies the detection
(*applied* while **Enable automatic detection** is ticked). The per-channel
table lists **Ch**, **Name** (and **Shank** with a probe), **#Samples**
flagged on that channel and **% of duration**. Those counts come before the
**Min channels** combination, so they show which channels drive the
detections. The preview writes nothing.

**A kept detection.** When the active dataset's `<Name>_artifacts.json` holds
a detection made with the tab's settings (by a pipeline run, or by the
[precompute after a copy](#precompute-for-curation)) and its per-channel
counts, the tab shows it at once, without reading the recording: when the tab
opens, when it shows another dataset, as soon as the precompute has done the
active dataset, and on **Detect / Preview**. The line under the button then
says `Kept detection of <Name> (<Name>_artifacts.json, ...): the recording was
not read again.` Change a setting and **Detect / Preview** reads the
recording. A detection is matched on everything that decides what it finds
(settings, bad channels, reference channels, ICA components), so one that
cannot be matched without reading the recording (bad channels or reference
channels not settled yet) is not shown. A file from before the counts were
kept is still used by a run, but the tab detects again.

**Artifact viewer.** After a preview, the middle plot shows one
detected artifact at a time (**<** / **>** or type its number), with **Context** ms of
signal either side (0 = auto: twice the artifact's length, 25 ms to 5 s). It
draws the signal the detector saw (high-passed when *High-pass before
detecting* is ticked) for the **Channels** the artifact is largest on, one lane
each, against recording time (s). Samples a run would remove are
**red** and those it keeps are **black** (red is what gets replaced: in the
`.bin` by noise or by zeros as *Erase with* says, in the signals by a straight
line). The two kinds of period are told apart by color: detected (automatic)
artifacts are shaded **orange** and manual periods **purple**, as on the
Visualize tab, and the one shown has dashed lines at its onset and offset.
**Shade artifacts** (amber while on) or **S** over the plot turns the shading
off to show the signal under it; the dashed bounds stay. What counts as removed follows the controls as they are set:
manual periods always, and detected artifacts only when **Enable automatic
detection** is ticked together with *Erase in sorting*, *Apply in spike detection* or *Erase in the
signals*. The line above the plot says which of them apply, and it warns when a detection setting has changed
since the preview, or when what the detection read has: the dataset's bad or
excluded channels, its reference channels or its ICA components. Press
**Detect / Preview** again then. The plot has no legend and no text under it, so it takes
the full height: **?** (at the right end of the row of buttons above the plot) says what each color means and
lists the mouse and keys (below), and the **Shanks** buttons name the shanks'
colors (*Probe layout*, below). **Scale** fits the lanes to the whole window, or to the
kept signal: six robust SDs of the signal outside the artifacts (at most the whole
window's fit), so the lanes are scaled to the clean signal and you can
check that none of the artifact is left on either side. **Manual** takes the lane spacing typed in **Lanes
(uV)**; otherwise that field shows the spacing drawn, and typing in it switches
to Manual (0 goes back to fitting). Values larger than the lanes cross into the
neighboring lanes. **Clip to lanes** (beside **Lanes**, off by default) cuts
each lane's signal at the lane's edges instead, so a large artifact stays in
its lane; the y-axis label then says *larger values clipped*. It does not apply
to a heatmap drawn alone. Every built-in reader reads just the
window shown (an Intan traditional file block by block); a third-party reader
without random access reads the chunk that holds the artifact once and keeps
it while you step through that chunk's artifacts. A new active dataset clears
the viewer.

**The plot's filter.** **Filter**, at the end of the **Channels** row, sets
how the plot is filtered, for the display only: detection, the ICA fit and
every run keep their own filters. *As detected* (the default) draws the signal
the detector saw, as above. *Raw recording* draws it with no filter at all,
broadband, even when detection filters (the reference, and the **ICA** menu's
choice, still apply; *ICA: Original* for none). *As the ICA fit* takes the ICA panel's **Fit
high-pass (Hz)** and **Fit low-pass (Hz)** as they are set, to look at the
band the ICA model is fitted on. *Custom* takes the plot's own **High-pass
(Hz)** and **Low-pass (Hz)**; typing in either switches to it. Under them
are the common EEG bands (`SignalFilter.presets`): *Delta* (1-4 Hz), *Theta*
(4-8), *Alpha* (8-13), *Beta* (13-30), *Low gamma* (30-60), *High gamma*
(60-150) and *Ripple* (150-250), then *Spike* (300-6000 Hz, the plots' own),
each a band-pass between its edges, which the two fields then show. Each is a
4th-order zero-phase Butterworth: a high-pass, a low-pass, a band-pass between
the two when both are above 0, broadband when both are 0. The two fields
always show the cut-offs drawn, and the second line of the plot's subtitle
names them (`low-passed at 300 Hz, display filter`, `band-passed 1-300 Hz, as
the ICA fit`, `band-passed 4-8 Hz, theta band`, `broadband, raw recording`). A low-pass not above the high-pass, or a cut-off at or above
half the sample rate, is refused: a typed value goes back, and the status
line says why. The ICA views, the heatmap and **Measure** take the filter
drawn too, and so does the time course in the
[ICA components window](#ica-components) while it is open.

**Artifact periods as detected.** With **Detection** placed before a step
that is on in the **Denoise order**, every read after Detection's place
has the artifact periods filled: each period is a straight line on every
channel, so ICA and the references never see the artifacts
([Where the automatic detection reads](EphysDataset.md#where-the-automatic-detection-reads)).
The plot draws the rows inside those periods as the detection reads them
instead (the steps before Detection, then the plot's filter), so the
artifacts stay in view to review; the rest is drawn as every step reads
it, and the subtitle adds *artifact periods as detected (the steps after
Detection read them filled)*. The periods are the detection kept for the
settings in force (**Detect / Preview**, the precompute or a run) and the
manual ones; the plot never detects to draw them.

**ICA and the heatmap.** A row of controls above the plot, under the
**Channels** / **Shanks** row, holds **ICA**, **Follow component**, **Heatmap**
and **Traces on top**. **ICA** is on while ICA denoising is enabled and the
dataset has a fitted model: *ICA removed* (the default) draws the signal as a
run reads it, with the chosen components taken out; *Original (no ICA)*
without them; *ICA removed + original* both, the original in light blue
under it; *What ICA removes* what the ticked components take out (the original
minus the ICA removed). Spike-shaped events in those traces are a sign that a
ticked component carries neural signal and should be kept. **I** over the plot
flips between *Original (no ICA)* and the ICA view shown before it, to blink
between before and after. While **ICA components...** is open, the plot takes
out the components ticked there as you tick them, and **Follow component**
draws the channels that carry most of the component selected there; see
[ICA components](#ica-components). Both settings are kept between sessions.

**Heatmap** draws a colored picture of channels by time under the traces: blue
negative, white zero, red positive. It is *Off* by default.

| **Heatmap** | Colors |
| --- | --- |
| *Off* | no heatmap |
| *Selected component* | what the component picked in the ICA components window contributes to each channel, in microvolts, as the pipeline would see it (after the reference and the preview's filter). It needs that window open with a component picked; otherwise no heatmap is drawn and the plot's subtitle says to pick one. One component has the same time course on every channel, scaled by its weight, so this view shows when it is active and how large it is on each channel, in step with the traces |
| *What ICA removes* | what the ticked components together take out of each channel (the saved choice when the window is closed). It shows whether the removal is broad (noise shared by the channels) or concentrated on a few channels |
| *Signal* | the signal the traces draw, as colors |

*Selected component* and *What ICA removes* need ICA denoising on and a fitted
model; otherwise no heatmap is drawn and the subtitle says so. **Traces on
top** (ticked by default) draws the traces over the heatmap, on the same
channels as usual (**Channels**, **Follow component**). Unticked, the heatmap
is alone and shows every channel on the shanks shown (the **Shanks** buttons),
top of the probe first while **Order channels by probe layout** is ticked;
**Channels** and **Follow component** are then grayed. Full color is
the lane's half height, so with the traces on top a fully red or blue patch is
a deflection that reaches the lane's edge, and the colors compare directly with
the traces. Alone, the scale is fitted to the heatmap's own values by the
**Scale** list. The voltage keys (below) and **Scale**: *Manual* change it, and
the y label gives the value (*color ±12 uV*). The orange and purple shading
stays visible over the heatmap. With more than about 40 rows, only some lanes
are labeled on the y axis. **Heatmap** and **Traces on top** are kept between
sessions.

**Digital lines.** **Events**, at the right end of the Scale row,
draws the dataset's digital lines (TTL inputs) on the plot as the
[Visualize tab](#visualize) does, with the same look: *Over the traces* (a
solid line at each onset and a dotted one at each offset, across the lanes, in
the line's color), *Above the traces (TTL)* (each line as a TTL trace in a row
of its own, about 16 pixels tall, above the top lane and named on the y axis),
*Both*, or *Off* (the default). The lines come from the same places as
Visualize's: the Signals step's extract, else `<Name>_events.mat`; they are
looked for when **Events** is turned on and with the first stretch drawn of
each dataset, never by reading the recording. **Lines** (on while **Events**
is not *Off*) says how many lines are drawn (*Lines: 1 of 3*; its tooltip says
where they came from) and opens a menu: each line with its count of events,
ticked while it is drawn (a click turns it on or off), *All lines with
events* and *None*. While none are found, its last item, **Read events**,
reads the digital inputs from the recording (for some formats the whole
recording) and keeps them in `<Name>_events.mat`, as Visualize's **Read
events** does. At first every line with an event is drawn; a line picked
stays picked on the next dataset that has it. A right-click on a TTL row
names no channel.

Each stretch the plot reads (a step, a page, **Go to**) uses the dataset's ICA
model when its components are reviewed. A model held, or kept in
`<Name>_ica.mat` for the settings in force, is used at once. When there is
none for those settings (an ICA setting or the bad channels changed, or the
file is gone), the plot fits it first, under a progress dialog, *Artifacts:
ICA model*, with **Cancel**; it never fits without showing it. **Cancel**
keeps nothing: the stretch is drawn without ICA, its subtitle says *NOT ICA
denoised (the ICA fit was canceled)*, and the status bar says why. The next
stretch read asks again; **Fit ticked** or **ICA components...** fit the
model once, after which the plot needs no fit.

**Go to (s)** shows a stretch of the recording instead of an artifact: from
the time typed (the field is empty until a stretch is shown, and then holds
its start), 2 s long (or as wide as the stretch already shown), at most
the widest window (below) and kept inside the recording, drawn as the detector sees it (filtered
as the last preview, else as the detection settings say). No artifact is
chosen, so there are no dashed bounds; every detected artifact and manual
period in it is shaded, and the channels drawn are the ones largest in it.
It works before any preview, so manual periods can be marked anywhere. On a
stretch, PgDn / PgUp page to the next / previous stretch as wide and End /
Home go to the recording's end / start; **<** / **>** go back to the detected
artifacts (the last before the stretch, the first after its start).

**The whole recording.** The strip under the plot shows the active
dataset's recording from start to end, as the Visualize tab's overview strip
does: its signal, the detected artifacts of the last preview shaded orange
(with any bounds moved by hand) and the manual periods purple, each at least a
pixel wide, and a blue box where the plot is, which follows every pan and zoom. Click it to show that time in
the plot: the detected artifact clicked (within three pixels of it, the
nearest), with its **Context**, or else a stretch of the recording around the
time clicked, as **Go to (s)** shows it (2 s, or as wide as the stretch
already shown). Hold the button and drag to move the plot along the recording,
centered on the pointer. Only the plain left button counts. It works before any preview,
so it is also a quick way to find a place to mark a manual period. The signal
is the recording as stored, with no ICA and no reference, so it stays put
while the settings on the left change, and a broad artifact a reference would
cancel still shows; per pixel column it is the median, over the channels a run
keeps, of each channel's min and max. It is drawn from the recording's
envelope, `<Name>_envelope_recording.dat`, the file the Visualize tab uses for
the recording read as stored (*Envelope*, under [Visualize](#visualize)).
When there is none yet, the tab builds it in the background while it is
showing (the strip's caption says how far; the strip can be used meanwhile),
unless the Visualize tab is already building it, and draws the signal once it
is there. Another active dataset stops the build, and so does closing the app.

**Where ICA is active.** While the dataset has an ICA model, the strip also
draws lines that show where in the recording ICA components are active, so you
know where to look before you remove them. There are two, on one scale: dark
red, the components being removed (the ones ticked while **ICA components...**
is open, else the dataset's saved choice), and teal, the component picked in
the ICA components window (only while it is open with one picked). Each line is
the component's peak size per stretch of the recording, in microvolts: the
component's contribution, as its RMS over the channels the model was fitted
on, from the recording as stored. It is a peak, so a brief artifact shows. The
red line is an upper estimate (*at most about*, the components' peaks
combined), exact for one component. The strip's caption gives the microvolts at
full height, for example *; lines: ICA removed (red), component 3 (teal), full
height 85 uV*, or how far the reading is (*; reading ICA activity: 40%*). A
click on the strip still goes to that time, so a bump in a line is one click
away, and **Go to peak** in the ICA components window goes to where a component
is largest. The lines need one pass over the whole recording for each ICA
model. It is read in the background while the Artifacts tab is showing, after
the strip's own signal, and kept in `<Name>_envelope_components.dat`, beside
the other envelopes: a display cache of a few MB, built again when the model
changes (**Fit again**, new ICA settings or channels). Without a model, with
ICA off, or until it is read, the strip shows no lines. The **Overview
envelope** box of the [Precompute for curation](#precompute-for-curation)
panel builds it ahead of time.

**Probe layout.** With a probe (the dataset's, assigned on the Probe tab, else
the config's default probe), *Order channels by probe layout* is ticked by
default. The lanes are then drawn as
the channels sit on the probe: shank by shank, from the top of each shank down
(larger `yc` first, as the Probe tab draws the probe), with a dotted line
between shanks. At the plot's left edge a bar in the shank's color spans the
lanes of each shank, labeled once per shank (*Shank 1*). The bars are there in
recording order too: a shank whose lanes are apart then has a bar beside each
group of them, and its label on the largest. The per-channel table follows the same order and gains a Shank
column. **Color by shank** (on by default) draws each shank's kept signal in
its own color. **Shanks** has a button per shank of the probe, in that color,
and stands for a legend: filled while the shank is shown, its color in its text
while it is hidden. Click one to hide or show its shank's channels (the last
one shown stays on); **Channels** still picks the ones the artifact is largest
on among them. With two shanks or more, **All**, after the buttons, shows every
shank again (it is on while one is hidden). With **Color by shank** unticked, the lanes and the buttons are
black. Removed samples stay red. Without a probe the row says *no probe*. The probe's `chanMap` values are `.bin`
rows, as for sorting: recording channel `c` sits at the site whose `chanMap`
value is `c − 1`
([`EphysDataset.channelLayout`](EphysDataset.md#probe-layout)). The detectors
treat every channel alike, so the order only changes the display. When the
active dataset changes to one on the same probe file, the checkbox keeps its
value and the **Shanks** buttons their selection (with the same shanks). A
different probe (another dataset's, one assigned to the dataset, or, for a
dataset without one, a change of the default probe or the probe rules: an
edit, or an opened config) resets the checkbox to its default, and its **Shanks** buttons show
every shank but those last hidden on that probe. The shanks hidden are
remembered for each probe, by the probe file's name, across sessions (the
`HiddenShanks` [preference](#preferences)), apart from the Visualize tab's.

**Scaling and stepping.** The plot's x axis is recording time (s). Keep the
pointer over the plot (**?** lists these too). The keys and the wheel do
what they do on the [Visualize](#visualize) plot wherever both plots have
the action; PgDn / PgUp, N / P and Home / End step through the artifacts
here, through the recording there.

| Input | Does |
| --- | --- |
| wheel | zoom time about the pointer; past the signal shown, it reads more (below) |
| Ctrl+wheel (or Ctrl+Shift+wheel) | scale the voltage |
| Shift+wheel, Shift+↑ / Shift+↓ | scroll the lanes through the other channels (below) |
| drag, ← / → | pan time, through the whole recording (below; the arrows a quarter of the view); once the lanes were scrolled, a drag moves them too |
| Ctrl+← / Ctrl+→ | pan time by a whole view |
| Shift+← / Shift+→ | zoom time out / in |
| ↑ / ↓, + / − | scale the voltage up / down |
| PgDn or N, PgUp or P | next / previous artifact (with Shift, ten on); on a stretch, the next / previous stretch |
| End, Home | last / first artifact; on a stretch, the recording's end / start, as wide |
| A | auto scale: the voltage at the Scale fit again, the time zoom kept (from *Manual*, *Fit the artifact*) |
| S, **Shade artifacts** | shading on / off |
| I | **ICA** flips between *Original (no ICA)* and the ICA view shown before it |
| R, **Reset view** | show the whole window at the Scale fit, with the largest channels; after a pan, the artifact on its **Context** again (on a stretch, the stretch in view) |
| F, a click on a lane, **Spectrum...** | F opens the [spectrum window](SpectrumViewer.md) on the lane under the pointer; a click (without a drag) picks a lane's channel for it, marked by a faint blue band; the button opens it on the channel picked, else the top lane's. It follows this plot, and compares the signal before and after ICA |
| H, **Hide controls** / **Show controls** | fold the controls above the plot away, so that the plot takes their height, and bring them back |
| Ctrl+drag | move the artifact's onset or offset (below) |
| drag, click (with **Mark artifacts** on) | mark a manual period; remove the one clicked (below) |
| M, **Measure** | Measure on / off |
| drag, click (with **Measure** on) | select a stretch and score it; clear the selection (below) |
| Esc | turn **Mark artifacts** or **Measure** off (in the Manual periods window too) |
| right-click a lane | mark its channel bad or not (above) |
| click the strip under the plot, drag on it | show the detected artifact clicked, or the recording around that time; move the plot along the recording (*The whole recording*, above) |

The voltage scale carries over from one artifact to the next until **Reset
view** or a new **Scale**; with Manual the voltage keys change **Lanes**.
The time zoom is kept while the same artifact is
shown, and a long window is redrawn in finer detail as you zoom in.

**Zooming out past the signal shown** (the wheel, Shift+←) reads more of the
recording, so the plot is not limited to the **Context** around an artifact or
to the stretch **Go to (s)** read. The plot reads about twice the view you
zoomed out to, keeping what was shown, so the next few steps out need no read.
On an artifact, the artifact stays chosen: its dashed bounds, Ctrl+drag and
**Restore bounds** work as before. On a stretch, the stretch becomes the wider
one (PgDn / PgUp then page by its width). A new artifact, or a new
**Context**, starts again on its **Context**. The window stops at the
recording's start and end (for readers without random access, such as
Intan `.rhd` files, at the ends of the file holding it) and at the widest
window: as many seconds as 2^25 samples × channels make, at least 10 s (about
17 s of 64 channels at 30 kHz, 35 s of 32 channels). The plot keeps a few
copies of the window (the ICA view, the drawing), about 1.3 GB at the widest,
and a redraw (a voltage key, the shading) goes over all of it, so a wide window
redraws more slowly. **Reset view** shows all of the window read.

**Panning past the signal shown** (a drag, ← / →, Ctrl+← / Ctrl+→, the strip)
reads the next part of the recording, about twice the view, so the plot moves
through the recording as Visualize does, up to its start and end (for readers
without random access, the ends of the file holding it; PgDn / PgUp on a
stretch go on to the next file). The channels and the voltage scale stay as
they are; **A** fits the voltage to what is shown now. An artifact stays chosen
while you move away from it: PgDn / PgUp go to the next one, **Reset view**
goes back to it, and Ctrl+drag moves its bounds only while it is in view. A
stretch measured with **Measure** is cleared when the plot reads on. When you
cancel the ICA fit, the pans stay inside the signal shown, as each read would
start the fit again.

**Scrolling the lanes.** The plot starts with the channels the artifact is
largest on (**Channels**: how many). Shift+wheel or Shift+↑ / Shift+↓ goes from
there to neighboring channels, in the order of the lanes, among the shanks
shown; the line above the plot then says, for example, *lanes 9 to 16 of 64
channels*. **Reset view** or another artifact shows the largest channels again.

The y-axis label gives the lane spacing in µV and, with **Clip to lanes**
ticked, says when larger values are clipped. On other tabs the wheel and keys work
as before (on the Visualize tab, its own shortcuts).

**Moving a detected artifact's bounds.** Hold **Ctrl** with the pointer over
the plot: it turns into a left or right
resize arrow for the shown artifact's bound nearer to it (onset or offset),
and the plot's own drag-to-pan pauses. Drag with Ctrl held to move that bound.
The dashed line (and the shading) follow the pointer, on the sample grid and at
least a sample from the other bound. Letting go of the button records the new
bounds for the active dataset (`EphysDataset.setArtifactAdjustment`, saved in
its manifest as `artifact_adjustments`), and the plot redraws what a run would
remove with them. The title says *bounds moved by hand*, the count says how
many are moved, dotted gray lines mark where the detector put the bounds, and
time stays measured from the detected start. **Restore bounds** puts the
shown artifact back as detected. Moving is refused while a run is under way.

A moved artifact is found again by its detected bounds
(`EphysDataset.adjustArtifacts`). Every step that uses the automatic
detection takes it with the moved bounds: `artifactIntervals`, the
pipeline's cached detection (`EphysPipeline.artifactIntervalsFor`; no new
detection is needed) and the Visualize overlay. When other detection settings
no longer find the artifact, the adjustment is not applied. It stays in the
manifest and applies again if those settings come back. `toBin`'s own
detection (a direct call without `ArtifactIntervals`) applies them too.

**Marking manual periods.** Manual periods are marked on the same plot, from
a window of their own: press **Manual periods...** (left column, under
**Detect / Preview**; it says how many the active dataset has, e.g. *Manual
periods (3)...*). The window, titled `Manual periods: <Name>`, lists the
active dataset's periods under `Manual periods of <Name> (N, saved in its
manifest)`, in recording seconds: **Start (s)**, **End (s)**, **Duration
(s)**, and holds **Mark artifacts** and **Clear all**. It does not block the
app: keep it open beside the plot while you mark. With **Keep on top of the
app** ticked (the default) it stays in front of the app; untick it to let
the app cover it. The window follows the active dataset, opens where you
last left it, and remembers the box. Pressing **Manual periods...** while
it is open brings it to the front.

Turn on **Mark artifacts** in the window (amber while on, and the pointer
over the plot is a crosshair) and the left button marks: drag over the plot
to add the period dragged over (a purple band follows the pointer; it merges
with the periods it touches and is kept inside the window shown), or click a
purple period to remove it. A drag shorter than four pixels counts as a
click. The plot's own drag-to-pan pauses while marking is on; the wheel and
the arrows still move the view, and Ctrl+drag still moves a detected
artifact's bound. Mark on an artifact's window, or anywhere with **Go to
(s)**. The periods go to the dataset's manifest at once, and the window's
table, the count on **Manual periods...**, the plot and a Visualize plot of
the dataset follow; **Clear all** removes them all, after asking. Marking
needs a window drawn, and stops by itself when you leave the tab or the
dataset, when you close the Manual periods window, and with **Esc** (over
the plot or in the window). It is refused while a run is under way. Kept in
the manifest, the periods survive a rescan, a new config and a script that
runs the same recording. The Visualize tab's **Mark manual periods
(Artifacts tab)** opens this plot on the stretch it shows, and the Manual
periods window with **Mark artifacts** on.

**Measuring a stretch.** **Measure** (beside *Shade artifacts*, or **M** over
the plot; amber while on) turns the same drag into a selection: the stretch
dragged over is shaded **blue** and scored by every detection method at once
([`EphysDataset.measureArtifacts`](EphysDataset.md#artifact-detection-and-blanking)).
The **Selection** tab on the right comes to the front, its column shown if it
was hidden. It shows:

- a summary: the stretch's span, length and samples, the window it was
  measured against, and which methods would flag it;
- one row per method (*Running RMS* with its window, *MAD*, *Absolute*,
  *Common mode*) giving its peak statistic (robust SDs or µV), its threshold,
  the channels over it, and the share of the stretch it would flag
  (*Min channels* applied, no stitching or padding). Rows that would flag are
  shaded;
- one row per channel giving RMS z, MAD z, peak, RMS and peak-to-peak µV,
  sorted by the method chosen on the left. Any column sorts on a click, and
  that sort is kept for every selection and the next session; right-click →
  **Clear sort** returns to the method's order ([Sorted tables](#sorted-tables)).
  The channels over its threshold are shaded.

The baselines (median / MAD) are those of the whole window shown (detection
takes them over the whole recording), so measure on a window with enough clean
signal around the stretch (a wider **Context**, or **Go to (s)**). The method
chosen on the left is held to its **Threshold** (marked *(set)*), and the
others to their defaults. *Min channels*, the RMS window and the channels
excluded on the Probe tab come from the left too. Editing them re-scores the
selection. *Common mode* is scored on the signal as recorded, as its detector
reads it: with a common reference the window is read again unreferenced. With
**Detection** placed before a step that is on in the **Denoise order**, the
detection reads less than the plot shows, so the window is read again as the
detection reads it and scored instead; the summary names what it read. A
reader that cannot read a window leaves it out and the summary says so. A
click clears the selection, and another window (stepping, paging, a new
dataset) drops it. **Mark artifacts** and **Measure** are one drag in two
modes: turning one on turns the other off. Measuring writes nothing, so it
works during a run too.

### Local reference

With **Local reference first** ticked (`Reference.Local`), every step that
reads the recording first subtracts each dataset's local reference: for each
shank, one reference channel, as recorded, from every channel of the shank,
sample by sample (`EphysDataset.applyLocalReference`). The common reference
chosen below it, if any, is then taken over the locally referenced channels;
a channel in no group (a site that is not connected, a channel off the probe)
stays out of that average, though the common reference is still subtracted
from it. A new map saved while a preview is shown marks the preview out of
date, as a changed detection setting does.
The references are each dataset's own (`LocalReferenceMap`, saved in its
manifest), since a good reference site differs between recordings.

**Local reference...** opens a modal window on the active dataset's probe (its
own, a probe rule's or the default, as the steps use). The probe is drawn at
its true site positions, each physical shank as a body (named by its
`kcoords` group, as the analysis app's probe windows draw it; a site parked on
a group of its own stays on its shank):

- **Reference:** *One reference per shank* or *One reference for the whole
  probe*. It opens on the whole probe when one reference serves every shank.
- **Per shank:** click a site, and it becomes the reference of its own shank.
  To give other shanks that reference, click those shanks first (they are
  outlined; a second click drops one; **Unpick shanks** drops all), then the
  site. **Whole probe:** click a site, and it becomes the reference of every
  shank.
- Every site takes the color of its reference, and each reference site is
  drawn as a larger diamond in that color. A shank's body is tinted when one
  reference serves all of it. Sites without a reference are white.
- The table lists the shanks, their channels, their reference and where it
  sits (*on this shank*, *on shank 2*, *off the probe drawn*, or *on this
  shank: becomes zeros, left out*). Type a channel in **Reference** to set a
  shank's reference, also a channel off the probe, such as a separate
  reference wire on an amplifier channel. Clear it to leave the shank without
  one. **Clear all** empties the map.
- The line under the probe sums up the references. In red, it lists what a
  run would stop on (`EphysDataset.localReferenceProblems`): a shank of the
  probe without a reference (sites that are not connected need none), a
  reference that is excluded on the Probe tab or a bad channel, a map
  picked on another probe.
- **Save** keeps the map on the active dataset, in its manifest, with the
  probe it was picked on. **Save to N ticked datasets** keeps it on every
  dataset ticked in the Project table that the steps would use the same probe
  for (by file name). Each gets the map on its own channels, matched by
  hardware number (`EphysDataset.recordedProbe`): a recording with channels
  disabled at acquisition gets the channels it recorded, renumbered to its
  rows, and the ones it lacks are left out. A dataset on another probe, or
  one that did not record a reference channel, is skipped, and the status
  bar names it. **Save and use for new datasets** keeps it on the active
  dataset and as its probe's default ([A probe's default](#a-probes-default)).
  **Cancel** or closing the window keeps nothing.
- On a recording with channels disabled at acquisition, the window draws the
  sites it recorded; the others are left off, as on every step.

A reference on its own shank is all zeros after the subtraction, so every step
leaves it out: the common reference, artifact detection, the sorter's chanMap,
spike detection and the derived signals (`EphysDataset.localReferenceZeroed`,
counted as a bad channel). The other channels of the shank are kept.
The ICA fit leaves it out too, so with **ICA** before **Reference** in the
**Denoise order** (the default), ICA does not clean it, and what ICA removes from
the shank's other channels comes back, inverted, when the reference is
subtracted. When you use both, pick an order with **Reference** before **ICA**,
then press **Fit again** in the ICA components window and pick the components
again. For a dataset set up the other way, the plan (**Show plan**) says so in
the **Note** of the rows that take both, and MATLAB's Command Window shows a
warning during a run. Neither stops the run.
A map saved earlier that does not follow the shanks (from a script, say) is
shown as it is (*mixed* in the table) and kept until a shank is set again.

While **Local reference first** is ticked, the plan stops before any step on
a dataset whose map cannot be used: status `error: local reference`, with the
reason in the Note column. A run of a step on its own stops on the first read
in the same way. The Visualize tab's *As the pipeline* shows the map as it
stands and says in the status bar what a run would stop on. The derived
signals that take the reference (Signals tab) take the local one too: their
files say `local` or `local+car` (and so on). Kilosort4's own `do_CAR` is
turned off only for a common reference; with the local reference alone it
stays as set on the Sorting tab. See
[Local reference](EphysDataset.md#local-reference-a-channel-per-shank-or-probe).

#### A probe's default

When your recordings on one probe use the same reference sites, set them
once. Pick the references on one dataset and press **Save and use for new
datasets**: the map is saved on that dataset and kept in the config as the
default of its probe (`Reference.LocalDefaultProbes` and `LocalDefaultMaps`,
on the probe's channels; a probe keeps one default, matched by its file name),
and **Give new datasets their probe's default** is ticked
(`Reference.LocalAutoAssign`). Save the config to keep it. From then on every
dataset without a local reference of its own takes its probe's default, on its
own channels (matched by hardware number on a recording with channels disabled
at acquisition), and keeps it in its manifest:

- on **Scan**, after the probe rules; the status bar says how many took it,
  and names those that could not (a recording that did not record a reference
  channel of the default);
- when a run starts, once its checks pass, for the ticked datasets; the log
  says which (`[reference]` lines). The plan checks such a dataset with the
  map it would take.

A dataset's own map is never replaced: set one with **Save** to make an
exception. Until a dataset takes the default, the line under **Local
reference first** says that it will, and what the map is. Saving an empty map
(**Clear all**) with **Save and use for new datasets** removes the probe's
default. See [A probe's default local reference](EphysPipeline.md#a-probes-default-local-reference)
for scripts.

### ICA components

**ICA components...** opens a window on the active dataset, where you
decide which components to remove, while the Artifacts tab's plot shows what
they take out. The button is on only while **Enable ICA
denoising** is ticked and a dataset is active, and the ICA settings as shown in
the panel go onto the datasets first. The first time, the model is fitted on a sample of the recording
(short segments spread evenly over it, as stored), under a progress bar that
shows reading the sample, then the fit, each with its own bar and time left.
During the fit it says Picard's iteration (at most 500) and how far its
gradient is from where it stops (*ICA: fitting (picard), iteration 37 (at most
500), gradient 3.2e-05 (done below 1e-07)*); RICA shows only which of its fits
is running. This can take many minutes with many channels: fewer components
(untick *Automatic*) make it shorter. **Cancel** stops the fit at the next
Picard iteration (RICA: when its fit ends); nothing is kept, no window opens,
and the status line says so. A model already kept in `<Name>_ica.mat` is read
back instead. The window is titled *ICA
components: <dataset name>*.

<!-- wiki: ![The ICA components window: the table, one component's weights on the probe, its time course and spectrum](images/app-ica-components.png) -->

- **The table**, on the left, has one row per component: **Remove** (tick it
  to take the component out), **#** (its number in this model), **Shank**
  (only for a model fitted with *Each shank on its own*: the component's shank;
  NaN for the channels off the probe), **Main shank (%)** (only for a model
  fitted over all channels together, on a probe with two or more shanks: the
  shank carrying most of the component and that shank's share of its summed
  squared mixing weights, `2: 97`; `off` for the channels off the probe. A
  click on its header sorts by shank, the largest share first within each),
  **Variance
  (%)** (its share of the fit sample's variance), **Breadth** (how evenly it
  spreads over the channels: 1 when every channel carries it alike),
  **Kurtosis** (how spiky it is: 3 for noise), **Line ratio** (its power at the
  line frequency over the frequencies beside it: about 1 without line noise),
  **CAR corr.** (its correlation with the average of the channels),
  **Artifact ratio** (its energy in the manual artifact periods over their
  share of the recording), **Spike band (%)** (its share of the power
  between 300 Hz and 6 kHz on the fit sample; amber when the component looks
  like a neuron, see below; NaN for a model fitted before this measure,
  until **Fit again**) and **Suggested** (the rule or
  rules it meets, in amber). A click on a header sorts the table; a click on a
  row shows that component on the right and on the Artifacts plot. **R** ticks
  or unticks **Remove** on that row (with no row clicked yet, the window says
  to click one).
- **The line under the table** gives the number of components and of channels
  fitted (and the rank, when the channels hold fewer independent signals than
  there are channels; *each of 4 shank(s) on its own* for a model fitted by
  shank), how many are ticked and the share of the fit sample's
  variance they carry (the sum of each ticked component's share, which is exact
  only for components that are uncorrelated; with a **Distance taper**, the
  share the taper leaves, and the line names the taper; a new **Distance taper**
  set while the window is open applies at once), how the ticks came about (*not reviewed yet*, *set by
  hand*, *as the rules suggest*), which components the rules suggest and, when
  the ticks are not saved, *Not saved yet: press Save to keep this choice.* In
  red, it lists what keeps **Save** off: no component was found, or ticked
  numbers that this model does not have (press **Clear** or **Suggest**). In
  amber, under the line, a warning appears when a ticked component looks like a
  neuron rather than noise: on few channels (**Breadth** 0.25 or less, about a
  quarter of the channels or fewer) with at least half its power in the spike
  band. Those components' **Spike band (%)** cells are amber too. The warning
  reads *Component(s) 2, 5 look like a neuron rather than noise (on few
  channels, with most of their power in the spike band): removing them removes
  spikes. Check What ICA removes on the Artifacts plot before saving.* It is a
  warning only: **Save** stays on, and the suggestion rules are unchanged
  (`icaSpikeLike` gives the same list to a script;
  [ICA denoising](EphysDataset.md#ica-denoising)).
- **The selected component**, on the right: its weight on each channel, drawn
  on the probe at the true site positions (blue negative, white zero, red
  positive; by channel number when the dataset has no probe), its time course
  over the stretch the Artifacts plot shows (as stored) and its power
  spectrum. Step, page or **Go to** on the Artifacts plot to move the stretch.
  A list above the time course picks what that panel shows: *Time course over
  the stretch shown* (as above) or *Average around artifact onsets*. The
  second draws the picked component's average from 50 ms before to 100 ms
  after the start of each artifact period (the detected artifacts of the last
  **Detect / Preview** and the manual periods; up to 50 of them, spread
  through the list), with its standard error as a band and a dashed line at the
  onset. Its title is *Component 3: average around 12 artifact onset(s)*, or
  *... around 50 of 213 artifact onsets*. A component that jumps at the onset
  carries the artifacts; a flat one does not. With **Detection** before
  **ICA** in the **Denoise order**, ICA reads the periods filled, so the time
  course and the average are flat inside them: what ICA takes out there is
  nothing, and the artifacts are left to the run's own erasure. With no periods yet the panel
  says *No artifact periods yet: press Detect / Preview on the Artifacts tab,
  or mark manual periods there.* The power spectrum keeps showing the
  stretch's.
  The spectrum's title gives the share of the component's power in the spike
  band, e.g. *Component 3: power spectrum (38% of its power at 300-6000 Hz)*. A
  component with much of its power there and weights on few channels may be a
  neuron rather than noise.
  The time course is filtered as the Artifacts plot is (its **Filter**: *As
  detected*, *As the ICA fit* or *Custom*), and its title names the filter
  (*Component 3: time course, low-passed at 300 Hz*). With a filter, the
  spectrum draws the filtered component over the unfiltered one (light gray,
  with a legend), and the spike band share in its title stays the unfiltered
  one's (*... of its unfiltered power at 300-6000 Hz*): it describes the
  component, not the display. The average around artifact onsets is not
  filtered.
- **The list above the probe picture** picks what the picture shows:
  *Weights of the selected component* (as above) or *Variance removed per
  channel (ticked)*. The second colors each channel by the share of its
  variance (on the fit sample) that the ticked components remove together:
  white 0% to red 100%, updated as you tick. Without a probe it is a stem plot
  by channel. Its title names the largest share and the channel, and the
  **Distance taper** when there is one (each share is then what the taper
  leaves of it). The weights' title names the component's shank for a model
  fitted by shank. A model
  fitted before this version may not hold the shares; the window then says to
  press **Fit again**. An even pale tint means shared noise is being removed;
  a few strongly red channels mean the ticked set takes most of those
  channels' signal, so check them before saving.
- **The Artifacts plot** follows the window. If the plot is empty when the
  window opens (no **Detect / Preview**, no **Go to**), it shows 2 s from the
  middle of the recording, as **Go to** would. Every tick, **Suggest**,
  **Clear** and **Fit again** redraws it at once, saved or not, with the
  zoom kept; once the window closes it goes back to the dataset's saved
  choice. **ICA** above the plot picks what it draws: *Original (no ICA)*,
  *ICA removed* (the ticked components taken out), *ICA removed + original*
  (the original under it in light blue) or *What ICA removes* (the ticked
  components' own contribution, as traces). **Heatmap** (next to it) colors
  the channels by time: *Selected component* shows what the component picked
  in the window contributes to each channel (no heatmap, and a subtitle that
  says to pick one, while none is picked), and *What ICA removes* what the
  ticked components take out together, so you can see whether it is broad or
  on a few channels (*ICA and the heatmap*, under the Artifacts tab's viewer). With **Follow component** ticked,
  the lanes are the channels that carry most of the selected component
  (**Channels**: how many; on the shanks shown); unticked, they stay the
  ones the artifact is largest on. The strip under the plot draws where the
  ticked components are active (dark red) and the picked one (teal), the
  microvolts at full height in its caption (*Where ICA is active*, under the
  Artifacts tab's viewer), and **Go to peak** (below) goes to where the picked
  one is largest. The plot is filtered as the preview
  detected, after the components are taken out and the reference subtracted,
  as every step reads it. The subtitle
  says which components are out, and *(ticked, not saved)* while they are
  the window's; with none ticked, *no ICA component ticked*, and once a
  choice of none is saved, *no ICA component removed*. **ICA** is on
  whenever the dataset has a model and ICA is enabled, so you can also
  compare with and without ICA with the window closed. When the window is
  closed by the app rather than by you (another dataset picked, a config
  loaded, **ICA components...** pressed again, or **Fit ticked**, **Detect /
  Preview**, the Visualize tab or the Spikes tab's **Preview** fitting the
  model again), its unsaved ticks are dropped and the plot goes back to the
  saved choice too. When a fit closes it, the status line says so (nothing
  saved); it says nothing of a window you had already closed yourself
  (**Save** or **Cancel**).
- **The window stays in front of the app**, but does not block it: you can
  zoom, pan, step and page the Artifacts plot with the usual keys and the
  mouse while the window is open (click the plot first, so the app has the
  keyboard), and the window stays visible. Move it off the plot (and resize
  it): the next one opens where you left it. A message the app shows while
  the window is over it can be hidden behind it; move the window to see it.

**How to judge a component.** These are guides, not rules; look at the
recording before and after.

- Weights spread broadly over the probe, with a high **CAR corr.**, suggest
  noise that every channel shares: movement, or the reference electrode's own
  signal.
- A strong **Line ratio**, with a spectrum peaked at the mains frequency
  (60 Hz, or 50 Hz; and its multiples), suggests mains pickup.
- Weights concentrated on a few neighboring sites are more likely neural.
- Removing a component removes its share of every channel's signal, spikes
  included. If the plot with the component removed loses spikes you want,
  untick it.

| Button | What it does |
| --- | --- |
| **Suggest** | ticks the components the suggestion rules pick (the **Suggested** column), in place of the ticks there are. Off while there are no rules to apply |
| **Clear** | unticks every component: remove nothing |
| **Fit again** | fits the model again, from the same evenly spaced stretches of the recording. With the same settings, channels and recording files it gives the same model, and the ticks are kept (*Fitted again: the same settings, channels and recording give the same model, so the ticks are kept.*). If the ICA settings, the channels fitted or the recording changed, it gives a new model, which replaces this one at once, **even if you then press Cancel**; the ticks are cleared, since component numbers do not carry over to a new model, and a choice saved on the old model no longer applies. With the components picked *Automatically (suggestion rules)* and none chosen by hand, the new model comes with new suggestions: the window ticks them, since every step removes them, **even if you then press Cancel**, until you save another choice (*The components ticked now are the choice the dataset holds for this model...*). While it works, a progress dialog says *Fitting the components again on the recording's evenly spaced fit stretches...*, then shows the fit as above; its **Cancel** stops the fit and keeps the model shown (*Fit again was canceled, so the model shown is kept.*). Closing the window during the fit (or the app closing it: another dataset picked, a config loaded) stops the fit the same way, and nothing is kept |
| **Go to peak** | on while a component is picked: the Artifacts plot shows the stretch of the recording where that component is largest (as wide as the stretch shown, or 2 s), so you can see what it takes out at its most. It uses the activity read for the strip under the plot; until that is read, the window says so (*Go to peak: the components' activity over the recording is still being read (40%): try again when the strip under the Artifacts plot shows its lines*). It works while the Artifacts tab is showing |
| **Spectrum...** | the [spectrum window](SpectrumViewer.md) on the channel that carries most of the selected component, before and after the ticked components are taken out, over the stretch the Artifacts plot shows and under its **Filter** (*Raw recording* for the whole band). It follows the ticks |
| **Cancel** | closes the window and saves nothing (so does closing it) |
| **Save** | keeps the ticked components as this dataset's choice, in its manifest, as reviewed (*by hand*, also when they came from **Suggest**), with the model they were chosen on, and closes. Every step then removes them. Saving none is a choice too: the dataset counts as reviewed, with nothing removed. It is off while a problem is listed in red. The status bar says *<name>: ICA component(s) 1, 4 removed (saved).* Save and **Fit again** are refused while a run is under way. Save is also refused, in red beside the buttons, when the dataset's model was fitted again since the window opened (*... was fitted again since this window opened, so these component numbers belong to a model it no longer has.*): close the window and press **ICA components...** again |

A dataset's choice belongs to the model it was made on. A model fitted again
with other settings (the method, the number of components, the fit settings),
other channels (bad channels settled since) or a changed recording voids it. If
the window opens on a dataset whose earlier choice was voided, a red note beside
the buttons and the status bar say so (*The components chosen before (...)
belonged to another model; ... so that choice is void (saved so)*), and either
*pick them again* or, when the rules suggested again, *check them and Save*.
With *By hand* the dataset is then not reviewed. With *Automatically* a voided
suggestion is suggested again, but a voided choice made by hand is never
replaced by a suggestion: nothing is removed, and a run stops (`error: ICA`)
until you review it. Each dataset has its own components, so
open the window for each one, or use *Automatically* above. See
[ICA denoising](EphysDataset.md#ica-denoising) for the measures and the
suggestion rules.

### In a run

While **Enable automatic detection** is ticked, the pipeline's `artifacts`
step runs the detector over each ticked dataset's whole recording and, with
**Cache intervals**, keeps what it found in
`<output folder>/<Name>_artifacts.json`. Later steps and runs reuse that
detection while what decides it is unchanged: the detection settings, the
common reference, the excluded channels and the recording's files. Otherwise
they detect again. The manual periods and the bounds moved by hand are
applied each time the periods are used, so marking a period or moving a bound
needs no new detection ([artifact cache](EphysPipeline.md#run)). The step
runs its chunks on the process pool when the Run tab's **Parallel** box is
ticked; the periods are the same either way.

Each step that reads the recording then takes the manual periods, plus the
automatic ones when its box above (*Erase in sorting*, *Apply in spike
detection*, *Erase in the signals*) is ticked:

- **Sorting** erases them in the `.bin`, as **Erase with** says. Periods
  that cover more than half of the recording refuse the dataset, because
  Kilosort4 would find no spikes. The detection runs in MATLAB before
  Kilosort4 starts, even for a background run, unless the `artifacts` step
  or the cache has it already. With the `artifacts` step in the Run and
  background sorting, the two go dataset by dataset: each dataset's sort
  starts as soon as its artifacts are found, while the next datasets' are
  found. With **Parallel** ticked too, each dataset's `.bin` is written on a
  worker of the process pool, so the next dataset's artifacts are found
  while it is written
  ([With the artifacts step](EphysPipeline.md#with-the-artifacts-step)).
- **Signals** draws a straight line across each before LFP / MUA / SPIKE / CSD are
  derived, and records them in every file, while the Signals tab's *Erase the
  artifact periods first* is ticked ([Signals](#signals)). The analysis and
  the EphysDatasetBrowser (its **Artifacts** selection) then leave out the epochs
  that touch one.
- **Spikes** rejects the events inside them, or erases them before
  detection, as the Spikes tab's *Artifact periods* says; with *Ignore them*
  it detects as though there were none ([Spikes](#spikes)).

The [Diagram](#diagram) tab draws this path: the detector's stages, the
automatic and manual periods, and the steps they reach (orange). A click on
one of those boxes there opens its setting here.

**With ICA denoising on.** Every step that reads a recording takes the
dataset's chosen components out of it at ICA's place in the **Denoise order**
(by default after the line noise and before the references), so the
artifact detection, the sorting `.bin` (Kilosort4's own `do_CAR` is decided by the common reference
alone, as without ICA), spike detection and the
signals ticked for it work on the denoised recording. The model is fitted by
the first step that reads the dataset, and the fit shows as that step's
progress; the log says `[ica] <Name>: ICA model over N channel(s), K
component(s) (...)` and `[ica] <Name>: removes component(s) 1,4 (chosen by
hand)`. With *By hand*, a dataset must be reviewed first: until its components
are saved, the plan says **`error: ICA`** on the rows of the steps that read
the recording, with the reason in the Note column, and a run (a rehearsal
too) does not start. It also appears for a choice a refit voided, and, with
*Automatically*, for a voided choice made by hand, which no suggestion
replaces. Open **ICA components...** for that dataset and save its components;
with *Automatically*, a dataset never reviewed needs nothing. With *Automatically*, the suggestion rules decide for a
dataset never reviewed, on its first read. The files a step wrote before ICA was on,
or with other components, are listed as stale by the plan and kept unless
**Overwrite** is ticked. Turning ICA on does this even when no component ends
up removed, and so do changing its fit settings or a dataset's components;
the suggestion rules and the line frequency do not. The detection's cache is made again too
([details](EphysPipeline.md#ica-denoising)).

### Artifacts from a script

```matlab
ds = EphysDataset("D:\EPHYS\SUBJ-ID-1255\SUBJ-ID-1255_260908_103949");
cfg = ds.ArtifactConfig;  cfg.Enabled = true;  cfg.Method = "rms";  cfg.Threshold = 9;
ds.ArtifactConfig = cfg;
S  = ds.analyzeArtifacts();          % the preview: per-channel counts, share of the recording; writes nothing
ds.addArtifact(120.5, 121.2);        % a manual period, in seconds
ds.writeManifest();                  % save it in the manifest
iv = ds.artifactIntervals();         % [k x 2] seconds: manual + automatic, merged
```

`ds.ArtifactConfig.Reference` (`"none"`, `"car"`, `"cmr"`) sets the common
reference. ICA denoising is `ds.ArtifactConfig.ICA`; the components you picked
are the dataset's `ICARemove`, kept in its manifest:

```matlab
cfg = ds.ArtifactConfig;  cfg.ICA.Enabled = true;  ds.ArtifactConfig = cfg;
st = ds.prepareICA();                 % the model, fitted once and kept in <Name>_ica.mat (it can take minutes)
ds.ICARemove = [1 4];                 % the components to remove, numbered as in the window
ds.ICARemoveSource = "manual";        % reviewed
ds.ICAModelKey = st.key;              % the model they were chosen on
ds.writeManifest();                   % reads now take them out, before any reference
```

For a whole project, [ICA denoising](EphysPipeline.md#ica-denoising) sets it up
in the config. See
[Artifact detection and blanking](EphysDataset.md#artifact-detection-and-blanking)
and [Common reference](EphysDataset.md#common-reference-car--cmr).

<!-- wiki: More in [Working with datasets](Working-with-Datasets#artifacts) and [API: EphysDataset](API-EphysDataset). -->

## Sorting

Kilosort4, or a SpikeInterface sorter, optional (`Sorting.Enabled`). The
step writes `<Name>.bin` with the artifact periods erased (noise by default,
see the Artifacts tab) and runs `run_ks4.py` on it, or, with a
[SpikeInterface sorter](#spikeinterface-sorters) chosen in **Sorter**,
`run_si.py`. See [Running Kilosort4](EphysDataset.md#running-kilosort4) and
[Running a SpikeInterface sorter](EphysDataset.md#running-a-spikeinterface-sorter).
The tab also associates each dataset with its sorted output and opens it in
phy. Sorting runs in a Python environment of its own
([installation](../pipeline/INSTALL.md)); everything else in the pipeline
works without it.

<!-- wiki: ![The Sorting tab](images/app-sorting-tab.png) -->

### What a sorting run does

For each ticked dataset, the Sorting step:

1. works out the artifact periods to erase: the manual periods always, the
   automatic ones when they are on (Artifacts tab). Periods that cover more
   than half of the recording refuse the dataset, because Kilosort4 would
   find no spikes in it and fail;
2. writes the recording to `<output folder>/<Name>.bin` (with its `.json`
   sidecar), or to `<Bin folder>/<Name>.bin` when the **Bin folder** is set,
   with those periods erased, band-pass filtered while **Write the .bin
   filtered** is ticked (the default) and, when the Artifacts tab sets one,
   the common reference subtracted (Kilosort4's own `do_CAR` is then off);
3. writes `settings.json` and a copy of `run_ks4.py` into
   `<output folder>/kilosort4/`, with the probe map Kilosort4 sorts with: a
   copy without the excluded channels' sites (`<probe>_excluded.json`) or with
   the shanks moved apart (`<probe>_spaced.json`, see `shank_spacing` below)
   when needed;
4. starts Python, `"<Python exe>" run_ks4.py settings.json`, or through
   `conda run -n <env>` when **Conda env** is set, in the background or
   blocking (**Execution**).

Kilosort4 writes its phy-format output into `kilosort4/`. Every run writes
`ks4_run.log` and, when it finishes, `ks4_status.json` (`done` or `error`).
A dataset needs a probe (its own, a rule's or the default) and a Python
executable to be sorted.

### Settings

| Control | Maps to |
| --- | --- |
| Enable the Sorting step, Skip datasets already sorted (on by default: a re-sort takes hours and sets the earlier sort's curation aside) | `Sorting.Enabled`, `SkipExisting` |
| Sorter, **Find SpikeInterface sorters** | `Sorting.Sorter`: Kilosort4 (`"kilosort4"`, the default), or a SpikeInterface sorter the button found in the Python env ([SpikeInterface sorters](#spikeinterface-sorters)) |
| Python exe (+ Browse), Conda env | `Sorting.PythonExe`, `CondaEnv` (optional: when set, commands run as `conda run -n <env> "<Python exe>" ...`). A new config starts with the Python exe last set in the app (the `PythonExe` preference), else the `kilosort` conda env's `python.exe` found under `CONDA_EXE` or a `miniconda3`, `anaconda3`, `miniforge3` or `mambaforge` folder in `%LOCALAPPDATA%`, `%USERPROFILE%`, `%ProgramData%` or `C:\` |
| Execution (background / blocking), Dry run | `Sorting.Execution`, `DryRun`. How many background runs go at once is set on the [Run](#run) tab |
| Bin folder (+ Browse) | `Sorting.BinDir`: the folder the sorting `.bin` and its `.json` sidecar are written to, as `<Bin folder>/<Name>.bin`. The `.bin` is as large as the recording, so this keeps it out of the per-dataset output folders you copy. Blank (the default) = the dataset's output folder, `<output root>/<Name>`. Only the `.bin` moves: the `kilosort4` folder and every other output stay under the output root. Kilosort4 is given the `.bin`'s full path. Two recordings with the same name would write the same `.bin`, so the plan refuses the second (`error: .bin shared with <key>`) |
| Write the .bin filtered (for Kilosort4 and phy), High-pass (Hz), Low-pass (Hz) | `Sorting.BinFilter` (on by default), `BinHighpassHz` (300 Hz by default, Kilosort4's own `highpass_cutoff`), `BinLowpassHz` (6000 Hz by default, below half the sample rate; 0 = none, a high-pass only): the `.bin` is written band-pass filtered (a zero-phase 4th-order Butterworth, each chunk filtered with its neighbors in view, so no chunk boundary leaves a transient). The cut-offs can be edited only while the box is ticked. phy reads the `.bin`, so its trace and waveform views show the spike band the sorter sorted rather than the broadband signal. The sorter still filters as it always does, which changes little. The `.bin`'s sidecar records the filter (`filter`). Off: the `.bin` is the broadband recording. Changing either writes the `.bin` again at the next sort, and a sort made with the filter off reads as stale while it is on |
| note about artifact periods | read-only: the periods set on the Artifacts tab are erased in the `.bin` Kilosort4 sorts |
| Kilosort4 parameters (five groups, from `EphysPipelineConfig.kilosortParamSpec`), Extra settings (JSON), Kilosort4 parameter docs link | `Sorting.KS4`, `KS4ExtraJSON` ([Kilosort4 parameters](#kilosort4-parameters)) |
| **Optimize for probe** | loads the Kilosort4 parameters saved for the active dataset's probe (else the probe a probe rule gives it, else the default probe) from `<probe>.ks4.json` next to the probe map; without that file, offers to generate it from the current parameters or from the probe layout ([details](#optimize-for-probe)) |
| **Reset to defaults** | every `Sorting.KS4` parameter back to its `kilosortParamSpec` default and `KS4ExtraJSON` cleared; the Python and execution settings stay |
| a SpikeInterface sorter's parameters (JSON), their descriptions, **Reset to defaults**, SpikeInterface sorter docs link | in place of the Kilosort4 parameters when a SpikeInterface sorter is chosen: `Sorting.SIParams.<sorter>` ([SpikeInterface sorters](#spikeinterface-sorters)) |
| a Kilosort4 parameter's name (a link) | opens a window of that parameter's definition, function, impact, tuning and defaults ([Parameter details](#parameter-details)) |
| **Sorted output** panel: Dataset, label, **Use folder...**, **Use auto**, **Open in phy** | the active dataset's sorted-output association ([Sorted output](#sorted-output)) |
| **Run this step** (the last row of the right side, under the log, where every step tab has it) | `EphysPipeline.runSorting` over the selected datasets |
| progress label + **<sorter> log** (named for the selected sorter) | background runs (`ks4_run.log` or `si_run.log` tail, `ks4_status.json` or `si_status.json`), see [Watching background runs](#watching-background-runs) |

### SpikeInterface sorters

**Sorter** picks what sorts: Kilosort4, run as it always is (the rest of
this section's Kilosort4 controls), or a sorter that
[SpikeInterface](https://spikeinterface.readthedocs.io) runs. **Find
SpikeInterface sorters** asks the Python exe (and Conda env) which sorters
its SpikeInterface has installed (`EphysDataset.spikeInterfaceSorters`): the
ones that need nothing else, such as `spykingcircus2`, `tridesclous2`,
`lupin` and `simple`, and any other whose package is installed there
(`pip install mountainsort5`, ...). The list is kept in the preference
`SISorters`, so it is there when the app next opens. SpikeInterface's own
`kilosort4` is left out: Kilosort4 runs natively.

With a SpikeInterface sorter chosen, its parameters take the Kilosort4
parameters' place on the tab: a JSON text on the left, seeded with
SpikeInterface's defaults for that sorter, and each parameter's default and
description on the right. What you edit is saved per sorter in
`Sorting.SIParams.<sorter>` (the defaults, or `{}`, are saved as `""`), and
goes over SpikeInterface's defaults when the sorter runs (nested objects key
by key); a name the sorter does not have is dropped, and the run's log says
so. **Reset to defaults** puts the defaults back. Switching the sorter keeps
each sorter's parameters, and Kilosort4's settings stay as they were.

The run (`EphysDataset.runSpikeInterface`, `run_si.py`):

1. the same `.bin` Kilosort4 would sort: the artifact periods erased and the
   common reference applied once. When the `.bin` carries the common
   reference (CAR or CMR), the sorter's own is kept out: SpikeInterface's internal sorters
   (`spykingcircus2`, `tridesclous2`, `lupin`) subtract a median reference on
   32 channels or more, which is skipped, and a `do_CAR` / `car` parameter is
   set false, as Kilosort4's `do_CAR` is. The sorter's other preprocessing
   (filtering, whitening, drift correction) is its own;
2. the probe map attached (its `kcoords` are the channel groups), the
   excluded channels' sites left out;
3. templates, amplitudes, spike positions and quality metrics computed on a
   300 Hz high-pass of the `.bin`;
4. each unit labeled `good` or `mua` by the good-unit criteria
   (`Sorting.Quality`, set on the [Review](#review) tab), with
   SpikeInterface's quality metrics and `unitQualityPass`'s rules: these
   sorters give no labels of their own. phy or the Review tab can change
   them as for Kilosort4;
5. phy files written to `<output folder>/si_<sorter>/`, in the layout
   Kilosort4 leaves, so **Open in phy**, the Review tab, the QC report, the
   exports and the analysis read them as they read a Kilosort4 sort.

The sorted output the other tabs read follows the sorter: the
`si_<sorter>` folder when a SpikeInterface sorter is chosen, `kilosort4`
for Kilosort4 (a folder picked with **Use folder...** still wins). Runs of
both kinds share the background slots (**Runs at once** on the Run tab); the
GPUs listed there are Kilosort4's. A dataset with a run of either kind
queued or going is not sorted again, since both sort its `.bin`.
SpikeInterface needs its own install in the Python env (it is in the
`kilosort` env of [INSTALL.md](../pipeline/INSTALL.md)).

### Kilosort4 parameters

The parameters are grouped as in Kilosort4's documentation: **Data**,
**Preprocessing**, **Drift correction**, **Spike detection** and
**Clustering & postproc**. Their defaults are a new config's
([All Kilosort4 parameters](#all-kilosort4-parameters)). The control kinds:
int / float / bool fields are sent as typed; a `nullable` field left blank is
left out, so Kilosort4 uses its own default; a `floatinf` field left blank or
`inf` is left out too (Kilosort4's "off"); a `vector` field takes comma- or
space-separated numbers. A field that does not parse keeps the last good
values in the working config, and the status bar says why
([The config model](#the-config-model)).

**Extra settings (JSON)** takes any other Kilosort4 setting as a JSON
object, e.g. `{"save_preprocessed_copy": false}`. It is merged last and
overrides the fields. `run_ks4.py` drops, and logs, any setting Kilosort4 does
not accept. One entry is not a Kilosort4 setting: `shank_spacing` (µm, 0 =
off) moves the shanks apart in the probe Kilosort4 sorts with, and only there.
For choosing `whitening_range` and `shank_spacing`, see the
[Kilosort4 notes](kilosort4-notes.md#shank_spacing).

#### Parameter details

Each Kilosort4 parameter's name is a link. Clicking it opens a modal
window (**Close** or **Esc** closes it) with the parameter's

- **Definition**: what it is, in which units;
- **Function**: what Kilosort4 does with it;
- **Impact**: what raising or lowering it changes in the sort;
- **Tuning**: when and how to change it, and whether
  [Optimize for probe](#optimize-for-probe) sets it;
- **Default**: this pipeline's (a new config's) and Kilosort4 4.1.7's own.
  Besides `n_chan_bin` and `fs` (filled in from the recording here), they
  differ for `batch_size`, `nblocks`, `Th_universal`, `nearest_templates`,
  `min_template_size` and `x_centers`.

The text was checked against the installed Kilosort4 4.1.7 (its
`parameters.py` and the code that reads each setting) and lives in the app's
private `ks4ParamHelp.m`.

### Optimize for probe

Each probe map keeps its Kilosort4 parameters in a parameter file next to it:
`<probe>.ks4.json` for `<probe>.json`
([format](file-formats.md#kilosort4-probe-parameters-probeks4json)).
**Optimize for probe** loads that file with `EphysPipelineConfig.ks4ForProbe`.
The probe is the active dataset's. When that dataset has no probe, or no
project is scanned, it is the config's default probe. The parameters the file
lists are set; every other parameter and the extra settings JSON are left
alone. The dialog lists what changed, with the file's reasons, and warns when
the extra settings JSON sets a loaded parameter (the JSON overrides it). The
log lists every value.

When the probe has no parameter file, an alert says so and offers to generate
`<probe>.ks4.json` with the probe-dependent parameters
(`EphysPipelineConfig.KS4ProbeParams`: `nblocks`, `dmin`, `dminx`,
`nearest_chans`, `nearest_templates`, `min_template_size`, `x_centers`). The
alert lists both sets of values:

| Button | Writes | Then |
| --- | --- | --- |
| **From current parameters** (default) | the Sorting tab's current values | nothing else changes |
| **From probe layout** | the defaults `EphysPipelineConfig.ks4ProbeDefaults` derives from the layout, with their reasons (the button is missing when the probe map has no usable `xc` / `yc`) | the file is loaded, as above |
| **Cancel** | nothing | nothing |

From then on the button loads that file. To change the values, edit the file;
it can also list any other Kilosort4 parameter. The Probe tab's **Probe info**
says whether the selected probe has a parameter file.

The probes in [`pipeline/probes`](../pipeline/probes/README.md) come with parameter
files holding good defaults, derived from each layout by
`EphysPipelineConfig.ks4ProbeDefaults`. The rules follow Kilosort4's
[parameter guide](https://kilosort.readthedocs.io/en/latest/parameters.html),
and each file's `reasons` says why a value was chosen. To derive defaults for
another probe map `pf`:

```matlab
[v, r] = EphysPipelineConfig.ks4ProbeDefaults(pf);
EphysPipelineConfig.writeKS4Params(pf, v, Description=r.Summary, Reasons=r.Reasons);
```

Shanks are the probe's `kcoords` groups, because Kilosort4 places templates
per `kcoords` value. Every rule starts from the `kilosortParamSpec` default, so
the values depend only on the probe.

| Parameter | Rule |
| --- | --- |
| `nblocks` | `0` (no drift correction) with 64 sites or fewer, or rows 50 µm or more apart; `5` for a single shank spanning 2 mm or more (Neuropixels-like); otherwise `1` (rigid) |
| `dmin` | median spacing of the contact rows within a shank; blank (Kilosort's own estimate) when no shank has two rows |
| `dminx` | median lateral distance to the nearest contact in the same row, when at least half the contacts have one nearby; otherwise to the nearest contact in another column. Single-column shanks keep the default, which has no effect there |
| `nearest_chans` | the default, at most the number of sites |
| `nearest_templates` | the default, at most the number of sites when there are 64 or fewer |
| `min_template_size` | half the median distance to the nearest contact, never below the default |
| `x_centers` | one per shank, or one per 200 µm of a wider shank (2-D arrays) |

`ks4ProbeDefaults` also notes when groups of columns 100 µm or more apart share
one `kcoords` value, which suggests a multi-shank map without per-shank
`kcoords`.

### Sorted output

The **Sorted output** panel shows and changes which sorted-output folder
belongs to the active dataset (`SortingDir`, manifest `sorting`). The Export
step, the Review tab, phy and the analysis read the units from there.

| Control | Effect |
| --- | --- |
| Dataset + label | the active dataset, its association (`auto` or `manual`) and folder, its cluster count, and whether it is phy-curated (`cluster_group.tsv`) or not (`cluster_KSLabel.tsv`) |
| phy lamp + line, **Refresh** (the circling arrows at its end) | what phy did in that folder ([What phy changed](#what-phy-changed)). **Refresh** reads the folder again, for instance after you save in phy |
| **Use folder...** | pick any folder holding sorted (phy) output (`params.py`), or a folder whose `kilosort4` subfolder holds it. Saved as `manual`, and kept while that folder is not there (a disk not connected): the steps then report it missing, and no other sort stands in for it. The [Review](#review) tab's **Use this sort** does the same for the sort it shows |
| **Use auto** | back to automatic: `kilosort4/` in the dataset's output folder, where the step writes |
| **Open in phy** | opens the associated output in phy with the **Phy command** (set on the [Review](#review) tab). Once the sort is curated in phy (the green state of [What phy changed](#what-phy-changed)) the button is green and reads **Open in phy (curated)**, with the save time in its tooltip |

### Watching background runs

Each background run is handed to a MATLAB `timer` (every 3 s) as soon as it
starts: it appends new lines of `ks4_run.log` (`si_run.log`) to the **<sorter> log**, logs
`[done]` / `[error]` when `ks4_status.json` appears (a run whose
process exits without a status file is an error: it leaves `ks4_exit.txt`,
so a missing Python or conda env never looks like a run still going),
rewrites the dataset's manifest, refreshes the Project table rows of the
datasets whose run started or ended (only those) and restates the run's row
on the Run tab. An error in the monitor is logged as
`[error]`, and the monitor restarts itself. The progress label reads *Background
Kilosort4: F of T finished (R running, W waiting to start)*, where *waiting*
counts the datasets the run has not started yet for want of a free slot. How
many runs go at once, the GPUs they share and whether waiting runs are queued
are set on the [Run](#run) tab. The
timer stops when every tracked run has finished and none is waiting. The status
bar then says how many runs are complete or, when any failed (a queued run that
did not start included) or was stopped, how many were done, failed and stopped;
the Run tab's results and the log say why. A re-sort
moves the earlier sort's curation aside first
(`previous_<yyyyMMdd_HHmmss>` in the results folder, see
[launchSorting](EphysDataset.md#result--launchsortingresult-wait-device)), and
its result row and log line say where it went. A dataset with a Kilosort4 run
queued or still going is skipped (`skip: Kilosort4 queued` /
`skip: Kilosort4 running` in the plan) and never queued twice.

Closing the app stops the timer but not the Python processes already
running: the next launch follows those runs again, and their
`ks4_status.json` and `ks4_run.log` say how they ended. Queued runs that have
not started can be kept for the next launch or dropped (the app asks first;
see [Run](#run)). The Run tab's **Stop runs...** ends runs that are going.

A background run cannot feed the Export step's units in the same run: the
units do not exist yet when the step starts, and **Validate config** reports
it as an error. Use **Blocking (wait)** for an all-in-one run, or sort first
and export later.

### Dry runs and checking the environment

With **Dry run** ticked, the step writes `settings.json` and `run_ks4.py`
into `kilosort4/dryrun/` and stops: no `.bin` is written and Python is not
started. Check the settings, the probe and the paths there. The files of a
run already in `kilosort4/`, the record of how its results were made, are not
touched.

### Curating in phy

1. **Open in phy** (here or on the Review tab), or **phy** (in the Project
   tab's **Tools** panel, or on the Visualize tab).
2. Label clusters `good`, `mua` or `noise` in phy and save. phy writes
   `cluster_group.tsv`, whose labels win over Kilosort4's `cluster_KSLabel.tsv`
   wherever units are read. A note per unit is a cluster label named `notes`
   (`cluster_notes.tsv`), which the [Review](#review) tab edits too.
3. Run **Export** again with **Overwrite** so the NWB file carries the curated
   labels. The Review tab and the analysis read them from the sort folder.

### What phy changed

The phy line of the **Sorted output** panel reads the dataset's sort folder
([EphysDataset.phyStatus](EphysDataset.md#other-helpers)). Its lamp shows
one of these states:

| Lamp | Line | Read from |
| --- | --- | --- |
| gray | *Not opened in phy.* | no `phy.log` or `.phy/` cache in the folder |
| amber | *Opened in phy, nothing saved* | `phy.log` or `.phy/`, but no file that phy saved |
| amber | *Saved in phy … with no change* | phy saved, but no cluster is labeled and none was merged or split |
| green | *Modified in phy (saved …)*: the labels set in phy (`12 good, 30 mua, 5 noise`), clusters from merges / splits, clusters now | `cluster_info.tsv`, which phy writes on every save and no sorter writes, or phy's `cluster_group.tsv` (header `group`) |

The save time is when `cluster_info.tsv` was last modified, so a copy that
keeps file times (robocopy, the Copy tab) still shows it. phy numbers each
cluster it makes by merging or splitting from the largest id on. The count of
those clusters is therefore the ids in `cluster_info.tsv` beyond the sorter's
(the rows of `templates.npy`). The Project table's **Sorting** column reads
`phy: <n> good units` for the same green state.

### Things to know

- **Channel mapping.** The probe's `chanMap` values are `.bin` rows
  (positions). For a full recording they equal the hardware channel numbers.
  When channels were disabled at acquisition, the sites are matched to the
  recorded channels by hardware number and the sites not recorded are left
  out, as excluded channels are: for sorting, the Artifacts tab, the Local
  reference window and the analysis
  ([Python drivers](python-drivers.md#channel-numbering-caveat)).
- **Artifact scan before launch.** With automatic artifact detection on, each
  dataset's scan runs **in MATLAB, synchronously**, before Python is launched,
  even for a background run (and is cached afterwards). With the
  `artifacts` step in the same Run and background execution, the two steps
  go dataset by dataset, so the first dataset sorts while the next
  datasets' artifacts are found; with **Parallel** ticked, each `.bin` is
  written on the process pool while the next dataset's artifacts are found.
- **Disk space.** `<Name>.bin` is as large as the recording, and Kilosort4
  leaves its own filtered copy (`temp_wh.dat`). The sorted units need neither;
  the [Clean up](#clean-up) tab removes them. To keep the `.bin` out of the
  output folders (say, to copy those without it), give the **Bin folder** a
  place of its own, on a scratch disk for example.
- **From a script.** `ds.runKilosort()` writes the `.bin` and runs
  Kilosort4; `Launch=false` writes a run's files and `ds.launchSorting(result)`
  starts it later, on a chosen GPU ([Running Kilosort4](EphysDataset.md#running-kilosort4)).

### All Kilosort4 parameters

The parameters of `EphysPipelineConfig.kilosortParamSpec`, with a new
config's defaults and the controls' tooltips. Kind says how the field is
parsed ([Kilosort4 parameters](#kilosort4-parameters)).

| Group | Parameter | Kind | Default | Meaning |
| --- | --- | --- | --- | --- |
| Data | `n_chan_bin` | nullable | blank | Channels in the .bin (blank = auto from data/probe). |
| | `fs` | nullable | blank | Sample rate, Hz (blank = auto from recording). |
| | `tmin` | float | `0` | Start time, s, of data to analyze. |
| | `tmax` | floatinf | `Infinity` | End time, s (Infinity = end of recording). |
| Preprocessing | `highpass_cutoff` | float | `300` | Kilosort4 high-pass cutoff, Hz (Kilosort4 filters internally). |
| | `whitening_range` | int | `32` | Number of nearby channels for whitening. |
| | `shank_spacing` | float | `0` | Extra distance, µm, between neighboring shanks, for sorting only (0 = the probe as it is). Not a Kilosort4 setting: Kilosort4 sorts with a copy of the probe whose shanks are that much further apart |
| | `artifact_threshold` | floatinf | `Infinity` | Zero out any batch with an absolute value at or above this amplitude (Infinity = off). Units are raw ADC counts, not volts: Kilosort4 applies it after its own high-pass filter and CAR, before whitening. For Intan and Open Ephys headstage data 1 count = 0.195 µV, so 5000 is about 1 mV. |
| | `nskip` | int | `25` | Batch stride for computing whitening/drift. |
| | `batch_size` | int | `120000` | Samples per processing batch. |
| | `batch_downsampling` | int | `1` | Downsampling factor across batches for drift. |
| | `nt` | int | `61` | Spike template width, samples. Must be a positive odd integer. |
| | `nt0min` | nullable | blank | Sample index of template peak (blank = auto). |
| | `shift` | nullable | blank | Additive offset applied to data (blank = none). |
| | `scale` | nullable | blank | Multiplicative scale applied to data (blank = none). |
| Drift correction | `nblocks` | int | `0` | Drift-correction blocks (0 = no drift correction). |
| | `binning_depth` | float | `5` | Depth bin size, µm, for drift estimation. |
| | `sig_interp` | float | `20` | Interpolation sigma, µm, for drift correction. |
| | `drift_smoothing` | vector | `0.5, 0.5, 0.5` | Gaussian smoothing [t, x, depth] for drift. |
| | `dmin` | nullable | blank | Vertical channel spacing, µm (blank = auto). |
| | `dminx` | float | `32` | Horizontal channel spacing, µm. |
| Spike detection | `Th_universal` | float | `7` | Threshold for universal (detection) templates. |
| | `Th_learned` | float | `8` | Threshold for learned templates. |
| | `Th_single_ch` | float | `6` | Single-channel detection threshold. |
| | `nearest_chans` | int | `10` | Nearest channels used per template. |
| | `nearest_templates` | int | `58` | Nearest templates considered per spike. |
| | `max_channel_distance` | float | `32` | Max channel distance, µm, for a template. |
| | `max_peels` | int | `100` | Max matching-pursuit iterations per batch. |
| | `templates_from_data` | bool | on | Learn templates from data (vs. fixed bank). |
| | `n_templates` | int | `6` | Number of universal templates. |
| | `n_pcs` | int | `6` | PCs per channel for template features. |
| | `template_sizes` | int | `5` | Number of template spatial scales. |
| | `min_template_size` | float | `15` | Smallest template spatial scale, µm. |
| Clustering & postproc | `acg_threshold` | float | `0.2` | Refractory ACG threshold for splits. |
| | `ccg_threshold` | float | `0.25` | CCG threshold for merges. |
| | `cluster_neighbors` | int | `10` | Neighbors used during clustering. |
| | `cluster_downsampling` | int | `20` | Spike downsampling for clustering. |
| | `max_cluster_subset` | int | `25000` | Max spikes used per clustering pass. |
| | `x_centers` | int | `4` | Number of horizontal cluster centers. |
| | `cluster_init_seed` | int | `5` | RNG seed for cluster initialization. |
| | `duplicate_spike_ms` | float | `0.25` | Window, ms, for removing duplicate spikes. |
| | `position_limit` | float | `100` | Max distance, µm, for spike position estimate. |

## Signals

Derived LFP / MUA / SPIKE / AUX / CSD `.mat` files with `EphysDataset.toMat`
([intan2matlab](intan2matlab.md)), `Signals.*`:

- **LFP**: the local field potential, resampled to a low rate;
- **MUA**: the multi-unit activity envelope;
- **SPIKE**: the spike band;
- **AUX**: the headstage's auxiliary (accelerometer) inputs, as recorded;
- **CSD**: the current source density along the probe's columns of sites,
  estimated from potentials the step derives for it, in µA/mm³
  ([CSD](#csd-current-source-density)).

Every file also holds the digital-input events. The [Export](#export) step
reads these files.

<!-- wiki: ![The Signals tab](images/app-signals-tab.png) -->

The left panel keeps three things in view above its settings tabs, whichever
tab is open:

- **Enable the Signals step**, and **Reset to defaults**, which puts every
  Signals setting back but this box.
- **Compute**: LFP, MUA, SPIKE, AUX (accelerometer), CSD: `Signals.LFP` /
  `MUA` / `SPIKE` / `AUX` / `CSD`, the signals the step derives. LFP is ticked by
  default. Ticking **CSD**, or changing a setting only the CSD uses, leaves
  the LFP, MUA, SPIKE and AUX files up to date: the CSD file has a hash of its
  own ([below](#csd-current-source-density)). With CSD off nothing differs: the
  same files, the same option records.
- **Overwrite existing**: one box per signal, `Signals.LFP_Overwrite` /
  `MUA_Overwrite` / `SPIKE_Overwrite` / `AUX_Overwrite` / `CSD_Overwrite` (all
  off by default). Off: an existing file of that signal is kept; on: it is written
  again. A box is live only while its signal is computed. With one file per
  signal type (the **Output** tab), each signal's box decides its own file:
  with LFP's ticked and MUA's not, a run replaces `<Name>_extract_LFP.mat`,
  keeps `<Name>_extract_MUA.mat` (a *skipped* result row) and writes any
  file that is missing. Every computed signal is still derived, so a file
  written is the one a run writing them all would write (the automatic bad
  channels, for one, come from the LFP). With one file for every signal, it
  is replaced when any computed signal's box is ticked. A line under the
  boxes sums it up, e.g. *Computes LFP, MUA. Existing files: LFP replaced;
  MUA kept.* A config saved before the per-signal boxes, with
  `"Overwrite": true`, opens with every signal's box ticked.

Below them, one tab per signal type, then the settings they share. A
signal's tab is titled *LFP (off)* while it is not computed, and its fields
are on only while it is ([Processing](#processing)).

- **LFP**, **MUA**, **SPIKE**, **CSD**: what the signal is, then, under *Before
  deriving*, its two ticks for what is taken out first:
  - **Common reference: Subtract it from the &lt;TYPE&gt;**:
    `Signals.LFP_Reference` / `MUA_Reference` / `SPIKE_Reference` /
    `CSD_Reference` (off / on / on / off by default), whether the common reference (the config's `Reference`
    section, set on the Artifacts tab's **Reference** tab: CAR or CMR) is
    subtracted from this signal, once, before it is derived. It
    suits MUA and SPIKE, which it rids of the noise every channel shares; the
    LFP is usually kept as recorded, since the reference would take out the
    LFP the channels share. Nothing is subtracted while the reference is
    *None*. Every file records what its signal took
    (`info.<TYPE>.reference`).
  - **ICA denoising: Remove the chosen components from the &lt;TYPE&gt;**:
    `Signals.LFP_ICA` / `MUA_ICA` / `SPIKE_ICA` / `CSD_ICA` (on by default), whether the
    ICA denoising of the Artifacts tab's ICA tab takes effect on this signal:
    the components chosen for each dataset are removed from the amplifier
    data at ICA's place in the Artifacts tab's **Denoise order** (by default
    after the line noise and before the common reference), before the signal
    is derived. The box is live only while **Enable ICA denoising** is ticked
    and its signal is computed; nothing is removed for a dataset whose
    components are not chosen. Every file records it (`info.<TYPE>.ica`).
    With **Reference** before **ICA** in the **Denoise order**, a signal
    ticked here takes the reference too, whether its reference box is ticked
    or not: the ICA model is fitted on the referenced recording. The
    signal's file records it (`info.<TYPE>.reference`), the pipeline diagram
    draws it, and **Check** warns about it.
    When a signal takes the common reference but not ICA, while another
    signal takes ICA, the step reads the recording a second time for it,
    which takes longer; the progress names that read. Without such a pair
    the recording is read once. With ICA on, signals computed and none of
    them ticked for ICA, **Validate config** warns (the other steps still
    take ICA).

  Then the signal's own settings: LFP `LFP_Fs`, high-pass, low-pass, notch +
  width; MUA `MUA_Fs`, integration, band; SPIKE keep original rate /
  `SPIKE_Fs`, band; CSD, [below](#csd-current-source-density).
- **AUX**: what it is. AUX has no settings: the reference, ICA denoising and
  the erasing of artifact periods leave it as recorded.
- **Channels & artifacts**, what every signal shares:
  - **Erase the artifact periods first (a line across each), and record them
    in every file**: `Signals.BlankArtifacts` (on by default). Before LFP /
    MUA / SPIKE / CSD are derived, the dataset's artifact periods (the manual ones,
    plus the automatic detection when the Artifacts tab's *Erase in the
    signals* is ticked) become a straight line between the levels on either
    side, so no filter or resampler spreads an artifact into the samples
    around it. Every file records them (`info.artifacts`), and the analysis
    and the EphysDatasetBrowser (its **Artifacts** selection) leave out the epochs
    that touch one. AUX is not changed.
  - **Channels**: label field (`custom` / `native` names for channels, aux
    inputs and digital lines; lines renamed on the Trials tab keep their
    names), keep amp channels (1-based recording channels to read, in the
    order given; blank = all), bad channels (*None* / *Manual list* of
    recording channels, like keep channels, those not kept being ignored /
    *Auto*: channels whose |z-score of the LFP's RMS| exceeds **Auto
    threshold**, default 3), channel remap (the final column order, 1-based
    into the kept channels: `32-1` reverses 32 channels; a dataset with a bad
    channel keeps fewer, and a remap that lists more than it keeps stops its
    Signals step with an error before the recording is read),
    **Manifest exclusions** (what to do with the dataset's channels excluded
    on the Probe tab: *ignore* (`none`), *drop* them from the kept channels,
    or *interpolate* them as bad channels). Lists keep order and repeats;
    anything unparseable stops the run with a message naming the field.
  - The tab's note gives the order: ICA denoising (the signals ticked for
    it, while it is on) → keep channels → common reference, CAR / CMR
    (the signals ticked for it; taken over every channel) → erase artifact
    periods → LFP (resample, then filters) / MUA / SPIKE / the CSD's potentials
    (resample, then filters) → interpolate bad channels (LFP / MUA / SPIKE; the
    CSD leaves a bad channel's potentials out and, on the electrode sites,
    estimates its site from the good ones) → estimate the CSD from its
    potentials → remap (LFP / MUA / SPIKE only).
- **Output**: folder (blank = the dataset's output folder), suffix
  (`_extract`), MAT version (`-v7.3`, any size, or `-v7`, under 2 GB per
  variable), **one file per signal type** (on by default:
  `<Name>_extract_LFP.mat`, `_MUA.mat`, `_SPIKE.mat`, `_AUX.mat`, `_CSD.mat`; one plan /
  result row per file. Off: one `<Name>_extract.mat` holding every signal).
- Bad channels are interpolated from the probe geometry (the dataset's
  probe, else the config's default): each is replaced by the
  1/distance-weighted mean of the 4 nearest good sites on its shank. Without
  a probe layout, or for a site with no good site on its shank, it is
  interpolated across the neighboring columns instead (with a warning).
  *Auto* needs LFP ticked and the Statistics and Machine Learning Toolbox
  (`zscore`), and cannot be combined with *interpolate* for the manifest
  exclusions.
- The targets table on the right, *This step for the selected datasets*, is
  `plan(Steps="signals")` for the datasets ticked on the Project tab (all
  when none is ticked), one row per file: **Dataset**, **Subject** and **Date**
  (the dataset's subject ID and the day it was recorded), **Output file**,
  **Status** (`ready`, `exists: skip`, `exists: overwrite`, `exists: up to
  date`, `skip: no aux inputs recorded` for the `_AUX` file of a recording an
  earlier run found without aux inputs, `skip: no probe column for CSD` for
  the `_CSD` file of a recording whose probe gives it no column ([CSD](#csd-current-source-density)),
  `no recording files`,
  `error: ...` for a setting that cannot apply to the
  dataset, such as `error: CSD_Fs above the recording rate`, which blocks the run) and **Note**. A cell shows one line, so a line under the
  table repeats the selected row's dataset, status and note in full (the CSD's notes
  can be long). **Output file** is 100 px wide, **Status** fits its text and
  **Note** takes the rest; the Run tab's results table uses the same widths.
  It is planned again on every edit while the
  tab is shown; **Refresh plan** does it by hand. **Run this step** runs
  `EphysPipeline.runSignals` on the Run tab.

### Processing

| Signal | Defaults | Processing |
| --- | --- | --- |
| LFP | `LFP_Fs` 1000 Hz; high-pass 1 Hz, low-pass 300 Hz and notch 60 Hz (width 2 Hz), each off | resampled to `LFP_Fs`; then, at that rate, a 4th-order Butterworth high-, low- or band-pass and a 2nd-order band-stop per notch, all zero-phase (`filtfilt`) |
| MUA | `MUA_Fs` 2000 Hz, integration 1000 Hz, band 300–5000 Hz | after Lakatos et al. (2005): 4th-order Butterworth band-pass, rectified, then a 4th-order Butterworth low-pass at the integration frequency (at most `MUA_Fs / 2`), both zero-phase at the recording rate, then resampled to `MUA_Fs` |
| SPIKE | the recording rate kept (else `SPIKE_Fs`, 20000 Hz), band 300–5000 Hz | resampled to `SPIKE_Fs` unless the rate is kept, then a 4th-order Butterworth band-pass (zero-phase) |
| AUX | none | the auxiliary inputs as recorded, in volts at their own rate. A recording without them writes none, with a warning |
| CSD | `CSD_Fs` 1000 Hz, filters as the LFP's (each off); `spline` at the electrode sites | potentials resampled to `CSD_Fs` and filtered like the LFP's, zero-phase, at that rate; then one linear estimator per column of the probe's sites (the iCSD toolbox, or kCSD-python) applied to the whole session: µA/mm³, positive = source. The potentials are not kept. A probe without a column of 3 or more sites writes none, with a warning |

- **Notch** takes a list, such as `60, 120, 180`. Each notch must fit inside
  (0, `LFP_Fs`/2): `f − width/2 > 0` and `f + width/2 < LFP_Fs/2`. The width
  is between the design's −3 dB points (−6 dB after the zero-phase filter).
- Every filter edge must lie below half the rate it is applied at. **Show plan**
  reports a setting that cannot apply to a dataset (`LFP_Fs` above its sample
  rate, say) as `error: ...`, and that blocks the run.
- Zero-phase IIR filters leave edge transients at the start and end of the
  recording: up to about 2 s at each end for a 1 Hz high-pass, longer for
  lower cut-offs.
- The whole recording is read into memory in single precision. Expect a peak
  of about twice its size.
- The digital-input events are taken at the recording rate. Lines ticked
  **Inverted** on the [Trials](#line-polarity) tab have their onsets at the
  falling edge.

The full processing order and options are in [intan2matlab](intan2matlab.md).

### CSD: current source density

The CSD is the current flowing out of the tissue (a *source*, positive) or
into it (a *sink*, negative), in µA/mm³, estimated along each column of
sites of a shank: a shank's sites from the top down, a column needing 3 or
more sites with positions on the probe
([`laminarColumns`](../analysis/laminarColumns.m)). It is estimated over the
whole session from potentials the step derives for it, with their own rate,
filters, **Common reference** box and **ICA denoising** box, apart from the
LFP tab's. Those potentials are not saved: the file holds the CSD. It has its
own box under **Compute** and under **Overwrite existing**, its own tab and
its own file, `<Name><Suffix>_CSD.mat`.

The **CSD** tab has, from the top:

| Group | Controls (config field) |
| --- | --- |
| Before deriving | **Common reference** (`CSD_Reference`, off) and **ICA denoising** (`CSD_ICA`, on), as the other signals' |
| Potentials: rate and filters | `CSD_Fs` (1000 Hz), **High-pass** (`CSD_HighpassOn`, `CSD_HighpassHz` 1), **Low-pass** (`CSD_LowpassOn`, `CSD_LowpassHz` 300), **Notch** (`CSD_NotchOn`, `CSD_NotchHz` `"60"`, `CSD_NotchBW` 2): as the LFP's, 4th-order Butterworth and 2nd-order band-stop, zero-phase |
| Estimate | **Method** (`CSD_Method`): *iCSD spline* `spline` (default), *iCSD delta source* `delta`, *iCSD step* `step`, *iCSD standard (second difference)* `standard`, or *kCSD* `kcsd`. **Layout** (`CSD_Layout`): *a depth profile per column* `1d` (default) or *(x, depth) over each shank* `2d` (kCSD only). **Shank columns** (`CSD_Columns`): *automatic* `auto` (one column per shank when no two of its sites share a depth, as on a staggered design, else one per x position), *one column per x position* `separate` or *one column per shank* `merged` (a depth profile only). **Depths** (`CSD_Grid`) with N (`CSD_StepUm`, 20): *at the electrode sites* `sites` (default), a point per site, or *every N um* `step`, a point every N µm from each column's top site down; N is at least 5 and at most the column's own spacing of sites (a larger N is that spacing) |
| Tissue and smoothing (iCSD) | **Conductivity (S/m)** (`CSD_Cond`, 0.3; kCSD too), **Above (S/m)** (`CSD_CondTop`: the medium above the surface; blank = the tissue's; the step method takes one medium only), **Diameter (mm)** (`CSD_DiamMm`, 0.5; delta, step, spline), **Smoothing (mm)** (`CSD_SmoothMm`, 0.1, the Gaussian smoothing of spline and step; 0 = none), **3-point smoothing** (`CSD_ThreePoint`, on; delta and standard), **Vaknin end channels** (`CSD_Vaknin`, on: standard duplicates the end sites so it has a value at every site; off = the inner sites only), **Surface depth (mm)** (`CSD_SurfaceMm`: the top site's depth below the surface; blank = one spacing of the sites). In **Above** and **Surface depth**, write decimals with a point: text that is not one number (`0,2`, `0.2 mm`) is removed from the field, which is then blank, and the status bar says so |
| kCSD | **R and lambda** (`CSD_KSelect`): *cross-validate on a sample* `cv` (default), *L-curve on a sample* `lcurve` or *fixed values* `fixed`. **R (mm)** (`CSD_KR`, 0.23) and **Lambda** (`CSD_KLambda`, 0) for fixed values. **R values (mm)** (`CSD_KRs`) and **Lambda values** (`CSD_KLambdas`): the lists tried, e.g. `0.1, 0.2, 0.4`; blank = 1, 2, 3, 4 and 6 times each column's spacing of sites, and kCSD's own lambdas. **Sample size** (`CSD_KSampleN`, 2000). **Thickness (mm)** (`CSD_KH`, 1), **Sources** (`CSD_KNSources`, 1000), **Source type** (`CSD_KSrcType`: `gauss`, `step`, `gauss_lim`) and **Extend (mm)** (`CSD_KExtMm`, 0: how far the estimate runs past the end sites, for *every N um*) |
| kCSD-python on this computer | **kCSD folder** and **Python**, each with a Browse button: not in the config |

A control is live only while the CSD is computed and only for the method that
uses it; the others are grayed out (the iCSD settings for kCSD, the kCSD ones
for iCSD, **Layout** for iCSD, **Step** for the sites grid).

- **How the estimate is made.** Every method is linear in the potentials. For
  each column the step builds one matrix from the method and its settings
  (`csdEstimator`), then applies it to the whole session (`csdApply`). The
  iCSD methods are those of the [iCSD toolbox](https://github.com/dstolz/iCSD)
  (Pettersen et al. 2006), bundled in `toolboxes/iCSD`, so they need no setup.
  kCSD (Potworowski et al. 2012) runs in Python. Its R and lambda are
  chosen once per column, on `CSD_KSampleN` samples of the session evenly
  spread outside the artifact periods, by leave-one-electrode-out
  cross-validation or by the L-curve (blank lists: kCSD's own lambdas; the
  L-curve's 20 are log-spaced from the smallest singular value of kCSD's kernel to the
  standard deviation of its diagonal), or are the fixed values; the one estimator that results is applied to every
  sample.
- **kCSD-python on this computer.** Its folder and its Python are settings of
  the computer, not of the config: the `AppPrefs` group `CSD`, keys
  `KCSDFolder` (a kCSD-python checkout) and `KCSDPython` (the `python.exe`
  that runs it), which the two fields on the tab write as you edit them.
  Blank, the app looks for them ([the order](CSDEstimate.md#kcsdestimate)); a
  Python with no kCSD stops the run with *No Python imports numpy, scipy and
  kcsd*.
- **Points.** The CSD's columns are points, not channels. On the *at the
  electrode sites* grid there is a point per site, named by its channel's
  label (channels at one site, within 1 µm, are averaged into one point
  named `a+b`); on *every N um*, `sh<shank> z<depth µm>` (with ` x<x µm>`
  when a shank has several columns or the layout is 2-D). The probe's own
  coordinates, and the recording channel under each point of the sites grid,
  are in the file ([Files on disk](file-formats.md#derived-signal-mat-ephysdatasettomat-the-signals-step)). The
  channel remap does not apply to the CSD.
- **Gaps.** A channel the step drops before the estimate (the dataset's bad
  channels, **Manifest exclusions** on *drop*, a channel left out of **Keep amp
  channels**) leaves a gap in its column. The delta, step and standard methods
  need equally spaced sites and stop with an error that names the column
  (`csdEstimator:NotUniform`) and the remedy: use *iCSD spline* or *kCSD*, which
  take uneven spacing.
- **Bad channels.** The potentials of a channel the step interpolates (**Bad
  channels** *Manual list* or *Auto*, **Manifest exclusions** on *interpolate*)
  are a mean of its neighbors' and never feed the CSD: that channel's input to
  the estimator is zero. On the *at the electrode sites* grid its site is still
  a point, estimated from the good sites (`E.columns(k).bad` lists the channels;
  the manifest's `processing.signals.csd.bad_channels` too). *iCSD spline* and
  *kCSD* do this; *delta*, *step* and *standard* stop with
  `csdEstimator:BadChannel`, whose message names the column and the channels and
  says to use *iCSD spline* or *kCSD*. A bad channel at the very top or bottom of
  a column gets the spline model's boundary value (0), not a real estimate.
  A column left with fewer than 3 good sites has no estimate: its channels are
  in `info.CSD.skipped`.
- **Which datasets.** The probe is the dataset's own, a probe rule's, or the
  config's default. The plan and the run decide from the channels the run
  keeps (**Keep amp channels**, dropped exclusions, the dataset's bad
  channels) placed on that probe. One whose kept channels give no column writes
  no `_CSD` file: its row says `skip: no probe column for CSD`, and the Note says
  no probe file, a probe file that is not there, a probe that places none of
  the channels, or no shank with a column of 3 or more channels with positions
  (with the number kept, when not all). A `_CSD` file already there is kept, not
  deleted, its Note saying it was made with other settings, and is never called
  up to date. `CSD_Overwrite` does not change any of it, since the probe and the
  channels decide. The run logs `the kept channels give the CSD no column on the
  probe ...; CSD not written`, the file's result row is *skipped* (*no CSD: the
  kept channels give it no column ...; nothing written*), `deriveSignals` warns
  `EphysDataset:deriveSignals:NoCSD`, and the other files are written. With
  one file for every signal the CSD is left out of it and the Note says so.
- **A CSD that fails.** An error in the estimate (an iCSD method on a column with a
  gap, no Python for kCSD) is the `_CSD` file's *error* row with the
  estimator's message, the log says `[signals] <name>: CSD ERROR <message>; the
  other signals are written`, and the other signals' files are written all the
  same (with one file for every signal, it is written without the CSD, the row
  saying *the CSD left out*). The CSD is derived only on a run that writes its
  file (it feeds no other signal), except for that one combined file. From a
  script, `deriveSignals` returns the error as its optional fourth output,
  `csdError` (without it the error is raised), and `toMat` as `out.csdError`.
- **Up to date.** The CSD file is stale on its own settings: the CSD's rate,
  filters, reference and ICA ticks and the estimator's options, the settings
  every signal shares (artifact erasing, the channels kept and bad, bad-channel
  settings, line noise), the reference and ICA while they apply, the artifact
  periods and the probe. The LFP, MUA, SPIKE and AUX files are stale on theirs
  alone, so ticking CSD or changing a CSD-only setting turns none of them
  stale, and a CSD file the step has just written reads `exists: up to date`
  (`Processing.signals.csd_hash`). A setting every signal shares stales every
  file; one file holding the CSD and the others is stale when either part is.
- **Automatic bad channels** (**Bad channels** *Auto*) still need the LFP
  ticked, as before.
- **Seen in** the Visualize tab (*Show*: *CSD*), the Diagram tab (a CSD
  branch with no bad-channel interpolation box, and an *Estimate the CSD* box that
  says what happens to bad channels: their potentials are left out and never
  interpolated; a column with one stops with an error for *delta*, *step* and
  *standard* (use *spline* or *kCSD*), and with *at the electrode sites* the
  site is still a point, estimated from the good sites), the manifest viewer's
  Flow chart (the Signals card's CSD rows, [there](ManifestViewerApp.md#flow-chart)), the Export step (an NWB
  `CSD`), the [analysis app](EphysFigGenApp.md) (a CSD column, layers and
  heat maps) and the [dataset browser](EphysDatasetBrowser.md) (a **CSD** data
  box).

### The files

Each `<Name>_extract_<TYPE>.mat` holds `Y` (the signal,
`[nSamples x nChannels]` single, as `Y.LFP`, `Y.MUA`, ...; `Y.CSD` is
`[nSamples x nPoints]`, µA/mm³), `events` (one
field per digital line: `[k x 2]` onset / offset times, seconds), `info` (the channel
labels, the recording rate, each signal's rate, filters, sample count and
common reference, and `info.artifacts`, the periods erased) and `conversion`
(provenance). Row k of a signal is at `(k − 1) / Fs`. See the
[file format](file-formats.md#derived-signal-mat-ephysdatasettomat-the-signals-step).

<!-- wiki: Load them with [`DatasetOutputs`](Loading-Outputs): `out.LFP`, `out.MUA`, `out.AUX`, `out.CSD`. -->

### Signals from a script

```matlab
ds  = EphysDataset("D:\EPHYS\SUBJ-ID-1255\SUBJ-ID-1255_260908_103949");
[Y, events, info] = ds.deriveSignals(dataTypeOut=["LFP" "MUA"], LFP_Fs=1000, LFP_NotchHz=60);
out = ds.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', ["LFP" "AUX"]));
% the current source density along the probe's columns, at the electrode sites (iCSD spline)
[Y, ~, info] = ds.deriveSignals(dataTypeOut="CSD", csd=struct('Method', "spline", 'Grid', "sites"));
```

`Y.CSD` is `[nSamples x nPoints]`, µA/mm³; the points are `info.CSD.labels` and `info.CSD.points`. `csd` takes
the config's `CSD_` settings without the prefix ([`csdOptions`](CSDEstimate.md#estimating-a-csd-from-a-script)),
and a run without a probe that gives a column warns `EphysDataset:deriveSignals:NoCSD` and returns an empty `Y.CSD`.

`intan2matlab(folder, ...)` runs the same processing as a function of its
own.

<!-- wiki: More in [Working with datasets](Working-with-Datasets#derived-signals). -->

## Spikes

Threshold-detected spike events per dataset with `EphysDataset.spikesToMat`,
`Spikes.*`, written to `<Name>_spikes.mat`
([format](file-formats.md#spikes-mat-ephysdatasetspikestomat-the-spikes-step)).
This step does not read the sorted units: they stay in the
sorting folder, where Export and the analysis read them.

Detection streams the whole recording one chunk at a time. For each channel
it filters the chunk, takes a threshold from the filtered noise, finds the
threshold crossings, aligns each to its extremum (the trough by default,
which is then the event's time and its waveform's center, not the
crossing), keeps a minimum period between events, drops events above the
maximum amplitude and, when asked, cuts the waveforms
([Spike detection](EphysDataset.md#spike-detection)). It is a detector, not
a sorter, but one spike is often seen on several neighboring sites: by
default each spike is kept once, on the site where its trough is deepest
(see **One spike on neighboring sites** below). Chunk joins are not
detection boundaries, so no event is lost or counted twice at a join.

<!-- wiki: ![The Spikes tab with a detection preview](images/app-spikes-tab.png) -->

- **Filter** (band-pass on, 500–5000 Hz, order 4), **Threshold** (its label
  follows the method: *x noise MAD*, *x SD*, *x RMS*, *percentile* or *µV*; method
  `mad` (a robust SD, median(|x − median(x)|)/0.6745, times the value),
  `std`, `rms`, `percentile` (of |x|) or `absolute` (µV); value blank = the
  method's default, 4, or 99.9 for `percentile`, none for `absolute`;
  polarity `negative` / `positive` / `both`; max amplitude `Inf`;
  **Noise measured over**, `Spikes.ThresholdScope`: *each chunk*
  (default) or *the whole recording*, one threshold per channel from a first
  pass over the recording, see
  [detectSpikes](EphysDataset.md#whole-recording-mode); off for *absolute*),
  **Events** (align `trough` / `peak` / `extremum` / `none` within 1 ms: the
  sample that is each event's time and its waveform's center, `none` = the
  threshold crossing; min period 1 ms, keeping the earlier of two closer
  events), **One spike on neighboring sites** (below), **Waveforms** (off;
  the checkbox names the sample the window is centered on, *the trough* by
  default; window −0.5 to 1.5 ms around it, source `filtered` / `raw`, edge
  handling `nan` (pad) / `drop`), **Channels & artifacts** (all / manifest
  exclusions / list; **Artifact periods**, `Spikes.ArtifactMode`: *Erase them
  before detection (the cleaned recording)* (default), whose samples then stay
  out of the thresholds and are bridged by a line for the band-pass, so an
  artifact neither rings into the samples around it nor raises the threshold,
  *Reject the events inside them* (the recording is detected on as read, so
  the band-pass of an artifact can cross threshold for a few milliseconds on
  either side of it), or *Ignore them*; the periods are the
  manual ones, plus the automatic detection while it is enabled and the
  Artifacts tab's *Apply in spike detection* is ticked, see
  [In a run](#in-a-run)), **Chunking**
  (chunk cap, edge pad; the parallel switch is on the Run tab), **Output**
  (folder, suffix `_spikes`, MAT version, overwrite).
- **One spike on neighboring sites**: two events are copies of one spike
  when their sites lie within **Site radius (um)** of each other on the
  dataset's probe (`Spikes.CoincidenceRadiusUm`, 50 µm; the true distance
  between the sites' xc / yc) and their troughs within **Jitter (ms)**
  (`Spikes.CoincidenceJitterMs`, 0.5 ms); events further apart in time are
  separate spikes. **Coincident spikes** (`Spikes.Coincidence`): *remove
  copies* (default) keeps each spike once, on the site where its trough is
  deepest; *tag copies* keeps them all, and the spikes file numbers each
  spike (`info.eventId`) and marks its deepest copy (`info.primary`); *off*
  leaves each channel on its own. The probe is the one sorting uses: the
  dataset's own, a probe rule's or the default probe. Without one, every
  copy is kept, and the run's result and the plan say so. Detection works
  through the events from the deepest trough down, so each copy lies within
  the radius and the jitter of the spike it is a copy of. **Neighbors...**
  opens the *Spike neighbors* window on the active dataset's probe. It draws
  the sites at their own x and y, lists each site's neighbors at the radius,
  and circles the radius around the site you click. Editing the radius
  there sets the tab's. With *Align* `none`, copies are compared at their
  crossings, not their troughs (a validation warning).
- **Dataset** + **Preview**: detects on the first *n* seconds (10 by
  default, the field beside the button) of the active dataset with the tab's
  settings, and lists per channel **Ch**, **Name**, **Threshold (uV)**,
  **Events**, **Rate (Hz)** and **Copies** (coincident copies removed, or
  tagged and still counted in Events), to tune the threshold before a run. It writes
  nothing, and neither rejects nor erases the artifact periods, whatever
  *Artifact periods* says (unless that is *Ignore them*, the preview's label
  says so: a large artifact in the window raises the preview's thresholds and
  is counted as events). The preview's thresholds are always its window's own; with *the
  whole recording* its label says so. With [ICA denoising](#ica-components)
  on, it reads the recording with the dataset's chosen components taken
  out, as the step does. A model missing for the ICA settings in force is
  fitted first, under a progress bar (*Spikes preview: ICA model*) whose
  **Cancel** keeps nothing and previews nothing; a model already kept is
  read back without one. When a run would stop on the dataset's ICA (its
  components never reviewed with *By hand*, or a choice voided because the
  model was fitted again after an ICA setting changed), an alert says why,
  the label says *Not previewed*, and nothing is previewed. An open ICA
  components window on the model this fit replaced is closed, its unsaved
  ticks dropped, and the status line says so.
- **Threshold over time...** draws, for the active dataset, each channel's
  threshold (µV), noise (µV) and event rate (Hz) in each chunk of the
  recording, from the spikes file the step wrote
  ([`plotThresholdStability`](EphysDataset.md#whole-recording-mode)), in a
  figure of its own. A channel whose threshold's range ((max − min) / median)
  is above 50% is flagged: drawn thick and, with more than 7 channels, in color
  over the gray rest. The lines at the top say how many are flagged, and count
  the channels without a usable threshold. With *the whole recording* or
  `absolute` the threshold is one value, so only the rate can show a change.
  The button is off until the dataset has a spikes file (at the tab's output
  folder and suffix) that holds the thresholds per chunk; its tooltip says why.
- **Run this step** runs `EphysPipeline.runSpikeDetection`.

## Export

An NWB 2 file per dataset, `Export.*` (`Export.Formats` is `nwb`). The inputs
of the analysis toolboxes (Chronux, FieldTrip, kCSD-python, ...) and the data
organized by event are not written here: the [EphysDatasetBrowser](EphysDatasetBrowser.md)
makes them, with its
[post-processing scripts](EphysDatasetBrowser.md#the-post-processing-script). The
step reads the Signals step's extract files (`<Name>_extract_<TYPE>.mat`, or
one `<Name>_extract.mat`), so run **Signals** first; units come from the
dataset's [sorted output](#sorted-output), which needs a dataset name that
matches the [name pattern](#name-pattern-and-token-columns).

<!-- wiki: ![The Export tab with its formats and its plan](images/app-export-tab.png) -->

- **NWB 2** (`<Name>.nwb`, [EphysDataset → NWB](EphysDataset.md#neurodata-without-borders-nwb))
  holds the electrodes on the probe, the signals, the sorted units with
  their quality metrics, the paired trials, the digital lines and the erased
  periods. It is written by Python (pynwb) and checked with nwbinspector.
- **NWB** (`Export.NWB`): the electrode location; the subject's species,
  sex and age; the time zone the recording was made in; experimenter, lab
  and institution; the Python and conda env (blank = the Sorting tab's); and
  **Check with nwbinspector**. Anything left blank is not written, and
  nwbinspector reports a subject without species, sex or age.
- What to include: signals (`Export.Signals`, e.g. `LFP, MUA`; blank = every
  signal in the extract: LFP, MUA, SPIKE, AUX, CSD), sorted units (+ groups, `good,
  mua` by default) and digital-input events. The CSD goes in as a time series
  of its own, in µA/mm³, with a table of its points ([EphysDataset → NWB](EphysDataset.md#neurodata-without-borders-nwb)).
  Named with other signals for a dataset that has no CSD, it is left out
  with a warning (`EphysDataset:exportNWB:NoCSD`); named alone, it is an error.
- Output folder and overwrite; **Run this step** runs
  `EphysPipeline.runExport`.
- The targets table lists one row per dataset (step `export:nwb`) with the
  output file and a status: `ready`; `exists: skip` /
  `exists: overwrite` (**Overwrite** decides); `no extract file` (no Signals
  output yet: fine when the Signals step runs first in the same run);
  `error: unit identity` (units are asked for but the dataset name cannot
  label them). It is refreshed when the tab opens; **Refresh plan** redoes
  it.

### What is in the file

Every group and field of `<Name>.nwb` is in [Files on disk](file-formats.md#nwb-export-ephysdatasetexportnwb-the-export-step).

For quick-look figures (PSTHs, evoked potentials, tuning) of the same data,
use the [analysis app](EphysFigGenApp.md).

<!-- wiki: Worked examples of the toolbox inputs the EphysDatasetBrowser makes (trial-aligned spectra, spike-field coherence, FieldTrip trials) are on [Analysis toolbox exports](Analysis-Toolbox-Exports). -->

## Analysis

The Analysis step (`Analysis.*`) runs an analysis config made in the
[analysis app](EphysFigGenApp.md) over the selected datasets. It draws the
config's figures, writes their figure files and writes its HTML / PDF report,
as **Run** does in the analysis app. It is the last step, because it reads
what the others write: each dataset's extract (the events and the signals),
its spikes file, its sorted units and its behavior file. It needs the
repository's `analysis` folder on the path (`addpath_nogit` adds it); without
it, validation says so.

<!-- wiki: ![The Analysis tab with an analysis config chosen and its plan](images/app-analysis-tab.png) -->

- **Config file** (`Analysis.ConfigFile`): an analysis config (`.json`). The
  file is read when the step runs, so changes saved in the analysis app apply
  to the next run. The step runs it over the datasets ticked on the Project
  tab, not over the source saved in it
  (`EphysPipelineConfig.analysisSource`). Each dataset's outputs are also
  looked for in the Signals / Spikes / Export output folders when those are
  set.
- **Open in the analysis app** opens the config in
  [EphysFigGenApp](EphysFigGenApp.md), to edit its figures. Save it there,
  then press **Reload** here. With no config chosen, the button opens the
  analysis app on this project's selected datasets, to make one.
- The summary under the buttons shows what the config holds: its name and
  description, the event the figures align to and their window, where its
  figure files and report go, and what its own checks find (red for an
  error). The table lists its figures, one row each: **Figure** (its id),
  **Observe** (what it is drawn for: `unit`, `channel`, `dataset`, or `across
  sessions` for a session figure), **Panels** (the panel types it holds, in order)
  and **On** (enabled). The figures themselves are edited in the analysis app. A
  config saved before version 2 (one that still holds plots) is migrated to figures
  every time it is read here, and the Run tab's Validate gives one
  warning, *analysis config <file> is version 1: open and save it in the analysis
  app to migrate it once*.
- **Write the figure files** (`Analysis.Figures`) and **Write the report**
  (`Analysis.Report`): the step writes these whatever the analysis config's
  own Export / Report **Enabled** says. Where they go, their formats and
  file names come from its Export and Report settings, for example
  `{OutputRoot}\analysis\{Name}_{Plot}.png` and
  `{OutputRoot}\analysis\analysis_report.html`. With both off, the plots are
  only drawn.
- The targets table lists one row per dataset and enabled figure
  (`analysis:<figure id>`, with its figure folder), one row per enabled session
  figure (`analysis:<figure id>`, no dataset, the sessions folder) and one row per report
  (`analysis:report`; no dataset for one report over every dataset).
  **Run this step** runs `EphysPipeline.runAnalysis`. **Open report** opens
  the report in the browser: the active dataset's own report with
  `Report.PerDataset`, else the one over every dataset. **Open figures
  folder** shows the active dataset's figure folder.

A figure a dataset cannot have (no sorted units, no paired trials, no LFP
extract, ...) is a *skipped* result row, with the reason, and the other
figures still run. A dataset whose outputs cannot be read is an *error* row;
the others still run. **Cancel** stops before the next figure observation. After a cancel,
a report over every dataset is not written. The analysis writes its own run
record next to the report (`analysis_runs/`), as in the analysis app.

## Diagram

A diagram of what the working config does, redrawn whenever the tab is
shown and on every config edit while it is open. **View** picks one of two
drawings, and the choice is kept as a preference:

- **Every parameter**: every step's stages with their parameters, described
  next.
- **Data-flow overview** (the default): only the steps and the data passing
  between them (see [Data-flow overview](#data-flow-overview)).

**Direction** draws either view **Top to bottom** (the default) or **Left to
right**, which suits a wide screen. It is kept as a preference, and **Save as
HTML...** and **Open in Browser** write the direction shown. In a script:
`PipelineDiagram.overview(cfg, [], Direction="horizontal")`, and the same
option on `PipelineDiagram.detail`.

**Hide unused** (also kept as a preference) leaves out what the working config does
not use, in either view: disabled steps (the Artifacts step stays while its manual
periods are read), stages and files switched off, arrows not read, and inputs
nothing then reads. The overview closes the empty rows up and routes the arrows
afresh; the summary line counts what is hidden. In a script:
`PipelineDiagram.overview(cfg, [], HideUnused=true)`.

**Refresh** (the circling arrows at the left of the bar) draws it again. The
summary line, between the bar's settings and its two buttons, counts the
steps enabled and, with an active dataset, names the recording drawn
(`| recording: <name>`). **Save as HTML...** and **Open in Browser** write
the drawing out ([below](#data-flow-overview)).

Both are drawn by `PipelineDiagram`, which needs no app, so a script can
write a config's diagram too:
`writelines(PipelineDiagram.overview(cfg, []), "overview.html")`
(`PipelineDiagram.detail(cfg, ds, Layout="steps")` for the other). These draw
what a config would do; to draw what was done to one dataset, see the manifest
viewer's [Flow chart](ManifestViewerApp.md#flow-chart).

Either drawing sits in a frame you can zoom and pan. The buttons at its top
right zoom out (**−**), back to actual size (the percentage shown), in
(**+**) and **Fit** the whole diagram in the frame. The mouse wheel zooms
about the pointer, and dragging the diagram pans it (a drag never opens a
box; a click still does). The overview opens fitted to the frame and
follows it as the window resizes; Every parameter opens at 100% from the
top, or from the recording at the left edge when it runs left to right. Once zoomed or panned, a view
keeps its place until you close the app, even as the diagram is redrawn (on a
config edit, or on leaving and coming back to the tab); each view, each layout
of Every parameter and each direction keeps its own.

<!-- wiki: ![The Diagram tab, Every parameter view](images/app-diagram-tab.png) -->

**Every parameter** is one tree: the raw
recording at the top, then the channels left out, then the common reference,
drawn once, and under it the steps that read the recording, each drawn
top-down from its own colored step box to the files it writes:

- **Leave out channels**: the channels no step reads, drawn once above the
  reference since none of them takes part in it. The active dataset's bad
  channels and where they came from (*bad: 3 (set by hand), out of every
  step*; *worked out at the first read* while the list was never set and
  **Find bad channels automatically** is ticked). Then the Probe tab's
  exclusions, which the reference, artifact detection and sorting leave out.
  Dashed *every channel is read* when there are none. The box opens the
  Artifacts tab's bad-channel controls.
- **ICA denoising** (the `ICA` section, set on the Artifacts tab), drawn once
  between the channels left out and the common reference, only while ICA is
  enabled: the method and the number of components, the fit's high-pass,
  segments and sample size, whether the components are picked by hand or
  automatically (and by which rules), that they are taken out of each read as
  stored, before the references, and the Signals it does not reach (*not
  Signals' LFP*). For the active dataset it says what it removed (*removed:
  1,4 (set by hand)*, *removed: none*), that its choice was voided (*choice
  voided by a new fit: a run stops until components are picked*) or that it is
  *not reviewed* (*a run stops until components are picked*, or *suggested at the
  first read*). The
  box opens the ICA tab's controls. The Signals branches say *ICA denoised*
  or *no ICA (not ticked)* in their first box (a signal denoised without a
  common reference reads *no common reference*), the sorting `.bin` is *the
  recording, ICA denoised first*, and Spikes adds *ICA denoised, then the
  reference*.
- **Common reference** (`Reference.Mode`, set on the Artifacts tab): the one box for the
  whole pipeline, since every step subtracts it once from its own read of the
  recording. It lists what leaves it out: the Signals not ticked for it (*not Signals' LFP*
  by default), the common-mode artifact detector, which looks for the very
  mean it subtracts, the channels left out above, and the active dataset's own
  **Left out** list, with the number of channels it is taken over (*over 61
  of 64 channels*). Dashed *none (as recorded)* when it is off.
- **Artifacts**: chunked reading, the detection
  filter, the detector (method, window, threshold), channel coincidence,
  merge / pad, the automatic intervals, and the artifact periods
  (automatic and manual) that Sorting, Signals and Spikes read. Its boxes
  below the periods are Sorting, Signals and then Spikes when they hang
  there, else *Reject in Spikes* (or a dashed *Spikes: ignores the periods*).
  With automatic detection on and **Detection** placed before a step that is
  on in the **Denoise order**, the Artifacts branch leaves the run of
  denoising boxes at Detection's place (under the line noise box, say, and
  above ICA and the reference), since the detection reads the recording
  there. A **Fill artifact periods** box takes its place in the run, and
  the boxes after it lead on to Sorting, Signals and Spikes, which then hang
  there rather than from the periods.
- **Sorting**, **Signals** and **Spikes** hang from those artifact periods
  when they erase them from the recording before reading it: Sorting always
  (the `.bin`), Signals while `Signals.BlankArtifacts` is on (the amplifier
  data LFP / MUA / SPIKE / CSD are derived from), Spikes while
  `Spikes.ArtifactMode` is `"erase"` (the trace it detects on). Otherwise
  they hang from the common reference. Sorting: the blanked artifact
  periods (noise-filled or zeroed), the `.bin` write, the probe map
  (`chanMap` indexes `.bin` rows; manifest exclusions), then Kilosort4
  (`run_kilosort`): crop, its own high-pass, CAR (dashed *off (do_CAR =
  false)* while the `.bin` carries the common reference, so the recording is
  referenced once), artifact threshold,
  whitening, drift correction, template matching and clustering, ending in
  the phy-ready sorted units in `kilosort4/`.
- **Signals**: channel selection,
  then an *Erase artifact periods* box
  (orange: *manual + automatic* or *manual periods only*, *a line across each,
  before any filter*, *recorded in every file*; dashed *off (as recorded)*
  when `Signals.BlankArtifacts` is off) over the LFP (resample, band filter,
  notch), MUA (bandpass, rectify, resample, integrate) and SPIKE (resample,
  bandpass) branches, each of whose first box says whether it takes the
  common reference (*common CMR referenced*) or not (*as recorded (no common reference)*); the AUX and digital-event branches hang from the read
  beside the channel selection, since neither is referenced or
  channel-selected. The amplifier branches end with bad-channel
  interpolation, the channel remap and the output file. The CSD branch (when
  ticked) runs resample, band filter and notch like the LFP's, then bad-channel
  interpolation, an *Estimate the CSD* box (the method, kCSD's R and lambda
  choice or the iCSD tissue settings, the depths) and its file, with no remap. Export and Analysis
  hang from the first signal file (from the digital events when no amplifier
  signal is computed). Export shows its inputs, then the NWB branch.
  Analysis shows what it reads, the analysis
  config's figures and alignment, and its figure files and report.
- **Spikes**: chunking, channels, the erased artifact periods (with
  `ArtifactMode` `"erase"`: *NaN: out of the thresholds, a line across each
  for the filter*), bandpass, threshold, alignment, minimum period, amplitude
  cap, waveforms, artifact rejection (with `"reject"`; dashed *ignored* with
  `"none"`) and the spikes file.

Stages the config leaves off are dashed, a disabled step's branch is faded (a step hanging from it keeps its
own state, and so do the artifact periods: the manual ones apply with
detection off), and artifact periods feeding another step are marked orange.

**Layout** (this view only; it is off in the overview) switches to **Tree per step**: a tree of its own for Artifacts and
Spikes (Spikes only while it does not erase the periods, and Signals too
while `Signals.BlankArtifacts` is off), each from the recording box and its
common reference, then the steps hung from another step's output (Sorting,
Signals and Spikes from the artifact periods, Export and Analysis) under
**Downstream**, each under a box for what it reads (*Artifact periods, from
Artifacts*). The choice is kept as a preference. In either layout the tab's
summary line (`N of 4 raw-data step(s) enabled`) counts Artifacts, Sorting,
Signals and Spikes, wherever they hang.

With an active dataset the recording node shows its name, rate and channel
count, and the Sorting branch shows its probe and the channels dropped from
its `chanMap` (the Probe tab's exclusions and the bad channels left out).

**Click a box to open the setting it draws**: the app switches to the tab that
holds it, scrolls it into view, focuses it and colors it blue and bold until
you leave the tab. A box usually stands for several controls (the *Threshold*
box for the method, the threshold and the polarity; *Drift correction* for
`nblocks`, `sig_interp`, `binning_depth`, `dmin` and `dminx`) — all of them are
marked, and the first one decides the tab. A step box opens its **Enable**
box. Boxes lead where the setting lives rather than where they are drawn, so
*Blank artifact periods* in the Sorting tree opens the Artifacts tab,
*Erase artifact periods* in the Signals tree the Signals tab, *Read in
chunks* opens the Run tab's parallel settings, and the recording box opens the
project root. Keyboard: tab to a box and press Enter or Space.

### Data-flow overview

<!-- wiki: ![The Diagram tab, Data-flow overview](images/app-diagram-overview.png) -->

Every pipeline step as one box in its color, with the files it writes hung
under it. The three inputs are above them: the raw recording, the Epsych2
sessions (their search folders and how they are matched, or, with
`Behavior.Search` off, the active dataset's associated session) and the probe map
(the active dataset's own, else the default). The recording box also stands
for the dataset's manifest (probe, channel exclusions, manual artifact
periods), names the common reference (and, with ICA enabled, *ICA denoising:
<method>* above it) and lists the bad channels every step leaves out. The Signals box adds *ICA: LFP + MUA* for the
signals that take it. An arrow runs from each input or
written file to every step that reads it, in the color of whatever wrote
it:

| Step | Reads | Writes |
| --- | --- | --- |
| Probe check (always runs) | the recording's channel count, the probe map | nothing, a probe rule's probe (`Probe.AutoAssign`) or the default probe (`Probe.WriteDefaultToManifest`) into the manifest |
| Behavior | the Epsych2 sessions; the recording's trial line (`PairTrials`) | the trial pairing (in the manifest; reviewed on the Trials tab), `<Name>_behavior.mat` (`WriteFile`) |
| Artifacts | the recording, and the manual periods in its manifest | the artifact periods: automatic (cached in `<Name>_artifacts.json`) + manual |
| Sorting | the recording, the artifact periods (always blanked), the probe map | `kilosort4/`, the sorted units |
| Signals | the recording; the artifact periods (`BlankArtifacts`) | the signal files, `<Name>_extract_<TYPE>.mat` |
| Spikes | the recording and the artifact periods (threshold detection; the periods rejected or erased first, unless `ArtifactMode` is none) | `<Name>_spikes.mat` |
| Export | the signal files; the sorted units (`IncludeUnits`); the behavior file (the NWB file's trials, when the NWB file includes trials and Behavior writes its file) | `<Name>.nwb` |
| Analysis | the signal files; the behavior file; the sorted units and the spikes file (dashed when no enabled figure of the analysis config reads them) | the figure files (`Figures`), the report (`Report`) |
| Copy outputs (not a step: the Run tab's **Copy outputs to**) | every file a step writes: the behavior file, the artifact cache, the sort folder, the signal and spikes files, the exports, the figure files (each dashed while the config does not write it) | the copies, in `<folder>\<subject>\<session>` (a new `<session>_v2` when it is there, or as **If it is there** says) |

A read the config leaves off is drawn dashed and gray, and a file the config
does not write is a dashed box. A disabled step and the arrows into it are
faded. The arrows out of its files keep their color, since a file written
by an earlier run still feeds the steps after it. The artifact periods never
fade, because the manual ones apply with detection off. Copy outputs sits
alone in the last row, each arrow into it down a lane of its own; it is
faded, with its arrows, while copying is off. The summary line counts the
eight steps (`N of 8 steps enabled`), not Copy outputs.

The arrows run at right angles through the gaps between the boxes, never
through one. The arrows from one source share their first stretch, like the
branches of a tree, and two different sources never share a line (a few
arrows cross). Hover over a box (or tab to it) to light up its arrows and
the boxes at their other ends. In a browser (**Open in Browser**), hovering
over an arrow shows what it carries, or why it is off. As in the other view,
a click on a box opens the setting behind it. Use **Every parameter** for
the parameters themselves.

**Save as HTML...** writes the chart shown, in the view picked, as a
standalone page. Saved pages are not clickable: the boxes only come alive
when the app's HTML component calls the page's `setup()`. The overview's
hover highlighting, and the zoom and pan, work in a saved page too; a
printed page shows the whole diagram at 100%.

**Open in Browser** writes the chart to a temp file and opens it in your
default web browser, same as **Save as HTML...** but without the save dialog.

<!-- wiki
A project's config, every parameter, as **Save as HTML...** writes it:

![Every parameter of a project's config](images/flow-full.png)
-->

## Run

The Run tab validates the config, shows what a run would do, runs it and
reports the results, step by step.

<!-- wiki: ![The Run tab after a run](images/app-run-results.png) -->

### Steps and selection

The **Steps (same switches as on each tab)** panel lists the steps in the
order they run. Each box is the same switch as the **Enable** box on the
step's own tab.

| Step | Box | Does |
| --- | --- | --- |
| `probe` | *Probe check (always)* (a label: it always runs) | checks each dataset's probe against its channel count; with **Assign automatically**, first gives a dataset without one its probe rule's ([Probe](#probe)) |
| `behavior` | *Behavior: match Epsych2 sessions* | matches the Epsych2 sessions, pairs the trials, writes `<Name>_behavior.mat` ([Behavior (Epsych2) sessions](#behavior-epsych2-sessions), [Trials](#trials)) |
| `artifacts` | *Artifacts: automatic detection* | detects the artifact periods and caches them ([Artifacts](#in-a-run)) |
| `sorting` | *Sorting: Kilosort4* | writes the `.bin` and runs Kilosort4 ([Sorting](#sorting)) |
| `signals` | *Signals: LFP / MUA / SPIKE / AUX / CSD .mat* | the derived signals ([Signals](#signals)) |
| `spikes` | *Spikes: detected spikes .mat* | threshold spike detection ([Spikes](#spikes)) |
| `export` | *Export: NWB files* | the NWB file ([Export](#export)) |

The line under the panel's switches gives the selection:
`Selection: 2 of 4 dataset(s) ticked.` (the rows ticked on the Project tab)
or `Selection: all 4 dataset(s).` (none ticked). That line and the buttons
under it ([Validate, plan, run](#validate-plan-run)) stay in view at the
bottom of the panel; the switches above them scroll when the window is too
short to show them all.

- **<sorter> runs at once** (under the Sorting box, named for the sorter the Sorting tab picks; default 1):
  `Sorting.MaxConcurrent`. With background execution, a run sorts this many
  datasets at a time and starts the next as one finishes. It writes each
  dataset's run files first (the `.bin` included), so the next
  one is ready to go. With the Artifacts step in the Run, a dataset whose
  artifacts are found while every slot is taken waits as `queued`, and the
  next datasets' artifacts are found meanwhile; it starts when a slot frees.
  The run stays busy until the last dataset has started;
  **Cancel** stops the wait (runs already started carry on). The current-step
  line says how many are running, finished and still to start. Runs from an
  earlier Run that are still going count too. With two or more at once and
  no more than one GPU listed under it, every run goes on the same GPU, where
  several can run out of memory on a small card; **Validate config** (and the
  Run's own check) warns. Grayed out when Execution
  (Sorting tab) is blocking, which always goes one at a time. See
  [Background Kilosort4 runs](EphysPipeline.md#background-kilosort4-runs).
- **GPUs** (under it, blank by default): `Sorting.Devices`, torch devices
  separated by commas, such as `cuda:0, cuda:1`. Each background run gets the
  GPU the fewest running runs use, so on a two-GPU machine with two runs at
  once each run has its own. Blocking runs use the first. Blank leaves the
  choice to Kilosort4, which takes the first GPU. SpikeInterface sorters do
  not take a device.
- **Queue the waiting runs; the Run goes on** (a preference, off by
  default): see [Queued sorting runs](#queued-sorting-runs). Grayed out
  when Execution is blocking.
- **Parallel: chunks on the process pool** and **Max workers** (blank =
  automatic): `Parallel.Enabled` / `MaxWorkers`, used by the artifacts step,
  the Artifacts tab's **Detect / Preview** and spike detection, and, with
  background sorting next to the artifacts step, to write each sorting
  `.bin` on a worker while the next dataset's artifacts are found. The results
  are the same with and without the pool, and the number of chunks in flight
  is capped by free memory. Without the Parallel Computing Toolbox, or when
  memory allows fewer than two workers, the steps run serially and warn; see
  [Parallel execution](EphysPipeline.md#parallel-execution).
- **Copy outputs to** (off by default) and its folder: the config's
  `Transfer` section. A Run copies, or moves, each dataset's outputs to
  `<folder>\<subject>\<session>` in the background; see
  [Copying the outputs elsewhere](#copying-the-outputs-elsewhere).
- **Copy files for the analysis app** (off by default): the config's
  `AnalysisCopy` section. Once a Run has made the files, the ones the
  analysis app reads are copied; see
  [Copying files for the analysis app](#copying-files-for-the-analysis-app).

### Validate, plan, run

The buttons are at the bottom of the Steps panel, in the order they are
used: **Validate config** and **Show plan** side by side, **Rehearse (no
files)** under them, then **Run pipeline** with **Cancel** beside it.

| Button | Does |
| --- | --- |
| **Validate config** | checks the config (`cfg.validate()`) and fills **Issues (Validate)**, one row per problem: **Step**, **Field**, **Severity**, **Message**. Errors stop a run; warnings do not. The project, source, parallel, probe and reference settings are always checked, a step's own only while it is enabled |
| **Show plan** | fills the results table with `pipe.plan()`: what each step would do for each selected dataset ([The plan](#the-plan)). Nothing is run and nothing is written |
| **Run pipeline** | validates, plans, asks "Run *steps* on *n* datasets?" (**Run**, **Show plan**, **Cancel**; its *Don't ask again* box is the preference `ConfirmRun`, and **Run → Ask before running** turns the question back on; `confirmRun`), then runs every enabled step in order over the selected datasets (`EphysPipeline.run`) |
| **Rehearse (no files)** | not a plan: the steps do run, with `DryRun`, and write nothing; each reports what it would do in `dry run` rows. Sorting still writes its `settings.json` and `run_ks4.py` (into `kilosort4\dryrun`) and does not sort. No question is asked first |
| **Cancel** | stops the run at the next progress report, which can be in the middle of a dataset: that dataset is left unfinished and marked `canceled`. A blocking sort finishes first ([Progress and results](#progress-and-results)). The status line says "Canceling: the dataset in progress may be left unfinished (marked canceled)..." |

A red banner at the top of the Steps panel says "Sorting is in dry-run mode"
while the Sorting tab's **Dry run** box (`Sorting.DryRun`) is ticked: that box
stays ticked from run to run, and a run with it ticked only writes the
sorting run files. Closing the app during a run asks "A run is in progress
(*step i/n*). Closing cancels it: the dataset in progress may be left
unfinished (marked canceled)." (**Keep
running** or **Cancel run and close**).

When a run ends, the Run tab and the status bar say **Finished**, **Canceled**
or **Stopped by an error** (with the error's message: the run did not reach
its end).

A run that ends with datasets that failed shows "*k* of *n* datasets failed:"
with each one's step and message, and **Show results** / **Show log** buttons
(the Run tab's results table and its **Log**; `alertFailedDatasets`). A
failure of an action (not a dataset) reads "Could not *action* on *dataset*.",
the message, "Try: ..." and "Details: Run tab > Log" (`reportFailure`,
`AppDialog.failure`, see the [source map](#source-map)); an action that needs a scanned
project says the one message "No project is loaded. On the Project tab choose
the folder that holds your recordings (the project root) and press Scan." with
a **Go to Project tab** button (`alertNoProject`).

**Double-click** a row of **Issues (Validate)** to go to the setting it is
about: its tab is shown and the control scrolled into view, marked and
focused (`issueTarget`, `openSetting`; an issue with no control of its own
shows its tab). An issue about a CSD setting (`Signals.CSD_*`, including
`CSDNyquist` and `CSDNotch` for its potentials' filters) opens the Signals tab on
its **CSD** tab, at the control concerned (the **Method** list for a field with
none of its own).

The tab also always shows a diagram of the run beside the progress bars
([The run diagram](#the-run-diagram)) and the computer's load under the Steps
panel ([Resource use](#resource-use)).

The **Run** menu and the toolbar have the same commands, and **Run
pipeline** is Ctrl+R. Each step tab's **Run this step** runs just that step
over the selected datasets, even when it is switched off, here on the Run
tab.

A config with validation errors, or a plan with blocking rows (`checkRun`:
duplicate outputs, `error: ...`), stops the Run before it starts, with an
alert. **Scan** and **Refresh metadata** are off while it runs.

### The plan

**Show plan** puts one row per step and dataset in the results table (one per
file for Signals; Export's is `export:nwb`): **Step**,
**Dataset**, **Subject** and **Date** (the dataset's subject ID and the day it
was recorded, added by the app), **Key**, **Output** (the file or folder the step writes),
**Status** and **Note**. The status bar sums it up:
`Plan: N row(s), K blocking.`

| Status | Meaning |
| --- | --- |
| `ready` | will run; the note may say more, such as `cache present (reused when the settings match)`, that a dataset's trial pairing is not approved yet (Export), or that ICA comes before a local reference it does not clean ([Local reference](#local-reference)) |
| `ok`, `associated` | nothing to do: the probe fits; the Epsych2 session is already associated |
| `exists: skip`, `exists: overwrite` | the output exists; the step's **Overwrite** decides |
| `exists: skip (SkipExisting)`, `exists: will re-sort` | sorted output exists; **Skip datasets already sorted** decides |
| `skip: Kilosort4 queued`, `skip: Kilosort4 running` | a Kilosort4 run of the dataset waits in the queue or is going |
| `no recording files` | the folder holds no readable recording |
| `no probe`, `probe file missing`, `probe-channel mismatch` | the probe check (a mismatch: the probe has more sites than the recording has channels; channels switched off during recording are not one: their sites are left out, and the Note says so) |
| `behavior file missing`, `no session` | the associated session file is not there; none is associated and **Search** is off |
| `no extract file` | Export needs the Signals files, which are not there, and Signals is not part of this run |
| `duplicate output` | another dataset of the project writes the same file |
| `exists: new version` (transfer) | with **Copy outputs to** on, the dataset's folder at the destination already holds a copy: this Run's go to the version folder **Output** names (`<session>_v2`, ...). `exists: overwrite` and `exists: skip` say what happens to the files already there; `ready`: the folder is not there yet |
| `error: ICA` | ICA denoising is on and the dataset's recording must not be read yet: with *By hand*, its components were never reviewed, or a refit voided them; they were chosen on another model; with *Automatically*, a choice made by hand was voided by a refit and no suggestion replaces it; or its recording cannot be read from any sample, which the fit needs. The Note says which. Open **ICA components...** on the Artifacts tab, or turn ICA off |
| `error: ...` | the dataset cannot run: a setting that cannot apply to it (`error: LFP_Fs above the recording rate`), an output folder shared with another dataset, its sorted-output folder missing, a name that gives no unit identity, unit labels that would clash with another recording's, a copy destination that is the dataset's own folder |

Rows whose status starts with `duplicate` or `error` block the run. The full
list is in [Plan](EphysPipeline.md#plan).

<!-- wiki: ![The Run tab after Validate and Plan, with the run diagram and the resource monitor](images/app-run-plan.png) -->

### Progress and results

During a run:

- **Overall** shows how far the step underway is through its datasets
  (`spikes 2/3`: dataset 2 of 3), and **Current** how far it is on the
  dataset in hand. The line under them names the step, the dataset and what
  is being done, and on its right the time: the step's time left, from how
  far it is through its datasets, and the run's elapsed time (*about 3 min
  left in this step, then 2 more steps · 12 min elapsed*). Once the run's
  last step is under way its time left is the run's (*about 3 min left in
  the run*); before that the line says how many steps follow, since nothing
  tells how long they will take. No time left is shown until 1% of the step
  is done and 5 s have passed. The artifact detection a Sorting, Signals or
  Spikes step needs reports as that step, and the NWB export as the
  `export` step.
- The **Log** gets one timestamped line per event.
- The results table fills as the Run goes, one row per step and dataset:
  **Step**, **Dataset**, **Subject**, **Date**, **Status**, **Message**, **Output**,
  **Seconds**. A
  row shows at the pipeline's next progress event after it is recorded (the
  table is only touched when a row was added), and a row the Kilosort4
  monitor restates during the Run shows at once. Signals gives a row per
  file, Export one (`export:nwb`), and Behavior up to three: `behavior` (the
  match), `behavior:pairing` and `behavior:file`. The last Run's results stay
  in the table: the monitor goes on restating its background runs there.

| Status | Meaning |
| --- | --- |
| `done` | written |
| `skipped` | nothing to do: the output exists and **Overwrite** is off, the dataset has no recording files, or (sorting) it has no probe, a Kilosort4 run of it is queued or going, or it is already sorted with **Skip datasets already sorted** |
| `dry run` | what a dry run would have written |
| `launched` | a background Kilosort4 run started. The monitor turns the row into `done` or `error` when the run ends, adding the time it ran to **Seconds** |
| `queued` | a background sorting run handed to the monitor ([below](#queued-sorting-runs)); it turns `launched`, then `done` or `error` |
| `error` | failed on this dataset; the message says why. The run goes on with the next dataset |
| `canceled` | stopped by **Cancel**; for sorting also a run stopped with **Stop runs...** or dropped from the queue by **Stop queue** |

The probe and behavior rows carry their own statuses: `ok`, `no probe`,
`probe file missing`, `probe-channel mismatch` (probe); `associated`,
`matched (prefix)`, `matched (time)`, `ambiguous`, `unmatched` (behavior);
`approved`, `auto-approved`, `needs review`, `count mismatch`, `no trial line`
(behavior:pairing; `auto-approved`: approved just now by
[auto approval](#auto-approval)).

**Cancel** takes effect at the next progress boundary. A dataset it stops
in is marked `canceled`, and no half-written file is left: every output is
written to a temporary file and renamed only when complete. The rest of that
step's datasets are marked `canceled` (`not run`), and the later steps do not
run. Canceling does not stop the background sorting runs already
launched; while the sorting step waits for a free slot, it stops the wait.

**Background sorting runs** launched by a Run are handed to the same
monitor as the Sorting tab's
([Watching background runs](#watching-background-runs)) as each one starts.
The label under the log counts them, as in
`Background Kilosort4: 1 of 3 finished (1 running, 1 waiting to start).`,
where waiting to start means queued, or still in the Run's sorting step.
The label names the runs' sorter (`Background sorting: ...` when they are
by different sorters; the Sorting tab's sorter while none is followed).

**Needs attention.** When a Run ends without being canceled, the last lines
of the **Log** list what needs you, one line per dataset with the tab where it
is done, such as
`M1_260101_120000 - behavior:pairing: review the trial pairing (Trials tab)`.
The list shows at most 10 datasets and 3 things each and counts the rest; no
list means no row needs you. The results table has every row.

A sorting row whose `.bin` had values beyond its integer limits says how many
were clipped (`clipping: 5 of 8000 .bin values ...`), and the dataset is in
the list: large spikes may be distorted. The row's status does not change.

### Queued sorting runs

With **Queue the waiting runs; the Run goes on** ticked, the sorting step
does not wait for a free slot. It writes each dataset's run files and hands
the run to the background monitor; its result row says `queued`. The Run
goes straight on to its next step and ends without waiting, which leaves the
app free. The monitor starts each queued run, in order, as a slot frees
(with the working config's runs at once and GPUs, so raising **<sorter>
runs at once** drains the queue faster), and the row turns `launched`.
While a Run that waits for its own slots is under way, the queue waits until
it ends. **Stop queue** (beside the background-runs label under the log) drops the
queued runs that have not started (their rows turn `canceled`; their run
files stay); the runs already going carry on. Clean up refuses to delete
files while runs are queued.

**Closing with background runs.** With runs queued, closing the app asks:
**Keep the queue for next time**, **Drop the queue** (running the Sorting
step again writes and starts them) or **Cancel**. A kept queue is stored
per project root (the `KeptSortingQueue` preference: each run's dataset key
and the prepared run `launchSorting` starts). Once that root is next
scanned, the app lists the kept runs: those that can go back in the queue,
and those that cannot, with why (the dataset is no longer in the project, a
run file such as the `.bin` is gone, or its sorter is already queued or
going in its folder). **Queue them again** puts the first back in the queue,
where the monitor starts them as slots free; **Drop them** does not. When
none can go back, an alert says why instead. Either way the kept queue of
that root is then forgotten; the log names each run. Runs that are going
when the app closes carry on as processes, and the next launch follows them
again (the `KeptSortingRuns` preference): their log streams on, they take
slots, and one that ended meanwhile is logged as done or failed. A run that
has not ended but has no process left (the computer restarted under it,
`EphysDataset.sortRunProcesses`) is not followed; the log says so, and
sorting its dataset again finishes it.

### Stopping a run

**Stop runs...** (beside **Stop queue**, on while background runs are
going) stops runs that are going. With one run it asks for a confirmation;
with several it lists them (dataset, GPU, minutes running), all selected,
to pick from. Each chosen run's `ks4_status.json` (`si_status.json` for a
SpikeInterface sorter) is set to `canceled`
(`stopped by the user`) and then its processes are ended
(`EphysDataset.stopSortRun`: Python, conda and the launcher, found by the run
folder in their command line); the log says `[stopped]` and its row turns
`canceled` ("stopped before it finished"). What the sorter wrote so far
stays in the run folder. The freed slot goes to the next queued run, so
press **Stop queue** too to stop everything. Blocking runs cannot be
stopped: MATLAB waits for them.

### Copying the outputs elsewhere

**Copy outputs to** (under the steps) copies each dataset's outputs to
another folder while the pipeline runs, such as a share where the analysis
happens. The copies are laid out as the raw data is:
`<folder>\<subject>\<session>`, the dataset's recording folder below the
project root (its key), with each file's path below the dataset's output
folder kept (`kilosort4\params.py`). It is the config's `Transfer` section,
saved with it; see
[Copying the outputs elsewhere](EphysPipeline.md#copying-the-outputs-elsewhere).

| Control | Setting | Choices |
| --- | --- | --- |
| **Copy outputs to:** box and folder (**Browse**, the folder button, picks it) | `Enabled`, `Destination` | a full path; it is created when needed |
| first list | `Method` | **copy** (the outputs stay here too), **move** (once copied and checked, the outputs are removed here when the Run is over) |
| second list | `When` | **after each step**: each output as soon as its step has written it, while the next steps run; **after the run**: all of them once the Run is over |
| **If it is there:** | `IfExists` | **new version**: when the dataset's folder at the destination already holds anything, this Run's copies go to a new `<session>_v2` (`_v3`, ...), so the earlier copy stays whole; **overwrite**: the files already there are replaced; **skip**: they are left as they are and only the missing ones are copied |
| **Check each copy by SHA-256** | `Verify` | check each copy by its checksum (both files are read once more); off: by size and modified time |

What is copied: the files and folders each step recorded for a dataset (its
result rows' **Output**): the behavior file, the artifact cache, the sort
folder (without its hidden `.phy` cache; never the `.bin`), the derived
signals, the spikes file, the exports and the analysis figures, also when a
step kept an output that was already there (**Overwrite** off). The
dataset's manifest goes with them and is never removed. A background sort
is copied once it has finished (one that fails is not). The analysis report
over every dataset and the run record stay where they are.

The copying runs outside MATLAB, in the copy engine the Copy tab uses
(robocopy), so the Run never waits for it: it ends when its steps are done,
and the copies go on while the app is used. Each dataset has a `transfer`
row in the results, whose **Output** is its folder at the destination and
whose status follows the copies: `waiting` (for a background sort),
`queued`, `copying`, `copied` (a move, removed here once the Run is over),
`done`, `error`, `canceled`. The last row of the tab shows them all: a bar,
how much is copied, the rate and the time left, and the batch in flight, as
in `Copying outputs: 45%, 1.2 GB of 2.6 GB, 3 of 8 batch(es), 40.1 MB/s,
about 1 min left   SUBJ-1/SUBJ-1_260916_110907: signals (2 of 3 file(s))`.
The Run tab's button turns blue while they go.

**Stop copying...** (beside it) stops them after a confirmation: the files
being copied stop where they are, what is copied stays at the destination,
the rest is not copied and a move removes nothing more. While a move is
still going, a new Run is refused: the move would remove what the new Run
reads. Closing the app while copies go asks first: the files being copied
finish on their own, but nothing checks them or copies the rest. Running
again with **Copy outputs to** on copies what is missing.

With **move**, the outputs are removed here only once the Run is over and
only if they have not changed since they were copied. A sort folder moved
this way becomes the dataset's sorting folder (saved in its manifest), so
the Review tab, Export and the analysis read its units at the destination.

### The run diagram

The right side of the tab is split in two, 3:1: the progress bars, issues,
results and log keep the left three quarters and a diagram of the run takes
the right quarter. It draws every
step in execution order (Probe check, Behavior, Artifacts, Sorting, Signals,
Spikes, Export), in the Diagram tab's step colors, each with a line saying
what it does under the working config (with ICA on, the Signals line adds the
signals it denoises: *LFP + MUA ICA denoised*).

- The step underway is tinted, framed in its color with a pulsing ring, and
  shows `RUNNING`, its percentage, a moving bar, the dataset (*Dataset 2 of
  5: name*) and what it is doing; the diagram scrolls to it as the run moves
  on.
- Every step of the run has a percentage: how far it is through its
  datasets, (dataset − 1 + progress within the dataset) / datasets. Finished
  steps show `done` at 100 % with their result counts (done, in the
  background, dry run, skipped, to check, errors, canceled; a background
  Kilosort4 run moves from "in the background" to done or errors when the
  monitor sees it end), red when any row is an error.
- A cancel leaves its step at the percentage it reached and the later steps
  `not run`. Steps outside the run are dashed.
- With background sorting, Artifacts and Sorting run together, dataset by
  dataset: both are underway at once (the Sorting box says *each starts once
  its dataset's artifacts are found*), Artifacts is done once the last
  dataset's sort is being prepared, and the time left counts the two as one.
- The headline says which step of how many is underway (*Steps 3 and 4 of 5:
  Artifacts and Sorting* while the two run together) and for how long, or
  how the run ended.

Before the first run the diagram previews the ticked steps and follows the
checklist; afterwards it keeps the last run until the next one starts.

### Resource use

The **Resource use** panel under the Steps panel has a bar and figures for
each of:

| Row | Shows |
| --- | --- |
| CPU | all cores, as Task Manager counts them |
| Memory | memory in use, of the total |
| Disk | the busiest physical disk's active time, with the read + write rate over all disks |
| GPU | the busiest GPU's use and memory; `n/a` without an NVIDIA driver |

Tooltips give the detail (every GPU, say). A bar turns orange at 90 %. It
shows what limits a run: with a disk at 100 %, more workers will not help.
The sampling is done outside MATLAB by
[`resource_monitor.ps1`](../pipeline/resource_monitor.ps1), a Windows
PowerShell script launched at idle priority that opens the performance
counters once, keeps one `nvidia-smi` running in loop mode for the GPU, and
every 2 s overwrites one small JSON file in its own temporary folder;
together they use well under 1 % of one core. The app only reads that file
on a 2 s timer, and not at all while another tab is showing, so a busy
MATLAB never stops the sampling itself. The sampler starts the first time the
Run tab is shown (also by **Validate config**, **Show plan** and **Run pipeline**)
and runs until the app closes, which stops it (it also stops by itself when
MATLAB exits) and it deletes its folder; if no sample comes for 15 s, the app
starts a new one.

## Visualize

Any signal of the active dataset, with its spikes over it, read a window at a
time. Nothing on disk is changed: the artifact periods are only shaded here
(the manual ones are marked on the [Artifacts](#artifacts) tab's plot;
**Mark manual periods** opens it on the stretch shown here, with its Manual
periods window).

The tab loads the active dataset when it opens, and again whenever the active
dataset changes while it is open (`onPlotVisualization`). It finds what the
dataset has on disk with `EphysDataset.outputs`: the recording (when its files
can be read), the Sorting `.bin`, the Signals step's LFP / MUA / SPIKE / AUX / CSD,
the associated sorted units and the Spikes step's detected spikes. **Reload
data** finds them again after a run has written new files. While the tab is
hidden the plot keeps the dataset it shows; the status line then names both
datasets.

<!-- wiki: ![The Visualize tab: part of a recording, with its sorted units, detected spikes and TTL rows](images/app-visualize-traces.png) -->

The controls are in the panel on the left, but for the lanes drawn
(**Channels**, **Lanes**, **Shanks**, **Order channels by probe layout**),
which are in a row of their own above the plot, under the toolbar.

| Control | Meaning |
| --- | --- |
| Show | the continuous signal drawn, from the files this dataset has: *Recording* (as every step reads it), *Sorting .bin* (what Kilosort4 sorted: artifact periods filled, the common reference subtracted when one was on, from its JSON sidecar), *LFP* / *MUA* / *SPIKE* / *AUX* / *CSD* (the extract files), or *None (spikes only)*. The line under it says what the signal is (its band, its reference, the periods erased; for the CSD, its unit, method and depths: *CSD: current source density in uA/mm^3, positive = source: spline iCSD at the electrode sites*; on the every-N-um grid it gives the step each column used, *every 10 um* or *every 10 to 20 um (by column)*, and with bad channels *; 3 points estimated at bad channels' sites*). The CSD is listed as *CSD (1000 Hz, 24 points)*: its lanes are points, not channels (see the CSD rows below) The kind shown is kept from one dataset to the next |
| Channels, Lanes | recording channels to draw (`all`, or e.g. `1:16`, `1 3 5`; for a signal whose columns were kept or reordered, its columns are matched to recording channels through its `importOptions`); lanes shown at once |
| Shanks | as on the [Artifacts](#artifacts) plot: a toggle per shank of the probe (the dataset's probe, else a probe rule's or the config's default probe), filled in its shank's color with *Traces: By shank* (the plot's legend), else dark. A click hides or shows that shank's lanes, and the units and channels of the spikes' own lanes on it (by the unit's peak channel); one shank at least stays shown, and **All** shows every shank again. Channels off the probe (an AUX input) are always drawn. Without a probe the row says *no probe* |
| Order channels by probe layout | lanes by shank, top of the shank first, with a dotted line between shanks (`channelLayout`); the units' and channels' own lanes follow the same order. Off and grayed out without a probe, on by default with one. In either order, with a probe, a bar in the shank's color at the plot's left edge spans the lanes of each shank, labeled once per shank (*Shank 1*), whatever *Traces* is |
| Reference | the recording only: *As the pipeline (Artifacts tab)* (the config's common reference, `Reference.Mode`, over its good channels, as every step reads the recording, with the line noise and the dataset's chosen ICA components, when on, taken out in the Artifacts tab's **Denoise order**) / *None (as recorded)* (as stored: no line noise or ICA either) / *Common average (mean)* / *Common median* across the channels shown, taken on the recording as stored, so one reference at most is ever applied. The other signals carry their own |
| Band | a common EEG band (`SignalFilter.presets`): *Delta* 1-4 Hz, *Theta* 4-8, *Alpha* 8-13, *Beta* 13-30, *Low gamma* 30-60, *High gamma* 60-150, *Ripple* 150-250; or *Spike* 300-6000 (on the recording or the Sorting .bin: an LFP is sampled too slowly). Picking one sets High-pass and Low-pass to its edges; *Raw (no filter)* clears both, for the signal unfiltered. Typing a cut-off shows the band typed, else *Custom*. A cut-off at or above half the signal's sample rate is not applied (an LFP at 1 kHz: up to 500 Hz), nor is a High-pass at or above the Low-pass; the line under **Show** then says so in amber |
| High-pass / Low-pass, Filter order | a display filter on any signal (`filterContinuous`, zero phase); blank = off, both = band-pass. Each window is read with a margin so the filter settles. A new filter or reference rescales the traces |
| Remove offset | center each lane on its median in the window drawn |
| Spacing | the signal between neighboring lanes, in the signal's unit: the label reads *Spacing (µV)*, *Spacing (V)* for AUX, *Spacing (uA/mm^3)* for the CSD, and the scale bar says it |
| the CSD's lanes | one lane per point, labeled by the point (the channel at its site on the *at the electrode sites* grid). **Shanks** and **Order channels by probe layout** use the points' own shank and depth, so the lanes of an *every N um* CSD are in shank and depth order too. A CSD lane's color always matches its shank's button. **Channels** takes the recording channel under each point on the sites grid, and on any other grid the point's number in the list. Sorted units and detected spikes sit on their channel's lane when the CSD is at the sites; with no channel under the points they are drawn on lanes of their own, and **Draw on** is grayed out |
| Sorted units | ticks or waveforms, one color per unit (twelve colors, in probe order); *Units*: all but noise / good + MUA / good only, by phy's labels (else Kilosort4's); **Waveforms on every channel of the unit**: with *Waveforms* on *Their channel's lane*, each spike is recolored, in its unit's color, on every channel of the unit's footprint (below), not only on its peak channel |
| Detected spikes | ticks or waveforms, one color per channel |
| **phy** (under the Dataset box, right of **Next ○**) | opens the active dataset's sorted output in phy, as the [Sorting](#sorted-output) tab's **Open in phy** does; green once the sort is curated there, with the save time in its tooltip. After you save in phy, press **Reload data** to draw the units as phy left them |
| Draw on | *Their channel's lane* (a unit on its peak channel) or *Lanes of their own* (a raster lane per unit / channel after the traces). With *None* they always get their own lanes |
| Events: Draw, Lines | the digital-input events: *Over the traces* (a solid line at each onset, a dotted one at each offset, across the lanes), *Above the traces (TTL)* (each line as a TTL trace in a 16-pixel row of its own above the top lane), *Both* or *Off*; *Lines* picks the lines drawn (at first every line with an event). **Read events** reads them from the recording when nothing else has them, see below |
| Start, Window, Spacing | the view, which follows every pan and zoom; type to jump. Spacing is the voltage between neighboring lanes (the scale bar at the top right) |
| Plot, Colors | traces, or a heatmap of each bin's extreme per lane (color range ± Spacing) |
| Traces | trace color: **By shank** (the default: the Shanks buttons' and the Artifacts plot's colors; needs a probe, else black), a solid color (black, blue, red, green, magenta, orange, gray), or **By depth** (position on the probe, top first) / **By channel** (lane order) in the Colors colormap |
| Clip to lanes | off (the default): a trace larger than half the Spacing crosses into the neighboring lanes. Ticked: each trace is cut at its lane's edges, half the Spacing above and below its center (the spikes' waveforms recolored on it too, and the SVG). Traces only: the heatmap's colors stop at ± Spacing anyway |
| Shade artifact periods | orange (detected) and purple (manual), see below |
| Save view as SVG... | saves what the plot shows as an SVG of vectors, see below |
| Spectrum of a channel... | the power spectrum and spectrogram of one channel over the stretch shown, in a window that follows this plot ([SpectrumViewer](SpectrumViewer.md)). Click a lane to pick its channel (a faint blue band marks it; a second click lets it go), else the top lane's is taken. **F** over the plot takes the lane under the pointer |

The display settings are kept between sessions (the `VizOptions`
preference), all but the dataset, **Start**, **Spacing**, the event
**Lines**, the **Shanks** and **Order channels by probe layout**. Those two
follow the probe, as on the Artifacts plot: another dataset on the same probe
file keeps the shanks hidden and the order chosen; a dataset on another probe
starts in probe order, with every shank shown but those last hidden on that
probe. The shanks hidden are remembered for each probe, by the probe file's
name, across sessions (the `HiddenShanks` [preference](#preferences)), apart
from the Artifacts plot's.

**ICA denoising.** With ICA on, the *Recording* drawn *As the pipeline* has the
dataset's chosen components taken out of every window at ICA's place in the
**Denoise order**, as every step reads it, the line noise too when it is on;
*None (as recorded)* is the recording as stored, with neither. The ICA model is worked out first, once, under a progress
dialog (it can take minutes). For a dataset whose components were never
reviewed, with *By hand* (a run would stop on it), the traces are drawn
without ICA denoising: an alert says so, the status bar notes it, the
Reference box reads *As the pipeline, but WITHOUT ICA (not reviewed)* and the
line under the plot says *NOT ICA denoised: its ICA components were not reviewed
(ICA components... on the Artifacts tab)*, and the Artifacts tab's viewer says
*NOT ICA denoised (components not reviewed)*, for as long as that lasts. Pick
the components in **ICA components...** and the view follows. With
*Automatically*, the first read fits the model and the rules pick the
components. If that fit replaces the model an open **ICA components...**
window shows (an ICA setting changed since it opened), the window is closed,
its unsaved ticks dropped, and the status bar says so.

<!-- wiki: ![The same window as a heatmap, high-passed](images/app-visualize-heatmap.png) -->

**Reading.** The viewer ([`EphysTraceViewer`](../pipeline/EphysTraceViewer.m)
over an [`EphysTraceSource`](../pipeline/EphysTraceSource.m)) reads only the
window shown, with up to one window of margin on each side, and reduces each
lane to the min and max of every bin of about one pixel column. A draw
therefore costs about the same at any zoom and never scales with the
recording's length. The recording readers (Intan, Open Ephys, binary) all read
just those rows (`readWindowUV`); a reader without random access would be read a
`streamPlan` chunk at a time, the last chunks kept (up to 1.5 GB). A `.bin` is read with `fread`
and its min / max are taken on the stored integers; a `-v7.3` extract is read a
window of rows at a time with `h5read`, and a `-v7` one is loaded once. No file
is held open between reads. A view read at full rate is at most
`MaxReadSamples` (2^27 samples × channels, about 70 s of 64 channels at
30 kHz) wide; a wider one, up to the whole recording, is drawn from the
signal's envelope (below).

**Envelope.** For each signal it shows, the tab keeps an envelope
([`EphysTraceEnvelope`](../pipeline/EphysTraceEnvelope.m)): the min and max of
every channel over blocks of samples, at block sizes growing 4 times level by
level, down to a level of at most 4096 blocks. It is cached next to the
dataset's outputs, one file per signal (`<Name>_envelope_<what>.dat`: the
recording as stored, with the line noise removed, with the common reference or with ICA denoising, the `.bin`, each derived
signal; [file-formats.md](file-formats.md#signal-envelope-name_envelope_whatdat)),
and built the first time the tab shows the signal, in the background: a span of
the recording or `.bin` at a time on a thread of MATLAB's `backgroundPool`, a
derived signal (which `h5read` cannot read on a thread) a span per tick of a
timer. Each span is read through the same reader as the full-rate view, so the
reference and the `.bin`'s filled periods match, in pieces of at most 2^23
samples × channels. The status line says how far it is ("building the envelope
of Recording for wider views: 35%"); the plot can be used meanwhile. Another
signal or dataset stops the build (its partial file is deleted), and so does
closing the app; the next time the signal is shown the build starts again. Once
built, a view wider than one full-rate read is drawn from the coarsest level
with a block per pixel column or less (the status line says "drawn from the
envelope"), and the overview strip shows the signal. The Artifacts tab's strip
under its plot draws the recording as stored from the same file
(`<Name>_envelope_recording.dat`), and builds it there when it is missing; its
ICA lines come from a second file, `<Name>_envelope_components.dat` (*Where ICA
is active*, under [Artifacts](#artifacts)). The strip is an [`EphysTraceOverview`](../pipeline/EphysTraceOverview.m) on both
tabs. The envelope holds the
samples as stored, so a view wider than one read needs the display filter off
and the reference *As the pipeline* or *None*; with either set, the view stays
within one read and the status line says why. The cache is used only while its
fingerprint matches: the files read (sizes and modified times), the rows,
channels and rate, the reference and its channels, the ICA components taken out
*As the pipeline* (the choice, the ICA settings that decide the model, the
**Distance taper** and the channels fitted; not **Fit on**, **Max iterations** or, once components are
chosen, the suggestion rules, which keep the model and the choice), the line
noise's settings while it is removed, the TDT gain and stream and the Open Ephys
Record Node and stream while they are set, the
`.bin`'s scale, and the block sizes ([format](file-formats.md#signal-envelope-name_envelope_whatdat)). A `.bin` or extract written again is noticed within a second and
its envelope built again; a stale file is never shown. When the file cannot be
written (the output folder is on a drive that is not connected, or is
read-only), the traces are still drawn, up to one full-rate read wide, and the
status line says why the envelope could not be built. For 2 h of 64 channels at
30 kHz the file is about 140 MB (level 1: blocks of 1,024 samples; 2^24 blocks ×
channels at most, so no file passes about 170 MB), and its build reads the
recording once. The files are display caches: the [Clean up](#clean-up) tab
removes them (**Visualize's envelopes**, ticked by default; it lists the
Artifacts tab's *min / max envelope of the ICA components' activity* with the
others), and an envelope the
tab is showing whose file goes is noticed within a second and built again when
the tab next draws.

**Timing.** Row k of every signal is drawn at (k − 1)/Fs seconds on the
recording's clock, as sorted spike times and the artifact periods are; a bin is
drawn at its first sample. Zoomed in to one sample per bin, every sample is
exact.

**Speed.** A pan inside the margin only moves the axes limits. A zoom or a pan
past it draws again from the samples kept in memory (up to 2^26 samples ×
channels) and reads the disk only for rows it does not hold. Lanes of one color
are one line and each spike color is one line, so the graphics stay small
whatever the channel or unit count. Wheel turns faster than a draw are merged.
On the workstation (64 channels at 30 kHz, `.bin`), a pan inside the margin
takes about 40 ms, a voltage scale or lane scroll 40–90 ms, a zoom out to 60 s
about 0.3 s.

**Spikes.** *Ticks*: one per spike, drawn in the top half of its channel's lane
for sorted units and in the bottom half for detected spikes (so the two stay
apart), or across its own lane; ticks that would fall on one pixel column of one
lane are drawn once. Ticks are 2 points wide, edged in the plot's background
color and drawn in front of the traces, so they show on a dense trace.
*Waveforms*: on a trace lane the trace itself is recolored
over each spike's window, as phy's trace view does (a unit's template window,
at most −1 to 1.5 ms; a detected spike's `windowMs`). On its own lane (or with
no trace) the stored waveform is drawn: the detected snippet in µV, or the
unit's template (in µV when the sort has `bin_scale`, else scaled to the lane).
Waveforms in µV on their own lanes have a scale of their own, not Spacing:
twice the median of the units' template peaks (a channel's peak is the median
of its snippets' peaks), rounded up to 1, 2 or 5 × 10ⁿ µV between lanes, so
the median peak reaches 0.2 to 0.5 of the way to the next lane. The status
line gives it; Ctrl+wheel and **Taller** / **Shorter** scale it with the
traces, and **Auto scale** / **Reset view** pick it again. A template or
snippet spans about 2 ms, so its shape shows only zoomed in (about 20 pixels
in a 0.1 s window on a 1,000-pixel plot); in a wider window it is a vertical
stroke as tall as the spike.
With more than 4,000 spikes in view, or on a trace below 10 kHz, waveforms fall
back to ticks and the status line says so. A unit's *footprint* is its peak
channel and every other sorted channel where its template's peak to peak is at
least 25% of the peak channel's (`EphysTraceViewer.unitLayer`, from every
channel's template, `readSortedUnits(FullTemplates=true)`; the full templates
are let go once the footprints are worked out). Ticks stay on the peak
channel.

**Save view as SVG.** **Save view as SVG...** asks where (the folder used last,
else the dataset's output folder; `<Name>_<start>s.svg`) and writes the window
and lanes shown as vectors, for a figure (`EphysTraceViewer.exportSVG`): the
traces, one path per lane; each unit's or detected channel's spikes as one path
of its own, in its color, on top of the traces (ticks or waveforms, as drawn,
on every footprint lane when that is on); the event lines over the traces and
the TTL rows above them; the dotted lines between shanks, the shanks' bars and
labels, the scale bar, the
lane names and the time axis. Every path is cut at the window's edges. The
shaded artifact periods, the overview strip and the ticks' halo are left out;
a heatmap is saved as an image. From a script, `fig = v.exportFigure()` draws
the same into an invisible figure (`exportgraphics` it to another format;
delete it when done).

**Events.** The events come from the Signals step's extract (lines named and
their polarity applied as when the step ran), else from the dataset's events
file `<Name>_events.mat` (written by the Trials tab, a Signals run or **Read
events**), which gets the polarity of the dataset's `InvertedLines`. With
neither, **Read events** reads the digital inputs from the recording (for
some formats the whole recording) and keeps them in that file. An onset at
row r (t = r/Fs on the events' clock) is drawn at (r − 1)/Fs, on the sample the
line turned on; an offset at the first row after the last on row. Markers that
would fall on one pixel column are drawn once.

**Interaction.** The **?** button at the right end of the toolbar opens a
small window listing these; it can stay open beside the plot. With the pointer
over the plot (as on the [Artifacts tab's plot](#artifacts) wherever both
plots have the action):

| Input | Action |
| --- | --- |
| wheel | zoom time about the pointer |
| Ctrl+wheel | scale the voltage |
| Shift+wheel | scroll the lanes |
| drag | pan time and lanes |
| ← / → | pan a quarter window; Ctrl: a whole window |
| Shift+← / → | zoom time out / in |
| Page Up / Page Down, P / N | the previous / next window |
| ↑ / ↓, + / − | scale the voltage |
| Shift+↑ / ↓ | scroll the lanes |
| Home / End | the recording's start / end |
| A, R | auto scale; reset the view (2 s from the current start, top lane, auto scale) |
| S | shading on / off (**Shade artifact periods**) |
| H | fold the toolbar and the lanes' row away, so that the plot takes their height, and bring them back (**Hide controls** / **Show controls**) |

The toolbar above the plot does the same with buttons, icons whose tooltips name
them and their keys, in pairs (**Page back** and **Page forward**,
**Zoom in** and **Zoom out**, **Taller** and **Shorter**, **Auto scale** and
**Reset view**). **Hide controls**, at its right end after **?**, folds the
toolbar and the lanes' row under it away; **Show controls**, then at the
right of the status line, brings them back (not saved). The
strip under the plot shows the whole recording, the view as a blue box, the
spike rate of the layers shown and the artifact periods, and, once the envelope
is built, the signal itself: for each pixel column the median, over the lanes'
channels, of each channel's min and max about its own median, scaled so a
typical column spans 40% of the strip (a large excursion, such as an artifact,
reaches its edge). Click or drag in it to center the plot there.

**Stepping through events.** At the right end of the toolbar, before the
**?**, a box picks an event line (each listed with its number of onsets; at
first the dataset's trial line, else the first line with an onset), and
**<** / **>** show its previous / next onset, a quarter of the way into the window,
the window keeping its width. The status line then says which onset it is
(`InTrial onset 12 of 240 at 95.3121 s`), or that there is none that way.

**Artifact overlays**: orange = the Artifacts tab's **Detect / Preview**
intervals of the plotted dataset (the detector a run uses, over the whole
recording), while its detection settings, bad channels, reference channels and ICA
components are still the ones the preview ran with; otherwise the automatic detection the last run used
(`<Name>_artifacts.json`, read with the plot: what was erased from the
processed files), and the status line says which. For the last run's periods
it also says whether the current settings would detect the same ones
(`EphysPipeline.cachedDetection`: the file's fingerprint against the one the
current settings give, nothing detected): *with the current settings*, or
*with other settings* (Detect / Preview shows what the current ones find).
It cannot tell while automatic detection is off (a run then erases none of
them) or while a common reference is on whose left-out channels were never set
(the first referenced read suggests them). With neither, none is
shaded and the status line says why. Nothing is detected on the displayed
data. Purple = manual periods. The artifact status line counts both and says where a run
erases the manual periods: in the `.bin`, and in the signals too while the
Signals tab's *Erase the artifact periods first* is ticked. **Mark manual
periods (Artifacts tab)** opens the Artifacts tab's plot on the stretch shown
here (from its start, at most the plot's widest window: 10 s or more, see
*Zooming out past the signal shown* under [Artifacts](#artifacts); *Go to (s)* there) and its Manual periods
window with **Mark artifacts** on, where the periods are added, removed and
cleared; with a plot of another dataset than the active one it just opens the
tab and the window. Manual periods are written to
the dataset's manifest, so they survive a rescan and a restart.

## Review

Summarizes a sorted-output folder (the folder holding `params.py`): its units
per shank and label, their spike counts, rates, quality metrics, positions and
waveforms. Any sorter's output reads, as long as it is in phy's files:
Kilosort4's, a SpikeInterface sorter's (written in Kilosort4's layout, see
[Sorting](#sorting)) or a phy-curated copy of either. It reads the output as
saved and changes nothing but the unit notes. Every cluster is shown,
`noise` included. A folder
that belongs to the active dataset (under its folder or output folder, or its
pinned sorting folder) is read with `EphysDataset.readSortedUnits`, so units
carry their full labels (`su042_1255_260908T1039`, see
[Unit labels](#unit-labels)); any other folder, or a
dataset whose name does not match `Project.NamePattern`, is read with
`readPhyUnits` and its labels are only `<class><id>`.

<!-- wiki: ![The Review tab with a unit selected](images/app-review-tab.png) -->

- **Datasets** (across the top, beside the loaded sort's **Summary**): one
  row per dataset the other tabs' **Dataset** boxes list (the ticked
  datasets, every one when none is ticked; never an unticked one), the active
  dataset's row selected. A click on a row makes that dataset active, here
  and on every other tab, but reads none of its sort: press
  **Load dataset** for that. Its columns show where each dataset's sorting
  stands, so you can see which have been curated without opening them:

  | Column | Shows |
  |---|---|
  | Dataset | its name |
  | Sorter | the sorter of the sort in use (the run's `settings.json`, else the folder's name); `missing` for a pinned folder that is not there, `-` for none |
  | Units, Good, MUA | the sort's clusters, and how many are labeled good and mua: phy's labels once curated (`cluster_group.tsv`), else the sorter's (`cluster_KSLabel.tsv`, `cluster_SILabel.tsv`), as the units table shows them |
  | phy saved | when phy last saved there (`cluster_info.tsv`, which phy writes on every save, else its `cluster_group.tsv`); `opened` when phy opened the sort but saved nothing; blank when phy has not touched it |
  | Sorts | how many sorts the **Sort** list has, filled in once the tab has shown the dataset (counting them walks its output folder) |

  A header click sorts the rows and is kept, like the other
  [sorted tables](#sorted-tables); it never changes which dataset a click
  picks. The project may be on a slow share, so each dataset's sort is read
  once, and only while the tab is open (until then a row shows its name
  alone); a row is read again when its sort in use changes, when the tab
  shows that dataset or is opened again on it (so a save in phy shows),
  after **Open in phy** and **Use this sort**, when a sorting run starts or
  ends, and every row after a scan.
- **Load dataset** (the first button below the table) reads the active
  dataset's sort and shows its summary, units table and plots. Nothing is
  read on its own, since a large sort on a share takes a while: when the
  tab opens, when you click a row, or when the active dataset changes
  while the tab is open, the folder field and the summary name the sort
  **Load dataset** would read, and the plots are cleared. That sort is
  the one the row's **Sort** cell picks, else the dataset's own: the
  folder pinned with **Use folder...** on the Sorting tab, else the run
  folder of the config's **Sorter** (`kilosort4`, or `si_<sorter>`), else
  its most recently changed sort. A dataset without sorted output clears
  the tab, and so does one whose hand-picked sorted-output folder is not
  there now: the tab says so, no other sort stands in for it (the
  folder field is emptied, or names the missing folder), and
  **Load dataset** is off.
- **Sort**: every sort the active dataset has, to review any of them. Its
  own comes first, marked **in use** (the one Export and the analysis
  read), then each other folder under its output folder that holds a sort
  (`spike_clusters.npy`): `kilosort4`, `si_<sorter>` for each
  SpikeInterface sorter run, a [sort sweep](EphysDataset.md#unit-quality-metrics)'s variants, a
  copy. Each item names the folder (relative to the output folder;
  **pinned** and the full path for a pinned folder elsewhere), its sorter
  (the run's `settings.json`, else the folder's name) and its number of
  units. Choosing one picks it for review only (press **Load dataset** to
  read it): it changes nothing the other steps read. With a pinned folder
  that is not there, the list still offers the others.
- **Refresh** (beside **Load dataset**): reads the active dataset's row of the Datasets
  table, the **Sort** list and the sort shown (summary, units table, plots)
  again, and keeps the selected unit when the sort still has it. For after
  phy saved or a sorting run finished. With nothing shown, or the folder
  gone, it looks for the dataset's own sort again, without reading it.
- **Use this sort** (beside **Refresh**): makes the sort shown the active
  dataset's sorted output, as **Use folder...** on the Sorting tab does,
  so Export, the analysis, Visualize's units and phy from the Sorting tab
  read it, and the list marks it **in use**. The folder is pinned to the
  dataset (saved in its manifest), except the run folder of the config's
  **Sorter**, which is the auto association: for it the pin is cleared, as
  **Use auto** does. A folder from **Browse** / **Load** that is not one
  of the dataset's sorts is used only after you confirm. The button is off
  while no sort is shown or the one shown is already in use.
- **Browse** (the folder button after the field) / **Load** accept any sorted-output folder, a dataset
  folder or a `kilosort4` folder (the folder itself, else its `kilosort4`
  subfolder); one that is not among the dataset's sorts is added to
  **Sort** as **other**. **Open folder in explorer**, **Open in phy** (green, **Open in phy (curated)**, for a sort curated in phy).
- **Phy command** (below them): the command every **Open in phy** or **phy**
  button runs; preference `PhyCmd`, not part of the config. Blank = the `phy`
  executable of the `phy` conda env, found in the conda install that holds
  the Sorting tab's Python exe, the one `CONDA_EXE` names, or
  `%LOCALAPPDATA%\miniconda3`, `%USERPROFILE%\miniconda3` or
  `%USERPROFILE%\anaconda3`; else `conda run -n phy phy`. phy is started in
  the sorted-output folder with `pushd` and delayed expansion, so a folder
  whose path holds `&` or spaces, or a UNC folder, works.
- **Summary** (beside the Datasets table; it scrolls): the dataset key and label form (or the folder and why labels
  are short), the sorter and where the groups come from (curated in phy,
  Kilosort4's `KSLabel`, or a SpikeInterface sort's `SILabel`: good / mua by
  the good-unit criteria), Fs, the sorted time (**Sorted:** its length and
  span), channels, shanks, unit counts by label, total spikes, mean rate
  over the sorted time, units per shank.
- **Units table**: Unit, Group (phy's `cluster_group.tsv` when present, else
  `cluster_KSLabel.tsv`, or a SpikeInterface sort's `cluster_SILabel.tsv`), Shank, Ch (the peak channel's native name, else its
  recording channel number), X / Y (µm, the template center on the probe),
  #Spk, FR (Hz), Amp, Cont%, **QC** (meets the criteria: yes / no), the
  metrics it judges (ISIv: ISI violations ratio, Pres: presence ratio,
  Cutoff: amplitude cutoff, SNR), **Notes**. The quality metrics are
  computed when the sort loads ([`EphysDataset.unitQuality`](EphysDataset.md#unit-quality-metrics):
  the active dataset's sort with SNR from the recording's noise; any other
  folder without SNR, from the length of the `.bin` its `settings.json`
  names) and cached in the sort folder's `quality_metrics.json`; the
  Summary says how many units meet the criteria, or why the metrics could
  not be computed. Clicking a row focuses the plots, whose titles show the
  unit label; **Show all units** clears the focus. The table scrolls
  sideways. Click a header to sort: the sort is kept for every sort loaded
  and the next session, and right-click → **Clear sort** returns to cluster
  order ([Sorted tables](#sorted-tables)). Rows are matched to units by the
  cluster id, so a click, a note and the selected row reach the right unit
  in any order.
- **Shanks** (the row above the table): a button per shank of the sort, as
  the Artifacts plot's **Shanks** row, in the same shank colors. Click one to
  hide or show its shank's units in the units table, the units-per-shank,
  firing-rate and amplitude plots (the last one shown stays on; the plots'
  subtitles say *on shank 1*). With two shanks or more, **All** shows every
  shank again. The Summary still counts every unit. A focused unit on a
  shank you hide is let go. The row keeps its selection when the next sort
  shown has the same shanks and its dataset the same probe file (its own,
  else a probe rule's or the config's default probe); a different probe shows every shank
  again.
- **Good-unit criteria** (above the table): ISI ratio <, Presence >, Cutoff <,
  SNR >, Drift <, Rate > (blank = not applied), the config's
  `Sorting.Quality` (default 0.5, 0.9 and 0.1 for the first three, the
  Allen Institute's thresholds). Editing one judges the loaded units again at
  once, without computing their metrics again.
- **QC report**: writes the loaded sort's unit-quality page,
  `quality_report.html` in the results folder ([`writeUnitQualityReport`](EphysDataset.md#unit-quality-metrics):
  the criteria, a histogram per metric, a row per unit with its failed
  metrics marked, the good units first, each good unit's mean waveform with
  its firing rate over the recording under it), and opens it in the browser.
  In the firing-rate strip, shaded stretches hold no spikes: look there for a
  unit that fades in or drops out. Click a column header on the page to sort
  the table by it.
- **Notes**: the one editable column. Typing a note saves it at once to
  `cluster_notes.tsv` next to the sort (`EphysDataset.writeUnitNotes`), the
  file phy uses for a `notes` label, so the `notes` of the units
  `readSortedUnits` returns and `unitTable` carry it. A note that
  cannot be saved is put back, with an alert. So is a note typed while a sort
  of the shown folder is running, or after its `spike_clusters.npy` changed
  since the sort was loaded (sorted again, or saved in phy): a unit number may
  then mean another unit. Press **Refresh** and type it again.
- **Plots**: the selected unit's inter-spike interval histogram (intervals up
  to 50 ms in 0.5 ms bins; those under the 1.5 ms refractory period in red,
  and the subtitle gives their share of all intervals) and autocorrelogram
  (±50 ms in 0.5 ms bins, as the rate in Hz of the unit's other spikes at each
  lag from one of its spikes; the refractory period is shaded and a dashed
  line marks the unit's mean firing rate, the level of no correlation); both
  ask for a unit when none is selected. Below them, amplitude vs time (at
  most 30,000 spikes, over the sorted time). Under the unit on its shank,
  smaller: units per shank (each shank's number in its color) and firing
  rate per unit (each bar in its shank's color). The shank colors are the
  Artifacts plot's and Visualize's *By shank*.
- **Waveform on plots** (the row above the interval and autocorrelogram
  plots): lays the selected unit's waveform on its peak channel over the
  interval, autocorrelogram and amplitude plots, in a box over a pale ground.
  It is **Off** by default.
  - **Mean** draws the mean (red), **Subsample** the spikes (thin blue lines;
    as many as the count beside Spikes under the shank plot, the same ones),
    **Mean + subsample** both. The box is captioned with the channel and the
    mean's peak-to-peak amplitude.
  - **at** puts the box at a compass point of each plot: North is the top edge,
    East the right, and so on round to North-west, with **Center**.
  - **scale** sizes the box: 1x is a third of the plot's width and height,
    0.25x to 3x.
  - It draws from the spikes the shank plot read, so changing it never reads
    again. Without the sorted `.bin` the template is drawn instead, whatever
    the mode.
- **Unit on its shank** (the large plot on the right): the selected
  unit's spikes at every site of the shank it was detected on (its peak
  channel's). Each site is drawn where it sits on the probe
  (`channel_positions.npy`) and labeled with its channel. The peak channel
  is drawn in red, and a scale bar gives amplitude and time.
  - **Spikes** draws the spikes as thin lines. The number beside it is how
    many to read, picked at random (the same ones each time).
  - **Mean ±** adds their mean with an error band: **SD**, **SEM** or
    **none**.
  - The spikes are cut from the sorted `.bin` (`params.py`'s `dat_path`) by
    [`EphysDataset.readPhyWaveforms`](EphysDataset.md#reading-sorted-units).
    They are prepared as Kilosort4 saw them, referenced and high-passed but
    not whitened, in the templates' units (µV when `settings.json` has
    `bin_scale`).
  - A unit's spikes are read once. Changing Spikes, Mean or the band redraws
    without reading again; changing the count reads again.
  - Spikes, the count, Mean ± and the band are kept between sessions
    (preference `ReviewShankOptions`).
  - When the `.bin` is not there (a Clean up removed it, or its disk is not
    connected), the unit's template is drawn in its place. The subtitle says
    so, and the status bar names the file.
- **Plot in new figure** (under the units table): draws the selected units
  in a new MATLAB figure, each on its own shank, side by side. Pick more than
  one row with Ctrl+click or Shift+click; they are drawn left to right in
  the order the table shows them. With no row selected, it draws the unit
  the plots focus on. Each unit is drawn as **Unit on its shank** draws it:
  every channel on its shank, with the Spikes, count, Mean and band set
  above that plot. Save or export the figure with its own File menu or
  toolbar.

<!-- wiki: ![The units table scrolled to Notes](images/app-review-notes.png) -->

Firing rates are spike counts over the **sorted time**: from Kilosort4's
`tmin` to `min(tmax, the recording's end)` (the run's `settings.json`; 0 and
the end by default). The recording's length is the active dataset's when the
folder is its sort, else that of the `.bin` the settings name; only when
neither is known does the last spike end the span, and the summary says so.
The units struct also carries `ksChannel` (the peak
channel among the sorted channels), `channel` (the 1-based recording channel),
the peak site (`peakX`, `peakY`) and the class and identity fields.

### Unit labels

Every sorted unit read through a dataset carries a label that names its
recording as well as its cluster, so a unit taken out of its file still leads
back to the recording ([details](EphysPipeline.md#unit-labels)):

```text
su042_1255_260908T1039
|  |   |    `------- recording start, to the minute (yyMMdd T HHmm)
|  |   `------------ subject
|  `---------------- cluster id, at least 3 digits
`------------------- class: su (phy "good") | mua | noise | uns (unsorted) | other
```

The subject and the start come from the dataset name through the
[name pattern](#name-pattern-and-token-columns): with the default pattern,
`SUBJ-ID-1255_260908_103949` gives the subject `SUBJ-ID-1255`; with
`SUBJ-ID-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}` it gives `1255`, and the
label above.

- A dataset whose name does not match the pattern cannot label its units:
  the Export step refuses to write them (plan status `error: unit identity`).
- Two recordings of one subject that start in the same minute would share
  labels: the plan marks them `error: unit label collision`.
- A folder browsed to here that does not belong to the active dataset, or a
  dataset whose name does not match the pattern, gets short labels (`su042`)
  on this tab.

<!-- wiki: To gather units across recordings into one table, see [Loading outputs](Loading-Outputs#all-units-in-one-table). -->

## Synthetic

This tab exists to create ground-truth data for testing the accuracy of the
pipeline and of the analyses that follow it, above all the time-locked ones.
The data is deliberately unrealistic: every signal is a simple shape the
designer sets, so the correct answer is known exactly. Running the pipeline
and the analyses on the synthetic recording and comparing their results with
the design shows whether, and how well, they recover what was put in.

It designs, previews and writes one synthetic dataset with
[`makeSyntheticRecording`](../pipeline/makeSyntheticRecording.m): a
recording, its Epsych2 session, ground-truth sorted output and a manifest.
The neural signals are a [`SyntheticDesign`](../pipeline/SyntheticDesign.m);
the events they follow come from the built-in AM-detection task, drawn from
the seed (the six lines of the lab's rig). It is not a pipeline step.
**File → Create synthetic test project...** writes a whole project instead
([Synthetic test project](#synthetic-test-project)).

<!-- wiki: ![The Synthetic tab after Preview](images/app-synthetic-tab.png) -->

**Built-in task**: **Trials** and **Scenario**, as in
[Synthetic test project](#synthetic-test-project).

**Recording**: format (the Intan layouts, the binary format, or an Open Ephys
session in the Binary, Open Ephys or NWB format), **Fs**, **Channels**,
**Seed** (the same seed and settings give the same data), **Subject**, **File
(s)** per `.rhd` file, **Noise (uV)** (the RMS of the white noise on every
channel), **Sine (uV)** (a 2 Hz sine on every channel, 0 = off), **Sorted
output** and **Artifacts** (a 150 ms noise burst and a 400 ms step that
saturates the ADC). The sine stands in for the ongoing LFP: the artifact
detector's threshold follows each channel's running RMS, and over white noise
alone it would flag every spike and evoked potential. Spike filtering removes
the sine, and an average over trials at random phases cancels it. A synthetic
probe is written with the dataset as `<Name>_probe.json`; the signals do not
depend on it.

**Units (spikes)**, one row per unit. A unit fires as a Poisson process (2 ms
dead time) at **Baseline (Hz)**, a fixed waveform (a negative Gaussian trough
of **Amplitude (uV)**, sigma 0.2 ms) on its **Channel** only. When **Event**
names a line, its rate is baseline × **Gain** from **Latency (ms)** to
Latency + **Duration (ms)** after every **Edge** (onset or offset) of that
line: a step up (Gain above 1), down (below 1) or to silence (0).
**Parameter** scales the response by an Epsych2 trial parameter: the rate is
baseline × (1 + (Gain − 1) × v), v the trial's value normalized to 0..1 over
the session. Events outside any trial respond fully. Above the table, **Add unit** and
**Remove** (the selected rows); at the right, apart from them since they replace
both tables, **Built-in design** (makeSyntheticRecording's
default for the channel count: units spread over the channels, half of them
×5 from 20 to 220 ms after Stim's onset, the third silenced from 0 to 500 ms,
and an evoked potential) and **Clear**.

**Evoked potentials (LFP)**, one row per potential, each locked to a line's
edges: a raised-cosine deflection of **Amplitude (uV)** (signed) that starts
**Latency (ms)** after the **Edge** and lasts **Duration (ms)**, peaking
halfway through, on **Channel** (NaN = every channel). **Parameter** scales
the amplitude as for units. **Add evoked** and **Remove** (the selected rows)
edit the list.

**Output**: **Folder** (blank: `<project root>_synthetic` next to the
project), **Load design...** / **Save design...** (JSON,
`SyntheticDesign.save` / `load`).

**Preview** runs `makeSyntheticRecording` with `PreviewOnly=true`, the same
options Generate passes, so it shows the spikes that are then written:

- the lines and every unit's spikes over **From (s)** for **Span** s,
  artifacts shaded, a linked unit's ticks in its line's color;
- the **Unit** box's unit: a raster around its event's edges (up to 150
  events) and a PSTH, the model's rate dashed. A unit with no event is shown
  around the trial line's onsets;
- the **LFP** box's evoked potential on its channel (the first, when on every
  channel) around up to 20 of its events: single events gray, their mean
  black, the model's mean dashed. The gray single events are drawn with fresh
  noise each time, so only their mean and the model match what is written.

The generator seeds MATLAB's random numbers with **Seed** and puts the
caller's generator back afterwards.

**Generate...** checks the design against the task's lines and parameters,
confirms the folder and the size, and writes
`<Folder>\<Subject>\<Subject>_<yymmdd>_<HHmmss>` (Open Ephys formats:
`<Subject>_<yyyy-MM-dd>_<HH-mm-ss>`), named from the recording's start, two
minutes ago. A folder that already holds a synthetic dataset is replaced only
after a second confirmation; another non-empty one is refused. A dataset
written under the project root is scanned in at once and made active; during a
run it is not, so scan the project once the run has finished. Every
dataset also holds `<Name>_synthetic.json`: the seed, the scenario and the
design.

The same from the command line:

```matlab
D = SyntheticDesign();
u = SyntheticDesign.newUnit("tone", "Stim");             % x 4 from 15 to 215 ms after Stim onset
u.Parameter = "Depth";                                   % grows with the AM depth
D.Units = u;
D.LFP = SyntheticDesign.newLFP("Stim");                  % -100 uV from 10 to 70 ms, every channel
T = makeSyntheticRecording("D:\scratch\SYN-01_260101_120000", Subject="SYN-01", Design=D);
```

The settings and the design are preferences.

---

## Clean up

Frees local disk space once datasets are preprocessed, or removes what chosen
preprocessing steps wrote so they can be run again. It is not a pipeline
step and nothing in the config drives it; it acts on the datasets selected on
the Project tab (the ticked rows, else all), which the top of the tab names:
`Acts on the 3 dataset(s) ticked on the Project tab (of 12).` A raw
recording, Kilosort4's filtered copy of it and the `.bin` Kilosort4 sorts are
each about the size of the recording, the Visualize tab's envelopes up to about
170 MB per signal shown, and the outputs need none of them. The
tab lists every local file of the datasets, says which could go and why, and
removes the ones left ticked, after a confirmation.
The rules live in [`planLocalCleanup`](../pipeline/planLocalCleanup.m) and
[`runLocalCleanup`](../pipeline/runLocalCleanup.m), which can be called
without the app:

```matlab
P = EphysProject("D:\EPHYS\SUBJ-ID-1255");  P.refresh();
T = planLocalCleanup(P.Datasets, Remove=["sorter_copy" "bin"]);   % the preview: nothing is changed
T(T.Action == "remove", ["Dataset" "What" "Bytes" "File"])
R = runLocalCleanup(T);                                            % deletes the "remove" rows
R(R.Status ~= "removed", ["File" "Status" "Message"])              % anything left in place
```

`Remove` takes `"raw"`, `"sorter_copy"`, `"bin"` and `"envelope"` (the
default) and the step names below. Set a row's `Action` to `"keep"` to leave its file in
place; `Method="recycle"` or `Method="move", Destination=` choose how the
files go. For a move, [`cleanupMoveTargets`](../pipeline/cleanupMoveTargets.m)
previews where each file would land and what is already there, and
`IfExists=` (`"skip"`, `"overwrite"` or `"version"`) says what to do then:

```matlab
M = cleanupMoveTargets(T, "E:\removed", IfExists="version");   % nothing is changed
[T.File(M.Taken ~= "") M.Taken(M.Taken ~= "")]                    % the files already there
R = runLocalCleanup(T, Method="move", Destination="E:\removed", IfExists="version");
```

<!-- wiki: ![The Clean up tab after Preview](images/app-cleanup-tab.png) -->

**Free space (the outputs stay)**, each with its own tick box, all ticked by default:

| Kind | Files | Condition |
| --- | --- | --- |
| Raw recording files | the recording files the Copy tab copied into the session folder (for Open Ephys, everything under its Record Nodes), as listed in its `session_manifest.json` | each file's source, as recorded there, is another file than the local one and still exists **with the same size and modified time** (to 2 s). A file changed here since it was copied, such as the labels of a sort that came with the recording and was curated here in phy, is kept. A recording not copied by the Copy tab has no known source and is always kept, as are the session files of an Open Ephys dataset that is one part folder of several |
| Kilosort4's filtered copy of the recording | `temp_wh.dat` under the dataset's `kilosort4` folder or its sorted-output folder | none; the sorted units do not need it, phy's trace view does |
| Sorting input .bin | the dataset's `BinFile` (`<Name>.bin`, or `<Name>_ks4.bin` beside a binary-format recording's own `<Name>.bin`) + its `.json` in the output folder (or in the Sorting tab's **Bin folder**, `Sorting.BinDir`, when one is set; only these two files are listed there, not the folder), written by `toBin` for Kilosort4 to sort | never the data file of a binary-format recording |
| Visualize's envelopes | `<Name>_envelope_<what>.dat` in the output folder: the min / max of each signal the [Visualize](#visualize) tab has shown ([Signal envelope](file-formats.md#signal-envelope-name_envelope_whatdat)), and a build's leftover `<Name>_envelope_<what>.dat.<token>.partial` | none for a finished one: a display cache, built again when the tab next shows the signal. A partial file goes only once it is an hour old (a build MATLAB left); a newer one may be being written, by this app or another MATLAB, and is kept |

**Remove what a preprocessing step wrote**: one tick box per step that writes
files, none ticked by default. Everything the step wrote goes, to run it again
or drop it:

| Step | Files |
| --- | --- |
| Sorting | the whole sort run folders, `kilosort4` and `si_<sorter>` for each SpikeInterface sorter (the sorted units with their phy curation and unit notes, run files, logs, the sorter's copy of the recording) and `<Name>.bin` + `.json`. A sorted-output folder chosen by hand (Sorting tab, **Use folder...**) was not written by the step and is kept |
| Signals | the derived-signal `.mat` files (`<Name>_extract*.mat`) |
| Spikes | the spikes `.mat` (`<Name>_spikes.mat`) |
| Behavior | `<Name>_behavior.mat` and the digital events cache `<Name>_events.mat` |
| Artifacts | the artifact-interval cache `<Name>_artifacts.json` |
| Export | the NWB file (`<Name>.nwb`) and its nwbinspector report (`<Name>_nwbinspector.json`) |

A `.mat` output is recognized by the variables it holds (as `DatasetOutputs`
does), so outputs with a configured suffix count too, and the config's
Signals, Spikes and Export output folders are searched for the datasets'
outputs. Unfinished outputs that a failed write left (`~<name>.partial.mat`)
go with their step. The probe step writes no file. What the dataset manifest
records (probe, exclusions, manual artifact periods, trial pairing) is not a
file and stays.

**Always kept**: the outputs of the steps not ticked, the dataset manifest,
the copy record (`session_manifest.json`, the robocopy log), the Epsych2
session file, the clean-up record, the files another recording wrote into a
shared output folder (a `.mat` whose provenance names another dataset or
recording folder, see [DatasetOutputs](DatasetOutputs.md#discovery); the
`.bin` and the `kilosort4` folder when the `.bin`'s sidecar names another
recording folder) and any other file. Nothing on the source is touched.

**Removed files go**, a choice that applies to the preview as it is
(changing it keeps the preview):

| Choice | What happens |
| --- | --- |
| Delete permanently (default) | deleted for good: the space is free at once |
| Move to the Recycle Bin | each file goes to the Recycle Bin of its drive, from where it can be restored; the space is freed only when the bin is emptied. Windows keeps a file there only on a local fixed drive whose bin is not set to remove files at once, and only when the file fits the bin's **Maximum size** (the bin's Properties; by default about 5% of the drive); otherwise it would delete the file for good without asking, so such a file is **skipped** instead. Afterwards each file is looked up in the bin, and one not found there is reported. Windows only |
| Move to a folder | each file goes to `<folder>\<dataset key>\<its path in the dataset's recording or output folder>`, so a dataset keeps its layout (the `kilosort4` folder included). **If a file is already there** decides what happens when that place already holds a file (below). Between drives a file is copied, the copy's size checked, and only then the local file deleted. The folder may not be inside the project or output root, where a scan would find the files again |

For a move, the preview checks the folder: the files already there are
listed in an extra **In the folder** column (with the size and date of the
file there) and counted in the line above the table. **If a file is already
there** says what the move does with them:

| Choice | What happens |
| --- | --- |
| Skip it (it stays here) (default) | the file is not moved: it stays where it is, and the one in the folder is left as it is |
| Overwrite the one there | the file replaces the one in the folder. The one there is first renamed aside and deleted only once the new one is in place; if the move fails it is put back. A folder of the file's name is never replaced: that file is skipped |
| Keep both: new version folder | every file of that dataset goes to a new folder `<folder>\<dataset key>_v2` (or `_v3`, ..., the first that does not exist) instead, keeping its path, so a set of files such as a `kilosort4` folder stays whole and nothing in the folder is touched. Only the datasets with a file already there get a version folder; it depends on the files ticked, so unticking the files that are there sends the rest to `<dataset key>` again |

Of two files that would land on the same place only the first goes. The
folder is checked when you press **Preview**, change the method, the folder
or this choice, and again just before the confirmation; the move itself
checks it once more as it starts (`cleanupMoveTargets`).

- **Preview** lists every file in the datasets' recording, output and sorting
  folders, one row each: **Include** (ticked: the file goes; every Remove row
  starts ticked, and Keep rows cannot be ticked), **Action** (Remove / Keep),
  Dataset, Subject (its `SubjectID` from the
  [name pattern](#name-pattern-and-token-columns)), Date (the day it was
  recorded: the recording's start, else the date in the name), What, Size (MB),
  File and **Why** (for a raw file, where its source copy is, or why it is
  kept: not found at the source, a different size, no copy record; for a
  step's file, that the step's output is selected). Remove rows come first,
  largest first; ticked ones are tinted red and unticked ones gray, and raw
  files that are kept are tinted amber. For a move, the **In the folder**
  column says what the folder holds at each file's place (*Already there
  (1.2 GB, 2026-10-01 14:03)*, or a folder of that name) and what the move
  would do: *skipped, it stays here*, *overwritten*, or *this one goes to the
  new version folder `<dataset key>_v2`*; the other files of a dataset that
  gets a version folder say *Goes to the new version folder ...*. The ticked
  files that would not simply land in their place are tinted lavender. A
  click on a header sorts the rows instead, and that sort is kept for every
  preview and the next session; right-click → **Clear sort** returns to this
  order ([Sorted tables](#sorted-tables)). Each row is mapped to its file
  in the plan, so a tick reaches its own file in any order. The
  line above the table totals both sides: *Would remove N file(s), X GB,
  from K of M dataset(s). N file(s), Y GB, remain.*, and adds how many
  removable files are unticked, how many datasets keep their raw
  recording (see **Why**) and, for a move, how many of the files are
  already in the folder and what happens to them (or *None of them is in
  the folder yet*). Previewing reads file listings, the
  outputs' variable names and the sources' sizes only.
- The filters change only what the table shows; a hidden row keeps its tick.
  **Search (regexp)** shows the files whose full path matches a regular
  expression, ignoring case (`\.rhd$`, `kilosort4`, `260914`; the field
  turns red when nothing matches), **Subject ID** one subject's files, and
  **Show the files that remain**, at the end of that row, hides or shows the Keep
  rows. Under the table, **All
  visible** ticks every Remove row shown, **None visible** unticks every row
  shown, **Only visible** ticks every Remove row shown and unticks every
  hidden one (what you see is what goes), and **Invert visible** flips the
  ticks of the Remove rows shown. The line beside them counts the rows:
  `Showing 40 of 271 file(s); 38 ticked.` To remove one day's raw
  recordings, say: search for the date, press **Only visible**, then the
  button below.
- **Delete files...** / **Recycle files...** / **Move files...** (the button
  follows the choice) acts on the ticked Remove rows of the preview, after a
  confirmation that says how the files go (for a move, after checking the
  folder again: how many are already there and what happens to them), lists what goes by kind or step
  with its size and what remains, says how many of them are ticked but
  hidden by the filters, and warns when phy curation or unit notes go with a sorting
  (curation only when phy wrote the labels: a `cluster_group.tsv` with the
  header `cluster_id<TAB>group`, not Kilosort4's copy of its own) and, when
  raw files are among them, that those datasets cannot be run,
  viewed or scanned until they are copied back. Changing a tick box or the
  dataset selection discards the preview, so the button waits for a new
  Preview. It refuses while the pipeline, a copy (of sessions, or of a Run's
  outputs) or a Kilosort4 run is under
  way. A progress dialog follows the files; its **Cancel** leaves the files
  not yet handled in place.
- Each file is checked again just before it is removed: it must still have
  the size the preview saw, and a raw file's source must still have that size
  and the file's modified time; a file that fails is **skipped** and left in place.
- Folders that the removal leaves empty go too, up to the dataset's recording
  or output folder, so removing the Sorting step's output leaves no
  `kilosort4` folder behind.
- Each dataset that had files removed gets `<Folder>/<Name>_cleanup.json`
  (see [Files on disk](file-formats.md#clean-up-record)): what was removed,
  how, where it went and, for raw files, where to copy them back from. The
  log under the table lists each file handled. The datasets' manifests are
  rewritten (they record the sorting and `.bin` on disk), the Datasets table
  and the Review tab follow, and the preview is made again.
- After raw files are removed, **Scan** the project again: those datasets are
  no longer recordings and drop out of it. Their outputs are unaffected, so
  the Review tab, the analysis app and anything else that reads the output
  files keep working. To bring a recording back, copy it again on the
  [Copy](#copy) tab: with **If it exists** = `resume` only the missing files
  are copied.

The tick boxes, **Removed files go** with its folder and **If a file is
already there**, and Show the files that remain are preferences.

---

## Synthetic test project

**File → Create synthetic test project...** writes a project that exercises
every step without real data or Python, then opens its config and scans it.
It asks for a parent folder (the project goes into a `synthetic_ephys`
subfolder there; an existing one is replaced only after confirmation, and
only when this tool wrote it), a size: **Standard** (30 kHz, 16 channels,
12 trials per session, about 250 MB) or **Small** (20 kHz, 8 channels, 6
trials, about 40 MB), and a recording format: **Intan RHX**, or an Open Ephys
GUI session in the **Binary**, **Open Ephys** or **NWB** format (session
folders `SYNTH-01_<yyyy-MM-dd>_<HH-mm-ss>` holding `Record Node 101`, channels
`CH1..`, TTL lines named by the config's `Signals.LineNames`). The same thing
from the command line:

```matlab
S = makeSyntheticProject("D:\scratch\synthetic_ephys");          % Preset="small" for the small one
app.createSyntheticProject("D:\scratch\synthetic_ephys");        % write, open the config and scan, in an app
```

What is written ([`makeSyntheticProject`](../pipeline/makeSyntheticProject.m),
one recording per scenario with
[`makeSyntheticRecording`](../pipeline/makeSyntheticRecording.m)):

| Item | Contents |
| --- | --- |
| recordings `SYNTH-01/SYNTH-01_<yymmdd>_<HHMMSS>/` | Intan RHX-style `*.rhd` files (30 s each) on consecutive days holding the built-in design ([Synthetic](#synthetic)): 10 µV white noise, a 100 µV 2 Hz sine, a −150 µV evoked potential on every channel 20–70 ms after each Stim onset, units of a fixed waveform on one channel each (half ×5 from 20 to 220 ms after Stim onset, one silenced from 0 to 500 ms), two artifacts (one saturating the ADC); the lab's six digital lines `Trough`, `Platform`, `Stim`, `InTrial`, `RespWindow`, `Commutator`; three accelerometer inputs at Fs/4, constant and 0.1 V higher while `InTrial` is on |
| Epsych2 session `SYNTH-01_<yymmdd>T<HHMMSS>.mat` | in the recording folder, starting 65 s before the recording as in the lab: `Data` (one trial per `InTrial` interval, with `TrialType`, `Depth`, `StimDelay`, `RespCode`, `RespLatency`, `TrialIndex`, `computerTimestamp`, ...) and `Info` |
| `kilosort4/` | the ground-truth units as Kilosort4 / phy files (plus a noise cluster), where a sorting run would put them, so the Review tab and the analysis of sorted units work without a sorting run |
| `<Name>_manifest.json` | the session and the probe already associated |
| `SYNTH-01_probe.json`, `synthetic_pipeline.json`, `README.txt` | a probe map for the channel count; a config with behavior (matching + pairing), artifacts, signals (LFP, MUA, AUX), and spikes (threshold detection, with waveforms) enabled, outputs next to each recording, sorting and export off; what each dataset should show |

The four recordings differ in how they cover their session, so the
**Trials** tab has one case of each kind to review:

| Dataset | Scenario | Trials vs `InTrial` intervals | Resolution on the Trials tab |
| --- | --- | --- | --- |
| 1 | `clean` | equal | approve as is (Auto approve does it) |
| 2 | `late-start` | the recording started 1.2 s into trial 3: trials 1-2 have no interval, interval 1 is partial (begins at sample 1) | cut 3 trials and 1 interval from the start (cutting 2 trials pairs trial 3 with the partial interval) |
| 3 | `early-stop` | the recording stopped in the middle of trial N-2: the last interval is partial, trials N-1 and N have none | cut 3 trials and 1 interval from the end |
| 4 | `spurious` | a 40 ms `InTrial` pulse before the first trial | cut 1 interval from the start |

`makeSyntheticProject` also takes `Scenarios`, `Format`
(`"one-file-per-signal"`, `"binary"`, `"openephys-binary"`,
`"openephys-legacy"`, `"openephys-nwb"`, `"tdt"`: TDT Synapse blocks
`<Subject>-<yyMMdd>-<HHmmss>` at 24414.0625 Hz, or 12207.03125 Hz for the small
preset, the lines as epoc stores `PC0_`, `PC1_`, ... named by
`Signals.LineNames`, no AUX; function only, not offered by the app's menu), `Parts` (Open Ephys: recordings per
session, each boundary in an inter-trial interval), `Fs`, `NumChannels`, `NumTrials`,
`FileSeconds`, `Seed`, `InvertedLines` (lines written active-low), `SortedOutput`,
`Artifacts` and `Overwrite`; its result holds the truth of every dataset
(events, trials, units, artifacts, the expected cuts).

<!-- wiki: Using synthetic data from scripts and in tests: [Synthetic test data](Synthetic-Test-Data). -->

## Reporting an issue

**Help → Report an issue on GitHub...** and **Help → Request a feature on
GitHub...** compose a GitHub issue from the session you are in. Both open the
same dialog: a title, a box for what happened (or what you would like the app
to do), tick boxes for what to send with it, and a preview of the whole report
exactly as it will be sent.

| Ticked | What it sends |
| --- | --- |
| System info | MATLAB release and platform, OS, compute threads, memory, GPUs, the Python interpreter (`pyenv` and the Sorting tab's), the installed toolboxes, the version of the code with its git commit, branch and whether it has uncommitted changes, and the repository folder |
| Pipeline options | the working config as the controls hold it now (name, file, unsaved edits, enabled steps, roots, dataset counts, active dataset, selected tab, whether a run is going) and the whole config as JSON, written the way **Save config** writes it — **this carries your file paths** |
| Logs and last error | the last 60 lines of the Run, Kilosort and Copy logs, each saying how many lines it had, and the error the last run stopped on with its stack |

A bug report starts with all three ticked and a feature request with only the
system info; untick anything you would rather not send. Nothing leaves the app
until you press a button:

- **Open on GitHub** puts the whole report on the clipboard and opens the
  repository's new-issue form with the title, the report and the label (`bug`
  or `enhancement`) filled in. Nothing is filed until you submit it there, and
  you can edit it further on the page. A report longer than the address bar
  holds is cut at a line boundary and says so in the body: paste the whole of
  it from the clipboard. If no browser opens, an alert shows the address.
- **Copy report** puts the report on the clipboard and leaves the dialog open,
  for filing it somewhere else (email, an existing issue).

Scripted, `app.issueReport("bug")` returns the same report (name-value
`Description`, `System`, `Config`, `Logs`, `MaxLogLines`) and
`app.issueURL("bug", title, body)` the prefilled address.

The dialog, the address and the system lines are
[`IssueReport`](../pipeline/IssueReport.m), which the analysis app's Help menu
uses too ([Reporting an issue](EphysFigGenApp.md#reporting-an-issue) there);
each app writes only its own report.

## Sorted tables

Every table that lists things sorts on a header click: the Project, Trials,
Review Datasets and units, Clean up, Copy, Run results and Artifacts Selection tables, the
plan tables of the Signals, Export and Analysis tabs, and the issue, preview,
probe, line, artifact and channel tables. (The tables that are settings to
edit, where the row order is the setting, do not: the probe rules, the
synthetic design, the probe designer and the channel mapper.) A uitable sorts
only what it shows, and the app fills a table again whenever its data changes
(another dataset, a reload, an edit, a new preview). So for the Project, Trials,
Review Datasets and units, Clean up, Copy, Run results, Selection and plan tables the app keeps the click itself, the column and the direction the rows
show ([`TableSort`](../pipeline/TableSort.m)), puts every new set of rows in
that order, and saves it as the `TableSorts` preference at once: the sort
holds for every dataset and the next session. Right-click one of them for
**Clear sort**, which names the sort it clears and returns the rows to the
app's own order (the project's datasets, trial order, cluster id, Remove rows
first and largest first, the chosen method's statistic, the pipeline's own
order of the plan, sessions in time order). A column the rows do not have (a
trial parameter another session lacks) leaves them in that order, and the sort
applies again where the column is. The other tables sort the display only, and
show the app's order again when they are filled again. The Project table's hint
line says this; the Review, Clean up and Run results tables, whose grids have no
room for a line, say it in their tooltips.

The Copy table is sorted by sorting the sessions themselves (`CopySessions` and
its ticks, results and messages move together), so the selection, the ticks and
Stitch go by the rows shown. While a background copy runs the sessions keep their
order, a click shows its sort only, and the table takes the remembered sort again
when the copy ends. The Run results table has a hidden last column, `Order`, the
pipeline's own order of the rows, which **Clear sort** returns to.

The rows are sorted by that column alone, ties in the app's order. Numbers,
dates and categories sort by value and text ignoring case; empty cells, NaN
and missing values go last in either direction. Until the next refresh the
rows are in the uitable's own sort, which may order missing values or
mixed-case text differently. Every row keeps its link to its data in any order:
datasets through their index, units through the cluster id, files through
the plan row, trials and the flag colors through the trial number.

## Preferences

Stored under the group `'EphysPipelineApp'` through [`AppPrefs`](../pipeline/AppPrefs.m), which keeps
them as MATLAB preferences unless the environment variable `EPHYS_APP_PREFS_FILE` names a file (the test
suites and screenshot scripts use a temporary one, so they never change yours). Only what is **not** part
of a config lives here:

| Key | Contents |
| --- | --- |
| `FigurePosition` | window position/size (clamped to the screen on restore) |
| `ProbeFolder`, `PhyCmd`, `ReviewFolder`, `ScriptFolder` | paths |
| `PythonExe` | the Python exe last set on the Sorting tab, which a new config starts with |
| `LastConfigFile`, `RecentConfigs` | the last config file opened or saved, reopened (and its project scanned) on launch; **New config** leaves it. The File → Open recent list |
| `DatasetsColumnOrder` | the Project table's column order (table variable names) |
| `TableSorts` | the sort of each [sorted table](#sorted-tables): one field per table (`Datasets`, `Trials`, `Review`, `ReviewDatasets`, `Cleanup`, `ArtSelection`, `Copy`, `RunResults`, `SignalsPlan`, `ExportPlan`, `AnalysisPlan`), each the column last clicked (a table variable name; the header for the Review, Review Datasets and Clean up tables) and its direction (`ascend` / `descend`) |
| `TrialsParamColumns`, `TrialsColumnOrder` | the trial parameters shown in the Trials table, and its column order (table variable names; a parameter column is `Param_<name>`) |
| `TrialsLabelParams` | the trial parameters written as trial labels in the Trials plot |
| `VizOptions` | the Visualize tab's display settings |
| `ArtifactViewOptions` | the Artifacts tab's viewer options: Context, Channels, Scale (and Lanes when Manual), Clip to lanes, Color by shank, Filter (and its High-pass and Low-pass), Shade artifacts, ICA, Follow component, Heatmap, Traces on top, Events. The detection settings and the reference are the config's; Order by probe and the Shanks buttons follow the dataset's probe |
| `HiddenShanks` | the shanks hidden on the Artifacts plot's and the Visualize tab's **Shanks** buttons, for each probe: `Artifacts` and `Visualize`, each a list of `probe` (the probe file's name, lower case, without its folder) and `hidden` (the shank numbers). A probe with every shank shown has no entry. Saved at each click, and applied when the row is built for that probe |
| `ReviewShankOptions` | the Review tab's shank plot: Spikes (`spikes`), the count of spikes read (`count`), Mean ± (`mean`) and its band (`band`: `SD`, `SEM` or `none`). The Shanks buttons follow the sort's shanks |
| `CopyOptions` | the Copy tab's subject, roots, pairing and copy options (not the dates) |
| `SynthOptions` | the Synthetic tab's settings and its design (as `SyntheticDesign` JSON in `design`; a design saved by an older generator is not restored) |
| `DiagramView`, `DiagramLayout`, `DiagramDirection` | the Diagram tab's **View** (`detail` \| `overview`), **Layout** (`tree` \| `steps`) and **Direction** (`vertical` \| `horizontal`) |
| `QueueSortingRuns` | the Run tab's **Queue the waiting runs; the Run goes on** switch |
| `ConfirmRun` | `false` once *Don't ask again* was ticked in the question before a run (**Run → Ask before running** turns it back on) |
| `KeptSortingQueue` | the sorting queues kept at Close (**Keep the queue for next time**), one element per project root: `root`, `saved` (when), `runs` (`Name`, `key`: the dataset's folder relative to the root, `prepared`: the run `launchSorting` starts). Offered back, then removed, once that root is scanned ([Run](#run)) |
| `KeptSortingRuns` | the background Kilosort4 runs going at Close (`EphysPipeline.emptyRuns` shape), followed again, then removed, at the next launch |
| `CleanupOptions` | the Clean up tab's kinds of file and steps to remove, **Removed files go** and its folder, and **Show the files that remain** |

The Signals tab's **kCSD folder** and **Python** are kept in their own group, `'CSD'`, as `KCSDFolder` and
`KCSDPython` (this computer's kCSD-python checkout and `python.exe`; `kcsdEstimate` reads them too, so a script finds the same ones).

To reset: `AppPrefs.rmpref('EphysPipelineApp')` with the app closed. Older
preference groups are not read. The [scheduled copy](#scheduled-copy) is not a
preference: its settings live in its own file, which its Windows task reads.

## What the app writes to disk

| File | When |
| --- | --- |
| pipeline config `.json` | File → Save / Save as / Export copy (default folder `pipeline/pipeline_configs`) |
| generated `.m` script | File → Generate script |
| `<project root>/pipeline_<config name>.m` | each run with **Save the pipeline script on each run** ticked (not a dry run) |
| `<output root, else project root>/pipeline_runs/<runId>_<config name>.json` | each run (not a dry run): its run record |
| `<Folder>/<Name>_manifest.json` | scan, probe assignment, exclusion change, manual artifact edit, **ICA components...** **Save** (its `ica` block: the components removed, who chose them and the model they were chosen on; also written when a suggestion is made or a choice voided), sorting / behavior association, **Approve pairing** / **Mark unreviewed** (and an automatic approval), each sorting launch and completion |
| `%LOCALAPPDATA%\ephys_analysis\recording_index.mat`: what was read from each recording file, so the next scan does not open it ([What Scan does](#what-scan-does)) | scan and **Refresh metadata**, when a file was read that the index did not hold |
| `<first recording>_stitched/`: `recording-stitch.json` (`recording-stitch-undone.json` once undone), `<first ePsych file>_stitched.mat`, `<Name>_manifest.json` | **Stitch...** ([Stitching recordings](#stitching-recordings)) |
| Open Ephys part folders (`openephys-part.json`) inside a session folder | a scan with **one dataset per recording** |
| `<outputFolder>/<Name>_events.mat` | Trials **Load** or **Prefetch ticked** (a cache of the digital lines) |
| `<outputFolder>/<Name>_behavior.mat` | the behavior step, or Trials **Write behavior .mat** |
| `<outputFolder>/<Name>.bin` (or `<Name>_ks4.bin`; in `Sorting.BinDir` instead of the output folder when that is set) + `.json`, `<outputFolder>/kilosort4/{settings.json, run_ks4.py, ks4_launch.cmd, ks4_run.log, ks4_status.json, ks4_exit.txt}` and the phy files (plus `<probe>_excluded.json` with excluded channels, `<probe>_spaced.json` with `shank_spacing`, and `previous_<yyyyMMdd_HHmmss>/` holding an earlier sort's curation) | Sorting (a dry run writes only `settings.json` and `run_ks4.py`, into `kilosort4/dryrun/`) |
| `<outputFolder>/<Name>_artifacts.json` | Artifacts (cache), and the precompute after a copy ([Precompute for curation](#precompute-for-curation)), which also writes `<Name>_events.mat`, `<Name>_ica.mat` and the recording's envelope (and, with the ICA model there, the ICA components' activity) |
| `<outputFolder>/<Name>_ica.mat` | ICA denoising: the fitted model, written by the first read of the recording with ICA on (**ICA components...**, **Fit ticked**, **Detect / Preview**, a run). It is a record of what the components were taken from, not a disposable cache, and is kept with the manifest |
| `<outputFolder>/<Name>_envelope_<what>.dat` (a `.partial` file while it is built) | Visualize, in the background, the first time it shows a signal, and the Artifacts tab (the recording as stored, and with an ICA model the ICA components' activity, `<Name>_envelope_components.dat`) the first time it shows a dataset: the min / max that wide views and the overview strips draw ([format](file-formats.md#signal-envelope-name_envelope_whatdat)) |
| `<Name>_extract_<TYPE>.mat` (or `<Name>_extract.mat`), `<Name>_spikes.mat`, `<Name>.nwb` (+ `<Name>_nwbinspector.json`) | Signals, Spikes, Export |
| the analysis config's figure files (by default `<output root, else project root>/analysis/<Name>_<Plot>.png` / `.svg`), its report beside them (by default `<output root, else project root>/analysis/analysis_report.html`) and `<report folder>/analysis_runs/<runId>_<name>.json` | Analysis (a dry run writes nothing) |
| `cluster_notes.tsv`, `quality_metrics.json`, `quality_report.html` in the sorted-output folder | a Review **Notes** edit; loading a sort on the Review tab (the metrics' cache); Review **QC report** |
| probe `.json` in the probe folder | Import, Designer save, Notes edit |
| `<probe>.ks4.json` next to a probe map | **Optimize for probe**, when it generates the file |
| a diagram `.html` | Diagram **Save as HTML...**; **Open in Browser** writes one to a temporary file |
| `<parent>/synthetic_ephys/...` | File → Create synthetic test project (recordings, sessions, sorted output, probe, config, README) |
| `<Folder>/<Subject>/<Subject>_<start>/`: the recording, its Epsych2 session, `kilosort4/` (ground truth), `<Name>_manifest.json`, `<Name>_synthetic.json` and, with a synthetic probe, `<Name>_probe.json`; a design `.json` | Synthetic → Generate... (Preview writes nothing); Save design... |
| `<Destination>/<SUBJ>/<recording folder>/`: the copied files (for a stitched session, `<earliest ePsych file>_stitched.mat` instead of the ePsych files), `session_manifest.json`, `session_copy_robocopy.log` | Copy → Copy selected, in the background (Preview writes nothing); each scheduled run |
| `%LOCALAPPDATA%\ephys_analysis\copy_jobs\<batch>\`: the copy engine's job, progress and heartbeat files | while a copy batch is in flight; removed when it ends |
| `%LOCALAPPDATA%\ephys_analysis\copy_schedule\`: `schedule.json`, `task.xml`, `startup.m`; the Windows task `\ephys_analysis\Copy sessions (<user>)` | Copy → Save schedule (Remove deletes the task and the first two) |
| the same folder: `copy_schedule.log` (appended; the previous 5 MB in `copy_schedule.1.log`), `last_run.json`, `matlab.log` | each scheduled run |
| `%LOCALAPPDATA%\ephys_analysis\precompute_jobs\<job>\`: `job.json`, `status.json`, `log.txt`, `matlab.log`, `startup.m`, `cancel` | Copy selected with a step ticked on the Precompute panel ([Precompute for curation](#precompute-for-curation)); deleted after a week |
| `<Folder>/<Name>_cleanup.json`; **deletes**, recycles or moves (to `<folder>\<dataset key>\...`) the files the Clean up preview marks Remove | Clean up → Delete / Recycle / Move files..., after its confirmation |

A dataset's output folder (`<outputFolder>`) is `<Output root>/<Name>` when an
output root is set, else the recording folder (`<Folder>`). Raw recording
files are only read, except that Clean up removes local copies whose source
still holds them. The source tree is only read.

## Scripting against a running app

```matlab
app = EphysPipelineApp;
% ... scan in the GUI ...
cfg = app.Config;                 % the working EphysPipelineConfig
P   = app.Project;                % EphysProject
ds  = P.Datasets(1);              % EphysDataset (probe, exclusions, manual artifacts, SortingDir, BehaviorFile)
app.openConfigFile("D:\EPHYS\pipeline.json");
app.onScan();                     % same as the Scan button
app.selectDataset(2);             % make dataset 2 the active dataset
app.runPipeline(Steps="spikes");  % same as Run this step
app.KSRuns                        % background runs being monitored
app.KSQueue                       % prepared runs waiting for a slot (Queue the waiting runs)
```

## Source map

| File | Role |
| --- | --- |
| `EphysPipelineApp.m` | properties, constructor, method declarations |
| `buildUI.m`, `buildMenus.m`, `buildToolbar.m`, `build*Tab.m` | UI construction (`buildToolbar`: the toolbar, its icons in `pipeline/icons/toolbar`; the tabs' button icons are `buttonIcon(name)`, `analysis/buttonIcon.m`, the files `analysis/icons/buttons/<name>.svg` that `tools/makeButtonIcons.py` draws, with a white twin `styleButton` swaps in on a colored button) |
| `gatherConfig.m`, `applyConfig.m`, `gather*/apply*Section.m`, `gather/applyConvertConfig.m`, `gather/applySortingSection.m`, `setControlValue.m`, `onConfigChanged.m`, `syncStepEnableStates.m`, `updateTitle.m` | config model (`setControlValue`: a config value into a control, noting one it cannot show; numbers in text fields are written with `EphysPipelineConfig.numberText`) |
| `onNewConfig.m`, `onOpenConfig.m`, `openConfigFile.m`, `onSaveConfig.m`, `onSaveConfigAs.m`, `onExportConfigCopy.m`, `onGenerateScript.m`, `onCreateSyntheticProject.m`, `createSyntheticProject.m`, `onOpenAnalysisApp.m`, `onCopyForAnalysis.m`; `pipeline/AnalysisCopyDialog.m`, `confirmDiscard.m`, `addRecentConfig.m`, `refreshRecentMenu.m` | File menu |
| `buildPipeline.m`, `runPipeline.m`, `onRunStep.m`, `onCancelRun.m`, `onValidate.m`, `onPlan.m`, `refreshStepPlan.m`, `onPipelineProgress.m`, `runLog.m`, `setRunBar.m`, `showIssues.m`, `onParallelControlsChanged.m`, `projectAtRoot.m`, `refuseWhileRunning.m`, `confirmRun.m`, `alertFailedDatasets.m`, `onIssueActivated.m`, `openSetting.m`, `private/issueTarget.m`, `syncRunBanner.m` | running (`confirmRun`: the question before a run; `alertFailedDatasets`: the end-of-run message; `onIssueActivated`, `openSetting`, `issueTarget`: a double-click on an issue goes to its setting; `syncRunBanner`: the red dry-run banner; `projectAtRoot`: whether the scanned project is the config's; `refuseWhileRunning`: the alert that refuses a dataset edit during a run) |
| `resetRunDiagram.m`, `updateRunDiagram.m`, `finishRunDiagram.m`, `refreshRunDiagram.m`, `runDiagramHTML.m` | the Run tab's diagram of the run: its model (start, progress events, end), what is sent to the page, the page |
| `startResourceMonitor.m`, `stopResourceMonitor.m`, `pollResourceMonitor.m`, `showResourceSample.m`, [`resource_monitor.ps1`](../pipeline/resource_monitor.ps1) | the Run tab's resource monitoring: launching and stopping the sampler, the timer reading it, the display |
| `buildTrialsTab.m`, `onTrialsLoad.m`, `repairTrials.m`, `refreshTrialsView.m`, `refreshTrialsTable.m`, `refreshTrialsPlot.m`, `trialsColumnOrder.m`, `onTrialsTableMenu.m`, `onTrialsPlotMenu.m`, `onTrialsCutsChanged.m`, `syncTrialsCuts.m`, `onTrialsApprove.m`, `onTrialsApproveNext.m`, `onTrialsPrefetch.m`, `onTrialsWriteBehavior.m`, `onTrialsToWorkspace.m`, `onTrialsSettingsChanged.m`, `clearTrialsView.m`, `fillTrialsLines.m`, `setTrialsLineItems.m`, `syncTrialsButtons.m` | Trials tab |
| `onScan.m`, `refreshDatasetsTable.m`, `onDatasetCellSelection.m`, `onSelectDatasets.m`, `onRefreshMetadata.m`, `onAssociateBehavior.m`, `onClearBehavior.m`, `onBrowseBehaviorDir.m`, `saveManifests.m` | Project tab (`saveManifests`: the manifests after a per-dataset edit, with an alert for one that could not be written) |
| `selectDataset.m`, `currentDataset.m`, `populateDatasetPickers.m`, `refreshDatasetMenu.m`, `refreshDatasetPickers.m`, `datasetPicker.m`, `onDatasetStep.m`, `refreshDatasetFacts.m`, `private/datasetPickerItems.m`, `private/datasetFacts.m`, `private/datasetFileFacts.m`, `private/datasetsAfter.m`, `highlightDatasetRow.m` | the active dataset: Dataset menu, every tab's Dataset box, the highlighted table row. [The Dataset boxes](#the-dataset-boxes): a box and its **<** **>** **Next ○** buttons (`datasetPicker`, `onDatasetStep`), its items' marks and notes per tab (`datasetPickerItems`), what each dataset's files say (`datasetFileFacts`: one listing of the output folder), kept by dataset key in `DatasetFileFacts` and shared with the Project table's Sorting cell and status filter (`datasetFacts`, read again by `refreshDatasetFacts`), the wrap-around order shared with **Approve, next** (`datasetsAfter`) |
| `onViewManifest.m`; `pipeline/ManifestViewerApp.m` | Dataset menu → View manifest... and the viewer it opens |
| `onViewImpedance.m`; `pipeline/ImpedanceViewer.m`, `readImpedance.m`, `impedanceFiles.m` | Dataset menu → View impedance... and the Tools panel's Impedance (`onOpenTool`), and the viewer they open |
| `syncNotesPanel.m`, `onNotesEdited.m` | the Project tab's Notes panel: the active dataset's note read with `DatasetNotes` (the dataset and the text read kept in the box's `UserData`, text not saved yet saved first), an edit written with `DatasetNotes.setNote("dataset", ...)` |
| `toolTargets.m`, `syncToolsPanel.m`, `onOpenTool.m`, `onOpenOutputFolder.m`, `onCopyManifests.m` | the Project tab's Tools panel: which datasets it opens, its label and buttons, the dispatch to `onViewManifest` / `onOpenAnalysisApp` / `onLaunchPhy`, the output folders, the manifests onto the clipboard (`copyFilesToClipboard.m`: the file list through Windows PowerShell, `-STA`, read back; tests pass a stand-in `Clipboard` function so a run leaves the clipboard alone) |
| `refreshProbeList.m`, `onProbeSelected.m`, `onImportProbe.m`, `onDesignProbe.m`, `runProbeTool.m`, `onAssignProbe.m`, `onApplyExclude.m`, `private/channelsByHardware.m`, `onUseSelectedProbeAsDefault.m`, `probe_tool.py` | Probe tab; the Probe info plot is the analysis app's `ProbePicker` (`analysis/ProbePicker.m`: its `Labels`, `paintGroups` colors and `crossOut`), drawn by `onProbeSelected` |
| `syncArtSettingsTabs.m`, `private/stateGlyph.m` | Artifacts tab: the signs on its settings tabs (Bad channels, Line noise, ICA, Reference, Detection), from the config's issues about each tab's fields and the tab's red lines; the sign after a tab's name, shared with the tab strip (`stateGlyph`) |
| `onDetectArtifacts.m`, `showArtifactView.m`, `drawArtifactView.m`, `drawArtifactOverview.m`, `onArtViewInput.m`, `syncArtProbeControls.m`, `refreshArtChannelTable.m`, `onManualArtifacts.m`, `refreshManualArtifactsTable.m`, `onClearManualArtifacts.m`, `private/closeManualArtifactsDialog.m`, `private/artifactColors.m`, `private/artViewFilter.m`, `showArtResults.m` | Artifacts tab: the detector's preview and the viewer, where detected artifacts are reviewed and manual periods marked (`onArtViewInput`), drawn with the plot's **Filter** (`artViewFilter`) from the Manual periods window (`onManualArtifacts`: built when first opened, its controls the app's `ArtManual*` and `ArtMarkButton`; closed by `closeManualArtifactsDialog`); the strip of the whole recording under it and its envelope (`drawArtifactOverview`, an `EphysTraceOverview`; its click is `buildArtifactsTab`'s); the orange / purple of the two kinds, shared with Visualize (`artifactColors`); the right column shown or hidden (`showArtResults`) |
| `refreshLineNoisePanel.m`, `gatherLineNoiseSection.m`, `applyLineNoiseSection.m`, `gatherDenoiseSection.m`, `applyDenoiseSection.m`, `private/orderDenoiseTabs.m` | Artifacts tab: the Line noise tab (its enable states and the status line, which asks `removeLineNoise` for the active dataset's rate) and the **Denoise order** (the config's `Denoise.Order`; `orderDenoiseTabs` puts the Line noise, ICA and Reference tabs in that order) |
| `onLocalReference.m`, `saveLocalReference.m`, `refreshReferencePanel.m`; `pipeline/LocalReferenceDialog.m`, `analysis/ProbePicker.m` | Artifacts tab: the [local reference](#local-reference) (the window on the active dataset's probe, saving the map on it or on the ticked datasets, the Reference tab's line); the window draws the probe with the analysis app's `ProbePicker` (its `OnClick` hook and `paintGroups` colors) |
| `onICAComponents.m`, `onICAFitTicked.m`, `refreshICAPanel.m`, `refreshArtifactICA.m`, `private/icaReviewProblems.m`, `private/prepareICAInDialog.m`, `private/vizWithoutICA.m`, `private/icaDialogOn.m`, `private/closeICADialog.m`, `private/artICAModel.m`, `private/artICASignal.m`, `private/artICAKey.m`, `private/artICADialogFilter.m`, `private/icaActivity.m`; `pipeline/ICAComponentsDialog.m`, `pipeline/icaSpikeLike.m`, `analysis/ProbePicker.m` | Artifacts tab: the [ICA denoising](#artifacts) tab and the [ICA components window](#ica-components) on the active dataset (the model fitted under a progress dialog, the choice saved on the dataset and its manifest, the tab's line, what a preview or a run would stop on); the window draws the weights with `ProbePicker`; the Artifacts plot's ICA view follows its ticks and the component it shows (`refreshArtifactICA`, from the window read as stored: `artICASignal`), and goes back to the saved choice when the app closes the window (`closeICADialog`); a model the plot must fit is fitted under a progress dialog with Cancel (`artICAModel`); the heatmap under the plot's lanes is `drawArtifactView`'s; the strip's lines of where ICA is active come from the components' envelope (`drawArtifactOverview`, `icaActivity`, `EphysTraceSource.components`), which **Go to peak** searches (`onICAComponents`); the window's neuron warning is `icaSpikeLike`'s; the window draws its time course filtered as the plot is (`artICADialogFilter`) |
| `onStitchRecordings.m`, `onUnstitchRecording.m`, `rescanReplaced.m`, `private/askStitch.m`, `private/stitchRefused.m`; `pipeline/stitchRecordings.m`, `unstitchRecordings.m`, `recordingStitch.m` | Project tab **Stitch...** and Dataset menu: joining recordings into one dataset, undoing it, the scan that follows |
| `routeFigureInput.m` | shares the figure's wheel, key and button callbacks between the Artifacts tab's plot and the Visualize viewer |
| `onOptimizeKS4ForProbe.m`, `onResetKS4Params.m`, `onUseSortingFolder.m`, `onUseAutoSorting.m`, `refreshSortingLabel.m`, `pollKSRuns.m`, `onLaunchPhy.m`, `launchPhy.m` | Sorting tab and phy |
| `queueKSRun.m`, `onStopKSQueue.m`, `onStopKSRuns.m`, `stopKSRuns.m`, `markKSResult.m` | background sorting runs: the queue the monitor starts from, Stop queue, Stop runs..., restating a run's result row |
| `keepKSRuns.m`, `followKeptKSRuns.m`, `offerKeptKSQueue.m`, `restoreKSQueue.m`, `private/keptSortingQueue.m`, `private/keptSortingRuns.m` | the background runs kept at Close: storing them, following the runs going again at launch, offering a kept queue back after its root's scan and putting it back in the queue (or dropping it), reading the two preferences |
| `onSpikesPreview.m`, `onSpikesStability.m`, `syncSpikesEnableStates.m`; `pipeline/plotThresholdStability.m`, `thresholdStability.m` | Spikes tab: the preview, and Threshold over time... (its enable state follows the active dataset's spikes file: `buildSpikesTab` listens to `SelectedDatasetIdx` and `TabState`) |
| `onBrowseExportOutput.m` | Export tab (output folder) |
| `buildAnalysisTab.m`, `gatherAnalysisSection.m`, `applyAnalysisSection.m`, `onAnalysisControlsChanged.m`, `onBrowseAnalysisConfig.m`, `onOpenAnalysisConfig.m`, `refreshAnalysisSummary.m`, `onOpenAnalysisOutput.m` | Analysis tab (the analysis config, its summary, Open in the analysis app, Open report / figures folder) |
| `onPlotVisualization.m`, `applyVizSettings.m`, `onVizControlsChanged.m`, `onVizViewChanged.m`, `onVizInput.m`, `onVizButtonDown/Up.m`, `refreshVizShading.m`, `vizDetectedIntervals.m`, `updateVizArtStatus.m`, `syncVizDataset.m`, `loadVizEvents.m`, `onVizReadEvents.m`, `onVizSaveSVG.m`, `showVizHelp.m`; `pipeline/EphysTraceViewer.m`, `pipeline/EphysTraceOverview.m`, `pipeline/EphysTraceSource.m`, `pipeline/EphysTraceEnvelope.m`, `pipeline/private/setupTraceAxes.m`, `pipeline/private/plotPixels.m` | Visualize tab: loading the active dataset's signals and spikes, the controls, the wheel / keys / drags, the shading (`vizDetectedIntervals`: the Artifacts preview's intervals the plot shades, or why none; `updateVizArtStatus`: their counts, and whether the last run's match the current settings); the digital-input events and Read events; Save view as SVG; the "?" window of mouse and key controls; the viewer, its overview strip (`EphysTraceOverview`, also under the Artifacts plot), the windowed sources behind it and their envelopes (min / max cached on disk, built in the background) |
| `onSpectrum.m`, `followSpectrum.m`, `pickSpectrumChannel.m`, `private/spectrumSignals.m`, `private/spectrumView.m`, `private/markSpectrumLane.m`; `pipeline/SpectrumViewer.m`, `channelSpectra.m` | the spectrum window of the Visualize and Artifacts plots: opening it, following the plot, the channel picked, the signals it offers |
| `buildFlowTab.m`, `refreshFlowChart.m`, `flowChartHTML.m`, `flowOverviewHTML.m`, `onFlowViewChanged.m`, `onFlowLayoutChanged.m`, `onSaveFlowChart.m`, `onOpenFlowChartInBrowser.m`, `onFlowNavigate.m`, `flowNavControls.m`, `clearFlowHighlight.m` | Diagram tab: the page in the view picked, drawn by [`PipelineDiagram`](../pipeline/@PipelineDiagram/PipelineDiagram.m), a plain class the app calls (`detail`: every parameter; `overview`: the data flow; `manifest`: a dataset's manifest, for the manifest viewer; `private/grid*`: the grid those two share, laid out and routed there; `zoomFrame`: the zoom and pan, kept per view by the app), save / open, a box's click |
| `buildCopyTab.m`, `onCopyFind.m`, `onCopyRun.m`, `refreshCopyTable.m`, `onCopyTableEdited.m`, `onCopyPair.m`, `onCopyStitch.m`, `mergeCopyRows.m`, `onCopyUnstitch.m`, `onBrowseCopyFolder.m`, `copyLog.m`, `onCopyCancel.m`, `startCopyMonitor.m`, `stopCopyMonitor.m`, `pollCopyJob.m`, `setCopyRunning.m`, `applyCopyResult.m`, `finishCopyRun.m`, `showCopyProgress.m`, `copySummaryText.m`, `refreshCopySchedule.m`, `onCopyScheduleSave.m`, `onCopyScheduleRemove.m`, `onCopyScheduleRunNow.m`, `onCopyScheduleLog.m`; `pipeline/findCopySessions.m`, `pipeline/pairCopySessions.m`, `pipeline/stitchCopySessions.m`, `pipeline/copySessions.m`, `pipeline/copy_engine.ps1`, `pipeline/stitchEpsychSessions.m`, `pipeline/CopySchedule.m` | Copy tab, the pairing / stitching / copy functions it calls, the detached copy engine, and the scheduled copy (its Windows task and what each run does) |
| `loadReviewResults.m`, `renderReviewPlots.m`, `syncReviewDataset.m`, `showReviewSorts.m`, `onReviewSortEdited.m`, `reviewSortChoice.m`, `onReviewUseSort.m`, `private/reviewSorts.m`, `private/sorterOfSort.m`, `showReviewUnits.m`, `refreshReviewDatasets.m`, `onReviewDatasetSelected.m` | Review tab (`refreshReviewDatasets`: the Datasets table, each dataset's sort read once and kept; `onReviewDatasetSelected`: a row click makes its dataset active, reading nothing; `syncReviewDataset`: the active dataset's sort named, read only with `Load=true`, **Load dataset**; `reviewSorts`: the active dataset's sorts and the one to show; `onReviewSortEdited` / `reviewSortChoice`: a row's Sort cell picks which of the dataset's sorts **Load dataset** reads, kept per dataset, for review only; `showReviewSorts`: whether Use this sort is on; `onReviewUseSort`: the sort shown made the dataset's own; `showReviewUnits`: the units table in its sort, the selected unit's row kept) |
| `buildSyntheticTab.m`, `onSynthPreview.m`, `renderSynthPreview.m`, `onSynthGenerate.m`, `generateSynthetic.m`, `onSynthDesign.m`, `onSynthControlsChanged.m`, `syncSynthControls.m`, `gather/applySynthDesign.m`, `synthColumns.m`, `synthSourceLists.m`, `synthGeneratorArgs.m`, `synthOutputRoot.m`, `synthOutputFolder.m`; `pipeline/SyntheticDesign.m`, `pipeline/syntheticModel.m`, `pipeline/syntheticTaskSchedule.m`, `pipeline/makeSyntheticRecording.m` | Synthetic tab (`generateSynthetic`: Generate without its questions; `synthGeneratorArgs`: the options Preview and Generate share) and the generator |
| `buildCleanupTab.m`, `onCleanupPreview.m`, `onCleanupRun.m`, `runCleanup.m`, `onCleanupMethodChanged.m`, `onCleanupBrowseDest.m`, `onCleanupSettingsChanged.m`, `refreshCleanupScope.m`, `refreshCleanupTable.m`, `refreshCleanupMove.m`, `private/cleanupMoveSentence.m`; `pipeline/planLocalCleanup.m`, `pipeline/cleanupMoveTargets.m`, `pipeline/runLocalCleanup.m` | Clean up tab and the functions that decide and remove |
| `load/savePreferences.m` | preferences |
| `tableSort.m`, `onTableSorted.m`, `onTableSortMenu.m`, `onCopySorted.m`, `clearTableSort.m`, `showRunResults.m`, `private/sortMenuItem.m`, `private/sortableTable.m`, `private/saveTableSorts.m`, `private/makeSortable.m`, `private/identityTable.m`, `private/datasetIdentity.m`; `pipeline/TableSort.m`, `pipeline/subjectAndDate.m` | [sorted tables](#sorted-tables): a header click remembered and saved, applied whenever a table is filled, Clear sort |
| `stopTimers.m` | stops the app's timers (Kilosort4, copy and resource monitors, the scheduled copy's refresh) on close, and when the figure is deleted any other way |
| `helpURL.m`, `onHelp.m` | Help menu (wiki pages) |
| `onReportIssue.m`, `issueReport.m`, `issueURL.m`; `pipeline/IssueReport.m` | Help menu (GitHub issue / feature request; the dialog, address and system lines are shared with EphysFigGenApp) |
| `pipeline/showAbout.m`, `pipeline/ephysVersion.m`, `pipeline/ephysUpdateCheck.m` | Help menu (About; shared with EphysFigGenApp). The release number is the repository's `VERSION` file, which `ephysVersion` reads; `ephysUpdateCheck` asks GitHub for a newer version (the startup window) |

Messages shared with the other apps live in `pipeline/AppDialog.m` (`failure`,
`alertFailure`, `noProject`, `alertNoProject`, `alert`, `showText`; `capture`
keeps the alerts for the tests instead of showing them). The app's own
`reportFailure.m` and `alertNoProject.m` use it, `showTabReason.m` writes the
selected tab's reason in the status bar, `syncProjectEmptyState.m` shows the
Project tab's empty-state card, `onShowShortcuts.m` is Help > Keyboard
shortcuts and right-click menus, and the startup window's **Skip scan**
button is `AppSplash.offerSkip` / `skipRequested`.

## Tests

[`test_EphysPipelineApp.m`](../pipeline/test_EphysPipelineApp.m) builds
the app headlessly over a synthetic project: config → controls → config round
trip, the unsaved marker, the Diagram of the loaded config and its refresh on edits, that every box in a
chart of all the steps points at controls that exist and that clicking one opens its tab and marks
them, the data-flow overview (its boxes and arrows, that no arrow runs through a box or shares a line
with another source's and at most five cross, the reads a config leaves off, the arrows into a disabled
step, the View preference and Layout turned off), the Run checklist ↔ tab sync and its Parallel controls, the Dataset boxes' layout (the **<** **>** **Next ○** buttons beside each box, under it on the Artifacts and Visualize tabs), the button icons (1c3: the main buttons of every tab, the white twin on a colored button, a tooltip on every button without text, one icon for every Run and every Browse, Copy selected's stop icon while it reads Cancel copy), scan + selection ticks (the Sorting tab's phy lamp, its green **Open in phy (curated)**, the Visualize tab's **phy** green too and starting phy in the sort folder, the table's `phy: <n> good units` and the Sorting Dataset box's `✓ ... (curated in phy: 1 good unit)` for a phy-curated sort, the step buttons off with one dataset)
(and the ticked datasets in the Dataset menu),
the active dataset's highlight under the token filters, the Source settings panel (the active dataset's system: Intan's
note, the Open Ephys and TDT options saved and pushed to the datasets, a TDT gain that is not a number refused, a TDT
block's stream list and status, an integer stream asking for a gain), plan, the Sorting tab's Optimize for probe (each answer to the offer to generate a
missing parameter file, including a probe map without positions, loading the
file, the default-probe fallback, the Probe tab's listing and info, the channel mapper's **Save to probe folder**
listing and selecting its probe, the tab reading its folder again when shown) and Reset to defaults, one step through the pipeline,
the run diagram (always shown, its quarter of the right side, the last run, a run's steps and percentages
event by event, a cancel, Artifacts and background Sorting underway together, the preview that follows the checklist),
resource monitoring (the panel always shown, a sample's figures and colors, n/a readings, the sampler starting when the Run tab is shown, live samples from it, the sampler
exiting and removing its folder when stopped), the Clean up tab's preview (every file listed, a raw
recording without a copy record kept, nothing deleted, the Keep rows hidden on request, a changed tick box discarding it,
a Visualize envelope going by default and staying unticked, the Sorting step's box marking its whole folder), a move into the project refused, a move out of it (layout, record, preview again) and the preferences,
the Analysis tab (an analysis config's summary and its figures table: Figure, Observe, Panels and On, a session figure observing "across sessions"; the Run checklist box, its plan with and without the
report, a row per dataset and figure and one for the session figure, the Diagram naming the config, a missing config shown in red and stopping the plan),
save / reopen and the recent list,
the Help menu's wiki pages and its issue items (what a bug report and a
feature request carry, that an unticked section is left out, the percent-encoded
address with its label, and that a report too long for the address is cut and
says so), a config with values its fields cannot show (listed, the config
marked unsaved), a Kilosort4 field that does not parse (the value in force
kept and reported, Save refused), numbers written in full, a new Method's own
default threshold, the filter settings without a control kept, the local
reference (**Local reference first** in the config and on the datasets, the
Reference tab's line in red without a map and the tab signed, the plan's `error: local reference`, the
window opened modal on the dataset's probe, a site click per shank, Save into
the dataset and its manifest, the zeroed references left out), the Behavior
column's session summaries read once, channel lists that do not parse
changing nothing, a dataset without a probe laid out on the default probe,
firing rates over the sorted time, a config for another root and a rescan
(the active dataset and a Visualize plot followed by their folder; the
Visualize tab loading the active dataset when it opens, a multi-file recording
drawn across its files with the spike at its bin's first sample and, zoomed in,
at its own sample, the arrow keys, wheel and Page button acting only with the
pointer over the plot, the orange overlay from the Artifacts preview only while
its settings hold), a hand-picked sorted-output folder that is not there
(`missing`, and the Review tab says so), the default probe in the Project
table, edits, scans and per-dataset changes during a run, an unreadable
manifest reported after a scan, a Plan while a background run is going, the
results table filling as a Run goes (a row at the next progress event, the
table left alone when no row was added, a row the monitor restates at once), the
queue (each dataset once; a plan skips a queued one), the runs kept at Close
(the queue under its project root, another root's left alone; the runs going
followed again by the next window, one with no process left out; which kept
runs can go back in the queue and why not; queued again with the scanned
dataset; an alert when none can), phy started in a folder
whose path holds `&` and spaces, the timers stopped when the figure is
deleted, and the [sorted tables](#sorted-tables) (a kept sort applied to the
Project, Review and Clean up tables, with row clicks, notes, ticks and the
highlight still reaching their dataset, unit or file; a header click
remembered and saved at once; Clear sort; a new window recalling a sort). It
keeps the app's preferences in a temporary file
([`AppPrefs`](../pipeline/AppPrefs.m)), so the user's own are never read or
changed.

The same suite covers the rest of the app too: the tab strip and the Diagram's
viewport and zoom; probe rules, the name tokens' columns and filters, a
recursive scan, **Dataset → View manifest** and the Tools panel (manifest
viewer, analysis app, phy); the Artifacts tab (a preview's detections and
what a run removes for each use and erase setting, a stale preview, Ctrl+drag
moving an artifact's bounds into the manifest and Restore bounds, the keys
that step through the artifacts, the shading, Context, Channels and Lanes,
the plot's Filter (Custom, As the ICA fit, a refused cut-off),
the digital lines (Events and Lines: none found, Read events, the onset and
offset marks and TTL rows, a line picked off and on, found again after a
dataset change), the probe order, shanks and colors, the voltage and time keys and wheel,
Reset view, Go to (s), the Manual periods window (its count, Keep on top of
the app, Esc in it, closing it, where it reopens), marking manual periods on
the plot, Clear and Measure); the Trials tab (Load, the cut spinners, the table's parameter
columns and their order, Approve, the line polarity, the onset / offset
lines, grid and trial labels, renamed lines and the label field, the
workspace and **Write behavior .mat** items, Prefetch and Auto approve); Map
channels; the run saving the pipeline script and the issue report's Run log;
the Review tab (unit labels, location and Notes, the quality metrics, QC
column, criteria and report, the shank, ISI and autocorrelogram plots, the
waveform overlay, the template without the sorted `.bin`, the Shanks row and
its colors, the shank plot's options kept; the Datasets table's Sort
cell: the dataset's own sort and every other, a SpikeInterface sort, a browsed
folder, a pinned folder that is not there; Use this sort pinning a sort,
or going back to auto for the config sorter's run folder); background
Kilosort4 runs N at a time (the slot wait, the monitor streaming each run's
log), the GPUs field, the queue, Stop queue and Stop runs; the Clean up tab's
search, Subject ID list and tick buttons; and the Visualize tab's "?" window,
Read events, the event markers and TTL rows, the event box's next-onset arrow,
the last run's detected periods shaded, and Mark manual periods.

[`test_SyntheticGenerator.m`](../pipeline/test_SyntheticGenerator.m) checks the
generator behind the Synthetic tab (the built-in design read back from the
files, exact response windows, evoked-potential peaks and parameter scaling),
then drives the tab headlessly: the built-in design with an added unit and
evoked potential, Preview (every plot drawn, the Unit and LFP boxes), Generate
writing exactly the previewed spikes and refusing an existing folder, a
dataset written under the project root scanned in and made active, and the
preferences.

[`test_CopySessions.m`](../pipeline/test_CopySessions.m) (a `matlab.unittest`
class; `run_all_tests` runs it too) builds fake source trees in a temporary
folder. It checks pairing (a single session, interleaved sessions resolved
one-to-one, unpaired files on either side, exact and near ties, clock skew
and the lead limit, midnight, durations and trial counts from the headers, a
recording shorter than the minimum, similar subject IDs, subject patterns and
every subject, malformed names, Open Ephys sessions under a second root, TDT
blocks, and the errors for a missing root, a bad date and a bad pattern),
pairing by hand (`pairCopySessions`) and
stitching (`stitchCopySessions` joining rows in time order and refusing bad
rows). It checks copying: a dry run writes nothing; a hash-verified copy
writes its manifest; an Open Ephys session is copied whole; an existing
destination is skipped, reported as an error or already present; a partial
copy is completed by `resume` (the short file finished, the missing one
copied, the rest left alone); a copy stopped part way (its full size, the
wrong time) is completed, never taken as present; a truncated copy fails; a
same-size corruption fails the SHA-256 checksum, and the next copy replaces
that file; a session is never copied onto itself; robocopy ended from outside
fails the session; a heartbeat that looks stale after the computer slept is
not a dead engine; the free-space check counts only what is left to copy;
one missing source does not stop the batch; unpaired rows copy only on
request; Cancel works, also during the checksum pass. A stitched session is
copied as one `<first>_stitched.mat` (verified, rebuilt by `resume` after its
source changed), files that cannot be stitched fail in the preview, and a
session folder never gets a second behavior file. Manifests are written for
sessions found complete and kept for finished copies. It checks the
background form too: `Background=true` returns before the copy is done,
polling the job carries it through to `copied`, options passed with a job
are refused, and every `ProgressFcn` call carries the fraction, a message and
the `info` behind it (phase, session, sessions, bytes) with a fraction that
never steps back. It also drives the Copy tab from Find through a background
copy to the finished table, Pair, Stitch and undoing them, and the recent-folder
lists. It checks that a session whose source changed within the quiet time
(a file, or a folder a file was taken out of) is left for later, and that
one another batch is writing is left alone until that batch has gone quiet,
also while a background batch of its own is in flight. For the scheduled
copy it checks what a run copies (the paired sessions of the days searched,
subjects whose folders appear later included; never ambiguous, unpaired or
to-be-stitched ones; nothing until the source is quiet), what it leaves as it
is (a hand-stitched copy; a session missing files removed since it was
copied, while an unfinished copy is completed), a recording copied alone
gaining its ePsych file once it pairs, what stops a run (no destination, no
source), the log, `last_run.json` and exit code of `CopySchedule.runTask`,
the settings checks, the task definition and UNC paths. It creates a real
task, has Windows run it (MATLAB, started in the background, copies the
session and reports) and removes it, and saves and removes a schedule from
the Copy tab. Copy tests need Windows (robocopy, Task Scheduler).

[`test_LocalCleanup.m`](../pipeline/test_LocalCleanup.m) (a `matlab.unittest`
class) copies a synthetic recording into a session folder as the Copy tab
would and checks what `planLocalCleanup` removes and keeps (planning changes
nothing; a raw file whose source is missing, a different size, another
modified time or the file itself stays, as
does a recording without a copy record, the data file of a binary-format
recording, which is raw and not `.bin` output, and what another recording
with the same name wrote into the shared output folder; an Open Ephys
session's files below its Record Node; an empty plan when there is nothing
to clean), that the Remove option limits the kinds, what each step's removal
takes (the whole `kilosort4` folder and the `.bin` with its sidecar; outputs
found by their variables, with configured suffixes, in a search folder but
not another dataset's, an `.nwb` by its notes, and unfinished
ones; a hand-picked sorted-output folder kept), and that `runLocalCleanup`
removes only the Remove rows, leaves the source alone, skips files that
changed since the preview, removes emptied folders, moves files into a folder
keeping their layout without overwriting, refuses a destination inside a
dataset, a relative one or none, stops on cancel, sends files to the Recycle
Bin and finds them there (then empties its own items from the bin), and
writes and appends to the clean-up record.

[`test_SyntheticDataset.m`](../pipeline/test_SyntheticDataset.m) checks the
synthetic project generators and, headlessly, the File-menu action: the
project is written, opened and scanned; choosing the active dataset in a
tab's Dataset box, the Dataset menu (a ticked dataset or one under All
datasets) or the Project table updates all of them; the Dataset menu and
every tab's Dataset box list only the ticked rows; a new active dataset
clears the previous one's pairing and previews, flags a Visualize plot of the
previous dataset (and, with the tab open, loads the new one at once; opening
it loads the recording with its sorted units drawn), and the Review tab names
its sort without reading it until **Load dataset**;
the Spikes preview runs; the Trials tab pairs the clean dataset, warns about
the late-start one, resolves it with the expected cuts and records them on
Approve; the Dataset boxes' marks and notes (Trials prefetched and approved,
Sorting sorted, Spikes not detected) and their **<** **>** **Next ○** buttons (which
are on, where each goes, the status bar's line); and a non-empty folder is
refused unless `Overwrite` is passed.

[`test_EphysTraceViewer.m`](../pipeline/test_EphysTraceViewer.m) checks the
Visualize tab's viewer without the app, on a small universal-format recording
with a `.bin`, a `-v7.3` LFP extract (columns reordered) and a `-v7` MUA
extract: which sources a dataset has and that each reads exactly the rows
asked for (the `.bin` through its scale, its min / max on the stored integers,
HDF5 windows, a loaded `-v7` signal, the recording channel of each column);
samples at (row − 1)/Fs and a binned spike at its bin's first sample; a zoom in
drawn from memory, a pan inside the margin moving only the limits; the voltage
scale, auto scale, lanes, heatmap and shading; sorted units and detected spikes
as ticks, as the recolored trace and as stored waveforms on their own lanes,
spikes only, the read limit, the wheel, keys, drags and the overview; the
events: onset and offset lines over the traces (an onset on its own sample,
offsets dotted), a TTL row per line above them, and `jumpToEvent` stepping
from onset to onset; and the
envelope: block sizes, one cache file per signal, every level's min / max equal
to those of the full-rate samples block by block, a `.bin` written again never
shown from its old envelope and built again, builds on a thread, on a timer and
canceled, a removed or replaced cache file noticed (as after Clean up), a
folder that cannot be made, a whole-recording view drawn from it without a full-rate read (with
the recording's file moved away), the overview's signal, and a display filter
keeping the view within one read.
