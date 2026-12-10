function test_CSDEstimator()
%test_CSDEstimator  The pipeline's current source density estimator: csdOptions, csdEstimator, csdApply.
%   Checks:
%     1. csdOptions: the defaults are the Signals section's CSD_ settings;
%        missing fields filled, text in any case, list text for KRs and
%        KLambdas, the derivation's fields dropped; every bad value and
%        unknown field refused with its identifier
%     2. the bundled iCSD (toolboxes/iCSD): useICSD finds it; its matrix
%        cache is in tempdir, never in the repository; two unevenly spaced
%        columns that share N, the first spacing and the first position
%        (one cache file name) no longer share one spline matrix (the
%        regression test of F_cubic_spline's fix)
%     3. a single-shank linear probe, every iCSD method, grid "sites" and
%        "step": E's fields as the contract tabulates them; csdApply
%        equals icsdEstimate run on the same potentials; the points lie
%        on the toolbox's grid (the step method with an odd number of
%        parts per spacing); the step clamped to the spacing; standard
%        without Vaknin keeps the inner sites; a channel off the probe and
%        a two-channel shank are skipped; NaN samples; csdApply's errors
%     4. a two-shank probe, a staggered shank and a two-column shank under
%        Columns "auto", "separate" and "merged" (channels at one depth
%        averaged into one site); an unevenly spaced column refused by the
%        delta, step and standard methods with the column named, taken by
%        the spline; no positions, or no column of 3, give an E with no
%        columns and no error
%     5. a known sink / source pair pushed through the forward model (a
%        cylinder of uniform CSD per depth): every iCSD method, at the
%        sites and on a 10 um grid, puts the source (CSD > 0) and the sink
%        (< 0) within one spacing of their depths (spline and step
%        smoothed by 50 um: the default 100 um, wider than the 40 um
%        sources, moves the peaks apart by about one spacing); and the
%        magnitude, unsmoothed, each method against the forward model it
%        assumes (spline, step, delta: the cylinder; standard: planar
%        sheets), recovered / true peak within 0.8 .. 1.25
%     5b. bad channels (chan.bad): the spline on both grids (W's column 0,
%        the points unchanged, the good sites' estimate the dropped-channel
%        one, the bad site's own error, and the errors with the channel
%        interpolated and used, printed), a bad bottom site, delta / step /
%        standard refused (csdEstimator:BadChannel), the NotUniform message,
%        a site of two averaged channels with one or both bad, a column
%        left with fewer than 3 good sites; kCSD's (in 6): 1-D fixed and
%        cross-validated (the sample read on good channels only), 2-D
%     6. kCSD-python (skipped when no Python with kcsd is found): 1-D with
%        R and lambda fixed, cross-validated (the Rs from the spacing, or
%        KRs) and by the L-curve; csdApply equals kcsdEstimate on the same
%        potentials; the source pair recovered; two shanks in one Python
%        run; 2-D over a staggered shank on both grids (point order,
%        gridSize) and a one-x shank estimated in 1-D; the errors for a
%        missing or wrong Sample; an informational timing (32 channels,
%        cross-validation on 2000 samples)
%   Needs no data files; section 6 needs a Python with numpy, scipy and
%   kcsd (kcsdEstimate's search).
%
%   Usage:  test_CSDEstimator
%
%   See also csdOptions, csdEstimator, csdApply, test_CSDEstimate.

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'analysis'));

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
    function [id, msg] = errorOf(fcn)
        id = ''; msg = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
            msg = ME.message;
        end
    end
relErr = @(a, b) max(abs(double(a) - double(b)), [], 'all') / max(max(abs(double(b)), [], 'all'), eps);

fprintf('\n== 1. csdOptions ==\n');
D = EphysPipelineConfig.defaults("Signals");
o = csdOptions();
names = ["Method" "Layout" "Columns" "Grid" "StepUm" "Cond" "CondTop" "DiamMm" "SmoothMm" "ThreePoint" ...
    "Vaknin" "SurfaceMm" "KSelect" "KR" "KLambda" "KRs" "KLambdas" "KSampleN" "KH" "KNSources" "KSrcType" "KExtMm"];
same = true;
for n = setdiff(names, ["KRs" "KLambdas"])
    same = same && isequaln(o.(n), D.("CSD_" + n));
end
check(isequal(string(fieldnames(o)).', names) && same && isequal(o.KRs, zeros(1, 0)) && isequal(o.KLambdas, zeros(1, 0)), ...
    'csdOptions(): every estimator field, the Signals defaults (KRs, KLambdas "" -> [])');
o2 = csdOptions(struct('Method', 'KCSD', 'KRs', "0.05, 0.1", 'KLambdas', '0 1e-5', 'Fs', 500, 'NotchHz', "60", ...
    'Overwrite', true, 'ThreePoint', 0));
check(o2.Method == "kcsd" && isequal(o2.KRs, [0.05 0.1]) && isequal(o2.KLambdas, [0 1e-5]) && ~isfield(o2, 'Fs') ...
    && ~isfield(o2, 'NotchHz') && o2.ThreePoint == false && islogical(o2.ThreePoint) && o2.Grid == "sites", ...
    'a partial struct: text in any case, list text read, the derivation''s fields dropped, the rest filled');
check(isequaln(csdOptions(o2), o2) && isequaln(csdOptions([]), o), 'csdOptions is idempotent; [] gives the defaults');
bad = { ...
    struct('Nope', 1), 'csdOptions:Field'; struct('Method', "csd"), 'csdOptions:Method'; ...
    struct('StepUm', 4), 'csdOptions:StepUm'; struct('Layout', "2d"), 'csdOptions:Layout'; ...
    struct('Method', "step", 'CondTop', 0.5), 'csdOptions:CondTop'; struct('KRs', "-1"), 'csdOptions:KRs'; ...
    struct('KLambdas', [1 NaN]), 'csdOptions:KLambdas'; struct('KSampleN', 2.5), 'csdOptions:KSampleN'; ...
    struct('SurfaceMm', 0), 'csdOptions:SurfaceMm'; struct('Cond', -1), 'csdOptions:Cond'; ...
    struct('Grid', 7), 'csdOptions:Grid'; struct('Vaknin', 2), 'csdOptions:Vaknin'; ...
    struct('KSrcType', "box"), 'csdOptions:KSrcType'; 5, 'csdOptions:Input'};
ok = true;
for i = 1:size(bad, 1)
    id = errorOf(@() csdOptions(bad{i, 1}));
    if ~strcmp(id, bad{i, 2}); ok = false; fprintf('    %s gave "%s"\n', bad{i, 2}, id); end
end
check(ok, sprintf('%d bad values and fields refused with csdOptions:<Field>', size(bad, 1)));
check(isequal(csdOptions(struct('Method', "kcsd", 'Layout', "2d")).Layout, "2d") ...
    && isnan(csdOptions(struct('Method', "step", 'CondTop', NaN)).CondTop), 'Layout "2d" with kcsd; step with CondTop NaN');

fprintf('\n== 2. the bundled iCSD ==\n');
before = which('iCSD_spline');
check(useICSD() && ~isempty(which('iCSD_standard')) && ~isempty(which('F_delta')), 'useICSD: the iCSD methods are on the path');
if isempty(before)
    check(startsWith(which('iCSD_spline'), fullfile(repo, 'toolboxes', 'iCSD')), 'without an iCSD on the path, the bundled toolboxes/iCSD is added');
else
    fprintf('  (an iCSD was on the path before the suite: %s)\n', before);
end
mf = matrix_folder();
check(isfolder(mf) && ~startsWith(mf, repo, 'IgnoreCase', true), sprintf('the matrix cache is outside the repository (%s)', mf));
% two 15-channel columns, 0.1 mm apart with a different channel out: the same N, first spacing and first
% position (the surface given, so both pass the toolbox bit-identical first positions), hence one cache file
% name. Before the fix, B after A loaded A's matrix: its estimator was off by half its largest weight.
dA = (0:15).' * 0.1; dA(6) = []; dB = (0:15).' * 0.1; dB(12) = [];
elA = (dA.' + 0.1) * 1e-3; elB = (dB.' + 0.1) * 1e-3;
check(isequal(make_filename(0.5e-3, 0, 15, elA(2) - elA(1), elA(1), 0.3, 0.3), make_filename(0.5e-3, 0, 15, elB(2) - elB(1), elB(1), 0.3, 0.3)), ...
    'the two uneven layouts share one cache file name (the collision''s precondition)');
cached = @(N) dir(fullfile(mf, sprintf('Fcs*_N%d_*.mat', N)));
forget = @(N) arrayfun(@(f) delete(fullfile(f.folder, f.name)), cached(N));
forget(15);
WA = icsdEstimate(eye(15), dA, Method="spline", Surface=0.1);
WB = icsdEstimate(eye(15), dB, Method="spline", Surface=0.1);
forget(15);
WBfresh = icsdEstimate(eye(15), dB, Method="spline", Surface=0.1);
check(isempty(cached(15)) && isequal(WB, WBfresh) && max(abs(WA - WB), [], 'all') > 0.1 * max(abs(WB), [], 'all'), ...
    'an unevenly spaced spline is not cached: the second layout gets its own matrix, not the first''s');
forget(16);
WU = icsdEstimate(eye(16), (0:15).' * 0.1, Method="spline");
check(~isempty(cached(16)) && all(isfinite(WU), 'all') && isequal(icsdEstimate(eye(16), (0:15).' * 0.1, Method="spline"), WU), ...
    'an equally spaced spline is cached as before, and the cached matrix gives the same estimate');
check(~isfolder(fullfile(repo, 'toolboxes', 'iCSD', 'methods', 'saved')), 'nothing written into toolboxes/iCSD');

fprintf('\n== 3. a single-shank linear probe ==\n');
rng(3);
n = 16;
k = (0:n - 1).';
chan = table((1:n + 3).', ["c" + string(1:n).'; "off"; "s9a"; "s9b"], [zeros(n, 1); NaN; 500; 500], ...
    [25 * (n - k); 100; 50; 25], [zeros(n, 1); 0; 9; 9], 'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
nS = 400;
POT = cumsum(randn(nS, n + 3), 1) * 20;              % uV
iMethods = ["spline" "delta" "step" "standard"];
for m = iMethods
    E = csdEstimator(chan, struct('Method', m));
    c = E.columns(1);
    Y = csdApply(E, POT);
    args = namedargs2cell(c.icsd.options);
    [Cd, z] = icsdEstimate(POT(:, c.cols).' * 1e-6, c.icsd.depth_mm, args{:});
    Yd = interp1(z, Cd, E.points.depth_mm(c.points)).';
    onGrid = all(min(abs(z - E.points.depth_mm(c.points).'), [], 1) < 1e-9);
    check(isa(Y, 'single') && isequal(size(Y), [nS n]) && relErr(Y, Yd) < 1e-5 && onGrid, ...
        sprintf('%s, sites: csdApply equals icsdEstimate on the same potentials (rel. %.2g); every site on its grid (%d points)', ...
        m, relErr(Y, Yd), numel(z)));
end
check(E.method == "standard" && E.layout == "1d" && E.grid == "sites" && E.units == "uA/mm^3" && E.potentialUnits == "uV" ...
    && isequaln(E.options, csdOptions(struct('Method', "standard"))), 'method, layout, grid, units, potentialUnits, options');
check(iscellstr(E.labels) && isequal(size(E.labels), [n 1]) && isequal(string(E.labels), "c" + string(1:n).') ...
    && isequal(E.skipped, [17; 18; 19]), 'labels: the channels'' (top down); the off-probe channel and the two-channel shank skipped');
P = E.points;
check(isequal(P.column, ones(n, 1)) && isequal(P.shank, zeros(n, 1)) && isequal(P.x_um, zeros(n, 1)) ...
    && isequal(P.y_um, 25 * (n - k)) && max(abs(P.depth_mm - 0.025 * k)) < 1e-12 && isequal(P.channel, (1:n).'), ...
    'points: column, shank, x_um, y_um (probe frame), depth_mm below the top site, channel');
check(isscalar(E.columns) && c.dim == 1 && isequal(c.cols, (1:n).') && isequal(c.channels, (1:n).') && c.shank == 0 ...
    && isequal(c.x_um, 0) && abs(c.h_mm - 0.025) < 1e-12 && c.uniform && isnan(c.step_um) && isequal(c.points, (1:n).') ...
    && isequal(c.gridSize, [n 1]) && isequal(size(c.W), [n n]) && isempty(c.kcsd) && isequal(c.pos_mm, c.depth_mm), ...
    'columns: shank, x_um, dim, cols, channels, depth_mm, pos_mm, h_mm, uniform, step_um, points, gridSize, W, kcsd');
EV = csdEstimator(chan, struct('Method', "standard", 'Vaknin', false));
check(isequal(string(EV.labels), "c" + string(2:n - 1).') && isequal(size(EV.columns.W), [n - 2 n]), ...
    'standard without Vaknin: the inner sites only');
for m = iMethods
    E = csdEstimator(chan, struct('Method', m, 'Grid', "step", 'StepUm', 10));
    c = E.columns(1);
    Y = csdApply(E, POT);
    args = namedargs2cell(c.icsd.options);
    [Cd, z] = icsdEstimate(POT(:, c.cols).' * 1e-6, c.icsd.depth_mm, args{:});
    Yd = interp1(z, Cd, E.points.depth_mm).';
    onGrid = all(min(abs(z - E.points.depth_mm.'), [], 1) < 1e-9) || any(m == ["delta" "standard"]);   % those two: the sites only
    note = "";
    if any(m == ["spline" "step"]); note = ", every point on its grid"; end
    check(numel(E.labels) == 38 && max(abs(E.points.depth_mm - (0:37).' * 0.01)) < 1e-12 && c.step_um == 10 ...
        && all(isnan(E.points.channel)) && relErr(Y, Yd) < 1e-5 && onGrid, ...
        sprintf('%s, every 10 um: 38 points from the top site down, csdApply equals icsdEstimate there (rel. %.2g)%s', ...
        m, relErr(Y, Yd), note));
end
% regression: the step iCSD samples each site's interval at the centers of its parts, so csdEstimator
% takes an odd number of parts to put the sites on its grid (it took an even number when the toolbox
% sampled from the top edge)
Est = csdEstimator(chan, struct('Method', "step"));
parts = Est.columns.icsd.options.ContPoints / n;
zst = Est.columns.icsd.z_mm;
check(mod(parts, 2) == 1 && parts >= 25 && abs(zst(1) - (-0.0125 + 0.025 / parts / 2)) < 1e-12, ...
    sprintf('step: %d parts per spacing (odd), sampled at their centers', parts));
check(isequal(E.labels([1 2 end]), {'sh0 z0'; 'sh0 z10'; 'sh0 z370'}) && max(abs(E.points.y_um - (400 - (0:37).' * 10))) < 1e-9 ...
    && isequal(E.columns.gridSize, [38 1]), 'step labels from shank and depth; y_um in the probe frame; gridSize [nz 1]');
E25 = csdEstimator(chan, struct('Method', "spline", 'Grid', "step", 'StepUm', 100));
Es = csdEstimator(chan, struct('Method', "spline"));
check(E25.columns.step_um == 25 && numel(E25.labels) == n && max(abs(E25.columns.W - Es.columns.W), [], 'all') < 1e-12, ...
    'a step above the spacing is the spacing (25 um): the sites, the same estimator');
POTn = POT; POTn(5, 3) = NaN;
Yn = csdApply(Es, POTn);
check(all(isnan(Yn(5, :))) && nnz(isnan(Yn)) == n, 'a NaN in a channel makes that sample NaN at the column''s points only');
check(strcmp(errorOf(@() csdApply(Es, POT(:, 1:10))), 'csdApply:Size'), 'too few POT columns: csdApply:Size');
Ysingle = csdApply(Es, single(POT));
check(relErr(Ysingle, csdApply(Es, POT)) < 1e-6, 'single potentials in, the same CSD');

fprintf('\n== 4. shanks and columns ==\n');
two = [chan(1:12, :); chan(1:12, :)];
two.channel(13:24) = 13:24; two.label(13:24) = "d" + string(1:12); two.shank(13:24) = 1; two.x(13:24) = 250;
E2 = csdEstimator(two, struct('Method', "delta"));
P2 = POT(:, 1:12);
Y2 = csdApply(E2, [P2, P2]);
Y2b = csdApply(E2, [P2, 2 * P2]);
check(numel(E2.columns) == 2 && isequal([E2.columns.shank], [0 1]) && isequal(E2.columns(2).points, (13:24).') ...
    && numel(unique(E2.labels)) == 24 && isequal(E2.points.column, [ones(12, 1); 2 * ones(12, 1)]) && isempty(E2.skipped), ...
    'two shanks: a column each, their points in order, labels unique');
check(relErr(Y2(:, 1:12), Y2(:, 13:24)) < 1e-6 && relErr(Y2b(:, 1:12), Y2(:, 1:12)) < 1e-12 && relErr(Y2b(:, 13:24), 2 * Y2(:, 13:24)) < 1e-6, ...
    'each shank''s CSD comes from its own channels only');
stag = chan(1:n, :); stag.x = 8 * mod(k, 2);
Ea = csdEstimator(stag, struct('Method', "spline"));
Ep = csdEstimator(stag, struct('Method', "spline", 'Columns', "separate"));
check(isscalar(Ea.columns) && numel(Ea.labels) == n && isequal(Ea.columns.x_um, [0 8]) && isequal(Ea.points.x_um, 8 * mod(k, 2)) ...
    && numel(Ep.columns) == 2 && abs(Ep.columns(1).h_mm - 0.05) < 1e-12 && isequal(Ep.columns(2).cols, (2:2:n).'), ...
    'a staggered shank: "auto" one 16-site column (each site''s own x), "separate" two of 8 at 50 um');
twoCol = chan(1:n, :); twoCol.x = 20 * mod(k, 2); twoCol.y = 25 * (8 - floor(k / 2));
Et = csdEstimator(twoCol, struct('Method', "delta"));
Em = csdEstimator(twoCol, struct('Method', "delta", 'Columns', "merged"));
cm = Em.columns;
check(numel(Et.columns) == 2 && all(arrayfun(@(c) numel(c.points), Et.columns) == 8), 'a two-column shank: "auto" one column per x');
check(isscalar(cm) && numel(Em.labels) == 8 && isequal(size(cm.W), [8 16]) && max(abs(cm.W(:, 1:2:end) - cm.W(:, 2:2:end)), [], 'all') == 0 ...
    && isequal(Em.labels(1:2), {'c1+c2'; 'c3+c4'}) && isequal(Em.points.channel, (1:2:n).') && isequal(Em.points.x_um, 10 * ones(8, 1)), ...
    '"merged": channels at one depth averaged into one site (equal weights), labels joined, the first channel, the mean x');
EpS = csdEstimator(twoCol, struct('Method', "delta", 'Grid', "step", 'StepUm', 25));
check(isequal(EpS.labels([1 9]), {'sh0 x0 z0'; 'sh0 x20 z0'}), 'step labels name x when the shank has several columns');
gap = chan; gap.x(6) = NaN;
for m = ["delta" "step" "standard"]
    [id, msg] = errorOf(@() csdEstimator(gap, struct('Method', m)));
    check(strcmp(id, 'csdEstimator:NotUniform') && contains(msg, "shank 0") && contains(msg, '"spline"') && contains(msg, '"kcsd"') && ~contains(msg, "interpolat"), ...
        sprintf('a gap: %s refuses with csdEstimator:NotUniform, naming the column and the remedy', m));
end
Eg = csdEstimator(gap, struct('Method', "spline"));
check(numel(Eg.labels) == n - 1 && ~Eg.columns.uniform && all(isfinite(Eg.columns.W), 'all') && ismember(6, Eg.skipped), ...
    'the spline takes the gap; the dropped channel is skipped');
E0 = csdEstimator(chan(:, {'channel', 'label', 'shank'}), struct());
E1 = csdEstimator(chan([1 2 18 19], :), struct());
allNaN = chan; allNaN.x(:) = NaN;
E3 = csdEstimator(allNaN, struct());
check(isempty(E0.columns) && isequal(size(E0.labels), [0 1]) && iscell(E0.labels) && isequal(E0.skipped, (1:n + 3).') ...
    && isempty(E1.columns) && isequal(E1.skipped, [1; 2; 18; 19]) && isempty(E3.columns) && isempty(E0.points.depth_mm), ...
    'no positions, no column of 3 sites, or no channel on the probe: an E with no columns, every channel skipped');
Y0 = csdApply(E0, POT);
check(isa(Y0, 'single') && isequal(size(Y0), [nS 0]), 'csdApply with no column: [nSamples x 0] single');

fprintf('\n== 5. a known sink / source pair ==\n');
nP = 24;
kp = (0:nP - 1).';
probe = table((1:nP).', "e" + string(1:nP).', zeros(nP, 1), 25 * (nP - kp), zeros(nP, 1), ...
    'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
depthE = kp * 0.025;
zSrc = 0.15; zSnk = 0.40;
csdTrue = @(z) 5 * exp(-((z - zSrc) / 0.04) .^ 2 / 2) - 5 * exp(-((z - zSnk) / 0.04) .^ 2 / 2);   % uA/mm^3
Vpair = forwardPotentials(depthE, csdTrue, 3, 0.3);                                            % uV
check(max(abs(Vpair)) > 10, sprintf('the pair''s potentials: up to %.0f uV', max(abs(Vpair))));
for g = ["sites" "step"]
    for m = iMethods
        E = csdEstimator(probe, struct('Method', m, 'Grid', g, 'StepUm', 10, 'DiamMm', 3, 'SmoothMm', 0.05));
        Y = double(csdApply(E, Vpair.'));
        d = E.points.depth_mm;
        [mx, iMax] = max(Y); [mn, iMin] = min(Y);
        check(mx > 0 && mn < 0 && abs(d(iMax) - zSrc) <= 0.025 && abs(d(iMin) - zSnk) <= 0.025, ...
            sprintf('%s, %s: the source at %.3f mm (%.3g uA/mm^3), the sink at %.3f mm (%.3g)', m, g, d(iMax), mx, d(iMin), mn));
    end
end
% the magnitude, each method against the forward model it assumes, unsmoothed (SmoothMm 0, ThreePoint
% false): spline, step and delta a cylinder of DiamMm (3 mm), standard planar sheets. The recovered peaks
% over the true ones at the sites must lie within 0.8 .. 1.25, which a units slip (x1000) or a factor of 2
% cannot pass.
Vsheet = forwardPlanar(depthE, csdTrue, 0.3);
for m = iMethods
    V = Vpair; model = "a 3 mm cylinder";
    if m == "standard"; V = Vsheet; model = "planar sheets"; end
    E = csdEstimator(probe, struct('Method', m, 'DiamMm', 3, 'SmoothMm', 0, 'ThreePoint', false));
    Y = double(csdApply(E, V.')).';
    tr = csdTrue(E.points.depth_mm);
    ratio = [max(Y) / max(tr), min(Y) / min(tr)];
    check(all(ratio > 0.8 & ratio < 1.25), sprintf('%s: recovered / true peak %.3f (source), %.3f (sink), against %s', m, ratio, model));
end

fprintf('\n== 5b. bad channels ==\n');
% the Signals step replaces a bad channel's potentials by an inverse-distance mean of the 4 nearest sites:
% fed to a second derivative, that wrecks the CSD. Marked bad, the channel is no input (its column of W is
% 0) and its site's estimate comes from the good sites: the error at the good sites is the error with the
% channel dropped.
bc = 8;                                                   % 0.175 mm, on the source's flank
probeB = probe; probeB.bad = probe.channel == bc;
keepB = probe.channel ~= bc;
nb = [bc - 2, bc - 1, bc + 1, bc + 2];
wb = 1 ./ abs(depthE(nb) - depthE(bc));
Vint = Vpair; Vint(bc) = sum(Vpair(nb) .* wb) / sum(wb);
tr = csdTrue(depthE);
oS = struct('Method', "spline", 'DiamMm', 3, 'SmoothMm', 0);
Eg = csdEstimator(probe, oS);
Ed = csdEstimator(probe(keepB, :), oS);
Eb = csdEstimator(probeB, oS);
Yg = double(csdApply(Eg, Vpair.')).';
Yd = double(csdApply(Ed, Vpair(keepB).')).';
Yb = double(csdApply(Eb, Vint.')).';
Yi = double(csdApply(Eg, Vint.')).';                     % the interpolated channel used as if good
eG = max(abs(Yg - tr)); eD = max(abs(Yd - tr(keepB))); eB = max(abs(Yb - tr)); eBs = abs(Yb(bc) - tr(bc)); eI = max(abs(Yi - tr));
fprintf('  INFO: spline, max |est - true| (peak 5 uA/mm^3): all good %.3f; channel %d dropped %.3f; marked bad %.3f (its own site %.3f); interpolated and used %.3f\n', ...
    eG, bc, eD, eB, eBs, eI);
VnanB = Vint; VnanB(bc) = NaN;
check(isequal(Eb.columns.bad, bc) && all(Eb.columns.W(:, bc) == 0) && isequal(size(Eb.columns.W), [nP nP]) ...
    && isequal(Eb.columns.cols, Eg.columns.cols) && isequal(Eb.labels, Eg.labels) && isequal(Eb.points, Eg.points) ...
    && isequal(csdApply(Eb, Vint.'), csdApply(Eb, Vpair.')) && isequal(csdApply(Eb, VnanB.'), csdApply(Eb, Vpair.')), ...
    'spline, sites: a bad channel''s W column is 0 (its potentials, even NaN, change nothing); its site still a point, labeled as before');
check(max(abs(Yb(keepB) - Yd)) < 1e-3 * max(abs(Yd)) && eBs < 0.5 * max(abs(tr)) && eB < 0.2 * eI, ...
    sprintf('spline: with the channel bad the good sites'' estimate is the dropped one''s (error %.3f, %.3f dropped); its own site off by %.3f', ...
    max(abs(Yb(keepB) - tr(keepB))), eD, eBs));
Ebs = csdEstimator(probeB, struct('Method', "spline", 'Grid', "step", 'StepUm', 10));
Egs = csdEstimator(probe, struct('Method', "spline", 'Grid', "step", 'StepUm', 10));
check(isequaln(Ebs.points, Egs.points) && isequal(Ebs.labels, Egs.labels) && all(Ebs.columns.W(:, bc) == 0) ...
    && all(isfinite(Ebs.columns.W), 'all'), 'spline, every 10 um: the same points as without a bad channel; its W column 0');
probeBot = probe; probeBot.bad = probe.channel == nP;   % the bottom site: past the good sites' model
Ebot = csdEstimator(probeBot, oS);
check(numel(Ebot.labels) == nP && all(Ebot.columns.W(:, nP) == 0) && all(isfinite(Ebot.columns.W), 'all'), ...
    'spline, the bottom site bad: still a point, estimated from the good sites');
for m = ["delta" "step" "standard"]
    [id, msg] = errorOf(@() csdEstimator(probeB, struct('Method', m)));
    check(strcmp(id, 'csdEstimator:BadChannel') && contains(msg, "Column 1 (shank 0, x 0 um)") && contains(msg, "bad channel(s) 8") ...
        && contains(msg, '"spline"') && contains(msg, '"kcsd"') && ~contains(msg, "interpolat"), ...
        sprintf('%s with a bad site: csdEstimator:BadChannel names the column, the channel and the remedy', m));
end
[id, msg] = errorOf(@() csdEstimator(probe(keepB, :), struct('Method', "delta")));
check(strcmp(id, 'csdEstimator:NotUniform') && contains(msg, '"spline"') && contains(msg, '"kcsd"') && ~contains(msg, "interpolat"), ...
    'a gap for delta: csdEstimator:NotUniform recommends the spline iCSD or kCSD, never interpolating');
% channels averaged at one site: the site is bad only when all of its channels are
twoB = twoCol; twoB.bad = twoB.channel == 3;              % one channel of the second depth's pair
Em0 = csdEstimator(twoCol, struct('Method', "delta", 'Columns', "merged"));
Em1 = csdEstimator(twoB, struct('Method', "delta", 'Columns', "merged"));
check(isequal(Em1.columns.bad, 3) && all(Em1.columns.W(:, 3) == 0) && max(abs(Em1.columns.W(:, 4) - Em0.columns.W(:, 3) - Em0.columns.W(:, 4))) < 1e-12 ...
    && numel(Em1.labels) == 8, 'averaged site, one channel bad: the site is its good channel (delta still runs)');
twoB.bad = ismember(twoB.channel, [3 4]);
Em2 = csdEstimator(twoB, struct('Method', "spline", 'Columns', "merged"));
check(strcmp(errorOf(@() csdEstimator(twoB, struct('Method', "delta", 'Columns', "merged"))), 'csdEstimator:BadChannel') ...
    && isequal(Em2.columns.bad, [3; 4]) && all(Em2.columns.W(:, 3:4) == 0, 'all') && numel(Em2.labels) == 8 && Em2.points.channel(2) == 3, ...
    'averaged site, both channels bad: a bad site (delta refuses; the spline estimates it, its point''s channel the first)');
few = chan(1:4, :); few.bad = ismember(few.channel, [2 3]);
Ef3 = csdEstimator(few, struct('Method', "spline"));
check(isempty(Ef3.columns) && isequal(Ef3.skipped, (1:4).'), 'fewer than 3 good sites: no column, its channels skipped');

fprintf('\n== 6. kCSD-python ==\n');
kOk = true;
try
    kcsdEstimate((0:2).' * 0.1, zeros(3, 1), Lambda=0);
catch ME
    if strcmp(ME.identifier, 'kcsdEstimate:NoPython')
        kOk = false;
        fprintf('  (skipped: %s)\n', strtok(ME.message, newline));
    else
        rethrow(ME);
    end
end
if kOk
    % a sample: the pair's potentials at varying strength, and noise
    nT = 600;
    amp = sin((1:nT).' / 20);
    X = amp * Vpair.' + randn(nT, nP) * 0.5;
    POTk = X(1:50, :);
    Ef = csdEstimator(probe, struct('Method', "kcsd", 'KSelect', "fixed", 'KR', 0.1, 'KLambda', 1e-6, 'KH', 1.5));
    cf = Ef.columns;
    Yf = csdApply(Ef, POTk);
    p = cf.kcsd.params;
    [Cd, Gd] = kcsdEstimate(cf.kcsd.pos_mm, POTk.' * 1e-6, RInit=cf.kcsd.R, Lambda=cf.kcsd.lambd, Gdx=p.gdx, ...
        XMin=p.xmin, XMax=p.xmax, Sigma=p.sigma, H=p.h, NSources=p.n_src_init, SrcType=p.src_type);
    Yd = interp1(Gd.x, Cd, Ef.points.depth_mm).';
    check(cf.kcsd.select == "fixed" && cf.kcsd.R == 0.1 && cf.kcsd.lambd == 1e-6 && isempty(cf.kcsd.cv) && isempty(cf.icsd) ...
        && numel(Gd.x) == nP && relErr(Yf, Yd) < 1e-5, ...
        sprintf('fixed R and lambda: csdApply equals kcsdEstimate on the same potentials (rel. %.2g), the grid the sites', relErr(Yf, Yd)));
    Ec = csdEstimator(probe, struct('Method', "kcsd", 'KH', 1.5), Sample=X);
    cc = Ec.columns;
    check(cc.kcsd.select == "cv" && isequal(size(cc.kcsd.cv.errors), [5 26]) && max(abs(cc.kcsd.cv.Rs - 0.025 * [1 2 3 4 6].')) < 1e-12 ...
        && ismember(cc.kcsd.R, cc.kcsd.cv.Rs) && ismember(cc.kcsd.lambd, cc.kcsd.cv.lambdas), ...
        sprintf('cross-validated on the sample: Rs 1, 2, 3, 4, 6 spacings x 26 lambdas; R %.3g mm, lambda %.3g chosen', cc.kcsd.R, cc.kcsd.lambd));
    Y = double(csdApply(Ec, Vpair.'));
    [mx, iMax] = max(Y); [mn, iMin] = min(Y);
    d = Ec.points.depth_mm;
    check(mx > 0 && mn < 0 && abs(d(iMax) - zSrc) <= 0.025 && abs(d(iMin) - zSnk) <= 0.025, ...
        sprintf('kcsd: the source at %.3f mm, the sink at %.3f mm', d(iMax), d(iMin)));
    ratio = [mx / max(csdTrue(d)), mn / min(csdTrue(d))];    % kCSD's model with KH 1.5: a disc of radius 1.5 mm, the 3 mm cylinder
    check(all(ratio > 0.8 & ratio < 1.25), sprintf('kcsd: recovered / true peak %.3f (source), %.3f (sink)', ratio));
    % bad channels: the good sites as with the channel dropped (fixed R, lambda), the sample read on good channels only
    oK = struct('Method', "kcsd", 'KSelect', "fixed", 'KR', 0.075, 'KLambda', 1e-6, 'KH', 1.5);
    Ekg = csdEstimator(probe, oK); Ekd = csdEstimator(probe(keepB, :), oK); Ekb = csdEstimator(probeB, oK);
    Ykg = double(csdApply(Ekg, Vpair.')).'; Ykd = double(csdApply(Ekd, Vpair(keepB).')).'; Ykb = double(csdApply(Ekb, Vint.')).';
    Yki = double(csdApply(Ekg, Vint.')).';
    fprintf('  INFO: kcsd, max |est - true| (peak 5 uA/mm^3): all good %.3f; channel %d dropped %.3f; marked bad %.3f (its own site %.3f); interpolated and used %.3f\n', ...
        max(abs(Ykg - tr)), bc, max(abs(Ykd - tr(keepB))), max(abs(Ykb - tr)), abs(Ykb(bc) - tr(bc)), max(abs(Yki - tr)));
    check(isequal(Ekb.columns.bad, bc) && all(Ekb.columns.W(:, bc) == 0) && isequal(Ekb.points, Ekg.points) ...
        && max(abs(Ykb(keepB) - Ykd)) < 1e-6 * max(abs(Ykd)) && size(Ekb.columns.kcsd.pos_mm, 1) == nP - 1, ...
        'kcsd, a bad channel: no input (W column 0, not among the positions); the good sites'' estimate is the dropped one''s');
    Xb = X; Xb(:, bc) = NaN;
    Ekc = csdEstimator(probeB, struct('Method', "kcsd", 'KH', 1.5), Sample=Xb);
    Ekcd = csdEstimator(probe(keepB, :), struct('Method', "kcsd", 'KH', 1.5), Sample=X(:, keepB));
    check(all(Ekc.columns.W(:, bc) == 0) && Ekc.columns.kcsd.R == Ekcd.columns.kcsd.R && Ekc.columns.kcsd.lambd == Ekcd.columns.kcsd.lambd ...
        && isequal(Ekc.columns.kcsd.cv.errors, Ekcd.columns.kcsd.cv.errors), ...
        'kcsd cv with a bad channel (NaN in its sample): chosen on the good channels only, as with it dropped');
    Ekbs = csdEstimator(probeB, struct('Method', "kcsd", 'KSelect', "fixed", 'Grid', "step", 'StepUm', 10));
    check(isequal(Ekbs.points.depth_mm, (0:57).' * 0.01) && all(Ekbs.columns.W(:, bc) == 0), 'kcsd every 10 um with a bad channel: the same points');
    El = csdEstimator(probe, struct('Method', "kcsd", 'KSelect', "lcurve", 'KRs', [0.05 0.1], 'KLambdas', logspace(-8, -2, 7)), Sample=X);
    cl = El.columns;
    check(cl.kcsd.select == "lcurve" && isequal(cl.kcsd.cv.Rs, [0.05; 0.1]) && isequal(size(cl.kcsd.cv.errors), [2 7]) ...
        && contains(cl.kcsd.cv.criterion, "L-curve") && ismember(cl.kcsd.R, [0.05 0.1]), 'L-curve over KRs and KLambdas');
    Es = csdEstimator(probe, struct('Method', "kcsd", 'KSelect', "fixed", 'Grid', "step", 'StepUm', 10, 'KExtMm', 0.05));
    Ys = csdApply(Es, POTk);
    ps = Es.columns.kcsd.params;
    Cs = kcsdEstimate(Es.columns.kcsd.pos_mm, POTk.' * 1e-6, RInit=0.23, Lambda=0, Gdx=ps.gdx, XMin=ps.xmin, XMax=ps.xmax);
    Gs = Es.columns.kcsd.grid;
    Yd = interp1(Gs.x, Cs, Es.points.depth_mm).';
    check(abs(Es.points.depth_mm(1) + 0.05) < 1e-12 && abs(Es.points.depth_mm(end) - 0.62) < 1e-12 && abs(ps.xmin + 0.05) < 1e-12 ...
        && relErr(Ys, Yd) < 1e-5, 'kcsd every 10 um, KExtMm 0.05: the grid (and the sources) 50 um past the end sites; equals kcsdEstimate');
    twoK = [probe; probe];
    twoK.channel(nP + 1:end) = nP + (1:nP); twoK.label(nP + 1:end) = "f" + string(1:nP); twoK.shank(nP + 1:end) = 1;
    tic;
    E2k = csdEstimator(twoK, struct('Method', "kcsd"), Sample=[X, X]);
    t2 = toc;
    check(numel(E2k.columns) == 2 && E2k.columns(1).kcsd.R == E2k.columns(2).kcsd.R ...
        && max(abs(E2k.columns(1).W - E2k.columns(2).W), [], 'all') < 1e-9 * max(abs(E2k.columns(1).W), [], 'all'), ...
        sprintf('two shanks in one Python run (%.1f s): the same data, the same choice and estimator', t2));
    check(strcmp(errorOf(@() csdEstimator(probe, struct('Method', "kcsd"))), 'csdEstimator:NoSample') ...
        && strcmp(errorOf(@() csdEstimator(probe, struct('Method', "kcsd"), Sample=X(:, 1:5))), 'csdEstimator:Sample'), ...
        'cv without a Sample: csdEstimator:NoSample; a Sample of other columns: csdEstimator:Sample');
    % 2-D: a staggered shank, sites 20 um apart in x and 25 um in depth
    st = probe(1:16, :); st.x = 20 * mod((0:15).', 2); st.y = 25 * (16 - (0:15).');
    Xs = randn(300, 16) * 20;
    E2d = csdEstimator(st, struct('Method', "kcsd", 'Layout', "2d", 'KSelect', "fixed", 'KR', 0.06));
    c2 = E2d.columns;
    Y2d = csdApply(E2d, Xs(1:20, :));
    [C2, G2] = kcsdEstimate(c2.kcsd.pos_mm, Xs(1:20, :).' * 1e-6, RInit=0.06, Lambda=0, Gdx=c2.kcsd.params.gdx, ...
        Gdy=c2.kcsd.params.gdy, XMin=c2.kcsd.params.xmin, XMax=c2.kcsd.params.xmax, YMin=c2.kcsd.params.ymin, YMax=c2.kcsd.params.ymax);
    Yd2 = zeros(20, 16);
    for t = 1:20
        F = griddedInterpolant({G2.x, G2.y}, C2(:, :, t));
        Yd2(t, :) = F(c2.kcsd.pos_mm(:, 1), c2.kcsd.pos_mm(:, 2)).';
    end
    check(c2.dim == 2 && isequal(size(c2.pos_mm), [16 2]) && isequal(c2.gridSize, [16 1]) && isequal(E2d.labels, cellstr(st.label)) ...
        && isequal(E2d.points.x_um, st.x) && relErr(Y2d, Yd2) < 1e-5, ...
        sprintf('2-D, sites: the estimate at the 16 sites (top down), equal to kcsdEstimate there (rel. %.2g)', relErr(Y2d, Yd2)));
    stB = st; stB.bad = stB.channel == 5;
    E2b = csdEstimator(stB, struct('Method', "kcsd", 'Layout', "2d", 'KSelect', "fixed", 'KR', 0.06));
    E2bs = csdEstimator(stB, struct('Method', "kcsd", 'Layout', "2d", 'KSelect', "fixed", 'KR', 0.06, 'Grid', "step", 'StepUm', 10));
    check(isequal(E2b.points, E2d.points) && isequal(E2b.columns.bad, 5) && all(E2b.columns.W(:, 5) == 0) ...
        && size(E2b.columns.kcsd.pos_mm, 1) == 15 && all(isfinite(E2b.columns.W), 'all') ...
        && isequal(E2bs.columns.gridSize, [3 38]) && all(E2bs.columns.W(:, 5) == 0), ...
        '2-D with a bad site: 15 inputs, every site (and every step point) still estimated, its W column 0');
    E2s = csdEstimator(st, struct('Method', "kcsd", 'Layout', "2d", 'KSelect', "fixed", 'KR', 0.06, 'Grid', "step", 'StepUm', 10));
    c2s = E2s.columns;
    xs = (0:10:20).'; zs = (0:10:370).' / 1000;
    [TX, TZ] = ndgrid(xs, zs);
    Y2s = csdApply(E2s, Xs(1:20, :));
    C2s = kcsdEstimate(c2s.kcsd.pos_mm, Xs(1:20, :).' * 1e-6, RInit=0.06, Lambda=0, Gdx=c2s.kcsd.params.gdx, ...
        Gdy=c2s.kcsd.params.gdy, XMin=c2s.kcsd.params.xmin, XMax=c2s.kcsd.params.xmax, YMin=c2s.kcsd.params.ymin, YMax=c2s.kcsd.params.ymax);
    Yd2s = zeros(20, numel(TX));
    for t = 1:20
        F = griddedInterpolant({c2s.kcsd.grid.x, c2s.kcsd.grid.y}, C2s(:, :, t));
        Yd2s(t, :) = F(TX(:) / 1000, TZ(:)).';
    end
    check(isequal(c2s.gridSize, [3 38]) && max(abs(E2s.points.x_um - TX(:))) < 1e-9 && max(abs(E2s.points.depth_mm - TZ(:))) < 1e-12 ...
        && isequal(E2s.labels(1:4), {'sh0 x0 z0'; 'sh0 x10 z0'; 'sh0 x20 z0'; 'sh0 x0 z10'}) && relErr(Y2s, Yd2s) < 1e-5, ...
        '2-D, every 10 um: gridSize [nx nz], x first then depth, equal to kcsdEstimate');
    one = probe(1:12, :);
    E1x = csdEstimator(one, struct('Method', "kcsd", 'Layout', "2d", 'KSelect', "fixed"));
    check(E1x.columns.dim == 1 && size(E1x.columns.kcsd.pos_mm, 2) == 1, 'Layout "2d", a shank whose sites share one x: estimated in 1-D');
    % timing: 32 channels, cross-validation on 2000 samples
    n32 = 32; k32 = (0:n32 - 1).';
    p32 = table((1:n32).', "t" + string(1:n32).', zeros(n32, 1), 25 * (n32 - k32), zeros(n32, 1), ...
        'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
    V32 = forwardPotentials(k32 * 0.025, csdTrue, 3, 0.3);
    X32 = sin((1:2000).' / 30) * V32.' + randn(2000, n32);
    tic;
    E32 = csdEstimator(p32, struct('Method', "kcsd"), Sample=X32);
    t32 = toc;
    fprintf('  INFO: 32 channels, cross-validated (5 Rs x 26 lambdas) on 2000 samples: %.1f s (%.1f s in kCSD, the rest Python''s start)\n', ...
        t32, E32.columns.kcsd.seconds);
    check(numel(E32.labels) == n32, 'the 32-channel column estimated');
end

fprintf('\n######## %d passed, %d failed ########\n', nPass, nFail);
if nFail > 0
    error('test_CSDEstimator:Failures', '%d check(s) failed.', nFail);
end
end


function V = forwardPlanar(zE, csdFun, sigma)
%forwardPlanar  uV at the depths ZE (mm) of planar sheets of infinite extent whose CSD at depth z is CSDFUN(z) (uA/mm^3).
%   V(z) = -1 / (2 sigma) * integral C(z') |z - z'| dz', in SI: the model of the standard CSD.
V = zeros(numel(zE), 1);
for i = 1:numel(zE)
    f = @(zp) csdFun(zp) * 1e3 .* abs(zE(i) - zp) * 1e-3 * 1e-3;
    V(i) = -integral(f, -2, 3, 'AbsTol', 1e-15, 'RelTol', 1e-10) / (2 * sigma) * 1e6;
end
end


function V = forwardPotentials(zE, csdFun, diamMm, sigma)
%forwardPotentials  uV at the depths ZE (mm) of a cylinder (diameter DIAMMM) whose CSD at depth z is CSDFUN(z) (uA/mm^3).
%   V(z) = 1 / (2 sigma) * integral C(z') (sqrt((z - z')^2 + r^2) - |z - z'|) dz', in SI (Pettersen et al. 2006).
r = diamMm / 2 * 1e-3;
V = zeros(numel(zE), 1);
for i = 1:numel(zE)
    f = @(zp) csdFun(zp) * 1e3 .* (sqrt(((zE(i) - zp) * 1e-3) .^ 2 + r ^ 2) - abs(zE(i) - zp) * 1e-3) * 1e-3;
    V(i) = integral(f, -2, 3, 'AbsTol', 1e-12, 'RelTol', 1e-9) / (2 * sigma) * 1e6;
end
end
