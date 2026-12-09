function I = gatherICASection(obj)
%gatherICASection  ICA section from the Artifacts tab's ICA settings tab.
%   Starts from the working config's section, so the fields without a
%   control (FitSegmentSec, FitSamples, LineHz, the Suggest_* rules) keep
%   their values. Automatic (components) is NumComponents NaN; Method's
%   default (convergence tolerance) is Tolerance NaN, and Method's default
%   (max iterations) is MaxIterations NaN. Keep a fit that did not converge
%   is KeepUnconverged, Fit is Groups and Distance taper is TaperUm.
%
%   See also applyICASection, refreshICAPanel, buildArtifactsTab.
I = obj.Config.ICA;
if isempty(obj.ICAEnableCheckBox) || ~isvalid(obj.ICAEnableCheckBox)
    return   % controls not built yet
end
I.Enabled   = logical(obj.ICAEnableCheckBox.Value);
I.Method    = string(obj.ICAMethodDropDown.Value);
I.FitHighpassHz = obj.ICAHighpassField.Value;
I.FitLowpassHz = obj.ICALowpassField.Value;
I.Device    = string(obj.ICADeviceDropDown.Value);   % kept while off (RICA)
I.Selection = string(obj.ICASelectionDropDown.Value);
I.NumComponents = NaN;   % automatic: the rank of the fit sample
if ~obj.ICAComponentsAutoCheckBox.Value
    I.NumComponents = obj.ICAComponentsField.Value;
end
I.Tolerance = NaN;       % the method's own
if ~obj.ICAToleranceDefaultCheckBox.Value
    I.Tolerance = obj.ICAToleranceField.Value;
end
I.MaxIterations = NaN;   % the method's own
if ~obj.ICAMaxIterDefaultCheckBox.Value
    I.MaxIterations = obj.ICAMaxIterField.Value;
end
I.KeepUnconverged = logical(obj.ICAKeepUnconvergedCheckBox.Value);
I.Groups = string(obj.ICAGroupsDropDown.Value);
I.TaperUm = obj.ICATaperField.Value;
end
