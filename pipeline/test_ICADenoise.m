function test_ICADenoise()
%test_ICADenoise  ICA denoising core: icaFit, icaProjection, icaSuggest, icaSpikeLike, usePicard.
%   Checks, for each method available ("rica" always; "picard" when
%   usePicard finds it):
%     1. recovery: 8 Laplacian sources (fixed RandStream) through a known,
%        well-conditioned mixing matrix, with channel offsets: the Amari
%        index of U * M is below 0.02 (the numpy prototype: at most 0.005
%        over 20 draws for either method); a second fit of the same input
%        is the same model bit for bit; the order (variance explained),
%        the sign rule, U * A = I and the fields
%     1b. progress: picardoProgress gives picard's own result (W to 1e-10:
%        its loss is summed over the whole of Y, not row by row, so a step
%        taken on a difference at rounding level could change the last
%        digits; whether it is bit for bit is printed), and the same with
%        its per-iteration call as without, bit for bit; icaFit's
%        ProgressFcn hears the fit (fractions 0 to 1, never back) without
%        changing the model, and one that throws stops the fit
%     1c. device: Device "cpu" is the default and is recorded; with a GPU
%        MATLAB can use (canUseGPU), Device "gpu" fits on it (U within
%        1e-6 of the CPU's, printed: rounding, unless the stopping test
%        fell an iteration apart; the same model bit for bit a second time, the
%        progress saying "on the GPU"); without one it warns icaFit:NoGPU
%        and gives the CPU's model; rica ignores Device "gpu" (the CPU, no
%        warning)
%     1d. a fit that did not converge (MaxIterations 2): icaFit:NotConverged
%        by default, its message naming KeepUnconverged; with
%        KeepUnconverged the warning of that id and the model as the fit
%        left it (converged false, convergence.message, U * A = I,
%        ordered, measured); a fit that converges is the same model under
%        KeepUnconverged, bit for bit, without a warning
%     2. projection: removing component k takes the matched source's
%        mixing column out (|P m_j| / |m_j|) and leaves the others
%        (|P m_i - m_i| / |m_i|), to 0.1 (the prototype: at most 0.042);
%        P * P = P to 1e-10; removing none is eye exactly; on data, the
%        source's share leaves every channel; a rank-deficient sample (a
%        channel the sum of two others; an average-referenced mixture)
%        gives nComponents = rank < nChannels, and the null direction's
%        data pass through any projection unchanged; NumComponents below
%        the rank
%     3. chunk independence: the projection applied element-wise (as
%        EphysDataset.applyICA does) to rows cut in arbitrary chunks, a
%        1-row chunk among them, equals the whole exactly (isequal); X * P'
%        equals it to rounding (BLAS: not bit for bit, printed)
%     4. measures on a mixture of (a) a common-mode source, equal on every
%        channel, (b) a 60 Hz sinusoid, (c) a source on one channel, (d) a
%        source weak everywhere and strong in the Exclude rows, and 4
%        others: breadth near 1 for (a) and near 1/n for (c); lineRatio
%        large for (b); artifactRatio > 1 for (d) (NaN without Exclude);
%        varShare sums to at most 1; channelShare matches A
%     5. icaSuggest with the pipeline's default thresholds (Breadth 0.8,
%        CarCorr 0.8, LineRatio 10, others NaN): (a) and (b) suggested, (c)
%        not; why names the rule; every rule off suggests none; unknown
%        rules refused
%     6. input checks (each error's identifier), NoPicard when Picard is
%        missing, double output, single input
%     7. an informational timing (32 channels, 2^17 samples; on the GPU
%        too when there is one)
%     8. spikeBand and icaSpikeLike on a spike train (one channel, power near
%        800 Hz) among slow Laplacian sources: its component alone has most of
%        its power in the spike band and is the one icaSpikeLike returns, with
%        its why; the thresholds as options; a model without the field (or
%        NaN) flags nothing and icaSuggest, icaProjection treat it as before;
%        spikeBand NaN when Nyquist is below 300 Hz, measured with LineHz 0
%        and in segments
%     9. Groups (two shanks of 6 and 4 channels, each with its own
%        sources): one group of every channel is the model without Groups,
%        bit for bit; U and A are block-diagonal (exact zeros off the
%        group), U * A = I, and each group's rows of U, breadth and carCorr
%        are those of a fit of its columns alone; the group fields; ranks
%        and NumComponents per group (capped at the rank, no error); NaN
%        labels last; a group of one channel has one component, breadth
%        and carCorr NaN, never suggested; a flat group has no component
%        (all flat: icaFit:Rank); a fit that does not converge names its
%        group; the progress goes 0 to 1 over the groups, naming them;
%        Groups checked (icaFit:Groups)
%    10. the distance taper (icaProjection TaperUm, Positions): T is
%        exp(-d^2 / 2 sigma^2) from each component's peak channel, AR =
%        A(:, R) .* T, UR untouched; a channel without a position, or a
%        component whose peak has none, keeps 1; TaperUm 0 is the projection
%        without it, bit for bit; the taper keeps a local component's
%        removal local on data; icaProjection:Taper for a bad TaperUm or
%        Positions
%   Without Picard its checks are skipped and the suite ends Incomplete
%   (after the rica checks ran), as test_NeuroGLMExport does without
%   neuroGLM. Needs the Statistics and Machine Learning and the Signal
%   Processing Toolboxes; no files are written.
%
%   Usage:  test_ICADenoise
%
%   See also icaFit, icaProjection, icaSuggest, icaSpikeLike, usePicard.

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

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

havePicard = usePicard();
meths = "rica";
if havePicard
    meths = ["picard" "rica"];
end
    function skipNote()
        if ~havePicard
            fprintf('  (Picard checks skipped: picard is not found, usePicard)\n');
        end
    end

fprintf('\n== 1. recovery ==\n');
skipNote();
check(islogical(havePicard) && isscalar(havePicard) && usePicard() == havePicard, ...
    'usePicard returns a logical scalar, the same when called again');
% The bundled copy: with picard off the path and PICARD_DIR empty, usePicard finds toolboxes/picard_matlab.
bundled = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'toolboxes', 'picard_matlab');
if isfile(fullfile(bundled, 'picard.m'))
    path0 = path; env0 = getenv('PICARD_DIR');
    try
        setenv('PICARD_DIR', '');
        while any(exist('picard', 'file') == [2 6])
            rmpath(fileparts(which('picard')));
        end
        foundB = usePicard();
        inB = foundB && strcmp(fileparts(which('picard')), bundled);
    catch ME
        inB = false;
        fprintf(2, '    %s\n', ME.message);
    end
    path(path0); setenv('PICARD_DIR', env0);
    check(inB, 'usePicard finds the copy bundled in toolboxes/picard_matlab when picard is not on the path');
    check(strcmp(path, path0) && strcmp(getenv('PICARD_DIR'), env0), 'the check above left the path and PICARD_DIR as they were');
else
    fprintf('  (bundled Picard check skipped: toolboxes/picard_matlab is not here)\n');
end
rs = RandStream('mt19937ar', 'Seed', 1);
Fs = 1000; nS = 60000; p = 8;
S0 = laplacian(rs, nS, p);
M = eye(p) + 0.4 * randn(rs, p, p);              % X = S0 * M': column j is source j's weights
offs = 50 * randn(rs, 1, p);
X = S0 * M.' + offs;
fprintf('    cond(M) = %.1f\n', cond(M));
mods = struct();
for meth = meths
    m1 = icaFit(X, Fs=Fs, Method=meth);
    m2 = icaFit(X, Fs=Fs, Method=meth);
    mods.(meth) = m1;
    a = amari(m1.U * M);
    check(a < 0.02, sprintf('%s: Amari index of U * M %.4f < 0.02', meth, a));
    check(isequal(m1.U, m2.U) && isequal(m1.A, m2.A) && isequaln(m1.measures, m2.measures) ...
        && isequal(m1.mean, m2.mean), sprintf('%s: a second fit of the same input gives the same model, bit for bit', meth));
    [~, im] = max(abs(m1.A), [], 1);
    check(all(diff(m1.measures.varShare) <= 0) && all(m1.A(sub2ind([p p], im, 1:p)) > 0) ...
        && max(abs(m1.U * m1.A - eye(p)), [], 'all') < 1e-10, ...
        sprintf('%s: ordered by variance explained, largest mixing weight positive, U * A = I', meth));
    check(m1.schema == 1 && m1.method == meth && m1.nComponents == p && m1.rank == p ...
        && m1.nChannels == p && m1.nSamples == nS && isequal(size(m1.U), [p p]) && isequal(size(m1.A), [p p]) ...
        && m1.converged && max(abs(m1.mean - mean(X, 1))) < 1e-9 * max(abs(offs)) && m1.Fs == Fs ...
        && isequal(size(m1.channelShare), [p p]) && isnan(m1.options.NumComponents) ...
        && all(structfun(@(v) isequal(size(v), [p 1]), m1.measures)), ...
        sprintf('%s: the model''s fields (sizes, rank, mean, options, measures as [nComp x 1])', meth));
    if meth == "picard"
        check(m1.convergence.value < m1.options.Tolerance && m1.options.Tolerance == 1e-7 ...
            && m1.options.MaxIterations == 500 && isnan(m1.iterations), ...
            sprintf('picard: the projected gradient of the returned solution (%.2g) is below Tolerance 1e-7', m1.convergence.value));
    else
        check(m1.options.Tolerance == 1e-6 && m1.options.MaxIterations == 1000 && m1.options.Solver.Lambda == 10, ...
            sprintf('rica: the defaults as run (GradientTolerance 1e-6, IterationLimit 1000, Lambda 10; %s iterations)', ...
            num2str(m1.iterations)));
    end
end

fprintf('\n== 1b. progress ==\n');
skipNote();
gs = [];
    function hearIter(n, g)
        gs(end + 1) = g;
        if n ~= numel(gs); gs(end + 1) = NaN; end   % an iteration missed or repeated fails the check
    end
fr = [];
msgs = strings(0);
    function hearFit(f, msg)
        fr(end + 1) = f;
        msgs(end + 1) = msg;
    end
    function stopAt(~, ~)
        error('test:Stop', 'stopped by the test');   % as prepareICAInDialog does on Cancel
    end
if havePicard
    Xc = X - mean(X, 1);
    [E, D] = eig(cov(Xc, 1));
    Zt = E * diag(1 ./ sqrt(diag(D))) * E.' * Xc.';   % whitened, [p x nS]
    [Y1, W1] = picard(Zt, 'mode', 'ortho', 'whiten', false, 'w_init', eye(p), 'maxiter', 500, 'tol', 1e-7);
    [Y2, W2] = picardoProgress(Zt, 7, 500, 1e-7, 0.01, 10, []);
    [Y3, W3] = picardoProgress(Zt, 7, 500, 1e-7, 0.01, 10, @hearIter);
    dW = max(abs(W1 - W2), [], 'all');
    fprintf('    picardoProgress against picard: W bit for bit %d (max |difference| %.3g)\n', isequal(W1, W2), dW);
    check(dW < 1e-10 && max(abs(Y1 - Y2), [], 'all') < 1e-8 * max(abs(Y1), [], 'all') ...
        && isequal(Y2, Y3) && isequal(W2, W3) ...
        && numel(gs) >= 2 && gs(end) < 1e-7 && all(gs(1:end-1) >= 1e-7), ...
        sprintf(['picardoProgress is picard(''mode'', ''ortho'', ''whiten'', false, ''w_init'', eye) to rounding, ' ...
        'and bit for bit with its call or without; the call hears each of the %d iterations'' gradient, the last below tol'], ...
        numel(gs)));
end
for meth = meths
    fr = [];
    msgs = strings(0);
    mP = icaFit(X, Fs=Fs, Method=meth, ProgressFcn=@hearFit);
    check(isequal(mP.U, mods.(meth).U) && isequal(mP.A, mods.(meth).A) && numel(fr) >= 2 ...
        && all(fr >= 0 & fr <= 1) && all(diff(fr) >= 0) && fr(end) == 1 && msgs(end) == "ICA: measuring the components" ...
        && all(startsWith(msgs(1:end-1), "ICA: fitting (" + meth + ")")), ...
        sprintf('%s: ProgressFcn hears the fit (%d reports, FRACTION 0 to 1, never back, 1 at the measures); the model is the same', ...
        meth, numel(fr)));
    check(strcmp(errorId(@() icaFit(X, Fs=Fs, Method=meth, ProgressFcn=@stopAt)), 'test:Stop'), ...
        sprintf('%s: a ProgressFcn that throws stops the fit with its error', meth));
end

fprintf('\n== 1c. device ==\n');
skipNote();
haveGPU = canUseGPU();
fprintf('    canUseGPU: %d\n', haveGPU);
check(all(arrayfun(@(m) mods.(m).options.Device == "cpu", meths)), ...
    'Device "cpu" is the default, recorded in options.Device');
if havePicard
    mC = mods.picard;
    fr = [];
    msgs = strings(0);
    lastwarn('');
    wState = warning('off', 'icaFit:NoGPU');
    mG = icaFit(X, Fs=Fs, Method="picard", Device="gpu", ProgressFcn=@hearFit);
    warning(wState);
    [~, wid] = lastwarn;
    if haveGPU
        mG2 = icaFit(X, Fs=Fs, Method="picard", Device="gpu");
        dU = max(abs(mG.U - mC.U), [], 'all') / max(abs(mC.U), [], 'all');
        fprintf('    GPU against CPU: max |U difference| %.3g of the largest weight, bit for bit %d\n', dU, isequal(mG.U, mC.U));
        check(mG.options.Device == "gpu" && isempty(wid) && dU < 1e-6 && isa(mG.U, 'double') && ~isa(mG.U, 'gpuArray') ...
            && mG.convergence.value < 1e-7 && max(abs(mG.measures.kurtosis - mC.measures.kurtosis)) < 1e-6 ...
            && isequal(mG.U, mG2.U) && isequal(mG.A, mG2.A) ...
            && all(startsWith(msgs(1:end-1), "ICA: fitting (picard on the GPU)")), ...
            ['picard, Device "gpu": fitted on the GPU (options.Device "gpu"), the CPU''s model to rounding, on the host; ' ...
             'a second GPU fit is the same model bit for bit; the progress says "on the GPU"']);
    else
        check(mG.options.Device == "cpu" && strcmp(wid, 'icaFit:NoGPU') && isequal(mG.U, mC.U) && isequal(mG.A, mC.A) ...
            && all(startsWith(msgs(1:end-1), "ICA: fitting (picard)")), ...
            'picard, Device "gpu" without a GPU MATLAB can use: warning icaFit:NoGPU, fitted on the CPU (the CPU''s model)');
    end
end
lastwarn('');
mR = icaFit(X, Fs=Fs, Method="rica", Device="gpu");
[~, wid] = lastwarn;
check(mR.options.Device == "cpu" && isempty(wid) && isequal(mR.U, mods.rica.U), ...
    'rica, Device "gpu": fitted on the CPU (rica takes no gpuArray), no warning, the CPU''s model');

fprintf('\n== 1d. a fit that did not converge (KeepUnconverged) ==\n');
skipNote();
for meth = meths
    msgE = "";
    idE = '';
    try
        icaFit(X, Fs=Fs, Method=meth, MaxIterations=2);
    catch ME
        idE = ME.identifier;
        msgE = string(ME.message);
    end
    check(strcmp(idE, 'icaFit:NotConverged') && contains(msgE, "did not converge") && contains(msgE, "KeepUnconverged") ...
        && contains(msgE, "Keep a fit that did not converge"), ...
        sprintf('%s: MaxIterations 2, KeepUnconverged off (default): icaFit:NotConverged, naming KeepUnconverged', meth));
    lastwarn('');
    wState = warning('off', 'icaFit:NotConverged');
    mK = icaFit(X, Fs=Fs, Method=meth, MaxIterations=2, KeepUnconverged=true);
    warning(wState);
    [msgW, wid] = lastwarn;
    check(strcmp(wid, 'icaFit:NotConverged') && contains(string(msgW), "kept") && ~mK.converged ...
        && contains(mK.convergence.message, "did not converge") && ~contains(mK.convergence.message, "KeepUnconverged") ...
        && mK.options.MaxIterations == 2, ...
        sprintf('%s: KeepUnconverged true: the warning icaFit:NotConverged, the model with converged false and why', meth));
    check(mK.nComponents == p && isequal(size(mK.U), [p p]) && all(isfinite(mK.U), 'all') ...
        && max(abs(mK.U * mK.A - eye(p)), [], 'all') < 1e-10 && all(diff(mK.measures.varShare) <= 0) ...
        && all(structfun(@(v) isequal(size(v), [p 1]), mK.measures)) && ~isequal(mK.U, mods.(meth).U), ...
        sprintf('%s: the model kept is whole (U * A = I, ordered, measured) and not the converged one', meth));
    if meth == "picard"
        check(mK.convergence.value >= mK.convergence.threshold, ...
            sprintf('picard: the gradient kept (%.2g) is not below Tolerance (%.2g)', mK.convergence.value, ...
            mK.convergence.threshold));
    end
    lastwarn('');
    mC = icaFit(X, Fs=Fs, Method=meth, KeepUnconverged=true);
    [~, wid] = lastwarn;
    check(mC.converged && mC.convergence.message == "" && isempty(wid) && isequal(mC.U, mods.(meth).U) ...
        && isequal(mC.A, mods.(meth).A) && mods.(meth).convergence.message == "", ...
        sprintf('%s: a fit that converges is the same under KeepUnconverged, bit for bit, no warning, message ""', meth));
end

fprintf('\n== 2. projection ==\n');
skipNote();
for meth = meths
    mdl = mods.(meth);
    Sx = (X - mdl.mean) * mdl.U.';
    [~, match] = max(abs(corr(Sx, S0)), [], 2);   % component -> source
    worst = 0;
    idem = 0;
    for c = 1:p
        P = icaProjection(mdl, c);
        j = match(c);
        others = setdiff(1:p, j);
        e1 = norm(P * M(:, j)) / norm(M(:, j));
        e2 = max(vecnorm(P * M(:, others) - M(:, others)) ./ vecnorm(M(:, others)));
        worst = max([worst e1 e2]);
        idem = max(idem, max(abs(P * P - P), [], 'all'));
    end
    check(isequal(sort(match.'), 1:p) && worst < 0.1, sprintf(['%s: removing component k takes its source''s ' ...
        'mixing column out and leaves the others (worst relative error %.3f < 0.1)'], meth, worst));
    check(idem < 1e-10, sprintf('%s: P * P = P to 1e-10 for every single component (%.2g)', meth, idem));
    [P0, U0, A0] = icaProjection(mdl, []);
    check(isequal(P0, eye(p)) && isequal(size(U0), [0 p]) && isequal(size(A0), [p 0]), ...
        sprintf('%s: removing none gives eye exactly (UR [0 x n], AR [n x 0])', meth));
    [P2, U2, A2] = icaProjection(mdl, [3 1]);
    check(isequal(U2, mdl.U([3 1], :)) && isequal(A2, mdl.A(:, [3 1])) && isequal(P2, eye(p) - A2 * U2) ...
        && max(abs(P2 * P2 - P2), [], 'all') < 1e-10, sprintf('%s: UR = U(R,:), AR = A(:,R), P = I - AR * UR (two components)', meth));
    P = icaProjection(mdl, 1);
    j = match(1);
    others = setdiff(1:p, j);
    Xs = S0 * M.';                                % the mixture without offsets
    shareJ = S0(:, j) * M(:, j).';
    err = max(abs(Xs * P.' - S0(:, others) * M(:, others).'), [], 'all') / max(abs(shareJ), [], 'all');
    check(err < 0.1, sprintf(['%s: on the data, source %d''s share leaves every channel and the other ' ...
        'sources stay (largest error %.3f of its peak)'], meth, j, err));
    scale = max(abs(X), [], 'all');
    check(max(abs(X * P.' - (X - (X * mdl.U(1, :).') * mdl.A(:, 1).')), [], 'all') < 1e-12 * scale, ...
        sprintf('%s: X * P'' = X - (X * UR'') * AR''', meth));

    % Rank-deficient: channel 8 = channel 1 + channel 2.
    Xr = X;
    Xr(:, p) = Xr(:, 1) + Xr(:, 2);
    mr = icaFit(Xr, Fs=Fs, Method=meth);
    v = zeros(p, 1);
    v([1 2 p]) = [1 1 -1];
    v = v / norm(v);                              % the null direction
    Pr = icaProjection(mr, 1);
    ct = randn(rs, nS, 1);
    d = (Xr + ct * v.') * Pr.' - Xr * Pr.' - ct * v.';
    check(mr.rank == p - 1 && mr.nComponents == p - 1 && isequal(size(mr.U), [p - 1 p]) ...
        && isequal(size(mr.A), [p p - 1]) && isequal(size(mr.channelShare), [p p - 1]), ...
        sprintf('%s: a channel that is the sum of two others: rank and nComponents %d < %d channels, no error', meth, p - 1, p));
    check(max(abs(mr.U * v)) < 1e-10 * norm(mr.U) && max(abs(Pr * v - v)) < 1e-10 ...
        && max(abs(d), [], 'all') < 1e-9 * scale && isequal(icaProjection(mr, []), eye(p)), ...
        sprintf('%s: U maps the null direction to 0, so its data pass through a removal unchanged', meth));
    % Average-referenced mixture.
    Xa = X - mean(X, 2);
    ma = icaFit(Xa, Fs=Fs, Method=meth);
    one = ones(p, 1) / sqrt(p);
    Pa = icaProjection(ma, [1 2]);
    check(ma.rank == p - 1 && ma.nComponents == p - 1 && max(abs(Pa * one - one)) < 1e-10 ...
        && max(abs(Pa * Pa - Pa), [], 'all') < 1e-10 && all(isnan(ma.measures.carCorr)), ...
        sprintf(['%s: an average-referenced mixture: rank %d, the common mode passes through, ' ...
        'carCorr NaN (no common average)'], meth, p - 1));
    m4 = icaFit(X, Fs=Fs, Method=meth, NumComponents=4);
    P4 = icaProjection(m4, 2);
    check(m4.nComponents == 4 && m4.rank == p && isequal(size(m4.U), [4 p]) ...
        && max(abs(m4.U * m4.A - eye(4)), [], 'all') < 1e-10 && max(abs(P4 * P4 - P4), [], 'all') < 1e-10 ...
        && sum(m4.measures.varShare) < 1, ...
        sprintf('%s: NumComponents 4 of rank 8: A = pinv(U), U * A = I, P a projection, varShare sums below 1', meth));
end

fprintf('\n== 3. chunk independence ==\n');
mdl = mods.(meths(1));
[P, UR, AR] = icaProjection(mdl, [1 3]);
whole = projectRows(X, UR, AR);
cuts = sort(unique([0 1 2 9 1000 1001 randi(rs, nS - 1, 1, 6) nS]));
parts = cell(numel(cuts) - 1, 1);
blas = cell(numel(cuts) - 1, 1);
for i = 1:numel(cuts) - 1
    rows = cuts(i) + 1:cuts(i + 1);
    parts{i} = projectRows(X(rows, :), UR, AR);
    blas{i} = X(rows, :) * P.';
end
check(isequal(vertcat(parts{:}), whole), sprintf(['%s: applied element-wise in %d chunks (a 1-row chunk ' ...
    'among them), the rows equal the whole exactly'], meths(1), numel(parts)));
dB = max(abs(vertcat(blas{:}) - X * P.'), [], 'all');
check(max(abs(whole - X * P.'), [], 'all') < 1e-12 * max(abs(X), [], 'all') && dB < 1e-12 * max(abs(X), [], 'all'), ...
    sprintf(['the element-wise form equals X * P'' to rounding; X * P'' in the same chunks differs from ' ...
    'the whole by %.3g (BLAS rounding, not bit for bit)'], dB));

fprintf('\n== 4. measures ==\n');
skipNote();
rs = RandStream('mt19937ar', 'Seed', 4);
Fs = 1000; seg = 2000; nSeg = 30; nS = seg * nSeg; p = 8;
t = (0:nS - 1).' / Fs;
src = zeros(nS, p);
src(:, 1) = 3 * laplacian(rs, nS, 1);                       % (a) common mode
src(:, 2) = 2 * sin(2 * pi * 60 * t + 0.3);                 % (b) 60 Hz
src(:, 3) = laplacian(rs, nS, 1);                           % (c) one channel
excl = false(nS, 1);
excl([5001:6000, 40001:41500]) = true;
dd = 0.3 * laplacian(rs, nS, 1);                            % (d) weak everywhere,
dd(excl) = dd(excl) + 8 * laplacian(rs, nnz(excl), 1);      %     strong in the Exclude rows
src(:, 4) = dd;
src(:, 5:p) = laplacian(rs, nS, p - 4);
Mm = zeros(p);
Mm(:, 1) = 1;                                               % equal weights
Mm(:, 2) = 0.5 + 0.5 * rand(rs, p, 1);
Mm(3, 3) = 1;                                               % channel 3 only
Mm(:, 4) = randn(rs, p, 1);
Mm(:, 5:p) = randn(rs, p, p - 4);
Xm = src * Mm.';
fprintf('    cond(M) = %.1f\n', cond(Mm));
rules = struct('Breadth', 0.8, 'CarCorr', 0.8, 'LineRatio', 10, 'Kurtosis', NaN, 'ArtifactRatio', NaN);
fits = struct();
for meth = meths
    mm = icaFit(Xm, Fs=Fs, Method=meth, Exclude=excl, SegmentSamples=seg, LineHz=60);
    ms = mm.measures;
    Xfit = Xm(~excl, :) - mm.mean;
    Sm = Xfit * mm.U.';
    Cm = abs(corr(Sm, src(~excl, :)));
    [~, comp] = max(Cm, [], 1);                             % source -> component
    ca = comp(1); cb = comp(2); cc = comp(3); cd = comp(4);
    fits.(meth) = struct('model', mm, 'comp', comp);
    fprintf(['    %s: (a) comp %d breadth %.3f carCorr %.3f; (b) comp %d lineRatio %.3g kurtosis %.2f; ' ...
        '(c) comp %d breadth %.3f; (d) comp %d artifactRatio %.2f\n'], meth, ca, ms.breadth(ca), ms.carCorr(ca), ...
        cb, ms.lineRatio(cb), ms.kurtosis(cb), cc, ms.breadth(cc), cd, ms.artifactRatio(cd));
    sep = Cm(sub2ind(size(Cm), comp(1:4), 1:4));
    check(numel(unique(comp(1:4))) == 4 && all(sep > 0.95), ...
        sprintf('%s: (a)-(d) each found as a component (|corr| %s)', meth, mat2str(sep, 3)));
    check(ms.breadth(ca) > 0.95 && ms.breadth(cc) < 1.5 / p && all(ms.breadth > 0 & ms.breadth <= 1 + 1e-12), ...
        sprintf('%s: breadth near 1 for (a) (%.3f), near 1/n for (c) (%.3f; 1/n = %.3f), all in (0, 1]', ...
        meth, ms.breadth(ca), ms.breadth(cc), 1 / p));
    oth = setdiff(1:p, cb);
    check(ms.lineRatio(cb) > 100 && median(ms.lineRatio(oth)) < 3, ...
        sprintf('%s: lineRatio large for (b) (%.3g), about 1 for the others (median %.2f)', ...
        meth, ms.lineRatio(cb), median(ms.lineRatio(oth))));
    check(ms.artifactRatio(cd) > 1 && ms.artifactRatio(cd) == max(ms.artifactRatio), ...
        sprintf('%s: artifactRatio > 1 for (d) (%.2f), the largest', meth, ms.artifactRatio(cd)));
    check(ms.carCorr(ca) > 0.8 && ms.kurtosis(ca) > 4 && ms.kurtosis(cb) < 2, ...
        sprintf('%s: carCorr of (a) %.3f; kurtosis of (a) %.2f (Laplacian, 6), of (b) %.2f (sinusoid, 1.5)', ...
        meth, ms.carCorr(ca), ms.kurtosis(ca), ms.kurtosis(cb)));
    varS = mean(Sm.^2, 1);
    varCh = mean(Xfit.^2, 1);
    check(sum(ms.varShare) <= 1 + 1e-12 && sum(ms.varShare) > 1 - 1e-9 ...
        && max(abs(mm.channelShare - mm.A.^2 .* varS ./ varCh.'), [], 'all') < 1e-9 ...
        && all(sum(mm.channelShare, 2) <= 1 + 1e-9), ...
        sprintf('%s: varShare sums to %.12f (at most 1); channelShare = A.^2 .* var(S) ./ var(X), rows at most 1', ...
        meth, sum(ms.varShare)));
    check(isequal(size(ms.spikeBand), [p 1]) && all(isfinite(ms.spikeBand)) && all(ms.spikeBand >= 0 & ms.spikeBand <= 1), ...
        sprintf('%s: spikeBand (300 Hz to Nyquist at Fs 1000) is finite and in [0, 1] for every component', meth));
    mn = icaFit(Xm, Fs=Fs, Method=meth, SegmentSamples=seg);
    m0 = icaFit(Xm, Fs=Fs, Method=meth, LineHz=0);
    check(all(isnan(mn.measures.artifactRatio)) && all(isnan(m0.measures.lineRatio)) ...
        && mn.options.nExcluded == 0 && mm.options.nExcluded == nnz(excl) && mm.nSamples == nS - nnz(excl), ...
        sprintf('%s: artifactRatio NaN without Exclude rows, lineRatio NaN with LineHz 0; the fit rows', meth));
end

fprintf('\n== 5. icaSuggest ==\n');
skipNote();
for meth = meths
    mm = fits.(meth).model;
    comp = fits.(meth).comp;
    ca = comp(1); cb = comp(2); cc = comp(3); cd = comp(4);
    [rm, why] = icaSuggest(mm, rules);
    fprintf('    %s: suggested %s: %s\n', meth, mat2str(rm), strjoin(why, " | "));
    check(ismember(ca, rm) && ismember(cb, rm) && ~ismember(cc, rm) && isrow(rm) && issorted(rm) ...
        && isa(rm, 'double'), sprintf('%s: (a) and (b) suggested, (c) not; a sorted row', meth));
    check(isstring(why) && isequal(size(why), size(rm)) && contains(why(rm == ca), "global") ...
        && contains(why(rm == cb), "line"), sprintf('%s: why names the rule ("global" for (a), "line" for (b))', meth));
    off = struct('Breadth', NaN, 'CarCorr', NaN, 'LineRatio', NaN, 'Kurtosis', NaN, 'ArtifactRatio', NaN);
    [r0, w0] = icaSuggest(mm, off);
    [r1, ~] = icaSuggest(mm, struct());
    [r2, ~] = icaSuggest(mm, struct('Breadth', 0.8, 'CarCorr', NaN, 'LineRatio', NaN));
    check(isequal(size(r0), [1 0]) && isequal(size(w0), [1 0]) && isempty(r1) && isempty(r2), ...
        sprintf('%s: every rule off (NaN or missing; CarCorr NaN turns "global" off) suggests none', meth));
    [r3, w3] = icaSuggest(mm, struct('ArtifactRatio', 5));
    check(isequal(r3, cd) && contains(w3, "artifact"), sprintf('%s: ArtifactRatio 5 suggests (d) alone ("artifact")', meth));
    [r4, ~] = icaSuggest(mm, struct('Kurtosis', 1e6));
    check(isempty(r4), sprintf('%s: a Kurtosis threshold no component reaches suggests none', meth));
end
check(strcmp(errorId(@() icaSuggest(fits.(meths(1)).model, struct('Breath', 0.8))), 'icaSuggest:Rules') ...
    && strcmp(errorId(@() icaSuggest(fits.(meths(1)).model, struct('LineRatio', "10"))), 'icaSuggest:Rules'), ...
    'an unknown rule or a threshold that is not a number is refused');

fprintf('\n== 6. input checks ==\n');
z = X(1:2000, :);
r = {'Method', "rica"};
bad = {
    'Fs',             {z, r{:}}
    'Fs',             {z, 'Fs', -1, r{:}}
    'Method',         {z, 'Fs', 1000, 'Method', "fastica"}
    'NumComponents',  {z, 'Fs', 1000, r{:}, 'NumComponents', 0}
    'NumComponents',  {z, 'Fs', 1000, r{:}, 'NumComponents', p + 1}
    'NumComponents',  {z, 'Fs', 1000, r{:}, 'NumComponents', 2.5}
    'NumComponents',  {Xr(1:2000, :), 'Fs', 1000, r{:}, 'NumComponents', p}
    'Exclude',        {z, 'Fs', 1000, r{:}, 'Exclude', false(10, 1)}
    'Exclude',        {z, 'Fs', 1000, r{:}, 'Exclude', 2 * ones(2000, 1)}
    'SegmentSamples', {z, 'Fs', 1000, r{:}, 'SegmentSamples', 300}
    'SegmentSamples', {z, 'Fs', 1000, r{:}, 'SegmentSamples', 0}
    'LineHz',         {z, 'Fs', 1000, r{:}, 'LineHz', -60}
    'MaxIterations',  {z, 'Fs', 1000, r{:}, 'MaxIterations', 0}
    'Tolerance',      {z, 'Fs', 1000, r{:}, 'Tolerance', 0}
    'Device',         {z, 'Fs', 1000, r{:}, 'Device', "tpu"}
    'NonFinite',      {[z(1:end - 1, :); NaN(1, p)], 'Fs', 1000, r{:}}
    'TooFewSamples',  {z(1:p, :), 'Fs', 1000, r{:}}
    'TooFewSamples',  {z, 'Fs', 1000, r{:}, 'Exclude', (1:2000).' > 5}
    'Rank',           {repmat(z(1, :), 100, 1), 'Fs', 1000, r{:}}};
allOk = true;
for k = 1:size(bad, 1)
    args = bad{k, 2};
    id = errorId(@() icaFit(args{:}));
    if ~strcmp(id, ['icaFit:' bad{k, 1}])
        allOk = false;
        fprintf(2, '    %s -> %s\n', bad{k, 1}, id);
    end
end
check(allOk, 'icaFit: every bad input is refused with its own identifier (NumComponents above the rank too)');
if havePicard
    fprintf('    (NoPicard not checked: Picard is on the path)\n');
else
    check(strcmp(errorId(@() icaFit(z, Fs=1000)), 'icaFit:NoPicard'), ...
        'without Picard, Method "picard" (the default) is error icaFit:NoPicard');
end
mdl = mods.(meths(1));
badR = {p + 1, 0, 1.5, [1 1], NaN};
allOk = true;
for k = 1:numel(badR)
    allOk = allOk && strcmp(errorId(@() icaProjection(mdl, badR{k})), 'icaProjection:Remove');
end
check(allOk, 'icaProjection: a component beyond nComponents, 0, a fraction, a repeat or NaN is icaProjection:Remove');
[Pd, Ud, Ad] = icaProjection(mdl, 2);
check(isa(mdl.U, 'double') && isa(mdl.A, 'double') && isa(mdl.mean, 'double') && isa(Pd, 'double') ...
    && isa(Ud, 'double') && isa(Ad, 'double'), 'the model and the projection are double');
mSingle = icaFit(single(X), Fs=1000, Method=meths(1));
a = amari(mSingle.U * M);
check(isa(mSingle.U, 'double') && mSingle.nComponents == p && mSingle.rank == p && a < 0.02 ...
    && mSingle.options.RankTolerance == 30 * p * double(eps('single')), ...
    sprintf('single input is accepted and worked in double (Amari %.4f; rank tolerance in single''s eps)', a));

fprintf('\n== 7. timing (informational) ==\n');
skipNote();
rs = RandStream('mt19937ar', 'Seed', 7);
nT = 2^17; pT = 32;
XT = laplacian(rs, nT, pT) * (eye(pT) + 0.2 * randn(rs, pT, pT)).';
for meth = meths
    t0 = tic;
    icaFit(XT, Fs=30000, Method=meth);
    fprintf('    %s: %.1f s for %d channels x %d samples\n', meth, toc(t0), pT, nT);
end
if havePicard && haveGPU
    t0 = tic;
    icaFit(XT, Fs=30000, Method="picard", Device="gpu");
    fprintf('    picard on the GPU: %.1f s for %d channels x %d samples\n', toc(t0), pT, nT);
end

fprintf('\n== 8. spikeBand and icaSpikeLike ==\n');
skipNote();
% One source is a sparse spike train (30 Hz, a derivative-of-Gaussian waveform of
% sigma 0.2 ms: its power peaks near 800 Hz) on channel 3 alone; the other seven
% are slow Laplacian sources (held for 100 samples = 5 ms: power below about
% 200 Hz) through dense random weights.
rs = RandStream('mt19937ar', 'Seed', 8);
Fs8 = 20000; nS8 = 240000; p8 = 8; hold8 = 100;
pos = unique(randi(rs, nS8 - 100, 1, 360)) + 50;
imp = zeros(nS8, 1);
imp(pos) = 1;
xw = (-20:20).';
sp = conv(imp, -xw .* exp(-xw.^2 / (2 * 4^2)), 'same');
sp = sp / std(sp);
src8 = [sp, repelem(laplacian(rs, nS8 / hold8, p8 - 1), hold8, 1)];
M8 = [[0 0 1 0 0 0 0 0].', randn(rs, p8, p8 - 1)];            % the spike source on channel 3 only
X8 = src8 * M8.';
for meth = meths
    m8 = icaFit(X8, Fs=Fs8, Method=meth);
    sb = m8.measures.spikeBand;
    [~, cs] = max(abs(corr((X8 - m8.mean) * m8.U.', src8(:, 1))));   % the spike source's component
    oth = setdiff(1:p8, cs);
    fprintf('    %s: spike component %d: spikeBand %.3f, breadth %.3f; the others: spikeBand at most %.3f\n', ...
        meth, cs, sb(cs), m8.measures.breadth(cs), max(sb(oth)));
    check(isa(sb, 'double') && ~isa(sb, 'gpuArray') && isequal(size(sb), [p8 1]) && all(isfinite(sb)) ...
        && all(sb >= 0 & sb <= 1), sprintf('%s: measures.spikeBand is a double column, one finite value in [0, 1] per component', meth));
    check(sb(cs) > 0.8 && max(sb(oth)) < 0.3, sprintf(['%s: the spike train''s component has most of its power in the ' ...
        'spike band (%.3f), the slow sources'' components do not (at most %.3f)'], meth, sb(cs), max(sb(oth))));
    [ks, whys] = icaSpikeLike(m8);
    want = sprintf("local (breadth %.2f) and %.0f%% of its power in the spike band", m8.measures.breadth(cs), 100 * sb(cs));
    check(isequal(ks, cs) && isa(ks, 'double') && isrow(ks) && isstring(whys) && isequal(size(whys), [1 1]) && whys == want, ...
        sprintf('%s: icaSpikeLike returns the spike train''s component alone (%d), with the why "%s"', meth, cs, want));
    [kb, wb] = icaSpikeLike(m8, Breadth=0.1);
    [kq, ~] = icaSpikeLike(m8, SpikeBand=1.01);
    [ka, wa] = icaSpikeLike(m8, Breadth=1, SpikeBand=0);
    [kw, ~] = icaSpikeLike(m8, Breadth=1);
    check(isequal(size(kb), [1 0]) && isequal(size(wb), [1 0]) && isempty(kq) && isequal(ka, 1:p8) && numel(wa) == p8 ...
        && isequal(kw, cs), sprintf(['%s: the thresholds are options: Breadth 0.1 (below 1/%d) or SpikeBand 1.01 flag none, ' ...
        'Breadth 1 with SpikeBand 0 flags all, Breadth 1 alone the same component'], meth, p8));
    % A model fitted before spikeBand: no field, or NaN. Still a model everywhere.
    mOld = m8;
    mOld.measures = rmfield(m8.measures, 'spikeBand');
    mNaN = m8;
    mNaN.measures.spikeBand(:) = NaN;
    [ko, wo] = icaSpikeLike(mOld);
    check(isequal(size(ko), [1 0]) && isequal(size(wo), [1 0]) && isempty(icaSpikeLike(mNaN)) ...
        && isequal(icaProjection(mOld, cs), icaProjection(m8, cs)) ...
        && isequal(icaSuggest(mOld, rules), icaSuggest(m8, rules)) && isequal(icaSuggest(mOld, struct('Kurtosis', 3)), icaSuggest(m8, struct('Kurtosis', 3))), ...
        sprintf('%s: a model without measures.spikeBand (or with NaN) flags nothing and works as before in icaProjection and icaSuggest', meth));
    check(strcmp(errorId(@() icaSpikeLike(struct('U', 1))), 'icaSpikeLike:Model') ...
        && strcmp(errorId(@() icaSpikeLike(struct('measures', struct('kurtosis', 1)))), 'icaSpikeLike:Model') ...
        && strcmp(errorId(@() icaSpikeLike(m8, Breadth=NaN)), 'icaSpikeLike:Options') ...
        && strcmp(errorId(@() icaSpikeLike(m8, SpikeBand=NaN)), 'icaSpikeLike:Options'), ...
        sprintf('%s: icaSpikeLike refuses a model without measures and a NaN threshold with its own identifiers', meth));
end
meth = meths(1);
m8s = icaFit(X8, Fs=Fs8, Method=meth, LineHz=0, SegmentSamples=nS8 / 12);
m8lo = icaFit(X8, Fs=500, Method=meth);
check(all(isnan(m8s.measures.lineRatio)) && all(isfinite(m8s.measures.spikeBand)) && max(m8s.measures.spikeBand) > 0.8, ...
    sprintf('%s: LineHz 0 leaves lineRatio NaN but spikeBand is still measured (also with SegmentSamples: %.3f largest)', ...
    meth, max(m8s.measures.spikeBand)));
check(all(isnan(m8lo.measures.spikeBand)) && all(isfinite(m8lo.measures.lineRatio)) && isempty(icaSpikeLike(m8lo)), ...
    sprintf('%s: Fs 500 (Nyquist 250 Hz, below the band): spikeBand NaN, the other measures as before, nothing flagged', meth));

fprintf('\n== 9. Groups ==\n');
skipNote();
rs9 = RandStream('mt19937ar', 'Seed', 9);
Fs9 = 1000; n9 = 40000;
Ma = randn(rs9, 6, 6) + 3 * eye(6);           % shank 1: 6 channels, 6 sources of its own
Mb = randn(rs9, 4, 4) + 3 * eye(4);           % shank 2: 4 channels, 4 others
X9 = [laplacian(rs9, n9, 6) * Ma.', laplacian(rs9, n9, 4) * Mb.'] + (1:10);
G9 = [1 1 1 1 1 1 2 2 2 2];
for meth = meths
    m0 = icaFit(X9, Fs=Fs9, Method=meth);
    m1 = icaFit(X9, Fs=Fs9, Method=meth, Groups=ones(1, 10));
    check(isequaln(m0, m1), sprintf('%s: Groups of one group of every channel gives the model without Groups, bit for bit', meth));
    mg = icaFit(X9, Fs=Fs9, Method=meth, Groups=G9, GroupName="shank");
    ma = icaFit(X9(:, 1:6), Fs=Fs9, Method=meth);
    mb = icaFit(X9(:, 7:10), Fs=Fs9, Method=meth);
    in1 = mg.group == 1; in2 = mg.group == 2;
    block = all(mg.U(in1, 7:10) == 0, 'all') && all(mg.U(in2, 1:6) == 0, 'all') ...
        && all(mg.A(7:10, in1) == 0, 'all') && all(mg.A(1:6, in2) == 0, 'all');
    check(block && max(abs(mg.U * mg.A - eye(10)), [], 'all') < 1e-10, ...
        sprintf('%s: U and A are block-diagonal, exact zeros off each component''s group, and U * A = I', meth));
    [dA, pa] = rowMatch(mg.U(in1, 1:6), ma.U);
    [dB, pb] = rowMatch(mg.U(in2, 7:10), mb.U);
    fprintf('    %s: each group''s rows vs its own fit: largest relative difference %.2g, %.2g\n', meth, dA, dB);
    check(dA < 1e-10 && dB < 1e-10, sprintf('%s: each group''s unmixing rows are those of a fit of its columns alone', meth));
    ia = find(in1); ib = find(in2);
    measOK = max(abs(mg.measures.breadth(ia) - ma.measures.breadth(pa))) < 1e-10 ...
        && max(abs(mg.measures.breadth(ib) - mb.measures.breadth(pb))) < 1e-10 ...
        && max(abs(mg.measures.carCorr(ia) - ma.measures.carCorr(pa))) < 1e-8 ...
        && max(abs(mg.measures.carCorr(ib) - mb.measures.carCorr(pb))) < 1e-8;
    check(measOK, sprintf('%s: breadth and carCorr are measured within the group: those of its own fit', meth));
    check(issorted(mg.measures.varShare, 'descend') && abs(sum(mg.measures.varShare) - 1) < 1e-10 ...
        && isequal(size(mg.channelShare), [10 10]) && all(mg.channelShare(7:10, in1) == 0, 'all'), ...
        sprintf('%s: the groups'' components are ordered together by variance (shares over all the channels, summing to 1)', meth));
    gf = mg.groupFits;
    fieldsOK = isequal(mg.groups, [1 2]) && isequal(mg.channelGroup, G9) && isequal(size(mg.group), [10 1]) ...
        && nnz(in1) == 6 && numel(gf) == 2 && isequal([gf.label], [1 2]) && isequal(gf(2).channels, 7:10) ...
        && isequal([gf.rank], [6 4]) && mg.rank == 10 && mg.nComponents == 10 && mg.converged ...
        && isequal(mg.options.Groups, G9) && isequal(size(mg.options.RankTolerance), [1 2]) ...
        && ~isfield(m0, 'groups') && ~isfield(m0.options, 'Groups');
    check(fieldsOK, sprintf(['%s: groups, channelGroup, group, groupFits (label, channels, rank), rank and ' ...
        'nComponents summed, options.Groups; none of them without Groups'], meth));
    m5 = icaFit(X9, Fs=Fs9, Method=meth, Groups=G9, NumComponents=5);
    check(isequal(accumarray(m5.group, 1).', [5 4]), ...
        sprintf('%s: NumComponents 5 is per group, a group of 4 channels keeping its 4 (no error)', meth));
end
meth = meths(1);
mN = icaFit(X9, Fs=Fs9, Method=meth, Groups=[2 2 2 2 2 2 1 1 1 NaN]);
one = find(mN.group == 3);
check(isequaln(mN.groups, [1 2 NaN]) && isscalar(one) && isnan(mN.measures.breadth(one)) && isnan(mN.measures.carCorr(one)) ...
    && nnz(mN.A(:, one)) == 1 && mN.A(10, one) > 0 && ~ismember(one, icaSuggest(mN, struct('Breadth', 0.8, 'CarCorr', 0.8))), ...
    sprintf(['%s: groups in ascending order, NaN last; a group of one channel has one component, on that channel, ' ...
    'its breadth and carCorr NaN, so the global rule never suggests it'], meth));
Xf = X9; Xf(:, 7:10) = 5;   % shank 2 flat
mF = icaFit(Xf, Fs=Fs9, Method=meth, Groups=G9);
check(mF.nComponents == 6 && all(mF.group == 1) && mF.groupFits(2).nComponents == 0 && mF.groupFits(2).rank == 0 ...
    && all(mF.U(:, 7:10) == 0, 'all'), sprintf('%s: a flat group has no component; the others are fitted', meth));
check(strcmp(errorId(@() icaFit(repmat(5, 100, 10), Fs=Fs9, Method=meth, Groups=G9)), 'icaFit:Rank'), ...
    sprintf('%s: every group flat is icaFit:Rank', meth));
check(strcmp(errorId(@() icaFit(X9, Fs=Fs9, Groups=[1 2])), 'icaFit:Groups') ...
    && strcmp(errorId(@() icaFit(X9, Fs=Fs9, Groups=[G9(1:9) Inf])), 'icaFit:Groups') ...
    && strcmp(errorId(@() icaFit(X9, Fs=Fs9, Groups=string(G9))), 'icaFit:Groups'), ...
    'Groups of the wrong size, with Inf, or not numeric is icaFit:Groups');
if havePicard
    msg = '';
    try
        icaFit(X9, Fs=Fs9, Method="picard", Groups=G9, GroupName="shank", MaxIterations=2);
    catch ME
        msg = ME.message;
    end
    check(startsWith(string(msg), "Shank 1 (1 of 2): Picard did not converge"), ...
        'picard: a fit that does not converge names its group ("Shank 1 (1 of 2): ...")');
    fr = []; msgs = strings(0, 1);
    icaFit(X9, Fs=Fs9, Method="picard", Groups=G9, GroupName="shank", ProgressFcn=@hear9);
    check(~isempty(fr) && all(diff(fr) >= -1e-12) && fr(end) == 1 && any(fr < 0.5) && any(fr >= 0.5 & fr <= 1) ...
        && any(startsWith(msgs, "ICA, shank 1 (1 of 2), fitting")) && any(startsWith(msgs, "ICA, shank 2 (2 of 2), fitting")), ...
        'picard: the progress goes from 0 to 1 over the groups, never back, naming each group');
end
    function hear9(f, m)
        fr(end + 1) = f;
        msgs(end + 1, 1) = string(m);
    end

fprintf('\n== 10. the distance taper ==\n');
mt = icaFit(X9, Fs=Fs9, Method=meths(1), Groups=G9);
xy = [zeros(10, 1), (0:9).' * 20];    % one column of sites, 20 um apart
R = [1 3];
[P0, UR0, AR0, T0] = icaProjection(mt, R);
[Pz, URz, ARz, Tz] = icaProjection(mt, R, TaperUm=0, Positions=xy);
check(isequal(P0, Pz) && isequal(UR0, URz) && isequal(AR0, ARz) && isequal(T0, ones(10, 2)) && isequal(Tz, T0), ...
    'TaperUm 0 is the projection without a taper, bit for bit; T is all 1');
[P1, UR1, AR1, T1] = icaProjection(mt, R, TaperUm=40, Positions=xy);
[~, pk] = max(abs(AR0), [], 1);
want = exp(-((0:9).' * 20 - xy(pk, 2).').^2 / (2 * 40^2));
check(max(abs(T1 - want), [], 'all') < 1e-15 && isequal(UR1, UR0) && isequal(AR1, AR0 .* T1) ...
    && norm(P1 - (eye(10) - AR1 * UR1)) < 1e-15 && all(T1(sub2ind(size(T1), pk, 1:2)) == 1), ...
    'T is exp(-d^2 / 2 sigma^2) from each component''s peak channel (1 there), AR = A(:, R) .* T, UR untouched');
xyN = xy; xyN(2, :) = NaN; xyN(pk(2), :) = NaN;
[~, ~, ~, TN] = icaProjection(mt, R, TaperUm=40, Positions=xyN);
check(TN(2, 1) == 1 && all(TN(:, 2) == 1) && TN(pk(1), 1) == 1, ...
    'a channel without a position keeps its whole share, and so does every channel of a component whose peak has none');
k1 = find(mt.group == 1, 1);   % a component of shank 1 (channels 1-6): its removal on data, with and without the taper
[~, URk, ARk] = icaProjection(mt, k1);
[~, URt, ARt] = icaProjection(mt, k1, TaperUm=20, Positions=xy);
Y0 = projectRows(X9, URk, ARk);
Yt = projectRows(X9, URt, ARt);
[~, p1] = max(abs(mt.A(:, k1)));
far = abs((1:10) - p1) >= 3;
check(isequal(Yt(:, p1), Y0(:, p1)) && all(rms(Yt(:, far) - X9(:, far)) <= rms(Y0(:, far) - X9(:, far)) + 1e-12) ...
    && all(Yt(:, 7:10) == X9(:, 7:10), 'all'), ['on data, the tapered removal is the full one at the peak channel and ' ...
    'smaller far from it; shank 2 is untouched (its weights are 0)']);
check(strcmp(errorId(@() icaProjection(mt, R, TaperUm=40)), 'icaProjection:Taper') ...
    && strcmp(errorId(@() icaProjection(mt, R, TaperUm=40, Positions=xy(1:5, :))), 'icaProjection:Taper') ...
    && strcmp(errorId(@() icaProjection(mt, R, TaperUm=-1, Positions=xy)), 'icaProjection:Taper') ...
    && strcmp(errorId(@() icaProjection(mt, R, TaperUm=Inf, Positions=xy)), 'icaProjection:Taper'), ...
    'TaperUm above 0 without Positions [nChan x 2], negative or Inf is icaProjection:Taper');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_ICADenoise:Failures', '%d checks failed.', nFail);
end
tc = LegacySuiteTest.current();
if ~isempty(tc) && isvalid(tc)
    tc.assumeTrue(havePicard, 'Picard is not on the path (set PICARD_DIR): its checks were skipped; the rica checks ran.');
end
end


function x = laplacian(rs, n, p)
%laplacian  [n x p] unit-variance Laplacian samples from the stream RS
%   (inverse CDF of uniform samples in (0, 1)).
u = rand(rs, n, p) - 0.5;
x = -sign(u) .* log(1 - 2 * abs(u)) / sqrt(2);
end


function a = amari(G)
%amari  Amari index of the global matrix G = U * M (0 = perfect separation
%   up to order and scale, 1 = worst): (1 / (2k(k-1))) * [sum over rows of
%   (sum_j |g_ij| / max_j |g_ij| - 1) + the same over columns].
G = abs(G);
k = size(G, 1);
a = (sum(sum(G, 2) ./ max(G, [], 2) - 1) + sum(sum(G, 1) ./ max(G, [], 1) - 1)) / (2 * k * (k - 1));
end


function [d, p] = rowMatch(A, B)
%rowMatch  How closely the rows of A are those of B, in any order: D the
%   largest relative difference of a row of A from the row of B nearest it,
%   P those rows (A(i,:) is about B(P(i),:)). D is Inf when the row counts
%   differ or two rows of A match the same row of B.
k = size(A, 1);
p = zeros(1, k);
d = Inf;
if size(B, 1) ~= k; return; end
d = 0;
for i = 1:k
    [r, p(i)] = min(vecnorm(B - A(i, :), 2, 2) / norm(A(i, :)));
    d = max(d, r);
end
if numel(unique(p)) < k; d = Inf; end
end


function X = projectRows(X, UR, AR)
%projectRows  X - (X * UR') * AR', the products taken column by column in a
%   fixed order, element-wise (as EphysDataset.applyICA): a row's result
%   does not depend on the rows taken with it.
S = zeros(size(X, 1), size(UR, 1));
for j = 1:size(X, 2)
    S = S + X(:, j) .* UR(:, j).';
end
for i = 1:size(UR, 1)
    X = X - S(:, i) .* AR(:, i).';
end
end
