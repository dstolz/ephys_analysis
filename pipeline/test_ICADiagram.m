function test_ICADiagram()
%test_ICADiagram  ICA denoising in the Diagram and in the trace viewers' source.
%   Checks:
%     1. ICA off: the Every-parameter page and the overview carry no ICA text
%        (nor a control name of it), and are the same whatever the other
%        ICA settings are; a trace source's key and stamp are the ones it
%        had before ICA existed
%     2. ICA on, the Every-parameter page: one "ICA denoising" box between
%        the recording and the common reference, with its method,
%        components, fit, picking rule and the controls that set them as
%        its target (a convergence tolerance and an iteration limit only
%        when set, not the method's own; "a fit that did not converge is
%        kept" only with KeepUnconverged; "each shank fitted on its own"
%        only with Groups "shank", the taper only above 0, a fit low-pass
%        only when set: "fit on 1-300 Hz" with the high-pass, "< 300 Hz"
%        alone); the dataset's state (not reviewed / removed, by hand
%        or suggested) from its properties only; each amplifier signal's
%        head says whether it takes ICA from its <TYPE>_ICA tick, ahead of
%        the reference; Sorting, Spikes and the .bin say they read denoised
%     3. ICA on, the overview: the recording box's own ICA line above the
%        common reference line, and the Signals box naming the signals that
%        take it
%     4. EphysTraceSource: with components removed the key and stamp change
%        with ICARemove; the source read "none" is the recording as
%        stored, so its key does not; the ICA hash (appliedICA) changes
%        with each fit option, not with Device, MaxIterations,
%        KeepUnconverged, Selection,
%        LineHz, the Suggest_* rules or a Tolerance that is the method's
%        own, but with LineHz and the rules while the first read is still
%        to suggest (Selection "auto", never reviewed); Groups changes it
%        (another model), TaperUm too (what is taken out) but keeps the
%        model and the choice; the envelope's
%        cache file and header say ICA first ("ICA (2 removed)")
%     5. EphysTraceSource.components: each component's activity is the
%        recording as stored less the mean times U.' .* g, the same read in
%        pieces; a model fitted shank by shank takes g over each
%        component's own shank; its envelope <Name>_envelope_components.dat (one level) is
%        the min / max of what it reads; another model changes its key and
%        stamp; the recording's key is unchanged and forDataset leaves it out
%   Needs the Signal Processing and the Statistics and Machine Learning
%   Toolboxes (the "rica" fit of part 4); no Intan files or Python.
%
%   Usage:  test_ICADiagram
%
%   See also PipelineDiagram.detail, PipelineDiagram.overview,
%   EphysTraceSource, EphysTraceEnvelope.

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('ICADiagram_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's'));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end

%% ---- fixtures -------------------------------------------------------------
% Eight channels, five seconds at 1 kHz: eight independent heavy-tailed
% sources through a fixed mixing, so a fit is well posed.
Fs = 1000; nCh = 8; nS = 5 * Fs;
name = "recI_260101_120000";
folder = fullfile(root, name);
mkdir(folder);
rng(3);
S = sign(randn(nS, nCh)) .* (-log(rand(nS, nCh)));          % Laplace sources
Mix = eye(nCh) + 0.3 * randn(nCh);
X = 20 * S * Mix.';
writeRecording(folder, name, X, Fs);
d = EphysDataset(folder);

cfg = EphysPipelineConfig();
cfg.Reference.Mode = "car";
cfg.Signals.LFP = true; cfg.Signals.MUA = true; cfg.Signals.SPIKE = true;
cfg0 = cfg;                          % ICA off
cfgX = cfg; cfgX.ICA.Method = "rica"; cfgX.ICA.NumComponents = 4;   % off, other settings

fprintf('\n== 1. ICA off: nothing of ICA in the pages, the keys as they were ==\n');
htmlD0 = string(PipelineDiagram.detail(cfg0, d));
htmlO0 = string(PipelineDiagram.overview(cfg0, d));
check(noICA(htmlD0) && noICA(htmlO0), 'ICA off: no ICA text, no ICA control in either page');
check(htmlD0 == string(PipelineDiagram.detail(cfgX, d)) && htmlO0 == string(PipelineDiagram.overview(cfgX, d)), ...
    'ICA off: the other ICA settings (method, components) change neither page');
check(contains(htmlD0, "common CAR referenced") && contains(htmlD0, "data-nav=""ConvLFPCheckBox,SigRefLFPCheckBox""") ...
    && contains(htmlO0, "common reference: average (CAR)"), ...
    'ICA off: the signal heads and the recording box read as before');
src = EphysTraceSource.recording(d);
[mode, ch] = src.appliedReference();
% "": a recording source has no signal type (EphysTraceSource.SignalType is private)
old = src.Kind + "|" + src.File + "|" + "" + "|" + src.Reference + "|" + d.Folder + "|" + mode + "|" + strjoin(string(ch), ",");
check(src.key() == old && ~contains(src.key(), "ica") && ~isfield(src.stamp(), 'ica'), ...
    'ICA off: the source key is the one built the old way, and the stamp has no ica field');
[h, nr] = src.appliedICA();
check(h == "" && nr == 0, 'ICA off: appliedICA is empty');

fprintf('\n== 2. ICA on: the Every-parameter page ==\n');
cfg1 = cfg;
cfg1.ICA.Enabled = true;
cfg1.ICA.Method = "rica";
cfg1.ICA.NumComponents = NaN;
cfg1.ICA.Selection = "manual";
htmlD = string(PipelineDiagram.detail(cfg1, d));
posRaw = strfind(htmlD, ">Raw recording</div>");
posIca = strfind(htmlD, ">ICA denoising</div>");
posRef = strfind(htmlD, ">Common average reference</div>");
check(isscalar(posIca) && ~isempty(posRaw) && ~isempty(posRef) && posRaw(1) < posIca && posIca < posRef(1), ...
    'one ICA denoising box, between the recording and the common reference');
check(contains(htmlD, "rica, components: automatic") && contains(htmlD, "components picked by hand") ...
    && contains(htmlD, "fit on &gt; 1 Hz, 2 s segments"), ...
    'the box names the method, the components, the fit and how components are picked');
check(contains(htmlD, "data-nav=""ICAEnableCheckBox,ICAMethodDropDown,"), ...
    'a click on the box opens the ICA tab''s controls (ICAEnableCheckBox first)');
cfgL = cfg1; cfgL.ICA.Tolerance = 1e-5; cfgL.ICA.MaxIterations = 2000; cfgL.ICA.KeepUnconverged = true;
htmlL = string(PipelineDiagram.detail(cfgL, d));
check(~contains(htmlD, "convergence tolerance") && ~contains(htmlD, "iterations") && ~contains(htmlD, "did not converge") ...
    && contains(htmlL, "convergence tolerance 1e-05") && contains(htmlL, "at most 2000 iterations") ...
    && contains(htmlL, "a fit that did not converge is kept") ...
    && contains(htmlD, "ICAToleranceField") && contains(htmlD, "ICAMaxIterField") ...
    && contains(htmlD, "ICAKeepUnconvergedCheckBox"), ...
    ['the method''s own tolerance and iteration limit, and KeepUnconverged off, are not said; a value set is, ' ...
     'and the box''s controls include their fields']);
cfgG = cfg1; cfgG.ICA.Groups = "shank"; cfgG.ICA.TaperUm = 40;
htmlG = string(PipelineDiagram.detail(cfgG, d));
check(~contains(htmlD, "each shank fitted on its own") && ~contains(htmlD, "tapered") ...
    && contains(htmlG, "each shank fitted on its own") && contains(htmlG, "tapered with distance from each component's peak (40 ") ...
    && contains(htmlD, "ICAGroupsDropDown,ICATaperField"), ...
    ['Groups "all" and no taper are not said; "shank" and a taper are, and the box''s controls include Fit and ' ...
     'Distance taper']);
cfgB = cfg1; cfgB.ICA.FitLowpassHz = 300;
cfgLo = cfgB; cfgLo.ICA.FitHighpassHz = 0;
check(contains(string(PipelineDiagram.detail(cfgB, d)), "fit on 1-300 Hz, 2 s segments") ...
    && contains(string(PipelineDiagram.detail(cfgLo, d)), "fit on &lt; 300 Hz, 2 s segments") ...
    && contains(htmlD, "ICAHighpassField,ICALowpassField,"), ...
    ['a fit low-pass is said: a band with the high-pass, "<" alone (none: "> 1 Hz" as before the option); the ' ...
     'box''s controls include Fit low-pass']);
check(contains(htmlD, "not reviewed: a run stops until components are picked"), ...
    'the active dataset with no choice: not reviewed');
d.ICARemove = [1 2 3 7];
d.ICARemoveSource = "manual";
htmlM = string(PipelineDiagram.detail(cfg1, d));
check(contains(htmlM, "removed: 1-3,7 (set by hand)") && ~contains(htmlM, "not reviewed"), ...
    'the active dataset''s components removed, set by hand');
d.ICARemoveSource = "suggested";
check(contains(string(PipelineDiagram.detail(cfg1, d)), "removed: 1-3,7 (suggested)"), ...
    'the active dataset''s components removed, suggested');
d.ICARemove = double.empty(1, 0);
d.ICARemoveSource = "";
cfgA = cfg1; cfgA.ICA.Selection = "auto"; cfgA.ICA.Suggest_Kurtosis = 5;
htmlA = string(PipelineDiagram.detail(cfgA, d));
check(contains(htmlA, "components picked automatically: global, line noise, spiky") ...
    && contains(htmlA, "not reviewed: suggested at the first read"), ...
    'automatic picking: the rules that are on, and the state at the first read');
d.ICAModelKey = "an_older_model";   % "waiting": a hand-made choice a refit voided (Selection "auto")
htmlW = string(PipelineDiagram.detail(cfgA, d));
check(contains(htmlW, "choice voided by a new fit: a run stops until components are picked") ...
    && ~contains(htmlW, "not reviewed: suggested at the first read"), ...   % the reference box says "its own Left out: suggested ..."
    'automatic picking, a hand-made choice voided by a refit: the box says it needs review, not a suggestion');
d.ICAModelKey = "";
check(contains(string(PipelineDiagram.detail(cfg1)), ">ICA denoising</div>") && ~contains(string(PipelineDiagram.detail(cfg1)), "removed:"), ...
    'no dataset: the box, without a state');
check(contains(htmlD, "ICA denoised") && contains(htmlD, "data-nav=""ConvLFPCheckBox,SigRefLFPCheckBox,SigICALFPCheckBox"""), ...
    'each signal head says it takes ICA, with its tick as a target');
headAt = strfind(htmlD, "ICA denoised<br>common CAR referenced");
check(~isempty(headAt), 'the head names ICA before the reference');
cfgT = cfg1; cfgT.Signals.MUA_ICA = false;
htmlT = string(PipelineDiagram.detail(cfgT, d));
check(contains(htmlT, "no ICA (not ticked)") && contains(htmlT, "not Signals' MUA"), ...
    'a signal whose ICA tick is off says so, and the box names it');
check(contains(htmlD, "ICA denoised first,") && contains(htmlD, "ICA denoised, then the reference"), ...
    'the sorting .bin and spike detection say they read denoised');

fprintf('\n== 3. ICA on: the overview ==\n');
htmlO = string(PipelineDiagram.overview(cfg1, d));
iIca = strfind(htmlO, "ICA denoising: rica");
iRef = strfind(htmlO, "common reference: average (CAR)");
check(isscalar(iIca) && isscalar(iRef) && iIca < iRef, ...
    'the recording box has its own ICA line, above the common reference line');
check(contains(htmlO, "ICA: LFP + MUA + SPIKE"), 'the Signals box names the signals that take ICA');
cfgT.Signals.LFP_ICA = false;
check(contains(string(PipelineDiagram.overview(cfgT, d)), "ICA: SPIKE") ...
    && ~contains(string(PipelineDiagram.overview(cfgT, d)), "ICA: LFP"), ...
    'the Signals box leaves out the signals whose ICA tick is off');
cfgC = cfg1; cfgC.Signals.CSD = true;
htmlCD = string(PipelineDiagram.detail(cfgC, d));
htmlCO = string(PipelineDiagram.overview(cfgC, d));
cfgCoff = cfgC; cfgCoff.Signals.CSD_ICA = false;
check(contains(htmlCO, "ICA: LFP + MUA + SPIKE + CSD") && contains(htmlCD, "data-nav=""ConvCSDCheckBox,SigRefCSDCheckBox,SigICACSDCheckBox""") ...
    && contains(htmlCD, "SigICACSDCheckBox") ...
    && contains(string(PipelineDiagram.detail(cfgCoff, d)), "not Signals' CSD") ...
    && ~contains(string(PipelineDiagram.overview(cfgCoff, d)), "ICA: LFP + MUA + SPIKE + CSD"), ...
    'CSD ticked: its head says it takes ICA (its tick is a target), the ICA box and the Signals box name it, and leave it out when its CSD_ICA tick is off');

fprintf('\n== 4. EphysTraceSource: the key follows the choice of components ==\n');
a = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
a.Reference = "car";
a.ICA.Enabled = true;
a.ICA.Method = "rica";
a.ICA.FitHighpassHz = 1;
a.ICA.FitSegmentSec = 1;
a.ICA.FitSamples = 4000;
a.ICA.Selection = "manual";
d.ArtifactConfig = a;
d.ICARemove = double.empty(1, 0);
srcP = EphysTraceSource.recording(d);
srcN = EphysTraceSource.recording(d, Reference="none");
keyNone = srcP.key();
check(~contains(keyNone, "|ica:"), 'ICA on but nothing removed: the key has no ICA part');
d.ICARemove = 1;
d.ICARemoveSource = "manual";
key1 = srcP.key();
[h1, n1] = srcP.appliedICA();
check(contains(key1, "|ica:" + h1) && strlength(h1) > 0 && n1 == 1 && key1 ~= keyNone, ...
    'a component removed: the key gains the ICA hash');
d.ICARemove = [1 2];
key2 = srcP.key();
[~, n2] = srcP.appliedICA();
check(key2 ~= key1 && n2 == 2 && isfield(srcP.stamp(), 'ica'), ...
    'the choice of components changes the key (so no cached window is served), and the stamp has it');
check(~contains(srcN.key(), "|ica:") && ~isfield(srcN.stamp(), 'ica') && srcN.appliedICA() == "", ...
    'the source read none is the recording as stored: no ICA in its key');
h2 = srcP.appliedICA();
keeps = {'Device', "gpu"; 'MaxIterations', 2000; 'KeepUnconverged', true; 'Selection', "auto"; 'LineHz', 50; ...
    'Suggest_Breadth', 0.5; 'Suggest_Kurtosis', 4; 'Tolerance', icaSolverDefaults("rica").Tolerance};
kept = true;
for k = 1:size(keeps, 1)
    kept = kept && appliedICAWith(srcP, keeps{k, 1}, keeps{k, 2}) == h2;
end
check(kept, ['components chosen: what keeps the model and the choice keeps the ICA hash (so the envelope): ' ...
    'Device, MaxIterations, KeepUnconverged, Selection, LineHz, the Suggest_* rules, a Tolerance that is the ' ...
    'method''s own']);
heldT = d.ICAState;
check(appliedICAWith(srcP, 'TaperUm', 30) ~= h2 && srcP.appliedICA() == h2 && isequal(d.ICARemove, [1 2]) ...
    && isequaln(d.ICAState, heldT), ...
    'TaperUm changes the ICA hash (what is taken out), and keeps the model and the choice');
fits = {'Method', "picard"; 'NumComponents', 3; 'FitHighpassHz', 2; 'FitSegmentSec', 2; 'FitSamples', 5000; ...
    'Tolerance', 1e-4; 'Groups', "shank"};
moved = h1 ~= h2;
for k = 1:size(fits, 1)
    moved = moved && appliedICAWith(srcP, fits{k, 1}, fits{k, 2}) ~= h2;
end
check(moved && srcP.appliedICA() == h2, ...
    'the choice and each fit option (another model, so the choice is settled again) change the ICA hash at once');
aP = a;
aP.ICA.Selection = "auto";
d.ArtifactConfig = aP;
d.ICARemove = double.empty(1, 0);
d.ICARemoveSource = "";
[hP, nP] = srcP.appliedICA();   % never reviewed under "auto": the first read suggests
keptP = appliedICAWith(srcP, 'Device', "gpu") == hP && appliedICAWith(srcP, 'MaxIterations', 2000) == hP;
movedP = appliedICAWith(srcP, 'LineHz', 50) ~= hP && appliedICAWith(srcP, 'Suggest_Breadth', 0.5) ~= hP ...
    && appliedICAWith(srcP, 'Suggest_Kurtosis', 4) ~= hP && appliedICAWith(srcP, 'FitSamples', 5000) ~= hP;
check(strlength(hP) > 0 && nP == 0 && keptP && movedP, ...
    ['never reviewed under "auto": LineHz and the Suggest_* rules (what the first read suggests) change the ' ...
     'ICA hash too, a fit option does, Device and MaxIterations do not']);
d.ArtifactConfig = a;                % back to the choice made by hand, for the envelope below
d.ICARemove = [1 2];
d.ICARemoveSource = "manual";
envFile = EphysTraceEnvelope.fileFor(srcP);
check(endsWith(envFile, "_envelope_recording_ica_car.dat") && ~endsWith(EphysTraceEnvelope.fileFor(srcN), "_ica.dat"), ...
    'the envelope cache file of the denoised read has its own name');
env = EphysTraceEnvelope(srcP, Blocks=[16 64], File=fullfile(root, "ica_recording.dat"), UseThreads=false);
env.build();
check(env.State == "ready" && contains(string(fileread(env.File)), "ICA (2 removed) + car"), ...
    'the envelope header names ICA before the reference: "ICA (2 removed) + car"');

fprintf('\n== 5. EphysTraceSource.components: where the ICA components are active ==\n');
st = d.prepareICA();                 % the model the build above fitted, held
srcC = EphysTraceSource.components(d);
U = double(st.U); A = double(st.A); chF = double(st.channels);
nComp = size(U, 1);
g = sqrt(mean(A .^ 2, 1));
W = U.' .* g;
mu = reshape(double(st.mean), 1, []);
check(srcC.Kind == "components" && srcC.NumChannels == nComp && isequal(srcC.ChannelNames, compose("IC%d", 1:nComp)) ...
    && all(isnan(srcC.RecordingChannels)) && srcC.Units == "uV" && srcC.Fs == Fs && srcC.NumSamples == nS ...
    && srcC.Name == "ICA components" && srcC.File == "" && srcC.Dataset == d, ...
    'components(d): a column per component of the held model, IC1..ICn in microvolts, the recording''s rows and rate');
Xs = double(d.readWindowUV(100, 300, Reference=false));
E1 = (Xs(:, chF) - mu) * W;
Y1 = double(srcC.read(100, 300));
tol = @(Y, E) max(abs(Y - E), [], 'all') <= 1e-4 * max(abs(E), [], 'all');
check(isequal(size(Y1), [300 nComp]) && tol(Y1, E1), ...
    'read: the recording as stored, less the mean, times U.'' .* g (each component''s RMS weight)');
srcC.ReadValues = 64 * d.NumChannels;   % pieces of 64 rows: a read of 300 spans five
Y2 = double(srcC.read(100, 300));
check(tol(Y2, E1), 'a read longer than its pieces of the recording is the same product, piece by piece');
stG = st;                            % as if fitted shank by shank: components alternating between two shanks
stG.groups = [1 2];
stG.group = 1 + mod((0:nComp - 1).', 2);
stG.channelGroup = 1 + (1:numel(chF) > 4);
stG.key = "a_shank_model";
nIn = [nnz(stG.channelGroup == 1); nnz(stG.channelGroup == 2)];
gG = sqrt(sum(A .^ 2, 1) ./ nIn(stG.group).');
YG = double(EphysTraceSource.components(d, stG).read(100, 300));
check(tol(YG, (Xs(:, chF) - mu) * (U.' .* gG)), ...
    'a model fitted shank by shank: each component''s RMS weight is taken over its own shank''s channels');
srcC.ReadValues = 2^23;
check(endsWith(EphysTraceEnvelope.fileFor(srcC), d.Name + "_envelope_components.dat") ...
    && isequal(EphysTraceEnvelope.blocksFor(srcC), max(1, floor(nS / EphysTraceEnvelope.StripBlocks))), ...
    'its envelope: <Name>_envelope_components.dat, one level of about 16384 blocks');
envC = EphysTraceEnvelope(srcC, File=fullfile(root, "components.dat"), UseThreads=false);
envC.build();
[cMn, cMx] = envC.read(1, 0, envC.NumBlocks(1), 1:nComp);
[eMn, eMx] = EphysTraceSource.binMinMax(srcC.read(0, nS), envC.Blocks(1));
check(envC.State == "ready" && isscalar(envC.Blocks) && tol(double(cMn), double(eMn)) && tol(double(cMx), double(eMx)), ...
    'the envelope built is the min / max of what it reads, one level');
st2 = st;
st2.key = "another_model";
srcC2 = EphysTraceSource.components(d, st2);
sC = srcC.stamp();
check(srcC2.key() ~= srcC.key() && contains(srcC.key(), string(st.key)) && ~isequal(srcC2.stamp(), sC) ...
    && isfield(sC, 'model') && sC.model == string(st.key), ...
    'another model (another key): another key and stamp, so its envelope is built again');
[mode, ch] = srcN.appliedReference();
old = srcN.Kind + "|" + srcN.File + "|" + "" + "|" + srcN.Reference + "|" + d.Folder + "|" + mode + "|" + strjoin(string(ch), ",");
check(srcN.key() == old && srcC.appliedICA() == "" && srcC.appliedReference() == "none", ...
    'the recording read as stored keeps its key as before; the components apply no ICA and no reference of their own');
[Sv, ~] = EphysTraceSource.forDataset(d);
check(~isempty(Sv) && ~any([Sv.Kind] == "components"), 'forDataset (the Visualize tab''s list) does not list the components');
errNo = '';
try
    EphysTraceSource.components(d, struct('U', 1));
catch ME
    errNo = ME.identifier;
end
check(strcmp(errNo, 'EphysTraceSource:NoModel'), 'no usable model: EphysTraceSource:NoModel');

fprintf('\n== 6. the manifest card of a real CSD run ==\n');
% A Signals run with the CSD (iCSD spline: no Python) on a probe, with channel 3 bad, writes Processing.signals.csd;
% the Flow chart's Signals card reads that record.
nameK = "recK_260101_120000";
folderK = fullfile(root, nameK);
mkdir(folderK);
writeRecording(folderK, nameK, 20 * randn(nS, nCh), Fs);
probeK = fullfile(root, 'probeK.json');
writeJsonFile(probeK, struct('chanMap', 0:nCh-1, 'xc', zeros(1, nCh), 'yc', (0:nCh-1) * 20, 'kcoords', zeros(1, nCh), 'n_chan', nCh));
dK = EphysDataset(folderK);
dK.ProbeFile = probeK;
cfgK = EphysPipelineConfig();
GK = cfgK.Signals; GK.LFP = false; GK.CSD = true; GK.BadMode = "manual"; GK.BadList = "3";
dK.toMat(File=fullfile(folderK, 'x_extract.mat'), SeparateFiles=true, ...
    SignalOptions=EphysPipelineConfig.signalOptions(GK, NumChannels=nCh));
dK.writeManifest();
mK = EphysDataset.readManifest(dK.manifestFile());
htmlK = flat(PipelineDiagram.manifest(mK, Level="parameters"));
check(isfield(mK.processing.signals, 'csd') && mK.processing.signals.csd.bad_channels == "3" ...
    && contains(htmlK, "CSD method iCSD spline") && contains(htmlK, "CSD layout a depth profile per column") ...
    && contains(htmlK, "CSD depths at the electrode sites") && contains(htmlK, "CSD rate (Hz) 1000") ...
    && contains(htmlK, "CSD filter none (resample anti-aliasing only)") && contains(htmlK, "CSD reference none") ...
    && contains(htmlK, "CSD columns 1 column(s), 8 point(s)") && contains(htmlK, "CSD bad (left out) 3") && ~contains(htmlK, "kCSD column"), ...
    'the signals card of a manifest written by a Signals run with the CSD: method, layout, depths, the potentials'' rate, filter and reference, the columns and points, the bad channel left out');
mKc = mK;   % the same record as kCSD (its Python is not needed for the card): R and lambda chosen per column
mKc.processing.signals.csd.method = "kcsd";
mKc.processing.signals.csd.grid = "step";
mKc.processing.signals.csd.step_um = 20;
mKc.processing.signals.csd.columns(1).kcsd_select = "cv";
mKc.processing.signals.csd.columns(1).kcsd_r_mm = 0.23;
mKc.processing.signals.csd.columns(1).kcsd_lambda = 0.001;
htmlKc = flat(PipelineDiagram.manifest(mKc, Level="parameters"));
check(contains(htmlKc, "CSD method kCSD") && contains(htmlKc, "CSD depths every 20 um") && contains(htmlKc, "kCSD column 1 shank 0 (channels 1-8): cv, R 0.23 mm, lambda 0.001"), ...
    'a kCSD record: the depth step, and the R and lambda chosen for each column');
mKn = mK;
mKn.processing.signals = rmfield(mKn.processing.signals, 'csd');
check(~contains(flat(PipelineDiagram.manifest(mKn, Level="parameters")), "CSD method"), 'a record without a CSD shows no CSD rows');

fprintf('\n%d passed, %d failed\n', nPass, nFail);
end


function h = appliedICAWith(src, field, value)
%appliedICAWith  SRC.appliedICA() with its dataset's ArtifactConfig.ICA.(FIELD) = VALUE, the config put back after.
d = src.Dataset;
a0 = d.ArtifactConfig;
a = a0;
a.ICA.(field) = value;
d.ArtifactConfig = a;
h = src.appliedICA();
d.ArtifactConfig = a0;
end


function s = flat(html)
%flat  A page's text alone, tags dropped, &micro; as u and white space collapsed to one space (a long value wraps in the drawing).
s = strtrim(regexprep(regexprep(replace(string(html), '&micro;', 'u'), '<[^>]*>', ' '), '\s+', ' '));
end


function tf = noICA(html)
%noICA  True when HTML has no ICA text and none of its control names.
tf = ~contains(html, "ICA denoising") && ~contains(html, "ICAEnable") && ~contains(html, "SigICA") ...
    && ~contains(html, "ICA:") && isempty(regexp(html, '\<ICA\>', 'once'));
end


function writeRecording(recDir, name, X, Fs)
%writeRecording  A universal-binary recording (float32, microvolts) of X.
fid = fopen(fullfile(recDir, char(name + ".bin")), 'w', 'ieee-le');   % NAME is a string: [name '.bin'] would be two
fwrite(fid, single(X.'), 'single');
fclose(fid);
BinaryReader.writeDescriptor(recDir, struct('data_file', string(name) + ".bin", 'dtype', "float32", ...
    'n_chan', size(X, 2), 'fs', Fs, 'gain_to_uV', 1, 'offset', 0));
end
