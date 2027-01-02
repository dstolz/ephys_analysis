function selectDataset(obj, idx, opts)
%selectDataset  Make dataset IDX (into Project.Datasets) the active dataset.
%   The active dataset is what every single-dataset control works on: the
%   Trials tab, Exclude channels, the manual artifact periods, the Artifacts
%   and Spikes previews, the sorted-output association and phy, Optimize
%   for probe, Visualize, Review and the behavior association. It is chosen
%   in the Dataset menu (a ticked dataset or one under All datasets), in
%   any tab's Dataset box, by clicking a row of the Project table or of the
%   Review tab's Datasets table, and all of them show it: its menu items
%   are checked, every Dataset box shows it, its Project-table row is
%   highlighted and its Datasets-table row selected. A new active dataset's
%   files are read again first (datasetFacts), so its note in the Dataset
%   boxes (prefetched, processed) is current.
%
%   The Project tab's Source settings panel shows its recording system's
%   settings (syncSourcePanel), and its Notes panel the dataset's note
%   (syncNotesPanel).
%
%   When the active dataset changes, results shown for the previous one are
%   cleared (a loaded trial pairing, the Artifacts and Spikes previews), the
%   Review tab shows the new one's sort, to load with Load dataset (now if
%   it is open, else when it is next opened; syncReviewDataset), and the
%   Visualize tab loads it (a plot of the previous one is flagged until
%   then). IDX 0 = none (no datasets scanned).
%
%   Options: FromTable (the choice is a click on the table, whose row need
%   not be scrolled to) and Reset (the datasets were rebuilt by a scan:
%   reset those views even when IDX is unchanged).
arguments
    obj (1,1) EphysPipelineApp
    idx (1,1) double
    opts.FromTable (1,1) logical = false
    opts.Reset (1,1) logical = false
end
if isempty(obj.Project) || ~(idx >= 1 && idx <= obj.Project.NumDatasets)
    idx = 0;
end
changed = opts.Reset || idx ~= obj.SelectedDatasetIdx;
obj.SelectedDatasetIdx = idx;

% --- every control that shows the choice -------------------------------------
items = obj.DatasetMenuItems;
for k = 1:numel(items)
    if isvalid(items(k)); items(k).Checked = (k == idx); end
end
for item = obj.DatasetTickedItems(isvalid(obj.DatasetTickedItems))
    item.Checked = isequal(item.UserData, idx);
end
if changed && idx > 0
    datasetFacts(obj, idx, Read=true);   % its files read again: its note in every Dataset box is current
end
obj.refreshDatasetPickers();
obj.highlightDatasetRow(Scroll=~opts.FromTable);

% --- views of the active dataset ---------------------------------------------
if changed
    clearResults(obj);
    obj.ReviewDatasetIdx = -1;   % reload when the Review tab shows
end
obj.syncExcludeField();
obj.onProbeSelected();
obj.syncArtProbeControls();
obj.syncToolsPanel();
obj.syncNotesPanel();
obj.syncSourcePanel();
obj.refreshSortingLabel();
obj.refreshManualArtifactsTable();
obj.refreshReferencePanel();
if changed && idx > 0 && obj.Tabs.SelectedTab == obj.TabArtifacts && ~obj.ArtView.previewed
    obj.showCachedArtifacts();   % a detection kept with these settings (a run's, the precompute's)
end
obj.syncVizDataset();
shown = obj.currentVizDataset();
if idx > 0 && obj.Tabs.SelectedTab == obj.TabVisualize && (isempty(shown) || shown ~= obj.currentDataset() || isempty(obj.VizData))
    obj.onPlotVisualization();
end
if obj.Tabs.SelectedTab == obj.TabReview && obj.ReviewDatasetIdx ~= idx
    obj.syncReviewDataset(Load=false);   % its sort is read when Load dataset is pressed
end
end


function clearResults(obj)
%clearResults  Forget the results shown for the previously active dataset.
obj.clearTrialsView();
if ~isempty(obj.ICADialog) && isvalid(obj.ICADialog)
    delete(obj.ICADialog);   % the ICA components window belongs to the dataset it was opened on
end
d = obj.currentDataset();
if isempty(d)
    obj.ArtSummaryLabel.Text = "Scan a project, then press Detect / Preview.";
else
    obj.ArtSummaryLabel.Text = "Press Detect / Preview to analyze " + d.Name + ".";
end
obj.ArtStatusLabel.Text = "";
obj.ArtView.summary = [];
obj.SpectrumChannel = NaN;       % a lane picked belonged to that dataset
obj.ArtView.layout = [];         % read again (syncArtProbeControls)
obj.refreshArtChannelTable();
obj.ArtView.intervals = zeros(0, 2);
obj.ArtView.previewed = false;
obj.ArtView.chunk = [];
obj.ArtView.win = [];
obj.ArtView.free = [];
obj.ArtView.wide = [];
obj.ArtView.panned = false;
obj.ArtView.hold = false;
obj.ArtView.lane = 0;            % the largest channels again, not the lanes scrolled to
obj.ArtView.events.key = "";     % its digital lines looked for again (the lines picked are kept)
obj.drawArtifactView();          % stops manual marking: no window is drawn
obj.SpkPreviewTable.Data = cell(0, 5);
obj.SpkPreviewLabel.Text = "";
end
