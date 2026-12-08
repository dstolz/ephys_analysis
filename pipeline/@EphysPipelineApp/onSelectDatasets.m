function onSelectDatasets(obj, mode)
%onSelectDatasets  Tick dataset rows: all shown, the selected ones, or none (none = run everything).
%   "all" and "invert" act on the rows shown under the filters; "none"
%   also clears the ticks on filtered-out rows. "selected" ticks the rows
%   selected in the table (selectedRowDatasets; the active dataset's row
%   when none is) and unticks nothing; the selection follows its rows when
%   the ticks sort them.
arguments
    obj (1,1) EphysPipelineApp
    mode (1,1) string {mustBeMember(mode, ["all", "none", "invert", "selected"])}
end
T = obj.DatasetsTable.Data;
if ~istable(T) || ~any(strcmp('Select', T.Properties.VariableNames)); return; end
sel = [];
switch mode
    case "all";    T.Select(:) = true;
    case "none"
        T.Select(:) = false;
        obj.HiddenSelectedKeys = string.empty(1, 0);
        obj.NameTokenStatusLabel.Text = regexprep(obj.NameTokenStatusLabel.Text, ' \(\d+ ticked hidden\)', '');
    case "invert"; T.Select = ~T.Select;
    case "selected"
        idx = selectedRowDatasets(obj);
        if isempty(idx); idx = obj.SelectedDatasetIdx; end
        rows = ismember(T.DatasetIdx, idx);
        if ~any(rows)
            obj.setStatus("Tick selected: select rows in the Project table first (Shift / Ctrl+click for several).");
            return
        end
        T.Select(rows) = true;
        sel = obj.DatasetsTable.Selection;
        if ~isempty(sel)   % rows -> datasets, to follow the sort
            sel = sel(sel(:, 1) >= 1 & sel(:, 1) <= height(T), :);
            sel(:, 1) = T.DatasetIdx(sel(:, 1));
        end
end
obj.DatasetsTable.Data = TableSort.apply(T, obj.tableSort("Datasets"));   % sorted by Select, rows move
if ~isempty(sel)   % the same datasets selected, on the rows they moved to
    [~, sel(:, 1)] = ismember(sel(:, 1), obj.DatasetsTable.Data.DatasetIdx);
    obj.DatasetsTable.Selection = sel(sel(:, 1) > 0, :);
end
obj.highlightDatasetRow();
obj.refreshDatasetMenu();
obj.onConfigChanged();
end
