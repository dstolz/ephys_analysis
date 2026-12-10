function [dd, box] = datasetPicker(obj, parent, tab, opts)
%datasetPicker  A tab's Dataset box, bound to the active dataset, with buttons to step through it.
%   [DD, BOX] = obj.datasetPicker(PARENT, TAB) makes, in PARENT, the
%   Dataset box of tab TAB ("trials", "probe", "artifacts", "sorting",
%   "spikes" or "visualize"): BOX, a grid holding the drop-down DD and
%   three small buttons:
%     previous  a left chevron (icon "prev", no text): the dataset above
%               the active one in DD (none past the first)
%     next      a right chevron (icon "next", no text): the one below it
%               (none past the last)
%     Next ○    "Next" and, after it, a chevron at an open circle (icon
%               "nextTodo"): the next dataset after the active one,
%               wrapping around, that DD marks ○: still to do on TAB
%               (onDatasetStep)
%   The two chevrons have no text, so their tooltips name them. Lay out
%   BOX, not DD, in PARENT. Buttons="right" (default) puts the buttons
%   right of DD; "below" puts them under it, for a narrow column.
%
%   Every tab that works on one dataset shows the active dataset in one of
%   these. Choosing in any of them, in the Dataset menu or by clicking a
%   Project-table row makes that dataset active everywhere (selectDataset);
%   refreshDatasetPickers lists the datasets selected on the Project tab,
%   each marked (✓ done, ○ to do, – nothing to do) and noted for TAB:
%   whether it is prefetched, processed, and what else helps there
%   (datasetPickerItems). Opening the list reads the active dataset's files
%   again first (refreshDatasetFacts), so its note is current.
%   DD.UserData holds TAB and the three buttons (Previous, Next, ToDo).
arguments
    obj (1,1) EphysPipelineApp
    parent
    tab (1,1) string {mustBeMember(tab, ["trials" "probe" "artifacts" "sorting" "spikes" "visualize"])}
    opts.Buttons (1,1) string {mustBeMember(opts.Buttons, ["right" "below"])} = "right"
end
[~, ~, info] = datasetPickerItems(obj, tab);
box = uigridlayout(parent, [1 4], "Padding", [0 0 0 0], "ColumnSpacing", 4, "RowSpacing", 4);
dd = uidropdown(box, "Items", {'(scan first)'}, "Enable", "off", ...
    "Tooltip", "The active dataset: the same choice as the Dataset menu, the highlighted Project-table row " + ...
        "and the Dataset box on every other tab. " + info.legend, ...
    "ValueChangedFcn", @(src, ~) picked(obj, src), ...
    "DropDownOpeningFcn", @(~, ~) obj.refreshDatasetFacts(obj.SelectedDatasetIdx));
prev = uibutton(box, "Text", "", "Icon", buttonIcon("prev"), "Enable", "off", ...
    "Tooltip", "Previous dataset: the dataset above in this box.", ...
    "ButtonPushedFcn", @(~, ~) obj.onDatasetStep(dd, "previous"));
next = uibutton(box, "Text", "", "Icon", buttonIcon("next"), "Enable", "off", ...
    "Tooltip", "Next dataset: the dataset below in this box.", ...
    "ButtonPushedFcn", @(~, ~) obj.onDatasetStep(dd, "next"));
% "Next" with its icon after it, so the button still reads Next ○.
todo = uibutton(box, "Text", "Next", "Icon", buttonIcon("nextTodo"), "IconAlignment", "right", "Enable", "off", ...
    "Tooltip", "Next to do: the next dataset in this box still to do on the " + info.label + " tab (marked " + char(9675) + ": " + ...
        info.todo + "), after the active one and wrapping around.", ...
    "ButtonPushedFcn", @(~, ~) obj.onDatasetStep(dd, "todo"));
if opts.Buttons == "right"
    box.ColumnWidth = {'1x', 30, 30, 'fit'};
    box.RowHeight = {'1x'};
else
    box.RowHeight = {'fit', 26};
    box.ColumnWidth = {30, 30, 'fit', '1x'};
    dd.Layout.Row = 1;   dd.Layout.Column = [1 4];
    prev.Layout.Row = 2; prev.Layout.Column = 1;
    next.Layout.Row = 2; next.Layout.Column = 2;
    todo.Layout.Row = 2; todo.Layout.Column = 3;
end
dd.UserData = struct('Tab', tab, 'Previous', prev, 'Next', next, 'ToDo', todo);
obj.DatasetPickers(end + 1) = dd;
end


function picked(obj, src)
if isnumeric(src.Value)
    obj.selectDataset(src.Value);
end
end
