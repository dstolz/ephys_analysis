function [P, UR, AR] = icaProjection(model, remove)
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
%   on it). Anything else is error icaProjection:Remove.
%
%   See also icaFit, icaSuggest, EphysDataset.applyICA.

arguments
    model (1,1) struct
    remove {mustBeNumeric, mustBeReal} = zeros(1, 0)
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
P = eye(nChan) - AR * UR;
end
