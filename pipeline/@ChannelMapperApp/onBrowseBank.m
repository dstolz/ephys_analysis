function onBrowseBank(obj)
%onBrowseBank  Use another hardware bank folder (useBank); one without hardware files is refused.
folder = uigetdir(char(obj.Bank.Folder), 'Choose a hardware bank folder');
figure(obj.Fig);
if isequal(folder, 0)
    return
end
if ~obj.useBank(string(folder))
    uialert(obj.Fig, sprintf(['%s holds no hardware files. A bank folder has the folders connectors, headstages, ' ...
        'packages, probes and mappings, with a .json file for each entry. The bank in use has not changed.'], folder), ...
        'Not a hardware bank');
end
end
