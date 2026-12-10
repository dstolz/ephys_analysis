function folder = probeFolder(obj)
%probeFolder  The pipeline app's probe folder: where Save to probe folder writes and the export starts.
%   FOLDER = APP.probeFolder() is the parent EphysPipelineApp's (its Probe
%   tab's Probe folder). Standalone, it is the folder the pipeline app last
%   used (its ProbeFolder preference). Else, or when that folder is gone,
%   pipeline/probes.
folder = "";
if ~isempty(obj.App) && isvalid(obj.App)
    folder = string(obj.App.ProbeFolderField.Value);
elseif AppPrefs.ispref(EphysPipelineApp.PrefGroup, 'ProbeFolder')
    folder = string(AppPrefs.getpref(EphysPipelineApp.PrefGroup, 'ProbeFolder'));
end
if ~(isscalar(folder) && folder ~= "" && isfolder(folder))
    folder = string(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'probes'));   % pipeline/probes
end
end
