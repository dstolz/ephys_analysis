function moved = keepActiveTicked(obj)
%keepActiveTicked  On a tab with a Dataset box, make a ticked dataset active in place of an unticked one.
%   MOVED = keepActiveTicked(OBJ). The Dataset boxes and the Review tab's
%   Datasets table list only the ticked datasets (every dataset when none
%   is ticked: selectedDatasetIndices), never an unticked active one (made
%   active by a click on its Project-table row, say). So while a tab with
%   one of them is shown (Trials, Probe, Artifacts, Sorting, Spikes,
%   Visualize, Review), the active dataset is one they list: when it is
%   not, the next listed dataset after it in project order, wrapping
%   around (datasetsAfter), becomes active (selectDataset). MOVED is true
%   when it did. Called when the tab changes (onTabChanged) and when the
%   ticks change (refreshDatasetMenu).
%
%   See also refreshDatasetPickers, refreshReviewDatasets, datasetsAfter, datasetBoxTabShown.
moved = false;
if isempty(obj.Project) || obj.Project.NumDatasets == 0 || isempty(obj.Tabs) || ~isvalid(obj.Tabs)
    return
end
if ~datasetBoxTabShown(obj); return; end
list = reshape(obj.selectedDatasetIndices(), 1, []);
cur = obj.SelectedDatasetIdx;
if isempty(list) || ismember(cur, list); return; end
next = datasetsAfter(list, cur);
obj.selectDataset(next(1));
moved = true;
end
