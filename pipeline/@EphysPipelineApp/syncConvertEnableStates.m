function syncConvertEnableStates(obj)
    % Enable each option only when the signal/mode it belongs to is on (an
    % ICA tick also only while ICA denoising is on: refreshICAPanel calls this).
    % A signal's Overwrite box is live while it is computed, and its settings
    % tab is titled "<TYPE> (off)" while it is not. The summary line under
    % the boxes says what a run computes, replaces and keeps.
    if isempty(obj.ConvLFPCheckBox) || ~isvalid(obj.ConvLFPCheckBox); return; end
    onOff = @(tf) matlab.lang.OnOffSwitchState(logical(tf));
    lfp = obj.ConvLFPCheckBox.Value;
    mua = obj.ConvMUACheckBox.Value;
    spk = obj.ConvSPIKECheckBox.Value;
    aux = obj.ConvAUXCheckBox.Value;
    types = ["LFP" "MUA" "SPIKE" "AUX"];
    on = [lfp mua spk aux];
    owBoxes = [obj.SigOverwriteLFPCheckBox, obj.SigOverwriteMUACheckBox, ...
        obj.SigOverwriteSPIKECheckBox, obj.SigOverwriteAUXCheckBox];
    tabs = [obj.SigLFPTab, obj.SigMUATab, obj.SigSPIKETab, obj.SigAUXTab];
    for k = 1:numel(types)
        owBoxes(k).Enable = onOff(on(k));
        tabs(k).Title = types(k) + ternary(on(k), "", " (off)");
    end
    ow = logical([owBoxes.Value]) & on;
    obj.SigSummaryLabel.Text = summaryText(types, on, ow, obj.ConvSeparateFilesCheckBox.Value);
    obj.SigRefLFPCheckBox.Enable   = onOff(lfp);
    obj.SigRefMUACheckBox.Enable   = onOff(mua);
    obj.SigRefSPIKECheckBox.Enable = onOff(spk);
    % the ICA ticks: while ICA denoising is on (the Artifacts tab's box, else the working config)
    if ~isempty(obj.ICAEnableCheckBox) && isvalid(obj.ICAEnableCheckBox)
        ica = logical(obj.ICAEnableCheckBox.Value);
    else
        ica = obj.Config.ICA.Enabled;
    end
    obj.SigICALFPCheckBox.Enable   = onOff(ica && lfp);
    obj.SigICAMUACheckBox.Enable   = onOff(ica && mua);
    obj.SigICASPIKECheckBox.Enable = onOff(ica && spk);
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
    mode = string(obj.ConvBadModeDropDown.Value);
    obj.ConvBadThresholdField.Enable = onOff(mode == "auto");
    obj.ConvBadListField.Enable = onOff(mode == "manual");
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
