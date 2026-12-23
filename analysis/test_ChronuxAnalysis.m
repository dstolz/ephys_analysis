function test_ChronuxAnalysis()
%test_ChronuxAnalysis  Verification suite for the Chronux analyses the figures' spectral panels run (no recording needed).
%   Signal blocks and spike trains built in the test, in the shape
%   figureChronuxLayer hands the analyses, check: chronuxSettings
%   (defaults, overlays, its errors); chronuxTimeBase (segments clear of
%   the artifact periods' rows, the seconds accounted for, spike-clock
%   segments, epochs from an epochTable with its groups); the alignment (a
%   signal whose value is its row: offset 0 of each trial is the row of its
%   time 0, on a block that starts past row 1); and, with Chronux on the
%   path: chronuxSpectrum (a 40 Hz sine peaks within the tapers' bandwidth,
%   the error bars bracket the spectrum, a 10 Hz burst inside an artifact
%   period is not seen over a stretch, groups and trial counts),
%   chronuxSpecgram (a 30 Hz burst after each event, a dB baseline near 0 in
%   its window, a stretch's artifact period left NaN), a Check that throws
%   stops them, chronuxCoherence (a delayed copy of a channel is coherent at
%   its frequencies with the delay's phase, noise stays under confC, the
%   seed and pair modes' pairs and their errors, a coherogram NaN over an
%   artifact period), the spike analyses on spike trains (a train modulated
%   at 20 Hz peaks there and its spectrum's rate is its mean rate, spikes
%   locked to a 40 Hz field are coherent with it at 40 Hz, two identical
%   trains have a coherence of 1; chronuxSpikeSpecgram: firing modulated
%   at 30 Hz after each event stands out over the baseline, on the signal
%   spectrogram's window centers, its refusals; the spike-field and
%   unit-unit coherograms over epochs and over a stretch, NaN over its
%   artifact period), phaseCoherence (without Chronux: a burst with the
%   same phase every trial is phase-locked, an ongoing rhythm of random
%   phase and noise stay under the level of random phases, Rayleigh's with
%   one taper, the jackknife bars, over time the locking after the event,
%   its refusals), and renderChronux (every kind, layout and
%   scale, the phase tiles, into a classic figure and a uifigure panel,
%   pages, every component's role known to PlotAesthetics).
%
%   Usage:  test_ChronuxAnalysis

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'pipeline'));
addpath(repo);
added = "";
if ~ChronuxDataset.hasChronux()
    added = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
    addpath(added);
end
pathBack = onCleanup(@() rmpathQuiet(added));   % Chronux's findpeaks must not stay ahead of MATLAB's for other suites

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

rng(11, 'twister');

fprintf('\n== 1. chronuxSettings ==\n');
S0 = chronuxSettings();
check(S0.analysis == "spectrum" && S0.timeBase == "aligned" && isequal(S0.window, [-0.5 1]) && S0.display.scale == "db", ...
    'the defaults: a spectrum over epochs of [-0.5 1] s, drawn in dB');
S1 = chronuxSettings(struct('analysis', "specgram", 'display', struct('layout', "overlay")));
check(S1.analysis == "specgram" && S1.display.layout == "overlay" && S1.display.scale == "db", ...
    'a struct overlays the defaults (display fields one by one)');
check(strcmp(errorId(@() chronuxSettings(struct('nope', 1))), 'chronuxSettings:UnknownField'), 'an unknown setting is refused');
check(strcmp(errorId(@() chronuxSettings(struct('err', "maybe"))), 'chronuxSettings:BadValue'), 'a value not allowed is refused');
Slog = chronuxSettings(struct('display', struct('freqScale', "log")));
check(S0.display.freqScale == "linear" && Slog.display.freqScale == "log" ...
    && strcmp(errorId(@() chronuxSettings(struct('display', struct('freqScale', "ln")))), 'chronuxSettings:BadValue'), ...
    'a spectrogram''s frequency axis (display.freqScale) is linear by default, else "log"; another value is refused');
check(strcmp(errorId(@() chronuxSettings(struct('analysis', "specgram", 'baseline', "db", 'baselineWindow', [-2 0]))), ...
    'chronuxSettings:Baseline'), 'a baseline outside the window is refused');
check(strcmp(errorId(@() chronuxSettings(struct('analysis', "specgram", 'baseline', "db", 'baselineWindow', [-0.5 -0.1], ...
    'movingwin', [0.5 0.01]))), 'chronuxSettings:Baseline') ...
    && isstruct(chronuxSettings(struct('analysis', "specgram", 'baseline', "db", 'baselineWindow', [-0.5 0], 'movingwin', [0.5 0.05]))), ...
    'a baseline shorter than the moving window is refused; one exactly a window long is taken');

fprintf('\n== 2. the signal ==\n');
fs = 1000;
dur = 120;
n = dur * fs;
t = (0:n-1).' / fs;                         % row k at (k-1)/fs
ev = (2:3:110).';                           % events, s on the continuous clock
lfp = zeros(n, 4);
lfp(:, 1) = 20 * sin(2 * pi * 40 * t) + randn(n, 1);
lfp(:, 2) = (1:n).';                        % the value is the row
lfp(:, 3) = randn(n, 1);
art = [30 32; 70.5 71];                     % artifact periods, [start end) s
burst = t >= 30 & t < 32;
lfp(burst, 3) = lfp(burst, 3) + 50 * sin(2 * pi * 10 * t(burst));   % only inside an artifact period
for e = ev.'
    on = t >= e & t < e + 0.5;
    lfp(on, 1) = lfp(on, 1) + 30 * sin(2 * pi * 30 * t(on));          % a 30 Hz burst after each event
end
lag = 5;                                    % rows: channel 4 is channel 1 5 ms later, plus noise
lfp(:, 4) = [zeros(lag, 1); lfp(1:end-lag, 1)] + randn(n, 1);
D = blockOf(lfp, fs, [3 1], [1001 3500]);
check(isequal(size(D.data), [2500 2]) && isequal(D.data, single(lfp(1001:3500, [3 1]))) && D.row0 == 1001 ...
    && isequal(D.labels, ["A3" "A1"]) && isequal(rowsOf([2 3], fs, n), [2000 3002]), ...
    'a block holds the rows and the channels asked, in that order; a span takes the rows (k-1)/fs in it and one more each side');

fprintf('\n== 3. chronuxTimeBase ==\n');
TB = chronuxTimeBase("range", Range=[10 90], Artifacts=art, Fs=fs, NRows=n, Segment=2);
bad = EphysDataset.intervalRows(art, fs, n);
rows0 = round(TB.starts * fs) + 1;
rowsEnd = rows0 + round(TB.window(2) * fs);
touch = false;
for i = 1:size(bad, 1); touch = touch || any(rows0 <= bad(i, 2) & rowsEnd >= bad(i, 1)); end
check(~touch && all(rows0 >= 10 * fs + 1) && all(rowsEnd <= 90 * fs) && round(TB.window(2) * fs) + 1 == 2 * fs, ...
    'range: 2 s segments of exactly 2000 rows, inside the range, none touching an artifact period''s rows');
check(abs(TB.secondsUsed + TB.secondsArtifact + TB.secondsShort - 80) < 1e-9 && abs(TB.secondsArtifact - 2.5) < 0.01 ...
    && TB.nTrials == numel(TB.starts) && all(TB.groupIndex == 1) && TB.groups.n == TB.nTrials, ...
    'the seconds used, in artifact periods and too short add up to the range; one group');
TBs = chronuxTimeBase("range", Range=[0 Inf], Artifacts=art, Duration=dur, Segment=5);
check(isequal(TBs.window, [0 5]) && ~any(EphysDataset.overlapsIntervals(TBs.starts, TBs.starts + 5 - 1e-6, art)) ...
    && abs(TBs.span(2) - dur) < 1e-9, 'spike clock: segments of 5 s clear of the periods, up to the recording''s end');
check(strcmp(errorId(@() chronuxTimeBase("range", Range=[30.1 31.9], Artifacts=art, Duration=dur, Segment=1)), ...
    'chronuxTimeBase:NoTrials'), 'a range inside an artifact period has no trial');
E = table((1:numel(ev)).', ev, 1 + mod((0:numel(ev)-1).', 2), 'VariableNames', {'epoch', 't0Continuous', 'groupIndex'});
E.Properties.UserData = struct('nDroppedEdge', 1, 'nDroppedArtifact', 2);
G = table([1; 2], ["odd"; "even"], [1 0 0; 0 0 1], [0; 0], 'VariableNames', {'index', 'label', 'color', 'n'});
TBa = chronuxTimeBase("aligned", E=E, Groups=G, Window=[-0.5 1], Label="Stim onset");
check(TBa.nTrials == numel(ev) && isequal(TBa.groups.n, [ceil(numel(ev) / 2); floor(numel(ev) / 2)]) ...
    && abs(TBa.span(1) - (ev(1) - 0.5)) < 1e-12 && contains(TBa.text, "Stim onset") && contains(TBa.text, "2 touching artifact"), ...
    'aligned: one trial per epoch, the groups counted, the span, what was left out');
TB1 = chronuxTimeBase("aligned", E=E, Groups=G, Window=[-0.5 1], UseGroups=false);
check(height(TB1.groups) == 1 && TB1.groups.n == numel(ev), 'UseGroups=false: every epoch in one group');

fprintf('\n== 4. the alignment ==\n');
Db = blockOf(lfp, fs, 2, [1501 40000]);
TBr = TBa;
TBr.starts = [2.1; 5.2345; 20];
TBr.groupIndex = [1; 1; 1];
[Xc, kept] = chronuxCut(Db, TBr, 1, "none");
r0 = round(TBr.starts * fs) + 1;
s0 = round(-0.5 * fs);
check(isequal(kept, 1:3) && size(Xc, 1) == 1501 && isequal(Xc(1 - s0, :).', r0) && isequal(Xc(1, :).', r0 + s0), ...
    'offset 0 of each trial is the row nearest its time 0 ((k-1)/fs), on a block that starts at row 1501');
TBr.starts = [1.2; 5];   % the first leaves the block (it starts at 1.5 s)
[~, kept, info] = chronuxCut(Db, TBr, 1, "none");
check(isequal(kept, 2) && info.droppedEdge == 1, 'a trial that leaves the block is left out and counted');

fprintf('\n== 4b. phaseCoherence (inter-trial phase coherence; no Chronux needed) ==\n');
durP = 200;
nPh = durP * fs;
tP = (0:nPh-1).' / fs;
evP = (5:3:185).' + 0.37 * rand(numel(5:3:185), 1);     % jittered: an ongoing rhythm's phase is random at each event
xP = 5 * sin(2 * pi * 25 * tP) + randn(nPh, 1);         % 25 Hz throughout, not locked to the events
for e = evP.'
    on = tP >= e & tP < e + 0.4;
    xP(on) = xP(on) + 5 * sin(pi * (tP(on) - e) / 0.4) .^ 2 .* sin(2 * pi * 12 * (tP(on) - e));   % a 12 Hz burst after each event,
    % the same phase every time; its Hann envelope keeps it near 12 Hz (an abrupt edge is a step locked to the event at every frequency)
end
EP = table((1:numel(evP)).', evP, 1 + mod((0:numel(evP)-1).', 2), 'VariableNames', {'epoch', 't0Continuous', 'groupIndex'});
EP.Properties.UserData = struct('nDroppedEdge', 0, 'nDroppedArtifact', 0);
TBp = chronuxTimeBase("aligned", E=EP, Groups=G, Window=[-0.5 1]);
Dp = blockOf(xP, fs, 1, rowsOf(TBp.span, fs, nPh));
Sp3 = chronuxSettings(struct('analysis', "itpc", 'window', [-0.5 1], 'TW', 2, 'K', 3, 'fpass', [0 100], 'err', "jackknife"));
Rp = phaseCoherence(Dp, TBp, Sp3, Dataset="demo");
[~, k12] = min(abs(Rp.f - 12));
[~, k25] = min(abs(Rp.f - 25));
hiP = Rp.f > 60;
check(Rp.kind == "phaseCoherence" && ~Rp.overTime && isequal(size(Rp.C), [numel(Rp.f) 1 2]) && all(Rp.f > 0) ...
    && all(Rp.C(:) >= 0 & Rp.C(:) <= 1 + 1e-12) && isequal(Rp.nTrials, TBp.groups.n.') && Rp.dataset == "demo" ...
    && Rp.tapers.K == 3 && isempty(Rp.t), ...
    'phaseCoherence: one ITPC per channel and group, 0 to 1, the 0 Hz bin left out, the trials counted');
check(all(Rp.C(k12, 1, :) > 0.8) && all(reshape(Rp.C(k25, 1, :), 1, []) < Rp.confC(1, :) + 0.05) ...
    && all(mean(Rp.C(hiP, 1, :) < reshape(Rp.confC(1, :), 1, 1, []), 1) > 0.85), ...
    sprintf(['a burst with the same phase every trial is phase-locked (ITPC %.2f at 12 Hz); an ongoing rhythm of random ' ...
    'phase (%.2f at 25 Hz) and noise stay under the level of random phases (%.2f)'], Rp.C(k12, 1, 1), Rp.C(k25, 1, 1), Rp.confC(1, 1)));
check(all(Rp.Clo(:) <= Rp.C(:) + 1e-12 & Rp.C(:) <= Rp.Chi(:) + 1e-12) && all(Rp.Clo(:) >= 0 & Rp.Chi(:) <= 1), ...
    'the jackknife bars bracket the ITPC, within 0 and 1');
S1t = Sp3; S1t.TW = 1; S1t.K = 1;
R1t = phaseCoherence(Dp, TBp, S1t);
ray = sqrt(-log(0.05) ./ R1t.nTrials);
check(all(abs(R1t.confC - ray) ./ ray < 0.15) && all(Rp.confC < R1t.confC), ...
    sprintf('one taper: the level of random phases is Rayleigh''s sqrt(-ln p / N) (%.3f, %.3f expected); averaging 3 tapers lowers it (%.3f)', ...
    R1t.confC(1), ray(1), Rp.confC(1)));
Rp2 = phaseCoherence(Dp, TBp, Sp3);
Snone = Sp3; Snone.err = "none";
Rn = phaseCoherence(Dp, TBp, Snone);
check(isequal(Rp2.confC, Rp.confC) && isempty(Rn.Clo) && all(isnan(Rn.confC(:))) && max(abs(Rn.C(:) - Rp.C(:))) < 1e-12, ...
    'the level is the same on every call (a fixed seed); err "none": the same ITPC, no level, no bars');
Sot = chronuxSettings(struct('analysis', "itpc", 'window', [-0.5 1], 'TW', 1, 'K', 1, 'fpass', [4 40], 'overTime', true, ...
    'movingwin', [0.25 0.025]));
Ro = phaseCoherence(Dp, TBp, Sot);
nWo = round(0.25 * fs);
fo12 = abs(Ro.f - 12) <= 2;
postO = Ro.t > 0.1 & Ro.t < 0.3;
preO = Ro.t > -0.35 & Ro.t < -0.15;
check(Ro.overTime && isequal(size(Ro.C), [numel(Ro.t) numel(Ro.f) 1 2]) && abs(Ro.t(1) - (-0.5 + (nWo - 1) / 2 / fs)) < 1e-12 ...
    && isempty(Ro.Clo) && mean(Ro.C(postO, fo12, 1, :), 'all') > mean(Ro.C(preO, fo12, 1, :), 'all') + 0.4, ...
    'over time: the ITPC over each moving window (its center, s from the event), the burst''s phase-locking after the event, not before');
TBrange = chronuxTimeBase("range", Range=[10 40], Fs=fs, NRows=nPh, Segment=1);
check(strcmp(errorId(@() phaseCoherence(Dp, TBrange, Sp3)), 'phaseCoherence:Aligned') ...
    && strcmp(errorId(@() phaseCoherence(Dp, TBp, setfield(Sot, 'movingwin', [2 0.1]))), 'phaseCoherence:Short') ...
    && strcmp(errorId(@() phaseCoherence(Dp, TBp, setfield(Sp3, 'fpass', [0 0.2]))), 'phaseCoherence:Fpass') ...   % (0.49 Hz bins: 0 Hz alone)
    && strcmp(errorId(@() phaseCoherence(Dp, TBp, Sot, MaxMB=1e-4)), 'phaseCoherence:TooLarge') ...
    && strcmp(errorId(@() phaseCoherence(Dp, TBp, Sp3, Check=@() error('test:stop', 'stop'))), 'test:stop'), ...
    'refused: a time base that is not aligned, a moving window longer than the epoch, no frequency in fpass, over MaxMB; a Check that throws stops it');

if ~ChronuxDataset.hasChronux()
    fprintf('\n(Chronux is not on the path: the analyses are not checked)\n');
else
    fprintf('\n== 5. chronuxSpectrum ==\n');
    S = chronuxSettings(struct('timeBase', "range", 'segmentSec', 2, 'fpass', [0 100], 'TW', 3, 'K', 5, 'err', "jackknife"));
    TBx = chronuxTimeBase("range", Range=[0 Inf], Artifacts=art, Fs=fs, NRows=n, Segment=2);
    Dx = blockOf(lfp, fs, [1 3], rowsOf(TBx.span, fs, n));
    R = chronuxSpectrum(Dx, TBx, S, Dataset="demo");
    [~, im] = max(R.S(:, 1));
    W = R.tapers.halfBandwidthHz;
    check(R.kind == "chronuxSpectrum" && abs(R.f(im) - 40) <= W && R.nTrials(1) == TBx.nTrials, ...
        sprintf('a 40 Hz sine peaks at %.2f Hz (within the +/-%.2g Hz bandwidth), over every segment', R.f(im), W));
    check(all(R.Slo(:) <= R.S(:) + 1e-9 & R.S(:) <= R.Shi(:) + 1e-9), 'the jackknife error bars bracket the spectrum');
    near10 = abs(R.f - 10) <= W;
    near20 = abs(R.f - 20) <= W;
    check(mean(R.S(near10, 2)) < 3 * mean(R.S(near20, 2)), ...
        'a 10 Hz burst inside an artifact period is not seen over a stretch');
    Snone = S; Snone.err = "none";
    R0 = chronuxSpectrum(Dx, TBx, Snone);
    check(isempty(R0.Slo) && max(abs(R0.S(:) - R.S(:)) ./ R.S(:)) < 1e-9 && R0.params.err == 0, ...
        'without error bars: the same spectrum, none');
    Sa = chronuxSettings(struct('window', [0 0.5], 'fpass', [0 100], 'err', "none"));
    Da = blockOf(lfp, fs, 1, rowsOf(TBa.span, fs, n));
    TBw = chronuxTimeBase("aligned", E=E, Groups=G, Window=[0 0.5]);
    Ra = chronuxSpectrum(Da, TBw, Sa);
    [~, ia] = max(Ra.S(:, 1, 1));
    check(isequal(Ra.nTrials, TBw.groups.n.') && abs(Ra.f(ia) - 30) <= Ra.tapers.halfBandwidthHz + 2 && size(Ra.S, 3) == 2, ...
        'epochs: one spectrum per group, the burst after each event at 30 Hz');
    check(strcmp(errorId(@() chronuxSpectrum(Dx, TBx, S, Check=@() error('test:stop', 'stop'))), 'test:stop'), ...
        'a Check that throws stops it');

    fprintf('\n== 6. chronuxSpecgram ==\n');
    Sg = chronuxSettings(struct('analysis', "specgram", 'window', [-1 1.5], 'movingwin', [0.25 0.05], 'fpass', [0 80], ...
        'TW', 2, 'K', 3, 'baseline', "db", 'baselineWindow', [-1 -0.1]));
    TBg = chronuxTimeBase("aligned", E=E, Groups=G, Window=[-1 1.5], UseGroups=false);
    Dg = blockOf(lfp, fs, 1, rowsOf(TBg.span, fs, n));
    Rg = chronuxSpecgram(Dg, TBg, Sg);
    f30 = abs(Rg.f - 30) <= 4;
    post = Rg.t > 0.15 & Rg.t < 0.35;
    pre = Rg.t > -0.8 & Rg.t < -0.3;
    inBase = Rg.t >= -1 & Rg.t <= -0.1;
    check(Rg.kind == "chronuxSpecgram" && Rg.aligned && mean(Rg.S(post, f30), 'all') > mean(Rg.S(pre, f30), 'all') + 6, ...
        'the 30 Hz burst after each event stands out over the baseline (dB change)');
    check(abs(mean(Rg.S(inBase, :), 'all')) < 1 && Rg.baseline.units == "dB change", 'a dB baseline is near 0 in its window');
    nW = round(0.25 * fs);
    check(abs(Rg.t(1) - (-1 + (nW - 1) / 2 / fs)) < 1e-12, 'each window''s time is its center, s from the event');
    Pone = 1 + rand(numel(Rg.t), 3);
    [Zone, uone] = chronuxNormalize(Pone, Rg.t, "db", [-1 -0.75], 0.25, fs);   % the first window's samples: -1 to -0.751 s
    check(uone == "dB change" && all(abs(Zone(1, :)) < 1e-12) && all(abs(Zone(2, :)) > 0) ...
        && strcmp(errorId(@() chronuxNormalize(Pone, Rg.t, "db", [-0.99 -0.74], 0.25, fs)), 'chronuxNormalize:NoBaseline') ...
        && strcmp(errorId(@() chronuxNormalize(Pone, Rg.t, "zscore", [-1 -0.75], 0.25, fs)), 'chronuxNormalize:NoBaseline') ...
        && strcmp(errorId(@() chronuxNormalize(Pone, Rg.t, "decibel", [-1 -0.75], 0.25, fs)), 'chronuxNormalize:BadMode'), ...
        ['a baseline exactly one moving window long takes the window starting on its start (its first to last sample ' ...
        'inside it), and none when the window grid misses it; a z-score of one window (SD 0) and an unknown mode are refused']);
    [Zc, uc] = chronuxNormalize(Pone, Rg.t, "zscore", [-1 -0.6], 0.25);   % no fs: each window spans 0.25 s around its time
    inc = Rg.t - 0.125 >= -1 - 1e-9 & Rg.t + 0.125 <= -0.6 + 1e-9;
    check(uc == "z" && nnz(inc) >= 2 && max(abs(Zc - (Pone - mean(Pone(inc, :))) ./ std(Pone(inc, :))), [], 'all') < 1e-12, ...
        sprintf('without fs a window spans winSec around its time (mtspecgrampt''s, the example script''s): a z-score over the %d inside', nnz(inc)));
    Sr = chronuxSettings(struct('analysis', "specgram", 'timeBase', "range", 'range', [20 40], 'movingwin', [0.5 0.25], 'fpass', [0 80]));
    TBq = chronuxTimeBase("range", Range=[20 40], Artifacts=art, Fs=fs, NRows=n, Segment=0.5);
    Dq = blockOf(lfp, fs, [1 3], rowsOf(TBq.span, fs, n));
    Rq = chronuxSpecgram(Dq, TBq, Sr);
    inArt = Rq.t > 30.3 & Rq.t < 31.7;
    out = Rq.t > 22 & Rq.t < 28;
    check(~Rq.aligned && all(isnan(Rq.S(inArt, :, :)), 'all') && all(isfinite(Rq.S(out, :, :)), 'all'), ...
        'a stretch: NaN over the artifact period, power elsewhere');
    check(strcmp(errorId(@() chronuxSpecgram(Dq, TBq, Sr, MaxMB=0.001)), 'chronuxSpecgram:TooLarge'), ...
        'a spectrogram over MaxMB is refused');

    fprintf('\n== 8. chronuxCoherence ==\n');
    Sc = chronuxSettings(struct('analysis', "coherence", 'timeBase', "range", 'segmentSec', 2, 'fpass', [0 100], ...
        'pairMode', "seed", 'seed', 1, 'channels', [2 3], 'err', "jackknife"));   % the block's columns: A1, A3, A4
    Dc = blockOf(lfp, fs, [1 3 4], rowsOf(TBx.span, fs, n));
    Rc = chronuxCoherence(Dc, TBx, Sc, Dataset="demo");
    check(isequal(Rc.pairs.a, [1; 1]) && isequal(Rc.pairs.b, [2; 3]) && isequal(Rc.pairs.label, ["A1-A3"; "A1-A4"]), ...
        'seed mode: the seed against every other channel picked');
    Sp = Sc; Sp.pairMode = "pair"; Sp.partner = 1;
    check(strcmp(errorId(@() chronuxCoherence(Dc, TBx, Sp)), 'chronuxCoherence:BadPair'), 'a channel with itself is refused');
    Sp.partner = 4;
    check(strcmp(errorId(@() chronuxCoherence(Dc, TBx, Sp)), 'chronuxCoherence:BadPair'), 'a channel not in the block is refused');
    k40 = abs(Rc.f - 40) == min(abs(Rc.f - 40));
    hiF = Rc.f > 60;
    expect = 2 * pi * 40 * lag / fs;
    check(Rc.kind == "chronuxCoherence" && Rc.C(k40, 2) > 0.95 && abs(abs(Rc.phi(k40, 2)) - expect) < 0.15, ...
        sprintf('a delayed copy is coherent at 40 Hz (C %.3f) with the delay''s phase (%.2f rad; %.2f expected)', ...
        Rc.C(k40, 2), abs(Rc.phi(k40, 2)), expect));
    check(mean(Rc.C(hiF, 1) < Rc.confC(1)) > 0.9 && isfinite(Rc.confC(1)) && all(Rc.Clo(:) <= Rc.C(:) + 1e-9), ...
        'noise stays under confC; the jackknife bars bracket C');
    Sg2 = chronuxSettings(struct('analysis', "coherence", 'overTime', true, 'timeBase', "range", 'range', [20 40], ...
        'movingwin', [0.5 0.25], 'fpass', [0 80], 'pairMode', "pair", 'seed', 1, 'partner', 2));
    Dq4 = blockOf(lfp, fs, [1 4], rowsOf(TBq.span, fs, n));
    Rcg = chronuxCoherence(Dq4, TBq, Sg2);
    check(Rcg.kind == "chronuxCohgram" && all(isnan(Rcg.C(inArt, :)), 'all') && all(isfinite(Rcg.C(out, :)), 'all') ...
        && size(Rcg.C, 3) == 1 && isequal(Rcg.pairs.b, 2) && Rcg.pairs.label == "A1-A4", ...
        'over time, a stretch: NaN over the artifact period; pair mode: the seed and its partner');

    fprintf('\n== 9. the spike analyses ==\n');
    lam = 20 * (1 + 0.9 * sin(2 * pi * 20 * t));          % a train modulated at 20 Hz
    t1 = t(rand(n, 1) < lam / fs);
    pk = (1 / 160 : 1 / 40 : dur - 0.1).';                  % the 40 Hz sine's peaks
    t2 = round(pk(rand(numel(pk), 1) < 0.5) * fs) / fs;   % at half the peaks, on the sample grid
    SPall = struct('times', struct('times', {t1, t2, t1}), 'labels', ["u1" "u2" "u3"], 'index', 1:3, ...
        'class', ["su" "su" "mua"], 'source', "units");
    TBp = chronuxTimeBase("range", Range=[0 Inf], Artifacts=art, Duration=dur, Segment=2);
    Ss = chronuxSettings(struct('analysis', "spikeSpectrum", 'timeBase', "range", 'fpass', [0 100], 'spikeFs', 1000, ...
        'err', "jackknife"));
    Rs = chronuxSpikeSpectrum(pickTrains(SPall, 1), TBp, Ss);
    band = Rs.f > 8;
    [~, ip] = max(Rs.S(band, 1));
    fb = Rs.f(band);
    check(Rs.kind == "chronuxSpikeSpectrum" && abs(fb(ip) - 20) <= Rs.tapers.halfBandwidthHz && abs(Rs.rate - 20) < 1.5 ...
        && abs(mean(Rs.S(Rs.f > 60, 1)) / Rs.rate - 1) < 0.2, ...
        sprintf('a train modulated at 20 Hz peaks at %.1f Hz; its rate %.1f spikes/s is where the spectrum tends', fb(ip), Rs.rate));
    Sf = chronuxSettings(struct('analysis', "spikeField", 'timeBase', "range", 'segmentSec', 2, 'fpass', [0 100], ...
        'fieldChannel', 1, 'err', "theoretical"));
    TBf = chronuxTimeBase("range", Range=[0 Inf], Artifacts=art, Fs=fs, NRows=n, Segment=2);
    Df = blockOf(lfp, fs, 1, rowsOf(TBf.span, fs, n));
    Rf = chronuxSpikeField(Df, pickTrains(SPall, [1 2]), TBf, Sf);
    k40 = abs(Rf.f - 40) == min(abs(Rf.f - 40));
    check(Rf.kind == "chronuxSpikeField" && Rf.C(k40, 2) > 0.5 && Rf.C(k40, 2) > Rf.confC(2) ...
        && Rf.C(k40, 1) < Rf.C(k40, 2) && isequal(Rf.pairs.label, ["u1-A1"; "u2-A1"]), ...
        sprintf('spikes locked to the 40 Hz field are coherent with it there (C %.2f; the other train %.2f)', Rf.C(k40, 2), Rf.C(k40, 1)));
    Su = chronuxSettings(struct('analysis', "unitCoherence", 'timeBase', "range", 'fpass', [2 100], 'pairMode', "pair", ...
        'unitSeed', 1, 'unitPartner', 3, 'err', "none"));
    Ru = chronuxUnitCoherence(pickTrains(SPall, [1 3]), TBp, Su);
    check(Ru.kind == "chronuxUnitCoherence" && min(Ru.C(:)) > 0.99 && isequal(Ru.pairs.label, "u1-u3"), ...
        'two identical trains have a coherence of 1');
    Su.unitPartner = 2;
    check(strcmp(errorId(@() chronuxUnitCoherence(pickTrains(SPall, [1 3]), TBp, Su)), ...
        'chronuxUnitCoherence:BadPair'), 'a partner not among the trains picked is refused');
    % the margin: trials 1.9995 s long on a 1 kHz grid that ends at 1.999 s; the second trial's only spike is stamped
    % 1.9993 s, past the grid, where Chronux's mtfftpt (which keeps every spike of a trial when none lies inside) gives NaN
    TBm = chronuxTimeBase("range", Range=[0 8], Duration=8, Segment=2);
    TBm.window = [0 1.9995];
    uA = [0.2; 0.5; 1.1; 3.9993; 4.4; 5.2; 7.0];
    uB = [0.3; 0.6; 1.3; 3.9992; 4.5; 5.1; 7.1];
    SPm = struct('times', struct('times', {uA, uB}), 'labels', ["u1" "u2"], 'index', 1:2, 'class', ["su" "su"], 'source', "units");
    Sm = Ss;
    Sm.err = "none";
    [dm, ~] = chronuxSpikeCut(SPm.times(1), TBm.starts, TBm.window, "window");
    pm = chronuxParams(Sm, 1000, diff(TBm.window));
    raw = mtspectrumpt(dm, pm, double(Sm.fscorr), 0:0.001:1.9995);
    Rm = chronuxSpikeSpectrum(SPm, TBm, Sm);
    Smu = Su;
    Smu.unitPartner = 2;
    Smu.err = "none";
    Rmu = chronuxUnitCoherence(SPm, TBm, Smu);
    check(any(isnan(raw)) && all(isfinite(Rm.S(:))) && all(Rm.zerosp(:) == 0) && all(isfinite(Rm.rate(:))) ...
        && all(isfinite(Rmu.C(:))) && Rmu.nTrials == 4, ...
        ['spikes stamped past the grid''s last point count there (chronuxOntoGrid): a spectrum and a coherence with ' ...
        'a trial whose only spike sits in the margin are finite, where Chronux''s own is NaN']);
    lam4 = 80 * ones(n, 1);
    for e = ev.'
        on = t >= e & t < e + 0.5;
        lam4(on) = 80 * (1 + 0.9 * sin(2 * pi * 30 * t(on)));   % firing modulated at 30 Hz after each event
    end
    SP4 = struct('times', struct('times', t(rand(n, 1) < lam4 / fs)), 'labels', "u4", 'index', 1, 'class', "su", 'source', "units");
    Sk = chronuxSettings(struct('analysis', "spikeSpecgram", 'window', [-1 1.5], 'movingwin', [0.25 0.05], 'fpass', [0 80], ...
        'TW', 2, 'K', 3, 'spikeFs', fs, 'baseline', "db", 'baselineWindow', [-1 -0.1]));
    Rk = chronuxSpikeSpecgram(SP4, TBg, Sk);
    fk = abs(Rk.f - 30) <= 4;
    check(Rk.kind == "chronuxSpikeSpecgram" && isequal(size(Rk.S), [numel(Rk.t) numel(Rk.f)]) && max(abs(Rk.t - Rg.t)) < 1e-12 ...
        && mean(Rk.S(post, fk), 'all') > mean(Rk.S(pre, fk), 'all') + 3 && abs(mean(Rk.S(inBase, :), 'all')) < 1 ...
        && Rk.baseline.units == "dB change" && abs(Rk.rate - 80) < 4, ...
        sprintf(['a spike spectrogram: firing modulated at 30 Hz after each event stands out over the baseline (%+.1f dB), ' ...
        'on the signal spectrogram''s window centers'], mean(Rk.S(post, fk), 'all') - mean(Rk.S(pre, fk), 'all')));
    Sk.movingwin = [3 0.05];
    check(strcmp(errorId(@() chronuxSpikeSpecgram(SP4, TBg, Sk)), 'chronuxSpikeSpecgram:Short') ...
        && strcmp(errorId(@() chronuxSpikeSpecgram(SP4, TBp, Sk)), 'chronuxSpikeSpecgram:Aligned'), ...
        'a spike spectrogram: a window longer than the epoch, and a stretch of the recording, are refused');
    nW = round(0.5 * fs);
    Sfo = chronuxSettings(struct('analysis', "spikeField", 'overTime', true, 'window', [-1 1.5], 'movingwin', [0.5 0.1], ...
        'fpass', [0 80], 'fieldChannel', 1));
    Rfo = chronuxSpikeField(Dg, pickTrains(SPall, [1 2]), TBg, Sfo);
    k40 = abs(Rfo.f - 40) == min(abs(Rfo.f - 40));
    check(Rfo.kind == "chronuxCohgram" && Rfo.aligned && isequal(size(Rfo.C), [numel(Rfo.t) numel(Rfo.f) 2]) ...
        && abs(Rfo.t(1) - (-1 + (nW - 1) / 2 / fs)) < 1e-12 && mean(Rfo.C(:, k40, 2)) > 0.5 && mean(Rfo.C(:, k40, 1)) < mean(Rfo.C(:, k40, 2)), ...
        sprintf('a spike-field coherogram over the epochs: the locked train is coherent with the field at 40 Hz in every window (mean C %.2f; the other %.2f)', ...
        mean(Rfo.C(:, k40, 2)), mean(Rfo.C(:, k40, 1))));
    Sfr = chronuxSettings(struct('analysis', "spikeField", 'overTime', true, 'timeBase', "range", 'range', [20 40], ...
        'movingwin', [0.5 0.25], 'fpass', [0 80], 'fieldChannel', 1));
    Rfr = chronuxSpikeField(blockOf(lfp, fs, 1, rowsOf(TBq.span, fs, n)), pickTrains(SPall, 2), TBq, Sfr);
    inArtF = Rfr.t > 30.3 & Rfr.t < 31.7;
    outF = Rfr.t > 22 & Rfr.t < 28;
    k40 = abs(Rfr.f - 40) == min(abs(Rfr.f - 40));
    check(Rfr.kind == "chronuxCohgram" && ~Rfr.aligned && all(isnan(Rfr.C(inArtF, :)), 'all') && all(isfinite(Rfr.C(outF, :)), 'all') ...
        && mean(Rfr.C(outF, k40)) > 0.5, 'a spike-field coherogram over a stretch: NaN over the artifact period, coherent at 40 Hz elsewhere');
    Suo = chronuxSettings(struct('analysis', "unitCoherence", 'overTime', true, 'window', [-1 1.5], 'movingwin', [0.5 0.1], ...
        'fpass', [2 100], 'pairMode', "pair", 'unitSeed', 1, 'unitPartner', 3));
    Ruo = chronuxUnitCoherence(pickTrains(SPall, [1 3]), TBg, Suo);
    check(Ruo.kind == "chronuxCohgram" && Ruo.aligned && isequal(size(Ruo.C), [numel(Ruo.t) numel(Ruo.f)]) ...
        && abs(Ruo.t(1) - (-1 + (nW - 1) / 2 / fs)) < 1e-12 && min(Ruo.C(:)) > 0.99, ...
        'a unit-unit coherogram over the epochs: two identical trains have a coherence of 1 in every window');
    Suo.timeBase = "range"; Suo.range = [20 40]; Suo.movingwin = [0.5 0.25];
    TBpr = chronuxTimeBase("range", Range=[20 40], Artifacts=art, Duration=dur, Segment=0.5);
    Rur = chronuxUnitCoherence(pickTrains(SPall, [1 3]), TBpr, Suo);
    inArtU = Rur.t > 30.3 & Rur.t < 31.7;
    outU = Rur.t > 22 & Rur.t < 28;
    check(~Rur.aligned && all(isnan(Rur.C(inArtU, :)), 'all') && all(Rur.C(outU, :) > 0.99, 'all'), ...
        'a unit-unit coherogram over a stretch: NaN over the artifact period, 1 elsewhere');

    fprintf('\n== 7. renderChronux ==\n');
    fig = figure('Visible', 'off');
    closeFig = onCleanup(@() close(fig));
    roles = PlotAesthetics.roles().Role;
    ok = true; why = strings(0, 1);
    cases = {R, struct('layout', "grid", 'scale', "db"); R, struct('layout', "overlay", 'scale', "log"); ...
        Ra, struct('layout', "grid", 'scale', "linear"); Rg, struct(); Rq, struct('scale', "linear"); ...
        Rc, struct('layout', "grid", 'showPhase', true); Rc, struct('layout', "overlay"); Rcg, struct(); ...
        Rs, struct('scale', "db"); Rf, struct('showPhase', true); Ru, struct('showPhase', false); Rk, struct(); ...
        Rfo, struct(); Ruo, struct()};
    for i = 1:size(cases, 1)
        Ri = cases{i, 1};
        d = Ri.settings.display;
        for f = string(fieldnames(cases{i, 2})).'; d.(f) = cases{i, 2}.(f); end
        h = renderChronux(Ri, fig, Display=d, Editable=false);
        C = PlotAesthetics.components(h.layout);
        if any(C.Role == "") || ~all(ismember(C.Role, roles))
            ok = false;
            why(end+1) = Ri.kind + " " + i + ": " + strjoin(unique(C.Type(C.Role == "" | ~ismember(C.Role, roles))), ", "); %#ok<AGROW>
        end
    end
    check(ok, "every component of every Chronux plot has a known role" + ifText(~ok, " (" + strjoin(why, "; ") + ")"));
    % four channels, four pairs overlaid (the two there are, twice): a color each
    R4 = R;
    R4.S = R.S(:, [1 2 1 2], :);
    if ~isempty(R.Slo); R4.Slo = R.Slo(:, [1 2 1 2], :); R4.Shi = R.Shi(:, [1 2 1 2], :); end
    R4.labels = R.labels([1 2 1 2]);
    R4.nTrials = R.nTrials([1 2 1 2], :);
    Rc4 = Rc;
    Rc4.C = Rc.C(:, [1 2 1 2], :);
    Rc4.phi = Rc.phi(:, [1 2 1 2], :);
    if ~isempty(Rc.Clo); Rc4.Clo = Rc.Clo(:, [1 2 1 2], :); Rc4.Chi = Rc.Chi(:, [1 2 1 2], :); end
    Rc4.confC = Rc.confC([1 2 1 2], :);
    Rc4.nTrials = Rc.nTrials([1 2 1 2], :);
    Rc4.pairs = Rc.pairs([1 2 1 2], :);
    four = {R4, Rc4};
    nColors = zeros(1, 2);
    nPages = zeros(1, 2);
    for i = 1:2
        d = four{i}.settings.display; d.layout = "overlay"; d.showPhase = false;
        h = renderChronux(four{i}, fig, Display=d, Editable=false);
        hl = findobj(h.axes(1), 'Tag', 'channelTrace');
        nColors(i) = size(unique(cell2mat(get(hl, {'Color'})), 'rows'), 1);
        nPages(i) = h.pages;
    end
    check(all(nColors == 4) && all(nPages == 1), ...
        sprintf('four channels and four pairs overlaid get four colors, on one page (%d and %d colors)', nColors));
    d = Rc.settings.display; d.showPhase = true;
    h = renderChronux(Rc, fig, Display=d, Editable=false);
    C = PlotAesthetics.components(h.layout);
    check(numel(h.axes) == 2 && any(C.Role == "phase") && any(C.Role == "confLine") ...
        && numel(findobj(fig, 'Type', 'axes')) == 4, 'coherence: a magnitude tile per pair with confC, and a phase tile under each');
    h = renderChronux(Rs, fig, Editable=false);
    check(any(PlotAesthetics.components(h.layout).Role == "rateLine"), 'a spike spectrum marks its mean rate');
    d = R.settings.display; d.maxTiles = 1; d.page = 2;
    h = renderChronux(R, fig, Display=d, Editable=false);
    check(h.pages == 2 && h.page == 2 && numel(h.axes) == 1 && contains(string(h.axes(1).Title.String), "A3"), ...
        'a tile a page: page 2 of 2 shows the second channel');
    uf = uifigure('Visible', 'off');
    closeUf = onCleanup(@() delete(uf));
    p = uipanel(uf);
    h = renderChronux(Rg, p, Editable=false);
    check(~isempty(h.layout) && isa(findobj(h.axes(1), 'Type', 'image'), 'matlab.graphics.primitive.Image'), ...
        'a spectrogram draws into a uifigure''s panel');
    d = Rg.settings.display; d.freqScale = "log";
    h = renderChronux(Rg, fig, Display=d, Editable=false);
    ax = h.axes(1);
    im = findobj(ax, 'Type', 'image');
    fp = Rg.f(Rg.f > 0);
    yc = linspace(im.YData(1), im.YData(end), size(im.CData, 1));   % the rows' centers, log10 Hz
    [~, r30] = min(abs(yc - log10(30)));
    [~, b30] = min(abs(Rg.f - 10 ^ yc(r30)));   % the bin that row lies in (the bins are even: the nearest)
    yl = ylim(ax);
    tk = reshape(str2double(string(ax.YTickLabel)), 1, []);
    check(isscalar(im) && size(im.CData, 1) > numel(fp) && yl(1) < log10(fp(1)) && yl(2) > log10(fp(end)) ...
        && max(abs(im.CData(1, :) - Rg.S(:, find(Rg.f > 0, 1)).')) < 1e-9 && max(abs(im.CData(r30, :) - Rg.S(:, b30).')) < 1e-9 ...
        && abs(Rg.f(b30) - 30) <= mean(diff(Rg.f)) / 2 + 1e-9 && numel(tk) >= 3 && all(ismember(tk, [1 2 5 10 20 50 100])) ...
        && max(abs(10 .^ ax.YTick - tk)) < 1e-9 && strcmp(ax.YScale, 'linear'), ...
        ['a spectrogram with display.freqScale "log": rows evenly spaced in log10 Hz on the y axis, the lowest the first bin ' ...
        'above 0 Hz (0 Hz left out), the row at 30 Hz the 30 Hz bin''s values, ticks at 2, 5, 10, 20, 50 ... labeled in Hz']);
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_ChronuxAnalysis:Failures', '%d checks failed.', nFail);
end
end


function D = blockOf(lfp, fs, channels, rows)
%blockOf  Rows ROWS ([r0 r1]) of the CHANNELS of LFP as the block the Chronux analyses take (figureChronuxLayer's shape).
D = struct('signal', "LFP", 'data', single(lfp(rows(1):rows(2), channels)), 'fs', fs, 'row0', rows(1), ...
    'channels', 1:numel(channels), 'labels', "A" + string(channels), 'units', "microvolts");
end


function rows = rowsOf(span, fs, n)
%rowsOf  The rows a span [t0 t1] (s) needs of a signal of N rows: those with (k-1)/FS in it, and one more each side.
rows = [max(1, floor(span(1) * fs + 1e-6)), min(n, ceil(span(2) * fs - 1e-6) + 2)];
end


function SP = pickTrains(SP, which)
%pickTrains  The trains WHICH of SP, keeping their numbers (SP.index).
SP.times = SP.times(which);
SP.labels = SP.labels(which);
SP.class = SP.class(which);
SP.index = SP.index(which);
end


function s = ifText(c, a)
if c; s = a; else; s = ""; end
end


function rmpathQuiet(p)
if p ~= ""
    w = warning('off', 'MATLAB:rmpath:DirNotFound');
    rmpath(p);
    warning(w);
end
end
