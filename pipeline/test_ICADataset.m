function test_ICADataset()
%test_ICADataset  ICA denoising in EphysDataset's read path (prepareICA, applyICA).
%   Builds universal-binary recordings (recording.json + a float32 or
%   float64 .bin) and checks:
%     1. ICA off: readChunkUV / readWindowUV, the manifest, referenceInfo
%        and detectionSettings are those of a dataset whose ArtifactConfig
%        has no ICA at all, also with components chosen while ICA is off
%     2. the projection in the read: readWindowUV of the whole recording is
%        the recording times P' on the fitted channels (to 1e-9 of its
%        scale) and the recording itself on the excluded and bad channels;
%        readChunkUV over the stream plan, for several chunk sizes, laid
%        end to end, is the window read exactly
%     3. the order with the references: CAR, CMR and the local reference of
%        the denoised read equal the same reference over a second
%        recording, projected beforehand and written to disk;
%        Reference=false reads as stored, Reference=false with Denoise=true
%        the projected recording without a reference
%     4. the state (icaFit with Method "rica"): a second prepareICA and a new
%        object reuse the model (no fit), a fit option fits again and voids
%        the choice with a warning (ICA.Tolerance: a value set fits another
%        model, the method's own typed in, rica's here and Picard's below,
%        keeps the model fitted with NaN, its key and the choice made on
%        it), components chosen by hand locking their model (a fit option
%        changed: no fit, the choice, manifest and <Name>_ica.mat unchanged,
%        held and read back by a new object; the model missing refused with
%        CuratedModelMissing; only Refresh, Fit again, replaces it), the
%        model a choice by hand was made on kept as
%        <Name>_ica_<key>.mat with the choice before a refit or a given model
%        writes over <Name>_ica.mat (not for a suggested choice; when it
%        cannot be kept, <Name>_ica.mat is not written over), the manifest
%        round trip, Selection
%        "auto" suggests and writes the manifest, Selection "manual" with no
%        choice is a problem (icaProblems) that toBin refuses while a read
%        returns the recording without ICA; under "auto" a hand-made choice
%        a refit voids is not replaced by a suggestion and stops toBin;
%        icaHash is a pure query; Picard when it is on the path, with
%        ICA.Device: "cpu" by default, kept out of the fingerprint (a
%        change keeps the model), "gpu" reaching the fit (on the GPU with
%        canUseGPU, else the warning icaFit:NoGPU), a bad value refused;
%        ICA.MaxIterations reaching Picard's fit (a limit too low is
%        icaFit:NotConverged naming the setting, a higher one gives the same
%        model and key), kept out of the fingerprint, a bad value refused;
%        ICA.KeepUnconverged (MaxIterations 2): the fit kept with converged
%        false and the warning, saved with converged and maxIterations
%        beside it, reused held and from the file while the options keep
%        it, fitted again (and the error) when it goes off, fitted again
%        under another limit (it converges: the default model, the choice
%        voided); a model that converged used whatever it says; the
%        progress: a ProgressFcn of four arguments hears the phases
%        ("sample", "fit") and done/total never goes back, and one that
%        throws during the fit stops it with nothing kept
%     5. icaRecord and icaHash: off, the hash following ICARemove and the
%        model's key, UR and AR rebuilding P, the compact record
%     6. toBin end to end: its .bin is the projected, referenced recording
%        times its scale, and a .bin made under another ICARemove is not
%        reused
%     7. ICA.Groups and ICA.TaperUm: "all" leaves the fingerprint as before
%        the option; "shank" fits each shank of ProbeFile on its own (a
%        model block by block, the fingerprint naming Groups and the
%        probe), DefaultProbeFile stands in for ProbeFile (the same model,
%        reused), the probe written again with other shanks fits again,
%        no probe fits every channel together, bad values are
%        EphysDataset:ICA:Bad; the taper on section 2's model: without a
%        probe the read is unchanged, TaperUm 0 with a probe changes
%        nothing, TaperUm 50 keeps the model and the choice and takes out
%        A(:, R) .* T in the window and chunk reads, icaRecord's AR is
%        tapered and the compact record has taper_um, the hash follows the
%        probe's sites, DefaultProbeFile gives the sites too
%     8. ICA.FitLowpassHz: 0 (the default) leaves the fingerprint as before
%        the option; with the high-pass the fit sample is band-passed
%        between them, alone it is low-passed (each model the one a fit of
%        the whole recording so filtered gives, component for component),
%        another model under another key, reused from <Name>_ica.mat; the
%        measures are taken on the filtered sample (spikeBand about 0 below
%        300 Hz); a low-pass at the Nyquist frequency is
%        EphysDataset:prepareICA:FilterAboveNyquist, one not above the
%        high-pass or below 0 EphysDataset:ICA:Bad
%   Sections 1-3, 5, 6 and 7's taper use a model given to prepareICA (its
%   Model option), so they do not depend on the fit; sections 4, 7 and 8 fit.
%   No Intan files or Python are needed (the Signal Processing and the
%   Statistics and Machine Learning Toolboxes are).
%
%   Usage:  test_ICADataset

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('ICADataset_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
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
nFits = 0;
    function countProgress(~, ~, ~)
        nFits = nFits + 1;   % prepareICA reports only while it fits
    end
heard = [];
    function hearPhase(done, total, info)
        heard(end + 1) = struct('done', done, 'total', total, 'phase', info.phase, 'fraction', info.fraction);
    end
    function stopInFit(info)
        if info.phase == "fit" && info.fraction > 0
            error('test:Canceled', 'canceled by the test');   % as prepareICAInDialog does on Cancel
        end
    end

% --- fixture ----------------------------------------------------------------
Fs = 2000;
nS = 20 * Fs;
nC = 8;
t = (0:nS-1).' / Fs;
rng(7);
common = 150 * sin(2*pi*60*t) + 30 * randn(nS, 1);               % line noise and a broad common noise
X = 6 * randn(nS, nC) + common .* linspace(0.5, 1.5, nC) + [40 -20 0 15 5 -10 25 0];
X(round(7 * Fs) + (1:30), [2 5]) = X(round(7 * Fs) + (1:30), [2 5]) + [500 700];   % a local burst
X = double(single(X));                                            % what the float32 file holds
scale = max(abs(X), [], 'all');
recDir = writeRecording(root, 'icarec', X, Fs, "float32");

% The fitted channels: all but channel 7 (excluded) and 3 (bad).
ch = [1 2 4 5 6 8];
g = numel(ch);
U = eye(g) + 0.3 * randn(g);                                      % a hand-made model
A = inv(U);
M = struct('U', U, 'A', A, 'method', "given");
R = [2 5];
P = eye(g) - A(:, R) * U(R, :);
Xp = X;
Xp(:, ch) = X(:, ch) - (X(:, ch) * U(R, :).') * A(:, R).';       % projected beforehand, independently
projDir = writeRecording(root, 'icaproj', Xp, Fs, "double");      % double: stored as computed

fprintf('\n== 1. ICA off ==\n');
dsA = EphysDataset(recDir);                % a dataset whose config has never heard of ICA
dsA.OutputDir = fullfile(root, 'outA');
aA = rmfield(EphysDataset.defaultArtifactConfig(), 'ICA');
dsA.ArtifactConfig = aA;
dsB = EphysDataset(recDir);                % ICA in the config, off
dsB.OutputDir = fullfile(root, 'outA');
aB = EphysDataset.defaultArtifactConfig();
aB.ICA.Method = "rica";
aB.ICA.Selection = "auto";
dsB.ArtifactConfig = aB;
for d = [dsA dsB]
    d.ReferenceExclude = double.empty(1, 0);
    d.ReferenceExcludeSource = "manual";
end
plan = dsA.streamPlan(MaxChunkSamples=round(3.3 * Fs));
same = true;
for i = 1:numel(plan)
    same = same && isequal(dsA.readChunkUV(plan(i)), dsB.readChunkUV(plan(i)));
end
check(same && isequal(dsA.readWindowUV(123, 4567), dsB.readWindowUV(123, 4567)) ...
    && isequal(dsB.readWindowUV(0, nS), X) && isempty(dsB.ICAState), ...
    'readChunkUV / readWindowUV: the recording as stored, as without ICA; nothing fitted');
mA = rmfield(dsA.manifestStruct(), 'updated');
mB = rmfield(dsB.manifestStruct(), 'updated');
check(isequaln(mA, mB) && ~isfield(mB, 'ica'), 'the manifest is the same, with no ica block');
check(isequaln(dsA.referenceInfo(), dsB.referenceInfo()) && ~isfield(dsB.referenceInfo(), 'ica') ...
    && isequaln(EphysDataset.detectionSettings(aA), EphysDataset.detectionSettings(aB)) ...
    && ~isfield(EphysDataset.detectionSettings(aB), 'ICA'), ...
    'referenceInfo and detectionSettings are the same, without ICA');
for d = [dsA dsB]
    setRef(d, "car", false);
end
check(isequal(dsA.readWindowUV(0, nS), dsB.readWindowUV(0, nS)), 'CAR reads are the same');
dsB.ICARemove = [1 2];                     % a choice kept while ICA is off
dsB.ICARemoveSource = "manual";
check(isequal(dsA.readWindowUV(0, nS), dsB.readWindowUV(0, nS)) ...
    && dsB.icaHash() == "" && isequal(dsB.icaRecord(), struct('enabled', false)) && isempty(dsB.ICAState), ...
    'components chosen while ICA is off change no read, hash or record');
check(isfield(dsB.manifestStruct(), 'ica'), 'the choice itself is kept in the manifest');

fprintf('\n== 2. the projection in the read ==\n');
dsP = EphysDataset(recDir);
dsP.OutputDir = fullfile(root, 'outP');
dsQ = EphysDataset(projDir);               % the recording projected beforehand, no ICA
dsQ.OutputDir = fullfile(root, 'outQ');
for d = [dsP dsQ]
    d.ExcludeChannels = 7;
    d.BadChannels = 3;
    d.BadChannelsSource = "manual";
    d.ReferenceExclude = double.empty(1, 0);
    d.ReferenceExcludeSource = "manual";
    a = d.ArtifactConfig; a.ExcludeBadChannels = true; d.ArtifactConfig = a;
end
setICA(dsP, struct('Enabled', true, 'Method', "rica"));
dsP.ICARemove = R;
dsP.ICARemoveSource = "manual";
stP = dsP.prepareICA(Model=M);
check(isstruct(stP) && isequal(stP.channels, ch) && isequal(stP.U, U) && dsP.ICAModelKey == stP.key ...
    && isfile(fullfile(dsP.OutputDir, "icarec_ica.mat")) && isequal(dsP.ICARemove, R), ...
    'prepareICA(Model=): the given model over the channels kept, cached, the choice on its key');
Y = dsP.readWindowUV(0, nS);
check(isequal(size(Y), [nS nC]) && max(abs(Y(:, ch) - X(:, ch) * P.'), [], 'all') < 1e-9 * scale, ...
    'readWindowUV: the fitted channels times P'' (to 1e-9 of the scale)');
check(isequal(Y(:, [3 7]), X(:, [3 7])), 'the bad and the excluded channel pass through unchanged');
ok = true;
for mcs = [round(1.7 * Fs), 4999, nS]
    planP = dsP.streamPlan(MaxChunkSamples=mcs);
    C = cell(numel(planP), 1);
    for i = 1:numel(planP)
        C{i} = dsP.readChunkUV(planP(i));
    end
    ok = ok && isequal(vertcat(C{:}), Y);
end
check(ok, 'readChunkUV over the stream plan (chunks of 1.7 s, 4999 samples, the whole), laid end to end, is the window read exactly');
check(isequal(dsP.readWindowUV(12345, 678), Y(12345 + (1:678), :)), 'any window is the same rows of the whole read');
dsU = EphysDataset(recDir);                % channel 3 marked bad, ExcludeBadChannels (find them automatically) off
dsU.OutputDir = fullfile(root, 'outUnforced');
dsU.ExcludeChannels = 7;
dsU.BadChannels = 3;
dsU.BadChannelsSource = "manual";
dsU.ReferenceExclude = double.empty(1, 0);
dsU.ReferenceExcludeSource = "manual";
a = dsU.ArtifactConfig; a.ExcludeBadChannels = false; dsU.ArtifactConfig = a;
setICA(dsU, struct('Enabled', true, 'Method', "rica"));
dsU.ICARemove = R;
dsU.ICARemoveSource = "manual";
stU = dsU.prepareICA(Model=M);             % M is over [1 2 4 5 6 8]: a fit over channel 3 too would refuse it
YU = dsU.readWindowUV(0, nS);
check(isequal(dsU.excludedChannels(), [3 7]), 'a channel marked bad is left out of every step while ExcludeBadChannels is off');
check(isequal(stU.channels, ch) && isequal(YU(:, 3), X(:, 3)) ...
    && max(abs(YU(:, ch) - X(:, ch) * P.'), [], 'all') < 1e-9 * scale, ...
    'a channel marked bad is left out of the ICA fit while ExcludeBadChannels is off, and passes through unchanged');

fprintf('\n== 3. the order with the references ==\n');
modes = ["car" "cmr" "car"];
locals = [false false true];
for k = 1:numel(modes)
    for d = [dsP dsQ]
        setRef(d, modes(k), locals(k));
        d.LocalReferenceMap = struct('reference', 1, 'channels', [2 4 5 6 8]);
    end
    YP = dsP.readWindowUV(0, nS);
    YQ = dsQ.readWindowUV(0, nS);
    planP = dsP.streamPlan(MaxChunkSamples=round(2.9 * Fs));
    C = cell(numel(planP), 1);
    for i = 1:numel(planP)
        C{i} = dsP.readChunkUV(planP(i));
    end
    what = upper(modes(k));
    if locals(k); what = "local reference, then CAR"; end
    check(max(abs(YP - YQ), [], 'all') < 1e-9 * scale && max(abs(vertcat(C{:}) - YQ), [], 'all') < 1e-9 * scale, ...
        what + ": ICA, then the reference, is the reference over the recording projected beforehand (window and chunks)");
end
setRef(dsP, "car", false);
check(isequal(dsP.readWindowUV(0, nS, Reference=false), X), 'Reference=false: the recording as stored');
check(max(abs(dsP.readWindowUV(0, nS, Reference=false, Denoise=true) - Xp), [], 'all') < 1e-9 * scale, ...
    'Reference=false, Denoise=true: the projected recording, without a reference');
check(max(abs(dsP.readWindowUV(0, nS, Denoise=false) - (X - mean(X(:, ch), 2))), [], 'all') < 1e-9 * scale, ...
    'Denoise=false: the reference over the recording as stored');
setRef(dsP, "none", false);

fprintf('\n== 5. icaRecord and icaHash ==\n');
check(dsA.icaHash() == "" && isequal(dsA.icaRecord(), struct('enabled', false)), 'off: no hash, enabled false');
h1 = dsP.icaHash();
r = dsP.icaRecord();
check(strlength(h1) == 16 && r.enabled && r.key == stP.key && isequal(r.remove, R) && r.source == "manual" ...
    && isequal(r.channels, ch) && max(abs((eye(g) - r.AR * r.UR) - P), [], 'all') < 1e-12 ...
    && isequal(size(r.varianceRemoved), [1 g]), ...
    'icaRecord: key, remove, source, channels, and UR / AR that rebuild P');
ri = dsP.referenceInfo();
rr = EphysDataset.referenceRecord(ri);
check(isfield(ri, 'ica') && isequaln(ri.ica, r) && isfield(rr, 'ica') && rr.ica.key == stP.key ...
    && rr.ica.remove == "2,5" && ~isfield(rr.ica, 'UR') && ~isfield(rr.ica, 'AR'), ...
    'referenceInfo carries the record; referenceRecord its compact form (key, remove, no UR / AR)');
dsP.ICARemove = 2;
h2 = dsP.icaHash();
dsP.ICARemove = R;
check(h2 ~= h1 && dsP.icaHash() == h1, 'the hash follows ICARemove');
M2 = M;
M2.U = U + 0.01;
M2.A = inv(M2.U);
lastwarn('');
st2 = dsP.prepareICA(Model=M2);
[~, wid] = lastwarn();
check(st2.key ~= stP.key && strcmp(wid, 'EphysDataset:prepareICA:ChoiceVoided') && isempty(dsP.ICARemove) ...
    && dsP.ICARemoveSource == "" && dsP.ICAModelKey == "" && dsP.icaHash() == "", ...
    'another model (Selection "manual"): another key, the choice voided with a warning, no model key, no hash');
dsP.ICARemove = R;
hPure = dsP.icaHash();
check(dsP.ICARemoveSource == "" && dsP.ICAModelKey == "", 'icaHash settles nothing (a pure query)');
dsP.prepareICA();
check(dsP.ICARemoveSource == "manual" && dsP.ICAModelKey == st2.key && dsP.icaHash() ~= h1 && dsP.icaHash() ~= hPure, ...
    'the same components on another model, settled: "manual" (set without a source), its key, another hash');
dsP.prepareICA(Model=M);                   % back to the first model (voids the choice made on M2)
dsP.ICARemove = R;
dsP.ICARemoveSource = "manual";
dsP.prepareICA();
check(dsP.ICAModelKey == stP.key && dsP.icaHash() == h1, 'the first model again: its key, its hash');

fprintf('\n== 6. toBin ==\n');
setRef(dsP, "car", false);
binP = fullfile(root, 'binP', 'p.bin');
info = dsP.toBin(BinFile=binP, Dtype="float32", Scale=4, Reuse=true);
B = readBin(binP, nC);
refCh = dsP.referenceChannels();
Yexp = Xp - mean(Xp(:, refCh), 2);
meta = readJsonFile(fullfile(root, 'binP', 'p.json'));
check(~info.reused && isequal(size(B), [nS nC]) && max(abs(B / 4 - Yexp), [], 'all') < 1e-6 * scale ...
    && isfield(info.reference, 'ica') && isfield(meta.reference, 'ica'), ...
    'toBin: the projected, referenced recording times its scale; the sidecar records the projection');
info2 = dsP.toBin(BinFile=binP, Dtype="float32", Scale=4, Reuse=true);
check(info2.reused, 'the same settings and choice: the .bin is reused');
dsP.ICARemove = 2;
info3 = dsP.toBin(BinFile=binP, Dtype="float32", Scale=4, Reuse=true);
B3 = readBin(binP, nC);
X2 = X;
X2(:, ch) = X(:, ch) - (X(:, ch) * U(2, :).') * A(:, 2).';
check(~info3.reused && max(abs(B3 / 4 - (X2 - mean(X2(:, refCh), 2))), [], 'all') < 1e-6 * scale, ...
    'another ICARemove: the .bin is written again, with that projection');
dsP.ICARemove = R;

fprintf('\n== 4. the state (fitted with rica) ==\n');
nF = 8;
S = randn(nS, nF).^3;                       % heavy-tailed sources
XF = S * (eye(nF) + 0.5 * randn(nF)).' * 10 + 0.5 * randn(nS, nF);
XF = double(single(XF));
fitDir = writeRecording(root, 'icafit', XF, Fs, "float32");
fitOut = fullfile(root, 'outF');
cacheF = fullfile(fitOut, "icafit_ica.mat");
icaF = struct('Enabled', true, 'Method', "rica", 'FitSamples', 4000, 'FitSegmentSec', 0.5);
dsF = EphysDataset(fitDir);
dsF.OutputDir = fitOut;
setICA(dsF, icaF);
dsF.ManualArtifacts = [6.4 6.6];            % inside the second segment (6.5-7 s)
nFits = 0;
st1 = dsF.prepareICA(ProgressFcn=@countProgress);
check(isstruct(st1) && nFits >= 7 && isfile(cacheF) && st1.fit.segments == 4 && st1.fit.segmentSamples == 1000 ...
    && isequal(st1.fit.starts, [0 13000 26000 39000]) && isequal(st1.fit.excludedIntervals, [6.4 6.6]) ...
    && isequal(st1.channels, 1:nF) && size(st1.U, 2) == nF && dsF.ICAModelKey == "", ...
    ['prepareICA: four segments of 0.5 s spread evenly, the manual period noted, cached; no choice, so no model key; ' ...
     'progress at each segment, the fit, each rica fit and the measures']);
heard = struct('done', {}, 'total', {}, 'phase', {}, 'fraction', {});
dsP = EphysDataset(fitDir);
dsP.OutputDir = fullfile(root, 'outProgress');
setICA(dsP, icaF);
dsP.prepareICA(ProgressFcn=@(done, total, ~, info) hearPhase(done, total, info));
ph = string({heard.phase});
overall = [heard.done] ./ [heard.total];
check(numel(heard) >= 7 && all(ph(1:4) == "sample") && all(ph(5:end) == "fit") ...
    && isequal([heard(1:4).fraction], (0:3) / 4) && heard(5).fraction == 0 && heard(end).fraction == 1 ...
    && all(diff(overall) >= 0) && overall(1) == 0 && overall(end) == 1 && abs(overall(5) - 0.25) < 1e-12, ...
    ['a ProgressFcn of four arguments: INFO.phase "sample" then "fit", INFO.fraction 0 to 1 within each; ' ...
     'done/total never goes back, the sample its first quarter']);
dsX = EphysDataset(fitDir);
dsX.OutputDir = fullfile(root, 'outCanceled');
setICA(dsX, icaF);
idX = '';
try
    dsX.prepareICA(ProgressFcn=@(~, ~, ~, info) stopInFit(info));
catch ME
    idX = ME.identifier;
end
check(strcmp(idX, 'test:Canceled') && isempty(dsX.ICAState) && ~isfile(fullfile(dsX.OutputDir, "icafit_ica.mat")), ...
    'a ProgressFcn that throws during the fit (a canceled dialog) stops prepareICA: its error, no model held or cached');
nFits = 0;
stR = dsF.prepareICA(ProgressFcn=@countProgress);
check(nFits == 0 && stR.created == st1.created && isequal(stR.U, st1.U), 'a second call: the model held, no fit');
dsF2 = EphysDataset(fitDir);
dsF2.OutputDir = fitOut;
setICA(dsF2, icaF);
nFits = 0;
stC = dsF2.prepareICA(ProgressFcn=@countProgress);
check(nFits == 0 && stC.created == st1.created && stC.key == st1.key && isequal(stC.U, st1.U), ...
    'a new object: the model read from <Name>_ica.mat, no fit');
check(isnan(dsF.ArtifactConfig.ICA.Tolerance) && st1.options.Tolerance == 1e-6 && ~contains(st1.inputs, "Tolerance"), ...
    'Tolerance NaN (the default): rica''s own 1e-6 is run, and the fingerprint has no Tolerance (as before the option)');
dsT = EphysDataset(fitDir);
dsT.OutputDir = fullfile(root, 'outTolerance');
setICA(dsT, icaF);
setICA(dsT, struct('Tolerance', 1e-4));
nFits = 0;
stT = dsT.prepareICA(ProgressFcn=@countProgress);
check(nFits > 0 && stT.options.Tolerance == 1e-4 && stT.options.Solver.GradientTolerance == 1e-4 ...
    && contains(stT.inputs, """Tolerance""") && stT.key ~= st1.key, ...
    'ICA.Tolerance set: it reaches the fit (icaFit''s Tolerance, rica''s GradientTolerance) and the fingerprint, so another model');
dsTd = EphysDataset(fitDir);               % the method's own typed in (the app's Method's default unticked)
dsTd.OutputDir = fitOut;                   % where st1, fitted with Tolerance NaN, is kept
setICA(dsTd, icaF);
setICA(dsTd, struct('Tolerance', icaSolverDefaults("rica").Tolerance));
dsTd.ICARemove = [1 2];
dsTd.ICARemoveSource = "manual";
dsTd.ICAModelKey = st1.key;                % a choice reviewed on the model fitted with NaN
lastwarn('');
nFits = 0;
stTd = dsTd.prepareICA(ProgressFcn=@countProgress);
[~, widTd] = lastwarn();
check(icaSolverDefaults("rica").Tolerance == st1.options.Tolerance && nFits == 0 && stTd.key == st1.key ...
    && isequal(dsTd.ICARemove, [1 2]) && dsTd.ICAModelKey == st1.key && ~strcmp(widTd, 'EphysDataset:prepareICA:ChoiceVoided'), ...
    ['ICA.Tolerance the method''s own typed in (rica''s 1e-6, icaSolverDefaults, what icaFit runs for NaN): the ' ...
     'fingerprint of NaN, so the model fitted with NaN is reused under its key and the choice made on it is kept']);
dsF.ManualArtifacts = zeros(0, 2);
setICA(dsF, struct('LineHz', 50, 'Selection', "manual", 'Suggest_Breadth', 0.5));
nFits = 0;
dsF.prepareICA(ProgressFcn=@countProgress);
check(nFits == 0, 'the manual periods, LineHz, Selection and the rules keep the model');
dsF.ICARemove = 1;
dsF.ICARemoveSource = "manual";
dsF.prepareICA();
check(isequal(dsF.ICARemove, 1) && dsF.ICAModelKey == st1.key, 'the model held: the choice kept, on its model''s key');
setICA(dsF, struct('FitSamples', 6000));
mBefore = fileread(dsF.manifestFile());
nFits = 0;
stL = dsF.prepareICA(ProgressFcn=@countProgress);
dsL = EphysDataset(fitDir);                % a new object (a run): the locked model read from <Name>_ica.mat
dsL.OutputDir = fitOut;
dsL.applyManifest();
setICA(dsL, icaF);
setICA(dsL, struct('FitSamples', 6000));
stL2 = dsL.prepareICA(ProgressFcn=@countProgress);
check(nFits == 0 && stL.key == st1.key && stL2.key == st1.key && isequal(dsF.ICARemove, 1) && dsF.ICAModelKey == st1.key ...
    && isequal(dsL.ICARemove, 1) && dsL.ICAModelKey == st1.key && isempty(dsL.icaProblems()) ...
    && strcmp(fileread(dsF.manifestFile()), mBefore) && savedKey(cacheF) == st1.key, ...
    ['FitSamples changed, components chosen by hand: the model they were chosen on is locked (held, and read ' ...
     'back by a new object whatever the fingerprint): no fit, the choice, the manifest and <Name>_ica.mat unchanged']);
dsE = EphysDataset(fitDir);                % the locked model missing: refused, nothing fitted or voided
dsE.OutputDir = fullfile(root, 'outMissing');
setICA(dsE, icaF);
dsE.ICARemove = 2;
dsE.ICARemoveSource = "manual";
dsE.ICAModelKey = st1.key;
nFits = 0;
pE = dsE.icaProblems();
check(strcmp(errorId(@() dsE.prepareICA(ProgressFcn=@countProgress)), 'EphysDataset:prepareICA:CuratedModelMissing') ...
    && nFits == 0 && isequal(dsE.ICARemove, 2) && dsE.ICAModelKey == st1.key && isscalar(pE) && contains(pE, "chosen by hand") ...
    && ~isfile(fullfile(dsE.OutputDir, "icafit_ica.mat")), ...
    ['the model chosen on by hand missing: prepareICA refuses (CuratedModelMissing), icaProblems says so, ' ...
     'nothing fitted, the choice kept']);
lastwarn('');
nFits = 0;
st3 = dsF.prepareICA(Refresh=true, ProgressFcn=@countProgress);   % Fit again: the one way to replace it
[~, wid] = lastwarn();
check(nFits > 0 && st3.key ~= st1.key && st3.fit.samplesWanted == 6000 && strcmp(wid, 'EphysDataset:prepareICA:ChoiceVoided') ...
    && isempty(dsF.ICARemove) && dsF.ICARemoveSource == "" && dsF.ICAModelKey == "", ...
    'Fit again (Refresh) under FitSamples 6000: fitted again, another key, the choice voided with a warning (Selection "manual")');
keptF = fullfile(fitOut, "icafit_ica_" + st1.key + ".mat");
kF = struct();
if isfile(keptF); kF = load(keptF); end
cF = load(cacheF, 'key');
check(isfield(kF, 'icaState') && isfield(kF, 'choice') && kF.icaState.key == st1.key && isequal(kF.icaState.U, st1.U) ...
    && isequal(kF.choice.remove, 1) && kF.choice.source == "manual" && kF.choice.model == st1.key ...
    && kF.choice.replacedBy == st3.key && string(cF.key) == st3.key, ...
    ['the model the hand-made choice was made on is kept as <Name>_ica_<key>.mat, with the choice; ' ...
     '<Name>_ica.mat holds the new model']);
% Keeping the old model: given models (no fit), in a folder of their own.
keepOut = fullfile(root, 'outKeepModel');
cacheG = fullfile(keepOut, "icafit_ica.mat");
UG1 = eye(nF) + 0.2 * randn(nF);
UG2 = eye(nF) + 0.2 * randn(nF);
MG1 = struct('U', UG1, 'A', inv(UG1), 'method', "given");
MG2 = struct('U', UG2, 'A', inv(UG2), 'method', "given");
dsG = EphysDataset(fitDir);
dsG.OutputDir = keepOut;
setICA(dsG, icaF);
stG1 = dsG.prepareICA(Model=MG1);
dsG.ICARemove = [1 2];
dsG.ICARemoveSource = "manual";
dsG.prepareICA();
lastwarn('');
stG2 = dsG.prepareICA(Model=MG2);
[wmsg, wid] = lastwarn();
keptG1 = fullfile(keepOut, "icafit_ica_" + stG1.key + ".mat");
kG = struct();
if isfile(keptG1); kG = load(keptG1); end
check(strcmp(wid, 'EphysDataset:prepareICA:ChoiceVoided') && contains(wmsg, "icafit_ica_" + stG1.key + ".mat") ...
    && isfield(kG, 'choice') && isequal(kG.choice.remove, [1 2]) && kG.icaState.key == stG1.key ...
    && savedKey(cacheG) == stG2.key, ...
    'a given model over a hand-made choice: the old model kept with the choice, and the warning names the file');
dsG.ICARemove = 1;
dsG.ICARemoveSource = "suggested";
dsG.ICAModelKey = stG2.key;
dsG.prepareICA(Model=MG1);
check(~isfile(fullfile(keepOut, "icafit_ica_" + stG2.key + ".mat")) && savedKey(cacheG) == stG1.key, ...
    'a suggested choice: the model it was made on is written over, not kept (icaSuggest makes it again)');
dsG.ICARemove = 3;
dsG.ICARemoveSource = "manual";
dsG.ICAModelKey = stG1.key;
delete(keptG1);
mkdir(keptG1);                              % a folder in the way: the old model cannot be kept
said = evalc('dsG.prepareICA(Model=MG2);');   % both warnings print (lastwarn holds only the last)
check(contains(said, "Could not keep the ICA model of icafit") && ~contains(said, "is kept in") ...
    && savedKey(cacheG) == stG1.key ...
    && dsG.ICAState.key == stG2.key, ...
    'the old model cannot be kept: <Name>_ica.mat is not written over (EphysDataset:prepareICA:Keep), the new model only held');
dsF.ICARemove = [1 3];
dsF.ICARemoveSource = "manual";
dsF.ICAModelKey = st3.key;
dsF.writeManifest();
m = EphysDataset.readManifest(dsF.manifestFile());
dsN = EphysDataset(fitDir);
dsN.applyManifest();
check(isfield(m, 'ica') && string(m.ica.remove) == "1,3" && string(m.ica.source) == "manual" ...
    && string(m.ica.model) == st3.key && isequal(dsN.ICARemove, [1 3]) && dsN.ICARemoveSource == "manual" ...
    && dsN.ICAModelKey == st3.key, 'the manifest round trip: remove, source, model');
icaAuto = icaF;
icaAuto.FitSamples = 6000;
icaAuto.Selection = "auto";
dsAu = EphysDataset(fitDir);
dsAu.OutputDir = fitOut;
setICA(dsAu, icaAuto);
nFits = 0;
stAu = dsAu.prepareICA(ProgressFcn=@countProgress);
c = dsAu.ArtifactConfig.ICA;
rules = struct('Breadth', c.Suggest_Breadth, 'CarCorr', c.Suggest_CarCorr, 'LineRatio', c.Suggest_LineRatio, ...
    'Kurtosis', c.Suggest_Kurtosis, 'ArtifactRatio', c.Suggest_ArtifactRatio);
mAu = EphysDataset.readManifest(dsAu.manifestFile());
check(nFits == 0 && dsAu.ICARemoveSource == "suggested" && isequal(dsAu.ICARemove, reshape(double(icaSuggest(stAu, rules)), 1, [])) ...
    && string(mAu.ica.source) == "suggested" && string(mAu.ica.model) == stAu.key && isempty(dsAu.icaProblems()), ...
    'Selection "auto": icaSuggest chooses, marked "suggested", the manifest written; no problem');
icaMan = icaAuto;
icaMan.Selection = "manual";
dsM = EphysDataset(fitDir);
dsM.OutputDir = fitOut;
setICA(dsM, icaMan);
pM = dsM.icaProblems();
check(isscalar(pM) && contains(pM, "not chosen"), 'Selection "manual", nothing chosen: icaProblems says so');
check(isequal(dsM.readWindowUV(0, 500), XF(1:500, :)), ...
    'a read of it is the recording without ICA (nothing is removed until components are chosen)');
check(strcmp(errorId(@() dsM.toBin(BinFile=fullfile(root, 'binM', 'm.bin'))), 'EphysDataset:ICA:Problems') ...
    && ~isfile(fullfile(root, 'binM', 'm.bin')), 'toBin refuses to write it (EphysDataset:ICA:Problems)');
dsNF = EphysDataset(fitDir);               % a fresh output folder: no cached model to hide a fit
dsNF.OutputDir = fullfile(root, 'outNoFit');
setICA(dsNF, icaMan);
dsNF.analyzeArtifacts();
check(isempty(dsNF.ICAState) && ~isfile(fullfile(dsNF.OutputDir, "icafit_ica.mat")), ...
    'analyzeArtifacts with Selection "manual", nothing chosen: no ICA model fitted (the reads take none)');
dsM.ICARemove = 2;
dsM.ICARemoveSource = "manual";
dsM.ICAModelKey = "another-model";
pM = dsM.icaProblems();
check(isscalar(pM) && contains(pM, "chosen by hand on model another-model"), ...
    'a choice made by hand on a model that is not kept: icaProblems says its locked model is missing');
% Selection "auto": a choice made by hand locks its model; only Fit again voids
% it, and a suggestion never replaces it.
dsAu.ICARemove = 1;
dsAu.ICARemoveSource = "manual";
setICA(dsAu, struct('FitSamples', 4000));   % settings that would fit another model
check(isempty(dsAu.icaProblems()), '"auto", components chosen by hand: their model is locked, no problem');
infoL = dsAu.toBin(BinFile=fullfile(root, 'binAuL', 'a.bin'));
check(isfile(fullfile(root, 'binAuL', 'a.bin')) && dsAu.ICAState.key == stAu.key && isequal(dsAu.ICARemove, 1) ...
    && dsAu.ICARemoveSource == "manual" && infoL.reference.ica.key == stAu.key, ...
    'toBin under settings that would fit another model: the locked model and the choice made on it, no fit');
lastwarn('');
dsAu.prepareICA(Refresh=true);               % Fit again
[~, wid] = lastwarn();
stAu2 = dsAu.ICAState;
pAu = dsAu.icaProblems();
idAu = errorId(@() dsAu.toBin(BinFile=fullfile(root, 'binAu', 'a.bin')));
check(strcmp(idAu, 'EphysDataset:ICA:Problems') && ~isfile(fullfile(root, 'binAu', 'a.bin')) ...
    && strcmp(wid, 'EphysDataset:prepareICA:ChoiceVoided') && stAu2.key ~= stAu.key, ...
    'Fit again voids the hand-made choice, and toBin refuses to write');
check(isempty(dsAu.ICARemove) && dsAu.ICARemoveSource == "" && dsAu.ICAModelKey == stAu.key ...
    && isscalar(pAu) && contains(pAu, "voided"), ...
    '"auto": the voided hand-made choice is not replaced by a suggestion; the old key marks it; icaProblems says so');
dsAu.prepareICA();
check(isempty(dsAu.ICARemove) && dsAu.ICARemoveSource == "" && isequal(dsAu.readWindowUV(0, 500), XF(1:500, :)) ...
    && dsAu.icaHash() == "", 'a second call suggests nothing either; reads take nothing out');
dsAu.ICARemove = 2;
dsAu.ICARemoveSource = "manual";
dsAu.ICAModelKey = stAu2.key;               % chosen again on the model at hand
check(isempty(dsAu.icaProblems()), 'chosen again on the model at hand: no problem');
if usePicard()
    dsPic = EphysDataset(fitDir);
    dsPic.OutputDir = fullfile(root, 'outPicard');
    setICA(dsPic, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5));
    stPic = dsPic.prepareICA();
    check(string(stPic.method) == "picard" && size(stPic.U, 2) == nF && stPic.key ~= st1.key ...
        && stPic.options.Device == "cpu", ...
        'Method "picard": fitted with Picard (on the CPU, ICA.Device''s default), under a key of its own');
    setICA(dsPic, struct('Device', "gpu"));
    nFits = 0;
    stPicG = dsPic.prepareICA(ProgressFcn=@countProgress);
    dsPicN = EphysDataset(fitDir);
    dsPicN.OutputDir = dsPic.OutputDir;
    setICA(dsPicN, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5, 'Device', "gpu"));
    stPicN = dsPicN.prepareICA(ProgressFcn=@countProgress);
    check(nFits == 0 && stPicG.key == stPic.key && stPicN.key == stPic.key && ~contains(stPic.inputs, "Device"), ...
        'ICA.Device changed: the model held, and the one in <Name>_ica.mat, kept with its key (Device is not in the fingerprint)');
    setICA(dsPic, struct('Tolerance', icaSolverDefaults("picard").Tolerance));
    nFits = 0;
    stPicT = dsPic.prepareICA(ProgressFcn=@countProgress);
    check(stPic.options.Tolerance == icaSolverDefaults("picard").Tolerance && nFits == 0 && stPicT.key == stPic.key, ...
        'ICA.Tolerance Picard''s own typed in (1e-7): the model fitted with NaN is kept, with its key');
    setICA(dsPic, struct('Tolerance', NaN));
    dsG = EphysDataset(fitDir);
    dsG.OutputDir = fullfile(root, 'outGPU');
    setICA(dsG, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5, 'Device', "gpu"));
    lastwarn('');
    wState = warning('off', 'icaFit:NoGPU');
    stG = dsG.prepareICA();
    warning(wState);
    [~, wid] = lastwarn;
    if canUseGPU()
        dU = max(abs(stG.U - stPic.U), [], 'all') / max(abs(stPic.U), [], 'all');
        check(stG.options.Device == "gpu" && isempty(wid) && dU < 1e-6, sprintf(['ICA.Device "gpu" reaches the ' ...
            'fit: fitted on the GPU (options.Device "gpu"), the CPU''s model to rounding (max |U difference| %.2g)'], dU));
    else
        check(stG.options.Device == "cpu" && strcmp(wid, 'icaFit:NoGPU') && isequal(stG.U, stPic.U), ...
            'ICA.Device "gpu" without a GPU MATLAB can use: warning icaFit:NoGPU, fitted on the CPU');
    end
    setICA(dsG, struct('Device', "npu"));
    idD = '';
    try
        dsG.prepareICA(Refresh=true);
    catch ME
        idD = ME.identifier;
    end
    check(strcmp(idD, 'EphysDataset:ICA:Bad'), 'ICA.Device other than "cpu" or "gpu": EphysDataset:ICA:Bad');
    check(isnan(dsPic.ArtifactConfig.ICA.MaxIterations) && stPic.options.MaxIterations == 500 ...
        && ~contains(stPic.inputs, "MaxIterations"), ...
        'MaxIterations NaN (the default): Picard''s own 500 is run, and the fingerprint has no MaxIterations');
    dsIt = EphysDataset(fitDir);
    dsIt.OutputDir = fullfile(root, 'outMaxIter');
    setICA(dsIt, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5, 'MaxIterations', 2));
    idI = '';
    msgI = "";
    try
        dsIt.prepareICA();
    catch ME
        idI = ME.identifier;
        msgI = string(ME.message);
    end
    check(strcmp(idI, 'icaFit:NotConverged') && contains(msgI, "in 2 iterations") && contains(msgI, "ICA.MaxIterations") ...
        && isempty(dsIt.ICAState), ...
        'ICA.MaxIterations reaches the fit: a limit too low is icaFit:NotConverged, whose message names the setting; nothing held');
    setICA(dsIt, struct('MaxIterations', 5000));
    stIt = dsIt.prepareICA();
    check(stIt.options.MaxIterations == 5000 && stIt.options.Solver.maxiter == 5000 ...
        && ~contains(stIt.inputs, "MaxIterations") && stIt.key == stPic.key, ...
        'a higher limit: the fit stops where it converged before, so the same model under the same key');
    setICA(dsIt, struct('MaxIterations', NaN));
    nFits = 0;
    stIt2 = dsIt.prepareICA(ProgressFcn=@countProgress);
    check(nFits == 0 && stIt2.key == stIt.key && stIt2.options.MaxIterations == 5000, ...
        'ICA.MaxIterations changed: the model held is kept (not in the fingerprint), with the limit it was fitted under');
    setICA(dsIt, struct('MaxIterations', 2.5));
    idB = '';
    try
        dsIt.prepareICA(Refresh=true);
    catch ME
        idB = ME.identifier;
    end
    check(strcmp(idB, 'EphysDataset:ICA:Bad'), 'ICA.MaxIterations not a whole number: EphysDataset:ICA:Bad');

    % ICA.KeepUnconverged: a fit that did not converge kept, cached, and used only while the options keep it
    dsK = EphysDataset(fitDir);
    dsK.OutputDir = fullfile(root, 'outKeep');
    setICA(dsK, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5, ...
        'MaxIterations', 2, 'KeepUnconverged', true));
    cacheK = fullfile(dsK.outputFolder(), dsK.Name + "_ica.mat");
    lastwarn('');
    stK = dsK.prepareICA();
    [~, wid] = lastwarn();
    S = load(cacheK, 'converged', 'maxIterations', 'key');
    check(strcmp(wid, 'icaFit:NotConverged') && ~stK.converged && contains(stK.convergence.message, "did not converge") ...
        && stK.options.MaxIterations == 2 && stK.key ~= stPic.key && isequal(dsK.ICAState.key, stK.key) ...
        && isequal(S.converged, false) && S.maxIterations == 2 && S.key == stK.key ...
        && ~contains(stK.inputs, "KeepUnconverged"), ...
        ['ICA.KeepUnconverged on, MaxIterations 2: the fit is kept (converged false, the warning), held, and saved ' ...
         'with converged and maxIterations beside it; its key is its own; the fingerprint has no KeepUnconverged']);
    nFits = 0;
    stK2 = dsK.prepareICA(ProgressFcn=@countProgress);
    dsKN = EphysDataset(fitDir);
    dsKN.OutputDir = dsK.OutputDir;
    setICA(dsKN, struct('Enabled', true, 'Method', "picard", 'FitSamples', 4000, 'FitSegmentSec', 0.5, ...
        'MaxIterations', 2, 'KeepUnconverged', true));
    stKN = dsKN.prepareICA(ProgressFcn=@countProgress);
    check(nFits == 0 && stK2.key == stK.key && stKN.key == stK.key && ~stKN.converged, ...
        'a model kept though it did not converge is reused while the options keep it: held, and from <Name>_ica.mat');
    dsK.ICARemove = 1;
    dsK.ICARemoveSource = "manual";
    dsK.ICAModelKey = stK.key;
    check(isempty(dsK.icaProblems()), 'components chosen on the kept model: no problem');
    setICA(dsK, struct('KeepUnconverged', false));
    setICA(dsKN, struct('KeepUnconverged', false));
    dsKN.ICARemove = 1;
    dsKN.ICARemoveSource = "manual";
    dsKN.ICAModelKey = stK.key;
    pK = dsKN.icaProblems();   % nothing held: the locked model's small variables, from <Name>_ica.mat
    nFits = 0;
    idK = '';
    try
        stKL = dsK.prepareICA(ProgressFcn=@countProgress);
    catch ME
        idK = ME.identifier;
    end
    check(isempty(idK) && nFits == 0 && stKL.key == stK.key && isempty(pK) && isequal(dsK.ICARemove, 1) ...
        && dsK.ICAModelKey == stK.key, ...
        ['KeepUnconverged turned off, components chosen by hand on the kept model: that model is locked, used ' ...
         'as it is (no fit, no error), the choice stays; icaProblems sees no problem']);
    setICA(dsK, struct('KeepUnconverged', true, 'MaxIterations', NaN));
    nFits = 0;
    stKL2 = dsK.prepareICA(ProgressFcn=@countProgress);
    check(nFits == 0 && stKL2.key == stK.key && isequal(dsK.ICARemove, 1), ...
        'another limit, still locked: the model chosen on by hand is kept, no fit');
    dsK.ICARemove = double.empty(1, 0);       % no choice: the lock is gone
    dsK.ICARemoveSource = "";
    dsK.ICAModelKey = "";
    stK3 = dsK.prepareICA();
    check(stK3.converged && stK3.key == stPic.key, ...
        ['no choice by hand, another limit (NaN: Picard''s 500) under KeepUnconverged: fitted again, it converges, ' ...
         'the model of the default settings (its key)']);
    S = load(cacheK, 'converged', 'maxIterations');
    nFits = 0;
    setICA(dsK, struct('KeepUnconverged', false));
    stK4 = dsK.prepareICA(ProgressFcn=@countProgress);
    check(isequal(S.converged, true) && nFits == 0 && stK4.key == stPic.key, ...
        'a model that converged is saved so, and used whatever KeepUnconverged says (no fit)');
    setICA(dsK, struct('KeepUnconverged', 2));
    idB = '';
    try
        dsK.prepareICA();
    catch ME
        idB = ME.identifier;
    end
    check(strcmp(idB, 'EphysDataset:ICA:Bad'), 'ICA.KeepUnconverged not true or false: EphysDataset:ICA:Bad');
else
    fprintf('  (skipped: Picard is not on the path, usePicard)\n');
end

fprintf('\n== 7. ICA.Groups "shank" and ICA.TaperUm ==\n');
check(~contains(st1.inputs, "Groups") && ~contains(st1.inputs, "probe") && ~isfield(st1, 'groups'), ...
    'Groups "all" (the default): the fingerprint has neither Groups nor a probe, as before the option; one model of every channel');
SS = randn(nS, nF).^3;                                            % each shank its own sources
MS = blkdiag(eye(4) + 0.5 * randn(4), eye(4) + 0.5 * randn(4));
XS = double(single(SS * MS.' * 10 + 0.5 * randn(nS, nF)));
shankDir = writeRecording(root, 'icashank', XS, Fs, "float32");
probeA = fullfile(root, 'probeA.json');
pA = makeSyntheticProbe(nF, SitesPerShank=4, File=probeA);        % two shanks: channels 1-4 (kcoords 0), 5-8 (1)
icaS = icaF;
icaS.Groups = "shank";
dsS = EphysDataset(shankDir);
dsS.OutputDir = fullfile(root, 'outShank');
dsS.ProbeFile = probeA;
setICA(dsS, icaS);
nFits = 0;
stS = dsS.prepareICA(ProgressFcn=@countProgress);
chS = stS.channels;
in0 = stS.group == 1;
blockS = all(stS.U(in0, chS > 4) == 0, 'all') && all(stS.U(~in0, chS <= 4) == 0, 'all');
check(nFits > 0 && isequal(stS.groups, [0 1]) && isequal(stS.groups(stS.channelGroup), pA.kcoords(chS)) && blockS ...
    && stS.nComponents == numel(chS) && contains(stS.inputs, '"Groups":"shank"') && contains(stS.inputs, "probeA.json"), ...
    ['Groups "shank": each shank of ProbeFile (kcoords 0, 1) fitted on its own, the components of each on its ' ...
     'channels only; the fingerprint names Groups and the probe']);
dsS2 = EphysDataset(shankDir);
dsS2.OutputDir = dsS.OutputDir;
dsS2.DefaultProbeFile = probeA;            % no probe of its own: the pipeline's default
setICA(dsS2, icaS);
nFits = 0;
stS2 = dsS2.prepareICA(ProgressFcn=@countProgress);
LD = dsS2.channelLayout();
check(nFits == 0 && stS2.key == stS.key && isequal(stS2.groups, [0 1]) && LD.hasProbe && isequal(LD.shank, pA.kcoords), ...
    ['DefaultProbeFile stands in for ProbeFile (channelLayout, the shanks): the same probe, the same model, ' ...
     'reused from <Name>_ica.mat']);
pB = makeSyntheticProbe(nF, SitesPerShank=2, File=probeA);        % the same file, written again with four shanks
dsS3 = EphysDataset(shankDir);
dsS3.OutputDir = dsS.OutputDir;
dsS3.ProbeFile = probeA;
setICA(dsS3, icaS);
nFits = 0;
lastwarn('');
stS3 = dsS3.prepareICA(ProgressFcn=@countProgress);
check(nFits > 0 && isequal(stS3.groups, [0 1 2 3]) && isequal(stS3.groups(stS3.channelGroup), pB.kcoords(stS3.channels)) ...
    && stS3.key ~= stS.key, 'the probe file written again with other shanks: fitted again on those, another key');
dsS4 = EphysDataset(shankDir);
dsS4.OutputDir = fullfile(root, 'outNoProbe');
setICA(dsS4, icaS);
stS4 = dsS4.prepareICA();
check(~isfield(stS4, 'groups') && stS4.nComponents == numel(stS4.channels) && contains(stS4.inputs, '"probe":""'), ...
    'Groups "shank" without a probe: every channel fitted together (one group)');
for bad = {struct('Groups', "probe"), struct('TaperUm', -5), struct('TaperUm', Inf)}
    setICA(dsS4, bad{1});
    idB = '';
    try
        dsS4.prepareICA(Refresh=true);
    catch ME
        idB = ME.identifier;
    end
    check(strcmp(idB, 'EphysDataset:ICA:Bad'), sprintf('ICA.%s %s: EphysDataset:ICA:Bad', ...
        string(fieldnames(bad{1})), string(struct2cell(bad{1}))));
    setICA(dsS4, struct('Groups', "shank", 'TaperUm', 0));
end

% The taper on section 2's recording and model (fitted channels [1 2 4 5 6 8], components 2 and 5 taken out).
dsT = EphysDataset(recDir);
dsT.OutputDir = fullfile(root, 'outTaper');
dsT.ExcludeChannels = 7;
dsT.BadChannels = 3;
dsT.BadChannelsSource = "manual";
dsT.ReferenceExclude = double.empty(1, 0);
dsT.ReferenceExcludeSource = "manual";
a = dsT.ArtifactConfig; a.ExcludeBadChannels = true; dsT.ArtifactConfig = a;
setICA(dsT, struct('Enabled', true, 'Method', "rica"));
setRef(dsT, "none", false);
dsT.ICARemove = R;
dsT.ICARemoveSource = "manual";
stT = dsT.prepareICA(Model=M);
h0 = dsT.icaHash();
r0 = dsT.icaRecord();
Y0 = dsT.readWindowUV(0, nS);
setICA(dsT, struct('TaperUm', 50));
check(isequal(dsT.readWindowUV(0, nS), Y0) && dsT.icaHash() ~= h0, ...
    'TaperUm 50 without a probe: no site positions, so the read is the one without a taper (the hash names the taper)');
probeP = fullfile(root, 'probeP.json');
pP = makeSyntheticProbe(nC, File=probeP);                         % one shank of 8 sites, 25 um apart
setICA(dsT, struct('TaperUm', 0));
dsT.ProbeFile = probeP;
check(dsT.icaHash() == h0 && isequaln(dsT.icaRecord(), r0) && isequal(dsT.readWindowUV(0, nS), Y0), ...
    'a probe and TaperUm 0: the hash, the record and the read as without a probe');
setICA(dsT, struct('TaperUm', 50));
xyP = [pP.xc(ch).', pP.yc(ch).'];
[~, URt, ARt, Tt] = icaProjection(stT, R, TaperUm=50, Positions=xyP);
Xt = X;
Xt(:, ch) = X(:, ch) - (X(:, ch) * URt.') * ARt.';
Yt = dsT.readWindowUV(0, nS);
check(dsT.ICAModelKey == stT.key && isequal(dsT.ICARemove, R) && max(abs(Yt - Xt), [], 'all') < 1e-9 * scale ...
    && max(abs(Yt - Y0), [], 'all') > 1e-3 * scale && any(Tt < 0.5, 'all') && isequal(Yt(:, [3 7]), X(:, [3 7])), ...
    ['TaperUm 50 on the probe: the model and the choice kept; the read takes out A(:, R) .* T, T from the ' ...
     'probe''s sites (icaProjection), the bad and excluded channels unchanged']);
planT = dsT.streamPlan(MaxChunkSamples=round(2.3 * Fs));
C = cell(numel(planT), 1);
for i = 1:numel(planT)
    C{i} = dsT.readChunkUV(planT(i));
end
check(isequal(vertcat(C{:}), Yt), 'readChunkUV under the taper, laid end to end, is the window read exactly');
rt = dsT.icaRecord();
ct = EphysDataset.icaCompactRecord(rt);
hT = dsT.icaHash();
check(isequal(rt.UR, URt) && isequal(rt.AR, ARt) && ct.taper_um == 50 && hT ~= h0 ...
    && ~isfield(EphysDataset.icaCompactRecord(r0), 'taper_um'), ...
    'icaRecord: UR and the tapered AR; the compact record has taper_um (none without a taper); another hash');
probeP2 = fullfile(root, 'probeP2.json');
makeSyntheticProbe(nC, Pitch=50, File=probeP2);
dsT.ProbeFile = probeP2;
hT2 = dsT.icaHash();
dsT.ProbeFile = "";
dsT.DefaultProbeFile = probeP;
check(hT2 ~= hT && dsT.icaHash() == hT && isequal(dsT.readWindowUV(0, nS), Yt), ...
    'the hash follows the probe''s sites (another pitch: another hash); DefaultProbeFile gives the taper its sites too');
setICA(dsT, struct('TaperUm', 0));
check(dsT.icaHash() == h0 && isequal(dsT.readWindowUV(0, nS), Y0), 'TaperUm 0 again: the hash and the read without a taper');

fprintf('\n== 8. ICA.FitLowpassHz ==\n');
check(~contains(st1.inputs, "FitLowpassHz") && st1.fit.lowpassHz == 0 && st1.fit.highpassHz == 1, ...
    'FitLowpassHz 0 (the default): no low-pass, and the fingerprint has no FitLowpassHz (as before the option)');
icaL = struct('Enabled', true, 'Method', "rica", 'FitSamples', 16000, 'FitSegmentSec', 0.5, 'FitLowpassHz', 250);
dsL = EphysDataset(fitDir);
dsL.OutputDir = fullfile(root, 'outLowpass');
setICA(dsL, icaL);
nFits = 0;
stL = dsL.prepareICA(ProgressFcn=@countProgress);
segL = stL.fit.segmentSamples;
XL = dsL.filterContinuous(XF, Type="bandpass", Cutoff=[1 250], Fs=Fs);   % the whole recording, band-passed
rowsL = reshape(stL.fit.starts + (1:segL).', [], 1);                     % the segments' rows, 1-based
mL = icaFit(XL(rowsL, :), Fs=Fs, Method="rica", SegmentSamples=segL, LineHz=60);
unit = @(V) V ./ vecnorm(V, 2, 2);
sameL = size(mL.U, 1) == size(stL.U, 1) && all(max(abs(unit(mL.U) * unit(stL.U).'), [], 2) > 0.999);
check(nFits > 0 && stL.fit.highpassHz == 1 && stL.fit.lowpassHz == 250 && contains(stL.inputs, """FitLowpassHz"":250") ...
    && stL.key ~= st1.key && sameL, ...
    ['FitLowpassHz 250 with FitHighpassHz 1: the sample band-passed between them (the model the same, component ' ...
     'for component, as one fitted on the whole recording band-passed), in the fingerprint, another model']);
check(min(st1.measures.spikeBand) > 0.5 && max(stL.measures.spikeBand) < 0.05, ...
    sprintf(['the measures are taken on the filtered sample: spikeBand %.2f at least without the low-pass, at ' ...
     'most %.3f with it at 250 Hz'], min(st1.measures.spikeBand), max(stL.measures.spikeBand)));
dsL2 = EphysDataset(fitDir);
dsL2.OutputDir = dsL.OutputDir;
setICA(dsL2, icaL);
nFits = 0;
stL2 = dsL2.prepareICA(ProgressFcn=@countProgress);
check(nFits == 0 && stL2.key == stL.key, 'the same low-pass: the model read back from <Name>_ica.mat, no fit');
dsL0 = EphysDataset(fitDir);
dsL0.OutputDir = fullfile(root, 'outLowpassOnly');
setICA(dsL0, icaL);
setICA(dsL0, struct('FitHighpassHz', 0));
stL0 = dsL0.prepareICA();
XL0 = dsL0.filterContinuous(XF, Type="lowpass", Cutoff=250, Fs=Fs);
mL0 = icaFit(XL0(rowsL, :), Fs=Fs, Method="rica", SegmentSamples=segL, LineHz=60);
check(stL0.fit.highpassHz == 0 && stL0.fit.lowpassHz == 250 && stL0.key ~= stL.key && isequal(stL0.fit.starts, stL.fit.starts) ...
    && all(max(abs(unit(mL0.U) * unit(stL0.U).'), [], 2) > 0.999) && max(stL0.measures.spikeBand) < 0.05, ...
    'FitLowpassHz 250 with FitHighpassHz 0: the sample low-passed only (as the whole recording low-passed), another model');
dsN = EphysDataset(fitDir);
dsN.OutputDir = fullfile(root, 'outLowpassNyquist');
setICA(dsN, icaL);
setICA(dsN, struct('FitLowpassHz', Fs / 2));
idN = errorId(@() dsN.prepareICA());
setICA(dsN, struct('FitLowpassHz', 0.5));                                 % not above FitHighpassHz 1
idB1 = errorId(@() dsN.prepareICA());
setICA(dsN, struct('FitLowpassHz', -1));
idB2 = errorId(@() dsN.prepareICA());
check(strcmp(idN, 'EphysDataset:prepareICA:FilterAboveNyquist') && strcmp(idB1, 'EphysDataset:ICA:Bad') ...
    && strcmp(idB2, 'EphysDataset:ICA:Bad') && isempty(dsN.ICAState), ...
    ['FitLowpassHz at the Nyquist frequency: EphysDataset:prepareICA:FilterAboveNyquist; not above FitHighpassHz, ' ...
     'or below 0: EphysDataset:ICA:Bad; nothing fitted']);

fprintf('\n%d passed, %d failed\n', nPass, nFail);
if nFail > 0
    error('test_ICADataset:Failures', '%d checks failed.', nFail);
end
end


function recDir = writeRecording(root, name, X, Fs, dtype)
%writeRecording  A universal-binary recording of X (microvolts), stored as
%   DTYPE: "float32" (single) or "double" (as computed).
recDir = fullfile(root, name);
mkdir(recDir);
fid = fopen(fullfile(recDir, [name '.bin']), 'w', 'ieee-le');
if dtype == "double"
    fwrite(fid, X.', 'double');
else
    fwrite(fid, single(X.'), 'single');
end
fclose(fid);
BinaryReader.writeDescriptor(recDir, struct('data_file', string(name) + ".bin", 'dtype', dtype, ...
    'n_chan', size(X, 2), 'fs', Fs, 'gain_to_uV', 1, 'offset', 0));
end


function B = readBin(file, nChan)
%readBin  A float32 .bin as [nSamples x nChan] double.
fid = fopen(file, 'r', 'ieee-le');
B = fread(fid, [nChan, Inf], 'single=>double').';
fclose(fid);
end


function setICA(ds, fields)
%setICA  Set FIELDS of DS's ArtifactConfig.ICA.
a = EphysDataset.normalizeArtifactConfig(ds.ArtifactConfig);
for f = string(fieldnames(fields)).'
    a.ICA.(f) = fields.(f);
end
ds.ArtifactConfig = a;
end


function setRef(ds, mode, local)
%setRef  DS's common reference MODE and its local reference (on: LOCAL).
a = ds.ArtifactConfig;
a.Reference = mode;
a.LocalReference = local;
ds.ArtifactConfig = a;
end


function k = savedKey(file)
%savedKey  The key saved beside the model in an <Name>_ica.mat FILE.
S = load(file, 'key');
k = string(S.key);
end


function id = errorId(fcn)
id = '';
try
    fcn();
catch ME
    id = ME.identifier;
end
end
