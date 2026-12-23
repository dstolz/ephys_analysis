function [held, stop] = rasterEpochs(R, u)
%rasterEpochs  The epochs a raster unit was recorded in, and when each epoch's rows are masked.
%   [HELD, STOP] = rasterEpochs(R, U) for unit U of R.raster (a spikePSTH
%   result, or one merged across sessions by combineSessions):
%     HELD  [nEpochs x 1] logical, a row of R.epochGroup each: true where
%           the unit can have spikes. All of them for one dataset's
%           result; in a merged one, whose epochs are every session's, only
%           those of the sessions that have a unit on the tile
%           (R.tiles.units, R.epochs.session)
%     STOP  [nEpochs x 1] s from the epoch's event: its rows are masked from
%           here on (MaskAfterStop, R.epochStop); Inf where nothing inside
%           the raster's span is
%
%   See also firstSpikeLatency, responseOnset, figureLatencies, spikePSTH,
%   combineSessions.
nE = numel(R.epochGroup);
held = true(nE, 1);
if isfield(R, 'tiles') && isstruct(R.tiles) && isfield(R.tiles, 'units') && size(R.tiles.units, 1) == numel(R.raster) ...
        && isfield(R, 'epochs') && istable(R.epochs) && height(R.epochs) == nE ...
        && ismember('session', R.epochs.Properties.VariableNames)
    has = ~cellfun(@isempty, R.tiles.units(u, :));   % [1 x nSessions]
    held = reshape(has(R.epochs.session), [], 1);
end
stop = Inf(nE, 1);
if isfield(R, 'params') && isstruct(R.params) && isfield(R.params, 'MaskAfterStop') && R.params.MaskAfterStop ...
        && isfield(R, 'epochStop') && numel(R.epochStop) == nE
    s = double(R.epochStop(:));
    in = isfinite(s) & s < R.edges(end) - 1e-9;
    stop(in) = s(in);
end
end
