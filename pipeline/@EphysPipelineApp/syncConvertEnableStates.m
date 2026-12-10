function syncConvertEnableStates(obj)
    % Enable each option only when the signal/mode it belongs to is on (an
    % ICA tick also only while ICA denoising is on: refreshICAPanel calls this).
    % A signal's Overwrite box is live while it is computed, and its settings
    % tab is titled "<TYPE> (off)" while it is not. The CSD tab's estimate
    % settings are live for the method that uses them (CSD_Method, _Layout,
    % _Columns, _Grid, _KSelect). The summary line under the boxes says what a
    % run computes, replaces and keeps.
    if isempty(obj.ConvLFPCheckBox) || ~isvalid(obj.ConvLFPCheckBox); return; end
    onOff = @(tf) matlab.lang.OnOffSwitchState(logical(tf));
    lfp = obj.ConvLFPCheckBox.Value;
    mua = obj.ConvMUACheckBox.Value;
    spk = obj.ConvSPIKECheckBox.Value;
    aux = obj.ConvAUXCheckBox.Value;
    csd = obj.ConvCSDCheckBox.Value;
    types = ["LFP" "MUA" "SPIKE" "AUX" "CSD"];
    on = [lfp mua spk aux csd];
    owBoxes = [obj.SigOverwriteLFPCheckBox, obj.SigOverwriteMUACheckBox, ...
        obj.SigOverwriteSPIKECheckBox, obj.SigOverwriteAUXCheckBox, obj.SigOverwriteCSDCheckBox];
    tabs = [obj.SigLFPTab, obj.SigMUATab, obj.SigSPIKETab, obj.SigAUXTab, obj.SigCSDTab];
    for k = 1:numel(types)
        owBoxes(k).Enable = onOff(on(k));
        tabs(k).Title = types(k) + ternary(on(k), "", " (off)");
    end
    ow = logical([owBoxes.Value]) & on;
    obj.SigSummaryLabel.Text = summaryText(types, on, ow, obj.ConvSeparateFilesCheckBox.Value);
    obj.SigRefLFPCheckBox.Enable   = onOff(lfp);
    obj.SigRefMUACheckBox.Enable   = onOff(mua);
    obj.SigRefSPIKECheckBox.Enable = onOff(spk);
    obj.SigRefCSDCheckBox.Enable   = onOff(csd);
    % the ICA ticks: while ICA denoising is on (the Artifacts tab's box, else the working config)
    if ~isempty(obj.ICAEnableCheckBox) && isvalid(obj.ICAEnableCheckBox)
        ica = logical(obj.ICAEnableCheckBox.Value);
    else
        ica = obj.Config.ICA.Enabled;
    end
    obj.SigICALFPCheckBox.Enable   = onOff(ica && lfp);
    obj.SigICAMUACheckBox.Enable   = onOff(ica && mua);
    obj.SigICASPIKECheckBox.Enable = onOff(ica && spk);
    obj.SigICACSDCheckBox.Enable   = onOff(ica && csd);
    obj.ConvLFPFsField.Enable = onOff(lfp);
    set([obj.ConvLFPHighpassCheckBox, obj.ConvLFPLowpassCheckBox, ...
        obj.ConvLFPNotchCheckBox], 'Enable', onOff(lfp));
    obj.ConvLFPHighpassField.Enable = onOff(lfp && obj.ConvLFPHighpassCheckBox.Value);
    obj.ConvLFPLowpassField.Enable  = onOff(lfp && obj.ConvLFPLowpassCheckBox.Value);
    set([obj.ConvLFPNotchField, obj.ConvLFPNotchBWField], ...
        'Enable', onOff(lfp && obj.ConvLFPNotchCheckBox.Value));
    set([obj.ConvMUAFsField, obj.ConvMUAIntegrationField, ...
        obj.ConvMUALoField, obj.ConvMUAHiField], 'Enable', onOff(mua));
    obj.ConvSpikeOrigCheckBox.Enable = onOff(spk);
    obj.ConvSpikeFsField.Enable = onOff(spk && ~obj.ConvSpikeOrigCheckBox.Value);
    set([obj.ConvSpikeLoField, obj.ConvSpikeHiField], 'Enable', onOff(spk));
    syncCSDEnableStates(obj, csd, onOff);
    mode = string(obj.ConvBadModeDropDown.Value);
    obj.ConvBadThresholdField.Enable = onOff(mode == "auto");
    obj.ConvBadListField.Enable = onOff(mode == "manual");
end


function syncCSDEnableStates(obj, csd, onOff)
%syncCSDEnableStates  The CSD tab's controls: live while the CSD is computed, and
%   each estimate setting only for the method that uses it. The iCSD
%   settings are off for kCSD and the kCSD ones for iCSD; the layout is
%   kCSD's alone, and the columns of a shank matter for a depth profile.
method = string(obj.ConvCSDMethodDropDown.Value);
kcsd = method == "kcsd";
icsd = ~kcsd;
layout1d = ~kcsd || string(obj.ConvCSDLayoutDropDown.Value) == "1d";
fixed = string(obj.ConvCSDKSelectDropDown.Value) == "fixed";
stepGrid = string(obj.ConvCSDGridDropDown.Value) == "step";

obj.ConvCSDFsField.Enable = onOff(csd);
set([obj.ConvCSDHighpassCheckBox, obj.ConvCSDLowpassCheckBox, obj.ConvCSDNotchCheckBox], 'Enable', onOff(csd));
obj.ConvCSDHighpassField.Enable = onOff(csd && obj.ConvCSDHighpassCheckBox.Value);
obj.ConvCSDLowpassField.Enable  = onOff(csd && obj.ConvCSDLowpassCheckBox.Value);
set([obj.ConvCSDNotchField, obj.ConvCSDNotchBWField], 'Enable', onOff(csd && obj.ConvCSDNotchCheckBox.Value));

set([obj.ConvCSDMethodDropDown, obj.ConvCSDGridDropDown, obj.ConvCSDCondField], 'Enable', onOff(csd));
obj.ConvCSDLayoutDropDown.Enable  = onOff(csd && kcsd);
obj.ConvCSDColumnsDropDown.Enable = onOff(csd && layout1d);
obj.ConvCSDStepUmField.Enable     = onOff(csd && stepGrid);

obj.ConvCSDCondTopField.Enable     = onOff(csd && icsd);
obj.ConvCSDSurfaceField.Enable     = onOff(csd && icsd);
obj.ConvCSDDiamField.Enable        = onOff(csd && icsd && ismember(method, ["spline" "delta" "step"]));
obj.ConvCSDSmoothField.Enable      = onOff(csd && icsd && ismember(method, ["spline" "step"]));
obj.ConvCSDThreePointCheckBox.Enable = onOff(csd && icsd && ismember(method, ["delta" "standard"]));
obj.ConvCSDVakninCheckBox.Enable   = onOff(csd && icsd && method == "standard");

set([obj.ConvCSDKSelectDropDown, obj.ConvCSDKHField, obj.ConvCSDKNSourcesField, ...
    obj.ConvCSDKSrcTypeDropDown, obj.ConvCSDKFolderField, obj.ConvCSDKBrowseFolderButton, ...
    obj.ConvCSDKPythonField, obj.ConvCSDKBrowsePythonButton], 'Enable', onOff(csd && kcsd));
set([obj.ConvCSDKRField, obj.ConvCSDKLambdaField], 'Enable', onOff(csd && kcsd && fixed));
set([obj.ConvCSDKRsField, obj.ConvCSDKLambdasField, obj.ConvCSDKSampleNField], ...
    'Enable', onOff(csd && kcsd && ~fixed));
obj.ConvCSDKExtField.Enable = onOff(csd && kcsd && stepGrid);
end


function s = summaryText(types, on, ow, separate)
%summaryText  "Computes LFP, MUA. Existing files: LFP replaced, MUA kept."
if ~any(on)
    s = "Computes nothing: tick at least one signal.";
    return
end
s = "Computes " + strjoin(types(on), ", ") + ". ";
if ~separate
    if any(ow)
        s = s + "An existing file (one for all signals) is replaced.";
    else
        s = s + "An existing file (one for all signals) is kept.";
    end
    return
end
if all(ow(on))
    s = s + "Existing files are replaced.";
elseif ~any(ow)
    s = s + "Existing files are kept; missing ones are written.";
else
    s = s + "Existing files: " + strjoin(types(ow), ", ") + " replaced; " + ...
        strjoin(types(on & ~ow), ", ") + " kept.";
end
end


function v = ternary(tf, a, b)
if tf; v = string(a); else; v = string(b); end
end
