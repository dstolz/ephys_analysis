function model = icaFit(X, opts)
%icaFit  Fit an ICA model (unmixing U, mixing A) to a sample of a recording, with measures per component.
%   MODEL = icaFit(X, Fs=..., Name=Value) finds the independent components
%   of the channels of X: an unmixing matrix U [nComp x nChan], whose rows
%   give each component's time course from the channels, and a mixing
%   matrix A [nChan x nComp], whose columns give each component's weight on
%   every channel. Rows are samples, as everywhere in this repository:
%       S = (X - MODEL.mean) * U'          the components' time courses
%       X - MODEL.mean = S * A'            (exactly when nComp = nChan)
%   Taking the components R out of data is the projection icaProjection
%   gives, P = I - A(:, R) * U(R, :), applied as Y = X * P' (no mean is
%   subtracted, so it does not depend on how the rows are cut into chunks).
%   icaSuggest picks components by the measures below.
%
%   Method
%     1. Center: the mean of the fit rows (those not in Exclude) is
%        subtracted (MODEL.mean).
%     2. Whiten with PCA (pca, SVD of the centered fit rows): the principal
%        directions above the numerical rank (see Rank), each scaled to unit
%        variance (1/nFit normalization), so the whitened sample Z has
%        covariance exactly I. NumComponents NaN keeps all of the rank's
%        directions; a smaller number keeps the largest.
%     3. Rotate Z to independence, starting from the identity (nothing
%        random: the same X gives the same model, bit for bit):
%        "picard" (default): Picard-O (Ablin, Cardoso & Gramfort 2018,
%           "Faster ICA under orthogonal constraint", ICASSP), as
%           picard(Z', 'mode', 'ortho', 'whiten', false, 'w_init', eye(k),
%           'maxiter', MaxIterations, 'tol', Tolerance) runs it (Picard's
%           defaults: L-BFGS memory 7, lambda_min 0.01, 10 line-search
%           tries), through picardoProgress, a copy of Picard's picardo.m
%           that reports every iteration (ProgressFcn), on the CPU or the
%           GPU (Device, below). Mode 'ortho' is
%           picard's default and the one meant for data whitened
%           beforehand: the rotation W stays orthogonal. Its score
%           function is psi(y) = tanh(y) (the log-cosh density), and each
%           component's sign of non-Gaussianity is re-estimated every
%           iteration, so sub-Gaussian sources (a sinusoid) are found as
%           well as super-Gaussian ones (spikes, movement artifacts).
%        "rica": reconstruction ICA (rica, Statistics and Machine Learning
%           Toolbox) with q = nComp features on Z, ContrastFcn 'logcosh',
%           Lambda 10, Standardize false, InitialTransformWeights eye(k),
%           IterationLimit MaxIterations and GradientTolerance Tolerance.
%           rica's contrast favors super-Gaussian sources only, so the
%           fit is repeated from its own weights with NonGaussianityIndicator
%           -1 on the features whose kurtosis is below 3 (sub-Gaussian),
%           until those signs settle (at most 5 fits). rica does not keep
%           its weights orthonormal; they are replaced by the nearest
%           orthonormal matrix, W (W'W)^(-1/2) (polar factor, SVD), as the
%           components of whitened data are uncorrelated.
%     4. U = W * (whitening), A = pinv(U) [nChan x nComp]. U * A = I, and
%        A * U is the projector onto the fitted subspace.
%     5. Order: by the share of the fit sample's variance each component
%        explains, largest first. Sign: each component's largest-magnitude
%        mixing weight is made positive (U's row and A's column flip
%        together). The measures are those of the components so ordered.
%
%   Convergence (a fit that did not converge is error icaFit:NotConverged,
%   unless KeepUnconverged)
%     picard returns no flag. Picard-O stops when the largest entry of its
%     projected relative gradient is below 'tol'; the same quantity is
%     computed here from the returned sources Y = W * Z' ([k x nFit]):
%         psi = tanh(Y),  g = psi * Y' / nFit,
%         s_i = sign(mean(1 - psi(i,:).^2) - g(i,i))  (sub/super-Gaussian),
%         G = (diag(s) * g - (diag(s) * g)') / 2,
%     and the fit converged when max(abs(G(:))) < Tolerance, the test
%     picardo.m applies (it is the same number when picard stopped on it;
%     when it ran out of iterations, it is the gradient of the last step).
%     MODEL.convergence holds the value. rica: not converged when a
%     warning about convergence or the iteration limit was raised during
%     the fit (lastwarn, cleared before it), or when its FitInfo reports
%     MaxIterations iterations; or when its weights are singular, or the
%     signs did not settle. With KeepUnconverged true a fit that did not
%     converge is not an error: the model is returned as the fit left it
%     (the rotation after MaxIterations; rica goes on with its fits from
%     the weights it reached, up to its 5), measured as any other, with
%     MODEL.converged false, why in MODEL.convergence.message and the
%     warning icaFit:NotConverged. Its components may not be fully
%     separated: one source may be split over two components, or two
%     mixed in one. rica's weights singular stay an error whatever
%     KeepUnconverged says: two features learned the same direction, so
%     there is no rotation to keep.
%
%   Rank
%     The numerical rank is the number of principal directions of the
%     centered fit sample whose RMS is above RankTolerance = 30 * nChan *
%     eps(class(X)) times the size of the samples (the largest |X| of the
%     fit rows, or the largest direction's RMS when larger), so rounding
%     (single: about 3e-5 of that size for 8 channels; double: 5e-14) does
%     not count as a direction: data rounded at that size, offsets
%     included, leave a null direction of up to about 6 * nChan * eps of
%     it (a numpy check of 200 rank-deficient mixtures). A rank
%     below nChan (one channel the sum of
%     others, an average-referenced recording) is reported in MODEL.rank
%     and the null directions are left out of the fit: U maps them to 0,
%     so every projection leaves them as they are. It is not an error.
%
%   Inputs
%     X   [nSamples x nChan], single or double (worked on in double), all
%         finite: the fit sample, high-passed by the caller (the pipeline
%         high-passes each segment, EphysDataset.prepareICA).
%
%   Options
%     Fs              Hz, required: the sample rate of X.
%     Method          "picard" (default) | "rica".
%     NumComponents   NaN (default) = the numerical rank; else an integer
%                     from 1 to the rank.
%     Exclude         logical [nSamples x 1] (default none): rows left out
%                     of the fit (manual artifact periods), but measured by
%                     artifactRatio and included in the spectra.
%     SegmentSamples  NaN (default) = X is one contiguous stretch; else X
%                     is contiguous segments of this many rows each (nSamples
%                     a multiple of it). Spectra are taken within segments
%                     and averaged; never across a segment boundary.
%     LineHz          Hz (default 60): the line frequency of lineRatio; 0 or
%                     NaN = no lineRatio (NaN).
%     MaxIterations   NaN (default) = the method's own: 500 for picard (as
%                     python-picard), 1000 for rica (its IterationLimit,
%                     for each of its fits). A fit stops where it
%                     converges, so the limit changes no model that
%                     converged: it only decides how long a slow fit may
%                     run before it is icaFit:NotConverged. The pipeline
%                     passes ICA.MaxIterations.
%     Tolerance       NaN (default) = 1e-7 for picard (the gradient test
%                     above, as python-picard), 1e-6 for rica (its
%                     GradientTolerance). A larger value stops the fit
%                     sooner. The pipeline passes ICA.Tolerance. Both
%                     methods' own limits are icaSolverDefaults'.
%     KeepUnconverged false (default): a fit that did not converge is the
%                     error icaFit:NotConverged. true: it is returned
%                     with MODEL.converged false and the warning
%                     icaFit:NotConverged (see Convergence). A fit that
%                     converged is the same either way. The pipeline
%                     passes ICA.KeepUnconverged.
%     Device          "cpu" (default) | "gpu": where picard's iterations run.
%                     "gpu" moves the whitened sample to the GPU (gpuArray,
%                     Parallel Computing Toolbox) and runs the work over
%                     the samples there, in double precision; on an RTX
%                     4090 the fit of a 64-channel recording (2^20 rows)
%                     took 9 s against 85 s on 8 CPU threads. The whitening
%                     and the measures stay on the CPU. The model is the
%                     CPU's up to rounding (1.5e-14 in U there), not bit for
%                     bit, so a model fitted again on the other device has
%                     another key (EphysDataset.prepareICA); on one device
%                     the same X gives the same model, bit for bit. When
%                     MATLAB finds no GPU it can use (canUseGPU: no
%                     Parallel Computing Toolbox, or no supported NVIDIA
%                     GPU), the fit runs on the CPU with the warning
%                     icaFit:NoGPU; when the GPU fails during the fit (a
%                     parallel:gpu error, such as its memory running out),
%                     it is run again on the CPU with the warning
%                     icaFit:GPUFailed. rica runs on the CPU whatever
%                     Device says (rica takes no gpuArray). The pipeline
%                     passes ICA.Device. MODEL.options.Device is where the
%                     fit ran.
%     ProgressFcn     [] (default) or ProgressFcn(FRACTION, MESSAGE), called
%                     while the components are rotated and before they are
%                     measured; it may throw to stop the fit (a canceled
%                     dialog). FRACTION, from 0 to 1, is how far the fit is.
%                     picard reports at every iteration, FRACTION the
%                     gradient's way down to Tolerance on a log scale,
%                     log(g1 / g) / log(g1 / Tolerance), g1 the first
%                     iteration's gradient and g the smallest so far (once
%                     the fit settles it falls about steadily per
%                     iteration, so it can drive an estimate of the time
%                     left). rica reports nothing within one of its fits,
%                     only before each: FRACTION 1 - 2^-(fits done).
%                     MESSAGE names the iteration or fit, in words.
%
%   MODEL fields
%     schema (1), method, options (the options as run: Method,
%     NumComponents, SegmentSamples, LineHz, MaxIterations, Tolerance,
%     Device = "cpu" or "gpu", where the rotation ran, RankTolerance,
%     nExcluded, Solver = the solver's settings), Fs,
%     nSamples (fit rows used), nChannels, nComponents, rank, mean
%     [1 x nChan], U [nComp x nChan], A [nChan x nComp], converged (true;
%     false only under KeepUnconverged), iterations (picard: NaN, not
%     reported; rica: from FitInfo when it has them, else NaN),
%     convergence (struct: criterion, value, threshold, message: why the
%     fit did not converge, "" when it did), measures, channelShare.
%     measures, a struct of [nComp x 1] columns:
%       varShare       the share of the fit sample's total variance (sum
%                      over channels) the component carries:
%                      sum(A(:,k).^2) * var(S(:,k)) / sum(var(X)). They sum
%                      to the share the fitted subspace holds (1 at full
%                      rank).
%       breadth        participation ratio of the mixing column,
%                      (sum a.^2)^2 / (nChan * sum a.^4), in (0, 1]: 1 when
%                      every channel has the same weight, 1/nChan when one
%                      channel holds it all.
%       kurtosis       kurtosis of the time course on the fit rows (3 for
%                      a Gaussian; larger = spikier).
%       lineRatio      pwelch spectrum of the time course (Hann window of
%                      min(round(Fs), SegmentSamples) samples, half
%                      overlapping; averaged over the segments, all rows):
%                      the power at LineHz and each harmonic below Nyquist
%                      (the largest bin within one bin of it) summed, over
%                      the sum of the mean power of the bins 3 to 10 bins
%                      on either side (fewer when LineHz is near the bin
%                      width; NaN when not even 3..4 fit). About 1-2 for a
%                      source without line noise.
%       carCorr        correlation of the time course with the fit
%                      sample's mean across channels (NaN when that mean's
%                      RMS is not above the rank's rounding level: an
%                      average-referenced recording).
%       artifactRatio  the share of the component's energy (sum of
%                      squares of S over all rows) in the Exclude rows,
%                      over the share of rows excluded: about 1 for a
%                      component that is the same in and out of the
%                      excluded periods, large for one that lives in
%                      them. NaN without Exclude rows.
%       spikeBand      the share of the component's power (the same pwelch
%                      spectrum as lineRatio, DC bin left out) between 300 Hz
%                      and min(6000, Fs/2) Hz, 0 to 1 (bandpower). A component
%                      with most of its power there, on few channels (small
%                      breadth), may be a neuron rather than noise: see
%                      icaSpikeLike. NaN when Fs/2 is not above 300 Hz or the
%                      spectrum cannot be estimated (fewer than 8 samples per
%                      spectrum). A model fitted before this measure lacks it.
%     channelShare  [nChan x nComp]: the share of each channel's variance
%                    on the fit rows each component carries,
%                    A(i,k)^2 * var(S(:,k)) / var(X(:,i)) (rows sum to at
%                    most 1; NaN for a channel without variance).
%
%   Errors: icaFit:Fs, :Method, :NumComponents, :Exclude, :SegmentSamples,
%   :LineHz, :MaxIterations, :Tolerance, :Device, :NonFinite,
%   :TooFewSamples, :Rank (no variance), :NoPicard, :NoRica,
%   :NotConverged, :Rica (rica's weights not Z * TransformWeights, as its
%   transform checks them). Warnings: icaFit:NoGPU, :GPUFailed (Device),
%   :NotConverged (KeepUnconverged).
%
%   Requires the Statistics and Machine Learning Toolbox (pca, kurtosis,
%   corr; rica for Method "rica") and the Signal Processing Toolbox
%   (pwelch, hann, bandpower). Method "picard" needs Picard's MATLAB code
%   (github.com/pierreablin/picard, BSD 3-clause), bundled in
%   toolboxes/picard_matlab; usePicard puts it on the path. Device "gpu"
%   uses the Parallel Computing Toolbox (gpuArray) and a supported NVIDIA
%   GPU when there is one.
%
%   See also icaProjection, icaSuggest, icaSolverDefaults, usePicard,
%   EphysDataset.prepareICA, EphysDataset.applyICA, pca, rica, pwelch,
%   canUseGPU, gpuArray.

arguments
    X {mustBeFloat, mustBeReal}
    opts.Fs (1,1) double = NaN
    opts.Method (1,1) string = "picard"
    opts.NumComponents (1,1) double = NaN
    opts.Exclude = []
    opts.SegmentSamples (1,1) double = NaN
    opts.LineHz (1,1) double = 60
    opts.MaxIterations (1,1) double = NaN
    opts.Tolerance (1,1) double = NaN
    opts.Device (1,1) string = "cpu"
    opts.KeepUnconverged (1,1) logical = false
    opts.ProgressFcn = []
end

if ~ismatrix(X)
    error('icaFit:Size', 'X must be a [nSamples x nChan] matrix.');
end
[nS, nCh] = size(X);
checkOptions(opts, nCh);
if ~all(isfinite(X), 'all')
    error('icaFit:NonFinite', 'X must be finite: NaN or Inf samples cannot be fitted.');
end
excl = excludedRows(opts.Exclude, nS);
segLen = segmentLength(opts.SegmentSamples, nS);
[maxIter, tol] = solverLimits(opts);
requireMethod(opts.Method);
device = fitDevice(opts.Device, opts.Method);

fitRows = ~excl;
nFit = nnz(fitRows);
if nFit <= nCh
    error('icaFit:TooFewSamples', ['The fit needs more rows than channels: %d row(s) ' ...
        '(Exclude left out %d) for %d channel(s).'], nFit, nnz(excl), nCh);
end

% 1. Center on the fit rows.
Xf = double(X(fitRows, :));
mu = mean(Xf, 1);
Xf = Xf - mu;
varCh = mean(Xf.^2, 1);               % each channel's variance (1/nFit)
totVar = sum(varCh);

% 2. Whiten (PCA). sqrt(latent) is each principal direction's RMS; a
%    direction counts when its RMS is above rankTol times the size of the
%    samples (the largest |X| of the fit rows, or the largest direction's
%    RMS when that is larger): the rounding a sum over the channels leaves
%    in data of that size. Relative to the largest direction alone is not
%    enough: channel offsets make the rounding of a null direction (an
%    average-referenced recording) larger than eps times the signal.
[coeff, ~, latent] = pca(Xf, 'Centered', false, 'Economy', true, 'Algorithm', 'svd');
rankTol = 30 * nCh * double(eps(class(X)));
if isempty(latent) || ~(latent(1) > 0)
    error('icaFit:Rank', 'The fit sample has no variance: there is nothing to fit.');
end
rmsDir = sqrt(max(latent, 0));
rankAbs = rankTol * max(double(max(abs(X(fitRows, :)), [], 'all')), rmsDir(1));
r = nnz(rmsDir > rankAbs);
if r == 0
    error('icaFit:Rank', 'The fit sample has no variance above rounding: there is nothing to fit.');
end
k = r;
if ~isnan(opts.NumComponents)
    k = opts.NumComponents;
    if k > r
        error('icaFit:NumComponents', ['NumComponents (%d) is above the numerical rank of the ' ...
            'fit sample (%d of %d channels): a null direction cannot be unmixed.'], k, r, nCh);
    end
end
C = coeff(:, 1:k);                    % [nCh x k], orthonormal columns
Z = Xf * C;                           % [nFit x k]
sd = sqrt(mean(Z.^2, 1));             % [1 x k]
Z = Z ./ sd;                          % covariance (1/nFit) exactly I
Wh = (C ./ sd).';                     % [k x nCh]: Z = Xf * Wh'

% 3. Rotate.
switch opts.Method
    case "picard"
        [W, conv, iters, solver, device] = rotatePicard(Z, maxIter, tol, opts.ProgressFcn, device, opts.KeepUnconverged);
    case "rica"
        [W, conv, iters, solver] = rotateRica(Z, maxIter, tol, opts.ProgressFcn, opts.KeepUnconverged);
end
clear Z

% 4. Unmixing and mixing.
U = W * Wh;                           % [k x nCh]
A = pinv(U);                          % [nCh x k]
S = Xf * U.';                         % [nFit x k], centered

% 5. Order by variance explained, then the sign of the largest weight.
varS = mean(S.^2, 1);                 % [1 x k]
share = sum(A.^2, 1) .* varS / totVar;
[~, ord] = sort(share, 'descend');    % stable: ties keep their order
U = U(ord, :);
A = A(:, ord);
S = S(:, ord);
[~, im] = max(abs(A), [], 1);
sg = sign(A(sub2ind(size(A), im, 1:k)));
sg(sg == 0) = 1;
A = A .* sg;
U = U .* sg.';
S = S .* sg;
varS = varS(ord);

% Measures.
if ~isempty(opts.ProgressFcn)
    opts.ProgressFcn(1, "ICA: measuring the components");
end
m = struct();
m.varShare = (sum(A.^2, 1) .* varS / totVar).';
m.breadth = (sum(A.^2, 1).^2 ./ (nCh * sum(A.^4, 1))).';
m.kurtosis = kurtosis(S).';
car = mean(Xf, 2);
if sqrt(mean(car.^2)) > rankAbs
    m.carCorr = corr(S, car);
else
    m.carCorr = NaN(k, 1);            % no common average to correlate with
end
clear Xf
[m.lineRatio, m.artifactRatio, m.spikeBand] = segmentMeasures(X, mu, U, excl, segLen, opts.Fs, opts.LineHz);
channelShare = A.^2 .* varS ./ varCh.';

options = struct('Method', opts.Method, 'NumComponents', opts.NumComponents, ...
    'SegmentSamples', opts.SegmentSamples, 'LineHz', opts.LineHz, 'MaxIterations', maxIter, ...
    'Tolerance', tol, 'Device', device, 'RankTolerance', rankTol, 'nExcluded', nnz(excl), 'Solver', solver);
model = struct('schema', 1, 'method', opts.Method, 'options', options, 'Fs', opts.Fs, ...
    'nSamples', nFit, 'nChannels', nCh, 'nComponents', k, 'rank', r, 'mean', mu, ...
    'U', U, 'A', A, 'converged', conv.message == "", 'iterations', iters, 'convergence', conv, ...
    'measures', m, 'channelShare', channelShare);
end


function checkOptions(opts, nCh)
%checkOptions  Required options and ranges.
bad = @(id, varargin) error(['icaFit:' id], varargin{:});
if ~(isfinite(opts.Fs) && opts.Fs > 0)
    bad('Fs', 'Fs (the sample rate, Hz) is required and must be finite and positive.');
end
if ~ismember(opts.Method, ["picard" "rica"])
    bad('Method', 'Method must be "picard" or "rica", not "%s".', opts.Method);
end
n = opts.NumComponents;
if ~(isnan(n) || (n >= 1 && n <= nCh && n == round(n)))
    bad('NumComponents', 'NumComponents must be NaN (the numerical rank) or an integer from 1 to %d (the channels).', nCh);
end
s = opts.SegmentSamples;
if ~(isnan(s) || (s >= 1 && s == round(s) && isfinite(s)))
    bad('SegmentSamples', 'SegmentSamples must be NaN (one segment) or a positive integer.');
end
if ~(isnan(opts.LineHz) || (opts.LineHz >= 0 && isfinite(opts.LineHz)))
    bad('LineHz', 'LineHz must be NaN or 0 (no line ratio), or a positive frequency (Hz).');
end
it = opts.MaxIterations;
if ~(isnan(it) || (it >= 1 && it == round(it) && isfinite(it)))
    bad('MaxIterations', 'MaxIterations must be NaN (the method''s default) or a positive integer.');
end
if ~(isnan(opts.Tolerance) || (opts.Tolerance > 0 && isfinite(opts.Tolerance)))
    bad('Tolerance', 'Tolerance must be NaN (the method''s default) or finite and positive.');
end
if ~ismember(opts.Device, ["cpu" "gpu"])
    bad('Device', 'Device must be "cpu" or "gpu", not "%s".', opts.Device);
end
end


function excl = excludedRows(e, nS)
%excludedRows  The Exclude option as a logical column of nS rows ([] = none).
if isempty(e)
    excl = false(nS, 1);
    return
end
ok = (islogical(e) || (isnumeric(e) && all(e(:) == 0 | e(:) == 1))) && isvector(e) && numel(e) == nS;
if ~ok
    error('icaFit:Exclude', 'Exclude must be a logical vector with one value per row of X (%d), not %s %s.', ...
        nS, mat2str(size(e)), class(e));
end
excl = logical(e(:));
end


function L = segmentLength(s, nS)
%segmentLength  The rows per segment (all rows when SegmentSamples is NaN).
if isnan(s)
    L = nS;
    return
end
if mod(nS, s) ~= 0
    error('icaFit:SegmentSamples', ['X''s rows (%d) must be whole segments of SegmentSamples ' ...
        '(%d) rows each.'], nS, s);
end
L = s;
end


function [maxIter, tol] = solverLimits(opts)
%solverLimits  MaxIterations and Tolerance, the method's defaults (icaSolverDefaults) for NaN.
def = icaSolverDefaults(opts.Method);
maxIter = opts.MaxIterations;
if isnan(maxIter); maxIter = def.MaxIterations; end
tol = opts.Tolerance;
if isnan(tol); tol = def.Tolerance; end
end


function requireMethod(method)
%requireMethod  Error naming what to install when the method's code is missing.
if method == "picard" && ~usePicard()
    error('icaFit:NoPicard', ['Method "picard" needs Picard''s MATLAB code (picard.m), which is not on ' ...
        'the path and was not found in toolboxes/picard_matlab (bundled with this repository; was the folder removed?), ' ...
        'PICARD_DIR or a checkout beside this one. Restore the folder, put picard.m''s folder on the path, ' ...
        'or set the environment variable PICARD_DIR to it. Or use Method "rica".']);
end
if method == "rica" && ~(any(exist('rica', 'file') == [2 6]) && license('test', 'Statistics_Toolbox'))
    error('icaFit:NoRica', ['Method "rica" needs the Statistics and Machine Learning Toolbox (rica, ' ...
        'R2017a or later). Install it, or use Method "picard".']);
end
end


function device = fitDevice(device, method)
%fitDevice  Where the rotation runs: DEVICE, but the CPU for rica (it takes
%   no gpuArray), and the CPU, with the warning icaFit:NoGPU, when MATLAB
%   finds no GPU it can use (canUseGPU: the Parallel Computing Toolbox, its
%   license and a supported GPU).
if device == "cpu" || method == "rica"
    device = "cpu";
    return
end
if ~canUseGPU()
    warning('icaFit:NoGPU', ['Device "gpu": MATLAB finds no GPU it can use here (it needs the Parallel ' ...
        'Computing Toolbox and a supported NVIDIA GPU), so the ICA fit runs on the CPU%s.'], deviceWhere());
    device = "cpu";
end
end


function [W, conv, iters, solver, device] = rotatePicard(Z, maxIter, tol, progressFcn, device, keep)
%rotatePicard  Picard-O on the whitened sample Z [nFit x k]; W [k x k], S = Z * W'.
%   What picard(Z', 'mode', 'ortho', 'whiten', false, 'w_init', eye(k),
%   'maxiter', maxIter, 'tol', tol) does, step for step: no centering
%   (picard's default), eye(k) * Z' (= Z'), picardo with picard's defaults
%   m 7, lambda_min 0.01, ls_tries 10, and W = W_algo * eye * eye. It runs
%   picardoProgress, picardo with a call at each iteration, so as to call
%   PROGRESSFCN(FRACTION, MESSAGE) (see icaFit's help). DEVICE "gpu" gives
%   picardoProgress Z' as a gpuArray; a parallel:gpu error during that fit
%   (the GPU's memory running out, the device lost) is the warning
%   icaFit:GPUFailed and the fit is run again on the CPU, from the start.
%   Any other error, a ProgressFcn's stop among them, is thrown. DEVICE out
%   is where the fit ran. A fit whose gradient is not below TOL is
%   notConverged's: the error, or with KEEP the warning and W as it is.
solver = struct('function', "picard", 'mode', "ortho", 'whiten', false, 'w_init', "eye", ...
    'maxiter', maxIter, 'tol', tol);
first = NaN;    % the first iteration's gradient
best = Inf;     % the smallest so far (kept over a fall-back: the fraction never goes back)
iterFcn = [];
if ~isempty(progressFcn)
    iterFcn = @iteration;
end
Y = [];
if device == "gpu"
    try
        [Y, W] = picardoProgress(gpuArray(Z.'), 7, maxIter, tol, 0.01, 10, iterFcn);
    catch ME
        if ~startsWith(string(ME.identifier), "parallel:gpu")
            rethrow(ME);
        end
        warning('icaFit:GPUFailed', 'The ICA fit on the GPU failed (%s); it runs again on the CPU.', ME.message);
        device = "cpu";
    end
end
if device == "cpu"
    [Y, W] = picardoProgress(Z.', 7, maxIter, tol, 0.01, 10, iterFcn);
end
g = picardGradient(Y);
Y = []; %#ok<NASGU> frees the sources (on the GPU too)
conv = struct('criterion', "max |projected relative gradient| of Picard-O (tanh score)", ...
    'value', g, 'threshold', tol, 'message', "");
iters = NaN;
if ~(g < tol)
    conv.message = string(sprintf(['Picard did not converge in %d iterations: the largest projected ' ...
        'gradient is %.3g, above Tolerance %.3g.'], maxIter, g, tol));
    notConverged(conv.message, sprintf('Raise Tolerance or MaxIterations%s, or fit on more samples.', ...
        limitsWhere()), keep);
end

    function iteration(n, gn)
        %iteration  PROGRESSFCN at Picard's iteration N, of gradient GN.
        if isnan(first); first = gn; end
        best = min(best, gn);
        f = 1;
        if first > tol && best > tol
            f = min(max(log(first / best) / log(first / tol), 0), 1);
        end
        on = "";
        if device == "gpu"; on = " on the GPU"; end
        progressFcn(f, sprintf("ICA: fitting (picard%s), iteration %d (at most %d), gradient %.2g (done below %.2g)", ...
            on, n, maxIter, gn, tol));
    end
end


function gmax = picardGradient(Y)
%picardGradient  max |G| of picardo.m's stopping test, from its sources Y [k x T] (on the host or a gpuArray).
T = size(Y, 2);
psiY = tanh(Y);
psidY_mean = -mean(psiY.^2, 2) + 1;
g = (psiY * Y') / T;
K = psidY_mean - diag(g);
signs = sign(K);
g = diag(signs) * g;
G = (g - g') / 2;
gmax = max(max(abs(G)));
if isa(gmax, 'gpuArray')
    gmax = gather(gmax);
end
end


function [W, conv, iters, solver] = rotateRica(Z, maxIter, tol, progressFcn, keep)
%rotateRica  rica on the whitened sample Z [nFit x k], sign-adaptive, made
%   orthonormal; W [k x k], S = Z * W'. PROGRESSFCN(FRACTION, MESSAGE)
%   before each fit (rica has no hook within one). A fit that did not
%   converge, or signs that did not settle, are notConverged's: the error
%   at once, or with KEEP noted (the first fit's reason, then the signs')
%   while the fits go on from the weights reached, and the warning at the
%   end. Singular weights are an error either way.
k = size(Z, 2);
lambda = 10;
sigma = ones(k, 1);
Wt = eye(k);                          % TransformWeights [k x k]: features = Z * Wt
iters = 0;
perFit = 0;                           % the most iterations of one fit
rounds = 0;
settled = false;
why = strings(1, 0);                  % why the fit did not converge (KEEP)
while ~settled && rounds < 5
    rounds = rounds + 1;
    if ~isempty(progressFcn)
        progressFcn(1 - 2^-(rounds - 1), sprintf("ICA: fitting (rica), fit %d (at most 5, until the " + ...
            "sub-Gaussian components settle; no progress shown within a fit)", rounds));
    end
    args = {'IterationLimit', maxIter, 'GradientTolerance', tol, 'Lambda', lambda, ...
        'Standardize', false, 'ContrastFcn', 'logcosh', 'InitialTransformWeights', Wt, ...
        'VerbosityLevel', 0};
    if any(sigma < 0)
        args = [args, {'NonGaussianityIndicator', sigma}]; %#ok<AGROW>
    end
    lastwarn('');
    mdl = rica(Z, k, args{:});
    [wmsg, wid] = lastwarn;
    [n, hitLimit] = ricaIterations(mdl, maxIter);
    iters = iters + n;
    perFit = max(perFit, n);
    if (hitLimit || contains(lower(string(wmsg) + " " + string(wid)), ["converge" "iteration"])) && isempty(why)
        what = string(sprintf('rica did not converge in %d iterations (fit %d)%s.', maxIter, rounds, warnText(wmsg)));
        if ~keep
            notConverged(what, sprintf(['Raise Tolerance (now %.3g) or MaxIterations (now %d)%s, or fit on ' ...
                'more samples.'], tol, maxIter, limitsWhere()), false);
        end
        why(end + 1) = what; %#ok<AGROW> the first fit that did not converge; the fits go on from its weights
    end
    Wt = ricaWeights(mdl, Z, k);
    newSigma = ones(k, 1);
    newSigma(kurtosis(Z * Wt).' < 3) = -1;   % sub-Gaussian features
    settled = isequal(newSigma, sigma);
    sigma = newSigma;
end
if ~settled
    what = string(sprintf('rica did not settle which components are sub-Gaussian in %d fits.', rounds));
    if ~keep
        notConverged(what, 'Use Method "picard".', false);
    end
    why(end + 1) = what;
end
R = Wt.';                             % [k x k]: S = Z * R'
[u, sv, v] = svd(R);
if ~(min(diag(sv)) > 1e-8 * max(diag(sv)))
    error('icaFit:NotConverged', 'rica''s weights are singular: two features learned the same direction.');
end
W = u * v';                           % the nearest orthonormal matrix (polar factor)
conv = struct('criterion', "rica: no convergence warning, fewer than MaxIterations iterations in each fit", ...
    'value', perFit, 'threshold', maxIter, 'message', "");
if ~isempty(why)
    conv.message = strjoin(why, " ");
    notConverged(conv.message, '', true);   % KEEP: the warning, the model kept
end
if perFit == 0; conv.value = NaN; end   % FitInfo had no iteration count
if iters == 0; iters = NaN; end      % FitInfo had no iteration count
solver = struct('function', "rica", 'ContrastFcn', "logcosh", 'Lambda', lambda, 'Standardize', false, ...
    'InitialTransformWeights', "eye", 'IterationLimit', maxIter, 'GradientTolerance', tol, ...
    'NonGaussianityIndicator', sigma.', 'fits', rounds, 'orthonormalized', true);
end


function Wt = ricaWeights(mdl, Z, k)
%ricaWeights  rica's TransformWeights [k x k] as features = Z * Wt, checked
%   against its own transform on a few rows: a square matrix does not tell
%   its orientation, so one that maps Z the other way round is transposed,
%   and anything else is an error rather than a silent wrong rotation.
Wt = double(mdl.TransformWeights);
if ~isequal(size(Wt), [k k]) || ~all(isfinite(Wt), 'all')
    error('icaFit:Rica', 'rica returned TransformWeights of size %s (expected %d x %d), or not finite.', ...
        mat2str(size(Wt)), k, k);
end
rows = Z(1:min(size(Z, 1), 1000), :);
F = double(transform(mdl, rows));
scale = max(abs(F), [], 'all') + realmin;
if max(abs(F - rows * Wt), [], 'all') <= 1e-8 * scale
    return
end
if max(abs(F - rows * Wt.'), [], 'all') <= 1e-8 * scale
    Wt = Wt.';
    return
end
error('icaFit:Rica', ['rica''s transform is not Z * TransformWeights in either orientation: ' ...
    'its model cannot be read as a rotation here.']);
end


function [n, hitLimit] = ricaIterations(mdl, maxIter)
%ricaIterations  The iterations rica reports in FitInfo (0 when it reports
%   none), and whether they reached the limit. Read defensively: FitInfo
%   may be a struct or a table, and may lack an iteration count.
n = 0;
hitLimit = false;
fi = [];
if isprop(mdl, 'FitInfo')
    fi = mdl.FitInfo;
end
if isstruct(fi)
    names = fieldnames(fi);
elseif istable(fi)
    names = fi.Properties.VariableNames;
else
    return
end
hit = find(strcmpi(names, 'Iteration') | strcmpi(names, 'Iterations'), 1);
if isempty(hit)
    return
end
v = fi.(names{hit});
if isnumeric(v) && ~isempty(v)
    n = max(double(v(:)));
    hitLimit = n >= maxIter;
end
end


function t = warnText(msg)
%warnText  ": <message>" for a warning raised during the fit (its last period left off), else "".
t = '';
if ~isempty(msg)
    t = [': ' regexprep(strtrim(char(msg)), '\.$', '')];
end
end


function t = limitsWhere()
%limitsWhere  Where the pipeline sets Tolerance and MaxIterations, for the NotConverged messages.
t = [' (in the pipeline: ICA.Tolerance and ICA.MaxIterations, Convergence tolerance and Max ' ...
    'iterations on the app''s ICA tab)'];
end


function notConverged(what, remedy, keep)
%notConverged  A fit that did not converge, WHAT saying why: the error
%   icaFit:NotConverged, WHAT then REMEDY and how to keep such a fit; or,
%   with KEEP, the warning of that id, and the caller keeps the model.
if keep
    warning('icaFit:NotConverged', ['%s The model is kept as the fit left it (KeepUnconverged): its ' ...
        'components may not be fully separated.'], what);
    return
end
error('icaFit:NotConverged', ['%s %s To keep such a fit as it is, set KeepUnconverged true (in the ' ...
    'pipeline: ICA.KeepUnconverged, "Keep a fit that did not converge" on the app''s ICA tab).'], what, remedy);
end


function t = deviceWhere()
%deviceWhere  Where the pipeline sets Device, for the warnings.
t = ' (in the pipeline: ICA.Device, "Fit on" on the app''s ICA tab)';
end


function [lineRatio, artifactRatio, spikeBand] = segmentMeasures(X, mu, U, excl, segLen, Fs, lineHz)
%segmentMeasures  lineRatio (spectra within segments, averaged),
%   artifactRatio (energy in the Exclude rows) and spikeBand (the share of
%   the spectrum's power between 300 Hz and min(6000, Fs/2) Hz, DC bin left
%   out, by bandpower: a component with most of its power there, on few
%   channels, may be a neuron rather than noise; NaN when Fs/2 is not above
%   300 Hz or there is no spectrum), from every row of X, one segment at a
%   time. One pwelch per segment serves lineRatio and spikeBand.
[nS, ~] = size(X);
k = size(U, 1);
doLine = isfinite(lineHz) && lineHz > 0;
L = min(round(Fs), segLen);
doSpec = L >= 8 && (doLine || Fs / 2 > 300);
nSeg = nS / segLen;
Pxx = 0;
eIn = zeros(1, k);
eAll = zeros(1, k);
for g = 1:nSeg
    rows = (g - 1) * segLen + (1:segLen);
    Sg = (double(X(rows, :)) - mu) * U.';     % [segLen x k]
    eAll = eAll + sum(Sg.^2, 1);
    ex = excl(rows);
    if any(ex)
        eIn = eIn + sum(Sg(ex, :).^2, 1);
    end
    if doSpec
        [p, f] = pwelch(Sg, hann(L, 'periodic'), floor(L / 2), L, Fs);
        Pxx = Pxx + p;
    end
end
artifactRatio = NaN(k, 1);
if any(excl)
    artifactRatio = ((eIn ./ eAll) / (nnz(excl) / nS)).';
end
lineRatio = NaN(k, 1);
spikeBand = NaN(k, 1);
if ~doSpec
    return
end
Pxx = Pxx / nSeg;
spikeBand = bandShare(Pxx, f, 300, min(6000, Fs / 2));
if ~doLine
    return
end
df = f(2) - f(1);
nb = min(10, floor(lineHz / (2 * df)));
if nb < 4
    return
end
num = zeros(1, k);
den = zeros(1, k);
used = 0;
for h = 1:floor((Fs / 2) / lineHz)
    b = round(h * lineHz / df) + 1;           % f(b) is the bin nearest h * LineHz
    if b + nb > numel(f)
        break
    end
    num = num + max(Pxx(b - 1:b + 1, :), [], 1);
    den = den + mean(Pxx([b - nb:b - 3, b + 3:b + nb], :), 1);
    used = used + 1;
end
if used > 0
    lineRatio = (num ./ den).';
end
end


function share = bandShare(Pxx, f, lo, hi)
%bandShare  The share of each column of the spectrum PXX [nf x k] (at the
%   frequencies F) between LO and HI Hz, over all of it but the DC bin: 0 to
%   1, NaN where there is no power. HI is cut to the last frequency of F
%   (Fs/2 is not a bin when the spectrum's length is odd); NaN for all when
%   the band then holds fewer than two bins.
k = size(Pxx, 2);
share = NaN(k, 1);
hi = min(hi, f(end));
if nnz(f >= lo & f <= hi) < 2
    return
end
inBand = bandpower(Pxx, f, [lo hi], 'psd');
total = bandpower(Pxx, f, [f(2) f(end)], 'psd');
share = (inBand ./ total).';
share(share > 1) = 1;                         % rounding of the two sums (NaN stays NaN)
share(share < 0) = 0;
end
