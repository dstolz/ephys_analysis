function onAssignProbe(obj, scope)
%onAssignProbe  Assign the selected probe .json to one or all datasets.
%   scope = "selected" -> the rows ticked in the Project table, or the
%                         active dataset when none are ticked
%   scope = "all"      -> every dataset in the project
%
%   "all" also replaces every dataset's excluded channels with the Exclude
%   channels field: the active dataset's channels, which the others take at
%   their own rows, matched by hardware channel number (channelsByHardware).
%   When that would replace a dataset's own probe or change
%   its excluded channels, it asks first (Replace / Cancel).

if obj.refuseWhileRunning("Assign probe"); return; end
pf = obj.selectedProbeFile();
if pf == "" || ~isfile(pf)
    uialert(obj.Fig, "Select a probe in the table first.", "Assign probe");
    return
end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject("Assign probe");
    return
end

switch scope
    case "selected"
        % Ticked rows only: selectedDatasetIndices() falls back to every
        % dataset when nothing is ticked, which "selected" must not do.
        idx = obj.tickedDatasetIndices();
        if ~isempty(idx)
            targets = obj.Project.Datasets(idx);
        else
            targets = obj.currentDataset();
        end
        if isempty(targets)
            uialert(obj.Fig, "Tick datasets in the Project table, or choose one in the Dataset box.", "Assign probe");
            return
        end
    case "all"
        targets = obj.Project.Datasets;
    otherwise
        return
end

ch = zeros(1, 0);
lists = {};    % the excluded channels each target gets (scope "all")
said = "";     % what the status bar adds about them
if scope == "all"
    try
        ch = reshape(unique(EphysPipelineConfig.parseOrderedList(obj.ExcludeChannelsField.Value, "Exclude channels")), 1, []);
    catch ME
        uialert(obj.Fig, string(ME.message) + newline + "Nothing was assigned.", "Assign probe");
        return
    end
    [lists, nTrim, note] = channelsByHardware(obj.currentDataset(), ch, targets, "excluded");
    if nTrim > 0
        said = sprintf(" (%d out-of-range channel entr(y/ies) ignored.)", nTrim);
    end
    said = said + note;
end
if scope == "all" && wouldReplace(targets, pf, lists)
    list = EphysDataset.formatChannelList(ch);
    if list == ""; list = "none"; end
    if note ~= ""; list = list + " (matched by hardware channel on recordings with other channels)"; end
    [~, pn, pe] = fileparts(pf);
    AppDialog.alert(obj.Fig, sprintf("Replace the probe and excluded channels of %d dataset(s)? Probe becomes: %s. Excluded channels become: %s.", ...
        numel(targets), pn + pe, list), "Assign probe", "Icon", "warning", "Options", ["Replace" "Cancel"], ...
        "DefaultOption", 2, "CancelOption", 2, "CloseFcn", @(~, evt) replaceAnswered(obj, evt, targets, pf, scope, ch, lists, said));
    return
end
assignProbe(obj, targets, pf, scope, ch, lists, said);
end


function tf = wouldReplace(targets, pf, lists)
%wouldReplace  True when a target has another probe of its own, or other excluded channels than it would get (LISTS).
tf = false;
for k = 1:numel(targets)
    own = string(targets(k).ProbeFile);
    if (own ~= "" && EphysDataset.pathKey(own) ~= EphysDataset.pathKey(pf)) ...
            || ~isequal(reshape(unique(targets(k).ExcludeChannels), 1, []), lists{k})
        tf = true;
        return
    end
end
end


function replaceAnswered(obj, evt, targets, pf, scope, ch, lists, said)
%replaceAnswered  CloseFcn of the "Replace ...?" question: assign when Replace was pressed.
if string(evt.SelectedOption) == "Replace" && ~obj.refuseWhileRunning("Assign probe")
    assignProbe(obj, targets, pf, scope, ch, lists, said);
end
end


function assignProbe(obj, targets, pf, scope, ch, lists, said)
%assignProbe  Give TARGETS the probe PF (scope "all": and the excluded channels CH, LISTS{k} at the rows of
%   TARGETS(k)), and save their manifests. SAID goes at the end of the status bar's message.
nProbe = localProbeCount(pf);
probe = readJsonFile(pf, ErrorOnFail=false);
mismatch = 0;
for k = 1:numel(targets)
    targets(k).ProbeFile = pf;
    if ~isnan(nProbe) && ~isnan(targets(k).NumChannels) && nProbe ~= targets(k).NumChannels
        % Channels disabled at acquisition, matched to the sites by hardware number, are no mismatch.
        [~, info] = targets(k).recordedProbe(probe);
        mismatch = mismatch + ~info.remapped;
    end
    if scope == "all"
        targets(k).ExcludeChannels = lists{k};
    end
end

obj.saveManifests(targets);   % persist the new probe (+ exclusions) assignment

obj.refreshDatasetsTable();
obj.syncArtProbeControls();   % the active dataset's probe may have changed
[~, pn, pe] = fileparts(pf);
msg = sprintf("Assigned %s to %d dataset(s).", pn + pe, numel(targets));
if scope == "all" && ~isempty(ch)
    msg = msg + sprintf(" Excluded %d channel(s) on all.", numel(ch));
elseif scope == "all"
    msg = msg + " No channels are excluded on any of them.";
end
if mismatch > 0
    msg = msg + sprintf(" Warning: %d have a channel-count mismatch.", mismatch);
end
msg = msg + said;
obj.ScanStatusLabel.Text = msg;
obj.setStatus(msg);
end


function n = localProbeCount(pf)
n = NaN;
try
    probe = jsondecode(fileread(pf));
    % n_chan, but never fewer than the mapped sites (a 0-based map's max index
    % yields an n_chan one short of numel(chanMap)); fall back to map length.
    nMap = NaN;
    if isfield(probe, 'chanMap'); nMap = numel(probe.chanMap); end
    if isfield(probe, 'n_chan');  n = double(probe.n_chan);    end
    if ~isnan(nMap); n = max([n, nMap], [], 'omitnan'); end
catch
end
end
