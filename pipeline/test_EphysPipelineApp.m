function test_EphysPipelineApp(opts)
%test_EphysPipelineApp  Headless checks of the GUI's config model.
%   Builds the app in the current session (uifigure; no display interaction),
%   opens a config over a synthetic project, and checks: config -> controls ->
%   config round trip, the unsaved-changes marker, scan + selection ticks,
%   plan, the Sorting tab's Optimize for probe / Reset to defaults, running
%   one step through EphysPipeline, save, a config for another project
%   root, a rescan that keeps the active dataset, the Visualize tab (a
%   recording read across its files, keys, wheel and shading), the
%   results table filling as a run goes, the Kilosort4 monitor and queue
%   (kept at close: the queue offered back per project root, the runs
%   going followed again at the next launch), the phy launch, a figure
%   deleted without Close; the startup (the window built hidden behind the
%   splash, Splash=true and the -batch default without it, the tabs but
%   Project laid out when first shown, the last config
%   reopened and its project scanned, a root that is gone left unscanned,
%   LastConfigFile kept after New). The app's preferences live in a temporary file
%   for the run (AppPrefs.useTemporary), never the user's. Dialogs that would block (uiconfirm)
%   are never triggered because the config is kept clean before New / Close.
%
%   The checks run in sections (TestSections). The fixture, the app and the
%   opened config are the setup every section starts from, so a section can
%   run alone; what one takes from an earlier section it declares (Needs).
%
%   Usage:  test_EphysPipelineApp
%           test_EphysPipelineApp(Sections="3b")             % some sections only
%           run_all_tests({'test_EphysPipelineApp:3b,4a'})

arguments
    opts.Sections (1,:) string = string.empty(1, 0)
end

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));
addpath(genpath(fullfile(fileparts(here), 'vendor')));

root = fullfile(tempdir, sprintf('App_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);

% The app's preferences go to a temporary file for this suite (AppPrefs),
% which starts empty; the user's own preferences are never read or written.
g = EphysPipelineApp.PrefGroup;
restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU>
cleanup = onCleanup(@() removeRoot(root)); %#ok<NASGU>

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

    function checkPlotControls(app, which, b, ax, note, homeMate)
        % Hide controls (button B) folds the controls above the plot AX
        % away: the plot taller by about their height, the NOTE above it
        % kept with Show controls at its right. Pressed again, the column
        % is as it was: the plot as high as before, B back beside
        % HOMEMATE, at the right end of its row.
        block = b.UserData.block;
        col = block.Parent;
        drawnow;
        ax0 = getpixelposition(ax, true);
        hBlock = getpixelposition(block);
        hBlock = hBlock(4);
        shown0 = logical(block.Visible) && b.Parent == homeMate.Parent;
        b.ButtonPushedFcn(b, []);
        pos = @() getpixelposition(ax, true);
        height = @(p) p(4);
        waitUntil(@() height(pos()) > ax0(4) + 1, 5);   % the layout settles after the callback
        ax1 = pos();
        hiddenOK = ~logical(block.Visible) && isequal(col.RowHeight{block.Layout.Row}, 0) ...
            && b.Parent == col && b.Layout.Row == note.Layout.Row && isequal(b.Layout.Column, 2) ...
            && endsWith(string(b.Icon), "showControls.svg") && logical(note.Visible);
        grew = ax1(4) - ax0(4) > hBlock - 40 && abs(ax1(2) - ax0(2)) < 1 && abs(ax1(3) - ax0(3)) < 1;
        check(shown0 && hiddenOK && grew, sprintf(['%s: Hide controls folds the controls above the plot ' ...
            'away (%d px), the plot takes their height (%d to %d px), Show controls beside the note'], ...
            which, round(hBlock), round(ax0(4)), round(ax1(4))));
        on = app.showPlotControls(which);   % as the button and H: the other way
        waitUntil(@() max(abs(pos() - ax0)) < 1, 5);
        ax2 = pos();
        check(on && logical(block.Visible) && b.Parent == homeMate.Parent ...
            && isequal(b.Layout.Column, numel(homeMate.Parent.ColumnWidth)) ...
            && endsWith(string(b.Icon), "hideControls.svg") && max(abs(ax2 - ax0)) < 1, ...
            sprintf('%s: Show controls brings them back, and the plot is where it was ([%s] px, before [%s])', ...
            which, num2str(round(ax2)), num2str(round(ax0))));
    end

% ---- fixture ---------------------------------------------------------------
Fs = 30000; numAmp = 4; spb = 128; nSamp = 4 * spb;
rng(5);
ampRaw = uint16(randi([0 65535], numAmp, nSamp));
digRaw = zeros(1, nSamp); digRaw(50:70) = 1;
proj = fullfile(root, 'proj');
f1 = fullfile(proj, 'recA_260101_120000'); mkdir(f1);   % <SubjectID>_<yyMMdd>_<HHmmss>
writeSyntheticRHD(fullfile(f1, 'recA.rhd'), ampRaw, digRaw, Fs, spb);
phyDir = fullfile(root, 'phy');
makePhyFixture(phyDir, Fs, ChannelMap=[0 1 2 3], SettingsJson=true);
d = EphysDataset(f1);
d.SortingDir = phyDir;
d.ManualArtifacts = [0.001 0.002];
behFile = fullfile(root, 'recA_session.mat');
Data = struct('ToneLevel', {60}, 'TrialIndex', {1}, 'computerTimestamp', {datetime(2026,1,1,12,0,1)}, ...
    'isTest', {false}); %#ok<NASGU>
Info = struct('Subject', "mouseA", 'StartTime', datetime(2026,1,1,12,0,0), 'FormatVersion', 2); %#ok<NASGU>
save(behFile, 'Data', 'Info');
d.BehaviorFile = behFile;
d.writeManifest();
outRoot = fullfile(root, 'out');
cfg = EphysPipelineConfig();
cfg.Name = "gui test";
cfg.Project.Root = proj;
cfg.Project.OutputRoot = outRoot;
cfg.Spikes.Enabled = true; cfg.Spikes.Filter = false; cfg.Spikes.ThresholdMethod = "absolute"; cfg.Spikes.Threshold = 2000;
cfg.Export.Formats = "nwb";
cfg.Sorting.KS4.nblocks = 3; cfg.Sorting.KS4.dmin = 12;
cfg.Parallel.Enabled = true; cfg.Parallel.MaxWorkers = 3;
cfgFile = fullfile(root, 'gui_test.json');
cfg = cfg.save(cfgFile);

% ---- setup: the app built and the config opened -----------------------------
% Every section starts from here. The values below are what several sections
% share (cheap: no scan, no run).
app = EphysPipelineApp;
appCleanup = onCleanup(@() closeApp(app));
drawnow;
startHistory = app.Splash.History;   % the startup, checked in section 1 (before the config below is opened)
startShown = app.Fig.Visible == "on" && ~app.Splash.isActive() && app.Splash.Window == "" && isempty(findall(groot, 'Tag', 'AppSplash'));
hiddenIn = @(t) all(string({t.Children.Visible}) == "off");
startHidden = arrayfun(hiddenIn, app.TabList);   % each tab's contents hidden (revealTab), checked in section 1
ok = app.openConfigFile(cfgFile);
loaded = app.Config;                       % the config as opened, put back after the every-branch charts (1a, 1a2)
allOn = loaded;
allOn.Artifacts.Enabled = true; allOn.Sorting.Enabled = true; allOn.Signals.Enabled = true;
allOn.Signals.LFP = true; allOn.Signals.MUA = true; allOn.Signals.SPIKE = true; allOn.Signals.AUX = true;
allOn.Export.Enabled = true; allOn.Export.Formats = "nwb";
allOn.Reference.Mode = "cmr";
allOn.Spikes.ArtifactMode = "reject";   % the charts below draw the "Reject in Spikes" box (the default is "erase")
art0 = app.Config.Artifacts;               % the detection settings as opened; the Artifacts tab sections put them back
ax = app.ArtViewAxes;                      % the Artifacts tab's plot (3a0, 3a0b, 3a0c)
pan0 = ax.Interactions;                    % its data tips, put back after Mark, Measure or Ctrl
kEvt = @(k, mods) struct('Key', k, 'Modifier', {mods});
nPts  = @(name) sum(arrayfun(@(h) nnz(~isnan(h.YData)), findobj(ax, 'Type', 'line', 'DisplayName', name)));
nKept = @() nPts('Kept');                 % one line per lane
nRem  = @() nPts('Removed (replaced)');
colAuto = [0.95 0.6 0.1];                  % the plot's shading: detected artifacts, manual periods
colManual = [0.5 0.25 0.85];
nOf = @(c) nnz(arrayfun(@(h) isequal(h.FaceColor, c), findobj(ax, 'Type', 'constantregion')));
% Two shanks, the recording's channels crossing between them: 1 and 3 on
% shank 2, 2 and 4 on shank 1; 3 and 4 above 1 and 2 (3a0b, 2z).
probe2 = fullfile(root, 'twoShank.json');
writeJsonFile(probe2, struct('chanMap', (0:3).', 'xc', zeros(4, 1), 'yc', [0; 0; 20; 20], 'kcoords', [2; 1; 2; 1]));
probe4 = fullfile(root, 'probe4.json');   % one shank of the recording's channels (4e, 4f, 6, 6c2)
writeJsonFile(probe4, struct('chanMap', 0:numAmp-1, 'xc', zeros(1, numAmp), 'yc', (0:numAmp-1) * 20, ...
    'kcoords', zeros(1, numAmp), 'n_chan', numAmp));
spikesFile = fullfile(outRoot, 'recA_260101_120000', 'recA_260101_120000_spikes.mat');   % what a Spikes run writes
ev = @(step, ds, i, n, done, total, msg) struct('step', string(step), 'dataset', string(ds), 'index', i, ...
    'count', n, 'done', done, 'total', total, 'message', string(msg));   % a pipeline progress event (4b3, 4b4)

% Prep helpers: the state a section takes from an earlier one, set up on its
% own (each may run again without harm), so that every section runs alone.
dA = []; manMask = []; sm = []; nArt = 0; allMask = [];   % what scanned() and detected() set (shared with them)
    function detailView()
        % The Diagram on its detail view (every parameter), as section 1 leaves
        % it: flowChartHTML then draws the Sorting box 2 and 3c read.
        if app.FlowViewDropDown.Value ~= "detail"
            app.FlowViewDropDown.Value = "detail";
            app.onFlowViewChanged();
        end
    end
    function flowShown()
        % The Diagram tab shown, on its detail view: the chart then follows
        % every config edit (1a, 1a2).
        app.selectTab(app.TabFlow);
        detailView();
    end
    function scanned()
        % The project scanned (section 3 checks the scan itself): what every
        % section from 2b on starts from, with its dataset dA and manMask, the
        % samples of the fixture's manual period (row g + 1 is sample g).
        if isempty(app.Project); app.onScan(); end
        dA = app.Project.Datasets(1);
        manMask = dA.manualArtifactMask(nSamp, 0, Fs);
    end
    function planned()
        % A plan in the results table, as Run > Plan leaves it (2b checks the
        % plan itself): P is that table (3a-1).
        P = app.RunResultsTable.Data;
        if ~istable(P) || ~any(P.Step == "spikes" & P.Status == "ready")
            app.onPlan();
            P = app.RunResultsTable.Data;
        end
    end
    function detected()
        % A Detect / Preview as the Artifacts tab sections run it: absolute
        % 6300 uV on one channel. sm is the analysis it shows, nArt how many
        % artifacts, allMask the samples a run removes with detection on.
        app.ArtMethodDropDown.Value = 'microvolts';
        app.ArtThresholdField.Value = 6300;
        app.ArtMinChannelsField.Value = 1;
        app.onArtifactControlsChanged();
        app.onDetectArtifacts();
        sm = dA.analyzeArtifacts();
        nArt = size(app.ArtView.intervals, 1);
        allMask = manMask | dA.manualArtifactMask(nSamp, 0, Fs, sm.intervals);
    end
    function stripClick(t)
        % A click at time T on the strip under the Artifacts plot (3a0f), as
        % MATLAB delivers it: the figure's button down (routed to the plot's
        % handler, which leaves a press off the plot alone), the strip's own
        % ButtonDownFcn with the point clicked, the button up.
        sv = app.ArtOverviewAxes;
        app.Fig.WindowButtonDownFcn(app.Fig, []);
        sv.ButtonDownFcn(sv, struct('IntersectionPoint', [t 0.5 0]));
        app.Fig.WindowButtonUpFcn(app.Fig, []);
    end
    function tf = stitchAnswer(msg, tf)
        % A stand-in for the stitch dialogs (3e7): keeps what they ask and answers TF.
        stitchAsked(end + 1) = msg;
    end
    function sampleLabels()
        % 4e's sampler: the Run tab's labels while a Run waits for a Kilosort4
        % slot; ends the earlier run once both have said so (or after 60 s).
        labelsSeen(end+1, 1) = string(app.RunKSLabel.Text) + " | " + string(app.RunStepLabel.Text);
        both = any(contains(labelsSeen, "waiting to start")) && any(contains(labelsSeen, "waiting for a free"));
        if ~isfile(priorStatus) && (both || toc(tSample) > 60)
            writelines('{"state": "done"}', priorStatus);   % the earlier run finishes
        end
    end

% What a section takes from an earlier one that no helper sets up (rows:
% the section, the section it needs; TestSections runs the needed ones too).
needs = [
    "3b2" "3b"       % the events cache and <Name>_behavior.mat that 3b's Load and Write behavior made
    "4"   "2"        % the spikes file holds the threshold 2 typed (1500)
    "4a2" "4a"       % the note 4a typed on a unit
    "4b3" "4"        % the run diagram shows the last run: 4's Spikes step
    "4f"  "4e"       % 4e's stand-in python, probe and run (its exit marker)
    "5"   "2"        % the saved file holds 2's edit
    "6b"  "6"        % the second project 6 scans: its root and datasets
    "6c"  "6"
    "6c2" "6"
    ];
S = TestSections(mfilename, opts.Sections, Needs=needs);
timing = onCleanup(@() S.done()); %#ok<NASGU>

if S.sec("1", "build + open")
    startSteps = ["window" "Copy" "Project" "Trials" "Visualize" "Artifacts" "Probe" "Sorting" "Signals" "Spikes" ...
        "Export" "Analysis" "Diagram" "Run" "Review" "Synthetic" "Clean up" "finish" "prefs" "probes" "show"];
    check(startShown && isequal(startHistory.Step.', startSteps), ...
        'under -batch the app starts without the splash window: the window shows once built, each tab a step; no config to reopen or scan');
    wasShown = app.Tabs.SelectedTab;
    hiddenBefore = hiddenIn(app.TabSorting);
    app.selectTab(app.TabSorting);
    revealed = hiddenBefore && ~hiddenIn(app.TabSorting);
    app.selectTab(wasShown);
    check(isequal(startHidden, app.TabList ~= app.TabProject) && revealed, ...
        'the window shows with the Project tab''s contents alone; another tab''s show when it is first shown (revealTab)');
    outer = app.TabHost.Parent;   % the outer grid: tab strip, host, status bar (g is the prefs group)
    check(isequal(app.Tabs.Position(3:4), app.Fig.Position(3:4) + [2, 26 - outer.RowHeight{1} - outer.RowHeight{3}]), ...
        'built hidden, the tab group fits the window as it shows, not a new panel''s 260 x 221 px (fitTabGroup)');
    % The settings are on tabs in the left column, in the order a read applies them.
    artTab = @(tag) findobj(app.ArtSettingsTabs.Children, 'flat', 'Tag', tag);
    check(isequal(string(get(app.ArtSettingsTabs.Children, 'Tag'))', ["badchannels" "linenoise" "ica" "reference" "detection"]) ...
        && app.ArtSettingsTabs.SelectedTab == artTab("detection") ...
        && app.ArtBadCheckBox.Parent.Parent == artTab("badchannels") && app.ArtEnableCheckBox.Parent.Parent == artTab("detection") ...
        && app.ICAEnableCheckBox.Parent.Parent == artTab("ica") && app.LineNoiseEnableCheckBox.Parent.Parent == artTab("linenoise") ...
        && app.ArtDatasetDropDown.Parent.Parent.Parent == app.ArtDetectButton.Parent, ...
        ['the Artifacts tab''s settings: Bad channels, Line noise, ICA, Reference (the default Denoise order), ' ...
         'Detection (shown first); the Dataset box and Detect / Preview outside the tabs']);
    dsNav = app.ArtDatasetDropDown.UserData;
    check(dsNav.Tab == "artifacts" && dsNav.Previous.Parent == app.ArtDatasetDropDown.Parent ...
        && dsNav.Previous.Layout.Row == 2 && app.ArtDatasetDropDown.Layout.Row == 1 ...
        && string(dsNav.Previous.Text) == "" && endsWith(string(dsNav.Previous.Icon), "prev.svg") ...
        && string(dsNav.Next.Text) == "" && endsWith(string(dsNav.Next.Icon), "next.svg") ...
        && string(dsNav.ToDo.Text) == "Next" && endsWith(string(dsNav.ToDo.Icon), "nextTodo.svg") ...
        && all(arrayfun(@(dd) dd.UserData.Previous.Parent == dd.Parent && dd.UserData.Previous.Layout.Column == 2 ...
            && dd.Layout.Column == 1, [app.TrialsDatasetDropDown app.SortDatasetDropDown app.SpkDatasetDropDown app.ProbeDatasetDropDown])) ...
        && numel(unique(arrayfun(@(dd) string(dd.UserData.Tab), app.DatasetPickers))) == 6, ...
        'every tab''s Dataset box has its own tab and its previous, next and Next ○ buttons beside it (under it in the narrow Artifacts and Visualize columns)');
    sp = AppSplash("test", ["a" "b" "c"], [1 2 1], Show=false);
    sp.step("a", "first");
    sp.progress(0.5);
    v1 = sp.Value;
    sp.step("b", "second");
    v2 = sp.Value;
    sp.step("elsewhere", "no such step");
    hidden = uifigure("Visible", "off");
    sp.alert(hidden, "Held back.", "Held");
    held = numel(sp.Alerts);
    hidden.Visible = "on";
    sp.close();
    spE = AppSplash.empty;
    spE.step("a", "x"); spE.progress(1);
    check(v1 == 0.125 && v2 == 0.25 && sp.Value == 0.25 && sp.Text == "no such step" && height(sp.History) == 3 ...
        && held == 1 && isempty(sp.Alerts) && ~sp.isActive() && ~sp.isOpen() && sp.Window == "" && ~spE.isActive(), ...
        'AppSplash: steps fill the bar by their weights (an unknown step only its text), an alert waits for close, calls on an empty one do nothing');
    delete(hidden);
    u0 = ephysUpdateCheck(struct('Version', "", 'Commit', ""));
    check(isempty(sp.Update) && u0.State == "unknown" && isnan(u0.Behind) && contains(u0.Message, "not known"), ...
        'no window, no question to GitHub; a copy of no known version or commit is not compared (ephysUpdateCheck)');
    if ispc
        spW = AppSplash("test", ["a" "b"], [1 1]);
        spW.step("a", "first");
        topW = false;
        tW = tic;
        while ~topW && toc(tW) < 3   % the window's thread pins it within half a second
            topW = spW.isTopmost();
            pause(0.1);
        end
        spW.offerSkip("Skip scan");
        openW = spW.isOpen();
        spW.close();
        check(spW.Window == "forms" && openW && ~spW.isOpen() && ~spW.skipRequested(), ...
            'AppSplash on Windows: the Forms window on its own thread opens, takes a Skip button and closes');
        if EphysAnalysis.AppSplashHost.DesktopHasForeground
            check(topW, 'AppSplash on Windows: it shows above the other windows, MATLAB''s desktop included (WS_EX_TOPMOST)');
        else   % Run-Tests' hidden desktop takes no input: Windows makes no window topmost there
            fprintf('  (not checked: AppSplash above the other windows; this desktop has no foreground window)\n');
        end
    end
    check(isvalid(app.Fig) && numel(app.Tabs.Children) == 16 && app.Tabs.Children(1) == app.TabCopy ...
        && app.Tabs.Children(3) == app.TabTrials && app.Tabs.Children(10) == app.TabAnalysis ...
        && app.Tabs.Children(9) == app.TabExport && app.Tabs.Children(end - 1) == app.TabSynthetic ...
        && app.Tabs.Children(end) == app.TabCleanup && app.Tabs.SelectedTab == app.TabProject, ...
        'app builds with 16 tabs (Copy first, Trials third, Analysis after Export, Synthetic then Clean up last) and opens on Project');
    check(find(app.TabList == app.TabReview) + 1 == find(app.TabList == app.TabVisualize) ...
        && isequal(app.Tabs.Children(:)', app.TabList) && numel(findall(app.Fig, 'Tag', 'TabStripBar')) == 5, ...
        'Review comes before Visualize, the tab group follows the strip, and 5 bars separate its groups');
    check(startsWith(app.Fig.Name, "Ephys pipeline") && ~startsWith(app.Fig.Name, "*"), 'fresh app is clean');
    check(ok && app.Config.Name == "gui test" && app.Config.File == string(cfgFile), 'openConfigFile loads the config');
    check(strcmp(app.RootPathField.Value, proj) && app.SpkEnableCheckBox.Value && strcmp(app.SpkThresholdField.Value, '2000') ...
        && app.ExpNWBCheckBox.Value && app.ParamControls.nblocks.Value == 3 ...
        && strcmp(app.ParamControls.dmin.Value, '12'), 'controls reflect the config');
    check(app.RunParallelCheckBox.Value && strcmp(app.RunMaxWorkersField.Value, '3') && strcmp(app.RunMaxWorkersField.Enable, 'on') ...
        && ~isprop(app, 'SpkParallelCheckBox'), 'the Run tab shows the Parallel section; the Spikes tab has no parallel box');
    check(tabTip(app, app.TabSpikes) ~= "Step disabled." && tabTip(app, app.TabSignals) == "Step disabled." && app.RunSpikesCheckBox.Value, ...
        'tab strip states and the Run checklist follow the enabled steps');
    app.selectTab(app.TabFlow);
    ovDefault = string(app.FlowHTML.HTMLSource);
    check(app.FlowViewDropDown.Value == "overview" && contains(ovDefault, "Preprocessing data flow: gui test") ...
        && contains(ovDefault, "<div class=""zoomview"" data-key=""overview"" data-initial=""fit"">") ...
        && count(ovDefault, "<button type=""button"" data-z=") == 4 && contains(ovDefault, "flowZoom.restore(htmlComponent.Data)") ...
        && app.FlowLayoutDropDown.Enable == "off", ...
        'the Diagram opens on the data-flow overview, fitted in a viewport with zoom out / 100% / in / fit buttons');
    app.onFlowNavigate(struct('HTMLEventName', 'zoom', 'HTMLEventData', ...
        struct('key', 'overview', 'auto', [], 'scale', 1.5, 'x', -40, 'y', 12)));
    app.onFlowNavigate(struct('HTMLEventName', 'zoom', 'HTMLEventData', ...
        struct('key', 'nosuchview', 'auto', [], 'scale', 2, 'x', 0, 'y', 0)));
    app.refreshFlowChart();
    z = app.FlowHTML.Data;
    check(isstruct(z) && z.key == "overview" && z.scale == 1.5 && z.x == -40 && z.y == 12 && z.auto == "" ...
        && isequal(fieldnames(app.FlowZoom), {'overview'}), ...
        'a zoom the page reports is kept for its view (others ignored) and handed back to the page on a redraw');
    app.FlowViewDropDown.Value = "detail";
    app.onFlowViewChanged();
    html = string(app.FlowHTML.HTMLSource);
    check(isempty(app.FlowHTML.Data) && contains(html, "<div class=""zoomview"" data-key=""detail_tree"" data-initial=""actual"">"), ...
        'the detail view opens at 100% (no zoom kept for it yet)');
    check(contains(html, "Preprocessing diagram: gui test") ...
        && contains(html, "thr = 2000 &micro;V") && contains(html, "Bandpass filter</div><div class=""d"">off (raw trace)") ...
        && contains(html, "nblocks 3") && contains(html, "NWB file") ...
        && ~contains(html, "sorted units (under Sorting)") && ~contains(html, "Spikes: sorted units") ...
        && startsWith(app.FlowSummaryLabel.Text, "1 of 4"), ...
        'the Diagram tab charts the loaded config (spike threshold, filter off, KS4 drift, export formats; Spikes reads no sorted units)');
    app.SpkThresholdField.Value = '2500';
    app.onSpikesControlsChanged();
    check(contains(string(app.FlowHTML.HTMLSource), "thr = 2500 &micro;V"), 'the Diagram follows config edits while shown');
    app.SpkThresholdField.Value = '2000';
    app.onSpikesControlsChanged();
end

if S.sec("1a", "Diagram: boxes open their settings")
    flowShown();
    app.applyConfig(allOn);
    full = string(app.FlowHTML.HTMLSource);
    targets = unique(strip(split(join(string(regexp(full, '(?<=data-nav=")[^"]+', 'match')), ","), ",")));
    missing = targets(arrayfun(@(t) isempty(app.flowNavControls(t)), targets));
    msg = sprintf('every one of the %d controls the Diagram boxes point at exists', numel(targets));
    if ~isempty(missing); msg = msg + " (missing: " + join(missing, ", ") + ")"; end
    check(numel(targets) > 50 && isempty(missing) && contains(full, "sendEventToMATLAB('navigate'") ...
        && ~isempty(app.FlowHTML.HTMLEventReceivedFcn), msg);
    check(isempty(regexp(full, '<div class="n k-[a-z]+( dim)?">', 'once')) ...
        && numel(regexp(full, '<div class="n k-step( dim)?" data-nav=')) == 6 && count(full, "<div class=""n k-src") == 1, ...
        'one tree from one recording box; no box is left without a target, and each of the 6 step boxes has one too');
    refAt = strfind(full, "data-nav=""ArtRefDropDown,");   % once: every step subtracts it once from its read
    check(isscalar(refAt) && strfind(full, "<div class=""n k-src") < refAt && refAt < strfind(full, "<li class=""c-artifacts"">") ...
        && contains(full, "median of the good channels, subtracted once from each<br>as each step reads the recording<br>not Signals") ...
        && contains(full, ">LFP</div><div class=""d"">amplifier<br>as recorded (no common reference)</div>") ...
        && contains(full, ">MUA</div><div class=""d"">amplifier<br>common CMR referenced</div>") ...
        && contains(full, ">KS4 CAR</div><div class=""d"">off (do_CAR = false): the .bin<br>already carries the common reference</div>"), ...
        ['the common reference is drawn once, between the recording and the steps; the LFP says it is taken as recorded, ' ...
         'the MUA that it is referenced, and Kilosort4''s own CAR is off']);
    sortAt = [strfind(full, "<li class=""c-sorting"">"), ...
        strfind(full, ">Blank artifact periods</div>"), strfind(full, ">Write .bin</div>")];
    check(~isempty(regexp(full, ['>Artifact periods</div><div class="d">[^<]*(<br>[^<]*)*</div></div>' ...
        '<span class="stem"></span><ul><li class="c-sorting">'], 'once')) ...
        && numel(sortAt) == 3 && issorted(sortAt), ...
        'Sorting hangs from the artifact periods, and writes its .bin after the blanking');
    sigAt = [strfind(full, ">Artifact periods</div>"), strfind(full, "<li class=""c-signals"">"), ...
        strfind(full, ">Channel selection</div>"), ...
        strfind(full, ">Erase artifact periods</div>"), strfind(full, ">LFP</div>"), strfind(full, ">MUA</div>"), ...
        strfind(full, ">SPIKE</div>"), strfind(full, ">AUX</div>"), strfind(full, ">Reject in Spikes</div>")];
    check(numel(sigAt) == 9 && issorted(sigAt) && contains(full, "a line across each, before any filter"), ...
        ['Signals hangs from the artifact periods too: the channel selection, then the periods ' ...
         'erased before LFP / MUA / SPIKE (AUX after)']);
    noErase = allOn;
    noErase.Signals.BlankArtifacts = false;
    app.applyConfig(noErase);
    raw = string(app.FlowHTML.HTMLSource);
    at = [strfind(raw, ">Reject in Spikes</div>"), strfind(raw, "<li class=""c-signals"">")];
    check(numel(at) == 2 && issorted(at) && contains(raw, "Erase artifact periods</div><div class=""d"">off (as recorded)") ...
        && startsWith(app.FlowSummaryLabel.Text, "4 of 4"), ...
        'with the Signals erase switch off, Signals hangs from the recording (its reference) again and its erase box is drawn off');
    app.applyConfig(allOn);
    app.FlowLayoutDropDown.Value = "steps";
    app.onFlowLayoutChanged();
    per = string(app.FlowHTML.HTMLSource);
    check(count(per, "<div class=""n k-src") == 2 && contains(per, "Downstream (reads step outputs)") ...
        && numel(regexp(per, '<div class="n k-step( dim)?" data-nav=')) == 6 ...
        && contains(per, ">Artifact periods</div><div class=""d"">from Artifacts</div></div><span class=""stem""></span><ul><li class=""c-sorting"">") ...
        && contains(per, ">Artifact periods</div><div class=""d"">from Artifacts</div></div><span class=""stem""></span><ul><li class=""c-signals"">") ...
        && ~contains(per, "from Sorting") && count(per, "from Signals") == 2 && contains(per, "<li class=""c-analysis"">") ...
        && string(AppPrefs.getpref(g, 'DiagramLayout')) == "steps", ...
        'Layout "Tree per step": a tree from the recording for Artifacts and Spikes; Sorting and Signals (under the artifact periods), Export and Analysis downstream; saved as a preference');
    spkErase = allOn;
    spkErase.Spikes.ArtifactMode = "erase";
    app.applyConfig(spkErase);
    perE = string(app.FlowHTML.HTMLSource);
    spE = strfind(perE, "<li class=""c-spikes"">");
    eE = strfind(perE, "NaN: out of the thresholds,");
    fE = sort([strfind(perE, ">Butterworth bandpass</div>"), strfind(perE, ">Bandpass filter</div>")]);
    eraseFirst = isscalar(eE) && any(spE < eE) && any(fE > eE) && ~any(fE > max(spE(spE < eE)) & fE < eE);
    check(count(perE, "<div class=""n k-src") == 1 && eraseFirst ...
        && contains(perE, ">Artifact periods</div><div class=""d"">from Artifacts</div></div><span class=""stem""></span><ul><li class=""c-spikes"">") ...
        && ~contains(perE, ">Reject in Spikes</div>") && contains(perE, "NaN: out of the thresholds,"), ...
        'Spikes.ArtifactMode "erase": Spikes hangs from the artifact periods too, erasing them before its filter');
    app.FlowLayoutDropDown.Value = "tree";
    app.onFlowLayoutChanged();
    app.applyConfig(loaded);
    % the CSD: a branch under the erased periods like the LFP's, with its own estimate box, and the boxes point at controls that exist
    csdCfg = allOn;
    csdCfg.Signals.CSD = true; csdCfg.Signals.CSD_Reference = true; csdCfg.Signals.CSD_HighpassOn = true;
    csdCfg.ICA.Enabled = true;
    for method = ["spline" "standard" "kcsd"]
        csdCfg.Signals.CSD_Method = method;
        csdHtml = string(PipelineDiagram.detail(csdCfg, []));
        csdOv = string(PipelineDiagram.overview(csdCfg, []));
        csdTargets = unique(strip(split(join(string(regexp(csdHtml + csdOv, '(?<=data-nav=")[^"]+', 'match')), ","), ",")));
        csdMissing = csdTargets(arrayfun(@(t) isempty(app.flowNavControls(t)), csdTargets));
        csdAt = [strfind(csdHtml, ">Erase artifact periods</div>"), strfind(csdHtml, ">CSD</div>"), strfind(csdHtml, ">Estimate the CSD</div>"), ...
            strfind(csdHtml, ">CSD file</div>")];
        check(numel(csdAt) == 4 && issorted(csdAt) && isempty(csdMissing) ...
            && contains(csdHtml, "data-nav=""ConvCSDCheckBox,SigRefCSDCheckBox,SigICACSDCheckBox""") ...
            && contains(csdHtml, "_CSD.mat") && contains(csdHtml, "uA/mm^3, positive = source") ...
            && contains(csdOv, "LFP + MUA + SPIKE + AUX + CSD +") && contains(csdOv, "ConvCSDCheckBox") ...
            && contains(csdOv, "SigOverwriteCSDCheckBox") && contains(csdOv, "ICA: LFP + MUA + SPIKE + CSD"), ...
            "the Diagram draws a CSD branch (" + method + "): its estimate box, file and ICA / reference notes, and every box points at a control that exists" ...
            + ternary1(isempty(csdMissing), "", " (missing: " + join(csdMissing, ", ") + ")"));
    end
    check(contains(csdHtml, "kCSD") && contains(csdHtml, "R and lambda: cross-validated") ...
        && contains(string(PipelineDiagram.detail(allOn, [])), ">CSD</div><div class=""d"">not computed</div>"), ...
        'the kCSD box says how R and lambda are chosen; with CSD off the branch is drawn "not computed"');
    csdOnly = csdCfg;
    csdOnly.Signals.LFP = false; csdOnly.Signals.MUA = false; csdOnly.Signals.SPIKE = false; csdOnly.Signals.AUX = false;
    csdOnly.Signals.BadMode = "manual"; csdOnly.Signals.BadList = "3";
    csdOnly.Signals.CSD_Method = "spline";
    hSpl = string(PipelineDiagram.detail(csdOnly, []));
    csdOnly.Signals.CSD_Method = "standard";
    hStd = string(PipelineDiagram.detail(csdOnly, []));
    csdOnly.Signals.BadMode = "none";
    hNone = string(PipelineDiagram.detail(csdOnly, []));
    check(contains(hSpl, "bad channels: their potentials are left out, never interpolated") && contains(hSpl, "their sites are still points, estimated from the good sites") ...
        && contains(hStd, "a column with one stops with an error (use spline or kCSD)") && ~contains(hNone, "never interpolated") ...
        && ~contains(hSpl, ">Interpolate bad channels</div>") && ~contains(hSpl, ">Bad channels</div>") && ~contains(hSpl, ">Channel remap</div>"), ...
        'the CSD branch does not interpolate bad channels into its estimate: its box says their potentials are left out, and what the method does');
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', 'HTMLEventData', ...
        struct('nav', 'ConvCSDMethodDropDown,ConvCSDGridDropDown', 'title', 'Estimate the CSD')));
    check(app.Tabs.SelectedTab == app.TabSignals && app.SigSettingsTabs.SelectedTab == app.SigCSDTab, ...
        'a click on the CSD estimate box opens the Signals tab on its CSD tab');
    app.SigSettingsTabs.SelectedTab = app.SigLFPTab;
    drift = struct('nav', 'ks4.nblocks,ks4.sig_interp,ks4.binning_depth,ks4.dmin,ks4.dminx', 'title', 'Drift correction');
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', 'HTMLEventData', drift));
    check(app.Tabs.SelectedTab == app.TabSorting && numel(app.FlowHighlight) == 5 ...
        && isequal(app.ParamControls.nblocks.FontColor, [0.15 0.45 0.80]) && app.ParamControls.dmin.FontWeight == "bold" ...
        && contains(app.StatusBar.Text, "Drift correction is set on the Sorting tab"), ...
        'a click in the Diagram opens the first control''s tab, marks every control of the box and says where it went');
    app.ArtSettingsTabs.SelectedTab = findobj(app.ArtSettingsTabs.Children, 'flat', 'Tag', 'detection');
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', 'HTMLEventData', ...
        struct('nav', 'ArtRefDropDown,ArtRefLowField', 'title', 'Common reference')));
    check(app.Tabs.SelectedTab == app.TabArtifacts && string(app.ArtSettingsTabs.SelectedTab.Tag) == "reference" ...
        && app.ArtRefDropDown.FontWeight == "bold", ...
        'a box whose setting is on one of the Artifacts tab''s settings tabs shows that tab too (openSetting)');
    app.ArtSettingsTabs.SelectedTab = findobj(app.ArtSettingsTabs.Children, 'flat', 'Tag', 'detection');
    app.selectTab(app.TabSorting);
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', 'HTMLEventData', drift));
    app.selectTab(app.TabFlow);
    check(isempty(app.FlowHighlight) && app.ParamControls.nblocks.FontWeight == "normal" ...
        && isequal(app.ParamControls.nblocks.FontColor, app.ParamControls.nt.FontColor), ...
        'the marks come off when the tab changes');
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', ...
        'HTMLEventData', struct('nav', 'NoSuchField', 'title', 'Gone')));
    check(app.Tabs.SelectedTab == app.TabFlow && contains(app.StatusBar.Text, "no setting to open"), ...
        'a box pointing at a control that no longer exists says so instead of navigating');
end

if S.sec("1a2", "Diagram: the data-flow overview")
    flowShown();
    flowOn = allOn;
    flowOn.Behavior.Enabled = true;
    flowOn.Analysis.Enabled = true;
    flowOn.Transfer.Enabled = true; flowOn.Transfer.Destination = fullfile(root, 'copies');
    app.applyConfig(flowOn);
    app.FlowViewDropDown.Value = "overview";
    app.onFlowViewChanged();
    ov = string(app.FlowHTML.HTMLSource);
    check(contains(ov, "Preprocessing data flow: gui test") && contains(ov, "<svg class=""flow""") ...
        && count(ov, "<g class=""node c-") == 12 && count(ov, "<g class=""edge ") == 26 ...
        && app.FlowLayoutDropDown.Enable == "off" && startsWith(app.FlowSummaryLabel.Text, "8 of 8 steps enabled") ...
        && string(AppPrefs.getpref(g, 'DiagramView')) == "overview", ...
        ['View "Data-flow overview": a box per input and step and Copy outputs, 26 arrows between them, Layout off, ' ...
        'all 8 steps counted (Copy outputs is no step); saved as a preference']);
    [~, ~, M] = app.flowOverviewHTML();
    [nCross, nOverlap, nThrough, nBadEnd] = flowGeometry(M);
    check(nThrough == 0 && nOverlap == 0 && nBadEnd == 0 && nCross <= 17, sprintf(['the overview''s arrows never run ' ...
        'through a box or share a stretch between sources and each ends on its target''s top (%d crossing(s), at most 17)'], nCross));
    targets = unique(strip(split(join(string(regexp(ov, '(?<=data-nav=")[^"]+', 'match')), ","), ",")));
    missing = targets(arrayfun(@(t) isempty(app.flowNavControls(t)), targets));
    msg = sprintf('every one of the %d controls the overview''s boxes point at exists', numel(targets));
    if ~isempty(missing); msg = msg + " (missing: " + join(missing, ", ") + ")"; end
    check(numel(targets) > 30 && isempty(missing) && contains(ov, "sendEventToMATLAB('navigate'"), msg);
    reads = @(M, a, b) M.edges([M.edges.from] == a & [M.edges.to] == b).on;
    check(reads(M, "artifacts", "signals") && reads(M, "artifacts", "spikes") && reads(M, "behavior", "export") ...
        && ~any([M.edges.from] == "spikes" & [M.edges.to] == "export") ...
        && ~any([M.edges.dim]) && ~any([M.edges.from] == "sorting" & [M.edges.to] == "spikes") ...
        && all(arrayfun(@(s) reads(M, s, "analysis"), ["behavior" "signals" "sorting" "spikes"])) ...
        && all(arrayfun(@(s) reads(M, s, "transfer"), ["analysis" "behavior" "signals" "export" "artifacts" "sorting" "spikes"])), ...
        ['with every step on, Signals and Spikes read the artifact periods, Export the behavior file (never the spikes), ' ...
        'Analysis (no config yet) all four outputs, Copy outputs every file written; Spikes never reads the sort']);
    flowNoCopy = flowOn; flowNoCopy.Transfer.Enabled = false;
    app.applyConfig(flowNoCopy);
    [~, ~, M] = app.flowOverviewHTML();
    check(all([M.edges([M.edges.to] == "transfer").dim]) && ~any([M.edges([M.edges.to] ~= "transfer").dim]), ...
        'Copy outputs off: its box and the arrows into it fade');
    app.FlowHideCheckBox.Value = true;
    app.onFlowHideChanged();
    [ovH, ~, M] = app.flowOverviewHTML();
    [nCross, nOverlap, nThrough] = flowGeometry(M);
    check(~contains(ovH, "data-id=""transfer""") && numel(M.edges) == 19 && nCross <= 6 && nOverlap == 0 && nThrough == 0, ...
        'Copy outputs off and Hide unused: the overview is the one without it (19 arrows, at most 6 crossings)');
    app.FlowHideCheckBox.Value = false;
    app.onFlowHideChanged();
    app.applyConfig(flowOn);
    app.FlowDirectionDropDown.Value = "horizontal";
    app.onFlowLayoutChanged();
    ovLR = string(app.FlowHTML.HTMLSource);
    [~, ~, M] = app.flowOverviewHTML();
    [nCross, nOverlap, nThrough, nBadEnd] = flowGeometry(flippedModel(M));
    check(contains(ovLR, "data-key=""overview_lr"" data-initial=""fit""") && count(ovLR, "<g class=""edge ") == 26 ...
        && nThrough == 0 && nOverlap == 0 && nBadEnd == 0 && nCross <= 17 ...
        && string(AppPrefs.getpref(g, 'DiagramDirection')) == "horizontal", sprintf(['Direction "Left to right": the overview runs ' ...
        'left to right, no arrow through a box or sharing a stretch, each ending on its target''s left (%d crossing(s), at most 17); saved as a preference'], nCross));
    app.onFlowNavigate(struct('HTMLEventName', 'zoom', 'HTMLEventData', ...
        struct('key', 'overview_lr', 'auto', [], 'scale', 0.8, 'x', 5, 'y', 6)));
    app.refreshFlowChart();
    check(isstruct(app.FlowHTML.Data) && app.FlowHTML.Data.key == "overview_lr" && app.FlowHTML.Data.scale == 0.8, ...
        'each direction keeps its own zoom');
    app.FlowViewDropDown.Value = "detail";
    app.onFlowViewChanged();
    dtLR = string(app.FlowHTML.HTMLSource);
    check(contains(dtLR, "<body class=""lr"">") && contains(dtLR, "data-key=""detail_tree_lr"" data-initial=""actual"" data-anchor=""left"">") ...
        && contains(string(app.flowChartHTML(Direction="vertical")), "data-key=""detail_tree"" data-initial=""actual"">"), ...
        'Every parameter too: its tree runs left to right, opening on the recording at its left; a saved page follows the Direction');
    app.FlowViewDropDown.Value = "overview";
    app.FlowDirectionDropDown.Value = "vertical";
    app.onFlowViewChanged();
    flowOff = flowOn;
    flowOff.Signals.BlankArtifacts = false; flowOff.Sorting.Enabled = false; flowOff.Spikes.ArtifactMode = "none";
    flowOff.Export.Formats = strings(1, 0);
    app.applyConfig(flowOff);
    [ovOff, sumOff, M] = app.flowOverviewHTML();
    check(~reads(M, "artifacts", "signals") && ~reads(M, "artifacts", "spikes") && ~reads(M, "behavior", "export") ...
        && all([M.edges([M.edges.to] == "sorting").dim]) && ~any([M.edges([M.edges.to] ~= "sorting").dim]) ...
        && contains(ovOff, "<g class=""edge c-artifacts off"" data-from=""artifacts"" data-to=""signals"">") ...
        && contains(ovOff, ">No format ticked</text>") && startsWith(sumOff, "7 of 8") ...
        && contains(string(app.FlowHTML.HTMLSource), ">No format ticked</text>"), ...
        'the reads a config leaves off are dashed, the arrows into a disabled step fade with it, and the shown chart follows edits');
    flowNS = flowOn; flowNS.Behavior.Search = false;
    app.applyConfig(flowNS);
    [ovNS, ~, M] = app.flowOverviewHTML();
    check(contains(ovNS, "associated by hand; no search") && contains(ovNS, "associated session") ...
        && ~contains(ovNS, "matched by name") && reads(M, "epsych", "behavior") ...
        && app.BehSearchDirsField.Enable == "off" && app.BehOverwriteCheckBox.Enable == "off" ...
        && app.BehFindButton.Text == "Write behavior for ticked" && ~app.gatherConfig().Behavior.Search, ...
        'Behavior.Search off: the overview draws the associated sessions with no search, the search controls gray out and the step button writes');
    app.FlowViewDropDown.Value = "detail";
    app.onFlowViewChanged();
    check(app.FlowLayoutDropDown.Enable == "on" && contains(string(app.FlowHTML.HTMLSource), "Preprocessing diagram: gui test") ...
        && string(AppPrefs.getpref(g, 'DiagramView')) == "detail", 'back on "Every parameter": the detail chart, with Layout on again');
    app.applyConfig(loaded);
    app.selectTab(app.TabProject);
    g2 = app.gatherConfig();
    check(g2.isequalConfig(app.Config) && isequaln(g2.toStruct(), cfg.toStruct()), 'gatherConfig reproduces the loaded config exactly');
    check(~startsWith(app.Fig.Name, "*") && contains(app.Fig.Name, "gui_test.json"), 'title shows the file and no unsaved marker');

    % the Export tab's format box, both ways: NWB is the only one
    app.ExpNWBCheckBox.Value = false;
    gN = app.gatherExportSection();
    check(isempty(gN.Formats), 'the NWB box off: no format');
    app.ExpNWBCheckBox.Value = true;
    gN = app.gatherExportSection();
    check(isequal(gN.Formats, "nwb") && ~any(isfield(gN, {'IncludeDetected' 'Validate' 'MatVersion' 'EpochSource'})), ...
        'the NWB box adds the nwb format; the section has no toolbox or epoch settings');
    nc = app.Config.Export; nc.Formats = strings(1, 0);
    app.applyExportSection(nc);
    check(~app.ExpNWBCheckBox.Value && ~isprop(app, 'ExpChronuxCheckBox') && ~isprop(app, 'ExpEpochsToWorkspaceButton'), ...
        'applyExportSection clears the NWB box; the toolbox boxes and Epochs to workspace are gone');
    app.applyExportSection(app.Config.Export);

    % the artifact periods in the signals: the Signals tab's switch and the Artifacts tab's use
    app.SigBlankArtifactsCheckBox.Value = false;
    app.ArtApplySignalsCheckBox.Value = false;
    check(~app.gatherConvertConfig().BlankArtifacts && ~app.gatherArtifactsSection().ApplyToSignals, ...
        'the Signals erase switch and the Artifacts tab''s signals use reach their sections');
    app.applyConvertConfig(app.Config.Signals);
    app.applyArtifactsSection(app.Config.Artifacts);
    check(app.SigBlankArtifactsCheckBox.Value && app.ArtApplySignalsCheckBox.Value, ...
        'applying the sections puts both back on (the defaults)');
end

if S.sec("1b", "Help menu: wiki pages")
    items = flip(string({app.HelpMenu.Children.Text}));
    check(isequal(items(1:3), ["Help for this tab" "Documentation home" "Keyboard shortcuts and right-click menus"]) && numel(items) == 16 ...
        && isequal(items(11:16), ["Lab Database Help" "Help: the lamp" "Help: the Database window" "Report an issue on GitHub..." "Request a feature on GitHub..." "About EphysPipelineApp"]) ...
        && app.helpURL("") == app.WikiURL && app.helpURL("Quick-Start") == app.WikiURL + "/Quick-Start", ...
        'the Help menu opens the tab''s page, the wiki home, lists the shortcuts, opens the guides, the lab database''s help, the two GitHub issue items and About');
    v = ephysVersion();
    check(~isempty(regexp(v.Version, '^\d+\.\d+\.\d+$', 'once')) && startsWith(v.Text, v.Version) ...
        && (v.Commit == "" || contains(v.Text, "commit " + v.Commit)) && isfolder(v.Folder + "/pipeline"), ...
        'ephysVersion gives the release number, the git commit and the repository folder');
    tabPages = strings(1, numel(app.TabList));
    for k = 1:numel(app.TabList)
        app.Tabs.SelectedTab = app.TabList(k);   % helpURL reads only the selection; no tab-change refresh needed
        tabPages(k) = app.helpURL("tab");
    end
    app.Tabs.SelectedTab = app.TabProject;
    check(numel(tabPages) == 16 && numel(unique(tabPages)) == 16 && all(startsWith(tabPages, app.WikiURL + "/")) ...
        && ~any(endsWith(tabPages, "/App-Overview")), 'every tab has its own wiki page');
end

if S.sec("1b2", "messages, run confirmation, tab signs, banner, empty state")
    wasCapturing = AppDialog.capture(true);
    restoreCapture = onCleanup(@() AppDialog.capture(wasCapturing));
    AppDialog.captured(Clear=true);
    app.selectTab(app.TabRun);
    app.alertNoProject("Show plan");
    A = AppDialog.captured(Clear=true);
    check(numel(A) == 1 && A.Message == AppDialog.noProject() && startsWith(A.Message, "No project is loaded. On the Project tab") ...
        && A.Title == "Show plan" && any(string(A.Options) == "Go to Project tab"), ...
        'no project: the one message, with a Go to Project tab button when another tab is shown');
    app.selectTab(app.TabProject);
    app.alertNoProject("Scan");
    A = AppDialog.captured(Clear=true);
    check(isempty(A.Options), 'on the Project tab the no-project alert has no Go to button');
    if isempty(app.Project) || app.Project.NumDatasets == 0
        app.refreshSortingLabel();
        app.syncToolsPanel();
        app.syncSourcePanel();
        app.refreshCleanupScope();
        labelTexts = string({app.SortResultsLabel.Text, app.ToolsTargetLabel.Text, app.SourceNoteLabel.Text, ...
            app.CleanupScopeLabel.Text});
        check(all(labelTexts == AppDialog.noProject()), ...
            'no project: the Sorting, Project (Tools, Source settings) and Clean up labels read the one message');
        app.selectTab(app.TabSorting);
        app.onUseSortingFolder();
        A = AppDialog.captured(Clear=true);
        check(isscalar(A) && A.Message == AppDialog.noProject() && A.Title == "Sorting" ...
            && any(string(A.Options) == "Go to Project tab"), 'an action that needs a project says so in the one alert');
        app.selectTab(app.TabProject);
    end
    check(contains(string(app.RunResultsTable.Tooltip), "right-click") && contains(string(app.CleanupTable.Tooltip), "right-click") ...
        && contains(string(app.ReviewDatasetTable.Tooltip), "right-click"), ...
        'the Run results, Clean up and Review tables say in their tooltips how to sort and clear the sort');
    app.reportFailure("Detect artifacts", "detect artifacts", "recA", MException("test:boom", "it broke"), "run Signals first");
    A = AppDialog.captured(Clear=true);
    check(A.Message == AppDialog.failure("detect artifacts", "recA", "it broke", Try="run Signals first", Details="Run tab > Log") ...
        && contains(A.Message, "Could not detect artifacts on recA.") && contains(A.Message, "Try: run Signals first.") ...
        && contains(A.Message, "Details: Run tab > Log") && app.LastError.message == "it broke" ...
        && contains(string(app.RunLogArea.Value), "could not detect artifacts on recA: it broke"), ...
        'a failure reads Could not <action> on <dataset>, the message, Try and Details, and is logged');
    app.LastError = MException.empty(0, 1);
    app.LastErrorTime = NaT;

    R = EphysPipeline.emptyResults();
    R(1, :) = {"sorting", "recA", "error", "no sorted units", "", 0};
    R(2, :) = {"sorting", "recB", "done", "", "", 1};
    app.alertFailedDatasets(R);
    A = AppDialog.captured(Clear=true);
    check(numel(A) == 1 && startsWith(A.Message, "1 of 2 datasets failed:") && contains(A.Message, "recA (sorting: no sorted units)") ...
        && isequal(string(A.Options), ["Show results" "Show log" "Close"]), ...
        'a run with failures ends with k of n datasets failed, each with its step and message, and buttons to the results and the log');
    app.alertFailedDatasets(R(2, :));
    check(isempty(AppDialog.captured()), 'no failures: no alert');
    % shown for real (capture off): buttons need uiconfirm, since uialert takes no Options
    alertFig = uifigure("Visible", "on");
    closeAlertFig = onCleanup(@() delete(alertFig));
    AppDialog.capture(false);
    try
        AppDialog.alert(alertFig, "m", "t", "Icon", "warning", "Options", ["A" "B"], "DefaultOption", 1, ...
            "CancelOption", 2, "Modal", false, "CloseFcn", @(~, ~) []);
        AppDialog.alert(alertFig, "m", "t", "Icon", "warning", "Modal", false);
        AppDialog.alertNoProject(alertFig, @() []);
        shownOK = true;
    catch err
        shownOK = false;
        fprintf('  shown alert failed: %s\n', err.message);
    end
    AppDialog.capture(true);
    clear closeAlertFig
    check(shownOK, 'an alert with buttons (Options) and a plain one show without an error');

    app.RunActive = true;
    app.runPipeline(Confirm=false);
    app.RunActive = false;
    A = AppDialog.captured(Clear=true);
    check(numel(A) == 1 && contains(A.Message, "already in progress"), 'a run refuses to start while one goes, by an alert');

    workersWas = app.RunMaxWorkersField.Value;
    app.RunMaxWorkersField.Value = 'abc';
    go = app.confirmDiscard();
    A = AppDialog.captured(Clear=true);
    app.RunMaxWorkersField.Value = workersWas;
    check(~go && isscalar(A) && A.Title == "Unsaved changes" && contains(A.Message, "Max workers ""abc"" is not a number."), ...
        'with a field that does not parse, close / New / Open do not go on, and an alert names the field');

    AppPrefs.setpref(app.PrefGroup, 'ConfirmRun', false);
    check(app.confirmRun("spikes", 3) == "run", 'with Don''t ask again set, the run question is not asked');
    AppPrefs.rmpref(app.PrefGroup, 'ConfirmRun');
    check(~isempty(app.ConfirmRunMenu) && app.ConfirmRunMenu.Text == "Ask before running", 'Run > Ask before running turns the question back on');

    check(app.RunPlanButton.Text == "Show plan" && app.RunDryButton.Text == "Rehearse (no files)" ...
        && app.SelectNoneButton.Text == "Clear all ticks" && contains(strjoin(string(app.RunDryButton.Tooltip), " "), "Not a plan"), ...
        'Show plan, Rehearse (no files) and Clear all ticks are named for what they do');

    dryWas = app.DryRunCheckBox.Value;
    app.DryRunCheckBox.Value = true;
    app.syncRunBanner();
    bannerGrid = app.RunBanner.Parent;   % (g is the prefs group)
    on = logical(app.RunBanner.Visible) && bannerGrid.RowHeight{app.RunBanner.Layout.Row} > 0;
    app.DryRunCheckBox.Value = false;
    app.syncRunBanner();
    off = ~logical(app.RunBanner.Visible) && bannerGrid.RowHeight{app.RunBanner.Layout.Row} == 0;
    app.DryRunCheckBox.Value = dryWas;
    app.syncRunBanner();
    check(on && off, 'a red banner on the Run tab shows while the Sorting tab''s Dry run box is ticked');

    rootWas = app.RootPathField.Value;
    app.RootPathField.Value = '';
    app.onConfigChanged();
    app.setStatus("test");   % a status without a hint of its own: the tab's reason takes the right side
    app.syncTabStrip();
    k = find(app.TabList == app.TabProject);
    check(app.TabState(k) == "error" && app.TabButtons(k).Text == "Project x" && startsWith(string(app.StatusHint.Text), "x "), ...
        'a red tab reads "Project x" and the status bar says why while it is shown');
    app.selectTab(app.TabRun);
    app.selectTab(app.TabProject);
    check(startsWith(string(app.StatusHint.Text), "x "), 'the reason shows again when the tab is selected again');
    app.RootPathField.Value = rootWas;
    app.onConfigChanged();
    okGlyph = true;
    for j = 1:numel(app.TabList)
        want = string(app.TabList(j).Title) + ternary1(app.TabState(j) == "warn", " !", ternary1(app.TabState(j) == "error", " x", ""));
        okGlyph = okGlyph && string(app.TabButtons(j).Text) == want;
    end
    check(okGlyph, 'every tab''s text carries the glyph of its state: ! amber, x red, none otherwise');

    iss = table("project", "Root", "error", "Project root is empty.", 'VariableNames', {'Step', 'Field', 'Severity', 'Message'});
    iss(2, :) = {"sorting", "MaxConcurrent", "error", "MaxConcurrent must be a whole number >= 1."};
    app.showIssues(iss);
    app.selectTab(app.TabRun);
    app.onIssueActivated(struct('InteractionInformation', struct('Row', 1, 'Column', 1)));
    check(app.Tabs.SelectedTab == app.TabProject && contains(string(app.StatusBar.Text), "project > Root"), ...
        'a double-click on an issue shows the tab of the setting it is about');
    app.selectTab(app.TabProject);
    app.onIssueActivated(struct('InteractionInformation', struct('Row', 2, 'Column', 1)));
    check(app.Tabs.SelectedTab == app.TabRun && contains(string(app.StatusBar.Text), "sorting > MaxConcurrent"), ...
        'an issue about the runs at once opens the Run tab''s control');
    app.clearFlowHighlight();
    app.showIssues(table('Size', [0 4], 'VariableTypes', {'string', 'string', 'string', 'string'}, ...
        'VariableNames', {'Step', 'Field', 'Severity', 'Message'}));

    app.OEEventStreamField.Value = 'NIDAQ';
    A1 = app.gatherAcquisitionSection();
    app.OEEventStreamField.Value = '';
    app.applyAcquisitionSection(A1);
    check(A1.OpenEphys.EventStream == "NIDAQ" && app.OEEventStreamField.Value == "NIDAQ", ...
        'the Open Ephys Event stream field is the config''s Acquisition.OpenEphys.EventStream');
    app.OEEventStreamField.Value = '';
    app.ArtCommonModeUnrefCheckBox.Value = false;
    check(~app.gatherArtifactsSection().CommonModeUnreferenced, 'the common-mode box is Artifacts.CommonModeUnreferenced');
    app.ArtCommonModeUnrefCheckBox.Value = true;

    app.onShowShortcuts();
    check(isvalid(app.ShortcutsFig) && contains(strjoin(string(findall(app.ShortcutsFig, 'Type', 'uitextarea').Value), newline), "Right-click menus"), ...
        'Help > Keyboard shortcuts and right-click menus lists the keys and the menus');
    delete(app.ShortcutsFig);

    app.syncProjectEmptyState();
    hasData = ~isempty(app.Project) && app.Project.NumDatasets > 0;
    check(logical(app.ProjectEmptyPanel.Visible) == ~hasData && logical(app.DatasetsTable.Visible) == hasData ...
        && numel(app.ProjectEmptyButtons) == 3 && app.ProjectEmptyButtons(2).Text == "Scan" ...
        && app.ProjectEmptyButtons(3).Text == "Try with made-up data", ...
        'the Project tab shows the empty-state card until a project is scanned, the table after');

    sp = AppSplash("t", "a", 1, Show=false);
    sp.offerSkip();
    check(~sp.skipRequested() && ~sp.Skipped, 'a splash without a window offers no skip and is never skipped');
end

if S.sec("1c", "Help menu: GitHub issue and feature request")
    bug = app.issueReport("bug", Description="the Spikes step stops here");
    check(contains(bug, "### What happened") && contains(bug, "the Spikes step stops here") ...
        && contains(bug, "### Steps to reproduce") && contains(bug, "<summary>System</summary>") ...
        && contains(bug, "MATLAB") && contains(bug, "<summary>Pipeline options</summary>") ...
        && contains(bug, "gui test") && contains(bug, "<summary>Config JSON</summary>") ...
        && contains(bug, """schema""") && contains(bug, "<summary>Logs</summary>"), ...
        'a bug report carries the description, the system, the config and the logs');
    feat = app.issueReport("feature", Description="a button that stitches", System=false, Config=false, Logs=false);
    check(contains(feat, "### What would you like to be able to do") && contains(feat, "a button that stitches") ...
        && ~contains(feat, "<details>") && ~contains(feat, "### What happened") ...
        && ~contains(feat, string(proj)), 'a feature request keeps only what is ticked: no system, config or logs');
    app.LastError = MException("EphysPipelineApp:test", "synthetic failure");
    app.LastErrorTime = datetime('now');
    err = app.issueReport("bug", System=false, Config=false);
    check(contains(err, "**Last run error**") && contains(err, "synthetic failure") ...
        && ~contains(app.issueReport("bug", System=false, Config=false, Logs=false), "synthetic failure"), ...
        'the last run error and its stack go with the report, unless the logs are unticked');
    app.LastError = MException.empty(0, 1);
    app.LastErrorTime = NaT;
    [url, cut] = app.issueURL("bug", "a title", "line one" + newline + "line two");
    check(startsWith(url, app.RepoURL + "/issues/new?") && contains(url, "title=a%20title") ...
        && contains(url, "body=line%20one%0Aline%20two") && contains(url, "labels=bug") ...
        && ~cut && ~contains(url, " ") && ~contains(url, newline), ...
        'the issue address is the prefilled form, percent-encoded');
    check(contains(app.issueURL("feature", "t", "b"), "labels=enhancement"), ...
        'a feature request is filed as an enhancement');
    [long, cut] = app.issueURL("bug", "t", join(repmat("0123456789", 1, 2000), newline));
    check(cut && strlength(long) <= 7000 && contains(long, "was%20too%20long%20for%20the%20address"), ...
        'a report too long for the address is cut and says so in the body');
end

if S.sec("1c2", "Toolbar: the menus' most used commands")
    tools = flip(app.Toolbar.Children);
    tags = string({tools.Tag});
    check(isequal(tags, ["new" "open" "save" "validate" "plan" "run" "dryrun" "cancel" "manifest" "analysisapp" "copyanalysis" "channelmapper" "help"]) ...
        && isequal(find(logical([tools.Separator])), [4 9 10 13]) ...
        && all(isfile(fullfile(here, 'icons', 'toolbar', tags + ".svg"))), ...
        'the toolbar holds the config, run, dataset, app and help commands in groups, each with its icon');
    if ismac; modifier = "Cmd+"; else; modifier = "Ctrl+"; end
    tips = string({tools.Tooltip});
    menuItems = findall(app.Fig, 'Type', 'uimenu');
    keyed = menuItems(strlength(string({menuItems.Accelerator})) > 0);
    named = erase(string({keyed.Text}), "...") + " (" + modifier + string({keyed.Accelerator}) + ")";
    check(numel(keyed) == 4 && all(ismember(named, tips)) && nnz(contains(tips, "(" + modifier)) == numel(keyed) ...
        && all(strlength(tips) > 0), ...
        'every menu shortcut is on the toolbar, named in its tool''s tooltip, and no tooltip names another');
    check(app.ToolbarRunTool.Enable == "on" && app.ToolbarDryRunTool.Enable == "on" && app.ToolbarCancelTool.Enable == "off", ...
        'Run pipeline and Dry run are on, Cancel off, while no Run goes');
end

if S.sec("1c3", "Button icons: the tabs' buttons show icons, white on the colored ones; a button without text has a tooltip")
    inRoot = fullfile('icons', 'buttons');   % analysis/icons/buttons (buttonIcon, tools/makeButtonIcons.py)
    btn = findall(app.Fig, 'Type', 'uibutton', '-or', 'Type', 'uistatebutton');
    btn = btn(~ismember(btn, app.TabButtons));   % the tab strip has icons of its own (pipeline/icons/tabs)
    paths = strings(size(btn));
    for i = 1:numel(btn)
        if ischar(btn(i).Icon) || isstring(btn(i).Icon); paths(i) = string(btn(i).Icon); end
    end
    mine = contains(paths, inRoot);
    must = [app.CopyFindButton app.CopyPreviewButton app.CopyRunButton app.CopyScheduleSaveButton app.ScanButton app.BrowseRootButton ...
        app.TagsButton app.VariablesButton app.ToolsManifestButton app.TrialsLoadButton app.TrialsApproveButton app.TrialsWriteButton ...
        app.BrowseProbeFolderButton app.AssignSelectedButton app.ApplyProbeRulesButton app.ArtDetectButton app.ArtManualButton ...
        app.ArtMeasureButton app.ArtViewShadeButton app.ICAComponentsButton app.RunStepSortingButton app.SortPhyButton ...
        app.RunStepSignalsButton app.RunStepSpikesButton app.SpkPreviewButton app.RunStepExportButton app.RunStepAnalysisButton ...
        app.FlowRefreshButton app.RunValidateButton app.RunPlanButton app.RunDryButton app.RunButton app.RunCancelButton ...
        app.LoadReviewButton app.ReviewPhyButton app.VizPhyButton app.VizPlotButton app.VizToolbarButtons app.VizHelpButton ...
        app.SynthPreviewButton app.SynthGenerateButton app.CleanupPreviewButton app.CleanupRunButton app.CleanupSelectButtons(:)'];
    hasIcon = arrayfun(@(b) contains(string(b.Icon), inRoot), must);
    check(all(hasIcon) && all(isfile(paths(mine))), ...
        'the main buttons of every tab show an icon of analysis/icons/buttons, each a file');
    light = contains(paths, fullfile(inRoot, 'light'));
    colored = arrayfun(@(b) isequal(b.FontColor, [1 1 1]), btn);
    check(isequal(light(mine), colored(mine)), ...
        'a colored button (primary, confirm, danger) shows the white twin of its icon, every other button the dark one');
    bare = arrayfun(@(b) strlength(strjoin(string(b.Text), "")) == 0, btn);
    tipped = arrayfun(@(b) strlength(strjoin(string(b.Tooltip), " ")) > 0, btn);
    check(any(bare) && all(mine(bare)) && all(tipped(bare)), ...
        'a button without text shows an icon, and its tooltip names it');
    runIcons = arrayfun(@(b) string(b.Icon), [app.RunStepSortingButton app.RunStepSignalsButton app.RunStepSpikesButton ...
        app.RunStepExportButton app.RunStepAnalysisButton app.RunButton]);
    browse = [app.BrowsePythonButton app.BrowseBinDirButton app.ConvBrowseOutputButton app.SpkBrowseOutputButton ...
        app.ExpBrowseOutputButton app.AnaBrowseButton app.RunTransferBrowseButton app.BrowseReviewButton app.CleanupDestButton ...
        app.SynthBrowseOutputButton app.BrowseProbeFolderButton];
    check(isscalar(unique(runIcons)) && endsWith(runIcons(1), fullfile('light', 'run.svg')) ...
        && all(arrayfun(@(b) string(b.Text) == "" && endsWith(string(b.Icon), "browse.svg"), browse)), ...
        'one meaning, one icon: every Run button the play arrow, every browse button beside a field the folder alone');
    was = string(app.CopyRunButton.Icon);
    app.setCopyRunning(true);
    stopIcon = endsWith(string(app.CopyRunButton.Icon), fullfile('light', 'stop.svg'));
    app.setCopyRunning(false);
    check(stopIcon && string(app.CopyRunButton.Icon) == was && endsWith(was, fullfile('light', 'copyFiles.svg')), ...
        'Copy selected shows the stop square while it reads Cancel copy, and its own icon again after');
end

if S.sec("1d", "a config with values the controls cannot show")
    bad = cfg;
    bad.Name = "cannot show";
    bad.Artifacts.Threshold = NaN;            % detection is off: validate lets it pass
    bad.Behavior.MaxStartOffsetMin = 0;       % Behavior is off; the field wants more than 0
    bad.Spikes.Polarity = "nonsense";
    bad.Spikes.Band = 500;                    % one number each, where the tab has two fields
    bad.Spikes.WindowMs = 1;
    shownBand = [app.SpkBandLoField.Value app.SpkBandHiField.Value];
    badFile = fullfile(root, 'cannot_show.json');
    bad.save(badFile);
    ok = app.openConfigFile(badFile);
    check(ok && app.Config.Name == "cannot show" && numel(app.ApplyRejected) == 5 ...
        && contains(join(app.ApplyRejected), "Artifacts.Threshold = NaN") && contains(join(app.ApplyRejected), "Behavior.MaxStartOffsetMin = 0") ...
        && contains(join(app.ApplyRejected), "Spikes.Polarity") && app.Config.Artifacts.Threshold == app.ArtThresholdField.Value ...
        && app.Config.Behavior.MaxStartOffsetMin == app.BehMaxOffsetField.Value && startsWith(app.Fig.Name, "*"), ...
        'a config with values its fields cannot show opens: those are listed, the config holds what the fields show and is marked unsaved');
    check(contains(join(app.ApplyRejected), "Spikes.Band = [500]") && contains(join(app.ApplyRejected), "Spikes.WindowMs = [1]") ...
        && isequal(app.Config.Spikes.Band, shownBand) && numel(app.Config.Spikes.WindowMs) == 2, ...
        'a one-number Spikes.Band or WindowMs is listed too, its two fields kept');
    ok = app.openConfigFile(cfgFile);
    check(ok && isempty(app.ApplyRejected) && ~startsWith(app.Fig.Name, "*") && app.Config.Spikes.Polarity == "negative", ...
        'the good config opens clean again');
end

if S.sec("2", "edits and the unsaved marker")
    detailView();
    app.SpkThresholdField.Value = '1500';
    app.onSpikesControlsChanged();
    check(app.Config.Spikes.Threshold == 1500 && startsWith(app.Fig.Name, "*"), 'a control edit updates the config and marks it unsaved');
    app.RunSignalsCheckBox.Value = true;
    app.RunSignalsCheckBox.ValueChangedFcn(app.RunSignalsCheckBox, []);   % as a click would
    check(app.Config.Signals.Enabled && app.SigEnableCheckBox.Value && tabTip(app, app.TabSignals) ~= "Step disabled.", ...
        'the Run checklist and the step tab stay in sync');
    app.SigEnableCheckBox.Value = false;
    app.onConvertControlsChanged();
    check(~app.Config.Signals.Enabled && ~app.RunSignalsCheckBox.Value, 'and back');
    % the Signals tab: the step, what it computes and what it overwrites stay above the settings tabs
    sig0 = app.Config.Signals;
    app.applyConvertConfig(EphysPipelineConfig.defaults("Signals"));
    app.onConvertControlsChanged();
    inSettings = @(c) isequal(ancestor(c, 'uitabgroup'), app.SigSettingsTabs);   % else the app's own tab strip
    header = {app.SigEnableCheckBox, app.ConvLFPCheckBox, app.ConvMUACheckBox, app.ConvSPIKECheckBox, app.ConvAUXCheckBox, ...
        app.SigOverwriteLFPCheckBox, app.SigOverwriteMUACheckBox, app.SigOverwriteSPIKECheckBox, app.SigOverwriteAUXCheckBox};
    check(~any(cellfun(inSettings, header)) && inSettings(app.ConvLFPFsField) && inSettings(app.SigRefMUACheckBox) ...
        && app.ConvLFPFsField.Parent.Parent == app.SigLFPTab && app.ConvMUAFsField.Parent.Parent == app.SigMUATab ...
        && app.ConvSpikeFsField.Parent.Parent == app.SigSPIKETab && app.SigICASPIKECheckBox.Parent.Parent == app.SigSPIKETab ...
        && isequal(string({app.SigSettingsTabs.Children.Title}), ["LFP" "MUA (off)" "SPIKE (off)" "AUX (off)" "CSD (off)" "Channels & artifacts" "Output"]) ...
        && ~inSettings(app.ConvCSDCheckBox) && ~inSettings(app.SigOverwriteCSDCheckBox), ...
        'Signals tab: Enable, Compute and Overwrite above a tab per signal type ("(off)" while not computed), then the shared tabs');
    app.ConvMUACheckBox.Value = true; app.SigOverwriteMUACheckBox.Value = true;
    app.onConvertControlsChanged();
    G = app.Config.Signals;
    check(G.MUA && G.MUA_Overwrite && ~G.LFP_Overwrite && app.SigMUATab.Title == "MUA" ...
        && strcmp(app.SigOverwriteSPIKECheckBox.Enable, 'off') && strcmp(app.SigOverwriteMUACheckBox.Enable, 'on') ...
        && contains(app.SigSummaryLabel.Text, "MUA replaced") && contains(app.SigSummaryLabel.Text, "LFP kept"), ...
        'each signal''s Overwrite goes to Signals.<TYPE>_Overwrite, is live while it is computed, and the summary says what is replaced and kept');
    cfgOw = app.Config; cfgOw.Signals.LFP_Overwrite = true; cfgOw.Signals.MUA_Overwrite = false;
    app.applyConvertConfig(cfgOw.Signals);
    check(app.SigOverwriteLFPCheckBox.Value && ~app.SigOverwriteMUACheckBox.Value, 'a config''s per-signal Overwrite shows in the boxes');
    % the CSD: its tab holds the potentials' rate and filters, the estimate and the kCSD settings; every CSD_ field round-trips
    cs = EphysPipelineConfig.defaults("Signals");
    cs.CSD = true; cs.CSD_Overwrite = true; cs.CSD_Reference = true; cs.CSD_ICA = false;
    cs.CSD_Fs = 500; cs.CSD_HighpassOn = true; cs.CSD_HighpassHz = 2; cs.CSD_LowpassOn = true; cs.CSD_LowpassHz = 200;
    cs.CSD_NotchOn = true; cs.CSD_NotchHz = "50, 100"; cs.CSD_NotchBW = 3;
    cs.CSD_Method = "kcsd"; cs.CSD_Layout = "2d"; cs.CSD_Columns = "separate"; cs.CSD_Grid = "step"; cs.CSD_StepUm = 40;
    cs.CSD_Cond = 0.4; cs.CSD_CondTop = 0.2; cs.CSD_DiamMm = 0.7; cs.CSD_SmoothMm = 0.05; cs.CSD_ThreePoint = false;
    cs.CSD_Vaknin = false; cs.CSD_SurfaceMm = 0.15; cs.CSD_KSelect = "lcurve"; cs.CSD_KR = 0.3; cs.CSD_KLambda = 1e-3;
    cs.CSD_KRs = "0.1, 0.2"; cs.CSD_KLambdas = "0, 1e-3"; cs.CSD_KSampleN = 1500; cs.CSD_KH = 2; cs.CSD_KNSources = 800;
    cs.CSD_KSrcType = "step"; cs.CSD_KExtMm = 0.1;
    csdNames = string(fieldnames(cs)); csdNames = csdNames(startsWith(csdNames, "CSD"));
    app.ApplyRejected = strings(1, 0);
    app.applyConvertConfig(cs);
    gc = app.gatherConvertConfig();
    differs = csdNames(~arrayfun(@(n) isequaln(gc.(n), cs.(n)), csdNames));
    check(isempty(differs) && isempty(app.ApplyRejected) && numel(csdNames) == 34 ...
        && app.SigCSDTab.Title == "CSD" && app.ConvCSDFsField.Parent.Parent == app.SigCSDTab ...
        && app.SigRefCSDCheckBox.Parent.Parent == app.SigCSDTab && app.SigICACSDCheckBox.Parent.Parent == app.SigCSDTab ...
        && app.ConvCSDMethodDropDown.Parent.Parent == app.SigCSDTab && app.ConvCSDKRsField.Parent.Parent == app.SigCSDTab, ...
        'the CSD tab: every Signals.CSD* field (' + string(numel(csdNames)) + ') goes into its control and back out unchanged' + ...
        ternary1(isempty(differs), "", " (differs: " + join(differs, ", ") + ")"));
    cn = cs; cn.CSD_CondTop = NaN; cn.CSD_SurfaceMm = NaN; cn.CSD_Method = "spline";
    app.applyConvertConfig(cn);
    gn = app.gatherConvertConfig();
    check(isnan(gn.CSD_CondTop) && isnan(gn.CSD_SurfaceMm) && app.ConvCSDCondTopField.Value == "" && app.ConvCSDSurfaceField.Value == "" ...
        && gn.CSD_Method == "spline", 'a blank Above / Surface depth field is NaN (the tissue''s conductivity; one channel spacing) and back');
    app.ConvCSDSurfaceField.Value = ' 0.25 ';
    app.ConvCSDCondTopField.Value = 'abc';
    check(app.gatherConvertConfig().CSD_SurfaceMm == 0.25 && isnan(app.gatherConvertConfig().CSD_CondTop), ...
        'a number typed in those fields is kept, text that is not a number reads as blank');
    app.ConvCSDSurfaceField.Value = '0,2';   % str2double would read 2 mm
    app.ConvCSDCondTopField.Value = '0.3';
    gk = app.gatherConvertConfig();
    check(isnan(gk.CSD_SurfaceMm) && app.ConvCSDSurfaceField.Value == "" && gk.CSD_CondTop == 0.3 ...
        && app.ConvCSDCondTopField.Value == "0.3" && contains(string(app.StatusBar.Text), '"0,2"'), ...
        'a comma is not a decimal point: the field is emptied (NaN) and the status line quotes what was typed');
    % the method decides what is live
    live = @() reshape(arrayfun(@(c) string(c.Enable) == "on", [app.ConvCSDLayoutDropDown app.ConvCSDColumnsDropDown app.ConvCSDStepUmField ...
        app.ConvCSDCondTopField app.ConvCSDSurfaceField app.ConvCSDDiamField app.ConvCSDSmoothField app.ConvCSDThreePointCheckBox ...
        app.ConvCSDVakninCheckBox app.ConvCSDKSelectDropDown app.ConvCSDKRField app.ConvCSDKLambdaField app.ConvCSDKRsField ...
        app.ConvCSDKLambdasField app.ConvCSDKSampleNField app.ConvCSDKHField app.ConvCSDKNSourcesField app.ConvCSDKSrcTypeDropDown ...
        app.ConvCSDKExtField app.ConvCSDKFolderField app.ConvCSDKPythonField app.ConvCSDKBrowseFolderButton app.ConvCSDKBrowsePythonButton]), [], 1);
    %           Layout Cols Step  CondTop Surf Diam Smooth 3pt Vak | KSel R Lam Rs Lams SampleN H NSrc SrcType Ext Folder Python Browse Browse
    app.applyConvertConfig(cs);   % kCSD, (x, depth) layout, step grid, L-curve
    L1 = live();
    cs2 = cs; cs2.CSD_Method = "kcsd"; cs2.CSD_Layout = "1d"; cs2.CSD_Grid = "sites"; cs2.CSD_KSelect = "fixed";
    app.applyConvertConfig(cs2);
    L2 = live();
    cs3 = cs; cs3.CSD_Method = "spline"; cs3.CSD_Grid = "sites";
    app.applyConvertConfig(cs3);
    L3 = live();
    cs4 = cs3; cs4.CSD_Method = "standard"; cs4.CSD_Grid = "step";
    app.applyConvertConfig(cs4);
    L4 = live();
    cs5 = cs3; cs5.CSD_Method = "delta";
    app.applyConvertConfig(cs5);
    L5 = live();
    cs6 = cs3; cs6.CSD_Method = "step";
    app.applyConvertConfig(cs6);
    L6 = live();
    cs7 = cs; cs7.CSD = false;
    app.applyConvertConfig(cs7);
    L7 = live();
    check(isequal(L1, logical([1 0 1  0 0 0 0 0 0  1 0 0 1 1 1 1 1 1 1 1 1 1 1])') ...
        && isequal(L2, logical([1 1 0  0 0 0 0 0 0  1 1 1 0 0 0 1 1 1 0 1 1 1 1])') ...
        && isequal(L3, logical([0 1 0  1 1 1 1 0 0  0 0 0 0 0 0 0 0 0 0 0 0 0 0])') ...
        && isequal(L4, logical([0 1 1  1 1 0 0 1 1  0 0 0 0 0 0 0 0 0 0 0 0 0 0])') ...
        && isequal(L5, logical([0 1 0  1 1 1 0 1 0  0 0 0 0 0 0 0 0 0 0 0 0 0 0])') ...
        && isequal(L6, logical([0 1 0  1 1 1 1 0 0  0 0 0 0 0 0 0 0 0 0 0 0 0 0])') ...
        && ~any(L7) && app.SigCSDTab.Title == "CSD (off)", ...
        'the CSD tab: each estimate setting is live only for the method, layout, grid and R / lambda choice that uses it; all off while CSD is not computed');
    app.applyConvertConfig(cs);
    app.onConvertControlsChanged();
    check(app.SigCSDTab.Title == "CSD" && strcmp(app.SigOverwriteCSDCheckBox.Enable, 'on') ...
        && strcmp(app.SigRefCSDCheckBox.Enable, 'on') && strcmp(app.SigICACSDCheckBox.Enable, ternary1(app.ICAEnableCheckBox.Value, 'on', 'off')) ...
        && contains(app.SigSummaryLabel.Text, "CSD") && contains(app.SigSummaryLabel.Text, "CSD replaced") ...
        && app.Config.Signals.CSD && app.Config.Signals.CSD_Method == "kcsd" && startsWith(app.Fig.Name, "*"), ...
        'CSD ticked: its tab is titled "CSD", its Overwrite, reference and ICA ticks are live, the summary names it, and the config holds it');
    % the machine's kCSD-python folder and Python are AppPrefs ("CSD"), not config
    app.ConvCSDKFolderField.Value = 'C:\src\kCSD-python';
    app.ConvCSDKFolderField.ValueChangedFcn(app.ConvCSDKFolderField, []);
    app.ConvCSDKPythonField.Value = ' C:\py\python.exe ';
    app.ConvCSDKPythonField.ValueChangedFcn(app.ConvCSDKPythonField, []);
    gm = app.gatherConvertConfig();
    app.onResetConvertConfig();
    gr = app.gatherConvertConfig();
    dflt = EphysPipelineConfig.defaults("Signals");
    check(string(AppPrefs.getpref("CSD", "KCSDFolder")) == "C:\src\kCSD-python" && ischar(AppPrefs.getpref("CSD", "KCSDFolder")) ...
        && string(AppPrefs.getpref("CSD", "KCSDPython")) == "C:\py\python.exe" ...
        && ~any(contains(fieldnames(gm), ["KCSDFolder" "KCSDPython"]), 'all') && isequal(sort(fieldnames(gm)), sort(fieldnames(dflt))), ...
        'the kCSD-python folder and Python are machine settings (AppPrefs group CSD, KCSDFolder / KCSDPython), kept out of the config');
    check(all(arrayfun(@(n) isequaln(gr.(n), dflt.(n)), csdNames)) && ~gr.CSD && app.SigCSDTab.Title == "CSD (off)" ...
        && app.ConvCSDKFolderField.Value == "C:\src\kCSD-python", ...
        'Reset to defaults puts every CSD setting back (the machine''s kCSD-python settings stay)');
    % an issue of the config check about a CSD setting opens the CSD tab on its control (Run tab > issues; EphysPipelineConfig.validate)
    csdBad = {"CSD_Fs", -1, "ConvCSDFsField"; "CSD_Method", "bogus", "ConvCSDMethodDropDown"; "CSD_Layout", "2d", "ConvCSDLayoutDropDown"; ...
        "CSD_Columns", "x", "ConvCSDColumnsDropDown"; "CSD_Grid", "x", "ConvCSDGridDropDown"; "CSD_StepUm", 1, "ConvCSDStepUmField"; ...
        "CSD_Cond", -1, "ConvCSDCondField"; "CSD_CondTop", -1, "ConvCSDCondTopField"; "CSD_DiamMm", 0, "ConvCSDDiamField"; ...
        "CSD_SmoothMm", -1, "ConvCSDSmoothField"; "CSD_SurfaceMm", -1, "ConvCSDSurfaceField"; "CSD_KSelect", "x", "ConvCSDKSelectDropDown"; ...
        "CSD_KR", 0, "ConvCSDKRField"; "CSD_KLambda", -1, "ConvCSDKLambdaField"; "CSD_KRs", "a", "ConvCSDKRsField"; ...
        "CSD_KLambdas", "-1", "ConvCSDKLambdasField"; "CSD_KSampleN", 0, "ConvCSDKSampleNField"; "CSD_KH", 0, "ConvCSDKHField"; ...
        "CSD_KNSources", 0, "ConvCSDKNSourcesField"; "CSD_KSrcType", "x", "ConvCSDKSrcTypeDropDown"; "CSD_KExtMm", -1, "ConvCSDKExtField"};
    issueOk = true; issueMsg = "";
    for k = 1:size(csdBad, 1)
        cfgI = EphysPipelineConfig(); cfgI.Signals.Enabled = true; cfgI.Signals.CSD = true;
        cfgI.Signals.(csdBad{k, 1}) = csdBad{k, 2};
        II = cfgI.validate();
        II = II(II.Step == "signals" & II.Field == csdBad{k, 1}, :);
        if isempty(II); issueOk = false; issueMsg = issueMsg + " " + csdBad{k, 1} + " (no issue)"; continue; end
        app.showIssues(II(1, :));
        app.selectTab(app.TabRun);
        app.onIssueActivated(struct('InteractionInformation', struct('Row', 1, 'Column', 1)));
        ctl = app.(csdBad{k, 3});
        if ~(app.Tabs.SelectedTab == app.TabSignals && app.SigSettingsTabs.SelectedTab == app.SigCSDTab ...
                && ctl.Parent.Parent == app.SigCSDTab && ctl.FontWeight == "bold")
            issueOk = false; issueMsg = issueMsg + " " + csdBad{k, 1};
        end
        app.clearFlowHighlight();
    end
    cfgI = EphysPipelineConfig(); cfgI.Signals.Enabled = true; cfgI.Signals.CSD = true; cfgI.Signals.CSD_LowpassOn = true; cfgI.Signals.CSD_LowpassHz = 600;
    II = cfgI.validate(); II = II(II.Step == "signals" & startsWith(II.Field, "CSD"), :);   % CSDNyquist
    cfgI = EphysPipelineConfig(); cfgI.Signals.Enabled = true; cfgI.Signals.CSD = true; cfgI.Signals.CSD_NotchOn = true; cfgI.Signals.CSD_NotchHz = "";
    I2 = cfgI.validate(); II = [II; I2(I2.Step == "signals" & startsWith(I2.Field, "CSD"), :)];   % CSDNotch
    for k = 1:height(II)
        app.showIssues(II(k, :));
        app.selectTab(app.TabRun);
        app.onIssueActivated(struct('InteractionInformation', struct('Row', 1, 'Column', 1)));
        if ~(app.Tabs.SelectedTab == app.TabSignals && app.SigSettingsTabs.SelectedTab == app.SigCSDTab)
            issueOk = false; issueMsg = issueMsg + " " + II.Field(k);
        end
        app.clearFlowHighlight();
    end
    check(issueOk && ~isempty(II) && all(ismember(["CSDNyquist" "CSDNotch"], II.Field)), ...
        'a config check issue about a CSD setting (the rate and filters, the method, the tissue, the kCSD settings, the two list fields) opens the CSD tab and marks its control' + issueMsg);
    app.showIssues(table('Size', [0 4], 'VariableTypes', {'string', 'string', 'string', 'string'}, ...
        'VariableNames', {'Step', 'Field', 'Severity', 'Message'}));
    app.selectTab(app.TabSignals);
    % a saved config keeps every CSD_ field (NaN ones too), and the tab shows it again when loaded
    cfgS = EphysPipelineConfig(); cfgS.Signals = cs; cfgS.Signals.CSD_CondTop = NaN;
    fS = fullfile(root, 'csd_roundtrip.json');
    cfgS = cfgS.save(fS);
    cL = EphysPipelineConfig.load(fS);
    app.applyConvertConfig(cL.Signals);
    gS = app.gatherConvertConfig();
    cmp = cs; cmp.CSD_CondTop = NaN;
    differs = csdNames(~arrayfun(@(n) isequaln(cL.Signals.(n), cmp.(n)) && isequaln(gS.(n), cmp.(n)), csdNames));
    check(isempty(differs) && isnan(gS.CSD_CondTop) && app.ConvCSDCondTopField.Value == "", ...
        'a saved config round-trips every CSD_ field (NaN included) through the file and back into the tab' + ...
        ternary1(isempty(differs), "", " (differs: " + join(differs, ", ") + ")"));
    app.applyConvertConfig(sig0);
    app.onConvertControlsChanged();
    app.SortEnableCheckBox.Value = true;
    app.SortSkipExistingCheckBox.Value = true;
    app.SortEnableCheckBox.ValueChangedFcn(app.SortEnableCheckBox, []);   % as a click would
    check(app.Config.Sorting.Enabled && app.Config.Sorting.SkipExisting && app.SortEnableCheckBox.Value ...
        && app.RunSortingCheckBox.Value, 'ticking Enable on the Sorting tab sticks');
    app.SortEnableCheckBox.Value = false;
    app.SortSkipExistingCheckBox.Value = false;
    app.SortEnableCheckBox.ValueChangedFcn(app.SortEnableCheckBox, []);
    app.RunMaxWorkersField.Value = '';
    app.onParallelControlsChanged();
    check(isnan(app.Config.Parallel.MaxWorkers) && app.Config.Parallel.Enabled, 'a blank worker cap means automatic');
    app.RunParallelCheckBox.Value = false;
    app.onParallelControlsChanged();
    check(~app.Config.Parallel.Enabled && strcmp(app.RunMaxWorkersField.Enable, 'off'), 'unticking Parallel disables the worker cap');
    app.RunParallelCheckBox.Value = true;
    app.onParallelControlsChanged();
    [html, ~] = app.flowChartHTML();
    check(contains(html, "Write .bin") && contains(html, "run_kilosort") && ~contains(html, "SpikeInterface"), ...
        'the Sorting diagram shows Kilosort4 on a .bin');
    check(string(app.SortBinDirField.Value) == "" && app.Config.Sorting.BinDir == "" && ~contains(html, "bins (toBin)"), ...
        'the Bin folder is blank by default: the .bin stays in the output folder');
    app.SortBinDirField.Value = '  E:\scratch\bins  ';
    app.SortBinDirField.ValueChangedFcn(app.SortBinDirField, []);   % as an edit would
    [html, ~] = app.flowChartHTML();
    check(app.Config.Sorting.BinDir == "E:\scratch\bins" && contains(html, "in bins (toBin)"), ...
        'the Bin folder field is Sorting.BinDir (trimmed) and shows in the Sorting diagram');
    sB = app.Config.Sorting; sB.BinDir = "F:\other";
    app.applySortingSection(sB);
    check(string(app.SortBinDirField.Value) == "F:\other" && app.gatherSortingSection().BinDir == "F:\other", ...
        'a config''s Sorting.BinDir is shown in the field and read back');
    app.SortBinDirField.Value = '';
    app.SortBinDirField.ValueChangedFcn(app.SortBinDirField, []);
    check(app.Config.Sorting.BinDir == "", 'blanking the Bin folder puts the .bin back in the output folder');
    [html, ~] = app.flowChartHTML();
    check(app.SortBinFilterCheckBox.Value && app.SortBinHighpassField.Value == 300 && app.SortBinLowpassField.Value == 6000 ...
        && app.Config.Sorting.BinFilter && contains(html, "band-pass 300-6000 Hz"), ...
        'the .bin filter is on at 300-6000 Hz by default, and the Sorting diagram says so');
    app.SortBinLowpassField.Value = 0;
    app.SortBinLowpassField.ValueChangedFcn(app.SortBinLowpassField, []);
    [html, ~] = app.flowChartHTML();
    check(app.Config.Sorting.BinLowpassHz == 0 && contains(html, "high-pass 300 Hz"), 'a low-pass of 0: the .bin is high-passed only');
    app.SortBinFilterCheckBox.Value = false;
    app.SortBinFilterCheckBox.ValueChangedFcn(app.SortBinFilterCheckBox, []);
    [html, ~] = app.flowChartHTML();
    check(~app.Config.Sorting.BinFilter && strcmp(app.SortBinHighpassField.Enable, 'off') && strcmp(app.SortBinLowpassField.Enable, 'off') ...
        && contains(html, "broadband (unfiltered)"), 'unticking the filter writes the .bin broadband and disables the cut-offs');
    sF = app.Config.Sorting; sF.BinFilter = true; sF.BinHighpassHz = 250; sF.BinLowpassHz = 5000;
    app.applySortingSection(sF);
    gF = app.gatherSortingSection();
    check(app.SortBinFilterCheckBox.Value && strcmp(app.SortBinLowpassField.Enable, 'on') && gF.BinHighpassHz == 250 && gF.BinLowpassHz == 5000, ...
        'a config''s .bin filter is shown in the controls and read back');
    sF.BinHighpassHz = 300; sF.BinLowpassHz = 6000;
    app.applySortingSection(sF);
    app.onConfigChanged();
    app.ParamControls.tmax.Value = 'abc';
    [~, msg] = app.gatherSortingSection();
    check(msg ~= "", 'an unparseable KS4 field is reported');
    app.ParamControls.tmax.Value = 'Infinity';
    app.ParamControls.drift_smoothing.Value = '1, 2, 3';
    app.onConfigChanged();
    app.ParamControls.drift_smoothing.Value = 'x, 2, 3';
    app.onConfigChanged();
    [sG, msg] = app.gatherSortingSection();
    check(isequal(app.Config.Sorting.KS4.drift_smoothing, [1 2 3]) && isequal(sG.KS4.drift_smoothing, [1 2 3]) ...
        && contains(msg, "drift_smoothing") && contains(app.StatusBar.Text, "drift_smoothing") && ~app.onSaveConfig(), ...
        'a Kilosort4 field that does not parse keeps the value in force (not the default), is reported, and Save refuses');
    app.ParamControls.drift_smoothing.Value = '0.5, 0.5, 0.5';
    app.onConfigChanged();
    K0 = app.Config.Spikes;
    K = K0; K.Threshold = 0.1953125; K.MaxAmplitudeUV = 123.456789; K.EdgePadMs = 0.1;
    app.applySpikesSection(K);
    gK = app.gatherSpikesSection();
    check(strcmp(app.SpkThresholdField.Value, '0.1953125') && gK.Threshold == 0.1953125 ...
        && gK.MaxAmplitudeUV == 123.456789 && gK.EdgePadMs == 0.1, ...
        'numbers in the Spikes text fields are written in full and read back unchanged (0.1953125, not 0.19531)');
    app.applySpikesSection(K0);
    % A comma is refused, never read as a thousands separator ("4,5" would be 45)
    refused = false(1, 4);
    fields = {app.SpkThresholdField, app.SpkMaxAmpField, app.SpkChunkField, app.SpkEdgePadField};
    for k = 1:4
        fields{k}.Value = '4,5';
        try
            app.gatherSpikesSection();
        catch ME
            refused(k) = strcmp(ME.identifier, 'EphysPipelineApp:SpikesNumber') && contains(ME.message, '"4,5" is not a number');
        end
        app.applySpikesSection(K0);
    end
    check(all(refused), 'a number with a comma in a Spikes text field is refused, not read as another number');
    was = app.ReviewCriteriaFields.snrMin.Value;
    app.ReviewCriteriaFields.snrMin.Value = '0,5';
    [sQ, msg] = app.gatherSortingSection();
    check(contains(msg, "snrMin") && isequaln(sQ.Quality.snrMin, app.Config.Sorting.Quality.snrMin), ...
        'a good-unit criterion with a comma is reported and keeps the value in force ("0,5" is not 5)');
    app.ReviewCriteriaFields.snrMin.Value = was;
    was = app.ParamControls.tmax.Value;
    app.ParamControls.tmax.Value = '1,5';
    [sT, msg] = app.gatherSortingSection();
    check(contains(msg, "tmax") && isequaln(sT.KS4.tmax, app.Config.Sorting.KS4.tmax), ...
        'a one-number Kilosort4 text field with a comma is reported ("1,5" is not 15)');
    app.ParamControls.tmax.Value = was;
    app.ArtMethodDropDown.Value = 'microvolts';
    app.onArtifactControlsChanged();
    check(app.ArtThresholdField.Value == 1500 && app.Config.Artifacts.Threshold == 1500, ...
        'switching Method to Absolute microvolts takes its own default threshold (1500 uV), not the running-RMS 9');
    app.ArtThresholdField.Value = 800;
    app.onArtifactControlsChanged();
    app.ArtMethodDropDown.Value = 'commonmode';
    app.onArtifactControlsChanged();
    check(app.ArtThresholdField.Value == 800, 'a threshold typed for the previous method is kept');
    app.ArtMethodDropDown.Value = 'rms';
    app.ArtThresholdField.Value = 1500;
    app.onArtifactControlsChanged();
    check(app.ArtThresholdField.Value == 9 && app.Config.Artifacts.Method == "rms", ...
        'back to running RMS from the common-mode default: 9 robust SDs again');
    A0 = app.Config.Artifacts;
    A2 = A0; A2.Filter = true; A2.FilterType = "bandpass"; A2.FilterCutoff = [300 3000]; A2.FilterOrder = 2;
    app.applyArtifactsSection(A2);
    app.Config.Artifacts = A2;   % as applyConfig leaves it
    app.ArtHighpassField.Value = 400;
    app.onArtifactControlsChanged();
    gA = app.Config.Artifacts;
    check(gA.FilterType == "bandpass" && gA.FilterOrder == 2 && isequal(gA.FilterCutoff, [400 3000]), ...
        'the filter type, order and upper band edge (no control) are kept; the High-pass field sets the band''s lower edge');
    app.ArtHighpassField.Value = 0;
    gZ = app.gatherArtifactsSection();
    check(isequal(gZ.FilterCutoff, [400 3000]) && app.ArtHighpassField.Value == 400 ...
        && contains(app.StatusBar.Text, 'High-pass (Hz)'), ...
        '0 Hz in the High-pass field is not a cut-off: the one in force is kept and shown, and the status line says so');
    A3 = A0; A3.Filter = true; A3.FilterType = "lowpass"; A3.FilterCutoff = 250;
    app.applyArtifactsSection(A3);
    app.Config.Artifacts = A3;
    app.onArtifactControlsChanged();
    check(app.Config.Artifacts.FilterType == "lowpass" && app.Config.Artifacts.FilterCutoff == 250 ...
        && strcmp(app.ArtHighpassField.Enable, 'off'), 'a low-pass filter keeps its cut-off, and the High-pass field is off');
    app.applyArtifactsSection(A0);
    app.Config.Artifacts = A0;
    app.onArtifactControlsChanged();
    artTab = @(tag) findobj(app.ArtSettingsTabs.Children, 'flat', 'Tag', tag);
    % The Reference tab is the Reference section, not part of Artifacts.
    R0 = app.Config.Reference;
    R2 = R0; R2.Mode = "cmr"; R2.BadLow = 0.25; R2.BadHigh = 2.5;
    app.applyReferenceSection(R2);
    refTab = app.ArtRefDropDown.Parent.Parent;
    check(isequaln(app.gatherReferenceSection(), R2) && strcmp(app.ArtRefLowField.Enable, 'on') ...
        && refTab == artTab("reference") && contains(string(refTab.Tooltip), "every step") ...
        && isequaln(app.gatherArtifactsSection(), A0), ...
        'applyReferenceSection / gatherReferenceSection round-trip the Reference tab, described as for every step; the Artifacts section is untouched');
    app.onArtifactControlsChanged();
    check(isequaln(app.Config.Reference, R2) && isequaln(app.Config.Artifacts, A0), ...
        'a reference edit reaches the working config''s Reference section only');
    app.ArtRefLowField.Value = 3;
    app.onArtifactControlsChanged();
    check(~app.Config.Artifacts.Enabled && contains(tabTip(app, app.TabArtifacts), "BadLow"), ...
        'a reference error colors the Artifacts tab with detection off (the reference is read by every step)');
    check(string(artTab("reference").Title) == "Reference x" && contains(string(artTab("reference").Tooltip), "BadLow") ...
        && string(artTab("detection").Title) == "Detection" && string(artTab("badchannels").Title) == "Bad channels", ...
        'the error signs the Reference settings tab alone, its tooltip says why (syncArtSettingsTabs)');
    % A config saved while the adaptive weighted CAR existed: its mode is
    % not offered, so it is reported and the panel keeps what it showed.
    app.ApplyRejected = string.empty(1, 0);
    R3 = R0; R3.Mode = "wcar";
    app.applyReferenceSection(R3);
    check(isequal(app.ArtRefDropDown.ItemsData, {'none', 'car', 'cmr'}) && string(app.ArtRefDropDown.Value) == "cmr" ...
        && isscalar(app.ApplyRejected) && contains(app.ApplyRejected, "Reference.Mode = ""wcar"""), ...
        'the removed weighted CAR is not offered: a saved Reference.Mode "wcar" is reported, the reference shown is kept');
    app.ApplyRejected = string.empty(1, 0);
    app.applyReferenceSection(R0);
    app.onArtifactControlsChanged();
    check(isequaln(app.Config.Reference, R0) && strcmp(app.ArtRefLowField.Enable, 'off') ...
        && tabTip(app, app.TabArtifacts) == "Step disabled." && string(artTab("reference").Title) == "Reference", ...
        'back to no reference: the bounds are off again, and the Reference tab unsigned');
    thr = app.ArtThresholdField.Value;
    app.ArtThresholdField.Value = 0;
    app.onArtifactControlsChanged();
    offTitle = string(artTab("detection").Title);
    app.ArtEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(offTitle == "Detection" && string(artTab("detection").Title) == "Detection x" ...
        && string(artTab("reference").Title) == "Reference", ...
        'a detection error signs the Detection tab only while detection is on, as the main tab strip');
    app.ArtEnableCheckBox.Value = false;
    app.ArtThresholdField.Value = thr;
    app.onArtifactControlsChanged();
end

if S.sec("3", "scan, selection, plan")
    app.onScan();
    T = app.DatasetsTable.Data;
    check(~isempty(app.Project) && app.Project.NumDatasets == 1 && height(T) == 1 && T.Key(1) == "recA_260101_120000" ...
        && contains(T.Sorting(1), "manual"), 'scan fills the table with keys and the sorting association');
    check(~T.Select(1) && app.Config.Project.Selection == "all", 'no ticks = every dataset');
    check(numel(app.DatasetTickedItems) == 1 && string(app.DatasetTickedItems.Text) == "(no datasets ticked)" ...
        && numel(app.DatasetMenuItems) == 1 && isequal(app.DatasetMenu.Children(1:7), [app.DatasetUnstitchItem; app.DatasetStitchItem; app.DatasetVariablesItem; app.DatasetTagsItem; app.DatasetImpedanceItem; app.DatasetManifestItem; app.DatasetAllMenu]), ...
        'the Dataset menu lists no datasets while none is ticked; All datasets lists every one; View manifest and Tags at the bottom');
    app.onSelectDatasets("all");
    check(app.Config.Project.Selection == "list" && isequal(app.Config.Project.Datasets, "recA_260101_120000"), 'ticking rows selects by key');
    check(numel(app.DatasetTickedItems) == 1 && isequal(app.DatasetTickedItems.UserData, 1) && app.DatasetTickedItems.Checked ...
        && isequal(app.DatasetMenu.Children(1:7), [app.DatasetUnstitchItem; app.DatasetStitchItem; app.DatasetVariablesItem; app.DatasetTagsItem; app.DatasetImpedanceItem; app.DatasetManifestItem; app.DatasetAllMenu]), ...
        'a ticked dataset is listed above All datasets, checked when active');
    check(all(arrayfun(@(dd) isequal(dd.ItemsData, {1}) && isequal(dd.Value, 1), app.DatasetPickers)), ...
        'every tab''s Dataset box lists the ticked datasets');
    app.onSelectDatasets("none");
    check(app.SelectedDatasetIdx == 1 && app.DatasetMenuItems(1).Checked && numel(app.DatasetPickers) == 6 ...
        && all(arrayfun(@(dd) isequal(dd.Value, 1), app.DatasetPickers)) && height(app.DatasetsTable.StyleConfigurations) == 1 ...
        && isequal(app.ReviewDatasetRows, 1) && isequal(app.ReviewDatasetTable.Selection, 1), ...
        'the scan makes the dataset active: menu item checked, every tab''s Dataset box set, table row highlighted, its Review Datasets row selected');
    sd = app.SortDatasetDropDown;
    sd.DropDownOpeningFcn(sd, []);   % opening a list reads the active dataset's files again
    check(isscalar(sd.Items) && string(sd.Items{1}) == char(10003) + " recA_260101_120000  (curated in phy: 1 good unit)" ...
        && all(arrayfun(@(dd) dd.UserData.Previous.Enable == "off" && dd.UserData.Next.Enable == "off" ...
            && dd.UserData.ToDo.Enable == "off", app.DatasetPickers)), ...
        'each tab''s Dataset box marks and notes the dataset for its tab (Sorting: ✓ curated in phy, its good units); with one dataset its previous, next and Next ○ buttons are off');
    app.onDatasetCellSelection(struct('Indices', [1 1]));
    check(contains(app.SortResultsLabel.Text, "manual") && strcmp(app.ArtManualButton.Text, "Manual periods (1)..."), ...
        'selecting a row shows its sorting association and counts its manual periods');
    check(isequal(app.SortPhyLamp.Color, [0.2 0.7 0.3]) && startsWith(app.SortPhyLabel.Text, "Modified in phy (saved ") ...
        && contains(app.SortPhyLabel.Text, "labeled 1 good, 1 mua, 1 noise") && startsWith(T.Sorting(1), "phy: 1 good unit,"), ...
        'a sort whose labels phy saved: green phy lamp, the labels counted, and "phy: 1 good unit" in the Project table');
    check(app.SortPhyButton.Text == "Open in phy (curated)" && isequal(app.SortPhyButton.BackgroundColor, [0.16 0.52 0.28]), ...
        'and the Sorting tab''s Open in phy turns green, "Open in phy (curated)"');
    vizNext = app.VizDatasetDropDown.UserData.ToDo;
    check(app.VizPhyButton.Text == "phy" && isequal(app.VizPhyButton.BackgroundColor, [0.16 0.52 0.28]) ...
        && startsWith(app.VizPhyButton.Tooltip, "Curated in phy") && app.VizPhyButton.Parent == vizNext.Parent ...
        && app.VizPhyButton.Layout.Row == vizNext.Layout.Row && app.VizPhyButton.Layout.Column == vizNext.Layout.Column + 1, ...
        'and so does the Visualize tab''s phy button, right of its Dataset box''s Next ○');
    fakePhy = fullfile(root, 'fake phy viz.cmd');
    writelines(["@echo off"; "cd > launched.txt"; "echo %*>> launched.txt"], fakePhy, LineEnding="\r\n");
    phyCmd0 = app.PhyCmdField.Value;
    app.PhyCmdField.Value = ['"' fakePhy '"'];
    app.VizPhyButton.ButtonPushedFcn(app.VizPhyButton, []);
    app.PhyCmdField.Value = phyCmd0;
    marker = fullfile(phyDir, 'launched.txt');
    t0 = tic;
    while toc(t0) < 15 && ~(isfile(marker) && numel(readlines(marker)) >= 3); pause(0.25); end
    L = strings(0, 1);
    if isfile(marker); L = strtrim(readlines(marker)); delete(marker); end
    check(~isempty(L) && strcmpi(L(1), phyDir) && any(L == "template-gui params.py"), ...
        'the Visualize tab''s phy button starts phy in the active dataset''s sort folder');
    app.onViewManifest();
    mv = findall(groot, 'Type', 'figure', 'Name', "Manifest - recA_260101_120000_manifest.json");
    mvT = findall(mv, 'Type', 'uitable');
    mvT = mvT(arrayfun(@(t) any(strcmp(t.ColumnName, 'Section')), mvT));   % the Summary (the Variables tab has two more)
    check(isscalar(mv) && isscalar(mvT) && any(mvT.Data.Field == "Periods" & mvT.Data.Value == "1") ...
        && contains(app.StatusBar.Text, "Opened the manifest of recA_260101_120000"), ...
        'Dataset > View manifest opens the active dataset''s manifest in a viewer');
    close(mv);
    check(~any(isvalid(mv)), 'closing the viewer window closes it');
    clickTool(app, "manifest");
    mv = findall(groot, 'Type', 'figure', 'Name', "Manifest - recA_260101_120000_manifest.json");
    check(isscalar(mv), 'the toolbar''s View manifest opens the same viewer');
    close(mv);
    iv = app.onViewImpedance();
    check(app.DatasetImpedanceItem.Text == "View impedance..." && isa(iv, 'ImpedanceViewer') && iv.File == "" ...
        && isempty(iv.Data) && contains(iv.Ctl.File.Text, "No impedance file") ...
        && contains(app.StatusBar.Text, "No impedance file for recA_260101_120000"), ...
        'Dataset > View impedance on a dataset without an impedance file opens the viewer empty, saying so');
    check(app.ToolsImpedanceButton.Enable == "off", 'Tools > Impedance is off while the dataset has no impedance file');
    delete(iv);
    d1 = app.currentDataset();
    impFile = string(fullfile(d1.Folder, "recA_260101_120500_impedance.csv"));
    nImp = max(d1.NumChannels, 2);
    impLines = "Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms)," + ...
        "Impedance Phase at 1000 Hz (degrees),Series RC equivalent R (Ohms),Series RC equivalent C (Farads)";
    for kImp = 0:nImp - 1
        impLines(end + 1) = sprintf("A-%03d,A-%03d,Port A,1,%g,-70,1e5,5e-10", kImp, kImp, 2e5 + 1e4 * kImp); %#ok<AGROW>
    end
    writelines(impLines, impFile);
    app.syncToolsPanel();
    iv = app.onViewImpedance();
    check(iv.File == impFile && height(iv.Data) == nImp && isequal(iv.Data.HardwareNumber, (0:nImp - 1).') ...
        && height(iv.Ctl.Table.Data) == nImp && contains(app.StatusBar.Text, "Opened the impedance file of recA_260101_120000"), ...
        'Dataset > View impedance opens the impedance file in the dataset''s folder, one table row per channel');
    delete(iv);
    app.onOpenTool("impedance");
    ivf = findall(groot, 'Type', 'figure', 'Tag', 'ImpedanceViewer');
    check(app.ToolsImpedanceButton.Enable == "on" && isscalar(ivf) && app.ToolsImpedanceButton.Text == "Impedance" ...
        && contains(app.StatusBar.Text, "Opened the impedance file of recA_260101_120000"), ...
        'Tools > Impedance opens the active dataset''s impedance file');
    close(ivf);
    delete(impFile);
    app.syncToolsPanel();
    check(app.ToolsImpedanceButton.Enable == "off", 'and off again once the file is gone');
    check(app.ToolsTargetLabel.Text == "recA_260101_120000" && app.ToolsManifestButton.Enable == "on" ...
        && app.ToolsAnalysisButton.Enable == "on" && app.ToolsFolderButton.Enable == "on" ...
        && app.ToolsPhyButton.Enable == matlab.lang.OnOffSwitchState(app.currentDataset().hasPhyOutput()), ...
        'the Tools panel names the active dataset; phy only with sorted output');
    app.ToolsScopeDropDown.Value = 'ticked';
    app.syncToolsPanel();
    check(app.ToolsTargetLabel.Text == "recA_260101_120000 (none ticked: every dataset)", ...
        'Tools on the ticked datasets with none ticked: every dataset, as a run takes them');
    app.onSelectDatasets("all");
    check(app.ToolsTargetLabel.Text == "1 ticked: recA_260101_120000", 'ticking a row names it in the Tools panel');
    app.onOpenTool("manifest");
    mv = findall(groot, 'Type', 'figure', 'Name', "Manifest - recA_260101_120000_manifest.json");
    check(isscalar(mv) && contains(app.StatusBar.Text, "Opened the manifest of recA_260101_120000"), ...
        'Tools > Manifest viewer opens the ticked dataset''s manifest');
    close(mv);
    % Copy manifests, with a stand-in for the clipboard: a run leaves the user's alone.
    mf = string(app.currentDataset().manifestFile());
    [cp, cpMsg] = app.onCopyManifests(app.toolTargets(), Clipboard=@(f) f);   % "holds" what it is handed
    check(app.ToolsCopyManifestsButton.Enable == "on" && isequal(cp, mf) ...
        && contains(cpMsg, "1 manifest file copied") && contains(cpMsg, mf) && ~contains(cpMsg, "Not copied") ...
        && contains(app.StatusBar.Text, "to the clipboard"), ...
        'Tools > Copy manifests hands the ticked dataset''s manifest to the clipboard and names it');
    [cp, cpMsg] = app.onCopyManifests(app.toolTargets(), Clipboard=@(f) strings(0, 1));
    check(isempty(cp) && contains(cpMsg, "No manifest file was copied") && contains(cpMsg, "the clipboard did not take it"), ...
        'Copy manifests says so when the clipboard holds none of them');
    if exist('EphysFigGenApp', 'class')
        an = app.onOpenAnalysisApp(app.toolTargets());
        anS = an.Config.Source;
        check(isvalid(an.Fig) && anS.Mode == "project" && anS.Root == app.Project.Root && anS.Selection == "all" ...
            && height(an.DatasetsTable.Data) == 1 && contains(app.StatusBar.Text, "Opened the analysis app on"), ...
            'Tools > Analysis app on every dataset opens the analysis app on the whole project');
        delete(an.Fig);   % not onClose: that saves the analysis app's preferences
    else
        fprintf('  (analysis folder not on the path: Tools > Analysis app not checked)\n');
    end

    cpItem = findall(app.Fig, 'Type', 'uimenu', 'Text', "Copy files for the analysis app...");
    dlgCopy = app.onCopyForAnalysis();
    check(isscalar(cpItem) && isa(dlgCopy, 'AnalysisCopyDialog') && isvalid(dlgCopy.Fig) && isscalar(dlgCopy.Datasets) ...
        && contains(app.StatusBar.Text, "Opened the analysis file copy for"), ...
        'File > Copy files for the analysis app opens the copy window on the ticked dataset');
    delete(dlgCopy);
end

scanned();   % from here on every section starts from the project scanned

if S.sec("2b", "Analysis tab")
    if exist('EphysAnalysisConfig', 'class')
        acfgT = EphysAnalysisConfig();
        acfgT.Name = "app step test";
        acfgT = acfgT.addFigure("psth", Id="psth_a");
        acfgT = acfgT.addFigure("continuous", Id="lfp_a");
        acfgT = acfgT.addFigure("rasterPsth", Id="psth_days");
        acfgT.Figures(end).sessions.enabled = true;   % a session figure: drawn once across the datasets
        anaFile = string(fullfile(root, 'app_analysis.json'));
        acfgT.save(anaFile);
        before = app.Config;
        wasDirty = startsWith(app.Fig.Name, "*");
        check(~app.AnaEnableCheckBox.Value && app.AnaConfigField.Value == "" && contains(app.AnaSummaryLabel.Text, "No analysis config chosen") ...
            && tabTip(app, app.TabAnalysis) == "Step disabled.", 'the Analysis tab starts off, with no analysis config');
        app.AnaConfigField.Value = anaFile;
        app.onAnalysisControlsChanged("file");
        anaFigs = app.AnaFiguresTable.Data;
        check(app.Config.Analysis.ConfigFile == anaFile && contains(app.AnaSummaryLabel.Text, """app step test""") ...
            && contains(app.AnaSummaryLabel.Text, "Report: HTML") && istable(anaFigs) ...
            && isequal(string(anaFigs.Properties.VariableNames), ["Figure" "Observe" "Panels" "On"]) ...
            && isequal(anaFigs.Figure.', ["psth_a" "lfp_a" "psth_days"]) && isequal(anaFigs.Observe.', ["unit" "channel" "across sessions"]) ...
            && isequal(anaFigs.Panels.', ["psth" "continuous" "raster, psth"]) && all(anaFigs.On), ...
            'choosing an analysis config shows its summary and its figures (Figure, Observe, Panels, On; a session figure "across sessions")');
        app.RunAnalysisCheckBox.Value = true;
        app.RunAnalysisCheckBox.ValueChangedFcn(app.RunAnalysisCheckBox, []);
        check(app.AnaEnableCheckBox.Value && app.Config.Analysis.Enabled && tabTip(app, app.TabAnalysis) ~= "Step disabled." ...
            && startsWith(app.Fig.Name, "*"), 'the Run tab''s Analysis box is the step''s Enable box');
        app.selectTab(app.TabAnalysis);
        anaPlan = app.AnaTargetsTable.Data;
        check(istable(anaPlan) && nnz(anaPlan.Step == "analysis:psth_a" | anaPlan.Step == "analysis:lfp_a") == 2 ...
            && nnz(anaPlan.Step == "analysis:psth_days") == 1 && nnz(anaPlan.Step == "analysis:report") == 1 ...
            && all(anaPlan.Status == "ready"), ...
            'shown, the tab plans a row per dataset and figure, one for the session figure, and the report');
        app.AnaReportCheckBox.Value = false;
        app.onAnalysisControlsChanged("output");
        check(~app.Config.Analysis.Report && ~any(app.AnaTargetsTable.Data.Step == "analysis:report") ...
            && contains(app.AnaSummaryLabel.Text, "Report: not written"), 'Write the report off: no report row, and the summary says so');
        app.selectTab(app.TabFlow);
        check(contains(string(app.FlowHTML.HTMLSource), "app_analysis.json"), 'the Diagram shows the analysis config the step runs');
        % what the step's figures read (PipelineDiagram's figureUse): sorted units / detected spikes, a line on them
        edgeOn = @(M, f) M.edges([M.edges.from] == f & [M.edges.to] == "analysis").on;
        cfgP = app.Config;   % its analysis config: psth_a, lfp_a and the session figure psth_days
        [htmlO, ~, MO] = PipelineDiagram.overview(cfgP);
        htmlD = PipelineDiagram.detail(cfgP);
        check(edgeOn(MO, "sorting") && ~edgeOn(MO, "spikes") && contains(htmlO, "3 figure(s): psth, continuous, raster") ...
            && contains(htmlD, "3 figure(s): psth, continuous, raster") && contains(htmlD, "sorted units"), ...
            'the Diagram reads the figures, the session figure too: "3 figure(s): psth, continuous, raster", sorted units read, no detected spikes');
        acfgL = EphysAnalysisConfig();
        acfgL = acfgL.addFigure("psth", Id="det_layer");   % a fixed layer of detected spikes, the dataset observed
        acfgL.Figures(1).observe.data = "dataset";
        acfgL.Figures(1).panels(1).layers(1).binding = "fixed";
        acfgL.Figures(1).panels(1).layers(1).source = "detected";
        fileL = string(fullfile(root, 'app_analysis_det_layer.json'));
        acfgL.save(fileL);
        cfgP.Analysis.ConfigFile = fileL;
        [htmlL, ~, ML] = PipelineDiagram.overview(cfgP);
        acfgO = EphysAnalysisConfig();
        acfgO = acfgO.addFigure("continuous", Id="det_obs");   % an LFP layer, each detected unit observed
        acfgO.Figures(1).observe.data = "detected";
        fileO = string(fullfile(root, 'app_analysis_det_obs.json'));
        acfgO.save(fileO);
        cfgP.Analysis.ConfigFile = fileO;
        [~, ~, MO2] = PipelineDiagram.overview(cfgP);
        acfgN = EphysAnalysisConfig();
        acfgN = acfgN.addFigure("psth", Id="off_a");
        acfgN.Figures(1).enabled = false;
        fileN = string(fullfile(root, 'app_analysis_none.json'));
        acfgN.save(fileN);
        cfgP.Analysis.ConfigFile = fileN;
        htmlN = PipelineDiagram.overview(cfgP);
        check(~edgeOn(ML, "sorting") && edgeOn(ML, "spikes") && contains(htmlL, "1 figure(s): psth") ...
            && ~edgeOn(MO2, "sorting") && edgeOn(MO2, "spikes") && contains(htmlN, "no figure enabled"), ...
            'detected spikes are read through a layer''s source or the observed data (observe.data); no figure on: "no figure enabled"');
        app.AnaConfigField.Value = fullfile(root, 'nope.json');
        app.onAnalysisControlsChanged("file");
        app.refreshStepPlan("analysis");
        check(contains(app.AnaSummaryLabel.Text, "not found") && isequal(app.AnaSummaryLabel.FontColor, [0.75 0.1 0.1]) ...
            && all(app.AnaTargetsTable.Data.Status == "error: analysis config"), ...
            'a missing analysis config is shown in red, and the plan stops on it');
        app.applyConfig(before);
        app.selectTab(app.TabProject);
        check(startsWith(app.Fig.Name, "*") == wasDirty && ~app.AnaEnableCheckBox.Value && app.AnaConfigField.Value == "", ...
            'putting the config back puts the tab and the unsaved-changes marker back');
    else
        fprintf('  (analysis folder not on the path: the Analysis tab not checked)\n');
    end
    app.onSelectDatasets("none");
    app.ToolsScopeDropDown.Value = 'active';
    app.syncToolsPanel();
    check(~isempty(app.EpsychMetaCache) && isKey(app.EpsychMetaCache, char(behFile)) ...
        && contains(app.DatasetsTable.Data.Behavior(1), "(1 trials)"), ...
        'the Behavior column reads the session summary once and keeps it until the file changes');
    app.ExcludeChannelsField.Value = '1,5,32-40,4O';
    app.onApplyExclude("selected");
    app.ArtRefExcludeField.Value = '2,x';
    app.onReferenceExcludeEdited();
    check(isempty(app.currentDataset().ExcludeChannels) && strcmp(app.ExcludeChannelsField.Value, '') ...
        && isempty(app.currentDataset().ReferenceExclude) && app.ArtRefExcludeField.Value == "", ...
        'a channel list that does not parse ("4O", "x") changes nothing and the fields show the lists in force');
    app.onSelectDatasets("all");
    app.ExcludeChannelsField.Value = '1,3';
    app.ExcludeTickedButton.ButtonPushedFcn(app.ExcludeTickedButton, []);
    check(isequal(app.Project.Datasets(1).ExcludeChannels, [1 3]) && app.ExcludeTickedButton.Text == "Apply to ticked datasets" ...
        && contains(app.StatusBar.Text, "Excluded 2 channel(s) on 1 ticked dataset(s)") ...
        && isequal(EphysDataset.parseChannelList(string(EphysDataset.readManifest(app.Project.Datasets(1).manifestFile()).exclude_channels)), [1 3]), ...
        'Apply to ticked datasets sets the field''s list on the ticked datasets and saves it in their manifests');
    app.ExcludeChannelsField.Value = '';
    app.onApplyExclude("ticked");
    app.onSelectDatasets("none");
    check(isempty(app.Project.Datasets(1).ExcludeChannels), 'an empty field clears the ticked datasets'' exclusions');
    app.ArtBadField.Value = '2,x';
    app.onBadChannelsEdited();
    check(isempty(app.currentDataset().BadChannels) && app.ArtBadField.Value == "", ...
        'a bad-channel list that does not parse changes nothing');
    app.onSelectDatasets("all");
    app.ArtBadField.Value = '1,3';
    app.ArtBadTickedButton.ButtonPushedFcn(app.ArtBadTickedButton, []);
    mB = EphysDataset.readManifest(app.Project.Datasets(1).manifestFile());
    check(isequal(app.Project.Datasets(1).BadChannels, [1 3]) && app.Project.Datasets(1).BadChannelsSource == "manual" ...
        && app.ArtBadTickedButton.Text == "Apply to ticked datasets" && app.ArtBadTickedButton.Enable == "on" ...
        && contains(app.StatusBar.Text, "2 bad channel(s) set on 1 ticked dataset(s)") ...
        && isequal(EphysDataset.parseChannelList(string(mB.bad_channels.channels)), [1 3]), ...
        'the Artifacts tab''s Apply to ticked datasets sets the Bad list, by hand, on the ticked datasets and saves it in their manifests');
    app.onSelectDatasets("none");
    app.ArtBadField.Value = '2,4';
    app.onBadChannelsEdited();
    app.ArtBadCheckBox.Value = true;
    app.refreshReferencePanel();
    A = app.gatherArtifactsSection();
    check(isequal(app.currentDataset().BadChannels, [2 4]) && app.currentDataset().BadChannelsSource == "manual" ...
        && A.ExcludeBadChannels && contains(app.ArtBadStatusLabel.Text, "set by hand") ...
        && app.ArtRefLowField.Enable == "on", ...
        'the Bad field sets the dataset''s bad channels by hand; Find bad channels automatically is Artifacts.ExcludeBadChannels');
    cfgB = app.Config;
    cfgB.Reference.Mode = "cmr";
    cfgB.Artifacts.ExcludeBadChannels = true;
    htmlB = PipelineDiagram.detail(cfgB, app.currentDataset());
    htmlOB = PipelineDiagram.overview(cfgB, app.currentDataset());
    cfgB.Artifacts.ExcludeBadChannels = false;
    htmlB0 = PipelineDiagram.detail(cfgB, app.currentDataset());
    leftAt = [strfind(htmlB, "<div class=""n k-src"""), strfind(htmlB, ">Leave out channels</div>"), ...
        strfind(htmlB, "data-nav=""ArtRefDropDown,")];
    check(numel(leftAt) == 3 && issorted(leftAt) ...
        && contains(htmlB, ">Leave out channels</div><div class=""d"">bad: 2,4 (set by hand), out of every step</div>") ...
        && contains(htmlB, "data-nav=""ArtBadCheckBox,") && contains(htmlB, "not the channels left out above") ...
        && contains(htmlB, "excluding 2, 4") && contains(htmlOB, "bad channels left out:") ...
        && contains(htmlB0, ">Leave out channels</div><div class=""d"">bad: 2,4 (set by hand), out of every step</div>") ...
        && contains(htmlB0, "excluding 2, 4") && contains(PipelineDiagram.overview(cfgB, app.currentDataset()), "bad channels left out:"), ...
        ['the Diagram draws the bad channels left out between the recording and the common reference ' ...
         '(and in the Sorting chanMap and the overview''s recording box); with the box off, left out all the same']);
    app.ArtBadCheckBox.Value = false;
    app.currentDataset().BadChannels = [];
    app.currentDataset().BadChannelsSource = "";
    app.saveManifests(app.currentDataset());
    app.refreshReferencePanel();
    app.onPlan();
    P = app.RunResultsTable.Data;
    check(istable(P) && any(P.Step == "spikes" & P.Status == "ready"), 'plan lists the spikes step as ready');
    app.onValidate();
    check(iscell(app.RunIssuesTable.Data) || istable(app.RunIssuesTable.Data), 'validate fills the issues table');
    app.showRunResults(EphysPipeline.emptyResults());
    clickTool(app, "plan");
    P = app.RunResultsTable.Data;
    check(istable(P) && any(P.Step == "spikes" & P.Status == "ready"), 'the toolbar''s Plan fills the results table as Run > Plan does');
end

if S.sec("3a-1", "tables: Subject and Date columns, sorting")
    planned();
    v = string(P.Properties.VariableNames);
    isRec = P.Dataset == "recA_260101_120000";
    check(any(isRec) && find(v == "Subject") == find(v == "Dataset") + 1 && find(v == "Date") == find(v == "Subject") + 1 ...
        && all(P.Subject(isRec) == "recA") && all(~cellfun(@isempty, regexp(cellstr(P.Date(isRec)), '^\d{4}-\d{2}-\d{2}$', 'once'))), ...
        'the plan in the results table carries each dataset''s Subject and Date after Dataset');
    check(all(app.RunResultsTable.ColumnSortable) && all(app.RunIssuesTable.ColumnSortable) && all(app.ConvTargetsTable.ColumnSortable) ...
        && all(app.ExpTargetsTable.ColumnSortable) && all(app.AnaTargetsTable.ColumnSortable) && all(app.SpkPreviewTable.ColumnSortable) ...
        && all(app.CopyTable.ColumnSortable), 'the plan, result, issue, preview and copy tables sort on a header click');
    app.TableSorts.RunResults = struct('column', "Step", 'direction', "descend");   % as a click on Step leaves it
    app.onPlan();
    P2 = app.RunResultsTable.Data;
    check(isequal(string(P2.Step), sort(string(P2.Step), 'descend')) ...
        && isequal(sort(P2.Order), (1:height(P2)).'), 'a remembered sort orders the plan, and Order keeps the pipeline''s own order');
    app.clearTableSort("RunResults");
    P3 = app.RunResultsTable.Data;
    check(~TableSort.isSorted(app.tableSort("RunResults")) && issorted(P3.Order) && isequal(P3.Step, P.Step), ...
        'Clear sort puts the plan back in the pipeline''s order');
    app.refreshStepPlan("signals");
    Pc = app.ConvTargetsTable.Data;
    check(istable(Pc) && all(ismember(["Dataset" "Subject" "Date"], string(Pc.Properties.VariableNames))) ...
        && numel(app.ConvTargetsTable.ColumnName) == width(Pc) && string(app.ConvTargetsTable.ColumnName{4}) == "Output file", ...
        'a step''s plan table carries Subject and Date too, under the headers it had');
    % the CSD is planned like the other signals: its own file in the Signals plan, and in the plan with every step on
    sigPlan0 = app.Config.Signals;
    app.ConvCSDCheckBox.Value = true;
    app.onConvertControlsChanged();
    app.refreshStepPlan("signals");
    Pcsd = app.ConvTargetsTable.Data;
    check(istable(Pcsd) && any(contains(string(Pcsd{:, 4}), "_CSD.mat")) ...
        && contains(app.SigSummaryLabel.Text, "CSD"), ...
        'the Signals plan table names the CSD file when CSD is computed');
    rowC = find(contains(string(Pcsd{:, 4}), "_CSD.mat"), 1);
    app.ConvTargetsTable.SelectionChangedFcn(app.ConvTargetsTable, struct('Selection', [rowC 6]));
    detail1 = string(app.ConvPlanDetailLabel.Text);
    app.refreshStepPlan("signals");
    check(contains(detail1, string(Pcsd.Dataset(rowC)) + ": " + string(Pcsd.Status(rowC))) && contains(detail1, string(Pcsd.Note(rowC))) ...
        && string(app.ConvPlanDetailLabel.Text) == "", ...
        'the selected plan row''s status and note are said in full under the table (a cell shows one line), and cleared when the plan is worked out again');
    app.applyConvertConfig(sigPlan0);
    app.onConvertControlsChanged();
    app.refreshStepPlan("signals");

    CS = table(["s2"; "s1"; "s3"], ["x\r2"; "x\r1"; "x\r3"], datetime(2026, 1, [2; 1; 3], 10, 0, 0), strings(3, 1), NaT(3, 1), ...
        seconds(NaN(3, 1)), ["paired"; "paired"; "recording_only"], strings(3, 1), strings(3, 1), seconds(NaN(3, 1)), ...
        ["intan"; "intan"; "intan"], NaN(3, 1), cell(3, 1), 'VariableNames', {'Subject', 'RecordingDir', 'RecordingTime', ...
        'EpsychFile', 'EpsychTime', 'DeltaT', 'Status', 'DestDir', 'Note', 'RecordingDuration', 'Reader', 'EpsychTrials', 'StitchFiles'});
    app.CopySessions = CS;
    app.CopyTicked = [true; false; true];
    app.CopyStatus = strings(3, 1);
    app.CopyMessage = ["m2"; "m1"; "m3"];
    app.TableSorts.Copy = struct('column', "Subject", 'direction', "descend");
    app.refreshCopyTable();
    check(isequal(app.CopySessions.Subject, ["s3"; "s2"; "s1"]) && isequal(app.CopyTicked, [true; true; false]) ...
        && isequal(app.CopyMessage, ["m3"; "m2"; "m1"]) && isequal(string(app.CopyTable.Data.Subject), ["s3"; "s2"; "s1"]) ...
        && isequal(string(app.CopyTable.Data.Date), ["2026-01-03"; "2026-01-02"; "2026-01-01"]), ...
        'the Copy table has Subject and Date, and a sort puts the sessions themselves in order, ticks and messages with them');
    app.clearTableSort("Copy");
    check(isequal(app.CopySessions.Subject, ["s1"; "s2"; "s3"]) && isequal(app.CopyTicked, [false; true; true]) ...
        && isequal(app.CopyMessage, ["m1"; "m2"; "m3"]), 'Clear sort puts the sessions back in time order');
    app.CopySessions = [];
    app.CopyTicked = false(0, 1); app.CopyStatus = strings(0, 1); app.CopyMessage = strings(0, 1);
    app.TableSorts = rmfield(app.TableSorts, "Copy");
    app.refreshCopyTable();
end

if S.sec("3a0", "Artifacts tab: the artifact viewer")
    check(~app.ArtView.previewed && strcmp(app.ArtViewSpinner.Enable, 'off') && app.ArtViewCountLabel.Text == "of 0" ...
        && any(contains(string(get(findobj(ax, 'Type', 'text'), 'String')), "Detect / Preview")), ...
        'the viewer asks for a preview until one has run');
    detected();
    check(nArt > 1 && isequal(app.ArtView.intervals, sm.intervals) && app.ArtViewCountLabel.Text == "of " + nArt ...
        && isequal(app.ArtViewSpinner.Limits, [1 nArt]) && strcmp(app.ArtViewPrevButton.Enable, 'off') ...
        && strcmp(app.ArtViewNextButton.Enable, 'on') && startsWith(ax.Title.String, "Artifact 1 of " + nArt), ...
        'a preview loads the detected artifacts into the viewer and shows the first');
    % Auto context (25 ms) spans the whole 512-sample recording; all 4 channels drawn.
    check(numel(ax.YTick) == numAmp && nKept() == numAmp * (nSamp - nnz(manMask)) && nRem() > 0 ...
        && startsWith(app.ArtViewNoteLabel.Text, "Automatic detection is off") ...
        && numel(findobj(ax, 'Type', 'constantregion')) == nArt + 1, ...
        'detection off: only the manual period is removed (red), the detected artifacts shaded but kept');
    app.ArtEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(nKept() == numAmp * (nSamp - nnz(allMask)) && startsWith(app.ArtViewNoteLabel.Text, "Red is what a run removes: replaced"), ...
        'detection on: the detected artifacts are removed too');
    app.ArtApplySortingCheckBox.Value = false; app.ArtApplySpikesCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(nKept() == numAmp * (nSamp - nnz(allMask)) ...
        && contains(app.ArtViewNoteLabel.Text, "removes: erased in the signals (LFP / MUA / SPIKE / CSD)."), ...
        'with the signals the one use ticked, a run still removes the detected artifacts');
    app.SigBlankArtifactsCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(nKept() == numAmp * (nSamp - nnz(manMask)) && contains(app.ArtViewNoteLabel.Text, "No step takes the detected artifacts"), ...
        'the signals use ticked but the Signals tab not erasing the periods: a run keeps the detected artifacts');
    app.SigBlankArtifactsCheckBox.Value = true;
    app.ArtApplySignalsCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(nKept() == numAmp * (nSamp - nnz(manMask)) && contains(app.ArtViewNoteLabel.Text, "No step takes the detected artifacts"), ...
        'with no use ticked a run keeps the detected artifacts');
    app.ArtApplySortingCheckBox.Value = true; app.ArtApplySpikesCheckBox.Value = true;
    app.ArtApplySignalsCheckBox.Value = true;
    app.ArtThresholdField.Value = 6000;
    app.onArtifactControlsChanged();
    check(startsWith(app.ArtViewNoteLabel.Text, "Detection settings changed"), 'a changed detection setting marks the preview stale');
    app.ArtThresholdField.Value = 6300;
    app.onArtifactControlsChanged();
    check(startsWith(app.ArtViewNoteLabel.Text, "Red is what"), 'setting it back clears the mark');
    app.ArtBadField.Value = '4';
    app.onBadChannelsEdited();
    noteBad = string(app.ArtViewNoteLabel.Text);
    app.ArtBadField.Value = '';
    app.onBadChannelsEdited();
    check(startsWith(noteBad, "The bad channels,") && contains(noteBad, "changed since this preview") ...
        && startsWith(app.ArtViewNoteLabel.Text, "Red is what"), ...
        'a channel marked bad since the preview (a run would detect without it) marks it stale; unmarking it clears the mark');
    app.currentDataset().BadChannelsSource = "";
    app.saveManifests(app.currentDataset());
    % The channels left out of the reference: as if the preview had been made with a common average.
    dRef = app.currentDataset();
    refWas = app.ArtRefDropDown.Value;
    previewWas = app.ArtView;
    app.ArtRefDropDown.Value = 'car';
    app.onArtifactControlsChanged();
    app.ArtView.settings = EphysDataset.normalizeArtifactConfig(dRef.ArtifactConfig);
    app.ArtView.fingerprint = dRef.detectionFingerprint(app.ArtView.settings);
    app.drawArtifactView();
    noteCar = string(app.ArtViewNoteLabel.Text);
    app.ArtRefExcludeField.Value = '4';
    app.onReferenceExcludeEdited();
    noteRef = string(app.ArtViewNoteLabel.Text);
    dRef.ReferenceExclude = double.empty(1, 0); dRef.ReferenceExcludeSource = "";
    app.saveManifests(dRef);
    app.ArtView.settings = previewWas.settings;
    app.ArtView.fingerprint = previewWas.fingerprint;
    app.ArtRefDropDown.Value = refWas;
    app.onArtifactControlsChanged();
    check(startsWith(noteCar, "Red is what") && startsWith(noteRef, "The bad channels, the reference channels") ...
        && startsWith(app.ArtViewNoteLabel.Text, "Red is what"), ...
        'typing in Left out marks a preview made with the old list stale at once');

    % Moving a bound: Ctrl arms it (the pointer shows which bound), Ctrl+drag
    % moves the nearer one on the sample grid, the release keeps it for the dataset.
    % An artifact with a few samples clear of every other period either side
    % (allMask: row g + 1 is sample g).
    kMove = 0;
    for kc = 1:nArt
        sOn = round(sm.intervals(kc, 1) * Fs); sOff = round(sm.intervals(kc, 2) * Fs);
        if sOn >= 4 && sOff + 4 <= nSamp && ~any(allMask(sOn - 2:sOn)) && ~any(allMask(sOff + 1:sOff + 4))
            kMove = kc;
            break
        end
    end
    check(kMove > 0, 'the fixture has an artifact with room to move its bounds');
    det1 = sm.intervals(kMove, :);
    app.ArtViewSpinner.Value = kMove;
    app.showArtifactView();
    app.selectTab(app.TabArtifacts);
    drawnow;
    pp = getpixelposition(ax, true);
    box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
    at = @(xms) [box(1) + (det1(1) + xms / 1e3 - ax.XLim(1)) / diff(ax.XLim) * box(3), box(2) + box(4) / 2];   % ms from the onset -> pixel
    samp = 1e3 / Fs;                          % one sample, in ms
    app.Fig.CurrentPoint = at(-samp);         % just before the onset
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('control', {'control'}));
    check(app.ArtView.edit.armed && strcmp(app.Fig.Pointer, 'left') && isempty(ax.Interactions), ...
        'Ctrl over the plot: a resize pointer for the nearer bound, the axes'' own pan off');
    app.Fig.CurrentPoint = at(1e3 * diff(det1) + samp);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    check(strcmp(app.Fig.Pointer, 'right'), 'past the offset the pointer shows the offset');
    app.Fig.CurrentPoint = at(-samp);
    app.Fig.SelectionType = 'alt';            % Ctrl+press
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = at(-2.2 * samp);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    onLine = findobj(ax, 'Tag', 'artOnset');
    check(app.ArtView.edit.bound == "on" && abs(onLine.Value - (det1(1) - 2 / Fs)) < 1e-9, ...
        'Ctrl+drag moves the dashed onset with the pointer, on the sample grid');
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    dA = app.Project.Datasets(1);
    moved1 = [det1(1) - 2 / Fs, det1(2)];
    mA = readJsonFile(dA.manifestFile());
    check(size(dA.ArtifactAdjustments, 1) == 1 && max(abs(dA.ArtifactAdjustments - [det1 moved1])) < 1e-12 ...
        && numel(mA.artifact_adjustments) == 4 && contains(ax.Title.String, "moved by hand") ...
        && contains(app.ArtViewCountLabel.Text, "1 moved") && strcmp(app.ArtViewRestoreButton.Enable, 'on') ...
        && numel(findobj(ax, 'Tag', 'artDetected')) == 2 && contains(app.StatusBar.Text, "onset moved"), ...
        'the release moves the onset two samples earlier for the dataset (its manifest); the detected bounds stay dotted');
    movedMask = manMask | dA.manualArtifactMask(nSamp, 0, Fs, dA.adjustArtifacts(sm.intervals));
    check(nKept() == numAmp * (nSamp - nnz(movedMask)) && nnz(movedMask) == nnz(allMask) + 2, ...
        'a run removes the moved span: two more samples red');
    app.Fig.CurrentPoint = at(1e3 * diff(det1) + 0.4 * samp);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = at(1e3 * diff(det1) + 3 * samp);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(size(dA.ArtifactAdjustments, 1) == 1 && max(abs(dA.ArtifactAdjustments(3:4) - (moved1 + [0 3 / Fs]))) < 1e-12, ...
        'a second drag moves the offset of the same artifact (one adjustment, both bounds)');
    app.Fig.WindowKeyReleaseFcn(app.Fig, kEvt('control', {}));
    check(~app.ArtView.edit.armed && strcmp(app.Fig.Pointer, 'arrow') && isequal(ax.Interactions, pan0) ...
        && isempty(app.Fig.WindowButtonMotionFcn), 'letting go of Ctrl puts the pointer and the pan back');
    app.Fig.SelectionType = 'normal';
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(size(dA.ArtifactAdjustments, 1) == 1 && max(abs(dA.ArtifactAdjustments(3:4) - (moved1 + [0 3 / Fs]))) < 1e-12, ...
        'a press without Ctrl moves nothing');
    % Stepping keys, pointer over the plot: N / PgDn next, P / PgUp previous, Home / End first / last.
    app.Fig.CurrentPoint = at(0);
    kAll = @(k, mods) app.onArtViewInput("key", struct('Key', k, 'Modifier', {mods}));
    kAll('home', {});
    check(app.ArtViewSpinner.Value == 1, 'Home shows the first artifact');
    kAll('pagedown', {});
    check(app.ArtViewSpinner.Value == min(2, nArt) && startsWith(ax.Title.String, "Artifact " + min(2, nArt) + " of"), 'PgDn steps to the next artifact');
    kAll('p', {});
    check(app.ArtViewSpinner.Value == 1, 'P steps back');
    kAll('pageup', {});
    check(app.ArtViewSpinner.Value == 1, 'stepping back from the first stays on it');
    kAll('end', {});
    check(app.ArtViewSpinner.Value == nArt, 'End shows the last artifact');
    kAll('n', {});
    check(app.ArtViewSpinner.Value == nArt, 'stepping on from the last stays on it');
    kAll('pageup', {'shift'});
    check(app.ArtViewSpinner.Value == max(nArt - 10, 1), 'Shift+PgUp steps ten back, to the first at most');
    app.ArtViewSpinner.Value = kMove;
    app.showArtifactView();
    % Shading: S over the plot and the button toggle it; the chosen bounds stay.
    nReg = numel(findobj(ax, 'Type', 'constantregion'));
    app.Fig.CurrentPoint = at(0);
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('s', {}));
    check(~app.ArtViewShadeButton.Value && isempty(findobj(ax, 'Type', 'constantregion')) && nReg > 0 ...
        && isscalar(findobj(ax, 'Tag', 'artOnset')) && isscalar(findobj(ax, 'Tag', 'artOffset')), ...
        'S turns the shading off; the chosen artifact''s bounds stay drawn');
    app.ArtViewShadeButton.Value = true;
    app.ArtViewShadeButton.ValueChangedFcn(app.ArtViewShadeButton, []);
    check(numel(findobj(ax, 'Type', 'constantregion')) == nReg && isequal(app.ArtViewShadeButton.BackgroundColor, [1 0.8 0.3]), ...
        'Shade artifacts turns it back on (amber while on)');
    % Right-click on a lane marks its channel bad: gray, "(bad)", and back.
    lanes = app.ArtView.drawn.ch;
    nL = numel(lanes);
    cm = ax.ContextMenu;
    rightClick = @() cm.ContextMenuOpeningFcn(cm, []);
    pick = @() cm.Children(end).MenuSelectedFcn(cm.Children(end), []);   % the first item
    innerBox = @(pp) [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
    topLane = @(b) [b(1) + b(3) / 2, b(2) + b(4) * (nL - 0.5) / nL];   % the plot box, read again after each draw
    drawnow;
    app.Fig.CurrentPoint = topLane(innerBox(getpixelposition(ax, true)));
    rightClick();
    check(startsWith(cm.Children(end).Text, "Mark ch " + lanes(1)), 'a right-click on a lane offers to mark its channel bad');
    pick();
    gray = findobj(ax, 'Type', 'line', 'DisplayName', "Bad channel (left out)");
    check(isequal(app.currentDataset().BadChannels, lanes(1)) && app.ArtBadField.Value == string(lanes(1)) ...
        && ~isempty(gray) && isequal(gray(1).Color, [0.68 0.68 0.68]) && endsWith(ax.YTickLabel{end}, "(bad)") ...
        && isequal(gray(1).ContextMenu, cm) && ~isempty(app.ArtChannelTable.StyleConfigurations), ...
        'marked bad, its lane is gray and labeled, its table row gray, the lines carry the menu');
    drawnow;
    app.Fig.CurrentPoint = topLane(innerBox(getpixelposition(ax, true)));
    rightClick();
    check(startsWith(cm.Children(end).Text, "Unmark ch " + lanes(1)), 'a bad channel''s lane offers to unmark it');
    pick();
    check(isempty(app.currentDataset().BadChannels) && isempty(findobj(ax, 'Type', 'line', '-regexp', 'DisplayName', '^Bad')) ...
        && ~endsWith(ax.YTickLabel{end}, "(bad)") && isempty(app.ArtChannelTable.StyleConfigurations), ...
        'unmarked, it is drawn as before');
    app.Fig.CurrentPoint = [1 1];
    rightClick();
    check(cm.Children(end).Text == "No channel here", 'off the plot the menu names no channel');
    app.currentDataset().BadChannelsSource = "";
    app.saveManifests(app.currentDataset());
    app.ArtViewRestoreButton.ButtonPushedFcn(app.ArtViewRestoreButton, []);
    mA = readJsonFile(dA.manifestFile());
    check(isempty(dA.ArtifactAdjustments) && ~contains(ax.Title.String, "moved") && app.ArtViewCountLabel.Text == "of " + nArt ...
        && strcmp(app.ArtViewRestoreButton.Enable, 'off') && isempty(findobj(ax, 'Tag', 'artDetected')) ...
        && nKept() == numAmp * (nSamp - nnz(allMask)) && isempty(mA.artifact_adjustments), ...
        'Restore bounds puts the artifact back as detected (and in the manifest)');
    app.selectTab(app.TabProject);
    app.ArtViewSpinner.Value = 1;
    app.showArtifactView();
    app.ArtViewNextButton.ButtonPushedFcn(app.ArtViewNextButton, []);
    check(app.ArtViewSpinner.Value == 2 && startsWith(ax.Title.String, "Artifact 2 of") ...
        && strcmp(app.ArtViewPrevButton.Enable, 'on'), 'Next steps to the second artifact');
    app.ArtViewContextField.Value = 1;
    app.ArtViewContextField.ValueChangedFcn(app.ArtViewContextField, []);
    iv2 = sm.intervals(2, :);
    check(diff(ax.XLim) <= diff(iv2) + 2e-3 + 2 / Fs, 'Context sets the signal shown around it (ms)');
    check(ax.XLim(1) > iv2(1) - 1 && ax.XLim(2) < iv2(2) + 1 && strcmp(ax.XLabel.String, 'Recording time (s)'), ...
        'the x axis is recording time (s), not time from the artifact');
    % A zoom out past the window reads a wider one: about twice the view,
    % holding the window, the artifact still chosen; a Context typed starts on it again.
    app.selectTab(app.TabArtifacts);
    drawnow;
    span0 = app.ArtView.drawn.span;
    pp = getpixelposition(ax, true);
    app.Fig.CurrentPoint = pp(1:2) + pp(3:4) / 2;
    zoomed = app.onArtViewInput("key", kEvt('leftarrow', {'shift'}));
    span1 = app.ArtView.drawn.span;
    key1 = app.ArtView.drawn.key;
    check(zoomed && app.ArtView.win.k == 2 && startsWith(ax.Title.String, "Artifact 2 of") ...
        && isscalar(findobj(ax, 'Tag', 'artOnset')) && ~isempty(app.ArtView.wide) ...
        && abs(diff(span1) - min(3 * diff(span0), (nSamp - 1) / Fs)) <= 2 / Fs ...
        && span1(1) <= span0(1) + 1e-12 && span1(2) >= span0(2) - 1e-12 ...
        && abs(diff(ax.XLim) - min(1.5 * diff(span0), diff(span1))) < 1e-9, ...
        'Shift+left past the window reads a wider one holding it, the artifact still chosen, the view 1.5 times as wide');
    app.onArtViewInput("key", kEvt('leftarrow', {'shift'}));
    check(isequal(app.ArtView.drawn.key, key1) && abs(diff(ax.XLim) - min(2.25 * diff(span0), diff(span1))) < 1e-9, ...
        'the next step out is inside the window read: nothing is read again');
    app.ArtViewContextField.ValueChangedFcn(app.ArtViewContextField, []);
    check(isempty(app.ArtView.wide) && max(abs(app.ArtView.drawn.span - span0)) < 1e-12 ...
        && max(abs(ax.XLim - span0)) < 1e-12, 'a Context typed shows its window again, the zoom out dropped');
    app.selectTab(app.TabProject);
    app.ArtViewChannelsField.Value = 2;
    app.drawArtifactView();
    fitAll = diff(ax.YLim);
    check(numel(ax.YTick) == 2 && isequal(string(ax.Subtitle.String), ["the 2 of 4 channels it is largest on"; "broadband, as detected"]) ...
        && ~contains(ax.YLabel.String, "clipped"), ...
        'Channels picks the channels it is largest on (a long subtitle on two lines); fitting the artifact never clips');
    app.ArtViewScaleDropDown.Value = 'kept';
    app.drawArtifactView();
    check(diff(ax.YLim) <= fitAll && numel(ax.YTick) == 2, 'fitting the kept signal gives lanes no wider');
    check(abs(app.ArtViewLanesField.Value - diff(ax.YLim) / 2) < 1e-6 * diff(ax.YLim), 'Lanes shows the spacing drawn');
    app.ArtViewLanesField.Value = 123;
    app.ArtViewLanesField.ValueChangedFcn(app.ArtViewLanesField, []);
    check(app.ArtViewScaleDropDown.Value == "manual" && abs(ax.YTick(2) - ax.YTick(1) - 123) < 1e-9 ...
        && contains(ax.YLabel.String, "123 uV"), 'typing a lane spacing sets the scale by hand');
    app.drawArtifactView();
    check(abs(ax.YTick(2) - ax.YTick(1) - 123) < 1e-9, 'a manual spacing survives a redraw');
    app.ArtViewLanesField.Value = 0;
    app.ArtViewLanesField.ValueChangedFcn(app.ArtViewLanesField, []);
    check(app.ArtViewScaleDropDown.Value == "artifact" && abs(diff(ax.YLim) - fitAll) < 1e-6 * fitAll, ...
        'a spacing of 0 goes back to fitting the artifact');
    % The plot's Filter: the display only. As detected by default; a cut-off
    % typed filters it (Custom), one that cannot be applied is refused.
    w = app.ArtView.win;
    X0 = w.X;
    check(app.ArtViewFilterDropDown.Value == "detected" && app.ArtViewHighpassField.Value == 0 ...
        && app.ArtViewLowpassField.Value == 0 && w.view == "broadband, as detected", ...
        'the plot''s Filter is As detected, its fields the cut-offs detection used (none)');
    app.ArtViewLowpassField.Value = 3000;
    app.ArtViewLowpassField.ValueChangedFcn(app.ArtViewLowpassField, struct('PreviousValue', 0));
    w = app.ArtView.win;
    m = size(w.X, 1);
    dCur = app.currentDataset();
    Xr = dCur.readWindowUV(0, nSamp, Reference=true);   % the filter's margin takes in the whole recording
    if ~dCur.supportsRandomAccess(); Xr = double(single(Xr)); end   % the plot keeps a chunk in single
    Xf = dCur.filterContinuous(Xr, Type="lowpass", Cutoff=3000, Order=4, Fs=Fs);
    check(app.ArtViewFilterDropDown.Value == "custom" && w.view == "low-passed at 3000 Hz, display filter" ...
        && isequal(size(w.X), size(X0)) && max(abs(w.X - Xf(w.s0 + (1:m), :)), [], 'all') < 1e-6 * max(abs(Xf), [], 'all') ...
        && any(contains(string(ax.Subtitle.String), "low-passed at 3000 Hz, display filter")), ...
        'a Low-pass typed draws the window low-passed (4th order, zero phase), Custom, and the subtitle says so');
    check(isequal(w.acfg.FilterCutoff, 3000) && w.acfg.FilterType == "lowpass" && w.acfg.Filter, ...
        'the window''s settings are the filter drawn (Measure reads with them)');
    app.ArtViewHighpassField.Value = 5000;
    app.ArtViewHighpassField.ValueChangedFcn(app.ArtViewHighpassField, struct('PreviousValue', 0));
    check(app.ArtViewHighpassField.Value == 0 && contains(app.StatusBar.Text, "must be above") ...
        && app.ArtView.win.view == "low-passed at 3000 Hz, display filter", ...
        'a High-pass above the Low-pass is refused: the field goes back, the status line says why');
    app.ArtViewLowpassField.Value = Fs / 2;
    app.ArtViewLowpassField.ValueChangedFcn(app.ArtViewLowpassField, struct('PreviousValue', 3000));
    check(app.ArtViewLowpassField.Value == 3000 && contains(app.StatusBar.Text, "half the sample rate"), ...
        'a cut-off at the Nyquist frequency is refused');
    lp0 = app.ICALowpassField.Value;
    app.ICALowpassField.Value = 300;
    app.ArtViewFilterDropDown.Value = 'icafit';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    check(app.ArtView.win.view == "band-passed 1-300 Hz, as the ICA fit" && app.ArtViewHighpassField.Value == 1 ...
        && app.ArtViewLowpassField.Value == 300, ...
        'As the ICA fit takes the ICA tab''s Fit high-pass and Fit low-pass; the fields show them');
    app.ICALowpassField.Value = lp0;
    app.ArtViewFilterDropDown.Value = 'theta';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    check(app.ArtView.win.view == "band-passed 4-8 Hz, theta band" && app.ArtViewHighpassField.Value == 4 ...
        && app.ArtViewLowpassField.Value == 8 && any(string(app.ArtViewFilterDropDown.Items) == "High gamma"), ...
        'Filter offers the EEG bands (SignalFilter.presets): Theta band-passes the plot 4-8 Hz; the fields show its edges');
    app.ArtViewFilterDropDown.Value = 'spike';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    check(app.ArtView.win.view == "band-passed 300-6000 Hz, spike band" && app.ArtViewHighpassField.Value == 300 ...
        && app.ArtViewLowpassField.Value == 6000, 'Filter offers the spike band, 300-6000 Hz, after the EEG bands');
    app.ArtViewFilterDropDown.Value = 'raw';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    check(app.ArtView.win.view == "broadband, raw recording" && app.ArtViewHighpassField.Value == 0 ...
        && app.ArtViewLowpassField.Value == 0, 'Raw recording draws the window with no filter; the fields say 0 (none)');
    app.ArtViewFilterDropDown.Value = 'detected';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    check(isequal(app.ArtView.win.X, X0) && app.ArtView.win.view == "broadband, as detected" ...
        && app.ArtViewHighpassField.Value == 0 && app.ArtViewLowpassField.Value == 0, ...
        'As detected draws the window as detection saw it again');
    app.ArtViewContextField.Value = 0; app.ArtViewChannelsField.Value = 8; app.ArtViewScaleDropDown.Value = 'artifact';
    app.ArtThresholdField.Value = 1e6;
    app.onArtifactControlsChanged();
    app.onDetectArtifacts();
    check(app.ArtView.previewed && isempty(app.ArtView.intervals) && strcmp(app.ArtViewNextButton.Enable, 'off') ...
        && any(contains(string(get(findobj(ax, 'Type', 'text'), 'String')), "No artifacts detected")), ...
        'a preview that detects nothing says so');
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    check(~app.ArtView.previewed && isempty(app.ArtView.win) && isequaln(app.Config.Artifacts, art0), ...
        'a dataset change clears the viewer; the settings are back as loaded');
end

if S.sec("3a0b", "Artifacts tab: probe layout, shanks, voltage and time scale")
    check(~app.ArtProbeOrderCheckBox.Value && strcmp(app.ArtProbeOrderCheckBox.Enable, 'off') ...
        && isempty(app.ArtViewShankButtons) && app.ArtViewShankColorCheckBox.Value ...
        && numel(app.ArtChannelTable.ColumnName) == 4, ...
        'without a probe: no probe order or shanks to pick, color by shank on by default, no Shank column');
    check(app.ArtViewHelpButton.Text == "" && endsWith(string(app.ArtViewHelpButton.Icon), "help.svg") ...
        && isempty(findall(app.TabArtifacts, 'Type', 'uilabel', '-regexp', 'Text', '^Click the strip')), ...
        'the plot''s help is on "?", not in a text under it');
    artGrid = app.ArtResultTabs.Parent;
    check(~app.ArtResultsButton.Value && ~app.ArtResultTabs.Visible && isequal(artGrid.ColumnWidth{3}, 0), ...
        'the Preview / Selection column is hidden at the start: the plot takes its width');
    app.ArtResultsButton.Value = true;
    app.ArtResultsButton.ValueChangedFcn(app.ArtResultsButton, []);
    shown = app.ArtResultTabs.Visible && isequal(artGrid.ColumnWidth{3}, 350);
    app.ArtResultsButton.Value = false;
    app.ArtResultsButton.ValueChangedFcn(app.ArtResultsButton, []);
    check(shown && ~app.ArtResultTabs.Visible && isequal(artGrid.ColumnWidth{3}, 0), ...
        'Preview / Selection shows the column, and hides it again');
    checkPlotControls(app, "artifacts", app.ArtControlsButton, app.ArtViewAxes, app.ArtViewNoteLabel, app.ArtMeasureButton);
    dA = app.Project.Datasets(1);
    dA.ProbeFile = probe2;   % two shanks, the channels crossing between them (the setup)
    L = dA.channelLayout();
    check(L.hasProbe && isequal(L.order, [4 2 3 1]) && isequal(L.shank, [2 1 2 1]) && isequal(L.shanks, [1 2]), ...
        'channelLayout places the channels: by shank, the top of each shank first');
    app.syncArtProbeControls();
    shb = app.ArtViewShankButtons;
    check(app.ArtProbeOrderCheckBox.Value && strcmp(app.ArtProbeOrderCheckBox.Enable, 'on') ...
        && isequal([shb.UserData], [1 2]) && all([shb.Value]), ...
        'with a probe: probe order is on by default and a Shanks button per shank, all on');
    detected();
    w = app.ArtView.win;
    lanes = @() string(ax.YTickLabel(:)).';   % bottom lane first
    artT = app.ArtChannelTable.Data;
    check(isequal(lanes(), w.names([1 3 2 4])) && isscalar(findall(ax, 'Type', 'constantline', 'InterceptAxis', 'y')) ...
        && isequal(cell2mat(artT(:, 1)).', [4 2 3 1]) && isequal(cell2mat(artT(:, 3)).', [1 1 2 2]), ...
        'the lanes and the table follow the probe (a dotted line between the shanks, a Shank column)');
    k1 = findobj(ax, 'Type', 'line', 'DisplayName', 'Shank 1');
    k2 = findobj(ax, 'Type', 'line', 'DisplayName', 'Shank 2');
    check(~isempty(k1) && ~isempty(k2) && ~isequal(k1(1).Color, k2(1).Color) ...
        && isempty(findobj(ax, 'Type', 'line', 'DisplayName', 'Kept')), 'color by shank: each shank in its own color');
    c1 = k1(1).Color; c2 = k2(1).Color;   % the lines go with the next draw
    shLab = @(a) sortrows(table(string(get(findall(a, 'Tag', 'shankLabel'), {'String'})), ...
        cell2mat(get(findall(a, 'Tag', 'shankLabel'), {'Color'})), 'VariableNames', ["txt" "color"]), 'txt');
    lb = shLab(ax);
    check(isequal(lb.txt.', ["Shank 1" "Shank 2"]) && isequal(lb.color, [c1; c2]) && numel(findall(ax, 'Tag', 'shankBar')) == 2, ...
        'each shank is labeled once, in its color, with a bar beside its lanes');
    check(isempty(ax.Legend) && isequal(shb(1).BackgroundColor, c1) && isequal(shb(2).BackgroundColor, c2) ...
        && all(strcmp({shb.Enable}, 'on')), 'no legend: the Shanks buttons are filled with their shanks'' colors');
    app.ArtViewHeatDropDown.Value = 'signal';
    app.ArtViewHeatTracesCheckBox.Value = false;
    app.drawArtifactView();
    hmIm = findobj(ax, 'Tag', 'artHeat');
    check(isscalar(hmIm) && size(hmIm.CData, 1) == 4 && isequal(app.ArtView.drawn.ch, [4 2 3 1]) ...
        && isequal(lanes(), w.names([1 3 2 4])) && isempty(findobj(ax, 'Type', 'line')) ...
        && contains(join(string(ax.Subtitle.String)), "heatmap: the signal"), ...
        'Heatmap: Signal, Traces on top unticked: the signal alone, a row per channel in probe order');
    shb(1).Value = false;
    shb(1).ValueChangedFcn(shb(1), []);
    hmIm = findobj(ax, 'Tag', 'artHeat');
    check(isscalar(hmIm) && size(hmIm.CData, 1) == 2 && isequal(app.ArtView.drawn.ch, [3 1]), ...
        'a shank toggled off: the heatmap shows the other shank''s channels alone, in probe order');
    shb(1).Value = true;
    shb(1).ValueChangedFcn(shb(1), []);
    app.ArtViewHeatDropDown.Value = 'off';
    app.ArtViewHeatTracesCheckBox.Value = true;
    app.drawArtifactView();
    app.ArtProbeOrderCheckBox.Value = false;
    app.ArtProbeOrderCheckBox.ValueChangedFcn(app.ArtProbeOrderCheckBox, []);
    check(isequal(lanes(), w.names(4:-1:1)) && isempty(findall(ax, 'Type', 'constantline', 'InterceptAxis', 'y')) ...
        && isequal(cell2mat(app.ArtChannelTable.Data(:, 1)).', 1:4), 'unticked: recording order again, plot and table');
    check(isequal(shLab(ax).txt.', ["Shank 1" "Shank 2"]) && numel(findall(ax, 'Tag', 'shankBar')) == 4, ...
        'in recording order the shanks'' lanes are apart: a bar beside each group, still one label per shank');
    shb(1).Value = false;
    shb(1).ValueChangedFcn(shb(1), []);
    check(numel(ax.YTick) == 2 && all(ismember(lanes(), w.names([1 3]))) && contains(join(string(ax.Subtitle.String)), "on shank 2") ...
        && isequal(shb(1).FontColor, c1) && ~isequal(shb(1).BackgroundColor, c1) && isequal(shb(2).BackgroundColor, c2), ...
        'a shank toggled off: the other''s channels only; its button keeps its color in its text');
    shb(2).Value = false;
    shb(2).ValueChangedFcn(shb(2), []);
    check(shb(2).Value && numel(ax.YTick) == 2, 'the last shank shown stays on');
    allB = app.ArtViewShankAllButton;
    wasOn = strcmp(allB.Enable, 'on');
    allB.ButtonPushedFcn(allB, []);
    check(wasOn && all([shb.Value]) && numel(ax.YTick) == 4 && isequal(shb(1).BackgroundColor, c1) ...
        && strcmp(allB.Enable, 'off'), 'All shows every shank again, and is off while all are shown');
    shb(1).Value = false;
    shb(1).ValueChangedFcn(shb(1), []);
    app.ArtViewShankColorCheckBox.Value = false;
    app.drawArtifactView();
    check(~isempty(findobj(ax, 'Type', 'line', 'DisplayName', 'Kept')) && isequal(shb(2).BackgroundColor, [0.1 0.1 0.1]), ...
        'color by shank off: the kept signal is black again, and so is the Shanks button');
    shb(1).Value = true;
    app.ArtViewShankColorCheckBox.Value = true;
    app.drawArtifactView();

    % Scale: the plot's keys and wheel, with the pointer over it.
    pp = getpixelposition(ax, true);
    app.Fig.CurrentPoint = pp(1:2) + pp(3:4) / 2;
    keyEvt = @(k, mods) struct('Key', k, 'Modifier', {mods});
    xFull = ax.XLim; yFull = diff(ax.YLim);
    check(app.onArtViewInput("key", keyEvt('uparrow', {})) && app.ArtView.gain > 1 && diff(ax.YLim) < yFull ...
        && ~contains(ax.YLabel.String, "clipped"), 'up arrow scales the voltage up (the lanes fewer microvolts apart), nothing cut by default');
    % Clip to lanes (off by default): ticked, the lanes are cut at their edges
    % (each line within a lane, 2 x spacing / 2.1 tall), the spacing kept; unticked, as before.
    laneY = @() arrayfun(@(h) h.YData, findobj(ax, 'Type', 'line', 'Tag', ''), 'UniformOutput', false);
    yUncut = laneY();
    tickUncut = ax.YTick;
    clipOff = ~app.ArtViewClipCheckBox.Value && app.ArtViewClipCheckBox.Enable == "on";
    app.ArtViewClipCheckBox.Value = true;
    app.ArtViewClipCheckBox.ValueChangedFcn(app.ArtViewClipCheckBox, []);
    yCut = laneY();
    laneH = 2 * app.ArtView.drawn.spacing / 2.1;
    check(clipOff && contains(ax.YLabel.String, "larger values clipped") && isequal(ax.YTick, tickUncut) ...
        && numel(yCut) == numel(yUncut) && ~isequaln(yCut, yUncut) ...
        && all(cellfun(@(v) max(v) - min(v) <= laneH * (1 + 1e-9), yCut)), ...
        'Clip to lanes: off by default; ticked, the larger values are cut at the lane''s edges (the y label says so), the spacing kept');
    app.ArtViewClipCheckBox.Value = false;
    app.ArtViewClipCheckBox.ValueChangedFcn(app.ArtViewClipCheckBox, []);
    check(isequaln(laneY(), yUncut) && ~contains(ax.YLabel.String, "clipped"), 'Clip to lanes unticked: the lanes are drawn whole again');
    check(app.onArtViewInput("key", keyEvt('rightarrow', {'shift'})) && diff(ax.XLim) < diff(xFull), 'Shift+right zooms time in');
    xz = ax.XLim;
    app.onArtViewInput("key", keyEvt('rightarrow', {}));
    check(ax.XLim(1) > xz(1) && abs(diff(ax.XLim) - diff(xz)) < 1e-9, 'right arrow pans later in time');
    xz = ax.XLim;
    check(app.onArtViewInput("key", keyEvt('leftarrow', {'control'})) ...
        && abs(ax.XLim(1) - max(xz(1) - diff(xz), app.ArtView.drawn.span(1))) < 1e-9 && abs(diff(ax.XLim) - diff(xz)) < 1e-9 ...
        && ~app.onArtViewInput("key", keyEvt('s', {'control'})), ...
        'Ctrl+left pans a whole view earlier, as on the Visualize plot; Ctrl+letters are the menus''');
    app.onArtViewInput("key", keyEvt('rightarrow', {'control'}));
    xz = ax.XLim;
    app.drawArtifactView();
    check(max(abs(ax.XLim - xz)) < 1e-9, 'a redraw of the same artifact keeps the time zoom');
    app.ArtView.mods = strings(1, 0);
    app.onArtViewInput("scroll", struct('VerticalScrollCount', -1));
    check(diff(ax.XLim) < diff(xz), 'the wheel zooms time');
    key0 = app.ArtView.drawn.key;
    for i = 1:8
        app.onArtViewInput("scroll", struct('VerticalScrollCount', 1));
    end
    check(abs(diff(app.ArtView.drawn.span) - (nSamp - 1) / Fs) < 1e-9 && isequal(app.ArtView.drawn.key, key0) ...
        && max(abs(ax.XLim - app.ArtView.drawn.span)) < 1e-9 && isempty(app.ArtView.wide), ...
        'the wheel zooms out to the whole window; holding the whole recording, nothing more is read');
    g0 = app.ArtView.gain;
    app.ArtView.mods = "control";
    app.onArtViewInput("scroll", struct('VerticalScrollCount', 1));
    app.ArtView.mods = strings(1, 0);
    check(app.ArtView.gain < g0, 'Ctrl+wheel scales the voltage');
    app.Fig.CurrentPoint = [1 1];
    check(~app.onArtViewInput("key", keyEvt('uparrow', {})) && app.ArtView.gain < g0, ...
        'with the pointer off the plot the keys are left alone');
    app.Fig.CurrentPoint = pp(1:2) + pp(3:4) / 2;
    xz = ax.XLim;
    check(app.onArtViewInput("key", keyEvt('a', {})) && app.ArtView.gain == 1 && max(abs(ax.XLim - xz)) < 1e-9, ...
        'A: auto scale (the Scale fit again), the time zoom kept, as on the Visualize plot');
    app.ArtViewResetButton.ButtonPushedFcn(app.ArtViewResetButton, []);
    check(app.ArtView.gain == 1 && max(abs(ax.XLim - xFull)) < 1e-9 && abs(diff(ax.YLim) - yFull) < 1e-9, ...
        'Reset view: the whole window at the Scale fit');
    app.onArtViewInput("key", keyEvt('equal', {}));
    app.onArtViewInput("key", keyEvt('rightarrow', {'shift'}));
    app.ArtViewNextButton.ButtonPushedFcn(app.ArtViewNextButton, []);
    check(app.ArtView.gain > 1 && max(abs(ax.XLim - app.ArtView.drawn.span)) < 1e-9, ...
        'the next artifact keeps the voltage scale but shows its whole window');
    app.ArtViewScaleDropDown.Value = 'manual';
    app.ArtViewLanesField.Value = 200;
    g0 = app.ArtView.gain;
    app.onArtViewInput("key", keyEvt('uparrow', {}));
    check(abs(app.ArtViewLanesField.Value - 160) < 1e-9 && app.ArtView.gain == g0 ...
        && abs(ax.YTick(2) - ax.YTick(1) - 160) < 1e-9, 'with Scale: Manual the voltage keys change Lanes');
    app.onArtViewInput("key", keyEvt('a', {}));
    check(app.ArtViewScaleDropDown.Value == "artifact" && app.ArtView.gain == 1, 'A from Scale: Manual fits the artifact again');
    app.selectTab(app.TabArtifacts);
    g0 = app.ArtView.gain;
    app.Fig.WindowKeyPressFcn(app.Fig, keyEvt('uparrow', {}));
    check(app.ArtView.gain > g0, 'on the Artifacts tab the figure''s keys reach the plot');
    app.selectTab(app.TabProject);
    g0 = app.ArtView.gain;
    app.Fig.WindowKeyPressFcn(app.Fig, keyEvt('uparrow', {}));
    check(app.ArtView.gain == g0, 'on another tab they do not');
    shb(1).Value = false;
    shb(1).ValueChangedFcn(shb(1), []);
    app.ArtProbeOrderCheckBox.Value = false;
    app.ArtProbeOrderCheckBox.ValueChangedFcn(app.ArtProbeOrderCheckBox, []);
    app.selectDataset(1, Reset=true);
    shb2 = app.ArtViewShankButtons;
    check(isequal(shb2, shb) && ~shb2(1).Value && shb2(2).Value && app.ArtView.layoutProbe == probe2 ...
        && ~app.ArtProbeOrderCheckBox.Value && strcmp(app.ArtProbeOrderCheckBox.Enable, 'on'), ...
        'a dataset change on the same probe keeps the shanks hidden and probe order unticked');
    vH = AppPrefs.getpref(g, 'HiddenShanks');
    check(isscalar(vH.Artifacts) && strcmp(vH.Artifacts.probe, 'twoshank.json') && isequal(vH.Artifacts.hidden, 1) ...
        && isempty(vH.Visualize), ...
        'the shank hidden is saved at once as a preference, for the probe by its file name (the Artifacts row''s own)');
    % The Visualize tab: the same Shanks row and probe order, kept on the same probe.
    app.selectTab(app.TabVisualize);   % loads the active dataset
    app.Viewer.RenderDelay = 0;
    vb = app.VizShankButtons;
    check(isequal([vb.UserData], [1 2]) && all([vb.Value]) && app.VizSortByProbeCheckBox.Value ...
        && strcmp(app.VizSortByProbeCheckBox.Enable, 'on') && isequal(app.Viewer.Channels, [4 2 3 1]) ...
        && app.VizTraceColorDropDown.Value == "shank" && max(abs(vb(1).BackgroundColor - [0 0.45 0.74])) < 1e-9, ...
        'Visualize: a Shanks button per shank in its color (traces by shank), lanes in probe order, as on the Artifacts plot');
    vb(1).Value = false;
    vb(1).ValueChangedFcn(vb(1), []);
    check(isequal(app.Viewer.Channels, [3 1]) && strcmp(app.VizShankAllButton.Enable, 'on') ...
        && isequal(vb(1).FontColor, [0 0.45 0.74]), 'Visualize: shank 1 hidden, its lanes go');
    vH = AppPrefs.getpref(g, 'HiddenShanks');
    check(isscalar(vH.Visualize) && strcmp(vH.Visualize.probe, 'twoshank.json') && isequal(vH.Visualize.hidden, 1), ...
        'Visualize: the shank hidden is saved as a preference too, apart from the Artifacts row''s');
    app.VizSortByProbeCheckBox.Value = false;
    app.VizSortByProbeCheckBox.ValueChangedFcn(app.VizSortByProbeCheckBox, []);
    app.onPlotVisualization();   % Reload data: the same probe
    check(isequal(app.VizShankButtons, vb) && ~vb(1).Value && ~app.VizSortByProbeCheckBox.Value ...
        && isequal(app.Viewer.Channels, [1 3]), ...
        'Visualize: a reload on the same probe keeps the shank hidden and probe order unticked');
    app.VizShankAllButton.ButtonPushedFcn(app.VizShankAllButton, []);
    check(isequal(app.Viewer.Channels, [1 2 3 4]) && strcmp(app.VizShankAllButton.Enable, 'off') ...
        && isempty(app.HiddenShanks.Visualize), 'Visualize: All shows every shank again, and the probe has nothing hidden to remember');
    app.selectTab(app.TabProject);
    dA.ProbeFile = "";
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    check(~app.ArtProbeOrderCheckBox.Value && isempty(app.ArtViewShankButtons), ...
        'without the probe again the probe controls go back off');
    app.ProbeDefaultField.Value = char(probe2);
    app.onConfigChanged();
    shb3 = app.ArtViewShankButtons;
    check(app.ArtProbeOrderCheckBox.Value && isequal([shb3.UserData], [1 2]) ...
        && isequal([shb3.Value], [false true]), ...
        sprintf(['a dataset without a probe of its own is laid out on the default probe (as the pipeline uses it); ' ...
        'its Shanks row, built again, hides the shank last hidden on that probe (shanks %s, shown %s, remembered %s)'], ...
        mat2str([shb3.UserData]), mat2str([shb3.Value]), mat2str([app.HiddenShanks.Artifacts.hidden])));
    app.ArtViewShankAllButton.ButtonPushedFcn(app.ArtViewShankAllButton, []);
    check(all([shb3.Value]) && isempty(app.HiddenShanks.Artifacts), 'All: every shank shown, nothing to remember');
    app.ProbeDefaultField.Value = '';
    app.onConfigChanged();
    check(~app.ArtProbeOrderCheckBox.Value && isempty(app.ArtViewShankButtons), ...
        'and without a default probe the probe controls go back off');
end

if S.sec("3a0c", "Artifacts tab: marking manual periods on the plot")
    app.selectTab(app.TabArtifacts);
    manual0 = dA.ManualArtifacts;
    nm0 = size(manual0, 1);
    check(strcmp(app.ArtManualButton.Text, sprintf("Manual periods (%d)...", nm0)) ...
        && (isempty(app.ArtManualDialog) || ~isvalid(app.ArtManualDialog)) ...
        && isempty(findall(groot, 'Type', 'figure', 'Tag', 'ManualArtifactsDialog')), ...
        'the tab holds only Manual periods..., with the count; the list and Mark artifacts are in its window, not open yet');
    for p = ["ManualDialogOnTop", "ManualDialogPosition"]
        if AppPrefs.ispref(g, p); AppPrefs.rmpref(g, p); end
    end
    app.ArtManualButton.ButtonPushedFcn(app.ArtManualButton, []);
    mdlg = app.ArtManualDialog;
    check(isscalar(mdlg) && isvalid(mdlg) && string(mdlg.WindowStyle) == "alwaysontop" && app.ArtManualOnTopCheckBox.Value ...
        && string(mdlg.Name) == "Manual periods: " + dA.Name && contains(app.ArtManualLabel.Text, dA.Name) ...
        && size(app.ArtManualTable.Data, 1) == nm0 && ~app.ArtMarkButton.Value, ...
        'Manual periods... opens its window: in front of the app but not modal, the active dataset''s periods listed');
    app.ArtManualOnTopCheckBox.Value = false;
    app.ArtManualOnTopCheckBox.ValueChangedFcn(app.ArtManualOnTopCheckBox, []);
    check(string(mdlg.WindowStyle) == "normal" && ~AppPrefs.getpref(g, 'ManualDialogOnTop'), ...
        'Keep on top of the app unticked: the app may cover the window; the choice is kept');
    app.ArtManualOnTopCheckBox.Value = true;
    app.ArtManualOnTopCheckBox.ValueChangedFcn(app.ArtManualOnTopCheckBox, []);
    check(string(mdlg.WindowStyle) == "alwaysontop" && AppPrefs.getpref(g, 'ManualDialogOnTop'), 'ticked again: in front of the app');
    app.ArtManualButton.ButtonPushedFcn(app.ArtManualButton, []);
    check(app.ArtManualDialog == mdlg && numel(findall(groot, 'Type', 'figure', 'Tag', 'ManualArtifactsDialog')) == 1, ...
        'Manual periods... again brings the open window to the front: no second one');
    check(isempty(app.ArtView.win) && strcmp(app.ArtMarkButton.Enable, 'off') && strcmp(app.ArtViewGotoField.Enable, 'on') ...
        && ~isprop(app, 'ArtViewTabs') && ~isprop(app, 'VizArtButton') ...
        && any(contains(string(get(findobj(ax, 'Type', 'text'), 'String')), "Go to (s)")), ...
        'one plot: before a preview nothing is drawn to mark on, and the plot points to Go to (s)');
    dur = nSamp / Fs;
    app.ArtViewGotoField.Value = 0.004;
    app.ArtViewGotoField.ValueChangedFcn(app.ArtViewGotoField, []);
    w = app.ArtView.win;
    check(isstruct(w) && w.k == 0 && isequal(app.ArtView.free, [0, (nSamp - 1) / Fs]) && startsWith(ax.Title.String, "Recording from") ...
        && isempty(findobj(ax, 'Tag', 'artOnset')) && strcmp(app.ArtMarkButton.Enable, 'on') && strcmp(app.ArtViewContextField.Enable, 'off') ...
        && nOf(colManual) == 1 && nOf(colAuto) == 0 && nKept() == numAmp * (nSamp - nnz(manMask)) ...
        && startsWith(app.ArtViewNoteLabel.Text, "Red is what a run removes: the manual periods (purple)"), ...
        'Go to (s) shows a stretch of the recording (2 s, kept inside it), no artifact chosen; the manual period purple, removed (red)');

    % Marking: the pointer is placed through the figure, as in the bound editing above.
    pxAt = @(t) markPixel(ax, t);
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    check(app.ArtView.mark.on && contains(app.ArtMarkButton.Text, "ON") && strcmp(app.Fig.Pointer, 'crosshair') ...
        && isempty(ax.Interactions), 'Mark artifacts on: a crosshair, and the axes'' own pan gives way');
    drawnow;
    app.Fig.SelectionType = 'normal';
    app.Fig.CurrentPoint = pxAt(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(0.009);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    band = findobj(ax, 'Tag', 'artMarkBand');
    inFlight = isscalar(band) && isequal(band.FaceColor, colManual) && max(abs(band.Value - [0.005 0.009])) < 1e-9;
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    mA = readJsonFile(dA.manifestFile());
    check(inFlight && size(dA.ManualArtifacts, 1) == 2 && max(abs(dA.ManualArtifacts(2, :) - [0.005 0.009])) < 1e-9 ...
        && isequal(dA.ManualArtifacts(1, :), manual0) && size(app.ArtManualTable.Data, 1) == 2 ...
        && strcmp(app.ArtManualButton.Text, "Manual periods (2)...") && contains(app.ArtManualLabel.Text, "(2, saved") ...
        && isequal(size(mA.manual_artifacts), [2 2]) && isempty(findobj(ax, 'Tag', 'artMarkBand')) ...
        && isempty(app.Fig.WindowButtonMotionFcn) && nOf(colManual) == 2 && app.ArtView.mark.on, ...
        'a drag over the plot marks a period (a purple band while dragging): saved in the manifest, listed, shaded purple');
    app.Fig.CurrentPoint = pxAt(0.007);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(isequal(dA.ManualArtifacts, manual0) && size(app.ArtManualTable.Data, 1) == 1 && nOf(colManual) == 1 ...
        && max(abs(reshape(readJsonFile(dA.manifestFile()).manual_artifacts, 1, []) - manual0)) < 1e-12, ...
        'a click on a purple period removes it');
    app.Fig.CurrentPoint = pxAt(0.0101);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(isequal(dA.ManualArtifacts, manual0), 'a click where nothing is marked changes nothing');
    app.Fig.CurrentPoint = pxAt(0.012);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(dur + 0.01);   % released past the end of the plot
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(size(dA.ManualArtifacts, 1) == 2 && abs(dA.ManualArtifacts(2, 1) - 0.012) < 1e-9 ...
        && abs(dA.ManualArtifacts(2, 2) - (nSamp - 1) / Fs) < 1e-12, 'a drag past the window is kept inside it');
    app.onClearManualArtifacts(Confirm=false);
    check(isempty(dA.ManualArtifacts) && nOf(colManual) == 0 && isempty(app.ArtManualTable.Data), ...
        'Clear removes the periods, and the plot follows');
    app.RunActive = true;
    app.Fig.CurrentPoint = pxAt(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(0.009);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    app.RunActive = false;
    check(isempty(dA.ManualArtifacts), 'while a run is under way a mark is refused');
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('escape', {}));
    check(~app.ArtView.mark.on && ~app.ArtMarkButton.Value && strcmp(app.Fig.Pointer, 'arrow') ...
        && contains(app.ArtMarkButton.Text, "off") && isequal(ax.Interactions, pan0), ...
        'Escape turns marking off: the pointer and the pan come back');

    % A stretch pages through the recording with the stepping keys.
    app.showArtifactView([0.002 0.006]);
    app.Fig.CurrentPoint = pxAt(0.004);
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('pagedown', {}));
    f = app.ArtView.free;
    check(abs(f(1) - 0.006) < 1.5 / Fs && abs(diff(f) - 0.004) < 2 / Fs && app.ArtViewGotoField.Value == f(1), ...
        'on a stretch PgDn shows the next one as wide, and Go to (s) shows its start');
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('end', {}));
    check(abs(app.ArtView.free(2) - (nSamp - 1) / Fs) < 1e-12, 'End: the end of the recording');
    check(abs(diff(app.ArtView.free) - diff(f)) < 1.5 / Fs, 'End keeps the width of the stretch');
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('home', {}));
    check(app.ArtView.free(1) == 0, 'Home: its start');
    f0 = app.ArtView.free;
    app.Fig.CurrentPoint = pxAt(mean(f0));
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('leftarrow', {'shift'}));
    f = app.ArtView.free;
    check(app.ArtView.win.k == 0 && f(1) == 0 && abs(diff(f) - 3 * diff(f0)) <= 2 / Fs && app.ArtViewGotoField.Value == 0 ...
        && ax.XLim(1) == 0 && abs(diff(ax.XLim) - 1.5 * diff(f0)) < 1e-9, ...
        'Shift+left past a stretch reads a wider one (twice the view, from the recording''s start), the view as asked');

    % Measure: a drag selects a stretch and scores it with every method.
    colSel = [0.15 0.45 0.9];
    app.showArtifactView([0 0.012]);
    check(strcmp(app.ArtMeasureButton.Enable, 'on') && size(app.ArtSelectionMethodTable.Data, 1) == 0 ...
        && contains(app.ArtSelectionLabel.Text, "Measure"), 'Measure is on offer once a window is drawn; no selection yet');
    app.ArtMeasureButton.Value = true;
    app.ArtMeasureButton.ValueChangedFcn(app.ArtMeasureButton, []);
    check(app.ArtView.mark.on && app.ArtView.mark.kind == "measure" && contains(app.ArtMeasureButton.Text, "ON") ...
        && ~app.ArtMarkButton.Value && strcmp(app.Fig.Pointer, 'crosshair') && isempty(ax.Interactions), ...
        'Measure on: the same crosshair drag, Mark artifacts off');
    drawnow;
    nMan0 = size(dA.ManualArtifacts, 1);
    app.Fig.SelectionType = 'normal';
    app.Fig.CurrentPoint = pxAt(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(0.009);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    band = findobj(ax, 'Tag', 'artMarkBand');
    inFlight = isscalar(band) && isequal(band.FaceColor, colSel);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    sel = app.ArtView.sel;
    mt = app.ArtSelectionMethodTable.Data;
    check(inFlight && isstruct(sel) && max(abs(sel.span - [0.005 0.009])) < 1e-9 && size(dA.ManualArtifacts, 1) == nMan0 ...
        && isscalar(findobj(ax, 'Tag', 'artSelection')) && nOf(colSel) == 1 ...
        && app.ArtResultTabs.SelectedTab == app.ArtSelectionTab ...
        && app.ArtResultTabs.Visible && app.ArtResultsButton.Value ...
        && height(mt) == 4 && all(startsWith(string(mt.Method), ["Running RMS", "MAD", "Absolute", "Common mode"])) ...
        && height(app.ArtSelectionTable.Data) == numAmp && startsWith(app.ArtSelectionLabel.Text, "0.0050 to 0.0090 s"), ...
        'a Measure drag selects the stretch (blue), marks nothing, and scores it per method and per channel (its column shown)');
    wM = app.ArtView.win;
    rowsM = ((wM.s0 + (0:size(wM.X, 1) - 1)') / wM.Fs) >= 0.005 & ((wM.s0 + (0:size(wM.X, 1) - 1)') / wM.Fs) < 0.009;
    Mref = dA.measureArtifacts(wM.X, rowsM, Fs=wM.Fs);
    check(strcmp(mt.Peak{3}, sprintf('%.0f uV', Mref.methods(3).peak)) || strcmp(mt.Peak{3}, sprintf('%.3g uV', Mref.methods(3).peak)), ...
        'the table shows measureArtifacts on the rows selected');
    app.ArtThresholdField.Value = 1;
    app.onArtifactControlsChanged();
    check(contains(app.ArtSelectionMethodTable.Data.Threshold{string(app.ArtMethodDropDown.Value) == ["rms" "mad" "microvolts" "commonmode"]}, "(set)") ...
        && startsWith(app.ArtSelectionMethodTable.Data.Threshold{string(app.ArtMethodDropDown.Value) == ["rms" "mad" "microvolts" "commonmode"]}, "1 "), ...
        'a new threshold on the left re-scores the selection');
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    check(app.ArtView.mark.on && app.ArtView.mark.kind == "mark" && ~app.ArtMeasureButton.Value && isstruct(app.ArtView.sel), ...
        'Mark artifacts on switches Measure off; the selection stays');
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('m', {}));
    check(app.ArtView.mark.kind == "measure" && app.ArtMeasureButton.Value && ~app.ArtMarkButton.Value, 'M over the plot: Measure');
    app.Fig.CurrentPoint = pxAt(0.007);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(isempty(app.ArtView.sel) && nOf(colSel) == 0 && height(app.ArtSelectionMethodTable.Data) == 0, ...
        'a click clears the selection');
    app.Fig.CurrentPoint = pxAt(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(0.009);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('pagedown', {}));
    check(isempty(app.ArtView.sel) && height(app.ArtSelectionMethodTable.Data) == 0, 'another window drops the selection');
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt('escape', {}));
    check(~app.ArtView.mark.on && ~app.ArtMeasureButton.Value && isequal(ax.Interactions, pan0), ...
        'Escape turns Measure off: the pan comes back');
    app.ArtResultTabs.SelectedTab = app.ArtResultTabs.Children(1);
    app.showArtResults(false);

    % With a preview: the detected artifacts orange beside the manual periods
    % purple, marking on an artifact's window, and back from a stretch to them.
    dA.ManualArtifacts = manual0;
    app.refreshManualArtifactsTable();
    detected();
    check(isempty(app.ArtView.free) && app.ArtView.win.k == 1 && strcmp(app.ArtMarkButton.Enable, 'on') ...
        && nOf(colAuto) > 0 && nOf(colManual) == 1 ...
        && ~isempty(findobj(ax, 'Type', 'constantregion', 'DisplayName', 'Detected (automatic)')), ...
        'a preview shows its first artifact: detected (automatic) orange, manual purple, on one plot');
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    drawnow;
    xl = ax.XLim;
    tA = xl(1) + 0.6 * diff(xl);
    tB = xl(1) + 0.8 * diff(xl);
    app.Fig.CurrentPoint = pxAt(tA);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = pxAt(tB);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    iv = dA.ManualArtifacts;
    check(any(iv(:, 1) <= tA + 1e-9 & iv(:, 2) >= tB - 1e-9) && app.ArtView.win.k == 1, ...
        'marking works on an artifact''s window too');
    dA.ManualArtifacts = manual0;
    app.saveManifests(dA);
    app.refreshManualArtifactsTable();
    app.ArtViewGotoField.Value = 0;
    app.ArtViewGotoField.ValueChangedFcn(app.ArtViewGotoField, []);
    check(app.ArtView.win.k == 0 && nOf(colAuto) == size(app.ArtView.intervals, 1) && app.ArtView.mark.on, ...
        'Go to (s) after a preview: the stretch shades every detected artifact in it; marking stays on');
    app.ArtViewNextButton.ButtonPushedFcn(app.ArtViewNextButton, []);
    check(isempty(app.ArtView.free) && app.ArtView.win.k == 1 && app.ArtViewSpinner.Value == 1, ...
        'Next from a stretch: the first artifact after its start');

    % The window: Esc in it stops marking, as over the plot; closing it
    % stops marking too (its button goes with it) and keeps where it was.
    mdlg.WindowKeyPressFcn(mdlg, kEvt('escape', {}));
    check(~app.ArtView.mark.on && ~app.ArtMarkButton.Value && isequal(ax.Interactions, pan0), ...
        'Esc in the Manual periods window turns marking off');
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    pMoved = fitToScreen([60 80 420 460]);
    mdlg.Position = pMoved;   % as if moved and resized
    mdlg.CloseRequestFcn(mdlg, []);
    check(~isvalid(mdlg) && ~app.ArtView.mark.on && strcmp(app.Fig.Pointer, 'arrow') && isequal(ax.Interactions, pan0) ...
        && isequal(AppPrefs.getpref(g, 'ManualDialogPosition'), pMoved), ...
        'closing the window turns marking off and remembers where it was left (ManualDialogPosition)');
    app.drawArtifactView();
    check(app.ArtView.win.k == 1, 'with the window closed the plot still draws');
    app.onManualArtifacts();
    mdlg = app.ArtManualDialog;
    check(max(abs(mdlg.Position - pMoved)) <= 2 && ~app.ArtMarkButton.Value && strcmp(app.ArtMarkButton.Enable, 'on') ...
        && size(app.ArtManualTable.Data, 1) == nm0, ...
        'the next window opens there, its periods listed, Mark artifacts off and ready on the window drawn');
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);

    % Marking stops on leaving the tab or the dataset, and is refused during a run.
    app.selectTab(app.TabProject);
    check(~app.ArtView.mark.on && ~app.ArtMarkButton.Value && isequal(ax.Interactions, pan0), ...
        'leaving the Artifacts tab stops marking');
    app.selectTab(app.TabArtifacts);
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    check(~app.ArtView.mark.on && isempty(app.ArtView.win) && isempty(app.ArtView.free) && strcmp(app.ArtMarkButton.Enable, 'off'), ...
        'a dataset change clears the plot, and with it marking');
    app.ArtViewGotoField.Value = 0;
    app.ArtViewGotoField.ValueChangedFcn(app.ArtViewGotoField, []);
    app.RunActive = true;
    app.ArtMarkButton.Value = true;
    app.ArtMarkButton.ValueChangedFcn(app.ArtMarkButton, []);
    app.RunActive = false;
    check(~app.ArtView.mark.on && ~app.ArtMarkButton.Value, 'while a run is under way marking cannot be turned on');
    app.selectDataset(1, Reset=true);
    dA.ManualArtifacts = manual0; dA.writeManifest();   % as the fixture had it
    app.refreshManualArtifactsTable();
    check(isvalid(mdlg) && size(app.ArtManualTable.Data, 1) == nm0 && contains(app.ArtManualLabel.Text, app.currentDataset().Name), ...
        'the window follows the active dataset');
    mdlg.CloseRequestFcn(mdlg, []);
    for p = ["ManualDialogOnTop", "ManualDialogPosition"]
        if AppPrefs.ispref(g, p); AppPrefs.rmpref(g, p); end
    end
    app.selectTab(app.TabProject);
end

if S.sec("3a0d", "Artifacts tab: the local reference and its window")
    scanned();
    app.selectDataset(1, Reset=true);
    % Two shanks side by side: channels 1-2 and 3-4.
    probeLR = string(fullfile(root, 'localTwoShank.json'));
    writeJsonFile(probeLR, struct('chanMap', (0:3).', 'xc', [0; 0; 200; 200], 'yc', [0; 20; 0; 20], 'kcoords', [1; 1; 2; 2]));
    probe0 = dA.ProbeFile;
    dA.ProbeFile = probeLR;
    R0 = app.Config.Reference;
    app.refreshReferencePanel();
    check(~app.ArtRefLocalCheckBox.Value && ~R0.Local && strcmp(app.ArtRefLocalButton.Enable, 'on') ...
        && contains(app.ArtRefLocalLabel.Text, "no local reference assigned"), ...
        'off by default; the panel says the active dataset has no local reference');
    app.ArtRefLocalCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(app.Config.Reference.Local && dA.localReferenceOn() && contains(app.ArtRefLocalLabel.Text, "A run would stop") ...
        && isequal(app.ArtRefLocalLabel.FontColor, [0.75 0.1 0.1]), ...
        'Local reference first: in the config and on the datasets; with no map the panel says, in red, that a run would stop');
    refTab = findobj(app.ArtSettingsTabs.Children, 'flat', 'Tag', 'reference');
    check(string(refTab.Title) == "Reference x" && contains(string(refTab.Tooltip), "A run would stop"), ...
        'the red line signs the Reference settings tab, which may not be shown, and its tooltip says why');
    app.onPlan();
    P = app.RunResultsTable.Data;
    check(any(P.Step == "spikes" & P.Status == "error: local reference"), ...
        'the plan stops on it before any step (error: local reference)');
    app.selectTab(app.TabArtifacts);
    app.onLocalReference();
    dlg = app.ArtRefLocalDialog;
    check(dlg.isOpen() && string(dlg.Fig.WindowStyle) == "modal" && isequal(dlg.Picker.BodyChannels, {[1 2], [3 4]}) ...
        && contains(string(dlg.Fig.Name), "localTwoShank.json") && ~isempty(dlg.Problems), ...
        'Local reference... opens the modal window on the dataset''s probe, the problems listed');
    dlg.clickSite(2);
    dlg.clickSite(3);
    Mlr = struct('reference', {2, 3}, 'channels', {[1 2], [3 4]});
    check(isequal(dlg.Map, Mlr) && isempty(dlg.Problems), 'a click on a site of each shank: one reference per shank');
    dlg.save(false);
    mLR = EphysDataset.readManifest(dA.manifestFile());
    check(~dlg.isOpen() && isequal(dA.LocalReferenceMap, Mlr) && dA.LocalReferenceProbe == probeLR ...
        && numel(mLR.local_reference.groups) == 2 && contains(app.ArtRefLocalLabel.Text, "2 from 1-2; 3 from 3-4") ...
        && ~contains(app.ArtRefLocalLabel.Text, "would stop") && contains(app.StatusBar.Text, "saved on 1 dataset") ...
        && string(refTab.Title) == "Reference", ...
        'Save: the map on the dataset and in its manifest; the panel and the status bar say so, the tab unsigned');
    check(isequal(dA.excludedChannels(), [2 3]) && contains(app.ArtRefLocalLabel.Text, "Channel(s) 2-3"), ...
        'references on their own shanks are left out of every step, and the panel says so');
    app.onPlan();
    P = app.RunResultsTable.Data;
    check(~any(P.Status == "error: local reference"), 'with a reference on every shank the plan goes on');
    app.selectTab(app.TabArtifacts);
    app.onLocalReference();
    dlg = app.ArtRefLocalDialog;
    check(isequal(dlg.Map, Mlr) && dlg.Scope == "shank", 'opened again: the saved map');
    % Save and use for new datasets: the map on the dataset and as its probe's default
    check(~app.ArtRefLocalAutoCheckBox.Value && strcmp(dlg.Ctl.SaveDefault.Enable, 'on'), ...
        'Give new datasets their probe''s default: off by default; the window offers Save and use for new datasets');
    dlg.saveDefault();
    R1 = app.Config.Reference;
    check(~dlg.isOpen() && R1.LocalAutoAssign && app.ArtRefLocalAutoCheckBox.Value && isequal(R1.LocalDefaultProbes, probeLR) ...
        && isequal(R1.LocalDefaultMaps, "2: 1-2; 3: 3-4") && isequal(dA.LocalReferenceMap, Mlr) && startsWith(app.Fig.Name, "*") ...
        && contains(app.StatusBar.Text, "default of probe localTwoShank.json"), ...
        'Save and use for new datasets: the map on the dataset, and in the config as the probe''s default, the box ticked, the config unsaved');
    dA.LocalReferenceMap = [];   % a dataset without a map of its own
    dA.LocalReferenceProbe = "";
    dA.writeManifest();
    app.refreshReferencePanel();
    check(contains(app.ArtRefLocalLabel.Text, "takes the default of probe localTwoShank.json") ...
        && contains(app.ArtRefLocalLabel.Text, "2 from 1-2; 3 from 3-4") && ~contains(app.ArtRefLocalLabel.Text, "would stop"), ...
        'a dataset without a map: the panel says it takes its probe''s default, and checks that map');
    app.onPlan();
    P = app.RunResultsTable.Data;
    check(~any(P.Status == "error: local reference"), 'the plan checks it with its probe''s default: no stop');
    app.onScan();
    dA = app.Project.Datasets(1);
    mLR = EphysDataset.readManifest(dA.manifestFile());
    check(isequal(dA.LocalReferenceMap, Mlr) && dA.LocalReferenceProbe == probeLR && numel(mLR.local_reference.groups) == 2 ...
        && contains(app.StatusBar.Text, "1 dataset(s) without a local reference took their probe's default"), ...
        'Scan: the dataset takes its probe''s default, in its manifest; the status bar says so');
    app.ArtRefLocalAutoCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(~app.Config.Reference.LocalAutoAssign && isequal(app.Config.Reference.LocalDefaultProbes, probeLR), ...
        'unticked: off in the config, the probe''s default kept');
    app.selectTab(app.TabArtifacts);
    app.onLocalReference();
    dlg = app.ArtRefLocalDialog;
    dlg.clearAll();
    dlg.saveDefault();
    check(isempty(app.Config.Reference.LocalDefaultProbes) && isempty(app.Config.Reference.LocalDefaultMaps) ...
        && isempty(dA.LocalReferenceMap) && contains(app.StatusBar.Text, "has no default any more"), ...
        'an empty map saved as the default: the probe''s default removed');
    % put back
    dA.LocalReferenceMap = [];
    dA.LocalReferenceProbe = "";
    dA.ProbeFile = probe0;
    dA.writeManifest();
    app.Config.Reference = R0;
    app.applyReferenceSection(R0);
    app.onArtifactControlsChanged();
    check(~app.Config.Reference.Local && ~dA.localReferenceOn() && isempty(dA.excludedChannels()), ...
        'off again: the config and the datasets');
    app.selectTab(app.TabProject);
end

if S.sec("3a0e", "Artifacts tab: the ICA settings tab")
    scanned();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabArtifacts);
    c0 = app.Config;
    I0 = c0.ICA;
    icaTab = app.ICAEnableCheckBox.Parent.Parent;
    tabs = reshape(app.ArtSettingsTabs.Children, 1, []);
    at = @(t) find(tabs == t, 1);
    check(icaTab.Parent == app.ArtSettingsTabs && string(icaTab.Tag) == "ica" && string(icaTab.Title) == "ICA" ...
        && at(app.ArtBadCheckBox.Parent.Parent) < at(icaTab) && at(icaTab) < at(app.ArtRefDropDown.Parent.Parent), ...
        'ICA denoising is a settings tab of its own, between Bad channels and Reference');
    check(~I0.Enabled && ~app.ICAEnableCheckBox.Value && strcmp(app.ICAMethodDropDown.Enable, 'off') ...
        && strcmp(app.ICAComponentsAutoCheckBox.Enable, 'off') && strcmp(app.ICAComponentsField.Enable, 'off') ...
        && strcmp(app.ICAHighpassField.Enable, 'off') && strcmp(app.ICASelectionDropDown.Enable, 'off') ...
        && strcmp(app.ICAToleranceDefaultCheckBox.Enable, 'off') && strcmp(app.ICAToleranceField.Enable, 'off') ...
        && app.ICAToleranceDefaultCheckBox.Value && isnan(I0.Tolerance) && app.ICAToleranceField.Value == 1e-7 ...
        && strcmp(app.ICAMaxIterDefaultCheckBox.Enable, 'off') && strcmp(app.ICAMaxIterField.Enable, 'off') ...
        && app.ICAMaxIterDefaultCheckBox.Value && isnan(I0.MaxIterations) && app.ICAMaxIterField.Value == 500 ...
        && strcmp(app.ICAKeepUnconvergedCheckBox.Enable, 'off') && ~app.ICAKeepUnconvergedCheckBox.Value && ~I0.KeepUnconverged ...
        && strcmp(app.ICADeviceDropDown.Enable, 'off') && string(app.ICADeviceDropDown.Value) == "cpu" && I0.Device == "cpu" ...
        && strcmp(app.ICAComponentsButton.Enable, 'off') && ~logical(app.ICAMethodDropDown.Parent.Visible) ...
        && contains(app.ICAStatusLabel.Text, "no ICA components") && strcmp(app.SigICALFPCheckBox.Enable, 'off'), ...
        ['off by default: every control but Enable off, the settings out of view, the line neutral, the Signals ICA ' ...
         'ticks off; Method''s default ticked, the tolerance field showing Picard''s 1e-7 and the iteration ' ...
         'limit Picard''s 500; Keep a fit that did not converge unticked; Fit on: CPU']);
    check(I0.Groups == "all" && string(app.ICAGroupsDropDown.Value) == "all" && strcmp(app.ICAGroupsDropDown.Enable, 'off') ...
        && I0.TaperUm == 0 && app.ICATaperField.Value == 0 && strcmp(app.ICATaperField.Enable, 'off') ...
        && app.ICAGroupsDropDown.Parent.Parent == app.ICAMethodDropDown.Parent, ...
        'Fit: all channels together, Distance taper 0 (off) by default, both off with ICA, in the settings');
    check(I0.FitLowpassHz == 0 && app.ICALowpassField.Value == 0 && strcmp(app.ICALowpassField.Enable, 'off') ...
        && app.ICALowpassField.Parent == app.ICAMethodDropDown.Parent ...
        && isequal(app.ICALowpassField.Layout.Column, app.ICAHighpassField.Layout.Column) ...
        && app.ICALowpassField.Layout.Row == app.ICAHighpassField.Layout.Row + 1, ...
        'Fit low-pass: 0 (none) by default, off with ICA, in the settings right under Fit high-pass');

    % gather / apply: the panel's fields; those without a control keep the config's values
    I2 = I0; I2.Enabled = true; I2.Method = "rica"; I2.NumComponents = 3; I2.FitHighpassHz = 2.5; I2.FitLowpassHz = 400;
    I2.Selection = "auto";
    I2.Tolerance = 1e-5; I2.MaxIterations = 3000; I2.Device = "gpu"; I2.KeepUnconverged = true;
    I2.Groups = "shank"; I2.TaperUm = 35;
    I2.FitSegmentSec = 3; I2.LineHz = 50; I2.Suggest_Kurtosis = 8;
    c2 = c0; c2.ICA = I2;
    c2.Signals.LFP = true; c2.Signals.MUA = true; c2.Signals.LFP_ICA = false; c2.Signals.MUA_ICA = true;
    app.applyConfig(c2);
    g2 = app.gatherConfig();
    Ig = g2.ICA;
    check(Ig.Enabled && Ig.Method == "rica" && Ig.NumComponents == 3 && Ig.FitHighpassHz == 2.5 && Ig.Selection == "auto" ...
        && Ig.Tolerance == 1e-5 && ~app.ICAToleranceDefaultCheckBox.Value && strcmp(app.ICAToleranceField.Enable, 'on') ...
        && Ig.MaxIterations == 3000 && ~app.ICAMaxIterDefaultCheckBox.Value && strcmp(app.ICAMaxIterField.Enable, 'on') ...
        && Ig.KeepUnconverged && app.ICAKeepUnconvergedCheckBox.Value && strcmp(app.ICAKeepUnconvergedCheckBox.Enable, 'on') ...
        && Ig.Device == "gpu" && Ig.FitSegmentSec == 3 && Ig.LineHz == 50 && Ig.Suggest_Kurtosis == 8 && isequaln(Ig, app.Config.ICA) ...
        && isempty(app.ApplyRejected), ...
        'a config''s ICA section round-trips the panel (applyConfig / gatherConfig); the fields without a control keep their values');
    check(Ig.Groups == "shank" && string(app.ICAGroupsDropDown.Value) == "shank" && strcmp(app.ICAGroupsDropDown.Enable, 'on') ...
        && Ig.TaperUm == 35 && app.ICATaperField.Value == 35 && strcmp(app.ICATaperField.Enable, 'on'), ...
        'Fit (ICA.Groups) and Distance taper (ICA.TaperUm) round-trip, live while ICA is on');
    check(Ig.FitLowpassHz == 400 && app.ICALowpassField.Value == 400 && strcmp(app.ICALowpassField.Enable, 'on'), ...
        'Fit low-pass (ICA.FitLowpassHz) round-trips, live while ICA is on');
    app.ICAGroupsDropDown.Value = 'all';
    app.ICATaperField.Value = 0;
    app.ICALowpassField.Value = 0;
    app.onArtifactControlsChanged();
    check(app.Config.ICA.Groups == "all" && app.Config.ICA.TaperUm == 0 && app.Config.ICA.FitLowpassHz == 0, ...
        ['the item chosen in Fit is ICA.Groups, the number in Distance taper ICA.TaperUm, the one in Fit low-pass ' ...
         'ICA.FitLowpassHz (the defaults again, for the fits below)']);
    check(~app.ICAComponentsAutoCheckBox.Value && strcmp(app.ICAComponentsField.Enable, 'on') ...
        && strcmp(app.ICAMethodDropDown.Enable, 'on') && logical(app.ICAMethodDropDown.Parent.Visible) ...
        && strcmp(app.ICAComponentsButton.Enable, 'on'), ...
        'ICA on, a number of components: the settings live and in view, the number field on, ICA components... on');
    check(~g2.Signals.LFP_ICA && g2.Signals.MUA_ICA && ~app.SigICALFPCheckBox.Value && app.SigICAMUACheckBox.Value ...
        && strcmp(app.SigICALFPCheckBox.Enable, 'on') && strcmp(app.SigICAMUACheckBox.Enable, 'on') ...
        && strcmp(app.SigICASPIKECheckBox.Enable, ternary1(c2.Signals.SPIKE, 'on', 'off')), ...
        'the Signals ICA ticks round-trip (Signals.<TYPE>_ICA) and are live for the signals ticked while ICA is on');
    app.SigICALFPCheckBox.Value = true;
    app.onConvertControlsChanged();
    check(app.Config.Signals.LFP_ICA, 'the LFP ICA tick is Signals.LFP_ICA');
    app.ICAComponentsAutoCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(isnan(app.Config.ICA.NumComponents) && strcmp(app.ICAComponentsField.Enable, 'off'), ...
        'Automatic: NumComponents NaN, the number field off');
    app.ICAToleranceDefaultCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(isnan(app.Config.ICA.Tolerance) && strcmp(app.ICAToleranceField.Enable, 'off') ...
        && app.ICAToleranceField.Value == 1e-6, ...
        'Method''s default: Tolerance NaN, the field off, showing the method''s own (RICA: 1e-6)');
    app.ICAToleranceDefaultCheckBox.Value = false;
    app.ICAToleranceField.Value = 2e-6;
    app.onArtifactControlsChanged();
    check(app.Config.ICA.Tolerance == 2e-6 && strcmp(app.ICAToleranceField.Enable, 'on'), ...
        'Method''s default unticked: the value typed is ICA.Tolerance');
    app.ICAToleranceDefaultCheckBox.Value = true;   % the method's own again, for the fits below
    app.onArtifactControlsChanged();
    app.ICAMaxIterDefaultCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(isnan(app.Config.ICA.MaxIterations) && strcmp(app.ICAMaxIterField.Enable, 'off') ...
        && app.ICAMaxIterField.Value == 1000, ...
        'Method''s default (max iterations): MaxIterations NaN, the field off, showing the method''s own (RICA: 1000)');
    app.ICAMaxIterDefaultCheckBox.Value = false;
    app.ICAMaxIterField.Value = 2500;
    app.onArtifactControlsChanged();
    check(app.Config.ICA.MaxIterations == 2500 && strcmp(app.ICAMaxIterField.Enable, 'on'), ...
        'Method''s default (max iterations) unticked: the number typed is ICA.MaxIterations');
    app.ICAMaxIterDefaultCheckBox.Value = true;     % the method's own again, for the fits below
    app.onArtifactControlsChanged();
    app.ICAKeepUnconvergedCheckBox.Value = false;   % as by default, for the fits below
    app.onArtifactControlsChanged();
    check(~app.Config.ICA.KeepUnconverged && strcmp(app.ICAKeepUnconvergedCheckBox.Enable, 'on'), ...
        'Keep a fit that did not converge unticked: ICA.KeepUnconverged false');
    check(app.Config.ICA.Device == "gpu" && string(app.ICADeviceDropDown.Value) == "gpu" ...
        && strcmp(app.ICADeviceDropDown.Enable, 'off'), ...
        'Fit on: off for RICA (it always fits on the CPU), ICA.Device kept as it was ("gpu")');
    app.ICAMethodDropDown.Value = 'picard';
    app.onArtifactControlsChanged();
    devOn = strcmp(app.ICADeviceDropDown.Enable, 'on');
    app.ICADeviceDropDown.Value = 'cpu';
    app.onArtifactControlsChanged();
    check(devOn && app.Config.ICA.Device == "cpu" && app.Config.ICA.Method == "picard", ...
        'Fit on: live for Picard; the item chosen is ICA.Device');
    app.ICAMethodDropDown.Value = 'rica';   % RICA again, for the checks and the fits below
    app.onArtifactControlsChanged();
    app.ICAEnableCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(~app.Config.ICA.Enabled && strcmp(app.ICAMethodDropDown.Enable, 'off') && strcmp(app.ICASelectionDropDown.Enable, 'off') ...
        && strcmp(app.ICAKeepUnconvergedCheckBox.Enable, 'off') ...
        && strcmp(app.ICAGroupsDropDown.Enable, 'off') && strcmp(app.ICATaperField.Enable, 'off') ...
        && strcmp(app.ICAComponentsButton.Enable, 'off') && ~logical(app.ICAMethodDropDown.Parent.Visible) ...
        && strcmp(app.SigICALFPCheckBox.Enable, 'off') && strcmp(app.SigICAMUACheckBox.Enable, 'off') ...
        && app.Config.ICA.Method == "rica", ...
        'Enable unticked: the rest of the panel and the Signals ICA ticks off, the settings kept');
    app.ICAEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    check(dA.icaOn() && dA.ArtifactConfig.ICA.Method == "rica" && islogical(dA.ArtifactConfig.ICA.KeepUnconverged) ...
        && ~dA.ArtifactConfig.ICA.KeepUnconverged, 'the ICA section reaches the datasets (ArtifactConfig.ICA)');

    % the status line, from the dataset's properties alone (nothing is fitted here)
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.refreshReferencePanel();
    t = string(app.ICAStatusLabel.Text);
    check(contains(t, "not fitted yet") && contains(t, "suggestion rules pick") && ~contains(t, "would stop") ...
        && isempty(dA.ICAState), ...
        'no model, Selection auto: the line says it is not fitted yet and the rules will pick; nothing fitted');
    app.ICASelectionDropDown.Value = 'manual';
    app.onArtifactControlsChanged();
    t = string(app.ICAStatusLabel.Text);
    check(contains(t, "A run would stop") && contains(t, "never reviewed") && isequal(app.ICAStatusLabel.FontColor, [0.75 0.1 0.1]), ...
        'Selection by hand, never reviewed: the line says, in red, that a run would stop');
    check(startsWith(string(icaTab.Title), "ICA") && string(icaTab.Title) ~= "ICA" && contains(string(icaTab.Tooltip), "never reviewed"), ...
        'the line in red signs the ICA tab, and its tooltip says why (syncArtSettingsTabs)');
    dA.ICARemove = [1 3]; dA.ICARemoveSource = "manual";
    app.refreshReferencePanel();
    t = string(app.ICAStatusLabel.Text);
    check(contains(t, "2 removed (set by hand)") && ~contains(t, "would stop") && ~isequal(app.ICAStatusLabel.FontColor, [0.75 0.1 0.1]), ...
        'components set by hand: how many are removed and by whom, no stop');
    dA.ICARemove = double.empty(1, 0);
    app.refreshReferencePanel();
    check(contains(string(app.ICAStatusLabel.Text), "none removed (reviewed)"), 'reviewed, none removed: said so');
    dA.ICARemoveSource = "";
    app.ICASelectionDropDown.Value = 'auto';
    app.onArtifactControlsChanged();
    dA.ICAModelKey = "an_older_model";   % "waiting": a hand-made choice a refit voided under Selection "auto"
    app.refreshReferencePanel();
    t = string(app.ICAStatusLabel.Text);
    check(contains(t, "voided by a new fit") && contains(t, "A run would stop") && ~contains(t, "rules pick") ...
        && isequal(app.ICAStatusLabel.FontColor, [0.75 0.1 0.1]), ...
        'Selection auto, a hand-made choice voided by a refit: no suggestion promised, a run would stop (in red)');
    dA.ICAModelKey = "";

    % the tab state and the issues: ICA issues (step "reference") are the Artifacts tab's
    app.ICASelectionDropDown.Value = 'auto';
    app.onArtifactControlsChanged();
    I4 = app.Config.ICA;
    I4.Suggest_Breadth = NaN; I4.Suggest_CarCorr = NaN; I4.Suggest_LineRatio = NaN; I4.Suggest_Kurtosis = NaN; I4.Suggest_ArtifactRatio = NaN;
    app.Config.ICA = I4;   % no control: as a config would bring them
    app.onArtifactControlsChanged();
    check(~app.Config.Artifacts.Enabled && contains(tabTip(app, app.TabArtifacts), "every suggestion rule is off"), ...
        'an ICA issue colors the Artifacts tab with detection off, as a reference issue does');
    iss = table("reference", "ICA.Method", "error", "ICA.Method ""picard"" needs the Picard package.", ...
        'VariableNames', {'Step', 'Field', 'Severity', 'Message'});
    iss(2, :) = {"signals", "LFP_ICA", "warning", "ICA is on but none of the derived signals is ticked for it."};
    iss(3, :) = {"reference", "ICA.LineHz", "error", "ICA.LineHz must be a positive line frequency."};
    app.showIssues(iss);
    app.selectTab(app.TabRun);
    app.onIssueActivated(struct('InteractionInformation', struct('Row', 1, 'Column', 1)));
    check(app.Tabs.SelectedTab == app.TabArtifacts && contains(string(app.StatusBar.Text), "reference > ICA.Method") ...
        && app.ICAMethodDropDown.FontWeight == "bold" && app.ArtSettingsTabs.SelectedTab == icaTab, ...
        'a double-click on an ICA.Method issue opens the Artifacts tab on the Method box, its settings tab shown');
    app.selectTab(app.TabRun);
    app.onIssueActivated(struct('InteractionInformation', struct('Row', 2, 'Column', 1)));
    check(app.Tabs.SelectedTab == app.TabSignals && isequal(app.SigICALFPCheckBox.FontColor, [0.15 0.45 0.80]), ...
        'the Signals warning about the ICA ticks opens the Signals tab on the LFP ICA tick');
    app.selectTab(app.TabRun);
    app.onIssueActivated(struct('InteractionInformation', struct('Row', 3, 'Column', 1)));
    check(app.Tabs.SelectedTab == app.TabArtifacts && isequal(app.ICAEnableCheckBox.FontColor, [0.15 0.45 0.80]), ...
        'an ICA field without a control (LineHz) opens the panel''s Enable box');
    app.clearFlowHighlight();
    app.showIssues(table('Size', [0 4], 'VariableTypes', {'string', 'string', 'string', 'string'}, ...
        'VariableNames', {'Step', 'Field', 'Severity', 'Message'}));

    % the Diagram's ICA box opens the panel
    detailView();
    [htmlI, ~] = app.flowChartHTML();
    navI = string(regexp(htmlI, '(?<=data-nav=")ICAEnableCheckBox[^"]*', 'match', 'once'));
    check(~ismissing(navI) && navI ~= "" && numel(app.flowNavControls(navI)) == numel(split(navI, ",")), ...
        'the Diagram draws an ICA box while ICA is on, and every control it points at exists');
    app.onFlowNavigate(struct('HTMLEventName', 'navigate', 'HTMLEventData', struct('nav', char(navI), 'title', 'ICA denoising')));
    check(app.Tabs.SelectedTab == app.TabArtifacts && isequal(app.ICAMethodDropDown.FontColor, [0.15 0.45 0.80]) ...
        && contains(app.StatusBar.Text, "ICA denoising is set on the Artifacts tab"), ...
        'a click on the Diagram''s ICA box opens the Artifacts tab on the ICA tab, its controls marked');
    app.clearFlowHighlight();

    % Fit ticked: the ticked datasets' models fitted ahead of their review, then only read back
    icaFile = fullfile(dA.outputFolder(), dA.Name + "_ica.mat");
    if isfile(icaFile); delete(icaFile); end
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.ICASelectionDropDown.Value = 'manual';
    app.ICAHighpassField.Value = 0;   % the fixture's recording is 17 ms long: no high-pass of the fit sample
    app.onArtifactControlsChanged();
    ticked0 = app.tickedDatasetIndices();
    app.onSelectDatasets("all");
    check(string(app.ICAFitTickedButton.Text) == "Fit ticked" && strcmp(app.ICAFitTickedButton.Enable, 'on') ...
        && isequal(app.ICAFitTickedButton.Parent, app.ICAComponentsButton.Parent), ...
        'ICA on, a project scanned: Fit ticked is on, beside ICA components...');
    app.onICAFitTicked();
    sFit = string(app.StatusBar.Text);
    check(isfile(icaFile) && isstruct(dA.ICAState) && contains(sFit, "1 fitted, 0 already kept") ...
        && contains(sFit, "1 need their components reviewed") && isempty(dA.ICARemove) && dA.ICARemoveSource == "", ...
        'Fit ticked fits the ticked dataset''s model and keeps it in <Name>_ica.mat; Selection by hand: nothing chosen, it needs review');
    key1 = string(dA.ICAState.key);
    app.onICAFitTicked();
    check(contains(string(app.StatusBar.Text), "0 fitted, 1 already kept") && string(dA.ICAState.key) == key1, ...
        'a second Fit ticked fits nothing: the model kept is used, so ICA components... opens without a fit');

    % nothing on the plot: ICA components... shows a stretch from the middle of the recording, for the window to act on
    app.ArtView.win = []; app.ArtView.free = [];
    app.drawArtifactView();
    check(isempty(app.ArtViewGotoField.Value), 'nothing on the plot: Go to (s) is empty, so any time typed (0 too) is a change');
    lastwarn('');
    app.onICAComponents();
    [~, wid] = lastwarn();
    check(~strcmp(wid, 'MATLAB:class:DestructorError'), ...
        'ICA components... works out the model under its progress dialog without a cleanup warning');
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    w = app.ArtView.win;
    check(isstruct(w) && ~isfield(w, 'error') && w.k == 0 && isfield(w, 'ica') && ~isempty(w.ica) && w.ica.live ...
        && ~isempty(app.ArtView.free) && app.ArtViewGotoField.Value == app.ArtView.free(1) ...
        && abs(dlg.TimeSec - (w.s0 + size(w.X, 1) / 2) / w.Fs) < 1e-9 && strcmp(app.ArtViewICADropDown.Enable, 'on'), ...
        'ICA components... on an empty plot: a stretch of the recording drawn, with the window''s ticks; the window told the stretch');
    dlg.cancel();

    % the Artifacts plot follows the ICA components window: its ticks, the component it shows; the window on top, where last left
    ax = app.ArtViewAxes;
    subOf = @() strjoin(string(ax.Subtitle.String), " ");
    near = @(X, Y) max(abs(X - Y), [], 'all') <= 1e-5 * max([1, max(abs(Y), [], 'all')]);
    app.ArtViewICADropDown.Value = 'after';
    app.ArtViewICAFollowCheckBox.Value = true;
    app.ArtViewChannelsField.Value = 2;
    app.showArtifactView([0 0.012]);
    w = app.ArtView.win;
    check(isstruct(w) && isfield(w, 'ica') && ~isempty(w.ica) && near(w.X, double(w.ica.before)) ...
        && strcmp(app.ArtViewICADropDown.Enable, 'on') && strcmp(app.ArtViewICAFollowCheckBox.Enable, 'off') ...
        && contains(subOf(), "NOT ICA denoised"), ...
        'a model kept, components not reviewed: the window read as stored, nothing taken out; ICA on, Follow component off without the window');
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    check(~isempty(dlg) && dlg.isOpen() && string(dlg.Fig.WindowStyle) == "alwaysontop" ...
        && abs(dlg.TimeSec - (w.s0 + size(w.X, 1) / 2) / w.Fs) < 1e-9 && abs(dlg.WindowSec - size(w.X, 1) / w.Fs) < 1e-9 ...
        && strcmp(app.ArtViewICAFollowCheckBox.Enable, 'on'), ...
        'ICA components... opens on top of the app, not modal (the plot usable beside it), on the stretch the plot shows; Follow component on');
    app.ArtViewLowpassField.Value = 3000;
    app.ArtViewLowpassField.ValueChangedFcn(app.ArtViewLowpassField, struct('PreviousValue', 0));
    check(isequal(dlg.Filter, struct('Type', "lowpass", 'Cutoff', 3000, 'Order', 4)) ...
        && abs(dlg.TimeSec - (w.s0 + size(w.X, 1) / 2) / w.Fs) < 1e-9 && dlg.Ctl.Message.Text == "", ...
        'the plot''s Filter goes to the open window (its time course filtered as the plot is), on the same stretch');
    app.ArtViewFilterDropDown.Value = 'detected';
    app.ArtViewFilterDropDown.ValueChangedFcn(app.ArtViewFilterDropDown, []);
    a3 = app.ArtView.win.acfg;
    want = [];
    if a3.Filter
        want = struct('Type', string(a3.FilterType), 'Cutoff', reshape(double(a3.FilterCutoff), 1, []), ...
            'Order', double(a3.FilterOrder));
    end
    check(isequaln(dlg.Filter, want), 'As detected again: the window takes the detection filter (none: unfiltered)');
    xl = [w.s0, w.s0 + 200] / w.Fs;   % zoomed in
    ax.XLim = xl;
    dlg.tick(1);
    w2 = app.ArtView.win;
    st = dlg.State;
    Y = double(w2.ica.raw);
    Y(:, st.channels) = Y(:, st.channels) * icaProjection(st, 1).';
    Y = dA.applyReference(Y);
    a2 = w2.acfg;
    if a2.Filter && size(Y, 1) > 6 * a2.FilterOrder
        Y = dA.filterContinuous(Y, Type=a2.FilterType, Cutoff=a2.FilterCutoff, Order=a2.FilterOrder, Fs=w2.Fs);
    end
    Y = Y(w2.ica.keep, :);
    check(near(w2.X, Y) && ~near(w2.X, double(w2.ica.before)) && w2.ica.live && isequal(w2.ica.remove, 1) ...
        && contains(subOf(), "ICA component(s) 1 removed (ticked, not saved)") && isequal(ax.XLim, xl), ...
        'a tick in the window: the plot takes it out at once (projection, reference, filter, from the window as stored), says so, keeps its zoom');
    kk = min(2, size(st.U, 1));
    dlg.select(kk);
    [~, o] = sort(abs(st.A(:, kk)), 'descend');
    top = reshape(double(st.channels(o(1:2))), 1, []);
    check(isequal(sort(app.ArtView.drawn.ch), sort(top)) && contains(subOf(), "carrying most of ICA component " + kk), ...
        'a component picked, Follow component: the lanes are the 2 channels that carry most of it');
    app.ArtViewICAFollowCheckBox.Value = false;
    app.drawArtifactView();
    check(~contains(subOf(), "carrying most"), 'Follow component unticked: the lanes the window picks');
    app.ArtViewICAFollowCheckBox.Value = true;
    app.ArtViewICADropDown.Value = 'overlay';
    app.drawArtifactView();
    check(~isempty(findobj(ax.Children, 'flat', 'DisplayName', 'Original (before ICA)')) ...
        && contains(subOf(), "original in light blue"), 'ICA removed + original: the original drawn under it, named in the subtitle');
    app.ArtViewICADropDown.Value = 'original';
    app.drawArtifactView();
    check(isempty(findobj(ax.Children, 'flat', 'DisplayName', 'Original (before ICA)')) ...
        && contains(subOf(), "original (without ICA)"), 'Original (no ICA): the window without ICA alone');

    % Heatmap, under the lanes or alone: what the component picked brings, what ICA removes
    hmOf = @() findobj(ax, 'Tag', 'artHeat');
    check(string(app.ArtViewHeatDropDown.Value) == "off" && isempty(hmOf()) && app.ArtView.drawn.heat == "off" ...
        && strcmp(app.ArtViewHeatDropDown.Enable, 'on') && strcmp(app.ArtViewHeatTracesCheckBox.Enable, 'off'), ...
        'Heatmap Off (the default): no image; the list on with a window drawn, Traces on top off until a heatmap is picked');
    hmW = app.ArtView.win;
    hmM = size(hmW.X, 1);
    hmKept = ~dA.manualArtifactMask(hmM, hmW.s0, hmW.Fs);   % detection off: a run removes the manual period alone
    if ~any(hmKept); hmKept = true(hmM, 1); end
    hmCentered = @(H) H - median(H(hmKept, :), 1);           % as the lanes are centered
    hmY = double(hmW.ica.raw);                                % the window with component kk alone taken out, as above
    hmY(:, st.channels) = hmY(:, st.channels) * icaProjection(st, kk).';
    hmY = dA.applyReference(hmY);
    hmA = hmW.acfg;
    if hmA.Filter && size(hmY, 1) > 6 * hmA.FilterOrder
        hmY = dA.filterContinuous(hmY, Type=hmA.FilterType, Cutoff=hmA.FilterCutoff, Order=hmA.FilterOrder, Fs=hmW.Fs);
    end
    hmK = double(hmW.ica.before) - hmY(hmW.ica.keep, :);     % what component kk brings to each channel
    app.ArtViewHeatDropDown.Value = 'component';
    app.ArtViewHeatTracesCheckBox.Value = false;
    app.drawArtifactView();
    hmIm = hmOf();
    hmCh = app.ArtView.drawn.ch;
    check(isscalar(hmIm) && size(hmIm.CData, 1) == 4 && isequal(sort(hmCh), 1:4) ...
        && near(double(hmIm.CData.'), hmCentered(hmK(:, hmCh))) && ax.CLim(2) > 0 && ax.CLim(1) == -ax.CLim(2) ...
        && contains(string(ax.YLabel.String), "color") && isempty(findobj(ax, 'Type', 'line')) ...
        && strcmp(app.ArtViewChannelsField.Enable, 'off') && strcmp(app.ArtViewICAFollowCheckBox.Enable, 'off') ...
        && strcmp(app.ArtViewHeatTracesCheckBox.Enable, 'on') && app.ArtView.drawn.heat == "component" ...
        && contains(subOf(), "heatmap: ICA component " + kk) && contains(subOf(), "all 4 channels") ...
        && isfield(app.ArtView.win.ica, 'heat'), ...
        ['Heatmap: Selected component, Traces on top unticked: what the component picked brings to each of the 4 ' ...
         'channels (the window without ICA less the one with it alone out, centered), alone, in colors symmetric about ' ...
         'zero; Channels and Follow component off; kept with the window']);
    app.ArtViewHeatDropDown.Value = 'removed';
    app.drawArtifactView();
    hmIm = hmOf();
    hmCh = app.ArtView.drawn.ch;
    hmW = app.ArtView.win;
    check(isscalar(hmIm) && near(double(hmIm.CData.'), hmCentered(double(hmW.ica.before(:, hmCh)) - hmW.X(:, hmCh))) ...
        && app.ArtView.drawn.heat == "removed" && contains(subOf(), "heatmap: what ICA removes"), ...
        'Heatmap: What ICA removes: the window without ICA less the one with the ticked components out, centered');
    hmG = app.ArtView.gain;
    hmC = ax.CLim(2);
    app.ArtView.gain = 2 * hmG;
    app.drawArtifactView();
    check(abs(ax.CLim(2) - hmC / 2) <= 1e-9 * hmC, 'twice the voltage scale: half the microvolts at full color');
    app.ArtView.gain = hmG;
    hmReg = findobj(ax, 'Type', 'constantregion');
    check(~isempty(hmReg) && (~isprop(hmReg(1), 'Layer') || all(string({hmReg.Layer}) == "top")), ...
        'the shading over a heatmap (the manual period here) is drawn on top of it, so it shows');
    app.ArtViewHeatTracesCheckBox.Value = true;
    app.drawArtifactView();
    hmIm = hmOf();
    check(isscalar(hmIm) && size(hmIm.CData, 1) == 2 && numel(app.ArtView.drawn.ch) == 2 ...
        && ~isempty(findobj(ax, 'Type', 'line')) && strcmp(app.ArtViewChannelsField.Enable, 'on') ...
        && strcmp(app.ArtViewICAFollowCheckBox.Enable, 'on'), ...
        'Traces on top: the heatmap under the 2 lanes Channels draws, the lanes over it; Channels and Follow component on');
    if size(st.U, 1) > 1
        app.ArtViewHeatDropDown.Value = 'component';
        app.ArtViewHeatTracesCheckBox.Value = false;
        app.drawArtifactView();
        hmIm = hmOf();
        hmC0 = double(hmIm.CData);
        hmOther = 1 + (kk == 1);
        dlg.select(hmOther);
        hmIm = hmOf();
        check(isscalar(hmIm) && contains(subOf(), "heatmap: ICA component " + hmOther) ...
            && isequal(size(hmIm.CData), size(hmC0)) && ~near(double(hmIm.CData), hmC0), ...
            'another component picked in ICA components...: the heatmap shows that one');
        dlg.select(kk);
    end
    app.ArtViewHeatDropDown.Value = 'off';
    app.ArtViewHeatTracesCheckBox.Value = true;
    app.ArtViewICADropDown.Value = 'removed';
    app.ArtView.gain = 1;                                     % the lanes fit the window: nothing clipped
    app.drawArtifactView();
    hmW = app.ArtView.win;
    hmCh = app.ArtView.drawn.ch;
    hmExp = hmCentered(double(hmW.ica.before(:, hmCh)) - hmW.X(:, hmCh));
    hmLn = flipud(findobj(ax, 'Type', 'line', 'DisplayName', 'Kept'));   % the top lane first
    hmSp = app.ArtView.drawn.spacing;
    hmOk = numel(hmLn) == numel(hmCh);
    for hmJ = 1:min(numel(hmLn), numel(hmCh))
        hmL = hmLn(hmJ).YData(:) - (numel(hmCh) - hmJ) * hmSp;
        hmIn = ~isnan(hmL) & abs(hmL) < hmSp / 2.1 * (1 - 1e-9);
        hmOk = hmOk && any(hmIn) && near(hmL(hmIn), hmExp(hmIn, hmJ));
    end
    check(hmOk && isempty(hmOf()) && contains(subOf(), "what ICA component(s) 1 take out (ticked, not saved)"), ...
        'ICA: What ICA removes: the lanes draw the window without ICA less the one with the ticked components out');
    hmPP = getpixelposition(ax, true);
    app.Fig.CurrentPoint = hmPP(1:2) + hmPP(3:4) / 2;       % the pointer over the plot
    hmTook = app.onArtViewInput("key", kEvt('i', {}));
    check(hmTook && string(app.ArtViewICADropDown.Value) == "original" && contains(subOf(), "original (without ICA)"), ...
        'I over the plot: ICA to Original (no ICA)');
    app.onArtViewInput("key", kEvt('i', {}));
    check(string(app.ArtViewICADropDown.Value) == "removed" && contains(subOf(), "take out"), ...
        'I again: back to the view shown before (What ICA removes)');
    hmDD = app.ArtViewICADropDown;
    hmDD.Value = 'original';
    hmDD.ValueChangedFcn(hmDD, struct('Value', 'original', 'PreviousValue', 'overlay'));   % Original picked in the list
    app.onArtViewInput("key", kEvt('i', {}));
    check(string(hmDD.Value) == "overlay", 'after Original is picked in the list, I goes back to the view it replaced');
    app.ArtView.gain = hmG;
    app.ArtViewICADropDown.Value = 'after';   % heatmap Off and Traces on top as they were (above); Channels unchanged
    app.ICATaperField.Value = 35;   % Distance taper changed while the window is open: the window takes it
    app.onArtifactControlsChanged();
    tkOpen = dlg.Taper; sumOpen = string(dlg.Ctl.Summary.Text);
    app.ICATaperField.Value = 0;
    app.onArtifactControlsChanged();
    check(dlg.isOpen() && isstruct(tkOpen) && tkOpen.um == 35 && contains(sumOpen, "35 µm distance taper") ...
        && isempty(dlg.Taper) && ~contains(string(dlg.Ctl.Summary.Text), "taper"), ...
        'Distance taper changed while the ICA components window is open: the window takes it (setTaper), and 0 takes it away');
    pMoved = fitToScreen([40 60 1000 560]);
    dlg.Fig.Position = pMoved;   % as if moved off the plot and resized
    dlg.cancel();
    w3 = app.ArtView.win;
    check(~w3.ica.live && isempty(w3.ica.remove) && near(w3.X, double(w3.ica.before)) ...
        && strcmp(app.ArtViewICAFollowCheckBox.Enable, 'off') && contains(subOf(), "NOT ICA denoised"), ...
        'Cancel: the plot goes back to the dataset''s choice (none reviewed), Follow component off');
    app.ArtViewHeatDropDown.Value = 'component';
    app.drawArtifactView();
    check(isempty(hmOf()) && app.ArtView.drawn.heat == "off" && contains(subOf(), "pick a component"), ...
        'Heatmap: Selected component with ICA components... closed: no heatmap, the subtitle says to pick a component');
    app.ArtViewHeatDropDown.Value = 'off';
    app.drawArtifactView();
    check(isequal(AppPrefs.getpref(g, 'ICADialogPosition'), pMoved), ...
        'closing the window remembers where it was left (ICADialogPosition)');
    app.onICAComponents();
    dlg = app.ICADialog;
    pOpen = dlg.Fig.Position;
    dlg.Fig.Visible = 'off';
    check(max(abs(pOpen - pMoved)) <= 2 && string(dlg.Fig.WindowStyle) == "alwaysontop", ...
        'ICA components... opens the window where the last one was left, on top of the app');
    dlg.tick(1);
    dlg.save();
    w4 = app.ArtView.win;
    check(isequal(dA.ICARemove, 1) && ~w4.ica.live && isequal(w4.ica.remove, 1) && near(w4.X, Y) ...
        && contains(subOf(), "ICA component(s) 1 removed") && ~contains(subOf(), "not saved"), ...
        'Save: the dataset''s choice, which the plot keeps taking out once the window is closed');

    % a review saved with nothing ticked: the subtitle follows, though the signal (same model, nothing out) does not change
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    app.showArtifactView([0 0.012]);
    check(contains(subOf(), "NOT ICA denoised (components not reviewed)"), 'never reviewed: the plot says NOT ICA denoised');
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    check(contains(subOf(), "no ICA component ticked") && ~contains(subOf(), "NOT ICA denoised"), ...
        'the window open, nothing ticked: the subtitle says so, not "not reviewed" (the same signal)');
    dlg.save();
    w5 = app.ArtView.win;
    check(dA.ICARemoveSource == "manual" && isempty(dA.ICARemove) && w5.ica.reviewed && ~w5.ica.live ...
        && contains(subOf(), "no ICA component removed") && ~contains(subOf(), "NOT ICA denoised"), ...
        'a review saved with nothing ticked: the subtitle no longer says NOT ICA denoised');

    % the window deleted directly (a config loaded): the plot goes back to the saved choice, not the unsaved ticks
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    dlg.tick(1);
    check(contains(subOf(), "(ticked, not saved)"), 'a tick not saved: drawn as taken out');
    app.applyConfig(app.Config);
    w6 = app.ArtView.win;
    check(~isvalid(dlg) && ~w6.ica.live && isempty(w6.ica.remove) && near(w6.X, double(w6.ica.before)) ...
        && ~contains(subOf(), "not saved") && contains(subOf(), "NOT ICA denoised"), ...
        'a config loaded with the window open: the window deleted, the plot back on the saved choice (none reviewed)');

    % Fit again whose progress dialog is gone (the window deleted during the fit): stopped as a Cancel, nothing kept
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    st0 = dA.ICAState;
    pdGone = uiprogressdlg(app.Fig, "Title", "gone");
    delete(pdGone);
    id = '';
    try
        dlg.FitFcn(pdGone);
    catch ME
        id = ME.identifier;
    end
    check(strcmp(id, 'prepareICAInDialog:Canceled') && isequaln(dA.ICAState, st0), ...
        'a fit whose progress dialog is gone stops at its first report, as a Cancel: the model kept');
    dA.ICARemove = 2; dA.ICARemoveSource = "suggested";   % as a refit under Selection "auto" stores them
    [heldNow, heldSource] = dlg.ChoiceFcn();
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = "";
    check(isequal(heldNow, 2) && heldSource == "suggested", ...
        'the window asks for the choice the dataset holds now (ChoiceFcn: what Fit again ticks), not the one it opened with');

    % Fit ticked with the window open after an ICA setting changed: the window on the old model is closed
    dlg.tick(1);
    kOld = string(dA.ICAState.key);
    app.ICAComponentsAutoCheckBox.Value = false;
    app.ICAComponentsField.Value = 2;
    app.onArtifactControlsChanged();
    app.onICAFitTicked();
    w7 = app.ArtView.win;
    check(~isvalid(dlg) && string(dA.ICAState.key) ~= kOld && contains(string(app.StatusBar.Text), "window was closed") ...
        && ~w7.ica.live && contains(w7.ica.key, string(dA.ICAState.key)) && ~contains(subOf(), "not saved"), ...
        'Fit ticked refits the model under an open window: the window closed (nothing saved), the plot on the new model');

    % Save refuses a choice on a model the dataset no longer has (fitted again under the window)
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    dlg.tick(1);
    app.ICAComponentsAutoCheckBox.Value = true;
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    dA.prepareICA();   % another model, as a read elsewhere would fit it
    dlg.save();
    check(dlg.isOpen() && contains(string(dlg.Ctl.Message.Text), "fitted again") && dA.ICARemoveSource == "", ...
        'Save on a model the dataset no longer has: refused, said in the window, nothing saved');
    dlg.cancel();

    % components chosen by hand lock their model: an ICA setting changed, the plot reads it as it is
    dA.ICARemove = 1; dA.ICARemoveSource = "manual"; dA.ICAModelKey = string(dA.ICAState.key);
    app.saveManifests(dA);
    kAuto = string(dA.ICAState.key);
    app.ICAComponentsAutoCheckBox.Value = false;
    app.ICAComponentsField.Value = 2;
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    app.showArtifactView([0 0.012]);
    w7 = app.ArtView.win;
    check(string(dA.ICAState.key) == kAuto && isequal(dA.ICARemove, 1) && dA.ICAModelKey == kAuto ...
        && isfield(w7, 'ica') && ~isempty(w7.ica) && w7.ica.reviewed && ~contains(subOf(), "NOT ICA denoised"), ...
        'an ICA setting changed under components chosen by hand: the plot reads the locked model and the choice, no fit');

    % a choice the rules made (not by hand) does not lock its model: the plot settles a stale model itself,
    % fitted under a progress dialog shown only for a fit; the suggestion is voided (Selection by hand: not
    % suggested again)
    dA.ICARemoveSource = "suggested";
    app.saveManifests(dA);
    app.ArtView.win = [];
    lastwarn('');
    app.showArtifactView([0 0.012]);
    [~, wid] = lastwarn();
    check(~strcmp(wid, 'MATLAB:class:DestructorError'), ...
        'the plot''s fit closes the progress dialog it made, without a cleanup warning');
    w8 = app.ArtView.win;
    check(string(dA.ICAState.key) ~= kAuto && isfield(w8, 'ica') && ~isempty(w8.ica) && ~w8.ica.reviewed ...
        && contains(subOf(), "NOT ICA denoised (components not reviewed)"), ...
        'a read of the plot on a stale model, a suggested choice: fitted there (its progress shown), the choice voided, not reviewed, said');
    w8.ica.why = "the ICA fit was canceled"; w8.ica.reviewed = true; w8.ica.remove = zeros(1, 0);
    app.ArtView.win = w8;
    app.drawArtifactView();
    check(contains(subOf(), "NOT ICA denoised (the ICA fit was canceled)"), ...
        'a canceled fit: the subtitle says why the plot is not ICA denoised');

    % the strip under the plot: where the ICA components are active (drawArtifactOverview); the window's
    % Go to peak and the artifact periods it averages around (onICAComponents)
    sov = app.ArtOverviewAxes;
    rateOn = @() findall(sov, 'Tag', 'OverviewRate', 'Visible', 'on');
    rateNamed = @(nm) findall(sov, 'Tag', 'OverviewRate', 'Visible', 'on', 'DisplayName', char(nm));
    near4 = @(X, Y) numel(X) == numel(Y) && max(abs(double(X(:)) - double(Y(:)))) <= 1e-4 * max([1; abs(double(Y(:)))]);
    icaEnvFile = string(fullfile(dA.outputFolder(), dA.Name + "_envelope_components.dat"));
    app.selectTab(app.TabProject);                            % off the Artifacts tab: no envelope is built
    if ~isempty(app.ArtICAEnvelope) && isvalid(app.ArtICAEnvelope); delete(app.ArtICAEnvelope); end
    if isfile(icaEnvFile); delete(icaEnvFile); end
    app.showArtifactView([0 0.012]);
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    idPk = ''; msgPk = "";
    try
        dlg.OnGoTo(1);
    catch ME
        idPk = ME.identifier; msgPk = string(ME.message);
    end
    check(strcmp(idPk, 'EphysPipelineApp:ICAPeak:NotReady') && contains(msgPk, "try again") ...
        && ~isempty(app.ArtICAEnvelope) && app.ArtICAEnvelope.State == "missing" && isempty(rateOn()), ...
        ['Go to peak before the components'' activity over the recording is read: an error the window shows ' ...
         '(try again); off the Artifacts tab nothing is built, and the strip has no ICA lines']);
    dlg.tick(1);
    app.selectTab(app.TabArtifacts);                          % shown: the recording's envelope, then the components'
    waitUntil(@() ~isempty(rateNamed("ICA removed (at most about)")), 120);
    Ei = app.ArtICAEnvelope;
    built = ~isempty(Ei) && isvalid(Ei) && Ei.State == "ready";
    stE = dlg.State;
    Xs = double(dA.readWindowUV(0, nSamp, Reference=false));  % the recording as stored
    Yc = (Xs(:, stE.channels) - reshape(double(stE.mean), 1, [])) * (double(stE.U).' .* sqrt(mean(double(stE.A) .^ 2, 1)));
    ampB = abs(Yc - median(Yc, 1));                           % a sample a block (a short recording): its excursion
    Aa = app.ArtICAActivity;
    if ~built || isempty(Aa)                                  % not built: the checks below fail, without an error
        Aa = struct('t', [0; 1], 'amp', zeros(2, 1, 'single'));
    end
    mCol = round(diff(Aa.t(1:2)) * Fs);                       % samples (blocks) a column of the strip
    [~, ampC] = EphysTraceSource.binMinMax(ampB, mCol);       % a column's largest
    rE = sqrt(sum(ampC(:, 1) .^ 2, 2));
    hR = rateNamed("ICA removed (at most about)");
    check(built && Ei.File == icaEnvFile && isfile(icaEnvFile) && isequal(Ei.Blocks, 1) ...
        && isscalar(hR) && isscalar(rateOn()) && isequal(hR.Color, [0.7 0.1 0.1]) && near4(Aa.amp, ampC) ...
        && near4(hR.XData, Aa.t) && near4(hR.YData, 0.9 * rE / max(rE)) ...
        && contains(app.ArtOverview.Caption, "; line: ICA removed (red), full height ") && endsWith(app.ArtOverview.Caption, " uV"), ...
        ['a tick in the window, the Artifacts tab shown: the components'' activity is read over the recording ' ...
         '(<Name>_envelope_components.dat) and a dark red line shows where the ticked one is active (its largest ' ...
         'excursion per column of the strip), named in the strip''s words']);
    kk2 = min(2, size(stE.U, 1));
    dlg.select(kk2);
    hR = rateNamed("ICA removed (at most about)");
    hC = rateNamed("ICA component " + kk2);
    topRC = max([rE; ampC(:, kk2)]);
    fullUV = str2double(regexp(app.ArtOverview.Caption, 'full height ([\d.e+-]+) uV', 'tokens', 'once'));
    check(isscalar(hR) && isscalar(hC) && numel(rateOn()) == 2 && isequal(hC.Color, [0 0.55 0.5]) ...
        && near4(hR.YData, 0.9 * rE / topRC) && near4(hC.YData, 0.9 * ampC(:, kk2) / topRC) ...
        && contains(app.ArtOverview.Caption, "; lines: ICA removed (red), component " + kk2 + " (teal), full height ") ...
        && abs(fullUV - topRC / 0.9) <= 0.06 * topRC / 0.9, ...
        'a component picked in the window: its own teal line, both on one scale, the microvolts at full height in the strip''s words');
    [~, iPk] = max(ampB(:, kk2));                             % the sample (block) where it goes farthest
    errGo = "";
    try
        dlg.OnGoTo(kk2);
    catch ME
        errGo = string(ME.message);
    end
    wPk = app.ArtView.win;
    check(errGo == "" && isstruct(wPk) && ~isfield(wPk, 'error') && wPk.k == 0 && wPk.s0 <= iPk - 1 ...
        && iPk - 1 <= wPk.s0 + size(wPk.X, 1) - 1 && isscalar(rateNamed("ICA component " + kk2)), ...
        'Go to peak: the plot shows the stretch of the recording where the picked component is largest');
    iv0 = app.ArtView.intervals;
    app.ArtView.intervals = zeros(0, 2);
    P0 = dlg.ArtifactsFcn();
    ivP = [0.009 0.0095; 0.004 0.0045];                       % as a Detect / Preview leaves its detections
    app.ArtView.intervals = ivP;
    P1 = dlg.ArtifactsFcn();
    app.ArtView.intervals = iv0;
    check(isequal(size(P0), [1 2]) && max(abs(P0 - [0.001 0.002])) < 1e-12 ...
        && isequal(P1, sortrows([dA.adjustArtifacts(ivP); double(dA.ManualArtifacts)], 1)) && size(P1, 1) == 3, ...
        ['the window''s artifact periods (ArtifactsFcn): the manual one of the fixture, and after a preview its ' ...
         'detections too (bounds as moved by hand), by onset']);
    dlg.clear();
    check(isempty(rateNamed("ICA removed (at most about)")) && isscalar(rateNamed("ICA component " + kk2)) ...
        && contains(app.ArtOverview.Caption, "; line: component " + kk2 + " (teal)"), ...
        'the ticks cleared: the removed line goes, the picked component''s stays');
    kOld = "";
    if built; kOld = Ei.SourceKey; end
    dlg.cancel();
    check(built && isempty(rateOn()) && app.ArtOverview.Caption == "whole recording, as stored: click or drag to show it above" ...
        && ~isempty(app.ArtICAEnvelope) && app.ArtICAEnvelope == Ei && Ei.State == "ready", ...
        'the window closed (nothing saved, none removed or picked): no lines; the envelope of the model is kept');
    app.ICAComponentsAutoCheckBox.Value = true;               % another model: as many components as the fit finds
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    dA.prepareICA();
    app.drawArtifactView();
    waitUntil(@() ~isempty(app.ArtICAEnvelope) && isvalid(app.ArtICAEnvelope) && app.ArtICAEnvelope.State == "ready", 120);
    Ej = app.ArtICAEnvelope;
    check(built && ~isvalid(Ei) && ~isempty(Ej) && isvalid(Ej) && Ej.State == "ready" && Ej.SourceKey ~= kOld ...
        && contains(Ej.SourceKey, string(dA.ICAState.key)) && isfile(icaEnvFile), ...
        'a new model (fitted again with other settings): its envelope replaces the old one, built again');
    app.selectTab(app.TabProject);                            % no build after this block
    app.ICAComponentsAutoCheckBox.Value = false;              % the components as the section had them
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    if ~isempty(app.ArtICAEnvelope) && isvalid(app.ArtICAEnvelope); delete(app.ArtICAEnvelope); end
    if isfile(icaEnvFile); delete(icaEnvFile); end

    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    AppPrefs.rmpref(g, 'ICADialogPosition');
    app.ArtViewChannelsField.Value = 8;
    app.onSelectDatasets("none");
    if ~isempty(ticked0); app.onSelectDatasets("all"); end
    app.ICAEnableCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(strcmp(app.ICAFitTickedButton.Enable, 'off'), 'ICA off: Fit ticked off');
    delete(icaFile);

    % put back
    app.applyConfig(c0);
    app.applyArtifactConfigToProject();
    check(~app.Config.ICA.Enabled && ~dA.icaOn() && ~logical(app.ICAMethodDropDown.Parent.Visible), ...
        'off again: the config, the datasets and the panel');
    app.selectTab(app.TabProject);
end

if S.sec("3a0e2", "Spikes preview with ICA on; the ICA components window closed by Save or Cancel; Detect / Preview and Fit ticked by the Denoise order")
    % The Spikes preview works out the ICA model before its read, as Detect / Preview does: a fit under its
    % own progress dialog, never unseen inside the read, and what a run would stop on asked again after it
    % (a choice the new fit voided). closeICADialog says a window was closed only when one was open: Save
    % and Cancel close the window but leave its object in app.ICADialog.
    scanned();
    app.selectDataset(1, Reset=true);
    % a mistyped Spikes number: Preview says why on its label, Neighbors in an alert (neither does nothing)
    was = app.SpkThresholdField.Value;
    probeWas = dA.ProbeFile;
    nbProbe = fullfile(root, 'neighbors4.json');
    writeJsonFile(nbProbe, struct('chanMap', (0:3).', 'xc', [0; 25; 0; 25], 'yc', [0; 0; 25; 25], 'kcoords', zeros(4, 1)));
    dA.ProbeFile = nbProbe;
    app.SpkThresholdField.Value = 'five';
    app.SpkPreviewLabel.Text = "";
    app.onSpikesPreview();
    check(contains(string(app.SpkPreviewLabel.Text), "Preview failed") && contains(string(app.SpkPreviewLabel.Text), "five") ...
        && strcmp(app.SpkPreviewButton.Enable, 'on'), 'Spikes preview with a mistyped Threshold: the label says why');
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onSpikesNeighbors();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(numel(A) == 1 && A(1).Title == "Spike neighbors" && contains(A(1).Message, "five"), ...
        'Spike neighbors with a mistyped Threshold: an alert says why');
    app.SpkThresholdField.Value = was;
    dA.ProbeFile = probeWas;
    app.selectTab(app.TabArtifacts);
    c0 = app.Config;
    ticked0 = app.tickedDatasetIndices();
    app.onSelectDatasets("all");                              % Fit ticked fits dA (below)
    icaFile = fullfile(dA.outputFolder(), dA.Name + "_ica.mat");
    if isfile(icaFile); delete(icaFile); end
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    app.ICAEnableCheckBox.Value = true;
    app.ICAMethodDropDown.Value = 'rica';
    app.ICAHighpassField.Value = 0;                           % the fixture's recording is 17 ms long: no high-pass of the fit sample
    app.ICAComponentsAutoCheckBox.Value = true;
    app.ICASelectionDropDown.Value = 'auto';
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    app.selectTab(app.TabProject);                            % off the Artifacts tab: no envelope of the components is built
    pre = dA.icaProblems();

    % no model kept for these settings: fitted before the read, under the dialog made for the fit, then previewed
    app.SpkPreviewLabel.Text = "";
    lastwarn('');
    app.onSpikesPreview();
    [~, wid] = lastwarn();
    stP = dA.ICAState;
    check(isempty(pre) && isfile(icaFile) && isstruct(stP) && dA.ICARemoveSource == "suggested" ...
        && dA.ICAModelKey == string(stP.key) && startsWith(string(app.SpkPreviewLabel.Text), dA.Name + ":") ...
        && ~strcmp(wid, 'MATLAB:class:DestructorError') && strcmp(app.SpkPreviewButton.Enable, 'on'), ...
        ['Spikes preview, ICA on and no model kept: the model fitted first (its progress dialog closed without a ' ...
         'cleanup warning) and kept, the rules'' choice settled, then the block previewed']);
    check(contains(string(app.SpkPreviewLabel.Text), "Artifact periods are not applied in this preview"), ...
        'Spikes preview: the label says the artifact periods the step applies are not applied here');

    % Selection by hand, components chosen on that model, the ICA components window open on it with a tick not
    % saved; then a fit setting changed. The choice made by hand locks its model: the preview reads it with
    % the choice (no fit), and the window on it stays open.
    app.ICASelectionDropDown.Value = 'manual';
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    kOld = string(dA.ICAState.key);
    dA.ICARemove = 1; dA.ICARemoveSource = "manual"; dA.ICAModelKey = kOld;
    app.saveManifests(dA);
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    dlg.tick(2);
    app.ICAComponentsAutoCheckBox.Value = false;
    app.ICAComponentsField.Value = 2;                         % settings that would fit another model
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    pre = dA.icaProblems();
    app.SpkPreviewTable.Data = cell(0, 6);
    capWas = AppDialog.capture(true);                         % any alert read here, not shown
    AppDialog.captured(Clear=true);
    app.onSpikesPreview();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    sV = string(app.StatusBar.Text);
    check(isempty(pre) && string(dA.ICAState.key) == kOld && isequal(dA.ICARemove, 1) && dA.ICARemoveSource == "manual" ...
        && isempty(A) && startsWith(string(app.SpkPreviewLabel.Text), dA.Name + ":") ...
        && isvalid(dlg) && dlg.isOpen() && ~contains(sV, "was closed"), ...
        ['Spikes preview after an ICA setting changed under a choice made by hand: the model is locked, so the ' ...
         'preview reads it with the choice (no fit, no alert) and the window on it stays open']);

    % a choice the rules made (Selection "auto") does not lock its model: the preview's fit replaces it, and
    % the window open on the old model is closed (said)
    app.ICASelectionDropDown.Value = 'auto';
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    dA.ICARemove = 1; dA.ICARemoveSource = "suggested"; dA.ICAModelKey = kOld;
    app.saveManifests(dA);
    capWas = AppDialog.capture(true);
    app.onSpikesPreview();
    AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    sV = string(app.StatusBar.Text);
    check(string(dA.ICAState.key) ~= kOld && dA.ICARemoveSource == "suggested" && ~isvalid(dlg) ...
        && contains(sV, "window on the old model was closed"), ...
        'a suggested choice: the preview fits another model, and the ICA components window open on the old one is closed, said');

    % the window closed by Save: its object stays in app.ICADialog. The choice saved by hand locks the model
    % (a setting changed fits nothing, the object kept); a fit of another model after a suggested choice says
    % nothing of a window closed (none was open), and the old model's object is deleted all the same
    app.onICAComponents();                                    % on the new model
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    dlg.tick(1);
    dlg.save();
    kSaved = string(dA.ICAState.key);
    kept = isvalid(dlg) && ~dlg.isOpen() && ~isempty(app.ICADialog) && app.ICADialog == dlg && isequal(dA.ICARemove, 1) ...
        && dA.ICARemoveSource == "manual";
    app.ICAComponentsAutoCheckBox.Value = true;               % settings that would fit another model again
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    capWas = AppDialog.capture(true);
    app.onSpikesPreview();
    AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(kept && string(dA.ICAState.key) == kSaved && isequal(dA.ICARemove, 1) && isvalid(dlg), ...
        'the window closed by Save: the choice saved by hand locks its model; the preview fits nothing, the object kept');
    dA.ICARemoveSource = "suggested";                         % as the rules would have chosen it
    capWas = AppDialog.capture(true);
    app.onSpikesPreview();
    AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    sV = string(app.StatusBar.Text);
    check(string(dA.ICAState.key) ~= kSaved && ~isvalid(dlg) && ~contains(sV, "was closed"), ...
        ['a suggested choice after the window was closed by Save: the preview fits another model, the status ' ...
         'line says no window was closed; the window''s object deleted (closeICADialog)']);

    % the window closed by Cancel, then Fit ticked fits another model: not said to close a window either
    app.onICAComponents();
    dlg = app.ICADialog;
    dlg.Fig.Visible = 'off';
    dlg.cancel();
    kept = isvalid(dlg) && ~dlg.isOpen();
    app.ICAComponentsAutoCheckBox.Value = false;              % 2 components: the model kept is the automatic one
    app.ICAComponentsField.Value = 2;
    app.onArtifactControlsChanged();
    app.onICAFitTicked();                                     % the ICA section goes onto the datasets first
    sF = string(app.StatusBar.Text);
    check(kept && ~isvalid(dlg) && contains(sF, "1 fitted") && ~contains(sF, "window was closed"), ...
        'the window closed by Cancel, then Fit ticked fits another model: no window said to be closed; the object deleted');

    % Detect / Preview with the components not chosen (By hand). Detection placed after ICA (the default)
    % reads through ICA: it stops and says so. Placed before ICA it reads without ICA: it previews, and
    % nothing of ICA is fitted or asked (the components are chosen after, on a fit without the periods).
    if ~isempty(app.ICADialog) && isvalid(app.ICADialog); delete(app.ICADialog); end
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    if isfile(icaFile); delete(icaFile); end
    artFile = fullfile(dA.outputFolder(), dA.Name + "_artifacts.json");
    if isfile(artFile); delete(artFile); end                 % no kept detection: Detect / Preview reads
    app.ICASelectionDropDown.Value = 'manual';
    app.ArtEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    app.applyArtifactConfigToProject();
    app.ArtView.previewed = false;
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onDetectArtifacts();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(any(dA.denoiseSteps(Until="Detection") == "ICA") && isscalar(A) && A.Title == "Detect artifacts" ...
        && contains(A.Message, "not chosen") && ~app.ArtView.previewed ...
        && contains(string(app.StatusBar.Text), "need a look first"), ...
        'Detect / Preview, Detection after ICA and the components not chosen (By hand): an alert says so, nothing previewed');
    od = app.ArtDenoiseOrderDropDown;
    keys = string(od.ItemsData);
    od.Value = char(keys(find(startsWith(keys, "Detection"), 1)));
    od.ValueChangedFcn(od, []);
    st0 = dA.ICAState;                                        % as the new order left it: no fit replaces it
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onDetectArtifacts();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(~any(dA.denoiseSteps(Until="Detection") == "ICA") && EphysDataset.detectsBefore(dA.ArtifactConfig, "ICA") ...
        && isempty(A) && app.ArtView.previewed, ...
        'Detect / Preview, Detection before ICA: previewed though the components are not chosen, no alert');
    check(startsWith(string(app.StatusBar.Text), "Analyzed " + dA.Name) ...
        && contains(string(app.StatusHint.Text), "Detection comes before ICA"), ...
        '... the status line says what was found, and that the ICA fit leaves the periods out');
    check(~isfile(icaFile) && isequaln(dA.ICAState, st0) && ~isempty(dA.icaProblems()), ...
        '... no ICA model fitted, and the components still not chosen');
    % What Detect / Preview found is kept (the app's store, under the pipeline's key), and Fit ticked takes
    % each ticked dataset through the steps in the Denoise order: that detection first, then the fit without
    % its periods. A period put in the store in its place shows the fit took the store's, not a new detection
    % (which would also have replaced it there).
    keyA = EphysPipeline.detectionKey(app.Config, dA);
    M = app.ArtDetections;
    check(isa(M, 'containers.Map') && isKey(M, keyA), ...
        'Detect / Preview, Detection before ICA: what it found is kept in the app''s store, under the pipeline''s key');
    if isa(M, 'containers.Map') && isKey(M, keyA)
        sentinel = [0.002 0.004];                            % in the first fit segment (it starts at 0)
        M(keyA) = sentinel;
        app.onICAFitTicked();
        stT = dA.ICAState;
        ex = zeros(0, 2);
        if isstruct(stT); ex = stT.fit.excludedIntervals; end
        check(isstruct(stT) && stT.fit.detected && any(ex(:, 1) <= 0.002 & ex(:, 2) >= 0.004) ...
            && isequal(M(keyA), sentinel) && contains(string(app.StatusBar.Text), "1 fit(s) left out the artifact periods"), ...
            ['Fit ticked, Detection before ICA: the fit takes the detection kept (none made again) and leaves its ' ...
            'periods out; the status line says so']);
    end
    app.ArtView.previewed = false;

    % Rerun current reads the recording again: what the store held is replaced, the new detection shown
    M = app.ArtDetections;
    M(keyA) = [0.002 0.004];
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onRerunDenoising("current");
    AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(~isequal(M(keyA), [0.002 0.004]) && app.ArtView.previewed ...
        && isequal(app.ArtView.intervals, M(keyA)) ...
        && startsWith(string(app.StatusBar.Text), "Rerun denoising: 1 of 1"), ...
        'Rerun current: detected again though a detection was kept, and shown on the tab');
    app.ArtView.previewed = false;

    % put back
    if ~isempty(app.ICADialog) && isvalid(app.ICADialog); delete(app.ICADialog); end
    dA.ICARemove = double.empty(1, 0); dA.ICARemoveSource = ""; dA.ICAModelKey = "";
    app.saveManifests(dA);
    if AppPrefs.ispref(app.PrefGroup, 'ICADialogPosition'); AppPrefs.rmpref(app.PrefGroup, 'ICADialogPosition'); end
    app.onSelectDatasets("none");
    if ~isempty(ticked0); app.onSelectDatasets("all"); end
    if isfile(icaFile); delete(icaFile); end
    app.SpkPreviewTable.Data = cell(0, 6);
    app.SpkPreviewLabel.Text = "";
    app.applyConfig(c0);
    app.applyArtifactConfigToProject();
    check(~app.Config.ICA.Enabled && ~dA.icaOn(), 'off again: the config and the datasets');
end

if S.sec("3a0e3", "Artifacts tab: the Line noise tab and the Denoise order")
    scanned();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabArtifacts);
    c0 = app.Config;
    tabTags = @() string(arrayfun(@(t) string(t.Tag), reshape(app.ArtSettingsTabs.Children, 1, [])));
    lnTab = app.LineNoiseEnableCheckBox.Parent.Parent;
    od = app.ArtDenoiseOrderDropDown;
    check(od.Parent.Parent == app.ArtSettingsTabs.Parent && od.Parent.Layout.Row == 2 && app.ArtSettingsTabs.Layout.Row == 3 ...
        && isequal(string(od.UserData), ["LineNoise" "ICA" "Reference" "Detection"]) ...
        && isequal(c0.Denoise.Order, ["LineNoise" "ICA" "Reference" "Detection"]), ...
        'the Denoise order: under the Dataset box, above the settings tabs; the default order (line noise, ICA, reference, detection) kept whole');
    check(isequal(tabTags(), ["badchannels" "linenoise" "ica" "reference" "detection"]) && lnTab.Parent == app.ArtSettingsTabs ...
        && string(lnTab.Title) == "Line noise", ...
        'the Line noise tab: between Bad channels and ICA, the tabs in the order a read applies them');
    check(~c0.LineNoise.Enabled && ~app.LineNoiseEnableCheckBox.Value && strcmp(app.LineNoiseHzField.Enable, 'off') ...
        && ~logical(app.LineNoiseHzField.Parent.Visible) && contains(app.LineNoiseStatusLabel.Text, "Off") ...
        && app.LineNoiseHzField.Value == 60 && string(app.LineNoiseHarmonicsField.Value) == "1-3" ...
        && ~dA.ArtifactConfig.LineNoise.Enabled, ...
        'line noise off by default: the settings out of view and off, the line says so; 60 Hz, harmonics 1-3');

    % the list offers the orders of the steps that are on, and only those
    arrow = " " + char(8594) + " ";
    app.LineNoiseEnableCheckBox.Value = false;
    app.ICAEnableCheckBox.Value = false;
    app.ArtRefDropDown.Value = 'none';
    app.ArtRefLocalCheckBox.Value = false;
    app.ArtEnableCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(isscalar(od.Items) && string(od.Items{1}) == "No denoising step is on" && strcmp(od.Enable, 'off') ...
        && isequal(app.Config.Denoise.Order, ["LineNoise" "ICA" "Reference" "Detection"]), ...
        'no step on: the list says so and is off; Denoise.Order is kept whole');
    app.ArtRefDropDown.Value = 'car';
    app.onArtifactControlsChanged();
    check(isscalar(od.Items) && string(od.Items{1}) == "Reference (the only step on)" && strcmp(od.Enable, 'off'), ...
        'one step on (the common reference): the list names it and is off, nothing to order');
    app.LineNoiseEnableCheckBox.Value = true;
    app.LineNoiseHzField.Value = 50;
    app.onArtifactControlsChanged();
    check(isequal(string(od.Items), ["Line noise" + arrow + "Reference", "Reference" + arrow + "Line noise"]) ...
        && string(od.Value) == "LineNoise>Reference" && strcmp(od.Enable, 'on') && ~any(contains(string(od.Items), "ICA")), ...
        'the line noise on with the reference: their two orders, without ICA (off); the default first');

    % another order of those on: they swap their places, ICA (off) keeps its own; the tabs, config and datasets follow
    od.Value = 'Reference>LineNoise';
    od.ValueChangedFcn(od, []);
    check(isequal(tabTags(), ["badchannels" "reference" "ica" "linenoise" "detection"]) ...
        && isequal(app.Config.Denoise.Order, ["Reference" "ICA" "LineNoise" "Detection"]) ...
        && isequal(string(dA.ArtifactConfig.DenoiseOrder), ["Reference" "ICA" "LineNoise" "Detection"]), ...
        'Reference before the line noise: Denoise.Order Reference>ICA>LineNoise>Detection (ICA and Detection keep their places); the tabs and the datasets follow');
    app.ICAEnableCheckBox.Value = true;   % the list alone (no read with ICA): ICA takes its place again
    app.refreshReferencePanel();
    check(numel(od.Items) == 6 && string(od.Value) == "Reference>ICA>LineNoise" ...
        && string(od.Items{1}) == "Line noise" + arrow + "ICA" + arrow + "Reference", ...
        'ICA on too: the six orders, the default first, and ICA where it was (Reference, ICA, line noise)');
    app.ICAEnableCheckBox.Value = false;
    app.refreshReferencePanel();
    check(numel(od.Items) == 2 && string(od.Value) == "Reference>LineNoise", 'ICA off again: the two orders');

    % the automatic detection on: it is a step of the list too, and moves with its tab
    app.ArtEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    check(numel(od.Items) == 6 && string(od.Value) == "Reference>LineNoise>Detection" ...
        && string(od.Items{1}) == "Line noise" + arrow + "Reference" + arrow + "Detection", ...
        'Enable automatic detection ticked: Detection joins the list, last (where it reads by default), the default first');
    od.Value = 'Detection>Reference>LineNoise';
    od.ValueChangedFcn(od, []);
    check(isequal(tabTags(), ["badchannels" "detection" "ica" "reference" "linenoise"]) ...
        && isequal(app.Config.Denoise.Order, ["Detection" "ICA" "Reference" "LineNoise"]) ...
        && isequal(string(dA.ArtifactConfig.DenoiseOrder), ["Detection" "ICA" "Reference" "LineNoise"]) ...
        && isempty(dA.denoiseSteps(Until="Detection")), ...
        'Detection first: its tab moves first, the config and the datasets take it, and the detection reads the recording as stored');
    app.ArtEnableCheckBox.Value = false;
    app.onArtifactControlsChanged();
    check(numel(od.Items) == 2 && string(od.Value) == "Reference>LineNoise" ...
        && isequal(app.Config.Denoise.Order, ["Detection" "ICA" "Reference" "LineNoise"]), ...
        'detection off again: the two orders; Detection keeps its place in Denoise.Order');

    % on: the settings live; Max deviation off when fixed, Smoothing only per window, Min SNR only with the hard gate
    check(app.Config.LineNoise.Enabled && app.Config.LineNoise.Hz == 50 && dA.ArtifactConfig.LineNoise.Enabled ...
        && dA.ArtifactConfig.LineNoise.Hz == 50 && logical(app.LineNoiseHzField.Parent.Visible) ...
        && strcmp(app.LineNoiseHzField.Enable, 'on') && strcmp(app.LineNoiseSmoothField.Enable, 'on') ...
        && strcmp(app.LineNoiseMaxDevField.Enable, 'on') && strcmp(app.LineNoiseMinSNRField.Enable, 'off') ...
        && contains(app.LineNoiseStatusLabel.Text, "50, 100, 150 Hz") && isequal(app.LineNoiseStatusLabel.FontColor, [0.4 0.4 0.4]), ...
        'Remove line noise ticked: LineNoise.Enabled and Hz on the config and the datasets; the settings live; the line says what is removed');
    app.LineNoiseTrackingDropDown.Value = 'fixed';
    app.LineNoiseGateDropDown.Value = 'hard';
    app.onArtifactControlsChanged();
    check(app.Config.LineNoise.Tracking == "fixed" && app.Config.LineNoise.Gate == "hard" ...
        && strcmp(app.LineNoiseSmoothField.Enable, 'off') && strcmp(app.LineNoiseMaxDevField.Enable, 'off') ...
        && strcmp(app.LineNoiseMinSNRField.Enable, 'on'), ...
        'Frequency fixed: Max deviation and Smoothing off; Removed only above Min SNR: Min SNR live');
    app.LineNoiseTrackingDropDown.Value = 'window';
    app.LineNoiseGateDropDown.Value = 'soft';
    sw = app.LineNoiseSmoothField;
    sw.Value = 4;
    sw.ValueChangedFcn(sw, []);
    check(sw.Value == 5 && app.Config.LineNoise.SmoothWindows == 5, 'Smoothing: an even number is raised to the next odd one');

    % Harmonics: a list, shown in its short form; what does not parse goes back
    h = app.LineNoiseHarmonicsField;
    h.Value = '5, 1-2';
    h.ValueChangedFcn(h, struct('PreviousValue', '1-3', 'Value', '5, 1-2'));
    check(string(h.Value) == "1-2,5" && isequal(app.Config.LineNoise.Harmonics, [1 2 5]), ...
        'Harmonics "5, 1-2": LineNoise.Harmonics [1 2 5], shown as 1-2,5');
    h.Value = 'x';
    h.ValueChangedFcn(h, struct('PreviousValue', '1-2,5', 'Value', 'x'));
    check(string(h.Value) == "1-2,5" && isequal(app.Config.LineNoise.Harmonics, [1 2 5]) ...
        && contains(app.StatusBar.Text, "Harmonics"), ...
        'Harmonics that do not parse: the field goes back, the config keeps its list, the status line says why');
    h.Value = '1-300';   % 15 kHz: not below half the fixture's 30 kHz
    h.ValueChangedFcn(h, struct('PreviousValue', '1-2,5', 'Value', '1-300'));
    check(isfinite(dA.Fs) && isequal(app.LineNoiseStatusLabel.FontColor, [0.75 0.1 0.1]) ...
        && contains(app.LineNoiseStatusLabel.Text, "a run would stop") && string(lnTab.Title) == "Line noise x", ...
        'a harmonic the dataset''s rate cannot take: the line says a run would stop, in red, and signs the tab');
    h.Value = '1-3';
    h.ValueChangedFcn(h, struct('PreviousValue', '1-300', 'Value', '1-3'));
    check(string(lnTab.Title) == "Line noise" && ~isequal(app.LineNoiseStatusLabel.FontColor, [0.75 0.1 0.1]), ...
        'harmonics it can take: the sign goes');

    % a config's sections round-trip the controls
    c2 = c0;
    c2.LineNoise.Enabled = true; c2.LineNoise.Hz = 50; c2.LineNoise.Harmonics = [1 3]; c2.LineNoise.WindowSec = 4;
    c2.LineNoise.MaxDeviationHz = 0.1; c2.LineNoise.Tracking = "global"; c2.LineNoise.SmoothWindows = 7;
    c2.LineNoise.PerChannel = true; c2.LineNoise.Gate = "none"; c2.LineNoise.MinSNR = 9;
    c2.Denoise.Order = ["ICA" "Reference" "Detection" "LineNoise"];
    app.applyConfig(c2);
    g2 = app.gatherConfig();
    on2 = c2.Denoise.Order(ismember(c2.Denoise.Order, EphysDataset.DefaultDenoiseOrder( ...
        [true, c2.ICA.Enabled, c2.Reference.Mode ~= "none" || c2.Reference.Local, logical(c2.Artifacts.Enabled)])));   % the steps on, in its order
    check(isequaln(g2.LineNoise, c2.LineNoise) && isequal(g2.Denoise.Order, c2.Denoise.Order) && isempty(app.ApplyRejected) ...
        && string(h.Value) == "1,3" && isequal(tabTags(), ["badchannels" "ica" "reference" "detection" "linenoise"]) ...
        && numel(od.Items) == max(1, factorial(numel(on2)) * (numel(on2) > 1)) ...
        && (numel(on2) < 2 || string(od.Value) == strjoin(on2, ">")), ...
        'a config''s LineNoise and Denoise sections round-trip the controls (applyConfig / gatherConfig); the list offers the steps it has on; the tabs follow the order');
    c3 = c0; c3.Denoise.Order = ["ICA" "ICA" "Reference"];
    app.applyConfig(c3);
    check(any(contains(app.ApplyRejected, "Denoise.Order")) && isequal(string(od.UserData), ["ICA" "Reference" "Detection" "LineNoise"]), ...
        'an Order that is not an order of the steps: the list keeps its order and says so');
    c4 = c0; c4.Denoise.Order = ["Reference" "LineNoise" "ICA"];   % as saved before Detection could move
    app.applyConfig(c4);
    check(isempty(app.ApplyRejected) && isequal(string(od.UserData), ["Reference" "LineNoise" "ICA" "Detection"]), ...
        'an Order of the three denoising steps alone: Detection last');

    app.applyConfig(c0);
    app.applyArtifactConfigToProject();
    check(~app.Config.LineNoise.Enabled && ~dA.ArtifactConfig.LineNoise.Enabled ...
        && isequal(string(od.UserData), ["LineNoise" "ICA" "Reference" "Detection"]) ...
        && ~any(contains(string(od.Items), "Line noise")) ...
        && isequal(tabTags(), ["badchannels" "linenoise" "ica" "reference" "detection"]), ...
        'off again, the default order: the config, the datasets and the tabs');
    app.selectTab(app.TabProject);
end

if S.sec("3a0f", "Artifacts tab: the strip of the whole recording under the plot")
    sov = app.ArtOverviewAxes;
    shadeOf = @(c) findall(sov, 'Tag', 'OverviewShade', 'FaceColor', c);
    vbox = findall(sov, 'Tag', 'OverviewView');
    sig = findall(sov, 'Tag', 'OverviewSignal');
    dur = nSamp / Fs;
    envFile = fullfile(dA.outputFolder(), dA.Name + "_envelope_recording.dat");
    app.selectTab(app.TabProject);
    app.selectDataset(1, Reset=true);
    if ~isempty(app.ArtEnvelope); delete(app.ArtEnvelope); end   % as if never built (an earlier section may have)
    if isfile(envFile); delete(envFile); end
    app.drawArtifactView();
    shM = shadeOf(colManual);
    check(isscalar(vbox) && isscalar(sig) && abs(sov.XLim(2) - dur) < 1e-12 && isscalar(shM) && size(shM.XData, 2) == 1 ...
        && strcmp(vbox.Visible, 'off') && strcmp(sig.Visible, 'off') && app.ArtEnvelope.State == "missing" ...
        && ~isfile(envFile) && isempty(sov.Interactions), ...
        'off the tab the strip spans the recording with its manual period purple and no box (nothing drawn above); its envelope waits');
    app.selectTab(app.TabArtifacts);
    waitUntil(@() app.ArtEnvelope.State ~= "building" && strcmp(sig.Visible, 'on'), 60);
    check(app.ArtEnvelope.State == "ready" && isfile(envFile) && strcmp(sig.Visible, 'on') && numel(sig.XData) > 10 ...
        && all(sig.YData >= 0.02 & sig.YData <= 0.98) && max(sig.XData) < dur ...
        && app.ArtOverview.Caption == "whole recording, as stored: click or drag to show it above", ...
        'on the tab, the recording''s envelope is built in the background and the strip draws its signal');
    detected();
    drawnow;
    ivA = dA.adjustArtifacts(app.ArtView.intervals);
    shA = shadeOf(colAuto);
    w = app.ArtView.win;
    mid = @() mean(vbox.XData);
    check(isscalar(shA) && size(shA.XData, 2) == nArt && strcmp(vbox.Visible, 'on') ...
        && abs(mid() - (w.s0 + (size(w.X, 1) - 1) / 2) / Fs) < 1e-9, ...
        'after a preview the detected artifacts are orange on the strip, and a box marks the window drawn');

    % Clicks as MATLAB delivers them (stripClick).
    pp = getpixelposition(sov, true);
    app.Fig.CurrentPoint = pp(1:2) + pp(3:4) / 2;
    app.Fig.SelectionType = 'normal';
    stripClick(mean(ivA(nArt, :)));
    check(app.ArtViewSpinner.Value == nArt && app.ArtView.win.k == nArt && startsWith(ax.Title.String, "Artifact " + nArt + " of") ...
        && abs(mid() - (app.ArtView.win.s0 + (size(app.ArtView.win.X, 1) - 1) / 2) / Fs) < 1e-9, ...
        'a click on an orange period shows that artifact, and the box follows');
    tol = 3 * dur / sov.InnerPosition(3);                    % three pixels
    tt = linspace(0.0015, dur - 0.0015, 400);                % room for a 2 ms stretch around it
    gapTo = min(max(ivA(:, 1) - tt, tt - ivA(:, 2)), [], 1); % to the nearest artifact (<= 0 inside one)
    [gapMax, iBest] = max(gapTo);
    tGap = tt(iBest);
    app.showArtifactView([0.002 0.004]);                     % a stretch 2 ms wide
    stripClick(tGap);
    free = app.ArtView.free;
    check(gapMax > tol && app.ArtView.win.k == 0 && abs(mean(free) - tGap) <= 1 / Fs && abs(diff(free) - 0.002) <= 2 / Fs ...
        && startsWith(ax.Title.String, "Recording from"), ...
        'a click away from every artifact shows the recording around that time, as wide as the stretch shown');
    app.Fig.SelectionType = 'alt';                           % a right-click (or Ctrl+click)
    stripClick(mean(ivA(1, :)));
    app.Fig.SelectionType = 'normal';
    check(isequal(app.ArtView.free, free) && app.ArtView.win.k == 0, 'a right-click on the strip goes nowhere');

    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    shA = shadeOf(colAuto);
    check(strcmp(vbox.Visible, 'off') && isscalar(shA) && all(isnan(shA.XData(:))), ...
        'a dataset change clears the preview from the strip, and its box');
    app.selectTab(app.TabProject);
end

if S.sec("3a0f2", "Artifacts tab: the plot pans through the recording, scrolls its lanes and follows a drag")
    % As on the Visualize plot: a pan past the window drawn reads on (the
    % artifact still chosen, the lanes and the voltage kept), Shift scrolls
    % the lanes, a drag moves the content or, on the strip, the view.
    scanned();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabArtifacts);
    detected();
    app.ArtViewChannelsField.Value = 2;
    app.ArtViewContextField.Value = 0.5;                     % ms: a window well inside the recording
    app.ArtView.gain = 1;                                    % an earlier section may have scaled it
    app.ArtViewSpinner.Value = 1;
    app.showArtifactView("artifact");
    drawnow;
    vbox = findobj(app.ArtOverviewAxes, 'Tag', 'OverviewView');
    endT = (nSamp - 1) / Fs;
    pp = getpixelposition(ax, true);
    box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
    centre = box(1:2) + box(3:4) / 2;
    app.Fig.CurrentPoint = centre;
    app.Fig.SelectionType = 'normal';
    home1 = ax.XLim; wid = diff(home1); y0 = ax.YLim; ch0 = app.ArtView.drawn.ch;
    fwd = home1(2) + wid / 2 < endT;                         % the way with room
    keyTo = {'leftarrow', 'rightarrow'};
    way = 2 * fwd - 1;
    app.Fig.WindowKeyPressFcn(app.Fig, kEvt(keyTo{1 + fwd}, {}));
    check(max(abs(ax.XLim - (home1 + way * wid / 4))) <= 1 / Fs && app.ArtView.panned && app.ArtView.win.k == 1 ...
        && isequal(app.ArtView.drawn.ch, ch0) && max(abs(ax.YLim - y0)) < 1e-9 * diff(y0) ...
        && abs(vbox.XData(1) + vbox.XData(2) - sum(ax.XLim)) < 1e-9, ...
        'an arrow past the window reads the recording there: a quarter view on, the artifact chosen, lanes and voltage kept, the strip''s box along');
    for i = 1:200; app.onArtViewInput("key", kEvt('rightarrow', {'control'})); end
    atEnd = ax.XLim;
    for i = 1:200; app.onArtViewInput("key", kEvt('leftarrow', {'control'})); end
    check(abs(atEnd(2) - endT) <= 1 / Fs && abs(diff(atEnd) - wid) <= 2 / Fs && abs(ax.XLim(1)) <= 1 / Fs ...
        && isequal(app.ArtView.drawn.ch, ch0) && ~isfield(app.ArtView.win, 'error'), ...
        'the pans go through to the recording''s end and start, and stop there');
    app.onArtViewInput("key", kEvt('r', {}));
    check(max(abs(ax.XLim - home1)) < 1e-9 && ~app.ArtView.panned && isempty(app.ArtView.wide), ...
        'R goes back to the artifact on its Context');

    % A drag: the content follows the pointer, past the window too; a press alone moves nothing.
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    still = max(abs(ax.XLim - home1)) < 1e-12 && isempty(app.Fig.WindowButtonMotionFcn);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = centre - [way * box(3) / 4, 0];
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(still && max(abs(ax.XLim - (home1 + way * wid / 4))) <= 1.5 / Fs && isempty(app.ArtView.pan) ...
        && isempty(app.Fig.WindowButtonMotionFcn) && isequal(app.ArtView.drawn.ch, ch0), ...
        'a drag pans the plot with the pointer, reading on past the window; a click moves nothing');
    app.onArtViewInput("key", kEvt('r', {}));
    app.Fig.CurrentPoint = centre;

    % A release that came in while a motion waited (a plot slow to draw): the
    % motion ends the drag there, and nothing moves the plot afterwards.
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = centre - [way * box(3) / 8, 0];
    motion = app.Fig.WindowButtonMotionFcn;
    letGo = timer('StartDelay', 0, 'TimerFcn', @(~, ~) app.Fig.WindowButtonUpFcn(app.Fig, []));
    start(letGo);
    tWait = tic; while toc(tWait) < 0.2; end                 % queued, not run: nothing here lets it in
    motion(app.Fig, []);
    ended = isempty(app.ArtView.pan) && isempty(app.Fig.WindowButtonMotionFcn);
    delete(letGo);
    at = ax.XLim;
    app.Fig.CurrentPoint = centre;
    motion(app.Fig, []);                                     % one more that was waiting
    check(ended && max(abs(at - (home1 + way * wid / 8))) <= 1.5 / Fs && isequal(ax.XLim, at), ...
        'a release waiting behind a motion ends the drag where the pointer is, and the plot moves no more');
    app.onArtViewInput("key", kEvt('r', {}));

    % The lanes: from the two largest to neighbors in lane order.
    ally = app.ArtView.drawn.all;
    app.onArtViewInput("key", kEvt('uparrow', {'shift'}));
    for i = 1:5; app.onArtViewInput("key", kEvt('uparrow', {'shift'})); end
    top = app.ArtView.drawn.ch;
    app.ArtView.mods = "shift";
    app.onArtViewInput("scroll", struct('VerticalScrollCount', 1));
    app.ArtView.mods = strings(1, 0);
    check(numel(ally) == numAmp && isequal(top, ally(1:2)) && isequal(app.ArtView.drawn.ch, ally(2:3)) ...
        && app.ArtView.gain == 1 && max(abs(ax.YLim - y0)) < 1e-9 * diff(y0) ...
        && contains(join(string(ax.Subtitle.String)), "lanes 2 to 3 of 4 channels"), ...
        'Shift+up and Shift+wheel scroll the lanes, in lane order, the voltage kept');
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    app.Fig.CurrentPoint = centre + [0, box(4) * 0.45];
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(isequal(app.ArtView.drawn.ch, ally(3:4)), 'once scrolled, a drag moves the lanes too');
    app.onArtViewInput("reset", []);
    check(app.ArtView.lane == 0 && isequal(app.ArtView.drawn.ch, ch0), 'Reset view shows the largest channels again');

    % The strip: a press shows the time, a drag moves the view along.
    sv = app.ArtOverviewAxes;
    pp = getpixelposition(sv, true);
    sbox = [pp(1:2) + sv.InnerPosition(1:2) - sv.OuterPosition(1:2), sv.InnerPosition(3:4)];
    onStrip = @(t) [sbox(1) + t / diff(sv.XLim) * sbox(3), sbox(2) + sbox(4) / 2];
    app.showArtifactView([0.002 0.004]);
    app.Fig.CurrentPoint = onStrip(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    sv.ButtonDownFcn(sv, struct('IntersectionPoint', [0.005 0.5 0]));
    wid = diff(ax.XLim);
    app.Fig.CurrentPoint = onStrip(0.012);
    app.Fig.WindowButtonMotionFcn(app.Fig, []);
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(abs(mean(ax.XLim) - 0.012) <= 1.5 / Fs && abs(diff(ax.XLim) - wid) <= 2 / Fs ...
        && isempty(app.Fig.WindowButtonMotionFcn), 'a drag on the strip centers the plot on the pointer''s time');
    app.Fig.CurrentPoint = onStrip(0.005);
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    early = addlistener(ax, 'XLim', 'PostSet', @(~, ~) app.Fig.WindowButtonUpFcn(app.Fig, []));   % let go while the click is shown
    sv.ButtonDownFcn(sv, struct('IntersectionPoint', [0.005 0.5 0]));
    delete(early);
    check(isempty(app.ArtView.pan) && isempty(app.Fig.WindowButtonMotionFcn), ...
        'a button let go while the strip''s click is still being drawn starts no drag');
    app.showArtifactView([0.002 0.004]);
    app.Fig.CurrentPoint = centre;
    app.onArtViewInput("key", kEvt('rightarrow', {}));
    v1 = ax.XLim;
    check(app.ArtView.win.k == 0 && abs(v1(1) - 0.0025) <= 1.5 / Fs && abs(app.ArtViewGotoField.Value - v1(1)) < 1e-12 ...
        && startsWith(ax.Title.String, sprintf("Recording from %.4f", v1(1))), ...
        'a stretch pans too: Go to (s) and the title follow the view');
    app.onArtViewInput("key", kEvt('pagedown', {}));
    check(abs(ax.XLim(1) - v1(2)) <= 1.5 / Fs && abs(diff(ax.XLim) - diff(v1)) <= 2 / Fs, ...
        'PgDn after a pan pages by the view, not by the margin read around it');

    app.ArtViewChannelsField.Value = 8; app.ArtViewContextField.Value = 0;
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabProject);
end

if S.sec("3a0g", "Artifacts tab: a detection the precompute kept shows at once")
    % The precompute after a copy (SessionPrecompute) keeps the detection of
    % the config with its per-channel counts; when the app hears the dataset
    % is done (pollPrecompute) it reads its manifest again and the tab shows
    % the detection without reading the recording. Detect / Preview then
    % shows it too, while the settings are those it was made with.
    scanned();
    artFile = EphysPipeline.artifactsFile(dA);
    manText = fileread(dA.manifestFile());
    app.selectTab(app.TabProject);
    app.selectDataset(1, Reset=true);
    if isfile(artFile); delete(artFile); end
    app.ArtMethodDropDown.Value = 'microvolts';
    app.ArtThresholdField.Value = 6300;
    app.ArtMinChannelsField.Value = 1;
    app.onArtifactControlsChanged();
    app.selectTab(app.TabArtifacts);
    check(~app.ArtView.previewed, 'nothing kept yet: the tab waits for Detect / Preview');
    R = SessionPrecompute.run(dA.Folder, Config=app.Config, Steps="artifacts", LogFcn=@(~) []);
    check(R.Artifacts == "computed" && isfile(artFile), 'the precompute keeps the detection of the app''s settings');
    app.PrecomputeJob = struct('Done', true, 'State', "done", 'Results', R, 'Applied', 0, ...
        'Folders', string(dA.Folder), 'LogFile', fullfile(root, 'precompute_log.txt'), 'Fraction', 1, 'Message', "");
    app.pollPrecompute();                       % as its timer hears the hidden MATLAB's last word
    smK = dA.analyzeArtifacts();
    check(app.ArtView.previewed && isequal(size(app.ArtView.intervals), size(smK.intervals)) ...
        && max(abs(app.ArtView.intervals - smK.intervals), [], 'all') < 1e-9 && size(smK.intervals, 1) > 1 ...
        && startsWith(app.ArtStatusLabel.Text, "Kept detection of " + dA.Name) ...
        && isequal(app.ArtView.summary.channelCounts, smK.channelCounts) && app.ArtSummaryLabel.Text ~= "", ...
        'the dataset done, the tab shows the kept detection: its artifacts and per-channel counts, the recording not read');
    check(startsWith(app.CopyPrecomputeStatusLabel.Text, "Precompute done at") ...
        && contains(app.CopyPrecomputeStatusLabel.Text, "1 dataset(s): 1 computed") && isempty(app.PrecomputeJob), ...
        'the Copy tab says the precompute is done');
    app.selectDataset(1, Reset=true);           % the tab shows another dataset, or the same again
    check(app.ArtView.previewed && startsWith(app.ArtStatusLabel.Text, "Kept detection of"), ...
        'shown again on selecting the dataset');
    app.onDetectArtifacts();
    check(app.ArtView.previewed && startsWith(app.ArtStatusLabel.Text, "Kept detection of"), ...
        'Detect / Preview with the same settings shows the kept detection');
    app.ArtThresholdField.Value = 6000;
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    check(~app.ArtView.previewed, 'another threshold: the kept detection is not shown');

    delete(artFile);                            % as the other sections expect: nothing kept
    fid = fopen(dA.manifestFile(), 'w'); fwrite(fid, manText, 'char'); fclose(fid);
    dA.applyManifest();
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabProject);
end

if S.sec("3a0h", "Artifacts tab: digital lines on the plot (Events, Lines)")
    % The fixture's digital line is high on rows 50..70: on the plot's clock
    % (sample g at g / Fs) it turns on at sample 49 and off at sample 70.
    scanned();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabArtifacts);
    evFile = fullfile(dA.outputFolder(), dA.Name + "_events.mat");
    if isfile(evFile); delete(evFile); end         % none kept yet (the precompute may keep them)
    evDD = app.ArtViewEventsDropDown;
    linesB = app.ArtViewEventLinesButton;
    evAny = @() findobj(ax, '-regexp', 'Tag', '^artEvent');
    detected();
    base0 = ax.YLim(2);
    check(string(evDD.Value) == "off" && evDD.Enable == "on" && linesB.Enable == "off" ...
        && linesB.Text == "Lines..." && isempty(evAny()) && app.ArtView.events.key == "", ...
        'Events is off by default: nothing drawn, Lines off, the lines not looked for');
    evDD.Value = 'both';
    evDD.ValueChangedFcn(evDD, []);
    check(linesB.Enable == "on" && linesB.Text == "Lines: none" && contains(linesB.Tooltip, "No events yet") ...
        && isempty(evAny()) && ax.YLim(2) == base0, ...
        'Events on, no Signals extract and no events file: none found, and Lines says so');
    linesB.ButtonPushedFcn(linesB, []);
    cm = getappdata(linesB, 'EventLinesMenu');
    readItem = findobj(cm, 'Tag', 'read');
    check(isscalar(readItem) && readItem.Enable == "on" && any(string(get(cm.Children, 'Text')) == "No digital lines found"), ...
        'its menu offers Read events while there are none');
    readItem.MenuSelectedFcn(readItem, []);
    E = app.ArtView.events.E;
    k = find(arrayfun(@(e) ~isempty(e.on), E), 1);
    onT = (find(digRaw, 1) - 1) / Fs;
    offT = find(digRaw, 1, 'last') / Fs;
    check(isfile(evFile) && ~isempty(k) && abs(E(k).on(1) - onT) < 1e-12 && abs(E(k).off(1) - offT) < 1e-12 ...
        && linesB.Text == sprintf("Lines: %d of %d", nnz([E.show]), numel(E)) ...
        && contains(app.StatusBar.Text, "read from the recording"), ...
        'Read events reads the digital inputs (kept in <Name>_events.mat), on the plot''s clock');
    nm = E(k).name;
    sp = app.ArtView.drawn.spacing;
    top = (numel(app.ArtView.drawn.ch) - 0.5) * sp;   % the top lane's upper edge
    onM = findobj(ax, 'Tag', 'artEventMark', 'LineStyle', '-', 'DisplayName', char(nm));
    offM = findobj(ax, 'Tag', 'artEventMark', 'LineStyle', ':', 'DisplayName', char(nm));
    check(isscalar(onM) && any(abs(onM.XData - onT) < 1e-12) && isscalar(offM) && any(abs(offM.XData - offT) < 1e-12) ...
        && abs(min(onM.YData) + 0.5 * sp) < 1e-9 * sp && abs(max(onM.YData) - top) < 1e-9 * sp ...
        && isequal(onM.Color, E(k).color) && onM.HitTest == "off", ...
        'over the traces: a solid line at the onset, a dotted one at the offset, across the lanes in the line''s color');
    ttl = findobj(ax, 'Tag', 'artEventTTL', 'DisplayName', char(nm));
    check(isscalar(ttl) && min(ttl.YData) > top && any(abs(ttl.XData - onT) < 1e-12) && max(ttl.YData) > min(ttl.YData) ...
        && ax.YLim(2) > base0 && string(ax.YTickLabel(end)) == nm && isscalar(findobj(ax, 'Tag', 'artEventStrip')), ...
        'above the traces: the line as a TTL row over the top lane, named at the left');
    evDD.Value = 'overlay';
    evDD.ValueChangedFcn(evDD, []);
    check(~isempty(findobj(ax, 'Tag', 'artEventMark')) && isempty(findobj(ax, 'Tag', 'artEventTTL')) ...
        && abs(ax.YLim(2) - top) < 1e-9 * sp, 'Over the traces alone: the marks, no TTL rows');
    evDD.Value = 'strip';
    evDD.ValueChangedFcn(evDD, []);
    check(isempty(findobj(ax, 'Tag', 'artEventMark')) && ~isempty(findobj(ax, 'Tag', 'artEventTTL')), ...
        'Above the traces alone: the rows, no marks');
    linesB.ButtonPushedFcn(linesB, []);
    cmOld = cm;
    cm = getappdata(linesB, 'EventLinesMenu');
    item = findobj(cm, 'Tag', char(nm));
    readItem = findobj(cm, 'Tag', 'read');
    check(~isvalid(cmOld) && isscalar(item) && item.Checked == "on" && readItem.Enable == "off", ...
        'the menu (made again) lists the lines, ticked while drawn; Read events is off while there are lines');
    item.MenuSelectedFcn(item, []);
    check(~app.ArtView.events.E(k).show && isempty(findobj(ax, 'Tag', 'artEventTTL', 'DisplayName', char(nm))) ...
        && linesB.Text == sprintf("Lines: %d of %d", nnz([E.show]) - 1, numel(E)), 'a pick turns the line off');
    linesB.ButtonPushedFcn(linesB, []);
    allItem = findobj(getappdata(linesB, 'EventLinesMenu'), 'Tag', 'all');
    allItem.MenuSelectedFcn(allItem, []);
    check(app.ArtView.events.E(k).show && isscalar(findobj(ax, 'Tag', 'artEventTTL', 'DisplayName', char(nm))), ...
        'All lines with events draws it again');
    app.savePreferences();
    vArt = AppPrefs.getpref(g, 'ArtifactViewOptions');
    check(string(vArt.events) == "strip", 'the preferences keep what Events draws');
    app.selectDataset(1, Reset=true);
    check(app.ArtView.events.key == "" && isempty(evAny()), 'a dataset change forgets its lines (looked for again)');
    detected();
    check(isscalar(findobj(ax, 'Tag', 'artEventTTL', 'DisplayName', char(nm))) ...
        && contains(linesB.Tooltip, dA.Name + "_events.mat"), ...
        'the next window drawn finds them in <Name>_events.mat, the line picked still picked');
    evDD.Value = 'off';
    evDD.ValueChangedFcn(evDD, []);
    check(isempty(evAny()) && linesB.Enable == "off" && abs(ax.YLim(2) - base0) < 1e-9 * sp, ...
        'Events off: nothing drawn, Lines off');
    app.savePreferences();                         % as the other sections expect: Events off
    app.applyArtifactsSection(art0);
    app.onArtifactControlsChanged();
    app.selectDataset(1, Reset=true);
    app.selectTab(app.TabProject);
end

if S.sec("2z", "probe rules")
    app.ProbeRulesTable.Data = {'rec*', char(probe2); 'zz', char(probe2)};
    app.onConfigChanged();
    check(isequal(app.Config.Probe.RuleSubjects, ["rec*" "zz"]) && isequal(app.Config.Probe.RuleProbes, [string(probe2) string(probe2)]) ...
        && ~app.Config.Probe.AutoAssign, 'the rules table is the config''s probe rules');
    dA.ProbeFile = "";
    app.onApplyProbeRules();
    mA = readJsonFile(dA.manifestFile());
    check(dA.ProbeFile == string(probe2) && string(mA.probe.file) == string(probe2), ...
        'Apply rules now assigns the matching rule''s probe to a dataset without one and saves the manifest');
    app.ProbeRulesTable.UserData = 2;
    app.onRemoveProbeRule();
    check(isequal(app.Config.Probe.RuleSubjects, "rec*") && dA.ProbeFile == string(probe2), ...
        'Remove rule drops the selected rule; datasets keep the probe they got');
    app.ProbeAutoAssignCheckBox.Value = true;
    app.onConfigChanged();
    sP = app.gatherProbeSection();
    app.applyProbeSection(sP);
    dA.ProbeFile = "";
    app.refreshDatasetsTable();
    T = app.DatasetsTable.Data;
    check(T.Probe(T.Name == dA.Name) == "rule: twoShank.json", 'a dataset without a probe of its own shows the matching rule''s probe');
    app.syncTabStrip();
    app.syncArtProbeControls();
    kP = find(app.TabList == app.TabProbe);
    check(app.TabState(kP) == "ok" && contains(app.TabReason(kP), "probe rule") ...
        && ~startsWith(app.suggestNextStep(), "Assign a probe"), ...
        'the Probe tab''s sign and the next-step hint count a probe rule''s probe');
    check(app.ArtView.layoutProbe == string(probe2) && app.ArtView.layout.hasProbe, ...
        'the Artifacts tab lays such a dataset out on the rule''s probe');
    app.ProbeRulesTable.Data = {'rec*', char(probe4)};
    app.onConfigChanged();
    T = app.DatasetsTable.Data;
    check(T.Probe(T.Name == dA.Name) == "rule: probe4.json" && app.ArtView.layoutProbe == string(probe4), ...
        'an edited rule shows in the Project table and the Artifacts viewer at once');
    cfgR = app.Config;
    cfgR.Probe.RuleProbes = string(probe2);
    app.applyConfig(cfgR);
    T = app.DatasetsTable.Data;
    check(T.Probe(T.Name == dA.Name) == "rule: twoShank.json" && app.ArtView.layoutProbe == string(probe2), ...
        'and so do the rules of a config applied');
    dA.ProbeFile = string(probe2);
    app.refreshDatasetsTable();
    check(app.Config.Probe.AutoAssign && height(app.ProbeRulesTable.Data) == 1 && app.ProbeAutoAssignCheckBox.Value, ...
        'the auto-assign option and the rules round-trip through the config');
    app.ProbeAutoAssignCheckBox.Value = false;
    app.ProbeRulesTable.Data = cell(0, 2);
    app.onConfigChanged();
    dA.ProbeFile = "";
    dA.writeManifest();
    app.syncArtProbeControls();   % the Artifacts viewer back without a probe
    check(isempty(app.Config.Probe.RuleSubjects) && isempty(app.Config.Probe.RuleProbes), 'an empty rules table is an empty rule list');
end

if S.sec("3a", "name tokens")
    T = app.DatasetsTable.Data;
    check(isequal(string({app.NameTokenChecks.Text}), ["SubjectID" "Date" "Time"]) && isequal([app.NameTokenChecks.Value], [true false false]) ...
        && T.Token_SubjectID(1) == "recA" && string(app.DatasetsTable.ColumnName{3}) == "SubjectID" ...
        && app.NameTokenStatusLabel.Text == "1 of 1 names match", ...
        'default pattern: one checkbox per token, SubjectID shown, the name matches');
    app.NamePatternField.Value = '{Stem}{Letter:[A-Z]}_*';
    app.onNameTokensChanged();
    check(isequal(string({app.NameTokenChecks.Text}), ["Stem" "Letter"]) && ~any([app.NameTokenChecks.Value]) ...
        && ~any(startsWith(app.DatasetsTable.Data.Properties.VariableNames, 'Token_')) ...
        && app.NameTokenStatusLabel.Text == "1 of 1 names match", 'a new pattern rebuilds the checkboxes');
    app.NameTokenChecks(2).Value = true; app.NameTokenChecks(1).Value = true;
    app.onNameTokensChanged();
    T = app.DatasetsTable.Data;
    check(T.Token_Stem(1) == "rec" && T.Token_Letter(1) == "A" && isequal(reshape(string(app.DatasetsTable.ColumnName(3:4)), 1, []), ["Stem" "Letter"]) ...
        && app.Config.Project.NamePattern == "{Stem}{Letter:[A-Z]}_*" && app.Config.Project.TokenColumns == "Stem, Letter" ...
        && numel(app.DatasetsTable.ColumnWidth) == width(T) && startsWith(app.Fig.Name, "*"), ...
        'ticked tokens become columns in pattern order and are saved in the config');
    check(numel(app.NameTokenFilters) == 2 && isequal(string(app.NameTokenFilters(2).Items), ["(any)" "A"]), ...
        'one filter dropdown per token, listing the parsed values');
    app.onSelectDatasets("all");
    app.NameTokenFilters(2).Value = 'B';
    app.refreshDatasetsTable();
    app.onConfigChanged();
    check(height(app.DatasetsTable.Data) == 0 && app.HiddenSelectedKeys == "recA_260101_120000" && isequal(app.selectedDatasetIndices(), 1) ...
        && isequal(app.Config.Project.Datasets, "recA_260101_120000") && contains(app.NameTokenStatusLabel.Text, "showing 0 of 1 (1 ticked hidden)"), ...
        'a filter hides non-matching rows and keeps their ticks in the selection');
    check(app.SelectedDatasetIdx == 1 && isempty(app.DatasetsTable.StyleConfigurations), ...
        'a hidden active dataset stays active, with no row highlighted');
    app.NameTokenFilters(2).Value = 'b, a*';
    app.refreshDatasetsTable();
    check(height(app.DatasetsTable.Data) == 1 && app.DatasetsTable.Data.Select(1) && isempty(app.HiddenSelectedKeys) ...
        && height(app.DatasetsTable.StyleConfigurations) == 1, ...
        'wildcard / comma alternatives match case-insensitively; the tick and the highlight return');
    app.NameTokenFilters(2).Value = '(any)';
    app.onSelectDatasets("none");
    nCol = width(app.DatasetsTable.Data);
    app.DatasetsTable.DisplayColumnOrder = [5, 1:4, 6:nCol];   % as if Key were dragged to the front
    app.refreshDatasetsTable();
    T = app.DatasetsTable.Data;
    check(string(T.Properties.VariableNames{1}) == "Key" && string(app.DatasetsTable.ColumnName{1}) == "Key" ...
        && isempty(app.DatasetsTable.DisplayColumnOrder) && ~app.DatasetsTable.ColumnSortable(end), ...
        'a rearranged column order is baked into the table on refresh');
    app.NameTokenChecks(1).Value = false;
    app.onNameTokensChanged();
    T = app.DatasetsTable.Data;
    check(isequal(string(T.Properties.VariableNames(1:4)), ["Key" "Select" "Name" "Token_Letter"]) ...
        && string(T.Properties.VariableNames{end}) == "DatasetIdx" && numel(app.DatasetsTable.ColumnWidth) == width(T), ...
        'the order survives a change of the token columns');
    app.DatasetsColumnOrder = string.empty(1, 0);
    app.NameTokenChecks(1).Value = true;
    app.onNameTokensChanged();
    app.NamePatternField.Value = '{Stem';
    app.onNameTokensChanged();
    check(numel(app.NameTokenChecks) == 2 && ~any(startsWith(app.DatasetsTable.Data.Properties.VariableNames, 'Token_')) ...
        && contains(app.NameTokenStatusLabel.Text, "unclosed"), 'an invalid pattern keeps the checkboxes and hides token columns');
    app.applyProjectSection(cfg.Project);
    app.onConfigChanged();
    check(app.NameTokenChecks(1).Value && app.Config.Project.TokenColumns == "SubjectID" ...
        && app.Config.Project.NamePattern == cfg.Project.NamePattern, 'applying the section restores pattern and columns');
end

if S.sec("3a2", "recursive scan")
    check(app.RecursiveCheckBox.Value && app.Project.Recursive, 'scans are recursive by default');
    app.RecursiveCheckBox.Value = false;
    app.onConfigChanged();
    app.onScan();
    check(~app.Config.Project.Recursive && ~app.Project.Recursive && app.Project.NumDatasets == 1, ...
        'unticking Recursive is saved in the config and scans only the root and the folders directly in it');
    app.applyProjectSection(cfg.Project);
    app.onConfigChanged();
    app.onScan();
    check(app.RecursiveCheckBox.Value && app.Config.Project.Recursive && app.Project.Recursive, ...
        'applying the section restores Recursive');

    % An Intan recording whose second file lacks A-001 (switched off in RHX):
    % the scan keeps the channel out without printing ChannelsDropped.
    projX = fullfile(root, 'proj_switched_off');
    fx = fullfile(projX, 'recX_260101_100000');
    mkdir(fx);
    nX = [640 640];
    holds = {1:3, [1 3]};
    for k = 1:2
        writeSyntheticRHD(fullfile(fx, sprintf('recX_260101_10000%d.rhd', k)), ...
            uint16(randi([0 65535], numel(holds{k}), nX(k))), zeros(1, nX(k)), 1000, 128, ...
            'AmpNative', "A-" + string(compose('%03d', (holds{k} - 1).')).', 'FirstTimestamp', sum(nX(1:k-1)));
    end
    rootWas = app.RootPathField.Value;
    app.RootPathField.Value = char(projX);
    app.onConfigChanged();
    lastwarn('');
    app.onScan();
    [~, widX] = lastwarn();
    dX = app.Project.Datasets(1);
    check(~strcmp(widX, 'IntanReader:refreshMetadata:ChannelsDropped') && dX.NumChannels == 2 ...
        && isequal([dX.DroppedChannels.native], "A-001") ...
        && strcmp(warning('query', 'IntanReader:refreshMetadata:ChannelsDropped').state, 'on'), ...
        'a scan does not print the channels a recording leaves out (DroppedChannels keeps them), and the warning is on again after');

    % A header that cannot be read: Refresh metadata says which dataset.
    writelines("not an Intan header", fullfile(fx, 'recX_260101_100001.rhd'));
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onRefreshMetadata();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(isscalar(A) && A.Title == "Refresh metadata" && contains(A.Message, "recX_260101_100000") ...
        && contains(app.StatusBar.Text, "1 of 1 dataset(s) could not be read"), ...
        'a dataset Refresh metadata cannot read is named in an alert and counted in the status bar');
    app.RootPathField.Value = rootWas;
    app.onConfigChanged();
    app.onScan();

    % A ticked dataset the scan of another root does not find: named, and no
    % longer counted as ticked.
    app.onSelectDatasets("all");   % recA
    app.RootPathField.Value = char(projX);
    app.onConfigChanged();         % not scanned yet: the selection is kept
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onScan();
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    named = arrayfun(@(a) contains(a.Message, "were not found by this scan") && contains(a.Message, "recA_260101_120000"), A);
    check(nnz(named) == 1 && app.Config.Project.Selection == "all" && isempty(app.Config.Project.Datasets) ...
        && contains(app.StatusBar.Text, "1 ticked dataset(s) were not found") ...
        && startsWith(app.RunSelectionLabel.Text, "Selection: all 1 dataset(s)"), ...
        'ticked datasets a scan does not find are named, and the config and the Run tab follow the ticks');
    app.RootPathField.Value = rootWas;
    app.onConfigChanged();
    app.onScan();
end

if S.sec("3e", "Project tab: Tags column, dialog, filter")
    % A second recording beside recA for the bulk edits; removed at the end.
    fB = fullfile(proj, 'recB_260102_120000'); mkdir(fB);
    writeSyntheticRHD(fullfile(fB, 'recB.rhd'), ampRaw, digRaw, Fs, spb);
    app.onScan();
    nameA = "recA_260101_120000"; nameB = "recB_260102_120000";
    dsOf = @(name) app.Project.Datasets([app.Project.Datasets.Name] == name);
    iOf = @(name) find([app.Project.Datasets.Name] == name);
    tagsOf = @(name) dsOf(name).Tags;
    fileTags = @(name) manifestTags(dsOf(name));
    cellOf = @(name) app.DatasetsTable.Data.Tags(app.DatasetsTable.Data.Name == name);
    click = @(row, col) app.DatasetsTable.ClickedFcn(app.DatasetsTable, ...
        struct('InteractionInformation', struct('Row', row, 'Column', col)));
    T = app.DatasetsTable.Data;
    tagsCol = find(strcmp(T.Properties.VariableNames, 'Tags'));
    check(app.Project.NumDatasets == 2 && isscalar(tagsCol) && string(app.DatasetsTable.ColumnName{tagsCol}) == "Tags" ...
        && tagsCol == width(T) - 2 && app.DatasetsTable.ColumnSortable(tagsCol) && ~app.DatasetsTable.ColumnEditable(tagsCol) ...
        && all(T.Tags == "") && isempty(tagsOf(nameA)) && isempty(app.TagDialog), ...
        'the Project table has a read-only, sortable Tags column before Variables and DatasetIdx, empty before any tag');
    check(isequal(app.TagsButton.BackgroundColor, app.ScanButton.BackgroundColor) && app.TagsButton.Text == "Tags..." ...
        && isequal(app.TagFilterDropDown.Items, {'(any)'}), 'Tags... is a primary (colored) button; the tag filter lists no tags yet');

    % A click on a Tags cell: that dataset alone, made active (single mode).
    cfg0 = app.Config.toStruct(); title0 = string(app.Fig.Name);
    click(find(T.Name == nameB), find(strcmp(T.Properties.VariableNames, 'Name')));
    check(isempty(app.TagDialog), 'a click on another column opens no tag dialog');
    click(find(T.Name == nameB), tagsCol);
    dlg = app.TagDialog;
    check(isa(dlg, 'TagDialog') && isvalid(dlg.Fig) && dlg.Mode == "set" && app.SelectedDatasetIdx == iOf(nameB), ...
        'a click on a Tags cell makes its dataset active and opens the dialog on it alone');
    app.onEditTags(iOf(nameA));
    check(app.TagDialog == dlg, 'a second dialog is refused while one is open');
    dlg.addTyped("Pilot , draft");
    dlg.ok();
    check(~isvalid(dlg.Fig) && isequal(tagsOf(nameB), {'draft', 'pilot'}) && isequal(fileTags(nameB), {'draft', 'pilot'}) ...
        && cellOf(nameB) == "draft, pilot" && isempty(tagsOf(nameA)) ...
        && contains(app.StatusBar.Text, "Tagged " + nameB + ": draft, pilot."), ...
        'OK stores the set, writes the manifest and updates the cell');
    check(isequaln(app.Config.toStruct(), cfg0) && string(app.Fig.Name) == title0, 'a tag edit does not mark the config unsaved');
    app.DatasetsTable.Selection = [];
    app.DatasetTagsItem.MenuSelectedFcn(app.DatasetTagsItem, []);
    dlg = app.TagDialog;
    check(dlg.Mode == "set" && isequal(dlg.Pending, {'draft', 'pilot'}), ...
        'Dataset > Tags... with no row selected edits the active dataset');
    dlg.cancel();

    % Tags... works on the selected rows; the ticks play no part.
    selectRows = @(names) set(app.DatasetsTable, 'Selection', rowCells(app.DatasetsTable.Data, names));
    app.onSelectDatasets("all");
    selectRows(nameA);
    app.TagsButton.ButtonPushedFcn(app.TagsButton, []);
    dlg = app.TagDialog;
    check(isvalid(dlg.Fig) && dlg.Mode == "set" && isempty(dlg.Pending), ...
        'Tags... with both rows ticked and one selected edits that one alone (not the active one)');
    dlg.cancel();
    app.onSelectDatasets("none");
    cfg0 = app.Config.toStruct(); title0 = string(app.Fig.Name);
    selectRows([nameA nameB]);
    app.TagsButton.ButtonPushedFcn(app.TagsButton, []);
    dlg = app.TagDialog;
    check(isvalid(dlg.Fig) && dlg.Mode == "add" && dlg.Policy == "all", 'Tags... with two rows selected, none ticked, opens bulk mode');
    dlg.addTyped("shared");
    dlg.ok();
    check(isequal(tagsOf(nameA), {'shared'}) && isequal(fileTags(nameB), {'draft', 'pilot', 'shared'}) ...
        && cellOf(nameA) == "shared" && contains(app.StatusBar.Text, "Tagged 2 datasets: added shared.") ...
        && isequaln(app.Config.toStruct(), cfg0) && string(app.Fig.Name) == title0, ...
        'Add reaches both selected datasets and their manifests; the config stays as it was');

    % Tick Datasets: All Selected ticks the selected rows and unticks none.
    check(app.SelectAllButton.Text == "All Visible" && app.SelectSelectedButton.Text == "All Selected" ...
        && app.SelectAllButton.Parent.Parent == app.TickPanel && startsWith(app.TickPanel.Title, "Tick Datasets") && app.SelectSelectedButton.Parent == app.SelectNoneButton.Parent ...
        && all(arrayfun(@(b) b.Icon ~= "", [app.SelectAllButton app.SelectSelectedButton app.SelectNoneButton])), ...
        'All Visible, All Selected and Clear all ticks sit together, with icons, under Tick Datasets');
    app.onSelectDatasets("all");
    nAll = app.Project.NumDatasets;
    check(string(app.TickPanel.Title) == sprintf("Tick Datasets (%d of %d)", nAll, nAll), ...
        'the Tick Datasets title counts every dataset ticked');
    app.onSelectDatasets("none");
    check(string(app.TickPanel.Title) == sprintf("Tick Datasets (0 of %d)", nAll), ...
        'the Tick Datasets title counts no dataset ticked');
    tickedOf = @(name) app.DatasetsTable.Data.Select(app.DatasetsTable.Data.Name == name);
    selectedNames = @() unique(app.DatasetsTable.Data.Name(app.DatasetsTable.Selection(:, 1)));
    selectRows(nameB);
    app.SelectSelectedButton.ButtonPushedFcn(app.SelectSelectedButton, []);
    check(tickedOf(nameB) && ~tickedOf(nameA) && isequal(app.Config.Project.Datasets, nameB), ...
        'All Selected ticks the selected row alone');
    selectRows(nameA);
    app.SelectSelectedButton.ButtonPushedFcn(app.SelectSelectedButton, []);
    check(tickedOf(nameA) && tickedOf(nameB) && isequal(selectedNames(), nameA), ...
        'All Selected again keeps the ticks already there, and the selection stays on its dataset when the rows move');
    app.onSelectDatasets("all");   % the filter checks below count ticks on hidden rows

    % recA full (12 tags): Add over the limit, policy "all" then "skip".
    dsA = dsOf(nameA);
    dsA.Tags = [{'shared'}, cellstr("t" + compose("%02d", (1:11)'))'];
    dsA.writeManifest();
    full = dsA.Tags;
    selectRows([nameA nameB]);
    app.TagsButton.ButtonPushedFcn(app.TagsButton, []);
    dlg = app.TagDialog;
    dlg.addTyped("extra");
    dlg.ok();
    check(isvalid(dlg.Fig) && contains(dlg.ErrorText, nameA) && contains(dlg.ErrorText, "13 tags, 1 over the limit of 12") ...
        && isequal(fileTags(nameB), {'draft', 'pilot', 'shared'}) && isequal(fileTags(nameA), full), ...
        'policy "all": a dataset over the limit cancels the whole edit, nothing is written');
    dlg.setPolicy("skip");
    dlg.ok();
    check(isvalid(dlg.Fig) && dlg.OKText == "Apply to 1", 'policy "skip" first lists the dataset it will leave out');
    dlg.ok();
    check(isequal(fileTags(nameB), {'draft', 'extra', 'pilot', 'shared'}) && isequal(fileTags(nameA), full) ...
        && contains(app.StatusBar.Text, "Added extra to 1 of 2 datasets; skipped 1 over the tag limit.") ...
        && contains(app.StatusHint.Text, nameA + " (13 tags, 1 over the limit of 12)") && app.TagPolicy == "skip", ...
        'then writes the other; the status names the skipped dataset and why; the policy is remembered');
    selectRows([nameA nameB]);
    app.onEditTags();
    dlg = app.TagDialog;
    check(dlg.Policy == "skip", 'the next dialog starts from the policy last chosen');
    dlg.setMode("remove");
    dlg.pick({'extra'});
    dlg.ok();
    check(isequal(fileTags(nameB), {'draft', 'pilot', 'shared'}) && isequal(tagsOf(nameA), full) ...
        && contains(app.StatusBar.Text, "Removed extra from 2 datasets."), 'Remove from all takes a tag off every selected dataset');

    % The filter: the tags in use, any / all of them, AND none of the "not" tags, AND the search.
    filt = @(v, mode, search, varargin) setFilter(app, v, mode, search, varargin{:});
    shownNames = @() sort(app.DatasetsTable.Data.Name).';
    check(isequal(app.TagFilterDropDown.Items, [{'(any)'}, TagSet.union(full, {'draft', 'pilot'})]), ...
        'the filter lists every tag in use');
    check(isequal(app.NotTagFilterDropDown.Items, app.TagFilterDropDown.Items), 'the "not" list lists the same tags');
    filt('pilot', 'any', '');
    check(isequal(shownNames(), nameB) && isequal(app.HiddenSelectedKeys, app.Project.datasetKey(iOf(nameA))) ...
        && isequal(app.tickedDatasetIndices(), sort([iOf(nameA) iOf(nameB)])) ...
        && contains(app.NameTokenStatusLabel.Text, "showing 1 of 2 (1 ticked hidden)"), ...
        'a tag hides the datasets without it; their ticks survive');
    filt('pilot, t01', 'any', '');
    n1 = numel(shownNames());
    filt('pilot, t01', 'all', '');
    n2 = height(app.DatasetsTable.Data);
    filt('shared, pilot', 'all', '');
    check(n1 == 2 && n2 == 0 && isequal(shownNames(), nameB), 'any of / all of the tags typed');
    filt('Bad tag!', 'any', '');
    check(height(app.DatasetsTable.Data) == 0, 'a typed term that is no valid tag matches nothing');
    filt('(any)', 'any', 'T0');
    check(isequal(shownNames(), nameA), 'the search keeps the datasets with a tag containing the word (ignoring case)');
    filt('shared', 'all', 'pil');
    check(isequal(shownNames(), nameB), 'the tags and the search are AND-combined');
    filt('(any)', 'any', '', 'pilot');
    check(isequal(shownNames(), nameA), '"not" leaves out the datasets holding the tag');
    filt('shared', 'any', '', 'Pilot, t01');
    check(height(app.DatasetsTable.Data) == 0, '"not" drops a dataset holding any of its tags, and the tags are AND-combined with it');
    filt('(any)', 'any', 'recb 0102');
    check(isequal(shownNames(), nameB), 'the search looks in the name too: every word must appear (case ignored)');
    filt('(any)', 'any', '');
    check(height(app.DatasetsTable.Data) == 2 && isempty(app.HiddenSelectedKeys) && all(app.DatasetsTable.Data.Select) ...
        && ~contains(app.NameTokenStatusLabel.Text, "showing"), 'an empty filter shows every dataset, ticks back');

    % The column sorts; a rescan keeps the tags.
    app.TableSorts.Datasets = struct('column', "Tags", 'direction', "descend");
    app.refreshDatasetsTable();
    check(isequal(app.DatasetsTable.Data.Tags, sort(app.DatasetsTable.Data.Tags, 'descend')), 'a sort on Tags orders the rows');
    app.clearTableSort("Datasets");
    app.onScan();
    check(isequal(tagsOf(nameA), full) && isequal(tagsOf(nameB), {'draft', 'pilot', 'shared'}) ...
        && cellOf(nameB) == "draft, pilot, shared", 'a rescan keeps the tags');

    % Back to the fixture: one dataset, no tags, nothing ticked.
    app.onSelectDatasets("none");
    for name = [nameA nameB]
        dd = dsOf(name); dd.Tags = {}; dd.writeManifest();
    end
    app.TagPolicy = "all";
    rmdir(fB, 's');
    app.onScan();
    app.selectDataset(1);
    check(app.Project.NumDatasets == 1 && all(app.DatasetsTable.Data.Tags == ""), 'the second recording removed again');
end

if S.sec("3e2", "Project tab: Variables column and dialog")
    nameA = "recA_260101_120000";
    dA = app.Project.Datasets([app.Project.Datasets.Name] == nameA);
    dA.writeManifest();
    mf = dA.manifestFile();
    txt0 = fileread(mf);   % the fixture's manifest, put back at the end
    T = app.DatasetsTable.Data;
    vCol = find(strcmp(T.Properties.VariableNames, 'Vars'));
    check(isscalar(vCol) && vCol == width(T) - 1 && string(app.DatasetsTable.ColumnName{vCol}) == "Variables" ...
        && ~app.DatasetsTable.ColumnEditable(vCol) && all(T.Vars == "") && isempty(app.VariableDialog), ...
        'the Project table has a read-only Variables column before DatasetIdx, empty before any variable');
    check(isequal(app.VariablesButton.BackgroundColor, app.ScanButton.BackgroundColor) && app.VariablesButton.Text == "Variables..." ...
        && app.DatasetVariablesItem.Text == "Variables...", 'Variables... is a primary button and a Dataset menu item');
    click = @(row, col) app.DatasetsTable.ClickedFcn(app.DatasetsTable, ...
        struct('InteractionInformation', struct('Row', row, 'Column', col)));
    click(find(T.Name == nameA), vCol);
    dlg = app.VariableDialog;
    check(isa(dlg, 'VariableDialog') && isequal(size(dlg.Cells), [1 0]) && dlg.Ctl.Grid.Data{1, 1} == nameA, ...
        'a click on a Variables cell opens the dialog on that dataset');
    dlg.newVariable("Probe Depth");
    dlg.setUnits("µm");
    dlg.setValue(1, "probeDepth", "1200");
    dlg.ok();
    m = EphysDataset.readManifest(mf);
    check(dA.Variables.probeDepth.value == 1200 && m.variables.probeDepth.value == 1200 ...
        && string(m.variable_history.action) == "created" && string(m.variable_history.time) ~= "" ...
        && app.DatasetsTable.Data.Vars(app.DatasetsTable.Data.Name == nameA) == "probeDepth = 1200 µm" ...
        && contains(app.StatusBar.Text, "Variables of " + nameA + ": probeDepth created."), ...
        'OK: the dataset, its manifest (with the time of the change) and the table hold the variable');
    app.onEditVariables();
    dlg = app.VariableDialog;
    dlg.setValue(1, 1, "1350");
    dlg.cancel();
    check(dA.Variables.probeDepth.value == 1200, 'Cancel changes nothing');
    app.onEditVariables();
    app.VariableDialog.setValue(1, 1, "1350");
    app.VariableDialog.ok();
    app.onScan();
    dA = app.Project.Datasets([app.Project.Datasets.Name] == nameA);
    m = EphysDataset.readManifest(mf);
    check(dA.Variables.probeDepth.value == 1350 && numel(m.variable_history) == 2 ...
        && ~contains(extractAfter(string(fileread(mf)), '"variable_history"'), '"value":'), ...
        'a rescan keeps the latest value; the history says it was updated, not what it held');
    writeJsonFile(mf, txt0, Text=true);
    app.onScan();
    check(all(app.DatasetsTable.Data.Vars == ""), 'the fixture''s manifest put back');
end

if S.sec("3e3", "Project tab: Notes panel")
    nameA = "recA_260101_120000";
    app.selectDataset(find([app.Project.Datasets.Name] == nameA));
    dA = app.currentDataset();
    folder = string(dA.outputFolder());
    noteOf = @() DatasetNotes(folder, Name=nameA).note("dataset");
    nf = DatasetNotes.fileFor(folder, nameA);
    check(~isfile(nf), 'the fixture has no notes file');
    area = app.NotesArea;
    check(app.NotesPanel.Title == "Notes: " + nameA && area.Enable == "on" && isequal(area.Value, {''}) ...
        && area.UserData.dataset == dA, 'the Notes panel shows the active dataset''s note, none yet');
    cfg0 = app.Config.toStruct(); title0 = string(app.Fig.Name);
    area.Value = {'Electrode moved at 20 min.'; 'Noisy after that.  '; ''};
    area.ValueChangedFcn(area, []);
    note = "Electrode moved at 20 min." + newline + "Noisy after that.";
    check(isfile(nf) && noteOf() == note && contains(app.StatusBar.Text, "Saved the note on " + nameA) ...
        && isequaln(app.Config.toStruct(), cfg0) && string(app.Fig.Name) == title0, ...
        'an edit is the dataset''s note in <Name>_notes.json (DatasetNotes, the analysis app''s), ends trimmed; the config stays as it was');
    N = DatasetNotes(folder, Name=nameA);
    N.setNote("channel", 3, "kept");   % another note in the file, as the analysis app writes
    area.Value = {'Typed, box still focused.'};   % no ValueChanged yet
    app.selectDataset(app.SelectedDatasetIdx);
    check(noteOf() == "Typed, box still focused." && DatasetNotes(folder, Name=nameA).note("channel", 3) == "kept", ...
        'text not saved yet is saved before the panel shows a dataset again; the file''s other notes stay');
    N.reload();
    N.setNote("dataset", NaN, "Written by the analysis app.");
    app.onScan();
    check(isequal(app.NotesArea.Value, {'Written by the analysis app.'}), 'a rescan shows the note as the file holds it');
    area.Value = {''};
    area.ValueChangedFcn(area, []);
    check(noteOf() == "" && contains(app.StatusBar.Text, "Removed the note on " + nameA), 'an empty box removes the note');
    N.reload();
    N.setNote("channel", 3, "");
    check(~isfile(nf), 'the fixture''s state back: no notes file');
end

if S.sec("3e4", "Project tab: status filter")
    % recB beside recA (its session, its phy-curated sort): no session, no
    % sort, then a sort phy has not touched. Both removed at the end.
    fB = fullfile(proj, 'recB_260102_120000'); mkdir(fB);
    writeSyntheticRHD(fullfile(fB, 'recB.rhd'), ampRaw, digRaw, Fs, spb);
    app.onScan();
    nameA = "recA_260101_120000"; nameB = "recB_260102_120000";
    iA = find([app.Project.Datasets.Name] == nameA);
    dA = app.Project.Datasets(iA);
    dB = app.Project.Datasets([app.Project.Datasets.Name] == nameB);
    pair0 = dA.TrialPairing; probe0 = dA.ProbeFile;
    status = @(varargin) setStatusFilter(app, varargin{:});
    shownNames = @() sort(app.DatasetsTable.Data.Name).';
    boxes = app.StatusFilterChecks;
    check(isequal(string({boxes.UserData}), ["nobehavior" "unpaired" "unapproved" "unsorted" "uncurated" "noprobe" "hasimpedance"]) ...
        && ~any([boxes.Value]) && height(app.DatasetsTable.Data) == 2 && dA.ProbeFile == "" ...
        && app.Config.Probe.DefaultProbeFile == "", ...
        'a box per state under the tag filter, none ticked: every dataset shows (neither has a probe)');

    % Behavior: no session; a session, no pairing; a pairing not approved.
    dA.TrialPairing = struct([]);
    status("nobehavior");
    check(isequal(shownNames(), nameB) && contains(app.NameTokenStatusLabel.Text, "showing 1 of 2"), ...
        'No behavior: the dataset without a session; the label counts the filter');
    status("unpaired");
    check(isequal(shownNames(), nameA), 'Not paired: a session, no pairing recorded');
    dA.TrialPairing = struct('status', "unreviewed", 'auto_approved', false);
    status("unapproved");
    check(isequal(shownNames(), nameA), 'Not approved: a pairing recorded, not approved');
    dA.TrialPairing.status = "approved";
    app.refreshDatasetsTable();
    check(height(app.DatasetsTable.Data) == 0, 'an approved pairing is in none of the behavior states');

    % Sorting: no sorted output; sorted, phy has not changed it.
    status("unsorted");
    check(isequal(shownNames(), nameB), 'Not sorted: no sorted output');
    phyAuto = fullfile(root, 'phy_auto');
    makePhyFixture(phyAuto, Fs, ChannelMap=[0 1 2 3], PhyCurated=false);
    dB.SortingDir = phyAuto;
    status("uncurated");
    check(isequal(shownNames(), nameB) && startsWith(app.DatasetsTable.Data.Sorting, "auto"), ...
        'Not curated in phy: the sorter''s labels (the Sorting cell reads auto); recA''s phy-curated sort is not');
    status("unsorted");
    check(height(app.DatasetsTable.Data) == 0, 'a sort there is not "not sorted"');

    % Several boxes: any of the states. With the tag filter: both.
    dA.TrialPairing.status = "unreviewed";
    status("unapproved", "uncurated");
    check(isequal(shownNames(), [nameA nameB]), 'several boxes ticked: a dataset in any of the states shows');
    setFilter(app, '(any)', 'any', 'recA');
    check(isequal(shownNames(), nameA) && contains(app.NameTokenStatusLabel.Text, "showing 1 of 2"), ...
        'the status filter and the tag filter are combined: a row passes both');
    setFilter(app, '(any)', 'any', '');

    % Probe: none, then one that is there.
    status("noprobe");
    check(isequal(shownNames(), [nameA nameB]), 'No probe: no probe of its own and no default');
    dA.ProbeFile = probe4;
    app.refreshDatasetsTable();
    check(isequal(shownNames(), nameB), 'a dataset with a probe file there is not');
    dA.ProbeFile = "";
    app.refreshDatasetsTable(Datasets=iA);
    check(isequal(shownNames(), [nameA nameB]), ...
        'a refresh of one dataset while the status filter is on rebuilds the table: its row may come back');

    % Impedance file: none; one in the dataset's folder; one beside it of its day.
    status("hasimpedance");
    check(height(app.DatasetsTable.Data) == 0, 'Has impedance: neither has an impedance file');
    writelines("Channel Number", fullfile(fB, 'recB_260102_115900_impedance.csv'));   % gone with fB
    app.refreshDatasetsTable();
    check(isequal(shownNames(), nameB), 'one in the dataset''s folder (a copied session) is its impedance file');
    % Beside it, as RHX saves it, named for its start (recA.rhd's name has no
    % time, so the start is worked back from the file's modified time).
    impA = fullfile(proj, "recA_" + string(dA.AcqDate, 'yyMMdd_HHmmss') + "_impedance.csv");
    writelines("Channel Number", impA);
    app.refreshDatasetsTable();
    check(~isnat(dA.AcqDate) && isequal(shownNames(), [nameA nameB]), ...
        'so is one beside its folder measured on its day');
    delete(impA);

    status();
    check(height(app.DatasetsTable.Data) == 2 && ~contains(app.NameTokenStatusLabel.Text, "showing"), ...
        'no box ticked: every dataset shows');

    % Back to the fixture: recA as it was, recB gone.
    dA.TrialPairing = pair0; dA.ProbeFile = probe0;
    rmdir(fB, 's'); rmdir(phyAuto, 's');
    app.onScan();
    app.selectDataset(1);
    check(app.Project.NumDatasets == 1, 'the second recording removed again');
end

if S.sec("3e6", "Project tab: filters saved with the config")
    cfg0 = app.gatherConfig();
    tok = string(app.NameTokenFilters(1).UserData);
    app.NameTokenFilters(1).Value = 're*';
    setFilter(app, 'pilot, draft', 'all', 'rec', 'exclude');
    setStatusFilter(app, "unsorted", "noprobe");   % its callback takes every filter into the config
    cfgF = app.Config;
    F = cfgF.Project.Filters;
    check(F.Tokens.(tok) == "re*" && F.Tags == "pilot, draft" && F.TagMode == "all" && F.ExcludeTags == "exclude" ...
        && F.Search == "rec" && isequal(F.Status, ["unsorted" "noprobe"]) && startsWith(app.Fig.Name, "*"), ...
        'the filters are part of the config, and mark it unsaved');
    app.applyConfig(EphysPipelineConfig());
    check(all(string({app.NameTokenFilters.Value}) == "(any)") && string(app.TagFilterDropDown.Value) == "(any)" ...
        && app.DatasetSearchField.Value == "" && ~any([app.StatusFilterChecks.Value]), ...
        'a config without filters clears them');
    app.applyConfig(cfgF);
    check(isempty(app.Project) && string(app.NameTokenFilters(1).Value) == "re*" ...
        && string(app.TagFilterDropDown.Value) == "pilot, draft" && app.TagFilterModeDropDown.Value == "all" ...
        && string(app.NotTagFilterDropDown.Value) == "exclude" && app.DatasetSearchField.Value == "rec" ...
        && isequal(string({app.StatusFilterChecks([app.StatusFilterChecks.Value]).UserData}), ["unsorted" "noprobe"]), ...
        'opening a config restores its filters, before any scan');
    app.onScan();
    check(isequal(app.gatherConfig().Project.Filters, F) && contains(app.NameTokenStatusLabel.Text, "showing"), ...
        'the scan keeps them and applies them to the table');
    app.applyConfig(cfg0);
    app.onScan();
    app.selectDataset(1);
end

if S.sec("3e7", "Project tab: stitch recordings")
    app.onScan();
    n0 = app.Project.NumDatasets;
    names7 = ["recS_260105_120000" "recS_260105_121000"];
    for f7 = names7
        mkdir(fullfile(proj, f7));
        writeSyntheticRHD(fullfile(proj, f7, f7 + ".rhd"), ampRaw, digRaw, Fs, spb);
    end
    app.onScan();
    byName = @(nm) find([app.Project.Datasets.Name] == nm);
    select = @(nms) set(app.DatasetsTable, 'Selection', [find(ismember(app.DatasetsTable.Data.Name, nms)), ...
        2 * ones(nnz(ismember(app.DatasetsTable.Data.Name, nms)), 1)]);
    wasCapturing7 = AppDialog.capture(true);
    restoreCapture7 = onCleanup(@() AppDialog.capture(wasCapturing7));   % its own name: replacing 3's would end the capture
    AppDialog.captured(Clear=true);
    stitched = "recS_260105_120000_stitched";
    check(app.Project.NumDatasets == n0 + 2 && isempty(byName(stitched)), 'a scan never stitches: the two recordings are two datasets');
    check(app.StitchButton.Text == "Stitch..." && isequal(app.StitchButton.BackgroundColor, app.ScanButton.BackgroundColor) ...
        && app.DatasetStitchItem.Text == "Stitch recordings..." && app.DatasetUnstitchItem.Text == "Unstitch recording...", ...
        'Stitch... is a primary button; the Dataset menu has it and Unstitch recording...');
    stitchAsked = strings(1, 0);
    select(names7(1));
    app.onStitchRecordings(Confirm=@(m, varargin) stitchAnswer(m, true));
    A = AppDialog.captured(Clear=true);
    check(isempty(stitchAsked) && isscalar(A) && contains(A.Message, "at least two") && app.Project.NumDatasets == n0 + 2, 'one row selected: it asks for two');
    select(names7);
    app.onStitchRecordings(Confirm=@(m, varargin) stitchAnswer(m, false));
    check(isscalar(stitchAsked) && all(contains(stitchAsked, names7)) && contains(stitchAsked, "gap of 00:10:00") ...
        && contains(stitchAsked, "None of the recordings has an ePsych file") && ~isfolder(fullfile(proj, stitched)), ...
        'the dialog lists the recordings, the gap and what to check; Cancel writes nothing');

    T = app.DatasetsTable.Data;
    T.Select = ismember(T.Name, names7(2));
    app.DatasetsTable.Data = T;
    app.onConfigChanged();
    select(names7);
    AppDialog.captured(Clear=true);
    app.onStitchRecordings(Confirm=@(m, varargin) stitchAnswer(m, true));
    i7 = byName(stitched);
    check(isscalar(i7) && app.Project.NumDatasets == n0 + 1 && isempty(byName(names7(1))) && isempty(byName(names7(2))), ...
        'stitched: one dataset in the table in place of the two');
    check(app.SelectedDatasetIdx == i7 && isequal(app.tickedDatasetIndices(), i7) ...
        && isequal(app.Config.Project.Datasets, stitched) && contains(app.StatusBar.Text, "Stitched 2 recordings"), ...
        'it is the active dataset, and ticked as one of its recordings was');
    A = AppDialog.captured(Clear=true);
    check(isempty(A), 'no alert about ticked datasets that are gone');
    d7 = app.Project.Datasets(i7);
    m7 = readJsonFile(d7.manifestFile());
    check(d7.NumSamples == 2 * nSamp && m7.stitch.num_recordings == 2, 'it has the samples of both, and its manifest says so');

    select(stitched);
    app.onStitchRecordings(Confirm=@(m, varargin) stitchAnswer(m, true));   % one stitched dataset selected: undo it
    check(startsWith(stitchAsked(end), "Unstitch " + stitched) && app.Project.NumDatasets == n0 + 2 && isempty(byName(stitched)) ...
        && isequal(sort([app.Project.Datasets(app.tickedDatasetIndices()).Name]), names7), ...
        'unstitched: the recordings are listed, and ticked, again');
    AppDialog.captured(Clear=true);
    app.onUnstitchRecording(byName(names7(1)), Confirm=@(m, varargin) stitchAnswer(m, true));
    check(isscalar(AppDialog.captured(Clear=true)), 'a recording that is not stitched cannot be unstitched');

    % Back to the fixture
    app.onSelectDatasets("none");
    for f7 = [names7 stitched]; rmdir(fullfile(proj, f7), 's'); end
    clear restoreCapture7
    app.onScan();
    app.selectDataset(1);
    check(app.Project.NumDatasets == n0, 'the two recordings removed again');
end

if S.sec("3e5", "Artifacts tab: bad channels matched by hardware channel; Suggest beside a list set by hand")
    % recB beside recA, its third channel (A-002) disabled at acquisition: its
    % rows 1-3 are recA's channels 1, 2 and 4. Removed at the end.
    fB = fullfile(proj, 'recB_260102_120000'); mkdir(fB);
    writeSyntheticRHD(fullfile(fB, 'recB.rhd'), ampRaw([1 2 4], :), digRaw, Fs, spb, AmpNative=["A-000" "A-001" "A-003"]);
    app.onScan();
    nameA = "recA_260101_120000"; nameB = "recB_260102_120000";
    names = [app.Project.Datasets.Name];
    dA = app.Project.Datasets(names == nameA);
    dB = app.Project.Datasets(names == nameB);
    app.onSelectDatasets("all");
    app.selectDataset(find(names == nameA));
    app.ArtBadField.Value = '3,4';
    app.onBadChannelsEdited("ticked");
    said = string(app.StatusBar.Text);
    check(isequal(dB.ChannelNumbers, [0 1 3]) && isequal(dA.BadChannels, [3 4]) && isequal(dB.BadChannels, 3) ...
        && dB.BadChannelsSource == "manual" && contains(said, "2 bad channel(s) set on 2 ticked dataset(s)") ...
        && contains(said, "matched by hardware channel") && contains(said, nameB + " (ch 3)"), ...
        'Apply to ticked: channel 4 is row 3 of a recording without channel 3, and the status bar names the channel it did not record');
    app.selectDataset(find(names == nameB));
    app.ArtBadField.Value = '3';
    app.onBadChannelsEdited("ticked");
    check(isequal(dA.BadChannels, 4) && isequal(dB.BadChannels, 3) && ~contains(app.StatusBar.Text, "Not recorded"), ...
        'and the other way: row 3 of that recording is channel 4 of the full one');

    % Every channel marked by hand (the rule never suggests all of them): Suggest asks first.
    app.selectDataset(find(names == nameA));
    dA.BadChannels = 1:4; dA.BadChannelsSource = "manual";
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onSuggestBadChannels();
    A = AppDialog.captured(Clear=true);
    check(isscalar(A) && A.Title == "Bad channels" && contains(A.Message, "Set by hand: 1-4") ...
        && any(string(A.Options) == "Use the suggestion") ...
        && isequal(dA.BadChannels, 1:4) && dA.BadChannelsSource == "manual", ...
        'Suggest asks before it replaces bad channels set by hand, showing both lists; unanswered, the list stays');
    dA.BadChannels = double.empty(1, 0); dA.BadChannelsSource = "";
    dA.ReferenceExclude = 1:4; dA.ReferenceExcludeSource = "manual";
    app.onSuggestBadChannels();
    A = AppDialog.captured(Clear=true);
    check(isempty(A) && dA.BadChannelsSource == "suggested" && ~isequal(dA.BadChannels, 1:4), ...
        'a list never set takes the suggestion without a question');
    app.onSuggestReferenceExclude();
    A = AppDialog.captured(Clear=true);
    check(isscalar(A) && A.Title == "Left out" && contains(A.Message, "Set by hand: 1-4") ...
        && isequal(dA.ReferenceExclude, 1:4) && dA.ReferenceExcludeSource == "manual", ...
        'the reference''s Suggest asks too');
    AppDialog.capture(capWas);

    % The Probe tab's channel check is the run's (EphysPipeline.probeStatus):
    % a disabled channel, or fewer sites than channels, is no mismatch.
    folderWas = app.ProbeFolderField.Value;
    app.ProbeFolderField.Value = char(root);
    probe2site = fullfile(root, 'two_site.json');
    writeJsonFile(probe2site, struct('chanMap', [0; 1], 'xc', [0; 0], 'yc', [0; 20], 'kcoords', [0; 0], 'n_chan', 2));
    app.refreshProbeList();
    app.selectDataset(find(names == nameB));
    app.selectProbeRow(find(app.ProbePaths == string(probe4), 1));
    said = string(app.ProbeCheckLabel.Text);
    check(startsWith(said, "OK: probe 4 ch") && contains(said, "matched by channel number") ...
        && contains(said, "1 site(s) not recorded"), ...
        'a probe of every channel on a recording with one disabled: OK, matched by channel number');
    app.selectDataset(find(names == nameA));
    dA.ExcludeChannels = 3;
    app.selectProbeRow(find(app.ProbePaths == string(probe2site), 1));
    said = string(app.ProbeCheckLabel.Text);
    check(startsWith(said, "OK: probe 2 ch") && contains(said, "2 channel(s) have no site") ...
        && contains(said, "1 excluded -> 2 sorted"), ...
        'fewer sites than channels is OK, and an excluded channel off the probe takes nothing from the sorted count');
    dA.ExcludeChannels = double.empty(1, 0);
    delete(probe2site);
    app.ProbeFolderField.Value = folderWas;
    app.refreshProbeList();

    % The Probe tab's Exclude channels field goes to the other datasets by hardware channel too.
    app.selectDataset(find(names == nameA));
    app.ExcludeChannelsField.Value = '4';
    app.onApplyExclude("ticked");
    check(isequal(dA.ExcludeChannels, 4) && isequal(dB.ExcludeChannels, 3) ...
        && contains(app.StatusBar.Text, "Excluded 1 channel(s) on 2 ticked dataset(s)") ...
        && contains(app.StatusBar.Text, "matched by hardware channel") && ~contains(app.StatusBar.Text, "Not recorded"), ...
        'Exclude channels, Apply to ticked: channel 4 is row 3 of the recording without channel 3');
    app.ExcludeChannelsField.Value = '2,3';
    app.onApplyExclude("all");
    check(isequal(dA.ExcludeChannels, [2 3]) && isequal(dB.ExcludeChannels, 2) ...
        && contains(app.StatusBar.Text, "not excluded") && contains(app.StatusBar.Text, nameB + " (ch 3)"), ...
        'a channel that recording did not record excludes none of its electrodes, and the status bar names it');
    app.selectDataset(find(names == nameB));
    app.ExcludeChannelsField.Value = '3,9';
    app.onApplyExclude("ticked");
    check(isequal(dB.ExcludeChannels, 3) && isequal(dA.ExcludeChannels, 4) && strcmp(app.ExcludeChannelsField.Value, '3') ...
        && contains(app.StatusBar.Text, "(1 out-of-range entr(y/ies) ignored.)"), ...
        'from that recording, row 3 is channel 4 of the full one; a channel past the active dataset''s own is ignored');

    % Assign to all datasets gives the same lists: here each dataset has the one it would get, so nothing is asked.
    app.selectDataset(find(names == nameA));
    folderWas = app.ProbeFolderField.Value;
    app.ProbeFolderField.Value = char(root);
    app.refreshProbeList();
    app.selectProbeRow(find(app.ProbePaths == string(probe4), 1));
    dA.ProbeFile = ""; dB.ProbeFile = "";
    dA.ExcludeChannels = 4; dB.ExcludeChannels = 3;
    app.syncExcludeField();
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.onAssignProbe("all");
    A = AppDialog.captured(Clear=true);
    check(isempty(A) && dA.ProbeFile == string(probe4) && dB.ProbeFile == string(probe4) ...
        && isequal(dA.ExcludeChannels, 4) && isequal(dB.ExcludeChannels, 3) ...
        && contains(app.StatusBar.Text, "to 2 dataset(s)") && contains(app.StatusBar.Text, "matched by hardware channel"), ...
        'Assign to all datasets excludes the same electrodes on both recordings');
    dB.ExcludeChannels = double.empty(1, 0);
    app.onAssignProbe("all");
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(isscalar(A) && contains(A.Message, "become: 4 (matched by hardware channel") && isempty(dB.ExcludeChannels), ...
        'and its question says the list is matched by hardware channel');
    dA.ProbeFile = ""; dB.ProbeFile = "";
    dA.ExcludeChannels = double.empty(1, 0); dB.ExcludeChannels = double.empty(1, 0);
    app.syncExcludeField();
    app.ProbeFolderField.Value = folderWas;
    app.refreshProbeList();

    % Back to the fixture: no lists, recB gone.
    for dd = [dA dB]
        dd.BadChannels = double.empty(1, 0); dd.BadChannelsSource = "";
        dd.ReferenceExclude = double.empty(1, 0); dd.ReferenceExcludeSource = "";
    end
    app.saveManifests([dA dB]);
    app.onSelectDatasets("none");
    rmdir(fB, 's');
    app.onScan();
    app.selectDataset(1);
    scanned();
    check(app.Project.NumDatasets == 1, 'the second recording removed again');
end

if S.sec("3e1", "Project tab: tags for new datasets")
    app.onScan();   % recA has its manifest: it is not new
    nameA = "recA_260101_120000"; nameC = "recC_260103_120000";
    dsOf = @(name) app.Project.Datasets([app.Project.Datasets.Name] == name);
    typeTags = @(txt) typeAutoTags(app, txt);
    check(~app.AutoTagCheckBox.Value && app.AutoTagField.Value == "" && ~app.Config.Project.AutoTag ...
        && isempty(app.Config.Project.NewDatasetTags) && app.AutoTagCheckBox.Text == "Tag new datasets:", ...
        'Tag new datasets is off and empty by default');

    % Typing: the set is shown tidied, the first tag ticks the checkbox; the config is unsaved.
    typeTags('Pilot, cohort-3');
    check(app.AutoTagField.Value == "cohort-3, pilot" && app.AutoTagCheckBox.Value && app.Config.Project.AutoTag ...
        && isequal(app.Config.Project.NewDatasetTags, ["cohort-3" "pilot"]) && startsWith(string(app.Fig.Name), "* ") ...
        && contains(app.StatusBar.Text, "will be tagged cohort-3, pilot."), ...
        'typed tags are lowercased and sorted, tick Tag new datasets and mark the config unsaved');
    typeTags('cohort-3, bad tag!');
    check(app.AutoTagField.Value == "cohort-3, pilot" && isequal(app.Config.Project.NewDatasetTags, ["cohort-3" "pilot"]), ...
        'an entry that is no tag is refused: the field keeps its last value');
    typeTags(strjoin("t" + (1:13), ","));
    check(app.AutoTagField.Value == "cohort-3, pilot", 'more than 12 tags are refused');

    % A scan tags the recording it finds for the first time, once.
    fC = fullfile(proj, char(nameC)); mkdir(fC);
    writeSyntheticRHD(fullfile(fC, 'recC.rhd'), ampRaw, digRaw, Fs, spb);
    app.onScan();
    check(isequal(dsOf(nameC).Tags, {'cohort-3', 'pilot'}) && isequal(manifestTags(dsOf(nameC)), {'cohort-3', 'pilot'}) ...
        && isempty(dsOf(nameA).Tags) && contains(app.StatusBar.Text, "Tagged 1 new dataset(s) with cohort-3, pilot.") ...
        && any(strcmp(app.TagFilterDropDown.Items, 'cohort-3')), ...
        'Scan tags the new recording (saved in its manifest), not the one scanned before; the status says so');
    dd = dsOf(nameC); dd.Tags = {}; dd.writeManifest();
    app.onScan();
    check(isempty(dsOf(nameC).Tags) && ~contains(app.StatusBar.Text, "Tagged"), ...
        'the next scan finds nothing new: tags taken off do not come back');
    delete(dsOf(nameC).manifestFile());
    app.AutoTagCheckBox.Value = false;
    app.AutoTagCheckBox.ValueChangedFcn(app.AutoTagCheckBox, struct('Value', false));
    app.onScan();
    check(~app.Config.Project.AutoTag && isempty(dsOf(nameC).Tags) && ~contains(app.StatusBar.Text, "Tagged") ...
        && app.AutoTagField.Value == "cohort-3, pilot", 'unticked: a new recording gets no tags, the field keeps them');

    % Choose...: the tag dialog over the field's tags.
    app.AutoTagButton.ButtonPushedFcn(app.AutoTagButton, []);
    dlg = app.TagDialog;
    check(isa(dlg, 'TagDialog') && isvalid(dlg.Fig) && dlg.Mode == "set" && isequal(dlg.Pending, {'cohort-3', 'pilot'}) ...
        && dlg.Ctl.Title.Text == "Tags of new datasets", 'Choose... opens the tag dialog on the tags for new datasets');
    app.onEditTags(1);
    check(app.TagDialog == dlg, 'one tag dialog at a time');
    dlg.removeCurrent('pilot');
    dlg.addTyped('batch-2');
    dlg.ok();
    check(app.AutoTagField.Value == "batch-2, cohort-3" && app.AutoTagCheckBox.Value ...
        && isequal(app.Config.Project.NewDatasetTags, ["batch-2" "cohort-3"]) && app.Config.Project.AutoTag, ...
        'OK puts the chosen set in the field and ticks Tag new datasets');

    % Clearing the field unticks it; ticking it with no tags opens Choose..., Cancel unticks it again.
    typeTags('');
    check(~app.AutoTagCheckBox.Value && ~app.Config.Project.AutoTag && isempty(app.Config.Project.NewDatasetTags), ...
        'clearing the field unticks Tag new datasets');
    app.AutoTagCheckBox.Value = true;
    app.AutoTagCheckBox.ValueChangedFcn(app.AutoTagCheckBox, struct('Value', true));
    dlg = app.TagDialog;
    check(isvalid(dlg.Fig) && isempty(dlg.Pending), 'ticking with no tags opens the tag dialog');
    dlg.cancel();
    check(~app.AutoTagCheckBox.Value && ~app.Config.Project.AutoTag, 'canceled: unticked again');

    % The config carries them (per project): applying a Project section shows them.
    P = app.Config.Project; P.AutoTag = true; P.NewDatasetTags = ["Pilot" "ok"];
    app.applyProjectSection(P);
    check(app.AutoTagCheckBox.Value && app.AutoTagField.Value == "ok, pilot", 'a config''s tags for new datasets show beside Scan');

    % Back to the fixture: one dataset, Tag new datasets off.
    app.applyProjectSection(app.Config.Project);   % the working config: off, none
    app.onConfigChanged();
    rmdir(fC, 's');
    app.onScan();
    check(app.Project.NumDatasets == 1 && ~app.Config.Project.AutoTag && app.AutoTagField.Value == "", ...
        'the third recording removed again, Tag new datasets off');
end

if S.sec("3b1", "Project tab: source settings (Open Ephys, TDT)")
    app.selectDataset(1);
    check(app.SourcePanel.Title == "Source settings: Intan" && app.SourceNoteLabel.Visible == "on" ...
        && app.SourceOEGrid.Visible == "off" && app.SourceTDTGrid.Visible == "off" ...
        && contains(app.SourceNoteLabel.Text, "no source settings"), ...
        'an Intan dataset is active: the Source settings panel says Intan has none');
    check(app.Config.Acquisition.OpenEphys.Recordings == "concatenate" && string(app.OERecordingsDropDown.Value) == "concatenate", ...
        'Open Ephys sessions are joined by default');
    app.OERecordingsDropDown.Value = 'separate';
    app.OERecordNodeField.Value = '104';
    app.OEStreamField.Value = 'Rhythm Data';
    app.onAcquisitionChanged();
    A = app.Config.Acquisition.OpenEphys;
    check(A.Recordings == "separate" && A.RecordNode == "104" && A.Stream == "Rhythm Data" ...
        && isequaln(app.Project.ReaderOptions, app.Config.Acquisition) && isequaln(app.Project.Datasets(1).ReaderOptions, app.Config.Acquisition), ...
        'the Open Ephys options are saved in Acquisition and a rescan pushes them to the project and datasets');
    app.applyAcquisitionSection(cfg.Acquisition);
    app.onAcquisitionChanged();
    check(app.Config.Acquisition.OpenEphys.Recordings == "concatenate" && app.OERecordNodeField.Value == "" ...
        && isequaln(app.Project.ReaderOptions, cfg.Acquisition), 'applying the section restores the defaults');
    app.Config.Acquisition.OpenEphys.RecordNode = "node";
    app.syncTabStrip();
    check(contains(tabTip(app, app.TabProject), "RecordNode"), 'an invalid Open Ephys option shows on the Project tab''s button');
    app.Config.Acquisition = cfg.Acquisition;
    app.syncTabStrip();
    check(string(app.TDTStreamDropDown.Value) == "automatic" && app.TDTGainField.Value == "", ...
        'the TDT options are automatic by default');
    app.TDTStreamDropDown.Value = 'Wav1';
    app.TDTGainField.Value = '0.5';
    app.onAcquisitionChanged();
    check(app.Config.Acquisition.TDT.Stream == "Wav1" && app.Config.Acquisition.TDT.GainToMicrovolts == 0.5 ...
        && isequaln(app.Project.Datasets(1).ReaderOptions, app.Config.Acquisition), ...
        'the TDT stream and gain are saved in Acquisition.TDT and pushed to the datasets');
    app.TDTGainField.Value = 'abc';
    app.onAcquisitionChanged();
    check(app.Config.Acquisition.TDT.GainToMicrovolts == 0.5, 'a TDT gain that is not a number is refused');
    app.TDTGainField.Value = '0,25';
    app.onAcquisitionChanged();
    check(app.Config.Acquisition.TDT.GainToMicrovolts == 0.5, 'a TDT gain typed with a comma is refused, not read as 25');
    app.applyAcquisitionSection(cfg.Acquisition);
    app.onAcquisitionChanged();
    check(app.Config.Acquisition.TDT.Stream == "" && isnan(app.Config.Acquisition.TDT.GainToMicrovolts) ...
        && string(app.TDTStreamDropDown.Value) == "automatic" && app.TDTGainField.Value == "", ...
        'applying the section restores the TDT defaults');
end

if S.sec("3b", "Trials tab: load, cut, approve, polarity")
    app.selectDataset(1);
    app.setTrialsLineItems("din0", "din0");
    app.onTrialsSettingsChanged();
    check(app.Config.Behavior.TrialLine == "din0" && startsWith(app.Fig.Name, "*"), 'the trial line is a config setting');
    app.onTrialsLoad("recorded");
    dT = app.currentDataset();
    TT = app.TrialsTable.Data;
    check(~isempty(app.TrialsPairing) && height(TT) == 1 && TT{1, 3} == 1 && TT{1, 6} == 50 ...
        && height(app.TrialsLinesTable.Data) == 1 && strcmp(app.TrialsApproveButton.Enable, 'on'), ...
        'Load pairs the single trial with the din0 interval (onset row 50)');
    check(isequal(app.TrialsCutSpinners(1, 1).Limits, [0 1]) && strcmp(app.TrialsCutSpinners(2, 2).Enable, 'on') ...
        && app.TrialsCutIntervalsLabel.Text == "din0 intervals", 'the cut spinners are limited to the trial / interval counts');
    check(app.TrialsAxes.InteractionOptions.LimitsDimensions == "x", 'the lines plot zooms and pans horizontally only');
    keptPairing = app.TrialsPairing;
    app.TrialsPairing = dT.pairTrials(Events=app.namedTrialsEvents(), Warn=false, ...
        Cuts=struct('trials', [0 0], 'intervals', [0 0], 'drop', 1));
    app.refreshTrialsPlot();
    droppedBar = findobj(app.TrialsAxes, "Type", "line", "DisplayName", "dropped");
    check(isscalar(droppedBar) && isempty(findobj(app.TrialsAxes, "Type", "line", "DisplayName", "unpaired")), ...
        'an interval dropped from the middle is drawn as dropped, not as unpaired');
    app.TrialsPairing = keptPairing;
    app.refreshTrialsPlot();
    check(all(app.TrialsTable.ColumnSortable) && app.TrialsTable.ColumnRearrangeable == "on", 'the trials table sorts and rearranges');
    cm = app.TrialsTable.ContextMenu;
    app.onTrialsTableMenu(cm, struct('InteractionInformation', struct('Column', [])));
    sub = findobj(cm.Children, 'flat', 'Text', 'Parameter columns');
    check(isscalar(sub) && isequal(flip(string({sub.Children.Text})), ["computerTimestamp" "isTest" "ToneLevel"]) ...
        && ~any(logical([sub.Children.Checked])) && isscalar(findobj(cm.Children, 'flat', 'Text', 'Reset column order')), ...
        'the table menu lists the session parameters (not TrialIndex) alphabetically, ignoring case, unticked');
    item = findobj(cm.Children, 'flat', '-regexp', 'Text', '^Clear sort');
    check(isscalar(item) && item.Enable == "off" && item.Separator == "off" && isequal(cm.Children(1), item), ...
        'the menu ends with Clear sort, beside Reset column order, off while the table keeps no sort');
    for p = ["ToneLevel" "isTest"]
        item = findobj(sub, 'Text', p);
        item.MenuSelectedFcn(item, []);
        app.onTrialsTableMenu(cm, struct('InteractionInformation', struct('Column', [])));   % as the next right-click would
        sub = findobj(cm.Children, 'flat', 'Text', 'Parameter columns');
    end
    TT = app.TrialsTable.Data;
    vars = string(TT.Properties.VariableNames);
    check(isequal(app.TrialsParamColumns, ["ToneLevel" "isTest"]) && isequal(vars(8:11), ["Flag" "Param_ToneLevel" "Param_isTest" "OtherLines"]) ...
        && isequal(reshape(string(app.TrialsTable.ColumnName(9:10)), 1, []), ["ToneLevel" "isTest"]) && TT.Param_ToneLevel == 60 && TT.Param_isTest == false ...
        && all(logical(findobj(sub, 'Text', 'ToneLevel').Checked)), 'ticked parameters become columns after Flag, in the order added');
    app.TrialsTable.DisplayColumnOrder = [10, 1:9, 11];   % as if isTest were dragged to the front
    check(isequal(app.trialsColumnOrder(), vars([10, 1:9, 11])), 'the dragged order is read back before a refresh');
    kTone = find(vars == "Param_ToneLevel");
    app.onTrialsTableMenu(cm, struct('InteractionInformation', struct('Column', kTone)));
    item = findobj(cm.Children, 'flat', 'Text', 'Remove "ToneLevel"');
    check(isscalar(item), 'right-clicking a parameter column offers to remove it');
    item.MenuSelectedFcn(item, []);
    TT = app.TrialsTable.Data;
    check(isequal(app.TrialsParamColumns, "isTest") && string(TT.Properties.VariableNames{1}) == "Param_isTest" ...
        && ~ismember("Param_ToneLevel", TT.Properties.VariableNames) && isempty(app.TrialsTable.DisplayColumnOrder) ...
        && isequal(app.TrialsColumnOrder, ["Param_isTest", vars(1:8), "Param_ToneLevel", "OtherLines"]), ...
        'removing a column keeps the dragged order and remembers where the removed column was');
    app.TrialsParamColumns = ["isTest" "ToneLevel" "Response"];   % Response: chosen for another dataset
    app.refreshTrialsTable();
    TT = app.TrialsTable.Data;
    app.onTrialsTableMenu(cm, struct('InteractionInformation', struct('Column', [])));
    sub = findobj(cm.Children, 'flat', 'Text', 'Parameter columns');
    item = findobj(sub, 'Text', 'Response (not in these trials)');
    check(isequal(string(TT.Properties.VariableNames), ["Param_isTest", vars(1:8), "Param_ToneLevel", "OtherLines"]) ...
        && isscalar(item) && logical(item.Checked), 'a re-added column returns to its place; a parameter the session lacks is listed, not shown');
    item.MenuSelectedFcn(item, []);
    check(isequal(app.TrialsParamColumns, ["isTest" "ToneLevel"]), 'and can be unticked');
    app.TrialsSession.Pos = [1 2];
    app.TrialsSession.Note = {'abc'};
    app.TrialsSession.Maybe = {[]};
    app.TrialsParamColumns = ["Pos" "Note" "Maybe"];
    app.refreshTrialsTable();
    TT = app.TrialsTable.Data;
    check(TT.Param_Pos == "1 2" && TT.Param_Note == "abc" && isnan(TT.Param_Maybe), ...
        'multi-column and cell parameters are shown as text, empty numbers as NaN');
    app.savePreferences();
    check(isequal(string(AppPrefs.getpref(g, 'TrialsParamColumns')), ["Pos" "Note" "Maybe"]) ...
        && isequal(string(AppPrefs.getpref(g, 'TrialsColumnOrder')), app.TrialsColumnOrder), 'the columns and their order are preferences');
    app.TrialsTable.DisplayColumnOrder = [2 1 3:width(TT)];
    app.onTrialsTableMenu(cm, struct('InteractionInformation', struct('Column', [])));
    item = findobj(cm.Children, 'flat', 'Text', 'Reset column order');
    item.MenuSelectedFcn(item, []);
    TT = app.TrialsTable.Data;
    check(string(TT.Properties.VariableNames{1}) == "Trial" && isempty(app.TrialsTable.DisplayColumnOrder) ...
        && isequal(app.TrialsColumnOrder, string(TT.Properties.VariableNames)), 'Reset column order restores the natural order');
    app.TrialsParamColumns = string.empty(1, 0);
    app.refreshTrialsTable();
    app.TrialsCutSpinners(1, 1).Value = 1;
    app.onTrialsCutsChanged();
    check(isequal(app.TrialsPairing.cutTrials, [1 0]) && isnan(app.TrialsPairing.interval(1)) && app.TrialsPairing.countMismatch ...
        && contains(app.TrialsSummaryLabel.Text, "WARNING"), 'cutting the only trial leaves the interval unpaired and warns about the mismatch');
    app.TrialsCutSpinners(1, 2).Value = 1;
    app.onTrialsCutsChanged();
    check(isequal(app.TrialsPairing.cutTrials, [1 0]) && app.TrialsCutSpinners(1, 2).Value == 0, ...
        'cuts beyond the trial count are refused and the spinners put back');
    app.onTrialsLoad("none");
    check(isequal(app.TrialsPairing.cutTrials, [0 0]) && app.TrialsCutSpinners(1, 1).Value == 0 && ~app.TrialsPairing.countMismatch, ...
        'Reset cuts pairs everything in order again');
    app.onTrialsApprove("approved");
    mT = readJsonFile(dT.manifestFile());
    check(strcmp(mT.behavior.pairing.status, 'approved') && contains(app.DatasetsTable.Data.Behavior(1), "pairing approved"), ...
        'Approve saves the pairing in the manifest and the table shows it');
    app.onTrialsDerivedEvents();
    dlgD = app.TrialsDerivedDialog;
    check(isvalid(dlgD) && isempty(dlgD.Defs) && startsWith(app.TrialsDerivedLabel.Text, "None"), ...
        'Derived events... opens its window, with none defined yet');
    dlgD.add();
    dlgD.edit("Name", "Loud");
    dlgD.edit("Conditions", "ToneLevel >= 60");
    check(isscalar(app.Config.Behavior.DerivedEvents) && app.Config.Behavior.DerivedEvents.Name == "Loud" ...
        && app.Config.Behavior.DerivedEvents.Conditions == "ToneLevel >= 60" && dlgD.Results(1).nIntervals == 1 ...
        && app.TrialsDerivedLabel.Text == "Loud (1)" && any(contains(string(app.TrialsAxes.YTickLabel), "Loud (derived)")), ...
        'an edit goes into the config at once; the window, the line beside the button and the plot count it on the loaded pairing');
    dlgD.edit("Conditions", "Nope > 1");
    check(dlgD.Results(1).message ~= "" && contains(app.TrialsDerivedLabel.Text, "cannot be made here"), ...
        'a condition on a parameter the trials lack says so');
    app.onTrialsDerivedEvents();
    check(app.TrialsDerivedDialog == dlgD, 'the button brings the open window back rather than opening another');
    dlgD.remove();
    check(isempty(app.Config.Behavior.DerivedEvents) && ~any(contains(string(app.TrialsAxes.YTickLabel), "(derived)")), ...
        'removing it takes it out of the config and the plot');
    delete(dlgD);
    app.TrialsLinesTable.Data.Inverted(1) = true;
    app.onTrialsSettingsChanged();
    check(isequal(app.Config.Signals.InvertedLines, "din0") && app.TrialsPairing.stale ...
        && app.TrialsPairing.status == "unreviewed" && app.TrialsPairing.onsetSample(1) == 1, ...
        'inverting the line makes the approved pairing stale (onset = falling edge)');
    FsT = app.TrialsEvents.Fs;
    hBars = findall(app.TrialsAxes, "Tag", "events:din0");
    xBars = [hBars.XData];
    barRows = sortrows(round(reshape(xBars(~isnan(xBars)), 2, []).' * FsT));
    hiRows = round(app.namedTrialsEvents().events.din0 * FsT);
    check(isequal(barRows, round(app.TrialsPairing.events.din0 * FsT)) && all(ismember(hiRows(:, 2) + 1, barRows(:, 1))) ...
        && all(ismember(hiRows(:, 1) - 1, barRows(:, 2))) && all(strcmp({hBars.Marker}, 'none')) ...
        && any(contains(string(app.TrialsAxes.YTickLabel), "din0 (inverted)")), ...
        'inverted, the plot draws din0 as unmarked bars from each falling edge to the next rising edge');
    hEdges = findall(app.TrialsAxes, "Tag", "trialEdges");
    check(isscalar(hEdges) && hEdges.Visible == "on" && isequal(unique(round(hEdges.XData(~isnan(hEdges.XData)) * FsT)), ...
        unique(round(app.TrialsPairing.intervals(:) * FsT)).'), ...
        'dotted lines mark every trial-line onset and offset, and a refresh replaces the previous plot (hidden objects too)');
    app.TrialsEdgesMenu.MenuSelectedFcn(app.TrialsEdgesMenu, []);
    app.onTrialsSettingsChanged();
    hEdges = findall(app.TrialsAxes, "Tag", "trialEdges");
    check(isscalar(hEdges) && hEdges.Visible == "off" && app.TrialsEdgesMenu.Checked == "off", ...
        'the plot''s context menu hides the onset / offset lines, and they stay hidden when the plot is redrawn');
    app.TrialsEdgesMenu.MenuSelectedFcn(app.TrialsEdgesMenu, []);
    check(app.TrialsAxes.XGrid == "off", 'no grid lines by default');
    app.TrialsGridMenu.MenuSelectedFcn(app.TrialsGridMenu, []);
    check(hEdges.Visible == "on" && app.TrialsAxes.XGrid == "on" && app.TrialsAxes.YGrid == "on" && app.TrialsGridMenu.Checked == "on", ...
        'the context menu shows the onset / offset lines again and toggles the grid lines');
    app.TrialsGridMenu.MenuSelectedFcn(app.TrialsGridMenu, []);
    app.onTrialsPlotMenu();
    labelItems = flip(string({app.TrialsLabelsMenu.Children.Text}));
    sessionVars = string(app.TrialsSession.Properties.VariableNames);
    [~, iAlpha] = sort(lower(sessionVars));
    check(isequal(labelItems, sessionVars(iAlpha)) && ismember("TrialIndex", labelItems) ...
        && ~any(logical([app.TrialsLabelsMenu.Children.Checked])) && isempty(findall(app.TrialsAxes, "Tag", "trialLabels")), ...
        'the plot menu lists every session parameter for trial labels (TrialIndex too), none shown by default');
    item = findobj(app.TrialsLabelsMenu, 'Text', 'ToneLevel');
    item.MenuSelectedFcn(item, []);
    hLab = findall(app.TrialsAxes, "Tag", "trialLabels");
    check(isequal(app.TrialsLabelParams, "ToneLevel") && isscalar(hLab) && string(hLab.String) == "60" ...
        && hLab.Position(1) == app.TrialsPairing.onset(1) && hLab.Position(2) > 1 && app.TrialsAxes.YLim(2) > hLab.Position(2) ...
        && isscalar(findall(app.TrialsAxes, "Tag", "trialEdges")), ...
        'ticking a parameter writes each paired trial''s value above the trial line at its onset');
    app.onTrialsPlotMenu();
    item = findobj(app.TrialsLabelsMenu, 'Text', 'isTest');
    item.MenuSelectedFcn(item, []);
    hLab = findall(app.TrialsAxes, "Tag", "trialLabels");
    check(isscalar(hLab) && string(hLab.String) == "ToneLevel=60, isTest=false" && contains(string(app.TrialsAxes.Title.String), "labels: ToneLevel, isTest"), ...
        'several parameters are written name=value in the order ticked, and the title names them');
    app.TrialsLabelParams = ["ToneLevel" "Response"];   % Response: chosen for another dataset
    app.refreshTrialsPlot();
    app.onTrialsPlotMenu();
    item = findobj(app.TrialsLabelsMenu, 'Text', 'Response (not in these trials)');
    hLab = findall(app.TrialsAxes, "Tag", "trialLabels");
    check(isscalar(item) && logical(item.Checked) && string(hLab.String) == "60", ...
        'a label parameter the session lacks is listed, not written');
    app.savePreferences();
    check(isequal(string(AppPrefs.getpref(g, 'TrialsLabelParams')), ["ToneLevel" "Response"]), 'the label parameters are a preference');
    item = findobj(app.TrialsLabelsMenu, 'Text', 'No labels');
    item.MenuSelectedFcn(item, []);
    check(isempty(app.TrialsLabelParams) && isempty(findall(app.TrialsAxes, "Tag", "trialLabels")) && app.TrialsAxes.YLim(2) == 1.6, ...
        'No labels removes them and the head room');
    g3 = app.gatherConfig();
    check(isequal(g3.Signals.InvertedLines, "din0") && isequal(EphysPipelineConfig.signalOptions(g3.Signals).invertedLines, "din0"), ...
        'the polarity reaches the Signals options');
    app.TrialsLinesTable.Data.Inverted(1) = false;
    app.onTrialsSettingsChanged();
    check(isempty(app.Config.Signals.InvertedLines) && app.TrialsPairing.recorded && app.TrialsPairing.status == "approved", ...
        'restoring the polarity brings the approved pairing back');
    L0 = app.TrialsLinesTable.Data;
    E0 = app.TrialsEvents;
    check(isequal(string(L0.Properties.VariableNames), ["Native" "Name" "Intervals" "Inverted"]) && L0.Native(1) == "DIN-00" ...
        && L0.Name(1) == "din0", 'the lines table shows each line''s native name and its name');
    app.TrialsLinesTable.Data.Name(1) = "Trial";
    app.onTrialsLinesEdited(struct('Indices', [1 2], 'PreviousData', "din0", 'NewData', "Trial"));
    check(isequal(app.Config.Signals.LineNames, "DIN-00=Trial") && app.Config.Behavior.TrialLine == "Trial" ...
        && string(app.TrialsLineDropDown.Value) == "Trial" && ~isempty(app.TrialsPairing) && app.TrialsPairing.nPaired == 1 ...
        && isequal(app.TrialsEvents, E0) && isfield(app.TrialsPairing.events, 'Trial'), ...
        'renaming a line writes Signals.LineNames, the trial line follows, and it re-pairs without reading the recording');
    app.TrialsLinesTable.Data.Name(1) = "1bad";
    app.onTrialsLinesEdited(struct('Indices', [1 2], 'PreviousData', "Trial", 'NewData', "1bad"));
    check(app.TrialsLinesTable.Data.Name(1) == "Trial" && isequal(app.Config.Signals.LineNames, "DIN-00=Trial"), ...
        'an invalid name is refused and put back');
    app.TrialsLinesTable.Data.Name(1) = "";
    app.onTrialsLinesEdited(struct('Indices', [1 2], 'PreviousData', "Trial", 'NewData', ""));
    check(isempty(app.Config.Signals.LineNames) && app.Config.Behavior.TrialLine == "din0" ...
        && app.TrialsLinesTable.Data.Name(1) == "din0", 'a blank name goes back to the default name and drops the entry');
    app.ConvLabelFieldDropDown.Value = 'native';
    app.onConvertControlsChanged();
    check(isempty(app.Config.Signals.LineNames) && app.TrialsLinesTable.Data.Name(1) == "DIN-00", ...
        'switching Label field to native renames no line (no LineNames entry) and the lines table shows the native names');
    app.ConvLabelFieldDropDown.Value = 'custom';
    app.onConvertControlsChanged();
    check(isempty(app.Config.Signals.LineNames) && app.TrialsLinesTable.Data.Name(1) == "din0", 'and back to the custom names');

    vE = matlab.lang.makeValidName("epsych_" + dT.Name);
    vB = matlab.lang.makeValidName("behavior_" + dT.Name);
    evalin('base', "clear " + vE + " " + vB);
    behT = fullfile(dT.outputFolder(), dT.Name + "_behavior.mat");
    if ~isfile(behT)
        app.onTrialsToWorkspace("behavior");
        check(~evalin('base', "exist('" + vB + "', 'var')"), 'Behavior to workspace assigns nothing before <name>_behavior.mat exists');
    end
    app.onTrialsWriteBehavior();
    BT = load(behT);
    check(BT.behavior.trials.TrialOnsetSample(1) == 50 && BT.behavior.pairing.status == "approved", 'Write behavior .mat carries the pairing');
    app.onTrialsToWorkspace("epsych");
    E = evalin('base', vE);
    check(isequal(E, load(dT.BehaviorFile)) && contains(app.StatusBar.Text, vE), ...
        'Trial source to workspace puts the Epsych2 session file as saved in the base workspace and names the variable');
    app.onTrialsToWorkspace("behavior");
    BW = evalin('base', vB);
    check(isequal(BW, BT.behavior) && contains(app.StatusBar.Text, vB), ...
        'Behavior to workspace puts the behavior struct of <name>_behavior.mat in the base workspace and names the variable');
    evalin('base', "clear " + vE + " " + vB);
end

if S.sec("3b2", "Trials tab: prefetch the ticked datasets, auto approve")
    evFile = fullfile(dT.outputFolder(), dT.Name + "_events.mat");
    check(isfile(evFile) && string(app.TrialsPrefetchButton.Text) == "Prefetch ticked" ...
        && ~app.TrialsAutoApproveCheckBox.Value && ~app.Config.Behavior.AutoApprove, ...
        'Load cached the lines; the Prefetch button is there and Auto approve is off by default');
    delete(evFile);
    dT.setTrialPairing([]);
    app.clearTrialsView();
    ticked0 = app.tickedDatasetIndices();
    app.onSelectDatasets("all");
    app.onTrialsPrefetch();
    check(isfile(evFile) && contains(app.StatusBar.Text, "1 read, 0 already cached") && isempty(dT.TrialPairing), ...
        'Prefetch reads and caches the lines of the ticked dataset, and pairs nothing without Auto approve');
    app.onTrialsPrefetch();
    check(contains(app.StatusBar.Text, "0 read, 1 already cached"), 'a second Prefetch finds the lines cached');
    app.onTrialsLoad("recorded");
    check(app.TrialsEvents.source == "cache" && app.TrialsPairing.status == "unreviewed" && ~app.TrialsPairing.recorded, ...
        'Load takes the prefetched lines from the cache');
    app.TrialsAutoApproveCheckBox.Value = true;
    app.onTrialsSettingsChanged();
    mT = readJsonFile(dT.manifestFile());
    check(app.Config.Behavior.AutoApprove && app.TrialsPairing.status == "approved" && app.TrialsPairing.autoApproved ...
        && contains(app.TrialsSummaryLabel.Text, "APPROVED automatically") && mT.behavior.pairing.auto_approved ...
        && contains(app.DatasetsTable.Data.Behavior(1), "pairing approved (auto)"), ...
        'ticking Auto approve approves the shown pairing (its counts match) and marks it automatic');
    BT = load(behT);
    check(BT.behavior.pairing.status == "approved" && BT.behavior.pairing.autoApproved, ...
        'the automatic approval reaches the existing <name>_behavior.mat');
    dT.setTrialPairing([]);
    app.clearTrialsView();
    app.onTrialsPrefetch();
    check(dT.TrialPairing.status == "approved" && dT.TrialPairing.auto_approved ...
        && contains(app.StatusBar.Text, "1 approved automatically, 0 already approved, 0 need review"), ...
        'with Auto approve, Prefetch also approves each ticked pairing whose counts match');
    app.onTrialsLoad("recorded");
    app.onTrialsApprove("approved");
    check(~dT.TrialPairing.auto_approved && app.TrialsPairing.status == "approved" && ~app.TrialsPairing.autoApproved ...
        && ~contains(app.TrialsSummaryLabel.Text, "automatically"), 'approving by hand replaces the automatic approval');
    BT = load(behT);
    check(BT.behavior.pairing.status == "approved" && ~BT.behavior.pairing.autoApproved && contains(app.StatusBar.Text, "rewrote"), ...
        'approving by hand rewrites <name>_behavior.mat and says so');
    app.TrialsAutoApproveCheckBox.Value = false;
    app.onTrialsSettingsChanged();
    if isempty(ticked0); app.onSelectDatasets("none"); end
end

if S.sec("3b3", "Trials tab: Approve, next")
    % A second recording with the same session, so there is a next pairing to
    % review; removed at the end.
    app.setTrialsLineItems("din0", "din0");
    app.onTrialsSettingsChanged();
    fN = fullfile(proj, 'recN_260102_120000'); mkdir(fN);
    writeSyntheticRHD(fullfile(fN, 'recN.rhd'), ampRaw, digRaw, Fs, spb);
    app.onScan();
    app.onSelectDatasets("none");   % the Dataset box lists every dataset
    names = [app.Project.Datasets.Name];
    iA = find(names == "recA_260101_120000"); iN = find(names == "recN_260102_120000");
    dA = app.Project.Datasets(iA); dN = app.Project.Datasets(iN);
    dN.BehaviorFile = behFile; dN.writeManifest();
    dA.setTrialPairing([]); dN.setTrialPairing([]);
    app.selectDataset(iN);
    app.clearTrialsView();
    check(strcmp(app.TrialsApproveNextButton.Enable, 'off'), 'Approve, next is off while no pairing is shown');
    app.onTrialsLoad("recorded");
    check(strcmp(app.TrialsApproveNextButton.Enable, 'on') && app.TrialsApproveNextButton.Text == "Approve, next", ...
        'Approve, next is on once a pairing is shown');
    app.onTrialsApproveNext();
    check(dN.TrialPairing.status == "approved" && app.currentDataset() == dA && app.TrialsEventsIdx == iA ...
        && ~isempty(app.TrialsPairing) && ~app.TrialsPairing.recorded ...
        && contains(app.StatusBar.Text, "approved recN_260102_120000; loaded recA_260101_120000 (0 more"), ...
        'Approve, next approves the shown pairing, then loads the next dataset to review, wrapping around to the first');
    app.onTrialsApproveNext();
    check(dA.TrialPairing.status == "approved" && app.currentDataset() == dA && app.TrialsPairing.status == "approved" ...
        && contains(app.StatusBar.Text, "No other dataset"), 'with none left to review, it approves and stays');
    rmdir(fN, 's');
    app.onScan();
    app.selectDataset(1);
    check(app.Project.NumDatasets == 1, 'the second recording removed again');

    % Another Epsych2 session, or none, empties the tab: the pairing shown was
    % made for the session before. A stand-in uigetfile gives the file to pick.
    dB = app.currentDataset();
    dB.BehaviorFile = behFile;
    behFile2 = fullfile(root, 'recA_session2.mat');   % another session of the same number of trials
    copyfile(behFile, behFile2);
    pickDir = fullfile(root, 'pick_stub'); mkdir(pickDir);
    writelines(["function [f, p] = uigetfile(varargin)"; "[p, n, e] = fileparts(getappdata(groot, 'testPickedFile'));"
        "f = [n e];"; "end"], fullfile(pickDir, 'uigetfile.m'));
    realPick = which('uigetfile');
    addpath(pickDir);
    pickCleanup = onCleanup(@() rmpath(pickDir));
    stubbed = ~strcmpi(which('uigetfile'), realPick);   % else the real dialog would wait for an answer
    check(stubbed, 'the stand-in uigetfile is on the path');
    if stubbed
        app.onTrialsLoad("recorded");
        setappdata(groot, 'testPickedFile', char(behFile));
        app.onAssociateBehavior();
        check(~isempty(app.TrialsPairing) && dB.BehaviorFile == string(behFile), ...
            'associating the session the dataset has already keeps the pairing shown');
        setappdata(groot, 'testPickedFile', char(behFile2));
        app.onAssociateBehavior();
        check(dB.BehaviorFile == string(behFile2) && isempty(app.TrialsPairing) && isempty(app.TrialsSession) ...
            && strcmp(app.TrialsApproveButton.Enable, 'off') && contains(app.TrialsSummaryLabel.Text, "Press Load") ...
            && contains(app.StatusBar.Text, "associated recA_session2.mat"), ...
            'associating another session empties the Trials tab: the old pairing can be neither approved nor written');
        rmappdata(groot, 'testPickedFile');
    end
    delete(pickCleanup);
    app.onTrialsLoad("recorded");
    hadPairing = ~isempty(app.TrialsPairing);
    app.onClearBehavior();
    check(hadPairing && dB.BehaviorFile == "" && isempty(app.TrialsPairing) && isempty(app.TrialsSession) ...
        && strcmp(app.TrialsApproveButton.Enable, 'off') && contains(app.StatusBar.Text, "association cleared"), ...
        'Clear empties the Trials tab too');
    dB.BehaviorFile = behFile; dB.writeManifest();   % as the fixture made it
    app.refreshDatasetsTable();

    % A run's Behavior step: a session kept keeps the pairing shown, one matched again empties the tab.
    searchDir = fullfile(root, 'rematch'); mkdir(searchDir);
    copyfile(behFile, fullfile(searchDir, 'recA_260101_120000.mat'));   % the recording's name: matched by prefix
    tabWas = app.Tabs.SelectedTab;
    behWas = {app.BehSearchDirsField.Value, app.BehSearchCheckBox.Value, app.BehOverwriteCheckBox.Value, ...
        app.BehWriteFileCheckBox.Value, app.TrialsPairCheckBox.Value};
    app.BehSearchDirsField.Value = char(searchDir);
    app.BehSearchCheckBox.Value = true; app.BehOverwriteCheckBox.Value = false;
    app.BehWriteFileCheckBox.Value = false; app.TrialsPairCheckBox.Value = false;   % match only
    app.onConfigChanged();
    app.onTrialsLoad("recorded");
    app.runPipeline(Steps="behavior", Confirm=false);
    keptShown = ~isempty(app.TrialsPairing) && dB.BehaviorFile == string(behFile);
    app.BehOverwriteCheckBox.Value = true;
    app.onConfigChanged();
    app.runPipeline(Steps="behavior", Confirm=false);
    check(keptShown && endsWith(dB.BehaviorFile, "recA_260101_120000.mat") && isempty(app.TrialsPairing) ...
        && isempty(app.TrialsSession) && strcmp(app.TrialsApproveButton.Enable, 'off'), ...
        'a run that matches the dataset to another session empties the Trials tab; one that keeps the session does not');
    [app.BehSearchDirsField.Value, app.BehSearchCheckBox.Value, app.BehOverwriteCheckBox.Value, ...
        app.BehWriteFileCheckBox.Value, app.TrialsPairCheckBox.Value] = behWas{:};
    app.onConfigChanged();
    app.selectTab(tabWas);
    dB.BehaviorFile = behFile; dB.writeManifest();

    % A manifest that cannot be written: the pairing is not said to be saved.
    dB.setTrialPairing([]);
    app.onTrialsLoad("recorded");
    manifestB = dB.manifestFile();
    manifestAside = fullfile(root, 'manifest_aside.json');
    copyfile(manifestB, manifestAside);
    writelines("not json", manifestB);
    okBad = app.onTrialsApprove("approved");
    saidBad = string(app.StatusBar.Text);
    shownBad = app.TrialsPairing;
    copyfile(manifestAside, manifestB);
    okGood = app.onTrialsApprove("approved");
    check(~okBad && contains(saidBad, "not written") && ~contains(saidBad, "saved as") ...
        && ~shownBad.recorded && shownBad.status == "unreviewed" ...
        && okGood && app.TrialsPairing.recorded && contains(app.StatusBar.Text, "saved as approved"), ...
        'Approve with a manifest that cannot be written says so and returns false; once it can be, Approve saves the pairing');
    app.clearTrialsView();
    app.refreshDatasetsTable();
end

if S.sec("3c", "Sorting tab: optimize for probe, reset to defaults")
    detailView();
    dS = app.currentDataset();
    app.onOptimizeKS4ForProbe();
    check(app.Config.Sorting.KS4.nblocks == 3 && strcmp(app.ParamControls.dmin.Value, '12'), ...
        'without a probe (the dataset''s or the default) nothing is loaded');
    probeFile = fullfile(root, 'square4.json');
    writeJsonFile(probeFile, struct('chanMap', (0:3).', 'xc', [0; 25; 0; 25], 'yc', [0; 0; 25; 25], 'kcoords', zeros(4, 1)));
    paramsFile = EphysPipelineConfig.ks4ParamsFile(probeFile);
    dS.ProbeFile = probeFile;
    app.onOptimizeKS4ForProbe("cancel");
    check(~isfile(paramsFile) && app.Config.Sorting.KS4.nblocks == 3, ...
        'a probe without a parameter file: canceling the offer writes and changes nothing');
    K0 = app.Config.Sorting.KS4;
    app.onOptimizeKS4ForProbe("generate");
    P = readJsonFile(paramsFile);
    check(isfile(paramsFile) && isequal(string(fieldnames(P.KS4)).', EphysPipelineConfig.KS4ProbeParams) ...
        && P.KS4.nblocks == 3 && P.KS4.dmin == 12 && isequaln(app.Config.Sorting.KS4, K0) ...
        && any(contains(string(app.KSLogArea.Value), "square4.ks4.json")), ...
        'the current-parameters option saves the current probe-dependent values next to the probe map and logs it');
    probeFolder = app.ProbeFolderField.Value;
    app.ProbeFolderField.Value = char(root);
    app.refreshProbeList();
    row = find(app.ProbePaths == string(probeFile), 1);
    check(~isempty(row) && ~any(endsWith(app.ProbePaths, ".ks4.json")), 'the probe list shows the probe map but not its parameter file');
    app.selectProbeRow(row);
    check(contains(app.ProbeInfoLabel.Text, "Kilosort4 parameters: square4.ks4.json"), ...
        'the Probe tab names the selected probe''s parameter file');
    groupsFile = fullfile(root, 'kgroups.json');
    writeJsonFile(groupsFile, struct('chanMap', (0:3).', 'xc', [0; 25; 0; 25], 'yc', [0; 0; 25; 25], 'kcoords', [0; 0; 1; 1]));
    app.refreshProbeList();
    app.selectProbeRow(find(app.ProbePaths == string(groupsFile), 1));
    siteLabels = @() sort(strtrim(string(get(findobj(app.ProbePreviewAxes, 'Tag', 'siteLabel'), {'String'}))));
    PP = app.ProbePreview;
    C = PP.siteColors();
    check(isa(PP, 'ProbePicker') && PP.Axes == app.ProbePreviewAxes && isequal(PP.Sites.channel, (1:4).') ...
        && numel(PP.BodyChannels) == 1 && isequal(C(1, :), C(2, :)) && isequal(C(3, :), C(4, :)) ...
        && ~isequal(C(1, :), C(3, :)) && ~any(all(C == 1, 2)) && isempty(PP.Crossed), ...
        'the Probe plot draws the probe as the ICA window does (ProbePicker): one shank body, its sites colored by kcoords group');
    check(~app.ShowKCoordsCheckBox.Value && isequal(siteLabels(), ["1"; "2"; "3"; "4"]), ...
        'the Probe plot labels sites with their channel numbers by default, kcoords off');
    dS.ExcludeChannels = 3;
    app.onProbeSelected();
    C = PP.siteColors();
    check(isequal(PP.Crossed, 3) && isequal(C(3, :), [1 1 1]) && ~isequal(C(4, :), [1 1 1]), ...
        'the active dataset''s excluded channel is white and crossed out on the Probe plot');
    dS.ExcludeChannels = double.empty(1, 0);
    app.onProbeSelected();
    app.ShowChanNumbersCheckBox.Value = false;
    app.ShowKCoordsCheckBox.Value = true;
    app.onProbeSelected();
    check(isequal(siteLabels(), ["k0"; "k0"; "k1"; "k1"]), 'Show kcoords labels each site with its kcoords group');
    app.ShowChanNumbersCheckBox.Value = true;
    app.onProbeSelected();
    check(isequal(siteLabels(), ["1 (k0)"; "2 (k0)"; "3 (k1)"; "4 (k1)"]), ...
        'with both ticked each site reads channel (kgroup)');
    app.ShowChanNumbersCheckBox.Value = false;
    app.ShowKCoordsCheckBox.Value = false;
    app.onProbeSelected();
    check(isempty(findobj(app.ProbePreviewAxes, 'Tag', 'siteLabel')), 'with both unticked the Probe plot has no site labels');
    app.ShowChanNumbersCheckBox.Value = true;
    delete(groupsFile);
    app.refreshProbeList();
    app.selectProbeRow(find(app.ProbePaths == string(probeFile), 1));
    sidecar = ChannelMap.sidecarFile(probeFile);
    writeJsonFile(sidecar, struct('schema', 'ephys-channel-map/1', 'probeFile', 'square4.json'));
    app.refreshProbeList();
    check(~any(endsWith(app.ProbePaths, ".chanmap.json")) && any(app.ProbePaths == string(probeFile)), ...
        'the probe list leaves out a probe''s .chanmap.json sidecar (ChannelMapperApp)');
    delete(sidecar);
    check(isa(app.ChannelMapperButton, 'matlab.ui.control.Button') && isvalid(app.ChannelMapperButton) && ...
        app.ChannelMapperButton.Text == "Map channels...", 'the Probe tab has the Map channels button');
    mapper = app.onOpenChannelMapper();
    check(isa(mapper, 'ChannelMapperApp') && mapper.App == app && isvalid(mapper.Fig) && ~isempty(mapper.Result), ...
        'Map channels opens a ChannelMapperApp with this app as its parent');
    mapper.loadMapping(fullfile(here, 'testdata', 'channelmapper', 'H32_A1x32_RHD2132.json'));
    check(mapper.probeFolder() == string(root) && mapper.SaveToProbeFolderButton.Text == "Save to probe folder", ...
        'the mapper''s Save to probe folder writes to the Probe tab''s folder');
    mapped = mapper.saveToProbeFolder("mapped32");
    row = find(app.ProbePaths == string(mapped), 1);
    check(mapped == string(fullfile(root, 'mapped32.json')) && isfile(mapped) && ~isempty(row) ...
        && app.selectedProbeFile() == string(mapped) && contains(app.ProbeInfoLabel.Text, "mapped32.json") ...
        && contains(string(app.StatusBar.Text), "mapped32.json") && contains(string(mapper.StatusLabel.Text), "Probe tab"), ...
        'Save to probe folder: the Probe tab lists the new probe and selects it, and both status lines say so');
    delete(mapper);
    % Assign to all asks before it replaces a dataset's own probe; with capture on, the question is kept, not answered
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    ownProbe = dS.ProbeFile;
    app.onAssignProbe("all");
    A = AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(numel(A) == 1 && startsWith(A.Message, "Replace the probe and excluded channels of ") ...
        && isequal(string(A.Options), ["Replace" "Cancel"]) && dS.ProbeFile == ownProbe, ...
        'Assign to all datasets asks before replacing a probe, and assigns nothing until Replace is pressed');
    handMade = fullfile(root, 'handmade4.json');
    writeJsonFile(handMade, struct('chanMap', (0:3).', 'xc', [0; 25; 0; 25], 'yc', [0; 0; 25; 25], 'kcoords', zeros(4, 1)));
    shownTab = app.Tabs.SelectedTab;
    app.Tabs.SelectedTab = app.TabProbe;
    app.onTabChanged();
    check(any(app.ProbePaths == string(handMade)) && app.selectedProbeFile() == string(mapped), ...
        'showing the Probe tab lists a probe saved since, and keeps the one selected');
    app.Tabs.SelectedTab = shownTab;
    app.onTabChanged();
    delete(handMade);
    delete(mapped);
    delete(ChannelMap.sidecarFile(mapped));
    app.ProbeFolderField.Value = probeFolder;
    app.refreshProbeList();
    delete(paramsFile);
    app.onOptimizeKS4ForProbe("derive");
    P = readJsonFile(paramsFile);
    K = app.Config.Sorting.KS4;
    check(isfile(paramsFile) && P.KS4.dminx == 25 && isfield(P, 'reasons') && contains(string(P.description), "probe layout") ...
        && K.nblocks == 0 && K.dmin == 25 && K.dminx == 25 && K.nearest_chans == 4 && K.nearest_templates == 4 ...
        && K.x_centers == 1 && app.ParamControls.nearest_chans.Value == 4 && strcmp(app.ParamControls.dmin.Value, '25'), ...
        'the probe-layout option saves the layout defaults with their reasons and loads them into the controls and the config');
    check(any(contains(string(app.KSLogArea.Value), "from the probe layout")) ...
        && any(contains(string(app.KSLogArea.Value), "x_centers: 4 -> 1 (a single shank")), ...
        'the generated file and each loaded value with its reason are logged');
    noLayout = fullfile(root, 'nolayout.json');
    writeJsonFile(noLayout, struct('chanMap', (0:3).'));
    dS.ProbeFile = noLayout;
    app.onOptimizeKS4ForProbe("derive");
    check(~isfile(EphysPipelineConfig.ks4ParamsFile(noLayout)) && app.Config.Sorting.KS4.x_centers == 1, ...
        'a probe map without site positions gives no layout defaults: nothing is written or changed');
    dS.ProbeFile = "";
    app.ProbeDefaultField.Value = char(probeFile);
    app.ParamControls.nearest_chans.Value = 9;
    app.onConfigChanged();
    app.onOptimizeKS4ForProbe();
    check(app.Config.Sorting.KS4.nearest_chans == 4 && any(contains(string(app.KSLogArea.Value), "default probe")), ...
        'a dataset without a probe uses the default probe''s parameter file');
    app.ProbeDefaultField.Value = '';
    before = app.Config.Sorting;
    app.ExtraSettingsArea.Value = {'{"nblocks": 2}'};
    app.onConfigChanged();
    app.onResetKS4Params();
    sR = app.Config.Sorting;
    check(isequaln(sR.KS4, EphysPipelineConfig.defaults("Sorting").KS4) && sR.KS4ExtraJSON == "" ...
        && strcmp(app.ParamControls.dmin.Value, '') && isequal(app.ExtraSettingsArea.Value, {'{'; '}'}), ...
        'Reset to defaults restores every Kilosort4 parameter and clears the extra JSON');
    check(sR.PythonExe == before.PythonExe && sR.Enabled == before.Enabled ...
        && app.Config.Probe.DefaultProbeFile == "", 'and leaves the other Sorting settings alone');

    % Kilosort4 parameter info: each name is a link that opens a modal window
    spec = EphysPipelineConfig.kilosortParamSpec();
    links = findall(app.TabSorting, 'Type', 'uihyperlink');
    infoFig = @() findall(groot, 'Type', 'figure', 'Tag', 'KS4ParamInfo');
    infoBody = @(d) string(findall(d, 'Type', 'uilabel', 'Interpreter', 'html').Text);   % the sections, as HTML
    infoTitle = @(d) string(findall(d, 'Type', 'uilabel', 'Interpreter', 'none').Text);
    described = false(size(spec));
    for k = 1:numel(spec)
        link = links(strcmp({links.Text}, [spec(k).label ':']));
        if ~isscalar(link) || ~isempty(link.URL); continue; end
        link.HyperlinkClickedFcn(link, []);
        d = infoFig();
        if ~isscalar(d); delete(d); continue; end
        body = infoBody(d);
        described(k) = d.WindowStyle == "modal" && startsWith(infoTitle(d), spec(k).name) ...
            && count(body, "<p><b>") == 5 && ~contains(body, "</b><br></p>");   % five sections, none empty
        delete(d);
    end
    check(all(described), 'every Kilosort4 parameter''s name is a link opening a modal window of its details');
    link = links(strcmp({links.Text}, 'Th_universal:'));
    link.HyperlinkClickedFcn(link, []);
    d = infoFig();
    t = infoBody(d);
    check(all(contains(t, "<b>" + ["DEFINITION" "FUNCTION" "IMPACT" "TUNING" "DEFAULT"] + "</b>")) ...
        && contains(t, "This pipeline: 7") && contains(t, "Kilosort4 4.1.7: 9"), ...
        'the window gives the definition, function, impact, tuning and both defaults, under bold headers');
    b = findall(d, 'Type', 'uibutton', 'Text', 'Close');
    b.ButtonPushedFcn(b, []);
    check(isempty(infoFig()), 'Close closes it');
    link.HyperlinkClickedFcn(link, []);
    d = infoFig();
    d.KeyPressFcn(d, struct('Key', 'escape'));
    check(isempty(infoFig()), 'and so does Esc');
    link = links(strcmp({links.Text}, 'highpass_cutoff:'));
    link.HyperlinkClickedFcn(link, []);
    d = infoFig();
    t = infoBody(d);
    check(contains(t, "Write the .bin filtered") && ~contains(t, "writes the .bin unfiltered"), ...
        'highpass_cutoff''s help says the .bin is filtered first while its box is ticked');
    delete(d);
    app.onResetKS4Params();

    % SpikeInterface sorters (a stand-in list: no Python needed)
    cfgBeforeSI = app.Config;
    ks4Before = app.Config.Sorting.KS4;
    shown = @(hs) arrayfun(@(h) logical(h.Visible), hs);
    check(strcmp(app.SortSorterDropDown.Value, 'kilosort4') && app.SIParamsShown == "" && all(shown(app.KS4ParamWidgets)) ...
        && ~isempty(app.KS4ParamWidgets) && ~logical(app.SIPanel.Visible), ...
        'Kilosort4 is the sorter by default: its parameters show, the SpikeInterface panel does not');
    desc = table(["detect_threshold"; "seed"], ["5.0"; "null"], ["Threshold for detection"; "Random seed"], ...
        'VariableNames', ["Parameter" "Default" "Description"]);
    defText = string(sprintf('{\n  "detect_threshold": 5.0,\n  "seed": null\n}'));
    app.SISorters = struct('name', {"tridesclous2", "kilosort4"}, 'version', {"2.0", "4.1.7"}, ...
        'params', {defText, "{}"}, 'descriptions', {desc, desc});
    app.SIVersion = "0.104.5";
    app.refreshSorterItems();
    check(isequal(app.SortSorterDropDown.ItemsData, {'kilosort4', 'tridesclous2'}), ...
        'the sorters found are listed after Kilosort4 (SpikeInterface''s own kilosort4 left out)');
    app.SortSorterDropDown.Value = 'tridesclous2';
    app.onSorterChanged();
    sS = app.Config.Sorting;
    areaText = @() strtrim(strjoin(string(app.SIParamsArea.Value), newline));
    check(sS.Sorter == "tridesclous2" && EphysPipelineConfig.siParams(sS) == "" && logical(app.SIPanel.Visible) ...
        && ~any(shown(app.KS4ParamWidgets)) && areaText() == defText ...
        && contains(app.SortEnableCheckBox.Text, "tridesclous2 (SpikeInterface)") ...
        && any(contains(string(app.SIParamsHelpArea.Value), "Threshold for detection")), ...
        'a SpikeInterface sorter shows its default parameters and their descriptions in place of Kilosort4''s');
    check(app.Project.Datasets(1).Sorter == "tridesclous2" ...
        && endsWith(string(app.Project.Datasets(1).sortRunDir()), "si_tridesclous2"), ...
        'the datasets'' sorted output follows the sorter (si_tridesclous2)');
    check(isequaln(sS.KS4, ks4Before) && sS.KS4ExtraJSON == cfgBeforeSI.Sorting.KS4ExtraJSON, ...
        'Kilosort4''s settings stay as they were');
    app.SIParamsArea.Value = {'{"detect_threshold": 6}'};
    app.onConfigChanged();
    check(app.Config.Sorting.SIParams.tridesclous2 == "{""detect_threshold"": 6}", 'edited parameters are kept for that sorter');
    app.SIParamsArea.Value = {'{ broken'};
    [~, msg] = app.gatherSortingSection();
    check(contains(msg, "tridesclous2 parameters") && app.Config.Sorting.SIParams.tridesclous2 == "{""detect_threshold"": 6}", ...
        'parameters that do not parse are reported; the working config keeps the last ones that did');
    app.SIParamsArea.Value = {'{"detect_threshold": 6}'};
    [html, ~] = app.flowChartHTML();
    check(contains(html, "run_sorter") && contains(html, "si_tridesclous2/"), 'the Sorting diagram shows the SpikeInterface sorter');
    app.resetRunDiagram();
    check(startsWith(app.RunDiagram.steps(4).what, "tridesclous2 (SpikeInterface), ") ...
        && app.ArtApplySortingCheckBox.Text == "Erase in sorting (in the .bin tridesclous2 sorts)", ...
        'the Run diagram and the Artifacts tab name the SpikeInterface sorter');
    app.SortSorterDropDown.Value = 'kilosort4';
    app.onSorterChanged();
    app.resetRunDiagram();
    check(startsWith(app.RunDiagram.steps(4).what, "Kilosort4, ") ...
        && app.ArtApplySortingCheckBox.Text == "Erase in sorting (in the .bin Kilosort4 sorts)", ...
        'and Kilosort4 again once it is picked');
    sS = app.Config.Sorting;
    check(sS.Sorter == "kilosort4" && sS.SIParams.tridesclous2 == "{""detect_threshold"": 6}" && ~logical(app.SIPanel.Visible) ...
        && all(shown(app.KS4ParamWidgets)) && isequaln(sS.KS4, ks4Before) ...
        && app.SortEnableCheckBox.Text == "Enable the Sorting step (Kilosort4)", ...
        'back to Kilosort4: its parameters as they were; the SpikeInterface parameters are kept');
    app.SortSorterDropDown.Value = 'tridesclous2';
    app.onSorterChanged();
    app.onResetSIParams();
    check(app.Config.Sorting.SIParams.tridesclous2 == "" && areaText() == defText, ...
        'Reset to defaults puts SpikeInterface''s defaults back (saved as "")');
    cfgM = app.Config;
    cfgM.Sorting.Sorter = "mountainsort5";
    cfgM.Sorting.SIParams.mountainsort5 = "{""scheme"": ""2""}";
    app.applyConfig(cfgM);
    check(strcmp(app.SortSorterDropDown.Value, 'mountainsort5') && contains(string(app.SortSorterDropDown.Items{end}), "not found") ...
        && contains(areaText(), "scheme"), 'a config naming a sorter not found here still shows it, with its parameters');
    app.applyConfig(cfgBeforeSI);
    check(strcmp(app.SortSorterDropDown.Value, 'kilosort4') && all(shown(app.KS4ParamWidgets)), 'and a Kilosort4 config shows Kilosort4 again');
end

if S.sec("3d", "a run that stops by an error does not read as finished")
    scanned();
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.runPipeline(Steps="nosuchstep", Confirm=false);   % the plan has no row for it; run() refuses it
    AppDialog.captured(Clear=true);
    AppDialog.capture(capWas);
    check(startsWith(app.RunStepLabel.Text, "Stopped by an error") && contains(app.RunStepLabel.Text, "nosuchstep") ...
        && contains(app.StatusBar.Text, "Pipeline stopped by an error") && ~contains(app.StatusBar.Text, "finished") ...
        && ~app.RunActive, 'the Run tab and the status bar say the run stopped by an error, with its cause');
    check(isscalar(app.LastError) && contains(app.LastError.message, "nosuchstep"), ...
        'the error the run stopped on is kept for Help > Report an issue');
    app.LastError = MException.empty(0, 1);   % as it was: the sections after this one read it
    app.LastErrorTime = NaT;
end

if S.sec("4", "run one step through the pipeline")
    app.runPipeline(Steps="spikes", Confirm=false);
    R = app.RunResultsTable.Data;
    check(istable(R) && any(R.Step == "spikes" & R.Status == "done") && isfile(spikesFile), 'the Spikes step ran and wrote its file');
    scriptFile = EphysPipeline.scriptFileFor(app.Config.Project.Root, app.Config.Name);
    check(app.SaveScriptCheckBox.Value && app.Config.Project.SaveScript && isfile(scriptFile) ...
        && contains(string(fileread(scriptFile)), "% That run ran spikes only;"), ...
        'the run saved the pipeline script in the project root (Save the pipeline script on each run, on by default)');
    M = load(spikesFile);
    check(~isempty(M.detected) && ~isfield(M, 'units') && M.detected.detection.options.Threshold == 1500, ...
        'the file reflects the edited threshold and holds the detections only');
    check(~app.RunActive && strcmp(app.RunButton.Enable, 'on') && app.ToolbarRunTool.Enable == "on" ...
        && app.ToolbarDryRunTool.Enable == "on" && app.ToolbarCancelTool.Enable == "off", ...
        'run state is reset afterwards, on the Run tab and the toolbar');
    app.runLog("the report reads this line");
    runTail = string(app.RunLogArea.Value);
    runTail = runTail(strlength(strip(runTail)) > 0);
    rep = app.issueReport("bug", System=false, Config=false);
    check(contains(rep, "**Run log**") && contains(rep, runTail(end)) && contains(rep, "the report reads this line") ...
        && isempty(app.LastError), 'the issue report carries the Run log as the tab shows it; the run recorded no error');

    % Threshold over time...: on with the active dataset's spikes file, off with the reason without it.
    app.selectDataset(find([app.Project.Datasets.Name] == "recA_260101_120000", 1));
    app.selectTab(app.TabSpikes);
    tipOf = @() strjoin(string(app.SpkStabilityButton.Tooltip), " ");
    onWith = app.SpkStabilityButton.Enable == "on" && contains(tipOf(), "recA_260101_120000");
    figS = app.onSpikesStability();
    drew = isscalar(figS) && isvalid(figS) && numel(findall(figS, 'Type', 'axes')) == 3 ...
        && contains(string(figS.Name), "recA_260101_120000");
    delete(figS);
    aside = fullfile(root, 'spikes_aside.mat');
    movefile(spikesFile, aside);
    app.selectTab(app.TabRun);
    app.selectTab(app.TabSpikes);
    offWithout = app.SpkStabilityButton.Enable == "off" && contains(tipOf(), "no spikes file") && isempty(app.onSpikesStability());
    movefile(aside, spikesFile);
    app.selectTab(app.TabRun);
    app.selectTab(app.TabSpikes);
    check(onWith && drew && offWithout && app.SpkStabilityButton.Enable == "on", ...
        'Spikes tab: Threshold over time... draws the active dataset''s spikes file; without the file it is off and its tooltip says why');
    app.selectTab(app.TabRun);
end

if S.sec("4b", "Run tab: Copy outputs (the Transfer section)")
    cfgBeforeCopy = app.Config;
    copies = fullfile(root, 'copies');
    check(~app.RunTransferCheckBox.Value && strcmp(app.RunTransferDestField.Enable, 'off') ...
        && strcmp(app.RunTransferStopButton.Enable, 'off'), 'Copy outputs is off by default, its settings grayed out');
    app.RunTransferCheckBox.Value = true;
    app.RunTransferDestField.Value = copies;
    app.RunTransferWhenDropDown.Value = 'run';
    app.RunTransferIfExistsDropDown.Value = 'overwrite';
    app.RunTransferHashCheckBox.Value = true;
    app.onTransferControlsChanged();
    X = app.Config.Transfer;
    check(X.Enabled && X.Destination == string(copies) && X.Method == "copy" && X.When == "run" && X.IfExists == "overwrite" ...
        && X.Verify == "hash" && strcmp(app.RunTransferDestField.Enable, 'on'), 'the Copy outputs controls are the Transfer section');
    cfgShown = app.Config;
    cfgShown.Transfer.Method = "move";
    app.applyConfig(cfgShown);
    check(strcmp(app.RunTransferMethodDropDown.Value, 'move'), 'a config''s Transfer section shows in the controls');
    app.RunTransferMethodDropDown.Value = 'copy';
    app.onTransferControlsChanged();
    if ispc
        app.runPipeline(Steps="spikes", Confirm=false);
        t0 = tic;
        while ~isempty(app.Transfers) && toc(t0) < 120   % the copies go on after the Run, followed by the timer
            app.pollTransfers();
            pause(0.25);
        end
        dsA = app.Project.Datasets(string({app.Project.Datasets.Name}) == "recA_260101_120000");
        copied = fullfile(copies, dsA.DatasetKey, 'recA_260101_120000_spikes.mat');
        R = app.RunResultsTable.Data;
        check(isempty(app.Transfers) && isfile(copied) && isfile(spikesFile), ...
            'a Run copies the outputs to <folder>\<subject>\<session> in the background (the copy leaves them here)');
        check(any(R.Step == "transfer" & R.Status == "done" ...
            & EphysDataset.pathKey(R.Output) == EphysDataset.pathKey(fullfile(copies, dsA.DatasetKey))), ...
            'the dataset''s transfer row is restated to done once the copies are done');
        check(startsWith(string(app.RunTransferLabel.Text), "Output copies done: 1 dataset(s) copied") ...
            && strcmp(app.RunTransferStopButton.Enable, 'off') && isempty(app.TransferMonitorTimer), ...
            'the last row says what was copied and the monitor stops');
    end
    app.applyConfig(cfgBeforeCopy);
    check(~app.Config.Transfer.Enabled, 'Copy outputs off again');

    % Copy selected ends while a run is under way: a scan is refused then, so
    % the project root stays and the app says what to scan afterwards.
    copiedTo = string(fullfile(root, 'copied', 'mouseB'));
    R = table(string(fullfile(copiedTo, 'mouseB_260105_120000')), "copied", "", "", NaT, ...
        'VariableNames', {'DestDir', 'CopyStatus', 'Message', 'RecordingDir', 'RecordingTime'});
    rootWas = string(app.RootPathField.Value);
    projectWas = app.Project;
    openWas = app.CopyScanAfterCheckBox.Value;
    app.CopyScanAfterCheckBox.Value = true;
    app.RunActive = true;
    app.finishCopyRun(R);
    app.RunActive = false;
    app.CopyScanAfterCheckBox.Value = openWas;
    check(string(app.RootPathField.Value) == rootWas && app.Config.Project.Root == cfgBeforeCopy.Project.Root ...
        && app.Project == projectWas && contains(app.StatusBar.Text, "not opened as the project") ...
        && contains(string(app.StatusHint.Text), copiedTo) ...
        && contains(strjoin(string(app.CopyLogArea.Value), newline), "set the Project root to " + copiedTo), ...
        'a copy that ends during a run leaves the project root as it is and says which folder to scan afterwards');
end

if S.sec("4b2", "Run tab: Copy files for the analysis app (the AnalysisCopy section)")
    cfgBeforeAC = app.Config;
    check(~app.RunAnalysisCopyCheckBox.Value && ~app.Config.AnalysisCopy.Enabled, ...
        'Copy files for the analysis app is off by default');
    app.RunAnalysisCopyCheckBox.Value = true;
    app.onConfigChanged();
    check(app.Config.AnalysisCopy.Enabled && ~app.Config.isequalConfig(cfgBeforeAC), ...
        'the box is the AnalysisCopy section, and ticking it is an unsaved change');
    app.applyConfig(cfgBeforeAC);
    check(~app.RunAnalysisCopyCheckBox.Value, 'a config''s AnalysisCopy section shows in the box');
    dsW = app.Project.Datasets(1);
    sortW = string(fullfile(dsW.outputFolder(), 'kilosort4'));
    app.AnalysisCopyWaiting = struct('dataset', {dsW, dsW}, 'resultsDir', {sortW, string(fullfile(root, 'other_sort'))});
    app.analysisCopySortEnded(EphysPipeline.sortRun("x", struct('statusFile', "", 'resultsDir', ...
        fullfile(root, 'unrelated'), 'stdoutLog', "", 'device', "")), "done");
    check(numel(app.AnalysisCopyWaiting) == 2, 'a sort that no dataset waits for changes nothing');
    app.analysisCopySortEnded(EphysPipeline.sortRun(dsW.Name, struct('statusFile', "", 'resultsDir', ...
        sortW, 'stdoutLog', "", 'device', "")), "error");
    acLog = strjoin(string(app.RunLogArea.Value), newline);
    check(numel(app.AnalysisCopyWaiting) == 1 && app.AnalysisCopyWaiting.resultsDir == string(fullfile(root, 'other_sort')) ...
        && contains(acLog, "[analysis copy] " + dsW.Name + ": not copied, its sort ended with error."), ...
        'a dataset waiting for a sort that failed is taken off the wait and not copied; the Run log says so');
    app.AnalysisCopyWaiting(:) = [];
    if ispc
        acDest = fullfile(root, 'for_analysis');
        AppPrefs.setpref(char(AnalysisCopyDialog.PrefGroup), 'Settings', struct('Signals', ["LFP" "MUA" "AUX"], ...
            'Spikes', true, 'Sorting', "essential", 'SortedData', false, 'Probe', true, 'IfExists', "overwrite", ...
            'Hash', false, 'Destination', string(acDest)));
        cfgOnAC = cfgBeforeAC;
        cfgOnAC.AnalysisCopy.Enabled = true;
        app.applyConfig(cfgOnAC);
        app.runPipeline(Steps="spikes", Confirm=false);
        t0 = tic;
        while ~isempty(app.Transfers) && toc(t0) < 120   % the copy goes on after the Run, followed by the timer
            app.pollTransfers();
            pause(0.25);
        end
        dsA = app.Project.Datasets(string({app.Project.Datasets.Name}) == "recA_260101_120000");
        check(isempty(app.Transfers) && isfile(fullfile(acDest, dsA.DatasetKey, 'recA_260101_120000_spikes.mat')) ...
            && isfile(spikesFile), ...
            'a Run with the box ticked copies the dataset''s files for the analysis app to <folder>\<subject>\<session> (the copy window''s settings)');
        app.applyConfig(cfgBeforeAC);
    end
    check(~app.Config.AnalysisCopy.Enabled, 'Copy files for the analysis app off again');
end

if S.sec("4a", "Review tab: unit labels, location, notes")
    app.selectDataset(1);
    app.syncReviewDataset();
    R = app.ReviewData;
    C = app.ReviewUnitsTable.Data;
    check(~isempty(R) && isequal(string(app.ReviewUnitsTable.ColumnName(:)).', ...
        ["Unit" "Group" "Shank" "Ch" "X(um)" "Y(um)" "#Spk" "FR(Hz)" "Amp" "Cont%" "QC" "ISIv" "Pres" "Cutoff" "SNR" "Notes"]) ...
        && size(C, 2) == 16 && isequal(logical(app.ReviewUnitsTable.ColumnEditable), [false(1, 15) true]) ...
        && R.unitLabel(R.clusterID == 0) == "su000_recA_260101T1200" ...
        && any(contains(string(app.ReviewSummaryLabel.Text), "<class><id>_recA_260101T1200")), ...
        'the active dataset''s sort shows unit labels, location columns and an editable Notes column');
    row = find(cellfun(@(v) isequal(v, 1), C(:, 1)), 1);
    app.onReviewNoteEdited(struct('Indices', [row 16], 'NewData', 'two cells?', 'PreviousData', ''));
    [ids, notes] = EphysDataset.readUnitNotes(phyDir);
    check(isequal(ids, 1) && notes == "two cells?" && app.ReviewData.notes(app.ReviewData.clusterID == 1) == "two cells?" ...
        && string(app.ReviewUnitsTable.Data{row, 16}) == "two cells?", 'editing a Notes cell saves cluster_notes.tsv');
    check(isfield(app.ReviewData.units, 'presenceRatio') && app.ReviewData.qc.has ...
        && all(ismember(string(app.ReviewUnitsTable.Data(:, 11)), ["yes" "no"])) ...
        && isfile(fullfile(phyDir, 'quality_metrics.json')), ...
        'the Review tab computes the units'' quality metrics (cached in the sort folder) and judges them in the QC column');
    qcBefore = string(app.ReviewUnitsTable.Data(:, 11));
    app.ReviewCriteriaFields.firingRateMin.Value = '1e9';
    app.onReviewCriteriaChanged();
    check(all(string(app.ReviewUnitsTable.Data(:, 11)) == "no") && app.Config.Sorting.Quality.firingRateMin == 1e9, ...
        'a stricter criterion goes into Sorting.Quality and fails every unit at once');
    app.ReviewCriteriaFields.firingRateMin.Value = '';
    app.onReviewCriteriaChanged();
    check(isequal(string(app.ReviewUnitsTable.Data(:, 11)), qcBefore) && isnan(app.Config.Sorting.Quality.firingRateMin), ...
        'blank: the criterion is not applied again');
    app.onReviewQCReport();
    check(isfile(fullfile(phyDir, 'quality_report.html')) ...
        && contains(fileread(fullfile(phyDir, 'quality_report.html')), "Meet the criteria"), ...
        'QC report writes quality_report.html next to the sort');
    app.syncReviewDataset();
    check(app.ReviewData.notes(app.ReviewData.clusterID == 1) == "two cells?", 'the note is read back on reload');
    row = find(cellfun(@(v) isequal(v, 1), app.ReviewUnitsTable.Data(:, 1)), 1);
    app.onReviewUnitSelected(struct('Indices', [row 1]));
    app.ReviewData.notes(app.ReviewData.clusterID == 1) = "stale";
    app.onReviewRefresh();
    check(app.ReviewData.notes(app.ReviewData.clusterID == 1) == "two cells?" ...
        && app.ReviewData.clusterID(app.ReviewSelectedUnit) == 1, ...
        'Refresh reads the shown sort again and keeps the selected unit');
    % A note on a table that may no longer describe the sort is refused: one unit number can mean another unit.
    R = app.ReviewData;
    row = find(cellfun(@(v) isequal(v, 1), app.ReviewUnitsTable.Data(:, 1)), 1);
    noteEdit = struct('Indices', [row 16], 'NewData', 'other unit', 'PreviousData', 'two cells?');
    capWas = AppDialog.capture(true);
    AppDialog.captured(Clear=true);
    app.ReviewData.spikeUnitIdx(end) = [];   % as if spike_clusters.npy no longer held what was loaded
    app.onReviewNoteEdited(noteEdit);
    Achanged = AppDialog.captured(Clear=true);
    app.ReviewData = R;
    app.KSRuns = EphysPipeline.sortRun("rerun", struct('statusFile', fullfile(phyDir, 'ks4_status.json'), ...
        'resultsDir', phyDir, 'stdoutLog', "", 'device', ""));   % a sort of the folder under way
    app.onReviewNoteEdited(noteEdit);
    Arunning = AppDialog.captured(Clear=true);
    app.KSRuns = EphysPipeline.emptyRuns();
    AppDialog.capture(capWas);
    [~, notes] = EphysDataset.readUnitNotes(phyDir);
    check(~isempty(Achanged) && ~isempty(Arunning) && isequal(notes, "two cells?") ...
        && app.ReviewData.notes(app.ReviewData.clusterID == 1) == "two cells?" ...
        && string(app.ReviewUnitsTable.Data{row, 16}) == "two cells?", ...
        'a note is not saved, with an alert, once the sort differs from the loaded table or while it is sorted again');
    settingsFile = fullfile(phyDir, 'settings.json');
    S0 = readJsonFile(settingsFile);
    S1 = S0; S1.tmin = 0.005;   % Kilosort4 sorted from 5 ms on
    writeJsonFile(settingsFile, S1);
    app.syncReviewDataset();
    R = app.ReviewData;
    dR = app.currentDataset();
    check(abs(R.durSec - (dR.Duration - 0.005)) < 1e-9 && all(abs(R.firingRate - R.nSpikes / R.durSec) < 1e-9) ...
        && any(contains(string(app.ReviewSummaryLabel.Text), "Sorted")), ...
        'firing rates are over the sorted part of the recording: tmin (settings.json) to its end, not to the last spike');
    writeJsonFile(settingsFile, S0);
    app.syncReviewDataset();
    ax = app.ReviewUnitShankAxes;
    check(ax.Title.String == "Unit on its shank" && contains(string(findobj(ax, 'Type', 'text').String), "Pick a unit"), ...
        'with no unit selected the shank plot asks for one');
    check(contains(string(findobj(app.ReviewISIAxes, 'Type', 'text').String), "Pick a unit") ...
        && contains(string(findobj(app.ReviewACGAxes, 'Type', 'text').String), "Pick a unit"), ...
        'with no unit selected the ISI and autocorrelogram plots ask for one');
    check(app.ReviewShankAxes.Parent == app.ReviewUnitShankAxes.Parent && app.ReviewRateAxes.Parent == app.ReviewUnitShankAxes.Parent ...
        && isequal([app.ReviewUnitShankAxes.Layout.Row app.ReviewShankAxes.Layout.Row app.ReviewRateAxes.Layout.Row], [2 3 4]) ...
        && ~isprop(app, 'ReviewWaveAxes'), ...
        'units per shank and firing rates sit below the unit on its shank; there is no mean-waveforms plot');
    binX = zeros(4, 46000, 'int16');                 % the sort's dat_path, x.bin: troughs at its spikes
    binX(2, [300 600 30000] + 1) = -500;
    binX(4, [900 1500] + 1) = -800;
    fid = fopen(fullfile(phyDir, 'x.bin'), 'w', 'ieee-le'); fwrite(fid, binX, 'int16'); fclose(fid);
    row = find(cellfun(@(v) isequal(v, 0), app.ReviewUnitsTable.Data(:, 1)), 1);
    app.onReviewUnitSelected(struct('Indices', [row 1]));
    nOf = @(type) numel(findobj(ax, 'Type', type));
    check(contains(string(ax.Title.String), "su000_recA_260101T1200 on shank 0") ...
        && string(ax.Subtitle.String) == "3 of 3 spikes, mean " + char(177) + " SD" ...
        && isequal(size(app.ReviewSpikeWaves.W), [8 4 3]) && nOf('line') == 4 + 4 + 1 && nOf('patch') == 4 ...
        && any(string(get(findobj(ax, 'Type', 'text'), 'String')) == "A-001"), ...
        'selecting a unit draws its spikes, their mean and SD band on every site of its shank, labeled by channel, and a scale bar');
    isiBar = findobj(app.ReviewISIAxes, 'Type', 'bar');     % su000: spikes at 10, 20 and 1000 ms
    acgBar = findobj(app.ReviewACGAxes, 'Type', 'bar');
    check(isscalar(isiBar) && sum(isiBar.YData) == 1 && abs(isiBar.XData(isiBar.YData > 0) - 10) < 0.5 ...
        && string(app.ReviewISIAxes.Subtitle.String) == "0.00% of 2 intervals < 1.5 ms" ...
        && isscalar(acgBar) && isequal(nnz(acgBar.YData), 2) && all(abs(abs(acgBar.XData(acgBar.YData > 0)) - 10) < 0.5) ...
        && all(abs(acgBar.YData(acgBar.YData > 0) - 1 / (3 * 0.0005)) < 1e-6) ...
        && isscalar(findobj(app.ReviewACGAxes, 'Type', 'constantline')), ...
        'selecting a unit draws its ISI histogram (intervals to 50 ms, the refractory share) and its autocorrelogram in Hz with its mean rate');
    reads = app.ReviewSpikeWaves;
    ia = app.ReviewISIAxes;
    nIsi = @(type) numel(findobj(ia, 'Type', type));
    check(app.ReviewWaveModeDropDown.Value == "off" && nIsi('patch') == 0 && nIsi('line') == 0, ...
        'the waveform overlay is off by default');
    app.ReviewWaveModeDropDown.Value = 'both'; app.ReviewWaveLocDropDown.Value = 'NE'; app.ReviewWaveScaleSpinner.Value = 1;
    app.renderReviewPlots();
    p = findobj(ia, 'Type', 'patch'); xl = xlim(ia); yl = ylim(ia);
    check(isscalar(p) && nIsi('line') == 2 && abs(range(p.XData) - diff(xl) / 3) < 1e-9 && abs(max(p.XData) - (xl(2) - 0.03 * diff(xl))) < 1e-9 ...
        && abs(max(p.YData) - (yl(2) - 0.03 * diff(yl))) < 1e-9 && isequal(app.ReviewSpikeWaves, reads) ...
        && nnz(contains(string(get(findobj(ia, 'Type', 'text'), 'String')), "A-001")) == 1, ...
        'both: the spikes and the mean in a third-size box at the north-east of the interval plot, captioned with the peak channel; no re-read');
    app.ReviewWaveLocDropDown.Value = 'SW'; app.ReviewWaveScaleSpinner.Value = 2;
    app.renderReviewPlots();
    p = findobj(ia, 'Type', 'patch'); xl = xlim(ia); yl = ylim(ia);
    check(abs(min(p.XData) - (xl(1) + 0.03 * diff(xl))) < 1e-9 && abs(min(p.YData) - (yl(1) + 0.03 * diff(yl))) < 1e-9 ...
        && abs(range(p.XData) - diff(xl) * 2 / 3) < 1e-9, 'south-west, scaled by 2: a box of two thirds of the plot in its lower left corner');
    app.ReviewWaveModeDropDown.Value = 'mean';
    app.renderReviewPlots();
    check(nIsi('line') == 1 && numel(findobj(app.ReviewACGAxes, 'Type', 'line')) == 1 && numel(findobj(app.ReviewAmpAxes, 'Type', 'line')) == 1, ...
        'mean: one line in the box, on the autocorrelogram and amplitude plots too');
    app.ReviewWaveModeDropDown.Value = 'off'; app.ReviewWaveLocDropDown.Value = 'NE'; app.ReviewWaveScaleSpinner.Value = 1;
    app.renderReviewPlots();
    app.ReviewShankBandDropDown.Value = 'none';
    app.renderReviewUnitShank();
    n1 = nOf('patch');
    app.ReviewShankSpikesCheckBox.Value = false;
    app.renderReviewUnitShank();
    n2 = nOf('line');
    app.ReviewShankSpikesCheckBox.Value = true; app.ReviewShankMeanCheckBox.Value = false;
    app.renderReviewUnitShank();
    check(n1 == 0 && n2 == 4 + 1 && nOf('line') == 4 + 1 && isequal(app.ReviewSpikeWaves, reads), ...
        'Spikes, Mean and the band each switch their part; the spikes are not read again');
    app.ReviewShankMeanCheckBox.Value = true; app.ReviewShankBandDropDown.Value = 'SEM';
    ids = cell2mat(app.ReviewUnitsTable.Data(:, 1));
    app.ReviewUnitsTable.Selection = find(ismember(ids, [0 1])).';     % unit 0 still has the focus
    f = app.onReviewUnitsFigure();
    tileAxes = @(f) sortTiles(findobj(f, 'Type', 'axes'));
    fa = tileAxes(f);
    nIn = @(a, type) numel(findobj(a, 'Type', type));
    lab = @(u) app.ReviewData.unitLabel(app.ReviewData.clusterID == u);
    want = ids(ismember(ids, [0 1]));
    check(isscalar(f) && isgraphics(f, 'figure') && f ~= app.Fig && numel(fa) == 2 ...
        && all(arrayfun(@(k) startsWith(string(fa(k).Title.String), lab(want(k)) + " on shank 0"), 1:2)) ...
        && all(arrayfun(@(a) nIn(a, 'line') == 4 + 4 + 1 && nIn(a, 'patch') == 4 ...
            && nnz(startsWith(string(get(findobj(a, 'Type', 'text'), 'String')), "A-")) == 4, fa)) ...
        && string(fa(want == 0).Subtitle.String) == "3 of 3 spikes, mean " + char(177) + " SEM" ...
        && string(fa(want == 1).Subtitle.String) == "2 of 2 spikes, mean " + char(177) + " SEM" ...
        && isequal(app.ReviewSpikeWaves, reads) && contains(string(app.StatusBar.Text), "Drew 2 unit(s)"), ...
        'Plot in new figure: each selected unit on every channel of its shank, side by side, with the panel''s options; the shank plot''s spikes stay');
    close(f);
    app.ReviewShankSpikesCheckBox.Value = false; app.ReviewShankBandDropDown.Value = 'none';
    app.ReviewUnitsTable.Selection = [];
    f = app.onReviewUnitsFigure();
    fa = tileAxes(f);
    check(numel(fa) == 1 && startsWith(string(fa.Title.String), lab(0)) && nIn(fa, 'line') == 4 + 1 && nIn(fa, 'patch') == 0 ...
        && string(fa.Subtitle.String) == "3 of 3 spikes, mean", ...
        'with no row selected it draws the focused unit, without the spikes and band the panel turned off');
    close(f);
    app.ReviewShankSpikesCheckBox.Value = true; app.ReviewShankBandDropDown.Value = 'SD';
    app.onReviewAllUnits();
    check(ax.Title.String == "Unit on its shank", '"Show all units" clears the shank plot');
    check(isempty(app.onReviewUnitsFigure()) && contains(string(app.StatusBar.Text), "Pick one or more units"), ...
        'with no unit picked Plot in new figure opens nothing and says what to do');
    delete(fullfile(phyDir, 'x.bin'));
    app.syncReviewDataset();
    app.onReviewUnitSelected(struct('Indices', [row 1]));
    check(startsWith(string(ax.Subtitle.String), "Template: the sorted .bin is not there") && nOf('line') == 4 + 1 ...
        && contains(string(app.StatusBar.Text), "its template is shown"), ...
        'without the sorted .bin the unit''s template is drawn instead, and the status bar says why');
end

if S.sec("4a2", "Review tab: the units table keeps its sort")
    app.syncReviewDataset();
    app.TableSorts.Review = struct('column', "#Spk", 'direction', "ascend");   % as a click on #Spk leaves it
    app.showReviewUnits();
    C = app.ReviewUnitsTable.Data;
    check(isequal(cell2mat(C(:, 1)), [2; 1; 0]) && isequal(cell2mat(C(:, 7)), [1; 2; 3]), ...
        'the units are shown in the remembered sort');
    app.onReviewUnitSelected(struct('Indices', [3 1]));
    check(app.ReviewData.clusterID(app.ReviewSelectedUnit) == 0, 'a row click reaches its unit through the cluster id');
    app.onReviewNoteEdited(struct('Indices', [2 16], 'NewData', 'sorted', 'PreviousData', 'two cells?'));
    [ids, notes] = EphysDataset.readUnitNotes(phyDir);
    C = app.ReviewUnitsTable.Data;
    check(isequal(ids, 1) && notes == "sorted" && isequal(cell2mat(C(:, 1)), [2; 1; 0]) && string(C{2, 16}) == "sorted" ...
        && isequal(app.ReviewUnitsTable.Selection, 3), ...
        'a note typed in the sorted table goes to its unit; the sort and the selected unit''s row stay');
    app.onReviewNoteEdited(struct('Indices', [2 16], 'NewData', 'two cells?', 'PreviousData', 'sorted'));
    app.syncReviewDataset();
    check(isequal(cell2mat(app.ReviewUnitsTable.Data(:, 1)), [2; 1; 0]) ...
        && app.ReviewData.notes(app.ReviewData.clusterID == 1) == "two cells?", 'the sort holds when the sort is loaded again');
    app.onTableSorted("Review", struct('Interaction', 'edit', 'InteractionColumn', 16));
    check(isequal(app.tableSort("Review"), struct('column', "#Spk", 'direction', "ascend")), 'an edit is not a sort');
    drawnow;
    app.onTableSorted("Review", struct('Interaction', 'sort', 'InteractionColumn', 1));   % the Unit header, showing 2, 1, 0
    p = AppPrefs.getpref(g, 'TableSorts');
    check(isequal(app.tableSort("Review"), struct('column', "Unit", 'direction', "descend")) ...
        && string(p.Review.column) == "Unit" && string(p.Review.direction) == "descend", ...
        'a header click is remembered with the order it shows, and saved as a preference at once');
    cm = app.ReviewUnitsTable.ContextMenu;
    app.onTableSortMenu(cm, "Review");
    item = cm.Children(1);
    check(isscalar(cm.Children) && string(item.Text) == "Clear sort (Unit, descending)" && item.Enable == "on", ...
        'right-click offers to clear the sort, naming it');
    item.MenuSelectedFcn(item, []);
    p = AppPrefs.getpref(g, 'TableSorts');
    check(~TableSort.isSorted(app.tableSort("Review")) && ~isfield(p, 'Review') ...
        && isequal(cell2mat(app.ReviewUnitsTable.Data(:, 1)), [0; 1; 2]), 'Clear sort: cluster order again, and the preference goes');
    app.onTableSortMenu(cm, "Review");
    check(string(cm.Children(1).Text) == "Clear sort" && cm.Children(1).Enable == "off", 'with no sort the item is off');
    app.onReviewAllUnits();
end

if S.sec("4a3", "Review tab: any of the dataset's sorts")
    dR = app.currentDataset();
    outA = string(dR.outputFolder());
    ksA = fullfile(outA, 'kilosort4');
    siA = fullfile(outA, 'si_tridesclous2');         % a SpikeInterface sort: good / mua by the criteria
    makePhyFixture(ksA, Fs, ChannelMap=[0 1 2 3], PhyCurated=false);
    makePhyFixture(siA, Fs, ChannelMap=[0 1 2 3], PhyCurated=false);
    delete(fullfile(siA, 'cluster_KSLabel.tsv'));
    fid = fopen(fullfile(siA, 'cluster_SILabel.tsv'), 'w'); fprintf(fid, 'cluster_id\tSILabel\n0\tgood\n1\tmua\n2\tmua\n'); fclose(fid);
    copyfile(fullfile(siA, 'cluster_SILabel.tsv'), fullfile(siA, 'cluster_group.tsv'));
    app.syncReviewDataset();
    key = @(p) EphysDataset.pathKey(string(p));
    drow = @() find(app.ReviewDatasetRows == app.SelectedDatasetIdx, 1);
    sortCell = @() string(app.ReviewDatasetTable.Data{drow(), 2});
    labels = @() string({app.ReviewSorts.label});
    pick = @(name) pickReviewSort(app, drow(), name);   % the Sort cell, then Load dataset
    L = labels();
    N = string({app.ReviewSorts.name});
    fmt = string(app.ReviewDatasetTable.ColumnFormat{2});
    check(numel(L) == 3 && L(1) == "pinned " + phyDir + ": Kilosort4, 3 units - in use" ...
        && L(2) == "kilosort4: Kilosort4, 3 units" && L(3) == "si_tridesclous2: tridesclous2 (SpikeInterface), 3 units" ...
        && ~isprop(app, 'ReviewSortDropDown') && sortCell() == "(in use)" && fmt(1) == "(in use)" && all(ismember(N, fmt)) ...
        && key(app.ReviewData.folder) == key(phyDir) && app.ReviewData.sorter == "kilosort4" ...
        && any(string(app.ReviewSummaryLabel.Text) == "Sorter  : Kilosort4; groups curated in phy") ...
        && app.ReviewUseSortButton.Enable == "off", ...
        'the Datasets table''s Sort cell offers (in use) and the dataset''s sorts, and reads (in use): its own sort (pinned, loaded) is shown; Use this sort is off for the sort in use');
    dsRow = @() app.ReviewDatasetTable.Data(app.ReviewDatasetRows == app.SelectedDatasetIdx, :);
    C = dsRow();
    pst = EphysDataset.phyStatus(phyDir);
    check(size(C, 1) == 1 && string(C{1}) == dR.Name && string(C{3}) == "kilosort4" && isequal([C{4:6}], [3 1 1]) ...
        && string(C{7}) == string(pst.saved, 'yyyy-MM-dd HH:mm') && isequal(C{8}, 3) ...
        && isequal(app.ReviewDatasetRows(app.ReviewDatasetTable.Selection), app.SelectedDatasetIdx), ...
        'the Datasets table''s row: the sort in use''s sorter, its clusters and phy''s good / mua, when phy saved it, the dataset''s three sorts');
    phyCur = app.ReviewPhyButton.Text;
    app.onReviewSortEdited(struct('Indices', [drow() 2], 'NewData', char(N(3))));
    check(isempty(app.ReviewData) && key(app.ReviewFolderField.Value) == key(siA) && sortCell() == N(3) ...
        && app.ReviewLoadButton.Enable == "on" && contains(string(app.ReviewSummaryLabel.Text), "si_tridesclous2") ...
        && contains(string(app.ReviewSummaryLabel.Text), "Press Load dataset"), ...
        'picking a sort in the Sort cell names it in the folder field and the summary, and reads nothing until Load dataset');
    pick(N(3));
    R = app.ReviewData;
    check(phyCur == "Open in phy (curated)" && app.ReviewPhyButton.Text == "Open in phy" ...
        && ~isequal(app.ReviewPhyButton.BackgroundColor, [0.16 0.52 0.28]), ...
        'the Review tab''s Open in phy is green "(curated)" for the phy-curated sort, plain again for an uncurated one');
    check(key(R.folder) == key(siA) && key(app.ReviewFolderField.Value) == key(siA) && R.sorter == "tridesclous2" ...
        && R.groupSource == "spikeinterface" && R.nGood == 1 && R.nMua == 2 ...
        && R.unitLabel(R.clusterID == 0) == "su000_recA_260101T1200" && isfield(R.units, 'presenceRatio') && R.qc.has ...
        && any(string(app.ReviewSummaryLabel.Text) == "Sorter  : tridesclous2 (SpikeInterface); groups by the good-unit criteria (SILabel)") ...
        && contains(string(app.StatusBar.Text), "tridesclous2 (SpikeInterface) sort") && sortCell() == N(3) && numel(app.ReviewSorts) == 3 ...
        && app.ReviewUseSortButton.Enable == "on", ...
        'picking the SpikeInterface sort in the Sort cell and pressing Load dataset loads it: full unit labels, its good / mua groups, quality metrics; the summary names the sorter; Use this sort is on');
    check(key(dR.sortingResultsDir()) == key(phyDir), 'picking a sort to review changes nothing the other steps read');
    otherDir = fullfile(root, 'phy_other');
    copyfile(phyDir, otherDir);
    app.ReviewFolderField.Value = otherDir;
    app.loadReviewResults();
    check(key(app.ReviewData.folder) == key(otherDir) && app.ReviewUseSortButton.Enable == "on" && numel(app.ReviewSorts) == 3, ...
        'a folder loaded with Load or Browse... is shown, not added to the dataset''s sorts');
    pick("(in use)");
    check(numel(app.ReviewSorts) == 3 && key(app.ReviewData.folder) == key(phyDir) && sortCell() == "(in use)", ...
        'picking (in use) shows the dataset''s own sort again');
    pick(N(2));
    app.syncReviewDataset();
    check(key(app.ReviewData.folder) == key(ksA) && sortCell() == N(2), 'a dataset change shows the sort its Sort cell picked');
    n0 = app.ReviewDatasetTable.Data;
    app.onReviewSortEdited(struct('Indices', [drow() 2], 'NewData', 'no_such_sort'));
    check(key(app.ReviewData.folder) == key(ksA) && isequal(app.ReviewDatasetTable.Data, n0), 'a name the dataset has no sort of is refused');
    pick(N(3));
    app.onReviewUseSort();
    L = labels();
    T = app.DatasetsTable.Data;
    m = readJsonFile(dR.manifestFile());
    check(key(dR.SortingDir) == key(siA) && string(m.sorting.source) == "manual" && key(m.sorting.results_dir) == key(siA) ...
        && endsWith(T.Sorting(T.DatasetIdx == app.SelectedDatasetIdx), ", manual folder") ...
        && numel(L) == 2 && L(1) == "pinned si_tridesclous2: tridesclous2 (SpikeInterface), 3 units - in use" ...
        && L(2) == "kilosort4: Kilosort4, 3 units" && sortCell() == "(in use)" && key(app.ReviewData.folder) == key(siA) ...
        && app.ReviewUseSortButton.Enable == "off" && contains(string(app.SortResultsLabel.Text), "si_tridesclous2"), ...
        'Use this sort pins the SpikeInterface sort to the dataset (its manifest, the Project table, the Sorting tab); its Sort cell reads (in use) again');
    C = dsRow();
    check(string(C{3}) == "tridesclous2" && isequal([C{4:6}], [3 1 2]) && isempty(C{7}) && isequal(C{8}, 2), ...
        'after Use this sort the Datasets table''s row shows the new sort in use: its sorter, the sorter''s good / mua, no phy save, two sorts');
    pick(app.ReviewSorts(2).name);   % kilosort4: the run folder of the config's sorter
    app.onReviewUseSort();
    L = labels();
    m = readJsonFile(dR.manifestFile());
    check(dR.SortingDir == "" && string(m.sorting.source) == "auto" && key(dR.sortingResultsDir()) == key(ksA) ...
        && numel(L) == 2 && L(1) == "kilosort4: Kilosort4, 3 units - in use" && app.ReviewUseSortButton.Enable == "off", ...
        'Use this sort on the config sorter''s own run folder clears the pin (auto) instead of pinning it');
    dR.SortingDir = phyDir;
    app.saveManifests(dR);
    app.syncReviewDataset();
    dR.SortingDir = fullfile(root, 'not_there');
    app.syncReviewDataset();
    L = labels();
    check(isempty(app.ReviewData) && contains(string(app.ReviewSummaryLabel.Text), "not there now") ...
        && numel(L) == 3 && endsWith(L(1), ": not there now - in use") ...
        && key(app.ReviewFolderField.Value) == key(dR.SortingDir), ...
        'a pinned folder that is not there clears the tab; its sorts are still listed; the folder field names it');
    app.ReviewFolderField.Value = siA;
    app.loadReviewResults();
    check(key(app.ReviewData.folder) == key(siA), '...and Load still takes one of them');
    dR.SortingDir = "";
    app.syncReviewDataset();
    L = labels();
    check(numel(L) == 2 && L(1) == "kilosort4: Kilosort4, 3 units - in use" && key(app.ReviewData.folder) == key(ksA), ...
        'unpinned, the Sorter''s run folder (kilosort4) is the dataset''s own sort');
    rmdir(ksA, 's'); rmdir(siA, 's'); rmdir(otherDir, 's');
    app.syncReviewDataset();
    check(isempty(app.ReviewData) && contains(string(app.ReviewSummaryLabel.Text), "no sorted output yet") ...
        && isempty(app.ReviewSorts) && strcmp(app.ReviewFolderField.Value, '') && app.ReviewLoadButton.Enable == "off", ...
        'a dataset without sorted output clears the tab and the folder field, so Load cannot bring back the previous sort; Load dataset is off');
    dR.SortingDir = phyDir;
    app.syncReviewDataset();
    check(isscalar(app.ReviewSorts) && key(app.ReviewData.folder) == key(phyDir), 'with the extra sorts gone, only the pinned sort is listed');
end

if S.sec("4a4", "Review tab: the Shanks row, shank colors, the shank plot's options kept")
    app.syncReviewDataset();
    shb = app.ReviewShankButtons;
    check(isscalar(shb) && shb.UserData == 0 && shb.Value && isempty(app.ReviewShankAllButton), ...
        'a sort on one shank: one Shanks button, on, and no All');
    shDir = fullfile(root, 'phy_shanks');            % the fixture's units on two shanks
    makePhyFixture(shDir, Fs, ChannelMap=[0 1 2 3], Shanks=[1 1 2 2], SettingsJson=true);
    app.ReviewFolderField.Value = shDir;
    app.loadReviewResults();
    R = app.ReviewData;
    shb = app.ReviewShankButtons;
    pal = [0.00 0.45 0.74; 0.13 0.55 0.13];          % shankPalette's first two rows, as the Artifacts plot's
    rb = findobj(app.ReviewRateAxes, 'Type', 'bar');
    [~, si] = ismember(R.shank, [1 2]);
    check(isequal([shb.UserData], [1 2]) && all([shb.Value]) && isequal(shb(1).BackgroundColor, pal(1, :)) ...
        && isequal(shb(2).BackgroundColor, pal(2, :)) && strcmp(app.ReviewShankAllButton.Enable, 'off') ...
        && size(app.ReviewUnitsTable.Data, 1) == 3 && isscalar(rb) && isequal(rb.CData, pal(si, :)) ...
        && all(contains(string(app.ReviewShankAxes.XTickLabel), "\color[rgb]")), ...
        'two shanks: a button each in the Artifacts plot''s shank colors, all on; the firing-rate bars and shank labels in the same colors');
    shb(2).Value = false;
    shb(2).ValueChangedFcn(shb(2), []);
    on1 = R.clusterID(R.shank == 1);
    ids = cell2mat(app.ReviewUnitsTable.Data(:, 1));
    rb = findobj(app.ReviewRateAxes, 'Type', 'bar');
    check(isequal(sort(ids(:)), sort(on1(:))) && numel(rb.YData) == numel(on1) && numel(app.ReviewShankAxes.XTick) == 1 ...
        && string(app.ReviewRateAxes.Subtitle.String) == "on shank 1" && string(app.ReviewAmpAxes.Subtitle.String) == "on shank 1" ...
        && isequal(shb(2).FontColor, pal(2, :)) && strcmp(app.ReviewShankAllButton.Enable, 'on') ...
        && any(string(app.ReviewSummaryLabel.Text) == "Total units : 3"), ...
        'a shank toggled off: the table and plots show the other shank''s units; its button keeps its color in its text; the summary counts every unit');
    shb(1).Value = false;
    shb(1).ValueChangedFcn(shb(1), []);
    check(shb(1).Value, 'the last shank shown stays on');
    allB = app.ReviewShankAllButton;
    allB.ButtonPushedFcn(allB, []);
    check(all([shb.Value]) && size(app.ReviewUnitsTable.Data, 1) == 3, 'All shows every shank''s units again');
    u2 = find(R.shank == 2, 1);
    app.ReviewSelectedUnit = u2;
    shb(2).Value = false;
    shb(2).ValueChangedFcn(shb(2), []);
    check(app.ReviewSelectedUnit == 0, 'a focused unit on a shank hidden is let go');
    app.loadReviewResults();
    check(isequal(app.ReviewShankButtons, shb) && ~shb(2).Value && size(app.ReviewUnitsTable.Data, 1) == numel(on1), ...
        'the same sort, or another on the same probe and shanks, keeps the shanks hidden');
    app.syncReviewDataset();                          % the dataset's own sort: one shank
    app.ReviewFolderField.Value = shDir;
    app.loadReviewResults();
    shb = app.ReviewShankButtons;
    check(isequal([shb.UserData], [1 2]) && all([shb.Value]), 'other shanks: every shank shown again');
    app.ReviewShankSpikesCheckBox.Value = false; app.ReviewShankCountSpinner.Value = 250;
    app.ReviewShankBandDropDown.Value = 'SEM';
    app.savePreferences();
    v = AppPrefs.getpref(g, 'ReviewShankOptions');
    check(isequal(v, struct('spikes', false, 'count', 250, 'mean', true, 'band', 'SEM')), ...
        'the shank plot''s Spikes, count, Mean and band are saved as a preference');
    app.ReviewShankSpikesCheckBox.Value = true; app.ReviewShankCountSpinner.Value = 100;
    app.ReviewShankBandDropDown.Value = 'SD';
    app.savePreferences();
    app.syncReviewDataset();
    rmdir(shDir, 's');
end

if S.sec("4b3", "Run tab: the run diagram")
    D = app.RunDiagramHTML.Data;
    st = [D.steps.state];
    check(app.RunDiagramPanel.Visible == "on" && isequal(app.RunSplitGrid.ColumnWidth, {'3x', '1x'}) ...
        && contains(string(app.RunDiagramHTML.HTMLSource), "function setup(htmlComponent)") ...
        && isequal([D.steps.key], EphysPipelineConfig.StepNames) && D.phase == "done" ...
        && st(6) == "done" && D.steps(6).pct == 100 && D.steps(6).summary ~= "" && all(st([1:5 7 8]) == "off") ...
        && D.steps(1).label == "not in this run", ...
        'the run diagram is always shown, a quarter of the right side, its page loaded, on the last run: Spikes done at 100%');
    app.resetRunDiagram(["probe" "signals" "spikes"], false);
    D = app.RunDiagramHTML.Data;
    check(D.phase == "running" && all([D.steps([1 5 6]).state] == "queued") && D.steps(3).state == "off" ...
        && D.headline == "Starting...", 'a run starts with its steps waiting and the others not in it');
    app.updateRunDiagram(ev("probe", "", 0, 4, 0, 1, "starting"));
    app.updateRunDiagram(ev("signals", "", 0, 4, 0, 1, "starting"));
    app.updateRunDiagram(ev("signals", "recB", 2, 4, 1, 2, "LFP"));
    D = app.RunDiagramHTML.Data;
    s = D.steps(5);
    check(D.steps(1).state == "done" && D.steps(1).pct == 100 && s.state == "running" && s.pct == 37.5 ...
        && s.now == "Dataset 2 of 4: recB" && s.msg == "LFP" && D.steps(6).state == "queued" ...
        && D.headline == "Step 2 of 3: Signals", ...
        'an event makes its step the one underway at (index - 1 + done/total) / count, the steps before it done');
    app.updateRunDiagram(ev("signals", "recA", 1, 4, 0, 1, "late"));
    check(app.RunDiagramHTML.Data.steps(5).pct == 37.5, 'a step''s percentage never goes back');
    Rd = EphysPipeline.emptyResults();
    Rd(1:2, :) = {"signals", "recA", "done", "", "", 1; "signals", "recB", "canceled", "", "", 1};
    app.finishRunDiagram(Rd, "canceled", "");
    D = app.RunDiagramHTML.Data;
    check(D.phase == "canceled" && D.steps(5).state == "canceled" && D.steps(5).pct == 37.5 ...
        && D.steps(6).state == "notrun" && D.steps(5).summary == "1 done, 1 canceled" ...
        && startsWith(D.headline, "Canceled during Signals"), ...
        'a cancel leaves its step at the percentage reached, with its counts, and the later steps not run');
    % Artifacts and background sorting run together, dataset by dataset.
    sKeep = app.Config.Sorting;
    sBg = sKeep; sBg.Execution = "background"; sBg.DryRun = false;
    app.Config.Sorting = sBg;
    app.resetRunDiagram(["artifacts" "sorting" "signals"], false);
    D = app.RunDiagramHTML.Data;
    check(contains(D.steps(4).what, "each starts once its dataset's artifacts are found"), ...
        'background sorting with the artifacts step: the Sorting box says each sort starts once its artifacts are found');
    app.updateRunDiagram(ev("artifacts", "", 0, 2, 0, 1, "starting"));
    app.updateRunDiagram(ev("sorting", "", 0, 2, 0, 1, "starting"));
    app.updateRunDiagram(ev("artifacts", "recA", 1, 2, 1, 1, "detecting"));
    app.updateRunDiagram(ev("sorting", "recA", 1, 2, 1, 2, "writing the .bin"));
    app.updateRunDiagram(ev("artifacts", "recB", 2, 2, 0, 1, "detecting"));
    D = app.RunDiagramHTML.Data;
    check(all([D.steps(3:4).state] == "running") && D.steps(3).now == "Dataset 2 of 2: recB" ...
        && D.headline == "Steps 1 and 2 of 3: Artifacts and Sorting", ...
        'a sorting event leaves the artifacts step underway: both run, and the headline names both');
    app.updateRunDiagram(ev("sorting", "recB", 2, 2, 1, 2, "launching"));
    D = app.RunDiagramHTML.Data;
    check(D.steps(3).state == "done" && D.steps(3).pct == 100 && D.steps(4).state == "running", ...
        'the sort of the last dataset: its artifacts step is done');
    app.Config.Sorting = sKeep;
    app.resetRunDiagram(["artifacts" "sorting"], true);
    app.updateRunDiagram(ev("sorting", "recA", 1, 2, 0, 2, "writing run files"));
    check(app.RunDiagramHTML.Data.steps(3).state == "done", 'a rehearsal runs the steps one after the other');
    app.resetRunDiagram();
    app.RunSignalsCheckBox.Value = true;
    app.RunSignalsCheckBox.ValueChangedFcn(app.RunSignalsCheckBox, []);   % as a click would
    D = app.RunDiagramHTML.Data;
    check(D.phase == "idle" && D.steps(1).label == "will run" && D.steps(5).label == "will run" ...
        && D.steps(3).label == "off" && startsWith(D.headline, "Ready: "), ...
        'before a run it previews the ticked steps and follows the checklist');
    app.RunSignalsCheckBox.Value = false;
    app.RunSignalsCheckBox.ValueChangedFcn(app.RunSignalsCheckBox, []);
    check(app.RunDiagramHTML.Data.steps(5).label == "off", 'unticking a step takes it out of the preview');
end

if S.sec("4b4", "Run tab: the results table fills as the Run goes")
    % As runPipeline leaves them: the pipeline running, the table showing its rows.
    pipe = app.buildPipeline();
    app.Pipe = pipe;
    app.RunActive = true;
    app.showRunResults(EphysPipeline.emptyResults());
    app.onPipelineProgress(ev("probe", "", 0, 1, 0, 1, "starting"));
    pipe.addResult("probe", "recA_260101_120000", "ok", "");
    app.onPipelineProgress(ev("behavior", "", 0, 1, 0, 1, "starting"));
    R = app.RunResultsTable.Data;
    check(height(R) == 1 && R.Step == "probe" && R.Status == "ok", ...
        'a row the pipeline records reaches the results table at the next progress event');
    R.Message(1) = "left as it is";
    app.RunResultsTable.Data = R;
    app.onPipelineProgress(ev("behavior", "recA_260101_120000", 1, 1, 0.5, 1, "matching"));
    check(app.RunResultsTable.Data.Message(1) == "left as it is", ...
        'an event that adds no row leaves the table alone (it is not rebuilt at every event)');
    pipe.addResult("sorting", "recA_260101_120000", "launched", "background run", "X:/out/kilosort4", 1);
    app.markKSResult("recA_260101_120000", "X:/out/kilosort4", "done", "Kilosort4 finished", 4);
    R = app.RunResultsTable.Data;
    check(height(R) == 2 && R.Status(2) == "done" && R.Seconds(2) == 5 && R.Message(1) == "" ...
        && pipe.Results.Status(2) == "done", ...
        'a row the monitor restates during the Run reaches the table at once, as the pipeline has it');
    app.resetRunDiagram(["behavior" "spikes"], false);
    app.RunStepClock = ProgressClock(MinSeconds=0);   % an estimate at once, not after 5 s
    app.RunClockStep = "behavior";
    app.onPipelineProgress(ev("behavior", "recA_260101_120000", 1, 2, 0.5, 1, "matching"));
    t1 = string(app.RunTimeLabel.Text);
    app.onPipelineProgress(ev("spikes", "", 0, 1, 0, 1, "starting"));
    t2 = string(app.RunTimeLabel.Text);
    app.RunStepClock = ProgressClock(MinSeconds=0);
    app.onPipelineProgress(ev("spikes", "recA_260101_120000", 1, 1, 0.5, 1, "detecting"));
    t3 = string(app.RunTimeLabel.Text);
    sepDot = " " + string(char(183)) + " ";
    check(startsWith(t1, "a few seconds left in this step, then 1 more step" + sepDot) && endsWith(t1, " s elapsed") ...
        && ~contains(t2, "left") && endsWith(t2, " s elapsed") && app.RunClockStep == "spikes" ...
        && startsWith(t3, "a few seconds left in the run" + sepDot), ...
        sprintf(['the time line: the step''s time left and the steps after it, then the run''s elapsed time; a new ' ...
        'step starts its own clock (no estimate yet); on the last step the time left is the run''s ("%s" / "%s" / "%s")'], t1, t2, t3));
    app.resetRunDiagram();
    app.Pipe = [];
    app.RunActive = false;
end

if S.sec("4c", "Run tab: resource monitoring")
    check(app.RunMonitorPanel.Visible == "on" && isequal(app.RunLeftGrid.RowHeight, {'1x', 'fit'}), ...
        'the resource panel is always shown under the Steps panel');
    check(app.RunBehaviorCheckBox.Parent.Scrollable == "on", ...
        'the Steps panel scrolls when the window is too short for its checklist');
    smp = struct('t', '2026-09-18T10:41:21', 'cpu', 37.2, 'memUsedGB', 12.3, 'memTotalGB', 31.7, ...
        'disk', 95, 'diskName', '1 D:', 'readMBs', 80.2, 'writeMBs', 12.5, ...
        'gpus', struct('index', {0 1}, 'name', {'A' 'B'}, 'util', {28 61}, 'memUsedMB', {869 1024}, 'memTotalMB', {4094 8192}), ...
        'gpuNote', '');
    app.showResourceSample(smp);
    tx = string({app.RunMonitorTexts.Text});
    check(isequal(tx, ["37%" "12.3 / 31.7 GB" "95%  93 MB/s" "61%  1.0/8.0 GB"]) ...
        && isequal(app.RunMonitorBars(3).Children(1).BackgroundColor, [0.9 0.45 0.1]) ...
        && isequal(app.RunMonitorBars(1).Children(1).BackgroundColor, [0.25 0.55 0.85]) ...
        && contains(app.RunMonitorTexts(3).Tooltip, "1 D:") && contains(app.RunMonitorTexts(4).Tooltip, "GPU 0 A"), ...
        'a sample shows each figure, the busiest GPU, and a bar at 90% or more in orange');
    smp.gpus = []; smp.gpuNote = 'nvidia-smi not found'; smp.cpu = [];
    app.showResourceSample(smp);
    check(app.RunMonitorTexts(4).Text == "n/a" && contains(app.RunMonitorTexts(4).Tooltip, "not found") ...
        && app.RunMonitorTexts(1).Text == "n/a", 'a missing reading shows n/a and says why');
    app.stopResourceMonitor();   % an earlier Validate / Plan showed the Run tab, which started it
    app.selectTab(app.TabProject);
    check(isempty(app.ResourceMonitorTimer) && app.ResourceMonitor.dir == "", ...
        'stopped, there is no sampler and no timer, and another tab showing does not start them');
    app.selectTab(app.TabRun);
    dirMon = app.ResourceMonitor.dir;
    check(isfolder(dirMon) && strcmp(app.ResourceMonitorTimer.Running, 'on'), ...
        'showing the Run tab starts the sampler and the timer');
    t0 = tic;
    while toc(t0) < 20 && ~startsWith(string(app.RunMonitorNote.Text), "Sampled every")
        pause(0.5);
    end
    tx = string({app.RunMonitorTexts.Text});
    check(startsWith(string(app.RunMonitorNote.Text), "Sampled every") && endsWith(tx(1), "%") ...
        && endsWith(tx(2), " GB"), sprintf('live samples arrive within %.0f s', toc(t0)));
    app.stopResourceMonitor();
    t0 = tic;
    while toc(t0) < 10 && isfolder(dirMon)
        pause(0.5);
    end
    check(isempty(app.ResourceMonitorTimer) && ~isfolder(dirMon), ...
        'stopped, the timer is gone and the sampler exits and removes its folder');
end

if S.sec("4d", "Clean up tab")
    % The Artifacts tab's strip builds the recording's envelope (3a0f and the
    % other Artifacts sections), and with ICA on its components' (3a0e); the
    % counts below start without them.
    if ~isempty(app.ArtEnvelope); delete(app.ArtEnvelope); end
    if ~isempty(app.ArtICAEnvelope); delete(app.ArtICAEnvelope); end
    oldEnv = dir(fullfile(app.Project.Datasets(1).outputFolder(), '*_envelope_*'));
    arrayfun(@(f) delete(fullfile(f.folder, f.name)), oldEnv);
    ksRoot = app.Project.Datasets(1).kilosortDir();   % under the OutputRoot
    ksOut = ksRoot;
    if ~isfolder(ksOut); mkdir(ksOut); end
    fid = fopen(fullfile(ksOut, 'temp_wh.dat'), 'w'); fwrite(fid, zeros(1, 512, 'int16'), 'int16'); fclose(fid);
    app.selectTab(app.TabCleanup);
    check(contains(app.CleanupScopeLabel.Text, "1 dataset") && app.CleanupRunButton.Enable == "off" ...
        && isempty(app.CleanupPlan), 'the tab says which datasets it acts on; nothing can be removed before a Preview');
    app.onCleanupPreview();
    P = app.CleanupPlan;
    rawRow = P(P.File == string(fullfile(f1, 'recA.rhd')), :);
    check(height(P) > 2 && isequal(P.Action(P.File == string(fullfile(ksOut, 'temp_wh.dat'))), "remove") ...
        && rawRow.Action == "keep" && contains(rawRow.Reason, "no source copy") ...
        && app.CleanupRunButton.Enable == "on" && startsWith(app.CleanupSummaryLabel.Text, "Would remove 1 file(s)") ...
        && size(app.CleanupTable.Data, 1) == height(P) && isfile(fullfile(ksOut, 'temp_wh.dat')), ...
        'Preview lists every file as Remove or Keep (a raw recording without a copy record stays) and deletes nothing');
    check(app.CleanupTable.ColumnSortable && isequal(P.Include, P.Action == "remove") ...
        && isequal(app.CleanupSubjectDropDown.Items, [{'All subjects'}; cellstr(unique(P.Subject))].'), ...
        'the columns sort, every Remove file starts ticked and the Subject ID list holds the plan''s subjects');
    check(ismember("Date", string(P.Properties.VariableNames)) && all(~cellfun(@isempty, regexp(cellstr(P.Date), '^\d{4}-\d{2}-\d{2}$', 'once'))) ...
        && isequal(string(app.CleanupTable.ColumnName(4:5)).', ["Subject" "Date"]) && isequal(string(app.CleanupTable.Data(:, 5)), P.Date(app.CleanupRowMap)), ...
        'each file row carries its dataset''s Date next to its Subject');
    app.CleanupShowKeptCheckBox.Value = false;
    app.refreshCleanupTable();
    check(size(app.CleanupTable.Data, 1) == 1 && isequal(app.CleanupTable.Data(1, 1:2), {true, 'Remove'}), ...
        'unticking Show the files that remain leaves only the Remove rows');
    app.CleanupShowKeptCheckBox.Value = true;
    app.CleanupSearchField.Value = 'temp_wh\.dat$';
    app.refreshCleanupTable();
    check(size(app.CleanupTable.Data, 1) == 1 && startsWith(app.CleanupShownLabel.Text, "Showing 1 of"), ...
        'the regexp search shows only the matching files');
    app.CleanupSearchField.Value = 'no-such-file';
    app.refreshCleanupTable();
    check(isempty(app.CleanupTable.Data) && isequal(app.CleanupSearchField.BackgroundColor, [1.00 0.85 0.85]), ...
        'a search matching no file empties the table and is flagged');
    app.CleanupSearchField.Value = '';
    app.CleanupSubjectDropDown.Value = app.CleanupSubjectDropDown.Items{end};
    app.refreshCleanupTable();
    check(size(app.CleanupTable.Data, 1) == nnz(P.Subject == string(app.CleanupSubjectDropDown.Value)), ...
        'the Subject ID list shows only that subject''s files');
    app.CleanupSubjectDropDown.Value = 'All subjects';
    app.refreshCleanupTable();
    r = find(strcmp(app.CleanupTable.Data(:, 2), 'Remove'));
    app.onCleanupFileTicked(struct('Indices', [r 1], 'NewData', false));
    check(~app.CleanupPlan.Include(app.CleanupRowMap(r)) && app.CleanupRunButton.Enable == "off" ...
        && contains(app.CleanupSummaryLabel.Text, "Would remove 0 file(s)"), ...
        'unticking the only Remove file leaves nothing to remove');
    k = find(strcmp(app.CleanupTable.Data(:, 2), 'Keep'), 1);
    app.CleanupTable.Data{k, 1} = true;
    app.onCleanupFileTicked(struct('Indices', [k 1], 'NewData', true));
    check(~app.CleanupTable.Data{k, 1} && ~any(app.CleanupPlan.Include(app.CleanupPlan.Action == "keep")), ...
        'a Keep file cannot be ticked');
    app.onCleanupSelect("all");
    check(app.CleanupPlan.Include(app.CleanupRowMap(r)) && app.CleanupRunButton.Enable == "on", 'All visible ticks the Remove files shown');
    app.onCleanupSelect("invert");
    check(~any(app.CleanupPlan.Include), 'Invert visible flips them');
    app.onCleanupSelect("all");
    app.CleanupSearchField.Value = 'no-such-file';
    app.refreshCleanupTable();
    app.onCleanupSelect("only");
    check(~any(app.CleanupPlan.Include), 'Only visible with nothing shown unticks every hidden file');
    app.CleanupSearchField.Value = '';
    app.refreshCleanupTable();
    app.onCleanupSelect("all");
    app.onCleanupSelect("none");
    check(~any(app.CleanupPlan.Include) && app.CleanupRunButton.Enable == "off", 'None visible unticks what is shown');
    app.onCleanupSelect("all");
    app.TableSorts.Cleanup = struct('column', "File", 'direction', "descend");   % as a click on File leaves it
    app.refreshCleanupTable();
    D = app.CleanupTable.Data;
    tempFile = string(fullfile(ksOut, 'temp_wh.dat'));
    L = lower(string(D(:, 8)));
    check(isequal(L, sort(L, 'descend')) && isequal(string(D(:, 8)), app.CleanupPlan.File(app.CleanupRowMap)), ...
        'a remembered sort orders the preview, and each row still maps to its own file in the plan');
    r = find(string(D(:, 8)) == tempFile);
    app.onCleanupFileTicked(struct('Indices', [r 1], 'NewData', false));
    check(~app.CleanupPlan.Include(app.CleanupPlan.File == tempFile) && nnz(app.CleanupPlan.Include) == nnz(P.Action == "remove") - 1, ...
        'a tick in the sorted table reaches its own file and no other');
    app.onCleanupSelect("all");
    app.clearTableSort("Cleanup");
    check(isequal(app.CleanupRowMap, (1:height(app.CleanupPlan)).'), 'Clear sort: the plan''s order again');
    app.CleanupSorterCopyCheckBox.Value = false;
    app.onCleanupSettingsChanged();
    check(isempty(app.CleanupPlan) && app.CleanupRunButton.Enable == "off" && contains(app.CleanupSummaryLabel.Text, "Preview again"), ...
        'changing the kinds to remove discards the preview until Preview is pressed again');
    d1 = app.Project.Datasets(1);
    envFile = string(fullfile(d1.outputFolder(), d1.Name + "_envelope_recording.dat"));
    fid = fopen(envFile, 'w'); fwrite(fid, zeros(1, 256, 'uint8'), 'uint8'); fclose(fid);
    app.onCleanupPreview();
    P = app.CleanupPlan;
    check(app.CleanupEnvelopeCheckBox.Value && isequal(P.Category(P.File == envFile), "envelope") ...
        && isequal(P.Action(P.File == envFile), "remove") && isequal(P.Action(P.File == tempFile), "keep") ...
        && contains(P.What(P.File == envFile), "envelope of the recording"), ...
        'Visualize''s envelopes are ticked by default: <Name>_envelope_<what>.dat goes as a display cache');
    app.CleanupEnvelopeCheckBox.Value = false;
    app.onCleanupSettingsChanged();
    app.onCleanupPreview();
    P = app.CleanupPlan;
    check(isequal(P.Action(P.File == envFile), "keep") && contains(P.Reason(P.File == envFile), "not selected"), ...
        'unticked, the envelopes stay');
    check(numel(app.CleanupStepCheckBoxes) == 6 && isequal(string({app.CleanupStepCheckBoxes.Tag}), ...
        ["sorting" "signals" "spikes" "behavior" "artifacts" "export"]) && ~any([app.CleanupStepCheckBoxes.Value]) ...
        && string(app.CleanupMethodDropDown.Value) == "delete" && app.CleanupDestField.Enable == "off" ...
        && string(app.CleanupIfExistsDropDown.Value) == "skip" && app.CleanupIfExistsDropDown.Enable == "off" ...
        && app.CleanupRunButton.Text == "Delete files...", ...
        'one box per step that writes files, none ticked; files are deleted by default and the folder field is off');
    writelines('{"state": "done"}', fullfile(ksRoot, 'ks4_status.json'));
    app.CleanupStepCheckBoxes(1).Value = true;   % Sorting
    app.onCleanupSettingsChanged();
    app.onCleanupPreview();
    P = app.CleanupPlan;
    inKs = startsWith(P.File, string(ksRoot) + filesep);
    check(nnz(inKs) == 2 && all(P.Action(inKs) == "remove") && all(P.Step(inKs) == "sorting") ...
        && ~any(P.Action(~inKs & P.Step ~= "sorting") == "remove"), ...
        'ticking Sorting marks everything in the kilosort4 folder Remove, and nothing outside the step''s files');
    app.CleanupMethodDropDown.Value = 'move';
    app.onCleanupMethodChanged();
    check(app.CleanupDestField.Enable == "on" && app.CleanupIfExistsDropDown.Enable == "on" ...
        && app.CleanupRunButton.Text == "Move files..." && ~isempty(app.CleanupPlan) ...
        && isempty(app.CleanupMove) && numel(app.CleanupTable.ColumnName) == 9 ...
        && contains(app.CleanupSummaryLabel.Text, "Choose the folder"), ...
        'Move to a folder turns the folder field and If a file is already there on and keeps the preview; no folder, no check');
    app.CleanupDestField.Value = fullfile(proj, 'moved');
    app.onCleanupRun();   % refused with an alert, before any confirmation
    check(all(isfile(P.File(inKs))) && ~isfolder(fullfile(proj, 'moved')), ...
        'a folder inside the project root is refused and nothing moves');
    if ispc   % OutputTransfer runs on Windows only
        X = OutputTransfer(fullfile(root, 'transfer_open'));   % not closed: a Run's copies still going
        app.Transfers = X;
        capWas = AppDialog.capture(true);
        AppDialog.captured(Clear=true);
        app.onCleanupRun();   % the folder above is refused too, should this check be gone: no confirmation opens
        A = AppDialog.captured(Clear=true);
        AppDialog.capture(capWas);
        app.Transfers = OutputTransfer.empty(1, 0);
        check(isscalar(A) && A.Title == "Clean up" && startsWith(A.Message, "Outputs are still being copied") ...
            && all(isfile(P.File(inKs))), ...
            'while a Run''s outputs are still being copied, Clean up is refused and nothing is removed');
    end
    moveDest = fullfile(root, 'moved');
    k1 = find(inKs, 1);   % one of the files to move is in the folder already
    there = string(fullfile(moveDest, P.Key(k1), extractAfter(P.File(k1), strlength(P.Root(k1)) + 1)));
    mkdir(fileparts(there));
    fid = fopen(there, 'w'); fwrite(fid, uint8([1 2 3])); fclose(fid);
    app.CleanupDestField.Value = moveDest;
    app.onCleanupMethodChanged();   % as the folder field's ValueChangedFcn
    M = app.CleanupMove;
    D = app.CleanupTable.Data;
    row = string(D(:, 8)) == P.File(k1);
    check(~isempty(M) && M.Taken(k1) == "file" && nnz(M.Taken ~= "") == 1 && isequal(app.CleanupTable.ColumnName{10}, 'In the folder') ...
        && startsWith(string(D{row, 10}), "Already there (3 B") && endsWith(string(D{row, 10}), "skipped, it stays here") ...
        && all(string(D(~row, 10)) == "") && contains(app.CleanupSummaryLabel.Text, "1 of the files to move are already in the folder") ...
        && contains(app.CleanupSummaryLabel.Text, "1 would be skipped"), ...
        'a folder holding one of the files: the In the folder column and the summary say so, and it is skipped by default');
    app.CleanupIfExistsDropDown.Value = 'overwrite';
    app.onCleanupMethodChanged();
    D = app.CleanupTable.Data;
    check(endsWith(string(D{row, 10}), ": overwritten") && contains(app.CleanupSummaryLabel.Text, "1 would overwrite the file there"), ...
        'Overwrite the one there: the row says it would be overwritten');
    app.onCleanupFileTicked(struct('Indices', [find(row) 1], 'NewData', false));
    D = app.CleanupTable.Data;
    check(startsWith(string(D{row, 10}), "Already there") && ~contains(string(D{row, 10}), "overwritten") ...
        && contains(app.CleanupSummaryLabel.Text, "None of them is in the folder yet"), ...
        'unticked, the file stays anyway: the row only says what is there');
    app.onCleanupSelect("all");
    app.CleanupIfExistsDropDown.Value = 'version';
    app.onCleanupMethodChanged();
    D = app.CleanupTable.Data;
    v2 = P.Key(k1) + "_v2";
    check(all(contains(string(D(strcmp(D(:, 2), 'Remove'), 10)), v2)) ...
        && contains(string(D{row, 10}), "this one goes to the new version folder") ...
        && contains(app.CleanupSummaryLabel.Text, "new version folder"), ...
        'Keep both: every file of that dataset would go to <dataset key>_v2');
    R = app.runCleanup(app.CleanupPlan);
    movedTo = string(fullfile(moveDest, R.Key + "_v2", extractAfter(R.File, strlength(R.Root) + 1)));
    check(height(R) == nnz(P.Action == "remove") && all(R.Status == "removed") && isequal(R.To, movedTo) ...
        && all(isfile(movedTo)) && dir(there).bytes == 3 && ~isfolder(ksRoot) && ~any(startsWith(app.CleanupPlan.File, string(ksRoot))) ...
        && contains(string(app.CleanupLogArea.Value{end}), "Moved") ...
        && isfile(fullfile(f1, app.Project.Datasets(1).Name + "_cleanup.json")), ...
        ['Move files moves them to <folder>\<dataset key>_v2\... (the file there untouched), removes the emptied ' ...
        'kilosort4 folder, keeps a record and previews again']);
    app.savePreferences();
    v = AppPrefs.getpref(g, 'CleanupOptions');
    check(isequal(string(v.steps), "sorting") && string(v.method) == "move" && string(v.destination) == string(moveDest) ...
        && string(v.ifExists) == "version" && isfield(v, 'envelope') && ~v.envelope && isfile(envFile), ...
        'the ticked kinds and steps, the method, the folder and If a file is already there are saved as preferences (the unticked envelope stayed)');
    app.CleanupStepCheckBoxes(1).Value = false;
    app.CleanupSorterCopyCheckBox.Value = true;
    app.CleanupEnvelopeCheckBox.Value = true;
    delete(envFile);
    app.CleanupMethodDropDown.Value = 'delete';
    app.CleanupIfExistsDropDown.Value = 'skip';
    app.CleanupDestField.Value = '';
    app.onCleanupMethodChanged();
    app.onCleanupSettingsChanged();
    if isfolder(ksRoot); rmdir(ksRoot, 's'); end
    app.selectTab(app.TabProject);
end

if S.sec("4e", "Run tab: background Kilosort4 runs, N at a time")
    check(app.RunKSAtOnceSpinner.Value == 1 && strcmp(app.RunKSAtOnceSpinner.Enable, 'on') ...
        && app.Config.Sorting.MaxConcurrent == 1, 'one background Kilosort4 run at a time by default, set on the Run tab');
    app.ExecModeDropDown.Value = true;   % Blocking (wait)
    app.ExecModeDropDown.ValueChangedFcn(app.ExecModeDropDown, []);
    check(app.Config.Sorting.Execution == "blocking" && strcmp(app.RunKSAtOnceSpinner.Enable, 'off'), ...
        'blocking execution grays out the runs-at-once spinner');
    app.ExecModeDropDown.Value = false;
    app.ExecModeDropDown.ValueChangedFcn(app.ExecModeDropDown, []);
    app.RunKSAtOnceSpinner.Value = 2;
    app.RunKSAtOnceSpinner.ValueChangedFcn(app.RunKSAtOnceSpinner, []);   % as a click would
    check(app.Config.Sorting.MaxConcurrent == 2 && strcmp(app.RunKSAtOnceSpinner.Enable, 'on'), ...
        'the spinner sets Sorting.MaxConcurrent');
    app.RunKSAtOnceSpinner.Value = 1;
    app.RunKSAtOnceSpinner.ValueChangedFcn(app.RunKSAtOnceSpinner, []);
    % A run from an earlier Run still holds the only slot: this Run waits for it
    % (the sampler below ends that run once both labels have said so), and the
    % monitor follows the new run from its start. A stand-in "python" sleeps
    % ~4 s and writes ks4_status.json.
    app.Project.Datasets(1).ProbeFile = probe4;
    fakePython = fullfile(root, 'fake_python.cmd');
    writelines(["@echo off"; "ping -n 5 127.0.0.1 > nul"; "echo sorted by the stand-in"
        "echo {""state"": ""done""}> ""%~dp1ks4_status.json"""], fakePython, LineEnding="\r\n");
    app.PythonExeField.Value = fakePython;
    app.onConfigChanged();
    priorDir = fullfile(root, 'earlier_run'); mkdir(priorDir);
    priorStatus = fullfile(priorDir, 'ks4_status.json');
    app.KSRuns = EphysPipeline.sortRun("earlier", struct('statusFile', priorStatus, ...
        'resultsDir', priorDir, 'stdoutLog', "", 'device', ""));
    app.startKSMonitor();
    labelsSeen = strings(0, 1);
    tSample = tic;
    sampler = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.5, 'BusyMode', 'drop', ...
        'TimerFcn', @(~,~) sampleLabels());
    start(sampler);
    app.runPipeline(Steps="sorting", Confirm=false);
    stop(sampler); delete(sampler);
    R = app.RunResultsTable.Data;
    check(any(R.Step == "sorting" & R.Status == "launched") && toc(tSample) < 60, ...
        'the Run waited for the earlier run''s slot, then launched');
    check(any(contains(labelsSeen, "sorting: recA_260101_120000 - waiting for a free Kilosort4 slot (1 at a time): 1 running")) ...
        && any(contains(labelsSeen, "Background Kilosort4: 0 of 2 finished (1 running, 1 waiting to start).")), ...
        'while waiting, the step line and the Kilosort4 label say how many run and wait');
    check(numel(app.KSRuns) == 2 && app.KSRuns(2).Name == "recA_260101_120000", ...
        'the new run joined the monitor as it started');
    t0 = tic;
    while toc(t0) < 30 && ~isempty(app.KSRuns)
        pause(0.5);
    end
    exitMarker = fullfile(app.Project.Datasets(1).kilosortDir(), EphysDataset.SortExitMarker);
    while toc(t0) < 40 && ~isfile(exitMarker)
        pause(0.25);
    end
    ksLog = strjoin(string(app.KSLogArea.Value), newline);
    check(contains(ksLog, "recA_260101_120000 | sorted by the stand-in"), ...
        'the monitor streamed the run''s log (CRLF lines, as Python on Windows writes them)');
    check(isempty(app.KSRuns) && contains(ksLog, "[done] recA_260101_120000 - Kilosort4 complete") ...
        && contains(ksLog, "=== all 2 background run(s) complete ===") ...
        && startsWith(string(app.RunKSLabel.Text), "Background Kilosort4: 2 of 2 finished"), ...
        'the monitor logged it done and cleared the finished batch');
    R = app.RunResultsTable.Data;
    row = R(R.Step == "sorting", :);
    check(height(row) == 1 && row.Status == "done" && startsWith(row.Message, "Kilosort4 finished") && row.Seconds >= 3, ...
        'the monitor turned the run''s "launched" row into "done", adding the time it ran');
    check(app.RunDiagram.results.Status(app.RunDiagram.results.Step == "sorting") == "done", ...
        'the run diagram counts it done too');
    % A batch with a failed and a stopped run must not read "complete".
    ended = ["okrun" "done"; "badrun" "error"; "stoprun" "canceled"];
    endedRuns = cell(1, 3);
    for k = 1:3
        runDir = fullfile(root, 'ended_runs', char(ended(k, 1))); mkdir(runDir);
        statusFile = fullfile(runDir, 'ks4_status.json');
        writelines("{""state"": """ + ended(k, 2) + """}", statusFile);
        endedRuns{k} = EphysPipeline.sortRun(ended(k, 1), struct('statusFile', statusFile, ...
            'resultsDir', runDir, 'stdoutLog', "", 'device', ""));
    end
    app.KSRuns = [endedRuns{:}];
    app.pollKSRuns();
    ksLog = strjoin(string(app.KSLogArea.Value), newline);
    check(isempty(app.KSRuns) && contains(string(app.StatusBar.Text), "finished: 1 done, 1 failed, 1 stopped.") ...
        && contains(ksLog, "=== 3 background run(s) finished: 1 done, 1 failed, 1 stopped ===") ...
        && ~contains(ksLog, "=== all 3 background run(s) complete ==="), ...
        'a finished batch says how many runs were done, failed and stopped, not that all are complete');
end

if S.sec("4f", "Run tab: GPUs, and queueing the waiting runs")
    app.RunKSDevicesField.Value = 'cuda:0, cuda:1';
    app.RunKSDevicesField.ValueChangedFcn(app.RunKSDevicesField, []);
    check(isequal(app.Config.Sorting.Devices, ["cuda:0" "cuda:1"]), 'the GPUs field sets Sorting.Devices');
    app.RunKSDevicesField.Value = '';
    app.RunKSDevicesField.ValueChangedFcn(app.RunKSDevicesField, []);
    check(isempty(app.Config.Sorting.Devices), 'a blank GPUs field lists no devices');
    app.ExecModeDropDown.Value = true;
    app.ExecModeDropDown.ValueChangedFcn(app.ExecModeDropDown, []);
    check(strcmp(app.RunKSQueueCheckBox.Enable, 'off'), 'blocking execution grays out the queue box');
    app.ExecModeDropDown.Value = false;
    app.ExecModeDropDown.ValueChangedFcn(app.ExecModeDropDown, []);
    app.RunKSQueueCheckBox.Value = true;
    % An earlier run holds the only slot again: this time the Run queues the
    % dataset and ends without waiting. A safety timer ends the earlier run
    % after 60 s, so a Run that waited after all cannot hang the suite.
    priorDir = fullfile(root, 'earlier_run2'); mkdir(priorDir);
    priorStatus = fullfile(priorDir, 'ks4_status.json');
    app.KSRuns = EphysPipeline.sortRun("earlier", struct('statusFile', priorStatus, ...
        'resultsDir', priorDir, 'stdoutLog', "", 'device', ""));
    app.startKSMonitor();
    safety = timer('StartDelay', 60, 'TimerFcn', @(~,~) writelines('{"state": "done"}', priorStatus));
    start(safety);
    t0 = tic;
    app.runPipeline(Steps="sorting", Confirm=false);
    R = app.RunResultsTable.Data;
    check(toc(t0) < 30 && ~app.RunActive && any(R.Step == "sorting" & R.Status == "queued") ...
        && numel(app.KSQueue) == 1 && numel(app.KSRuns) == 1, ...
        'with the earlier run holding the slot, the Run queued the dataset and ended at once');
    t0 = tic;
    while toc(t0) < 10 && ~contains(app.RunKSLabel.Text, "1 waiting to start"); pause(0.25); end
    check(strcmp(app.RunKSStopQueueButton.Enable, 'on') && contains(app.RunKSLabel.Text, "(1 running, 1 waiting to start)"), ...
        'Stop queue is on and the Kilosort4 label counts the queued dataset');
    writelines('{"state": "done"}', priorStatus);   % the earlier run finishes
    t0 = tic;
    while toc(t0) < 20 && ~isempty(app.KSQueue); pause(0.25); end
    R = app.RunResultsTable.Data;
    check(isempty(app.KSQueue) && any(R.Step == "sorting" & R.Status == "launched" & contains(R.Message, "started from the queue")) ...
        && strcmp(app.RunKSStopQueueButton.Enable, 'off'), ...
        'once the slot freed, the monitor started the queued run and its row says so');
    t0 = tic;
    while toc(t0) < 30 && ~isempty(app.KSRuns); pause(0.5); end
    R = app.RunResultsTable.Data;
    check(any(R.Step == "sorting" & R.Status == "done") && contains(strjoin(string(app.KSLogArea.Value), newline), ...
        "recA_260101_120000: launched from the queue"), 'the queued run ran to the end: its row says "done"');
    while toc(t0) < 40 && ~isfile(exitMarker); pause(0.25); end
    % Stop queue drops a queued run that has not started.
    priorDir = fullfile(root, 'earlier_run3'); mkdir(priorDir);
    priorStatus3 = fullfile(priorDir, 'ks4_status.json');
    app.KSRuns = EphysPipeline.sortRun("earlier", struct('statusFile', priorStatus3, ...
        'resultsDir', priorDir, 'stdoutLog', "", 'device', ""));
    app.startKSMonitor();
    app.runPipeline(Steps="sorting", Confirm=false);
    check(numel(app.KSQueue) == 1, 'queued again behind a running earlier run');
    app.RunKSStopQueueButton.ButtonPushedFcn(app.RunKSStopQueueButton, []);
    R = app.RunResultsTable.Data;
    check(isempty(app.KSQueue) && any(R.Status == "canceled" & startsWith(R.Message, "queue stopped before it started")) ...
        && strcmp(app.RunKSStopQueueButton.Enable, 'off') && numel(app.KSRuns) == 1, ...
        'Stop queue drops the queued run, marks its row canceled and leaves the running one');
    writelines('{"state": "done"}', priorStatus3);
    t0 = tic;
    while toc(t0) < 20 && ~isempty(app.KSRuns); pause(0.25); end
    stop(safety); delete(safety);
    app.RunKSQueueCheckBox.Value = false;
    % Stop runs... ends a run that is going: a stand-in that would take ~5 min.
    % Its own "done" would overwrite the "canceled" status, so it must outlast
    % the stop (whose process search alone took 30 s on a hosted runner).
    slowPython = fullfile(root, 'slow_python.cmd');
    writelines(["@echo off"; "ping -n 301 127.0.0.1 > nul"
        "echo {""state"": ""done""}> ""%~dp1ks4_status.json"""], slowPython, LineEnding="\r\n");
    app.PythonExeField.Value = slowPython;
    app.onConfigChanged();
    check(strcmp(app.RunKSStopRunsButton.Enable, 'off'), 'Stop runs... is off with no run going');
    app.runPipeline(Steps="sorting", Confirm=false);
    t0 = tic;
    while toc(t0) < 10 && ~strcmp(app.RunKSStopRunsButton.Enable, 'on'); pause(0.25); end
    check(strcmp(app.RunKSStopRunsButton.Enable, 'on') && numel(app.KSRuns) == 1, 'Stop runs... is on while a run is going');
    app.stopKSRuns();   % what the button does once confirmed
    t0 = tic;
    while toc(t0) < 10 && ~isempty(app.KSRuns); pause(0.25); end
    R = app.RunResultsTable.Data;
    ksLog = strjoin(string(app.KSLogArea.Value), newline);
    % Separate checks, and the rows in the message, so a failure says what it saw.
    check(isempty(app.KSRuns), sprintf('stopKSRuns ended the run within 10 s (%d still followed)', numel(app.KSRuns)));
    check(any(R.Step == "sorting" & R.Status == "canceled" & startsWith(R.Message, "stopped before it finished")), ...
        char("stopKSRuns turned its row canceled (rows: " + strjoin(R.Status + " """ + R.Message + """", "; ") + ")"));
    check(contains(ksLog, "[stopped] recA_260101_120000 - Kilosort4 stopped by the user"), 'stopKSRuns logged the run as [stopped]');
    check(strcmp(app.RunKSStopRunsButton.Enable, 'off'), 'Stop runs... is off again once the run is stopped');
    app.PythonExeField.Value = '';
    app.onConfigChanged();
    app.Project.Datasets(1).ProbeFile = "";
    app.Project.Datasets(1).writeManifest();
    rmdir(app.Project.Datasets(1).kilosortDir(), 's');
end

if S.sec("5", "save and reopen")
    ok = app.onSaveConfig();
    check(ok && ~startsWith(app.Fig.Name, "*"), 'save clears the unsaved marker');
    c2 = EphysPipelineConfig.load(cfgFile);
    check(c2.Spikes.Threshold == 1500 && c2.Project.Root == string(proj), 'the saved file holds the edit');
    app.onNewConfig();
    check(app.Config.Name == "Untitled" && app.Config.File == "" && ~app.SpkEnableCheckBox.Value, 'New config resets to defaults');
    app.savePreferences();
    check(strcmp(AppPrefs.getpref(g, 'LastConfigFile'), cfgFile), 'after New (no file yet) the preferences keep the last config file');
    ok = app.openConfigFile(cfgFile);
    check(ok && app.Config.Spikes.Threshold == 1500 && any(app.RecentConfigs == string(cfgFile)), 'reopen + recent list');
    check(AppPrefs.ispref(g, 'LastConfigFile') && strcmp(AppPrefs.getpref(g, 'LastConfigFile'), cfgFile), 'the last config file is remembered');

    % the Artifacts tab's viewer options come back in a new window
    app.ArtViewContextField.Value = 40;
    app.ArtViewChannelsField.Value = 5;
    app.ArtViewShankColorCheckBox.Value = false;
    app.ArtViewShadeButton.Value = false;
    app.ArtViewScaleDropDown.Value = 'manual';
    app.ArtViewLanesField.Value = 150;
    app.ArtViewClipCheckBox.Value = true;
    app.VizClipCheckBox.Value = true;
    app.ArtViewFilterDropDown.Value = 'custom';
    app.ArtViewHighpassField.Value = 2;
    app.ArtViewLowpassField.Value = 400;
    app.TableSorts.Trials = struct('column', "Onset", 'direction', "descend");
    hidden0 = app.HiddenShanks;
    app.HiddenShanks.Artifacts = struct('probe', {'a4x16.json', 'other.json'}, 'hidden', {[2 4], 1});
    app.HiddenShanks.Visualize = struct('probe', 'a4x16.json', 'hidden', 3);
    hiddenSaved = app.HiddenShanks;
    app.savePreferences();
    vH = AppPrefs.getpref(g, 'HiddenShanks');
    vH.Visualize(2) = struct('probe', 7, 'hidden', 2);   % not a probe name: skipped
    AppPrefs.setpref(g, 'HiddenShanks', vH);
    app.ArtViewFilterDropDown.Value = 'detected';   % this window goes on as detected
    app.ArtViewHighpassField.Value = 0;
    app.ArtViewLowpassField.Value = 0;
    app2 = EphysPipelineApp(Splash=true);
    app2Cleanup = onCleanup(@() delete(app2.Fig));
    H2 = app2.Splash.History;
    check(app2.Splash.Window ~= "" && ~app2.Splash.isOpen() && isempty(findall(groot, 'Tag', 'AppSplash')) ...
        && app2.Fig.Visible == "on" && ~app2.Splash.isActive() && all(ismember(["window" "Clean up" "config" "scan" "show"], H2.Step)) ...
        && issorted(H2.Seconds) && H2.Step(end) == "show", ...
        'Splash=true: the splash window shows the steps (the config reopened, its scan) and closes when the window shows');
    check(app2.Config.File == string(cfgFile) && ~isempty(app2.Project) && app2.Project.NumDatasets == 1 ...
        && height(app2.DatasetsTable.Data) == 1 && contains(app2.StatusBar.Text, "Scanned"), ...
        'the next launch reopens the last config and scans its project');
    savedPos = AppPrefs.getpref(g, 'FigurePosition');   % what savePreferences wrote above (the first window may be moved since)
    scr = groot().ScreenSize;
    onScreen = savedPos(1) >= 1 && savedPos(2) >= 1 && savedPos(1) <= scr(3) - 100 && savedPos(2) <= scr(4) - 100 ...
        && all(savedPos(3:4) <= scr(3:4));   % else clampToScreen moves it, as it should
    check(~onScreen || isequal(app2.Fig.Position, savedPos), sprintf(['and the window built hidden takes its saved ' ...
        'position (saved %s, built %s, the first window now %s, screen %s)'], mat2str(savedPos), mat2str(app2.Fig.Position), ...
        mat2str(app.Fig.Position), mat2str(scr)));
    check(app2.ArtViewContextField.Value == 40 && app2.ArtViewChannelsField.Value == 5 ...
        && ~app2.ArtViewShankColorCheckBox.Value && ~app2.ArtViewShadeButton.Value ...
        && app2.ArtViewScaleDropDown.Value == "manual" && app2.ArtViewLanesField.Value == 150 ...
        && app2.ArtViewFilterDropDown.Value == "custom" && app2.ArtViewHighpassField.Value == 2 ...
        && app2.ArtViewLowpassField.Value == 400 && app2.ArtViewClipCheckBox.Value && app2.VizClipCheckBox.Value, ...
        'the Artifacts viewer options are recalled by a new window (Shade artifacts drawn off, the plot''s Filter, Clip to lanes on both plots)');
    check(app2.ArtThresholdField.Value == app.ArtThresholdField.Value ...
        && strcmp(app2.ArtMethodDropDown.Value, app.ArtMethodDropDown.Value), ...
        'the detection settings come back with the config');
    check(isequal(app2.tableSort("Trials"), struct('column', "Onset", 'direction', "descend")), ...
        'a table''s sort is recalled by a new window');
    check(isequal(app2.HiddenShanks, hiddenSaved), ...
        'the shanks hidden on the Artifacts and Visualize Shanks rows, by probe, are recalled by a new window (an entry that does not read is skipped)');
    clear app2Cleanup
    app.HiddenShanks = hidden0;
    AppPrefs.setpref(g, 'HiddenShanks', hidden0);
    app.clearTableSort("Trials");
    app.ArtViewContextField.Value = 0; app.ArtViewChannelsField.Value = 8; app.ArtViewShankColorCheckBox.Value = true;
    app.ArtViewShadeButton.Value = true; app.ArtViewScaleDropDown.Value = 'artifact'; app.ArtViewLanesField.Value = 0;
    app.ArtViewClipCheckBox.Value = false; app.VizClipCheckBox.Value = false;
end

if S.sec("6", "a config for another root; a rescan; the Visualize tab")
    % A second project: recM002 (one file) and recM003, five files of 512
    % samples with one spike at recording sample 2500 of channel 1 - a long
    % recording in small, which Visualize reads across the file boundaries.
    root2 = fullfile(root, 'proj2');
    flatRaw = repmat(uint16(32768), numAmp, 4 * spb);
    flatDig = zeros(1, 4 * spb);
    fM2 = fullfile(root2, 'recM002_260102_120000'); mkdir(fM2);
    writeSyntheticRHD(fullfile(fM2, 'recM002.rhd'), flatRaw, flatDig, Fs, spb);
    fM3 = fullfile(root2, 'recM003_260103_120000'); mkdir(fM3);
    tSpike = 2500;   % 0-based recording sample
    for k = 1:5
        raw = flatRaw;
        s = tSpike - (k - 1) * 4 * spb;
        if s >= 0 && s < 4 * spb; raw(1, s + 1) = 32768 + 5000; end   % 975 uV
        fk = fullfile(fM3, sprintf('recM003_part%d.rhd', k));
        writeSyntheticRHD(fk, raw, flatDig, Fs, spb, FirstTimestamp=(k - 1) * 4 * spb);
        setFileModifiedTime(fk, datetime(2026, 1, 3, 12, 0, k));   % the files' order
    end
    cfgB = cfg;
    cfgB.Name = "second project";
    cfgB.Project.Root = root2;
    cfgB.Project.OutputRoot = fullfile(root, 'out2');
    cfgB.Project.Selection = "list";
    cfgB.Project.Datasets = "recM003_260103_120000";
    cfgBFile = fullfile(root, 'second_project.json');
    cfgB = cfgB.save(cfgBFile);
    app.onScan();   % gui_test.json's project
    check(app.Project.NumDatasets == 1 && app.projectAtRoot(proj), 'the first project is scanned');
    ok = app.openConfigFile(cfgBFile);
    check(ok && isempty(app.Project) && height(app.DatasetsTable.Data) == 0 && app.Config.Project.Selection == "list" ...
        && isequal(app.Config.Project.Datasets, "recM003_260103_120000"), ...
        'opening a config for another root drops the scanned project and keeps the config''s selection');
    id = "";
    try
        app.buildPipeline();
    catch ME
        id = string(ME.identifier);
    end
    check(id == "EphysPipelineApp:NoProject", 'before its Scan, a run or plan refuses');
    app.onScan();
    T = app.DatasetsTable.Data;
    check(app.Project.NumDatasets == 2 && isequal(T.Select(T.Name == "recM003_260103_120000"), true) && nnz(T.Select) == 1 ...
        && app.Config.Project.Selection == "list" && isequal(app.Config.Project.Datasets, "recM003_260103_120000"), ...
        'Scan loads the config''s datasets and ticks its selection (not "all")');
    app.TableSorts.Datasets = struct('column', "Name", 'direction', "descend");   % as a click on Name leaves it
    app.refreshDatasetsTable();
    active = app.SelectedDatasetIdx;
    app.onDatasetCellSelection(struct('Indices', [2 2]));
    T = app.DatasetsTable.Data;
    sty = app.DatasetsTable.StyleConfigurations;
    check(isequal(T.Name, ["recM003_260103_120000"; "recM002_260102_120000"]) ...
        && app.Project.Datasets(app.SelectedDatasetIdx).Name == "recM002_260102_120000" ...
        && height(sty) == 1 && isequal(sty.TargetIndex{1}, 2) ...
        && isequal(app.Project.Datasets(app.tickedDatasetIndices()).Name, "recM003_260103_120000"), ...
        'the Project table keeps its sort on a refresh; a row click, the highlight and the ticks follow their datasets');
    app.clearTableSort("Datasets");
    if active >= 1; app.selectDataset(active); end
    app.RootPathField.Value = char(proj);   % edited, not scanned
    app.onConfigChanged();
    id = "";
    try
        app.buildPipeline();
    catch ME
        id = string(ME.identifier);
    end
    check(id == "EphysPipelineApp:OtherProject" && isequal(app.Config.Project.Datasets, "recM003_260103_120000"), ...
        'with the root edited, a run or plan refuses the datasets scanned under the other root, and the selection is kept');
    app.RootPathField.Value = char(root2);
    app.onConfigChanged();
    names = [app.Project.Datasets.Name];
    dM2 = app.Project.Datasets(names == "recM002_260102_120000");
    dM3 = app.Project.Datasets(names == "recM003_260103_120000");
    dM2.ManualArtifacts = [0.001 0.002]; dM2.writeManifest();
    dM3.ManualArtifacts = [0.03 0.031]; dM3.writeManifest();
    app.selectDataset(find(names == "recM003_260103_120000"));
    app.selectTab(app.TabVisualize);   % opening the tab loads the active dataset
    app.Viewer.RenderDelay = 0;
    check(app.VizDataset == dM3 && isequal(app.VizSourceDropDown.ItemsData, {'recording'}) ...
        && app.Viewer.Source.Kind == "recording" && app.Viewer.Source.Reference == "pipeline", ...
        'opening the tab loads the active dataset: its recording, the only signal it has, read as the pipeline reads it');
    app.VizChannelsField.Value = '1';
    app.VizHighpassField.Value = ''; app.VizLowpassField.Value = '';
    app.VizRefDropDown.Value = 'none'; app.VizOffsetCheckBox.Value = false;
    app.VizModeDropDown.Value = 'traces';
    app.onVizControlsChanged("channels");
    app.onVizControlsChanged("processing");
    app.onVizControlsChanged("mode");
    app.VizBandDropDown.Value = 'theta';
    app.VizBandDropDown.ValueChangedFcn(app.VizBandDropDown, []);
    fTheta = app.Viewer.Filter;
    app.VizHighpassField.Value = '5';
    app.VizHighpassField.ValueChangedFcn(app.VizHighpassField, []);
    bandTyped = string(app.VizBandDropDown.Value);
    app.VizHighpassField.Value = '4';
    app.VizHighpassField.ValueChangedFcn(app.VizHighpassField, []);
    bandBack = string(app.VizBandDropDown.Value);
    app.VizBandDropDown.Value = 'none';
    app.VizBandDropDown.ValueChangedFcn(app.VizBandDropDown, []);
    check(fTheta.type == "bandpass" && isequal(fTheta.cutoff, [4 8]) && bandTyped == "custom" && bandBack == "theta" ...
        && isempty(app.VizHighpassField.Value) && isempty(app.VizLowpassField.Value) && app.Viewer.Filter.type == "", ...
        'Band: a band fills High-pass / Low-pass and filters the view; a cut-off typed shows its band, else Custom; Raw clears both');
    app.VizHighpassField.Value = '5000'; app.VizLowpassField.Value = '300';
    app.onVizControlsChanged("processing");
    fCross = app.Viewer.Filter;
    saidCross = string(app.VizSourceNoteLabel.Text);
    app.VizHighpassField.Value = ''; app.VizLowpassField.Value = '20000';   % the recording: 30 kHz
    app.onVizControlsChanged("processing");
    fPast = app.Viewer.Filter;
    saidPast = string(app.VizSourceNoteLabel.Text);
    amber = app.VizSourceNoteLabel.FontColor;
    app.VizLowpassField.Value = '';
    app.onVizControlsChanged("processing");
    check(fCross.type == "lowpass" && isequal(fCross.cutoff, 300) && contains(saidCross, "High-pass 5000 Hz is not applied") ...
        && fPast.type == "" && contains(saidPast, "Low-pass 20000 Hz is not applied") && contains(saidPast, "15000 Hz") ...
        && max(abs(amber - [0.75 0.4 0])) < 1e-6 && ~contains(app.VizSourceNoteLabel.Text, "not applied"), ...
        'a cut-off that cannot be applied (a High-pass above the Low-pass, one past half the sample rate) is said under Show, in amber');
    nTot = 5 * 4 * spb;
    app.Viewer.setView(0, nTot / Fs);   % the whole recording: five files, read a chunk at a time
    b = app.Viewer.LastRender.bin;
    [x, y] = vizTrace(app.VizAxes);
    [~, iPk] = max(y);
    check(app.Viewer.Channels == 1 && app.Viewer.Source.Reference == "none" && b > 1 ...
        && x(iPk) <= tSpike / Fs && x(iPk) > (tSpike - b) / Fs && x(end) > (nTot - 2 * b) / Fs, ...
        'the whole recording in min / max bins across the files: the spike in the last file at its bin''s first sample, the last bin at the end');
    waitUntil(@() isempty(app.Viewer.Envelope) || app.Viewer.Envelope.State ~= "building", 120);
    envOv = findall(app.VizOverviewAxes, 'Tag', 'OverviewSignal');
    check(~isempty(app.Viewer.Envelope) && app.Viewer.Envelope.State == "ready" ...
        && isfile(fullfile(dM3.outputFolder(), dM3.Name + "_envelope_recording.dat")) ...
        && isscalar(envOv) && strcmp(envOv.Visible, 'on') && ~contains(app.VizStatusLabel.Text, "building the envelope"), ...
        'the recording''s envelope is built in the background (<Name>_envelope_recording.dat), and the overview strip then draws the signal');
    app.Viewer.MaxReadSamples = numAmp * Fs * 0.002;   % one full-rate read: 2 ms
    app.Viewer.setView(0, nTot / Fs);
    app.Viewer.render();                                % the same view as above: draw it again
    check(abs(app.Viewer.TWidth - nTot / Fs) < 1e-9 && app.Viewer.LastRender.level >= 1 && ~app.Viewer.LastRender.read ...
        && contains(app.VizStatusLabel.Text, "drawn from the envelope"), ...
        'a view wider than one full-rate read is drawn from the envelope, and the status line says so');
    app.Viewer.MaxReadSamples = 2^27;
    app.Viewer.setView((tSpike - 5) / Fs, 10 / Fs);
    [x, y] = vizTrace(app.VizAxes);
    [~, iPk] = max(y);
    check(app.Viewer.LastRender.bin == 1 && abs(x(iPk) - tSpike / Fs) < 1e-9 && app.VizStartField.Value == app.Viewer.TStart, ...
        'zoomed in, the spike is drawn at its own sample, (row-1)/Fs, and the Start field follows the view');
    % Clip to lanes, off by default: the spike two lanes tall crosses into the
    % next lane; ticked, it is cut at its lane's edge (half a lane); not for the heatmap.
    clipOff = ~app.VizClipCheckBox.Value && ~app.Viewer.ClipTraces && app.VizClipCheckBox.Enable == "on";
    spacing0 = app.Viewer.Spacing;
    app.VizSpacingField.Value = spacing0 * double(max(abs(y))) / 2;   % the trace's points may be single
    app.onVizControlsChanged("spacing");
    [~, yTall] = vizTrace(app.VizAxes);
    app.VizClipCheckBox.Value = true;
    app.VizClipCheckBox.ValueChangedFcn(app.VizClipCheckBox, []);
    [~, yCut] = vizTrace(app.VizAxes);
    app.VizModeDropDown.Value = 'heatmap';
    app.onVizControlsChanged("mode");
    clipHeat = app.VizClipCheckBox.Enable;
    app.VizModeDropDown.Value = 'traces';
    app.VizClipCheckBox.Value = false;
    app.onVizControlsChanged("mode");
    app.Viewer.setSpacing(spacing0);
    check(clipOff && abs(max(abs(yTall)) - 2) < 1e-9 && app.Viewer.ClipTraces == false ...
        && abs(max(abs(yCut)) - 0.5) < 1e-12 && clipHeat == "off" && app.VizClipCheckBox.Enable == "on", ...
        'Clip to lanes: off by default (a trace crosses into the next lanes), ticked it cuts the trace at half a lane, off for the heatmap');
    pp = getpixelposition(app.VizAxes, true);
    app.Fig.CurrentPoint = pp(1:2) + pp(3:4) / 2;   % the pointer over the plot
    t0 = app.Viewer.TStart;
    w0 = app.Viewer.TWidth;   % 20 samples: no view is narrower
    app.Fig.WindowKeyPressFcn(app.Fig, struct('Key', 'rightarrow', 'Modifier', {{}}, 'Character', ''));
    t1 = app.Viewer.TStart;
    app.Fig.WindowScrollWheelFcn(app.Fig, struct('VerticalScrollCount', 1));
    w1 = app.Viewer.TWidth;
    t2 = app.Viewer.TStart;
    app.VizToolbarButtons(2).ButtonPushedFcn(app.VizToolbarButtons(2), []);   % Page forward
    check(abs(w0 - 20 / Fs) < 1e-12 && abs(t1 - t0 - w0 / 4) < 1e-9 && abs(w1 - 1.25 * w0) < 1e-9 ...
        && abs(app.Viewer.TStart - t2 - w1) < 1e-9, ...
        'with the pointer over the plot the right arrow pans, the wheel zooms time; Page forward moves a window');
    vKey = @(k, mods) app.Fig.WindowKeyPressFcn(app.Fig, struct('Key', k, 'Modifier', {mods}, 'Character', ''));
    t3 = app.Viewer.TStart;   % near the recording's end: P first, so neither step is clamped
    vKey('p', {});
    t4 = app.Viewer.TStart;
    vKey('n', {});
    t5 = app.Viewer.TStart;
    vKey('r', {'control'});
    sh0 = app.VizShadingCheckBox.Value;
    vKey('s', {});
    sh1 = app.VizShadingCheckBox.Value;
    vKey('s', {});
    check(abs(t3 - t4 - w1) < 1e-9 &&abs(t5 - t3) < 1e-9 && app.Viewer.TStart == t5 && abs(app.Viewer.TWidth - w1) < 1e-12, ...
        'N / P step a window, as on the Artifacts plot; Ctrl+R is the menu''s, not reset');
    check(sh1 == ~sh0 && app.VizShadingCheckBox.Value == sh0, ...
        'S turns the shading off and on, as on the Artifacts plot');
    vizBlock = app.VizControlsButton.UserData.block;
    vKey('h', {});
    hid = ~vizBlock.Visible;
    vKey('h', {});
    check(hid && vizBlock.Visible, 'H over the plot hides the toolbar and the lanes'' row, and H again shows them');
    % The spectrum window: F over a lane opens it on that lane's channel, and it follows the plot.
    vKey('f', {});
    V = app.Spectrum;
    okF = isa(V, 'SpectrumViewer') && V.isOpen() && app.SpectrumFrom == "visualize" && V.Channel == app.SpectrumChannel ...
        && abs(V.Start - app.Viewer.TStart) < 1e-9 && abs(V.Width - app.Viewer.TWidth) < 1e-9 ...
        && V.Signals(1).Name == "As plotted" && ismember("As recorded", string({V.Signals.Name}));
    V.Delay = 0;
    vKey('p', {});
    okPan = abs(V.Start - app.Viewer.TStart) < 1e-9;
    V.lock(true);
    vKey('n', {});
    okLock = abs(V.Start - app.Viewer.TStart) > 1e-9;
    V.lock(false);
    okBack = abs(V.Start - app.Viewer.TStart) < 1e-9;
    a0 = round(V.Start * Fs);
    nV = round(V.Width * Fs);
    xShown = app.Viewer.shownSamples(a0, nV, app.Viewer.Channels(app.Viewer.Source.RecordingChannels(app.Viewer.Channels) == V.Channel));
    sgs = V.Signals;
    okSame = isequal(sgs(1).Read(a0, nV, V.Channel), xShown);
    hasMark = ~isempty(findall(app.VizAxes, 'Tag', 'spectrumLane'));
    app.onVizButtonDown();   % a click on the same lane lets its channel go
    app.onVizButtonUp();
    check(okF, 'F over the Visualize plot opens the spectrum window on the lane under the pointer and the stretch shown');
    check(okPan && okLock && okBack && okSame, ...
        'the spectrum window follows the plot, stays while locked, catches up when unlocked, and reads what the lanes draw');
    check(hasMark && isnan(app.SpectrumChannel) && isempty(findall(app.VizAxes, 'Tag', 'spectrumLane')), ...
        'the lane picked is marked; a click on it again lets it go');
    delete(V);
    checkPlotControls(app, "visualize", app.VizControlsButton, app.VizAxes, app.VizStatusLabel, app.VizHelpButton);
    app.Fig.CurrentPoint = [1 1];
    w2 = app.Viewer.TWidth;
    app.Fig.WindowScrollWheelFcn(app.Fig, struct('VerticalScrollCount', 1));
    check(app.Viewer.TWidth == w2, 'the wheel away from the plot leaves it alone');
    tSeek = 0.6 * nTot / Fs;
    % A click on the overview strip, as MATLAB delivers it: the figure's button
    % down, the strip's own ButtonDownFcn (with the point clicked), the button up.
    ov = app.VizOverviewAxes;
    app.Fig.WindowButtonDownFcn(app.Fig, []);
    ov.ButtonDownFcn(ov, struct('IntersectionPoint', [tSeek 0.5 0]));
    app.Fig.WindowButtonUpFcn(app.Fig, []);
    check(abs(app.Viewer.TStart + app.Viewer.TWidth / 2 - tSeek) < 1e-9 && app.VizGesture == "" ...
        && isempty(app.Fig.WindowButtonMotionFcn), 'a click on the overview strip centers the plot on that time, and the release ends the gesture');
    app.VizHelpButton.ButtonPushedFcn(app.VizHelpButton, []);
    hHelp = app.VizHelpFig;
    app.VizHelpButton.ButtonPushedFcn(app.VizHelpButton, []);
    helpTxt = string(get(findall(hHelp, 'Type', 'uilabel'), 'Text'));
    check(isvalid(hHelp) && app.VizHelpFig == hHelp && contains(helpTxt, "Ctrl+wheel") && contains(helpTxt, "Overview strip") ...
        && endsWith(string(app.VizHelpButton.Icon), "help.svg") && ~isprop(app, 'VizHelpLabel'), ...
        'the "?" button opens the mouse and keys window (once, pressed again it comes to the front); the panel no longer lists them');
    delete(hHelp);
    check(app.VizEventsReadButton.Enable == "on" && contains(app.VizEventsLabel.Text, "No events yet") ...
        && isempty(app.Viewer.Events), ...
        'no Signals extract and no events file: no events are loaded, and Read events is offered');
    app.onVizReadEvents();
    check(contains(app.VizEventsLabel.Text, "read from the recording") && app.VizEventsReadButton.Enable == "off" ...
        && isfile(fullfile(dM3.outputFolder(), dM3.Name + "_events.mat")), ...
        'Read events reads the digital inputs and keeps them in <Name>_events.mat');
    app.VizData.events = EphysTraceViewer.eventLines(struct('TTL1', [(tSpike + 1) / Fs, (tSpike + 20) / Fs]), Fs);
    app.VizEventLinesListBox.Items = {'TTL1'};
    app.VizEventLinesListBox.Value = {'TTL1'};
    app.VizEventsDropDown.Value = 'both';
    app.onVizControlsChanged("events");
    app.Viewer.setView((tSpike - 5) / Fs, 40 / Fs);
    hOn = findall(app.VizAxes, 'Type', 'line', 'LineWidth', 1, 'LineStyle', '-', 'Visible', 'on');
    xOn = cell2mat(get(hOn, {'XData'}).');
    check(numel(hOn) == 2 && any(abs(xOn - tSpike / Fs) < 1e-12) && strcmp(app.VizAxes.YTickLabel{end}, 'TTL1') ...
        && app.VizAxes.YLim(2) > 0.5, ...
        'Events "Both": an onset marker on the sample the line turned on, and the line''s TTL row above the traces');
    dd = app.VizEventJumpDropDown;
    check(isequal(dd.ItemsData, {'TTL1'}) && isequal(dd.Items, {'TTL1 (1)'}) && strcmp(dd.Value, 'TTL1') ...
        && dd.Enable == "on" && app.VizEventNextButton.Enable == "on", ...
        'the toolbar''s event box lists every line with its onsets; without a trial line it starts on the first line with one');
    app.Viewer.setView(0, 40 / Fs);
    app.VizEventNextButton.ButtonPushedFcn(app.VizEventNextButton, []);
    check(abs(app.Viewer.TStart - (tSpike - 10) / Fs) < 1e-9 && abs(app.Viewer.TWidth - 40 / Fs) < 1e-12 ...
        && contains(app.VizStatusLabel.Text, "TTL1 onset 1 of 1"), ...
        'the next-onset arrow puts the line''s onset a quarter into the window, and the status line names it');
    app.VizEventNextButton.ButtonPushedFcn(app.VizEventNextButton, []);
    tHeld = app.Viewer.TStart;
    app.VizEventPrevButton.ButtonPushedFcn(app.VizEventPrevButton, []);
    check(contains(app.VizStatusLabel.Text, "No earlier TTL1 onset") && app.Viewer.TStart == tHeld, ...
        'with no onset that way the view stays and the status line says so');
    evKeep = app.VizData.events;
    app.VizData.events = EphysTraceViewer.eventLines(struct('Stim', [1 2] / Fs, 'InTrial', [3 4] / Fs), Fs);
    app.onVizControlsChanged("events");
    check(dM3.TrialConfig.TrialLine == "InTrial" && strcmp(dd.Value, 'InTrial'), ...
        'new event lines: the box starts on the dataset''s trial line');
    dd.Value = 'Stim';
    app.onVizControlsChanged("events");
    check(strcmp(dd.Value, 'Stim'), 'a line picked in the box stays while the lines are the same');
    app.VizData.events = evKeep;
    app.onVizControlsChanged("events");
    app.VizEventsDropDown.Value = 'strip';
    app.onVizControlsChanged("events");
    app.Viewer.setView((tSpike - 5) / Fs, 40 / Fs);
    svgFile = string(tempname) + ".svg";
    app.onVizSaveSVG(svgFile);
    svgTxt = "";
    if isfile(svgFile); svgTxt = string(fileread(svgFile)); delete(svgFile); end
    check(contains(svgTxt, "<svg") && app.VizSVGFolder == string(fileparts(svgFile)) ...
        && app.VizSaveSVGButton.Text == "Save view as SVG..." ...
        && app.VizFootprintCheckBox.Enable == "off" && isempty(app.VizData.units), ...
        'Save view as SVG writes the view shown (folder kept for the next save); without sorted units the footprint box is off');
    app.Viewer.setView(0, nTot / Fs);
    p = findall(app.VizAxes, 'Type', 'patch', 'Visible', 'on');
    check(isempty(app.vizDetectedIntervals()) && contains(app.VizArtStatusLabel.Text, "Detect / Preview") ...
        && isscalar(p) && isequal(p.FaceColor, [0.5 0.25 0.85]), ...
        'before a Detect / Preview only the manual period is shaded (purple), and the tab says where detected periods come from');
    app.selectTab(app.TabArtifacts);
    app.ArtMethodDropDown.Value = 'microvolts';
    app.onArtifactControlsChanged();
    app.ArtThresholdField.Value = 500;
    app.ArtMinChannelsField.Value = 1;
    app.onArtifactControlsChanged();
    app.onDetectArtifacts();
    V = app.onSpectrum("artifacts");   % the Artifacts tab's Spectrum... button
    wA = app.ArtView.win;
    okArt = isa(V, 'SpectrumViewer') && app.SpectrumFrom == "artifacts" && V.Channel == app.ArtView.drawn.ch(1) ...
        && V.Start >= wA.s0 / wA.Fs - 1e-9;
    if okArt
        sgs = V.Signals;
        okArt = isequal(sgs(1).Read(wA.s0, 5, V.Channel), double(wA.X(1:5, V.Channel)));
        V.Delay = 0;
        app.ArtViewAxes.XLim = app.ArtView.drawn.span(1) + [0 0.5] * diff(app.ArtView.drawn.span);   % a zoom inside the window
        okArt = okArt && abs(V.Width - diff(app.ArtViewAxes.XLim)) < 1e-9;
        delete(V);
    end
    check(okArt, 'Spectrum... on the Artifacts tab shows the top lane''s channel from the window drawn, and follows a zoom');
    app.selectTab(app.TabVisualize);   % the overlay follows the preview
    iv = app.vizDetectedIntervals();
    tMid = (tSpike + 0.5) / Fs;   % inside the spike's sample, [tSpike tSpike+1) / Fs
    p = findall(app.VizAxes, 'Type', 'patch', 'Visible', 'on');
    check(size(iv, 1) == 1 && iv(1, 1) < tMid && iv(1, 2) > tMid ...
        && numel(p) == 2 && any(arrayfun(@(h) isequal(h.FaceColor, [0.95 0.6 0.1]), p)) ...
        && contains(app.VizArtStatusLabel.Text, "1 detected"), ...
        'after a Detect / Preview the plot shades the preview''s detection (orange) beside the manual period (purple)');
    dCur = app.currentDataset();
    badWas = dCur.BadChannels;
    dCur.BadChannels = 2;
    [ivBad, whyBad] = app.vizDetectedIntervals();
    dCur.BadChannels = badWas;
    check(isempty(ivBad) && contains(whyBad, "bad channels") && isequal(app.vizDetectedIntervals(), iv), ...
        'a channel marked bad since the preview: its periods are not what a run detects, and the reason says so; unmarked, they are again');
    app.selectTab(app.TabArtifacts);
    app.ArtThresholdField.Value = 600;
    app.onArtifactControlsChanged();
    app.selectTab(app.TabVisualize);
    check(isempty(app.vizDetectedIntervals()) && contains(app.VizArtStatusLabel.Text, "changed") ...
        && isscalar(findall(app.VizAxes, 'Type', 'patch', 'Visible', 'on')), ...
        'a detection setting changed since the preview: nothing is shaded orange, and the tab says so');
    fArt = fullfile(dM3.outputFolder(), dM3.Name + "_artifacts.json");
    writeJsonFile(fArt, struct('schema', "ephys-artifacts/3", 'dataset', dM3.Name, 'fingerprint', "test", ...
        'intervals', [0.01 0.012], 'nIntervals', 1));
    app.onPlotVisualization();                     % Reload data: finds the run's file
    p = findall(app.VizAxes, 'Type', 'patch', 'Visible', 'on');
    orange = p(arrayfun(@(h) isequal(h.FaceColor, [0.95 0.6 0.1]), p));
    check(isscalar(orange) && abs(min(orange.XData, [], 'all') - 0.01) < 1e-12 && ~app.Config.Artifacts.Enabled ...
        && contains(app.VizArtStatusLabel.Text, "1 detected by the last run") ...
        && contains(app.VizArtStatusLabel.Text, "automatic detection is off"), ...
        'with no current preview, the periods the last run detected (<Name>_artifacts.json) are shaded orange; with detection off the tab says a run erases none');
    app.ArtEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    app.updateVizArtStatus();
    check(contains(app.VizArtStatusLabel.Text, "1 detected by the last run, with other settings") ...
        && contains(app.VizArtStatusLabel.Text, "Detect / Preview"), ...
        'detection on, the file made with other settings (its fingerprint): the tab says so (EphysPipeline.cachedDetection)');
    writeJsonFile(fArt, struct('schema', "ephys-artifacts/3", 'dataset', dM3.Name, ...
        'fingerprint', EphysPipeline.artifactFingerprint(EphysPipeline.detectionConfig(app.Config), dM3), ...
        'intervals', [0.01 0.012], 'nIntervals', 1));
    app.onPlotVisualization();
    check(contains(app.VizArtStatusLabel.Text, "1 detected by the last run, with the current settings"), ...
        'the file made with the current settings: the tab says the run''s periods are what they detect');
    app.ArtEnableCheckBox.Value = false;
    app.onArtifactControlsChanged();
    delete(fArt);
    app.onPlotVisualization();
    app.Viewer.setView(0.002, 0.004);
    app.VizArtEditButton.ButtonPushedFcn(app.VizArtEditButton, []);
    wArt = app.ArtView.win;
    check(app.Tabs.SelectedTab == app.TabArtifacts && isstruct(wArt) && wArt.k == 0 ...
        && abs(app.ArtView.free(1) - 0.002) < 1 / Fs && abs(diff(app.ArtView.free) - 0.004) < 2 / Fs ...
        && app.ArtView.mark.on && isvalid(app.ArtManualDialog) && app.ArtMarkButton.Value, ...
        'Mark manual periods opens the Artifacts tab''s plot on the stretch shown here, and its Manual periods window with marking on');
    app.selectTab(app.TabVisualize);
    check(~app.ArtView.mark.on && ~app.ArtMarkButton.Value, 'and coming back to Visualize stops marking');
    app.ArtManualDialog.CloseRequestFcn(app.ArtManualDialog, []);
    if AppPrefs.ispref(g, 'ManualDialogPosition'); AppPrefs.rmpref(g, 'ManualDialogPosition'); end
    app.applyArtifactsSection(cfgB.Artifacts);
    app.onArtifactControlsChanged();
    fM1 = fullfile(root2, 'recM001_260101_120000'); mkdir(fM1);
    writeSyntheticRHD(fullfile(fM1, 'recM001.rhd'), flatRaw, flatDig, Fs, spb);
    app.onScan();
    names = [app.Project.Datasets.Name];
    dM2 = app.Project.Datasets(names == "recM002_260102_120000");
    dM3 = app.Project.Datasets(names == "recM003_260103_120000");
    iM3 = find(names == "recM003_260103_120000");
    check(app.Project.NumDatasets == 3 && app.currentDataset() == dM3 && app.VizDataset == dM3 ...
        && ~contains(app.VizStatusLabel.Text, "The plot shows"), ...
        'a rescan that finds a dataset in front keeps recM003 active, and its plot current');
    app.onClearManualArtifacts(Confirm=false);
    check(isempty(dM3.ManualArtifacts) && isequal(dM2.ManualArtifacts, [0.001 0.002]), ...
        'Clear clears the active recM003''s periods, not those of the dataset now in its old place');
    dM3.SortingDir = phyDir;
    app.refreshDatasetsTable(Datasets=iM3);
    T = app.DatasetsTable.Data;
    r = T.DatasetIdx == iM3;
    check(endsWith(T.Sorting(r), ", manual folder") && T.Select(r), 'refreshing one dataset''s row updates its cells and keeps its tick');
    dM3.SortingDir = fullfile(root, 'not_there');
    app.refreshDatasetsTable(Datasets=iM3);
    app.selectTab(app.TabReview);
    T = app.DatasetsTable.Data;
    check(T.Sorting(r) == "missing: manual" && contains(string(app.ReviewSummaryLabel.Text), "not there now") ...
        && isempty(app.ReviewData), ...
        'a hand-picked sorted-output folder that is not there reads "missing", and the Review tab says so instead of showing another sort');
    dM3.SortingDir = "";
    app.ProbeDefaultField.Value = char(probe4);
    app.onConfigChanged();
    check(all(app.DatasetsTable.Data.Probe == "default: probe4.json"), 'datasets without a probe of their own show the default probe');
    app.ProbeDefaultField.Value = '';
    app.onConfigChanged();
    app.RunActive = true;   % as while a blocking run is under way
    P0 = app.Project;
    ref0 = dM3.ArtifactConfig.Reference;
    app.ArtRefDropDown.Value = 'car';
    app.onArtifactControlsChanged();
    app.onScan();
    app.ExcludeChannelsField.Value = '1';
    app.onApplyExclude("selected");
    check(app.Config.Reference.Mode == "car" && dM3.ArtifactConfig.Reference == ref0 && app.Project == P0 ...
        && isempty(dM3.ExcludeChannels), ...
        'while a run is under way config edits wait for its end, and Scan and per-dataset edits are refused');
    app.RunActive = false;
    app.ArtRefDropDown.Value = 'cmr';
    app.ArtRefHighField.Value = 2.5;
    app.onArtifactControlsChanged();
    check(all(arrayfun(@(x) x.ArtifactConfig.Reference == "cmr" && x.ArtifactConfig.ReferenceBadHigh == 2.5, app.Project.Datasets)), ...
        'with no run under way a reference edit is carried onto every dataset''s ArtifactConfig');
    app.ArtRefDropDown.Value = 'none';
    app.ArtRefHighField.Value = 2;
    app.onArtifactControlsChanged();
    app.selectTab(app.TabProject);
    badManifest = fullfile(fM1, "recM001_260101_120000_manifest.json");
    writelines("not json", badManifest);
    app.onScan();
    check(contains(app.StatusBar.Text, "1 with a problem") && strtrim(string(fileread(badManifest))) == "not json", ...
        'a manifest that cannot be read is reported after the scan and left as it is');
    delete(badManifest);
    app.onScan();
    names = [app.Project.Datasets.Name];
    dM2 = app.Project.Datasets(names == "recM002_260102_120000");
    dM3 = app.Project.Datasets(names == "recM003_260103_120000");
end

if S.sec("6b", "a Plan while a background Kilosort4 run is going")
    bgDir = fullfile(root, 'bg_run'); mkdir(bgDir);
    bgStatus = fullfile(bgDir, 'ks4_status.json');
    app.KSRuns = EphysPipeline.sortRun("recM003_260103_120000", struct('statusFile', bgStatus, ...
        'resultsDir', bgDir, 'stdoutLog', "", 'device', ""));
    app.RunResults = EphysPipeline.emptyResults();
    app.RunResults(1, :) = {"sorting", "recM003_260103_120000", "launched", "background run", string(bgDir), 1};
    app.startKSMonitor();
    app.onPlan();   % the results table now holds the plan
    writelines('{"state": "done"}', bgStatus);
    t0 = tic;
    while toc(t0) < 20 && ~isempty(app.KSRuns); pause(0.25); end
    T = app.RunResultsTable.Data;
    check(isempty(app.KSRuns) && app.RunResults.Status(1) == "done" && ismember("Key", T.Properties.VariableNames) ...
        && contains(strjoin(string(app.KSLogArea.Value), newline), "[done] recM003_260103_120000"), ...
        'a run that ends while a Plan fills the results table is marked done in the Run''s results, and the monitor goes on');
end

if S.sec("6c", "the queue: each dataset once; a plan skips a queued one")
    holdDir = fullfile(root, 'hold_run'); mkdir(holdDir);
    holdStatus = fullfile(holdDir, 'ks4_status.json');
    app.KSRuns = EphysPipeline.sortRun("hold", struct('statusFile', holdStatus, ...
        'resultsDir', holdDir, 'stdoutLog', "", 'device', ""));   % takes the only slot
    prep = struct('statusFile', string(fullfile(dM3.kilosortDir(), 'ks4_status.json')), ...
        'resultsDir', string(dM3.kilosortDir()), 'stdoutLog', "", 'device', "", 'dryRun', false);
    app.queueKSRun(dM3, prep);
    app.queueKSRun(dM3, prep);
    prepHold = prep;
    prepHold.resultsDir = string(holdDir);   % the folder of the run going
    app.queueKSRun(dM2, prepHold);
    check(numel(app.KSQueue) == 1 && count(strjoin(string(app.KSLogArea.Value), newline), "not queued again") == 2, ...
        'a dataset whose Kilosort4 folder already has a run queued or going is not queued again');
    pipe = app.buildPipeline();
    Tp = pipe.plan(Steps="sorting");
    check(any([pipe.PriorRuns.queued]) && Tp.Status(Tp.Dataset == "recM003_260103_120000") == "skip: Kilosort4 queued", ...
        'the queued run is one of the pipeline''s PriorRuns, so a plan (and a run) leaves its dataset alone');
    app.onStopKSQueue();
    writelines('{"state": "done"}', holdStatus);
    t0 = tic;
    while toc(t0) < 20 && ~isempty(app.KSRuns); pause(0.25); end
end

if S.sec("6c2", "closing with runs queued and going: kept for the next launch")
    % A run going on recM002 (a stand-in that would sort ~60 s), one with no
    % process left (no status, no exit marker: as after a restart), and three
    % queued runs: recM003's files are all there, recM001's .bin goes before
    % the next launch, and recA is not in this project.
    dM1 = app.Project.Datasets(names == "recM001_260101_120000");
    holdPython = fullfile(root, 'hold_python.cmd');
    writelines(["@echo off"; "ping -n 61 127.0.0.1 > nul"
        "echo {""state"": ""done""}> ""%~dp1ks4_status.json"""], holdPython, LineEnding="\r\n");
    resA = dM2.launchSorting(keptRunFiles(dM2, holdPython, probe4), Wait=false);
    staleDir = fullfile(root, 'stale_run'); mkdir(staleDir);
    app.KSRuns = [EphysPipeline.sortRun(dM2.Name, resA), EphysPipeline.sortRun("stale", struct('statusFile', ...
        string(fullfile(staleDir, 'ks4_status.json')), 'resultsDir', string(staleDir), 'stdoutLog', "", 'device', ""))];
    prep3 = keptRunFiles(dM3, holdPython, probe4);
    prep1 = keptRunFiles(dM1, holdPython, probe4);
    dA = EphysDataset(f1);
    dA.OutputDir = fullfile(root, 'outA');
    app.queueKSRun(dM3, prep3);
    app.queueKSRun(dM1, prep1);
    app.queueKSRun(dA, keptRunFiles(dA, holdPython, probe4));
    check(numel(app.KSQueue) == 3 && all(EphysDataset.pathKey([app.KSQueue.root]) == EphysDataset.pathKey(root2)), ...
        'each queued run records the root of the project it was queued in');
    AppPrefs.setpref(g, 'KeptSortingQueue', struct('root', "C:/elsewhere/proj", 'saved', "2026-01-01 00:00", ...
        'runs', struct('Name', "x", 'key', "x", 'prepared', struct())));   % kept for another root earlier
    app.keepKSRuns(true);   % what Close does with "Keep the queue for next time"
    K = AppPrefs.getpref(g, 'KeptSortingQueue');
    i2 = find(EphysDataset.pathKey([K.root]) == EphysDataset.pathKey(root2));
    check(numel(K) == 2 && isscalar(i2) && isequal([K(i2).runs.Name], [dM3.Name dM1.Name dA.Name]) ...
        && K(i2).runs(1).key == "recM003_260103_120000" && K(i2).runs(2).key == "recM001_260101_120000" ...
        && string(K(i2).runs(1).prepared.resultsDir) == string(prep3.resultsDir), ...
        'closing keeps the queue under its project root: each run''s dataset key and prepared result; another root''s stays');
    Kr = AppPrefs.getpref(g, 'KeptSortingRuns');
    check(numel(Kr) == 2 && isequal(sort([Kr.Name]), sort([dM2.Name "stale"])), 'and the runs going, to follow them again');
    app.stopKSMonitor();   % the app closes: what it held is gone
    app.KSQueue(:) = [];
    app.KSRuns(:) = [];
    delete(prep1.binFile);   % recM001's .bin goes before the next launch
    cfgGone = cfg;
    cfgGone.Project.Root = fullfile(root, 'gone');   % the next launch does not scan root2 (it would offer the queue at once)
    cfgGoneFile = fullfile(root, 'gone_root.json');
    cfgGone.save(cfgGoneFile);
    AppPrefs.setpref(g, 'LastConfigFile', cfgGoneFile);
    app3 = EphysPipelineApp;   % the next launch
    check(isempty(app3.Project) && contains(app3.StatusBar.Text, "was not scanned: it was not found") ...
        && any(app3.Splash.History.Step == "scan"), 'a last config whose project root is gone is reopened, not scanned: the status bar says why');
    ksLog3 = strjoin(string(app3.KSLogArea.Value), newline);
    check(isscalar(app3.KSRuns) && app3.KSRuns(1).Name == dM2.Name && ~app3.KSRuns(1).done ...
        && ~isempty(app3.KSMonitorTimer) && strcmp(app3.KSMonitorTimer.Running, 'on') && ~AppPrefs.ispref(g, 'KeptSortingRuns') ...
        && contains(ksLog3, "following again 1 Kilosort4 run(s) going when the app last closed: " + dM2.Name) ...
        && contains(ksLog3, "stale: going when the app last closed, but no process of it is left"), ...
        'the next launch follows the run still going again; one with no process left is logged and left out');
    check(isempty(app3.KSQueue) && AppPrefs.ispref(g, 'KeptSortingQueue'), 'the kept queue waits for its project''s scan');
    delete(app3.Fig);
    AppPrefs.setpref(g, 'AutoScan', false);   % File > Scan the project at startup, off
    app4 = EphysPipelineApp;
    check(~logical(app4.AutoScanMenu.Checked) && isempty(app4.Project) && contains(app4.StatusBar.Text, "Scan the project at startup is off") ...
        && ~any(app4.Splash.History.Step == "scan"), 'File > Scan the project at startup off: the last config is reopened and not scanned');
    app4.AutoScanMenu.MenuSelectedFcn(app4.AutoScanMenu, []);   % tick it again
    check(logical(app4.AutoScanMenu.Checked) && isequal(AppPrefs.getpref(g, 'AutoScan'), true), 'ticking it again is remembered');
    delete(app4.Fig);
    AppPrefs.setpref(g, 'AutoScan', true);
    app.KSRuns = EphysPipeline.sortRun(dM2.Name, resA);   % still going: it holds the only slot
    app.startKSMonitor();
    T = app.restoreKSQueue("check");
    check(height(T) == 3 && T.Problem(T.Dataset == dM3.Name) == "" ...
        && T.Problem(T.Dataset == dM1.Name) == "run files missing: recording.bin" ...
        && T.Problem(T.Dataset == dA.Name) == "its dataset is no longer in the project" ...
        && ~any(T.Queued) && isempty(app.KSQueue) && numel(AppPrefs.getpref(g, 'KeptSortingQueue')) == 2, ...
        'a check says which kept runs can go back in the queue, and why the others cannot; nothing changes');
    T = app.restoreKSQueue("requeue");   % what "Queue them again" does
    K = AppPrefs.getpref(g, 'KeptSortingQueue');
    check(isequal(T.Queued.', [true false false]) && isscalar(app.KSQueue) && app.KSQueue(1).dataset == dM3 ...
        && string(app.KSQueue(1).prepared.resultsDir) == string(prep3.resultsDir) ...
        && strcmp(app.RunKSStopQueueButton.Enable, 'on') && isscalar(K) && K.root == "C:/elsewhere/proj", ...
        'queued again: the run that can goes back in the queue with the scanned dataset; this root''s kept queue is forgotten, another root''s stays');
    check(isempty(app.restoreKSQueue("check")) && contains(strjoin(string(app.KSLogArea.Value), newline), ...
        dM1.Name + ": kept when the app last closed, not queued again: run files missing"), ...
        'nothing is kept for this root any more; the log says why a run was not queued again');
    app.onStopKSQueue();
    app.queueKSRun(dM1, prep1);   % its .bin is gone: it cannot go back in the queue
    app.keepKSRuns(true);
    app.onStopKSQueue();
    app.offerKeptKSQueue();   % an alert, not a question: no run can go back in the queue
    K = AppPrefs.getpref(g, 'KeptSortingQueue');
    check(isscalar(K) && K.root == "C:/elsewhere/proj" && isempty(app.KSQueue) ...
        && contains(strjoin(string(app.KSLogArea.Value), newline), "dropped the 1 sorting run(s) queued for"), ...
        'offered back with no run that can go back in the queue, the kept queue is reported and forgotten');
    AppPrefs.rmpref(g, 'KeptSortingQueue');
    AppPrefs.rmpref(g, 'KeptSortingRuns');
    app.stopKSRuns();   % the stand-in on recM002
    t0 = tic;
    while toc(t0) < 20 && ~isempty(app.KSRuns); pause(0.25); end
    while toc(t0) < 30 && ~isfile(fullfile(resA.resultsDir, EphysDataset.SortExitMarker)); pause(0.25); end
    check(isempty(app.KSRuns), 'the stand-in run is stopped');
end

if S.sec("6d", "phy starts in a folder whose path holds & and spaces")
    phyHome = fullfile(root, 'Mouse & Rat', 'kilo sort4');
    mkdir(phyHome);
    writelines("dat_path = 'recording.bin'", fullfile(phyHome, 'params.py'));
    fakePhy = fullfile(root, 'fake phy.cmd');
    writelines(["@echo off"; "cd > launched.txt"; "if exist params.py echo params.py found>> launched.txt"
        "echo %*>> launched.txt"], fakePhy, LineEnding="\r\n");
    phyCmd0 = app.PhyCmdField.Value;
    app.PhyCmdField.Value = ['"' fakePhy '"'];
    app.launchPhy(phyHome, "Mouse & Rat");
    marker = fullfile(phyHome, 'launched.txt');
    t0 = tic;
    while toc(t0) < 15 && ~(isfile(marker) && numel(readlines(marker)) >= 3); pause(0.25); end
    L = strings(0, 1);
    if isfile(marker); L = strtrim(readlines(marker)); end
    check(~isempty(L) && strcmpi(L(1), phyHome) && any(L == "params.py found") && any(L == "template-gui params.py"), ...
        'phy is started in the results folder, also when its path holds & and spaces');
    app.PhyCmdField.Value = phyCmd0;
end

if S.sec("6e", "Source settings for a TDT block")
    proj3 = fullfile(root, 'proj3');
    FsT = 24414.0625;
    spec = struct('Name', 'Subj9-260105-120000', 'StartTime', posixtime(datetime(2026, 1, 5, 12, 0, 0, 'TimeZone', 'local')));
    spec.Streams = [struct('Name', 'Wav1', 'Fs', FsT, 'Data', single(randn(2560, 4) * 1e-4), 'Npts', 256, 'Sev', false, ...
            'T0', 0, 'ChunkTimes', [], 'Rate', [], 'Decimate', [], 'Channels', []), ...
        struct('Name', 'LFP1', 'Fs', FsT / 8, 'Data', int16(randi([-300 300], 320, 2)), 'Npts', 32, 'Sev', false, ...
            'T0', 0, 'ChunkTimes', [], 'Rate', [], 'Decimate', [], 'Channels', [])];
    spec.Epocs = struct([]);
    writeTDTBlock(fullfile(proj3, spec.Name), spec);
    app.RootPathField.Value = char(proj3);
    app.onConfigChanged();
    app.onScan();
    app.selectDataset(1);
    check(app.SourcePanel.Title == "Source settings: TDT (Synapse)" && app.SourceTDTGrid.Visible == "on" ...
        && app.SourceOEGrid.Visible == "off" && app.SourceNoteLabel.Visible == "off", ...
        'a TDT block is active: the panel shows the TDT settings only');
    check(all(ismember({'automatic' 'Wav1' 'LFP1'}, app.TDTStreamDropDown.Items)) && startsWith(app.TDTStatusLabel.Text, "reads Wav1") ...
        && contains(app.TDTStatusLabel.Tooltip, "LFP1: 2 channels"), ...
        'the Stream list holds the block''s streams; the status says which one is read');
    app.TDTStreamDropDown.Value = 'LFP1';
    app.onAcquisitionChanged();
    app.selectDataset(1);
    check(app.Config.Acquisition.TDT.Stream == "LFP1" && contains(app.TDTStatusLabel.Text, "set the gain"), ...
        'an integer stream without a gain: the status asks for one');
    app.TDTGainField.Value = '0.5';
    app.onAcquisitionChanged();
    app.selectDataset(1);
    dT3 = app.currentDataset();
    check(startsWith(app.TDTStatusLabel.Text, "reads LFP1") && dT3.Fs == FsT / 8 && dT3.NumChannels == 2, ...
        'with a gain the rescan reads the chosen stream');
    app.applyAcquisitionSection(cfg.Acquisition);
    app.onAcquisitionChanged();
end

if S.sec("6f", "the Visualize tab: the CSD signal")
    % A 16-channel recording on a two-shank probe (8 sites a shank, shanks numbered 0 and 1, the top of
    % a shank at its largest y) with its LFP and CSD written as the Signals step writes them (iCSD).
    proj4 = fullfile(root, 'proj4');
    probeCsd = fullfile(root, 'probe16_csd.json');
    pr16 = makeSyntheticProbe(16);
    writeJsonFile(probeCsd, pr16);
    writeCsdRecording(fullfile(proj4, 'recQ001_260106_120000'), pr16, 10000, 3);
    app.RootPathField.Value = char(proj4);
    app.ProbeDefaultField.Value = char(probeCsd);
    app.onConfigChanged();
    app.onScan();
    app.selectDataset(1);
    dQ = app.currentDataset();
    sigOpt = @(grid) struct('dataTypeOut', ["LFP" "CSD"], 'probeFile', probeCsd, ...
        'csd', struct('Method', "spline", 'Grid', grid, 'StepUm', 10));
    dQ.toMat(SeparateFiles=true, SignalOptions=sigOpt("sites"));
    app.selectTab(app.TabVisualize);
    app.onPlotVisualization();                      % Reload data: finds the files
    app.Viewer.RenderDelay = 0;
    app.VizChannelsField.Value = 'all';
    iCsd = find(string(app.VizSourceDropDown.ItemsData) == "CSD");
    check(app.VizDataset == dQ && ~isempty(iCsd) && string(app.VizSourceDropDown.Items{iCsd}) == "CSD (1000 Hz, 16 points)" ...
        && any(string(app.VizSourceDropDown.ItemsData) == "LFP") && string(app.VizSourceDropDown.Items{string(app.VizSourceDropDown.ItemsData) == "LFP"}) == "LFP (1000 Hz, 16 ch)", ...
        'a dataset with a CSD file offers "CSD" in the Show box beside its other signals, its columns counted as points');
    csdSpacingLabel = @() string(findobj(app.VizSpacingField.Parent, 'Tag', 'VizSpacingLabel').Text);
    check(csdSpacingLabel() == "Spacing (" + char(181) + "V):", 'the voltage signals'' Spacing is labeled in microvolts');
    app.VizSourceDropDown.Value = 'CSD';
    app.onVizControlsChanged("source");
    vw = app.Viewer;
    src = vw.Source;
    app.VizSortByProbeCheckBox.Value = true;
    app.onVizControlsChanged("channels");
    lbl = src.ChannelNames(vw.Channels);
    gm = src.Geometry;
    pickedShank = gm.shank(vw.Channels);
    pickedY = gm.y_um(vw.Channels);
    check(src.Name == "CSD" && src.Units == "uA/mm^3" && numel(vw.Channels) == 16 && isequal(string(flipud(app.VizAxes.YTickLabel(:))).', lbl) ...
        && csdSpacingLabel() == "Spacing (uA/mm^3):" && contains(string(app.VizSourceNoteLabel.Text), "current source density"), ...
        'choosing CSD draws a lane per point named by the CSD''s own labels, with the Spacing in uA/mm^3');
    check(issorted(pickedShank) && all(diff(pickedY(pickedShank == 0)) < 0) && all(diff(pickedY(pickedShank == 1)) < 0) ...
        && isequal(vw.LaneBreaks, 8), ...
        'its lanes run down each shank, the top of the shank first, a dotted line between the shanks');
    check(isequal(sort(string(get(findall(app.VizAxes, 'Tag', 'shankLabel'), {'String'}))).', ["Shank 0" "Shank 1"]) ...
        && numel(findall(app.VizAxes, 'Tag', 'shankBar')) == 2, 'each shank is labeled once beside its lanes');
    scaleTxt = string(get(findall(app.VizAxes, 'Type', 'text', 'Visible', 'on'), 'String'));
    check(any(endsWith(scaleTxt, " uA/mm^3")) && ~any(contains(scaleTxt, "uV")), 'the scale bar is in uA/mm^3, not microvolts');
    % Channels: the recording channel under each point ("sites" grid); the probe order puts the top of each shank first.
    app.VizChannelsField.Value = '9 1 16 8';
    app.onVizControlsChanged("channels");
    chOrder = src.RecordingChannels(vw.Channels);
    app.VizSortByProbeCheckBox.Value = false;
    app.onVizControlsChanged("channels");
    chTyped = src.RecordingChannels(vw.Channels);
    check(isequal(chOrder, [8 1 16 9]) && isequal(chTyped, [1 8 9 16]), ...
        'Channels picks the CSD''s points by the recording channel at their site; Order by probe layout puts each shank''s top first');
    app.VizChannelsField.Value = 'all';
    app.VizSortByProbeCheckBox.Value = true;
    app.onVizControlsChanged("channels");
    % The Shanks buttons filter the CSD's lanes by the points' own shank.
    sb = app.VizShankButtons(isvalid(app.VizShankButtons));
    sb(2).Value = false;
    sb(2).ValueChangedFcn(sb(2), []);
    shown = src.Geometry.shank(vw.Channels);
    check(numel(sb) == 2 && numel(vw.Channels) == 8 && all(shown == sb(1).UserData), 'hiding a shank hides its points'' lanes');
    sb(2).Value = true;
    sb(2).ValueChangedFcn(sb(2), []);
    check(numel(vw.Channels) == 16, 'every shank shown again');
    % Detected spikes (channels 3 and 12, one each at 1 s): with the sites grid they sit on their channel's lane.
    det = struct('ts', {{1.0, 1.0}}, 'wf', {{[], []}}, 'channels', [3 12], 'channelNames', ["A-2" "A-11"], ...
        'info', struct('windowMs', [-0.05 0.05], 'waveformTimeMs', [-0.05 0 0.05]));
    app.VizData.layers = EphysTraceViewer.detectedLayer(det);
    app.VizData.detected = det;
    app.VizDetectedStyleDropDown.Value = 'ticks';
    app.VizPlacementDropDown.Value = 'channels';
    app.applyVizSettings("all");
    vw.setView(0, 2);
    [tx, ty] = vizTicks(app.VizAxes);
    lane3 = find(src.RecordingChannels(vw.Channels) == 3);
    check(app.VizPlacementDropDown.Enable == "on" && vw.NumLanes == 16 && any(abs(tx - 1.0) < 1e-9) ...
        && any(ty > -(lane3 - 1) - 0.5 & ty < -(lane3 - 1) + 0.5), ...
        'with the sites grid and detected spikes: they sit on their channel''s lane of the CSD');
    % The CSD's lanes in a view of the dataset's time: events and artifact periods work as for any signal.
    app.VizEventsDropDown.Value = 'both';
    app.VizData.events = EphysTraceViewer.eventLines(struct('TTL1', [1.0 1.5]), 1000);
    app.VizEventLinesListBox.Items = {'TTL1'};
    app.VizEventLinesListBox.Value = {'TTL1'};
    app.onVizControlsChanged("events");
    dQ.ManualArtifacts = [0.2 0.3];
    app.refreshVizShading();
    vw.setView(0, 2);
    check(strcmp(app.VizAxes.YTickLabel{end}, 'TTL1') && isscalar(findall(app.VizAxes, 'Type', 'patch', 'Visible', 'on')), ...
        'the events and the artifact periods are drawn over the CSD as over any signal');
    dQ.ManualArtifacts = zeros(0, 2);
    app.refreshVizShading();
    % The envelope: <Name>_envelope_CSD.dat, built in the background.
    waitUntil(@() isempty(vw.Envelope) || vw.Envelope.State ~= "building", 120);
    check(~isempty(vw.Envelope) && vw.Envelope.State == "ready" ...
        && isfile(fullfile(dQ.outputFolder(), dQ.Name + "_envelope_CSD.dat")), ...
        'the CSD''s envelope is built in the background and kept as <Name>_envelope_CSD.dat');
    % Back to a voltage: the unit, the Channels tooltip and the spikes placement as before.
    app.VizSourceDropDown.Value = 'LFP';
    app.onVizControlsChanged("source");
    check(vw.Source.Name == "LFP" && csdSpacingLabel() == "Spacing (" + char(181) + "V):" ...
        && isequal(string(app.VizChannelsField.Tooltip), string(app.VizChannelsField.UserData)) ...
        && vw.Source.Units == "uV", 'the LFP is as before: microvolts, the Channels tooltip restored');
    % The "step" grid (in a -v7 file): no channel under a point, the shank and the depth still order the lanes.
    dQ.toMat(SeparateFiles=true, MatVersion="-v7", Overwrite=true, SignalOptions=sigOpt("step"));
    app.onPlotVisualization();
    app.VizSourceDropDown.Value = 'CSD';
    app.onVizControlsChanged("source");
    vw = app.Viewer;
    src = vw.Source;
    nPt = src.NumChannels;
    check(nPt > 16 && all(isnan(src.RecordingChannels)) && ~isempty(src.Geometry) && numel(vw.Channels) == nPt ...
        && string(app.VizSourceDropDown.Items{string(app.VizSourceDropDown.ItemsData) == "CSD"}) == "CSD (1000 Hz, " + nPt + " points)", ...
        'a CSD on the "step" grid (-v7 file): a lane per point, none with a recording channel');
    app.VizChannelsField.Value = sprintf('%d %d %d %d', nPt - 1, 2, nPt, 1);   % points by number
    app.onVizControlsChanged("channels");
    gm = src.Geometry;
    pk = gm.shank(vw.Channels);
    py = gm.y_um(vw.Channels);
    expect = sortrows([gm.shank([nPt - 1 2 nPt 1]).', -gm.y_um([nPt - 1 2 nPt 1]).', [nPt - 1 2 nPt 1].']);
    check(isequal(vw.Channels, expect(:, 3).') && issorted(pk) && all(diff(py(pk == pk(1))) <= 0), ...
        'Channels takes the points by number there, and the probe order is still by shank, then the top first');
    app.VizChannelsField.Value = 'all';
    app.onVizControlsChanged("channels");
    sb = app.VizShankButtons(isvalid(app.VizShankButtons));
    sb(1).Value = false;
    sb(1).ValueChangedFcn(sb(1), []);
    check(~isempty(vw.Channels) && numel(vw.Channels) < nPt && all(src.Geometry.shank(vw.Channels) == sb(2).UserData), ...
        'the Shanks buttons filter the step grid''s points as well');
    sb(1).Value = true;
    sb(1).ValueChangedFcn(sb(1), []);
    app.VizData.layers = EphysTraceViewer.detectedLayer(det);   % the reload dropped the layer set above
    app.VizData.detected = det;
    app.applyVizSettings("all");
    vw.setView(0, 2);
    check(app.VizPlacementDropDown.Enable == "off" && contains(string(app.VizPlacementDropDown.Tooltip), "Off for this CSD") ...
        && contains(string(app.VizChannelsField.Tooltip), "by their number") && vw.NumLanes == nPt + 2, ...
        'spikes cannot sit on a channel''s lane here: that choice is off, with a tooltip saying why, and they get lanes of their own');
    app.VizSourceDropDown.Value = 'LFP';
    app.onVizControlsChanged("source");
    check(app.VizPlacementDropDown.Enable == "on" && vw.NumLanes == 16 ...
        && isequal(string(app.VizPlacementDropDown.Tooltip), string(app.VizPlacementDropDown.UserData)), ...
        'and back on a voltage signal the choice is as before');
    % A three-shank probe whose middle shank (2 sites) has no CSD column: the lanes of the shanks the CSD has are
    % in the colors of their own Shanks buttons (by shank), not shifted by the shank the CSD lacks.
    probe3 = fullfile(root, 'probe16_three.json');
    writeJsonFile(probe3, struct('chanMap', 0:15, 'xc', [zeros(1, 6), 200 * ones(1, 2), 400 * ones(1, 8)], ...
        'yc', [(0:5) * 25, (0:1) * 25, (0:7) * 25], 'kcoords', [zeros(1, 6), ones(1, 2), 2 * ones(1, 8)], 'n_chan', 16));
    sig3 = sigOpt("sites");
    sig3.probeFile = probe3;
    dQ.toMat(SeparateFiles=true, Overwrite=true, SignalOptions=sig3);
    app.ProbeDefaultField.Value = char(probe3);
    app.onConfigChanged();
    app.onPlotVisualization();
    app.VizTraceColorDropDown.Value = 'shank';
    app.VizSourceDropDown.Value = 'CSD';
    app.onVizControlsChanged("source");
    vw = app.Viewer;
    gm = vw.Source.Geometry;
    sb = app.VizShankButtons(isvalid(app.VizShankButtons));
    laneShank = gm.shank(vw.Channels);
    laneColor = vw.LaneColors;
    colorOf = @(k) sb([sb.UserData] == k).BackgroundColor;
    check(isequal(sort(unique(gm.shank)), [0 2]) && isequal([sb.UserData], [0 1 2]) && size(laneColor, 1) == numel(vw.Channels) ...
        && all(abs(laneColor(laneShank == 0, :) - colorOf(0)) < 1e-9, 'all') ...
        && all(abs(laneColor(laneShank == 2, :) - colorOf(2)) < 1e-9, 'all'), ...
        'three shanks, none of the CSD on the middle one: each lane has the color of its own shank''s button');
    sb(1).Value = false;
    sb(1).ValueChangedFcn(sb(1), []);
    check(~isempty(vw.Channels) && all(vw.Source.Geometry.shank(vw.Channels) == 2), ...
        'and the Shanks buttons filter that CSD''s lanes by shank (shank 0 hidden: shank 2 left)');
    sb(1).Value = true;
    sb(1).ValueChangedFcn(sb(1), []);
    app.ProbeDefaultField.Value = '';
    app.onConfigChanged();
end

if S.sec("7", "deleting the figure (not Close) stops the timers")
    never = fullfile(root, 'never_run');
    app.KSRuns = EphysPipeline.sortRun("never", struct('statusFile', fullfile(never, 'ks4_status.json'), ...
        'resultsDir', never, 'stdoutLog', "", 'device', ""));
    app.startKSMonitor();
    tK = app.KSMonitorTimer;
    delete(app.Fig);   % as close all force does
    check(~isvalid(tK) && isempty(app.KSMonitorTimer) && isempty(timerfindall('Name', 'EphysPipelineAppMonitor')), ...
        'deleting the figure stops the Kilosort4 monitor (the figure''s DeleteFcn)');
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysPipelineApp:Failures', '%d checks failed.', nFail);
end
end


function prep = keptRunFiles(d, python, probe)
%keptRunFiles  A Kilosort4 run of dataset D prepared as runKilosort(Launch=false)
%   returns it, with stand-in run files: the driver command runs PYTHON.
ks = d.kilosortDir();
if ~isfolder(ks); mkdir(ks); end
settings = fullfile(ks, 'settings.json');
script = fullfile(ks, 'run_ks4.py');
bin = fullfile(ks, 'recording.bin');
writelines("{}", settings);
writelines("# stand-in", script);
writelines("", bin);
prep = struct('status', NaN, 'command', "", 'stdoutLog', fullfile(ks, 'ks4_run.log'), 'scriptPath', script, ...
    'settingsPath', settings, 'resultsDir', ks, 'runDir', ks, 'binFile', bin, 'probeFile', string(probe), ...
    'dryRun', false, 'wait', false, 'statusFile', fullfile(ks, 'ks4_status.json'), 'background', false, ...
    'driverCommand', sprintf('"%s" "%s" "%s"', python, script, settings), 'device', "", 'launched', false, ...
    'previousDir', "");
end


function closeApp(app)
try
    if isvalid(app) && isvalid(app.Fig)
        app.stopKSMonitor();
        app.stopResourceMonitor();
        delete(app.Fig);
    end
catch
end
end


function removeRoot(root)
if isfolder(root); rmdir(root, 's'); end
end


function clickTool(app, tag)
%clickTool  Run the toolbar tool TAG's callback as a click would.
t = findobj(app.Toolbar.Children, 'flat', 'Tag', tag);
t.ClickedCallback(t, []);
end


function pickReviewSort(app, row, name)
%pickReviewSort  Pick sort NAME in the Review tab's Datasets table's Sort cell of ROW, then press Load dataset.
app.onReviewSortEdited(struct('Indices', [row 2], 'NewData', char(name)));
b = app.ReviewLoadButton;
b.ButtonPushedFcn(b, []);
end


function t = manifestTags(d)
%manifestTags  The tags in dataset D's manifest file, as a tag set.
m = readJsonFile(d.manifestFile());
t = TagSet.canon(m.tags);
end


function setFilter(app, value, mode, search, notTags)
%setFilter  Set the Project table's tag filter as the user would, then apply it.
arguments
    app
    value
    mode
    search
    notTags = '(any)'
end
app.TagFilterDropDown.Value = value;
app.TagFilterModeDropDown.Value = mode;
app.NotTagFilterDropDown.Value = notTags;
app.DatasetSearchField.Value = search;
app.refreshDatasetsTable();
end


function setStatusFilter(app, keys)
%setStatusFilter  Tick the Project table's status boxes KEYS (none: untick all) as the user would.
arguments
    app
end
arguments (Repeating)
    keys
end
keys = string(keys);
for b = app.StatusFilterChecks
    b.Value = ismember(string(b.UserData), keys);
end
b.ValueChangedFcn(b, []);
end


function typeAutoTags(app, txt)
%typeAutoTags  Type TXT in the tags-for-new-datasets field beside Scan, as the user would.
prev = app.AutoTagField.Value;
app.AutoTagField.Value = txt;
app.AutoTagField.ValueChangedFcn(app.AutoTagField, struct('Value', txt, 'PreviousValue', prev));
end


function sel = rowCells(T, names)
%rowCells  A Project-table Selection ([row column] per cell): the Name cells of the rows named NAMES.
r = find(ismember(T.Name, names));
sel = [r, repmat(find(strcmp(T.Properties.VariableNames, 'Name')), numel(r), 1)];
end


function v = ternary1(tf, a, b)
%ternary1  A when TF, else B.
if tf; v = a; else; v = b; end
end


function tip = tabTip(app, tab)
%tabTip  Status tooltip of TAB's button in the tab strip.
tip = string(app.TabButtons(app.TabList == tab).Tooltip);
end


function M = flippedModel(M)
%flippedModel  A left-to-right overview's geometry with its axes swapped, for
%   flowGeometry: its arrows then end going down onto the top of their target.
for k = 1:numel(M.nodes)
    M.nodes(k).rect = M.nodes(k).rect([2 1 4 3]);
end
for k = 1:numel(M.edges)
    M.edges(k).points = fliplr(M.edges(k).points);
end
end


function [nCross, nOverlap, nThrough, nBadEnd] = flowGeometry(M)
%flowGeometry  Check the Diagram overview's routing (flowOverviewHTML's MODEL):
%   the points where arrows from different sources cross, the stretches two
%   of them share, the pieces running through a box, and the arrows that do
%   not end going down onto the top of their target.
ids = [M.nodes.id];
R = vertcat(M.nodes.rect);
S = zeros(0, 5);   % x1 y1 x2 y2 source
nThrough = 0; nBadEnd = 0;
for k = 1:numel(M.edges)
    p = M.edges(k).points;
    t = R(ids == M.edges(k).to, :);
    nBadEnd = nBadEnd + ~(abs(p(end, 2) - t(2)) < 0.01 && p(end, 1) > t(1) && p(end, 1) < t(1) + t(3) ...
        && abs(p(end - 1, 1) - p(end, 1)) < 0.01 && p(end - 1, 2) < p(end, 2));
    for j = 1:size(p, 1) - 1
        a = p(j, :); b = p(j + 1, :);
        S(end + 1, :) = [a, b, find(ids == M.edges(k).from)]; %#ok<AGROW>
        nThrough = nThrough + nnz(max(a(1), b(1)) > R(:, 1) + 0.5 & min(a(1), b(1)) < R(:, 1) + R(:, 3) - 0.5 ...
            & max(a(2), b(2)) > R(:, 2) + 0.5 & min(a(2), b(2)) < R(:, 2) + R(:, 4) - 0.5);
    end
end
isH = abs(S(:, 2) - S(:, 4)) < 1e-6;
at = zeros(0, 4);
nOverlap = 0;
for i = 1:size(S, 1)
    for j = i + 1:size(S, 1)
        a = S(i, :); b = S(j, :);
        if a(5) == b(5); continue; end   % one source's arrows share their first stretch
        if isH(i) ~= isH(j)
            if isH(i); h = a; v = b; else; h = b; v = a; end
            if v(1) > min(h(1), h(3)) + 0.5 && v(1) < max(h(1), h(3)) - 0.5 ...
                    && h(2) > min(v(2), v(4)) + 0.5 && h(2) < max(v(2), v(4)) - 0.5
                at(end + 1, :) = round([v(1), h(2), sort([a(5), b(5)])]); %#ok<AGROW>
            end
        else   % both horizontal (same y, x ends 1 and 3) or both vertical (same x, y ends 2 and 4)
            if isH(i); c = 2; r = [1 3]; else; c = 1; r = [2 4]; end
            nOverlap = nOverlap + (abs(a(c) - b(c)) < 0.5 ...
                && min(max(a(r)), max(b(r))) - max(min(a(r)), min(b(r))) > 0.5);
        end
    end
end
nCross = size(unique(at, 'rows'), 1);
end


function waitUntil(cond, timeout)
% Let callbacks (timers, background futures) run until COND() or TIMEOUT s.
t = tic;
while ~cond() && toc(t) < timeout
    pause(0.05);
end
end


function writeCsdRecording(folder, probe, Fs, seconds)
% A float32 universal-format recording on PROBE (a makeSyntheticProbe map): noise and a
% slow wave that varies with depth, so the CSD of its columns is not zero.
mkdir(folder);
[~, name] = fileparts(folder);
nCh = numel(probe.xc);
nS = round(seconds * Fs);
rng(4);
t = (0:nS - 1).' / Fs;
X = 30 * randn(nS, nCh) + 100 * sin(2 * pi * 7 * t) .* ((probe.yc - 87) / 50) .^ 2 ...
    + 40 * sin(2 * pi * 3 * t + 2) .* probe.kcoords;
fid = fopen(fullfile(folder, 'data.bin'), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
BinaryReader.writeDescriptor(folder, struct('data_file', "data.bin", 'dtype', "float32", ...
    'n_chan', nCh, 'fs', Fs, 'gain_to_uV', 1, 'name', name));
end


function [x, y] = vizTicks(ax)
% Every vertex of the Visualize plot's spike tick lines.
x = []; y = [];
for h = findall(ax, 'Tag', 'TickLines', 'Visible', 'on').'
    in = ~isnan(h.XData);
    x = [x; h.XData(in).']; y = [y; h.YData(in).']; %#ok<AGROW>
end
end


function [x, y] = vizTrace(ax)
% The points of the Visualize plot's trace lines (width 0.5) that hold data.
x = []; y = [];
for h = findall(ax, 'Type', 'line', 'LineWidth', 0.5, 'Visible', 'on').'
    if all(isnan(h.YData)); continue; end
    in = ~isnan(h.YData);
    x = [x; h.XData(in).']; y = [y; h.YData(in).']; %#ok<AGROW>
end
end


function p = markPixel(ax, t)
% The figure pixel at time T, mid-height of the inner box of the uiaxes AX.
pp = getpixelposition(ax, true);
box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
p = [box(1) + (t - ax.XLim(1)) / diff(ax.XLim) * box(3), box(2) + box(4) / 2];
end


function a = sortTiles(a)
%sortTiles  Axes of a tiled layout in tile order.
[~, o] = sort(arrayfun(@(x) x.Layout.Tile, a));
a = a(o);
end
