function syncSpikesEnableStates(obj)
%syncSpikesEnableStates  Enable Spikes-tab controls per mode.
%   Threshold over time... is on when the active dataset's spikes file is
%   there and holds the thresholds per chunk; its tooltip says why when it
%   is off (syncStability).
if isempty(obj.SpkFilterCheckBox) || ~isvalid(obj.SpkFilterCheckBox); return; end
onOff = @(tf) matlab.lang.OnOffSwitchState(logical(tf));
set([obj.SpkBandLoField, obj.SpkBandHiField, obj.SpkFilterOrderField], 'Enable', onOff(obj.SpkFilterCheckBox.Value));
set([obj.SpkWinBeforeField, obj.SpkWinAfterField, obj.SpkWaveSourceDropDown, obj.SpkEdgeDropDown], ...
    'Enable', onOff(obj.SpkWaveformsCheckBox.Value));
obj.SpkChannelListField.Enable = onOff(string(obj.SpkChannelsDropDown.Value) == "list");
obj.SpkThreshScopeDropDown.Enable = onOff(string(obj.SpkThreshMethodDropDown.Value) ~= "absolute");
set([obj.SpkCoincRadiusField, obj.SpkCoincJitterField], 'Enable', onOff(string(obj.SpkCoincModeDropDown.Value) ~= "none"));
% The threshold's unit follows the method.
if ~isempty(obj.SpkThresholdLabel) && isvalid(obj.SpkThresholdLabel)
    switch string(obj.SpkThreshMethodDropDown.Value)
        case "mad";        obj.SpkThresholdLabel.Text = "Threshold (x noise MAD):";
        case "std";        obj.SpkThresholdLabel.Text = "Threshold (x SD):";
        case "rms";        obj.SpkThresholdLabel.Text = "Threshold (x RMS):";
        case "percentile"; obj.SpkThresholdLabel.Text = "Threshold (percentile):";
        case "absolute";   obj.SpkThresholdLabel.Text = "Threshold (µV):";
    end
end
% The waveform window is centered on the sample each event is aligned to.
switch string(obj.SpkAlignDropDown.Value)
    case "none"; at = "the threshold crossing";
    otherwise;   at = "the " + string(obj.SpkAlignDropDown.Value);
end
obj.SpkWaveformsCheckBox.Text = "Save waveforms, centered on " + at;
syncStability(obj);
end


function syncStability(obj)
%syncStability  Threshold over time...: on when the active dataset's spikes file can be drawn, else why not.
%   The file is the one the Spikes step writes with the config as it is
%   (EphysPipeline.outputPathFor). The button's UserData keeps its path, and
%   the size and date it was last found good at, so an unchanged file is not
%   opened again.
b = obj.SpkStabilityButton;
if isempty(b) || ~isvalid(b); return; end
was = b.UserData;
cur = struct('file', "", 'stamp', []);
why = "";
d = obj.currentDataset();
if isempty(d)
    why = "Scan a project first.";
else
    folder = strtrim(string(obj.Config.Spikes.OutputDir));
    if folder == ""; folder = string(d.outputFolder()); end
    cur.file = string(fullfile(folder, d.Name + string(obj.Config.Spikes.Suffix) + ".mat"));
    L = dir(cur.file);
    if ~isscalar(L) || L.isdir
        why = d.Name + " has no spikes file yet (" + cur.file + "). Run the Spikes step first.";
    else
        cur.stamp = [L.bytes L.datenum];
        if ~isequal(was, cur) && ~holdsChunkThreshold(cur.file)
            cur.stamp = [];
            why = "The spikes file of " + d.Name + " holds no thresholds per chunk (an older version made it). " + ...
                "Run the Spikes step again with Overwrite existing ticked.";
        end
    end
end
b.UserData = cur;
b.Enable = matlab.lang.OnOffSwitchState(why == "");
if why == ""
    b.Tooltip = "Draw each channel's threshold, noise and event rate over the recording, from the spikes file of " + ...
        d.Name + ", to see whether its spikes are comparable from start to end.";
else
    b.Tooltip = why;
end
end


function tf = holdsChunkThreshold(file)
%holdsChunkThreshold  Whether the spikes file FILE holds detected.info.chunkThreshold.
%   Asked of a -v7.3 file (HDF5) without loading it. A -v7 file cannot say
%   without being loaded whole, so it counts as holding it, and opening the
%   plot says when it does not.
tf = true;
try
    if H5F.is_hdf5(char(file)) <= 0; return; end
catch
    return
end
try
    h5info(char(file), '/detected/info/chunkThreshold/threshold');
catch
    tf = false;
end
end
