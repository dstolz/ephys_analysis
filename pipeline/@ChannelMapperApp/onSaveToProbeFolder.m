function onSaveToProbeFolder(obj)
%onSaveToProbeFolder  Save to probe folder button: confirm problems, ask the name, ask before replacing, write.
%   Writes the Kilosort4 probe .json straight into the pipeline app's probe
%   folder (probeFolder, no file dialog) through saveToProbeFolder; a
%   parent app's Probe tab then lists the probe and selects it.
if ~confirmExport(obj, "Save")
    return
end
folder = obj.probeFolder();
[name, ok] = ChannelMapperApp.promptText(obj.Fig, 'Save to probe folder', ...
    "Name of the probe file, saved to the pipeline app's probe folder (" + folder + "):", defaultProbeName(obj));
if ~ok || strtrim(name) == ""
    return
end
file = HardwareBank.safeName(name) + ".json";
overwrite = false;
if isfile(fullfile(folder, file))
    answer = uiconfirm(obj.Fig, sprintf('The probe folder has a %s already. Replace it?', file), 'Save to probe folder', ...
        'Options', {'Replace', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
    if answer ~= "Replace"
        return
    end
    overwrite = true;
end
try
    obj.saveToProbeFolder(name, Folder=folder, Overwrite=overwrite);
catch ME
    obj.setStatus("Not saved: " + ME.message, true);
    uialert(obj.Fig, ME.message, 'Save to probe folder');
end
end
