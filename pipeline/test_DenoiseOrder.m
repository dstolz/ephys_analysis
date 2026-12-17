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
%        signals at once are their single runs; info.denoiseOrder; with the
%        reference before ICA a signal that takes ICA takes the reference
%        too (and Reference=false keeps it while ICA is read). In the
%        default order the line noise comes from ArtifactConfig. The
%        removed component is all of channel 1, so after ICA that channel
%        holds only rounding, which differs between the reads (double) and
%        deriveSignals (single): the shared line frequency must not
%        depend on it (removeLineNoise leaves such a channel out)
%     6. the hashes: the order only while two steps that act are out of
%        their default order; the line noise in the spikes and sorting
%        hashes only while it is on
%     7. the pipeline diagram draws the line noise and the order; with the
%        reference before ICA it draws the LFP ticked for ICA referenced,
%        and validate warns about it
%     8. where the automatic detection reads ("Detection" in the order):
%        checkDenoiseOrder (three steps put it last), configBefore,
%        detectsBefore, detectionOrderKey; on a recording with a pulse on
%        every channel at once, the detection finds it before the common
%        reference and not after; the ICA key holds the detection's
%        settings only while it comes before ICA, and a fit then leaves
%        the detected periods out (or the ArtifactPeriods given); the
%        hashes and the artifact cache's fingerprint change only while it
%        is before a step that acts; the diagrams say where it reads
%     9. the fill at Detection's place (fillsAtDetection, fillPeriods):
%        placed before the reference, a read fills the pulse with a line
%        before referencing, and the rows outside it are the referenced
%        recording; a window that cuts the period is filled as a wider
%        read; the detection's read and a read as stored keep it; manual
%        periods are filled too; fillPeriods holds the detection, takes
%        the cache when its fingerprint matches (EphysPipeline's
%        artifactFingerprint is the dataset's); before ICA, the read ICA
%        takes (Until="ICA") is filled; last, nothing is
%   Needs the Signal Processing Toolbox; no Intan files. The fits of
%   sections 4 and 8 need Picard (bundled: usePicard).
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
[Yl, ~, Il] = dsI.deriveSignals(lfpA{:}, icaSignals="LFP", referenceSignals=strings(1, 0));
check(isequal(Yb.LFP, Yl.LFP) && isequal(Yb.SPIKE, Ys.SPIKE), ...
    'two signals in two chains (the reference, ICA, the line noise; the reference, the line noise): each is its single run');
check(near(Yl.LFP, E, 5e-3) && Il.LFP.ica && Il.LFP.reference == "car" && ismember("LFP", Il.reference.signals), ...
    ['the reference before ICA: a signal that takes ICA takes the reference first though referenceSignals leaves it ' ...
     'out (the model is fitted on referenced data); info says it is referenced']);
check(isequal(dsI.denoiseSteps(Reference=false, Denoise=true), ["Reference" "ICA" "LineNoise"]) ...
    && isempty(dsI.denoiseSteps(Reference=false, Denoise=true, Until="ICA")) ...
    && isequal(dsI.denoiseSteps(Until="ICA"), "Reference") ...
    && near(dsI.readWindowUV(off, n, Reference=false, Denoise=true), E(rows(off, n), :), 1e-6), ...
    'the reference before ICA: Reference=false keeps it while ICA is taken, and drops it when Until stops before ICA');
setConfig(dsI, ICA=true, LineNoise=ln, Reference="car", Order=["ICA" "Reference" "LineNoise"]);
giveModel(dsI, A, 1);
check(isequal(dsI.denoiseSteps(Reference=false, Denoise=true), ["ICA" "LineNoise"]), ...
    'ICA before the reference: Reference=false drops it');
setConfig(dsI, ICA=true, LineNoise=ln, Reference="car", Order=["Reference" "ICA" "LineNoise"]);
giveModel(dsI, A, 1);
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
r0 = EphysPipelineConfig(); r0.Reference.Mode = "car"; r0.ICA.Enabled = true;
r0.Signals.LFP = true; r0.Signals.LFP_ICA = true; r0.Signals.LFP_Reference = false;
r0.Denoise.Order = ["Reference" "ICA" "LineNoise"];
r1 = r0; r1.Signals.LFP_Reference = true;
r2 = r0; r2.Denoise.Order = EphysDataset.DenoiseSteps;
r3 = r2; r3.Signals.LFP_Reference = true;
check(h(r0, "signals") == h(r1, "signals") && h(r2, "signals") ~= h(r3, "signals"), ...
    ['the reference before ICA: a signal ticked for ICA hashes as referenced, ticked for the reference or not ' ...
     '(the files are the same); ICA first, the reference tick counts']);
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
cI.Signals.Enabled = true; cI.Signals.LFP = true; cI.Signals.LFP_ICA = true; cI.Signals.LFP_Reference = false;
cI0.Signals.Enabled = true; cI0.Signals.LFP = true; cI0.Signals.LFP_ICA = true; cI0.Signals.LFP_Reference = false;
dIL = string(PipelineDiagram.detail(cI, dsO));
dIL0 = string(PipelineDiagram.detail(cI0, dsO));
vI = cI.validate(CheckPaths=false); vI0 = cI0.validate(CheckPaths=false);
warnI = vI(vI.Severity == "warning" & vI.Field == "LFP_Reference", :);
check(~contains(dIL, "not Signals' LFP") && contains(dIL0, "not Signals' LFP") ...
    && height(warnI) == 1 && contains(warnI.Message, "LFP") ...
    && ~any(vI0.Field == "LFP_Reference" & vI0.Severity == "warning"), ...
    ['the reference before ICA: the LFP ticked for ICA takes it too, which the detail view draws and validate warns ' ...
     'about; ICA first, neither']);

fprintf('\n== 8. where the automatic detection reads ==\n');
check(isequal(EphysDataset.DefaultDenoiseOrder, ["LineNoise" "ICA" "Reference" "Detection"]) ...
    && isequal(EphysDataset.checkDenoiseOrder(["Reference" "ICA" "LineNoise"]), ["Reference" "ICA" "LineNoise" "Detection"]) ...
    && isequal(EphysDataset.checkDenoiseOrder(["Detection" "Reference" "ICA" "LineNoise"]), ["Detection" "Reference" "ICA" "LineNoise"]) ...
    && strcmp(errorId(@() EphysDataset.checkDenoiseOrder(["Detection" "ICA" "Reference"])), 'EphysDataset:DenoiseOrder') ...
    && strcmp(errorId(@() EphysDataset.checkDenoiseOrder(["Detection" "ICA" "Reference" "Detection"])), 'EphysDataset:DenoiseOrder'), ...
    'checkDenoiseOrder: the three denoising steps alone put Detection last; any order of the four; anything else refused');
a8 = EphysDataset.defaultArtifactConfig();
a8.Enabled = true; a8.Reference = "car"; a8.LineNoise.Enabled = true;
a8.DenoiseOrder = ["LineNoise" "Detection" "ICA" "Reference"];
b8 = EphysDataset.configBefore(a8, "Detection");
off8 = a8; off8.Enabled = false;
last8 = a8; last8.DenoiseOrder = EphysDataset.DefaultDenoiseOrder;
check(EphysDataset.detectsBefore(a8, "Reference") && EphysDataset.detectsBefore(a8, "ICA") && ~EphysDataset.detectsBefore(a8, "LineNoise") ...
    && ~EphysDataset.detectsBefore(off8, "ICA") && b8.Reference == "none" && ~b8.LocalReference && b8.LineNoise.Enabled ...
    && isequaln(EphysDataset.configBefore(a8, ""), EphysDataset.normalizeArtifactConfig(a8)) ...
    && isequaln(EphysDataset.configBefore(last8, "Detection"), EphysDataset.normalizeArtifactConfig(last8)) ...
    && EphysDataset.detectionOrderKey(a8) == "LineNoise>Detection+fill>Reference" ...
    && EphysDataset.fillsAtDetection(a8) && ~EphysDataset.fillsAtDetection(off8) && ~EphysDataset.fillsAtDetection(last8) ...
    && EphysDataset.detectionOrderKey(off8) == "" && EphysDataset.detectionOrderKey(last8) == "", ...
    ['configBefore turns off the steps from STEP on (nothing in the default order); detectsBefore and ' ...
     'detectionOrderKey only while the detection is on and before a step that acts']);
% A recording with a 2000 uV pulse on every channel at once, 3.00-3.05 s:
% the common reference takes it out whole, so the detection finds it only
% while it reads before the reference.
Xa = 10 * randn(nS, nC);
pulse = rows(3 * Fs, Fs / 20);
Xa(pulse, :) = Xa(pulse, :) + 2000;
Xa = double(single(Xa));
recA = writeRecording(root, 'artrec', Xa, Fs);
dsA = baseDataset(recA, fullfile(root, 'out_art'));
detectOn(dsA);
setConfig(dsA, Reference="car", Order=["Detection" "LineNoise" "ICA" "Reference"]);
check(isequal(dsA.denoiseSteps(), ["Detection" "Reference"]) && isempty(dsA.denoiseSteps(Until="Detection")) ...
    && isequal(dsA.denoiseSteps(Reference=false), strings(1, 0)) ...
    && near(dsA.readWindowUV(off, n, Until="Detection"), Xa(rows(off, n), :), 1e-9), ...
    ['Detection first: every read fills its periods, then is referenced; the detection''s read (Until="Detection") ' ...
     'is the recording as stored, and so is a read as stored (Reference=false)']);
ivFirst = dsA.artifactIntervals();
refFirst = dsA.referenceInfo(Until="Detection");
setConfig(dsA, Reference="car");
ivLast = dsA.artifactIntervals();
check(size(ivFirst, 1) == 1 && all(abs(ivFirst - [3 3.05]) < 2 / Fs) && isempty(ivLast), ...
    'the detection reads where it is placed: before the reference it finds the common pulse; last (the default) the reference has taken it out');
check(string(refFirst.mode) == "none" && string(dsA.referenceInfo(Until="Detection").mode) == "car" ...
    && string(dsA.referenceInfo().mode) == "car", ...
    'referenceInfo(Until="Detection"): what the detection read (unreferenced while it comes first, referenced last)');
% The ICA model's key: the detection's settings in it only while it comes before ICA.
dsK = baseDataset(recA, fullfile(root, 'out_key'));
detectOn(dsK);
setConfig(dsK, ICA=true);
k0 = giveModel(dsK, A, 1).key;
setThreshold(dsK, 600);
k0t = giveModel(dsK, A, 1).key;
setConfig(dsK, ICA=true, Order=["Detection" "LineNoise" "ICA" "Reference"]);
stK1 = giveModel(dsK, A, 1);
setThreshold(dsK, 500);
k2 = giveModel(dsK, A, 1).key;
a = dsK.ArtifactConfig; a.Enabled = false; dsK.ArtifactConfig = a;
k3 = giveModel(dsK, A, 1).key;
check(k0 == k0t && stK1.key ~= k0 && contains(stK1.inputs, """detection""") && contains(stK1.inputs, """fill"":""line""") ...
    && k2 ~= stK1.key && k3 == k0 && ~stK1.fit.detected, ...
    ['the ICA key: the detection''s settings in it only while the detection is on and before ICA (a threshold ' ...
     'then fits again); with it last or off, the key it always had']);
if exist('usePicard', 'file') == 2 && usePicard()
    dsP = baseDataset(recA, fullfile(root, 'out_fitdet'));
    detectOn(dsP);
    setConfig(dsP, ICA=true, Reference="car", Order=["Detection" "LineNoise" "ICA" "Reference"]);
    a = dsP.ArtifactConfig; a.ICA.FitSamples = 2 * nS; a.ICA.Selection = "auto"; dsP.ArtifactConfig = a;
    stP = dsP.prepareICA(Refresh=true);
    exP = stP.fit.excludedIntervals;
    stQ = dsP.prepareICA(Refresh=true, ArtifactPeriods=@() [1 1.2]);
    exQ = stQ.fit.excludedIntervals;
    setConfig(dsP, ICA=true, Reference="car");
    stR = dsP.prepareICA(Refresh=true);
    check(stP.fit.detected && any(all(abs(exP - [3 3.05]) < 2 / Fs, 2)) ...
        && stQ.fit.detected && any(all(abs(exQ - [1 1.2]) < 1e-9, 2)) && ~any(abs(exQ(:, 1) - 3) < 0.01) ...
        && ~stR.fit.detected && isempty(stR.fit.excludedIntervals), ...
        ['Detection before ICA: the fit detects first and leaves the pulse out; ArtifactPeriods (a function) is ' ...
         'used instead of detecting; last, only the manual periods are left out']);
else
    fprintf('  (the fit: skipped, no Picard)\n');
end
% The hashes and the artifact cache's fingerprint.
cH = EphysPipelineConfig(); cH.Reference.Mode = "car"; cH.Artifacts.Enabled = true;
cH.Signals.BlankArtifacts = true; cH.Spikes.ArtifactMode = "erase";
cH2 = cH; cH2.Denoise.Order = ["Detection" "LineNoise" "ICA" "Reference"];
cH3 = cH; cH3.Denoise.Order = ["LineNoise" "ICA" "Reference"];   % as saved before Detection could move
hA = @(c, step) EphysPipeline.configHash(c, step, dsA);
fpA = @(c) EphysPipeline.artifactFingerprint(EphysPipelineConfig.artifactConfig(c.Artifacts, c.Reference, c.ICA, ...
    c.LineNoise, c.Denoise), dsA);
check(hA(cH, "signals") ~= hA(cH2, "signals") && hA(cH, "sorting") ~= hA(cH2, "sorting") && hA(cH, "spikes") ~= hA(cH2, "spikes") ...
    && hA(cH, "signals") == hA(cH3, "signals") && hA(cH, "sorting") == hA(cH3, "sorting") ...
    && fpA(cH) ~= fpA(cH2) && fpA(cH) == fpA(cH3), ...
    ['Detection before the reference: the hashes of the steps that erase the periods, and the cache''s fingerprint, ' ...
     'change; the three steps alone (Detection last) are the default order']);
cH4 = cH; cH4.Reference.Mode = "none"; cH5 = cH4; cH5.Denoise.Order = cH2.Denoise.Order;
check(hA(cH4, "signals") == hA(cH5, "signals") && hA(cH4, "sorting") == hA(cH5, "sorting") && fpA(cH4) == fpA(cH5), ...
    'Detection placed first while no step acts: nothing changes');
% The pipeline diagram says where it reads, only when it is not last.
dD = string(PipelineDiagram.detail(cH2, dsA)); oD = string(PipelineDiagram.overview(cH2, dsA));
dD0 = string(PipelineDiagram.detail(cH, dsA)); oD0 = string(PipelineDiagram.overview(cH, dsA));
cHI = cH2; cHI.ICA.Enabled = true;
cHI0 = cHI; cHI0.Denoise = cH.Denoise;
check(contains(dD, "reads the recording as stored, before the references") && contains(oD, "stored,") ...   % the overview wraps its lines
    && ~contains(dD0, "reads the recording as stored") && ~contains(oD0, "stored,") ...
    && contains(string(PipelineDiagram.detail(cHI, dsA)), "fit leaves out the detected artifact periods too") ...
    && ~contains(string(PipelineDiagram.detail(cHI0, dsA)), "detected artifact periods too"), ...
    'the diagrams say where the detection reads, and that the ICA fit leaves its periods out, only while it is before a step');
check(contains(dD, "fills the periods there") && ~contains(dD0, "fills the periods there"), ...
    'the detail diagram says the detection fills its periods for the steps after it, only while it is before a step');
% The Artifacts branch leaves the run at Detection's place: before the
% reference box with Detection first, after it in the default order; in the
% steps layout the Artifacts tree has no reference box, the Signals tree has.
artAt = @(h) strfind(h, ">Artifacts <span");
refAt = @(h) strfind(h, ">Common average reference<");
cards = split(string(PipelineDiagram.detail(cH2, dsA, Layout="steps")), "<div class=""card"">");
artCard = cards(contains(cards, ">Artifacts <span")); sigCard = cards(contains(cards, ">Signals <span"));
check(artAt(dD) < refAt(dD) && artAt(dD0) > refAt(dD0) ...
    && isscalar(artCard) && ~contains(artCard, "Common average reference") ...
    && ~isempty(sigCard) && contains(sigCard(1), "Common average reference") ...
    && contains(oD, "artifact detection: periods filled") && ~contains(oD0, "periods filled"), ...
    'the diagrams draw the detection at its place in the order: Artifacts branches off before the reference');

fprintf('\n== 9. the fill at Detection''s place ==\n');
% Detection first, then the common reference: the pulse (3.00-3.05 s) is
% filled before the reference, so a read holds no trace of it, and the rows
% outside it are the referenced recording as stored.
dsF = baseDataset(recA, fullfile(root, 'out_fill'));
detectOn(dsF);
setConfig(dsF, Reference="car", Order=["Detection" "LineNoise" "ICA" "Reference"]);
car = @(Y) Y - mean(Y, 2);
wOff = 2.5 * Fs; wN = Fs;                        % 2.5-3.5 s, the pulse inside
Wf = dsF.readWindowUV(wOff, wN);
[ivF, srcF] = dsF.fillPeriods();
inP = ismember(rows(wOff, wN), pulse).';
Rf = car(Xa(rows(wOff, wN), :));
check(size(ivF, 1) == 1 && all(abs(ivF - [3 3.05]) < 2 / Fs) && srcF == "held" ...
    && max(abs(Wf(inP, :)), [], 'all') < 50 && near(Wf(~inP, :), Rf(~inP, :), 1e-9), ...
    ['Detection before the reference: the read detects once and holds it (fillPeriods "held" after), fills the pulse ' ...
     'with a line, then references; the rows outside it are the referenced recording']);
check(near(dsF.readWindowUV(3.02 * Fs, 0.1 * Fs), Wf(rows(3.02 * Fs - wOff, 0.1 * Fs), :), 1e-9) ...
    && near(dsF.readWindowUV(2.9 * Fs, 0.12 * Fs), Wf(rows(2.9 * Fs - wOff, 0.12 * Fs), :), 1e-9), ...
    'a window that cuts the period (its start, its end) is filled as in a wider read: the rows its line is drawn from are read');
check(max(abs(dsF.readWindowUV(wOff, wN, Until="Detection")), [], 'all') > 1500 ...
    && near(dsF.readWindowUV(wOff, wN, Reference=false), Xa(rows(wOff, wN), :), 1e-9), ...
    'what the detection reads (Until="Detection") and a read as stored keep the pulse');
dsF.ManualArtifacts = [4 4.01];
[ivM, srcM] = dsF.fillPeriods();
r4 = rows(3.99 * Fs, 0.03 * Fs);
in4 = (r4 > 4 * Fs & r4 <= 4.01 * Fs).';         % 1-based rows of [4 4.01)
R4 = dsF.readWindowUV(3.99 * Fs, 0.03 * Fs);
C4 = car(Xa(r4, :));
check(size(ivM, 1) == 2 && srcM == "held" && near(R4(~in4, :), C4(~in4, :), 1e-9) ...
    && ~near(R4(in4, :), C4(in4, :), 1e-3), ...
    'the manual periods are filled too, with no new detection');
dsF.ManualArtifacts = zeros(0, 2);
% Another object on the same recording: the cache, then a detection, then nothing.
dsC = baseDataset(recA, fullfile(root, 'out_fill'));
detectOn(dsC);
setConfig(dsC, Reference="car", Order=["Detection" "LineNoise" "ICA" "Reference"]);
if ~isfolder(dsC.outputFolder()); mkdir(dsC.outputFolder()); end
cacheF = fullfile(dsC.outputFolder(), dsC.Name + "_artifacts.json");
writeJsonFile(cacheF, struct('schema', EphysDataset.DetectionSchema, 'fingerprint', dsC.detectionFingerprint(), ...
    'intervals', [1 1.1]));
[ivC, srcC] = dsC.fillPeriods();
delete(cacheF);
setThreshold(dsC, 600);                          % another detection: neither held nor cached
[ivN, srcN] = dsC.fillPeriods(Detect=false);
cfgF = EphysPipelineConfig(); cfgF.Artifacts.Enabled = true; cfgF.Reference.Mode = "car";
acfgF = EphysPipelineConfig.artifactConfig(cfgF.Artifacts, cfgF.Reference, cfgF.ICA, cfgF.LineNoise, cfgF.Denoise);
check(srcC == "cache" && isequal(ivC, [1 1.1]) && srcN == "manual" && isempty(ivN) ...
    && EphysPipeline.artifactFingerprint(acfgF, dsC) == dsC.detectionFingerprint(acfgF) ...
    && EphysPipeline.ArtifactsSchema == EphysDataset.DetectionSchema, ...
    ['fillPeriods takes <Name>_artifacts.json when its fingerprint is the dataset''s (EphysPipeline.artifactFingerprint ' ...
     'is detectionFingerprint); with Detect false and none at hand, the manual periods alone']);
% Detection before ICA: the read ICA is fitted on and applied to (Until="ICA") is filled.
dsI = baseDataset(recA, fullfile(root, 'out_fill'));
detectOn(dsI);
setConfig(dsI, ICA=true, Order=["Detection" "LineNoise" "ICA" "Reference"]);
dsI.holdDetection([3 3.05]);
check(isequal(dsI.denoiseSteps(Until="ICA"), "Detection") ...
    && max(abs(dsI.readWindowUV(wOff, wN, Until="ICA")), [], 'all') < 50, ...
    'Detection before ICA: the read ICA is fitted on and applied to (Until="ICA") takes the held periods filled');
% The default order: Detection last fills nothing.
setConfig(dsF, Reference="car");
check(~any(dsF.denoiseSteps() == "Detection") && isempty(dsF.fillPeriods()) ...
    && near(dsF.readWindowUV(wOff, wN), car(Xa(rows(wOff, wN), :)), 1e-9), ...
    'Detection last (the default): no read fills, and the read is the referenced recording');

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


function detectOn(ds)
%detectOn  DS's automatic detection on: absolute microvolts over 500 on 2 channels at once, unfiltered, no
%   unreferenced common-mode test (so the reference alone decides what it sees).
a = ds.ArtifactConfig;
a.Enabled = true;
a.Method = "microvolts";
a.Threshold = 500;
a.MinChannels = 2;
a.MergeGapMs = 0;
a.PadMs = 0;
a.Filter = false;
a.CommonModeUnreferenced = false;
ds.ArtifactConfig = a;
end


function setThreshold(ds, thr)
%setThreshold  DS's detection threshold.
a = ds.ArtifactConfig;
a.Threshold = thr;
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
