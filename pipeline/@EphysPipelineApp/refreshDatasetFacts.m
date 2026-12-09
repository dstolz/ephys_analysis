function refreshDatasetFacts(obj, idx)
%refreshDatasetFacts  Read again what datasets' files say, then relabel every Dataset box.
%   obj.refreshDatasetFacts(IDX) reads the files of datasets IDX (indices
%   into Project.Datasets; datasetFileFacts) again and lists every tab's
%   Dataset box with what they now say (refreshDatasetPickers). For an app
%   action that writes a dataset's file without refreshing the Project
%   table (which reads them all): Load and Prefetch ticked on the Trials
%   tab (the digital lines kept), an ICA fit, Visualize's Read events; and
%   for the active dataset each time a Dataset box opens its list, so the
%   files another program wrote since (a phy save, a precompute) show.
%   obj.refreshDatasetFacts() reads nothing and only relabels the boxes:
%   what a dataset holds in memory changed (its ICA choice).
%
%   See also datasetFacts, refreshDatasetPickers, datasetPicker.
arguments
    obj (1,1) EphysPipelineApp
    idx (1,:) double = zeros(1, 0)
end
if ~isempty(obj.Project) && ~isempty(idx)
    idx = idx(idx >= 1 & idx <= obj.Project.NumDatasets);
    if ~isempty(idx)
        datasetFacts(obj, idx, Read=true);
    end
end
obj.refreshDatasetPickers();
end
