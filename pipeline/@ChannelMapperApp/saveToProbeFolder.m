function probeFile = saveToProbeFolder(obj, name, opts)
%saveToProbeFolder  Write the Kilosort4 probe .json into the pipeline app's probe folder (no dialogs).
%   PROBEFILE = APP.saveToProbeFolder(NAME) writes <folder>/<NAME>.json and
%   its .chanmap.json sidecar through exportKS4, so a parent
%   EphysPipelineApp lists the new probe on its Probe tab and selects it.
%   The folder is probeFolder(). NAME is made file-safe
%   (HardwareBank.safeName, ".json" dropped); "" or omitted is the name the
%   export offers (<design>_<package>_<headstage>).
%
%   Options
%     Folder     where to write ("" = probeFolder; made when missing)
%     Overwrite  replace a probe of that name (default false)
%     Notes      as exportKS4
%
%   Errors ChannelMapperApp:NoChain (no chain), ChannelMapperApp:NoProbe
%   (no probe design: the file needs site positions), ChannelMapperApp:BadName
%   (a name kept for a probe's .ks4.json or .chanmap.json),
%   ChannelMapperApp:Exists (the file is there and Overwrite is false).
arguments
    obj
    name (1,1) string = ""
    opts.Folder (1,1) string = ""
    opts.Overwrite (1,1) logical = false
    opts.Notes (1,1) string = ""
end
R = obj.Result;
if isempty(R)
    error('ChannelMapperApp:NoChain', 'Choose a package and a headstage first.');
end
if all(isnan(R.Table.X))
    error('ChannelMapperApp:NoProbe', 'The probe file needs site positions: choose a probe design in panel 1 first.');
end
if strtrim(name) == ""
    name = defaultProbeName(obj);
end
file = HardwareBank.safeName(name) + ".json";
if endsWith(file, [EphysPipelineConfig.KS4ParamsSuffix, EphysPipelineConfig.ChanMapSidecarSuffix], 'IgnoreCase', true)
    error('ChannelMapperApp:BadName', '%s is a name kept for a probe''s sidecar files; choose a plain name.', file);
end
folder = opts.Folder;
if folder == ""
    folder = obj.probeFolder();
end
if ~isfolder(folder)
    mkdir(folder);
end
probeFile = string(fullfile(folder, file));
if isfile(probeFile) && ~opts.Overwrite
    error('ChannelMapperApp:Exists', 'The probe folder has a %s already (%s).', file, folder);
end
probeFile = obj.exportKS4(probeFile, Notes=opts.Notes);
end
