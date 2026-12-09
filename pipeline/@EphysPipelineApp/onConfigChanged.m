function onConfigChanged(obj)
%onConfigChanged  A control changed: re-gather the config, push it to the
%   datasets, sync enable states and the unsaved-changes marker. While a run
%   is under way the datasets keep the settings the run started with (the
%   run pushes the working config onto them when it ends). A new default
%   probe shows in the Project table and, for a dataset without a probe of
%   its own, in the Artifacts viewer. A change to a setting the Dataset
%   boxes' marks and notes depend on (ICA or the artifact detection on, the
%   ICA selection, the probe rules, a step on or off) lists them again.
if obj.Applying; return; end
defaultProbe = obj.Config.Probe.DefaultProbeFile;
boxes = boxSettings(obj.Config);
try
    obj.Config = obj.gatherConfig();
catch ME
    obj.setStatus("Config: " + string(ME.message), "");
    return
end
if ~isempty(obj.Project) && obj.Project.NumDatasets > 0 && ~obj.RunActive
    EphysPipeline.applyConfigToDatasets(obj.Config, obj.Project);
end
if obj.Config.Probe.DefaultProbeFile ~= defaultProbe
    obj.refreshDatasetsTable();   % and the Dataset boxes
    obj.syncArtProbeControls();
elseif ~isequal(boxSettings(obj.Config), boxes)
    obj.refreshDatasetFacts();   % the Dataset boxes again, nothing read
end
obj.syncStepEnableStates();
obj.updateTitle();
end


function s = boxSettings(c)
%boxSettings  The settings of config C the Dataset boxes' marks and notes depend on (datasetPickerItems).
s = {logical(c.ICA.Enabled), string(c.ICA.Selection), logical(c.Artifacts.Enabled), logical(c.Probe.AutoAssign), ...
    string(c.Probe.RuleSubjects), string(c.Probe.RuleProbes), ...
    arrayfun(@(t) c.stepEnabled(t), ["sorting" "signals" "spikes"])};
end
