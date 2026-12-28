function buildProjectTab(obj)
%buildProjectTab  Config name, project root / output root, the tags for
%   new datasets (under Scan: onAutoTags), name pattern,
%   dataset table, selection helpers, the dataset tags (Tags..., a click on
%   a Tags cell: onEditTags; the tag filter; the status filter), the dataset variables
%   (Variables..., a click on a Variables cell: onEditVariables), Stitch... (the selected
%   recordings as one dataset: onStitchRecordings), the Tools panel beside the table (the
%   datasets in the manifest viewer, the analysis app, phy or the file
%   browser) with the Notes panel under it (the active dataset's note in
%   <Name>_notes.json, DatasetNotes: syncNotesPanel, onNotesEdited), the Source settings panel under the table (the reader options of the
%   active dataset's recording system: Open Ephys, TDT; see
%   syncSourcePanel) and the Epsych2 behavior association panel.
%   The dataset table's Select column is the config's dataset selection
%   (Project.Selection / Project.Datasets); the Behavior panel edits the
%   config's Behavior section and associates session files per dataset.

g = uigridlayout(obj.TabProject, [5 1]);
g.RowHeight   = {'fit', 'fit', '1x', 'fit', 'fit'};
g.ColumnWidth = {'1x'};
g.Padding     = [10 10 10 10];
g.RowSpacing  = 8;
changed = @(~,~) obj.onConfigChanged();

% --- rows 1-4: config name / project root / output root / name pattern
% Each root has its Browse... right after its field; Scan and Refresh metadata
% follow the project root and what a scan takes (Recursive). The fields are
% 420 px wide and column 7 as wide as the Save-script box, so the row, with
% its buttons' icons, fits a 1240 px window.
top = uigridlayout(g, [4 8]);
top.Layout.Row = 1;
top.RowHeight   = {'fit', 30, 'fit', 'fit'};
top.ColumnWidth = {'fit', 420, 'fit', 'fit', 'fit', 'fit', 'fit', '1x'};
top.Padding     = [0 0 0 0];

lbl = uilabel(top, "Text", "Config name:");
lbl.Layout.Row = 1; lbl.Layout.Column = 1;
obj.ConfigNameField = uieditfield(top, "text", "Value", "Untitled", ...
    "Tooltip", "Name of this pipeline configuration (saved in the JSON).", ...
    "ValueChangedFcn", changed);
obj.ConfigNameField.Layout.Row = 1; obj.ConfigNameField.Layout.Column = 2;
lbl = uilabel(top, "Text", "Description:");
lbl.Layout.Row = 1; lbl.Layout.Column = 3;
obj.ConfigDescField = uieditfield(top, "text", "Placeholder", "optional", ...
    "ValueChangedFcn", changed);
obj.ConfigDescField.Layout.Row = 1; obj.ConfigDescField.Layout.Column = [4 7];
obj.ConfigDescField.Tooltip = "Free-text description saved in the config.";

lbl = uilabel(top, "Text", "Project root:");
lbl.Layout.Row = 2; lbl.Layout.Column = 1;
obj.RootPathField = uieditfield(top, "text", ...
    "Placeholder", "Folder scanned for recordings", ...
    "ValueChangedFcn", changed);
obj.RootPathField.Layout.Row = 2; obj.RootPathField.Layout.Column = 2;
obj.BrowseRootButton = uibutton(top, "Text", "Browse...", "Icon", buttonIcon("browse"), ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseRoot());
obj.BrowseRootButton.Layout.Row = 2; obj.BrowseRootButton.Layout.Column = 3;
obj.RecursiveCheckBox = uicheckbox(top, "Text", "Recursive", "Value", true, ...
    "Tooltip", "Scan searches every sub-folder of the project root. Off: only the root and the folders directly in it.", ...
    "ValueChangedFcn", changed);
obj.RecursiveCheckBox.Layout.Row = 2; obj.RecursiveCheckBox.Layout.Column = 4;
obj.ScanButton = uibutton(top, "Text", "Scan", "Icon", buttonIcon("scan"), ...
    "Tooltip", "Scan the project root for recordings.", ...
    "ButtonPushedFcn", @(~,~) obj.onScan());
obj.ScanButton.Layout.Row = 2; obj.ScanButton.Layout.Column = 5;
obj.RefreshMetaButton = uibutton(top, "Text", "Refresh metadata", "Icon", buttonIcon("redraw"), ...
    "ButtonPushedFcn", @(~,~) obj.onRefreshMetadata());
obj.RefreshMetaButton.Layout.Row = 2; obj.RefreshMetaButton.Layout.Column = 6;
obj.SaveScriptCheckBox = uicheckbox(top, "Text", "Save the pipeline script on each run", ...
    "Value", EphysPipelineConfig.defaults("Project").SaveScript, ...
    "Tooltip", "Each run (not a dry run) saves the config's standalone script, every setting written out, as <project root>\pipeline_<config name>.m, replacing the one the previous run saved. A file of that name that no run saved is left as it is.", ...
    "ValueChangedFcn", changed);
obj.SaveScriptCheckBox.Layout.Row = 2; obj.SaveScriptCheckBox.Layout.Column = 7;

lbl = uilabel(top, "Text", "Output root:", "Tooltip", ...
    "Per-dataset outputs (kilosort4/ or si_<sorter>/, *_extract[_LFP|_MUA|_SPIKE|_AUX|_CSD].mat, *_spikes.mat, exports) go under <root>/<Name>. Blank = next to each recording.");
lbl.Layout.Row = 3; lbl.Layout.Column = 1;
obj.OutputRootField = uieditfield(top, "text", ...
    "Placeholder", "blank = next to each recording", "ValueChangedFcn", changed);
obj.OutputRootField.Layout.Row = 3; obj.OutputRootField.Layout.Column = 2;
obj.BrowseOutputButton = uibutton(top, "Text", "Browse...", "Icon", buttonIcon("browse"), ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseOutput());
obj.BrowseOutputButton.Layout.Row = 3; obj.BrowseOutputButton.Layout.Column = 3;

% Tags for new datasets, under Scan: Project.AutoTag / NewDatasetTags (onAutoTags).
at = uigridlayout(top, [1 3]);
at.Layout.Row = 3; at.Layout.Column = [4 7];
at.RowHeight   = {'fit'};
at.ColumnWidth = {'fit', '1x', 'fit'};
at.Padding     = [0 0 0 0];
newTip = sprintf(['When a scan finds a dataset for the first time (it has no manifest yet), it gets these tags. ' ...
    'Saved in the config, so each project has its own. Datasets scanned before keep their tags. ' ...
    'Tags: separated by commas, %d to %d characters, letters, digits, - _ . (lowercased).'], ...
    TagSet.MinLength, TagSet.MaxLength);
obj.AutoTagCheckBox = uicheckbox(at, "Text", "Tag new datasets:", "Tooltip", newTip, ...
    "ValueChangedFcn", @(~, evt) obj.onAutoTags("check", evt));
obj.AutoTagField = uieditfield(at, "text", "Placeholder", "e.g. cohort-3, pilot", "Tooltip", newTip, ...
    "ValueChangedFcn", @(~, evt) obj.onAutoTags("field", evt));
obj.AutoTagButton = uibutton(at, "Text", "Choose...", "Icon", buttonIcon("checklist"), ...
    "Tooltip", "Pick the tags for new datasets from those in use, or type new ones.", ...
    "ButtonPushedFcn", @(~,~) obj.onAutoTags("choose"));

lbl = uilabel(top, "Text", "Name pattern:", "Tooltip", ...
    "Tokens parsed from each dataset name. {Token} = any text, {Token:yyMMdd} or {Token:yyyy-MM-dd} = that many digits (separators matched literally), {Token:regex} = a regular expression, * = ignored text. Open Ephys session folders: " + OpenEphysReader.DefaultNamePattern);
lbl.Layout.Row = 4; lbl.Layout.Column = 1;
obj.NamePatternField = uieditfield(top, "text", ...
    "Value", EphysPipelineConfig.defaults("Project").NamePattern, ...
    "Tooltip", lbl.Tooltip, "ValueChangedFcn", @(~,~) obj.onNameTokensChanged());
obj.NamePatternField.Layout.Row = 4; obj.NamePatternField.Layout.Column = 2;
obj.NameTokenGrid = uigridlayout(top, [1 1]);
obj.NameTokenGrid.Layout.Row = 4; obj.NameTokenGrid.Layout.Column = [3 7];
obj.NameTokenGrid.RowHeight = {'fit'};
obj.NameTokenGrid.Padding   = [0 0 0 0];

% --- row 2: table toolbar ----------------------------------------------------
% Three rows, so a 1280 px window holds it all: Datasets, the Tick Datasets
% panel (All Visible / All Selected, Clear all ticks under them; down all
% three rows), Tags... over Variables... over Stitch... (the selected rows' buttons, in a
% column wide enough for their icons) and the token filters on top; under the
% token filters the tag filter, then the names-match / "showing k of n" label
% and the scan status on its right; under the tag filter the status filter.
tb = uigridlayout(g, [3 7]);
tb.Layout.Row = 2;
tb.RowHeight   = {30, 30, 'fit'};
tb.ColumnWidth = {'fit', 110, 110, 130, 'fit', '3x', '2x'};
tb.Padding     = [0 0 0 0];
tb.RowSpacing  = 6;
lbl = uilabel(tb, "Text", "Datasets", "FontWeight", "bold");
lbl.Layout.Row = 1; lbl.Layout.Column = 1;
% The title counts the ticked datasets once a project is scanned (refreshDatasetMenu).
tp = uipanel(tb, "Title", "Tick Datasets", "Tooltip", ...
    "The ticks choose the datasets a run, a plan and every step take (none ticked = all of them).");
tp.Layout.Row = [1 3]; tp.Layout.Column = [2 3];
obj.TickPanel = tp;
tg = uigridlayout(tp, [2 2], "RowHeight", {'1x', '1x'}, "ColumnWidth", {'1x', '1x'}, ...
    "Padding", [6 4 6 4], "RowSpacing", 4, "ColumnSpacing", 6);
obj.SelectAllButton = uibutton(tg, "Text", "All Visible", "Icon", buttonIcon("tickVisible"), ...
    "Tooltip", "Tick every dataset shown (the filters hide the others).", ...
    "ButtonPushedFcn", @(~,~) obj.onSelectDatasets("all"));
obj.SelectAllButton.Layout.Row = 1; obj.SelectAllButton.Layout.Column = 1;
obj.SelectSelectedButton = uibutton(tg, "Text", "All Selected", "Icon", buttonIcon("tickSelected"), ...
    "Tooltip", ["Tick the datasets on the selected rows (Shift / Ctrl+click selects several; the active one when no row is selected)." ...
    "Ticks on other rows stay."], ...
    "ButtonPushedFcn", @(~,~) obj.onSelectDatasets("selected"));
obj.SelectSelectedButton.Layout.Row = 1; obj.SelectSelectedButton.Layout.Column = 2;
obj.SelectNoneButton = uibutton(tg, "Text", "Clear all ticks", "Icon", buttonIcon("tickClear"), ...
    "Tooltip", ["Untick every dataset, shown or filtered out."
    "With no row ticked, a run, a plan and every step take ALL the datasets."], ...
    "ButtonPushedFcn", @(~,~) obj.onSelectDatasets("none"));
obj.SelectNoneButton.Layout.Row = 2; obj.SelectNoneButton.Layout.Column = [1 2];
% Tags...: the selected rows' tags (bulk when two or more), else the active one's.
obj.TagsButton = uibutton(tb, "Text", "Tags...", "Icon", buttonIcon("tag"), ...
    "Tooltip", "Tag the datasets on the selected rows, ticked or not (Shift / Ctrl+click selects several; the active one when no row is selected). A click on a Tags cell tags that dataset.", ...
    "ButtonPushedFcn", @(~,~) obj.onEditTags());
obj.TagsButton.Layout.Row = 1; obj.TagsButton.Layout.Column = 4;
% Variables...: the selected rows' variables in a grid (one row per dataset), else the active one's.
obj.VariablesButton = uibutton(tb, "Text", "Variables...", "Icon", buttonIcon("variables"), ...
    "Tooltip", "Record values on the datasets of the selected rows (probe depth, dose, cohort...): a row per dataset, a column per variable; every change is kept in the manifest. A click on a Variables cell edits that dataset's.", ...
    "ButtonPushedFcn", @(~,~) obj.onEditVariables());
obj.VariablesButton.Layout.Row = 2; obj.VariablesButton.Layout.Column = 4;
% Stitch...: the selected rows' recordings as one dataset (never done by a scan or a run).
obj.StitchButton = uibutton(tb, "Text", "Stitch...", "Icon", buttonIcon("link"), ...
    "Tooltip", "Join the recordings on the selected rows (Ctrl+click selects several) into one dataset, for a session that was interrupted and restarted. A dialog shows what is joined first; the raw files are not changed. With a stitched dataset selected, undo it.", ...
    "ButtonPushedFcn", @(~,~) obj.onStitchRecordings());
obj.StitchButton.Layout.Row = 3; obj.StitchButton.Layout.Column = 4;
% One filter dropdown per name-pattern token (see syncTokenFilters).
obj.NameTokenFilterGrid = uigridlayout(tb, [1 1]);
obj.NameTokenFilterGrid.Layout.Row = 1; obj.NameTokenFilterGrid.Layout.Column = [5 7];
obj.NameTokenFilterGrid.RowHeight = {'fit'};
obj.NameTokenFilterGrid.ColumnWidth = {'fit'};
obj.NameTokenFilterGrid.Padding   = [12 0 0 0];
% The tag filter, as the EphysDatasetBrowser's: tags picked or typed (any / all of
% them), tags to leave out, and words to search for in the name, key and tags;
% refreshDatasetsTable applies it (datasetFilter) and lists the tags in use.
tf = uigridlayout(tb, [1 6]);
tf.Layout.Row = 2; tf.Layout.Column = 5;
tf.RowHeight   = {'fit'};
tf.ColumnWidth = {'fit', 120, 70, 'fit', 120, 130};
tf.Padding     = [12 0 0 0];
uilabel(tf, "Text", "Tags:", "Tooltip", ...
    "Show only datasets with these tags (any or all of them), without the tags after ""not"", and with every search word.");
obj.TagFilterDropDown = uidropdown(tf, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', ...
    "Tooltip", "Filter by tag: pick one, or type several separated by commas. A term that is no tag in use matches nothing.", ...
    "ValueChangedFcn", @(~,~) obj.onFilterChanged());
obj.TagFilterModeDropDown = uidropdown(tf, "Items", {'any of', 'all of'}, "ItemsData", {'any', 'all'}, ...
    "Value", 'any', "Tooltip", "any of: a dataset with at least one of the tags; all of: with every one", ...
    "ValueChangedFcn", @(~,~) obj.onFilterChanged());
uilabel(tf, "Text", "not");
obj.NotTagFilterDropDown = uidropdown(tf, "Items", {'(any)'}, "Editable", "on", "Value", '(any)', ...
    "Tooltip", "Leave out the datasets holding any of these tags: pick one, or type several separated by commas.", ...
    "ValueChangedFcn", @(~,~) obj.onFilterChanged());
obj.DatasetSearchField = uieditfield(tf, "text", "Placeholder", "search", ...
    "Tooltip", "Words in the name, key or tags: every word must appear (case ignored).", ...
    "ValueChangedFcn", @(~,~) obj.onFilterChanged());
% How many names match the pattern (or its error), and what the filters show.
obj.NameTokenStatusLabel = uilabel(tb, "Text", "", "FontColor", [0.4 0.4 0.4]);
obj.NameTokenStatusLabel.Layout.Row = 2; obj.NameTokenStatusLabel.Layout.Column = 6;
obj.ScanStatusLabel = uilabel(tb, "Text", "No datasets scanned yet.", "FontColor", [0.4 0.4 0.4], ...
    "HorizontalAlignment", "right");
obj.ScanStatusLabel.Layout.Row = 2; obj.ScanStatusLabel.Layout.Column = 7;
% The status filter, under the tag filter: a box per state a dataset can be
% in (behavior, pairing, sorting, phy, probe, impedance file);
% refreshDatasetsTable keeps the rows in any ticked state (datasetStatus).
states = { ...
    "nobehavior", "No behavior",  "No trial source: no Epsych2 session associated (or the one associated is not there now), and no TDT trial epocs."
    "unpaired",   "Not paired",   "A trial source, but no trial pairing recorded yet (Trials tab, or the run's behavior step)."
    "unapproved", "Not approved", "A trial pairing recorded but not approved yet (Trials tab: Approve pairing)."
    "unsorted",   "Not sorted",   "No sorted output there: never sorted, or the folder associated is not there now."
    "uncurated",  "Not curated in phy", "Sorted, but phy has not saved labels, merges or splits there yet (the Sorting cell reads ""auto"")."
    "noprobe",    "No probe",     "No probe of its own and no default probe, or the probe file is not there now."
    "hasimpedance", "Has impedance", "An Intan impedance file (*_impedance.csv) in the dataset's folder, or beside it measured on the recording's day: the file the Impedance tool opens (the Copy tab copies it into the session folder)."};
sf = uigridlayout(tb, [1 1 + height(states)]);
sf.Layout.Row = 3; sf.Layout.Column = [5 7];
sf.RowHeight   = {'fit'};
sf.ColumnWidth = repmat({'fit'}, 1, 1 + height(states));
sf.Padding     = [12 0 0 0];
sf.ColumnSpacing = 14;
uilabel(sf, "Text", "Status:", "Tooltip", ...
    ["Show only the datasets in a ticked state: with several ticked, a dataset in any of them shows." ...
    "Combined with the token and tag filters: a row shows when it passes them all. Saved with the config."]);
obj.StatusFilterChecks = matlab.ui.control.CheckBox.empty;
for k = 1:height(states)
    obj.StatusFilterChecks(k) = uicheckbox(sf, "Text", states{k, 2}, "UserData", states{k, 1}, ...
        "Tooltip", states{k, 3}, "ValueChangedFcn", @(~,~) obj.onFilterChanged());
end

% --- row 3: datasets table, and the Tools panel beside it --------------------
% Columns (headers, widths, the trailing hidden "DatasetIdx" that maps a row
% back to obj.Project.Datasets) are laid out by refreshDatasetsTable. Headers
% can be dragged into a new order, which refreshes keep, and a header click's
% sort is kept too (tableSort); right-click clears it.
mid = uigridlayout(g, [1 2]);
mid.Layout.Row = 3;
mid.RowHeight   = {'1x'};
mid.ColumnWidth = {'1x', 190};
mid.Padding     = [0 0 0 0];
left = uigridlayout(mid, [2 1], "RowHeight", {'1x', 18}, "ColumnWidth", {'1x'}, "Padding", [0 0 0 0], "RowSpacing", 2);
left.Layout.Row = 1; left.Layout.Column = 1;
obj.DatasetsTable = uitable(left, "ColumnRearrangeable", "on");
obj.DatasetsTable.Layout.Row = 1; obj.DatasetsTable.Layout.Column = 1;
buildEmptyState(obj, left);
hint = uilabel(left, "Text", "Right-click a column header for more (Clear sort). Drag a header to move its column; click a Tags cell to tag that dataset.", ...
    "FontColor", [0.4 0.4 0.4], "FontAngle", "italic");
hint.Layout.Row = 2; hint.Layout.Column = 1;
side = uigridlayout(mid, [2 1], "RowHeight", {'fit', '1x'}, "ColumnWidth", {'1x'}, "Padding", [0 0 0 0], "RowSpacing", 8);
side.Layout.Row = 1; side.Layout.Column = 2;
buildToolsPanel(obj, side);
buildNotesPanel(obj, side);
% Clicking a row makes its dataset the active one (highlighted; see selectDataset).
obj.DatasetsTable.CellSelectionCallback = @(~,evt) obj.onDatasetCellSelection(evt);
% Every click (a cell selected already too): one on a Tags cell opens the tag dialog.
obj.DatasetsTable.ClickedFcn = @(~,evt) obj.onDatasetsTableClicked(evt);
% Select is the only editable column: a tick changes the selection and the Dataset menu.
obj.DatasetsTable.CellEditCallback = @(~,~) ticksEdited(obj);
obj.DatasetsTable.DisplayDataChangedFcn = @(~, evt) obj.onTableSorted("Datasets", evt);
obj.DatasetsTable.ContextMenu = uicontextmenu(obj.Fig, ...
    "ContextMenuOpeningFcn", @(m, ~) obj.onTableSortMenu(m, "Datasets"));

% --- row 4: source settings of the active dataset's recording system ---------
buildSourcePanel(obj, g);

% --- row 5: behavior (Epsych2) panel -----------------------------------------
bp = uipanel(g, "Title", "Behavior files (Epsych2)", "Tooltip", ...
    "The Epsych2 session file of each dataset: associated per dataset and saved in its manifest.");
bp.Layout.Row = 5;
bg = uigridlayout(bp, [2 9]);
bg.RowHeight   = {'fit', 30};
bg.ColumnWidth = {'fit', 'fit', 440, 'fit', 'fit', 'fit', 'fit', '1x', 'fit'};   % 440: room for Add folder...'s icon

obj.BehEnableCheckBox = uicheckbox(bg, "Text", "Behavior as a pipeline step", ...
    "Tooltip", "When on, the run's behavior step pairs the trials of each dataset's session and writes its behavior file, first looking for a session for each dataset that has none (Search).", ...
    "ValueChangedFcn", changed);
obj.BehEnableCheckBox.Layout.Row = 1; obj.BehEnableCheckBox.Layout.Column = 1;
obj.BehSearchCheckBox = uicheckbox(bg, "Text", "Search", "Value", true, ...
    "Tooltip", "Look in these folders for a session for each dataset that has none. Off: the step uses only the sessions already associated (Associate file..., or the one in the recording folder).", ...
    "ValueChangedFcn", changed);
obj.BehSearchCheckBox.Layout.Row = 1; obj.BehSearchCheckBox.Layout.Column = 2;
obj.BehSearchDirsField = uieditfield(bg, "text", ...
    "Placeholder", "folders searched recursively for Epsych2 .mat files; separate with ;", ...
    "ValueChangedFcn", changed);
obj.BehSearchDirsField.Layout.Row = 1; obj.BehSearchDirsField.Layout.Column = 3;
obj.BehBrowseButton = uibutton(bg, "Text", "Add folder...", "Icon", buttonIcon("folderAdd"), ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseBehaviorDir());
obj.BehBrowseButton.Layout.Row = 1; obj.BehBrowseButton.Layout.Column = 4;
lbl = uilabel(bg, "Text", "Match:"); lbl.Layout.Row = 1; lbl.Layout.Column = 5;
obj.BehMatchDropDown = uidropdown(bg, "Items", {'prefix, then time', 'prefix only', 'time only'}, ...
    "ItemsData", {'prefix-then-time', 'prefix', 'time'}, "Value", 'prefix-then-time', ...
    "Tooltip", "prefix: the recording name starts with the session file stem (how Epsych2 names RHX recordings); time: nearest start time.", ...
    "ValueChangedFcn", changed);
obj.BehMatchDropDown.Layout.Row = 1; obj.BehMatchDropDown.Layout.Column = 6;
obj.BehMaxOffsetField = uieditfield(bg, "numeric", "Value", 30, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%g min", ...
    "Tooltip", "Time matching: maximum |session start - recording start|.", ...
    "ValueChangedFcn", changed);
obj.BehMaxOffsetField.Layout.Row = 1; obj.BehMaxOffsetField.Layout.Column = 7;

% Row 2, left to right: the step's button with the step's two options beside
% it, then, after a gap, the two buttons for the active dataset's own session
% (Associate file..., and Clear last).
% The step button's text and tooltip follow Behavior.Search (syncStepEnableStates).
obj.BehFindButton = uibutton(bg, "Text", "Match behavior for ticked", "Icon", buttonIcon("run"), ...
    "ButtonPushedFcn", @(~,~) obj.onRunStep("behavior"));
obj.BehFindButton.Layout.Row = 2; obj.BehFindButton.Layout.Column = [1 2];
bb = uigridlayout(bg, [1 5]);
bb.Layout.Row = 2; bb.Layout.Column = [3 7];
bb.ColumnWidth = {'fit', 'fit', 24, 'fit', 'fit'};   % column 3: the gap
bb.Padding     = [0 0 0 0];
obj.BehWriteFileCheckBox = uicheckbox(bb, "Text", "Write behavior .mat", "Value", true, ...
    "Tooltip", "The behavior step saves each associated session once as <name>_behavior.mat in the dataset's output folder.", ...
    "ValueChangedFcn", changed);
obj.BehWriteFileCheckBox.Layout.Column = 1;
obj.BehOverwriteCheckBox = uicheckbox(bb, "Text", "Re-match existing", ...
    "Tooltip", "Also re-match datasets that already have a session file.", ...
    "ValueChangedFcn", changed);
obj.BehOverwriteCheckBox.Layout.Column = 2;
obj.BehAssociateButton = uibutton(bb, "Text", "Associate file...", "Icon", buttonIcon("link"), ...
    "Tooltip", "Pick an Epsych2 session .mat for the dataset selected in the table.", ...
    "ButtonPushedFcn", @(~,~) obj.onAssociateBehavior());
obj.BehAssociateButton.Layout.Column = 4;
obj.BehClearButton = uibutton(bb, "Text", "Clear", "Icon", buttonIcon("unlink"), ...
    "Tooltip", "Remove the session association of the active dataset (the highlighted row).", ...
    "ButtonPushedFcn", @(~,~) obj.onClearBehavior());
obj.BehClearButton.Layout.Column = 5;
obj.BehStatusLabel = uilabel(bg, "Text", "", "FontColor", [0.4 0.4 0.4]);
obj.BehStatusLabel.Layout.Row = 2; obj.BehStatusLabel.Layout.Column = [8 9];
end


function buildEmptyState(obj, parent)
%buildEmptyState  The card that stands in for the datasets table until a project is scanned.
%   Three big buttons, centered: choose the project root (and scan it) and
%   scan the root set above, side by side, then, after a gap, try the app
%   on made-up data (File > Create synthetic test project). syncProjectEmptyState
%   shows the card while no dataset is scanned and the table otherwise.
p = uipanel(parent, "BorderType", "line", "BackgroundColor", [0.96 0.98 1.00], "Visible", "off");
p.Layout.Row = 1; p.Layout.Column = 1;
obj.ProjectEmptyPanel = p;
cg = uigridlayout(p, [5 6], "RowHeight", {'1x', 'fit', 'fit', 44, '1x'}, "ColumnWidth", {'1x', 230, 140, 16, 230, '1x'}, ...   % column 4: the gap
    "BackgroundColor", [0.96 0.98 1.00], "Padding", [20 10 20 10], "RowSpacing", 10, "ColumnSpacing", 14);
l = uilabel(cg, "Text", "No project is loaded yet.", "Tag", "ProjectEmptyHeading", "FontSize", 20, "FontWeight", "bold", ...
    "WordWrap", "on", "HorizontalAlignment", "center");   % text and the next label's: syncProjectEmptyState
l.Layout.Row = 2; l.Layout.Column = [1 6];
l = uilabel(cg, "Text", "Choose the folder that holds your recordings (the project root) and the app lists them here. Or try it first on made-up data.", ...
    "Tag", "ProjectEmptyText", "FontSize", 14, "WordWrap", "on", "HorizontalAlignment", "center", "FontColor", [0.25 0.25 0.3]);
l.Layout.Row = 3; l.Layout.Column = [1 6];
b1 = uibutton(cg, "Text", "Choose project root...", "Icon", buttonIcon("browse"), "Tooltip", "Pick the folder to scan for recordings, then scan it.", ...
    "ButtonPushedFcn", @(~,~) chooseRootAndScan(obj));
b1.Layout.Row = 4; b1.Layout.Column = 2;
b2 = uibutton(cg, "Text", "Scan", "Icon", buttonIcon("scan"), "Tooltip", "Scan the project root (set above) for recordings.", ...
    "ButtonPushedFcn", @(~,~) obj.onScan());
b2.Layout.Row = 4; b2.Layout.Column = 3;
b3 = uibutton(cg, "Text", "Try with made-up data", "Icon", buttonIcon("synthetic"), "Tooltip", "File > Create synthetic test project: write four synthetic recordings with sessions and sorted output, open and scan them.", ...
    "ButtonPushedFcn", @(~,~) obj.onCreateSyntheticProject());
b3.Layout.Row = 4; b3.Layout.Column = 5;
obj.ProjectEmptyButtons = [b1 b2 b3];
end


function chooseRootAndScan(obj)
%chooseRootAndScan  The card's first button: Browse... for the project root, then Scan when one was chosen.
before = string(obj.RootPathField.Value);
obj.onBrowseRoot();
now = string(obj.RootPathField.Value);
if now ~= "" && now ~= before
    obj.onScan();
end
end


function ticksEdited(obj)
obj.refreshDatasetMenu();
obj.onConfigChanged();
end


function buildSourcePanel(obj, parent)
%buildSourcePanel  The reader options of the active dataset's recording system.
%   One row per system with settings (Open Ephys, TDT) and a note row; only
%   the row of the active dataset's system shows (syncSourcePanel). The
%   options are the config's Acquisition section, so they apply to every
%   dataset of that system in the project; a change rescans the project
%   (onAcquisitionChanged).
obj.SourcePanel = uipanel(parent, "Title", "Source settings");
obj.SourcePanel.Layout.Row = 4;
obj.SourceGrid = uigridlayout(obj.SourcePanel, [3 1]);
obj.SourceGrid.RowHeight   = {'fit', 0, 0};
obj.SourceGrid.ColumnWidth = {'1x'};
obj.SourceGrid.RowSpacing  = 0;
obj.SourceGrid.Padding     = [8 4 8 4];
obj.SourceNoteLabel = uilabel(obj.SourceGrid, "Text", AppDialog.noProject(), "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.SourceNoteLabel.Layout.Row = 1;
changed = @(~,~) obj.onAcquisitionChanged();
scope = " Applies to every %s in the project; a change rescans it.";

% --- Open Ephys: Acquisition.OpenEphys -----------------------------------------
oe = uigridlayout(obj.SourceGrid, [1 8]);
oe.Layout.Row = 2;
oe.RowHeight   = {'fit'};
oe.ColumnWidth = {230, 'fit', 90, 'fit', 180, 'fit', 180, '1x'};
oe.Padding     = [0 0 0 0];
oe.Visible     = "off";
obj.SourceOEGrid = oe;
obj.OERecordingsDropDown = uidropdown(oe, ...
    "Items", {'join recordings (one dataset)', 'one dataset per recording', 'single recording only'}, ...
    "ItemsData", {'concatenate', 'separate', 'single'}, "Value", 'concatenate', ...
    "Tooltip", ["A session with several recordings (recording stopped and restarted, or acquisition restarted):" ...
        "join: one dataset, the recordings end to end" ...
        "one dataset per recording: a part folder per recording inside the session folder (created by the scan), named from its start time" ...
        "single: a session must hold one recording" ...
        sprintf(strtrim(scope), "Open Ephys session")], ...
    "ValueChangedFcn", changed);
obj.OERecordingsDropDown.Layout.Column = 1;
lbl = uilabel(oe, "Text", "Record node:", "HorizontalAlignment", "right");
lbl.Layout.Column = 2;
obj.OERecordNodeField = uieditfield(oe, "text", "Placeholder", "automatic", ...
    "Tooltip", "Record Node id to read (e.g. 101). Blank: the only one, or the lowest id when a session has several." ...
        + sprintf(scope, "Open Ephys session"), ...
    "ValueChangedFcn", changed);
obj.OERecordNodeField.Layout.Column = 3;
lbl = uilabel(oe, "Text", "Stream:", "HorizontalAlignment", "right");
lbl.Layout.Column = 4;
obj.OEStreamField = uieditfield(oe, "text", "Placeholder", "automatic", ...
    "Tooltip", "Continuous stream to read (its name, e.g. Rhythm Data). Blank: the stream with the most headstage channels." ...
        + sprintf(scope, "Open Ephys session"), ...
    "ValueChangedFcn", changed);
obj.OEStreamField.Layout.Column = 5;
lbl = uilabel(oe, "Text", "Event stream:", "HorizontalAlignment", "right");
lbl.Layout.Column = 6;
obj.OEEventStreamField = uieditfield(oe, "text", "Placeholder", "the continuous stream's own", ...
    "Tooltip", ["Open Ephys only: the stream whose TTL events to use when they are recorded on another stream than the continuous data (an NI-DAQ beside Neuropixels). Leave empty to use the continuous stream's own TTLs." ...
        "Script name: Acquisition.OpenEphys.EventStream"], ...
    "ValueChangedFcn", changed);
obj.OEEventStreamField.Layout.Column = 7;

% --- TDT: Acquisition.TDT --------------------------------------------------------
td = uigridlayout(obj.SourceGrid, [1 5]);
td.Layout.Row = 3;
td.RowHeight   = {'fit'};
td.ColumnWidth = {'fit', 180, 'fit', 110, '1x'};
td.Padding     = [0 0 0 0];
td.Visible     = "off";
obj.SourceTDTGrid = td;
lbl = uilabel(td, "Text", "Stream:", "HorizontalAlignment", "right");
lbl.Layout.Column = 1;
obj.TDTStreamDropDown = uidropdown(td, "Items", {'automatic'}, "Value", 'automatic', "Editable", "on", ...
    "Tooltip", "The stream store read as the amplifier channels (pick one of the active block's, or type a name). automatic: the stream with the most channels, the highest rate among those." ...
        + sprintf(scope, "TDT block"), ...
    "ValueChangedFcn", changed);
obj.TDTStreamDropDown.Layout.Column = 2;
lbl = uilabel(td, "Text", "Gain (µV per unit):", "HorizontalAlignment", "right");
lbl.Layout.Column = 3;
obj.TDTGainField = uieditfield(td, "text", "Placeholder", "automatic", ...
    "Tooltip", "Microvolts per stored value. Blank: 1e6 for float streams (TDT stores them in volts). A stream stored as integers needs it: the block does not record its scale." ...
        + sprintf(scope, "TDT block"), ...
    "ValueChangedFcn", changed);
obj.TDTGainField.Layout.Column = 4;
obj.TDTStatusLabel = uilabel(td, "Text", "", "FontColor", [0.4 0.4 0.4]);
obj.TDTStatusLabel.Layout.Column = 5;
end


function buildToolsPanel(obj, parent)
%buildToolsPanel  Open the active or the ticked datasets in another program.
%   The scope box chooses the datasets (toolTargets), the label names them
%   and each button opens them in one program (onOpenTool), or puts their
%   manifest files on the clipboard (onCopyManifests). Everything
%   is off until a scan (syncToolsPanel). The buttons are a list, one under
%   the other: the manifest's two, the impedance file (onViewImpedance), the
%   two programs, the folder. Each has its icon (manifest, clipboard, probe,
%   analysis app, phy, folder) and is left-aligned, so the icons line up;
%   the rows are 28 px with 4 px between, which leaves the Notes panel
%   under them more of the column.
tp = uipanel(parent, "Title", "Tools");
tp.Layout.Row = 1; tp.Layout.Column = 1;
tg = uigridlayout(tp, [8 1]);
tg.RowHeight   = {'fit', 'fit', 28, 28, 28, 28, 28, 28};
tg.ColumnWidth = {'1x'};
tg.RowSpacing  = 4;
tg.Padding     = [8 8 8 8];
obj.ToolsScopeDropDown = uidropdown(tg, "Items", {'Active dataset', 'Ticked datasets'}, ...
    "ItemsData", {'active', 'ticked'}, "Value", 'active', ...
    "Tooltip", ["What the buttons below open:" ...
        "Active dataset: the highlighted row" ...
        "Ticked datasets: the ticked rows, or every dataset when none is ticked"], ...
    "ValueChangedFcn", @(~,~) obj.syncToolsPanel());
obj.ToolsTargetLabel = uilabel(tg, "Text", AppDialog.noProject(), "WordWrap", "on", ...
    "FontColor", [0.4 0.4 0.4]);
obj.ToolsManifestButton = uibutton(tg, "Text", "Manifest viewer", "Icon", buttonIcon("manifest"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Open each dataset's <Name>_manifest.json in the manifest viewer, a window each.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenTool("manifest"));
obj.ToolsCopyManifestsButton = uibutton(tg, "Text", "Copy manifests", "Icon", buttonIcon("clipboard"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Put each dataset's <Name>_manifest.json on the clipboard as files, to paste into a folder, an e-mail or a chat. A message then names the files copied.", ...
    "ButtonPushedFcn", @(~,~) obj.onCopyManifests());
obj.ToolsImpedanceButton = uibutton(tg, "Text", "Impedance", "Icon", buttonIcon("probe"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Open each dataset's Intan impedance file (<SUBJ>_<date>_<time>_impedance.csv, which the Copy tab copies into its folder): a table of the channels, the probe colored by impedance and a histogram, a window each. On only when one of these datasets has an impedance file.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenTool("impedance"));
obj.ToolsAnalysisButton = uibutton(tg, "Text", "Analysis app", "Icon", buttonIcon("analysisApp"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Open the analysis app (PSTHs, rasters, evoked potentials, rates, tuning, probe maps) on these datasets' outputs, all in one window.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenTool("analysis"));
obj.ToolsPhyButton = uibutton(tg, "Text", "phy", "Icon", buttonIcon("phy"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Launch phy template-gui on each dataset's sorted output (the ones with a params.py), a window each.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenTool("phy"));
obj.ToolsFolderButton = uibutton(tg, "Text", "Output folder", "Icon", buttonIcon("openFolder"), ...
    "HorizontalAlignment", "left", "Enable", "off", ...
    "Tooltip", "Open each dataset's output folder in the file browser.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenTool("folder"));
end


function buildNotesPanel(obj, parent)
%buildNotesPanel  The active dataset's note, under the Tools panel.
%   The note on the dataset in <Name>_notes.json (DatasetNotes), the one
%   the analysis app's notepad writes: what is typed is saved when the box
%   loses focus (onNotesEdited); the panel follows the active dataset
%   (syncNotesPanel) and is off until a scan.
obj.NotesPanel = uipanel(parent, "Title", "Notes");
obj.NotesPanel.Layout.Row = 2; obj.NotesPanel.Layout.Column = 1;
ng = uigridlayout(obj.NotesPanel, [1 1], "RowHeight", {'1x'}, "ColumnWidth", {'1x'}, "Padding", [8 8 8 8]);
obj.NotesArea = uitextarea(ng, "WordWrap", "on", "Enable", "off", ...
    "Placeholder", "Scan a project to write notes on its datasets.", ...
    "Tooltip", "The note on the active dataset (the highlighted row): what happened in the session, why a recording is odd. Saved when you click elsewhere.", ...
    "ValueChangedFcn", @(~,~) obj.onNotesEdited());
end
