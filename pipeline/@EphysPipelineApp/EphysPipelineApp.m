classdef EphysPipelineApp < handle
    %EPHYSPIPELINEAPP  GUI for the config-driven ephys preprocessing pipeline.
    %   EphysPipelineApp edits one EphysPipelineConfig and runs it with
    %   EphysPipeline over an EphysProject. It duplicates none of their logic:
    %   scanning, metadata, reading, artifacts, sorting, derived signals, spike
    %   detection and the exports all happen in EphysDataset / EphysPipeline;
    %   the app only edits the config, chooses datasets, shows progress and
    %   keeps per-dataset associations (probe, exclusions, manual artifacts,
    %   sorted output, Epsych2 session) in each dataset's manifest.
    %
    %   Tabs, in workflow order
    %     Copy       find one subject's sessions on the source for a day or range,
    %                pair each recording (Intan RHX folder, Open Ephys GUI
    %                session) with its ePsych file by the times in their
    %                names (findCopySessions), pair a recording and an
    %                ePsych file picked by hand (pairCopySessions) or stitch
    %                several ePsych files of one recording
    %                (stitchCopySessions), preview and
    %                copy the ticked sessions to <destination>/<subject>/<recording
    %                folder> with verification and a manifest (copySessions),
    %                then open the copied sessions as the project. The copy
    %                runs in a detached engine (copy_engine.ps1) polled by a
    %                timer, so it never blocks the app, and an interrupted one
    %                is completed rather than restarted (IfExists="resume").
    %                Scheduled copy: a Windows task copies the new sessions
    %                of chosen subjects at an interval, with no MATLAB open
    %                (CopySchedule); the tab saves it and shows its last run
    %     Project    config name, project root / output root, dataset table
    %                (the Select column is the config's dataset selection),
    %                dataset tags (a Tags column, Tags..., a tag filter),
    %                dataset variables (a Variables column, Variables...:
    %                a grid of datasets x variables, every change logged
    %                in the manifest),
    %                a Tools panel that opens the active or the ticked
    %                datasets in the manifest viewer, the analysis app, phy
    %                or the file browser, Epsych2 behavior associations
    %     Trials     pair the trials (Epsych2 session or TDT epocs) in order
    %                with the trial digital line, per-line TTL polarity,
    %                resolve a trial / interval count mismatch by cutting
    %                from either end, approve the pairing
    %                (or auto approve the ones whose counts match), prefetch
    %                the digital lines of every ticked dataset at once
    %     Probe      probe library, preview, assignment, per-dataset channel
    %                exclusions, the config's default probe; the probe
    %                designer and the channel mapper (ChannelMapperApp)
    %     Artifacts  the common reference every step takes (the config's
    %                Reference section) with the active dataset's channels
    %                left out of it, automatic detection settings + preview,
    %                a viewer that steps through the detected artifacts
    %                (what a run removes and keeps around each), manual periods
    %                (listed in a window of their own, marked on the viewer)
    %     Sorting    Kilosort4 settings (Optimize for probe,
    %                Reset to defaults), sorted-output association, Run this
    %                step, background-run log
    %     Signals    derived LFP / MUA / SPIKE / AUX / CSD (.mat) settings, plan, Run
    %     Spikes     threshold detection / sorted units (.mat), preview, Run
    %     Export     NWB 2 files (one per format), plan, Run
    %     Analysis   the Analysis step: an EphysFigGenApp config (its figures,
    %                alignment, figure files and report) run over the
    %                selected datasets; the config's summary and figures, open
    %                it in the analysis app, whether the figure files and the
    %                report are written, plan, Run, open the report or the
    %                figures
    %     Diagram    diagram of the working config (View): every parameter,
    %                as one tree from the raw recording, a branch per step
    %                (filters, references, detection parameters, files
    %                written), with the steps that read those files hanging
    %                from them, or a tree per step (Layout); or a data-flow
    %                overview, every step as one box with the files it
    %                writes and an arrow to each step that reads them;
    %                Save as HTML
    %     Run        step checklist (with how many background Kilosort4 runs
    %                go at once, the GPUs they share and whether the Run
    %                hands the waiting ones to the monitor's queue), Copy
    %                outputs to (the Transfer section: copy or move each
    %                dataset's outputs to <folder>/<subject>/<session> in
    %                the background, after each step or after the run, a
    %                new version folder or overwrite or skip when it is
    %                there; their progress and Stop copying under the log),
    %                Copy files for the analysis app after the run (the
    %                AnalysisCopy section: once a Run has made the files,
    %                copy the ones the analysis app reads, with the settings
    %                last used in the copy window; a dataset whose
    %                background sort is still going is copied when it ends),
    %                validate, show plan, run / rehearse (no files) / cancel (a run
    %                asks first: confirmRun), progress,
    %                results (filled as the run goes; background runs' rows
    %                follow them to done / error), log, Stop runs... / Stop
    %                queue (a queue can be kept for the next launch, and
    %                the runs going are followed again then); optionally a diagram of the
    %                run's steps (the one underway highlighted, each with
    %                its % done) in the right quarter, and CPU / memory / disk /
    %                GPU use under the steps
    %     Review     inspect sorted units
    %     Visualize  any signal of the active dataset (recording, Sorting .bin,
    %                LFP / MUA / SPIKE / AUX) with its sorted units and
    %                detected spikes, read a window at a time; mark manual
    %                artifact periods
    %     Synthetic  design and write a synthetic dataset (makeSyntheticRecording)
    %                around the built-in task's events: units of a fixed
    %                waveform on one channel whose rate steps by a gain in a
    %                window after a line's edge (optionally scaled by an
    %                Epsych2 parameter), evoked potentials, white noise and
    %                a 2 Hz sine; preview the spikes, rasters, PSTHs and LFP
    %                it will write, then Generate. Not a pipeline step
    %     Clean up   free local disk space once datasets are preprocessed, or
    %                remove what chosen preprocessing steps wrote: preview
    %                every local file of the selected datasets as Remove or
    %                Keep (planLocalCleanup), then, after a confirmation,
    %                delete the Remove ones, send them to the Recycle Bin or
    %                move them to a folder (runLocalCleanup; the preview
    %                marks the files already in that folder, which are
    %                skipped, overwritten or moved to a new version folder,
    %                as chosen). Raw files go only when the source they were
    %                copied from still holds them. Not a pipeline step
    %
    %   File menu: New / Open / Open recent / Save / Save As / Export copy /
    %   Generate script (compact | standalone) / Create synthetic test
    %   project (makeSyntheticProject: recordings with Epsych2 sessions and
    %   ground-truth sorted output, opened and scanned at once) / Close. The
    %   title shows "*" while the config has unsaved changes.
    %
    %   Help menu: opens the GitHub wiki (WikiURL) in the browser: the page
    %   for the tab that is shown, the home page, the quick start and the
    %   user, scripting and developer guides. Its last two items file
    %   against the repository (RepoURL) instead: Report an issue and
    %   Request a feature open a dialog that collects what the maintainer
    %   would ask for (MATLAB and machine, the working config, the tail of
    %   the logs and the error the last run stopped on), shows the whole
    %   report before anything leaves the app and opens GitHub's new-issue
    %   form with it filled in (onReportIssue, issueReport, issueURL).
    %
    %   Toolbar (buildToolbar): the menus' most used commands as icons, each
    %   with a tooltip naming its keyboard shortcut: New / Open / Save config,
    %   Validate / Show plan / Run pipeline / Rehearse / Cancel, View manifest, Open
    %   analysis app / Copy files for the analysis app / Channel mapper, Help for
    %   this tab.
    %
    %   The active dataset is what every single-dataset control works on
    %   (Trials, exclusions, previews, the sorted-output association, phy,
    %   Visualize, Review). The Dataset menu, the Dataset box on each of those
    %   tabs and a click on a Project-table row all choose it, and all of them
    %   show it (see selectDataset). Runs, plans and step targets use the
    %   ticked rows instead.
    %
    %   Preferences (getpref group 'EphysPipelineApp') hold only what is
    %   not part of a config: figure geometry, probe folder, phy command,
    %   Review folder, last / recent config files, script folder, the
    %   datasets-table column order, the Trials-table parameter columns and
    %   column order, the Trials-plot label parameters, the Visualize
    %   display options, the Copy tab settings, the Synthetic tab's settings
    %   and design, the Diagram tab's view and layout, and the background
    %   Kilosort4 runs kept when the app closed: the ones going, followed
    %   again at the next launch, and a queue kept per project root, offered
    %   back once that root is scanned (keepKSRuns).
    %
    %   Usage
    %     EphysPipelineApp;            % launch
    %     app = EphysPipelineApp;      % launch and keep a handle
    %
    %   See also EPHYSPIPELINECONFIG, EPHYSPIPELINE, EPHYSPROJECT, EPHYSDATASET.

    properties
        Fig   matlab.ui.Figure
        Tabs  matlab.ui.container.TabGroup
        TabHost       matlab.ui.container.Panel      % clips the tab group's own headers
        TabList       matlab.ui.container.Tab        % tabs in strip order
        TabButtons    matlab.ui.control.Button       % colored status strip (one per tab)
        TabMarks      matlab.ui.container.Panel      % selected-tab underline (one per tab)
        TabReason     (1,:) string = string.empty(1, 0)   % why, one text per tab (showTabReason says the selected one's)

        % --- Menu bar ---
        FileMenu           matlab.ui.container.Menu
        RecentMenu         matlab.ui.container.Menu
        AutoScanMenu       matlab.ui.container.Menu   % check item: scan the last config's project at startup (startupScan)
        ConfirmRunMenu     matlab.ui.container.Menu   % check item: ask before a run (the preference ConfirmRun, confirmRun)
        ShortcutsFig = []                             % the Help > Keyboard shortcuts and right-click menus window (onShowShortcuts)
        DatasetMenu        matlab.ui.container.Menu   % chooses the active dataset (selectDataset)
        DatasetTickedItems matlab.ui.container.Menu   % top of the menu: the ticked datasets (UserData = dataset index)
        DatasetAllMenu     matlab.ui.container.Menu   % "All datasets" submenu
        DatasetMenuItems   matlab.ui.container.Menu   % its items, one per dataset (index = dataset index)
        DatasetManifestItem matlab.ui.container.Menu  % bottom of the menu: View manifest (onViewManifest)
        DatasetImpedanceItem matlab.ui.container.Menu % under it: View impedance... (onViewImpedance)
        DatasetTagsItem    matlab.ui.container.Menu   % under it: Tags... (onEditTags)
        DatasetVariablesItem matlab.ui.container.Menu % under it: Variables... (onEditVariables)
        DatasetStitchItem  matlab.ui.container.Menu   % under it: Stitch recordings... (onStitchRecordings)
        DatasetUnstitchItem matlab.ui.container.Menu  % under it: Unstitch recording... (onUnstitchRecording)
        RunMenu            matlab.ui.container.Menu
        HelpMenu           matlab.ui.container.Menu   % wiki pages (helpURL, onHelp) + the issue items (onReportIssue)

        % --- Toolbar (buildToolbar): the menus' most used commands ---
        Toolbar            matlab.ui.container.Toolbar
        ToolbarRunTool     matlab.ui.container.toolbar.PushTool   % Run pipeline: off while a Run goes
        ToolbarDryRunTool  matlab.ui.container.toolbar.PushTool   % Dry run: off while a Run goes
        ToolbarCancelTool  matlab.ui.container.toolbar.PushTool   % Cancel: on only while a Run goes

        % --- Global status bar ---
        StatusBar  matlab.ui.control.Label
        StatusHint matlab.ui.control.Label

        TabCopy       matlab.ui.container.Tab
        TabProject   matlab.ui.container.Tab
        TabTrials    matlab.ui.container.Tab
        TabProbe     matlab.ui.container.Tab
        TabArtifacts matlab.ui.container.Tab
        TabSorting   matlab.ui.container.Tab
        TabSignals   matlab.ui.container.Tab
        TabSpikes    matlab.ui.container.Tab
        TabExport    matlab.ui.container.Tab
        TabAnalysis  matlab.ui.container.Tab
        TabRun       matlab.ui.container.Tab
        TabFlow      matlab.ui.container.Tab
        TabVisualize matlab.ui.container.Tab
        TabReview    matlab.ui.container.Tab
        TabSynthetic matlab.ui.container.Tab
        TabCleanup   matlab.ui.container.Tab

        % --- Copy tab (settings are preferences; findCopySessions / copySessions) ---
        CopySubjectField      matlab.ui.control.EditField
        CopyFromDatePicker    matlab.ui.control.DatePicker
        CopyToDatePicker      matlab.ui.control.DatePicker
        CopyFindButton        matlab.ui.control.Button
        % The roots and the destination: editable drop-downs whose Items are
        % the folders last entered in them (rememberCopyFolder).
        CopyEpsychRootField   matlab.ui.control.DropDown
        CopyRecordingRootsField  matlab.ui.control.DropDown   % one or more roots, separated by ";"
        CopyDestRootField     matlab.ui.control.DropDown
        % The Project tab's Name pattern, shown and edited on the Copy tab too
        % (config, not a preference; onNameTokensChanged keeps the two in step).
        CopyNamePatternField  matlab.ui.control.EditField
        CopyMaxLeadField      matlab.ui.control.NumericEditField   % minutes
        CopyMaxLagField       matlab.ui.control.NumericEditField   % minutes
        CopyMarginField       matlab.ui.control.NumericEditField   % seconds
        CopyMinDurationField  matlab.ui.control.NumericEditField   % minutes
        CopyVerifyDropDown    matlab.ui.control.DropDown
        CopyIfExistsDropDown  matlab.ui.control.DropDown
        CopyPreviewButton     matlab.ui.control.Button
        CopyRunButton         matlab.ui.control.Button
        CopyPairButton        matlab.ui.control.Button     % Pair selected rows (onCopyPair)
        CopyStitchButton      matlab.ui.control.Button
        CopyUnstitchButton    matlab.ui.control.Button
        CopySummaryLabel      matlab.ui.control.Label
        CopyScanAfterCheckBox matlab.ui.control.CheckBox
        CopyTable             matlab.ui.control.Table
        CopyLogArea           matlab.ui.control.TextArea
        CopyGrid              matlab.ui.container.GridLayout    % the tab's rows (row 3 is the progress panel)
        CopyProgressPanel     matlab.ui.container.Panel         % only open while a copy runs
        CopyProgressHeadline  matlab.ui.control.Label           % what is being done to which session
        CopyProgressETA       matlab.ui.control.Label           % rate and time left
        CopyProgressTrack     matlab.ui.container.GridLayout    % the bar: its column weights are the fraction
        CopyProgressFill      matlab.ui.container.Panel
        CopyProgressRest      matlab.ui.container.Panel
        CopyPercentLabel      matlab.ui.control.Label
        CopyProgressLabel     matlab.ui.control.Label           % the file the engine is on
        CopyScheduleSubjectsField   matlab.ui.control.EditField          % scheduled copy (CopySchedule)
        CopyScheduleEveryField      matlab.ui.control.NumericEditField   % minutes between runs
        CopyScheduleDaysField       matlab.ui.control.NumericEditField   % days each run looks back
        CopyScheduleQuietField      matlab.ui.control.NumericEditField   % minutes a source must be unchanged
        CopyScheduleRunWhenDropDown matlab.ui.control.DropDown           % ItemsData "signed_in" | "always"
        CopyScheduleSaveButton      matlab.ui.control.Button
        CopyScheduleRemoveButton    matlab.ui.control.Button
        CopyScheduleRunNowButton    matlab.ui.control.Button
        CopyScheduleLogButton       matlab.ui.control.Button
        CopyScheduleStatusLabel     matlab.ui.control.Label              % refreshCopySchedule
        CopyPrecomputeStepBoxes     matlab.ui.control.CheckBox           % one per SessionPrecompute.Steps, in its order
        CopyPrecomputeConfigField   matlab.ui.control.EditField          % the pipeline config it uses ("": the app's config file)
        CopyPrecomputeMaxField      matlab.ui.control.NumericEditField   % minutes a scheduled run starts steps for
        CopyPrecomputeParallelCheckBox matlab.ui.control.CheckBox        % artifact detection on the config's process pool
        CopyPrecomputeStatusLabel   matlab.ui.control.Label              % the precompute of Copy selected (pollPrecompute)
        CopyPrecomputeStopButton    matlab.ui.control.Button

        % --- Project tab ---
        ConfigNameField   matlab.ui.control.EditField
        ConfigDescField   matlab.ui.control.EditField
        RootPathField     matlab.ui.control.EditField
        BrowseRootButton  matlab.ui.control.Button
        RecursiveCheckBox matlab.ui.control.CheckBox
        SaveScriptCheckBox matlab.ui.control.CheckBox   % Project.SaveScript
        % Source settings panel (under the table): the active dataset's recording system (syncSourcePanel)
        SourcePanel          matlab.ui.container.Panel
        SourceGrid           matlab.ui.container.GridLayout   % rows: note, Open Ephys, TDT
        SourceNoteLabel      matlab.ui.control.Label          % no active dataset, or a system without settings
        SourceOEGrid         matlab.ui.container.GridLayout
        OERecordingsDropDown matlab.ui.control.DropDown   % Acquisition.OpenEphys.Recordings
        OERecordNodeField    matlab.ui.control.EditField  % Acquisition.OpenEphys.RecordNode ("" = automatic)
        OEStreamField        matlab.ui.control.EditField  % Acquisition.OpenEphys.Stream ("" = automatic)
        OEEventStreamField   matlab.ui.control.EditField  % Acquisition.OpenEphys.EventStream ("" = the continuous stream's own)
        SourceTDTGrid        matlab.ui.container.GridLayout
        TDTStreamDropDown    matlab.ui.control.DropDown   % Acquisition.TDT.Stream (editable; "automatic" = "")
        TDTGainField         matlab.ui.control.EditField  % Acquisition.TDT.GainToMicrovolts ("" = automatic, NaN)
        TDTStatusLabel       matlab.ui.control.Label      % the stream the active block reads
        ScanButton        matlab.ui.control.Button
        RefreshMetaButton matlab.ui.control.Button
        TickPanel         matlab.ui.container.Panel    % "Tick Datasets (k of n)": the count of ticked datasets (refreshDatasetMenu)
        SelectAllButton   matlab.ui.control.Button     % Tick Datasets: All Visible
        SelectSelectedButton matlab.ui.control.Button  % Tick Datasets: All Selected
        SelectNoneButton  matlab.ui.control.Button     % Tick Datasets: Clear all ticks
        OutputRootField   matlab.ui.control.EditField
        BrowseOutputButton matlab.ui.control.Button
        NamePatternField  matlab.ui.control.EditField
        NameTokenGrid     matlab.ui.container.GridLayout
        NameTokenChecks   matlab.ui.control.CheckBox   % one per pattern token: show as a table column
        NameTokenStatusLabel matlab.ui.control.Label
        NameTokenFilterGrid  matlab.ui.container.GridLayout
        NameTokenFilters  matlab.ui.control.DropDown   % one per pattern token: row filter (UserData = token name)
        DatasetsTable     matlab.ui.control.Table
        % Dataset tags (TagSet): the dialog (onEditTags) and the table's tag filter
        TagsButton            matlab.ui.control.Button     % Tags...: the ticked datasets, the active one when none is ticked
        TagFilterDropDown     matlab.ui.control.DropDown   % editable: '(any)', a tag, or several typed, comma-separated
        TagFilterModeDropDown matlab.ui.control.DropDown   % ItemsData "any" | "all": of the tags picked
        NotTagFilterDropDown  matlab.ui.control.DropDown   % editable, as the tag filter: leave out the datasets holding any of these
        DatasetSearchField    matlab.ui.control.EditField  % words that must all appear in a shown dataset's name, key or tags
        StatusFilterChecks    matlab.ui.control.CheckBox   % the status filter: a box per state (UserData: its key, datasetStatus)
        TagDialog = []                                     % the open TagDialog ([] when none)
        TagPolicy (1,1) string = "all"                     % the bulk policy last chosen this session ("all" | "skip")
        % Dataset variables (DatasetVariables): the grid dialog (onEditVariables)
        VariablesButton       matlab.ui.control.Button     % Variables...: the selected rows' datasets, the active one when none is selected
        VariableDialog = []                                % the open VariableDialog ([] when none)
        StitchButton          matlab.ui.control.Button     % Stitch...: the selected rows' recordings as one dataset (onStitchRecordings)
        % Tags for new datasets, beside Scan: a scan tags each dataset it finds for the first time
        AutoTagCheckBox       matlab.ui.control.CheckBox   % Project.AutoTag
        AutoTagField          matlab.ui.control.EditField  % Project.NewDatasetTags, comma-separated (onAutoTags)
        AutoTagButton         matlab.ui.control.Button     % Choose...: the tag dialog over them (onAutoTags "choose")
        ScanStatusLabel   matlab.ui.control.Label
        ProjectEmptyPanel matlab.ui.container.Panel   % the card shown in place of the datasets table until a project is scanned
        ProjectEmptyButtons matlab.ui.control.Button  % its three buttons (styled in buildUI)
        % Tools panel (beside the table): open datasets in other programs (onOpenTool)
        ToolsScopeDropDown  matlab.ui.control.DropDown   % ItemsData "active" | "ticked" (toolTargets)
        ToolsTargetLabel    matlab.ui.control.Label      % names what the buttons open (syncToolsPanel)
        ToolsManifestButton matlab.ui.control.Button
        ToolsCopyManifestsButton matlab.ui.control.Button   % the manifests onto the clipboard as files (onCopyManifests)
        ToolsImpedanceButton matlab.ui.control.Button   % each dataset's impedance file in an ImpedanceViewer (onViewImpedance)
        ToolsAnalysisButton matlab.ui.control.Button
        ToolsPhyButton      matlab.ui.control.Button
        ToolsFolderButton   matlab.ui.control.Button
        % Notes panel (under Tools): the active dataset's note in <Name>_notes.json (DatasetNotes, the analysis app's notepad's)
        NotesPanel          matlab.ui.container.Panel
        NotesArea           matlab.ui.control.TextArea   % UserData = struct(dataset, text): the dataset shown and its note as read (syncNotesPanel)
        BehEnableCheckBox    matlab.ui.control.CheckBox
        BehSearchCheckBox    matlab.ui.control.CheckBox
        BehSearchDirsField   matlab.ui.control.EditField
        BehBrowseButton      matlab.ui.control.Button
        BehMatchDropDown     matlab.ui.control.DropDown
        BehMaxOffsetField    matlab.ui.control.NumericEditField
        BehFindButton        matlab.ui.control.Button
        BehStatusLabel       matlab.ui.control.Label
        BehOverwriteCheckBox matlab.ui.control.CheckBox
        BehWriteFileCheckBox matlab.ui.control.CheckBox
        BehAssociateButton   matlab.ui.control.Button
        BehClearButton       matlab.ui.control.Button

        % --- Trials tab ---
        TrialsDatasetDropDown matlab.ui.control.DropDown
        TrialsLoadButton      matlab.ui.control.Button
        TrialsPrefetchButton  matlab.ui.control.Button
        TrialsResetButton     matlab.ui.control.Button
        TrialsApproveButton   matlab.ui.control.Button
        TrialsApproveNextButton matlab.ui.control.Button   % approve, then load the next dataset whose pairing needs review
        TrialsRevokeButton    matlab.ui.control.Button
        TrialsWriteButton     matlab.ui.control.Button
        TrialsEpsychToWorkspaceButton   matlab.ui.control.Button
        TrialsBehaviorToWorkspaceButton matlab.ui.control.Button
        TrialsSummaryLabel    matlab.ui.control.Label
        TrialsPairCheckBox    matlab.ui.control.CheckBox
        TrialsAutoApproveCheckBox matlab.ui.control.CheckBox
        TrialsLineDropDown    matlab.ui.control.DropDown
        TrialsDerivedButton   matlab.ui.control.Button    % opens the Derived events window
        TrialsDerivedLabel    matlab.ui.control.Label     % the derived events, with their counts on the loaded dataset
        TrialsLinesTable      matlab.ui.control.Table
        TrialsCutSpinners     % 2 x 2 matlab.ui.control.Spinner: rows trials / intervals, columns start / end
        TrialsCutIntervalsLabel matlab.ui.control.Label
        TrialsTable           matlab.ui.control.Table
        TrialsAxes            matlab.ui.control.UIAxes
        TrialsEdgesMenu       matlab.ui.container.Menu   % plot context menu: trial onset / offset lines (checked = shown)
        TrialsGridMenu        matlab.ui.container.Menu   % plot context menu: grid lines (checked = shown)
        TrialsLabelsMenu      matlab.ui.container.Menu   % plot context menu: Trial labels submenu (rebuilt as it opens)

        % --- Visualize tab ---
        VizDatasetDropDown matlab.ui.control.DropDown
        VizSourceDropDown  matlab.ui.control.DropDown     % the signal shown (Show)
        VizSourceNoteLabel matlab.ui.control.Label        % what that signal is
        VizChannelsField   matlab.ui.control.EditField
        VizLanesField      matlab.ui.control.NumericEditField   % lanes shown at once
        VizRefDropDown     matlab.ui.control.DropDown
        VizBandDropDown    matlab.ui.control.DropDown     % an EEG band: fills High-pass / Low-pass (displayBands)
        VizHighpassField   matlab.ui.control.EditField
        VizLowpassField    matlab.ui.control.EditField
        VizOrderField      matlab.ui.control.NumericEditField
        VizOffsetCheckBox  matlab.ui.control.CheckBox     % center each lane on its median
        VizPlotButton      matlab.ui.control.Button       % Reload data
        VizUnitsCheckBox   matlab.ui.control.CheckBox
        VizUnitStyleDropDown matlab.ui.control.DropDown   % ticks / waveforms
        VizUnitGroupsDropDown matlab.ui.control.DropDown  % which units by label
        VizFootprintCheckBox matlab.ui.control.CheckBox   % units' waveforms on every channel they reach
        VizDetectedCheckBox matlab.ui.control.CheckBox
        VizDetectedStyleDropDown matlab.ui.control.DropDown
        VizPlacementDropDown matlab.ui.control.DropDown   % spikes on their channel's lane / lanes of their own
        VizSpikesLabel     matlab.ui.control.Label
        VizPhyButton       matlab.ui.control.Button       % open the dataset's sorted output in phy (onLaunchPhy)
        VizStartField      matlab.ui.control.NumericEditField
        VizDurField        matlab.ui.control.NumericEditField
        VizSpacingField    matlab.ui.control.NumericEditField
        VizModeDropDown    matlab.ui.control.DropDown
        VizColormapDropDown matlab.ui.control.DropDown
        VizClipCheckBox    matlab.ui.control.CheckBox     % Clip to lanes: each trace cut at its lane's edges (off by default)
        VizSortByProbeCheckBox matlab.ui.control.CheckBox % lanes in probe order (syncVizShanks: per probe)
        VizShankGrid       matlab.ui.container.GridLayout % holds the Shanks toggles (syncVizShanks)
        VizShankButtons    matlab.ui.control.StateButton  % one per shank of the probe: the lanes shown
        VizShankAllButton  matlab.ui.control.Button       % All, after them (two shanks or more): every shank shown
        VizTraceColorDropDown matlab.ui.control.DropDown
        VizShadingCheckBox matlab.ui.control.CheckBox
        VizSpectrumButton  matlab.ui.control.Button       % Spectrum of a channel...: a window that follows the plot (onSpectrum)
        VizSaveSVGButton   matlab.ui.control.Button       % save the view as an SVG (onVizSaveSVG)
        VizArtEditButton   matlab.ui.control.Button       % go to the Artifacts tab, where the periods are marked
        VizArtStatusLabel  matlab.ui.control.Label
        VizEventsDropDown  matlab.ui.control.DropDown     % events: off / over the traces / above them / both
        VizEventLinesListBox matlab.ui.control.ListBox    % the event lines drawn
        VizEventsLabel     matlab.ui.control.Label        % where the events came from
        VizEventsReadButton matlab.ui.control.Button      % read the recording's digital inputs
        VizEventJumpDropDown matlab.ui.control.DropDown   % the event line the jump buttons step through
        VizEventPrevButton matlab.ui.control.Button       % its previous onset (onVizEventJump)
        VizEventNextButton matlab.ui.control.Button       % its next onset
        VizHelpButton      matlab.ui.control.Button       % "?": showVizHelp
        VizControlsButton  matlab.ui.control.Button       % Hide / Show controls: the toolbar and the lanes' row (showPlotControls)
        VizToolbarButtons  % 1 x 8 matlab.ui.control.Button: page, zoom, scale, auto scale, reset
        VizStatusLabel     matlab.ui.control.Label
        VizAxes            matlab.ui.control.UIAxes
        VizOverviewAxes    matlab.ui.control.UIAxes       % the whole recording under the plot

        % --- Artifacts tab ---
        ArtDatasetDropDown  matlab.ui.control.DropDown
        ArtDenoiseOrderDropDown matlab.ui.control.DropDown       % Denoise.Order: the orders of the steps on (syncDenoiseOrder); UserData the whole order of the four (the detection's place too)
        ArtSettingsTabs     matlab.ui.container.TabGroup         % left column: Bad channels | the four in Denoise order, Detection among them (syncArtSettingsTabs)
        ArtBadCheckBox      matlab.ui.control.CheckBox           % Artifacts.ExcludeBadChannels
        ArtBadField         matlab.ui.control.EditField          % active dataset's bad channels
        ArtBadSuggestButton matlab.ui.control.Button
        ArtBadTickedButton  matlab.ui.control.Button       % Apply to ticked datasets: the Bad list on every ticked dataset
        ArtBadStatusLabel   matlab.ui.control.Label
        ArtRefDropDown      matlab.ui.control.DropDown           % common reference (Reference.Mode): none / car / cmr
        ArtRefLowField      matlab.ui.control.NumericEditField   % good-noise band (x median) of the suggestion (Reference.BadLow / BadHigh)
        ArtRefHighField     matlab.ui.control.NumericEditField
        ArtRefExcludeField  matlab.ui.control.EditField          % active dataset's channels left out of the reference
        ArtRefSuggestButton matlab.ui.control.Button
        ArtRefStatusLabel   matlab.ui.control.Label
        ArtRefLocalCheckBox matlab.ui.control.CheckBox           % Reference.Local: the local reference first
        ArtRefLocalAutoCheckBox matlab.ui.control.CheckBox       % Reference.LocalAutoAssign: a dataset without a map takes its probe's default
        ArtRefLocalButton   matlab.ui.control.Button             % Local reference...: the active dataset's map (LocalReferenceDialog)
        ArtRefLocalLabel    matlab.ui.control.Label              % the active dataset's map in words, and what a run would say of it
        ArtRefLocalDialog = []                                   % the open LocalReferenceDialog ([] when none)
        LineNoiseEnableCheckBox    matlab.ui.control.CheckBox     % LineNoise.Enabled: the mains interference removed from every read
        LineNoiseHzField           matlab.ui.control.NumericEditField   % LineNoise.Hz: the line frequency (60, or 50)
        LineNoiseHarmonicsField    matlab.ui.control.EditField    % LineNoise.Harmonics, as "1-3"
        LineNoiseWindowField       matlab.ui.control.NumericEditField   % LineNoise.WindowSec
        LineNoiseMaxDevField       matlab.ui.control.NumericEditField   % LineNoise.MaxDeviationHz
        LineNoiseTrackingDropDown  matlab.ui.control.DropDown     % LineNoise.Tracking: window / global / fixed
        LineNoiseSmoothField       matlab.ui.control.NumericEditField   % LineNoise.SmoothWindows (odd; Tracking "window" only)
        LineNoisePerChannelCheckBox matlab.ui.control.CheckBox    % LineNoise.PerChannel
        LineNoiseGateDropDown      matlab.ui.control.DropDown     % LineNoise.Gate: soft / hard / none
        LineNoiseMinSNRField       matlab.ui.control.NumericEditField   % LineNoise.MinSNR (Gate "hard" only)
        LineNoiseStatusLabel       matlab.ui.control.Label        % what the active dataset's reads remove, or what a run would stop on
        ICAEnableCheckBox          matlab.ui.control.CheckBox     % ICA.Enabled: ICA denoising of every read
        ICAMethodDropDown          matlab.ui.control.DropDown     % ICA.Method: picard / rica
        ICAComponentsAutoCheckBox  matlab.ui.control.CheckBox     % ICA.NumComponents NaN = automatic (the rank)
        ICAComponentsField         matlab.ui.control.NumericEditField   % ICA.NumComponents when not automatic
        ICAHighpassField           matlab.ui.control.NumericEditField   % ICA.FitHighpassHz
        ICALowpassField            matlab.ui.control.NumericEditField   % ICA.FitLowpassHz (0 = none)
        ICAToleranceDefaultCheckBox matlab.ui.control.CheckBox    % ICA.Tolerance NaN = the method's own
        ICAToleranceField          matlab.ui.control.NumericEditField   % ICA.Tolerance when not the method's own
        ICAMaxIterDefaultCheckBox  matlab.ui.control.CheckBox     % ICA.MaxIterations NaN = the method's own
        ICAMaxIterField            matlab.ui.control.NumericEditField   % ICA.MaxIterations when not the method's own
        ICAKeepUnconvergedCheckBox matlab.ui.control.CheckBox     % ICA.KeepUnconverged: keep a fit that did not converge
        ICADeviceDropDown          matlab.ui.control.DropDown     % ICA.Device: cpu / gpu (Picard only)
        ICAGroupsDropDown          matlab.ui.control.DropDown     % ICA.Groups: all / shank (one model, or one per shank)
        ICATaperField              matlab.ui.control.NumericEditField   % ICA.TaperUm: distance taper of the removal (um, 0 = none)
        ICASelectionDropDown       matlab.ui.control.DropDown     % ICA.Selection: manual / auto
        ICAStatusLabel             matlab.ui.control.Label        % the active dataset's components, or what a run would stop on
        ICAComponentsButton        matlab.ui.control.Button       % ICA components...: the active dataset's components (onICAComponents)
        ICAFitTickedButton         matlab.ui.control.Button       % Fit ticked: the ticked datasets' models fitted ahead of their review (onICAFitTicked)
        ICADialog = []                                           % the open ICAComponentsDialog ([] when none)
        ICADialogDataset = []                                    % the dataset ICADialog was opened on
        ArtEnableCheckBox   matlab.ui.control.CheckBox
        ArtMethodDropDown   matlab.ui.control.DropDown
        ArtThresholdField   matlab.ui.control.NumericEditField
        ArtRmsWindowField   matlab.ui.control.NumericEditField
        ArtMergeGapField    matlab.ui.control.NumericEditField
        ArtMinChannelsField matlab.ui.control.NumericEditField
        ArtCommonModeUnrefCheckBox matlab.ui.control.CheckBox   % Artifacts.CommonModeUnreferenced
        ArtPadField         matlab.ui.control.NumericEditField
        ArtFilterCheckBox   matlab.ui.control.CheckBox
        ArtHighpassField    matlab.ui.control.NumericEditField
        ArtFillDropDown     matlab.ui.control.DropDown           % what replaces the artifact samples
        ArtApplySortingCheckBox matlab.ui.control.CheckBox
        ArtApplySpikesCheckBox  matlab.ui.control.CheckBox
        ArtApplySignalsCheckBox matlab.ui.control.CheckBox
        ArtCacheCheckBox    matlab.ui.control.CheckBox
        ArtProbeOrderCheckBox matlab.ui.control.CheckBox         % plot / table in probe order (syncArtProbeControls)
        ArtDetectButton     matlab.ui.control.Button
        ArtRerunCurrentButton matlab.ui.control.Button           % Rerun current: the denoising's kept results worked out again (onRerunDenoising)
        ArtRerunTickedButton matlab.ui.control.Button            % Rerun ticked: the same, for every ticked dataset
        ArtSummaryLabel     matlab.ui.control.Label
        ArtChannelTable     matlab.ui.control.Table
        ArtStatusLabel      matlab.ui.control.Label
        ArtManualButton     matlab.ui.control.Button             % Manual periods (N)...: opens the Manual periods window (onManualArtifacts)
        ArtManualDialog = []                                     % the Manual periods window, a uifigure ([] when closed)
        ArtManualOnTopCheckBox matlab.ui.control.CheckBox        % in the window: Keep on top of the app (WindowStyle alwaysontop)
        ArtManualLabel      matlab.ui.control.Label              % in the window: whose periods, how many
        ArtMarkButton       matlab.ui.control.StateButton        % in the window: Mark artifacts: drag over the plot to mark a manual period
        ArtSpectrumButton   matlab.ui.control.Button             % Spectrum...: one channel's spectrum, following the plot (onSpectrum)
        ArtMeasureButton    matlab.ui.control.StateButton        % Measure: drag over the plot to score a stretch (measureArtifactSelection)
        ArtResultTabs       matlab.ui.container.TabGroup         % right column: Preview | Selection (hidden at the start: showArtResults)
        ArtResultsButton    matlab.ui.control.StateButton        % Preview / Selection: shows / hides the right column
        ArtSelectionTab     matlab.ui.container.Tab
        ArtSelectionLabel   matlab.ui.control.Label              % the selection scored by every method
        ArtSelectionMethodTable matlab.ui.control.Table          % ... per method
        ArtSelectionTable   matlab.ui.control.Table              % ... per channel
        ArtManualClearButton matlab.ui.control.Button            % in the window: Clear all
        ArtManualTable      matlab.ui.control.Table              % in the window: the periods
        ArtViewPrevButton   matlab.ui.control.Button             % artifact viewer (showArtifactView)
        ArtViewSpinner      matlab.ui.control.Spinner
        ArtViewGotoField    matlab.ui.control.NumericEditField   % show the recording from this time (s)
        ArtViewCountLabel   matlab.ui.control.Label
        ArtViewNextButton   matlab.ui.control.Button
        ArtViewRestoreButton matlab.ui.control.Button            % the chosen artifact's bounds back as detected
        ArtViewContextField matlab.ui.control.NumericEditField
        ArtViewChannelsField matlab.ui.control.NumericEditField
        ArtViewScaleDropDown matlab.ui.control.DropDown
        ArtViewLanesField   matlab.ui.control.NumericEditField   % uV between lanes (Scale: Manual)
        ArtViewClipCheckBox matlab.ui.control.CheckBox           % Clip to lanes: values past a lane's edges cut there (off by default)
        ArtViewShankGrid    matlab.ui.container.GridLayout       % holds the Shanks toggles (setShankButtons)
        ArtViewShankButtons matlab.ui.control.StateButton        % one per shank, in its color: the shanks drawn (the plot's legend)
        ArtViewShankAllButton matlab.ui.control.Button           % All, after them (two shanks or more): every shank shown
        ArtViewShankColorCheckBox matlab.ui.control.CheckBox
        ArtViewFilterDropDown matlab.ui.control.DropDown           % the plot's filter: as detected / as the ICA fit / custom (artViewFilter)
        ArtViewHighpassField matlab.ui.control.NumericEditField    % its high-pass (Hz, 0 = none): shows the one drawn; typed, Custom
        ArtViewLowpassField matlab.ui.control.NumericEditField     % its low-pass (Hz, 0 = none): likewise
        ArtViewICADropDown  matlab.ui.control.DropDown           % ICA view: original / after / overlay / removed (drawArtifactView); UserData: the view I goes back to
        ArtViewICAFollowCheckBox matlab.ui.control.CheckBox      % lanes follow the ICA component picked in ICA components...
        ArtViewHeatDropDown matlab.ui.control.DropDown           % Heatmap under the lanes: off / component / removed / signal (drawArtifactView)
        ArtViewHeatTracesCheckBox matlab.ui.control.CheckBox     % Traces on top: unticked, the heatmap alone, every channel on the shanks shown
        ArtViewEventsDropDown matlab.ui.control.DropDown         % the digital lines: off / overlay / strip / both, as on Visualize (drawArtifactView)
        ArtViewEventLinesButton matlab.ui.control.Button         % Lines: a menu of the lines drawn, and Read events (artEventLines)
        ArtViewShadeButton  matlab.ui.control.StateButton        % shade the artifacts over the signal (S)
        ArtViewResetButton  matlab.ui.control.Button
        ArtViewHelpButton   matlab.ui.control.Button             % "?": the plot's colors, mouse and keys
        ArtControlsButton   matlab.ui.control.Button             % Hide / Show controls: the rows above the plot (showPlotControls)
        ArtViewNoteLabel    matlab.ui.control.Label              % what red / black mean on a run
        ArtViewAxes         matlab.ui.control.UIAxes
        ArtOverviewAxes     matlab.ui.control.UIAxes             % the whole recording under the plot: click to show a time (drawArtifactOverview)

        % --- Probe tab ---
        ProbeFolderField    matlab.ui.control.EditField
        BrowseProbeFolderButton matlab.ui.control.Button
        ImportProbeButton   matlab.ui.control.Button
        EditProbeJSONButton matlab.ui.control.Button
        DesignProbeButton   matlab.ui.control.Button
        ChannelMapperButton matlab.ui.control.Button   % Map channels...: ChannelMapperApp (onOpenChannelMapper)
        RefreshProbesButton matlab.ui.control.Button
        ProbeTable          matlab.ui.control.Table
        ProbeInfoLabel      matlab.ui.control.Label
        ProbeCheckLabel     matlab.ui.control.Label
        ProbePreviewAxes    matlab.ui.control.UIAxes   % the axes of ProbePreview
        ProbePreview = []                             % the ProbePicker drawing the selected probe (onProbeSelected)
        AssignSelectedButton matlab.ui.control.Button
        AssignAllButton     matlab.ui.control.Button
        ProbeDatasetDropDown matlab.ui.control.DropDown
        ExcludeChannelsField matlab.ui.control.EditField
        ExcludeTickedButton matlab.ui.control.Button       % Apply to ticked datasets: the field's list on every ticked dataset
        ShowChanNumbersCheckBox matlab.ui.control.CheckBox
        ShowKCoordsCheckBox matlab.ui.control.CheckBox      % Probe info plot: label each site with its kcoords group
        ProbeDefaultField   matlab.ui.control.EditField
        ProbeUseSelectedButton matlab.ui.control.Button
        ProbeWriteDefaultCheckBox matlab.ui.control.CheckBox
        ProbeRulesTable     matlab.ui.control.Table     % Probe.RuleSubjects / RuleProbes
        AddProbeRuleButton  matlab.ui.control.Button
        RemoveProbeRuleButton matlab.ui.control.Button
        ApplyProbeRulesButton matlab.ui.control.Button
        ProbeAutoAssignCheckBox matlab.ui.control.CheckBox   % Probe.AutoAssign

        % --- Sorting tab ---
        SortEnableCheckBox  matlab.ui.control.CheckBox
        SortSkipExistingCheckBox matlab.ui.control.CheckBox
        PythonExeField    matlab.ui.control.EditField
        BrowsePythonButton matlab.ui.control.Button
        CondaEnvField     matlab.ui.control.EditField
        PhyCmdField       matlab.ui.control.EditField
        SortBinDirField   matlab.ui.control.EditField      % Sorting.BinDir
        BrowseBinDirButton matlab.ui.control.Button
        SortBinFilterCheckBox matlab.ui.control.CheckBox    % Sorting.BinFilter
        SortBinHighpassField  matlab.ui.control.NumericEditField   % Sorting.BinHighpassHz
        SortBinLowpassField   matlab.ui.control.NumericEditField   % Sorting.BinLowpassHz
        ExecModeDropDown  matlab.ui.control.DropDown
        DryRunCheckBox    matlab.ui.control.CheckBox
        KSOptimizeButton  matlab.ui.control.Button
        KSResetButton     matlab.ui.control.Button
        % Kilosort4 parameter controls keyed by settings name (kilosortParamSpec).
        ParamControls struct = struct()
        ExtraSettingsArea matlab.ui.control.TextArea
        KSDocsLink        matlab.ui.control.Hyperlink
        SortDatasetDropDown matlab.ui.control.DropDown
        SortResultsLabel  matlab.ui.control.Label
        % What phy did in the active dataset's sorted output (EphysDataset.phyStatus).
        SortPhyLamp       matlab.ui.control.Lamp
        SortPhyLabel      matlab.ui.control.Label
        SortPhyRefreshButton matlab.ui.control.Button
        SortUseFolderButton matlab.ui.control.Button
        SortUseAutoButton matlab.ui.control.Button
        SortPhyButton     matlab.ui.control.Button
        RunStepSortingButton matlab.ui.control.Button
        KSProgressLabel   matlab.ui.control.Label
        KSLogArea         matlab.ui.control.TextArea
        KSLogPanel        matlab.ui.container.Panel
        SortNoteLabel     matlab.ui.control.Label
        % Sorting.Sorter: Kilosort4, or a SpikeInterface sorter found in the env.
        SortSorterDropDown matlab.ui.control.DropDown
        SIFindSortersButton matlab.ui.control.Button
        % The Kilosort4 parameter rows, hidden for a SpikeInterface sorter,
        % whose parameters (SIPanel) then take their place.
        KS4ParamWidgets   = gobjects(0)
        SIPanel           matlab.ui.container.Panel
        SIParamsTitle     matlab.ui.control.Label
        SIResetButton     matlab.ui.control.Button
        SIInfoLabel       matlab.ui.control.Label
        SIParamsArea      matlab.ui.control.TextArea
        SIParamsHelpArea  matlab.ui.control.TextArea
        SIDocsLink        matlab.ui.control.Hyperlink
        % SpikeInterface sorters found in the Python env
        % (EphysDataset.spikeInterfaceSorters; cached in the preference
        % SISorters), and the version of SpikeInterface they came with.
        SISorters struct = struct('name', {}, 'version', {}, 'params', {}, 'descriptions', {})
        SIVersion (1,1) string = ""
        % The sorter whose parameters SIParamsArea shows ("" for Kilosort4).
        SIParamsShown (1,1) string = ""

        % --- Review tab ---
        ReviewFolderField   matlab.ui.control.EditField
        BrowseReviewButton  matlab.ui.control.Button
        ReviewDatasetTable  matlab.ui.control.Table           % the datasets with their sorts' state; its row picks the active dataset (refreshReviewDatasets)
        ReviewLoadButton    matlab.ui.control.Button          % read the active dataset's sort, which a click on its row only names (syncReviewDataset)
        ReviewUseSortButton matlab.ui.control.Button          % make the sort shown the dataset's own (onReviewUseSort)
        LoadReviewButton    matlab.ui.control.Button
        ReviewRefreshButton matlab.ui.control.Button          % read the dataset's row, sorts and the sort shown again (onReviewRefresh)
        OpenReviewFolderButton matlab.ui.control.Button
        ReviewPhyButton     matlab.ui.control.Button
        ReviewSummaryLabel  matlab.ui.control.Label
        ReviewUnitsTable    matlab.ui.control.Table
        ReviewAllUnitsButton matlab.ui.control.Button
        ReviewQCButton      matlab.ui.control.Button          % the loaded sort's QC report (writeUnitQualityReport)
        ReviewFigureButton  matlab.ui.control.Button          % the selected units on their shanks in a new figure (onReviewUnitsFigure)
        ReviewCriteriaFields struct = struct()                % Sorting.Quality: one text field per threshold
        ReviewShankAxes     matlab.ui.control.UIAxes
        ReviewISIAxes       matlab.ui.control.UIAxes          % the selected unit's inter-spike intervals
        ReviewACGAxes       matlab.ui.control.UIAxes          % the selected unit's autocorrelogram
        ReviewAmpAxes       matlab.ui.control.UIAxes
        ReviewRateAxes      matlab.ui.control.UIAxes
        ReviewUnitShankAxes matlab.ui.control.UIAxes          % the selected unit's spikes on its shank
        ReviewShankGrid     matlab.ui.container.GridLayout    % holds the Shanks toggles (syncReviewShanks)
        ReviewShankButtons  matlab.ui.control.StateButton     % one per shank of the sort, in its color: the units shown
        ReviewShankAllButton matlab.ui.control.Button         % All, after them (two shanks or more): every shank shown
        ReviewShankSpikesCheckBox matlab.ui.control.CheckBox
        ReviewShankCountSpinner matlab.ui.control.Spinner
        ReviewShankMeanCheckBox matlab.ui.control.CheckBox
        ReviewShankBandDropDown matlab.ui.control.DropDown
        ReviewWaveModeDropDown  matlab.ui.control.DropDown        % waveform inset on the timing plots: off | mean | sample | both
        ReviewWaveLocDropDown   matlab.ui.control.DropDown        % where it sits: N NE E SE S SW W NW C
        ReviewWaveScaleSpinner  matlab.ui.control.Spinner         % its size, a factor

        % --- Synthetic tab (makeSyntheticRecording; every setting is a preference) ---
        SynthPreviewButton    matlab.ui.control.Button
        SynthGenerateButton   matlab.ui.control.Button
        SynthStatusLabel      matlab.ui.control.Label
        SynthTrialsSpinner    matlab.ui.control.Spinner           % built-in task: trials
        SynthScenarioDropDown matlab.ui.control.DropDown          % built-in task: scenario
        SynthFormatDropDown   matlab.ui.control.DropDown
        SynthFsField          matlab.ui.control.NumericEditField
        SynthChannelsField    matlab.ui.control.NumericEditField
        SynthSeedField        matlab.ui.control.NumericEditField
        SynthSubjectField     matlab.ui.control.EditField
        SynthFileSecondsField matlab.ui.control.NumericEditField
        SynthNoiseField       matlab.ui.control.NumericEditField  % SyntheticDesign.NoiseUV
        SynthSineField        matlab.ui.control.NumericEditField  % SyntheticDesign.SineUV
        SynthSortedCheckBox   matlab.ui.control.CheckBox
        SynthArtifactsCheckBox matlab.ui.control.CheckBox
        SynthUnitsTable       matlab.ui.control.Table             % SyntheticDesign.Units (synthColumns order)
        SynthAddUnitButton    matlab.ui.control.Button
        SynthRemoveUnitButton matlab.ui.control.Button
        SynthBuiltInButton    matlab.ui.control.Button
        SynthClearButton      matlab.ui.control.Button
        SynthLFPTable         matlab.ui.control.Table             % SyntheticDesign.LFP (synthColumns order)
        SynthAddEvokedButton  matlab.ui.control.Button
        SynthRemoveLFPButton  matlab.ui.control.Button
        SynthOutputField      matlab.ui.control.EditField         % output root ("" = <project root>_synthetic)
        SynthBrowseOutputButton matlab.ui.control.Button
        SynthLoadDesignButton matlab.ui.control.Button
        SynthSaveDesignButton matlab.ui.control.Button
        SynthUnitDropDown     matlab.ui.control.DropDown          % preview: the unit shown (ItemsData = index)
        SynthLFPDropDown      matlab.ui.control.DropDown          % preview: the evoked potential shown
        SynthTimelineStartField matlab.ui.control.NumericEditField
        SynthTimelineSpanField  matlab.ui.control.NumericEditField
        SynthTimelineAxes     matlab.ui.control.UIAxes
        SynthRasterAxes       matlab.ui.control.UIAxes
        SynthPSTHAxes         matlab.ui.control.UIAxes
        SynthLFPAxes          matlab.ui.control.UIAxes

        % --- Clean up tab (planLocalCleanup / runLocalCleanup; the kinds ticked and where files go are preferences) ---
        CleanupScopeLabel         matlab.ui.control.Label
        CleanupRawCheckBox        matlab.ui.control.CheckBox
        CleanupSorterCopyCheckBox matlab.ui.control.CheckBox
        CleanupBinCheckBox        matlab.ui.control.CheckBox
        CleanupEnvelopeCheckBox   matlab.ui.control.CheckBox   % Visualize's envelopes (display caches)
        CleanupStepCheckBoxes     matlab.ui.control.CheckBox   % one per step that writes files; Tag = the step name
        CleanupMethodDropDown     matlab.ui.control.DropDown   % where removed files go: "delete" | "recycle" | "move"
        CleanupDestField          matlab.ui.control.EditField  % the folder for "move"
        CleanupDestButton         matlab.ui.control.Button
        CleanupIfExistsLabel      matlab.ui.control.Label
        CleanupIfExistsDropDown   matlab.ui.control.DropDown   % a file already at its place in the folder: "skip" | "overwrite" | "version"
        CleanupMethodNote         matlab.ui.control.Label
        CleanupPreviewButton      matlab.ui.control.Button
        CleanupRunButton          matlab.ui.control.Button
        CleanupSummaryLabel       matlab.ui.control.Label
        CleanupSearchField        matlab.ui.control.EditField
        CleanupSubjectDropDown    matlab.ui.control.DropDown
        CleanupTable              matlab.ui.control.Table
        CleanupShowKeptCheckBox   matlab.ui.control.CheckBox
        CleanupShownLabel         matlab.ui.control.Label
        CleanupSelectButtons      matlab.ui.control.Button   % All / None / Only / Invert visible
        CleanupLogArea            matlab.ui.control.TextArea

        % --- Signals tab (config Signals; gather/applyConvertConfig) ---
        SigEnableCheckBox       matlab.ui.control.CheckBox
        ConvOutputDirField      matlab.ui.control.EditField
        ConvBrowseOutputButton  matlab.ui.control.Button
        ConvSuffixField         matlab.ui.control.EditField
        ConvMatVersionDropDown  matlab.ui.control.DropDown
        ConvSeparateFilesCheckBox matlab.ui.control.CheckBox
        ConvLFPCheckBox         matlab.ui.control.CheckBox     % Compute: (always in view, above the settings tabs)
        ConvMUACheckBox         matlab.ui.control.CheckBox
        ConvSPIKECheckBox       matlab.ui.control.CheckBox
        ConvAUXCheckBox         matlab.ui.control.CheckBox
        SigOverwriteLFPCheckBox   matlab.ui.control.CheckBox   % Overwrite existing: Signals.LFP_Overwrite (always in view)
        SigOverwriteMUACheckBox   matlab.ui.control.CheckBox   % ... MUA_Overwrite
        SigOverwriteSPIKECheckBox matlab.ui.control.CheckBox   % ... SPIKE_Overwrite
        SigOverwriteAUXCheckBox   matlab.ui.control.CheckBox   % ... AUX_Overwrite (and CSD_Overwrite below)
        SigSummaryLabel         matlab.ui.control.Label        % one line: computed, replaced, kept (syncConvertEnableStates)
        SigSettingsTabs         matlab.ui.container.TabGroup   % LFP | MUA | SPIKE | AUX | CSD | Channels & artifacts | Output
        SigLFPTab               matlab.ui.container.Tab        % a signal's tab: "(off)" while it is not computed
        SigMUATab               matlab.ui.container.Tab
        SigSPIKETab             matlab.ui.container.Tab
        SigAUXTab               matlab.ui.container.Tab
        SigBlankArtifactsCheckBox matlab.ui.control.CheckBox   % erase the artifact periods before deriving
        SigRefLFPCheckBox       matlab.ui.control.CheckBox     % the common reference subtracted from the LFP
        SigRefMUACheckBox       matlab.ui.control.CheckBox     % ... from the MUA
        SigRefSPIKECheckBox     matlab.ui.control.CheckBox     % ... from the SPIKE band
        SigICALFPCheckBox       matlab.ui.control.CheckBox     % the ICA components removed from the LFP (Signals.LFP_ICA)
        SigICAMUACheckBox       matlab.ui.control.CheckBox     % ... from the MUA
        SigICASPIKECheckBox     matlab.ui.control.CheckBox     % ... from the SPIKE band
        ConvLFPFsField          matlab.ui.control.NumericEditField
        ConvLFPHighpassCheckBox matlab.ui.control.CheckBox
        ConvLFPHighpassField    matlab.ui.control.NumericEditField
        ConvLFPLowpassCheckBox  matlab.ui.control.CheckBox
        ConvLFPLowpassField     matlab.ui.control.NumericEditField
        ConvLFPNotchCheckBox    matlab.ui.control.CheckBox
        ConvLFPNotchField       matlab.ui.control.EditField
        ConvLFPNotchBWField     matlab.ui.control.NumericEditField
        ConvMUAFsField          matlab.ui.control.NumericEditField
        ConvMUAIntegrationField matlab.ui.control.NumericEditField
        ConvMUALoField          matlab.ui.control.NumericEditField
        ConvMUAHiField          matlab.ui.control.NumericEditField
        ConvSpikeOrigCheckBox   matlab.ui.control.CheckBox
        ConvSpikeFsField        matlab.ui.control.NumericEditField
        ConvSpikeLoField        matlab.ui.control.NumericEditField
        ConvSpikeHiField        matlab.ui.control.NumericEditField
        ConvLabelFieldDropDown  matlab.ui.control.DropDown
        ConvExcludeHandlingDropDown matlab.ui.control.DropDown
        ConvKeepChannelsField   matlab.ui.control.EditField
        ConvBadModeDropDown     matlab.ui.control.DropDown
        ConvBadThresholdField   matlab.ui.control.NumericEditField
        ConvBadListField        matlab.ui.control.EditField
        ConvRemapField          matlab.ui.control.EditField
        ConvCSDCheckBox         matlab.ui.control.CheckBox     % ... CSD (Signals.CSD)
        SigOverwriteCSDCheckBox   matlab.ui.control.CheckBox   % ... CSD_Overwrite
        SigCSDTab               matlab.ui.container.Tab
        SigRefCSDCheckBox       matlab.ui.control.CheckBox     % ... from the CSD's potentials
        SigICACSDCheckBox       matlab.ui.control.CheckBox     % ... from the CSD's potentials (Signals.CSD_ICA)
        ConvCSDFsField          matlab.ui.control.NumericEditField   % the CSD tab: the potentials' rate and filters (Signals.CSD_Fs ... CSD_NotchBW)
        ConvCSDHighpassCheckBox matlab.ui.control.CheckBox
        ConvCSDHighpassField    matlab.ui.control.NumericEditField
        ConvCSDLowpassCheckBox  matlab.ui.control.CheckBox
        ConvCSDLowpassField     matlab.ui.control.NumericEditField
        ConvCSDNotchCheckBox    matlab.ui.control.CheckBox
        ConvCSDNotchField       matlab.ui.control.EditField
        ConvCSDNotchBWField     matlab.ui.control.NumericEditField
        ConvCSDMethodDropDown   matlab.ui.control.DropDown     % the estimate (Signals.CSD_Method ... CSD_StepUm)
        ConvCSDLayoutDropDown   matlab.ui.control.DropDown
        ConvCSDColumnsDropDown  matlab.ui.control.DropDown
        ConvCSDGridDropDown     matlab.ui.control.DropDown
        ConvCSDStepUmField      matlab.ui.control.NumericEditField
        ConvCSDCondField        matlab.ui.control.NumericEditField   % tissue and smoothing (iCSD; CSD_Cond ... CSD_SurfaceMm)
        ConvCSDCondTopField     matlab.ui.control.EditField          % blank = NaN
        ConvCSDDiamField        matlab.ui.control.NumericEditField
        ConvCSDSmoothField      matlab.ui.control.NumericEditField
        ConvCSDThreePointCheckBox matlab.ui.control.CheckBox
        ConvCSDVakninCheckBox   matlab.ui.control.CheckBox
        ConvCSDSurfaceField     matlab.ui.control.EditField          % blank = NaN
        ConvCSDKSelectDropDown  matlab.ui.control.DropDown     % kCSD (Signals.CSD_KSelect ... CSD_KExtMm)
        ConvCSDKRField          matlab.ui.control.NumericEditField
        ConvCSDKLambdaField     matlab.ui.control.NumericEditField
        ConvCSDKRsField         matlab.ui.control.EditField
        ConvCSDKLambdasField    matlab.ui.control.EditField
        ConvCSDKSampleNField    matlab.ui.control.NumericEditField
        ConvCSDKHField          matlab.ui.control.NumericEditField
        ConvCSDKNSourcesField   matlab.ui.control.NumericEditField
        ConvCSDKSrcTypeDropDown matlab.ui.control.DropDown
        ConvCSDKExtField        matlab.ui.control.NumericEditField
        ConvCSDKFolderField     matlab.ui.control.EditField    % kCSD-python on this computer: AppPrefs group CSD, not the config
        ConvCSDKBrowseFolderButton matlab.ui.control.Button
        ConvCSDKPythonField     matlab.ui.control.EditField
        ConvCSDKBrowsePythonButton matlab.ui.control.Button
        ConvResetButton         matlab.ui.control.Button
        ConvTargetsTable        matlab.ui.control.Table
        ConvPlanDetailLabel     matlab.ui.control.Label        % the selected plan row's status and note in full
        RunStepSignalsButton    matlab.ui.control.Button
        ConvRefreshButton       matlab.ui.control.Button

        % --- Spikes tab ---
        SpkEnableCheckBox    matlab.ui.control.CheckBox
        SpkFilterCheckBox    matlab.ui.control.CheckBox
        SpkBandLoField       matlab.ui.control.NumericEditField
        SpkBandHiField       matlab.ui.control.NumericEditField
        SpkFilterOrderField  matlab.ui.control.NumericEditField
        SpkPolarityDropDown  matlab.ui.control.DropDown
        SpkThreshMethodDropDown matlab.ui.control.DropDown
        SpkThresholdLabel    matlab.ui.control.Label      % "Threshold (x noise MAD)", follows the method
        SpkThreshScopeDropDown  matlab.ui.control.DropDown   % Spikes.ThresholdScope
        SpkThresholdField    matlab.ui.control.EditField
        SpkMaxAmpField       matlab.ui.control.EditField
        SpkAlignDropDown     matlab.ui.control.DropDown
        SpkAlignWindowField  matlab.ui.control.NumericEditField
        SpkMinPeriodField    matlab.ui.control.NumericEditField
        SpkCoincModeDropDown matlab.ui.control.DropDown           % Spikes.Coincidence: remove / tag / none
        SpkCoincRadiusField  matlab.ui.control.NumericEditField   % Spikes.CoincidenceRadiusUm
        SpkCoincJitterField  matlab.ui.control.NumericEditField   % Spikes.CoincidenceJitterMs
        SpkNeighborsButton   matlab.ui.control.Button             % opens the SpikeNeighborsDialog
        SpkWaveformsCheckBox matlab.ui.control.CheckBox           % its text names the sample the window is centered on (Align)
        SpkWinBeforeField    matlab.ui.control.NumericEditField
        SpkWinAfterField     matlab.ui.control.NumericEditField
        SpkWaveSourceDropDown matlab.ui.control.DropDown
        SpkEdgeDropDown      matlab.ui.control.DropDown
        SpkChannelsDropDown  matlab.ui.control.DropDown
        SpkChannelListField  matlab.ui.control.EditField
        SpkArtifactModeDropDown matlab.ui.control.DropDown   % artifact periods: reject / erase / none
        SpkChunkField        matlab.ui.control.EditField
        SpkEdgePadField      matlab.ui.control.EditField
        SpkOutputDirField    matlab.ui.control.EditField
        SpkBrowseOutputButton matlab.ui.control.Button
        SpkSuffixField       matlab.ui.control.EditField
        SpkOverwriteCheckBox matlab.ui.control.CheckBox
        SpkMatVersionDropDown matlab.ui.control.DropDown
        SpkDatasetDropDown   matlab.ui.control.DropDown
        SpkPreviewButton     matlab.ui.control.Button
        SpkPreviewSecondsField matlab.ui.control.NumericEditField
        SpkPreviewLabel      matlab.ui.control.Label
        SpkPreviewTable      matlab.ui.control.Table
        SpkStabilityButton   matlab.ui.control.Button             % Threshold over time... (its UserData: the spikes file, syncSpikesEnableStates)
        SpkNeighborsDialog = []                                   % the open SpikeNeighborsDialog ([] when none)
        RunStepSpikesButton  matlab.ui.control.Button

        % --- Export tab ---
        ExpEnableCheckBox    matlab.ui.control.CheckBox
        ExpNWBCheckBox       matlab.ui.control.CheckBox
        ExpNWBLocationField  matlab.ui.control.EditField
        ExpNWBSpeciesField   matlab.ui.control.EditField
        ExpNWBSexDropDown    matlab.ui.control.DropDown
        ExpNWBAgeField       matlab.ui.control.EditField
        ExpNWBTimeZoneField  matlab.ui.control.EditField
        ExpNWBExperimenterField matlab.ui.control.EditField
        ExpNWBLabField       matlab.ui.control.EditField
        ExpNWBInstitutionField matlab.ui.control.EditField
        ExpNWBPythonField    matlab.ui.control.EditField
        ExpNWBCondaField     matlab.ui.control.EditField
        ExpNWBInspectCheckBox matlab.ui.control.CheckBox
        ExpSignalsField      matlab.ui.control.EditField
        ExpUnitsCheckBox     matlab.ui.control.CheckBox
        ExpGroupsField       matlab.ui.control.EditField
        ExpEventsCheckBox    matlab.ui.control.CheckBox
        ExpOutputDirField    matlab.ui.control.EditField
        ExpBrowseOutputButton matlab.ui.control.Button
        ExpOverwriteCheckBox matlab.ui.control.CheckBox
        ExpTargetsTable      matlab.ui.control.Table
        RunStepExportButton  matlab.ui.control.Button
        ExpRefreshButton     matlab.ui.control.Button

        % --- Analysis tab (config Analysis; the analysis config is read from its file) ---
        AnaEnableCheckBox    matlab.ui.control.CheckBox
        AnaConfigField       matlab.ui.control.EditField     % Analysis.ConfigFile
        AnaBrowseButton      matlab.ui.control.Button
        AnaOpenAppButton     matlab.ui.control.Button        % open it in EphysFigGenApp (onOpenAnalysisConfig)
        AnaReloadButton      matlab.ui.control.Button        % read the file again (refreshAnalysisSummary)
        AnaSummaryLabel      matlab.ui.control.Label         % name, alignment, figures, report, checks
        AnaFiguresTable      matlab.ui.control.Table         % its figures: id, what each observes (or "across sessions"), panel types, enabled
        AnaFiguresCheckBox   matlab.ui.control.CheckBox      % Analysis.Figures
        AnaReportCheckBox    matlab.ui.control.CheckBox      % Analysis.Report
        AnaTargetsTable      matlab.ui.control.Table         % the step's plan
        RunStepAnalysisButton matlab.ui.control.Button
        AnaOpenReportButton  matlab.ui.control.Button        % onOpenAnalysisOutput("report")
        AnaOpenFiguresButton matlab.ui.control.Button        % onOpenAnalysisOutput("figures")
        AnaRefreshButton     matlab.ui.control.Button

        % --- Flow tab ---
        FlowRefreshButton matlab.ui.control.Button
        FlowSaveButton    matlab.ui.control.Button
        FlowOpenButton    matlab.ui.control.Button
        FlowViewDropDown  matlab.ui.control.DropDown   % every parameter | data-flow overview (a preference)
        FlowLayoutDropDown matlab.ui.control.DropDown
        FlowDirectionDropDown matlab.ui.control.DropDown   % top to bottom | left to right (a preference)
        FlowHideCheckBox  matlab.ui.control.CheckBox   % Hide unused (a preference)
        FlowSummaryLabel  matlab.ui.control.Label
        FlowHTML          matlab.ui.control.HTML
        % Controls a click in the Diagram marked, with the look to put back
        % (onFlowNavigate / clearFlowHighlight).
        FlowHighlight struct = struct('Control', {}, 'Saved', {})
        % The zoom each Diagram view was left in (a field per view: overview,
        % detail_tree, detail_steps), handed back to its page on a redraw
        % (onFlowNavigate / refreshFlowChart, flowZoom).
        FlowZoom struct = struct()

        % --- Run tab ---
        RunBehaviorCheckBox  matlab.ui.control.CheckBox
        RunArtifactsCheckBox matlab.ui.control.CheckBox
        RunSortingCheckBox   matlab.ui.control.CheckBox
        RunKSAtOnceLabel     matlab.ui.control.Label
        RunKSAtOnceSpinner   matlab.ui.control.Spinner       % Sorting.MaxConcurrent
        RunKSDevicesField    matlab.ui.control.EditField      % Sorting.Devices ("cuda:0, cuda:1")
        RunKSQueueCheckBox   matlab.ui.control.CheckBox       % hand waiting runs to the monitor (a preference)
        RunSignalsCheckBox   matlab.ui.control.CheckBox
        RunSpikesCheckBox    matlab.ui.control.CheckBox
        RunExportCheckBox    matlab.ui.control.CheckBox
        RunAnalysisCheckBox  matlab.ui.control.CheckBox
        RunParallelCheckBox  matlab.ui.control.CheckBox
        RunMaxWorkersField   matlab.ui.control.EditField
        % Copy outputs (the config's Transfer section; gatherTransferSection)
        RunTransferCheckBox  matlab.ui.control.CheckBox       % Transfer.Enabled
        RunTransferDestField matlab.ui.control.EditField      % Transfer.Destination
        RunTransferBrowseButton matlab.ui.control.Button
        RunTransferMethodDropDown matlab.ui.control.DropDown  % Transfer.Method: "copy" | "move"
        RunTransferWhenDropDown   matlab.ui.control.DropDown  % Transfer.When: "step" | "run"
        RunTransferIfExistsDropDown matlab.ui.control.DropDown % Transfer.IfExists: "version" | "overwrite" | "skip"
        RunTransferHashCheckBox   matlab.ui.control.CheckBox  % Transfer.Verify "hash"
        RunAnalysisCopyCheckBox   matlab.ui.control.CheckBox  % AnalysisCopy.Enabled
        RunSelectionLabel    matlab.ui.control.Label
        RunValidateButton    matlab.ui.control.Button
        RunPlanButton        matlab.ui.control.Button       % Show plan
        RunBanner            matlab.ui.control.Label        % red: Sorting.DryRun is ticked (syncRunBanner)
        RunButton            matlab.ui.control.Button
        RunDryButton         matlab.ui.control.Button
        RunCancelButton      matlab.ui.control.Button
        RunIssuesTable       matlab.ui.control.Table
        RunOverallBar        matlab.ui.container.GridLayout   % see setRunBar
        RunOverallText       matlab.ui.control.Label
        RunStepBar           matlab.ui.container.GridLayout
        RunStepText          matlab.ui.control.Label
        RunStepLabel         matlab.ui.control.Label
        RunTimeLabel         matlab.ui.control.Label          % the time left and elapsed, beside RunStepLabel (onPipelineProgress)
        RunResultsTable      matlab.ui.control.Table
        RunLogArea           matlab.ui.control.TextArea
        RunKSLabel           matlab.ui.control.Label
        RunKSStopRunsButton  matlab.ui.control.Button         % stop running sorting runs (onStopKSRuns)
        RunKSStopQueueButton matlab.ui.control.Button         % drop the queued sorting runs (onStopKSQueue)
        RunTransferLabel     matlab.ui.control.Label          % where the output copies are (showTransferProgress)
        RunTransferBar       matlab.ui.container.GridLayout   % see setRunBar
        RunTransferStopButton matlab.ui.control.Button        % stop the output copies (onStopTransfers)
        RunSplitGrid         matlab.ui.container.GridLayout   % right side: progress / results / log | diagram
        RunDiagramPanel      matlab.ui.container.Panel
        RunDiagramHTML       matlab.ui.control.HTML           % runDiagramHTML; Data from refreshRunDiagram
        RunLeftGrid          matlab.ui.container.GridLayout   % the tab's grid: Steps panel over Resource use
        RunMonitorPanel      matlab.ui.container.Panel        % Resource use, under the Steps panel
        RunMonitorBars       matlab.ui.container.GridLayout   % CPU, memory, disk, GPU (see setRunBar)
        RunMonitorTexts      matlab.ui.control.Label          % ... their figures
        RunMonitorNote       matlab.ui.control.Label
    end

    properties (SetObservable)
        % Watched by the Spikes tab (buildSpikesTab): each time one is set
        % while that tab is shown, the tab's Threshold over time... button
        % looks for the active dataset's spikes file again.
        TabState (1,:) string = string.empty(1, 0)   % each tab's status: off / ok / warn / error / busy / neutral (syncTabStrip)
        % The active dataset (index into Project.Datasets, 0 = none): what the
        % single-dataset controls on every tab work on. Set by selectDataset,
        % and by onScan, which finds the same recording in the new project.
        SelectedDatasetIdx (1,1) double = 0
    end

    properties
        Project EphysProject = EphysProject.empty
        % The dataset the running pipeline is on (index into Project.Datasets,
        % 0 = none): its Project-table row is marked and scrolled to
        % (onPipelineProgress, highlightDatasetRow).
        RunningDatasetIdx (1,1) double = 0
        DatasetPickers matlab.ui.control.DropDown   % every tab's Dataset box (datasetPicker)
        % What each dataset's files say of how far it is processed (its sort,
        % the files a step or a prefetch kept: datasetFileFacts), by dataset
        % key, for the Dataset boxes' notes and the Project table. Read by
        % every table rebuild and kept (datasetFacts, refreshDatasetFacts).
        % A containers.Map, made on first use.
        DatasetFileFacts = []
        HiddenSelectedKeys (1,:) string = string.empty(1,0)   % ticked dataset keys hidden by the token filters
        DatasetsColumnOrder (1,:) string = string.empty(1,0)  % datasets-table variables in display order (a preference)
        TableSorts (1,1) struct = struct()   % each sortable table's remembered sort, a TableSort state by table id (a preference; tableSort)
        % The shanks hidden on the Artifacts plot's and the Visualize tab's
        % Shanks rows, by probe file name: per plot, one entry (probe, hidden)
        % for each probe with a shank hidden (a preference; shankMemory).
        HiddenShanks (1,1) struct = struct('Artifacts', struct('probe', {}, 'hidden', {}), ...
            'Visualize', struct('probe', {}, 'hidden', {}))

        % --- config model ---
        Config EphysPipelineConfig = EphysPipelineConfig()   % working copy
        SavedConfigStruct struct = struct()                   % last saved / opened state
        Applying (1,1) logical = false     % true while applyConfig pushes values (suppresses onConfigChanged)
        % Config values a control could not show while applyConfig pushed a
        % config ("Section.Field = value (shown as ...)"; setControlValue).
        ApplyRejected (1,:) string = string.empty(1,0)
        RecentConfigs (1,:) string = string.empty(1,0)
        ScriptFolder (1,1) string = ""

        % --- run state ---
        Pipe = []                          % the EphysPipeline being run (for Cancel)
        % The last Run's Results table (Step, Dataset, Status, Message,
        % Output, Seconds), kept while a Plan fills the results table: the
        % monitor restates a background run's row here as the run ends.
        RunResults table = EphysPipeline.emptyResults()
        RunActive (1,1) logical = false
        % The Run tab diagram's model: phase, times, results so far, one entry
        % per step (resetRunDiagram / updateRunDiagram / finishRunDiagram).
        RunDiagram struct = struct('phase', "idle")
        % The time left of the step under way (onPipelineProgress): a
        % ProgressClock started at the step's first event, and that step.
        RunStepClock = []
        RunClockStep (1,1) string = ""
        % The resource sampler (resource_monitor.ps1) being shown: its folder
        % ("" = none), launch time and interval, and the timer reading it.
        ResourceMonitor struct = struct('dir', "", 'started', NaT, 'interval', 2)
        ResourceMonitorTimer = []

        % Probe tab selection state.
        ProbePaths (1,:) string = string.empty(1,0)
        SelectedProbeRow (1,1) double = 0

        % Background Kilosort4 runs awaiting completion + the polling timer.
        KSRuns struct = EphysPipeline.emptyRuns()
        % Runs whose files are written, waiting for the monitor to start them
        % when a slot frees (queueKSRun): the dataset, the prepared result and
        % the root of the project it was queued in (keepKSRuns keeps it there).
        KSQueue struct = struct('Name', {}, 'dataset', {}, 'prepared', {}, 'root', {})
        KSMonitorTimer = []
        KSPolling (1,1) logical = false   % pollKSRuns is under way: a timer tick that comes in meanwhile does nothing

        % Output transfers (OutputTransfer) the Run tab follows: each Run's
        % copies of its outputs, until they are done (followTransfer), the
        % timer that polls them, and the rate history of their progress row.
        Transfers OutputTransfer = OutputTransfer.empty(1, 0)
        TransferMonitorTimer = []
        TransferRateHistory (:,2) double = zeros(0, 2)   % [seconds bytes] samples (showTransferProgress)
        TransferClock = []                                % ProgressClock from the first sample (time left)

        % Datasets whose files for the analysis app wait for a background sort to end
        % (AnalysisCopy; copyAnalysisFilesAfterRun): the dataset and the results folder
        % of the sort it waits for. analysisCopySortEnded copies them when it ends.
        AnalysisCopyWaiting struct = struct('dataset', {}, 'resultsDir', {})

        % --- Visualize interaction state (display-only, in-memory) ---
        Viewer = []                % EphysTraceViewer on VizAxes
        % The dataset the plot shows (may differ from the active one). A
        % handle, so a rescan that rebuilds the datasets cannot point it at
        % another recording (onScan rebinds it to the same folder).
        VizDataset EphysDataset = EphysDataset.empty
        % What was loaded for it (onPlotVisualization): sources (its
        % EphysTraceSource array), units, detected, layers, notes, events
        % (EphysTraceViewer.eventLines) and eventsNote (where they came from).
        VizData = []
        VizHelpFig = []            % the "?" window (showVizHelp)
        % The spectrum window (onSpectrum): the SpectrumViewer, the plot it
        % follows, what its signals were made for (spectrumView), the channel
        % picked on a plot (NaN = none) and the listener on the Artifacts
        % plot's time limits.
        Spectrum = []
        SpectrumFrom (1,1) string = ""     % "visualize" | "artifacts"
        SpectrumKind (1,1) string = ""
        SpectrumChannel (1,1) double = NaN
        SpectrumListener = []
        VizSourceKind (1,1) string = "recording"   % the kind shown, kept across datasets
        VizShankKey (1,1) string = ""              % the probe file the Shanks row and probe order are for: the same keeps them (syncVizShanks)
        VizGesture (1,1) string = ""               % "pan" | "seek" while a button is held
        VizSVGFolder (1,1) string = ""             % where the last SVG of the view was saved

        % --- Artifacts tab viewer (in memory; showArtifactView / drawArtifactView) ---
        % intervals: the last preview's detected artifacts (recording-relative
        % s) and previewed: whether a preview ran for the active dataset;
        % settings: the detection settings it ran with (a change makes it
        % stale); summary: its analyzeArtifacts result (the per-channel
        % table); chunk: the last chunk read, for readers without random
        % access; win: the window being drawn; free: the stretch of the
        % recording shown instead of an artifact ([start end] s; [] = the
        % artifact of the spinner); drawn: what the axes show
        % (the window's key, its full time span and envelope resolution, the
        % channels of its lanes, top first, and their spacing, and heat: the
        % heatmap drawn under them, "off" | "component" | "removed" | "signal");
        % gain: the voltage scale (onArtViewInput); layout / layoutKey: the
        % active dataset's channelLayout and the dataset + probe it is for;
        % layoutProbe: that probe file alone (a dataset on the same probe
        % keeps the probe-order checkbox and the Shanks row's selection;
        % syncArtProbeControls);
        % mods: the modifier keys held (wheel events carry none); edit: a
        % bound being moved (onArtViewInput): armed while Ctrl is held,
        % bound "on" / "off" while one is dragged to time x (ms), and the
        % pointer and axes interactions to put back after; mark: Mark
        % artifacts (onArtViewInput): on while it is, x0 the time (s) a
        % drag marking a manual period started at (NaN when none), and the
        % axes interactions to put back after; kind "mark" or "measure"
        % (Measure: the drag selects a stretch to score instead). sel: the
        % stretch measured ([t0 t1] s, [] when none), on the window drawn.
        % wide: the window ([t0 t1] s) a zoom out past an artifact's window
        % widened it to, joined to its Context ([] = Context's alone);
        % nextView: the view ([t0 t1] s) the next draw of a new window starts
        % on, set by that zoom out ([] = the whole window; onArtViewInput).
        % panned: a pan moved the window read along the recording (it is then
        % wide, or free, exactly: a margin around the view; artStretch);
        % pan: the drag under way over the plot or the strip ([] = none);
        % pressed: the mouse button is down (pressed on this tab);
        % reading: a pan's read is under way (another waits for it);
        % lane: the first lane shown once the lanes were scrolled, in lane
        % order (0 = the channels the artifact is largest on); hold: the
        % next draws keep the channels' ranking and the voltage fit of the
        % last one (held: key, the settings they were worked out with, ord,
        % fit), so that a pan or a lane scroll does not rescale the plot.
        % drawn.all: every channel the lanes can scroll through, in order.
        % events: the digital lines drawn (artEventLines): key, the dataset
        % they are of ("" = none looked for yet), E its event lines
        % (EphysTraceViewer.eventLines, E.show: picked in Lines), note
        % where they came from (datasetEventLines).
        ArtView struct = struct('intervals', zeros(0, 2), 'previewed', false, ...
            'settings', struct(), 'fingerprint', "", 'summary', [], 'chunk', [], 'win', [], 'free', [], ...
            'wide', [], 'nextView', [], 'panned', false, 'pan', [], 'pressed', false, 'reading', false, ...
            'lane', 0, 'hold', false, 'held', struct('key', "", 'ord', [], 'fit', 1), 'events', struct('key', "", 'E', [], 'note', ""), ...
            'drawn', struct('key', [], 'span', [0 1], 'factor', 1, 'decimated', false, ...
                'ch', zeros(1, 0), 'all', zeros(1, 0), 'spacing', 1, 'heat', "off"), 'gain', 1, ...
            'layout', [], 'layoutKey', "", 'layoutProbe', "", 'mods', strings(1, 0), ...
            'edit', struct('armed', false, 'bound', "", 'x', NaN, 'pointer', 'arrow', 'interactions', []), ...
            'mark', struct('on', false, 'x0', NaN, 'interactions', [], 'kind', "mark"), 'sel', [])
        % The automatic artifact detections of this session, by dataset
        % folder and what decides them (EphysPipeline.detectionKey): what
        % Detect / Preview found, a detection the tab showed from
        % <Name>_artifacts.json, and those an ICA fit made. Every pipeline
        % the app builds keeps its detections here (buildPipeline), so an
        % ICA fit with Detection placed before ICA leaves out the periods
        % found already instead of detecting again (prepareICAInDialog). A
        % containers.Map, made on first use (artDetectionStore).
        ArtDetections = []
        % The strip under the Artifacts tab's plot (drawArtifactOverview): an
        % EphysTraceOverview on ArtOverviewAxes, and the EphysTraceEnvelope of
        % the active dataset's recording as stored that it draws the signal
        % from ([] = none yet).
        ArtOverview = []
        ArtEnvelope = []
        % Where the ICA components are active, on that strip: the
        % EphysTraceEnvelope of EphysTraceSource.components of the active
        % dataset's ICA model (the ICA components window's while it is open;
        % [] = none), and what it gives for the strip's pixel columns
        % (icaActivity: key, the envelope's file, fingerprint and the strip's
        % width; t, each column's first sample (s); amp, [nCol x nComp]
        % single, each component's largest excursion in the column, uV;
        % block, the samples a column spans), kept until the key changes.
        ArtICAEnvelope = []
        ArtICAActivity = []

        % Figure wheel / key / button handlers installed before
        % routeFigureInput: they get the events when neither the Artifacts
        % nor the Visualize tab is showing (the buttons: when the Artifacts
        % tab is not).
        FigInput struct = struct('scroll', [], 'key', [], 'release', [], 'down', [], 'up', [])

        % --- Trials tab state (in memory; the pairing is saved via Approve) ---
        TrialsEvents = []                    % EphysDataset.digitalEvents(Relabel=false) of the loaded dataset (native-keyed; see namedTrialsEvents)
        TrialsEventsIdx (1,1) double = 0     % dataset index TrialsEvents belongs to
        TrialsPairing = []                   % EphysDataset.pairTrials result shown
        TrialsSession = []                   % EphysDataset.readBehavior trials of the loaded dataset
        TrialsParamColumns (1,:) string = string.empty(1,0)  % trial parameters shown as Trials-table columns (a preference)
        TrialsLabelParams (1,:) string = string.empty(1,0)   % trial parameters shown as trial labels in the Trials plot (a preference)
        TrialsColumnOrder (1,:) string = string.empty(1,0)   % Trials-table variables in display order (a preference)
        TrialsDerivedEvents = repmat(EphysPipelineConfig.defaults("DerivedEvent"), 1, 0)   % Behavior.DerivedEvents as edited (gatherBehaviorSection)
        TrialsDerivedDialog = []             % the open DerivedEventsDialog ([] when none)

        % --- Copy tab state (in memory) ---
        CopyFound = []                                  % findCopySessions table as found (Unpair / unstitch restores rows from it)
        CopySessions = []                               % the table shown: CopyFound after pairing and stitching by hand (DestDir updated by a copy)
        CopyTicked (:,1) logical = false(0, 1)          % Copy ticks, one per row
        CopyStatus (:,1) string = strings(0, 1)         % last copySessions CopyStatus per row
        CopyMessage (:,1) string = strings(0, 1)        % ... and its Message
        CopyJob = []                                    % copySessions job while a background copy runs ([] when idle)
        CopyRows (:,1) double = zeros(0, 1)             % CopySessions rows that job was made from, in order
        CopyMonitorTimer = []                           % timer polling CopyJob (startCopyMonitor)
        CopyCancelRequested (1,1) logical = false       % Cancel copy was pressed; the engine stops at once
        CopyClock = []                                  % ProgressClock from when the running batch was launched (rate and time left)
        CopyRateHistory (:,2) double = zeros(0, 2)      % [seconds, bytes] over the last few seconds
        CopyLiveRow (1,1) double = 0                    % CopySessions row the engine is inside (0: none)
        CopyLiveFrac (1,1) double = 0                   % how far through that row it is
        CopyLivePos (1,1) double = 0                    % its place in the batch: later rows are still waiting
        CopyLivePhase (1,1) string = ""                 % "copying" | "verifying" | "stitching" | "done"
        CopyScheduler CopySchedule = CopySchedule()     % this user's scheduled copy (a test points it elsewhere)
        CopyScheduleTimer = []                          % refreshes its state while a scheduled run is under way
        PrecomputeJob = []                              % SessionPrecompute job after Copy selected ([] when none runs)
        PrecomputeQueue (1,:) string = strings(1, 0)    % session folders waiting for that job to end
        PrecomputeTimer = []                            % polls PrecomputeJob (pollPrecompute)

        % --- Review (sorted output) state ---
        ReviewData = struct([])
        ReviewSelectedUnit (1,1) double = 0
        ReviewDatasetIdx (1,1) double = 0    % dataset the tab last showed (-1 = reload; syncReviewDataset)
        ReviewSorts struct = struct('dir', {}, 'name', {}, 'label', {})   % that dataset's sorted-output folders (syncReviewDataset)
        ReviewDatasetRows (1,:) double = zeros(1, 0)          % the dataset (index into Project.Datasets) of each row of ReviewDatasetTable.Data
        % What the Datasets table shows of each dataset's sort, by dataset key,
        % read once and again only when asked (refreshReviewDatasets). list: the
        % dataset's sorts (reviewSorts); choice: the folder of the one its Sort cell
        % picked for review ("" = the one in use).
        ReviewDatasetStats struct = struct('key', {}, 'folder', {}, 'cells', {}, 'sorts', {}, 'list', {}, 'choice', {})
        ReviewSpikeWaves = struct([])        % the last unit's spikes read for the shank plot (renderReviewUnitShank)
        ReviewShankKey (1,1) string = ""     % the probe file and shanks the Shanks row is for: the same keeps its selection (syncReviewShanks)

        % Epsych2 session summaries for the Project table's Behavior column,
        % by file (epsychSessionMeta, read again when the file changes;
        % refreshDatasetsTable). A containers.Map, made on first use.
        EpsychMetaCache = []

        % --- Synthetic tab state (in memory) ---
        SynthModel = []                      % the last preview: makeSyntheticRecording(PreviewOnly=true)

        % --- Clean up tab state (in memory) ---
        CleanupPlan = []                                        % planLocalCleanup table + Subject, Include ([] = no preview)
        CleanupPlanKeys (1,:) string = string.empty(1, 0)       % dataset keys it was made for
        CleanupRowMap (:,1) double = zeros(0, 1)                % CleanupPlan row of each CleanupTable.Data row
        CleanupMove = []                                        % cleanupMoveTargets for CleanupPlan's rows ([] = no move, folder or preview)

        % --- the last run error (Help > Report an issue sends it; issueReport) ---
        LastError MException = MException.empty(0, 1)   % what a run stopped on ([] when none)
        LastErrorTime (1,1) datetime = NaT              % when it was caught

        % --- startup ---
        Splash AppSplash = AppSplash.empty   % the startup window (AppSplash; isActive while the app starts, closed once it shows)
    end

    properties (Constant)
        PrefGroup = 'EphysPipelineApp'
        RepoURL = "https://github.com/dstolz/ephys_analysis"        % the repository the issue items file against
        WikiURL = "https://github.com/dstolz/ephys_analysis/wiki"   % the Help menu's pages
    end

    methods
        function obj = EphysPipelineApp(opts)
            % Construct behind the startup window (AppSplash): build the UI
            % hidden, restore preferences and the last config, scan its
            % project (startupScan), follow again the Kilosort4 runs going
            % when the app last closed; then show the window. On an error
            % the splash and the hidden window close and the error goes on.
            arguments
                opts.Splash (1,1) logical = ~batchStartupOptionUsed()   % no one watches a -batch run
            end
            [steps, weights] = startupSteps();
            obj.Splash = AppSplash("Ephys pipeline", steps, weights, Show=opts.Splash);
            unfinished = onCleanup(@() abandonStartup(obj)); %#ok<NASGU>
            obj.Splash.step("window", "Building the window ...");
            obj.buildUI();
            obj.Splash.step("prefs", "Restoring the preferences ...");
            obj.loadPreferences();
            obj.Splash.step("probes", "Reading the probe library ...");
            obj.refreshCopySchedule(Fill=true);
            obj.refreshProbeList();
            obj.updateTitle();
            obj.followKeptKSRuns();
            scanned = startupScan(obj);   % last: what it says stays in the status bar
            obj.Splash.step("show", "Drawing the window ...");
            fitTabGroup(obj);   % to the saved window size (loadPreferences)
            obj.Fig.Visible = "on";
            drawnow;
            obj.Splash.close();
            if scanned; obj.offerKeptKSQueue(); end   % it may ask: after the window shows

            if nargout == 0
                clear obj
            end
        end

        % --- UI construction ---
        buildUI(obj)
        buildMenus(obj)
        buildToolbar(obj)
        buildCopyTab(obj)
        buildProjectTab(obj)
        buildTrialsTab(obj)
        buildProbeTab(obj)
        buildArtifactsTab(obj)
        buildSortingTab(obj)
        buildSignalsTab(obj)
        buildSpikesTab(obj)
        buildExportTab(obj)
        buildAnalysisTab(obj)
        buildRunTab(obj)
        buildFlowTab(obj)
        buildVisualizeTab(obj)
        buildReviewTab(obj)
        buildSyntheticTab(obj)
        buildCleanupTab(obj)

        % --- config model ---
        cfg = gatherConfig(obj)
        rejected = applyConfig(obj, cfg, opts)
        setControlValue(obj, ctrl, value, name)
        onConfigChanged(obj)
        onFilterChanged(obj)
        updateTitle(obj)
        syncStepEnableStates(obj)
        syncTabStrip(obj)
        syncArtSettingsTabs(obj, issues)
        selectTab(obj, tab)
        P = gatherProjectSection(obj)
        applyProjectSection(obj, P)
        A = gatherAcquisitionSection(obj)
        applyAcquisitionSection(obj, A)
        onAcquisitionChanged(obj)
        applySelectionToTable(obj, P)
        S = gatherProbeSection(obj)
        applyProbeSection(obj, S)
        R = gatherReferenceSection(obj)
        applyReferenceSection(obj, R)
        I = gatherICASection(obj)
        applyICASection(obj, I)
        L = gatherLineNoiseSection(obj)
        applyLineNoiseSection(obj, L)
        D = gatherDenoiseSection(obj)
        applyDenoiseSection(obj, D)
        B = gatherBehaviorSection(obj)
        applyBehaviorSection(obj, B)
        A = gatherArtifactsSection(obj)
        applyArtifactsSection(obj, A)
        [S, errMsg] = gatherSortingSection(obj)
        applySortingSection(obj, S)
        cfg = gatherConvertConfig(obj)
        applyConvertConfig(obj, cfg)
        K = gatherSpikesSection(obj)
        applySpikesSection(obj, K)
        P = gatherParallelSection(obj)
        applyParallelSection(obj, P)
        X = gatherTransferSection(obj)
        applyTransferSection(obj, X)
        onTransferControlsChanged(obj)
        onBrowseTransferDest(obj)
        X = gatherAnalysisCopySection(obj)
        applyAnalysisCopySection(obj, X)
        X = copyAnalysisFiles(obj, datasets)
        copyAnalysisFilesAfterRun(obj, pipe)
        analysisCopySortEnded(obj, run, state)
        E = gatherExportSection(obj)
        applyExportSection(obj, E)
        A = gatherAnalysisSection(obj)
        applyAnalysisSection(obj, A)
        onNewConfig(obj)
        onOpenConfig(obj)
        ok = openConfigFile(obj, file)
        ok = onSaveConfig(obj)
        ok = onSaveConfigAs(obj)
        onExportConfigCopy(obj)
        onGenerateScript(obj, kind)
        onCreateSyntheticProject(obj)
        a = onOpenAnalysisApp(obj, idx)
        dlg = onCopyForAnalysis(obj)
        S = createSyntheticProject(obj, root, opts)
        ok = confirmDiscard(obj)
        addRecentConfig(obj, file)
        refreshRecentMenu(obj)
        p = defaultConfigFolder(obj)

        % --- running ---
        pipe = buildPipeline(obj)
        tf = projectAtRoot(obj, root)
        tf = refuseWhileRunning(obj, what)
        runPipeline(obj, opts)
        choice = confirmRun(obj, steps, n)
        alertFailedDatasets(obj, R)
        reportFailure(obj, title, action, subject, cause, tryText, opts)
        alertNoProject(obj, title)
        onIssueActivated(obj, evt)
        [ok, tab] = openSetting(obj, target)
        syncRunBanner(obj)
        showTabReason(obj)
        syncProjectEmptyState(obj)
        onShowShortcuts(obj)
        onPipelineProgress(obj, evt)
        onRunStep(obj, step)
        onCancelRun(obj)
        onParallelControlsChanged(obj)
        onValidate(obj)
        showIssues(obj, issues)
        showRunResults(obj, T)
        onPlan(obj)
        refreshStepPlan(obj, step)
        runLog(obj, fmt, varargin)
        setRunBar(obj, bar, frac)
        resetRunDiagram(obj, steps, dryRun)
        updateRunDiagram(obj, evt)
        finishRunDiagram(obj, R, outcome, note)
        refreshRunDiagram(obj)
        html = runDiagramHTML(obj)
        startResourceMonitor(obj)
        stopResourceMonitor(obj)
        pollResourceMonitor(obj)
        showResourceSample(obj, S)

        % --- Copy tab ---
        onCopyFind(obj)
        onCopyRun(obj, dryRun)
        onCopyCancel(obj)
        startCopyMonitor(obj)
        stopCopyMonitor(obj)
        pollCopyJob(obj)
        setCopyRunning(obj, running)
        applyCopyResult(obj, sel, R)
        finishCopyRun(obj, R)
        showCopyProgress(obj, frac, msg, info)
        s = copySummaryText(obj, title, R)
        refreshCopyTable(obj)
        onCopyTableEdited(obj, evt)
        onCopySorted(obj, evt)
        onCopyPair(obj)
        onCopyStitch(obj)
        M = mergeCopyRows(obj, title, ask, mergeFcn)
        onCopyUnstitch(obj)
        onBrowseCopyFolder(obj, field)
        rememberCopyFolder(obj, field)
        forgetCopyFolders(obj, field, folders)
        onForgetCopyFolders(obj, field)
        roots = copyRecordingRoots(obj)
        copyLog(obj, msg)
        refreshCopySchedule(obj, opts)
        onCopyScheduleSave(obj)
        onCopyScheduleRemove(obj)
        onCopyScheduleRunNow(obj)
        onCopyScheduleLog(obj)
        steps = copyPrecomputeSteps(obj)
        [file, why] = copyPrecomputeConfig(obj)
        onCopyPrecomputeBrowse(obj)
        startPrecompute(obj, folders)
        pollPrecompute(obj)
        onCopyPrecomputeStop(obj)
        stopPrecomputeMonitor(obj)

        % --- Project tab ---
        onScan(obj)
        refreshDatasetsTable(obj, opts)
        onNameTokensChanged(obj, source)
        setNameTokenChecks(obj, tokenNames, shown)
        syncTokenFilters(obj, tokenNames, values)
        idx = tickedDatasetIndices(obj)
        onDatasetCellSelection(obj, evt)
        onDatasetsTableClicked(obj, evt)
        onEditTags(obj, idx)
        onEditVariables(obj, idx)
        onStitchRecordings(obj, idx, opts)
        onUnstitchRecording(obj, idx, opts)
        rescanReplaced(obj, gone, folders, text, hint)
        onAutoTags(obj, action, evt)
        onRefreshMetadata(obj)
        onSelectDatasets(obj, mode)
        onBrowseRoot(obj)
        onOpenFromDatabase(obj, folders)
        onBrowseOutput(obj)
        onBrowseBehaviorDir(obj)
        onAssociateBehavior(obj)
        onClearBehavior(obj)
        idx = selectedDatasetIndices(obj)
        applyConfigToProject(obj, P)
        applyArtifactConfigToProject(obj)
        ok = saveManifests(obj, ds)

        % --- the active dataset (Dataset menu, every tab's Dataset box, Project-table row) ---
        selectDataset(obj, idx, opts)
        d = currentDataset(obj)
        populateDatasetPickers(obj)
        refreshDatasetMenu(obj)
        refreshDatasetPickers(obj)
        refreshDatasetFacts(obj, idx)
        onDatasetStep(obj, dd, how)
        onViewManifest(obj, idx)
        v = onViewImpedance(obj, idx)
        [dd, box] = datasetPicker(obj, parent, tab, opts)   % opts: Buttons
        highlightDatasetRow(obj, opts)   % opts: Scroll, ScrollRunning

        % --- Tools panel (Project tab): the datasets in other programs ---
        idx = toolTargets(obj)
        syncToolsPanel(obj)
        syncNotesPanel(obj)
        onNotesEdited(obj)
        syncSourcePanel(obj)
        onOpenTool(obj, tool)
        [copied, msg] = onCopyManifests(obj, idx, opts)
        onOpenOutputFolder(obj, idx)

        % --- Trials tab ---
        onTrialsLoad(obj, mode)
        onTrialsPrefetch(obj)
        repairTrials(obj, cuts)
        refreshTrialsView(obj)
        refreshTrialsTable(obj)
        refreshTrialsPlot(obj)
        order = trialsColumnOrder(obj, shown)
        onTrialsTableMenu(obj, menu, evt)
        onTrialsPlotMenu(obj)
        clearTrialsView(obj)
        fillTrialsLines(obj, S)
        E = namedTrialsEvents(obj, S)
        onTrialsLinesEdited(obj, evt)
        setTrialsLineItems(obj, names, trialLine)
        syncTrialsButtons(obj)
        syncTrialsCuts(obj)
        onTrialsCutsChanged(obj)
        ok = onTrialsApprove(obj, status)
        onTrialsApproveNext(obj)
        onTrialsWriteBehavior(obj)
        onTrialsToWorkspace(obj, source)
        onTrialsSettingsChanged(obj)
        onTrialsDerivedEvents(obj)
        syncTrialsDerived(obj, preview)
        [E, D, failed, T] = trialsDerived(obj)

        % --- Artifacts tab ---
        onDetectArtifacts(obj)
        tf = showCachedArtifacts(obj)
        onArtifactControlsChanged(obj)
        refreshManualArtifactsTable(obj)
        onManualArtifacts(obj)
        refreshReferencePanel(obj)
        refreshICAPanel(obj)
        refreshLineNoisePanel(obj)
        onICAComponents(obj)
        refreshArtifactICA(obj)
        onICAFitTicked(obj)
        onRerunDenoising(obj, which)
        onSuggestReferenceExclude(obj)
        onReferenceExcludeEdited(obj)
        onLocalReference(obj)
        why = saveLocalReference(obj, d, map, probeFile, ticked)
        why = saveLocalReferenceDefault(obj, d, map, probeFile)
        onSuggestBadChannels(obj)
        onBadChannelsEdited(obj, scope)
        onClearManualArtifacts(obj, opts)
        showArtifactView(obj, span)
        drawArtifactView(obj)
        drawArtifactOverview(obj)
        tf = onArtViewInput(obj, kind, evt)
        syncArtProbeControls(obj)
        refreshArtChannelTable(obj)
        measureArtifactSelection(obj)
        showArtResults(obj, on)
        on = showPlotControls(obj, which, on)
        routeFigureInput(obj)

        % --- Visualize tab ---
        onPlotVisualization(obj)
        applyVizSettings(obj, what)
        onVizControlsChanged(obj, what)
        onVizViewChanged(obj)
        tf = onVizInput(obj, kind, evt)
        onVizButtonDown(obj)
        onVizButtonUp(obj)
        refreshVizShading(obj, draw)
        [iv, why, source] = vizDetectedIntervals(obj)
        tf = vizActive(obj)
        d = currentVizDataset(obj)
        updateVizArtStatus(obj)
        syncVizDataset(obj)
        loadVizEvents(obj, out, read)
        onVizReadEvents(obj)
        onVizEventJump(obj, direction)
        onVizSaveSVG(obj, file)
        V = onSpectrum(obj, which, opts)   % opts: Channel, Show
        followSpectrum(obj, which, ch)
        pickSpectrumChannel(obj, which, ch)
        showVizHelp(obj)

        % --- Probe tab ---
        refreshProbeList(obj)
        onProbeSelected(obj)
        onImportProbe(obj)
        onDesignProbe(obj)
        m = onOpenChannelMapper(obj)
        result = runProbeTool(obj, varargin)
        onAssignProbe(obj, scope)
        onAddProbeRule(obj)
        onRemoveProbeRule(obj)
        onApplyProbeRules(obj)
        onApplyExclude(obj, scope)
        onBrowseProbeFolder(obj)
        pf = selectedProbeFile(obj)
        onProbeRowSelected(obj, evt)
        onEditProbeJSON(obj)
        syncExcludeField(obj)
        selectProbeRow(obj, row)
        onProbeNotesEdited(obj, evt)
        saveProbeNotes(obj, pf, notes)
        p = defaultProbeFolder(obj)
        onUseSelectedProbeAsDefault(obj)

        % --- Sorting tab ---
        onBrowsePython(obj)
        onBrowseBinDir(obj)
        setDropIfMember(obj, dd, value, name)
        onOptimizeKS4ForProbe(obj, ifMissing)
        onResetKS4Params(obj)
        p = defaultPythonExe(obj)
        onUseSortingFolder(obj)
        onUseAutoSorting(obj)
        refreshSortingLabel(obj)
        onSorterChanged(obj)
        showSorterControls(obj, S)
        refreshSorterItems(obj, want)
        onFindSorters(obj)
        onResetSIParams(obj)
        txt = siDefaultParams(obj, sorter)
        onLaunchPhy(obj, idx)
        ok = launchPhy(obj, resultsDir, label, ds)
        startKSMonitor(obj)
        stopKSMonitor(obj)
        pollKSRuns(obj)
        queueKSRun(obj, d, res)
        onStopKSQueue(obj)
        onStopKSRuns(obj)
        stopKSRuns(obj, names)
        markKSResult(obj, name, output, status, message, addSeconds)
        keepKSRuns(obj, withQueue)
        followKeptKSRuns(obj)
        offerKeptKSQueue(obj)
        T = restoreKSQueue(obj, action)
        followTransfer(obj, X)
        pollTransfers(obj)
        showTransferProgress(obj)
        markTransferResult(obj, X, b)
        onStopTransfers(obj)
        stopTransferMonitor(obj)
        log(obj, fmt, varargin)
        appendLogLines(obj, lines)

        % --- Signals tab ---
        syncConvertEnableStates(obj)
        onConvertControlsChanged(obj)
        onResetConvertConfig(obj)
        onBrowseConvertOutput(obj)

        % --- Spikes / Export tabs ---
        syncSpikesEnableStates(obj)
        onSpikesControlsChanged(obj)
        onSpikesPreview(obj)
        onSpikesNeighbors(obj)
        fig = onSpikesStability(obj)
        onBrowseSpikesOutput(obj)
        onBrowseExportOutput(obj)

        % --- Analysis tab ---
        onAnalysisControlsChanged(obj, what)
        onBrowseAnalysisConfig(obj)
        a = onOpenAnalysisConfig(obj)
        refreshAnalysisSummary(obj)
        onOpenAnalysisOutput(obj, what)

        % --- Flow tab ---
        refreshFlowChart(obj)
        [html, summary] = flowChartHTML(obj, opts)
        [html, summary, model] = flowOverviewHTML(obj, opts)
        tf = hideUnused(obj)
        onFlowHideChanged(obj)
        onSaveFlowChart(obj)
        onOpenFlowChartInBrowser(obj)
        onFlowViewChanged(obj)
        onFlowLayoutChanged(obj)
        onFlowNavigate(obj, evt)
        ctrls = flowNavControls(obj, target)
        clearFlowHighlight(obj)

        % --- Review tab ---
        loadReviewResults(obj)
        renderReviewPlots(obj)
        renderReviewUnitShank(obj)
        C = reviewSpikeWaves(obj, chans, u)   % u: a row of ReviewData; the selected unit when omitted
        onBrowseReviewFolder(obj)
        onOpenReviewFolder(obj)
        onReviewOpenPhy(obj)
        syncReviewDataset(obj, opts)   % opts: Load
        refreshReviewDatasets(obj, opts)   % opts: Datasets
        onReviewDatasetSelected(obj, evt)
        showReviewSorts(obj, folder)
        onReviewSortEdited(obj, evt)
        folder = reviewSortChoice(obj, idx)
        onReviewRefresh(obj)
        onReviewUseSort(obj)
        onReviewUnitSelected(obj, evt)
        onReviewNoteEdited(obj, evt)
        onReviewAllUnits(obj)
        onReviewCriteriaChanged(obj)
        onReviewQCReport(obj)
        fig = onReviewUnitsFigure(obj)
        showReviewUnits(obj)

        % --- Synthetic tab ---
        ok = onSynthPreview(obj)
        renderSynthPreview(obj)
        onSynthGenerate(obj)
        T = generateSynthetic(obj, opts)
        onSynthDesign(obj, action)
        onSynthControlsChanged(obj)
        syncSynthControls(obj)
        D = gatherSynthDesign(obj)
        applySynthDesign(obj, D)
        [vars, names, widths] = synthColumns(obj, kind)
        [lines, params, trialLine] = synthSourceLists(obj)
        [args, acq] = synthGeneratorArgs(obj)
        root = synthOutputRoot(obj)
        [folder, why] = synthOutputFolder(obj, acq)

        % --- Clean up tab ---
        onCleanupPreview(obj)
        onCleanupRun(obj)
        R = runCleanup(obj, T)
        onCleanupMethodChanged(obj)
        onCleanupBrowseDest(obj)
        onCleanupSettingsChanged(obj, why)
        onCleanupFileTicked(obj, evt)
        onCleanupSelect(obj, how)
        refreshCleanupScope(obj)
        refreshCleanupTable(obj, part)
        changed = refreshCleanupMove(obj, look)

        % --- app-wide ---
        loadPreferences(obj)
        savePreferences(obj)
        s = tableSort(obj, id)
        onTableSorted(obj, id, evt)
        onTableSortMenu(obj, menu, id)
        clearTableSort(obj, id)
        onClose(obj, opts)
        stopTimers(obj)
        setStatus(obj, message, hint)
        hint = suggestNextStep(obj)
        onTabChanged(obj)
        url = helpURL(obj, page)
        onHelp(obj, page)
        onReportIssue(obj, kind)
        body = issueReport(obj, kind, opts)
        [url, truncated] = issueURL(obj, kind, title, body)
    end

    methods (Static)
        % --- methods defined in separate files ---
        result = runProbeToolWith(pythonExe, condaEnv, varargin)
    end
end


function [steps, weights] = startupSteps()
%startupSteps  The constructor's steps on the splash (AppSplash) and the seconds each takes (measured warm).
%   The tab steps are named by their tabs, in buildUI's order. Most of the
%   time goes where the hidden window is laid out, in one go when it shows
%   (setStatus paints nothing while the app starts; the tabs but Project
%   wait to be shown: revealTab). "scan" is a one-dataset project's.
S = { ...
    "window", 0.67; "Copy", 0.66; "Project", 0.71; "Trials", 0.76; "Visualize", 1.33; ...
    "Artifacts", 1.05; "Probe", 0.26; "Sorting", 0.92; "Signals", 0.46; "Spikes", 0.35; ...
    "Export", 0.37; "Analysis", 0.14; "Diagram", 0.08; "Run", 0.48; "Review", 0.38; ...
    "Synthetic", 0.54; "Clean up", 0.29; "finish", 0.25; "prefs", 0.3; "config", 0.8; ...
    "probes", 0.27; "scan", 1.1; "show", 7.3};
steps = [S{:, 1}];
weights = [S{:, 2}];
end


function scanned = startupScan(obj)
%startupScan  Scan the project of the config just opened, when its root is there.
%   The scan reports on the splash (onScan). A root that is not there, or
%   on a network share that does not answer within 5 s (folderReachable),
%   is not scanned: the status bar says so, and Scan is left to the user. The
%   splash offers Skip scan meanwhile (AppSplash.offerSkip): pressed, the scan
%   stops at the next dataset and the project stays unscanned.
scanned = false;
root = strtrim(string(obj.RootPathField.Value));
if root == ""; return; end
if ~logical(obj.AutoScanMenu.Checked)
    obj.setStatus("The project " + root + " was not scanned at startup (File > Scan the project at startup is off).", "Press Scan on the Project tab.");
    return
end
obj.Splash.step("scan","Looking for the project " + root + " ...");
obj.Splash.offerSkip("Skip scan");   % a slow share: the scan stops at the next dataset (onScan)
[ok, why] = folderReachable(root, 5);
if ~ok
    obj.setStatus("The project " + root + " was not scanned: " + why + ".", "Scan once it can be reached.");
    return
end
if obj.Splash.skipRequested()
    obj.setStatus("The scan of " + root + " was skipped at startup.", "Press Scan on the Project tab once the folder can be reached.");
    return
end
obj.onScan();
scanned = ~isempty(obj.Project);
end


function abandonStartup(obj)
%abandonStartup  The constructor's cleanup: when it stopped before the window showed, the hidden window and the splash go.
if ~isvalid(obj) || ~obj.Splash.isActive(); return; end   % it finished: the splash closed then
if ~isempty(obj.Fig) && isvalid(obj.Fig)
    delete(obj.Fig);
end
obj.Splash.close();
end
