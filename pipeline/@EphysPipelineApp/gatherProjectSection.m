function P = gatherProjectSection(obj)
%gatherProjectSection  Project section from the Project tab.
%   The dataset selection follows the table ticks while the scanned project
%   is the one under the tab's root (any tick, shown or filtered out ->
%   "list" of root-relative keys; none -> "all"). Before a scan, and while
%   the scanned project is another root's (the root was edited, or a config
%   for another root is not scanned yet), the working config's selection is
%   kept. Filters is what the table's filter controls show (a typed value
%   as typed; "(any)" or empty is left out).
P = obj.Config.Project;
P.Filters = gatherFilters(obj);
P.Root       = string(strtrim(obj.RootPathField.Value));
P.Recursive  = logical(obj.RecursiveCheckBox.Value);
P.SaveScript = logical(obj.SaveScriptCheckBox.Value);
P.OutputRoot = string(strtrim(obj.OutputRootField.Value));
P.NamePattern = string(obj.NamePatternField.Value);
P.AutoTag    = logical(obj.AutoTagCheckBox.Value);
P.NewDatasetTags = reshape(string(TagSet.fromText(obj.AutoTagField.Value)), 1, []);   % checked as typed (onAutoTags)
checks = obj.NameTokenChecks;
if ~isempty(checks)
    shown = string({checks.Text});
    P.TokenColumns = strjoin(shown(logical([checks.Value])), ", ");
end
if ~isempty(obj.Project) && obj.Project.NumDatasets > 0 && obj.projectAtRoot(P.Root)
    T = obj.DatasetsTable.Data;
    if istable(T) && any(strcmp('Select', T.Properties.VariableNames))
        idx = obj.tickedDatasetIndices();
        if isempty(idx)
            P.Selection = "all";
            P.Datasets  = string.empty(1, 0);
        else
            P.Selection = "list";
            keys = strings(1, numel(idx));
            for k = 1:numel(idx)
                keys(k) = obj.Project.datasetKey(idx(k));
            end
            P.Datasets = keys;
        end
    end
end
end


function F = gatherFilters(obj)
%gatherFilters  Project.Filters from the controls over the datasets table.
F = EphysPipelineConfig.defaults("Project").Filters;
for dd = obj.NameTokenFilters
    text = filterText(dd);
    if text ~= ""
        F.Tokens.(dd.UserData) = text;
    end
end
F.Tags        = filterText(obj.TagFilterDropDown);
F.TagMode     = string(obj.TagFilterModeDropDown.Value);
F.ExcludeTags = filterText(obj.NotTagFilterDropDown);
F.Search      = string(strtrim(obj.DatasetSearchField.Value));
for box = obj.StatusFilterChecks
    if box.Value
        F.Status(end+1) = string(box.UserData);
    end
end
end


function text = filterText(dd)
%filterText  A filter dropdown's text ("" for "(any)").
text = strtrim(string(dd.Value));
if text == "(any)"; text = ""; end
end
