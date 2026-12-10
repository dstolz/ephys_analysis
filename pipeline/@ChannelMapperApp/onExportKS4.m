function onExportKS4(obj)
%onExportKS4  Export button: confirm problems, choose the file, write it.
%   Starts in the pipeline app's probe folder (probeFolder). The file
%   dialog asks before replacing a file. Save to probe folder
%   (onSaveToProbeFolder) writes there without the dialog.
if ~confirmExport(obj, "Export")
    return
end
name = defaultProbeName(obj) + ".json";
[f, p] = uiputfile({'*.json', 'Kilosort4 probe (*.json)'}, 'Export Kilosort4 probe', char(fullfile(obj.probeFolder(), name)));
figure(obj.Fig);
if isequal(f, 0)
    return
end
if endsWith(string(f), ChannelMap.SidecarSuffix, 'IgnoreCase', true) || endsWith(string(f), ".ks4.json", 'IgnoreCase', true)
    uialert(obj.Fig, 'That name is kept for a probe''s sidecar files; choose a plain <name>.json.', 'Export');
    return
end
try
    obj.exportKS4(fullfile(p, f));
catch ME
    obj.setStatus("Export failed: " + ME.message, true);
    uialert(obj.Fig, ME.message, 'Export failed');
end
end
