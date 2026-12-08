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
%        its target; the dataset's state (not reviewed / removed, by hand
%        or suggested) from its properties only; each amplifier signal's
%        head says whether it takes ICA from its <TYPE>_ICA tick, ahead of
%        the reference; Sorting, Spikes and the .bin say they read denoised
%     3. ICA on, the overview: the recording box's own ICA line above the
%        common reference line, and the Signals box naming the signals that
%        take it
%     4. EphysTraceSource: with components removed the key and stamp change
%        with ICARemove; the source read "none" is the recording as
%        stored, so its key does not; the envelope's cache file and header
%        say ICA first ("ICA (2 removed)")
%     5. EphysTraceSource.components: each component's activity is the
%        recording as stored less the mean times U.' .* g, the same read in
%        pieces; its envelope <Name>_envelope_components.dat (one level) is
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

fprintf('\n%d passed, %d failed\n', nPass, nFail);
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
