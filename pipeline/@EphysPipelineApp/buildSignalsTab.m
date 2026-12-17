function buildSignalsTab(obj)
%buildSignalsTab  Signals step: derived LFP / MUA / SPIKE / AUX / CSD -> .mat (toMat).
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
hg = uigridlayout(og, [4 6]);
hg.Layout.Row = 1;
hg.Padding = [0 0 0 0];
hg.RowSpacing = 4;
hg.RowHeight = {26, 24, 24, 'fit'};
hg.ColumnWidth = {130, '1x', '1x', '1x', '1x', '1x'};

obj.SigEnableCheckBox = uicheckbox(hg, "Text", "Enable the Signals step", "FontWeight", "bold", ...
    "Value", false, "ValueChangedFcn", changed);
obj.SigEnableCheckBox.Layout.Row = 1; obj.SigEnableCheckBox.Layout.Column = [1 3];
obj.ConvResetButton = uibutton(hg, "Text", "Reset to defaults", "Icon", buttonIcon("reset"), ...
    "Tooltip", "Every Signals setting back to its default (the step's switch stays as it is).", ...
    "ButtonPushedFcn", @(~,~) obj.onResetConvertConfig());
obj.ConvResetButton.Layout.Row = 1; obj.ConvResetButton.Layout.Column = [4 6];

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
obj.ConvAUXCheckBox = uicheckbox(hg, "Text", "AUX", "Value", false, ...
    "Tooltip", "AUX: the headstage auxiliary (accelerometer) inputs, unprocessed, in volts at their own rate. Skipped for recordings without them.", ...
    "ValueChangedFcn", changed);
obj.ConvAUXCheckBox.Layout.Row = 2; obj.ConvAUXCheckBox.Layout.Column = 5;
obj.ConvCSDCheckBox = uicheckbox(hg, "Text", "CSD", "Value", false, ...
    "Tooltip", "CSD: the current source density, estimated along each shank's column of sites from potentials derived for it (the CSD tab). Needs a probe layout with at least 3 sites in a column. If the CSD cannot be made, or fails, the other signals' files are still written.", ...
    "ValueChangedFcn", changed);
obj.ConvCSDCheckBox.Layout.Row = 2; obj.ConvCSDCheckBox.Layout.Column = 6;

owTip = "Replace the file of this signal when it already exists (Signals.<TYPE>_Overwrite). Off: an " + ...
    "existing file is kept, and only the missing files are written (every computed signal is still " + ...
    "derived, so a file written is the one a full run writes; the CSD is derived only on a run that writes its file). OverwriteStale (config) also replaces a " + ...
    "file made with other options: each file has its own, so ticking CSD or changing a setting only the CSD uses leaves the LFP / MUA / SPIKE / AUX files up to date, " + ...
    "while a setting every signal shares (the channels, the reference, the artifact periods) makes every file stale. With one file for every signal (Output tab), the file is replaced " + ...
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
obj.SigOverwriteCSDCheckBox = uicheckbox(hg, "Text", "CSD", "Value", false, ...
    "Tooltip", "CSD_Overwrite: " + owTip + " The CSD file's own staleness follows the CSD tab's settings, the shared settings and the probe; an older CSD file that the settings can no longer make is never called up to date, and the step does not delete it.", ...
    "ValueChangedFcn", changed);
obj.SigOverwriteCSDCheckBox.Layout.Row = 3; obj.SigOverwriteCSDCheckBox.Layout.Column = 6;

obj.SigSummaryLabel = uilabel(hg, "Text", "", "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.SigSummaryLabel.Layout.Row = 4; obj.SigSummaryLabel.Layout.Column = [1 6];

% =================== the settings: a tab per signal type, then what they share ===================
obj.SigSettingsTabs = uitabgroup(og);
obj.SigSettingsTabs.Layout.Row = 2;

% --- LFP ---
[obj.SigLFPTab, cg] = settingsTab(obj.SigSettingsTabs, "LFP", "lfp", 8);
r = describe(cg, 1, "The local field potential: the amplifier data resampled to LFP_Fs, " + ...
    "then the optional zero-phase filters below.");
[obj.SigRefLFPCheckBox, obj.SigICALFPCheckBox, r] = beforeDeriving(cg, r, "LFP", false, changed);
r = sep(cg, "Rate and filters", r);
f = rateAndFilters(cg, r, "LFP", "Target LFP sampling rate (resample).", changed);
[obj.ConvLFPFsField, obj.ConvLFPHighpassCheckBox, obj.ConvLFPHighpassField, obj.ConvLFPLowpassCheckBox, ...
    obj.ConvLFPLowpassField, obj.ConvLFPNotchCheckBox, obj.ConvLFPNotchField, obj.ConvLFPNotchBWField] = ...
    deal(f.Fs, f.HighpassOn, f.HighpassHz, f.LowpassOn, f.LowpassHz, f.NotchOn, f.NotchHz, f.NotchBW);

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

% --- CSD ---
[obj.SigCSDTab, cg] = settingsTab(obj.SigSettingsTabs, "CSD", "csd", 28);
r = describe(cg, 1, "The current source density: the current flowing out of (a source, positive) or into " + ...
    "(a sink, negative) the tissue, in uA/mm^3. It is estimated along each shank's column of sites from " + ...
    "potentials derived for it below, with their own rate and filters, so the probe layout needs at least " + ...
    "3 sites in a column. The potentials of a bad channel (Channels & artifacts tab) are never used for it. " + ...
    "It has its own file, <name><suffix>_CSD.mat; if it cannot be made, the other signals' files are still written.");
cg.RowHeight{1} = 96;
[obj.SigRefCSDCheckBox, obj.SigICACSDCheckBox, r] = beforeDeriving(cg, r, "CSD", false, changed);
r = sep(cg, "Potentials: rate and filters", r);
f = rateAndFilters(cg, r, "CSD", "Sampling rate of the potentials the CSD is estimated from (resample).", changed);
[obj.ConvCSDFsField, obj.ConvCSDHighpassCheckBox, obj.ConvCSDHighpassField, obj.ConvCSDLowpassCheckBox, ...
    obj.ConvCSDLowpassField, obj.ConvCSDNotchCheckBox, obj.ConvCSDNotchField, obj.ConvCSDNotchBWField] = ...
    deal(f.Fs, f.HighpassOn, f.HighpassHz, f.LowpassOn, f.LowpassHz, f.NotchOn, f.NotchHz, f.NotchBW);
r = sep(cg, "Estimate", r + 3);
l = lab(cg, "Method:", r);
l.Tooltip = "CSD_Method: iCSD (Pettersen et al. 2006) spline, delta source, step or standard (second difference); or kCSD (Potworowski et al. 2012, kCSD-python). The spline iCSD and kCSD take uneven channel spacing and leave out the potentials of a bad channel (its site still gets an estimate); delta source, step and standard need equally spaced channels and no bad channel in the column, and stop with an error (csdEstimator:BadChannel) for a column that has one.";
obj.ConvCSDMethodDropDown = dropdown(cg, ...
    {'iCSD spline', 'iCSD delta source', 'iCSD step', 'iCSD standard (second difference)', 'kCSD'}, ...
    {'spline', 'delta', 'step', 'standard', 'kcsd'}, 'spline', l.Tooltip, changed);
obj.ConvCSDMethodDropDown.Layout.Row = r; obj.ConvCSDMethodDropDown.Layout.Column = [2 5];
r = r + 1;
l = lab(cg, "Layout:", r);
l.Tooltip = "CSD_Layout: 1d = a depth profile per column of sites; 2d = (x, depth) over each shank, so a shank's columns are estimated together. Live only for kCSD.";
obj.ConvCSDLayoutDropDown = dropdown(cg, {'a depth profile per column', '(x, depth) over each shank'}, ...
    {'1d', '2d'}, '1d', l.Tooltip, changed);
obj.ConvCSDLayoutDropDown.Layout.Row = r; obj.ConvCSDLayoutDropDown.Layout.Column = [2 5];
r = r + 1;
l = lab(cg, "Shank columns:", r);
l.Tooltip = "CSD_Columns: what a shank with sites at several x positions is, for a depth profile: auto = one column when no two sites share a depth (staggered sites), else one per x; separate = one column per x position; merged = one column per shank. Live only for the depth-profile layout.";
obj.ConvCSDColumnsDropDown = dropdown(cg, ...
    {'automatic', 'one column per x position', 'one column per shank'}, ...
    {'auto', 'separate', 'merged'}, 'auto', l.Tooltip, changed);
obj.ConvCSDColumnsDropDown.Layout.Row = r; obj.ConvCSDColumnsDropDown.Layout.Column = [2 5];
r = r + 1;
l = lab(cg, "Depths:", r);
l.Tooltip = "CSD_Grid: where the CSD is estimated. sites = at the electrode sites; step = every CSD_StepUm along each column. A bad channel's site is still a point on the electrode sites.";
obj.ConvCSDGridDropDown = dropdown(cg, {'at the electrode sites', 'every N um'}, {'sites', 'step'}, 'sites', l.Tooltip, changed);
obj.ConvCSDGridDropDown.Layout.Row = r; obj.ConvCSDGridDropDown.Layout.Column = [2 3];
obj.ConvCSDStepUmField = numField(cg, 20, "CSD_StepUm: the step between the points (um), at least 5. A step larger than a column's channel spacing is that spacing. Live for 'every N um'.", ...
    changed, [5 Inf], "on");
obj.ConvCSDStepUmField.Layout.Row = r; obj.ConvCSDStepUmField.Layout.Column = 4;
l = uilabel(cg, "Text", "um"); l.Layout.Row = r; l.Layout.Column = 5;

r = sep(cg, "Tissue and smoothing", r + 1);
lab(cg, "Conductivity (S/m):", r);
obj.ConvCSDCondField = numField(cg, 0.3, "CSD_Cond: the tissue's conductivity (S/m); iCSD and kCSD.", changed);
obj.ConvCSDCondField.Layout.Row = r; obj.ConvCSDCondField.Layout.Column = 2;
l = lab(cg, "Above (S/m):", r); l.Layout.Column = 3;
obj.ConvCSDCondTopField = uieditfield(cg, "text", "Placeholder", "same as the tissue", ...
    "Tooltip", "CSD_CondTop: the conductivity of the medium above the surface (S/m); iCSD. Blank = the tissue's (NaN).", ...
    "ValueChangedFcn", changed);
obj.ConvCSDCondTopField.Layout.Row = r; obj.ConvCSDCondTopField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Diameter (mm):", r);
obj.ConvCSDDiamField = numField(cg, 0.5, "CSD_DiamMm: the diameter of the active column of tissue (mm); iCSD delta source, step and spline.", changed);
obj.ConvCSDDiamField.Layout.Row = r; obj.ConvCSDDiamField.Layout.Column = 2;
l = lab(cg, "Smoothing (mm):", r); l.Layout.Column = 3;
obj.ConvCSDSmoothField = numField(cg, 0.1, "CSD_SmoothMm: the width of the Gaussian smoothing across depth (mm); iCSD spline and step. 0 = none.", ...
    changed, [0 Inf], "on");
obj.ConvCSDSmoothField.Layout.Row = r; obj.ConvCSDSmoothField.Layout.Column = [4 5];
r = r + 1;
obj.ConvCSDThreePointCheckBox = uicheckbox(cg, "Text", "3-point smoothing", "Value", true, ...
    "Tooltip", "CSD_ThreePoint: smooth the potentials over 3 neighboring channels (Hamming) first; iCSD delta source and standard.", ...
    "ValueChangedFcn", changed);
obj.ConvCSDThreePointCheckBox.Layout.Row = r; obj.ConvCSDThreePointCheckBox.Layout.Column = [1 2];
obj.ConvCSDVakninCheckBox = uicheckbox(cg, "Text", "Vaknin end channels", "Value", true, ...
    "Tooltip", "CSD_Vaknin: duplicate the end channels (Vaknin et al. 1988) so the second difference reaches them; iCSD standard.", ...
    "ValueChangedFcn", changed);
obj.ConvCSDVakninCheckBox.Layout.Row = r; obj.ConvCSDVakninCheckBox.Layout.Column = [3 5];
r = r + 1;
lab(cg, "Surface depth (mm):", r);
obj.ConvCSDSurfaceField = uieditfield(cg, "text", "Placeholder", "one channel spacing", ...
    "Tooltip", "CSD_SurfaceMm: the depth of the top channel below the tissue's surface (mm); iCSD. Blank = one channel spacing (NaN).", ...
    "ValueChangedFcn", changed);
obj.ConvCSDSurfaceField.Layout.Row = r; obj.ConvCSDSurfaceField.Layout.Column = [2 3];

r = sep(cg, "kCSD", r + 1);
l = lab(cg, "R and lambda:", r);
l.Tooltip = "CSD_KSelect: how kCSD's basis width R and ridge lambda are chosen, once per column: cross-validation or the L-curve on a sample of the session, or the fixed values below.";
obj.ConvCSDKSelectDropDown = dropdown(cg, {'cross-validate on a sample', 'L-curve on a sample', 'fixed values'}, ...
    {'cv', 'lcurve', 'fixed'}, 'cv', l.Tooltip, changed);
obj.ConvCSDKSelectDropDown.Layout.Row = r; obj.ConvCSDKSelectDropDown.Layout.Column = [2 5];
r = r + 1;
lab(cg, "R (mm):", r);
obj.ConvCSDKRField = numField(cg, 0.23, "CSD_KR: the width of kCSD's basis sources (mm). Live for fixed values.", changed);
obj.ConvCSDKRField.Layout.Row = r; obj.ConvCSDKRField.Layout.Column = 2;
l = lab(cg, "Lambda:", r); l.Layout.Column = 3;
obj.ConvCSDKLambdaField = numField(cg, 0, "CSD_KLambda: kCSD's ridge regularization. Live for fixed values.", changed, [0 Inf], "on");
obj.ConvCSDKLambdaField.Layout.Row = r; obj.ConvCSDKLambdaField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "R values (mm):", r);
obj.ConvCSDKRsField = uieditfield(cg, "text", "Placeholder", "automatic", ...
    "Tooltip", "CSD_KRs: the values of R tried, in mm, e.g. 0.1, 0.2, 0.4. Blank = from each column's channel spacing. Live for cross-validation and the L-curve.", ...
    "ValueChangedFcn", changed);
obj.ConvCSDKRsField.Layout.Row = r; obj.ConvCSDKRsField.Layout.Column = 2;
l = lab(cg, "Lambda values:", r); l.Layout.Column = 3;
obj.ConvCSDKLambdasField = uieditfield(cg, "text", "Placeholder", "automatic", ...
    "Tooltip", "CSD_KLambdas: the values of lambda tried, e.g. 0, 1e-4, 1e-2. Blank = kCSD's own. Live for cross-validation and the L-curve.", ...
    "ValueChangedFcn", changed);
obj.ConvCSDKLambdasField.Layout.Row = r; obj.ConvCSDKLambdasField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Sample size:", r);
obj.ConvCSDKSampleNField = numField(cg, 2000, "CSD_KSampleN: the number of samples of the session, evenly spread outside the artifact periods, that R and lambda are chosen on. Live for cross-validation and the L-curve.", ...
    changed, [1 Inf], "on");
obj.ConvCSDKSampleNField.RoundFractionalValues = "on";
obj.ConvCSDKSampleNField.Layout.Row = r; obj.ConvCSDKSampleNField.Layout.Column = 2;
l = lab(cg, "Thickness (mm):", r); l.Layout.Column = 3;
obj.ConvCSDKHField = numField(cg, 1, "CSD_KH: the thickness of the slab the sources fill (mm; kCSD's h).", changed);
obj.ConvCSDKHField.Layout.Row = r; obj.ConvCSDKHField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Sources:", r);
obj.ConvCSDKNSourcesField = numField(cg, 1000, "CSD_KNSources: the number of basis sources requested (kCSD's n_src_init).", ...
    changed, [1 Inf], "on");
obj.ConvCSDKNSourcesField.RoundFractionalValues = "on";
obj.ConvCSDKNSourcesField.Layout.Row = r; obj.ConvCSDKNSourcesField.Layout.Column = 2;
l = lab(cg, "Source type:", r); l.Layout.Column = 3;
obj.ConvCSDKSrcTypeDropDown = dropdown(cg, {'gauss', 'step', 'gauss_lim'}, {'gauss', 'step', 'gauss_lim'}, 'gauss', ...
    "CSD_KSrcType: the shape of kCSD's basis sources.", changed);
obj.ConvCSDKSrcTypeDropDown.Layout.Row = r; obj.ConvCSDKSrcTypeDropDown.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Extend (mm):", r);
obj.ConvCSDKExtField = numField(cg, 0, "CSD_KExtMm: how far the estimate extends past the end channels (mm). Live for 'every N um'.", ...
    changed, [0 Inf], "on");
obj.ConvCSDKExtField.Layout.Row = r; obj.ConvCSDKExtField.Layout.Column = 2;

r = sep(cg, "kCSD-python on this computer", r + 1);
l = lab(cg, "kCSD folder:", r);
l.Tooltip = "The kCSD-python checkout (a setting of this computer, not of the config: AppPrefs group CSD, KCSDFolder). Blank = searched for.";
obj.ConvCSDKFolderField = uieditfield(cg, "text", "Value", csdPref("KCSDFolder"), ...
    "Placeholder", "blank = found automatically", "Tooltip", l.Tooltip, ...
    "ValueChangedFcn", @(~,~) saveCSDPref("KCSDFolder", obj.ConvCSDKFolderField));
obj.ConvCSDKFolderField.Layout.Row = r; obj.ConvCSDKFolderField.Layout.Column = [2 4];
obj.ConvCSDKBrowseFolderButton = uibutton(cg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the kCSD-python folder.", ...
    "ButtonPushedFcn", @(~,~) browseCSDFolder(obj));
obj.ConvCSDKBrowseFolderButton.Layout.Row = r; obj.ConvCSDKBrowseFolderButton.Layout.Column = 5;
r = r + 1;
l = lab(cg, "Python:", r);
l.Tooltip = "The python.exe that runs kCSD-python (a setting of this computer, not of the config: AppPrefs group CSD, KCSDPython). Blank = found automatically.";
obj.ConvCSDKPythonField = uieditfield(cg, "text", "Value", csdPref("KCSDPython"), ...
    "Placeholder", "blank = found automatically", "Tooltip", l.Tooltip, ...
    "ValueChangedFcn", @(~,~) saveCSDPref("KCSDPython", obj.ConvCSDKPythonField));
obj.ConvCSDKPythonField.Layout.Row = r; obj.ConvCSDKPythonField.Layout.Column = [2 4];
obj.ConvCSDKBrowsePythonButton = uibutton(cg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the python.exe that runs kCSD-python.", ...
    "ButtonPushedFcn", @(~,~) browseCSDPython(obj));
obj.ConvCSDKBrowsePythonButton.Layout.Row = r; obj.ConvCSDKBrowsePythonButton.Layout.Column = 5;

% --- Channels & artifacts: what every signal shares ---
[~, cg] = settingsTab(obj.SigSettingsTabs, "Channels & artifacts", "channels", 9);
r = 1;
obj.SigBlankArtifactsCheckBox = uicheckbox(cg, "Text", ...
    "Erase the artifact periods first (a line across each), and record them in every file", "Value", true, ...
    "Tooltip", "BlankArtifacts: before LFP / MUA / SPIKE / CSD are derived, the dataset's artifact periods " + ...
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
    "Value", 'none', "Tooltip", "ExcludeHandling: ignore | drop the channels | interpolate them as bad channels. The CSD never uses the potentials of an interpolated channel (an estimate from the good sites stands in for the site).", ...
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
        "Auto needs the LFP computed. The CSD does not use an interpolated channel: its potentials are left out of the estimate.", ...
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
    "Order: ICA denoising (the signals ticked for it on their tabs, while it is on) -> keep channels -> common reference, CAR / CMR (the signals ticked for it on their tabs; taken over every channel) -> erase artifact periods -> LFP (resample, then filters) / MUA / SPIKE / the CSD's potentials (resample, then filters) -> interpolate bad channels (LFP / MUA / SPIKE; the CSD leaves a bad channel's potentials out and, on the electrode sites, estimates its site from the good ones) -> estimate the CSD from its potentials -> remap (LFP / MUA / SPIKE only). Lists accept 1-based indices and ranges (1-16, 20, 32-17); order is kept.");
note.Layout.Row = r; note.Layout.Column = [1 5];
cg.RowHeight{r} = 96;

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
    "Tooltip", "Output file name is <dataset name><suffix>.mat, or <dataset name><suffix>_<LFP|MUA|SPIKE|AUX|CSD>.mat with one file per signal type.", ...
    "ValueChangedFcn", changed);
obj.ConvSuffixField.Layout.Row = r; obj.ConvSuffixField.Layout.Column = 2;
l = lab(cg, "MAT version:", r); l.Layout.Column = 3;
obj.ConvMatVersionDropDown = uidropdown(cg, ...
    "Items", {'-v7.3 (any size)', '-v7 (< 2 GB per variable)'}, ...
    "ItemsData", {'-v7.3', '-v7'}, "Value", '-v7.3', ...
    "ValueChangedFcn", changed);
obj.ConvMatVersionDropDown.Layout.Row = r; obj.ConvMatVersionDropDown.Layout.Column = [4 5];

r = r + 1;
obj.ConvSeparateFilesCheckBox = uicheckbox(cg, "Text", "Save one file per signal type (<name><suffix>_LFP.mat, _MUA.mat, _SPIKE.mat, _AUX.mat, _CSD.mat)", ...
    "Value", true, "Tooltip", ...
    "SeparateFiles: each file holds Y / info for its signal only, plus events and conversion, and each signal's " + ...
    "Overwrite decides its own file. Off = one file with every signal, replaced when any computed signal's Overwrite is ticked.", ...
    "ValueChangedFcn", changed);
obj.ConvSeparateFilesCheckBox.Layout.Row = r; obj.ConvSeparateFilesCheckBox.Layout.Column = [1 5];

obj.SigSettingsTabs.SelectedTab = obj.SigLFPTab;

% =================== right: plan preview + run ===================
% Under the table, the selected row's status and note in full (a cell is one line). The last row is the step's own, laid out as on every step tab: Run this
% step (150 px) at the left of a 30 px row, Refresh plan (130 px) beside it.
runPanel = uipanel(g, "Title", "This step for the selected datasets");
runPanel.Layout.Column = 2;
rg = uigridlayout(runPanel, [4 3]);
rg.RowHeight   = {'fit', '1x', 52, 30};
rg.ColumnWidth = {150, 130, '1x'};
hint = uilabel(rg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Datasets ticked on the Project tab (none ticked = all). Each dataset reads its own recording through its reader, so every supported layout works. Progress shows on the Run tab.");
hint.Layout.Row = 1; hint.Layout.Column = [1 3];
obj.ConvTargetsTable = uitable(rg, "ColumnName", {'Dataset', 'Subject', 'Date', 'Output file', 'Status', 'Note'}, ...
    "ColumnWidth", {'fit', 80, 80, 100, 'fit', '1x'}, "RowName", {}, ...
    "SelectionChangedFcn", @(src, evt) showPlanRow(obj, src, evt));
obj.ConvTargetsTable.Layout.Row = 2; obj.ConvTargetsTable.Layout.Column = [1 3];
makeSortable(obj, obj.ConvTargetsTable, "SignalsPlan");
obj.RunStepSignalsButton = uibutton(rg, "Text", "Run this step", "Icon", buttonIcon("run"), ...
    "Tooltip", "Run the Signals step for the selected datasets (progress on the Run tab).", ...
    "ButtonPushedFcn", @(~,~) obj.onRunStep("signals"));
obj.ConvPlanDetailLabel = uilabel(rg, "WordWrap", "on", "VerticalAlignment", "top", "Text", "", ...
    "Tooltip", "The status and the note of the row selected in the table above, in full.");
obj.ConvPlanDetailLabel.Layout.Row = 3; obj.ConvPlanDetailLabel.Layout.Column = [1 3];
obj.RunStepSignalsButton.Layout.Row = 4; obj.RunStepSignalsButton.Layout.Column = 1;
obj.ConvRefreshButton = uibutton(rg, "Text", "Refresh plan", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Work out the table above again: what the step would do for each selected dataset.", ...
    "ButtonPushedFcn", @(~,~) obj.refreshStepPlan("signals"));
obj.ConvRefreshButton.Layout.Row = 4; obj.ConvRefreshButton.Layout.Column = 2;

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
    "components chosen for each dataset are removed from the signals ticked for it before they are derived, " + ...
    "at ICA's place in the Artifacts tab's Denoise order (by default after the line noise and before the " + ...
    "reference). Live while ICA denoising is on; " + ...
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


function f = numField(parent, value, tip, cb, limits, lowerInclusive)
%numField  A numeric field: positive by default (LIMITS [0 Inf], 0 excluded).
if nargin < 5; limits = [0 Inf]; end
if nargin < 6; lowerInclusive = "off"; end
f = uieditfield(parent, "numeric", "Value", value, "Limits", limits, ...
    "LowerLimitInclusive", lowerInclusive, "ValueDisplayFormat", "%.10g", ...
    "Tooltip", tip, "ValueChangedFcn", cb);
end


function f = rateAndFilters(cg, r, type, fsTip, cb)
%rateAndFilters  The rate and filters of potentials derived like an LFP: the
%   rows R to R + 2 of a settings tab, bound to <TYPE>_Fs, <TYPE>_Highpass*,
%   <TYPE>_Lowpass* and <TYPE>_Notch* (TYPE "LFP" or "CSD"). F holds the
%   controls: Fs, HighpassOn, HighpassHz, LowpassOn, LowpassHz, NotchOn,
%   NotchHz, NotchBW.
lab(cg, type + "_Fs (Hz):", r);
f.Fs = numField(cg, 1000, fsTip, cb);
f.Fs.Layout.Row = r; f.Fs.Layout.Column = 2;
r = r + 1;
f.HighpassOn = uicheckbox(cg, "Text", "High-pass (Hz):", "Value", false, ...
    "Tooltip", type + "_bpLoHi(1): 4th-order Butterworth high-pass, zero-phase, designed at " + type + "_Fs.", ...
    "ValueChangedFcn", cb);
f.HighpassOn.Layout.Row = r; f.HighpassOn.Layout.Column = 1;
f.HighpassHz = numField(cg, 1, "High-pass cut-off (Hz); below " + type + "_Fs / 2 and the low-pass cut-off.", cb);
f.HighpassHz.Layout.Row = r; f.HighpassHz.Layout.Column = 2;
f.LowpassOn = uicheckbox(cg, "Text", "Low-pass (Hz):", "Value", false, ...
    "Tooltip", type + "_bpLoHi(2): 4th-order Butterworth low-pass, zero-phase, designed at " + type + "_Fs.", ...
    "ValueChangedFcn", cb);
f.LowpassOn.Layout.Row = r; f.LowpassOn.Layout.Column = 3;
f.LowpassHz = numField(cg, 300, "Low-pass cut-off (Hz); below " + type + "_Fs / 2.", cb);
f.LowpassHz.Layout.Row = r; f.LowpassHz.Layout.Column = [4 5];
r = r + 1;
f.NotchOn = uicheckbox(cg, "Text", "Notch (Hz):", "Value", false, ...
    "Tooltip", type + "_NotchHz: zero-phase band-stop at each listed frequency, e.g. 60, 120, 180.", ...
    "ValueChangedFcn", cb);
f.NotchOn.Layout.Row = r; f.NotchOn.Layout.Column = 1;
f.NotchHz = uieditfield(cg, "text", "Value", "60", ...
    "Placeholder", "e.g. 60, 120, 180", "ValueChangedFcn", cb);
f.NotchHz.Layout.Row = r; f.NotchHz.Layout.Column = 2;
l = lab(cg, "Notch width (Hz):", r); l.Layout.Column = 3;
f.NotchBW = numField(cg, 2, type + "_NotchBW: each notch removes f +/- width/2.", cb);
f.NotchBW.Layout.Row = r; f.NotchBW.Layout.Column = [4 5];
end


function d = dropdown(parent, items, data, value, tip, cb)
%dropdown  A drop-down of ITEMS (shown) and DATA (the config's values).
d = uidropdown(parent, "Items", items, "ItemsData", data, "Value", value, ...
    "Tooltip", tip, "ValueChangedFcn", cb);
end


function v = csdPref(name)
%csdPref  A kCSD-python setting of this computer (AppPrefs group "CSD"), '' when not set.
v = '';
if AppPrefs.ispref("CSD", name)
    v = char(string(AppPrefs.getpref("CSD", name)));
end
end


function saveCSDPref(name, field)
%saveCSDPref  Keep a field's text as the computer's setting NAME (not part of the config).
AppPrefs.setpref("CSD", name, char(strtrim(string(field.Value))));
end


function browseCSDFolder(obj)
%browseCSDFolder  Choose the kCSD-python folder.
f = obj.ConvCSDKFolderField;
start = char(strtrim(string(f.Value)));
if isempty(start) || ~isfolder(start); start = pwd; end
d = uigetdir(start, "Select the kCSD-python folder");
figure(obj.Fig);
if isequal(d, 0); return; end
f.Value = d;
saveCSDPref("KCSDFolder", f);
end


function browseCSDPython(obj)
%browseCSDPython  Choose the python.exe that runs kCSD-python.
[n, p] = uigetfile({'*.exe;python*', 'Executable'}, "Select the python executable for kCSD-python");
figure(obj.Fig);
if isequal(n, 0); return; end
obj.ConvCSDKPythonField.Value = fullfile(p, n);
saveCSDPref("KCSDPython", obj.ConvCSDKPythonField);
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


function showPlanRow(obj, tbl, evt)
%showPlanRow  Say the selected row of the plan table in full under it: its
%   dataset, status and note (a cell shows one line, and the notes are long).
T = tbl.Data;
if ~istable(T) || isempty(evt.Selection); obj.ConvPlanDetailLabel.Text = ""; return; end
r = evt.Selection(1, 1);
if r > height(T); return; end
txt = string(T.Dataset(r)) + ": " + string(T.Status(r));
if string(T.Note(r)) ~= ""; txt = txt + ". " + string(T.Note(r)); end
obj.ConvPlanDetailLabel.Text = txt;
end
