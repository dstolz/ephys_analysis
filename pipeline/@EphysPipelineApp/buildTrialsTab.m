function buildTrialsTab(obj)
%buildTrialsTab  Review the pairing of the trials with the trial digital line.
%   The trials come from the dataset's trial source: its Epsych2 session,
%   or, for a TDT block without one, the epocs of the store named as the
%   trial line (EphysDataset.behaviorSource, readBehavior).
%   Top: dataset (its box notes whether each dataset's lines are
%   prefetched and how its pairing stands; ◀ ▶ step through it, Next ○
%   goes to the next pairing to approve: datasetPicker), Load (reads the
%   digital events once, cached per dataset),
%   Prefetch ticked (reads and caches them for every ticked dataset at once,
%   onTrialsPrefetch), Reset cuts, Approve / Approve, next (approve, then
%   load the next dataset whose pairing needs review: onTrialsApproveNext) /
%   Mark unreviewed, Write behavior .mat. Under them, the pairing summary
%   with the count-mismatch warning, and the trial source /
%   <name>_behavior.mat to the base workspace at its right end. Left: the
%   config's pairing settings (Behavior section: pair in the behavior step,
%   auto approve a pairing whose counts match without cuts, trial line), the
%   derived events (Derived events...: new lines from a line's intervals in
%   the trials that meet conditions on the trial parameters, edited in a
%   DerivedEventsDialog and listed with their counts on the loaded dataset;
%   the plot draws them as rows below the recorded lines), one
%   row per digital line with its native name, its name (editable:
%   Signals.LineNames, e.g. an Open Ephys TTL4 named InTrial) and its
%   polarity (Signals.InvertedLines: an inverted line is on while low, so
%   its onset is the falling edge; the names and polarity also apply to the
%   events in the extract and export files), and the
%   cuts that resolve a count mismatch: trials or trial-line intervals
%   dropped from the start or the end before the in-order pairing (kept per
%   dataset in its manifest, not in the config). Right: one row per trial;
%   its columns sort and move, and its context menu adds or removes trial
%   parameter columns (remembered for every dataset as preferences).
%   Bottom: the digital lines over the recording, one bar per event from its
%   onset to its offset with the polarity applied, the trial line colored by
%   pairing state (refreshTrialsPlot; its context menu shows or hides the
%   trial onset / offset lines, grid lines and trial parameter labels); the mouse wheel zooms time about the cursor and dragging
%   pans time (the line rows stay fixed). Approving saves the cuts in the dataset manifest
%   (EphysDataset.setTrialPairing); the behavior step then reuses them.

g = uigridlayout(obj.TabTrials, [4 2]);
g.RowHeight   = {'fit', 'fit', '2x', '1x'};
g.ColumnWidth = {300, '1x'};
g.Padding     = [10 10 10 10];
changed = @(~,~) obj.onTrialsSettingsChanged();
cutsChanged = @(~,~) obj.onTrialsCutsChanged();

% --- row 1: dataset + actions ------------------------------------------------
top = uigridlayout(g, [1 10]);
top.Layout.Row = 1; top.Layout.Column = [1 2];
top.ColumnWidth = {'fit', 380, 'fit', 'fit', 'fit', 'fit', 'fit', 'fit', 'fit', '1x'};   % the box with its ◀ ▶ Next ○
top.RowHeight = {30};
top.ColumnSpacing = 6;
top.Padding = [0 0 0 0];
uilabel(top, "Text", "Dataset:");
obj.TrialsDatasetDropDown = obj.datasetPicker(top, "trials");
obj.TrialsLoadButton = uibutton(top, "Text", "Load", ...
    "Tooltip", "Read the digital lines (cached after the first read) and pair the trials in order, reusing the recorded cuts when they still match.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsLoad("recorded"));
obj.TrialsPrefetchButton = uibutton(top, "Text", "Prefetch ticked", ...
    "Tooltip", "Read and cache the digital lines of every ticked dataset (Project tab) with a trial source (Epsych2 session or TDT epocs), so Load and the behavior step do not read the recordings again. With Auto approve on, also approve each pairing whose counts match.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsPrefetch());
obj.TrialsResetButton = uibutton(top, "Text", "Reset cuts", ...
    "Tooltip", "Drop the cuts (shown and recorded) and pair every trial with every interval in order again.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsLoad("none"));
obj.TrialsApproveButton = uibutton(top, "Text", "Approve pairing", ...
    "Tooltip", "Save this pairing (its cuts) as reviewed in the dataset manifest.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsApprove("approved"));
obj.TrialsApproveNextButton = uibutton(top, "Text", "Approve, next", ...
    "Tooltip", "Approve this pairing, then load the next dataset in the Dataset box with a trial source and no approved pairing.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsApproveNext());
obj.TrialsRevokeButton = uibutton(top, "Text", "Mark unreviewed", ...
    "Tooltip", "Keep these cuts in the manifest but mark the pairing as not reviewed.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsApprove("unreviewed"));
obj.TrialsWriteButton = uibutton(top, "Text", "Write behavior .mat", ...
    "Tooltip", "Write <name>_behavior.mat with the pairing columns now.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsWriteBehavior());

% --- row 2: summary, and the files to the workspace at its right end -----------
mid = uigridlayout(g, [1 2]);
mid.Layout.Row = 2; mid.Layout.Column = [1 2];
mid.ColumnWidth = {'1x', 'fit'};
mid.RowHeight = {'fit'};
mid.Padding = [0 0 0 0];
obj.TrialsSummaryLabel = uilabel(mid, "Text", "Scan a project, pick a dataset with a trial source (Epsych2 session or TDT epocs) and press Load.", ...
    "WordWrap", "on", "FontSize", 15, "FontColor", [0.3 0.3 0.3]);
ws = uigridlayout(mid, [1 2]);
ws.ColumnWidth = {'fit', 'fit'};
ws.RowHeight = {30};
ws.ColumnSpacing = 6;
ws.Padding = [0 0 0 0];
obj.TrialsEpsychToWorkspaceButton = uibutton(ws, "Text", "Trial source to workspace", ...
    "Tooltip", "Load the trial source into the base workspace: the associated Epsych2 session file as saved (Data, Info) as epsych_<name>, or a TDT block's epoc stores as epocs_<name>.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsToWorkspace("epsych"));
obj.TrialsBehaviorToWorkspaceButton = uibutton(ws, "Text", "Behavior to workspace", ...
    "Tooltip", "Load the behavior struct of <name>_behavior.mat (trials with the pairing columns, info, meta, pairing) into the base workspace as behavior_<name>.", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsToWorkspace("behavior"));

% --- row 3 left: settings and cuts -------------------------------------------
sp = uipanel(g, "Title", "Digital lines and pairing");
sp.Layout.Row = 3; sp.Layout.Column = 1;
sg = uigridlayout(sp, [7 2]);
sg.RowHeight = {'fit', 'fit', 'fit', 'fit', '1x', 'fit', 'fit'};
sg.ColumnWidth = {'fit', '1x'};
obj.TrialsPairCheckBox = uicheckbox(sg, "Text", "Pair trials in the behavior step", "Value", true, ...
    "ValueChangedFcn", changed);
obj.TrialsPairCheckBox.Layout.Row = 1; obj.TrialsPairCheckBox.Layout.Column = [1 2];
obj.TrialsAutoApproveCheckBox = uicheckbox(sg, "Text", "Auto approve when the counts match", "Value", false, ...
    "Tooltip", "Approve a pairing as soon as it is paired (Load, Prefetch ticked, the behavior step) when the trials and the trial-line intervals are equal in number and nothing is cut. A count mismatch, or a pairing with cuts, still needs review.", ...
    "ValueChangedFcn", changed);
obj.TrialsAutoApproveCheckBox.Layout.Row = 2; obj.TrialsAutoApproveCheckBox.Layout.Column = [1 2];
lbl = uilabel(sg, "Text", "Trial line:"); lbl.Layout.Row = 3; lbl.Layout.Column = 1;
obj.TrialsLineDropDown = uidropdown(sg, "Items", {'InTrial'}, "Value", 'InTrial', "Editable", "on", ...
    "Tooltip", "Digital line that is on for the duration of each trial (type a name or pick a loaded line).", ...
    "ValueChangedFcn", changed);
obj.TrialsLineDropDown.Layout.Row = 3; obj.TrialsLineDropDown.Layout.Column = 2;
dg = uigridlayout(sg, [1 2]);
dg.Layout.Row = 4; dg.Layout.Column = [1 2];
dg.ColumnWidth = {'fit', '1x'};
dg.RowHeight = {30};
dg.Padding = [0 0 0 0];
obj.TrialsDerivedButton = uibutton(dg, "Text", "Derived events...", ...
    "Tooltip", "Define new lines from a line's intervals in the trials that meet conditions on the trial parameters (e.g. Depth >= -6). The behavior step adds them to the behavior file, the exports and the analysis app (Behavior.DerivedEvents).", ...
    "ButtonPushedFcn", @(~,~) obj.onTrialsDerivedEvents());
obj.TrialsDerivedLabel = uilabel(dg, "Text", "", "WordWrap", "on", "FontColor", [0.3 0.3 0.3]);
obj.TrialsLinesTable = uitable(sg, "ColumnName", {'Native', 'Name', 'Intervals', 'Inverted'}, ...
    "ColumnEditable", [false true false true], "ColumnWidth", {90, 100, 60, 60}, "RowName", {}, ...
    "Tooltip", ["Name: what the line is called in the pairing, the extract and export files (Signals.LineNames; blank = its default name)." ...
        "Inverted: the line is on while low (onset = falling edge, offset = rising edge)."], ...
    "CellEditCallback", @(~, evt) obj.onTrialsLinesEdited(evt));
obj.TrialsLinesTable.Layout.Row = 5; obj.TrialsLinesTable.Layout.Column = [1 2];
makeSortable(obj, obj.TrialsLinesTable);
obj.TrialsLinesTable.Data = table(strings(0, 1), strings(0, 1), zeros(0, 1), false(0, 1), ...
    'VariableNames', {'Native', 'Name', 'Intervals', 'Inverted'});

cp = uipanel(sg, "Title", "Resolve a count mismatch (this dataset)");
cp.Layout.Row = 6; cp.Layout.Column = [1 2];
cg = uigridlayout(cp, [3 3]);
cg.RowHeight = {'fit', 'fit', 'fit'};
cg.ColumnWidth = {'1x', 64, 64};
cg.Padding = [6 6 6 6];
cg.RowSpacing = 4;
h = uilabel(cg, "Text", "Cut from the", "FontColor", [0.4 0.4 0.4]); h.Layout.Row = 1; h.Layout.Column = 1;
h = uilabel(cg, "Text", "start", "HorizontalAlignment", "center"); h.Layout.Row = 1; h.Layout.Column = 2;
h = uilabel(cg, "Text", "end", "HorizontalAlignment", "center"); h.Layout.Row = 1; h.Layout.Column = 3;
h = uilabel(cg, "Text", "Trials"); h.Layout.Row = 2; h.Layout.Column = 1;
obj.TrialsCutIntervalsLabel = uilabel(cg, "Text", "InTrial intervals");
obj.TrialsCutIntervalsLabel.Layout.Row = 3; obj.TrialsCutIntervalsLabel.Layout.Column = 1;
tips = ["Trials run before the recording started (dropped before pairing).", ...
        "Trials run after the recording stopped (dropped before pairing)."; ...
        "Intervals at the start of the recording that are not whole trials (dropped before pairing).", ...
        "Intervals at the end of the recording that are not whole trials (dropped before pairing)."];
s = gobjects(2, 2);
for r = 1:2
    for c = 1:2
        s(r, c) = uispinner(cg, "Limits", [0 Inf], "Step", 1, "RoundFractionalValues", "on", ...
            "Value", 0, "Enable", "off", "Tooltip", tips(r, c), "ValueChangedFcn", cutsChanged);
        s(r, c).Layout.Row = r + 1; s(r, c).Layout.Column = c + 1;
    end
end
obj.TrialsCutSpinners = s;

lbl = uilabel(sg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Trials pair in order with the trial line's intervals. When the counts differ, cut the trials run before the recording started (or after it stopped), or the partial intervals at the recording edges, then Approve.");
lbl.Layout.Row = 7; lbl.Layout.Column = [1 2];

% --- row 3 right: trials ---------------------------------------------------
% Columns are laid out by refreshTrialsTable; the context menu adds or removes
% trial parameter columns and is rebuilt each time it opens.
obj.TrialsTable = uitable(g, "RowName", {}, ...
    "ColumnName", {'Trial', 'TrialIndex', 'Interval', 'Onset (s)', 'Offset (s)', ...
        'Onset sample', 'Offset sample', 'Flag', 'Other lines'}, ...
    "ColumnWidth", {45, 70, 60, 80, 80, 95, 95, 70, 'auto'}, ...
    "ColumnSortable", true, "ColumnRearrangeable", "on", ...
    "Tooltip", "Click a header to sort (the sort is kept for every dataset), drag it to move the column. Right-click to add or remove trial parameter columns, or to clear the sort.", ...
    "DisplayDataChangedFcn", @(~, evt) obj.onTableSorted("Trials", evt), ...
    "ContextMenu", uicontextmenu(obj.Fig, "ContextMenuOpeningFcn", @(m, evt) obj.onTrialsTableMenu(m, evt)));
obj.TrialsTable.Layout.Row = 3; obj.TrialsTable.Layout.Column = 2;

% --- row 4: the digital lines over the recording -----------------------------
obj.TrialsAxes = uiaxes(g);
obj.TrialsAxes.Layout.Row = 4; obj.TrialsAxes.Layout.Column = [1 2];
obj.TrialsAxes.InteractionOptions.LimitsDimensions = "x";   % wheel zoom (about the cursor), drag pan and toolbar zoom move time only
title(obj.TrialsAxes, "Digital lines over the recording");
xlabel(obj.TrialsAxes, "Time (s)");
% Right-click: the trial line's onset / offset lines (shown by default), grid
% lines (hidden) and Trial labels, the trial parameter values written above
% each trial (none; the list is built as the menu opens).
cm = uicontextmenu(obj.Fig, "ContextMenuOpeningFcn", @(~,~) obj.onTrialsPlotMenu());
obj.TrialsEdgesMenu = uimenu(cm, "Text", "Trial onset / offset lines", "Checked", "on", ...
    "MenuSelectedFcn", @(m, ~) toggleTrialEdges(m, obj.TrialsAxes));
obj.TrialsGridMenu = uimenu(cm, "Text", "Grid lines", "Checked", "off", ...
    "MenuSelectedFcn", @(m, ~) toggleGrid(m, obj.TrialsAxes));
obj.TrialsLabelsMenu = uimenu(cm, "Text", "Trial labels", "Separator", "on");
obj.TrialsAxes.ContextMenu = cm;

obj.syncTrialsButtons();
obj.syncTrialsCuts();
obj.syncTrialsDerived();
end


function toggleTrialEdges(menu, ax)
%toggleTrialEdges  Show or hide the dotted lines at the trial line's onsets and offsets.
menu.Checked = ~menu.Checked;
set(findall(ax, "Tag", "trialEdges"), "Visible", menu.Checked);
end


function toggleGrid(menu, ax)
%toggleGrid  Show or hide the plot's grid lines.
menu.Checked = ~menu.Checked;
ax.XGrid = menu.Checked;
ax.YGrid = menu.Checked;
end
