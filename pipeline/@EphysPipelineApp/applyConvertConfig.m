function applyConvertConfig(obj, cfg)
%applyConvertConfig  Push a config Signals section into the Signals tab.
%   Missing fields take the section defaults; a value a control rejects is
%   left at the control's current value and reported (setControlValue).
%
%   See also gatherConvertConfig, EphysPipelineConfig.defaults.

if isempty(obj.ConvLFPCheckBox) || ~isvalid(obj.ConvLFPCheckBox); return; end

cfg = EphysPipelineConfig.normalizeSection("Signals", cfg);
obj.SigEnableCheckBox.Value = logical(cfg.Enabled);
obj.setDropIfMember(obj.ConvExcludeHandlingDropDown, cfg.ExcludeHandling, "Signals.ExcludeHandling");

obj.ConvOutputDirField.Value = char(string(cfg.OutputDir));
obj.ConvSuffixField.Value    = char(string(cfg.Suffix));
obj.setDropIfMember(obj.ConvMatVersionDropDown, cfg.MatVersion, "Signals.MatVersion");
obj.ConvSeparateFilesCheckBox.Value = logical(cfg.SeparateFiles);

obj.ConvLFPCheckBox.Value   = logical(cfg.LFP);
obj.ConvMUACheckBox.Value   = logical(cfg.MUA);
obj.ConvSPIKECheckBox.Value = logical(cfg.SPIKE);
obj.ConvAUXCheckBox.Value   = logical(cfg.AUX);
obj.ConvCSDCheckBox.Value   = logical(cfg.CSD);
obj.SigOverwriteLFPCheckBox.Value   = logical(cfg.LFP_Overwrite);
obj.SigOverwriteMUACheckBox.Value   = logical(cfg.MUA_Overwrite);
obj.SigOverwriteSPIKECheckBox.Value = logical(cfg.SPIKE_Overwrite);
obj.SigOverwriteAUXCheckBox.Value   = logical(cfg.AUX_Overwrite);
obj.SigOverwriteCSDCheckBox.Value   = logical(cfg.CSD_Overwrite);
obj.SigBlankArtifactsCheckBox.Value = logical(cfg.BlankArtifacts);
obj.SigRefLFPCheckBox.Value   = logical(cfg.LFP_Reference);
obj.SigRefMUACheckBox.Value   = logical(cfg.MUA_Reference);
obj.SigRefSPIKECheckBox.Value = logical(cfg.SPIKE_Reference);
obj.SigRefCSDCheckBox.Value   = logical(cfg.CSD_Reference);
obj.SigICALFPCheckBox.Value   = logical(cfg.LFP_ICA);
obj.SigICAMUACheckBox.Value   = logical(cfg.MUA_ICA);
obj.SigICASPIKECheckBox.Value = logical(cfg.SPIKE_ICA);
obj.SigICACSDCheckBox.Value   = logical(cfg.CSD_ICA);

obj.setControlValue(obj.ConvLFPFsField, cfg.LFP_Fs, "Signals.LFP_Fs");
obj.ConvLFPHighpassCheckBox.Value = logical(cfg.LFP_HighpassOn);
obj.setControlValue(obj.ConvLFPHighpassField, cfg.LFP_HighpassHz, "Signals.LFP_HighpassHz");
obj.ConvLFPLowpassCheckBox.Value = logical(cfg.LFP_LowpassOn);
obj.setControlValue(obj.ConvLFPLowpassField, cfg.LFP_LowpassHz, "Signals.LFP_LowpassHz");
obj.ConvLFPNotchCheckBox.Value = logical(cfg.LFP_NotchOn);
obj.ConvLFPNotchField.Value = char(string(cfg.LFP_NotchHz));
obj.setControlValue(obj.ConvLFPNotchBWField, cfg.LFP_NotchBW, "Signals.LFP_NotchBW");
obj.setControlValue(obj.ConvCSDFsField, cfg.CSD_Fs, "Signals.CSD_Fs");
obj.ConvCSDHighpassCheckBox.Value = logical(cfg.CSD_HighpassOn);
obj.setControlValue(obj.ConvCSDHighpassField, cfg.CSD_HighpassHz, "Signals.CSD_HighpassHz");
obj.ConvCSDLowpassCheckBox.Value = logical(cfg.CSD_LowpassOn);
obj.setControlValue(obj.ConvCSDLowpassField, cfg.CSD_LowpassHz, "Signals.CSD_LowpassHz");
obj.ConvCSDNotchCheckBox.Value = logical(cfg.CSD_NotchOn);
obj.ConvCSDNotchField.Value = char(string(cfg.CSD_NotchHz));
obj.setControlValue(obj.ConvCSDNotchBWField, cfg.CSD_NotchBW, "Signals.CSD_NotchBW");
obj.setDropIfMember(obj.ConvCSDMethodDropDown, cfg.CSD_Method, "Signals.CSD_Method");
obj.setDropIfMember(obj.ConvCSDLayoutDropDown, cfg.CSD_Layout, "Signals.CSD_Layout");
obj.setDropIfMember(obj.ConvCSDColumnsDropDown, cfg.CSD_Columns, "Signals.CSD_Columns");
obj.setDropIfMember(obj.ConvCSDGridDropDown, cfg.CSD_Grid, "Signals.CSD_Grid");
obj.setControlValue(obj.ConvCSDStepUmField, cfg.CSD_StepUm, "Signals.CSD_StepUm");
obj.setControlValue(obj.ConvCSDCondField, cfg.CSD_Cond, "Signals.CSD_Cond");
obj.ConvCSDCondTopField.Value = optionalText(cfg.CSD_CondTop);   % NaN = blank
obj.setControlValue(obj.ConvCSDDiamField, cfg.CSD_DiamMm, "Signals.CSD_DiamMm");
obj.setControlValue(obj.ConvCSDSmoothField, cfg.CSD_SmoothMm, "Signals.CSD_SmoothMm");
obj.ConvCSDThreePointCheckBox.Value = logical(cfg.CSD_ThreePoint);
obj.ConvCSDVakninCheckBox.Value = logical(cfg.CSD_Vaknin);
obj.ConvCSDSurfaceField.Value = optionalText(cfg.CSD_SurfaceMm);   % NaN = blank
obj.setDropIfMember(obj.ConvCSDKSelectDropDown, cfg.CSD_KSelect, "Signals.CSD_KSelect");
obj.setControlValue(obj.ConvCSDKRField, cfg.CSD_KR, "Signals.CSD_KR");
obj.setControlValue(obj.ConvCSDKLambdaField, cfg.CSD_KLambda, "Signals.CSD_KLambda");
obj.ConvCSDKRsField.Value = char(string(cfg.CSD_KRs));
obj.ConvCSDKLambdasField.Value = char(string(cfg.CSD_KLambdas));
obj.setControlValue(obj.ConvCSDKSampleNField, cfg.CSD_KSampleN, "Signals.CSD_KSampleN");
obj.setControlValue(obj.ConvCSDKHField, cfg.CSD_KH, "Signals.CSD_KH");
obj.setControlValue(obj.ConvCSDKNSourcesField, cfg.CSD_KNSources, "Signals.CSD_KNSources");
obj.setDropIfMember(obj.ConvCSDKSrcTypeDropDown, cfg.CSD_KSrcType, "Signals.CSD_KSrcType");
obj.setControlValue(obj.ConvCSDKExtField, cfg.CSD_KExtMm, "Signals.CSD_KExtMm");
obj.setControlValue(obj.ConvMUAFsField, cfg.MUA_Fs, "Signals.MUA_Fs");
obj.setControlValue(obj.ConvMUAIntegrationField, cfg.MUA_IntegrationHz, "Signals.MUA_IntegrationHz");
if isnumeric(cfg.MUA_bpLoHi) && numel(cfg.MUA_bpLoHi) == 2
    obj.setControlValue(obj.ConvMUALoField, cfg.MUA_bpLoHi(1), "Signals.MUA_bpLoHi");
    obj.setControlValue(obj.ConvMUAHiField, cfg.MUA_bpLoHi(2), "Signals.MUA_bpLoHi");
end

obj.ConvSpikeOrigCheckBox.Value = logical(cfg.SPIKE_KeepOriginal);
obj.setControlValue(obj.ConvSpikeFsField, cfg.SPIKE_Fs, "Signals.SPIKE_Fs");
if isnumeric(cfg.SPIKE_bpLoHi) && numel(cfg.SPIKE_bpLoHi) == 2
    obj.setControlValue(obj.ConvSpikeLoField, cfg.SPIKE_bpLoHi(1), "Signals.SPIKE_bpLoHi");
    obj.setControlValue(obj.ConvSpikeHiField, cfg.SPIKE_bpLoHi(2), "Signals.SPIKE_bpLoHi");
end

obj.setDropIfMember(obj.ConvLabelFieldDropDown, cfg.LabelField, "Signals.LabelField");
obj.fillTrialsLines(EphysPipelineConfig.normalizeSection("Signals", cfg));   % line names + polarity
obj.ConvKeepChannelsField.Value = char(string(cfg.KeepChannels));
obj.setDropIfMember(obj.ConvBadModeDropDown, cfg.BadMode, "Signals.BadMode");
obj.setControlValue(obj.ConvBadThresholdField, cfg.BadThreshold, "Signals.BadThreshold");
obj.ConvBadListField.Value = char(string(cfg.BadList));
obj.ConvRemapField.Value   = char(string(cfg.ChannelRemap));

obj.syncConvertEnableStates();
end


function t = optionalText(v)
%optionalText  A setting where NaN means "left to its own default" as the text of its field (blank for NaN).
if isnumeric(v) && isscalar(v) && ~isnan(v)
    t = char(EphysPipelineConfig.numberText(v));
else
    t = '';
end
end
