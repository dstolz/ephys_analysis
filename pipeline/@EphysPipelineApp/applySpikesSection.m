function applySpikesSection(obj, K)
%applySpikesSection  Spikes section -> Spikes tab.
%   Numbers in text fields are written in full (EphysPipelineConfig.numberText), so gathering
%   them back changes nothing; values the controls cannot show are
%   reported (setControlValue), as is a Band or WindowMs that is not two
%   numbers (its fields keep what they show).
K = EphysPipelineConfig.normalizeSection("Spikes", K);
obj.SpkEnableCheckBox.Value = logical(K.Enabled);
obj.SpkFilterCheckBox.Value = logical(K.Filter);
setPair(obj, obj.SpkBandLoField, obj.SpkBandHiField, K.Band, "Spikes.Band");
obj.setControlValue(obj.SpkFilterOrderField, K.FilterOrder, "Spikes.FilterOrder");
obj.setDropIfMember(obj.SpkPolarityDropDown, K.Polarity, "Spikes.Polarity");
obj.setDropIfMember(obj.SpkThreshMethodDropDown, K.ThresholdMethod, "Spikes.ThresholdMethod");
obj.SpkThresholdField.Value = numText(obj, K.Threshold, "");
obj.setDropIfMember(obj.SpkThreshScopeDropDown, K.ThresholdScope, "Spikes.ThresholdScope");
obj.SpkMaxAmpField.Value = numText(obj, K.MaxAmplitudeUV, "Inf");
obj.setDropIfMember(obj.SpkAlignDropDown, K.Align, "Spikes.Align");
obj.setControlValue(obj.SpkAlignWindowField, K.AlignWindowMs, "Spikes.AlignWindowMs");
obj.setControlValue(obj.SpkMinPeriodField, K.MinPeriodMs, "Spikes.MinPeriodMs");
obj.setDropIfMember(obj.SpkCoincModeDropDown, K.Coincidence, "Spikes.Coincidence");
obj.setControlValue(obj.SpkCoincRadiusField, K.CoincidenceRadiusUm, "Spikes.CoincidenceRadiusUm");
obj.setControlValue(obj.SpkCoincJitterField, K.CoincidenceJitterMs, "Spikes.CoincidenceJitterMs");
dlg = obj.SpkNeighborsDialog;
if ~isempty(dlg) && isvalid(dlg)
    dlg.setRadius(obj.SpkCoincRadiusField.Value);
end
obj.SpkWaveformsCheckBox.Value = logical(K.Waveforms);
setPair(obj, obj.SpkWinBeforeField, obj.SpkWinAfterField, K.WindowMs, "Spikes.WindowMs");
obj.setDropIfMember(obj.SpkWaveSourceDropDown, K.WaveformSource, "Spikes.WaveformSource");
obj.setDropIfMember(obj.SpkEdgeDropDown, K.EdgeHandling, "Spikes.EdgeHandling");
obj.setDropIfMember(obj.SpkChannelsDropDown, K.Channels, "Spikes.Channels");
obj.SpkChannelListField.Value = char(K.ChannelList);
obj.setDropIfMember(obj.SpkArtifactModeDropDown, K.ArtifactMode, "Spikes.ArtifactMode");
obj.SpkChunkField.Value = numText(obj, K.MaxChunkSamples, "");
obj.SpkEdgePadField.Value = numText(obj, K.EdgePadMs, "");
obj.SpkOutputDirField.Value = char(K.OutputDir);
obj.SpkSuffixField.Value = char(K.Suffix);
obj.setDropIfMember(obj.SpkMatVersionDropDown, K.MatVersion, "Spikes.MatVersion");
obj.SpkOverwriteCheckBox.Value = logical(K.Overwrite);
obj.syncSpikesEnableStates();
end


function setPair(obj, first, second, v, name)
%setPair  Show the two numbers of V in the fields FIRST and SECOND; any other count is reported (ApplyRejected).
if numel(v) == 2
    obj.setControlValue(first, v(1), name);
    obj.setControlValue(second, v(2), name);
else
    obj.ApplyRejected(end+1) = name + " = [" + strjoin(string(v), " ") + "] (shown as [" ...
        + strjoin(string([first.Value second.Value]), " ") + "])";
end
end


function t = numText(obj, v, whenAuto)
if isempty(v) || isnan(v)
    t = char(whenAuto);
elseif isinf(v)
    t = 'Inf';
else
    t = char(EphysPipelineConfig.numberText(v));
end
end
