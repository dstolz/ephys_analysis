function I = gatherICASection(obj)
%gatherICASection  ICA section from the Artifacts tab's ICA denoising panel.
%   Starts from the working config's section, so the fields without a
%   control (FitSegmentSec, FitSamples, LineHz, the Suggest_* rules) keep
%   their values. Automatic (components) is NumComponents NaN.
%
%   See also applyICASection, refreshICAPanel, buildArtifactsTab.
I = obj.Config.ICA;
if isempty(obj.ICAEnableCheckBox) || ~isvalid(obj.ICAEnableCheckBox)
    return   % controls not built yet
end
I.Enabled   = logical(obj.ICAEnableCheckBox.Value);
I.Method    = string(obj.ICAMethodDropDown.Value);
I.FitHighpassHz = obj.ICAHighpassField.Value;
I.Selection = string(obj.ICASelectionDropDown.Value);
I.NumComponents = NaN;   % automatic: the rank of the fit sample
if ~obj.ICAComponentsAutoCheckBox.Value
    I.NumComponents = obj.ICAComponentsField.Value;
end
end
