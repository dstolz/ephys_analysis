function test_DenoiseOrder()
%test_DenoiseOrder  The line noise in every read, and the order of the denoising steps (EphysDataset.applyDenoise).
%   A universal-binary recording (8 channels at 20 kHz, 6 s, float32 uV):
%   each channel's own noise, a broad source (a 7 Hz rhythm and broadband
%   noise) mixed into every channel, and a 60.1 Hz line with harmonics, of
%   a different size on each channel. The line noise is fitted in 0.5 s
%   windows, so a read's margins (lineNoiseMargin) are about 1 s (the
%   settling of removeLineNoise, INFO.MarginRows, in whole rows). Checks:
%     1. readWindowUV and readChunkUV with the line noise on equal, between
%        their margins, one removeLineNoise over the whole recording
%        (windows at the start, the middle and the end); Until,
%        Reference=false and Denoise=true read what they say
%     2. the order with the common reference: line noise then CAR (the
%        default) is CAR over the whole-recording line noise; CAR then
%        line noise is removeLineNoise over the referenced recording; the
%        two differ
%     3. denoiseSteps and Until follow the order and what acts; an order
%        that is not one of the three steps each once, and line-noise
%        options out of range, are refused when read
%     4. the ICA model follows the steps placed before it: its key changes
%        with the line noise (and its options) while the line noise comes
%        before ICA, not once it comes after; the reference before ICA too.
%        A fit (Picard) reads its sample through the steps before ICA
%     5. deriveSignals in another order (one read per chain of steps,
%        taken over every channel): the LFP at the recording's rate is the
%        denoised read of the whole recording; a signal that takes neither
%        ICA nor the reference has only the line noise removed; two
%        signals at once are their single runs; info.denoiseOrder. In the
%        default order the line noise comes from ArtifactConfig. The
%        removed component is all of channel 1, so after ICA that channel
%        holds only rounding, which differs between the reads (double) and
%        deriveSignals (single): the shared line frequency must not
%        depend on it (removeLineNoise leaves such a channel out)
%     6. the hashes: the order only while two steps that act are out of
%        their default order; the line noise in the spikes and sorting
%        hashes only while it is on
%     7. the pipeline diagram draws the line noise and the order
%   Needs the Signal Processing Toolbox; no Intan files. Section 4's fit
%   needs Picard (bundled: usePicard).
%
%   Usage:  test_DenoiseOrder

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('DenoiseOrder_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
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
    function id = errorId(fcn)
        id = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
        end
    end

if ~license('test', 'Signal_Toolbox')
    fprintf('  (skipped: no Signal Processing Toolbox)\n');
    return
end

% --- fixture ----------------------------------------------------------------
Fs = 20000;
nS = 6 * Fs;
nC = 8;
t = (0:nS-1).' / Fs;
rng(47);
src1 = 150 * sin(2*pi*7*t) + 40 * randn(nS, 1);       % broad: a rhythm and broadband noise
g1 = linspace(0.5, 1.5, nC);
lineAmp = 20 + 6 * (1:nC);                           % the line, larger on the later channels
mains = sin(2*pi*60.1*t + 0.3) + 0.3 * sin(2*pi*120.2*t + 1.1) + 0.2 * sin(2*pi*180.3*t + 2);
X = 10 * randn(nS, nC) + src1 * g1 + mains * lineAmp;
X = double(single(X));                               % what the float32 file holds
recDir = writeRecording(root, 'lnrec', X, Fs);
ln = struct('Enabled', true, 'Hz', 60, 'Harmonics', 1:3, 'WindowSec', 0.5);
lnArgs = EphysDataset.lineNoiseArgs(ln);
W = removeLineNoise(X, 'Fs', Fs, 'FirstRow', 1, 'Exclude', zeros(0, 2), lnArgs{:});   % the whole recording at once
near = @(a, b, tol) isequal(size(a), size(b)) && max(abs(double(a(:)) - double(b(:)))) < tol;
rows = @(off, n) off + (1:n);

fprintf('\n== 1. the line noise in every read: margins ==\n');
ds = baseDataset(recDir, fullfile(root, 'out_ln'));
setConfig(ds, LineNoise=ln);
[~, lnInfo] = removeLineNoise(zeros(0, 1), 'Fs', Fs, lnArgs{:});   % its settings alone: no data
check(ds.lineNoiseOn() && ds.lineNoiseMargin() == ceil(lnInfo.MarginRows) && abs(ds.lineNoiseMargin() - Fs) < 0.01 * Fs ...
    && isequal(ds.denoiseSteps(), "LineNoise"), ...
    'the line noise on: margins of removeLineNoise''s MarginRows, about 1 s (0.5 s windows, smoothed over 5); the one step a read takes');
wins = [0, 0.5; 2.3, 0.7; 5.5, 0.5; 3, 1] * Fs;
ok = true;
for k = 1:size(wins, 1)
    R = ds.readWindowUV(wins(k, 1), wins(k, 2));
    ok = ok && near(R, W(rows(wins(k, 1), wins(k, 2)), :), 1e-6);
end
check(ok, 'readWindowUV: each window (the start, the middle, the end) is the whole recording''s line noise removal, between the margins');
plan = ds.streamPlan();
C = ds.readChunkUV(plan(1));
check(near(C, W(rows(plan(1).sampleOffset, size(C, 1)), :), 1e-6), 'readChunkUV: the chunk is the whole recording''s removal');
off = 2 * Fs; n = Fs / 2;
check(near(ds.readWindowUV(off, n, Until="LineNoise"), X(rows(off, n), :), 1e-9) ...
    && near(ds.readWindowUV(off, n, Reference=false), X(rows(off, n), :), 1e-9) ...
    && near(ds.readWindowUV(off, n, Reference=false, Denoise=true), W(rows(off, n), :), 1e-6), ...
    'Until="LineNoise" and Reference=false read the recording as stored; Denoise=true without the reference removes the line noise');
spec = @(Y) abs(fft(Y)) / size(Y, 1) * 2;          % amplitude spectra, per channel (1 s: 1 Hz bins, row 61 = 60 Hz)
a0 = spec(X(rows(off, Fs), :)); a1 = spec(ds.readWindowUV(off, Fs));
check(all(a1(61, :) < 0.1 * a0(61, :)), 'the 60 Hz line is gone from the read (under a tenth of its size on every channel)');

fprintf('\n== 2. the order with the common reference ==\n');
setConfig(ds, LineNoise=ln, Reference="car");
Wr = ds.applyReference(W);                           % the default: the line noise, then CAR
Rw = ds.applyReference(X);
Wrl = removeLineNoise(Rw, 'Fs', Fs, 'FirstRow', 1, 'Exclude', zeros(0, 2), lnArgs{:});   % CAR, then the line noise
check(isequal(ds.denoiseSteps(), ["LineNoise" "Reference"]) && near(ds.readWindowUV(off, n), Wr(rows(off, n), :), 1e-6), ...
    'the default order: the line noise, then CAR (CAR over the whole recording''s removal)');
setConfig(ds, LineNoise=ln, Reference="car", Order=["Reference" "LineNoise" "ICA"]);
R2 = ds.readWindowUV(off, n);
check(isequal(ds.denoiseSteps(), ["Reference" "LineNoise"]) && near(R2, Wrl(rows(off, n), :), 1e-6) ...
    && max(abs(R2 - Wr(rows(off, n), :)), [], 'all') > 1e-3, ...
    'Reference first: removeLineNoise over the referenced recording, which differs from the default order');

fprintf('\n== 3. denoiseSteps, Until and what is refused ==\n');
setConfig(ds, LineNoise=ln, Reference="car", Order=["ICA" "Reference" "LineNoise"]);
check(isequal(ds.denoiseSteps(), ["Reference" "LineNoise"]) && isempty(ds.denoiseSteps(Until="ICA")) ...
    && isequal(ds.denoiseSteps(Until="LineNoise"), "Reference") && isequal(ds.denoiseSteps(Reference=false, Denoise=true), "LineNoise") ...
    && isempty(ds.denoiseSteps(Reference=false)) && isequal(ds.denoiseSteps(Denoise=false), "Reference") ...
    && isempty(ds.denoiseSteps(Denoise=false, Reference=false)), ...
    ['denoiseSteps: the steps that act (ICA off), in the order; Until stops before its step; Reference and Denoise ' ...
     'leave theirs out (Denoise as Reference unless given: the recording as stored)']);
setConfig(ds, LineNoise=ln, Order=["ICA" "ICA" "Reference"]);
check(strcmp(errorId(@() ds.readWindowUV(0, 100)), 'EphysDataset:DenoiseOrder'), 'an order that is not the three steps each once: refused');
setConfig(ds, LineNoise=setfield(ln, 'Harmonics', 0)); %#ok<SFLD>
check(strcmp(errorId(@() ds.readWindowUV(0, 100)), 'EphysDataset:LineNoise:Bad'), 'line-noise options out of range: refused');
setConfig(ds, LineNoise=setfield(ln, 'Enabled', false)); %#ok<SFLD>
check(ds.lineNoiseMargin() == 0 && near(ds.readWindowUV(off, n), X(rows(off, n), :), 1e-9), ...
    'the line noise off: no margin, the read is the recording');

fprintf('\n== 4. the ICA model follows the steps before it ==\n');
A = eye(nC); A(:, 1) = g1.' / norm(g1);
dsI = baseDataset(recDir, fullfile(root, 'out_ica'));
setConfig(dsI, ICA=true);
st0 = giveModel(dsI, A, 1);
setConfig(dsI, ICA=true, LineNoise=ln);
st1 = giveModel(dsI, A, 1);
setConfig(dsI, ICA=true, LineNoise=setfield(ln, 'Hz', 50)); %#ok<SFLD>
st2 = giveModel(dsI, A, 1);
setConfig(dsI, ICA=true, LineNoise=ln, Order=["ICA" "LineNoise" "Reference"]);
st3 = giveModel(dsI, A, 1);
setConfig(dsI, ICA=true, Reference="car", Order=["Reference" "ICA" "LineNoise"]);
st4 = giveModel(dsI, A, 1);
check(~contains(st0.inputs, """before""") && contains(st1.inputs, """before""") && st1.key ~= st0.key ...
    && st2.key ~= st1.key && st3.key == st0.key && contains(st4.inputs, """before""") && st4.key ~= st0.key, ...
    ['the model''s key: the line noise before ICA (and its options) in it, not once ICA comes first; the reference ' ...
     'before ICA too; nothing of them while no step comes before ICA (the key the model had before the order existed)']);
setConfig(dsI, ICA=true, LineNoise=ln);
giveModel(dsI, A, 1);
check(near(dsI.readWindowUV(off, n, Until="ICA"), W(rows(off, n), :), 1e-6), ...
    'Until="ICA": the recording as the model sees it (the line noise removed)');
if exist('usePicard', 'file') == 2 && usePicard()
    dsF = baseDataset(recDir, fullfile(root, 'out_fit'));
    setConfig(dsF, ICA=true, LineNoise=ln);
    a = dsF.ArtifactConfig; a.ICA.FitSamples = 2e4; a.ICA.Selection = "auto"; dsF.ArtifactConfig = a;
    stF = dsF.prepareICA(Refresh=true);
    check(isstruct(stF) && contains(stF.inputs, """before""") && stF.fit.segments > 0 && size(stF.U, 2) == nC, ...
        'a Picard fit with the line noise before ICA: its sample is read through it, and its inputs say so');
else
    fprintf('  (the fit: skipped, no Picard)\n');
end

fprintf('\n== 5. deriveSignals in another order ==\n');
setConfig(dsI, ICA=true, LineNoise=ln, Reference="car", Order=["Reference" "ICA" "LineNoise"]);
giveModel(dsI, A, 1);
lfpA = {'dataTypeOut', "LFP", 'LFP_Fs', Fs};
E = dsI.readWindowUV(0, nS);                         % the whole recording, every step in the order
[Y, ~, I] = dsI.deriveSignals(lfpA{:}, icaSignals="LFP", referenceSignals="LFP");
check(near(Y.LFP, E, 5e-3) && isfield(I, 'denoiseOrder') && I.denoiseOrder == "Reference>ICA>LineNoise" ...
    && I.lineNoise.Enabled && I.LFP.ica && I.LFP.reference == "car", ...
    'Reference, ICA, then the line noise: the LFP at the recording''s rate is the denoised read; info.denoiseOrder says so');
[Yn, ~, In] = dsI.deriveSignals(lfpA{:}, icaSignals=strings(1, 0), referenceSignals=strings(1, 0));
check(near(Yn.LFP, W, 5e-3) && ~(isfield(In.LFP, 'ica') && In.LFP.ica) && In.LFP.reference == "none", ...
    'a signal that takes neither ICA nor the reference: only the line noise removed');
both = {'dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, 'SPIKE_Fs', Inf};
[Yb, ~, ~] = dsI.deriveSignals(both{:}, icaSignals="LFP", referenceSignals="SPIKE");
Ys = dsI.deriveSignals('dataTypeOut', "SPIKE", 'SPIKE_Fs', Inf, icaSignals=strings(1, 0), referenceSignals="SPIKE");
Yl = dsI.deriveSignals(lfpA{:}, icaSignals="LFP", referenceSignals=strings(1, 0));
check(isequal(Yb.LFP, Yl.LFP) && isequal(Yb.SPIKE, Ys.SPIKE), ...
    'two signals in two chains (ICA then the line noise; the reference then the line noise): each is its single run');
dsO = baseDataset(recDir, fullfile(root, 'out_plain'));
setConfig(dsO, LineNoise=ln, Reference="car");
[Yo, ~, Io] = dsO.deriveSignals(lfpA{:}, referenceSignals="LFP");
check(near(Yo.LFP, Wr, 5e-3) && Io.lineNoise.Enabled && ~isfield(Io, 'denoiseOrder'), ...
    'the default order: ArtifactConfig''s line noise taken first, then CAR; no denoiseOrder in info');

fprintf('\n== 6. the hashes ==\n');
c0 = EphysPipelineConfig();
c0.Reference.Mode = "car"; c0.LineNoise.Enabled = true;
c1 = c0; c1.Denoise.Order = ["Reference" "LineNoise" "ICA"];
h = @(c, step) EphysPipeline.configHash(c, step, dsO);
check(h(c0, "signals") ~= h(c1, "signals") && h(c0, "spikes") ~= h(c1, "spikes") && h(c0, "sorting") ~= h(c1, "sorting"), ...
    'two steps that act, out of their default order: the signals, spikes and sorting hashes change');
f0 = EphysPipelineConfig(); f0.Reference.Mode = "car";
f1 = f0; f1.Denoise.Order = ["Reference" "ICA" "LineNoise"];
check(h(f0, "signals") == h(f1, "signals") && h(f0, "spikes") == h(f1, "spikes") && h(f0, "sorting") == h(f1, "sorting"), ...
    'another order while one step acts (the reference): no hash changes, the outputs stay current');
g0 = EphysPipelineConfig(); g1 = g0; g1.LineNoise.Hz = 50;
g2 = g0; g2.LineNoise.Enabled = true;
check(h(g0, "spikes") == h(g1, "spikes") && h(g0, "sorting") == h(g1, "sorting") ...
    && h(g0, "spikes") ~= h(g2, "spikes") && h(g0, "sorting") ~= h(g2, "sorting") && h(g0, "signals") ~= h(g2, "signals"), ...
    'the line noise: in the spikes and sorting hashes only while it is on; in the signals'' as before');

fprintf('\n== 7. the pipeline diagram ==\n');
cD = EphysPipelineConfig(); cD.Reference.Mode = "car"; cD.LineNoise.Enabled = true;
ov = string(PipelineDiagram.overview(cD, dsO));
iL = strfind(ov, "line noise removed: 60 Hz"); iR = strfind(ov, "common reference: average (CAR)");
cD2 = cD; cD2.Denoise.Order = ["Reference" "ICA" "LineNoise"];
ov2 = string(PipelineDiagram.overview(cD2, dsO));
iL2 = strfind(ov2, "line noise removed: 60 Hz"); iR2 = strfind(ov2, "common reference: average (CAR)");
check(isscalar(iL) && isscalar(iR) && iL < iR && isscalar(iL2) && isscalar(iR2) && iR2 < iL2, ...
    'the overview''s recording box lists the line noise and the reference in the order');
dt = string(PipelineDiagram.detail(cD2, dsO));
cOff = EphysPipelineConfig();
check(contains(dt, "Line noise") && contains(dt, "harmonics 1-3") && ~contains(string(PipelineDiagram.detail(cOff, dsO)), ">Line noise<"), ...
    'the detail view: a Line noise box while it is on, none while it is off');
cI = cD2; cI.ICA.Enabled = true;
dI = string(PipelineDiagram.detail(cI, dsO));
cI0 = cD; cI0.ICA.Enabled = true;
dI0 = string(PipelineDiagram.detail(cI0, dsO));
check(contains(dI, "the reference, then ICA denoised") && contains(dI0, "ICA denoised, then the reference") ...
    && contains(dI, "after the references") && contains(dI0, "after the line noise"), ...
    'the detail view says where ICA sits: after the reference when it comes first, before it by default');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_DenoiseOrder:Failures', '%d checks failed.', nFail);
end
end


function recDir = writeRecording(root, name, X, Fs)
%writeRecording  A universal-binary recording (float32, microvolts) of X.
recDir = fullfile(root, name);
mkdir(recDir);
fid = fopen(fullfile(recDir, [name '.bin']), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
BinaryReader.writeDescriptor(recDir, struct('data_file', string(name) + ".bin", 'dtype', "float32", ...
    'n_chan', size(X, 2), 'fs', Fs, 'gain_to_uV', 1, 'offset', 0));
end


function ds = baseDataset(recDir, outDir)
%baseDataset  A dataset on RECDIR writing to OUTDIR, every channel in the reference.
ds = EphysDataset(recDir);
ds.OutputDir = outDir;
ds.ReferenceExclude = [];
ds.ReferenceExcludeSource = "manual";
end


function setConfig(ds, opts)
%setConfig  DS's ArtifactConfig: the line noise, the reference, ICA and the order (the defaults for what is not given).
arguments
    ds
    opts.LineNoise = struct('Enabled', false)
    opts.Reference (1,1) string = "none"
    opts.ICA (1,1) logical = false
    opts.Order = EphysDataset.DenoiseSteps
end
a = ds.ArtifactConfig;
a.LineNoise = EphysDataset.normalizeLineNoise(opts.LineNoise);
a.Reference = opts.Reference;
a.ICA.Enabled = opts.ICA;
a.ICA.Selection = "manual";
a.DenoiseOrder = opts.Order;
ds.ArtifactConfig = a;
end


function st = giveModel(ds, A, remove)
%giveModel  DS's ICA model the known mixing A (U = inv(A)), given to
%   prepareICA (Model) as its settings stand, with the components REMOVE
%   chosen by hand on it.
st = ds.prepareICA(Model=struct('U', A \ eye(size(A, 1)), 'A', A));
ds.ICARemove = remove;
ds.ICARemoveSource = "manual";
ds.ICAModelKey = string(st.key);
end
