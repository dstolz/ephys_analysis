function onCopyPrecomputeBrowse(obj)
%onCopyPrecomputeBrowse  Pick the pipeline config (.json) the precompute uses.
start = strtrim(string(obj.CopyPrecomputeConfigField.Value));
if start == ""; start = obj.Config.File; end
folder = "";
if start ~= ""; folder = string(fileparts(start)); end
if folder == "" || ~isfolder(folder); folder = string(pwd); end
[f, p] = uigetfile({'*.json', 'Pipeline config (*.json)'}, "The pipeline config the precompute uses", ...
    char(fullfile(folder, filesep)));
figure(obj.Fig);
if isequal(f, 0); return; end
obj.CopyPrecomputeConfigField.Value = char(fullfile(p, f));
obj.savePreferences();
end
