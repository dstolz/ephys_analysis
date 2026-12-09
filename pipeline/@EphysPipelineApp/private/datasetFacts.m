function F = datasetFacts(obj, idx, opts)
%datasetFacts  What the files of datasets IDX say (datasetFileFacts), kept between calls.
%   F = datasetFacts(OBJ, IDX) is a struct array, one per dataset IDX
%   (indices into Project.Datasets), taken from OBJ.DatasetFileFacts (by
%   dataset key): a dataset not read yet is read now and kept. Read=true
%   reads every one of IDX again (refreshDatasetFacts, a newly active
%   dataset: selectDataset).
%
%   The Project table keeps them current: a rebuild reads every dataset's
%   (refreshDatasetsTable, after a scan, a run, a clean up, the
%   precompute, a sort run's start or end), so the Dataset boxes, which a
%   click on another dataset relabels, read no file for the others.
%
%   See also datasetFileFacts, refreshDatasetFacts, refreshDatasetPickers.
arguments
    obj (1,1) EphysPipelineApp
    idx (1,:) double
    opts.Read (1,1) logical = false
end
if ~isa(obj.DatasetFileFacts, 'containers.Map')
    obj.DatasetFileFacts = containers.Map('KeyType', 'char', 'ValueType', 'any');
end
M = obj.DatasetFileFacts;
C = cell(1, numel(idx));
for k = 1:numel(idx)
    key = factsKey(obj.Project, idx(k));
    if ~opts.Read && isKey(M, key)
        C{k} = M(key);
    else
        C{k} = datasetFileFacts(obj.Project.Datasets(idx(k)));
        M(key) = C{k};
    end
end
F = [C{:}];
end


function key = factsKey(P, i)
%factsKey  Dataset I's key in DatasetFileFacts: its dataset key, lower case
%   (keys are compared without case, as the Project table's Key column).
key = char(lower(string(P.datasetKey(i))));
end
