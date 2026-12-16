function buildSortingTab(obj)
%buildSortingTab  Sorting step: Kilosort4, or a SpikeInterface sorter, on a .bin of the recording.
%   Edits the config's Sorting section (gatherSortingSection /
%   applySortingSection): the sorter (Sorting.Sorter: Kilosort4, or a
%   SpikeInterface sorter found in the Python env with "Find SpikeInterface
%   sorters", onFindSorters), Python paths, execution mode and, for
%   Kilosort4, every Kilosort4 parameter from
%   EphysPipelineConfig.kilosortParamSpec, with "Optimize for probe"
%   (onOptimizeKS4ForProbe) and "Reset to defaults" (onResetKS4Params)
%   above the parameters. For a SpikeInterface sorter those rows give way to
%   its parameters as JSON (SIPanel: Sorting.SIParams.<sorter>, seeded with
%   SpikeInterface's defaults, beside their descriptions; showSorterControls).
%   The "Bin folder" field (Sorting.BinDir, onBrowseBinDir) puts the sorting
%   .bin in a folder of its own instead of the dataset's output folder.
%   "Write the .bin filtered" (Sorting.BinFilter, on by default) writes it
%   band-pass filtered between "High-pass (Hz)" and "Low-pass (Hz)"
%   (Sorting.BinHighpassHz, BinLowpassHz; 0 = no low-pass), so phy shows
%   the spike band.
%   Each Kilosort4 parameter's name is a link: clicking it opens a modal
%   window with the parameter's definition, function, impact, tuning and
%   defaults (showKS4ParamInfo, from ks4ParamHelp).
%   The right column shows the
%   active dataset's sorted-output association (auto-discovered or pinned
%   with "Use folder..."; "Use auto" goes back, "Open in phy" opens it) and
%   what phy did there (a lamp and a line, from EphysDataset.phyStatus: not
%   opened, opened, modified; the circling arrows beside it read the folder
%   again). Under that panel the log of the background runs streams, and
%   the last row is the step's own, laid out as on every step tab: "Run
%   this step" at the left (it runs the selected datasets, not the active
%   one), then here the progress of the background runs.
%
%   Buttons: a "..." browse is the folder icon alone (its tooltip names it);
%   the others keep their text beside an icon (buttonIcon).

spec = EphysPipelineConfig.kilosortParamSpec();
groups = unique({spec.group}, 'stable');

nRows = 10;
for gi = 1:numel(groups)
    np = sum(strcmp({spec.group}, groups{gi}));
    nRows = nRows + 1 + ceil(np / 2);
end
nRows = nRows + 5;

g = uigridlayout(obj.TabSorting, [1 2]);
g.ColumnWidth = {720, '1x'};
g.Padding     = [10 10 10 10];
changed = @(~,~) obj.onConfigChanged();

% =================== left column: configuration ===================
cfg = uipanel(g, "Title", "Sorting settings (config: Sorting)");
cfg.Layout.Column = 1;
cg = uigridlayout(cfg, [nRows 5]);
cg.Scrollable  = "on";
cg.RowHeight   = repmat({26}, 1, nRows);
cg.ColumnWidth = {150, '1x', 150, '1x', 30};

r = 1;
obj.SortEnableCheckBox = uicheckbox(cg, "Text", "Enable the Sorting step (Kilosort4)", ...
    "FontWeight", "bold", "Value", false, "ValueChangedFcn", changed);
obj.SortEnableCheckBox.Layout.Row = r; obj.SortEnableCheckBox.Layout.Column = [1 3];
obj.SortSkipExistingCheckBox = uicheckbox(cg, "Text", "Skip datasets already sorted", ...
    "Value", true, "ValueChangedFcn", changed, ...
    "Tooltip", "On by default: a re-sort takes hours and sets the earlier sort's curation aside. Turn it off to sort a dataset again.");
obj.SortSkipExistingCheckBox.Layout.Row = r; obj.SortSkipExistingCheckBox.Layout.Column = [4 5];

r = r + 1;
l = lab(cg, "Sorter:", r);
l.Tooltip = "Kilosort4 (run natively), or a SpikeInterface sorter installed in the Python env below.";
% The box takes the room its button leaves: the button is as wide as its icon and text.
sb = uigridlayout(cg, [1 2], "Padding", [0 0 0 0]);
sb.Layout.Row = r; sb.Layout.Column = [2 5];
sb.RowHeight = {'1x'}; sb.ColumnWidth = {'1x', 'fit'};
obj.SortSorterDropDown = uidropdown(sb, "Items", {'Kilosort4'}, "ItemsData", {'kilosort4'}, ...
    "Value", 'kilosort4', "ValueChangedFcn", @(~,~) obj.onSorterChanged());
obj.SortSorterDropDown.Layout.Row = 1; obj.SortSorterDropDown.Layout.Column = 1;
obj.SIFindSortersButton = uibutton(sb, "Text", "Find SpikeInterface sorters", "Icon", buttonIcon("scan"), ...
    "Tooltip", ["List the SpikeInterface sorters installed in the Python env (Python exe / Conda env " ...
     "below), with their default parameters. The list is remembered."], ...
    "ButtonPushedFcn", @(~,~) obj.onFindSorters());
obj.SIFindSortersButton.Layout.Row = 1; obj.SIFindSortersButton.Layout.Column = 2;

r = r + 1;
lab(cg, "Python exe:", r);
obj.PythonExeField = uieditfield(cg, "text", "Placeholder", "kilosort env python.exe", ...
    "ValueChangedFcn", @(~,~) pythonChanged(obj));
obj.PythonExeField.Layout.Row = r; obj.PythonExeField.Layout.Column = [2 4];
obj.BrowsePythonButton = uibutton(cg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the Python executable (python.exe) of the env the sorter is installed in.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowsePython());
obj.BrowsePythonButton.Layout.Row = r; obj.BrowsePythonButton.Layout.Column = 5;

r = r + 1;
l = lab(cg, "Conda env:", r);
l.Tooltip = "Optional. When set, the pipeline runs via 'conda run -n <env>'. Leave blank if the Python exe above is already the kilosort env python.";
obj.CondaEnvField = uieditfield(cg, "text", "Placeholder", "optional (e.g. kilosort)", ...
    "ValueChangedFcn", changed);
obj.CondaEnvField.Layout.Row = r; obj.CondaEnvField.Layout.Column = 2;
l = lab(cg, "Execution:", r); l.Layout.Column = 3;
obj.ExecModeDropDown = uidropdown(cg);
obj.ExecModeDropDown.Items = {'Non-blocking (background)', 'Blocking (wait)'};
obj.ExecModeDropDown.ItemsData = {false, true};
obj.ExecModeDropDown.Value = false;
obj.ExecModeDropDown.ValueChangedFcn = changed;
obj.ExecModeDropDown.Layout.Row = r; obj.ExecModeDropDown.Layout.Column = [4 5];

r = r + 1;
obj.DryRunCheckBox = uicheckbox(cg, "Text", "Dry run (write the run files only)", ...
    "ValueChangedFcn", changed);
obj.DryRunCheckBox.Layout.Row = r; obj.DryRunCheckBox.Layout.Column = [1 3];

r = r + 1;
l = lab(cg, "Bin folder:", r);
l.Tooltip = "Folder the .bin of each dataset is written to (<folder>/<Name>.bin and its .json sidecar), apart " + ...
    "from the other outputs: the .bin is as large as the recording, so this keeps it out of the output folders " + ...
    "you copy. Blank = the dataset's output folder (<output root>/<Name>).";
obj.SortBinDirField = uieditfield(cg, "text", "Placeholder", "blank = the project output root", ...
    "Tooltip", l.Tooltip, "ValueChangedFcn", changed);
obj.SortBinDirField.Layout.Row = r; obj.SortBinDirField.Layout.Column = [2 4];
obj.BrowseBinDirButton = uibutton(cg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the folder for the sorting .bin files.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseBinDir());
obj.BrowseBinDirButton.Layout.Row = r; obj.BrowseBinDirButton.Layout.Column = 5;

r = r + 1;
tip = "On by default: the .bin is written band-pass filtered (zero-phase), so phy, which reads it, shows the " + ...
    "spike band the sorter sorted instead of the broadband signal. The sorter filters it again as it always " + ...
    "does. Off: the .bin is the broadband recording.";
obj.SortBinFilterCheckBox = uicheckbox(cg, "Text", "Write the .bin filtered (for Kilosort4 and phy)", ...
    "Value", true, "Tooltip", tip, "ValueChangedFcn", @(~,~) binFilterChanged(obj));
obj.SortBinFilterCheckBox.Layout.Row = r; obj.SortBinFilterCheckBox.Layout.Column = [1 5];

r = r + 1;
l = lab(cg, "High-pass (Hz):", r);
l.Tooltip = "The .bin's high-pass cut-off (4th-order Butterworth). 300 Hz is Kilosort4's own highpass_cutoff.";
obj.SortBinHighpassField = uieditfield(cg, "numeric", "Value", 300, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "Tooltip", l.Tooltip, "ValueChangedFcn", changed);
obj.SortBinHighpassField.Layout.Row = r; obj.SortBinHighpassField.Layout.Column = 2;
l = lab(cg, "Low-pass (Hz):", r); l.Layout.Column = 3;
l.Tooltip = "The .bin's low-pass cut-off (4th-order Butterworth), below half the sample rate. 0 = none (high-pass only).";
obj.SortBinLowpassField = uieditfield(cg, "numeric", "Value", 6000, "Limits", [0 Inf], ...
    "Tooltip", l.Tooltip, "ValueChangedFcn", changed);
obj.SortBinLowpassField.Layout.Row = r; obj.SortBinLowpassField.Layout.Column = [4 5];

r = r + 1;
note = uilabel(cg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Artifact silencing (manual periods always; automatic detection when enabled) is configured on the Artifacts tab, the way they are erased included; those periods are erased in the .bin Kilosort4 sorts.");
note.Layout.Row = r; note.Layout.Column = [1 5];
obj.SortNoteLabel = note;

% --- Kilosort4 parameters (from kilosortParamSpec), two per row ---
r = r + 1;
rKS4 = r;   % first of the rows a SpikeInterface sorter's parameters take over
% The heading with its two buttons at the right end, as the SpikeInterface
% panel's heading has them (buildSIPanel): Reset to defaults last and apart,
% in the same place for either sorter.
kh = uigridlayout(cg, [1 4], "Padding", [0 0 0 0]);
kh.Layout.Row = r; kh.Layout.Column = [1 5];
kh.RowHeight = {'1x'}; kh.ColumnWidth = {'1x', 170, 6, 170};
l = uilabel(kh, "Text", "Kilosort4 parameters", "FontWeight", "bold");
l.Layout.Row = 1; l.Layout.Column = 1;
obj.KSOptimizeButton = uibutton(kh, "Text", "Optimize for probe", "Icon", buttonIcon("tune"), ...
    "Tooltip", ["Load the Kilosort4 parameters saved for the probe of the active dataset (the Dataset box " ...
     "on the right; else the default probe) from <probe>.ks4.json next to the probe map. " ...
     "When there is no such file, offers to generate one from the current parameters or from the probe layout."], ...
    "ButtonPushedFcn", @(~,~) obj.onOptimizeKS4ForProbe());
obj.KSOptimizeButton.Layout.Row = 1; obj.KSOptimizeButton.Layout.Column = 2;
obj.KSResetButton = uibutton(kh, "Text", "Reset to defaults", "Icon", buttonIcon("reset"), ...
    "Tooltip", "Put every Kilosort4 parameter below back to its default and clear the extra settings JSON.", ...
    "ButtonPushedFcn", @(~,~) obj.onResetKS4Params());
obj.KSResetButton.Layout.Row = 1; obj.KSResetButton.Layout.Column = 4;

obj.ParamControls = struct();
for gi = 1:numel(groups)
    gp = spec(strcmp({spec.group}, groups{gi}));
    r = r + 1;
    sep(cg, groups{gi}, r);
    for k = 1:numel(gp)
        s = gp(k);
        if mod(k, 2) == 1
            r = r + 1;
            lcol = 1;
        else
            lcol = 3;
        end
        % The name is a link (no URL): clicking it shows the parameter's details.
        l = uihyperlink(cg, "Text", [s.label ':'], "Tooltip", s.tip + " (Click for its details.)", ...
            "HyperlinkClickedFcn", @(~,~) showKS4ParamInfo(obj, s.name));
        l.VisitedColor = l.FontColor;   % no visited color: the links are not pages
        l.Layout.Row = r;
        l.Layout.Column = lcol;
        ctrl = makeControl(cg, s, changed);
        ctrl.Layout.Row = r;
        ctrl.Layout.Column = lcol + 1;
        obj.ParamControls.(s.name) = ctrl;
    end
end

% --- free-form extra settings ---
r = r + 1;
l = uilabel(cg, "Text", "Extra settings (JSON):", "VerticalAlignment", "top");
l.Layout.Row = r; l.Layout.Column = 1;
l.Tooltip = "Any additional KS4 settings as JSON; these override the fields above.";
obj.ExtraSettingsArea = uitextarea(cg, "Value", {'{'; '}'}, ...
    "Placeholder", '{ "x_centers": 2 }', "ValueChangedFcn", changed);
obj.ExtraSettingsArea.Layout.Row = r; obj.ExtraSettingsArea.Layout.Column = [2 5];
cg.RowHeight{r} = 70;

r = r + 1;
obj.KSDocsLink = uihyperlink(cg, "Text", "Kilosort4 parameter docs", ...
    "URL", "https://kilosort.readthedocs.io/en/latest/parameters.html");
obj.KSDocsLink.Layout.Row = r; obj.KSDocsLink.Layout.Column = [2 3];

% Everything on those rows (the heading's grid with its buttons too), hidden while a SpikeInterface sorter is chosen.
kids = cg.Children;
rows = arrayfun(@(c) c.Layout.Row(1), kids);
obj.KS4ParamWidgets = kids(rows >= rKS4 & rows <= r);
buildSIPanel(obj, cg, [rKS4 r]);

% =================== right column: results association, log, the step's row ===================
right = uigridlayout(g, [3 1]);
right.Layout.Column = 2;
right.RowHeight = {'fit', '1x', 30};
right.Padding = [0 0 0 0];

% The active dataset's sorted output: which folder, what phy did there, and
% the buttons that act on it. (Run this step is not here: it runs the
% selected datasets.)
resPanel = uipanel(right, "Title", "Sorted output");
resPanel.Layout.Row = 1;
rg = uigridlayout(resPanel, [4 2]);
rg.RowHeight   = {'fit', 'fit', 'fit', 30};
rg.ColumnWidth = {'fit', '1x'};
l = uilabel(rg, "Text", "Dataset:");
l.Layout.Row = 1; l.Layout.Column = 1;
[obj.SortDatasetDropDown, dsBox] = obj.datasetPicker(rg, "sorting");
dsBox.Layout.Row = 1; dsBox.Layout.Column = 2;
obj.SortResultsLabel = uilabel(rg, "Text", AppDialog.noProject(), ...
    "WordWrap", "on", "FontColor", [0.3 0.3 0.3]);
obj.SortResultsLabel.Layout.Row = 2; obj.SortResultsLabel.Layout.Column = [1 2];
% What phy did in the sorted output (EphysDataset.phyStatus; refreshSortingLabel),
% and the circling arrows that read the folder again.
pg = uigridlayout(rg, [1 3]);
pg.Layout.Row = 3; pg.Layout.Column = [1 2];
pg.ColumnWidth = {20, '1x', 30};
pg.RowHeight = {'fit'};
pg.Padding = [0 0 0 0];
obj.SortPhyLamp = uilamp(pg, "Color", [0.75 0.75 0.75], "Tooltip", ...
    "Gray: not opened in phy. Amber: opened in phy, or saved without a change. Green: modified in phy.");
obj.SortPhyLamp.Layout.Row = 1; obj.SortPhyLamp.Layout.Column = 1;
obj.SortPhyLabel = uilabel(pg, "Text", "", "WordWrap", "on");
obj.SortPhyLabel.Layout.Row = 1; obj.SortPhyLabel.Layout.Column = 2;
obj.SortPhyRefreshButton = uibutton(pg, "Text", "", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Refresh: read the sorted-output folder again (after saving in phy).", ...
    "ButtonPushedFcn", @(~,~) obj.refreshSortingLabel());
obj.SortPhyRefreshButton.Layout.Row = 1; obj.SortPhyRefreshButton.Layout.Column = 3;
% The folder's buttons, each as wide as its icon and text: which folder
% (pin one, or back to the automatic one), then, after a gap, open it in phy
% (that button grows when stylePhyButton makes it "Open in phy (curated)").
ag = uigridlayout(rg, [1 5], "Padding", [0 0 0 0], "ColumnSpacing", 6);
ag.Layout.Row = 4; ag.Layout.Column = [1 2];
ag.RowHeight = {'1x'}; ag.ColumnWidth = {'fit', 'fit', 12, 'fit', '1x'};
obj.SortUseFolderButton = uibutton(ag, "Text", "Use folder...", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Pin a sorted (phy) results folder (e.g. sorted elsewhere or a curated copy); saved in the manifest.", ...
    "ButtonPushedFcn", @(~,~) obj.onUseSortingFolder());
obj.SortUseFolderButton.Layout.Row = 1; obj.SortUseFolderButton.Layout.Column = 1;
obj.SortUseAutoButton = uibutton(ag, "Text", "Use auto", "Icon", buttonIcon("reset"), ...
    "Tooltip", "Back to the run under <output root>/<Name>/kilosort4.", ...
    "ButtonPushedFcn", @(~,~) obj.onUseAutoSorting());
obj.SortUseAutoButton.Layout.Row = 1; obj.SortUseAutoButton.Layout.Column = 2;
obj.SortPhyButton = uibutton(ag, "Text", "Open in phy", "Icon", buttonIcon("phy"), ...
    "ButtonPushedFcn", @(~,~) obj.onLaunchPhy());
obj.SortPhyButton.Layout.Row = 1; obj.SortPhyButton.Layout.Column = 4;

logPanel = uipanel(right, "Title", "Kilosort4 log (background runs stream here)");
logPanel.Layout.Row = 2;
obj.KSLogPanel = logPanel;
lg = uigridlayout(logPanel, [1 1]);
obj.KSLogArea = uitextarea(lg, "Editable", "off");

% The step's row, as on every step tab: Run this step (150 px) at the left
% of a 30 px row, what else the step has after it. Here: the progress of
% the background runs, under the log they stream to.
sr = uigridlayout(right, [1 2], "Padding", [0 0 0 0]);
sr.Layout.Row = 3;
sr.RowHeight = {'1x'}; sr.ColumnWidth = {150, '1x'};
obj.RunStepSortingButton = uibutton(sr, "Text", "Run this step", "Icon", buttonIcon("run"), ...
    "Tooltip", "Run the Sorting step for the selected datasets (progress on the Run tab).", ...
    "ButtonPushedFcn", @(~,~) obj.onRunStep("sorting"));
obj.RunStepSortingButton.Layout.Row = 1; obj.RunStepSortingButton.Layout.Column = 1;
obj.KSProgressLabel = uilabel(sr, "Text", "Idle.", "FontColor", [0.4 0.4 0.4]);
obj.KSProgressLabel.Layout.Row = 1; obj.KSProgressLabel.Layout.Column = 2;

obj.refreshSorterItems();   % the sorters remembered from the last Find
end


function buildSIPanel(obj, cg, rows)
%buildSIPanel  A SpikeInterface sorter's parameters, over the Kilosort4 parameter ROWS of CG.
%   The JSON (Sorting.SIParams.<sorter>) on the left, what each parameter
%   is on the right (spikeinterface.sorters.get_sorter_params_description).
changed = @(~,~) obj.onConfigChanged();
obj.SIPanel = uipanel(cg, "BorderType", "none", "Visible", "off");
obj.SIPanel.Layout.Row = rows; obj.SIPanel.Layout.Column = [1 5];
sg = uigridlayout(obj.SIPanel, [4 2]);
sg.RowHeight = {26, 'fit', '1x', 22};   % the heading: as high as the Kilosort4 one it stands in for
sg.ColumnWidth = {'3x', '2x'};
sg.Padding = [0 0 0 0];
head = uigridlayout(sg, [1 2]);
head.Layout.Row = 1; head.Layout.Column = [1 2];
head.RowHeight = {'1x'};
head.ColumnWidth = {'1x', 170};   % Reset to defaults where the Kilosort4 heading has it
head.Padding = [0 0 0 0];
obj.SIParamsTitle = uilabel(head, "Text", "SpikeInterface sorter parameters", "FontWeight", "bold");
obj.SIResetButton = uibutton(head, "Text", "Reset to defaults", "Icon", buttonIcon("reset"), ...
    "Tooltip", "Put the sorter's parameters back to SpikeInterface's defaults.", ...
    "ButtonPushedFcn", @(~,~) obj.onResetSIParams());
obj.SIInfoLabel = uilabel(sg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", "");
obj.SIInfoLabel.Layout.Row = 2; obj.SIInfoLabel.Layout.Column = [1 2];
mono = get(groot, "FixedWidthFontName");
obj.SIParamsArea = uitextarea(sg, "FontName", mono, "Value", {'{'; '}'}, "ValueChangedFcn", changed, ...
    "Tooltip", ["The sorter's parameters as JSON, merged over SpikeInterface's defaults when it runs " ...
     "(nested objects key by key). Names the sorter does not have are dropped (the run's log says which)."]);
obj.SIParamsArea.Layout.Row = 3; obj.SIParamsArea.Layout.Column = 1;
obj.SIParamsHelpArea = uitextarea(sg, "Editable", "off", "Value", {''}, "FontColor", [0.25 0.25 0.25]);
obj.SIParamsHelpArea.Layout.Row = 3; obj.SIParamsHelpArea.Layout.Column = 2;
obj.SIDocsLink = uihyperlink(sg, "Text", "SpikeInterface sorter docs", ...
    "URL", "https://spikeinterface.readthedocs.io/en/stable/modules/sorters.html");
obj.SIDocsLink.Layout.Row = 4; obj.SIDocsLink.Layout.Column = 1;
end


function ctrl = makeControl(parent, s, changed)
%makeControl  Create the control for one parameter spec entry (no layout set).
switch s.kind
    case 'bool'
        ctrl = uicheckbox(parent, "Text", "", "Value", logical(s.default), "ValueChangedFcn", changed);
    case 'int'
        ctrl = uieditfield(parent, "numeric", "Value", s.default, ...
            "RoundFractionalValues", "on", "ValueChangedFcn", changed);
    case 'float'
        ctrl = uieditfield(parent, "numeric", "Value", s.default, "ValueChangedFcn", changed);
    otherwise   % 'floatinf', 'nullable', 'vector' -> free text
        ctrl = uieditfield(parent, "text", "Value", char(string(s.default)), "ValueChangedFcn", changed);
        if strcmp(s.kind, 'nullable')
            ctrl.Placeholder = "blank = auto/none";
        elseif strcmp(s.kind, 'floatinf')
            ctrl.Placeholder = "Infinity = off";
        end
end
ctrl.Tooltip = s.tip;
end


function l = lab(parent, txt, row)
l = uilabel(parent, "Text", txt);
l.Layout.Row = row;
l.Layout.Column = 1;
end


function sep(parent, txt, row)
l = uilabel(parent, "Text", txt, "FontWeight", "bold");
l.Layout.Row = row;
l.Layout.Column = [1 5];
end


function binFilterChanged(obj)
%binFilterChanged  The cut-offs are editable only while the .bin is filtered.
on = obj.SortBinFilterCheckBox.Value;
obj.SortBinHighpassField.Enable = on;
obj.SortBinLowpassField.Enable = on;
obj.onConfigChanged();
end


function pythonChanged(obj)
%pythonChanged  Remember an existing python as the new-config default.
p = strtrim(string(obj.PythonExeField.Value));
if p ~= "" && isfile(p); AppPrefs.setpref(obj.PrefGroup, 'PythonExe', char(p)); end
obj.onConfigChanged();
end
