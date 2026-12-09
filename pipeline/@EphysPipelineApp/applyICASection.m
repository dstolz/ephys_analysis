function applyICASection(obj, I)
%applyICASection  ICA section -> the Artifacts tab's ICA settings tab.
%   Values the controls cannot show are reported (setControlValue,
%   setDropIfMember). NumComponents NaN ticks Automatic and leaves the
%   number field as it is; Tolerance NaN, and MaxIterations NaN, tick
%   their Method's default (the field then shows the method's own,
%   refreshICAPanel).
%
%   See also gatherICASection, refreshICAPanel.
if isempty(obj.ICAEnableCheckBox) || ~isvalid(obj.ICAEnableCheckBox); return; end
I = EphysPipelineConfig.normalizeSection("ICA", I);
obj.ICAEnableCheckBox.Value = logical(I.Enabled);
obj.setDropIfMember(obj.ICAMethodDropDown, I.Method, "ICA.Method");
obj.setControlValue(obj.ICAHighpassField, I.FitHighpassHz, "ICA.FitHighpassHz");
obj.setControlValue(obj.ICALowpassField, I.FitLowpassHz, "ICA.FitLowpassHz");
obj.setDropIfMember(obj.ICADeviceDropDown, I.Device, "ICA.Device");
obj.setDropIfMember(obj.ICASelectionDropDown, I.Selection, "ICA.Selection");
obj.ICAComponentsAutoCheckBox.Value = isnan(I.NumComponents);
if ~isnan(I.NumComponents)
    obj.setControlValue(obj.ICAComponentsField, I.NumComponents, "ICA.NumComponents");
end
obj.ICAToleranceDefaultCheckBox.Value = isnan(I.Tolerance);
if ~isnan(I.Tolerance)
    obj.setControlValue(obj.ICAToleranceField, I.Tolerance, "ICA.Tolerance");
end
obj.ICAMaxIterDefaultCheckBox.Value = isnan(I.MaxIterations);
if ~isnan(I.MaxIterations)
    obj.setControlValue(obj.ICAMaxIterField, I.MaxIterations, "ICA.MaxIterations");
end
obj.ICAKeepUnconvergedCheckBox.Value = logical(I.KeepUnconverged);
obj.setDropIfMember(obj.ICAGroupsDropDown, I.Groups, "ICA.Groups");
obj.setControlValue(obj.ICATaperField, I.TaperUm, "ICA.TaperUm");
obj.refreshICAPanel();
end
