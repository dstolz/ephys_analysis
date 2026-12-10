# Pipeline app guide

The pipeline app, `EphysPipelineApp`, turns raw recordings into files that are
ready to analyze. You set it up once, and it then processes every recording
the same way: today's, and the ones you record next month. This page is for
people who use the app. It needs no programming beyond the one line that opens
the app. Every tab has its own page with the details; this page tells you which
tab to use for what, and in what order.

<!-- wiki: New to the app? The [Quick start](Quick-Start) walks through it in 15 minutes on made-up data. -->

## What it does

For each recording (the app calls one recording a *dataset*), the app can:

| Step | In plain words | Tab |
| --- | --- | --- |
| Copy | bring the day's sessions from the lab's storage to this computer, and check the copy | [Copy](EphysPipelineApp.md#copy) |
| Behavior | match each behavior trial (from the Epsych2 file) with the trial pulses the recording saw | [Trials](EphysPipelineApp.md#trials) |
| Probe | say which probe was used, so every channel has its place on the shank | [Probe](EphysPipelineApp.md#probe) |
| Artifacts | find the stretches ruined by movement or noise, so no later step uses them; mark more by hand | [Artifacts](EphysPipelineApp.md#artifacts) |
| Sorting | sort spikes into units with Kilosort4 (or another sorter), to curate in phy afterward | [Sorting](EphysPipelineApp.md#sorting) |
| Signals | make the LFP, multi-unit activity (MUA), spike band and accelerometer signals | [Signals](EphysPipelineApp.md#signals) |
| Spikes | detect spikes on every channel by a threshold, without sorting | [Spikes](EphysPipelineApp.md#spikes) |
| Export | write an NWB file, the standard format for sharing data | [Export](EphysPipelineApp.md#export) |
| Analysis | draw the analysis app's figures and report for every processed recording | [Analysis](EphysPipelineApp.md#analysis) |

You choose which steps run. Only the probe is required; everything else can
be switched off.

## Before you start

- MATLAB, with this repository on its path. Someone in the lab has usually set
  this up; if not, see [Installation](../pipeline/INSTALL.md).
- Spike sorting also needs a Python environment with Kilosort4 (the same
  page). Everything else runs in MATLAB alone.
- Recordings from Intan, Open Ephys or TDT, or files in the
  [universal recording format](file-formats.md#universal-recording-format-recordingjson).
- A probe map for your probe. The repository has several; the
  [Probe tab](EphysPipelineApp.md#probe) can make a new one.

## Open the app

Type in the MATLAB command window:

```matlab
EphysPipelineApp
```

A small start-up window shows while the app opens. It stays in front of
your other windows, and it says whether a newer version is on GitHub. If
there is one, the MATLAB command window also shows the command that gets it.

It opens the settings you used last. No data yet? Choose **File → Create
synthetic test project...**: it writes a small made-up project, with
recordings, behavior and sorted units, and opens it, so you can try every
tab without real data.

<!-- wiki: ![The pipeline app, Project tab, with a scanned project](images/app-project-tab.png) -->

## Find your way around

- **The tabs**, in the order you use them, run from left to right: Copy,
  Project, Trials, Probe, Artifacts, Sorting, Signals, Spikes, Export,
  Analysis, then Diagram and Run, then Review and Visualize, then Synthetic
  and Clean up.
- **The tab colors** tell you what still needs doing. Hover over a tab to see
  why it has its color. A tab that needs attention also says so in its name
  (**Probe !**, **Run x**), and while you are on it the status bar says why.
  The small settings tabs on the Artifacts tab do the same (**Reference x**):
  hover over one to see why.

  | Color | Means |
  | --- | --- |
  | green | ready |
  | amber, name followed by `!` | needs your attention (no datasets scanned, a trial pairing not approved, a dataset without a probe, ...) |
  | red, name followed by `x` | an error: a run will not start until you fix it |
  | gray | the step is switched off |
  | blue | busy (a run or a copy is going) |

- **The buttons** show an icon beside their name, the same one for the same
  thing on every tab: a play arrow runs, a red square stops, an eye previews,
  circling arrows refresh. The blue button is a tab's main action. A few
  small buttons show an icon alone: the folder after a field browses for it,
  **<** and **>** step to the previous and the next one. Hover over any
  button to read what it does.
- **The status bar** at the bottom says what was just done on the left, and
  suggests what to do next on the right.
- **Help → Help for this tab** opens the page for the tab you are on.
  **Help → Keyboard shortcuts and right-click menus** lists the keys and the
  right-click menus. The Artifacts and Visualize plots take the same keys
  and wheel moves: the wheel zooms time, Ctrl+wheel and the up / down arrows
  scale the voltage, the left / right arrows pan, **A** fits the voltage,
  **S** turns the shading on or off and **R** resets the view.

Three ideas make the rest easy:

- **The config.** Every setting of every step, and which steps run, is one
  *config*. Save it with **File → Save config** and open it again next time:
  the same processing, on new recordings. A `*` in the window's title means
  there are unsaved changes.
- **Ticked and active datasets.** Tick datasets in the Project table to choose
  what a run processes (no ticks means all of them). The *active* dataset, the
  bold row, is the one the single-dataset tools show: the trial pairing, the
  probe's excluded channels, the previews, Visualize and Review. Change it in
  the **Dataset** menu, in the **Dataset** box on a tab, or by clicking a row.
  In a tab's **Dataset** box, each dataset has a mark and a short note on
  that tab's work: ✓ done, ○ still to do, – nothing to do there. On the
  Trials tab, for example, `○ rat12_260101_120000  (prefetched, pairing to
  review)`. Hover over the box to see what its notes mean. The buttons
  beside it step through the list: **<** the dataset above, **>** the one
  below, **Next ○** the next one still to do on that tab.
- **The manifest.** What you decide about one recording (its probe, its bad
  channels, the periods you marked, the trials you cut) is saved next to that
  recording, at once, in its manifest file. You never lose it by opening
  another config or scanning again. **Dataset → View manifest...** shows it,
  and its **Flow chart** tab draws how each file was made, from the major
  steps down to each setting.

## A typical session

1. **Copy** (only if the recordings are still on the lab's storage). Find the
   day's sessions (a long search stops when you press **Cancel** in its
   progress window), check that each recording has its behavior file, press
   **Preview (dry run)**, then **Copy selected**. The copy runs in the
   background; the copied sessions open as the project when it is done.
   To spend less time waiting later, tick what to get ready on the
   **Precompute for curation** panel first (see the task below).
2. **Project.** Set the **project root** (the folder that holds the
   recordings) and press **Scan**. Set an output folder if you want the
   results kept apart from the recordings. [Tag](#tag-your-datasets) the new
   recordings, then tick the datasets to process.
3. **Trials.** Each recording's behavior file is matched to its trials. Name
   the digital lines if needed, then look at each dataset's pairing and press
   **Approve pairing**, or **Approve, next** to approve it and open the next
   dataset that still needs a look (marked ○ in the Dataset box; the note
   also says whether its lines are already prefetched). When a count does not match (a session started late,
   say), cut the extra trials at the start or the end, then approve. **Auto
   approve when the counts match** approves the clean ones for you; a dataset
   whose trial times disagree with the session's clock is left for you to
   look at.
4. **Probe.** Pick your probe's map and press **Assign to all datasets** (or
   make it the default probe). Type the bad channels of a recording in
   **Exclude channels**. To leave the same channels out of several
   recordings, tick them on the Project tab, type the channels and press
   **Apply to ticked datasets**.
5. **Artifacts** (optional). The settings are on three small tabs on the
   left: **Bad channels**, **Reference** and **Detection**. Choose a common
   reference on **Reference** if you want one, and press **Detect / Preview** to
   see what the detector finds. Its summary and a table per channel are in a
   column on the right, hidden at first to give the plot room: press
   **Preview / Selection** above the plot to show or hide it. To mark extra noisy periods by hand, press
   **Manual periods...**, turn on **Mark artifacts** in the window that
   opens, and drag over the plot. The strip under the plot shows the whole recording, with the
   artifacts found in orange and your periods in purple. Click it to look at
   that part. To see more of the recording around an artifact, zoom out with
   the mouse wheel: the plot reads more as you go, up to about 17 s with 64
   channels (longer with fewer). Press **?** above the plot to see what its colors mean and
   which keys move it. With a probe, the colored **Shanks** buttons show or
   hide each shank's channels, in the shank's color; **All** shows them all again.
   The shanks you hid, and **Order channels by probe layout**, stay as you
   set them when you switch to a dataset on the same probe. **Leave out bad channels** (on **Bad channels**) finds dead or noisy
   channels for you. To mark the same bad channels on several recordings,
   tick them on the Project tab, type the channels in **Bad** and press
   **Apply to ticked datasets**. To reference each shank to one of its own
   channels, tick **Local reference first** and press **Local reference...**
   (see the task below). To remove noise that many channels share, such as
   movement, tick **Enable ICA denoising** ([next section](#remove-shared-noise-with-ica)).
6. **Choose the steps.** Switch on what you need on the Sorting, Signals,
   Spikes, Export and Analysis tabs, and set their options. The defaults are a
   good start. The **Diagram** tab draws what your config will do, from top
   to bottom or, with **Direction**, from left to right.
7. **Run.** On the Run tab press **Validate config** (it lists any problem),
   **Show plan** (what would happen; it runs nothing and writes nothing), then
   **Run pipeline**, which first asks "Run these steps on these datasets?"
   (**Run**, **Show plan** or **Cancel**; tick *Don't ask again* to skip the
   question, and turn it back on in **Run → Ask before running**). The Run tab
   shows the progress, the computer's load and, at the end, a row of results
   per dataset. If some datasets failed, a message names them and the
   reason. When a run finds artifacts and sorts in the background, each
   recording starts sorting as soon as its artifacts are found, while the
   next recordings' artifacts are found. Tick **Parallel** on the Run tab
   too, and the large file the sorter reads is also written in the
   background, so the artifacts of the next recording are found without
   waiting for it.
8. **Save the config** (**File → Save config**), so the next batch runs the
   same way.
9. **Review.** Look at the sorted units and their quality, add notes, or open
   them in phy to curate them. The colored **Shanks** buttons above the units
   table show or hide each shank's units, in the same colors as the Artifacts
   plot. The shanks you hid stay hidden when you switch to a dataset on the
   same probe.
10. **Clean up** (optional). Once everything is written, free the disk space
    the raw recordings and the sorter's copies take, keeping what has a
    checked copy elsewhere.

## Remove shared noise with ICA

Some noise reaches many channels at once: the animal moves, or the reference
electrode picks something up. A common reference removes part of it. *ICA*
(independent component analysis) can remove more. It splits the recording
into *components*. You mark the ones that are noise, and the app subtracts
them from every channel before any step uses the data. It is off until you
turn it on, and the components are chosen for each recording.

1. On the **Artifacts** tab, in the panel *ICA denoising, before every step*,
   tick **Enable ICA denoising**. The defaults are a good start. *Picard
   (maximum likelihood)* comes with this repository, so there is nothing to
   install; *RICA (MATLAB)* is the other method.
2. Make the recording you want the active one, and press **ICA components...**.
   The first time, the app fits the components on a sample of the recording.
   This can take a few minutes, longer with many channels, and a progress bar
   shows how far it is. To stop it, press **Cancel**; to make it quicker,
   untick **Automatic** and ask for fewer components.
3. A window opens beside the app. On the left, a table with one row per
   component. Click a row to see that component on the right: how much of it
   each channel carries (on the probe), its time course and its spectrum.
   The Artifacts tab's plot shows the channels that carry it most (with
   **Follow component** ticked). If the plot was empty, it now shows 2 s from
   the middle of the recording; type a time in **Go to (s)** to see another
   part. You can still zoom, pan and step through
   that plot with the usual keys and the mouse: click the plot first. The
   window stays in front of the app while you do. Drag it off the plot; it
   opens there next time.
4. Tick **Remove** on the components that are noise. The Artifacts plot
   takes them out as you tick. Set **ICA** above the plot to
   *ICA removed + original* to see the recording without ICA in light blue
   under it, or to *What ICA removes* to see only what the ticked components
   take out. Press **I** over the plot to blink between the original and the
   ICA view. Some hints:
   weights spread over the whole probe and a high **CAR corr.** suggest noise
   that every channel shares; a high **Line ratio** suggests mains hum;
   weights on a few neighboring sites are more likely neural, so keep them.
   These are guides, not rules. A removed component takes its share out of
   every channel, spikes included, so compare the two on the plot.
   **Suggest** ticks what the app's rules pick, as a start.

   More ways to check what you are about to remove:
   - **Heatmap** above the plot colors channels by time (blue negative, white
     zero, red positive). *Selected component* shows where and when the
     component picked in the window is active. *What ICA removes* shows what
     all the ticked components take out together: pale and even means shared
     noise; a few strong patches mean the removal sits on a few channels.
     **Traces on top** keeps the traces over the colors; untick it to see
     every channel on the shanks shown.
   - In the window, the list above the probe picture can show *Variance
     removed per channel (ticked)*: white is nothing removed, red is all of
     that channel's variance. A few strongly red channels mean the ticks take
     most of their signal, so check them before you save.
   - The spectrum's title gives the share of the component's power at
     300-6000 Hz. A component with much power there and weights on few
     channels may be a neuron, not noise. The table's **Spike band (%)**
     column gives the same share, and it turns amber, with a warning under
     the table when you tick it, for a component that looks like a neuron.
     The warning does not stop you from saving.
   - The strip under the plot shows where ICA is active: a dark red line for
     the ticked components and a teal one for the component picked in the
     window, with the microvolts at full height in its caption. The app reads
     the recording once to draw them, in the background, so they appear a
     little after the strip. Click a bump in a line to go there, or press
     **Go to peak** in the window to see where the picked component is
     largest.
   - Above the window's time course, choose *Average around artifact onsets*
     to see the picked component averaged around the start of each artifact
     period. A component that jumps at the onset carries the artifacts; a flat
     one does not. It needs artifact periods: press **Detect / Preview**, or
     mark manual periods.
5. Press **Save**. The choice is kept in the recording's manifest. Do the same
   for each recording.

**Many recordings to review?** Fit them all first, then review them without
waiting. Tick the recordings on the **Project** tab and press **Fit ticked**
on the ICA tab. The app fits each one in turn (leave it running, even
overnight) and keeps each model. Afterwards, **ICA components...** opens on
any of them at once. The status line says how many still need a review. A
model already kept is not fitted again, so pressing **Fit ticked** again
costs little. If you changed an ICA setting while the ICA components window
was open, **Fit ticked** (or **Detect / Preview**, or the Spikes tab's
**Preview**) fits that recording again and closes the window, since its
components belong to the old fit; ticks you had not saved are dropped. Press
**ICA components...** again to pick from the new fit.

**Fits too slow?** If the computer has an NVIDIA graphics card, set **Fit on**
to *GPU (NVIDIA graphics card)* on the ICA tab. A fit that takes minutes on
the processor then takes seconds. The models already fitted are kept, and so
are the components you picked on them. If MATLAB cannot use a graphics card
on that computer, the fit runs on the processor as before, and a warning says
so.

**A probe with several shanks?** By default one fit covers every channel, so a
component can mix noise from all the shanks. To keep the shanks apart, set
**Fit** to *Each shank on its own* on the ICA tab. Each shank then gets its own
fit, and a component is removed only from the shank it came from. The ICA
components window lists them all, with a **Shank** column. The recording needs
a probe (its own or the default one); the components are fitted again, so you
pick them again.

**Want a removal to stay local?** Set **Distance taper (µm)** above 0 (try the
spacing of a few sites, say 100). Each removed component is then taken out in
full where it is strongest and less and less farther away. The fit and your
picks are kept. Leave it at 0 when you remove noise that is the same on every
channel, such as line noise: with a taper, that noise stays on the channels far
from where it is strongest. In the ICA components window, *Variance removed per
channel (ticked)* shows what the taper leaves.

**Fit on slow activity only?** The fit uses a sample of the recording,
high-passed at 1 Hz (**Fit high-pass (Hz)**). To fit on the slower activity
only, such as movement or noise in the LFP band, set **Fit low-pass (Hz)** on
the ICA tab (300, say). With the high-pass, the sample is then band-passed
between the two. Only the fit sees the filter: the components are still
removed from the whole recording. With a low-pass at 300 Hz or below, the *Spike
band (%)* column of the ICA components window is near 0 for every component, so it
no longer helps you spot a neuron. The components are fitted again, so you pick
them again. Leave it at 0 for no low-pass.

**See the plot in the band the fit uses?** The Artifacts plot draws the
signal as artifact detection sees it, often unfiltered. To draw it otherwise,
set **Filter** (right of **Channels** above the plot) to *As the ICA fit*, or
type a **High-pass (Hz)** or **Low-pass (Hz)** next to it. This changes only
what you see: detection, the ICA fit and the run keep their own filters. The
plot's subtitle names the filter drawn. The ICA components window filters a
component's time course the same way. Its spectrum then shows the filtered
component in blue over the unfiltered one in gray. Set **Filter** back to
*As detected* to see the signal as before.

**A progress bar while you step through the Artifacts plot?** With ICA on, the
plot removes the chosen components from every stretch it shows. If the model
is missing for the current settings (you changed one, or deleted the model
file), the plot fits it first and shows its progress. Press **Cancel** to see
the recording without ICA for now; the plot's subtitle says *NOT ICA denoised
(the ICA fit was canceled)*. **Fit ticked** fits it once for good. The
Spikes tab's **Preview** fits a missing model the same way first; **Cancel**
there previews nothing.

**Rather not review every recording?** Under **Components picked**, choose
*Automatically (suggestion rules)*. A recording you have not reviewed takes the
components the rules pick when a step first reads it, and one you reviewed
keeps your choice. The rules are only a starting point: open a few
recordings in the window to check them. If you change the method or the number
of components, the components are fitted again, and your earlier choice no
longer applies, because the numbers belong to the old fit. You then review the
recording again. With *Automatically*, the rules do not replace a choice you
made yourself: the plan says `error: ICA` until you review it.

**If you run before reviewing.** With the default, *By hand (a run stops until
reviewed)*, the plan says `error: ICA` for a recording whose components were
never reviewed, and the run does not start. **Detect / Preview** and the
Spikes preview stop with the same message, and Visualize draws the traces
without ICA, saying so. **Detect / Preview** and the Spikes preview also
stop when an ICA setting changed since you reviewed, because the new fit
voids your choice. Review the recording, or choose *Automatically*.

On the **Signals** tab, each signal's own tab (LFP, MUA, SPIKE) has an **ICA
denoising** box to say whether that signal takes it. Turning ICA on (even if you remove nothing), or changing a recording's
components, makes the files written without them out of date: the plan lists them as
stale, and a step writes them again only with its **Overwrite** ticked (on the
Signals tab, the **Overwrite existing** box of each signal to write again). The
details are in [the Artifacts tab page](EphysPipelineApp.md#ica-components), and the
method in [ICA denoising](EphysDataset.md#ica-denoising).

## Tag your datasets

A *tag* is a short word you attach to a recording: the brain area (`ofc`,
`acx`), the cohort (`cohort-3`), the task or training stage
(`perceptual-training`), the condition (`saline`, `muscimol`), the probe
(`2-shank`) or the recording's state (`pilot`, `exclude`). Tagging takes
seconds, and it pays off every time you come back to the data. Make it a
habit: tag every recording when it is scanned.

**Why tag.**

- **Find recordings again.** All three tools filter by tag: the Project
  table here, the analysis app's Data tab and the dataset browser. "The OFC
  recordings of cohort 3, without the pilots" is a couple of clicks: tags
  *any of* `ofc`, then **not** `pilot`.
- **Choose what to analyze.** In the
  [dataset browser](dataset-browser-guide.md), filter by tag and press
  **Tick shown only**: the result covers exactly that group, and it is
  named after the tags (`ofc_StimOnset_Hit_FiringRate`).
- **Keep track of where each number came from.** Tags travel with the data:
  they are saved in each recording's manifest, and they appear in the
  browser's result (a Tags column for every unit), the analysis reports and
  their tables, and the NWB file.
- **Tag freely.** Tags are labels only. Adding, changing or removing one
  never changes any processing or output, so you can change your mind at
  any time.

**How to tag.**

| To tag | Do this |
| --- | --- |
| one recording | click its **Tags** cell in the Project table, add tags (pick from the ones in use or type new ones), **OK** |
| several at once | select their rows (Shift / Ctrl+click), press **Tags...**, then **Add to all** or **Remove from all** |
| every new recording, automatically | tick **Tag new datasets** under **Scan** and type the tags (`cohort-3, pilot`): each recording a scan finds for the first time gets them. The setting is saved with the config |

A recording holds up to 12 tags, each made of letters, digits, `-`, `_`
and `.`, stored in lowercase. Tags are edited here, in the pipeline app, and
in the [dataset browser](dataset-browser-guide.md#pick-recordings-by-tag) (a
click on a **Tags** cell there too); the analysis app shows them and filters
by them.

**Good habits.**

- Agree on a short list of tags with your lab and spell them the same way
  every time. The tag window lists the tags already in use: pick from it
  rather than typing.
- Use several simple tags (`ofc`, `cohort-3`) rather than one long one
  (`ofc-cohort-3`): the filters combine them with *any of*, *all of* and
  **not**.
- Leave a recording out with a tag (`exclude`, `bad-behavior`), not by
  deleting or moving it, and filter it out with **not**. The reason stays
  visible, and you can bring it back by removing the tag.
- Tag while you still remember what each recording was: right after the
  scan, or let **Tag new datasets** do it for you.

## Record values on your datasets

A *variable* is a value you record on a recording: the probe's depth, a
drug dose, a cohort number, a weight. Where a tag says *which group* a
recording is in, a variable says *how much*. Each variable has

- a **label**, the name you read: `Probe Depth`;
- a **name**, the one tables and scripts use: `probeDepth`. The window
  suggests it from the label as you type; type your own to keep it;
- a **value**: a number (`1200`) or text (`saline`);
- optional **units** (`µm`) and a **description**.

**How to record them.**

| To | Do this |
| --- | --- |
| one recording | click its **Variables** cell in the Project table |
| several at once | select their rows (Shift / Ctrl+click), then press **Variables...** (or **Dataset > Variables...**) |

The window shows a row per recording and a column per variable. Press
**New variable**, type the label, then type each recording's value in its
cell. **Same value for all** and **Fill column** put one value in every
row; a variable already used on other recordings is under **Use a variable
from other datasets...**, so it keeps the same name and units everywhere.
Leave a cell empty for a recording without that value. Press **OK** to save.

You can change a value at any time. Only the latest value is kept; the
recording's manifest notes when each variable was created, changed or
removed, and the [manifest viewer](ManifestViewerApp.md)'s **Variables**
tab shows it. Variables travel with the data: they are in the output
files, the analysis tables (a `var_probeDepth` column) and the reports. They
never change any processing. The analysis app and the dataset browser edit
them the same way.

## Write notes on a recording

The **Notes** box on the Project tab, under **Tools**, is for anything you
want to remember about a recording: *electrode moved at 20 min*, *animal
restless*, *noisy after the break*.

1. Click the recording's row in the Project table. The box's title shows
   its name.
2. Type your notes. Use as many lines as you like.
3. Click anywhere else. The notes are saved, and the status bar says so.

Click another row to see that recording's notes. To remove them, empty the
box. The notes are kept in a small file next to the recording's results,
so they are there the next time you open the project. The analysis app
shows the same notes, and you can edit them there too. Notes never change
any processing.

## Common tasks

| ...do this | Do this |
| --- | --- |
| process new recordings the same way as before | **File → Open recent**, pick the config, **Scan**, tick the new datasets, **Run pipeline** |
| have new sessions ready to curate, without waiting | Copy tab, **Precompute for curation** panel: tick **Trial pairing**, **ICA fit**, **Artifact detection** and **Overview envelope**, and leave **Config** blank to use the config you curate with (save it first). After **Copy selected**, a hidden MATLAB does that work while you go on; the panel shows how far it is, and **Stop** stops it. Press **Save schedule** too, and the scheduled copy does it after each copy. Later, the Trials tab, the ICA components window and the Artifacts tab open at once: the Artifacts tab shows the artifacts found, without **Detect / Preview**. [More](EphysPipelineApp.md#precompute-for-curation) |
| see what a run would do, without changing anything | Run tab: **Show plan** lists it and runs nothing |
| go through the steps without writing output files | Run tab: **Rehearse (no files)**. The steps do run; only the files are left out, except that the Sorting step still writes its run files (its config and script) and does not sort |
| choose which datasets a run takes | tick them in the Project table, or use the **Tick Datasets** buttons above it: **All Visible** ticks every row the filters show, **All Selected** ticks the rows you selected (Shift / Ctrl+click for several) and keeps the ticks you have, **Clear all ticks** unticks every row. With no row ticked a run takes all the datasets |
| find the recordings that still need work | Project tab, the **Status:** boxes under the table's filters: **No behavior**, **Not paired**, **Not approved**, **Not sorted**, **Not curated in phy**, **No probe**. Tick one and only those recordings show; tick several and a recording in any of them shows. [More](EphysPipelineApp.md#status-filter) |
| run one step again, on the ticked datasets | that step's tab: **Run this step** |
| make one derived signal again (say the LFP with a new filter) and keep the others | Signals tab, at the top: tick the signal under **Overwrite existing** and leave the others unticked, then **Run this step**. Only that signal's file is written again; the plan on the right says which files are replaced and which are kept. Set the signal's options on its own tab (LFP, MUA, SPIKE, AUX) below. [More](EphysPipelineApp.md#signals) |
| reference each shank, or the whole probe, to one channel | Artifacts tab, **Reference**: tick **Local reference first**, then press **Local reference...**. The window draws the probe. Click a site and it becomes the reference of its own shank. To use it for other shanks, click those shanks first, then the site. Pick **One reference for the whole probe** to use one site for every shank. Each reference gets its own color, and its site is drawn as a diamond. Press **Save**, or **Save to ticked datasets** for recordings on the same probe. A recording with channels switched off during recording gets the channels it has; the ones it lacks are left out. A reference on its own shank becomes zeros and is left out of every step. A common reference, if you chose one, comes after it. [More](EphysPipelineApp.md#local-reference) |
| use the same reference channels for every new recording on a probe | In the **Local reference...** window, pick the references and press **Save and use for new datasets**. This saves them on the recording and makes them the default for its probe. It also ticks **Give new datasets their probe's default** on the Artifacts tab (**Reference**). Save the config. From then on, each recording on that probe that has no references of its own gets the default when you press **Scan** and when a run starts. A recording that already has its own keeps them. [More](EphysPipelineApp.md#a-probes-default) |
| mark a noisy stretch by hand, so no step uses it | Artifacts tab: press **Manual periods...**. In the window that opens, turn on **Mark artifacts**, then drag over the plot. Click a purple period to remove it. The window stays in front of the app while you work; untick **Keep on top of the app** if it is in your way. [More](EphysPipelineApp.md#artifacts) |
| remove noise that many channels share (movement, the reference electrode) | Artifacts tab, **ICA**: tick **Enable ICA denoising**, press **ICA components...**, tick the noise components and **Save**. [The task](#remove-shared-noise-with-ica) |
| see what ICA is taking out of the signal | Artifacts tab, with **ICA components...** open: set **Heatmap** to *What ICA removes*, or **ICA** to *What ICA removes*. [The task](#remove-shared-noise-with-ica) |
| find where a component is active | Artifacts tab, with **ICA components...** open: pick the component. A teal line on the strip under the plot shows where it is active; press **Go to peak** in the window to see where it is largest. [The task](#remove-shared-noise-with-ica) |
| filter the Artifacts plot another way, such as low-passed to see slow noise | Artifacts tab: set **Filter** above the plot to *Raw recording* (no filter), *As the ICA fit*, to an EEG band (*Delta*, *Theta*, *Alpha*, *Beta*, *Low gamma*, *High gamma*, *Ripple*) or to *Spike* (300-6000 Hz). Or type a **High-pass (Hz)** or **Low-pass (Hz)** next to it (0 = none). Only the plot changes; *As detected* draws it as before. [More](EphysPipelineApp.md#artifacts) |
| look at one EEG band, such as theta, or the spike band on the Visualize tab | Visualize tab: pick the band in **Band** (*Spike* is 300-6000 Hz). It fills in **High-pass** and **Low-pass** for you. *Raw (no filter)* clears them. Only the plot changes. [More](EphysPipelineApp.md#visualize) |
| see the digital lines (TTL inputs, such as the stimulus) on the Artifacts plot, to tell an artifact that follows a stimulus | Artifacts tab: set **Events** above the plot to *Above the traces (TTL)*, *Over the traces* or *Both*, as on the Visualize tab. **Lines** picks which lines are drawn. If it says *none*, open it and press **Read events** to read them from the recording; this can take a while, and they are kept for next time. [More](EphysPipelineApp.md#artifacts) |
| look at the raw signal around an event or an artifact | [Visualize](EphysPipelineApp.md#visualize) tab |
| look at one shank of the probe | Visualize tab (or the Artifacts tab's plot): click a shank's button right of **Channels**, above the plot, to hide its lanes, **All** to show every shank again. The traces are drawn in their shank's color, as on the button. Another recording on the same probe keeps the shanks you hid |
| a picture of the traces with the units on them, for a figure | Visualize tab: show the stretch, set the units to **Waveforms** (tick **Waveforms on every channel of the unit** to color each unit on all its channels), then **Save view as SVG...**. Each unit is a path of its own, in its color; the artifact shading is left out |
| check how well units are sorted | [Review](EphysPipelineApp.md#review) tab, or **Open in phy** |
| see units side by side on their shanks, in a figure of their own | Review tab: select the units in the table (Ctrl+click for more), set Spikes, Mean and the band above the shank plot, then **Plot in new figure** |
| label datasets (a brain area, a condition) to find them later | [tag them](#tag-your-datasets): Project tab, select rows, **Tags...** |
| make figures of every processed recording | make them in the [analysis app](analysis-app-guide.md), then choose that config on the Analysis tab |
| analyze on another computer | **File → Copy files for the analysis app...** copies just what the analysis app reads |
| send a colleague the record of how datasets were processed | Project tab, Tools panel: **Copy manifests** puts each dataset's manifest file on the clipboard; paste them into a folder, an e-mail or a chat. A message lists the files copied |
| repeat this processing without the app | **File → Generate script**, or the script every run saves in the project folder |
| free disk space | [Clean up](EphysPipelineApp.md#clean-up) tab: **Preview**, then remove |

## Where the results go

Each dataset's files go into one folder: `<output folder>/<dataset name>`, or
the recording's own folder when no output folder is set. The main ones:

| File | Holds |
| --- | --- |
| `<Name>_extract.mat` | the LFP, MUA, spike-band and accelerometer signals, and the digital events |
| `<Name>_spikes.mat` | the spikes detected by threshold |
| `<Name>_ica.mat` | the fitted ICA components, when ICA denoising is on |
| `kilosort4/` (or the sorter's folder) | the sorted units, as phy reads them |
| `<Name>_behavior.mat` | the behavior trials, paired with the recording |
| `<Name>.nwb` | the NWB file, when the Export step is on |
| `<Name>_manifest.json` | what was decided about this recording, and how every file was made |

<!-- wiki: Every file is listed on [Output files](Output-Files). -->

## The lab database

If your lab uses its database, the app can record there what it does. It is
optional, and the app works the same without it.

- **Set it up once:** **File → Database...**. Tick the box, type the server
  and your login, click **Set password...**, then **Test connection**.
- **The lamp** at the bottom of the window says **connected**, **offline**
  (the server did not answer; keep working) or **attention** (something on
  this computer needs fixing; point at the lamp to see what). Click it to
  open the Database window.
- **What it keeps:** while the database is on, every step that writes a
  file, and every session the Copy tab copies, is noted on this computer
  as it is written, with each file's checksum, and sent to the database
  when it answers: after a run, and every few seconds while the app is
  open. Nothing waits for the server. The lamp says **· N to send** while
  some wait. The Review tab's **Database** column says the same for
  each dataset, and the manifest viewer's **Database** tab lists its
  steps and files.
- **Curating in phy:** what you save in phy is recorded at the next
  **Scan**, as a phy step of the sort, with the files it changed. Open phy
  with **Open in phy** so the record names you as who opened it.
- **Find recordings:** **File → Open from database...**. Type a subject,
  pick a project or days, **Search**, select the sessions and **Open**: the
  folder that holds them becomes the project root, it is scanned, and those
  sessions are ticked.
- **Records wait for you** when the lamp says **· N need you**: open the
  Database window and read the outbox. A folder whose subject the database
  does not have asks for it in a small window: create the subject, or pick
  the right one (the folder name may be misspelled; the folder is not
  renamed).

See [Lab database](database.md) for the details.

## When something goes wrong

- **A tab is red or amber.** Its name ends in `x` (red) or `!` (amber). The
  status bar says why while you are on it, and hovering over it shows the
  same. Press **Validate config** on the Run tab for the full list, and
  double-click a row there to go to the setting.
- **A run stopped on a dataset.** A message names the datasets that failed
  and why; its **Show results** and **Show log** buttons take you to the Run
  tab's results table and its **Log**.
- **The Sorting step wrote files but did not sort.** A red bar at the top of
  the Run tab's step list says the Sorting tab's **Dry run** box is ticked.
  Untick it.
- **The Project tab is empty.** It offers **Choose project root...** (the
  folder that holds your recordings), **Scan** (if the project root is
  already set) and **Try with made-up data**.
- **The app is slow to start.** The first scan of a project on a computer
  reads every recording file. Later scans read only the files that are new
  or changed, so they are much quicker. A **Skip scan** button on the
  start-up window leaves the project unscanned; press **Scan** on the
  Project tab later.
- **A recording's channels or length look out of date.** Press **Refresh
  metadata** on the Project tab. It reads every recording file again.
- **The plan says "error: local reference".** **Local reference first** is
  ticked and a dataset's references are not complete: a shank has no
  reference, a reference is an excluded or bad channel, or the references
  were picked on another probe. The Note column says which. Open
  **Local reference...** on the Artifacts tab (**Reference**) for that dataset and fix it, or
  untick **Local reference first**.
- **The plan says "error: ICA".** **Enable ICA denoising** is ticked, the
  components are picked *By hand*, and a dataset's components were not
  reviewed, or your choice no longer applies because the components were fitted
  again. With *Automatically (suggestion rules)* it appears only for a choice
  you made yourself that was voided that way. The Note column says which. Open
  **ICA components...** for that dataset, tick what to remove and press
  **Save**; or, for a recording never reviewed, choose *Automatically
  (suggestion rules)*; or untick **Enable ICA denoising**.
- **Validate config says ICA needs Picard's MATLAB code** (or the Statistics
  and Machine Learning Toolbox). *Picard (maximum likelihood)* comes with this
  repository, in the folder `toolboxes/picard_matlab`. The message means that
  folder is missing from your copy: restore it
  ([Installation](../pipeline/INSTALL.md) says more). Or set **Method** to
  *RICA (MATLAB)*, which needs the Statistics and Machine Learning Toolbox and
  nothing else.
- **The ICA fit says it "did not converge".** The fit stopped before it
  settled. On the Artifacts tab (**ICA**), give it more room, in one of two
  ways. If the progress showed the gradient still falling when it stopped,
  untick **Method's default** next to **Max iterations** and type a larger
  number (2000 in place of Picard's 500). If the gradient had stopped
  falling, untick **Method's default** next to **Convergence tolerance**
  instead and type a larger number: ten times the one shown (1e-6 in place
  of Picard's 1e-7), then ten times again if it still fails. Then press
  **ICA components...** (or **Fit ticked**) again. Unticking **Method's
  default** and leaving the number as shown changes nothing: the recording
  is not fitted again, and the components you picked stay.
  If it still fails, or you want to see the components anyway, tick **Keep a
  fit that did not converge** (under **Max iterations**) and press **ICA
  components...** again. The fit then keeps its components as they are, and
  the window says the fit did not converge. Some of them may be mixed, so
  look at each one before you tick it for removal.
- **A channel was switched off in RHX during a recording.** The recording is
  read as if that channel had been off from the start: its channels are the
  ones every file of the recording holds. **Dataset → View manifest...**
  shows which channels were left out and at which file (row *Channels left
  out*). To keep what a channel recorded
  before it was switched off, split the recording's files into two folders
  at that file.
- **The precompute says "waiting" for artifact detection.** ICA is on and
  its components are picked *By hand*, and nobody has picked them yet. Pick
  them in **ICA components...** and press **Save**. The next precompute (the
  next scheduled copy) then finds the artifacts; or press **Detect / Preview**.
- **The Artifacts tab does not show the precomputed artifacts.** The tab's
  settings differ from the config the precompute used, or the bad channels
  or reference channels were changed since. Press **Detect / Preview**. Use
  the config you curate with on the **Precompute for curation** panel.
- **Still stuck?** **Help → Report an issue on GitHub...** opens a report with
  your settings and the logs filled in (look it over before you send it).

<!-- wiki: Common problems and their fixes: [Troubleshooting and FAQ](Troubleshooting-and-FAQ). -->

## Next

- To make figures (PSTHs, rasters, tuning curves) and reports of the
  processed recordings: the [analysis app guide](analysis-app-guide.md).
- To gather the responses of many recordings into one table for your own
  analysis: the [dataset browser guide](dataset-browser-guide.md).
<!-- wiki: - To run the same processing from a script, without the app: the [scripting overview](Scripting-Overview). -->
