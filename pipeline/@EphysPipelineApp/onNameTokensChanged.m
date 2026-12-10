function onNameTokensChanged(obj, source)
%onNameTokensChanged  Name pattern or a token-column tick changed.
%   Rebuilds the token checkboxes (ticks kept by token name) when the
%   pattern parses; an invalid pattern keeps the previous checkboxes and is
%   reported next to them (and by validate).
%   onNameTokensChanged(obj, SOURCE) with SOURCE the Copy tab's Name pattern
%   field: its value becomes the Project tab's first. Either way the Copy
%   tab's field then shows the Project tab's: the two are one setting.
if nargin > 1 && isequal(source, obj.CopyNamePatternField)
    obj.NamePatternField.Value = source.Value;
end
if ~isempty(obj.CopyNamePatternField) && isvalid(obj.CopyNamePatternField)
    obj.CopyNamePatternField.Value = obj.NamePatternField.Value;
end
checks = obj.NameTokenChecks;
current = string({checks.Text});
shown = current(logical([checks.Value]));
try
    [~, names] = parseNameTokens("", string(obj.NamePatternField.Value));
catch
    names = [];   % refreshDatasetsTable shows the pattern error
end
if isstring(names) && ~isequal(names, reshape(current, 1, []))
    obj.setNameTokenChecks(names, shown);
end
obj.refreshDatasetsTable();
obj.onConfigChanged();
end
