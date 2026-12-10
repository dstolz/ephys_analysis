function Y = csdApply(E, POT)
%csdApply  The current source density of potentials, with the estimators csdEstimator made.
%   Y = csdApply(E, POT) applies each column's estimator of E
%   (csdEstimator) to POT, [nSamples x nCols] potentials in uV whose
%   columns are the rows of the channel table E was made for. Y is
%   [nSamples x nPoints] single, uA/mm^3 (positive = source), one column
%   per point of E (E.labels, E.points): Y(:, E.columns(k).points) =
%   POT(:, E.columns(k).cols) * E.columns(k).W.'. The products are taken in
%   double, a block of samples at a time, so a whole session needs memory
%   for Y and one block only. A NaN in a column's channels makes that
%   sample NaN at every point of the column, except in a bad channel
%   (E.columns(k).bad), whose column of W is 0 and which is not read at
%   all. With no column in E, Y is
%   [nSamples x 0].
%
%   Errors: csdApply:Size (POT has fewer columns than E's channels need).
%
%   See also csdEstimator, csdOptions.

arguments
    E (1,1) struct
    POT {mustBeNumeric}
end
nS = size(POT, 1);
nP = numel(E.labels);
Y = zeros(nS, nP, 'single');
block = 2^16;                                % samples per product
for k = 1:numel(E.columns)
    c = E.columns(k);
    if max(c.cols) > size(POT, 2)
        error('csdApply:Size', 'Column %d of the estimator takes POT column %d, but POT has %d columns.', ...
            k, max(c.cols), size(POT, 2));
    end
    use = any(c.W ~= 0, 1);                  % a bad channel's column is 0: never read, so its NaN cannot spread
    Wt = c.W(:, use).';
    cols = c.cols(use);
    for b = 1:block:nS
        r = b:min(nS, b + block - 1);
        Y(r, c.points) = single(double(POT(r, cols)) * Wt);
    end
end
end
