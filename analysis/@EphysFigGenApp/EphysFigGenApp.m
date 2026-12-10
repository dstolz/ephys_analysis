classdef EphysFigGenApp < handle
    %EPHYSFIGGENAPP  GUI for quick-look figures of processed ephys datasets.
    %   EphysFigGenApp edits one EphysAnalysisConfig and draws it with an
    %   EphysAnalysisRunner. It computes nothing itself: previews, plans and
    %   runs all go through the runner (computeFigure, computeSessionFigure,
    %   plan, run) and renderFigure, so what the app shows is what a
    %   generated script writes.
    %
    %   Tabs
    %     Data       where the datasets are: a pipeline project (root + output
    %                root) or a list of output folders; Scan; a table of what
    %                each dataset holds (signals, units, detections, behavior,
    %                trials, pairing, tags, variables), filtered by subject
    %                and tags, with Tick shown only / Untick all; for the
    %                active dataset its files, digital lines, behavior and
    %                units. Right-click the table for Variables... (a grid of
    %                datasets x variables: values recorded on the datasets,
    %                every change logged in the manifest) and View manifest...;
    %                Downsample... (onDownsample: DownsampleDialog) sets the
    %                rate each signal (LFP, MUA, SPIKE, AUX, CSD) is brought to,
    %                anti-aliased, before any figure reads it
    %                (Source.Downsample); Filter... (onSignalFilter:
    %                FilterDialog) the filter each signal is read through by
    %                every figure, its whole recording filtered before the
    %                epochs are cut (Source.SignalFilter)
    %     Alignment  the config's Defaults: the event reference (any digital
    %                line or "Trial", onset / offset, first / last / all / nth,
    %                trial or recording scope, and a sequence of events that
    %                must or must not follow it: editSequence), the epoch window (fixed, or
    %                between the event and a stop event) and the trial
    %                selection (filter, response words, pairing flags, up to
    %                two groupBy parameters), with a live count of epochs and
    %                groups on the active dataset and, right of them, the
    %                epoch diagram for them (EpochDiagram in the tab): the
    %                digital lines as TTL traces, each event, window and
    %                epoch and what is dropped, redrawn on every edit
    %                (refreshAlignPreview)
    %     Figures    figures (buildFiguresTab): panels of different types
    %                (raster, PSTH, continuous signal, heat map, unit
    %                waveforms, probe map, unit correlation, legend, ...),
    %                each placed freely on the page, designed for ONE observation (a sorted unit, a
    %                channel or the dataset) at a time; a tree of figures
    %                under groups (what they observe, enabled / off, none),
    %                each with a check box that enables it (add a blank
    %                figure, remove, duplicate as "<id> (2)", reorder within
    %                a group); its id follows its panels and data
    %                ("Raster+PSTH units") until one is typed; and an
    %                editor in collapsible sections under three collapsible
    %                supersections (Figure, Panel, Look), with a search
    %                field that finds a setting by name: the observations (the
    %                unit filter), the panels (each placed freely on the
    %                page by its rect: New panel... (a window: the type,
    %                each shown as a small plot, or a saved figure placed
    %                as one block -- Raster over PSTH, or a figure of yours
    %                kept with Save as panel type... -- its name, place and
    %                key parameters: onNewPanel), the selected panel's
    %                position and size typed in the units picked
    %                (onPanelRectEdited, onRectUnitsChanged), what a box
    %                means and the padding, Snap (onSnapChanged), Remove
    %                panel, Bring forward, Send back: onPanelOrder; the
    %                preview's Arrange button, onArrangeToggled: a box per
    %                panel over the preview, syncArrangeOverlay, dragged
    %                and resized with snapping and smart guides,
    %                onArrangeMoving / onArrangeMoved, nudged by the arrow
    %                keys, nudgePanel, or placed by two corner clicks,
    %                onSetCorners / startCornerMode; its align bar lines the
    %                selected panels' boxes, axes or labels up and spaces
    %                them evenly, onArrangeAlign), the selected panel (type, title,
    %                box, group shown; Shift+click more panels in the
    %                preview, or their boxes in Arrange, to select several:
    %                togglePanelSelection, the editor then shows the
    %                settings they share and an edit goes to all of them,
    %                spreadPanelEdit; each one is outlined), the figure's event reference, epoch window and
    %                trial selection ("Use default" for the Alignment tab's),
    %                the panel's own event and window ("Same as the figure"),
    %                its layers (each follows the observation or is fixed;
    %                the Probe... button beside a Channels row picks the
    %                shanks and channels on the active dataset's probe:
    %                pickChannels, ProbePickDialog),
    %                the type's options (a continuous, heat map or spectral
    %                panel's Filter...: editPanelFilter, FilterDialog, its
    %                options.filter), the panel's text note and overlays,
    %                appearance and remembered looks, and Sessions (the
    %                figure drawn once across the ticked or picked datasets:
    %                a session figure, its facet, colors, error band, unit
    %                matching by site or mapping file, minimum sessions,
    %                trial groups) and Probe layout (the figure drawn once
    %                per dataset, every unit or channel a tile of its
    %                panels at its site on the probe: the layout, overlap,
    %                shanks, channels, depth range, the most tiles and
    %                units per site, the tiles' size and labels), showing only the rows the figure, panel
    %                and layer use (syncFigureEditor); a preview of the
    %                observation picked in the dataset and observation
    %                drop-downs (< and >), which computes only that unit's
    %                spikes or that channel's column (refreshFigurePreview:
    %                figureObservations, EphysAnalysisRunner.computeFigure,
    %                renderFigure; a session figure across its datasets:
    %                computeSessionFigure; a probe figure every tile:
    %                computeProbeFigure; the Auto slider: an edit redraws it
    %                while that is predicted to take under the slider's
    %                limit, autoFigurePreview), with its own badge (setFigurePreviewState:
    %                Drawn only while the drawing's key is the figure's,
    %                figureViewFresh: figureViewKey, its page included), drawn
    %                in the design picked above it (Design, PlotDesign; Save
    %                look as design...: onSaveDesign; Edit aesthetics...: the
    %                aesthetics editor without a right-click,
    %                onEditAesthetics); each figure keeps its
    %                preview in a container of its own (syncFigureView: a
    %                switch back shows it without drawing it again, up to
    %                MaxFigureViews kept) and the editor as it left it, and
    %                the tree marks the figure shown and the previews out of
    %                date (markFigureTree). Runs, plans, reports
    %                and the generated scripts draw the enabled figures: one
    %                page per observation on each dataset (a probe
    %                figure one page per dataset)
    %                (EphysAnalysisRunner.runDataset), then each session
    %                figure across the datasets (runSessionFigure)
    %     Export     figure formats, folder and file-name pattern, the report
    %                (HTML / PDF), Validate, Plan, Run over the ticked
    %                datasets (cancelable), results, open the report / folder
    %     Log        what the runner reported
    %
    %   File menu: New / Open / Open recent / Save / Save As / Generate
    %   selected figure (Ctrl+G: onGenerateFigure) / Generate script
    %   (compact | standalone) / Open pipeline app / Close. Edit
    %   menu: Undo and Redo of the figure editor's edits (onUndoRedo, over
    %   FigureEditHistory: Ctrl+Z, Ctrl+Y and Ctrl+Shift+Z, on the Figures
    %   tab); Reset panel options to defaults (onResetPanelOptions) and
    %   Forget remembered panel options (onForgetPanelOptions): a new panel
    %   starts from the options last set on a panel of its type (a
    %   preference: rememberPanelOptions). Design menu: the plot designs (choosing one redraws every figure), save the
    %   figure preview's look as a design, import or delete a design, your designs
    %   folder. Help menu: the wiki page of the tab shown, the documentation
    %   home and the analysis quick start; Report an issue and Request a
    %   feature on GitHub (onReportIssue); About.
    %
    %   Favorites: a plain star (on / off) on a dataset, a channel or a sorted
    %   unit (kept with its sort), written at once into <Name>_favorites.json
    %   in the dataset's output folder (DatasetFavorites), so the stars
    %   travel with the data; read on Scan. Star a dataset with the Data
    %   tab's ★ column or the ★ toggle beside a Dataset drop-down, and the
    %   unit, channel (a detection channel's) or dataset previewed with the
    %   toggle beside the observation picker (onStarToggled); starred ones
    %   are marked ★ in those drop-downs. The Favorites drop-down (Alignment
    %   and Figures tabs, with a filter that narrows it as you type) lists
    %   every star of the scanned datasets; picking one goes to it
    %   (onFavoritePicked). An output folder that cannot be written (a
    %   read-only share) leaves the star off and the status bar says why.
    %
    %   Notes: free text on a dataset, a channel or a sorted unit (kept with
    %   its sort), in <Name>_notes.json in the dataset's output folder
    %   (DatasetNotes), beside the stars; read on Scan. The ✎ button right
    %   of each star (and the Data tab's ✎ column) opens a little notepad
    %   (NotePad, onNoteButton) that stays above the app and follows the
    %   active dataset or the observation as you step; the note is written
    %   when you leave its box, save, move on or close it. A button with a
    %   note is yellow, and the drop-downs mark noted items ✎. Search notes
    %   (the toolbar) searches every note of the scanned datasets as you
    %   type and goes to the dataset of the one picked (onSearchNotes,
    %   NoteSearch, goToNote).
    %
    %   Toolbar (buildToolbar): the most used commands as icons, each with
    %   its menu shortcut in the tooltip: New / Open / Save config; Scan,
    %   Preview, Search notes; Validate, Plan, Run, Cancel; Open report, Open figure
    %   folder; Open pipeline app; Help for this tab.
    %
    %   Keys (onKeyPress), on the Figures tab: Alt+1, Alt+2 and Alt+3 go to
    %   the figure editor's supersections, Figure, Panel and Look
    %   (gotoFigureSuper); Ctrl+1 to Ctrl+9 and Ctrl+0 (Cmd on a Mac) to its
    %   sections (gotoFigureSection): Observations, Alignment and Layout, then
    %   the Panel supersection's; each header names its key. Ctrl+F
    %   goes to the search field (onFigureSearch, gotoFigureRow), F6 and
    %   Shift+F6 to the next and previous column (focusFigurePane), Ctrl+]
    %   and Ctrl+[ to the next and previous panel, Ctrl+Alt+arrows to the
    %   panel above, below, left or right (stepFigurePanel; the preview
    %   outlines it: markFigurePanel); Ctrl+Click on a panel in the preview
    %   selects it, Shift+Click adds it to the selected panels or takes it
    %   out (onFigurePanelClicked), Escape keeps the first alone. Page Up and Page Down step to the
    %   previous and next observation (onFigureObservationStep). Ctrl+P,
    %   Ctrl+R, Ctrl+U, Ctrl+T, Ctrl+K, Ctrl+E and Ctrl+W press Preview,
    %   Redraw All, Test report (the Export tab's), Auto (off, or back to
    %   where it was: pressFigureButton), Export preview,
    %   Export code and Open in window (pressFigureButton). With Arrange on
    %   and its overlay clicked, the arrows nudge the selected panel by the
    %   snap step (Shift: ten, Ctrl: a pixel, Alt: resize; nudgePanel).
    %   Escape cancels an Arrange drag or Set corners (cancelArrange). Ctrl+Z undoes
    %   the last edit of the figures, Ctrl+Y and Ctrl+Shift+Z redo it
    %   (onUndoRedo). The "?" button lists them all (onFigureKeys).
    %
    %   Preferences (getpref group 'EphysFigGenApp'): FigurePosition,
    %   LastConfigFile, RecentConfigs, ScriptFolder,
    %   PreviewMaxMB (signal previews of larger extracts wait for the Preview
    %   button), FigureAutoRedraw (the Figures tab's Auto slider, 0 to 1:
    %   0 off, 1 every edit redraws; AutoRedrawDefault, 0.5 = under 2 s,
    %   when not set), FigureSectionsCollapsed,
    %   FigureSubheadingsCollapsed and
    %   FigureSupersectionsCollapsed (its editor's collapsed sections,
    %   sub-headings ("<section>.<key>") and supersections), FigureGroupBy and FigureGroupsCollapsed (how
    %   its figure tree groups, and its collapsed groups), FigureRectUnits,
    %   FigureSnap and FigureSnapStep (the Layout section's units, Snap box
    %   and step), FigureAlignBy, FigureAlignTo and FigureAlignGap (Arrange's
    %   align bar: what it lines up, to what, Space evenly's gap), ReportWorkers
    %   (the Export tab's Workers: the process workers a run draws and
    %   writes its pages on, 4 by default; 0 = in this MATLAB).
    %
    %   Startup: a small window (AppSplash) shows the app's name, version
    %   and a progress bar while the window is built hidden, the
    %   preferences restored, the config opened, its datasets scanned and
    %   the first one loaded; then the window shows. Splash=false starts
    %   without it, the default under -batch (the test runs). The hidden
    %   window is laid out once, when it shows (setStatus paints nothing
    %   meanwhile), with the Data tab's contents alone: each other tab is
    %   laid out the first time it shows (revealTab, onTabChanged), and
    %   the Alignment tab's epoch count is drawn then (refreshAlignPreview).
    %   Opened on a project root or an output folder (the pipeline app's
    %   Open analysis app), the app takes the last config again with its
    %   source switched to them (openSource).
    %
    %   Command line: app.Plots (a PlotConsole) changes the figures from
    %   the command window or a script, as a tree of objects: a figure, its
    %   panels, the parts drawn in them and their properties.
    %     app = EphysFigGenApp.current();     % the app open now
    %     p = app.Plots;                      % typed alone: lists the figures
    %     p.Figure("unit_card").Panel("psth_1").rateFill.FaceColor = "red";
    %     p.Figure("unit_card").xlabel.FontSize = 11;      % every panel's
    %     p.Immediate = false;                % collect the changes ...
    %     p.apply();                          % ... and make them at once
    %   With Immediate on (the default) each change is made at once: it
    %   goes into the config as one undo step and the preview follows
    %   (changeFigures). Off, the changes wait (p.Pending) for p.apply(),
    %   or p.discard(). See PlotConsole.
    %
    %   Usage
    %     EphysFigGenApp                      % the last config, or defaults
    %     EphysFigGenApp("D:\EPHYS")          % a pipeline project root, with the last config's figures
    %     EphysFigGenApp("D:\EPHYS", OutputRoot="E:\out", NamePattern=..., Recordings="separate")
    %     EphysFigGenApp("D:\EPHYS", Datasets=["subj1/day1" "subj1/day2"])  % only these ticked (root-relative keys)
    %     EphysFigGenApp("D:\out\subj1_day1") % one dataset's output folder
    %     EphysFigGenApp("am_quicklook.json") % an analysis config
    %     EphysFigGenApp(..., Splash=false)   % no startup window
    %     app = EphysFigGenApp(...);          % keep a handle
    %     app = EphysFigGenApp.current();     % the handle of the app open now
    %
    %   See also EphysAnalysisConfig, EphysAnalysisRunner, EphysAnalysisScript,
    %   EphysPipelineApp, PlotConsole.

    properties
        Fig   matlab.ui.Figure
        Tabs  matlab.ui.container.TabGroup
        TabData    matlab.ui.container.Tab
        TabAlign   matlab.ui.container.Tab
        TabFigures matlab.ui.container.Tab
        TabExport  matlab.ui.container.Tab
        TabLog     matlab.ui.container.Tab
        FileMenu   matlab.ui.container.Menu
        GenerateFigureMenu matlab.ui.container.Menu   % "Generate selected figure" (Ctrl+G: onGenerateFigure); off with no figure or while a run goes
        RecentMenu matlab.ui.container.Menu
        EditMenu   matlab.ui.container.Menu
        UndoMenu   matlab.ui.container.Menu   % "Undo <edit>" (refreshEditMenu)
        RedoMenu   matlab.ui.container.Menu   % "Redo <edit>"
        ApplyMenu  matlab.ui.container.Menu   % "Apply last change to figures..." (onApplyToFigures; refreshEditMenu)
        DesignMenu matlab.ui.container.Menu
        HelpMenu   matlab.ui.container.Menu
        StatusBar  matlab.ui.control.Label
        RunStrip   struct = struct()     % a run's progress in the status bar: Host (its grid), Track, Bar (the fill's two columns), Cancel (onRunExport)

        % --- Toolbar (buildToolbar): the most used commands ---
        Toolbar             matlab.ui.container.Toolbar
        ToolbarValidateTool matlab.ui.container.toolbar.PushTool   % off while a run goes
        ToolbarPlanTool     matlab.ui.container.toolbar.PushTool   % off while a run goes
        ToolbarRunTool      matlab.ui.container.toolbar.PushTool   % off while a run goes
        ToolbarCancelTool   matlab.ui.container.toolbar.PushTool   % on only while a run goes
        ToolbarReportTool   matlab.ui.container.toolbar.PushTool   % on once a run wrote a report
        ToolbarUndoTool   matlab.ui.container.toolbar.PushTool   % Undo / Redo as the Edit menu's (refreshEditMenu)
        ToolbarRedoTool   matlab.ui.container.toolbar.PushTool
        ToolbarFolderTool   matlab.ui.container.toolbar.PushTool   % on once a run wrote figures

        % --- Data tab ---
        ConfigNameField    matlab.ui.control.EditField
        ConfigDescField    matlab.ui.control.EditField
        SourceModeDropDown matlab.ui.control.DropDown
        RootField          matlab.ui.control.EditField
        BrowseRootButton   matlab.ui.control.Button
        OutputRootField    matlab.ui.control.EditField
        BrowseOutputButton matlab.ui.control.Button
        NamePatternField   matlab.ui.control.EditField
        RecordingsDropDown matlab.ui.control.DropDown   % Source.Recordings (Open Ephys recording mode)
        DownsampleLabel    matlab.ui.control.Label      % Source.Downsample in words ("LFP 250 Hz, AUX 100 Hz"; showDownsample)
        DownsampleButton   matlab.ui.control.Button     % Downsample... (onDownsample: DownsampleDialog); amber while a rate is set
        SignalFilterLabel  matlab.ui.control.Label      % Source.SignalFilter in words ("LFP Theta 4-8 Hz"; showSignalFilter)
        SignalFilterButton matlab.ui.control.Button     % Filter... (onSignalFilter: FilterDialog); amber while a filter is on
        FoldersArea        matlab.ui.control.TextArea
        AddFolderButton    matlab.ui.control.Button
        ScanButton         matlab.ui.control.Button
        ScanLabel          matlab.ui.control.Label
        SubjectFilterDropDown matlab.ui.control.DropDown   % editable: '(any)', a subject, or several typed, comma-separated (* ? wildcards)
        NotSubjectFilterDropDown matlab.ui.control.DropDown   % editable, as Subject: the subjects to leave out
        SearchFilterField  matlab.ui.control.EditField  % words that must all appear in the name, key, subject or tags
        TagFilterDropDown  matlab.ui.control.DropDown   % editable: '(any)', a tag, or several typed, comma-separated
        TagFilterModeDropDown matlab.ui.control.DropDown   % ItemsData "any" | "all": of the tags picked
        NotTagFilterDropDown matlab.ui.control.DropDown   % editable, as Tags: leave out the datasets holding any of these
        TickShownButton    matlab.ui.control.Button     % Tick shown only (onTickDatasets "shown")
        UntickAllButton    matlab.ui.control.Button     % Untick all (onTickDatasets "none")
        FilterLabel        matlab.ui.control.Label      % "showing k of n (m ticked hidden)" while a filter is on
        DatasetsTable      matlab.ui.control.Table
        InventoryTable     matlab.ui.control.Table
        LinesTable         matlab.ui.control.Table
        BehaviorLabel      matlab.ui.control.Label
        ParamsTable        matlab.ui.control.Table
        UnitsTable         matlab.ui.control.Table
        MemoryLabel        matlab.ui.control.Label

        % --- Alignment tab (Config.Defaults) ---
        AlignDatasetDropDown matlab.ui.control.DropDown
        AlignDatasetStar   matlab.ui.control.StateButton  % stars the active dataset (starButton)
        AlignDatasetNote   matlab.ui.control.Button       % the active dataset's note (noteButton)
        AlignFavorites struct = struct()         % the Favorites row: Grid, Filter, DropDown (buildFavorites)
        AlignControls struct = struct()          % buildAlignControls handles
        AlignSummaryLabel  matlab.ui.control.Label
        AlignEpochDiagram = []                   % the epoch diagram of the Defaults, right of the count (EpochDiagram, refreshAlignPreview)
        AlignAxes          matlab.ui.control.UIAxes
        AlignBarsExcluded  matlab.ui.control.CheckBox   % off: the bars leave out what Pairing and Artifacts exclude; on: stack it on
        AlignTrialsTable   matlab.ui.control.Table
        SequenceDialog     matlab.ui.Figure = matlab.ui.Figure.empty   % the Event sequence window (editSequence), when open
        TrialMeasureDialog matlab.ui.Figure = matlab.ui.Figure.empty   % the Trial measure window (trialMeasureDialog), when open

        % --- Figures tab (buildFiguresTab) ---
        FiguresTree            matlab.ui.container.Tree         % the figures under groups (figureGroups); a figure's node holds its index in NodeData. A new tree when its groups change (refreshFigureList): read it here, do not keep it
        FigureGroupDropDown    matlab.ui.control.DropDown       % how the tree groups: what it observes, status, none
        AddFigureButton        matlab.ui.control.Button
        SavePanelTypeButton    matlab.ui.control.Button         % Save as panel type...: the figure shown as a panel type of yours (onFigureTemplate "panel")
        RemoveFigureButton     matlab.ui.control.Button
        DuplicateFigureButton  matlab.ui.control.Button
        CopyFigureButton       matlab.ui.control.Button         % Copy settings...: a figure's settings onto other figures or into a design (onCopyFigureSettings)
        UpFigureButton         matlab.ui.control.Button
        DownFigureButton       matlab.ui.control.Button
        FigureEditorPanel      matlab.ui.container.Panel        % the editor's panel (its title names the figure)
        FigureEditorGrid       matlab.ui.container.GridLayout   % the editor's column of sections
        FigureSections struct = struct([])       % the editor's sections (formSection), top to bottom
        FigureSupers struct = struct([])         % the editor's supersections: Name, Title, Sections, Header, Expanded, Key
        FigureSearchField      matlab.ui.control.EditField      % Find a setting (Ctrl+F): over every row's label (onFigureSearch)
        FigureSearchList       matlab.ui.control.ListBox        % its matches, "Supersection > Section > Row"; ItemsData = index rows
        FigureKeysButton       matlab.ui.control.Button         % "?": the Figures tab's keys (onFigureKeys)
        FigureEditor struct = struct()           % figure-editor controls by field
        FigureAlignControls struct = struct()    % the figure's event / window / selection (buildAlignControls)
        PanelAlignControls struct = struct()     % the selected panel's own event / window (buildAlignControls; its selection hidden)
        FiguresDatasetDropDown matlab.ui.control.DropDown       % the active dataset (as on the other tabs)
        FigureObservationDropDown matlab.ui.control.DropDown    % the observation previewed; ItemsData = row of FigureObservations
        FiguresDatasetStar     matlab.ui.control.StateButton    % stars the active dataset (starButton)
        FigureObservationStar  matlab.ui.control.StateButton    % stars the observation previewed: its unit, channel or the dataset
        FiguresDatasetNote     matlab.ui.control.Button         % the active dataset's note (noteButton)
        FigureObservationNote  matlab.ui.control.Button         % the note on the observation previewed: its unit, channel or the dataset
        FigureFavorites struct = struct()        % the Favorites row: Grid, Filter, DropDown (buildFavorites)
        FigureObsPrevButton    matlab.ui.control.Button
        FigureObsNextButton    matlab.ui.control.Button
        FigurePreviewButton    matlab.ui.control.Button
        FigureRedrawAllButton  matlab.ui.control.Button         % Redraw All: every enabled figure's preview drawn again where out of date (onRedrawAllFigures)
        FigureExportPreviewColumnButton matlab.ui.control.Button % Export preview in the column of buttons, as FigureExportPreviewButton (onExportPreview)
        FigureOpenButton       matlab.ui.control.Button         % Open in window: the figure as previewed in a figure() of its own (onOpenFigureWindow)
        FigureCodeButton       matlab.ui.control.Button         % Export code: the code behind the preview (its data in its epochs, the drawing), in the editor (onFigureCode)
        FigureExportPreviewButton matlab.ui.control.Button      % Export preview under the preview: the observation picked written as a run writes it (onExportPreview)
        FigureAutoSlider       matlab.ui.control.Slider         % Auto: the threshold 0-1 of the edits' redraw (autoRedrawLimit; pref FigureAutoRedraw, AutoRedrawDefault)
        FigureArrangeButton    matlab.ui.control.StateButton    % Arrange, on the template row: panels moved and resized over the preview (onArrangeToggled)
        DesignDropDown         matlab.ui.control.DropDown       % the design every figure is drawn in (PlotDesign; also the Design menu)
        SaveDesignButton       matlab.ui.control.Button         % Save look as design...: the figure preview's look (onSaveDesign); in the Look section Design and looks
        EditAestheticsButton   matlab.ui.control.Button         % Edit aesthetics..., in the Look section Design and looks beside Save look as design...: the aesthetics editor on the preview's selected panel (onEditAesthetics); the same handle as the editor's E.editAesthetics
        FigureTemplateDropDown matlab.ui.control.DropDown       % your figure templates (FigureTemplate.list; refreshTemplates), above the preview
        FigureTemplateApplyButton  matlab.ui.control.Button     % Apply...: the template into figures picked, or as a new one (onApplyTemplate)
        FigureTemplateSaveButton   matlab.ui.control.Button     % Save as...: the figure shown as a new template (onFigureTemplate "save")
        FigureTemplateUpdateButton matlab.ui.control.Button     % Update: the template picked from the figure shown ("update")
        FigureTemplateRemoveButton matlab.ui.control.Button     % Remove: the template picked ("remove")
        FigureTemplateImportButton matlab.ui.control.Button     % Import...: template files into your folder ("import")
        FigureTemplateExportButton matlab.ui.control.Button     % Export...: the template picked to a file ("export")
        FigureTemplateIssueLink    matlab.ui.control.Hyperlink  % Report issue: a GitHub issue about templates ("issue")
        FigureApplyLastButton      matlab.ui.control.Button     % Apply last change...: as Edit > Apply last change to figures (refreshEditMenu)
        FigurePreviewPanel     matlab.ui.container.Panel        % the shown figure's own preview container (syncFigureView: one per figure, in FigurePreviewHost)
        FigurePreviewHost      matlab.ui.container.Panel        % the preview's cell: every figure's container stacked in it (fitFigureViews: shaped like its figure's export page), the shown one visible
        FigurePreviewBadge struct = struct()     % the figure preview's state badge: Grid, Icon, Text (setFigurePreviewState)
        FigurePreviewLabel     matlab.ui.control.Label
        FigurePreviewHint      matlab.ui.control.Label          % the gray line under the preview: the right-click editor, or Arrange's keys while on (onArrangeToggled)
        FigureCancelButton     matlab.ui.control.Button         % the busy card's Cancel while the figure preview computes (else empty)
        FigureSessionDropDown  matlab.ui.control.DropDown       % "Figure:" under the preview: which of a session figure's figures (facet / group) is drawn

        % --- Export tab ---
        ExportControls struct = struct()
        ReportControls struct = struct()
        ValidateButton     matlab.ui.control.Button
        PlanButton         matlab.ui.control.Button
        RunButton          matlab.ui.control.Button
        TestReportButton   matlab.ui.control.Button     % Test report: every enabled figure for the Figures tab's observation and the dataset, a temporary HTML report (onTestReport)
        CancelButton       matlab.ui.control.Button
        WorkersSpinner     matlab.ui.control.Spinner    % the process workers a run draws its pages on (EphysAnalysisRunner.Workers; preference ReportWorkers)
        OpenReportButton   matlab.ui.control.Button
        OpenFolderButton   matlab.ui.control.Button
        IssuesTable        matlab.ui.control.Table
        ResultsTable       matlab.ui.control.Table
        RunLabel           matlab.ui.control.Label

        % --- Log tab ---
        LogArea            matlab.ui.control.TextArea
    end

    properties
        Plots = []                          % the figures from the command line (a PlotConsole, made with the window): app.Plots.Figure(id).Panel(id).rateFill.FaceColor = "red"
        Config EphysAnalysisConfig = EphysAnalysisConfig()   % working copy
        SavedConfigStruct struct = struct()                   % last saved / opened state
        Applying (1,1) logical = false      % applyConfig is pushing values (suppresses onConfigChanged)
        Closing (1,1) logical = false       % onClose is under way: another close request is ignored
        CloseWhenRunEnds (1,1) logical = false % Close was asked while a run went: the run is canceled, the window hidden, and closed when the run has ended (onRunExport)
        RecentConfigs (1,:) string = string.empty(1,0)
        ScriptFolder (1,1) string = ""
        PreviewMaxMB (1,1) double = 500     % larger signal extracts are previewed only on request
        Splash AppSplash = AppSplash.empty  % the startup window (AppSplash; isActive while the app starts, closed once it shows)

        Runner = []                         % the EphysAnalysisRunner (rebuilt by Scan; owns the caches)
        ScannedSource struct = struct()     % Config.Source when the runner last scanned
        ActiveIdx (1,1) double = 0          % the active dataset (index into Runner.Outputs)
        Ticked (1,:) logical = logical.empty(1, 0)   % datasets ticked to run
        TickedNotListed (1,:) string = string.empty(1, 0)   % keys a config opened without its scan ticks that the datasets listed lack (tickConfigSelection): kept in its selection (gatherSourceSection) until a scan
        DatasetsSort (1,1) struct = TableSort.none()   % the datasets table's header click (a TableSort state), kept as it is filled again
        HoldDatasetViews (1,1) logical = false   % onScan: refreshDatasetsTable and refreshDatasetLabels do nothing (onScan fills both once, after the stars and notes)
        DatasetFileMarks = []               % which files each dataset has, read once per Runner (datasetFileMarks): struct Runner, Marks
        Favorites = []                      % the scanned datasets' stars: a DatasetFavorites each, in Runner order (read on Scan)
        FavoriteEntries = []                % the Favorites drop-downs' entries: table dataset, level, id, label (refreshFavorites)
        Notes = []                          % the scanned datasets' notes: a DatasetNotes each, in Runner order (read on Scan)
        NotePadWindow = []                  % the notepad (NotePad), while open (openNotePad)
        VariableDialog = []                 % the variable dialog (VariableDialog), while open (onEditVariables)
        DownsampleWindow = []               % the Downsample signals dialog (DownsampleDialog), while open (onDownsample)
        SignalFilterWindow = []             % the signals' Filter dialog (FilterDialog), while open (onSignalFilter)
        PanelFilterWindow = []              % a panel's Filter dialog (FilterDialog), while open (editPanelFilter; what it edits: PanelFilterTarget)
        PanelFilterTarget = struct('FigureId', "", 'PanelId', "")   % the figure and panel the panel's Filter dialog edits
        ProbePickWindow = []                % a Channels row's Probe... window (ProbePickDialog), while open (pickChannels; what it picks for: ProbePickTarget)
        ProbePickTarget = struct('Where', "", 'FigureId', "", 'PanelId', "", 'Layer', 0, 'Shanks', "", 'Channels', "")   % the rows the Probe... window picks for (pickChannels)
        NotePadFollows (1,1) string = ""    % what the notepad follows: "dataset" (the active one), "observation" (the one picked), "" (the note it was opened on)
        NoteSearchWindow = []               % the Search notes window (NoteSearch), while open (onSearchNotes)
        DatasetUnits = []                   % sorted units per dataset, read when it is opened: containers.Map, "<key>|<sort folder>" -> table unitId, class, channel, depth (refreshDatasetLabels; labels the Favorites)
        EpochDiagramWindow = []             % the EpochDiagram window of the Figures tab's figure, while open (onShowEpochs)
        ExportPreviewWindow = []            % the Export preview window, while open (onExportPreview)
        ExportPreviewFolder (1,1) string = string(fullfile(tempdir, "ephys_export_preview"))   % where Export preview writes (emptied each time; tests move it)
        Running (1,1) logical = false
        FigureRedrawing (1,1) logical = false       % Redraw All goes (onRedrawAllFigures): the toolbar's Cancel stops it
        FigureRedrawCanceled (1,1) logical = false  % ... and Cancel was pressed (onCancelRun): it stops after the figure drawing
        LastReportFiles (1,:) string = string.empty(1,0)
        LastExportFolder (1,1) string = ""

        SelectedFigure (1,1) double = 0     % the figure in the editor (index into Config.Figures), the one previewed
        SelectedPanel (1,1) double = 0      % its panel in the editor (index into its panels; 0 = none)
        SelectedLayer (1,1) double = 0      % that panel's layer in the editor (index into its layers; 0 = none)
        FigureObservations = []             % the picker's observations: figureObservations' table on the active dataset
        FigureObservation = []              % the observation each figure last showed: containers.Map, figure id -> its label
        FigureIdRenames = []                % figures renamed (an automatic id that followed an edit): containers.Map, old id -> new (trackFigureIds)
        FigurePreviewResult = []            % the shown figure's last preview result (computeFigure's F)
        FigurePreviewDrawn = []             % what the shown figure's preview was drawn from (figureViewKey), once drawn
        FigurePreviewTried = []             % what the shown figure's last preview was for (figureViewKey as it began): its Cannot draw, Failed, Canceled or Press Preview, and an Inf FigurePreviewSeconds, hold for that key alone (previewFigureView, markStaleOutcome)
        FigurePreviewSeconds (1,1) double = 0   % time the shown figure's last preview took (0: forgotten, the next edit redraws; Inf: failed, canceled or waiting)
        FigurePreviewCost (1,1) struct = struct('compute', 0, 'draw', 0, 'key', {[]})   % its two parts, s, and the data key computed (previewDataKey): what previewCost predicts from
        FigureViews struct = struct([])     % one preview container per figure kept (syncFigureView): Id, Panel, State, Result, Drawn, Tried, Seconds, Cost, Sessions, Label, Used; "" = none selected
        FigureViewId (1,1) string = ""      % the figure whose container shows: its State, Result, ... are the FigurePreview* properties meanwhile
        FigureViewTick (1,1) double = 0     % counts the containers shown (FigureViews.Used: the least recently used goes over MaxFigureViews)
        FigurePreviewGeneration (1,1) double = 0   % a scan adds one: every preview drawn before is out of date (figureViewKey)
        FigureTreeMarks = []                % the figure tree's marks as applied (markFigureTree): nodes, look, current
        FigureEditorStates = []             % the editor as each figure left it: containers.Map, figure id -> its sections, scroll, panel and layer (saveFigureEditorState)
        FigurePickers = []                  % each figure's last observation list: containers.Map, figure id -> the picker's items, key and table (keepFigurePicker)
        FigurePreviewWarm (1,1) logical = false % a figure was drawn already: the first one's time (graphics loading) is not counted
        FigureAutoLast (1,1) double = 0.5   % the Auto slider's last setting above 0: Ctrl+T turns Auto on again at it (pressFigureButton)
        FigurePreviewState (1,1) string = "idle"   % what the figure preview's badge says (setFigurePreviewState)
        FigurePreviewRedo (1,1) logical = false    % an edit or a Preview press came in while one computed: it ends Out of date
        FigurePreviewBusyCount (1,1) double = 0    % the busy card's showings: each time the state becomes "computing" (setFigurePreviewState); the tests read it
        FigureAddSource (1,1) string = "units"     % the source Add layer adds, when the panel's type draws it
        FigureSessionResults = []           % a session figure's last preview: struct(res (figureSessionCompute's RES), spec, what, label, seconds)
        FigureProbeTiles = []               % a probe figure's tiles on the active dataset, counted once per key (private/probeTileCount: key, T, left, words)
        FigureGroupsCollapsed (1,:) string = string.empty(1,0)   % keys of the figure tree's groups the user collapsed
        FigureDrag = []                     % Arrange's drag (struct id) or Set corners' wait (the window's oldMotion and oldDown callbacks, back after it), else [] (cancelArrange)
        FigureArrange (1,1) logical = false % the preview's Arrange button is on: the panels are moved and resized over it (onArrangeToggled; session state, not a preference)
        FigureArrangeOverlay = []           % Arrange's overlay over the preview (syncArrangeOverlay): struct axes, panel (its container), widgets (id -> box), legend (the floating legend's box), legendRect, guides (arrangeCues), band (Set corners' rectangle), timer (the nudge's cues); else []
        FigureArrangeMode (1,1) string = "" % what Arrange is doing: "" | "drag" | "canceled" (a drag Escape canceled, until its release) | "corners" (Set corners: two clicks); cancelArrange ends it
        FigureCorners = []                  % Set corners: struct what ("set", "new", "block"), payload (the panel's id, or onNewPanel's options) and first (the first corner, [] until clicked), else []
        FigureArrangeFocus (1,1) logical = false   % the overlay was clicked last: the arrow keys nudge the selected panel (cleared by an editor edit)
        FigurePanelExtra (1,:) string = strings(1, 0)   % the panels selected with Shift+click (on the preview, or Arrange's boxes) besides SelectedPanel (the primary): the editor shows the rows they share, an edit goes to them all (spreadPanelEdit), Arrange moves, resizes, nudges and removes them with it (selectedPanelIds); cleared by a click selecting one panel, Escape, another figure, a panel added, removed or renamed
        FigurePanelIds (1,:) string = strings(1, 0)     % the figure's id, its panel ids and their types when the editor last showed them (syncFigureEditor): a change lets FigurePanelExtra go
        FigureArrangeClick = []             % Arrange: a click on one of several selected boxes waiting for its release (id, the window's oldUp): no drag, and that one alone is selected (onArrangeClicked)
        FigureRectUnits (1,1) string = "cm"  % the Layout section's units for a rect, padding and snap step (EphysAnalysisConfig.RectUnits; pref FigureRectUnits)
        FigureSnap (1,1) logical = true     % Arrange snaps the panels to edges, centers and the step (pref FigureSnap)
        FigureSnapStep = struct('value', 0.5, 'units', "cm")   % the snap step and the arrow keys' nudge: a value in its units (pref FigureSnapStep)
        FigureTemplateBar = []              % the template controls above the preview (Template:, Apply..., ...), hidden while Arrange is on (syncAlignBar)
        FigureAlignBar = []                 % Arrange's align bar in their place: struct grid, by, to, buttons (onArrangeAlign's eight, by name), gap, gapUnits (buildFiguresTab's buildAlignBar; syncAlignBar)
        FigureAlignBy (1,1) string = "box"  % what the align bar lines up: "box" (the panels' boxes) | "axes" | "labels" (axes and labels as drawn): figureAlign's Feature (pref FigureAlignBy)
        FigureAlignTo (1,1) string = "selection"   % what with: "selection" | "first" (the first selected) | "page": figureAlign's To (pref FigureAlignTo)
        FigureAlignGap = []                 % Space evenly's gap: [] (even gaps) or struct value, units (shown in the Panels section's units; pref FigureAlignGap)
        FigureSearchIndex struct = struct([])   % the editor's searchable rows, as built (figureSearchIndex)
        FigureSearchState (1,1) string = ""     % "typing" (the search field), "list" (its matches), "" (Enter, arrows and Escape are left alone)
        FigureFlash = []                    % the row gotoFigureRow highlights: struct(handles, saved, timer), else []
        FigurePanelMark = []                % the preview's outlines of the selected panels (markFigurePanel): four strips per panel (a 4 x n array, the primary's first), else []
        FigurePanelMarkAxes = []            % the preview's axes its listeners follow (re-laid out on a resize)
        FigurePanelMarkListeners = []       % those listeners (Position PostSet)
        FigureLayingOut (1,1) logical = false   % the app lays the preview out itself (inPlaceFigurePreview, layoutPreview): the listeners above wait, and the caller brings the outline and Arrange's overlay up to date once after
        FigureSelectPending (1,1) logical = false   % Arrange: a press selected a box lightly (its box blue, its Position fields), the editor's other rows still the previous panel's until the release fills them (finishPendingSelect; applyFigureEditor clears it)
        FigureSelectTimer = []              % Arrange: the one-shot timer that fills the editor's rows a moment after a release (fillSelectLater), else []
        FigureArrangeDirty (1,1) logical = false   % Arrange laid the preview out at places that change its labels (arrangedPreview): Arrange off draws it again when Auto may (onArrangeToggled)
        FigureSettleTimer = []              % Arrange off: the one-shot timer whose Auto redraw follows the toggle (onArrangeToggled), else []
        FigureArrangeKept = []              % Arrange's overlay hidden while Arrange is off (syncArrangeOverlay), kept to be shown again with its boxes; else []
        WarmTimer = []                      % the one-shot timer that loads Arrange's box classes after startup (warmArrangeClasses), else []
        FigureFocusPane (1,1) double = 0    % the column F6 last went to: 1 the figure list, 2 the editor, 3 the preview
        FigureHistory FigureEditHistory = FigureEditHistory()   % the figure editor's undo and redo (recordFigureEdit, onUndoRedo); cleared by another config
        CtrlHeld (1,1) logical = false      % Ctrl (Cmd) is down (onKeyPress, onKeyRelease): an editor edit made with it opens Apply to figures (onApplyToFigures)
        ApplyTicked (1,:) string = string.empty(1, 0)   % Apply to figures: the targets ticked when last shown ("<figure id>" or "<figure id>/<panel id>")
        ApplySeen (1,:) string = string.empty(1, 0)     % ... and every target it has shown (one not seen yet is ticked)
        ApplyReplot (1,1) logical = false   % ... and its "Replot the changed figures now" box
        CopyUnticked (1,:) string = string.empty(1, 0)  % Copy settings: the settings left unticked last time (figureSettingItems' Generic keys; the rest start ticked)
        CopyTargets (1,:) string = string.empty(1, 0)   % ... and the ids of the figures ticked to copy onto
        PanelOptions (1,1) struct = struct()   % the panel options last set, by panel type (rememberPanelOptions): a new panel starts from them (a preference)
        ColorPicker (1,1) function_handle = @uisetcolor   % the color fields' swatches' chooser, RGB = F(RGB0, TITLE) (colorSwatch); the tests replace it

    end

    properties (Constant)
        PrefGroup = 'EphysFigGenApp'
        WikiURL = "https://github.com/dstolz/ephys_analysis/wiki"
        RepoURL = "https://github.com/dstolz/ephys_analysis"        % the repository the issue items file against
        % the Figures tab's Auto slider (autoRedrawLimit): an edit redraws the preview while that is predicted to take
        % under AutoRedrawScale * T / (1 - T) s at the slider's threshold T (0 = off, 1 = always); the default, 0.5,
        % is AutoRedrawScale itself: 2 s, most edits of one observation
        AutoRedrawDefault = 0.5
        AutoRedrawScale = 2
        % the figure previews kept drawn (syncFigureView): each holds its computed result and its graphics, so a
        % switch back shows it at once; beyond this many the least recently shown one is dropped (drawn again when
        % it is shown). A constant, not a preference: about what eight heavy figures cost in memory and handles.
        MaxFigureViews = 8
        % several panels selected (Shift+click): the editor's banner and the Panel header take this blue, a darker
        % one than the preview's outlines and Arrange's boxes, so white text reads on it (contrast 5.4)
        SelectionColor = [0.04 0.40 0.85]
    end

    methods
        function obj = EphysFigGenApp(source, opts)
            %EphysFigGenApp  Build the app; open SOURCE (config, project root or output folder).
            arguments
                source (1,1) string = ""
                opts.OutputRoot (1,1) string = ""
                opts.NamePattern (1,1) string = ""
                opts.Recordings (1,1) string = ""
                opts.Datasets (1,:) string = string.empty(1,0)
                opts.Splash (1,1) logical = ~batchStartupOptionUsed()   % no one watches a -batch run
            end
            % Behind the startup window (AppSplash) the UI is built hidden;
            % the window shows at the end. On an error the splash and the
            % hidden window close and the error goes on.
            [steps, weights] = startupSteps();
            obj.Splash = AppSplash("Ephys analysis", steps, weights, Show=opts.Splash);
            unfinished = onCleanup(@() abandonStartup(obj)); %#ok<NASGU>
            obj.Splash.step("window", "Building the window ...");
            obj.buildUI();
            obj.Plots = PlotConsole(obj);                    % the figures from the command line
            setappdata(obj.Fig, 'EphysFigGenApp', obj);      % EphysFigGenApp.current() finds the app by its window
            obj.Splash.step("prefs", "Restoring the preferences ...");
            obj.loadPreferences(source == "");
            if source ~= ""
                obj.openSource(source, OutputRoot=opts.OutputRoot, NamePattern=opts.NamePattern, ...
                    Recordings=opts.Recordings, Datasets=opts.Datasets);
            end
            obj.updateTitle();
            obj.Splash.step("show", "Drawing the window ...");
            obj.Fig.Position = fitToScreen(obj.Fig.Position);   % the default or saved size may not fit this display
            obj.Fig.Visible = "on";
            drawnow;
            obj.Splash.close();
            warmArrangeClasses(obj);   % Arrange's box classes loaded in the idle moment after startup, not by the first Arrange on
            if nargout == 0
                clear obj
            end
        end

        % --- UI construction ---
        buildUI(obj)
        buildMenus(obj)
        buildToolbar(obj)
        buildDataTab(obj)
        buildAlignTab(obj)
        buildExportTab(obj)
        buildLogTab(obj)
        C = buildAlignControls(obj, parents, changed)
        applyAlignControls(obj, C, ref, win, sel)
        fillAlignItems(obj, C)
        editSequence(obj, holder, lineCtl, edgeCtl, done)

        % --- config model ---
        cfg = gatherConfig(obj)
        applyConfig(obj, cfg, opts)
        onConfigChanged(obj, what, src)
        updateTitle(obj)
        onUndoRedo(obj, how)
        ok = confirmDiscard(obj)
        S = gatherSourceSection(obj)
        applySourceSection(obj, S)
        syncSourceEnable(obj)
        X = gatherExportSection(obj)
        applyExportSection(obj, X)
        P = gatherReportSection(obj)
        applyReportSection(obj, P)

        % --- file menu ---
        onNewConfig(obj)
        onOpenConfig(obj)
        ok = openConfigFile(obj, file)
        ok = onSaveConfig(obj)
        ok = onSaveConfigAs(obj, file)
        addRecentConfig(obj, file)
        refreshRecentMenu(obj)
        onGenerateScript(obj, kind, file)
        onOpenPipelineApp(obj)
        openSource(obj, source, opts)
        openFolders(obj, folders)
        p = defaultConfigFolder(obj)

        % --- Data tab ---
        onSourceModeChanged(obj)
        onBrowseRoot(obj, which)
        onAddFolder(obj)
        onScan(obj)
        refreshDatasetsTable(obj)
        onDatasetsTableEdited(obj, evt)
        onTickDatasets(obj, mode)
        onDatasetCellSelection(obj, evt)
        onDatasetNoteClicked(obj, evt)
        dlg = onEditVariables(obj, idx)
        sets = datasetVariableSets(obj, idx)
        v = onViewManifest(obj, idx)
        dlg = onDownsample(obj)
        showDownsample(obj, rates)
        dlg = onSignalFilter(obj)
        showSignalFilter(obj, filters)
        dlg = editPanelFilter(obj)
        dlg = pickChannels(obj, where)
        onDatasetsSorted(obj, evt)
        clearDatasetsSort(obj)
        selectDataset(obj, idx)
        refreshDatasetInfo(obj)
        idx = tickedDatasetIndices(obj)

        % --- favorites (stars: DatasetFavorites) ---
        refreshFavorites(obj)
        onStarToggled(obj, what, tf)
        onFavoritePicked(obj, which)
        onFavoritesFilter(obj, which, text)

        % --- notes (DatasetNotes; the notepad NotePad, the Search notes window NoteSearch) ---
        refreshNotes(obj)
        onNoteButton(obj, what)
        onSearchNotes(obj)

        % --- Alignment tab ---
        refreshAlignPreview(obj)
        onFilterHelp(obj)

        % --- the epoch diagram window (figure editor; the Alignment tab's is refreshAlignPreview's) ---
        onShowEpochs(obj)
        refreshEpochDiagram(obj)

        % --- plot designs (Design menu, the Figures tab's Design row) ---
        onDesignChosen(obj, name)
        onSaveDesign(obj, name, description)
        d = onEditAesthetics(obj)
        onImportDesign(obj, file)
        onDeleteDesign(obj, name, opts)
        onDesignsFolder(obj, action, folder)
        refreshDesigns(obj)

        % --- Export tab ---
        issues = onValidate(obj)
        T = onPlan(obj)
        R = onRunExport(obj, opts)
        onCancelRun(obj)
        onIssueActivated(obj, evt)
        onOpenReport(obj)
        onOpenExportFolder(obj)

        % --- Figures tab ---
        buildFiguresTab(obj)
        refreshFigureList(obj)
        onAddFigure(obj, template)
        onRemoveFigure(obj)
        onDuplicateFigure(obj)
        onMoveFigure(obj, step)
        onFigureSelected(obj, k)
        onCopyFigureSettings(obj, opts)
        onApplyToFigures(obj, opts)
        refreshTemplates(obj, pick)
        onApplyTemplate(obj, name, opts)
        onFigureTemplate(obj, action, opts)
        applyFigureEditor(obj, opts)
        fig = gatherFigureEditor(obj)
        applyFigureEditorDefaults(obj)
        syncFigureEditor(obj)
        layoutFigureEditor(obj)
        onFigureSectionToggled(obj, name)
        onFigureSubheadingToggled(obj, name, key, collapsed)
        gotoFigureSection(obj, name)
        onFigureSuperToggled(obj, name)
        gotoFigureSuper(obj, name)
        onFigureSearch(obj, text)
        ok = gotoFigureRow(obj, i, opts)
        ok = gotoFigureSetting(obj, id, role, panel)
        stepFigurePanel(obj, how)
        markFigurePanel(obj)
        focusFigurePane(obj, step)
        pressFigureButton(obj, key)
        w = onFigureKeys(obj)
        w = onLabelVariables(obj)
        T = labelVariableValues(obj)
        onFigureAlignEdited(obj, part)
        onFigureDefaultToggled(obj)
        onPanelAlignEdited(obj, part)
        onPanelDefaultToggled(obj)
        onPanelSelected(obj, k)
        onNewPanel(obj, opts)
        onRemovePanel(obj)
        onPanelOrder(obj, step)
        onPanelRectEdited(obj, part)
        onRectUnitsChanged(obj)
        onSnapChanged(obj)
        onArrangeToggled(obj)
        warmUp(obj)
        cancelArrange(obj, msg)
        [shown, why] = syncArrangeOverlay(obj, opts)
        onArrangeMoving(obj, id, evt, alt)
        onArrangeMoved(obj, id, evt)
        onArrangeClicked(obj, id, evt)
        onSetCorners(obj)
        ok = startCornerMode(obj, what, payload)
        nudgePanel(obj, dx, dy, how)
        onArrangeAlign(obj, how)
        onPanelTypeChanged(obj)
        onResetPanelOptions(obj)
        onForgetPanelOptions(obj)
        onLayerSelected(obj, j)
        onAddLayer(obj)
        onRemoveLayer(obj)
        onMoveLayer(obj, step)
        refreshFigureObservations(obj, opts)
        onFigureObservationChanged(obj)
        onFigureObservationStep(obj, step)
        refreshFigurePreview(obj, opts)
        switched = syncFigureView(obj)
        autoFigurePreview(obj)
        onFigureAutoRedrawChanged(obj, t)
        onCancelFigurePreview(obj)
        R = onGenerateFigure(obj, opts)
        S = onRedrawAllFigures(obj)
        [R, file] = onTestReport(obj, opts)
        h = onOpenFigureWindow(obj)
        onFigureSizeEdited(obj, part)
        showFigureSize(obj, z)
        fitFigureViews(obj)
        ok = redrawFigurePreview(obj, opts)
        onFigurePanelClicked(obj, id, panel, ctrl, fromWindow, shift)
        files = onExportPreview(obj)
        txt = onFigureCode(obj, file)
        setFigurePreviewState(obj, state, opts)
        rememberFigureAesthetics(obj, id, rules, opts)
        changed = changeFigures(obj, cfg, label)
        [k, id] = figureIndexOf(obj, id)
        [P, look] = figureDrawing(obj, id)
        onFigureAxisEdited(obj, id, panel, change)
        onPickFigureDatasets(obj, opts)
        onBrowseFigureMapping(obj, file)
        T = onEditUnitMapping(obj, opts)
        onFigureSessionPicked(obj)
        onFigureTreeSelected(obj, nodes)
        onFigureTreeClicked(obj, evt)
        onFigureGroupToggled(obj, node, collapsed)
        onFigureCheck(obj, how)
        setFiguresEnabled(obj, ks, how)
        onAddFigureOverlay(obj, shape)
        onRemoveFigureOverlay(obj)
        onDuplicateFigureOverlay(obj)
        onFigureOverlayPicked(obj)

        % --- app-wide ---
        loadPreferences(obj, openLast)
        savePreferences(obj)
        onClose(obj)
        setStatus(obj, message)
        log(obj, message)
        selectTab(obj, tab)
        onTabChanged(obj)
        onKeyPress(obj, evt)
        onKeyRelease(obj, evt)
        url = helpURL(obj, page)
        onHelp(obj, page)
        onReportIssue(obj, kind)
        body = issueReport(obj, kind, opts)
        [url, truncated] = issueURL(obj, kind, title, body)
    end

    methods (Static)
        function app = current()
            %current  The analysis app open now, for the command line: app = EphysFigGenApp.current().
            %   The app whose window is open (the first found when several
            %   are: the one made or shown last), found by its window, so
            %   an app started without keeping its handle (from the
            %   pipeline app, or EphysFigGenApp typed alone) can be reached:
            %   EphysFigGenApp.current().Plots. Empty (0x0) when none is open.
            app = EphysFigGenApp.empty;
            for f = reshape(findall(groot, '-depth', 1, 'Type', 'figure'), 1, [])
                if ~isappdata(f, 'EphysFigGenApp'); continue; end
                a = getappdata(f, 'EphysFigGenApp');
                if isa(a, 'EphysFigGenApp') && isscalar(a) && isvalid(a)
                    app = a;
                    return
                end
            end
        end
    end

    methods (Static, Hidden)
        function [rect, g] = snapRectFor(varargin)
            %snapRectFor  Arrange's snapping, private/snapRect, reached from outside the class (the tests' unit cases).
            %   [RECT, G] = EphysFigGenApp.snapRectFor(RECT, PREV, OTHERS, STEP, TOL, Name=Value)
            [rect, g] = snapRect(varargin{:});
        end
    end
end


function [steps, weights] = startupSteps()
%startupSteps  The constructor's steps on the splash (AppSplash) and the seconds each takes (measured warm).
%   The tab steps are named by their tabs, in buildUI's order; "scan" and
%   "dataset" are onScan's (the datasets found, the first one loaded).
%   "show" is the longest: the hidden window is laid out then, in one go
%   (setStatus paints nothing while the app starts; revealTab).
S = { ...
    "window", 0.2; "Data", 0.34; "Alignment", 0.97; "Figures", 4.6; "Export", 0.2; ...
    "Log", 0.02; "finish", 0.14; "prefs", 0.06; "config", 1.25; "scan", 2.0; "dataset", 0.86; "show", 6.2};
steps = [S{:, 1}];
weights = [S{:, 2}];
end


function abandonStartup(obj)
%abandonStartup  The constructor's cleanup: when it stopped before the window showed, the hidden window and the splash go.
if ~isvalid(obj) || ~obj.Splash.isActive(); return; end   % it finished: the splash closed then
if ~isempty(obj.Fig) && isvalid(obj.Fig)
    delete(obj.Fig);
end
obj.Splash.close();
end
