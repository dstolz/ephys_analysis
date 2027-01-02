# Changelog

Notable changes to this repository. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and version numbers
follow [Semantic Versioning](https://semver.org/). The current number is in
[`VERSION`](VERSION); [README.md](README.md#versions-license-and-citation)
says how to cut a release.

## [Unreleased]

### Added

- **See a channel's spectrum and spectrogram beside the plot.** Press **F** over a lane of the pipeline app's
  Visualize or Artifacts plot, or click a lane and press **Spectrum...**: a window shows the channel's power spectrum
  (Welch, multitaper or one FFT) and spectrogram (short-time FFT, multitaper, or a wavelet scalogram with the Wavelet
  Toolbox) over the stretch the plot shows, and follows it as you pan, zoom, filter or click another lane, until you
  **Lock** it. Tick several signals to compare them: what the plot draws, the recording at each denoising step, the
  Sorting `.bin`, LFP, MUA, SPIKE. The ICA components window's **Spectrum...** compares before and after the ticked
  components. Click or drag to measure the power at a point or in a region. The settings are kept between sessions. In
  scripts: `SpectrumViewer` for any signal, `channelSpectra` for the numbers. `logFrequencyRows` and
  `logFrequencyTicks` moved from `analysis/private` to `analysis`. Suite `test_SpectrumViewer`.
- **Pair a recording with its ePsych file by hand.** On the pipeline app's Copy tab, select a recording's row and an
  ePsych file's row and press **Pair selected rows**: they become one paired session, copied into one folder. For
  ambiguous rows, and for files too far apart in time to be paired. **Unstitch** is now **Unpair / unstitch** and undoes
  both. In scripts: `pairCopySessions`.
- **Stitch an interrupted session into one dataset.** On the pipeline app's Project tab, select the recordings of a
  session that was stopped and restarted (Intan and ePsych both) and press **Stitch...** (also **Dataset > Stitch
  recordings...**). Every step then sees one recording with one ePsych session, and the manifest's `stitch` block
  names the recordings, their times and the gap between them. It is never done automatically, the raw files are not
  copied or changed, and **Dataset > Unstitch recording...** undoes it. Trials are paired within each recording. Intan
  `*.rhd` recordings only. In scripts: `stitchRecordings`, `unstitchRecordings`, `recordingStitch`; `EphysDataset.Stitch`;
  `pairEpsychTrials` takes `Joins` and `TrialParts`. Suite `test_StitchRecordings`.
- **A phy save that phy records itself is one event in the lab database.** When phy noted the save in the sort's
  folder (`phy_curation_history.jsonl`: the phy session and the time of the save), the record of the curation found at
  the next scan carries that name (`phy:<session>:<time>`, both as phy wrote them). A phy that sends its own record of
  the save uses the same name, and the database then keeps one event for the two records; the files and inputs only
  this record lists are added to that event. A save phy did not note is recorded as before. `EphysDataset.phyHistory`
  reads the file. The client must now be of interface version 25 or later (`LabBridge.ClientVersion`).
- **Help and a shortcut for the lab database.** The Help menu of the pipeline app, the analysis app and the dataset
  browser has **Lab Database Help** (this program's page), **Help: the lamp** and **Help: the Database window** (the
  client's own wiki). The manifest viewer has a Help menu with the same three and **Lab Database...**, which it has no
  File menu for. **Ctrl+Shift+D** opens the Database window from any tab of the apps. `LabBridge.openHelp`,
  `LabBridge.isWindowKey`. The client must now be of interface version 23 or later (`LabBridge.ClientVersion`).
- **The documentation says what the lab database client does now:** [Lab database](documentation/database.md) is in
  six sections (what is recorded, when it is sent, turning it on, records that need you, working without the client,
  for developers), and the app guides say how to deal with records that wait for you.
- **See whether the spike threshold was steady over a recording.** **Threshold over time...** on the pipeline app's
  Spikes tab draws each channel's threshold, noise and event rate over the active dataset's recording, from its spikes
  file, and marks the channels whose threshold's range (largest minus smallest) is above 50% of its median: a hint of
  where to look, not a published criterion. The button is off, and its tooltip says why, until the dataset has a
  spikes file that holds the thresholds per chunk. In scripts, `thresholdStability` gives the table (one row per
  channel) and `plotThresholdStability` the figure, from a `<Name>_spikes.mat` or `detectSpikes`' `info`. Suite
  `test_ThresholdStability`.
- **A run says what needs you.** After its finishing line, the pipeline's log lists under *Needs attention*, one line
  per dataset, what to do and on which tab (a trial pairing to review, a missing probe, an error, a step skipped
  because a sort is still going); `pipe.needsAttention()` gives the same as a table. A sorting result now also says
  how many values of the `.bin` were clipped at the int16 limits, without changing its status. Suite
  `test_RunAttention`.
- **The unit quality report shows each good unit's firing rate over time.** Under each good unit's mean waveform, a
  strip gives its spikes per second in 60 equal bins of the recording (or of the part that was sorted), with the
  highest rate, the bin width and the number of empty bins in the caption. Bins without a spike are shaded, so a unit
  that fades in or drops out shows at a glance. `writeUnitQualityReport` takes the number of bins as `RateBins` (0
  leaves the strips out); the Review tab's **QC report** and `sortSweep`'s pages have the strips.
- **Groups with few epochs are marked, and their counts can be copied.** In the dataset browser's *Epochs per group*
  window and on the analysis app's Alignment tab, a group with fewer than 5 epochs has its count in red over a dashed
  line at 5, and the count line says how many such groups there are. It is a screening aid: no count changes
  (`EpochGroupCounts`, `MinEpochs`). **Copy table** in the window puts the group counts on the clipboard as
  tab-separated text (`copyTable`). Suite `test_EpochGroupCounts`.
- **Shank numbers on the pipeline app's Artifacts and Visualize plots.** With a probe, a bar in the shank's color at
  the left edge spans the lanes of each shank, with one *Shank N* label per shank among the lanes shown; it stays
  there as the plot pans, and is in the SVG of **Save view as SVG**. `EphysTraceViewer.setChannels` takes the lanes'
  shanks and their colors (`LaneShanks`, `LaneShankColors`); new statics `drawShankLabels` and `placeShankLabels`.
- **The pipeline app's Artifacts plot moves like the Visualize plot.** A drag, the arrow keys and Ctrl+arrows pan
  through the whole recording: past the signal shown, the plot reads on, with the artifact still chosen and the
  lanes and the voltage kept (before, a pan stopped at the signal shown). **Shift+wheel** and **Shift+↑ / ↓** scroll
  the lanes through the other channels, as on Visualize (they zoomed time and scaled the voltage before). A drag on
  the strip under the plot moves the plot along the recording, and its blue box follows every pan and zoom.
  **Reset view** goes back to the artifact and its largest channels.
- **A phy button on the pipeline app's Visualize tab**, right of the Dataset box's **Next ○**: opens the active
  dataset's sorted output in phy, as the Sorting tab's **Open in phy** does, and is green once the sort is curated there.
- **R ticks or unticks Remove in the ICA components window.** Click a row, then press **R** to flip its **Remove**
  tick; the row stays selected, so **R** again undoes it. With no row clicked yet, the window says to click one.
- Dataset browser: the startup window has a **Skip scan** button, as the pipeline app's does, for a slow network
  share. The browser then opens without scanning; press **Scan** later.
- Dataset browser: typing `B` in the command window lists only what a script reads (the results, settings,
  filter and datasets). `EphysDatasetBrowser(..., Advanced=true)` or `B.Advanced = true` lists the window, files and
  background work too.
- **ICA components chosen by hand are never undone by a run.** Once you have chosen a dataset's components in the
  ICA components window, its model is locked: a run, **Rerun current/ticked**, **Fit ticked**, the precompute and
  the previews use that model and your choice as they are, even after an ICA setting, the Denoise order, a step
  before ICA, the bad channels or the code changed what a new fit would be. Nothing is fitted and the manifest and
  `<Name>_ica.mat` are left alone. Before, any such change fitted the model again and cleared the choice. If the
  model the choice was made on is missing, the run stops on that dataset
  (`EphysDataset:prepareICA:CuratedModelMissing`) instead of fitting a new one. Only **Fit again** in the ICA
  components window (`prepareICA(Refresh=true)`) replaces a curated model.
- **The ICA model a hand-made choice names is kept when Fit again replaces it**: it is copied to
  `<Name>_ica_<key>.mat` beside `<Name>_ica.mat`, with the choice (variable `choice`: `remove`, `source`, `model`,
  `replacedBy`, `kept`), and the warning `EphysDataset:prepareICA:ChoiceVoided` names the file. Putting the choice
  back in the manifest uses that model again. If the copy cannot be made, `<Name>_ica.mat` is not replaced
  (`EphysDataset:prepareICA:Keep`). See
  [file-formats](documentation/file-formats.md#a-model-kept-with-a-choice-by-hand-name_ica_keymat).
- **A Main shank (%) column in the ICA components window**, for a model fitted over all channels together on a
  probe with two or more shanks: the shank carrying most of each component and its share of the summed squared
  mixing weights. Sorting by it groups the components by shank, the largest share first.
- **Rerun current** and **Rerun ticked** on the pipeline app's Artifacts tab work out again what the denoising
  steps keep, for the active dataset or every ticked one: artifact detection reads the recording again, and the ICA
  model is fitted when its settings or the recording changed. `EphysPipeline.artifactIntervalsFor` takes `Refresh`
  and gives the detection's per-channel summary as a third output.
- **The Copy tab copies each recording's Intan impedance file** (`<SUBJ>_<yyMMdd>_<HHmmss>_impedance.csv`, which RHX
  saves beside the recording folders) into its session folder. A recording takes the file of its day nearest its
  start, before or after it: RHX saves the impedances just before a recording, under its name, or just after it. The
  table's new **Impedance** column names it; a file no recording takes is named in the log. `findCopySessions` gives
  it in the new `ImpedanceFile` column, and `copySessions` copies and verifies it with the session's files and
  records it in `session_manifest.json` (`impedance`). Clean up keeps it. A session copied before is completed with
  its impedance file by the next copy (`resume`).
- **An impedance viewer** (`ImpedanceViewer`; the pipeline app's **Impedance** in the Project tab's Tools panel, on
  when the dataset has an impedance file, and **Dataset → View impedance...**): one impedance file as a sortable table, the probe with each site colored by its impedance (switched-off channels crossed out, a color
  bar whose top is the 95th percentile, so one open channel does not wash out the rest), and a histogram of every
  channel or of each shank drawn over each other. **Log scale** spreads the colors and bins over the logarithm of the
  magnitude; **Color the table rows** colors the table as the probe. Clicking a
  row marks its site, and clicking a site or a shank selects its rows. `readImpedance` reads a file into a table
  (with each channel's hardware number, the probe's `chanMap` value), `impedanceFiles` lists a folder's files with
  when each was measured. See [ImpedanceViewer](documentation/ImpedanceViewer.md).
- **Has impedance** in the pipeline app's Project tab **Status:** boxes: ticked, the table shows only the datasets
  with an impedance file (one in the dataset's folder, or beside it measured on the recording's day: the
  file the **Impedance** tool opens). It lists folders, so it is looked at only while ticked.
- **Line noise removal in every step, with its own tab** (the pipeline app's Artifacts tab, **Line noise**; the
  config's new `LineNoise` section; a dataset's `ArtifactConfig.LineNoise`). With **Remove line noise** ticked, the
  mains hum (60 Hz or 50 Hz and the harmonics chosen) is fitted window by window and subtracted from every read of the
  recording: artifact detection, the noise level of the artifact fill, the sorting `.bin`, spike detection, every
  derived signal, the ICA fit when it comes before ICA, and Visualize's *As the pipeline*. Until now only the Signals
  step removed it (`Signals.LineNoise`, with no control in the app). A read takes the fit's settling time beyond each
  end and drops it (`EphysDataset.lineNoiseMargin`), so a window reads what one run over the whole recording gives.
  The tab's status line says what is removed from the active dataset, or why a run would stop. Off by default.
- **The order of the denoising steps** (the Artifacts tab's **Denoise order**, under **Dataset**; the config's new
  `Denoise.Order`; a dataset's `ArtifactConfig.DenoiseOrder`): any order of the line noise, ICA and the reference.
  The default, *Line noise → ICA → Reference*, is the order the pipeline used before. Every read takes the steps in
  that order (`EphysDataset.applyDenoise`, `denoiseSteps`; `readChunkUV` and `readWindowUV` take `Until=`). The ICA
  model is fitted on the recording as the steps placed before ICA leave it, so moving a step across ICA, or changing
  the line noise placed before it, fits a new model. `deriveSignals` takes the same order, records another order than
  the default in `info.denoiseOrder`, and reads the recording once more for each further group of signals that take
  different steps. The settings tabs follow the order. The pipeline diagram draws the line noise and the order. In
  the default order with the line noise off, nothing changes: the models, outputs and hashes made before stay
  current. See [The order of the denoising steps](documentation/EphysDataset.md#the-order-of-the-denoising-steps).
- **The automatic artifact detection takes a place in the denoise order.** **Denoise order** lists **Detection** too
  while **Enable automatic detection** is ticked, and the Detection tab moves with it; `Denoise.Order` and
  `ArtifactConfig.DenoiseOrder` hold `"Detection"` (`EphysDataset.DefaultDenoiseOrder`; an order of the three
  denoising steps alone, as configs saved before hold, puts it last). The detection reads the recording as the steps
  before it leave it (`readChunkUV(..., Until="Detection")`). Placed before ICA, the ICA fit leaves out the detected
  periods as it leaves out the manual ones, so large artifacts take no components of their own: `prepareICA` detects
  first (`ArtifactPeriods=` takes the periods instead; the pipeline passes its cached detection), records it in
  `fit.detected`, and holds the detection settings in the model's key, so changing them fits the model again. The
  line noise still leaves out only the manual periods. The Selection tab scores a stretch on the signal as the
  detection reads it, and the pipeline diagram says where it reads. New `EphysDataset.configBefore`, `detectsBefore`
  and `detectionOrderKey`. Last, the default, nothing changes: the artifact cache, the ICA models and the outputs'
  hashes made before stay current. See
  [Where the automatic detection reads](documentation/EphysDataset.md#where-the-automatic-detection-reads).

### Changed

- **Ambiguous sessions can be copied.** On the pipeline app's Copy tab, a row marked *ambiguous* can now be ticked
  and copied like any other. It is still marked, and still not ticked for you. Each such row is copied on its own: the
  recording without an ePsych file, an ePsych file into its own folder. In scripts, `copySessions` takes
  `IncludeAmbiguous=true` (default false). A scheduled copy still leaves ambiguous sessions alone.
- **CI runs the test suites in parallel jobs.** Every suite in one job took about two hours (122 to 148 min); the
  suites are now split over up to eight jobs of about equal time, about 16 min of tests each for a full run
  (`.github/scripts/shard_suites.py`, balanced by the times in `suite_seconds.json`). A long suite that takes
  sections (`test_EphysFigGenApp`, 56 min) is cut over several jobs as runs of consecutive sections. Every suite and
  every section still runs, in exactly one job. `TestSections.done` prints once, and `test_EphysFigGenApp` calls it at
  its end: its last section was timed to the end of the whole run. On a pull request, a suite that takes sections
  now runs only the sections the change reaches (`select_suites.py --sections`); a push to `main` still runs every
  section.
- **The lamp of the lab database is in the same corner everywhere:** the right end of the status bar, now also in the
  dataset browser (which had none) and in the manifest viewer (which had it at the top).
- **A run started in the pipeline app no longer waits for the lab database at its end.** The app's timer sends what the
  run recorded; a script's `run()` still sends for up to 10 s (`EphysPipeline.FlushLabRecords`).
- **The Log says it in one way when something was not recorded in the lab database:** *Lab database: the ... was not
  recorded (reason).*, and *kept* for a record that is. A background precompute now logs what it sent.
- **`validate` warns of a Dpi or figure size the analysis app cannot open.** Export Dpi outside 10 to 2400, a figure
  width or height outside 2 to 200 cm, or report Dpi outside 10 to 1200; a script can still run such a config
  (`EphysAnalysisConfig.validate`).
- **The pipeline app's buttons that act on ticked rows now say "ticked".** **Assign to ticked datasets**, **Match
  behavior for ticked** and **Write behavior for ticked** replace the "selected" names.
- **Assign to all datasets asks before it replaces anything.** When a dataset would lose another probe of its own or
  its excluded channels would change, choose **Replace** or **Cancel**.
- **Cancel says what really happens.** The pipeline app's status line, tooltip and close question now say the dataset
  in progress may be left unfinished (marked canceled); they said it would finish.
- **Clearer hints in the pipeline app.** Exclude channels, Reset cuts and the grayed-out Trials buttons explain
  themselves. The Spikes tab's line no longer mentions sorted units. The next-step hint counts sorted datasets only
  when Sorting is on. A scan that finds nothing says so on the Project tab. The guide now sends bad channels to
  **Bad** on the Artifacts tab (Exclude channels alone leaves them in the Signals and Spikes outputs), and covers
  switching on the Behavior step and pressing **Load** on the Trials tab.
- **The analysis app is easier to start with.** Help has a new **App guide** item. The empty preview and Alignment tab
  say to set **Project root**, press **Scan** and click a recording. Removing a figure or panel says **Edit > Undo**
  (Ctrl+Z) brings it back. The **Test report** and **Name pattern** tooltips say what enables the report and give an
  example pattern. A config that cannot be opened is named, with what to do next. The guide gives the window as **Pre
  (s)** -0.2 and **Post (s)** 0.8 (before the event is negative).
- **The dataset browser asks before it forgets all computed results.** **Cache > Forget all computed results** now
  asks **Forget** or **Cancel**; Cancel is the default. `forgetAll` in a script does not ask.
- **The dataset browser says what to do next.** Browse reminds you to press Scan, a scan that finds nothing says so,
  "not scanned" messages say to press Scan, and the tooltips of the script's Remove and Run now buttons say when they
  are unavailable. The checkbox is now *Run it after each Compute or Raw Data*; the hint under the table mentions
  Variables cells; the shortcuts window lists the Variables cell and the Edit variables menu items.
- **Validate warns before a run about measures and baselines that will not be used.** It says when a trial panel with
  several measures draws only the first or runs no test between them, and when a PSTH, heat map, firing rate, tuning
  curve or unit correlation layer will be skipped because its baseline or bin does not fit. These are warnings: the
  run still goes on (`EphysAnalysisConfig.validate`).
- **ICA before a local reference it does not clean is now pointed out.** ICA does not clean a reference channel that
  sits in its own group, so with ICA before the reference (the default **Denoise order**) what ICA removed comes back,
  inverted, when that channel is subtracted. The plan's Note says so on the rows that take both steps (and the run
  log, for a run started without **Show plan**), and scripts get the warning
  `EphysDataset:icaProblems:LocalReferenceNotCleaned`; `EphysDataset.icaProblems` returns the text as a second output,
  `[p, notes]`. Nothing is stopped and the results are unchanged. To avoid it, put **Reference** before **ICA** in the
  Denoise order, press **Fit again** and choose the components again.
- **The plan says when an export's trial pairing is not approved.** The Export row's Note asks you to review it on the
  Trials tab before the run.
- **Clearing or replacing a behavior session says that the old behavior file stays.** The status bar names
  `<Name>_behavior.mat` and says the NWB export does not use it until the Behavior step is run again.
- **Loading a dataset for analysis warns when its behavior file is of another session.**
  `loadAnalysisSource:OtherSession`; the trials and derived events are still used, unlike in the NWB export.
- **The legend says which line style is which trial group.** In spectrum, coherence and phase coherence panels whose
  colors name channels or pairs, the legend now also has a gray line per group, such as *Hit (line style)*.
- **The pipeline app's Dataset boxes list only the ticked datasets** (every dataset when none is ticked), and so
  does the Review tab's Datasets table. A dataset made active by a click on its unticked Project-table row is no
  longer added to them. Opening a tab with a Dataset box (or Review) while the active dataset is unticked makes the
  next ticked dataset active, so the tab works on the one its box shows. Choosing an unticked dataset under
  **Dataset → All datasets** while such a tab is shown opens the Project tab on it.
- **The pipeline app's Review tab loads a sort only when you press Load dataset.** Clicking a row of its Datasets
  table, picking a sort in a row's **Sort** cell, opening the tab or choosing another dataset on any tab now only
  names the sort to review (in the folder field and the summary) and clears the plots; the new **Load dataset**
  button, first below the table, reads it. Before, each of these read the sort at once, which is slow for a large
  sort on a share. `syncReviewDataset(Load=false)` names the sort without reading it.
- **A bad channel is now left out of every step, as if it had not been recorded**, whether or not the box on the
  Artifacts tab's Bad channels tab is ticked: the common reference, the ICA fit, artifact detection, spike detection,
  the sorter's chanMap and the Signals step, so the exports. Before, a channel on the Bad list was still read
  everywhere while **Leave out bad channels** was off. The box is now **Find bad channels automatically**
  (`Artifacts.ExcludeBadChannels`, the same name in configs and scripts): it only finds the bad channels of a
  dataset whose list was never set. `EphysDataset.excludedChannels` always holds `BadChannels`. A dataset with bad
  channels marked while the box was off fits its ICA model again (a manual choice of components is voided) and its
  outputs read as stale, since the channels they used changed.
- **Detection placed before a denoising step now fills the artifact periods at its place in the Denoise order.**
  Every read that passes it (ICA and its fit sample, the references, the line noise, and through them the sorting
  `.bin`, spike detection and the app's views) has each detected and manual period replaced on every channel by a
  straight line between the 1 ms means on either side, so the steps after it read no artifact: ICA no longer
  spreads an artifact over its components' time courses. A read cut inside a period reads the rows around it, so a
  window equals the whole-recording read. The detection is taken from the one the dataset holds
  (`EphysDataset.holdDetection`, which the pipeline and the app call), else from `<Name>_artifacts.json`, and only
  then detected (`EphysDataset.fillPeriods`). `readChunkUV`, `readWindowUV` and `applyDenoise` take `FillPeriods`;
  `EphysDataset.detectionFingerprint` is the key `EphysPipeline.artifactFingerprint` returns, and
  `EphysDataset.fillsAtDetection` says whether the reads fill. The Artifacts plot draws the periods as the
  detection reads them, and says so. ICA models fitted with Detection before ICA are fitted again (their components
  are chosen again), and outputs made with Detection placed before a step are stale. The default order, Detection
  last, is unchanged. The Diagram tab's *Every parameter* view draws the Artifacts branch at Detection's place in
  the run of denoising boxes, with a *Fill artifact periods* box there that leads on to the steps after it, and the
  overview's recording box lists *artifact detection: periods filled* at that place.
- **The sorting `.bin` is written band-pass filtered, 300-6000 Hz, by default**, so phy, which reads it, shows the
  spike band the sorter sorted instead of the broadband signal. The sorter still filters as it always does. The
  pipeline app's Sorting tab has **Write the .bin filtered (for Kilosort4 and phy)** with **High-pass (Hz)** and
  **Low-pass (Hz)** (0 = no low-pass): `Sorting.BinFilter`, `BinHighpassHz`, `BinLowpassHz`, and on a dataset
  `BinFilter`, `BinHighpassHz`, `BinLowpassHz` (`writeSortBin`). The filter is zero-phase (a 4th-order
  Butterworth) and filters each chunk with its neighbors in view, so no file boundary leaves a transient. The
  `.bin`'s sidecar names it (`filter`). A dataset's `.bin` is written again at its next sort, and a sort made from
  the unfiltered `.bin` reads as stale in the plan while the filter is on; untick the box to write the broadband
  recording as before. A low-pass at or above half the sample rate is refused
  (`EphysDataset:writeSortBin:LowpassAboveNyquist`).
- The lab database looks as it does in the lab's other programs (the client's guide, "One shape for every
  program"). The menu entry reads **File → Lab Database...** in the pipeline app, the analysis app and the dataset
  browser (it read **Database...**). Without the client, the lamp's place holds a grey button, **Database: not
  available**, that says why (it read "Database: attention", in red). The lamp has a column of 190 pixels at the
  right end of the status bar of the pipeline app and the analysis app. `run_all_tests` holds the new
  `LabBridge.isolate()` for the whole run, so no suite reads this computer's database settings, puts a record in
  your outbox or starts your sender. The client submodule is at its current main.
- **`Signals.LineNoise` moved to the `LineNoise` section.** A config or script that sets `Signals.LineNoise` has it
  moved there when it is loaded or assigned (a `LineNoise` section of its own wins), so it now applies to every step,
  not only the Signals step. A derived signal's hash counts it as before, so its files stay current.
  `EphysPipelineConfig.artifactConfig(A, R, I, L, D)` takes the `LineNoise` and `Denoise` sections.

### Fixed

- **A copied ePsych session that EPsych recorded itself is filed as a copy of EPsych's record.** The copy's behavior
  record took its time from the file's name, in whole seconds, so the lab database client held it as one that says
  something else. It now says the start saved in the file (`Info.StartTime`), and no trial for a session that has none
  (`LabCapture.copiedSession`). A stitched file keeps the time it was paired by.
- **Nothing the lab database client does can stop an app or a step, or hide a run's error:** every function of
  `LabBridge` catches its own errors. `LabBridge.flush` gives `unreadable` (damaged records) in every case.
- **A drag on the pipeline app's Artifacts plot ends when you let go of the button.** On a plot slow to draw, the moves
  still waiting were drawn after the release, so the plot went on moving. The plot now goes to where the button was let
  go, in one redraw, and stops. A click on the strip under the plot let go while the signal was still being read could
  also start a drag that nothing ended; it no longer does.
- **Assigning a probe no longer warns of a mismatch for a probe with fewer sites than channels, and the Probe tab
  crosses out the right sites.** **Assign to ticked / all datasets** counts a mismatch as a run does (more sites than
  the recording has channels; `onAssignProbe`). On a recording with channels disabled at acquisition, the Probe tab's
  picture crossed out the sites of the excluded rows' numbers, not of their electrodes; it now crosses out each
  excluded channel's own site (`onProbeSelected`). What a run excluded was right.
- **A probe with fewer sites than its headstage has channels is matched to a recording with disabled channels.** With
  a 16-site probe on a 32-channel headstage and one of the probe's channels disabled at acquisition, the recording
  holds channel numbers the probe does not have, so the probe's `chanMap` was read as rows: every site after the
  disabled channel was one row off in the sorter's probe, the CSD columns, the channel layout and the analysis, and the
  run's check said "ok". `EphysDataset.probeOnChannels` now matches by hardware channel number when the probe's
  `n_chan` is larger than the recording's channel count and every recorded number is below it. Sorts, CSDs and figures
  made from such recordings used wrong site positions: make them again.
- **Channel lists copied to other datasets go to the same electrodes.** The Artifacts tab's **Apply to ticked
  datasets** (the Bad list) and the Probe tab's **Apply to ticked datasets** and **Assign to all datasets** (the
  Exclude channels list) copied the list by row. On a recording with a channel disabled at acquisition every row after
  it is another electrode, so a good electrode was left out and the one meant was kept. Channels are now matched by
  hardware channel number, and the status bar names those a recording did not record (`onBadChannelsEdited`,
  `onApplyExclude`, `onAssignProbe`). Check the Bad and Exclude lists of recordings with disabled channels that were
  set this way.
- **The Trials tab no longer keeps the pairing of a session the dataset no longer has.** After **Associate file...**
  with another session, **Clear**, or a run that matched the dataset to another session (**Re-match existing**), the
  tab kept the old pairing, and **Write behavior .mat** or **Approve pairing** could put its cuts and trial times on
  the new session's trials when the two had the same number of trials. The tab is now emptied; press **Load** to pair
  the new session (`onAssociateBehavior`, `onClearBehavior`, `runPipeline`).
- **A move keeps the source files when their copies could not be recorded for the lab database.** When the record
  could not be written on this computer (a full disk, for example), the files were removed all the same
  (`LabCapture.transferred`). They now stay where they were, also when it is a second copy of a changed file that
  could not be recorded.
- **Clean up waits for a Run's output copies.** It could delete or move output files that were still being copied to
  their destination. It now refuses until the copies are done or stopped with **Stop copying...** (`onCleanupRun`).
- **Writing a note or setting a star no longer deletes notes and stars written elsewhere.** The analysis app wrote
  back the whole file as it was at the last **Scan**, so a dataset note typed since in the pipeline app, or a star set
  on another computer, was lost. `DatasetNotes.setNote` and `DatasetFavorites.star` now read the file again and change
  only the one entry, and the notepad shows a note as it is on file when you open it.
- **Editing the variables of several datasets no longer copies the first dataset's label and description onto the
  others.** Pressing **OK**, even without an edit, replaced them (`VariableDialog`). Each dataset now keeps its own
  until you edit that field, and the window says when they differ. Check variables edited on several datasets at once
  if their labels or descriptions differed: the replaced text is not in the manifest's history.
- **The analysis app's Variables window no longer undoes changes made elsewhere.** A variable recorded in the pipeline
  app after the dataset was loaded was removed when another variable was edited. **OK** now writes only what you
  edited onto the manifest as it is at that moment (`VariableDialog.mergeEdits`).
- **Editing variables in the dataset browser keeps changes made elsewhere.** The **Variables** window and
  `EphysDatasetBrowser.setVariables` wrote back every variable as it was at the last **Scan**, undoing edits made
  since in another window. Only the variables changed are written now.
- **Channels, units or shanks mistyped in the figure editor no longer mean "all".** Text such as `1-16` or `16:1` was
  dropped without a word, so a figure could draw every channel, and `[1 2 3]` kept only channel 2. The Figures tab now
  reads `[1 2 3]`, `1;2;3` and `1:2:7`; text it does not understand is not applied, the row goes back to what it held,
  and the status bar says why (`gatherFigureEditor`). Max units, Depth range, X, Y and Color limits, a trial panel's
  bins and an STRF's skip do the same.
- **A range typed backwards (`32:17`) is refused instead of read as blank.** In the Probe... window, the dataset
  browser and the figure editor it meant every channel, or was left out of a longer list; now the message says to
  write the low end first (`parseNumbers`).
- **A number typed with a decimal comma is no longer read as another number in the pipeline app.** "4,5" ran as 45.
  Such text in the Spikes tab's number fields, a one-number Kilosort4 field, a good-unit criterion, the TDT gain or
  Max workers is now refused, and the status bar says why (`gatherSpikesSection`, `gatherSortingSection`,
  `gatherAcquisitionSection`, `gatherParallelSection`). Check a threshold, criterion or TDT gain you typed with a
  comma.
- **The CSD's Surface depth and Above fields no longer misread typed text.** "0,2" was read as 2, and text such as
  "0.2 mm" was ignored while the field still showed it. Such text is now removed from the field, which is left blank
  (the default), and the status bar says so (`gatherConvertConfig`).
- **Limits and bin edges with many decimals are no longer rounded by the figure editor.** The Figures tab showed about
  4 decimals (0.123456 as 0.12346) and any later edit, such as the line width, saved the rounded number. X, Y and
  Color limits, Depth range, a trial panel's bins and an STRF's Skip are now shown in full (`applyFigureEditor`).
- **OK in the Downsample signals window no longer rounds the rates already set.** A rate such as 1017.2526 Hz became
  1017.25 Hz when OK was pressed with nothing changed, in the analysis app and the dataset browser
  (`DownsampleDialog`).
- **Opening the analysis app on a folder keeps the last config's Downsample... and Filter... settings.**
  `EphysFigGenApp(folder)` and the pipeline app's Open analysis app (`openSource`) dropped them, so figures were drawn
  from the unfiltered signals at full rate, and Save wrote the loss.
- **An output folder listed twice counts once.** The analysis app (`gatherSourceSection`, **Add...**),
  `EphysAnalysisRunner` and a generated script made two datasets of it, so a figure across sessions averaged one
  recording twice and counted it twice in n. The first of each folder is kept (A and A\ are one folder), **Add...**
  says when a folder is already listed, and a run's log names the entry left out
  (`EphysAnalysisRunner.selectedFolders`).
- **A trial without a response code no longer stops a run with a report.** `reportSummaryTables` failed on a NaN
  `RespCode`, which ended the whole run; such a trial now counts among all trials and under no response word.
- **A report's caption says which panels have an event, a window or trials of their own.** `figureCaption` gave the
  figure's alignment for every panel; it now names each panel that differs and what it has (*psth_1: aligned to Stim
  offset*), and says the figure's event, window and grouping only when a panel uses them. A figure without a title of
  its own no longer names its event when every panel has another.
- **A panel with its own event, window or trials says so on the figure.** `renderFigure` drew a PSTH aligned to *Stim
  offset* in a figure aligned to *Stim onset* with nothing to tell them apart; the panel's title now says *aligned to
  Stim offset*, *window [-0.1 0.3] s* or *its own trials (Hit, groups by Level)*, in the caption's words, and a figure
  on the probe says it in a line under its title. Figures whose panels all follow the figure are unchanged.
- **An auROC caption counts each unit once.** With one figure per trial group, or a fixed layer repeated on every
  page, `figureCaption` added the same units again for each page (*of 12 units* for 6); `figureAurocCalls` now says
  which units each page tested.
- **A session figure's heading in the report shows its sessions, name and subject.** `{Sessions}` printed 1 and
  `{Name}` and `{Subject}` nothing, though the figure itself was right.
- **A figure on the probe no longer shows one color bar for tiles on different color ranges.** `renderProbeFigure`
  kept only the bottom-left tile's color bar, though each heat map or spectrogram tile has its own automatic range; a
  tile on another range now has a small color bar of its own. The colors are unchanged; type two numbers in **Color
  limits** to put every tile on one scale.
- **A PDF report no longer cuts off the end of a long summary page.** The recording, trials and units tables, the list
  of figures that failed and *Pages by observation* were all drawn on one page, and what did not fit was lost; they
  now go on over as many pages as they need, and long lines are wrapped. The title page does the same
  (`writePdfReport`).
- **Data tips on spectrograms, coherograms, ITPC maps and STRFs give the row's frequency (or octaves, or ripple
  density), not its row number.** On a linear frequency axis, and in every stack, the tip read for example "Frequency:
  7" for the 28 Hz row; it now reads "Frequency: 28 Hz" (`FigureDataTips`, `drawImageStack`). A PSTH heat map of more
  than 40 groups names the group, a correlation map of up to 40 units names both units, and a row nothing names is
  left out of the tip.
- **Data tips on a heat map of more than 40 rows name the unit or channel, not its position in the picture.** After
  sorting by depth or modulation the number shown belonged to another channel (`renderHeatmap`).
- **Data tips on a member session's faint trace in a stack of channels give the session's own amplitude.** They gave
  the trace's place on the stacked axis, its row's offset included (`drawContinuousPanel`).
- **A data tip on a correlation map of more than 40 units names both units of the cell** (`renderCorrMap`).
- **A data tip on a stacked spectrogram, coherogram or ITPC map gives the block's trial group**, not its row's value
  under *Layer* (`FigureDataTips`).
- **The ICA components window shows what a run removes after Fit again** (`ICAComponentsDialog`). With the components
  picked automatically, a new model comes with new suggestions, which every step removes at once. The window showed
  nothing ticked, so after Cancel components were removed that it had shown as kept. It now ticks them and says so. A
  choice made by hand is still never replaced by a suggestion.
- **The manifest viewer marks excluded channels on the right sites when channels were disabled at acquisition**
  (`ManifestViewerApp`, Timeline & probe). The red crosses, circles and channel numbers were on the wrong sites. The
  sites are now matched to the recording's channels by hardware number, and the sites not recorded are left out and
  counted in the title.
- **A click on a shank picks that shank's channels** (`ProbePicker`; **Probe...** beside **Signal channels**). It
  picked a kcoords group of the probe map instead: 14 of 16 channels on a shank with sites in groups of their own, or
  every shank when the map has one group. Picks made this way before may lack channels: check them.
- **Probe rules count everywhere in the pipeline app.** A dataset that gets its probe from a probe rule was still
  treated as having the default probe, or none, by the Project table, the Probe tab's color, the next-step hint, the
  Artifacts, Visualize and Review plots and **Optimize for probe**. They now use the rule's probe, as a run does (the
  table reads `rule: <file>`), and editing the rules updates the Project table and the Artifacts plot at once
  (`onConfigChanged`, `applyConfig`, `activeProbeFile`, `refreshDatasetsTable`, `onOptimizeKS4ForProbe`).
- **The Probe tab no longer shows MISMATCH for a recording with channels switched off, or for a probe with fewer sites
  than channels.** It now checks as a run does, and the "sorted" count no longer subtracts excluded channels that have
  no site (`onProbeSelected`).
- **The artifact preview says when it is out of date.** Changing the bad or excluded channels, the channels left out
  of the reference (**Left out**) or the ICA components after Detect / Preview now marks the preview as out of date at
  once, and the Visualize tab stops shading it as what a run removes (`drawArtifactView`, `vizDetectedIntervals`,
  `onReferenceExcludeEdited`).
- **Suggest no longer replaces a channel list set by hand without asking.** For the bad channels and for Left out, a
  question shows both lists first (`onSuggestBadChannels`, `onSuggestReferenceExclude`).
- **End on a stretch of the Artifacts plot keeps its width.** It showed only the last 20 samples (`onArtViewInput`).
- **The Visualize tab says when a cut-off is not applied.** A High-pass or Low-pass at or above half the signal's
  sample rate, or a High-pass at or above the Low-pass, was left out in silence; the line under Show now says so in
  amber (`applyVizSettings`).
- **The Spikes preview says that it does not apply the artifact periods.** The Spikes step erases or rejects them, so
  the preview's thresholds and counts can differ (`onSpikesPreview`).
- **Background sorting no longer reports failed or stopped runs as complete.** When any run failed, did not start or
  was stopped, the status bar and log give the numbers done, failed and stopped (`pollKSRuns`).
- **A note typed on an out-of-date Review table can no longer land on another unit.** It is not saved while the folder
  is being sorted again, or after its sort changed; press Refresh and type it again (`onReviewNoteEdited`).
- **The Spikes tab's Preview and Neighbors buttons say why when a number is mistyped.** They did nothing visible
  (`onSpikesPreview`, `onSpikesNeighbors`).
- **0 Hz in the Artifacts tab's High-pass field no longer becomes an almost-zero cut-off.** The cut-off in force is
  put back and the status bar says to untick High-pass before detecting (`gatherArtifactsSection`).
- **The help for Kilosort4's highpass_cutoff no longer says the .bin is written unfiltered.** It is band-pass filtered
  first while "Write the .bin filtered" is ticked (`ks4ParamHelp`).
- **A Scan no longer loses ticked datasets silently.** Ticked datasets that `EphysPipelineApp`'s Scan does not find
  (folders renamed or moved, another root) are named in an alert, and the config and the Run tab count only what is
  ticked.
- **A field that cannot be read no longer lets unsaved changes disappear.** With text such as `abc` in Max workers,
  closing the app, New and Open now name the field and wait until it is corrected.
- **A run that stopped by an error no longer reads "Finished ... 0 error(s)".** The Run tab and the status bar say
  Finished, Canceled or Stopped by an error.
- **The Scan progress dialog has its Cancel button.** A canceled scan leaves the project as it was listed before.
- **Refresh metadata reports the datasets it could not read**, and can be canceled (`onRefreshMetadata`).
- **A session copy that ends during a run no longer changes the Project root.** With "open the copied sessions as the
  project" ticked, the root changed but the scan was refused, so the config no longer matched the open project. The
  project now stays, and the status bar and the Copy tab's log say which folder to scan once the run has finished
  (`finishCopyRun`).
- **Approve pairing no longer says "saved" when the manifest could not be written.** The pairing stays shown as not
  recorded, and **Approve, next** stays on the dataset (`onTrialsApprove`).
- **Generating a synthetic dataset during a run no longer says the project was scanned.** It says to scan once the run
  has finished; without a run, it says so when the scan did not list the new dataset (`generateSynthetic`).
- **A mistyped project root no longer empties the dataset browser.** **Scan** (`EphysDatasetBrowser.scan`) now checks
  that the folder is there before it leaves the open project; before, the datasets, the result, the sessions and
  unsaved ticks were gone. A `\` after the same folder no longer counts as another project, and changing project saves
  the ticks and settings of the one before first.
- **Scanning another project in the dataset browser uses that project's own name pattern.** The **Scan** button
  applied the previous project's pattern, still in the **Pattern** field, over the saved one, so subjects and dates
  could be read wrongly. A pattern you type, or give to `scan`, still wins.
- **The dataset browser says when a result is out of date because the files changed.** After a new sort, phy curation
  or a tag edit, a **Scan** marked the datasets *old* but the summary and `B.ResultCurrent` still called the result
  current. The summary now begins *Out of date: outputs changed*.
- **The dataset browser says when spikes and signals would be computed with different channels.** With both ticked in
  **Data**, the **Channels** tab showed only the first one's shanks and channels. The note under the fields now says
  *The picks differ* and lists both; what is computed is unchanged.
- **A config value the app cannot show no longer keeps the app from opening.** A value such as a report Dpi above 1200
  is now an alert (`openConfigFile`); opened on a folder (`openSource`), the app makes a quick look config and says
  why.
- **After a run that stopped, Open report no longer opens the previous run's report.** It opens only a report the
  stopped run wrote, and Open figure folder is off (`onRunExport`). A test report whose run stopped keeps the run's
  own message instead of saying it was canceled (`onTestReport`).
- **The preview of a Starred only figure on the probe goes out of date when the stars change.** With as many units
  starred as before, the old tiles were still shown as *Drawn* while Generate drew the new ones (`figureViewKey`).
- **A click on the floating legend's box no longer adds a legend panel.** In Arrange mode, a click that moved the
  pointer a pixel or two, or a drag that ended where it began, added a legend panel to the figure; now it changes
  nothing (`onArrangeMoved`).
- **The notepad no longer moves to the wrong unit when you change datasets.** An open notepad could move to the newly
  picked dataset while still on the previous dataset's unit number, so a note could be saved on the wrong unit; it now
  stays on its note when the new dataset lists no unit (`selectDataset`).
- **Open from database opens every session you select.** With several sessions selected (Ctrl-click or Shift-click),
  only the first was opened, without a message (`LabLocatorDialog`).
- **A file that two steps list belongs to the step recorded last in the lab database.** After Signals, Behavior and
  Signals again, the extract file was looked up in the older Behavior record: figures and exports that read it lost
  their link to it, a transfer counted it as a file no step wrote, and a move removed it without recording where it
  went (`LabCapture`).
- **NWB units say what their amplitude is.** `exportNWB` described the `amplitude` column as Kilosort's for every
  sorter; it now says that it is not in µV and what it is for Kilosort4 and for a SpikeInterface sorter.
- **The test runner no longer says Passed for a MATLAB that crashed.** `tools\Run-Tests.ps1` counts a run whose MATLAB
  crashed, was ended or left no exit code as failed (exit 1), and keeps the exit code of a `-Visible` or
  `-Interactive` run so it can be read.
- **`Run-Tests.ps1 -Each` runs a suite that has no sections.** It ran nothing and reported Passed; the suite now runs
  whole.
- **A benchmark that runs too long leaves no MATLAB behind.** `tools\Bench-FigGen.ps1` ends the MATLAB that its
  launcher started, not the launcher alone.
- **A change to a shipped probe file now runs its tests.** `select_suites.py` chose no suite for most files in
  `pipeline/probes`.
- **The Probe tab says CHECK, in amber, when a recording's sites could not be matched by channel number.** That is a
  recording whose channel numbers are not 0..n-1 (channels disabled at acquisition) and include numbers the probe does
  not have: its chanMap is then read as rows (`onProbeSelected`; see the TODO file on `probeOnChannels`).
- **A units-only edit in the Variables window keeps a value recorded elsewhere since.** The value on file takes the new
  units; a value typed in the window is still written with the units the window showed (`VariableDialog.mergeEdits`).
- **The shipped probe file `pipeline/probes/A4x8_5mm_100_200_177.json` holds the A4x8 probe.** Under the A4x8's name
  and notes it held the geometry of an A1x32-Poly3-10mm-50-177 (one shank, three columns 50 µm apart), saved by the
  probe designer after a second Fetch. It is regenerated from the probeinterface library with `probe_tool.py`: four
  shanks 200 µm apart, eight sites 100 µm apart on each, `kcoords` 0 to 3. Its contacts are in order (contact *i* on
  channel *i*, 32 channels), as a fetched probe is before it is wired: map it for your package and headstage in the
  channel mapper before sorting with it. A dataset sorted or laid out with the old file used the Poly3 geometry.
- **The example mapping `H32_A1x32_RHD2132` is the H32 example again.** The shipped file held an A4x16-Poly2 / H64LP /
  RHD2164 chain with a dataset's rows, saved over the example by **Save mapping...**; the mapper also opens this
  mapping when it remembers no chain. The example is restored (as in `pipeline/testdata/channelmapper`), and the other
  chain is kept as `H64LP_A4x16-Poly2_RHD2164`.
- **A dataset variable typed with a comma is no longer stored as a different number.** `1,5` was saved as 15 and `3,4`
  as 34 (`DatasetVariables.parseValue`, the Variables window). A value with a comma is now kept as text, or refused
  when the variable's Type is Number; this includes `1,200`, so type `1200`. Check variables you typed with a comma
  before: the stored number is not corrected.
- **Editing the variables of several datasets no longer changes the units of values you did not touch.** With 1200 µm
  on one dataset and 1.2 mm on another, **OK** saved the second as 1.2 µm (`VariableDialog`). Each value left alone
  now keeps its own units, and the window shows which dataset has which. A value you type takes the Units field's
  units. Check variables edited on several datasets at once if their units differed.
- **Tables say when a variable's column mixes units.** `DatasetVariables.columns` (the `var_` columns of
  `sessionTable`, `epochMatrix`, `populationAnalysis` and `EphysProject.gatherMetadata`) labeled 1200 µm and 1.2 mm
  with the first dataset's units. It now warns (`DatasetVariables:MixedUnits`) and lists every unit in
  `VariableUnits`. The values are not converted.
- **Trial panels no longer test measures of the same trials as if they were independent groups.** With several
  measures in one trial distribution, histogram or scatter, and the measures themselves as the levels compared, the
  panel printed a rank-sum, Kruskal-Wallis or t-test p that assumes separate groups of trials. No test is run there
  now: the corner reads *no test (same trials)* and the caption says why (`trialPanelStats`, `trialStats`,
  `trialStatsText`, `statText`, `figureCaption`). Tests between trial groups, parameters or sessions are unchanged.
  Figures that showed such a p should be redrawn.
- **A trial panel's caption gives each measure its own unit.** With a delay and a count in one panel, the count was
  written in ms (or the delay without a unit) (`trialStatsText`).
- **Different trial measures are never pooled into one mean.** When neither the series nor the categories were
  *measure (layer)*, a trial panel with several measures averaged and tested them together and counted each trial once
  per measure. It now draws its first measure and says that the others are not drawn (`trialPanelStats`).
- **One panel's baseline or bin setting no longer stops the whole figure.** A probability baseline of another length
  than the window, a z-score baseline of fewer than two bins, or a unit correlation bin longer than the windows skips
  that layer with the reason, and the other panels are drawn (`figureLayerError`, `computeCorrMapPanel`).
- **A trial filter with "!" before a comparison is refused instead of picking the wrong trials.** MATLAB reads
  `!TrialType == 1` as `(!TrialType) == 1`, so it kept only the trials whose TrialType is 0. The message now shows
  both readings and how to write each (`TrialType != 1`, `!(TrialType == 1)`). A saved filter or derived event written
  this way stops until it is rewritten (`tableFilterFcn`).
- **A trial filter may mix `&&` and `|` when parentheses separate them**, as in `(Hit && Depth > 1) | Miss`. It was
  refused with the advice to use parentheses (`tableFilterFcn`).
- **One trial without a timestamp no longer turns off the timing check of a pairing.** The other trials are still
  checked against the trial line, so a glitch pulse plus a missing pulse is found. When no trial has a timestamp, the
  pairing summary says *timing not checked* (`pairEpsychTrials`).
- **A probe map counted from 1 is reported before sorting.** A `chanMap` running 1 to the channel count passed the
  probe check with every site one channel off; it is now a problem that says to subtract 1 (`probeMapProblems`).
- **A behavior session of M1 no longer matches a recording of M12.** A short session file name, or a subject, that
  ends inside a longer number in the recording's name is not a match, by name or by start time (`matchEpsychSession`).
- **The Visualize tab no longer mixes up the line-noise-cleaned recording and the recording as stored.** With only
  line-noise removal on, both kept their min / max envelope in one file, so a wide view could show the other's signal
  or misplaced values after the Artifacts tab had been open. The cleaned recording now has its own file
  (`<Name>_envelope_recording_ln.dat`), and an envelope whose file was replaced is built again (`EphysTraceEnvelope`).
- **Wide views follow a changed TDT gain or stream.** After `GainToMicrovolts` or the stream was changed, wide views
  and the overview strips kept drawing the envelope made with the old setting, so the traces had the wrong size next
  to zoomed-in views. The envelope is now built again; so it is for another Open Ephys Record Node or stream
  (`EphysTraceSource.stamp`).
- **The Visualize tab draws when the output folder cannot be made.** With the output folder on a disconnected or
  read-only drive, the tab stopped with an error and drew nothing. It now draws the traces, up to one full-rate read
  wide, and the status line says why the envelope for wider views could not be built (`EphysTraceEnvelope.start`).
- **The overview strip no longer has a dark line at 1 second.** The right edge of the strip's frame was drawn there,
  where it could be taken for an event; it is now at the recording's end (`EphysTraceOverview`).
- **The channel mapper no longer replaces the mapping you opened with another chain.** Once you choose another probe
  design, package, headstage or number of headstages, the title says *(unsaved)* and **Save mapping...** asks for a
  name (`ChannelMapperApp`). Before, it overwrote the opened mapping without a question.
- **The channel mapper reopens with its recording rows.** A dataset's or a typed channel list is remembered with the
  chain; before, the window came back with the rows in order under the same mapping name. A chain remembered by an
  older version comes back as unsaved.
- **A second Fetch or Build in the probe designer takes the new probe's name and notes** (`ProbeDesignerApp`). Before,
  the first probe's stayed, so the new geometry was saved under the old name. Text you typed stays. After a failed
  Fetch or Build, Save is off until one works.
- **The channel mapper reports a channel list that does not fit the headstages**: recorded channels no headstage has,
  while at least as many of the headstages' own are missing, as with a list numbered from 1 or a wrong channel offset
  (`ChannelMap.resolve`). Another port's channels recorded beside a channel switched off here are not reported.
- **Rows from a two-port Intan recording with a channel switched off are right in the channel mapper.** Every channel
  after the missing one was a row too high. The numbers are now worked out per port (`ChannelMap.portNumbers`,
  `ChannelMapperApp.useDataset`); when they cannot be, the dataset is not used and the status line says why.
- **Changing the pins of a package or a headstage takes away its *verified* label** in the channel mapper.
- **The channel mapper refuses a bank folder without hardware files** and keeps the bank in use; **Bank > Use the
  built-in bank** goes back to `pipeline/hardware`.
- **Saving an opened mapping keeps its notes** (`ChannelMapperApp.saveMapping`).
- **The kCSD script draws a 2-D estimate at its true depths.** With `opts.columns = "2d"`,
  `S_EphysDatasetBrowserToKCSD` drew the depth profile against the positions across the shank, squeezed into a few
  hundredths of a millimeter. The saved estimates were right.
- **FieldTrip spike timestamps are right with a single trial.** `FieldTripExport.spikeTrials` (and
  `epochMatrixFieldTrip` with `Fs`) gave a square matrix instead of one timestamp per spike when a dataset had one
  trial.
- **Chronux epochs carry the unit of their data.** With a normalization on, `S_EphysDatasetBrowserToChronux` labeled
  the raw epochs with the normalized unit (`z`, `%`).
- **Silent trials at the end count in `ChronuxDataset.spikeTrials`.** With no known recording duration, trials after
  the last spike were dropped as off the recording, which raised the rate. They are now kept.
- **Changing `Signal` on a `ChronuxDataset` reads the new signal.** After a read, a changed `Signal` (or
  `SignalOptions`) returned the old samples under the new name.
- **Session files no longer overwrite each other when several kinds of data are loaded.** The FieldTrip, Chronux, mTRF
  and neuroGLM browser scripts put the kind in the file name when a dataset has more than one
  (`<dataset>_LFP_chronux.mat`); other names are unchanged. The neuroGLM manifest note lists every kind fitted.
- **The iCSD script skips the standard method on unequal spacing.** `S_EphysDatasetBrowserToICSD` stopped with an
  error instead, before any result.
- **A silent unit no longer decides the mTRF ridge.** In `S_EphysDatasetBrowserToMTRF`, one constant channel made the
  script take the smallest lambda for every channel. Such channels are now named and left out of the choice.
- **One dataset no longer stops the neuroGLM fits of the others.** `S_EphysDatasetBrowserToNeuroGLM` passes over a
  dataset without the `opts.withSignal` signal or without any of `opts.events`, and prints why.
- **The neuroGLM page states the script's real defaults,** including that the response kernels need `"response_time"`
  in `opts.events`.
- **Clean up can no longer delete the only copy of a recording.** When the Copy tab's Destination was the recording
  root itself, each file was listed as its own source, and Clean up then removed it because "a copy" existed.
  `copySessions` now refuses to copy a session onto or into its own recording folder, and `planLocalCleanup` and
  `runLocalCleanup` keep a raw file whose source is that same file (also under another name, such as a mapped drive
  and its `\\server` path).
- **Clean up keeps files changed here since they were copied.** `planLocalCleanup` and `runLocalCleanup` compared a
  copied file with its source by size only, so labels curated in phy (saved in a file of the same size) could be
  deleted. The modified time must now match too, to 2 s; a file whose time cannot be read is kept.
- **A copy that failed its SHA-256 check is copied again.** `copySessions` took the bad file for complete at the next
  copy, because its size and time were right, and reported the session as already present. It now reads the failed
  check from `session_manifest.json` and replaces that file.
- **A move of outputs no longer reports a file in use as removed, and never removes a file that is its own copy.**
  `OutputTransfer` checks that each file is really gone: one still open in phy or another program stays and is counted
  as not removed. A file whose destination is that same file under another name (the destination is the output folder
  itself, through a mapped drive or its `\\server` path) is left alone.
- **Copy outputs with "skip" keeps its own copies up to date.** A file `OutputTransfer` had copied and that a later
  step rewrote was left at its older version in the destination. It is copied again now; files that were there before
  are still left alone.
- **Copy outputs waits for sorts that are still queued.** A sort waiting more than about 30 s for a free slot was
  taken for a failed one, and its results were never copied (`OutputTransfer`, `EphysPipeline.transferOutputs`). A
  queued sort that is canceled or fails before it starts ends the wait (`OutputTransfer.skipSort`), also when the
  pipeline app's queue is stopped.
- **The Copy preview says that newer local files are replaced.** Completing a partial copy with `resume` replaces
  every file that differs from its source, also one changed here since; the preview of `copySessions` now says so.
- **A sort canceled before it started no longer keeps its dataset locked.** When a pipeline run was canceled while
  sorts waited for a free slot, their datasets stayed "in use by another session" for every other MATLAB until this
  one was closed. `EphysPipeline.runSorting` now gives up the sort lock of each sort that never started, and so do the
  pipeline app's **Stop queue** and a queue dropped when the app closes.
- **A second computer on a shared drive no longer marks a running sort as failed.** Saving a dataset's manifest there
  (a tag, an exclusion) could end the record of a background sort going on another computer, because its processes
  were not found. `EphysDataset.launchSorting` now writes the computer's name into `sorting_record.json` (`host`), and
  `sortRunLive` leaves a sort of another computer alone until its own files say that it ended.
- **A blocking re-sort that fails at startup gives the earlier sort its phy labels back.** With a wrong Python path or
  conda environment, the earlier sort stayed but its labels and notes were left in `previous_*`, so units fell back to
  Kilosort's labels. `EphysDataset.launchSorting` now moves them back when the earlier sort is untouched; otherwise
  the warning and the result row name the folder. After a background run that fails at startup, move them back
  yourself (see `launchSorting` in [EphysDataset](documentation/EphysDataset.md)).
- **Digital events of an Intan recording stay on their own line when the enabled lines change between files.** The
  readers matched the digital inputs of later `.rhd` files to the first file's by position, so with a different set of
  lines in a later file its pulses were put on the wrong line (`readDigitalEvents`) or the read failed (`readData`).
  They are now matched by native name: a line a file lacks is low there, a line the first file lacks is left out, and
  the scan warns `IntanReader:refreshMetadata:DigitalLinesChange`. `EphysReader.EventsVersion` is raised, so each
  `<Name>_events.mat` is read again once. For an affected recording, run the Signals step again to correct the events
  in its extract.
- **An Intan recording whose first `.rhd` file holds no data keeps its sample rate and events.**
  `IntanReader.readData` returned `Fs = NaN`, a `NaN` time vector and no digital events when the first file was only a
  header. The rate and the digital lines now come from that file's header, and the aux names and rate from the first
  file that has aux data.
- **A `recording.json` data file cut short is no longer reported at full length.** When the data file holds fewer
  samples than `n_samples` (an incomplete copy), `BinaryReader` now warns `BinaryReader:ShortDataFile`, and the
  duration, sample count, times and digital events cover the samples in the file. A last sample only partly in the
  file is no longer filled with zeros.
- **A `byte_order` that `BinaryReader` does not know is refused.** Anything other than `"big-endian"` was read as
  little-endian, so `"big"` turned a big-endian file into noise. `recording.json` now takes only `"little-endian"` or
  `"big-endian"` (`BinaryReader:BadDescriptor` otherwise).
- **Open Ephys: TTL events read from another stream no longer drift.** With `Acquisition.OpenEphys.EventStream`,
  `OpenEphysReader` placed events with the stream's nominal sampling rate, so an onset late in a long recording could
  be tens of milliseconds off (36 ms after an hour at 10 ppm). Each event now goes to the sample whose own recorded
  time is nearest. A stream that was never synchronized is an error (`OpenEphysReader:EventTimestamps`) instead of
  giving wrong times. Cached events are read again.
- **Open Ephys: changing the Record Node now takes effect with one dataset per recording.** `OpenEphysReader` kept
  reading the node the part folders were first made for. The newly chosen node now gets part folders of its own,
  ending in `_node<id>` (`OpenEphysReader:PartOfOtherNode`), and the first node's folders and outputs stay as they
  are.
- **TDT: an iCon input that is already high when the block starts is paired correctly.** `TDTReader` gave every onset
  the offset before it, so each pulse became one sample long (TDT's own reader pairs them the same way). The first
  pulse now starts at the block start, and one still high at the stop runs to the end. Cached events are read again.
- **TDT: gaps in a stream are now recorded.** `TDTReader` only warned about missing samples; they are now in the
  dataset's `Gaps`, in `PerFile.numGaps` and in the manifest, as for Intan and Open Ephys recordings.
- **Open Ephys: a TTL folder without its files now warns.** `OpenEphysReader` gave no digital lines and no reason when
  `states.npy` or `sample_numbers.npy` was missing (`OpenEphysReader:MissingTTL`).
- **Events right after a trial are no longer lost to rounding.** `containingTrial` keeps an event on the first sample
  after a trial's last high sample as the trial's own, but a rounding error dropped it in roughly one case in ten (30
  kHz) to one in six (24.4 kHz). It is now always kept, in `TrialEvents`, derived events and trial-scoped alignment.
  Run the Behavior step again to update files already written.
- **An event on a trial's first sample belongs to that trial when the trial before ended on the sample before it.**
  For trials made from onsets alone (each ending where the next begins, as a TDT trial store without offsets gives),
  `containingTrial` gave such an event to the earlier trial in most cases and to its own trial in the rest, by
  rounding. It is now always the trial it lies in. A time two trials share (one's offset equal to the next one's
  onset) still belongs to the earlier one.
- **A `.bin` cut short by a full disk is an error.** `matrix2kilosort` (and `matrixToBin`) only warned and described
  the file as whole; now they stop with `MATRIX2KILOSORT:ShortWrite`, delete the incomplete file, and leave no sidecar
  or manifest entry.
- **Artifact times are right when only some files are analyzed.** `artifactIntervals` and `analyzeArtifacts` with
  `Files=` counted time from the first file listed; they now count from the start of the recording, as `toBin` and
  `deriveSignals` expect, and never join artifacts across a file left out. Scripts that pass these times to
  `detectSpikes(Files=)`, which counts from the first sample it reads, must subtract the start.
- **A channel remap that does not fit a dataset stops at once, with a clear message.** When bad channels leave fewer
  channels than Channel remap lists, `signalOptions` and `deriveSignals` now say so before the recording is read,
  instead of failing with an indexing error after everything was derived.
- **The NWB export links each signal to its own electrodes when the signal files come from different runs.** With one
  file per signal type, `exportNWB` read the kept channels, labels, bad channels and filter settings of every signal
  from the first file, so an MUA file made later with other channels was linked to the wrong electrodes. Each signal
  now uses its own file's. When the files differ in bad channels or artifact periods, the shared tables hold those of
  all of them and a warning says so.
- **The NWB export no longer writes the trials of a behavior session you cleared or replaced.** `exportNWB` and
  `readDerivedEvents` compare `<Name>_behavior.mat` with the session the dataset names now. When it is of another
  session, its trials and derived events are left out, with a warning to run the Behavior step again or delete the
  file.
- **The Export result says when the trials need a check.** The result row and the log now end with `WARNING:` when the
  trial pairing is not approved, its counts differ, trials were left out or the signal files disagree; before, this
  went only to the MATLAB command window. `exportNWB` returns `pairingStatus`, `countMismatch` and `notes`.
- **A probe, sorting folder or behavior file cleared in one MATLAB stays cleared.** `writeManifest` in another MATLAB
  that had the dataset open put the old one back.
- **The behavior step updates the derived events in every extract file of the dataset.** `writeExtractEvents` missed
  extracts written with another suffix or folder, and the per-type files beside a combined one, so scripts could read
  outdated intervals from them.
- **Spike waveforms of SpikeInterface sorts match their templates.** `EphysDataset.readPhyWaveforms` subtracted the
  median across channels, which those templates never had, so spikes looked smaller or misshapen, most of all with few
  channels. Kilosort4 sorts are unchanged.
- **The sorting log fills while a sort runs in a conda env.** With Conda env set, `runKilosort` and
  `runSpikeInterface` now start Python with `conda run --no-capture-output`, so the log no longer stays empty until
  the sort ends. This needs conda 4.9 (2020) or later.
- **A misspelled selection or bad-channel mode is now an error.** `EphysPipelineConfig.validate` reports a
  `Project.Selection` other than `"all"` or `"list"` (which ran every dataset) and a `Signals.BadMode` other than
  `"none"`, `"manual"` or `"auto"` (which interpolated no channel); `signalOptions` stops a script on such a `BadMode`
  (`EphysPipelineConfig:SignalsBadMode`).
- **A band or waveform window that is not two numbers is reported.** `EphysPipelineConfig.validate` names
  `Spikes.Band`, `Spikes.WindowMs` or the MUA or SPIKE band instead of stopping with an index error, and the pipeline
  app opens such a config, lists the value and shows the fields' own, where it refused the whole config.
- **The compact script gives datasets their default local reference.** With `Reference.LocalAutoAssign`, the script
  from `EphysPipelineScript.compact` now does so as a run does; before, its steps failed on a dataset without a map.
- **The standalone script assigns local references before fitting ICA.** `EphysPipelineScript.standalone` stopped at
  the ICA fit when the reference comes before ICA and a dataset had no map yet.
- **A unit mapping entry such as "3,7" is read as two units, not as unit 37.** `readUnitMapping` dropped the comma
  when every other id in the column was a plain number, so a session figure looked for the wrong unit and the mapping
  editor saved the wrong number back. Check mapping files saved from the editor that held such entries.
- **The auROC bootstrap test no longer calls a unit from a single epoch.** With one epoch in a trial group every
  resample is the same epoch, and `aurocCurves` gave p near 0.002 for almost any unit. That group now has no p and no
  call, and is left out of the correction for the other units and groups.
- **auROC from each epoch's counts works with a baseline of one window and with a group of one epoch.** `aurocCurves`
  (`Method="epochs"`) stopped with an error for the bootstrap in the first case and the shuffle in the second.
- **First-spike latencies in a session figure use each unit's own baseline rate.** With several units pooled over
  sessions, `firstSpikeLatency` spread a unit's baseline spikes over every session's epochs, so the rate was too low
  and the Poisson rules took spontaneous spikes for responses. `responseOnset`'s baseline mean and SD are corrected
  the same way.
- **The response onset no longer takes the time after a masked stop event for silence.** With *Mask after the stop
  event* on, `responseOnset` could miss a real response or report a fall at the stop. Each bin is now averaged over
  the epochs still going, as in the PSTH, and judged against the variability of so few epochs (the baseline SD times
  the square root of the baseline's epochs over the bin's).
- **The documentation says what a session figure draws for a cell mapped to two units.** An entry such as `3 7` draws
  the first of the two in probe order; the pages and the mapping editor said the two were averaged. The help of
  `aurocCurves` also no longer says that a unit's p is unaffected by the units listed before it.
- **Curating or sorting a dataset between two script runs no longer gives results from the old sort.** `epochMatrix`
  and `DatasetRuns.run` with the same runner noticed that the sorting had changed and computed again, but from the
  units still in memory when a `DatasetCache` held them, and kept the result as current. A dataset first computed
  before it was sorted stayed "no sorted units". The data and source loaded from the earlier files are now dropped and
  read again. Results a script made this way before may hold the old units: compute them once more with
  `Recompute=true`. The dataset browser was not affected (it reads the files again after a Scan).
- **Ratio and percent normalization of a signal whose baseline was already subtracted is NaN, not about 1e15.** The
  baseline's mean was a rounding remainder instead of 0. `epochMatrixNormalize` now treats a baseline mean, SD or
  range of at most 1e-10 of the row's largest value as 0, and marks the row in `R.normalization.undefined`.
- **One parameter level no longer splits into two groups across datasets.** `epochMatrix` matched numbers exactly, so
  0.3 in one dataset and a computed 0.1*3 in another gave two groups, both labeled 0.3, each NaN for half the rows.
  Numbers are now matched to 10 significant digits, as within a dataset (whole numbers of more digits exactly). A
  dataset with two groups of the same label is now an error (`epochMatrix:BadPart`) instead of one overwriting the
  other.
- **Time labels say when time 0 is not the event itself.** With an Offset or Shift by, `R.labels.time` reads "Time
  from Stim onset +0.5 s (s)", and `R.labels.event` and `description` name the shift and which event (last, 2nd) was
  taken.
- **Labels state the baseline that was used.** When a baseline reaches outside the window, `epochMatrixLabels` gives
  the part inside: "-0.2 to 0 s (of -0.5 to 0 s asked)".
- **The error for signals saved at different rates says what to do.** `epochMatrix:TimeBase` now points to Downsample
  instead of saying there is no resampling.
- **A figure drawn for a joined detection unit now shows all of its spikes.** With `observe.units.merge` on, a unit
  joined from several channels (labeled *A-000+1*) was drawn with its largest channel's spikes alone, so its raster,
  PSTH, rate and tuning were too low. Draw such figures again (`figureLayerItems`).
- **A problem in a figure that is switched off no longer stops the others.** `EphysAnalysisConfig.validate` lists it
  as a warning that says the figure is off; two figure ids that name the same files are still an error. **Generate
  selected figure** is no longer stopped by another figure's error, and the command line (`app.Plots`) still refuses
  an invalid setting for a figure that is off.
- **Session figures no longer overwrite each other's data files.** With an `Export.Data.FilenamePattern` without
  `{Plot}`, each session figure replaced the one before. Now the first figure's file is kept, the other rows say
  theirs was not written (`EphysAnalysisRunner.runSessionFigure`), and `validate` warns before the run, also when the
  session figures' pages would share names. Generated scripts (`EphysAnalysisScript.standalone`) do the same.
- **Apply to figures and Copy settings give a panel's own event or window only to panels that can use it.** They
  offered it to unit waveforms, probe map, legend and trial panels too, and the config was then refused; a window that
  ends at a stop event is likewise given only to panels that take one (`EphysAnalysisConfig.changeTargets`,
  `copyFigureSettings`).
- **Apply to all panels no longer gives a trial distribution its own categories as series.** The distribution keeps
  its series, where the config was refused before (`EphysAnalysisConfig.panelTakes`), and the status line names the
  panels that kept theirs.
- **Four or more channels or pairs no longer share a color.** In spectrum, coherence and phase coherence panels and in
  the Chronux plots, `drawSpectrumPanel`, `drawCoherencePanel`, `drawItpcPanel` and `renderChronux` gave the third and
  fourth the same color and line style; each now has its own (with four or more, the colors differ from before).
- **Trial counts on a trial distribution across sessions count every session's trials.** When a category holds trials
  of several sessions (categories by a parameter, in a session figure), `drawTrialDistPanel` counted trial 1 of each
  session once, so the *n* on the tick labels was too low. Categories that are the sessions themselves were already
  right.
- **A stacked, normalized PSTH no longer calls raw peak rates normalized.** For a unit, the right axis of
  `drawPsthPanel` now reads *Peak (spikes/s)*.
- **A PSTH heat map of more than 40 rows labels them with the parameter's values.** It showed row numbers under the
  parameter's name.
- **A stacked STRF, RTF or CRH panel no longer draws sets on another set's axes.** `drawStrfPanel` stacks only sets
  with the same axis values (and, for a STRF, the same lowest carrier); otherwise it draws one and says so.
- **The spike example script put each depth's PSTH under the wrong depth.** `S_ExampleSpikeAnalysis` filled its
  response matrix in ascending depth order into rows labeled in descending order; rows and plots now match their
  depths. Results made with the old script should be redone.
- **The example scripts no longer pool different recordings made on one day.** `S_ExampleSpikeAnalysis` and
  `S_ExampleChronuxSpikes` now plot one session per recording, titled with subject, date and dataset, including
  recordings without a date.
- **The example scripts no longer stop or draw nothing on small or odd projects.** A recording with no usable event is
  skipped; the PSTH script draws every session (it started at the sixth), skips a recording with only one event as it
  says, and no longer needs the `titlef` / `xlabelf` helpers.
- **One unreadable dataset no longer ends a whole analysis run.** `EphysAnalysisRunner.run` gives its figures "cannot
  read the dataset" error rows, lists it in the report and goes on.
- **Per-dataset reports of datasets with the same name no longer overwrite each other.** The later report's name gets
  `_2`, `_3`, ..., in a run, in a generated script and on the rows of the pipeline's Analysis step
  (`EphysPipeline.runAnalysis` listed the first one's report on both rows).
- **With the reference before ICA, the signals that take ICA are referenced first.** In a **Denoise order** with
  **Reference** before **ICA**, the ICA model is fitted on the referenced recording, but a signal ticked for ICA and
  not for the reference (the LFP and the CSD, by default) had the components removed from its unreferenced data, so
  the common signal leaked into what was removed. `deriveSignals` now takes the reference before ICA for every signal
  of `icaSignals` (its `info.<TYPE>.reference` says so), and `readChunkUV` / `readWindowUV` with `Reference=false,
  Denoise=true` keep the reference in that order. The pipeline diagram draws those signals referenced, and `validate`
  warns about them (`Signals.<TYPE>_Reference`). The signals hash counts those signals as referenced, so the files
  made in that order before this fix are stale, and are made again by a run with **Overwrite stale** on.
- **Detection placed before ICA no longer waits on the ICA components.** With **Detection** before **ICA** in the
  **Denoise order** and the components not chosen yet (*By hand*), the pipeline app's **Detect / Preview** stopped
  with *The ICA components ... are not chosen*, the plan marked the artifacts row `error: ICA`, and the precompute
  left the detection `waiting`, though that detection reads the recording without ICA. They now go on, and nothing of
  ICA is fitted for them: the periods are found first, and **ICA components...** then fits the model without them.
  With ICA placed before the detection (the default), all three stop as before.
- **The ICA fits take the detection already made, in the denoising order.** With automatic detection on and
  **Detection** before **ICA**, an ICA fit leaves out the detected periods. In the pipeline app it detected them
  again for each fit, though **Detect / Preview** had just found them. The app now keeps what **Detect / Preview**
  finds, or shows from the precompute, and **ICA components...**, the Spikes tab's **Preview** and the plot's ICA take
  it (`EphysPipeline(..., Detections=M)`, `EphysPipeline.detectionKey`). **Fit ticked** takes each ticked dataset
  through the steps in that order: its detection first (taken if it is kept, made and kept if not), then the fit
  without those periods; the status line says how many fits left them out.
- **The precompute after a copy fits the ICA model the app and a run use.** It turned automatic detection on for
  every dataset, so with **Detection** before **ICA** and the config's detection off, its model left out periods
  that the app's and a run's do not, and they fitted their own; its ICA fit also detected apart from its artifact
  detection. The datasets now take the config as it is, *Artifact detection* runs before *ICA fit* when
  **Detection** comes first, and the fit takes that detection (`artifactIntervalsFor(..., Always=true)` keeps it
  whatever `Artifacts.Enabled` and `CacheIntervals` say, as before).
- `removeLineNoise` let a channel holding nothing but rounding vote in the shared line frequency (`PerChannel` off),
  such as a channel ICA emptied when a removed component held it alone. The frequency, and so every channel's fit,
  then depended on that rounding: about 1 µV apart between the app's view and the derived signals with ICA before
  the line noise. A channel whose background is a million times smaller, in amplitude, than the largest in its window
  now takes no part. No recorded channel is that quiet, so other recordings are unchanged.
- Analysis configs saved before 2026-10-13 lost their raster marks' lines on load and kept a scope the figures
  refuse: their `rasterEvents` was then one struct (`lines`, `sequences`, `edge`, `scope` "window" or "trial", one
  look), and the migration read it as one new mark, so `lines` was dropped (the mark took the default line) and
  `scope` "window" failed validation, which stops every run. Such a struct now becomes a mark per line and per
  sequence, with its edge, `which` "all", scope "recording" for "window" ("trial" kept) and the look on each
  (`legacyNormalizePlot`). A figure's `style.LegendLocation` "north", "south", "east" or "west" (outside the grid,
  before panels had rects) failed validation the same way; it is now "auto" (`normalizeFigure`).
- A file over the in-process hash limit (256 MB) that a step wrote again with the same bytes was recorded for the
  lab database as a new file under a new id, which the database never has: it registers a file's bytes once and
  keeps the first id. A later step that read the file then named an input the database does not have, and a later
  rewrite named a file to replace that is not there. Such a file is now hashed at once, in MATLAB, when it has the
  size of the version before and that version's hash is known (`LabCapture.hashRewritten`); the same bytes are the
  same file. `LabBridge.flush` no longer sends while a run in the same MATLAB has sending suspended.

- The Copy tab's **Find sessions** (and the scheduled copy) found no ePsych files on the rigs. It took an ePsych
  file only when it was named `<subject>_<yyMMdd>T<HHmmss>.mat` and read its start time from that name, but
  ePsych names its files by the day only (`SUBJ-ID-1026_03-Jan-2026_4Hr.mat`), so every recording was listed as
  *recording_only*. `findCopySessions` now reads the start time of any other `.mat` in the subject's folder from
  the file (`Info.StartTime`). It skips, and logs, a file that is not an ePsych session, is another subject's
  (`Info.Name`) or has no start time. It doesn't read a file last written before the days asked for. With no
  subject folder under the ePsych root, it uses the files named `<subject>_*.mat` in the root itself.
  `epsychSessionMeta` now reads a `StartTime` saved as a date vector, as ePsych saves it, and takes the subject
  from `Info.Name` when `Info.Subject` is missing; it returned no start time and no subject for these files
  before. `stitchCopySessions` takes each file's time from its row instead of from its name.

- The pipeline app's Copy tab ignored the Project tab's **Name pattern**. **Find sessions** matched recording
  folders only with the formats' own patterns (Intan, Open Ephys, TDT), so a folder named as the project names
  its datasets, such as `SUBJ-ID-1026_Psychometric_251231_113438` with `{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}`,
  was skipped as *the name does not match*. The scheduled copy skipped the same folders. `findCopySessions` takes
  the project's pattern as a new `NamePattern` option and tries it before the format patterns. Find sessions
  passes the Project tab's pattern, and **Save schedule** saves it in the schedule as `NamePattern`. A schedule
  saved before this fix uses the format patterns only, until it is saved again. The Copy tab now shows the
  pattern as its own **Name pattern** field. It is the same setting as the Project tab's: editing either one
  changes both, and it is saved with the config.

- In the analysis app (`EphysFigGenApp`), a config opened or started with **New config** before the Figures tab
  had been shown could still show the last config's figures in the figure list, all but its first group. Those
  rows were only drawn, not figures of the config: **Remove** and the check boxes did nothing to them. This
  happened when the app was opened from the pipeline app, which reopens the last config on the project. MATLAB
  draws a tab's controls only when the tab first shows, and rows deleted from the tree before then were drawn
  anyway. The list is now a new tree whenever its groups change (`refreshFigureList`), so no deleted row can
  show. A new config still has no figures.

- The Spikes tab's **Preview** with ICA denoising on fitted a missing ICA model inside its read: the app froze for
  the whole fit under *Reading...*, with no progress and no way to cancel. When an ICA setting had changed since
  the components were reviewed by hand, that fit also voided the choice (a Command Window warning only) and the
  preview was computed without ICA, unsaid. The preview now works out the model first, under a progress dialog
  with **Cancel** (`prepareICAInDialog`, as **Detect / Preview** does), asks again what a run would stop on, and
  says so in an alert instead of previewing; an ICA components window left open on the old model is closed
  (`closeICADialog`).

- The ICA-denoised recording's envelope (Visualize, and the Artifacts strip) was built again, reading the whole
  recording, whenever any ICA setting changed: **Fit on**, **Max iterations**, the line frequency or a suggestion
  rule, although these keep the model and the components picked. `EphysTraceSource.appliedICA` now hashes only
  what decides the projection: the options that decide the model (the model fingerprint's,
  `EphysDataset.icaModelOptions`), the choice and its source, and the channels fitted, plus the line frequency
  and the suggestion rules only while the first read is still to suggest the components. Existing denoised
  envelopes are built again once.

- Unticking **Method's default** next to **Convergence tolerance** without changing the number stored the
  method's own (1e-7 for Picard, 1e-6 for RICA) as a value. The recording was fitted again, the components picked
  on it were voided, and the Sorting, Signals and Spikes outputs turned stale, all for the same fit. A tolerance
  equal to the method's own now counts as `NaN` in the model's fingerprint and the outputs' `options_hash`. New
  `icaSolverDefaults` is the one place `icaFit` and the app take the methods' defaults from. A model fitted
  under the old rule with the default typed in is fitted again once.

- After the ICA components window was closed by **Save** or **Cancel**, a later fit of another model (**Fit
  ticked**, **Detect / Preview**, the Visualize tab) still said on the status line that the window on the old
  model had been closed and nothing saved: the window's object outlives its window, and `closeICADialog` counted
  any valid object as an open window. It now says so only when a window was open, and still deletes the stale
  object.

- `analyzeArtifacts` and `noiseLevels(Reference=true)` no longer fit an ICA model that no read would use (ICA on,
  Selection "manual", no components chosen): they call `prepareICA` only while a read may take a projection.

- `SessionPrecompute.poll` reads the job's status file again when its MATLAB has ended, so a job that finished
  just as its process exited is "done" and its results are applied, not "failed".

- `SessionPrecompute` had no entry in the wiki's API generator (`gen_api.py`), so no API page was made for it.

- **ICA components...** printed a warning in the Command Window every time it worked out a model (*Attempt to
  read from or write to already-destroyed variable 'madeHere'*), and the progress dialog the Artifacts plot shows
  for its own ICA fit stayed open when the fit ended. `prepareICAInDialog` closed the dialog from a nested
  function run at exit, after MATLAB had already cleared the variables it read. The dialog is now closed by a
  cleanup that holds the dialog itself.

- The Artifacts plot stayed empty while the ICA components window was open on a dataset with no preview, so
  ticking components showed nothing. **ICA components...** now draws 2 s from the middle of the recording when the
  plot is empty. **Go to (s)** also did nothing when 0 was typed: the field started at 0, and an unchanged value
  calls nothing. It is now empty until a stretch is shown (then it holds the stretch's start), so any time typed
  counts.

- ICA components window, **Fit again**: picking another dataset, loading a config or pressing **ICA
  components...** during the fit deleted the window and its progress dialog, but the fit ran on with the app
  frozen and no way to cancel it, replaced the first dataset's model, then failed on the deleted window. A fit
  whose progress dialog is gone now stops at its next report as a canceled one does (`prepareICAInDialog`, nothing
  kept), and `ICAComponentsDialog.fitAgain` leaves a window closed or deleted during the fit alone.

- **Fit ticked** could fit a dataset's model again under an open ICA components window, which then still showed
  the old model; ticking and **Save** wrote component numbers of a model the dataset no longer had (voided at the
  next read). A window whose model was fitted again is now closed (`closeICADialog`, also after **Detect /
  Preview** and the Visualize tab's plot), the Artifacts plot takes the new model, and **Save** refuses a choice
  on a model the dataset no longer has.

- After the app deleted the ICA components window itself (**ICA components...** again, then its fit canceled or
  failed; a config loaded), the Artifacts plot kept drawing the window's unsaved ticks as removed, and **Measure**
  scored that signal. It now goes back to the dataset's saved choice (`closeICADialog`).

- Stepping, paging or **Go to** on the Artifacts plot could start a full ICA fit with the app frozen, no progress
  and no Cancel, when the model was missing for the settings in force (`artICAModel` called `prepareICA`). The
  plot now fits under a progress dialog with **Cancel**, shown only when a fit starts (a model held or read back
  from `<Name>_ica.mat` shows none); on Cancel it draws the recording without ICA, says *NOT ICA denoised (the ICA
  fit was canceled)*, and the status bar says why. A choice the fit voided now reads as not reviewed.

- The Artifacts plot's subtitle kept saying *NOT ICA denoised (components not reviewed)* after a review saved
  with nothing ticked (and while the window was open with nothing ticked), because the plot's signal, the same
  model with nothing out, did not change. What the subtitle says now follows the dataset's choice on every
  redraw (`refreshArtifactICA`).

- ICA method *Picard* works without cloning Picard. Its MATLAB code has been in `toolboxes/picard_matlab` since
  it was bundled, but `usePicard` did not look there, so `icaFit` and **Validate config** still asked for a
  checkout. `usePicard` now finds the bundled copy (after `PICARD_DIR`, before a checkout beside the repository).
  The messages, the Method tooltip, the docs, `pipeline/INSTALL.md` and `THIRD_PARTY_NOTICES.md` say it is
  bundled, and CI no longer clones Picard.

- The wiki's API page lists `icaFit`, `icaProjection`, `icaSuggest` and `usePicard` under a new "ICA denoising"
  group instead of "Other" (`tools/wiki/gen_api.py`).

- ICA components... (and Fit again) no longer looks hung during the fit. The progress dialog stayed on "ICA:
  fitting (picard) · a few seconds left" for as long as the fit took (many minutes with 64 channels and the
  automatic component count), since Picard reports nothing while it iterates and the time left came from reading
  the sample. The fit now runs through `picardoProgress` (Picard's `picardo.m` with a call at each iteration; the
  same model bit for bit), so the dialog shows the iteration, the gradient against where it stops, and a time left
  of the fit itself; RICA shows which of its fits runs. **Cancel** stops the fit (Picard: at its next iteration)
  and keeps nothing. `icaFit` takes `ProgressFcn`; `EphysDataset.prepareICA`'s `ProgressFcn` hears the fit too
  (the sample is the first quarter of `done / total`), with the phase when it takes a fourth argument. A pipeline
  run's Cancel now also stops an ICA fit at its next iteration.

- The apps' startup window (`AppSplash`) stays above all other windows. On Windows it opened behind MATLAB's desktop:
  Windows lets a process change the z-order only when it may take the foreground, and since R2025a the desktop is a
  process of its own, so the window's TopMost was ignored without an error. The window now runs on a thread of its
  own (`pipeline/private/AppSplashHost.cs`, compiled once into `tempdir`), puts itself back on top twice a second
  (borrowing the foreground thread's input when refused; the focus stays where it is), and answers Windows while
  MATLAB is busy (never "Not Responding"; **Skip scan** takes a click at once). The uifigure used elsewhere is
  `"alwaysontop"`.
- EphysFigGenApp, review backlog: Undo of Duplicate figure selects the figure that was copied, not the one after it;
  a preview that was canceled or failed, or waits for a large signal extract, waits for Preview when its figure is
  shown again, for the dataset, observation, scan and settings it was tried for (it was computed, and failed or
  canceled, at every return; after another dataset or a scan it is drawn again, so its badge and line never speak of
  another dataset); Cancel and the size limit keep the drawing
  that was in the panel, Out of date and never Drawn, instead of emptying it; the datasets table reads which files
  exist once per scan, not at every star, note, tick and filter edit (a file that appears or goes away is noticed at
  the next Scan); File > Open recent keeps a config that is not found now (a share not mounted), gray, instead of
  dropping it for good; `fitToScreen` fits the window to the monitor that holds it, not the primary one; Arrange is
  off unless the Image Processing Toolbox is installed as well as licensed (`toolboxAvailable`); a click on an Arrange box that moves the pointer under 3 px moves
  nothing (it was snapped); the snap step keeps its exact length through the units (0.5 cm to px and back was 0.51).
- EphysFigGenApp, stuck or broken states: an interrupt (Ctrl+C) during a preview leaves it Canceled, not
  "computing" or "drawing" for the session (a figure across sessions too, also while it draws a kept figure picked
  under *Figure:*), and a preview that finished is never touched by that cleanup (it runs after the preview's tail);
  Run and Scan are refused while a preview computes (as Test report and Generate were);
  Close no longer leaves a hidden window that cannot be closed (`Closing` is reset on every path that does not close,
  a failing step after the hide is a warning and the window is deleted anyway, a Save whose preferences cannot be
  written still saves), and Close during a run cancels it and closes the window when it has ended, so the progress
  callback never writes to a deleted window and the report and records are written; Max groups above 100 is shown and
  kept (the spinner's limit is gone) and `applyConfig` is all or nothing (a control that throws restores the config
  and the controls, the undo history -- an edit leaves no step, a config opened does not clear it -- and the figures'
  kept previews, which a config opened drops only once it shows); the arrow-key nudge acts only while the last click
  was in the preview; the notepad open across
  a re-scan writes through the app's `DatasetNotes` (its note is written first, then it moves to the new object), so
  no note is dropped; Apply last change after Move figure up or down compares the figure with itself and offers
  nothing wrong; the Shift+click panel selection is let go when another figure is shown in the place of the one it
  was made on (Remove, an Undo or Redo that brings another figure, a config opened) or that figure's panels change (a
  template, a panel of another type); an Undo of an edit the selected panels took keeps it.

- The bundled iCSD toolbox (`toolboxes/iCSD`) and its wrappers had several faults, found while the CSD became a
  pipeline signal. The **standard** method was 1e6 times too small (the spacing in mm went into the second
  difference; `iCSD_standard` now converts it to m). The matrix of **unequally spaced spline** contacts could be
  loaded by another layout that shared its file name (the number of contacts, the first spacing and the first
  position): it is no longer cached. The **Gaussian smoothing** shifted the smoothed profile toward the surface by up
  to one output-grid step; on a 16-channel, 100 µm probe the browser's iCSD script at its defaults drew its peak
  27.5 µm too shallow, and it is now at its true depth. The **step** method sampled each contact's interval from
  its top, so its smoothed profile sat half a grid step above the contacts; it now samples at the centers (through
  `icsdEstimate` at its defaults, the CSD values are unchanged and the depth grid moves 3.85 µm deeper; samples
  above the surface are 0). `cond_top` defaults to `cond` in `iCSD_step` and `iCSD_spline` (`iCSD_step` stopped with
  "Two-layer media not supported" for a `cond` other than 0.3 without a `cond_top`; `icsdEstimate` always passed
  both). A spline contact at the surface, or two contacts at one position, is the error `icsd:elPosPositive`
  instead of a silently wrong estimate, and `iCSD_delta` errors (`icsd:notEquallySpaced`) for unequally spaced
  positions instead of using the first spacing. The matrix cache is written under a temporary name and then renamed,
  so MATLABs running at once cannot read half a file, and a saved matrix of the wrong size or with non-finite
  values is computed again; in the bundled copy it lives in `tempdir` (`ephys_analysis_iCSD`), never in the
  repository. The help texts of the four `iCSD_*.m` files were corrected against the code, and three plotting
  helpers the pipeline never calls (`figure_folder`, `plot_CSD`, `plot_CSD2`) were fixed. `icsdEstimate`'s spline,
  delta and standard results, and the pipeline's spline, delta, standard and kCSD results, are unchanged by the
  step, `cond_top`, error and cache fixes.
- `icsdEstimate` stopped with an error for `Method="standard"` with `Vaknin=false` (the toolbox returns every
  position; the inner channels' depths are now returned).
- kCSD's L-curve without explicit lambdas (`kcsdEstimate` with `LCurve=true`) tried a fixed list of 100 lambdas; it
  now uses kCSD's own suggested lambdas (20, log-spaced from the smallest singular value of its kernel to the
  standard deviation of its diagonal).
- The browser's two CSD scripts (`S_EphysDatasetBrowserToICSD`, `S_EphysDatasetBrowserToKCSD`) stopped when there
  were epochs but no whole sessions (or the reverse); each part now runs when its data is there.
- The trace viewer's scale-bar label was unreadable in the dark theme (the label now has its own black text on its
  white box), and the Spacing label of the Visualize tab for AUX now reads V, not µV.
- `NeuroGLMExport.fit`: `F.kernelSE` is NaN at every lag of an event that never came up in the trials fitted. Its last
  lag was 0, as if the kernel were known exactly there, because neuroGLM's raised cosines are all 0 at that lag.
- **A pipeline run asked for a step that does not exist is reported as stopped by an error.** The Run tab's diagram
  compared the states of the run's steps, of which there were none, and raised an error of its own
  ("Comparison between double and string is not supported") before the run could say what was wrong
  (`EphysPipelineApp.refreshRunDiagram`). `test_TrialPairing` set `Export.Trials`, a setting there is not, where the
  plan reads `Export.NWB.Trials`; the plan was right. `test_EphysPipelineApp` 3d now puts back the last error its run
  records on purpose, which section 4 reads.

### Changed

- The lab database client is now the git submodule `external/CarasLabDB-client`
  ([CarasLabDB-client](https://github.com/dstolz/CarasLabDB-client), interface version 10), which `LabBridge` loads
  with `useLabClient(10)`: clone with `--recurse-submodules` (or `git submodule update --init`). It is no longer
  looked for in a `CarasLabDB` folder beside the repository or in `CARASLABDB_DIR`, and `useCarasLabDB` is gone.
  The records this program writes name their tool, `ephys_analysis` (record format `caraslabdb-bundle/2`), and
  have an outbox of its own under `tools\ephys_analysis` in the client's folder. What is recorded, when and with
  which fields is as before. The earlier settings and outbox (`LabBridge.migrate`, the `LabDB` app preference,
  `%LOCALAPPDATA%\ephys_analysis\labdb`) are no longer taken over, and records written before
  records named their tool (`TakesUntagged`) are not sent. `addpath_nogit` and the CI test job leave the
  submodule's folder out of the path and the tree walks; CI checks the submodule out instead of cloning
  CarasLabDB.

- EphysPipelineApp: the Artifacts plot no longer clips its lanes by default. A value larger than the lanes now
  crosses into the neighboring lanes, as it does on the Visualize plot. The new **Clip to lanes** check box (beside
  **Lanes (µV)**, off by default) cuts each lane at its edges as before, and the y-axis label then says *larger
  values clipped*. The Visualize tab gets the same **Clip to lanes** (under **Traces**, off by default; traces
  only, not the heatmap): it cuts each trace at half the Spacing above and below its lane's center, the waveforms
  recolored on it and **Save view as SVG** too. New `EphysTraceViewer.ClipTraces` (default `false`). Both boxes
  are kept between sessions (`ArtifactViewOptions.clip`, `VizOptions.clip`).
- EphysPipelineApp, Probe tab: the **Probe info** plot draws the probe as the ICA and Local reference windows do
  (`ProbePicker`), not as a scatter on µm axes: each shank as a body with a tip and its name, each site as a dot
  colored by its `kcoords` group, a shank of one group tinted that group's color. The active dataset's excluded
  channels are white and crossed out. **Show channel numbers** and **Show kcoords** label the sites as before.
  Sites the map marks as not connected are no longer drawn, and the plot no longer zooms, pans or shows data tips.
  `ProbePicker` gains `Labels` (`"fit"`, the default and the behavior so far; `"channel"`, `"kcoords"`, `"both"`,
  `"none"`), and `crossOut` with `Crossed`.
- EphysPipelineApp, Visualize tab: **Channels**, **Lanes**, **Shanks** and **Order channels by probe layout** moved
  from the Display options panel to a row of their own above the plot, under the toolbar, as on the Artifacts plot.
- The dataset browser's class is renamed `DatasetBrowser` -> `EphysDatasetBrowser`, like the other apps:
  `EphysDatasetBrowser(root)`, `EphysDatasetBrowser.open(root)`, its error and warning ids
  (`EphysDatasetBrowser:NoScript`, ...), its test (`test_EphysDatasetBrowser`), its documentation
  ([EphysDatasetBrowser](documentation/EphysDatasetBrowser.md)) and the bundled post-processing scripts
  (`S_EphysDatasetBrowserToChronux.m`, `S_EphysDatasetBrowserBasicOutput.m`, ...). Scripts that call the old names
  must be updated. The default result file is now `<root>\EphysDatasetBrowser_results.mat`; a root that has only
  `DatasetBrowser_results.mat` keeps using it. The preferences are saved under the `AppPrefs` group
  `EphysDatasetBrowser`, and the group `DatasetBrowser` is read until then, so the last root, window, scripts and
  cache settings carry over (a bundled script picked under its old name is picked under its new one).
- EphysPipelineApp: the buttons of every tab show an icon (`buttonIcon`, 49 new drawings in
  `tools/makeButtonIcons.py`), one per meaning across the app: a play arrow runs, a red square stops, an eye
  previews, a folder browses, circling arrows refresh, an arrow turning back resets, a light bulb suggests. Where
  the icon is one everybody knows and the button sits beside what it acts on, it shows the icon alone and its
  tooltip names it: every **Browse** after a field (the former **...** and most **Browse...**), the Probe, Sorting
  and Diagram **Refresh**, the previous / next steppers (the Dataset boxes, the Artifacts and Visualize plots; the
  ◀ ▶ glyphs before) and the Visualize plot's toolbar (**Page back**, **Page forward**, **Zoom in**, **Zoom out**,
  **Taller**, **Shorter**, **Auto scale**, **Reset view**). The colored main actions keep their names. **Copy
  selected** shows the stop square while it reads **Cancel copy**, and **Delete / Recycle / Move files...** an icon
  for its method. Two Probe buttons are shorter: **Design probe...** (was *Design probe (probeinterface)...*) and
  **Import probe...** (was *Import probe .json into folder...*); their tooltips give the rest.
- EphysPipelineApp: buttons are grouped by what they act on, in the order they are used, and fit a 1240 px window.
  - **Run**: Validate config, Show plan, Rehearse, Run pipeline and Cancel stay in view at the bottom of the Steps
    panel (they were below its scrolling checklist), with the selection line.
  - **Sorting, Signals, Spikes, Export, Analysis**: the same last row on each: **Run this step**, then **Refresh
    plan**, then the step's extras. Sorting's moved out of the Sorted output panel, under the log.
  - **Trials**: two rows, read (Load, Prefetch ticked, the two *to workspace* buttons) and decide (Reset cuts,
    Approve pairing, Approve next, Mark unreviewed, then Write behavior .mat); the summary line takes the full width.
  - **Probe**: the three buttons that add a probe together, **Edit probe .json...** apart; the rules' buttons in a
    row under their table; Browse and Refresh after the folder field.
  - **Artifacts**: the plot's buttons (Measure, Shade artifacts, Reset view, ?) in a row of their own and
    **Events** / **Lines...** on the Scale row, so that every row fits (the third ran off the edge: Lines... was
    out of view); **Preview / Selection** stays in view with the right column shown; **ICA components...** and
    **Fit ticked** under *Enable ICA denoising*; *Give new datasets their probe's default* on a row of its own.
  - **Project**: the behavior panel's step button with its two options, then Associate file... and Clear; **Try
    with made-up data** apart on the empty card; the top row no longer cuts **Choose...** off.
  - **Diagram**: Refresh, the view settings and the summary, then Save as HTML... and Open in Browser at the right.
  - **Visualize**: **Read events** under the Lines list; **Synthetic**: each table's Add / Remove beside it,
    Built-in design and Clear apart; **Clean up**: *Show the files that remain* with the other filters, four select
    buttons of one width; **Copy**: Find sessions lined up over the folder rows' buttons.

- EphysPipelineApp: the Artifacts plot is no longer limited to the signal it read (an artifact's **Context**, by
  default twice its length either side and at most 5 s, or the stretch **Go to (s)** read, at most 10 s). Zooming out past it (the
  wheel, Shift+←) reads a wider window, about twice the view asked for and holding what was shown, the artifact
  still chosen (`onArtViewInput`'s `widenWindow`, `ArtView.wide` and `ArtView.nextView`). The window stops at the
  recording's ends (for a reader without random access, the chunk read) and at the widest window, which also
  caps **Go to (s)** and Visualize's **Mark manual periods**: 2^25 samples × channels, at least 10 s (about 17 s
  of 64 channels at 30 kHz). A new artifact or a typed **Context** starts on its **Context** again.
- EphysPipelineApp: the Artifacts and Visualize plots take the same keys wherever both have the action. The
  Artifacts plot gains Ctrl+← / → (pan a whole view) and **A** (auto scale: the Scale fit again, the time zoom
  kept; from *Manual*, *Fit the artifact*); Visualize gains **N** / **P** (the next / previous window, as Page
  Down / Up) and **S** (**Shade artifact periods** on / off). `EphysTraceViewer.handleKey` leaves Ctrl+letters
  to the menus (Ctrl+R no longer also resets the Visualize view). Both **?** windows and **Help → Keyboard
  shortcuts** list them alike.
- EphysPipelineApp, Artifacts tab: a change to a dataset on the same probe file keeps **Order channels by probe
  layout** and the **Shanks** buttons as they were (`ArtView.layoutProbe`); a different probe resets them as before.
- EphysPipelineApp, Visualize tab: its shank and plotting controls match the Artifacts plot's. A new **Shanks**
  row under Channels (the same toggles and **All**, private `shankButtonRow` / `styleShankRow`, through new
  `syncVizShanks`) hides a shank's lanes and the units and channels on it in the spikes' own lanes. **Order by
  probe** is now **Order channels by probe layout**, grayed out without a probe and on by default with one. Both are
  kept from one dataset to the next on the same probe file (`VizShankKey`) instead of probe order being a saved
  preference (`VizOptions.probeOrder` is no longer written or read). **Traces** starts at *By shank* (black
  without a probe), as the Artifacts plot's **Color by shank** starts ticked, and sits beside **Colors**.
- EphysPipelineApp, Review tab: the firing-rate bars and the units-per-shank plot's shank labels take the app's
  shank colors (the Artifacts plot's and Visualize's *By shank*, now one palette: private `shankPalette`,
  `shankColors`) instead of `lines()`.
- EphysPipelineApp, Artifacts tab: the **ICA** list and **Follow component** moved from the Channels / Shanks row to
  a new row of their own above the plot, with the new **Heatmap** list and **Traces on top** box.
- EphysPipelineApp, Copy tab: the **Overview envelope** box of the precompute also builds the ICA components'
  activity (`<Name>_envelope_components.dat`) when ICA is on and the dataset's ICA model is there. The Clean up tab's
  *Visualize's envelopes* kind includes that file.
- The Picard ICA fit is faster on the CPU: Picard's loss, which its line search evaluates at every try and which
  is most of an iteration's time, is summed over the whole sample at once in one working array instead of one
  component (a strided row) at a time. The loss is about 1.7 times faster for 64 channels x 2^20 rows, and the
  fit of a 64-channel recording went from 107 s to 85 s. It is the same loss to rounding, and it only decides
  whether a step is taken, so the model is the same: that recording's model fitted again was the one kept, bit
  for bit (same key). A model fitted again could differ in the last digits (and so have another key) only when a
  step fell on that rounding. `picardoProgress` (private) is no longer Picard's `picardo` bit for bit in every
  case.
- Project scans are faster: an Intan `*.rhd` file that has not changed is no longer opened. A scan (the pipeline
  app's startup scan and **Scan**, `EphysProject`, and so the analysis app and the dataset browser) parsed every
  `*.rhd` header three times, in the `EphysDataset` constructor, in `refreshMetadata` and again inside
  `IntanReader.refreshMetadata`, and kept nothing for the next scan. What is read from each file (its header and
  the check of its clock) is now kept on this machine under the file's path, size and modification time, in the new
  `RecordingFileIndex` (`%LOCALAPPDATA%\ephys_analysis\recording_index.mat`, or the file `EPHYS_RECORDING_INDEX_FILE`
  names), so a scan opens only the files that are new or changed. On a project of 106 recordings (1,407 `*.rhd`
  files, a local disk), finding the recordings and reading their header metadata took about 26 s (timed on 12
  recordings and scaled); it takes 12 s on the first scan, which reads each file once, and 3 s from then on, in
  any MATLAB session. The rest of a scan (manifests, the Datasets table) is unchanged.
  - **Refresh metadata** and `EphysProject.refresh(Force=true)` open every file again
    (`RecordingFileIndex.bypass`): a file rewritten in place with the same size, within the second of its
    modification time, is not seen as changed otherwise. Deleting the index file costs only the next scan's time.
  - `OutputFileIndex`'s engine is now the new `FileFactIndex`, which both indexes use; `OutputFileIndex` keeps its
    functions, its file and the file's layout.
  - `IntanReader.parseIntanHeader` also returns `firstTimestamp` (which orders a recording's files, so
    `discoverFiles` no longer opens each file a second time) and `bytes`. New: `IntanReader.HeaderFacts`,
    `ClockFacts`. Split Intan recordings, Open Ephys, TDT and binary recordings are read at every scan as before.
  - `run_all_tests` points the index at a temporary file (`RecordingFileIndex.useTemporary`), so tests never read
    or write this machine's.

- EphysPipelineApp, Artifacts tab: the right column (the **Preview** and **Selection** tabs) is hidden when the
  app opens, so the plot takes its width. A **Preview / Selection** button at the right end of the plot's top row
  shows and hides it. A **Measure** drag shows it, since the stretch's scores are on the **Selection** tab;
  **Detect / Preview** leaves it as it is. New: `showArtResults`, `ArtResultsButton`.

- EphysPipelineApp, Artifacts plot: an **All** button after the **Shanks** buttons shows every shank again. It is
  there with a probe of two shanks or more, and on while a shank is hidden. New: `ArtViewShankAllButton`.

- EphysPipelineApp, Artifacts tab: the manual periods have a window of their own. The tab's Manual periods panel
  (the periods table, **Mark artifacts**, **Clear all**) is replaced by one button, **Manual periods (N)...**,
  which counts the active dataset's periods and opens the window, so the settings' tabs get the panel's height.
  The window lists the periods and holds **Mark artifacts** and **Clear all**. It does not block the app: turn
  marking on and drag over the plot beside it. **Keep on top of the app** (ticked by default) keeps it in front of
  the app (`WindowStyle` `"alwaysontop"`); unticked, the app can cover it. The window follows the active dataset,
  reopens where it was left, and remembers the box (preferences `ManualDialogPosition`, `ManualDialogOnTop`).
  Closing it turns marking off, and **Esc** in it does too. The Visualize tab's **Mark manual periods** opens it
  with marking on, and the Diagram's *Artifact periods* box opens the button. New: `onManualArtifacts`,
  `ArtManualButton`, `ArtManualDialog`, `ArtManualOnTopCheckBox`. `ArtManualLabel`, `ArtManualTable`,
  `ArtMarkButton` and `ArtManualClearButton` now live in the window, so they exist only while it is open.

- EphysPipelineApp, Artifacts plot: the plot has no legend and no help text under it, so it takes their height.
  The help is on a **?** button right of **Reset view** (the `help` icon), which also says what each color means.
  The **Shank** box is now **Shanks**, a button per shank of the probe in the color its lanes are drawn in (black
  with **Color by shank** unticked), filled while shown: click one to hide or show that shank's channels, several
  at once (the last one shown stays on); the subtitle says *on shanks 1, 3*. It stands for the legend. A bad
  channel's lane reads *(bad, left out)* while **Leave out bad channels** is ticked, *(bad)* otherwise, as the
  legend said. `ArtViewShankDropDown` is replaced by `ArtViewShankButtons` (in `ArtViewShankGrid`), and
  `ArtViewHelpButton` is new.

- EphysPipelineApp, ICA components window: the window now always stays in front of the app (`WindowStyle`
  `"alwaysontop"`) without blocking it, so the Artifacts plot can be zoomed, panned and paged while the window stays
  visible; before, a click on the plot brought the app in front and hid the window. The **Modal** box is gone
  (preference `ICADialogModal` no longer read). The window opens where the last one was left, at its size
  (preference `ICADialogPosition`), so once moved off the plot it stays off it. `ICAComponentsDialog` takes
  `Position` and `OnClose(POSITION)`, and no longer takes `Modal` or `OnModalChanged` or has `setModal` or `Modal`.

- EphysPipelineApp, Project tab: **Clear ticks (= all)** is now **Clear all ticks**. It does the same thing, and its
  tooltip still says that with no row ticked a run takes all the datasets.

- EphysPipelineApp, ICA components: the Artifacts tab's plot now shows what the components take out, in place of the
  window's own *Before / after* plot (gone, with its **Time (s)**, **Window (s)** and **Channels** fields). Every tick,
  **Suggest**, **Clear** and **Fit again** redraws the plot at once (saved or not, the zoom kept); when the window
  closes it goes back to the dataset's saved choice. A new **ICA** list above the plot draws *Original (no ICA)*,
  *ICA removed* or *ICA removed + original* (the original in light blue under it), whenever ICA is enabled and the
  dataset has a model. **Follow component** draws the channels that carry most of the component selected in the
  window. The plot is read as stored and has the components taken out, the reference subtracted and the detection
  filter applied, in that order. The window's time course
  and spectrum are over the stretch the plot shows. The window is no longer modal by default, so the plot keeps its
  keys and mouse while it is open; its **Modal** box makes it modal again, and the choice is remembered
  (`ICADialogModal`). `ICAComponentsDialog` takes `OnChange`, `Modal`, `OnModalChanged`, `Time` and `Window`, and
  no longer takes `Lanes` or has `setLanes`, `LaneChannels` or `LaneOffset`.

- EphysPipelineApp, Signals tab: each signal type has its own settings tab (**LFP**, **MUA**, **SPIKE**, **AUX**, each
  with its common-reference and ICA ticks), then **Channels & artifacts** and **Output**. Above the tabs, always in view:
  **Enable the Signals step**, **Reset to defaults**, which signals to **Compute**, and **Overwrite existing**, now one
  box per signal, with a line saying which files a run replaces and which it keeps. A signal's tab reads *LFP (off)*
  while it is not computed.
- Signals step: `Signals.Overwrite` is replaced by `LFP_Overwrite`, `MUA_Overwrite`, `SPIKE_Overwrite` and
  `AUX_Overwrite`. With one file per signal type, a run writes again only the files whose signal's Overwrite is on (or
  that are stale, with `OverwriteStale`), writes the missing ones and keeps the rest, each with its own plan and result
  row; every computed signal is still derived, so the files match a full run. One file for every signal is replaced
  when any computed signal's Overwrite is on. A saved config, or a script line, with `Signals.Overwrite = true` turns
  all four on. `EphysDataset.toMat` takes `Types` (the signal files to write); `EphysPipeline.signalsDecision` says,
  per file, what the plan, the run and a generated script do. A recording found without aux inputs no longer counts
  its missing `_AUX` file as work (`skip: no aux inputs recorded`). The Overwrite switches are not part of the
  options hash, so no existing output turns stale.
- EphysPipelineApp, Artifacts tab: the left column holds its settings on four tabs, in the order a read of the
  recording applies them: **Bad channels**, **ICA**, **Reference** and **Detection** (shown first). The **Dataset** box sits
  above them and **Detect / Preview**, with its status line, below them, so both are in reach from any tab; the manual
  periods stay at the bottom. A settings tab with a problem in its fields, or with a line in red (what a run would
  stop on), carries the tab strip's sign after its name, *Reference x* or *Detection !*, and its tooltip says why
  (`syncArtSettingsTabs`; the sign is `private/stateGlyph.m`, shared with the tab strip). A setting opened from the
  Diagram or the Run tab's issues shows its settings tab as well as the Artifacts tab (`openSetting`). No config
  field or control property changed.
- EphysPipelineApp: the **Phy command** field moved from the Sorting tab to the Review tab, below its **Open in
  phy**. It is still the preference `PhyCmd` and still sets the command both tabs' **Open in phy** run.
- A pipeline run with the Artifacts step and background sorting no longer waits for every dataset's artifacts
  before sorting starts. The two steps go dataset by dataset (`EphysPipeline.overlapSorting`,
  `runSorting(Artifacts=true)`): each dataset's sort starts as soon as its artifacts are found, and sorts while the
  next datasets' artifacts are found. A run that finds every `Sorting.MaxConcurrent` slot taken is held (row
  `queued`) and starts when one frees, the detection going on meanwhile. The Run tab's diagram shows both steps
  underway, its headline names both, and the time left counts them as one. Blocking sorting and rehearsals keep the
  steps one after the other.
- With the Parallel section on as well, the artifacts detection no longer waits for each dataset's sorting `.bin` to
  be written either: it is written on a worker of the process pool (`EphysDataset.writeSortBin`, `parfeval`), and
  the next dataset's artifacts are found meanwhile. Once the worker is done, the run's files are written
  (`runKilosort` / `runSpikeInterface` take `BinWritten=true`) and the run starts, is held for a slot or is queued,
  as before. A failure on the worker is the dataset's `error` row; a cancel stops the writes still going.
- The lab database client moved out to the CarasLabDB repository, as its `+labclient` package, so every toolbox of
  the lab (this one, EPsych) records through one client: one settings struct, one vault password, one storage-root
  map, one outbox and one lamp per computer. `LabDB`, `LabDBSettings`, `LabDBSecrets`, `LabRoots`, `LabBundles`,
  `LabOutbox`, `LabHasher`, `fileSha256`, `LabDBBackend`, `LabDBCarasBackend`, `LabDBFakeBackend`, `LabDBPanel`,
  `LabDBLamp`, `SubjectAssignDialog` and the sending of `LabSync` are now `labclient.DB`, `Settings`, `Secrets`,
  `Roots`, `Bundles`, `Outbox`, `Hasher`, `fileSha256`, `Backend`, `CarasBackend`, `FakeBackend`, `Panel`, `Lamp`,
  `SubjectAssignDialog` and `Sync`. This repository keeps `LabCapture`, `LabLocator` and `LabLocatorDialog`, and
  gains `LabBridge` (the door to the package, safe while it is missing: the lamp reads "attention", the apps work
  without the database) and `useCarasLabDB` (finds a CarasLabDB checkout beside this one or in `CARASLABDB_DIR`).
  The CarasLabDB repository must now be on the MATLAB path (documentation/database.md, Requirements), with a
  client of interface version 3 or later (`labclient.Api.Version`, `LabBridge.ClientVersion`): an older checkout is
  not used, and the lamp says to update it. The toolbox
  hands the client its session-file hooks (`readSession`, `copyOfSession`, `assignSubject`) as tool
  `ephys_analysis`; its datasets' records say so (`dataset.tool`), and a MATLAB that does not run it (EPsych's)
  leaves them in the shared outbox untouched. The records written before records named their tool (every record in
  an outbox taken over from before the move) name none: the client assumes no tool for them, and this toolbox
  registers as the one that takes them (`TakesUntagged=true`), so they are still sent.
- The settings moved from the app preferences (group `LabDB`) to the client's (group `CarasLabDBClient`), and the
  outbox, hashes and caches from `%LOCALAPPDATA%\ephys_analysis\labdb` to `%LOCALAPPDATA%\caraslabdb\client`. The
  first start after the move takes them over once and logs it (`migration_from_ephys_analysis.log`): the settings are
  copied when the client has none, the files are moved unless a file is already at the destination (never
  overwritten), and what was being sent stays. `EPHYS_LABDB_DIR` is now `CARASLABDB_CLIENT_DIR`.
- The subjects nearest a folder's subject id are ranked by an edit distance the client computes itself, so the
  Text Analytics Toolbox is no longer needed. The out-of-process hash job uses .NET's SHA-256 only (no
  `Get-FileHash`), which works from a PowerShell whose module path is another PowerShell's.
- `test_LabDB` now tests `LabBridge`; the client's own tests (bundles, the golden bundle
  `bundle_event_v1.json`, the outbox, the hashes, the window, the lamp, sending) are in the CarasLabDB repository,
  `tests/matlab/LabClientTests.m`.

### Removed

- The adaptive weighted CAR (Khorasani, Shalchyan & Daliri 2019). The common reference is now `"none"`, `"car"` or
  `"cmr"`, after the optional local reference and ICA. Gone: `weightedCAR` and `test_WeightedCAR`,
  `EphysDataset.prepareWCAR` and its `<Name>_wcar.mat` state (old files can be deleted), `EphysDataset.defaultWCAR`
  and `ArtifactConfig.ReferenceWCAR`, `deriveSignals`' (and `toMat`'s, `intan2matlab`'s) `referenceMethod` and
  `wcarOptions`, the config's `Reference.WCAR_*` fields and `EphysPipelineConfig.wcarOptions`, and in the app *WCAR*
  in the Artifacts tab's reference list with its parameters, the Diagram tab's *Adaptive weighted CAR* box and the
  dialog that worked the state out before a run or a plot.
  - A config saved with the weighted CAR loads without a word about its `Reference.WCAR_*` fields (they are
    dropped). `Reference.Mode` `"wcar"` loads as it is: `validate` refuses it and says it was removed, and the app
    keeps the reference shown and reports the value it could not show. A dataset still set to `"wcar"`
    (`ArtifactConfig.Reference`) stops before anything is written, with `EphysDataset:applyReference:BadMode`,
    which says the same.
  - `configHash` hashes the `Reference` section with the removed fields at their defaults, so outputs made with
    CAR, CMR or no reference stay current. The sorting `.bin`'s fingerprint no longer holds the weighted CAR's
    options, so the next sort that reuses a `.bin` writes it again, once.
  - Records made with it still read: a `.bin` sidecar or manifest that says `"wcar"` is described (with its order
    and Q) by `ManifestText` and the manifest viewer, and such a `.bin` still keeps the sorter's own common
    reference out (`runKilosort`, `runSpikeInterface`, `run_si.py` now do so for any reference but `"none"`).

### Added
- **Hide controls on the pipeline app's Artifacts and Visualize plots.** A button at the right end of the
  controls above the plot (the Artifacts plot's row of buttons, the Visualize toolbar), or **H** with the pointer
  over the plot, folds every row of controls above the plot away, and the plot takes their height. The note above
  the plot stays, with **Show controls** at its right; it, or **H** again, brings the controls back and the plot
  shrinks to its usual height. Display only, not saved (`showPlotControls`). New icons `hideControls` and
  `showControls`.
- **Current source density (CSD) as a fifth signal of the Signals step**, beside LFP, MUA, SPIKE and AUX. Tick **CSD**
  in the Signals tab's **Compute** row (`Signals.CSD`, with `CSD_Overwrite`); a **CSD** tab holds its settings
  (`CSD_Fs` and the filters of its own potentials, `CSD_Reference`, `CSD_ICA`, and the estimator: `CSD_Method`
  `spline`, `delta`, `step`, `standard` (the iCSD toolbox) or `kcsd` (kCSD-python), `CSD_Layout`, `CSD_Columns`,
  `CSD_Grid` (at the electrode sites, or every `CSD_StepUm`), the tissue and the kCSD options `CSD_K*`). The step
  derives the potentials with their own rate and filters (not saved), applies one linear estimator per column of
  the probe to the whole session, and writes `<Name><Suffix>_CSD.mat`: `Y.CSD`, `[nSamples x nPoints]` single in
  µA/mm³, positive = source, with `info.CSD` (the points, the columns and each column's matrix `W`) and a
  `Processing.signals.csd` record in the manifest. A dataset whose probe has no column of 3 or more sites gets none
  (plan: `skip: no probe column for CSD`, decided from the channels the run keeps, with notes for a `_CSD` file that
  is not there and for an older one that is: kept, not up to date, never deleted; warning
  `EphysDataset:deriveSignals:NoCSD`). The CSD file has its own options hash (`Processing.signals.csd_hash`,
  `configHash` `"signals:csd"`): ticking CSD, or changing a setting only it uses, leaves the LFP / MUA / SPIKE / AUX
  files up to date, a CSD file just written reads up to date, and a setting every signal shares still stales every
  file (one combined file is stale when either part is); with CSD off nothing differs. A CSD that cannot be made or
  fails costs the other signals nothing: its file has its own `skipped` / `error` row (log: `CSD ERROR <message>; the
  other signals are written`), the CSD is derived only on a run that writes its file, `deriveSignals` has an optional
  fourth output `csdError` and `toMat` returns `out.csdError`. A channel the step interpolates as bad never feeds the
  CSD (`csdEstimator`'s optional `chan.bad`, `E.columns(k).bad`, `Processing.signals.csd.bad_channels` and each
  column's `bad`): on the sites grid its site is still a point, estimated from the good sites, by the spline iCSD and
  kCSD (a bad channel at the very top or bottom of a column gets the spline model's boundary value, 0); the delta,
  step and standard methods stop with `csdEstimator:BadChannel`, as they stop on a gap
  (`csdEstimator:NotUniform`), both naming the remedy, Method spline or kCSD. kCSD's R and lambda are chosen once per column on a sample of the session
  (`CSD_KSelect` `cv`, `lcurve` or `fixed`; by default 1, 2, 3, 4 and 6 times the spacing of the sites). The
  kCSD-python folder and Python are settings of the computer (`AppPrefs` group `CSD`, `KCSDFolder`, `KCSDPython`),
  written by the CSD tab, not config fields. New: `csdOptions`, `csdEstimator`, `csdApply` and `useICSD` in
  `pipeline/`, `EphysDataset.csdColumns`, `recordingChannels(info, n, "CSD")`, `DatasetOutputs.CSD`
  (`out.has("CSD")`, `out.load("CSD")`), `deriveSignals` / `toMat` with `dataTypeOut` `"CSD"` and the options `CSD_Fs`,
  `CSD_bpLoHi`, `CSD_NotchHz`, `CSD_NotchBW` and `csd`; `icsdEstimate` gains `ContPoints`, `kcsdEstimate` gains
  `Estimator` (and `info.estimator`, `info.source`) and looks first at the `CSD` preferences. The iCSD toolbox is
  bundled in `toolboxes/iCSD` (Pettersen's CSDplotter, GNU GPL; `THIRD_PARTY_NOTICES.md`), so there is no path setup.
  The CSD is usable everywhere: the pipeline app's Visualize tab (*Show*: *CSD*, a lane per point, in µA/mm³), the
  Diagram, the analysis-copy window (a **CSD** box, ticked by default, `DatasetOutputs.analysisFiles` defaulting
  `Signals` to LFP, MUA, AUX and CSD; a dataset without one is copied with the note `no CSD file`, as for AUX) and the
  Export step (**Signals** accepts CSD); the analysis app
  (a **CSD** column in the datasets table, *CSD* as **Observe** and layer **Source**, heat maps of it with the colors
  symmetric about zero in blue-white-red and a µA/mm³ color bar, each column of the CSD (a shank, and within it
  each x position) one block from the top of the probe down whatever the sort settings say, parted by a dark line (the
  new aesthetics part *CSD column divider*) and named on the y axis (`sh0`, `sh0 x8`, ` · <session>`); the
  observation list, stacked traces, browser results and Raw Data follow the same order; a point at a site acts as
  that site's channel (a point averaging two channels, `A+B`, is found through either), one between sites is named by
  its label and neither follows nor is followed; a continuous panel mixing units says *Amplitude (mixed units)*,
  stacks each row on its own scale with its unit in its name, and Validate warns; the magnitude aggregate and transform are
  refused for it, and a missing CSD skips with *No CSD: ...*); the dataset browser (a **CSD** data box, picked by
  channel or by shank, a row per point); and the NWB export (`processing/ecephys/CSD`, a `TimeSeries` in `A/m^3`
  with conversion 1e3 over the stored µA/mm³, a description stating the grid and the step each column used and flagging
  the points estimated without a bad channel's potentials as model estimates, and a `CSD_points` table, checked when the
  file is read back; the Visualize tab's note gives the step each column used and the number of points estimated at
  bad channels' sites; naming
  CSD for a dataset without one warns `EphysDataset:exportNWB:NoCSD`). `epochMatrixCSD`, `sessionDataCSD` and the
  two browser CSD scripts, which estimate a CSD after the fact from potentials, now refuse data that is a CSD
  already, and the scripts use the bundled iCSD.


- The channel mapper saves the probe map for the pipeline app in one step: **Save to probe folder** (toolbar and
  *File* menu) asks the file's name and writes the Kilosort4 probe `.json` and its `.chanmap.json` sidecar into
  the pipeline app's probe folder, with no file dialog; it asks before replacing a probe of that name. Opened from
  the pipeline app (**Map channels...**), the Probe tab then lists the new probe and selects it, and the app's
  status bar says so. Opened on its own, the mapper writes to the folder the pipeline app last used. New
  `ChannelMapperApp.saveToProbeFolder` (no dialogs; `Folder`, `Overwrite`, `Notes`) and `probeFolder`. The
  pipeline app's Probe tab also reads its folder again each time it is shown, so a probe saved there since is
  listed. **Export Kilosort4 probe .json...** stays, for writing the files anywhere; its file dialog now starts in
  the folder the pipeline app last used when the mapper is opened on its own.

- The pipeline app's plots pick a common EEG band: the Visualize tab's new **Band** (above High-pass / Low-pass,
  which it fills in; *Raw (no filter)* clears them) and the Artifacts plot's **Filter**, which now lists the
  bands after *Custom*. The bands are `SignalFilter.presets`' band-passes: delta 1-4 Hz, theta 4-8, alpha 8-13,
  beta 13-30, low gamma 30-60, high gamma 60-150 and ripple 150-250, then a spike band, 300-6000 Hz (the plots'
  own, not a preset). The Artifacts plot's **Filter** also gains *Raw recording*: no filter at all, where *As
  detected* is filtered whenever detection is (the reference and the ICA menu still apply). The display only, as
  before.

- ICA denoising, a low-pass of the fit sample: `ICA.FitLowpassHz` (the ICA tab's **Fit low-pass (Hz)**, under
  **Fit high-pass (Hz)**; 0 = none, the default) low-passes the sample the model is fitted on, so the fit can be
  steered by the slower activity only (movement, LFP-band noise) and not by spikes. With `ICA.FitHighpassHz` the
  sample is band-passed between the two (zero-phase, 4th-order Butterworth, `filterContinuous`); the low-pass must
  be above the high-pass (`validate`, `EphysDataset:ICA:Bad`) and below the Nyquist frequency
  (`EphysDataset:prepareICA:FilterAboveNyquist`). The components are still removed from the broadband read. The
  measures are taken on the filtered sample, so a low-pass at 300 Hz or below leaves `spikeBand` near 0. Another
  value fits another model; 0 keeps the fingerprints, model keys and output hashes as they were, so no model or
  output turns stale. The model's `fit` record adds `lowpassHz`, and the Diagram's ICA box says the band.
- EphysPipelineApp: a display filter for the Artifacts plot. **Filter**, at the end of the **Channels** row,
  draws the plot *As detected* (the default, as before), *As the ICA fit* (the ICA tab's **Fit high-pass** and
  **Fit low-pass**) or *Custom* (the plot's own **High-pass (Hz)** and **Low-pass (Hz)**; typing one picks it),
  a zero-phase 4th-order Butterworth (`artViewFilter`). The display only: detection, the ICA fit and every run
  keep their own filters. The fields show the cut-offs drawn, the subtitle names them, and the ICA views, the
  heatmap and **Measure** take them too. A low-pass not above the high-pass, or a cut-off at or above the
  Nyquist frequency, is refused (the field goes back, the status line says why). Kept with the viewer's other
  options in `ArtifactViewOptions`. The ICA components window takes the plot's filter
  (`artICADialogFilter`): its time course is drawn filtered and its spectrum draws the filtered component over
  the unfiltered one (light gray), the spike band share in its title still the unfiltered one's. A script gives
  it with `ICAComponentsDialog`'s new option `Filter` (Type, Cutoff, Order; error
  `ICAComponentsDialog:BadFilter`), `setFilter(F)` or `setStretch(T, W, Filter=F)`; the stretch is then read
  with a margin for the filter's edges, as the plot reads it. The average around artifact onsets is not
  filtered.
- EphysPipelineApp: the dataset's digital lines on the Artifacts plot, as on the Visualize tab. **Events**, at
  the right of the ICA / Heatmap row, draws them *Over the traces* (a solid line at each onset, a dotted one at
  each offset, across the lanes), *Above the traces (TTL)* (a TTL row per line above the top lane, named on the
  y axis), *Both* or *Off* (the default; kept in `ArtifactViewOptions`). **Lines** says how many are drawn and
  opens a menu of them (each ticked while drawn, *All lines with events*, *None*) with **Read events**, which
  reads the recording's digital inputs while none are found. The lines come from where Visualize finds them
  (the Signals extract, else `<Name>_events.mat`): its search is now the private `datasetEventLines`, which
  `loadVizEvents` and the Artifacts plot's `artEventLines` share. Both plots draw them with new
  `EphysTraceViewer` statics, `eventMarkXY`, `ttlTraceXY` and `eventRowHeight`, which the viewer's own event
  drawing now uses.
- ICA denoising, shank by shank: `ICA.Groups` `"shank"` (the ICA tab's **Fit**: *Each shank on its own*) fits
  each shank of the dataset's probe (its `kcoords`) on its own, so a component is made from, and removed from,
  one shank only. The model is the shanks' models side by side (`U` and `A` 0 off each component's shank), its
  components listed together with their shank (the ICA components window's **Shank** column). `icaFit` takes
  `Groups` (a number per channel) and `GroupName`; `breadth` and `carCorr` are then measured within the group.
  `"all"`, the default, fits as before, bit for bit, under the same keys.
- ICA denoising, a distance taper: `ICA.TaperUm` (the ICA tab's **Distance taper (µm)**, 0 = off) takes each
  removed component out in full at its peak site and less with distance from it (a Gaussian of this width on the
  probe), so its removal stays local. `icaProjection` takes `TaperUm` and `Positions` and returns the taper as a
  fourth output; `applyICA`, `icaRecord` (and the records' `taper_um`), `deriveSignals`, the ICA components
  window's variance removed per channel and the Artifacts plot all take it. It applies to every removed
  component, so a broad one is left partly in place far from its peak: keep it off for those. Changing it keeps
  the model and the components picked; it is in the outputs' hashes only while it is above 0.
- `EphysDataset.DefaultProbeFile`: the probe a dataset is laid out on while it has no `ProbeFile` (its subject's
  probe rule, else `Probe.DefaultProbeFile`: new `EphysPipeline.fallbackProbe`, set by `applyConfigToDatasets`).
  `channelLayout` falls back to it; `probeLayout` reads the layout of the probe in use, again only when its file
  changes.
- EphysPipelineApp: each tab's **Dataset** box (Trials, Probe, Artifacts, Sorting, Spikes, Visualize) marks every
  dataset with how far that tab's work on it has gone (✓ done, ○ still to do, – nothing to do there) and a note:
  Trials *prefetched* or not and how the pairing stands (*pairing approved*, *(auto)*, *pairing to review*, *not
  paired*); Probe the probe (its own, a rule's, the default, *missing*) and the channels excluded; Artifacts the
  artifacts detected and how ICA stands (*ICA: 2 removed*, *ICA to review*, *ICA not fitted*); Sorting *sorted* or
  *curated in phy* with the good units, *sorting now*, *queued to sort*, *not sorted*; Spikes the day its spikes
  file was written; Visualize what there is to show over the recording. The box's tooltip explains the marks.
  Beside each box (under it on the Artifacts and Visualize tabs): **◀** and **▶** for the dataset above and below,
  and **Next ○** for the next dataset still to do on that tab, wrapping around, as **Approve, next** does. What
  the files say is read once per output folder (one listing) when the Project table is built, and again for the
  active dataset when it changes, when its box opens and after an action that writes such a file; the Project
  table's Sorting cell and status filter use the same reading. New: `datasetFileFacts`, `datasetFacts`,
  `datasetPickerItems`, `datasetsAfter` (private), `refreshDatasetFacts`, `onDatasetStep`; `datasetPicker` takes
  the tab and returns the box (`Buttons="right"` or `"below"`).
- ICA denoising: **Keep a fit that did not converge** (`ICA.KeepUnconverged`, off by default) on the Artifacts
  tab's ICA settings, under **Max iterations**. A fit that ends with *did not converge* was an error, and its
  components were thrown away. With the box ticked they are kept as the fit left them, with the warning
  `icaFit:NotConverged`, and are reviewed, saved and removed as any others; the ICA components window, the ICA
  tab's status line and **Fit ticked**'s alert say the fit did not converge. Such a model is cached, and used
  only while the box stays ticked and **Max iterations** is unchanged; otherwise it is fitted again (a new key:
  the components picked on it are voided). A model that converged is the same either way, so no fingerprint,
  output hash or envelope changes. New: `icaFit`'s `KeepUnconverged` option, `model.convergence.message`, and
  `converged` and `maxIterations` saved beside the model in `<Name>_ica.mat`. The *did not converge* error names
  the option, and **ICA components...** suggests it when a fit fails so.
- EphysPipelineApp, Review tab: a **Shanks** row above the units table, as the Artifacts plot's: a button per shank
  of the sort in its color, and **All**. A shank toggled off leaves the units table and the units-per-shank,
  firing-rate and amplitude plots (their subtitles say *on shank 1*); the Summary counts every unit. The row keeps
  its selection across sorts with the same shanks on the same probe file. New: `ReviewShankGrid`,
  `ReviewShankButtons`, `ReviewShankAllButton`, `ReviewShankKey`; the Artifacts plot's row and this one share the
  private `shankButtonRow` and `styleShankRow`.
- EphysPipelineApp, Review tab: the shank plot's **Spikes**, count, **Mean ±** and band are kept between sessions
  (preference `ReviewShankOptions`).
- EphysPipelineApp, Artifacts tab: a **Heatmap** list above the plot (*Off*, the default, *Selected component*,
  *What ICA removes*, *Signal*) draws the channels by time as colors under the traces: blue negative, white zero,
  red positive. *Selected component* is what the component picked in the ICA components window contributes to each
  channel, in microvolts, as the pipeline would see it (after the reference and the preview's filter); it needs
  that window open with a component picked, else no heatmap is drawn and the subtitle says to pick one. *What ICA
  removes* is what the ticked components together take out of each channel (the saved choice with the window
  closed): the view that shows whether the removal is broad or concentrated on a few channels. *Signal* is the
  signal the traces draw. *Selected component* and *What ICA removes* need ICA denoising on and a fitted model,
  else no heatmap is drawn and the subtitle says so. **Traces on top** (ticked by default) draws the traces over
  the heatmap on the usual channels; unticked, the heatmap alone shows every channel on the shanks shown, top of
  the probe first while **Order channels by probe layout** is ticked, and **Channels** and **Follow component** are grayed. Full color is the lane's half height with the traces on
  top; alone, the **Scale** list fits it to the heatmap's own values. The voltage keys and *Manual* change it, and
  the y label gives it (*color ±12 uV*). The two settings are kept between sessions. New public static function
  `EphysTraceViewer.signedExtreme` (of each bin's minimum and maximum, the one farther from zero), used by the
  Visualize tab's heatmap and by this one. With more than about 40 rows only some lanes are labeled on the y axis.
- EphysPipelineApp, Artifacts tab: the **ICA** list has a fourth choice, *What ICA removes*: the traces draw what
  the ticked components take out (the original minus the ICA removed). Spike-shaped events in them are a sign that
  a ticked component carries neural signal. The new key **I** over the plot flips between *Original (no ICA)* and
  the ICA view shown before it, to blink between before and after.
- EphysPipelineApp, ICA components: a list above the probe picture, *Weights of the selected component* (as before)
  or *Variance removed per channel (ticked)*: each channel colored by the share of its variance (on the fit sample)
  that the ticked components remove together, white 0% to red 100%, updated as you tick; a stem plot by channel
  without a probe. The title names the largest share and its channel. A model fitted before this version may not
  hold the shares: the window then says to press **Fit again**. The power spectrum's title now gives the share of
  the component's power in the spike band (*Component 3: power spectrum (38% of its power at 300-6000 Hz)*,
  `bandpower`). `ICAComponentsDialog` has the read-only properties `WeightsMode` (`"weights"` or `"removed"`) and
  `SpikeBandShare`, and the method `showWeights(mode)`.
- EphysPipelineApp, Artifacts tab: the strip of the whole recording under the plot draws where ICA components are
  active, so you know where to look before removing them. Two lines on one scale: dark red, the components being
  removed (the ticked ones while **ICA components...** is open, else the dataset's saved choice; an upper estimate,
  the components' peaks combined, exact for one component) and teal, the component picked in that window. Each is the
  component's peak size per stretch of the recording, in microvolts (its contribution as its RMS over the fitted
  channels, from the recording as stored); the strip's caption gives the microvolts at full height (*; lines: ICA
  removed (red), component 3 (teal), full height 85 uV*) or how far the reading is (*; reading ICA activity: 40%*).
  It takes one pass over the recording per ICA model, read in the background while the tab is showing, after the
  strip's own signal, and kept in the new `<Name>_envelope_components.dat` beside the other envelopes (a display
  cache of a few MB, built again when the model changes; the Clean up tab lists it with the other envelopes). The
  plot's **?** help says so. The Copy tab's **Overview envelope** box (`SessionPrecompute`) now also builds it when ICA
  is on and the dataset's ICA model is there; it never fits a model, and without one says the components' activity
  waits for the ICA model. New `EphysTraceSource.components(ds, st)` (`st` defaults to `ds.ICAState`): a source whose
  columns are the components' contributions (`IC1` to `ICn`, microvolts), built into an envelope by
  `EphysTraceEnvelope(src)` and not listed by `EphysTraceSource.forDataset`. `EphysTraceOverview.setRate` takes a
  struct array (`x`, `y`, optional `color` and `name`) to draw several lines.
- EphysPipelineApp, ICA components: a **Go to peak** button, beside **Fit again**, on while a component is picked: the
  Artifacts plot shows the stretch of the recording where that component is largest (as wide as the stretch shown,
  or 2 s). It uses the activity read for the strip; until that is read the window says so (*Go to peak: the
  components' activity over the recording is still being read (40%): try again when the strip under the Artifacts
  plot shows its lines*). `ICAComponentsDialog` takes `OnGoTo` and has the method `goToPeak()`.
- EphysPipelineApp, ICA components: a list above the time course, *Time course over the stretch shown* (as before)
  or *Average around artifact onsets*: the picked component's average from 50 ms before to 100 ms after the start of
  each artifact period (the detected artifacts of the last **Detect / Preview** and the manual periods; up to 50,
  spread through the list), with its standard error as a band and a dashed line at the onset. A component that jumps
  at the onset carries the artifacts; a flat one does not. With no periods the panel says *No artifact periods yet:
  press Detect / Preview on the Artifacts tab, or mark manual periods there.* `ICAComponentsDialog` takes
  `ArtifactsFcn` and has the read-only properties `TimeMode` and `ArtifactAverage` and the method `showTime(mode)`.
- ICA denoising: a spike-band measure and a warning for components that look like neurons. The model's `measures`
  hold `spikeBand`, the share of each component's power between 300 Hz and 6 kHz (or half the sample rate if lower;
  NaN when that is too low), 0 to 1. A model fitted before this version lacks it until it is fitted again (**Fit
  again**, `prepareICA(Refresh=true)`); nothing is fitted again by itself and saved choices stay valid. The ICA
  components table has a **Spike band (%)** column before **Suggested**. New function `[k, why] =
  icaSpikeLike(model, Breadth=0.25, SpikeBand=0.5)` returns the components that are local (breadth at most 0.25) and
  have at least half their power in the spike band, with a sentence for each (*local (breadth 0.13) and 96% of its
  power in the spike band*); `icaSuggest` and its rules are unchanged. In the window those components' Spike band
  cells are amber, and ticking one shows an amber warning under the summary (*Component(s) 2, 5 look like a neuron
  rather than noise ... removing them removes spikes. Check What ICA removes on the Artifacts plot before saving.*);
  it is a warning only, and **Save** stays on. `ICAComponentsDialog` has the read-only properties `SpikeLike` and
  `Warnings`.
- ICA denoising: the Picard fit can run on the GPU, `ICA.Device` (`"cpu"`, the default, or `"gpu"`), passed to
  `icaFit`'s new `Device`. On the GPU (Parallel Computing Toolbox, `gpuArray`, a supported NVIDIA GPU; in double
  precision) the work over the samples runs there and the rest on the CPU: on an RTX 4090 the fit of a 64-channel
  recording (2^20 rows) took 9 s, against 85 s on 8 CPU threads. The model is the CPU's to rounding (1.5e-14 in
  `U` there; bit for bit from one GPU fit to the next), and records where it ran (`options.Device`); the pipeline's
  log says *on the GPU*. Without a GPU MATLAB can use (`canUseGPU`) the fit runs on the CPU with the warning
  `icaFit:NoGPU`; a GPU that fails during the fit (a `parallel:gpu` error) is the warning `icaFit:GPUFailed` and
  the fit runs again on the CPU. RICA always fits on the CPU. `Device` is in neither the model's fingerprint nor
  the outputs' `options_hash`: changing it keeps the models already fitted (and the components picked on them),
  and no output turns stale. On the Artifacts tab's ICA settings: **Fit on**, *CPU* / *GPU (NVIDIA graphics
  card)*, off for RICA. `EphysDataset.validateICA` and the config's `validate` refuse a value other than `"cpu"`
  or `"gpu"`; `validate` warns about `"gpu"` with RICA, or with no GPU MATLAB can use. The pipeline diagram
  says *fitted on the GPU*.
- ICA denoising: the fit's convergence threshold is a setting, `ICA.Tolerance` (`NaN`, the default: the method's
  own, 1e-7 for Picard, 1e-6 for RICA), passed to `icaFit`'s `Tolerance`. A larger value stops the fit sooner,
  for a fit that ends with *did not converge*; that message now names the setting. On the Artifacts tab's ICA
  settings: **Convergence tolerance** with **Method's default** (ticked, the field shows the method's own). The
  model's fingerprint and the outputs' `options_hash` hold it only while it is set, so the models fitted before
  keep their keys (and the components picked on them) and no output turns stale. `EphysDataset.validateICA` and
  the config's `validate` refuse a value that is not `NaN` or above 0.
- ICA denoising: the fit's iteration limit is a setting, `ICA.MaxIterations` (`NaN`, the default: the method's
  own, 500 for Picard, 1000 for each of RICA's fits), passed to `icaFit`'s `MaxIterations`. Raise it for a fit
  that ends with *did not converge* while its gradient was still falling. On the Artifacts tab's ICA settings:
  **Max iterations** with **Method's default** (ticked, the field shows the method's own), under **Convergence
  tolerance**. A fit stops where it converges, so the limit changes no model that converged: it is in neither
  the model's fingerprint nor the outputs' `options_hash`, and changing it keeps the models already fitted (and
  the components picked on them). `icaFit`'s *did not converge* messages name both settings.
  `EphysDataset.validateICA` and the config's `validate` refuse a value that is not `NaN` or a whole number of 1
  or more; the pipeline diagram says *at most N iterations* for a limit set.

- Precompute for curation: after a copy, the slow work curation waits for is done ahead of time. New class
  `SessionPrecompute` runs four steps on copied session folders with a pipeline config: **trial pairing** (the
  digital lines kept in `<Name>_events.mat`; with `Behavior.AutoApprove` a matching pairing approved),
  **ICA fit** (`<Name>_ica.mat`; components chosen with `Selection` `"auto"`), **artifact detection** (kept in
  `<Name>_artifacts.json`, waiting while ICA components are to be chosen by hand) and the **overview envelope**
  (`<Name>_envelope_recording.dat`). What is current is only checked, so a session can be passed again at little
  cost; each step reports `computed`, `ready`, `skipped`, `waiting`, `failed` or `not reached`. A dataset a
  pipeline run holds (`RunLock`) is left alone. `SessionPrecompute.run` works in this MATLAB (with `Deadline`,
  `CancelFcn`, `ProgressFcn`, `DoneFcn`); `start` / `poll` / `cancel` run it in a hidden MATLAB at below-normal
  priority (job files under `%LOCALAPPDATA%\ephys_analysis\precompute_jobs`). `RunLock.pidAlive` is now public,
  for `poll` to tell a job whose MATLAB has gone.
  - Copy tab: a **Precompute for curation** panel (the four steps, **Config**, **Time limit (min)**, **Use
    process pool**, **Stop**; preferences). After **Copy selected**, the copied sessions are precomputed in the
    background, oldest first, with progress on the panel; as each dataset is done the open project's dataset
    reads its manifest again.
  - `CopySchedule`: settings `Precompute`, `PrecomputeConfig`, `PrecomputeMaxMin` (default 120) and
    `PrecomputeParallel`. Each scheduled run then precomputes the copied sessions of its days, starting no step
    after the time limit; leftovers go to the next run. `copyNew` and `last_run.json` report it (`Precompute`,
    `PrecomputeError`), and the status line and its tooltip say what was done. A precompute that fails does not
    fail the run.
- Artifacts tab: a detection kept in `<Name>_artifacts.json` with the tab's settings (by a run or by the
  precompute) is shown at once, without reading the recording: the per-channel table, the summary and the
  artifacts in the viewer and on the strip. It is shown when the tab opens, when it shows another dataset, when
  the precompute has done the active dataset, and on **Detect / Preview** (which reads the recording only when
  there is none). The cache now keeps the detection's `summary` (as `analyzeArtifacts` reports it, per-channel
  counts included); `EphysDataset.artifactIntervals`' second output carries it, and
  `EphysPipeline.cachedDetection` returns it as a fourth output and takes `Preview=true` (detection counted as
  on). Caches written before keep working for runs.
- EphysPipelineApp, Artifacts tab: a strip of the whole recording under the plot, as on the Visualize tab. It
  draws the recording's signal as stored, the detected artifacts of the last preview (orange) and the manual
  periods (purple), and a blue box where the plot is. A click on it shows that time in the plot: the detected
  artifact clicked, else the recording around it (2 s, or as wide as the stretch shown). The signal comes from
  the recording's envelope (`<Name>_envelope_recording.dat`, shared with the Visualize tab), built in the
  background while the tab is showing when there is none yet. The strip is a class of its own,
  `EphysTraceOverview`, which the Visualize tab's viewer (`EphysTraceViewer`) now draws its strip with too.
- EphysPipelineApp, Artifacts tab, ICA: **Fit ticked** fits the ICA model of every ticked dataset in one go, under
  one cancelable progress dialog, and keeps each in `<Name>_ica.mat`. A batch of datasets can then be reviewed one
  after another without a fit between them: **ICA components...** reads each model back. A model already kept for
  the settings in force is not fitted again. The status line says how many were fitted, how many were already kept
  and how many datasets still need their components reviewed. `prepareICAInDialog` takes `Heading` and returns
  whether it fitted.
- ICA denoising, an optional setting for every read of the recording, off by default. An independent component
  analysis model is fitted once per recording on a sample of it (segments spread over the recording, high-passed,
  the manual artifact periods left out) and kept in `<Name>_ica.mat`; the components chosen are then taken out of the
  recording as stored, before the local and the common reference (`X_clean = X - X * U_R' * A_R'`), in every read:
  artifact detection, the noise level of the fill, the sorting `.bin`, spike detection, the viewers, and the derived
  signals ticked for it. The choice of components is per dataset and is reviewed by hand by default: it is kept in the manifest's
  new `ica` block (`EphysDataset.ICARemove`, `ICARemoveSource`, `ICAModelKey`), and with `ICA.Selection` `"manual"` a
  dataset whose components were never chosen reads without ICA, and `toBin`, `artifactIntervals`, `detectSpikes` and
  `deriveSignals` stop on it, before the fit and again after it, before they write anything
  (`EphysDataset:ICA:Problems`; the plan row `error: ICA`); `"auto"` applies the suggestion
  rules (breadth with common-average correlation, line ratio, kurtosis, artifact ratio; their defaults are starting
  values, checked on synthetic mixtures only) to datasets never reviewed. The model's key names the model itself (the
  fit's inputs, the channels fitted and the unmixing matrix); a refit that gives another model has another key and
  voids the choice. A voided suggestion is suggested again, but a voided choice made by hand is never replaced by a
  suggestion: the dataset waits, and the writers refuse, until a person chooses again. New: the config section `ICA` (`Enabled`, `Method` `"picard"` or `"rica"`, `NumComponents`,
  `FitHighpassHz`, `FitSegmentSec`, `FitSamples`, `Selection`, `LineHz`, `Suggest_*`) and the ticks `Signals.LFP_ICA`,
  `MUA_ICA` and `SPIKE_ICA`; the Artifacts tab's **ICA denoising, before every step** panel and its **ICA components...**
  window (`ICAComponentsDialog`: the components' measures, weights on the probe, time course and spectrum, the
  recording before and after, **Suggest**, **Fit again**, **Save**) and the Signals tab's ICA row; `icaFit`
  (Picard-O, Ablin, Cardoso & Gramfort 2018, from Picard's MATLAB code, not bundled and found by `usePicard`; or
  MATLAB's `rica`, with a sign refit and an orthonormalizing step of ours; a fit that does not converge is an error),
  `icaProjection`, `icaSuggest`, `usePicard`; `EphysDataset.prepareICA`, `applyICA`, `icaProblems`, `icaRecord`,
  `icaOn`, `icaHash` and `defaultICA`; the `Denoise` option of `readChunkUV` and `readWindowUV` and `deriveSignals`'
  `icaSignals`; `info.ica` and `info.<TYPE>.ica` in the derived signals, `ica` in the `.bin` sidecar, the spikes file
  and the manifest's processing records, and Visualize envelopes named `recording_ica...`. While ICA is on, the pipeline's `configHash` holds `Method`, `NumComponents`,
  `FitHighpassHz`, `FitSegmentSec`, `FitSamples` and the dataset's components and model key (not `Selection`, `LineHz`
  or the `Suggest_*` rules), even when nothing is removed, so outputs made before ICA was turned on read as stale; with
  ICA off the hash is what it was. The artifact cache and the `.bin`'s fingerprint hold the projection while ICA is
  on. Limits: the effect on Kilosort4's whitening is untested, and the published evidence is for the
  LFP (Whitmore & Lin 2016), none found for spike sorting. See
  [ICA denoising](documentation/EphysDataset.md#ica-denoising) and
  [`<Name>_ica.mat`](documentation/file-formats.md#ica-model-name_icamat).
- The apps' startup window says whether a newer version is on GitHub (`ephysUpdateCheck`: GitHub's compare API
  between this commit and `main`, or the `VERSION` release numbers without git). It asks once a MATLAB session, on a
  `backgroundPool` thread, so the startup does not wait; a newer version is also written in the Command Window with
  the `git pull` command for this folder.
- EphysFigGenApp from the command line. Every app has a console, `app.Plots` (`PlotConsole`), and
  `EphysFigGenApp.current()` gives the handle of the app that is open. The figures are a tree of objects, each
  saying what it holds when typed alone: a figure (`p.Figure("unit_card")`, by id, number, or none for the one
  shown), its panels (`.Panel("psth_1")`), the parts drawn in them by their aesthetics role (`.rateFill`, `.axes`,
  `.xlabel`; `.rateFill("Go")` one group) and each part's properties. Assigning a property,
  `p.Figure("unit_card").Panel("psth_1").rateFill.FaceColor = "red"`, remembers it with the figure as a look, for that
  panel; a part named on the figure (`f.xlabel.FontSize = 11`) is that part in every panel; `set(...)` sets
  several as one change, `= []` and `forget()` forget. `Settings` holds a figure's or a panel's settings under the
  config's names (`pn.Settings.options.histStyle = "line"`). One switch, `p.Immediate`, chooses when a change
  reaches the app: on (the default), as it is typed, one undo step each, a look alone drawn again from the result
  the preview holds; off, the changes are kept (`p.Pending`) until `p.apply()` makes them as one undo step, or
  `p.discard()` drops them. Values are checked as they are typed (`PlotAesthetics.typedValue`, the config's
  validation). See [From the command line](documentation/EphysFigGenApp.md#from-the-command-line).
- An aesthetics rule can name a panel: its fifth field, `panel` (`""`, the default: every panel), a figure panel's
  id. `renderFigure` applies such a rule to that panel's components alone, `PlotAesthetics.mergeRules` treats a
  panel as it treats a group, and `PlotAesthetics.rule(role, property, value, Group=, Panel=)` makes one. Configs
  saved before read as every panel; a config saved now writes `panel` in each rule. The aesthetics editor lists a
  panel's rule as *X label (panel psth_1)*; Copy settings copies it with its panel's id, and into a design it goes
  for every panel (a design's rules name none).
- A probe's default local reference, for new datasets. **Save and use for new datasets** in the Local reference
  window keeps the map on the active dataset and, in the config, as the default of its probe
  (`Reference.LocalDefaultProbes` / `LocalDefaultMaps`, one line per probe such as `"17: 1-16; 40: 33-48"`, on the
  probe's channels), and ticks **Give new datasets their probe's default** on the Artifacts tab
  (`Reference.LocalAutoAssign`). With it on, every dataset without a local reference of its own takes its probe's
  default (matched by probe file name), on its own channels (by hardware number when channels were disabled at
  acquisition), and keeps it in its manifest: on Scan, after the probe rules, and when a run starts, after the
  checks (`EphysPipeline.assignLocalReferenceDefaults`; the standalone script too). A dataset's own map is never
  replaced; one that did not record a reference channel of the default is named. The plan and the Artifacts tab check
  such a dataset with the map it would take (`EphysPipeline.localReferenceDefault`). `validate` checks the defaults.
  `configHash` leaves the new fields out, so no output turns stale. New: `EphysDataset.localReferenceText` /
  `parseLocalReferenceText`, `EphysPipeline.localReferenceKey`.
- Local reference: a reference channel per shank, or one for the whole probe, subtracted before the common
  reference. `Reference.Local` (**Local reference first** on the Artifacts tab; `ArtifactConfig.LocalReference`)
  turns it on for the pipeline, and each dataset keeps its own map, `EphysDataset.LocalReferenceMap` (groups of
  `reference` and `channels`) with the probe it was picked on (`LocalReferenceProbe`), in its manifest
  (`local_reference`). Every referenced read subtracts each group's reference channel, as recorded, from the group's
  channels, sample by sample (`applyLocalReference`), then the common reference (CAR or CMR) over the locally
  referenced channels: artifact detection, the noise fill, the sorting
  `.bin`, spike detection, the derived signals that take the reference (`deriveSignals`; their files say `"local"`
  or `"local+car"`, ...) and Visualize's *As the pipeline*. A reference on its own shank is zeros after it, so every
  step leaves it out (`localReferenceZeroed`, a bad channel in force in `excludedChannels`). A run stops before any
  step (plan status `error: local reference`; `prepareReference`, `EphysDataset:LocalReference:Problems`) while a
  shank of the probe has no reference, a reference is excluded or bad, or the map was picked on another probe
  (`localReferenceProblems`). **Local reference...** opens a modal window (`LocalReferenceDialog`) on the active
  dataset's probe: click a site to make it its shank's reference, or click shanks first and then the site; or one
  reference for the whole probe; the sites and shanks colored by their reference, the reference sites as diamonds,
  a table to type a reference (also one off the probe), **Save** or **Save to ticked datasets** (those on the same
  probe). The records say what was subtracted (`referenceInfo().local`, the reference record's `local`, the sorting
  record's `bin_local_reference`), and the manifest viewer, the diagram and its manifest cards show it.
  `configHash` and the artifact cache's fingerprint hold the map only while the local reference is on, so outputs
  made without it do not turn stale. `ProbePicker` gains an `OnClick` hook, `paintGroups`, `outlineBodies`,
  `BodyChannels` and `siteColors`, its selection unchanged without them; `channelLayout` gains `connected`.
- The lab database (CarasLabDB), eleventh part: runs of figures. `EphysAnalysisRunner.run` (the analysis app's Run,
  the pipeline's Analysis step) records each run as one analysis event (`LabCapture.analysisRun`,
  `ephys_analysis/figures`): the files it read as its inputs, from a new read ledger in `DatasetOutputs` (`Reads`,
  `clearReads`; cached reads included, the manifest left out; `readWaveforms` notes the sorted data file), by their ids where the datasets' records name them;
  its reports, run record and figure files under a mapped storage root as its outputs (others in
  `unrecorded_outputs`); a report rewritten at the same place replaces the earlier one (kept in
  `analysis_outputs.json` in this computer's database folder). A session only when the run covers one dataset.
- The lab database (CarasLabDB), tenth part: a second copy of a recording. When a session the Copy tab copied has
  raw files that are byte for byte (SHA-256) the raw files of one recording already in the database, `LabSync`
  records them as copies of that recording's files, in its session (`copy_of_event`, `copied_from`), and the
  folder's session file takes that session (`LabCapture.copyOfSession`, `copy_of_session_from`); no second session
  or recording event is made. A step of the folder sent first finds the session through the recording's record
  here, and waits while its raw files are hashed. Raw files of more than one recording at once hold the record
  with the reason; a recording that shares only some files with another (a settings file) is a new one, the other
  events noted (`raw_files_also_in_events`). A waiting event record steps aside like a waiting files record.
- The lab database (CarasLabDB), ninth part: the copy for the analysis app (`AnalysisCopyDialog`, **File → Copy
  files for the analysis app...**) records each copy of a file a dataset's records name as a file of the step that
  wrote it, copied from it, as the Transfer section's copies are (`LabCapture.transferred`).
- The lab database (CarasLabDB), eighth part: phy curation. A scan (`EphysProject.refresh`) records what phy saved
  in a dataset's recorded sort as one `phy` analysis event (`LabCapture.curation`): the sort's files as recorded
  are its inputs, the files phy changed or added its outputs, each changed one replacing its earlier version; a
  save that changed no bytes is not an event. **Open in phy** notes the launch (`LabCapture.phyOpened`;
  `launchPhy` takes the dataset and returns whether phy started), and the event names who opened phy, or that it
  is not known. The session file keeps both (`phy_opened`, `curations`); a later copy, move or re-sort refers to
  phy's version of a file.
- The lab database (CarasLabDB), seventh part: files that have moved. With the database on, a `DatasetOutputs`
  kind its roots hold nothing of, whose step the manifest records, is looked for in the output folders the database
  names for the dataset's session (`LabLocator.sessionFiles`), by the same rules; `pathSource` is then
  `"database"`, a size other than the registered one warns (`DatasetOutputs:DatabaseSize`), and the analysis run
  record lists those files (`fromDatabase`; `DatasetOutputs.databaseFiles`). Asked once a refresh, 2 s at most.
- The lab database (CarasLabDB), sixth part: finding recordings. **File → Open from database...**
  (`LabLocatorDialog`) searches the database's sessions by subject, project, days and tags and shows where each is
  on this computer and the output folders that hold its present files. The analysis app opens those folders as the
  source (`EphysFigGenApp.openFolders`, the folders mode). The pipeline app makes the folder that holds the
  sessions the project root, scans it and ticks them (`EphysPipelineApp.onOpenFromDatabase`). The dataset browser
  does the same with their output folders (`EphysDatasetBrowser.openFromDatabase`). `LabLocator.sessions` answers from
  the last search while the database does not answer, with its date; `LabLocator.commonFolder`. A step's outputs,
  and their copies by the output transfer, record their place in the dataset's output folder
  (`attributes.dataset_rel`), from which the output folder is found. The fake backend's `artifacts` honors
  `PresentOnly`.
- The lab database (CarasLabDB), fifth part: file movement. The pipeline's output transfer records each copy of a
  step's file as a file of that step (copied from it, checked against its SHA-256), and for a move the source as
  moved to its copy; with the database on a move checks every copy by SHA-256 and removes a source only once its
  copy is noted (`OutputTransfer.CanRemoveFcn`, `sha256Of`, `Uid`). A copy into a file already there records that
  file as replaced. The Clean up tab records each removed file a record names as deleted, or as moved to its new
  place. New `files` records (`LabBundles.files`, `LabBundles.disposition`), sent by `LabSync`; the backend seam
  gains `addArtifact` and `addDisposition` (the fake keeps the disposition rules).
- The lab database (CarasLabDB), fourth part: the manifest viewer's **Database** tab lists a dataset's steps and
  the files they wrote with where each record stands on this computer and the dataset's records in the outbox;
  **Check the database** asks the database whether it has each step and file (present, replaced, moved or deleted,
  last verified), and **Lineage of the file...** shows what a file was made from. The pipeline app's Review tab has
  a **Database** column ("4 sent, 1 to send"; `LabSync.datasetText`). The backend seam gains `eventRows`,
  `verifications`, `dispositions` (newest first) and `lineage`; `LabOutbox.stateOf`.
- The lab database (CarasLabDB), third part: what waits in the outbox is sent (`LabSync`): every 15 s while an
  app is open, one record at a time and 2 s at most per try, not during a pipeline or analysis run; at the end of
  a run (10 s) and of a scheduled copy (a minute); and with **Send now** (Ctrl+R) in the Database window, which
  now lists the outbox with Retry, Hold, Release, Send as me, Discard and Details. A record's session is created
  in its folder's storage root; a subject the database does not have holds the records until the new
  `SubjectAssignDialog` creates it or assigns the session to an existing subject (ranked by `editDistance`; the
  folder is never renamed). Each record names its person; one captured under another login waits for "Send as
  me". Inputs the database does not have yet are sent later; those this computer cannot name are listed, not
  guessed. A failed or canceled step is recorded as a failed event. The lamp counts what waits ("· N to send",
  "· N need you"). The backend seam gains subjects, projects, species, persons, `addSubject`, `addSession`,
  `recordEvent` and `addEventInput` (`LabDBFakeBackend` keeps CarasLabDB's rules). Needs the Text Analytics
  Toolbox (`editDistance`). Tests `test_LabSync`.
- The lab database (CarasLabDB), second part: what the toolbox does is recorded on this computer as it is written,
  in an outbox (`LabOutbox`, under the database folder), for the database. Every writer stores its record with the
  new `EphysDataset.setProcessing`, which adds `event_id`, `created_at`, `started_at`, `performer`,
  `code_version` and `outputs` (each file written, with its size, time, id and SHA-256) to the processing record;
  with the database turned on, the step, the files it read and the files it wrote become a bundle
  (`caraslabdb-bundle/1`, `LabBundles`), and a copied session (`copySessions`) its recording and behavior events.
  Small files are hashed at once, large ones by a separate process (`LabHasher`); a file that changed before it
  was hashed holds its record, with the reason. A sort is stamped with its id when it is launched. The session's
  id is kept in `<Name>_labdb.json` in the dataset folder; the pipeline run record lists the run's `labEvents`.
  `fileSha256` (from `copySessions`) is public. Nothing is sent yet; tests `test_LabCapture`. See
  [documentation/database.md](documentation/database.md).
- The lab database (CarasLabDB), first part: **File → Database...** in the pipeline app, the analysis app and the
  dataset browser, and a **Database** lamp in the status bar of the pipeline app, the analysis app and the manifest
  viewer (off / connected / offline / attention; a click opens the window). The window holds this computer's
  settings (server, database, your own login, the lab time zone), stores the password in the MATLAB vault
  (`setSecret`; never in a file), tests the connection, and maps the lab's storage roots to folders here, with a
  marker file at each root so a wrong mapping is refused; a workstation's data disk can be registered as a root of
  its own. Optional: without the database, or without CarasLabDB and the Database Toolbox, everything works as
  before, and an unreachable server costs one bounded check, then a growing pause before the next try. New
  `LabDB`, `LabDBSettings`, `LabDBSecrets`, `LabRoots`, `LabDBBackend` (`LabDBCarasBackend`, `LabDBFakeBackend`),
  `LabDBPanel`, `LabDBLamp`; tests `test_LabDB`. Recording the work and finding files through the database follow.
  See [documentation/database.md](documentation/database.md).
- Analysis app: an **STRF (TORC / DMR)** panel type. It estimates a unit's spectrotemporal receptive field from
  TORC (Klein, Depireux, Simon & Shamma 2000) or dynamic moving ripple and ripple noise (Escabi & Schreiner 2002)
  stimuli made by stimgen, and draws the STRF (the significant pixels outlined, p < 0.002), its ripple transfer
  function with the best modulation rate and ripple density, or a DMR's conditioned response histogram, with the
  spikes, rate, energy, phase-locking index and SNR in its corner and, for two or more sets (trial groups or bank
  items: a DMR against ripple noise), the similarity, rate and magnitude disparity indices. Which stimulus each
  epoch presented comes from a stimgen presentation log matched to the stimulus line's onsets in order (refused
  unless the counts match and every interval agrees with the log within a tolerance), or from a trial column naming
  the variant played with a log, bank or DMR export. New `rippleStimuli` and `rippleStrf` do the work and can be
  called from scripts; stimgen must be on the path to rebuild the envelopes (without it the layer is skipped with
  the reason). The editor's Analysis and Display sections and the New panel window have its rows; a template and a
  panel picture (`analysis/icons/panels/strf.png`, drawn by hand: `tools/makePanelThumbnails` leaves it alone).
- Dataset browser: a **Cache** menu, and the data a run reads stay in memory. What **Compute** reads for a dataset
  (the spikes file, the sorting, the signals) is kept between runs, so another event, window, trial selection (Hit,
  then Miss), bin or measure reads no file again; the results of each dataset's last 5 settings are kept too, so
  going back to earlier settings computes nothing. The menu turns each part on or off: **Reuse computed results**,
  **Keep results of earlier settings**, **Save computed results in the result file**, **Keep loaded spike data /
  signals in memory**, **Memory for loaded data** (1 to 64 GB; default a quarter of the RAM; the datasets used least
  recently go first), which runs keep what they read (**Compute**, **Raw Data**, scripts' `forEach`), **Compute here
  while the data fit (not on workers)**, **Clear loaded data** and **Forget all computed results**; scripts set the
  same with `B.Caching` (preference `Caching`) and `B.clearLoadedData()`. A new **Scan** keeps the loaded data of
  the datasets whose data files did not change (a tag edit keeps them); another root and closing the window free
  them. New `DatasetCache` (the loaded data, `B.LoadedData`); `DatasetRuns` gains `MaxIds` (the ids kept per
  dataset), `LocalFcn` (datasets computed here with `Workers`) and an id argument to `value` and `message`;
  `epochMatrix` gains `ReleaseFcn` and `LocalFcn`; `DatasetOutputs` gains `cacheBytes`, `clearCache(KINDS)`,
  `adoptCache` and `remember`. With unit-quality limits on, `selectUnits` keeps the units with their quality
  metrics in the dataset's cache too, so they are not read and measured again. A dataset sent to a worker no longer
  drops the data held for it here.
- Analysis app: button icons. The tabs' buttons show an icon left of their name (a plus adds, a bin removes, a
  folder browses, an eye previews, a play arrow runs, a square stops, ...), white on the colored buttons, and each
  section of the Figures tab's editor has an icon in its header. The template row's **Save as...**, **Update**,
  **Remove**, **Import...** and **Export...**, and the **Export preview** under the preview, show the icon alone
  (named in their tooltips), which gives the template list room. The icons are
  `analysis/icons/buttons/<name>.svg`, a white twin of each in `light/`, all drawn by `tools/makeButtonIcons.py`.
  `styleButton` swaps a button's icon to its white twin while the button is colored, and gains the role
  `"attention"` (orange, dark text: the analysis app's **Preview** while the figure is out of date).

- Dataset browser: button icons, in the analysis app's style. **Browse...**, **Scan**, **Tick shown only**,
  **Untick all**, **Downsample...**, **Epochs per group**, the Channels tab's **All**, **Compute** (a sum sign),
  **Raw Data** (a trace), **Trials Only** (a table), **Details...**, the script's **Edit** and **Run now**, and
  **Cancel** show an icon left of their name. The definitions' and the scripts' **+** and **−** are a list with a
  blue plus or a red minus. The Event tab's **Epoch Diagram**, sequence **Edit...** and the filter's **?** (now a
  circled question mark), and the sequence editor's buttons, have icons in both apps (`AlignControls`).
  `buttonIcon` moves from the analysis app's `private/` to `analysis/buttonIcon.m` so every window can use it.

- Dataset variables in figure labels. A figure's title, a panel's title, X and Y axis labels and text note, and a
  layer's name may name a dataset variable in braces, `"Depth {probeDepth} µm"`, which prints the value recorded on
  the figure's dataset (*Depth 1200 µm*; a figure across sessions, the merged sessions' values, *1200, 1400*). A
  dataset without the variable leaves the name as typed; one named as a built-in variable (`Depth`) is
  `{var_Depth}`. In the analysis app the **{x}** button's menu lists the variables in use on the scanned datasets
  under **Dataset variables**, each with its label, units and value on the preview, as does **Help → Label
  variables**; **Validate** takes them as known names, and editing a value (**Variables...**) redraws the preview.
  `figureLabelVariables` gains `Variables=` (the datasets' sets, listed as rows of Topic `"Dataset variables"`) and
  fills them from `F.variables` or a merged figure's `F.sessions`; `EphysAnalysisConfig.validate` gains
  `DatasetVariables=`.
- Analysis app, Export tab: a **{x}** button at the right of the figure **Folder** and **File names**, and of the
  report's **Title** and **Folder**, as the Figures tab's labels have. Its menu lists the tokens that field takes,
  each with what it is and its value now: the active dataset's, and for a file name, the values a run would fill
  for the figure in the editor and the observation picked. The one picked is added where the pattern takes it: in
  a file name after a `_`; in a folder `{Name}` and `{Date}` as a subfolder at the end, and `{OutputFolder}`,
  `{OutputRoot}` or `{Root}` at the start, in place of the one there or of a full path; in the title after a
  space. New public `figureFileTokens(kind)` lists the tokens of a `"file"` or `"folder"` pattern, or of the
  report's `"title"` (`Name`, `Meaning`, `Example`, `Path`); `figureFileName` takes its tokens from it.
- Color limits that follow the data. A panel's **Color limits** (`options.cLim`: a PSTH heat map, heat map, probe map,
  unit correlation, spectrogram, coherogram, phase coherence over time) takes text whose two ends, low then high, are
  each a number, `min` or `max` (the smallest or largest finite value the panel draws), a percentage of either
  (`80%max`) or its negative (`-max`): `"0 max"`, `"min 0.5"`, `"min 80%max"`, `"-max max"`. Ends that do not come
  out ascending draw the automatic scale. A unit correlation's min and max leave the diagonal out. The config keeps
  the text tidied (`coerceStruct`; text of two numbers is `[lo hi]`) and `validate` names a bad end. `renderHeatmap`,
  `renderProbeMap` and `renderCorrMap` take the same text in `Style.CLim`. New public `colorLimits(spec, values,
  auto)` resolves a spec on any image's values; `colorLimits(spec)` checks and tidies one.
- Analysis app: a **Probe...** button beside each Channels row of the Figures tab's editor (Observations' **On
  channels** and **Signal channels**, a fixed layer's, Probe layout's **Channels**) opens a window that draws the
  active dataset's probe, as the dataset browser's Channels tab does: a click on a site picks or drops its channel, a
  click on a shank the shank, with the Shanks and Channels fields yoked to it, **All**, a count of the sites kept and
  the picks this probe lacks. **OK** writes the rows and the figure as one named undo step; Cancel changes nothing. A
  signal's channels have no shank filter, so there a click on a shank picks all its channels. AUX, which has no
  probe, keeps its button grayed out. New `ProbePickDialog` (the window) and `ProbePicker`'s `ShankPick "channels"`
  (a shank click toggles its sites' channels); new public `parseNumbers` and `numbersText`, the dataset browser's
  list reading and writing, now shared (`numbersText` writes each run of 3 or more as `a:b`: *1:16 33:48*, *1:4 7*);
  the editor's shank and channel rows show their lists so.
- Analysis app: a **Phase coherence (ITPC)** panel type (`itpc`): the inter-trial phase coherence of a signal over the
  epochs, how alike each frequency's phase is from trial to trial (0 random, 1 the same phase in every trial). By
  frequency, a trace per channel and trial group with the jackknife band and a dashed line at the level random phases
  stay under at 1 − `errP` (simulated for the trial count and tapers, so the small-sample bias is accounted for); with
  **Over time** (`overTime`) a time/frequency coherogram of the first channel on the figure's time axis, one trial
  group or a stack of them. It takes the spectral panels' multitaper rows (tapers, `fpass`, `detrend`, `err` / `errP`,
  `movingwin`), a log **Frequency axis**, stacks, `yLimMode`, `cLim`, the band's look and the panel's filter; the New
  panel window offers **Frequency (Hz)**, **View** (by frequency or a time/frequency coherogram) and **Moving window
  (s)**. New public `phaseCoherence(D, TB, S)` computes it (each taper's ITPC, averaged over the tapers; Slepian
  tapers from the Signal Processing Toolbox's `dpss`): it needs no Chronux. `chronuxSettings` takes `analysis "itpc"`;
  a template `"itpc"`; `validate` warns of a second layer and of a moving window longer than the panel's window.
- Spectrograms: a logarithmic frequency axis. A spectrogram panel's `freqScale` (`"linear"`, the default, or `"log"`;
  **Frequency axis** in the figure editor's Axes section) spreads out the low frequencies: each frequency bin takes its
  share of a log axis, ticks at 2, 5, 10, 20, 50 ... Hz, the 0 Hz bin left out, a stack's rows too, the data tips
  naming each row's frequency. It is the drawing's alone (`figureDataSpec`): changing it computes nothing again.
  MATLAB spreads an image's rows evenly over a log axis, so the map is drawn on rows evenly spaced in log10 Hz (each
  bin repeated, nothing interpolated) and the axis labeled in Hz: new private `logFrequencyRows` and
  `logFrequencyTicks`. Scripts: `chronuxSettings`' `display.freqScale`, which `renderChronux` draws. `validate`
  refuses another value.
- Analysis app: **Downsample...** on the Data tab sets a lower rate for each signal (LFP, MUA, SPIKE, AUX) that every
  figure reads it at: faster previews and runs, lighter figure files. The signal is low-pass filtered first, so nothing
  above the new Nyquist frequency folds back into it (`resampleSignal`: zero phase, flat to 0.38 × the new rate, what
  could alias at least 60 dB down). The window is the dataset browser's (`DownsampleDialog`, with new `UsedBy`,
  `ScriptName` and `UnusedNote` options), showing the active dataset's rates on file and the signals the figures read;
  the Signals row says the rates and the active dataset's line each extract's rate. Config: `Source.Downsample` (a field
  per signal, `[]` = the rate on file); `figureFor` gives each signal layer its rate (`downsample`), which
  `figureSignalLayer` and `figureChronuxLayer` read, so a cached preview at another rate computes again. New
  `selectChannels` option `Rate` and `DatasetOutputs.resampled` (each resampled column kept with `CacheData`); a
  layer's `R.fsFile` is the rate on file. `validate` refuses a bad rate and warns when a spectral panel's `fpass` runs
  past the band a downsampled signal keeps; the preview script reads a channel figure's signal at its rate.
- Analysis app: filtered signals. **Filter...** on the Data tab filters a signal (LFP, MUA, SPIKE, AUX) for every
  figure, and **Filter...** in the figure editor's Analysis section filters a continuous, heat map, spectrum,
  spectrogram or coherence panel's signal layers, after the signal's own. Each channel's whole recording is filtered
  before it is cut into epochs, at the rate it is read at (after **Downsample...**). The window (new `FilterDialog`)
  starts from the EEG bands (delta, theta, alpha, beta, low and high gamma), sharp-wave ripples, the 60 and 50 Hz
  line-noise notches or your saved filters (Save under a name, Delete), and sets the type (band-pass, band-stop,
  low-pass, high-pass), cutoffs, design (Butterworth, Chebyshev I and II, elliptic, FIR) with its order, ripple and
  attenuation, and phase: zero-phase (acausal: an IIR filter forward and back, an FIR with its delay taken out) or
  causal. It draws the gain as applied over a log frequency axis and the impulse response (symmetric when acausal),
  and says a causal filter's delay. New `SignalFilter` (pipeline): the filter's settings, `presets`, your saved
  filters (`save`, `saved`, `remove`, kept with the apps' preferences), `design`, `apply` (column by column, IIR as
  second-order sections, FIR by FFT, NaN runs bridged), `response`, `impulse` and `delay`. Config:
  `Source.SignalFilter` (a filter per signal) and `options.filter` on those five panel types, a shared option
  (Apply to all panels copies it); `figureFor` gives each signal layer its `filters`, which `figureSignalLayer` and
  `figureChronuxLayer` read through, and a layer's result keeps them (`R.filters`). New `selectChannels` option
  `Filter` and `DatasetOutputs.prepared` (each filtered column kept with `CacheData`, the last 6 filter chains). A
  filter that cannot run at a layer's rate skips it with the reason (`SignalFilter:Unusable`); `validate` refuses
  bad settings and, with `Source.Downsample` set, a cutoff at or above its Nyquist frequency (a warning past the band
  the anti-aliasing filter keeps). The preview script reads a channel figure's signal through
  `Source.SignalFilter`. `figureSignals` (the signals the figures read) is shared by the Downsample and Filter
  dialogs.
- Analysis app: special characters in a figure's text. A figure's title, a panel's title, X and Y axis labels and text
  note (drawn as typed), a layer's name (the legend) and a trial measure's label print TeX character names as the
  characters they name: *Amplitude (\muV)* draws *Amplitude (µV)*, `\pm` ±, `\Delta` Δ, `^\circ` °, any of MATLAB's
  TeX characters. The text stays drawn as typed, so an `_` or `^` (in it, or in a label variable's value) stays as it
  is; the config keeps what was typed. The report's figure headings and captions print the title the same way. New
  private `figureLabelSymbols`, called by `figureLabelFill` (before the label variables are filled in) and
  `trialMeasureLabel`; the fields' tooltips and **Help → Label variables** say so.
- Event references and sequence steps: **Stitch gaps (s)** and **Refractory** (`stitchGapSec`, `refractorySec`; 0 =
  off) clean a digital line before anything else reads it. Stitching joins intervals at most the gap apart into one
  (first onset to last offset: a sensor's dropouts in one visit); the refractory period drops an interval that starts
  sooner than that after the interval before ends, so a brief re-entry is not a new event and the interval before
  keeps its offset. Stitching first, both before the length filter, over the whole recording in trial scope too. The
  event reference controls (Alignment tab, figure editor, trial measures, dataset browser) have the two fields and the
  *Event sequence* window two columns for each step; stop events take them from the config. A figure's events layers
  (event-trace rows, marks, spans, trains) take the alignment's settings for their line unless they set their own.
  New private `cleanIntervals`, `lineCleaner`, `lineCleanupFrom`; `lineIntervals` is `followSequence`'s, now shared.
- Pipeline app, Review tab: **Plot in new figure**, under the units table, draws the selected units (Ctrl+click or
  Shift+click for more; else the focused one) each on every channel of its shank, side by side in a new figure, with
  the shank plot's Spikes, count, Mean and band. The shank plot and the figure share `drawUnitOnShank`.
- Dataset browser: **Downsample...**, beside the **Data** boxes, opens a window that sets a rate for each signal (LFP,
  MUA, SPIKE, AUX; blank keeps the rate on file), showing each one's rate on file and the band that passes unchanged.
  **Compute** and **Raw Data** bring the signal to its rate first, anti-aliased. Settings: `signal.downsample` (a field
  per signal), in a signal's cache identity only when set, so a new MUA rate keeps the cached LFP parts.
  `sessionData`'s `signalFsFile` is the rate on file. New `resampleSignal` (the body of `mTRFExport.resample`, now
  keeping single and working a block of columns at a time).
- `S_EphysDatasetBrowserToNeuroGLM.m`: `opts.events` names the events given a kernel (every line edge and `response_time`
  by default), and `opts.auxParts` the AUX columns used as covariates (`magnitude`, `axes`, `slow`).
- `S_EphysDatasetBrowserToNeuroGLM.m`: `opts.minTrials` (20) passes over a dataset with fewer trials fitted, and
  `opts.minSpikes` (100) a unit with fewer spikes in them; each dataset prints where its trials went. The trials tile
  the session by default (`opts.window = [-0.5 Inf]`), so events between trials, such as `Trough_on`, have kernels.
  `sessionDataNeuroGLM`'s `info.nDroppedSignal` counts the trials the signal does not cover.
- `S_EphysDatasetBrowserToNeuroGLM.m` draws the three figures its header and the documentation describe, which it did not:
  one unit's kernels as gains with their standard error, four held-out trials (the spikes and the model's rate under
  one 100 ms boxcar, the lines' onsets marked) and the held-out PSTH per trial group. `opts.plots` turns them off. The
  unit is the first dataset's with the most spikes, and the trials are evenly spaced through the held-out block.
- neuroGLM connector, three things the paper does and the script did not. **Boxcar covariates**:
  `NeuroGLMExport.designSpec`'s `Boxcars=` gives an interval variable a kernel on its boxcar, 1 while the line is on, as
  the paper's motion stimulus; `NeuroGLMExport.experiment`'s `Intervals=` cuts periods into the trials, and
  `sessionDataNeuroGLM` registers every line's pulses as `<line>_box` (`info.lines.box`). In the script, `opts.boxcars`
  (the browser's event line by default), whose kernel `opts.groupKernels` now splits by trial group in place of the
  line's onset. **A kernel length per event**: `KernelMsOf=` and `AcausalMsOf=`, structs by kernel name
  (`opts.kernelMsOf`, `opts.acausalMsOf`, both empty until set), the raised cosines keeping their width. **1-ms bins**:
  `opts.binMs = 1` in the script (it was 5), at several times the fitting time and memory.
- `NeuroGLMExport.lockedEvents`: the pairs of events a fixed time apart on nearly every trial (a line's onset and
  offset when its pulse has one length), whose kernels cannot be told apart where they overlap, as the paper and
  neuroGLM's documentation warn. The script prints them per dataset and keeps them in `glm{k}.lockedEvents`.
- `NeuroGLMExport.fit`: `F.converged` (false when `glmfit` stopped at its iteration limit or `fminunc`'s exit flag was
  not positive). A unit's line in the script says so, and says when the ridge the evidence picked is at an end of its
  grid. `NeuroGLMExport.designSpec`: `dspec.covariates`, a table naming each covariate's variable, kind, split and
  level. `S_EphysDatasetBrowserToNeuroGLM.m`: `opts.historyBases`, and the manifest notes the units not converged and the
  locked pairs.

### Changed

- Analysis exports: the figure files go where the report goes. `Export.Folder` defaults to `{OutputRoot}\analysis`,
  the report's folder (`Report.Folder`), instead of `{OutputFolder}\analysis` in each dataset's output folder, so a
  run's figure files and its report are together; the file names' `{Name}` keeps the datasets' files apart. A saved
  config keeps the folder it holds: set the Export tab's **Folder** to `{OutputRoot}\analysis` to move its files.
- `S_ExampleChronuxSpikes.m` takes its baseline by the analysis app's rule: `chronuxNormalize`, now public, over the
  moving windows that lie wholly inside `baselineSec` (it took every window centered there, so one reaching past the
  baseline's end, even past the event, counted). `chronuxSettings` checks the baseline before any dataset is loaded.
  The default `baselineSec` is `[-1.1 -0.25]`, the same 8 windows as `[-1 -0.5]` took before; under the new rule,
  `[-1 -0.5]` holds one window.
- `NeuroGLMExport.designSpec`: `HistoryMs` is the spike-history (and coupling) filter's reach, as documented: the
  filter covers the lags from one bin to `HistoryMs` after a spike at any bin size. It was the peak of the last raised
  cosine, with the filter running 3 to 4 times as long (200 ms gave 653 ms; the script's 500 ms gave 2 s), and at bins
  other than 1 ms the cosines were stretched by the bin size and the last ones cut short (neuroGLM's
  `makeNonlinearRaisedCos` lays its lattice out in bins but reads its end points as ms; it is now called with the end
  points in bins). Fits with a history or coupling filter change, since the filter is shorter:
  `opts.historyMs = 2000` in the script brings back about the old span. With too few lags for `HistoryBases` raised
  cosines, fewer are used (`NeuroGLMExport:HistoryBases`).
- `NeuroGLMExport.fit`: `F.kernelSE` is the standard error of the kernel itself, `sqrt(diag(B * C * B'))` from the
  weights' full covariance, in place of the weights' variances combined without their covariances (neuroGLM's
  tutorial); NaN, not 0, at the lags of a basis function left out as a constant column. With `Method="matRegress"` the
  evidence and the standard errors use the objective and Hessian evaluated at the weights returned.
- `S_EphysDatasetBrowserToNeuroGLM.m`: the AUX covariate's columns are named in `glm{k}.expt.param.channels` (it listed the
  AUX channels, not the columns made from them).
- `sessionDataNeuroGLM`: `response_time` comes from the digital lines alone, the first `ResponseLine` `ResponseEdge`
  after each `ResponseAfter` onset (before the next trial's onset), on every trial whatever its response word;
  `ResponseLatency` and the trial-offset fallback on Miss and CR trials are gone. `S_EphysDatasetBrowserToNeuroGLM.m` uses
  the first Platform offset after the RespWindow onset (`opts.responseLine`, `opts.responseEdge`, `opts.responseAfter`).
- Analysis app, Figures tab: the settings editor is regrouped by what each section writes, in sixteen sections under the
  three supersections (17 before). FIGURE (the whole figure): **Observations**, **Alignment** (the event reference, the
  epoch window and the trial selection, one section with a sub-heading each and its **Use default** box at the right),
  **Layout** (**New panel...**, the **Page**, and the **App preferences (not saved in the config)** Units and Snap, which
  were mixed in with the figure's rows), **First-spike latency**, **Sessions** and **Probe layout**. PANEL (the selected
  panel or panels): **Panel** (its type, title, and now its Position, Size and the Set corners, Remove panel, Bring
  forward and Send back buttons, which were in the figure's Panels section), **Panel alignment**, **Layers**,
  **Analysis**, **Display**, **Axes**, **Waveform** and **Annotations** (the text note and the overlays, one section
  with two sub-headings). LOOK (every panel's look): **Style** and **Design and looks**. The one long **Options** section
  is gone: its rows are split by what an edit costs, **Analysis** (an edit computes the figure again), **Display** (it
  only redraws) and **Axes** (what sets an axis: labels, sides, what shows, box, scales, limits, color scale); Analysis
  and Display are titled with the panel's type (*Analysis - PSTH*).
- Analysis app, Figures tab: **Pages** (Observations) is one drop-down, *One per observation*, *Across datasets* or
  *On the probe*, in place of the two check boxes *Across datasets* (Sessions) and *On the probe* (Probe layout), which
  excluded each other; the Sessions and Probe layout sections show only for their choice. **Apply to all panels** is
  three buttons, one in the header of Analysis, Display and Axes (each copies only its own rows, to the panels that
  have them; Axes copies the axis sides and the limits), in place of the one in Options. The first-spike latency's
  method is set in one place, the figure's First-spike latency section, which names the panels that read it, each a
  link to the section that draws its marks, box plot and onset line (the panels' rows say the method is the figure's).
- Analysis app, Figures tab: the editor's sections can be cut into groups by **sub-headings** (`formSubheading`): a bold
  gray title over the rows under it, with a control slot at its right and, for an *Advanced* group, a "▸" / "▾" button
  that folds the rows away (hidden, so Tab skips them). A sub-heading is hidden while every row under it is. The
  *Advanced* groups, folded at the start, are the response test (Observations), the auROC rows and the Chronux tapers
  (Analysis) and the response onset (First-spike latency); a search for a row in one opens it. Folded groups are
  remembered (preference `FigureSubheadingsCollapsed`). The search lists a sub-heading like a section header (a folded
  one also answers to "advanced") and a row's path names it (*Figure > Observations > Response test > Windows (s)*).
  Section header colors say the scope, blue FIGURE, green PANEL, violet LOOK, a shade per section, from one table at the
  top of `buildFiguresTab`, instead of 17 hues. **Design and looks** holds the design list, **Save look as design...**,
  **Edit aesthetics...**, the remembered looks with **Forget**, and a line saying where a part's look comes from (the
  panel's own rows, this figure's looks, your looks for the panel type, the design).
- Analysis app, Figures tab: the section keys follow the new order: **Ctrl+1** Observations, **2** Alignment,
  **3** Layout, **4** Panel, **5** Panel alignment, **6** Layers, **7** Analysis, **8** Display, **9** Axes and
  **Ctrl+0** Annotations; First-spike latency, Sessions, Probe layout, Waveform, Style and Design and looks have no key
  (the search finds them). **Alt+1** to **Alt+3** still open the supersections. The keys window (the **?** button) lists
  them.
- Analysis app, Figures tab: rows are relabeled so that one concept has one label, the same in the editor, the New panel
  window, the Trial measure and latency windows, the search, the hidden-row reasons and the Undo names: **Page size**;
  **On channels** (a unit filter's recording channels) and **Signal channels** (an extract's columns); the response
  test's **Windows (s)**, **Parameter** and **Correction, alpha**; **Trial measure** and **Trial measure (x)**; **Bin
  width (ms)**, **Smooth SD (ms)**, **Baseline span (s)**, **Trial group drawn**, **Color by** (a probe map's),
  **Power scale**, **Frequency (Hz)**, **Sampling (Hz)** (a spike layer's), **Draw as** and **Trace**, **Single trials**,
  **First-spike marks** and **Latency box plot**, **Tick color** and **Row bands**, **Row line** and **Row line
  style**, **Also show**, **Axes box**, **Stacking** and **Shape** (an overlay's), **One page per** (Sessions),
  and the Waveform section's **Waveform**, **Time span (ms)**, **Amplitude range**, **Inset size** or **Glyph size**
  (by role) and **Labels**. The Copy settings tree names the same settings the same way, and its part *Appearance* is
  now *Style*, as the section is.
- `EphysAnalysisConfig.adoptPanelOptions(fig, id, Fields=names)` copies only the named options (and `"xSide"` /
  `"ySide"`); left out it copies as before.
- Analysis app, Figures tab: Arrange places panels without drawing the preview again. A release, an arrow nudge or
  **Set corners** lays out only the panels that moved (a flush neighbor keeps its place unless the edge they share
  moved) and never redraws while Arrange is on. When a move changes which panels touch, or which is top-left, the
  panels move but the time-stack labels and ticks stay as drawn: the badge says **Out of date** and the status bar
  "... Laid out; the labels follow when Arrange is off." Arrange off no longer always redraws with Auto on: a
  preview Arrange left out of date is drawn again a moment after the toggle, as after any edit, only when Auto's
  slider and limit allow it (else it stays out of date, the status bar saying why; Preview, Ctrl+P, draws it).
  `renderFigure` gains `PlaceMoved` and `RectsOnly`, and the private `figureLayout` `Moved=` and `Reset=`.
- Analysis app, Figures tab: after a press on a box that was not selected, the box and its Position and Size fields
  change at once and the rest of the editor shows the panel about 0.4 s after the release (at once when the editor
  is read or the next press comes). During a drag the Position and Size fields update on the first step and then
  about four times a second; the readout by the box is live and the fields are exact at release. Switching Arrange
  on again is quick, since its boxes are kept, hidden, while it is off; the first Arrange on of a session is quick
  too (the boxes' classes are loaded in the idle moment after the window shows), and its smart guides are made
  with the overlay, not by the first drag. The cannot-draw signs' hover tips are hidden while Arrange is on and
  return when it is off.
- Analysis app, Figures tab: selecting a panel (Ctrl+click or Shift+click in the preview, Ctrl+] and Ctrl+[) fills
  only that panel's rows of the editor, and the editor's rows keep their places (a select changes row heights, not
  rows); a select never redraws the preview. `panelTypes` and `defaults` are built once, and `normalizeFigures`
  reuses the figures that did not change. On a 12-panel figure a panel select went from 1.7-3.5 s to under 0.5 s,
  an Arrange press from 2.5 s to 0.1 s, a release from 6.5-16.7 s to 0.5-0.8 s with no busy card, an arrow nudge
  from 6.3 s to 0.4 s, and Arrange on or off from 3-5 s to 0.2-0.4 s.
- Analysis app: the Figures tab's **Auto** box is a slider, 0 (off) to 1 (every edit redraws, however slow), from
  which an edit redraws the preview while that is predicted to take under 2 s x T / (1 - T) (the default 0.5: 2 s,
  the old limit; the tooltip and the status bar say the limit). The prediction comes from the figure's last preview,
  timed in two parts: an edit of the looks (colors, fonts, labels, places), whose data the runner reuses, counts the
  drawing alone, an edit of the data the compute too; so a slow-to-compute figure still redraws an edit of its looks.
  Ctrl+T turns Auto off and on again where it was. The preference `FigureAutoRedraw` (0-1) replaces
  `FigureAutoPreview`; the app's `FigureAutoPreviewSeconds` and `AutoPreviewSeconds` are gone (`AutoRedrawScale`,
  `AutoRedrawDefault`). `figureDataSpec` (what a figure's compute depends on) is public.
- Figures: a layer has `measure` and `xMeasure` (each a `TrialMeasure`, `defaults("TrialMeasure")`): what a `trials`
  layer reads per trial, and a trial scatter's x. `EphysAnalysisConfig.FigureSources` gains `"trials"`, and
  `sourceCategories` the `trial` category (source `trials`, not aligned). A trial panel may hold a `selection` of its
  own although it is not aligned. `eventRefLabel` takes `Detail=true` (which "last" / "nth" and the shifts, as
  `eventLatency` names an event).
- Figures: the error is each panel's own. A PSTH's, firing rate panel's and tuning curve's error is its own
  `options.errorType` (`"off"` | `"sem"` | `"std"` | `"ci95"`, `EphysAnalysisConfig.PanelErrorTypes`) with
  `options.errorResamples` (a continuous panel takes `errorResamples` beside its `errorType`), and the bands' look is the
  `options.band` (`faceColor`, `faceAlpha`, `edgeColor`, `edgeStyle`, `edgeWidth`; `defaults("ErrorBand")`) of each
  PSTH, continuous, spectrum, coherence, unit waveforms and probe map panel. `Style.ShowSEM`, `ErrorType`,
  `ErrorResamples` and the `ErrorFace*` / `ErrorEdge*` fields are gone (`EphysAnalysisConfig.ErrorTypes` too).
  In the analysis app the PSTH options (and the continuous, rate and tuning options) hold **Error** with its
  resamples, and the panels that draw bands **Band fill** and **Band edge**; Appearance no longer has **Show: Error**,
  **Error**, **Band fill** or **Band edge**. `renderWaveforms`, `renderProbeMap`, `renderChronux` and
  `renderPopulation` take `Band=` (and `renderPopulation` `ShowError=`); `errorPatch` takes the band's look. A
  version-1 plot's style error goes to its figure's panels.
- Figures: free panel placement. Figures place their panels freely on the page instead of on a grid (config). A panel has `rect`, `[x y width height]` in 0-1 of the page from its bottom-left corner, in place of
  `row`, `col`, `rowSpan`, `colSpan`, `size`, `align` and `valign`; a figure has `layout` (`boxesMean` `"plot"` |
  `"outer"`: a rect is the panel's plot area or encloses its labels; `padding`, 0.15 cm) in place of `grid`.
  The `"rasterPsth"` template is the raster on the page's top half flush over the PSTH on its bottom half; a panel
  type's template is one panel over the whole page; `"blank"` has no panels. Validate checks each rect (4 finite
  numbers inside the page, a positive width and height), `layout.boxesMean` and `layout.padding`, and warns when
  two rects overlap by more than `RectTol` (the later panel is drawn on top). Automatic figure ids name the panel
  types in reading order (`panelOrder`). `layout.boxesMean` and `layout.padding` are settings Apply to figures and
  Copy figure settings give other figures (the panels' rects are not); Copy figure settings has *Panels*
  (`arrangement.panels`) and *Boxes mean and padding* (`arrangement.layout`). A version-1 config's plots migrate
  to panels stacked flush over the page. Grid-shaped configs and templates are not read: `grid` and the panels'
  cell fields are unknown fields (load warnings) and the panels all fill the page; a figure template whose
  figure has a `grid` is not read (`FigureTemplate:Bad`, named in the template list's Problem).
- Figures: free panel placement, the legend. `Style.LegendLocation` is `"auto"` (the figure's legend panel, else floating in free space, else inside the first
  panel), `"inside"` or `"none"`; `"north"`, `"south"`, `"east"` and `"west"` are gone (a legend never shrinks a
  plot area).
- Figures: free panel placement, the layout engine. Figures are laid out at their panels' rects. Each panel sits at
  its rect on the page (inside a 6 px margin; the title band at the top is kept clear); with `layout.boxesMean`
  `"plot"` its plot area moves in only as far as its labels need to stay `layout.padding` clear of the neighbors'
  labels and the page's edge, the shortfall between two panels split by their labels' room, and plot edges that
  line up stay lined up; with `"outer"` the rect holds the panel with its labels. Panels put flush stay flush.
  Time stacks are read from the rects: a time panel drops its x tick labels only where time panels with the same
  limits touch it, so two panels with a gap between them both keep theirs. The legend never shrinks a plot area:
  in the figure's legend panel, at its natural size and aligned in it (`orientation` `"auto"`: horizontal in a
  wide panel; `columns` 0: as many as fit), else floating, centered in the page's largest free space when it fits
  there, else inside the first panel; a legend panel with nothing to hold says why in light gray in a preview,
  nothing in an export. `renderFigure` with `Reuse` lays an edit of the panels' rects or the figure's `layout` out
  again on what is drawn (`how` `"inplace"`, nothing drawn), unless it changes which panels touch which or the
  top-left panel. The canvas keeps where everything went (appdata `FigureLayoutResult`: page, area, each panel's
  rect and plot area in px, how far each side moved in, the panels' neighbors, the legend's box). A figure's export
  page is the Export section's `FigureSizeCm` as it is (no longer 3.5 cm taller per grid row); a probe figure's page
  is 1.5 cm per level of panels (their rects' distinct top edges) per row of tiles, and each tile's panels sit at
  their rects in it. The title of a figure of the user's own names the observation on the top-left panel in reading
  order (`panelOrder`).
- Figures: free panel placement, the Figures tab. The Panels section places the selected panel by its rect.
  It shows the panel's place (*psth_1 (PSTH): 10.2 x 6.0 cm at 0, 0*), **Position** and **Size** fields in the
  **Units** picked (normalized, %, cm, in or px at the Export dpi; a preference), a value typed being one undo step
  named after its field (*Undo Panel x*) and kept on the page; **Boxes mean** and **Padding** (the figure's
  `layout`); **Snap** and its step (preferences, for Arrange); **Remove panel** (the others keep
  their places), **Bring forward** and **Send back** (the drawing order, *Undo Reorder panel*). **New panel...**
  places a panel in the largest empty space of the page or below, above, right or left of the selected panel,
  which it halves (the first panel fills the page); a saved figure is placed the same way as one block, its page
  mapped onto the place. The New panel window offers the *Legend* panel type (Orientation, Columns; one per
  figure, a second refused) and the editor its Options rows. Ctrl+Alt+arrows step to the panel above, below, left
  or right by the rects. The preview's template row has an **Arrange** button, and the Panels section **Set
  corners** (below). The Appearance section's legend place is *Auto*, *Inside* or
  *None*. Preferences `FigureRectUnits`, `FigureSnap` and `FigureSnapStep`.
- `EphysAnalysisApp` is renamed `EphysFigGenApp` (class folder `analysis/@EphysFigGenApp`, `test_EphysFigGenApp`,
  `documentation/EphysFigGenApp.md`, the wiki's `API-EphysFigGenApp` page). Its preferences group is
  `EphysFigGenApp`, so preferences saved under the old name (window position, recent configs, hidden tabs, ...)
  are not read.
- Analysis app: closing asks Save / Discard / Cancel at once (the config the app holds is checked first; only a
  clean one is also read from the controls), and once answered the window disappears before the preferences are
  saved and its contents deleted. A second close request while one is under way is ignored.
- Pipeline app: the Run tab's **Steps** panel scrolls when the window is too short to show the whole checklist.
- `tools\Run-Tests.ps1` runs MATLAB on a Windows desktop of its own that is never shown, so the apps and figures
  the tests open no longer come over your windows or take the focus; `-Visible` runs it on your desktop, as before. `-TimeoutMin` is 45 by default (was 120).
- A dialog left waiting for a person during a test run is reported, not waited out to the timeout: `run_all_tests`
  gained `DialogWatch` (seconds; a timer that sees `uiwait` with a modal window open, or one of MATLAB's own
  dialogs, on the stack and prints a `[needs you]` line), and `Run-Tests.ps1` also finds the run's native dialog
  windows. It then prints an **ACTION NEEDED** block (the dialog, the code that asked, the test line, the command
  to rerun it), stops the run and exits 3. Under `-batch`, MATLAB refuses its own blocking dialogs and the test
  fails, which prints the block too. `-Interactive` (with `-DialogSec`, default 30) runs on your desktop under `-r`,
  where such a dialog waits for your answer.
- Analysis app: figures saved as panel types. **Save as panel type...** under the Figures tab's figure list keeps
  the figure shown as a figure template marked `"panel": true` (`FigureTemplate.fromFigure(..., Panel=true)`; the
  template window's **Save as...** has the same box). The New panel window lists these under *Saved figures*, after
  the built-in *Raster over PSTH* (`FigureTemplate.panelTypes`, `panelFigure`): one picked places all its panels as
  one block in the free space or beside the selected panel, keeping their arrangement (a raster flush over its PSTH
  stays flush), with the figure's or its own alignment (`EphysAnalysisConfig.placeBlock`; `onNewPanel(Set=, Alignment=)`). The panels are copied, as a template is.
- Analysis app: the **Add Raster + PSTH** button is gone from the Figures tab; **Add** (now full width) and the
  empty preview's **Add figure** open the New panel window, where *Raster over PSTH* is a saved figure.
  `onAddFigure("rasterPsth")` and `cfg.addFigure("rasterPsth")` are unchanged.

- `toBin`'s own artifact detection (`Blank=true`, or `ArtifactConfig.Enabled` without `ArtifactIntervals`) is
  `artifactIntervals`' recording-wide detection, found before the first chunk is written and with the bounds moved by
  hand applied, so a `.bin` erases the periods the Signals and Spikes steps erase whatever `Files`, `ChannelOrder` and
  the write filter are (the detection reads through `ArtifactConfig`'s own filter). The chunk-local detection and the
  `EphysDataset:toBin:AdjustmentsIgnored` warning are gone; `info.autoArtifact.nIntervals` counts the recording's
  periods. `[iv, detected] = ds.artifactIntervals(...)` also returns the detection's channel counts and RMS window.
- `artifactIntervals` and `analyzeArtifacts` take `CommonModeUnreferenced` / `CommonModeThreshold` from the dataset's
  `ArtifactConfig` when they are not passed, so a direct call (and the Artifacts tab's preview) detects as the pipeline.
- A standalone pipeline script (`EphysPipelineScript.standalone`) keeps or writes again the Signals, Spikes and Export
  outputs by the runner's rule (`Overwrite`, `OverwriteStale`) and records the same options hash, so a script run and
  a pipeline run judge each other's files. The new statics `EphysPipeline.configHash(c, step, d)` and
  `EphysPipeline.outputDecision(c, step, d, overwrite, overwriteStale)` are `stepHash` and `existingOutput` from a
  config or a struct of its sections. `pipeline_configs/H64LP_4x16.json` no longer overrides `Sorting.SkipExisting`.
- The manifest viewer has a **Dropped intervals** row, the flow chart's behavior card names them, and the Trials tab
  draws an interval dropped from the middle (`DropIntervals`) as *dropped* instead of *unpaired*.
- Analysis: the `"shuffle"` auROC cutoff is worded by the figure caption and the population figures, and offered in the
  figures editor's **Modulated if** drop-downs as *shuffle-calibrated* (its shuffles and alpha set beside it).
  `selectUnits`' error for an auROC response test without a cutoff lists every cutoff that calls units.
- Pipeline app: the Clean up, Project and Sorting tabs' empty labels and three alerts use the shared "No project is
  loaded" wording; the Review, Clean up and Run results tables say in their tooltips how to sort and clear the sort; the
  New panel window's probe-map **Value** names its units.

- Spike detection: `Spikes.Align` defaults to `"auto"`, the extremum the polarity looks for (the trough for
  `"negative"`, the peak for `"positive"`, the extremum for `"both"`). A positive spike aligned to the trough, the old
  default for every polarity, was timestamped at its undershoot. `info.align` names the alignment used.
- Spike detection: `Spikes.ArtifactMode` defaults to `"erase"` (the periods erased before detection), in the pipeline,
  the app and `spikesToMat`. The old default, `"reject"`, filtered the artifacts unerased and their band-pass ringing
  crossed threshold for milliseconds on either side of every period (about four false spikes per 2 ms pulse in a
  synthetic test). `"reject"` now drops the events inside a period before the coincident copies are found
  (`detectSpikes(RejectIntervals=)`, `info.nRejectedArtifact`), so an artifact no longer claims a neighboring site's
  real spike as its copy and leaves it deleted.
- `detectSpikes(Filter=false)` tests the crossings relative to each channel's median (`info.center`); the raw trace's
  offset no longer crosses the threshold on its own.
- `firingRate(Measure="count")` scales the baseline's count to each epoch window's length for `Normalize` (`R.baseline`
  stays the baseline window's own count); the baseline of a 0.5 s window was compared with the count of a 0.2 s one.
  `"probability"` with a `Normalize` needs windows as long as the baseline.
- `spikePSTH(MaskAfterStop=true)` also masks the bin the stop falls inside: its count covered only part of the bin,
  so its rate read low (the raster dropped the spikes from the stop on already).
- Spectrogram baselines (`chronuxNormalize`) take the moving windows that lie wholly inside the baseline window; one
  centered inside it but reaching past the event held post-event power.
- `aurocCurves` draws each unit's and group's resamples from its own substream, so a unit's bootstrap or shuffle p
  no longer changes when other units are added or removed.
- `groupDetected`'s `RadiusUm` defaults to the spikes file's Coincidence radius; a jitter at least `RefractoryMs`
  long is refused (`groupDetected:NoGap`) instead of testing nothing.
- Trial filters refuse a chained comparison (`0 < Depth < 5`, which MATLAB reads as `(0 < Depth) < 5`) and `&&` / `||`
  mixed with `&` / `|`, with the way to write them; a trial whose `RespCode` is missing matches no response word
  instead of failing the filter.
- `loadAnalysisSource` warns when a dataset's trial pairing is not approved (`src.pairingStatus`).
- Traditional Intan recordings are read in the order of the files' first timestamps (then modification time); a
  copy that reset the modification times put the files out of order.
- `EphysPipelineConfig.spikeChannels` refuses a selection that leaves no channel (`EphysPipelineConfig:NoSpikeChannels`)
  instead of detecting on every channel, bad ones included.
- Pipeline app, Artifacts tab: **Clear all** (was **Clear**) asks before removing the hand-marked periods.
- The pipeline's Export step skips a dataset whose sort is still running instead of writing its NWB with no units;
  a sorting dry run no longer writes the manifest; a failed Analysis step records an error row for every dataset it
  never reached.
- `icsdEstimate(Method="standard")` refuses unequally spaced channels, as `"step"` and `"delta"` do.
- `S_EphysDatasetBrowserToNeuroGLM.m` saves to the workspace only by default (`opts.outDir = ""`), not to one user's
  folder.
- Trial pairing: `pairEpsychTrials` cross-checks the pairing against the Epsych2 `computerTimestamp`: each trial's timestamp must fall, on the recording's clock, after its interval's offset and before the next trial's onset, by one clock offset (0.5 s tolerance); the first trial that breaks the bounds the trials before it set is `P.timingMismatch`, with a `pairEpsychTrials:TimingMismatch` warning when the counts agree. A glitch pulse plus a missing last pulse kept the counts equal and paired every later trial wrongly. (A first version compared the gaps between consecutive timestamps with those between the TTL offsets, 0.5 s tolerance, and flagged every one of 46 correctly paired real sessions: Epsych2 logs a hit 1–3 s after its offset, the odd trial up to 20 s.)
- `autoApproveTrialPairing` also requires no timing mismatch, no `partial` trial and no dropped interval.
- New `DropIntervals` cut (`Cuts.drop` of `pairTrials`, `drop_intervals` in the manifest pairing record) drops single intervals from the middle of the trial line's list, so a glitch pulse can be removed.
- The trial-pairing fingerprint holds the session's start time and first `computerTimestamp`: a different session with the same file name and trial count no longer inherits approved cuts (existing recorded pairings go stale once).
- An event on the first low row after a trial (`TrialOffset + 1/Fs`) belongs to the trial in `resolveEvents`, `deriveEvents` (new `Fs` option) and `TrialEvents`; one vectorized `containingTrial` replaces three O(intervals x trials) loops, and a derived event's interval that begins between trials belongs to the first trial it overlaps, as `TrialEvents` lists it.
- `epochTable`, recording scope: the pairing flags always drop the events of unpaired, partial and cut trials; events between trials stay unless the selection has a filter, response, trials or `groupBy`.
- `behaviorToMat` writes `-v7` (`-v7.3` only over 2 GB; load 0.04 s against 1.79 s at 2000 trials) with a small `pairing` variable that `setTrialPairing` reads instead of the whole `behavior`; event sequences and stop events binary-search sorted events prepared once per reference.
- `EphysDataset.writeManifest` no longer reverts what another session saved while a long run was going. The dataset
  notes the manifest's `updated` value and size, and the editable state, whenever it reads (`applyManifest`) or writes
  the file; when the file's stamp is another at the next write, the file is read back first and every property this
  object did not change since (tags, manual periods, probe, exclusions, pairing, sorting folder, `Custom`, each
  record of `Processing`) takes the file's value. What this object changed stays and is saved.
- `addToManifest` splices the `custom` block and `updated` into the file's text, so the rest of the manifest is no
  longer decoded and encoded again (a `null` stayed `null` only by luck, a list of one became a scalar). The block
  is the dataset's new `Custom` property: `applyManifest` reads it and `writeManifest` writes it. `writeJsonFile`
  takes `Text=true` to write JSON text as it is, atomically.
- `toBin` writes `<BinFile>.partial`, deletes the previous sidecar first, checks the size and renames the file
  when it is whole, then writes the sidecar: a crash, a full disk or an error leaves no `.bin` that looks
  complete (`EphysDataset:toBin:MoveFailed` when a sort has the old one open). The sidecar gets a `fingerprint`
  (the recording's files and sizes, chunks, channels, dtype, scale, write filter, the periods erased and the
  common reference), and `toBin(Reuse=true)`, which `runKilosort` and `runSpikeInterface` now set, keeps a `.bin`
  whose sidecar has the call's fingerprint instead of writing it again on every sort.
- `toBin`'s `FilterEdgeMode="overlap"` repairs the chunk ends as well as the starts: each chunk is filtered behind
  the last `2K` raw rows of the one before it and its own last `K` rows (`K = OverlapSamples`) are held back and
  filtered again behind the next chunk, so only the recording's first and last rows carry the filter's edge
  transient.
- A cross-session lock (`RunLock`): `EphysPipeline.run` takes `<Name>_run.lock.json` for each selected dataset for
  the whole run (host, pid, run id, start, a heartbeat refreshed as the run reports progress), and `runKilosort` /
  `runSpikeInterface` take `<Name>_sort.lock.json` while a sort is prepared and going. Sorting, signals, spikes and
  export skip a dataset another live process holds ("in use by another session (HOST, since T)"), and `plan()` lists
  the row as `skip: in use by another session`. A stale lock (dead process, silent heartbeat, a sort that ended) is
  ignored and replaced.
- "Up to date" no longer means "the file exists". Every `Processing` record carries `options_hash`
  (`EphysDataset.optionsHash`; a pipeline run gives the hash of the config options and what else decides the result
  for the dataset, `EphysPipeline.stepHash`, `cfg-...`). `plan()` shows `exists: up to date` or
  `exists: stale (options changed)` (the Note says which for a sort), `EphysPipeline.outputState` / `existingOutput`
  decide what a step does, and Signals, Spikes and Export take `OverwriteStale` (`false`): with `Overwrite` off, a
  file made with other options than the config's is written again. A record without a pipeline hash (a script made
  the file) is kept as before.
- `Sorting.SkipExisting` is on by default (a re-run took hours and set the curation aside); the Sorting tab's check
  box starts ticked.
- A sort's record goes into `Processing.sorting` only once the run is `"done"`: `launchSorting` leaves it in the run
  folder (`sorting_record.json`) and `settleSortRun` takes it into the dataset at once after a blocking run, or at
  the next `writeManifest` after a background run; a run that fails or is stopped records nothing. The earlier
  sort's phy curation still moves aside at launch (`run_ks4.py` removes the old sort's files at its start), and goes
  back when the launch does not start.
- `sortingSlot`, `EphysPipeline.activeRun` and the output transfer's wait for a sort count a run whose launcher was
  killed as ended (`sortRunLive`: about every 30 s one process search; a run with none left gets its exit marker
  and reads `"error"`), so it frees its slot instead of reading `"running"` for ever. `run()` / `transferOutputs`
  wait for the output transfer at most `TransferTimeout` seconds (a day) and log a timeout instead of hanging.
- `plan()`, `checkRun()` and `runSorting` block on a probe with more sites than the recording has channels
  (`error: probe-channel mismatch`): the `.bin` was written and Kilosort4 failed on it.
- `stringifyNonFinite` writes a matrix with a non-finite number row by row (`[[1,"NaN"],[3,4]]`); a `[2x2]` was
  flattened column by column.
- The manifest's `metadata` lists `per_file` (name, samples, gaps inside, samples missing before) and `gaps` (the
  jumps of the acquisition clock, `EphysDataset.Gaps`), always as lists. New config fields:
  `Acquisition.OpenEphys.EventStream`, `Artifacts.CommonModeUnreferenced` / `CommonModeThreshold` (in the artifact
  cache's fingerprint and passed to `artifactIntervals`) and `Signals.LineNoise` (passed to `deriveSignals` as its
  `lineNoise` option when enabled).
- Speed: the output transfer lists a folder once without walking phy's hidden cache folders (`listTree`),
  `OutputFileIndex.put` no longer runs `unique` on a growing list, `writeManifest` reads an Epsych2 session's
  details once while the file is unchanged, and `plan()` over eight or more datasets asks one listing of the
  output root whether the outputs exist.
- Automatic artifact detection no longer depends on how the recording is cut into chunks (`artifactIntervals`,
  `analyzeArtifacts`, shared `artifactRun`). The baselines of the `"rms"` and `"mad"` methods are the recording's own,
  from a fixed sample of it (the whole recording when short, else 32 pieces spread along it), not each chunk's, so a
  chunk that is nearly all stimulation no longer sets its own baseline and under-detects; each chunk is read with
  context beside it (the filter's settling time and the running-RMS window), so the filter and the running RMS have no
  edge at its ends; and `MergeGapMs` / `PadMs` are applied once to the whole list, so a run cut by a chunk boundary is
  one run. `analyzeArtifacts.intervals` are now artifactIntervals' automatic periods (stitched and padded, one row for a
  run across a chunk boundary) instead of one row per chunk; `nIntervals` and `nBlanked` count them. A moved bound
  (`ArtifactAdjustments`) is matched against these rows.
- `detectArtifacts` has the options `Baseline` (the recording's median / robust SD) and `Rows` (score only these rows of
  a block with context), stitches and pads the runs in O(runs) instead of O(samples), and takes the running RMS's
  baseline from every 8th sample over 2^17 rows. `artifactScore` leaves NaN samples out of its baselines.
- Under a common reference, artifact detection also tests the recording as recorded for a common mode above
  `CommonModeThreshold` (1500 uV, `CommonModeUnreferenced` true by default) and combines the two masks: the LFP is
  derived without the reference by default, and a broad artifact the reference cancels was never flagged for it. The
  detection record (`Processing.artifacts.options`) says it ran.
- `deriveSignals`' line fill takes its two edge levels from the 1 ms means beyond a guard of 1 ms less
  `ArtifactConfig.PadMs` (none from 1 ms of padding), so an unpadded period's levels are not taken from the artifact's
  skirt (`bridgeRuns` has a `skip` argument for it).
- `deriveSignals` leaves the channels the Signals step lists bad (a `badChannels` list, or the automatic detection,
  which with a reference now runs first on the LFP as recorded) out of the common reference and the weighted CAR, and
  the kept channels the dataset excludes are no donors of an interpolation. `referenceChannels` and `referenceTrace`
  take `Exclude`. `deriveSignals` calls `prepareBadChannels` whatever the reference.
- `deriveSignals` estimates the memory the read needs before reading (samples x channels x 4 bytes times the copies at
  the peak) and raises `EphysDataset:deriveSignals:Memory` with the numbers and the remedy when it exceeds 80% of
  MATLAB's largest possible array (the `memory` function, Windows only; `memoryLimit` overrides), instead of running
  out of memory after the long read.
- `deriveSignals(lineNoise=struct('Enabled', true, ...))` removes mains interference (`removeLineNoise`, the artifact
  periods left out of its fits) before the reference and every signal; `info.lineNoise` reports it. Not yet a field of
  the pipeline's Signals config.
- `deriveSignals` runs 16-channel recordings in 8-column blocks (the multithreaded filter; was 64 channels and up); the
  weighted CAR's columns run a few at a time on the background thread pool when the Parallel Computing Toolbox is there
  and the recording is large (`weightedCAR(Threads=)`, the same numbers); the weighted CAR's automatic Q filters
  several reference channels at a time.
- A common reference over a single channel is an error (`EphysDataset:applyReference:TooFewChannels`; it was zeros
  mirrored onto the other channels).
- Intan readers check the acquisition clock. `refreshMetadata` compares each traditional file's first timestamp with where the file before it ended, and the block starts inside a file (a strided read of 4 bytes a block when the first and last stamps do not span the file's samples); a split recording's `time.dat` gets the same check. A jump (a 5-minute pause between two `.rhd` files is 9e6 samples) warns `IntanReader:TimestampGap` with the samples, and is kept in the reader's new `Gaps` list (`file`, `row`, `samples`; also in `metadataStruct`) and in `PerFile` (`firstTimestamp`, `endTimestamp`, `numGaps`, `gapBefore`). The rows are still the stored samples, read as contiguous. `read_Intan_RHD2000_file_modified` now warns `read_Intan_RHD2000_file_modified:TimestampGap` (a printed count before, even when silent), and not when silent.
- Open Ephys: TTL events on another stream (Neuropixels data with the TTLs on an NI-DAQ stream) are no longer ignored silently: `OpenEphysReader:TTLOtherStream` lists those folders, and the new `Acquisition.OpenEphys.EventStream` option reads the TTL lines from that stream, putting each event on the continuous stream's clock through the `timestamps.npy` of both (dropped samples followed). Each recording's own `structure.oebin` is parsed; recordings joined into one dataset must share the stream's sample rate and channels (`OpenEphysReader:RecordingsDiffer`), where recording 1's layout used to be applied to all. `Gaps` lists the dropped samples and the wall-clock pauses between recordings.
- Traditional Intan `streamPlan` cuts a file bigger than `MaxChunkSamples` into windows (the default is the same ~250 MB budget as the split layouts), and `readChunkUV` reads the chunk's `nSamples`; a multi-GB `.rhd` or four or five parallel workers no longer need a whole file (plus temporaries) in memory each. A file smaller than the chunk size is still one chunk. Spike detection and the other streaming passes therefore see more chunks of a big file.
- Digital events are documented as inclusive rows (`t_on` the first high row, `t_off` the last, so a pulse of n rows lasts n/Fs). `ChronuxDataset.eventOnsets` measures durations as `t_off - t_on + 1/Fs` (`info.durations`, `MinDurationSec`, `MaxDurationSec`; a 10 ms pulse is 10 ms, a one-sample pulse 1/Fs and not 0) and returns `info.eventFs`; `ChronuxDataset.spikeTrials` takes `EventFs=` to move digital-event onsets (`t = row/EventFs`) onto the spikes' continuous clock as `trials`' `"event"` rule does (`info.onsetTimes`, `info.eventFs`).
- `EphysDataset.digitalEvents` keys its `<Name>_events.mat` cache also on `EphysReader.eventFingerprint`: the event-decoding version (`EphysReader.EventsVersion`, bumped when a convention changes), the Open Ephys options that choose the events, and, for a split Intan recording, the names, sizes and times of `digitalin.dat` / the `board-*.dat` files; a replaced digital file or a later convention fix is no longer served from the cache.
- Reader speed: the Intan header strings are read with one `fread`; the traditional `readDigitalEvents` reads only the digital-input words of each block (a strided `fread`, `IntanReader.blockLayout`) instead of every byte of every file; the split-Intan and binary window reads read `int16` and convert afterwards (about 6x faster); the notch table of the traditional files is worked out once per `refreshMetadata`, not per window read; the Open Ephys binary read skips the channel index when every channel is read.
- `spikePSTH(BaselineMode="zscore")` takes the mean and SD over the baseline's whole `BinSec` bins of the group's trial-averaged PSTH, the definition of `epochMatrixNormalize`'s `"zscore"`. The SD over the epochs of the baseline-window rate it took before scaled z with the baseline's length (a baseline twice as long multiplied z by 1.41 for the same data) and differed from the browser's z. `R.baselineRate` / `R.baselineSD` are that mean and SD (the SD is of the unsmoothed bins, in every baseline mode); a baseline of fewer than two whole bins is `spikePSTH:BadBaseline` for `"zscore"`.
- `unitCorrelation` detrends by default (`Detrend=true`): each unit's responses lose their moving mean over about 20% of the group's epochs (`movmean`, odd, at least 5) in time order before they are correlated, so two units whose rates drift together over the session no longer correlate through the drift (`R.response` stays as measured; `Detrend=false` gives the old matrix). The result gains `q` (Benjamini-Hochberg, `pAdjust`, over each group's pairs of units, each pair once), `detrend` and `peakBins`. With `"between"` windows `Metric="peak"` searches only the first bins of every window, the whole bins of the shortest, because the peak over a longer window had more bins to take a maximum over and grew with the epoch's length.
- `firstSpikeLatency(Method="poisson")`: `lat` is documented as the significance spike (the spike at which the count since `MinSec` first has P(N >= k) < `Alpha`), which lags the response's first spike by the few spikes the count needs; the new `latFirst` is the first spike of the run that made the count improbable (back from the significance spike while each interval is under half the baseline's mean interval), and equals `lat` for the other rules. `latencyMethodText` says "the spike at which the count first becomes improbable". The Poisson probabilities are `gammainc` over all of an epoch's spikes at once (the surprise rule's burst growth and shedding too), not a `poisscdf` call per spike, with the same latencies.
- `aurocCurves` / `aurocCall` gain `Cutoff="shuffle"`: the rule of `"ci"` with c the `1 - Alpha` quantile (the 95th percentile at `Alpha` 0.05) of the phasic modulation of the shuffled data pooled over every unit and group. The `"ci"` cutoff sits barely above the mean phasic modulation, so many units with no response exceed it. The draws are the circular shuffles of `Test="shuffle"` (`NResamples` per unit and group, from the unit's own substream), the unit's `p` is the share reaching its phasic modulation, and `Call=false` keeps `A.null` (single) for `aurocCall` over a larger pool, which `populationAnalysis` does over its family. `"ci"` stays the default and as it was. `EphysAnalysisConfig` `Auroc.cutoff` accepts `"shuffle"` (`defaults`, `validate`).
- `responseOnset` takes `Direction` (`"up"` default, `"down"`, `"both"`) and a gate: with `Gate="evoked"` (default; `"none"` for the old behavior) an onset is kept only for a unit whose epochs respond, a signed rank test (`signrank`, as `responseStats`' evoked response) of each epoch's rate in the search window against its baseline, at `GateAlpha` (0.05), the median change going the way `Direction` says, for the unit's onset and each group's. A sparse unit's clustered pair of spontaneous spikes, many SDs of a tiny baseline SD, no longer gives an onset. The CUSUM is `Z = cumsum(z - Drift)`, `C = Z - min(0, cummin(Z))` instead of a loop. `O.gateP` / `O.groupGateP` hold the p values. A figure's latency block gains `cusumDirection`, `cusumGate` and `cusumGateAlpha` (`defaults`, `validate`, `latencyMethodText`).
- `tuningCurve` returns `nValid` `[nX x nUnits x nSeries]`, the epochs with a rate for each unit (the n of its mean, `sem` and `err`); `n` stays the epochs having the value, a NaN rate included.
- `populationAnalysis(Workers=)` analyzes the datasets on the workers of a process pool (`parfor`): the open one (`Workers` 0, the default, when a pool is open), or one of N started; one after the other here otherwise. The results are the same.
- `spikePSTH(ErrorType="ci95")` bootstraps the bands of all the units in one `bootci` call per group (the bands are the units' own: the resamples depend on the epochs only), the stop mask is one comparison, and `epochMatrixRaster` counts every epoch's spikes in one `discretize` / `accumarray` pass instead of a `binCounts` call per epoch.
- The neuroGLM browser script holds out the last block of consecutive trials (`NeuroGLMExport.split`,
  `opts.trainFraction`), not trials drawn at random from all over the session: neighbors share drift and spike
  history. The mTRF script's `opts.folds` and `opts.holdOut` count folds.
- `mTRFExport.resample` mirrors the signal past both ends (`padarray`, a multiple of `q` samples) before `resample` and
  cuts the extra output, so the first and last 10 output samples are no longer filtered against zeros (16% of a 1 s
  epoch at 128 Hz); a constant stays constant to its ends. `epochMatrixMTRF` resamples all of a dataset's epochs in one
  call and bins spike epochs with one `accumarray` per unit. The Image Processing Toolbox is now used here.
- `NeuroGLMExport.experiment` snaps each trial's start to the bin grid, `round(start * fsBin) / fsBin`, once, when a
  continuous signal is given, so spikes and events are binned from the same edge as the signal's rows (they sat up to
  half a bin apart); the duration stays the span's whole bins. It finds each trial's spikes and events by binary search
  on the sorted times instead of testing every time against every trial.
- The artifact overlap tests of `mTRFExport.trials`, `sessionDataNeuroGLM` and the Chronux script call
  `EphysDataset.overlapsIntervals` (1 ns tolerance) instead of bare comparisons.
- The Chronux script cuts the spike trials to the recording's duration (the signal's own length when unknown), so they
  match the signal trials; the spike-only connector knows no recording length.
- `FieldTripExport.event` builds its struct array once instead of growing it one pulse at a time.
- The kCSD browser script estimates all its profiles (epochs and sessions) in one Python run.
- `test_CSDEstimate` checks that spline, delta, step and standard iCSD agree in amplitude on a Gaussian bump (within
  30%; delta with a 5 mm column meets standard within 2%); the units are consistent, `icsdEstimate` is unchanged.
- Pipeline app: failures use one wording, "Could not <action> on <dataset>.", the message, "Try: ..." and "Details: Run tab >
  Log" (`reportFailure`, `AppDialog.failure`), and everything that needs a scanned project says "No project is loaded. On
  the Project tab choose the folder that holds your recordings (the project root) and press Scan." with a **Go to Project
  tab** button (`alertNoProject`). A run that cannot start, or stops, says so by an alert and the log; the status bar holds
  the whole message in its tooltip.
- Pipeline app: the Run tab's **Plan (writes nothing)** is **Show plan** and **Dry run** is **Rehearse (no files)** (menu,
  toolbar and tooltips too); the Project tab's **None** is **Clear ticks (= all)**; cancel says "Canceling after the
  current dataset..."; the window is "Ephys pipeline"; the Behavior panel is "Behavior files (Epsych2)".
- Pipeline app labels: µV (not uV), the Spikes **Threshold** label follows the method (x noise MAD, x SD, x RMS,
  percentile, µV), panel titles lose "(config: ...)", and tooltips that began with a config key end with "Script name: <key>".
- `AppSplash.alert` goes through `AppDialog.alert`, so the tests can read it.
- Analysis app: what stops an action is an alert that says what to do and takes the tab that fixes it: Scan with no
  project root ("Choose the project root on the Data tab first."), a root that cannot be read ("Could not scan for
  datasets." with the reason, "Try: check the project root on the Data tab.", "Details: Log tab"), a root without
  recordings ("No processed recordings under <root>. Check the root, or run the pipeline app first."), Plan with no
  project (the one "No project is loaded" message, with a "Go to Data tab" button), Run with no dataset ticked or with
  config errors (the first error is named; the Export tab's table lists them). A run that throws still fills the
  results table with the rows it finished. Save config, Generate script, Export code, the design and unit-mapping
  failures use the same words. A scan is refused while a run goes.
- Analysis app: the run's progress is a bar, the runner's message and a Cancel button in the status bar, not a modal
  dialog; the other tabs stay usable. The status bar is 30 px high and its tooltip holds the whole message when the
  bar clips it.
- Analysis app and dataset browser wording: **Project root** everywhere; the Export tab's sections are "Figure files"
  and "Report" ("Resolution (dpi, PNG)"); the Data tab's SPIKE column is "Spike band"; "Across sessions" is "Across
  datasets" and "Load whole sessions" is "Load whole recordings"; "Keep single trials, not just averages" loses its
  "(R.epochs)"; the epoch window says under Pre and Post that a negative Pre is before the event; the browser's
  "Bin (s)" is "Bin (ms)", as the figures' PSTH bin is (`binSec` stays in seconds).
- The skip reason "no sort event (rasterSortEvent)" reads "no sort event chosen".
- `detectSpikes` holds far less memory per chunk. The artifact erasing, the band-pass and the detector work on a group
  of channels at a time (new option `GroupChannels`, default about 64 MB of the block per group, at least 8 channels,
  never a lone column), the context and the chunk are never joined into one array, and the artifact periods are erased in
  the group's copy, not in a copy of the chunk. Measured peaks on 64 channels x 20 s chunks, in copies of the chunk: 2.2
  (was 5.2), 2.5 with artifact periods erased (was 7.3), 2.5 with `ThresholdScope="recording"` (was 8.4); a block passed
  to `detectSpikes(X)` costs 1.24 copies on top of itself (was 3.27). The result is bit for bit what it was (indices,
  amplitudes, waveforms, thresholds, whatever the group size), and the `UseParallel` worker cap counts the new copies
  (`1 + 8 * group / channels` chunks, about 2 to 2.6 for 64 channels; was a flat 6), so the same RAM runs two to three
  times as many chunks in flight. The block stays in double: single would change the amplitudes and could move a crossing.
- `detectSpikes` no longer walks events one by one where it can take them together: the runs of above-threshold samples
  come from `find`, the alignment windows of all runs no longer than the search window are one matrix (the longer runs
  keep the loop), the dead time visits only the events with a neighbor inside it (and the join pass across chunks uses
  the same routine), the windows that lie entirely inside the block are cut without the mask, and the per-chunk results
  are gathered with one reshape instead of an `arrayfun` per channel and chunk. An event-heavy block (70,000 events on 16
  channels) runs 20-25% faster; the MAD estimate (two medians per channel, half the time of a quiet block) is unchanged.
- The spikes file is smaller: `detected.wf` is saved as single and `detected.info.index` as int32 (double for a
  recording of 2^31 samples or more); `ts` and `info.amplitude` stay double. Every reader in the repository already casts
  with `double()`; no old file needs converting.
- `detectSpikes` reports per chunk what it was detected against and found: `info.chunks` has `startSec` (the time of
  the chunk's first sample on the timestamps' clock) and the new `info.chunkThreshold` holds `startSec`, `durationSec`
  `[nChunks x 1]` and `threshold`, `noise`, `degenerate`, `count`, `rate` `[nChunks x nChan]`, so a QC plot can show
  the threshold steps at file boundaries. It is saved in the spikes file.

### Fixed

- Analysis runs draw, write and record the config and datasets they started with. `EphysAnalysisRunner.run` read
  its config once but its steps read `Config` again, and the analysis app sets it on every edit while a run goes (its
  window stays usable): later datasets were drawn with the new settings, the report could go to another folder, the
  run record and the lab database's record held the last config, and a figure whose automatic id followed an edit
  stopped the run. `run` now passes its config to every step (`Config=` on `runDataset`, `runSessionFigure`,
  `batchYLimits`, `sessionFigureObservations` and `LabCapture.analysisRun`; `source`, `sessionTable` and `outputRoot`
  take it too), and `run(Config=)` runs the config given: the analysis app passes the one it gathered when Run was
  pressed, so an edit whose callback runs before the run starts is the next run's too. In the analysis app, Run,
  Plan, Generate selected figure and Test report stop with an alert to press
  Scan while the datasets listed are not the scan of the source the Data tab shows (one definition of what a scan
  reads; a tick, the filter or the signals' rates and filters no longer count as a source change); the config's
  warnings (the datasets' pages getting the same file names, of which a run writes only the first) are shown at Run,
  which goes on. A config opened without its scan keeps
  its own ticks; in folders mode the ticks are the config's selection (`Selection "list"` with the folders), which the
  runner, the scripts and a scan follow; a scan matches a config's keys as `EphysProject.findByKey` does (case ignored
  on Windows) and names the ones it does not find. A folders-mode config saved before then, whose selection is the
  project's keys it was switched from (they name no folder of its absolute folders, and folders mode ran every folder), still runs every
  folder (`EphysAnalysisRunner.selectedFolders`, the one reading of a folders-mode selection: the warning
  `EphysAnalysisRunner:LegacySelection`, a `validate` warning, every folder ticked in the app, which says so). A
  config opened while its project cannot be scanned keeps in its selection the datasets the last scan did not list,
  and says so, so Save no longer drops them; Run, Plan, Generate and Test report ask for a scan meanwhile, since a
  run would leave them out while its record names them. Every page of a run, in this MATLAB as on the workers, is drawn in the
  plot design and remembered looks as they were when the run started (`renderFigure` and `drawExportPage` take
  `UserRules=`, `PlotAesthetics.userRules` a snapshot): a design chosen while it runs is the next run's. With
  `Export.Overwrite` off a report embedded the earlier run's
  file of a kept page under this run's caption: it now holds the page as this run draws it, and the result row,
  the report entry and the HTML say which files were kept.
- The analysis app's figure preview no longer says *Drawn* for a drawing that is not the figure as it is now. A
  preview ended *Drawn* after an edit or another dataset picked while it computed with Auto off, after an edit or an
  observation picked while a run went, after a remembered look was undone, and after a change of the Export tab's
  page size; **Open in window** and **Export preview** then drew the old result with the figure's settings of now
  (Export preview named the file for the observation picked and drew another's). A preview now ends *Drawn* only when
  the key it was computed for is still the figure's (the figure, defaults, dataset, observation, scan, rates,
  filters, variables and, new, the page it is exported on), else *Out of date*; a run marks a drawing *Out of date*
  when an edit or an observation or dataset picked makes it so, and a session figure's *Figure:* pick during a run is
  not taken (the drop-down goes back to the figure drawn); Open in window, Export preview, Save look as design and
  Forget looks test the key, not the badge. A page change draws the shown preview again from what it computed (a
  figure across sessions from its kept figures), and the other figures' kept previews are marked out of date and drawn
  again on the new page from what they hold when shown, whatever Auto says (a figure across sessions keeps its kept
  figures). A look remembered from an Open in window figure now updates the preview as an edit does.
- An analysis run that stopped with an error had no run record and was not recorded for the lab database, though
  its figure files and reports were on disk. `EphysAnalysisRunner.run` now ends such a run like any other: its run
  record (`outcome` `failed`, and a new `error` field, `<identifier>: <message>` or the message alone when the
  error has none) and its lab database record (status
  failed, `attributes.error`), both listing the files written before the error (`ReportFiles` grows as each report
  file is written); then the error is thrown again. A figure that fails or is canceled part way lists in its
  result row the files its finished pages wrote (they were in no record; also a page whose report image or PDF
  page failed after its files were written), and a report entry that cannot be added
  for a failed figure no longer stops the run. A run that drew no figure because every figure it tried failed
  is recorded as failed, not succeeded (`attributes.figure_errors` counts a run's failed figures). Figure files kept
  from an earlier run (`Export.Overwrite` off; the new `EphysAnalysisRunner.KeptFiles`) are no longer recorded as
  outputs of the run, which did not write them (`kept_outputs`); a file the run wrote itself is never kept: when two
  pages of a run have one file name (two datasets', or two observations of one figure), the second is no longer taken for "kept from an earlier run" (and left out of
  the record), nor written over the first with `Export.Overwrite` on: it is not written, its row says so, and the
  file is the first page's, recorded once (`EphysAnalysisRunner.WrittenFiles`); the standalone script follows the
  same rule. The run's Log says what was noted
  (the event, its status, how many files it read and wrote) and which files were left out, by folder: those under
  no mapped storage root and the kept ones (`LabCapture.analysisRun` returns it as a second output); a `LogFcn` that
  throws while a run goes is a warning (every Log line of the run), never a second row for a figure done, a failed
  run for one canceled, or an error in place of the run's. The output ledger (`analysis_outputs.json`) is written once per run instead of once
  per output file (read for the lookups and again just before the write, to merge), and a ledger that cannot be
  read is no longer written over (warning `LabCapture:OutputLedger`).
- The pipeline app's Prefetch digital lines (Trials tab) failed with a `strjoin` error at the end of a run in which a
  dataset failed or a pairing needed review, instead of showing the list. Copy sessions failed the same way when a
  session failed to copy, and a report too long for the address bar (`IssueReport`) began its note with "20"
  instead of a blank line. In each, `newline + newline` added two characters as numbers (20).
- `setTrialPairing` could record another session's pairing instead of the one it was given. When another session had
  saved a pairing since the dataset object last wrote the manifest, and the new record was equal to the one the
  object wrote then (its `updated` time is to the second), the manifest merge took the record as unchanged and kept
  the other session's. The object and the manifest then held that pairing, while the behavior file was rewritten
  with the cuts of the given one. The call now records what it is given; the other session's other edits still
  stay.
- `benchmarkDetection` stopped with `EphysDataset:detectSpikes:NoSitePositions` since the pipeline's Spikes default
  became `Coincidence="remove"`: the synthetic recordings have no probe. It now takes the sites from
  `DetectOptions.SitePositions` or the recording's probe, and without either keeps every coincident copy, as the
  Spikes step does (`R.settings.coincidence` records it per seed). `test_DetectionBenchmark` runs again.
- `S_EphysDatasetBrowserToNeuroGLM` ignored the browser's **Artifacts: Exclude epochs**: it always left out every trial
  touching an erased period, so on a dataset with many short erased periods (spikes erased every second or so) the
  session-tiling trials all touched one and the run stopped with "no trial is left". It now passes the trial
  selection's **Exclude epochs** and **at least (s)** to `sessionDataNeuroGLM` (new `MinArtifactSec=`: only periods
  at least that long count), and a dataset with no trial left is passed over with a line printed instead of ending
  the run.
- A spectrogram baseline exactly one moving window long (the defaults: `[-0.5 0]` s with a 0.5 s window) normalized
  nothing: `chronuxNormalize` took a window to reach half a sample past its first and last samples, so the one
  starting on the baseline's start never fit and the panel was not drawn. A window now lies inside when its samples
  do (`chronuxNormalize`'s new `fs` input, from `chronuxSpecgram` and `chronuxSpikeSpecgram`). `chronuxSettings`
  refuses a baseline shorter than the moving window (`chronuxSettings:Baseline`), so **Validate** and the panel's
  "Cannot draw" sign say what to change instead of "no window lies inside the baseline". A z-score over fewer than
  two windows (an SD of 0: every value Inf) is refused with the reason (`chronuxNormalize:NoBaseline`), and an
  unknown mode is `chronuxNormalize:BadMode`.
- Dataset tags were missing when the analysis app or the dataset browser opened an `OutputRoot` without the recording
  root: the manifest that holds them stays beside the recording. `DatasetOutputs` now also finds
  `<Name>_manifest.json` in the recording folder the outputs' provenance names (`sourceFolder`); of that and a copy in
  the output folder the newer wins, and a dataset of outputs alone no longer takes its folder's copy over a newer one.
- The analysis app's window fits the screen when it opens: a default or saved size from a larger display is shrunk
  and moved onto the primary screen (`fitToScreen`, in `pipeline/`).
- The pipeline app's background-sort monitor (`pollKSRuns`) could be entered again by its timer while `stopKSRuns`
  polled, and the inner call cleared the run list under the outer one (`Index exceeds array bounds`); a call while
  another is under way now returns at once.
- A heat map of trials with `maskAfterStop` masks the bin the stop falls inside, as `spikePSTH` does since its own
  change; a group's rows averaged to something other than its PSTH there.
- Artifact detection lost its `PadMs` padding, and every flagged sample but one, for the rest of a chunk whenever two
  or more flagged samples fell in its first `PadMs` (`padMask` indexed a difference array with repeated rows).
- Automatic bad-channel detection (`Signals.BadMode`, a negative value) uses a robust z (median and MAD): with the
  mean and SD the largest attainable |z| on 8 channels was 2.5, so a threshold of 3 could never flag one.
- `colorcet`'s aliases `L17` and `L18` were unreachable (`L17` repeated `L16`'s name); they are `WORB` and `WYOR`.
- `spikesToMat(DetectOptions=struct('Waveforms', []))` errored; `ds.detectSpikes(zeros(0, n))` streamed the whole
  recording instead of detecting on the empty block.
- Spike-field coherence returned NaN for a group when one trial's only spikes lay within half a sample outside the
  field's grid (Chronux then keeps every spike); such spikes are placed on the grid's ends.
- `populationAnalysis` took the first of tied PSTH maxima (and auROC peaks) as the latency, biased early for sparse
  units; it takes the middle one.
- `epochMatrix(measure="auroc")` tells `epochTable` the baseline window, so a baseline before the recording's start
  or in an artifact drops the epoch instead of counting as silence.
- `epochTable` counted a window reaching one sample before the recording's first sample as complete.
- `firingRate` and `spikePSTH` could disagree by one spike on a window edge (`countIn` now takes the same 1 ns
  tolerance as `binCounts`); a group key of `-0` was a group of its own.
- `readEpsychSession` returns a numeric column (NaN where empty) for a field some trials of a stitched session lack,
  which `struct2table` left as a cell.
- Intan readers: an empty or truncated `.rhd` gave a cryptic error (now `IntanReader:parseIntanHeader:BadMagic`); a
  null QString could loop forever (`hex2num('ffffffff')` is NaN); a sample-rate change between files was silent
  (`IntanReader:refreshMetadata:RateMismatch`); a one-file-per-channel recording took its length from the first
  channel's file (now the shortest, with a warning when they differ).
- `toBin` checks every write and the final file size (`EphysDataset:toBin:ShortWrite`, `SizeMismatch`) and counts
  the NaN or Inf samples it writes as 0 (`EphysDataset:toBin:NonFinite`); a full disk left a short `.bin` under a
  sidecar claiming the full length.
- `writeJsonFile` writes through a temporary name of its own, so two sessions writing one manifest no longer share
  it; `EphysProject.findByKey` matches dataset keys case-insensitively on Windows.
- `run_ks4.py` removes the previous sort's result files before sorting (as `run_si.py` does), so a run that fails
  midway no longer reads as a complete sort of the old spikes; `sortSweep` keeps comparing the other variants when
  one has no output.
- NeuroGLM: a time on a bin edge (the trial's own event, a spike on the sample grid) fell in either neighboring bin
  with floating-point noise; the null log-likelihood of a fold with no spike was NaN; an unknown standard error
  became 0.
- mTRF: `epochMatrixMTRF` failed when a dataset had no epochs left and placed the spike grid off the event by up to
  half a sample; overlapping trials (cross-validation folds sharing samples) warn (`mTRFExport:Overlap`).
- NWB export: a failure inside nwbinspector deleted the finished file; the check's failure is reported in its
  findings instead. `S_EphysDatasetBrowserToChronux.m` drops unpaired trials and partial windows before cutting;
  `S_EphysDatasetBrowserToMTRF.m` skips the trial packaging when a dataset has no paired trials.
- `benchmarkDetection` judged a unit visible on the raw template against a threshold set on the filtered trace, and
  subtracted overlapping artifact margins twice from the scored time.
- `noiseLevels` left a channel NaN when one chunk's value was, and `filtfilt` failed on a chunk of a few samples.
- `matchEpsychSession` vetoes a time match whose `Subject` is not in the recording's name or file names.
- `loadAnalysisSource` warns (`loadAnalysisSource:PairingMismatch`) when the extract's inverted lines, rate or length differ from the pairing's.
- `toBin(Files=...)` mapped the artifact periods with the running sample count instead of each chunk's place in
  the recording (`plan(i).sampleOffset`), so a subset that did not start at the first file erased the wrong
  samples.
- `deriveSignals` with the weighted CAR on some signals and the LFP (or another signal) as recorded: the first pass
  line-filled the artifact periods in place, so the weights then ran on the filled data against the unfilled common
  average and left about 9 uV rms of common noise in the 5 ms after each period. The samples of the periods are now
  kept and put back before the weighted CAR.
- `referenceTrace` no longer drops a reference channel that lies beyond the columns of its input without a word
  (`EphysDataset:applyReference:BadChannels`).
- `deriveSignals` raises `EphysDataset:deriveSignals:NonFinite` for a NaN or Inf sample after the read (a broken
  file) instead of spreading it through every filter and the reference.
- The documented automatic bad-channel threshold (`documentation/intan2matlab.md`, `deriveSignals`) said
  `abs(zscore(rms(LFP)))`; it is a robust z (median and MAD across the channels), as coded.
- `chronuxSpikeSpectrum` and `chronuxUnitCoherence` move spikes stamped past the grid's last point onto it, as `chronuxSpikeField` does (the shared private `chronuxOntoGrid`): Chronux's `mtfftpt` keeps every spike of a trial when none lies inside the grid, so a trial whose only spikes sit in that margin made the spectrum or coherence NaN.

### Removed

- Dataset browser: the table's **Session** column, `Datasets.session` and `R.rows.Session` from `epochMatrix` (the
  private `sessionNumbers` in both). A session number can be kept as a dataset variable (`var_` column) instead;
  `S_EphysDatasetBrowserBasicOutput` sorts by `Date` and no longer leaves `nS`.
- Analysis app, Figures tab: the Panels section's schematic of the grid (with its drag and drop), **Row span**, **Column span**, **Row height**, **Column width**, **Panel size**,
  **Align in cell**, **Spacing** and the Spacing window, and **Move** (`drawFigureSchematic`, `onSchematicPress`,
  `cancelSchematicDrag`, `schematicPixel`, `onMovePanel`, `private/figureSpacingDialog`, the
  `FigureSchematic` property). New panel's empty-cell places go with them.
- `EphysAnalysisConfig`'s grid editors `placePanels`, `movePanel` and
  `figureCells` (with their private helpers), and the constants `GridSpacings`, `GridSpacingPx`, `GridGapUnits`,
  `PanelAligns` and `PanelVAligns`.
- The grid layout engine (`figureArrange`, `figurePanelCells`), the legend bands beside the panels
  (`figureLegendSide`), and the draw functions' `isTop` / `isBottom` (read by none).
- The back-compatibility shims: `EphysPipelineConfig`'s `movedWCARFields` and `retiredExports` (a config of an old
  shape loads with its unknown fields dropped and named in `LoadWarnings`, and `validate` refuses a retired export
  format), manifest schema `intan-dataset-manifest/1` (`ManifestSchemasAccepted` is the current schema only) and
  `DatasetTracker`'s reading of a run with results but no status file as `"done"` (its `State` is empty).
- `combineSessions`' merge of version-1 `behavior` results (`mergeBehavior`): no figure makes them since figures
  replaced plots.

### Added

- Dataset variables: values recorded on a dataset (a probe depth, a dose, a cohort number), each with a name the data
  structures use (`probeDepth`, a valid MATLAB name), a label people read (`Probe Depth`), a value (one number or text),
  optional units and a description. Kept in the manifest's new `variables` object; only the latest value is kept, and
  `variable_history` notes when each variable was created, updated (which part), renamed or removed, and by whom.
  Every rule is the new `DatasetVariables`; `EphysDataset.Variables` and `setVariables`; `writeManifestVariables`
  (a dataset, its folder or its manifest file; only `variables`, `variable_history` and `updated` change) for
  scripts; `EphysDataset.writeManifest` merges another session's changes variable by variable.
- `VariableDialog`: a grid with a row per dataset and a column per variable. The name follows the label as it is typed
  (`Drug dose (mg/kg)` -> `drugDoseMgKg`) until one is typed by hand; Type Automatic / Number / Text; Fill column; Use a
  variable from other datasets (one name, label and units across datasets); rename and remove. In the pipeline app
  (**Variables...** under **Tags...**, **Dataset > Variables...**, a click on the new **Variables** column), the
  analysis app's Data tab (a **Variables** column; right-click **Variables...** and **View manifest...**) and the
  dataset browser (a **Variables** column; right-click **Edit variables...** / **(ticked)...**; `editVariables`,
  `setVariables`).
- Manifest viewer: a **Variables** tab (the variables now, and when each was created, updated, renamed or removed: never
  an earlier value), a Variables section on the Summary, and the variables on the Flow chart's recording box.
- The variables in the outputs: `variables` (the values) and `variableInfo` (their definitions) beside the tags in the
  `.mat` files' `conversion`, `loadAnalysisSource`'s `src` and `sessionData`'s `D`; the values in the NWB notes, the
  pipeline run record and the toolbox structs' `cfg`; a `var_<name>` column per variable (label and units in the
  table's descriptions and units) in the analysis tables (`epochMatrix`'s rows and datasets, `populationAnalysis`,
  session tables, `EphysProject.gatherMetadata`); a row each in the reports. New `outputVariables` reads them from a
  manifest without loading a source.
- Dataset browser, Measure tab: **Unit classes** in the Spikes block, a box each for `su`, `mua`, `uns` and `noise`
  (`units.classes`; the new `EphysAnalysisConfig.UnitClasses`). Tick `su` alone to keep only single units; none
  ticked, or all, keeps every class, as before. On only with Data `units` (detected channels have no classes). A class
  the settings hold that has no box (`other`) is named beside the boxes and kept through edits.
- Pipeline app, Visualize tab: **Waveforms on every channel of the unit** recolors each sorted unit's spikes, in the
  unit's color, on every channel its template reaches (at least 25% of its peak channel's peak to peak; the unit's
  footprint, `EphysTraceViewer.unitLayer`), not only on its peak channel. **Save view as SVG...** saves the view
  shown as vectors: a path per trace lane, a path per unit (or detected channel) on top of them, the event lines and
  TTL rows, the scale bar and the axes; the artifact shading is left out. From a script:
  `EphysTraceViewer.exportSVG(file)` and `exportFigure()`; `UnitFootprint` turns the footprint on.
- Dataset browser: tags are edited where they are filtered. A click on a **Tags** cell opens the tag window (the
  pipeline app's `TagDialog`) on that dataset; the table's right-click menu has **Edit tags...** (the rows selected)
  and **Edit tags (ticked)...**, which add tags to all of them or remove tags from all of them. **OK** writes the new
  sets into the datasets' manifests, and the table, the tag filter and the loaded sources follow. From a script:
  `B.editTags(KEYS)` and `B.setTags(KEYS, Set=, Add=, Remove=)`; `OnChange` gets `"tags"`.
- `writeManifestTags(target, tags)`: a dataset's tags written into its manifest (a file, a folder or a dataset), only
  `tags` and `updated` spliced into the file's text, so outputs without their recording can be tagged.
  `addToManifest` and it share the splice (`pipeline/private/setJsonMember.m`, `manifestOf.m`).
  `TagDialog.describe(R, LABELS)` words what an OK did, for both apps' status lines.

- PSTH smoothed line: `options.smoothLine.legend` (true by default) shows or hides the line's legend entry,
  *Smoothed (SD 25 ms)*; the Figures editor's **Smoothed line** row has a **Legend** box for it.
- Analysis app, Figures tab: Arrange's align bar. While Arrange is on, a bar in the template controls' place above
  the preview lines the selected panels up (left edges, centers, right edges, tops, middles, bottoms) or spaces them
  evenly across or up the page (a column or row of a grid moves as one), each one step of Undo. **Align** picks what
  lines up: the panels' boxes, their axes as laid out, or their axes with their labels (equal white space); **to**
  the selection, the first selected panel or the page; **Gap** an even gap (blank) or a set one, in the Panels
  section's units. The choices are preferences. See
  [Lining panels up](documentation/EphysFigGenApp.md#lining-panels-up-and-spacing-them-evenly). The arithmetic is
  the new public `figureAlign`, which works through the layout's own rules (`figurePlace`) for the axes and labels.
- Tools: `tools/benchFigGenUI.m`, run by `tools/Bench-FigGen.ps1` on a hidden desktop, times the Figures tab's
  selects, Arrange drags, releases and edits for developers.
- Figures: trial-measure panels, one number per trial. A trials layer's measure (a delay between two events, an
  interval's duration, a count of events or a trial parameter) is grouped by trial group, parameter, session or layer,
  summarized, tested and drawn as a distribution, a histogram or a scatter, and its values go to a spreadsheet or a
  script. See [EphysAnalysisConfig](documentation/EphysAnalysisConfig.md#trial-measures),
  [EphysAnalysis](documentation/EphysAnalysis.md#trial-measures),
  [EphysFigGenApp](documentation/EphysFigGenApp.md#the-trial-measure-window) and the guide's [Compare a time per trial
  across groups](documentation/analysis-app-guide.md#compare-a-time-per-trial-across-groups). The layer's `measure`
  and `xMeasure` fields are under Changed.
  - Three panel types over one number per trial, `trialDist` (*Trial distribution*), `trialHist` (*Trial histogram*)
    and `trialScatter` (*Trial scatter*), `EphysAnalysisConfig.TrialPanelTypes`, with their options (categories and
    series by trial group, parameter, session or layer; summary and error; group tests, pairs, adjustment and
    `testAlpha`, the significance level (`alpha` is the opacity of a histogram's bars and a scatter's points);
    display, bins, fits, correlation, marginal histograms, log scales), templates (*Dist trials*, ...), validate
    rules, the constants `TrialMeasureKinds`, `TrialGroupings`, `TrialTests` and `TrialFits`, and the label variables
    `{Measure}` and `{MeasureX}`. A trial measure (`kind` delay, duration, count or param; `from`, `to`, `direction`,
    `maxGapSec`, `param`, `unit`, `label`) is named by the new `trialMeasureLabel` ("Stim onset → Platform offset
    (ms)").
  - `trialMeasure(src, m, mask)`, one number per trial from its events or parameters: the delay from an event A to the
    first (last, n-th, every) event B after or before it, found as a stop event is (so its delays are
    `eventLatency`'s), dropped beyond `maxGapSec`; how long A's interval lasts; how many B events follow A up to the
    trial's end; or a numeric trial column. Values in ms (or s), with the drops counted (`nNoB`, `nNoValue`); errors
    `trialMeasure:NoValues`, `:NoParam`, `:BadParam`. The trial panels' statistics (`trialStats`): per category and
    series n, mean or median with its error band, quartiles; group tests (`ranksum` / `kruskalwallis`, or `ttest2` /
    `anova1`) with pairwise tests adjusted by `pAdjust`, starred, and significant below the panel's `testAlpha`;
    linear, polynomial and moving fits with 95% bands and Pearson or Spearman correlations, in log10 units on a log
    axis. Suite `test_TrialMeasure`.
  - Drawing: a distribution puts its categories along x and the series side by side, as a swarm, boxes, violins
    (`violinplot`, R2024b and later), jittered points or a line of the summaries, with a summary mark +/- its error;
    the significant pairs (or all) bracketed with stars, stacked so none overlap, and the omnibus test in a corner, a
    line per series in its color. A histogram draws bars, an outline or the ECDF on one set of bins (automatic, a
    count or a width; log-spaced on a log axis) with a line at each series' summary. A scatter draws its points, each
    series' fit over its 95% band and its correlation in the legend, and with `marginals` histograms of x and y in two
    strips flush with the plot, their limits linked: a draw function may now return `extraLayout` (`figDrawResult`),
    which `renderFigure`, `figureLayout` and `figurePlace` follow to split a panel's box. Log axes (values at or below
    0 left out and counted). New aesthetics roles `distPoints`, `distBox`, `distViolin`, `distSummary`, `distLine`,
    `sigBracket`, `sigText`, `statText`, `histBar`, `histLine`, `histSummary`, `scatterPoints`, `fitLine`, `fitBand`
    and `marginalBar` (with their editor settings, `figureRoleSettings`; a design captures its palette from the
    points, boxes and bars). Data tips name a point's trial, trial group, category and parameters, and a bracket's
    test. The caption says what each trial panel draws and tests.
  - `TrialDataExport`, the trial panels' values as one table (`valuesTable`: figure, panel, layer, measure, dataset,
    session, trial, group, category, series, value, x, tA, tB and the trial parameters), as tab-separated text
    (`tableText`, `copy`) or a CSV file (`export`); the analysis app's (and any visible figure's) right-click menu of
    a trial panel has **Copy data table** and **Export data (CSV)...** (`attach`). A session
    figure's data file gains a `values` table of the merged figures' trial values (`resultsTable`, an `observation`
    column first).
  - In the analysis app's Figures tab: a trials layer's **Measure** row (a trial scatter's **X measure** too) names
    its measure, and **Edit...** opens the modal **Trial measure** window: the kind, A's and B's event rows as the
    Alignment tab has them (sequences included), the direction, the gap, the parameter, the unit and the label, its
    automatic name shown as you edit; **OK** is one undo step (*Trial measure*). The Options section has the trial
    panels' rows (**Categories**, **Series**, **Summary** with the **Error** row, **Test**, **P adjustment**, **Show
    tests**, a distribution's **Display**, **Points** and **Show**, a histogram's **Draw as**, **Bins** and
    **Opacity**, a scatter's **Fit**, **Correlation** and **Marginals**, **Scales (x, y)**, **X limits**), those a
    value does not use grayed out. Panel alignment shows a trial panel its trial selection alone. The New panel window
    gives the trial panels the measure's **Measure** (kind), **From (A)**, **To (B)** and **Parameter** and their
    display (`onNewPanel(Measure=...)` for scripts). The epoch diagram drops its leftover `behavior` lines.
  - Session figures: the trial panels are merged across sessions (`combineSessions` kinds `trialDist`, `trialHist`,
    `trialScatter`): every session's per-trial values in one table, each in its series (the sessions under
    `trialGroups "pool"`, a figure per trial group under `"each"`, session x trial group under `"combine"`), and
    `figureSessionCompute` makes the categories, series and tests again over the merged values, so the `"session"`
    grouping has the sessions as its levels.
  - Reports: a figure with trial panels says in its caption what each measures, how it groups, summarizes and tests
    (`figureCaption`), and `figureCaption(..., Results=)` appends their statistics; the runner and the standalone
    script pass each figure's computed result. The new `trialStatsText(F)` writes them, a line per trial panel: each
    category's center ± error and n, the overall p, the pairs' adjusted p with stars, a scatter's r and fit R², and
    the values left out.
- Figures: a PSTH's smoothed line. `options.smoothLine` (`enabled`, `smoothSec`: a Gaussian SD, 0.025 s by default)
  draws a line over each trial group's trace, the PSTH smoothed on its own from the unsmoothed bins, so
  `bins.SmoothSec` smooths the histogram alone and neither changes the other; stacked, in each row; role
  `smoothLine`, with a legend entry *Smoothed (SD 25 ms)*. A change of it only redraws. `spikePSTH` returns
  `R.rateUnsmoothed` (the rate without `SmoothSec`), which `combineSessions` merges. Analysis app: the PSTH's
  **Smoothed line** row (**Draw**, **SD (ms)**).
- Pipeline app, Project tab: **Copy manifests** in the Tools panel puts the manifest files of its datasets (the active
  one, or the ticked ones) on the clipboard as files, to paste into a folder, an e-mail or a chat, and lists in a
  message the files the clipboard holds and any not copied (`copyFilesToClipboard`, Windows).
- Pipeline app, Probe tab: **Apply to ticked datasets**, next to **Exclude channels**, gives every dataset ticked in the
  Project table the field's channel list and saves it in their manifests (the field alone edits the active dataset).
  The Artifacts tab has the same button under **Bad**: the ticked datasets take the Bad list as their bad channels,
  set by hand.
- Figures: label variables. A figure's title, a panel's title, X and Y axis labels and note, and a layer's name
  (the legend) may name variables in braces, filled in for each figure drawn: `"Time (s) re {Line} {Edge}"`,
  `"{Response} trials"`, `"{Unit}"`, `"n = {Epochs}"`. 24 variables, by topic: alignment (`Line`, `Edge`, `Event`,
  `Window`), trials (`Response`, `Filter`, `GroupBy`, `Group`, `Epochs`), the observation (`Unit`, `Observation`,
  `Channel`, `Shank`, `Depth`), the data (`Name`, `Subject`, `Sessions`) and the figure (`Figure`, `Panel`, `Bin`,
  `Smooth`, `Measure`, `MeasureX`, `Date`); each panel takes its own alignment and trial selection's values. `figureLabelVariables` lists
  them and gives their values, `figureFileName(text, V, Kind="label")` fills a text; `renderFigure` and
  `renderProbeFigure` fill the texts (a TeX note's values escaped); a name in braces that is no variable is drawn
  as typed and Validate warns of it (*did you mean {Line}?*). A title naming `{Unit}` or `{Observation}` keeps the
  top-left panel from naming the observation; one naming `{Group}` gets no `· <group>`. The report's headings
  and captions fill the figure's variables and leave the observation's as `<Unit>`. Figure results carry
  `subject`. In the analysis app a **{x}** button beside each of these fields opens a menu of the variables by
  topic with their values on the preview, adding the one picked as one undo step; **Help → Label variables**
  lists them all with their values (a row clicked copies it); the right-click **Edit label text...** starts
  from the text as typed and has an **Insert a variable...** list.
- Figures: free panel placement, Arrange. The preview's **Arrange** button on the Figures tab puts a box over the preview
  for each panel at its rect (`syncArrangeOverlay`; `images.roi.Rectangle`, so it needs the Image Processing
  Toolbox). Drag a box to move its panel, a handle to resize it: it snaps, within 6 px, to the other panels' edges
  (aligned or flush), their centers and the page's, the page's edges, an equal spacing and (resizing) an equal
  size, else to the snap step's grid; **Alt** held, no snapping. Magenta smart guides show what lines up, the
  distances to the neighbors and the page's edges in the Panels section's units, equal spacing (*= 0.50 cm*) and
  size (*= raster_1*), and a readout of the place and size. The panel's plots move along with its box during the
  drag (shifted or scaled, nothing laid out). The figure takes the rect on release, one undo step (*Move panel*,
  *Resize panel*), and the preview is laid out at the new rects whatever Auto and the time a preview takes, out of
  date or not (`renderFigure` `LayoutOnly=true`, new, lays a kept drawing out at a spec's rects and draws
  nothing); a move that changes the time stack or the top-left panel is drawn again with Auto on and a quick
  preview, else the preview is marked out of date (*Laid out; press Preview ...*). Arrange switched off with Auto
  on draws the preview again, whatever the time it takes. Escape during a drag puts the box and the plots back. After a click on the preview the arrow keys
  nudge the selected panel by the snap step (Shift: ten, Ctrl: one preview pixel, Alt: resize its right or top
  edge), a burst of presses one undo step. **Set corners** (the Panels section, a box's right-click menu) and New
  panel's *Draw it on the preview (two clicks)* place a panel, or a saved figure's block, by two corner clicks
  (Escape or a click off the page cancels). A legend floating in free space gets a dashed box: dragged, or
  *Make it a legend panel here*, it becomes a legend panel at that place. A box's right-click menu has Set corners,
  Bring forward, Send back and Remove panel. While Arrange is on the selected panel's outline gives way to its blue
  box and the plot's data tips and right-click editors wait; another figure not drawn, or a probe figure, gets no
  boxes and the status bar says why.
- Figures, Arrange: several panels at once. Shift+click on a box adds its panel to the selection (or takes it out;
  the editor's panel is the last one clicked); a drag of any selected box moves them all by the same amount, a
  resize changes every one's width and height alike about the same edges, the arrow keys nudge them all (one undo
  step, *Move panels* / *Resize panels*), Escape puts them all back, and a box's Remove panel removes them all
  (*Remove panels*). A plain click selects one panel alone; Arrange off, another figure or a panel added or removed
  ends the selection. `PlotAesthetics` (its components, the looks it applies, the right-click menus and
  `scaleSizes`) leaves out axes with `HandleVisibility` `"off"`, such as Arrange's overlay, so a preview drawn while
  Arrange is on keeps the boxes' own menus and sizes.
- Figures: free panel placement, scripting. `EphysAnalysisConfig.placePanel(fig, panel, where, anchorId, rect)` places a panel in the page's largest free
  space (`"free"`, the default), in the far half of an anchor panel's rect (`"below"`, `"above"`, `"left"`,
  `"right"`) or at a rect; `placeBlock` places a figure's panels as one block the same ways, mapped into the target
  rect; `orderPanel` brings a panel forward or sends it back; `freeRect`, `rectOverlaps` and `panelOrder` read the
  rects; `removePanel` moves nothing else. Constants `BoxesMeans`, `RectUnits`, `RectTol`. New helpers
  `figureRectConvert` (places between normalized, %, cm, in and px) and `figureNeighbors` (shared extents, gaps,
  and which rects touch which).
- Figures: free panel placement, the legend panel. Panel type `legend` ("The figure's legend in a panel of its own"): no layers, options `orientation`, `align`,
  `valign` and `columns`; at most one per figure. `renderFigure` hides its axes (`legendHost`) and lays the figure's
  legend out in it.
- The unit correlation panel's `detrend` option (default `true`, as `unitCorrelation`'s `Detrend`) and its
  **Detrend over the session** box in the figures editor.
- `S_EphysDatasetBrowserToNeuroGLM.m` models the trial's response: a kernel per response word on `opts.responseEvents`
  (`response_time__Hit`, `response_time__Miss`, ...), with `response_time` the moment of the response (the response
  window's onset + `RespLatency` on Hit and FA trials, the trial's offset on Miss and CR trials) and its kernels reaching
  `opts.acausalMs` (1000 ms) before it. `sessionDataNeuroGLM` adds the word as the value `response` and, with
  `ResponseLine=`, the event; `NeuroGLMExport.designSpec` takes `AcausalMs=` and several `GroupBy` variables, each
  splitting its own events, and `dspec.groupLevels` is now a cell with one element per variable. See
  [From the EphysDatasetBrowser](documentation/NeuroGLMExport.md#from-the-ephysdatasetbrowser).
- Manifest viewer: a **Flow chart** tab draws how a dataset's outputs were made, from its manifest, with four levels of
  detail: the major steps, the files written, the key settings and every parameter's value, drawn from top to bottom or
  from left to right. No box overlaps another, no arrow runs through one, and a saved page keeps all of it. In a script: the new `PipelineDiagram.manifest`. See
  [Flow chart](documentation/ManifestViewerApp.md#flow-chart).
- Pipeline app: the **Diagram** tab's new **Direction** draws either view from top to bottom or from left to right (a
  preference; `Direction="horizontal"` on `PipelineDiagram.overview` and `.detail`). See
  [Diagram](documentation/EphysPipelineApp.md#diagram).
- `addToManifest(target, S, Name=Value, ...)` adds your own fields from a script to a dataset's manifest, in a new
  `custom` block, from a struct, `Name=Value` pairs or both; `target` is a dataset, an array of datasets, a folder or
  the file. `writeManifest` keeps the block. See
  [Dataset manifest](documentation/EphysDataset.md#dataset-manifest).
- The `S_EphysDatasetBrowserTo*.m` scripts (FieldTrip, Chronux, NeuroGLM, mTRF, iCSD, kCSD) note what they did in the manifest
  of each dataset they processed, in `custom.browser_<tool>`: the time, epochs or sessions and the script's settings
  (the new `EphysDatasetBrowser.noteInManifest`, which calls `addToManifest`). Their settings now live in one struct, `opts`
  (`opts.outDir`, `opts.tapers`, ...), and the whole struct is noted. Because the manifest counts
  in a dataset's cache stamp, the next **Compute** works those datasets out again. See
  [Noting a script's work in the manifests](documentation/EphysDatasetBrowser.md#noting-a-scripts-work-in-the-manifests).
- `S_EphysDatasetBrowserToNeuroGLM.m` fits a dataset's units in parallel: `opts.workers` (4 by default, 0 = one after the other)
  process workers, fewer when memory is short (the new `NeuroGLMExport.fitUnits` and `fitWorkers`). The results are the
  same, in unit order; the per-unit lines print as the fits finish. The browser's progress strip follows the units and
  its **Cancel** stops the fits; each dataset is saved to `opts.outDir` as it finishes.
- Dataset browser: **Epochs per group** (under the **Trials** tab; `B.showGroupCounts()`) opens a window that counts
  one dataset's epochs by group as **Compute** cuts them: the analysis app's Alignment-tab bars (a bar per group, e.g.
  per depth, in its color with its count on top, and **Show the epochs Pairing and Artifacts exclude**) and a table of
  each group's trials and epochs. It follows every settings edit and row click. The window is the new
  `EpochGroupCounts`; the Alignment tab now draws its bars with `EpochGroupCounts`' static methods. See
  [Epochs per group](documentation/EphysDatasetBrowser.md#epochs-per-group).
- Several kinds of data at once in the dataset browser: **Data** is a box per kind (`units`, `detected`, `LFP`,
  `MUA`, `SPIKE`, `AUX`), and `epochMatrixSettings`' `data` a string row. **Compute** computes each kind on its
  own (`epochMatrixSettings(S, Kind=K)`, cached per kind) into `B.Results`, by kind; `B.Result` stays the first
  kind's. **Load whole sessions** gives an entry per dataset and kind in `B.Sessions` (`sessionData` returns one
  per kind, leaving out a kind the dataset lacks). The Channels tab is one pick for every probe kind; AUX among
  other kinds keeps all its columns and Magnitude is AUX's. The Cached column, the summary and the exported
  script follow every kind. The result file is version 2 (`results` in place of `result`); a version 1 file's
  result is not read. `epochMatrixSettings:SeveralData` when a cache identity is asked of several kinds (so
  `epochMatrix` given several). The exported script now writes a `data` other than the default (it was left
  out). `S_EphysDatasetBrowserToNeuroGLM.m` takes `withSignal` from `B.Sessions` when that signal was loaded too.

- Current source density connectors for the dataset browser: `laminarColumns` finds the laminar profiles of a
  channel table (a staggered shank merges into one profile, a true two-column shank separates, `"2d"` keeps a
  shank's layout; depths in mm below the top channel), `epochMatrixCSD` and `sessionDataCSD` arrange a signal
  result's epochs or whole sessions' kept trials along them (the evoked potential per group in V, every epoch,
  the whole signal); `icsdEstimate` runs the iCSD toolbox's spline, delta, step and standard methods (Pettersen
  et al. 2006; delta and step refuse unequal spacing), `kcsdEstimate` runs kCSD-python's KCSD1D /
  KCSD2D in a Python with `kcsd` through `kcsd_estimate.py` (`.npz` in and out; `R` and `lambda` cross-validated
  or by L-curve; the fitted potentials back), both in uA/mm^3. The post-processing scripts
  `S_EphysDatasetBrowserToICSD.m` and `S_EphysDatasetBrowserToKCSD.m` estimate and draw them per group and shank;
  `test_CSDEstimate` and `test_EphysDatasetBrowser`'s `csdOfEpochsAndSessions` check them;
  [CSDEstimate.md](documentation/CSDEstimate.md) documents them.

- FieldTrip spikes from the dataset browser: `epochMatrixFieldTrip` turns a spike result's epochs into
  `ft_datatype_spike` structures cut into trials (`time`, `trial`, `trialtime`, `trialinfo`; timestamps on the
  recording with `Fs=`), and `sessionDataFieldTrip` whole spike sessions into timestamped spike structures with a
  `cfg.trl` for `ft_spike_maketrials`; new general builders `FieldTripExport.spikeTimes` and `.spikeTrials`. The
  post-processing script `S_DatasetBrowserLFPToFieldTrip.m` is now `S_EphysDatasetBrowserToFieldTrip.m` and handles
  signals and spikes (a raster and PSTH per group for spikes). `sessionDataFieldTrip:NoSignal` is now
  `sessionDataFieldTrip:NoData`.
- Dataset browser: its post-processing scripts (`S_EphysDatasetBrowser*.m`) moved from `analysis/scripts` to their own
  folder, `analysis/browser_scripts`. Every script there is always listed, first, found again at each start, and
  cannot be taken off the list (`EphysDatasetBrowser:BundledScript`); **+** and **−** add and remove scripts from
  elsewhere, and the `Scripts` preference keeps only those.

- neuroGLM connector: `NeuroGLMExport` (`experiment`, `designSpec`, `fit`, `predict`) hands trials to the
  [neuroGLM](https://github.com/pillowlab/neuroGLM) toolbox (Park, Meister, Huk & Pillow 2014) and fits its Poisson
  GLM, by neuroGLM's own `matRegress` route (`fminunc`, a ridge prior with the paper's evidence optimization) or by
  `glmfit`; `sessionDataNeuroGLM` builds the experiment from a dataset browser whole session (a trial per
  kept trial, every digital line's edges as events, the trial parameters and group as values, optionally a signal as
  a continuous covariate); the post-processing script `S_EphysDatasetBrowserToNeuroGLM.m` fits every unit of each dataset and
  draws the kernels, held-out trials and PSTHs. See [NeuroGLMExport](documentation/NeuroGLMExport.md).
- mTRF-Toolbox connector: `mTRFExport` (`resample`, `envelope`, `pulses`, `lines`, `trials`, `segments`, `package`,
  `lagSamples`) prepares stimulus / response pairs for the [mTRF-Toolbox](https://github.com/mickcrosse/mTRF-Toolbox)
  (Crosse et al. 2016: temporal response functions and decoders by ridge regression over time-lagged inputs);
  `epochMatrixMTRF` makes a trial per epoch of a browser result (an impulse of unit area on the event, so the TRF is the
  evoked mean), `sessionDataMTRF` the whole sessions (the signal or binned spike trains resampled; a digital line's
  pulses, a trial parameter, an AUX channel's envelope or a function as the stimulus; artifact-free pieces or the kept
  trials as the folds); the post-processing script `S_EphysDatasetBrowserToMTRF.m` cross-validates, trains, tests and plots
  a TRF and a decoder. See [mTRFExport](documentation/mTRFExport.md).
- Dataset browser: a **Help** menu with the wiki page, the documentation home and **About EphysDatasetBrowser** (the
  version and git commit of the code, the last commits of the browser's files, the result file's and the cache's
  versions, what is loaded; `B.aboutText()`). `showAbout` takes optional detail lines.
- Dataset browser: **File > Export compute script...** (`B.exportScript(file)`) writes the least code that computes
  the current settings on the ticked datasets without the window or the browser: an `EphysAnalysisConfig` with the
  ticked keys, `epochMatrixSettings` with only the settings that differ from the defaults (the trials are its
  `selection`), and `epochMatrix`. See [Export a script](documentation/EphysDatasetBrowser.md#export-a-script).
- Pipeline: **Leave out bad channels** (Artifacts tab, `Artifacts.ExcludeBadChannels`, off by default) leaves each
  dataset's bad channels out of every step that works on the signals, before any of them: the common reference,
  artifact detection, spike detection, the sorter (dropped from its chanMap; they stay in the `.bin`) and the Signals
  step, so the exports. A bad channel's noise floor lies outside the common reference's *Good noise* band
  (`Reference.BadLow` / `BadHigh`); a run suggests them for a dataset whose list was never set
  (`EphysDataset.prepareBadChannels`), and **Suggest** or the *Bad* field set them by hand. The list is the
  dataset's `BadChannels`, kept in the manifest's new `bad_channels` block. See
  [Bad channels](documentation/EphysDataset.md#bad-channels).
- Pipeline app, Artifacts tab: the viewer draws bad channels (and the Probe tab's exclusions) light gray, labeled
  *(bad)* / *(excluded)*, with a legend entry saying whether they are left out; the preview's per-channel table grays
  their rows. Right-click a lane to mark its channel bad or not, or to toggle **Leave out bad channels**.

- Reports: **Per page** (`Report.FiguresPerPage`, 1 to 16; default 1, as before) puts several figure pages on one
  sheet of `Report.PageSize` (`"letter"` or `"a4"`) and `Report.PageOrientation` (`"auto"`, `"portrait"`,
  `"landscape"`). A figure's pages, or with `Order "unit"` an observation's, stay on one sheet when they fit, and a
  figure with more pages than a sheet holds is spread evenly over its own sheets. The new `reportPageLayout` lays out
  each sheet: it picks the rows and orientation that draw the pages largest, draws every page at one scale, and never
  enlarges a page. The PDF tiles the pages as vector forms (PDFBox), and its *Pages by observation* counts sheets. The
  HTML sets the same pages side by side as tiles. `reportImage`'s struct gains `sizeCm`, the drawn page's size. See
  [Figures per page](documentation/EphysAnalysisConfig.md#figures-per-page).
- Analysis figures: *probe figures*. A figure with `probe.enabled` (`defaults("FigureProbe")`, the new `probe` block
  after `sessions`) is drawn once per unit or channel as a small tile at its site on the probe, every tile on one page
  per dataset. The `schematic` layout puts each shank in a column and the sites in rows; the `physical` layout places
  the tiles by their µm and keeps them apart by `nudge`, `lanes`, `shrink` or `allow`. `shanks`, `channels`,
  `depthRange`, `maxTiles` and `maxPerSite` choose the tiles. `sharedY` puts each panel on one y range, and a
  bottom-left scale tile keeps the labels. `figureProbeTiles` picks the tiles, `figureProbeCompute` and
  `EphysAnalysisRunner.computeProbeFigure` compute every tile with the shared steps computed once, and
  `renderFigure` draws the page with the new `renderProbeFigure`. A run writes one page per dataset (`{Unit}`
  `probe`), and the scripts do the same. `cfg.isProbeFigure`, `cfg.probeFigureIds` and validate's
  `<figure>.probe.<field>` rules come with it. The app's Figures tab has a **Probe layout** section and draws the
  preview tile by tile, with Cancel. See [Probe figures](documentation/EphysAnalysisConfig.md#probe-figures).
- Dataset browser: `B.showRasters(row)` opens a window on one row of a
  result computed with **Keep single trials**: a unit's raster (a line of spikes per epoch) or a channel's epochs as an
  image, by group or by time, over the row's trace per group. **◀ Previous** / **Next ▶** and a list step through the
  rows; the window follows each new result and closes with the browser. `B.raster(row)`, the new
  `epochMatrixRaster(R, row)`, gives a script the same row: its epochs in the raster's order, each spike's time and
  line, the spike counts per bin of each epoch, or each epoch's trace. See
  [Trial rasters](documentation/EphysDatasetBrowser.md#trial-rasters).
- Dataset browser: opening it with a process pool already open sets **Workers** to that pool's size (the
  `Workers` option still wins).
- Dataset browser: **Keep single trials, not just averages** (above Compute; `epochMatrixSettings`' new `keepEpochs`) keeps every epoch
  before the average in `R.epochs`, one element per dataset: its epochs table `E` (with `resultGroup`, the group
  in `R.groupLabels`), its rows of `R`, and each row's spike times from the event with their epoch, or each epoch's
  signal trace `data(row, time, epoch)`. These parts are cached apart from those without epochs. The result file
  leaves `R.epochs` out because the kept parts already hold them, and a restore assembles them again. See
  [The result](documentation/EphysDatasetBrowser.md#the-result).
- Dataset browser: **Keep on top** (`B.OnTop`, remembered) holds the window above the other windows.
- Dataset browser: the settings form's **Event** and **Trials** tabs are the analysis app's own event, window and
  trial-selection controls (the new `AlignControls`, which the app now builds from too), so the browser sets every
  field of `ref` and `selection`: event **Sequence**s of any length in the app's *Event sequence* window (*followed
  by* / *not followed by*, **Align to**), **Scope**, **Offset**, **Length**, **Time range**, **Shift by**, the trial
  **Filter**, **Pairing**, two **Group by** parameters, **Max groups** and **Artifacts**. **Epoch Diagram** (and
  `B.showEpochs()`) shows how the settings cut the lists' dataset. The one-step **Then** row is gone. See
  [The settings form](documentation/EphysDatasetBrowser.md#the-settings-form).
- Dataset browser: **Normalize** (`none`, `subtract`, `ratio`, `percent`, `zscore`, `minmax`), **Baseline (s)** and
  *per row* / *per group* normalize each row of the result against its baseline window or to 0 to 1. A change
  normalizes the result in place and computes nothing. `epochMatrixSettings`' new `normalize` field does the same
  in `epochMatrix`, and the new `epochMatrixNormalize(R, N)` normalizes any result again, without stacking. The raw
  values stay in `R.raw`, and `R.labels` names the normalization. See
  [Normalization](documentation/EphysDatasetBrowser.md#normalization).
- Dataset browser: `EphysDatasetBrowser(root)` opens a window over a project's datasets. **Subject**, **Tags** and
  **Search** filter the table, **Use** ticks datasets, the **Settings** form sets the event, window, groups and
  **Data** (`units`, `detected`, `LFP`, `MUA`, `SPIKE`, `AUX`), and **Compute** gives one matrix over the ticked
  datasets, `R.data(row, time, group)`, with `R.rows`, `R.t`, `R.groupLabels` and the other fields of
  `epochMatrix`. A script waits for the window with `B.wait()` and reads `B.Result`, or runs headless
  (`setFilter`, `tickShown`, `compute`). A progress strip with **Cancel** serves the scan, the compute, `forEach` and
  a script's own loop (`progressStart`, `progressStep`, `checkCancel`, `progressFinish`). See
  [EphysDatasetBrowser](documentation/EphysDatasetBrowser.md#the-window).
- New `epochMatrix`, `epochMatrixSettings` (settings in JSON files, `epoch-matrix-settings`) and `DatasetRuns`: each
  dataset's part is kept and reused while the settings and a stamp of the dataset's output files (names, sizes,
  times: `outputsStamp`) are unchanged, so re-sorting a dataset computes it again and ticking one more dataset
  computes only that one. The browser keeps them, with its state and the result, in
  `<root>\EphysDatasetBrowser_results.mat`; `B.forEach(fn)` caches any per-dataset code the same way. See
  [The cache and the result file](documentation/EphysDatasetBrowser.md#the-cache-and-the-result-file) and
  [`forEach`](documentation/EphysDatasetBrowser.md#foreach).
- New `datasetFilter`, the subject, tag and text filter shared by the dataset browser and the analysis app's Data
  tab. See [The filter](documentation/EphysDatasetBrowser.md#the-filter).
- Analysis app, Data tab: a filter over the datasets table. **Subject:** (picked from the subjects in use, or several
  typed, comma-separated, with `*` / `?` wildcards) and **Tags:** (any of / all of the tags picked or typed) show only
  the datasets that pass both; a hidden dataset keeps its **Run** tick, and the line above says *showing k of n (m
  ticked hidden)*. **Tick shown only** ticks exactly the datasets shown; **Untick all** clears every tick. See
  [The filter](documentation/EphysFigGenApp.md#data-tab).
- Pipeline app: **File > Scan the project at startup** (a check item, on by default, remembered as the `AutoScan`
  preference) turns the startup scan of the reopened config's project off.
- Tags for new datasets. Pipeline app, Project tab, under **Scan**: **Tag new datasets:** with a field of tags and
  **Choose...** (the tag window, from the tags in use). Each dataset a scan finds for the first time (no manifest yet)
  gets those tags, written to its new manifest, so once only. Saved in the config (`Project.AutoTag`,
  `Project.NewDatasetTags`), so each project has its own; `EphysProject.refresh` takes them as `NewTags=` and its
  report gains a `New` column, and `EphysPipeline` and the standalone script pass them too. See
  [Tags for new datasets](documentation/EphysPipelineApp.md#tags-for-new-datasets).
- Tag datasets. A dataset holds up to 12 free-form tags (lowercase letters, digits, `-`, `_`, `.`; 1-50
  characters), kept sorted in its manifest's new `tags` array (`EphysDataset.Tags`); a manifest without the key has
  none, and tags that are not valid are dropped with a warning that the Scan alert shows. Tags are metadata only: no
  step reads them. New `TagSet` holds every rule (check, parse, add/remove, bulk edit with an all-or-nothing or skip
  policy at the limit, any/all filter, search, text in and out) and `TagDialog` edits one dataset or the ticked ones
  (add to all / remove from all, **If a dataset would exceed the limit:** *Cancel the whole edit* or *Skip that
  dataset*). Pipeline app, Project tab: a **Tags** column (click a cell to edit that dataset), a **Tags...** button
  and **Dataset > Tags...** for the ticked datasets, and a **Tags:** filter (any of / all of, plus a search, combined
  with AND). Tags reach `gatherMetadata`'s `Tags` column, the pipeline run record, the `.mat` exports' `export` /
  `conversion` blocks, the kCSD `meta`, the NWB `notes` and the manifest viewer; on the analysis side `src.tags`
  (`loadAnalysisSource`, `outputTags`), the analysis app's Data tab, the report (a Tags row in the Recording table,
  beside the star in HTML, in brackets in the PDF), `sessionTable`'s `tags` column (and the generated scripts) and
  the population tables (`population_units.csv`, `population.json`). Tables join tags with `;`, JSON and `.mat`
  carry the list. See [Dataset tags](documentation/EphysPipelineApp.md#dataset-tags) and
  [Tags](documentation/EphysDataset.md#tags).
- Report order. `Report.Order` (`"figure"`, the default and the order so far, | `"unit"`) arranges each dataset's
  part of the HTML and PDF reports: by figure, each figure with all its observations' pages together; by unit, an
  observation at a time (a unit, a channel, or the dataset for the figures of the dataset) under a heading of its
  label, with its pages of every figure in the figures' order (the HTML contents list the observations; the PDF's
  summary page lists each one's pages). `addReportFigure(Observations=)` keeps each page's observation for it.
  Export tab: **Order** in the report settings. See
  [Report order](documentation/EphysAnalysisConfig.md#report-order).
- A figure's first-spike latency, found once for all its panels, by one of three rules, and the unit's response
  onset by CUSUM. A figure's new `latency` block (`defaults("Latency")`) says how: `method` `"first"` (the first
  spike in the window, as before), `"surprise"` (the first burst whose Poisson surprise against the baseline rate
  passes `surprise`; Legendy & Salcman 1985) or `"poisson"` (the first spike at which the count since the window's
  start is improbable, p < `alpha`; Chase & Young 2007), the window `minSec`-`maxSec`, the baseline (before the
  event or a window of its own; the unit's rate or each trial's) and the onset's CUSUM (`cusumBinSec`,
  `cusumThreshold`, `cusumDrift`, `cusumSustainSec`: Page's one-sided cumulative sum of the PSTH over its baseline,
  Ellaway 1978). `figureCompute` takes them once per unit and alignment and hands them to every panel that reads
  them (`R.latency`, `R.onset`, `F.latency`), kept in the preview's cache: an edit of the block computes them again
  and no panel, and only the panels that read them are drawn again. New `responseOnset`; `firstSpikeLatency` gains
  `Method`, `Baseline`, `BaselineRate`, `Alpha`, `Surprise`, `MinSpikes`. A raster's or PSTH's new
  `options.onsetLine` (`"off"` | `"unit"` | `"groups"`) draws the onset as a dashed line (role `latencyOnset`, its
  data tip the onset). The window left a raster's `firstSpike` and a PSTH's `latencyBox` (their looks alone now)
  and the latency sort: it is the block's. Figures tab: a **First-spike latency** section (Figure supersection)
  edits the block; the raster's window is **First-spike marks...**, both panels gain **Onset line**. See
  [First-spike latency](documentation/EphysAnalysisConfig.md#first-spike-latency).
- Join the detection channels that hold one neuron. `UnitSelection.merge` (`enabled` false) makes
  `selectUnits(source "detected")` return one unit per group of channels of neighboring sites instead of one per
  channel: `groupDetected` joins two sites when the events of one leave the refractory gap (more than the
  Coincidence jitter, at most `refractoryMs`) empty next to the other's, against the count the `flankMs` lags
  predict (Poisson), and names the unit for its channel with the largest mean waveform, holding every spike of the
  group once. The unit table gains `nSites` and `sites`. Needs the Spikes step's Coincidence `"remove"` or `"tag"`.
  See [UnitSelection](documentation/EphysAnalysisConfig.md#unitselection).
- Sort rasters by first-spike latency, and show the trials in each PSTH group. `rasterSort "latency"` orders a
  raster's rows (and a heat map of trials') by each epoch's first spike, within the groups, ascending or
  descending, epochs with no spike in the window last; a raster reads its `firstSpike` window, else the event to
  the window's end. `rasterInto` now takes its order from `figEpochOrder`, which the heat map of trials and the
  event traces already used (a sort key the result lacks sorts in time order instead of erroring). A PSTH's new
  `options.trialCount` (`"off"` | `"text"` | `"legend"`) writes `n = 24` per group in the group's color (role
  `trialCount`; stacked: at each row's right end; heat map: beside each row) or appends ` (n = 24)` to the legend
  entries. Figures tab: **Sort rows by** offers *latency*, new **Trial count** row. See
  [First-spike latency](documentation/EphysAnalysisConfig.md#first-spike-latency) and
  [Trial counts](documentation/EphysAnalysisConfig.md#trial-counts).
- Figures tab: **a figure's page size.** A figure has a `size` (`defaults("Figure").size`: `source`
  `"export"` -- the Export tab's `FigureSizeCm`, taller for the rows as before -- or `"own"`, `width` x `height`
  in `units` `"px"` (pixels of the exported PNG, at the Export `Dpi`), `"in"` or `"cm"`, and `lock`, the editor's
  aspect-ratio lock). `figureExportSize(Export, F, spec)` gives the page in cm and `newExportFigure` draws every
  export on it (runs, Generate, Export preview, generated scripts). The editor's new **Size** row under **Title**
  is an editable drop-down (*Export tab size*, *700 x 800 px*, journal 1, 1.5 and 2 column, *Slide 16:9*,
  *Square*, *Fit preview*, or a typed `6 x 4 in`, `1200x800 px`, `15 x 10 cm`) with **Width x height**, a
  units box and **Lock ratio**. The preview is now the shape of the page, as large as fits and centered (the
  gray round it), with its fonts and lines scaled to the page, so it represents the export; a size edit is one
  undo step (*Size*) that shapes the preview and draws it again from the figure it holds, without computing.
  **Open in window** opens a figure of the page's shape at its true size. New functions `figureExportSize`,
  `figureSizePresets`, `figureSizeParse`, `figureSizeText`, `figureSizeConvert`; tests in `test_EphysAnalysisFigures`
  section 13 and `test_EphysFigGenApp` section 5o. See
  [The page a figure is exported on](documentation/EphysFigGenApp.md#the-page-a-figure-is-exported-on).
- Figures tab: **Ctrl+Click a panel** in the preview (or an **Open in window** figure) selects it in the figure
  editor and scrolls to its **Selected panel** section (`renderFigure(..., OnSelect=)`,
  `EphysFigGenApp.onFigurePanelClicked`). A Ctrl+Click reports the same button as a right-click, so it is told
  by the Ctrl key; the right-click menu is unchanged, and picking a panel is no edit (no undo step, no
  **Apply to figures** although Ctrl is held).
- Analysis app: **remembered panel options.** The options you set on a panel are remembered per panel type, a
  preference (`PanelOptions`), not the config: a new panel (New panel..., and so a figure's first from Add) starts
  from them over the type's defaults, the New panel window's key parameters too; panels you have, and configs, are
  never changed by them. Options naming one dataset's or figure's things are left out (a sort by an event, the
  group shown, a recording range); a sort, tuning parameter or series by a trial parameter is pre-filled only where
  the active dataset has it. **Edit > Reset panel options to defaults** (the selected panel, one undo step, and its
  type's remembered options forgotten) and **Edit > Forget remembered panel options**. `onNewPanel(Type=...)` takes
  `Remembered=true` for the same. See
  [Remembered panel options](documentation/EphysFigGenApp.md#remembered-panel-options).
- Analysis app: **a color swatch beside every color field** of the Figures editor and of the First-spike latency and
  Latency box plot windows; it shows the field's color and opens the color chooser (`uisetcolor`), the color picked
  written as `#rrggbb`, one named undo step. Names, codes and words such as *groups* can still be typed
  (`private/colorSwatch`; the app's `ColorPicker` property is the chooser). See
  [Picking a color](documentation/EphysFigGenApp.md#picking-a-color).
- First-spike latency on raster and PSTH panels. `firstSpikeLatency(R, Units=, MinSec=, MaxSec=)` finds each
  epoch's first spike at or after `MinSec` and at or before `MaxSec` (both included, s from the aligned event;
  NaN where none; `MaxSec` `Inf` = the window's end) in a `spikePSTH` result's raster rows, the very spikes the
  raster draws. A raster's new `options.firstSpike` (`defaults("FirstSpike")`: `enabled`, `minSec`, `maxSec`,
  `marker`, `size`, `color` "groups" or a color, `filled`) marks each epoch's first spike on its row, over the
  ticks, whatever the sort, `rasterByGroup` or a further block's band (role `firstSpike`, "First spike" in the
  legend, a data tip naming the trial). A PSTH's new `options.latencyBox` (`defaults("LatencyBox")`: `enabled`,
  `minSec`, `maxSec`, `color`, `lineStyle`, `lineWidth`, `boxHeight`, `fillAlpha`, `outlierMarker`,
  `outlierSize`) draws a box plot of the latencies per trial group (quartiles by `prctile`, the median,
  Tukey's whiskers, outliers) in a band of its own above the traces, or with `stack "groups"` in a lane above
  each row's range (outside the traces in every `yLimMode`) (roles `latencyBox`, `latencyMedian`, `latencyWhisker`, `latencyOutlier`; a data tip with the statistics
  and n); such a PSTH keeps its raster's rows. Both are off by default, validated while on, named in the
  figure's caption and drawn on rows merged across sessions. In the analysis app the raster's **First spike**
  row and the PSTH's **Latency box** row show a summary beside **First-spike latency...** and **Latency box
  plot...**, which open a modal window whose OK is one undo step (*First-spike latency*, *Latency box plot*).
  New suite `test_FirstSpikeLatency`. See
  [First-spike latency](documentation/EphysAnalysisConfig.md#first-spike-latency).
- Figures tab: **each figure keeps its own preview.** The preview has a container per figure (`syncFigureView`;
  uipanels stacked in one cell, the shown one visible, since a tab group's strip cannot be hidden reliably), so a
  figure switched away from keeps its drawing, badge, status line and *Figure:* pick, and switching back shows it
  without computing or drawing it again unless it is out of date (`figureViewKey`: its figure with the defaults it
  uses, the active dataset or the ticked ones, its observation and a scan count; then it is drawn as after an edit).
  The eight figures shown last keep theirs (`EphysFigGenApp.MaxFigureViews`), Remove frees a figure's container and
  another config drops them all. The tree drives it and marks it (`markFigureTree`): the figure shown bold, a preview
  out of date amber and italic, a failed one red, one not drawn gray; an edit marks only its own figure. The editor
  comes back as each figure left it: its sections and supersections open or collapsed, its scroll, its panel and
  layer (`saveFigureEditorState`, `restoreFigureEditorState`). A switch between drawn figures took about 2.5 s on the
  synthetic test project (a compute and a draw each time) and now about 1.6 s, the editor's own refresh being most
  of what is left. While a preview computes, another figure selected shows in the editor at once and in the preview
  when that one is drawn.
- Automatic y limits, one option on every panel type with `yLim` (PSTH, continuous, waveforms, rate, tuning,
  spectrum, coherence): `options.yLimMode` `"auto"` (each axis fits its data; in a stack each row fits itself,
  its top on the right axis) | `"rows"` (a stack's rows share one scale) | `"batch"` (one range for every
  observation of a run) | `"fixed"` (`yLim`). A run (`EphysAnalysisRunner.run`: Export **Run**, Figures
  **Generate**) measures a batch figure's every observation on every dataset first (`batchYLimits`,
  `figureYExtents`, `figureBatchYLim`; computed figures kept for their pages up to 512 MB) and draws every page at
  the union (`renderFigure(..., BatchYLim=)`, `r.BatchYLim`); session figures measure their matched observations;
  the standalone script writes the same measuring pass. Captions say `y shared across <n> observations`; the
  preview draws its own range and its status line says the run shares it. The editor's **Y limits** row is a
  drop-down (*Auto*, *Shared by rows*, *Shared by batch*, *Fixed*) beside the limits' field, open only for
  *Fixed*; Apply to all panels copies the mode. A migrated version 1 plot's `YLim` becomes `yLimMode "fixed"`.
- Stacks for every panel type that draws trial groups over one shared axis, in one vocabulary
  (`EphysAnalysisConfig.stackModes`): `options.stack` `"off"` | `"groups"` (a row per trial group, the first on
  top) on a PSTH, continuous, heat map (rows `"items"`: a block of units per group), tuning (a row per series),
  spectrum, spectrogram and coherence panel, and `"items"` (a row per channel) on a continuous panel;
  `options.stackSpacing` is the row step times the row height everywhere (default 1.1). Line rows (PSTH,
  continuous, spectrum, coherence, tuning) share `stackLayout`, `stackBaseLines` and `stackAxes`: a gray line
  per row, the groups' values on the left axis, each row's top on the right; image rows (spectrogram,
  coherogram: `drawImageStack`; heat map: `renderHeatmap(..., Stack=true)`) share the time axis and one color
  bar, each with its group's color strip (role `rasterBand`) and name. The editor's **Stack** row (a drop-down
  with its spacing) shows on every such type and hides, with the reason, where stacking makes no sense
  (raster, firing rate, waveforms, probe map, unit correlation, event traces); **Apply to all panels** and a
  type change carry the stack where the type takes its value. Data tips read stacked traces back through
  each row's `StackMap`. A raster keeps listing its groups in blocks, so it takes no stack.

- **Undo** and **Redo** tools on the analysis app's toolbar, after the File group (`undo.svg`, `redo.svg`): the Edit
  menu's items, named in their tooltips (*Undo Add panel (Ctrl+Z)*) and on and off with them (`refreshEditMenu` keeps
  both). Every undo step is named now: the event and sort sequence dialogs (*Event sequence*, *Sort sequence*), the
  overlay buttons (*Add overlay*, *Duplicate overlay*, *Remove overlay*), *Figure id*, *Automatic figure id*, *Panel span*,
  *Layer binding*, *Unit mapping file*, *Edit unit mapping*, *Pick datasets*, and the alignment edits and toggles
  (*Figure window*, *Panel event*, *Figure alignment from Defaults*...); `onConfigChanged("figure", "Name")` takes a
  string as the step's name.
- Figures: a raster panel's `options.tickColor` takes `"groups"` (each trial group's color, the default; it was
  `""`), as `options.backColor` does; the editor's ticks drop-down lists *groups* instead of a blank item. A new
  `options.tickWidth` (the Raster options' *Tick width* row; points, `0` = the plot design's width) sets the
  ticks' line width over the design's; Apply to all panels copies it with the other raster options.
- Axis sides for every panel at once, and axis edits from a panel's axes. Options' **Apply to all panels**
  (`EphysAnalysisConfig.adoptPanelOptions`) now also copies the panel's axis sides (`xSide`, `ySide`) to every
  other panel, of any type, and lists them with the changed fields; the label texts (`xLabel`, `yLabel`) stay
  each panel's own, like its title, and the button is on whenever the figure has another panel. An axis
  label's right-click menu gains **Move every panel's X axis to top** / *bottom* (**... Y axis to right** /
  *left*), one undoable step (*Every panel's axis side*), so a stack of time panels takes its one time axis to
  the top at once. The right-click menu of a panel's axes itself (the plot area) gains **Edit X label
  text...**, **Edit Y label text...**, **Move X axis to top**, **Move Y axis to right** and the every-panel
  moves, in the preview and in an **Open in window** figure, so a label the time stack hides can be set too
  (the status bar says the stack does not show it). renderFigure's `OnAxisEdit` (and
  `EphysFigGenApp.onFigureAxisEdited`) now takes a string row of panel ids. See
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- **Starred only** for figures (`observe.starred`, a checkbox in the Figures tab's Observations section): the
  preview's picker, < >, Generate, Export runs and scripts keep only the starred units of the sort in use, the
  starred channels (a detection channel by its recording channel) or a starred dataset, read from
  `<Name>_favorites.json` beside the data; a dataset with none is skipped (`no starred observation`). A session
  figure keeps a match starred on any of its sessions, drawn on all of them. `figureObservations` and
  `figureSessionObservations` gain a `starred` column (`figureObservations(..., Favorites=)` takes the stars in
  memory; `DatasetFavorites.observationStarred`), and `figureCaption` says how many observations are starred
  (*12 observations (sorted units; 3 starred)*) or *starred only*. The Favorites lists label a unit of an opened
  dataset with its class, channel and depth (*subj1_day1 · unit 12 · su · ch 5 · 850 µm*) and a channel with its
  depth, from what is already in memory (app property `DatasetUnits` replaces `DatasetUnitCounts`), and a figure
  across sessions marks its starred matches ★ in the picker. See
  [Favorites](documentation/EphysFigGenApp.md#favorites).

- Tests by section, and a local runner. `run_all_tests({'test_EphysFigGenApp:5i,5j'})` runs only those
  sections of a function-style suite that takes them (`TestSections`: `test_EphysFigGenApp`,
  `test_EphysPipelineApp`, `test_EphysAnalysisFigures`; a section declares what it needs, and every run
  prints each section's seconds), `ExcludeTag=` leaves tests out by tag (`Slow`: the copy schedule's Task
  Scheduler run, the real SpikeInterface sort, the process pool; `Benchmark`) and `ResultsCSV=` writes the
  results table. `tools\Run-Tests.ps1` runs suites or sections in a hidden MATLAB with a log, two test
  MATLABs at most, a timing ledger under `%LOCALAPPDATA%\ephys_analysis`, `-Each` (every section alone) and
  `-Select`, which runs what `.github/scripts/select_suites.py --worktree --sections --why --expect` prints
  for the uncommitted change (the selector now takes a working tree, names sections, says why and how long).
  The analysis app suite's Figures-tab sections draw the preview only where a check reads it instead of after
  every edit. See [Tests](documentation/README.md#tests).

- `removeLineNoise`: removes mains interference (`LineHz`, 60 Hz by default, and its `Harmonics`) by
  subtracting sinusoids refitted in every Hann window (`WindowSec`, 2 s, half overlapping) instead of
  filtering. The frequency is tracked window by window within `MaxDeviationHz` (0.25 Hz) of `LineHz`, from
  all channels together, and steadied by a running median (`SmoothWindows`); `Tracking` `"global"` /
  `"fixed"` and `PerChannel` are the alternatives. Amplitude and phase are each channel's own, and `Gate`
  (`"soft"`) scales each fit by its SNR over the background beside it, so a line-free channel or a broadband
  transient is left alone. It also takes `Exclude` rows, leaves `NaN` alone, and runs in pieces (`FirstRow`,
  `info.MarginRows`) with the same result as one run. It needs no toolbox and takes about 2 min per
  64-channel hour at 30 kHz. Not yet wired into a step. See
  [Line noise](documentation/EphysDataset.md#line-noise-removelinenoise).

- Spikes: one spike seen on neighboring sites, kept once. A detector reports a spike on every site it reaches;
  `detectSpikes` now takes `Coincidence` (`"remove"`, `"tag"`, `"none"`), `CoincidenceRadiusUm` (50 µm),
  `CoincidenceJitterMs` (0.5 ms) and `SitePositions`. Events on sites within the radius of each other (the true
  distance on the probe, `siteNeighbors`) whose troughs lie within the jitter are copies of one spike. Going
  from the deepest trough down, each spike keeps its largest copy (`"remove"`), or every copy is kept and
  numbered (`"tag"`: `info.eventId`, `info.primary`). Copies are found over the whole recording at once, so
  chunk joins play no part. The Spikes step has it on (`Spikes.Coincidence` `"remove"`). `spikesToMat` takes
  the sites from the dataset's probe (`ProbeFile`; the pipeline passes `probeFor`), and without one it keeps
  every copy with a warning; the run's result, the plan and `detected.detection.coincidence` say so. The
  Spikes tab has a **One spike on neighboring sites** section (mode, site radius, jitter), a **Copies**
  column in the preview, and **Neighbors...**, which opens a window (`SpikeNeighborsDialog`) drawing the
  active dataset's probe with each site's neighbors at the radius. The tab now says what Align decides: the
  sample that is each event's time and its waveform's center (*Save waveforms, centered on the trough*). See
  [Spikes](documentation/EphysPipelineApp.md#spikes) and [detectSpikes](documentation/EphysDataset.md#spike-detection).

- Analysis app: notes on a dataset, a channel or a sorted unit, kept beside the data in
  `<Name>_notes.json` in each dataset's output folder (the new `DatasetNotes` class), beside the stars. A
  **✎** button right of each star (Dataset on the Alignment and Figures tabs, Observation on the Figures tab)
  and a **✎** column in the Data tab open a little notepad (`NotePad`) that stays above the app and follows
  the active dataset or the observation as you pick and step, so you can write a line on each unit in turn;
  the note is written when you leave its box, save (Ctrl+S), move on or close it. Buttons with a note turn
  yellow with its first line in the tooltip, and noted items show **✎** in the drop-downs. **Search notes**
  on the toolbar (`NoteSearch`) searches every note of the scanned datasets as you type (every word, any
  case, over the dataset name, the item and the text); **Go to** or a double-click opens the note's dataset
  and picks its unit or channel for the preview, **Edit note** opens it in the notepad. A unit's note is
  recorded with its sort as a star is (`sortIdentity`, now shared by `DatasetFavorites`), so a new sort
  shows none of the old notes, which the search still finds. These are not phy's `cluster_notes.tsv` notes.
  See [Notes](documentation/EphysFigGenApp.md#notes), [the script API](documentation/EphysAnalysis.md#notes)
  and [the file](documentation/file-formats.md#notes-name_notesjson).

- Figures: sorted units and detected spikes in every spectral panel. A spectrogram panel now reads a spike
  layer too (**Reads** offers *units (sorted)* and *detected spikes* after the signals): `chronuxSpikeSpecgram`
  steps `mtspectrumpt` over the moving window on one window grid per epoch (Chronux's `mtspecgrampt` spans
  the first to the last spike, so its times would change from group to group), at `options.spikeFs` (new for
  spectrograms, the editor's **Spike rate (Hz)** row), with the same baselines, image and color bar as a
  signal's. A coherence panel drawn **Over time** now takes spike layers (it was a validation error):
  spike-field coherograms (`chronuxSpikeField` with `overTime`, Chronux's `cohgramcpt` on the field's samples)
  and unit-unit coherograms (`chronuxUnitCoherence` with `overTime`, `coherencypt` window by window), over
  the epochs or over a stretch of the recording, drawn as the signal coherogram is.

- Figures: an accelerometer's movement in the spectral panels. A fixed signal layer of a spectrum,
  spectrogram or coherence panel takes `aggregate` `"magnitude"` (the editor's **Aggregate** row, *their
  vector magnitude*): its channels become one item, sqrt(x² + y² + z²) at every sample, each channel's
  centered 2 s running mean taken out first (an axis's offset and gravity, the dynamic acceleration of
  VeDBA), so a coherence panel pairs the observed unit (or an LFP channel) with how much the animal moves,
  `u12 x magnitude of 3 AUX channels`. A coherence of two signals at different rates (AUX is at its own rate,
  the LFP at `LFP_Fs`) resamples the faster one to the slower one's rate (`resample`) instead of refusing
  them. `EphysAnalysisConfig.aggregates(type, source)` is the one list validate and the editor offer; a
  type change sets an aggregate the new type does not take to `"each"`.

- Figures tab: **Unit report**, a spot check of one unit. It draws every enabled figure of the active dataset
  (and the selected one, even when off) for the unit or channel picked over the preview only, as an HTML
  report in a new temporary folder that opens in the browser: no figure files, no session figures, the output
  folder untouched, cancelable from the progress dialog. A figure of the same data draws the unit itself; a
  figure of channels or detections draws what is on the unit's recording channel; a figure of the dataset, or
  one with nothing on that channel, is listed in the report as skipped with the reason, and the status bar
  says what was left out. Off for a figure across sessions. `EphysAnalysisRunner.run` and `runDataset` take
  `Observation=`, and `figureObservations(src, spec, Observation=)` returns the matching rows and why none
  matched.
- Analysis app: an **Edit** menu between File and Design with **Undo** (Ctrl+Z) and **Redo** (Ctrl+Y,
  Ctrl+Shift+Z) of the Figures tab's edits. The items name the edit (**Undo Add panel**, **Undo Bin (ms)**: a
  control's row label) and are grayed with nothing to undo, or off the Figures tab. Every edit of the figures
  is a step: the editor's controls, the arrangement, panel types, layers, the figure list (Add, Remove,
  Duplicate, Up / Down, Copy from..., the tree's check boxes), remembered looks and Pick...; quick edits of one
  field make one step. Only `Figures` is kept (`FigureEditHistory`, 100 steps), so an undo leaves the source,
  defaults, export and report settings as they are; the editor goes back to the figure and panel edited, the
  preview follows, and undoing back to the saved figures clears the title's `*`. A new edit drops the redo
  steps; opening or starting a config clears the history.
- Figures: each panel's own axis sides and label text, for every panel type. Panel fields `xLabel` and
  `yLabel` (`""` = automatic, the type's label) replace the labels drawn; `xSide` (`"bottom"` | `"top"`) and
  `ySide` (`"left"` | `"right"`) put the axis' ticks and label on that side (`renderFigure`'s `panelAxes`,
  once the type has drawn). A coherence panel's x axis on top goes on its magnitude, its phase strip
  dropping its tick labels; a stacked PSTH keeps its y axis on each side; a color bar outside on the side
  an axis moves to goes to the opposite side; the layout reserves the room on the new sides. A stack of
  time panels still tells the time once: a time panel with its x axis on top hides it under a matching time
  panel whose x axis is on top too, so a stack with every x axis on top is labeled at its top
  (`figureTimeStack`; a time label of the panel's own replaces `Time (s)`). Validate checks the sides. In
  the editor, the Selected panel section's **X axis** and **Y axis** rows (the label, blank = automatic,
  and the side; the y side grayed out on a stacked PSTH). Right-click a panel's x or y label in the
  preview, or in an **Open in window** figure, for **Edit label text...** and **Move to top** / **bottom**
  (x) or **Move to right** / **left** (y): renderFigure's new `OnAxisEdit` hands the edit to the app
  (`onFigureAxisEdited`), which commits it through the editor's path (`commitFigureEdit`); without one,
  the figure is drawn again with it. **Go to setting** on a label goes to the new rows.
- The pipeline app, the analysis app and the channel mapper start behind a small startup window (`AppSplash`,
  `pipeline/AppSplash.m`): the app's name, its version, the step under way (each tab built, the preferences,
  the config reopened, the scan with its dataset count, the first dataset loaded) and a progress bar whose
  steps are weighted by their measured times. The main window is built hidden and shows when it is ready,
  then the small one closes; on an error both close and the error goes on. On Windows it is a Windows Forms
  window, which paints without `drawnow` (a uifigure splash's redraws pushed the hidden window to the screen
  piece by piece and made the start a third slower); elsewhere a uifigure. Alerts raised while the app starts
  (`uialert` refuses a hidden figure) wait for the main window (`AppSplash.alert`), and the pipeline app's
  scan reports on the small window instead of its progress dialog. `Splash=false` starts without it, the
  default under `matlab -batch`. The manifest viewer and the probe designer open in under 3 s and have none.
- Pipeline app: the startup scans the reopened config's project when its root is there. A root on a network
  share (a `\\server` path or a mapped network drive) is first looked for in the background
  (`folderReachable`, `backgroundPool`): one that does not answer within 5 s is not scanned, nor is a root
  that is gone, and the status bar says why. A sorting queue kept for that root is offered once the window
  shows. The analysis app checks a config's network root the same way before its scan.
- Figures: a PSTH panel drawn as a heat map, `options.display` `"trace"` (bars or a line per trial group, the
  default) or `"heatmap"`: the unit's PSTH as one image, a row per trial group (the first on top, as a raster
  and a stacked PSTH list them), x the PSTH's bins, colored by its rate after measure, smoothing, baseline and
  normalize. The color scale spans that unit's rows only, never other units' (`options.cLim` fixes it; an
  auROC is on 0 to 1, its modulation window a bar over the image), in `options.colormap` (`""`: **Heat
  colors**, else the design's heat colormap; a name that is no colormap function is a validation warning).
  The rows are labeled with the groups' values, the y label names the group-by parameters and a color bar in
  the measure's unit is the scale (inside the axes when the panel shares its column with other time panels,
  as a heat map's). The zero line, stop latencies, event marks and the waveform inset are drawn over it;
  with several units or layers the first is drawn and the others are noted on the panel. Session figures,
  **Export code** and the exports draw it. In the editor, **Display** (PSTH options, and the New panel
  window) toggles it; a heat map shows **Colormap** and **Color limits** and hides **PSTH as**, **Fill**,
  **Stack** and **Y limits**. The heat map panel's `inTimeColumn` is now a shared helper.
- The dataset manifest holds every processing detail: a `processing` block with a record per output, made
  by its writer as it writes it (`EphysDataset.Processing`, restored by `applyManifest`): `artifacts` (the
  automatic detection), `bin`, `sorting`, `signals`, `spikes`, `behavior` and each export (`chronux`,
  `fieldtrip`, `epochs`, `kcsd`, `nwb`). Each names its file, when and in which pipeline run it was written,
  and every option it was made with, defaults and worked-out values included (`processingRecord`,
  `optionsRecord`: the sorter's whole settings.json, deriveSignals' `importOptions`, detectSpikes' options
  as run, which it now returns in `info.options`, ...), plus what was worked out on the way: the common
  reference applied (CAR, CMR or the weighted CAR, the channels it was taken over, the weighted CAR's
  settings and Q, the signals it was subtracted from), whether a sorter added its own (Kilosort4's
  `do_CAR`), the probe given, the artifact periods erased, the inputs an export read. The pipeline, the
  generated scripts and the Trials tab write the manifest after each detection and output. The spikes file
  records the reference detection ran on (`detected.reference`, `EphysDataset.referenceInfo`). The manifest
  viewer lists it all in a **Processing** section, with a warning for a sort referenced twice.
- Figures tab: right-click any part of the preview (or of an **Open in window** figure while the app is
  open) and pick **Go to setting**. It selects the part's panel, opens the supersection and section that
  hold the setting that controls it (the error band: **Show > Error**; a raster's stop dots: **Stop marks**;
  a tile title: **Title**; the legend: **Legend**), scrolls there, puts the keyboard focus in the control
  and highlights its label; a part with no setting of its own goes to Appearance. `figureRoleSettings`
  lists each role's candidate rows, the first the panel shows wins, and a row the panel hides says why in
  the status bar. `renderFigure` takes `OnGoto=` (role, panel id) for the menu item; without it the menu has none.
- Figures tab: the editor's fourteen sections stand under three collapsible **supersections**, FIGURE
  (Observations, Event reference, Epoch window, Trial selection, Sessions, Arrangement), PANEL (Panel,
  Panel alignment, Layers, Options, Text note, Overlays; its dark header names the selected panel) and LOOK
  (Appearance, Looks), reached with **Alt+1** to **Alt+3** and remembered (`FigureSupersectionsCollapsed`);
  the sections are built in that order, so **Tab** follows it, and their keys follow it: Observations
  Ctrl+1, Event reference 2, Epoch window 3, Trial selection 4, Arrangement 5, Panel 6, Panel alignment 7,
  Layers 8, Options 9, Text note 0 (a section's key opens its supersection too). A search field over the
  editor (**Ctrl+F**) finds a setting by its label or tooltip words, listed as *Supersection > Section >
  Row*; **Enter** or a click opens the supersection and section, scrolls there, focuses the control and
  highlights it, and a row the figure does not show says why in the status bar (*Bin (ms) is an option of
  PSTH, heat map and unit correlation panels ...*). The index is read from the rows as built
  (`figureSearchIndex`), so new rows join it. **Ctrl+]** / **Ctrl+[** step through the figure's panels,
  **Ctrl+Alt+arrows** move across its grid, **F6** / **Shift+F6** go from column to column, and the preview
  outlines the selected panel with a blue frame (`markFigurePanel`: preview only, moved without a redraw,
  following a resize). A **?** button (and **Help → Figures tab keys**) lists every key. See
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- **Open in window** on the Figures tab, under the preview: draws the figure as previewed into a regular MATLAB
  figure window of its own (`onOpenFigureWindow`; named *id: observation (dataset)*, the right-click
  aesthetics editor works there). An out-of-date preview is redrawn first; the window does not follow later edits.
- Figures: a panel's `box` (`"auto"` = the design's and the remembered looks', `"on"`, `"off"`), a row in the
  editor's Panel section for every panel type; `"on"` and `"off"` are set last in `renderFigure`, so they win
  over the design, the remembered looks and the figure's own aesthetics rules. A raster panel's
  `options.yTicks` (default `false`, the Raster options' *Show y ticks* row): the y axis shows no tick marks or
  epoch numbers unless it is on; the y label, and the names of a raster of several blocks, stay.
- Figures: a raster panel's `options.tickColor` (the ticks' color; `""` = black) and `options.backColor` (a
  background for every group's band and the axes; `""` = each group's pale band), the Raster options'
  *Colors* row. A color name or hex code; one that is not a color is a validation warning. With a background
  the legend lists no groups, since the bands no longer tell them apart.
- Figures: data tips that say what a point is. In a visible figure (the Figures tab's preview, or any
  window you draw with `renderFigure`) a tip names the panel's quantities with their units (*Time from
  Stim onset: 0.125 s*, *Rate: 42.1 Hz*), a heat map cell's value and row, a raster tick's trial, trial
  group and (optionally) trial parameters, the unit or channel, layer, panel, observation and dataset,
  instead of a bare X and Y. The new `FigureDataTips` reads them from the computed figure and the parts'
  tags (no compute added; new panel types get them too); `renderFigure` takes `DataTips="auto"`. The new
  `DataTipFieldsDialog` (right-click **Data tip fields...**, or the app's **Design** menu) picks the
  fields shown, a preference (group `FigureDataTips`) applied to the figures on screen at once. See
  [Data tips](documentation/EphysFigGenApp.md#figures-tab).
- Figures: automatic ids. A figure's new field `autoId` (default `true`) makes its id follow what it holds:
  its active panel types in grid order, then the data it draws, *Raster+PSTH units*, *Continuous LFP*,
  *Raster+PSTH+Continuous units+LFP* (`EphysAnalysisConfig.autoFigureId`, over `panelTypes`' new `Short`
  column), given whenever `Figures` is assigned (every edit, load) and made unique by the next free *(2)*,
  *(3)* (`nextFreeId`; compared as `{Plot}` writes ids); a figure keeps an id that still fits it, so an edit
  renames only the figure edited. An id given (`addFigure(..., Id=)`, an id typed in the app) is the
  figure's own (`autoId` false) and stays. New `cfg.duplicateFigure(id)`: the copy right after it as
  *&lt;id&gt; (n)*. The app's Id row has an **auto** box (the automatic id in gray; typing unticks it,
  ticking it goes back), and the app follows an automatic rename in what it keeps by id (the observation
  picked, the right-click editors' remembered looks, the Spacing window). See
  [Figure ids](documentation/EphysAnalysisConfig.md#figure-ids).
- The **New panel** window (Figures tab, **New panel...** in the Panels section, and after **Add**): a tile
  per panel type, each a small representative plot drawn by the type's real draw function (the new
  `analysis/icons/panels/<type>.png`, made by the new `tools/makePanelThumbnails`; a placeholder for a
  type without one), the panel's name and title, its place beside the selected panel and the type's key
  parameters (what it reads and the binding; a raster's sort, a PSTH's bins and measure, a continuous
  panel's display and error band, a heat map's rows, an event-trace panel's lines, a spectral panel's
  frequency range, ...). New `onNewPanel` (Type= and the choices as options for scripts and tests) and
  `private/newPanelDialog`. See [the New panel window](documentation/EphysFigGenApp.md#the-new-panel-window).

- Adaptive weighted CAR for the derived signals (Khorasani, Shalchyan & Daliri 2019, *Front. Neurosci.*
  13:350): each channel minus its own Kalman-tracked share of the plain CAR, so an artifact that reaches
  the channels at different strengths is removed from each. The new `weightedCAR` computes the shared
  gain once and runs each channel as a scalar loop, in place (about 8 s per channel-hour at 30 kHz).
  `deriveSignals` (and `toMat`, `intan2matlab`) takes `referenceMethod="weighted"` and `wcarOptions`
  (Order, Alpha1k, DriftPerSec, Q with NaN = automatic, HighpassHz, Estimate "prior" or "posterior").
  It applies to the signals `referenceSignals` names, even with `ArtifactConfig.Reference` `"none"`,
  and is reported as `info.reference.mode` `"wcar"` with `info.reference.wcar`. `prepareReference` and
  `referenceTrace` take `Mode=`. The pipeline config, the app and the Diagram tab take it as a common
  reference for every step (next bullet). See
  [Adaptive weighted CAR](documentation/EphysDataset.md#adaptive-weighted-car).
- The adaptive weighted CAR as the common reference of every step: `Reference.Mode` (and
  `ArtifactConfig.Reference`) `"wcar"`, so artifact detection, the noise level of the artifact fill, the
  sorting `.bin`, spike detection and the viewer read the weighted-CAR referenced recording, as the derived
  signals do. Kilosort4's `do_CAR` is then set false and a SpikeInterface sorter's own common reference is
  kept out (`runKilosort`, `runSpikeInterface`, `run_si.py`; the `.bin` sidecar's `reference.mode`
  `"wcar"`, with `reference.wcar`), so the recording is referenced once. The filter runs through the
  recording, so the new `EphysDataset.prepareWCAR` works its state out once per recording (a pass over every
  channel, about 8 s per channel-hour at 30 kHz, and one before it for an automatic `Q`, the samples
  `deriveSignals` takes), keeps it every 1 s and saves it as `<Name>_wcar.mat`; `readChunkUV` and
  `readWindowUV` run the filter from the checkpoint at or before each read, padding the read by the
  high-pass's memory (23 s on each side at 0.5 Hz), and give what one run over the whole recording gives,
  to about 1e-12 of the signal (exactly with `HighpassHz` 0), whatever the chunks or workers. The streaming
  entry points call it before any chunk is read; the pipeline's artifact detection, Sorting and Spikes steps
  report its passes as their progress and log `[reference]`. `weightedCAR` takes `Rows`, `Initial`,
  `StateRows` and `Output` and returns `info.final` and `info.states`, to run a recording in pieces.
  `ArtifactConfig` gets `ReferenceWCAR` (`EphysDataset.defaultWCAR`), which `deriveSignals`' `wcarOptions`
  now go over; `applyReference` and `referenceTrace` refuse `"wcar"`. The config's `Reference` section gets
  the `WCAR_*` fields (checked by `validate` with `Mode` `"wcar"`; `EphysPipelineConfig.wcarOptions`), and
  `Signals.ReferenceMethod` and `Signals.WCAR_*` are retired: a config saved with them loads with the
  `WCAR_*` fields moved to `Reference`, and `"weighted"` is reported in `LoadWarnings`, not applied. The
  Artifacts tab's reference drop-down gets *WCAR* and the WCAR parameters (moved from the Signals tab); the
  Diagram tab draws one *Adaptive weighted CAR* box with its parameters where the common reference goes. The
  artifact cache's fingerprint takes the WCAR options only with `"wcar"`, so the other caches stay valid.
  See [Streamed (prepareWCAR)](documentation/EphysDataset.md#streamed-preparewcar).

- Figures: panels of different types, drawn for one observation, in the analysis config. A new `Figures`
  list holds figures; each is a grid (rows and columns, relative sizes, spans) of panels, each of one of
  seven types (raster, PSTH, continuous signal, heat map, unit waveforms, probe map, unit
  correlation), and each panel draws one or more layers bound to a source (sorted units, detected spikes,
  an event line, an LFP, MUA, SPIKE or AUX extract). A layer either follows the observation
  (a sorted unit, a channel or the dataset, as the figure's `observe` block says) or is fixed to the units,
  channels or line it names, so a raster flush above its PSTH above the LFP of the same unit's channel,
  with the stimulus offset marked on every raster row, is one figure drawn for one unit at a time.
  `EphysAnalysisConfig` gets `Figures`, `addFigure`, `removeFigure`, `figureIndex`, `figureIds`,
  `enabledFigures` and `figureFor`, the tables `panelTypes`, `sourceCategories` and `figureTemplates`, and
  the grid editors `placePanel`, `removePanel` (which exactly undoes an add), `movePanel` and
  `figureCells`; Validate checks figures. `figureObservations` lists the units, channels or dataset a
  figure can be drawn for and `figureSkipReason` says why a figure or one of its layers cannot be
  computed; `EphysAnalysisRunner.computeFigure` computes one observation with no graphics, reading only
  that unit's spikes or channel's column, and can be canceled; `renderFigure` draws the result on one
  tiled layout with one time axis down a stack, one legend and the plot aesthetics editor (new roles
  `eventLine`, `eventRug` and `layerNote`), each panel type through `figurePanelRegistry`. Figures run, are
  exported and appear in reports too (next bullets). See
  [Figures](documentation/EphysAnalysisConfig.md#figures).
- Figures tab in the analysis app. A new tab beside Plots designs a figure and previews it for one
  observation at a time. The figure list adds a figure from a template ("Raster over PSTH (per unit)" first,
  or one panel of a type) and removes, duplicates and reorders; the editor, in collapsible sections with
  Ctrl+1 to Ctrl+9 and Ctrl+0, sets what the figure is drawn for (a unit with its filter, a channel, or the
  dataset), the arrangement (a schematic to click a panel in, Add panel above, below, left or right of the
  selected one, spans, row heights and column widths, spacing, Remove and Move), the panel (type, title,
  group shown, its own event and window or "Same as the figure"), its layers (a source the type draws,
  following the observation or fixed, with the units, channels or event line it needs) and
  the type's options, besides the figure's event reference, epoch window and trial selection ("Use default"
  for the Alignment tab's) and appearance. Changing a panel's type keeps the options and layers both types
  share. The preview picks the dataset and the observation (< and >, Page Up and Page Down) and computes
  only that unit's spikes or that channel's column, so Auto redraws after every edit unless a preview takes
  2 s or more; it has the Plots tab's badge states and a Cancel, shares the runner with the Plots and
  Sessions previews, remembers looks from the right-click aesthetics editor with the figure, and the
  Epoch Diagram can follow the figure. New preferences `FigureAutoPreview` (on by default) and
  `FigureSectionsCollapsed`. Running, exporting and reporting figures, and the tab's own Generate button,
  are in the next bullets. See
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- Figures: common options and linked panels. A figure has a `common` block (bins, measure, baseline, mask
  after the stop event, waveform inset) that every panel draws while its own `common` flag is true, the
  default, for the fields its type has (`commonFields`, `commonFieldsOf`); `figureFor` resolves the
  effective options (`panelOptions`), Validate checks the block once and a linked panel's type against the
  common baseline mode, and the pure helpers `adoptPanelOptions`, `adoptPanelAlignment` and `relinkPanels`
  link panels again. In the Figures tab a new Common options section (Ctrl+7; Panel alignment, Layers and
  Options move to Ctrl+8, Ctrl+9 and Ctrl+0, and Appearance and Looks have no key) edits the block; a
  "Common options from the figure" box in the Options header grays a linked panel's common rows, which show
  the figure's values, and unticking copies them into the panel; a panel's Panel alignment rows are locked
  to the figure's while "Same as the figure" is ticked, and unticking copies the figure's event and window
  into the panel; "Apply to all panels" (in Panel alignment and in Options) makes a panel's alignment or
  common options the figure's and links every panel, and "Re-link all panels" links them all again. The
  Behavior panel type was removed from figures (no behavior type or template, no trial source category or
  trials layer, no `yParam` and `seriesParam` layer fields); the behavior plot kind is unchanged. (The
  figure-level block was removed again: see Removed.) See
  [Copying options between panels](documentation/EphysAnalysisConfig.md#copying-options-between-panels).
- Figures in runs, exports, reports, standalone scripts and the pipeline's Analysis step. A run draws each
  enabled figure once per observation (a unit, a channel or the dataset): `EphysAnalysisRunner.run`,
  `runDataset` and `plan` take `Figures=` beside `Plots=`, both with one convention (`[]` = the enabled
  ones, `plan`'s default every one; `string.empty(1, 0)` = none; else ids), so one figure runs alone with
  `run(Figures=id, Plots=string.empty(1, 0))`. A figure is a Results row of `Kind` `"figure"` (`Message`
  `<n> observation(s)`; `skipped` with `figureSkipReason`'s reason or `no observation`), a page per
  observation exported through `newExportFigure` (a figure page is 3.5 cm tall for each row of the
  arrangement plus 2 cm) and `renderFigure`, and one report entry per figure and dataset whose pages are
  the observations, with a caption (`figureCaption`). File names come from `figureOutputName`: `{Plot}` is
  the figure's id, `{Unit}` the observation's short label (`su12`, `ch7`, `dataset`) and `{Index}` its
  number, and a pattern that names neither gets `_<Unit>` appended. Progress reads `<name>: <id> (<i>/<n>)`
  and `cancel()` stops between observations. The run record lists the `figures`. `plan` lists a figure's rows
  (`Source` `unit`, `channel` or `dataset`). The generated standalone script writes an `fspec<k>` per
  enabled figure and calls the new runner-free `figureCompute` (which `EphysAnalysisRunner.computeFigure`
  now wraps), `figureObservations`, `newExportFigure`, `renderFigure` and `exportFigure`; the pipeline's
  Analysis step runs the config's enabled figures, lists them in its dry run (`figure of <kind>`) and
  checks that figures reading sorted units have them. Validate now accepts a config whose only enabled item
  is a figure ("No plot, figure or session plot is enabled."), counts figures in the `{Plot}` warning of the
  file-name pattern, and refuses a figure id that names the same files as a plot's. The Figures tab's new
  **Generate** button runs the selected figure alone (`onGenerateFigure`, through `onRunExport`: the
  Export tab's folder and file names, no report, plots or session plots, a figure that is off drawn for
  that run only, canceled from the progress dialog or either Cancel) and fills the Export tab's results;
  the Export tab's **Plan** and **Run** count the plot runs and the figure runs ("Plan: 4 of 6 plot run(s)
  and 2 of 2 figure run(s) will draw."). See
  [Figures](documentation/EphysAnalysisConfig.md#figures) and
  [Runner](documentation/EphysAnalysis.md#runner).
- Convert a plot to a figure. `EphysAnalysisConfig.plotToFigure(cfg, plotId)` returns a figure that draws
  what a PSTH, raster, evoked potential, heat map, probe map, unit correlation or unit waveforms plot
  draws (a PSTH's raster, event marks, aux signal and waveform inset become panels and layers; the plot's
  alignment, unit filter, bins, baseline and look carry over) with the notes for what a figure cannot
  hold yet (an overlay's raster, text notes, overlays, ...); rate and tuning plots convert too (only
  behavior is refused, `EphysAnalysisConfig:NotConvertible`) and stacking, the auROC baseline, the
  modulation order and the probe layout are carried. `convertPlotToFigure` appends it under the
  id `<plot>_fig` (`_fig2`, ...). The Plots tab gets **Convert to figure** beside **Copy from...**, which
  converts the selected plots, opens the last on the Figures tab and lists the notes in the status bar;
  the Figures tab gets **Copy from...** under the figure list, which copies parts of another figure's
  settings (`figureSettingParts`, `copyFigureSettings`: Observations, Alignment, Common options,
  Arrangement and panels, Appearance, Remembered looks), keeping the figure's id, title and enabled. See
  [Converting a plot](documentation/EphysAnalysisConfig.md#converting-a-plot).
- Figures: firing rate and tuning curve panels, the waveforms probe layout, PSTH stacking and the auROC
  baseline. Two panel types join the seven (nine now): `rate` draws a unit's firing rate per trial group
  as bars with an error bar, boxes or points (`firingRate`: `measure`, `baseline` `none`, `subtract`,
  `ratio` or `zscore`, `display`, `yLim`) and `tuning` the rate against a trial parameter, a curve per
  series with error bars and an optional waveform inset (`tuningCurve`: `param`, which is the figure's
  first group-by parameter when blank, else the first numeric trial parameter with two or more values,
  `seriesParam`, `measure`, `baseline`, `yLim`, `waveform`); both may follow the observation, take a
  `"between"` window and have templates (`"rate"`, `"tuning"`). `figureSkipReason` skips a tuning panel
  with `no trial parameter X` or `no numeric trial parameter to tune over`. A waveforms panel's new
  `layout` `"probe"` draws every unit of its first layer at its place on the probe and frames the units
  of further layers (for example one following the observed unit) in red; Validate warns when the first
  layer follows the observation. A PSTH panel's new `stack` and `stackSpacing` draw one row per trial
  group, a second layer as outlines (`yLim` unused; a raster panel above stands in for a plot's
  `stackRaster`). A PSTH or heat map of spikes takes baseline `Mode` `"auroc"` with an `auroc` options
  block (`defaults("Auroc")`), also in the figure's `common` block (`commonFields` now has six fields, and
  the common baseline modes are `none`, `subtract`, `zscore`, `percent`, `ratio` and `auroc`, each type
  taking its own: a linked panel whose type does not is an error at `<figure>.<panel>.common`). Validate
  checks the auROC windows against the drawing panel's bins; a heat map's `order` gains `"modulation"`
  (auROC only) and a heat map of auROCs is drawn in the diverging colormap. `commonFieldsOf`: rate takes
  `measure` and `baseline`, tuning `measure`, `baseline` and `waveform`, PSTH and heat map also `auroc`.
  A plot's stacked PSTH and auROC drawing (`renderPSTH`) and the probe highlight (`renderWaveforms`) are
  now shared code (`drawStack`, `callMarks`, `modulationWindow`, `rowLabels`), drawn as before. In the
  Figures tab, Common options and a PSTH's or heat map's Options gain the auROC rows, a PSTH gains
  **Stack** with its spacing, a firing rate panel **Display**, a tuning curve **Parameter** and
  **series**, a unit waveforms panel **Layout**, and the heat map's **Row order** *modulation*; the
  Add-panel and template lists offer *Firing rate* and *Tuning curve*. A panel's common rows now open again once the panel is unlinked from the figure's
  Common options (they stayed grayed out). See
  [Panel types](documentation/EphysAnalysisConfig.md#panel-types),
  [Panel options](documentation/EphysAnalysisConfig.md#panel-options) and
  [Copying options between panels](documentation/EphysAnalysisConfig.md#copying-options-between-panels).
- Figures: per-trial traces, a trials-by-time heat map, a panel's own trial selection and one figure per
  trial group. A continuous panel's new `trials` option draws every epoch's trace (`"faint"`: in the
  group's color, paler and thinner, behind the mean and its band; `"only"`: the traces alone, standing for
  the groups in the legend), at most `maxTrials` of them picked evenly over their order (the result gets
  `R.data`, `R.trialEpochs` and `R.trialGroup`; the aesthetics editor a role `trialTrace`, "Trial traces").
  A heat map's new `rows` `"trials"` draws one unit's epochs as rows, every trial group at once (a layer
  that follows the observation or is fixed to one unit), binned as the PSTH counts them (`bins`, `measure`,
  `maskAfterStop`, and a `subtract`, `zscore` or `percent` baseline against each epoch's group; the auROC
  baseline is an error), sorted as a raster's rows (`rasterSort`, `rasterSortEvent`, `rasterSortOrder`,
  `rasterByGroup`), with the groups as a strip along the left edge; `order` and `group` are not used. A
  panel's new `selection` is `"default"` (the figure's) or a trial selection of its own on an aligned type:
  its own epochs and groups, colored apart, with a legend inside the panel and a title that says its
  grouping (`by Depth`, `all trials`) when it differs from the figure's. It is not matched to the figure's
  groups, does not change the shared time axis, is checked by `figureSkipReason` and Validate, and is taken
  by `adoptPanelAlignment` and cleared by `relinkPanels` (so by **Apply to all panels** and **Re-link all
  panels**). A figure's new `observe.perGroup` draws each observation once per trial group of its selection
  (Validate warns while the selection groups by nothing): `figureObservations` gains the columns `group`
  and `groupLabel` and lists a row per observation and group, `figureCompute` keeps that group's epochs
  only, the title and the caption (`one figure per trial group`) name the group and the file-name token
  `{Group}` is its label (`_<Group>` is appended when the pattern names neither `{Group}` nor `{Index}`).
  In the Figures tab, Observations gets **Per trial group** with an "N units x G trial groups" count, Panel
  alignment a **Trial selection as the figure** box with the selection rows under it, a continuous panel's
  Options a **Trials** row with **at most**, a heat map's a **Rows** row (the raster sort rows show for
  trials while **Row order** and **Group shown** hide), and the picker lists each unit's groups. The tab's
  auto-preview limit is now the app's `FigureAutoPreviewSeconds` property (2 s) so its tests no longer
  depend on machine load. `maxTrials` defaults to 100 (`Inf` still draws every epoch), the traces always
  sit under every band and mean, a heat map of trials keeps one unit (a layer that follows the observation
  through a channel is a Validate error, and one that still keeps several is skipped), its rows average
  exactly to the group's PSTH under `maskAfterStop`, and a per-group observation whose group loses every
  epoch to the panels' baselines draws with notes (`F.skip`) instead of failing. See
  [Figures](documentation/EphysAnalysisConfig.md#figures) and the
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- Figures: spectral panels, three new panel types that draw Chronux analyses of the observed unit or
  fixed channels and units. *Power spectrum* (`spectrum`) overlays each layer's multitaper spectra
  (point and continuous layers, groups overlaid); *Spectrogram* (`spectrogram`) draws one channel's power
  over time from the event and frequency for one trial group on the figure's time axis, optionally against
  a baseline (`db`, `percent`, `zscore`, `ratio`); *Coherence* (`coherence`) takes exactly two layers, the
  seed then its partner (signal x signal, spikes x field, spikes x spikes, signal x spikes), with the
  phase in a strip under the magnitude (`showPhase`; `renderFigure` returns it as `extraAxes`) or, with
  `overTime`, a coherogram. Their options are `chronuxSettings`' (tapers, `fpass`, `err`, `detrend`,
  `scale`, `spikeFs`, `movingwin`, and the range time base that cuts the whole recording into segments
  clear of artifact periods instead of using the figure's epochs); they need Chronux on the path, else the
  panel is skipped with `Chronux is not on the path` and the rest of the figure draws. The Figures tab
  adds the Chronux rows to the Options section, a new coherence panel gets the observed unit and its
  channel's LFP, events layers are offered only on panels that share the time axis (no longer on firing
  rate, tuning, spectrum or coherence panels), and a blank figure previews without failing. Spectral
  panels are not in the plot converter (no plot kind draws them). See
  [Spectral panels](documentation/EphysAnalysisConfig.md#spectral-panels) and the
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- Figures: session figures, a figure drawn across several datasets. A figure's new `sessions` block
  (`defaults("FigureSessions")`; `observe.datasets` and `observe.datasetKeys` moved into it as
  `sessions.datasets` and `sessions.datasetKeys`) with `enabled` draws it once across the ticked (or listed)
  datasets instead of once per dataset: one observation, a recording channel that has a unit (`match`
  `"site"`; a session with several units on it draws the first in probe order), a cell of a unit-mapping CSV
  (`"mapping"`), a channel or the dataset, is computed on every session and each panel's layers are merged
  with `combineSessions`, so `renderFigure` draws the merged figure as it draws one dataset's. The session
  plots' settings apply: a color per session, per subject (its sessions averaged) or one mean, the error
  band, each session faintly under its summary, colors by date, a figure per subject and a minimum number of
  sessions (applied per merged trial group and layer, so a group too few sessions hold is skipped);
  `trialGroups` pools the figure's trial groups (the sessions are the series), makes a figure per
  group or keeps them as line styles. Events drawn as marks, the probe layout's rings and a heat map of
  trials are skipped across sessions (with their reasons); Validate refuses a probe map, unit correlation,
  spectrum, spectrogram or coherence panel and an auROC baseline in one (`plan` and a run skip the figure),
  and checks the block's values, the mapping file, the warnings above and that its id does not name a
  session plot's files. The pipeline's dry run lists one row per session figure. New functions
  `figureSessionObservations`, `figureSessionCompute`, `figureSessionSpec` and `figureSessionSkipReason`;
  `figureCaption` takes `Sessions=`; `EphysAnalysisConfig` gets `sessionFigureIds`, `enabledSessionFigures`,
  `isSessionFigure`, `FigureSessionMatches` and `FigureSessionUnmerged` (`enabledFigures` leaves session
  figures out); `EphysAnalysisRunner` gets `sessionFigureIndices`, `sessionFigureObservations`,
  `computeSessionFigure`, `runSessionFigure`, `run(SessionFigures=)` and `plan(SessionFigures=)` (one
  `sessions: <facet>` row each). A run draws them after the session plots, in the report's *Across
  sessions* section, a page per observation in `Export.SessionsFolder` (`all_<id>_site_ch7.png`), lists
  them in the run record as `sessionFigures`, and with `Export.Data.Enabled` writes a `.mat` of its own per
  figure (`ephys-analysis-session-figure/1`); the standalone script makes the same calls. In the Figures tab
  a Sessions section holds the rows (**Pick...** for the datasets, **Browse...** and **Edit...** for the
  mapping), the Dataset drop-down is off for a session figure, a **Figure:** drop-down under the preview
  picks one of the figures of a subject or trial group, an edit leaves the preview out of date until
  **Preview**, **Generate** writes across the datasets, and **Copy from...** gets an *Across sessions*
  part. See [Session figures](documentation/EphysAnalysisConfig.md#session-figures),
  [Sessions in the Figures tab](documentation/EphysFigGenApp.md#sessions-in-the-figures-tab) and
  [Session figure data](documentation/file-formats.md#session-figure-data-mat).
- Figures: a text note and overlays on each panel. A figure panel gets `note` (a note as a plot's, after
  `options`) and `overlays` (lines and semitransparent patches drawn on the panel's own axes, the last field;
  their `panel` is always `"all"`, set by `normalizePanel`). Validate checks them with the plots' rules at
  `<figure>.<panel>.note.<field>` and `<figure>.<panel>.overlays(<k>).<field>` (the plot rules moved into
  `checkNote` / `checkOverlays`, shared; no panel warning; an overlay name shared anywhere in the figure
  warns; a panel of unknown type still has its note checked). `renderFigure` draws a note placed below,
  above, left or right in a band of the panel's tile (the tile becomes a small tiled layout; the band is
  fitted to the text as drawn, at most half the tile; below or above it keeps the axes' left edge and width
  equal to the column's; left or right it keeps both that panel's and the panel below's time tick labels; a
  quarter-turned note reads along y) and a note at a compass point, the center or x, y in the axes; a coherence
  panel's x overlays also go on its phase strip. A note in a band is not listed in the right-click aesthetics
  editor (which now lists nested tiles at any depth in tile order), though its looks,
  the design's and the figure's rules still reach it; the note's and overlays' own looks come after the
  design's and the user's rules and before the figure's own. `h.panels(k)` gains `note` and `overlays`. The
  plot converter now carries a plot's note (below to the bottom panel, above to the top one, else the data
  panel, a note saying which for a figure of several panels) and overlays (`"raster"` to the raster panel,
  `"data"` to every panel but the raster and the aux signal's, `"all"` to every panel; one naming a panel the
  figure lacks becomes a note), where they were notes. The Figures tab gets **Text note** and **Overlays**
  sections for the selected panel (the Plots tab's rows, no key, collapsed until opened; a new or duplicated
  overlay gets a name no overlay of the figure has). See
  [Panel fields](documentation/EphysAnalysisConfig.md#panel-fields),
  [renderFigure](documentation/EphysAnalysisConfig.md#renderfigure) and
  [Converting a plot](documentation/EphysAnalysisConfig.md#converting-a-plot).
- Figures: the figure list is a tree, and a panel is dragged in the schematic. The Figures tab's list is now
  a tree under groups, **Group by** what the figures observe (per unit, per channel, per dataset; the
  default), enabled / off, or none, with a check box on every figure and group (click the box: a figure's
  enables or disables it, a group's ticks all or unticks all when all are ticked), **All**, **None** and
  **Invert** above it, and **Up** / **Down** moving a figure within its group. A figure reads
  `<id>  (<n> panels)`, with the observation kind added unless grouped by it and `(off)` unless grouped by
  status; the selected figure's group always opens. Preferences `FigureGroupBy` and `FigureGroupsCollapsed`.
  In the Arrangement section a panel can be dragged: drop it on an empty cell (its spans clipped to the grid
  with a message; a cell it would still overlap in is not shaded, and a release there says why) or near the
  middle of another panel's edge to put it above, below, left or right of that panel (it keeps its place in
  the panel order; taking it away first drops any row or column no other panel starts in, so a panel
  spanning it loses that span); Escape or a release outside cancels. The Add / Remove / Move buttons
  stay. See the [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- Kilosort4 parameter details on the Sorting tab. Each parameter's name is a link that opens a modal
  window with its definition, function, impact, tuning and defaults (this pipeline's and Kilosort4
  4.1.7's own).
- Derived events. A new named line made from an existing one: the intervals of a line (the trial line, a
  stimulus line, or an earlier derived event) in the trials that meet conditions on the trial parameters,
  e.g. `Depth >= -6`, or `Depth < -6` and `Depth >= -10`, several combined with all (AND) or any (OR), in
  the trial-filter language (MATLAB operators and an allow-list, never `eval`). The definitions are a new
  `Behavior.DerivedEvents` list in the pipeline config, kept as typed so they can be changed later, and
  are edited in a Derived events window opened from the Trials tab (`DerivedEventsDialog`: counts on the
  loaded dataset, the trial parameters and their values, the events drawn in the Trials plot).
  `deriveEvents` makes them in the behavior step: `behavior.derivedEvents`, each line in every trial's
  `TrialEvents`, and every export (Chronux, FieldTrip, epochs, kCSD, NWB), the analysis app
  (`loadAnalysisSource`: `src.events`, `src.derivedEvents`, a **Derived from** column on the Data tab) and
  Visualize take them like recorded lines. **Include in the original dataset** (`InDataset`) also puts the
  line in the extract's events (`info.derivedEvents`; an existing extract is brought up to date without
  deriving its signals again, `EphysDataset.writeExtractEvents`) and a true / false trials column in the
  behavior file. A definition a session cannot meet is left out of it with a warning and a
  `behavior:derived` result row. `tableFilterFcn` and `respCodeBits` moved from `analysis/` to `pipeline/`,
  which both use them.
- Plots across sessions. A new `SessionPlots` list in the analysis config: each session plot names a base
  plot (its alignment, units, bins and look) and draws it over several datasets, merged into one result of
  the same kind, so every renderer and design draws it unchanged. A color per session, per subject (its
  sessions averaged) or one mean over all, with a mean ± SEM, SD or *t* 95% CI across sessions and each
  session faintly under its summary (roles `memberLine`, `sessionDivider`); a figure per subject; the
  sessions colored by date; units matched by pooling every session-unit, by recording channel (site) or by a
  unit-mapping CSV naming the same cell in each dataset (`readUnitMapping`, `writeUnitMapping`); the base
  plot's trial groups pooled, a figure per group, or kept as line styles; a minimum number of sessions per
  tile. PSTH, raster, evoked potential, firing rate, tuning, behavior, heatmap (rows are session-units) and
  unit waveforms plots. New functions `sessionTable`, `combineSessions`, `sessionResults`,
  `sessionPlotSkipReason` and `addReportSection`; `EphysAnalysisConfig` gets `addSessionPlot`,
  `removeSessionPlot`, `sessionPlotIndex`, `sessionPlotIds`, `enabledSessionPlots` and `sessionPlotFor`, and
  `Export.SessionsFolder`; Validate checks them. `EphysAnalysisRunner` computes the base plot on each dataset
  once (`ResultCache`, `CacheMaxMB` 512, `cachedPlot`, `computeSessionPlot`, `runSessionPlot`), `plan` lists
  the session plots, and `run` draws them after the datasets (rows `sessions: <label>`, figures in the
  sessions folder, an *Across sessions* section in the HTML and PDF reports (with `Report.PerDataset`, a `_sessions` report
  of their own); the standalone script gets a `Session plots` block. The analysis app gets a **Sessions** tab (the
  session plot list, an editor in collapsible sections, a dataset picker, a mapping-file editor, a preview
  over the ticked datasets with its own badge, cancelable) and the seven tabs are Data, Alignment, Plots,
  Sessions, Export, Chronux and Log. See [Across sessions](documentation/EphysAnalysis.md#across-sessions),
  [Session plots](documentation/EphysAnalysisConfig.md#session-plots) and the
  [Sessions tab](documentation/EphysFigGenApp.md#sessions-tab).

- The organized data behind the analysis plots, for further analysis in MATLAB. `epochData` gives one
  dataset's epochs (each unit's spike times and binned counts per epoch, or the epoched signal samples),
  `sessionData` gathers a session plot's merged and per-session results and epochs into one struct,
  `writeAnalysisData` saves it as a `.mat` file (`-v7.3` or `-v7`, written atomically) and `epochLongTable`
  unrolls it to a tidy table (values, counts, spikes or signals) for R, pandas or MATLAB's grouping
  functions. A run writes one file per session plot with `Export.Data.Enabled`; the Sessions tab's **To
  workspace** puts the struct in the workspace as `sessions_<id>` and **Save .mat...** saves it, both
  under a cancelable progress dialog. See [Data export](documentation/EphysAnalysis.md#data-export) and
  the [file format](documentation/file-formats.md#session-data-mat).

- Continuous integration: GitHub Actions runs the test suites (`run_all_tests`) on Windows with MATLAB
  R2025a and the Signal Processing, Statistics and Machine Learning, and Parallel Computing toolboxes
  (`.github/workflows/matlab-tests.yml`): every suite on each push to `main`, and on a pull request the
  suites its change can reach (`.github/scripts/select_suites.py`: the changed functions, methods and
  classes and the code that uses them; none for documentation or comments only; all when the test
  runner or the CI changes). The JUnit report is kept as an artifact; **Run workflow** runs chosen
  suites. See [Tests](documentation/README.md#tests).

- More ways to draw the mean aux signal of a PSTH or raster. A plot's `aux` gets `display` (`"lines"`,
  `"stacked"`: a row per trace on one amplitude scale with a scale bar, or `"heatmap"`: an image, a row per
  trace on one color scale, group or channel colors at the rows' edge), `statistic` (`"mean"` or
  `"median"`), `transform` (`"none"` or `"rectify"`: each epoch's absolute value before the statistic),
  `errorType` (`"off"`, `"sem"`, `"std"`, `"ci95"` or `"iqr"`: its own band, no longer taken from
  `Style.ShowSEM` / `Style.ErrorType`; the bands' look is still the Style's) and `colorBy` (`"auto"`,
  `"group"`, the trial selection group's color, or `"channel"`). `evokedPotential` and `auxMean` take
  `Rectify=` and `Statistic=`, and `ErrorType="iqr"`. The Aux signals section of the analysis app gets
  **Display**, **Signal**, **Error band** and **Color by** rows; Validate checks them and the caption
  names the statistic, the transform and the band. See
  [Aux signals](documentation/EphysAnalysisConfig.md#aux-signals).

- The analysis app's Plots tab: **Preview**, **Auto** and the page buttons now sit left of the
  *Active dataset* and *Design* rows, **Preview** as one button over both rows, turning orange while
  the plot is *Out of date*. **Page Up** and **Page Down** flip the preview's pages (named in the
  buttons' tooltips), and the page label at the bottom is smaller.

- A **Chronux** tab in the analysis app: multitaper power spectra (`mtspectrumc`, with jackknife or
  theoretical error bars), spectrograms (`mtspecgramc`, normalized to a baseline), coherence between
  channels (`coherencyc`, over time `cohgramc`), spike-train spectra (`mtspectrumpt`), spike-field
  coherence (`coherencycpt`) and spike-train coherence (`coherencypt`) of the active dataset's Chronux
  file, over the epochs around the Alignment tab's event (per trial group) or over
  segments of a stretch of the recording, nothing that touches an artifact period used. When the
  dataset has no `<Name>_chronux.mat`, **Create** writes it (`exportChronux`) into its output folder,
  or into a local cache folder when that cannot be written. Compute reads only the rows and channels
  needed, can be canceled, and the result is drawn in the plot design (aesthetics editor on a
  right-click), saved as a figure or as a .mat. Scripts get the same steps: `loadChronuxExport`,
  `chronuxSettings`, `chronuxTimeBase`, `chronuxSpectrum`, `chronuxSpecgram`, `chronuxPairs`,
  `chronuxCoherence`, `chronuxSpikeTrains`, `chronuxSpikeSpectrum`, `chronuxSpikeField`,
  `chronuxUnitCoherence`, `renderChronux`.
  `exportChronux` now writes `export.layout`, the index those read a -v7.3 file's signals by.

- The aux signal's place and scale: `aux.yLim` fixes its y limits (a panel's, or over a plot the part of
  the right axis it spans), and `aux.overPosition` (`[bottom top]`, fractions of the plot's height) puts
  it where it should sit over a PSTH or raster, e.g. `[0 0.3]` for the bottom three tenths; the right
  axis is set so the signal's limits fall exactly there, with its ticks along that span only. The
  analysis app's Aux signals section gets **Y limits** and **Over, span** rows; Validate checks both and
  the caption names them.

- Error bands and bars of a chosen kind on every analysis plot that draws them: `Style.ErrorType` is
  `"sem"` (mean ± SEM, the default and the look so far), `"std"` (mean ± SD) or `"ci95"` (the 95%
  confidence interval of the mean from `Style.ErrorResamples` bootstrap resamples, percentile, `bootci`;
  a fixed stream, so a plot gives the same band each run). The compute functions make it over the
  epochs (`spikePSTH`, `evokedPotential`, `firingRate`, `tuningCurve`, `behaviorValues`, `auxMean`,
  `populationSummary` across units: `ErrorType=`, `ErrorResamples=`, result `R.err` with the band's
  `lo` and `hi`); an overlay of several units draws it across the units. Bands are patches
  (`errorPatch`) whose look is set per plot: `ErrorFaceColor`, `ErrorFaceAlpha` (NaN = opaque and paled,
  as before), `ErrorEdgeColor`, `ErrorEdgeStyle`, `ErrorEdgeWidth`; error bars (rates, tuning, behavior)
  draw the chosen error, asymmetric for a CI. Captions name the error and what it is across. The
  analysis app's Appearance section gets **Error**, **Band fill** and **Band edge** rows (the Show box
  is now **Error**). `EphysAnalysisConfig.validate` checks the fields and that `"ci95"` has the
  Statistics and Machine Learning Toolbox. See
  [Error bands](documentation/EphysAnalysisConfig.md#error-bands).

- The mean aux (accelerometer) signal on PSTH and raster plots of spikes. A plot's `aux` (`mode`
  `"channels"`: each channel's mean, or `"magnitude"`: the mean of each epoch's vector magnitude,
  sqrt(x² + y² + z²) at every sample) is cut from the AUX extract over the plot's own epochs and drawn in
  every unit's tile: in a panel `"below"` or `"above"` the unit's PSTH and raster, flush on the same time axis,
  or `"over"` the PSTH (or raster) on a right y axis. `channels` picks the AUX columns, `baseline "subtract"`
  removes each epoch's mean over `baselineWindow` from each channel first (before the magnitude), and
  `byGroup` draws a trace per trial group in its color or one over every epoch. `auxMean` computes it
  (`computePlot` keeps it as `R.aux`; standalone scripts write the calls); `evokedPotential` gets a
  `Magnitude` option for it. Epochs that leave the AUX signal or hold missing samples are dropped from the
  aux mean and the caption counts them; a dataset without an AUX extract skips the plot ("no AUX extract").
  The analysis app's plot editor has an **Aux signals** section (no Ctrl+digit key: the other sections keep
  theirs). Traces and bands are components of their own for the aesthetics editor (`auxTrace`, `auxSem`); an
  overlay on all panels reaches the aux panels too. See
  [Aux signals](documentation/EphysAnalysisConfig.md#aux-signals).

- Check boxes on the analysis app's plot tree: a plot's box is ticked while the plot is enabled
  (click the box to flip it), a group's is ticked when all its plots are and half-filled when some
  are (click it to tick or untick them all). Above the tree, **All**, **None** and **Invert** act on every plot, and a drop-down naming the plots
  selected, or the plots of a plot type, source or layout, with **Check**, **Uncheck** and **Only** (tick
  those and untick the rest). The boxes are icons on the multi-select tree, since MATLAB's check-box tree
  cannot select several nodes for the editor's edit-together.

- Every table that lists things sorts on a header click, and the tables that list datasets show their
  **Subject** and **Date** (the day recorded). The pipeline app's Run results, the Signals, Export and
  Analysis plan tables, the Copy sessions table and the analysis app's Data tab datasets table keep the click
  as the rows are filled again (the Copy sessions are reordered themselves, the datasets table sorts through a
  hidden `Idx` so ticks and clicks reach their own dataset), with right-click → **Clear sort**; the Clean up
  preview gets a Date column beside Subject, and the analysis app's plan and results tables get both.
  `subjectAndDate` gives the two columns from the name pattern and the recording's start. The tables that are
  settings to edit (probe rules, the synthetic design, the probe designer, the channel mapper) do not sort.

- Overlay graphics on analysis plots: lines and semitransparent patches drawn
  on a plot's axes in data units. A plot's `overlays` is a list of any length;
  each overlay is a vertical or horizontal line (`xline` / `yline`) or a patch
  between two x or two y values (`xregion` / `yregion`), with its own panels
  (all, the data panels, or the rasters above a PSTH's rate panels), layer (over
  or under the plot's data), name, color, opacity, line style and width, and
  a patch's fill, fill opacity and outline. The analysis app's Plot editor gets
  a collapsible **Overlays** section: a list with Add line, Add patch,
  Duplicate and Remove, and the rows of the one picked. A line crosses every
  raster row or the full height of a PSTH; the layer puts an overlay in front
  of or behind the data (`drawOverlays`, called by `renderPlot`). Each is a
  component (roles `overlayLine`, `overlayRegion`, grouped by its name) the
  right-click aesthetics editor lists; its own look wins over a design, and a
  design saved from a plot leaves overlays out. `EphysAnalysisConfig.validate`
  checks them. See [Plot overlays](documentation/EphysAnalysisConfig.md#plot-overlays).
  The Overlays section is the editor's tenth: it takes the next step of the section
  title colors and **Ctrl+0** (**Cmd+0** on a Mac) goes to it.

- Raster rows sorted by the latency of another event, e.g. the time from
  each epoch's event to the animal leaving the platform (Platform offset):
  plot option `rasterSort "event"` with `rasterSortEvent`, an event
  reference (line, edge, and optionally a sequence, `which`, scope and
  shifts). The event is found as a stop event is (the first one at or
  after the epoch's event, in its trial when it has one), but the epoch
  window and its stop are left as they are. Epochs without such an event
  sort last and the caption counts them; the y label and caption name the
  event. `eventLatency(src, E, ref)` computes the latencies (`computePlot`
  keeps them as `R.rasterSortEvent`; standalone scripts write the call).
  The analysis app's plot editor has **Sort event** and **Sort sequence**
  rows under **Sort raster by**.

- Colors and keys for the analysis app's plot editor sections. Each of the nine
  section headers (Units & channels, Event reference, Epoch window, Trial
  selection, Bins & baseline, Options, Appearance, Unit waveform, Text note) has
  a title color of its own, a step along the `turbo` map in the order of the
  sections and darkened only as far as it needs to read on the header bar.
  **Ctrl+1** to **Ctrl+9** (**Cmd** on a Mac) on the Plots tab go to the section
  of that number: they open it if it is collapsed, scroll the editor to it and
  focus its header, which names its key. For a section the selected plot does not
  show, the status bar says so.

- Copy just the files the analysis app needs to another folder, from the
  pipeline app: **File → Copy files for the analysis app...** and a toolbar
  tool open a window (`AnalysisCopyDialog`) that lists, for the ticked
  datasets, the manifest, behavior file, the chosen signals' extract files,
  detected spikes, the sorting folder's essential files (or the whole folder),
  optionally the sorted binary, and the probe file, and copies them in the
  background to `<folder>/<subject>/<session>` with a progress bar, a stop
  button and the choice of replacing, keeping or versioning what is there.
  `DatasetOutputs.analysisFiles` makes the list and `DatasetOutputs.probeFile`
  finds the probe file: the manifest names it by its path on the pipeline
  computer, so the copy puts it beside the manifest and the analysis (and a
  dataset's `ProbeFile`) uses that file when the recorded path is not there.

- Copy the files for the analysis app after a Run, from the pipeline app: a
  **Copy files for the analysis app** box on the Run tab (under Copy outputs
  to), saved in the config as the new `AnalysisCopy` section (`Enabled`, off by
  default). Once a Run that was not a dry run has finished, the datasets it
  processed are copied in the background with the settings last used in the
  copy window (`AnalysisCopyDialog.settings`: what to copy, the destination,
  what to do when the folder has files, the checksum), and the copy's progress
  shares the Run tab's last row. A dataset with an error among its results is
  left out, and one whose background sort is still going is copied when that
  sort ends (not at all if it fails). A Run is refused up front when the window
  never had a destination chosen, and the config does not validate together
  with a Copy outputs that moves the outputs. `EphysPipeline.run` does not read
  the section; the app does.

- Several plots edited at once in the analysis app. Ctrl- or Shift-click in the
  plot tree selects several plots. The editor then shows only the options every
  one of them has, with the values of the first picked, and an edit goes to all
  of them. Only the value changed is copied: each plot keeps its own values
  elsewhere, and an edit of an event, window or selection value gives each plot
  its own with that value changed. A look remembered from the preview's
  right-click editor reaches them all too. The preview draws the first plot
  only. An amber banner in the editor and an amber bar over the preview say how
  many plots are being edited. Remove and Duplicate act on every selected plot.

- A text note for every analysis plot: descriptive text beside or over the plot.
  The analysis app's Plot editor gets a **Text note** section (collapsible, like the
  others) with the words, the place (below, above, right of or left of the plot,
  which gives up a band for it; over the plot at a corner, an edge or the center;
  or at x, y), alignment, rotation, font, size, bold, italic, outline, text and
  ground colors and a TeX or as-typed interpreter. In the config it is the plot's
  `note` (`defaults("Note")`), checked by Validate once it has text. The note is
  a component of role `note`, so the right-click aesthetics editor and every
  design (which give it a font and text color) reach it.

- Cancel for the analysis app's plot preview. While a plot computes, the busy
  card has a red **Cancel** button; the compute checks for it between its steps and
  per unit, group or epoch (`EphysAnalysisRunner.PollFcn` / `checkpoint` /
  `clearCancel`; `spikePSTH`, `aurocCurves`, `evokedPotential` and `unitWaveforms`
  take an optional `Check=`), and the badge then says **Canceled**. Edits made
  meanwhile no longer start a second preview inside the first; they leave it
  Out of date. Closing the app stops a computing preview.

- A status badge under the analysis app's plot preview: a colored icon and
  a word for where the preview is (Computing, Drawing, Drawn, Out of date,
  Press Preview, Cannot draw, Failed). While it computes and draws, a card
  with a spinner sits over the last plot and the pointer is a watch; the
  spinners are animated SVG (`analysis/icons/status`), so they turn while
  MATLAB is busy. An edit that auto-preview does not redraw marks the
  preview Out of date.

- Event sequences for the analysis module: an event reference can now be a
  chain of events, e.g. *Trial offset then Trough onset* (the first Trough
  onset after each trial's end). `eventRef` gains `sequence`, a list of steps
  that must (`followedBy`) or must not (`notFollowedBy`) follow the event:
  each step has a line, an edge, the nth event, a maximum gap and an interval
  length. `alignStep` picks the event each epoch is aligned to: the last step
  (default), any step, or the line's own event, which turns the steps into
  conditions. No step looks past the next trial's onset. The epoch keeps the
  trial of the line's own event, so a CR selection keeps the CR trials that a
  Trough onset follows. Stop events and raster marks
  (`rasterEvents.sequences`, `epochEvents(..., Sequences=)`) take sequences
  too. The analysis app edits them in an *Event sequence* window (the
  Alignment tab's and the plot editor's **Sequence** and **Stop sequence**
  rows, the raster's **Mark sequences**). The events a sequence leaves out are
  counted in captions and on the Alignment tab (`nDroppedNoSequence`), and
  `eventRefLabel` names a sequence in titles, captions and legends.
- **Report an issue on GitHub...** and **Request a feature on GitHub...** in
  the analysis app's Help menu, as in the pipeline app: a dialog that
  composes the report from the session (system info, the analysis config and
  the Log tab, each optional), previews it as it will be sent and opens the
  repository's new-issue form prefilled. Nothing is filed until the form is
  submitted. The dialog, the prefilled address and the system lines moved to
  `pipeline/IssueReport.m`, which both apps now use.
- A **Unit waveforms** plot type for the analysis module (`waveforms`,
  `renderWaveforms`): each unit's mean waveform and a subsample of its spikes
  as a plot of its own, a tile per unit or each unit's waveform at its place
  on the probe map. The user picks the mean, the subsample or both, how many
  spikes, each unit's own amplitude scale or one for all (with a scale bar on
  the probe), the glyphs' size, the probe's sites and the units' names, and
  the p-p / spike-count labels. It needs no events, so it runs on any sorted
  or detected dataset (the probe layout needs its probe map).
- The analysis app's Plots tab lists the plots in a tree (`uitree`) grouped by
  plot type, with a **Group by** drop-down for source, layout, enabled / off
  or a flat list (remembered, as are the collapsed groups). The list column is
  half again as wide, the plot-kind drop-down has a row of its own, and
  **Up** / **Down** swap a plot with its neighbor in its group.
- A toolbar in the analysis app, under the menu bar: New, Open and Save
  config; Scan for datasets and Preview the selected plot; Validate config,
  Plan, Run and Cancel run; open the last run's report and figure folder;
  Open pipeline app; Help for this tab. Each tool calls the same method as
  its menu item or tab button, and its tooltip names the menu item's
  shortcut (Ctrl+N, Ctrl+O, Ctrl+S; Cmd on a Mac). Preview shows the Plots
  tab, and Validate, Plan and Run the Export tab, before they act. The run
  and results tools turn on and off with the Export tab's buttons
  (`buildToolbar`; icons in `analysis/icons/toolbar`).
- Plot designs (`PlotDesign`): whole looks for every analysis plot -- the
  ground behind it, the group colors, the heat maps' colors, and
  aesthetics rules for its axes, ticks, fonts, titles, axis labels,
  legends, color bars, lines and marks. Built in: **Tufte** (Edward
  Tufte's data-ink: an off-white page, serif type, no box or grid, gray
  data and muted color), **Journal** (print-ready, color-blind safe),
  **Night** (dark), **Talk** (big type, thick lines) and **Gray panel**
  (the ggplot2 look). Picking one -- the analysis app's **Design** list
  and menu, any plot's right-click **Design** submenu, or
  `PlotDesign.use` -- redraws every plot on screen at once, and runs draw
  their figures in it. **Save look as design...** keeps a plot's look
  (every property of every component, its ground and group colors) as a
  JSON design of your own; designs can be imported, deleted and kept in a
  shared folder. A design is a preference, drawn under your rules and the
  plot's own, so those still win. `renderPlot` takes `Design=`.
- The aesthetics editor sets an axes' tick length, and a legend's or
  color bar's font.

- A behavior plot kind (`behavior`): a per-trial value against a trial
  parameter, e.g. RespLatency by Depth, one series per value of another
  parameter (`param`, `seriesParam`). The value (`yParam`) is a numeric
  trial parameter or `"stop"`, each epoch's stop-event latency in ms (the
  first Trough onset after RespWindow onset, say). Layouts: points (each
  epoch's value, jitter optional, with the mean +/- SEM), line (mean +/-
  SEM), box (`boxchart`), swarm (`swarmchart`) and violin (`violinplot`,
  MATLAB R2024b or later); the x values evenly spaced or at their values
  (`xScale`). Epochs without a value (misses) are left out and counted in
  the caption. `behaviorValues` computes it, `renderBehavior` draws it.
- Events shifted by a trial parameter: an event reference's `offsetParam`
  (and `offsetParamUnit`, ms or s) adds each trial's value of the
  parameter to its event, so plots can be aligned to the response
  (RespWindow onset + RespLatency); events whose trial has no value are
  left out and counted (`nDroppedNoValue`). A stop event takes it too, so
  a stimulus-aligned raster can mark each response and sort by its
  latency. The app's Alignment controls have **Shift by** and **Stop
  shift by**.
- Raster rows: the sort's direction (`rasterSortOrder`, ascending or
  descending; missing values stay last), rows by group first or every
  epoch sorted as one block (`rasterByGroup`), and marks on each row at
  the onsets and / or offsets of digital lines inside its epoch, every one
  of them (several beam crossings in a trial get several marks;
  `rasterEvents`: lines, edge, window or trial scope, marker, size,
  color; `epochEvents`). The marks are named per line and edge for the
  aesthetics editor and listed in the raster's legend. The plot editor
  has controls for all of them.

- A toolbar in the preprocessing app, under the menu bar: New, Open and
  Save config; Validate config, Plan, Run pipeline, Dry run and Cancel run;
  View manifest; Open analysis app and Channel mapper; Help for this tab.
  Each tool calls the same method as its menu item, and its tooltip names
  the item's shortcut (Ctrl+N, Ctrl+O, Ctrl+S, Ctrl+R; Cmd on a Mac). Run
  pipeline, Dry run and Cancel run turn on and off with the Run tab's
  buttons (`buildToolbar`; icons in `pipeline/icons/toolbar`).
- Copying the pipeline's outputs elsewhere: the config's `Transfer`
  section, the Run tab's **Copy outputs to**. A Run copies, or moves, each
  dataset's outputs to `<folder>/<subject>/<session>` (its recording folder
  below the project root), each one as soon as its step has written it
  (`When = "step"`) or all of them once the Run is over (`"run"`). When the
  dataset's folder is already there, `IfExists` puts the Run's copies in a
  new version folder `<session>_v2` (the default), overwrites the files
  there, or skips them. The copying runs outside MATLAB in the Copy tab's
  engine (robocopy), with size or SHA-256 checks, so the Run never waits for
  it: the Run tab's last row shows its progress (rate, time left, the batch
  in flight) with **Stop copying...**, and each dataset has a `transfer`
  result row and a plan row. A move removes the outputs here only once the
  Run is over, keeps the manifest, and records a moved sort folder as the
  dataset's sorting folder. A background sort is copied once it has
  finished. `OutputTransfer` is the transfer on its own;
  `EphysPipeline.transferOutputs` copies a script's step results, and both
  generated scripts copy too. The Diagram tab's data-flow overview draws it
  as Copy outputs, under every file it reads. A version folder reads as its
  dataset again: `EphysProject` over a copy, and `DatasetOutputs(folder)`,
  name the dataset of `<session>_v2` `<session>`
  (`EphysProject.outputFolderName`).
- `EphysProject(root)` reads a root of pipeline outputs without the
  recordings, such as a backup of an `OutputRoot`. When no recording is
  found, each folder laid out as `<OutputRoot>/<Name>` becomes a dataset,
  with a warning (`EphysProject:OutputsOnly`;
  `EphysProject.findOutputFolders`). `refresh()` takes their rate, channels
  and duration from the extract's `info` and writes nothing there.
  `outputs()` reads their files, and their `OutputDir` stays their own
  folder. `EphysDataset.hasRecording()` tells these datasets apart. An
  analysis config's `"project"` source can point at such a copy.
- **Hide unused** on the Diagram tab (`DiagramHideUnused` preference;
  `HideUnused=true` on `PipelineDiagram.overview` / `detail`): leaves out the
  disabled steps, stages and files switched off, arrows not read and inputs
  nothing reads. In the data-flow overview the Spikes step now sits in the
  same row as Signals and Sorting.
- SpikeInterface sorters as an alternative to Kilosort4, on the Sorting tab.
  **Sorter** (`Sorting.Sorter`) is Kilosort4 by default, run as before with
  the same settings and controls, or a sorter SpikeInterface runs
  (`spykingcircus2`, `tridesclous2`, `lupin`, `simple`, and any other
  installed in the Python env). **Find SpikeInterface sorters** lists the
  installed ones (`EphysDataset.spikeInterfaceSorters`, `si_sorters.py`).
  A chosen sorter's parameters replace the Kilosort4 parameters on the tab:
  JSON seeded with SpikeInterface's defaults, beside each parameter's
  description, kept per sorter in `Sorting.SIParams`.
  `EphysDataset.runSpikeInterface` (`run_si.py`) sorts the same `.bin`
  (artifact periods erased, the common reference applied once: the sorter's
  own is kept out when the `.bin` carries one). It writes phy files in
  Kilosort4's layout to `<output folder>/si_<sorter>/`, each unit labeled
  good or mua by the good-unit criteria (`cluster_SILabel.tsv`), so phy,
  the Review tab, the QC report, the exports and the analysis read it
  unchanged. Background runs, the queue, **Stop runs**, Clean up, the
  generated scripts and the diagrams cover it. A dataset's sorted output
  (`sortingResultsDir`) follows the config's sorter (`EphysDataset.Sorter`,
  `sortRunDir`).

- The Review tab reads any of a dataset's sorts. **Sort** lists them: the
  dataset's own first (its pinned folder, else its sorter's run folder),
  marked **in use**, then every other folder under its output folder that
  holds a sort (`kilosort4`, `si_<sorter>`, a sort sweep's variants), each
  with its sorter and number of units. Choosing one loads it and changes
  nothing the other steps read; a folder from **Browse...** / **Load** is
  added as **other**. **Use this sort** makes the sort shown the dataset's
  sorted output, as the Sorting tab's **Use folder...** does (the run
  folder of the config's sorter goes back to auto). The summary names the
  sorter and where the unit groups come from (phy, Kilosort4's `KSLabel`,
  or `SILabel`).

- An Analysis step at the end of the pipeline: it loads an analysis config
  saved in the analysis app (`Analysis.ConfigFile`, read when the step
  runs) and runs it with `EphysAnalysisRunner` over the pipeline's selected
  datasets instead of the config's own source. It writes the figure files
  (`Analysis.Figures`) and the HTML / PDF report (`Analysis.Report`) where
  the analysis config's Export and Report settings say
  (`EphysPipeline.runAnalysis`). Plan, dry run, cancel, progress, run
  records and both generated scripts cover it; the standalone script
  carries the analysis config as JSON. Validation checks the analysis
  config too, and its errors stop the run. The pipeline app has a new
  **Analysis** tab after Export: the config file, its summary and plots,
  **Open in the analysis app**, the figure and report switches, the plan,
  **Run this step**, **Open report** and **Open figures folder**. The step
  is also on the Run tab's checklist, the run diagram and both Diagram
  views. `EphysAnalysisRunner` gained `SearchDirs` (the pipeline's step
  output folders), and its `ProgressFcn` fraction now covers the whole run
  rather than restarting at each dataset.
- Visualize: views wider than one full-rate read, up to the whole
  recording, are drawn from the signal's min / max envelope
  (`EphysTraceEnvelope`), and the overview strip shows the signal itself.
  The envelope is built once in the background (the recording and the
  `.bin` on `backgroundPool` threads, derived signals on a timer; the status
  line shows progress), cached as `<Name>_envelope_<what>.dat` next to the
  outputs, fingerprinted on the files, the reference and the block sizes,
  and built again when stale. `EphysTraceSource.stamp` / `appliedReference`
  / `threadSafe`.
- `EphysPipeline.cachedDetection(cfg, d)`: whether `<Name>_artifacts.json`
  holds what the current settings detect, without detecting or writing
  (`artifactFingerprint`, `detectionConfig`, `artifactsFile`). Visualize
  says whether the last run's periods were found "with the current
  settings" or "with other settings".
- Clean up removes the Visualize tab's envelope caches: kind `"envelope"` of
  `planLocalCleanup`, ticked by default in the free-space group. A build's
  `.partial` file goes only once it is an hour old.
- Clean up's **Move to a folder** checks the folder at Preview: an **In the
  folder** column and the summary line say which files are already there
  (size and date), and **If a file is already there** chooses what the move
  does with them: skip (the default, as before), overwrite (the file there
  is renamed aside and deleted only once the new one is in place), or keep
  both by moving that dataset's files to a new version folder
  `<dataset key>_v2` (`_v3`, ...), so a sort run folder stays whole. The
  check is redone when the folder, the method or the choice changes and
  before the confirmation. `cleanupMoveTargets` is the preview;
  `runLocalCleanup` takes `IfExists=` and reports `Replaced`. The clean-up
  record is now schema `ephys-local-cleanup/3`, with each run's `ifExists`
  and each file's `replaced`.
- Pipeline app: closing with Kilosort4 runs queued offers **Keep the queue
  for next time**, **Drop the queue** or **Cancel**. A kept queue is stored
  per project root (preference `KeptSortingQueue`) and offered back once
  that root is scanned; the runs that cannot go back are listed with why.
  Background runs still going at close are followed again at the next
  launch (`KeptSortingRuns`); one with no process left is logged and left
  out. `EphysDataset.sortRunProcesses(statusFiles)` counts each run's
  processes.
- `EphysPipelineConfig.validate` warns (`sorting`, `MaxConcurrent`) when two
  or more background Kilosort4 runs at once all go on one GPU, which on a
  small card can run out of memory.
- `aurocCall`: the auROC call (95% CI, fixed, test) over every unit and
  group given; `aurocCurves(..., Call=false)` measures without calling, so
  results can be stacked and called together.
- `populationAnalysis` computes each unit's auROC (`Auroc`, per
  `AurocGroupBy` group) and calls every unit x group curve of the family in
  one `aurocCall`, pooling the 95% CI cutoff as Macedo-Lima et al. (2024)
  pooled their units' trial-type curves: `P.auroc` (curves, calls per unit
  and group, each family's cutoff), the unit's call and peak in `P.units`,
  auROC counts and an `auroc` group key in `populationSummary`, the shares
  and cutoff in the fractions figure, `population_auroc.csv` and the cutoff
  in `population.json`.
- `aurocCurves` checked against the paper's published OFC data (DRUM,
  doi:10.13016/qzzx-zfuh): given the spikes and spout-withdrawal times the
  lab used, it reproduces the published curves, apart from the windows the
  lab's code bins with 11 or 9 bins and spikes exactly on a bin edge. With
  the cutoff pooled over all 533 units, the calls match the paper's: 1050 of
  1050 before withdrawal, 1579 of 1583 after (the 4 differed because silent
  units entered the pool; they now stay out of it).
- `reportPdfPage`: a drawn page as the PDF report holds it.
- `IntanReader.notchFilter`: Intan's software notch for RHD2000 files before
  version 3.0 as one `filter` call (Intan's per-sample loop to rounding,
  several times faster), with `IntanReader.notchLeadIn`.
- `EphysPipelineConfig.numberText`: a number as the shortest text that reads
  back as the same double (replaces the pipeline app's private copy).
- `test_ClassdefDeclarations`: every classdef method declaration in
  `pipeline/` and `analysis/` against its method file's inputs and outputs.
- `tools/wiki/gen_pages.py` unwraps wiki-only comments (`<!-- wiki: ... -->`
  or a `<!-- wiki` block), so `documentation/` holds the wiki's screenshots
  too. Every tab page of the pipeline app, the Synthetic tab's new page, the
  analysis pages, File formats, Python drivers, Kilosort4 notes and
  Installation are now generated from `documentation/`; a test checks that
  every page and anchor the apps' Help opens exists.

- Unit waveforms on the analysis plots: a raster, or a PSTH or tuning
  grid, of spikes can draw each unit's mean waveform, a subsample of its
  spikes, or both, as a box in the unit's tile (the plot's `waveform`:
  `mode`, `location` -- north-east by default -- `box` for the axis box,
  `scale`, `maxSpikes`). `unitWaveforms` reads them: sorted units' spikes
  cut from the sorted `.bin` (`DatasetOutputs.readWaveforms`, cached; the
  template when the `.bin` is gone), detections' saved waveforms. The
  app's plot editor has a *Unit waveform* section.
- auROC in the analysis module (Cohen et al. 2012; Macedo-Lima, Hamlette &
  Caras 2024): `aurocCurves` measures each unit's firing in windows along
  the epoch against its baseline, from the trial-averaged PSTH's bins (the
  paper's, matching the Caras lab's `calculate_auROC.py`) or from each
  epoch's counts, in tiled or sliding windows, and calls the units
  modulated up or down by the paper's 95% CI cutoff, a fixed threshold or a
  per-unit test (bootstrap, ranksum or circular-shift shuffle, adjusted
  with `pAdjust`). PSTH and spike-heatmap plots take it as baseline mode
  `"auroc"` (the plot's `auroc` settings): curves on a 0-1 scale, each
  unit's call marked, heatmap rows in modulation order, optionally only
  the modulated units drawn. The unit selection's response test gains
  `"auroc"`. The app's plot editor shows their settings. Test suite
  `test_Auroc`.

- `LICENSE` (MIT), `THIRD_PARTY_NOTICES.md`, `CITATION.cff`, this changelog
  and a `VERSION` file that `ephysVersion` reads; `ephysVersion` also reports
  `git describe` (`Describe`).
- `run_all_tests` runs every suite through `matlab.unittest`: JUnit XML
  (`JUnit=`), HTML or Cobertura coverage (`Coverage=` / `CoverageXML=`),
  selection by name or tag. Function-style suites run as `LegacySuiteTest`,
  each failed check reported on its own; `findTestSuites` lists the suites.
- `AppPrefs` and `AppPrefsFixture`: the apps keep their preferences through
  one store, which tests and screenshot runs point at a temporary file.
- Test suites `test_AppPrefs` and `test_RepositoryMetadata`.
- Warnings, each with an identifier, wherever a read or parse failure used to
  fall back silently and the fallback changes a result: the `.bin` sidecar
  and an unread phy label table (Kilosort's labels then replace phy's), an
  unreadable probe, the manifest's session details, an unparseable name
  pattern in the probe rules, recording start times (binary, Intan, Open
  Ephys NWB), NWB channel types, electrodes and TTL series, Epsych2 start
  times, unreadable output files, the analysis report's unit tables, a copy
  cancel that could not be signalled and a clean-up that could not list a
  dataset's outputs. They are listed in `documentation/README.md`; suite
  `test_DataPathWarnings` checks six of them.
- Provenance in every output: the release, git commit, branch, uncommitted
  changes and `git describe`, MATLAB, host, user and time (`ephysProvenance`),
  plus the run id and the full pipeline config when `EphysPipeline` writes it.
  `.mat` outputs keep it in `conversion.provenance` / `export.provenance`; the
  `.bin` sidecar, `settings.json` and the kCSD `meta` as JSON. Every writer
  takes `Provenance=`.
- Run records: `EphysPipeline.run` writes
  `<OutputRoot or Root>/pipeline_runs/<runId>_<name>.json` (steps, datasets,
  config, code, machine, Results) whether the run finishes, is canceled or
  fails; `EphysAnalysisRunner.run` writes `analysis_runs/<runId>_<name>.json`
  in the report folder. Analysis reports show the code version.
- `stringifyNonFinite` (moved out of `writeJsonFile`), `provenanceForJson`;
  suite `test_Provenance`.
- Recording-wide spike-detection thresholds: `detectSpikes(ThresholdScope=
  "recording")` measures each channel's noise over the whole recording in a
  first pass (the same chunks, context, artifact erasing and band-pass as
  detection; every sample counted once) and detects every chunk against it.
  `std` / `rms` are exact; `mad` / `percentile` come from a 0.05 µV histogram
  over ±2000 µV (`info.noiseEstimate` records how; a statistic beyond the
  range or below one bin leaves the channel degenerate, with a warning).
  `Spikes.ThresholdScope` in the config (default `"chunk"`, the behavior so
  far) and **Noise measured over** on the Spikes tab; the spikes file records
  the scope (`detected.info.thresholdScope`). Suite `test_ThresholdScope`.
- Unit quality metrics with SpikeInterface's definitions (`unitQualityMetrics`:
  firing rate, ISI violations ratio and count, presence ratio, amplitude
  cutoff, SNR, drift), every one checked against SpikeInterface's own values
  (`tools/golden/unit_quality_golden.py`, `pipeline/testdata/`).
  `EphysDataset.unitQuality` / `unitQualityOf` / `readSortedUnits(Quality=true)`
  add them to the units, over the span Kilosort4 sorted, cached per sort in
  `quality_metrics.json`. Good-unit criteria (`unitQualityCriteria`,
  `unitQualityPass`; the Allen Institute's thresholds by default) in the
  pipeline config (`Sorting.Quality`) and the analysis config
  (`UnitSelection.quality`, applied by `selectUnits`). `unitTable` columns;
  the exporters, the Export step and the standalone pipeline script carry the
  metrics (`UnitQuality`, `Export.UnitQuality`, on by default; a failure is a
  warning). Review tab: QC, ISIv, Pres, Cutoff and SNR
  columns, editable criteria, **QC report** (`writeUnitQualityReport`, one HTML
  page per sort). `sortSweep` sorts a dataset with several Kilosort4 settings
  on the same `.bin` and compares the sorts. Suite `test_UnitQuality`.
- `benchmarkDetection`: spike and artifact detection scored against synthetic
  ground truth (per-unit recall with its SNR; per-channel precision, duplicate
  and noise-crossing rates; artifact recall, coverage, edge errors and false
  intervals), with a JSON report. Suite `test_DetectionBenchmark` (tag
  `Benchmark`) holds the default settings to regression floors.
- `Project.SaveScript` (on by default; Project tab, **Save the pipeline script
  on each run**): each pipeline run saves the config's standalone script as
  `<Root>/pipeline_<name>.m` before its first step, replacing the one the
  previous run saved and naming the run in its header; a file of that name
  that no run saved is never overwritten. The run record names the script
  (`script`). `EphysPipeline.writeScript`, `EphysPipeline.ScriptFile`,
  `EphysPipelineScript.standalone(Note=)`; suite `test_PipelineScriptSave`.
- Response statistics in the analysis module: `responseStats` tests every
  unit with the Statistics and Machine Learning Toolbox. `signrank` compares
  the response window's rate with the baseline's over the epochs (two-sided;
  the direction comes from the one-sided tests). With a trial parameter,
  `kruskalwallis` tests the rates across its levels, giving `bestLevel`.
  The p values are adjusted over the units by `pAdjust` (Benjamini-Hochberg,
  Holm, Bonferroni; R's `p.adjust` results, checked against statsmodels:
  `tools/golden/padjust_golden.py`). `UnitSelection.response` (off by
  default) keeps only the units that respond: `selectUnits(..., Ref=,
  Selection=)` with the plot's events, plus the analysis app's
  **Responsive only** row. Suite `test_ResponseStats`.
- Population analysis: `populationAnalysis` puts every unit of an analysis
  config's datasets into one table. It holds each unit's PSTH, rates, the
  response and tuning tests (one correction over every unit or per
  dataset), per-level rates, PSTH peak and latency, and the quality
  metrics. `populationSummary` groups the units by subject, dataset, class,
  shank, depth bin or test outcome: counts, shares responsive and tuned,
  rates, latencies, and mean PSTHs and tuning curves. `renderPopulation`
  draws the PSTH, share, tuning and depth figures. `writePopulation`
  writes the CSV tables, the figures and a JSON record with provenance.
  `responseEpochs`; `responseStats(Tests=false)` gives the rates and
  per-level rates without the toolbox. Suite `test_PopulationAnalysis`.
- NWB 2 export: `EphysDataset.exportNWB` and the Export step's `nwb`
  format write `<Name>.nwb`. It holds electrodes on the probe, LFP / MUA /
  SPIKE (float32 µV with conversion 1e-6), AUX, the sorted units with
  their quality metrics, the paired trials, each digital line's pulses,
  the erased artifact periods as `invalid_times`, and the session,
  subject and provenance. Trial and pulse times are moved to the
  continuous clock. MATLAB stages the data (`stage.json`, `stage.npz`, one
  `.npy` per signal), and `nwb_export.py` writes the file with pynwb and
  checks it with nwbinspector. Findings of importance CRITICAL and above
  warn, and all of them go to `<Name>_nwbinspector.json`.
  `Export.NWB` holds the metadata (nothing is made up when it is left
  blank) and the Python; it is validated, and the Export tab edits it.
  `DatasetOutputs` finds the file (`nwb` kind, `NWBFile`, `NWB`). Suite
  `test_NWBExport`.
- `platformSupport`: the table of the features that depend on the operating
  system (`documentation/platforms.md`). The Windows-only pieces (copying,
  scheduled copies, the Recycle Bin, the resource monitor) refuse other
  platforms through it, with one kind of message naming what they use and
  the alternative; each keeps its own error identifier. On macOS and Linux
  the resource monitor now says it needs Windows instead of failing to
  launch. `openInSystem` opens a folder or file the platform's way (winopen,
  open, xdg-open). The seven places in the apps that open one now call it.
  Off Windows they had used four different fallbacks, and one ran macOS's
  `open` on Linux too. Suite `test_PlatformSupport`.
- Tables keep their sort: a header click in the preprocessing app's Project,
  Trials, Review units, Clean up and Artifacts Selection tables is kept when
  the app fills the table again (another dataset, a reload, an edit, a new
  preview) and in the next session (preference `TableSorts`); right-click →
  **Clear sort** returns to the app's own order. Rows keep their link to
  their dataset, unit, file or trial in any order, and the Clean up table's
  map from a row to the file it removes follows the sort. `TableSort`;
  suite `test_TableSort`.
- `CLAUDE.md`: standing instructions for Claude Code in this repository
  (which MATLAB toolboxes to use, and when to ask first).
- Rasters can sort each group's epochs by something other than trial
  order: plot option `rasterSort` (psth and raster; **Sort raster by** in
  the analysis app) takes `"stop"` (the stop event's latency) or a trial
  parameter, which `computePlot` copies onto the epochs. `renderRaster` and
  `renderPSTH` take `SortBy=`; the y label and the caption name the order.
- Plot aesthetics: right-click any part of an analysis plot (the app's
  preview, or any visible figure `renderPlot` draws into) and pick **Edit
  aesthetics...**. A modal window (`PlotAestheticsDialog`) lists every
  component drawn and edits colors, line styles and widths, markers,
  opacity, fonts, axes, legends and colormaps, with each change shown at
  once. A change goes to this component, the same one in every tile, every
  group of its role, or the rows ticked. **Reset**, **Cancel** and **OK**.
  **Remember for future plots** saves the changes as rules (role, group,
  property, value) with the plot (new plot field `aesthetics`, in the
  config) or for every plot of the kind (preferences, group
  `PlotAesthetics`). `renderPlot` applies the user's rules, then the
  plot's, after drawing; new options `UserAesthetics`, `Editable` and
  `OnRemember`. The renderers name everything they draw (`tagPart`).
  `PlotAesthetics`; suite `test_PlotAesthetics`. The script generator's
  `literal` writes struct arrays.
- Stacked PSTHs can draw each group's raster in its own row, just above its PSTH, instead of one raster
  panel above the stack: plot field `stackRaster` (`renderPSTH` option `StackRaster`), the plot editor's
  **Raster in each row, above its PSTH**. Its ticks can be one height in every row (`stackRasterEqual`) and
  each row can show at most a set number of trials, picked evenly over its sort order (`stackRasterTrials`;
  editor row **Row rasters**).
- The analysis app's plot list has **Copy from...**: another plot's settings onto the selected plots, of any
  plot type (a PSTH's units, alignment, bins and look onto a raster, say), part by part -- one box per editor
  section and the remembered looks, only the parts the two types share. Each plot keeps its id, type, title
  and enabled, and a source, epoch window mode or baseline mode its type does not take. New functions
  `copyPlotSettings` and `plotSettingParts`; suite `test_copyPlotSettings`.
- Event traces: a new figure panel type, `eventTrace` ("Event traces"), draws digital or derived lines as a
  logic analyzer shows them, on the figure's time axis, so it stacks flush above a raster or a PSTH. Each
  events layer is one line in a row of its own, named on the y axis; each interval runs from its onset to its
  offset, clipped at the window's edges. Options: `display` (`"bars"`: solid bars; `"line"`: a logic level that
  rises at each onset and falls at its offset), `trials` (`"overlay"`, the default: every epoch in the line's
  row, translucent, so the timing's spread shows; `"rows"`: a sub-row per epoch, in the raster's group order,
  with `groupBands`), `colorBy` (`"layer"`: the layer's color, else a palette color per line; `"group"`: the
  trial groups' colors, in the legend), `height`, `alpha`, `edgeColor`, `edgeWidth`, `lineWidth`,
  `lineStyle`, `showBaseline` with `baselineColor`, `baselineStyle` and `baselineWidth` (through the bars'
  middle, or at the level's low line) and `rowSpacing`. The parts are the aesthetics roles `eventBar`,
  `eventLevel`, `eventBaseline` and `eventGroupBand`. Its layers are events layers only (Validate refuses
  others; `categoryOf` gives `""`) and a line whose intervals have no offset after their onset is skipped with
  the reason. New template
  `"eventTrace"`, Figures tab Options rows for it, the private `computeEventTracePanel`,
  `drawEventTracePanel` and `epochIntervals`. See [Event traces](documentation/EphysAnalysisConfig.md#event-traces).
- Event traces: `trials "rows"` sorts its sub-rows as a raster (and a heat map of trials) sorts its rows,
  with the raster's options `rasterSort` (`""`, `"stop"`, `"event"` or a trial parameter), `rasterSortEvent`,
  `rasterSortOrder` and `rasterByGroup` (the defaults keep the order by group, then time), validated as the
  raster's and offered by the raster's **Sort rows by** rows in the editor (grayed out while overlaid); the
  order is the private `figEpochOrder`, now shared with `figTrialMatrix`, and the group bands follow each
  run of a group's sub-rows. In bars, `minWidth` (points, default 1; **Narrowest bar**) gives a bar drawn
  narrower than that, a zero-length interval among longer ones too (`epochIntervals` now keeps those), a
  tick that wide through its middle in its color and opacity (aesthetics role `eventTick`), so it shows at
  any zoom and in SVG / PDF / PNG exports. A session figure now holds an event-trace panel
  (`FigureSessionUnmerged` drops `eventTrace`): `combineSessions` concatenates every session's intervals and
  epochs as it does a raster's, so `"overlay"` overlays them all and `"rows"` gives each its sub-row, the
  series (sessions, subjects or all) as the panel's groups.
- Events layers can be drawn as a span (`eventsAs "span"`, Layers **Draw as** *a line from onset to offset*):
  on a raster each row gets a line from each interval's onset to its offset, clipped to the window; on a PSTH,
  continuous signal, heat map or spectrogram panel each trial group gets a line from the median onset to the
  median offset, near the top. Its look is the layer's EventMark `color` and the new `spanStyle`,
  `spanWidth` and `spanAlpha` (Layers row **Span line**); role `eventSpan`. See
  [Spans](documentation/EphysAnalysisConfig.md#raster-event-marks).

- Figures: a panel can be smaller than its cell, and the gaps between panels can be set one by one. A
  panel's new `size` (`[width height]`, its share of its cell, default `[1 1]`) with `align` (left, center,
  right) and `valign` (top, middle, bottom) sizes one panel apart from the others of its row or column
  (the Figures tab's Arrangement rows **Panel size**, % of the cell, and **Align in cell**). `grid.spacing`
  takes `"custom"`: `grid.gapUnits` (`"px"`, or `"%"` of the mean row's plot height / column's plot width,
  so a figure keeps its look at any size), one gap each way (`grid.rowGap`, `grid.colGap`) and, to set gaps
  apart, the lists `grid.rowGaps` (between rows i and i + 1) and `grid.colGaps`; `placePanel` and
  `removePanel` keep the lists sized to the grid (Remove still undoes Add). A gap is the clear space
  between neighboring panels' labels, so labels never collide and 0 is flush. The Arrangement's
  **Spacing...** opens the new Panel spacing window (`private/figureSpacingDialog`): a preset or custom,
  px or %, the one gap between rows and between columns, a table of every gap, Apply / OK / Cancel. The
  schematic draws each panel at its size and alignment and the gaps in proportion. Validate checks the
  new fields; `EphysAnalysisConfig.GridSpacings`, `GridSpacingPx`, `GridGapUnits`, `PanelAligns` and
  `PanelVAligns` list their values. See [grid](documentation/EphysAnalysisConfig.md#figure-layout-and-observe-fields)
  and [the Spacing window](documentation/EphysFigGenApp.md#figures-tab).
- The analysis app's Dataset drop-downs (Alignment and Figures tabs) name each dataset with
  what it holds of spikes: *subj1_day1  (14 units)* once its sorted units have been counted (the first
  time it is opened in a session, from the units its Data tab reads, so no share is walked for them;
  until then the name alone), *(detected only)* or *(no sorting)*. The Figures tab's Observation
  drop-down ends a sorted unit's label in its number of spikes (*su12  ch 7  -320 µm  (5,210 spikes)*)
  and a detection channel's in its detections; the figure's pick is still remembered by the label
  without the count. New private `refreshDatasetLabels` and app property `DatasetUnitCounts`. See
  [the preview's controls](documentation/EphysFigGenApp.md#figures-tab).
- **Favorites**: star (on / off) a dataset, a channel or a sorted unit to find it again. The stars are kept
  beside the data, in `<Name>_favorites.json` in the dataset's output folder, so they travel with it to the
  lab's share, another PC or another user; Scan reads them and each toggle writes at once. In the analysis
  app: a **★** column in the Data tab's datasets table, a **☆** toggle beside the Dataset drop-downs
  (Alignment and Figures tabs) and one beside the Figures tab's Observation drop-down, which stars the unit,
  channel (a detection channel is starred as its channel) or dataset previewed; starred items start with
  **★** in those drop-downs. A **Favorites** drop-down on the Alignment and Figures tabs lists every star of
  the scanned datasets, with a filter field that narrows it as you type; picking an entry makes its dataset
  active and previews the unit or channel when the selected figure observes that kind. A unit's star is
  recorded with its sort (the sorting folder and the size of its `spike_times.npy`), so a new sort shows
  none of the old stars rather than moving them to other units. A read-only output folder leaves the star
  off and says why in the status bar. Scripts use the new `DatasetFavorites` class. See
  [Favorites](documentation/EphysFigGenApp.md#favorites),
  [the script API](documentation/EphysAnalysis.md#favorites-stars) and
  [the file](documentation/file-formats.md#favorites-name_favoritesjson).
- Time left for long operations, in the same words in both apps (*about 40 s left*, *about 3 min left*,
  *about 1 h 20 min left*), from the new `ProgressClock` (pipeline/): the time per fraction so far, shown
  once 1% is done and 5 s have passed, smoothed so it counts down steadily. The pipeline app's Run tab says,
  beside the step's message, the step's time left and the run's elapsed time (*about 3 min left in this
  step, then 2 more steps · 12 min elapsed*; on the run's last step, *about 3 min left in the run*). The
  analysis app's run dialog (**Run**, and the Figures tab's **Generate**) adds it to its message. The
  pipeline app's **Detect / Preview** (Artifacts tab), **Refresh metadata**, the trials prefetch, **Clean
  up** and the Review tab's **QC report** (now counting the good units' waveforms instead of an
  indeterminate bar) say it too.
- With the weighted CAR (Reference WCAR) the app no longer waits silently while the state is worked out:
  **Detect / Preview** and the Visualize tab (*As the pipeline*) work it out first under their dialog,
  which says the window and the time left (*Weighted CAR: state, window 12/80 · about 40 s left*); the
  results are the same. In a Run its windows move the step's **Current** bar (Sorting: a quarter of the
  dataset after its artifact intervals; Spikes: half of what is left; an automatic detection: its first
  half) instead of holding it still; `EphysPipeline.prepareWCARFor` takes the span and says whether it
  worked the state out.
- Writing the analysis report reports its progress (*Writing the report: page 3/12*, sections for the
  HTML), in a share of the run of its own: `writeHtmlReport` and `writePdfReport` take `ProgressFcn=`, and
  so does `writeUnitQualityReport` (each good unit's waveform). Selecting a dataset in the analysis app
  says which one of how many it is loading, and Scan names the root it scans.
- `splitTrials`: assigns trials to cross-validation folds (or a train/test split) in blocks of consecutive trials;
  trials whose windows overlap always share a fold (`S.fold`, `S.group`, `S.train` / `S.test`). `Blocked=false` deals
  whole groups out at random (`Seed`, a private random stream); `TestFraction` makes a two-fold split whose test fold is
  the last block of the session.
- `mTRFExport.folds(M, K)` regroups a package's trials into folds with `splitTrials` (overlapping trials together,
  blocks in time order; `K = Inf` is leave-one-trial-out), and `mTRFExport.overlaps` says which windows overlap an
  earlier one. `epochMatrixMTRF` warns (`mTRFExport:Overlap`) when its epochs overlap; the mTRF browser script
  cross-validates over `opts.folds`.
- `NeuroGLMExport.split(expt, TestFraction=)`: the trials to fit and the trials to hold out, by `splitTrials`.
- `EphysDataset.exportNWB` reopens the finished file with pynwb and compares its units with the staged arrays (the
  number of units, of spike times, and a SHA-256 of the spike times): `OUT.verified` is `"verified"`, or `"unchecked"`
  with the warning `EphysDataset:exportNWB:Unchecked` when the file cannot be read back; a difference is the error
  `EphysDataset:exportNWB:Mismatch`. `nwb_status.json` carries the result (`verified`).
- `kcsdEstimate` takes cell arrays of profiles (`{pos1, pos2, ...}`, `{pots1, pots2, ...}`, with `PerProfile=` for
  options that differ) and runs them in one Python process; `kcsd_estimate.py` takes numbered jobs.
- Pipeline app: before a run, one question, "Run <steps> on <n> datasets?" with **Run**, **Show plan** and **Cancel** and a
  *Don't ask again* box (the preference `ConfirmRun`; **Run > Ask before running** turns it back on). A rehearsal is not
  asked about; `runPipeline(Confirm=false)` skips the question.
- Pipeline app: a run that ends with failed datasets says "k of n datasets failed:" with each one's step and message and
  **Show results** / **Show log** buttons; closing the app during a run asks "A run is in progress (<step> i/n). Closing
  cancels it after the current dataset." (**Keep running** / **Cancel run and close**).
- Pipeline app: double-clicking a row of the Run tab's **Issues (Validate)** table goes to the setting it is about (its tab,
  the control scrolled into view, marked and focused; `issueTarget`, `openSetting`).
- Pipeline app: an amber tab reads "Probe !" and a red one "Run x", and the status bar's right side gives the selected tab's
  first reason; a red banner on the Run tab shows while the Sorting tab's **Dry run** box is ticked.
- Pipeline app: the Project tab shows a "No project is loaded yet." card with **Choose project root...** and **Try with
  made-up data** until a project is scanned; **Help > Keyboard shortcuts and right-click menus** lists the shortcuts and the
  right-click menus; a hint line under the Project table says what the right-click menu offers.
- Pipeline app: the startup window has a **Skip scan** button (`AppSplash.offerSkip`, `skipRequested`) for a slow network
  share; the Project tab's Open Ephys source settings have an **Event stream** field
  (`Acquisition.OpenEphys.EventStream`); the Artifacts tab has **Also test the unreferenced signal for common-mode
  artifacts** (`Artifacts.CommonModeUnreferenced`).
- `AppDialog` (`pipeline/`): the alerts the apps share. `failure` / `alertFailure` word a failure as "Could not <action>
  on <subject>.", the message, "Try: ..." and "Details: ..."; `noProject` / `alertNoProject` are the one "No project is
  loaded" message with a "Go to <tab> tab" button; `showText` is the small window the Help menus' "Keyboard shortcuts
  and right-click menus" use. `AppDialog.capture(true)` keeps the alerts in `AppDialog.captured()` instead of showing
  them, so the tests read what would be shown.
- Dataset browser: a dataset that gave nothing is said so. Its Cached cell reads "skipped: no sorted units" or "error"
  in red (an error keeps no part, so the browser remembers the failure while the outputs and the settings are the
  same), the status line names them after a Compute, `forEach` or Load ("2 not computed: recA (no sorted units), recB
  (error: ...). Details... lists them."), and **Details...** (and **Details of the last run...** in the table's
  right-click menu) opens a window with a row per dataset and kind of Data and the whole reason. `B.runDetails`,
  `B.notComputedText`, `B.showDetails`; `DatasetRuns.message(name, key)` returns why a dataset was skipped.
- Analysis app: double-clicking a row of the Export tab's issues table goes to what it is about (a Source issue to the
  Data tab's box, a Defaults issue to the Alignment tab, an Export or Report issue to its box, a Figures issue such as
  `<figure>.<panel>.layers(2).source` to the figure, panel, layer and section of the editor); a row of the plan or of
  the results shows its figure and dataset on the Figures tab (`onIssueActivated`).
- Analysis app: **Add Raster + PSTH** beside **Add** (and in the empty preview, which is now a card with the button)
  adds a unit's raster flush above its PSTH, built from the config's own panel defaults. A gray line under the preview
  reads "Right-click the plot to change colors, fonts and labels."
- `figureSkipRemedy`: a skip reason in plain words with what to do about it ("No LFP signal: switch on LFP in the
  pipeline's Signals tab and run it.", "No paired trials: approve the pairing on the pipeline's Trials tab."). The plan
  and the results of the Export tab have a `WhatToDo` column, and the Figures tab's preview says it when a dataset
  cannot draw a figure. The reasons of `figureSkipReason` stay as short as they were.
- **Help > Keyboard shortcuts and right-click menus** in the analysis app (the old "Figures tab keys" window, with the
  right-click menus added) and in the dataset browser (a small window); "Right-click for more" hints under the
  datasets tables.

### Changed

- Pipeline app: the Project table's **Tags:** filter works as the dataset browser's: a **not** list leaves out the
  datasets holding any of its tags, and **search** (was *search tags*) looks for every word in the name, key and tags.
  `datasetFilter` (and `test_DatasetFilter`) moved from `analysis/` to `pipeline/`, so the app needs no `analysis`
  folder for it.
- Analysis app, Data tab: **Subject:** terms are matched literally apart from the wildcards `*` and `?`; a regular-expression
  character such as `.` or `(` no longer acts as one. See
  [The filter](documentation/EphysDatasetBrowser.md#the-filter).
- Analysis app: **Test report** and the Export tab's **Export preview** swapped places. The Figures tab's column of
  buttons now holds **Export preview** (under **Redraw All**; the one under the preview stays), and the Export tab has
  **Test report** between **Plan** and **Run**. **Ctrl+U** on the Figures tab still runs the Test report.
- Scanning datasets is faster, most of all over a network share. `DatasetOutputs.refresh` reads a `-v7.3` file's
  variable names from its HDF5 root group, which is about ten times faster there than `whos('-file')`. It keeps
  what it read from each output file (variables, or a `.npz`/`.nwb`'s tool, and the dataset and `sourceFolder` its
  provenance names) in a new **`OutputFileIndex`** on this machine
  (`%LOCALAPPDATA%\ephys_analysis\output_index.mat`, or `EPHYS_OUTPUT_INDEX_FILE`), by path, size and
  modification time, so a later scan opens only new or changed files. The analysis app fills its datasets table
  and Dataset labels twice per scan (after the scan, and for the first dataset opened) instead of four times
  (`HoldDatasetViews`); each fill checks every dataset's files. On the lab share's 40 datasets
  (186 files), the analysis app's scan went from 125 s to 42 s the first time and 4 s after that. See
  [Discovery](documentation/DatasetOutputs.md#discovery).
- Review tab: the **Sort** dropdown is gone. The Datasets table has a **Sort** column instead: each row's cell
  picks which of that dataset's sorts to review (a dropdown of the sorts found under the datasets' output folders,
  or **(in use)**, the default, the dataset's own). Showing a dataset loads the sort its cell picks. The pick is for
  review only and is kept for the session; **Use this sort** makes the sort shown the dataset's own and resets the
  cell to **(in use)**.

- Figures tab: **Unit report** is now **Test report** (`onTestReport`, `test_report.html`, Ctrl+U as before), and
  it holds the figures of the dataset too: `run(Observation=)` draws a figure of the dataset for the dataset
  instead of skipping it, and with a figure of the dataset selected (the dataset picked) the report draws the
  dataset's figures. The figures across sessions stay out (they match observations across the datasets) and are
  now listed as skipped under *Across sessions* with why. See the
  [Figures tab](documentation/EphysFigGenApp.md#figures-tab).

- Figures tab: a switch between figures is faster. Each figure keeps its observation list (`FigurePickers`:
  `keepFigurePicker`, `takeFigurePicker`), so a figure shown again takes its own list, count line and pick back
  instead of running `figureObservations`, unless what the list is made from changed (its observe block, event,
  selection or sorting, the dataset or the ticked ones); a scan, another config and a star or note set or cleared
  forget the kept lists (`forgetFigurePickers`). The editor sets only what changes: `formLayout` and
  `layoutFigureEditor` compare a control's `Layout.Row`, the row heights and the headers before setting them
  (setting `Layout.Row` to the same row costs as much as a move) and a hidden row keeps its own place below the
  shown ones; the drop-downs' lists (`setChoices`, the Observe list, Stack, the aggregate, the *Figure:* picker) are
  set only when they differ; the editor is scrolled back only when its scroll differs, so the switch waits for one
  redraw, not two. Property updates sent to the view per switch: about 390 before, 65 now. A switch between two
  drawn figures on the synthetic test project, timed side by side with the old code on a loaded machine: 3.0 s and
  3.5 s median before, 2.2 s and 2.6 s now.
- Faster app startup. MATLAB spends most of an app's start making the window's components and their views, so
  the analysis and pipeline apps no longer paint the hidden window while they start (`setStatus`, `onScan` and
  `selectDataset` skip `drawnow` while the splash is active): it is laid out once, when it shows. Every tab
  but the one the app opens on (Data, Project) keeps its contents hidden until it is first shown (`revealTab`
  in `onTabChanged`), so that layout covers one tab; the analysis app's Figures tab, three quarters of its
  components, is laid out on its first visit instead. The analysis app also leaves the Alignment tab's epoch
  count and diagram until that tab shows, restores the figure editor's collapsed sections without laying it
  out twice more (`applyConfig` does), and `formLayout` sets only the properties that change (a set costs as
  much when the value stays). On the synthetic test project, with the last config's three figures reopened
  and scanned, the analysis app's warm start went from about 28-31 s to 17-19 s on a loaded machine (cold 68
  s to 49 s); the first visit of the Figures tab takes about 6 s more. The pipeline app's warm start on that
  project went from about 23-25 s to 17-21 s (cold 58 s to 51 s); a tab's first visit takes about 2-3 s more.
- Figures tab: **an edit redraws only what it changed.** What an earlier preview computed on the same data is
  taken again: `figureCompute(..., Reuse=K0)` returns `[F, K]` and reuses each step (skip reasons, epochs, each
  panel's layers) whose inputs are the same, keyed by `figureDataSpec` (the spec without what only the drawing
  reads), so an edit of the looks computes nothing and an edit of one panel computes that panel;
  `EphysAnalysisRunner.computeFigure(..., Reuse=true)` keeps them in `FigureCache` (up to `FigureCacheMB`,
  forgotten by `clearSources`). `renderFigure(..., Reuse=true)` keeps the panels of the target's last drawing
  that would be drawn alike and draws only the others, redoing the legend, title, looks and layout over all of
  them. The right-click menus are made with **Edit aesthetics...** alone and get their other items when they
  first open (`PlotAesthetics.fillMenu`, `menuOf`, `addMenuItem`; "Data tip fields..." too): made at once, the
  menu items took most of a preview's drawing time. On a synthetic dataset of 200 trials (compute, draw and
  paint, medians) an edit of one panel's looks went from 1.3 s to 0.6 s on a raster + PSTH and from 3.7 s to
  0.9 s on a six-panel figure; another observation (all computed and drawn) from 1.9 s to 1.2 s and from
  4.1 s to 2.7 s.
- A PSTH panel's `options.stack` is a string (`"off"` | `"groups"`; it was `true` / `false`), and a continuous
  panel's `options.display` (`"lines"` | `"stacked"`) is gone: its stack of channels is `options.stack "items"`.
  A continuous panel's `stackSpacing` is a multiple of the row height (default 1.1), no longer an offset in the
  signal's units (`NaN` = automatic); a migrated version 1 evoked stack drops its `Style.StackSpacing`. The
  editor's continuous **Display** and **Stack spacing** rows became the shared **Stack** row; the New panel
  window's continuous **Display** is its **Stack**. A PSTH stack's row height now covers the bands too.
- A panel's `yLim` is used only with `yLimMode "fixed"`; with the default `"auto"` a stacked panel scales each
  row to itself (pick *Shared by rows* for the earlier one-scale stack).

- The probe map is drawn as a probe: each shank a pale body with a pointed tip behind its sites, named
  *Shank k* under the tip, with an x tick at each shank; sites are circles (filled in the color scale, open
  without a value), channel numbers on each site's outer side, the units' positions dark dots ringed in the
  ground's color, the color bar named for the value (*Firing rate (Hz)*, *Spikes*, *Units*). A units-per-site
  map draws a site with no unit as one without a value, with a color step per count. The axes have no box
  unless the design or the panel's **Box** gives one. The built-in designs follow: Talk's unit dots are no
  longer 16 pt blobs (its sites are larger, its observed ring 20 pt), Night's sites have a light edge so the
  darkest heat color still shows, Tufte's a gray one, Gray panel draws white shanks without a grid, and no
  design turns the observed unit's red ring black or white any more.

- Figures tab: **Preview**, **Generate**, **Unit report**, **Auto** and **<** **>** stand in a column of
  their own at the left of the header, beside the Dataset, Observation and Favorites rows; **Design** and
  **Save look as design...** sit right of Dataset and Observation, **Export code** left of **Open in window**
  under the preview. Every one of these buttons has a key, named in its tooltip and in the tab's **?** list
  (`pressFigureButton`): Ctrl+P Preview, Ctrl+G Generate, Ctrl+U Unit report, Ctrl+T Auto, Ctrl+E Export
  code, Ctrl+W Open in window (Cmd on a Mac), Page Up / Page Down < and >.
- Figures: raster ticks are drawn in each trial group's color, as the PSTH draws its traces (they were black, with
  the group's color only on a pale band behind its rows): one line object per group, tagged `rasterTicks` with
  the group's label, so the aesthetics editor and rules reach each group's ticks. `options.tickColor` `""` is
  the groups' colors (a color: every tick), and a raster layer's own **Color** overrides both. The pale bands
  are an option, `options.backColor` `"none"` (the default), `"groups"` or one color; the legend swatches are
  ticks. The designs no longer set the ticks' color (their tick widths stay).
- Analysis app opened on a folder (a project root, or one dataset's output folder; the pipeline app's **Open
  analysis app** and its Tools panel open it so): it reopens its last config (`LastConfigFile`) with its
  figures, the config's source switched to that folder's (`Mode` "project" with `Root`, `OutputRoot`,
  `NamePattern`, `Recordings` and the selection, or "folders"), then scans. The config is then unsaved and
  the status bar says so (**Save** writes the new source to its file). With no last config, or one that
  cannot be read, it makes the `<folder> quick look` config as before. A `.json` source still opens as it is.
- The baseline Modes each panel type takes are one list, `EphysAnalysisConfig.baselineModes(type, source)`,
  read by `validate`, the figure editor (`figureEditorChoices`) and `adoptPanelOptions` instead of three copies.
- A stacked PSTH (**Stack**) draws its first trial group's row on top, as a raster lists its groups, so a
  raster panel above it runs through the groups and their colors in the same order (it was the first at
  the bottom). **Order** in Trial selection picks which end is on top for both.
- The Figures tab: **Add** makes a blank figure and opens the New panel window for its first panel
  (Cancel leaves it blank); **Duplicate** names the copy *&lt;id&gt; (2)* (the next free number) instead of
  `figure_<n>`. The editor's Arrangement section is titled **Panels** and its Panel section **Selected
  panel** (their keys, `arrangement` and `panel`, and their Ctrl+2 / Ctrl+3 stay). A figure added without an
  id (`addFigure`) has an automatic id instead of `figure_<n>`.
- The Figures tab's **Design** drop-down and **Save look as design...** sit right of the **Dataset** and
  **Observation** drop-downs, which take a row each under **Preview**, **Generate**, **Auto** and **<** **>**,
  so they keep their width at the default window size.
- Figures: each panel's Options hold all of its own options (bins and smoothing, measure, baseline with its
  window and auROC settings, mask after the stop event, the waveform inset, and the type's own). "Apply to
  all panels" (Options) now copies this panel's values of the rows several types share (bins, smoothing,
  measure, baseline with its window and auROC, mask, waveform inset; `EphysAnalysisConfig.sharedFieldsOf`)
  to every other panel whose type has them, the baseline only where that type takes the mode, and its
  other options onto the other panels of its own type; the status bar names each panel that changed and
  its options, and the panels that kept their baseline. It is on when another panel has one of those rows
  or is of the same type. `adoptPanelOptions` does this and returns what changed (`[fig, changed]`).
  "Re-link all panels" (Panel alignment) re-links only the event reference, epoch window and trial
  selection (`relinkPanels`), and is on while a panel has its own. Validate checks each panel's own
  options field by field. The figure editor's section keys are Ctrl+1 to Ctrl+9: Panel alignment
  Ctrl+7, Layers Ctrl+8, Options Ctrl+9 (nothing on Ctrl+0). A version-1 plot's bins, measure,
  baseline, auROC, mask and waveform go into the options of each migrated panel that has them. See
  [Copying options between panels](documentation/EphysAnalysisConfig.md#copying-options-between-panels)
  and [Figures tab](documentation/EphysFigGenApp.md#figures-tab).
- A figure's `observe` block names the data it is drawn for in one field, `observe.data` (constant
  `ObserveData`): `"units"` (each sorted unit), `"detected"` (each channel's detections), `"LFP"`,
  `"MUA"`, `"SPIKE"`, `"AUX"` (each channel of that extract) or `"dataset"`. It replaces
  `observe.kind` (with its `"auto"`), `observe.source` and `observe.signal`, and `ObserveKinds`.
  `observeKind(fig)` now follows `observe.data`, and `figureFor` adds `observe.kind` to the spec;
  `addFigure` gives a figure without `observe.data` (every template) what its following layers read
  (new `followedData`: units, else detected, else the first signal, else the dataset). Validate checks
  `<figure>.observe.data`, and warns on every unit or channel observation no layer follows. The
  Figures tab's Observations section starts with one **Observe** drop-down of those data types (what
  the active dataset holds first; a type it lacks marked *(not in <dataset>)* and still selectable),
  and the rows under it follow the choice; **Spike source** and **Signal** are gone. A new figure in
  the app observes its template's data when the active dataset holds it, else the first type it holds,
  and a figure observing the dataset that gets its first following layer (a panel added to a blank
  figure) observes what that layer reads.
  See [Figure, layout and observe fields](documentation/EphysAnalysisConfig.md#figure-layout-and-observe-fields).

- The analysis config is version 2: it holds `Figures` only. A version 1 file is migrated once when it
  is loaded (`load`, and `fromStruct` for a struct whose version is 1): every plot becomes a figure of
  the same id, every session plot a session figure (`match "pool"` becomes `"site"`, aux looks are
  remapped or dropped, a behavior plot is not migrated), and every note is a `LoadWarnings` line, the
  first reading `config version 1: N of M plot(s) and ... migrated to figures; saving writes version 2`.
  Saving writes version 2; any other version is `EphysAnalysisConfig:BadSchema`; a version 2 file that
  still holds `Plots` or `SessionPlots` gets the unknown-field warning. The migration lives in the
  class's private `legacy*` functions. See [Loading a version 1
  config](documentation/EphysAnalysisConfig.md#loading-a-version-1-config).
- "No figure is enabled." replaces the rule that counted plots, figures and session plots (it counts
  figures and session figures); the `units.response` checks moved to the Figures block, on figures that
  observe units (`<figure>.observe.units.response.*` and each spike layer's); the `Export` file-name
  warning counts the enabled figures.
- `EphysAnalysisRunner`: `run(Datasets=, Figures=, SessionFigures=, Export=, Report=)`, `plan(Datasets=,
  Figures=, SessionFigures=)` and `runDataset(k, Figures=, ...)` take figures and session figures only.
  The run record is schema `ephys-analysis-run/2` with `figures` and `sessionFigures` (no `plots` or
  `sessionPlots`). Reports count "N figure(s)"; `addReportFigure` and `newExportFigure` take figures
  only; the errors of the shared drawing helpers are `renderLayout:BadTarget`, `rasterInto:NoSortEvent`
  and `rasterInto:NoSortColumn`. The generated standalone script holds figures and session figures only,
  and passes each figure's auROC calls to its caption (`Auroc=acalls`).
- A figure's caption (`figureCaption`) says what an auROC PSTH or heat map's cutoff called, as the plot
  caption did: `figureCaption(spec, T, Auroc=CALLS)` takes one `figureAurocCalls(F)` result per
  observation, and the runner and the standalone script pass them.
- Plot designs and aesthetics are kept per panel type. `PlotDesign.kindNames()` lists the kinds a
  design's `kinds` and the user's remembered rules can name: every panel type, `"figure"` and the
  Chronux result kinds; a design key that is none of them (a retired plot kind) is dropped with the
  warning `PlotDesign:UnknownKind`. `PlotDesign.capture` reads the editing context `renderFigure` keeps (or takes `Spec=`) to tell each tile's panel type: the axes of heat map, probe map, unit correlation and spectrogram panels give rules for those panel types, the rest common rules. The roles of the retired
  plots (`auxTrace`, `auxSem`, `auxImage`, `auxGroup`, `auxScale`, `behaviorMean`, `swarm`, `violin`)
  are gone from `PlotAesthetics.roles()` and the built-in designs. The aesthetics dialog reads "Figure
  aesthetics", "This figure" and "Every figure (my preferences)" for a figure.
- The pipeline's Analysis step runs figures and session figures only (a plot of a version 1 config runs
  as the figure it migrates to), and counts them in its logs, plan and dry run. A version 1 analysis
  config is migrated on every read there, so the pipeline's validation gives one warning, `analysis
  config <file> is version 1: open and save it in the analysis app to migrate it once`, instead of every
  note; the sorted-units rule reads the figures (a figure that observes sorted units or has a `units`
  layer, session figures included). The pipeline app's Analysis tab lists the config's figures (Figure,
  Observe, Panels, On) and the pipeline diagram's Analysis box reads them.
- The analysis app's Figures tab has the Design row: the "Design:" list (also the Design menu) and
  **Save look as design...**, which captures the figure preview's look per panel type from the panels as drawn, as the preview's right-click **Save this look as a design...** does, and refuses while the preview is out of date. Unticking a dataset marks a session figure's preview (datasets "ticked") out of date and rebuilds its observation list. The toolbar's **Preview** shows the Figures tab,
  lists the selected figure's observations and previews it. Escape cancels a panel drag and Page Up /
  Page Down step the observation, on the Figures tab only, as Ctrl+digit goes to its sections. The epoch
  diagram opens for the selected figure by default (modes "figure" and "defaults"). **Open config...**
  writes every load warning to the Log tab, a version 1 file's migration notes included. The Export tab
  says "Figure parameters", **Plan** reads "Plan: n of m figure run(s) and n of m session figure run(s)
  will draw.", **Run** takes the enabled figures and session figures, the unit-mapping editor has no
  plot target, and the Event sequence window has no mark-list mode.
- The documentation drops the plot kinds: the config page's Plots, Session plots and Converting a plot
  sections, the app page's Plots and Sessions tabs and Plot kinds (now Panel types), the Analysis page's
  session plot, renderer and result-cache text. The shared reference sections (auROC, raster sort and
  event marks, unit waveforms, aux signals, error bands, panel notes and overlays, stacked PSTHs,
  waveforms panels) now describe panels and figures.
- A plot's raster marks, `rasterEvents`, are a list of marks, each an event reference (with or without a
  sequence; `which "all"` and `scope "recording"` by default) with its own `marker`, `size` and `color`
  (`EventMark`). The old `lines`, `edge`, `scope`, `sequences` and one look for all marks are gone: a line's
  events are a mark with no steps. New functions `eventMarkRef`, `rasterMarkLabels` and `rasterMarkLooks`.
  The analysis app's plot editor has an **Event marks** section of its own (between the kind's options and
  Appearance, no Ctrl+number key): **Sequences** (**Edit...**: the *Event sequence* window, a mark per
  sequence) and **Each mark**, a table of every mark's marker, size and color.
- The synthetic data generator (`SyntheticDesign`, `syntheticModel`, `makeSyntheticRecording`, the app's
  Synthetic tab, `makeSyntheticProject`) writes deliberately simple, exactly known signals for
  validating the pipeline and the time-locked analyses. Units have one fixed waveform (a negative
  Gaussian trough of `AmplitudeUV`, sigma 0.2 ms) on their `Channel` only, every spike the same size,
  and fire as a Poisson process whose rate is `BaselineHz` x `Gain` from `LatencyMs` to `LatencyMs +
  DurationMs` after the event's edge (optionally scaled by an Epsych2 `Parameter`). LFP rows are
  evoked potentials only: a raised-cosine deflection of `AmplitudeUV` from `LatencyMs` to `LatencyMs
  + DurationMs`, peaking halfway, on `Channel` or (NaN) every channel. The background is white noise
  (`NoiseUV`, 10 uV) plus a 2 Hz sine (`SineUV`, 100 uV), which keeps the artifact detector's
  running-RMS threshold above spikes and evoked potentials as on real recordings. The accelerometer
  inputs are constant, 0.1 V higher while the trial line is on. The built-in design's units have
  fixed amplitudes (200 down to 60 uV) and rates (5 Hz): half of them x5 from 20 to 220 ms after Stim
  onset, the third silenced from 0 to 500 ms, with a -150 uV evoked potential from 20 to 70 ms. The
  design file schema is `ephys-synthetic-design/2`; older designs are refused by `SyntheticDesign.load`
  and not restored from the app's preferences. `SyntheticDesign.newLFP(event, name)` drops its kind
  argument and `validate` its sample-rate argument. `benchmarkDetection` takes `NoiseUV` and `SineUV`
  instead of `WidthMs` and `Background`; `test_DetectionBenchmark`'s ceiling on isolated noise
  crossings is 1.5 Hz (Gaussian noise gives about 0.95 Hz at 4 x MAD).
- Analysis grids (PSTH, raster, tuning, evoked butterfly and grid, heatmap,
  unit correlation) are labeled once, on their tiled layout: one x label
  under the whole grid and one y label beside it (a PSTH with rasters names
  the rates, then the rasters' rows), with the plot's title above. The
  tiles keep only their own titles. A grid's legend goes east of the grid
  when Style `LegendLocation` is `"auto"`, rather than in its first tile.
  The aesthetics editor and designs reach the grid's labels as the plot's
  own `xlabel` and `ylabel`. **Labels on corner tile only** (Style
  `CornerLabelsOnly`) is gone.
- `EphysAnalysisConfig.addPlot` gives a plot added without a source its
  kind's first source (LFP for an evoked potential; trials for a behavior
  plot), as the app's Add does.
- A psth or raster plot sorted by a trial parameter the dataset lacks is
  skipped ("no trial parameter X") instead of failing when it runs.
- Pipeline app: the Run tab always shows the run diagram and the Resource use
  panel (CPU, memory, disk and GPU). The **Show the run diagram** and
  **Monitor CPU, memory, disk and GPU** switches and their `ShowRunDiagram`
  and `MonitorResources` preferences are gone. The resource sampler starts the
  first time the Run tab is shown (also by Validate, Plan and Run) and runs
  until the app closes.
- Pipeline app: the text that named Kilosort4 for any sort now names the
  sorter. The Run diagram's Sorting step, the Artifacts tab's **Erase in
  sorting** and the Sorting tab's SpikeInterface note follow the selected
  sorter. The background-run label, the queue, **Stop runs...** and the
  close and restart prompts name the sorter of the runs they act on
  ("sorting" when the runs come from more than one sorter). The tooltips,
  Clean up's **Sorting** box (which covers the `si_<sorter>` folders too)
  and the Sorting log are worded for any sorter. Text that only applies
  to Kilosort4 still names it: its parameters, the probe `.json` format,
  `temp_wh.dat` and the GPUs.
- The MUA follows Lakatos et al. (2005, J Neurophysiol 94:1904): band-pass
  `MUA_bpLoHi`, rectify, then a zero-phase 4th-order Butterworth low-pass at
  `MUA_IntegrationHz` (the "integration", 1000 Hz), all at the recording
  rate, then resampled to `MUA_Fs` (2000 Hz). The moving mean after
  resampling is gone: it smoothed the envelope to about 500 Hz and put it
  half a sample (0.25 ms at 2 kHz) late. `MUA_IntegrationHz` is now the
  low-pass cutoff and must be at most `MUA_Fs / 2`
  (`EphysPipelineConfig:SignalsMUAIntegration`,
  `EphysDataset:deriveSignals:MUA_IntegrationNyquist`).
- The QC report (`writeUnitQualityReport`, the Review tab's **QC report**)
  lists the units labeled good first, sorts its table by a click on a
  column header (again: reversed; a third time: back), and draws each good
  unit's mean waveform on its peak channel: the mean and SD of up to
  `WaveformSpikes` (100) of its spikes cut from the sorted `.bin`, else its
  template. A good unit's label in the table links to its waveform.
- The common reference has a config section of its own: `Reference` with
  `Mode` (`"none"` / `"car"` / `"cmr"`), `BadLow` and `BadHigh` (0.3, 2). It
  replaces `Artifacts.Reference`, `Artifacts.ReferenceBadLow` and
  `Artifacts.ReferenceBadHigh`, since every step that reads the recording
  takes it. It is always validated (issues under `reference`), saved as its
  own JSON object and carried onto every dataset's `ArtifactConfig` as
  before. `EphysPipelineConfig.artifactConfig(A, R)` takes both sections.
  The Artifacts tab's panel is titled "Common reference, for every step
  (config: Reference)" and lists the reads it applies to.
- The Intan readers filter a recording's pre-3.0 notch files as one stream:
  no step or ringing at file boundaries. Windows and chunks start the filter
  1.76 s before their first row instead of reading whole files; `readData`
  carries the filter state from file to file; `read_Intan_RHD2000_file_modified`
  takes `Notch=false`.
- `EphysDataset.setTrialPairing` returns `[file, saved]`; the Trials tab's
  Approve no longer writes the manifest twice.
- PDF reports are joined from the pages the runner (and the standalone
  script) drew and exported, with the Apache PDFBox library MATLAB ships; no
  page is drawn twice and no result is kept. A run with both reports took
  about half the time on the test fixture. `addReportFigure` takes `Pages=`;
  `writeHtmlReport` no longer takes `EmbedFormat` / `Dpi`.
- The auROC cutoff warnings are `aurocCall:WideCutoff` /
  `aurocCall:NoCutoff`. `populationAnalysis` builds its epochs with
  `Baseline`, so the PSTH and the auROC share them.
- The pipeline app's Help opens `Run-and-Flow-Tabs#diagram` and `#run`, the
  headings of the page generated from `documentation/`.
- Test descriptions in `documentation/` match the suites; the README table
  lists every suite.

- The analysis app's parameter lists (group-by, tuning x axis and series,
  tuning-test parameter, the dataset's Parameters table, the filter help's
  columns) offer every trial column, `RespCode` among them, in alphabetical
  order (ignoring case). `loadAnalysisSource`'s `paramNames` leaves out only
  the pairing's times and samples; it no longer follows `info.WriteParams`.
- Analysis figures and the HTML report are easier to read:
  - A PSTH grid puts each raster right on top of its rate panel. The two
    sit in a 2 x 1 tiled layout in the unit's tile, so the gap between
    rows falls between units, not between a raster and its own PSTH.
  - A grid page grows taller than `Export.FigureSizeCm(2)` when its rows
    need it: 3 cm a row, 4.5 cm for PSTHs with rasters, plus 1.5 cm. Call
    `newExportFigure(X, R, spec, Page=p)`; the runner, both reports and
    the generated scripts do.
  - In grids of more than one tile, the tick labels are 2 points smaller
    than `Style.FontSize` and each automatic y axis has at most three
    ticks (new private `tileTicks`).
  - A raster drops its ticks in the bottom tenth, and "Epoch" is shown on
    the left column only.
  - Depths in unit titles are whole µm.
  - The probe map writes each site's number on the outer side of its
    column, so the labels stay clear of the markers.
  - The report's digital-line and highest-rate tables have readable
    headers ("Mean duration (s)", "Rate (Hz)") and short unit labels. An
    empty value prints as an empty cell, not `NaN`.
  - A printed report (or one saved as PDF) no longer splits a table or a
    figure across pages, or breaks right after a heading.
  - `Report.Title` defaults to `"{Name}"`. The app names a new config
    `"<folder> quick look"`, so the old default `"{Name} quick look"` read
    "… quick look quick look".
- `EphysPreprocessingApp` is renamed `EphysPipelineApp` (class folder,
  `test_EphysPipelineApp`, `documentation/EphysPipelineApp.md`), and the
  analysis app's **File → Open preprocessing app** is now **Open pipeline
  app** (`onOpenPipelineApp`). Its preferences group is `EphysPipelineApp`,
  so preferences saved under the old name are not read.
- `S_ExampleAnalysis.m` is a walkthrough that runs on any machine. Before,
  it was a launcher with a user-specific path. It writes a synthetic
  project to `tempdir` and goes through the project, pairing review, the
  pipeline, the outputs, unit quality, a PSTH, response statistics and a
  population summary.
- `documentation/` is the one source of the wiki's prose pages.
  `tools/wiki/gen_pages.py` generates them from it, and `pages.json` maps
  each page to its file or sections. Links are rewritten to wiki pages, or
  to GitHub, and the script never runs git. Platforms is generated. The
  other 21 mapped pages are candidates until their wiki-only content is
  merged into `documentation/`: `--report` shows how far each one differs
  (`test_gen_pages.py`).
- The preprocessing app's Diagram pages are drawn by a plain class,
  `PipelineDiagram` (`detail`, `overview`, `zoomFrame`), which needs no app:
  `PipelineDiagram.overview(cfg, [])` writes a config's diagram from a
  script. The app's `flowChartHTML` / `flowOverviewHTML` call it; the code
  moved unchanged. The run monitor's log tail is `readNewLines`. Suite
  `test_ReadNewLines`.
- The Kilosort4 `.bin` keeps the recording's own resolution when it can:
  `EphysDataset.Scale` and `EphysProject.Scale` default to `NaN`, meaning
  `EphysDataset.binScale`, which uses 1 / the recording's µV per stored unit
  when every channel shares it and one stored unit maps onto one int16 unit
  (readers report their storage through `EphysReader.storageFormat`), else
  `1/0.195` as before. Intan and Open Ephys headstage data are unchanged
  (0.195 µV); a `recording.json` recording at another `gain_to_uV` is now
  written to the integer instead of re-quantised. `toBin` returns
  `scaleSource` and the sidecar records `scale_source`. Suite `test_BinScale`.
- The apps and the screenshot tools no longer call `getpref` / `setpref`
  directly. The test suites no longer back up, clear and restore your
  preferences; they never touch them.
- `test_BinaryReader` is a `matlab.unittest.TestCase` class (the pattern for
  new suites), with the same checks.
- `.gitignore` covers MATLAB backups and autosaves, test-runner output,
  `.claude/worktrees` and operating-system files.

- `renderFigure` lays a figure out with its own engine instead of MATLAB's tiled layout
  (`private/figureCanvas`, `figureLayout`, `figureArrange`): one axes per panel placed in pixels, the rows'
  and columns' plot areas lined up and in the exact proportions of `rowHeights` and `colWidths` (no more
  quarter steps of the smallest, no 32-tile cap), the room the labels take measured from each axes
  (`TightInset`, a color bar outside) and the gaps exact; the title and subtitle in a band over the grid
  (a hidden `titleHost` axes, still the editor's `plotTitle` / `plotSubtitle`), the legend in a band beside
  it (made where it is placed: `placeLegend`'s new location `"none"`), a note's band and a coherence panel's phase strip in the panel's own area. The target is laid out
  again whenever it is resized (its `SizeChangedFcn`, chained after the one its owner set), so the app's
  preview follows the window. `h.layout` is now what the figure is laid out on (the target, or a panel
  made in a grid layout); a tiled layout is no longer a target (`renderFigure:BadTarget`). The spacing
  presets are named gaps: loose 24 px, compact 12, tight 6, none 0. A panel smaller than its cell keeps
  its own time tick labels. `PlotAesthetics.components` lists a figure's title from its `titleHost`, and
  `PlotDesign` paints the target itself as the figure's ground.
- Messages that named a panel type now use its label and need no article: *probe map panels are not merged
  across sessions* (`figureSessionCompute`, `figureSessionSkipReason`), *event-trace panels do not draw units*
  (`figureSkipReason`), Validate's *A session figure cannot hold probe map panels: ...* and the Sessions
  note's list (they read *a eventTrace panel*, *a probemap panel*). New private `panelTypeWords`.
- An event-trace panel's logic levels are patch edges (`FaceColor "none"`, the opacity as `EdgeAlpha`), not
  lines given MATLAB's undocumented four-element RGBA color; an SVG export keeps their opacity
  (`stroke-opacity`), as `test_EphysAnalysisFigures` checks.
- Reports and data exports carry the stars: `unitSummary` and `populationAnalysis`' `P.units` have a
  `starred` column per unit, `P.datasets` and `sessionTable` (and so a session figure's data file's
  `sessions`) one per dataset, and `populationSummary` groups by `"starred"`. A report's datasets carry
  `starred`: the HTML report marks a starred dataset with a ★ in the contents and over its section, the PDF
  names it *(starred)*, and the summary's recording table lists **Starred**, the starred channels and
  units, with a **Starred** column in *Highest rates*.
- The Copy tab's and the Run tab's output-copy time left come from `ProgressClock`, as every other time
  left: *about 40 s left* instead of *less than a minute left*, smoothed, and the output copies' only once
  1% is done and 5 s have passed (`CopyStarted` / `TransferStarted` are now `CopyClock` / `TransferClock`).

### Removed

- The pipeline's analysis-toolbox and epoch exports: the EphysDatasetBrowser and its post-processing scripts
  (`analysis/browser_scripts`) make the Chronux, FieldTrip, kCSD, iCSD, neuroGLM and mTRF inputs and the
  event-organized epochs. The Export step and tab now write NWB 2 only (`EphysPipelineConfig.ExportFormats` is
  `"nwb"`). Gone: the formats `chronux`, `fieldtrip`, `kcsd` and `epochs`; `EphysDataset.exportChronux`,
  `exportFieldTrip`, `exportKCSD`, `exportEpochs` and `eventEpochs`; the `KCSDExport` class
  (`recordingChannels` is now a function of its own); `FieldTripExport.raw`, `spike` and `spikeFromDetected`
  (the builders the browser uses stay); the Export tab's toolbox and epoch controls and **Epochs to workspace**;
  the Export settings `IncludeDetected`, `Validate`, `MatVersion` and `Epoch*`; `exportNWB`'s ignored `Detected`
  option; `DatasetOutputs`' `chronux`, `fieldtrip`, `epochs` and `kcsd` kinds with their properties
  (`ChronuxFile`, `FieldTrip`, ...); `test_EventEpochs` and `test_KCSDExport` (its NumPy archive checks are
  `test_NumPyArchives`). A config that names a retired format loads without it, with a load warning, and with the
  Export step off when no format is left; the retired settings are dropped silently. The clean-up's **Export**
  option now removes `<Name>.nwb` and its nwbinspector report. The shipped configs are resaved without the
  retired settings.
- The Figures tab's template drop-down above **Add**, and the Panels section's **Add panel** drop-down with
  its **Above** / **Below** / **Left** / **Right** buttons (one **New panel...** button and its window
  instead); the app's `onAddPanel`, `FigureTemplateDropDown` and `FigureAddType`. `figureTemplates` and
  `addFigure(template)` stay for scripts and tests (`onAddFigure(template)` too).
- The analysis app's Chronux tab (and its preferences `ChronuxCacheFolder`,
  `ChronuxMaxMB`, `ChronuxSettings`, `ChronuxSectionsCollapsed`, its wiki
  section and its test section): the Figures tab's *Power spectrum*,
  *Spectrogram* and *Coherence* panels compute the same analyses straight from
  the extracts and units, with no Chronux file. The pipeline's Chronux export
  (`<Name>_chronux.mat`) and the `chronux*` analysis functions stay.
- Figures: the figure-level options block and linked panels: a figure's `common` block,
  `defaults("FigureCommon")`, a panel's `common` flag, `commonFields`, `commonFieldsOf` (now
  `sharedFieldsOf`) and `panelOptions`; Validate's `<figure>.common` checks and the
  `<figure>.<panel>.common` error. In the Figures tab, the Common options section and the Options
  header's "Common options from the figure" box. Copy from... has six parts (no Common options). A
  `common` field in a config file is an unknown field, dropped and listed in `LoadWarnings`.
- Plots and session plots from the analysis config and the whole plot path: the `Plots` and
  `SessionPlots` sections, their methods (`addPlot`, `removePlot`, `plotFor`, `convertPlotToFigure`,
  `plotToFigure`, `addSessionPlot`, `sessionPlotFor`, ...), constants (`Kinds`, `AuxModes`,
  `AuxPlacements`, `AuxDisplays`, `AuxColorBy`, `OverlayPanels`, `SessionKinds`, `SessionMatches`,
  `SessionData`), defaults (`Plot`, `SessionPlot`, `Aux`) and validate rules; the runner's plot and
  session-plot paths, `Plots=` and `SessionPlots=` on `run`, `plan` and `runDataset`, `computePlot`,
  `cachedPlot`, `renderPlotFigures`, `computeSessionPlot`, `runSessionPlot`, `sessionData` and the
  per-dataset result cache (`ResultCache`, `CacheMaxMB`, `CacheBytes`, `CacheWanted`,
  `clearResultCache`); the per-kind renderers `renderPlot`, `renderPSTH`, `renderRaster`,
  `renderEvoked`, `renderRates`, `renderTuning` and `renderBehavior`; and the functions only they used
  (`plotCaption`, `plotFileName`, `plotSkipReason`, `plotPageCount`, `plotErrorType`,
  `sessionPlotSkipReason`, `sessionResults`, `sessionData`, `epochData`, `epochLongTable`,
  `behaviorValues`, `auxMean`, `copyPlotSettings`, `plotSettingParts`). Figures (the `Figures` section,
  with session figures) are the only plotting path. The behavior plot has no figure counterpart, and a
  PSTH's aux sub-struct is an AUX layer of a continuous panel. The old session data `.mat` and its epoch
  tables are gone: a session figure's data file is the only data export. `test_plotToFigure` and
  `test_copyPlotSettings` are replaced by `test_ConfigMigration` and `test_copyFigureSettings`.
- The analysis app's Plots and Sessions tabs (it has six tabs now: Data, Alignment, Figures, Export,
  Chronux, Log), with their editors, previews, **Convert to figure**, **To workspace** and **Save
  .mat...**, and the plot and session preferences `AutoPreview`, `PlotGroupBy`, `PlotGroupsCollapsed`,
  `PlotSectionsCollapsed`, `SessionAutoPreview` and `SessionSectionsCollapsed`. The wiki anchors
  `#plots-tab`, `#sessions-tab` and `#plot-kinds` go with them (the page has Panel types instead).
- From the synthetic generator: schedules from a real dataset's Epsych2 session
  (`syntheticSessionSchedule`; `makeSyntheticRecording`'s `Session` and `MaxDuration`; the Synthetic
  tab's Timing from, Dataset, Load source, rebuilt-lines table, Trial (ms) and Max (s)); LFP
  oscillations (phase-locked and induced), depth profiles and jitter; unit waveform widths, spread
  over neighboring sites, response shapes, latency jitter, decreasing tuning and per-spike amplitude
  scatter; values drawn at random for NaN; the background rhythms, 1/f noise and line noise; the
  Synthetic tab's probe-gain plot and its PSTH split by parameter.

- `figureTiles` (a figure's grid as equal tiles of a tiled layout), with the quarter-step rule for row
  heights and column widths.

- The script route to a Chronux export file: `loadChronuxExport` and `chronuxSpikeTrains` (the figures'
  spectral panels read the layers themselves, and the Chronux analyses take their blocks); `chronuxPairs` is a
  local function of `chronuxCoherence` (its error is `chronuxCoherence:BadPair`). The Chronux export
  (`exportChronux`) and its file format stay; the worked example in the analysis documentation goes.

### Fixed

- `S_EphysDatasetBrowserToChronux.m`: the spectrogram figure was named from a unit of the wrong dataset (or failed
  without spikes, after drawing an empty figure), and the groups shared one color scale only within the last
  dataset; it now plots nothing without spikes, titles each tile with its dataset and unit, and scales every tile
  alike.
- Pipeline app: at startup the tabs could show as a small 260 x 221 px box in the window's bottom-left corner,
  for seconds to minutes, until another tab was picked. The tab group was sized from its host panel, whose
  laid-out size reaches MATLAB only once the window's first render is over; it is now sized from the window's
  own size before the window shows, and again whenever the window is resized (`fitTabGroup`).
- The probe map moved sites sideways by `kcoords` group: a Kilosort map that parks a site on a group of its
  own (H64LP_4x16lin parks two per shank, on groups 5 to 12) had those sites spread out to the right of the
  probe, under a row of overlapping *Shank 5* ... *Shank 12* labels. Every site is now drawn at its own x
  (`xc`), and a shank is the sites a wide gap in x apart (`probeColumns`), so a parked site sits on the shank
  it is parked above. The waveforms panel's probe layout, which moves a shank only where its glyphs would
  overlap, now moves whole shanks the same way, so it no longer pulls parked sites off their shank.

- After **New config** (a config with no file yet), both apps wrote an empty `LastConfigFile` at close, so the
  next launch opened nothing: they now keep the last file opened or saved.
- Analysis app: a config opened while another config's datasets were listed was scanned with the old Run ticks
  as its selection (they matched the old datasets' count), so a "list" selection came out "all". The scan after
  an open now ticks the opened config's own selection (`scanOpened`).
- A patch overlay was never seen over a raster panel: `drawOverlays` drew it as an `xregion` / `yregion`,
  which MATLAB paints behind every opaque patch whatever the draw order, and a raster's group bands are
  opaque (a PSTH's fills are translucent, so it showed there). A patch is now a patch object spanning the
  axes' limits, refitted when they change, so "over" and "under" the data mean what they say on every panel.

- Unit quality criteria failed with `The length of the sorted recording is unknown (no .bin, no recording
  metadata ...)` (`EphysDataset:unitQuality:NoLength`, from `selectUnits`) on a dataset that holds only the
  pipeline's outputs, such as a backup share (`S_ExampleSpikeAnalysis` over `S:/ANALYSIS_BACKUPS/...`).
  `selectUnits` now asks the dataset only when its recording is there; otherwise it takes the length from
  the source (`fs` x `durationSec`) and leaves SNR unknown, as it does without a dataset.
- The pipeline app's output-copy progress line could fail with `First input must be a string array or cell
  array of character vectors` (`showTransferProgress`, from `pollTransfers`) when the copies finished
  while it was being drawn: the monitor timer's `pollTransfers` emptied the list of transfers between the
  progress line's check and its tooltip. It now works on its own copy of the list, and leaves the row to
  the final "Output copies done" message when the copies finish meanwhile. Seen once in CI
  (`test_EphysPipelineApp`, which passed on the re-run).

- The NWB export failed on Windows machines that treat `AUX.npy` as the reserved device name `AUX`
  (Windows Server, the GitHub-hosted runner): it staged each signal as `<SIG>.npy`. The staged
  signals are now `signal_<SIG>.npy` (`exportNWB`; `nwb_export.py` reads the names from
  `stage.json`).

- A `"*"` probe rule did not match a dataset whose name does not parse with its name pattern,
  although such a dataset has no subject and only a `"*"` rule is meant to match it
  (`EphysPipeline.probeRule`).

- The caption of a PSTH or raster with the mean aux signal failed with `Unrecognized field name
  "yLim"` when the plot's `aux` left out `yLim` or `overPosition`; it now reads them with their
  defaults, as the renderers do (`plotCaption`).

- Tests that failed on any machine or only on a hosted runner, found by the first CI runs:
  `test_ChannelMapper` compares against its own copies of the example mapping and the H64LP probe
  map (`pipeline/testdata/channelmapper`), so editing the lab's files in `pipeline/hardware` and
  `pipeline/probes` no longer changes what it checks; `test_PlotAesthetics` reads an overlay's
  color before the next plot clears it, compares a plot's draw order with the same plot drawn
  where no overlay ever was, and checks that an invisible figure gets no menu on a new figure (its
  shared figure had been drawn editable before); `test_NWBExport` checks the missing-start error on a
  dataset with no recording (a binary recording always has a start: its data file's modified time
  when the descriptor gives none); `test_PlotDesign` compares the ground Default restores with the
  figure's own starting color, not white; `test_IntanReader` checks the notch filter's agreement
  with Intan's loop and its speed-up (now: faster than the loop) separately;
  `test_CopySessions/scheduleRunsAsAWindowsTask` is skipped on GitHub-hosted runners, where the
  MATLAB Task Scheduler starts does not run, and quotes `matlab.log` when it fails elsewhere.

- Analysis plots of threshold detections (source *detected*) and of signals
  labeled every channel "sh0" with no depth, and could not sort them by depth
  or shank, when the dataset's manifest names no probe file: the case for a
  dataset sorted with the pipeline's default probe, which the manifest records
  only with `Probe.WriteDefaultToManifest`. Sorted units were labeled right,
  since their sites come from the sort folder. `loadAnalysisSource` now takes
  the probe map the sort used (`channel_map.npy`, `channel_positions.npy`,
  `channel_shanks.npy`) when there is no probe file, and says which in
  `src.probeSource` (`"manifest"`, `"sorting"` or `""`). Probe maps and
  waveforms on the probe draw from it too, and the report's recording table
  names it.

- `DatasetOutputs.readUnits` on a folder whose manifest named an existing probe
  file failed with `Invalid argument name 'ProbeFile'`: it passed an option
  `readPhyUnits` does not take. The analysis app opened on a single output
  folder could not read its units then.

- A run that launched background sorting runs wrote no run record (warning
  `EphysPipeline:RunRecord`, `Unrecognized field name "name"`): the record
  read each run's name from the wrong field. It now lists them under
  `backgroundRuns` as intended.
- Finding recordings (`EphysProject`, the app's Scan, `DatasetTracker`) and
  a dataset's outputs (`DatasetOutputs`) walk the folder tree once instead of
  once per file pattern, and skip hidden folders such as phy's `.phy`
  caches (`listTree`, `matchFiles`). On a network share holding sorted data
  the scan took minutes: `EphysProject` on a NAS folder of 7 datasets went
  from 125 s to 1.3 s, and `DatasetOutputs` of its sorted dataset from 92 s
  of folder walks to 4.3 s in all. A reader's `findRecordingFolders` takes that
  listing as a fourth input, `files`.
- The Review tab clears its folder field when the active dataset has no
  sorted output (or its pinned folder is not there), so **Load**, **Open
  folder in explorer** and **Open in phy** no longer bring back the
  previous dataset's sort.
- The Run tab's results table fills as the Run goes, one row per step and
  dataset, instead of staying empty until the Run ends; a row the Kilosort4
  monitor restates during the Run shows at once.
- A problem with the common reference colors the Artifacts tab even while
  automatic detection is off.
- `EphysProject.toBinAll` with options failed with "Too many input
  arguments" (its classdef declaration listed `opts` for a `varargin` file).
- A unit with no spike over a group's epochs has no auROC (NaN) and stays
  out of the 95% CI cutoff, as in `calculate_auROC.py`, instead of 0.5.
- A spike on a bin edge (within 1e-9 s) is always counted in the bin that
  starts there (`binCounts`); with spikes and events on one sample grid,
  rounding picked the bin. The auROC stop mask uses the same tolerance.
- The Run tab's Spikes box and the docs said the Spikes step writes
  "detected / sorted" spikes; it writes detections only. The probe tool's
  errors and two help lines still named a "Kilosort tab".
- Test fixtures no longer give extract `info` a `time` vector that real
  extracts do not have.

- `renderProbeMap` held a Latin-1 `µ` in its axis labels, which MATLAB
  reads as UTF-8. It is UTF-8 again.
- `EphysDataset.exportEpochs` no longer passes `Provenance` on to
  `eventEpochs`, which does not take it. Every epochs export given a
  provenance (the pipeline's Export step, generated scripts) failed with
  *Invalid argument name 'Provenance'*.
- The guard that stops `toBin` writing over a recording file now resolves
  `.` and `..` itself when MATLAB runs without Java.
- Visualize: spike ticks are drawn 2 points wide, edged in the plot's
  background color and in front of the traces. Before, they were 1.2-point
  lines inside the trace's own band and hard to see on a dense trace.
  Stored waveforms in µV on their own lanes have a scale of their own
  (`EphysTraceViewer.RasterSpacing`, picked from the units' or channels'
  waveform peaks and given on the status line) instead of the traces'
  Spacing, which on a broadband trace can be many times a spike's
  amplitude and left the waveforms a few pixels tall.

## [0.1.0] - untagged

The code on `main` up to commit `75fa4e2` (2026-10-02), before releases were
tagged. Its history is in git and in the Done list of
[ephys_analysis-TODO.md](ephys_analysis-TODO.md).
