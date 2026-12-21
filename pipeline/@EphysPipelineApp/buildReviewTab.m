function buildReviewTab(obj)
%buildReviewTab  Summary stats + plots for a sorted-output folder.
%   Any sort in phy's files reads: Kilosort4's, a SpikeInterface sorter's
%   (runSpikeInterface writes them in Kilosort4's layout), a phy-curated
%   copy. Across the top, the Datasets table picks the dataset: one row per
%   dataset the other tabs' Dataset boxes list, with its sort's sorter,
%   clusters, good and mua units, when phy last saved there and how many
%   sorts it has, and a Sort cell to pick which of its sorts to review,
%   sortable by any column (refreshReviewDatasets); a click on
%   a row makes that dataset active everywhere (onReviewDatasetSelected), as
%   any other tab's Dataset box does. Beside it, the loaded sort's aggregate
%   stats. Nothing is read on a click: Load dataset reads the active
%   dataset's sort, the one its Sort cell picks (else the one in use;
%   syncReviewDataset); Browse (the folder icon after the folder field)
%   / Load take any other sorted-output folder. Below,
%   on the left, the good-unit criteria, a Shanks row (a toggle per shank of
%   the sort, in its color, as the Artifacts plot's; syncReviewShanks) and a
%   per-unit table of the units on the shanks shown. On the right,
%   the selected unit's inter-spike interval histogram and autocorrelogram
%   sit above spike amplitudes over time, and
%   beside them, largest, the selected unit's spikes on the shank it was
%   detected on, with units per shank and per-unit firing rates below it.
%   A row above the three timing plots overlays the unit's mean waveform
%   and / or a subsample of its spikes on each, at a compass point, scaled.
%   Selecting a table row focuses the timing and amplitude plots on that
%   single unit and draws its spikes; "Show all units" clears the focus.
%   All parsing happens once in loadReviewResults; selection re-renders from
%   the cached ReviewData and reads only the selected unit's spikes. See
%   loadReviewResults / renderReviewPlots / renderReviewUnitShank.

% Four columns: the left column, then three equal ones. The datasets take the
% left column and the next, the summary the third, and the unit on its shank
% (with its two small plots) the fourth, top to bottom; the timing plots sit
% under the datasets and summary, in the second and third.
g = uigridlayout(obj.TabReview, [2 4]);
g.ColumnWidth = {470, '1x', '1x', '1x'};
g.RowHeight   = {180, '1x'};
g.Padding     = [10 10 10 10];
g.RowSpacing  = 10;
g.ColumnSpacing = 14;

% =================== top: the datasets | the loaded sort's summary ===================
% One row per dataset (refreshReviewDatasets); ReviewDatasetRows maps the
% rows of Data to the datasets, so a header click's order (kept, tableSort
% "ReviewDatasets"; right-click clears it) never changes which dataset a
% click picks. The Sort column is editable: a dropdown of the sorts the
% datasets have, the one Load dataset reads (onReviewSortEdited).
dp = uipanel(g, "Title", "Datasets (click one, then Load dataset)");
dp.Layout.Row = 1; dp.Layout.Column = [1 2];
dg = uigridlayout(dp, [1 1]);
dg.Padding = [0 0 0 0];
obj.ReviewDatasetTable = uitable(dg, ...
    "ColumnName", {'Dataset', 'Sort', 'Sorter', 'Units', 'Good', 'MUA', 'phy saved', 'Sorts', 'Database'}, ...
    "ColumnWidth", {'1x', 110, 100, 48, 48, 48, 118, 46, 130}, ...
    "ColumnEditable", [false true false false false false false false false], ...
    "ColumnFormat", repmat({[]}, 1, 9), ...
    "RowName", {}, ...
    "SelectionType", "row", "Multiselect", "off", ...
    "Tooltip", "The datasets the other tabs' Dataset boxes list (the Project tab's ticked ones; every one when none is ticked). " + ...
        "Click a row to select its dataset, then press Load dataset to read its sort. " + ...
        "Sort: which of the dataset's sorts Load dataset reads (a folder under its output folder; (in use) is the one Export and the analysis read). Changing it changes nothing the other steps read. " + ...
        "Sorter: of the sort in use (missing: a pinned folder that is not there; -: none). " + ...
        "Units, Good, MUA: its clusters and their labels (phy's, else the sorter's). " + ...
        "phy saved: when phy last saved there (opened: phy opened it but saved nothing). " + ...
        "Sorts: how many the Sort cell offers, once this tab has shown the dataset. " + ...
        "Database: where the dataset's records stand for the lab database (sent, to send, need you; empty while it is off). " + ...
        "Read once while this tab is open, and again when it shows the dataset. Click a header to sort; " + ...
        "right-click the table to clear the sort.", ...
    "SelectionChangedFcn", @(~, evt) obj.onReviewDatasetSelected(evt), ...
    "CellEditCallback", @(~, evt) obj.onReviewSortEdited(evt));
makeSortable(obj, obj.ReviewDatasetTable, "ReviewDatasets");

summaryPanel = uipanel(g, "Title", "Summary");
summaryPanel.Layout.Row = 1; summaryPanel.Layout.Column = 3;
sg = uigridlayout(summaryPanel, [1 1]);
sg.RowHeight = {'fit'};
sg.Padding = [8 6 8 6];
sg.Scrollable = "on";
obj.ReviewSummaryLabel = uilabel(sg, ...
    "Text", "Click a dataset and press Load dataset, or pick a sorted-output folder and press Load.", ...
    "VerticalAlignment", "top", "WordWrap", "on", ...
    "FontName", "monospaced", "FontColor", [0.2 0.2 0.2]);

% =================== left column: source + criteria + units ===================
left = uigridlayout(g, [8 1]);
left.Layout.Row = 2; left.Layout.Column = 1;
left.RowHeight = {30, 30, 30, 30, 'fit', 30, '1x', 30};
left.Padding   = [0 0 0 0];
left.RowSpacing = 6;

% Load dataset reads the active dataset's sort (a click on its row only
% names it), Refresh, and Use this sort to make the sort shown (the Datasets
% table's Sort cell picks it) the dataset's own, then the folder itself,
% which Browse (the folder icon after the field) / Load take from anywhere.
dr = uigridlayout(left, [1 3]);
dr.ColumnWidth = {'1x', '1x', '1x'};
dr.Padding = [0 0 0 0];
obj.ReviewLoadButton = uibutton(dr, "Text", "Load dataset", "Icon", buttonIcon("import"), "Enable", "off", ...
    "Tooltip", "Read the selected dataset's sort (the one its Sort cell picks, else the one in use) and show its summary, units table and plots. " + ...
        "Clicking a row of the Datasets table, or picking a sort in its Sort cell, only selects it. Off while the dataset has no sort.", ...
    "ButtonPushedFcn", @(~,~) obj.syncReviewDataset());
obj.ReviewRefreshButton = uibutton(dr, "Text", "Refresh", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Read the active dataset's row in the Datasets table, its list of sorts and the sort shown (summary, units table, plots) again, keeping the selected unit. For after phy saved or a sorting run finished.", ...
    "ButtonPushedFcn", @(~,~) obj.onReviewRefresh());
obj.ReviewUseSortButton = uibutton(dr, "Text", "Use this sort", "Icon", buttonIcon("apply"), "Enable", "off", ...
    "Tooltip", "Make the sort shown the active dataset's sorted output, which Export, the analysis and phy from the Sorting tab read (as the Sorting tab's Use folder... does; the run folder of the config's sorter is Use auto). Off while it already is.", ...
    "ButtonPushedFcn", @(~,~) obj.onReviewUseSort());

fr = uigridlayout(left, [1 3]);
fr.ColumnWidth = {'1x', 32, 'fit'};   % 2: Browse, an icon
fr.Padding = [0 0 0 0];
obj.ReviewFolderField = uieditfield(fr, "text", ...
    "Placeholder", "...\<dataset>\kilosort4, si_<sorter>, ...");
obj.BrowseReviewButton = uibutton(fr, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse... for a sorted-output folder (one holding params.py) and load it.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseReviewFolder());
obj.LoadReviewButton = uibutton(fr, "Text", "Load", "Icon", buttonIcon("import"), ...
    "Tooltip", "Load the sorted-output folder beside it (any folder holding params.py and spike_clusters.npy).", ...
    "ButtonPushedFcn", @(~,~) obj.loadReviewResults());

% What opens that folder: the file explorer, and phy (stylePhyButton turns
% the button green and "Open in phy (curated)" for a curated sort; its icon
% turns white with it, styleButton).
br = uigridlayout(left, [1 2]);
br.ColumnWidth = {'1x', '1x'};
br.Padding = [0 0 0 0];
obj.OpenReviewFolderButton = uibutton(br, "Text", "Open folder in explorer", "Icon", buttonIcon("openFolder"), ...
    "Tooltip", "Open the sorted-output folder above in the file explorer.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenReviewFolder());
obj.ReviewPhyButton = uibutton(br, "Text", "Open in phy", "Icon", buttonIcon("phy"), ...
    "ButtonPushedFcn", @(~,~) obj.onReviewOpenPhy(), ...
    "Tooltip", "Run 'phy template-gui params.py' in the sorted-output folder above");

% The command both tabs' Open in phy buttons run (launchPhy): an app
% preference (PhyCmd), not part of the config.
pr = uigridlayout(left, [1 2]);
pr.ColumnWidth = {'fit', '1x'};
pr.Padding = [0 0 0 0];
phyTip = "Command used to launch phy (a preference, not part of the config). Blank uses phy.exe from the 'phy' conda env (found next to the Python exe's conda install), else 'conda run -n phy phy'.";
uilabel(pr, "Text", "Phy command:", "Tooltip", phyTip);
obj.PhyCmdField = uieditfield(pr, "text", "Placeholder", "blank = default", ...
    "Tooltip", phyTip, "ValueChangedFcn", @(~,~) obj.savePreferences());

% Good-unit criteria (the config's Sorting.Quality, unitQualityPass): the QC
% column and the QC report judge the units by them.
cp = uipanel(left, "Title", "Good-unit criteria (Sorting.Quality; blank = not applied)");
cp.Layout.Row = 5;
cg = uigridlayout(cp, [2 6]);
cg.RowHeight = {24, 24};
cg.ColumnWidth = {'fit', '1x', 'fit', '1x', 'fit', '1x'};
cg.Padding = [6 4 6 4];
cg.RowSpacing = 4;
crit = ["isiViolationsRatioMax" "ISI ratio <" "isiViolationsRatio (SpikeInterface): the rate of a hypothetical contaminating unit, relative to the unit's"; ...
        "presenceRatioMin"      "Presence >" "presenceRatio: the fraction of the recording's whole 60 s bins with a spike"; ...
        "amplitudeCutoffMax"    "Cutoff <"   "amplitudeCutoff: the estimated fraction of spikes missed below the detection threshold"; ...
        "snrMin"                "SNR >"      "snr: the template's peak over the noise of the 300 Hz high-passed recording on the peak channel"; ...
        "driftPtpMax"           "Drift <"    "driftPtp (um): the range of the unit's median depth over 60 s intervals (needs spike_positions.npy)"; ...
        "firingRateMin"         "Rate >"     "firingRate (Hz) over the sorted span"];
obj.ReviewCriteriaFields = struct();
for k = 1:size(crit, 1)
    l = uilabel(cg, "Text", crit(k, 2), "Tooltip", crit(k, 3));
    l.Layout.Row = 1 + (k > 3); l.Layout.Column = 2 * mod(k - 1, 3) + 1;
    fld = uieditfield(cg, "text", "Placeholder", "off", "Tooltip", crit(k, 3), ...
        "ValueChangedFcn", @(~,~) obj.onReviewCriteriaChanged());
    fld.Layout.Row = 1 + (k > 3); fld.Layout.Column = 2 * mod(k - 1, 3) + 2;
    obj.ReviewCriteriaFields.(crit(k, 1)) = fld;
end

% Shanks: a toggle per shank of the sort, in its color, as the Artifacts
% plot's (syncReviewShanks builds them and All; renderReviewPlots colors
% them): the units table and the plots show the units on the shanks on.
sr = uigridlayout(left, [1 3]);
sr.Layout.Row = 6;
sr.ColumnWidth = {'fit', 60, '1x'};   % 2: the shanks' (shankButtonRow)
sr.Padding = [0 0 0 0];
sr.ColumnSpacing = 6;
uilabel(sr, "Text", "Shanks:", "Tooltip", ...
    "Show the units on these shanks in the table and the plots; the summary counts every unit.");
obj.ReviewShankGrid = uigridlayout(sr, [1 1], "Padding", [0 0 0 0], "ColumnSpacing", 3);
uilabel(sr, "Text", "");
syncReviewShanks(obj);   % no sort yet

% Ch = peak channel name; X / Y = template center on the probe (um); QC =
% meets the criteria above, then the metrics they judge (EphysDataset.unitQuality:
% ISI violations ratio, presence ratio, amplitude cutoff, SNR); Notes is
% editable and saved to cluster_notes.tsv next to the sort (onReviewNoteEdited).
% A header click's sort is kept for every sort loaded (showReviewUnits);
% right-click clears it.
obj.ReviewUnitsTable = uitable(left, ...
    "ColumnName", {'Unit', 'Group', 'Shank', 'Ch', 'X(um)', 'Y(um)', '#Spk', 'FR(Hz)', 'Amp', 'Cont%', ...
        'QC', 'ISIv', 'Pres', 'Cutoff', 'SNR', 'Notes'}, ...
    "ColumnWidth", {44, 50, 46, 54, 52, 52, 52, 56, 48, 50, 34, 44, 40, 48, 40, 200}, ...
    "ColumnEditable", [false(1, 15) true], ...
    "RowName", {}, ...
    "ColumnSortable", true, ...
    "SelectionType", "row", ...
    "CellSelectionCallback", @(~, evt) obj.onReviewUnitSelected(evt), ...
    "CellEditCallback", @(~, evt) obj.onReviewNoteEdited(evt), ...
    "DisplayDataChangedFcn", @(~, evt) obj.onTableSorted("Review", evt), ...
    "ContextMenu", uicontextmenu(obj.Fig, "ContextMenuOpeningFcn", @(m, ~) obj.onTableSortMenu(m, "Review")));
obj.ReviewUnitsTable.Layout.Row = 7;

% Under the table, what acts on its units: back to every unit, the selected
% ones in a figure of their own, the sort's QC report.
ub = uigridlayout(left, [1 3]);
ub.Layout.Row = 8;
ub.ColumnWidth = {'1x', '1.2x', '1x'};
ub.Padding = [0 0 0 0];
ub.ColumnSpacing = 6;   % room for the icons
obj.ReviewAllUnitsButton = uibutton(ub, "Text", "Show all units", "Icon", buttonIcon("allUnits"), ...
    "Tooltip", "Clear the unit selection: the timing and amplitude plots show every unit again.", ...
    "ButtonPushedFcn", @(~,~) obj.onReviewAllUnits());
obj.ReviewFigureButton = uibutton(ub, "Text", "Plot in new figure", "Icon", buttonIcon("openWindow"), ...
    "Tooltip", "Draw the selected units on their shanks in a new figure, side by side, as the plot at the right draws them: " + ...
        "every channel on the shank, with its Spikes, count, Mean and band. Ctrl+click or Shift+click rows to pick more than one.", ...
    "ButtonPushedFcn", @(~,~) obj.onReviewUnitsFigure());
obj.ReviewQCButton = uibutton(ub, "Text", "QC report", "Icon", buttonIcon("report"), ...
    "Tooltip", "Write the loaded sort's unit-quality page (quality_report.html in the results folder) and open it", ...
    "ButtonPushedFcn", @(~,~) obj.onReviewQCReport());

% =================== right: ISI + ACG over amplitudes | the unit on its shank ===================
right = uigridlayout(g, [3 2]);
right.Layout.Row = 2; right.Layout.Column = [2 3];
right.ColumnWidth = {'1x', '1x'};
right.RowHeight = {30, '1x', '1x'};
right.Padding = [0 0 0 0];
right.RowSpacing = 14;
right.ColumnSpacing = 14;

% The waveform inset on the three timing plots: the unit's mean and / or a
% subsample of its spikes on the peak channel, at a compass point of each plot
% and scaled (renderReviewPlots).
wr = uigridlayout(right, [1 6]);
wr.Layout.Row = 1; wr.Layout.Column = [1 2];
wr.ColumnWidth = {'fit', 130, 'fit', 110, 'fit', 70};
wr.Padding = [0 0 0 0];
wr.ColumnSpacing = 6;
redrawPlots = @(~,~) obj.renderReviewPlots();
uilabel(wr, "Text", "Waveform on plots:");
obj.ReviewWaveModeDropDown = uidropdown(wr, ...
    "Items", {'Off', 'Mean', 'Subsample', 'Mean + subsample'}, ...
    "ItemsData", {'off', 'mean', 'sample', 'both'}, "Value", 'off', ...
    "Tooltip", "Overlay the selected unit's waveform on its peak channel on the interval, autocorrelogram and amplitude plots: the mean, a subsample of its spikes (the number read for the shank plot), or both", ...
    "ValueChangedFcn", redrawPlots);
uilabel(wr, "Text", "at");
obj.ReviewWaveLocDropDown = uidropdown(wr, ...
    "Items", {'North', 'North-east', 'East', 'South-east', 'South', 'South-west', 'West', 'North-west', 'Center'}, ...
    "ItemsData", {'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW', 'C'}, "Value", 'NE', ...
    "Tooltip", "Where on each plot the waveform sits: north is the top edge, east the right", ...
    "ValueChangedFcn", redrawPlots);
uilabel(wr, "Text", "scale");
obj.ReviewWaveScaleSpinner = uispinner(wr, "Limits", [0.25 3], "Step", 0.25, "Value", 1, ...
    "ValueDisplayFormat", "%.2gx", ...
    "Tooltip", "Size of the waveform box, a factor of its default (a third of each plot's width and height)", ...
    "ValueChangedFcn", redrawPlots);

obj.ReviewISIAxes = uiaxes(right);
obj.ReviewISIAxes.Layout.Row = 2; obj.ReviewISIAxes.Layout.Column = 1;
title(obj.ReviewISIAxes, "Inter-spike intervals");

obj.ReviewACGAxes = uiaxes(right);
obj.ReviewACGAxes.Layout.Row = 2; obj.ReviewACGAxes.Layout.Column = 2;
title(obj.ReviewACGAxes, "Autocorrelogram");

obj.ReviewAmpAxes = uiaxes(right);
obj.ReviewAmpAxes.Layout.Row = 3; obj.ReviewAmpAxes.Layout.Column = [1 2];
title(obj.ReviewAmpAxes, "Amplitudes over time");

% The selected unit's spikes at the sites of the shank it was detected on,
% most of the height, with what to draw above it (renderReviewUnitShank);
% units per shank and firing rates, smaller, below it.
sp = uigridlayout(g, [4 1]);
sp.Layout.Row = [1 2]; sp.Layout.Column = 4;
sp.RowHeight = {30, '2.5x', '1x', '1x'};
sp.Padding = [0 0 0 0];
sp.RowSpacing = 4;
sc = uigridlayout(sp, [1 4]);
sc.ColumnWidth = {'fit', 70, 'fit', 70};
sc.Padding = [0 0 0 0];
sc.ColumnSpacing = 6;
redraw = @(~,~) obj.renderReviewUnitShank();
obj.ReviewShankSpikesCheckBox = uicheckbox(sc, "Text", "Spikes", "Value", true, ...
    "Tooltip", "Draw the unit's spikes, cut from the sorted .bin", ...
    "ValueChangedFcn", redraw);
obj.ReviewShankCountSpinner = uispinner(sc, "Limits", [10 2000], "Step", 50, "Value", 100, ...
    "RoundFractionalValues", "on", ...
    "Tooltip", "How many of the unit's spikes to read (picked at random, the same ones each time); the mean is over these", ...
    "ValueChangedFcn", redraw);
obj.ReviewShankMeanCheckBox = uicheckbox(sc, "Text", "Mean " + char(177), "Value", true, ...
    "Tooltip", "Draw the spikes' mean with an error band", ...
    "ValueChangedFcn", redraw);
obj.ReviewShankBandDropDown = uidropdown(sc, "Items", {'SD', 'SEM', 'none'}, "Value", 'SD', ...
    "Tooltip", "Error band around the mean: standard deviation, standard error of the mean, or none", ...
    "ValueChangedFcn", redraw);
obj.ReviewUnitShankAxes = uiaxes(sp);
obj.ReviewUnitShankAxes.Layout.Row = 2;
title(obj.ReviewUnitShankAxes, "Unit on its shank");

obj.ReviewShankAxes = uiaxes(sp);
obj.ReviewShankAxes.Layout.Row = 3;
title(obj.ReviewShankAxes, "Units per shank");

obj.ReviewRateAxes = uiaxes(sp);
obj.ReviewRateAxes.Layout.Row = 4;
title(obj.ReviewRateAxes, "Firing rate per unit");
end
