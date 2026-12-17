function refreshLineNoisePanel(obj)
%refreshLineNoisePanel  The Artifacts tab's Line noise settings tab for the active dataset.
%   Every control but Remove line noise is live only while it is ticked,
%   and the settings are shown only then (they take no room while it is
%   off); Max deviation only while the frequency is not fixed, Smoothing
%   only while it is tracked per window, Min SNR only for the hard gate.
%   The line below says what the active dataset's reads remove (the
%   frequencies, and the window removeLineNoise uses), or, in red, what a
%   run would stop on: a setting out of range (EphysDataset.
%   lineNoiseProblem) or one the dataset's sample rate cannot take (a
%   harmonic not below half of it: removeLineNoise checks the settings
%   alone, reading nothing).
%
%   Called from refreshReferencePanel, so wherever the reference panel is
%   refreshed (a dataset chosen, a config applied, a control changed, a
%   run ended), and from applyLineNoiseSection. On its way out it signs the
%   settings tabs again (syncArtSettingsTabs): the line in red signs the
%   Line noise tab, which may not be shown.
%
%   See also buildArtifactsTab, gatherLineNoiseSection, applyLineNoiseSection.
if isempty(obj.LineNoiseEnableCheckBox) || ~isvalid(obj.LineNoiseEnableCheckBox); return; end
signTab = onCleanup(@() obj.syncArtSettingsTabs());   % the status line in red signs the Line noise tab
onOff = @(tf) matlab.lang.OnOffSwitchState(logical(tf));
on = logical(obj.LineNoiseEnableCheckBox.Value);
tracking = string(obj.LineNoiseTrackingDropDown.Value);
set([obj.LineNoiseHzField, obj.LineNoiseHarmonicsField, obj.LineNoiseWindowField, ...
    obj.LineNoiseTrackingDropDown, obj.LineNoisePerChannelCheckBox, obj.LineNoiseGateDropDown], 'Enable', onOff(on));
obj.LineNoiseMaxDevField.Enable = onOff(on && tracking ~= "fixed");
obj.LineNoiseSmoothField.Enable = onOff(on && tracking == "window");
obj.LineNoiseMinSNRField.Enable = onOff(on && string(obj.LineNoiseGateDropDown.Value) == "hard");
sg = obj.LineNoiseHzField.Parent;   % the settings' grid takes no room while it is off
sg.Visible = onOff(on);
sg.Parent.RowHeight{sg.Layout.Row} = 0;
if on
    sg.Parent.RowHeight{sg.Layout.Row} = 'fit';
end

L = obj.LineNoiseStatusLabel;
L.FontColor = [0.4 0.4 0.4];
if ~on
    L.Text = "Off: no line noise is removed.";
    return
end
c = obj.gatherLineNoiseSection();
msg = EphysDataset.lineNoiseProblem(c);
if msg ~= ""
    L.Text = "A run would stop: " + msg;
    L.FontColor = [0.75 0.1 0.1];
    return
end
c = EphysDataset.normalizeLineNoise(c);
freqs = join(compose("%g", c.Hz * unique(c.Harmonics)), ", ");
d = obj.currentDataset();
if isempty(d) || ~isfinite(d.Fs)
    L.Text = "Removes " + freqs + " Hz from every read.";
    return
end
args = EphysDataset.lineNoiseArgs(c);
try
    [~, info] = removeLineNoise(zeros(0, 1), 'Fs', d.Fs, args{:});
catch ME
    L.Text = d.Name + ": a run would stop: " + string(ME.message);
    L.FontColor = [0.75 0.1 0.1];
    return
end
L.Text = sprintf("%s: removes %s Hz from every read, in %g s windows.", d.Name, freqs, info.WindowSec);
end
