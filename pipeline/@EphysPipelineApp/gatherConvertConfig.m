function cfg = gatherConvertConfig(obj)
%gatherConvertConfig  The Signals tab as the config's Signals section.
%   Channel lists are kept as typed text; EphysPipelineConfig.signalOptions
%   parses them (order-preserving) when a run starts. Surface depth and
%   Above (S/m) are text fields where blank means NaN: text that is not one
%   number ("0,2", "0.2 mm"; DatasetVariables.parseValue) reads as blank,
%   and the field is emptied and the status line says so, so the field never
%   shows a value that is not used.
%
%   See also applyConvertConfig, EphysPipelineConfig.signalOptions.

cfg = obj.Config.Signals;
if isempty(obj.ConvLFPCheckBox) || ~isvalid(obj.ConvLFPCheckBox)
    return   % controls not built yet
end
cfg.Enabled = logical(obj.SigEnableCheckBox.Value);
cfg.ExcludeHandling = string(obj.ConvExcludeHandlingDropDown.Value);

cfg.OutputDir  = strtrim(string(obj.ConvOutputDirField.Value));
cfg.Suffix     = string(obj.ConvSuffixField.Value);
cfg.MatVersion = string(obj.ConvMatVersionDropDown.Value);
cfg.SeparateFiles = logical(obj.ConvSeparateFilesCheckBox.Value);

cfg.LFP   = logical(obj.ConvLFPCheckBox.Value);
cfg.MUA   = logical(obj.ConvMUACheckBox.Value);
cfg.SPIKE = logical(obj.ConvSPIKECheckBox.Value);
cfg.AUX   = logical(obj.ConvAUXCheckBox.Value);
cfg.CSD   = logical(obj.ConvCSDCheckBox.Value);
cfg.LFP_Overwrite   = logical(obj.SigOverwriteLFPCheckBox.Value);
cfg.MUA_Overwrite   = logical(obj.SigOverwriteMUACheckBox.Value);
cfg.SPIKE_Overwrite = logical(obj.SigOverwriteSPIKECheckBox.Value);
cfg.AUX_Overwrite   = logical(obj.SigOverwriteAUXCheckBox.Value);
cfg.CSD_Overwrite   = logical(obj.SigOverwriteCSDCheckBox.Value);
cfg.BlankArtifacts = logical(obj.SigBlankArtifactsCheckBox.Value);
cfg.LFP_Reference   = logical(obj.SigRefLFPCheckBox.Value);
cfg.MUA_Reference   = logical(obj.SigRefMUACheckBox.Value);
cfg.SPIKE_Reference = logical(obj.SigRefSPIKECheckBox.Value);
cfg.CSD_Reference   = logical(obj.SigRefCSDCheckBox.Value);
cfg.LFP_ICA   = logical(obj.SigICALFPCheckBox.Value);
cfg.MUA_ICA   = logical(obj.SigICAMUACheckBox.Value);
cfg.SPIKE_ICA = logical(obj.SigICASPIKECheckBox.Value);
cfg.CSD_ICA   = logical(obj.SigICACSDCheckBox.Value);

cfg.LFP_Fs            = obj.ConvLFPFsField.Value;
cfg.LFP_HighpassOn    = logical(obj.ConvLFPHighpassCheckBox.Value);
cfg.LFP_HighpassHz    = obj.ConvLFPHighpassField.Value;
cfg.LFP_LowpassOn     = logical(obj.ConvLFPLowpassCheckBox.Value);
cfg.LFP_LowpassHz     = obj.ConvLFPLowpassField.Value;
cfg.LFP_NotchOn       = logical(obj.ConvLFPNotchCheckBox.Value);
cfg.LFP_NotchHz       = string(obj.ConvLFPNotchField.Value);
cfg.LFP_NotchBW       = obj.ConvLFPNotchBWField.Value;

cfg.CSD_Fs            = obj.ConvCSDFsField.Value;
cfg.CSD_HighpassOn    = logical(obj.ConvCSDHighpassCheckBox.Value);
cfg.CSD_HighpassHz    = obj.ConvCSDHighpassField.Value;
cfg.CSD_LowpassOn     = logical(obj.ConvCSDLowpassCheckBox.Value);
cfg.CSD_LowpassHz     = obj.ConvCSDLowpassField.Value;
cfg.CSD_NotchOn       = logical(obj.ConvCSDNotchCheckBox.Value);
cfg.CSD_NotchHz       = string(obj.ConvCSDNotchField.Value);
cfg.CSD_NotchBW       = obj.ConvCSDNotchBWField.Value;
cfg.CSD_Method        = string(obj.ConvCSDMethodDropDown.Value);
cfg.CSD_Layout        = string(obj.ConvCSDLayoutDropDown.Value);
cfg.CSD_Columns       = string(obj.ConvCSDColumnsDropDown.Value);
cfg.CSD_Grid          = string(obj.ConvCSDGridDropDown.Value);
cfg.CSD_StepUm        = obj.ConvCSDStepUmField.Value;
cfg.CSD_Cond          = obj.ConvCSDCondField.Value;
cfg.CSD_CondTop       = optionalNumber(obj, obj.ConvCSDCondTopField, "Above (S/m)");   % blank = NaN
cfg.CSD_DiamMm        = obj.ConvCSDDiamField.Value;
cfg.CSD_SmoothMm      = obj.ConvCSDSmoothField.Value;
cfg.CSD_ThreePoint    = logical(obj.ConvCSDThreePointCheckBox.Value);
cfg.CSD_Vaknin        = logical(obj.ConvCSDVakninCheckBox.Value);
cfg.CSD_SurfaceMm     = optionalNumber(obj, obj.ConvCSDSurfaceField, "Surface depth (mm)");   % blank = NaN
cfg.CSD_KSelect       = string(obj.ConvCSDKSelectDropDown.Value);
cfg.CSD_KR            = obj.ConvCSDKRField.Value;
cfg.CSD_KLambda       = obj.ConvCSDKLambdaField.Value;
cfg.CSD_KRs           = string(strtrim(obj.ConvCSDKRsField.Value));
cfg.CSD_KLambdas      = string(strtrim(obj.ConvCSDKLambdasField.Value));
cfg.CSD_KSampleN      = obj.ConvCSDKSampleNField.Value;
cfg.CSD_KH            = obj.ConvCSDKHField.Value;
cfg.CSD_KNSources     = obj.ConvCSDKNSourcesField.Value;
cfg.CSD_KSrcType      = string(obj.ConvCSDKSrcTypeDropDown.Value);
cfg.CSD_KExtMm        = obj.ConvCSDKExtField.Value;

cfg.MUA_Fs            = obj.ConvMUAFsField.Value;
cfg.MUA_IntegrationHz = obj.ConvMUAIntegrationField.Value;
cfg.MUA_bpLoHi        = [obj.ConvMUALoField.Value, obj.ConvMUAHiField.Value];

cfg.SPIKE_KeepOriginal = logical(obj.ConvSpikeOrigCheckBox.Value);
cfg.SPIKE_Fs           = obj.ConvSpikeFsField.Value;
cfg.SPIKE_bpLoHi       = [obj.ConvSpikeLoField.Value, obj.ConvSpikeHiField.Value];

cfg.LabelField   = string(obj.ConvLabelFieldDropDown.Value);
% Digital-line names and polarity are edited in the Trials tab's lines
% table; entries for lines not listed there (another dataset's lines) are kept.
% The table shows the names under the working config's label field, so a
% name is a rename when it differs from the line's default name under that
% label field (a new label field refills the table: onConvertControlsChanged).
L = obj.TrialsLinesTable.Data;
cfg.LineNames = obj.Config.Signals.LineNames;
if istable(L) && height(L) > 0
    shown = string(L.Name);
    cfg.InvertedLines = reshape(unique([setdiff(obj.Config.Signals.InvertedLines, shown, 'stable'), ...
        reshape(shown(logical(L.Inverted)), 1, [])], 'stable'), 1, []);
    if ~isempty(obj.TrialsEvents)
        E = EphysDataset.relabelEvents(obj.TrialsEvents, obj.Config.Signals.LabelField, string.empty(1, 0));
        natives = string(L.Native);
        [kept, ~] = EphysDataset.parseLineNames(cfg.LineNames);
        others = cfg.LineNames(~ismember(lower(kept), lower(natives)));
        renamed = false(numel(natives), 1);
        for k = 1:numel(natives)
            j = find(E.digInNativeNames == natives(k), 1);
            renamed(k) = ~isempty(j) && shown(k) ~= E.digInDefaultNames(j);
        end
        cfg.LineNames = [reshape(others, 1, []), reshape(natives(renamed) + "=" + shown(renamed), 1, [])];
    end
else
    cfg.InvertedLines = obj.Config.Signals.InvertedLines;
end
cfg.KeepChannels = string(obj.ConvKeepChannelsField.Value);
cfg.BadMode      = string(obj.ConvBadModeDropDown.Value);
cfg.BadThreshold = obj.ConvBadThresholdField.Value;
cfg.BadList      = string(obj.ConvBadListField.Value);
cfg.ChannelRemap = string(obj.ConvRemapField.Value);
end


function v = optionalNumber(obj, field, name)
%optionalNumber  A number typed in FIELD, where blank means NaN (the setting is left to its own default).
%   Text that is not one number, a comma included (str2double would read
%   "0,2" as 2), reads as blank: FIELD is emptied and the status line quotes
%   what was typed. NAME is the field's label.
[v, ok, why] = DatasetVariables.parseValue(field.Value, "number");
if ok && ~isempty(v)
    return
end
v = NaN;
if ~ok
    field.Value = '';
    obj.setStatus("Signals, CSD, " + name + ": " + why + " The field is left blank (" + ...
        string(field.Placeholder) + ").", "Type the value again, or leave it blank.");
end
end
