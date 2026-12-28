function test_EphysFigGenApp(opts)
%test_EphysFigGenApp  Headless checks of the analysis GUI over a synthetic project.
%   Builds the app on a small synthetic project run through the pipeline
%   and drives it through its own methods: the startup (built hidden behind
%   the splash, Splash=true and the -batch default without it; the tabs but
%   Data, and the Alignment tab's epoch count, waiting to be shown); opening on
%   a folder (the last config with its source switched, else a quick look);
%   LastConfigFile kept after New; the five tabs (Data, Alignment,
%   Figures, Export, Log); the toolbar (its tools, icons and
%   shortcut tooltips; Preview and Plan from another tab; its run and
%   results tools following the Export tab's buttons); Scan filling the
%   datasets table; the active dataset's lines and parameters; the Data
%   tab's Downsample... (1f: the Signals row, the dialog on the config's
%   rates with the active dataset's rates on file, OK into
%   Source.Downsample and the runner without a scan, Cancel, Rates on
%   file, a config opened with a rate); the Data tab's Filter... (1g: the
%   Filters row, the dialog on the config's filters, a cutoff past
%   Nyquist refused, OK into Source.SignalFilter and the runner, Cancel,
%   a config opened with a filter); the CSD as a signal (1j, run before
%   Close, on a fixture and an app of its own whose Signals step derived
%   it: the datasets table's CSD column after AUX, blank on the main
%   project; Observe offering it as held, its points the observations,
%   shank by shank from the top down, named by their sites' channels; a
%   heat map of the CSD of two shanks, a block of rows per shank from the
%   top down (read back from the image), the blocks named, about 0, its
%   color bar in µA/mm³; the
%   following continuous layer in µA/mm³; Downsample... and Filter...
%   listing it; Probe... off); a run's datasets and config (1h: a
%   project root changed since the scan stopping Run, Plan, Generate and
%   Test report with an alert, the scan line back with the root, a tick
%   no source change; an Export folder typed while a run goes, from a
%   timer, not reaching that run; a config whose datasets' pages get the
%   same file names warned of at Run, which goes on; a config opened while its root
%   is not there keeping its own selection; a config's keys found as the
%   runner finds them and the ones not found said; folders mode's ticks
%   in the config, its scripts and its reopened scan; a folders-mode
%   config whose selection is a project's keys, every folder ticked and
%   said; a config opened without a scan of its own keeping the keys the
%   listing lacks, said, Run and Plan refused meanwhile, forgotten when
%   another config opens); a panel's Filter... (5d.sigfilter:
%   the row by type, OK one undo step into options.filter, the preview
%   read through it, closed with another panel); the Probe... buttons
%   beside the Channels rows (5d.probepick: the window on the figure's
%   pick and the active dataset's probe, OK one named undo step, Cancel,
%   a fixed LFP layer's channels only, AUX off); grouping by
%   Depth from the Alignment controls (the epoch count reports the groups);
%   the toolbar's Preview drawing the selected figure on the Figures tab;
%   the header's column of buttons and the rows right of them;
%   Export code (its script, run, computing what the preview computed and
%   drawing it in a window of its own); the Design row on the Figures tab (the list and menu, a design chosen
%   redrawing the figure preview, Save look as design from the figure
%   preview, a heat map figure's axes rules kept for heat maps, deleting a
%   design); the epoch diagram (opened for the figure by default, redrawn
%   on an edit of its pre, Use default again, the Alignment tab's defaults,
%   closing); an event sequence for the figure's own event from the Event
%   sequence window (a bad step refused); the gather / apply round trip,
%   keeping the fields without a control (stop-event offset, length and
%   time range, trial rows); save and reopen; a version-1 config opened
%   (its plot migrated to a figure, the status bar and the Log saying so);
%   a standalone script from the app's config; Plan and a run of one
%   figure writing its pages and the report; the Figures tab (a figure from a template, its automatic id,
%   the observation picker and its preview of one unit, < and
%   > and Page Up, a continuous panel added below, an events layer on the
%   raster, the rows a panel type shows, Ctrl+digit to a section, the
%   supersections (their order, collapsing, Alt+digit), the search (a
%   row's path, a hidden row's reason, a shown row gone to and
%   highlighted, Down and Escape, a section by its title), the panel keys
%   (Ctrl+Alt+arrows by the panels' rects, Ctrl+[ and Ctrl+]) and the preview's outline of the
%   selected panel (moved without a redraw, following a resize, not in
%   Open in window), the keys window, Out of
%   date with Auto off, Cancel, the figure's own event, a panel's own
%   window, a tightened unit filter and one nothing passes, a listing
%   error, a type change, the gather / apply round trip, a remembered look
%   and Forget, another config opened, a rect the fields round kept as
%   stored, a panel removed, Undo and Bring forward settling the preview
%   from the cache with no busy card, the other panels kept (Auto always,
%   between and off; a removal that changes the epochs computes), Remove
%   panel, Duplicate ("<id> (2)"), New panel by Where (the
%   free space, below / above / right / left of the selected panel, a
%   rect; the first panel fills the page), the rect's fields in each unit
%   (a value typed, refused, kept on the page; the units switched), Boxes
%   mean and Padding round trip, Bring forward / Send back, the Snap
%   preferences, Add (a blank figure and the New panel window, answered and
%   canceled), every panel type at every place (a legend panel too, a
%   second one refused), the Id row (an id typed
%   sticks, auto goes back; references follow an automatic rename), layer and
%   figure Up / Down, no Behavior type or trials source offered, linked
%   panels' locked alignment, a panel's own options (Apply to all
%   panels in the Analysis, Display and Axes headers, Re-link all panels, Ctrl+5 / Ctrl+7), a scan listing the
%   observations again, save and reopen, its preferences restored by a new app,
%   Remove); Copy settings... between figures and into a design; File > Generate selected figure (a figure's files per observation on the ticked
%   datasets, its rows in the results table, the status bar's counts,
%   Cancel during it, a figure that is off drawn for that run only), Unit
%   report (every figure for the unit picked on the active dataset, a
%   figure of the dataset left out, an HTML report in a temporary folder,
%   the output folder untouched) and
%   the Export tab's Plan and Run listing figures; a figure across
%   sessions (the Sessions section's rows wired to the config, the mapping
%   file's Browse / Edit, Pick, the picker's matched sites, a preview
%   across both datasets, no recompute on an edit, the "Figure:" drop-down,
%   Export code across the sessions (run, the figure picked),
%   Generate into the sessions folder); the figure tree (grouped by what
%   the figures observe, by status, flat; a leaf and a header picked; the
%   check boxes of a figure and of a group, All / None / Invert; Up / Down
%   within a group; Group by and the collapsed groups restored by a new
%   app), a panel's text note and overlays (their rows reach the panel
%   picked and the preview, Add / Duplicate / Remove, another panel's
%   own);
%   favorites (the star toggles beside Dataset and the observation, the Data
%   tab's ★ column, the files beside the data read back by a scan, ★ marks
%   in the drop-downs, a unit's sort recorded, a detection channel showing
%   its channel's star, the Favorites lists, their filter, picking a unit
%   from the Figures and Alignment tabs, the last star removing the file,
%   a read-only output folder); notes (the notepad from the note buttons
%   and the Data tab's ✎ column, following the active dataset and the
%   observation as it steps, the file beside the data, ✎ marks and yellow
%   buttons, Search notes with Go to and Edit note, a scan reading them
%   back); the Edit menu's Undo and Redo of the figure editor (between
%   File and Design, grayed off the Figures tab, named after the edit; a
%   burst of one field one step, an edit outside the figures none, a
%   removed panel back and selected, Ctrl+Shift+Z, a new edit dropping the
%   redo, the description kept, the title saved again, cleared by another
%   config; FigureEditHistory's depth); Apply to figures (an edit made with
%   Ctrl held offered to the other figures' panels that take it, the
%   window's rows, All, the ticks remembered, nothing drawn again unless
%   Replot, Edit > Apply last change, Ctrl+Shift+A, Cancel, Undo, an edit
%   that stays with its figure opening none); the first-spike marks' and
%   latency box's windows (a raster's First spike row and a PSTH's Latency
%   box row, each button opening its modal window on the look, its note
%   naming the figure's rule, OK as one named undo step, the row's summary,
%   Cancel, the preview drawing the marks and the boxes); the figure's
%   First-spike latency section (5u: shown with a raster, PSTH or heat map,
%   its note naming the panels that read it, the rows of each method, a
%   method and a window as named steps, the baseline window's fields with
%   Window, a PSTH's Onset line, the preview computing the latencies once
%   for both panels and drawing the onsets, an edit of the block computing
%   no panel again, Copy settings listing the block, a figure without such
%   a panel hiding the section);
%   each figure's own preview container (a switch back shows its drawing
%   again, the same axes, without drawing it; the tree selecting the
%   figure shown and marking it bold, a preview out of date after an edit
%   of its figure only, after another dataset every one, current again
%   when the dataset comes back; the editor's sections and panel as each
%   figure left them; the observation list each figure kept (shown back
%   with its pick and not listed again, the others' forgotten by a star,
%   listed again after an edit of its filter); Remove freeing the
%   container; the cap dropping the least recently shown; Redraw All
%   drawing the enabled figures out of date up to the cap, Ctrl+R finding
%   them current, the toolbar's Cancel stopping it; Undo / Redo of an Add
%   keeping the tree, the
%   containers and the selection together);
%   a figure's Size (the editable drop-down and its suggestions, an own
%   size in px, in or cm, Lock ratio, Fit preview, a text no size refused;
%   the preview the shape of the page and drawn again without computing,
%   the export page that size, the Export tab's size followed, Undo) and a
%   Ctrl+Click on a drawn panel selecting it in the editor (no edit);
%   remembered panel options (a
%   new panel, from a script with Remembered or from the New panel window,
%   starting from the options last set on a panel of its type, an existing
%   panel left alone, a trial parameter the dataset lacks and a value of
%   the wrong class not pre-filled, Edit > Reset panel options to defaults
%   as one undo step forgetting its type's, the preference written, Forget)
%   and the color fields' swatches (one beside every color field, the
%   chooser in the tests' place: a color picked as one named step, Cancel,
%   a color typed and Undo followed by the swatch, the search going to the
%   field; the First-spike marks window's);
%   figure templates and Apply last change (the row above the preview: its
%   controls, off with no template; Save as... from a script and from its
%   window; Apply... in its window onto two figures, one undo step, each
%   keeping its title and enabled, the other figures untouched; Undo; as a
%   new figure; one part only; Update keeping the description and leaving
%   the figures applied as they were; Export, Remove, Import; the template
%   issue window's title and report; the Apply last change button on and
%   tooltipped as the Edit menu's item, naming the step, opening Apply to
%   figures); an edit of text alone (an x
%   and a y label, a panel title of its own) set on the drawn preview
%   (nothing computed or drawn again, the texts and places a whole
%   drawing's; a first title and a side drawn again);
%   a figure on the probe (5v: the Probe layout section's rows wired to
%   the config both ways, Physical enabling its rows, Across sessions
%   and On the probe excluding each other, Undo Probe layout, the
%   picker's one entry and count line, the preview's tiles and status
%   line, the tree's On the probe group, Generate writing one page);
%   label variables (5w: the "{x}" button beside each text that labels
%   the figure, its menu's items by topic with their values now, an item
%   picked added to an X axis label and a note as one named edit and
%   filled in on the preview; the list item and Help > Label variables
%   opening the list, a row clicked copying its variable; the Export
%   tab's "{x}" buttons beside the figure Folder and File names and the
%   report's Title and Folder, their tokens with their values now, a token
%   added after a _, as a subfolder, a whole folder at the start, after a
%   space);
%   the preview's badge (5x: Drawn only for a drawing of the figure as it
%   is now -- a title typed and another dataset picked from a timer while
%   the preview computes with Auto off leave it Out of date; a look
%   remembered in the preview's editor and undone, and one remembered in
%   an Open in window figure, too; a larger Export tab page draws it again
%   at its new scale with nothing computed, and another figure's kept
%   preview, out of date in the tree, is drawn again from the cache when
%   shown; an observation picked and a y axis moved from a timer while a
%   run goes leave it Out of date; Open in window and Export preview
%   compute such a drawing again first);
%   Arrange over the preview (5h.arrange: the overlay and a box per panel,
%   the outline hidden; a drag's step snapped with the guides and the
%   fields, the figure untouched; its release one undo step, laid out in
%   place (the editor's rows a moment after, by a timer), never drawn
%   again: out of date when the time stack changes, drawn again at
%   Arrange off when Auto allows; Escape and Alt;
%   equal spacing and size; snapRect's unit cases; the arrow keys and their
%   one undo step; several panels selected with Shift+click (moved, resized,
%   nudged and removed together, Escape, a plain click); Set corners and New panel drawn by two clicks, Escape,
%   a click off the page; the floating legend made a legend panel; out of
%   date, another figure, a probe figure; off again with Ctrl+Click, the
%   overlay hidden and shown again with the same boxes);
%   Arrange's align bar (5h.align: in the templates' place, the preview
%   the same size; left edges by the boxes, the axes and the labels; one
%   panel to the page; Space evenly with even gaps and a Gap; one undo
%   step each, laid out in place; its choices as preferences, the Gap in
%   the units picked);
%   the stuck and broken states (5y: an interrupted preview, Run and Scan while one computes, Close with a failing
%   step or during a run, Max groups above 100, a config a control cannot show, the arrows after a click elsewhere,
%   the notepad after a re-scan, Apply last change after Up / Down, the Shift+click selection after another figure);
%   the command line (5z: app.Plots, a PlotConsole, and EphysFigGenApp.current(); a figure, a panel and a part as
%   objects, by id, number or role, each typed alone saying what it holds; a look set at once on one panel's part,
%   remembered for that panel as one named undo step and drawn again with nothing computed; a part of the whole
%   figure, set(...) and a color by name; a panel's look after the figure's, and the figure's again; values,
%   properties and settings refused, nothing changed; a look forgotten, Undo, forget(); Immediate off keeping a
%   look, a figure's setting, a panel's and a piece of one, read back as they will be, apply() as one undo step,
%   show(), discard(), Immediate on again; a figure not shown, a figure removed);
%   closing (no plot or session preference written). The app's preferences live in a
%   temporary file for the run (AppPrefs.useTemporary), never the user's.
%
%   Usage:  test_EphysFigGenApp
%           test_EphysFigGenApp(Sections="5i")            % some sections (TestSections): "5d" runs every 5d.*
%           run_all_tests({'test_EphysFigGenApp:5i,5j'})
%
%   Every section after the fixture and the app's build is guarded by
%   S.sec: a section run alone sets up what it needs from the earlier ones
%   through the prep helpers (savedConfig, groupedBy, exported, withFigure,
%   noFigures, called at its top) or declares it in Needs (the 5d.* ladder).

arguments
    opts.Sections (1,:) string = string.empty(1, 0)
end

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'pipeline'));
addpath(repo);
addpath(genpath(fullfile(repo, 'vendor')));

root = fullfile(tempdir, sprintf('AnaApp_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
g = EphysFigGenApp.PrefGroup;
restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU> preferences in a temporary file, never the user's
cleanup = onCleanup(@() removeRoot(root));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end

fprintf('\n== 0. fixture ==\n');
F = makeAnalysisFixture(string(root), Scenarios=["clean" "late-start"], NumTrials=12);
check(numel(F.names) == 2, 'two datasets run through the pipeline');

app = EphysFigGenApp(F.proj);   % built on the project and scanned: the setup every section runs on
appCleanup = onCleanup(@() closeApp(app));

% what the sections share: key presses, the figure editor's controls and sections, the preview's axes and title,
% a panel's rect near the one wanted, section 4's Export folder and config file, the two datasets' places in the Runner
pressed = @(k, mods) struct('Key', k, 'Modifier', {mods}, 'Character', '');
FE = app.FigureEditor;
FA = app.FigureAlignControls;
FP = app.PanelAlignControls;
figAxes = @() findall(app.FigurePreviewPanel, 'Type', 'axes', '-regexp', 'Tag', '^(axes|rasterAxes)$');
figTitle = @() previewTitle(app.FigurePreviewPanel);
rectIs = @(r, want) numel(r) == 4 && all(abs(double(r) - want) < 1e-6);
secOf = @(n) app.FigureSections([app.FigureSections.Name] == n);
outRoot = fullfile(root, 'out');
cfgFile = fullfile(root, 'app_analysis.json');
kF1 = find(app.Runner.Names == F.names(1));
kF2 = find(app.Runner.Names == F.names(2));

% the sections (TestSections): what one run alone needs from the earlier ones, rows [id, prerequisite] (the 5d.* ladder);
% the rest of its state comes from the prep helpers below, called at its top
needs = ["5d.observe" "5d.add"; "5d.layers" "5d.add"; "5d.keys" "5d.layers"; "5d.search" "5d.layers"; ...
    "5d.outline" "5d.layers"; "5d.goto" "5d.add"; "5d.stale" "5d.layers"; "5d.align" "5d.layers"; ...
    "5d.filter" "5d.add"; "5d.pergroup" "5d.add"; "5d.ownsel" "5d.add"; "5d.conttrials" "5d.layers"; ...
    "5d.type" "5d.add"; "5d.applyall" "5d.layers"; "5d.multi" "5d.layers"; "5d.look" "5d.add"; "5d.otherconfig" "5d.add"; ...
    "5d.quick" "5d.layers"; "5d.remove" "5d.layers"; "5d.arrange" "5d.add"; "5d.newpanel" "5d.add"; "5d.follow" "5d.add"; ...
    "5d.probemap" "5d.add"; "5d.eventtrace" "5d.add"; "5d.trialmeasure" "5d.add"; "5d.psth" "5d.remove"; "5d.scan" "5d.add"; ...
    "5d.saveprefs" "5d.remove"; "1e" "1"; "1f" "1"; "1g" "1"; "1h" "1"; "1i" "1"; "5d.sigfilter" "5d.layers"; "5d.probepick" "5d.layers"];
S = TestSections(mfilename, opts.Sections, Needs=needs);
timing = onCleanup(@() S.done()); %#ok<NASGU> the sections' times, even after a failure on the way

    function restoreFile1i(from, to)
        %restoreFile1i  A file section 1i moved away put back, when it is still where it was put.
        if isfile(from) && ~isfile(to); movefile(from, to); end
    end

    function savedConfig()
        %savedConfig  The config saved to cfgFile once (section 4's Save As): onSaveConfig then saves there instead of opening uiputfile.
        if all(app.Config.File == ""); app.onSaveConfigAs(string(cfgFile)); end
    end

    function t = overlaysHeading(sec)
        %overlaysHeading  The text of the Overlays sub-heading of the Annotations section SEC (it counts the overlays: "Overlays (2)").
        k = find(sec.Sub & sec.SubKey == "overlays", 1);
        t = string(sec.Items{k}(1).Text);
    end

    function groupedBy(by)
        %groupedBy  The defaults aligned on Stim and grouped by the parameter BY, as section 2 sets them; nothing when they are.
        if isequal(string(app.Config.Defaults.Selection.groupBy), string(by)); return; end
        app.AlignControls.Line.Value = 'Stim';
        app.AlignControls.Group1.Value = char(by);
        app.onConfigChanged("defaults");
    end

    function exported()
        %exported  Section 4's Export and Report settings: PNG pages at 60 dpi under outRoot/<Name>, the report in outRoot at 50 dpi.
        if string(app.ExportControls.Folder.Value) == string(fullfile(outRoot, '{Name}')); return; end
        app.ExportControls.Folder.Value = fullfile(outRoot, '{Name}');
        app.ExportControls.svg.Value = false;
        app.ExportControls.png.Value = true;
        app.ExportControls.Dpi.Value = 60;
        app.ReportControls.Folder.Value = outRoot;
        app.ReportControls.Dpi.Value = 50;
        app.onConfigChanged("export");
    end

    function withFigure(template)
        %withFigure  A figure from TEMPLATE when the config has none (section 3's "PSTH units").
        if isempty(app.Config.Figures); app.onAddFigure(template); end
    end

    function unitsTo(u)
        %unitsTo  The Layout section's Units set to U, as a pick in its drop-down does (onRectUnitsChanged).
        FE.rectUnits.Value = u;
        FE.rectUnits.ValueChangedFcn(FE.rectUnits, []);
    end

    function noFigures()
        %noFigures  Every figure removed: the section starts from none (the earlier sections leave theirs saved).
        while ~isempty(app.Config.Figures)
            app.onFigureSelected(1);
            app.onRemoveFigure();
        end
    end

    function v = drawn5z(panel, role, prop)
        %drawn5z  Property PROP of the part ROLE the shown preview draws in panel PANEL, as exported ([] when it draws none).
        v = [];
        C5z = PlotAesthetics.components(app.FigurePreviewPanel);
        k5z = find(C5z.Role == role & C5z.Tile > 0 & C5z.TileName == panel, 1);
        if ~isempty(k5z); v = PlotAesthetics.getValue(C5z.Handles{k5z}(1), prop); end
    end

applyRows = [];    % the Apply to figures window's rows as it opened (answerApply)
applyCount = "";   % its count after All
applyFilter = [];  % what its filters did (answerApply): [rows shown for "continuous", ticks kept after None on those, rows shown for "has it", rows back]
    function answerApply(D, want, replot, accept)
        %answerApply  Answer Apply to figures: its rows noted (applyRows), All pressed (applyCount), WANT ticked, Replot REPLOT, then Apply (ACCEPT) or Cancel.
        applyRows = D.Table.Data;
        if height(applyRows) == 2 && isempty(applyFilter)
            D.Text.Value = 'continuous';
            D.Text.ValueChangedFcn(D.Text, []);
            shown1 = height(D.Table.Data);
            press(D, "None");
            D.Text.Value = '';
            D.Text.ValueChangedFcn(D.Text, []);
            kept = nnz(D.Table.Data.Apply);   % the hidden row kept its tick, the one None cleared did not
            D.Show.Value = 'has';
            D.Show.ValueChangedFcn(D.Show, []);
            shown2 = height(D.Table.Data);
            D.Show.Value = 'all';
            D.Show.ValueChangedFcn(D.Show, []);
            applyFilter = [shown1 kept shown2 height(D.Table.Data)];
        end
        press(D, "All");
        applyCount = string(D.Count.Text);
        D.Table.Data.Apply = reshape(logical(want), [], 1);
        D.Replot.Value = replot;
        if accept; press(D, "Ok"); else; press(D, "Cancel"); end
    end

templateRows = [];   % the Apply figure template window's figures as it opened (answerTemplate)
    function answerTemplate(D, want, parts, asNew)
        %answerTemplate  Answer Apply figure template: its rows noted (templateRows), WANT ticked, the PARTS ticked, New ASNEW, Apply.
        templateRows = D.Table.Data;
        D.Table.Data.Apply = reshape(logical(want), [], 1);
        for tplPart = string(fieldnames(D.Parts)).'
            D.Parts.(tplPart).Value = ismember(tplPart, parts);
        end
        D.New.Value = asNew;
        press(D, "Ok");
    end

if S.sec("1", "build, open the project, scan")
    check(app.Fig.Visible == "on" && ~app.Splash.isActive() && app.Splash.Window == "" && isempty(findall(groot, 'Tag', 'AppSplash')) ...
        && isequal(app.Splash.History.Step.', ["window" "Data" "Alignment" "Figures" "Export" "Log" "finish" "prefs" "scan" "dataset" "show"]), ...
        'under -batch the app starts without the splash window: built hidden, each tab, the scan and the first dataset a step, then shown');
    hiddenIn = @(t) all(string({t.Children.Visible}) == "off");
    check(~hiddenIn(app.TabData) && hiddenIn(app.TabAlign) && hiddenIn(app.TabFigures) && hiddenIn(app.TabExport) ...
        && hiddenIn(app.TabLog) && startsWith(app.AlignSummaryLabel.Text, "On the Data tab"), ...
        'the window shows with the Data tab''s contents alone; the other tabs'' wait, and so does the Alignment tab''s epoch count');
    app.selectTab(app.TabAlign);
    alignShown = ~hiddenIn(app.TabAlign) && ~startsWith(app.AlignSummaryLabel.Text, "On the Data tab");
    app.selectTab(app.TabFigures);
    check(alignShown && ~hiddenIn(app.TabFigures) && hiddenIn(app.TabExport), ...
        'a tab''s contents show when it is first shown (revealTab), the Alignment tab''s epoch count drawn then');
    app.selectTab(app.TabData);
    check(isvalid(app.Fig) && numel(app.Tabs.Children) == 5 && app.Tabs.Children(1) == app.TabData ...
        && app.Tabs.Children(2) == app.TabAlign && app.Tabs.Children(3) == app.TabFigures && app.Tabs.Children(4) == app.TabExport ...
        && app.Tabs.Children(5) == app.TabLog && ~isprop(app, 'TabChronux') && ~isprop(app, 'TabPlots') && ~isprop(app, 'TabSessions'), ...
        'the app has the Data, Alignment, Figures, Export and Log tabs');
    T = app.DatasetsTable.Data;
    check(~isempty(app.Runner) && height(T) == 2 && all(T.Run) && isequal(sort(T.Name), sort(F.names(:))) ...
        && all(T.LFP == "✓") && all(T.Behavior == "✓"), 'the project root was scanned: both datasets, ticked, with LFP and behavior');
    check(app.Config.Source.Mode == "project" && app.Config.Source.Root == F.proj && ~startsWith(app.Fig.Name, "*"), ...
        'a new config for the project, clean');
    check(all(ismember(["Subject" "Date" "Idx"], string(T.Properties.VariableNames))) && all(T.Subject ~= "") ...
        && all(~cellfun(@isempty, regexp(cellstr(T.Date), '^\d{4}-\d{2}-\d{2}$', 'once'))) && isequal(T.Idx, (1:2).') ...
        && app.DatasetsTable.ColumnSortable(1), 'the datasets table has Subject and Date, a hidden Idx, and sorts on a header click');
    check(ismember("Tags", string(T.Properties.VariableNames)) && isstring(T.Tags) && numel(app.DatasetsTable.ColumnName) == width(T) ...
        && app.DatasetsTable.ColumnName{find(string(T.Properties.VariableNames) == "Tags")} == "Tags", 'the datasets table has a read-only Tags column after Key');
    app.DatasetsSort = struct('column', "Name", 'direction', "descend");   % as a click on Name leaves it
    app.refreshDatasetsTable();
    T2 = app.DatasetsTable.Data;
    check(isequal(T2.Name, sort(F.names(:), 'descend')) && isequal(T2.Idx, arrayfun(@(n) find(app.Runner.Names == n), T2.Name)), ...
        'a remembered sort orders the rows and each row keeps its dataset''s place in the Runner (Idx)');
    app.onDatasetCellSelection(struct('Indices', [1 4]));   % the Name cell (Run, ★ and ✎ before it do not select)
    check(app.Runner.Names(app.ActiveIdx) == T2.Name(1), 'a click goes to the row''s dataset, whatever the sort');
    T2.Run(1) = false;
    app.DatasetsTable.Data = T2;
    app.onDatasetsTableEdited([]);
    check(isequal(app.Ticked, ~(app.Runner.Names == T2.Name(1))), 'a Run tick goes to the row''s dataset, whatever the sort');
    T2.Run(1) = true;
    app.DatasetsTable.Data = T2;
    app.onDatasetsTableEdited([]);
    app.clearDatasetsSort();
    check(~TableSort.isSorted(app.DatasetsSort) && isequal(app.DatasetsTable.Data.Idx, (1:2).') && all(app.Ticked), ...
        'Clear sort puts the rows back in the scan order');
    % the filter above the table: Subject and Tags (any / all of) hide rows, a hidden row keeps its tick,
    % Tick shown only and Untick all set the ticks from what shows
    fk = {char(app.Runner.Keys(kF1)), char(app.Runner.Keys(kF2))};
    app.Runner.source(kF1); app.Runner.source(kF2);   % both loaded: the table's tags are their sources'
    tags0 = {setSourceTags(app, fk{1}, {'pilot'}), setSourceTags(app, fk{2}, {'draft', 'pilot'})};
    app.refreshDatasetsTable();
    T0 = app.DatasetsTable.Data;
    subjOf = @(kk) T0.Subject(T0.Idx == kk);
    s1 = subjOf(kF1);
    check(isequal(app.SubjectFilterDropDown.Items, [{'(any)'}, cellstr(unique(T0.Subject)).']) ...
        && isequal(app.TagFilterDropDown.Items, {'(any)', 'draft', 'pilot'}) && app.FilterLabel.Text == "", ...
        'the Subject and Tags filters list the subjects and tags in use; no filter on, no count');
    filterBy(app, s1, '(any)', 'any');
    T3 = app.DatasetsTable.Data;
    nS1 = nnz(T0.Subject == s1);
    filterBy(app, lower(s1) + ", nosuch", '(any)', 'any');
    T4 = app.DatasetsTable.Data;
    filterBy(app, "nosuch*", '(any)', 'any');
    check(all(T3.Subject == s1) && height(T3) == nS1 && any(T3.Idx == kF1) && height(T4) == nS1 ...
        && height(app.DatasetsTable.Data) == 0 && app.FilterLabel.Text == "showing 0 of 2 (2 ticked hidden)" && all(app.Ticked), ...
        'Subject keeps the datasets of the subjects picked or typed (several, case ignored, * wildcards); hidden rows keep their ticks, counted');
    filterBy(app, '(any)', 'draft', 'any');
    T5 = app.DatasetsTable.Data;
    filterBy(app, '(any)', 'draft, pilot', 'any');
    T6 = app.DatasetsTable.Data;
    filterBy(app, '(any)', 'draft, pilot', 'all');
    T7 = app.DatasetsTable.Data;
    filterBy(app, '(any)', 'Bad Tag!', 'any');
    check(isequal(T5.Idx, kF2) && height(T6) == 2 && isequal(T7.Idx, kF2) && height(app.DatasetsTable.Data) == 0, ...
        'Tags keeps the datasets holding any of the tags, or all of them; a term that is no tag matches nothing');
    filterBy(app, s1, 'draft', 'any');
    check(isequal(reshape(app.DatasetsTable.Data.Idx, 1, []), reshape(kF2(subjOf(kF2) == s1), 1, [])), ...
        'Subject and Tags together keep the datasets that pass both');
    % the EphysDatasetBrowser's other selections: "not" subjects, "not" tags, Search over name, key, subject and tags
    filterBy(app, '(any)', '(any)', 'any', NotSubject=s1);
    U1 = app.DatasetsTable.Data;
    filterBy(app, '(any)', '(any)', 'any', NotTags='draft');
    U2 = app.DatasetsTable.Data;
    filterBy(app, '(any)', 'pilot', 'any', NotTags='draft, nosuch');
    U3 = app.DatasetsTable.Data;
    filterBy(app, s1, '(any)', 'any', NotSubject=s1);
    nNone = height(app.DatasetsTable.Data);
    check(isequal(sort(U1.Idx), sort(T0.Idx(T0.Subject ~= s1))) && isequal(U2.Idx, kF1) && isequal(U3.Idx, kF1) && nNone == 0, ...
        '"not" subject and "not" tags drop the datasets of those subjects or holding any of those tags; a "not" cancels the same pick');
    filterBy(app, '(any)', '(any)', 'any', Search=lower(s1) + " " + T0.Name(T0.Idx == kF1));
    V1 = app.DatasetsTable.Data;
    filterBy(app, '(any)', '(any)', 'any', Search='DRAFT');
    V2 = app.DatasetsTable.Data;
    filterBy(app, '(any)', 'pilot', 'any', Search='draft');
    V3 = app.DatasetsTable.Data;
    filterBy(app, '(any)', '(any)', 'any', Search='nosuchword');
    check(isequal(V1.Idx, kF1) && isequal(V2.Idx, kF2) && isequal(V3.Idx, kF2) && height(app.DatasetsTable.Data) == 0 ...
        && contains(app.FilterLabel.Text, "showing 0 of 2"), ...
        'Search keeps the datasets whose name, key, subject and tags hold every word (case ignored), together with the other filters');
    check(isequal(app.NotSubjectFilterDropDown.Items, app.SubjectFilterDropDown.Items) ...
        && isequal(app.NotTagFilterDropDown.Items, app.TagFilterDropDown.Items), ...
        'the "not" lists hold the same subjects and tags in use');
    % the filter is the config's Source.Filter: a change is an edit (the title's "*"), and a config applied
    % (opened, Undo) sets the filter and filters the table again, without asking for a new scan
    savedF = app.SavedConfigStruct;
    app.SavedConfigStruct = app.Config.toStruct();   % as if just saved
    filterBy(app, '(any)', 'draft', 'all', NotSubject='nosuch');
    cfgF = app.Config;
    titleF = string(app.Fig.Name);
    filterBy(app, '(any)', '(any)', 'any');
    F0 = app.Config.Source.Filter;
    n0 = height(app.DatasetsTable.Data);
    scanText = string(app.ScanLabel.Text);
    app.applyConfig(cfgF);
    check(isequal(cfgF.Source.Filter, struct('Subjects', "", 'ExcludeSubjects', "nosuch", 'Tags', "draft", 'TagMode', "all", ...
        'ExcludeTags', "", 'Search', "")) && startsWith(titleF, "* ") && all(structfun(@(v) v == "", rmfield(F0, 'TagMode'))) && n0 == 2 ...
        && string(app.TagFilterDropDown.Value) == "draft" && string(app.TagFilterModeDropDown.Value) == "all" ...
        && string(app.NotSubjectFilterDropDown.Value) == "nosuch" && string(app.SubjectFilterDropDown.Value) == "(any)" ...
        && isequal(app.DatasetsTable.Data.Idx, kF2) && string(app.ScanLabel.Text) == scanText, ...
        'the filter is the config''s Source.Filter ("" = off; a change marks the config unsaved); a config applied sets it and filters the table, no new scan asked for');
    app.SavedConfigStruct = savedF;
    filterBy(app, '(any)', 'draft', 'any');
    Tt = app.DatasetsTable.Data;
    Tt.Run(:) = false;
    app.DatasetsTable.Data = Tt;
    app.onDatasetsTableEdited([]);
    check(app.Ticked(kF1) && ~app.Ticked(kF2), 'a tick cleared on the row shown leaves the hidden dataset''s alone');
    app.onTickDatasets("shown");
    check(~app.Ticked(kF1) && app.Ticked(kF2) && app.Config.Source.Selection == "list" ...
        && isequal(app.Config.Source.Datasets, app.Runner.Keys(kF2)) && app.FilterLabel.Text == "showing 1 of 2", ...
        'Tick shown only ticks the rows shown and clears the hidden ones; the config''s selection follows');
    app.onTickDatasets("none");
    noneTicked = ~any(app.Ticked);
    filterBy(app, '(any)', '(any)', 'any');
    app.onTickDatasets("shown");
    check(noneTicked && all(app.Ticked) && height(app.DatasetsTable.Data) == 2 && app.FilterLabel.Text == "" ...
        && app.Config.Source.Selection == "all", 'Untick all clears every tick; with no filter on, Tick shown only ticks every dataset');
    setSourceTags(app, fk{1}, tags0{1}); setSourceTags(app, fk{2}, tags0{2});
    app.refreshDatasetsTable();
    k = find(app.Runner.Names == F.names(1));
    app.selectDataset(k);
    check(app.ActiveIdx == k && any(app.LinesTable.Data.Line == "Stim") && any(app.ParamsTable.Data.Parameter == "Depth") ...
        && contains(app.BehaviorLabel.Text, "12 trials") && height(app.UnitsTable.Data) > 0, ...
        'the active dataset shows its lines (Stim), parameters (Depth), trials and units');
    nUk = numel(app.Runner.Outputs(k).load("sorting").unitId);
    dItems = string(app.FiguresDatasetDropDown.Items);
    check(dItems(k) == F.names(1) + sprintf("  (%d units)", nUk) && all(startsWith(dItems, app.Runner.Names)) ...
        && isequal(dItems, string(app.AlignDatasetDropDown.Items)) ...
        && isequal(app.FiguresDatasetDropDown.ItemsData, 1:2) && app.FiguresDatasetDropDown.Value == k, ...
        sprintf('the Dataset drop-downs name each dataset with its sorted units once opened ("%s"); the pick is by index', dItems(k)));
    gItems = string(app.AlignControls.Group1.Items(2:end));
    [~, gOrd] = sort(lower(gItems));
    check(any(string(app.AlignControls.Line.Items) == "Stim") && any(gItems == "Depth") && any(gItems == "RespCode") ...
        && isequal(gItems, gItems(gOrd)), 'the Alignment boxes list the lines and every parameter (RespCode too), alphabetically');
    key1 = app.Runner.Keys(k);
    app1 = EphysFigGenApp(F.proj, Datasets=key1);
    [~, leaf1] = fileparts(key1);
    check(app1.Config.Source.Selection == "list" && isequal(app1.Config.Source.Datasets, key1) ...
        && height(app1.DatasetsTable.Data) == 2 && isequal(app1.Ticked, app1.Runner.Keys == key1) ...
        && app1.ActiveIdx >= 1 && app1.Runner.Names(app1.ActiveIdx) == F.names(1) ...
        && app1.Config.Name == string(leaf1) + " quick look" && ~startsWith(app1.Fig.Name, "*"), ...
        ['Datasets= (the pipeline app''s Tools panel) ticks only those datasets of the project to run, ' ...
        'the first one active, and names the config after the one']);
    a1 = app1.ActiveIdx;
    o1 = find(~app1.Ticked, 1);
    dd1 = [app1.AlignDatasetDropDown app1.FiguresDatasetDropDown];
    listed = @(idx, active) all(arrayfun(@(d) isequal(d.ItemsData, idx) && numel(d.Items) == numel(idx) && d.Value == active, dd1));
    onlyTicked = listed(a1, a1);
    app1.selectDataset(o1);   % as a click on the unticked row
    withActive = listed(sort([a1 o1]), o1);
    T1 = app1.DatasetsTable.Data;
    T1.Run = T1.Idx == o1;
    app1.DatasetsTable.Data = T1;
    app1.onDatasetsTableEdited([]);
    followsTicks = listed(o1, o1);
    T1.Run(:) = false;
    app1.DatasetsTable.Data = T1;
    app1.onDatasetsTableEdited([]);
    check(onlyTicked && withActive && followsTicks && listed(1:2, o1), ...
        ['the Alignment and Figures tabs'' Dataset drop-downs list only the ticked datasets, and the active one ' ...
        'when it is not ticked; they follow the Run ticks; none ticked lists every dataset']);
    closeApp(app1);
end

if S.sec("1b", "Toolbar: the most used commands")
    tools = flip(app.Toolbar.Children);
    tags = string({tools.Tag});
    check(isequal(tags, ["new" "open" "save" "undo" "redo" "scan" "preview" "notes" "validate" "plan" "run" "cancel" "report" "figurefolder" "pipelineapp" "help"]) ...
        && isequal(find(logical([tools.Separator])), [4 6 9 13 15 16]) ...
        && all(isfile(fullfile(here, 'icons', 'toolbar', tags + ".svg"))), ...
        'the toolbar holds the config, undo, look, run, results, app and help commands in groups, each with its icon');
    if ismac; modifier = "Cmd+"; else; modifier = "Ctrl+"; end
    tips = string({tools.Tooltip});
    menuItems = findall(app.FileMenu, 'Type', 'uimenu');   % the Edit menu's Undo and Redo are tools of their own (5k)
    keyed = menuItems(strlength(string({menuItems.Accelerator})) > 0);
    keyed = keyed(keyed ~= app.GenerateFigureMenu);   % Generate selected figure (Ctrl+G) is a Figures tab command: the menu's alone
    named = erase(string({keyed.Text}), "...") + " (" + modifier + string({keyed.Accelerator}) + ")";
    check(numel(keyed) == 3 && all(ismember(named, tips)) && nnz(contains(tips, "(" + modifier)) == numel(keyed) + 2 ...
        && all(strlength(tips) > 0) && app.GenerateFigureMenu.Accelerator == "G", ...
        'every File menu shortcut but Generate selected figure''s is on the toolbar, named in its tool''s tooltip, and no tooltip names another but Undo and Redo''s');
    check(app.ToolbarValidateTool.Enable == "on" && app.ToolbarPlanTool.Enable == "on" && app.ToolbarRunTool.Enable == "on" ...
        && app.ToolbarCancelTool.Enable == "off" && app.ToolbarReportTool.Enable == "off" && app.ToolbarFolderTool.Enable == "off", ...
        'before a run: Validate, Plan and Run are on; Cancel, the report and the figure folder off');
end

if S.sec("1b.icons", "Button icons: the main buttons and the editor's section headers show icons, white on the colored buttons")
    iconRoot = fullfile(here, 'icons', 'buttons');
    inRoot = fullfile('icons', 'buttons');
    btn = findall(app.Fig, 'Type', 'uibutton', '-or', 'Type', 'uistatebutton');
    paths = strings(size(btn));
    for i = 1:numel(btn)
        if ischar(btn(i).Icon) || isstring(btn(i).Icon); paths(i) = string(btn(i).Icon); end
    end
    mine = contains(paths, inRoot);
    E = app.FigureEditor;
    must = {app.ScanButton app.BrowseRootButton app.DownsampleButton app.SignalFilterButton app.ValidateButton app.PlanButton ...
        app.RunButton app.CancelButton app.OpenReportButton app.OpenFolderButton app.RunStrip.Cancel app.AddFigureButton ...
        app.RemoveFigureButton app.DuplicateFigureButton app.UpFigureButton app.DownFigureButton app.CopyFigureButton ...
        app.FigurePreviewButton app.FigureRedrawAllButton app.FigureExportPreviewButton app.FigureCodeButton app.FigureOpenButton ...
        app.FigureArrangeButton app.FigureTemplateApplyButton app.FigureTemplateRemoveButton E.newPanel E.setCorners E.removePanel ...
        E.addLayer E.removeLayer E.filterEdit E.ovAddLine E.ovRemove E.editAesthetics};
    hasIcon = cellfun(@(b) contains(string(b.Icon), inRoot), must);
    check(all(hasIcon) && nnz(mine) >= numel(must) && all(isfile(paths(mine))), ...
        'the main buttons of every tab show an icon of analysis/icons/buttons, each a file');
    light = contains(paths, fullfile(inRoot, 'light'));
    colored = arrayfun(@(b) isequal(b.FontColor, [1 1 1]), btn);
    check(isequal(light(mine), colored(mine)), ...
        'a colored button (primary, confirm, danger) shows the white twin of its icon, every other button the dark one');
    Sx = app.FigureSections([app.FigureSections.Title] ~= "");
    secIcons = arrayfun(@(s) string(s.Toggle.Icon), Sx);
    check(all(isfile(secIcons)) && numel(unique(secIcons)) == numel(Sx) && ~any(contains(secIcons, fullfile(inRoot, 'light'))), ...
        'every section of the figure editor has an icon of its own in its pale header');
    b = app.FigureOpenButton;
    was = string(b.Icon);
    styleButton(b, "danger");
    toLight = endsWith(string(b.Icon), fullfile('light', 'openWindow.svg'));
    styleButton(b, "attention");
    back = string(b.Icon) == was;
    styleButton(b);
    check(toLight && back && string(b.Icon) == was, ...
        'styleButton swaps a button''s icon for its white twin while the button is colored, and back after');
    dark = dir(fullfile(iconRoot, '*.svg'));
    lite = dir(fullfile(iconRoot, 'light', '*.svg'));
    check(~isempty(dark) && isequal(sort(string({dark.name})), sort(string({lite.name}))), ...
        'every button icon has its white twin (tools/makeButtonIcons.py writes both)');
end

if S.sec("1c", "Help menu: GitHub issue and feature request")
    items = flip(string({app.HelpMenu.Children.Text}));
    check(isequal(items(end-4:end), ["Report an issue on GitHub..." "Request a feature on GitHub..." "Report a figure template issue..." ...
        "Request a figure template feature..." "About EphysFigGenApp"]), ...
        'the Help menu ends with the two GitHub issue items, the two about figure templates and About');
    app.log("synthetic log line for the report");
    bug = app.issueReport("bug", Description="the preview stops here");
    check(contains(bug, "### What happened") && contains(bug, "the preview stops here") ...
        && contains(bug, "### Steps to reproduce") && contains(bug, "<summary>System</summary>") ...
        && contains(bug, "<summary>Analysis config</summary>") && contains(bug, string(F.proj)) ...
        && contains(bug, "2 scanned, 2 ticked") && contains(bug, "<summary>Config JSON</summary>") ...
        && contains(bug, """schema""") && contains(bug, "<summary>Log tab</summary>") ...
        && contains(bug, "synthetic log line for the report") && contains(bug, "Filed from the EphysFigGenApp"), ...
        'a bug report carries the description, the system, the config and the log tab');
    feat = app.issueReport("feature", Description="a button that stitches", System=false, Config=false, Logs=false);
    check(contains(feat, "### What would you like to be able to do") && contains(feat, "a button that stitches") ...
        && ~contains(feat, "<details>") && ~contains(feat, "### What happened") && ~contains(feat, string(F.proj)), ...
        'a feature request keeps only what is ticked: no system, config or log');
    check(~contains(app.issueReport("bug", System=false, Config=false, Logs=false), "<details>") ...
        && contains(app.issueReport("bug", System=false, Config=false, MaxLogLines=1), "the last 1 of "), ...
        'the log is cut to its last lines and says how many it had');
    [url, cut] = app.issueURL("bug", "a title", "line one" + newline + "line two");
    check(startsWith(url, app.RepoURL + "/issues/new?") && contains(url, "title=a%20title") ...
        && contains(url, "body=line%20one%0Aline%20two") && contains(url, "labels=bug") ...
        && ~cut && ~contains(url, " ") && ~contains(url, newline), ...
        'the issue address is the prefilled form, percent-encoded');
    check(contains(app.issueURL("feature", "t", "b"), "labels=enhancement"), 'a feature request is filed as an enhancement');
    [long, cut] = app.issueURL("bug", "t", join(repmat("0123456789", 1, 2000), newline));
    check(cut && strlength(long) <= IssueReport.MaxURL && contains(long, "was%20too%20long%20for%20the%20address"), ...
        'a report too long for the address is cut and says so in the body');
    app.onReportIssue("feature");
    dlg = findall(groot, 'Type', 'figure', 'Name', 'Request a feature');
    dlgClean = onCleanup(@() delete(dlg)); %#ok<NASGU>
    boxes = findall(dlg, 'Type', 'uicheckbox');
    btns = findall(dlg, 'Type', 'uibutton');
    area = findall(dlg, 'Type', 'uitextarea', 'Editable', 'off');
    check(isscalar(dlg) && isequal(sort(string({boxes.Text})), sort(["System info" "Analysis config" "Log tab"])) ...
        && isequal(sort(string({btns.Text})), sort(["Open on GitHub" "Copy report" "Cancel"])) ...
        && nnz([boxes.Value]) == 1 && string(boxes([boxes.Value]).Text) == "System info" ...
        && contains(strjoin(string(area.Value), newline), "<summary>System</summary>") ...
        && ~contains(strjoin(string(area.Value), newline), "<summary>Analysis config</summary>"), ...
        'the feature dialog starts with only the system info ticked and previews the report');
    cfgBox = boxes(string({boxes.Text}) == "Analysis config");
    cfgBox.Value = true;
    cfgBox.ValueChangedFcn(cfgBox, []);
    check(contains(strjoin(string(area.Value), newline), "<summary>Analysis config</summary>"), ...
        'ticking a section puts it in the preview');
    delete(dlg);
end

if S.sec("1d", "messages: what stops an action is an alert that says what to do; the issues table's double click; the starter figure; skip remedies; the run strip")
    wasCapture = AppDialog.capture(true);
    captureBack = onCleanup(@() AppDialog.capture(wasCapture)); %#ok<NASGU> the tests read the alerts, none is shown
    AppDialog.captured(Clear=true);
    alertsOf = @() AppDialog.captured(Clear=true);
    % the status bar holds the whole message as its tooltip
    app.setStatus("A long message that the status bar could clip");
    check(string(app.StatusBar.Tooltip) == "A long message that the status bar could clip", 'the status bar''s tooltip holds the whole message');
    % no project: Scan names the Data tab's root, Plan has a button to it, a root that is not there and an empty one say so
    app2 = EphysFigGenApp("", Splash=false);
    app2Clean = onCleanup(@() closeApp(app2)); %#ok<NASGU>
    app2.RootField.Value = '';
    app2.onConfigChanged("source");
    app2.onScan();
    A = alertsOf();
    check(numel(A) == 1 && A(1).Title == "Scan" && A(1).Message == "Choose the project root on the Data tab first." ...
        && app2.Tabs.SelectedTab == app2.TabData && isempty(app2.Runner), ...
        'Scan with no project root: an alert "Choose the project root on the Data tab first." and the Data tab');
    app2.onPlan();
    A = alertsOf();
    check(numel(A) == 1 && A(1).Message == AppDialog.noProject(Where="Data") && isequal(string(A(1).Options), ["Go to Data tab" "Close"]) ...
        && contains(A(1).Message, "the project root") && contains(string(app2.StatusBar.Text), "No project is loaded"), ...
        'Plan with no project: the one "No project is loaded" message, with a Go to Data tab button');
    app2.RootField.Value = fullfile(root, 'nothere');
    app2.onConfigChanged("source");
    app2.onScan();
    A = alertsOf();
    check(numel(A) == 1 && startsWith(A(1).Message, "Could not scan for datasets.") && contains(A(1).Message, "Project root does not exist") ...
        && contains(A(1).Message, "Try: check the project root on the Data tab.") && contains(A(1).Message, "Details: Log tab") ...
        && contains(string(app2.ScanLabel.Text), "Scan failed"), ...
        'Scan of a root that is not there: "Could not scan for datasets", the reason, what to try and where the details are');
    emptyProj = fullfile(root, 'emptyproj');
    mkdir(emptyProj);
    app2.RootField.Value = emptyProj;
    app2.onConfigChanged("source");
    app2.onScan();
    A = alertsOf();
    check(numel(A) == 1 && A(1).Message == "No processed recordings under " + string(emptyProj) + ". Check the root, or run the pipeline app first." ...
        && contains(app2.ScanLabel.Text, "No processed recordings"), ...
        'Scan of a root with no processed recordings: "No processed recordings under <root>. Check the root, or run the pipeline app first."');
    app2.RootField.Value = fullfile(root, 'nothere');
    app2.onConfigChanged("source");
    changed2 = string(app2.ScanLabel.Text);
    app2.RootField.Value = emptyProj;
    app2.onConfigChanged("source");
    check(contains(changed2, "The source changed") && startsWith(string(app2.ScanLabel.Text), "No processed recordings under " + string(emptyProj)), ...
        'the root changed and back to the one scanned with no processed recordings: the scan line says so again, not "0 dataset(s) found"');
    closeApp(app2);
    % a run that cannot start: no figure enabled (the config error is named, the Export tab's table lists it), then no dataset ticked
    noFigures();
    app.selectTab(app.TabData);
    app.IssuesTable.Data = table();
    app.onRunExport();
    A = alertsOf();
    check(numel(A) == 1 && A(1).Title == "Run" && contains(A(1).Message, "The config has 1 error(s), so nothing was run.") ...
        && contains(A(1).Message, "First: No figure is enabled. (Figures > enabled)") && app.Tabs.SelectedTab == app.TabExport ...
        && height(app.IssuesTable.Data) >= 1 && ~app.Running, ...
        'Run with no figure enabled: an alert naming the first error, the Export tab with its issues table');
    app.selectTab(app.TabFigures);
    cardButtons = findall(app.Fig, 'Type', 'uibutton', 'Tag', 'addFigureCard');
    hintLabels = findall(app.TabFigures, 'Type', 'uilabel', 'Text', 'Right-click the plot to change colors, fonts and labels.');
    starters = findall(app.Fig, 'Type', 'uibutton', 'Text', 'Add Raster + PSTH');
    check(isscalar(cardButtons) && cardButtons.Text == "Add figure" && isempty(starters) && ~isprop(app, 'AddStarterButton') ...
        && app.SavePanelTypeButton.Text == "Save as panel type..." && ~isempty(hintLabels), ...
        'the Figures tab has an Add figure button in its empty preview, no Add Raster + PSTH button, Save as panel type... under the list, and the right-click hint under the preview');
    answerDialog('New panel', @(D) newPanelSetPick(D, "builtin:rasterPsth"));
    cardButtons.ButtonPushedFcn(cardButtons, []);   % the empty preview's button, as a click: a blank figure, then the New panel window
    check(numel(app.Config.Figures) == 1 && app.SelectedFigure == 1 && isequal([app.Config.Figures(1).panels.type], ["raster" "psth"]) ...
        && app.Config.Figures(1).id == "Raster+PSTH units" && rectIs(app.Config.Figures(1).panels(1).rect, [0 0.5 1 0.5]) ...
        && rectIs(app.Config.Figures(1).panels(2).rect, [0 0 1 0.5]) ...
        && contains(app.StatusBar.Text, "Added Raster over PSTH (raster_1, psth_1)"), ...
        'the card''s button adds a figure and opens New panel: the saved figure Raster over PSTH gives a raster flush over a PSTH');
    kIssue = 1;
    figS = app.Config.Figures(1);
    app.onTickDatasets("none");
    app.selectTab(app.TabData);
    app.onRunExport();
    A = alertsOf();
    check(numel(A) == 1 && contains(A(1).Message, "No dataset is ticked to run. On the Data tab, tick Run for at least one dataset.") ...
        && app.Tabs.SelectedTab == app.TabData, 'Run with no dataset ticked: an alert and the Data tab');
    app.selectTab(app.TabExport);
    app.onPlan();
    A = alertsOf();
    check(numel(A) == 1 && app.Tabs.SelectedTab == app.TabData, 'Plan with no dataset ticked: the same alert and the Data tab');
    app.onTickDatasets("shown");
    % the issues table: a double click goes to the setting a row is about
    fileName0 = app.ReportControls.FileName.Value;
    app.ReportControls.FileName.Value = 'a/b';
    app.onConfigChanged("report");
    app.selectTab(app.TabExport);
    I = app.onValidate();
    rReport = find(I.Section == "Report" & I.Field == "FileName", 1);
    check(~isempty(rReport) && contains(app.StatusBar.Text, "double-click a row to go to it"), ...
        'Validate lists the file-name error and says rows can be double-clicked');
    dbl = @(tbl, r) struct('InteractionInformation', struct('Row', r, 'Column', 1), 'Source', tbl);
    app.selectTab(app.TabData);
    app.onIssueActivated(dbl(app.IssuesTable, rReport));
    check(app.Tabs.SelectedTab == app.TabExport && contains(app.StatusBar.Text, "Report FileName"), ...
        'a double click on a Report issue shows the Export tab (its File name box)');
    app.ReportControls.FileName.Value = fileName0;
    app.onConfigChanged("report");
    app.IssuesTable.Data = table("Figures", figS.id + "." + figS.panels(2).id + ".layers(1).source", "error", "x", ...
        'VariableNames', {'Section', 'Field', 'Severity', 'Message'});
    app.selectTab(app.TabData);
    app.onIssueActivated(dbl(app.IssuesTable, 1));
    check(app.Tabs.SelectedTab == app.TabFigures && app.SelectedFigure == kIssue && app.SelectedPanel == 2 && app.SelectedLayer == 1 ...
        && contains(app.StatusBar.Text, figS.id + " > " + figS.panels(2).id + " > layer 1"), ...
        'a double click on a Figures issue selects its figure, panel and layer on the Figures tab');
    app.IssuesTable.Data = table("Source", "Root", "error", "x", 'VariableNames', {'Section', 'Field', 'Severity', 'Message'});
    app.onIssueActivated(dbl(app.IssuesTable, 1));
    check(app.Tabs.SelectedTab == app.TabData, 'a Source issue shows the Data tab');
    % the plan: a "What to do" column; a double click on a row shows its figure and dataset
    app.selectTab(app.TabExport);
    P = app.onPlan();
    T = app.IssuesTable.Data;
    check(ismember("WhatToDo", string(T.Properties.VariableNames)) && height(T) == height(P) && ~ismember("WhatToDo", string(P.Properties.VariableNames)), ...
        'the plan table has a What to do column; the plan returned is the runner''s');
    app.selectTab(app.TabData);
    app.onIssueActivated(dbl(app.IssuesTable, 2));
    check(app.Tabs.SelectedTab == app.TabFigures && app.SelectedFigure == kIssue && app.ActiveIdx == find(app.Runner.Names == string(T.Dataset(2)), 1), ...
        'a double click on a plan row shows its figure on the Figures tab, and its dataset');
    % the remedies
    check(figureSkipRemedy("no LFP extract") == "No LFP signal: switch on LFP in the pipeline's Signals tab and run it." ...
        && figureSkipRemedy("no paired trials") == "No paired trials: approve the pairing on the pipeline's Trials tab." ...
        && contains(figureSkipRemedy("no sorted units"), "Sorting step") && contains(figureSkipRemedy("no detected spikes"), "Spikes step") ...
        && contains(figureSkipRemedy("no line Stim"), "No line Stim") && contains(figureSkipRemedy("no trial parameter Depth"), "No trial parameter Depth") ...
        && contains(figureSkipRemedy("no probe map"), "probe") && contains(figureSkipRemedy("no sort event chosen"), "sort the rows") ...
        && contains(figureSkipRemedy("Chronux is not on the path"), "Chronux") && contains(figureSkipRemedy("fewer than 2 session(s) can draw it (a: no line X)"), "Too few datasets") ...
        && figureSkipRemedy("") == "" && figureSkipRemedy("something unexpected") == "", ...
        'figureSkipRemedy words each skip reason with what to do about it; an unknown one gives nothing');
    % the run: a bar and Cancel in the status bar, not a modal dialog; the results table follows
    check(isequal(app.RunStrip.Host.ColumnWidth, {'1x', 0, 0}), 'before a run the status bar shows no progress bar');
    setappdata(groot, 'stripProbe', []);
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) probeRunStrip(t, app));
    start(tm);
    R = app.onRunExport(Figures=figS.id, SessionFigures=string.empty(1, 0), Export=false, Report=false);
    stop(tm); delete(tm);
    pr = getappdata(groot, 'stripProbe');
    rmappdata(groot, 'stripProbe');
    check(isstruct(pr) && pr.cols{2} > 0 && pr.cols{3} > 0 && pr.cancel == "on" ...
        && isequal(app.RunStrip.Host.ColumnWidth, {'1x', 0, 0}) && ~app.Running, ...
        'while a run goes the status bar shows a progress bar and Cancel, over any tab; both go when it is done');
    check(istable(R) && height(R) == height(app.ResultsTable.Data) && height(R) >= 1 && contains(app.RunLabel.Text, "Results:"), ...
        'the results table is filled with the run''s rows');
    % menus and labels
    helpItems = string({app.HelpMenu.Children.Text});
    check(ismember("Keyboard shortcuts and right-click menus", helpItems) && ~ismember("Figures tab keys", helpItems), ...
        'the Help menu has Keyboard shortcuts and right-click menus');
    w = app.onFigureKeys();
    keyTable = findall(w, 'Type', 'uitable');
    keyRows = string(keyTable.Data.Key);
    check(w.Name == "Keyboard shortcuts and right-click menus" && any(startsWith(keyRows, "Right-click the preview")) ...
        && any(startsWith(keyRows, "Right-click the datasets table")), 'the window lists the keys and the right-click menus');
    delete(w);
    panelTitles = string(get(findall(app.TabExport, 'Type', 'uipanel'), {'Title'}));
    labelTexts = string(get(findall(app.TabExport, 'Type', 'uilabel'), {'Text'}));
    check(all(ismember(["Figure files" "Report"], panelTitles)) && ~any(contains(panelTitles, "config:")) ...
        && ismember("Resolution (dpi, PNG):", labelTexts), ...
        'the Export tab''s sections are Figure files and Report, with the PNG resolution named in words');
    check(ismember("Spike band", string(app.DatasetsTable.ColumnName)) && ~ismember("SPIKE", string(app.DatasetsTable.ColumnName)), ...
        'the Data tab''s SPIKE column reads Spike band');
    check(contains(app.AlignControls.WindowHint.Text, "negative = before") && contains(app.AlignControls.Pre.Tooltip, "Negative is before"), ...
        'the epoch window says that a negative Pre is before the event');
    noFigures();
    app.onTickDatasets("shown");
    app.selectDataset(kF1);   % the plan row's double click made the second dataset active: the sections after start on the first
    app.selectTab(app.TabData);
end

if S.sec("1e", "Data tab: Variables (a column, the dialog on a cell and on the selected rows, the loaded source, the manifest viewer)")
    r = app.Runner;
    mf = arrayfun(@(o) string(o.ManifestFile), r.Outputs);
    txt0 = arrayfun(@(f) string(fileread(f)), mf);   % the fixture's manifests, put back at the end
    T = app.DatasetsTable.Data;
    vCol = find(string(T.Properties.VariableNames) == "Vars");
    check(isscalar(vCol) && app.DatasetsTable.ColumnName{vCol} == "Variables" && numel(app.DatasetsTable.ColumnName) == width(T) ...
        && vCol == find(string(T.Properties.VariableNames) == "Tags") + 1 && all(T.Vars == ""), ...
        'the datasets table has a read-only Variables column after Tags, empty before any variable');
    menu = app.DatasetsTable.ContextMenu.Children;
    check(all(ismember(["Variables..." "View manifest..."], string({menu.Text}))), ...
        'the right-click menu edits variables and opens the manifest viewer');
    k = 1;
    app.selectDataset(k);   % its source loaded
    click = @(row, col) app.DatasetsTable.ClickedFcn(app.DatasetsTable, ...
        struct('InteractionInformation', struct('Row', row, 'Column', col)));
    click(find(app.DatasetsTable.Data.Idx == k), vCol);
    dlg = app.VariableDialog;
    check(isa(dlg, 'VariableDialog') && size(dlg.Cells, 1) == 1 && string(dlg.Ctl.Grid.Data{1, 1}) == r.Names(k), ...
        'a click on a Variables cell opens the dialog on that dataset');
    dlg.newVariable("Probe Depth");
    dlg.setUnits("µm");
    dlg.setValue(1, "probeDepth", "1200");
    dlg.ok();
    src = r.Sources(char(r.Keys(k)));
    check(isequal(src.variables, struct('probeDepth', 1200)) && src.variableInfo.Units == "µm" ...
        && app.DatasetsTable.Data.Vars(app.DatasetsTable.Data.Idx == k) == "probeDepth = 1200 µm" ...
        && isequal(DatasetVariables.values(outputVariables(r.Outputs(k))), struct('probeDepth', 1200)) ...
        && contains(app.StatusBar.Text, "probeDepth created") && isempty(app.VariableDialog), ...
        'OK: the manifest, the loaded source and the table hold the variable; the status bar says so');
    app.DatasetsTable.Selection = [1 4; 2 4];
    dlg = app.onEditVariables();
    check(size(dlg.Cells, 1) == 2, 'two rows selected: a grid of both');
    dlg.select(1);
    dlg.fillColumn("1500");
    dlg.ok();
    check(all(arrayfun(@(o) DatasetVariables.values(outputVariables(o)).probeDepth, r.Outputs) == 1500), ...
        'Fill column: the same value on both, written to both manifests');
    v = app.onViewManifest(k);
    check(isa(v, 'ManifestViewerApp') && height(v.VariablesTable.Data) == 1 && v.VariablesTable.Data.Value == "1500" ...
        && height(v.VariableHistoryTable.Data) == 2, 'View manifest: the variable''s latest value and when it changed');
    delete(v);
    writeManifestVariables(mf(k), Name="cohort", Value="A");   % recorded by another window since the source was loaded
    dlg = app.onEditVariables(k);
    namesV1e = [dlg.Defs.name];
    dlg.setValue(1, "probeDepth", "1600");
    dlg.ok();
    nowV1e = DatasetVariables.values(outputVariables(r.Outputs(k)));
    src = r.Sources(char(r.Keys(k)));
    check(isequal(namesV1e, "probeDepth") && isequal(nowV1e, struct('probeDepth', 1600, 'cohort', "A")) && isequal(src.variables, nowV1e), ...
        'OK keeps a variable recorded elsewhere since the dataset was loaded, and the loaded source takes it');
    for j = 1:numel(mf)
        writeJsonFile(mf(j), txt0(j), Text=true);
        r.Outputs(j).clearCache();
    end
    S2 = r.Sources;
    for key = string(keys(S2))
        s = S2(char(key));
        s.variables = struct(); s.variableInfo = DatasetVariables.info(struct());
        S2(char(key)) = s;
    end
    app.refreshDatasetsTable();
    check(all(app.DatasetsTable.Data.Vars == ""), 'the fixture''s manifests put back');
end

if S.sec("1f", "Data tab: Downsample... (the Signals row, the dialog on the config's rates, OK into Source.Downsample and the runner, Cancel, Rates on file, a config opened with a rate)")
    app.selectTab(app.TabData);
    app.selectDataset(1);
    src = app.Runner.source(1);
    none = cell2struct(cell(numel(DatasetOutputs.SignalTypes), 1), cellstr(DatasetOutputs.SignalTypes), 1);   % every signal (LFP ... CSD) at its rate on file
    amber = [1 0.8 0.3];
    b = app.DownsampleButton;
    cfg0 = app.Config;
    cfg0.Source.Downsample = none;
    app.applyConfig(cfg0);   % whatever an earlier section left: no rate
    check(string(b.Text) == "Downsample..." && app.DownsampleLabel.Text == "every signal at its rate on file" ...
        && contains(string(b.Tooltip), "every signal keeps its rate on file") && contains(string(b.Tooltip), "Source.Downsample") ...
        && ~isequal(b.BackgroundColor, amber) ...
        && contains(app.MemoryLabel.Text, sprintf("at %g Hz", src.signalFs.LFP)) && ~contains(app.MemoryLabel.Text, "figures read"), ...
        'the Data tab''s Signals row: Downsample..., every signal at its rate on file; the active dataset names each extract''s rate');
    b.ButtonPushedFcn(b, []);
    dlg = app.DownsampleWindow;
    kL = find(dlg.Signals == "LFP");
    check(isa(dlg, 'DownsampleDialog') && app.onDownsample() == dlg && string(dlg.Ctl.FileRate(kL).Text) == src.signalFs.LFP + " Hz" ...
        && contains(string(dlg.Ctl.Intro.Text), "before the figures read it") && contains(string(dlg.Ctl.Rate(kL).Tooltip), "Source.Downsample.LFP") ...
        && contains(string(dlg.Ctl.Source.Text), src.name) && ~any(contains(string({dlg.Ctl.Name.Text}), "not ticked")), ...
        'the button opens the dialog on the config''s rates, with the active dataset''s rates on file, in the figures'' words; the same one while open');
    dlg.setRate("LFP", 200);
    dlg.setRate("AUX", "100 Hz");
    dlg.ok();
    want = none; want.LFP = 200; want.AUX = 100;
    check(~isvalid(dlg.Fig) && isempty(app.DownsampleWindow) && isequal(app.Config.Source.Downsample, want) ...
        && isequal(app.Runner.Config.Source.Downsample, want) && isequal(app.gatherConfig().Source.Downsample, want) ...
        && isequal(b.BackgroundColor, amber) && contains(app.DownsampleLabel.Text, "LFP 200 Hz, AUX 100 Hz") ...
        && contains(string(b.Tooltip), "LFP 200 Hz, AUX 100 Hz") && contains(app.StatusBar.Text, "LFP 200 Hz, AUX 100 Hz") ...
        && contains(app.MemoryLabel.Text, "figures read 200 Hz") && ~contains(app.ScanLabel.Text, "source changed") ...
        && ~isequal(app.Config.toStruct(), app.SavedConfigStruct), ...
        ['OK: the rates into the config (unsaved), its gather and the runner; the button amber with them, the Signals row, the ' ...
        'status bar and the active dataset say them; no scan asked for']);
    dlg = app.onDownsample();
    dlg.setRate("LFP", "");
    dlg.cancel();
    check(isequal(app.Config.Source.Downsample, want) && isempty(app.DownsampleWindow), 'Cancel changes nothing');
    dlg = app.onDownsample();
    dlg.clearRates();
    dlg.ok();
    check(isequal(app.Config.Source.Downsample, none) && app.DownsampleLabel.Text == "every signal at its rate on file" ...
        && ~isequal(b.BackgroundColor, amber) && ~contains(app.MemoryLabel.Text, "figures read"), ...
        'Rates on file: every signal back to its rate on file, the button and the active dataset''s line as before');
    c2 = app.Config;
    c2.Source.Downsample.MUA = 500;
    app.applyConfig(c2);
    check(contains(app.DownsampleLabel.Text, "MUA 500 Hz") && isequal(b.BackgroundColor, amber) ...
        && isequal(app.gatherConfig().Source.Downsample.MUA, 500) && ~contains(app.ScanLabel.Text, "source changed"), ...
        'a config holding a rate shows it in the Signals row and keeps it through a gather; no scan asked for');
    % a rate of more digits than the notes show is not rounded by OK
    want = none; want.LFP = 195.3125; want.SPIKE = 97.65625;
    c2.Source.Downsample = want;
    app.applyConfig(c2);
    dlg = app.onDownsample();
    fullText = string(dlg.Ctl.Rate(kL).Value) == "195.3125" && string(dlg.Ctl.Rate(dlg.Signals == "SPIKE").Value) == "97.65625";
    dlg.ok();
    kept = isequal(app.Config.Source.Downsample, want);
    dlg = app.onDownsample();
    dlg.setRate("AUX", 100);
    dlg.ok();
    want.AUX = 100;
    check(fullText && kept && isequal(app.Config.Source.Downsample, want), ...
        'the rate fields show every digit: OK with nothing typed changes no rate, and a rate changed leaves the others exact');
    app.applyConfig(cfg0);
end

if S.sec("1i", "Data tab and File menu: the files each dataset has are read once per scan; Open recent keeps a config that is not found; the window fits the monitor that holds it; a toolbox is installed and licensed")
    % the datasets table reads which files exist at a scan, not at every star: a file that goes away is noticed at the next Scan
    app.selectTab(app.TabData);
    kO1i = kF2;
    if app.ActiveIdx == kF2; kO1i = kF1; end
    rowOf1i = @() find(app.DatasetsTable.Data.Idx == kO1i, 1);
    fO1i = reshape(string(app.Runner.Outputs(kO1i).signalFile("LFP")), 1, []);
    app.refreshDatasetsTable();
    has1i = ~isempty(fO1i) && app.DatasetsTable.Data.LFP(rowOf1i()) == "✓";
    tmp1i = fO1i + ".moved";
    movedAway1i = false;
    if has1i
        try
            for q = 1:numel(fO1i); movefile(fO1i(q), tmp1i(q)); end
            movedAway1i = true;
        catch
        end
    end
    restore1i = onCleanup(@() arrayfun(@(q) restoreFile1i(tmp1i(q), fO1i(q)), 1:numel(fO1i))); %#ok<NASGU> the extract back, whatever happens
    T1i = app.DatasetsTable.Data;
    T1i.Star(rowOf1i()) = true;
    app.DatasetsTable.Data = T1i;
    app.onDatasetsTableEdited([]);   % a star: the table is filled again
    keptMark1i = app.DatasetsTable.Data.LFP(rowOf1i()) == "✓";
    T1i = app.DatasetsTable.Data;
    T1i.Star(rowOf1i()) = false;
    app.DatasetsTable.Data = T1i;
    app.onDatasetsTableEdited([]);
    app.onScan();
    goneMark1i = app.DatasetsTable.Data.LFP(find(app.DatasetsTable.Data.Idx == kO1i, 1)) == "";
    for q = 1:numel(fO1i); if isfile(tmp1i(q)); movefile(tmp1i(q), fO1i(q)); end; end
    app.onScan();
    backMark1i = app.DatasetsTable.Data.LFP(find(app.DatasetsTable.Data.Idx == kO1i, 1)) == "✓";
    app.onTickDatasets("shown");
    app.selectDataset(kF1);
    app.selectTab(app.TabData);
    check(has1i && movedAway1i && keptMark1i && goneMark1i && backMark1i, ...
        sprintf(['the datasets table reads which files exist once per scan: an extract moved away still shows after a star (%d), ' ...
        'is gone at the next Scan (%d) and back at the one after (%d); moved (%d)'], keptMark1i, goneMark1i, backMark1i, movedAway1i));

    % File > Open recent: a config that is not found stays in the list, gray, instead of being dropped for good
    recent1i = app.RecentConfigs;
    gone1i = string(fullfile(root, 'unmounted_share', 'analysis.json'));
    app.RecentConfigs = [gone1i recent1i];
    app.refreshRecentMenu();
    items1i = app.RecentMenu.Children;
    at1i = find(string({items1i.Text}) == gone1i + " (not found)");
    check(isscalar(at1i) && string(items1i(at1i).Enable) == "off" && any(app.RecentConfigs == gone1i) && numel(app.RecentConfigs) == numel(recent1i) + 1, ...
        'Open recent keeps a config that is not found, listed as "(not found)" and not pickable, and in the list for the next time');
    app.RecentConfigs = recent1i;
    app.refreshRecentMenu();

    % fitToScreen: the monitor that holds most of the window, else the primary one
    mon1i = [1 1 1920 1080; 1921 1 1280 1024];   % the primary, and a second one at its right
    on1 = fitToScreen([100 100 800 600], Monitors=mon1i, Primary=mon1i(1, :));
    on2 = fitToScreen([2100 200 800 600], Monitors=mon1i, Primary=mon1i(1, :));
    big2 = fitToScreen([1921 1 3000 3000], Monitors=mon1i, Primary=mon1i(1, :));
    away = fitToScreen([5000 200 800 600], Monitors=mon1i, Primary=mon1i(1, :));
    check(isequal(on1, [100 100 800 600]) && isequal(on2, [2100 200 800 600]) && isequal(big2, [1930 50 1260 894]) && isequal(away, [1110 200 800 600]), ...
        sprintf(['a window fits the monitor that holds it (on the second monitor it stays there, a larger one is cut to that monitor), ' ...
        'and one on no monitor goes to the primary (%s | %s | %s | %s)'], mat2str(on1), mat2str(on2), mat2str(big2), mat2str(away)));

    % toolboxAvailable: installed (ver) and licensed (license), not a license alone
    check(~toolboxAvailable("noSuchToolbox", "Image_Toolbox") && ~toolboxAvailable("images", "No_Such_Feature") ...
        && toolboxAvailable("images", "Image_Toolbox") == (~isempty(ver('images')) && license('test', 'Image_Toolbox')), ...
        'a toolbox is available when it is installed and licensed: a license for a toolbox that is not installed is not enough');
end

if S.sec("1g", "Data tab: Filter... (the Filters row, the dialog on the config's filters at the active dataset's rates, a cutoff past Nyquist refused, OK into Source.SignalFilter and the runner, Cancel, a config opened with a filter)")
    app.selectTab(app.TabData);
    app.selectDataset(1);
    src = app.Runner.source(1);
    off = struct();
    for sg = DatasetOutputs.SignalTypes; off.(sg) = SignalFilter.defaults(); end
    amber = [1 0.8 0.3];
    b = app.SignalFilterButton;
    cfg0 = app.Config;
    cfg0.Source.SignalFilter = off;
    app.applyConfig(cfg0);   % whatever an earlier section left: no filter
    check(string(b.Text) == "Filter..." && app.SignalFilterLabel.Text == "no signal filtered" ...
        && contains(string(b.Tooltip), "Now no signal is filtered") && contains(string(b.Tooltip), "Source.SignalFilter") ...
        && ~isequal(b.BackgroundColor, amber), ...
        'the Data tab''s Filters row: Filter..., no signal filtered');
    b.ButtonPushedFcn(b, []);
    dlg = app.SignalFilterWindow;
    check(isa(dlg, 'FilterDialog') && app.onSignalFilter() == dlg && isequal(dlg.Signals, DatasetOutputs.SignalTypes) ...
        && dlg.Signal == "LFP" && dlg.Picked == "none" && dlg.PreviewRate == src.signalFs.LFP ...
        && contains(string(dlg.Ctl.RateNote.Text), src.name) && contains(string(dlg.Ctl.OK.Tooltip), "Source.SignalFilter"), ...
        ['the button opens the dialog on the config''s filters, a signal each, the LFP''s drawn at the active dataset''s ' ...
        'rate; the same one while open']);
    dlg.pick("custom");
    dlg.setType("lowpass");
    dlg.setCutoff([], src.signalFs.LFP);   % at the LFP's own rate: past its Nyquist frequency
    dlg.ok();
    refused = dlg.isOpen() && contains(dlg.ErrorText, "LFP: ") && contains(dlg.ErrorText, "Nyquist");
    dlg.pick("notch60");
    dlg.setSignal("AUX");
    dlg.pick("custom");
    dlg.setType("lowpass");
    dlg.setCutoff([], 20);
    dlg.ok();
    want = off;
    want.LFP = SignalFilter.preset("notch60");
    w = SignalFilter.defaults();
    w.enabled = true;
    w.type = "lowpass";
    w.cutoff = 20;
    want.AUX = w;
    check(refused && ~isvalid(dlg.Fig) && isempty(app.SignalFilterWindow) && isequal(app.Config.Source.SignalFilter, want) ...
        && isequal(app.Runner.Config.Source.SignalFilter, want) && isequal(app.gatherConfig().Source.SignalFilter, want) ...
        && isequal(b.BackgroundColor, amber) && contains(app.SignalFilterLabel.Text, "LFP 60 Hz line noise") ...
        && contains(app.SignalFilterLabel.Text, "AUX low-pass 20 Hz") && contains(string(b.Tooltip), "AUX: low-pass 20 Hz") ...
        && contains(app.StatusBar.Text, "Filters: the figures read") && ~contains(app.ScanLabel.Text, "source changed") ...
        && ~isequal(app.Config.toStruct(), app.SavedConfigStruct), ...
        ['OK (after a low-pass at the LFP''s own rate was refused): the filters into the config (unsaved), its gather and the ' ...
        'runner; the button amber, the Filters row, its tooltip and the status bar say them; no scan asked for']);
    dlg = app.onSignalFilter();
    dlg.pick("none");
    dlg.cancel();
    check(isequal(app.Config.Source.SignalFilter, want) && isempty(app.SignalFilterWindow), 'Cancel changes nothing');
    c2 = app.Config;
    c2.Source.SignalFilter = off;
    c2.Source.SignalFilter.MUA = SignalFilter.preset("highGamma");
    app.applyConfig(c2);
    check(contains(app.SignalFilterLabel.Text, "MUA High gamma 60-150 Hz") && isequal(b.BackgroundColor, amber) ...
        && isequal(app.gatherConfig().Source.SignalFilter.MUA, SignalFilter.preset("highGamma")) ...
        && ~contains(app.ScanLabel.Text, "source changed"), ...
        'a config holding a filter shows it in the Filters row and keeps it through a gather; no scan asked for');
    app.applyConfig(cfg0);
end

if S.sec("1h", "a run's datasets and config: a source changed since the scan stops Run, Plan, Generate and Test report; an edit while a run goes; warnings at Run; a config's ticks (both modes), keys not found, a project's keys in folders mode, keys kept without a scan")
    wasCapture1h = AppDialog.capture(true);
    captureBack1h = onCleanup(@() AppDialog.capture(wasCapture1h)); %#ok<NASGU> the tests read the alerts, none is shown
    filterBy(app, '(any)', '(any)', 'any');
    app.onTickDatasets("shown");   % every dataset ticked
    c0 = app.Config;   % put back at the end, with its saved state, the recent list and the last config file
    saved0 = app.SavedConfigStruct;
    recent0 = app.RecentConfigs;
    hadLast = AppPrefs.ispref(g, 'LastConfigFile');
    last0 = "";
    if hadLast; last0 = AppPrefs.getpref(g, 'LastConfigFile'); end
    root0 = string(app.RootField.Value);
    app.selectTab(app.TabFigures);
    app.onAddFigure("psth");
    kH = app.SelectedFigure;
    idH = app.Config.Figures(kH).id;
    out1h = fullfile(root, 'out1h');
    app.ExportControls.Folder.Value = fullfile(out1h, '{Name}');
    app.onConfigChanged("export");
    % the source changed since the scan (another project root): nothing runs on the old datasets
    other = fullfile(root, 'otherproj');
    mkdir(other);
    app.RootField.Value = other;
    app.onConfigChanged("source");
    changedLine = string(app.ScanLabel.Text);
    AppDialog.captured(Clear=true);
    Rr = app.onRunExport(Figures=idH, SessionFigures=string.empty(1, 0), Export=false, Report=false);
    Ar = AppDialog.captured(Clear=true);
    Tp = app.onPlan();
    Ap = AppDialog.captured(Clear=true);
    app.selectTab(app.TabFigures);
    app.onFigureSelected(kH);
    Rg = app.onGenerateFigure();
    Ag = AppDialog.captured(Clear=true);
    if isnumeric(app.FigureObservationDropDown.ItemsData) && ismember(1, app.FigureObservationDropDown.ItemsData)
        app.FigureObservationDropDown.Value = 1;   % the first unit
        app.onFigureObservationChanged();
    end
    [Rt, ft] = app.onTestReport(Open=false);
    At = AppDialog.captured(Clear=true);
    refused = @(A, title) numel(A) == 1 && A(1).Title == title && contains(A(1).Message, "changed since the last scan") ...
        && contains(A(1).Message, "Press Scan");
    check(contains(changedLine, "The source changed") && height(Rr) == 0 && refused(Ar, "Run") && height(Tp) == 0 && refused(Ap, "Plan") ...
        && height(Rg) == 0 && refused(Ag, "Generate") && height(Rt) == 0 && ft == "" && refused(At, "Test report") ...
        && ~app.Running && app.Tabs.SelectedTab == app.TabData && ~isfolder(out1h), ...
        'the project root changed since the scan: Run, Plan, Generate and Test report draw nothing, an alert says to press Scan first, on the Data tab');
    app.RootField.Value = root0;
    app.onConfigChanged("source");
    backLine = string(app.ScanLabel.Text);
    T1h = app.DatasetsTable.Data;
    T1h.Run = T1h.Idx == kF1;
    app.DatasetsTable.Data = T1h;
    app.onDatasetsTableEdited([]);   % a tick: the config's selection, no source change
    app.applyConfig(app.gatherConfig());   % as Undo applies one: its selection the ticks
    tickLine = string(app.ScanLabel.Text);
    app.onTickDatasets("shown");
    AppDialog.captured(Clear=true);
    Tp2 = app.onPlan();
    check(~contains(backLine, "source changed") && ~contains(tickLine, "source changed") && height(Tp2) >= 2 ...
        && isempty(AppDialog.captured(Clear=true)), ...
        'the root back to the one scanned: the scan line says what the scan found again; a tick and a config applied with it are no source change; Plan plans');
    % an edit made while the run goes is the next run's: the run keeps the config it started with
    outEd = fullfile(root, 'out1h_edited');
    setappdata(groot, 'editProbe', "");
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) editDuringRun(t, app, fullfile(outEd, '{Name}')));
    start(tm);
    Re = app.onRunExport(Figures=idH, SessionFigures=string.empty(1, 0), Export=true, Report=false);
    stop(tm); delete(tm);
    edProbe = string(getappdata(groot, 'editProbe'));
    rmappdata(groot, 'editProbe');
    namesH = app.Runner.Names(app.tickedDatasetIndices());
    pagesH = arrayfun(@(n) ~isempty(dir(fullfile(out1h, n, '*.png'))), namesH);
    stEd = ""; msgEd = "";   % (a refused Run returns a table with no columns)
    if istable(Re) && all(ismember({'Status', 'Message'}, Re.Properties.VariableNames))
        stEd = strjoin(string(Re.Status), ","); msgEd = strjoin(string(Re.Message), " | ");
    end
    whyEd = sprintf('probe "%s"; %d row(s) %s; messages "%s"; pages in the start folder %s; new folder made %d; open folder "%s"; config folder "%s"; alerts %d', ...
        edProbe, height(Re), stEd, msgEd, mat2str(pagesH), isfolder(outEd), app.LastExportFolder, app.Config.Export.Folder, ...
        numel(AppDialog.captured()));
    check(edProbe == string(fullfile(outEd, '{Name}')) && height(Re) == 2 && all(Re.Status == "done") ...
        && all(pagesH) && ~isfolder(outEd) ...
        && startsWith(app.LastExportFolder, string(out1h)) && app.Config.Export.Folder == string(fullfile(outEd, '{Name}')), ...
        ['an Export folder typed while the run goes reaches the runner but not that run: both datasets'' pages in the folder it ' ...
        'started with (and Open figure folder), none in the new one; the edit stays for the next run (' whyEd ')']);
    % the config's warnings (pages with the same file names: the first dataset's written, the others' not) are said at Run, and the run goes on
    app.ExportControls.Folder.Value = fullfile(root, 'out1h_flat');   % no {Name} and no {OutputFolder} ...
    app.ExportControls.FilenamePattern.Value = '{Plot}';              % ... nor here: the datasets' files would have the same names
    app.onConfigChanged("export");
    AppDialog.captured(Clear=true);
    Rw = app.onRunExport(Figures=idH, SessionFigures=string.empty(1, 0), Datasets=kF1, Export=true, Report=false);
    Aw = AppDialog.captured(Clear=true);
    logW = strjoin(string(app.LogArea.Value), newline);
    check(numel(Aw) == 1 && Aw(1).Title == "Run" && contains(Aw(1).Message, "leaves the others' unwritten") && contains(Aw(1).Message, "the run goes on") ...
        && height(Rw) == 1 && Rw.Status == "done" && any(contains(app.IssuesTable.Data.Message, "pages get the same file names")) ...
        && contains(logW, "Run: warning: ") && contains(string(app.StatusBar.Text), "warning(s)"), ...
        'a config whose datasets'' pages would get the same file names: Run says the first dataset''s are written and the others'' not (an alert, the issues table, the Log, the status bar) and runs');
    % a run that stops (its report folder is under a file) leaves Open report and Open figure folder off, not on the
    % earlier run's files
    reportFolder1h = app.ReportControls.Folder.Value;
    app.LastReportFiles = string(fullfile(root, 'earlier_report.html'));
    app.LastExportFolder = string(root);
    set([app.OpenReportButton app.OpenFolderButton], 'Enable', 'on');
    set([app.ToolbarReportTool app.ToolbarFolderTool], 'Enable', 'on');
    blocker1h = fullfile(root, 'report_blocker');
    writelines("a file, not a folder", blocker1h);
    app.ReportControls.Folder.Value = fullfile(blocker1h, 'sub');
    app.onConfigChanged("export");
    AppDialog.captured(Clear=true);
    app.onRunExport(Figures=idH, SessionFigures=string.empty(1, 0), Datasets=kF1, Export=false, Report=true);
    As1h = AppDialog.captured(Clear=true);
    check(any(contains(string({As1h.Message}), "finish the run")) && startsWith(app.RunLabel.Text, "Results of the run that stopped") ...
        && isempty(app.LastReportFiles) && app.LastExportFolder == "" && app.OpenReportButton.Enable == "off" ...
        && app.OpenFolderButton.Enable == "off" && app.ToolbarReportTool.Enable == "off" && app.ToolbarFolderTool.Enable == "off", ...
        'a run that stops without a report: Open report and Open figure folder (and the toolbar''s) are off, not on an earlier run''s files');
    app.ReportControls.Folder.Value = reportFolder1h;
    app.onConfigChanged("export");
    % a config opened while its root is not there keeps its own selection, not the ticks of the config shown before
    T1h = app.DatasetsTable.Data;
    T1h.Run = T1h.Idx == kF1;
    app.DatasetsTable.Data = T1h;
    app.onDatasetsTableEdited([]);   % only the first dataset ticked
    cB = app.gatherConfig();
    cB.Source.Root = string(fullfile(root, 'unreachable_root'));   % not there: not scanned when opened
    cB.Source.Selection = "list";
    cB.Source.Datasets = app.Runner.Keys(kF2);
    fileB = fullfile(root, 'unreachable.json');
    cB.save(fileB);
    app.openConfigFile(fileB);
    statusB = string(app.StatusBar.Text);
    SB = app.gatherConfig().Source;
    check(contains(statusB, "was not scanned") && SB.Selection == "list" && isequal(SB.Datasets, app.Runner.Keys(kF2)) ...
        && contains(string(app.ScanLabel.Text), "The source changed"), ...
        'a config opened while its root is not there keeps its own selection at the next gather (not the last config''s ticks); the scan line asks for a scan');
    % its keys tick the datasets as the runner finds them; a key not found is said
    key1 = app.Runner.Keys(kF1);
    k1typed = key1;
    if ispc; k1typed = upper(key1); end   % Windows paths ignore case, as EphysProject.findByKey does
    cC = cB;
    cC.Source.Root = root0;
    cC.Source.Datasets = [k1typed "nosuch/dataset"];
    fileC = fullfile(root, 'keys_not_found.json');
    cC.save(fileC);
    app.openConfigFile(fileC);
    statusC = string(app.StatusBar.Text);
    logC = strjoin(string(app.LogArea.Value), newline);
    check(isequal(app.Ticked, app.Runner.Keys == key1) && contains(statusC, "1 dataset(s) ticked in the config were not found") ...
        && contains(statusC, "nosuch/dataset") && contains(logC, "nosuch/dataset"), ...
        'a config''s dataset keys tick the datasets the runner finds by them (case ignored on Windows); a key not found is said on the status bar and in the Log');
    % folders mode: the ticks are the config's selection, kept by a saved config, its scan and the scripts
    app.openFolders(F.folders);
    allOn = all(app.Ticked) && app.Config.Source.Mode == "folders" && isequal(app.Runner.Keys, F.folders);
    Tf = app.DatasetsTable.Data;
    Tf.Run = Tf.Idx == 1;
    app.DatasetsTable.Data = Tf;
    app.onDatasetsTableEdited([]);
    SF = app.Config.Source;
    cF = app.gatherConfig();
    rF = EphysAnalysisRunner(cF, LogFcn=[]);   % what the compact script runs on the saved config
    txtF = EphysAnalysisScript.standalone(cF);
    fileD = fullfile(root, 'folders_ticks.json');
    cF.save(fileD);
    app.openConfigFile(fileD);
    check(allOn && SF.Selection == "list" && isequal(SF.Datasets, F.folders(1)) && isequal(rF.Keys, F.folders(1)) ...
        && contains(txtF, "folders = " + EphysPipelineScript.literal(F.folders(1)) + ";") ...
        && isequal(app.Ticked, [true false]) && isequal(app.Runner.Keys, F.folders), ...
        ['folders mode: a Run tick goes into the config''s selection; the runner (the compact script), the standalone script ' ...
        'and the config reopened and scanned run that folder alone']);
    % a folders-mode config saved before folders mode had ticks of its own: its "list" is a project's keys, carried over
    % from project mode, which name no folder: opened and scanned, every folder is ticked, as such a config ran
    cL = cF;
    cL.Source.Selection = "list";
    cL.Source.Datasets = reshape(string(F.keys), 1, []);
    fileL = fullfile(root, 'folders_legacy.json');
    cL.save(fileL);
    app.openConfigFile(fileL);
    statusL = string(app.StatusBar.Text);
    logL = strjoin(string(app.LogArea.Value), newline);
    SL = app.gatherConfig().Source;
    check(all(app.Ticked) && isequal(app.Runner.Keys, F.folders) && SL.Selection == "all" && contains(statusL, "Every folder is ticked") ...
        && contains(logL, "which name no output folder") && contains(logL, F.keys(1)), ...
        ['a folders-mode config whose selection is a project''s keys (saved before folders mode had ticks) ticks every folder ' ...
        'when it is opened and scanned, as such a config ran; the status bar and the Log say so, and the next gather saves "all"']);
    % a config opened while one of its folders is not there is not scanned: the datasets listed, the last scan of its
    % folders, are ticked by its selection; a folder it ticks that the listing lacks is said, and stays in its selection
    [~, leafG] = fileparts(F.folders(2));
    copyG = string(fullfile(root, 'folders_copy', leafG));   % a copy of the second dataset's folder, under its own name
    mkdir(fileparts(copyG));
    copyfile(F.folders(2), copyG);
    cG = cF;
    cG.Source.Folders = [F.folders(1) copyG];
    cG.Source.Selection = "all";
    cG.Source.Datasets = string.empty(1, 0);
    fileG = fullfile(root, 'folders_copy.json');
    cG.save(fileG);
    app.openConfigFile(fileG);   % scanned: the first folder and the copy
    app.selectDataset(1);        % the copy is not the dataset open: it goes next
    scannedG = isequal(app.Runner.Keys, [F.folders(1) copyG]);
    rmdir(fileparts(copyG), 's');
    cH = cG;
    cH.Source.Selection = "list";
    cH.Source.Datasets = [copyG F.folders(2)];   % the copy, and a folder the listing lacks
    fileH = fullfile(root, 'folders_copy_ticks.json');
    cH.save(fileH);
    app.openConfigFile(fileH);   % one of its folders is not there: not scanned
    statusH = string(app.StatusBar.Text);
    logH = strjoin(string(app.LogArea.Value), newline);
    SH = app.gatherConfig().Source;
    check(scannedG && ~isfolder(copyG) && isequal(app.Ticked, [false true]) && SH.Selection == "list" ...
        && isequal(SH.Datasets, [copyG F.folders(2)]) && contains(statusH, "1 dataset(s) ticked in the config are not among the datasets listed") ...
        && contains(statusH, F.folders(2)) && contains(logH, "stay in the config's selection"), ...
        ['a config opened without a scan of its own, the datasets listed the last scan of its folders: its selection ticks ' ...
        'them; a folder it ticks that the listing lacks is said (the status bar, the Log) and stays in its selection, so a Save keeps it']);
    % ... and while it does, Run and Plan stop with an alert to press Scan: a run would leave that dataset out while its
    % record names it; another config opened forgets those keys
    AppDialog.captured(Clear=true);
    Ru1h = app.onRunExport(Export=false, Report=false);
    Au1h = AppDialog.captured(Clear=true);
    Tu1h = app.onPlan();
    Apu1h = AppDialog.captured(Clear=true);
    app.openConfigFile(fileB);   % another config, its root not there: not scanned
    check(height(Ru1h) == 0 && numel(Au1h) == 1 && Au1h(1).Title == "Run" && contains(Au1h(1).Message, "the last scan did not list") ...
        && contains(Au1h(1).Message, "not among its output folders") && contains(Au1h(1).Message, "takes them out of the selection") ...
        && height(Tu1h) == 0 && numel(Apu1h) == 1 && Apu1h(1).Title == "Plan" && ~app.Running && isempty(app.TickedNotListed), ...
        ['while the config names a folder the listing lacks, Run and Plan stop with an alert that says what a Scan does in ' ...
        'folders mode (takes it out of the selection; a run would leave it out while its record names it); another config ' ...
        'opened forgets those keys']);
    % put back: the config, its saved state, the recent list and the last config file; the project scanned, every dataset ticked
    app.applyConfig(c0, MarkSaved=true);
    app.SavedConfigStruct = saved0;
    app.updateTitle();
    app.RecentConfigs = recent0;
    app.refreshRecentMenu();
    app.savePreferences();
    if hadLast
        AppPrefs.setpref(g, 'LastConfigFile', last0);
    elseif AppPrefs.ispref(g, 'LastConfigFile')
        AppPrefs.rmpref(g, 'LastConfigFile');
    end
    app.onScan();
    app.onTickDatasets("shown");
    app.selectDataset(kF1);
    app.selectTab(app.TabData);
end

if S.sec("2", "Alignment: group by Depth")
    app.selectTab(app.TabAlign);
    app.AlignControls.Line.Value = 'Stim';
    app.AlignControls.Group1.Value = 'Depth';
    app.onConfigChanged("defaults");
    [trials, ~] = readEpsychSession(F.truth(1).behaviorFile);
    nG = numel(unique(trials.Depth));
    counts = findall(app.AlignAxes, 'Tag', 'epochCount');
    check(app.Config.Defaults.Selection.groupBy == "Depth" && startsWith(app.AlignSummaryLabel.Text, "12 epochs from 12 of 12 trials") ...
        && ~contains(app.AlignSummaryLabel.Text, "Depth = ") && numel(counts) == nG && sum(str2double(strtrim(string({counts.String})))) == 12, ...
        sprintf('the epoch count reports %d Depth groups, each bar''s count on top of it', nG));
    app.AlignBarsExcluded.Value = true;
    app.refreshAlignPreview();
    counts = findall(app.AlignAxes, 'Tag', 'epochCount');
    check(numel(findobj(app.AlignAxes, 'Type', 'bar')) == 3 && numel(counts) == nG && ~isempty(app.AlignAxes.Legend), ...
        'Show the epochs Pairing and Artifacts exclude: kept, Pairing and artifact epochs stacked, with a legend');
    app.AlignBarsExcluded.Value = false;
    C = app.AlignControls;
    C.ExcludeArtifacts.Value = false;
    C.ExcludeArtifacts.ValueChangedFcn(C.ExcludeArtifacts, []);
    check(~app.Config.Defaults.Selection.excludeArtifacts && C.MinArtifact.Enable == "off", ...
        'unticking Artifacts: Exclude epochs keeps the artifact epochs in the Defaults, and its minimum length is off');
    C.ExcludeArtifacts.Value = true;
    C.MinArtifact.Value = 0.5;
    C.MinArtifact.ValueChangedFcn(C.MinArtifact, []);
    check(app.Config.Defaults.Selection.excludeArtifacts && app.Config.Defaults.Selection.minArtifactSec == 0.5 ...
        && C.MinArtifact.Enable == "on", 'the artifacts'' minimum length goes to the Defaults');
    C.MinArtifact.Value = 0;
    C.MinArtifact.ValueChangedFcn(C.MinArtifact, []);
    check(height(app.AlignTrialsTable.Data) == 12 && ismember("Group", string(app.AlignTrialsTable.Data.Properties.VariableNames)), ...
        'the kept trials are listed with their group');
    da = app.AlignEpochDiagram;
    check(isa(da, 'EpochDiagram') && da.isOpen() && isempty(da.Fig) && numel(findall(app.TabAlign, 'Type', 'axes')) == 3 ...
        && ~shown(app.AlignControls.Diagram) && startsWith(da.Heading, "Defaults on ") && nnz(da.Epochs.kept) == 12 ...
        && height(da.Groups) == nG && endsWith(da.Rule(end), "grouped by Depth."), ...
        'the Alignment tab draws the defaults'' epoch diagram beside the count (no window, no button): 12 epochs in the Depth groups');
    check(startsWith(app.Fig.Name, "*"), 'the edit marks the config unsaved');
end

if S.sec("3", "the Figures tab: the toolbar's Preview, the Design row, the epoch diagram, an event sequence")
    autoAlways(app);   % a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit3 = onCleanup(@() resetAutoLimit(app));
    app.selectTab(app.TabFigures);
    app.onAddFigure("psth");
    check(isscalar(app.Config.Figures) && app.Config.Figures(1).id == "PSTH units" && app.Config.Figures(1).autoId && app.SelectedFigure == 1 ...
        && app.Config.Figures(1).panels(1).type == "psth", 'a figure from the PSTH template: "PSTH units" (an automatic id), opened in the editor');
    app.selectTab(app.TabData);
    app.FigurePreviewResult = [];
    clickTool(app, "preview");   % as the Preview button, from another tab
    check(app.Tabs.SelectedTab == app.TabFigures && ~isempty(app.FigurePreviewResult) && app.FigurePreviewState == "drawn" ...
        && ~isempty(findall(app.FigurePreviewPanel, 'Type', 'axes')) && string(app.FigurePreviewBadge.Text.Text) == "Drawn", ...
        'the toolbar''s Preview shows the Figures tab and draws the selected figure into its preview');
    % the Design row: the list over the figure preview, and in the Look section Design and looks the same list with Save look as design...
    dd = app.DesignDropDown;
    designs = PlotDesign.list();
    lookSec = secOf("looks");
    check(ancestor(dd, 'uitab') == app.TabFigures && ancestor(app.SaveDesignButton, 'uitab') == app.TabFigures ...
        && numel(dd.Items) == height(designs) && string(dd.Value) == "Default" && any(string({app.DesignMenu.Children.Text}) == "Tufte"), ...
        'the Design list and Save look as design... sit on the Figures tab; the list and the Design menu offer every design, Default chosen');
    check(lookSec.Title == "Design and looks" && lookSec.Expanded && secOf("style").Title == "Style" && ~secOf("style").Expanded ...
        && FE.design.Parent == lookSec.Body && app.SaveDesignButton.Parent.Parent == lookSec.Body && FE.editAesthetics.Parent == app.SaveDesignButton.Parent ...
        && isequal(FE.design.Items, dd.Items) && isequal(FE.design.ItemsData, dd.ItemsData) && string(FE.design.Value) == string(dd.Value) ...
        && contains(FE.editAesthetics.Tooltip, "aesthetics editor") && shown(FE.looksOrder) && contains(FE.looksOrder.Text, "in this order"), ...
        'the Look section Design and looks starts open (Style stays shut) and holds the Design list (the preview''s items and value), Save look as design..., Edit aesthetics... and the order of a part''s look');
    % the Design list sits right of Dataset (same grid, same row), the Dataset and Observation drop-downs each with their star;
    % Favorites under them; Open in window draws a figure() of its own
    pgrid = app.DesignDropDown.Parent;
    dsg = app.FiguresDatasetDropDown.Parent;
    osg = app.FigureObservationDropDown.Parent;
    check(dsg.Parent == pgrid && osg.Parent == pgrid && app.DesignDropDown.Layout.Row == dsg.Layout.Row ...
        && min(app.DesignDropDown.Layout.Column) > max(dsg.Layout.Column) && max(osg.Layout.Column) == max(app.DesignDropDown.Layout.Column) ...
        && app.FiguresDatasetStar.Parent == dsg && app.FigureObservationStar.Parent == osg ...
        && app.FiguresDatasetNote.Parent == dsg && app.FigureObservationNote.Parent == osg && app.AlignDatasetNote.Parent == app.AlignDatasetStar.Parent ...
        && app.FigureFavorites.Grid.Parent == pgrid && app.FigureFavorites.Grid.Layout.Row == osg.Layout.Row + 1 ...
        && app.FigurePreviewHost.Parent == pgrid && app.FigurePreviewPanel.Parent == app.FigurePreviewHost ...
        && app.FigureTemplateDropDown.Parent.Parent.Parent == pgrid && app.FigureTemplateDropDown.Parent.Parent.Layout.Row == app.FigureFavorites.Grid.Layout.Row + 1 ...
        && app.FigurePreviewHost.Layout.Row == app.FigureFavorites.Grid.Layout.Row + 2, ...
        'the Design list sits right of Dataset (Observation takes the width under it), in their rows, each drop-down with its star and note button; Favorites under them, the template row under that, the preview (the figures'' containers) under it');
    % the buttons in a column of their own left of those rows: Preview, Redraw All, Export preview, Auto (its label and slider), < > (a row each)
    bgrid = app.FigurePreviewButton.Parent;
    btnCol = [app.FigurePreviewButton app.FigureRedrawAllButton app.FigureExportPreviewColumnButton app.FigureAutoSlider.Parent app.FigureObsPrevButton.Parent];
    check(bgrid.Parent == pgrid && isequal(bgrid.Layout.Column, 1) && isequal(bgrid.Layout.Row, [dsg.Layout.Row app.FigureFavorites.Grid.Layout.Row]) ...
        && all(arrayfun(@(h) h.Parent == bgrid, btnCol)) && isequal(arrayfun(@(h) h.Layout.Row, btnCol), 1:5) ...
        && app.FigureObsNextButton.Parent == app.FigureObsPrevButton.Parent ...
        && all(arrayfun(@(h) min(h.Layout.Column) > 1, [dsg osg app.FigureFavorites.Grid])), ...
        'the buttons stand in a column at the left, a row each (Preview, Redraw All, Export preview, Auto, < >), beside the Dataset, Observation and Favorites rows');
    check(app.FigureOpenButton.Enable == "on" && ancestor(app.FigureOpenButton, 'uitab') == app.TabFigures, ...
        'Open in window is on with a figure selected');
    nFigs = numel(findall(groot, 'Type', 'figure'));
    hw = app.onOpenFigureWindow();
    closeWin = onCleanup(@() delete(hw(isgraphics(hw))));
    check(isgraphics(hw, 'figure') && numel(findall(groot, 'Type', 'figure')) == nFigs + 1 ...
        && startsWith(string(hw.Name), app.Config.Figures(app.SelectedFigure).id + ": ") ...
        && numel(findall(hw, 'Type', 'axes')) == numel(findall(app.FigurePreviewPanel, 'Type', 'axes')) ...
        && app.FigurePreviewState == "drawn", ...
        'Open in window opens a regular figure holding the panels'' axes, named for the figure, the preview untouched');
    delete(hw);
    % Export code, left of Open in window under the preview: the preview's code, which run draws the observation picked as the preview did
    check(app.FigureCodeButton.Parent == app.FigureOpenButton.Parent && app.FigureCodeButton.Enable == "on" ...
        && app.FigureCodeButton.Layout.Column == app.FigureOpenButton.Layout.Column - 1, ...
        'Export code sits left of Open in window under the preview, on with a figure selected');
    % every button of the preview has its key in its tooltip, and the key presses it: Ctrl+W opens the window, Ctrl+T toggles Auto, Ctrl+P previews
    btnKeys = {app.FigurePreviewButton "+P"; app.FigureRedrawAllButton "+R"; app.FigureExportPreviewColumnButton "+K"; app.FigureAutoSlider "+T"; app.FigureCodeButton "+E"; ...
        app.FigureExportPreviewButton "+K"; app.TestReportButton "+U"; ...
        app.FigureOpenButton "+W"; app.FigureObsPrevButton "Page Up"; app.FigureObsNextButton "Page Down"};
    inTip = cellfun(@(h, k) contains(string(h.Tooltip), k), btnKeys(:, 1), btnKeys(:, 2));
    check(all(inTip), 'every button of the preview names its key in its tooltip');
    nFigs = numel(findall(groot, 'Type', 'figure'));
    figs0 = findall(groot, 'Type', 'figure');
    mods = {'control'};
    if ismac; mods = {'command'}; end
    app.onKeyPress(pressed('w', mods));
    figs1 = findall(groot, 'Type', 'figure');
    check(numel(figs1) == nFigs + 1, 'Ctrl+W opens the figure in a window of its own, as Open in window does');
    delete(setdiff(figs1, figs0));
    auto0 = app.FigureAutoSlider.Value;
    app.onKeyPress(pressed('t', mods));
    check(auto0 > 0 && app.FigureAutoSlider.Value == 0 && contains(app.StatusBar.Text, "off"), 'Ctrl+T turns Auto off');
    app.onKeyPress(pressed('t', mods));
    check(app.FigureAutoSlider.Value == auto0, 'Ctrl+T turns Auto on again where its slider was');
    app.setFigurePreviewState("stale");
    app.onKeyPress(pressed('p', mods));
    check(app.FigurePreviewState == "drawn", 'Ctrl+P previews, as Preview does');
    codeFile = fullfile(root, 'preview_code.m');
    code = app.onFigureCode(string(codeFile));
    [Fc, hc, Dc] = runPreviewCode(codeFile);
    closeCode = onCleanup(@() delete(hc(isgraphics(hc))));
    check(isfile(codeFile) && contains(app.StatusBar.Text, codeFile) && contains(code, "src = loadAnalysisSource(outs, Key=key);") ...
        && contains(code, "F = figureCompute(src, spec, Observation=obs);") && contains(code, "Design=""Default""") ...
        && sameResult(Fc, app.FigurePreviewResult) && numel(findall(hc, 'Type', 'axes')) == numel(findall(app.FigurePreviewPanel, 'Type', 'axes')), ...
        'Export code writes the preview''s code: run, it computes the observation picked as the preview did and draws it in a window of its own');
    % ... and the data before it: every event and spike train, each cut into the preview's epochs
    srcD = app.Runner.source(app.ActiveIdx);
    okData = all(isfield(Dc, ["events" "lineNames" "trials" "spikes" "units" "E" "G" "spikesIn" "onsets" "offsets"]));
    if okData
        nE = height(Dc.E);
        Mo = epochEvents(srcD, Dc.E, Lines=Dc.lineNames(1), Edge="onset");
        okData = isequal(Dc.lineNames, string(fieldnames(srcD.events)).') && isequaln(Dc.trials, srcD.trials) ...
            && isequal(size(Dc.spikesIn), [nE numel(Dc.spikes)]) && height(Dc.units) == numel(Dc.spikes) ...
            && isequal(Dc.spikesIn, epochSpikes(Dc.spikes, Dc.E)) && isequal(vertcat(Dc.onsets.(Dc.lineNames(1)){:}), Mo.t) ...
            && isequal(fieldnames(Dc.offsets), fieldnames(Dc.onsets)) && numel(Dc.offsets.(Dc.lineNames(1))) == nE ...
            && (~istable(Fc.epochs) || isequaln(Fc.epochs.t0, Dc.E.t0(ismember(Dc.E.group, Fc.epochs.group))));
        if Fc.observation.kind == "unit"
            u = find(Dc.units.unitId == Fc.observation.unitId);
            okData = okData && isscalar(u) && Dc.units.observed(u) && nnz(Dc.units.observed) <= height(Dc.units);
        end
    end
    check(okData && contains(code, "[E, G] = figureEpochs(src, spec);") && contains(code, "spikesIn = epochSpikes(spikes, E);"), ...
        'Export code loads the data first: every event line and spike train, the trials, the preview''s epochs (figureEpochs) and each unit''s spikes and each line''s events in them');
    delete(hc);
    cfg0 = app.Config.toStruct();
    dd.Value = "Night";
    dd.ValueChangedFcn(dd, []);
    night = PlotDesign.load("Night");
    equalNight = string(FE.design.Value) == "Night";
    FE.design.Value = "Default";   % chosen in the Look section: the preview's list follows
    FE.design.ValueChangedFcn(FE.design, []);
    check(equalNight && string(dd.Value) == "Default" && string(FE.design.Value) == "Default" && PlotDesign.currentName() == "Default", ...
        'the Design list of the Look section and the preview''s stay equal: a design chosen in either is shown in both');
    dd.Value = "Night";
    dd.ValueChangedFcn(dd, []);
    menuChecked = string({app.DesignMenu.Children(strcmp({app.DesignMenu.Children.Checked}, 'on')).Text});
    check(isequal(app.FigurePreviewPanel.BackgroundColor, night.background) && PlotDesign.currentName() == "Night" ...
        && isequal(menuChecked, "Night") && isequaln(app.Config.toStruct(), cfg0) && app.FigurePreviewState == "drawn", ...
        sprintf('a design chosen in the list redraws the figure preview in it at once and ticks it in the menu, the config untouched (ground %s, menu %s)', ...
        mat2str(app.FigurePreviewPanel.BackgroundColor, 3), strjoin(menuChecked, "|")));
    app.setFigurePreviewState("stale");
    app.SaveDesignButton.ButtonPushedFcn(app.SaveDesignButton, []);   % the Look section's button, as the preview's was
    check(~any(PlotDesign.list().Name == "Stale look") && contains(app.StatusBar.Text, "the drawing is out of date"), ...
        'Save look as design (the Look section''s button) refuses an Out of date preview (its drawing is not the figure any more) and says to preview first');
    app.setFigurePreviewState("drawn");
    app.onSaveDesign("Lab look", "for lab meeting");
    mine = PlotDesign.list();
    k = find(mine.Name == "Lab look");
    check(isscalar(k) && mine.Source(k) == "mine" && PlotDesign.currentName() == "Lab look" && string(dd.Value) == "Lab look" ...
        && isequal(app.FigurePreviewPanel.BackgroundColor, night.background) && contains(app.StatusBar.Text, "Saved design Lab look"), ...
        'Save look as design keeps the figure preview''s look as a design of yours and chooses it');
    app.onAddFigure("heatmap");
    app.refreshFigurePreview(Force=true);
    heatDrawn = app.FigurePreviewState == "drawn" && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'image'));
    app.onSaveDesign("Heat look", "");
    Dh = PlotDesign.load("Heat look");
    check(heatDrawn && isfield(Dh.kinds, "heatmap") && any([Dh.kinds.heatmap.role] == "axes"), ...
        'saved from a heat map figure, the design keeps the heat map''s axes rules for heat maps only (kinds.heatmap)');
    app.onRemoveFigure();
    app.onFigureSelected(1);
    app.onDeleteDesign("Heat look", Confirm=false);
    app.onDeleteDesign("Lab look", Confirm=false);
    app.refreshFigurePreview(Force=true);
    check(~any(ismember(PlotDesign.list().Name, ["Lab look" "Heat look"])) && string(dd.Value) == "Default" ...
        && isequal(app.FigurePreviewPanel.BackgroundColor, [1 1 1]), 'deleting the chosen design goes back to Default');
    if isfolder(PlotDesign.folder()); rmdir(PlotDesign.folder(), 's'); end
    % the epoch diagram window of the figure in the editor; the Alignment tab's follows the defaults
    check(shown(FE.epochs) && FE.epochs.Text == "Epoch Diagram", 'the figure editor offers "Epoch Diagram" under the Epoch window');
    app.onShowEpochs();
    d = app.EpochDiagramWindow;
    src = app.Runner.source(app.ActiveIdx);
    check(isa(d, 'EpochDiagram') && d.isOpen() && string(d.Fig.WindowStyle) == "alwaysontop" && d.Message == "" ...
        && any(d.Epochs.kept) && startsWith(d.Heading, "PSTH units on ") && contains(d.Heading, "the defaults"), ...
        sprintf('the diagram opens above the app with the figure''s epochs (%d kept)', nnz(d.Epochs.kept)));
    FA.Pre.Value = -0.5;
    app.onFigureAlignEdited("window");
    check(isstruct(app.Config.Figures(1).window) && all(abs(d.Epochs.tStart - d.Epochs.t0 + 0.5) < 1e-9) ...
        && contains(d.Heading, "its own window"), 'editing the figure''s pre redraws the diagram at once: every window starts 0.5 s before its event');
    FE.defaultWindow.Value = true;
    app.onFigureDefaultToggled();
    W = app.Config.Defaults.Window;
    check(~isstruct(app.Config.Figures(1).window) && all(abs(d.Epochs.tStart - d.Epochs.t0 - W.pre) < 1e-9), ...
        'ticking Use default again: the diagram follows the default window');
    preWas = app.AlignControls.Pre.Value;
    app.AlignControls.Pre.Value = -0.3;
    app.onConfigChanged("defaults");
    da = app.AlignEpochDiagram;
    Dd = app.Config.Defaults;
    Ed = epochTable(src, Dd.EventRef, Window=Dd.Window, Selection=Dd.Selection);
    check(all(abs(da.Epochs.tStart - da.Epochs.t0 + 0.3) < 1e-9) && nnz(da.Epochs.kept) == height(Ed) ...
        && all(abs(d.Epochs.tStart - d.Epochs.t0 + 0.3) < 1e-9) && startsWith(d.Heading, "PSTH units on "), ...
        'editing the default pre redraws the Alignment tab''s diagram and the window of a figure on the defaults');
    app.AlignControls.Pre.Value = preWas;
    app.onConfigChanged("defaults");
    d.close();
    app.onConfigChanged("figure");
    check(~d.isOpen(), 'closing the diagram leaves it closed through later edits');
    % an event sequence for the figure's own event (the Event sequence window)
    FA.Line.Value = 'Trial'; FA.Edge.Value = 'offset';
    app.onFigureAlignEdited("ref");
    FA.SeqEdit.ButtonPushedFcn(FA.SeqEdit, []);
    D = app.SequenceDialog.UserData;
    check(isvalid(app.SequenceDialog) && string(D.Line.Value) == "Trial" && string(D.Edge.Value) == "offset" && D.Line.Enable == "off" ...
        && height(D.Table.Data) == 0 && ~isfield(D, 'List'), ...
        'Edit... opens the Event sequence window at the figure''s line and edge, with no step yet (one sequence: no list of marks)');
    D.AddStep.ButtonPushedFcn(D.AddStep, []);
    T = D.Table.Data; T.n(1) = 0; D.Table.Data = T;
    D.Apply.ButtonPushedFcn(D.Apply, []);
    check(isvalid(app.SequenceDialog) && isempty(app.Config.Figures(1).ref.sequence), 'Apply refuses a bad step (n 0) and keeps the window open');
    T.n(1) = 1; D.Table.Data = T;
    D.Apply.ButtonPushedFcn(D.Apply, []);
    r1 = app.Config.Figures(1).ref;
    check(~(~isempty(app.SequenceDialog) && isvalid(app.SequenceDialog)) && numel(r1.sequence) == 1 && r1.sequence.line == "Trough" ...
        && r1.sequence.relation == "followedBy" && isinf(r1.alignStep) && string(FA.SeqText.Text) == "then Trough onset", ...
        'Apply gives the figure its sequence: Trial offset then Trough onset');
    FE.defaultRef.Value = true;
    app.onFigureDefaultToggled();
    check(~isstruct(app.Config.Figures(1).ref), 'Use default again: the figure takes the default event');
    clear restoreAutoLimit3
end

if S.sec("4", "gather / apply, save / reopen, a version-1 config, script")
    withFigure("psth");   % section 3's figure, when the config has none
    c1 = app.gatherConfig();
    app.applyConfig(c1);
    c2 = app.gatherConfig();
    check(c1.isequalConfig(c2), 'gatherConfig -> applyConfig -> gatherConfig is the same config');
    c3 = c1;
    c3.Defaults.Window.stop = struct('line', "Stim", 'edge', "offset", 'which', "nth", 'n', 2, 'scope', "trial", ...
        'offsetSec', 0.05, 'minDurationSec', 0.01, 'maxDurationSec', 5, 'timeRange', [0 60]);
    c3.Defaults.Selection.trials = [1 3 5];
    c3.Figures(1).window = c3.Defaults.Window;
    c3.Figures(1).selection = c3.Defaults.Selection;
    app.applyConfig(c3);
    app.onConfigChanged("defaults");   % an edit re-gathers the config from the controls
    c4 = app.gatherConfig();
    check(c4.isequalConfig(c3) && app.AlignControls.StopN.Value == 2 && app.FigureAlignControls.StopN.Value == 2, ...
        'a re-gather keeps what has no control (the stop event''s offset, length and time range; trial rows) and the stop''s n');
    app.applyConfig(c1);
    app.ExportControls.Folder.Value = fullfile(outRoot, '{Name}');
    app.ExportControls.svg.Value = false;
    app.ExportControls.png.Value = true;
    app.ExportControls.Dpi.Value = 60;
    app.ReportControls.Folder.Value = outRoot;
    app.ReportControls.Dpi.Value = 50;
    app.onConfigChanged("export");
    ok = app.onSaveConfigAs(string(cfgFile));
    check(ok && isfile(cfgFile) && ~startsWith(app.Fig.Name, "*") && app.Config.File == string(cfgFile), 'Save As writes the config and clears the marker');
    app.onNewConfig();
    check(isempty(app.Config.Figures) && app.Config.File == "" && app.SelectedFigure == 0, 'New config resets to the defaults');
    app.savePreferences();
    check(strcmp(AppPrefs.getpref(g, 'LastConfigFile'), cfgFile), 'after New (no file yet) the preferences keep the last config file');
    v1File = fullfile(root, 'app_analysis_v1.json');
    writeJsonFile(v1File, struct('schema', "ephys-analysis-config", 'version', 1, 'name', "old quick look", ...
        'Plots', {{struct('kind', "psth", 'id', "psth_v1")}}));
    ok = app.openConfigFile(v1File);
    logText = strjoin(string(app.LogArea.Value), newline);
    check(ok && isscalar(app.Config.Figures) && app.Config.Figures(1).id == "psth_v1" && app.SelectedFigure == 1 ...
        && contains(app.StatusBar.Text, "config version 1") && contains(logText, "config version 1") && contains(logText, "migrated"), ...
        'a version-1 config opens with its plot migrated to a figure of the same id; the status bar and the Log say so');
    ok = app.openConfigFile(cfgFile);
    check(ok && isscalar(app.Config.Figures) && app.Config.Figures(1).id == "PSTH units" && app.SelectedFigure == 1 && ~isempty(app.Runner) ...
        && height(app.DatasetsTable.Data) == 2 && any(app.RecentConfigs == string(cfgFile)), ...
        'reopening restores the figure, selects it and rescans');
    % opened on a folder (the pipeline app's Open analysis app): the last config, its source switched
    key1 = app.Runner.Keys(kF1);
    tab0 = app.Tabs.SelectedTab;
    app.Tabs.SelectedTab = app.TabData;   % no figure preview drawn on each open
    app.openSource(F.proj, Datasets=key1);
    S1 = app.Config.Source;
    check(app.Config.File == string(cfgFile) && isscalar(app.Config.Figures) && app.Config.Figures(1).id == "PSTH units" ...
        && S1.Mode == "project" && S1.Root == F.proj && S1.Selection == "list" && isequal(S1.Datasets, key1) ...
        && isequal(app.Ticked, app.Runner.Keys == key1) && startsWith(app.Fig.Name, "*") ...
        && contains(app.StatusBar.Text, "Opened the last config") && contains(app.StatusBar.Text, "unsaved"), ...
        ['opened on a project with Datasets= it reopens the last config, its figures kept, the source switched to the project ' ...
        'and selection (the rows ticked: not the ticks of the config shown before): unsaved, the status bar says so']);
    app.openSource(F.folders(1));
    S1 = app.Config.Source;
    check(app.Config.File == string(cfgFile) && isscalar(app.Config.Figures) && S1.Mode == "folders" ...
        && isequal(S1.Folders, F.folders(1)) && height(app.DatasetsTable.Data) == 1 && startsWith(app.Fig.Name, "*"), ...
        'opened on one dataset''s output folder: the same, the source in folders mode');
    badFile = fullfile(root, 'bad_analysis.json');
    writelines("{ not json", badFile);
    AppPrefs.setpref(g, 'LastConfigFile', badFile);
    app.openSource(F.proj);
    [~, projLeaf] = fileparts(F.proj);
    check(app.Config.Name == string(projLeaf) + " quick look" && isempty(app.Config.Figures) && app.Config.File == "" ...
        && ~startsWith(app.Fig.Name, "*") && contains(app.StatusBar.Text, "could not be read"), ...
        'a last config that cannot be read: a quick look config instead, and the status bar says why');
    AppPrefs.setpref(g, 'LastConfigFile', cfgFile);
    app.openConfigFile(cfgFile);
    % opened on a folder, the last config's signal rates and filters come with it, as its figures do
    cFi = EphysAnalysisConfig.load(cfgFile);
    cFi.Source.Downsample.LFP = 200;
    cFi.Source.SignalFilter.LFP = SignalFilter.preset("notch60");
    fileFi = fullfile(root, 'filtered_analysis.json');
    cFi.save(fileFi);
    AppPrefs.setpref(g, 'LastConfigFile', fileFi);
    app.openSource(F.folders(1));
    check(app.Config.File == string(fileFi) && app.Config.Source.Mode == "folders" ...
        && isequal(app.Config.Source.Downsample, cFi.Source.Downsample) && isequal(app.Config.Source.SignalFilter, cFi.Source.SignalFilter) ...
        && contains(app.DownsampleLabel.Text, "LFP 200 Hz") && contains(app.SignalFilterLabel.Text, "60 Hz line noise"), ...
        'opened on a folder, the last config keeps its Downsample... rates and Filter... filters');
    % a folder listed twice is taken once: it would be two sessions of one recording
    app.FoldersArea.Value = cellstr([F.folders(1); F.folders(2); F.folders(1) + "/"]);
    app.onConfigChanged("source");
    app.onScan();
    check(isequal(app.gatherConfig().Source.Folders, F.folders([1 2])) && isequal(app.Runner.Keys, F.folders([1 2])), ...
        'a folder listed twice (with and without a closing separator) is one folder of the config and one dataset of the scan');
    % a value a control cannot show (Export.Dpi 2500): an alert, the config kept; opened on a folder, a quick look
    AppPrefs.setpref(g, 'LastConfigFile', cfgFile);
    app.openConfigFile(cfgFile);
    wasCapture4 = AppDialog.capture(true);
    captureBack4 = onCleanup(@() AppDialog.capture(wasCapture4)); %#ok<NASGU> the test reads the alert, none is shown
    AppDialog.captured(Clear=true);
    cHi = EphysAnalysisConfig.load(cfgFile);
    cHi.Export.Dpi = 2500;
    fileHi = fullfile(root, 'dpi_too_high.json');
    cHi.save(fileHi);
    before4 = app.Config;
    ok = app.openConfigFile(fileHi);
    A4 = AppDialog.captured(Clear=true);
    check(~ok && numel(A4) == 1 && A4(1).Title == "Open config" && contains(A4(1).Message, "dpi_too_high") ...
        && app.Config.isequalConfig(before4) && app.ExportControls.Dpi.Value == before4.Export.Dpi && ~any(app.RecentConfigs == string(fileHi)), ...
        'a config with a value a control cannot show is not opened: an alert names it, the window keeps the config it had');
    AppPrefs.setpref(g, 'LastConfigFile', fileHi);
    app.openSource(F.proj);
    check(app.Config.Name == string(projLeaf) + " quick look" && app.Config.File == "" && contains(app.StatusBar.Text, "cannot be shown"), ...
        'a last config with such a value: opened on a folder, a quick look config instead, and the status bar says why');
    AppDialog.capture(wasCapture4);
    AppPrefs.setpref(g, 'LastConfigFile', cfgFile);
    app.openConfigFile(cfgFile);
    app.Tabs.SelectedTab = tab0;
    txt = EphysAnalysisScript.standalone(app.gatherConfig());
    check(contains(txt, "figureCompute(") && contains(txt, "renderFigure("), 'a standalone script from the app''s config draws its figure');
    scriptFile = fullfile(root, 'run_app_compact.m');
    app.onGenerateScript("compact", string(scriptFile));
    check(isfile(scriptFile) && contains(fileread(scriptFile), "EphysAnalysisConfig.load("), 'Generate script (compact) writes the file');
end

if S.sec("5", "run one figure")
    withFigure("psth");
    exported();
    savedConfig();
    app.selectTab(app.TabExport);
    I = app.onValidate();
    check(~any(I.Severity == "error"), 'the config validates');
    P = app.onPlan();
    check(height(P) == 2 && all(P.Enabled) && all(P.Plot == "PSTH units") && contains(app.StatusBar.Text, "Plan: 2 of 2 figure run(s) will draw"), ...
        'Plan: the figure on both datasets, counted in the status bar');
    app.selectTab(app.TabData);
    app.IssuesTable.Data = table();
    clickTool(app, "plan");
    check(app.Tabs.SelectedTab == app.TabExport && height(app.IssuesTable.Data) == 2 && all(app.IssuesTable.Data.Enabled), ...
        'the toolbar''s Plan shows the Export tab and fills its table as the Plan button does');
    R = app.onRunExport(Figures="PSTH units");
    files = dir(fullfile(outRoot, '**', '*PSTH_units*.png'));   % {Plot}: the id, file-name safe
    check(height(R) == 2 && all(R.Status == "done") && all(R.Kind == "figure") && numel(files) >= 2 ...
        && isfile(fullfile(outRoot, 'analysis_report.html')) && app.OpenReportButton.Enable == "on" && contains(app.RunLabel.Text, "2 done"), ...
        'Run (PSTH units): its pages for both datasets and the report');
    check(app.ToolbarReportTool.Enable == "on" && app.ToolbarFolderTool.Enable == app.OpenFolderButton.Enable ...
        && app.ToolbarRunTool.Enable == "on" && app.ToolbarPlanTool.Enable == "on" && app.ToolbarCancelTool.Enable == "off", ...
        'after the run the toolbar''s report and figure-folder tools follow the Export tab''s buttons; Run is on again, Cancel off');
    check(any(contains(string(app.LogArea.Value), "PSTH units done")), 'the Log tab has the runner''s lines');
    app.selectTab(app.TabFigures);
    app.onRemoveFigure();
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5d.add", "the Figures tab: a figure from the rasterPsth template, the observation picker and its preview (drawn at once), < and > and Page Up")
    noFigures();
    autoAlways(app);   % Auto is on here: a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.selectTab(app.TabFigures);
    check(isempty(app.Config.Figures) && isempty(findall(app.FiguresTree, 'Type', 'uitreenode')) && ~shown(FE.id) && shown(FE.summary) ...
        && app.FigurePreviewState == "idle" && endsWith(app.helpURL("tab"), "#figures-tab") && app.RemoveFigureButton.Enable == "off" ...
        && string(app.AddFigureButton.Text) == "Add" ...
        && app.FigureSections([app.FigureSections.Name] == "arrangement").Title == "Layout" ...
        && app.FigureSections([app.FigureSections.Name] == "panel").Title == "Panel", ...
        'the Figures tab: no figure yet, only a hint in the editor, no preview, an Add button; the Layout and Panel sections; Help goes to its section');
    app.onAddFigure("rasterPsth");
    fg = app.Config.Figures;
    check(isscalar(fg) && fg.id == "Raster+PSTH units" && numel(fg.panels) == 2 && app.SelectedFigure == 1 && app.SelectedPanel == 1 ...
        && string(figureNode(app.FiguresTree, 1).Text) == "Raster+PSTH units  (2 panels)" && string(FE.summary.Text) == "2 panels; per unit" ...
        && startsWith(string(figureNode(app.FiguresTree, 1).Parent.Text), "Per unit") && string(FE.id.Value) == "Raster+PSTH units" ...
        && FE.idAuto.Value && startsWith(app.Fig.Name, "*"), ...
        'a figure from the rasterPsth template: "Raster+PSTH units" (auto ticked), two panels ("2 panels; per unit"), listed per unit; the config is unsaved');
    spec = app.Config.figureFor(1);
    T0 = figureObservations(app.Runner.source(app.ActiveIdx), spec);
    T = app.FigureObservations;
    nSp = cellfun(@(m) m.nSpikes(1), T.meta);
    spikesText = "  (" + regexprep(string(nSp), '(\d)(?=(\d{3})+$)', '$1,') + " spikes)";
    check(istable(T) && height(T) >= 2 && isequal(T.label, T0.label) && all(T.kind == "unit") && all(nSp > 1) ...
        && isequal(reshape(string(app.FigureObservationDropDown.Items), [], 1), T.label + spikesText) && app.FigureObservationDropDown.Value == 1 ...
        && app.FigurePreviewState == "drawn" && numel(figAxes()) == 2 && app.FigurePreviewResult.observation.label == T.label(1) ...
        && app.FigureObsPrevButton.Enable == "off" && app.FigureObsNextButton.Enable == "on" && contains(figTitle(), T.label(1)), ...
        sprintf('the picker lists the dataset''s %d units, each with its spikes, and the preview draws the first at once, in two axes (%s)', ...
        height(T), string(app.FigureObservationDropDown.Items{1})));
    app.onFigureObservationStep(1);
    check(app.FigureObservationDropDown.Value == 2 && app.FigurePreviewState == "drawn" && contains(figTitle(), T.label(2)) ...
        && string(app.FigureObservation('Raster+PSTH units')) == T.label(2) && app.FigureObsPrevButton.Enable == "on", ...
        '> draws the next unit: the title names it, and the figure remembers its pick');
    app.onKeyPress(pressed('pageup', {}));
    check(app.FigureObservationDropDown.Value == 1 && contains(figTitle(), T.label(1)), 'Page Up (<) goes back to the first unit');
    app.FigureAutoSlider.Value = 0;   % no redraw per edit from here on: a section refreshes the preview before reading it (Auto on again only where it is itself under test)
    clear restoreAutoLimit
end

if S.sec("5d.observe", "Observe: the data types, what the active dataset holds first; the rows under it follow the choice")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    srcA = app.Runner.source(app.ActiveIdx);
    types = EphysAnalysisConfig.ObserveData;
    held = [srcA.hasUnits srcA.hasDetected arrayfun(@(s) srcA.signals.(s), types(3:end-1)) true];   % every signal (the CSD too: this fixture has none)
    obsItems = string(FE.observe.Items);
    obsData = string(FE.observe.ItemsData);
    check(string(FE.observe.Value) == "units" && obsItems(1) == "Sorted units" && isequal(obsData, [types(held) types(~held)]) ...
        && all(contains(obsItems(numel(find(held)) + 1:end), "(not in " + srcA.name + ")")) && ~any(contains(obsItems(1:nnz(held)), "(not in")) ...
        && any(obsItems == "The dataset") && ~shown(FE.obsChannels) && shown(FE.obsClasses.su) && shown(FE.obsQuality) && shown(FE.obsIds), ...
        sprintf('Observe lists the data types, what %s holds first and plain (%s), a type it lacks marked; sorted units show the unit filter', ...
        srcA.name, strjoin(obsItems, " | ")));
    FE.observe.Value = "LFP";
    app.onConfigChanged("figure");
    TL = app.FigureObservations;
    check(app.Config.Figures(1).observe.data == "LFP" && istable(TL) && height(TL) >= 1 && all(TL.kind == "channel") ...
        && all(startsWith(TL.label, "LFP ch ")) && isequal(reshape(string(app.FigureObservationDropDown.Items), [], 1), TL.label) ...
        && shown(FE.obsChannels) && ~shown(FE.obsClasses.su) && ~shown(FE.obsIds) && ~shown(FE.obsResponse) && ~shown(FE.obsMaxUnits) ...
        && contains(string(FE.obsCount.Text), "LFP channel"), ...
        'Observe LFP: the channel rows only, and the picker lists the LFP channels (no counts)');
    sO = secOf("observations");
    check(~shown(sO.SubButton{find(sO.SubKey == "responseTest", 1)}) && ~shown(sO.Items{find(sO.SubKey == "unitFilter", 1)}(1)) ...
        && ~shown(FE.obsRespBaseFrom) && ~shown(FE.obsRespParam) && ~shown(FE.obsRaMethod) && shown(FE.obsChannels), ...
        'Observe a signal: the Unit filter and Response test sub-headings are hidden with all their rows (no stray title)');
    if srcA.hasDetected
        FE.observe.Value = "detected";
        app.onConfigChanged("figure");
        TD = app.FigureObservations;
        check(app.Config.Figures(1).observe.data == "detected" && all(TD.kind == "unit") && all(endsWith(string(app.FigureObservationDropDown.Items), "detections)")) ...
            && shown(FE.obsIds) && shown(FE.obsUnitChannels) && ~shown(FE.obsClasses.su) && ~shown(FE.obsQuality) && ~shown(FE.obsChannels), ...
            'Observe detected spikes: the filter without classes or quality, each channel with its number of detections');
    end
    FE.observe.Value = "dataset";
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).observe.data == "dataset" && height(app.FigureObservations) == 1 && app.FigureObservations.kind == "dataset" ...
        && ~shown(FE.obsChannels) && ~shown(FE.obsClasses.su) && ~shown(FE.obsIds) && ~shown(FE.obsResponse) && shown(FE.obsPerGroup), ...
        'Observe the dataset: nothing more than Per trial group, one observation');
    FE.observe.Value = "units";
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).observe.data == "units" && height(app.FigureObservations) == height(T) && shown(FE.obsClasses.su), ...
        'back to sorted units: the units again');
    % sub-headings: Unit filter (plain) and Response test (collapsible, folded away at the start)
    sO = secOf("observations");
    kR = find(sO.Sub & sO.SubKey == "responseTest");
    kU = find(sO.Sub & sO.SubKey == "unitFilter");
    bR = sO.SubButton{kR};
    check(isscalar(kR) && isscalar(kU) && sO.SubCollapsible(kR) && ~sO.SubCollapsible(kU) && sO.Collapsed(kR) && ~sO.Collapsed(kU) ...
        && string(bR.Text) == "▸ Response test" && shown(bR) && shown(sO.Items{kU}(1)) && sO.Shown(kR) == false ...
        && ~shown(FE.obsRespBaseFrom) && ~shown(FE.obsRespParam) && ~shown(FE.obsRaMethod) && shown(FE.obsResponse) && shown(FE.obsRespTest) ...
        && shown(FE.obsClasses.su) && shown(FE.obsMaxUnits) && shown(FE.obsPerGroup) && shown(FE.obsCount), ...
        'sorted units: Unit filter shows; Response test shows folded away ("▸"), its rows hidden, Responsive only (above it) shown');
    bR.ButtonPushedFcn(bR, []);   % a click on the title
    sO = secOf("observations");
    check(~sO.Collapsed(kR) && string(bR.Text) == "▾ Response test" && shown(FE.obsRespBaseFrom) && shown(FE.obsRespParam) ...
        && ~shown(FE.obsRaMethod) && shown(FE.obsPerGroup), ...
        'a click on Response test opens it ("▾"): the windows and parameter rows show; the auROC rows wait for the auROC test');
    FE.obsRespTest.Value = "auroc";
    app.onConfigChanged("figure");
    check(shown(FE.obsRaMethod) && shown(FE.obsRaWinMs) && ~shown(FE.obsRaTest), 'the auROC test shows its rows in the open group');
    FE.obsRespTest.Value = "evoked";
    app.onConfigChanged("figure");
    bR.ButtonPushedFcn(bR, []);
    check(secOf("observations").Collapsed(kR) && string(bR.Text) == "▸ Response test" && ~shown(FE.obsRespBaseFrom) && shown(bR), ...
        'a second click folds it away again; the title stays');
    X = app.FigureSearchIndex;
    iP = find(cellfun(@(c) any(c == "obsRespParam"), {X.Keys}), 1);
    iSub = find([X.Section] == "observations" & [X.Row] == kR, 1);
    ok = app.gotoFigureRow(iP);
    check(ok && ~secOf("observations").Collapsed(kR) && shown(FE.obsRespParam) && ~isempty(iSub) && X(iSub).Label == "Response test" && isempty(X(iSub).Keys), ...
        'going to a row under the folded Response test (search, Go to setting) opens the group first');
    bR.ButtonPushedFcn(bR, []);
    ok = app.gotoFigureRow(iSub);
    check(ok && secOf("observations").Collapsed(kR) && shown(bR), 'going to the sub-heading itself leaves it folded');
    % Pages: one row under Observe; the Signal channels above the Unit filter; Sessions and Probe layout wait for their pages
    sO = secOf("observations");
    rowOfKey = @(k) find(cellfun(@(c) any(c == k), sO.Keys), 1);
    check(rowOfKey("pages") == rowOfKey("observe") + 1 && rowOfKey("obsStarred") == rowOfKey("pages") + 1 ...
        && rowOfKey("obsChannels") < kU && kU < rowOfKey("obsClasses") && kU < kR && kR < rowOfKey("obsPerGroup") ...
        && ~isfield(FE, 'sesEnabled') && ~isfield(FE, 'prbEnabled') ...
        && isequal(string(FE.pages.ItemsData), ["each" "sessions" "probe"]) && string(FE.pages.Value) == "each" ...
        && FE.pages.Items{1} == "One per observation" && shown(FE.pages) && ~secOf("sessions").Visible && ~secOf("probe").Visible, ...
        'Pages is the row under Observe (one per observation, across datasets, on the probe); Signal channels sit above the Unit filter; Sessions and Probe layout are hidden');
end

if S.sec("5d.layers", "a continuous panel below (drawn at once); its layers: AUX fixed; an events layer on the raster, as marks and as spans")
    autoAlways(app);   % Auto is on for the panel added: a preview slowed by a loaded machine must not leave it out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview itself: the panel added is drawn at once
    app.onPanelSelected(2);
    app.onNewPanel(Type="continuous", Where="below");
    fg = app.Config.Figures(1);
    p3 = fg.panels(end);
    check(fg.id == "Raster+PSTH+Continuous units+LFP" && string(FE.id.Value) == fg.id && string(figureNode(app.FiguresTree, 1).Text) == fg.id + "  (3 panels)" ...
        && isKey(app.FigureObservation, char(fg.id)) && ~isKey(app.FigureObservation, 'Raster+PSTH units') ...
        && app.FigureIdRenames('Raster+PSTH units') == fg.id, ...
        'the automatic id follows the new panel (Continuous, its LFP); the Id row and the tree show it, the observation picked moves with it');
    check(p3.type == "continuous" && rectIs(p3.rect, [0 0 1 0.25]) && rectIs(fg.panels(2).rect, [0 0.25 1 0.25]) ...
        && rectIs(fg.panels(1).rect, [0 0.5 1 0.5]) && isscalar(p3.layers) ...
        && p3.layers.source == "LFP" && p3.layers.binding == "observation" && app.SelectedPanel == 3 ...
        && contains(app.StatusBar.Text, "below psth_1 (psth_1 halved)"), ...
        'Continuous signal, Below: psth_1 halved, the new panel flush under it, its LFP layer following the observed unit');
    check(app.FigurePreviewState == "drawn" && numel(figAxes()) == 3, 'the three panels drawn at once');
    app.FigureAutoSlider.Value = 0;   % Auto off again: no redraw per edit
    check(string(FE.panelType.Value) == "continuous" && shown(FE.stack) && shown(FE.errorType) && shown(FE.layerFollows) ...
        && isequal(string(FE.stack.ItemsData), ["off" "groups" "items"]) ...
        && ~shown(FE.binMs) && ~shown(FE.histStyle) && ~shown(FE.rasterSort) && ~shown(FE.evLine) && ~shown(FE.group) ...
        && FE.layerBinding.Enable == "on" && contains(string(FE.layerFollows.Text), "own LFP channel") ...
        && secOf("analysis").Title == "Analysis — Continuous signal" && secOf("display").Title == "Display — Continuous signal" ...
        && secOf("axes").Title == "Axes", ...
        'the editor shows the continuous panel''s rows only: its Analysis, Display and Axes (the type named but in Axes), its layer following the unit');
    FE.addSource.Value = "AUX";
    FE.addSource.ValueChangedFcn(FE.addSource, []);
    app.onAddLayer();
    L = app.Config.Figures(1).panels(3).layers(end);
    check(L.source == "AUX" && L.binding == "fixed" && isempty(L.channels) && FE.layerBinding.Enable == "off" ...
        && string(FE.layerBinding.Value) == "fixed" && shown(FE.layerChannels) && ~shown(FE.layerFollows), ...
        'an AUX layer beside the unit''s LFP is fixed (AUX has no recording channel to follow), every AUX channel');
    FE.layerSource.Value = "LFP";
    app.onConfigChanged("figure");
    FE.layerBinding.Value = "observation";
    app.onConfigChanged("figure");
    FE.layerSource.Value = "AUX";
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).panels(3).layers(end).binding == "fixed" && FE.layerBinding.Enable == "off", ...
        'a following LFP layer switched to AUX turns fixed');
    app.onRemoveLayer();
    app.onPanelSelected(1);
    Xs = app.FigureSearchIndex;
    iStack = find(arrayfun(@(e) ~isempty(e.Keys) && e.Keys(1) == "stack", Xs), 1);
    wentStack = app.gotoFigureRow(iStack, Focus=false);
    check(shown(FE.rasterSort) && shown(FE.waveMode) && ~shown(FE.stack) && ~shown(FE.binMs) && FE.panelSame.Enable == "on" ...
        && ~wentStack && contains(app.StatusBar.Text, "lists its groups in blocks"), ...
        'a raster shows its own rows instead (no Stack row: a raster lists its groups in blocks already, the reason says)');
    FE.addSource.Value = "events";
    FE.addSource.ValueChangedFcn(FE.addSource, []);
    app.onAddLayer();
    check(app.SelectedLayer == 2 && shown(FE.evLine) && shown(FE.evDrawAs) && shown(FE.evMarker) && ~shown(FE.layerFollows) ...
        && FE.layerBinding.Enable == "off" && string(FE.layerBinding.Value) == "fixed" && numel(FE.layerList.Items) == 2, ...
        'Add an events layer to the raster: its line, edge, sequence and marks show; it is always fixed');
    FE.evLine.Value = 'Stim';
    FE.evEdge.Value = 'offset';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    L = app.Config.Figures(1).panels(1).layers(2);
    marks = findall(app.FigurePreviewPanel, 'Tag', 'rasterEvent');
    nMarks = 0;
    for m = reshape(marks, 1, [])
        nMarks = nMarks + nnz(isfinite(m.XData));
    end
    check(L.source == "events" && L.binding == "fixed" && L.event.line == "Stim" && L.event.edge == "offset" && L.eventsAs == "marks" ...
        && app.FigurePreviewState == "drawn" && nMarks > 0, sprintf('Stim offset marks are drawn on the raster''s rows (%d marks)', nMarks));
    FE.evDrawAs.Value = "span";
    app.onConfigChanged("figure");
    spanRows = shown(FE.evSpanStyle) && shown(FE.evColor) && ~shown(FE.evMarker) && ~shown(FE.layerColor) && FE.evDrawAs.Enable == "on";
    FE.evSpanStyle.Value = "--";
    FE.evSpanWidth.Value = 3;
    FE.evSpanAlpha.Value = 0.5;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    L = app.Config.Figures(1).panels(1).layers(2);
    spans = findall(app.FigurePreviewPanel, 'Tag', 'eventSpan');
    spans = spans(arrayfun(@(m) any(isfinite(m.XData)), spans));
    check(spanRows && L.eventsAs == "span" && L.event.spanStyle == "--" && L.event.spanWidth == 3 && L.event.spanAlpha == 0.5 ...
        && app.FigurePreviewState == "drawn" && ~isempty(spans) && all(arrayfun(@(m) PlotAesthetics.getValue(m, "LineWidth"), spans) == 3) ...
        && all(string({spans.LineStyle}) == "--"), ...   % (the width as exported: the preview draws it at its scale)
        'Draw as a line from onset to offset: the span''s rows show (not the marker), its style, width and opacity reach the config and the raster''s lines');
    FE.evDrawAs.Value = "marks";
    app.onConfigChanged("figure");
    clear restoreAutoLimit
end

if S.sec("5d.keys", "the section keys (Ctrl+digit, Ctrl+7 to Ctrl+0 for Analysis to Annotations); the supersections: their order, collapsing, Ctrl+6 and Alt+2")
    app.onFigureSectionToggled("observations");
    collapsed = ~app.FigureSections([app.FigureSections.Name] == "observations").Expanded;
    app.onKeyPress(pressed('1', {'control'}));
    check(collapsed && app.FigureSections([app.FigureSections.Name] == "observations").Expanded ...
        && app.FigureSections([app.FigureSections.Name] == "observations").Key == "1" ...
        && secOf("align").Key == "2" && secOf("arrangement").Key == "3" && secOf("panel").Key == "4" && secOf("palign").Key == "5" ...
        && secOf("layers").Key == "6" && secOf("analysis").Key == "7" && secOf("display").Key == "8" && secOf("axes").Key == "9" ...
        && secOf("annotations").Key == "0" && secOf("waveform").Key == "" ...
        && app.FigureSections([app.FigureSections.Name] == "style").Key == "" && app.FigureSections([app.FigureSections.Name] == "looks").Key == "" ...
        && app.FigureSections([app.FigureSections.Name] == "sessions").Key == "" ...
        && secOf("probe").Key == "" && secOf("latency").Key == "" ...
        && ~any(ismember([app.FigureSections.Name], ["common" "ref" "window" "selection" "options" "note" "overlays"])), ...
        'Ctrl+1 opens the collapsed Observations section; Alignment is Ctrl+2, Layout 3, Panel 4, Panel alignment 5, Layers 6, Analysis 7, Display 8, Axes 9, Annotations 0; Waveform, Style, Design and looks, Sessions, Probe layout and First-spike latency have no key');
    for kk = ["7" "8" "9" "0"]   % the keys of the settings sections go to them, opening them if collapsed
        sn = ["7" "analysis"; "8" "display"; "9" "axes"; "0" "annotations"];
        sn = sn(sn(:, 1) == kk, 2);
        if secOf(sn).Expanded; app.onFigureSectionToggled(sn); end
        app.onKeyPress(pressed(char(kk), {'control'}));
        check(secOf(sn).Expanded, "Ctrl+" + kk + " goes to " + sn + ", opening it");
    end
    goAlign = true;
    keyNames = ["align" "arrangement"];
    for q = 1:2
        nm = keyNames(q);
        if ~secOf(nm).Expanded; app.onFigureSectionToggled(nm); end
        app.onFigureSectionToggled(nm);   % collapsed: the key opens it
        app.onKeyPress(pressed(char('1' + q), {'control'}));
        goAlign = goAlign && secOf(nm).Expanded;
    end
    check(goAlign, 'Ctrl+2 goes to Alignment and Ctrl+3 to Layout, opening each when collapsed');
    % the supersections
    U = app.FigureSupers;
    rowOf = @(h) h.Layout.Row;
    check(isequal([U.Name], ["figure" "panel" "look"]) && all(arrayfun(@(u) shown(u.Header), U)) ...
        && secOf("observations").Super == "figure" && secOf("align").Super == "figure" && secOf("sessions").Super == "figure" ...
        && secOf("arrangement").Super == "figure" && secOf("panel").Super == "panel" && secOf("analysis").Super == "panel" ...
        && secOf("display").Super == "panel" && secOf("axes").Super == "panel" && secOf("annotations").Super == "panel" && secOf("style").Super == "look" && secOf("looks").Super == "look" ...
        && rowOf(U(1).Header) < rowOf(secOf("observations").Grid) && rowOf(secOf("observations").Grid) < rowOf(secOf("align").Grid) ...
        && rowOf(secOf("align").Grid) < rowOf(secOf("arrangement").Grid) && rowOf(secOf("arrangement").Grid) < rowOf(secOf("latency").Grid) ...
        && rowOf(secOf("arrangement").Grid) < rowOf(U(2).Header) && rowOf(U(2).Header) < rowOf(secOf("panel").Grid) ...
        && rowOf(secOf("annotations").Grid) < rowOf(U(3).Header) && rowOf(U(3).Header) < rowOf(secOf("style").Grid) ...
        && contains(U(1).Header.Text, "FIGURE") && contains(U(1).Header.Text, "Alt+1") && contains(U(2).Header.Text, "raster_1 (Raster)") ...
        && contains(U(3).Header.Text, "Alt+3"), ...
        'three supersections head the editor''s sections in order: Figure, Panel (naming the selected panel) and Look, each with its Alt key');
    app.onFigureSuperToggled("panel");
    shut = ~app.FigureSupers(2).Expanded && ~shown(FE.panelType) && ~shown(FE.layerList) && startsWith(strtrim(app.FigureSupers(2).Header.Text), "►") ...
        && shown(app.FigureSupers(2).Header) && shown(FE.observe) && secOf("layers").Expanded;
    app.onKeyPress(pressed('6', {'control'}));
    check(shut && app.FigureSupers(2).Expanded && secOf("layers").Expanded && shown(FE.layerList), ...
        'collapsing the Panel supersection hides its sections (each keeps its own state); Ctrl+6 opens it again with Layers');
    app.onFigureSuperToggled("panel");
    app.onKeyPress(pressed('2', {'alt'}));
    viaAlt = app.FigureSupers(2).Expanded && shown(FE.panelType);
    app.onKeyPress(pressed('2', {'alt' 'control'}));   % AltGr+2 on Windows: a character, not the key
    check(viaAlt && app.FigureSupers(2).Expanded, 'Alt+2 opens the collapsed Panel supersection; Ctrl+Alt+2 (AltGr) is left alone');
end

if S.sec("5d.search", "the search: by label, listed as Supersection > Section > Row; a row the raster does not show says why")
    app.onPanelSelected(1);   % the raster, as 5d.layers leaves it
    X = app.FigureSearchIndex;
    lb = app.FigureSearchList;
    app.onKeyPress(pressed('f', {'control'}));
    app.FigureSearchField.Value = 'bin';
    app.onFigureSearch("bin");
    check(app.FigureSearchState == "typing" && shown(lb) && X(lb.ItemsData(1)).Label == "Bin width (ms)" ...
        && string(lb.Items{1}) == "Panel > Analysis — Raster > Bin width (ms)" && numel(X) > 150 ...
        && any(arrayfun(@(e) e.Label == "Line" && e.Section == "align", X)) && any(arrayfun(@(e) e.Label == "Use default" && e.Section == "align", X)), ...
        sprintf('Ctrl+F, "bin": "Panel > Analysis — Raster > Bin width (ms)" first of %d, though a raster hides it; the alignment rows are found too (%d rows indexed)', ...
        numel(lb.Items), numel(X)));
    app.onKeyPress(pressed('return', {}));
    check(app.SelectedPanel == 1 && contains(app.StatusBar.Text, "Bin width (ms) is an option of PSTH, heat map and unit correlation panels, not of raster panels") ...
        && app.FigureSearchState == "", 'Enter on a row the raster does not show says why in the status bar, and nothing moves');
    % one row of each of Analysis, Display and Axes: its path names its section (the type, but in Axes)
    app.onFigureSearch("tick width");
    p1 = string(lb.Items{1});
    app.onFigureSearch("axes box");
    p2 = string(lb.Items{1});
    app.onFigureSearch("mask after");
    p3 = string(lb.Items{1});
    app.onFigureSearch("apply to all");
    p4 = string(lb.Items);
    check(p1 == "Panel > Display — Raster > Tick width" && p2 == "Panel > Axes > Axes box" && p3 == "Panel > Analysis — Raster > Mask after the stop event" ...
        && sum(startsWith(p4, "Panel > Analysis") + startsWith(p4, "Panel > Display") + startsWith(p4, "Panel > Axes")) == 3, ...
        sprintf('the search lists a raster''s Tick width under Display, Axes box under Axes, Mask after the stop event under Analysis, and the three Apply to all panels buttons by their sections ("%s", "%s", "%s")', p1, p2, p3));
    % sub-headings are listed like section headers, and the path of a row under one names it
    app.onFigureSearch("response test");
    check(string(lb.Items{1}) == "Figure > Observations > Response test" && X(lb.ItemsData(1)).Row > 0 && isempty(X(lb.ItemsData(1)).Keys), ...
        'the search lists the Response test sub-heading like a section header: "Figure > Observations > Response test"');
    app.onFigureSearch("advanced");
    check(any(string(lb.Items) == "Figure > Observations > Response test"), 'a collapsible sub-heading also answers to "advanced"');
    app.onFigureSearch("legend");
    check(any(string(lb.Items) == "Look > Style > Legend") && any(string(lb.Items) == "Look > Style > Legend > Legend"), ...
        'the Style section''s Legend group and its Legend row are listed: "Look > Style > Legend" and "Look > Style > Legend > Legend"');
    app.onFigureSearch("save look");
    check(any(string(lb.Items) == "Look > Design and looks > Save look as design..."), 'Save look as design... is found in "Look > Design and looks"');
    app.onFigureSearch("test windows");
    check(string(lb.Items{1}) == "Figure > Observations > Response test > Windows (s)", ...
        'a row under a sub-heading lists it in its path: "Figure > Observations > Response test > Windows (s)"');
    app.onFigureSearch("unit ids");
    check(any(string(lb.Items) == "Figure > Observations > Unit filter > Unit ids"), 'a row under the plain Unit filter sub-heading too');
    app.onFigureSearch("use default");
    ud = string(lb.Items);
    check(any(ud == "Figure > Alignment > Event reference > Use default") && any(ud == "Figure > Alignment > Epoch window > Use default") ...
        && any(ud == "Figure > Alignment > Trial selection > Use default"), ...
        'the three Use default boxes are found under their Alignment sub-headings ("Figure > Alignment > Epoch window > Use default")');
    app.onFigureSearch("epoch window");
    check(any(string(lb.Items) == "Figure > Alignment > Epoch window"), 'the Alignment sub-headings are listed like section headers');
    app.onFigureSearch("");
end

if S.sec("5d.outline", "the panel keys across the grid and in the panel order; the preview's outline of the selected panel follows them without a redraw, and a resize")
    app.onPanelSelected(1);   % raster_1, as 5d.layers leaves it
    app.refreshFigurePreview(Force=true);   % the outline is read from the preview drawn
    P = app.FigurePreviewPanel;
    ax0 = figAxes();
    [bm, nm] = markBox(P);
    check(app.FigurePreviewState == "drawn" && nm == 4 && boxNear(bm, expectBox(P, "raster_1")), ...
        'the preview outlines the selected panel (raster_1): a frame of four strips round its axes and labels');
    app.onKeyPress(pressed('downarrow', {'control' 'alt'}));
    [bm, nm] = markBox(P);
    moved = app.SelectedPanel == 2 && contains(app.FigureSupers(2).Header.Text, "psth_1");
    outlined = nm == 4 && boxNear(bm, expectBox(P, "psth_1")) && numel(figAxes()) == numel(ax0) ...
        && all(ismember(figAxes(), ax0)) && app.FigurePreviewState == "drawn";
    app.onKeyPress(pressed('downarrow', {'control' 'alt'}));
    third = app.SelectedPanel == 3;
    app.onKeyPress(pressed('downarrow', {'control' 'alt'}));
    check(moved && third && app.SelectedPanel == 3 && contains(app.StatusBar.Text, "No panel below continuous_1"), ...
        'Ctrl+Alt+Down selects the panel below by the rects (psth_1, then continuous_1; none below the last)');
    check(outlined, 'the outline moves with the selection; the preview is not drawn again');
    app.onKeyPress(pressed('leftarrow', {'control' 'alt'}));
    noLeft = app.SelectedPanel == 3 && contains(app.StatusBar.Text, "No panel to the left of continuous_1");
    app.onKeyPress(pressed('uparrow', {'control' 'alt'}));
    up = app.SelectedPanel == 2;
    app.onKeyPress(pressed('leftbracket', {'control'}));
    prev = app.SelectedPanel == 1;
    app.onKeyPress(pressed('leftbracket', {'control'}));
    round1 = app.SelectedPanel == 3;
    app.onKeyPress(pressed('rightbracket', {'control'}));
    check(noLeft && up && prev && round1 && app.SelectedPanel == 1 && contains(app.StatusBar.Text, "panel 1 of 3"), ...
        'Ctrl+Alt+Left (none), Ctrl+Alt+Up; Ctrl+[ and Ctrl+] step through the panel order, round at the ends');
    % the outline follows the figure laid out again (the preview resized)
    if app.FigurePreviewState == "drawn"   % (a preview that failed has no axes to follow)
        app.onPanelSelected(2);
        pos0 = findPanelAxes(P, "psth_1").Position;
        app.Fig.Position(3:4) = app.Fig.Position(3:4) + [160 120];   % (the preview is the shape of its page: it grows with whichever side limits it)
        drawnow;
        app.fitFigureViews();   % (the preview host's SizeChangedFcn: MATLAB runs it for a visible figure only)
        P.SizeChangedFcn(P, []);   % (MATLAB runs it for a visible figure only)
        [bm, nm] = markBox(P);
        check(nm == 4 && ~isequal(findPanelAxes(P, "psth_1").Position, pos0) && boxNear(bm, expectBox(P, "psth_1")), ...
            'the preview made larger, the figure is laid out again and the outline follows psth_1''s axes');
        app.Fig.Position(3:4) = app.Fig.Position(3:4) - [160 120];
        drawnow;
        app.fitFigureViews();
        P.SizeChangedFcn(P, []);
        h = app.onOpenFigureWindow();
        check(isgraphics(h) && isempty(findall(h, 'Tag', 'previewPanelMark')) && numel(findall(P, 'Tag', 'previewPanelMark')) == 4, ...
            'Open in window draws no outline (it is the preview''s, not the figure''s)');
        delete(h);
    else
        check(false, "the outline follows a resize, and Open in window draws none: no preview drawn (" + app.FigurePreviewState + ")");
    end
    % across the page: two panels side by side under a wide one; Right and Left go between them, Up from either to the wide one
    cfg0 = app.gatherConfig();
    cfgO = cfg0;
    fO = cfgO.Figures(app.SelectedFigure);
    fO.panels(2).rect = [0 0 0.4 0.5];
    fO.panels(3).rect = [0.45 0.1 0.55 0.3];
    cfgO.Figures(app.SelectedFigure) = fO;
    app.applyConfig(cfgO);
    app.onPanelSelected(2);
    app.onKeyPress(pressed('rightarrow', {'control' 'alt'}));
    right = app.SelectedPanel == 3;
    app.onKeyPress(pressed('leftarrow', {'control' 'alt'}));
    left = app.SelectedPanel == 2;
    app.onPanelSelected(3);
    app.onKeyPress(pressed('uparrow', {'control' 'alt'}));
    upWide = app.SelectedPanel == 1;
    app.onKeyPress(pressed('rightarrow', {'control' 'alt'}));
    check(right && left && upWide && app.SelectedPanel == 1 && contains(app.StatusBar.Text, "No panel to the right of raster_1"), ...
        'by the rects: Right from psth_1 goes to continuous_1 beside it (a gap between them), Left back; Up from continuous_1 to raster_1 above them both; nothing right of raster_1');
    app.applyConfig(cfg0);
    app.refreshFigurePreview(Force=true);
end

if S.sec("5d.goto", "right-click Go to setting: the part's setting, in the panel the part is in")
    fid = app.Config.Figures(app.SelectedFigure).id;
    panel0 = app.SelectedPanel;
    optOpen = secOf("analysis").Expanded;
    if optOpen; app.onFigureSectionToggled("analysis"); end
    okSem = app.gotoFigureSetting(fid, "sem", "psth_1");
    check(okSem && app.SelectedPanel == 2 && secOf("analysis").Expanded && shown(FE.errorType) && shown(FE.errFace), ...
        'Go to setting on a PSTH''s error band: psth_1 is picked and the Error row of its Analysis section is open, with the band''s look');
    okTitle = app.gotoFigureSetting(fid, "tileTitle", "raster_1");
    okFig = app.gotoFigureSetting(fid, "zeroLine", "");
    check(okTitle && app.SelectedPanel == 1 && okFig, ...
        'a tile title goes to its panel''s Title row; the event line (t = 0) to the Alignment section');
    app.onPanelSelected(panel0);
    if secOf("analysis").Expanded ~= optOpen; app.onFigureSectionToggled("analysis"); end
end

if S.wants("5d.search")   % the search, continued: a shown row gone to (its supersection and section open, its label highlighted), Down and Escape, a section by its title, the keys window
    app.onPanelSelected(2);   % the PSTH, as 5d.outline leaves it
    optionsOpen = secOf("analysis").Expanded;
    if optionsOpen; app.onFigureSectionToggled("analysis"); end
    app.onFigureSuperToggled("panel");
    app.onFigureSearch("bin");
    iBin = lb.ItemsData(1);
    app.onKeyPress(pressed('return', {}));
    check(app.FigureSupers(2).Expanded && secOf("analysis").Expanded && shown(FE.binMs) ...
        && string(app.StatusBar.Text) == "Panel > Analysis — PSTH > Bin width (ms)" && isequal(X(iBin).Flash.BackgroundColor, [1.00 0.90 0.35]), ...
        'Enter on Bin width (ms) with the PSTH selected opens the Panel supersection and Analysis, scrolls there and highlights the row');
    app.onFigureSearch("line");
    v1 = lb.Value;
    app.onKeyPress(pressed('downarrow', {}));
    down = lb.Value == lb.ItemsData(2) && v1 == lb.ItemsData(1);
    app.onKeyPress(pressed('escape', {}));
    check(down && ~shown(lb) && app.FigureSearchState == "" && string(app.FigureSearchField.Value) == "", ...
        'Down picks the next match while typing; Escape clears the search');
    app.onFigureSearch("layers");
    first = X(lb.ItemsData(1));
    app.onFigureSearch("");
    check(first.Row == 0 && first.Section == "layers", 'a section is found by its title ("layers")');
    w = app.onFigureKeys();
    keysT = findall(w, 'Tag', 'keysTable').Data;
    w2 = app.onFigureKeys();
    check(isequal(w, w2) && any(startsWith(keysT.Key, "Alt+1")) && any(keysT.Key == "Ctrl+F") && any(contains(keysT.Key, "Ctrl+Alt+arrows")) ...
        && any(contains(keysT.Key, "F6")), 'the "?" button lists the tab''s keys in one window (a second press brings it back)');
    delete(w);
    if ~optionsOpen; app.onFigureSectionToggled("analysis"); end
    app.onPanelSelected(1);
end

if S.sec("5d.stale", "Out of date with Auto off; Cancel on the busy card")
    autoAlways(app);   % Auto is on here: a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 0;
    FE.title.Value = 'Unit card';
    app.onConfigChanged("figure");
    stale = app.FigurePreviewState == "stale" && string(app.FigurePreviewBadge.Text.Text) == "Out of date" && app.Config.Figures(1).title == "Unit card";
    app.FigureAutoSlider.Value = 1;
    app.refreshFigurePreview(Force=true);
    check(stale && app.FigurePreviewState == "drawn" && contains(figTitle(), "Unit card"), ...
        'with Auto off an edit leaves the preview Out of date; Preview draws it with the new title');
    FE.title.Value = '';
    app.onConfigChanged("figure");
    axBefore5s = figAxes();   % the drawing the cancel must leave
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(~, ~) app.onCancelFigurePreview());   % a click on the busy card's Cancel
    start(tm);
    app.refreshFigurePreview(Force=true);
    stop(tm); delete(tm);
    check(app.FigurePreviewState == "stale" && string(app.FigurePreviewBadge.Text.Text) == "Out of date" && isstruct(app.FigurePreviewResult) ...
        && ~isempty(axBefore5s) && all(isvalid(axBefore5s)) && numel(figAxes()) == numel(axBefore5s) ...
        && contains(string(app.FigurePreviewLabel.Text), "was canceled") ...
        && isempty(findall(app.FigurePreviewPanel, 'Tag', 'previewBusyCard')) && isempty(app.Runner.PollFcn) ...
        && ~isfinite(app.FigurePreviewSeconds) && string(app.Fig.Pointer) == "arrow", ...
        'Cancel on the busy card over a drawing stops the figure preview while it computes: the drawing stays, Out of date (never Drawn), the line says canceled, the card and the polling gone');
    app.autoFigurePreview();
    waits5s = app.FigurePreviewState == "stale" && ~isfinite(app.FigurePreviewSeconds);
    app.refreshFigurePreview(Force=true);
    check(waits5s && app.FigurePreviewState == "drawn" && numel(figAxes()) == 3, sprintf(['an edit does not redraw a canceled preview; ' ...
        'Preview does (waiting after the edit: %d; then %s, %d axes)'], waits5s, app.FigurePreviewState, numel(figAxes())));
    % the size limit over a drawing: the drawing stays, Out of date, the line says what to do (Preview reads it)
    app.PreviewMaxMB = -1;   % every extract is over the limit
    app.refreshFigurePreview();
    gate5s = app.FigurePreviewState == "stale" && isstruct(app.FigurePreviewResult) && numel(figAxes()) == 3 && ~isfinite(app.FigurePreviewSeconds) ...
        && contains(string(app.FigurePreviewLabel.Text), "press Preview to read it");
    app.refreshFigurePreview(Force=true);
    app.PreviewMaxMB = 500;
    check(gate5s && app.FigurePreviewState == "drawn", 'a signal extract over the size limit leaves the drawing in the panel, Out of date, not emptied; Preview draws it');
    % a cancel with no drawing before it: the panel empty but for why, Canceled; and coming back to the figure does not compute it again
    slider5s = app.FigureAutoSlider.Value;
    k5s = app.SelectedFigure;
    app.FigureAutoSlider.Value = 0;
    app.onAddFigure("rasterPsth");   % a figure not drawn yet (Auto is off)
    kNew5s = app.SelectedFigure;
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(~, ~) app.onCancelFigurePreview());
    start(tm);
    app.refreshFigurePreview(Force=true);
    stop(tm); delete(tm);
    none5s = app.FigurePreviewState == "canceled" && string(app.FigurePreviewBadge.Text.Text) == "Canceled" && isempty(app.FigurePreviewResult) && isempty(figAxes());
    app.FigureAutoSlider.Value = 1;
    app.onFigureSelected(k5s);
    busy5s = app.FigurePreviewBusyCount;
    app.onFigureSelected(kNew5s);
    check(none5s && app.FigurePreviewState == "canceled" && app.FigurePreviewBusyCount == busy5s && ~isfinite(app.FigurePreviewSeconds), ...
        sprintf(['a cancel with no drawing before it empties the panel, Canceled; with Auto on, coming back to the figure shows it as it was ' ...
        'and computes nothing (%s, %d busy cards since)'], app.FigurePreviewState, app.FigurePreviewBusyCount - busy5s));
    % ... but after another dataset was picked meanwhile the cancel was about that one, not this: coming back computes it again
    act5s = app.ActiveIdx;
    other5s = kF2;
    if act5s == kF2; other5s = kF1; end
    app.onFigureSelected(k5s);
    app.selectDataset(other5s);
    busyD5s = app.FigurePreviewBusyCount;
    app.onFigureSelected(kNew5s);
    stateD5s = app.FigurePreviewState;
    again5s = app.FigurePreviewBusyCount > busyD5s && stateD5s ~= "canceled";
    nD5s = app.FigurePreviewBusyCount - busyD5s;
    app.selectDataset(act5s);
    check(again5s, sprintf(['after another dataset was picked while another figure showed, coming back to the canceled figure ' ...
        'computes it again, its badge not speaking of the other dataset (%s, %d busy cards since)'], stateD5s, nD5s));
    app.onRemoveFigure();
    app.onFigureSelected(k5s);
    app.FigureAutoSlider.Value = slider5s;
    % the Auto slider: the limit it gives, in steps of 0.05 (0.9: under 18 s); Ctrl+T off and on again where it was
    mods5 = {'control'};
    if ismac; mods5 = {'command'}; end
    app.FigureAutoSlider.Value = 0.92;
    app.onFigureAutoRedrawChanged();
    said = app.FigureAutoSlider.Value == 0.9 && contains(app.StatusBar.Text, "under 18 s") ...
        && contains(string(app.FigureAutoSlider.Tooltip), "under 18 s");
    app.onKeyPress(pressed('t', mods5));
    saidOff = app.FigureAutoSlider.Value == 0 && contains(app.StatusBar.Text, "off") && contains(string(app.FigureAutoSlider.Tooltip), "is off");
    app.onKeyPress(pressed('t', mods5));
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % Ctrl let go: the edits below stay with their figure
    check(said && saidOff && app.FigureAutoSlider.Value == 0.9, sprintf(['the Auto slider says its limit (0.92 to 0.9: under 18 s), ' ...
        'Ctrl+T turns it off and on again at 0.9 (status bar: "%s")'], app.StatusBar.Text));
    % the redraw predicted from the last preview's two parts (previewCost): with computing its data taking 100 s, an edit of
    % the looks redraws (the data reused: the drawing alone, under 18 s), one of the data waits; undone, it is drawn again
    app.refreshFigurePreview(Force=true);
    app.FigurePreviewCost.compute = 100;
    app.FigurePreviewSeconds = 100 + app.FigurePreviewCost.draw;
    fg5 = app.Config.Figures(1);
    app.onFigureAxisEdited(fg5.id, fg5.panels(end).id, struct('ySide', "right"));   % a look, drawn again (not text alone): a y axis on the right
    lookDrawn = app.FigurePreviewState == "drawn" && app.FigurePreviewSeconds < 100 && app.FigurePreviewCost.compute == 100 ...
        && contains(app.FigurePreviewLabel.Text, "slow to compute");
    FA.Edge.Value = 'offset';
    app.onFigureAlignEdited("ref");   % the data: the figure's own event
    dataWaits = app.FigurePreviewState == "stale" && app.Config.Figures(1).ref.edge == "offset";
    app.onUndoRedo("undo");
    undoDrawn = app.FigurePreviewState == "drawn" && isequal(app.Config.Figures(1).ref, "default");
    app.onUndoRedo("undo");
    check(lookDrawn && dataWaits && undoDrawn, sprintf(['with computing taking 100 s and Auto under 18 s, an edit of the looks ' ...
        'redraws (%d: "%s"), an edit of the data waits for Preview (%d), and undone it is drawn again (%d)'], ...
        lookDrawn, app.FigurePreviewLabel.Text, dataWaits, undoDrawn));
    app.FigureAutoSlider.Value = 1;
    app.refreshFigurePreview(Force=true);
    clear restoreAutoLimit
end

if S.sec("5d.align", "the figure's own event, a panel's own window: locked while linked, Apply to all panels, Re-link all panels")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    FA.Edge.Value = 'offset';
    app.onFigureAlignEdited("ref");
    app.refreshFigurePreview(Force=true);
    fg = app.Config.Figures(1);
    check(isstruct(fg.ref) && fg.ref.edge == "offset" && ~FE.defaultRef.Value && isequal(fg.window, "default") && FE.defaultWindow.Value ...
        && app.Config.Defaults.EventRef.edge == "onset" && app.FigurePreviewState == "drawn" && contains(figTitle(), "Stim offset") ...
        && string(FP.Edge.Value) == "offset", ...
        'an edit of the figure''s event gives it its own (the defaults unchanged); the preview and the panel''s alignment follow');
    FE.defaultRef.Value = true;
    app.onFigureDefaultToggled();
    check(isequal(app.Config.Figures(1).ref, "default") && string(FA.Edge.Value) == "onset", 'Use default goes back to the Alignment tab''s event');
    app.onPanelSelected(3);
    locked = FE.panelSame.Value && FP.Post.Enable == "off" && FP.Line.Enable == "off" && FE.alignApplyAll.Enable == "off" ...
        && FE.alignRelinkAll.Enable == "off";
    FP.Post.Value = 0.5;
    app.onPanelAlignEdited("window");   % as if an edit came in: ignored while the panel is linked
    check(locked && isequal(app.Config.Figures(1).panels(3).window, "default") && FE.panelSame.Value, ...
        'while "Same as the figure" is ticked the panel''s rows are locked, and an edit does not detach it');
    FA.Post.Value = 0.9;
    app.onFigureAlignEdited("window");
    app.refreshFigurePreview(Force=true);
    spec = app.Config.figureFor(1);
    check(isstruct(app.Config.Figures(1).window) && spec.panels(3).window.post == 0.9 && spec.panels(3).sharesTime ...
        && FP.Post.Value == 0.9 && app.FigurePreviewState == "drawn" && app.FigurePreviewResult.spec.panels(3).window.post == 0.9, ...
        'an edit of the figure''s Epoch window reaches the linked panel (its rows show it) and the preview is computed again');
    FE.panelSame.Value = false;
    app.onPanelDefaultToggled();
    spec = app.Config.figureFor(1);
    p3 = app.Config.Figures(1).panels(3);
    check(isstruct(p3.ref) && isstruct(p3.window) && p3.window.post == 0.9 && p3.ref.line == spec.ref.line && p3.ref.edge == spec.ref.edge ...
        && FP.Post.Enable == "on" && FE.alignApplyAll.Enable == "on" && FE.alignRelinkAll.Enable == "on" && ~spec.panels(3).sharesTime, ...
        'unticking copies the figure''s current event and window into the panel and opens its rows');
    FP.Post.Value = 0.5;
    app.onPanelAlignEdited("window");
    app.refreshFigurePreview(Force=true);
    p3 = app.Config.Figures(1).panels(3);
    check(p3.window.post == 0.5 && app.Config.figureFor(1).panels(1).window.post == 0.9 && app.FigurePreviewState == "drawn", ...
        'an edit then changes this panel''s own window only');
    app.onPanelSelected(1);
    FE.panelSame.Value = false;
    app.onPanelDefaultToggled();   % the raster's own copy too
    app.onPanelSelected(3);
    FE.alignApplyAll.ButtonPushedFcn(FE.alignApplyAll, []);
    fg = app.Config.Figures(1);
    relinked = arrayfun(@(q) isequal(q.ref, "default") && isequal(q.window, "default"), fg.panels);
    check(isstruct(fg.window) && fg.window.post == 0.5 && all(relinked) && FE.panelSame.Value && FA.Post.Value == 0.5 ...
        && app.Config.figureFor(1).panels(1).window.post == 0.5 && contains(app.StatusBar.Text, "are now the figure's") ...
        && FE.alignRelinkAll.Enable == "off", ...
        'Apply to all panels makes this panel''s window the figure''s and links every panel (the raster''s own dropped)');
    FE.panelSame.Value = false;
    app.onPanelDefaultToggled();
    FP.Post.Value = 0.6;
    app.onPanelAlignEdited("window");
    own = isstruct(app.Config.Figures(1).panels(3).window);
    FE.alignRelinkAll.ButtonPushedFcn(FE.alignRelinkAll, []);
    fg = app.Config.Figures(1);
    check(own && isequal(fg.panels(3).window, "default") && isequal(fg.panels(3).ref, "default") && fg.window.post == 0.5 ...
        && FE.panelSame.Value && FP.Post.Value == 0.5 && contains(app.StatusBar.Text, "Re-linked 1 panel"), ...
        'Re-link all panels drops a panel''s own window: it follows the figure''s again');
    FE.defaultWindow.Value = true;
    app.onFigureDefaultToggled();
    check(isequal(app.Config.Figures(1).window, "default") && FP.Post.Value == app.Config.figureFor(1).window.post, ...
        'the figure''s window back to the default, the linked panel''s rows follow');
end

if S.sec("5d.filter", "a tightened unit filter, one nothing passes, a listing error")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    n0 = height(app.FigureObservations);
    FE.obsMaxUnits.Value = '1';
    app.onConfigChanged("figure");
    n1 = height(app.FigureObservations);
    check(app.Config.Figures(1).observe.units.maxUnits == 1 && n1 == 1 && numel(app.FigureObservationDropDown.Items) == 1 ...
        && startsWith(string(FE.obsCount.Text), "1 unit on") && app.FigureObsNextButton.Enable == "off", ...
        sprintf('Max units 1 shrinks the picker from %d units to %d', n0, n1));
    FE.obsMaxUnits.Value = 'Inf';
    app.onConfigChanged("figure");
    check(height(app.FigureObservations) == n0, 'and Inf lists them all again');
    FE.obsIds.Value = '999';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    U = app.FigureObservationDropDown.UserData;
    check(isempty(app.FigureObservations) && startsWith(string(app.FigureObservationDropDown.Items{1}), "(no unit") ...
        && isstruct(U) && isfield(U, 'key') && U.error == "" && app.FigurePreviewState == "skipped", ...
        'a filter no unit passes: an empty picker, kept (not listed again on every edit), and nothing drawn');
    FE.obsIds.Value = '';
    app.onConfigChanged("figure");
    U = app.FigureObservationDropDown.UserData;
    U.error = "Cannot list the observations: a test error";
    app.FigureObservationDropDown.UserData = U;   % as when figureObservations throws
    app.FigureObservations = [];
    app.refreshFigurePreview(Force=true);
    brk = findall(app.FigurePreviewPanel, 'Tag', 'previewBroken');
    said = "";
    for lb = reshape(findall(app.FigurePreviewPanel, 'Type', 'uilabel'), 1, [])
        said = said + " " + strjoin(string(lb.Text), " ");
    end
    check(app.FigurePreviewState == "failed" && contains(string(app.FigurePreviewLabel.Text), "a test error") ...
        && isscalar(brk) && contains(string(brk.Tooltip), "a test error") && isa(brk.ImageClickedFcn, 'function_handle') ...
        && ~contains(said, "a test error"), ...
        'when the observations cannot be listed, the preview shows a "cannot draw" sign whose tooltip says why (the status line too), not the message');
    app.refreshFigureObservations(Force=true);
    app.refreshFigurePreview(Force=true);
    check(height(app.FigureObservations) == n0 && app.FigurePreviewState == "drawn", 'listed again, the figure draws');
    % a list typed: brackets, semicolons and steps are read; text not understood keeps the list the row had
    FE.obsUnitChannels.Value = '1:2:7';
    app.onConfigChanged("figure", FE.obsUnitChannels);
    step5d = isequal(app.Config.Figures(1).observe.units.channels, [1 3 5 7]);
    FE.obsUnitChannels.Value = '[1 2 3]';
    app.onConfigChanged("figure", FE.obsUnitChannels);
    check(step5d && isequal(app.Config.Figures(1).observe.units.channels, 1:3), ...
        'On channels typed as 1:2:7 and as [1 2 3]: the channels typed, all of them');
    for bad5d = ["1-16" "16:1" "2 x"]
        FE.obsUnitChannels.Value = char(bad5d);
        app.onConfigChanged("figure", FE.obsUnitChannels);
        said = string(app.StatusBar.Text);
        check(isequal(app.Config.Figures(1).observe.units.channels, 1:3) && string(FE.obsUnitChannels.Value) == "1:3" ...
            && startsWith(said, "On channels: ") && contains(said, "back to 1:3"), ...
            sprintf('On channels typed as "%s": the channels stay 1:3, the row shows them again and the status bar says why ("%s")', bad5d, said));
    end
    FE.obsUnitChannels.Value = 'all';
    app.onConfigChanged("figure", FE.obsUnitChannels);
    allTyped = isempty(app.Config.Figures(1).observe.units.channels);
    FE.obsUnitChannels.Value = '';
    app.onConfigChanged("figure", FE.obsUnitChannels);
    FE.obsMaxUnits.Value = '1';
    app.onConfigChanged("figure", FE.obsMaxUnits);
    FE.obsMaxUnits.Value = 'two';
    app.onConfigChanged("figure", FE.obsMaxUnits);
    check(allTyped && app.Config.Figures(1).observe.units.maxUnits == 1 && string(FE.obsMaxUnits.Value) == "1" ...
        && startsWith(string(app.StatusBar.Text), "Max units: "), 'the word all is every channel; a Max units that is no number keeps the number it had');
    FE.obsMaxUnits.Value = 'Inf';
    app.onConfigChanged("figure", FE.obsMaxUnits);
    app.refreshFigurePreview(Force=true);
end

if S.sec("5d.pergroup", "Per trial group: the picker lists every unit and group, the preview draws one group")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    groupedBy("Depth");
    n0 = height(app.FigureObservations);   % the units listed (5d.filter's n0)
    FE.obsPerGroup.Value = true;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    Tg = app.FigureObservations;
    nGa = numel(unique(Tg.group));
    check(app.Config.Figures(1).observe.perGroup && nGa >= 2 && height(Tg) == n0 * nGa && all(endsWith(Tg.label, " · " + Tg.groupLabel)) ...
        && all(startsWith(reshape(string(app.FigureObservationDropDown.Items), [], 1), Tg.label + "  (")) && app.FigurePreviewState == "drawn" ...
        && height(app.FigurePreviewResult.groups) == 1 && app.FigurePreviewResult.observation.groupLabel == Tg.groupLabel(1) ...
        && contains(string(FE.obsCount.Text), "trial groups") && contains(figTitle(), Tg.label(1)), ...
        sprintf('Per trial group lists every unit and group (%d x %d) in the picker; the preview draws the first group''s epochs only', n0, nGa));
    app.onFigureObservationStep(1);
    check(app.FigurePreviewState == "drawn" && app.FigurePreviewResult.observation.groupLabel == Tg.groupLabel(2) ...
        && string(app.FigurePreviewResult.groups.label) == Tg.groupLabel(2) && contains(figTitle(), Tg.groupLabel(2)), ...
        '> steps to the next group of the unit');
    FE.obsPerGroup.Value = false;
    app.onConfigChanged("figure");
    check(~app.Config.Figures(1).observe.perGroup && height(app.FigureObservations) == n0 && all(isnan(app.FigureObservations.group)), ...
        'unticked, one observation per unit again');
end

if S.sec("5d.ownsel", "a panel's own trial selection: locked while linked, copied when unticked, re-linked, applied to all")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    groupedBy("Depth");
    app.onPanelSelected(2);   % the PSTH
    lockedSel = FE.panelSameSel.Value && FE.panelSameSel.Enable == "on" && FP.Group1.Enable == "off" && FP.Filter.Enable == "off";
    FP.Group1.Value = '(none)';
    app.onPanelAlignEdited("selection");   % as if an edit came in: ignored while linked
    ignoredSel = isequal(app.Config.Figures(1).panels(2).selection, "default");
    FE.panelSameSel.Value = false;
    FE.panelSameSel.ValueChangedFcn(FE.panelSameSel, []);
    p2 = app.Config.Figures(1).panels(2);
    check(lockedSel && ignoredSel && isstruct(p2.selection) && isequal(p2.selection.groupBy, "Depth") && FP.Group1.Enable == "on" ...
        && string(FP.Group1.Value) == "Depth" && FE.alignApplyAll.Enable == "on" && FE.alignRelinkAll.Enable == "on" ...
        && contains(app.StatusBar.Text, "trial selection of its own"), ...
        'the panel''s trial selection: the figure''s, locked, while ticked (an edit is not taken); unticking copies it into the panel');
    FP.Group1.Value = '(none)';
    app.onPanelAlignEdited("selection");
    app.refreshFigurePreview(Force=true);
    p2 = app.Config.Figures(1).panels(2);
    Fo2 = app.FigurePreviewResult;
    check(isstruct(p2.selection) && isempty(p2.selection.groupBy) && app.FigurePreviewState == "drawn" && Fo2.panels(2).ownSelection ...
        && height(Fo2.panels(2).groups) == 1 && height(Fo2.groups) > 1 && ~Fo2.panels(1).ownSelection ...
        && any(arrayfun(@(a) string(a.Title.String) == "all trials", figAxes())), ...
        'an edit of its own selection (no Group by): the preview draws the PSTH on its own single group, titled "all trials"');
    FE.alignRelinkAll.ButtonPushedFcn(FE.alignRelinkAll, []);
    check(isequal(app.Config.Figures(1).panels(2).selection, "default") && FE.panelSameSel.Value && FP.Group1.Enable == "off" ...
        && string(FP.Group1.Value) == "Depth" && contains(app.StatusBar.Text, "Re-linked 1 panel"), ...
        'Re-link all panels drops the panel''s own selection: the figure''s again, locked');
    FE.panelSameSel.Value = false;
    FE.panelSameSel.ValueChangedFcn(FE.panelSameSel, []);
    FP.Order.Value = 'descending';
    app.onPanelAlignEdited("selection");
    FE.alignApplyAll.ButtonPushedFcn(FE.alignApplyAll, []);
    app.refreshFigurePreview(Force=true);
    fg = app.Config.Figures(1);
    check(isstruct(fg.selection) && fg.selection.groupOrder == "descending" && all(arrayfun(@(q) isequal(q.selection, "default"), fg.panels)) ...
        && ~FE.defaultSelection.Value && FE.panelSameSel.Value && string(FA.Order.Value) == "descending" && app.FigurePreviewState == "drawn", ...
        'Apply to all panels makes the panel''s own selection the figure''s, every panel linked to it');
    FE.defaultSelection.Value = true;
    app.onFigureDefaultToggled();
    check(isequal(app.Config.Figures(1).selection, "default"), 'the figure''s selection back to the default');
end

if S.sec("5d.conttrials", "a continuous panel's Trials row: the Options rows reach the config, the traces are drawn")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onPanelSelected(3);
    offRows = shown(FE.contTrials) && ~shown(FE.heatRows) && FE.maxTrials.Enable == "off";
    FE.contTrials.Value = "faint";
    FE.maxTrials.Value = 4;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    o3 = app.Config.Figures(1).panels(3).options;
    check(offRows && o3.trials == "faint" && o3.maxTrials == 4 && FE.maxTrials.Enable == "on" && app.FigurePreviewState == "drawn" ...
        && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'trialTrace')) ...
        && size(app.FigurePreviewResult.panels(3).layers(1).R.data, 3) <= 4, ...
        'a continuous panel''s Trials row: faint, at most 4, reach the config; the preview draws the traces');
    FE.contTrials.Value = "off";
    FE.maxTrials.Value = Inf;
    app.onConfigChanged("figure");
end

if S.sec("5d.sigfilter", "a signal panel's Filter row: hidden on a raster, shown on a continuous panel; the Filter window on its filter, OK one undo step into options.filter, the preview read through it; Cancel; closed with another panel")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.selectTab(app.TabFigures);   % (run alone: the editor's rows are shown on the Figures tab only)
    app.onPanelSelected(1);   % the raster
    rasterHidden = ~shown(FE.filterText) && ~shown(FE.filterEdit);
    app.onPanelSelected(3);   % the continuous LFP panel (5d.layers)
    kf = app.SelectedFigure;
    p3 = app.Config.Figures(kf).panels(3);
    check(rasterHidden && p3.type == "continuous" && shown(FE.filterText) && shown(FE.filterEdit) ...
        && string(FE.filterText.Text) == "none" && ~p3.options.filter.enabled && string(FE.filterEdit.Text) == "Filter...", ...
        'the Filter row: hidden on a raster, shown on the continuous panel (none)');
    FE.filterEdit.ButtonPushedFcn(FE.filterEdit, []);
    dlg = app.PanelFilterWindow;
    src = app.Runner.source(app.ActiveIdx);
    check(isa(dlg, 'FilterDialog') && isempty(dlg.Signals) && app.editPanelFilter() == dlg && dlg.Picked == "none" ...
        && dlg.PreviewRate == src.signalFs.LFP && contains(string(dlg.Fig.Name), p3.id), ...
        'Filter... opens the window on the panel''s filter, drawn at the rate its LFP is read at; the same one while open');
    nUndo = numel(app.FigureHistory.Undo);
    dlg.pick("theta");
    dlg.setPhase("causal");
    dlg.ok();
    o3 = app.Config.Figures(kf).panels(3).options;
    check(o3.filter.enabled && o3.filter.name == "Theta" && o3.filter.phase == "causal" && string(FE.filterText.Text) == "Theta 4-8 Hz" ...
        && contains(string(FE.filterText.Tooltip), "causal") && isempty(app.PanelFilterWindow) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1, ...
        'OK: the filter into the panel''s options.filter, one undo step; the Filter row says it');
    app.refreshFigurePreview(Force=true);
    Rf = app.FigurePreviewResult.panels(3).layers(1).R;
    check(app.FigurePreviewState == "drawn" && isequal(Rf.filters, o3.filter), ...
        'the preview reads the panel''s LFP through it (its R.filters)');
    dlg = app.editPanelFilter();
    dlg.pick("beta");
    dlg.cancel();
    check(isequal(app.Config.Figures(kf).panels(3).options.filter, o3.filter), 'Cancel changes nothing');
    dlg = app.editPanelFilter();
    app.onPanelSelected(1);
    check(~dlg.isOpen() && isempty(app.PanelFilterWindow) && isequal(app.Config.Figures(kf).panels(3).options.filter, o3.filter), ...
        'another panel shown closes the window, as canceled');
    app.onPanelSelected(3);
    app.onUndoRedo("undo");
    check(~app.Config.Figures(kf).panels(3).options.filter.enabled && string(FE.filterText.Text) == "none", ...
        'Undo: the panel unfiltered again, the row says none');
end

if S.sec("5d.probepick", "the Probe... buttons beside the Channels rows: the window on the figure's pick and the active dataset's probe, clicks and OK one named undo step, Cancel; a fixed LFP layer's channels only, a shank picking its channels; AUX off; closed with another panel")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.selectTab(app.TabFigures);   % (run alone: the editor's rows are shown on the Figures tab only)
    app.onFigureSelected(1);
    if ~app.FigureSupers(1).Expanded; app.onFigureSuperToggled("figure"); end
    if ~secOf("observations").Expanded; app.onFigureSectionToggled("observations"); end
    kf = app.SelectedFigure;
    nUndo0 = numel(app.FigureHistory.Undo);
    src = app.Runner.source(app.ActiveIdx);
    nSites = numel(src.probe.chanMap);
    b = FE.probeButton.obsUnitChannels;
    check(app.Config.Figures(kf).observe.data == "units" && shown(b) && string(b.Text) == "Probe..." && b.Enable == "on" ...
        && isequal(b.UserData, FE.obsUnitChannels) && isequal(b.Parent, FE.obsUnitChannels.Parent) ...
        && all(isfield(FE.probeButton, {'obsChannels', 'layerUnitChannels', 'layerChannels', 'prbChannels'})), ...
        'a Probe... button at the right of On channels (and of every other Channels row)');
    b.ButtonPushedFcn(b, []);
    dlg = app.ProbePickWindow;
    check(isa(dlg, 'ProbePickDialog') && app.pickChannels("observe") == dlg && height(dlg.Picker.Sites) == nSites ...
        && isfield(dlg.Ctl, 'Shanks') && isempty(dlg.Channels) && isempty(dlg.Shanks) && contains(string(dlg.Ctl.Note.Text), src.name) ...
        && contains(string(dlg.Fig.Name), app.Config.Figures(kf).id) ...
        && contains(string(dlg.Ctl.Channels.Tooltip), "observe.units.channels"), ...
        'Probe... opens the window on the figure''s pick (all) and the active dataset''s probe; the same one while open');
    nUndo = numel(app.FigureHistory.Undo);
    dlg.click("site", 2);
    dlg.click("site", 3);
    dlg.click("site", 4);
    dlg.ok();
    u = app.Config.Figures(kf).observe.units;
    check(isequal(u.channels, 2:4) && isempty(u.shanks) && string(FE.obsUnitChannels.Value) == "2:4" && isempty(app.ProbePickWindow) ...
        && ~dlg.isOpen() && numel(app.FigureHistory.Undo) == nUndo + 1 && string(app.UndoMenu.Text) == "Undo On channels", ...
        'OK: the channels clicked into observe.units.channels and the row ("2:4"), one undo step named after the row');
    dlg = app.pickChannels("observe");
    dlg.click("shank", src.probe.kcoords(1));
    dlg.cancel();
    check(isempty(app.Config.Figures(kf).observe.units.shanks) && isequal(app.Config.Figures(kf).observe.units.channels, 2:4) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1, 'Cancel changes nothing');
    app.onUndoRedo("undo");
    check(isempty(app.Config.Figures(kf).observe.units.channels) && string(FE.obsUnitChannels.Value) == "", ...
        'Undo: every channel observed again, the row blank');
    % a fixed LFP layer: channels only, a click on the shank picks every channel of its sites
    app.onPanelSelected(3);   % the continuous LFP panel (5d.layers)
    app.onLayerSelected(1);
    FE.layerBinding.Value = "fixed";
    app.onConfigChanged("figure", FE.layerBinding);
    bL = FE.probeButton.layerChannels;
    check(shown(bL) && bL.Enable == "on" && ~shown(FE.probeButton.layerUnitChannels), ...
        'a fixed LFP layer: Probe... beside its Signal channels');
    bL.ButtonPushedFcn(bL, []);
    dlg = app.ProbePickWindow;
    check(isa(dlg, 'ProbePickDialog') && ~isfield(dlg.Ctl, 'Shanks') && dlg.Picker.ShankPick == "channels" ...
        && contains(string(dlg.Fig.Name), "layer") && contains(string(dlg.Ctl.Channels.Tooltip), "Script name: channels"), ...
        'the layer''s window picks channels only (a signal''s columns have no shank filter)');
    dlg.click("shank", src.probe.kcoords(1));   % the fixture's probe: one shank, all its sites
    dlg.click("site", 1);
    dlg.ok();
    L = app.Config.Figures(kf).panels(3).layers(1);
    check(isequal(L.channels, 2:nSites) && string(FE.layerChannels.Value) == "2:" + nSites && L.binding == "fixed", ...
        'a shank click picks all its channels, a site click drops one: the layer''s channels and its row');
    dlg = app.pickChannels("layer");
    app.onPanelSelected(1);
    check(~dlg.isOpen() && isempty(app.ProbePickWindow) && isequal(app.Config.Figures(kf).panels(3).layers(1).channels, 2:nSites), ...
        'another panel shown closes the window, as canceled');
    app.onPanelSelected(3);
    app.onLayerSelected(1);
    FE.layerSource.Value = "AUX";
    app.onConfigChanged("figure", FE.layerSource);
    check(app.Config.Figures(kf).panels(3).layers(1).source == "AUX" && bL.Enable == "off" && isempty(app.pickChannels("layer")), ...
        'AUX has no probe: its Probe... is off and opens nothing');
    while numel(app.FigureHistory.Undo) > nUndo0; app.onUndoRedo("undo"); end   % the figure as the section found it
    L = app.Config.Figures(kf).panels(3).layers(1);
    check(L.source == "LFP" && L.binding == "observation" && isempty(L.channels), 'Undo: the layer as it was');
end

if S.sec("5d.type", "a type change: the PSTH's bins, a heat map and its rows, back to a PSTH; a layer's binding")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onPanelSelected(2);
    openBins = FE.binMs.Enable == "on" && FE.histStyle.Enable == "on" && FE.binMs.Value == 10;
    FE.binMs.Value = 20;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    spec = app.Config.figureFor(1);
    check(openBins && app.Config.Figures(1).panels(2).options.bins.BinSec == 0.02 && spec.panels(2).options.bins.BinSec == 0.02 ...
        && app.FigurePreviewState == "drawn" && app.FigurePreviewResult.spec.panels(2).options.bins.BinSec == 0.02, ...
        'the PSTH''s bins row is its own: an edit reaches its options and the preview is computed again');
    FE.panelType.Value = "heatmap";
    app.onPanelTypeChanged();
    app.refreshFigurePreview(Force=true);
    p2 = app.Config.Figures(1).panels(2);
    check(p2.type == "heatmap" && isscalar(p2.layers) && p2.layers.source == "units" && p2.layers.binding == "fixed" ...
        && app.Config.figureFor(1).panels(2).options.bins.BinSec == 0.02 && isfield(p2.options, 'order') && shown(FE.group) && shown(FE.order) ...
        && contains(app.StatusBar.Text, "is now a heat map") && app.FigurePreviewState == "drawn", ...
        'a heat map now: its units layer kept but fixed, the PSTH''s bins kept, its own rows shown');
    Xs = app.FigureSearchIndex;
    iWave = find(arrayfun(@(e) ~isempty(e.Keys) && e.Keys(1) == "waveMode", Xs), 1);
    wentWave = app.gotoFigureRow(iWave, Focus=false);
    check(app.FigureSections([app.FigureSections.Name] == "waveform").Visible && shown(FE.waveNote) && ~shown(FE.waveMode) ...
        && contains(FE.waveNote.Text, "no waveform inset") && ~wentWave && contains(app.StatusBar.Text, "no waveform inset"), ...
        'a heat map of spikes shows the Waveform section with a note on why it draws no inset (the search says so too), no rows');
    itemRows = shown(FE.heatRows) && ~shown(FE.rasterSort) && FE.layerBinding.Enable == "off";
    FE.heatRows.Value = "trials";
    app.onConfigChanged("figure");
    trialShown = shown(FE.rasterSort) && shown(FE.rasterByGroup) && ~shown(FE.order) && ~shown(FE.group) && FE.layerBinding.Enable == "on";
    FE.layerBinding.Value = "observation";
    FE.rasterSortOrder.Value = "descending";
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    p2 = app.Config.Figures(1).panels(2);
    Rh = app.FigurePreviewResult.panels(2).layers(1).R;
    img = findall(app.FigurePreviewPanel, 'Tag', 'image');
    check(itemRows && trialShown && p2.options.rows == "trials" && p2.options.rasterSortOrder == "descending" ...
        && p2.layers(1).binding == "observation" && app.FigurePreviewState == "drawn" && isfield(Rh, 'trialMatrix') ...
        && isscalar(img) && size(img.CData, 1) == height(app.FigurePreviewResult.epochs), ...
        'a heat map''s Rows "trials": the raster sort rows show (not the row order or group), its layer may follow the unit; one row per epoch drawn');
    FE.heatRows.Value = "items";
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).panels(2).layers(1).binding == "fixed" && app.Config.Figures(1).panels(2).options.rows == "items", ...
        'back to its units as rows, the layer is fixed again');
    FE.panelType.Value = "psth";
    app.onPanelTypeChanged();
    backFollows = app.Config.Figures(1).panels(2).layers(1).binding == "observation" ...
        && contains(app.StatusBar.Text, "now follows the observation") && string(FE.layerBinding.Value) == "observation";
    FE.layerBinding.Value = "observation";
    app.onConfigChanged("figure");
    check(backFollows && app.Config.Figures(1).panels(2).type == "psth" && app.Config.Figures(1).panels(2).layers(1).binding == "observation", ...
        'back to a PSTH, its layer follows the unit again by itself (the heat map could only fix it), and the status bar says so');
    Tobs = app.FigureObservations;
    obsId = Tobs.unitId(app.FigureObservationDropDown.Value);
    FE.layerBinding.Value = "fixed";
    FE.layerBinding.ValueChangedFcn(FE.layerBinding, struct('Value', "fixed", 'PreviousValue', "observation"));
    app.refreshFigurePreview(Force=true);
    L2 = app.Config.Figures(1).panels(2).layers(1);
    check(L2.binding == "fixed" && isequal(L2.units.ids, obsId) && string(FE.layerIds.Value) == string(obsId) ...
        && startsWith(app.StatusBar.Text, "Fixed to unit " + obsId) && app.FigurePreviewState == "drawn", ...
        sprintf('Binding Fixed on the PSTH''s units layer keeps the observed unit: ids = %d', obsId));
    FE.layerBinding.Value = "observation";
    FE.layerBinding.ValueChangedFcn(FE.layerBinding, struct('Value', "observation", 'PreviousValue', "fixed"));
    L2 = app.Config.Figures(1).panels(2).layers(1);
    check(L2.binding == "observation" && isequal(L2.units.ids, obsId), 'following again, the layer keeps the ids as they are');
    FE.layerIds.Value = '';
    app.onConfigChanged("figure");
end

if S.sec("5d.applyall", "Apply to all panels in the Analysis, Display and Axes headers (each copies only its own rows), Re-link all panels (Panel alignment)")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    cfgAll = app.gatherConfig();
    app.onNewPanel(Type="heatmap", Where="right");   % a heat map beside the raster, PSTH and continuous panels
    app.onPanelSelected(2);   % the PSTH
    FE.binMs.Value = 20;
    FE.waveMode.Value = "mean";
    FE.baselineMode.Value = "zscore";
    FE.stack.Value = "groups";
    FE.panelXSide.Value = "top";
    FE.panelYSide.Value = "right";
    app.onConfigChanged("figure");
    fg0 = app.Config.Figures(1);
    ids = [fg0.panels.id];
    iR = find([fg0.panels.type] == "raster");
    iC = find([fg0.panels.type] == "continuous");
    iH = find([fg0.panels.type] == "heatmap");
    sides = @(fg) [string({fg.panels.xSide}); string({fg.panels.ySide})];
    sides0 = sides(fg0);
    appliable = all([FE.optApplyAll.Enable FE.dispApplyAll.Enable FE.axesApplyAll.Enable] == "on") && FE.alignRelinkAll.Enable == "off" ...
        && FE.optApplyAll.Parent == secOf("analysis").HeaderGrid ...
        && FE.dispApplyAll.Parent == secOf("display").HeaderGrid && FE.axesApplyAll.Parent == secOf("axes").HeaderGrid ...
        && ~any(arrayfun(@(e) any(e.Keys == "optApplyAll"), app.FigureSearchIndex));   % own options are no alignment to re-link; no row of its own now
    % Analysis: the bins and the baseline go to the heat map, which takes both; the continuous panel keeps its baseline; no stack, no inset, no side
    FE.optApplyAll.ButtonPushedFcn(FE.optApplyAll, []);
    fgA = app.Config.Figures(1);
    stA = string(app.StatusBar.Text);
    undoA = string(app.UndoMenu.Text);
    check(appliable && fgA.panels(iH).options.bins.BinSec == 0.02 && fgA.panels(iH).options.baseline.Mode == "zscore" ...
        && fgA.panels(iC).options.baseline.Mode == "none" && fgA.panels(iH).options.stack == fg0.panels(iH).options.stack ...
        && isequaln(fgA.panels(iR).options, fg0.panels(iR).options) && isequal(sides(fgA), sides0) ...
        && contains(stA, ids(iC) + " kept their own baseline") && contains(stA, """zscore""") && undoA == "Undo Apply Analysis to all panels" ...
        && FE.alignRelinkAll.Enable == "off", ...
        sprintf('Analysis > Apply to all panels: the PSTH''s bins and baseline go to the heat map; the continuous panel keeps its baseline (no zscore there); no stack, inset or axis side moves; one undo step "%s" (%s)', undoA, stA));
    app.onUndoRedo("undo");
    % Display: the stack and the inset; no bins, no baseline, no side
    FE.dispApplyAll.ButtonPushedFcn(FE.dispApplyAll, []);
    fgD = app.Config.Figures(1);
    stD = string(app.StatusBar.Text);
    undoD = string(app.UndoMenu.Text);
    check(fgD.panels(iH).options.stack == "groups" && fgD.panels(iR).options.waveform.mode == "mean" ...
        && fgD.panels(iH).options.bins.BinSec == fg0.panels(iH).options.bins.BinSec && fgD.panels(iH).options.baseline.Mode == "none" ...
        && fgD.panels(iC).options.baseline.Mode == "none" && isequal(sides(fgD), sides0) && undoD == "Undo Apply Display to all panels", ...
        sprintf('Display > Apply to all panels: the PSTH''s stack goes to the heat map and its waveform inset to the raster; no bins, baseline or axis side moves (%s)', stD));
    FE.dispApplyAll.ButtonPushedFcn(FE.dispApplyAll, []);   % again: nothing left to copy
    check(contains(string(app.StatusBar.Text), "already") && string(app.UndoMenu.Text) == undoD, ...
        'Display applied once more: the other panels have the PSTH''s Display settings already, no new undo step');
    app.onUndoRedo("undo");
    % Axes: the sides to every panel; no option
    FE.axesApplyAll.ButtonPushedFcn(FE.axesApplyAll, []);
    fgX = app.Config.Figures(1);
    undoX = string(app.UndoMenu.Text);
    sX = sides(fgX);
    check(all(sX(1, :) == "top") && all(sX(2, :) == "right") && isequaln(fgX.panels(iH).options, fg0.panels(iH).options) ...
        && isequaln(fgX.panels(iR).options, fg0.panels(iR).options) && undoX == "Undo Apply Axes to all panels", ...
        'Axes > Apply to all panels: the PSTH''s X axis and Y axis sides go to every panel; no option moves');
    app.applyConfig(cfgAll);
    app.onPanelSelected(2);
    check(numel(app.Config.Figures(1).panels) == 3 && FE.optApplyAll.Enable == "on", 'the figure as the section found it');
    % a trial distribution keeps its series when the grouping offered is what its categories are already: the status bar says so
    app.onAddFigure("trialDist");
    app.onNewPanel(Type="trialHist", Where="right");
    cfgS = app.Config;
    cfgS.Figures(end).panels(2).options.series = "groups";   % the distribution's categories ("groups")
    app.changeFigures(cfgS, "Histogram series by group");
    app.onPanelSelected(2);
    idD = app.Config.Figures(end).panels(1).id;
    FE.optApplyAll.ButtonPushedFcn(FE.optApplyAll, []);
    check(app.Config.Figures(end).panels(1).options.series == "layer" && contains(string(app.StatusBar.Text), idD + " kept their own series"), ...
        sprintf('Analysis > Apply to all panels names the trial distribution that kept its series (%s)', string(app.StatusBar.Text)));
    app.onRemoveFigure();
    app.onFigureSelected(1);
    app.onPanelSelected(2);
    app.onFigureSectionToggled("palign");
    app.onFigureSectionToggled("analysis");
    app.onKeyPress(pressed('5', {'control'}));
    toPalign = app.FigureSections([app.FigureSections.Name] == "palign").Expanded;
    app.onKeyPress(pressed('7', {'control'}));
    check(toPalign && app.FigureSections([app.FigureSections.Name] == "analysis").Expanded, 'Ctrl+5 goes to Panel alignment, Ctrl+7 to Analysis');
end

if S.sec("5d.multi", "several panels selected with Shift+click: each outlined, the Panel header and a banner say so, the editor shows the rows they share, an edit goes to each one that takes it (one undo step), Remove panels; Escape, Ctrl+Click, a step, Arrange and the search")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % a Ctrl key an earlier section pressed (5d.keys, 5d.search), let go: an edit stays with its panels
    app.FigureHistory = FigureEditHistory();   % the steps counted below start here (the sections before may have filled its Depth, 100)
    rowShown = @(key) any(arrayfun(@(sc) any(cellfun(@(kk) any(kk == key), sc.Keys) & sc.Shown), app.FigureSections));
    secShown = @(name) app.FigureSections([app.FigureSections.Name] == name).Visible;
    fid = app.Config.Figures(1).id;
    app.FigurePanelExtra = strings(1, 0);
    app.onPanelSelected(2);   % psth_1
    app.refreshFigurePreview(Force=true);   % the outlines are read from the preview drawn
    P = app.FigurePreviewPanel;
    hdr = app.FigureSupers([app.FigureSupers.Name] == "panel").Header;
    dark = hdr.BackgroundColor;
    [~, nm1] = markBox(P);
    app.onFigurePanelClicked(fid, "raster_1", false, false, true);   % Shift+Click on the raster in the preview
    [~, nm] = markBox(P);
    pid = @() app.Config.Figures(1).panels(app.SelectedPanel).id;
    check(nm1 == 4 && pid() == "raster_1" && isequal(app.FigurePanelExtra, "psth_1") && nm == 8 ...
        && contains(hdr.Text, "2 SELECTED: raster_1, psth_1") && isequal(hdr.BackgroundColor, EphysFigGenApp.SelectionColor) ...
        && rowShown("multiNote") && contains(string(FE.multiNote.Text), "2 panels selected: raster_1, psth_1") ...
        && contains(string(app.StatusBar.Text), "2 panels selected") && contains(string(FE.selPanel.Text), "2 panels: raster_1, psth_1") ...
        && app.FigureSections([app.FigureSections.Name] == "panel").Title == "2 selected panels", ...
        sprintf('Shift+Click on raster_1 with psth_1 selected: both selected (raster_1 shown), both outlined (%d strips), the Panel header blue and naming them, the banner, the section title and the status bar say so', nm));
    check(rowShown("panelTitle") && rowShown("panelYLabel") && rowShown("onsetLine") && rowShown("maskAfterStop") ...
        && ~rowShown("panelType") && ~rowShown("binMs") && ~rowShown("yTicks") && ~rowShown("rectXY") ...
        && ~secShown("layers") && ~secShown("annotations") && secShown("palign") ...
        && all([FE.optApplyAll.Enable FE.dispApplyAll.Enable FE.axesApplyAll.Enable] == "off") ...
        && FE.removePanel.Text == "Remove 2 panels" && FE.sendBack.Enable == "off" && FE.bringForward.Enable == "off", ...
        'the editor shows the rows a raster and a PSTH share (title, axis labels, onset line, mask after the stop), not one''s own (type, bins, y ticks, place, layers, annotations), and the Apply to all panels buttons off');
    check(secOf("analysis").Title == "Analysis the 2 panels share" && secOf("display").Title == "Display the 2 panels share" ...
        && secOf("axes").Title == "Axes" && secOf("waveform").Title == "Waveform inset on 2 panels", ...
        'with a raster and a PSTH selected the Analysis and Display titles say they hold what the 2 panels share, Axes does not name a type, the Waveform section counts the panels (a mixed pair)');
    % an edit goes to both, one undo step each
    p0 = app.Config.Figures(1).panels;
    nUndo = numel(app.FigureHistory.Undo);
    FE.onsetLine.Value = "groups";
    app.onConfigChanged("figure", FE.onsetLine);
    pp = app.Config.Figures(1).panels;
    st1 = string(app.StatusBar.Text);
    went = pp(1).options.onsetLine == "groups" && pp(2).options.onsetLine == "groups" && isequaln(pp(3), p0(3)) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1 && endsWith(app.FigureHistory.undoLabel(), "(2 panels)") ...
        && contains(st1, "went to raster_1, psth_1");
    why = string(sprintf('onset lines %s, %s; continuous kept %d; steps %d; undo "%s"; status "%s"', pp(1).options.onsetLine, ...
        pp(2).options.onsetLine, isequaln(pp(3), p0(3)), numel(app.FigureHistory.Undo) - nUndo, app.FigureHistory.undoLabel(), st1));
    FE.panelYLabel.Value = 'Trials, {Line}';
    app.onConfigChanged("figure", FE.panelYLabel);
    pp = app.Config.Figures(1).panels;
    labeled = pp(1).yLabel == "Trials, {Line}" && pp(2).yLabel == "Trials, {Line}" && pp(3).yLabel == p0(3).yLabel;
    why = why + string(sprintf('; Y labels "%s", "%s"', pp(1).yLabel, pp(2).yLabel));
    app.onUndoRedo("undo");
    app.onUndoRedo("undo");
    back = isequaln(app.Config.Figures(1).panels, p0);
    check(went && labeled && back && isequal(app.FigurePanelExtra, "psth_1"), ...
        sprintf(['the onset line, then the Y label, edited: each goes to both panels selected ("... (2 panels)", one undo ' ...
        'step), the continuous panel keeps its own; two Undos put both back, the selection kept (%s; back %d; extra "%s")'], ...
        why, back, strjoin(app.FigurePanelExtra, ",")));
    % a third panel: only what all three share; out again with Shift+Click
    app.onFigurePanelClicked(fid, "continuous_1", false, false, true);
    [~, nm] = markBox(P);
    three = pid() == "continuous_1" && isequal(app.FigurePanelExtra, ["psth_1" "raster_1"]) && nm == 12 ...
        && FE.removePanel.Text == "Remove 3 panels" && ~rowShown("onsetLine") && ~rowShown("baselineMode") && rowShown("panelTitle");
    app.onFigurePanelClicked(fid, "raster_1", false, false, true);   % out
    two = pid() == "continuous_1" && isequal(app.FigurePanelExtra, "psth_1") && rowShown("baselineMode");
    app.onFigurePanelClicked(fid, "continuous_1", false, false, true);   % the shown one out: the one added last is shown
    check(three && two && pid() == "psth_1" && isempty(app.FigurePanelExtra) && ~rowShown("multiNote") && secShown("layers"), ...
        'Shift+Click a third panel (12 strips; the rows all three share: no onset line or baseline); Shift+Click takes raster_1 out, then the shown continuous_1: psth_1 alone, every row of its own back');
    % a value a panel's type does not take: it keeps its own
    app.onFigurePanelClicked(fid, "continuous_1", false, false, true);
    app.onFigurePanelClicked(fid, "psth_1", false, false, true);   % psth_1 out: continuous_1 alone
    app.onFigurePanelClicked(fid, "psth_1", false, false, true);   % psth_1 in again, shown
    shownPsth = pid() == "psth_1" && isequal(app.FigurePanelExtra, "continuous_1");
    p0 = app.Config.Figures(1).panels;
    FE.baselineMode.Value = "zscore";
    app.onConfigChanged("figure", FE.baselineMode);
    pp = app.Config.Figures(1).panels;
    st = string(app.StatusBar.Text);
    app.onUndoRedo("undo");
    check(shownPsth && pp(2).options.baseline.Mode == "zscore" && isequaln(pp(3).options.baseline, p0(3).options.baseline) ...
        && contains(st, "continuous_1 kept its own") && isequaln(app.Config.Figures(1).panels, p0), ...
        sprintf('the PSTH''s z-score baseline goes to it alone: the continuous panel keeps its own, and the status bar says so ("%s")', st));
    % the search names why a row is hidden
    X = app.FigureSearchIndex;
    ib = find(arrayfun(@(e) any(e.Keys == "panelType"), X), 1);
    app.gotoFigureRow(ib);
    check(contains(string(app.StatusBar.Text), "hidden while 2 panels are selected"), ...
        "the search's Type row: hidden while two panels are selected, and the status bar says why (" + string(app.StatusBar.Text) + ")");
    % Escape, Ctrl+Click and a step select one panel alone
    app.onKeyPress(pressed('escape', {}));
    [~, nm] = markBox(P);
    esc = isempty(app.FigurePanelExtra) && pid() == "psth_1" && nm == 4 && isequal(hdr.BackgroundColor, dark) ...
        && ~rowShown("multiNote") && rowShown("panelType") && FE.removePanel.Text == "Remove panel";
    app.onFigurePanelClicked(fid, "raster_1", false, false, true);
    app.onFigurePanelClicked(fid, "psth_1", true, false);   % Ctrl+Click
    ctrlAlone = isempty(app.FigurePanelExtra) && pid() == "psth_1";
    app.onFigurePanelClicked(fid, "raster_1", false, false, true);
    app.onKeyPress(pressed('rightbracket', {'control'}));
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % (no Ctrl left held: an edit stays with its figure)
    stepAlone = isempty(app.FigurePanelExtra) && pid() == "psth_1";
    check(esc && ctrlAlone && stepAlone, ...
        'Escape keeps the shown panel alone (one outline, the header dark, its own rows back); so do a Ctrl+Click on one and Ctrl+]');
    % a Ctrl+Click select fills the panel's rows alone: nothing computed or drawn again (applyFigureEditor Scope "panel")
    busy0 = app.FigurePreviewBusyCount;
    ax0 = findall(app.FigurePreviewPanel, 'Type', 'axes');
    tSel = tic;
    app.onFigurePanelClicked(fid, "raster_1", true, false);   % Ctrl+Click on the raster
    drawnow;
    tSel = toc(tSel);
    ax1 = findall(app.FigurePreviewPanel, 'Type', 'axes');
    rp = app.Config.Figures(1).panels(app.SelectedPanel);
    check(pid() == "raster_1" && app.FigurePreviewBusyCount == busy0 && isequal(ax0, ax1) && string(FE.panelType.Value) == "raster" ...
        && string(FE.panelTitle.Value) == rp.title && startsWith(string(FE.selPanel.Text), "raster_1") && secShown("layers"), ...
        sprintf(['a Ctrl+Click on raster_1 selects it with nothing drawn again (the busy card shown %d times more, the same %d ' ...
        'axes: %d) and the panel''s rows show it (type "%s", selected "%s"; %.2f s with the drawnow)'], app.FigurePreviewBusyCount - busy0, ...
        numel(ax0), isequal(ax0, ax1), string(FE.panelType.Value), string(FE.selPanel.Text), tSel));
    app.onPanelSelected(2);   % the PSTH again, as before
    % Arrange shares the selection; Remove panels removes them all
    app.onFigurePanelClicked(fid, "raster_1", false, false, true);
    arrangeToggle(app, true);
    blue = [0.05 0.45 0.95];
    wA = arrangeBox(app, "raster_1"); wB = arrangeBox(app, "psth_1");
    boxes = ~isempty(wA) && ~isempty(wB) && isequal(wA.Color, blue) && isequal(wB.Color, blue) && FE.setCorners.Enable == "off";
    arrangeToggle(app, false);
    kept = isequal(app.FigurePanelExtra, "psth_1");
    nP = numel(app.Config.Figures(1).panels);
    FE.removePanel.ButtonPushedFcn(FE.removePanel, []);
    removed = numel(app.Config.Figures(1).panels) == nP - 2 && app.FigureHistory.undoLabel() == "Remove panels" && isempty(app.FigurePanelExtra);
    app.onUndoRedo("undo");
    check(boxes && kept && removed && numel(app.Config.Figures(1).panels) == nP, ...
        'Arrange on: both boxes blue (Set corners off); Arrange off keeps the selection; Remove 2 panels removes both, one undo step "Remove panels", undone as one');
    app.FigurePanelExtra = strings(1, 0);
    app.onPanelSelected(2);   % the PSTH, as 5d.applyall leaves it
end

if S.sec("5d.look", "the gather / apply round trip, a remembered look and Forget, data tips")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onPanelSelected(2);   % the PSTH, as 5d.applyall leaves it
    s1 = app.gatherConfig();
    app.applyConfig(s1);
    s2 = app.gatherConfig();
    check(isequaln(s1.Figures, s2.Figures) && s1.isequalConfig(s2) && app.SelectedFigure == 1 && app.SelectedPanel == 2, ...
        'gatherConfig -> applyConfig -> gatherConfig keeps the figure and the panel picked');
    app.refreshFigurePreview(Force=true);
    ctx = getappdata(app.FigurePreviewPanel, PlotAesthetics.ContextKey);
    figLook = struct('role', "rateFill", 'group', "", 'property', "FaceAlpha", 'value', 0.4);
    ctx.onRemember(figLook);
    check(isstruct(ctx) && ctx.kind == "figure" && ctx.id == app.Config.Figures(1).id && isscalar(app.Config.Figures(1).aesthetics) ...
        && app.Config.Figures(1).aesthetics.value == 0.4 && isequal(app.Runner.Config.Figures(1).aesthetics, app.Config.Figures(1).aesthetics) ...
        && startsWith(string(FE.looksText.Text), "1 remembered") && FE.looksForget.Enable == "on", ...
        'the figure preview is editable (right-click); rules remembered for the figure go into the config (rememberFigureAesthetics)');
    dA = app.onEditAesthetics();   % the Edit aesthetics... button, right of Favorites
    okA = isa(dA, 'PlotAestheticsDialog') && isvalid(dA) && isvalid(dA.Fig) && startsWith(string(dA.Fig.Name), "Figure aesthetics");
    rowA = table();
    if okA; rowA = dA.Components(dA.Selected, :); end
    check(okA && contains(func2str(app.EditAestheticsButton.ButtonPushedFcn), "onEditAesthetics") ...
        && rowA.TileName == app.Config.Figures(1).panels(2).id && ismember(rowA.Role, ["axes" "rasterAxes"]), ...
        'Edit aesthetics... opens the aesthetics editor on the preview without a right-click, the selected panel''s axes picked');
    if isa(dA, 'PlotAestheticsDialog') && isvalid(dA); dA.cancel(); end
    tipParts = findall(app.FigurePreviewPanel, '-function', @(o) isappdata(o, FigureDataTips.InfoKey));
    arrayfun(@PlotAesthetics.fillMenu, findall(app.Fig, 'Type', 'uicontextmenu', 'Tag', PlotAesthetics.MenuTag));   % (made when each opens)
    tipItems = findall(app.Fig, 'Tag', FigureDataTips.MenuTag);
    tipMenu = findobj(app.DesignMenu.Children, 'flat', 'Tag', 'DataTipFieldsMenu');
    dlg0 = findall(groot, 'Type', 'figure', 'Name', 'Data tip fields');
    if isscalar(tipMenu); tipMenu.MenuSelectedFcn(tipMenu, []); end
    dlg = setdiff(findall(groot, 'Type', 'figure', 'Name', 'Data tip fields'), dlg0);
    check(~isempty(tipParts) && ~isempty(tipItems) && isscalar(tipMenu) && isscalar(dlg) && numel(findall(dlg, 'Type', 'uicheckbox')) == height(FigureDataTips.fields()), ...
        sprintf(['the figure preview has data tips (%d parts) and "Data tip fields..." on its right-click menus; the Design menu''s ' ...
        'Data tip fields... opens the dialog, a check box per field'], numel(tipParts)));
    delete(dlg);
    FE.looksForget.ButtonPushedFcn(FE.looksForget, []);
    check(isempty(app.Config.Figures(1).aesthetics) && FE.looksForget.Enable == "off" && app.FigurePreviewState == "drawn", ...
        'Forget drops them and redraws the preview without them');
    % the Style section's Legend row: Show, place, orientation and Box in one row, the last three enabled while Show is ticked
    check(FE.legend.Text == "Show" && FE.legend.Parent == FE.legendLoc.Parent && FE.legendLoc.Parent == FE.legendOrient.Parent ...
        && FE.legendOrient.Parent == FE.legendBox.Parent && FE.showStop.Parent ~= FE.legend.Parent && FE.grid.Parent ~= FE.legend.Parent ...
        && FE.grid.Text == "Grid lines", ...
        'the Style section''s Legend row holds Show, the place, the orientation and Box; Marks and Grid are rows of their own');
    wasOn = FE.legend.Value;
    FE.legend.Value = false;
    FE.legend.ValueChangedFcn(FE.legend, []);
    legendOff = ~app.Config.Figures(1).style.Legend && all(arrayfun(@(c) c.Enable == "off", [FE.legendLoc FE.legendOrient FE.legendBox]));
    FE.legend.Value = true;
    FE.legend.ValueChangedFcn(FE.legend, []);
    check(legendOff && app.Config.Figures(1).style.Legend && all(arrayfun(@(c) c.Enable == "on", [FE.legendLoc FE.legendOrient FE.legendBox])), ...
        'Show unticked turns the legend''s place, orientation and Box off; ticked, on');
    FE.legend.Value = wasOn;
    FE.legend.ValueChangedFcn(FE.legend, []);
end

if S.sec("5d.otherconfig", "another config opened; sizes the spinners cannot show")
    app.refreshFigurePreview(Force=true);   % drawn, so that another config opened is seen to drop the drawing
    cfgA = app.gatherConfig();
    saved0 = app.SavedConfigStruct;
    other = EphysAnalysisConfig();
    other = other.addFigure("continuous", Id="figure_1");
    cfgB = cfgA;
    cfgB.Figures = other.Figures;
    app.FigureAutoSlider.Value = 0;
    app.applyConfig(cfgB, MarkSaved=true);
    check(app.FigurePreviewState == "stale" && isempty(app.FigurePreviewResult) && isempty(figAxes()) ...
        && ~isappdata(app.FigurePreviewPanel, PlotAesthetics.ContextKey), ...
        'another config opened: the last config''s drawing and its look editor are dropped; the preview is Out of date');
    app.FigureAutoSlider.Value = 1;
    app.applyConfig(cfgA);
    app.SavedConfigStruct = saved0;
    app.updateTitle();
    rect0 = app.Config.Figures(1).panels(1).rect;
    cfgC = app.gatherConfig();
    cfgC.Figures(1).panels(1).rect = [0.0001234 0.5 0.9876543 0.5];   % finer than the fields show
    app.applyConfig(cfgC);
    app.onPanelSelected(1);
    name0 = app.ConfigNameField.Value;
    app.ConfigNameField.Value = [name0 ' (2)'];
    app.onConfigChanged("name");
    FE.panelTitle.Value = 'kept';
    FE.panelTitle.ValueChangedFcn(FE.panelTitle, []);   % a figure edit: the editor gathered
    check(isequal(app.Config.Figures(1).panels(1).rect, [0.0001234 0.5 0.9876543 0.5]) && FE.rectX.Value == 0, ...
        'a rect finer than the fields show survives an edit of the figure elsewhere (the fields round it; written only when edited)');
    app.ConfigNameField.Value = name0;
    cfgC = app.gatherConfig();
    cfgC.Figures(1).panels(1).rect = rect0;
    cfgC.Figures(1).panels(1).title = "";
    app.applyConfig(cfgC);
    app.refreshFigurePreview(Force=true);
end

if S.sec("5d.quick", "a panel removed, Undo, Bring forward: the preview settles from the cache with no busy card, the other panels kept (Auto always, between, off); a removal that changes the epochs computes")
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    cfgQ = app.gatherConfig();   % put back at the end
    app.FigurePanelExtra = strings(1, 0);
    app.FigureAutoSlider.Value = 1;   % always
    app.refreshFigurePreview(Force=true);   % drawn, its data in the runner's cache
    idsQ = [app.Config.Figures(1).panels.id];
    goQ = idsQ(end);   % continuous_1, as 5d.layers leaves it
    stayQ = idsQ(1:end-1);
    axesOf = @(ids) panelAxesOf(app.FigurePreviewPanel, ids);
    hasAxes = @(id) any(arrayfun(@(a) isappdata(a, 'FigurePanel') && string(getappdata(a, 'FigurePanel')) == id, ...
        findall(app.FigurePreviewPanel, 'Type', 'axes')));
    ax0 = axesOf(stayQ);
    axGo = findPanelAxes(app.FigurePreviewPanel, goQ);
    n0 = app.FigurePreviewBusyCount;
    app.onPanelSelected(numel(idsQ));
    app.onRemovePanel();
    check(app.FigurePreviewState == "drawn" && ~isvalid(axGo) && ~hasAxes(goQ) && all(isvalid(ax0)) && isequal(axesOf(stayQ), ax0) ...
        && app.FigurePreviewBusyCount == n0 && numel(figAxes()) == numel(stayQ), ...
        sprintf('Remove panel (Auto always): %s goes, the preview Drawn (%s) with the other panels'' axes kept (no busy card: %d shown)', ...
        goQ, app.FigurePreviewState, app.FigurePreviewBusyCount - n0));
    app.onUndoRedo("undo");
    check(app.FigurePreviewState == "drawn" && hasAxes(goQ) && isequal(axesOf(stayQ), ax0) && app.FigurePreviewBusyCount == n0 ...
        && isequal([app.Config.Figures(1).panels.id], idsQ), ...
        sprintf('Undo brings %s back, drawn from the cache: the others kept, no busy card (%d shown)', goQ, app.FigurePreviewBusyCount - n0));
    app.onPanelSelected(1);
    app.onPanelOrder(1);   % Bring forward: the first panel drawn after the second
    check(isequal([app.Config.Figures(1).panels.id], idsQ([2 1 3:end])) && app.FigurePreviewState == "drawn" ...
        && isequal(axesOf(stayQ), ax0) && app.FigurePreviewBusyCount == n0, ...
        'Bring forward restacks the preview: Drawn, every panel kept, no busy card');
    app.onUndoRedo("undo");
    % Auto off: the panel goes from the preview at once, the rest Out of date
    app.FigureAutoSlider.Value = 0;
    axGo = findPanelAxes(app.FigurePreviewPanel, goQ);
    app.onPanelSelected(numel(idsQ));
    app.onRemovePanel();
    check(~isvalid(axGo) && ~hasAxes(goQ) && all(isvalid(ax0)) && app.FigurePreviewState == "stale" ...
        && string(app.FigurePreviewBadge.Text.Text) == "Out of date" && app.FigurePreviewBusyCount == n0, ...
        sprintf('Remove panel with Auto off: %s goes from the preview at once, the rest Out of date (%s), no busy card', goQ, app.FigurePreviewState));
    app.onUndoRedo("undo");
    % Auto between: a limit over the drawing's time, under the compute's and the drawing's (a data edit waits)
    app.FigureAutoSlider.Value = 1;
    app.refreshFigurePreview(Force=true);   % the times kept, the panels drawn again
    ax0 = axesOf(stayQ);
    axGo = findPanelAxes(app.FigurePreviewPanel, goQ);
    C = app.FigurePreviewCost;
    C.compute = max(C.compute, 4 * C.draw + 1);   % a slow compute (the fixture's is quick)
    app.FigurePreviewCost = C;
    L = C.draw + C.compute / 2;
    app.FigureAutoSlider.Value = L / (L + app.AutoRedrawScale);   % autoRedrawLimit: AutoRedrawScale * t / (1 - t) = L
    n0 = app.FigurePreviewBusyCount;
    app.onPanelSelected(numel(idsQ));
    app.onRemovePanel();
    check(app.FigurePreviewState == "drawn" && ~isvalid(axGo) && isequal(axesOf(stayQ), ax0) && app.FigurePreviewBusyCount == n0 ...
        && isequaln(app.FigurePreviewCost, C), ...
        sprintf(['Remove panel, Auto under %.2g s (the drawing %.2g s, with the compute %.2g s): settled all the same, every panel kept ' ...
        '(%s, no busy card: %d shown), the times kept left as they were'], L, C.draw, C.draw + C.compute, app.FigurePreviewState, ...
        app.FigurePreviewBusyCount - n0));
    app.onUndoRedo("undo");
    % a removal that changes the figure's epochs (the panel widened the baseline hull: figureEpochPlan) computes, with the card
    app.FigureAutoSlider.Value = 1;
    cfgW = app.gatherConfig();   % baselines no preview computed before: the epochs after the removal are not in the cache
    jP = find([cfgW.Figures(1).panels.type] == "psth", 1);
    cfgW.Figures(1).panels(jP).options.baseline.Mode = "subtract";
    cfgW.Figures(1).panels(jP).options.baseline.Window = [-0.35 0];
    cfgW.Figures(1).panels(end).options.baseline.Mode = "subtract";
    cfgW.Figures(1).panels(end).options.baseline.Window = [-0.45 0];
    app.applyConfig(cfgW);
    app.refreshFigurePreview(Force=true);
    n0 = app.FigurePreviewBusyCount;
    app.onPanelSelected(numel(idsQ));
    app.onRemovePanel();
    check(app.FigurePreviewState == "drawn" && ~hasAxes(goQ) && app.FigurePreviewBusyCount == n0 + 1, ...
        sprintf('Remove panel whose baseline widened the epochs: computed with the busy card (%d shown), Drawn (%s)', ...
        app.FigurePreviewBusyCount - n0, app.FigurePreviewState));
    app.applyConfig(cfgQ);
    app.refreshFigurePreview(Force=true);
end

if S.sec("5d.remove", "Remove panel, Duplicate, Remove")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onPanelSelected(3);
    app.onRemovePanel();
    app.refreshFigurePreview(Force=true);
    fg = app.Config.Figures(1);
    check(numel(fg.panels) == 2 && app.SelectedPanel == 2 && rectIs(fg.panels(2).rect, [0 0.25 1 0.25]) ...
        && rectIs(EphysAnalysisConfig.freeRect(fg), [0 0 1 0.25]) && contains(app.StatusBar.Text, "Removed continuous_1.") ...
        && app.FigureHistory.undoLabel() == "Remove panel", ...
        'Remove panel takes the continuous panel away; psth_1 keeps its place, the space left free; one step, Remove panel');
    check(numel(figAxes()) == 2 && app.FigurePreviewState == "drawn", 'the preview draws the two panels left');
    cfgR = app.gatherConfig();
    cfgR.Figures(1).panels(2).rect = [0 0 1 0.5];   % psth_1 back to the template's place, flush under the raster
    app.applyConfig(cfgR);
    app.onDuplicateFigure();
    check(numel(app.Config.Figures) == 2 && app.Config.Figures(1).id == "Raster+PSTH units" && app.Config.Figures(2).id == "Raster+PSTH units (2)" ...
        && app.SelectedFigure == 2 && isequaln(rmfield(app.Config.Figures(2), 'id'), rmfield(app.Config.Figures(1), 'id')) ...
        && string(FE.id.Value) == "Raster+PSTH units (2)", ...
        'Duplicate copies the figure as "Raster+PSTH units (2)" (the id followed the panel removed), right after it, and selects the copy');
    app.onRemoveFigure();
    check(isscalar(app.Config.Figures) && app.SelectedFigure == 1 && string(FE.id.Value) == "Raster+PSTH units", 'Remove takes the copy away');
    app.onAddFigure("blank");   % a figure after the one to duplicate: Undo must not land on it
    app.onFigureSelected(1);
    app.onDuplicateFigure();
    check(numel(app.Config.Figures) == 3 && app.SelectedFigure == 2, 'Duplicate of the first of two figures puts the copy second and selects it');
    app.onUndoRedo("undo");
    check(numel(app.Config.Figures) == 2 && app.SelectedFigure == 1 && string(FE.id.Value) == "Raster+PSTH units", ...
        'Undo of Duplicate selects the original figure, not the one after it');
    app.onUndoRedo("redo");
    check(numel(app.Config.Figures) == 3 && app.SelectedFigure == 2 && string(FE.id.Value) == "Raster+PSTH units (2)", 'Redo of Duplicate selects the copy');
    app.onRemoveFigure();
    app.onRemoveFigure();   % the copy, then the blank figure: the section's figure alone again
    check(isscalar(app.Config.Figures) && app.SelectedFigure == 1, 'the extra figures taken away');
end

if S.sec("5d.arrange", "the panels' places on a blank figure: New panel by Where (the first fills the page, below / above / right / left, the free space, a rect), Remove, the rect's fields in each unit (typed, refused, kept on the page), the units switched, Boxes mean and Padding, Bring forward / Send back, Snap and its step, Arrange's button and Escape, layer and figure Up and Down (Auto off: nothing here needs drawing)")
    app.FigureAutoSlider.Value = 0;
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % a Ctrl key an earlier section pressed (5d.outline), let go: an edit stays with its figure
    units5a = app.FigureRectUnits;
    app.onAddFigure("blank");
    unitsTo("cm");
    ids2 = @() [app.Config.Figures(2).panels.id];
    rectOf = @(id) app.Config.Figures(2).panels(ids2() == id).rect;
    page = figureExportSize(app.Config.Export, [], app.Config.Figures(2));
    dpi5a = app.Config.Export.Dpi;
    app.onNewPanel(Type="psth", Where="right");
    check(app.SelectedFigure == 2 && rectIs(rectOf("psth_1"), [0 0 1 1]) ...
        && contains(app.StatusBar.Text, "Added psth_1 (PSTH) filling the page, " + sprintf("%.1f x %.1f cm at 0, 0", page(1), page(2))) ...
        && startsWith(string(FE.selPanel.Text), "psth_1 (PSTH): ") && string(FE.summary.Text) == "1 panel; per unit", ...
        sprintf('a blank figure''s first panel fills the page, whatever the place; the status bar and the Layout section say so in cm (%s)', FE.selPanel.Text));
    app.onNewPanel(Type="raster", Where="above");
    check(rectIs(rectOf("psth_1"), [0 0 1 0.5]) && rectIs(rectOf("raster_1"), [0 0.5 1 0.5]) ...
        && app.Config.Figures(2).panels(app.SelectedPanel).id == "raster_1" && contains(app.StatusBar.Text, "above psth_1 (psth_1 halved)"), ...
        'Above: the selected panel halved, the new one flush over it, and selected');
    app.onNewPanel(Type="raster", Where="right");
    check(rectIs(rectOf("raster_1"), [0 0.5 0.5 0.5]) && rectIs(rectOf("raster_2"), [0.5 0.5 0.5 0.5]) ...
        && contains(app.StatusBar.Text, "right of raster_1 (raster_1 halved)"), 'Right of: the selected panel halved across, the new one at its right');
    app.onPanelSelected(find(ids2() == "raster_1"));
    app.onNewPanel(Type="raster", Where="left");
    check(rectIs(rectOf("raster_1"), [0.25 0.5 0.25 0.5]) && rectIs(rectOf("raster_3"), [0 0.5 0.25 0.5]) && rectIs(rectOf("psth_1"), [0 0 1 0.5]), ...
        'Left of: the new one takes the left half; nothing else moves');
    app.onPanelSelected(find(ids2() == "psth_1"));
    app.onRemovePanel();
    removed = ~any(ids2() == "psth_1") && contains(app.StatusBar.Text, "Removed psth_1.") && app.FigureHistory.undoLabel() == "Remove panel" ...
        && rectIs(EphysAnalysisConfig.freeRect(app.Config.Figures(2)), [0 0 1 0.5]);
    app.onNewPanel(Type="psth", Where="free", Id="psth_2");
    check(removed && rectIs(rectOf("psth_2"), [0 0 1 0.5]) ...
        && contains(app.StatusBar.Text, "in the free space, " + sprintf("%.1f x %.1f cm at 0, 0", page(1), page(2) / 2)), ...
        'Remove panel leaves its space free (Removed psth_1.); New panel''s free space fills it');
    app.onNewPanel(Type="continuous", Where="rect", Rect=[0.1 0.2 0.3 0.25]);
    check(rectIs(rectOf("continuous_1"), [0.1 0.2 0.3 0.25]) && contains(app.StatusBar.Text, "at the place given"), ...
        'Where "rect": the panel at the rect given (over psth_2: drawn on top)');
    app.onRemovePanel();
    % the rect's fields: in cm, then in each unit
    app.onPanelSelected(find(ids2() == "psth_2"));
    nUndo5a = numel(app.FigureHistory.Undo);
    shownCm = [FE.rectX.Value FE.rectY.Value FE.rectW.Value FE.rectH.Value];
    FE.rectW.Value = 9;
    FE.rectW.ValueChangedFcn(FE.rectW, []);
    widthSet = rectIs(rectOf("psth_2"), [0 0 9 / page(1) 0.5]) && app.FigureHistory.undoLabel() == "Panel width" ...
        && numel(app.FigureHistory.Undo) == nUndo5a + 1 && contains(app.StatusBar.Text, sprintf("psth_2: 9.0 x %.1f cm at 0, 0.", page(2) / 2));
    FE.rectX.Value = page(1) - 2;   % past the page with its width: moved back onto it
    FE.rectX.ValueChangedFcn(FE.rectX, []);
    check(isequal(shownCm, round([0 0 page(1) page(2) / 2], 2)) && widthSet ...
        && rectIs(rectOf("psth_2"), [1 - 9 / page(1), 0, 9 / page(1), 0.5]) && contains(app.StatusBar.Text, "Kept on the page") ...
        && FE.rectX.Value == round(page(1) - 9, 2) && app.FigureHistory.undoLabel() == "Panel x", ...
        'the Size and Position fields in cm: a width typed (one step, Undo Panel width), an x past the page moved back onto it (Undo Panel x)');
    r5a = rectOf("psth_2");
    FE.rectH.Value = 0;
    FE.rectH.ValueChangedFcn(FE.rectH, []);
    check(isequal(rectOf("psth_2"), r5a) && FE.rectH.Value == round(page(2) / 2, 2) && contains(app.StatusBar.Text, "above 0"), ...
        'a height of 0 is refused: the rect as it was, the field shows it again, the status bar says why');
    unitsTo("%");
    inPct = FE.rectW.Value == round(900 / page(1), 2) && FE.rectH.Value == 50 && string(FE.rectXYUnits.Text) == "%" && string(FE.paddingUnits.Text) == "%";
    FE.rectY.Value = 10;
    FE.rectY.ValueChangedFcn(FE.rectY, []);
    pctTyped = rectIs(rectOf("psth_2"), [r5a(1) 0.1 r5a(3) 0.5]) && app.FigureHistory.undoLabel() == "Panel y";
    unitsTo("px");
    inPx = FE.rectW.Value == round(9 / 2.54 * dpi5a) && string(FE.rectWHUnits.Text) == "px";
    unitsTo("in");
    inIn = FE.rectW.Value == round(9 / 2.54, 3);
    unitsTo("normalized");
    inNorm = abs(FE.rectW.Value - round(9 / page(1), 4)) < 1e-12 && FE.rectY.Value == 0.1 && string(FE.rectWHUnits.Text) == "0-1";
    unitsTo("cm");
    check(inPct && pctTyped && inPx && inIn && inNorm && FE.rectW.Value == 9 && rectIs(rectOf("psth_2"), [r5a(1) 0.1 r5a(3) 0.5]) ...
        && app.FigureRectUnits == "cm", ...
        sprintf('Units: the fields in %% (a y typed: Undo Panel y), px at %g dpi, in, 0-1 of the page and cm again; the rect as stored', dpi5a));
    % Boxes mean and Padding: the figure's layout, the padding in the units shown, written only when edited
    FE.boxesMean.Value = "outer";
    FE.padding.Value = 0.3;
    app.onConfigChanged("figure", FE.padding);
    L5a = app.Config.Figures(2).layout;
    unitsTo("px");
    padPx = FE.padding.Value == round(0.3 / 2.54 * dpi5a);
    FE.panelTitle.Value = 'padding kept';
    FE.panelTitle.ValueChangedFcn(FE.panelTitle, []);
    kept5a = app.Config.Figures(2).layout.padding == 0.3;
    FE.padding.Value = 12;
    app.onConfigChanged("figure", FE.padding);
    padTyped = abs(app.Config.Figures(2).layout.padding - 12 / dpi5a * 2.54) < 1e-9;
    unitsTo("cm");
    check(L5a.boxesMean == "outer" && L5a.padding == 0.3 && padPx && kept5a && padTyped && app.FigureHistory.undoLabel() == "Padding", ...
        'Boxes mean and Padding reach the figure''s layout; the padding shown in px, kept exact through another edit, typed in px stored in cm');
    % Bring forward / Send back: the drawing order, the selection follows
    app.onPanelSelected(find(ids2() == "raster_1"));
    order0 = ids2();
    j0 = app.SelectedPanel;
    canBack = FE.sendBack.Enable == "on";
    FE.bringForward.ButtonPushedFcn(FE.bringForward, []);
    o1 = ids2();
    fwd = isequal(o1, order0([1:j0-1, j0+1, j0, j0+2:end])) && app.SelectedPanel == j0 + 1 && o1(app.SelectedPanel) == "raster_1" ...
        && app.FigureHistory.undoLabel() == "Reorder panel" && contains(app.StatusBar.Text, "raster_1 is drawn");
    FE.sendBack.ButtonPushedFcn(FE.sendBack, []);
    check(canBack == (j0 > 1) && fwd && isequal(ids2(), order0) && app.SelectedPanel == j0 && rectIs(rectOf("raster_1"), [0.25 0.5 0.25 0.5]), ...
        sprintf('Bring forward draws raster_1 after the next panel (Undo Reorder panel), Send back before it again; its rect unchanged (%s)', strjoin(order0, ", ")));
    app.onPanelSelected(1);
    app.onPanelOrder(-1);
    check(FE.sendBack.Enable == "off" && FE.bringForward.Enable == "on" && contains(app.StatusBar.Text, "first (at the back) already"), ...
        'the first panel: Send back off, and asked anyway it says so');
    % Snap and its step: preferences, no edit; the step follows the units
    nUndo5a = numel(app.FigureHistory.Undo);
    cfg5a = app.Config.Figures;
    FE.snap.Value = false;
    FE.snap.ValueChangedFcn(FE.snap, []);
    FE.snapStep.Value = 0.25;
    FE.snapStep.ValueChangedFcn(FE.snapStep, []);
    snapPref = ~app.FigureSnap && isequal(app.FigureSnapStep, struct('value', 0.25, 'units', "cm")) ...
        && numel(app.FigureHistory.Undo) == nUndo5a && isequaln(app.Config.Figures, cfg5a);
    unitsTo("in");
    stepIn = FE.snapStep.Value == 0.098 && string(FE.snapUnits.Text) == "in";
    unitsTo("cm");
    check(snapPref && stepIn && FE.snapStep.Value == 0.25 && FE.setCorners.Enable == "off" && contains(string(FE.setCorners.Tooltip), "Arrange"), ...
        'Snap and its step are preferences (no edit, no undo step); the step keeps its length in other units; Set corners waits for Arrange');
    % the step keeps its exact length through the units: 0.123 in is 0.31 cm shown, and 0.123 in again, not 0.122, on the way back
    unitsTo("in");
    FE.snapStep.Value = 0.123;
    FE.snapStep.ValueChangedFcn(FE.snapStep, []);
    unitsTo("cm");
    shownCm5a = FE.snapStep.Value;
    FE.snap.Value = true;
    FE.snap.ValueChangedFcn(FE.snap, []);   % the Snap box alone does not replace the step by what the box shows
    exactCm5a = abs(app.FigureSnapStep.value - 0.123 * 2.54) < 1e-9;
    unitsTo("in");
    check(shownCm5a == 0.31 && exactCm5a && FE.snapStep.Value == 0.123 && abs(app.FigureSnapStep.value - 0.123) < 1e-9, ...
        sprintf('the snap step keeps its exact length through the units and the Snap box (0.123 in: %g cm shown, back %g in)', shownCm5a, FE.snapStep.Value));
    unitsTo("cm");
    FE.snap.Value = true;
    FE.snap.ValueChangedFcn(FE.snap, []);
    FE.snapStep.Value = 0.5;
    FE.snapStep.ValueChangedFcn(FE.snapStep, []);
    % the preview's Arrange button and Escape (the overlay itself: 5h.arrange)
    app.FigureArrangeButton.Value = true;
    app.FigureArrangeButton.ValueChangedFcn(app.FigureArrangeButton, []);
    arrOn = app.FigureArrange && contains(app.StatusBar.Text, "first (Ctrl+P)") && isempty(app.FigureArrangeOverlay);   % (no preview drawn here: Auto off)
    app.FigureArrangeMode = "corners";
    app.FigureCorners = struct('what', "panel");
    app.onKeyPress(pressed('escape', {}));
    escaped = app.FigureArrangeMode == "" && isempty(app.FigureCorners) && contains(app.StatusBar.Text, "canceled");
    app.FigureArrangeButton.Value = false;
    app.FigureArrangeButton.ValueChangedFcn(app.FigureArrangeButton, []);
    check(arrOn && escaped && ~app.FigureArrange && app.FigureArrangeButton.Parent == app.FigureTemplateDropDown.Parent.Parent, ...
        'Arrange, on the template row, is noted on and off (no preview drawn: the status bar says to preview first); Escape ends Set corners (cancelArrange)');
    app.onPanelSelected(find(ids2() == "raster_1"));
    FE.addSource.Value = "events";
    FE.addSource.ValueChangedFcn(FE.addSource, []);
    app.onAddLayer();
    srcs = @() [app.Config.Figures(2).panels(app.SelectedPanel).layers.source];
    app.onMoveLayer(-1);
    up = isequal(srcs(), ["events" "units"]) && app.SelectedLayer == 1 && FE.layerUp.Enable == "off";
    app.onMoveLayer(1);
    down = isequal(srcs(), ["units" "events"]) && app.SelectedLayer == 2;
    app.onRemoveLayer();
    check(up && down && isequal(srcs(), "units") && numel(FE.layerList.Items) == 1 && contains(app.StatusBar.Text, "Removed layer"), ...
        'layer Up and Down reorder the panel''s layers, Remove takes the one picked away');
    check(~any(string(FE.panelType.ItemsData) == "behavior") && ~any(string(FE.addSource.ItemsData) == "trials") ...
        && ~any(string(FE.layerSource.ItemsData) == "trials"), ...
        'no Behavior panel type is offered, and no trials layer source');
    ids0 = [app.Config.Figures.id];
    app.onMoveFigure(-1);
    movedUp = isequal([app.Config.Figures.id], fliplr(ids0)) && app.SelectedFigure == 1 && app.UpFigureButton.Enable == "off";
    app.onMoveFigure(1);
    check(movedUp && isequal([app.Config.Figures.id], ids0) && app.SelectedFigure == 2 && app.DownFigureButton.Enable == "off", ...
        sprintf('figure Up and Down reorder the list (the ids stay: %s); the figure stays selected', strjoin(ids0, " | ")));
    app.onRemoveFigure();
    app.FigureAutoSlider.Value = 1;
    unitsTo(units5a);
    check(isscalar(app.Config.Figures) && app.SelectedFigure == 1, 'the blank figure removed again');
end

if S.sec("5d.newpanel", "Add: a blank figure, then the New panel window (answered from a timer); every type at every place; one legend panel; the Id row")
    app.FigureAutoSlider.Value = 0;
    PTn = EphysAnalysisConfig.panelTypes();
    answerDialog('New panel', @(D) press(D, "Cancel"));
    app.onAddFigure();
    f2 = app.Config.Figures(end);
    check(numel(app.Config.Figures) == 2 && app.SelectedFigure == 2 && isempty(f2.panels) && f2.id == "Blank dataset" && f2.autoId ...
        && contains(app.StatusBar.Text, "New panel canceled") && shown(FE.noPanel) && shown(FE.newPanel), ...
        'Add makes a blank figure ("Blank dataset", an automatic id) and opens the New panel window; Cancel leaves it blank');
    answerDialog('New panel', @newPanelAnswer);
    app.onNewPanel();
    seen = getappdata(groot, 'newPanelSeen');
    if isappdata(groot, 'newPanelSeen'); rmappdata(groot, 'newPanelSeen'); end
    f2 = app.Config.Figures(2);
    check(isstruct(seen) && isequal(sort(seen.types), sort(PTn.Type.')) && all(seen.icons | seen.types == "legend") && isempty(seen.failed) ...
        && seen.where == "off" && isequal(seen.whereItems, "Fill the page") && seen.legendTile && isequal(seen.legendParams, ["Orientation" "Columns"]) ...
        && seen.name0 == "continuous_1" && all(ismember(["Source" "Binding" "Stack" "ErrorType"], seen.params)) && seen.binding == "on" ...
        && isscalar(f2.panels) && f2.panels.id == "lfp_a" && f2.panels.title == "Its LFP" && f2.panels.type == "continuous" ...
        && f2.panels.options.stack == "items" && f2.panels.layers.source == "LFP" && f2.panels.layers.binding == "observation" ...
        && f2.observe.data == "LFP" && f2.id == "Continuous LFP" && app.SelectedPanel == 1, ...
        ['New panel...: a tile with its picture per panel type (Legend: a gray placeholder, its parameters Orientation and Columns), ' ...
        'the name, title, place (the first panel: Fill the page) and the type''s key parameters; OK adds it, and the id and Observe follow']);
    wh = ["free" "below" "right" "above" "left"];   % lfp_a fills the page: "free" has no room, so it goes below
    want = struct('free', [0 0 1 0.5; 0 0.5 1 0.5], 'below', [0 0 1 0.5; 0 0.5 1 0.5], 'right', [0.5 0 0.5 1; 0 0 0.5 1], ...
        'above', [0 0.5 1 0.5; 0 0 1 0.5], 'left', [0 0 0.5 1; 0.5 0 0.5 1]);   % the new panel's rect, then the anchor's
    bad = strings(1, 0);
    for t = reshape(PTn.Type, 1, [])
        for w = wh
            app.onPanelSelected(1);
            a0 = app.Config.Figures(2).panels(1);
            app.onNewPanel(Type=t, Where=w, Options=struct());
            f = app.Config.Figures(2);
            p = f.panels(end);
            a = f.panels(1);
            if ~(numel(f.panels) == 2 && p.type == t && (~isempty(p.layers) || t == "legend") && rectIs(p.rect, want.(w)(1, :)) ...
                    && rectIs(a.rect, want.(w)(2, :)) && app.SelectedPanel == 2 && a.id == a0.id)
                bad(end+1) = t + " " + w; %#ok<AGROW>
            end
            app.onUndoRedo("undo");   % the anchor whole again
        end
    end
    check(isempty(bad) && isscalar(app.Config.Figures(2).panels) && rectIs(app.Config.Figures(2).panels(1).rect, [0 0 1 1]), ...
        sprintf(['New panel adds every panel type (%d) at every place (the free space, below, right, above, left of the selected ' ...
        'panel, which it halves), each with its default layer (a legend panel none)%s'], height(PTn), strjoin(", not: " + bad, "")));
    check(all(isfile(fullfile(repo, 'analysis', 'icons', 'panels', PTn.Type(PTn.Type ~= "legend") + ".png"))), ...
        'every panel type with layers has its picture (analysis/icons/panels, tools/makePanelThumbnails); the legend panel''s is a placeholder until it is made');
    % one legend panel per figure: a second is refused, without the window and in it
    app.onPanelSelected(1);
    app.onNewPanel(Type="legend", Where="right");
    nLeg = numel(app.Config.Figures(2).panels);
    app.onNewPanel(Type="legend", Where="below");
    refusedHere = numel(app.Config.Figures(2).panels) == nLeg && contains(app.StatusBar.Text, "The figure already has a legend panel (legend_1).");
    answerDialog('New panel', @secondLegendAnswer);
    app.onNewPanel();
    legSeen = getappdata(groot, 'secondLegendSeen');
    if isappdata(groot, 'secondLegendSeen'); rmappdata(groot, 'secondLegendSeen'); end
    check(nLeg == 2 && app.Config.Figures(2).panels(2).type == "legend" && isempty(app.Config.Figures(2).panels(2).layers) && refusedHere ...
        && isequal(legSeen, "The figure already has a legend panel (legend_1).") && numel(app.Config.Figures(2).panels) == nLeg, ...
        'a legend panel (no layers); a second one is refused: the status bar says so, and the window''s red line');
    app.onPanelSelected(2);
    rowShown = @(key) any(arrayfun(@(sc) any(cellfun(@(kk) any(kk == key), sc.Keys) & sc.Shown), app.FigureSections));
    check(rowShown("legOrient") && rowShown("legAlign") && ~rowShown("panelXLabel") && ~rowShown("panelBox") && rowShown("layerNote") ...
        && contains(string(FE.layerNote.Text), "has no layers") && FE.addLayer.Enable == "off", ...
        'a legend panel selected: its Options rows (entries, place in the panel), no axes rows, the Layers note and Add off');
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % (no Ctrl held from an earlier section: the edit stays with this figure)
    FE.legOrient.Value = "horizontal";
    FE.legColumns.Value = 3;
    app.onConfigChanged("figure", FE.legColumns);
    oL = app.Config.Figures(2).panels(2).options;
    check(oL.orientation == "horizontal" && oL.columns == 3, 'the legend panel''s Options rows reach its options');
    app.onUndoRedo("undo");
    app.onUndoRedo("undo");
    % a saved figure as a panel type: Raster over PSTH placed as one block, from the window and with Set=
    app.onPanelSelected(1);
    answerDialog('New panel', @newPanelSetAnswer);
    app.onNewPanel();
    seenSet = getappdata(groot, 'newPanelSetSeen');
    if isappdata(groot, 'newPanelSetSeen'); rmappdata(groot, 'newPanelSetSeen'); end
    f2 = app.Config.Figures(2);
    check(isstruct(seenSet) && seenSet.keys(1) == "builtin:rasterPsth" && seenSet.icon && seenSet.pressed ...
        && seenSet.name == "raster_1, psth_1" && seenSet.nameEnable == "off" && isempty(seenSet.params) ...
        && isequal([f2.panels.type], ["continuous" "raster" "psth"]) && rectIs(f2.panels(1).rect, [0 0.5 1 0.5]) ...
        && rectIs(f2.panels(2).rect, [0 0.25 1 0.25]) && rectIs(f2.panels(3).rect, [0 0 1 0.25]) && app.SelectedPanel == 2 ...
        && contains(app.StatusBar.Text, "Added Raster over PSTH (raster_1, psth_1) below lfp_a (lfp_a halved)"), ...
        ['New panel...: the saved figures under the types (Raster over PSTH first, a picture of its panels); picked, the ids its ' ...
        'panels get; OK (no free space: below the selected panel) places them as one block in its lower half, flush as saved, the first selected']);
    app.onUndoRedo("undo");
    check(isscalar(app.Config.Figures(2).panels) && rectIs(app.Config.Figures(2).panels(1).rect, [0 0 1 1]), 'one Undo takes the whole block off');
    app.onPanelSelected(1);
    app.onNewPanel(Set="builtin:rasterPsth", Where="right");
    f2 = app.Config.Figures(2);
    check(isequal([f2.panels.type], ["continuous" "raster" "psth"]) && rectIs(f2.panels(1).rect, [0 0 0.5 1]) ...
        && rectIs(f2.panels(2).rect, [0.5 0.5 0.5 0.5]) && rectIs(f2.panels(3).rect, [0.5 0 0.5 0.5]), ...
        'Set= without the window, right of the panel: the block''s page mapped onto its right half');
    app.onUndoRedo("undo");
    FE.id.Value = 'lfp_card';
    FE.id.ValueChangedFcn(FE.id, struct('PreviousValue', 'Continuous LFP', 'Value', 'lfp_card'));
    app.onNewPanel(Type="psth", Where="above");
    f2 = app.Config.Figures(2);
    check(f2.id == "lfp_card" && ~f2.autoId && ~FE.idAuto.Value && isequal(FE.id.FontColor, [0 0 0]) && numel(f2.panels) == 2, ...
        'an id typed is the figure''s own (auto unticked): a panel added leaves it');
    app.FigureObservation('lfp_card') = "picked";
    FE.idAuto.Value = true;
    FE.idAuto.ValueChangedFcn(FE.idAuto, []);
    f2 = app.Config.Figures(2);
    statusAuto = string(app.StatusBar.Text);
    look = struct('role', "trace", 'group', "", 'property', "LineWidth", 'value', 2);
    app.rememberFigureAesthetics("lfp_card", look);   % an editor opened before the rename
    check(f2.id == "PSTH+Continuous LFP+units" && f2.autoId && string(FE.id.Value) == f2.id && contains(statusAuto, "follows") ...
        && isKey(app.FigureObservation, char(f2.id)) && ~isKey(app.FigureObservation, 'lfp_card') ...
        && isscalar(app.Config.Figures(2).aesthetics), ...
        'auto ticked again: the automatic id is back; the observation picked and a look remembered under the old id follow the figure');
    app.onRemoveFigure();
    app.FigureAutoSlider.Value = 1;
    check(isscalar(app.Config.Figures) && app.SelectedFigure == 1, 'that figure removed again');
end

if S.sec("5d.follow", "a panel made from a heat map or a probe map follows the observation: one unit, not all of them")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    for pair = ["heatmap" "psth"; "probemap" "raster"].'
        app.onAddFigure(pair(1));
        FE.panelType.Value = pair(2);
        app.onPanelTypeChanged();
        app.refreshFigurePreview(Force=true);
        Lp = app.Config.Figures(2).panels(1).layers;
        Fp = app.FigurePreviewResult;
        nShown = NaN;
        if isstruct(Fp) && ~isempty(Fp.panels(1).layers(1).meta); nShown = height(Fp.panels(1).layers(1).meta); end
        check(isscalar(Lp) && Lp.source == "units" && Lp.binding == "observation" && contains(app.StatusBar.Text, "now follows the observation") ...
            && app.FigurePreviewState == "drawn" && Fp.observation.kind == "unit" && nShown == 1, ...
            sprintf('a %s made a %s: its units layer follows the observation, and the preview draws %g unit', pair(1), pair(2), nShown));
        app.onRemoveFigure();
    end
end

if S.sec("5d.probemap", "a probe map's rows: Unit labels, the Waveform section (Off = circles, its glyphs' rows, the band with a mean), round trip")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onAddFigure("probemap");
    check(shown(FE.unitLabels) && ~FE.unitLabels.Value && shown(FE.waveMode) && string(FE.waveMode.Value) == "off" ...
        && FE.waveMode.Items{1} == "Off (a circle per unit)" && any(string(FE.waveMode.ItemsData) == "template") ...
        && shown(FE.waveWidth) && ~shown(FE.wavePP) && ~shown(FE.waveSites) && ~shown(FE.waveLocation) ...
        && FE.waveBand.Enable == "off" && isequal(string(FE.waveAmp.ItemsData), EphysAnalysisConfig.WaveformAmpScales), ...
        'a probe map: Unit labels in its options; its Waveform rows (Off: circles), no label, location or sites rows, the band off');
    FE.unitLabels.Value = true;
    FE.waveMode.Value = "mean";
    app.onConfigChanged("figure");
    FE.waveBand.Value = "std";
    app.onConfigChanged("figure");
    o = app.Config.Figures(2).panels(1).options;
    bandOn = FE.waveBand.Enable == "on";
    FE.waveMode.Value = "template";
    app.onConfigChanged("figure");
    check(o.unitLabels && o.waveform.mode == "mean" && o.waveform.band == "std" && bandOn && FE.waveBand.Enable == "off" ...
        && FE.waveSpikes.Enable == "off" && app.Config.Figures(2).panels(1).options.waveform.mode == "template", ...
        'the rows reach the options: unit labels, the mean with its SD band; a template takes no band and reads no spikes');
    app.onRemoveFigure();
end

if S.sec("5d.eventtrace", "an event-trace panel: its template, its Options rows (those its display does not use grayed out), the preview")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onAddFigure("eventTrace");
    app.refreshFigurePreview(Force=true);
    etRows = shown(FE.etDisplay) && shown(FE.etTrials) && shown(FE.etBaseline) && shown(FE.etRowSpacing) && ~shown(FE.binMs) ...
        && ~shown(FE.yLim) && FE.etEdge.Enable == "on" && FE.etLineStyle.Enable == "off" && FE.etGroupBands.Enable == "off" ...
        && shown(FE.evLine) && FE.evDrawAs.Enable == "off" && ~shown(FE.evMarker) && shown(FE.layerColor) ...
        && isequal(string(FE.addSource.ItemsData), "events") && app.FigurePreviewState == "drawn" ...
        && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'eventBar'));
    FE.etDisplay.Value = "line";
    FE.etTrials.Value = "rows";
    FE.etAlpha.Value = 0.5;
    FE.etBaseline.Value = false;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oe = app.Config.Figures(2).panels(1).options;
    check(etRows && oe.display == "line" && oe.trials == "rows" && oe.alpha == 0.5 && ~oe.showBaseline && FE.etLineStyle.Enable == "on" ...
        && FE.etEdge.Enable == "off" && FE.etGroupBands.Enable == "on" && FE.etBaseColor.Enable == "off" && app.FigurePreviewState == "drawn" ...
        && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'eventLevel')) && isempty(findall(app.FigurePreviewPanel, 'Tag', 'eventBaseline')), ...
        'an event-trace panel: its rows (events layers only, no Draw as), a logic level per epoch''s sub-row reaching the config and the preview');
    app.onRemoveFigure();
end

if S.sec("5d.trialmeasure", "trial panels: a trial distribution's rows and Panel alignment (its trial selection alone), the Trial measure window (OK one undo step, Cancel, refused), a scatter's and a histogram's rows, the rows' round trip, New panel with a measure; after the p3 merge: the preview, the data menu and export")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % (no Ctrl held from an earlier section: each edit stays with this figure)
    app.onAddFigure("trialDist");
    kT = app.SelectedFigure;
    pD = app.Config.Figures(kT).panels(1);
    fid = @() app.Config.Figures(kT).id;
    distRows = pD.type == "trialDist" && pD.layers(1).source == "trials" && pD.layers(1).binding == "fixed" ...
        && shown(FE.trCategories) && shown(FE.trSeries) && shown(FE.trDisplay) && shown(FE.trTest) && shown(FE.trMarker) ...
        && shown(FE.errorType) && any(string(FE.errorType.ItemsData) == "iqr") && shown(FE.yLim) ...
        && ~shown(FE.binMs) && ~shown(FE.trFit) && ~shown(FE.trBins) && ~shown(FE.trXLim) && ~shown(FE.trOpacity) && ~shown(FE.etDisplay) ...
        && FE.trCategoryParam.Enable == "off" && FE.trJitter.Enable == "off" && FE.trXScale.Enable == "off" && FE.trBracketPairs.Enable == "on" ...
        && isequal(string(FE.trTestShow.ItemsData), ["brackets" "text" "off"]) && isequal(string(FE.addSource.ItemsData), "trials");
    layerRows = shown(FE.trMeasure) && shown(FE.trMeasureEdit) && ~shown(FE.trXMeasure) && ~shown(FE.evLine) && shown(FE.layerColor) ...
        && FE.layerBinding.Enable == "off" && string(FE.trMeasure.Text) == trialMeasureLabel(pD.layers(1).measure) ...
        && string(FE.layerList.Items{1}) == "trials: " + trialMeasureLabel(pD.layers(1).measure);
    palignRows = secOf("palign").Visible && FP.RefGrid.Visible == "off" && FP.WindowGrid.Visible == "off" ...
        && FP.SelectionGrid.Visible == "on" && FE.panelSame.Visible == "off" && FE.panelSameSel.Enable == "on" ...
        && contains(string(FE.palignNote.Text), "Trial panels use no event or window") ...
        && secOf("align").Visible && shown(FE.defaultSelection) && ~shown(FE.defaultRef) && ~shown(FE.defaultWindow);
    check(distRows && layerRows && palignRows, ['a trial distribution: its Options rows (categories, display, the Error row ' ...
        'with the interquartile range, y limits; what its values do not use grayed out), its trials layer''s Measure row, ' ...
        'the Panel alignment''s trial selection alone with its note, and the figure''s Trial selection section']);
    FE.panelSameSel.Value = false;
    FE.panelSameSel.ValueChangedFcn(FE.panelSameSel, []);
    pD = app.Config.Figures(kT).panels(1);
    check(isstruct(pD.selection) && isequal(pD.ref, "default") && isequal(pD.window, "default") && FP.Filter.Enable == "on", ...
        'a trial panel takes a trial selection of its own (its rows open); its event and window stay the figure''s');
    % the Trial measure window: modal, on the layer; Kind, A and B, the live label; OK one undo step
    app.FigureHistory = FigureEditHistory();   % the steps counted below start here
    FE.trXMeasureEdit.ButtonPushedFcn(FE.trXMeasureEdit, []);
    refusedX = isempty(findall(groot, 'Type', 'figure', 'Tag', 'trialMeasureDialog')) && contains(app.StatusBar.Text, "trial scatter");
    FE.trMeasureEdit.ButtonPushedFcn(FE.trMeasureEdit, []);
    dM = findall(groot, 'Type', 'figure', 'Tag', 'trialMeasureDialog');
    DM = dM.UserData;
    opened = isscalar(dM) && string(dM.WindowStyle) == "modal" && DM.Which == "measure" && DM.PanelId == pD.id && DM.LayerIndex == 1 ...
        && all(dM.Position(3:4) <= [1280 740]) && string(DM.Kind.Value) == "delay" && string(DM.A.Line.Value) == "Stim" ...
        && string(DM.B.Line.Value) == "Trial" && DM.B.RefGrid.Parent.Visible == "on" && DM.Direction.Enable == "on" ...
        && DM.Param.Enable == "off" && string(DM.Preview.Text) == "Label: " + trialMeasureLabel(pD.layers(1).measure);
    DM.Kind.Value = "duration";
    DM.Kind.ValueChangedFcn(DM.Kind, []);
    duration = DM.B.RefGrid.Parent.Visible == "off" && DM.Direction.Enable == "off" && DM.MaxGap.Enable == "off" ...
        && DM.Unit.Enable == "on" && contains(string(DM.Preview.Text), "duration");
    DM.Kind.Value = "delay";
    DM.Kind.ValueChangedFcn(DM.Kind, []);
    DM.A.Line.Value = 'Stim';
    DM.A.Edge.Value = 'onset';
    DM.B.Line.Value = 'Platform';
    DM.B.Edge.Value = 'offset';
    DM.B.Line.ValueChangedFcn(DM.B.Line, []);   % the label line follows every edit
    want = EphysAnalysisConfig.defaults("TrialMeasure");
    want.to.line = "Platform";
    want.to.edge = "offset";
    live = string(DM.Preview.Text) == "Label: " + trialMeasureLabel(want);
    DM.Ok.ButtonPushedFcn(DM.Ok, []);
    mNow = app.Config.Figures(kT).panels(1).layers(1).measure;
    check(refusedX && opened && duration && live && ~isvalid(dM) && mNow.kind == "delay" && mNow.from.line == "Stim" ...
        && mNow.from.edge == "onset" && mNow.to.line == "Platform" && mNow.to.edge == "offset" ...
        && numel(app.FigureHistory.Undo) == 1 && app.FigureHistory.undoLabel() == "Trial measure" ...
        && string(FE.trMeasure.Text) == trialMeasureLabel(want) && contains(string(FE.layerList.Items{1}), "Platform offset"), ...
        sprintf(['Trial measure: X measure refused on a distribution; Edit... opens the modal window on the layer (A, B, ' ...
        'the live label; a duration hides B); OK gives the layer Stim onset to Platform offset as one undo step "%s", ' ...
        'and the Measure row says "%s"'], app.FigureHistory.undoLabel(), FE.trMeasure.Text));
    FE.trMeasureEdit.ButtonPushedFcn(FE.trMeasureEdit, []);
    dM = findall(groot, 'Type', 'figure', 'Tag', 'trialMeasureDialog');
    DM = dM.UserData;
    shownBack = string(DM.B.Line.Value) == "Platform" && string(DM.B.Edge.Value) == "offset";
    DM.MaxGap.Value = 'soon';
    DM.Ok.ButtonPushedFcn(DM.Ok, []);
    refused = isvalid(dM) && startsWith(string(DM.Preview.Text), "Cannot apply") && contains(string(DM.Preview.Text), "Max gap");
    DM.Kind.Value = "count";
    DM.Cancel.ButtonPushedFcn(DM.Cancel, []);
    check(shownBack && refused && ~isvalid(dM) && isequaln(app.Config.Figures(kT).panels(1).layers(1).measure, mNow) ...
        && numel(app.FigureHistory.Undo) == 1, ...
        'the window opens on the layer''s measure; a gap that is no number is refused in red (the window stays); Cancel changes nothing');
    % the distribution's rows: gathered into its options, shown back
    FE.trCategories.Value = "param";
    FE.trCategoryParam.Value = 'Depth';
    FE.trCategoryBins.Value = '3';
    FE.trSeries.Value = "groups";
    FE.trSummary.Value = "median";
    FE.errorType.Value = "iqr";
    FE.trTest.Value = "kruskalwallis";
    FE.trPairs.Value = "first";
    FE.trAdjust.Value = "bh";
    FE.trAlpha.Value = 0.01;
    FE.trBracketPairs.Value = "all";
    FE.trDisplay.Value = "points";
    FE.trOrdinalX.Value = true;
    FE.trMarker.Value = 6;
    FE.trJitter.Value = 0.5;
    FE.trShowSummary.Value = false;
    FE.trShowN.Value = true;
    FE.trYScale.Value = "log";
    FE.yLimMode.Value = "fixed";
    FE.yLim.Value = '1 1000';
    app.onConfigChanged("figure", FE.trCategories);
    oD = app.Config.Figures(kT).panels(1).options;
    gathered = oD.categories == "param" && oD.categoryParam == "Depth" && isequal(oD.categoryBins, 3) && oD.series == "groups" ...
        && oD.summary == "median" && oD.errorType == "iqr" && oD.test == "kruskalwallis" && oD.testPairs == "first" ...
        && oD.adjust == "bh" && oD.testAlpha == 0.01 && oD.testShow == "brackets" && oD.bracketPairs == "all" ...
        && oD.display == "points" && oD.ordinalX && oD.markerSize == 6 && oD.jitter == 0.5 && ~oD.showSummary ...
        && oD.showN == "ticks" && oD.yScale == "log" && oD.yLimMode == "fixed" && isequal(oD.yLim, [1 1000]) ...
        && FE.trCategoryParam.Enable == "on" && FE.trJitter.Enable == "on" && FE.trOrdinalX.Enable == "on" ...
        && FE.trShowSummary.Enable == "on";
    FE.trCategoryBins.Value = '';
    FE.trDisplay.Value = "box";
    FE.trAlpha.Value = 0.2;
    FE.trShowN.Value = false;
    app.applyFigureEditor();
    shownD = string(FE.trCategoryBins.Value) == "3" && string(FE.trDisplay.Value) == "points" && FE.trAlpha.Value == 0.01 && FE.trShowN.Value ...
        && string(FE.trCategoryParam.Value) == "Depth" && string(FE.errorType.Value) == "iqr";
    I = app.Config.validate(CheckPaths=false);
    clean = ~any(startsWith(I.Field, fid() + ".") & I.Severity == "error");
    check(gathered && shownD && clean, 'a distribution''s rows reach its options (categories by Depth in 3 bins, the test, its pairs and adjustment, the display) and are shown back; Validate has no error for it');
    % a type change to a scatter: its x measure and its rows; the layer, its measure and the trial selection kept
    FE.panelType.Value = "trialScatter";
    app.onPanelTypeChanged();
    pS = app.Config.Figures(kT).panels(1);
    check(pS.type == "trialScatter" && isscalar(pS.layers) && isequaln(pS.layers(1).measure, mNow) && isstruct(pS.selection) ...
        && pS.options.testShow == "text" && pS.options.errorType == "iqr" && shown(FE.trXMeasure) && shown(FE.trFit) ...
        && shown(FE.trCorr) && shown(FE.trMarginals) && shown(FE.trOpacity) && shown(FE.trXLim) && shown(FE.yLim) ...
        && ~shown(FE.trCategories) && ~shown(FE.trDisplay) && ~shown(FE.trBins) && FE.trFitBand.Enable == "off" ...
        && FE.trFitWindow.Enable == "off" && FE.trMarginalSize.Enable == "off" && FE.trBracketPairs.Enable == "off" ...
        && isequal(string(FE.trTestShow.ItemsData), ["text" "off"]) && FE.trXScale.Enable == "on" ...
        && string(FE.trXMeasure.Text) == trialMeasureLabel(pS.layers(1).xMeasure) && contains(string(FE.layerList.Items{1}), " vs "), ...
        'a type change to a trial scatter keeps the layer, its measure and the trial selection; its X measure and its rows show (a distribution''s brackets become the corner p)');
    FE.trXMeasureEdit.ButtonPushedFcn(FE.trXMeasureEdit, []);
    dX = findall(groot, 'Type', 'figure', 'Tag', 'trialMeasureDialog');
    DX = dX.UserData;
    DX.Kind.Value = "param";
    DX.Kind.ValueChangedFcn(DX.Kind, []);
    paramRows = DX.Which == "xMeasure" && DX.A.RefGrid.Parent.Visible == "off" && DX.B.RefGrid.Parent.Visible == "off" ...
        && DX.Param.Enable == "on" && DX.Unit.Enable == "off";
    DX.Param.Value = 'Depth';
    DX.Ok.ButtonPushedFcn(DX.Ok, []);
    xm = app.Config.Figures(kT).panels(1).layers(1).xMeasure;
    check(paramRows && ~isvalid(dX) && xm.kind == "param" && xm.param == "Depth" && app.FigureHistory.undoLabel() == "Trial measure (x)" ...
        && string(FE.trXMeasure.Text) == "Depth" && isequaln(app.Config.Figures(kT).panels(1).layers(1).measure, mNow), ...
        'X measure: the window on the scatter''s x, a trial parameter (A and B hidden): Depth, one step "Trial measure (x)"');
    FE.trFit.Value = "movmean";
    FE.trFitWindow.Value = 5;
    FE.trCorr.Value = "spearman";
    FE.trMarginals.Value = true;
    FE.trMarginalSize.Value = 0.3;
    FE.trOpacity.Value = 0.4;
    FE.trXScale.Value = "log";
    FE.trXLim.Value = '10 1000';
    FE.trMarker.Value = 7;
    app.onConfigChanged("figure", FE.trFit);
    oS = app.Config.Figures(kT).panels(1).options;
    FE.trXLim.Value = '';
    FE.trFit.Value = "none";
    app.applyFigureEditor();
    check(oS.fit == "movmean" && oS.fitWindow == 5 && oS.corr == "spearman" && oS.marginals && abs(oS.marginalSize - 0.3) < 1e-12 ...
        && oS.alpha == 0.4 && oS.xScale == "log" && isequal(oS.xLim, [10 1000]) && oS.markerSize == 7 ...
        && string(FE.trXLim.Value) == "10 1000" && string(FE.trFit.Value) == "movmean" && FE.trFitWindow.Enable == "on" ...
        && FE.trFitBand.Enable == "off" && FE.trMarginalSize.Enable == "on", ...
        'a scatter''s rows (a moving-mean fit and its window, Spearman, marginals and their size, opacity, a log x and its limits) reach its options and are shown back');
    % a histogram's rows
    FE.panelType.Value = "trialHist";
    app.onPanelTypeChanged();
    histRows = shown(FE.trHistDisplay) && shown(FE.trBins) && shown(FE.trOpacity) && shown(FE.trShowSummary) && shown(FE.trXLim) ...
        && ~shown(FE.yLim) && ~shown(FE.trXMeasure) && ~shown(FE.trMarker) && ~shown(FE.trFit) && FE.trBinCount.Enable == "off" ...
        && FE.trBinWidth.Enable == "off" && FE.trYScale.Enable == "off" && FE.trShowN.Enable == "off";
    FE.trHistDisplay.Value = "ecdf";
    FE.trBins.Value = "width";
    FE.trBinWidth.Value = 25;
    FE.trShowSummary.Value = false;
    app.onConfigChanged("figure", FE.trBins);
    oH = app.Config.Figures(kT).panels(1).options;
    check(histRows && app.Config.Figures(kT).panels(1).type == "trialHist" && oH.display == "ecdf" && oH.binMode == "width" ...
        && oH.binWidth == 25 && ~oH.showSummary && oH.alpha == 0.4 && oH.xScale == "log" && FE.trNormalization.Enable == "off" ...
        && FE.trBinWidth.Enable == "on" && FE.trBinCount.Enable == "off", ...
        'a trial histogram: its rows (draw as, bins, opacity, the summary line, x limits; no y limits), an ECDF of 25-ms bins reaching its options');
    % New panel with a measure, of each trial type; then the New panel window's trial parameters (answered from a timer)
    badNew = strings(1, 0);
    for t = EphysAnalysisConfig.TrialPanelTypes
        app.onPanelSelected(1);
        app.onNewPanel(Type=t, Where="right", Measure=struct('kind', "count", 'from', struct('line', "Stim"), ...
            'to', struct('line', "Trough", 'edge', "onset")));
        pN = app.Config.Figures(kT).panels(end);
        mN = pN.layers(1).measure;
        if ~(numel(app.Config.Figures(kT).panels) == 2 && pN.type == t && pN.layers(1).source == "trials" && mN.kind == "count" ...
                && mN.from.line == "Stim" && mN.from.edge == "onset" && mN.to.line == "Trough" && mN.to.edge == "onset" ...
                && mN.to.which == "first" && isequal(pN.ref, "default"))
            badNew(end+1) = t; %#ok<AGROW>
        end
        app.onUndoRedo("undo");
    end
    app.onPanelSelected(1);
    answerDialog('New panel', @trialPanelAnswer);
    app.onNewPanel();
    seenT = getappdata(groot, 'trialPanelSeen');
    if isappdata(groot, 'trialPanelSeen'); rmappdata(groot, 'trialPanelSeen'); end
    pW = app.Config.Figures(kT).panels(end);
    check(isempty(badNew) && isstruct(seenT) && all(ismember(["Kind" "From" "FromEdge" "To" "ToEdge" "Param" "Display"], seenT.params)) ...
        && ~any(ismember(["Source" "Binding"], seenT.params)) && seenT.toEnable == "off" && seenT.paramEnable == "off" ...
        && pW.type == "trialDist" && pW.layers(1).measure.kind == "duration" && pW.layers(1).measure.from.line == "Platform" ...
        && pW.options.display == "box", ...
        sprintf(['New panel with a Measure= adds each trial type with its measure%s; the New panel window offers a trial ' ...
        'panel the measure''s Kind, From, To (grayed out for a duration) and Parameter, no Reads or Binding'], strjoin(", not: " + badNew, "")));
    app.onUndoRedo("undo");

    % ---- after the p3 merge: the trial panels' real drawing, their data menu and TrialDataExport (skipped before it) ----
    if exist('TrialDataExport', 'file')
        groupedBy("Depth");   % the figure's trial groups: two or more categories to test
        app.onAddFigure("trialDist");
        kP = app.SelectedFigure;
        FE.trBracketPairs.Value = "all";   % every pair bracketed, significant or not
        app.onConfigChanged("figure", FE.trBracketPairs);
        app.FigureAutoSlider.Value = 1;
        app.refreshFigurePreview(Force=true);
        pid = app.Config.Figures(kP).panels(1).id;
        pts = findall(app.FigurePreviewPanel, 'Tag', 'distPoints');
        brk = findall(app.FigurePreviewPanel, 'Tag', 'sigBracket');
        axT = findPanelAxes(app.FigurePreviewPanel, pid);
        mT = string({PlotAesthetics.menuOf(axT).Children.Text});
        csv = [tempname '.csv'];
        TrialDataExport.export(app.FigurePreviewResult, 1, csv);
        written = isfile(csv);
        nRows = 0;
        if written; nRows = height(readtable(csv)); delete(csv); end
        check(app.FigurePreviewState == "drawn" && ~isempty(pts) && ~isempty(brk) && any(mT == "Copy data table") ...
            && any(mT == "Export data (CSV)...") && written && nRows > 0, ...
            sprintf(['the preview of a trial distribution draws its points and brackets; its axes'' right-click menu has ' ...
            'Copy data table and Export data (CSV)...; TrialDataExport.export writes the values (%d rows)'], nRows));
        app.FigureAutoSlider.Value = 0;
        app.onRemoveFigure();
    else
        fprintf('  SKIP: the trial panels'' preview, data menu and export (TrialDataExport is not on the path before the p3 merge)\n');
    end
    app.onFigureSelected(kT);
    app.onRemoveFigure();
end

if S.sec("5d.psth", "a PSTH's Stack row, auROC rows, Display and Y limits mode; Firing rate and Tuning curve panels (drawn at once); a type change's display and stack")
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    groupedBy("Depth");
    autoAlways(app);   % Auto is on for the panels added: a preview slowed by a loaded machine must not leave them out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.onFigureSelected(1);
    app.onPanelSelected(2);   % the PSTH
    pS = app.Config.Figures(1).panels(2);
    check(pS.type == "psth" && shown(FE.stack) && ~shown(FE.auMethod) && ~shown(FE.rateDisplay) ...
        && ~shown(FE.param) && ~shown(FE.waveLayout) && FE.stackSpacing.Enable == "off" ...
        && isequal(string(FE.stack.ItemsData), ["off" "groups"]), ...
        'a PSTH shows its Stack row (off or a row per group; the spacing off while Off) and no auROC rows without the auROC baseline');
    FE.stack.Value = "groups";
    app.onConfigChanged("figure");
    FE.stackSpacing.Value = 1.5;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oS = app.Config.Figures(1).panels(2).options;
    nRows = numel(findall(app.FigurePreviewPanel, 'Tag', 'stackBase'));
    check(oS.stack == "groups" && oS.stackSpacing == 1.5 && FE.stackSpacing.Enable == "on" && app.FigurePreviewState == "drawn" ...
        && nRows == height(app.FigurePreviewResult.groups) * (height(app.FigurePreviewResult.groups) > 1), ...
        sprintf('the Stack row and its spacing reach the PSTH''s options; the preview stacks its groups (%d rows)', nRows));
    FE.baselineMode.Value = "auroc";
    app.onConfigChanged("figure");
    sAn = secOf("analysis");
    kAu = find(sAn.Sub & sAn.SubKey == "auroc", 1);
    auFolded = sAn.Collapsed(kAu) && ~shown(FE.auMethod) && shown(sAn.SubButton{kAu}) && contains(string(sAn.SubButton{kAu}.Text), "auROC");   % the group starts folded away, its title shown with the auroc baseline
    app.onFigureSubheadingToggled("analysis", "auroc", false);
    auShown = auFolded && shown(FE.auMethod) && shown(FE.auCutoff) && shown(FE.auMarks) && FE.auMethod.Enable == "on" ...
        && any(string(FE.baselineMode.Items) == "auroc");
    FE.auWinMs.Value = 20;
    FE.auCutoff.Value = "fixed";
    FE.auModOnly.Value = false;
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oS = app.Config.Figures(1).panels(2).options;
    check(auShown && oS.baseline.Mode == "auroc" && oS.auroc.windowSec == 0.02 && oS.auroc.cutoff == "fixed" ...
        && app.Config.figureFor(1).panels(2).options.auroc.windowSec == 0.02 && FE.auThreshold.Enable == "on" ...
        && app.FigurePreviewState == "drawn" && isfield(app.FigurePreviewResult.panels(2).layers(1).R, 'auroc'), ...
        'the PSTH''s auROC baseline: its rows show, and their edits reach its options and the preview');
    FE.auCutoff.Value = "shuffle";
    app.onConfigChanged("figure");
    check(any(string(FE.auCutoff.ItemsData) == "shuffle") && any(string(FE.obsRaCutoff.ItemsData) == "shuffle") ...
        && app.Config.Figures(1).panels(2).options.auroc.cutoff == "shuffle" && shown(FE.auResamples) ...
        && FE.auResamples.Enable == "on" && FE.auAlpha.Enable == "on" && FE.auTest.Enable == "off" ...
        && FE.auCorrection.Enable == "off" && FE.auThreshold.Enable == "off", ...
        'the shuffle-calibrated cutoff: in both Cutoff drop-downs, its shuffles and alpha set beside it, the test and correction not');
    FE.auCutoff.Value = "fixed";
    app.onConfigChanged("figure");
    FE.stack.Value = "off";
    FE.baselineMode.Value = "none";
    app.onConfigChanged("figure");
    % a PSTH's Display: a heat map shows its colormap and color limits, hides the trace rows; back to trace
    FE.psthDisplay.Value = "heatmap";
    app.onConfigChanged("figure");
    heatShown = shown(FE.panelColormap) && shown(FE.cLim) && shown(FE.colorbarLoc) && shown(FE.normalize) && ~shown(FE.histStyle) ...
        && ~shown(FE.fill) && ~shown(FE.stack) && ~shown(FE.yLim);
    FE.panelColormap.Value = "hot";
    FE.cLim.Value = '0 30';
    FE.colorbarLoc.Value = "outside";
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oH = app.Config.Figures(1).panels(2).options;
    imH = findall(app.FigurePreviewPanel, 'Type', 'image');
    locHm = "none";
    if isscalar(imH)
        axHm = ancestor(imH, 'axes');
        if ~isempty(axHm.Colorbar); locHm = string(axHm.Colorbar.Location); end
    end
    check(heatShown && oH.display == "heatmap" && oH.colormap == "hot" && isequal(oH.cLim, [0 30]) && oH.colorbar == "outside" && app.FigurePreviewState == "drawn" ...
        && isscalar(imH) && isequal(clim(ancestor(imH, 'axes')), [0 30]) ...
        && locHm == "eastoutside", ...
        'a PSTH''s Draw as "heat map": Colormap, Color limits and Color bar shown (Trace, Fill, Stack, Y limits hidden), reaching the options and the preview''s image');
    FE.cLim.Value = '0 50% OF MAX';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oH2 = app.Config.Figures(1).panels(2).options;
    imH2 = findall(app.FigurePreviewPanel, 'Type', 'image');
    vH2 = [];
    if isscalar(imH2); vH2 = imH2.CData(isfinite(imH2.CData)); end
    check(isequal(oH2.cLim, "0 50%max") && ~isempty(vH2) && max(vH2) > 0 && isequal(clim(ancestor(imH2, 'axes')), [0 0.5 * max(vH2)]), ...
        'Color limits typed as text naming the data ("0 50% OF MAX"): kept tidied ("0 50%max"), the preview''s scale from the unit''s rows');
    FE.cLim.Value = 'low high';
    app.onConfigChanged("figure", FE.cLim);
    check(isequal(app.Config.Figures(1).panels(2).options.cLim, "0 50%max") && string(FE.cLim.Value) == "0 50%max" ...
        && contains(string(app.StatusBar.Text), "back to 0 50%max"), ...
        'Color limits not understood ("low high") keep the ones the panel had, shown again, and the status bar says so');
    FE.psthDisplay.Value = "trace";
    FE.panelColormap.Value = "auto";
    FE.colorbarLoc.Value = "auto";
    FE.cLim.Value = '';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oT = app.Config.Figures(1).panels(2).options;
    check(oT.display == "trace" && oT.colormap == "" && isempty(oT.cLim) && shown(FE.histStyle) && shown(FE.stack) && shown(FE.yLim) ...
        && ~shown(FE.panelColormap) && ~shown(FE.cLim) && ~shown(FE.colorbarLoc) && oT.colorbar == "auto" && isempty(findall(app.FigurePreviewPanel, 'Type', 'image')) ...
        && app.FigurePreviewState == "drawn", 'back to Display "trace": the trace rows again, the colormap "auto" stored as "", no image');
    % the Y limits row: the mode drop-down, its lo-hi field only for Fixed
    yOff = FE.yLim.Enable == "off" && string(FE.yLimMode.Value) == "auto" && isequal(string(FE.yLimMode.ItemsData), EphysAnalysisConfig.YLimModes);
    FE.yLimMode.Value = "fixed";
    app.onConfigChanged("figure");
    yOn = FE.yLim.Enable == "on";
    FE.yLim.Value = '0 40';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    oY = app.Config.Figures(1).panels(2).options;
    axY = findPanelAxes(app.FigurePreviewPanel, app.Config.Figures(1).panels(2).id);
    check(yOff && yOn && oY.yLimMode == "fixed" && isequal(oY.yLim, [0 40]) && app.FigurePreviewState == "drawn" && isequal(ylim(axY), [0 40]), ...
        'Y limits: Auto by default (the lo-hi field grayed out); Fixed opens it, and the limits reach the options and the preview''s axis');
    FE.yLim.Value = '[0 50]';
    app.onConfigChanged("figure", FE.yLim);
    yBracket = isequal(app.Config.Figures(1).panels(2).options.yLim, [0 50]);
    FE.yLim.Value = '50 0';
    app.onConfigChanged("figure", FE.yLim);
    check(yBracket && isequal(app.Config.Figures(1).panels(2).options.yLim, [0 50]) && string(FE.yLim.Value) == "0 50" ...
        && startsWith(string(app.StatusBar.Text), "Y limits: "), ...
        'Y limits typed as [0 50] are read; typed high to low they keep the limits the panel had, shown again, and the status bar says why');
    % numbers of many digits are shown in full: an edit of another row does not store them rounded
    exactY = [0.123456 100/3];
    FE.yLim.Value = sprintf('%.17g %.17g', exactY);
    app.onConfigChanged("figure", FE.yLim);
    app.applyFigureEditor();   % as when the figure is opened again
    textY = string(FE.yLim.Value);
    widthY = FE.lineWidth.Value;
    FE.lineWidth.Value = 3;
    app.onConfigChanged("figure", FE.lineWidth);
    check(startsWith(textY, "0.123456 33.33333333") && app.Config.Figures(1).style.LineWidth == 3 ...
        && isequal(app.Config.Figures(1).panels(2).options.yLim, exactY), ...
        "Y limits of many digits are shown in full (" + textY + ") and stay exact when the line width is edited");
    FE.lineWidth.Value = widthY;
    app.onConfigChanged("figure", FE.lineWidth);
    FE.yLimMode.Value = "batch";
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    check(app.Config.Figures(1).panels(2).options.yLimMode == "batch" && FE.yLim.Enable == "off" ...
        && contains(string(app.FigurePreviewLabel.Text), "shared by every observation when generated"), ...
        'Shared by batch reaches the options; the preview draws its own range and its status line says the run shares it');
    FE.yLimMode.Value = "auto";
    FE.yLim.Value = '';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    nAx = numel(figAxes());
    check(any(string(FE.panelType.ItemsData) == "rate") && any(string(FE.panelType.ItemsData) == "tuning") && app.FigurePreviewState == "drawn", ...
        'the panel type drop-down offers Firing rate and Tuning curve');
    app.FigureAutoSlider.Value = 1;   % the automatic preview itself: the panels added are drawn at once
    app.onNewPanel(Type="rate", Where="below");
    pr = app.Config.Figures(1).panels(end);
    check(pr.type == "rate" && isscalar(pr.layers) && pr.layers.source == "units" && pr.layers.binding == "observation" ...
        && app.FigurePreviewState == "drawn" && numel(figAxes()) == nAx + 1 && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'bar')) ...
        && shown(FE.rateDisplay) && shown(FE.measure) && shown(FE.baselineMode) && ~shown(FE.binMs) && ~shown(FE.stack) ...
        && isequal(string(FE.baselineMode.Items), ["none" "subtract" "ratio" "zscore"]) ...
        && secOf("analysis").Title == "Analysis — Firing rate" && secOf("display").Title == "Display — Firing rate" && secOf("axes").Title == "Axes", ...
        'Firing rate, Below: its units layer follows the unit and a bar per trial group is drawn at once; its own rows shown');
    FE.rateDisplay.Value = "points";
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).panels(end).options.display == "points" && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'points')) ...
        && app.FigurePreviewState == "drawn", 'its Display reaches the options and the drawing (points)');
    % the Waveform section: its own, under Panel, for every panel type of spikes; the rate panel's inset from its rows
    secW = app.FigureSections([app.FigureSections.Name] == "waveform");
    check(secW.Visible && secW.Super == "panel" && secW.Key == "" && secW.Title == "Waveform inset on " + app.Config.Figures(1).panels(end).id && shown(FE.waveNote) ...
        && shown(FE.waveMode) && shown(FE.waveFrom) && shown(FE.waveAmp) && shown(FE.waveWidth) && shown(FE.waveLocation) ...
        && ~shown(FE.waveSites) && FE.waveFrom.Enable == "off" && isequal(string(FE.waveAmp.ItemsData), ["unit" "fixed"]), ...
        'a rate panel''s Waveform section (in Panel, no key): its note, Show, Time, Amplitude, Size and place rows, grayed while Off');
    FE.waveMode.Value = "mean";
    FE.waveFrom.Value = -0.5;
    FE.waveAmp.Value = "fixed";
    FE.waveAmpLo.Value = -200;
    FE.waveAmpHi.Value = 80;
    FE.waveWidth.Value = 1.5;
    app.onConfigChanged("figure");
    wr = app.Config.Figures(1).panels(end).options.waveform;
    check(wr.mode == "mean" && isequal(wr.timeMs, [-0.5 Inf]) && wr.ampScale == "fixed" && isequal(wr.ampLim, [-200 80]) && wr.width == 1.5 ...
        && FE.waveAmpLo.Enable == "on" && FE.waveSpikes.Enable == "on" && app.FigurePreviewState == "drawn" ...
        && isfield(app.FigurePreviewResult.panels(end).layers(1).R, 'waveforms'), ...
        'its rows reach options.waveform (a blank end: Inf; the fixed range, its fields open) and the preview reads the waveforms');
    FE.waveMode.Value = "off";
    app.onConfigChanged("figure");
    app.onNewPanel(Type="tuning", Where="below");
    pt = app.Config.Figures(1).panels(end);
    Lt = app.FigurePreviewResult.panels(end).layers(1);
    check(pt.type == "tuning" && pt.layers.binding == "observation" && app.FigurePreviewState == "drawn" && numel(figAxes()) == nAx + 2 ...
        && Lt.skip == "" && Lt.R.param == "Depth" && ~isempty(findall(app.FigurePreviewPanel, 'Tag', 'curve')) ...
        && shown(FE.param) && shown(FE.waveMode) && ~shown(FE.rateDisplay) ...
        && secOf("analysis").Title == "Analysis — Tuning curve" && secOf("display").Title == "Display — Tuning curve", ...
        'Tuning curve, Below: drawn at once over the figure''s group-by parameter (Depth), its Parameter rows shown');
    app.FigureAutoSlider.Value = 0;   % Auto off again: no redraw per edit
    FE.param.Value = 'Depth';
    FE.seriesParam.Value = 'TrialType';
    app.onConfigChanged("figure");
    app.refreshFigurePreview(Force=true);
    ot = app.Config.Figures(1).panels(end).options;
    check(ot.param == "Depth" && ot.seriesParam == "TrialType" && app.FigurePreviewState == "drawn" ...
        && app.FigurePreviewResult.panels(end).layers(1).R.seriesParam == "TrialType", ...
        sprintf('its Parameter and series reach the options and the drawing (%s / %s; preview %s: %s)', ot.param, ot.seriesParam, ...
        app.FigurePreviewState, string(app.FigurePreviewLabel.Text)));
    % a type change takes the new type's display (it means other things on rate and PSTH panels; a continuous panel has none);
    % the stack and its spacing mean the same everywhere: carried, but a value the new type does not take
    kr = numel(app.Config.Figures(1).panels) - 1;   % the rate panel (its display "points")
    app.onPanelSelected(kr);
    FE.panelType.Value = "continuous";
    app.onPanelTypeChanged();
    o1 = app.Config.Figures(1).panels(kr).options;
    check(~app.FigureSections([app.FigureSections.Name] == "waveform").Visible, 'a continuous panel (no spikes) has no Waveform section');
    FE.panelType.Value = "rate";
    app.onPanelTypeChanged();
    o2 = app.Config.Figures(1).panels(kr).options;
    FE.panelType.Value = "psth";
    app.onPanelTypeChanged();
    FE.stackSpacing.Value = 1.5;
    app.onConfigChanged("figure");
    o3 = app.Config.Figures(1).panels(kr).options;
    FE.panelType.Value = "continuous";
    app.onPanelTypeChanged();
    FE.stack.Value = "items";
    app.onConfigChanged("figure");
    o4 = app.Config.Figures(1).panels(kr).options;
    FE.panelType.Value = "psth";
    app.onPanelTypeChanged();
    o5 = app.Config.Figures(1).panels(kr).options;
    I5 = app.Config.validate(CheckPaths=false);
    check(~isfield(o1, 'display') && o1.stack == "off" && o1.stackSpacing == 1.1 && o2.display == "bar" && ~isfield(o2, 'stack') ...
        && o3.stackSpacing == 1.5 && o4.stackSpacing == 1.5 && o4.stack == "items" && o5.stackSpacing == 1.5 && o5.stack == "off" ...
        && o5.display == "trace" ...
        && ~any(startsWith(I5.Field, app.Config.Figures(1).id + "." + app.Config.Figures(1).panels(kr).id + ".options") & I5.Severity == "error"), ...
        sprintf(['rate -> continuous -> rate -> PSTH -> continuous -> PSTH: each takes its own display; the stack spacing is carried, a ' ...
        'continuous panel''s "items" is not (a PSTH takes off or groups) (%g, %s, %g, %s %g, %s %g; preview %s)'], o1.stackSpacing, ...
        o2.display, o3.stackSpacing, o4.stack, o4.stackSpacing, o5.stack, o5.stackSpacing, app.FigurePreviewState));
    FE.panelType.Value = "rate";
    app.onPanelTypeChanged();
    app.onPanelSelected(numel(app.Config.Figures(1).panels));
    app.onRemovePanel();
    app.onPanelSelected(numel(app.Config.Figures(1).panels));
    app.onRemovePanel();
    app.refreshFigurePreview(Force=true);
    check(numel(app.Config.Figures(1).panels) == 2 && app.FigurePreviewState == "drawn", ...
        'the tuning and rate panels removed again');
    clear restoreAutoLimit
end

if S.sec("5d.scan", "a scan makes the observation list again (the same dataset active)")
    app.selectDataset(find(app.Ticked, 1));
    oldT = app.FigureObservations;
    stale = oldT;
    stale.label(:) = "stale";
    app.FigureObservations = stale;
    app.onScan();
    T1 = figureObservations(app.Runner.source(app.ActiveIdx), app.Config.figureFor(1));
    check(app.ActiveIdx == find(app.Ticked, 1) && istable(app.FigureObservations) && isequal(app.FigureObservations.label, T1.label) ...
        && ~any(app.FigureObservations.label == "stale"), 'Scan lists the observations again on the new runner, even with the same dataset active');
    app.refreshFigurePreview(Force=true);
end

if S.sec("5d.saveprefs", "save, reopen; the preferences restored by a new app; Remove")
    savedConfig();
    app.onFigureSectionToggled("analysis");
    app.onFigureSuperToggled("look");
    app.onFigureSubheadingToggled("observations", "responseTest", false);   % starts folded away: this one is left open
    app.FigureAutoSlider.Value = 0.35;
    app.onFigureAutoRedrawChanged();
    workersDefault = app.WorkersSpinner.Value;
    app.WorkersSpinner.Value = 2;
    app.WorkersSpinner.ValueChangedFcn(app.WorkersSpinner, []);
    units0 = app.FigureRectUnits;
    FE.rectUnits.Value = "in";
    FE.rectUnits.ValueChangedFcn(FE.rectUnits, []);
    FE.snap.Value = false;
    FE.snapStep.Value = 0.25;
    FE.snapStep.ValueChangedFcn(FE.snapStep, []);
    foldedNow = strings(1, 0);   % the collapsible sub-headings still folded (the earlier sections may have opened the auROC or Tapers group)
    for sf = app.FigureSections
        foldedNow = [foldedNow sf.Name + "." + sf.SubKey(sf.Sub & sf.SubCollapsible & sf.Collapsed)]; %#ok<AGROW>
    end
    app.onSaveConfig();
    app2 = EphysFigGenApp(Splash=true);
    H2 = app2.Splash.History;
    check(app2.Splash.Window ~= "" && ~app2.Splash.isOpen() && isempty(findall(groot, 'Tag', 'AppSplash')) ...
        && app2.Fig.Visible == "on" && all(ismember(["window" "config" "scan" "dataset" "show"], H2.Step)), ...
        'Splash=true: the splash window shows the steps (the last config opened, its scan, the first dataset) and closes when the window shows');
    kept = isscalar(app2.Config.Figures) && isequaln(app2.Config.Figures, app.Config.Figures) && app2.SelectedFigure == 1 ...
        && string(figureNode(app2.FiguresTree, 1).Text) == app.Config.Figures(1).id + "  (2 panels)";
    restored = abs(app2.FigureAutoSlider.Value - 0.35) < 1e-9 && app2.FigureAutoLast == app2.FigureAutoSlider.Value ...
        && contains(string(app2.FigureAutoSlider.Tooltip), "under 1.1 s") && ~app2.FigureSections([app2.FigureSections.Name] == "analysis").Expanded ...
        && app2.FigureSections([app2.FigureSections.Name] == "layers").Expanded ...
        && isequal([app2.FigureSupers.Expanded], [true true false]) && ~shown(app2.FigureEditor.fontSize);
    subOpen = ~app2.FigureSections([app2.FigureSections.Name] == "observations").Collapsed(find(app2.FigureSections([app2.FigureSections.Name] == "observations").SubKey == "responseTest", 1));
    workersKept = app2.WorkersSpinner.Value;
    snapKept = app2.FigureRectUnits == "in" && ~app2.FigureSnap && isequal(app2.FigureSnapStep, struct('value', 0.25, 'units', "in")) ...
        && string(app2.FigureEditor.rectUnits.Value) == "in" && ~app2.FigureEditor.snap.Value && app2.FigureEditor.snapStep.Value == 0.25 ...
        && string(app2.FigureEditor.snapUnits.Text) == "in";
    closeApp(app2);
    check(subOpen && isequal(sort(string(AppPrefs.getpref(g, 'FigureSubheadingsCollapsed'))), sort(foldedNow)) && ~ismember("observations.responseTest", foldedNow), ...
        'a new app restores the Response test sub-heading left open (FigureSubheadingsCollapsed holds the folded ones: the auROC and Tapers groups of Analysis that were not opened)');
    AppPrefs.setpref(g, 'FigureSubheadingsCollapsed', {'observations.responseTest', 'observations.unitFilter', 'gone.old'});   % a plain one and a stale name are ignored
    app3 = EphysFigGenApp();
    sO3 = app3.FigureSections([app3.FigureSections.Name] == "observations");
    sA3 = app3.FigureSections([app3.FigureSections.Name] == "analysis");
    sL3 = app3.FigureSections([app3.FigureSections.Name] == "latency");
    check(sO3.Collapsed(sO3.SubKey == "responseTest") && ~any(sO3.Collapsed(sO3.SubKey ~= "responseTest")) && ~any(sA3.Collapsed) && ~sL3.Collapsed(sL3.SubKey == "onset"), ...
        'the sub-headings'' preference: the folded one is folded, a sub-heading that cannot fold and a name that is none are ignored, the auROC and Tapers groups left out are open');
    closeApp(app3);
    app.savePreferences();
    check(workersDefault == 4 && workersKept == 2, sprintf(['the Export tab''s Workers: 4 by default, and a new app ' ...
        'restores the number set (%g, then %g)'], workersDefault, workersKept));
    app.WorkersSpinner.Value = workersDefault;
    app.WorkersSpinner.ValueChangedFcn(app.WorkersSpinner, []);
    check(~startsWith(app.Fig.Name, "*") && kept, 'saved and opened again, the config keeps the figure');
    check(restored, 'a new app restores the Figures tab''s Auto (0.35: under 1.1 s), collapsed section and collapsed supersection (Look)');
    check(snapKept, 'a new app restores the Layout section''s Units (in), Snap (off) and its step (0.25 in)');
    FE.rectUnits.Value = units0;
    FE.rectUnits.ValueChangedFcn(FE.rectUnits, []);
    FE.snap.Value = true;
    FE.snapStep.Value = 0.5;
    FE.snapStep.ValueChangedFcn(FE.snapStep, []);
    app.FigureAutoSlider.Value = 1;
    app.onFigureAutoRedrawChanged();
    app.onFigureSectionToggled("analysis");
    app.onFigureSuperToggled("look");
    app.onFigureSubheadingToggled("observations", "responseTest", true);
    app.onRemoveFigure();
    check(isempty(app.Config.Figures) && isempty(findall(app.FiguresTree, 'Type', 'uitreenode')) && app.FigurePreviewState == "idle" && ~shown(FE.id) ...
        && app.RemoveFigureButton.Enable == "off" && ~any(arrayfun(@(u) shown(u.Header), app.FigureSupers)) ...
        && isempty(findall(app.FigurePreviewPanel, 'Tag', 'previewPanelMark')), ...
        'Remove takes the figure away; the editor (its supersection headers too) and preview (its outline too) are empty');
end

if S.sec("5d.spectrum", "a spectrum panel and a spectrogram panel (Chronux: the bundled copy, on the path for these checks only)")
    savedConfig();
    noFigures();
    app.selectTab(app.TabFigures);   % (run alone: the editor's rows are shown on the Figures tab only)
    app.FigureAutoSlider.Value = 0;   % no redraw per edit (as 5d.add leaves it)
    spPath = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        spPath = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(spPath);
    end
    if ~ChronuxDataset.hasChronux()
        fprintf('  SKIP: Chronux is not on the path: the spectrum panel is not tested\n');
    else
        app.onAddFigure("blank");
        app.refreshFigurePreview(Force=true);
        check(app.FigurePreviewState ~= "failed", 'a blank figure previews without failing (no axes for the aesthetics editor to read)');
        app.onNewPanel(Type="spectrum", Where="below");
        app.refreshFigurePreview(Force=true);
        fs1 = app.Config.Figures(1);
        spAx = findall(app.FigurePreviewPanel, 'Type', 'axes', 'Tag', 'axes');
        spTr = findall(app.FigurePreviewPanel, 'Tag', 'trace');
        spKind = "";
        if isstruct(app.FigurePreviewResult) && isstruct(app.FigurePreviewResult.panels(1).layers(1).R)
            spKind = string(app.FigurePreviewResult.panels(1).layers(1).R.kind);
        end
        spX = "";
        if ~isempty(spAx); spX = strjoin(string(spAx(1).XLabel.String), " "); end
        if app.FigurePreviewState ~= "drawn"   % say why in the check's message
            spX = strjoin(string(get(findall(app.FigurePreviewPanel, 'Type', 'uilabel'), 'Text')), " | ");
        end
        check(isscalar(fs1.panels) && fs1.panels.type == "spectrum" && fs1.panels.layers.source == "units" ...
            && fs1.panels.layers.binding == "observation" && app.FigurePreviewState == "drawn" && ~isempty(spAx) && ~isempty(spTr) ...
            && spX == "Frequency (Hz)" && spKind == "chronuxSpikeSpectrum", ...
            sprintf('a Power spectrum panel added from the drop-down: the observed unit''s spike spectrum, previewed (%s, %d axes, %d traces, x "%s", %s)', ...
            app.FigurePreviewState, numel(spAx), numel(spTr), spX, spKind));
        sAn = secOf("analysis");
        kTp = find(sAn.Sub & sAn.SubKey == "tapers", 1);
        tapFolded = sAn.Collapsed(kTp) && ~shown(FE.spTaperMode) && shown(sAn.SubButton{kTp});   % the Tapers group starts folded away
        app.onFigureSubheadingToggled("analysis", "tapers", false);
        check(tapFolded && shown(FE.spTaperMode) && shown(FE.spTW) && shown(FE.spErr) && shown(FE.spScale) && shown(FE.spTimeBase) && shown(FE.spSpikeFs) ...
            && ~shown(FE.spRangeFrom) && ~shown(FE.spWin) && ~shown(FE.spShowPhase) && ~shown(FE.binMs) && ~shown(FE.baselineMode) ...
            && shown(FE.yLim) && FE.spTW.Enable == "on" && FE.spW.Enable == "off" && ~shown(FE.spFreqScale) ...
            && secOf("analysis").Title == "Analysis — Power spectrum" && secOf("display").Title == "Display — Power spectrum", ...
            ['its options show the Chronux rows: tapers, error, scale, time base, spike rate (no range on epochs, no moving window, ' ...
            'no spectrogram frequency axis)']);
        FE.spTW.Value = 2;
        FE.spK.Value = 3;
        FE.spFmax.Value = 80;
        FE.spScale.Value = "linear";
        FE.spTimeBase.Value = "range";
        FE.spSegment.Value = 1;
        app.onConfigChanged("figure");
        app.refreshFigurePreview(Force=true);
        o1 = app.Config.Figures(1).panels.options;
        R1 = app.FigurePreviewResult.panels.layers.R;
        check(o1.TW == 2 && o1.K == 3 && isequal(o1.fpass, [0 80]) && o1.scale == "linear" && o1.timeBase == "range" && o1.segmentSec == 1 ...
            && shown(FE.spRangeFrom) && shown(FE.spSegment) && app.FigurePreviewState == "drawn" && R1.tapers.TW == 2 && R1.tapers.K == 3 ...
            && max(R1.f) <= 80 && R1.timeBase.mode == "range", ...
            'its rows reach the config (tapers, frequency range, scale, the range time base) and the preview is computed with them');
        FE.addSource.Value = "AUX";
        FE.addSource.ValueChangedFcn(FE.addSource, []);
        app.onAddLayer();
        FE.layerBinding.Value = "fixed";
        app.onConfigChanged("figure");
        aggOffered = string(FE.layerAggregate.ItemsData);
        FE.layerAggregate.Value = "magnitude";
        app.onConfigChanged("figure");
        app.refreshFigurePreview(Force=true);
        La = app.Config.Figures(1).panels.layers(end);
        Ra = app.FigurePreviewResult.panels.layers(end).R;
        listed = string(FE.layerList.Items);
        check(isequal(aggOffered, ["each" "magnitude"]) && shown(FE.layerAggregate) && La.source == "AUX" && La.aggregate == "magnitude" ...
            && app.FigurePreviewState == "drawn" && isstruct(Ra) && isequal(Ra.names, "magnitude of 3 AUX channels") ...
            && endsWith(listed(end), "(magnitude)"), ...
            'a fixed AUX layer on a spectrum panel: Aggregate offers each channel or their vector magnitude, which reaches the config, the Layers list and the preview');
        FE.layerSource.Value = "CSD";
        app.onConfigChanged("figure");
        Lc = app.Config.Figures(1).panels.layers(end);
        check(Lc.source == "CSD" && Lc.aggregate == "each" && ~shown(FE.layerAggregate) && FE.probeButton.layerChannels.Enable == "off" ...
            && endsWith(string(FE.layerList.Items{end}), "CSD, fixed: all points"), ...
            ['the layer switched to the CSD: no Aggregate row (its points are no vector''s axes: the magnitude goes back to each), ' ...
            'Probe... off (its channels are its points), the Layers list counts points']);
        FE.layerSource.Value = "units";
        app.onConfigChanged("figure");
        check(app.Config.Figures(1).panels.layers(end).aggregate == "each" && ~shown(FE.layerAggregate), ...
            'the layer switched to units there: no Aggregate row, and the magnitude goes back to each');
        app.onRemoveLayer();   % the spectrum panel's one layer again
        app.onNewPanel(Type="spectrogram", Where="below");
        sgSrc = string(FE.layerSource.ItemsData);
        FE.layerSource.Value = "units";
        app.onConfigChanged("figure");
        app.refreshFigurePreview(Force=true);
        ps = app.Config.Figures(1).panels;
        k2 = find([ps.type] == "spectrogram", 1);
        sgKind = "";
        if isstruct(app.FigurePreviewResult) && isstruct(app.FigurePreviewResult.panels(k2).layers(1).R)
            sgKind = string(app.FigurePreviewResult.panels(k2).layers(1).R.kind);
        end
        check(isscalar(k2) && isequal(sgSrc, ["LFP" "MUA" "SPIKE" "AUX" "CSD" "units" "detected" "events"]) && ps(k2).layers(1).source == "units" ...
            && ps(k2).layers(1).binding == "observation" && app.FigurePreviewState == "drawn" && sgKind == "chronuxSpikeSpecgram" ...
            && shown(FE.spSpikeFs) && shown(FE.spWin), ...
            sprintf(['a Spectrogram panel offers sorted units and detected spikes after the signals; switched to units, it previews ' ...
            'the observed unit''s spike spectrogram, with the spike rate row (%s, %s)'], app.FigurePreviewState, sgKind));
        fsShown = shown(FE.spFreqScale) && FE.spFreqScale.Value == "linear";
        K0 = app.Runner.FigureCache;
        FE.spFreqScale.Value = "log";
        app.onConfigChanged("figure", FE.spFreqScale);
        app.refreshFigurePreview(Force=true);
        K1 = app.Runner.FigureCache;
        isNew = arrayfun(@(e) ~any(arrayfun(@(o) o.kind == e.kind && isequaln(o.key, e.key), K0)), K1);
        axSg = findPanelAxes(app.FigurePreviewPanel, ps(k2).id);
        sgTicks = string(axSg.YTickLabel);
        check(fsShown && app.Config.Figures(1).panels(k2).options.freqScale == "log" && app.FigurePreviewState == "drawn" ...
            && ~any(isNew) && any(sgTicks == "10") && all(ismember(sgTicks, ["1" "2" "5" "10" "20" "50" "100"])), ...
            sprintf(['the spectrogram''s Frequency axis (Axes) set to logarithmic reaches the config and redraws the preview ' ...
            'with its ticks in Hz (%s), computing nothing again (%d new in the cache)'], strjoin(sgTicks, ", "), nnz(isNew)));
        app.onRemoveFigure();
        app.onSaveConfig();
    end
    if spPath ~= ""; rmpath(spPath); end
    app.FigureAutoSlider.Value = 1;   % the automatic preview on again at the end of 5d, as the tab starts
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5e", "Copy settings... for figures: one setting, one figure onto another (out of date, not drawn), the window (From, the tree, Find, the figures ticked), Undo, into a design")
    savedConfig();
    noFigures();
    autoAlways(app);   % a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    app.selectTab(app.TabFigures);
    app.CopyUnticked = string.empty(1, 0);
    app.CopyTargets = string.empty(1, 0);
    lookOf = @(k) app.FigureTreeMarks.look([app.FigureTreeMarks.nodes.NodeData] == k);
    app.onAddFigure("rasterPsth");
    want = app.Config.Figures(1);
    check(app.CopyFigureButton.Enable == "on" && string(app.CopyFigureButton.Text) == "Copy settings..." && want.id == "Raster+PSTH units", ...
        'Copy settings... is on with one figure (its look can go into a design)');
    app.onAddFigure("heatmap");
    app.onAddFigure("psth");
    cx = app.gatherConfig();
    cx.Figures(2).style.FontSize = 15;
    cx.Figures(2).panels(1).options.bins.BinSec = 0.05;
    app.applyConfig(cx);
    ids = app.Config.figureIds();
    app.onFigureSelected(1);
    hid = ids(2);   % "Heatmap units": a fixed units layer, the dataset observed
    app.onCopyFigureSettings(From=hid, Settings="style.FontSize");
    f1 = app.Config.Figures(1);
    check(hid == "Heatmap units" && f1.id == "Raster+PSTH units" && f1.style.FontSize == 15 && isequal([f1.panels.type], [want.panels.type]) ...
        && f1.style.LineWidth == want.style.LineWidth && contains(string(app.StatusBar.Text), "Copied 1 setting(s) from Heatmap units onto Raster+PSTH units") ...
        && app.FigureHistory.undoLabel() == "Copy settings from Heatmap units to Raster+PSTH units" && app.FigurePreviewState == "drawn", ...
        sprintf(['From= and Settings= copy the font size alone onto the figure selected (the panels and the rest stay), one ' ...
        'step of Undo; the preview follows (figures %s; font %g; status "%s"; undo "%s"; preview %s)'], strjoin(ids, ", "), ...
        f1.style.FontSize, string(app.StatusBar.Text), app.FigureHistory.undoLabel(), app.FigurePreviewState));

    % one figure onto another not shown: its kept preview marked out of date, nothing drawn
    app.onFigureSelected(3);   % drawn (Auto) and kept
    app.onFigureSelected(1);
    fresh3 = lookOf(3) == "fresh";
    app.onCopyFigureSettings(Settings="style.FontSize", To=ids(2:3));
    F5e = app.Config.Figures;   % (not F: the fixture)
    check(fresh3 && F5e(3).style.FontSize == 15 && lookOf(3) == "stale" && lookOf(1) == "fresh" && app.FigurePreviewState == "drawn" ...
        && app.FigureHistory.undoLabel() == "Copy settings from Raster+PSTH units to PSTH units" && contains(string(app.StatusBar.Text), "onto PSTH units."), ...
        ['the figure shown onto two: the heat map has the font size already, the PSTH figure takes it; its kept preview is marked out ' ...
        'of date, nothing is drawn']);
    app.onUndoRedo("undo");
    check(app.Config.Figures(3).style.FontSize ~= 15 && app.Config.Figures(1).style.FontSize == 15, 'Undo takes the copy back, one step');

    % the window: From the heat map, None, the alignment and the layout ticked, Find, onto the figure selected
    answerDialog('Copy figure settings', @copyFigureDialog);
    app.onCopyFigureSettings();
    seen = getappdata(groot, 'copyFigureSeen');
    if isappdata(groot, 'copyFigureSeen'); rmappdata(groot, 'copyFigureSeen'); end
    f1 = app.Config.Figures(1);
    check(isstruct(seen) && seen.count == "4 setting(s) onto 1 figure(s)" && isequal(seen.targets, "Raster+PSTH units  (2 panels), shown") ...
        && isequal(seen.found, "Font size = 15") && seen.from == "Heatmap units  (1 panels)" ...
        && f1.id == "Heatmap units (2)" && isequal([f1.panels.type], "heatmap") && f1.panels.options.bins.BinSec == 0.05 && app.SelectedPanel == 1 ...
        && f1.style.FontSize == 15, ...
        ['the window: From the heat map ticks the figure selected; Find shows the font size alone; the alignment and the layout ticked ' ...
        'copy the heat map''s panels, their options too, and the automatic id follows ("Heatmap units (2)")']);
    check(ismember("style.FontSize", app.CopyUnticked) && ~ismember("alignment.ref", app.CopyUnticked) && isequal(app.CopyTargets, "Heatmap units (2)"), ...
        'the ticks are remembered for the next time: the settings left unticked, the figure ticked (by the id it follows)');

    % into a design
    cx = app.gatherConfig();
    cx.Figures(1).style.Colormap = "turbo";
    app.applyConfig(cx);
    app.onCopyFigureSettings(Design="Copied look");
    Dc = PlotDesign.load("Copied look");
    check(Dc.source == "mine" && Dc.sequential == "turbo" && isequal(size(Dc.palette), [7 3]) && PlotDesign.currentName() ~= "Copied look" ...
        && contains(string(app.StatusBar.Text), "into design Copied look"), ...
        'Design= copies the figure''s look (its group colors) into a new design of yours, not chosen');
    app.onDeleteDesign("Copied look", Confirm=false);
    noFigures();
    check(isempty(app.Config.Figures), 'every figure removed');
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restoreAutoLimit
end

if S.sec("5f", "Generate a figure; figures on the Export tab")
    savedConfig();
    noFigures();
    exported();
    autoAlways(app);   % a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    app.selectTab(app.TabFigures);
    bcol = app.FigurePreviewButton.Parent;   % the column of buttons, left of the Dataset, Observation and Favorites rows
    check(app.FigureRedrawAllButton.Enable == "off" && app.GenerateFigureMenu.Enable == "off" && app.FigureExportPreviewColumnButton.Enable == "off" ...
        && app.TestReportButton.Enable == "off" ...
        && app.FigureRedrawAllButton.Parent == bcol && app.FigureExportPreviewColumnButton.Parent == bcol && app.FigureAutoSlider.Parent.Parent == bcol ...
        && isequal(app.FigurePreviewButton.Layout.Row, 1) && isequal(app.FigureRedrawAllButton.Layout.Row, 2) && isequal(app.FigureExportPreviewColumnButton.Layout.Row, 3) ...
        && isequal(app.FigureRedrawAllButton.BackgroundColor, app.FigurePreviewButton.BackgroundColor) ...
        && app.GenerateFigureMenu.Parent == app.FileMenu && app.GenerateFigureMenu.Accelerator == "G" ...
        && app.FigureObsPrevButton.Parent == app.FigureObsNextButton.Parent && app.FigureObsPrevButton.Parent.Parent == bcol ...
        && app.FigureObsPrevButton.Layout.Row == 1 && app.FigureObsNextButton.Layout.Row == 1 ...
        && bcol.Parent == app.FiguresDatasetDropDown.Parent.Parent && max(bcol.Layout.Column) < min(app.FiguresDatasetDropDown.Parent.Layout.Column) ...
        && isequal(bcol.Layout.Row, [1 3]), ...
        ['Preview, Redraw All (colored as it is, under Preview), Export preview (under Redraw All; both off with no figure), Auto and < > ' ...
        '(on one row) form a column left of Dataset, Observation and Favorites; File > Generate selected figure (Ctrl+G) and the Export tab''s Test report are off too']);
    mods = {'control'};
    if ismac; mods = {'command'}; end
    report0 = app.LastReportFiles;
    app.onKeyPress(pressed('u', mods));
    check(isequal(app.LastReportFiles, report0) && ~app.Running, 'Ctrl+U does nothing while Test report is off');
    app.onAddFigure("rasterPsth");
    kG = app.SelectedFigure;
    fid = app.Config.Figures(kG).id;
    gIdx = app.tickedDatasetIndices();
    gSpec = app.Config.figureFor(fid);
    gX = app.gatherConfig().Export;
    want = strings(0, 1);
    nObsWant = 0;
    for kk = gIdx
        name = app.Runner.Names(kk);
        Tk = figureObservations(app.Runner.source(kk), gSpec);
        nObsWant = nObsWant + height(Tk);
        for i = 1:height(Tk)
            base = fullfile(outRoot, name, figureOutputName(gX.FilenamePattern, name, gSpec, Tk(i, :), i, height(Tk)));
            want = [want; reshape(base + "." + gX.Formats, [], 1)]; %#ok<AGROW>
        end
    end
    check(app.GenerateFigureMenu.Enable == "on" && numel(gIdx) == 2 && nObsWant >= 2, ...
        sprintf('Generate is on with %s selected (%d observation(s) on the %d ticked datasets)', fid, nObsWant, numel(gIdx)));
    R = app.onGenerateFigure();
    T = app.ResultsTable.Data;
    check(istable(R) && height(R) == numel(gIdx) && all(R.Kind == "figure") && all(R.Plot == fid) && all(R.Status == "done") ...
        && sum(arrayfun(@(s) sscanf(char(s), '%d', 1), R.Message)) == nObsWant && all(isfile(want)) ...
        && height(T) == height(R) && all(string(T.Kind) == "figure") && all(ismember(["Subject" "Date"], string(T.Properties.VariableNames))), ...
        sprintf('Generate draws %s for every observation on both datasets: %d file(s) in the Export folder, the results table shows its figure rows', fid, numel(want)));
    check(startsWith(string(app.StatusBar.Text), sprintf("Generated %s: %d observation(s) on %d dataset(s), %d file(s) in ", fid, nObsWant, numel(gIdx), numel(want))) ...
        && app.OpenFolderButton.Enable == "on" && app.ToolbarFolderTool.Enable == "on" && app.OpenReportButton.Enable == "off" ...
        && ~app.Running && app.GenerateFigureMenu.Enable == "on" && app.FigureRedrawAllButton.Enable == "on" && app.RunButton.Enable == "on" && app.CancelButton.Enable == "off" ...
        && app.Tabs.SelectedTab == app.TabFigures && app.Config.Figures(kG).enabled, ...
        'the status bar counts observations, datasets and files; Open figure folder is on, no report; the buttons are back');
    % Cancel during a generate
    delete(want{:});
    setappdata(groot, 'genProbe', []);
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) cancelGenerate(t, app));
    start(tm);
    Rc = app.onGenerateFigure();
    stop(tm); delete(tm);
    pr = getappdata(groot, 'genProbe');
    rmappdata(groot, 'genProbe');
    check(isstruct(pr) && pr.generate == "off" && pr.redraw == "off" && pr.run == "off" && pr.cancel == "on" && contains(pr.preview, "A run is going") ...
        && pr.state ~= "computing", 'while it runs, Generate, Redraw All and Run are off, Cancel is on, and the preview computes nothing');
    check(istable(Rc) && height(Rc) == numel(gIdx) && all(Rc.Status == "canceled") && height(app.ResultsTable.Data) == height(Rc) ...
        && startsWith(string(app.StatusBar.Text), "Generating " + fid + " was canceled") && ~app.Running && app.GenerateFigureMenu.Enable == "on", ...
        'Cancel during a generate: its rows are canceled, the status bar says so, Generate is on again');
    % the plan and a run from the Export tab
    P = app.onPlan();
    pf = P(P.Kind == "figure", :);
    check(height(pf) == numel(gIdx) && all(pf.Plot == fid) && all(pf.Source == "unit") && all(pf.Enabled) ...
        && height(app.IssuesTable.Data) == height(P) && contains(string(app.StatusBar.Text), sprintf("Plan: %d of %d figure run(s) will draw", numel(gIdx), numel(gIdx))), ...
        'Plan lists the figure on each ticked dataset (Kind "figure", Source "unit") and the status bar counts its runs');
    R = app.onRunExport();
    rf = R(R.Kind == "figure", :);
    check(height(R) == numel(gIdx) && height(rf) == numel(gIdx) && all(rf.Plot == fid) && all(rf.Status == "done") ...
        && all(isfile(want)) && contains(app.RunLabel.Text, sprintf("%d done", height(R))), ...
        'Run from the Export tab draws the enabled figure: one figure row per dataset');
    % a figure that is off is generated all the same, for that run only
    app.selectTab(app.TabFigures);
    FE.enabled.Value = false;
    app.onConfigChanged("figure");
    R = app.onGenerateFigure();
    check(~app.Config.Figures(kG).enabled && istable(R) && height(R) == numel(gIdx) && all(R.Status == "done") ...
        && contains(string(app.StatusBar.Text), fid + " is off, so it was switched on for this run only") ...
        && endsWith(string(figureNode(app.FiguresTree, kG).Text), "(off)") && ~app.Runner.Config.Figures(kG).enabled, ...
        'Generate on a figure that is off draws it (not skipped), says so, and the config keeps it off');
    % another ticked figure's error does not stop Generate of the selected one
    app.onAddFigure("psth");
    app.onFigureSelected(kG);   % the figure broken next is not the one shown
    cfgGood = app.Config;
    cfgBad = cfgGood;
    cfgBad.Figures(end).panels(1).options.yLimMode = "fixed";   % with no yLim: an error of that figure
    app.changeFigures(cfgBad, "Break the second figure");
    bad5f = app.Config.validate();
    wasCapture5f = AppDialog.capture(true);   % the run's warnings alert (the other figure's problem) is kept, not shown
    R = app.onGenerateFigure();
    AppDialog.capture(wasCapture5f);
    AppDialog.captured(Clear=true);
    check(any(bad5f.Severity == "error" & endsWith(bad5f.Field, ".options.yLim")) && istable(R) && height(R) == numel(gIdx) ...
        && all(R.Plot == fid) && all(R.Status == "done") && app.Config.Figures(end).enabled, ...
        'Generate draws the selected figure while another ticked figure has an error, and leaves that figure ticked');
    app.changeFigures(cfgGood, "Mend the second figure");
    app.onFigureSelected(numel(app.Config.Figures));
    app.onRemoveFigure();
    app.selectTab(app.TabFigures);
    app.onFigureSelected(kG);
    % Test report: every enabled figure (and the selected one, though off) for the unit picked, an HTML report in a
    % temporary folder; a channel figure draws the unit's channel, a figure of the dataset draws the dataset; in the
    % report's Order, here by unit (the Export tab's drop-down)
    app.onAddFigure("continuous");
    app.onAddFigure("heatmap");
    app.onFigureSelected(kG);
    app.FigureObservationDropDown.Value = 2;
    app.onFigureObservationChanged();
    uT = app.FigureObservations;
    uLabel = uT.label(2);
    check(app.TestReportButton.Enable == "on" && app.TestReportButton.Text == "Test report" && uT.kind(2) == "unit" ...
        && app.TestReportButton.Parent == app.RunButton.Parent && app.TestReportButton.Layout.Column == app.RunButton.Layout.Column - 1, ...
        'Test report is on with a unit picked, left of Run on the Export tab');
    check(app.ReportControls.Order.Value == "figure" && isequal(app.ReportControls.Order.ItemsData, ["figure" "unit"]), ...
        'the Export tab''s report Order is By figure by default, or By unit');
    RC = app.ReportControls;
    check(RC.FiguresPerPage.Value == 1 && isequal(RC.FiguresPerPage.Limits, [1 16]) && RC.PageSize.Value == "letter" ...
        && isequal(RC.PageSize.ItemsData, ["letter" "a4"]) && RC.PageOrientation.Value == "auto" ...
        && isequal(RC.PageOrientation.ItemsData, ["auto" "portrait" "landscape"]), ...
        'the Export tab''s figures per page is 1 by default (up to 16), on Letter or A4, Best fit, portrait or landscape');
    RC.FiguresPerPage.Value = 4;
    RC.PageSize.Value = "a4";
    RC.PageOrientation.Value = "landscape";
    pp = app.gatherReportSection();
    app.applyReportSection(app.Config.Report);
    check(pp.FiguresPerPage == 4 && pp.PageSize == "a4" && pp.PageOrientation == "landscape" ...
        && RC.FiguresPerPage.Value == 1 && RC.PageSize.Value == "letter" && RC.PageOrientation.Value == "auto", ...
        'figures per page, the paper and the orientation go to the config''s Report section, and come back from it');
    app.ReportControls.Order.Value = "unit";
    nTicked = numel(app.tickedDatasetIndices());
    [Ru, fu] = app.onTestReport(Open=false);
    app.ReportControls.Order.Value = "figure";
    uKinds = arrayfun(@(f) EphysAnalysisConfig.observeKind(f), app.Config.Figures);
    okRows = true;
    for q = 1:numel(app.Config.Figures)
        rq = Ru(Ru.Plot == app.Config.Figures(q).id, :);
        if uKinds(q) == "dataset" || q == kG
            okRows = okRows && isscalar(rq.Status) && rq.Status == "done" && rq.Message == "1 observation(s)";
        else   % what is on the unit's channel, or why nothing is
            okRows = okRows && isscalar(rq.Status) && (rq.Status == "done" || rq.Status == "skipped" && startsWith(rq.Message, "no "));
        end
    end
    uHtml = string(fileread(fu));
    dsName = app.Runner.Names(app.ActiveIdx);
    check(istable(Ru) && height(Ru) == 3 && all(Ru.Dataset == dsName) && okRows && any(uKinds == "dataset") ...
        && isfile(fu) && endsWith(fu, "test_report.html") && startsWith(fu, string(tempdir)) && ~startsWith(fu, string(outRoot)) ...
        && contains(uHtml, fid) && isempty(dir(fullfile(outRoot, '**', 'test_report*'))) ...
        && isequal(app.LastReportFiles, fu) && ~app.Config.Figures(kG).enabled && nTicked == numel(app.tickedDatasetIndices()), ...
        sprintf('Test report draws the three figures for %s on the active dataset only (the dataset''s figure for the dataset), into a temporary HTML report; the output folder untouched, the figure kept off', uLabel));
    check(contains(uHtml, "<h3 class=""obs"">" + htmlEscape(uLabel) + "</h3>") && contains(uHtml, "<h3 class=""obs"">" + htmlEscape(dsName) + "</h3>") ...
        && contains(uHtml, "test report, " + htmlEscape(uLabel) + " on " + htmlEscape(dsName)), ...
        'by unit, the report heads the unit''s figures with its label and the dataset''s figure with the dataset''s name; its title names the unit');
    check(startsWith(string(app.StatusBar.Text), "Test report for " + uLabel + ": ") && contains(string(app.StatusBar.Text), "left out") == any(Ru.Status ~= "done") ...
        && contains(string(app.StatusBar.Text), fid + " is off, so it was drawn for this report only") ...
        && ~app.Running && app.TestReportButton.Enable == "on" && app.GenerateFigureMenu.Enable == "on", ...
        'the status bar names the unit, what was left out, the figure that is off; the buttons are back');
    app.onFigureSelected(3); app.onRemoveFigure();
    app.onFigureSelected(2); app.onRemoveFigure();
    app.onFigureSelected(kG);
    % Export preview: the observation picked, written as a run writes it, into the preview folder (not the figure folder)
    app.ExportPreviewFolder = fullfile(root, 'export_preview');
    check(app.FigureExportPreviewColumnButton.Enable == "on" && app.FigureExportPreviewButton.Enable == "on" ...
        && app.FigureExportPreviewColumnButton.Text == "Export preview" ...
        && app.FigureExportPreviewButton.Parent == app.FigureCodeButton.Parent ...
        && app.FigureExportPreviewButton.Layout.Column == app.FigureCodeButton.Layout.Column - 1, ...
        'Export preview is on with a figure selected: in the column of buttons, and left of Export code under the preview');
    app.ExportControls.svg.Value = true;
    app.onConfigChanged("export");
    TP = app.FigureObservations;
    iP = app.FigureObservationDropDown.Value;
    nameP = app.Runner.Names(app.ActiveIdx);
    baseP = figureOutputName(gX.FilenamePattern, nameP, gSpec, TP(iP, :), iP, height(TP));
    filesP = app.onExportPreview();
    WP = app.ExportPreviewWindow;
    infoP = join(string(findall(WP, 'Type', 'uilabel').Text), " ");
    check(isequal(sort(filesP), sort(fullfile(app.ExportPreviewFolder, baseP) + "." + ["png" "svg"])) && all(isfile(filesP)) ...
        && isvalid(WP) && contains(string(WP.Name), fid) && isscalar(findall(WP, 'Type', 'uiimage')) ...
        && contains(infoP, "60 dpi") && contains(infoP, fullfile(outRoot, nameP)) && ~isfile(fullfile(outRoot, nameP, baseP) + ".svg"), ...
        sprintf('Export preview writes %s (png, svg) as a run names it into the preview folder, none into the figure folder, and shows it', baseP));
    app.ExportControls.png.Value = false;
    app.onConfigChanged("export");
    mods = {'control'};
    if ismac; mods = {'command'}; end
    app.onKeyPress(pressed('k', mods));
    check(isfile(fullfile(app.ExportPreviewFolder, baseP) + ".svg") && ~isfile(fullfile(app.ExportPreviewFolder, baseP) + ".png") ...
        && isfile(fullfile(app.ExportPreviewFolder, "view", baseP) + ".png") && app.ExportPreviewWindow == WP ...
        && contains(string(app.StatusBar.Text), "1 file(s)"), ...
        'Ctrl+K with png unticked: the svg alone, the PNG shown written apart, the last preview''s png gone, the same window');
    delete(WP);
    app.ExportControls.png.Value = true;
    app.ExportControls.svg.Value = false;
    app.onConfigChanged("export");
    app.onRemoveFigure();
    check(app.FigureExportPreviewColumnButton.Enable == "off" && app.FigureExportPreviewButton.Enable == "off", 'Export preview is off with no figure');
    clear restoreAutoLimit
end

if S.sec("5g", "a figure across sessions: the Sessions section, the picker, the preview, a Figure: pick while a run goes, shown again after an Export page change, Generate")
    savedConfig();
    noFigures();
    groupedBy("Depth");
    autoAlways(app);   % a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    app.selectTab(app.TabFigures);
    app.onAddFigure("rasterPsth");
    kS = app.SelectedFigure;
    sid = app.Config.Figures(kS).id;
    if ~app.FigureSections([app.FigureSections.Name] == "sessions").Expanded; app.onFigureSectionToggled("sessions"); end
    iDs = find(cellfun(@(c) any(c == "sesDatasets"), {app.FigureSearchIndex.Keys}), 1);
    notThere = ~app.gotoFigureRow(iDs);
    check(~shown(FE.sesDatasets) && string(FE.pages.Value) == "each" && ~secOf("sessions").Visible && ~secOf("probe").Visible ...
        && shown(FE.obsPerGroup) && app.FiguresDatasetDropDown.Enable == "on" && notThere ...
        && contains(string(app.StatusBar.Text), "Datasets is for a figure across datasets: pick 'Across datasets' in Observations > Pages."), ...
        'the Sessions section: hidden until Pages says across datasets, and a search for its Datasets row says so; Per trial group and the Dataset drop-down as usual');
    FE.pages.Value = "sessions";
    app.onConfigChanged("figure", FE.pages);
    ssA = app.Config.Figures(kS).sessions;
    pagesUndo = string(app.UndoMenu.Text) == "Undo Pages";
    check(ssA.enabled && ~app.Config.Figures(kS).probe.enabled && secOf("sessions").Visible && ~secOf("probe").Visible && pagesUndo ...
        && app.gotoFigureRow(iDs) && shown(FE.sesDatasets) ...
        && isequal(secOf("sessions").SubTitle(secOf("sessions").Sub & secOf("sessions").SubTitle ~= ""), ["Datasets" "Drawing" "Matching"]) && shown(FE.sesSeries) && shown(FE.sesMatch) && shown(FE.sesTrialGroups) && ~shown(FE.sesKeys) ...
        && ~shown(FE.sesMappingFile) && ~shown(FE.obsPerGroup) && app.FiguresDatasetDropDown.Enable == "off" && FE.sesError.Enable == "off" ...
        && contains(string(FE.sesNote.Text), "once across the datasets") && isempty(app.Config.enabledFigures()) ...
        && isequal(app.Config.enabledSessionFigures(), sid), ...
        'Pages: across datasets: the config''s sessions.enabled (probe.enabled off), the Sessions section and its rows shown (the error band off for a color per session), the Dataset drop-down off; Undo Pages');
    FE.sesSeries.Value = "all";
    FE.sesShowMembers.Value = true;
    FE.sesMatch.Value = "mapping";
    app.onConfigChanged("figure");
    ssB = app.Config.Figures(kS).sessions;
    check(ssB.series == "all" && ssB.showMembers && ssB.match == "mapping" && shown(FE.sesMappingFile) && FE.sesError.Enable == "on", ...
        'the rows write series, showMembers and match into the config; the mapping file row shows with match "mapping"');
    keysS = reshape(app.Runner.sessionTable(app.tickedDatasetIndices()).key, 1, []);
    mapS = fullfile(tempdir, "app_session_figure_map.csv");
    cleanMap = onCleanup(@() delete(mapS));
    app.onBrowseFigureMapping(mapS);
    TmS = app.onEditUnitMapping(Table=table("cellX", "1", "2", 'VariableNames', ["cell" keysS]));
    check(app.Config.Figures(kS).sessions.mappingFile == mapS && isfile(mapS) && height(TmS) == 1 && string(FE.sesMappingFile.Value) == mapS, ...
        'Browse... and Edit... set and write the session figure''s mapping file');
    FE.sesMatch.Value = "site";
    FE.sesSeries.Value = "session";
    FE.sesShowMembers.Value = false;
    app.onConfigChanged("figure");
    app.onPickFigureDatasets(Keys=keysS(2));
    check(isequal(app.Config.Figures(kS).sessions.datasetKeys, keysS(2)) && string(FE.sesKeys.Value) == keysS(2), ...
        'Pick... (keys given) writes the figure''s sessions.datasetKeys');
    app.onPickFigureDatasets(Keys=string.empty(1, 0));
    % the picker lists the observations matched across the sessions; the preview draws them across both datasets
    app.refreshFigureObservations(Force=true);
    TS = app.FigureObservations;
    check(istable(TS) && height(TS) >= 1 && ismember("perSession", string(TS.Properties.VariableNames)) && all(startsWith(TS.label, "site ch ")) ...
        && all(contains(string(app.FigureObservationDropDown.Items), "(across ")) && contains(string(FE.obsCount.Text), "matched across 2 sessions"), ...
        sprintf('the picker lists the sites matched across the ticked datasets ("%s")', string(app.FigureObservationDropDown.Items{1})));
    app.refreshFigurePreview(Force=true);
    FpS = app.FigurePreviewResult;
    check(app.FigurePreviewState == "drawn" && isstruct(FpS) && isfield(FpS, 'nSessions') && height(FpS.sessions) == 2 ...
        && contains(string(app.FigurePreviewLabel.Text), "across sessions: " + FpS.nSessions + " merged") ...
        && ~isempty([findall(app.FigurePreviewPanel, 'Tag', 'rate'); findall(app.FigurePreviewPanel, 'Tag', 'rateFill')]) ...
        && app.FigureSessionDropDown.Visible == "off", ...
        sprintf('Preview draws the figure across both datasets: "%s"', string(app.FigurePreviewLabel.Text)));
    FE.sesFacet.Value = "subject";
    FE.sesTrialGroups.Value = "each";
    app.onConfigChanged("figure");
    check(app.FigurePreviewState == "stale" && contains(string(app.FigurePreviewLabel.Text), "press Preview"), ...
        'an edit does not recompute a figure across sessions: the preview is out of date until Preview');
    app.refreshFigurePreview(Force=true);
    nRes = numel(app.FigureSessionResults.res);
    if nRes > 1
        app.FigureSessionDropDown.Value = 2;
        app.onFigureSessionPicked();
    end
    check(app.FigurePreviewState == "drawn" && nRes > 1 && app.FigureSessionDropDown.Visible == "on" ...
        && app.FigureSessionResults.label == app.FigureSessionResults.res(2).label && contains(string(app.FigurePreviewLabel.Text), app.FigureSessionResults.res(2).label), ...
        sprintf('a figure per trial group: the "Figure:" drop-down picks which of the %d is drawn, computing nothing', nRes));
    % a "Figure:" pick while a run goes draws nothing and is not taken: the drop-down goes back to the figure drawn, which
    % stays Drawn (its label, which Preview, Export preview and Export code follow, is still the drawing's)
    exported();   % a run's report folder (its run record goes there)
    wasCapture5g = AppDialog.capture(true);   % a run's warnings alert, if any, is read, not shown
    pick5g = app.FigureSessionDropDown.Value;
    other5g = 1 + mod(pick5g, max(nRes, 1));   % another of its figures
    setappdata(groot, 'runProbe', "");
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringRun(t, app, @(a) pickSessionFigure(a, other5g)));
    start(tm);
    app.onRunExport(Figures=string.empty(1, 0), SessionFigures=sid, Datasets=app.tickedDatasetIndices(), Export=false, Report=false);
    stop(tm); delete(tm);
    AppDialog.capture(wasCapture5g);
    pr5g = string(getappdata(groot, 'runProbe'));
    rmappdata(groot, 'runProbe');
    K5g = app.FigureSessionResults;
    check(pr5g == "drawn" && ~app.Running && app.FigurePreviewState == "drawn" && app.FigureSessionDropDown.Value == pick5g ...
        && isstruct(K5g) && isfield(K5g, 'res') && K5g.label == K5g.res(pick5g).label && contains(string(app.FigurePreviewLabel.Text), "when it is done"), ...
        sprintf(['a "Figure:" pick while a run goes draws nothing and is not taken: the drop-down back on the figure drawn, ' ...
        'Drawn during the run and after (%s, %s; "%s")'], pr5g, app.FigurePreviewState, string(app.FigurePreviewLabel.Text)));
    % the Export tab's page changed while another figure shows: shown again, the figure across sessions is drawn on the new
    % page from its kept figures (the "Figure:" pick too), nothing computed, and they are not forgotten
    app.onAddFigure("psth");   % another figure, shown
    idO5g = app.Config.Figures(app.SelectedFigure).id;
    XS5g = app.ExportControls;
    X05g = [XS5g.Width.Value XS5g.Height.Value];
    XS5g.Width.Value = 1.5 * X05g(1);
    XS5g.Height.Value = 1.5 * X05g(2);
    app.onConfigChanged("export");   % the PSTH drawn again on the new page; the figure across sessions' kept preview out of date
    busy5g = app.FigurePreviewBusyCount;
    app.onFigureSelected(app.Config.figureIndex(sid));
    K5g = app.FigureSessionResults;
    nK5g = 0;
    if isstruct(K5g) && isfield(K5g, 'res'); nK5g = numel(K5g.res); end
    check(app.FigurePreviewState == "drawn" && app.FigurePreviewBusyCount == busy5g && nK5g == nRes ...
        && app.FigureSessionDropDown.Visible == "on" && app.FigureSessionDropDown.Value == pick5g && K5g.label == K5g.res(pick5g).label, ...
        sprintf(['the Export tab''s page changed while another figure showed: the figure across sessions, shown again, is drawn on ' ...
        'the new page from its kept figures (%d of %d kept, the "Figure:" pick too), nothing computed: %s'], nK5g, nRes, app.FigurePreviewState));
    XS5g.Width.Value = X05g(1);
    XS5g.Height.Value = X05g(2);
    app.onConfigChanged("export");   % (the figure shown, current: drawn again on the old page from its kept figures)
    app.onFigureSelected(app.Config.figureIndex(idO5g));   % (the PSTH, kept on the larger page: drawn again from what it holds)
    app.onRemoveFigure();
    app.onFigureSelected(app.Config.figureIndex(sid));
    codeFileS = fullfile(root, 'preview_sessions.m');
    codeS = app.onFigureCode(string(codeFileS));
    [FcS, hcS, DcS] = runPreviewCode(codeFileS);
    closeCodeS = onCleanup(@() delete(hcS(isgraphics(hcS))));
    check(contains(codeS, "res = figureSessionCompute(sources, sessions, spec, Observation=obs);") && all(contains(codeS, app.Runner.Keys)) ...
        && contains(codeS, """" + app.FigureSessionResults.label + """") && sameResult(FcS, app.FigurePreviewResult) && height(FcS.sessions) == 2, ...
        'Export code of a figure across sessions: run, the script merges the observation over both datasets and draws the figure picked under the preview');
    okS = isfield(DcS, 'data') && numel(DcS.data) == 2;
    for jS = 1:2 * okS
        dj = DcS.data(jS);
        okS = okS && dj.session == DcS.sessions.label(jS) && dj.name == string(DcS.sources{jS}.name) ...
            && isequaln(dj.E, figureEpochs(DcS.sources{jS}, DcS.spec)) && isequal(dj.spikesIn, epochSpikes(dj.spikes, dj.E)) ...
            && isequal(fieldnames(dj.onsets), cellstr(dj.lineNames(:)));
    end
    check(okS, 'Export code across sessions loads each session''s data in the preview''s epochs too, as data(j) in session order');
    delete(hcS);
    Tt = app.DatasetsTable.Data;
    Tt.Run(2) = false;
    app.DatasetsTable.Data = Tt;
    app.onDatasetsTableEdited([]);   % a Run tick: the session figure is drawn across the ticked datasets
    check(app.FigurePreviewState == "stale" && isempty(app.FigureSessionResults) && app.FigureSessionDropDown.Visible == "off" ...
        && nnz(app.Ticked) == 1, 'unticking a dataset forgets the session figure''s drawing (over the old datasets): Out of date, the "Figure:" drop-down cleared');
    Tt.Run(2) = true;
    app.DatasetsTable.Data = Tt;
    app.onDatasetsTableEdited([]);
    FE.sesFacet.Value = "none";
    FE.sesTrialGroups.Value = "pool";
    app.onConfigChanged("figure");
    app.onFigureSessionPicked();   % the drop-down after an edit: the kept figures are gone, nothing old is drawn as current
    check(isempty(app.FigureSessionResults) && app.FigureSessionDropDown.Visible == "off" && app.FigurePreviewState ~= "drawn", ...
        'an edit forgets the kept figures and hides the "Figure:" drop-down; picking then draws nothing old');
    % Export preview: the site picked, written into the preview folder
    app.ExportPreviewFolder = fullfile(root, 'export_preview');
    filesS = app.onExportPreview();
    check(~isempty(filesS) && all(isfile(filesS)) && all(startsWith(filesS, app.ExportPreviewFolder)) ...
        && contains(string(app.ExportPreviewWindow.Name), sid), 'Export preview of a session figure writes the site picked into the preview folder');
    delete(app.ExportPreviewWindow);
    % Generate draws it across the datasets into the sessions folder
    gXS = app.gatherConfig().Export;
    RS = app.onGenerateFigure();
    k1S = app.Runner.sessionTable(app.tickedDatasetIndices()).index(1);
    folderS = figureFileName(gXS.SessionsFolder, struct('OutputFolder', app.Runner.datasetFolder(k1S), 'OutputRoot', app.Runner.outputRoot(), ...
        'Root', app.Config.Source.Root, 'Name', app.Runner.Names(k1S)), Kind="folder");
    wantS = split(RS.Files(1), "; ");
    check(istable(RS) && height(RS) == 1 && RS.Kind == "figure" && RS.Dataset == "sessions: all" && RS.Status == "done" && all(isfile(wantS)) ...
        && numel(wantS) == height(TS) * numel(gXS.Formats) && all(startsWith(wantS, folderS)) && all(contains(wantS, regexprep(sid, '[^\w\-\.]', '_') + "_site_ch")) ...
        && startsWith(string(app.StatusBar.Text), "Generated " + sid + " across the sessions: all: " + height(TS) + " observation(s); "), ...
        sprintf('Generate on a session figure writes a page per site into the sessions folder (%d), one results row', height(TS)));
    [~, nmS, extS] = fileparts(filesS(1));
    check(any(endsWith(wantS, filesep + nmS + extS)), sprintf('Generate writes a file of the name Export preview gave (%s)', nmS + extS));
    app.onRemoveFigure();
    clear cleanMap
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restoreAutoLimit
end

if S.sec("5h", "the figure tree, a panel's note and overlays")
    savedConfig();
    autoAlways(app);   % as in 5d-5f: a preview slowed by a loaded machine must not leave the next one out of date
    restoreAutoLimit5h = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    app.selectTab(app.TabFigures);
    noFigures();
    app.onAddFigure("rasterPsth");
    app.onAddFigure("continuous");
    app.onAddFigure("rasterPsth");
    fid = [app.Config.Figures.id];
    kinds = arrayfun(@(f) EphysAnalysisConfig.observeKind(f), app.Config.Figures);
    groupBy = @(by) setGroupBy(app, by);
    groupBy("observe");
    top = app.FiguresTree.Children;
    check(isequal(kinds, ["unit" "channel" "unit"]) && numel(top) == 2 && string(top(1).Text) == "Per unit  (2)" ...
        && string(top(2).Text) == "Per channel  (1)" && isequal([top(1).Children.NodeData], [1 3]) && top(2).Children.NodeData == 2 ...
        && string(figureNode(app.FiguresTree, 2).Text) == fid(2) + "  (1 panel)" && string(app.FiguresTree.SelectedNodes.NodeData) == "3", ...
        'the tree groups the figures by what they observe (unit, channel), a leaf "<id>  (<n> panels)", the one in the editor selected');
    oldTree = app.FiguresTree;
    treeCell = oldTree.Parent;
    treeFcns = {oldTree.SelectionChangedFcn, oldTree.NodeExpandedFcn, oldTree.NodeCollapsedFcn, oldTree.ClickedFcn};
    groupBy("status");
    newTree = app.FiguresTree;
    check(~isvalid(oldTree) && newTree.Parent == treeCell && isscalar(treeCell.Children) && newTree.Multiselect == "off" ...
        && isequal({newTree.SelectionChangedFcn, newTree.NodeExpandedFcn, newTree.NodeCollapsedFcn, newTree.ClickedFcn}, treeFcns) && contains(string(newTree.Tooltip), "click the box"), ...
        'groups changed: a new tree in the old one''s cell, its callbacks and tooltip (rows deleted from a tree not drawn yet stayed drawn)');
    check(isscalar(app.FiguresTree.Children) && string(app.FiguresTree.Children.Text) == "Enabled  (3)" ...
        && string(figureNode(app.FiguresTree, 2).Text) == fid(2) + "  (1 panel, per channel)", ...
        'grouped by status: one Enabled group, each leaf saying what it observes');
    groupBy("none");
    check(numel(app.FiguresTree.Children) == 3 && all(arrayfun(@(n) isnumeric(n.NodeData), app.FiguresTree.Children)) ...
        && string(app.FiguresTree.Children(1).Text) == fid(1) + "  (2 panels, per unit)", 'grouped by none: a flat list in the run order');
    groupBy("observe");
    app.onFigureTreeSelected(figureNode(app.FiguresTree, 1));
    check(app.SelectedFigure == 1 && string(FE.id.Value) == fid(1), 'picking a leaf of the tree edits that figure');
    app.onFigureTreeSelected(app.FiguresTree.Children(2));
    check(app.SelectedFigure == 1 && app.FiguresTree.SelectedNodes.NodeData == 1, 'picking a group''s header keeps the figure selected');
    % the check boxes: the tree's hit test (a figure's box at level 2, a group's at level 1)
    clickAt = @(node, x) struct('InteractionInformation', struct('Node', node, 'Location', app.FiguresTree.Position(1:2) + [x 5]));
    leafBox = @(k) clickAt(figureNode(app.FiguresTree, k), 19 + 18 + 8);
    unitGroup = app.FiguresTree.Children(1);
    check(all(arrayfun(@(k) string(figureNode(app.FiguresTree, k).UserData) == "on" && ~isempty(figureNode(app.FiguresTree, k).Icon), 1:3)) ...
        && string(unitGroup.UserData) == "on", 'every figure starts enabled: its box (and its group''s) ticked');
    app.onFigureTreeClicked(clickAt(figureNode(app.FiguresTree, 3), 150));
    check(app.Config.Figures(3).enabled, 'a click on a figure''s name, not its box, changes nothing');
    app.onFigureTreeClicked(leafBox(3));
    check(~app.Config.Figures(3).enabled && app.Config.Figures(1).enabled && string(figureNode(app.FiguresTree, 3).UserData) == "off" ...
        && string(app.FiguresTree.Children(1).UserData) == "mixed" && endsWith(string(figureNode(app.FiguresTree, 3).Text), "(off)") ...
        && app.SelectedFigure == 1 && FE.enabled.Value, ...
        'a click on its box unticks a figure: off in the config, its box empty, its group''s half-filled, "(off)" on it, the editor''s figure unchanged');
    app.onFigureTreeClicked(leafBox(1));
    check(~app.Config.Figures(1).enabled && ~FE.enabled.Value && string(app.FiguresTree.Children(1).UserData) == "off", ...
        'unticking the figure in the editor clears its Enabled box; both of the group off: the group''s box empty');
    app.onFigureTreeClicked(clickAt(app.FiguresTree.Children(1), 19 + 8));
    check(app.Config.Figures(1).enabled && app.Config.Figures(3).enabled && string(app.FiguresTree.Children(1).UserData) == "on", ...
        'a click on a group''s box ticks its figures');
    app.onFigureTreeClicked(clickAt(app.FiguresTree.Children(1), 19 + 8));
    check(~app.Config.Figures(1).enabled && ~app.Config.Figures(3).enabled && app.Config.Figures(2).enabled, ...
        'and, all ticked, unticks them (the other group''s figure untouched)');
    app.onFigureCheck("all");
    allOn = all([app.Config.Figures.enabled]);
    app.onFigureCheck("invert");
    inverted = ~any([app.Config.Figures.enabled]);
    app.onFigureCheck("none");
    noneOn = ~any([app.Config.Figures.enabled]);
    app.onFigureCheck("all");
    check(allOn && inverted && noneOn && all([app.Config.Figures.enabled]) && contains(app.StatusBar.Text, "3 of 3 figures enabled"), ...
        'All, Invert and None tick, flip and untick every figure');
    % Up / Down within the group: the unit figures swap, the channel figure between them stays
    app.onFigureSelected(3);
    upOn = app.UpFigureButton.Enable == "on" && app.DownFigureButton.Enable == "off";
    app.onMoveFigure(-1);
    check(upOn && isequal([app.Config.Figures.id], fid([3 2 1])) && app.SelectedFigure == 1 && app.UpFigureButton.Enable == "off" ...
        && app.DownFigureButton.Enable == "on", 'Up moves a figure past its group''s neighbor, not the other group''s figure between them');
    app.onMoveFigure(1);
    check(isequal([app.Config.Figures.id], fid) && app.SelectedFigure == 3, 'Down moves it back');
    app.onFigureSelected(2);
    check(app.UpFigureButton.Enable == "off" && app.DownFigureButton.Enable == "off", 'a figure alone in its group has no Up or Down');
    groupBy("none");
    app.onFigureSelected(2);
    check(app.UpFigureButton.Enable == "on" && app.DownFigureButton.Enable == "on", 'ungrouped, Up and Down go over the whole list');
    % the preferences: Group by and the collapsed groups, restored by a new app (the selected figure's group is always open)
    groupBy("status");
    app.onFigureSelected(1);
    app.setFiguresEnabled(2, "off");
    offGroup = app.FiguresTree.Children(2);
    app.onFigureGroupToggled(offGroup, true);
    app.onSaveConfig();
    app2 = EphysFigGenApp();
    restoredBy = string(app2.FigureGroupDropDown.Value) == "status" && isequal(app2.FigureGroupsCollapsed, "status:Off") ...
        && numel(app2.FiguresTree.Children) == 2 && app2.SelectedFigure == 1;
    closeApp(app2);
    check(string(offGroup.NodeData) == "status:Off" && restoredBy ...
        && isequal(string(AppPrefs.getpref(EphysFigGenApp.PrefGroup, 'FigureGroupBy')), "status"), ...
        'a new app restores the figure tree''s Group by and its collapsed group (FigureGroupBy, FigureGroupsCollapsed)');
    app.onFigureGroupToggled(offGroup, false);
    app.setFiguresEnabled(2, "on");
    groupBy("observe");
    check(isempty(app.FigureGroupsCollapsed), 'expanding the group forgets it');

    % a panel's text note and overlays: the rows apply to the panel picked
    app.onFigureSelected(1);
    app.onPanelSelected(2);   % the PSTH
    if ~secOf("annotations").Expanded; app.onFigureSectionToggled("annotations"); end
    Sn = secOf("annotations");
    subTitles = Sn.SubTitle(Sn.Sub);
    check(shown(FE.annText) && shown(FE.ovList) && ~shown(FE.ovName) && Sn.Title == "Annotations on psth_1" && Sn.Key == "0" ...
        && isequal(subTitles, ["Text note" "Overlays"]) && all(~Sn.SubCollapsible(Sn.Sub)) && ~any([app.FigureSections.Name] == "overlays") ...
        && FE.annPlace.Enable == "off", ...
        'the Annotations section shows for the panel picked (Annotations on psth_1, Ctrl+0): the Text note and Overlays sub-headings, the note''s look off without text');
    FE.annText.Value = {'n = 12'};
    FE.annPlace.Value = "northeast";
    FE.annColor.Value = "#ff0000";
    app.onConfigChanged("figure");
    nt = app.Config.Figures(1).panels(2).note;
    noteTx = findall(app.FigurePreviewPanel, 'Type', 'text', 'Tag', 'note');
    check(nt.text == "n = 12" && nt.placement == "northeast" && nt.color == "#ff0000" && FE.annPlace.Enable == "on" ...
        && app.FigurePreviewState == "drawn" && isscalar(noteTx) && string(noteTx.String) == "n = 12" && isequal(noteTx.Color, [1 0 0]), ...
        'the note rows reach the selected panel''s note, and the preview draws it on that panel');
    app.onAddFigureOverlay("region");
    FE.ovFrom.Value = '0';
    FE.ovTo.Value = '0.05';
    app.onConfigChanged("figure");
    ov1 = app.Config.Figures(1).panels(2).overlays;
    regs = findall(app.FigurePreviewPanel, 'Tag', 'overlayRegion');
    check(isscalar(ov1) && ov1.shape == "region" && ov1.name == "Patch 1" && ov1.to == 0.05 && ov1.panel == "all" ...
        && shown(FE.ovFill) && ~shown(FE.ovValue) && isscalar(regs) && app.FigurePreviewState == "drawn" ...
        && overlaysHeading(secOf("annotations")) == "Overlays (1)", ...
        'Add patch: an overlay of the panel (counted in the Overlays sub-heading), its rows edit it, the preview draws it on the PSTH');
    app.onAddFigureOverlay("line");
    app.onDuplicateFigureOverlay();
    three = numel(app.Config.Figures(1).panels(2).overlays) == 3 && app.Config.Figures(1).panels(2).overlays(3).name == "Line 1 copy";
    app.onRemoveFigureOverlay();
    check(three && numel(app.Config.Figures(1).panels(2).overlays) == 2 && numel(FE.ovList.Items) == 2 && shown(FE.ovValue), ...
        'Add line, Duplicate and Remove act on the panel''s overlays');
    app.onPanelSelected(1);   % the raster: none of its own
    rasterRows = isempty(FE.ovList.Items) && strtrim(strjoin(string(FE.annText.Value), "")) == "" && ~shown(FE.ovName);
    app.onPanelSelected(2);
    check(rasterRows && numel(FE.ovList.Items) == 2 && string(FE.annText.Value) == "n = 12" ...
        && numel(app.Config.Figures(1).panels(2).overlays) == 2 && isempty(app.Config.Figures(1).panels(1).overlays), ...
        'picking another panel shows its own note and overlays; going back loses nothing');
    cfgG = app.gatherConfig();
    check(isequaln(cfgG.Figures(1).panels(2).note, app.Config.Figures(1).panels(2).note) ...
        && isequaln(cfgG.Figures(1).panels(2).overlays, app.Config.Figures(1).panels(2).overlays), ...
        'gather after apply gives the panel''s note and overlays back unchanged');
    % a panel's Box row (every type) and the raster's Show y ticks row (rasters only)
    app.onPanelSelected(1);
    boxShown = shown(FE.panelBox) && shown(FE.yTicks) && string(FE.panelBox.Value) == "auto" && ~FE.yTicks.Value;
    FE.panelBox.Value = "off";
    FE.yTicks.Value = true;
    app.onConfigChanged("figure");
    pBx = app.Config.Figures(1).panels(1);
    axBx = findall(app.FigurePreviewPanel, 'Tag', 'rasterAxes');
    check(boxShown && pBx.box == "off" && pBx.options.yTicks && app.FigurePreviewState == "drawn" && isscalar(axBx) ...
        && string(axBx.Box) == "off" && numel(axBx.YTick) >= 2, ...
        'the Panel section''s Box row and a raster''s Show y ticks row reach the panel, and the preview draws them');
    % the ticks' drop-down lists "groups" (stored as is) and the Tick width row reaches the ticks
    groupsShown = string(FE.tickColor.Value) == "groups" && string(FE.tickColor.Items(1)) == "groups" && FE.tickWidth.Value == 0 ...
        && pBx.options.tickColor == "groups";
    FE.tickWidth.Value = 2.5;
    app.onConfigChanged("figure");
    tkW = findall(app.FigurePreviewPanel, 'Tag', 'rasterTicks');
    tkW = tkW(arrayfun(@(t) any(isfinite(t.XData)), tkW));
    check(groupsShown && app.Config.Figures(1).panels(1).options.tickWidth == 2.5 && ~isempty(tkW) ...
        && all(arrayfun(@(t) PlotAesthetics.getValue(t, "LineWidth"), tkW) == 2.5), ...   % (as exported: the preview draws it at its scale)
        'a raster''s Colors row shows "groups" for the groups'' colors; the Tick width row reaches the panel and the preview''s ticks');
    FE.tickWidth.Value = 0;
    FE.panelBox.Value = "auto";
    FE.yTicks.Value = false;
    app.onConfigChanged("figure");
    app.onPanelSelected(2);
    check(shown(FE.panelBox) && ~shown(FE.yTicks) && app.Config.Figures(1).panels(1).box == "auto" && ~app.Config.Figures(1).panels(1).options.yTicks, ...
        'a PSTH panel has the Box row but no y ticks row; both back to their defaults on the raster');
    % a panel's X axis and Y axis rows (every type): its own label text and side reach the panel and the preview
    axRows = shown(FE.panelXLabel) && shown(FE.panelXSide) && shown(FE.panelYLabel) && shown(FE.panelYSide) ...
        && string(FE.panelXSide.Value) == "bottom" && string(FE.panelYSide.Value) == "left" && string(FE.panelYLabel.Value) == "" ...
        && FE.panelYSide.Enable == "on";
    FE.panelYLabel.Value = "Rate";
    FE.panelYSide.Value = "right";
    app.onConfigChanged("figure");
    pAx = app.Config.Figures(1).panels(2);
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    check(axRows && pAx.yLabel == "Rate" && pAx.ySide == "right" && pAx.xSide == "bottom" && app.FigurePreviewState == "drawn" ...
        && strcmp(axP.YAxisLocation, 'right') && string(axP.YLabel.String) == "Rate", ...
        'the X axis and Y axis rows show for the selected panel; its y label and side reach the panel, and the preview draws them');
    showRow = shown(FE.panelXShow) && shown(FE.panelYShow) && string(FE.panelXShow.Value) == "all" && string(FE.panelYShow.Value) == "all";
    FE.panelYShow.Value = "ticks";
    app.onConfigChanged("figure");
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    check(showRow && app.Config.Figures(1).panels(2).yShow == "ticks" && app.Config.Figures(1).panels(2).xShow == "all" ...
        && app.FigurePreviewState == "drawn" && strjoin(string(axP.YLabel.String), "") == "" && ~isempty(axP.YTick), ...
        'the Show (x, y) row shows for the selected panel; "ticks, no label" on y reaches the panel and blanks the preview''s y label');
    FE.panelYShow.Value = "all";
    app.onConfigChanged("figure");
    FE.stack.Value = "groups";
    app.onConfigChanged("figure");
    stackOff = FE.panelYSide.Enable == "off";
    FE.stack.Value = "off";
    app.onConfigChanged("figure");
    check(stackOff && FE.panelYSide.Enable == "on", 'a stacked PSTH (a y axis on each side) grays out the Y axis row''s side');
    % an axis label's right-click menu (renderFigure's OnAxisEdit) goes through the editor's path: config, rows, preview
    app.onPanelSelected(1);
    app.onFigureAxisEdited(app.Config.Figures(1).id, "psth_1", struct('ySide', "left", 'yLabel', "", 'xLabel', "Lag (s)"));
    pAx = app.Config.Figures(1).panels(2);
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    check(pAx.ySide == "left" && pAx.yLabel == "" && pAx.xLabel == "Lag (s)" && app.SelectedPanel == 2 ...
        && string(FE.panelYSide.Value) == "left" && string(FE.panelYLabel.Value) == "" && string(FE.panelXLabel.Value) == "Lag (s)" ...
        && strcmp(axP.YAxisLocation, 'left') && string(axP.XLabel.String) == "Lag (s)", ...
        'onFigureAxisEdited: the panel''s fields set, the panel selected and its rows following, the preview drawn again');
    app.onFigureAxisEdited(app.Config.Figures(1).id, "psth_1", struct('xLabel', ""));
    check(app.Config.Figures(1).panels(2).xLabel == "" && app.FigureHistory.undoLabel() == "Label text", ...
        'a blank label text: the automatic label again, a step of its own in the undo history (Undo Label text)');
    app.onFigureAxisEdited(app.Config.Figures(1).id, "psth_1", struct('xSide', "top"));
    app.onUndoRedo("undo");
    check(app.Config.Figures(1).panels(2).xSide == "bottom" && app.FigureHistory.undoLabel() == "Label text" ...
        && contains(app.StatusBar.Text, "Axis side"), 'Move to top from the label''s menu is undone like an editor edit (Undo Axis side)');
    % the panel axes' own right-click menu: both labels' text and both sides, the panel's and every panel's
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    axR = findPanelAxes(app.FigurePreviewPanel, "raster_1");
    mP = string({PlotAesthetics.menuOf(axP).Children.Text});
    hiddenR = isempty(axR.XTickLabel) && strjoin(string(axR.XLabel.String), "") == "";   % the stack tells the time on the PSTH under it
    allTop = findobj(PlotAesthetics.menuOf(axP).Children, 'flat', 'Text', "Move every panel's X axis to top");
    allTop.MenuSelectedFcn(allTop, []);
    fgT = app.Config.Figures(1);
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    axR = findPanelAxes(app.FigurePreviewPanel, "raster_1");
    check(all(ismember(["Edit aesthetics..." "Edit X label text..." "Edit Y label text..." "Move X axis to top" "Move Y axis to right" ...
        "Move every panel's X axis to top" "Move every panel's Y axis to right"], mP)) && hiddenR ...
        && all([fgT.panels.xSide] == "top") && app.FigureHistory.undoLabel() == "Every panel's axis side" && app.FigurePreviewState == "drawn" ...
        && strcmp(axR.XAxisLocation, 'top') && ~isempty(axR.XTickLabel) && string(axR.XLabel.String) == "Time (s)" ...
        && strcmp(axP.XAxisLocation, 'top') && isempty(axP.XTickLabel) && contains(app.StatusBar.Text, "every panel"), ...
        ['the axes'' menu holds both labels'' text, both sides and the every-panel moves; "Move every panel''s X axis to top" ' ...
        'moves the raster''s and the PSTH''s: one time axis, on top of the stack, one undo step']);
    app.onUndoRedo("undo");
    check(all([app.Config.Figures(1).panels.xSide] == "bottom") && app.FigureHistory.undoLabel() == "Label text", ...
        'one undo puts every panel''s x axis back (Undo Every panel''s axis side)');
    app.onFigureAxisEdited(app.Config.Figures(1).id, "raster_1", struct('xLabel', "Hidden"));
    hidSt = string(app.StatusBar.Text);
    app.onFigureAxisEdited(app.Config.Figures(1).id, "raster_1", struct('xLabel', ""));
    allBottom = app.Config.Figures(1);
    app.onFigureAxisEdited(allBottom.id, [allBottom.panels.id], struct('xSide', "bottom"));
    check(contains(hidSt, """Hidden""") && contains(hidSt, "not shown") && app.Config.Figures(1).panels(1).xLabel == "" ...
        && isequaln(app.Config.Figures(1), allBottom) && contains(app.StatusBar.Text, "already"), ...
        ['the text of an x label the stack hides (Edit X label text... on the raster''s axes) is kept, the status saying the stack ' ...
        'hides it; an every-panel move that changes nothing says so']);

    noFigures();
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restoreAutoLimit5h
end

if S.sec("5h.arrange", "Arrange: a box per panel over the preview; snapping and smart guides; a release as one undo step, laid out in place; Escape; Alt; the arrow keys; Set corners and New panel drawn by two clicks; the floating legend made a panel; out of date, another figure, a probe figure; off again")
    noFigures();
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % (no Ctrl held from an earlier section)
    app.selectTab(app.TabFigures);
    groupedBy("Depth");   % trial groups: the figure has a legend, floating in free space when there is room
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws (and lays out in place) whatever the machine's load
    restore5ha = onCleanup(@() resetAutoLimit(app));
    units5ha = app.FigureRectUnits;
    snap5ha = {app.FigureSnap, app.FigureSnapStep};
    coalesce5ha = app.FigureHistory.CoalesceSeconds;
    app.FigureHistory = FigureEditHistory();   % the steps counted below start here (the sections before may have filled its Depth, 100)
    unitsTo("cm");
    app.FigureSnap = true;
    app.FigureSnapStep = struct('value', 0.5, 'units', "cm");
    app.onAddFigure("rasterPsth");
    app.onPanelSelected(1);
    app.refreshFigurePreview(Force=true);
    P = app.FigurePreviewPanel;
    k5 = app.SelectedFigure;
    rectOf5 = @(id) app.Config.Figures(k5).panels([app.Config.Figures(k5).panels.id] == id).rect;
    pageCm5 = figureExportSize(app.Config.Export, [], app.Config.Figures(k5));
    stepX = 0.5 / pageCm5(1);   % the snap step, 0-1 of the page's width
    [~, nm0] = markBox(P);

    % on: the overlay and a box per panel, the selected one blue; the outline hidden
    arrangeToggle(app, true);
    O = app.FigureArrangeOverlay;
    R = getappdata(P, 'FigureLayoutResult');
    wR = arrangeBox(app, "raster_1");
    wP = arrangeBox(app, "psth_1");
    [~, nm1] = markBox(P);
    check(app.FigurePreviewState == "drawn" && isstruct(O) && isvalid(O.axes) && O.axes.Parent == P ...
        && strcmp(O.axes.HandleVisibility, 'off') && ~any(P.Children == O.axes) && isequal(O.axes.Position, R.page) ...
        && isequal(O.axes.XLim, [0 1]) && isequal(O.axes.YLim, [0 1]) && O.widgets.Count == 2 ...
        && string(wR.Tag) == "arrangeBox:raster_1" && string(wP.Tag) == "arrangeBox:psth_1" ...
        && rectIs(wR.Position, rectOf5("raster_1")) && rectIs(wP.Position, rectOf5("psth_1")) ...
        && isequal(wR.Color, [0.05 0.45 0.95]) && wR.LineWidth == 2 && wP.LineWidth == 1 && nm0 == 4 && nm1 == 0 ...
        && contains(app.FigurePreviewHint.Text, "Arrange") && contains(app.StatusBar.Text, "drag") && FE.setCorners.Enable == "on", ...
        ['Arrange on: a hidden overlay axes over the page (0-1 both ways), a box per panel at its rect, the selected one blue ' ...
        'and thicker, the outline hidden; the line under the preview and the status bar say how; Set corners on']);
    rR = rectOf5("raster_1");
    S0 = visibleSizes(app);
    check(numel(S0.texts) == 1 && S0.texts == sprintf("%.2f x %.2f cm", rR(3) * pageCm5(1), rR(4) * pageCm5(2)) ...
        && abs(S0.pos(1, 1) - (rR(1) + rR(3) / 2)) < 1e-9 && S0.pos(1, 2) < rR(2), ...
        sprintf('the selected raster_1''s width x height under its box, in cm, with no drag under way (%s)', strjoin(S0.texts, " | ")));

    % a resize of psth_1 (Snap off: exact): the box and its fields follow, the figure only on release, laid out in place
    app.FigureSnap = false;
    lines0 = findall(figAxes(), 'Type', 'line');
    nUndo = numel(app.FigureHistory.Undo);
    r0 = rectOf5("psth_1");
    cur = [0 0 0.45 0.5];
    app.onArrangeMoving("psth_1", roiMove(r0, cur));
    during = app.SelectedPanel == 2 && app.FigureArrangeMode == "drag" && rectIs(wP.Position, cur) && rectIs(rectOf5("psth_1"), r0) ...
        && FE.rectW.Value == round(0.45 * pageCm5(1), 2) && numel(app.FigureHistory.Undo) == nUndo;
    sizesDuring = visibleSizes(app).texts;
    app.onArrangeMoved("psth_1", roiMove(r0, cur));
    S1 = visibleSizes(app);
    check(isempty(sizesDuring) && numel(S1.texts) == 1 && S1.texts == sprintf("%.2f x %.2f cm", 0.45 * pageCm5(1), 0.5 * pageCm5(2)) ...
        && S1.pos(1, 2) > 0.5, ...
        sprintf(['the size label hides during the drag (the readout has it) and comes back on release with the new size, ' ...
        'above psth_1 (on the page''s bottom edge) (%s)'], strjoin(S1.texts, " | ")));
    lines1 = findall(figAxes(), 'Type', 'line');
    check(during && rectIs(rectOf5("psth_1"), cur) && numel(app.FigureHistory.Undo) == nUndo + 1 && app.FigureHistory.undoLabel() == "Resize panel" ...
        && app.FigurePreviewState == "drawn" && ~isempty(lines0) && all(isvalid(lines0)) && numel(lines1) == numel(lines0) ...
        && all(ismember(lines1, lines0)) && rectIs(arrangeBox(app, "psth_1").Position, cur) && app.FigureArrangeMode == "" ...
        && contains(app.StatusBar.Text, "Resized psth_1"), ...
        ['a drag of psth_1''s right edge: its box and fields follow, the figure only on release (one undo step "Resize ' ...
        'panel"), laid out again in place: the same lines, nothing drawn again']);
    % a press on raster_1's box (not selected): its box and fields at once, the editor's other rows at the release
    rR = rectOf5("raster_1");
    app.onArrangeClicked("raster_1", struct('SelectionType', "left"));
    onPress = app.FigureSelectPending && app.SelectedPanel == 1 && string(FE.panelType.Value) == "psth" ...
        && FE.rectW.Value == round(rR(3) * pageCm5(1), 2) && arrangeBox(app, "raster_1").LineWidth == 2 ...
        && isequal(arrangeBox(app, "raster_1").Color, [0.05 0.45 0.95]) && arrangeBox(app, "psth_1").LineWidth == 1;
    app.onArrangeMoved("raster_1", roiMove(rR, rR));   % let go, no drag
    onRelease = app.FigureSelectPending && string(FE.panelType.Value) == "psth" && isa(app.FigureSelectTimer, 'timer') ...
        && isvalid(app.FigureSelectTimer) && app.FigureSelectTimer.StartDelay < 1;
    fired = fireTimer(app.FigureSelectTimer);   % (as it fires a moment after the release)
    check(onPress && onRelease && fired && ~app.FigureSelectPending && isempty(app.FigureSelectTimer) ...
        && string(FE.panelType.Value) == "raster" && contains(app.StatusBar.Text, "Selected raster_1"), ...
        ['a press on raster_1''s box selects it at once (its box blue, its Position and Size fields) while the editor''s other ' ...
        'rows still show psth_1 (its type); the release leaves them to a timer a moment later, which fills them']);
    app.onArrangeClicked("psth_1", struct('SelectionType', "left"));
    app.onArrangeMoved("psth_1", roiMove(rectOf5("psth_1"), rectOf5("psth_1")));
    t5 = tic;   % the timer itself, as the window runs it (a loaded machine runs it late: waited for, up to 6 s)
    while app.FigureSelectPending && toc(t5) < 6
        pause(0.1);
    end
    check(~app.FigureSelectPending && string(FE.panelType.Value) == "psth" && isempty(app.FigureSelectTimer), ...
        sprintf('the timer fills the rows by itself %.1f s after the release (psth_1 selected again)', toc(t5)));
    app.onNewPanel(Type="psth", Where="rect", Rect=[0.55 0 0.45 0.5]);   % psth_2, beside psth_1 under the raster
    O = app.FigureArrangeOverlay;
    check(app.FigurePreviewState == "drawn" && O.widgets.Count == 3 && rectIs(arrangeBox(app, "psth_2").Position, [0.55 0 0.45 0.5]), ...
        'a panel added: its box comes with the drawing');

    % a move with Snap on: flush against psth_1, an alignment line, the readout; the figure untouched
    app.FigureSnap = true;
    px2 = 2 ./ O.axes.Position(3:4);   % 2 px of the preview: inside the 6 px Arrange snaps within
    r2 = rectOf5("psth_2");
    raw = [0.45 + px2(1), 0, 0.45, 0.5];
    ax2 = findPanelAxes(P, "psth_2");
    p2 = ax2.Position;
    app.onArrangeMoving("psth_2", roiMove(r2, raw));
    w2 = arrangeBox(app, "psth_2");
    G = visibleGuides(app);
    vline = any(arrayfun(@(l) all(abs(l.XData - 0.45) < 1e-9) && abs(diff(l.YData)) > 0.1, G.lines));
    live = abs(ax2.Position(1) - (p2(1) - 0.1 * O.axes.Position(3))) < 1e-6 && all(abs(ax2.Position([2 3 4]) - p2([2 3 4])) < 1e-6);
    check(rectIs(w2.Position, [0.45 0 0.45 0.5]) && vline && any(startsWith(G.texts, "x ") & endsWith(G.texts, " cm")) ...
        && rectIs(rectOf5("psth_2"), r2) && FE.rectX.Value == round(0.45 * pageCm5(1), 2) && app.SelectedPanel == 3 && live, ...
        sprintf(['a move snaps psth_2 flush to psth_1 (2 px off): its box there and its plot with it (live), a magenta line ' ...
        'at the shared edge, the readout in cm (%s), its fields; the figure unchanged'], strjoin(G.texts, " | ")));
    app.onKeyPress(pressed('escape', {}));
    esc = app.FigureArrangeMode == "canceled" && rectIs(w2.Position, r2) && isempty(visibleGuides(app).lines) ...
        && FE.rectX.Value == round(0.55 * pageCm5(1), 2) && isequal(ax2.Position, p2);
    app.onArrangeMoving("psth_2", roiMove(r2, raw));   % the pointer still drags it
    stays = rectIs(w2.Position, r2);
    nUndo = numel(app.FigureHistory.Undo);
    app.onArrangeMoved("psth_2", roiMove(r2, raw));
    check(esc && stays && app.FigureArrangeMode == "" && numel(app.FigureHistory.Undo) == nUndo && rectIs(rectOf5("psth_2"), r2), ...
        'Escape during the drag: the box and the plot go back, the guides go, the fields show the rect again; the box stays put until the release, which changes nothing');
    app.onArrangeMoving("psth_2", roiMove(r2, raw), true);
    altFree = rectIs(w2.Position, raw);
    app.onKeyPress(pressed('escape', {}));
    app.onArrangeMoved("psth_2", roiMove(r2, raw));
    check(altFree && rectIs(rectOf5("psth_2"), r2), 'Alt held: no snapping, the box exactly where the pointer puts it');
    tStep = zeros(3, 20);   % a step of a drag: the box, the plot, the guides, the fields (1) and the window drawn (2); the plot alone moved and drawn (3)
    pgO = app.FigureArrangeOverlay.axes.Position;
    for i = 1:20
        t0 = tic;
        app.onArrangeMoving("psth_2", roiMove(r2, [0.3 + 0.01 * mod(i, 5), 0, 0.45, 0.5]));
        tStep(1, i) = toc(t0);
        drawnow;
        tStep(2, i) = toc(t0);
        if i == 1; app.FigureArrangeOverlay.axes.Position = pgO + [1 0 0 0]; end   % a spy: a step that made the overlay follow the canvas puts it back
    end
    followed = ~isequal(app.FigureArrangeOverlay.axes.Position, pgO + [1 0 0 0]);
    movedLive = ~isequal(ax2.Position, p2);
    app.FigureArrangeOverlay.axes.Position = pgO;
    check(~followed && movedLive, ...
        'during a drag the plot moves along but the overlay does not follow the canvas once per axes moved (the Position listeners wait)');
    app.onKeyPress(pressed('escape', {}));
    app.onArrangeMoved("psth_2", roiMove(r2, r2));
    drawnow;
    ax2 = findPanelAxes(P, "psth_2");
    for i = 1:20
        t0 = tic;
        ax2.Position = p2 + [mod(i, 5) - 2, 0, 0, 0];
        drawnow;
        tStep(3, i) = toc(t0);
    end
    ax2.Position = p2;
    msStep = 1000 * median(tStep, 2);
    check(msStep(2) < 100 && isequal(findPanelAxes(P, "psth_2").Position, p2) && rectIs(rectOf5("psth_2"), r2), ...
        sprintf(['a step of a drag takes %.1f ms in the app (box, plot moved along, guides, fields) and %.1f ms drawn ' ...
        '(medians of 20; the first step %.1f ms; moving the PSTH''s axes alone and drawing them %.1f ms); Escape puts the plot back'], ...
        msStep(1), msStep(2), 1000 * tStep(2, 1), msStep(3)));

    % equal spacing and equal size: three panels in a row (the rects only, not drawn again)
    cfgA = app.gatherConfig();
    cfgS = cfgA;
    pS = cfgS.Figures(k5).panels;
    pS(1).rect = [0 0.6 0.2 0.4]; pS(2).rect = [0.3 0.6 0.2 0.4]; pS(3).rect = [0.75 0.6 0.15 0.4];
    cfgS.Figures(k5).panels = pS;
    app.applyConfig(cfgS);
    app.onPanelSelected(3);
    r2 = rectOf5("psth_2");
    app.onArrangeMoving("psth_2", roiMove(r2, [0.6 + px2(1), 0.6, 0.15, 0.4]));
    G = visibleGuides(app);
    eqTexts = G.texts(startsWith(G.texts, "= "));
    spaced = rectIs(arrangeBox(app, "psth_2").Position, [0.6 0.6 0.15 0.4]) && numel(eqTexts) == 2 && all(eqTexts == eqTexts(1)) ...
        && all(endsWith(eqTexts, " cm"));
    app.onKeyPress(pressed('escape', {}));
    app.onArrangeMoved("psth_2", roiMove(r2, r2));
    app.onArrangeMoving("psth_2", roiMove(r2, [0.75, 0.6, 0.2 - px2(1), 0.4]));
    G = visibleGuides(app);
    sized = rectIs(arrangeBox(app, "psth_2").Position, [0.75 0.6 0.2 0.4]) && any(contains(G.texts, "= raster_1")) ...
        && any(arrayfun(@(l) numel(l.XData) == 5, G.lines));
    app.onKeyPress(pressed('escape', {}));
    app.onArrangeMoved("psth_2", roiMove(r2, r2));
    app.applyConfig(cfgA);
    check(spaced && sized && rectIs(rectOf5("psth_2"), [0.55 0 0.45 0.5]), ...
        sprintf(['psth_2 moved near an equal spacing snaps to it (both gaps read "%s"); its right edge near raster_1''s ' ...
        'width snaps to it (the readout says "= raster_1", raster_1 outlined)'], strjoin(eqTexts, '", "')));

    % a press that moves the pointer a pixel is a click: the panel is not snapped (to the grid or an edge), nothing is recorded
    cfgJ = app.gatherConfig();
    cfgJ.Figures(k5).panels(3).rect = [0.6137 0.0213 0.3 0.3];   % off the grid, away from the other panels' edges
    app.applyConfig(cfgJ);
    rJ = rectOf5("psth_2");
    nUndoJ = numel(app.FigureHistory.Undo);
    wob = rJ + [px2(1) / 2 0 0 0];   % half of 2 px
    app.onArrangeMoving("psth_2", roiMove(rJ, wob));
    app.onArrangeMoved("psth_2", roiMove(rJ, wob));
    stayed = rectIs(rectOf5("psth_2"), rJ) && numel(app.FigureHistory.Undo) == nUndoJ && contains(app.StatusBar.Text, "is where it was");
    far = rJ + [2 * px2(1) 0 0 0];   % 4 px: a drag, snapped as before
    app.onArrangeMoving("psth_2", roiMove(rJ, far));
    app.onArrangeMoved("psth_2", roiMove(rJ, far));
    moved = ~rectIs(rectOf5("psth_2"), rJ) && numel(app.FigureHistory.Undo) == nUndoJ + 1;
    app.applyConfig(cfgA);
    check(stayed && moved, 'a drag under 3 px is a click: the panel stays exactly where it was, not snapped, no undo step; one of 4 px moves it');

    % a resize that parts psth_1 from the raster: the time stack's labels change, but while Arrange is on nothing is drawn
    % or dressed again: the parts are laid out at the new rect (psth_1 alone), the preview out of date until Arrange is off
    app.FigureSnap = false;
    ax1 = findPanelAxes(P, "psth_1");
    axR = findPanelAxes(P, "raster_1");
    pR = axR.Position;
    lines0 = findall(figAxes(), 'Type', 'line');
    r1 = rectOf5("psth_1");
    busy0 = app.FigurePreviewBusyCount;
    app.onArrangeMoving("psth_1", roiMove(r1, [0 0 0.45 0.4]));
    app.onArrangeMoved("psth_1", roiMove(r1, [0 0 0.45 0.4]));
    R = getappdata(P, 'FigureLayoutResult');
    out1 = R.panels(R.ids == "psth_1").outer;
    check(rectIs(rectOf5("psth_1"), [0 0 0.45 0.4]) && app.FigureHistory.undoLabel() == "Resize panel" && app.FigurePreviewState == "stale" ...
        && isvalid(ax1) && isvalid(axR) && isequal(axR.Position, pR) && all(isvalid(lines0)) && abs(out1(4) - 0.4 * R.page(4)) < 2.5 ...
        && rectIs(arrangeBox(app, "psth_1").Position, [0 0 0.45 0.4]) && app.FigurePreviewBusyCount == busy0 && app.FigureArrangeDirty ...
        && contains(app.StatusBar.Text, "Laid out") && contains(app.StatusBar.Text, "Arrange is off"), ...
        sprintf(['psth_1 resized off the raster (no longer flush): laid out at its new rect in place (its plot %.0f px of %.0f), ' ...
        'nothing drawn (the same lines; the raster where it was), the preview out of date ("%s")'], out1(4), R.page(4), app.StatusBar.Text));
    app.onUndoRedo("undo");
    check(rectIs(rectOf5("psth_1"), r1) && rectIs(arrangeBox(app, "psth_1").Position, r1), 'Undo: the rect and its box back');
    % a move that snaps psth_2 flush against psth_1: the panels touch now; laid out in place all the same, nothing drawn
    app.FigureSnap = true;
    if app.FigurePreviewState ~= "drawn"; app.refreshFigurePreview(Force=true); end
    r2 = rectOf5("psth_2");
    axR = findPanelAxes(P, "raster_1");
    ax2 = findPanelAxes(P, "psth_2");
    busy0 = app.FigurePreviewBusyCount;
    t0 = tic;
    app.onArrangeMoving("psth_2", roiMove(r2, [0.45 + px2(1), 0, 0.45, 0.5]));
    app.onArrangeMoved("psth_2", roiMove(r2, [0.45 + px2(1), 0, 0.45, 0.5]));
    tFlush = toc(t0);
    check(rectIs(rectOf5("psth_2"), [0.45 0 0.45 0.5]) && app.FigurePreviewState == "stale" && app.FigurePreviewBusyCount == busy0 ...
        && isvalid(axR) && findPanelAxes(P, "raster_1") == axR && isvalid(ax2) && findPanelAxes(P, "psth_2") == ax2 ...
        && rectIs(arrangeBox(app, "psth_2").Position, [0.45 0 0.45 0.5]), ...
        sprintf(['psth_2 snapped flush against psth_1: laid out in place in %.2f s, nothing drawn (psth_2''s axes kept), ' ...
        'out of date (state %s, busy +%d)'], tFlush, app.FigurePreviewState, app.FigurePreviewBusyCount - busy0));
    app.onUndoRedo("undo");
    app.FigureSnap = false;
    app.refreshFigurePreview(Force=true);

    % a slow preview (the time gate exceeded): a release lays the drawing out at the new rect all the same; one that parts
    % the stack leaves it out of date (laid out, saying so); out of date, a release still lays it out
    app.FigureAutoSlider.Value = 1e-6;   % Auto on, under 2 microseconds: no redraw fits
    app.FigureSnap = false;
    nUndo = numel(app.FigureHistory.Undo);
    lines0 = findall(figAxes(), 'Type', 'line');
    ax12 = [findPanelAxes(P, "psth_1") findPanelAxes(P, "psth_2")];   % the two to move (drawn anew once the preview is drawn)
    r1 = rectOf5("psth_1");
    app.onArrangeMoving("psth_1", roiMove(r1, [0 0 0.45 0.4]));
    app.onArrangeMoved("psth_1", roiMove(r1, [0 0 0.45 0.4]));
    R = getappdata(P, 'FigureLayoutResult');
    out1 = R.panels(R.ids == "psth_1").outer;
    gated = app.FigurePreviewState == "stale" && contains(app.StatusBar.Text, "Laid out") && all(isvalid(lines0)) ...
        && abs(out1(4) - 0.4 * R.page(4)) < 2.5;
    r2 = rectOf5("psth_2");
    app.onArrangeMoving("psth_2", roiMove(r2, [0.5 0 0.45 0.5]));
    app.onArrangeMoved("psth_2", roiMove(r2, [0.5 0 0.45 0.5]));
    R = getappdata(P, 'FigureLayoutResult');
    out2 = R.panels(R.ids == "psth_2").outer;
    staleLaid = app.FigurePreviewState == "stale" && abs(out2(1) - (R.page(1) + 0.5 * R.page(3))) < 2.5 && all(isvalid(lines0)) ...
        && rectIs(arrangeBox(app, "psth_2").Position, [0.5 0 0.45 0.5]) && numel(app.FigureHistory.Undo) == nUndo + 2;
    check(gated && staleLaid, ...
        sprintf(['with the time gate exceeded: psth_1 parted from the raster is laid out at its new rect (its plot %.0f px of %.0f), ' ...
        'nothing drawn, the preview out of date and the status bar saying "Laid out ..."; then psth_2 moved over the out-of-date ' ...
        'preview is laid out there too (x %.0f px)'], out1(4), R.page(4), out2(1)));
    % Arrange off: the preview Arrange left out of date is drawn again as after any edit, when Auto allows it (a timer a
    % moment after the toggle); with Auto off, or over its limit, it stays out of date and the status bar says so
    nudge5 = @(x) app.onArrangeMoved("psth_2", roiMove(rectOf5("psth_2"), [x 0 0.45 0.5]));
    app.FigureAutoSlider.Value = 0;
    arrangeToggle(app, false);
    offNoAuto = app.FigurePreviewState == "stale" && all(isvalid(lines0)) && isempty(app.FigureSettleTimer) ...
        && contains(app.StatusBar.Text, "Auto is off") && ~app.FigureArrangeDirty;
    arrangeToggle(app, true);
    app.FigureAutoSlider.Value = 1e-6;   % Auto on again, the time gate exceeded
    nudge5(0.52);
    t0 = tic;
    arrangeToggle(app, false);
    tOff = toc(t0);
    timed = isa(app.FigureSettleTimer, 'timer') && isvalid(app.FigureSettleTimer) && app.FigurePreviewState == "stale";
    fireTimer(app.FigureSettleTimer);
    offGated = timed && app.FigurePreviewState == "stale" && all(isvalid(lines0)) && contains(app.StatusBar.Text, "over Auto's limit");
    arrangeToggle(app, true);
    autoAlways(app);
    app.FigureAutoSlider.Value = 1;
    nudge5(0.5);
    arrangeToggle(app, false);
    stillStale = app.FigurePreviewState == "stale";
    fireTimer(app.FigureSettleTimer);
    offAuto = stillStale && app.FigurePreviewState == "drawn" && ~any(isvalid(ax12)) && isempty(app.FigureSettleTimer);
    check(offNoAuto && offGated && offAuto, ...
        sprintf(['Arrange off with Auto off: the preview stays laid out and out of date, saying so; with Auto on over its ' ...
        'limit, the timer leaves it so; with Auto on and the drawing quick enough, the timer draws it again (the panels ' ...
        'moved drawn anew), labels and stacks caught up; the toggle itself took %.2f s'], tOff));
    arrangeToggle(app, true);
    for i = 1:4; app.onUndoRedo("undo"); end
    app.refreshFigurePreview(Force=true);

    % the unit cases of the snapping (private/snapRect)
    snapC = @EphysFigGenApp.snapRectFor;
    tl = [0.02 0.02];
    oth = [0 0.5 0.5 0.5];
    [a1, g1] = snapC([0.01 0.1 0.3 0.3], [0.2 0.1 0.3 0.3], oth, [0 0], tl);
    [a2, g2] = snapC([0.1 0.19 0.3 0.3], [0.1 0 0.3 0.3], oth, [0 0], tl);
    [a3, g3] = snapC([0.16 0.1 0.2 0.2], [0.3 0.1 0.2 0.2], oth, [0 0], [0.02 0.001]);
    [a4, g4] = snapC([0.69 0.1 0.3 0.2], [0.6 0.1 0.3 0.2], oth, [0 0], tl);
    [a5, g5] = snapC([0.61 0 0.2 0.3], [0.7 0 0.2 0.3], [0 0 0.2 0.3; 0.3 0 0.2 0.3], [0 0], tl);
    [a6, g6] = snapC([0.39 0 0.2 0.3], [0.3 0 0.2 0.3], [0 0 0.2 0.3; 0.8 0 0.2 0.3], [0 0], [0.02 0.001]);
    [a7, g7] = snapC([0.1 0.1 0.49 0.2], [0.1 0.1 0.3 0.2], oth, [0 0], tl, Names="raster_1");
    [a8, g8] = snapC([0.01 0.1 0.59 0.2], [0.2 0.1 0.4 0.2], oth, [0 0], tl);
    [a9, g9] = snapC([0.62 0.12 0.2 0.2], [0.7 0.12 0.2 0.2], zeros(0, 4), [0.05 0.05], [0.001 0.001]);
    [a10, g10] = snapC([0.01 0.1 0.3 0.3], [0.2 0.1 0.3 0.3], oth, [0 0], [0 0]);
    [a11, g11] = snapC([0.49 0.51 0 0], [], oth, [0.05 0.05], tl);
    check(rectIs(a1, [0 0.1 0.3 0.3]) && g1.x.kind == "edge" && g1.mode == "move" && size(g1.lines, 1) >= 1 ...
        && rectIs(a2, [0.1 0.2 0.3 0.3]) && g2.y.kind == "edge" ...
        && rectIs(a3, [0.15 0.1 0.2 0.2]) && g3.x.kind == "center" ...
        && rectIs(a4, [0.7 0.1 0.3 0.2]) && g4.x.kind == "page" ...
        && rectIs(a5, [0.6 0 0.2 0.3]) && g5.x.kind == "spacing" && nnz([g5.gaps.equal]) == 2 ...
        && rectIs(a6, [0.4 0 0.2 0.3]) && nnz([g6.gaps.equal]) == 2 ...
        && rectIs(a7, [0.1 0.1 0.5 0.2]) && g7.mode == "resize" && isstruct(g7.size) && g7.size.name == "raster_1" ...
        && rectIs(a8, [0 0.1 0.6 0.2]) && isequal(g8.moved, [true false; false false]) ...
        && rectIs(a9, [0.6 0.1 0.2 0.2]) && g9.x.kind == "grid" && g9.y.kind == "grid" ...
        && rectIs(a10, [0.01 0.1 0.3 0.3]) && g10.x.kind == "" ...
        && rectIs(a11, [0.5 0.5 0 0]) && g11.mode == "point", ...
        ['snapRect: a moved rect to another''s same edge, abutting it, centered on it, the page''s edge, an equal spacing ' ...
        '(beyond a neighbor, and between two), a resized edge to an equal width (named), only the edge dragged, the step''s ' ...
        'grid, nothing with no reach (Alt), a corner clicked']);

    % the arrow keys, after a click on the page: a step, ten, a pixel; Alt resizes; three presses are one undo step
    app.onPanelSelected(3);
    app.onArrangeClicked("", []);
    focus1 = app.FigureArrangeFocus;
    app.FigureHistory.CoalesceSeconds = 30;   % a loaded machine: the presses stay one burst however long each takes
    nUndo = numel(app.FigureHistory.Undo);
    r2 = rectOf5("psth_2");
    for i = 1:3; app.onKeyPress(pressed('leftarrow', {})); end
    three = all(abs(rectOf5("psth_2") - (r2 - [3 * stepX 0 0 0])) < 1e-9) && numel(app.FigureHistory.Undo) == nUndo + 1 ...
        && app.FigureHistory.undoLabel() == "Move panel" && ~isempty(visibleGuides(app).texts);
    app.onKeyPress(pressed('leftarrow', {'shift'}));
    ten = all(abs(rectOf5("psth_2") - (r2 - [13 * stepX 0 0 0])) < 1e-9);
    pxW = app.FigureArrangeOverlay.axes.Position(3);
    app.onKeyPress(pressed('rightarrow', {'control'}));
    onePx = all(abs(rectOf5("psth_2") - (r2 - [13 * stepX - 1 / pxW 0 0 0])) < 1e-9) && numel(app.FigureHistory.Undo) == nUndo + 1;
    r2b = rectOf5("psth_2");
    app.onKeyPress(pressed('rightarrow', {'alt'}));
    grown = all(abs(rectOf5("psth_2") - (r2b + [0 0 stepX 0])) < 1e-9) && app.FigureHistory.undoLabel() == "Resize panel" ...
        && numel(app.FigureHistory.Undo) == nUndo + 2;
    check(focus1 && three && ten && onePx && grown && rectIs(arrangeBox(app, "psth_2").Position, rectOf5("psth_2")), ...
        'the arrows nudge psth_2 by the snap step (three presses one undo step "Move panel"), Shift by ten, Ctrl by a preview pixel; Alt+Right widens it ("Resize panel"); its box follows');
    hidden = false;   % the cues' timer: a second after the last press (a loaded machine runs it late: waited for, up to 6 s)
    t5 = tic;
    while ~hidden && toc(t5) < 6
        pause(0.25);
        hidden = isempty(visibleGuides(app).lines) && isempty(visibleGuides(app).texts);
    end
    waited = toc(t5);
    FE.panelTitle.Value = 'nudged';
    FE.panelTitle.ValueChangedFcn(FE.panelTitle, []);
    r2c = rectOf5("psth_2");
    app.onKeyPress(pressed('leftarrow', {}));
    notNudged = ~app.FigureArrangeFocus && isequal(rectOf5("psth_2"), r2c);
    app.onArrangeClicked("", []);
    app.onKeyPress(pressed('uparrow', {'control' 'alt'}));
    check(hidden && notNudged && app.SelectedPanel == 1 && isequal(rectOf5("psth_2"), r2c), ...
        sprintf(['the guides go a second after the last press; an edit in the editor takes the arrows back; Ctrl+Alt+arrows ' ...
        'still select a panel (guides hidden %d after %.1f s, not nudged %d, selected panel %d, status "%s")'], hidden, waited, ...
        notNudged, app.SelectedPanel, string(app.StatusBar.Text)));
    app.FigureHistory.CoalesceSeconds = coalesce5ha;

    % several panels at once: Shift+click builds the selection; a drag moves them all (one step), a resize widens each
    % alike, Escape puts them back, the arrows nudge them all, Remove panel removes them all; a plain click selects one
    app.FigureSnap = false;
    cfgM = app.gatherConfig();
    pM = cfgM.Figures(k5).panels;
    iA = find([pM.id] == "psth_1"); iB = find([pM.id] == "psth_2");
    pM(iA).rect = [0 0 0.4 0.4]; pM(iB).rect = [0.5 0 0.4 0.4];
    cfgM.Figures(k5).panels = pM;
    app.applyConfig(cfgM);
    app.refreshFigurePreview(Force=true);
    blue = [0.05 0.45 0.95];
    app.onArrangeClicked("psth_1", struct('SelectionType', "left"));
    app.onArrangeClicked("psth_2", struct('SelectionType', "shift"));
    wA = arrangeBox(app, "psth_1"); wB = arrangeBox(app, "psth_2"); wC = arrangeBox(app, "raster_1");
    primaryB = app.Config.Figures(k5).panels(app.SelectedPanel).id == "psth_2" && isequal(app.FigurePanelExtra, "psth_1");
    check(primaryB && isequal(wA.Color, blue) && wA.LineWidth == 1 && isequal(wB.Color, blue) && wB.LineWidth == 2 && ~isequal(wC.Color, blue), ...
        'Shift+click adds psth_2 to psth_1: both boxes blue, the last clicked (the editor''s panel) thicker, the raster not');
    rA = rectOf5("psth_1"); rB = rectOf5("psth_2");
    pg = app.FigureArrangeOverlay.axes.Position;
    axA = findPanelAxes(P, "psth_1");
    pA = axA.Position;
    nUndo = numel(app.FigureHistory.Undo);
    app.onArrangeMoving("psth_2", roiMove(rB, rB + [0.05 0.05 0 0]));
    liveA = all(abs(axA.Position(1:2) - (pA(1:2) + [0.05 0.05] .* pg(3:4))) < 1e-6) && rectIs(wA.Position, rA + [0.05 0.05 0 0]);
    app.onArrangeMoved("psth_2", roiMove(rB, rB + [0.05 0.05 0 0]));
    movedAll = rectIs(rectOf5("psth_1"), rA + [0.05 0.05 0 0]) && rectIs(rectOf5("psth_2"), rB + [0.05 0.05 0 0]) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1 && app.FigureHistory.undoLabel() == "Move panels";
    app.onUndoRedo("undo");
    back = rectIs(rectOf5("psth_1"), rA) && rectIs(rectOf5("psth_2"), rB);
    check(liveA && movedAll && back, ...
        'a drag of psth_2 moves psth_1 too, by the same shift (its box and its plot along the way); one undo step "Move panels", undone as one');
    app.onArrangeMoving("psth_2", roiMove(rB, rB + [0 0 0.05 0]));
    app.onArrangeMoved("psth_2", roiMove(rB, rB + [0 0 0.05 0]));
    widened = rectIs(rectOf5("psth_1"), rA + [0 0 0.05 0]) && rectIs(rectOf5("psth_2"), rB + [0 0 0.05 0]) ...
        && app.FigureHistory.undoLabel() == "Resize panels";
    app.onUndoRedo("undo");
    pA2 = findPanelAxes(P, "psth_1").Position;
    app.onArrangeMoving("psth_2", roiMove(rB, rB + [0.1 0 0 0]));
    app.onKeyPress(pressed('escape', {}));
    escAll = rectIs(arrangeBox(app, "psth_1").Position, rA) && rectIs(arrangeBox(app, "psth_2").Position, rB) ...
        && isequal(findPanelAxes(P, "psth_1").Position, pA2);
    nUndo = numel(app.FigureHistory.Undo);
    app.onArrangeMoved("psth_2", roiMove(rB, rB + [0.1 0 0 0]));
    escAll = escAll && numel(app.FigureHistory.Undo) == nUndo && rectIs(rectOf5("psth_1"), rA);
    check(widened && escAll, ...
        'a resize of psth_2''s right edge widens psth_1 by as much ("Resize panels"); Escape during a drag puts both boxes and the plots back, the release changes nothing');
    app.onArrangeClicked("", []);   % (a click on the page: the arrows are Arrange's; the selection stays with Shift)
    app.onArrangeClicked("psth_1", struct('SelectionType', "shift"));
    app.onKeyPress(pressed('rightarrow', {}));
    nudgedAll = rectIs(rectOf5("psth_1"), rA + [stepX 0 0 0]) && rectIs(rectOf5("psth_2"), rB + [stepX 0 0 0]) ...
        && app.FigureHistory.undoLabel() == "Move panels";
    app.onUndoRedo("undo");
    app.onArrangeClicked("psth_2", struct('SelectionType', "left"));   % a plain click on one of several: kept for a drag, then alone at the release
    kept = numel(app.FigurePanelExtra) == 1 && ~isempty(app.Fig.WindowButtonUpFcn);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    alone = isempty(app.FigurePanelExtra) && app.Config.Figures(k5).panels(app.SelectedPanel).id == "psth_2" ...
        && arrangeBox(app, "psth_1").LineWidth == 1 && ~isequal(arrangeBox(app, "psth_1").Color, blue) && isempty(app.Fig.WindowButtonUpFcn);
    check(nudgedAll && kept && alone, ...
        'with both selected the arrow nudges both ("Move panels"); a plain click on one keeps them for a drag, and without one it alone is selected at the release');
    app.onArrangeClicked("psth_1", struct('SelectionType', "shift"));
    nP = numel(app.Config.Figures(k5).panels);
    cms = findall(app.Fig, 'Type', 'uicontextmenu', 'Tag', 'arrangeMenu');
    cmA = cms(arrayfun(@(c) isequal(c.UserData, "psth_1"), cms));
    mi = findall(cmA, 'Tag', 'removePanel');
    onBox = isscalar(cmA) && isequal(arrangeBox(app, "psth_1").ContextMenu, cmA);
    removedAll = false;
    if isscalar(mi)
        mi.MenuSelectedFcn(mi, []);
        removedAll = numel(app.Config.Figures(k5).panels) == nP - 2 && ~any(ismember([app.Config.Figures(k5).panels.id], ["psth_1" "psth_2"])) ...
            && app.FigureHistory.undoLabel() == "Remove panels" && isempty(app.FigurePanelExtra);
        app.onUndoRedo("undo");
    end
    cmB = arrangeBox(app, "psth_1").ContextMenu;
    boxMenu = "none";
    if ~isempty(cmB) && isvalid(cmB)
        boxMenu = sprintf("%s Tag=%s UserData=%s items=[%s]", class(cmB), string(cmB.Tag), strjoin(string(cmB.UserData), ","), ...
            strjoin(string(get(cmB.Children, 'Text')), "|"));
    end
    check(onBox && removedAll && numel(app.Config.Figures(k5).panels) == nP, ...
        sprintf(['with two selected, a box''s Remove panel removes both, one undo step "Remove panels"; Undo brings them back ' ...
        '(menus found %d, psth_1''s on its box %d, its Remove item %d; the box''s menu: %s)'], numel(cms), onBox, numel(mi), boxMenu));
    app.onArrangeClicked("psth_1", struct('SelectionType', "left"));

    % Set corners: two clicks on the page; Escape and a click off the page cancel
    app.FigureSnap = false;
    app.onPanelSelected(2);
    FE.setCorners.ButtonPushedFcn(FE.setCorners, []);
    O = app.FigureArrangeOverlay;
    started = app.FigureArrangeMode == "corners" && app.Fig.Pointer == "crosshair" && contains(app.StatusBar.Text, "first corner") ...
        && strcmp(arrangeBox(app, "psth_1").InteractionsAllowed, 'none');
    clickPage(app, [0.1 0.1]);
    first = isstruct(app.FigureCorners) && numel(app.FigureCorners.first) == 2 && isvalid(app.FigureArrangeOverlay.band) ...
        && contains(app.StatusBar.Text, "opposite corner");
    clickPage(app, [0.4 0.45]);
    rc = rectOf5("psth_1");
    slack = 2 ./ O.axes.Position([3 4 3 4]);
    check(started && first && all(abs(rc - [0.1 0.1 0.3 0.35]) <= slack) && app.FigureHistory.undoLabel() == "Set corners" ...
        && app.FigureArrangeMode == "" && app.Fig.Pointer == "arrow" && strcmp(arrangeBox(app, "psth_1").InteractionsAllowed, 'all') ...
        && rectIs(arrangeBox(app, "psth_1").Position, rc), ...
        sprintf('Set corners: a crosshair and locked boxes; two clicks give psth_1 the rect between them (%s), one undo step; the boxes free again', mat2str(rc, 3)));
    FE.setCorners.ButtonPushedFcn(FE.setCorners, []);
    clickPage(app, [0.2 0.2]);
    app.onKeyPress(pressed('escape', {}));
    escC = app.FigureArrangeMode == "" && isempty(app.FigureCorners) && isempty(app.FigureArrangeOverlay.band) && app.Fig.Pointer == "arrow" ...
        && isequal(rectOf5("psth_1"), rc);
    FE.setCorners.ButtonPushedFcn(FE.setCorners, []);
    box5 = getpixelposition(O.axes, true);
    app.Fig.CurrentPoint = box5(1:2) - [8 8];
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    check(escC && app.FigureArrangeMode == "" && contains(app.StatusBar.Text, "off the page") && isequal(rectOf5("psth_1"), rc), ...
        'Escape after the first corner, or a click off the page, ends Set corners: nothing changes');
    app.onUndoRedo("undo");

    % New panel drawn on the preview: from a script, and from the window (its place offered now)
    nP = numel(app.Config.Figures(k5).panels);
    app.onNewPanel(Type="continuous", Where="draw");
    drawStarted = app.FigureArrangeMode == "corners" && app.FigureCorners.what == "new";
    clickPage(app, [0.6 0.05]);
    clickPage(app, [0.95 0.3]);
    f5 = app.Config.Figures(k5);
    drawn5 = numel(f5.panels) == nP + 1 && f5.panels(end).type == "continuous" && all(abs(f5.panels(end).rect - [0.6 0.05 0.35 0.25]) <= slack) ...
        && app.FigureHistory.undoLabel() == "Add panel" && isstruct(app.FigureArrangeOverlay) && app.FigureArrangeOverlay.widgets.Count == nP + 1;
    app.onUndoRedo("undo");
    answerDialog('New panel', @drawPanelAnswer);
    app.onNewPanel();
    seenDraw = getappdata(groot, 'drawPanelSeen');
    if isappdata(groot, 'drawPanelSeen'); rmappdata(groot, 'drawPanelSeen'); end
    fromWindow = app.FigureArrangeMode == "corners" && isstruct(app.FigureCorners) && app.FigureCorners.payload.Type == "psth";
    app.onKeyPress(pressed('escape', {}));
    check(drawStarted && drawn5 && isstruct(seenDraw) && any(seenDraw.items == "Draw it on the preview (two clicks)") && seenDraw.message == "" ...
        && fromWindow && numel(app.Config.Figures(k5).panels) == nP, ...
        'New panel, Where "draw": two clicks on the preview place it (one step "Add panel"); the window offers "Draw it on the preview" and OK starts the clicks');

    % the floating legend: its dashed box, dragged, makes a legend panel there; no plot area changes size
    cfgL = app.gatherConfig();
    pL = cfgL.Figures(k5).panels([1 2]);
    pL(1).rect = [0 0.5 0.6 0.5];
    pL(2).rect = [0 0 0.6 0.5];
    cfgL.Figures(k5).panels = pL;
    app.applyConfig(cfgL);
    app.onPanelSelected(1);
    app.refreshFigurePreview(Force=true);
    R = getappdata(P, 'FigureLayoutResult');
    O = app.FigureArrangeOverlay;
    if string(R.legendMode) == "float" && isstruct(O) && ~isempty(O.legend) && isvalid(O.legend)
        wL = O.legend;
        dashed = string(wL.Tag) == "arrangeBox:legend" && isequal(wL.StripeColor, [1 1 1]);
        posP = findPanelAxes(P, "psth_1").Position;
        lr = O.legendRect;
        cur = [0.65 0.3 0.3 0.4];
        nUndoL = numel(app.FigureHistory.Undo);
        nPanelsL = numel(app.Config.Figures(k5).panels);
        wob = lr + [1 / O.axes.Position(3), 0, 0, 0];   % 1 px: a click that wobbled
        app.onArrangeMoving(":legend", roiMove(lr, wob));
        app.onArrangeMoved(":legend", roiMove(lr, wob));
        wobbled = numel(app.Config.Figures(k5).panels) == nPanelsL && rectIs(wL.Position, lr) && contains(app.StatusBar.Text, "The legend is where it was");
        app.onArrangeMoving(":legend", roiMove(lr, cur));   % dragged away and back
        app.onArrangeMoving(":legend", roiMove(cur, lr));
        app.onArrangeMoved(":legend", roiMove(cur, lr));
        check(wobbled && numel(app.Config.Figures(k5).panels) == nPanelsL && numel(app.FigureHistory.Undo) == nUndoL && rectIs(wL.Position, lr), ...
            'a click that wobbles on the legend''s box, or a drag back to where it started, adds no legend panel and no undo step');
        app.onArrangeMoving(":legend", roiMove(lr, cur));
        app.onArrangeMoved(":legend", roiMove(lr, cur));
        f5 = app.Config.Figures(k5);
        iL = find([f5.panels.type] == "legend", 1);
        posP2 = findPanelAxes(P, "psth_1").Position;
        check(dashed && ~isempty(iL) && f5.panels(iL).id == "legend_1" && rectIs(f5.panels(iL).rect, cur) ...
            && app.FigureHistory.undoLabel() == "Add panel" && max(abs(posP2 - posP)) < 1.5 ...
            && (isempty(app.FigureArrangeOverlay.legend) || ~isvalid(app.FigureArrangeOverlay.legend)) && ~isempty(arrangeBox(app, "legend_1")), ...
            'the legend floating in free space has a dashed box; dragged, a legend panel (legend_1) takes its place there, one step "Add panel"; psth_1''s plot area keeps its size');
        app.onUndoRedo("undo");
    else
        check(false, "the legend floats in the free space right of the panels: legendMode " + string(R.legendMode));
    end

    % out of date: the boxes stay, at the rects as edited
    app.FigureAutoSlider.Value = 0;
    app.onPanelSelected(2);
    FE.rectX.Value = 1;
    FE.rectX.ValueChangedFcn(FE.rectX, []);
    check(app.FigurePreviewState == "stale" && isstruct(app.FigureArrangeOverlay) && abs(arrangeBox(app, "psth_1").Position(1) - 1 / pageCm5(1)) < 1e-9, ...
        'an edit with Auto off: the preview is out of date, the boxes stay, psth_1''s at the x typed');
    % another figure not drawn, a probe figure: no overlay, and why
    app.onAddFigure("psth");
    [shownO, whyO] = app.syncArrangeOverlay();
    cfgP = app.gatherConfig();
    cfgP.Figures(end).probe.enabled = true;
    app.applyConfig(cfgP);
    [shownP, whyP] = app.syncArrangeOverlay();
    app.onRemoveFigure();
    app.onFigureSelected(k5);
    app.FigureAutoSlider.Value = 1;
    app.refreshFigurePreview(Force=true);
    back5 = isstruct(app.FigureArrangeOverlay) && app.FigureArrangeOverlay.panel == app.FigurePreviewPanel;
    check(~shownO && contains(whyO, "first (Ctrl+P)") && ~shownP && contains(whyP, "probe figure") && back5, ...
        sprintf('another figure not drawn: no overlay ("%s"); a probe figure: none ("%s"); the figure drawn again: the overlay back', whyO, whyP));

    % off: the boxes go, the outline and Ctrl+Click are back
    arrangeToggle(app, false);
    app.onPanelSelected(1);
    [~, nmOff] = markBox(app.FigurePreviewPanel);
    app.onKeyPress(pressed('control', {'control'}));
    app.onFigurePanelClicked(app.Config.Figures(k5).id, "psth_1", true, false);
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));
    K = app.FigureArrangeKept;
    hiddenK = isstruct(K) && isvalid(K.axes) && ~K.axes.Visible && K.axes.PickableParts == "none" ...
        && ~any(arrayfun(@(o) logical(o.Visible), allchild(K.axes)));
    check(~app.FigureArrange && isempty(app.FigureArrangeOverlay) && hiddenK ...
        && nmOff == 4 && app.SelectedPanel == 2 && ~contains(app.FigurePreviewHint.Text, "Arrange") && isempty(app.FigurePanelExtra), ...
        'Arrange off: the overlay and its boxes hidden (kept for the next time, taking no click), the selected panel outlined again, Ctrl+Click selects as before');
    wK = K.widgets('psth_1');   % (arrangeBox reads the overlay shown: none while Arrange is off)
    t0 = tic;
    arrangeToggle(app, true);
    tOn = toc(t0);
    O = app.FigureArrangeOverlay;
    check(isstruct(O) && O.axes == K.axes && logical(O.axes.Visible) && isequal(arrangeBox(app, "psth_1"), wK) ...
        && logical(wK.Visible) && isempty(app.FigureArrangeKept), ...
        sprintf(['Arrange on again: the same overlay and boxes shown again, none made (%.2f s; overlay %d, the same axes %d, ' ...
        'visible %d, the same box %d, kept cleared %d, the kept one over the preview %d)'], tOn, isstruct(O), ...
        isstruct(O) && O.axes == K.axes, isstruct(O) && logical(O.axes.Visible), isequal(arrangeBox(app, "psth_1"), wK), ...
        isempty(app.FigureArrangeKept), K.panel == app.FigurePreviewPanel));
    arrangeToggle(app, false);

    noFigures();
    app.FigureSnap = snap5ha{1};
    app.FigureSnapStep = snap5ha{2};
    unitsTo(units5ha);
    app.Tabs.SelectedTab = app.TabData;
    clear restore5ha
end

if S.sec("5h.align", "Arrange's align bar: in the templates' place while Arrange is on; left edges by the boxes, the axes and the labels; to the page; Space evenly with even gaps and with a Gap; one undo step each, laid out in place; its choices remembered and its Gap in the units picked")
    noFigures();
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % (no Ctrl held from an earlier section)
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);
    restore5hb = onCleanup(@() resetAutoLimit(app));
    units5hb = app.FigureRectUnits;
    align5hb = {app.FigureAlignBy, app.FigureAlignTo, app.FigureAlignGap};
    app.FigureHistory = FigureEditHistory();
    unitsTo("cm");
    app.onAddFigure("rasterPsth");
    k5 = app.SelectedFigure;
    cfgB = app.gatherConfig();
    pB = cfgB.Figures(k5).panels;
    pB(1).rect = [0.1 0.55 0.4 0.4];   % raster_1 and psth_1 apart (no time stack), their left edges apart
    pB(2).rect = [0.25 0.05 0.3 0.4];
    cfgB.Figures(k5).panels = pB;
    app.applyConfig(cfgB);
    app.onPanelSelected(1);
    app.refreshFigurePreview(Force=true);
    P = app.FigurePreviewPanel;
    rectOf = @(id) app.Config.Figures(k5).panels([app.Config.Figures(k5).panels.id] == id).rect;
    pageCmB = figureExportSize(app.Config.Export, [], app.Config.Figures(k5));
    B = app.FigureAlignBar;
    T = app.FigureTemplateBar;
    host0 = app.FigurePreviewHost.Position;
    off0 = ~B.grid.Visible && logical(T.Visible) && logical(app.FigureArrangeButton.Visible);
    arrangeToggle(app, true);
    check(off0 && logical(B.grid.Visible) && ~T.Visible && logical(app.FigureArrangeButton.Visible) ...
        && isequal(app.FigurePreviewHost.Position, host0) && B.grid.Parent == T.Parent && isequal(B.grid.Layout, T.Layout) ...
        && B.buttons.left.Enable == "on" && B.buttons.spaceX.Enable == "off" && B.buttons.spaceY.Enable == "off" ...
        && contains(app.FigurePreviewHint.Text, "the bar above"), ...
        ['Arrange on: the align bar in the templates'' place (the same cell; the preview keeps its size), Arrange still ' ...
        'there; one panel selected: the align buttons on, Space evenly''s off']);

    % raster_1 and psth_1 selected; left edges by the boxes, to the selection: one undo step, laid out in place
    app.onArrangeClicked("psth_1", struct('SelectionType', "extend"));
    pushB = @(nm) B.buttons.(nm).ButtonPushedFcn(B.buttons.(nm), []);
    pickValue(B.by, "box");
    pickValue(B.to, "selection");
    nUndo = numel(app.FigureHistory.Undo);
    lines0 = findall(figAxes(), 'Type', 'line');
    busy0 = app.FigurePreviewBusyCount;
    t0 = tic;
    pushB("left");
    tLeft = toc(t0);
    lines1 = findall(figAxes(), 'Type', 'line');
    selIds = sort([app.Config.Figures(k5).panels(app.SelectedPanel).id, app.FigurePanelExtra]);
    check(isequal(selIds, ["psth_1" "raster_1"]) && B.buttons.spaceX.Enable == "on" ...
        && rectIs(rectOf("psth_1"), [0.1 0.05 0.3 0.4]) && rectIs(rectOf("raster_1"), [0.1 0.55 0.4 0.4]) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1 && app.FigureHistory.undoLabel() == "Align panels" ...
        && rectIs(arrangeBox(app, "psth_1").Position, [0.1 0.05 0.3 0.4]) && app.FigurePreviewBusyCount == busy0 ...
        && all(ismember(lines1, lines0)) && numel(lines1) == numel(lines0) && contains(app.StatusBar.Text, "Left edges lined up") ...
        && contains(app.StatusBar.Text, "raster_1, psth_1") ...
        && tLeft < 2, ...
        sprintf(['Shift+click psth_1: Space evenly on; Left by the panel boxes: psth_1''s rect and box at raster_1''s left ' ...
        'edge, one undo step "Align panels", laid out in place (nothing drawn) in %.2f s ("%s")'], tLeft, app.StatusBar.Text));
    app.onUndoRedo("undo");
    check(rectIs(rectOf("psth_1"), [0.25 0.05 0.3 0.4]), 'Undo: psth_1 back');

    % by the axes: the plot areas' left edges meet, whatever the labels' widths; by the labels: the labels' left edges
    pickValue(B.by, "axes");
    pushB("left");
    axR = findPanelAxes(P, "raster_1");
    axP = findPanelAxes(P, "psth_1");
    dAxes = abs(axR.Position(1) - axP.Position(1));
    msgAxes = app.StatusBar.Text;
    app.onUndoRedo("undo");
    pickValue(B.by, "labels");
    pushB("left");
    L = getappdata(P, 'FigureLayoutResult');
    labLeft = @(id) L.panels(L.ids == id).box(1) - L.cells(L.ids == id).inset(1);
    dLab = abs(labLeft("raster_1") - labLeft("psth_1"));
    axR = findPanelAxes(P, "raster_1");
    axP = findPanelAxes(P, "psth_1");
    dInk = abs((axR.Position(1) - axR.TightInset(1)) - (axP.Position(1) - axP.TightInset(1)));
    check(dAxes < 1 && contains(msgAxes, "axes") && dLab < 1 && dInk < 2 && contains(app.StatusBar.Text, "axes and labels"), ...
        sprintf(['Left by the axes: the two plot areas'' left edges %.2f px apart; by the axes and labels: the labels'' ' ...
        'left edges %.2f px apart as laid out (%.2f px by the axes'' TightInset)'], dAxes, dLab, dInk));
    app.onUndoRedo("undo");

    % one panel selected: to the page (said so); its labels at the page's edge, the padding from it
    app.onArrangeClicked("", struct('SelectionType', "normal"));   % the page: the primary alone
    app.onPanelSelected(1);   % raster_1
    pickValue(B.to, "first");
    pushB("left");
    L = getappdata(P, 'FigureLayoutResult');
    pad = app.Config.Figures(k5).layout.padding * 96 / 2.54 * L.scale;
    gapEdge = L.panels(L.ids == "raster_1").box(1) - L.cells(L.ids == "raster_1").inset(1) - L.area(1);
    check(isempty(app.FigurePanelExtra) && contains(app.StatusBar.Text, "one panel: to the page") && abs(gapEdge - pad) < 1, ...
        sprintf('one panel: lined up with the page: raster_1''s labels %.1f px from its edge (the padding, %.1f px; "%s")', ...
        gapEdge, pad, app.StatusBar.Text));
    app.onUndoRedo("undo");

    % Space evenly: three panels in a row (psth_2 added), even gaps by the labels; a Gap of 0.5 cm by the boxes
    app.onNewPanel(Type="psth", Where="rect", Rect=[0.62 0.55 0.33 0.4]);   % psth_2
    cfgS = app.gatherConfig();
    pS = cfgS.Figures(k5).panels;
    pS(1).rect = [0 0.55 0.25 0.4]; pS(2).rect = [0.3 0.55 0.2 0.4]; pS(3).rect = [0.7 0.55 0.28 0.4];
    cfgS.Figures(k5).panels = pS;
    app.applyConfig(cfgS);
    if app.FigurePreviewState ~= "drawn"; app.refreshFigurePreview(Force=true); end
    app.onPanelSelected(1);
    app.onArrangeClicked("psth_1", struct('SelectionType', "extend"));
    app.onArrangeClicked("psth_2", struct('SelectionType', "extend"));
    pickValue(B.to, "selection");
    nUndo = numel(app.FigureHistory.Undo);
    pushB("spaceX");
    L = getappdata(P, 'FigureLayoutResult');
    ext = @(id) [L.panels(L.ids == id).box(1) - L.cells(L.ids == id).inset(1), sum(L.panels(L.ids == id).box([1 3])) + L.cells(L.ids == id).inset(3)];
    e1 = ext("raster_1"); e2 = ext("psth_1"); e3 = ext("psth_2");
    gaps = [e2(1) - e1(2), e3(1) - e2(2)];
    evenOk = abs(diff(gaps)) < 1 && rectIs(rectOf("raster_1"), [0 0.55 0.25 0.4]) && ~rectIs(rectOf("psth_1"), [0.3 0.55 0.2 0.4]) ...
        && numel(app.FigureHistory.Undo) == nUndo + 1 && app.FigureHistory.undoLabel() == "Space panels" && contains(app.StatusBar.Text, "apart");
    msgEven = app.StatusBar.Text;
    app.onUndoRedo("undo");
    pickValue(B.by, "box");
    B.gap.Value = 0.5;
    B.gap.ValueChangedFcn(B.gap, []);
    pushB("spaceX");
    g5 = 0.5 / pageCmB(1);
    gapOk = rectIs(rectOf("raster_1"), [0 0.55 0.25 0.4]) && rectIs(rectOf("psth_1"), [0.25 + g5, 0.55, 0.2, 0.4]) ...
        && rectIs(rectOf("psth_2"), [0.45 + 2 * g5, 0.55, 0.28, 0.4]) && contains(app.StatusBar.Text, "0.5 cm apart");
    check(evenOk && gapOk, sprintf(['Space evenly across by the labels: the outermost stay, the two gaps between the ' ...
        'labels %.1f and %.1f px, psth_1 moved ("%s"); with a Gap of 0.5 cm by the boxes: from raster_1, 0.5 cm between the boxes ("%s")'], ...
        gaps(1), gaps(2), msgEven, app.StatusBar.Text));

    % the choices are preferences; the Gap follows the units picked; Arrange off brings the templates back
    savedBy = string(AppPrefs.getpref(g, 'FigureAlignBy'));
    savedGap = AppPrefs.getpref(g, 'FigureAlignGap');
    unitsTo("in");
    inGap = B.gap.Value;
    inUnits = string(B.gapUnits.Text);
    unitsTo("cm");
    B.gap.Value = [];
    B.gap.ValueChangedFcn(B.gap, []);
    arrangeToggle(app, false);
    check(savedBy == "box" && isstruct(savedGap) && savedGap.value == 0.5 && string(savedGap.units) == "cm" ...
        && abs(inGap - 0.197) < 1e-9 && inUnits == "in" && isempty(app.FigureAlignGap) ...
        && isempty(AppPrefs.getpref(g, 'FigureAlignGap')) && ~B.grid.Visible && logical(T.Visible) ...
        && isequal(app.FigurePreviewHost.Position, host0), ...
        sprintf(['the bar''s choices saved as preferences (FigureAlignBy, FigureAlignGap 0.5 cm); in inches the Gap reads ' ...
        '%g %s; blank: even gaps again; Arrange off: the templates back, the preview the same size'], inGap, inUnits));

    noFigures();
    app.FigureAlignBy = align5hb{1};
    app.FigureAlignTo = align5hb{2};
    app.FigureAlignGap = align5hb{3};
    app.savePreferences();
    unitsTo(units5hb);
    app.Tabs.SelectedTab = app.TabData;
    clear restore5hb
end

if S.sec("5i", "favorites: stars on datasets, units and channels; the Favorites lists")
    savedConfig();
    noFigures();
    autoAlways(app);   % as in 5d-5f
    restoreAutoLimit5i = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    app.selectDataset(kF1);
    favDD = app.FigureFavorites.DropDown;
    check(numel(app.Favorites) == 2 && isa(app.Favorites, 'DatasetFavorites') && ~any([app.Favorites.Dataset]) ...
        && ~any(app.DatasetsTable.Data.Star) && app.FiguresDatasetStar.Enable == "on" && ~app.FiguresDatasetStar.Value ...
        && string(app.FiguresDatasetStar.Text) == "☆" && startsWith(string(favDD.Items{1}), "(no favorites") ...
        && isequal(string(app.AlignFavorites.DropDown.Items), string(favDD.Items)), ...
        'no star yet: the Data tab''s ★ column clear, the star toggles on and empty, the Favorites lists say so');
    app.onStarToggled("dataset", true);
    fav1 = app.Favorites(kF1);
    J1 = jsondecode(fileread(fav1.File));
    check(fav1.Dataset && isfile(fav1.File) && fav1.File == fullfile(app.Runner.datasetFolder(kF1), F.names(1) + "_favorites.json") ...
        && J1.schema == "ephys-favorites/1" && J1.starred && app.FiguresDatasetStar.Value && app.AlignDatasetStar.Value ...
        && string(app.FiguresDatasetStar.Text) == "★" && startsWith(string(app.FiguresDatasetDropDown.Items{kF1}), "★ " + F.names(1)) ...
        && ~startsWith(string(app.FiguresDatasetDropDown.Items{kF2}), "★") && app.DatasetsTable.Data.Star(app.DatasetsTable.Data.Idx == kF1) ...
        && numel(favDD.Items) == 2 && string(favDD.Items{2}) == F.names(1) && favDD.Value == 0 && contains(app.StatusBar.Text, "Starred " + F.names(1)), ...
        sprintf('the star beside Dataset stars the active dataset at once: <Name>_favorites.json in its output folder, ★ in the drop-downs, the table and Favorites ("%s")', ...
        app.StatusBar.Text));
    ticked0 = app.Ticked;
    TD = app.DatasetsTable.Data;
    TD.Star(TD.Idx == kF2) = true;
    app.DatasetsTable.Data = TD;
    app.onDatasetsTableEdited([]);
    check(app.Favorites(kF2).Dataset && isfile(app.Favorites(kF2).File) && isequal(app.Ticked, ticked0) && numel(favDD.Items) == 3, ...
        'ticking ★ in the Data tab''s table stars that dataset (the Run ticks stay)');
    app.onScan();
    check(numel(app.Favorites) == 2 && all([app.Favorites.Dataset]) && all(app.DatasetsTable.Data.Star) && numel(favDD.Items) == 3, ...
        'a new scan reads the stars back from the datasets'' files');
    app.selectTab(app.TabFigures);
    app.selectDataset(kF1);
    app.onAddFigure("rasterPsth");
    TU = app.FigureObservations;
    oDD = app.FigureObservationDropDown;
    oDD.Value = 2;
    app.onFigureObservationChanged();
    u2 = TU.unitId(2);
    idF = char(app.Config.Figures(1).id);
    app.onStarToggled("observation", true);
    J1 = jsondecode(fileread(app.Favorites(kF1).File));
    oItems = string(oDD.Items);
    check(app.Favorites(kF1).isStarred("unit", u2) && app.FigureObservationStar.Value && startsWith(oItems(2), "★ " + TU.label(2)) ...
        && ~startsWith(oItems(1), "★") && oDD.Value == 2 && string(app.FigureObservation(idF)) == TU.label(2) ...
        && isscalar(J1.units) && J1.units.ids == u2 && string(J1.units.sort) ~= "" && J1.units.spikeTimesBytes > 0, ...
        sprintf('the star beside the observation stars the unit previewed, with its sort ("%s", %d bytes of spike times); the picker marks it and keeps the pick', ...
        string(J1.units.sort), J1.units.spikeTimesBytes));
    app.onFigureObservationStep(-1);
    offOther = ~app.FigureObservationStar.Value && app.FigureObservationStar.Enable == "on";
    app.onFigureObservationStep(1);
    check(offOther && app.FigureObservationStar.Value && contains(figTitle(), TU.label(2)), ...
        '< and > step through the marked list, the star toggle following each unit');
    E = app.FavoriteEntries;
    iu = find(E.level == "unit");
    mu = TU.meta{2};   % the unit's class, channel and depth: read when its dataset was opened (DatasetUnits)
    richU = F.names(1) + " · unit " + u2 + " · " + mu.class(1) + " · ch " + mu.channel(1);
    if isfinite(mu.y(1)); richU = richU + " · " + compose("%g µm", round(mu.y(1))); end
    check(height(E) == 3 && isequal(E.level(E.dataset == kF1), ["dataset"; "unit"]) && isequal(E.level(E.dataset == kF2), "dataset") ...
        && issorted(E.dataset) && isscalar(iu) && E.label(iu) == richU ...
        && numel(favDD.Items) == 4 && contains(string(favDD.Items{1}), "3 favorites"), ...
        sprintf('Favorites lists each starred dataset with its units, in dataset order, a unit of an opened dataset with its class, channel and depth ("%s")', E.label(iu)));
    app.DatasetUnits = [];   % as before its dataset was opened: the short label, nothing read for it
    app.refreshFavorites();
    shortU = app.FavoriteEntries.label(iu);
    app.selectDataset(kF1);   % opening it fills the label in
    check(shortU == F.names(1) + " · unit " + u2 && app.FavoriteEntries.label(iu) == richU, ...
        sprintf('a dataset not opened keeps the short label ("%s"); opening it fills the list in', shortU));
    app.onFavoritesFilter("FigureFavorites", "UNIT " + u2);
    fItems = string(favDD.Items);
    check(numel(fItems) == 2 && fItems(2) == E.label(iu) && contains(fItems(1), "1 of 3") && isequal(favDD.ItemsData, [0 iu]), ...
        'typing in the filter narrows the Favorites list (every word, any case)');
    app.onFavoritesFilter("FigureFavorites", "no such thing");
    check(numel(favDD.Items) == 1 && contains(string(favDD.Items{1}), "0 of 3"), 'a filter nothing matches leaves only the count');
    app.onFavoritesFilter("FigureFavorites", "");
    app.selectDataset(kF2);
    app.onScan();
    check(app.ActiveIdx == kF1 && oDD.Value == 2 && string(app.FigureObservation(idF)) == TU.label(2) && contains(figTitle(), TU.label(2)), ...
        'a scan (a config opened) starts on the first starred unit: its dataset active, the unit previewed, not the first dataset');
    app.selectDataset(kF2);
    favDD.Value = iu;
    app.onFavoritePicked("FigureFavorites");
    check(app.ActiveIdx == kF1 && oDD.Value == 2 && app.FigurePreviewState == "drawn" && contains(figTitle(), TU.label(2)) ...
        && favDD.Value == 0 && app.FigureObservationStar.Value, ...
        'picking the starred unit in Favorites makes its dataset active and previews that unit');
    app.selectTab(app.TabAlign);
    aDD = app.AlignFavorites.DropDown;
    aDD.Value = find(app.FavoriteEntries.dataset == kF2, 1);
    app.onFavoritePicked("AlignFavorites");
    check(app.ActiveIdx == kF2 && string(app.AlignDatasetDropDown.Value) == string(kF2) && app.AlignDatasetStar.Value && aDD.Value == 0, ...
        'the Alignment tab''s Favorites: picking a dataset makes it active');
    aDD.Value = find(app.FavoriteEntries.level == "unit", 1);
    app.onFavoritePicked("AlignFavorites");
    check(app.ActiveIdx == kF1 && oDD.Value == 2 && app.FigurePreviewState ~= "computing" && string(app.FigureObservation(idF)) == TU.label(2), ...
        'picked from the Alignment tab, a starred unit becomes the Figures tab''s pick on its dataset');
    app.selectTab(app.TabFigures);
    FE.observe.Value = "LFP";
    app.onConfigChanged("figure");
    TLf = app.FigureObservations;
    oDD.Value = 1;
    app.onFigureObservationChanged();
    app.onStarToggled("observation", true);
    ch1 = TLf.channel(1);
    richC = F.names(1) + " · channel " + ch1;
    if isfinite(TLf.depth(1)); richC = richC + " · " + compose("%g µm", round(TLf.depth(1))); end
    check(app.Favorites(kF1).isStarred("channel", ch1) && startsWith(string(oDD.Items{1}), "★ ") && app.FigureObservationStar.Value ...
        && any(app.FavoriteEntries.label == richC), ...
        sprintf('a figure of LFP channels: the star stars the channel (channel %d), marked in the picker and listed', ch1));
    srcF = app.Runner.source(kF1);
    if srcF.hasDetected
        FE.observe.Value = "detected";
        app.onConfigChanged("figure");
        TDf = app.FigureObservations;
        oDD.Value = 1;
        app.onFigureObservationChanged();
        app.onStarToggled("observation", true);
        chD = TDf.channel(1);
        marked = startsWith(string(oDD.Items), "★");
        check(app.Favorites(kF1).isStarred("channel", chD) && marked(1) && isequal(marked(:), ismember(TDf.channel, app.Favorites(kF1).Channels)), ...
            sprintf('a detection channel is starred as its channel (channel %d); every detection channel whose channel is starred is marked', chD));
    end
    FE.observe.Value = "dataset";
    app.onConfigChanged("figure");
    check(app.FigureObservationStar.Value && startsWith(string(oDD.Items{1}), "★ "), ...
        'a figure of the dataset: the observation''s star is the dataset''s');
    app.onStarToggled("observation", false);
    check(~app.Favorites(kF1).Dataset && ~app.FiguresDatasetStar.Value && app.Favorites(kF1).isStarred("unit", u2), ...
        'unstarring the dataset from there leaves its unit and channel stars');
    FE.obsStarred.Value = true;   % Starred only: the dataset is not starred now
    app.onConfigChanged("figure");
    check(app.Config.Figures(1).observe.starred && shown(FE.obsStarred) && isempty(app.FigureObservations) ...
        && contains(string(FE.obsCount.Text), "not starred"), ...
        sprintf('Starred only on a figure of an unstarred dataset: no observation, the count line says why ("%s")', FE.obsCount.Text));
    FE.observe.Value = "units";
    app.onConfigChanged("figure");
    TS = app.FigureObservations;
    check(istable(TS) && height(TS) == 1 && TS.unitId == u2 && TS.starred && contains(string(FE.obsCount.Text), "starred only") ...
        && startsWith(string(oDD.Items{1}), "★ "), ...
        sprintf('Starred only: the picker lists just the starred unit ("%s")', FE.obsCount.Text));
    u1 = TU.unitId(1);
    app.Favorites(kF1).star("unit", u1);
    app.refreshFavorites();   % as a toggle does: the list is made again
    n2 = height(app.FigureObservations);
    app.Favorites(kF1).star("unit", u1, false);
    app.refreshFavorites();
    check(n2 == 2 && height(app.FigureObservations) == 1 && app.FigureObservations.unitId == u2, ...
        'with Starred only a star added or taken away lists the units again');
    if ismember(kF1, app.tickedDatasetIndices())
        FE.obsStarred.Value = false;
        FE.pages.Value = "sessions";   % across sessions: the site of the starred unit is marked
        app.onConfigChanged("figure");
        TM = app.FigureObservations;
        jM = find(TM.channel == TU.channel(2), 1);
        mItems = string(oDD.Items);
        check(~isempty(jM) && TM.starred(jM) && startsWith(mItems(jM), "★ ") && nnz(startsWith(mItems, "★ ")) == nnz(TM.starred), ...
            'a figure across sessions marks the match starred on any of its sessions (the site of the starred unit)');
        FE.obsStarred.Value = true;
        app.onConfigChanged("figure");
        TM2 = app.FigureObservations;
        check(height(TM2) == nnz(TM.starred) && all(TM2.starred) && contains(string(FE.obsCount.Text), "starred on any session"), ...
            sprintf('Starred only across sessions keeps the matches starred on any session ("%s")', FE.obsCount.Text));
        FE.pages.Value = "each";
    end
    FE.obsStarred.Value = false;
    app.onConfigChanged("figure");
    app.selectDataset(kF2);
    app.onStarToggled("dataset", false);
    fav2 = app.Favorites(kF2);
    check(~fav2.Dataset && ~isfile(fav2.File), 'unstarring the last star removes the file');
    if ispc
        me = string(getenv('USERNAME'));
        folder2 = fav2.Folder;
        [stDeny, outDeny] = system(sprintf('icacls "%s" /deny "%s":(W)', folder2, me));
        undeny = onCleanup(@() system(sprintf('icacls "%s" /remove:d "%s"', folder2, me)));
        if stDeny == 0
            app.onStarToggled("dataset", true);
            check(~fav2.Dataset && ~isfile(fav2.File) && ~app.FiguresDatasetStar.Value && ~app.DatasetsTable.Data.Star(app.DatasetsTable.Data.Idx == kF2) ...
                && contains(app.StatusBar.Text, "not starred") && contains(app.StatusBar.Text, "read-only") && isvalid(app.Fig), ...
                sprintf('an output folder that cannot be written (read-only): no star, the toggle back off, the status bar says why ("%s")', app.StatusBar.Text));
        else
            fprintf('  (skipped the read-only folder: icacls could not deny writing: %s)\n', strtrim(outDeny));
        end
        clear undeny
    end
    noFigures();
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restoreAutoLimit5i
end

if S.sec("5j", "notes: the notepad on datasets, units and channels; the ✎ marks; Search notes")
    savedConfig();
    noFigures();
    autoAlways(app);   % as in 5i
    restoreAutoLimit5j = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 1;   % the automatic preview, as 5d leaves it
    yellow = [1 0.88 0.45];
    app.selectTab(app.TabFigures);
    app.selectDataset(kF1);
    check(numel(app.Notes) == 2 && isa(app.Notes, 'DatasetNotes') && ~any(arrayfun(@(d) d.hasNote("dataset"), app.Notes)) ...
        && all(app.DatasetsTable.Data.Note == "") && app.FiguresDatasetNote.Enable == "on" && app.AlignDatasetNote.Enable == "on" ...
        && string(app.FiguresDatasetNote.Text) == "✎" && ~isequal(app.FiguresDatasetNote.BackgroundColor, yellow) && isempty(app.NotePadWindow), ...
        'no note yet: the Data tab''s ✎ column empty, the note buttons on and plain, no notepad');
    app.onNoteButton("dataset");
    pad = app.NotePadWindow;
    check(isa(pad, 'NotePad') && isvalid(pad) && pad.Item.level == "dataset" && pad.Item.notes == app.Notes(kF1) ...
        && app.NotePadFollows == "dataset" && pad.TitleLabel.Text == F.names(1) && pad.Text == "", ...
        'the note button beside Dataset opens the notepad on the active dataset');
    pad.setText(["good day"; "check channel 3"]);
    pad.save();
    notes1 = app.Notes(kF1);
    J1 = jsondecode(fileread(notes1.File));
    TD = app.DatasetsTable.Data;
    check(notes1.note("dataset") == "good day" + newline + "check channel 3" ...
        && notes1.File == fullfile(app.Runner.datasetFolder(kF1), F.names(1) + "_notes.json") && J1.schema == "ephys-notes/1" ...
        && isequal(app.FiguresDatasetNote.BackgroundColor, yellow) && isequal(app.AlignDatasetNote.BackgroundColor, yellow) ...
        && any(contains(string(app.FiguresDatasetNote.Tooltip), "Note: good day")) && TD.Note(TD.Idx == kF1) == "✎" ...
        && TD.Note(TD.Idx == kF2) == "" && startsWith(string(app.FiguresDatasetDropDown.Items{kF1}), "✎ " + F.names(1)), ...
        'Save writes <Name>_notes.json in its output folder; the note buttons turn yellow with its first line, ✎ in the Data tab and the Dataset drop-downs');
    app.selectDataset(kF2);
    check(pad.Item.notes == app.Notes(kF2) && pad.Text == "" && app.NotePadFollows == "dataset" ...
        && ~isequal(app.FiguresDatasetNote.BackgroundColor, yellow), ...
        'another active dataset: the notepad follows it (no note there), the buttons plain again');
    pad.setText("second dataset");
    app.selectDataset(kF1);
    check(app.Notes(kF2).note("dataset") == "second dataset" && pad.Item.notes == notes1 && pad.Text == "good day" + newline + "check channel 3", ...
        'moving on writes the note typed, then shows the next dataset''s');
    app.onAddFigure("rasterPsth");
    idF = char(app.Config.Figures(1).id);
    TU = app.FigureObservations;
    oDD = app.FigureObservationDropDown;
    oDD.Value = 2;
    app.onFigureObservationChanged();
    u1 = TU.unitId(1);
    u2 = TU.unitId(2);
    app.onNoteButton("observation");
    check(pad.Item.level == "unit" && pad.Item.id == u2 && app.NotePadFollows == "observation" && contains(pad.TitleLabel.Text, "unit " + u2), ...
        'the note button beside Observation moves the notepad to the unit previewed');
    pad.setText("bursty");
    pad.save();
    J1 = jsondecode(fileread(notes1.File));
    oItems = string(oDD.Items);
    check(notes1.note("unit", u2) == "bursty" && isscalar(J1.units) && J1.units.notes.id == u2 && J1.units.spikeTimesBytes > 0 ...
        && contains(oItems(2), "✎ " + TU.label(2)) && ~contains(oItems(1), "✎") && oDD.Value == 2 ...
        && isequal(app.FigureObservationNote.BackgroundColor, yellow), ...
        'the unit''s note is written with its sort; ✎ marks it in the observation list, the pick kept; its button is yellow');
    app.onFigureObservationStep(-1);
    check(pad.Item.id == u1 && pad.Text == "" && ~isequal(app.FigureObservationNote.BackgroundColor, yellow), ...
        '< moves the notepad to the previous unit');
    pad.setText("quiet");
    app.onFigureObservationStep(1);
    check(notes1.note("unit", u1) == "quiet" && pad.Item.id == u2 && pad.Text == "bursty", ...
        '> writes the note typed and moves the notepad back to the next unit, its note in the box');
    had = app.Favorites(kF1).isStarred("unit", u2);
    app.Favorites(kF1).star("unit", u2);
    app.refreshFavorites();
    FE.obsStarred.Value = true;   % Starred only: the other dataset (no star) lists no unit
    app.onConfigChanged("figure");
    app.selectDataset(kF2);
    check(isempty(app.FigureObservations) && pad.Item.notes == notes1 && pad.Item.level == "unit" && pad.Item.id == u2, ...
        'a dataset whose figure lists no unit: the notepad stays on the note it showed, not on that unit number of the new dataset');
    app.selectDataset(kF1);
    FE.obsStarred.Value = false;
    app.onConfigChanged("figure");
    app.Favorites(kF1).star("unit", u2, had);
    app.refreshFavorites();
    FE.observe.Value = "LFP";
    app.onConfigChanged("figure");
    TLn = app.FigureObservations;
    oDD.Value = 1;
    app.onFigureObservationChanged();
    chN = TLn.channel(1);
    check(pad.Item.level == "channel" && pad.Item.id == chN, sprintf('a figure of LFP channels: the notepad follows the channel (%d)', chN));
    pad.setText("noisy");
    pad.save();
    check(notes1.note("channel", chN) == "noisy" && contains(string(oDD.Items{1}), "✎ "), 'the channel''s note, marked in the picker');
    FE.observe.Value = "units";
    app.onConfigChanged("figure");
    app.onSearchNotes();
    NS = app.NoteSearchWindow;
    check(isa(NS, 'NoteSearch') && isvalid(NS) && height(NS.Entries) == 5 && numel(NS.Matches) == 5 ...
        && nnz(NS.Entries.dataset == kF1) == 4 && nnz(NS.Entries.dataset == kF2) == 1, ...
        'Search notes (the toolbar) lists every note of the scanned datasets');
    NS.search("BURSTY");
    NS.pick(1);
    app.selectDataset(kF2);
    NS.goTo();
    check(isscalar(NS.Matches) && app.ActiveIdx == kF1 && oDD.Value == 2 && string(app.FigureObservation(idF)) == TU.label(2) ...
        && startsWith(app.StatusBar.Text, "Note: "), ...
        sprintf('Go to on a unit''s note makes its dataset active and picks the unit in the Figures tab ("%s")', app.StatusBar.Text));
    NS.search(F.names(2));
    NS.pick(1);
    NS.goTo();
    check(isscalar(NS.Matches) && NS.Table.Data.Item(1) == "dataset" && app.ActiveIdx == kF2, 'Go to on a dataset''s note makes it the active dataset');
    NS.search("quiet");
    NS.pick(1);
    NS.edit();
    check(pad.Item.level == "unit" && pad.Item.id == u1 && pad.Item.notes == notes1 && app.NotePadFollows == "" && pad.Text == "quiet", ...
        'Edit note opens that note in the notepad, which then stays on it');
    app.selectDataset(kF1);
    check(pad.Item.id == u1 && pad.Item.level == "unit", 'opened from the search, the notepad does not follow the active dataset');
    pad.setText("quiet, then bursts");
    pad.save();
    NS.search("bursts");
    check(isscalar(NS.Matches) && NS.Table.Data.Item(1) == "unit " + u1, 'a note written shows in the open search window at once');
    app.selectTab(app.TabData);
    TD = app.DatasetsTable.Data;
    app.onDatasetNoteClicked(struct('InteractionInformation', struct('Row', find(TD.Idx == kF2), ...
        'Column', find(TD.Properties.VariableNames == "Note"))));
    check(app.ActiveIdx == kF2 && pad.Item.notes == app.Notes(kF2) && pad.Item.level == "dataset" && pad.Text == "second dataset" ...
        && app.NotePadFollows == "dataset", 'a click in the Data tab''s ✎ column makes the dataset active and opens its note');
    pad.setText("");
    pad.save();
    TD = app.DatasetsTable.Data;
    check(~app.Notes(kF2).hasNote("dataset") && ~isfile(app.Notes(kF2).File) && TD.Note(TD.Idx == kF2) == "", ...
        'an emptied note is no note: its file gone (its only note), the ✎ cleared');
    app.onScan();
    TD = app.DatasetsTable.Data;
    check(app.Notes(kF1).note("unit", u2) == "bursty" && app.Notes(kF1).note("channel", chN) == "noisy" && TD.Note(TD.Idx == kF1) == "✎" ...
        && height(NS.Entries) == 4 && isvalid(pad), 'a new scan reads the notes back; the search window lists them again');
    pad.close();
    NS.close();
    check(~isvalid(pad) && ~isvalid(NS), 'the notepad and the search window close');
    noFigures();
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restoreAutoLimit5j
end

if S.sec("5k", "Edit menu: undo and redo of the figure editor")
    savedConfig();
    noFigures();
    app.onSaveConfig();   % the saved figures: none, which undoing every edit below comes back to
    app.FigureAutoSlider.Value = 0;   % no preview drawn: undo is about the config and the editor
    restoreAuto5k = onCleanup(@() set(app.FigureAutoSlider, 'Value', 1));
    menus = flip(findobj(app.Fig.Children, 'flat', 'Type', 'uimenu'));
    app.selectTab(app.TabData);
    H = app.FigureHistory;
    check(isequal(string({menus.Text}), ["File" "Edit" "Design" "Help"]) && string(app.UndoMenu.Text) == strtrim("Undo " + H.undoLabel()) ...
        && string(app.UndoMenu.Accelerator) == "Z" && string(app.RedoMenu.Accelerator) == "Y" && app.UndoMenu.Enable == "off", ...
        sprintf('an Edit menu between File and Design: Undo (Ctrl+Z) names the last edit ("%s"), grayed off the Figures tab', app.UndoMenu.Text));
    app.selectTab(app.TabFigures);
    check(app.UndoMenu.Enable == matlab.lang.OnOffSwitchState(~isempty(H.Undo)) && app.RedoMenu.Enable == "off" && string(app.RedoMenu.Text) == "Redo", ...
        sprintf('on the Figures tab Undo is on (%d steps of the sections above); Redo is grayed with nothing undone', numel(H.Undo)));
    app.FigureHistory = FigureEditHistory();
    app.onTabChanged();
    check(string(app.UndoMenu.Text) == "Undo" && app.UndoMenu.Enable == "off", 'an empty history: Undo grayed, no edit named');
    clean = @() ~startsWith(string(app.Fig.Name), "*");
    check(clean(), 'the config starts saved');
    app.onAddFigure("rasterPsth");
    check(string(app.UndoMenu.Text) == "Undo Add figure" && ~clean(), 'Add (a template): Undo Add figure; the title shows unsaved changes');
    FE.title.Value = 'Undo me';
    FE.title.ValueChangedFcn(FE.title, []);
    FE.title.Value = 'Undo me twice';
    FE.title.ValueChangedFcn(FE.title, []);
    H = app.FigureHistory;
    check(numel(H.Undo) == 2 && string(app.UndoMenu.Text) == "Undo Title" && H.Undo(end).After(1).title == "Undo me twice" ...
        && H.Undo(end).Before(1).title == "", ...
        'two edits of the Title field within a second are one step, named after its row: Undo Title');
    desc0 = app.ConfigDescField.Value;
    app.ConfigDescField.Value = 'kept by undo';
    app.ConfigDescField.ValueChangedFcn(app.ConfigDescField, []);
    check(numel(app.FigureHistory.Undo) == 2, 'an edit outside the figures (the description) is no step');
    np0 = numel(app.Config.Figures(1).panels);
    app.onPanelSelected(np0);
    app.onRemovePanel();
    check(numel(app.Config.Figures(1).panels) == np0 - 1 && string(app.UndoMenu.Text) == "Undo Remove panel", ...
        'Remove panel: Undo Remove panel');
    app.onUndoRedo("undo");
    check(numel(app.Config.Figures(1).panels) == np0 && app.SelectedPanel == np0 && string(app.RedoMenu.Text) == "Redo Remove panel" ...
        && app.RedoMenu.Enable == "on" && string(app.UndoMenu.Text) == "Undo Title" && contains(app.StatusBar.Text, "Undid ""Remove panel""") ...
        && string(app.FigureEditor.title.Value) == "Undo me twice", ...
        'Undo: the panel is back and selected, Redo Remove panel offered, Undo names the step before; the editor shows the figure');
    app.onKeyPress(pressed('z', {'shift' 'control'}));
    check(numel(app.Config.Figures(1).panels) == np0 - 1 && string(app.UndoMenu.Text) == "Undo Remove panel" && app.RedoMenu.Enable == "off", ...
        'Ctrl+Shift+Z redoes it');
    app.onUndoRedo("undo");
    app.onUndoRedo("undo");
    check(app.Config.Figures(1).title == "" && string(app.FigureEditor.title.Value) == "" && string(app.UndoMenu.Text) == "Undo Add figure" ...
        && string(app.RedoMenu.Text) == "Redo Title" && string(app.ConfigDescField.Value) == "kept by undo" ...
        && app.Config.Description == "kept by undo", ...
        'Undo Title: the field and the config go back; the description edited since stays as it is');
    app.setFiguresEnabled(1, "off");
    check(~app.Config.Figures(1).enabled && string(app.UndoMenu.Text) == "Undo Disable figure" && isempty(app.FigureHistory.Redo) ...
        && app.RedoMenu.Enable == "off", 'a new edit (a figure disabled in the tree) drops what was undone: Redo grayed');
    app.onUndoRedo("undo");
    app.onUndoRedo("undo");
    check(isempty(app.Config.Figures) && app.SelectedFigure == 0 && app.UndoMenu.Enable == "off" && string(app.RedoMenu.Text) == "Redo Add figure", ...
        'Undo Add figure: no figure left, nothing more to undo');
    app.onUndoRedo("undo");
    check(contains(app.StatusBar.Text, "Nothing to undo"), 'Undo with nothing to undo says so');
    app.ConfigDescField.Value = desc0;
    app.ConfigDescField.ValueChangedFcn(app.ConfigDescField, []);
    check(clean(), 'the figures undone back to the saved ones (and the description typed back): the title shows the config saved');
    app.onUndoRedo("redo");
    check(numel(app.Config.Figures) == 1 && app.SelectedFigure == 1 && ~clean(), 'Redo Add figure: the figure is back, selected');
    app.applyConfig(app.Config, MarkSaved=true);   % as opening or making a config does
    check(isempty(app.FigureHistory.Undo) && isempty(app.FigureHistory.Redo) && app.UndoMenu.Enable == "off" && app.RedoMenu.Enable == "off", ...
        'another config (applied as saved): the history is cleared');
    if ismac; modifier = "Cmd+"; else; modifier = "Ctrl+"; end
    check(app.ToolbarUndoTool.Enable == "off" && app.ToolbarRedoTool.Enable == "off" ...
        && app.ToolbarUndoTool.Tooltip == "Undo (" + modifier + "Z)" && app.ToolbarRedoTool.Tooltip == "Redo (" + modifier + "Y)", ...
        'the toolbar''s Undo and Redo are off with the menu items (an empty history); their tooltips name the shortcuts');
    nf0 = numel(app.Config.Figures);
    app.onAddFigure("rasterPsth");
    check(app.ToolbarUndoTool.Enable == "on" && app.ToolbarRedoTool.Enable == "off" ...
        && app.ToolbarUndoTool.Tooltip == "Undo Add figure (" + modifier + "Z)", 'the Undo tool is on and names the step: Undo Add figure (Ctrl+Z)');
    app.selectTab(app.TabData);
    check(app.ToolbarUndoTool.Enable == "off" && app.ToolbarUndoTool.Enable == app.UndoMenu.Enable, 'off the Figures tab the tool is off, as the menu item');
    app.selectTab(app.TabFigures);
    app.ToolbarUndoTool.ClickedCallback(app.ToolbarUndoTool, []);
    check(numel(app.Config.Figures) == nf0 && app.ToolbarUndoTool.Enable == "off" && app.ToolbarRedoTool.Enable == "on" ...
        && app.ToolbarRedoTool.Tooltip == "Redo Add figure (" + modifier + "Y)", 'the Undo tool takes the figure back; the Redo tool is on, naming it');
    app.ToolbarRedoTool.ClickedCallback(app.ToolbarRedoTool, []);
    check(numel(app.Config.Figures) == nf0 + 1 && app.ToolbarRedoTool.Enable == "off" && app.ToolbarRedoTool.Tooltip == "Redo (" + modifier + "Y)", ...
        'the Redo tool does it again');
    nameCheck = @(want, why) check(string(app.UndoMenu.Text) == "Undo " + want, why);
    app.onAddFigureOverlay("line");
    nameCheck("Add overlay", 'an overlay added from the editor: Undo Add overlay (not Undo Edit)');
    app.onRemoveFigureOverlay();
    nameCheck("Remove overlay", 'an overlay removed: Undo Remove overlay');
    app.onPickFigureDatasets(Keys=["a" "b"]);
    nameCheck("Pick datasets", 'datasets picked for a session figure: Undo Pick datasets');
    cfgL = app.Config;
    cfgL.Figures(app.SelectedFigure).panels(1).window = cfgL.Defaults.Window;   % a panel with a window of its own
    app.applyConfig(cfgL);
    app.FigureEditor.alignRelinkAll.ButtonPushedFcn(app.FigureEditor.alignRelinkAll, []);
    nameCheck("Re-link all panels", 'Re-link all panels: Undo Re-link all panels');
    app.FigureEditor.title.Value = 'named by its caller';
    app.onConfigChanged("figure", "Event sequence");   % as the sequence dialog's OK
    nameCheck("Event sequence", 'a caller naming the step (the event-sequence dialog''s OK): Undo Event sequence, not Undo Edit');
    app.onPanelSelected(1);
    app.onPanelOrder(1);
    nameCheck("Reorder panel", 'Bring forward: Undo Reorder panel');
    FE.rectW.Value = FE.rectW.Value - 2;
    FE.rectW.ValueChangedFcn(FE.rectW, []);
    nameCheck("Panel width", 'a panel''s width typed: Undo Panel width (named after its field)');
    FE.rectX.Value = FE.rectX.Value + 1;
    FE.rectX.ValueChangedFcn(FE.rectX, []);
    nameCheck("Panel x", 'its x typed: Undo Panel x');
    app.applyConfig(app.Config, MarkSaved=true);
    Hx = FigureEditHistory();
    Hx.Depth = 3;
    a = struct('v', 0);
    for v = 1:5
        b = struct('v', v);
        Hx = Hx.record(a, b, "step " + v);
        a = b;
    end
    Hy = Hx.record(a, a, "no change");
    Hz = FigureEditHistory().record(struct('v', 0), struct('v', 1), "typed", Key=1);
    Hz = Hz.record(struct('v', 1), struct('v', 0), "typed", Key=1);
    check(numel(Hx.Undo) == 3 && Hx.undoLabel() == "step 5" && Hx.Undo(1).Label == "step 3" && numel(Hy.Undo) == 3 && isempty(Hz.Undo), ...
        'FigureEditHistory: past Depth the oldest steps go; no step without a change; a burst typed back to where it started is none');
    noFigures();
    app.onSaveConfig();
    clear restoreAuto5k
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5l", "a raster's First-spike marks... and a PSTH's Latency box plot... windows: their looks, OK as one named step, Cancel, the preview")
    noFigures();
    groupedBy("Depth");
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 0;   % no redraw per edit: the preview is drawn once, at the end
    restoreAuto5l = onCleanup(@() autoBoxOn(app));
    app.onAddFigure("rasterPsth");
    app.onPanelSelected(1);   % the raster
    check(shown(FE.firstSpike) && shown(FE.firstSpikeDialog) && ~shown(FE.latencyBox) && string(FE.firstSpike.Text) == "off", ...
        'a raster shows its First spike row ("off" beside its button), not the PSTH''s Latency box row');
    FE.firstSpikeDialog.ButtonPushedFcn(FE.firstSpikeDialog, []);
    dF = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    DF = dF.UserData;
    grayed = DF.Marker.Enable == "off" && DF.Color.Enable == "off" && DF.Enabled.Enable == "on";
    modal = string(dF.WindowStyle) == "modal";
    noted = contains(DF.Note.Text, "the first spike in [0 ms to the window's end]") && ~isfield(DF, 'MinMs');
    DF.Enabled.Value = true;
    DF.Enabled.ValueChangedFcn(DF.Enabled, []);
    DF.Marker.Value = "diamond";
    DF.Size.Value = 6;
    DF.Color.Value = "red";
    DF.Filled.Value = true;
    nU5l = numel(app.FigureHistory.Undo);
    DF.Ok.ButtonPushedFcn(DF.Ok, []);
    fsO = app.Config.Figures(1).panels(1).options.firstSpike;
    check(isscalar(dF) && DF.Kind == "firstSpike" && DF.PanelId == "raster_1" && modal && grayed && noted ...
        && ~isvalid(dF) && fsO.enabled && ~isfield(fsO, 'minSec') && fsO.marker == "diamond" ...
        && fsO.size == 6 && fsO.color == "red" && fsO.filled && numel(app.FigureHistory.Undo) == nU5l + 1 ...
        && string(app.UndoMenu.Text) == "Undo First-spike marks" && string(FE.firstSpike.Text) == "on, ◆ red", ...
        sprintf(['First-spike marks...: a modal window on the look, its rows grayed while off, its note naming the ' ...
        'figure''s rule; OK gives the raster the look as one step, "Undo First-spike marks", and the row says "%s"'], ...
        FE.firstSpike.Text));
    app.onUndoRedo("undo");
    undone = ~app.Config.Figures(1).panels(1).options.firstSpike.enabled && string(FE.firstSpike.Text) == "off";
    app.onUndoRedo("redo");
    check(undone && app.Config.Figures(1).panels(1).options.firstSpike.enabled && string(FE.firstSpike.Text) == "on, ◆ red", ...
        'Undo takes the marks off again in one step, Redo puts them back');
    FE.firstSpikeDialog.ButtonPushedFcn(FE.firstSpikeDialog, []);
    dF = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    DF = dF.UserData;
    shownBack = DF.Enabled.Value && string(DF.Marker.Value) == "diamond" && DF.Size.Value == 6;
    DF.Size.Value = 9;
    DF.Cancel.ButtonPushedFcn(DF.Cancel, []);
    check(shownBack && ~isvalid(dF) && app.Config.Figures(1).panels(1).options.firstSpike.size == 6 ...
        && numel(app.FigureHistory.Undo) == nU5l + 1, ...
        'the window opens on the panel''s settings; Cancel changes nothing');
    app.onPanelSelected(2);   % the PSTH
    check(shown(FE.latencyBox) && shown(FE.latencyBoxDialog) && ~shown(FE.firstSpike) && string(FE.latencyBox.Text) == "off", ...
        'a PSTH shows its Latency box row, not the raster''s First spike row');
    FE.latencyBoxDialog.ButtonPushedFcn(FE.latencyBoxDialog, []);
    dB = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    DB = dB.UserData;
    DB.Enabled.Value = true;
    DB.Enabled.ValueChangedFcn(DB.Enabled, []);
    DB.LineStyle.Value = "--";
    DB.LineWidth.Value = 1.5;
    DB.BoxHeight.Value = 0.2;
    DB.FillAlpha.Value = 0.5;
    DB.OutlierMarker.Value = "x";
    DB.Ok.ButtonPushedFcn(DB.Ok, []);
    lbO = app.Config.Figures(1).panels(2).options.latencyBox;
    check(DB.Kind == "latencyBox" && ~isvalid(dB) && lbO.enabled && ~isfield(lbO, 'maxSec') && lbO.lineStyle == "--" ...
        && lbO.lineWidth == 1.5 && abs(lbO.boxHeight - 0.2) < 1e-12 && lbO.fillAlpha == 0.5 && lbO.outlierMarker == "x" ...
        && string(app.UndoMenu.Text) == "Undo Latency box plot" && string(FE.latencyBox.Text) == "on, groups --", ...
        sprintf('Latency box plot...: OK gives the PSTH its box plot as one step, "Undo Latency box plot"; the row says "%s"', ...
        FE.latencyBox.Text));
    app.refreshFigurePreview(Force=true);
    mkP = findall(app.FigurePreviewPanel, 'Tag', 'firstSpike');
    bxP = findall(app.FigurePreviewPanel, 'Tag', 'latencyBox');
    check(app.FigurePreviewState == "drawn" && any(arrayfun(@(h) any(isfinite(h.XData)), mkP)) && ~isempty(bxP), ...
        sprintf('the preview draws the first-spike marks (%d lines) and the latency boxes (%d)', numel(mkP), numel(bxP)));
    % the PSTH's Trial count row and the raster's Sort rows by "latency"
    shownTc = shown(FE.trialCount) && string(FE.trialCount.Value) == "off";
    FE.trialCount.Value = "text";
    app.onConfigChanged("figure", FE.trialCount);
    app.refreshFigurePreview(Force=true);
    txP = findall(app.FigurePreviewPanel, 'Tag', 'trialCount');
    check(shownTc && app.Config.Figures(1).panels(2).options.trialCount == "text" && string(app.UndoMenu.Text) == "Undo Trial count" ...
        && app.FigurePreviewState == "drawn" && numel(txP) == height(app.FigurePreviewResult.groups), ...
        sprintf('Trial count: text gives the PSTH "n = <trials>" per group (%d) as one named step', numel(txP)));
    % the PSTH's Smoothed line row: Draw, and its SD (grayed out until Draw)
    shownSl = shown(FE.smoothLine) && ~FE.smoothLine.Value && FE.smoothLineMs.Value == 25 && string(FE.smoothLineMs.Enable) == "off";
    FE.smoothLine.Value = true;
    app.onConfigChanged("figure", FE.smoothLine);
    FE.smoothLineMs.Value = 40;
    app.onConfigChanged("figure", FE.smoothLineMs);
    app.refreshFigurePreview(Force=true);
    slP = findall(app.FigurePreviewPanel, 'Tag', 'smoothLine');
    slP = slP(arrayfun(@(h) any(isfinite(h.YData)), slP));   % not the legend's entry
    slO = app.Config.Figures(1).panels(2).options.smoothLine;
    check(shownSl && slO.enabled && abs(slO.smoothSec - 0.04) < 1e-12 && string(FE.smoothLineMs.Enable) == "on" ...
        && string(app.UndoMenu.Text) == "Undo Smoothed line" && app.FigurePreviewState == "drawn" ...
        && numel(slP) == height(app.FigurePreviewResult.groups), ...
        sprintf('Smoothed line: Draw and SD (ms) give the PSTH a line per group (%d), "Undo Smoothed line"', numel(slP)));
    lgS = "";   % every legend's entries
    for hL = findall(app.FigurePreviewPanel, 'Type', 'legend')'; lgS = [lgS string(hL.String)]; end %#ok<AGROW>
    inLg = any(startsWith(lgS, "Smoothed"));
    FE.smoothLineLegend.Value = false;
    app.onConfigChanged("figure", FE.smoothLineLegend);
    app.refreshFigurePreview(Force=true);
    lgS = "";
    for hL = findall(app.FigurePreviewPanel, 'Type', 'legend')'; lgS = [lgS string(hL.String)]; end %#ok<AGROW>
    check(shownSl && inLg && ~app.Config.Figures(1).panels(2).options.smoothLine.legend && ~any(startsWith(lgS, "Smoothed")) ...
        && string(FE.smoothLineLegend.Enable) == "on", ...
        'Smoothed line: Legend (on by default) shows its entry; cleared, the line has none');
    app.onPanelSelected(1);   % the raster
    offered = any(string(FE.rasterSort.Items) == "latency");
    FE.rasterSort.Value = "latency";
    app.onConfigChanged("figure", FE.rasterSort);
    app.refreshFigurePreview(Force=true);
    check(offered && ~shown(FE.trialCount) && app.Config.Figures(1).panels(1).options.rasterSort == "latency" ...
        && app.FigurePreviewState == "drawn", ...
        'a raster''s Sort rows by offers "latency" and keeps it; the Trial count row is the PSTH''s alone');
    noFigures();
    clear restoreAuto5l
end

if S.sec("5m", "each figure's own preview container: kept drawings, the tree's marks, the editor's state, the observation lists, the cap, Redraw All and its Cancel, Remove, Undo / Redo")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws every figure shown here, however loaded the machine
    restore5m = onCleanup(@() resetAutoLimit(app));
    lookOf = @(k) app.FigureTreeMarks.look([app.FigureTreeMarks.nodes.NodeData] == k);
    app.onAddFigure("rasterPsth");
    P1 = app.FigurePreviewPanel;
    ax1 = figAxes();
    app.onAddFigure("psth");
    P2 = app.FigurePreviewPanel;
    ax2 = figAxes();
    check(app.FigurePreviewState == "drawn" && P2 ~= P1 && P1.Parent == app.FigurePreviewHost && P2.Parent == app.FigurePreviewHost ...
        && P1.Visible == "off" && P2.Visible == "on" && numel(ax1) == 2 && all(isvalid(ax1)) && isscalar(ax2) ...
        && isequal(sort([app.FigureViews.Id]), sort(["" app.Config.figureIds()])), ...
        'a figure added gets a container of its own in the preview''s cell: the first one''s drawing stays, hidden, in its own');
    t0 = tic;
    app.onFigureSelected(1);
    drawnow;
    tSwitch = toc(t0);
    check(app.FigurePreviewPanel == P1 && P1.Visible == "on" && P2.Visible == "off" && isequal(figAxes(), ax1) && all(isvalid(ax2)) ...
        && app.FigurePreviewState == "drawn" && app.FigurePreviewResult.id == app.Config.Figures(1).id ...
        && contains(string(app.FigurePreviewLabel.Text), app.Config.Figures(1).id), ...
        sprintf('back to the first figure: its own drawing shows again (the same axes, not drawn again), its badge and status line too (%.2f s)', tSwitch));
    st = app.FiguresTree.StyleConfigurations;
    check(isequal(app.FiguresTree.SelectedNodes, figureNode(app.FiguresTree, 1)) && isequal(app.FigureTreeMarks.current, [app.FigureTreeMarks.nodes.NodeData] == 1) ...
        && all(app.FigureTreeMarks.look == "fresh") && height(st) == 1 && st.Style(1).FontWeight == "bold" ...
        && isequal(st.TargetIndex{1}, figureNode(app.FiguresTree, 1)), ...
        'the tree selects the figure shown and marks it bold; both previews are current, so nothing else is marked');
    app.FigureAutoSlider.Value = 0;
    FE.title.Value = 'Kept apart';
    app.onConfigChanged("figure", FE.title);
    check(app.FigurePreviewState == "stale" && lookOf(1) == "stale" && lookOf(2) == "fresh" ...
        && any(arrayfun(@(i) any(app.FiguresTree.StyleConfigurations.TargetIndex{i} == figureNode(app.FiguresTree, 1)) ...
        && app.FiguresTree.StyleConfigurations.Style(i).FontAngle == "italic", 1:height(app.FiguresTree.StyleConfigurations))), ...
        'an edit of the first figure (Auto off) marks its preview out of date in the tree (amber italic), not the other figure''s');
    app.onFigureSelected(2);
    check(app.FigurePreviewPanel == P2 && isequal(figAxes(), ax2) && app.FigurePreviewState == "drawn" && lookOf(1) == "stale" && lookOf(2) == "fresh", ...
        'the other figure is current: shown as kept, with Auto off too; the first stays marked');
    app.onFigureSelected(1);
    check(app.FigurePreviewState == "stale" && isequal(figAxes(), ax1), 'back on the first: still Out of date, its old drawing kept');
    app.refreshFigurePreview(Force=true);
    check(app.FigurePreviewState == "drawn" && lookOf(1) == "fresh" && app.FigurePreviewPanel == P1, 'Preview draws it again in its own container: current');
    FE.title.Value = '';
    app.onConfigChanged("figure", FE.title);
    app.refreshFigurePreview(Force=true);
    a0 = app.ActiveIdx;   % (an earlier section may leave either dataset active)
    app.selectDataset(kF1 + kF2 - a0);
    check(lookOf(1) == "stale" && lookOf(2) == "stale", 'another dataset: every figure''s preview is out of date');
    app.selectDataset(a0);
    check(lookOf(2) == "fresh", 'the dataset back: the hidden figure''s kept drawing is current again');
    app.refreshFigurePreview(Force=true);

    % the editor as each figure left it
    opt = @() app.FigureSections([app.FigureSections.Name] == "analysis").Expanded;
    if ~opt(); app.onFigureSectionToggled("analysis"); end
    app.onPanelSelected(2);
    app.onFigureSectionToggled("analysis");   % figure 1: Analysis collapsed, panel 2
    app.onFigureSelected(2);
    check(app.SelectedPanel == 1, 'the second figure: its own panel (its first), not the first figure''s panel 2');
    if ~opt(); app.onFigureSectionToggled("analysis"); end   % figure 2: Analysis open
    app.onFigureSelected(1);
    check(app.SelectedPanel == 2 && ~opt() && isKey(app.FigureEditorStates, char(app.Config.Figures(2).id)), ...
        'back to the first: its panel 2 and its Analysis collapsed, as it left them');
    ax1 = figAxes();
    s1 = app.FigureEditorStates(char(app.Config.Figures(2).id));
    app.onFigureSelected(2);
    check(app.SelectedPanel == 1 && opt() && isfield(s1, 'Scroll') && (isempty(s1.Scroll) || numel(s1.Scroll) == 2), ...
        'and the second: its Analysis open again (its scroll kept too)');

    % the observation picker as each figure left it (keepFigurePicker): a switch back lists nothing again
    dd = app.FigureObservationDropDown;
    id1 = char(app.Config.Figures(1).id);
    id2 = char(app.Config.Figures(2).id);
    app.onFigureSelected(1);
    if numel(dd.ItemsData) > 1; dd.Value = 2; app.onFigureObservationChanged(); end
    pick1 = dd.Value;
    items1 = dd.Items;
    app.onFigureSelected(2);
    P = app.FigurePickers(id1);
    P.Count = "kept list";   % a mark: the count line says it only when the kept list is taken back
    app.FigurePickers(id1) = P;
    app.onFigureSelected(1);
    check(isKey(app.FigurePickers, id2) && string(FE.obsCount.Text) == "kept list" && isequal(dd.Items, items1) && dd.Value == pick1 ...
        && string(app.FigureObservation(id1)) == app.FigureObservations.label(pick1), ...
        'back to the first figure: its own observation list, as it left it (its pick too), without listing it again');
    app.refreshFavorites();
    P = struct('Count', "");
    if isKey(app.FigurePickers, id1); P = app.FigurePickers(id1); end
    check(~isKey(app.FigurePickers, id2) && P.Count == "kept list", ...
        'a star set or cleared forgets the other figures'' lists (their marks may be old); the one shown is kept with its marks');
    ax1 = figAxes();
    app.onFigureSelected(2);
    nAll = height(app.FigureObservations);
    FE.obsMaxUnits.Value = '1';
    app.onConfigChanged("figure", FE.obsMaxUnits);
    id2 = char(app.Config.Figures(2).id);
    app.onFigureSelected(1);
    app.onFigureSelected(2);
    P = app.FigurePickers(id2);
    check(nAll > 1 && height(app.FigureObservations) == 1 && numel(dd.Items) == 1 && P.UserData.key.observe.units.maxUnits == 1, ...
        'an edit of the figure''s unit filter lists it again, and that list is the one kept for it');
    FE.obsMaxUnits.Value = 'Inf';
    app.onConfigChanged("figure", FE.obsMaxUnits);
    check(height(app.FigureObservations) == nAll, 'the filter back: every unit listed again');

    % Remove frees the container; the cap
    app.onRemoveFigure();
    check(~isvalid(P2) && numel(app.FigureViews) == 2 && app.FigureViewId == app.Config.Figures(1).id && app.FigurePreviewPanel == P1 ...
        && isequal(figAxes(), ax1) && ~isKey(app.FigureEditorStates, 'PSTH units'), ...
        'Remove frees the figure''s container and its editor state; the figure taking its place shows its kept drawing');
    for i = 1:app.MaxFigureViews
        app.onAddFigure("psth");   % (Auto off: shown, not drawn)
    end
    check(numel(app.FigureViews) == app.MaxFigureViews + 1 && ~isvalid(P1) && all(isvalid([app.FigureViews.Panel])) ...
        && lookOf(1) == "none" && numel(app.FigurePreviewHost.Children) == app.MaxFigureViews + 1, ...
        sprintf('past %d containers the one shown least recently goes (the first figure''s): the tree marks it not drawn', app.MaxFigureViews));
    app.FigureAutoSlider.Value = 1;
    app.onFigureSelected(1);
    check(app.FigurePreviewState == "drawn" && numel(figAxes()) == 2 && lookOf(1) == "fresh", 'shown again, it is drawn again (Auto)');

    % Redraw All: every enabled figure's preview made current, up to the cap (the shown one, then those shown last)
    ids = app.Config.figureIds();
    nF = numel(ids);
    ax1 = figAxes();
    R = app.onRedrawAllFigures();
    check(isequal(R.current, ids(1)) && isequal(sort(R.drawn), sort(ids(3:nF))) && isequal(R.left, ids(2)) && isempty(R.notDrawn) ...
        && ~R.canceled && ~R.stopped && app.SelectedFigure == 1 && isequal(figAxes(), ax1) ...
        && all(arrayfun(@(k) lookOf(k) == "fresh", [1 3:nF])) && lookOf(2) == "none" && numel(app.FigureViews) == app.MaxFigureViews + 1 ...
        && startsWith(string(app.StatusBar.Text), sprintf("Redraw All: %d drawn, 1 already current", nF - 2)) ...
        && contains(string(app.StatusBar.Text), sprintf("1 more enabled figure(s) are drawn when shown (%d previews are kept)", app.MaxFigureViews)) ...
        && ~app.FigureRedrawing && app.FigureRedrawAllButton.Enable == "on" && app.ToolbarCancelTool.Enable == "off", ...
        sprintf(['Redraw All with %d enabled figures: the shown one is current (kept), the %d shown most recently drawn, the one ' ...
        'shown least recently left for later (the cap); the shown figure selected again'], nF, nF - 2));
    mods5m = {'control'};
    if ismac; mods5m = {'command'}; end
    app.onKeyPress(pressed('r', mods5m));   % Ctrl+R
    check(startsWith(string(app.StatusBar.Text), sprintf("Redraw All: 0 drawn, %d already current", nF - 1)) && isequal(figAxes(), ax1), ...
        'Ctrl+R again: every preview is current, nothing computed');
    app.FigurePreviewGeneration = app.FigurePreviewGeneration + 1;   % as a scan: every preview out of date
    setappdata(groot, 'redrawProbe', []);
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) cancelRedraw(t, app));
    start(tm);
    R = app.onRedrawAllFigures();
    stop(tm); delete(tm);
    pr = getappdata(groot, 'redrawProbe');
    rmappdata(groot, 'redrawProbe');
    check(isstruct(pr) && pr.cancel == "on" && pr.redraw == "off" && R.canceled && numel(R.drawn) < nF - 1 ...
        && startsWith(string(app.StatusBar.Text), "Redraw All canceled: ") && app.SelectedFigure == 1 ...
        && ~app.FigureRedrawing && app.FigureRedrawAllButton.Enable == "on" && app.ToolbarCancelTool.Enable == "off" && app.CancelButton.Enable == "off", ...
        'the toolbar''s Cancel while Redraw All computes: it stops, says so, the shown figure is back, Cancel off again');

    % Undo and Redo across figures keep the tree, the containers and the selection together
    n0 = numel(app.Config.Figures);
    app.onUndoRedo("undo");   % the last Add
    synced = @() isequal(app.FiguresTree.SelectedNodes.NodeData, app.SelectedFigure) && app.FigureViewId == app.Config.Figures(app.SelectedFigure).id ...
        && all(ismember([app.FigureViews.Id], ["" app.Config.figureIds()])) && app.FigurePreviewPanel.Visible == "on" ...
        && nnz(arrayfun(@(p) p.Visible == "on", [app.FigureViews.Panel])) == 1 && isequal(app.FigureTreeMarks.current, [app.FigureTreeMarks.nodes.NodeData] == app.SelectedFigure);
    check(numel(app.Config.Figures) == n0 - 1 && synced(), 'Undo of an Add: the figure and its container go; the tree, the container shown and the bold node agree');
    app.onUndoRedo("redo");
    check(numel(app.Config.Figures) == n0 && app.SelectedFigure == n0 && synced(), 'Redo: the figure back and selected, in a container of its own');
    noFigures();
    check(numel(app.FigureViews) == 1 && app.FigureViews.Id == "" && app.FigurePreviewPanel.Visible == "on", ...
        'every figure removed: only the empty container is left');
    clear restore5m
    app.FigureAutoSlider.Value = 0;
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5n", "Apply to figures: an edit made with Ctrl held given to other figures, the window, its ticks remembered, Edit > Apply last change, Replot, Cancel, Undo")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws every figure shown here, however loaded the machine
    restore5n = onCleanup(@() resetAutoLimit(app));
    app.ApplyTicked = string.empty(1, 0);
    app.ApplySeen = string.empty(1, 0);
    app.ApplyReplot = false;
    lookOf = @(k) app.FigureTreeMarks.look([app.FigureTreeMarks.nodes.NodeData] == k);
    app.onAddFigure("rasterPsth");
    app.onAddFigure("psth");
    app.onAddFigure("continuous");
    ids = app.Config.figureIds();
    app.onFigureSelected(1);
    app.onPanelSelected(2);   % the PSTH under the raster
    app.onKeyPress(pressed('control', {'control'}));
    held = app.CtrlHeld;
    FE.stack.Value = "groups";
    applyRows = [];
    answerDialog("Apply to figures", @(D) answerApply(D, [true false], false, true));
    FE.stack.ValueChangedFcn(FE.stack, []);
    F1 = app.Config.Figures;
    check(held && ~app.CtrlHeld && istable(applyRows) && isequal(string(applyRows.Figure).', ids(2:3)) ...
        && isequal(string(applyRows.Panel).', ["psth_1  (psth)" "continuous_1  (continuous)"]) ...
        && isequal(string(applyRows.Now).', ["Off (overlaid)" "Off (overlaid)"]) && all(applyRows.Apply) && applyCount == "2 of 2 will change", ...
        ['with Ctrl held the Stack edit opens Apply to figures: the other figures'' PSTH and continuous panels (not the raster), ' ...
        'each "Off (overlaid)" now, all ticked the first time']);
    check(isequal(applyFilter, [1 1 0 2]), ...
        'the window''s filters: the text "continuous" shows its one row, None on the rows shown leaves the hidden row ticked, "has it" shows none yet, and clearing brings both back');
    check(F1(1).panels(2).options.stack == "groups" && F1(2).panels(1).options.stack == "groups" && F1(3).panels(1).options.stack == "off" ...
        && app.FigureHistory.undoLabel() == "Stack to 1 panel" && contains(string(app.StatusBar.Text), "psth_1 in " + ids(2)) ...
        && app.ApplyMenu.Enable == "on", ...
        'Apply gives it to the panel ticked only, a step of the undo history of its own; the status bar names it');
    check(app.FigurePreviewState == "stale" && lookOf(1) == "stale" && lookOf(2) == "stale", ...
        'nothing is drawn again, with Auto on: the figure shown and the one changed are marked out of date');
    check(ismember(ids(2) + "/psth_1", app.ApplyTicked) && ismember(ids(3) + "/continuous_1", app.ApplySeen) ...
        && ~ismember(ids(3) + "/continuous_1", app.ApplyTicked), 'the ticks are remembered');

    % Edit > Apply last change: the same edit (not the step that gave it), the ticks as left, Replot
    applyRows = [];
    answerDialog("Apply to figures", @(D) answerApply(D, [true true], true, true));
    app.onApplyToFigures();
    F2 = app.Config.Figures;
    check(istable(applyRows) && isequal(applyRows.Apply.', [false false]) && isequal(string(applyRows.Now).', ["One row per group  (has it)" "Off (overlaid)"]) ...
        && applyCount == "1 of 1 will change" && F2(3).panels(1).options.stack == "groups", ...
        ['Apply last change offers the Stack edit again: the panel that has it gray and unticked, the other unticked as left; ' ...
        'All ticks the one that can change; applied']);
    check(app.SelectedFigure == 1 && lookOf(1) == "fresh" && lookOf(3) == "fresh" && lookOf(2) == "stale" && app.ApplyReplot, ...
        'Replot draws the figure shown and the one changed again (the one changed before stays out of date), back on the figure shown; the box is remembered');

    % a figure setting, canceled: the edit stays with its figure, drawn as after any edit
    app.ApplyReplot = false;
    app.onKeyPress(pressed('control', {'control'}));
    FE.fontSize.Value = 14;
    applyRows = [];
    answerDialog("Apply to figures", @(D) answerApply(D, [true false], false, false));
    FE.fontSize.ValueChangedFcn(FE.fontSize, []);
    F3 = app.Config.Figures;
    check(istable(applyRows) && ~ismember("Panel", applyRows.Properties.VariableNames) && isequal(string(applyRows.Figure).', ids(2:3)) ...
        && F3(1).style.FontSize == 14 && all([F3(2).style.FontSize F3(3).style.FontSize] ~= 14) && app.FigurePreviewState == "drawn", ...
        'a figure setting (Font size) lists the other figures, no panel column; Cancel leaves it to its figure, drawn again (Auto)');

    % Ctrl+Shift+A, then Undo
    answerDialog("Apply to figures", @(D) answerApply(D, [true false], false, true));
    app.onKeyPress(pressed('a', {'control' 'shift'}));
    F4 = app.Config.Figures;
    app.onUndoRedo("undo");
    check(F4(2).style.FontSize == 14 && F4(3).style.FontSize ~= 14 && app.Config.Figures(2).style.FontSize ~= 14 ...
        && app.Config.Figures(1).style.FontSize == 14, 'Ctrl+Shift+A gives the font size to the figure ticked; Undo takes that back only');

    % Apply last change after a step named by a string, not a control (its Key is that string)
    FE.fontSize.Value = 16;
    app.onConfigChanged("figure", "Font size");
    app.onApplyToFigures(Ticked=ids(2), Replot=false);
    check(app.Config.Figures(2).style.FontSize == 16 && contains(string(app.StatusBar.Text), "Font size: 16 went to " + ids(2)), ...
        'Apply last change gives an edit named by a string (no control) too');
    app.onUndoRedo("undo");
    app.onUndoRedo("undo");

    % an edit that stays with its figure: no window
    applyRows = [];
    tm = answerDialog("Apply to figures", @(D) answerApply(D, false(1, 0), false, false));
    app.onKeyPress(pressed('control', {'control'}));
    FE.title.Value = 'Own title';
    FE.title.ValueChangedFcn(FE.title, []);
    stop(tm);
    delete(tm);
    check(isempty(applyRows) && contains(string(app.StatusBar.Text), "stays with its figure") && app.Config.Figures(1).title == "Own title", ...
        'a title edited with Ctrl held opens no window: the status bar says it stays with its figure');
    FE.title.Value = '';
    app.onConfigChanged("figure", FE.title);
    noFigures();
    clear restore5n
    app.FigureAutoSlider.Value = 0;
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5o", "Size: the page a figure is exported on, the preview shaped like it, redrawn without computing; Ctrl+Click on a panel selects it")
    noFigures();
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % a Ctrl key an earlier section pressed (5k), let go: edits stay with their figure
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws every figure shown here, however loaded the machine
    restore5o = onCleanup(@() resetAutoLimit(app));
    app.onAddFigure("rasterPsth");
    app.onAddFigure("psth");
    ids = app.Config.figureIds();
    app.onFigureSelected(1);
    app.onPanelSelected(1);
    app.refreshFigurePreview(Force=true);
    P = app.FigurePreviewPanel;
    shape = @() P.Position(3) / P.Position(4);
    geom = @() sprintf(' [preview %s, its cell %s, figure %s]', mat2str(P.Position), ...
        mat2str(app.FigurePreviewHost.InnerPosition), mat2str(app.Fig.Position));   % what the shape was read from
    cm0 = figureExportSize(app.Config.Export, [], app.Config.figureFor(1));
    sL = secOf("arrangement");
    keyRow = @(k) find(cellfun(@(c) any(c == k), sL.Keys), 1);
    check(sL.Title == "Layout" && sL.Key == "3" && shown(FE.sizePreset) && shown(FE.sizeWidth) && shown(FE.boxesMean) && shown(FE.padding) ...
        && shown(FE.rectUnits) && shown(FE.snap) && ~shown(FE.noPanel) && keyRow("newPanel") < keyRow("size") && keyRow("size") < keyRow("sizeWidth") ...
        && keyRow("sizeWidth") < keyRow("boxesMean") && keyRow("boxesMean") < keyRow("padding") && keyRow("padding") < keyRow("rectUnits") ...
        && keyRow("rectUnits") < keyRow("snap") && keyRow("snap") < keyRow("arrangeHint") ...
        && isequal(sL.SubTitle(sL.Sub & sL.SubTitle ~= ""), ["Page" "App preferences (not saved in the config)"]) ...
        && any([app.FigureSearchIndex.Label] == "Page size"), ...
        'the page rows moved into Layout under the Page sub-heading (Page size, Width x height, Boxes mean, Padding), the Units and Snap under App preferences');
    check(app.FigurePreviewState == "drawn" && app.Config.Figures(1).size.source == "export" && string(FE.sizePreset.Value) == "Export tab size" ...
        && abs(shape() - cm0(1) / cm0(2)) < 0.03 && all(abs([FE.sizeWidth.Value FE.sizeHeight.Value] - cm0) < 0.01) && string(FE.sizeUnits.Value) == "cm", ...
        'a new figure follows the Export tab''s size: the editor shows it in cm, the preview is the shape of that page' + string(geom()));

    % an own size typed: one undo step, the preview shaped like it and drawn again without computing
    app.FigurePreviewResult.marker = 1;   % computeFigure's result has none: it is still there when nothing was computed again
    FE.sizePreset.Value = '1200 x 800 px';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    z = app.Config.Figures(1).size;
    check(z.source == "own" && z.width == 1200 && z.height == 800 && z.units == "px" && string(FE.sizePreset.Value) == "1200 x 800 px" ...
        && FE.sizeWidth.Value == 1200 && FE.sizeHeight.Value == 800 && string(FE.sizeUnits.Value) == "px", ...
        'a size typed in the drop-down ("1200 x 800 px") is the figure''s own: the rows show it');
    check(abs(shape() - 1.5) < 0.03 && app.FigurePreviewState == "drawn" && isfield(app.FigurePreviewResult, 'marker') ...
        && contains(app.FigureHistory.undoLabel(), "Page size"), ...
        'the preview is 3:2 now and drawn again from the figure it held (nothing computed again); the edit is one step named Page size' + string(geom()));
    spec = app.Config.figureFor(1);
    fx = newExportFigure(app.Config.Export, app.FigurePreviewResult, spec);
    cmx = fx.Position(3:4);
    close(fx);
    check(all(abs(cmx - [1200 800] / app.Config.Export.Dpi * 2.54) < 1e-6) && all(abs(figureExportSize(app.Config.Export, [], spec) - cmx) < 1e-9), ...
        'the export page is that size: 1200 x 800 px at the Export dpi');
    other = figureExportSize(app.Config.Export, [], app.Config.figureFor(2));
    check(app.Config.Figures(2).size.source == "export" && all(abs(other - [18 12]) < 1e-9), 'another figure keeps the Export tab''s size');

    % the lock, the units
    FE.sizeLock.Value = true;
    FE.sizeLock.ValueChangedFcn(FE.sizeLock, []);
    FE.sizeWidth.Value = 600;
    FE.sizeWidth.ValueChangedFcn(FE.sizeWidth, []);
    check(app.Config.Figures(1).size.lock && FE.sizeHeight.Value == 400 && app.Config.Figures(1).size.height == 400, ...
        'Lock ratio: a width of 600 gives a height of 400 (3:2 kept)');
    FE.sizeUnits.Value = 'in';
    FE.sizeUnits.ValueChangedFcn(FE.sizeUnits, []);
    z = app.Config.Figures(1).size;
    dpi = app.Config.Export.Dpi;   % 150 by default; sections 1 and 4 leave 60 when they run first
    check(z.units == "in" && abs(z.width - 600 / dpi) < 1e-9 && abs(z.height - 400 / dpi) < 1e-3 && abs(shape() - 1.5) < 0.03, ...
        sprintf('the units changed to in: 600 x 400 px at %g dpi is %.4g x %.4g in, the same page (got %g x %g %s, preview %s)', ...
        dpi, 600 / dpi, 400 / dpi, z.width, z.height, z.units, mat2str(P.Position)) + string(geom()));
    FE.sizeHeight.Value = 3;
    FE.sizeHeight.ValueChangedFcn(FE.sizeHeight, []);
    check(abs(app.Config.Figures(1).size.width - 4.5) < 0.01 && abs(shape() - 1.5) < 0.03, 'locked, a height of 3 in gives a width of 4.5 in (to the thousandth the editor keeps)' + string(geom()));
    FE.sizeLock.Value = false;
    FE.sizeLock.ValueChangedFcn(FE.sizeLock, []);

    % suggestions, Fit preview, a text that cannot be read, the Export tab size again
    FE.sizePreset.Value = 'Journal 2 column (7 x 4.5 in)';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    z = app.Config.Figures(1).size;
    check(z.source == "own" && z.width == 7 && z.height == 4.5 && z.units == "in" && abs(shape() - 7 / 4.5) < 0.03, 'a suggestion: Journal 2 column is 7 x 4.5 in' + string(geom()));
    FE.sizePreset.Value = '15 x 10';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    z = app.Config.Figures(1).size;
    check(z.width == 15 && z.height == 10 && z.units == "in", 'no unit typed: the units shown (in)');
    before = app.Config.Figures(1).size;
    FE.sizePreset.Value = 'not a size';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    check(isequal(app.Config.Figures(1).size, before) && string(FE.sizePreset.Value) == "15 x 10 in" && contains(string(app.StatusBar.Text), "Size not read"), ...
        'text that is no size is refused: the status bar says so, the rows go back');
    FE.sizePreset.Value = 'Fit preview';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    z = app.Config.Figures(1).size;
    pane = app.FigurePreviewHost.InnerPosition(3:4) - 8;
    check(z.source == "own" && z.units == "in" && abs(z.width * 96 - pane(1)) < 0.5 && abs(z.height * 96 - pane(2)) < 0.5, ...
        'Fit preview: the preview area''s shape and size as it is');
    FE.sizePreset.Value = 'Export tab size';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    check(app.Config.Figures(1).size.source == "export" && abs(shape() - cm0(1) / cm0(2)) < 0.03, 'Export tab size again: the Export tab''s page' + string(geom()));

    % the Export tab's size reaches the figures that follow it; Undo takes a size edit back
    app.ExportControls.Width.Value = 24;
    app.ExportControls.Height.Value = 12;
    app.onConfigChanged("export");
    check(abs(shape() - 2) < 0.03 && abs(FE.sizeWidth.Value - 24 / 2.54) < 2e-3, 'a wider Export tab size: the preview and the editor (in inches here) follow' + string(geom()));
    app.ExportControls.Width.Value = 18;
    app.onConfigChanged("export");
    coalesce = app.FigureHistory.CoalesceSeconds;
    app.FigureHistory.CoalesceSeconds = 0;   % the drop-down's last edit (Export tab size, above) may be under a second ago: two steps here
    FE.sizePreset.Value = '700 x 800 px';
    FE.sizePreset.ValueChangedFcn(FE.sizePreset, []);
    app.FigureHistory.CoalesceSeconds = coalesce;
    app.onUndoRedo("undo");
    check(app.Config.Figures(1).size.source == "export" && abs(shape() - cm0(1) / cm0(2)) < 0.03 && string(FE.sizePreset.Value) == "Export tab size", ...
        sprintf('Undo takes the size back: the rows and the preview''s shape (source %s, preset "%s")', ...
        app.Config.Figures(1).size.source, string(FE.sizePreset.Value)) + string(geom()));

    % Ctrl+Click on a panel of the preview selects it and goes to its section; it is no edit
    app.onPanelSelected(1);
    if secOf("panel").Expanded; app.onFigureSectionToggled("panel"); end
    app.refreshFigurePreview(Force=true);
    P = app.FigurePreviewPanel;
    ax = findPanelAxes(P, "psth_1");
    ln = findall(ax, 'Type', 'line');
    label0 = app.FigureHistory.undoLabel();
    check(~isempty(ax.ButtonDownFcn) && (isempty(ln) || all(arrayfun(@(l) ~isempty(l.ButtonDownFcn), ln))), ...
        'the panels'' axes and what is drawn in them take a click (a line passes none to its axes)');
    ax.ButtonDownFcn(ax, []);   % a plain click: the figure reports no Ctrl
    check(app.SelectedPanel == 1, 'a click without Ctrl selects nothing');
    app.onFigurePanelClicked(ids(1), "psth_1", false, false);
    check(app.SelectedPanel == 1, 'a right-click (no Ctrl seen) is left to its menu');
    app.onKeyPress(pressed('control', {'control'}));
    app.onFigurePanelClicked(ids(1), "psth_1", true, false);
    check(app.SelectedPanel == 2 && secOf("panel").Expanded && app.FigureHistory.undoLabel() == label0, ...
        'Ctrl+Click on psth_1 selects it and opens the Panel section; no undo step, and no Apply to figures although Ctrl is held');
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));
    app.onPanelSelected(1);
    h = app.onOpenFigureWindow();
    axw = findall(h, 'Type', 'axes', '-regexp', 'Tag', '^(axes|rasterAxes)$');
    app.onFigurePanelClicked(ids(1), "psth_1", true, true);
    check(~isempty(axw) && all(arrayfun(@(a) ~isempty(a.ButtonDownFcn), axw)) && app.SelectedPanel == 2 && app.Tabs.SelectedTab == app.TabFigures, ...
        'a Ctrl+Click in Open in window selects the panel in the app''s editor too');
    delete(h);
    noFigures();
    clear restore5o
    app.FigureAutoSlider.Value = 0;
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5p", "remembered panel options: a new panel starts from the last set, Reset panel options, Forget, the preference; the color fields' swatches (the chooser replaced)")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 0;   % nothing here needs drawing
    restoreAuto5p = onCleanup(@() autoBoxOn(app));
    restorePicker5p = onCleanup(@() pickerBack(app));
    app.onForgetPanelOptions();
    forgotten = isempty(fieldnames(app.PanelOptions));
    app.onAddFigure("rasterPsth");
    app.onPanelSelected(1);   % the raster
    FE.tickWidth.Value = 2;
    FE.tickWidth.ValueChangedFcn(FE.tickWidth, []);
    app.onPanelSelected(2);   % the PSTH
    FE.stackSpacing.Value = 1.5;
    FE.stackSpacing.ValueChangedFcn(FE.stackSpacing, []);
    FE.yLimMode.Value = "rows";
    FE.yLimMode.ValueChangedFcn(FE.yLimMode, []);
    FE.measure.Value = "count";
    FE.measure.ValueChangedFcn(FE.measure, []);
    M = app.PanelOptions;
    check(forgotten && isfield(M, 'raster') && isequal(fieldnames(M.raster), {'tickWidth'}) && M.raster.tickWidth == 2 ...
        && isfield(M, 'psth') && isempty(setxor(string(fieldnames(M.psth)), ["stackSpacing" "yLimMode" "measure"])) ...
        && M.psth.stackSpacing == 1.5 && M.psth.yLimMode == "rows" && M.psth.measure == "count", ...
        'the options set on a panel are remembered by type, only those set (the raster''s tick width; the PSTH''s stack spacing, Y limits mode, measure)');
    app.onNewPanel(Type="psth", Where="right", Remembered=true);
    pR = app.Config.Figures(1).panels(end);
    msgR = string(app.StatusBar.Text);
    app.onNewPanel(Type="psth", Where="right");
    pD = app.Config.Figures(1).panels(end);
    app.onNewPanel(Type="raster", Where="below", Remembered=true);
    rR = app.Config.Figures(1).panels(end);
    PT5p = EphysAnalysisConfig.panelTypes();
    defPsth = PT5p.DefaultOptions{PT5p.Type == "psth"};
    check(pR.options.stackSpacing == 1.5 && pR.options.yLimMode == "rows" && pR.options.measure == "count" && contains(msgR, "last set on a PSTH panel") ...
        && isequaln(pD.options, defPsth) && rR.options.tickWidth == 2 && app.Config.Figures(1).panels(1).options.tickWidth == 2, ...
        'a new panel made with Remembered starts from them (the status bar says so); without, from the type''s defaults');
    app.PanelOptions.raster.rasterSort = "noSuchParameter";   % a trial parameter this dataset has not
    app.PanelOptions.psth.histStyle = 5;                       % the wrong class: preferences of older code
    app.onNewPanel(Type="raster", Where="below", Remembered=true);
    rS = app.Config.Figures(1).panels(end);
    app.onNewPanel(Type="psth", Where="below", Remembered=true);
    pS = app.Config.Figures(1).panels(end);
    check(rS.options.rasterSort == "" && rS.options.tickWidth == 2 && pS.options.histStyle == defPsth.histStyle && pS.options.stackSpacing == 1.5, ...
        'a remembered sort by a trial parameter the active dataset lacks, and a value of the wrong class, are not pre-filled');
    app.PanelOptions.raster = rmfield(app.PanelOptions.raster, 'rasterSort');
    app.PanelOptions.psth = rmfield(app.PanelOptions.psth, 'histStyle');
    answerDialog('New panel', @rememberedAnswer);
    app.onNewPanel();
    seen5p = getappdata(groot, 'rememberedSeen');
    if isappdata(groot, 'rememberedSeen'); rmappdata(groot, 'rememberedSeen'); end
    pW = app.Config.Figures(1).panels(end);
    check(isequal(seen5p, "count") && pW.type == "psth" && pW.options.measure == "count" && pW.options.stackSpacing == 1.5 ...
        && pW.options.yLimMode == "rows", ...
        'the New panel window starts the PSTH''s Measure at the remembered "count"; the panel takes the other remembered options too');
    nU5p = numel(app.FigureHistory.Undo);
    app.onResetPanelOptions();
    pZ = app.Config.Figures(1).panels(app.SelectedPanel);
    check(pZ.id == pW.id && isequaln(pZ.options, defPsth) && (numel(app.FigureHistory.Undo) == nU5p + 1 || nU5p == app.FigureHistory.Depth) ...
        && string(app.UndoMenu.Text) == "Undo Reset panel options" && ~isfield(app.PanelOptions, 'psth') && isfield(app.PanelOptions, 'raster'), ...
        'Edit > Reset panel options to defaults: the selected panel''s type''s defaults as one named step; that type''s remembered options forgotten, not the others''');
    app.onUndoRedo("undo");
    check(app.Config.Figures(1).panels(app.SelectedPanel).options.measure == "count", 'Undo gives the panel its options back');
    app.savePreferences();
    P5p = AppPrefs.getpref(g, 'PanelOptions');
    app.onForgetPanelOptions();
    check(isstruct(P5p) && isfield(P5p, 'raster') && P5p.raster.tickWidth == 2 && isempty(fieldnames(app.PanelOptions)) ...
        && isempty(fieldnames(AppPrefs.getpref(g, 'PanelOptions'))) && contains(string(app.StatusBar.Text), "Forgot"), ...
        'the remembered options are a preference (PanelOptions); Edit > Forget remembered panel options empties it and writes it');

    % the color fields' swatches, the chooser in the tests' place (uisetcolor is modal)
    names5p = string(fieldnames(FE.swatch)).';
    wrapped = arrayfun(@(f) isvalid(FE.swatch.(f)) && FE.swatch.(f).Tag == "colorSwatch" && FE.swatch.(f).UserData == FE.(f) ...
        && FE.swatch.(f).Parent == FE.(f).Parent, names5p);
    toSwatch = arrayfun(@(e) isprop(e.Target, 'Tag') && strcmp(e.Target.Tag, 'colorSwatch'), app.FigureSearchIndex);
    check(numel(names5p) >= 14 && all(wrapped) && ~any(toSwatch) && all(ismember(["tickColor" "layerColor" "ovColor" "errFace"], names5p)), ...
        sprintf('every color field of the editor (%d) has a swatch beside it; the search goes to the field, not the swatch', numel(names5p)));
    app.onPanelSelected(1);   % the raster
    app.gotoFigureSection("display");   % open, whatever the sections before left collapsed
    b5p = FE.swatch.tickColor;
    plain = string(b5p.Text) == "..." && b5p.Enable == "on" && shown(FE.tickColor);
    app.ColorPicker = @(c, t) [1 0 0];
    b5p.ButtonPushedFcn(b5p, []);
    picked = app.Config.Figures(1).panels(1).options.tickColor == "#ff0000" && string(FE.tickColor.Value) == "#ff0000" ...
        && isequal(b5p.BackgroundColor, [1 0 0]) && string(b5p.Text) == "" && string(app.UndoMenu.Text) ~= "Undo Edit";
    app.onUndoRedo("undo");   % one step: the ticks' groups again (the history may be at its Depth: counts do not tell)
    undone = app.Config.Figures(1).panels(1).options.tickColor == "groups" && string(b5p.Text) == "...";
    app.onUndoRedo("redo");
    nU5p = numel(app.FigureHistory.Undo);
    check(plain && picked && undone && app.Config.Figures(1).panels(1).options.tickColor == "#ff0000", ...
        sprintf('a color picked with the ticks'' swatch ("groups": a plain button) is the field''s, as #rrggbb, one named step (%s); the swatch shows it', ...
        app.UndoMenu.Text));
    app.ColorPicker = @(c, t) 0;   % Cancel
    b5p.ButtonPushedFcn(b5p, []);
    canceled = numel(app.FigureHistory.Undo) == nU5p && isempty(app.FigureHistory.Redo) && app.Config.Figures(1).panels(1).options.tickColor == "#ff0000";
    FE.tickColor.Value = 'blue';
    FE.tickColor.ValueChangedFcn(FE.tickColor, []);
    typed = isequal(b5p.BackgroundColor, [0 0 1]) && app.Config.Figures(1).panels(1).options.tickColor == "blue";
    app.onUndoRedo("undo");
    check(canceled && typed && string(FE.tickColor.Value) == "#ff0000" && isequal(b5p.BackgroundColor, [1 0 0]), ...
        'Cancel changes nothing; a color typed still works and the swatch follows it, and Undo');
    app.ColorPicker = @(c, t) [0 0 1];
    FE.firstSpikeDialog.ButtonPushedFcn(FE.firstSpikeDialog, []);
    d5p = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    D5p = d5p.UserData;
    grayedSwatch = D5p.ColorSwatch.Enable == "off";
    D5p.Enabled.Value = true;
    D5p.Enabled.ValueChangedFcn(D5p.Enabled, []);
    D5p.ColorSwatch.ButtonPushedFcn(D5p.ColorSwatch, []);
    inField = string(D5p.Color.Value) == "#0000ff" && isequal(D5p.ColorSwatch.BackgroundColor, [0 0 1]);
    D5p.Ok.ButtonPushedFcn(D5p.Ok, []);
    check(grayedSwatch && inField && ~isvalid(d5p) && app.Config.Figures(1).panels(1).options.firstSpike.color == "#0000ff", ...
        'the First-spike marks window''s Color has a swatch too (grayed while off): the color picked goes into its field, and OK gives it the panel');
    noFigures();
    app.onForgetPanelOptions();
    clear restoreAuto5p restorePicker5p
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5q", "figure templates (the row above the preview: Save as, Apply into figures or as a new one, Update, Export, Remove, Import, the issue window) and the Apply last change button")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 0;   % nothing here needs drawing
    restoreAuto5q = onCleanup(@() autoBoxOn(app));
    app.onKeyRelease(struct('Key', 'control', 'Modifier', {{}}));   % a Ctrl key an earlier section pressed (5k), let go: edits stay with their figure
    app.FigureHistory = FigureEditHistory();   % the steps counted below start here (the sections before may have filled its Depth)
    tplFolder5q = FigureTemplate.folder();
    if isfolder(tplFolder5q); rmdir(tplFolder5q, 's'); end
    restoreTpl5q = onCleanup(@() removeTemplates(tplFolder5q));
    app.refreshTemplates();
    drawnow;
    row5q = app.FigureTemplateDropDown.Parent;   % (the template controls; the row is its parent, Arrange beside them)
    tplButtons5q = [app.FigureTemplateApplyButton app.FigureTemplateSaveButton app.FigureTemplateUpdateButton ...
        app.FigureTemplateRemoveButton app.FigureTemplateImportButton app.FigureTemplateExportButton];
    check(app.FigureApplyLastButton.Parent == app.FigureSearchField.Parent.Parent && app.FigureApplyLastButton.Layout.Row == 1 ...
        && app.FigureSearchField.Parent.Layout.Row == 2 && app.FigureApplyLastButton.Parent.RowHeight{1} >= 30, ...
        'Apply last change is the top of the settings column, above the search field, at least 30 px');
    check(all(arrayfun(@(h) h.Parent == row5q, tplButtons5q)) && app.FigureTemplateIssueLink.Parent == row5q ...
        && isequal(string(app.FigureTemplateDropDown.Items), "(no templates)") && app.FigureTemplateSaveButton.Enable == "on" ...
        && all([app.FigureTemplateApplyButton.Enable app.FigureTemplateUpdateButton.Enable app.FigureTemplateRemoveButton.Enable ...
        app.FigureTemplateExportButton.Enable] == "off") && row5q.Parent.Parent.RowHeight{row5q.Parent.Layout.Row} - sum(row5q.Parent.Padding([2 4])) >= 30 ...
        && isequal(app.FigureTemplateApplyButton.BackgroundColor, [0.16 0.52 0.28]) && isequal(app.FigureTemplateRemoveButton.BackgroundColor, [0.80 0.25 0.20]), ...
        'the template row above the preview: the list, Apply... (green), Save as..., Update, Remove (red), Import..., Export..., and Report issue; with no template Apply, Update, Remove and Export are off; buttons at least 30 px');
    app.onAddFigure("rasterPsth");
    app.onAddFigure("psth");
    app.onAddFigure("continuous");
    ids5q = app.Config.figureIds();
    app.onFigureSelected(1);
    FE.fontSize.Value = 15;
    FE.fontSize.ValueChangedFcn(FE.fontSize, []);
    tip5q = string(app.FigureApplyLastButton.Tooltip);
    check(app.FigureApplyLastButton.Enable == "on" && app.ApplyMenu.Enable == "on" && startsWith(tip5q, "Apply last change to figures: Font size (") ...
        && contains(tip5q, "+Shift+A)"), sprintf('Apply last change is on with the Edit menu''s item, its tooltip naming the step (%s)', tip5q));
    applyRows = [];
    answerDialog("Apply to figures", @(D) answerApply(D, [false false], false, false));
    app.FigureApplyLastButton.ButtonPushedFcn(app.FigureApplyLastButton, []);
    check(istable(applyRows) && isequal(string(applyRows.Figure).', ids5q(2:3)) && app.Config.Figures(2).style.FontSize ~= 15, ...
        'the button opens Apply to figures for that step, as Edit > Apply last change does (Cancel: nothing given)');

    % Save as...: from a script, then from its window
    app.onFigureTemplate("save", Name="Card", Description="a raster over a PSTH");
    T5q = FigureTemplate.list();
    check(isequal(T5q.Name, "Card") && T5q.Description == "a raster over a PSTH" && string(app.FigureTemplateDropDown.Value) == "Card" ...
        && all([app.FigureTemplateApplyButton.Enable app.FigureTemplateUpdateButton.Enable app.FigureTemplateRemoveButton.Enable ...
        app.FigureTemplateExportButton.Enable] == "on") && contains(string(app.StatusBar.Text), "as the template Card") ...
        && contains(string(app.FigureTemplateDropDown.Tooltip), "2 panels: raster, psth"), ...
        'Save as... keeps the figure shown as a template: listed and picked, its shape in the tooltip, the buttons on');
    answerDialog("Save the figure as a template", @(D) saveTemplateAnswer(D, "Dialog card"));
    app.onFigureTemplate("save");
    check(isequal(sort(FigureTemplate.list().Name).', ["Card" "Dialog card"]) && string(app.FigureTemplateDropDown.Value) == "Dialog card" ...
        && isequal(getappdata(groot, 'templateOffered'), app.Config.Figures(1).id), ...
        'Save as... asks the name in its window (the figure''s id offered) and picks the new template');
    FigureTemplate.remove("Dialog card");
    app.refreshTemplates("Card");

    % Save as panel type... under the figure list: a template that is a panel type too, placed by New panel as one block
    answerDialog("Save the figure as a panel type", @(D) savePanelAnswer(D, "Card panel"));
    app.SavePanelTypeButton.ButtonPushedFcn(app.SavePanelTypeButton, []);
    T5p = FigureTemplate.list();
    P5p = FigureTemplate.panelTypes();
    status5p = string(app.StatusBar.Text);
    check(isequal(sort(T5p.Name).', ["Card" "Card panel"]) && isequal(T5p.Panel(T5p.Name == "Card panel"), true) && nnz(T5p.Panel) == 1 ...
        && isequal(P5p.Key.', ["builtin:rasterPsth" "Card panel"]) && P5p.Summary(2) == "2 panels: raster, psth; observes units" ...
        && string(app.FigureTemplateDropDown.Value) == "Card panel" && any(string(app.FigureTemplateDropDown.Items) == "Card panel  (panel type)") ...
        && isequal(getappdata(groot, 'panelBoxTicked'), true) && contains(status5p, "as the panel type Card panel") ...
        && app.SavePanelTypeButton.Parent == app.AddFigureButton.Parent, ...
        sprintf('Save as panel type... (under the figure list): its window, the box ticked; a template marked as a panel type, in the Template list and in New panel''s saved figures (%s)', status5p));
    if isappdata(groot, 'panelBoxTicked'); rmappdata(groot, 'panelBoxTicked'); end
    app.onFigureSelected(3);   % the continuous figure
    app.onPanelSelected(1);
    nUndo5p = numel(app.FigureHistory.Undo);
    app.onNewPanel(Set="Card panel", Where="below");
    f5p = app.Config.Figures(3);
    status5p = string(app.StatusBar.Text);
    added5p = numel(app.FigureHistory.Undo) == nUndo5p + 1;
    check(isequal([f5p.panels.type], ["continuous" "raster" "psth"]) && isequal([f5p.panels(2:3).id], ["raster_1" "psth_1"]) ...
        && f5p.style.FontSize ~= 15 && added5p && app.FigureHistory.undoLabel() == "Add Card panel" ...
        && contains(status5p, "Added Card panel (raster_1, psth_1) below"), ...
        sprintf('New panel with the panel type of yours: its panels below the selected one as one block, one undo step; the figure keeps its own look (%s: %s; undo "%s")', ...
        f5p.id, strjoin([f5p.panels.id], ", "), app.FigureHistory.undoLabel()) + " " + status5p);
    if app.FigureHistory.undoLabel() == "Add Card panel"; app.onUndoRedo("undo"); end
    FigureTemplate.remove("Card panel");
    app.refreshTemplates("Card");

    % Apply... in its window: the figures picked, one undo step
    app.onFigureSelected(2);
    titled5q = app.Config;
    titled5q.Figures(3).title = "Own title";
    titled5q.Figures(3).enabled = false;
    app.applyConfig(titled5q, Action="Title");
    F05q = app.Config.Figures;
    nUndo5q = numel(app.FigureHistory.Undo);
    templateRows = [];
    answerDialog("Apply figure template", @(D) answerTemplate(D, [false true true], figureSettingParts().Part, false));
    app.onApplyTemplate();
    F15q = app.Config.Figures;
    check(istable(templateRows) && height(templateRows) == 3 && isequal(templateRows.Apply.', [false true false]) ...
        && endsWith(string(templateRows.Figure(2)), "(shown)"), 'the window lists every figure, the one shown ticked');
    check(isequal([F15q(2).panels.type], ["raster" "psth"]) && isequal([F15q(3).panels.type], ["raster" "psth"]) ...
        && F15q(2).style.FontSize == 15 && F15q(3).style.FontSize == 15 && F15q(3).title == "Own title" && ~F15q(3).enabled ...
        && isequaln(F15q(1), F05q(1)) && numel(app.FigureHistory.Undo) == nUndo5q + 1 ...
        && app.FigureHistory.undoLabel() == "Apply template Card to 2 figures" && contains(string(app.StatusBar.Text), "Applied template Card"), ...
        'Apply copies the template into the two figures ticked (their panels, appearance), each keeping its title and enabled, as one undo step; the others untouched');
    app.onUndoRedo("undo");
    check(isequaln(app.Config.Figures, F05q), 'Undo takes the template back off both');
    app.onApplyTemplate("Card", New=true);
    check(numel(app.Config.Figures) == 4 && app.SelectedFigure == 4 && isequal([app.Config.Figures(4).panels.type], ["raster" "psth"]) ...
        && app.Config.Figures(4).autoId && app.FigureHistory.undoLabel() == "Apply template Card as a new figure", ...
        'as a new figure: the whole template, an automatic id, selected');
    app.onApplyTemplate("Card", To=app.Config.Figures(3).id, Parts="style");
    check(app.Config.Figures(3).style.FontSize == 15 && isequal([app.Config.Figures(3).panels.type], "continuous"), ...
        'one part only (Style): the figure keeps its panels');

    % Update, Export, Remove, Import
    app.onFigureSelected(1);
    FE.fontSize.Value = 9;
    FE.fontSize.ValueChangedFcn(FE.fontSize, []);
    app.onFigureTemplate("update", Confirm=false);
    U5q = FigureTemplate.load("Card");
    check(U5q.figure.style.FontSize == 9 && U5q.description == "a raster over a PSTH" && app.Config.Figures(4).style.FontSize == 15, ...
        'Update makes the template again from the figure shown, its description kept; a figure it was applied to keeps its settings');
    ex5q = string(tempname) + ".json";
    app.onFigureTemplate("export", File=ex5q);
    app.onFigureTemplate("remove", Confirm=false);
    gone5q = isempty(FigureTemplate.list()) && isequal(string(app.FigureTemplateDropDown.Items), "(no templates)");
    app.onFigureTemplate("import", File=ex5q, Confirm=false);
    check(isfile(ex5q) && gone5q && isequal(FigureTemplate.list().Name, "Card") && string(app.FigureTemplateDropDown.Value) == "Card" ...
        && FigureTemplate.load("Card").figure.style.FontSize == 9, ...
        'Export writes it to a file, Remove deletes it (the list empty), Import brings it back by its own name');
    delete(ex5q);

    % the issue window about templates: its title and the template in its report
    app.onFigureTemplate("issue");
    w5q = findall(groot, 'Type', 'figure', 'Name', 'Report an issue');
    fields5q = findall(w5q, 'Type', 'uieditfield');
    areas5q = findall(w5q, 'Type', 'uitextarea');
    report5q = strjoin(string(vertcat(areas5q.Value)), newline);
    check(isscalar(w5q) && any(string({fields5q.Value}) == "[Bug] Figure templates: ") && contains(report5q, "Figure template Card") ...
        && contains(report5q, """schema"": ""ephys-figure-template"""), ...
        'Report issue opens the issue window titled "Figure templates: ", the template''s file in its report');
    delete(w5q);

    noFigures();
    clear restoreAuto5q restoreTpl5q
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5u", "the figure's First-spike latency section: one block for every panel, its rows by method, the onset line, the preview computing it once")
    noFigures();
    groupedBy("Depth");
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 0;   % the preview is drawn when asked
    restoreAuto5u = onCleanup(@() autoBoxOn(app));
    app.onAddFigure("rasterPsth");
    app.onPanelSelected(1);   % the raster: its marks on
    FE.firstSpikeDialog.ButtonPushedFcn(FE.firstSpikeDialog, []);
    dU = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    DU = dU.UserData;
    DU.Enabled.Value = true;
    DU.Enabled.ValueChangedFcn(DU.Enabled, []);
    DU.Ok.ButtonPushedFcn(DU.Ok, []);
    app.onPanelSelected(2);   % the PSTH: its box plot on
    FE.latencyBoxDialog.ButtonPushedFcn(FE.latencyBoxDialog, []);
    dU = findall(groot, 'Type', 'figure', 'Tag', 'latencyDialog');
    DU = dU.UserData;
    DU.Enabled.Value = true;
    DU.Enabled.ValueChangedFcn(DU.Enabled, []);
    DU.Ok.ButtonPushedFcn(DU.Ok, []);
    secU = app.FigureSections([app.FigureSections.Name] == "latency");
    sLat = secOf("latency");
    kOn = find(sLat.Sub & sLat.SubKey == "onset");
    check(shown(FE.latMethod) && shown(FE.latFrom) && shown(FE.latBaseline) && ~shown(FE.latCusum) && ~shown(FE.latCusumSD) ...
        && sLat.SubCollapsible(kOn) && sLat.Collapsed(kOn) && string(sLat.SubButton{kOn}.Text) == "▸ Response onset" && shown(sLat.SubButton{kOn}) ...
        && ~shown(FE.latRate) ...
        && ~shown(FE.latSurprise) && ~shown(FE.latAlpha) && string(FE.latMethod.Value) == "first" ...
        && contains(FE.latNote.Text, "raster_1 (marks)") && contains(FE.latNote.Text, "psth_1 (box plot)") ...
        && secU.Super == "figure" && FE.latBaseFrom.Enable == "off", ...
        sprintf(['the figure''s First-spike latency section (Figure): Method first, the window, baseline and onset rows; ' ...
        'the note names the panels that read it ("%s")'], FE.latNote.Text));
    app.onFigureSubheadingToggled("latency", "onset");   % the onset rows are folded away: open them
    check(shown(FE.latCusum) && shown(FE.latCusumSD) && string(secOf("latency").SubButton{kOn}.Text) == "▾ Response onset", ...
        'the Response onset group opens on a click: the CUSUM rows (Onset bins, Onset threshold) show');
    % a link for each panel that reads the block: it selects the panel and goes to the section that draws its latency
    hl = FE.latLinks.Children(arrayfun(@(c) isa(c, 'matlab.ui.control.Hyperlink'), FE.latLinks.Children));
    [~, byCol] = sort(arrayfun(@(c) c.Layout.Column, hl));
    hl = hl(byCol);
    app.onPanelSelected(1);
    optWas = secOf("display").Expanded;
    if optWas; app.onFigureSectionToggled("display"); end
    hl(2).HyperlinkClickedFcn(hl(2), []);
    check(shown(FE.latLinks) && isequal(string({hl.Text}), ["raster_1" "psth_1"]) && app.SelectedPanel == 2 && secOf("display").Expanded, ...
        'the note has a link to raster_1 and psth_1; the second selects the PSTH and opens its Display section (the section that draws its latency)');
    FE.latMethod.Value = "surprise";
    app.onConfigChanged("figure", FE.latMethod);
    LU = app.Config.Figures(1).latency;
    surpriseRows = shown(FE.latRate) && shown(FE.latSurprise) && ~shown(FE.latAlpha);
    undoMethod = string(app.UndoMenu.Text) == "Undo Method";
    FE.latMethod.Value = "poisson";
    app.onConfigChanged("figure", FE.latMethod);
    poissonRows = shown(FE.latRate) && ~shown(FE.latSurprise) && shown(FE.latAlpha);
    FE.latTo.Value = 150;
    app.onConfigChanged("figure", FE.latTo);
    FE.latBaseline.Value = "window";
    app.onConfigChanged("figure", FE.latBaseline);
    L2U = app.Config.Figures(1).latency;
    check(LU.method == "surprise" && surpriseRows && undoMethod && poissonRows && L2U.method == "poisson" ...
        && abs(L2U.maxSec - 0.15) < 1e-12 && L2U.minSec == 0 && L2U.baseline == "window" && FE.latBaseFrom.Enable == "on" ...
        && isequal(L2U.baselineWindow, [-0.1 0]) && L2U.cusumBinSec == 0.002, ...
        ['a method is one named step ("Undo Method"), showing its own rows (the rate and burst with surprise, the rate ' ...
        'and alpha with poisson); To (ms) sets the window''s end; a window of its own enables its fields, the values ' ...
        'not edited kept exactly']);
    FE.onsetLine.Value = "groups";   % the PSTH's onset line
    app.onConfigChanged("figure", FE.onsetLine);
    shownOn = shown(FE.onsetLine) && app.Config.Figures(1).panels(2).options.onsetLine == "groups" ...
        && contains(FE.latNote.Text, "psth_1 (box plot, onset line)");
    app.refreshFigurePreview(Force=true);
    FU = app.FigurePreviewResult;
    RU1 = FU.panels(1).layers(1).R;
    RU2 = FU.panels(2).layers(1).R;
    oneEntry = isscalar(FU.latency.entries) && isequal(FU.latency.entries.panels, ["raster_1" "psth_1"]);
    check(shownOn && app.FigurePreviewState == "drawn" && oneEntry && isequaln(RU1.latency, RU2.latency) ...
        && RU1.latency.method == "poisson" && abs(RU1.latency.window(2) - 0.15) < 1e-12 && isfield(RU2, 'onset') ...
        && ~isfield(RU1, 'onset'), ...
        ['the preview takes the latencies once for the raster and the PSTH (F.latency: one entry read by both), by the ' ...
        'figure''s block, and the onset for the PSTH that draws it']);
    K0 = app.Runner.FigureCache;
    FE.latMethod.Value = "surprise";
    app.onConfigChanged("figure", FE.latMethod);
    app.refreshFigurePreview(Force=true);
    K1 = app.Runner.FigureCache;
    isNew = arrayfun(@(e) ~any(arrayfun(@(o) o.kind == e.kind && isequaln(o.key, e.key), K0)), K1);
    newKinds = unique([K1(isNew).kind]);
    check(app.FigurePreviewState == "drawn" && app.FigurePreviewResult.panels(1).layers(1).R.latency.method == "surprise" ...
        && isequal(newKinds, "latency"), ...
        sprintf(['an edit of the method computes the latencies again and nothing else: no panel, no onset (new in the ' ...
        'cache: %s)'], strjoin(newKinds, ", ")));
    I = figureSettingItems(app.Config.Figures(1));
    keysU = I.Key(I.Part == "latency");
    check(all(ismember(["latency.method" "latency.minSec" "latency.cusumThreshold"], keysU)) ...
        && ~any(keysU == "latency.baselineWindow") && any(figureSettingParts().Part == "latency"), ...
        'Copy settings lists the figure''s latency block, setting by setting (the baseline window with the baseline)');
    app.onAddFigure("continuous");   % no panel that can read it: no section
    check(~shown(FE.latMethod) && ~app.FigureSections([app.FigureSections.Name] == "latency").Visible, ...
        'a figure without a raster, PSTH or heat map has no First-spike latency section');
    noFigures();
    clear restoreAuto5u
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5s", "an edit of text alone (a label, a panel title) set on the drawn preview: nothing computed or drawn again, the drawing a whole one's; a side drawn again")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws here, however loaded the machine
    restore5s = onCleanup(@() resetAutoLimit(app));
    app.onAddFigure("rasterPsth");
    app.refreshFigurePreview(Force=true);
    fid = app.Config.Figures(1).id;
    axR = findPanelAxes(app.FigurePreviewPanel, "raster_1");
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    secs0 = app.FigurePreviewSeconds;
    app.FigurePreviewSeconds = 1234;   % a compute would set it: an edit set in place leaves it
    app.onFigureAxisEdited(fid, "psth_1", struct('xLabel', "Lag (s)"));
    app.onFigureAxisEdited(fid, "raster_1", struct('yLabel', "Trial number"));
    kept5s = isequal(findPanelAxes(app.FigurePreviewPanel, "raster_1"), axR) && isequal(findPanelAxes(app.FigurePreviewPanel, "psth_1"), axP) ...
        && app.FigurePreviewSeconds == 1234 && app.FigurePreviewState == "drawn";
    app.onPanelSelected(2);
    FE.panelTitle.Value = "Rate";   % a panel title of its own, none before: drawn again, as an empty title has no looks
    app.onConfigChanged("figure", FE.panelTitle);
    axP2 = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    redrawn5s = ~isequal(axP2, axP) && app.FigurePreviewSeconds ~= 1234;
    app.FigurePreviewSeconds = 1234;
    FE.panelTitle.Value = "Rate by group";   % its own before and after: set in place (the editor's row)
    app.onConfigChanged("figure", FE.panelTitle);
    kept5s = kept5s && redrawn5s && isequal(findPanelAxes(app.FigurePreviewPanel, "psth_1"), axP2) && app.FigurePreviewSeconds == 1234 ...
        && app.FigurePreviewState == "drawn";
    shown5s = previewTexts(app.FigurePreviewPanel, ["raster_1" "psth_1"]);
    rmappdata(app.FigurePreviewPanel, 'FigureDrawing');   % the next preview draws everything
    app.refreshFigurePreview(Force=true);
    whole5s = previewTexts(app.FigurePreviewPanel, ["raster_1" "psth_1"]);
    [same5s, why5s] = sameTexts5s(shown5s, whole5s);
    check(kept5s && same5s && app.FigurePreviewResult.spec.panels(2).title == "Rate by group" && shown5s(2).x == "Lag (s)" ...
        && shown5s(1).y == "Trial number" && shown5s(2).t == "Rate by group" && app.FigureHistory.undoLabel() ~= "", ...
        sprintf(['an x and a y label (right-click) and a panel title of its own (the editor) are set on the drawn preview: the same axes, ' ...
        'nothing computed (%.2f s before), the badge Drawn; a first title of its own is drawn again; a whole drawing makes the same ' ...
        'texts and places (%s)'], secs0, why5s));
    axP = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    app.onFigureAxisEdited(fid, "psth_1", struct('ySide', "right"));
    axP3 = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    check(~isequal(axP3, axP) && strcmp(axP3.YAxisLocation, 'right') && app.FigurePreviewState == "drawn", ...
        'a side is not text alone: the panel is drawn again');
    noFigures();
    clear restore5s
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5v", "a figure on the probe: the Probe layout section's rows wired to the config, the picker's one entry, the preview of every tile, Undo, the tree, Generate")
    savedConfig();
    noFigures();
    exported();
    autoAlways(app);   % a preview slowed by a loaded machine must not leave the next one out of date
    restore5v = onCleanup(@() resetAutoLimit(app));
    app.FigureAutoSlider.Value = 0;   % no redraw per edit: the preview is pressed below
    app.selectTab(app.TabFigures);
    app.onAddFigure("rasterPsth");
    kP = app.SelectedFigure;
    pid = app.Config.Figures(kP).id;
    rowOf5v = @(s) s.Grid.Layout.Row;
    if ~app.FigureSupers(1).Expanded; app.onFigureSuperToggled("figure"); end
    if ~secOf("probe").Expanded; app.onFigureSectionToggled("probe"); end
    iLay = find(cellfun(@(c) any(c == "prbLayout"), {app.FigureSearchIndex.Keys}), 1);
    notThere = ~app.gotoFigureRow(iLay);
    check(secOf("probe").Super == "figure" && secOf("probe").Key == "" && secOf("probe").Title == "Probe layout" ...
        && rowOf5v(secOf("arrangement")) < rowOf5v(secOf("latency")) && rowOf5v(secOf("latency")) < rowOf5v(secOf("sessions")) ...
        && rowOf5v(secOf("sessions")) < rowOf5v(secOf("probe")) ...
        && string(FE.pages.Value) == "each" && ~secOf("probe").Visible && ~shown(FE.prbLayout) && ~shown(FE.prbNote) && shown(FE.obsPerGroup) ...
        && ~app.Config.Figures(kP).probe.enabled && notThere ...
        && contains(string(app.StatusBar.Text), "Layout is for a figure on the probe: pick 'On the probe' in Observations > Pages."), ...
        'the Probe layout section: in the Figure supersection after Sessions, no key; hidden until Pages says on the probe, and a search for its Layout row says so');
    FE.pages.Value = "probe";
    app.onConfigChanged("figure", FE.pages);
    sP5v = secOf("probe");
    check(app.Config.Figures(kP).probe.enabled && ~app.Config.Figures(kP).sessions.enabled && app.Config.isProbeFigure(pid) ...
        && secOf("probe").Visible && ~secOf("sessions").Visible && shown(FE.prbLayout) && shown(FE.prbMaxTiles) ...
        && isequal(sP5v.SubTitle(sP5v.Sub & sP5v.SubTitle ~= ""), ["Sites laid out" "Tiles"]) ...
        && shown(FE.prbLeaders) && shown(FE.prbNote) && ~shown(FE.obsPerGroup) ...
        && FE.prbOverlap.Enable == "off" && FE.prbScale.Enable == "off" && FE.prbLeaders.Enable == "off" && FE.prbLanes.Enable == "off" ...
        && app.FiguresDatasetDropDown.Enable == "on" && string(app.UndoMenu.Text) == "Undo Pages", ...
        ['Pages: on the probe: probe.enabled in the config, the Probe layout section and its rows shown (Overlap, Lanes, Tile scale ' ...
        'and Leaders off for a schematic; the Sites laid out and Tiles groups), Per trial group hidden, the Dataset drop-down on; Undo Pages']);
    FE.prbLayout.Value = "physical";
    app.onConfigChanged("figure", FE.prbLayout);
    physOn = FE.prbOverlap.Enable == "on" && FE.prbScale.Enable == "on" && FE.prbLeaders.Enable == "on" && FE.prbLanes.Enable == "off";
    FE.prbOverlap.Value = "lanes";
    app.onConfigChanged("figure", FE.prbOverlap);
    check(physOn && FE.prbLanes.Enable == "on" && app.Config.Figures(kP).probe.layout == "physical" ...
        && app.Config.Figures(kP).probe.overlap == "lanes" && string(app.UndoMenu.Text) == "Undo Probe layout: Overlap", ...
        'Physical enables Overlap, Tile scale and Leaders, Lanes beside the shank Lanes too; a row is a named edit (Undo Probe layout: Overlap)');
    % every row reaches the config (gather), and a config reaches the rows (apply)
    want5v = struct('lanes', 3, 'shanks', [1 2], 'channels', 1:4, 'depthRange', [0 400], 'maxTiles', 5, 'maxPerSite', 2, ...
        'tileWidth', 0.8, 'tileHeight', 0.7, 'tileScale', 1.5, 'labels', "full", 'sharedY', false, 'scaleTile', false, ...
        'showSites', false, 'leaders', false);
    FE.prbLanes.Value = 3;
    FE.prbShanks.Value = '1, 2';
    FE.prbChannels.Value = '1:4';
    FE.prbDepth.Value = '0 400';
    FE.prbMaxTiles.Value = 5;
    FE.prbPerSite.Value = 2;
    FE.prbTileWidth.Value = 0.8;
    FE.prbTileHeight.Value = 0.7;
    FE.prbScale.Value = 1.5;
    FE.prbLabels.Value = "full";
    FE.prbSharedY.Value = false;
    FE.prbScaleTile.Value = false;
    FE.prbShowSites.Value = false;
    FE.prbLeaders.Value = false;
    app.onConfigChanged("figure", FE.prbMaxTiles);
    prG = app.Config.Figures(kP).probe;
    bad5v = strings(1, 0);
    for f5v = string(fieldnames(want5v)).'
        if ~isequal(string(reshape(prG.(f5v), 1, [])), string(reshape(want5v.(f5v), 1, []))); bad5v(end+1) = f5v; end %#ok<AGROW>
    end
    check(isempty(bad5v) && prG.layout == "physical" && prG.overlap == "lanes" && prG.enabled, ...
        sprintf('every Probe layout row reaches probe.* (gather; the lists parsed, the depth range lo hi)%s', ...
        strjoin(" -- not: " + bad5v, "")));
    cfgP = app.Config;
    pr0 = EphysAnalysisConfig.defaults("FigureProbe");
    pr0.enabled = true;
    pr0.shanks = 1;
    pr0.depthRange = [-50 300];
    pr0.labels = "none";
    pr0.tileWidth = 0.05;   % under the spinner's 0.1: shown as 0.1, kept until the spinner is changed
    cfgP.Figures(kP).probe = pr0;
    app.applyConfig(cfgP);
    shownOk = string(FE.pages.Value) == "probe" && string(FE.prbLayout.Value) == "schematic" && string(FE.prbOverlap.Value) == "nudge" ...
        && FE.prbLanes.Value == pr0.lanes && string(FE.prbShanks.Value) == "1" && string(FE.prbChannels.Value) == "" ...
        && string(FE.prbDepth.Value) == "-50 300" && FE.prbMaxTiles.Value == pr0.maxTiles && FE.prbPerSite.Value == pr0.maxPerSite ...
        && FE.prbTileWidth.Value == 0.1 && FE.prbTileHeight.Value == pr0.tileHeight && FE.prbScale.Value == pr0.tileScale ...
        && string(FE.prbLabels.Value) == "none" && FE.prbSharedY.Value == pr0.sharedY && FE.prbScaleTile.Value == pr0.scaleTile ...
        && FE.prbShowSites.Value == pr0.showSites && FE.prbLeaders.Value == pr0.leaders && FE.prbOverlap.Enable == "off";
    FE.prbDepth.Value = '';
    FE.prbShanks.Value = '';
    app.onConfigChanged("figure", FE.prbDepth);
    prA = app.Config.Figures(kP).probe;
    check(shownOk && prA.tileWidth == 0.05 && isempty(prA.depthRange) && isempty(prA.shanks), ...
        'a config''s probe block reaches every row (apply); a tile width the spinner cannot show is kept; blank Depth range and Shanks are all');
    % across datasets and on the probe exclude each other: Pages is one choice
    FE.pages.Value = "sessions";
    app.onConfigChanged("figure", FE.pages);
    sesOn = secOf("sessions").Visible && ~secOf("probe").Visible && ~shown(FE.prbLayout) && app.Config.Figures(kP).sessions.enabled ...
        && ~app.Config.Figures(kP).probe.enabled;
    FE.pages.Value = "probe";
    app.onConfigChanged("figure", FE.pages);
    check(sesOn && secOf("probe").Visible && ~secOf("sessions").Visible && app.Config.Figures(kP).probe.enabled ...
        && ~app.Config.Figures(kP).sessions.enabled, 'Pages is one choice: across datasets turns the probe block off and hides its section, and the reverse');
    % the picker: one entry, the probe; the count line and the section's note
    app.refreshFigureObservations(Force=true);
    src5v = app.Runner.source(app.ActiveIdx);
    T5v = figureProbeTiles(src5v, app.Config.figureFor(kP));
    TP = app.FigureObservations;
    nT5v = height(T5v);
    check(nT5v >= 2 && istable(TP) && height(TP) == 1 && TP.kind == "probe" && startsWith(TP.label, "the probe: " + nT5v + " units") ...
        && numel(app.FigureObservationDropDown.Items) == 1 && string(app.FigureObservationDropDown.Items{1}) == TP.label ...
        && app.FigureObsPrevButton.Enable == "off" && app.FigureObsNextButton.Enable == "off" && app.FigureObservationStar.Enable == "off" ...
        && startsWith(string(FE.obsCount.Text), "Laid out on the probe: " + nT5v + " tiles") ...
        && startsWith(string(FE.prbNote.Text), nT5v + " tiles: " + nT5v + " units"), ...
        sprintf('the picker lists one entry, "%s", < and > and its star off; the count line "%s"; the note "%s"', ...
        string(app.FigureObservationDropDown.Items{1}), string(FE.obsCount.Text), string(FE.prbNote.Text)));
    % the preview: every tile, each panel an axes of its own
    t5v = tic;
    app.refreshFigurePreview(Force=true);
    secs5v = toc(t5v);
    PF5v = app.FigurePreviewResult;
    np5v = numel(app.Config.Figures(kP).panels);
    nTilesPF = nT5v;   % what the figure holds (the tiles counted when the preview did not draw)
    if isstruct(PF5v) && isfield(PF5v, 'nTiles'); nTilesPF = nTilesPF; end
    ax5v = findall(app.FigurePreviewPanel, 'Type', 'axes');
    ax5v = ax5v(arrayfun(@(a) isappdata(a, 'ProbeTile'), ax5v));
    log5v = string(app.LogArea.Value);
    log5v = strjoin(log5v(max(1, end - 2):end), " | ");
    check(app.FigurePreviewState == "drawn" && isstruct(PF5v) && isfield(PF5v, 'kind') && string(PF5v.kind) == "probeFigure" && nTilesPF == nT5v ...
        && numel(ax5v) == nTilesPF * np5v && startsWith(string(app.FigurePreviewLabel.Text), pid + " on " + string(src5v.name) + ":") ...
        && contains(string(app.FigurePreviewLabel.Text), nTilesPF + " tiles"), ...
        sprintf(['Preview computes and draws every tile: %d axes (%d tiles x %d panels) in %.1f s; the state "%s", the status line ' ...
        '"%s"; the log: %s'], numel(ax5v), nTilesPF, np5v, secs5v, app.FigurePreviewState, string(app.FigurePreviewLabel.Text), log5v));
    % the tree: under On the probe
    setGroupBy(app, "observe");
    node5v = figureNode(app.FiguresTree, kP);
    check(isscalar(node5v) && startsWith(string(node5v.Parent.Text), "On the probe") && contains(string(node5v.Text), ", per unit"), ...
        sprintf('the tree groups the figure under On the probe ("%s": "%s")', string(node5v.Parent.Text), string(node5v.Text)));
    % Generate: one page for the dataset, every tile on it
    R5v = app.onGenerateFigure(Datasets=app.ActiveIdx);
    files5v = "";
    if istable(R5v) && height(R5v) >= 1; files5v = split(R5v.Files(1), "; "); end
    check(istable(R5v) && height(R5v) == 1 && R5v.Kind == "figure" && R5v.Plot == pid && R5v.Status == "done" ...
        && startsWith(R5v.Message, nTilesPF + " tile") && isscalar(files5v) && isfile(files5v) && endsWith(files5v, ".png") ...
        && startsWith(string(app.StatusBar.Text), sprintf("Generated %s: 1 page (%d tiles) on 1 dataset(s), 1 file(s)", pid, nTilesPF)), ...
        sprintf('Generate writes one page for the dataset (%s); the status bar counts the page and its tiles', files5v(1)));
    % Starred only: another unit starred while another figure shows, as many tiles as before: the kept preview is out of date
    fav5v = app.Favorites(app.ActiveIdx);
    was5v = fav5v.UnitIds;
    if ~isempty(was5v); fav5v.star("unit", was5v, false); end
    fav5v.star("unit", T5v.unitId(1));
    app.refreshFavorites();
    FE.obsStarred.Value = true;
    app.onConfigChanged("figure", FE.obsStarred);
    app.refreshFigurePreview(Force=true);
    label5v = string(app.FigureObservations.label);
    drawn5v = app.FigurePreviewState == "drawn" && isequal(app.FigurePreviewResult.nTiles, 1);
    app.onAddFigure("rasterPsth");
    app.onFigureSelected(kP);
    kept5v = app.FigurePreviewState == "drawn";   % nothing changed: its preview is still current
    app.onFigureSelected(kP + 1);
    fav5v.star("unit", T5v.unitId(1), false);
    fav5v.star("unit", T5v.unitId(2));
    app.refreshFavorites();
    app.onFigureSelected(kP);
    check(drawn5v && kept5v && isequal(string(app.FigureObservations.label), label5v) && app.FigurePreviewState == "stale", ...
        sprintf('a probe figure with Starred only, another unit starred instead ("%s" as before): its kept preview is Out of date (%s)', ...
        strjoin(label5v, ", "), app.FigurePreviewState));
    fav5v.star("unit", T5v.unitId(2), false);
    if ~isempty(was5v); fav5v.star("unit", was5v); end
    app.refreshFavorites();
    app.onFigureSelected(kP + 1);
    app.onRemoveFigure();
    app.onRemoveFigure();
    app.onSaveConfig();
    app.Tabs.SelectedTab = app.TabData;
    clear restore5v
end

if S.sec("5w", "label variables: the {x} button beside each label's text, its menu adding one as a named edit, filled in on the preview; the list and Help > Label variables; the Export tab's {x} buttons and their tokens")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 1;
    autoAlways(app);   % Auto draws here, however loaded the machine
    restore5w = onCleanup(@() resetAutoLimit(app));
    app.onAddFigure("rasterPsth");
    app.refreshFigurePreview(Force=true);
    names5w = ["title" "panelTitle" "panelXLabel" "panelYLabel" "layerName" "annText"];
    okB5w = all(arrayfun(@(n) isfield(FE.varButton, n) && isvalid(FE.varButton.(n)) && string(FE.varButton.(n).Tag) == "labelVariables" ...
        && isequal(FE.varButton.(n).UserData, FE.(n)) && string(FE.varButton.(n).Text) == "{x}", names5w));
    check(okB5w, 'a {x} button beside the figure''s Title, the panel''s Title, X axis, Y axis, a layer''s Name and the Text note');
    % its menu: the variables by topic, each with its value on the preview; one picked is added to the X axis label
    app.onPanelSelected(2);   % psth_1
    T5w = app.labelVariableValues();
    line5w = T5w.Value(T5w.Name == "Line");
    edge5w = T5w.Value(T5w.Name == "Edge");
    FE.panelXLabel.Value = 'Time (s) re';
    app.onConfigChanged("figure", FE.panelXLabel);
    bx = FE.varButton.panelXLabel;
    bx.ButtonPushedFcn(bx, []);
    cm5w = getappdata(bx, 'LabelVariableMenu');
    shown5w = contextMenuShown(app.Fig);
    check(isnan(shown5w) || shown5w == 1, sprintf(['the {x} menu is drawn in the window, not only made (%g shown; ' ...
        'NaN: the page could not be read)'], shown5w));
    tops5w = string(get(cm5w.Children, 'Text'));
    itemL = findobj(cm5w, 'Tag', 'Line');
    check(all(ismember(["Alignment" "Trials" "Observation" "Data" "Figure"], tops5w)) && isscalar(itemL) ...
        && startsWith(string(itemL.Text), "{Line}") && contains(string(itemL.Text), "(now: " + line5w + ")") ...
        && T5w.Value(T5w.Name == "Panel") == "psth_1" && line5w ~= "" && ~startsWith(line5w, "<"), ...
        sprintf('the {x} menu lists the variables by topic, each with its value on the preview (now: %s), at the selected panel', line5w));
    pickLabelVariable(bx, "Line");
    bx.ButtonPushedFcn(bx, []);
    pickLabelVariable(bx, "Edge");
    axP5w = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    want5w = "Time (s) re " + line5w + " " + edge5w;
    check(string(FE.panelXLabel.Value) == "Time (s) re {Line} {Edge}" && app.Config.Figures(1).panels(2).xLabel == "Time (s) re {Line} {Edge}" ...
        && strjoin(string(axP5w.XLabel.String), " ") == want5w && app.FigureHistory.undoLabel() ~= "", ...
        sprintf('an item picked is added to the label as an edit of its own ("%s"), the preview filling it in: "%s"', ...
        app.FigureHistory.undoLabel(), strjoin(string(axP5w.XLabel.String), " ")));
    % the note's text area: at the end of its last line
    FE.annText.Value = {'first line'; 'n ='};
    app.onConfigChanged("figure", FE.annText);
    bn = FE.varButton.annText;
    bn.ButtonPushedFcn(bn, []);
    pickLabelVariable(bn, "Epochs");
    check(isequal(string(FE.annText.Value), ["first line"; "n = {Epochs}"]) ...
        && app.Config.Figures(1).panels(2).note.text == "first line" + newline + "n = {Epochs}", ...
        'in the Text note the variable goes at the end of its last line');
    % the list: the menu's last item, and Help > Label variables
    bn.ButtonPushedFcn(bn, []);
    pickLabelVariable(bn, "list");
    w5w = findall(groot, 'Type', 'figure', 'Tag', 'EphysLabelVariables');
    helpItems5w = string({app.HelpMenu.Children.Text});
    w5w2 = app.onLabelVariables();
    t5w = findobj(w5w2, 'Tag', 'variablesTable');
    D5w = t5w.Data;
    t5w.Selection = find(D5w.Variable == "{Response}");
    t5w.SelectionChangedFcn(t5w, []);
    cn5w = findobj(w5w2, 'Tag', 'copyNote');
    note5w = string(cn5w.Text);
    check(isscalar(w5w) && isequal(w5w, w5w2) && ismember("Label variables", helpItems5w) && height(D5w) == height(T5w) ...
        && D5w.Now(D5w.Variable == "{Line}") == line5w && contains(note5w, "{Response}"), ...
        sprintf('the menu''s last item and Help > Label variables open one list (%d variables, their values now); a row clicked: "%s"', ...
        height(D5w), note5w));
    delete(w5w2);
    % dataset variables: the menu's "Dataset variables", each with the active dataset's value; one picked prints it on the
    % preview, and a new value is drawn again (figureViewKey holds the dataset's values)
    key5w = char(app.Runner.Keys(app.ActiveIdx));
    srcV5w = app.Runner.Sources(key5w);
    keepV5w = srcV5w;
    setV5w = struct('probeDepth', DatasetVariables.entry("Probe Depth", 1234, Units="um"));
    srcV5w.variables = DatasetVariables.values(setV5w);
    srcV5w.variableInfo = DatasetVariables.info(setV5w);
    app.Runner.Sources(key5w) = srcV5w;
    restoreV5w = onCleanup(@() setSource(app, key5w, keepV5w));
    app.refreshFigurePreview(Force=true);   % its result takes the dataset's variables (figureCompute: F.variables)
    FE.panelXLabel.Value = 'Depth';
    app.onConfigChanged("figure", FE.panelXLabel);
    bx.ButtonPushedFcn(bx, []);
    cmV5w = getappdata(bx, 'LabelVariableMenu');
    topsV5w = string(get(cmV5w.Children, 'Text'));
    itemV5w = findobj(cmV5w, 'Tag', 'probeDepth');
    textV5w = "";
    if isscalar(itemV5w); textV5w = string(itemV5w.Text); end
    pickLabelVariable(bx, "probeDepth");
    axV5w = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    gotV5w = strjoin(string(axV5w.XLabel.String), " ");
    srcV5w.variables.probeDepth = 1500;   % as the variable dialog's OK leaves it (onEditVariables), then autoFigurePreview
    srcV5w.variableInfo.Value{1} = 1500;
    app.Runner.Sources(key5w) = srcV5w;
    app.autoFigurePreview();
    axV5w = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    newV5w = strjoin(string(axV5w.XLabel.String), " ");
    check(ismember("Dataset variables", topsV5w) && contains(textV5w, "{probeDepth}") && contains(textV5w, "Probe Depth (um)") ...
        && contains(textV5w, "(now: 1234)") && string(FE.panelXLabel.Value) == "Depth {probeDepth}" ...
        && gotV5w == "Depth 1234" && newV5w == "Depth 1500", ...
        sprintf(['the {x} menu lists the dataset variables ("%s"); {probeDepth} picked prints the dataset''s value ' ...
        '("%s"), and its new value once edited ("%s")'], textV5w, gotV5w, newV5w));
    clear restoreV5w
    % the Export tab: a {x} button beside the figure Folder and File names and the report's Title and Folder; its
    % menu the pattern's tokens (figureFileTokens) with their values now, the one picked added as the pattern takes it
    XC5w = app.ExportControls;
    RC5w = app.ReportControls;
    ex5w = {XC5w.varButton.Folder, XC5w.Folder; XC5w.varButton.FilenamePattern, XC5w.FilenamePattern; ...
        RC5w.varButton.Title, RC5w.Title; RC5w.varButton.Folder, RC5w.Folder};
    check(all(cellfun(@(b, f) isvalid(b) && string(b.Text) == "{x}" && isequal(b.UserData, f), ex5w(:, 1), ex5w(:, 2))), ...
        'a {x} button beside the Export tab''s figure Folder and File names, and the report''s Title and Folder');
    keep5w = {XC5w.Folder.Value, XC5w.FilenamePattern.Value, RC5w.Title.Value};
    XC5w.FilenamePattern.Value = '{Name}';
    app.onConfigChanged("export");
    bf5w = XC5w.varButton.FilenamePattern;
    bf5w.ButtonPushedFcn(bf5w, []);
    cmF5w = getappdata(bf5w, 'LabelVariableMenu');
    TO5w = app.FigureObservations;
    i5w = app.FigureObservationDropDown.Value;
    unit5w = figureOutputName("{Unit}", app.Runner.Names(app.ActiveIdx), app.Config.Figures(1), TO5w(i5w, :), i5w, height(TO5w));
    plot5w = regexprep(app.Config.Figures(1).id, '[^\w\-\.]', '_');
    tagsF5w = string(get(cmF5w.Children, 'Tag'));
    itemU5w = findobj(cmF5w, 'Tag', 'Unit');
    itemP5w = findobj(cmF5w, 'Tag', 'Plot');
    check(isempty(setxor(tagsF5w, figureFileTokens("file").Name)) && isscalar(itemU5w) && isscalar(itemP5w) ...
        && contains(string(itemU5w.Text), "(now: " + unit5w + ")") && contains(string(itemP5w.Text), "(now: " + plot5w + ")"), ...
        sprintf('the File names'' {x} menu lists its tokens, no topics and no list item, with their values on the figure and observation picked (%s)', ...
        strjoin(tagsF5w, ", ")));
    pickLabelVariable(bf5w, "Plot");
    check(string(XC5w.FilenamePattern.Value) == "{Name}_{Plot}" && app.Config.Export.FilenamePattern == "{Name}_{Plot}", ...
        sprintf('a token picked is added to the file names after a _ ("%s")', string(XC5w.FilenamePattern.Value)));
    XC5w.Folder.Value = char("{OutputRoot}" + filesep + "analysis");
    app.onConfigChanged("export");
    bd5w = XC5w.varButton.Folder;
    bd5w.ButtonPushedFcn(bd5w, []);
    itemO5w = string(get(findobj(getappdata(bd5w, 'LabelVariableMenu'), 'Tag', 'OutputFolder'), 'Text'));   % read now: the next press makes the menu again
    folder5w = app.Runner.datasetFolder(app.ActiveIdx);
    pickLabelVariable(bd5w, "OutputFolder");
    bd5w.ButtonPushedFcn(bd5w, []);
    pickLabelVariable(bd5w, "Name");
    want5w = "{OutputFolder}" + filesep + "analysis" + filesep + "{Name}";
    gotFolder5w = string(XC5w.Folder.Value);
    XC5w.Folder.Value = char(fullfile(tempdir, "x5w"));
    bd5w.ButtonPushedFcn(bd5w, []);
    pickLabelVariable(bd5w, "OutputRoot");
    check(isscalar(itemO5w) && contains(itemO5w, "(now: " + folder5w + ")") && gotFolder5w == want5w ...
        && string(XC5w.Folder.Value) == "{OutputRoot}" && app.Config.Export.Folder == "{OutputRoot}", ...
        sprintf(['the Folder''s {x}: {OutputFolder} (now: the active dataset''s) in place of {OutputRoot} at the start, ' ...
        '{Name} a subfolder at the end ("%s"), a whole folder in place of a full path ("%s")'], gotFolder5w, string(XC5w.Folder.Value)));
    RC5w.Title.Value = '{Name}';
    app.onConfigChanged("export");
    bt5w = RC5w.varButton.Title;
    bt5w.ButtonPushedFcn(bt5w, []);
    itemN5w = findobj(getappdata(bt5w, 'LabelVariableMenu'), 'Tag', 'Name');
    pickLabelVariable(bt5w, "Date");
    check(isscalar(itemN5w) && (app.Config.Name == "" || contains(string(itemN5w.Text), "(now: " + app.Config.Name + ")")) ...
        && string(RC5w.Title.Value) == "{Name} {Date}" && app.Config.Report.Title == "{Name} {Date}", ...
        sprintf('the report Title''s {x}: {Name} the config''s name, a token added after a space ("%s")', string(RC5w.Title.Value)));
    XC5w.Folder.Value = keep5w{1};
    XC5w.FilenamePattern.Value = keep5w{2};
    RC5w.Title.Value = keep5w{3};
    app.onConfigChanged("export");
    noFigures();
    clear restore5w
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5x", "the preview's badge says Drawn only for a drawing of the figure as it is now: an edit or another dataset while it computes (Auto off), a remembered look undone or remembered in a window, the Export tab's page, a pick and an edit while a run goes; Open in window and Export preview compute such a drawing again")
    noFigures();
    exported();   % a run's report folder (its run record goes there)
    wasCapture5x = AppDialog.capture(true);
    captureBack5x = onCleanup(@() AppDialog.capture(wasCapture5x)); %#ok<NASGU> a run's warnings alert, if any, is read, not shown
    app.selectTab(app.TabFigures);
    app.selectDataset(kF1);
    app.FigureAutoSlider.Value = 1;   % drawn at once as it is added
    restore5x = onCleanup(@() resetAutoLimit(app));
    app.onAddFigure("rasterPsth");
    k5x = app.SelectedFigure;
    id5x = app.Config.Figures(k5x).id;
    lookOf5x = @(k) app.FigureTreeMarks.look([app.FigureTreeMarks.nodes.NodeData] == k);   % the tree's mark of figure K's preview (figureViewFresh)
    app.refreshFigurePreview(Force=true);
    check(app.FigurePreviewState == "drawn" && lookOf5x(k5x) == "fresh", 'a raster over a PSTH, drawn: Drawn, the tree plain');

    % Auto off: an edit made while the preview computes (from a timer, as the runner's polls let it in) leaves the
    % preview that finishes Out of date, its key not the figure's
    app.FigureAutoSlider.Value = 0;
    setappdata(groot, 'previewProbe', false);
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringPreview(t, app, @(a) typeTitle(a, "Typed while computing")));
    start(tm);
    app.refreshFigurePreview(Force=true);
    stop(tm); delete(tm);
    typed5x = getappdata(groot, 'previewProbe');
    check(typed5x && app.Config.Figures(k5x).title == "Typed while computing" && app.FigurePreviewState == "stale" ...
        && string(app.FigurePreviewBadge.Text.Text) == "Out of date" && lookOf5x(k5x) == "stale" && ~contains(figTitle(), "Typed while computing"), ...
        sprintf(['Auto off: a title typed while the preview computes leaves the preview that finishes Out of date (the tree too), ' ...
        'drawn without the title (typed: %d; badge %s)'], typed5x, app.FigurePreviewState));
    app.refreshFigurePreview(Force=true);
    dsA5x = previewResult(app, "dataset");
    check(app.FigurePreviewState == "drawn" && contains(figTitle(), "Typed while computing") && lookOf5x(k5x) == "fresh", ...
        'Preview then draws it with the title: Drawn');
    % another dataset picked while it computes: the drawing of the one before is Out of date; Open in window computes the new one
    setappdata(groot, 'previewProbe', false);
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringPreview(t, app, @(a) a.selectDataset(kF2)));
    start(tm);
    app.refreshFigurePreview(Force=true);
    stop(tm); delete(tm);
    moved5x = getappdata(groot, 'previewProbe');
    rmappdata(groot, 'previewProbe');
    check(moved5x && app.ActiveIdx == kF2 && app.FigurePreviewState == "stale" && previewResult(app, "dataset") == dsA5x, ...
        sprintf('Auto off: another dataset picked while the preview computes: the preview of the first one is Out of date when drawn (picked: %d; %s)', ...
        moved5x, app.FigurePreviewState));
    h5x = app.onOpenFigureWindow();
    dsB5x = previewResult(app, "dataset");
    check(~isempty(h5x) && isgraphics(h5x, 'figure') && dsB5x ~= dsA5x && contains(string(h5x.Name), "(" + dsB5x + ")") && app.FigurePreviewState == "drawn", ...
        sprintf('Open in window computes the Out of date drawing again first: the window is the active dataset''s (%s), not the drawing''s (%s)', dsB5x, dsA5x));
    if isgraphics(h5x); delete(h5x); end
    app.selectDataset(kF1);
    app.refreshFigurePreview(Force=true);

    % a look remembered for the figure in the preview's editor (its OK: the rules kept, then the preview drawn with
    % them) stays Drawn; undone, the drawing still shows the look: Out of date (Auto off)
    ctx5x = getappdata(app.FigurePreviewPanel, PlotAesthetics.ContextKey);
    look5x = struct('role', "rateFill", 'group', "", 'property', "FaceAlpha", 'value', 0.4);
    ctx5x.onRemember(look5x);
    ctx5x.redraw(look5x);
    app.setFigurePreviewState(app.FigurePreviewState);   % the tree's marks made again now (markFigureTree): nothing since the remember did
    remembered5x = app.FigurePreviewState == "drawn" && lookOf5x(k5x) == "fresh" && isscalar(app.Config.Figures(k5x).aesthetics) ...
        && isstruct(app.FigurePreviewDrawn) && isequaln(app.FigurePreviewDrawn.figure.aesthetics, app.Config.Figures(k5x).aesthetics);   % the drawing's key holds the look
    app.onUndoRedo("undo");
    check(remembered5x && isempty(app.Config.Figures(k5x).aesthetics) && app.FigurePreviewState == "stale" ...
        && string(app.FigurePreviewBadge.Text.Text) == "Out of date" && lookOf5x(k5x) == "stale", ...
        sprintf(['a look remembered in the preview''s editor leaves it Drawn, the drawing''s key holding the look and the tree, ' ...
        'marked again, plain (%d); Undo Remember looks with Auto off: ' ...
        'the drawing, which shows the look, is Out of date (%s)'], remembered5x, app.FigurePreviewState));
    % ... remembered in an Open in window figure's editor, which draws the window only: the preview follows as after an edit
    app.refreshFigurePreview(Force=true);
    hw5x = app.onOpenFigureWindow();
    cw5x = getappdata(hw5x, PlotAesthetics.ContextKey);
    cw5x.onRemember(look5x);
    cw5x.redraw(look5x);
    check(isscalar(app.Config.Figures(k5x).aesthetics) && app.FigurePreviewState == "stale" && lookOf5x(k5x) == "stale", ...
        sprintf('a look remembered in an Open in window figure''s editor: the preview, not drawn with it, is Out of date with Auto off (%s)', app.FigurePreviewState));
    if isgraphics(hw5x); delete(hw5x); end
    app.onUndoRedo("undo");

    % the Export tab's page: the preview drawn again on it from what it holds (nothing computed), the other figure's
    % kept preview, laid out on the old page, out of date, and drawn again from the cache (no busy card) when shown
    app.FigureAutoSlider.Value = 1;
    app.onAddFigure("psth");
    kB5x = app.SelectedFigure;
    bDrawn5x = app.FigurePreviewState == "drawn";
    app.onFigureSelected(k5x);
    app.refreshFigurePreview(Force=true);
    app.FigurePreviewResult.marker = 1;   % computeFigure's result has none: it is still there when nothing was computed again
    scale0 = previewDrawScale(app.FigurePreviewPanel);
    busy5x = app.FigurePreviewBusyCount;
    XC5x = app.ExportControls;
    X05x = [XC5x.Width.Value XC5x.Height.Value];
    XC5x.Width.Value = 1.5 * X05x(1);
    XC5x.Height.Value = 1.5 * X05x(2);   % the same shape, a larger page: the preview the same size, its drawing smaller
    app.onConfigChanged("export");
    wantScale = @(k) min(max(app.FigurePreviewPanel.InnerPosition(3) / (pageWidthCm(app, k) / 2.54 * 96), 0.35), 3);   % previewScale's
    scaleA = previewDrawScale(app.FigurePreviewPanel);
    wantA = wantScale(k5x);
    check(bDrawn5x && app.FigurePreviewState == "drawn" && isfield(app.FigurePreviewResult, 'marker') && app.FigurePreviewBusyCount == busy5x ...
        && abs(scaleA - wantA) < 1e-6 && abs(scaleA - scale0) > 1e-3 && lookOf5x(k5x) == "fresh" && lookOf5x(kB5x) == "stale", ...
        sprintf(['a larger Export tab page: the preview drawn again at its new scale (%.3g, was %.3g; previewScale %.3g), nothing computed, ' ...
        'Drawn; the other figure''s kept preview out of date in the tree (%s)'], scaleA, scale0, wantA, lookOf5x(kB5x)));
    app.FigureAutoSlider.Value = 0;   % (not Auto's: a drawing current but for its page is drawn again from what it holds)
    app.onFigureSelected(kB5x);
    scaleB = previewDrawScale(app.FigurePreviewPanel);
    wantB = wantScale(kB5x);
    check(app.FigurePreviewState == "drawn" && app.FigurePreviewBusyCount == busy5x && abs(scaleB - wantB) < 1e-6 && lookOf5x(kB5x) == "fresh", ...
        sprintf(['shown again (Auto off), that figure is drawn again on the new page from what it holds, nothing computed, ' ...
        'no busy card: Drawn (scale %.3g; previewScale %.3g)'], scaleB, wantB));
    app.FigureAutoSlider.Value = 1;
    XC5x.Width.Value = X05x(1);
    XC5x.Height.Value = X05x(2);
    app.onConfigChanged("export");
    app.onFigureSelected(k5x);

    % a run: an observation picked while it goes draws nothing, and the drawing of the one before says Out of date;
    % Export preview then computes the observation picked first, so the file named for it holds it
    app.FigureAutoSlider.Value = 0;
    app.refreshFigurePreview(Force=true);
    T5x = app.FigureObservations;
    i05x = app.FigureObservationDropDown.Value;
    i15x = 1 + mod(i05x, height(T5x));   % another observation
    setappdata(groot, 'runProbe', "");
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringRun(t, app, @(a) pickObservation(a, i15x)));
    start(tm);
    R5x = app.onRunExport(Figures=id5x, SessionFigures=string.empty(1, 0), Datasets=kF1, Export=false, Report=false);
    stop(tm); delete(tm);
    pr5x = string(getappdata(groot, 'runProbe'));
    check(height(T5x) >= 2 && pr5x == "stale" && height(R5x) == 1 && ~app.Running && app.FigurePreviewState == "stale" ...
        && app.FigureObservationDropDown.Value == i15x && previewResult(app, "observation") == T5x.label(i05x), ...
        sprintf('an observation picked while a run goes: nothing computed, the drawing of the one before Out of date during the run and after (%s, %s)', ...
        pr5x, app.FigurePreviewState));
    app.ExportPreviewFolder = fullfile(root, 'export_preview_5x');
    files5x = app.onExportPreview();
    T5x = app.FigureObservations;
    w5x = app.ExportPreviewWindow;
    check(~isempty(files5x) && all(isfile(files5x)) && app.FigurePreviewState == "drawn" && previewResult(app, "observation") == T5x.label(i15x) ...
        && ~isempty(w5x) && isvalid(w5x) && contains(string(w5x.Name), T5x.label(i15x)), ...
        sprintf('Export preview of that drawing computes the observation picked first (%s): the files named for it hold it', T5x.label(i15x)));
    if ~isempty(w5x) && isvalid(w5x); delete(w5x); end
    % an edit while a run goes, Auto on (a look: not set on the drawing in place): nothing computed, Out of date
    app.FigureAutoSlider.Value = 1;
    pid5x = app.Config.Figures(k5x).panels(end).id;
    setappdata(groot, 'runProbe', "");
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringRun(t, app, ...
        @(a) a.onFigureAxisEdited(id5x, pid5x, struct('ySide', "right"))));
    start(tm);
    app.onRunExport(Figures=id5x, SessionFigures=string.empty(1, 0), Datasets=kF1, Export=false, Report=false);
    stop(tm); delete(tm);
    pr5x = string(getappdata(groot, 'runProbe'));
    rmappdata(groot, 'runProbe');
    check(pr5x == "stale" && app.FigurePreviewState == "stale" && app.Config.Figures(k5x).panels(end).ySide == "right", ...
        sprintf('Auto on: a y axis moved right while a run goes computes nothing and leaves the drawing Out of date (%s, %s)', pr5x, app.FigurePreviewState));
    noFigures();
    clear restore5x captureBack5x
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5y", "stuck or broken states: an interrupted preview, Run and Scan while one computes, Close (a failing step, during a run), a Max groups above 100, a config that cannot be shown, the arrows after a click elsewhere, the notepad after a re-scan, Apply last change after Up / Down, the Shift+click selection after another figure comes")
    noFigures();
    exported();
    wasCapture5y = AppDialog.capture(true);
    captureBack5y = onCleanup(@() AppDialog.capture(wasCapture5y)); %#ok<NASGU> a run's warnings alert, if any, is read, not shown
    app.selectTab(app.TabFigures);
    app.selectDataset(kF1);
    app.FigureAutoSlider.Value = 1;
    restore5y = onCleanup(@() resetAutoLimit(app));
    app.onAddFigure("rasterPsth");
    k5y = app.SelectedFigure;
    id5y = app.Config.Figures(k5y).id;
    app.refreshFigurePreview(Force=true);
    rn5y = app.Runner;

    % C1, the real cleanup sites: each preview makes an onCleanup (previewInterrupted) before its state becomes computing
    % or drawing and keeps it to its end, after the tail, so it runs on every return. After a preview that finished it
    % must change nothing: Drawn, the drawing in the panel, the result kept, the polls off, no cancel in the Log. A
    % figure, a figure on the probe (whose cleanup once ran before the tail and wiped the drawing), a figure across
    % sessions and the redraw of its kept figure (drawSessionEntry). Auto off: only Preview computes here.
    nCanceled5y = @() nnz(contains(string(app.LogArea.Value), "figure preview canceled"));
    c05y = nCanceled5y();
    app.FigureAutoSlider.Value = 0;
    app.refreshFigurePreview(Force=true);
    check(app.FigurePreviewState == "drawn" && ~isempty(figAxes()) && isstruct(app.FigurePreviewResult) && isempty(rn5y.PollFcn) ...
        && nCanceled5y() == c05y && string(app.FigurePreviewBadge.Text.Text) == "Drawn", ...
        sprintf('a figure previewed: the cleanup, run as the preview returns, changes nothing (%s)', app.FigurePreviewState));
    FE.pages.Value = "probe";
    app.onConfigChanged("figure", FE.pages);
    app.refreshFigureObservations(Force=true);
    app.refreshFigurePreview(Force=true);
    PF5y = app.FigurePreviewResult;
    tiles5y = findall(app.FigurePreviewPanel, 'Type', 'axes');
    tiles5y = tiles5y(arrayfun(@(a) isappdata(a, 'ProbeTile'), tiles5y));
    check(app.FigurePreviewState == "drawn" && isstruct(PF5y) && isfield(PF5y, 'kind') && string(PF5y.kind) == "probeFigure" ...
        && ~isempty(tiles5y) && isempty(rn5y.PollFcn) && nCanceled5y() == c05y && contains(string(app.FigurePreviewLabel.Text), " tile"), ...
        sprintf(['a figure on the probe previewed: the cleanup, run after the tail, changes nothing: Drawn, %d tile axes, the result ' ...
        'kept, no cancel in the Log ("%s")'], numel(tiles5y), string(app.FigurePreviewLabel.Text)));
    FE.pages.Value = "sessions";
    app.onConfigChanged("figure", FE.pages);
    idS5y = app.Config.Figures(k5y).id;
    app.refreshFigureObservations(Force=true);
    app.refreshFigurePreview(Force=true);
    sessionsKept5y = @() isstruct(app.FigureSessionResults) && isfield(app.FigureSessionResults, 'res') && ~isempty(app.FigureSessionResults.res);
    sesDrawn5y = app.FigurePreviewState == "drawn" && isstruct(app.FigurePreviewResult) && isfield(app.FigurePreviewResult, 'nSessions') ...
        && sessionsKept5y() && ~isempty(findall(app.FigurePreviewPanel, 'Type', 'axes')) && isempty(rn5y.PollFcn);
    app.onFigureSessionPicked();   % the "Figure:" drop-down's redraw of the kept figure (refreshFigurePreview Redraw: drawSessionEntry alone)
    check(sesDrawn5y && app.FigurePreviewState == "drawn" && sessionsKept5y() && ~isempty(findall(app.FigurePreviewPanel, 'Type', 'axes')), ...
        sprintf(['a figure across sessions previewed, then its kept figure drawn again: the cleanups (the compute''s, kept to ' ...
        'its end over the drawing, and the drawing''s) change nothing: Drawn, its kept figures kept (%d, %s)'], sesDrawn5y, app.FigurePreviewState));

    % C1, what the cleanup does on an interrupt. The suite cannot press Ctrl+C: it puts the app where an interrupt leaves it
    % and runs the check the cleanup runs (refreshFigurePreview Interrupted=ID). A figure across sessions caught drawing
    % (its kept figure, as drawSessionEntry draws it): Canceled, its kept figures and the "Figure:" drop-down let go
    app.setFigurePreviewState("drawing", Message="Drawing ...");
    app.refreshFigurePreview(Interrupted=idS5y, Sessions=true);
    check(app.FigurePreviewState == "canceled" && ~sessionsKept5y() && app.FigureSessionDropDown.Visible == "off" ...
        && string(app.FigurePreviewBadge.Text.Text) == "Canceled", ...
        sprintf('an interrupted drawing of a figure across sessions: Canceled, its kept figures forgotten (%s)', app.FigurePreviewState));
    FE.pages.Value = "each";
    app.onConfigChanged("figure", FE.pages);
    id5y = app.Config.Figures(k5y).id;
    app.FigureAutoSlider.Value = 1;
    app.refreshFigurePreview(Force=true);
    % a figure caught computing (the polls on), caught computing after the polls ended, caught drawing: Canceled each
    % time, the polls off, nothing kept; a preview that finished is left alone
    app.setFigurePreviewState("computing", Message="Computing ...");
    rn5y.PollFcn = @() drawnow("limitrate");
    app.refreshFigurePreview(Interrupted=id5y);
    check(app.FigurePreviewState == "canceled" && isempty(rn5y.PollFcn) && isempty(app.FigurePreviewResult) && isinf(app.FigurePreviewSeconds) ...
        && string(app.FigurePreviewBadge.Text.Text) == "Canceled", ...
        sprintf('an interrupted compute (polls on, state computing): Canceled, the polls off, nothing kept (%s)', app.FigurePreviewState));
    app.refreshFigurePreview(Force=true);
    app.refreshFigurePreview(Interrupted=id5y);   % a preview that finished is left alone (Drawn stays)
    drawn5y = app.FigurePreviewState == "drawn" && isstruct(app.FigurePreviewResult) && ~isempty(figAxes());
    rn5y.PollFcn = [];
    app.setFigurePreviewState("computing", Message="Computing ...");
    app.refreshFigurePreview(Interrupted=id5y);   % computing, the polls off: an interrupt after the compute returned, before the drawing
    afterCompute5y = app.FigurePreviewState == "canceled";
    app.refreshFigurePreview(Force=true);
    app.setFigurePreviewState("drawing", Message="Drawing ...");
    app.refreshFigurePreview(Interrupted=id5y);
    check(drawn5y && afterCompute5y && app.FigurePreviewState == "canceled" && isempty(app.FigurePreviewResult), ...
        sprintf(['the check acts only while the state is computing or drawing, that is, when neither the tail nor the catch ran: ' ...
        'a Drawn preview stays (%d), an interrupt between the compute and the drawing (%d) or while it draws is Canceled'], drawn5y, afterCompute5y));

    % C2: Run and Scan are refused while a preview computes, as Test report and Generate are
    app.refreshFigurePreview(Force=true);
    app.setFigurePreviewState("computing", Message="Computing ...");   % (as a compute leaves it while its polls let a click in)
    rn5y.PollFcn = @() drawnow("limitrate");
    R5y = app.onRunExport(Figures=id5y, SessionFigures=string.empty(1, 0), Datasets=kF1, Export=false, Report=false);
    msgRun5y = string(app.StatusBar.Text);
    app.onScan();
    msgScan5y = string(app.StatusBar.Text);
    check(isempty(R5y) && ~app.Running && contains(msgRun5y, "A preview is computing") && contains(msgScan5y, "A preview is computing") ...
        && rn5y == app.Runner, 'Run and Scan while a preview computes: nothing started, the status bar says so, the runner is the same');
    app.refreshFigurePreview(Interrupted=id5y);
    app.refreshFigurePreview(Force=true);

    % C5: Max groups above 100 shows as it is (no clamping, no error); a config a control cannot show leaves nothing half applied
    cfg5y = app.gatherConfig();
    cfg5y.Defaults.Selection.maxGroups = 150;
    app.applyConfig(cfg5y);
    check(app.AlignControls.MaxGroups.Value == 150 && app.Config.Defaults.Selection.maxGroups == 150 ...
        && app.gatherConfig().Defaults.Selection.maxGroups == 150, 'Max groups 150 (above the old limit of 100) is shown, kept in the config and gathered unchanged');
    cfg5y.Defaults.Selection.maxGroups = 100;
    app.applyConfig(cfg5y);
    bad5y = cfg5y;
    bad5y.Name = cfg5y.Name + " (other)";
    bad5y.Defaults.EventRef.n = 0;   % a control that cannot show it (its Limits start at 1)
    before5y = app.Config;
    threw5y = false;
    try
        app.applyConfig(bad5y);
    catch
        threw5y = true;
    end
    check(threw5y && string(app.ConfigNameField.Value) == before5y.Name && app.Config.Name == before5y.Name ...
        && app.Config.Defaults.EventRef.n == before5y.Defaults.EventRef.n && app.AlignControls.N.Value == before5y.Defaults.EventRef.n ...
        && isequaln(app.gatherConfig().Defaults, before5y.Defaults), ...
        sprintf('a config whose control throws (threw: %d): the config and the controls stay as they were, not half the other config', threw5y));
    % ... and the undo history and the kept previews with them: an edit of the figures (Action=) that cannot be shown leaves
    % no step to undo; a config opened (MarkSaved) that cannot be shown neither clears the history nor drops the drawings
    app.refreshFigurePreview(Force=true);
    nUndo5y = numel(app.FigureHistory.Undo);
    undoText5y = string(app.UndoMenu.Text);
    badA5y = bad5y;
    badA5y.Figures(k5y).title = "an edit that cannot be shown";   % the figures differ: the Action records a step first
    try
        app.applyConfig(badA5y, Action="Add figure");
    catch
    end
    stepGone5y = numel(app.FigureHistory.Undo) == nUndo5y && string(app.UndoMenu.Text) == undoText5y ...
        && app.Config.Figures(k5y).title == before5y.Figures(k5y).title;
    panel5y = app.FigurePreviewPanel;
    state5y = app.FigurePreviewState;
    try
        app.applyConfig(bad5y, MarkSaved=true);
    catch
    end
    check(nUndo5y >= 1 && stepGone5y && numel(app.FigureHistory.Undo) == nUndo5y && string(app.UndoMenu.Text) == undoText5y ...
        && isvalid(panel5y) && app.FigurePreviewPanel == panel5y && app.FigurePreviewState == state5y && state5y == "drawn" ...
        && isstruct(app.FigurePreviewResult) && ~isempty(figAxes()) && app.Config.Name == before5y.Name, ...
        sprintf(['an edit of the figures that cannot be shown leaves no undo step (%d), and a config opened that cannot be shown keeps ' ...
        'the %d undo step(s) and the drawing in its container (%s)'], stepGone5y, nUndo5y, app.FigurePreviewState));

    % C6: the arrow keys are Arrange's only while the last click was in the preview; a click in a field or the tree gives them back
    % (what a real click sets is not checked here: whether a click on a field, a spinner or a button of a uifigure sets the
    % window's CurrentObject is a manual check; the suite sets CurrentObject itself, and says SKIP when it cannot)
    pressed5y = @(k) struct('Key', k, 'Modifier', {{}}, 'Character', '');
    canSet5y = true;
    try
        app.Fig.CurrentObject = app.FigurePreviewPanel;   % the last click in the preview (the overlay is in its container)
        inPreview5y = isequal(app.Fig.CurrentObject, app.FigurePreviewPanel);
        app.Fig.CurrentObject = app.ConfigNameField;      % a click in a field since
        canSet5y = inPreview5y && isequal(app.Fig.CurrentObject, app.ConfigNameField);
    catch
        canSet5y = false;
    end
    if canSet5y
        app.Fig.CurrentObject = app.FigurePreviewPanel;
        app.FigureArrangeFocus = true;
        app.onKeyPress(pressed5y('leftarrow'));
        stays5y = app.FigureArrangeFocus;
        app.Fig.CurrentObject = app.ConfigNameField;
        app.FigureArrangeFocus = true;
        app.onKeyPress(pressed5y('leftarrow'));
        check(stays5y && ~app.FigureArrangeFocus, ['an arrow key after a click in a field (the window''s CurrentObject): the arrows ' ...
            'are the field''s, Arrange''s focus is cleared; with the preview clicked last, it stays']);
    else
        fprintf('  SKIP: the window''s CurrentObject cannot be set here: the arrow keys after a click in the preview or in a field are not checked\n');
    end
    app.FigureArrangeFocus = true;
    app.onFigureTreeSelected(app.FiguresTree.SelectedNodes);
    check(~app.FigureArrangeFocus, 'a click in the figure tree takes the arrow keys back from Arrange');
    try app.Fig.CurrentObject = []; catch; end

    % C7: the notepad open across a re-scan writes through the object the app uses, so neither note is dropped
    app.selectDataset(kF2);
    app.onNoteButton("dataset");
    pad5y = app.NotePadWindow;
    app.NotePadFollows = "";   % it stays on this dataset's note when the scan makes another dataset active (the case that kept the old object)
    pad5y.setText("typed in the pad before the scan");   % not written yet: the scan writes it first
    app.onScan();
    notes5y = app.Notes(kF2);
    rebound5y = pad5y.Item.notes == notes5y && notes5y.note("dataset") == "typed in the pad before the scan";
    notes5y.setNote("channel", 3, "from the app");
    pad5y.setText("pad again");
    pad5y.save();
    J5y = jsondecode(fileread(notes5y.File));
    again5y = DatasetNotes(app.Runner.Outputs(kF2));   % the file as another reader finds it
    check(rebound5y && again5y.note("dataset") == "pad again" && again5y.note("channel", 3) == "from the app" && notes5y.note("dataset") == "pad again", ...
        sprintf('after a re-scan the notepad writes through the app''s DatasetNotes: the pad''s note and the app''s channel note are both in the file (%s)', string(J5y.schema)));
    pad5y.setText("");
    pad5y.save();
    notes5y.setNote("channel", 3, "");
    delete(pad5y);

    % C8: Apply last change after Up / Down offers nothing: the figure moved is compared with itself
    app.onAddFigure("psth");
    app.onAddFigure("rasterPsth");
    app.onFigureSelected(1);
    idMoved5y = app.Config.Figures(1).id;
    app.onMoveFigure(1);
    moved5y = app.Config.Figures(2).id == idMoved5y;
    app.onApplyToFigures(Ticked=string.empty(1, 0));
    msgMove5y = string(app.StatusBar.Text);
    check(moved5y && contains(msgMove5y, "stays with its figure"), ...
        sprintf('Apply last change after Move figure down: nothing to give the others ("%s")', msgMove5y));
    app.onUndoRedo("undo");
    check(app.Config.Figures(1).id == idMoved5y, 'Undo of the move puts the figure back');
    noFigures();

    % C9: the panels Shift+click added belong to the figure shown: another figure with the same panel ids does not inherit them
    app.onAddFigure("rasterPsth");
    app.onDuplicateFigure();   % two figures with the same panel ids
    app.onFigureSelected(1);
    pids5y = [app.Config.Figures(1).panels.id];
    app.FigurePanelExtra = pids5y(end);
    app.onRemoveFigure();   % the copy takes its place
    afterRemove5y = isempty(app.FigurePanelExtra);
    app.FigurePanelExtra = pids5y(end);
    app.onUndoRedo("undo");   % the removed figure comes back
    afterUndo5y = isempty(app.FigurePanelExtra);
    app.FigurePanelExtra = pids5y(end);
    app.onUndoRedo("redo");
    afterRedo5y = isempty(app.FigurePanelExtra);
    app.FigurePanelExtra = pids5y(end);
    app.applyConfig(app.gatherConfig(), MarkSaved=true);   % a config opened
    check(numel(pids5y) >= 2 && afterRemove5y && afterUndo5y && afterRedo5y && isempty(app.FigurePanelExtra), ...
        sprintf('the Shift+click selection is let go after Remove (%d), Undo (%d), Redo (%d) and a config opened', afterRemove5y, afterUndo5y, afterRedo5y));
    noFigures();

    % C3: a Close that meets a failing step (the preferences cannot be saved) still closes the window; a Save whose preferences
    % cannot be written still saves. The fault: a control the preferences read is deleted. (Cancel and a failing Save before the
    % hide reset Closing in an onCleanup; the suite cannot make confirmDiscard throw without its question.)
    appC = EphysFigGenApp(F.proj, Datasets=app.Runner.Keys(kF1));
    closeC = onCleanup(@() closeApp(appC)); %#ok<NASGU>
    appC.onSaveConfigAs(string(fullfile(root, 'close_5y.json')));
    delete(appC.FigureAutoSlider);
    ws5y = warning('off', 'EphysFigGenApp:SavePrefsFailed');
    lastwarn('');
    okSave5y = appC.onSaveConfig();
    saveWarned5y = ~isempty(lastwarn);
    appC.onClose();
    warning(ws5y);
    check(okSave5y && saveWarned5y && ~isvalid(appC.Fig) && ~appC.Closing, ...
        'preferences that cannot be written: Save still saves (a warning), and Close, whose step fails, still deletes the window');

    % C4: Close during a run: the run is canceled and goes on to its end with the window hidden, its progress writes nothing to
    % controls, and the window closes then; a window deleted during a run does not stop the run or its report
    appD = EphysFigGenApp(F.proj, Datasets=app.Runner.Keys(kF1));
    closeD = onCleanup(@() closeApp(appD)); %#ok<NASGU>
    appD.onAddFigure("rasterPsth");
    idD5y = appD.Config.Figures(appD.SelectedFigure).id;
    appD.onSaveConfigAs(string(fullfile(root, 'close_5y_run.json')));   % saved: Close asks nothing
    kD5y = find(appD.Runner.Names == F.names(1));
    setappdata(groot, 'runProbe', "");
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringRun(t, appD, @(a) a.onClose()));
    start(tm);
    RD5y = appD.onRunExport(Figures=idD5y, SessionFigures=string.empty(1, 0), Datasets=kD5y, Export=false, Report=false);
    stop(tm); delete(tm);
    check(istable(RD5y) && ~isvalid(appD.Fig) && ~appD.Running && ~appD.CloseWhenRunEnds, ...
        'Close during a run: the run ended without an error and the window was closed then (not deleted under the run)');
    appE = EphysFigGenApp(F.proj, Datasets=app.Runner.Keys(kF1));
    closeE = onCleanup(@() closeApp(appE)); %#ok<NASGU>
    appE.onAddFigure("rasterPsth");
    idE5y = appE.Config.Figures(appE.SelectedFigure).id;
    appE.ReportControls.Folder.Value = fullfile(root, 'report_5y');
    appE.onConfigChanged("export");
    kE5y = find(appE.Runner.Names == F.names(1));
    tm = timer('ExecutionMode', 'fixedRate', 'Period', 0.005, 'TimerFcn', @(t, ~) duringRun(t, appE, @(a) delete(a.Fig)));
    start(tm);
    threwE5y = false;
    whyE5y = "";
    try
        appE.onRunExport(Figures=idE5y, SessionFigures=string.empty(1, 0), Datasets=kE5y, Export=false, Report=true);
    catch ME5y
        threwE5y = true;
        whyE5y = string(ME5y.identifier) + ": " + string(ME5y.message);
        if ~isempty(ME5y.stack); whyE5y = whyE5y + " (at " + string(ME5y.stack(1).name) + " line " + ME5y.stack(1).line + ")"; end
    end
    stop(tm); delete(tm);
    rep5y = appE.Runner.ReportFiles;
    if isappdata(groot, 'runProbe'); rmappdata(groot, 'runProbe'); end
    check(~threwE5y && ~appE.Running && ~isempty(rep5y) && all(isfile(rep5y)), ...
        sprintf('the window deleted during a run: the progress callback writes nothing to it, the run ends and its report is written (threw %d %s, %d report file(s))', threwE5y, whyE5y, numel(rep5y)));
    clear restore5y captureBack5y
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("5z", "the command line (app.Plots): figures, panels and parts as objects; a look set at once, redrawn with nothing computed; a panel's look, a figure's; settings; Immediate off, apply, discard; Undo")
    noFigures();
    app.selectTab(app.TabFigures);
    app.FigureAutoSlider.Value = 0;   % Auto off: a look alone is still drawn at once, from the result the preview holds
    app.onAddFigure("rasterPsth");
    app.refreshFigurePreview(Force=true);
    fid = app.Config.Figures(1).id;
    p = app.Plots;
    cur5z = EphysFigGenApp.current();
    nApps5z = nnz(arrayfun(@(w) isappdata(w, 'EphysFigGenApp'), findall(groot, '-depth', 1, 'Type', 'figure')));
    f = p.Figure(fid);
    pn = f.Panel("psth_1");
    check(isa(p, 'PlotConsole') && isscalar(cur5z) && isa(cur5z, 'EphysFigGenApp') && (nApps5z > 1 || cur5z == app) ...
        && isequal(getappdata(app.Fig, 'EphysFigGenApp'), app) && isequal(p.Figures, app.Config.figureIds()) && p.Immediate == "on" ...
        && height(p.Pending) == 0 && isa(f, 'PlotFigureNode') && f.Id == fid && f.Index == 1 && p.Figure(1).Id == fid && p.Figure().Id == fid ...
        && isequal(f.Panels, ["raster_1" "psth_1"]) && isa(pn, 'PlotPanelNode') && pn.Id == "psth_1" && pn.Type == "psth" && pn.Index == 2 ...
        && p.Figure(fid).Panel(1).Id == "raster_1", ...
        'app.Plots is the console (EphysFigGenApp.current() finds the app); Figure by id, number or none (the one shown), Panel by id or number');
    check(strcmp(errorId5z(@() p.Figure("no such figure")), 'PlotConsole:NoFigure') && strcmp(errorId5z(@() p.Figure(7)), 'PlotConsole:NoFigure') ...
        && strcmp(errorId5z(@() f.Panel("nope")), 'PlotConsole:NoPanel') && strcmp(errorId5z(@() f.noSuchPart), 'PlotConsole:NoPart') ...
        && strcmp(errorId5z(@() pn.noSuchPart), 'PlotConsole:NoPart') && strcmp(errorId5z(@() p.nope), 'PlotConsole:NoSuchName') ...
        && strcmp(errorId5z(@() subsasgn(f, substruct('.', 'Id'), "x")), 'PlotConsole:ReadOnly') ...
        && strcmp(errorId5z(@() subsasgn(f, substruct('.', 'xlabel'), 3)), 'PlotConsole:ReadOnly'), ...
        'a figure, a panel or a part that is not there, and an assignment to what is read only, each raise their own error');
    T5z = f.Parts;
    Tp5z = pn.Parts;
    pt = pn.axes;
    P5z = pt.Properties;
    check(height(T5z) > 0 && isequal(string(T5z.Properties.VariableNames), ["Panel" "Part" "Group" "Type" "Label"]) ...
        && all(ismember(["raster_1" "psth_1"], T5z.Panel)) && height(Tp5z) > 0 && all(Tp5z.Panel == "psth_1") && ismember("axes", Tp5z.Part) ...
        && isa(pt, 'PlotPartNode') && pt.Role == "axes" && pt.Panel == "psth_1" && pt.Figure == fid && pt.Group == "" && pt.Label == "Axes" ...
        && isa(pn.Part("axes"), 'PlotPartNode') && all(ismember(["LineWidth" "FontSize" "Box" "XColor"], P5z.Property)) ...
        && all(P5z.Drawn ~= "") && all(P5z.Remembered == "") && isnumeric(pt.LineWidth) && isscalar(pt.LineWidth) ...
        && pn.AXES.Role == "axes" && isequal(pt.linewidth, pt.LineWidth), ...
        'Parts lists what the preview draws, by panel; a part is reached by its role (whatever the case) and lists its properties as drawn');
    txt5z = string(evalc('disp(p)')) + string(evalc('disp(f)')) + string(evalc('disp(pn)')) + string(evalc('disp(pt)'));
    check(contains(txt5z, fid) && contains(txt5z, "psth_1") && contains(txt5z, "Parts drawn") && contains(txt5z, "LineWidth") ...
        && contains(txt5z, "Immediate"), 'each object typed alone says what it holds: the figures, the panels, the parts drawn, the properties');

    % a look set at once: remembered for that panel, one undo step, the preview redrawn from what it holds
    lwR5z = drawn5z("raster_1", "rasterAxes", "LineWidth");
    app.FigurePreviewSeconds = 1234;   % a compute would set it
    pn.axes.LineWidth = 2.5;
    A5z = app.Config.Figures(1).aesthetics;
    check(isscalar(A5z) && A5z.role == "axes" && A5z.property == "LineWidth" && A5z.value == 2.5 && A5z.panel == "psth_1" && A5z.group == "" ...
        && isequal(app.Runner.Config.Figures(1).aesthetics, A5z) && app.FigurePreviewState == "drawn" && app.FigurePreviewSeconds == 1234 ...
        && isequal(drawn5z("psth_1", "axes", "LineWidth"), 2.5) && isequal(drawn5z("raster_1", "rasterAxes", "LineWidth"), lwR5z) ...
        && startsWith(app.FigureHistory.undoLabel(), "Command line: psth_1.axes.LineWidth") && startsWith(app.Fig.Name, "*") ...
        && startsWith(string(FE.looksText.Text), "1 remembered") && pn.axes.LineWidth == 2.5 && p.Figure(fid).Panel("psth_1").axes.LineWidth == 2.5 ...
        && height(f.Looks) == 1 && f.Looks.Panel == "psth_1" && height(pn.Looks) == 1 && pn.axes.Properties.Remembered(P5z.Property == "LineWidth") == "2.5", ...
        ['pn.axes.LineWidth = 2.5 is remembered with the figure for that panel, as one named undo step; the preview is drawn again at once ' ...
        'with Auto off, nothing computed, that panel''s axes alone changed; it reads back']);

    % a part of the whole figure, several properties as one change; then one panel's, then the figure's again
    both5z = ["ylabel" "zeroLine" "xlabel"];
    both5z = both5z(ismember(both5z, T5z.Part(T5z.Panel == "raster_1")) & ismember(both5z, T5z.Part(T5z.Panel == "psth_1")));
    ok5z = ~isempty(both5z);
    if ok5z
        role5z = both5z(1);
        prop5z = "FontSize";
        if role5z == "zeroLine"; prop5z = "LineWidth"; end
        fp = f.Part(role5z);
        fp.set(prop5z, 13, "Color", "red");
        A5z = app.Config.Figures(1).aesthetics;
        ok5z = numel(A5z) == 3 && all([A5z(2:3).panel] == "") && all([A5z(2:3).role] == role5z) && isequal(A5z(3).value, [1 0 0]) ...
            && app.FigureHistory.undoLabel() == "Command line: 2 changes" && isequal(drawn5z("raster_1", role5z, prop5z), 13) ...
            && isequal(drawn5z("psth_1", role5z, prop5z), 13) && isequal(drawn5z("psth_1", role5z, "Color"), [1 0 0]) ...
            && isequal(fp.Color, [1 0 0]) && isequal(fp.get(prop5z), 13) && app.FigurePreviewState == "drawn";
        pp = pn.Part(role5z);
        pp.set(prop5z, 9);
        one5z = numel(app.Config.Figures(1).aesthetics) == 4 && isequal(drawn5z("psth_1", role5z, prop5z), 9) ...
            && isequal(drawn5z("raster_1", role5z, prop5z), 13) && isequal(pp.get(prop5z), 9) && istable(fp.get(prop5z));
        fp.set(prop5z, 11);
        A5z = app.Config.Figures(1).aesthetics;
        ok5z = ok5z && one5z && numel(A5z) == 3 && nnz([A5z.role] == role5z & [A5z.property] == prop5z) == 1 ...
            && isequal(drawn5z("psth_1", role5z, prop5z), 11) && isequal(drawn5z("raster_1", role5z, prop5z), 11) && isequal(pp.get(prop5z), 11);
    end
    check(ok5z, sprintf(['a part named on the figure (%s) is that part in every panel: set(...) sets several properties as one change, ' ...
        'a color by name; the panel''s own look after it wins there alone (the figure''s part then reads as a table); the figure''s again replaces it'], ...
        strjoin(both5z(1:min(end, 1)))));

    % what is refused changes nothing; forgetting one look; Undo
    n5z = numel(app.Config.Figures(1).aesthetics);
    lastwarn('');
    check(strcmp(errorId5z(@() pn.axes.set("LineWidth", 500)), 'PlotAesthetics:BadValue') ...
        && strcmp(errorId5z(@() pn.axes.set("XColor", "plaid")), 'PlotAesthetics:BadValue') ...
        && strcmp(errorId5z(@() pn.axes.set("Wobble", 1)), 'PlotConsole:NoProperty') ...
        && strcmp(errorId5z(@() pn.axes.set("LineWidth")), 'PlotConsole:NoProperty') ...
        && strcmp(errorId5z(@() subsasgn(pn, substruct('.', 'Settings', '.', 'nope'), 1)), 'PlotConsole:NoSetting') ...
        && strcmp(errorId5z(@() subsasgn(pn, substruct('.', 'Settings', '.', 'id'), "x")), 'PlotConsole:NoSetting') ...
        && strcmp(errorId5z(@() subsasgn(pn, substruct('.', 'Settings'), struct())), 'PlotConsole:NoSetting') ...
        && strcmp(errorId5z(@() subsasgn(pn, substruct('.', 'Settings', '.', 'xSide'), "middle")), 'PlotConsole:Invalid') ...
        && numel(app.Config.Figures(1).aesthetics) == n5z && app.Config.Figures(1).panels(2).xSide == "bottom", ...
        ['a value a property does not take, a property the part does not have, a name that is no setting, a setting Settings leaves out ' ...
        'and one the config''s validate refuses are errors, and nothing changes']);
    pn.axes.LineWidth = [];
    gone5z = numel(app.Config.Figures(1).aesthetics) == n5z - 1 && height(pn.Looks) == 0 && app.FigurePreviewState == "drawn" ...
        && ~isequal(drawn5z("psth_1", "axes", "LineWidth"), 2.5);
    app.onUndoRedo("undo");
    back5z = numel(app.Config.Figures(1).aesthetics) == n5z && height(pn.Looks) == 1 && pn.axes.LineWidth == 2.5;
    pn.forget();
    f.forget();
    check(gone5z && back5z && isempty(app.Config.Figures(1).aesthetics) && height(f.Looks) == 0 ...
        && startsWith(string(FE.looksText.Text), "0 remembered") && FE.looksForget.Enable == "off", ...
        'pn.axes.LineWidth = [] forgets that look and the preview is drawn without it; Edit > Undo brings it back; forget() drops a panel''s, then the figure''s');

    % Immediate off: the changes are kept, read back as they will be, and made together by apply; discard; on again makes them
    before5z = app.Config.Figures(1);
    undo5z = app.FigureHistory.undoLabel();
    p.Immediate = false;
    pn.axes.FontSize = 7;
    f.Settings.title = "Unit card";
    pn.Settings.yLabel = "Rate (sp/s)";
    pn.Settings.rect(3) = 0.9;
    kept5z = isequaln(app.Config.Figures(1), before5z) && app.FigureHistory.undoLabel() == undo5z && p.Immediate == "off" ...
        && height(p.Pending) == 4 && all(p.Pending.Figure == fid) && pn.axes.FontSize == 7 && f.Settings.title == "Unit card" ...
        && pn.Settings.yLabel == "Rate (sp/s)" && pn.Settings.rect(3) == 0.9 && height(f.Looks) == 1;
    p.apply();
    fg5z = app.Config.Figures(1);
    made5z = height(p.Pending) == 0 && fg5z.title == "Unit card" && fg5z.panels(2).yLabel == "Rate (sp/s)" && fg5z.panels(2).rect(3) == 0.9 ...
        && isequal(fg5z.panels(2).rect([1 2 4]), before5z.panels(2).rect([1 2 4])) && isscalar(fg5z.aesthetics) && fg5z.aesthetics.value == 7 ...
        && app.FigureHistory.undoLabel() == "Command line: 4 changes" && string(FE.title.Value) == "Unit card";
    f.show();
    axP5z = findPanelAxes(app.FigurePreviewPanel, "psth_1");
    shown5z = app.FigurePreviewState == "drawn" && strjoin(string(axP5z.YLabel.String), " ") == "Rate (sp/s)" ...
        && isequal(drawn5z("psth_1", "axes", "FontSize"), 7);
    app.onUndoRedo("undo");
    undone5z = isequaln(app.Config.Figures(1), before5z);
    check(kept5z && made5z && shown5z && undone5z, ...
        ['Immediate = false keeps the changes (a look, a figure''s setting, a panel''s, a piece of one): the app has none of them, Pending lists ' ...
        'them, and they read back as they will be; apply() makes them as one undo step, the editor shows them and show() draws them; one Undo takes them all back']);
    pn.axes.FontSize = 8;
    dropped5z = height(p.Pending) == 1;
    p.discard();
    dropped5z = dropped5z && height(p.Pending) == 0 && isequaln(app.Config.Figures(1), before5z);
    pn.axes.FontSize = 8;
    p.Immediate = true;
    check(dropped5z && p.Immediate == "on" && height(p.Pending) == 0 && isscalar(app.Config.Figures(1).aesthetics) ...
        && app.Config.Figures(1).aesthetics.value == 8, 'discard() drops the changes kept; Immediate on again makes those kept');

    % a second figure, not shown: changed all the same, its kept preview marked; a figure removed says so
    app.onAddFigure("psth");
    id2 = app.Config.Figures(2).id;
    app.onFigureSelected(1);
    f2 = p.Figure(id2);
    warn5z = warning('off', 'PlotConsole:NotDrawn');
    f2.Panel(1).axes.Box = false;
    warning(warn5z);
    other5z = isscalar(app.Config.Figures(2).aesthetics) && app.Config.Figures(2).aesthetics.value == "off" && app.SelectedFigure == 1 ...
        && f2.Index == 2;
    % a figure that is off: validate only warns about it, the console refuses its invalid setting all the same
    f2.Settings.enabled = false;
    off5z = errorId5z(@() subsasgn(f2.Panel(1), substruct('.', 'Settings', '.', 'xSide'), "middle"));
    check(strcmp(off5z, 'PlotConsole:Invalid') && ~app.Config.Figures(2).enabled && app.Config.Figures(2).panels(1).xSide == "bottom", ...
        'a setting the config''s validate refuses is refused for a figure that is off too, and nothing changes');
    app.onFigureSelected(2);
    app.onRemoveFigure();
    check(other5z && strcmp(errorId5z(@() f2.Id), 'PlotConsole:Gone') && strcmp(errorId5z(@() f2.Panel(1)), 'PlotConsole:Gone') ...
        && contains(string(evalc('disp(f2)')), "no longer"), ...
        'a figure that is not shown is changed all the same (on / off from false); once it is removed, its object says it is gone');
    noFigures();
    app.Tabs.SelectedTab = app.TabData;
end

if S.sec("1j", "the CSD as a signal (a fixture and an app of its own, whose Signals step derived it): the datasets table's CSD column after AUX; Observe offers it as held, its points listed top of the probe first; a heat map of the CSD previewed (a row per point, top first, about 0, in µA/mm³); a following continuous layer; Downsample and Filter list it; Probe... off")
    % the plain project has none: its column is blank, and Observe marks the CSD as not in the dataset (5d.observe)
    check(ismember("CSD", string(app.DatasetsTable.ColumnName)) && all(app.DatasetsTable.Data.CSD == ""), ...
        'the datasets table has a CSD column, blank where the Signals step derived none');
    rootJ = string(root) + "_csd";
    cleanJ = onCleanup(@() removeRoot(rootJ)); %#ok<NASGU>
    FJ = makeAnalysisFixture(rootJ, Scenarios="clean", NumTrials=12, CSD=true, NumChannels=16);   % two shanks
    appJ = EphysFigGenApp(FJ.proj);
    closeJ = onCleanup(@() closeApp(appJ)); %#ok<NASGU>
    namesJ = string(appJ.DatasetsTable.ColumnName);
    TJ = appJ.DatasetsTable.Data;
    kCsd = find(namesJ == "CSD");
    check(isscalar(kCsd) && kCsd == find(namesJ == "AUX") + 1 && numel(namesJ) == width(TJ) ...
        && string(TJ.Properties.VariableNames{kCsd}) == "CSD" && all(TJ.CSD == "✓") && all(TJ.LFP == "✓") ...
        && TJ.Properties.VariableNames{end} == "Idx", ...
        'a project with the CSD: the CSD column right of AUX, ticked for its dataset; the hidden Idx still last');
    appJ.selectDataset(1);
    srcJ = appJ.Runner.source(1);
    [~, ~, mJ] = selectChannels(srcJ, "CSD");
    cfgJ = appJ.Config;
    cfgJ.Defaults.EventRef.line = "Stim";
    cfgJ.Defaults.Window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.4, 'stop', []);
    cfgJ = cfgJ.addFigure("heatmap", Id="csd_heat");
    cfgJ.Figures(end).panels.layers.source = "CSD";
    cfgJ = cfgJ.addFigure("continuous", Id="csd_cont");
    cfgJ.Figures(end).observe.data = "CSD";
    cfgJ.Figures(end).panels.layers.source = "CSD";   % following the observation: the observed point
    appJ.applyConfig(cfgJ);
    appJ.selectTab(appJ.TabFigures);
    kH = find([appJ.Config.Figures.id] == "csd_heat", 1);
    appJ.onFigureSelected(kH);
    appJ.refreshFigurePreview(Force=true);
    RJ = [];
    if isstruct(appJ.FigurePreviewResult); RJ = appJ.FigurePreviewResult.panels(1).layers(1).R; end
    imJ = findall(appJ.FigurePreviewPanel, 'Type', 'image');
    cbJ = findall(appJ.FigurePreviewPanel, 'Type', 'colorbar');
    [~, wantJ] = sortrows([mJ.shank -mJ.y mJ.channel]);   % a column per shank here: the points shank by shank, each from the top down
    [rowsJ, ticksJ, climJ] = deal(zeros(0, 1), strings(1, 0), [NaN NaN]);
    if isscalar(imJ) && isstruct(RJ)
        axJ = ancestor(imJ, 'axes');
        ticksJ = reshape(string(axJ.YTickLabel), 1, []);
        climJ = clim(axJ);
        CJ = double(imJ.CData);
        MJ = double(RJ.mean(:, :, 1)).';
        rowsJ = zeros(size(CJ, 1), 1);
        for q = 1:size(CJ, 1); [~, rowsJ(q)] = min(max(abs(MJ - CJ(q, :)), [], 2)); end
    end
    check(appJ.FigurePreviewState == "drawn" && isstruct(RJ) && RJ.units == "uA/mm^3" && size(RJ.mean, 2) == height(mJ) ...
        && isscalar(imJ) && size(imJ.CData, 1) == height(mJ) && isscalar(cbJ) && string(cbJ.Label.String) == "µA/mm³" ...
        && climJ(1) < 0 && abs(sum(climJ)) < 1e-9 * max(abs(climJ)) && isequal(ticksJ, ["sh0" "sh1"]) ...
        && isequal(RJ.meta.channel(rowsJ), mJ.channel(wantJ)), ...
        sprintf(['a heat map of the CSD of two shanks: a block per shank, each from the top of the probe down (rows read back ' ...
        'from the image), the blocks named (%s), colored about 0, its color bar in µA/mm³'], strjoin(ticksJ, ", ")));
    FEJ = appJ.FigureEditor;
    obsItemsJ = string(FEJ.observe.Items);
    obsDataJ = string(FEJ.observe.ItemsData);
    kC = find([appJ.Config.Figures.id] == "csd_cont", 1);
    appJ.onFigureSelected(kC);
    appJ.refreshFigurePreview(Force=true);
    OJ = appJ.FigureObservations;
    LJ = [];
    if isstruct(appJ.FigurePreviewResult); LJ = appJ.FigurePreviewResult.panels(1).layers(1); end
    axC = findall(appJ.FigurePreviewPanel, 'Type', 'axes', '-regexp', 'Tag', '^axes$');
    yC = "";
    if ~isempty(axC); yC = strjoin(string(axC(1).YLabel.String), " "); end
    check(any(obsDataJ == "CSD") && ~contains(obsItemsJ(obsDataJ == "CSD"), "(not in") ...
        && istable(OJ) && height(OJ) == height(mJ) && all(startsWith(OJ.label, "CSD ch ")) && isequal(OJ.column, mJ.channel(wantJ)) ...
        && isequal(OJ.channel, mJ.recordingChannel(OJ.column)) && isstruct(LJ) && LJ.skip == "" && LJ.name == "CSD ch " + OJ.channel(1) ...
        && appJ.FigurePreviewState == "drawn" && contains(yC, "µA/mm³") && FEJ.probeButton.obsChannels.Enable == "off", ...
        sprintf(['a figure observing the CSD: Observe offers it as held; its points the observations, shank by shank from the top down ("%s"), named by ' ...
        'their sites'' channels (estimated at the sites); the following layer draws the point in µA/mm³ ("%s"); Probe... off'], OJ.label(1), yC));
    dlgJ = appJ.onDownsample();
    kD = find(dlgJ.Signals == "CSD");
    rateJ = string(dlgJ.Ctl.FileRate(kD).Text);
    dlgJ.cancel();
    dlgF = appJ.onSignalFilter();
    sigF = dlgF.Signals;
    dlgF.cancel();
    check(isscalar(kD) && rateJ == srcJ.signalFs.CSD + " Hz" && any(sigF == "CSD"), ...
        sprintf('Downsample... and Filter... list the CSD, at its rate on file (%s)', rateJ));
    closeApp(appJ);
end

if S.sec("6", "close")
    savedConfig();
    app.onSaveConfig();   % the sections run before this one may have left the config dirty: saved, so Close asks nothing (under -batch it could not)
    app.savePreferences();
    shutNow = [string.empty(1, 0) app.FigureSections(~[app.FigureSections.Expanded]).Name];
    superShut = [string.empty(1, 0) app.FigureSupers(~[app.FigureSupers.Expanded]).Name];
    check(strcmp(AppPrefs.getpref(g, 'LastConfigFile'), cfgFile) ...
        && isequal(sort(string(AppPrefs.getpref(g, 'FigureSectionsCollapsed'))), sort(shutNow)) ...
        && AppPrefs.ispref(g, 'FigureSupersectionsCollapsed') && isempty(setxor(string(AppPrefs.getpref(g, 'FigureSupersectionsCollapsed')), superShut)) ...
        && ~any(arrayfun(@(n) AppPrefs.ispref(g, n), ["AutoPreview" "PlotGroupBy" "PlotGroupsCollapsed" "PlotSectionsCollapsed" ...
        "SessionAutoPreview" "SessionSectionsCollapsed"])), ...
        'the last config and the figure editor''s collapsed sections and supersections are remembered; no plot or session preference is written');
    app.onShowEpochs();
    dz = app.EpochDiagramWindow;
    app.onClose();
    check(~isvalid(app.Fig) && ~dz.isOpen(), 'Close (clean config) closes the window, and the epoch diagram with it');
end
S.done();   % now, not when the onCleanup above fires: this workspace outlives the suite (nested functions), which timed section 6 to the end of the whole run

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysFigGenApp:Failures', '%d checks failed.', nFail);
end
end


function clickTool(app, tag)
%clickTool  Run the toolbar tool TAG's callback as a click would.
t = findobj(app.Toolbar.Children, 'flat', 'Tag', tag);
t.ClickedCallback(t, []);
end


function filterBy(app, subject, tags, mode, opts)
%filterBy  The Data tab's filter as picked or typed: Subject SUBJECT, Tags TAGS, MODE "any" | "all", applied by their callback.
%   NotSubject, NotTags and Search (all blank by default) fill the "not" drop-downs and the Search field.
%   The callback (the Search field's, as each control's) filters the table and takes the filter into the config.
arguments
    app
    subject
    tags
    mode
    opts.NotSubject = '(any)'
    opts.NotTags = '(any)'
    opts.Search = ''
end
app.SubjectFilterDropDown.Value = char(subject);
app.TagFilterDropDown.Value = char(tags);
app.TagFilterModeDropDown.Value = char(mode);
app.NotSubjectFilterDropDown.Value = char(opts.NotSubject);
app.NotTagFilterDropDown.Value = char(opts.NotTags);
app.SearchFilterField.Value = char(opts.Search);
app.SearchFilterField.ValueChangedFcn(app.SearchFilterField, []);
end


function was = setSourceTags(app, key, tags)
%setSourceTags  Give the loaded source KEY the tags TAGS, as if its manifest held them; WAS the ones it had.
src = app.Runner.Sources(key);
was = src.tags;
src.tags = tags;
app.Runner.Sources(key) = src;
end


function setSource(app, key, src)
%setSource  Put SRC back as the loaded source KEY (a section that changed it in memory: its variables).
if isvalid(app); app.Runner.Sources(key) = src; end
end


function t = answerDialog(name, fcn)
%answerDialog  Answer the modal window NAME from a timer, as a user would: FCN(UserData) gets its controls.
%   The window is created inside the call under test (which waits in uiwait);
%   the timer looks for it every half second and runs FCN once. A failing FCN
%   closes the window, so the call under test returns instead of waiting. So
%   does a window still open 20 s after its answer, and the log says so: a
%   check fails instead of the run waiting for good. A timer that ran out
%   (2 minutes of ticks) with no window to answer says that too.
t = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.5, 'StartDelay', 0.5, 'TasksToExecute', 240, ...
    'TimerFcn', @(tm, ~) answerTick(tm, name, fcn), 'StopFcn', @(tm, ~) answerStopped(tm, name));
start(t);
end


function answerTick(tm, name, fcn)
u = tm.UserData;
if isstruct(u)   % answered: the window must go
    if ~isvalid(u.window)
        stop(tm);
    elseif toc(u.at) > 20
        fprintf(2, '  (the window "%s" was still open 20 s after its answer: closed, so the call under test returns)\n', name);
        delete(u.window);
        stop(tm);
    end
    return
end
f = findall(0, 'Type', 'figure', 'Name', name);
if isempty(f) || ~isstruct(f(1).UserData); return; end   % not built yet: the window sets its UserData last
tm.UserData = struct('window', f(1), 'at', tic);
try
    fcn(f(1).UserData);
catch ME
    fprintf(2, '  (the answer to "%s" failed: %s)\n', name, ME.message);
    delete(f);
    stop(tm);
end
end


function answerStopped(tm, name)
%answerStopped  A timer that ran out with no window NAME to answer says so (one stopped by its caller does not).
if ~isstruct(tm.UserData) && tm.TasksExecuted >= tm.TasksToExecute
    fprintf(2, '  (no window "%s" to answer appeared in %d ticks)\n', name, tm.TasksToExecute);
end
end


function saveTemplateAnswer(D, name)
%saveTemplateAnswer  In the Save the figure as a template window: note the name offered (appdata templateOffered), type NAME, Save.
setappdata(groot, 'templateOffered', string(D.Name.Value));
D.Name.Value = char(name);
D.Save.ButtonPushedFcn(D.Save, []);
end


function savePanelAnswer(D, name)
%savePanelAnswer  In the Save the figure as a panel type window: note whether its box is ticked (appdata panelBoxTicked), type NAME, Save.
setappdata(groot, 'panelBoxTicked', logical(D.Panel.Value));
D.Name.Value = char(name);
D.Save.ButtonPushedFcn(D.Save, []);
end


function newPanelSetPick(D, key)
%newPanelSetPick  In the New panel window: pick the saved figure KEY, OK.
D.PickSet(key);
press(D, "Ok");
end


function newPanelSetAnswer(D)
%newPanelSetAnswer  In the New panel window: note the saved figures' tiles, pick the first, note its Name row and parameters, OK (appdata newPanelSetSeen).
keys = [D.Sets.Key];
D.PickSet(keys(1));
tile = D.Sets(1).Tile;
seen = struct('keys', keys, 'icon', isnumeric(tile.Icon) && size(tile.Icon, 3) == 3, 'pressed', tile.Value && ~D.Types.psth.Value, ...
    'name', string(D.Name.Value), 'nameEnable', string(D.Name.Enable), 'params', string(fieldnames(D.Params())).');
setappdata(groot, 'newPanelSetSeen', seen);
press(D, "Ok");
end


function removeTemplates(folder)
%removeTemplates  The templates folder the section made, gone (its cleanup).
if isfolder(folder); rmdir(folder, 's'); end
end


function press(D, names)
%press  Push the buttons NAMES of a window's controls D, one after the other.
for n = reshape(string(names), 1, [])
    D.(n).ButtonPushedFcn(D.(n), []);
end
end


function newPanelAnswer(D)
%newPanelAnswer  In the New panel window: note its tiles, their pictures, the place and the parameters; pick Continuous signal, name and title it, stacked rows, OK (appdata newPanelSeen).
types = string(fieldnames(D.Types)).';
icons = arrayfun(@(t) (ischar(D.Types.(t).Icon) || isstring(D.Types.(t).Icon)) && isfile(string(D.Types.(t).Icon)), types);
failed = strings(1, 0);
for t = types   % every type's key parameters build
    try
        D.Pick(t);
        if ~(D.Types.(t).Value && isstruct(D.Params())); failed(end+1) = t; end %#ok<AGROW>
    catch ME
        failed(end+1) = t + " (" + ME.message + ")"; %#ok<AGROW>
    end
end
D.Pick("legend");
legendParams = string(fieldnames(D.Params())).';
D.Pick("continuous");
P = D.Params();
seen = struct('types', types, 'icons', icons, 'where', string(D.Where.Enable), 'whereItems', string(D.Where.Items), ...
    'legendTile', isnumeric(D.Types.legend.Icon) && size(D.Types.legend.Icon, 3) == 3, 'legendParams', legendParams, ...
    'params', string(fieldnames(P)).', 'name0', string(D.Name.Value), 'binding', string(P.Binding.Enable), 'failed', failed);
D.Name.Value = 'lfp_a';
D.Name.ValueChangedFcn(D.Name, []);
D.Title.Value = 'Its LFP';
P.Stack.Value = "items";
setappdata(groot, 'newPanelSeen', seen);
press(D, "Ok");
end


function trialPanelAnswer(D)
%trialPanelAnswer  In the New panel window: pick Trial distribution, a duration (note its parameters and what is grayed out: appdata trialPanelSeen), of Platform, as boxes, OK.
D.Pick("trialDist");
P = D.Params();
P.Kind.Value = "duration";
P.Kind.ValueChangedFcn(P.Kind, []);
seen = struct('params', string(fieldnames(P)).', 'toEnable', string(P.To.Enable), 'paramEnable', string(P.Param.Enable));
P.From.Value = 'Platform';
P.Display.Value = "box";
setappdata(groot, 'trialPanelSeen', seen);
press(D, "Ok");
end


function secondLegendAnswer(D)
%secondLegendAnswer  In the New panel window of a figure with a legend panel: pick Legend, OK (refused), note the red line (appdata secondLegendSeen), Cancel.
D.Pick("legend");
press(D, "Ok");
setappdata(groot, 'secondLegendSeen', string(D.Message.Text));
press(D, "Cancel");
end


function t = previewTitle(P)
%previewTitle  The preview's title text ("" while none is drawn: a preview not drawn yet, or failed, fails its check instead of erroring).
h = findall(P, 'Type', 'axes', 'Tag', 'titleHost');
t = "";
if ~isempty(h); t = strjoin(string(h(1).Title.String), " "); end
end


function pickerBack(app)
%pickerBack  The color chooser back to uisetcolor, if the app is still there (a section's cleanup).
if isvalid(app); app.ColorPicker = @uisetcolor; end
end


function rememberedAnswer(D)
%rememberedAnswer  In the New panel window: pick PSTH, note its Measure (appdata rememberedSeen), OK.
D.Pick("psth");
P = D.Params();
setappdata(groot, 'rememberedSeen', string(P.Measure.Value));
press(D, "Ok");
end


function copyFigureDialog(D)
%copyFigureDialog  In the Copy figure settings window: From the second figure, None, tick the Alignment part and the Panels setting, Find "font", note the count, Copy.
D.From.Value = 2;
D.From.ValueChangedFcn(D.From, []);
targets = string({D.Targets.CheckedNodes.Text});
press(D, "None");
nodes = findall(D.Settings, 'Type', 'uitreenode');
align = nodes(string({nodes.Text}) == "Alignment");
layout = nodes(startsWith(string({nodes.Text}), "Panels ("));   % the leaf "Panels (types, places, options, layers)" of the part Arrangement and panels (a part's own node holds no setting)
D.Settings.CheckedNodes = [align; align.Children; layout];
D.Settings.CheckedNodesChangedFcn(D.Settings, []);
D.Find.ValueChangingFcn(D.Find, struct('Value', 'font'));
nodes = findall(D.Settings, 'Type', 'uitreenode');
found = string({nodes(arrayfun(@(n) isnumeric(n.NodeData) && isscalar(n.NodeData), nodes)).Text});
D.Find.ValueChangingFcn(D.Find, struct('Value', ''));
seen = struct('count', string(D.Count.Text), 'from', string(D.From.Items{D.From.ItemsData == D.From.Value}), ...
    'targets', targets, 'found', found);
setappdata(groot, 'copyFigureSeen', seen);
press(D, "Ok");
end


function n = figureNode(tree, k)
%figureNode  The figure tree's node of figure K (a leaf: its NodeData is K).
n = findall(tree, 'Type', 'uitreenode');
n = n(arrayfun(@(x) isequal(x.NodeData, k), n));
end


function setGroupBy(app, by)
%setGroupBy  Pick BY in the figure tree's Group by drop-down, as a user would (its ValueChangedFcn).
dd = app.FigureGroupDropDown;
dd.Value = by;
dd.ValueChangedFcn(dd, []);
end


function cancelRedraw(tm, app)
%cancelRedraw  Once Redraw All computes a figure, note what the app shows and click the toolbar's Cancel (appdata redrawProbe).
if ~app.FigureRedrawing || app.FigurePreviewState ~= "computing"; return; end
stop(tm);
setappdata(groot, 'redrawProbe', struct('cancel', string(app.ToolbarCancelTool.Enable), 'redraw', string(app.FigureRedrawAllButton.Enable)));
clickTool(app, "cancel");
end


function probeRunStrip(tm, app)
%probeRunStrip  Once a run has started (the runner's Results emptied), note the status bar's strip (appdata stripProbe).
if ~app.Running || isempty(app.Runner) || height(app.Runner.Results) > 0; return; end
stop(tm);
setappdata(groot, 'stripProbe', struct('cols', {app.RunStrip.Host.ColumnWidth}, 'cancel', string(app.RunStrip.Cancel.Enable), ...
    'tab', string(app.Tabs.SelectedTab.Title)));
end


function cancelGenerate(tm, app)
%cancelGenerate  Once a Generate's run has started (the runner's Results emptied), note what the app shows, ask for a preview, press Cancel (appdata genProbe).
if ~app.Running || isempty(app.Runner) || height(app.Runner.Results) > 0; return; end
stop(tm);
app.refreshFigurePreview(Force=true);
setappdata(groot, 'genProbe', struct('generate', string(app.GenerateFigureMenu.Enable), 'redraw', string(app.FigureRedrawAllButton.Enable), 'run', string(app.RunButton.Enable), ...
    'cancel', string(app.CancelButton.Enable), 'preview', string(app.FigurePreviewLabel.Text), 'state', app.FigurePreviewState));
app.CancelButton.ButtonPushedFcn(app.CancelButton, []);   % the Export tab's Cancel, as a click
end


function editDuringRun(tm, app, folder)
%editDuringRun  Once a run has started (the runner's Results emptied), type FOLDER as the Export tab's folder, as a person would while it goes (appdata editProbe: the runner's Export folder after it).
if ~app.Running || isempty(app.Runner) || height(app.Runner.Results) > 0; return; end
stop(tm);
app.ExportControls.Folder.Value = char(folder);
app.onConfigChanged("export");
setappdata(groot, 'editProbe', string(app.Runner.Config.Export.Folder));
end


function duringPreview(tm, app, fcn)
%duringPreview  Once the figure preview computes (its badge Computing), stop TM and call FCN(APP), as a person acts while it computes (the runner's polls let it in; appdata previewProbe: true once done).
if ~isvalid(app) || app.FigurePreviewState ~= "computing"; return; end
stop(tm);
fcn(app);
setappdata(groot, 'previewProbe', true);
end


function duringRun(tm, app, fcn)
%duringRun  Once a run has started (the runner's Results emptied), stop TM and call FCN(APP), as a person acts while it goes (appdata runProbe: the preview's badge state after).
if ~app.Running || isempty(app.Runner) || height(app.Runner.Results) > 0; return; end
stop(tm);
fcn(app);
setappdata(groot, 'runProbe', app.FigurePreviewState);
end


function typeTitle(app, txt)
%typeTitle  Type TXT as the selected figure's Title in the editor, as a person does (onConfigChanged, the step named Title).
app.FigureEditor.title.Value = char(txt);
app.onConfigChanged("figure", "Title");
end


function pickObservation(app, i)
%pickObservation  Pick observation I in the drop-down over the preview, as a click does (onFigureObservationChanged).
app.FigureObservationDropDown.Value = i;
app.onFigureObservationChanged();
end


function pickSessionFigure(app, j)
%pickSessionFigure  Pick a session figure's kept figure J in the "Figure:" drop-down under the preview, as a click does (onFigureSessionPicked).
app.FigureSessionDropDown.Value = j;
app.onFigureSessionPicked();
end


function v = previewResult(app, field)
%previewResult  The preview's result's dataset or observation (FIELD "dataset", "observation": its label) as text; "" with no result.
v = "";
F = app.FigurePreviewResult;
if ~isstruct(F); return; end
if field == "dataset"; v = string(F.dataset); else; v = string(F.observation.label); end
end


function s = previewDrawScale(P)
%previewDrawScale  The scale the preview in P is drawn at (PlotAesthetics.drawScale of its first panel's axes: renderFigure's Scale); NaN with no axes.
ax = findall(P, 'Type', 'axes', '-regexp', 'Tag', '^(axes|rasterAxes)$');
s = NaN;
if ~isempty(ax); s = PlotAesthetics.drawScale(ax(1)); end
end


function w = pageWidthCm(app, k)
%pageWidthCm  The width of the page figure K is exported on, cm (figureExportSize, as previewScale reads it).
cm = figureExportSize(app.Config.Export, [], app.Config.figureFor(k));
w = cm(1);
end


function autoAlways(app)
%autoAlways  Auto, when on, redrawing after every edit (its slider at 1): a preview slowed by a loaded machine must not leave the next one out of date.
if app.FigureAutoSlider.Value > 0; app.FigureAutoSlider.Value = 1; end
end


function resetAutoLimit(app)
%resetAutoLimit  Auto, when on, back to its default threshold (AutoRedrawDefault; autoAlways raised it), while the app lives.
if isvalid(app) && isvalid(app.FigureAutoSlider) && app.FigureAutoSlider.Value > 0; app.FigureAutoSlider.Value = app.AutoRedrawDefault; end
end


function autoBoxOn(app)
%autoBoxOn  Auto on again, redrawing after every edit, if the app is still there (a section's cleanup).
if isvalid(app) && isvalid(app.FigureAutoSlider); app.FigureAutoSlider.Value = 1; end
end


function tf = shown(h)
%shown  H and every container above it are visible (hidden row, section or collapsed).
tf = true;
while ~isempty(h) && ~isa(h, 'matlab.ui.Figure')
    if isprop(h, 'Visible') && h.Visible == "off"
        tf = false;
        return
    end
    h = h.Parent;
end
end


function [F, fig, D] = runPreviewCode(file) %#ok<STOUT> the script sets them
%runPreviewCode  Run a script of Export code (EphysAnalysisScript.preview) in a workspace of its own: its figure result and window, and D, every variable it left.
run(file);
D = struct();
for v = string(who).'
    if ~ismember(v, ["file" "F" "fig" "D"]); D.(v) = eval(v); end
end
end


function tf = sameResult(a, b)
%sameResult  Two figure results hold the same data: equal but for when each was made (created) and the shape of an empty value.
if isstruct(a) && isstruct(b)
    tf = isequal(size(a), size(b)) && isempty(setxor(fieldnames(a), fieldnames(b)));
    if ~tf; return; end
    for k = 1:numel(a)
        for f = setdiff(string(fieldnames(a)), "created").'
            tf = tf && sameResult(a(k).(f), b(k).(f));
        end
    end
elseif iscell(a) && iscell(b)
    tf = isequal(size(a), size(b)) && all(cellfun(@sameResult, a(:), b(:)));
elseif isempty(a) && isempty(b)
    tf = true;
else
    tf = isequaln(a, b);
end
end


function closeApp(app)
try
    if isvalid(app) && isvalid(app.Fig)
        delete(app.Fig);
    end
catch
end
end


function id = errorId5z(fcn)
%errorId5z  The identifier of the error FCN raises ('' when it raises none).
id = '';
try
    fcn();
catch ME
    id = ME.identifier;
end
end


function removeRoot(root)
if isfolder(root)
    try
        rmdir(root, 's');
    catch
    end
end
end


function [b, n] = markBox(P)
%markBox  The preview's outline of the selected panel (markFigurePanel): the box its visible strips make, [x0 y0 x1 y1] px, and how many there are.
M = findall(P, 'Tag', 'previewPanelMark');
M = M(strcmp(get(M, 'Visible'), 'on'));
n = numel(M);
b = [NaN NaN NaN NaN];
if n == 0; return; end
p = reshape([M.Position], 4, []).';
b = [min(p(:, 1)) min(p(:, 2)) max(p(:, 1) + p(:, 3)) max(p(:, 2) + p(:, 4))];
end


function T = previewTexts(P, ids)
%previewTexts  Each panel's axes place and its x label, y label and title in the preview P: text, place, interpreter and font size.
T = struct('id', {}, 'pos', {}, 'x', {}, 'y', {}, 't', {}, 'texts', {});
for id = reshape(ids, 1, [])
    ax = findPanelAxes(P, id);
    L = [ax.XLabel ax.YAxis(1).Label ax.Title];
    T(end+1) = struct('id', id, 'pos', ax.Position, 'x', strjoin(string(L(1).String), " "), 'y', strjoin(string(L(2).String), " "), ...
        't', strjoin(string(L(3).String), " "), 'texts', {arrayfun(@(l) {string(l.String), l.Position, string(l.Interpreter), l.FontSize}, ...
        L, 'UniformOutput', false)}); %#ok<AGROW>
end
end


function [ok, why] = sameTexts5s(A, B)
%sameTexts5s  Two previewTexts alike: places within 1e-6 px (data units for the texts), the same strings, interpreters and sizes.
ok = numel(A) == numel(B);
why = "the same";
if ~ok; why = "the panels"; return; end
for i = 1:numel(A)
    if any(abs(A(i).pos - B(i).pos) > 1e-6); ok = false; why = A(i).id + ": its axes' place"; return; end
    for j = 1:numel(A(i).texts)
        a = A(i).texts{j};
        b = B(i).texts{j};
        if ~isequal(a{1}, b{1}) || any(abs(a{2} - b{2}) > 1e-6) || a{3} ~= b{3} || a{4} ~= b{4}
            ok = false; why = A(i).id + ": text " + j + " (" + strjoin(a{1}, " ") + ")"; return
        end
    end
end
end


function pickLabelVariable(b, name)
%pickLabelVariable  The item NAME (a variable's name, or "list") of the menu the {x} button B opened last, as if clicked.
cm = getappdata(b, 'LabelVariableMenu');
m = findobj(cm, 'Tag', char(name));
feval(m(1).MenuSelectedFcn, m(1), []);
end


function n = contextMenuShown(fig)
%contextMenuShown  How many context menus FIG's page draws now (its .mwContextMenu elements with a size), NaN if it cannot be read.
%   The menu objects exist whether or not open drew them, so only the page can tell (R2025a's CEF window, read
%   through struct: undocumented, hence NaN when that fails).
n = NaN;
drawnow;
pause(0.5);
drawnow;
try
    w = warning('off', 'MATLAB:structOnObject');
    restoreW = onCleanup(@() warning(w));
    ww = struct(struct(struct(fig).Controller).PlatformHost).CEF;
    n = str2double(ww.executeJS(['(function(){var n=0;var a=document.querySelectorAll(''.mwContextMenu'');' ...
        'for(var i=0;i<a.length;i++){var r=a[i].getBoundingClientRect();if(r.width>0&&r.height>0){n++;}}return n;})()']));
catch
end
end


function ax = findPanelAxes(P, id)
%findPanelAxes  The preview's (first) axes of panel ID.
ax = findall(P, 'Type', 'axes');
ax = ax(arrayfun(@(a) isappdata(a, 'FigurePanel') && string(getappdata(a, 'FigurePanel')) == id, ax));
ax = ax(1);
end


function A = panelAxesOf(P, ids)
%panelAxesOf  The preview's (first) axes of each panel of IDS, in their order (findPanelAxes).
A = gobjects(1, numel(ids));
for i = 1:numel(ids); A(i) = findPanelAxes(P, ids(i)); end
end


function e = expectBox(P, id)
%expectBox  Where the outline of panel ID belongs: its axes and their labels (TightInset), 7 px out, inside the preview.
ax = findPanelAxes(P, id);
p = ax.Position;
t = ax.TightInset;
sz = P.InnerPosition(3:4);
e = [max([p(1) - t(1), p(2) - t(2)] - 7, 1), min([p(1) + p(3) + t(3), p(2) + p(4) + t(4)] + 7, sz)];
end


function tf = boxNear(a, b)
tf = all(isfinite(a)) && max(abs(a - b)) < 1.5;
end


function arrangeToggle(app, tf)
%arrangeToggle  The preview's Arrange button pressed on (TF true) or off, as a click does.
app.FigureArrangeButton.Value = tf;
app.FigureArrangeButton.ValueChangedFcn(app.FigureArrangeButton, []);
end


function pickValue(dd, v)
%pickValue  A drop-down set to V as a pick in it does: its ValueChangedFcn called.
dd.Value = v;
dd.ValueChangedFcn(dd, []);
end


function fired = fireTimer(t)
%fireTimer  Run a one-shot timer's callback now, as when it fires (the app's FigureSelectTimer, FigureSettleTimer); false when there is none.
fired = ~isempty(t) && isa(t, 'timer') && isvalid(t);
if ~fired; return; end
f = t.TimerFcn;
stop(t);
f(t, []);
end


function w = arrangeBox(app, id)
%arrangeBox  Arrange's box of panel ID over the preview (an images.roi.Rectangle), [] when there is none.
w = [];
O = app.FigureArrangeOverlay;
if isstruct(O) && isKey(O.widgets, char(id)); w = O.widgets(char(id)); end
end


function e = roiMove(prev, cur)
%roiMove  The event data of a box's MovingROI or ROIMoved, as a drag from PREV to CUR gives it.
e = images.roi.ROIMovingEventData(prev, cur);
end


function G = visibleGuides(app)
%visibleGuides  Arrange's smart guides showing over the preview: their lines (handles) and texts (strings).
G = struct('lines', gobjects(0), 'texts', strings(0, 1));
O = app.FigureArrangeOverlay;
if ~isstruct(O) || ~isvalid(O.axes); return; end
h = findall(O.axes, 'Tag', 'arrangeGuide', 'Visible', 'on');
if isempty(h); return; end
types = string(get(h, 'Type'));
G.lines = h(types == "line");
t = h(types == "text");
if ~isempty(t); G.texts = reshape(string(get(t, 'String')), [], 1); end
end


function S = visibleSizes(app)
%visibleSizes  Arrange's size labels showing over the preview: their strings and positions (a row each).
S = struct('texts', strings(0, 1), 'pos', zeros(0, 3));
O = app.FigureArrangeOverlay;
if ~isstruct(O) || ~isvalid(O.axes); return; end
h = findall(O.axes, 'Tag', 'arrangeSize', 'Visible', 'on');
if isempty(h); return; end
S.texts = reshape(string(get(h, 'String')), [], 1);
S.pos = reshape(vertcat(h.Position), [], 3);
end


function clickPage(app, p)
%clickPage  A click on the preview's page at P (0-1 from its bottom-left corner) in Arrange's overlay: the window's pointer there, then its ButtonDownFcn.
O = app.FigureArrangeOverlay;
box = getpixelposition(O.axes, true);
app.Fig.CurrentPoint = box(1:2) + p .* box(3:4);
O.axes.ButtonDownFcn(O.axes, []);
end


function drawPanelAnswer(D)
%drawPanelAnswer  In the New panel window: note the places offered (appdata drawPanelSeen), pick PSTH and "Draw it on the preview (two clicks)", OK (Cancel when refused, noting why).
D.Pick("psth");
seen = struct('items', string(D.Where.Items), 'message', "");
D.Where.Value = "draw";
press(D, "Ok");
if isequal(D.Message.FontColor, [0.75 0.1 0.1])   % refused: the window stays open
    seen.message = string(D.Message.Text);
    press(D, "Cancel");
end
setappdata(groot, 'drawPanelSeen', seen);
end
