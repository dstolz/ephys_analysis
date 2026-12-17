function applyLineNoiseSection(obj, L)
%applyLineNoiseSection  LineNoise section -> the Artifacts tab's Line noise settings tab.
%   Values the controls cannot show are reported (setControlValue,
%   setDropIfMember; Harmonics that are not whole numbers of 1 or more
%   join ApplyRejected as they do). Harmonics show in their short form
%   ("1-3").
%
%   See also gatherLineNoiseSection, refreshLineNoisePanel.
if isempty(obj.LineNoiseEnableCheckBox) || ~isvalid(obj.LineNoiseEnableCheckBox); return; end
L = EphysPipelineConfig.normalizeSection("LineNoise", L);
obj.LineNoiseEnableCheckBox.Value = logical(L.Enabled);
obj.setControlValue(obj.LineNoiseHzField, L.Hz, "LineNoise.Hz");
k = L.Harmonics;
if isnumeric(k) && ~isempty(k) && all(isfinite(k(:)) & k(:) >= 1 & k(:) == round(k(:)))
    obj.LineNoiseHarmonicsField.Value = EphysDataset.formatChannelList(unique(k(:).'));
else
    obj.ApplyRejected(end+1) = "LineNoise.Harmonics = " + strjoin(string(k), ", ") + ...
        " (shown as " + string(obj.LineNoiseHarmonicsField.Value) + ")";
end
obj.setControlValue(obj.LineNoiseWindowField, L.WindowSec, "LineNoise.WindowSec");
obj.setControlValue(obj.LineNoiseMaxDevField, L.MaxDeviationHz, "LineNoise.MaxDeviationHz");
obj.setDropIfMember(obj.LineNoiseTrackingDropDown, L.Tracking, "LineNoise.Tracking");
obj.setControlValue(obj.LineNoiseSmoothField, L.SmoothWindows, "LineNoise.SmoothWindows");
obj.LineNoisePerChannelCheckBox.Value = logical(L.PerChannel);
obj.setDropIfMember(obj.LineNoiseGateDropDown, L.Gate, "LineNoise.Gate");
obj.setControlValue(obj.LineNoiseMinSNRField, L.MinSNR, "LineNoise.MinSNR");
obj.refreshLineNoisePanel();
end
