function applyProjectSection(obj, P)
%applyProjectSection  Project section -> Project tab (root, recursive, save script,
%   output root, tags for new datasets, name pattern + token columns, table
%   filters, ticks).
P = EphysPipelineConfig.normalizeSection("Project", P);
obj.RootPathField.Value   = char(P.Root);
obj.RecursiveCheckBox.Value = P.Recursive;
obj.SaveScriptCheckBox.Value = P.SaveScript;
obj.OutputRootField.Value = char(P.OutputRoot);
obj.AutoTagCheckBox.Value = P.AutoTag;
obj.AutoTagField.Value = char(TagSet.toText(TagSet.parse(P.NewDatasetTags), TagSet.DisplayDelimiter));
obj.NamePatternField.Value = char(P.NamePattern);
if ~isempty(obj.CopyNamePatternField) && isvalid(obj.CopyNamePatternField)
    obj.CopyNamePatternField.Value = char(P.NamePattern);   % the same setting, on the Copy tab
end
try
    [~, names] = parseNameTokens("", P.NamePattern);
catch
    names = string.empty(1, 0);
end
obj.setNameTokenChecks(names, EphysPipelineConfig.parseTokenColumns(P.TokenColumns));
applyFilters(obj, P.Filters, names);
obj.refreshDatasetsTable();
obj.applySelectionToTable(P);
end


function applyFilters(obj, F, tokenNames)
%applyFilters  Project.Filters -> the controls over the datasets table.
%   The token filters are built for the pattern's TOKENNAMES first, so they
%   hold their text before a project is scanned.
obj.syncTokenFilters(tokenNames, strings(0, numel(tokenNames)));
for dd = obj.NameTokenFilters
    text = "";
    if isfield(F.Tokens, dd.UserData); text = F.Tokens.(dd.UserData); end
    dd.Value = filterValue(text);
end
obj.TagFilterDropDown.Value    = filterValue(F.Tags);
obj.NotTagFilterDropDown.Value = filterValue(F.ExcludeTags);
obj.setDropIfMember(obj.TagFilterModeDropDown, F.TagMode, "Project.Filters.TagMode");
obj.DatasetSearchField.Value = char(F.Search);
for box = obj.StatusFilterChecks
    box.Value = ismember(string(box.UserData), F.Status);
end
end


function v = filterValue(text)
%filterValue  Config filter text -> a filter dropdown's Value.
v = char(text);
if strtrim(text) == ""; v = '(any)'; end
end
