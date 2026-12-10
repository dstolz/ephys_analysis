function test_CSDEstimate()
%test_CSDEstimate  Verification suite for the current source density connectors.
%   Checks laminarColumns (a staggered shank merges into one profile, a true
%   two-column shank separates, "2d" positions, several shanks, unplaced
%   channels and small columns dropped, a gap breaks uniformity),
%   epochMatrixCSD on a made-up result (the group means in V, the epochs
%   scaled, median, a group without epochs, the errors) and sessionDataCSD
%   on a made-up session (the signal transposed and scaled, the kept trials
%   cut as mTRFExport.trials cuts them, an artifact drops a trial, the
%   errors); then the estimators on a known potential: icsdEstimate (the
%   standard method recovers the constant CSD of a quadratic potential in
%   uA/mm^3; every method puts the source of a Gaussian bump at its center,
%   is linear over pages, and the errors; the step method's ContPoints;
%   regressions: the standard method's scale against a hand-computed second
%   difference in SI, the Gaussian smoothing of spline and step leaving the
%   profile in place, the step method's grid centered on each contact and
%   empty above the surface, cond_top defaulting to cond, the four methods'
%   help against their code, a contact at the surface an error for the
%   spline, the matrix cache recomputing an unusable file and surviving a
%   folder at its path, the delta method refusing unequal spacing,
%   figure_folder and plot_CSD2) with the iCSD toolbox useICSD finds (the bundled
%   toolboxes/iCSD), and kcsdEstimate (the same bump, the fit at the
%   channels, a cross-validation's errors table, a 2-D layout, the linear
%   estimator Estimator=true returns, this machine's kCSD preferences
%   (AppPrefs group "CSD") read before the search but never over an
%   explicit Python, the errors; regression: LCurve without Lambdas does
%   what kCSD's own L_curve does) when a Python with kcsd is found. Either
%   estimator's section is skipped without its toolbox.
%
%   Usage:  test_CSDEstimate

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fullfile(fileparts(here), 'pipeline'));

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
    function id = errorId(fn)
        id = '';
        try
            fn();
        catch ME
            id = ME.identifier;
        end
    end

fprintf('\n== 1. laminarColumns ==\n');
% a staggered 16-site shank (makeSyntheticProbe's layout): x alternates 0 / 8 um, y = 25 um steps
site = (0:15).';
T = table("c" + string(site + 1), site + 1, zeros(16, 1), 8 * mod(site, 2), 25 * site, repmat("uV", 16, 1), ...
    'VariableNames', {'label', 'channel', 'shank', 'x', 'y', 'units'});
C = laminarColumns(T);
check(isscalar(C) && C.dim == 1 && numel(C.rows) == 16, 'auto: a staggered shank is one 16-channel profile');
check(isequal(C.rows, (16:-1:1).') && C.depth_mm(1) == 0 && all(diff(C.depth_mm) > 0), ...
    'the rows run from the top channel (largest y) down; depth 0 at the top, ascending');
check(abs(C.h_mm - 0.025) < 1e-12 && C.uniform && isequal(C.x_um, [0 8]) && isequal(C.pos_mm, C.depth_mm), ...
    'spacing 25 um, uniform, both x noted, pos_mm = depth_mm');
check(isequal(C.label, "c" + string(16:-1:1).') && isequal(C.channel, (16:-1:1).'), 'labels and channels follow the rows');
C2 = laminarColumns(T, Columns="separate");
check(numel(C2) == 2 && all([C2.dim] == 1) && all(arrayfun(@(c) numel(c.rows), C2) == 8) ...
    && abs(C2(1).h_mm - 0.05) < 1e-12 && C2(1).x_um == 0 && C2(2).x_um == 8, 'separate: one 8-channel profile per x, 50 um apart');
C3 = laminarColumns(T, Columns="2d");
check(isscalar(C3) && C3.dim == 2 && isequal(size(C3.pos_mm), [16 2]) && isequal(C3.pos_mm(:, 2), C3.depth_mm) ...
    && isequal(sort(unique(C3.pos_mm(:, 1))), [0; 0.008]), '2d: positions [x depth] in mm, x from the leftmost channel');
% a true two-column shank: the same depths in both columns separate under auto
T2 = T; T2.x = 20 * mod(site, 2); T2.y = 25 * floor(site / 2);
C4 = laminarColumns(T2);
check(numel(C4) == 2 && all(arrayfun(@(c) numel(c.rows), C4) == 8) && abs(C4(1).h_mm - 0.025) < 1e-12, ...
    'auto: two columns sharing depths give one profile per x');
C5 = laminarColumns(T2, Columns="merged");
check(isscalar(C5) && numel(C5.rows) == 16 && abs(C5.h_mm - 0.025) < 1e-12 && nnz(diff(C5.depth_mm) == 0) == 8, ...
    'merged: one profile of 16 with pairs at one depth; h from the steps between depths');
% two shanks, unplaced channels, a small column, Shanks=
T3 = [T; T];
T3.shank(17:32) = 1; T3.x(17:32) = T3.x(17:32) + 200; T3.channel(17:32) = 17:32;
T3.x(20) = NaN;                                   % one channel of shank 1 has no position
T3 = [T3; table("odd", 33, 2, 500, 0, "uV", 'VariableNames', T3.Properties.VariableNames)];
C6 = laminarColumns(T3);
check(numel(C6) == 2 && isequal([C6.shank], [0 1]) && numel(C6(2).rows) == 15 && ~ismember(20, C6(2).rows), ...
    'two shanks in order; the unplaced channel left out; a one-channel shank dropped');
check(~C6(2).uniform && abs(C6(2).h_mm - 0.025) < 1e-12, 'the gap the missing channel leaves breaks uniformity; h is the median step');
C7 = laminarColumns(T3, Shanks=1);
check(isscalar(C7) && C7.shank == 1, 'Shanks= keeps one shank');
check(isempty(laminarColumns(T3, MinChannels=20)), 'MinChannels above every column gives none');
check(strcmp(errorId(@() laminarColumns(T(:, {'label', 'channel'}))), 'laminarColumns:NoPositions'), 'no x, y: laminarColumns:NoPositions');

fprintf('\n== 2. epochMatrixCSD ==\n');
nT = 50; t = ((0:nT - 1).' - 10) / 1000;
E = table((1:6).', [1 1 2 2 1 3].', (1:6).' * 2, 'VariableNames', {'trial', 'resultGroup', 't0Continuous'});
X = single(randn(16, nT, 6));
R = struct('rowKind', "channel", 'valueUnits', "uV", 't', t, 'groupLabels', ["a"; "b"; "c"; "d"], ...
    'keys', "k1", 'settings', struct('data', "LFP", 'signal', struct('statistic', "mean")), ...
    'labels', struct('description', "d", 'event', "Stim", 'window', "w", 'groups', ["a" "b" "c" "d"]), ...
    'rows', T, 'epochs', struct('key', "k1", 'name', "n1", 'rows', (1:16).', 'E', E, 'spikes', [], 'data', X));
P = epochMatrixCSD(R);
check(isscalar(P) && P.key == "k1" && isequal(size(P.pots), [16 nT 4]) && isequal(size(P.epochs), [16 nT 6]), ...
    'one profile; pots [nChan x nTime x nGroups], epochs [nChan x nTime x nEpochs]');
expectA = mean(double(X(16:-1:1, :, [1 2 5])), 3) * 1e-6;
check(max(abs(P.pots(:, :, 1) - expectA), [], 'all') < 1e-12 && isequal(P.rows, (16:-1:1).'), ...
    'group a: the mean of its epochs, channels top down, uV -> V');
check(all(isnan(P.pots(:, :, 4)), 'all') && isequal(P.nEpochs, [3; 2; 1; 0]), 'a group without epochs is NaN; nEpochs counts');
check(max(abs(double(P.epochs(:, :, 3)) - double(X(16:-1:1, :, 3)) * 1e-6), [], 'all') < 1e-12 && isequal(P.group, E.resultGroup), ...
    'every epoch kept, scaled, with its group');
check(P.units == "V" && abs(P.fs - 1000) < 1e-9 && isequal(P.t, t) && P.cfg.scale == 1e-6 && P.cfg.data == "LFP", 'units, fs, t and cfg');
R2 = R; R2.settings.signal.statistic = "median";
P2 = epochMatrixCSD(R2);
check(max(abs(P2.pots(:, :, 1) - median(double(X(16:-1:1, :, [1 2 5])), 3) * 1e-6), [], 'all') < 1e-12, 'statistic median');
P3 = epochMatrixCSD(R, Columns="separate");
check(numel(P3) == 2 && isequal(size(P3(1).pots), [8 nT 4]), 'Columns= goes through: two profiles of 8');
R3 = R; R3.rows.units(:) = "V";
check(abs(epochMatrixCSD(R3).cfg.scale - 1) < eps, 'a result in V is not scaled');
check(strcmp(errorId(@() epochMatrixCSD(rmfield(R, 'epochs'))), 'epochMatrixCSD:NoEpochs'), 'no epochs: epochMatrixCSD:NoEpochs');
R4 = R; R4.rowKind = "unit";
check(strcmp(errorId(@() epochMatrixCSD(R4)), 'epochMatrixCSD:NotSignal'), 'a spike result: epochMatrixCSD:NotSignal');
R5 = R; R5.rows = R5.rows(:, {'label', 'channel', 'shank', 'units'});
check(strcmp(errorId(@() epochMatrixCSD(R5)), 'epochMatrixCSD:NoPositions'), 'no positions: epochMatrixCSD:NoPositions');
check(strcmp(errorId(@() epochMatrixCSD(R, MinChannels=20)), 'epochMatrixCSD:NoColumn'), 'no column big enough: epochMatrixCSD:NoColumn');
R6 = R; R6.rows.units(:) = "spikes/s";
check(strcmp(errorId(@() epochMatrixCSD(R6)), 'epochMatrixCSD:Units'), 'not a voltage: epochMatrixCSD:Units');

fprintf('\n== 3. sessionDataCSD ==\n');
fs = 1000; N = 5000;
sig = single(randn(N, 16));
trials = table([0.5; 1.5; 2.5; 3.5; 4.5], 'VariableNames', {'TrialOnset'});
groups = table((1:2).', ["x"; "y"], 'VariableNames', {'index', 'label'});
D = struct('key', "k1", 'name', "n1", 'data', "LFP", 'signal', sig, 'signalFs', fs, 'channels', T, ...
    'hasTrials', true, 'trials', trials, 'kept', [true; true; false; true; true], 'group', [1; 2; 0; 1; 2], ...
    'groups', groups, 'toContinuous', @(x) x, 'artifacts', [3.4 3.45], 'eventsContinuous', struct('Stim', [0.5 0.6]), ...
    'durationSec', N / fs, 'fs', 30000, 'variables', struct('probeDepth', 1200));
Q = sessionDataCSD(D);
check(isscalar(Q) && isequal(size(Q.signal), [16 N]) && isa(Q.signal, 'single') ...
    && max(abs(double(Q.signal) - double(sig(:, 16:-1:1)).' * 1e-6), [], 'all') < 1e-12, ...
    'the whole signal, [nChan x nSamples] top down, uV -> V, single');
check(~isfield(Q, 'pots') && isequal(Q.artifacts, [3.4 3.45]) && isequal(Q.events, D.eventsContinuous) && Q.cfg.groups.label(2) == "y", ...
    'no window: no epochs; artifacts, events and groups carried');
check(Q.cfg.variables.probeDepth == 1200, 'the dataset''s variables are in cfg');
Q2 = sessionDataCSD(D, Window=[-0.1 0.2]);
[Cc, keep, tt] = mTRFExport.trials(sig, fs, [0.5; 1.5; 3.5; 4.5], [-0.1 0.2], Artifacts=[3.4 3.45]);
check(isequal(Q2.t, tt(:)) && isequal(Q2.trial, [1; 2; 5]) && isequal(Q2.group, [1; 2; 2]), ...
    'kept trials cut in the window; the one touching the artifact dropped (keep = [1 1 0 1])');
check(isequal(keep, [true; true; false; true]) && max(abs(double(Q2.epochs(:, :, 2)) - Cc{2}(:, 16:-1:1).' * 1e-6), [], 'all') < 1e-12, ...
    'each epoch is mTRFExport.trials'' cut, channels top down, in V');
check(isequal(size(Q2.pots), [16 numel(tt) 2]) && max(abs(Q2.pots(:, :, 2) - mean(double(Q2.epochs(:, :, 2:3)), 3)), [], 'all') < 1e-12 ...
    && isequal(Q2.nEpochs, [1; 2]) && isequal(Q2.groupLabels, ["x"; "y"]), 'pots: the group means; nEpochs; the groups'' labels');
D2 = D; D2.signal = []; D2.data = "units";
check(strcmp(errorId(@() sessionDataCSD(D2)), 'sessionDataCSD:NoSignal'), 'spike data: sessionDataCSD:NoSignal');
D3 = D; D3.hasTrials = false;
check(strcmp(errorId(@() sessionDataCSD(D3, Window=[-0.1 0.2])), 'sessionDataCSD:NoTrials'), 'no trials: sessionDataCSD:NoTrials');
check(strcmp(errorId(@() sessionDataCSD(D, Window=[-0.1 0.2], Align="Nope")), 'sessionDataCSD:NoTrials'), 'no Align column: sessionDataCSD:NoTrials');

% the known potentials of sections 4 and 5: 16 channels 0.1 mm apart
depth = (0:15).' * 0.1;                               % mm below the top channel
tt = (0:99) / 1000;
bump = exp(-((depth - 0.75) / 0.2) .^ 2) * 1e-3;      % V, a Gaussian bump centered between channels 8 and 9
pots = bump .* (1 + 0 * tt);                          % constant in time
pots2 = cat(3, pots, 2 * pots);

fprintf('\n== 4. icsdEstimate (iCSD toolbox) ==\n');
if ~useICSD()
    fprintf('  (skipped: the iCSD toolbox is not on the path, and toolboxes/iCSD is missing)\n');
else
    % a quadratic potential: CSD = -cond * d2V/dz2 = -0.3 * 2a, a in V/m^2
    a = 1e3; z = depth * 1e-3;                        % m
    quad = (a * z .^ 2) .* (1 + 0 * tt);
    [csd, zs, info] = icsdEstimate(quad, depth, Method="standard", B1=0, Cond=0.3);
    expected = -0.3 * 2 * a * 1e-3;                   % A/m^3 -> uA/mm^3
    check(isequal(size(csd), [16 100]) && max(abs(zs - depth)) < 1e-12 && max(abs(csd(2:15, :) - expected), [], 'all') < 1e-9, ...
        sprintf('standard, unsmoothed: the quadratic''s constant CSD %.3g uA/mm^3 inside (got %.4g .. %.4g)', ...
        expected, min(csd(2:15, 1)), max(csd(2:15, 1))));
    check(info.method == "standard" && abs(info.h_mm - 0.1) < 1e-12 && info.uniform && info.units.csd == "uA/mm^3", 'info');
    [csdV, zV] = icsdEstimate(quad, depth, Method="standard", B1=0, Vaknin=false);
    check(isequal(size(csdV), [14 100]) && max(abs(zV - depth(2:15))) < 1e-12 && max(abs(csdV - expected), [], 'all') < 1e-9, ...
        'standard without Vaknin electrodes: the inner channels, the same CSD');
    for m = ["spline" "delta" "step" "standard"]
        [csd, zs] = icsdEstimate(pots, depth, Method=m);
        [~, i] = max(csd(:, 1));
        check(all(isfinite(csd), 'all') && size(csd, 2) == 100 && issorted(zs) && abs(zs(i) - 0.75) <= 0.1, ...
            sprintf('%s: finite, z ascending, the source (CSD > 0) of the bump within a spacing of its center (%.3g mm)', m, zs(i)));
        csd2 = icsdEstimate(pots2, depth, Method=m);
        check(isequal(size(csd2), [numel(zs) 100 2]) && max(abs(csd2(:, :, 2) - 2 * csd2(:, :, 1)), [], 'all') < 1e-9 * max(abs(csd2(:))), ...
            sprintf('%s: pages estimated at once, linear', m));
    end
    % amplitude: positions go to the toolbox in mm, Diam and GaussSigma in m, the CSD comes back in A/m^3.
    % spline, delta and step model one source (a column of Diam 0.5 mm) and agree on the bump's peak;
    % "standard" assumes sheets of infinite extent, which with no smoothing (B1 = 0) is what the
    % column approaches as Diam grows. A unit slip anywhere (mm for m, A for uA) breaks these ratios.
    pk = struct();
    for m = ["spline" "delta" "step"]
        c = icsdEstimate(pots, depth, Method=m);
        pk.(m) = max(c(:, 1));
    end
    c = icsdEstimate(pots, depth, Method="standard", B1=0);
    pk.standard = max(c(:, 1));
    p = [pk.spline pk.delta pk.step pk.standard];
    check(max(p) / min(p) < 1.3 && max(p(1:3)) / min(p(1:3)) < 1.05, ...
        sprintf('spline, delta, step and standard agree on the peak amplitude within 30%% (%.3g, %.3g, %.3g, %.3g uA/mm^3)', p));
    cD = icsdEstimate(pots, depth, Method="delta", B1=0, Diam=5e-3);       % a 5 mm column: nearly infinite sheets
    check(abs(max(cD(:, 1)) / pk.standard - 1) < 0.02, ...
        sprintf('delta with a 5 mm column and the standard method agree within 2%% (%.4g, %.4g uA/mm^3)', max(cD(:, 1)), pk.standard));
    check(pk.standard > 5 && pk.standard < 20, 'the peak is of the size -cond * d2V/dz2 of the bump (15 uA/mm^3 for sheets, sampled 0.1 mm apart)');
    csdN = icsdEstimate(cat(3, pots, NaN(size(pots))), depth, Method="delta");
    check(all(isnan(csdN(:, :, 2)), 'all') && all(isfinite(csdN(:, :, 1)), 'all'), 'an all-NaN page (a group without epochs) stays NaN, the rest estimated');
    check(strcmp(errorId(@() icsdEstimate(NaN(size(pots)), depth)), 'icsdEstimate:NoData'), 'nothing finite: icsdEstimate:NoData');
    [~, zS] = icsdEstimate(pots, depth, Method="spline", NumOut=120, GaussSigma=0);
    check(numel(zS) == 120 && abs(zS(1) + 0.1) < 1e-12 && abs(zS(end) - 1.6) < 1e-12, ...
        'spline: NumOut points, from the surface (one spacing above the top channel) to one spacing below the bottom one');
    check(strcmp(errorId(@() icsdEstimate(pots(1:15, :), depth)), 'icsdEstimate:Size'), 'rows and depths differ: icsdEstimate:Size');
    check(strcmp(errorId(@() icsdEstimate(pots, flip(depth))), 'icsdEstimate:Depths'), 'depths not ascending: icsdEstimate:Depths');
    gap = [1:7 9:16];
    for m = ["step" "delta"]
        check(strcmp(errorId(@() icsdEstimate(pots(gap, :), depth(gap), Method=m)), 'icsdEstimate:NotUniform'), ...
            sprintf('a gap: %s refuses with icsdEstimate:NotUniform', m));
    end
    csdG = icsdEstimate(pots(gap, :), depth(gap), Method="spline");
    check(all(isfinite(csdG), 'all'), 'spline takes the unequal spacing');
    check(strcmp(errorId(@() icsdEstimate(pots, depth, Method="spline", Surface=0)), 'icsdEstimate:Surface'), ...
        'spline with the top channel at the surface: icsdEstimate:Surface');
    [cS, zS, infoS] = icsdEstimate(pots, depth, Method="step", ContPoints=16 * 20);
    check(numel(zS) == 16 * 20 && abs(zS(1) + 0.0475) < 1e-12 && abs(zS(2) - zS(1) - 0.005) < 1e-12 && infoS.contPoints == 320 ...
        && all(isfinite(cS), 'all'), ...
        'step: ContPoints sets its grid (20 parts per spacing, sampled at their centers from half a spacing above the top channel)');

    % regression: the standard method's scale, -cond * (V(i+1) - 2 V(i) + V(i-1)) / h^2 in SI. The toolbox's
    % iCSD_standard divided by h in mm^2, so its CSD was 1e6 times too small.
    v5 = [0; 1; 3; 2; 5] * 1e-4;                       % V
    d5 = (0:4).' * 0.05;                               % mm
    hand = -0.3 * (v5(3:5) - 2 * v5(2:4) + v5(1:3)) / (0.05e-3) ^ 2;   % A/m^3: -12000, 36000, -48000
    cT = iCSD_standard(v5, d5 + 0.1, 0.54, 0, 0.3, applyVaknin=false);
    cE = icsdEstimate(v5, d5, Method="standard", B1=0, Vaknin=false);
    check(max(abs(cT - hand)) < 1e-9 * max(abs(hand)) && max(abs(cE - hand * 1e-3)) < 1e-9 * max(abs(hand)) * 1e-3, ...
        sprintf('standard: the hand-computed second difference in SI (%s A/m^3), from iCSD_standard and icsdEstimate (uA/mm^3)', ...
        mat2str(hand.', 5)));

    % regression: the Gaussian smoothing leaves the profile where it is. gaussian_filtering read its output up
    % to one grid step late (and, when 2.5 sigma was not a whole number of steps, sampled the filter
    % lopsidedly), moving the smoothed CSD toward the surface. A one-sample spike keeps its peak and its
    % centroid, still sums to 1, and the output is the centered convolution with the filter sampled at
    % 0, +-1, ... steps out to 2.5 sigma: for grid steps that divide 2.5 sigma and steps that do not
    % (1 um, 1.001 um, 7.7 um: the step method's default grid, 34.7 um: the spline's at NumOut 50).
    sg = 0.1e-3;
    okC = true;
    for st = [1e-6, 1e-3 / 999, 1e-4 / 13, 1.7e-3 / 49]
        nz = 2 * ceil(1.5e-3 / st) + 1;
        p0 = (nz + 1) / 2;
        x = zeros(nz, 1); x(p0) = 1;
        [zq, y] = gaussian_filtering((0:nz - 1).' * st, x, sg, 5 * sg);
        K = floor(2.5 * sg / st + 1e-6);
        g = exp(-((-K:K).' * st) .^ 2 / (2 * sg ^ 2));
        g = g / sum(g);
        [~, ip] = max(y);
        okC = okC && ip == p0 && abs(sum((1:nz).' .* y) / sum(y) - p0) < 1e-9 && abs(sum(y) - 1) < 1e-12 ...
            && max(abs(y - conv(x, g, 'same'))) < 1e-15 && isequal(zq, (0:nz - 1).' * st);
    end
    check(okC, 'smoothing: a spike keeps its peak and centroid, the filter sums to 1, the output is the centered convolution (4 grid steps)');
    for m = ["spline" "step"]
        [c1, z1] = icsdEstimate(pots(:, 1), depth, Method=m);
        [c0, z0] = icsdEstimate(pots(:, 1), depth, Method=m, GaussSigma=0);
        st = (z1(2) - z1(1)) * 1e-3;                   % m
        K = floor(2.5 * sg / st + 1e-6);
        g = exp(-((-K:K).' * st) .^ 2 / (2 * sg ^ 2));
        g = g / sum(g);
        check(isequal(z0, z1) && max(abs(c1 - conv(c0, g, 'same'))) < 1e-9 * max(abs(c1)), ...
            sprintf('%s: its smoothed CSD is its unsmoothed one convolved with the centered filter (grid %.3g um)', m, st * 1e6));
    end
    [cSy, zSy] = icsdEstimate(pots(:, 1), depth, Method="spline");   % NumOut 50 from -0.1 to 1.6 mm: symmetric about the bump
    check(max(abs(cSy - flip(cSy))) < 1e-9 * max(abs(cSy)) && abs(zSy(1) + zSy(end) - 1.5) < 1e-12, ...
        'spline: a bump midway down the column gives a symmetric smoothed CSD (it moved 35 um toward the surface before)');

    % regression: the step method samples each contact's interval at the centers of its parts. A known
    % step profile, 1 A/m^3 over contact 8's interval only (its potentials from F_const), comes back on
    % samples spread evenly about the contact, half a grid step inside each edge, the contact itself a
    % grid point when the parts are odd, and its smoothed centroid on the contact. iCSD_step used to
    % sample from the top edge: the samples, and the smoothed CSD, sat half a grid step (3.8 um) higher.
    el = (1:16).' * 0.1;
    potK = F_const(el.' * 1e-3, 0.5e-3, 0.3, 0.3) * ((1:16).' == 8);
    okS = true;
    for m = [13 12]
        [cK, zK] = iCSD_step(potK, el, gauss_sigma=0, cont_points=16 * m);
        on = abs(cK - 1) < 1e-6;
        dz = 0.1 / m;
        [cKs, zKs] = iCSD_step(potK, el, cont_points=16 * m);
        okS = okS && abs(mean(zK(on)) - 0.8) < 1e-12 && abs(min(zK(on)) - (0.75 + dz / 2)) < 1e-12 ...
            && abs(max(zK(on)) - (0.85 - dz / 2)) < 1e-12 && abs(sum(zKs(:) .* cKs) / sum(cKs) - 0.8) < 1e-9 ...
            && (mod(m, 2) == 0 || any(abs(zK - 0.8) < 1e-12 & abs(cK.' - 1) < 1e-6)) && isrow(zK);
    end
    check(okS, 'step: a known step comes back centered on its contact, half a grid step inside its edges (13 and 12 parts)');
    [~, zD] = icsdEstimate(pots(:, 1), depth, Method="step");      % ContPoints 200: 13 parts per spacing
    check(numel(zD) == 208 && abs(zD(1) - (-0.05 + 0.1 / 26)) < 1e-12 && min(abs(zD - 0.7)) < 1e-12, ...
        'step through icsdEstimate''s default ContPoints: 13 parts per spacing, the channels on the grid');
    % the step iCSD has no source above the surface (F_const integrates its top step from 0)
    [cU, zU] = icsdEstimate(pots(:, 1), depth, Method="step", GaussSigma=0, Surface=0.02);
    check(all(cU(zU < -0.02) == 0) && any(zU < -0.02) && all(cU(zU > -0.02 & zU < 0.05) ~= 0), ...
        'step with the top channel 0.02 mm deep: no CSD above the surface');

    % regression: cond_top defaults to cond (one medium) in the step and spline methods. iCSD_step's 0.3
    % made any other cond stop with its two-layer error; iCSD_spline's modeled two media.
    [s4, z4] = iCSD_step(pots(:, 1), depth + 0.1, cond=0.4);
    s4b = iCSD_step(pots(:, 1), depth + 0.1, cond=0.4, cond_top=0.4);
    p4 = iCSD_spline(pots(:, 1), (depth + 0.1).', cond=0.4);
    p4b = iCSD_spline(pots(:, 1), (depth + 0.1).', cond=0.4, cond_top=0.4);
    check(isequal(s4, s4b) && isequal(p4, p4b) && numel(z4) == size(s4, 1), 'step and spline: cond_top defaults to cond (cond 0.4, no cond_top)');

    % regression: the help of the four methods says what their code does (defaults, units, shapes, names)
    hs = help('iCSD_spline'); hd = help('iCSD_delta'); ht = help('iCSD_step'); hq = help('iCSD_standard');
    mult = char(215);                                  % the multiplication sign of their 'N x T' (UTF-8 in the help)
    nDoc = str2double(regexp(hs, 'num_out_zs\s+scalar integer\s+Number of spline grid points\. Default = (\d+)', 'tokens', 'once'));
    [cs1, zs1] = iCSD_spline(pots(:, 1), (depth + 0.1).');
    b0 = str2double(regexp(hd, 'B0\s+scalar double Filter coefficient\. Default = (\d+(?:\.\d+)?)', 'tokens', 'once'));
    b1 = str2double(regexp(hd, 'B1\s+scalar double Filter coefficient\. Default = (\d+(?:\.\d+)?)', 'tokens', 'once'));
    [cd1, zd1] = iCSD_delta(pots(:, 1), depth + 0.1);
    [~, zt1] = iCSD_step(pots(:, 1), depth + 0.1);
    [cq1, eq1] = iCSD_standard(pots(:, 1), depth + 0.1, 0.54, 0, 0.3, applyVaknin=false);
    check(startsWith(strtrim(hs), 'iCSD_spline') && contains(hs, 'Default = cond') && nDoc == numel(zs1) && size(cs1, 1) == nDoc ...
        && isrow(zs1) && contains(hs, ['1' mult 'M double   Spline grid positions [mm]']) && abs(zs1(1)) < 1e-12, ...
        'iCSD_spline''s help: its name, num_out_zs and cond_top defaults, ZS a row in mm from the surface');
    check(contains(hd, 'Electrode positions [mm]') && isequal(cd1, iCSD_delta(pots(:, 1), depth + 0.1, 0.3, 0.3, 0.5e-3, b0, b1)) ...
        && max(abs(zd1 - (depth + 0.1))) < 1e-12 && b0 == 0.54 && b1 == 0.23, ...
        'iCSD_delta''s help: EL_POS and zs in mm, the B0 and B1 defaults it states');
    check(contains(ht, 'iCSD_step(POT, EL_POS)') && ~contains(ht, 'COMPUTE_STEP_ICSD') && contains(ht, ['1' mult 'M double      Refined depth grid (mm)']) ...
        && isrow(zt1) && zt1(1) > 0 && zt1(1) < 0.1 && zt1(end) > 1.6 && zt1(end) < 1.65, ...
        'iCSD_step''s help: its name, ZS a row in mm (0.05 to 1.65 mm for contacts 0.1 to 1.6 mm deep)');
    check(contains(hq, ['(N-2)' mult 'T when applyVaknin is false']) && size(cq1, 1) == 14 && numel(eq1) == 16, ...
        'iCSD_standard''s help: the CSD''s rows and the positions it returns without Vaknin');

    % regression: a contact at the surface (the spline's top node, 0), or two at one position, make a spline
    % segment of zero length. compute_Ematrixes replaced its 1/0 by 1, which is not the limit as the contact
    % nears the surface (5.5% of the CSD's peak off); it is an error now. icsdEstimate never passes one.
    check(strcmp(errorId(@() iCSD_spline(pots(:, 1), depth.')), 'icsd:elPosPositive') ...
        && strcmp(errorId(@() compute_Ematrixes([1 1 2] * 1e-4)), 'icsd:elPosPositive') ...
        && strcmp(errorId(@() compute_Ematrixes([0 1 2] * 1e-4)), 'icsd:elPosPositive') ...
        && all(isfinite(icsdEstimate(pots(:, 1), depth, Method="spline")), 'all'), ...
        'spline: a contact at the surface, or two at one position, is an error (icsd:elPosPositive); icsdEstimate unaffected');

    % regression: the matrix cache. A saved matrix of the wrong size (a half-written or foreign file) is
    % computed again, a folder where the file goes does not stop the estimate, and no temporary file is
    % left. (Unusual sizes and spacings, so that no other MATLAB's matrices are touched.)
    mfc = matrix_folder();
    e9 = (1:9) * 3.71e-5;
    fdName = fullfile(mfc, ['Fd' make_filename(0.777e-3, 0, 9, e9(2) - e9(1), e9(1), 0.3, 0.3) '.mat']);
    fcName = fullfile(mfc, ['Fc' make_filename(0.777e-3, 0, 9, e9(2) - e9(1), e9(1), 0.3, 0.3) '.mat']);
    fsName = fullfile(mfc, ['Fcs' make_filename(0.777e-3, 0, 9, e9(2) - e9(1), e9(1), 0.3, 0.3) '.mat']);
    Fd = zeros(3); Fc = zeros(3); Fcs = zeros(3); tol = 1e-6;
    save(fdName, 'Fd'); save(fcName, 'Fc', 'tol'); save(fsName, 'Fcs', 'tol');
    sz = [size(F_delta(e9, 0.777e-3, 0.3, 0.3)); size(F_const(e9, 0.777e-3, 0.3, 0.3)); size(F_cubic_spline(e9, 0.777e-3, 0.3, 0.3))];
    okF = isequal(sz, [9 9; 9 9; 11 11]);
    delete(fdName); mkdir(fdName);
    try
        okF = okF && isequal(size(F_delta(e9, 0.777e-3, 0.3, 0.3)), [9 9]);
    catch
        okF = false;
    end
    rmdir(fdName, 's');
    okF = okF && isempty(dir(fullfile(mfc, 'tmp_*Fd_d777*.mat')));
    delete(fcName); delete(fsName);
    check(okF, 'matrix cache: a wrong-size saved matrix is computed again (delta, step, spline); a folder at the file''s path is no error; no temporary file left');
    eU = [1 2 3 5 6 7] * 3.71e-5;                    % unequally spaced: F_const computes, never saves
    fuName = fullfile(mfc, ['Fc' make_filename(0.777e-3, 0, 6, eU(2) - eU(1), eU(1), 0.3, 0.3) '.mat']);
    if isfile(fuName); delete(fuName); end
    FU = F_const(eU, 0.777e-3, 0.3, 0.3);
    check(~isfile(fuName) && isequal(size(FU), [6 6]), 'F_const: unequally spaced contacts are not cached (as F_cubic_spline)');

    % regression: the delta method needs equal spacing (F_delta places its sheets from the first spacing);
    % figure_folder runs (it asked fileparts for a fourth output); plot_CSD2 is named as its file
    gap = [1:7 9:16];
    check(strcmp(errorId(@() iCSD_delta(pots(gap, 1), depth(gap) + 0.1)), 'icsd:notEquallySpaced'), ...
        'delta: unequally spaced positions are an error (icsd:notEquallySpaced)');
    ffDir = tempname; mkdir(ffDir); copyfile(which('figure_folder'), ffDir);
    ffOld = addpath(ffDir);
    try
        ff = figure_folder();
        okFF = strcmp(ff, fullfile(ffDir, 'figs')) && isfolder(ff);
    catch
        okFF = false;
    end
    path(ffOld); rmdir(ffDir, 's');
    pc2 = fileread(which('plot_CSD2'));
    check(okFF && startsWith(pc2, 'function plot_CSD2('), 'figure_folder runs (in a copy); plot_CSD2 declares its own name');
end

fprintf('\n== 5. kcsdEstimate (kCSD-python) ==\n');
pyOk = true;
try
    kcsdEstimate(depth(1:3), pots(1:3, 1:2), Lambda=0);
catch ME
    if strcmp(ME.identifier, 'kcsdEstimate:NoPython')
        pyOk = false;
        fprintf('  (skipped: %s)\n', strtok(ME.message, newline));
    else
        rethrow(ME);
    end
end
if pyOk
    [csd, G, info] = kcsdEstimate(depth, pots, RInit=0.2, Lambda=0, Gdx=0.025);
    [~, i] = max(csd(:, 1));
    check(isequal(size(csd), [numel(G.x) 100]) && G.x(1) == 0 && abs(G.x(end) - 1.5) < 1e-9 && numel(G.x) == 61, ...
        'KCSD1D on the channels'' span at Gdx: [nX x nTime]');
    check(all(isfinite(csd), 'all') && abs(G.x(i) - 0.75) <= 0.1, sprintf('the source of the bump within a spacing of its center (%.3g mm)', G.x(i)));
    c = corrcoef(info.potEst(:, 1), pots(:, 1));
    check(isequal(size(info.potEst), [16 100]) && c(1, 2) > 0.99 && info.R == 0.2 && info.lambd == 0 && isempty(info.cv), ...
        'potEst reproduces the potentials (V); R and lambda as given; no cv');
    csd2 = kcsdEstimate(depth, pots2, RInit=0.2, Lambda=0, Gdx=0.025);
    check(isequal(size(csd2), [61 100 2]) && max(abs(csd2(:, :, 2) - 2 * csd2(:, :, 1)), [], 'all') < 1e-6 * max(abs(csd2(:))), ...
        'pages estimated at once, linear');
    [csdN, ~, infoN] = kcsdEstimate(depth, cat(3, pots(:, 1:5), NaN(16, 5)), RInit=0.2, Lambda=0, Gdx=0.05);
    check(all(isnan(csdN(:, :, 2)), 'all') && all(isfinite(csdN(:, :, 1)), 'all') && all(isnan(infoN.potEst(:, :, 2)), 'all'), ...
        'an all-NaN page (a group without epochs) stays NaN in csd and potEst, the rest estimated');
    check(strcmp(errorId(@() kcsdEstimate(depth, NaN(16, 3))), 'kcsdEstimate:NoData'), 'nothing finite: kcsdEstimate:NoData');
    [~, ~, infoCV] = kcsdEstimate(depth, pots(:, 1:5), Lambdas=[0 1e-6 1e-3], Rs=[0.1 0.2], Gdx=0.05);
    check(isequal(size(infoCV.cv.errors), [2 3]) && isequal(infoCV.cv.lambdas, [0; 1e-6; 1e-3]) && isequal(infoCV.cv.Rs, [0.1; 0.2]) ...
        && ismember(infoCV.R, [0.1 0.2]) && ismember(infoCV.lambd, [0 1e-6 1e-3]), ...
        'cross-validation over Lambdas and Rs: errors [nRs x nLambdas], the best pair used');
    pos2 = [repmat([0; 0.05], 8, 1), kron((0:7).' * 0.1, [1; 1])];   % two columns 50 um apart, 8 depths
    bump2 = exp(-((pos2(:, 2) - 0.35) / 0.15) .^ 2) * 1e-3 .* (1 + 0 * tt(1:10));
    [csd3, G3] = kcsdEstimate(pos2, bump2, RInit=0.15, Lambda=0, Gdx=0.025, Gdy=0.05);
    check(isequal(size(csd3), [numel(G3.x) numel(G3.y) 10]) && numel(G3.x) == 3 && numel(G3.y) == 15 && all(isfinite(csd3), 'all'), ...
        'KCSD2D on [x depth] positions: [nX x nY x nTime]');
    % several profiles in one Python run: cell arrays in and out, options per profile
    [csd1, G1, info1] = kcsdEstimate(depth, pots, RInit=0.2, Lambda=0, Gdx=0.05);
    [csdB, GB, infoB] = kcsdEstimate({depth, pos2, depth(1:12)}, {pots, bump2, pots(1:12, 1:10)}, Lambda=0, Gdx=0.05, Gdy=0.05, ...
        PerProfile=struct('RInit', {0.2; 0.15; 0.25}));
    check(iscell(csdB) && isequal(size(csdB), [1 3]) && iscell(GB) && iscell(infoB) && isequal(size(csdB{1}), size(csd1)) ...
        && max(abs(csdB{1} - csd1), [], 'all') < 1e-9 * max(abs(csd1(:))) && isequal(GB{1}.x, G1.x) && infoB{1}.R == info1.R, ...
        'a cell of profiles in one Python run: the first equals its own run');
    check(isequal(size(csdB{2}), [numel(GB{2}.x) numel(GB{2}.y) 10]) && isequal(size(csdB{3}), [numel(GB{3}.x) 10]) ...
        && isequal([infoB{1}.R infoB{2}.R infoB{3}.R], [0.2 0.15 0.25]) && all(isfinite(csdB{3}), 'all'), ...
        'a 1-D, a 2-D and a shorter profile together; PerProfile gives each its own R');
    check(strcmp(errorId(@() kcsdEstimate({depth, depth}, {pots})), 'kcsdEstimate:Size') ...
        && strcmp(errorId(@() kcsdEstimate({depth}, {pots}, PerProfile=struct('Nope', {1}))), 'kcsdEstimate:BadOption') ...
        && strcmp(errorId(@() kcsdEstimate({depth, depth}, {pots, pots}, PerProfile=struct('RInit', {0.2}))), 'kcsdEstimate:Size'), ...
        'cells of different sizes, a PerProfile field that is not an option, or too few elements: refused');
    check(strcmp(errorId(@() kcsdEstimate(depth(1:15), pots)), 'kcsdEstimate:Size'), 'rows and positions differ: kcsdEstimate:Size');
    check(strcmp(errorId(@() kcsdEstimate(rand(16, 3), pots)), 'kcsdEstimate:Dim'), 'three columns: kcsdEstimate:Dim');
    check(strcmp(errorId(@() kcsdEstimate(depth, pots, Python="no_such_python.exe")), 'kcsdEstimate:NoPython'), ...
        'a Python that does not run: kcsdEstimate:NoPython');
    % the linear estimator: CSD = estimator * POTS, after a cross-validation with the R and lambda chosen
    [csdE, GE, infoE] = kcsdEstimate(depth, pots(:, 1:5), Rs=[0.1 0.2], Lambdas=[0 1e-6], Gdx=0.05, Estimator=true);
    check(isequal(size(infoE.estimator), [numel(GE.x) 16]) ...
        && max(abs(infoE.estimator * pots(:, 1:5) - csdE), [], 'all') < 1e-6 * max(abs(csdE(:))), ...
        'Estimator=true: info.estimator [nGrid x nChan] per V reproduces the CSD (cross-validated: its R and lambda)');
    [csdE2, ~, infoE2] = kcsdEstimate(pos2, bump2, RInit=0.15, Lambda=0, Gdx=0.025, Gdy=0.05, Estimator=true);
    check(max(abs(infoE2.estimator * bump2 - reshape(csdE2, [], 10)), [], 'all') < 1e-6 * max(abs(csdE2(:))), ...
        '2-D: the estimator''s rows run x first, as CSD(:, :, t)(:)');
    check(~isfield(info, 'estimator') && isfield(info, 'source'), ...
        sprintf('without Estimator, no estimator; info.source says where kcsd came from ("%s")', info.source));
    % this machine's kCSD preferences (AppPrefs "CSD"): before the search, never over an explicit Python=
    restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU> cleared below: the run's own store comes back
    AppPrefs.setpref("CSD", "KCSDPython", info.python);
    if info.source ~= ""; AppPrefs.setpref("CSD", "KCSDFolder", info.source); end
    [~, ~, infoP] = kcsdEstimate(depth(1:3), pots(1:3, 1:2), Lambda=0);
    check(infoP.python == info.python && infoP.source == info.source, 'the KCSDPython and KCSDFolder preferences are used');
    AppPrefs.setpref("CSD", "KCSDPython", "no_such_python.exe");
    [~, ~, infoQ] = kcsdEstimate(depth(1:3), pots(1:3, 1:2), Lambda=0);
    check(infoQ.python == info.python, 'a preferred Python that does not run: the search goes on');
    AppPrefs.setpref("CSD", "KCSDPython", info.python);
    check(strcmp(errorId(@() kcsdEstimate(depth(1:3), pots(1:3, 1:2), Lambda=0, Python="no_such_python.exe")), 'kcsdEstimate:NoPython'), ...
        'an explicit Python= is the only one tried, whatever the preferences');
    clear restorePrefs
    % regression: LCurve without Lambdas does what kCSD's L_curve(lambdas=None) does (suggest_lambda() at
    % R_init: 20 lambdas from the kernel's smallest singular value to the standard deviation of its
    % diagonal), not the logspace(-10, -1, 100) of its docstring. kCSD itself, in the same Python, decides.
    lcPots = pots(:, 1:10) .* (1:10) + 1e-5 * sin((1:16).' * (1:10));
    [~, ~, infoL] = kcsdEstimate(depth, lcPots, LCurve=true, Rs=[0.1 0.2], RInit=0.15, Gdx=0.05);
    lcDir = tempname;
    mkdir(lcDir);
    lcClean = onCleanup(@() rmdir(lcDir, 's'));
    writeNPZ(fullfile(lcDir, 'in.npz'), struct('ele_pos', depth, 'pots', lcPots * 1e3), Shapes=struct('ele_pos', "full", 'pots', "full"));
    fid = fopen(fullfile(lcDir, 'lcurve.py'), 'w');
    fprintf(fid, '%s\n', 'import sys, json', 'import numpy as np', 'if sys.argv[2]:', '    sys.path.insert(0, sys.argv[2])', ...
        'import scipy.integrate as si', 'si.simps = getattr(si, "simps", si.simpson)', 'from kcsd import KCSD1D', ...
        'd = np.load(sys.argv[1])', ...
        'k = KCSD1D(d["ele_pos"].reshape(-1, 1), d["pots"], sigma=0.3, src_type="gauss", R_init=0.15, gdx=0.05)', ...
        'lam = k.suggest_lambda()', 'k.L_curve(lambdas=None, Rs=np.array([0.1, 0.2]))', ...
        'print("RESULT " + json.dumps({"first": float(lam[0]), "last": float(lam[-1]), "n": int(lam.size), "lambd": float(k.lambd), "R": float(k.R)}))');
    fclose(fid);
    [st, txt] = system(sprintf('"%s" "%s" "%s" "%s"', infoL.python, fullfile(lcDir, 'lcurve.py'), fullfile(lcDir, 'in.npz'), ...
        strrep(infoL.source, '\', '/')));
    tok = regexp(txt, 'RESULT (\{[^\n]*\})', 'tokens', 'once');
    if st ~= 0 || isempty(tok)
        check(false, sprintf('kCSD''s own L-curve ran (%s)', strtrim(txt)));
    else
        r = jsondecode(tok{1});
        check(numel(infoL.cv.lambdas) == r.n && abs(infoL.cv.lambdas(1) / r.first - 1) < 1e-9 && abs(infoL.cv.lambdas(end) / r.last - 1) < 1e-9 ...
            && abs(infoL.lambd / r.lambd - 1) < 1e-9 && infoL.R == r.R && contains(infoL.cv.criterion, "L-curve"), ...
            sprintf('LCurve without Lambdas: kCSD''s own %d lambdas (%.3g .. %.3g) and its choice (lambda %.3g, R %.3g)', ...
            r.n, r.first, r.last, r.lambd, r.R));
    end
    clear lcClean
end

fprintf('\n######## %d passed, %d failed ########\n', nPass, nFail);
if nFail > 0
    error('test_CSDEstimate:Failures', '%d check(s) failed.', nFail);
end
end
