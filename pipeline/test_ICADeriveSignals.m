function test_ICADeriveSignals()
%test_ICADeriveSignals  The ICA projection in the derived signals (EphysDataset.deriveSignals' icaSignals).
%   A universal-binary recording (8 channels at 20 kHz, 2 s, float32 uV):
%   each channel's own noise, two sources mixed into channels 1-7 (a broad
%   one with a 7 Hz rhythm, mixing column g1, and bursts, column g2) and a
%   60 Hz line on every channel; channel 8 carries the broad source too but
%   is excluded (ExcludeChannels), so it is not fitted. The dataset is given
%   a known model rather than a fit (prepareICA's Model option: A = [g1 g2
%   e3 ... e7], U = inv(A), over the fitted channels 1-7) and components
%   1 and 2 are removed by hand. A second recording holds the first already
%   projected (X(:, 1:7) - (X(:, 1:7) * UR') * AR', stored as float32) and
%   is derived with ICA off. Checks:
%     1. ICA off, nothing removed, no signal derived in icaSignals: Y, the
%        events and INFO are identical to a run on the dataset without ICA,
%        and toMat's record (its options hash) too; nothing says ICA
%     2. each state of the spike band equals the same derivation of the
%        projected recording: ICA alone; ICA then CAR, CMR (taken over the
%        cleaned channels); the local reference (alone and then CAR) on a
%        two-shank probe, with icaProblems' warning that its channels are
%        not in the model; the reference
%        without ICA equals the run without ICA. The ICA-only LFP at the
%        recording's rate is readWindowUV's denoised read, to the bit
%     3. the 16 combinations of the four states (as recorded, ICA, ICA and
%        the reference, the reference alone) over LFP and SPIKE, for CAR
%        with artifact periods to erase: each signal is, to the bit, its
%        single-state run; the recording is read twice exactly when a
%        signal takes the reference without ICA next to one that takes ICA;
%        the progress ends at its total; info.<TYPE>.ica / reference and
%        info.ica.signals
%     4. keepAmpChannels, out of order, with ICA (one read and two): the
%        kept columns are the full run's; channel 8, not fitted, is as
%        recorded in the ICA-only LFP
%     5. info.ica rebuilds the projection (channels, UR, AR); toMat records
%        it (Processing.signals.ica, without UR / AR)
%     6. line-noise removal with ICA: the projection is applied to the
%        recording after removeLineNoise (the expected value is
%        removeLineNoise's output, projected); with a second read, the
%        signal derived from it equals the run without ICA (its line noise
%        removed again)
%     7. icaSignals takes LFP / MUA / SPIKE / CSD (not AUX), and records
%        the default without "CSD" when the CSD is not asked for; a dataset
%        whose components were never reviewed (Selection "manual") is refused
%        (EphysDataset:ICA:Problems)
%     8. the CSD in a state of its own (needs csdEstimator): its potentials
%        take ICA on CSD_ICA alone, the LFP beside them as recorded; or the
%        reference without ICA next to an LFP with ICA (a second read):
%        each is, to the bit, the LFP derived in that state
%   What it assumes of the dataset's ICA (prepareICA): the Model option
%   keeps the given U and A (finite; no measures or channelShare, so
%   info.ica.varianceRemoved is NaN) as the state (ICAState, its channels
%   all but excludedChannels), later prepareICA() calls return that held
%   state while the fitted channels and the ICA options stay as they are
%   (the reference settings are not in its fingerprint), and the choice
%   made after it as prepareICA's help says (ICARemove, ICARemoveSource
%   "manual", ICAModelKey the state's key) is kept.
%   Needs the Signal Processing Toolbox;
%   no Intan files, no Picard (nothing is fitted).
%
%   Usage:  test_ICADeriveSignals

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('ICADerive_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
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
heardDone = zeros(0, 1); heardTotal = zeros(0, 1); heardMsg = strings(0, 1);
    function hear(d, n, m)
        heardDone(end + 1, 1) = d;
        heardTotal(end + 1, 1) = n;
        heardMsg(end + 1, 1) = string(m);
    end

if ~license('test', 'Signal_Toolbox')
    fprintf('  (skipped: no Signal Processing Toolbox)\n');
    return
end

% --- fixture ----------------------------------------------------------------
Fs = 20000;
nS = 2 * Fs;
nC = 8;
fit = 1:7;                                           % the fitted channels (8 is excluded)
t = (0:nS-1).' / Fs;
rng(31);
src1 = 150 * sin(2*pi*7*t) + 40 * randn(nS, 1);       % broad: a rhythm and broadband noise
src2 = 60 * randn(nS, 1) .* (mod(t, 0.25) < 0.04);    % bursts
g1 = linspace(0.5, 1.5, 7).';
g2 = 0.4 * (-1) .^ (0:6).';
X = 10 * randn(nS, nC) + 30 * sin(2*pi*60*t + 0.3);   % each channel's own noise, a 60 Hz line on all
X(:, fit) = X(:, fit) + src1 * g1.' + src2 * g2.';
X(:, 8) = X(:, 8) + 0.8 * src1;
X = double(single(X));                               % what the float32 file holds
A = eye(7);
A(:, 1) = g1;
A(:, 2) = g2;
U = A \ eye(7);
remove = [1 2];
UR = U(remove, :);
AR = A(:, remove);
Xp = X;
Xp(:, fit) = X(:, fit) - (X(:, fit) * UR.') * AR.';  % projected beforehand
xs = single(X);

recDir = writeRecording(root, 'icarec', X, Fs);
preDir = writeRecording(root, 'icapre', Xp, Fs);
dsI = icaDataset(recDir, fullfile(root, 'out_ica'), A, remove, @(d) excludeChannel8(d));
dsO = baseDataset(recDir, fullfile(root, 'out_plain'));    % the same recording, ICA off
excludeChannel8(dsO);
dsP = baseDataset(preDir, fullfile(root, 'out_pre'));      % the projected recording, ICA off
excludeChannel8(dsP);
st = dsI.prepareICA();
check(isstruct(st) && isequal(st.channels(:).', fit) && max(abs(st.U - U), [], 'all') < 1e-12 ...
    && dsI.ICAModelKey == string(st.key) && isequal(dsI.ICARemove, remove) && dsI.ICARemoveSource == "manual", ...
    'fixture: the dataset holds the given model over channels 1-7 and the components chosen by hand');

near = @(a, b, tol) isequal(size(a), size(b)) && max(abs(double(a(:)) - double(b(:)))) < tol;
none = strings(1, 0);
sel = @(type, tf) type(tf);                         % TYPE when TF, else none
lfpA = {'dataTypeOut', "LFP", 'LFP_Fs', Fs};       % at the recording rate, unfiltered: the amplifier data itself
spk = {'dataTypeOut', "SPIKE", 'SPIKE_Fs', Inf};
both = {'dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, 'SPIKE_Fs', Inf};
art = [0.5 0.52; 1.3 1.31];

fprintf('\n== 1. no signal takes ICA: as without it ==\n');
setRef(dsI, "car"); setRef(dsO, "car");
args = {'dataTypeOut', ["LFP" "MUA" "SPIKE"], 'LFP_Fs', 1000, 'artifactIntervals', art};
[Y0, E0, I0] = dsO.deriveSignals(args{:});
setICA(dsI, false);
[Y1, E1, I1] = dsI.deriveSignals(args{:});
check(isequaln(Y1, Y0) && isequaln(E1, E0) && isequaln(I1, I0) && ~isfield(I1, 'ica') ...
    && ~isfield(I1.SPIKE, 'ica') && ~isfield(I1.importOptions, 'icaSignals'), ...
    'ICA off (components chosen): Y, events and info identical to the dataset without ICA');
setICA(dsI, true);
dsI.ICARemove = double.empty(1, 0);                 % reviewed: nothing to remove
[Y2, E2, I2] = dsI.deriveSignals(args{:});
check(isequaln(Y2, Y0) && isequaln(E2, E0) && isequaln(I2, I0), ...
    'ICA on, no component removed: identical');
dsI.ICARemove = remove;
[Y3, E3, I3] = dsI.deriveSignals(args{:}, icaSignals=none);
[Y4, ~, I4] = dsI.deriveSignals('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', 1000, 'artifactIntervals', art, ...
    'icaSignals', "MUA");
[Y5, ~, I5] = dsO.deriveSignals('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', 1000, 'artifactIntervals', art);
check(isequaln(Y3, Y0) && isequaln(E3, E0) && isequaln(I3, I0) && isequaln(Y4, Y5) && isequaln(I4, I5), ...
    'icaSignals naming no signal derived ([] or only MUA when MUA is not derived): identical');
so = struct('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', 1000);
dsO.toMat(File=fullfile(root, 'mat_plain', 'rec_extract.mat'), SignalOptions=so, Overwrite=true);
so.icaSignals = none;
dsI.toMat(File=fullfile(root, 'mat_none', 'rec_extract.mat'), SignalOptions=so, Overwrite=true);
pO = dsO.Processing.signals;
pN = dsI.Processing.signals;
check(pN.options_hash == pO.options_hash && ~isfield(pN, 'ica') && isequal(pN.reference, pO.reference), ...
    'toMat: the same options hash and records, no ica record');

fprintf('\n== 2. each state against the recording projected beforehand ==\n');
setRef(dsI, "none"); setRef(dsP, "none"); setRef(dsO, "none");
[Yi, ~, Ii] = dsI.deriveSignals(spk{:}, icaSignals="SPIKE");
[Yp, ~, ~] = dsP.deriveSignals(spk{:});
[Yo, ~, ~] = dsO.deriveSignals(spk{:});
check(near(Yi.SPIKE, Yp.SPIKE, 1e-2) && Ii.SPIKE.ica && Ii.SPIKE.reference == "none" ...
    && max(abs(Yi.SPIKE - Yo.SPIKE), [], 'all') > 1, ...
    'ICA alone: the spike band of the projected recording (and not that of the recording as stored)');
[Yl, ~, Il] = dsI.deriveSignals(lfpA{:}, icaSignals="LFP");
W = dsI.readWindowUV(0, nS, Reference=false, Denoise=true);   % the streamed reads' projection
check(isequal(Yl.LFP, single(W)) && near(Yl.LFP, Xp, 1e-3) && isequal(Yl.LFP(:, 8), xs(:, 8)) && Il.LFP.ica, ...
    'the ICA-only LFP at the recording rate: readWindowUV''s denoised read to the bit; channel 8 (not fitted) as stored');
for mode = ["car" "cmr"]
    setRef(dsI, mode); setRef(dsP, mode); setRef(dsO, mode);
    [Yi, ~, Ii] = dsI.deriveSignals(spk{:}, icaSignals="SPIKE", referenceSignals="SPIKE");
    [Yp, ~, Ip] = dsP.deriveSignals(spk{:}, referenceSignals="SPIKE");
    ok = near(Yi.SPIKE, Yp.SPIKE, 1e-2) && Ii.SPIKE.ica && Ii.SPIKE.reference == mode ...
        && isequal(Ii.reference.channels, Ip.reference.channels) && isequal(Ii.ica.signals, "SPIKE");
    check(ok, sprintf('ICA then %s: the spike band of the projected recording, %s', upper(mode), ...
        'the reference taken over the cleaned channels'));
    [Yr, ~, Ir] = dsI.deriveSignals(spk{:}, icaSignals=none, referenceSignals="SPIKE");
    [Yo, ~, ~] = dsO.deriveSignals(spk{:}, referenceSignals="SPIKE");
    check(isequal(Yr.SPIKE, Yo.SPIKE) && ~isfield(Ir, 'ica') && ~isfield(Ir.SPIKE, 'ica') ...
        && ~isequal(Yr.SPIKE, Yi.SPIKE), sprintf('%s without ICA: the run without ICA', upper(mode)));
end
% The local reference, on two shanks of four (references 2 and 7, each on its
% own shank: zeroed and excluded, so not fitted; the model is over the other six).
probe = string(fullfile(root, 'ica_probe.json'));
makeSyntheticProbe(8, SitesPerShank=4, File=probe);
fitL = [1 3 4 5 6 8];
A6 = eye(6);
A6(:, 1) = linspace(0.5, 1.5, 6).';
U6 = A6 \ eye(6);
XLp = X;
XLp(:, fitL) = X(:, fitL) - (X(:, fitL) * U6(1, :).') * A6(:, 1).';   % component 1 removed
locDir = writeRecording(root, 'icaloc', X, Fs);
locPre = writeRecording(root, 'icalocpre', XLp, Fs);
dsL = icaDataset(locDir, fullfile(root, 'out_loc'), A6, 1, @(d) localOn(d, probe));
dsLP = baseDataset(locPre, fullfile(root, 'out_locpre'));
localOn(dsLP, probe);
stL = dsL.prepareICA();
check(isequal(stL.channels(:).', fitL), 'local reference: the model is over the channels left once the zeroed references are out');
% The references are not fitted, so what ICA removes from their groups comes
% back through them: a warning, no problem (icaProblems; given once).
warnId = 'EphysDataset:icaProblems:LocalReferenceNotCleaned';
acL = dsL.ArtifactConfig;
acF = acL; acF.DenoiseOrder = ["LineNoise" "Reference" "ICA" "Detection"];
dsL.ArtifactConfig = acF;
lastwarn('', ''); pL1 = dsL.icaProblems(); [~, wL1] = lastwarn();
[~, nL1] = dsL.icaProblems();
check(isempty(nL1), 'icaProblems: no note with the reference before ICA');
dsL.ArtifactConfig = acL;
dsL.ICARemove = double.empty(1, 0);                % reviewed: nothing to remove
lastwarn('', ''); pL2 = dsL.icaProblems(); [~, wL2] = lastwarn();
dsL.ICARemove = 1;
check(isempty(pL1) && isempty(pL2) && ~strcmp(wL1, warnId) && ~strcmp(wL2, warnId), ...
    'icaProblems: no warning with the reference before ICA, nor with no component to remove');
lastwarn('', ''); [pL4, nL4] = dsL.icaProblems(); [~, wL7] = lastwarn();
check(isempty(pL4) && isscalar(nL4) && contains(nL4, "channel(s) 2,7 of") && ~strcmp(wL7, warnId), ...
    'icaProblems: with a second output it is a note, and no warning');
lastwarn('', ''); pL3 = dsL.icaProblems(); [mL3, wL3] = lastwarn();
lastwarn('', ''); dsL.icaProblems(); [~, wL4] = lastwarn();
check(isempty(pL3) && strcmp(wL3, warnId) && contains(mL3, 'channel(s) 2,7 of') && ~strcmp(wL4, warnId), ...
    'icaProblems: ICA before local references it was not fitted on (2 and 7) is a warning, once, and no problem');
copyfile(fullfile(root, 'out_loc'), fullfile(root, 'out_loc2'));
dsL2 = baseDataset(locDir, fullfile(root, 'out_loc2'));    % the model on disk only
localOn(dsL2, probe);
dsL2.ArtifactConfig = dsL.ArtifactConfig;
dsL2.ICARemove = 1; dsL2.ICARemoveSource = "manual"; dsL2.ICAModelKey = dsL.ICAModelKey;
lastwarn('', ''); pL5 = dsL2.icaProblems(); [~, wL5] = lastwarn();
check(isempty(pL5) && isempty(dsL2.ICAState) && strcmp(wL5, warnId), ...
    'icaProblems: the same for a model not loaded (its channels from the fingerprint in <Name>_ica.mat)');
dsL3 = icaDataset(locDir, fullfile(root, 'out_loc3'), eye(8), 1, @(d) setRef(d, "none"));   % fitted on all 8 channels
localOn(dsL3, probe);
lastwarn('', ''); pL6 = dsL3.icaProblems(); [~, wL6] = lastwarn();
check(isempty(pL6) && ~strcmp(wL6, warnId), ...
    'icaProblems: no warning when the model chosen on was fitted on the reference channels too');
for mode = ["none" "car"]
    setRef(dsL, mode); setRef(dsLP, mode);
    [Yi, ~, Ii] = dsL.deriveSignals(spk{:}, icaSignals="SPIKE", referenceSignals="SPIKE");
    [Yp, ~, ~] = dsLP.deriveSignals(spk{:}, referenceSignals="SPIKE");
    want = "local";
    suffix = "";
    if mode ~= "none"; want = "local+" + mode; suffix = " then CAR"; end
    check(near(Yi.SPIKE, Yp.SPIKE, 1e-2) && Ii.SPIKE.reference == want && Ii.SPIKE.ica, ...
        sprintf('ICA then the local reference%s: the projected recording''s', suffix));
end

fprintf('\n== 3. the 16 combinations over LFP and SPIKE ==\n');
states = logical([0 0; 1 0; 1 1; 0 1]);          % [ica ref]: as recorded, ICA, ICA + reference, reference
names = ["as recorded" "ICA" "ICA+ref" "ref"];
setRef(dsI, "car");
extra = {'artifactIntervals', art};             % the path without periods is the one with them, less the erase
L = cell(1, 4); S = cell(1, 4);
for s = 1:4
    Ya = dsI.deriveSignals(lfpA{:}, extra{:}, 'icaSignals', sel("LFP", states(s, 1)), ...
        'referenceSignals', sel("LFP", states(s, 2)));
    L{s} = Ya.LFP;
    Ya = dsI.deriveSignals(spk{:}, extra{:}, 'icaSignals', sel("SPIKE", states(s, 1)), ...
        'referenceSignals', sel("SPIKE", states(s, 2)));
    S{s} = Ya.SPIKE;
end
okAll = true; okFlags = true; okReads = true; okSteps = true; nTwice = 0;
for a = 1:4
    for b = 1:4
        ica = [sel("LFP", states(a, 1)), sel("SPIKE", states(b, 1))];
        ref = [sel("LFP", states(a, 2)), sel("SPIKE", states(b, 2))];
        heardDone = zeros(0, 1); heardTotal = zeros(0, 1); heardMsg = strings(0, 1);
        [Y, ~, I] = dsI.deriveSignals(both{:}, extra{:}, 'icaSignals', ica, 'referenceSignals', ref, ...
            'ProgressFcn', @hear);
        same = isequal(Y.LFP, L{a}) && isequal(Y.SPIKE, S{b});
        if ~same
            fprintf(2, '    LFP %s / SPIKE %s differs from its single-state run\n', names(a), names(b));
        end
        okAll = okAll && same;
        anyIca = ~isempty(ica);
        flags = isfield(I, 'ica') == anyIca && tookICA(I, "LFP") == states(a, 1) ...
            && tookICA(I, "SPIKE") == states(b, 1) ...
            && (I.LFP.reference ~= "none") == states(a, 2) && (I.SPIKE.reference ~= "none") == states(b, 2);
        if anyIca
            flags = flags && isequal(I.ica.signals, ica) && isequal(I.ica.remove, remove);
        else
            flags = flags && ~isfield(I.LFP, 'ica') && ~isfield(I.SPIKE, 'ica');
        end
        okFlags = okFlags && flags;
        twice = anyIca && any(states([a b], 2) & ~states([a b], 1));
        nTwice = nTwice + twice;
        okReads = okReads && any(contains(heardMsg, "again")) == twice;
        okSteps = okSteps && ~isempty(heardDone) && heardDone(end) == heardTotal(end) ...
            && all(heardTotal == heardTotal(1)) && all(diff(heardDone) >= 0) && heardMsg(end) == "Done";
    end
end
check(okAll, 'every combination: each signal is its single-state run, to the bit (CAR, artifact periods erased)');
check(okFlags, 'info.<TYPE>.ica, info.<TYPE>.reference and info.ica.signals say which took what (CAR, artifact periods erased)');
check(okReads && nTwice == 4, sprintf(['the recording is read twice exactly when a signal takes the reference ' ...
    'without ICA next to one that takes ICA (%d of 16; CAR, artifact periods erased)'], nTwice));
check(okSteps, 'the progress counts every step, the second read included, and ends at its total (CAR, artifact periods erased)');

fprintf('\n== 4. keepAmpChannels with ICA ==\n');
setRef(dsI, "car");
kp = [8 3 1];
[Yf, ~, ~] = dsI.deriveSignals(both{:}, 'artifactIntervals', art, 'icaSignals', ["LFP" "SPIKE"], 'referenceSignals', "SPIKE");
[Yk, ~, Ik] = dsI.deriveSignals(both{:}, 'artifactIntervals', art, 'icaSignals', ["LFP" "SPIKE"], ...
    'referenceSignals', "SPIKE", 'keepAmpChannels', kp);
check(isequal(Yk.LFP, Yf.LFP(:, kp)) && isequal(Yk.SPIKE, Yf.SPIKE(:, kp)) ...
    && isequal(string(Ik.labels(:)).', ["ch8" "ch3" "ch1"]), ...
    'one read (LFP ICA, SPIKE ICA + CAR): the kept columns, out of order, are the full run''s');
[Yf2, ~, ~] = dsI.deriveSignals(both{:}, 'icaSignals', "SPIKE", 'referenceSignals', "LFP");
[Yk2, ~, ~] = dsI.deriveSignals(both{:}, 'icaSignals', "SPIKE", 'referenceSignals', "LFP", 'keepAmpChannels', kp);
check(isequal(Yk2.LFP, Yf2.LFP(:, kp)) && isequal(Yk2.SPIKE, Yf2.SPIKE(:, kp)), ...
    'two reads (LFP CAR without ICA, SPIKE ICA): the kept columns are the full run''s');
[Yk3, ~, ~] = dsI.deriveSignals(lfpA{:}, 'icaSignals', "LFP", 'keepAmpChannels', kp);
check(isequal(Yk3.LFP(:, 1), xs(:, 8)) && ~isequal(Yk3.LFP(:, 2), xs(:, 3)) && near(Yk3.LFP, Xp(:, kp), 1e-3), ...
    'channel 8 (not fitted) passes through unchanged; the fitted ones are cleaned');

fprintf('\n== 5. info.ica rebuilds the projection ==\n');
setRef(dsI, "none");
[Yr, ~, Ir] = dsI.deriveSignals(lfpA{:}, icaSignals="LFP");
r = Ir.ica;
Xr = X;
Xr(:, r.channels) = X(:, r.channels) - (X(:, r.channels) * r.UR.') * r.AR.';
check(r.enabled && isequal(r.channels(:).', fit) && isequal(r.remove, remove) && r.source == "manual" ...
    && max(abs(r.UR - UR), [], 'all') < 1e-12 && max(abs(r.AR - AR), [], 'all') < 1e-12 ...
    && isequal(r.signals, "LFP") && r.key == dsI.ICAModelKey, ...
    'info.ica: the model''s key, the components, the channels, UR and AR, the signals');
check(near(Yr.LFP, Xr, 1e-3), 'x - (x(channels) * UR'') * AR'' from info.ica alone gives the signal');
tm = dsI.toMat(File=fullfile(root, 'mat_ica', 'rec_extract.mat'), ...
    SignalOptions=struct('dataTypeOut', ["LFP" "SPIKE"], 'icaSignals', "SPIKE"), SeparateFiles=true, Overwrite=true);
ps = dsI.Processing.signals;
Fl = load(tm.file(2), 'info');
check(isfield(ps, 'ica') && ps.ica.key == dsI.ICAModelKey && ps.ica.remove == "1-2" && isequal(ps.ica.signals, {'SPIKE'}) ...
    && ~isfield(ps.ica, 'UR') && isfield(Fl.info, 'ica') && isfield(Fl.info.ica, 'UR') && Fl.info.SPIKE.ica, ...
    'toMat: the manifest''s record names the projection (no UR / AR); each file''s info holds it whole');

fprintf('\n== 6. line-noise removal with ICA ==\n');
ln = struct('Enabled', true, 'Hz', 60);
[Yn, ~, In] = dsI.deriveSignals(lfpA{:}, icaSignals="LFP", lineNoise=ln);
Xn = removeLineNoise(xs, 'Fs', Fs, 'Exclude', zeros(0, 2), 'LineHz', 60, 'Harmonics', 1:3);   % as deriveSignals calls it
En = double(Xn);
En(:, fit) = En(:, fit) - (En(:, fit) * UR.') * AR.';
check(In.lineNoise.Enabled && near(Yn.LFP, En, 1e-3) && max(abs(double(Yn.LFP) - Xp), [], 'all') > 1, ...
    'the line noise is removed from the recording as read, then the projection (removeLineNoise''s output, projected)');
setRef(dsI, "car"); setRef(dsO, "car");
[Y2r, ~, ~] = dsI.deriveSignals(both{:}, 'icaSignals', "SPIKE", 'referenceSignals', "LFP", 'lineNoise', ln);
[Y2o, ~, ~] = dsO.deriveSignals(lfpA{:}, 'referenceSignals', "LFP", 'lineNoise', ln);
[Y2s, ~, ~] = dsI.deriveSignals(spk{:}, 'icaSignals', "SPIKE", 'referenceSignals', none, 'lineNoise', ln);
check(isequal(Y2r.LFP, Y2o.LFP) && isequal(Y2r.SPIKE, Y2s.SPIKE), ...
    'with a second read the line noise is removed from it too: the LFP (CAR, no ICA) is the run without ICA');

fprintf('\n== 7. options and problems ==\n');
check(strcmp(errorId(@() dsI.deriveSignals(lfpA{:}, icaSignals="AUX")), 'EphysDataset:deriveSignals:icaSignals'), ...
    'icaSignals takes LFP / MUA / SPIKE / CSD only (not AUX)');
[~, ~, Id] = dsI.deriveSignals(lfpA{:});   % the default icaSignals, without the CSD asked for
check(isequal(Id.importOptions.icaSignals, ["LFP" "MUA" "SPIKE"]), ...
    'without the CSD the default icaSignals is recorded as it was (no "CSD")');
dsU = icaDataset(recDir, fullfile(root, 'out_unreviewed'), A, double.empty(1, 0), @(d) excludeChannel8(d));
dsU.ICARemoveSource = "";
dsU.ICAModelKey = "";                                % never chosen: no model a choice was made on
check(strcmp(errorId(@() dsU.deriveSignals(lfpA{:})), 'EphysDataset:ICA:Problems') ...
    && isempty(errorId(@() dsU.deriveSignals(lfpA{:}, icaSignals=none))), ...
    'components never reviewed (Selection "manual"): refused while a signal takes ICA, not otherwise');

fprintf('\n== 8. the CSD in its own state ==\n');
if exist('csdEstimator', 'file') ~= 2
    fprintf('  (skipped: no csdEstimator)\n');
else
    % One shank of the eight channels; the CSD's potentials take ICA (or the
    % reference) on their own ticks, the LFP beside them another state.
    probe1 = string(fullfile(root, 'ica_probe1.json'));
    makeSyntheticProbe(8, SitesPerShank=8, File=probe1);
    dsI.ProbeFile = probe1;
    dsO.ProbeFile = probe1;
    sp = struct('Method', "standard");
    potFields = {'Fs', 'bpLoHi', 'NotchHz', 'NotchBW', 'filter', 'nSamples', 'reference', 'ica'};
    estOf = @(I) rmfield(I, intersect(fieldnames(I), potFields));
    lfp1k = {'LFP_Fs', 1000, 'CSD_Fs', 1000, 'csd', sp};
    setRef(dsI, "none");
    [Yc, ~, Ic] = dsI.deriveSignals('dataTypeOut', ["LFP" "CSD"], lfp1k{:}, 'icaSignals', "CSD", 'referenceSignals', none);
    Yli = dsI.deriveSignals('dataTypeOut', "LFP", 'LFP_Fs', 1000, 'icaSignals', "LFP", 'referenceSignals', none);
    Ylo = dsI.deriveSignals('dataTypeOut', "LFP", 'LFP_Fs', 1000, 'icaSignals', none, 'referenceSignals', none);
    check(Ic.CSD.ica && ~Ic.LFP.ica && isequal(Ic.ica.signals, "CSD") && isequal(Yc.LFP, Ylo.LFP) ...
        && isequal(Yc.CSD, csdApply(estOf(Ic.CSD), Yli.LFP)) && ~isequal(Yli.LFP, Ylo.LFP) ...
        && isequal(Ic.importOptions.icaSignals, "CSD"), ...
        'CSD_ICA alone: its potentials ICA-cleaned (the LFP with ICA, to the bit), the LFP beside them as recorded');
    setRef(dsI, "car"); setRef(dsO, "car");
    heardDone = zeros(0, 1); heardTotal = zeros(0, 1); heardMsg = strings(0, 1);
    [Yd, ~, Idd] = dsI.deriveSignals('dataTypeOut', ["LFP" "CSD"], lfp1k{:}, 'icaSignals', "LFP", ...
        'referenceSignals', "CSD", 'artifactIntervals', art, 'ProgressFcn', @hear);
    Ylr = dsO.deriveSignals('dataTypeOut', "LFP", 'LFP_Fs', 1000, 'referenceSignals', "LFP", 'artifactIntervals', art);
    Yla = dsI.deriveSignals('dataTypeOut', "LFP", 'LFP_Fs', 1000, 'icaSignals', "LFP", 'referenceSignals', none, ...
        'artifactIntervals', art);
    check(Idd.LFP.ica && ~Idd.CSD.ica && Idd.CSD.reference == "car" && Idd.LFP.reference == "none" ...
        && isequal(Yd.LFP, Yla.LFP) && isequal(Yd.CSD, csdApply(estOf(Idd.CSD), Ylr.LFP)) ...
        && any(contains(heardMsg, "again")) && heardDone(end) == heardTotal(end), ...
        ['LFP ICA, CSD referenced without ICA (CAR, artifact periods erased): a second read for the CSD''s ' ...
         'potentials, which are the run without ICA''s, to the bit; the progress ends at its total']);
    dsI.ProbeFile = "";
    dsO.ProbeFile = "";
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_ICADeriveSignals:Failures', '%d checks failed.', nFail);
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
%baseDataset  A dataset on RECDIR writing to OUTDIR, every good channel in the reference.
ds = EphysDataset(recDir);
ds.OutputDir = outDir;
ds.ReferenceExclude = [];
ds.ReferenceExcludeSource = "manual";
end


function ds = icaDataset(recDir, outDir, A, remove, prep)
%icaDataset  A dataset whose ICA model is the known mixing A (U = inv(A))
%   over the channels it fits, given to prepareICA (Model) rather than
%   fitted, with the components REMOVE chosen by hand. PREP(ds) first sets
%   what decides the fitted channels (the exclusions, the local reference).
ds = baseDataset(recDir, outDir);
prep(ds);
a = ds.ArtifactConfig;
a.ICA.Enabled = true;
a.ICA.Selection = "manual";
ds.ArtifactConfig = a;
st = ds.prepareICA(Model=struct('U', A \ eye(size(A, 1)), 'A', A));
ds.ICARemove = remove;                 % chosen from a script, as prepareICA's help says:
ds.ICARemoveSource = "manual";         % the components, where they came from
ds.ICAModelKey = string(st.key);       % and the model they were chosen on
end


function excludeChannel8(ds)
%excludeChannel8  Channel 8 out of every step: not fitted, not in the reference.
ds.ExcludeChannels = 8;
end


function localOn(ds, probe)
%localOn  The local reference on two shanks of four (references 2 and 7, on their own shanks).
ds.ProbeFile = probe;
ds.LocalReferenceMap = struct('reference', {2, 7}, 'channels', {1:4, 5:8});
ds.LocalReferenceProbe = probe;
a = ds.ArtifactConfig;
a.LocalReference = true;
ds.ArtifactConfig = a;
end


function setRef(ds, mode)
%setRef  DS's common reference MODE ("none" | "car" | "cmr").
a = ds.ArtifactConfig;
a.Reference = mode;
ds.ArtifactConfig = a;
end


function setICA(ds, on)
%setICA  ArtifactConfig.ICA.Enabled of DS.
a = ds.ArtifactConfig;
a.ICA.Enabled = on;
ds.ArtifactConfig = a;
end


function tf = tookICA(info, type)
%tookICA  INFO.<TYPE>.ica, false when absent.
tf = isfield(info, type) && isfield(info.(type), 'ica') && info.(type).ica;
end
