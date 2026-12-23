function onApplyExclude(obj, scope)
%onApplyExclude  Set per-recording channel exclusions from the Probe tab field.
%   scope = "selected" -> the active dataset (also the path taken when the
%                         edit field is committed)
%   scope = "ticked"   -> the datasets ticked in the Project table (Apply to
%                         ticked datasets); with none ticked it asks you to
%                         tick some and changes nothing
%   scope = "all"      -> every dataset in the project
%
%   The field holds 1-based channels of the active dataset to drop from
%   Kilosort4 sorting (e.g. "1,5,32-40"); entries past its NumChannels are
%   dropped with a warning in the status label. The other datasets take the
%   same channels at their own rows, matched by hardware channel number
%   (channelsByHardware), so recordings with different channels disabled at
%   acquisition exclude the same electrodes; the status label names the
%   channels a dataset did not record. The
%   exclusions live on EphysDataset.ExcludeChannels and are applied as a derived
%   probe at run time (see EphysDataset.runKilosort); nothing on disk changes here.
%   Text that does not parse (EphysPipelineConfig.parseOrderedList) changes
%   nothing: an alert says why and the field shows the list in force again.

if isempty(obj.Project) || obj.Project.NumDatasets == 0
    return
end
if obj.refuseWhileRunning("Exclude channels")
    obj.syncExcludeField();
    return
end
try
    ch = reshape(unique(EphysPipelineConfig.parseOrderedList(obj.ExcludeChannelsField.Value, "Exclude channels")), 1, []);
catch ME
    obj.syncExcludeField();
    uialert(obj.Fig, string(ME.message) + newline + "The exclusions are unchanged.", "Exclude channels");
    return
end

switch scope
    case "selected"
        d = obj.currentDataset();
        if isempty(d)
            % Triggered by editing the field before a scan: guide, don't
            % pop a modal (this fires on every commit).
            obj.setStatus("Channel exclusions not applied: no dataset scanned.", ...
                "Scan a project on the Project tab, then re-enter exclusions.");
            return
        end
        targets = d;
    case "ticked"
        idx = obj.tickedDatasetIndices();
        if isempty(idx)
            uialert(obj.Fig, "Tick the datasets to exclude these channels on in the Select column of the Project tab.", ...
                "Exclude channels");
            return
        end
        targets = obj.Project.Datasets(idx);
    case "all"
        targets = obj.Project.Datasets;
    otherwise
        return
end

[lists, nTrim, note] = channelsByHardware(obj.currentDataset(), ch, targets, "excluded");
for k = 1:numel(targets)
    targets(k).ExcludeChannels = lists{k};
end
obj.saveManifests(targets);   % persist the updated exclusions

% Reflect the (possibly trimmed) list for the active dataset and redraw.
obj.syncExcludeField();
obj.refreshDatasetsTable();
obj.onProbeSelected();   % refresh the channel-count check / preview marks

if scope == "all"
    msg = sprintf("Excluded %d channel(s) on %d dataset(s).", numel(ch), numel(targets));
elseif scope == "ticked"
    msg = sprintf("Excluded %d channel(s) on %d ticked dataset(s).", numel(ch), numel(targets));
else
    msg = sprintf("Excluded %d channel(s) on '%s'.", ...
        numel(targets(1).ExcludeChannels), targets(1).Name);
end
if nTrim > 0
    msg = msg + sprintf(" (%d out-of-range entr(y/ies) ignored.)", nTrim);
end
msg = msg + note;
obj.ScanStatusLabel.Text = msg;
obj.setStatus(msg);
end
