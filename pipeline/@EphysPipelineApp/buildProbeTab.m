function buildProbeTab(obj)
%buildProbeTab  Pick a probe .json, channel-count check, assign to datasets,
%   the active dataset's channel exclusions, and the config's default probe.
%   Left, top to bottom: the probe folder, the probe table with the
%   buttons that add a probe to it or edit the selected one, the
%   assignment, the active dataset's exclusions and the default probe, and
%   the probe rules with their buttons in a row under the rules table;
%   right: the selected probe's info and channel arrangement (a ProbePicker:
%   the shanks' bodies and sites, as the ICA window draws the probe).

g = uigridlayout(obj.TabProbe, [1 2]);
g.ColumnWidth = {'1x', 460};
g.Padding     = [10 10 10 10];

% =================== left: library + actions ===================
left = uigridlayout(g, [8 1]);
left.Layout.Column = 1;
left.RowHeight = {'fit', '1x', 30, 'fit', 30, 'fit', 'fit', 170};
left.Padding   = [0 0 0 0];

% Row 1: probe folder; Browse and Refresh are icons at its end, over the table's corner
fr = uigridlayout(left, [1 4]);
fr.Layout.Row = 1;
fr.ColumnWidth = {'fit', '1x', 32, 32};
fr.RowHeight = {26};
fr.ColumnSpacing = 6;
fr.Padding = [0 0 0 0];
uilabel(fr, "Text", "Probe folder:");
obj.ProbeFolderField = uieditfield(fr, "text", "Placeholder", "Folder of Kilosort4 probe .json files");
obj.BrowseProbeFolderButton = uibutton(fr, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse... for the folder of Kilosort4 probe .json files.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseProbeFolder());
obj.RefreshProbesButton = uibutton(fr, "Text", "", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Refresh: read the probe folder again and list its probe .json files in the table.", ...
    "ButtonPushedFcn", @(~,~) obj.refreshProbeList());

% Row 2: table of probes
obj.ProbeTable = uitable(left);
obj.ProbeTable.Layout.Row = 2;
obj.ProbeTable.ColumnName = {'Probe', 'Ch', 'Shanks', 'Depth (um)', 'Notes'};
obj.ProbeTable.ColumnEditable = [false false false false true];
obj.ProbeTable.ColumnWidth = {'fit', 45, 60, 85, '1x'};
obj.ProbeTable.CellSelectionCallback = @(~,evt) obj.onProbeRowSelected(evt);
obj.ProbeTable.CellEditCallback = @(~,evt) obj.onProbeNotesEdited(evt);
makeSortable(obj, obj.ProbeTable);

% Row 3, under the table: the three ways to add a probe to the folder (design / map /
% import), equally wide, then, after a gap, edit the one selected in the table.
% The short texts stand for "Design probe (probeinterface)..." and
% "Import probe .json into folder..."; the tooltips give the full wording.
br = uigridlayout(left, [1 6]);
br.Layout.Row = 3;
br.ColumnWidth = {150, 150, 150, 12, 'fit', '1x'};   % 4: the gap before Edit probe .json...
br.Padding = [0 0 0 0];
obj.DesignProbeButton = uibutton(br, "Text", "Design probe...", "Icon", buttonIcon("probeDesign"), ...
    "Tooltip", "Design probe (probeinterface)...: pick a manufactured probe from the probeinterface library or generate a geometry, wire it to channels, and save a Kilosort4 .json.", ...
    "ButtonPushedFcn", @(~,~) obj.onDesignProbe());
obj.DesignProbeButton.Layout.Column = 1;
obj.ChannelMapperButton = uibutton(br, "Text", "Map channels...", "Icon", buttonIcon("channelMap"), ...
    "Tooltip", "Channel mapper: probe sites -> package -> headstage channels -> recording rows, from the hardware bank (NeuroNexus packages, Intan headstages). Copy the map, or press Save to probe folder there: the probe .json lands in this folder and is selected here.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenChannelMapper());
obj.ChannelMapperButton.Layout.Column = 2;
obj.ImportProbeButton = uibutton(br, "Text", "Import probe...", "Icon", buttonIcon("import"), ...
    "Tooltip", "Import probe .json into folder...: copy a probe .json from somewhere else into the probe folder, with its .ks4.json parameter file and .chanmap.json sidecar when they are next to it. It asks before replacing a probe of the same name.", ...
    "ButtonPushedFcn", @(~,~) obj.onImportProbe());
obj.ImportProbeButton.Layout.Column = 3;
obj.EditProbeJSONButton = uibutton(br, "Text", "Edit probe .json...", "Icon", buttonIcon("edit"), ...
    "Tooltip", "Open the probe selected in the table in the MATLAB editor.", ...
    "ButtonPushedFcn", @(~,~) obj.onEditProbeJSON());
obj.EditProbeJSONButton.Layout.Column = 5;

% Row 4: assign; the one that changes every dataset stands apart
lbl = uilabel(left, "Text", "Assignment", "FontWeight", "bold");
lbl.Layout.Row = 4;
ar = uigridlayout(left, [1 4]);
ar.Layout.Row = 5;
ar.ColumnWidth = {'fit', 12, 'fit', '1x'};   % 2: a gap
ar.Padding = [0 0 0 0];
obj.AssignSelectedButton = uibutton(ar, "Text", "Assign to ticked datasets", "Icon", buttonIcon("assign"), ...
    "Tooltip", "Assign the probe to the datasets ticked in the Project table (the active dataset if none are ticked).", ...
    "ButtonPushedFcn", @(~,~) obj.onAssignProbe("selected"));
obj.AssignSelectedButton.Layout.Column = 1;
obj.AssignAllButton = uibutton(ar, "Text", "Assign to all datasets", "Icon", buttonIcon("applyAll"), ...
    "Tooltip", "Assign the probe to every dataset in the project, and give each the channels in the Exclude channels field in place of its own list. It asks first when that would replace a probe or change a list.", ...
    "ButtonPushedFcn", @(~,~) obj.onAssignProbe("all"));
obj.AssignAllButton.Layout.Column = 3;

% Rows 6-7: the active dataset and its channel exclusions, the config's default probe.
% The fields take the width the labels, the buttons and the check box leave.
fg = uigridlayout(left, [3 4]);
fg.Layout.Row = [6 7];
fg.RowHeight   = {26, 26, 26};
fg.ColumnWidth = {'fit', '1x', 'fit', 'fit'};
fg.Padding     = [0 0 0 0];
dsLbl = uilabel(fg, "Text", "Dataset:", ...
    "Tooltip", "The dataset whose exclusions are edited below and checked against the probe on the right.");
dsLbl.Layout.Row = 1; dsLbl.Layout.Column = 1;
[obj.ProbeDatasetDropDown, dsBox] = obj.datasetPicker(fg, "probe");
dsBox.Layout.Row = 1; dsBox.Layout.Column = [2 3];   % its step buttons over the buttons' column
exLbl = uilabel(fg, "Text", "Exclude channels:", ...
    "Tooltip", "Channels (1-based, e.g. 1,5,32-40) to leave out of sorting, the common reference, ICA and artifact detection. Signals and Spikes keep them unless set otherwise on those tabs. For dead or noisy channels use Bad (Artifacts tab, Bad channels): no step uses those. Saved to the dataset manifest.");
exLbl.Layout.Row = 2; exLbl.Layout.Column = 1;
obj.ExcludeChannelsField = uieditfield(fg, "text", ...
    "Placeholder", "e.g. 1,5,32-40 (blank = none)", ...
    "Tooltip", ["Left out of sorting, the common reference, ICA and artifact detection, but Signals and Spikes keep them unless set otherwise. " ...
        "For dead or noisy channels use Bad (Artifacts tab). Saved to the manifest of the dataset chosen above."], ...
    "ValueChangedFcn", @(~,~) obj.onApplyExclude("selected"));
obj.ExcludeChannelsField.Layout.Row = 2; obj.ExcludeChannelsField.Layout.Column = 2;
obj.ExcludeTickedButton = uibutton(fg, "Text", "Apply to ticked datasets", "Icon", buttonIcon("applyTicked"), ...
    "Tooltip", "Give every dataset ticked in the Project table the channels in the field, in place of its own list, and save them in its manifest.", ...
    "ButtonPushedFcn", @(~,~) obj.onApplyExclude("ticked"));
obj.ExcludeTickedButton.Layout.Row = 2; obj.ExcludeTickedButton.Layout.Column = 3;

dfLbl = uilabel(fg, "Text", "Default probe (config):", ...
    "Tooltip", "Used for every dataset that has no probe of its own (the probe check, Sorting).");
dfLbl.Layout.Row = 3; dfLbl.Layout.Column = 1;
obj.ProbeDefaultField = uieditfield(fg, "text", "Placeholder", "blank = none", ...
    "ValueChangedFcn", @(~,~) obj.onConfigChanged());
obj.ProbeDefaultField.Layout.Row = 3; obj.ProbeDefaultField.Layout.Column = 2;
obj.ProbeUseSelectedButton = uibutton(fg, "Text", "Use selected probe", "Icon", buttonIcon("probe"), ...
    "Tooltip", "Make the probe selected in the table the default probe.", ...
    "ButtonPushedFcn", @(~,~) obj.onUseSelectedProbeAsDefault());
obj.ProbeUseSelectedButton.Layout.Row = 3; obj.ProbeUseSelectedButton.Layout.Column = 3;
obj.ProbeWriteDefaultCheckBox = uicheckbox(fg, "Text", "Save to manifests", "Value", false, ...
    "Tooltip", "The run's probe check also assigns the default probe to each dataset without one and saves it in its manifest.", ...
    "ValueChangedFcn", @(~,~) obj.onConfigChanged());
obj.ProbeWriteDefaultCheckBox.Layout.Row = 3; obj.ProbeWriteDefaultCheckBox.Layout.Column = 4;

% Row 8: probe rules - a probe for every dataset of a subject (or of the whole project).
% The rules table across the panel and, in one row under it, the buttons that
% change the list (add / remove) at the left and the ones that use it (apply
% now, apply automatically) at the right.
rp = uipanel(left, "Title", "Probe rules (by subject)");
rp.Layout.Row = 8;
rg = uigridlayout(rp, [2 5]);
rg.RowHeight = {'1x', 30};
rg.ColumnWidth = {'fit', 'fit', '1x', 'fit', 'fit'};   % 3: the gap between the two groups
rg.Padding = [6 6 6 6];
rg.RowSpacing = 6;
obj.ProbeRulesTable = uitable(rg);
obj.ProbeRulesTable.Layout.Row = 1; obj.ProbeRulesTable.Layout.Column = [1 5];
obj.ProbeRulesTable.ColumnName = {'Subject', 'Probe file'};
obj.ProbeRulesTable.ColumnEditable = [true true];
obj.ProbeRulesTable.ColumnWidth = {110, '1x'};
obj.ProbeRulesTable.Data = cell(0, 2);
obj.ProbeRulesTable.Tooltip = "First matching rule wins. Subject: the SubjectID in the dataset name (* and ?; * = every dataset in the project).";
obj.ProbeRulesTable.CellEditCallback = @(~,~) obj.onConfigChanged();
obj.ProbeRulesTable.CellSelectionCallback = @(src, evt) set(src, "UserData", unique(evt.Indices(:, 1)).');
obj.AddProbeRuleButton = uibutton(rg, "Text", "Add rule (selected probe)", "Icon", buttonIcon("add"), ...
    "Tooltip", "New rule for the active dataset's subject (* when there is none) with the probe selected in the table.", ...
    "ButtonPushedFcn", @(~,~) obj.onAddProbeRule());
obj.AddProbeRuleButton.Layout.Row = 2; obj.AddProbeRuleButton.Layout.Column = 1;
obj.RemoveProbeRuleButton = uibutton(rg, "Text", "Remove rule", "Icon", buttonIcon("remove"), ...
    "Tooltip", "Remove the rules selected in the rules table. Datasets that already got a probe from a rule keep it.", ...
    "ButtonPushedFcn", @(~,~) obj.onRemoveProbeRule());
obj.RemoveProbeRuleButton.Layout.Row = 2; obj.RemoveProbeRuleButton.Layout.Column = 2;
obj.ApplyProbeRulesButton = uibutton(rg, "Text", "Apply rules now", "Icon", buttonIcon("apply"), ...
    "Tooltip", "Assign, and save in the manifest, the probe of the matching rule to every dataset that has no probe of its own.", ...
    "ButtonPushedFcn", @(~,~) obj.onApplyProbeRules());
obj.ApplyProbeRulesButton.Layout.Row = 2; obj.ApplyProbeRulesButton.Layout.Column = 4;
obj.ProbeAutoAssignCheckBox = uicheckbox(rg, "Text", "Assign automatically", "Value", false, ...
    "Tooltip", "Apply the rules to datasets without a probe when the project is scanned and in the run's probe check.", ...
    "ValueChangedFcn", @(~,~) obj.onConfigChanged());
obj.ProbeAutoAssignCheckBox.Layout.Row = 2; obj.ProbeAutoAssignCheckBox.Layout.Column = 5;

% =================== right: probe info + preview ===================
infoPanel = uipanel(g, "Title", "Probe info");
infoPanel.Layout.Column = 2;
ig = uigridlayout(infoPanel, [4 1]);
ig.RowHeight = {'fit', 'fit', '1x', 'fit'};
obj.ProbeInfoLabel = uilabel(ig, "Text", "Select a probe.", "VerticalAlignment", "top", "WordWrap", "on");
obj.ProbeCheckLabel = uilabel(ig, "Text", "", "VerticalAlignment", "top", "WordWrap", "on", "FontWeight", "bold");
% the selected probe drawn as the ICA and Local reference windows draw it (ProbePicker): shank bodies, sites, labels
obj.ProbePreview = ProbePicker(ig);
obj.ProbePreview.Enable = "off";   % shown only: a click picks nothing
obj.ProbePreviewAxes = obj.ProbePreview.Axes;
obj.ProbePreviewAxes.Layout.Row = 3;
lg = uigridlayout(ig, [1 3]);
lg.Layout.Row = 4;
lg.ColumnWidth = {'fit', 'fit', '1x'};
lg.Padding = [0 0 0 0];
obj.ShowChanNumbersCheckBox = uicheckbox(lg, "Text", "Show channel numbers", "Value", true, ...
    "Tooltip", "Label each probe site with its 1-based recording channel number.", ...
    "ValueChangedFcn", @(~,~) obj.onProbeSelected());
obj.ShowKCoordsCheckBox = uicheckbox(lg, "Text", "Show kcoords", "Value", false, ...
    "Tooltip", "Label each probe site with its kcoords group (k0, k1, ...), the probe file's kcoords entry. Shown with the channel number as 12 (k1) when both are ticked.", ...
    "ValueChangedFcn", @(~,~) obj.onProbeSelected());
end
