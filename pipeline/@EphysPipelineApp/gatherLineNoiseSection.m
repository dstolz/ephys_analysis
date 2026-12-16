function L = gatherLineNoiseSection(obj)
%gatherLineNoiseSection  LineNoise section from the Artifacts tab's Line noise settings tab.
%   Starts from the working config's section, so a value a control could
%   not take keeps the config's. Harmonics is the list typed ("1-3"),
%   sorted, each once; harmonicsEdited (buildArtifactsTab) never leaves one
%   that does not parse.
%
%   See also applyLineNoiseSection, refreshLineNoisePanel, buildArtifactsTab.
L = obj.Config.LineNoise;
if isempty(obj.LineNoiseEnableCheckBox) || ~isvalid(obj.LineNoiseEnableCheckBox)
    return   % controls not built yet
end
L.Enabled = logical(obj.LineNoiseEnableCheckBox.Value);
L.Hz = obj.LineNoiseHzField.Value;
try
    k = EphysPipelineConfig.parseOrderedList(obj.LineNoiseHarmonicsField.Value, "Harmonics");
    if ~isempty(k)
        L.Harmonics = unique(k);
    end
catch   % (kept as the config has it)
end
L.WindowSec = obj.LineNoiseWindowField.Value;
L.MaxDeviationHz = obj.LineNoiseMaxDevField.Value;
L.Tracking = string(obj.LineNoiseTrackingDropDown.Value);
L.SmoothWindows = obj.LineNoiseSmoothField.Value;
L.PerChannel = logical(obj.LineNoisePerChannelCheckBox.Value);
L.Gate = string(obj.LineNoiseGateDropDown.Value);
L.MinSNR = obj.LineNoiseMinSNRField.Value;
end
