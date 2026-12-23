function onAddFolder(obj)
%onAddFolder  Add a dataset output folder to the folder list (one listed already is not added again).
d = uigetdir(pwd, "Choose a dataset's output folder");
figure(obj.Fig);
if isequal(d, 0); return; end
v = string(obj.FoldersArea.Value);
v = v(strtrim(v) ~= "");
if any(EphysDataset.pathKey(strtrim(v)) == EphysDataset.pathKey(string(d)))
    obj.setStatus("That folder is listed already: " + string(d));
    return
end
obj.FoldersArea.Value = cellstr([v(:); string(d)]);
obj.onConfigChanged("source");
end
