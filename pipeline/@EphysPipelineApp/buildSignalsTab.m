function buildSignalsTab(obj)
%buildSignalsTab  Signals step: derived LFP / MUA / SPIKE / AUX -> .mat (toMat).
%   Edits the config's Signals section (gatherConvertConfig /
%   applyConvertConfig): every EphysDataset.deriveSignals option plus where
%   and how the results are saved, how manifest channel exclusions are
%   handled and whether the behavior data is attached. The right panel
%   previews the step's plan for the selected datasets and runs it.
%
%   The left panel keeps what decides the step in view above its settings
%   tabs: the step's switch, which signals are computed and, for each, whether
%   an existing file of it is replaced (Signals.<TYPE>_Overwrite). Below them
%   each signal type has its own tab (its reference and ICA ticks with its
%   own settings; a tab's title says "(off)" while its signal is not
%   computed: syncConvertEnableStates), then the settings every signal
%   shares (channels, the artifact periods) and the output files.

g = uigridlayout(obj.TabSignals, [1 2]);
g.ColumnWidth = {560, '1x'};
g.Padding     = [10 10 10 10];

opt = uipanel(g, "Title", "Signal options (config: Signals; EphysDataset.deriveSignals / toMat)");
opt.Layout.Column = 1;
og = uigridlayout(opt, [2 1]);
og.RowHeight = {'fit', '1x'};
og.Padding = [8 8 8 8];
og.RowSpacing = 8;

changed = @(~,~) obj.onConvertControlsChanged();

% =================== always in view: the step, what it computes, what it replaces ===================
hg = uigridlayout(og, [4 5]);
hg.Layout.Row = 1;
hg.Padding = [0 0 0 0];
hg.RowSpacing = 4;
hg.RowHeight = {26, 24, 24, 'fit'};
hg.ColumnWidth = {130, '1x', '1x', '1x', '1.6x'};

obj.SigEnableCheckBox = uicheckbox(hg, "Text", "Enable the Signals step", "FontWeight", "bold", ...
    "Value", false, "ValueChangedFcn", changed);
obj.SigEnableCheckBox.Layout.Row = 1; obj.SigEnableCheckBox.Layout.Column = [1 3];
obj.ConvResetButton = uibutton(hg, "Text", "Reset to defaults", "Icon", buttonIcon("reset"), ...
    "Tooltip", "Every Signals setting back to its default (the step's switch stays as it is).", ...
    "ButtonPushedFcn", @(~,~) obj.onResetConvertConfig());
obj.ConvResetButton.Layout.Row = 1; obj.ConvResetButton.Layout.Column = [4 5];

l = uilabel(hg, "Text", "Compute:", "FontWeight", "bold");
l.Layout.Row = 2; l.Layout.Column = 1;
l.Tooltip = "Which signals the step derives (dataTypeOut). Each has its own tab below.";
obj.ConvLFPCheckBox = uicheckbox(hg, "Text", "LFP", "Value", true, ...
    "Tooltip", "LFP: amplifier data resampled to LFP_Fs, then the optional zero-phase filters (the LFP tab).", ...
    "ValueChangedFcn", changed);
obj.ConvLFPCheckBox.Layout.Row = 2; obj.ConvLFPCheckBox.Layout.Column = 2;
obj.ConvMUACheckBox = uicheckbox(hg, "Text", "MUA", "Value", false, ...
    "Tooltip", "MUA (Lakatos et al. 2005): bandpass, rectify and low-pass at the integration frequency, all zero-phase at the original rate, then resample to MUA_Fs (the MUA tab).", ...
    "ValueChangedFcn", changed);
obj.ConvMUACheckBox.Layout.Row = 2; obj.ConvMUACheckBox.Layout.Column = 3;
obj.ConvSPIKECheckBox = uicheckbox(hg, "Text", "SPIKE", "Value", false, ...
    "Tooltip", "SPIKE: optional resample to SPIKE_Fs, then zero-phase bandpass (the SPIKE tab).", ...
    "ValueChangedFcn", changed);
obj.ConvSPIKECheckBox.Layout.Row = 2; obj.ConvSPIKECheckBox.Layout.Column = 4;
obj.ConvAUXCheckBox = uicheckbox(hg, "Text", "AUX (accelerometer)", "Value", false, ...
    "Tooltip", "AUX: the headstage auxiliary (accelerometer) inputs, unprocessed, in volts at their own rate. Skipped for recordings without them.", ...
    "ValueChangedFcn", changed);
obj.ConvAUXCheckBox.Layout.Row = 2; obj.ConvAUXCheckBox.Layout.Column = 5;

owTip = "Replace the file of this signal when it already exists (Signals.<TYPE>_Overwrite). Off: an " + ...
    "existing file is kept, and only the missing files are written (every computed signal is still " + ...
    "derived, so a file written is the one a full run writes). OverwriteStale (config) also replaces a " + ...
    "file made with other options. With one file for every signal (Output tab), the file is replaced " + ...
    "when any computed signal's box is ticked. Live only while its signal is computed.";
l = uilabel(hg, "Text", "Overwrite existing:", "FontWeight", "bold", "Tooltip", owTip);
l.Layout.Row = 3; l.Layout.Column = 1;
obj.SigOverwriteLFPCheckBox = uicheckbox(hg, "Text", "LFP", "Value", false, ...
    "Tooltip", "LFP_Overwrite: " + owTip, "ValueChangedFcn", changed);
obj.SigOverwriteLFPCheckBox.Layout.Row = 3; obj.SigOverwriteLFPCheckBox.Layout.Column = 2;
obj.SigOverwriteMUACheckBox = uicheckbox(hg, "Text", "MUA", "Value", false, ...
    "Tooltip", "MUA_Overwrite: " + owTip, "ValueChangedFcn", changed);
obj.SigOverwriteMUACheckBox.Layout.Row = 3; obj.SigOverwriteMUACheckBox.Layout.Column = 3;
obj.SigOverwriteSPIKECheckBox = uicheckbox(hg, "Text", "SPIKE", "Value", false, ...
    "Tooltip", "SPIKE_Overwrite: " + owTip, "ValueChangedFcn", changed);
obj.SigOverwriteSPIKECheckBox.Layout.Row = 3; obj.SigOverwriteSPIKECheckBox.Layout.Column = 4;
obj.SigOverwriteAUXCheckBox = uicheckbox(hg, "Text", "AUX", "Value", false, ...
    "Tooltip", "AUX_Overwrite: " + owTip + " A recording found without aux inputs is looked at again.", ...
    "ValueChangedFcn", changed);
obj.SigOverwriteAUXCheckBox.Layout.Row = 3; obj.SigOverwriteAUXCheckBox.Layout.Column = 5;

obj.SigSummaryLabel = uilabel(hg, "Text", "", "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.SigSummaryLabel.Layout.Row = 4; obj.SigSummaryLabel.Layout.Column = [1 5];

% =================== the settings: a tab per signal type, then what they share ===================
obj.SigSettingsTabs = uitabgroup(og);
obj.SigSettingsTabs.Layout.Row = 2;

% --- LFP ---
[obj.SigLFPTab, cg] = settingsTab(obj.SigSettingsTabs, "LFP", "lfp", 8);
r = describe(cg, 1, "The local field potential: the amplifier data resampled to LFP_Fs, " + ...
    "then the optional zero-phase filters below.");
[obj.SigRefLFPCheckBox, obj.SigICALFPCheckBox, r] = beforeDeriving(cg, r, "LFP", false, changed);
r = sep(cg, "Rate and filters", r);
lab(cg, "LFP_Fs (Hz):", r);
obj.ConvLFPFsField = numField(cg, 1000, "Target LFP sampling rate (resample).", changed);
obj.ConvLFPFsField.Layout.Row = r; obj.ConvLFPFsField.Layout.Column = 2;
r = r + 1;
obj.ConvLFPHighpassCheckBox = uicheckbox(cg, "Text", "High-pass (Hz):", "Value", false, ...
    "Tooltip", "LFP_bpLoHi(1): 4th-order Butterworth high-pass, zero-phase, designed at LFP_Fs.", ...
    "ValueChangedFcn", changed);
obj.ConvLFPHighpassCheckBox.Layout.Row = r; obj.ConvLFPHighpassCheckBox.Layout.Column = 1;
obj.ConvLFPHighpassField = numField(cg, 1, "High-pass cut-off (Hz); below LFP_Fs / 2 and the low-pass cut-off.", changed);
obj.ConvLFPHighpassField.Layout.Row = r; obj.ConvLFPHighpassField.Layout.Column = 2;
obj.ConvLFPLowpassCheckBox = uicheckbox(cg, "Text", "Low-pass (Hz):", "Value", false, ...
    "Tooltip", "LFP_bpLoHi(2): 4th-order Butterworth low-pass, zero-phase, designed at LFP_Fs.", ...
    "ValueChangedFcn", changed);
obj.ConvLFPLowpassCheckBox.Layout.Row = r; obj.ConvLFPLowpassCheckBox.Layout.Column = 3;
obj.ConvLFPLowpassField = numField(cg, 300, "Low-pass cut-off (Hz); below LFP_Fs / 2.", changed);
obj.ConvLFPLowpassField.Layout.Row = r; obj.ConvLFPLowpassField.Layout.Column = [4 5];
r = r + 1;
obj.ConvLFPNotchCheckBox = uicheckbox(cg, "Text", "Notch (Hz):", "Value", false, ...
    "Tooltip", "LFP_NotchHz: zero-phase band-stop at each listed frequency, e.g. 60, 120, 180.", ...
    "ValueChangedFcn", changed);
obj.ConvLFPNotchCheckBox.Layout.Row = r; obj.ConvLFPNotchCheckBox.Layout.Column = 1;
obj.ConvLFPNotchField = uieditfield(cg, "text", "Value", "60", ...
    "Placeholder", "e.g. 60, 120, 180", "ValueChangedFcn", changed);
obj.ConvLFPNotchField.Layout.Row = r; obj.ConvLFPNotchField.Layout.Column = 2;
l = lab(cg, "Notch width (Hz):", r); l.Layout.Column = 3;
obj.ConvLFPNotchBWField = numField(cg, 2, "LFP_NotchBW: each notch removes f +/- width/2.", changed);
obj.ConvLFPNotchBWField.Layout.Row = r; obj.ConvLFPNotchBWField.Layout.Column = [4 5];

% --- MUA ---
[obj.SigMUATab, cg] = settingsTab(obj.SigSettingsTabs, "MUA", "mua", 7);
r = describe(cg, 1, "The multi-unit activity envelope (Lakatos et al. 2005): bandpass, rectify and " + ...
    "low-pass at the integration frequency, all zero-phase at the original rate, then resample to MUA_Fs.");
[obj.SigRefMUACheckBox, obj.SigICAMUACheckBox, r] = beforeDeriving(cg, r, "MUA", true, changed);
r = sep(cg, "Rate and band", r);
lab(cg, "MUA_Fs (Hz):", r);
obj.ConvMUAFsField = numField(cg, 2000, "Sampling rate of the MUA envelope.", changed);
obj.ConvMUAFsField.Layout.Row = r; obj.ConvMUAFsField.Layout.Column = 2;
l = lab(cg, "Integration (Hz):", r); l.Layout.Column = 3;
obj.ConvMUAIntegrationField = numField(cg, 1000, ...
    "MUA_IntegrationHz: cutoff of the zero-phase 4th-order Butterworth low-pass applied to the rectified MUA; at most MUA_Fs / 2.", changed);
obj.ConvMUAIntegrationField.Layout.Row = r; obj.ConvMUAIntegrationField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Bandpass low (Hz):", r);
obj.ConvMUALoField = numField(cg, 300, "MUA_bpLoHi(1)", changed);
obj.ConvMUALoField.Layout.Row = r; obj.ConvMUALoField.Layout.Column = 2;
l = lab(cg, "Bandpass high (Hz):", r); l.Layout.Column = 3;
obj.ConvMUAHiField = numField(cg, 5000, "MUA_bpLoHi(2): below half the amplifier rate.", changed);
obj.ConvMUAHiField.Layout.Row = r; obj.ConvMUAHiField.Layout.Column = [4 5];

% --- SPIKE ---
[obj.SigSPIKETab, cg] = settingsTab(obj.SigSettingsTabs, "SPIKE", "spike", 7);
r = describe(cg, 1, "The spike band: an optional resample to SPIKE_Fs, then a zero-phase bandpass.");
[obj.SigRefSPIKECheckBox, obj.SigICASPIKECheckBox, r] = beforeDeriving(cg, r, "SPIKE", true, changed);
r = sep(cg, "Rate and band", r);
obj.ConvSpikeOrigCheckBox = uicheckbox(cg, "Text", "Keep original rate (SPIKE_Fs = Inf)", ...
    "Value", true, "ValueChangedFcn", changed);
obj.ConvSpikeOrigCheckBox.Layout.Row = r; obj.ConvSpikeOrigCheckBox.Layout.Column = [1 2];
l = lab(cg, "SPIKE_Fs (Hz):", r); l.Layout.Column = 3;
obj.ConvSpikeFsField = numField(cg, 20000, "Target spike-band rate (when 'Keep original rate' is off).", changed);
obj.ConvSpikeFsField.Layout.Row = r; obj.ConvSpikeFsField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Bandpass low (Hz):", r);
obj.ConvSpikeLoField = numField(cg, 300, "SPIKE_bpLoHi(1)", changed);
obj.ConvSpikeLoField.Layout.Row = r; obj.ConvSpikeLoField.Layout.Column = 2;
l = lab(cg, "Bandpass high (Hz):", r); l.Layout.Column = 3;
obj.ConvSpikeHiField = numField(cg, 5000, "SPIKE_bpLoHi(2): below SPIKE_Fs / 2.", changed);
obj.ConvSpikeHiField.Layout.Row = r; obj.ConvSpikeHiField.Layout.Column = [4 5];

% --- AUX ---
[obj.SigAUXTab, cg] = settingsTab(obj.SigSettingsTabs, "AUX", "aux", 2);
describe(cg, 1, "The headstage's auxiliary (accelerometer) inputs, as recorded: unprocessed, in volts at " + ...
    "their own rate. AUX has no settings: the common reference, ICA denoising and the erasing of the " + ...
    "artifact periods leave it as it is. A recording without aux inputs gets no AUX file; the plan then " + ...
    "says ""skip: no aux inputs recorded"" until AUX's Overwrite asks to look again.");
cg.RowHeight{1} = 80;

% --- Channels & artifacts: what every signal shares ---
[~, cg] = settingsTab(obj.SigSettingsTabs, "Channels & artifacts", "channels", 9);
r = 1;
obj.SigBlankArtifactsCheckBox = uicheckbox(cg, "Text", ...
    "Erase the artifact periods first (a line across each), and record them in every file", "Value", true, ...
    "Tooltip", "BlankArtifacts: before LFP / MUA / SPIKE are derived, the dataset's artifact periods " + ...
        "(the manual ones, plus the automatic detection when the Artifacts tab's ""Erase in the signals"" " + ...
        "is on) become a straight line between the levels on either side, so no filter or resampler " + ...
        "spreads an artifact into the samples around it. The periods are stored in every file " + ...
        "(info.artifacts); the analysis and Export's epochs (Artifact periods: drop) leave out the epochs that touch one. " + ...
        "AUX is not changed.", ...
    "ValueChangedFcn", changed);
obj.SigBlankArtifactsCheckBox.Layout.Row = r; obj.SigBlankArtifactsCheckBox.Layout.Column = [1 5];

r = sep(cg, "Channels", r + 1);
lab(cg, "Label field:", r);
obj.ConvLabelFieldDropDown = uidropdown(cg, ...
    "Items", {'custom name', 'native name'}, "ItemsData", {'custom', 'native'}, ...
    "Value", 'custom', ...
    "Tooltip", ["LabelField: which name labels the channels (info.labels), aux inputs and digital lines." ...
        "Digital lines renamed on the Trials tab (Signals.LineNames) keep their given names."], ...
    "ValueChangedFcn", changed);
obj.ConvLabelFieldDropDown.Layout.Row = r; obj.ConvLabelFieldDropDown.Layout.Column = 2;
l = lab(cg, "Manifest exclusions:", r); l.Layout.Column = 3;
l.Tooltip = "How each dataset's excluded channels (Probe tab / manifest) are treated here.";
obj.ConvExcludeHandlingDropDown = uidropdown(cg, ...
    "Items", {'ignore', 'drop', 'interpolate'}, "ItemsData", {'none', 'drop', 'interpolate'}, ...
    "Value", 'none', "Tooltip", "ExcludeHandling: ignore | drop the channels | interpolate them as bad channels.", ...
    "ValueChangedFcn", changed);
obj.ConvExcludeHandlingDropDown.Layout.Row = r; obj.ConvExcludeHandlingDropDown.Layout.Column = [4 5];

r = r + 1;
lab(cg, "Keep amp channels:", r);
obj.ConvKeepChannelsField = uieditfield(cg, "text", ...
    "Placeholder", "blank = all (e.g. 1-32, 40)", "Tooltip", ...
    "keepAmpChannels: 1-based channels to load, in the order given. Blank = all.", ...
    "ValueChangedFcn", changed);
obj.ConvKeepChannelsField.Layout.Row = r; obj.ConvKeepChannelsField.Layout.Column = [2 5];

r = r + 1;
lab(cg, "Bad channels:", r);
obj.ConvBadModeDropDown = uidropdown(cg, ...
    "Items", {'None', 'Manual list (below)', 'Auto: |zscore(RMS of LFP)| > threshold'}, ...
    "ItemsData", {'none', 'manual', 'auto'}, "Value", 'none', ...
    "Tooltip", "badChannels: channels replaced by interpolation from the probe geometry " + ...
        "(the 4 nearest good sites on the same shank; neighboring columns when there is no probe layout). " + ...
        "Auto needs the LFP computed.", ...
    "ValueChangedFcn", changed);
obj.ConvBadModeDropDown.Layout.Row = r; obj.ConvBadModeDropDown.Layout.Column = [2 5];

r = r + 1;
lab(cg, "Auto threshold:", r);
obj.ConvBadThresholdField = numField(cg, 3, "Auto mode: |zscore(RMS of LFP)| above this value.", changed);
obj.ConvBadThresholdField.Layout.Row = r; obj.ConvBadThresholdField.Layout.Column = 2;

r = r + 1;
lab(cg, "Bad channel list:", r);
obj.ConvBadListField = uieditfield(cg, "text", "Placeholder", "e.g. 3, 17-18", ...
    "Tooltip", "Manual mode: 1-based recording channels, like Keep amp channels; channels not kept are ignored.", ...
    "ValueChangedFcn", changed);
obj.ConvBadListField.Layout.Row = r; obj.ConvBadListField.Layout.Column = [2 5];

r = r + 1;
lab(cg, "Channel remap:", r);
obj.ConvRemapField = uieditfield(cg, "text", "Placeholder", "blank = none (e.g. 32-1)", ...
    "Tooltip", "channelRemap: final column order applied after processing (1-based, into the kept channels).", ...
    "ValueChangedFcn", changed);
obj.ConvRemapField.Layout.Row = r; obj.ConvRemapField.Layout.Column = [2 5];

r = r + 1;
note = uilabel(cg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Order: ICA denoising (the signals ticked for it on their tabs, while it is on) -> keep channels -> common reference, CAR / CMR (the signals ticked for it on their tabs; taken over every channel) -> erase artifact periods -> LFP (resample, then filters) / MUA / SPIKE -> interpolate bad channels -> remap. Lists accept 1-based indices and ranges (1-16, 20, 32-17); order is kept.");
note.Layout.Row = r; note.Layout.Column = [1 5];
cg.RowHeight{r} = 70;

% --- Output ---
[~, cg] = settingsTab(obj.SigSettingsTabs, "Output", "output", 3);
r = 1;
l = lab(cg, "Output folder:", r);
l.Tooltip = "Folder for the .mat files. Blank = each dataset's output folder (<output root>/<Name>, or the recording folder).";
obj.ConvOutputDirField = uieditfield(cg, "text", ...
    "Placeholder", "blank = each dataset's output folder", ...
    "ValueChangedFcn", changed);
obj.ConvOutputDirField.Layout.Row = r; obj.ConvOutputDirField.Layout.Column = [2 4];
obj.ConvBrowseOutputButton = uibutton(cg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the output folder for the .mat files.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseConvertOutput());
obj.ConvBrowseOutputButton.Layout.Row = r; obj.ConvBrowseOutputButton.Layout.Column = 5;

r = r + 1;
lab(cg, "File suffix:", r);
obj.ConvSuffixField = uieditfield(cg, "text", "Value", "_extract", ...
    "Tooltip", "Output file name is <dataset name><suffix>.mat, or <dataset name><suffix>_<LFP|MUA|SPIKE|AUX>.mat with one file per signal type.", ...
    "ValueChangedFcn", changed);
obj.ConvSuffixField.Layout.Row = r; obj.ConvSuffixField.Layout.Column = 2;
l = lab(cg, "MAT version:", r); l.Layout.Column = 3;
obj.ConvMatVersionDropDown = uidropdown(cg, ...
    "Items", {'-v7.3 (any size)', '-v7 (< 2 GB per variable)'}, ...
    "ItemsData", {'-v7.3', '-v7'}, "Value", '-v7.3', ...
    "ValueChangedFcn", changed);
obj.ConvMatVersionDropDown.Layout.Row = r; obj.ConvMatVersionDropDown.Layout.Column = [4 5];

r = r + 1;
obj.ConvSeparateFilesCheckBox = uicheckbox(cg, "Text", "Save one file per signal type (<name><suffix>_LFP.mat, _MUA.mat, _SPIKE.mat, _AUX.mat)", ...
    "Value", true, "Tooltip", ...
    "SeparateFiles: each file holds Y / info for its signal only, plus events and conversion, and each signal's " + ...
    "Overwrite decides its own file. Off = one file with every signal, replaced when any computed signal's Overwrite is ticked.", ...
    "ValueChangedFcn", changed);
obj.ConvSeparateFilesCheckBox.Layout.Row = r; obj.ConvSeparateFilesCheckBox.Layout.Column = [1 5];

obj.SigSettingsTabs.SelectedTab = obj.SigLFPTab;

% =================== right: plan preview + run ===================
% The last row is the step's own, laid out as on every step tab: Run this
% step (150 px) at the left of a 30 px row, Refresh plan (130 px) beside it.
runPanel = uipanel(g, "Title", "This step for the selected datasets");
runPanel.Layout.Column = 2;
rg = uigridlayout(runPanel, [3 3]);
rg.RowHeight   = {'fit', '1x', 30};
rg.ColumnWidth = {150, 130, '1x'};
hint = uilabel(rg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Datasets ticked on the Project tab (none ticked = all). Each dataset reads its own recording through its reader, so every supported layout works. Progress shows on the Run tab.");
hint.Layout.Row = 1; hint.Layout.Column = [1 3];
obj.ConvTargetsTable = uitable(rg, "ColumnName", {'Dataset', 'Subject', 'Date', 'Output file', 'Status', 'Note'}, ...
    "ColumnWidth", {'fit', 90, 84, '2x', 130, '1x'}, "RowName", {});
obj.ConvTargetsTable.Layout.Row = 2; obj.ConvTargetsTable.Layout.Column = [1 3];
makeSortable(obj, obj.ConvTargetsTable, "SignalsPlan");
obj.RunStepSignalsButton = uibutton(rg, "Text", "Run this step", "Icon", buttonIcon("run"), ...
    "Tooltip", "Run the Signals step for the selected datasets (progress on the Run tab).", ...
    "ButtonPushedFcn", @(~,~) obj.onRunStep("signals"));
obj.RunStepSignalsButton.Layout.Row = 3; obj.RunStepSignalsButton.Layout.Column = 1;
obj.ConvRefreshButton = uibutton(rg, "Text", "Refresh plan", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Work out the table above again: what the step would do for each selected dataset.", ...
    "ButtonPushedFcn", @(~,~) obj.refreshStepPlan("signals"));
obj.ConvRefreshButton.Layout.Row = 3; obj.ConvRefreshButton.Layout.Column = 2;

obj.syncConvertEnableStates();
end


function [t, cg] = settingsTab(tg, title, tag, nRows)
%settingsTab  A settings tab of the Signals tab: a scrollable 5-column grid.
%   The title is kept in UserData, so syncConvertEnableStates can mark the
%   tab of a signal that is not computed.
t = uitab(tg, "Title", title, "Tag", "signals_" + tag, "UserData", struct('title', title));
cg = uigridlayout(t, [nRows 5]);
cg.Scrollable  = "on";
cg.RowHeight   = repmat({26}, 1, nRows);
cg.ColumnWidth = {130, '1x', 110, '1x', 30};
end


function [ref, ica, r] = beforeDeriving(cg, r, type, refOn, cb)
%beforeDeriving  A signal's two ticks for what is taken out before it is derived:
%   the common reference (Signals.<TYPE>_Reference) and the ICA components
%   (Signals.<TYPE>_ICA). R is the row to start on; it returns the next row.
refTip = "The common reference of the config's Reference section (CAR / CMR over the good channels; " + ...
    "set in the Artifacts tab's common-reference panel), subtracted " + ...
    "once, sample by sample, from the signals ticked for it before they are derived. It usually suits " + ...
    "MUA and SPIKE, which it rids of noise shared by every channel; the LFP is usually kept as " + ...
    "recorded, since the reference removes the LFP that the channels share. Nothing is subtracted " + ...
    "while the reference is None. Each file records it (info.<TYPE>.reference).";
icaTip = "ICA denoising (the config's ICA section; set on the Artifacts tab's ICA tab): the " + ...
    "components chosen for each dataset are removed from the signals ticked for it, first, from the recording " + ...
    "as stored, before the common reference and before they are derived. Live while ICA denoising is on; " + ...
    "nothing is removed while it is off, or while a dataset has no component chosen. Each file records it " + ...
    "(info.<TYPE>.ica).";
r = sep(cg, "Before deriving", r);
l = lab(cg, "Common reference:", r);
l.Tooltip = refTip;
ref = uicheckbox(cg, "Text", "Subtract it from the " + type, "Value", refOn, ...
    "Tooltip", type + "_Reference: " + refTip, "ValueChangedFcn", cb);
ref.Layout.Row = r; ref.Layout.Column = [2 5];
r = r + 1;
l = lab(cg, "ICA denoising:", r);
l.Tooltip = icaTip;
ica = uicheckbox(cg, "Text", "Remove the chosen components from the " + type, "Value", true, "Enable", "off", ...
    "Tooltip", type + "_ICA: " + icaTip, "ValueChangedFcn", cb);
ica.Layout.Row = r; ica.Layout.Column = [2 5];
r = r + 1;
end


function r = describe(cg, row, txt)
%describe  A gray line saying what the tab's signal is; returns the next row.
l = uilabel(cg, "Text", txt, "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
l.Layout.Row = row; l.Layout.Column = [1 5];
cg.RowHeight{row} = 44;
r = row + 1;
end


function f = numField(parent, value, tip, cb)
f = uieditfield(parent, "numeric", "Value", value, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.10g", ...
    "Tooltip", tip, "ValueChangedFcn", cb);
end


function l = lab(parent, txt, row)
l = uilabel(parent, "Text", txt);
l.Layout.Row = row;
l.Layout.Column = 1;
end


function r = sep(parent, txt, row)
%sep  A bold section heading on ROW; returns the next row.
l = uilabel(parent, "Text", txt, "FontWeight", "bold");
l.Layout.Row = row;
l.Layout.Column = [1 5];
r = row + 1;
end
