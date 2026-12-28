function buildUI(obj)
%buildUI  Create the figure, menus, toolbar, tabs (workflow order) and the status bar.
%   The tab group's own headers cannot be colored, so they are clipped out
%   of view (TabHost) and a strip of buttons takes their place: one per
%   tab, colored by the tab's status (see syncTabStrip) with an underline
%   on the selected one. obj.Tabs.SelectedTab stays the source of truth.
%   Every button is then styled (styleButtons), the main actions in color.
%   The figure is built hidden (the constructor shows it), each tab a step
%   on the startup splash (AppSplash). The tabs but Project have their
%   contents hidden (revealTab), so the window laid out when it shows is
%   the Project tab's alone; each other tab is laid out when first shown
%   (onTabChanged).

pos = [120 90 1240 800];   % default; overridden by the saved preference
obj.Fig = uifigure("Name", "Ephys pipeline", "Position", pos, "Visible", "off", ...
    "AutoResizeChildren", "off");   % its one child is a grid; off lets SizeChangedFcn run
obj.Fig.CloseRequestFcn = @(~,~) obj.onClose();
obj.Fig.DeleteFcn = @(~,~) obj.stopTimers();   % also when deleted without onClose

obj.buildMenus();
obj.buildToolbar();

outer = uigridlayout(obj.Fig, [3 1]);
outer.RowHeight   = {52, '1x', 24};
outer.ColumnWidth = {'1x'};
outer.RowSpacing  = 0;
outer.Padding     = [0 0 0 0];

obj.TabHost = uipanel(outer, "BorderType", "none", "AutoResizeChildren", "off");
obj.TabHost.Layout.Row = 2; obj.TabHost.Layout.Column = 1;
obj.Tabs = uitabgroup(obj.TabHost);
obj.Tabs.SelectionChangedFcn = @(~,~) obj.onTabChanged();
obj.Fig.SizeChangedFcn = @(~,~) fitTabGroup(obj);   % from the figure's size: the host's comes late

buildStatusBar(obj, outer);

% Tabs in workflow order (Copy first: pulling sessions from the source comes
% before everything); the Diagram chart and the utility tabs come last
% (Synthetic writes test datasets), Clean up (freeing local disk space once
% a dataset is done) at the very end.
obj.TabCopy       = uitab(obj.Tabs, "Title", "Copy");
obj.TabProject   = uitab(obj.Tabs, "Title", "Project");
obj.TabTrials    = uitab(obj.Tabs, "Title", "Trials");
obj.TabProbe     = uitab(obj.Tabs, "Title", "Probe");
obj.TabArtifacts = uitab(obj.Tabs, "Title", "Artifacts");
obj.TabSorting   = uitab(obj.Tabs, "Title", "Sorting");
obj.TabSignals   = uitab(obj.Tabs, "Title", "Signals");
obj.TabSpikes    = uitab(obj.Tabs, "Title", "Spikes");
obj.TabExport    = uitab(obj.Tabs, "Title", "Export");
obj.TabAnalysis  = uitab(obj.Tabs, "Title", "Analysis");
obj.TabFlow      = uitab(obj.Tabs, "Title", "Diagram");
obj.TabRun       = uitab(obj.Tabs, "Title", "Run");
obj.TabReview    = uitab(obj.Tabs, "Title", "Review");
obj.TabVisualize = uitab(obj.Tabs, "Title", "Visualize");
obj.TabSynthetic = uitab(obj.Tabs, "Title", "Synthetic");
obj.TabCleanup   = uitab(obj.Tabs, "Title", "Clean up");
obj.TabList = [obj.TabCopy, obj.TabProject, obj.TabTrials, obj.TabProbe, obj.TabArtifacts, ...
    obj.TabSorting, obj.TabSignals, obj.TabSpikes, obj.TabExport, obj.TabAnalysis, obj.TabFlow, ...
    obj.TabRun, obj.TabReview, obj.TabVisualize, obj.TabSynthetic, obj.TabCleanup];

buildTabStrip(obj, outer);
fitTabGroup(obj);

obj.Splash.step("Copy", "Building the Copy tab ..."); obj.buildCopyTab();
obj.Splash.step("Project", "Building the Project tab ..."); obj.buildProjectTab();
obj.Splash.step("Trials", "Building the Trials tab ..."); obj.buildTrialsTab();
obj.Splash.step("Visualize", "Building the Visualize tab ..."); obj.buildVisualizeTab();     % before Artifacts: the artifact tab links to it
obj.Splash.step("Artifacts", "Building the Artifacts tab ..."); obj.buildArtifactsTab();
obj.Splash.step("Probe", "Building the Probe tab ..."); obj.buildProbeTab();
obj.Splash.step("Sorting", "Building the Sorting tab ..."); obj.buildSortingTab();
obj.Splash.step("Signals", "Building the Signals tab ..."); obj.buildSignalsTab();
obj.Splash.step("Spikes", "Building the Spikes tab ..."); obj.buildSpikesTab();
obj.Splash.step("Export", "Building the Export tab ..."); obj.buildExportTab();
obj.Splash.step("Analysis", "Building the Analysis tab ..."); obj.buildAnalysisTab();
obj.Splash.step("Diagram", "Building the Diagram tab ..."); obj.buildFlowTab();
obj.Splash.step("Run", "Building the Run tab ..."); obj.buildRunTab();
obj.Splash.step("Review", "Building the Review tab ..."); obj.buildReviewTab();
obj.Splash.step("Synthetic", "Building the Synthetic tab ..."); obj.buildSyntheticTab();
obj.Splash.step("Clean up", "Building the Clean up tab ..."); obj.buildCleanupTab();
obj.Splash.step("finish", "Laying out the window ...");
styleButtons(obj);   % before syncTabStrip, which colors the tab strip by status
obj.syncProjectEmptyState();   % the card stands in for the table until a project is scanned

obj.Tabs.SelectedTab = obj.TabProject;   % the app still opens on Project
for t = obj.TabList(obj.TabList ~= obj.TabProject)
    revealTab(obj, t, true);   % laid out when first shown (onTabChanged): the window shows sooner
end
obj.syncTabStrip();
obj.onTabChanged();
end


function styleButtons(obj)
%styleButtons  Every button a size up; the main actions in color (styleButton).
%   A button that changes role while the app runs restyles itself
%   (setCopyRunning, onArtViewInput's Mark artifacts and Shade artifacts).
styleButton(findall(obj.Fig, "Type", "uibutton", "-or", "Type", "uistatebutton"));
set(obj.TabButtons, "FontSize", 11);   % room for the glyph after a tab's name ("Probe !", syncTabStrip)
styleButton([obj.CopyFindButton, obj.CopyRunButton, obj.ScanButton, obj.TrialsLoadButton, ...
    obj.AssignSelectedButton, obj.ApplyProbeRulesButton, obj.ArtDetectButton, obj.RunStepSortingButton, obj.RunStepSignalsButton, obj.RunStepSpikesButton, ...
    obj.RunStepExportButton, obj.RunStepAnalysisButton, obj.RunButton, obj.VizPlotButton, obj.LoadReviewButton, obj.ReviewRefreshButton, ...
    obj.SynthPreviewButton, obj.CleanupPreviewButton, obj.TagsButton, obj.VariablesButton, obj.StitchButton, obj.ProjectEmptyButtons], "primary");
styleButton([obj.TrialsApproveButton, obj.TrialsApproveNextButton, obj.CopyScheduleSaveButton, obj.SynthGenerateButton, obj.ReviewUseSortButton], "confirm");
styleButton([obj.CleanupRunButton, obj.RunCancelButton, obj.RunKSStopRunsButton, obj.RunKSStopQueueButton, obj.RunTransferStopButton, ...
    obj.CopyScheduleRemoveButton], "danger");   % the Manual periods window styles its own (onManualArtifacts)
styleButton(obj.ArtViewShadeButton, "active");   % on at the start
end


function buildTabStrip(obj, parent)
%buildTabStrip  One button per tab plus a thin underline row for the selection.
%   Each button shows its icon above the title: pipeline/icons/tabs/<title>.svg,
%   the title lower case without spaces ("Clean up" -> cleanup.svg). A short
%   vertical bar (Tag "TabStripBar") follows the last tab of each group:
%   Copy | the pipeline steps up to Analysis | Diagram, Run | Review, Visualize |
%   Synthetic | Clean up.
iconDir = fullfile(fileparts(fileparts(mfilename("fullpath"))), "icons", "tabs");
n = numel(obj.TabList);
barAfter = [obj.TabCopy, obj.TabAnalysis, obj.TabRun, obj.TabVisualize, obj.TabSynthetic];
hasBar = arrayfun(@(t) any(t == barAfter), obj.TabList);
col = (1:n) + [0, cumsum(hasBar(1:n-1))];   % a tab's grid column, shifted by the bars before it
barCol = col(hasBar) + 1;
widths = repmat({72}, 1, n + numel(barCol));   % 16 tabs and 5 bars fit the default 1240 px width
widths(barCol) = {2};
sg = uigridlayout(parent, [2 numel(widths) + 1]);
sg.Layout.Row = 1; sg.Layout.Column = 1;
sg.RowHeight     = {'1x', 3};
sg.ColumnWidth   = [widths, {'1x'}];
sg.RowSpacing    = 1;
sg.ColumnSpacing = 3;
sg.Padding       = [6 3 6 0];
for k = n:-1:1
    tab = obj.TabList(k);
    b = uibutton(sg, "Text", tab.Title, "ButtonPushedFcn", @(~,~) obj.selectTab(tab), ...
        "Icon", fullfile(iconDir, lower(erase(tab.Title, " ")) + ".svg"), "IconAlignment", "top");
    b.Layout.Row = 1; b.Layout.Column = col(k);
    m = uipanel(sg, "BorderType", "none", "BackgroundColor", [0.15 0.45 0.80], "Visible", "off");
    m.Layout.Row = 2; m.Layout.Column = col(k);
    buttons(k) = b; marks(k) = m;
end
for c = barCol
    slot = uigridlayout(sg, [3 1], "Padding", [0 0 0 0], "RowSpacing", 0, ...
        "RowHeight", {'1x', 28, '1x'}, "ColumnWidth", {'1x'});   % centers a bar shorter than the buttons
    slot.Layout.Row = 1; slot.Layout.Column = c;
    bar = uipanel(slot,"BorderType", "none", "BackgroundColor", [0.68 0.68 0.72], "Tag", "TabStripBar");
    bar.Layout.Row = 2; bar.Layout.Column = 1;
end
obj.TabButtons = buttons;
obj.TabMarks   = marks;
end


function buildStatusBar(obj, parent)
%buildStatusBar  Status strip along the bottom of the figure.
panel = uipanel(parent, "BorderType", "line", "BackgroundColor", [0.96 0.96 0.98]);
panel.Layout.Row = 3; panel.Layout.Column = 1;
sg = uigridlayout(panel, [1 3]);
sg.ColumnWidth  = {'1x', 'fit', 190};   % the status, its hint, the lab database's lamp
sg.RowHeight    = {'1x'};
sg.Padding      = [8 0 8 0];
sg.ColumnSpacing = 16;
obj.StatusBar = uilabel(sg, "Text", "Ready.", "FontColor", [0.15 0.15 0.15], "VerticalAlignment", "center");
obj.StatusBar.Layout.Row = 1; obj.StatusBar.Layout.Column = 1;
obj.StatusHint = uilabel(sg, "Text", "", "FontAngle", "italic", "FontColor", [0.15 0.45 0.75], ...
    "HorizontalAlignment", "right", "VerticalAlignment", "center");
obj.StatusHint.Layout.Row = 1; obj.StatusHint.Layout.Column = 2;
LabBridge.lamp(sg, Row=1, Column=3, Parent=obj.Fig);   % the lab database's state; a click opens its window
end
