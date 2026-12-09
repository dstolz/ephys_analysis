function [P, UR, AR, T] = icaProjection(model, remove, opts)
%icaProjection  The [nChan x nChan] matrix that takes chosen ICA components out of the fitted channels.
%   [P, UR, AR] = icaProjection(MODEL, REMOVE) gives, for the model icaFit
%   returned (or any struct with its U [nComp x nChan] and A [nChan x
%   nComp], such as EphysDataset's ICAState) and the component numbers
%   REMOVE:
%       UR = U(REMOVE, :)          [r x nChan], the removed components' unmixing rows
%       AR = A(:, REMOVE)          [nChan x r], their mixing columns
%       P  = I - AR * UR           [nChan x nChan]
%   Data whose rows are samples of the fitted channels lose those
%   components' share with
%       Y = X * P'    or, the same,    Y = X - (X * UR') * AR'
%   No mean is subtracted: P is linear and memoryless, so a row of Y
%   depends on that row of X only. P is a projection (P * P = P, since
%   U * A = I): applying it twice changes nothing more. It leaves what the
%   model did not fit (a null direction of a rank-deficient sample, which
%   U maps to 0) as it is, and with REMOVE empty it is the identity
%   exactly (UR [0 x nChan], AR [nChan x 0]).
%
%   [P, UR, AR, T] = icaProjection(MODEL, REMOVE, TaperUm=SIGMA,
%   Positions=XY) tapers each removed component with distance from its
%   peak site: XY [nChan x 2] holds each fitted channel's site (x, y, in
%   micrometers; NaN for a channel off the probe), and component j, whose
%   largest |A(i, j)| is on channel p, is taken out of channel i at
%       T(i, j) = exp(-d(i, p)^2 / (2 * SIGMA^2))     (d: the distance in um)
%   of its fitted share: AR(:, j) = A(:, REMOVE(j)) .* T(:, j), so channel p
%   loses all of it, a channel SIGMA away 61%, 2 SIGMA 14%, 3 SIGMA 1%. UR is
%   not tapered: the component's time course is the model's. A channel
%   without a position keeps its whole share (T = 1), and so does every
%   channel of a component whose peak channel has none. SIGMA 0 (the
%   default) is no taper (T all 1); then XY may be omitted. A tapered P is
%   no longer a projection: applying it twice takes out more. T [nChan x r]
%   is returned either way (all 1 without a taper).
%
%   Exactness across chunks: X * P' is a BLAS product, whose rounding for
%   a row can depend on the rows multiplied with it (a 1-row product takes
%   another kernel; about 1e-15 relative in our prototype). To get a row
%   bit for bit the same however the rows are cut, take the products
%   column by column in a fixed order, element-wise, as
%   EphysDataset.applyICA does:
%       S = 0;  for j = 1:nChan, S = S + X(:, j) .* UR(:, j).'; end
%       for i = 1:r, X = X - S(:, i) .* AR(:, i).'; end
%
%   REMOVE: component numbers, integers from 1 to the model's nComponents,
%   without repeats, in any order (UR and AR follow it; P does not depend
%   on it). Anything else is error icaProjection:Remove. A TaperUm that is
%   not finite and 0 or more, or Positions not [nChan x 2] while TaperUm
%   is above 0, is error icaProjection:Taper.
%
%   See also icaFit, icaSuggest, EphysDataset.applyICA.

arguments
    model (1,1) struct
    remove {mustBeNumeric, mustBeReal} = zeros(1, 0)
    opts.TaperUm (1,1) double = 0
    opts.Positions = []
end

if ~all(isfield(model, {'U', 'A'})) || size(model.U, 1) ~= size(model.A, 2) ...
        || size(model.U, 2) ~= size(model.A, 1)
    error('icaProjection:Model', ['MODEL must hold U [nComp x nChan] and A [nChan x nComp] ' ...
        '(icaFit''s model).']);
end
[nComp, nChan] = size(model.U);
remove = double(remove(:).');
ok = all(isfinite(remove)) && all(remove == round(remove)) && all(remove >= 1 & remove <= nComp) ...
    && numel(unique(remove)) == numel(remove);
if ~ok
    error('icaProjection:Remove', ['REMOVE must be distinct component numbers from 1 to %d ' ...
        '(the model''s components), not %s.'], nComp, mat2str(remove));
end
UR = double(model.U(remove, :));
AR = double(model.A(:, remove));
if isempty(remove)
    UR = zeros(0, nChan);
    AR = zeros(nChan, 0);
end
T = taperWeights(AR, opts.TaperUm, opts.Positions);
if opts.TaperUm > 0
    AR = AR .* T;
end
P = eye(nChan) - AR * UR;
end


function T = taperWeights(AR, sigma, xy)
%taperWeights  The taper of each removed column of AR [nChan x r] by
%   distance from its peak channel (see the help): T [nChan x r], all 1
%   for SIGMA 0.
[nChan, r] = size(AR);
T = ones(nChan, r);
if ~(isnumeric(sigma) && isscalar(sigma) && isfinite(sigma) && sigma >= 0)
    error('icaProjection:Taper', 'TaperUm must be 0 (no taper) or a positive number of micrometers.');
end
if sigma == 0
    return
end
if ~(isnumeric(xy) && isreal(xy) && isequal(size(xy), [nChan 2]))
    error('icaProjection:Taper', ['TaperUm %g needs Positions, the [%d x 2] site positions (x, y in um) ' ...
        'of the fitted channels, not %s.'], sigma, nChan, mat2str(size(xy)));
end
xy = double(xy);
[~, p] = max(abs(AR), [], 1);         % each component's peak channel
for j = 1:r
    d2 = sum((xy - xy(p(j), :)).^2, 2);   % NaN where either site is unknown
    t = exp(-d2 / (2 * sigma^2));
    t(isnan(t)) = 1;                  % no position: the whole share
    T(:, j) = t;
end
end
