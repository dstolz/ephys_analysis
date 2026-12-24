classdef EphysDatasetBrowser < handle & matlab.mixin.CustomDisplay
    %EphysDatasetBrowser  Pick a project's datasets in a window, set the epoch settings, compute; read the result from a script.
    %   B = EphysDatasetBrowser(ROOT) scans the project ROOT (an EphysProject root,
    %   or a copy of its output root), lists its datasets in a window where
    %   they are filtered, searched and ticked, holds the settings of
    %   epochMatrix in a form (the event, its sequence, the window and the
    %   trial selection in the analysis app's controls, AlignControls), and
    %   computes data(row, time, group) over the ticked datasets. A script
    %   waits for the window and reads the
    %   result through the handle:
    %
    %     B = EphysDatasetBrowser(root, Settings="ofc_hit_depth.json");
    %     B.wait();          % tick, adjust, Compute
    %     R = B.Result;      % R.data, R.rows, R.t, R.groupLabels, R.settings
    %
    %   Or it goes on with the result it has and leaves the window open for
    %   later changes: EphysDatasetBrowser.open returns the window already open
    %   on ROOT (whatever the script's variables), else opens one.
    %
    %     B = EphysDatasetBrowser.open(root);
    %     if isempty(B.Result), B.wait(); end   % nothing computed yet
    %     R = B.Result;      % after a Compute in the window, run again
    %
    %   Without a window the same methods work:
    %
    %     B = EphysDatasetBrowser(root, Visible=false);
    %     B.setFilter(ExcludeSubjects="SUBJ-ID-1255", Tags=["ofc" "perceptual_training"], TagMode="all");
    %     B.tickShown();
    %     B.Settings = epochMatrixSettings(B.Settings, data="detected", binSec=0.01);
    %     R = B.compute();
    %
    %   Options
    %     NamePattern  the project's name pattern (default: the result
    %                  file's, else the last one used, else
    %                  EphysDataset.DefaultNamePattern)
    %     OutputRoot   the project's output root ("" = outputs beside the
    %                  recordings)
    %     Recordings   Open Ephys sessions with several recordings:
    %                  "concatenate" (default) | "separate" | "single"
    %     Settings     epochMatrixSettings' settings: a struct or a .json file
    %     Filter       a struct of setFilter's options
    %     ResultFile   default <ROOT>\EphysDatasetBrowser_results.mat (or
    %                  <ROOT>\DatasetBrowser_results.mat, the name before the
    %                  rename, when only that one exists)
    %     Visible      false: no window shows (tests, scripts)
    %     Scan         false: only restore the result file (B.Result) without
    %                  touching the share
    %     Workers      process workers compute and forEach compute the
    %                  datasets on (B.Workers; the Workers field beside
    %                  Cancel): 0 = here, one after the other; N >= 1 = up to
    %                  N datasets at once (Parallel Computing Toolbox;
    %                  DatasetRuns.run's Workers). Default: all workers of a
    %                  process pool already open, else the last one set,
    %                  else 0
    %     Advanced     true: typing B lists every property (the window,
    %                  the files, the background work, the constants);
    %                  false (default): only what a script reads, the
    %                  results and what made them (B.Advanced switches it)
    %   On opening, the ticks, filter, settings and result saved in the result
    %   file are restored, unless the options set them. With no saved state,
    %   the first scan ticks what the filter shows.
    %
    %   Scanning reads each dataset's outputs (which files exist, the manifest's
    %   tags, the stamp of its outputs: outputsStamp, whose one listing of
    %   the sorting folder replaces the check for a sort) but loads no
    %   source; the line and parameter lists of the form load one source
    %   when opened (the clicked row's, else the first ticked dataset's).
    %   Every dataset's part is kept in Runs (DatasetRuns,
    %   "epochMatrix/<data>", or "epochMatrix/<data>/epochs" with Keep each
    %   epoch; one per kind of data) with the stamp of the scan: ticking a new
    %   dataset computes only that one, a settings change computes all
    %   again (but Normalize: it normalizes the result again in place,
    %   epochMatrixNormalize, and computes nothing), and a dataset whose
    %   outputs changed (a new sort, phy curation, a new spikes file, ...;
    %   seen at the next Scan) is computed again, a skipped one tried again. The Cached column says
    %   "✓ <n> units" (or "<n> channels" for signals: the rows the dataset adds to the result), "skipped", "old" (another settings id or another
    %   stamp: Compute computes it again) or nothing; with several kinds of
    %   data, "✓ 12 units, 32 LFP" once every kind is cached (a kind the
    %   dataset lacks: "AUX skipped"), "old" when one is old. The result file (-v7.3,
    %   written through a temporary file) holds the browser's state, the
    %   result and Runs; it is written after a compute or forEach that added
    %   parts (a canceled one too), on done and on close when the state
    %   changed. A root that cannot be written keeps them in memory, with
    %   the warning EphysDatasetBrowser:NotSaved. Kept parts of an older
    %   DatasetRuns version are not restored (DatasetRuns:OldVersion): they
    %   are computed again.
    %
    %   Caching (the Cache menu; Caching from a script) keeps two things, so
    %   that a change of settings reads nothing from disk again:
    %     Computed results: each dataset's part (above) is reused while the
    %       settings and its outputs are the same (Results: "Reuse computed
    %       results"; off, every Compute and forEach computes every dataset
    %       again). Earlier: "Keep results of earlier settings" keeps the
    %       parts of the last EarlierSettings settings per dataset (DatasetRuns'
    %       MaxIds), so switching back (Hit, Miss, then Hit again) computes
    %       nothing. SaveResults: "Save computed results in the result
    %       file" (off: a smaller file; computed again after a restart).
    %     Loaded data (LoadedData, a DatasetCache): what a run reads from
    %       disk for a dataset (the spikes file, the sorting, the signals)
    %       stays in memory, so the next Compute with another event,
    %       window, trial selection, bin or measure reads no file. Spikes,
    %       Signals: which data are kept; LimitGB: the most they may take
    %       (the datasets used least recently go first); Compute, RawData,
    %       Scripts: which runs keep what they load (Compute, Raw Data,
    %       forEach; a run that does not still uses the data held). With
    %       Workers, Compute and Raw Data compute a dataset whose data are
    %       held here, not on a worker; and with Here ("Compute here while
    %       the data fit") they load the others here too until LimitGB is
    %       reached, so their data stay for the next run (what a worker
    %       loads stays on the worker). A new Scan keeps the data of the
    %       datasets whose files did not change (a tag edit included);
    %       another root, Clear loaded data (clearLoadedData) and closing
    %       the window free them.
    %
    %   The progress strip at the bottom is the browser's and a script's:
    %     B.progressStart("Histograms", Total=nS);
    %     for si = 1:nS
    %         B.progressStep(si, sprintf("Session %d", si));
    %         if B.CancelRequested, break, end     % or B.checkCancel()
    %         ...
    %     end
    %     B.progressFinish("Histograms done");
    %   Scan, compute and forEach drive it too (a compute inside a script's
    %   run takes the strip over). While Busy, every control but Cancel is
    %   off. checkCancel, once Cancel was pressed, ends a script's run as
    %   "Canceled" (the bar as it was, the controls on) before it throws. A
    %   script that stopped on an error leaves its run open: pressing
    %   Cancel a second time ends it ("Canceled"). The browser's own scan,
    %   compute and forEach end their runs themselves; a second Cancel does
    %   not end them early. With Visible=false, or once the window is
    %   closed, the same calls print a line to the command window at most
    %   every 2 s, and one at the finish.
    %
    %   Startup: a small window (AppSplash) shows the name, version and a
    %   progress bar while the window is built hidden, the last session
    %   restored and the root scanned; then the window shows. Splash=false
    %   starts without it (the default under -batch and with Visible=false).
    %
    %   Methods (each control's action has one)
    %     scan(B, Root=, NamePattern=)       find the datasets (the Scan button)
    %     MSG = openFromDatabase(B, FOLDERS) recordings found in the lab database (their output
    %                                        folders): the folder holding them as the root, scanned,
    %                                        them ticked (File > Open from database...: LabLocatorDialog)
    %     setFilter(B, Subjects=, ExcludeSubjects=, Tags=, TagMode=, ExcludeTags=, Search=)
    %     clearFilter(B); tick(B, KEYS, TF); tickShown(B); untickAll(B)
    %     sortBy(B, COLUMN, DIRECTION); clearSort(B); setListSource(B, KEY)
    %     formEdit(B, CONTROL, VALUE)        a form control edited (Ctl.<CONTROL>, or Ctl.Align.<CONTROL>)
    %     fillLists(B)                       fill the line / parameter lists
    %     DLG = editDownsample(B)            the Downsample signals dialog (DownsampleDialog): the rate
    %                                        each signal (LFP, MUA, SPIKE, AUX, CSD) is brought to, anti-
    %                                        aliased, before Compute or Raw Data (Settings.signal.downsample;
    %                                        the Downsample... button beside the Data boxes)
    %     showEpochs(B)                      the Epoch Diagram window (EpochDiagram) of one dataset
    %     showGroupCounts(B)                 the Epochs per group window (EpochGroupCounts) of one dataset:
    %                                        a bar per group (Group by) with its epochs, its trials
    %     showProbe(B)                       the Channels tab, its probe drawn (one dataset's)
    %     pickProbe(B, KIND, VALUE)          a click on the probe: KIND "site" (a recording
    %                                        channel) or "shank"; the click's toggle, applied
    %     showRasters(B, ROW)                the Trial rasters window (TrialRaster) on row ROW of
    %                                        Result (needs Keep single trials)
    %     X = raster(B, ROW, Order=)         row ROW of Result trial by trial (epochMatrixRaster)
    %     SRC = source(B, KEY)
    %     [R, Rs] = compute(B, Recompute=false, RunScript=false)   R: Result, Rs: Results (a result per
    %                  kind of data); RunScript: then runScript (the Compute button passes
    %                  ScriptAfterCompute)
    %     [D, T] = loadSessions(B, RunScript=false, TrialsOnly=false)   the ticked datasets on their own
    %                  clock, not cut into epochs, in B.Sessions (sessionData; one per dataset and kind
    %                  of data; the Raw Data button); TrialsOnly: trials and digital lines,
    %                  no spikes or signal (Trials Only)
    %     [VALUES, T] = forEach(B, FN, Name=, Id=, Datasets=, Recompute=, SkipIds=)
    %                  FN(SRC) or FN(SRC, INFO) per dataset, kept in Runs
    %                  (DatasetRuns.run); Name defaults to "forEach/" + func2str(FN)
    %     forget(B, NAME, KEYS); forgetTicked(B)   (nothing ticked: nothing dropped; forget(B): every
    %                  computed result, Cache > Forget all computed results)
    %     clearLoadedData(B)                 free the data held in memory (Cache > Clear loaded data)
    %     DLG = editTags(B, KEYS)            the tag dialog (TagDialog) on datasets (default: the rows
    %                                        selected, else the clicked one; a click on a Tags cell,
    %                                        the right-click menu); OK writes them to the manifests
    %     setTags(B, KEYS, Set=, Add=, Remove=)   the same from a script (writeManifestTags)
    %     DLG = editVariables(B, KEYS)       the variable dialog (VariableDialog: a row per dataset, a
    %                                        column per variable) on datasets (default: the rows selected,
    %                                        else the clicked one; a click on a Variables cell, the
    %                                        right-click menu); OK writes them to the manifests, logged
    %     setVariables(B, KEYS, Name=, Value=, Label=, Units=, Description=, Remove=)
    %                                        the same from a script (writeManifestVariables)
    %     loadSettings(B, FILE)              (no FILE: a file dialog; File > Load settings)
    %     saveSettings(B, FILE)              (no FILE: SettingsFile, else a file dialog; File > Save settings)
    %     saveSettingsAs(B)                  a file dialog (File > Save settings as)
    %     TXT = exportScript(B, FILE)        a script computing Settings on the ticked datasets
    %                                        without the window: EphysAnalysisConfig (the keys),
    %                                        epochMatrixSettings (what differs from the defaults),
    %                                        epochMatrix (no FILE: a file dialog; "": text only;
    %                                        File > Export compute script)
    %     removeRecent(B, FILE); clearRecent(B)   File > Recent settings' list (RecentSettings)
    %     addDefinition(B, NAME); useDefinition(B, NAME); removeDefinition(B, NAME)
    %                                        Definitions: named event, window and trials (the
    %                                        Event & trial definitions panel: +, the drop-down, −)
    %     save(B, FILE); restore(B, FILE)    the result file
    %     runScript(B, FILE)                 a post-processing script (default Script) in the base
    %                                        workspace, with B there (the Run now button)
    %     addScript(B, FILE); removeScript(B, FILE); editScript(B, FILE)   the Scripts list (+, −, Edit;
    %                                        addScript with no FILE: a file dialog; a script of
    %                                        analysis\browser_scripts cannot be removed)
    %     progressStart, progress, progressStep, checkCancel, progressFinish, cancel
    %     wait(B, Timeout=Inf); done(B); close(B)
    %     B = EphysDatasetBrowser.open(ROOT, ...)   the window open on ROOT, else a new browser
    %   Closing the window keeps the object: Result, compute and forEach work.
    %
    %   Post-processing scripts: the "Post-processing script" box under
    %   Compute lists scripts (Scripts; + adds one, − takes the one shown
    %   off the list, Edit opens it). With "Run it after each Compute or
    %   Raw Data" (ScriptAfterCompute) ticked, Compute and Raw Data
    %   run the picked one (Script) in the base workspace once the data are
    %   in, with this browser put there as B (the script reads R = B.Result
    %   or S = B.Sessions); "Run now" runs it on them as they are. Its
    %   variables stay in the workspace. Every script in
    %   analysis\browser_scripts is always listed, first (found again at
    %   each start; − cannot take one off); + and − add and remove scripts
    %   from anywhere else, and those are what the Scripts preference keeps.
    %
    %   Event & trial definitions: the panel under the tabs keeps named
    %   sets of the Event and Trials tabs' settings (the event and its
    %   sequence, the epoch window, the trial selection) to switch between
    %   (Definitions). + adds the tabs' settings as a new definition, named
    %   from the event and trials part of ResultName ("StimOnset_Hit",
    %   numbered when taken); with a
    %   name typed in the drop-down, under that name, replacing a definition
    %   of that name. Picking a name from the drop-down puts its
    %   event, window and trials in the settings; data, channels, measure and
    %   normalization stay as they are. − drops the definition shown. The
    %   drop-down shows the definition the settings match, and "changed" once
    %   they differ from the one shown. The definitions are saved in the
    %   settings file ("definitions" beside "settings"; File > Save settings)
    %   and come back with File > Load settings (a file without them: none),
    %   and in the result file with the rest of the state.
    %
    %   Several kinds of data: Data is a box per kind (Settings.data a
    %   string row, e.g. ["units" "LFP"]); tick one or more. Compute gives
    %   a result per kind, each computed on its own (epochMatrixSettings(S,
    %   Kind=K)) with the same event, window, trials and normalization, in
    %   B.Results by kind (B.Results.LFP); B.Result is the first kind's.
    %   The Measure tab's Spikes block applies to units and detected, its
    %   Signals block to the signals; the Channels tab's shanks and
    %   channels are one pick for every probe kind (units.* and signal.*
    %   set together), and AUX, which has no probe, keeps all its columns
    %   (and Magnitude is AUX's) when other kinds are ticked. Load whole
    %   recordings gives an entry per dataset and kind.
    %
    %   The CSD (Data CSD: the current source density the pipeline's
    %   Signals step estimated, uA/mm^3) is a probe kind whose rows are the
    %   points it was estimated at, each described by its label, shank and
    %   place (x, y) on the probe: the Channels tab's channels pick its
    %   points at those channels' sites, its shanks pick every point by its
    %   own shank, and a point between sites (a CSD estimated every N um,
    %   not at the sites) has no channel, so only a blank Channels keeps
    %   those. Magnitude is not the CSD's (ticking CSD alone clears it).
    %
    %   Whole recordings: Raw Data (loadSessions) is the browser
    %   as a way in to the data, not a compute. Each ticked dataset's
    %   spike trains (Data units or detected: the units Compute uses) or
    %   its whole signal (LFP, MUA, SPIKE, AUX, CSD: the channels the Channels
    %   tab keeps) comes on the recording's own clock, with every trial
    %   (the Trials tab's selection marked: kept, group, groups) and every
    %   digital line (events, and eventsContinuous on the clock of the
    %   spikes), into B.Sessions, one struct per dataset and kind of Data
    %   (sessionData's fields; D.data the kind; pair a dataset's kinds by
    %   D.key). A dataset that lacks one of the kinds has no entry for it.
    %   The event window, the measure and normalization are not
    %   used. No result is kept or saved in the result file (the data read
    %   are kept in memory only with Caching.RawData); signals are
    %   whole (GBs per dataset). Trials Only (TrialsOnly=true) brings
    %   the same without the spikes or signal: only the trials and the
    %   digital lines (D.data "trials"), one per dataset.
    %
    %   Trial rasters: with "Keep single trials, not just averages"
    %   (above Compute) ticked, Compute keeps every epoch, and showRasters(B)
    %   opens a window on one row of Result (the first kind's; for another,
    %   epochMatrixRaster(B.Results.LFP, ROW)) at a time: a unit's raster
    %   (a line of spikes per epoch) or a channel's epochs as an image, by
    %   group or by time, over the row's trace per group. It follows each
    %   new result and closes with the browser. raster(B, ROW) gives the
    %   same to a script (epochMatrixRaster: the epochs, each spike's time
    %   and epoch, the counts per bin, or each epoch's trace).
    %
    %   Epochs per group: the button under the Trials tab (showGroupCounts)
    %   opens a window that counts the epochs of one dataset (the clicked
    %   row's, else the first ticked) by group, as Compute cuts them
    %   (epochTable with the Event and Trials tabs' settings): a bar per
    %   group (e.g. per Depth with Group by Depth) in its color, its count
    %   on top, and a table of each group's trials and epochs; "Show the
    %   epochs Pairing and Artifacts exclude" stacks those on the kept ones.
    %   It is redrawn on every settings edit and row click until closed,
    %   and closes with the browser (EpochGroupCounts; the analysis app's
    %   Alignment tab draws the same bars).
    %
    %   Shanks and channels: the Channels tab picks what is computed with.
    %   Its Shanks field (kcoords values) and Channels field (recording
    %   channels, 1-based: the probe map's chanMap + 1; AUX: the AUX
    %   columns) are the settings of the data computed: units.shanks /
    %   units.channels for units and detected, signal.shanks /
    %   signal.channels for a signal (blank = all). Beside them the probe
    %   of one dataset (the clicked row's, else the first ticked) is drawn
    %   (ProbePicker), the sites kept filled: a click on a site picks or
    %   drops its channel, a click on a shank picks or drops the shank, and
    %   the fields follow; a field typed redraws the probe. All clears both.
    %   The probe is read when the tab is shown (showProbe).
    %
    %   Errors: EphysDatasetBrowser:NoRoot, EphysDatasetBrowser:NotScanned,
    %   EphysDatasetBrowser:NoneTicked, EphysDatasetBrowser:UnknownDataset,
    %   EphysDatasetBrowser:BadValue, EphysDatasetBrowser:BadFilter,
    %   EphysDatasetBrowser:NoFile, EphysDatasetBrowser:Canceled (checkCancel; a scan),
    %   EphysDatasetBrowser:NoDefinition (useDefinition, removeDefinition),
    %   EphysDatasetBrowser:NoScript, EphysDatasetBrowser:ScriptFailed (runScript),
    %   EphysDatasetBrowser:NoResult (showRasters, raster before a compute),
    %   epochMatrixRaster:NoEpochs (a result without epochs);
    %   compute raises epochMatrix's (epochMatrix:Canceled after a Cancel)
    %   and forEach DatasetRuns' (DatasetRuns:Canceled). Warnings:
    %   EphysDatasetBrowser:BadResultFile, EphysDatasetBrowser:NotSaved,
    %   EphysDatasetBrowser:BadDefinition (one a settings file holds that does not
    %   check: left out), and with
    %   Workers DatasetRuns:Serial (no process pool: computed here).
    %   Preferences (AppPrefs group EphysDatasetBrowser, saved on close): Root,
    %   NamePattern, Position, Sort, SettingsFolder, RecentSettings, Workers,
    %   OnTop, Scripts, Script, ScriptAfterCompute, ScriptFolder, Caching.
    %   Until that group is first saved, the browser reads the group
    %   DatasetBrowser (its name before the rename) instead.
    %
    %   See also epochMatrix, epochMatrixSettings, epochMatrixRaster,
    %   TrialRaster, DatasetRuns, outputsStamp, datasetFilter,
    %   EphysAnalysisRunner.

    properties (SetAccess = private)
        Root (1,1) string = ""             % the project root
        OutputRoot (1,1) string = ""
        NamePattern (1,1) string = ""
        Recordings (1,1) string = "concatenate"
        Runner = []                        % the EphysAnalysisRunner of the last scan ([] before one)
        Datasets table                     % every dataset found: key, name, subject, date, tags (";"-joined), tagSet, variables (DatasetVariables.toText), varSet (its DatasetVariables set), units, detected, behavior, signals, stamp (outputsStamp at the scan)
        Results = []                       % the last compute's results, one per kind of data, by kind ([] before one):
        %   a struct whose fields are the kinds of Settings.data, in its
        %   order (B.Results.units, B.Results.LFP), each a result R as
        %   below; Result is the first. Each kind is computed on its own
        %   (epochMatrixSettings(S, Kind=K)), so R.settings.data is its kind.
        %   R fields (size(R.data) = [height(R.rows), numel(R.t), numel(R.groupLabels)])
        %     R.data         double [nRows x nTime x nGroups]
        %                    The values: data(row, time, group). It holds the
        %                    measure (rate, count or auROC) for spikes, and the
        %                    group mean or median for signals. Wherever a row's
        %                    dataset has no epochs in a group, the value is NaN.
        %                    With settings.normalize.method other than "none" the
        %                    values are normalized (R.raw holds them before).
        %     R.rows         table, nRows rows
        %                    One row per unit (spikes) or channel (signals), in
        %                    data's first-dimension order. Columns for every kind:
        %                    label, Dataset (key), Subject, Date (day),
        %                    Tags (";"-joined). Units add unitId, class ("su",
        %                    "mua", "det", ...), channel, channelName, shank, x, y,
        %                    nSpikes, and nSites/sites when merged. Channels add
        %                    channel, shank, x, y, units. A column that some
        %                    datasets lack is missing (missing/NaN) in their rows.
        %     R.t            double column, nTime
        %                    Times along data's second dimension, in s from the
        %                    event. For spikes these are bin centers (auROC window
        %                    centers for auroc); for signals, sample times.
        %     R.groupLabels  column, nGroups
        %                    Labels along data's third dimension, in
        %                    settings.selection.groupOrder. Numeric when grouped by
        %                    one parameter that is numeric in every dataset (e.g.
        %                    Depth), otherwise string: the value's text for one
        %                    parameter, "Depth = 3, Level = 2" for several.
        %     R.rowKind      string
        %                    "unit" or "channel".
        %     R.valueUnits   string
        %                    The unit of data: "spikes/s", "spikes/bin", "auROC",
        %                    "uV" or "V"; normalized: "z", "%", "x baseline" or
        %                    "0-1" ("subtract" keeps the unit). Use it for axis
        %                    labels.
        %     R.settings     struct
        %                    The settings that made R (see the table above), e.g.
        %                    R.settings.measure, R.settings.data,
        %                    R.settings.window.pre.
        %     R.datasets     table, one row per ticked dataset
        %                    key, name, subject, date, status ("done", "cached",
        %                    "skipped" or "error"), message, nRows, nEpochs,
        %                    nGroups, seconds. This table answers "why is dataset
        %                    X missing".
        %     R.keys         string column
        %                    The datasets whose rows are in R, in row order.
        %     R.created      datetime
        %                    When the result was assembled.
        %     R.name         string
        %                    A default name for the result (ResultName is
        %                    Result's), one
        %                    identifier: the filter's tags (joined by "_", by
        %                    "_or_" with TagMode "any"; without filter tags,
        %                    the tags every dataset of R.keys holds), the event
        %                    the epochs are aligned to, the responses kept
        %                    ("AllTrials" without any) and the measure, e.g.
        %                    "ofc_perceptual_training_StimOnset_Hit_FiringRate".
        %                    Made by compute and kept in the result file.
        %     R.raw          double, the size of R.data, or []
        %                    The values before normalization ([] when
        %                    settings.normalize.method is "none").
        %     R.normalization struct
        %                    How R.data was normalized (epochMatrixNormalize):
        %                    method, baseline, scope, rawUnits, center and scale
        %                    (R.data = (R.raw - center) ./ scale), undefined
        %                    (logical [nRows x nGroups]: NaN for a zero or flat
        %                    baseline), nBaseline.
        %     R.labels       struct
        %                    Labels and a description in words (epochMatrixLabels):
        %                    value (R.data's axis label), measure, time (R.t's),
        %                    event, group, groups (one per group), rows, trials,
        %                    window, bins, baseline, normalization, description.
        %                    A restored result's are made again, in the current
        %                    wording.
        %     R.epochs       struct column, one per dataset of R.keys, or []
        %                    Each epoch before any average, with
        %                    settings.keepEpochs (the Measure tab's "Keep each
        %                    epoch"): key, name, rows (of R.rows), E (the epochs,
        %                    with resultGroup, the group in R.groupLabels), and
        %                    spikes (per row: times from the event, epoch) or
        %                    data (signals: single [nRows x nTime x nEpochs]).
        %                    See epochMatrix. The result file leaves them out
        %                    (the kept parts hold them); a restore assembles
        %                    them again from the parts.
        %   Notes on the fields:
        %     Subject and Date come from subjectAndDate: the subject from the
        %     dataset's name (the project's name pattern); the date is the day
        %     the recording started (the project's AcqDate) when that is known,
        %     else the date in the name. The table's Subject and Date are the
        %     same (both use one function with the same inputs).
        %     Group labels: NaN is treated as one label, and groups are matched
        %     across datasets as epochMatrix's help describes.
        %   ("The table above" is epochMatrixSettings' list of the fields of S.)
        Sessions = []                      % the last loadSessions' datasets ([] before one): a struct column of sessionData's D, on their own clock, one per dataset and kind of data (D.data)
        Runs                               % the DatasetRuns holding every dataset's parts and forEach values
        LoadedData                         % the DatasetCache holding each dataset's loaded data between runs (Caching)
        Busy (1,1) logical = false         % the progress strip is running (progressStart .. progressFinish)
        CancelRequested (1,1) logical = false   % Cancel was pressed (or cancel() called) since progressStart
        Fig = []                           % the uifigure
        Ctl = struct()                     % the controls
        Sort = TableSort.none()            % the table's sort (a header click; TableSort state)
        SettingsFile (1,1) string = ""     % the settings file last loaded or saved ("" = none): saveSettings() writes it
        RecentSettings (:,1) string = strings(0, 1)   % the settings files last loaded or saved, newest first (File > Recent settings)
        Scripts (:,1) string = strings(0, 1)   % the post-processing scripts listed (full paths; the Script drop-down)
        Definitions = reshape(struct('name', {}, 'ref', {}, 'window', {}, 'selection', {}), 0, 1)   % the named event, window and trials (struct column: name, ref, window, selection; the definitions drop-down)
    end

    properties
        OnChange = []                      % OnChange(B, what): "scan" | "filter" | "ticks" | "tags" | "variables" | "settings" | "definitions" | "result" | "sessions" | "script" | "done" | "closed"
        Advanced (1,1) logical = false     % typing B lists every property (true) or only what a script reads (false: the results, settings, filter and datasets)
    end

    properties (Hidden)
        ProgressHook = []                  % ProgressHook(B, fraction, message) after each progress call (tests)
    end

    properties (Hidden, SetAccess = private)
        SequenceDialog = []                % the Event sequence window (AlignControls.editSequence), when open
        EpochWindow = []                   % the Epoch Diagram window (showEpochs), when open
        CountsWindow = []                  % the Epochs per group window (showGroupCounts), when open
        RasterWindow = []                  % the Trial rasters window (showRasters), when open
        DetailsWindow = []                 % the Details window (showDetails), when open
        TagWindow = []                     % the tag dialog (editTags: TagDialog), when open
        VariableWindow = []                % the variable dialog (editVariables: VariableDialog), when open
        DownsampleWindow = []              % the Downsample signals dialog (editDownsample: DownsampleDialog), when open
        LastRun table = table()          % what the last compute, forEach or load did, a row per dataset and kind: kind, key, name, status, message, seconds (runDetails)
    end

    properties (Dependent)
        Settings                           % epochMatrixSettings' struct (set: the whole struct, checked by epochMatrixSettings)
        Filter                             % struct: Subjects, ExcludeSubjects, Tags, TagMode, ExcludeTags, Search
        Selected                           % the ticked dataset keys (string column, in the datasets' order)
        ResultFile                         % the result file ("" = none)
        Table                              % the rows shown (the filter's, in the table's sort)
        Shown                              % their keys
        ResultCurrent                      % Result was computed with these settings on these ticks, from the outputs of the last scan
        Computed                           % when Result was computed (Result.created; NaT before a compute): the last compute, or the result file's
        Workers                          % process workers compute and forEach use (0 = here; DatasetRuns.run's Workers)
        OnTop                              % the window stays above the other windows (WindowStyle "alwaysontop")
        Script                             % the post-processing script picked ("" = none; set: a file, added to Scripts)
        ScriptAfterCompute                 % Compute in the window runs Script after (the "After Compute, run" box)
        Caching                            % struct, what is kept between runs (the Cache menu; see the class help):
        %   Results, Earlier, SaveResults   computed results: reuse them, keep
        %                    those of earlier settings, save them in the result file
        %   Spikes, Signals  loaded data: which are kept in memory
        %   LimitGB          the most memory the loaded data may take, GB
        %   Compute, RawData, Scripts   the runs that keep the data they load
        %   Here             with Workers, load here while the data fit
        %   Set a struct of some fields; the others stay.
    end

    properties (Dependent, SetAccess = private)
        Result                             % the first kind's result of the last compute (Results' first field; [] before one)
        ResultName                         % Result's default name (Result.name; "" before a compute): tags, event, trials, measure
    end

    properties (Access = private)
        SettingsS = []                     % the full settings struct
        Ids = struct()                     % its cache identity per kind of data (epochMatrixSettings' ID with Kind=), by kind
        IdText (1,1) string = ""           % DatasetRuns.idText(Ids)
        PartNames (1,:) string = strings(1, 0)   % the Runs name of each kind's parts (epochMatrixSettings' NAME), in data's order
        ResultIdText (1,1) string = ""     % ... of Results'
        ResultStamps table = table(strings(0, 1), strings(0, 1), 'VariableNames', {'key', 'stamp'})   % the outputs' stamp each dataset of Results was computed from (a dataset whose stamp is not known has no row)
        FilterS = struct()
        SelectedKeys (:,1) string = strings(0, 1)
        HasTicks (1,1) logical = false     % the ticks were set (restored, given, or by a scan)
        ResultFileS (1,1) string = ""
        DefaultFile (1,1) logical = true   % ResultFile follows Root
        SavedSig (1,1) string = ""         % the state last written to (or read from) the result file
        NotSavedWarned (1,1) logical = false
        Failed = struct('kind', {}, 'key', {}, 'stamp', {}, 'idText', {})   % datasets whose last compute failed (an error keeps no part): kind of data, key, outputs stamp and settings id then; the Cached column says "error" while both hold
        Clock = []                         % ProgressClock of the strip's run
        RunStart = []                      % tic of the strip's run
        RunTitle (1,1) string = ""
        RunTotal = []
        RunFraction (1,1) double = 0
        LastPrint (1,1) double = -Inf      % seconds into the run of the last printed line
        ListKey (1,1) string = ""          % the clicked row's dataset: the lists load its source
        TagPolicy (1,1) string = "all"     % the tag dialog's bulk policy last chosen ("all" | "skip"), kept for the session
        ProbeKey (1,1) string = ""         % the dataset whose probe the Channels tab draws ("" = none drawn)
        SettingsFolder (1,1) string = ""
        DoneFlag (1,1) logical = false
        OwnRun (1,1) logical = false       % the strip's run is the browser's own scan, compute or forEach (they end it themselves)
        WorkersN (1,1) double = 0          % Workers
        OnTopS (1,1) logical = false       % OnTop
        ScriptS (1,1) string = ""          % Script
        AfterS (1,1) logical = false       % ScriptAfterCompute
        ScriptFolder (1,1) string = ""     % the folder of the last script added (the + dialog starts there)
        DefinitionName (1,1) string = ""   % the definition shown in the drop-down ("" = none): − drops it
        DefinitionTyped (1,1) logical = false   % DefinitionName was typed in the drop-down: + keeps the settings under it (replacing one of that name)
        Splash AppSplash = AppSplash.empty % the startup window (AppSplash; open while the window is built and the root scanned)
        CacheS = struct()                  % Caching's fields kept here (Spikes, Signals and LimitGB live in LoadedData)
    end

    properties (Constant)
        EarlierSettings = 5                % Caching.Earlier: the settings whose results are kept per dataset (DatasetRuns' MaxIds)
        LimitChoicesGB = [1 2 4 8 16 32 64]   % the Cache menu's Memory for loaded data
        PrefGroup = "EphysDatasetBrowser"
        LegacyPrefGroup = "DatasetBrowser"   % the group before the class was renamed: read when PrefGroup has none
        WikiURL = "https://github.com/dstolz/ephys_analysis/wiki"   % the Help menu's pages
        Schema = "dataset-browser-results"
        Version = 2                        % 2: "results", one per kind of data (1: "result")
    end

    properties (Constant, Access = private)
        ScriptProps = ["Result" "Results" "ResultName" "Computed" "ResultCurrent" "Sessions" ...
            "Settings" "Filter" "Datasets" "Selected" "Table" "Root"]   % what typing B lists without Advanced
        DataItems = ["units" "detected" DatasetOutputs.SignalTypes]   % the Data boxes: spikes, then each signal (LFP MUA SPIKE AUX CSD)
        Controls = ["Root" "Browse" "Pattern" "Scan" "Subject" "NotSubject" "Search" "Tags" "TagMode" "NotTags" ...
            "TickShown" "UntickAll" "Table" "FileMenu" "CacheMenu" "Data" "Normalize" "NormBaseline" "NormScope" ...
            "Shanks" "Channels" "ProbeAll" "Probe" "Merge" "Classes" "Measure" "Bin" "Baseline" ...
            "SigBaseline" "Detrend" "Rectify" "Magnitude" "Statistic" "Downsample" "KeepEpochs" "Compute" "LoadSessions" "LoadTrials" "Workers" ...
            "GroupCounts" "Details" "ScriptAfter" "ScriptList" "ScriptAdd" "ScriptRemove" "ScriptEdit" "ScriptRun" "DefList" "DefAdd" "DefRemove"]
        MaxRecent = 10                     % RecentSettings' length
        ErrorColor = [0.75 0.1 0.1]
        TextColor = [0.25 0.25 0.25]
    end

    methods
        function B = EphysDatasetBrowser(root, opts)
            %EphysDatasetBrowser  The browser of ROOT (see the class help).
            arguments
                root (1,1) string = ""
                opts.NamePattern (1,1) string
                opts.OutputRoot (1,1) string
                opts.Recordings (1,1) string
                opts.Settings = []
                opts.Filter = []
                opts.ResultFile (1,1) string = ""
                opts.Visible (1,1) logical = true
                opts.Scan (1,1) logical = true
                opts.Workers (1,1) double {mustBeInteger, mustBeNonnegative}
                opts.Splash (1,1) logical = ~batchStartupOptionUsed()   % no one watches a -batch run
                opts.Advanced (1,1) logical = false
            end
            % Behind the startup window (AppSplash) the UI is built hidden and
            % the root scanned; the window shows at the end. A hidden browser
            % (Visible=false) or Splash=false has none.
            [steps, weights] = startupSteps();
            B.Advanced = opts.Advanced;
            B.Splash = AppSplash("Dataset browser", steps, weights, Show=opts.Visible && opts.Splash);
            splash = B.Splash;
            unfinished = onCleanup(@() splash.close()); %#ok<NASGU> an error closes the splash too
            B.Splash.step("settings", "Reading the preferences ...");
            B.CacheS = EphysDatasetBrowser.defaultCaching();
            B.LoadedData = DatasetCache(LimitMB=1024 * EphysDatasetBrowser.defaultLimitGB());
            B.takeRuns(DatasetRuns());
            B.Datasets = EphysDatasetBrowser.emptyDatasets();
            B.FilterS = EphysDatasetBrowser.noFilter();
            B.takeSettings(epochMatrixSettings());
            prefs = EphysDatasetBrowser.readPrefs();
            if root == "" && isfield(prefs, 'Root'); root = string(prefs.Root); end
            B.Root = strtrim(root);
            B.NamePattern = EphysDataset.DefaultNamePattern;
            if isfield(prefs, 'NamePattern') && string(prefs.NamePattern) ~= ""; B.NamePattern = string(prefs.NamePattern); end
            if isfield(prefs, 'SettingsFolder'); B.SettingsFolder = string(prefs.SettingsFolder); end
            if isfield(prefs, 'RecentSettings') && (iscellstr(prefs.RecentSettings) || isstring(prefs.RecentSettings) || ischar(prefs.RecentSettings))
                r = reshape(string(prefs.RecentSettings), [], 1);
                B.RecentSettings = r(r ~= "");
            end
            if isfield(prefs, 'Sort'); B.Sort = TableSort.fromPref(prefs.Sort); end
            if isfield(prefs, 'Workers') && isnumeric(prefs.Workers) && isscalar(prefs.Workers) && prefs.Workers >= 0
                B.WorkersN = round(double(prefs.Workers));
            end
            nPool = EphysDatasetBrowser.openPoolWorkers();
            if nPool > 0; B.WorkersN = nPool; end
            if isfield(opts, 'Workers'); B.WorkersN = opts.Workers; end
            if isfield(prefs, 'OnTop') && (islogical(prefs.OnTop) || isnumeric(prefs.OnTop)) && isscalar(prefs.OnTop)
                B.OnTopS = logical(prefs.OnTop);
            end
            B.readScriptPrefs(prefs);
            if isfield(prefs, 'Caching') && isstruct(prefs.Caching) && isscalar(prefs.Caching)
                try
                    B.applyCaching(prefs.Caching);
                catch
                    % preferences are a convenience: a bad one keeps the defaults
                end
            end
            B.DefaultFile = opts.ResultFile == "";
            B.ResultFileS = opts.ResultFile;
            if B.DefaultFile; B.ResultFileS = EphysDatasetBrowser.defaultFile(B.Root); end

            B.Splash.step("window", "Building the window ...");
            B.build(prefs);
            B.Splash.step("restore", "Restoring the last session ...");
            % precedence: the options, then the result file, then the defaults
            if B.ResultFileS ~= "" && isfile(B.ResultFileS)
                B.restoreFile(B.ResultFileS, false);
            end
            if isfield(opts, 'NamePattern'); B.NamePattern = opts.NamePattern; end
            if isfield(opts, 'OutputRoot'); B.OutputRoot = opts.OutputRoot; end
            if isfield(opts, 'Recordings'); B.Recordings = opts.Recordings; end
            if ~isempty(opts.Settings)
                if isstring(opts.Settings) || ischar(opts.Settings)
                    B.Definitions = fileDefinitions(string(opts.Settings));
                end
                B.setSettings(opts.Settings, false);
                if isstring(opts.Settings) || ischar(opts.Settings)
                    B.tookFile(string(opts.Settings));
                else
                    B.SettingsFile = "";
                end
            end
            if ~isempty(opts.Filter); B.FilterS = EphysDatasetBrowser.checkFilter(opts.Filter, EphysDatasetBrowser.noFilter()); end
            B.refreshAll();
            behind = B.Splash.isOpen();   % the splash shows: the scan runs on the hidden window, then it shows
            if opts.Visible && ~behind; B.Fig.Visible = "on"; end
            if opts.Scan && B.Root ~= ""
                B.Splash.step("scan", "Scanning " + B.Root + " ...");
                B.Splash.offerSkip("Skip scan");   % a slow share: the scan stops at the next dataset
                if opts.Visible
                    B.uiRun(@() B.scan());
                else
                    B.scan();
                end
                if EphysDatasetBrowser.skipAsked(B.Splash)
                    B.setStatus("The scan of " + B.Root + " was skipped at startup. Press Scan once the folder can be reached.");
                end
            elseif B.Root == ""
                B.setStatus("Choose the project root and press Scan.");
            end
            if behind
                B.Splash.step("show", "Drawing the window ...");
                B.Fig.Visible = "on";
                drawnow;
            end
            B.Splash.close();
        end

        function delete(B)
            B.closeWindows();
            if ~isempty(B.Fig) && isvalid(B.Fig); delete(B.Fig); end
            if isa(B.LoadedData, 'DatasetCache') && isvalid(B.LoadedData); B.LoadedData.clear(); end
        end

        % --- dependent properties ----------------------------------------------------------
        function S = get.Settings(B)
            S = B.SettingsS;
        end

        function set.Settings(B, S)
            B.closeSequenceDialog();
            B.setSettings(S, true);
        end

        function f = get.Filter(B)
            f = B.FilterS;
        end

        function set.Filter(B, f)
            if isempty(f); f = EphysDatasetBrowser.noFilter(); end
            B.FilterS = EphysDatasetBrowser.checkFilter(f, EphysDatasetBrowser.noFilter());
            B.refreshFilterControls();
            B.refreshTable();
            B.changed("filter");
        end

        function k = get.Selected(B)
            k = B.SelectedKeys;
        end

        function set.Selected(B, keys)
            B.setTicks(B.keysOf(keys));
        end

        function f = get.ResultFile(B)
            f = B.ResultFileS;
        end

        function set.ResultFile(B, f)
            B.ResultFileS = string(f);
            B.DefaultFile = false;
        end

        function T = get.Table(B)
            T = B.buildTable();
        end

        function k = get.Shown(B)
            T = B.buildTable();
            k = T.Key;
        end

        function R = get.Result(B)
            R = [];
            if isstruct(B.Results)
                f = fieldnames(B.Results);
                if ~isempty(f); R = B.Results.(f{1}); end
            end
        end

        function tf = get.ResultCurrent(B)
            [tf, ~] = B.resultState();
        end

        function t = get.Computed(B)
            t = NaT;
            if isstruct(B.Result) && isfield(B.Result, 'created') && isa(B.Result.created, 'datetime')
                t = B.Result.created;
            end
        end

        function s = get.ResultName(B)
            s = "";
            if isstruct(B.Result) && isfield(B.Result, 'name'); s = string(B.Result.name); end
        end

        function n = get.Workers(B)
            n = B.WorkersN;
        end

        function set.Workers(B, n)
            arguments
                B
                n (1,1) double {mustBeInteger, mustBeNonnegative}
            end
            B.WorkersN = n;
            if B.uiOk(); B.Ctl.Workers.Value = n; end
        end

        function tf = get.OnTop(B)
            tf = B.OnTopS;
        end

        function set.OnTop(B, tf)
            arguments
                B
                tf (1,1) logical
            end
            B.OnTopS = tf;
            if B.uiOk()
                B.Ctl.OnTop.Value = tf;
                if tf; B.Fig.WindowStyle = "alwaysontop"; else; B.Fig.WindowStyle = "normal"; end
            end
        end

        function f = get.Script(B)
            f = B.ScriptS;
        end

        function set.Script(B, file)
            arguments
                B
                file (1,1) string
            end
            k = find(lower(B.Scripts) == lower(fullPath(file)), 1);
            if isempty(k)
                B.addScript(file);   % listed, then picked
            else
                B.ScriptS = B.Scripts(k);   % listed: picked even when the file is gone (to remove it)
                B.refreshScripts();
            end
        end

        function tf = get.ScriptAfterCompute(B)
            tf = B.AfterS;
        end

        function set.ScriptAfterCompute(B, tf)
            arguments
                B
                tf (1,1) logical
            end
            B.AfterS = tf;
            B.refreshScripts();
        end

        function c = get.Caching(B)
            c = B.CacheS;
            c.Spikes = B.LoadedData.Spikes;
            c.Signals = B.LoadedData.Signals;
            c.LimitGB = B.LoadedData.LimitMB / 1024;
            c = orderfields(c, {'Results', 'Earlier', 'SaveResults', 'Spikes', 'Signals', 'LimitGB', 'Compute', 'RawData', 'Scripts', 'Here'});
        end

        function set.Caching(B, c)
            B.applyCaching(c);
        end

        function clearLoadedData(B)
            %clearLoadedData  Free the data held in memory (LoadedData): the next run reads its datasets from disk again.
            was = B.LoadedData.summary();
            B.LoadedData.clear();
            B.refreshCacheMenu();
            B.setStatus("Freed the loaded data (" + was + ").");
        end

        % --- scanning ----------------------------------------------------------------------
        function scan(B, opts)
            %scan  Find the root's datasets: which outputs each has and its tags (no source is loaded).
            %   scan(B, Root=, NamePattern=) first takes a new root (its result
            %   file, when ResultFile follows the root) or name pattern, as
            %   the Scan button does with the fields above the table. A new
            %   root that cannot be reached changes nothing (NoRoot); the
            %   root before keeps its ticks and results in its result file.
            %   Without NamePattern a new root takes the pattern saved in
            %   its result file, else the one in use stays.
            arguments
                B
                opts.Root (1,1) string
                opts.NamePattern (1,1) string
            end
            root = B.Root;
            if isfield(opts, 'Root') && ~EphysDatasetBrowser.sameRoot(opts.Root, B.Root); root = strtrim(opts.Root); end
            [ok, why] = folderReachable(root, 5);   % before switchRoot, which clears what is listed
            if ~ok
                error('EphysDatasetBrowser:NoRoot', 'Cannot scan "%s": %s.', root, why);
            end
            if root ~= B.Root; B.switchRoot(root); end
            if isfield(opts, 'NamePattern') && strtrim(opts.NamePattern) ~= ""; B.NamePattern = strtrim(opts.NamePattern); end
            cfg = EphysAnalysisConfig();
            cfg.Source.Mode = "project";
            cfg.Source.Root = B.Root;
            cfg.Source.OutputRoot = B.OutputRoot;
            cfg.Source.NamePattern = B.NamePattern;
            cfg.Source.Recordings = B.Recordings;
            cfg.Source.Selection = "all";
            own = B.beginOwnRun(); %#ok<NASGU> cleared on return
            B.progressStart("Scanning " + B.Root);
            stopper = onCleanup(@() B.endRun("Scan stopped."));
            try
                r = EphysAnalysisRunner(cfg, LogFcn=[], ProgressFcn=@(f, m) B.scanProgress(0.5 * f, m));
                r.ProgressFcn = [];
                D = B.readDatasets(r);
            catch ME
                if endsWith(string(ME.identifier), ":Canceled")
                    B.endRun("Scan canceled: the datasets listed before stay.");
                    error('EphysDatasetBrowser:Canceled', 'The scan was canceled.');
                end
                rethrow(ME);
            end
            B.keepLoaded(r, D);   % the unchanged datasets' loaded data and sources move to the new runner
            B.Runner = r;
            B.Datasets = D;
            B.ProbeKey = "";   % the new runner's sources: the probe is read again
            if B.HasTicks
                B.SelectedKeys = D.key(ismember(D.key, B.SelectedKeys));
            else
                B.SelectedKeys = D.key(B.filterKeep(D));
                B.HasTicks = true;
            end
            B.progressFinish(sprintf("%d dataset(s) found in %s", height(D), B.Root));
            clear stopper
            B.refreshAll();
            B.changed("scan");
        end

        function msg = openFromDatabase(B, folders)
            %openFromDatabase  Recordings found in the lab database, as the ticked datasets (File > Open from database...).
            %   openFromDatabase(B) opens LabLocatorDialog; the output folders
            %   of the recordings picked come back here. MSG =
            %   openFromDatabase(B, FOLDERS) takes the output folders FOLDERS
            %   (scripts, tests). The root becomes the folder that holds them
            %   all (LabLocator.commonFolder: the copy of an output root they
            %   are in, or the project root when the outputs are beside the
            %   recordings), it is scanned (scan), and those datasets are
            %   ticked, every other one unticked. MSG, also on the status
            %   line, names a folder the scan did not find as a dataset.
            %   Folders with no folder in common change nothing
            %   (EphysDatasetBrowser:NoCommonFolder).
            arguments
                B
                folders (1,:) string = strings(1, 0)
            end
            msg = "";
            if nargin < 2
                LabLocatorDialog.open(Parent=B.Fig, What="outputs", OnDone=@(f) B.uiRun(@() B.openFromDatabase(f)));
                return
            end
            folders = regexprep(strtrim(folders), '[\\/]+$', '');
            folders = unique(folders(strlength(folders) > 0), "stable");
            if isempty(folders); return; end
            root = LabLocator.commonFolder(folders);
            if root == ""
                error('EphysDatasetBrowser:NoCommonFolder', ['The %d output folders have no folder in common (other drives ' ...
                    'or shares): pick the recordings of one drive or share.'], numel(folders));
            end
            B.scan(Root=root);
            want = EphysDataset.pathKey(folders);
            r = B.Runner;
            keys = strings(0, 1);
            found = false(1, numel(folders));
            for k = 1:numel(r.Keys)
                out = r.Outputs(k);
                here = string(r.datasetFolder(k));
                if ~isempty(out.Dataset); here = [here, string(out.Dataset.Folder)]; end %#ok<AGROW>
                hit = ismember(want, EphysDataset.pathKey(here));
                if ~any(hit); continue; end
                found = found | hit;
                keys(end + 1, 1) = r.Keys(k); %#ok<AGROW>
            end
            B.untickAll();
            if ~isempty(keys); B.tick(keys); end
            msg = sprintf("Opened %d recording(s) from the lab database: the root is %s, %d ticked.", ...
                numel(folders), root, numel(keys));
            if any(~found)
                msg = msg + " Not found as datasets by the scan: " + strjoin(folders(~found), ", ") + ".";
            end
            B.setStatus(msg);
        end

        % --- filter and ticks ----------------------------------------------------------------
        function setFilter(B, opts)
            %setFilter  Set some of the filter's terms (datasetFilter's options); the others stay.
            arguments
                B
                opts.Subjects
                opts.ExcludeSubjects
                opts.Tags
                opts.TagMode
                opts.ExcludeTags
                opts.Search
            end
            B.FilterS = EphysDatasetBrowser.checkFilter(opts, B.FilterS);
            B.refreshFilterControls();
            B.refreshTable();
            B.changed("filter");
        end

        function clearFilter(B)
            %clearFilter  Show every dataset.
            B.Filter = [];
        end

        function tick(B, keys, tf)
            %tick  Tick (TF true, the default) or untick the datasets KEYS (keys or names).
            if nargin < 3; tf = true; end
            keys = B.keysOf(keys);
            if tf
                sel = [B.SelectedKeys; keys];
            else
                sel = B.SelectedKeys(~ismember(B.SelectedKeys, keys));
            end
            B.setTicks(sel);
        end

        function tickShown(B)
            %tickShown  Tick the datasets shown, untick those the filter hides.
            B.setTicks(B.Shown);
        end

        function untickAll(B)
            %untickAll  Untick every dataset, shown or hidden.
            B.setTicks(strings(0, 1));
        end

        function sortBy(B, column, direction)
            %sortBy  Sort the table by COLUMN (a column name), "ascend" (default) or "descend", as a header click.
            if nargin < 3; direction = "ascend"; end
            B.Sort = struct('column', string(column), 'direction', string(direction));
            B.refreshTable();
        end

        function clearSort(B)
            %clearSort  The rows in the scan's order again.
            B.Sort = TableSort.none();
            B.refreshTable();
        end

        function setListSource(B, key)
            %setListSource  The dataset whose lines and parameters the form's lists offer (a clicked row).
            k = B.keysOf(key);
            B.ListKey = k(1);
        end

        % --- the form --------------------------------------------------------------------------
        function formEdit(B, control, value)
            %formEdit  Put VALUE in the form control CONTROL (a field of Ctl or of Ctl.Align) and apply it, as an edit there.
            %   The edit is merged into the whole settings struct and checked
            %   (epochMatrixSettings); an edit that does not fit is undone in
            %   the control and its reason shown in the status line.
            control = string(control);
            if nargin > 2 && control == "Data"   % a box per kind: VALUE the kinds ticked
                for k = 1:numel(B.Ctl.Data); B.Ctl.Data(k).Value = ismember(B.DataItems(k), string(value)); end
            elseif nargin > 2 && control == "Classes"   % a box per unit class: VALUE the classes ticked
                for k = 1:numel(B.Ctl.Classes)
                    B.Ctl.Classes(k).Value = ismember(EphysAnalysisConfig.UnitClasses(k), string(value));
                end
            elseif nargin > 2
                if isfield(B.Ctl.Align, control)
                    c = B.Ctl.Align.(control);
                else
                    c = B.Ctl.(control);
                end
                if isa(c, 'matlab.ui.control.ListBox')
                    c.Value = cellstr(string(value));
                elseif isa(c, 'matlab.ui.control.NumericEditField') || isa(c, 'matlab.ui.control.CheckBox') ...
                        || isa(c, 'matlab.ui.control.Spinner')
                    c.Value = value;
                else
                    c.Value = char(string(value));
                end
            end
            B.onFormEdit(control);
        end

        function fillLists(B)
            %fillLists  Offer the lines and trial parameters of one dataset in the form's lists.
            %   One source is loaded (B.source): the clicked row's dataset,
            %   else the first ticked one, else the first. Values typed or
            %   loaded that the dataset lacks stay.
            key = B.listKey();
            if key == "" || ~B.uiOk(); return; end
            try
                src = B.source(key);
            catch ME
                B.setStatus("Cannot read " + key + " for the lists: " + string(ME.message), true);
                return
            end
            AlignControls.fillItems(B.Ctl.Align, src);
            B.setStatus("Lists from " + src.name + ".");
        end

        function showEpochs(B)
            %showEpochs  The Epoch Diagram window (EpochDiagram): how the settings cut one dataset into epochs.
            %   The dataset is the one the lists come from (the clicked row's,
            %   else the first ticked). The window is redrawn on every
            %   settings edit and row click until it is closed; it closes
            %   with the browser. A second call raises it.
            B.needRunner();
            d = B.EpochWindow;
            if isempty(d) || ~isvalid(d) || ~d.isOpen()
                B.EpochWindow = EpochDiagram(Owner=B.Fig);
            else
                figure(d.Fig);
            end
            B.refreshEpochs();
        end

        function showGroupCounts(B)
            %showGroupCounts  The Epochs per group window (EpochGroupCounts): one dataset's epochs counted by group.
            %   A bar per group of the Trials tab's selection (Group by: e.g.
            %   a bar per depth) with its number of epochs, and a table of
            %   each group's trials and epochs, as Compute cuts them, for the
            %   dataset the lists come from (the clicked row's, else the
            %   first ticked). The window is redrawn on every settings edit
            %   and row click until it is closed; it closes with the browser.
            %   A second call raises it.
            B.needRunner();
            w = B.CountsWindow;
            if isempty(w) || ~isvalid(w) || ~w.isOpen()
                owner = [];
                if B.uiOk(); owner = B.Fig; end
                B.CountsWindow = EpochGroupCounts(Owner=owner, Visible=~B.headless());
            elseif ~B.headless()
                figure(w.Fig);
            end
            B.refreshGroupCounts();
        end

        function s = notComputedText(B)
            %notComputedText  "2 not computed: recA (no sorted units), recB (error: ...)" for the last run; "" when every dataset gave something.
            %   A dataset counts when it was skipped (the reason), failed (the
            %   error's first line) or gave no rows. With several kinds of
            %   data each is named by its kind first ("LFP: recA (no LFP
            %   extract)"). Details... lists them all with the whole messages.
            s = "";
            L = B.LastRun;
            if isempty(L); return; end
            bad = ismember(L.status, ["skipped" "error"]) | (L.status == "done" & L.nRows == 0);
            if ~any(bad); return; end
            multi = numel(unique(L.kind)) > 1;
            parts = strings(0, 1);
            for k = reshape(find(bad), 1, [])
                what = EphysDatasetBrowser.reasonText(L.status(k), L.message(k), L.name(k));
                p = L.name(k) + " (" + what + ")";
                if multi; p = L.kind(k) + ": " + p; end
                parts(end+1, 1) = p; %#ok<AGROW>
            end
            shown = parts(1:min(3, end));
            s = sprintf("%d not computed: ", numel(parts)) + strjoin(shown, ", ");
            if numel(parts) > numel(shown); s = s + sprintf(", and %d more", numel(parts) - numel(shown)); end
            s = s + ". Details... lists them.";
        end

        function T = runDetails(B)
            %runDetails  What the last compute, forEach or load did, a row per dataset and kind of data: Dataset, Data, Status, Reason, Seconds.
            %   The datasets that gave nothing come first (errors, then
            %   skipped, then those with no rows), each with the whole
            %   message (Reason) the run kept: "(no sorting folder)" and
            %   the like, or the error's text. It is the table the Details...
            %   button shows; for a compute, B.Result.datasets holds the same
            %   (and more: subject, date, rows, epochs, groups).
            L = B.LastRun;
            if isempty(L)
                T = table(strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), zeros(0, 1), ...
                    'VariableNames', {'Dataset', 'Data', 'Status', 'Reason', 'Seconds'});
                return
            end
            status = L.status;
            status(L.status == "done" & L.nRows == 0) = "no rows";
            reason = L.message;
            reason(status == "no rows") = "the dataset gave no rows (nothing passed the filters, or no unit or channel was left)";
            T = table(L.name, L.kind, status, reason, L.seconds, 'VariableNames', {'Dataset', 'Data', 'Status', 'Reason', 'Seconds'});
            rank = zeros(height(T), 1);
            rank(T.Status == "skipped") = 1;
            rank(T.Status == "no rows") = 2;
            rank(~ismember(T.Status, ["error" "skipped" "no rows"])) = 3;
            [~, o] = sort(rank);   % sort keeps the order of equal ranks
            T = T(o, :);
        end

        function w = showShortcuts(B)
            %showShortcuts  A small window that lists the keys and the right-click menus (Help > Keyboard shortcuts and right-click menus).
            c = "Ctrl";
            if ismac; c = "Cmd"; end
            L = [ ...
                "KEYS"
                "  " + c + "+O    File > Load settings..."
                "  " + c + "+S    File > Save settings"
                "  " + c + "+Shift+D    File > Lab Database..."
                ""
                "MOUSE"
                "  Use box           tick or untick the dataset for Compute and Raw Data"
                "  Column header     sort the table by that column (a second click reverses it)"
                "  A row             the form's lists (events, lines, parameters, probe) load that dataset"
                "  A Tags cell       edit that dataset's tags (written to its manifest)"
                "  A Variables cell  edit that dataset's variables (written to its manifest)"
                "  Probe             click a shank or a site to keep it; All keeps every one"
                ""
                "RIGHT-CLICK THE TABLE"
                "  Clear sort                    back to the scan's order"
                "  Open manifest viewer          the clicked row's dataset in the manifest viewer (also File menu)"
                "  Edit tags...                  the tags of the selected rows (click, Shift+click, Ctrl+click), else the clicked row"
                "  Edit tags (ticked)...         the tags of the ticked datasets: add tags to all of them, or remove tags from all"
                "  Edit variables...             the variables of the selected rows, else the clicked row"
                "  Edit variables (ticked)...    the variables of the ticked datasets"
                "  Forget cached (ticked)        drop the kept parts of the ticked datasets, so Compute works them out again"
                "  Details of the last run...    the datasets the last Compute or Raw Data gave nothing for, and why"
                ""
                "CELLS OF THE CACHED COLUMN"
                "  green    cached for these settings           yellow   old: other settings, or its outputs changed"
                "  red      skipped: <reason>, or error         (Details... has the whole message)"];
            w = AppDialog.showText("Dataset browser: keyboard shortcuts and right-click menus", L, Parent=B.Fig, Size=[700 420], ...
                Visible=~B.headless());
        end

        function v = viewManifest(B, key)
            %viewManifest  Open a dataset's manifest in a ManifestViewerApp window (the table's right-click menu, File menu).
            %   V = B.viewManifest() opens the clicked row's dataset (else
            %   the first ticked, else the first); B.viewManifest(KEY) the
            %   dataset with that key. The viewer is read-only. A dataset
            %   without a manifest on disk is named in the status line and
            %   V is empty. The window stays hidden when the browser is.
            arguments
                B
                key (1,1) string = ""
            end
            v = [];
            B.needRunner();
            if key == ""; key = B.listKey(); end
            i = B.Runner.index(key);
            if i == 0
                error('EphysDatasetBrowser:NoDataset', 'No dataset "%s".', key);
            end
            file = string(B.Runner.Outputs(i).ManifestFile);
            if file == "" || ~isfile(file)
                B.setStatus("No manifest on disk for " + B.Datasets.name(B.Datasets.key == key) + ".", true);
                return
            end
            v = ManifestViewerApp(file);
            if B.headless(); v.Fig.Visible = "off"; end
            B.setStatus("Opened the manifest of " + B.Datasets.name(B.Datasets.key == key) + ".");
        end

        function dlg = editTags(B, keys)
            %editTags  Edit datasets' tags in the tag dialog (TagDialog); OK writes them to the datasets' manifests.
            %   DLG = B.editTags() opens it on the rows selected in the
            %   table (click, Shift+click, Ctrl+click: the right-click
            %   menu's Edit tags...), else on the clicked row's dataset
            %   (else the first ticked, else the first). B.editTags(KEYS)
            %   opens it on those datasets (keys, names or indices of
            %   Datasets); the menu's Edit tags (ticked)... passes the
            %   ticked ones. A click on a Tags cell opens it on that row's
            %   dataset alone.
            %   One dataset: the dialog edits its set. Several: it adds
            %   tags to all of them or removes tags from all of them; a
            %   dataset an Add would take past TagSet.MaxTags either cancels
            %   the edit or is left out (the dialog's policy, kept for the
            %   session). It offers the tags in use on the root's datasets.
            %   On OK each new set is written as setTags writes it
            %   (writeManifestTags), and the status line says what was
            %   done; Cancel writes nothing. DLG is the TagDialog: its
            %   methods (pick, addTyped, removeCurrent, setMode, setPolicy,
            %   ok, cancel) drive it as the clicks do. With the dialog open
            %   already, that one comes to the front and is returned.
            %   Hidden with the browser. Refused while Busy.
            arguments
                B
                keys = []
            end
            B.needRunner();
            dlg = B.TagWindow;
            if ~isempty(dlg) && isvalid(dlg) && isvalid(dlg.Fig)
                if dlg.Fig.Visible == "on"; figure(dlg.Fig); end
                return
            end
            if B.Busy
                error('EphysDatasetBrowser:Busy', 'Wait for the run to end (or cancel it) before editing tags.');
            end
            if isempty(keys)
                keys = B.selectedRowKeys();
                if isempty(keys); keys = B.listKey(); end
            end
            keys = unique(B.keysOf(keys), 'stable');
            keys = keys(keys ~= "");
            if isempty(keys)
                error('EphysDatasetBrowser:NoDataset', 'No dataset to tag: scan the root first.');
            end
            D = B.Datasets;
            [~, loc] = ismember(keys, D.key);
            parent = [];
            if B.uiOk(); parent = B.Fig; end
            dlg = TagDialog(reshape(D.tagSet(loc), 1, []), TagSet.vocabulary(reshape(D.tagSet, 1, [])), ...
                Labels=reshape(D.name(loc), 1, []), Parent=parent, Policy=B.TagPolicy, Visible=~B.headless(), ...
                OnDone=@(r) B.uiRun(@() B.onTagsDone(keys, r)));
            B.TagWindow = dlg;
        end

        function setTags(B, keys, opts)
            %setTags  Change datasets' tags from a script: B.setTags(KEYS, Set=, Add=, Remove=).
            %   KEYS are keys, names or indices of Datasets. Set= is each
            %   dataset's whole new set ("" or {} for none), Add= tags added
            %   to each set, Remove= tags taken off each; given together:
            %   Set, then Add, then Remove. Tags are a string array, a
            %   cellstr or text separated by commas ("ofc, cohort-3"),
            %   trimmed and lowercased (TagSet). Every new set is checked
            %   first, and nothing is written unless all fit: a tag that
            %   breaks the rules errors TagSet:Invalid, a set past
            %   TagSet.MaxTags TagSet:TooMany (the dataset named).
            %   Each set is then written to the dataset's manifest
            %   (writeManifestTags: only its "tags" and "updated" change;
            %   a dataset without one, but with its recording, gets one).
            %   The table, the tag filter's lists and the sources already
            %   loaded follow; OnChange gets "tags". A dataset whose manifest
            %   cannot be written is named in the error
            %   EphysDatasetBrowser:TagsNotWritten, after the others are written.
            %   The manifest counts in each dataset's stamp, so the next
            %   Scan marks a retagged dataset's parts "old", as after a tag
            %   edit in the pipeline app; until then they stay cached.
            arguments
                B
                keys
                opts.Set
                opts.Add
                opts.Remove
            end
            if ~any(isfield(opts, ["Set" "Add" "Remove"]))
                error('EphysDatasetBrowser:BadValue', 'Give the tags to set, add or remove: Set=, Add= or Remove=.');
            end
            B.needRunner();
            keys = unique(B.keysOf(keys), 'stable');
            given = struct();
            for f = intersect(["Set" "Add" "Remove"], string(fieldnames(opts)).', 'stable')
                [given.(f), ~, why] = TagSet.fromText(opts.(f), TagSet.EntryDelimiter);
                if ~isempty(why)
                    error('TagSet:Invalid', '%s: %s', f, strjoin(why, '; '));
                end
            end
            D = B.Datasets;
            sets = cell(numel(keys), 1);
            for j = 1:numel(keys)
                k = find(D.key == keys(j), 1);
                t = D.tagSet{k};
                if isfield(given, 'Set'); t = given.Set; end
                if isfield(given, 'Add'); t = TagSet.union(t, given.Add); end
                if isfield(given, 'Remove'); t = TagSet.remove(t, given.Remove); end
                [ok, why] = TagSet.checkCount(t);
                if ~ok
                    error('TagSet:TooMany', '%s would have %s.', D.name(k), why);
                end
                sets{j} = t;
            end
            failed = B.writeTags(keys, sets);
            if ~isempty(failed)
                B.setStatus("Tags not written: " + strjoin(failed, "; "), true);
                error('EphysDatasetBrowser:TagsNotWritten', 'Tags not written: %s', strjoin(failed, "; "));
            end
            B.setStatus(sprintf("Wrote the tags of %d %s.", numel(keys), ternary(numel(keys) == 1, "dataset", "datasets")));
        end

        function dlg = editVariables(B, keys)
            %editVariables  Edit datasets' variables in the variable dialog (VariableDialog); OK writes them to the datasets' manifests.
            %   DLG = B.editVariables() opens it on the rows selected in the
            %   table (the right-click menu's Edit variables...), else on the
            %   clicked row's dataset (else the first ticked, else the
            %   first). B.editVariables(KEYS) opens it on those datasets
            %   (keys, names or indices of Datasets); the menu's Edit
            %   variables (ticked)... passes the ticked ones. A click on a
            %   Variables cell opens it on that row's dataset alone.
            %   The dialog has a row per dataset and a column per variable,
            %   and offers the variables in use on the root's datasets. On
            %   OK each changed dataset's set is written to its manifest
            %   (writeManifestVariables, which logs every change with the
            %   time and the user) and the status line says what was done.
            %   Only the variables changed in the dialog are written: those
            %   changed elsewhere since the scan (the pipeline app, ...) stay;
            %   Cancel writes nothing. DLG is the VariableDialog: its
            %   methods (newVariable, setLabel, setValue, fillColumn, ok,
            %   cancel, ...) drive it as the clicks do. With the dialog open
            %   already, that one comes to the front and is returned.
            %   Hidden with the browser. Refused while Busy.
            arguments
                B
                keys = []
            end
            B.needRunner();
            dlg = B.VariableWindow;
            if ~isempty(dlg) && isvalid(dlg) && isvalid(dlg.Fig)
                if dlg.Fig.Visible == "on"; figure(dlg.Fig); end
                return
            end
            if B.Busy
                error('EphysDatasetBrowser:Busy', 'Wait for the run to end (or cancel it) before editing variables.');
            end
            if isempty(keys)
                keys = B.selectedRowKeys();
                if isempty(keys); keys = B.listKey(); end
            end
            keys = unique(B.keysOf(keys), 'stable');
            keys = keys(keys ~= "");
            if isempty(keys)
                error('EphysDatasetBrowser:NoDataset', 'No dataset to edit: scan the root first.');
            end
            D = B.Datasets;
            [~, loc] = ismember(keys, D.key);
            parent = [];
            if B.uiOk(); parent = B.Fig; end
            was = D.varSet(loc);
            dlg = VariableDialog(reshape(was, 1, []), DatasetVariables.vocabulary(reshape(D.varSet, 1, [])), ...
                Labels=reshape(D.name(loc), 1, []), Parent=parent, Visible=~B.headless(), ...
                OnDone=@(r) B.uiRun(@() B.onVariablesDone(keys, was, r)));
            B.VariableWindow = dlg;
        end

        function dlg = editDownsample(B)
            %editDownsample  The Downsample signals dialog (DownsampleDialog): the rate each signal is brought to before Compute or Raw Data.
            %   DLG = B.editDownsample() opens it (the Downsample... button
            %   beside the Data boxes) on the settings' signal.downsample: a
            %   rate per signal (LFP, MUA, SPIKE, AUX, CSD; blank = the rate on
            %   file), with each signal's rate on file in the dataset the
            %   lists come from (the clicked row's, else the first ticked)
            %   once the root is scanned. On OK the rates go into Settings
            %   (the form, the Cached column and the summary follow; OnChange
            %   gets "settings"), and Compute and Raw Data bring each signal
            %   to its rate (resampleSignal: low-pass filtered first, zero
            %   phase, flat to 0.38 x the new rate) before anything else. A
            %   new rate for one signal keeps the cached parts of the
            %   others. Cancel changes nothing. DLG is the DownsampleDialog:
            %   setRate, clearRates, ok and cancel drive it as the clicks
            %   do. With the dialog open already, that one comes to the
            %   front and is returned. Refused while Busy. In a script, set
            %   the rates directly (signals left out keep their rate on file):
            %     B.Settings = epochMatrixSettings(B.Settings, signal=struct('downsample', struct('LFP', 250)));
            dlg = B.DownsampleWindow;
            if ~isempty(dlg) && isvalid(dlg) && dlg.isOpen()
                if dlg.Fig.Visible == "on"; figure(dlg.Fig); end
                return
            end
            if B.Busy
                error('EphysDatasetBrowser:Busy', 'Wait for the run to end (or cancel it) before changing the rates.');
            end
            fileRates = struct();
            name = "";
            key = B.listKey();
            if key ~= ""
                try
                    src = B.source(key);
                    fileRates = src.signalFs;
                    name = src.name;
                catch
                    % the rates on file stay unknown: the dialog says so
                end
            end
            parent = [];
            if B.uiOk(); parent = B.Fig; end
            dlg = DownsampleDialog(B.SettingsS.signal.downsample, FileRates=fileRates, Dataset=name, ...
                Ticked=B.SettingsS.data, Parent=parent, Visible=~B.headless(), ...
                OnDone=@(r) B.uiRun(@() B.onDownsampleDone(r)));
            B.DownsampleWindow = dlg;
        end

        function setVariables(B, keys, opts)
            %setVariables  Set or remove datasets' variables from a script: B.setVariables(KEYS, Name=, Value=, ...).
            %   KEYS are keys, names or indices of Datasets. Name= and
            %   Value= set one variable on each (a number or text), with
            %   Label=, Units= and Description= for a new one or to change
            %   them; Remove= takes variables off each (applied first). As
            %   writeManifestVariables does it: every change is logged in
            %   the manifest's variable_history, and a request that changes
            %   nothing writes nothing. Every dataset's new set is checked
            %   first, and nothing is written unless all are valid
            %   (DatasetVariables:BadName, :BadValue, ...). The table and
            %   the sources already loaded follow; OnChange gets
            %   "variables". A dataset whose manifest cannot be written is
            %   named in the error EphysDatasetBrowser:VariablesNotWritten,
            %   after the others are written.
            %   Example
            %     B.setVariables("subjA_260101_120000", Name="probeDepth", Value=1200, ...
            %         Label="Probe Depth", Units="µm");
            arguments
                B
                keys
                opts.Name string = strings(0, 1)
                opts.Value = []
                opts.Label string = strings(0, 1)
                opts.Units string = strings(0, 1)
                opts.Description string = strings(0, 1)
                opts.Remove string = strings(0, 1)
            end
            if isempty(opts.Name) && isempty(opts.Remove)
                error('EphysDatasetBrowser:BadValue', 'Give a variable to set (Name= and Value=) or to remove (Remove=).');
            end
            if ~isempty(opts.Name) && (~isscalar(opts.Name) || isempty(opts.Value))
                error('EphysDatasetBrowser:BadValue', 'Name= is one variable''s name, and Value= its value.');
            end
            B.needRunner();
            keys = unique(B.keysOf(keys), 'stable');
            sets = cell(numel(keys), 1);
            was = cell(numel(keys), 1);
            for j = 1:numel(keys)
                s = B.manifestVariables(keys(j));   % as they are now, not at the scan
                was{j} = s;
                for n = reshape(opts.Remove, 1, [])
                    if isfield(s, n); s = rmfield(s, n); end
                end
                if ~isempty(opts.Name)
                    n = opts.Name;
                    [ok, why] = DatasetVariables.checkName(n, setdiff(DatasetVariables.names(s), n));
                    if ~ok; error('DatasetVariables:BadName', '%s', why); end
                    lab = DatasetVariables.suggestLabel(n); uni = ""; des = "";
                    if isfield(s, n); lab = s.(n).label; uni = s.(n).units; des = s.(n).description; end
                    if ~isempty(opts.Label); lab = opts.Label; end
                    if ~isempty(opts.Units); uni = opts.Units; end
                    if ~isempty(opts.Description); des = opts.Description; end
                    s.(n) = DatasetVariables.entry(lab, opts.Value, Units=uni, Description=des);
                end
                sets{j} = s;
            end
            [failed, added] = B.writeVariables(keys, sets, was, repmat({strings(0, 2)}, numel(keys), 1));
            if ~isempty(failed)
                B.setStatus("Variables not written: " + strjoin(failed, "; "), true);
                error('EphysDatasetBrowser:VariablesNotWritten', 'Variables not written: %s', strjoin(failed, "; "));
            end
            [~, loc] = ismember(keys, B.Datasets.key);
            B.setStatus(VariableDialog.describe(added, reshape(B.Datasets.name(loc), 1, [])));
        end

        function w = showDetails(B)
            %showDetails  The Details window: runDetails in a table, errors and skips in red (Details..., the table's right-click menu).
            %   With nothing run yet the status line says so and no window
            %   opens (W is empty). One window at a time: a second call
            %   refreshes it. It stays hidden while the browser is (the tests).
            w = [];
            if isempty(B.LastRun)
                B.setStatus("Nothing has been computed or loaded yet: no details.");
                return
            end
            T = B.runDetails();
            if ~isempty(B.DetailsWindow) && isvalid(B.DetailsWindow)
                w = B.DetailsWindow;
                tbl = findobj(w, 'Tag', 'detailsTable');
                tbl.Data = T;
                EphysDatasetBrowser.styleDetails(tbl, T);
                if ~B.headless(); figure(w); end
                return
            end
            pos = [120 120 980 460];
            if B.uiOk(); pos(1:2) = B.Fig.Position(1:2) + [60 80]; end
            w = uifigure("Name", "Dataset browser: details of the last run", "Position", pos, "Tag", "EphysDatasetBrowserDetails", ...
                "Visible", ~B.headless());
            g = uigridlayout(w, [3 1], "RowHeight", {'fit', '1x', 34}, "Padding", [10 10 10 10], "RowSpacing", 8);
            uilabel(g, "Text", "A row per dataset and kind of data the last run covered. Errors and skipped datasets come first; " + ...
                "Reason is the whole message. Skipped: the dataset has nothing to give these settings (fix it in the pipeline, " + ...
                "or untick it). Error: something failed (the MATLAB warning DatasetRuns:DatasetFailed has the same text).", ...
                "WordWrap", "on");
            tbl = uitable(g, "Data", T, "RowName", {}, "ColumnSortable", true, "Tag", "detailsTable", ...
                "ColumnWidth", {160, 70, 70, 'auto', 70});
            EphysDatasetBrowser.styleDetails(tbl, T);
            b = uibutton(g, "Text", "Close", "Icon", buttonIcon("close"), "ButtonPushedFcn", @(~, ~) delete(w));
            styleButton(b);
            B.DetailsWindow = w;
        end

        function showProbe(B)
            %showProbe  The Channels tab shown, the probe of one dataset drawn (the clicked row's, else the first ticked).
            if ~B.uiOk(); return; end
            B.Ctl.SettingsTabs.SelectedTab = B.Ctl.ProbeTab;
            B.refreshProbe();
        end

        function pickProbe(B, kind, value)
            %pickProbe  A click on the probe: KIND "site" toggles recording channel VALUE, "shank" shank VALUE; applied.
            if ~B.uiOk(); return; end
            B.Ctl.Probe.click(kind, value);
        end

        function showRasters(B, row)
            %showRasters  The Trial rasters window (TrialRaster): row ROW of Result trial by trial.
            %   A unit's raster or a channel's epochs, from Result.epochs
            %   (Keep single trials), over the row's trace per group. ROW (an
            %   index into Result.rows) defaults to the row shown, else 1.
            %   The window follows each new result until it is closed; it
            %   closes with the browser. A second call raises it.
            if isempty(B.Result)
                error('EphysDatasetBrowser:NoResult', 'No result yet: press Compute.');
            end
            if ~isfield(B.Result, 'epochs') || isempty(B.Result.epochs)
                error('epochMatrixRaster:NoEpochs', ['The result keeps no epochs: tick "Keep single trials, not just averages" ' ...
                    'above Compute and press Compute.']);
            end
            w = B.RasterWindow;
            if isempty(w) || ~isvalid(w) || ~w.isOpen()
                owner = [];
                if B.uiOk(); owner = B.Fig; end
                w = TrialRaster(Owner=owner, Visible=~B.headless());
                B.RasterWindow = w;
            elseif ~B.headless()
                figure(w.Fig);
            end
            if nargin < 2
                w.update(B.Result);
            else
                w.update(B.Result, row);
            end
        end

        function X = raster(B, row, opts)
            %raster  Row ROW of Result trial by trial (epochMatrixRaster): its epochs, spikes or traces.
            %   Order "group" (default) or "time". Needs a result computed
            %   with Keep single trials (epochMatrixRaster:NoEpochs otherwise).
            arguments
                B
                row (1,1) double
                opts.Order (1,1) string = "group"
            end
            if isempty(B.Result)
                error('EphysDatasetBrowser:NoResult', 'No result yet: press Compute.');
            end
            X = epochMatrixRaster(B.Result, row, Order=opts.Order);
        end

        function src = source(B, key)
            %source  The analysis source of dataset KEY (a key, name or index), loaded once by the runner.
            B.needRunner();
            src = B.Runner.source(key);
        end

        % --- compute ---------------------------------------------------------------------------
        function [R, Rs] = compute(B, opts)
            %compute  epochMatrix over the ticked datasets with Settings, once per kind of data; the parts kept in Runs.
            %   R is the first kind's result (Result), Rs every kind's by
            %   kind (Results). A kind no dataset gives rows for raises
            %   epochMatrix:NoData (its kind named) and leaves Results as it
            %   was. RunScript=true then runs Script (runScript) when one is
            %   picked; the Compute button passes ScriptAfterCompute.
            arguments
                B
                opts.Recompute (1,1) logical = false
                opts.RunScript (1,1) logical = false
            end
            B.needRunner();
            keys = B.tickedKeys();
            if isempty(keys)
                error('EphysDatasetBrowser:NoneTicked', 'Tick at least one dataset to compute.');
            end
            kinds = B.SettingsS.data;
            n = numel(kinds);
            t0 = datetime('now');
            stamps = B.Datasets(ismember(B.Datasets.key, keys), {'key', 'stamp'});   % the outputs this result is computed from (stampOf's)
            own = B.beginOwnRun(); %#ok<NASGU> cleared on return
            B.progressStart("Computing " + strjoin(kinds, ", "));
            stopper = onCleanup(@() B.endRun("Compute stopped."));
            B.LastRun = table();
            Rs = struct();
            for k = 1:n
                kind = kinds(k);
                tag = @(m) m;
                if n > 1; tag = @(m) kind + ": " + m; end
                try
                    R = epochMatrix(B.Runner, epochMatrixSettings(B.SettingsS, Kind=kind), Datasets=keys, Info=B.info(keys), ...
                        Runs=B.Runs, Recompute=opts.Recompute || ~B.CacheS.Results, ...
                        ProgressFcn=@(f, m) B.progress((k - 1 + f) / n, tag(m)), ...
                        CheckFcn=@() B.checkCancel(), LogFcn=@(m) B.say(tag(m)), StampFcn=@(key) B.stampOf(key), ...
                        Workers=B.WorkersN, ReleaseFcn=B.releaseFcn("Compute"), LocalFcn=B.localFcn("Compute"));
                catch ME
                    if ME.identifier == "epochMatrix:Canceled"
                        B.endRun("Canceled: " + string(ME.message));
                    end
                    B.noteRun(kind, B.Runs.Last);   % what each dataset did before it stopped (Details...)
                    B.recordFailures(kind, keys, B.Runs.Last);
                    B.afterRun(t0);
                    if n > 1 && ~isempty(ME.identifier) && ME.identifier ~= "epochMatrix:Canceled"
                        E = MException(ME.identifier, '%s: %s', kind, ME.message);
                        throw(E.addCause(ME));
                    end
                    rethrow(ME);
                end
                R.name = B.nameOf(R);
                Rs.(kind) = R;
                B.noteRun(kind, R.datasets);
                B.recordFailures(kind, keys, R.datasets);
            end
            R = Rs.(kinds(1));
            B.setResults(Rs, stamps);
            B.progressFinish(B.summaryText());
            clear stopper
            B.afterRun(t0);
            B.reportNotComputed();   % the datasets that gave nothing, named in the status line (Details... lists them)
            B.changed("result");
            if opts.RunScript && B.ScriptS ~= ""; B.runScript(); end
        end

        function [D, T] = loadSessions(B, opts)
            %loadSessions  The ticked datasets on their own clock, not cut into epochs (sessionData), in B.Sessions.
            %   Each ticked dataset's spike trains (Data units or detected:
            %   the units Compute uses) or whole signal (Data LFP, MUA,
            %   SPIKE or AUX: the channels the Channels tab keeps), every
            %   trial and every digital line; nothing is computed. D is a
            %   struct column, one per dataset loaded and kind of Data
            %   (sessionData's fields; D.data the kind; dataset by dataset,
            %   the kinds in Data's order), also kept in B.Sessions; T the
            %   status of each ticked dataset (DatasetRuns.run's T: a
            %   dataset without any of the kinds is "skipped"; one without
            %   some has no entry for them). No result is kept or written to
            %   the result file; the data come from memory when held there
            %   (LoadedData), else from disk, and are kept for the next run
            %   only with Caching.RawData. Signals are
            %   whole (GBs per dataset). RunScript=true then runs Script
            %   (runScript); the Load sessions button passes
            %   ScriptAfterCompute. TrialsOnly=true reads no spikes or
            %   signal: only the trials and digital lines (the Load trials
            %   only button). A dataset whose behavior file names no
            %   subject gets the table's Subject (from the name pattern).
            arguments
                B
                opts.RunScript (1,1) logical = false
                opts.TrialsOnly (1,1) logical = false
            end
            B.needRunner();
            keys = B.tickedKeys();
            if isempty(keys)
                error('EphysDatasetBrowser:NoneTicked', 'Tick at least one dataset to load.');
            end
            S = B.SettingsS;
            kinds = S.data;
            if opts.TrialsOnly; kinds = "trials"; end
            what = strjoin(kinds, ", ");
            t0 = datetime('now');
            own = B.beginOwnRun(); %#ok<NASGU> cleared on return
            B.progressStart("Loading " + what + " sessions");
            stopper = onCleanup(@() B.endRun("Loading stopped."));
            B.LastRun = table();
            skipIds = ["selectUnits:NoUnits" "selectUnits:NoDetected" "selectUnits:NoneLeft" ...
                "selectChannels:NoSignal" "epochMatrix:NoChannels"];
            try
                [values, T] = B.Runs.run(B.Runner, keys, @(src) sessionData(src, S, TrialsOnly=opts.TrialsOnly), ...
                    Id="sessionData/" + strjoin(kinds, "+"), ...
                    Info=B.info(keys), ProgressFcn=@(f, m) B.progress(f, m), CheckFcn=@() B.checkCancel(), ...
                    LogFcn=@(m) B.say(m), SkipIds=skipIds, Workers=B.WorkersN, ...
                    ReleaseFcn=B.releaseFcn("RawData"), LocalFcn=B.localFcn("RawData"));
            catch ME
                if ME.identifier == "DatasetRuns:Canceled"
                    B.endRun("Canceled: " + string(ME.message));
                end
                rethrow(ME);
            end
            done = T.status == "done";
            D = vertcat(values{done});
            if ~isempty(D)   % no subject in the behavior file: the table's, from the name pattern
                [~, loc] = ismember([D.key], B.Datasets.key);
                for j = reshape(find([D.subject] == "" & loc > 0), 1, [])
                    D(j).subject = B.Datasets.subject(loc(j));
                end
            end
            B.Sessions = D;
            if numel(kinds) > 1   % how many of each kind: a dataset may lack some
                got = strings(0, 1);
                if ~isempty(D); got = [D.data]; end
                what = strjoin(kinds + " " + arrayfun(@(k) nnz(got == k), kinds), ", ");
            end
            n = @(s) nnz(T.status == s);
            B.progressFinish(sprintf("%d session(s) loaded in B.Sessions (%s), %d skipped, %d failed", ...
                n("done"), what, n("skipped"), n("error")));
            clear stopper
            B.noteRun(strjoin(kinds, "+"), T);
            B.setStatus(sprintf("Loaded %d session(s) in %s: B.Sessions.", n("done"), ...
                ProgressClock.durationText(seconds(datetime('now') - t0))));
            B.reportNotComputed();
            B.applyEnable();
            B.refreshCacheMenu();
            B.changed("sessions");
            if opts.RunScript && B.ScriptS ~= ""; B.runScript(); end
        end

        function [values, T] = forEach(B, fn, opts)
            %forEach  FN(SRC) or FN(SRC, INFO) over datasets, each value kept in Runs (DatasetRuns.run).
            %   Name (default "forEach/" + func2str(FN)) names the cache, Id
            %   the identity of what FN computes (default: FN's text and what
            %   it captured; edits to code FN calls need Recompute=true),
            %   Datasets the keys (default: the ticked ones), SkipIds the error
            %   ids that mean "nothing to compute", Workers the process
            %   workers (default B.Workers; FN and what it captures are
            %   copied to them, a handle as a copy). A Cancel raises
            %   DatasetRuns:Canceled; the values finished stay in Runs.
            arguments
                B
                fn (1,1) function_handle
                opts.Name (1,1) string = "forEach/" + string(func2str(fn))
                opts.Id = []
                opts.Datasets = []
                opts.Recompute (1,1) logical = false
                opts.SkipIds (1,:) string = string.empty(1, 0)
                opts.Workers (1,1) double {mustBeInteger, mustBeNonnegative} = B.Workers
            end
            B.needRunner();
            if isempty(opts.Datasets)
                keys = B.tickedKeys();
            else
                keys = B.keysOf(opts.Datasets);
            end
            id = opts.Id;
            if isempty(id); id = DatasetRuns.defaultId(fn); end
            t0 = datetime('now');
            own = B.beginOwnRun(); %#ok<NASGU> cleared on return
            B.progressStart(opts.Name);
            stopper = onCleanup(@() B.endRun(opts.Name + " stopped."));
            B.LastRun = table();
            try
                [values, T] = B.Runs.run(B.Runner, keys, fn, Name=opts.Name, Id=id, Info=B.info(keys), ...
                    Recompute=opts.Recompute || ~B.CacheS.Results, ProgressFcn=@(f, m) B.progress(f, m), CheckFcn=@() B.checkCancel(), ...
                    SkipIds=opts.SkipIds, StampFcn=@(key) B.stampOf(key), Workers=opts.Workers, ...
                    ReleaseFcn=B.releaseFcn("Scripts"));   % FN's own work may need the workers: only Compute and Raw Data stay here
            catch ME
                if ME.identifier == "DatasetRuns:Canceled"
                    B.endRun("Canceled: " + string(ME.message));
                end
                B.afterRun(t0);
                rethrow(ME);
            end
            n = @(s) nnz(T.status == s);
            B.progressFinish(sprintf("%d computed, %d reused, %d skipped, %d failed", ...
                n("done"), n("cached"), n("skipped"), n("error")));
            clear stopper
            B.noteRun(opts.Name, T);
            B.afterRun(t0);
            B.reportNotComputed();
        end

        function forget(B, varargin)
            %forget  Drop kept parts: forget(B), forget(B, NAME) or forget(B, NAME, KEYS) (DatasetRuns.forget).
            B.Runs.forget(varargin{:});
            B.refreshTable();
        end

        function forgetTicked(B)
            %forgetTicked  Drop the ticked datasets' parts for the current Data, every kind of it (the table's context menu).
            %   With nothing ticked nothing is dropped.
            if isempty(B.SelectedKeys)
                B.setStatus("Nothing is ticked: no cached parts were forgotten.");
                return
            end
            for name = B.PartNames
                B.Runs.forget(name, B.SelectedKeys);
            end
            B.refreshTable();
            B.setStatus(sprintf("Forgot the %s parts of %d ticked dataset(s).", strjoin(B.SettingsS.data, ", "), numel(B.SelectedKeys)));
        end

        % --- post-processing scripts -------------------------------------------------------------
        function runScript(B, file)
            %runScript  Run a post-processing script (default Script) in the base workspace, with this browser there as B.
            %   The script runs as RUN runs it, in the base workspace, after
            %   B (this browser) is put there; the variables it makes stay
            %   there. Its error is raised again as EphysDatasetBrowser:ScriptFailed
            %   with the script's name and line (a Cancel's as it is).
            if nargin < 2; file = B.ScriptS; end
            file = string(file);
            if file == ""
                error('EphysDatasetBrowser:NoScript', 'No post-processing script picked: add one with + (or B.addScript(FILE)).');
            end
            if ~isfile(file); error('EphysDatasetBrowser:NoScript', 'The script %s is not found.', file); end
            name = scriptName(file);
            B.setStatus("Running " + name + " ...");
            if B.uiOk(); drawnow limitrate; end
            assignin('base', 'B', B);
            t = tic;
            try
                evalin('base', "run('" + strrep(file, "'", "''") + "')");
            catch ME
                if endsWith(string(ME.identifier), ":Canceled"); rethrow(ME); end
                where = "";
                st = ME.stack(strcmpi(string({ME.stack.file}), file));
                if ~isempty(st); where = sprintf(" at line %d", st(1).line); end
                E = MException('EphysDatasetBrowser:ScriptFailed', '%s failed%s: %s', name, where, ME.message);
                throw(E.addCause(ME));
            end
            B.setStatus(sprintf("%s ran in %s; its variables are in the base workspace.", name, ...
                ProgressClock.durationText(toc(t))));
            B.changed("script");
        end

        function addScript(B, file)
            %addScript  List a post-processing script (a .m file) and pick it; no FILE: a file dialog (the + button).
            if nargin < 2 || string(file) == ""
                file = B.pickScript();
                if file == ""; return; end
            end
            file = fullPath(file);
            if ~isfile(file) || ~endsWith(lower(file), ".m")
                error('EphysDatasetBrowser:NoScript', 'Not a MATLAB script: %s', file);
            end
            k = find(lower(B.Scripts) == lower(file), 1);
            if isempty(k); B.Scripts(end+1, 1) = file; else; file = B.Scripts(k); end
            B.ScriptS = file;
            B.ScriptFolder = string(fileparts(file));
            B.refreshScripts();
            B.setStatus("Post-processing script: " + scriptName(file) + ".");
        end

        function removeScript(B, file)
            %removeScript  Take a script (default Script) off the list; the file stays. The next one listed is picked.
            if nargin < 2; file = B.ScriptS; end
            k = find(lower(B.Scripts) == lower(fullPath(file)), 1);
            if isempty(k); return; end
            if EphysDatasetBrowser.isBundledScript(B.Scripts(k))
                error('EphysDatasetBrowser:BundledScript', ...
                    '%s comes with the browser (analysis\\browser_scripts) and stays on the list.', scriptName(B.Scripts(k)));
            end
            gone = B.Scripts(k);
            B.Scripts(k) = [];
            if lower(B.ScriptS) == lower(gone)
                if isempty(B.Scripts); B.ScriptS = ""; else; B.ScriptS = B.Scripts(min(k, end)); end
            end
            B.refreshScripts();
            B.setStatus(scriptName(gone) + " is off the list (the file stays).");
        end

        function editScript(B, file)
            %editScript  Open a script (default Script) in the MATLAB editor.
            if nargin < 2; file = B.ScriptS; end
            if string(file) == ""; error('EphysDatasetBrowser:NoScript', 'No post-processing script picked.'); end
            edit(char(file));
        end

        % --- settings files and the result file -------------------------------------------------
        function loadSettings(B, file)
            %loadSettings  Settings from a .json settings file (epochMatrixSettings(FILE)); no FILE: a file dialog.
            if nargin < 2 || string(file) == ""
                file = B.pickFile("get");
                if file == ""; return; end
            end
            file = string(file);
            S = epochMatrixSettings(file);
            B.Definitions = fileDefinitions(file);   % the file's (none without them), before the settings so the drop-down follows them
            B.DefinitionName = "";
            B.DefinitionTyped = false;
            B.Settings = S;
            B.tookFile(file);
            B.changed("definitions");
            B.setStatus("Settings loaded from " + file + ".");
        end

        function saveSettings(B, file)
            %saveSettings  Write Settings and Definitions to a .json settings file; no FILE: SettingsFile, else a file dialog.
            %   The file is epochMatrixSettings' (it reads the settings and
            %   leaves "definitions" alone), with Definitions beside the settings.
            if nargin < 2 || string(file) == ""
                file = B.SettingsFile;
                if file == ""; B.saveSettingsAs(); return; end
            end
            file = string(file);
            writeJsonFile(file, struct('schema', "epoch-matrix-settings", 'version', 1, 'settings', B.SettingsS, ...
                'definitions', {num2cell(B.Definitions)}), NonFinite="string");
            B.tookFile(file);
            B.setStatus("Settings saved to " + file + ".");
        end

        function saveSettingsAs(B)
            %saveSettingsAs  Write Settings to a .json settings file picked in a file dialog.
            file = B.pickFile("put");
            if file == ""; return; end
            B.saveSettings(file);
        end

        function txt = exportScript(B, file)
            %exportScript  A script that computes Settings on the ticked datasets without the window; no FILE: a file dialog.
            %   The script names the project and the ticked datasets
            %   (EphysAnalysisConfig, Selection "list"), the settings that
            %   differ from the defaults (epochMatrixSettings; the trials are
            %   its selection), and calls epochMatrix: R is the result
            %   compute gives, but R.name and the kept parts (each run
            %   computes every dataset). TXT is the script's text; FILE ""
            %   (headless: always) only returns it.
            if nargin < 2
                file = "";
                if B.uiOk() && B.Fig.Visible == "on"
                    file = B.pickScriptFile();
                    if file == ""; txt = ""; return; end
                end
            end
            keys = B.tickedKeys();
            if isempty(keys)
                error('EphysDatasetBrowser:NoneTicked', 'Tick at least one dataset to export.');
            end
            lit = @EphysPipelineScript.literal;
            src = EphysAnalysisConfig.defaults("Source");
            L = strings(0, 1);
            kinds = B.SettingsS.data;
            L(end+1, 1) = "%% Dataset browser compute: " + strjoin(kinds, ", ") + " of " + numel(keys) + " dataset(s)";
            L(end+1, 1) = "% Generated " + string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')) + ...
                " by EphysDatasetBrowser.exportScript: the browser's Compute without the window.";
            L(end+1, 1) = "";
            L(end+1, 1) = "% The datasets: those ticked in the browser.";
            f = B.FilterS;
            terms = strings(1, 0);
            for t = ["Subjects" "ExcludeSubjects" "Tags" "ExcludeTags" "Search"]
                if f.(t) ~= ""; terms(end+1) = t + "=" + lit(f.(t)); end %#ok<AGROW>
            end
            if f.Tags ~= ""; terms(end+1) = "TagMode=" + lit(f.TagMode); end
            if ~isempty(terms); L(end+1, 1) = "% (The browser's filter: " + strjoin(terms, ", ") + ".)"; end
            L(end+1, 1) = "cfg = EphysAnalysisConfig();";
            L(end+1, 1) = "cfg.Source.Root = " + lit(B.Root) + ";";
            if B.OutputRoot ~= src.OutputRoot; L(end+1, 1) = "cfg.Source.OutputRoot = " + lit(B.OutputRoot) + ";"; end
            if B.NamePattern ~= src.NamePattern; L(end+1, 1) = "cfg.Source.NamePattern = " + lit(B.NamePattern) + ";"; end
            if B.Recordings ~= src.Recordings; L(end+1, 1) = "cfg.Source.Recordings = " + lit(B.Recordings) + ";"; end
            L(end+1, 1) = "cfg.Source.Selection = ""list"";";
            L(end+1, 1) = "cfg.Source.Datasets = [";
            L = [L; "    " + arrayfun(lit, keys)];
            L(end+1, 1) = "    ];";
            L(end+1, 1) = "";
            L(end+1, 1) = "% The settings that differ from the defaults (epochMatrixSettings); the trials are selection.";
            L = [L; EphysDatasetBrowser.settingsCode(B.SettingsS)];
            L(end+1, 1) = "";
            L(end+1, 1) = "% R.data(row, time, group), R.rows, R.t, R.groupLabels, R.datasets (see epochMatrix).";
            workers = "";
            if B.WorkersN > 0; workers = ", Workers=" + B.WorkersN; end
            if isscalar(kinds)
                L(end+1, 1) = "R = epochMatrix(cfg, S" + workers + ");";
            else
                L(end+1, 1) = "% One result per kind of data (epochMatrix computes one at a time), by kind: Results." + kinds(1) + ", ...";
                L(end+1, 1) = "Results = struct();";
                L(end+1, 1) = "for kind = S.data";
                L(end+1, 1) = "    Results.(kind) = epochMatrix(cfg, epochMatrixSettings(S, Kind=kind)" + workers + ");";
                L(end+1, 1) = "end";
                L(end+1, 1) = "R = Results.(S.data(1));";
            end
            txt = strjoin(L, newline) + newline;
            if file ~= ""
                EphysPipelineScript.write(file, txt);
                B.ScriptFolder = string(fileparts(file));
                B.setStatus("Wrote " + file + ".");
            end
        end

        function removeRecent(B, file)
            %removeRecent  Drop FILE (one or several) from RecentSettings (case ignored); the files stay.
            B.RecentSettings = B.RecentSettings(~ismember(lower(B.RecentSettings), lower(string(file(:)))));
            B.refreshFileMenu();
        end

        function clearRecent(B)
            %clearRecent  Empty RecentSettings; the files stay.
            B.RecentSettings = strings(0, 1);
            B.refreshFileMenu();
        end

        % --- event & trial definitions --------------------------------------------------------------
        function addDefinition(B, name)
            %addDefinition  Keep the settings' event, window and trials under NAME in Definitions (the + button).
            %   A definition of that name is replaced. No NAME (or ""): a new
            %   definition under the event and trials part of ResultName
            %   ("StimOnset_Hit"), numbered when taken.
            arguments
                B
                name (1,1) string = ""
            end
            name = strtrim(name);
            names = string([B.Definitions.name]);
            B.DefinitionTyped = false;
            if name == ""
                name = string(matlab.lang.makeUniqueStrings(definitionName(B.SettingsS), cellstr(names)));
            end
            S = B.SettingsS;
            k = find(names == name, 1);
            replaced = ~isempty(k);
            if ~replaced; k = numel(B.Definitions) + 1; end
            B.Definitions(k, 1) = struct('name', name, 'ref', S.ref, 'window', S.window, 'selection', S.selection);
            B.DefinitionName = name;
            B.refreshDefinitions();
            B.changed("definitions");
            B.setStatus(ternary(replaced, "Replaced", "Added") + " the definition """ + name + """ (event, window, trials).");
        end

        function useDefinition(B, name)
            %useDefinition  Definition NAME's event, window and trials into Settings; the other settings stay (a pick in the drop-down).
            k = B.definitionIndex(name);
            d = B.Definitions(k);
            S = B.SettingsS;
            S.ref = d.ref;
            S.window = d.window;
            S.selection = d.selection;
            B.Settings = S;   % checked: epochMatrixSettings' errors leave the settings as they were
            B.DefinitionName = d.name;
            B.DefinitionTyped = false;
            B.refreshDefinitions();
            B.setStatus("Event and trials of """ + d.name + """.");
        end

        function removeDefinition(B, name)
            %removeDefinition  Drop definition NAME (no NAME: the one shown) from Definitions; the settings stay (the − button).
            if nargin < 2; name = B.DefinitionName; end
            k = B.definitionIndex(name);
            name = B.Definitions(k).name;
            B.Definitions(k) = [];
            if B.DefinitionName == name; B.DefinitionName = ""; B.DefinitionTyped = false; end
            B.refreshDefinitions();
            B.changed("definitions");
            B.setStatus("Removed the definition """ + name + """.");
        end

        function tf = save(B, file)
            %save  Write the result file (default ResultFile): the state, Results and Runs (Runs only with Caching.SaveResults). TF: written.
            if nargin < 2; file = B.ResultFileS; end
            file = string(file);
            tf = false;
            if file == ""; return; end
            Rs = B.Results;
            if isstruct(Rs)
                for f = string(fieldnames(Rs)).'
                    if isfield(Rs.(f), 'epochs'); Rs.(f).epochs = []; end   % the kept parts hold them: restoreEpochs
                end
            end
            runs = DatasetRuns();   % SaveResults off: no part in the file
            if B.CacheS.SaveResults; runs = B.Runs; end
            payload = struct('schema', EphysDatasetBrowser.Schema, 'version', EphysDatasetBrowser.Version, ...
                'browser', B.browserState(), 'results', Rs, 'runs', runs.toStruct());
            [folder, name] = fileparts(file);
            tmp = fullfile(folder, "." + name + "_saving.mat");
            try
                if folder ~= "" && ~isfolder(folder); mkdir(folder); end
                save(tmp, '-struct', 'payload', '-v7.3');
                [ok, msg] = movefile(tmp, file, 'f');
                if ~ok; error('EphysDatasetBrowser:NotSaved', '%s', msg); end
            catch ME
                if isfile(tmp); try delete(tmp); catch; end; end
                if ~B.NotSavedWarned
                    warning('EphysDatasetBrowser:NotSaved', 'Cannot write %s (%s): the results stay in memory only.', ...
                        file, ME.message);
                    B.NotSavedWarned = true;
                end
                B.setStatus("Not saved: " + string(ME.message), true);
                return
            end
            tf = true;
            if file == B.ResultFileS; B.SavedSig = B.stateSig(); end
        end

        function restore(B, file)
            %restore  Take the ticks, filter, settings, results and Runs from a result file (default ResultFile).
            %   A file that cannot be read, or a part of it that does not
            %   check, warns (EphysDatasetBrowser:BadResultFile) and leaves that
            %   part at its default.
            if nargin < 2; file = B.ResultFileS; end
            B.closeSequenceDialog();
            B.restoreFile(string(file), true);
            B.refreshAll();
            if ~isempty(B.Result); B.changed("result"); end
        end

        % --- the progress strip ------------------------------------------------------------------
        function progressStart(B, title, opts)
            %progressStart  Start a run on the strip: clock reset, Cancel on, Busy, the other controls off.
            arguments
                B
                title (1,1) string = ""
                opts.Total = []
            end
            B.RunTitle = title;
            B.RunTotal = opts.Total;
            B.RunFraction = 0;
            B.CancelRequested = false;
            B.Busy = true;
            B.Clock = ProgressClock();
            B.RunStart = tic;
            B.LastPrint = -Inf;
            if B.uiOk() && ~B.Splash.isOpen()   % behind the splash it shows the progress
                B.setBar(0);
                B.Ctl.ProgMsg.Text = title;
                B.Ctl.ProgTime.Text = "";
                B.setBusyUI(true);
                drawnow limitrate
            end
        end

        function progress(B, fraction, message)
            %progress  Show FRACTION (0..1) done and MESSAGE; Cancel clicks are taken here (drawnow limitrate).
            if nargin < 3; message = ""; end
            f = double(fraction);
            if ~isfinite(f); f = B.RunFraction; end
            f = min(max(f, 0), 1);
            B.RunFraction = f;
            if isempty(B.Clock); B.Clock = ProgressClock(); B.RunStart = tic; end
            el = toc(B.RunStart);
            timeText = B.Clock.message(ProgressClock.elapsedText(el), f);
            message = string(message);
            behind = B.Splash.isOpen();
            if behind
                B.Splash.progress(f, message + " (" + timeText + ")");
            elseif B.uiOk()
                B.setBar(f);
                B.Ctl.ProgMsg.Text = message;
                B.Ctl.ProgTime.Text = timeText;
                drawnow limitrate
            end
            if ~behind && B.headless() && el - B.LastPrint >= 2
                B.LastPrint = el;
                fprintf('%s: %s (%d%%, %s)\n', B.RunTitle, message, round(100 * f), timeText);
            end
            if ~isempty(B.ProgressHook); B.ProgressHook(B, f, message); end
        end

        function progressStep(B, i, message)
            %progressStep  Step I of Total: fraction I/Total, MESSAGE prefixed "I/Total" (without Total: "I").
            if nargin < 3; message = ""; end
            if isempty(B.RunTotal)
                B.progress(B.RunFraction, sprintf("%d %s", i, message));
            else
                B.progress(i / B.RunTotal, sprintf("%d/%d %s", i, B.RunTotal, message));
            end
        end

        function checkCancel(B)
            %checkCancel  Throw EphysDatasetBrowser:Canceled once Cancel was pressed.
            %   A script's run on the strip is ended first ("Canceled", the
            %   bar as it was, Busy off, the controls on); the browser's own
            %   scan, compute and forEach end theirs as they unwind.
            if B.uiOk() && ~B.Splash.isOpen(); drawnow limitrate; end
            if B.CancelRequested
                if B.Busy && ~B.OwnRun; B.finishRun("Canceled", false); end
                error('EphysDatasetBrowser:Canceled', 'Canceled.');
            end
        end

        function progressFinish(B, message)
            %progressFinish  End the run: the bar full, "done in ...", Cancel off, Busy false.
            if nargin < 2; message = "Done"; end
            B.finishRun(string(message), true);
        end

        function noteInManifest(B, keys, tool, details, varargin)
            %noteInManifest  Record in the manifest of each dataset in KEYS that a script processed it (addToManifest).
            %   B.noteInManifest(KEYS, TOOL, DETAILS) adds the field
            %   browser_<tool> (TOOL lower-cased: "neuroglm" gives
            %   browser_neuroglm) to the "custom" block of each dataset's
            %   <Name>_manifest.json: the time ("processed"), then the
            %   fields of the scalar struct DETAILS (the settings used).
            %   B.noteInManifest(KEYS, TOOL, DETAILS, Name=Value, ...) adds
            %   the pairs to them (the file written); a pair wins over a
            %   field of DETAILS with its name. A second run replaces the
            %   field. A dataset whose manifest cannot be written warns
            %   (EphysDatasetBrowser:noteInManifest) and the rest go on.
            %   The manifest counts in a dataset's cache stamp, so Compute
            %   works the noted datasets out again.
            arguments
                B
                keys (1,:) string
                tool (1,1) string
                details (1,1) struct = struct()
            end
            arguments (Repeating)
                varargin
            end
            if mod(numel(varargin), 2) ~= 0
                error('EphysDatasetBrowser:BadValue', 'noteInManifest takes the details struct, then Name=Value pairs.');
            end
            B.needRunner();
            field = "browser_" + lower(tool);
            rec = struct('processed', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
            for name = string(fieldnames(details)).'
                rec.(name) = details.(name);
            end
            for k = 1:2:numel(varargin)
                rec.(varargin{k}) = varargin{k + 1};
            end
            for key = unique(keys, 'stable')
                try
                    i = B.Runner.index(key);
                    if i == 0
                        error('EphysDatasetBrowser:NoDataset', 'No dataset "%s".', key);
                    end
                    out = B.Runner.Outputs(i);
                    target = out.ManifestFile;
                    if target == "" && ~isempty(out.Dataset); target = out.Dataset; end
                    addToManifest(target, field, rec);
                catch ME
                    warning('EphysDatasetBrowser:noteInManifest', 'Could not note %s in the manifest of %s: %s', ...
                        tool, key, ME.message);
                end
            end
        end

        function cancel(B)
            %cancel  Ask the running scan, compute, forEach or script loop to stop (the Cancel button).
            %   Pressed again while a script's run is still open (the script
            %   stopped on an error, or never calls checkCancel), it ends
            %   that run ("Canceled") and turns the controls back on. The
            %   browser's own scan, compute and forEach are left to stop at
            %   their next check.
            if B.CancelRequested && B.Busy && ~B.OwnRun
                B.finishRun("Canceled", false);
                return
            end
            B.CancelRequested = true;
            if B.uiOk() && B.Busy
                B.Ctl.ProgMsg.Text = "Canceling ...";
            end
        end

        % --- the window ----------------------------------------------------------------------------
        function wait(B, opts)
            %wait  Block until a Compute from the window finishes, done() is called or the window closes (returns at once when hidden or closed).
            arguments
                B
                opts.Timeout (1,1) double {mustBePositive} = Inf
            end
            if ~B.uiOk() || B.Fig.Visible ~= "on"; return; end
            B.DoneFlag = false;
            if isfinite(opts.Timeout)
                uiwait(B.Fig, opts.Timeout);
            else
                uiwait(B.Fig);
            end
        end

        function done(B)
            %done  Let wait return (a Compute from the window calls it): the state is saved (when it changed) and wait returns; the window stays.
            B.DoneFlag = true;
            B.saveIfChanged();
            B.changed("done");
            if B.uiOk(); uiresume(B.Fig); end
        end

        function close(B)
            %close  Close the window (its preferences and, when changed, the result file are saved; the loaded data freed); B stays.
            B.savePrefs();
            B.saveIfChanged();
            B.LoadedData.clear();   % the memory goes back; a later run reads from disk
            B.closeWindows();
            if B.uiOk(); delete(B.Fig); end
            B.changed("closed");
        end

        function L = aboutText(B)
            %aboutText  What the About item shows besides the code's version: its git describe, the last commits of the files behind the browser, the file versions, what is loaded (a string column).
            v = ephysVersion();
            L = "Describe: " + ternary(v.Describe == "", "unknown", v.Describe);
            for f = ["analysis/EphysDatasetBrowser.m" "analysis/epochMatrix.m" "analysis/DatasetRuns.m"]
                L(end+1) = "Last commit of " + f + ": " + EphysDatasetBrowser.lastCommit(v.Folder, f); %#ok<AGROW>
            end
            L = [L(:); "Result file: " + EphysDatasetBrowser.Schema + " v" + EphysDatasetBrowser.Version; ...
                "Cache (DatasetRuns): v" + DatasetRuns.Version; ...
                "Loaded data in memory: " + B.LoadedData.summary() + " (limit " + DatasetCache.sizeText(B.LoadedData.LimitMB) + ")"; ...
                "Root: " + ternary(B.Root == "", "(none)", B.Root); ...
                "Datasets found: " + height(B.Datasets); ...
                "Settings file: " + ternary(B.SettingsFile == "", "(none)", B.SettingsFile)];
        end
    end

    methods (Access = protected)
        function groups = getPropertyGroups(B)
            %getPropertyGroups  What typing B lists: the results and what made them; with Advanced, every property.
            if ~isscalar(B)
                groups = getPropertyGroups@matlab.mixin.CustomDisplay(B);
                return
            end
            groups = matlab.mixin.util.PropertyGroup(EphysDatasetBrowser.ScriptProps);
            if B.Advanced
                groups(1).Title = "Results and their settings";
                groups(2) = matlab.mixin.util.PropertyGroup(["OutputRoot" "NamePattern" "Recordings" "Runner" ...
                    "Shown" "ResultFile" "SettingsFile" "RecentSettings"], "Project and files");
                groups(3) = matlab.mixin.util.PropertyGroup(["Runs" "LoadedData" "Caching" "Workers" ...
                    "Busy" "CancelRequested"], "Background work");
                groups(4) = matlab.mixin.util.PropertyGroup(["Fig" "Ctl" "Sort" "OnTop" "Scripts" "Script" ...
                    "ScriptAfterCompute" "Definitions" "OnChange" "Advanced"], "Window");
                groups(5) = matlab.mixin.util.PropertyGroup(["EarlierSettings" "LimitChoicesGB" "PrefGroup" ...
                    "LegacyPrefGroup" "WikiURL" "Schema" "Version"], "Constants");
            end
        end

        function footer = getFooter(B)
            %getFooter  Says how to list every property (Advanced).
            footer = '';
            if isscalar(B) && isvalid(B) && ~B.Advanced
                footer = sprintf('  The window, files and background work: B.Advanced = true\n');
            end
        end
    end

    methods (Static)
        function B = open(root, varargin)
            %open  The browser whose window is open on ROOT, else EphysDatasetBrowser(ROOT, ...).
            %   An open window's browser is returned as it is (its ticks,
            %   settings and result); the options are only for a new one.
            %   ROOT "" takes any open window. Hidden browsers
            %   (Visible=false) are never returned. A script that calls it
            %   on every run keeps one window, even after a clear:
            %
            %     B = EphysDatasetBrowser.open(root, NamePattern=namePattern);
            %     if isempty(B.Result), B.wait(); end
            %     R = B.Result;
            if nargin < 1; root = ""; end
            root = strtrim(string(root));
            figs = findall(groot, "Type", "figure", "Tag", "EphysDatasetBrowser", "Visible", "on");
            for f = reshape(figs, 1, [])
                b = getappdata(f, "EphysDatasetBrowser");
                if isa(b, "EphysDatasetBrowser") && isvalid(b) && (root == "" || EphysDatasetBrowser.sameRoot(b.Root, root))
                    B = b;
                    return
                end
            end
            B = EphysDatasetBrowser(root, varargin{:});
        end

        function r = reasonText(status, message, name)
            %reasonText  A short reason for a dataset that gave nothing: "no sorted units" (skipped), "error: ..." (failed), "no rows".
            %   The message is cut to what a table cell holds: the leading
            %   dataset name and "has" go ("recA has no sorted units (no
            %   sorting folder)." gives "no sorted units"), the first line
            %   only, at most 60 characters.
            status = string(status);
            if status == "done"; r = "no rows"; return; end
            m = strtrim(string(message));
            m = strtrim(extractBefore(m + newline, newline));
            if status == "skipped"
                m = regexprep(m, "^" + regexptranslate('escape', char(name)) + "\s+", "");
                m = regexprep(m, "^(has|have)\s+", "");
                m = regexprep(m, "\s*\(.*$", "");
            end
            m = regexprep(m, "\.$", "");
            if strlength(m) > 60; m = extractBefore(m, 58) + "..."; end
            if status == "error"
                r = "error: " + m;
                if m == ""; r = "error"; end
            else
                r = m;
                if r == ""; r = "skipped"; end
            end
        end
    end

    methods (Access = private)
        % --- building ------------------------------------------------------------------------------
        function build(B, prefs)
            f = uifigure("Name", "Dataset browser", "Position", [60 60 1380 860], "Visible", "off", ...
                "Tag", "EphysDatasetBrowser", "CloseRequestFcn", @(~, ~) B.close());
            if B.OnTopS; f.WindowStyle = "alwaysontop"; end
            setappdata(f, "EphysDatasetBrowser", B);   % EphysDatasetBrowser.open finds the browser of an open window
            if isfield(prefs, 'Position') && isnumeric(prefs.Position) && numel(prefs.Position) == 4 && all(prefs.Position(3:4) > 200)
                f.Position = double(prefs.Position(:)).';
            end
            f.WindowKeyPressFcn = @(~, evt) B.onKey(evt);
            B.Fig = f;
            c = struct();

            % --- the File menu: the settings files
            c.FileMenu = uimenu(f, "Text", "File");
            uimenu(c.FileMenu, "Text", "Load settings...", "Accelerator", "O", ...
                "Tooltip", "Settings from a .json settings file.", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.loadSettings()));
            c.RecentMenu = uimenu(c.FileMenu, "Text", "Recent settings");
            uimenu(c.FileMenu, "Text", "Save settings", "Accelerator", "S", "Separator", "on", ...
                "Tooltip", "These settings to the settings file shown above the form (none yet: a file dialog).", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.saveSettings()));
            uimenu(c.FileMenu, "Text", "Save settings as...", ...
                "Tooltip", "These settings to a .json file (every field, also those the form does not show).", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.saveSettingsAs()));
            uimenu(c.FileMenu, "Text", "Export compute script...", "Separator", "on", ...
                "Tooltip", "A script that computes these settings on the ticked datasets without the window (epochMatrix).", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.exportScript()));
            uimenu(c.FileMenu, "Text", "Open manifest viewer", "Separator", "on", ...
                "Tooltip", "The clicked row's dataset in the manifest viewer.", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.viewManifest()));
            uimenu(c.FileMenu, "Text", "Lab Database...", "Separator", "on", ...
                "Tooltip", "The lab database on this computer: set it up, test it, see what waits to be sent (Ctrl+Shift+D).", ...
                "MenuSelectedFcn", @(~, ~) LabBridge.openWindow(Parent=f));
            uimenu(c.FileMenu, "Text", "Open from database...", ...
                "Tooltip", "Find recordings in the lab database and tick them here: the root becomes the folder that holds their outputs, scanned.", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.openFromDatabase()));
            uimenu(c.FileMenu, "Text", "Close", "Separator", "on", "MenuSelectedFcn", @(~, ~) B.close());

            % --- the Cache menu: what is kept between runs (Caching)
            c.CacheMenu = uimenu(f, "Text", "Cache", "MenuSelectedFcn", @(~, ~) B.refreshCacheMenu());
            cm = c.CacheMenu;
            toggle = @(field) @(src, ~) B.uiRun(@() B.applyCaching(struct(char(field), src.Checked == "off")));
            item = @(field, text, tip, varargin) uimenu(cm, "Text", text, "Tooltip", tip, "Tag", "Cache" + field, ...
                "MenuSelectedFcn", toggle(field), varargin{:});
            c.CacheItems = struct();
            c.CacheItems.Results = item("Results", "Reuse computed results", ...
                "Compute only the datasets whose results for these settings are not kept yet. Off: every Compute computes every dataset again.");
            c.CacheItems.Earlier = item("Earlier", "Keep results of earlier settings", ...
                sprintf("Keep each dataset's results of the last %d settings, so going back (Hit, Miss, then Hit again) computes nothing.", ...
                EphysDatasetBrowser.EarlierSettings));
            c.CacheItems.SaveResults = item("SaveResults", "Save computed results in the result file", ...
                "Keep the results in the result file, so they are there after a restart. Off: a smaller file; computed again after a restart.");
            c.CacheItems.Spikes = item("Spikes", "Keep loaded spike data in memory", ...
                "Keep the spike times and units read from disk, so a new event, window, trial selection or bin reads no file.", "Separator", "on");
            c.CacheItems.Signals = item("Signals", "Keep loaded signals in memory", ...
                "Keep the LFP, MUA, SPIKE, AUX and CSD signals read from disk (large: up to GBs per dataset).");
            c.LimitMenu = uimenu(cm, "Text", "Memory for loaded data", "Tooltip", ...
                "The most memory the loaded data may take; beyond it the datasets used least recently are freed.");
            for gb = EphysDatasetBrowser.LimitChoicesGB
                uimenu(c.LimitMenu, "Text", gb + " GB", "Tag", "CacheLimit" + gb, ...
                    "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.applyCaching(struct('LimitGB', gb))));
            end
            c.CacheItems.Compute = item("Compute", "Keep data loaded by Compute", ...
                "Compute keeps the data it reads in memory for the next Compute.", "Separator", "on");
            c.CacheItems.RawData = item("RawData", "Keep data loaded by Raw Data", ...
                "Raw Data and Trials Only keep the data they read in memory (B.Sessions holds a copy of them too).");
            c.CacheItems.Scripts = item("Scripts", "Keep data loaded by scripts (forEach)", ...
                "A script's B.forEach keeps the data it reads in memory (not what workers read).");
            c.CacheItems.Here = item("Here", "Compute here while the data fit (not on workers)", ...
                "With Workers: Compute and Raw Data read the datasets here, not on the workers, until the memory is full, so the data stay for the next run.");
            c.CacheUsed = uimenu(cm, "Text", "Loaded: nothing", "Enable", "off", "Separator", "on");
            uimenu(cm, "Text", "Clear loaded data", "Tooltip", "Free the memory the loaded data take; the next run reads from disk.", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.clearLoadedData()));
            uimenu(cm, "Text", "Forget all computed results", "Tooltip", "Drop every dataset's kept results, for every setting; the next Compute computes all.", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.onForgetAll()));

            % --- the Help menu: the wiki, and which version of the code this is
            c.HelpMenu = uimenu(f, "Text", "Help");
            uimenu(c.HelpMenu, "Text", "Help for EphysDatasetBrowser", ...
                "Tooltip", "The EphysDatasetBrowser wiki page.", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.openHelp("Dataset-Browser")));
            uimenu(c.HelpMenu, "Text", "Keyboard shortcuts and right-click menus", ...
                "Tooltip", "The keys and the right-click menus of this window.", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.showShortcuts()));
            uimenu(c.HelpMenu, "Text", "Documentation home", ...
                "Tooltip", "The wiki's front page.", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.openHelp("")));
            uimenu(c.HelpMenu, "Text", "Lab Database Help", "Separator", "on", ...
                "Tooltip", "What the lab database records, when it is sent and what needs you.", ...
                "MenuSelectedFcn", @(~, ~) LabBridge.openHelp("page", Parent=f));
            uimenu(c.HelpMenu, "Text", "Help: the lamp", ...
                "Tooltip", "What the lamp at the bottom right says.", ...
                "MenuSelectedFcn", @(~, ~) LabBridge.openHelp("lamp", Parent=f));
            uimenu(c.HelpMenu, "Text", "Help: the Database window", ...
                "Tooltip", "The window File > Lab Database... opens.", ...
                "MenuSelectedFcn", @(~, ~) LabBridge.openHelp("database_window", Parent=f));
            uimenu(c.HelpMenu, "Text", "About EphysDatasetBrowser", "Separator", "on", ...
                "Tooltip", "The version and git commit of this code, the file versions it reads and writes, and what is loaded.", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.about()));

            g = uigridlayout(f, [4 1], "RowHeight", {30, '1x', 30, 22}, "Padding", [8 8 8 6], "RowSpacing", 6);

            % --- the root and the pattern
            t = uigridlayout(g, [1 7], "ColumnWidth", {'fit', '1x', 112, 'fit', 300, 100, 'fit'}, "RowHeight", {30}, "Padding", [0 0 0 0]);
            uilabel(t, "Text", "Project root");
            c.Root = uieditfield(t, "text", "Value", B.Root, "Tooltip", "The project root (or a copy of its output root); press Scan to list its datasets.");
            c.Browse = uibutton(t, "Text", "Browse...", "Icon", buttonIcon("browse"), "ButtonPushedFcn", @(~, ~) B.onBrowse());
            uilabel(t, "Text", "Pattern");
            c.Pattern = uieditfield(t, "text", "Value", B.NamePattern, "Tooltip", "The project's name pattern: the subject and date of each dataset come from its name.");
            c.Scan = uibutton(t, "Text", "Scan", "Icon", buttonIcon("scan"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onScan()), ...
                "Tooltip", "List the root's datasets: which outputs each has and its tags (no dataset is loaded).");
            c.OnTop = uicheckbox(t, "Text", "Keep on top", "Value", B.OnTopS, "ValueChangedFcn", @(src, ~) B.uiRun(@() B.setOnTopFrom(src.Value)), ...
                "Tooltip", "Keep this window above the other windows.");

            m = uigridlayout(g, [1 2], "ColumnWidth", {'1x', 530}, "RowHeight", {'1x'}, "Padding", [0 0 0 0]);   % the settings: room for a Data box per kind and Downsample...

            % --- left: the filter, the count and the table
            L = uigridlayout(m, [5 1], "RowHeight", {30, 30, 20, '1x', 20}, "Padding", [0 0 0 0], "RowSpacing", 4);
            refilter = @(~, ~) B.uiRun(@() B.onFilterControls());
            r1 = uigridlayout(L, [1 6], "ColumnWidth", {'fit', 170, 'fit', 170, 'fit', '1x'}, "RowHeight", {30}, "Padding", [0 0 0 0]);
            uilabel(r1, "Text", "Subject");
            c.Subject = uidropdown(r1, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', "ValueChangedFcn", refilter, ...
                "Tooltip", "Show these subjects: pick one, or type several separated by commas; * and ? are wildcards.");
            uilabel(r1, "Text", "not");
            c.NotSubject = uidropdown(r1, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', "ValueChangedFcn", refilter, ...
                "Tooltip", "Leave these subjects out (comma-separated; * and ? are wildcards).");
            uilabel(r1, "Text", "Search");
            c.Search = uieditfield(r1, "text", "ValueChangedFcn", refilter, ...
                "ValueChangingFcn", @(~, evt) B.uiRun(@() B.onSearchTyping(evt.Value)), ...
                "Placeholder", "words in the name, key, subject or tags", "Tooltip", "Every word must appear (case ignored).");
            r2 = uigridlayout(L, [1 8], "ColumnWidth", {'fit', 170, 80, 'fit', 170, 'fit', 'fit', '1x'}, "RowHeight", {30}, "Padding", [0 0 0 0]);
            uilabel(r2, "Text", "Tags");
            c.Tags = uidropdown(r2, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', "ValueChangedFcn", refilter, ...
                "Tooltip", "Show the datasets with these tags (any or all of them): pick one, or type several separated by commas.");
            c.TagMode = uidropdown(r2, "Items", {'any of', 'all of'}, "ItemsData", {'any', 'all'}, "Value", 'any', "ValueChangedFcn", refilter);
            uilabel(r2, "Text", "not");
            c.NotTags = uidropdown(r2, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', "ValueChangedFcn", refilter, ...
                "Tooltip", "Leave out the datasets holding any of these tags.");
            c.TickShown = uibutton(r2, "Text", "Tick shown only", "Icon", buttonIcon("checkAll"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.tickShown()), ...
                "Tooltip", "Tick the datasets shown and untick those the filter hides.");
            c.UntickAll = uibutton(r2, "Text", "Untick all", "Icon", buttonIcon("checkNone"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.untickAll()));
            c.Count = uilabel(L, "Text", "", "FontColor", B.TextColor);
            c.Table = uitable(L, "RowName", {}, "ColumnSortable", true, ...
                "ColumnName", {'Use', 'Name', 'Subject', 'Date', 'Tags', 'Variables', 'Units', 'Detected', 'Behavior', 'Signals', 'Cached', 'Key', ''}, ...
                "ColumnWidth", {42, 'auto', 100, 84, 110, 140, 52, 70, 70, 100, 100, 'auto', 1}, ...
                "CellEditCallback", @(~, evt) B.uiRun(@() B.onTableEdit(evt)), ...
                "CellSelectionCallback", @(~, evt) B.uiRun(@() B.onTableSelect(evt)), ...
                "DisplayDataChangedFcn", @(~, evt) B.onTableSorted(evt), ...
                "ClickedFcn", @(~, evt) B.uiRun(@() B.onTableClicked(evt)), ...
                "ContextMenu", uicontextmenu(f));
            uimenu(c.Table.ContextMenu, "Text", "Clear sort", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.clearSort()));
            uimenu(c.Table.ContextMenu, "Text", "Open manifest viewer", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.viewManifest()));
            uimenu(c.Table.ContextMenu, "Text", "Edit tags...", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.editTags()));
            uimenu(c.Table.ContextMenu, "Text", "Edit tags (ticked)...", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.onEditTagsTicked()));
            uimenu(c.Table.ContextMenu, "Text", "Edit variables...", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.editVariables()));
            uimenu(c.Table.ContextMenu, "Text", "Edit variables (ticked)...", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.onEditVariablesTicked()));
            uimenu(c.Table.ContextMenu, "Text", "Forget cached (ticked)", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.forgetTicked()));
            uimenu(c.Table.ContextMenu, "Text", "Details of the last run...", "Separator", "on", ...
                "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.showDetails()));
            c.TableHint = uilabel(L, "Text", "Click a Tags or Variables cell to edit it. Right-click the table for more.", ...
                "FontColor", B.TextColor);

            % --- right: the settings
            p = uipanel(m, "Title", "Settings");
            R = uigridlayout(p, [8 1], "RowHeight", {22, 26, '1x', 62, 24, 34, 'fit', 48}, "Padding", [8 6 8 6], "RowSpacing", 5);
            edit = @(name) @(~, ~) B.uiRun(@() B.onFormEdit(name));
            open = @(~, ~) B.uiRun(@() B.fillLists());
            r = row(R, {'1x', 'fit'});
            c.SettingsFile = uilabel(r, "Text", "", "FontColor", B.TextColor);
            c.DataNote = uilabel(r, "Text", "", "FontColor", B.TextColor, "HorizontalAlignment", "right");
            r = row(R, [{'fit'}, repmat({'fit'}, 1, numel(B.DataItems)), {'fit', '1x'}]);
            r.ColumnSpacing = 4;   % the boxes and the button fill the panel's width
            both = " Tick several: Compute gives a result per kind (B.Results.<kind>; B.Result is the first), " + ...
                "Raw Data an entry per dataset and kind (B.Sessions).";
            uilabel(r, "Text", "Data", "Tooltip", "What is computed or loaded." + both);
            what = ["the sorted units (the sorting folder)." "the Spikes step's detections, one train per channel." ...
                repmat("a derived signal.", 1, numel(B.DataItems) - 2)];
            what(B.DataItems == "CSD") = "the current source density the Signals step estimated (uA/mm^3), a row per " + ...
                "point along the probe: those at the sites picked by their channels, every point by its shank.";
            for k = 1:numel(B.DataItems)
                c.Data(k) = uicheckbox(r, "Text", B.DataItems(k), "ValueChangedFcn", edit("Data"), ...
                    "Tooltip", B.DataItems(k) + ": " + what(k) + both);
            end
            c.Downsample = place(uibutton(r, "Text", "Downsample...", "Icon", buttonIcon("downsample"), ...
                "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.editDownsample())), 1, numel(B.DataItems) + 2);
            % the event, its sequence, the window and the trial selection: the analysis app's controls (AlignControls)
            tg = uitabgroup(R);
            te = uitab(tg, "Title", "Event", "Scrollable", "on");
            eg = uigridlayout(te, [3 1], "RowHeight", {'fit', 'fit', '1x'}, "Padding", [4 4 4 4], "RowSpacing", 6);
            pr = uipanel(eg, "Title", "Event reference");
            pw = uipanel(eg, "Title", "Epoch window");
            tt = uitab(tg, "Title", "Trials", "Scrollable", "on");
            tl = uigridlayout(tt, [2 1], "RowHeight", {'fit', 30}, "Padding", [0 0 0 0], "RowSpacing", 0);
            ts = uipanel(tl, "BorderType", "none");
            bl = uigridlayout(tl, [1 1], "Padding", [10 0 10 0]);
            c.GroupCounts = uibutton(bl, "Text", "Epochs per group", "Icon", buttonIcon("barCounts"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.showGroupCounts()), ...
                "Tooltip", "Count the epochs of one dataset (the clicked row's, else the first ticked) per group, " + ...
                "as Compute cuts them: a bar per group (Group by, e.g. one per depth) and each group's trials and epochs.");
            tp = uitab(tg, "Title", "Channels");
            tm = uitab(tg, "Title", "Measure", "Scrollable", "on");
            tg.SelectionChangedFcn = @(~, ~) B.uiRun(@() B.refreshProbe());
            c.SettingsTabs = tg;
            c.ProbeTab = tp;
            A = AlignControls.build([pr pw ts], @(~) B.uiRun(@() B.onAlignEdit()), FixedWindow=true, ...
                EditSequence=@(varargin) B.uiRun(@() B.editSequence(varargin{:})), FilterHelp=@() B.uiRun(@() B.showFilterHelp()));
            set([A.Line A.StopLine A.Group1 A.Group2 A.ShiftParam A.StopShiftParam], "DropDownOpeningFcn", open);
            A.Diagram.ButtonPushedFcn = @(~, ~) B.uiRun(@() B.showEpochs());
            A.Diagram.Tooltip = "How these settings cut one dataset (the clicked row's, else the first ticked) into epochs: " + ...
                "the event, its sequence, the window and the trials kept.";
            c.Align = A;

            % the shanks and channels computed with: two fields and the probe, yoked (ProbePicker)
            P = uigridlayout(tp, [3 1], "RowHeight", {26, 'fit', '1x'}, "Padding", [4 4 4 4], "RowSpacing", 4);
            r = row(P, {'fit', '1x', 'fit', '1x', 72});
            uilabel(r, "Text", "Shanks");
            c.Shanks = uieditfield(r, "text", "ValueChangedFcn", edit("Shanks"), "Placeholder", "all", ...
                "Tooltip", "The probe shanks kept (the probe map's kcoords), e.g. 1:4 or 1 3; blank = every shank. " + ...
                "Click a shank on the probe to pick or drop it.");
            uilabel(r, "Text", "Channels");
            c.Channels = uieditfield(r, "text", "ValueChangedFcn", edit("Channels"), "Placeholder", "all");
            c.ProbeAll = uibutton(r, "Text", "All", "Icon", buttonIcon("probe"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onProbePick([], [])), ...
                "Tooltip", "Every shank and every channel (both fields blank).");
            c.ProbeNote = uilabel(P, "Text", "", "UserData", "", "WordWrap", "on", "FontColor", B.TextColor);
            c.Probe = ProbePicker(P);
            c.Probe.Axes.Layout.Row = 3;
            c.Probe.OnPick = @(ch, sh) B.uiRun(@() B.onProbePick(ch, sh));

            M = uigridlayout(tm, [3 1], "RowHeight", {26, 'fit', 'fit'}, "Padding", [4 4 4 4], "RowSpacing", 6);
            r = row(M, {'fit', 84, 'fit', '1x', 96});
            uilabel(r, "Text", "Normalize");
            c.Normalize = uidropdown(r, "Items", {'none', 'subtract', 'ratio', 'percent', 'zscore', 'minmax'}, ...
                "ValueChangedFcn", edit("Normalize"), "Tooltip", "Each row's trace against its baseline: " + ...
                "subtract (x - b), ratio (x / b), percent (100 (x - b) / |b|), zscore ((x - b) / SD over the baseline's bins), " + ...
                "minmax (0 to 1 over the window). Applied to the result: nothing is computed again. Not for auroc.");
            uilabel(r, "Text", "Baseline (s)");
            c.NormBaseline = uieditfield(r, "text", "ValueChangedFcn", edit("NormBaseline"), ...
                "Tooltip", "b0 b1, s from the event: the times whose mean (and SD) normalize each row.");
            c.NormScope = uidropdown(r, "Items", {'per row', 'per group'}, "ItemsData", {'row', 'group'}, ...
                "ValueChangedFcn", edit("NormScope"), "Tooltip", "per row: one baseline from all of a row's groups, " + ...
                "so the groups keep their differences; per group: each group its own.");

            sp = uipanel(M, "Title", "Spikes (units, detected)");
            sg = uigridlayout(sp, [4 4], "ColumnWidth", {'fit', '1x', 'fit', '1x'}, "RowHeight", {24, 24, 24, 24}, "Padding", [6 4 6 4], "RowSpacing", 4);
            c.Merge = place(uicheckbox(sg, "Text", "Merge neighboring sites", "ValueChangedFcn", edit("Merge"), ...
                "Tooltip", "detected: join the channels of neighboring sites that hold one neuron (groupDetected)."), 1, [1 4]);
            classTip = "units: the sorted-unit classes kept (su single units, mua multiunits, uns unsorted, noise). " + ...
                "Tick su alone to keep only single units; none ticked, or all, keeps every class. " + ...
                "Detected spikes have no classes (every channel is det)." + newline + "Script name: units.classes";
            place(uilabel(sg, "Text", "Unit classes", "Tooltip", classTip), 4, 1);
            cr = place(uigridlayout(sg, [1 numel(EphysAnalysisConfig.UnitClasses) + 1], ...
                "ColumnWidth", [repmat({'fit'}, 1, numel(EphysAnalysisConfig.UnitClasses)), {'1x'}], ...
                "RowHeight", {'1x'}, "Padding", [0 0 0 0], "ColumnSpacing", 10), 4, [2 4]);
            for k = 1:numel(EphysAnalysisConfig.UnitClasses)
                c.Classes(k) = uicheckbox(cr, "Text", EphysAnalysisConfig.UnitClasses(k), ...
                    "ValueChangedFcn", edit("Classes"), "Tooltip", classTip);
            end
            c.ClassNote = uilabel(cr, "Text", "", "FontColor", B.TextColor, ...
                "Tooltip", "Classes in the settings that have no box here; they stay kept through edits in the form.");
            place(uilabel(sg, "Text", "Measure"), 2, 1);
            c.Measure = place(uidropdown(sg, "Items", {'rate', 'count', 'auroc'}, "ValueChangedFcn", edit("Measure")), 2, 2);
            place(uilabel(sg, "Text", "Bin (ms)"), 2, 3);
            c.Bin = place(uieditfield(sg, "numeric", "Limits", [0 Inf], "LowerLimitInclusive", "off", "ValueChangedFcn", edit("Bin"), ...
                "Tooltip", "The width of a time bin, in milliseconds (the figures' PSTH bin is in ms too). The window must hold whole bins." + ...
                newline + "Script name: binSec (in seconds)"), 2, 4);
            place(uilabel(sg, "Text", "auROC baseline (s)"), 3, [1 2]);
            c.Baseline = place(uieditfield(sg, "text", "ValueChangedFcn", edit("Baseline"), ...
                "Tooltip", "b0 b1, s from the event (measure auroc)."), 3, [3 4]);

            gp = uipanel(M, "Title", "Signals (LFP, MUA, SPIKE, AUX, CSD)");
            gg = uigridlayout(gp, [2 4], "ColumnWidth", {'fit', '1x', 'fit', '1x'}, "RowHeight", {24, 24}, "Padding", [6 4 6 4], "RowSpacing", 4);
            place(uilabel(gg, "Text", "Baseline (s)"), 1, 1);
            c.SigBaseline = place(uieditfield(gg, "text", "ValueChangedFcn", edit("SigBaseline"), "Placeholder", "none", ...
                "Tooltip", "b0 b1: each epoch's mean over it is subtracted; blank = none."), 1, 2);
            place(uilabel(gg, "Text", "Statistic"), 1, 3);
            c.Statistic = place(uidropdown(gg, "Items", {'mean', 'median'}, "ValueChangedFcn", edit("Statistic")), 1, 4);
            c.Detrend = place(uicheckbox(gg, "Text", "Detrend", "ValueChangedFcn", edit("Detrend")), 2, 1);
            c.Rectify = place(uicheckbox(gg, "Text", "Rectify", "ValueChangedFcn", edit("Rectify")), 2, 2);
            c.Magnitude = place(uicheckbox(gg, "Text", "Magnitude (AUX)", "ValueChangedFcn", edit("Magnitude"), ...
                "Tooltip", "The channels' vector magnitude, one row (the accelerometer). Not for the CSD, whose points are no axes."), 2, [3 4]);
            % --- the event & trial definitions: named sets of the Event and Trials tabs, switched by the drop-down
            dp = uipanel(R, "Title", "Event & trial definitions");
            dg = uigridlayout(dp, [1 4], "ColumnWidth", {'1x', 34, 34, 'fit'}, "RowHeight", {30}, ...
                "Padding", [6 4 6 4], "ColumnSpacing", 4);
            c.DefList = uidropdown(dg, "Items", {}, "Editable", "on", "Value", '', ...
                "Placeholder", "pick one, or type a name for +", ...
                "ValueChangedFcn", @(~, evt) B.uiRun(@() B.onDefinitionPick(evt)), ...
                "Tooltip", "Pick a definition: its event, window and trials go into the settings (the rest stays). " + ...
                "Type a name, then press +, to keep the Event and Trials tabs under it.");
            c.DefAdd = uibutton(dg, "Text", "", "Icon", buttonIcon("listAdd"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onDefinitionAdd()), ...
                "Tooltip", "Add: the Event and Trials tabs' settings (event, window, trials) as a new definition, " + ...
                "named from the event and trials, or under a name typed in the box (typing an existing name replaces it). " + ...
                "Saved with the settings file.");
            c.DefRemove = uibutton(dg, "Text", "", "Icon", buttonIcon("listRemove"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.removeDefinition(string(B.Ctl.DefList.Value))), ...
                "Tooltip", "Remove: drop the definition shown from the list (the settings stay).");
            c.DefNote = uilabel(dg, "Text", "", "FontColor", B.TextColor);
            c.KeepEpochs = uicheckbox(R, "Text", "Keep single trials, not just averages", "ValueChangedFcn", edit("KeepEpochs"), ...
                "Tooltip", "Also keep every epoch before it is averaged, in B.Result.epochs, for trial-by-trial work: " + ...
                "each spike's time from the event and its epoch, or each epoch's signal trace (row x time x epoch). " + ...
                "Computes every dataset once more; signal epochs are large and go into the result file.");

            r = uigridlayout(R, [1 4], "ColumnWidth", {'1x', '1x', '1x', 100}, "RowHeight", {34}, "Padding", [0 0 0 0]);
            c.Compute = uibutton(r, "Text", "Compute", "Icon", buttonIcon("analysis"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onCompute()), ...
                "Tooltip", "Compute the ticked datasets (those already computed with these settings are reused), " + ...
                "a result per kind of Data ticked (B.Results; B.Result is the first); " + ...
                "then the post-processing script, when ticked below.");
            c.LoadSessions = uibutton(r, "Text", "Raw Data", "Icon", buttonIcon("rawTrace"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onLoadSessions()), ...
                "Tooltip", "No epochs, nothing computed: the ticked datasets on their own clock, in B.Sessions for a script. " + ...
                "Each one's spike times (units, detected) or whole signal (LFP, MUA, SPIKE, AUX, CSD: GBs each), " + ...
                "one entry per dataset and kind of Data ticked, " + ...
                "every trial (those the Trials tab keeps marked) and every digital line. " + ...
                "Then the post-processing script, when ticked below.");
            c.LoadTrials = uibutton(r, "Text", "Trials Only", "Icon", buttonIcon("trialTable"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.onLoadSessions(true)), ...
                "Tooltip", "Like Raw Data, without spikes or signal: each ticked dataset's trials " + ...
                "(those the Trials tab keeps marked) and digital lines, in B.Sessions. " + ...
                "Then the post-processing script, when ticked below.");
            c.Details = uibutton(r, "Text", "Details...", "Icon", buttonIcon("info"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.showDetails()), ...
                "Tooltip", "What the last Compute or Raw Data did for each dataset: which gave nothing and why (skipped: the reason; " + ...
                "error: the message). Also in the table's right-click menu.");

            % --- the post-processing script: run in the base workspace after Compute
            sp = uipanel(R, "Title", "Post-processing script");
            sg = uigridlayout(sp, [2 4], "ColumnWidth", {'1x', 34, 34, 'fit'}, "RowHeight", {30, 30}, ...
                "Padding", [6 4 6 4], "RowSpacing", 4, "ColumnSpacing", 4);
            c.ScriptList = place(uidropdown(sg, "Items", {''}, ...
                "ValueChangedFcn", @(src, ~) B.uiRun(@() B.pickScriptFrom(src.Value))), 1, 1);
            c.ScriptAdd = place(uibutton(sg, "Text", "", "Icon", buttonIcon("listAdd"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.addScript()), ...
                "Tooltip", "Add...: choose a script (.m) to put on the list; it is then the one picked."), 1, 2);
            c.ScriptRemove = place(uibutton(sg, "Text", "", "Icon", buttonIcon("listRemove"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.removeScript()), ...
                "Tooltip", "Remove: take the script shown off the list (the file stays). Scripts that come with the browser cannot be removed."), 1, 3);
            c.ScriptEdit = place(uibutton(sg, "Text", "Edit", "Icon", buttonIcon("edit"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.editScript()), ...
                "Tooltip", "Open the script in the MATLAB editor."), 1, 4);
            c.ScriptAfter = place(uicheckbox(sg, "Text", "Run it after each Compute or Raw Data", ...
                "ValueChangedFcn", @(src, ~) B.uiRun(@() B.setAfterFrom(src.Value)), ...
                "Tooltip", "After Compute, Raw Data or Trials Only, run the script in the base workspace (B is this browser there, " + ...
                "R = B.Result or S = B.Sessions in the script); its variables stay in the workspace."), 2, [1 3]);
            c.ScriptRun = place(uibutton(sg, "Text", "Run now", "Icon", buttonIcon("run"), "ButtonPushedFcn", @(~, ~) B.uiRun(@() B.runScript()), ...
                "Tooltip", "Run the script now on the result (or the sessions loaded), in the base workspace. Available after Compute, Raw Data or Trials Only."), 2, 4);
            c.Summary = uilabel(R, "Text", "", "WordWrap", "on", "VerticalAlignment", "top");

            % --- the progress strip and the status line
            s = uigridlayout(g, [1 6], "ColumnWidth", {'1x', '1x', 250, 'fit', 60, 100}, "RowHeight", {30}, "Padding", [0 0 0 0]);
            c.ProgMsg = uilabel(s, "Text", "", "FontColor", B.TextColor);
            bgc = [0.92 0.92 0.94];
            bp = uipanel(s, "BorderType", "line", "BackgroundColor", bgc);
            c.Bar = uigridlayout(bp, [1 2], "Padding", [0 0 0 0], "ColumnSpacing", 0, "RowSpacing", 0, ...
                "BackgroundColor", bgc, "RowHeight", {'1x'}, "ColumnWidth", {0, '1x'});
            fill = uipanel(c.Bar, "BorderType", "none", "BackgroundColor", [0.25 0.55 0.85]);
            fill.Layout.Row = 1; fill.Layout.Column = 1;
            c.ProgTime = uilabel(s, "Text", "", "FontColor", B.TextColor);
            wTip = "Process workers that compute the datasets, several at once (Parallel Computing Toolbox). " + ...
                "0 = here, one after the other. Each worker holds one dataset in memory.";
            uilabel(s, "Text", "Workers", "Tooltip", wTip);
            c.Workers = uispinner(s, "Limits", [0 Inf], "RoundFractionalValues", "on", "Value", B.WorkersN, "Tooltip", wTip, ...
                "ValueChangedFcn", @(src, ~) B.uiRun(@() B.onWorkers(src.Value)));
            c.Cancel = uibutton(s, "Text", "Cancel", "Icon", buttonIcon("stop"), "Enable", "off", "ButtonPushedFcn", @(~, ~) B.cancel());
            sb = uigridlayout(g, [1 2], "ColumnWidth", {'1x', 190}, "RowHeight", {'1x'}, "Padding", [0 0 0 0]);
            c.Status = uilabel(sb, "Text", "", "FontColor", B.TextColor);
            LabBridge.lamp(sb, Row=1, Column=2, Parent=f);   % the lab database's state; it sends what waits while the window is open

            styleButton([c.Browse c.TickShown c.UntickAll c.ProbeAll c.ScriptAdd c.ScriptRemove c.ScriptEdit c.ScriptRun c.DefAdd c.DefRemove ...
                c.GroupCounts c.Details c.Downsample]);
            styleButton([c.Scan c.Compute], "primary");
            styleButton([c.LoadSessions c.LoadTrials], "confirm");
            styleButton(c.Cancel, "danger");
            B.Ctl = c;
        end

        function onKey(B, evt)
            %onKey  A key press of the window: Ctrl+Shift+D opens the Database window (the others are the File menu's).
            if LabBridge.isWindowKey(evt); LabBridge.openWindow(Parent=B.Fig); end
        end

        % --- refreshing ------------------------------------------------------------------------------
        function refreshAll(B)
            B.refreshFileMenu();
            B.refreshCacheMenu();
            B.refreshScripts();
            B.refreshFilterControls();
            B.refreshForm();
            B.refreshDefinitions();
            B.refreshTable();
            B.refreshSummary();
            if B.uiOk()
                B.Ctl.Root.Value = char(B.Root);
                B.Ctl.Pattern.Value = char(B.NamePattern);
            end
        end

        function T = buildTable(B)
            %buildTable  The rows shown: the filter's, in the table's sort, Idx the dataset's row of Datasets.
            D = B.Datasets;
            n = height(D);
            Use = ismember(D.key, B.SelectedKeys);
            Cached = strings(n, 1);
            if n > 0
                kinds = B.SettingsS.data;
                nk = numel(kinds);
                st = strings(n, nk);
                rows = zeros(n, nk);
                for j = 1:nk
                    name = B.PartNames(j);
                    st(:, j) = B.Runs.status(name, D.key, B.Ids.(kinds(j)), Stamps=D.stamp);   % "old": other settings or changed outputs
                    for k = reshape(find(st(:, j) == "current"), 1, [])
                        v = B.Runs.value(name, D.key(k), B.Ids.(kinds(j)));
                        if isstruct(v) && isfield(v, 'rows'); rows(k, j) = height(v.rows); end
                    end
                end
                if nk == 1   % "✓ 12 units": one row of a part = one unit (spikes) or one channel (signals)
                    noun = ["channel" "channels"];
                    if ismember(kinds, ["units" "detected"]); noun = ["unit" "units"]; end
                    for k = reshape(find(st == "skipped"), 1, [])   % "skipped: no sorted units"
                        Cached(k) = "skipped: " + EphysDatasetBrowser.reasonText("skipped", B.Runs.message(B.PartNames(1), D.key(k), B.Ids.(kinds(1))), D.name(k));
                    end
                    Cached(st == "old") = "old";
                    for k = reshape(find(st == "current"), 1, [])
                        Cached(k) = sprintf("✓ %d %s", rows(k), noun(1 + (rows(k) ~= 1)));
                    end
                else   % "✓ 12 units, 32 LFP": every kind cached (or skipped), else old, skipped or nothing
                    for k = 1:n
                        s = st(k, :);
                        if all(s == "current" | s == "skipped") && any(s == "current")
                            parts = compose("%d ", rows(k, :)) + kinds;
                            parts(s == "skipped") = kinds(s == "skipped") + " skipped";
                            Cached(k) = "✓ " + strjoin(parts, ", ");
                        elseif all(s == "skipped")
                            Cached(k) = "skipped: " + EphysDatasetBrowser.reasonText("skipped", B.Runs.message(B.PartNames(1), D.key(k), B.Ids.(kinds(1))), D.name(k));
                        elseif any(s == "old")
                            Cached(k) = "old";
                        end
                    end
                end
            end
            Cached(Cached == "" & ismember(D.key, B.failedKeys())) = "error";   % the last compute failed on it with these settings (no part is kept)
            mark = @(tf) replace(string(double(tf)), ["1" "0"], ["✓" ""]);
            Date = strings(n, 1);
            Date(~isnat(D.date)) = string(D.date(~isnat(D.date)), 'yyyy-MM-dd');
            Tags = strings(n, 1);
            for k = 1:n; Tags(k) = TagSet.toText(D.tagSet{k}, TagSet.DisplayDelimiter); end
            T = table(Use, D.name, D.subject, Date, Tags, D.variables, mark(D.units), mark(D.detected), mark(D.behavior), ...
                D.signals, Cached, D.key, (1:n).', 'VariableNames', ...
                {'Use', 'Name', 'Subject', 'Date', 'Tags', 'Vars', 'Units', 'Detected', 'Behavior', 'Signals', 'Cached', 'Key', 'Idx'});   % Vars: the Variables column (a table cannot have a variable named Variables)
            T = T(B.filterKeep(D), :);
            T = TableSort.apply(T, B.Sort);
        end

        function refreshTable(B)
            T = B.buildTable();
            if ~B.uiOk(); return; end
            c = B.Ctl;
            D = B.Datasets;
            syncItems(c.Subject, unique(D.subject(D.subject ~= "")));
            syncItems(c.NotSubject, unique(D.subject(D.subject ~= "")));
            voc = string(TagSet.vocabulary(reshape(D.tagSet, 1, [])));
            syncItems(c.Tags, voc);
            syncItems(c.NotTags, voc);
            c.Table.Data = T;
            c.Table.ColumnEditable = [true false(1, width(T) - 1)];
            EphysDatasetBrowser.colorRows(c.Table, T.Cached);
            n = height(D);
            nShown = height(T);
            nTicked = numel(B.SelectedKeys);
            hidden = nTicked - nnz(T.Use);
            if n == 0 && ~isempty(B.Runner)   % scanned, and nothing was there
                msg = "No datasets found in " + B.Root + ": choose the folder that holds your recordings or their pipeline outputs, then press Scan.";
            elseif n == 0
                msg = "No datasets listed: choose the project root and press Scan.";
            elseif nShown == n
                msg = sprintf("showing all %d", n);
            else
                msg = sprintf("showing %d of %d", nShown, n);
            end
            if hidden > 0; msg = msg + sprintf(" (%d ticked hidden)", hidden); end
            if n > 0; msg = msg + sprintf(" · %d ticked", nTicked); end
            c.Count.Text = msg;
            B.refreshDataNote();
        end

        function refreshFileMenu(B)
            %refreshFileMenu  File > Recent settings from RecentSettings (a missing file grayed), and the settings file's label.
            if ~B.uiOk(); return; end
            c = B.Ctl;
            if B.SettingsFile == ""
                c.SettingsFile.Text = "Settings file: none (File > Save settings as...)";
                c.SettingsFile.Tooltip = "";
            else
                [~, n, e] = fileparts(B.SettingsFile);
                c.SettingsFile.Text = "Settings file: " + n + e;
                c.SettingsFile.Tooltip = B.SettingsFile + "  (File > Save settings writes it)";
            end
            M = c.RecentMenu;
            delete(M.Children);
            r = B.RecentSettings;
            if isempty(r)
                uimenu(M, "Text", "(none)", "Enable", "off");
                return
            end
            for k = 1:numel(r)
                f = r(k);
                if isfile(f)
                    uimenu(M, "Text", char(f), "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.loadSettings(f)));
                else
                    uimenu(M, "Text", char(f + "  (not found)"), "Enable", "off");
                end
            end
            rm = uimenu(M, "Text", "Remove from list", "Separator", "on");
            for k = 1:numel(r)
                f = r(k);
                uimenu(rm, "Text", char(f), "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.removeRecent(f)));
            end
            uimenu(M, "Text", "Clear list", "MenuSelectedFcn", @(~, ~) B.uiRun(@() B.clearRecent()));
        end

        function refreshScripts(B)
            %refreshScripts  The post-processing row from Scripts (a missing file marked), Script and ScriptAfterCompute.
            if ~B.uiOk(); return; end
            c = B.Ctl;
            s = B.Scripts;
            if isempty(s)
                c.ScriptList.Items = {'(none: press + to add one)'};
                c.ScriptList.ItemsData = {''};
                c.ScriptList.Value = '';
            else
                n = scriptName(s);
                gone = ~arrayfun(@isfile, s);
                n(gone) = n(gone) + " (not found)";
                c.ScriptList.Items = cellstr(n);
                c.ScriptList.ItemsData = cellstr(s);
                if B.ScriptS ~= ""; c.ScriptList.Value = char(B.ScriptS); end
            end
            c.ScriptList.Tooltip = B.ScriptS;
            c.ScriptAfter.Value = B.AfterS;
            B.applyEnable();
        end

        function refreshDefinitions(B)
            %refreshDefinitions  The definitions drop-down from Definitions: the one the settings match shown, else "changed".
            %   DefinitionName follows the settings: when they match another
            %   definition than the one shown, that one is shown (a new name
            %   typed for + stays).
            names = string([B.Definitions.name]);
            match = names(arrayfun(@(d) B.isCurrent(d), B.Definitions));
            typed = B.DefinitionName ~= "" && ~ismember(B.DefinitionName, names);
            if ~isempty(match) && ~typed && ~ismember(B.DefinitionName, match); B.DefinitionName = match(1); end
            if ~B.uiOk(); return; end
            c = B.Ctl;
            c.DefList.Items = cellstr(names);
            c.DefList.Value = char(B.DefinitionName);
            shown = ismember(B.DefinitionName, names);
            c.DefNote.Text = ternary(shown && ~ismember(B.DefinitionName, match), "changed", "");
            c.DefNote.Tooltip = ternary(c.DefNote.Text == "", "", ...
                "The settings' event, window or trials differ from """ + B.DefinitionName + """: + adds them as a new definition " + ...
                "(type this name, then +, to replace it).");
            B.applyEnable();
        end

        function refreshFilterControls(B)
            if ~B.uiOk(); return; end
            c = B.Ctl;
            f = B.FilterS;
            setDrop(c.Subject, f.Subjects);
            setDrop(c.NotSubject, f.ExcludeSubjects);
            setDrop(c.Tags, f.Tags);
            setDrop(c.NotTags, f.ExcludeTags);
            c.TagMode.Value = char(f.TagMode);
            c.Search.Value = char(f.Search);
        end

        function refreshForm(B)
            %refreshForm  Every form control from Settings.
            if ~B.uiOk(); return; end
            c = B.Ctl;
            S = B.SettingsS;
            for k = 1:numel(c.Data); c.Data(k).Value = ismember(B.DataItems(k), S.data); end
            AlignControls.show(c.Align, S.ref, S.window, S.selection);
            c.Normalize.Value = char(S.normalize.method);
            c.NormBaseline.Value = char(numbersText(S.normalize.baseline));
            c.NormScope.Value = char(S.normalize.scope);
            pick = pickOf(S);
            c.Shanks.Value = char(numbersText(pick.shanks));
            c.Channels.Value = char(numbersText(pick.channels));
            if all(S.data == "AUX")
                c.Probe.select([], []);   % the AUX columns are no probe sites
            else
                c.Probe.select(pick.channels, pick.shanks);
            end
            B.showProbeNote();
            c.Merge.Value = logical(S.units.merge.enabled);
            [shown, extra] = classBoxes(S.units.classes, [c.Classes.Value]);
            for k = 1:numel(c.Classes); c.Classes(k).Value = shown(k); end
            c.ClassNote.Text = ternary(isempty(extra), "", "also " + strjoin(extra, ", "));
            c.Measure.Value = char(S.measure);
            c.Bin.Value = round(S.binSec * 1000, 6);   % the form is in ms, the settings' binSec in s
            c.Baseline.Value = char(numbersText(S.baseline));
            c.SigBaseline.Value = char(numbersText(S.signal.baseline));
            c.Statistic.Value = char(S.signal.statistic);
            c.Detrend.Value = S.signal.detrend;
            c.Rectify.Value = S.signal.rectify;
            c.Magnitude.Value = S.signal.magnitude;
            c.KeepEpochs.Value = S.keepEpochs;
            B.refreshDownsample();
            B.applyEnable();
            B.refreshDataNote();
        end

        function refreshDownsample(B)
            %refreshDownsample  The Downsample... button: amber, with the rates in its tooltip, while any signal has a rate.
            %   The text stays at one size and weight (not styleButton's bold
            %   "active"): the Data row has no room to spare.
            if ~B.uiOk(); return; end
            b = B.Ctl.Downsample;
            rates = DownsampleDialog.describe(B.SettingsS.signal.downsample);
            tip = "The rate each signal (LFP, MUA, SPIKE, AUX, CSD) is brought to before Compute or Raw Data uses it, " + ...
                "low-pass filtered first so nothing aliases. ";
            styleButton(b);
            b.FontSize = 12;
            if rates == ""
                tip = tip + "Now every signal keeps its rate on file.";
            else
                tip = tip + "Now: " + rates + " (the others at their rate on file).";
                b.BackgroundColor = [1.00 0.80 0.30];   % styleButton's "active" amber
            end
            b.Tooltip = tip + newline + "Script name: signal.downsample";
        end

        function applyEnable(B)
            %applyEnable  Only the blocks matching the kinds of Data are on (and within them what applies); all off while Busy.
            if ~B.uiOk() || B.Busy; return; end
            c = B.Ctl;
            S = B.SettingsS;
            isSpike = ismember(S.data, ["units" "detected"]);
            spikes = any(isSpike);
            signals = any(~isSpike);
            on = @(tf) matlab.lang.OnOffSwitchState(tf);
            set([c.Measure c.Bin], "Enable", on(spikes));
            aux = any(S.data == "AUX");
            auxOnly = all(S.data == "AUX");
            c.Shanks.Enable = on(~auxOnly);
            c.Probe.Enable = on(~auxOnly);
            c.Channels.Enable = "on";
            c.ProbeAll.Enable = "on";
            if auxOnly
                c.Channels.Tooltip = "The AUX columns kept (1-based), e.g. 1:3; blank = all.";
            else
                c.Channels.Tooltip = "The recording channels kept (1-based: the probe map's chanMap + 1), e.g. 1:16 or 3 7 12; " + ...
                    "blank = all. Click a site on the probe to pick or drop its channel. One pick for every kind of Data" + ...
                    ternary(aux, " (AUX, which has no probe, keeps all its columns).", ".");
                if any(S.data == "CSD")
                    c.Channels.Tooltip = c.Channels.Tooltip + " The CSD keeps its points at these channels' sites; " + ...
                        "a point between sites has no channel: keep those with Channels blank (Shanks still pick).";
                end
            end
            c.Merge.Enable = on(any(S.data == "detected"));
            set(c.Classes, "Enable", on(any(S.data == "units")));   % detections have no classes (all "det")
            auroc =spikes && S.measure == "auroc";
            c.Baseline.Enable = on(auroc);
            normalized = signals || ~auroc;   % auROC is not normalized
            c.Normalize.Enable = on(normalized);
            c.NormBaseline.Enable = on(normalized && ismember(S.normalize.method, ["subtract" "ratio" "percent" "zscore"]));
            c.NormScope.Enable = on(normalized && S.normalize.method ~= "none");
            set([c.SigBaseline c.Detrend c.Rectify c.Statistic], "Enable", on(signals));
            c.Magnitude.Enable = on(aux);
            AlignControls.syncEnable(c.Align);
            set([c.Compute c.LoadSessions c.LoadTrials], "Enable", on(~isempty(B.Runner)));
            picked = B.ScriptS ~= "";
            set([c.ScriptList c.ScriptEdit c.ScriptAfter], "Enable", on(picked));
            c.ScriptRemove.Enable = on(picked && ~EphysDatasetBrowser.isBundledScript(B.ScriptS));
            c.ScriptRun.Enable = on(picked && (~isempty(B.Result) || ~isempty(B.Sessions)));
            c.DefRemove.Enable = on(ismember(B.DefinitionName, string([B.Definitions.name])));
        end

        function refreshDataNote(B)
            %refreshDataNote  For each kind of Data: how many ticked datasets lack it (they are skipped for it).
            if ~B.uiOk(); return; end
            parts = strings(1, 0);
            if height(B.Datasets) > 0
                D = B.Datasets(ismember(B.Datasets.key, B.SelectedKeys), :);
                for d = B.SettingsS.data
                    if d == "units"
                        lack = nnz(~D.units);
                        if lack > 0; parts(end+1) = sprintf("%d of %d ticked have no sorting", lack, height(D)); end %#ok<AGROW>
                    elseif d ~= "detected"
                        lack = nnz(~contains(" " + D.signals + " ", " " + d + " "));
                        if lack > 0; parts(end+1) = sprintf("%d of %d ticked lack %s (skipped)", lack, height(D), d); end %#ok<AGROW>
                    end
                end
            end
            B.Ctl.DataNote.Text = strjoin(parts, "; ");
        end

        function refreshSummary(B)
            if ~B.uiOk(); return; end
            B.Ctl.Summary.Text = B.summaryText();
        end

        function s = summaryText(B)
            %summaryText  "812 units × 200 bins × 5 groups from 32 of 34 datasets; 1 computed, 33 reused", or why it is out of date.
            %   With several kinds of data, a line per kind, "LFP: ...".
            Rs = B.Results;
            if isempty(B.Result)
                s = "No result yet: tick datasets and press Compute.";
                return
            end
            kinds = string(fieldnames(Rs)).';
            lines = strings(1, 0);
            for kind = kinds
                R = Rs.(kind);
                noun = ternary(R.rowKind == "unit", "units", "channels");
                if kind == "CSD"; noun = "points"; end   % the CSD's rows: the points it was estimated at
                tnoun = ternary(R.rowKind == "unit", "bins", "samples");
                if R.rowKind ~= "unit" && numel(R.t) > 1   % the signal's rate: shows a downsample took effect
                    tnoun = tnoun + " (" + string(round(1 / mean(diff(R.t)), 4, 'significant')) + " Hz)";
                end
                st = R.datasets.status;
                t = sprintf("%d %s × %d %s × %d groups from %d of %d datasets; %d computed, %d reused", ...
                    height(R.rows), noun, numel(R.t), tnoun, numel(R.groupLabels), numel(R.keys), height(R.datasets), ...
                    nnz(st == "done"), nnz(st == "cached"));
                other = nnz(~ismember(st, ["done" "cached"]));
                if other > 0; t = t + sprintf(", %d not computed (Details...)", other); end
                if isfield(R, 'epochs') && ~isempty(R.epochs)
                    t = t + sprintf("; %d epochs kept", sum(arrayfun(@(e) height(e.E), R.epochs)));
                end
                if isfield(R, 'labels') && isstruct(R.labels) && isfield(R.labels, 'normalization') && R.labels.normalization ~= ""
                    t = t + "; " + R.labels.normalization;
                    nBad = nnz(any(R.normalization.undefined, 2));
                    if nBad > 0; t = t + sprintf(" (%d %s NaN: a zero or flat baseline)", nBad, noun); end
                end
                if numel(kinds) > 1; t = kind + ": " + t; end
                lines(end+1) = t; %#ok<AGROW>
            end
            s = strjoin(lines, newline);
            [current, why] = B.resultState();
            if ~current; s = "Out of date: " + why + ". (" + s + ")"; end
        end

        function [tf, why] = resultState(B)
            %resultState  Whether Results match the settings (every kind of Data), the ticks and the outputs at the last scan, and what differs.
            tf = false;
            why = "";
            R = B.Result;
            if isempty(R); why = "no result"; return; end
            parts = strings(1, 0);
            if B.ResultIdText ~= B.IdText || ~sameNormalize(R.settings, B.SettingsS); parts(end+1) = "settings"; end
            if ~isequal(sort(string(R.datasets.key)), sort(B.SelectedKeys)); parts(end+1) = "ticks"; end
            [listed, loc] = ismember(B.ResultStamps.key, B.Datasets.key);
            if any(B.ResultStamps.stamp(listed) ~= B.Datasets.stamp(loc(listed))); parts(end+1) = "outputs"; end   % sorted, curated, tagged, ... since (seen at a scan): "old" in the Cached column
            tf = isempty(parts);
            if ~tf; why = strjoin(parts, " and ") + " changed"; end
        end

        % --- callbacks -----------------------------------------------------------------------------
        function uiRun(B, fcn)
            %uiRun  Run a control's action; its error goes to the status line.
            try
                fcn();
            catch ME
                if ~isvalid(B); return; end
                if endsWith(string(ME.identifier), ":Canceled")
                    B.setStatus("Canceled: " + string(ME.message));
                else
                    B.setStatus(string(ME.message), true);
                end
            end
        end

        function onScan(B)
            %onScan  The Scan button: scan the root in its field, with the pattern in its field when that was changed.
            %   A pattern left as it was is not passed on: it is the open
            %   root's, and another root has its own (its result file's).
            args = {'Root', string(B.Ctl.Root.Value)};
            p = strtrim(string(B.Ctl.Pattern.Value));
            if p ~= strtrim(B.NamePattern); args = [args, {'NamePattern', p}]; end
            B.scan(args{:});
        end

        function onCompute(B)
            %onCompute  The Compute button: compute (and run the script), then let wait return; the window stays.
            B.compute(RunScript=B.AfterS);
            B.done();
        end

        function onLoadSessions(B, trialsOnly)
            %onLoadSessions  The Raw Data (Trials Only) button: load (and run the script), then let wait return; the window stays.
            arguments
                B
                trialsOnly (1,1) logical = false
            end
            B.loadSessions(RunScript=B.AfterS, TrialsOnly=trialsOnly);
            B.done();
        end

        function onWorkers(B, n)
            B.Workers = n;
            if n == 0
                B.setStatus("Compute works here, one dataset after the other.");
            else
                B.setStatus(sprintf("Compute works on up to %d process workers.", n));
            end
        end

        function onBrowse(B)
            start0 = char(B.Ctl.Root.Value);
            if isempty(start0) || ~isfolder(start0); start0 = pwd; end
            d = uigetdir(start0, "Choose the project root");
            if B.uiOk(); figure(B.Fig); end
            if isequal(d, 0); return; end
            B.Ctl.Root.Value = d;
            msg = "Press Scan to list the datasets of " + d + ".";
            if ~isempty(B.Runner) && string(d) ~= B.Root
                msg = msg + " The table still shows the previous folder.";
            end
            B.setStatus(msg);
        end

        function onFilterControls(B)
            c = B.Ctl;
            B.setFilter(Subjects=string(c.Subject.Value), ExcludeSubjects=string(c.NotSubject.Value), ...
                Tags=string(c.Tags.Value), TagMode=string(c.TagMode.Value), ExcludeTags=string(c.NotTags.Value), ...
                Search=string(c.Search.Value));
        end

        function onSearchTyping(B, text)
            %onSearchTyping  The search as typed (the field itself is left alone while it is being edited).
            B.FilterS = EphysDatasetBrowser.checkFilter(struct('Search', string(text)), B.FilterS);
            B.refreshTable();
            B.changed("filter");
        end

        function onTableEdit(B, evt)
            %onTableEdit  A Use tick: the row's dataset (through Idx), whatever the sort.
            T = B.Ctl.Table.Data;
            if isempty(evt.Indices) || evt.Indices(1, 2) ~= 1; return; end
            k = T.Idx(evt.Indices(1, 1));
            B.tick(B.Datasets.key(k), logical(evt.NewData));
        end

        function onTableSelect(B, evt)
            if isempty(evt.Indices); return; end
            T = B.Ctl.Table.Data;
            r = evt.Indices(1, 1);
            if r < 1 || r > height(T); return; end
            key = B.Datasets.key(T.Idx(r));
            if key == B.ListKey; return; end
            B.ListKey = key;
            B.refreshEpochs();
            B.refreshGroupCounts();
            B.refreshProbe();
        end

        function onTableSorted(B, evt)
            B.Sort = TableSort.fromEvent(B.Ctl.Table, evt, B.Sort);
        end

        function onTableClicked(B, evt)
            %onTableClicked  A click on a Tags or Variables cell: the tag (editTags) or variable dialog (editVariables) on that row's dataset alone.
            %   The table's ClickedFcn; InteractionInformation's Row and
            %   Column are the cell in Data, whatever a header sort shows.
            %   A right-click is the context menu's.
            info = evt.InteractionInformation;
            if isempty(info.Row) || isempty(info.Column); return; end
            if B.uiOk() && B.Fig.SelectionType == "alt"; return; end
            T = B.Ctl.Table.Data;
            if ~istable(T) || info.Row > height(T) || info.Column > width(T); return; end
            switch string(T.Properties.VariableNames{info.Column})
                case "Tags"
                    B.editTags(B.Datasets.key(T.Idx(info.Row)));
                case "Vars"   % the Variables column
                    B.editVariables(B.Datasets.key(T.Idx(info.Row)));
            end
        end

        function onEditVariablesTicked(B)
            %onEditVariablesTicked  The right-click menu's Edit variables (ticked)...: the variable dialog on the ticked datasets.
            keys = B.tickedKeys();
            if isempty(keys)
                error('EphysDatasetBrowser:NoneTicked', 'Tick at least one dataset to edit its variables.');
            end
            B.editVariables(keys);
        end

        function onDownsampleDone(B, r)
            %onDownsampleDone  The Downsample signals dialog closed: OK's rates into the settings (R = [], Cancel: nothing changes).
            if ~isvalid(B); return; end
            B.DownsampleWindow = [];
            if isempty(r); return; end
            S = B.SettingsS;
            S.signal.downsample = r;
            B.setSettings(S, true);
            d = DownsampleDialog.describe(r);
            B.setStatus(ternary(d == "", "Every signal at its rate on file: nothing downsampled.", ...
                "Downsampled before Compute and Raw Data: " + d + " (the others at their rate on file)."));
        end

        function onVariablesDone(B, keys, was, r)
            %onVariablesDone  The variable dialog, opened on KEYS' sets WAS, closed: write what it changed on each dataset and say what was done.
            if ~isvalid(B); return; end
            B.VariableWindow = [];
            if isempty(r); return; end
            changed = reshape(logical(r.changed), 1, []);
            [failed, added] = B.writeVariables(keys(changed), reshape(r.sets(changed), [], 1), was(changed), reshape(r.renamed(changed), [], 1));
            if ~isempty(failed)
                B.setStatus("Variables not written: " + strjoin(failed, "; "), true);
                return
            end
            [~, loc] = ismember(keys(changed), B.Datasets.key);
            B.setStatus(VariableDialog.describe(added, reshape(B.Datasets.name(loc), 1, [])));
        end

        function [s, why] = manifestVariables(B, key)
            %manifestVariables  Dataset KEY's variables as its manifest holds them now; the scan's when it cannot be read (WHY says why, else "").
            why = "";
            s = B.Datasets.varSet{find(B.Datasets.key == key, 1)};
            i = B.Runner.index(key);
            if i == 0; return; end
            out = B.Runner.Outputs(i);
            file = out.ManifestFile;   % string.empty when there is none
            if ~isempty(file) && file(1) ~= ""
                [m, why] = EphysDataset.readManifest(file(1));
                if why ~= ""; return; end   % writeVariables then writes nothing
                s = struct();
                if isfield(m, 'variables'); s = DatasetVariables.parse(m.variables); end
            elseif ~isempty(out.Dataset)
                s = out.Dataset.Variables;
            end
        end

        function [failed, added] = writeVariables(B, keys, sets, was, renamed)
            %writeVariables  Write what was changed on each dataset (KEYS(j): from WAS{j} to SETS{j}, renames RENAMED{j}) to its manifest; Datasets, the table and loaded sources follow.
            %   The other variables stay as the manifest holds them now, so an
            %   edit made elsewhere since the scan is kept (VariableDialog.mergeEdits).
            %   The target is the manifest in effect (DatasetOutputs.ManifestFile),
            %   else the dataset itself when the outputs know it
            %   (writeManifestVariables writes it a manifest). FAILED holds a
            %   line per dataset not written, "<name>: <why>"; the others are
            %   written. ADDED is a cell, the history rows each write added.
            %   OnChange gets "variables" when any was.
            failed = strings(0, 1);
            added = cell(1, numel(keys));
            wrote = false;
            for j = 1:numel(keys)
                added{j} = DatasetVariables.emptyHistory();
                k = find(B.Datasets.key == keys(j), 1);
                if isempty(k)
                    failed(end+1, 1) = keys(j) + ": not in the scan"; %#ok<AGROW>
                    continue
                end
                try
                    i = B.Runner.index(keys(j));
                    if i == 0
                        error('EphysDatasetBrowser:NoDataset', 'not in the scan');
                    end
                    out = B.Runner.Outputs(i);
                    target = out.ManifestFile;   % string.empty when there is none
                    if ~isempty(target) && target(1) ~= ""
                        target = target(1);
                    elseif ~isempty(out.Dataset)
                        target = out.Dataset;
                    else
                        error('EphysDatasetBrowser:NoManifest', 'no manifest');
                    end
                    [held, why] = B.manifestVariables(keys(j));
                    if why ~= ""   % the scan's set is not merged onto: written, it would undo what was changed since
                        error('EphysDatasetBrowser:UnreadableManifest', 'cannot read %s: %s', target, why);
                    end
                    new = VariableDialog.mergeEdits(held, was{j}, sets{j}, renamed{j});
                    [s, added{j}] = writeManifestVariables(target, Set=new, Renamed=renamed{j});
                catch ME
                    failed(end+1, 1) = B.Datasets.name(k) + ": " + string(ME.message); %#ok<AGROW>
                    continue
                end
                if ~isempty(added{j}); wrote = true; end
                B.Datasets.varSet{k} = s;   % with nothing written too: the manifest may hold newer ones
                B.Datasets.variables(k) = DatasetVariables.toText(s);
                out.clearCache("manifest");   % its manifest (CacheData) is read again; the loaded data stay
                S = B.Runner.Sources;   % a source loaded already: its variables too
                if ~isempty(S) && isKey(S, char(keys(j)))
                    src = S(char(keys(j)));
                    src.variables = DatasetVariables.values(s);
                    src.variableInfo = DatasetVariables.info(s);
                    S(char(keys(j))) = src;
                end
            end
            B.refreshTable();
            if wrote; B.changed("variables"); end
        end

        function onEditTagsTicked(B)
            %onEditTagsTicked  The right-click menu's Edit tags (ticked)...: the tag dialog on the ticked datasets.
            keys = B.tickedKeys();
            if isempty(keys)
                error('EphysDatasetBrowser:NoneTicked', 'Tick at least one dataset to tag.');
            end
            B.editTags(keys);
        end

        function onTagsDone(B, keys, r)
            %onTagsDone  The tag dialog closed: write the new sets (KEYS(k) gets R.sets{k} where R.applied(k)) and say what was done.
            if ~isvalid(B); return; end
            dlg = B.TagWindow;
            if ~isempty(dlg) && isvalid(dlg); B.TagPolicy = dlg.Policy; end   % chosen even when canceled
            B.TagWindow = [];
            if isempty(r); return; end
            applied = reshape(logical(r.applied), 1, []);
            failed = B.writeTags(keys(applied), reshape(r.sets(applied), [], 1));
            if ~isempty(failed)
                B.setStatus("Tags not written: " + strjoin(failed, "; "), true);
                return
            end
            [~, loc] = ismember(keys, B.Datasets.key);
            [text, detail] = TagDialog.describe(r, reshape(B.Datasets.name(loc), 1, []));
            if detail ~= ""; text = text + " For the rest, " + detail; end
            B.setStatus(text);
        end

        function failed = writeTags(B, keys, sets)
            %writeTags  Write each dataset's new tag set (KEYS(j) gets SETS{j}) to its manifest; Datasets, the table and loaded sources follow.
            %   The target is the manifest in effect (DatasetOutputs.ManifestFile),
            %   else the dataset itself when the outputs know it
            %   (writeManifestTags writes it a manifest). A set equal to the
            %   dataset's is not written. FAILED holds a line per dataset not
            %   written, "<name>: <why>"; the others are written. OnChange
            %   gets "tags" when any was.
            failed = strings(0, 1);
            wrote = false;
            for j = 1:numel(keys)
                k = find(B.Datasets.key == keys(j), 1);
                if isempty(k)
                    failed(end+1, 1) = keys(j) + ": not in the scan"; %#ok<AGROW>
                    continue
                end
                try
                    if isequal(TagSet.require(sets{j}), TagSet.require(B.Datasets.tagSet{k}))
                        continue   % unchanged (an Add of a tag it has): its manifest, and so its stamp, stay
                    end
                    i = B.Runner.index(keys(j));
                    if i == 0
                        error('EphysDatasetBrowser:NoDataset', 'not in the scan');
                    end
                    out = B.Runner.Outputs(i);
                    target = out.ManifestFile;   % string.empty when there is none
                    if ~isempty(target) && target(1) ~= ""
                        target = target(1);
                    elseif ~isempty(out.Dataset)
                        target = out.Dataset;
                    else
                        error('EphysDatasetBrowser:NoManifest', 'no manifest');
                    end
                    t = writeManifestTags(target, sets{j});
                catch ME
                    failed(end+1, 1) = B.Datasets.name(k) + ": " + string(ME.message); %#ok<AGROW>
                    continue
                end
                wrote = true;
                B.Datasets.tagSet{k} = t;
                B.Datasets.tags(k) = TagSet.toText(t, TagSet.ExportDelimiter);
                out.clearCache("manifest");   % its manifest (CacheData) is read again; the loaded data stay
                S = B.Runner.Sources;   % a source loaded already: its tags too
                if ~isempty(S) && isKey(S, char(keys(j)))
                    src = S(char(keys(j)));
                    src.tags = t;
                    S(char(keys(j))) = src;
                end
            end
            B.refreshTable();
            if wrote; B.changed("tags"); end
        end

        function keys = selectedRowKeys(B)
            %selectedRowKeys  The datasets of the rows selected in the table, in its order; none without a window.
            %   Selection is [row column] per selected cell, rows of Data
            %   (not of a header sort's order), mapped through Idx.
            keys = strings(0, 1);
            if ~B.uiOk(); return; end
            T = B.Ctl.Table.Data;
            sel = B.Ctl.Table.Selection;
            if isempty(sel) || ~istable(T) || height(T) == 0; return; end
            rows = unique(sel(:, 1));
            rows = rows(rows >= 1 & rows <= height(T));
            keys = B.Datasets.key(T.Idx(rows));
        end

        function onFormEdit(B, name)
            %onFormEdit  Merge one control's value into the settings and check them; undo it when they do not fit.
            if isfield(B.Ctl.Align, name); B.onAlignEdit(); return; end
            try
                if name == "Data"
                    v = B.DataItems([B.Ctl.Data.Value]);   % the kinds ticked, in the boxes' order
                elseif name == "Classes"
                    v = EphysAnalysisConfig.UnitClasses([B.Ctl.Classes.Value]);   % the classes ticked
                else
                    v = B.Ctl.(name).Value;
                end
                S = B.applyControl(B.SettingsS, name, v);
                B.setSettings(S, true);
                B.setStatus("");
            catch ME
                B.refreshForm();
                B.setStatus("Not applied: " + string(ME.message), true);
            end
        end

        function onDefinitionPick(B, evt)
            %onDefinitionPick  A name picked from the drop-down is applied; a typed one waits for + (it may be new).
            name = strtrim(string(evt.Value));
            B.DefinitionName = name;
            B.DefinitionTyped = evt.Edited && name ~= "";
            if evt.Edited || ~ismember(name, string([B.Definitions.name]))
                B.refreshDefinitions();
                return
            end
            try
                B.useDefinition(name);
            catch ME
                B.refreshForm();
                B.refreshDefinitions();
                B.setStatus("Not applied: " + string(ME.message), true);
            end
        end

        function onDefinitionAdd(B)
            %onDefinitionAdd  The + button: a new definition, or the settings under a name typed in the box.
            %   The name of a definition picked (or followed) is not reused,
            %   so + after changing the settings adds one beside it.
            name = strtrim(string(B.Ctl.DefList.Value));
            if ~B.DefinitionTyped && ismember(name, string([B.Definitions.name])); name = ""; end
            B.addDefinition(name);
        end

        function tf = isCurrent(B, d)
            %isCurrent  Definition D's event, window and trials are the settings' (as their cache identity's text).
            tf = DatasetRuns.idText(struct('ref', d.ref, 'window', d.window, 'selection', d.selection)) == ...
                DatasetRuns.idText(struct('ref', B.SettingsS.ref, 'window', B.SettingsS.window, 'selection', B.SettingsS.selection));
        end

        function k = definitionIndex(B, name)
            k = find(string([B.Definitions.name]) == strtrim(string(name)), 1);
            if isempty(k)
                error('EphysDatasetBrowser:NoDefinition', 'No event & trial definition "%s".', string(name));
            end
        end

        function onProbePick(B, channels, shanks)
            %onProbePick  The probe's picks (or All: both blank) into the settings of the data computed; undone when they do not fit.
            try
                S = withPick(withPick(B.SettingsS, "channels", channels), "shanks", shanks);
                B.setSettings(S, true);
                pick = pickOf(B.SettingsS);
                say = @(v, all) ternary(isempty(v), all, numbersText(v));
                B.setStatus("Computed with shanks " + say(pick.shanks, "all") + ", channels " + say(pick.channels, "all") + ".");
            catch ME
                B.refreshForm();
                B.setStatus("Not applied: " + string(ME.message), true);
            end
        end

        function S = applyControl(~, S, name, v)
            %applyControl  S with control NAME's value V put in its field (the other fields as they were).
            if name == "Data"   % the kinds: none ticked is refused by the check
                S.data = reshape(string(v), 1, []);
                sig = S.data(~ismember(S.data, ["units" "detected"]));
                if ~isempty(sig) && all(sig == "CSD"); S.signal.magnitude = false; end   % (AUX's, its box off now): never the CSD's
                return
            end
            if name == "Classes"; S.units.classes = classesTicked(v, S.units.classes); return; end
            if iscell(v); v = v{1}; end
            num = @(t, what) parseNumbers(t, what, ErrorId="EphysDatasetBrowser:BadValue");   % a number field typed
            switch name
                case "Normalize"; S.normalize.method = string(v);
                case "NormBaseline"; S.normalize.baseline = num(v, "Normalize baseline");
                case "NormScope"; S.normalize.scope = string(v);
                case "Merge";    S.units.merge.enabled = logical(v);
                case "Shanks";   S = withPick(S, "shanks", num(v, "Shanks"));
                case "Channels"; S = withPick(S, "channels", num(v, "Channels"));
                case "Measure";  S.measure = string(v);
                case "Bin";      S.binSec = double(v) / 1000;   % the form is in ms
                case "Baseline"; S.baseline = num(v, "auROC baseline");
                case "SigBaseline"; S.signal.baseline = num(v, "Baseline");
                case "Statistic"; S.signal.statistic = string(v);
                case {"Detrend", "Rectify", "Magnitude"}; S.signal.(lower(name)) = logical(v);
                case "KeepEpochs"; S.keepEpochs = logical(v);
                otherwise
                    error('EphysDatasetBrowser:BadValue', 'No form control "%s".', name);
            end
        end

        % --- state -----------------------------------------------------------------------------------
        function setSettings(B, S, announce)
            %setSettings  Check S (epochMatrixSettings) and take it: the form, the Cached column, the summary.
            B.takeSettings(epochMatrixSettings(S));
            renormalized = B.renormalize();
            B.refreshForm();
            B.refreshDefinitions();
            B.refreshTable();
            B.refreshSummary();
            B.refreshEpochs();
            B.refreshGroupCounts();
            B.refreshProbe();
            if renormalized; B.refreshRasters(); end
            if announce; B.changed("settings"); end
            if renormalized; B.changed("result"); end
        end

        function tf = renormalize(B)
            %renormalize  Results of these settings but for normalize: each normalized again in place (nothing computed).
            R = B.Result;
            tf = ~isempty(R) && B.ResultIdText == B.IdText && ~sameNormalize(R.settings, B.SettingsS);
            if ~tf; return; end
            for f = string(fieldnames(B.Results)).'
                B.Results.(f) = epochMatrixNormalize(B.Results.(f), B.SettingsS.normalize);
            end
        end

        function takeSettings(B, S)
            %takeSettings  S (checked) as Settings, with each kind's cache identity and parts' name (epochMatrixSettings with Kind=).
            ids = struct();
            names = strings(1, numel(S.data));
            for k = 1:numel(S.data)
                [~, ids.(S.data(k)), names(k)] = epochMatrixSettings(S, Kind=S.data(k));
            end
            B.SettingsS = S;
            B.Ids = ids;
            B.IdText = DatasetRuns.idText(ids);
            B.PartNames = names;
        end

        function setTicks(B, keys)
            keys = unique(reshape(string(keys), [], 1), 'stable');
            D = B.Datasets;
            if height(D) > 0
                keys = [D.key(ismember(D.key, keys)); keys(~ismember(keys, D.key))];   % in the datasets' order
            end
            B.SelectedKeys = keys;
            B.HasTicks = true;
            B.refreshTable();
            B.refreshSummary();
            B.changed("ticks");
        end

        function setResults(B, Rs, stamps)
            %setResults  Rs (a result per kind, by kind) as Results, with their cache identity (to tell whether they are current).
            %   STAMPS (key, stamp) are the outputs' stamps Rs was computed
            %   from; without them (a result file's result) the kept parts'.
            if nargin < 3; stamps = B.partStamps(Rs); end
            B.Results = Rs;
            B.ResultStamps = stamps;
            B.ResultIdText = "";
            try
                ids = struct();
                for f = string(fieldnames(Rs)).'
                    [~, ids.(f)] = epochMatrixSettings(Rs.(f).settings);
                end
                B.ResultIdText = DatasetRuns.idText(ids);
            catch
            end
            B.refreshTable();
            B.refreshSummary();
            B.refreshRasters();
        end

        function T = partStamps(B, Rs)
            %partStamps  The outputs' stamps the results Rs were computed from, as Runs' parts hold them: a table, key and stamp.
            %   Only the parts of a result's settings and datasets that are no
            %   newer than the result (a newer one was computed after it). A
            %   dataset without such a part has no row: not known.
            T = B.ResultStamps([], :);
            E = B.Runs.Entries;
            if isempty(E); return; end
            for f = string(fieldnames(Rs)).'
                R = Rs.(f);
                try
                    [~, id, name] = epochMatrixSettings(R.settings);
                    k = [E.name] == name & [E.idText] == DatasetRuns.idText(id) & [E.created] <= R.created ...
                        & ismember([E.key], string(R.datasets.key));
                    if ~any(k); continue; end
                    T = [T; table([E(k).key].', [E(k).stamp].', 'VariableNames', {'key', 'stamp'})]; %#ok<AGROW>
                catch
                    % settings this version does not take, or a result without its time: not known
                end
            end
        end

        function s = nameOf(B, R)
            %nameOf  Result R's default name (R.name, ResultName): tags, event, trials and measure, as one identifier.
            %   The tags are the filter's (joined by "_", by "_or_" with
            %   TagMode "any"), else those every dataset of R holds; then the
            %   event the epochs are aligned to, the responses kept
            %   ("AllTrials" without any) and the measure.
            tags = string(TagSet.fromText(B.FilterS.Tags));
            joint = ternary(B.FilterS.TagMode == "any", "_or_", "_");
            if isempty(tags) && height(B.Datasets) > 0
                tags = string(TagSet.summarize(reshape(B.Datasets.tagSet(ismember(B.Datasets.key, R.keys)), 1, [])));
                joint = "_";
            end
            parts = [eventTrialsWords(R.labels.aligned, R.settings.selection), camelWords(R.labels.measure)];
            if ~isempty(tags); parts = [strjoin(tags, joint), parts]; end
            s = string(matlab.lang.makeValidName(char(strjoin(parts(parts ~= ""), "_"))));
        end

        function switchRoot(B, root)
            %switchRoot  Take another root: its own result file when ResultFile follows the root (the old root's is saved first).
            if B.DefaultFile; B.saveIfChanged(); end
            B.Root = root;
            if ~B.DefaultFile; return; end
            B.ResultFileS = EphysDatasetBrowser.defaultFile(root);
            B.Runner = [];
            B.LoadedData.clear();
            B.Datasets = EphysDatasetBrowser.emptyDatasets();
            B.takeRuns(DatasetRuns());
            B.Results = [];
            B.ResultIdText = "";
            B.ResultStamps = B.ResultStamps([], :);
            B.Sessions = [];
            B.SelectedKeys = strings(0, 1);
            B.HasTicks = false;
            B.SavedSig = "";
            if B.ResultFileS ~= "" && isfile(B.ResultFileS)
                B.restoreFile(B.ResultFileS, true);
            end
            B.refreshAll();
            B.refreshRasters();
        end

        function restoreFile(B, file, takeRoot)
            %restoreFile  Read a result file; TAKEROOT: also its root when B has none.
            try
                L = load(file);
                if ~(isfield(L, 'schema') && string(L.schema) == EphysDatasetBrowser.Schema && isfield(L, 'browser') ...
                        && isfield(L, 'version') && L.version <= EphysDatasetBrowser.Version)
                    error('EphysDatasetBrowser:BadResultFile', 'not a dataset-browser result file (schema "%s")', EphysDatasetBrowser.Schema);
                end
            catch ME
                warning('EphysDatasetBrowser:BadResultFile', 'Cannot restore from %s (%s): the defaults are used.', file, ME.message);
                return
            end
            s = L.browser;
            if isfield(s, 'namePattern') && string(s.namePattern) ~= ""; B.NamePattern = string(s.namePattern); end
            if isfield(s, 'outputRoot'); B.OutputRoot = string(s.outputRoot); end
            if isfield(s, 'recordings') && string(s.recordings) ~= ""; B.Recordings = string(s.recordings); end
            if takeRoot && B.Root == "" && isfield(s, 'root'); B.Root = string(s.root); end
            if isfield(s, 'ticked')
                B.SelectedKeys = unique(reshape(string(s.ticked), [], 1), 'stable');
                B.HasTicks = true;
            end
            if isfield(s, 'filter')
                try
                    B.FilterS = EphysDatasetBrowser.checkFilter(s.filter, EphysDatasetBrowser.noFilter());
                catch ME
                    warning('EphysDatasetBrowser:BadResultFile', '%s: the filter is not used (%s).', file, ME.message);
                end
            end
            if isfield(s, 'settings')
                try
                    B.takeSettings(epochMatrixSettings(s.settings));
                    if isfield(s, 'settingsFile'); B.SettingsFile = string(s.settingsFile); end
                catch ME
                    warning('EphysDatasetBrowser:BadResultFile', '%s: the settings are not used (%s).', file, ME.message);
                end
            end
            if isfield(s, 'definitions')
                B.Definitions = checkDefinitions(s.definitions, file);
                B.DefinitionName = "";
                B.DefinitionTyped = false;
                if isfield(s, 'definitionName'); B.DefinitionName = string(s.definitionName); end
            end
            if isfield(L, 'runs')
                try
                    B.takeRuns(DatasetRuns.fromStruct(L.runs));
                catch ME
                    warning('EphysDatasetBrowser:BadResultFile', '%s: the kept parts are not used (%s).', file, ME.message);
                end
            end
            if isfield(L, 'results') && isstruct(L.results) && isscalar(L.results) && ~isempty(fieldnames(L.results))
                Rs = struct();
                for f = string(fieldnames(L.results)).'
                    R = L.results.(f);
                    if ~(isstruct(R) && isscalar(R) && all(isfield(R, {'data', 'rows', 't', 'groupLabels', 'settings', 'datasets', 'keys'})))
                        warning('EphysDatasetBrowser:BadResultFile', '%s: the %s result is not used (it lacks fields).', file, f);
                        continue
                    end
                    try
                        R.labels = epochMatrixLabels(R);
                    catch ME
                        warning('EphysDatasetBrowser:BadResultFile', '%s: the %s result has no labels (%s).', file, f, ME.message);
                    end
                    Rs.(f) = B.restoreEpochs(R, file);
                end
                if ~isempty(fieldnames(Rs)); B.setResults(Rs); end
            end
            if file == B.ResultFileS; B.SavedSig = B.stateSig(); end
        end

        function R = restoreEpochs(B, R, file)
            %restoreEpochs  R.epochs again from the kept parts (save leaves them out of the result, as the parts hold them).
            %   The parts of R's datasets are assembled again (epochMatrix's
            %   assembly only) for their epochs. When a part is missing or of
            %   other settings, R.epochs stays [] with a warning.
            if ~isfield(R, 'epochs'); R.epochs = []; end
            if ~isempty(R.epochs) || ~(isfield(R.settings, 'keepEpochs') && isequal(R.settings.keepEpochs, true)); return; end
            try
                [S, ID, name] = epochMatrixSettings(R.settings);
                keys = string(R.datasets.key(ismember(R.datasets.key, R.keys)));
                st = B.Runs.status(name, keys, ID);
                if ~all(st == "current")
                    error('EphysDatasetBrowser:BadResultFile', 'the kept parts of %d dataset(s) are missing or of other settings', nnz(st ~= "current"));
                end
                parts = cell(numel(keys), 1);
                for k = 1:numel(keys)
                    parts{k} = B.Runs.value(name, keys(k), ID);
                    parts{k}.key = keys(k);
                end
                info = R.datasets(ismember(R.datasets.key, keys), {'key', 'name', 'subject', 'date'});
                A = epochMatrix(parts, S, Info=info);
                if height(A.rows) ~= height(R.rows)
                    error('EphysDatasetBrowser:BadResultFile', 'the kept parts give %d rows, the result %d', height(A.rows), height(R.rows));
                end
                R.epochs = A.epochs;
            catch ME
                warning('EphysDatasetBrowser:BadResultFile', '%s: the result''s epochs are not restored (%s); Compute again for them.', ...
                    file, ME.message);
            end
        end

        function s = browserState(B)
            s = struct('root', B.Root, 'outputRoot', B.OutputRoot, 'namePattern', B.NamePattern, ...
                'recordings', B.Recordings, 'ticked', B.SelectedKeys, 'filter', B.FilterS, 'settings', B.SettingsS, ...
                'settingsFile', B.SettingsFile, 'definitions', {B.Definitions}, 'definitionName', B.DefinitionName);
        end

        function sig = stateSig(B)
            %stateSig  The text of what the result file holds, to tell whether it changed.
            E = B.Runs.Entries;
            stamp = "";
            if ~isempty(E); stamp = string(max([E.created]), 'yyyy-MM-dd HH:mm:ss.SSS'); end
            created = "";
            if isstruct(B.Results)
                for f = string(fieldnames(B.Results)).'
                    R = B.Results.(f);
                    if isfield(R, 'created'); created = created + f + " " + string(R.created, 'yyyy-MM-dd HH:mm:ss.SSS') + ";"; end
                end
            end
            s = B.browserState();
            s.runs = sprintf('%d %s', numel(E), stamp);
            s.result = created;
            sig = DatasetRuns.idText(s);
        end

        function saveIfChanged(B)
            if B.ResultFileS == "" || ~B.HasTicks; return; end
            if B.stateSig() ~= B.SavedSig; B.save(); end
        end

        function afterRun(B, t0)
            %afterRun  After a compute or forEach: the table's Cached column; the result file when parts were added.
            E = B.Runs.Entries;
            if ~isempty(E) && any([E.created] >= t0)
                B.save();
            end
            B.refreshTable();
            B.refreshSummary();
            B.refreshCacheMenu();   % the memory the loaded data take
        end

        function noteRun(B, kind, T)
            %noteRun  Add what a run did to LastRun: one row per dataset of T (key, name, status, message, seconds; a result's datasets table also has nRows).
            if ~istable(T) || height(T) == 0; return; end
            n = height(T);
            rows = NaN(n, 1);
            if ismember('nRows', T.Properties.VariableNames); rows = double(T.nRows); end
            N = table(repmat(string(kind), n, 1), string(T.key), string(T.name), string(T.status), string(T.message), ...
                T.seconds, rows, 'VariableNames', {'kind', 'key', 'name', 'status', 'message', 'seconds', 'nRows'});
            if isempty(B.LastRun)
                B.LastRun = N;
            else
                B.LastRun = [B.LastRun; N];
            end
        end

        function recordFailures(B, kind, keys, T)
            %recordFailures  Remember which of KEYS failed in compute's run T for data KIND (the Cached column's "error").
            F = B.Failed;
            if ~isempty(F); F = F(~([F.kind] == kind & ismember([F.key], keys))); end
            if ~istable(T) || height(T) == 0 || ~isfield(B.Ids, kind); B.Failed = F; return; end
            id = DatasetRuns.idText(B.Ids.(kind));
            bad = T(T.status == "error", :);
            for k = 1:height(bad)
                F(end+1) = struct('kind', string(kind), 'key', string(bad.key(k)), 'stamp', B.stampOf(bad.key(k)), 'idText', id); %#ok<AGROW>
            end
            B.Failed = F;
        end

        function keys = failedKeys(B)
            %failedKeys  The keys of the datasets whose last compute failed with the current settings and outputs.
            keys = strings(0, 1);
            F = B.Failed;
            if isempty(F) || isempty(B.Datasets); return; end
            D = B.Datasets;
            for kind = B.SettingsS.data
                if ~isfield(B.Ids, kind); continue; end
                id = DatasetRuns.idText(B.Ids.(kind));
                for f = F([F.kind] == kind & [F.idText] == id)
                    i = find(D.key == f.key, 1);
                    if ~isempty(i) && D.stamp(i) == f.stamp; keys(end+1, 1) = f.key; end %#ok<AGROW>
                end
            end
        end

        function reportNotComputed(B)
            %reportNotComputed  Name the datasets the last run did not compute in the status line (red when one failed).
            s = B.notComputedText();
            if s == ""; return; end
            B.setStatus(s, any(B.LastRun.status == "error"));
        end

        function tookFile(B, file)
            %tookFile  FILE was loaded or saved: SettingsFile, its folder, the top of RecentSettings.
            [ok, a] = fileattrib(file);
            if ok; file = string(a.Name); end   % the full path of a relative one
            B.SettingsFile = file;
            B.SettingsFolder = string(fileparts(file));
            r = B.RecentSettings;
            r = [file; r(lower(r) ~= lower(file))];
            B.RecentSettings = r(1:min(B.MaxRecent, end));
            B.refreshFileMenu();
        end

        function setOnTopFrom(B, tf)
            B.OnTop = logical(tf);
        end

        function setAfterFrom(B, tf)
            B.ScriptAfterCompute = logical(tf);
            if tf
                B.setStatus("Compute runs " + scriptName(B.ScriptS) + " after.");
            else
                B.setStatus("Compute runs no script after.");
            end
        end

        function pickScriptFrom(B, file)
            if string(file) == ""; return; end
            B.Script = string(file);
        end

        function file = pickScript(B)
            %pickScript  A .m file from a dialog, starting in the folder of the last one added ("" when canceled).
            file = "";
            if ~B.uiOk() || B.Fig.Visible ~= "on"
                error('EphysDatasetBrowser:NoFile', 'Pass the script file.');
            end
            start0 = B.ScriptFolder;
            if start0 == "" || ~isfolder(start0); start0 = EphysDatasetBrowser.scriptsFolder(); end
            [f, p] = uigetfile({'*.m', 'MATLAB scripts (*.m)'}, "Add a post-processing script", char(start0 + filesep));
            if B.uiOk(); figure(B.Fig); end
            if isequal(f, 0); return; end
            file = string(fullfile(p, f));
        end

        function file = pickScriptFile(B)
            %pickScriptFile  A .m file to write (exportScript), named after the result when it is current ("" when canceled).
            file = "";
            start0 = B.ScriptFolder;
            if start0 == "" || ~isfolder(start0); start0 = string(pwd); end
            name = "compute_" + strjoin(B.SettingsS.data, "_");
            if B.ResultCurrent && B.ResultName ~= ""; name = "compute_" + B.ResultName; end
            [f, p] = uiputfile({'*.m', 'MATLAB script (*.m)'}, "Export compute script", char(fullfile(start0, name + ".m")));
            if B.uiOk(); figure(B.Fig); end
            if isequal(f, 0); return; end
            file = string(fullfile(p, f));
        end

        function readScriptPrefs(B, prefs)
            %readScriptPrefs  Scripts, Script, ScriptAfterCompute and the folder from the preferences.
            %   Scripts is every script of analysis\browser_scripts, found now,
            %   then the scripts added from elsewhere (the preference).
            d = dir(fullfile(EphysDatasetBrowser.scriptsFolder(), '*.m'));
            s = reshape(string({d.folder}) + filesep + string({d.name}), [], 1);
            if isfield(prefs, 'Scripts') && (iscellstr(prefs.Scripts) || isstring(prefs.Scripts))
                added = reshape(string(prefs.Scripts), [], 1);
                added = added(added ~= "" & ~EphysDatasetBrowser.isBundledScript(added));
                [~, first] = unique(lower(added), 'stable');
                s = [s; added(first)];
            end
            B.Scripts = s;
            if ~isempty(B.Scripts); B.ScriptS = B.Scripts(1); end
            if isfield(prefs, 'Script') && (ischar(prefs.Script) || isstring(prefs.Script))
                k = find(lower(B.Scripts) == lower(string(prefs.Script)), 1);
                if ~isempty(k); B.ScriptS = B.Scripts(k); end
            end
            if isfield(prefs, 'ScriptAfterCompute') && (islogical(prefs.ScriptAfterCompute) || isnumeric(prefs.ScriptAfterCompute)) ...
                    && isscalar(prefs.ScriptAfterCompute)
                B.AfterS = logical(prefs.ScriptAfterCompute);
            end
            if isfield(prefs, 'ScriptFolder'); B.ScriptFolder = string(prefs.ScriptFolder); end
        end

        function savePrefs(B)
            g = EphysDatasetBrowser.PrefGroup;
            try
                AppPrefs.setpref(g, "Root", char(B.Root));
                AppPrefs.setpref(g, "NamePattern", char(B.NamePattern));
                AppPrefs.setpref(g, "Sort", TableSort.toPref(B.Sort));
                AppPrefs.setpref(g, "SettingsFolder", char(B.SettingsFolder));
                AppPrefs.setpref(g, "RecentSettings", cellstr(B.RecentSettings));
                AppPrefs.setpref(g, "Workers", B.WorkersN);
                AppPrefs.setpref(g, "OnTop", B.OnTopS);
                AppPrefs.setpref(g, "Scripts", cellstr(B.Scripts(~EphysDatasetBrowser.isBundledScript(B.Scripts))));
                AppPrefs.setpref(g, "Script", char(B.ScriptS));
                AppPrefs.setpref(g, "ScriptAfterCompute", B.AfterS);
                AppPrefs.setpref(g, "ScriptFolder", char(B.ScriptFolder));
                AppPrefs.setpref(g, "Caching", B.Caching);
                if B.uiOk(); AppPrefs.setpref(g, "Position", B.Fig.Position); end
            catch
                % preferences are a convenience
            end
        end

        % --- caching ---------------------------------------------------------------------------------------
        function applyCaching(B, c)
            %applyCaching  Take the fields of C (some of Caching's): checked, then set (LoadedData, Runs' MaxIds, the menu).
            if ~(isstruct(c) && isscalar(c))
                error('EphysDatasetBrowser:BadValue', 'Caching must be a struct (fields %s).', strjoin(string(fieldnames(B.Caching)), ", "));
            end
            cc = B.Caching;
            for f = string(fieldnames(c)).'
                if ~isfield(cc, f)
                    error('EphysDatasetBrowser:BadValue', 'Caching has no field "%s" (it has %s).', f, strjoin(string(fieldnames(cc)), ", "));
                end
                v = c.(f);
                if f == "LimitGB"
                    if ~(isnumeric(v) && isscalar(v) && isfinite(v) && v > 0)
                        error('EphysDatasetBrowser:BadValue', 'Caching.LimitGB must be a number of GB above 0.');
                    end
                    cc.(f) = double(v);
                else
                    if ~((islogical(v) || isnumeric(v)) && isscalar(v) && ~isnan(double(v)))
                        error('EphysDatasetBrowser:BadValue', 'Caching.%s must be true or false.', f);
                    end
                    cc.(f) = logical(v);
                end
            end
            B.LoadedData.Spikes = cc.Spikes;   % false drops those data from what is held
            B.LoadedData.Signals = cc.Signals;
            B.LoadedData.LimitMB = 1024 * cc.LimitGB;   % lower: the datasets used least recently are freed
            B.CacheS = rmfield(cc, ["Spikes" "Signals" "LimitGB"]);
            B.Runs.MaxIds = ternary(cc.Earlier, EphysDatasetBrowser.EarlierSettings, 1);   % 1: only the current settings' results are kept
            B.refreshCacheMenu();
            if B.uiOk() && height(B.Datasets) > 0; B.refreshTable(); end
        end

        function takeRuns(B, runs)
            %takeRuns  RUNS as Runs, keeping as many settings' results per dataset as Caching.Earlier asks.
            B.Runs = runs;
            B.Runs.MaxIds = ternary(B.CacheS.Earlier, EphysDatasetBrowser.EarlierSettings, 1);
        end

        function tf = keeps(B, situation)
            %keeps  The runs of SITUATION ("Compute", "RawData", "Scripts") keep the data they load.
            tf = B.CacheS.(situation) && (B.LoadedData.Spikes || B.LoadedData.Signals);
        end

        function fn = releaseFcn(B, situation)
            %releaseFcn  The ReleaseFcn of a run of SITUATION: LoadedData keeps what it loaded (or only what it held).
            C = B.LoadedData;
            keep = B.keeps(situation);
            fn = @(src) C.release(src, keep);
        end

        function fn = localFcn(B, situation)
            %localFcn  The LocalFcn of a run of SITUATION with Workers: a dataset held here is computed here, and with Here the others while the data fit.
            C = B.LoadedData;
            fill = B.CacheS.Here && B.keeps(situation);
            fn = @(key) C.holds(key) || (fill && C.hasRoom());
        end

        function keepLoaded(B, r, D)
            %keepLoaded  A new scan's runner R and datasets D: the unchanged datasets' loaded data (and sources) move to R.
            %   The data stay when the dataset's files but its manifest are the
            %   same (a tag edit keeps them); a source, only when the stamps
            %   are equal. Another root, pattern or recordings mode frees all.
            old = B.Runner;
            oldD = B.Datasets;
            if isempty(old) || height(oldD) == 0
                B.LoadedData.clear();
                return
            end
            a = old.Config.Source;
            b = r.Config.Source;
            if ~(EphysDatasetBrowser.sameRoot(a.Root, b.Root) && string(a.OutputRoot) == string(b.OutputRoot) ...
                    && string(a.NamePattern) == string(b.NamePattern) && string(a.Recordings) == string(b.Recordings))
                B.LoadedData.clear();
                return
            end
            [tf, loc] = ismember(D.key, oldD.key);
            same = false(height(D), 1);
            dataSame = same;
            same(tf) = D.stamp(tf) == oldD.stamp(loc(tf));
            dataSame(tf) = EphysDatasetBrowser.dataStamp(D.stamp(tf)) == EphysDatasetBrowser.dataStamp(oldD.stamp(loc(tf)));
            B.LoadedData.adopt(r, D.key(dataSame));
            S = old.Sources;
            N = r.Sources;   % a handle: the runner's own map
            for key = reshape(D.key(same), 1, [])
                k = r.index(key);
                if ~isKey(S, char(key)) || k == 0; continue; end
                src = S(char(key));
                src.outputs = r.Outputs(k);
                N(char(key)) = src;
            end
        end

        function refreshCacheMenu(B)
            %refreshCacheMenu  The Cache menu's checks and the memory the loaded data take.
            if ~B.uiOk() || ~isfield(B.Ctl, 'CacheItems'); return; end
            c = B.Caching;
            for f = string(fieldnames(B.Ctl.CacheItems)).'
                B.Ctl.CacheItems.(f).Checked = matlab.lang.OnOffSwitchState(c.(f));
            end
            items = B.Ctl.LimitMenu.Children;
            for i = 1:numel(items)
                items(i).Checked = matlab.lang.OnOffSwitchState(string(items(i).Tag) == "CacheLimit" + c.LimitGB);
            end
            B.Ctl.LimitMenu.Text = "Memory for loaded data (" + DatasetCache.sizeText(1024 * c.LimitGB) + ")";
            B.Ctl.CacheUsed.Text = "Loaded: " + B.LoadedData.summary();
            off = ~(c.Spikes || c.Signals);   % nothing is kept: the runs' choices do not apply
            for f = ["Compute" "RawData" "Scripts" "Here"]
                B.Ctl.CacheItems.(f).Enable = matlab.lang.OnOffSwitchState(~off);
            end
        end

        function onForgetAll(B)
            %onForgetAll  The Cache menu's Forget all computed results: ask first (Cancel is the default).
            AppDialog.alert(B.Fig, "Forget the computed results of every dataset, for every setting? " + ...
                "The next Compute reads and computes them all again.", "Forget all computed results", "Icon", "warning", ...
                "Options", ["Forget", "Cancel"], "DefaultOption", 2, "CancelOption", 2, ...
                "CloseFcn", @(~, evt) B.onForgetAnswer(string(evt.SelectedOption)));
        end

        function onForgetAnswer(B, answer)
            %onForgetAnswer  The button pressed in onForgetAll's question.
            if isvalid(B) && answer == "Forget"; B.uiRun(@() B.forgetAll()); end
        end

        function forgetAll(B)
            %forgetAll  Drop every kept result (Cache > Forget all computed results).
            n = numel(B.Runs.Entries);
            B.forget();
            B.setStatus(sprintf("Forgot %d kept result(s): the next Compute computes every dataset.", n));
        end

        % --- the progress strip's parts ------------------------------------------------------------------
        function setBar(B, f)
            %setBar  The bar: two weighted columns (setRunBar's drawing).
            w = round(1000 * min(max(f, 0), 1));
            if w <= 0
                B.Ctl.Bar.ColumnWidth = {0, '1x'};
            elseif w >= 1000
                B.Ctl.Bar.ColumnWidth = {'1x', 0};
            else
                B.Ctl.Bar.ColumnWidth = {sprintf('%dx', w), sprintf('%dx', 1000 - w)};
            end
        end

        function setBusyUI(B, tf)
            c = B.Ctl;
            for name = B.Controls
                if ~isfield(c, name); continue; end
                for h = reshape(c.(name), 1, [])   % Data is a box per kind; ProbePicker is no graphics object (no set)
                    if isvalid(h); h.Enable = ternary(tf, 'off', 'on'); end   % a uitable takes text only
                end
            end
            for h = struct2cell(c.Align).'
                if isprop(h{1}, 'Enable'); h{1}.Enable = ternary(tf, 'off', 'on'); end
            end
            c.Cancel.Enable = matlab.lang.OnOffSwitchState(tf);
            if ~tf; B.applyEnable(); end
        end

        function finishRun(B, message, full)
            %finishRun  End the strip's run: FULL fills the bar; the time taken; Busy off.
            el = 0;
            if ~isempty(B.RunStart); el = toc(B.RunStart); end
            timeText = "done in " + ProgressClock.durationText(el);
            B.Busy = false;
            behind = B.Splash.isOpen();
            if B.uiOk()
                if full; B.setBar(1); end
                B.Ctl.ProgMsg.Text = message;
                B.Ctl.ProgTime.Text = timeText;
                if ~behind   % the splash left the controls as built
                    B.setBusyUI(false);
                    drawnow limitrate
                end
            end
            if B.headless() && ~behind
                fprintf('%s: %s (%s)\n', B.RunTitle, message, timeText);
            end
        end

        function endRun(B, message)
            %endRun  A run that ends early (an error, a cancel): its bar stays, Busy off.
            if isvalid(B) && B.Busy; B.finishRun(string(message), false); end
        end

        function c = beginOwnRun(B)
            %beginOwnRun  Mark the strip's run as the browser's own until C is cleared (scan, compute, forEach).
            prev = B.OwnRun;
            B.OwnRun = true;
            c = onCleanup(@() B.endOwnRun(prev));
        end

        function endOwnRun(B, prev)
            if isvalid(B); B.OwnRun = prev; end
        end

        function s = stampOf(B, key)
            %stampOf  The stamp of dataset KEY's outputs at the last scan ("" for a key not listed).
            s = "";
            k = find(B.Datasets.key == string(key), 1);
            if ~isempty(k); s = B.Datasets.stamp(k); end
        end

        function scanProgress(B, f, m)
            B.progress(f, m);
            if B.CancelRequested || EphysDatasetBrowser.skipAsked(B.Splash)
                error('EphysAnalysisRunner:Canceled', 'The scan was canceled.');
            end
        end

        function D = readDatasets(B, r)
            %readDatasets  One row per dataset of the runner: which outputs it has, its subject, day, tags, variables and outputs' stamp.
            %   Subject and day come from runnerIdentity, as epochMatrix's R.rows.
            n = numel(r.Keys);
            names = reshape(r.Names, [], 1);
            keys = reshape(r.Keys, [], 1);
            [subject, date] = runnerIdentity(r, keys);
            [units, detected, behavior] = deal(false(n, 1));
            signals = strings(n, 1);
            tagSet = cell(n, 1);
            tags = strings(n, 1);
            varSet = cell(n, 1);
            variables = strings(n, 1);
            stamp = strings(n, 1);
            for k = 1:n
                B.scanProgress(0.5 + 0.5 * (k - 1) / max(n, 1), sprintf("Reading %d/%d: %s", k, n, names(k)));
                B.checkCancel();
                out = r.Outputs(k);
                [stamp(k), units(k)] = outputsStamp(out);   % its listing of the sorting folder is has("sorting")
                detected(k) = out.has("spikes");
                behavior(k) = out.has("behavior");
                t = DatasetOutputs.SignalTypes;
                hasSig = arrayfun(@(s) out.has(s), t);
                signals(k) = strjoin(t(hasSig), " ");
                tagSet{k} = outputTags(out);
                tags(k) = TagSet.toText(tagSet{k}, TagSet.ExportDelimiter);
                varSet{k} = outputVariables(out);
                variables(k) = DatasetVariables.toText(varSet{k});
            end
            D = table(keys, names, subject, date, tags, tagSet, variables, varSet, units, detected, behavior, signals, stamp, ...
                'VariableNames', {'key', 'name', 'subject', 'date', 'tags', 'tagSet', 'variables', 'varSet', 'units', 'detected', ...
                'behavior', 'signals', 'stamp'});
        end

        % --- helpers ----------------------------------------------------------------------------------------
        function keep = filterKeep(B, D)
            if height(D) == 0; keep = false(0, 1); return; end
            f = B.FilterS;
            text = D.name + " " + D.key + " " + D.subject + " " + D.tags + " " + D.variables;
            keep = datasetFilter(D.subject, reshape(D.tagSet, [], 1), Subjects=f.Subjects, ExcludeSubjects=f.ExcludeSubjects, ...
                Tags=f.Tags, TagMode=f.TagMode, ExcludeTags=f.ExcludeTags, Search=f.Search, Text=text);
        end

        function keys = keysOf(B, keys)
            %keysOf  Dataset keys of KEYS (keys, names or indices of Datasets); unknown ones raise UnknownDataset once scanned.
            D = B.Datasets;
            if isnumeric(keys)
                if any(keys < 1 | keys > height(D) | keys ~= round(keys))
                    error('EphysDatasetBrowser:UnknownDataset', 'Dataset index out of range 1..%d.', height(D));
                end
                keys = D.key(keys(:));
                return
            end
            keys = reshape(string(keys), [], 1);
            if height(D) == 0; return; end
            for j = 1:numel(keys)
                if any(D.key == keys(j)); continue; end
                k = find(D.name == keys(j), 1);
                if isempty(k)
                    error('EphysDatasetBrowser:UnknownDataset', 'No dataset "%s".', keys(j));
                end
                keys(j) = D.key(k);
            end
        end

        function keys = tickedKeys(B)
            keys = B.Datasets.key(ismember(B.Datasets.key, B.SelectedKeys));
        end

        function I = info(B, keys)
            [~, loc] = ismember(keys, B.Datasets.key);
            I = B.Datasets(loc(loc > 0), {'key', 'name', 'subject', 'date', 'tags'});
            I = [I, DatasetVariables.columns(reshape(B.Datasets.varSet(loc(loc > 0)), 1, []))];   % a var_<name> column per variable
        end

        function key = listKey(B)
            key = "";
            D = B.Datasets;
            if isempty(B.Runner) || height(D) == 0; return; end
            if B.ListKey ~= "" && any(D.key == B.ListKey)
                key = B.ListKey;
            elseif ~isempty(B.tickedKeys())
                k = B.tickedKeys();
                key = k(1);
            else
                key = D.key(1);
            end
        end

        function needRunner(B)
            if isempty(B.Runner)
                error('EphysDatasetBrowser:NotScanned', 'Press Scan first, to list the project''s datasets (in a script: B.scan()).');
            end
        end

        function file = pickFile(B, how)
            file = "";
            if ~B.uiOk() || B.Fig.Visible ~= "on"
                error('EphysDatasetBrowser:NoFile', 'Pass the settings file.');
            end
            start0 = B.SettingsFolder;
            if start0 == "" || ~isfolder(start0); start0 = B.Root; end
            if start0 == "" || ~isfolder(start0); start0 = string(pwd); end
            if how == "get"
                [f, p] = uigetfile({'*.json', 'Settings (*.json)'}, "Load settings", char(start0));
            else
                name = "settings.json";
                if B.SettingsFile ~= ""; [~, n, e] = fileparts(B.SettingsFile); name = n + e; end
                [f, p] = uiputfile({'*.json', 'Settings (*.json)'}, "Save settings as", char(fullfile(start0, name)));
            end
            if B.uiOk(); figure(B.Fig); end
            if isequal(f, 0); return; end
            file = string(fullfile(p, f));
        end

        function tf = uiOk(B)
            tf = ~isempty(B.Fig) && isvalid(B.Fig);
        end

        function tf = headless(B)
            tf = ~B.uiOk() || B.Fig.Visible ~= "on";
        end

        function setStatus(B, text, isError)
            if nargin < 3; isError = false; end
            if ~B.uiOk(); return; end
            B.Ctl.Status.Text = string(text);
            B.Ctl.Status.FontColor = ternary(isError, B.ErrorColor, B.TextColor);
        end

        function say(B, msg)
            %say  epochMatrix's line per dataset: the status line.
            B.setStatus(string(msg));
        end

        % --- the event, window and trial-selection controls (AlignControls) -----------------------
        function onAlignEdit(B)
            %onAlignEdit  The event, window and selection the controls show into the settings, checked; undone when they do not fit.
            try
                S = B.SettingsS;
                [S.ref, S.window, S.selection] = AlignControls.read(B.Ctl.Align, S.ref, S.window, S.selection);
                B.setSettings(S, true);
                B.setStatus("");
            catch ME
                B.refreshForm();
                B.setStatus("Not applied: " + string(ME.message), true);
            end
        end

        function editSequence(B, holder, lineCtl, edgeCtl, done)
            %editSequence  The Event sequence window on HOLDER's steps, its lines from one dataset (fillLists).
            B.fillLists();
            B.closeSequenceDialog();
            B.SequenceDialog = AlignControls.editSequence(holder, lineCtl, edgeCtl, done);
        end

        function showFilterHelp(B)
            %showFilterHelp  What a trial filter can use, with the trial columns of the lists' dataset.
            src = [];
            key = B.listKey();
            if key ~= ""
                try
                    src = B.source(key);
                catch
                end
            end
            uialert(B.Fig, AlignControls.filterHelpText(src), "Trial filter", "Icon", "info");
        end

        function openHelp(B, page)
            %openHelp  Open a wiki page ("" = the front page) in the system browser.
            url = EphysDatasetBrowser.WikiURL;
            if page ~= ""; url = url + "/" + page; end
            if web(url, "-browser") ~= 0
                uialert(B.Fig, "Could not open a web browser. The page is at:" + newline + url, "Help");
                return
            end
            B.setStatus("Opened " + url + " in the browser.");
        end

        function about(B)
            %about  The About dialog (showAbout) with aboutText.
            showAbout(B.Fig, "EphysDatasetBrowser", B.aboutText());
        end

        function refreshEpochs(B)
            %refreshEpochs  Redraw the Epoch Diagram window, when open, with the settings and the lists' dataset.
            d = B.EpochWindow;
            if isempty(d) || ~isvalid(d) || ~d.isOpen(); return; end
            key = B.listKey();
            if key == ""; return; end
            try
                src = B.source(key);
            catch ME
                B.setStatus("Cannot read " + key + " for the epoch diagram: " + string(ME.message), true);
                return
            end
            S = B.SettingsS;
            d.update(src, S.ref, S.window, S.selection, Title=src.name);
        end

        function refreshGroupCounts(B)
            %refreshGroupCounts  Redraw the Epochs per group window, when open, with the settings and the lists' dataset.
            w = B.CountsWindow;
            if isempty(w) || ~isvalid(w) || ~w.isOpen(); return; end
            key = B.listKey();
            if key == ""; return; end
            try
                src = B.source(key);
            catch ME
                w.clear("Cannot read " + key + ": " + string(ME.message));
                B.setStatus("Cannot read " + key + " for the epochs per group: " + string(ME.message), true);
                return
            end
            S = B.SettingsS;
            w.update(src, S.ref, S.window, S.selection, Title=src.name);
        end

        function refreshProbe(B)
            %refreshProbe  The Channels tab, when shown: the probe of the lists' dataset drawn (read once per dataset), with a note.
            if ~B.uiOk() || B.Ctl.SettingsTabs.SelectedTab ~= B.Ctl.ProbeTab; return; end
            c = B.Ctl;
            if all(B.SettingsS.data == "AUX")
                if B.ProbeKey ~= "<AUX>"
                    c.Probe.setProbe([], "AUX has no probe");
                    B.showProbeNote("AUX has no probe: Channels are the AUX columns kept.");
                    B.ProbeKey = "<AUX>";   % no dataset's key
                end
                return
            end
            key = B.listKey();
            if key == ""
                if B.ProbeKey ~= "<none>"
                    c.Probe.setProbe([], "No dataset yet");
                    B.showProbeNote("Scan the root: the probe of the clicked row's dataset (else the first ticked) is drawn here.");
                    B.ProbeKey = "<none>";   % no dataset's key
                end
                return
            end
            if key == B.ProbeKey; return; end
            try
                src = B.source(key);
            catch ME
                c.Probe.setProbe([], "Cannot read " + key);
                B.setStatus("Cannot read " + key + " for the probe: " + string(ME.message), true);
                B.ProbeKey = "";
                return
            end
            S = B.SettingsS;
            pick = pickOf(S);
            c.Probe.select(pick.channels, pick.shanks);
            c.Probe.setProbe(src.probe, src.name + " has no probe map");
            Sites = c.Probe.Sites;
            if height(Sites) == 0
                B.showProbeNote(src.name + " has no probe map: type the shanks and channels.");
            else
                [~, C] = probeColumns(Sites.x, Sites.shank);
                B.showProbeNote(sprintf("%s: %d sites on %d shank(s). Click a site to pick or drop its channel, " + ...
                    "a shank to pick or drop the shank; filled sites are computed with.", src.name, height(Sites), numel(C.center)));
            end
            B.ProbeKey = key;
        end

        function showProbeNote(B, text)
            %showProbeNote  The Channels tab's note: TEXT (about the probe drawn; without it, the last one), after pickNote's when the picks differ.
            h = B.Ctl.ProbeNote;
            if nargin > 1; h.UserData = string(text); end
            t = [pickNote(B.SettingsS), string(h.UserData)];
            h.Text = strjoin(t(t ~= ""), newline);
        end

        function refreshRasters(B)
            %refreshRasters  Redraw the Trial rasters window, when open, with Result (its row kept when Result has it).
            w = B.RasterWindow;
            if isempty(w) || ~isvalid(w) || ~w.isOpen(); return; end
            if isempty(B.Result)
                w.update([]);
                w.clear("No result: press Compute.");
            else
                w.update(B.Result);
            end
        end

        function closeSequenceDialog(B)
            if ~isempty(B.SequenceDialog) && isvalid(B.SequenceDialog); delete(B.SequenceDialog); end
            B.SequenceDialog = [];
        end

        function closeWindows(B)
            %closeWindows  The Event sequence, Epoch Diagram, Epochs per group and Trial rasters windows and the tag dialog go (the dialog as canceled).
            B.closeSequenceDialog();
            d = B.EpochWindow;
            if ~isempty(d) && isvalid(d); d.close(); end
            B.EpochWindow = [];
            w = B.CountsWindow;
            if ~isempty(w) && isvalid(w); w.close(); end
            B.CountsWindow = [];
            w = B.RasterWindow;
            if ~isempty(w) && isvalid(w); w.close(); end
            B.RasterWindow = [];
            w = B.TagWindow;
            if ~isempty(w) && isvalid(w); w.cancel(); end
            B.TagWindow = [];
            w = B.VariableWindow;
            if ~isempty(w) && isvalid(w); w.cancel(); end
            B.VariableWindow = [];
            w = B.DownsampleWindow;
            if ~isempty(w) && isvalid(w); w.cancel(); end
            B.DownsampleWindow = [];
        end

        function changed(B, what)
            if isempty(B.OnChange); return; end
            try
                B.OnChange(B, string(what));
            catch ME
                warning('EphysDatasetBrowser:OnChange', 'OnChange(%s) failed: %s', what, ME.message);
            end
        end
    end

    methods (Static, Access = private)
        function s = lastCommit(folder, file)
            %lastCommit  "hash date subject" of the last commit that touched FILE (under FOLDER); "unknown" when git cannot tell.
            s = "unknown";
            try
                [st, out] = system(sprintf('git -C "%s" log -1 --format="%%h %%cs %%s" -- "%s"', folder, file));
                out = strtrim(string(out));
                if st == 0 && out ~= "" && ~contains(out, newline); s = out; end
            catch
            end
        end

        function D = emptyDatasets()
            D = table(strings(0, 1), strings(0, 1), strings(0, 1), NaT(0, 1), strings(0, 1), cell(0, 1), ...
                strings(0, 1), cell(0, 1), false(0, 1), false(0, 1), false(0, 1), strings(0, 1), strings(0, 1), 'VariableNames', ...
                {'key', 'name', 'subject', 'date', 'tags', 'tagSet', 'variables', 'varSet', 'units', 'detected', 'behavior', ...
                'signals', 'stamp'});
        end

        function c = defaultCaching()
            %defaultCaching  Caching's defaults but Spikes, Signals and LimitGB (LoadedData's): everything kept, but Raw Data's loads.
            c = struct('Results', true, 'Earlier', true, 'SaveResults', true, 'Compute', true, 'RawData', false, ...
                'Scripts', true, 'Here', true);
        end

        function gb = defaultLimitGB()
            %defaultLimitGB  The default memory for loaded data: a quarter of this machine's RAM, among LimitChoicesGB (4 when unknown).
            gb = 4;
            try
                [~, sys] = memory();
                quarter = sys.PhysicalMemory.Total / 4 / 2^30;
                choices = EphysDatasetBrowser.LimitChoicesGB;
                gb = max([choices(1), choices(choices <= quarter)]);
            catch
                % memory() is Windows-only
            end
        end

        function s = dataStamp(stamp)
            %dataStamp  A dataset's stamp (outputsStamp) without its manifest's line: what tells whether its data files changed.
            s = stamp;
            for k = 1:numel(stamp)
                L = splitlines(stamp(k));
                s(k) = strjoin(L(~startsWith(L, "manifest ")), newline);
            end
        end

        function tf = skipAsked(splash)
            %skipAsked  The startup window's "Skip scan" button was pressed (AppSplash.skipRequested, when it has one).
            tf = ~isempty(splash) && isvalid(splash) && splash.isActive() && ismethod(splash, 'skipRequested') && splash.skipRequested();
        end

        function colorRows(tbl, cached)
            %colorRows  Tint each row by its Cached text: green cached, yellow old, red skipped or error; others plain.
            %   A skipped or failed dataset's Cached cell is in red text too
            %   ("skipped: no sorted units", "error").
            removeStyle(tbl);
            bad = startsWith(cached, "skipped") | cached == "error";
            tint = {startsWith(cached, "✓"), [0.90 0.96 0.90]; cached == "old", [0.98 0.96 0.86]; bad, [0.97 0.89 0.89]};
            for k = 1:size(tint, 1)
                rows = find(tint{k, 1}).';
                if ~isempty(rows)
                    addStyle(tbl, uistyle("BackgroundColor", tint{k, 2}), "row", rows);
                end
            end
            col = find(strcmp(tbl.ColumnName, 'Cached'), 1);
            rows = reshape(find(bad), [], 1);
            if ~isempty(col) && ~isempty(rows)
                addStyle(tbl, uistyle("FontColor", EphysDatasetBrowser.ErrorColor, "FontWeight", "bold"), "cell", [rows, repmat(col, numel(rows), 1)]);
            end
        end

        function styleDetails(tbl, T)
            %styleDetails  The Details table: errors in red, skipped and no-rows datasets in dark amber.
            removeStyle(tbl);
            err = reshape(find(T.Status == "error"), [], 1);
            oth = reshape(find(ismember(T.Status, ["skipped" "no rows"])), [], 1);
            if ~isempty(err)
                addStyle(tbl, uistyle("FontColor", EphysDatasetBrowser.ErrorColor, "FontWeight", "bold"), "row", err.');
            end
            if ~isempty(oth)
                addStyle(tbl, uistyle("FontColor", [0.55 0.33 0]), "row", oth.');
            end
        end

        function L = settingsCode(S)
            %settingsCode  Lines "S = epochMatrixSettings([], ...);" with only what S changes from the defaults.
            %   A struct field (ref, window, selection, units, ...) lists only
            %   its subfields that differ (epochMatrixSettings merges them
            %   over the defaults); fields that do not apply to S.data are
            %   left out (the cache identity leaves them out too).
            lit = @EphysPipelineScript.literal;
            D = epochMatrixSettings(struct('data', S.data));   % the defaults for this data (units.source follows data)
            D.data = epochMatrixSettings().data;   % data itself is written unless it is the default
            skip = strings(1, 0);
            if ~any(~ismember(S.data, ["units" "detected"])); skip = "signal"; end
            if ~any(ismember(S.data, ["units" "detected"])); skip = ["units" "measure" "binSec" "baseline" "auroc"]; end
            args = strings(0, 1);
            for f = string(fieldnames(S)).'
                if ismember(f, skip) || isequaln(S.(f), D.(f)); continue; end
                v = S.(f);
                if isstruct(v) && isscalar(v)
                    parts = strings(1, 0);
                    for g = string(fieldnames(v)).'
                        if isfield(D.(f), g) && isequaln(v.(g), D.(f).(g)); continue; end   % unknown subfields: epochMatrixSettings raises them
                        w = v.(g);
                        if iscell(w) || (isstruct(w) && ~isscalar(w))
                            parts(end+1) = "'" + g + "', {" + lit(w) + "}"; %#ok<AGROW>
                        else
                            parts(end+1) = "'" + g + "', " + lit(w); %#ok<AGROW>
                        end
                    end
                    if isempty(parts); continue; end   % equal but for the fields' order
                    args(end+1, 1) = f + "=struct(" + strjoin(parts, ", ") + ")"; %#ok<AGROW>
                else
                    args(end+1, 1) = f + "=" + lit(v); %#ok<AGROW>
                end
            end
            if isempty(args)
                L = "S = epochMatrixSettings();";
            else
                L = ["S = epochMatrixSettings([], ..."; "    " + args(1:end-1) + ", ..."; "    " + args(end) + ");"];
            end
        end

        function f = noFilter()
            f = struct('Subjects', "",'ExcludeSubjects', "", 'Tags', "", 'TagMode', "any", 'ExcludeTags', "", 'Search', "");
        end

        function f = checkFilter(in, f)
            %checkFilter  F with the terms of IN (a struct of setFilter's options) put in, as text.
            if ~(isstruct(in) && isscalar(in))
                error('EphysDatasetBrowser:BadFilter', 'A filter is a struct of Subjects, ExcludeSubjects, Tags, TagMode, ExcludeTags and Search.');
            end
            names = string(fieldnames(EphysDatasetBrowser.noFilter())).';
            bad = setdiff(string(fieldnames(in)).', names);
            if ~isempty(bad)
                error('EphysDatasetBrowser:BadFilter', 'Unknown filter field(s): %s.', strjoin(bad, ", "));
            end
            for n = string(fieldnames(in)).'
                v = in.(n);
                if isempty(v); v = ""; end
                v = strjoin(reshape(string(v), 1, []), ", ");
                v = strtrim(v);
                if v == "(any)"; v = ""; end
                if n == "TagMode"
                    v = lower(v);
                    if v == ""; v = "any"; end
                    if ~ismember(v, ["any" "all"])
                        error('EphysDatasetBrowser:BadFilter', 'TagMode must be "any" or "all" (got "%s").', v);
                    end
                end
                f.(n) = v;
            end
        end

        function d = scriptsFolder()
            %scriptsFolder  analysis\browser_scripts: the post-processing scripts that come with the browser.
            d = string(fullfile(fileparts(mfilename('fullpath')), 'browser_scripts'));
        end

        function tf = isBundledScript(files)
            %isBundledScript  True for each file in scriptsFolder itself (always listed, never removed).
            folders = strings(size(files));
            for k = 1:numel(files); folders(k) = fileparts(files(k)); end
            tf = lower(folders) == lower(EphysDatasetBrowser.scriptsFolder());
        end

        function file = defaultFile(root)
            %defaultFile  <ROOT>\EphysDatasetBrowser_results.mat, or the file of the name before the rename when only it exists.
            file = "";
            if root == ""; return; end
            file = string(fullfile(root, "EphysDatasetBrowser_results.mat"));
            legacy = string(fullfile(root, "DatasetBrowser_results.mat"));
            if ~isfile(file) && isfile(legacy); file = legacy; end
        end

        function tf = sameRoot(a, b)
            %sameRoot  A and B name one folder: / or \, a trailing separator and (on Windows) case ignored.
            a = regexprep(strrep(strtrim(string(a)), "/", "\"), "\\+$", "");
            b = regexprep(strrep(strtrim(string(b)), "/", "\"), "\\+$", "");
            if ispc; a = lower(a); b = lower(b); end
            tf = a == b;
        end

        function n = openPoolWorkers()
            %openPoolWorkers  Workers of the open process pool (0 when none is open or the toolbox is missing).
            n = 0;
            try
                if ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox')
                    p = gcp('nocreate');
                    if isa(p, 'parallel.ProcessPool'); n = p.NumWorkers; end
                end
            catch
            end
        end

        function p = readPrefs()
            %readPrefs  The preference group, or the group of the name before the rename when the group is not saved yet.
            p = struct();
            try
                if AppPrefs.ispref(EphysDatasetBrowser.PrefGroup)
                    p = AppPrefs.getpref(EphysDatasetBrowser.PrefGroup);
                elseif AppPrefs.ispref(EphysDatasetBrowser.LegacyPrefGroup)
                    p = AppPrefs.getpref(EphysDatasetBrowser.LegacyPrefGroup);
                    % the bundled scripts were renamed too (S_DatasetBrowser* -> S_EphysDatasetBrowser*)
                    if isfield(p, 'Script') && (ischar(p.Script) || isstring(p.Script))
                        p.Script = regexprep(string(p.Script), "S_DatasetBrowser(?=\w*\.m$)", "S_EphysDatasetBrowser");
                    end
                end
            catch
            end
            if ~isstruct(p); p = struct(); end
        end
    end
end


function [steps, weights] = startupSteps()
%startupSteps  The constructor's steps on the splash (AppSplash) and the seconds each takes (measured warm).
%   "scan" is the root's scan (its progress fills the step); "show" is the
%   hidden window's first draw, the longest part.
S = { ...
    "settings", 0.2; "window", 2.3; "restore", 0.2; "scan", 3.0; "show", 6.0};
steps = [S{:, 1}];
weights = [S{:, 2}];
end


function r = row(parent, widths)
%row  A one-row grid of WIDTHS in the next row of PARENT.
r = uigridlayout(parent, [1 numel(widths)], "ColumnWidth", widths, "RowHeight", {'1x'}, "Padding", [0 0 0 0], "ColumnSpacing", 6);
end


function h = place(h, r, c)
%place  Put H in row R, column(s) C of its grid.
h.Layout.Row = r;
h.Layout.Column = c;
end


function syncItems(dd, inUse)
%syncItems  A filter drop-down lists '(any)' and the values IN USE; its value (picked or typed) stays.
v = dd.Value;
dd.Items = [{'(any)'}, cellstr(reshape(string(inUse), 1, []))];
dd.Value = v;
end


function setDrop(dd, text)
%setDrop  A filter drop-down's value: TEXT, or '(any)' when blank.
if text == ""; text = "(any)"; end
dd.Value = char(text);
end


function tf = sameNormalize(a, b)
%sameNormalize  Settings A and B normalize alike (A from a result that may predate normalize).
tf = isfield(a, 'normalize') && isequal(a.normalize, b.normalize);
end


function f = fullPath(f)
%fullPath  F's full path (a relative one from the current folder); F as given when it does not exist.
f = string(f);
[ok, a] = fileattrib(f);
if ok; f = string(a.Name); end
end


function n = scriptName(f)
%scriptName  The scripts' names: the files' names without folder or .m.
n = regexprep(regexprep(string(f), '^.*[\\/]', ''), '\.[mM]$', '');
end


function p = pickOf(S)
%pickOf  The shanks and channels the settings S compute with: units' for units and detected, signal's for a signal.
%   With several kinds, the first probe kind's (AUX, which has no probe, only when it is the only kind).
probe = S.data(S.data ~= "AUX");
if ~isempty(probe) && ismember(probe(1), ["units" "detected"])
    p = struct('shanks', S.units.shanks, 'channels', S.units.channels);
else
    p = struct('shanks', S.signal.shanks, 'channels', S.signal.channels);
end
end


function t = pickNote(S)
%pickNote  What the Channels tab says when the spikes and the probe signals ticked have picks of their own ("" when they are one pick).
%   The picks were made with other Data ticked: the fields show only the
%   first kind's (pickOf), and each kind is computed with its own.
t = "";
isSpike = ismember(S.data, ["units" "detected"]);
isSignal = ~isSpike & S.data ~= "AUX";
if ~any(isSpike) || ~any(isSignal); return; end
same = @(a, b) isequal(unique(a(:)), unique(b(:)));
if same(S.units.shanks, S.signal.shanks) && same(S.units.channels, S.signal.channels); return; end
say = @(v) ternary(isempty(v), "all", numbersText(v));
pick = @(kinds, p) strjoin(kinds, ", ") + ": shanks " + say(p.shanks) + ", channels " + say(p.channels) + ".";
t = "The picks differ. " + pick(S.data(isSpike), S.units) + " " + pick(S.data(isSignal), S.signal) + ...
    " The fields show the first one's; a field you edit, or a click on the probe, then applies to all.";
end


function S = withPick(S, field, v)
%withPick  S with FIELD ("shanks" | "channels") of the data computed set to V: units' and the probe signal's, one pick for all.
%   AUX alone: its columns (signal's); among other kinds AUX takes all its
%   columns (epochMatrixSettings' Kind), so the pick is the probe's.
isSpike = ismember(S.data, ["units" "detected"]);
if any(isSpike); S.units.(field) = v; end
if any(~isSpike & S.data ~= "AUX") || all(S.data == "AUX"); S.signal.(field) = v; end
end


function c = classesTicked(ticked, current)
%classesTicked  units.classes from the Unit classes boxes TICKED, keeping the CURRENT classes that have no box.
%   None ticked, or every box, is every class (string.empty(1, 0)), which
%   holds the classes without a box too; otherwise the boxes ticked and,
%   after them, the CURRENT classes the boxes do not offer.
offered = EphysAnalysisConfig.UnitClasses;
ticked = offered(ismember(offered, string(ticked)));
if isempty(ticked) || numel(ticked) == numel(offered)
    c = string.empty(1, 0);
    return
end
current = reshape(string(current), 1, []);
c = [ticked, unique(current(~ismember(current, offered)), "stable")];
end


function [shown, extra] = classBoxes(classes, ticked)
%classBoxes  The Unit classes boxes' values for units.classes CLASSES, and the classes that have no box.
%   Every class (CLASSES empty) shows as no box ticked, or as every box
%   when the boxes (TICKED, their values now) are all ticked already.
offered = EphysAnalysisConfig.UnitClasses;
classes = reshape(string(classes), 1, []);
shown = ismember(offered, classes);
if isempty(classes) && all(ticked); shown(:) = true; end
extra = unique(classes(~ismember(classes, offered)), "stable");
end


function s = camelWords(text)
%camelWords  Words run together, each after the first capitalized: "Stim onset" -> "StimOnset", "Hit or Miss" -> "HitOrMiss".
w = regexp(string(text), '[A-Za-z0-9]+', 'match');
for k = 2:numel(w); w(k) = upper(extractBefore(w(k), 2)) + extractAfter(w(k), 1); end
s = strjoin(w, "");
end


function w = eventTrialsWords(aligned, selection)
%eventTrialsWords  ResultName's event and trials parts: ["StimOnset" "Hit"], ["TrialOnset" "AllTrials"].
trials = "AllTrials";
if ~isempty(selection.response); trials = strjoin(selection.response, " or "); end
w = [camelWords(aligned), camelWords(trials)];
end


function s = definitionName(S)
%definitionName  A definition's default name: the event and trials of ResultName, one identifier ("StimOnset_Hit").
S.data = S.data(1);   % the labels are one kind's; the event and trials are every kind's
L = epochMatrixLabels(struct('settings', S, 'valueUnits', "", 'groupLabels', zeros(0, 1)));
w = eventTrialsWords(L.aligned, S.selection);
s = string(matlab.lang.makeValidName(char(strjoin(w(w ~= ""), "_"))));
end


function D = fileDefinitions(file)
%fileDefinitions  The definitions a settings file holds (none without "definitions").
s = readJsonFile(file);
D = checkDefinitions([], file);
if isstruct(s) && isfield(s, 'definitions'); D = checkDefinitions(s.definitions, file); end
end


function D = checkDefinitions(in, file)
%checkDefinitions  IN (a struct array, or a cell of structs: JSON) as Definitions, each checked.
%   A definition without a name, of a name taken before, or whose ref,
%   window or selection epochMatrixSettings rejects (over the defaults) is
%   left out with the warning EphysDatasetBrowser:BadDefinition.
D = reshape(struct('name', {}, 'ref', {}, 'window', {}, 'selection', {}), 0, 1);
if isstruct(in); in = num2cell(in); end
if ~iscell(in); return; end
for k = 1:numel(in)
    d = in{k};
    try
        if ~(isstruct(d) && isscalar(d) && all(isfield(d, {'name', 'ref', 'window', 'selection'})))
            error('EphysDatasetBrowser:BadDefinition', 'it needs name, ref, window and selection');
        end
        name = strtrim(string(d.name));
        if ~isscalar(name) || name == ""; error('EphysDatasetBrowser:BadDefinition', 'it has no name'); end
        if ismember(name, string([D.name])); error('EphysDatasetBrowser:BadDefinition', 'the name "%s" is taken', name); end
        C = epochMatrixSettings([], ref=d.ref, window=d.window, selection=d.selection);
        D(end+1, 1) = struct('name', name, 'ref', C.ref, 'window', C.window, 'selection', C.selection); %#ok<AGROW>
    catch ME
        warning('EphysDatasetBrowser:BadDefinition', '%s: definition %d is left out (%s).', file, k, ME.message);
    end
end
end


function v = ternary(c, a, b)
if c; v = a; else; v = b; end
end
