function onDatasetStep(obj, dd, how)
%onDatasetStep  A Dataset box's previous, next or Next ○ button: make another dataset of the box active.
%   obj.onDatasetStep(DD, HOW), DD a tab's Dataset box (datasetPicker):
%     "previous"  the dataset above the active one in DD's list
%     "next"      the one below it (neither wraps around)
%     "todo"      the next one after the active one, wrapping around
%                 (datasetsAfter), that DD marks ○: still to do on its tab
%                 (datasetPickerItems; Next ○). The status bar names it and
%                 counts the others still to do, or says that none is.
%   The dataset becomes active everywhere (selectDataset), as a choice in
%   the box makes it.
arguments
    obj (1,1) EphysPipelineApp
    dd (1,1) matlab.ui.control.DropDown
    how (1,1) string {mustBeMember(how, ["previous" "next" "todo"])}
end
if isempty(obj.Project) || ~iscell(dd.ItemsData) || isempty(dd.ItemsData); return; end
list = [dd.ItemsData{:}];
cur = obj.SelectedDatasetIdx;
k = find(list == cur, 1);
switch how
    case "previous"
        if isempty(k) || k == 1; return; end
        obj.selectDataset(list(k - 1));
    case "next"
        if isempty(k) || k == numel(list); return; end
        obj.selectDataset(list(k + 1));
    case "todo"
        tab = dd.UserData.Tab;
        order = datasetsAfter(list, cur);
        [~, states, info] = datasetPickerItems(obj, tab, order);
        left = order(states == "todo");
        if isempty(left)
            obj.setStatus(sprintf("%s: no other dataset in the Dataset box is still to do here (%s).", ...
                info.label, info.todo), "");
            return
        end
        obj.selectDataset(left(1));
        msg = sprintf("%s: %s is the next dataset still to do here (%s)", info.label, ...
            obj.Project.Datasets(left(1)).Name, info.todo);
        if numel(left) > 1
            msg = msg + sprintf("; %d more after it", numel(left) - 1);
        end
        obj.setStatus(msg + ".", "");
end
end
