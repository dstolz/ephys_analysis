function refreshDatasetPickers(obj)
%refreshDatasetPickers  List the Project tab's selected datasets in every tab's Dataset box.
%   One entry per dataset ticked in the Project table's Select column
%   (including ticked rows the token filters hide), or every dataset when
%   none is ticked (selectedDatasetIndices), in project order. The active
%   dataset is always listed and shown, even when it is not ticked (a click
%   on an unticked table row or the "All datasets" menu can make it active).
%   Each box marks and notes every dataset for its own tab (✓ done, ○ still
%   to do, – nothing to do; whether it is prefetched or processed:
%   datasetPickerItems), from what the datasets hold and what their files
%   said when last read (datasetFacts: a dataset never read is read now).
%   Its previous and next buttons are on while there is a dataset above / below the active
%   one, its Next ○ while another dataset is marked ○ (datasetPicker).
%   Called whenever the ticks (refreshDatasetMenu), the active dataset
%   (selectDataset) or what the datasets' files say (refreshDatasetsTable,
%   refreshDatasetFacts) change. The Review tab's Datasets table, its
%   Dataset box, lists the same datasets with the active one's row selected
%   (refreshReviewDatasets).
obj.refreshReviewDatasets();
pickers = obj.DatasetPickers(isvalid(obj.DatasetPickers));
if isempty(pickers); return; end

n = 0;
if ~isempty(obj.Project); n = obj.Project.NumDatasets; end
if n == 0
    for dd = pickers
        dd.ItemsData = {};
        dd.Items = {'(scan first)'};
        dd.Enable = "off";
        stepButtons(dd, "off", "off", "off");
    end
    return
end

idx = reshape(obj.selectedDatasetIndices(), 1, []);
active = obj.SelectedDatasetIdx;
if active >= 1 && active <= n && ~ismember(active, idx)
    idx = sort([idx active]);
end
F = datasetFacts(obj, idx);
k = find(idx == active, 1);
onOff = @(tf) matlab.lang.OnOffSwitchState(tf);
for dd = pickers
    [items, states] = datasetPickerItems(obj, dd.UserData.Tab, idx, F);
    if ~isequal(dd.ItemsData, num2cell(idx)) || ~isequal(dd.Items, items)
        dd.ItemsData = {};
        dd.Items = items;
        dd.ItemsData = num2cell(idx);
    end
    dd.Enable = "on";
    if ~isempty(k)
        dd.Value = active;
    end
    stepButtons(dd, onOff(~isempty(k) && k > 1), onOff(~isempty(k) && k < numel(idx)), ...
        onOff(any(states == "todo" & idx ~= active)));
end
end


function stepButtons(dd, prev, next, todo)
%stepButtons  Switch a Dataset box's previous, next and Next ○ buttons on or off.
u = dd.UserData;
if ~isstruct(u) || ~isfield(u, 'Previous'); return; end
set(u.Previous, "Enable", prev);
set(u.Next, "Enable", next);
set(u.ToDo, "Enable", todo);
end
