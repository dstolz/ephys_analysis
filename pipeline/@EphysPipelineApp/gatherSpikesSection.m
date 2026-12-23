function K = gatherSpikesSection(obj)
%gatherSpikesSection  Spikes section from the Spikes tab.
%   Errors (EphysPipelineApp:SpikesNumber) on a text field that does not
%   read as a number, text with a comma included (str2double would read
%   "4,5" as 45; DatasetVariables.parseValue says how to write it).
K = obj.Config.Spikes;
K.Enabled = logical(obj.SpkEnableCheckBox.Value);
K.Filter  = logical(obj.SpkFilterCheckBox.Value);
K.Band    = [obj.SpkBandLoField.Value, obj.SpkBandHiField.Value];
K.FilterOrder = max(1, round(obj.SpkFilterOrderField.Value));
K.Polarity = string(obj.SpkPolarityDropDown.Value);
K.ThresholdMethod = string(obj.SpkThreshMethodDropDown.Value);
K.Threshold = numOrNaN(obj.SpkThresholdField.Value);
K.ThresholdScope = string(obj.SpkThreshScopeDropDown.Value);
K.MaxAmplitudeUV = numOrInf(obj.SpkMaxAmpField.Value);
K.Align = string(obj.SpkAlignDropDown.Value);
K.AlignWindowMs = obj.SpkAlignWindowField.Value;
K.MinPeriodMs = obj.SpkMinPeriodField.Value;
K.Coincidence = string(obj.SpkCoincModeDropDown.Value);
K.CoincidenceRadiusUm = obj.SpkCoincRadiusField.Value;
K.CoincidenceJitterMs = obj.SpkCoincJitterField.Value;
K.Waveforms = logical(obj.SpkWaveformsCheckBox.Value);
K.WindowMs = [obj.SpkWinBeforeField.Value, obj.SpkWinAfterField.Value];
K.WaveformSource = string(obj.SpkWaveSourceDropDown.Value);
K.EdgeHandling = string(obj.SpkEdgeDropDown.Value);
K.Channels = string(obj.SpkChannelsDropDown.Value);
K.ChannelList = string(strtrim(obj.SpkChannelListField.Value));
K.ArtifactMode = string(obj.SpkArtifactModeDropDown.Value);
K.MaxChunkSamples = numOrNaN(obj.SpkChunkField.Value);
K.EdgePadMs = numOrNaN(obj.SpkEdgePadField.Value);
K.OutputDir = string(strtrim(obj.SpkOutputDirField.Value));
K.Suffix = string(strtrim(obj.SpkSuffixField.Value));
K.MatVersion = string(obj.SpkMatVersionDropDown.Value);
K.Overwrite = logical(obj.SpkOverwriteCheckBox.Value);
end


function v = numOrNaN(txt)
t = strtrim(string(txt));
if t == "" || lower(t) == "nan" || lower(t) == "auto"
    v = NaN;
else
    v = str2double(t);
    if isnan(v) || contains(t, ",")   % str2double drops commas: "4,5" would be 45
        [~, ~, why] = DatasetVariables.parseValue(t, "number");
        error('EphysPipelineApp:SpikesNumber', '%s', why);
    end
end
end


function v = numOrInf(txt)
t = strtrim(string(txt));
if t == "" || any(lower(t) == ["inf" "infinity" "none"])
    v = Inf;
else
    v = str2double(t);
    if isnan(v) || contains(t, ",")   % str2double drops commas: "4,5" would be 45
        [~, ~, why] = DatasetVariables.parseValue(t, "number");
        error('EphysPipelineApp:SpikesNumber', '%s', why);
    end
end
end
