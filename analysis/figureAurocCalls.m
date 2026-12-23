function A = figureAurocCalls(F)
%figureAurocCalls  The auROC result of a computed figure, for its caption: how it was made and the calls.
%   A = figureAurocCalls(F) takes F from figureCompute (one observation of
%   a figure) and returns the first auROC result its panels hold (a PSTH or
%   a heat map of spikes with the baseline Mode "auroc": a layer's
%   R.auroc, spikePSTH's), as a struct with fields method, windows,
%   baseline ([b0 b1] s), modulationWindow, cutoff, cutoffValue, settings
%   (the Auroc settings), labels (the trial groups', a column), nIncrease
%   and nDecrease (per group), nUnits (the units tested) and pool (which
%   units those are, as text: "unit 12" for the observed unit, "channel 7"
%   for the units on the observed channel, "fixed 2.1" for those a fixed
%   layer names, the same on every page), or [] when no panel holds one.
%   The run collects one per observation and figureCaption (Auroc=) sums
%   their calls, each pool's units once.
%
%   See also figureCaption, spikePSTH, aurocCall, EphysAnalysisRunner.runDataset.

A = [];
if ~isstruct(F) || ~isfield(F, 'panels'); return; end
for k = 1:numel(F.panels)
    L = F.panels(k).layers;
    for j = 1:numel(L)
        R = L(j).R;
        if ~isstruct(R) || ~isscalar(R) || ~isfield(R, 'auroc') || ~isstruct(R.auroc) || isempty(R.auroc); continue; end
        a = R.auroc;
        labels = "all";
        if isfield(R, 'groups') && istable(R.groups) && ismember('label', R.groups.Properties.VariableNames)
            labels = string(R.groups.label(:));
        end
        A = struct('method', string(a.method), 'windows', string(a.windows), 'baseline', a.baseline, ...
            'modulationWindow', a.modulationWindow, 'cutoff', string(a.cutoff), 'cutoffValue', a.cutoffValue, ...
            'settings', a.settings, 'labels', labels, 'nIncrease', a.nIncrease(:), 'nDecrease', a.nDecrease(:), ...
            'nUnits', a.nUnits, 'pool', poolOf(F, L(j), k, j));
        return
    end
end
end


function s = poolOf(F, lay, k, j)
%poolOf  Which units layer LAY (layer J of panel K) tested: two observations with one pool tested the same units (figureLayerItems).
s = "fixed " + k + "." + j;
if ~isfield(lay, 'binding') || string(lay.binding) ~= "observation" || ~ismember(string(lay.source), EphysAnalysisConfig.SpikeSources)
    return
end
obs = F.observation;
if obs.kind == "unit" && string(lay.source) == string(F.spec.observe.data)
    s = "unit " + obs.unitId;
else
    s = "channel " + obs.channel;
end
end
