function [k, why] = icaSpikeLike(model, opts)
%icaSpikeLike  The ICA components that look like a neuron rather than shared noise.
%   [K, WHY] = icaSpikeLike(MODEL, Breadth=, SpikeBand=) looks at the
%   measures icaFit put in MODEL.measures and returns the components on few
%   channels with most of their power in the spike band: K, their numbers (a
%   sorted row vector, zeros(1, 0) when none), and WHY, a string per
%   component of K ([1 x numel(K)]) with the two measures. Removing such a
%   component from the recording would take a unit's spikes out with it, so
%   this is a list to keep out of the removal, or to look at, not a rule for
%   icaSuggest (which is unchanged).
%
%   A component is spike-like when
%       measures.breadth   <= Breadth     (few channels: 1 / nChan when one
%                                          channel holds it all, 1 when every
%                                          channel weighs the same; a neuron
%                                          seen on 4 channels of 16 is 0.25)
%       measures.spikeBand >= SpikeBand   (the share of its power between
%                                          300 Hz and min(6000, Fs/2) Hz)
%   A model without measures.spikeBand (fitted before it was added), or a
%   component whose spikeBand or breadth is NaN, flags nothing.
%
%   Options
%     Breadth    (default 0.25): the most breadth a spike-like component has;
%                0.25 is a neuron on up to a quarter of the channels.
%     SpikeBand  (default 0.5): the least share of power in the spike band.
%
%   Example
%       model = icaFit(X, Fs=30000);
%       [k, why] = icaSpikeLike(model);          % which look like neurons
%       drop = setdiff(icaSuggest(model, rules), k);   % keep them out of the removal
%
%   Errors: icaSpikeLike:Model (MODEL is not an icaFit model with
%   measures.breadth), icaSpikeLike:Options (a threshold that is NaN).
%
%   See also icaFit, icaSuggest, icaProjection.

arguments
    model (1,1) struct
    opts.Breadth (1,1) double = 0.25
    opts.SpikeBand (1,1) double = 0.5
end

if isnan(opts.Breadth) || isnan(opts.SpikeBand)
    error('icaSpikeLike:Options', 'Breadth and SpikeBand must be numbers, not NaN.');
end
if ~(isfield(model, 'measures') && isstruct(model.measures) && isscalar(model.measures) ...
        && isfield(model.measures, 'breadth') && isnumeric(model.measures.breadth))
    error('icaSpikeLike:Model', 'MODEL must hold icaFit''s measures (measures.breadth).');
end
m = model.measures;
n = numel(m.breadth);
k = zeros(1, 0);
why = strings(1, 0);
if ~isfield(m, 'spikeBand') || ~isnumeric(m.spikeBand) || numel(m.spikeBand) ~= n
    return                                % fitted before spikeBand: nothing to go by
end
b = double(m.breadth(:));
s = double(m.spikeBand(:));
k = reshape(find(b <= opts.Breadth & s >= opts.SpikeBand), 1, []);   % NaN compares false
why = strings(1, numel(k));
for j = 1:numel(k)
    why(j) = sprintf("local (breadth %.2f) and %.0f%% of its power in the spike band", b(k(j)), 100 * s(k(j)));
end
end
