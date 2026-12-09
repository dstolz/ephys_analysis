function tf = icaModelUsable(st, c)
%icaModelUsable  Whether an ICA model held or cached may serve the ICA options C, by how its fit ended.
%   TF = icaModelUsable(ST, C), ST an ICA state (prepareICA's, or a struct
%   with its fields converged and options.MaxIterations), C the ICA
%   options (ArtifactConfig.ICA, normalized): true for a model whose fit
%   converged (converged true, or no such field: a model saved before it
%   existed, or given to prepareICA without it). A model whose fit did not
%   converge (kept under KeepUnconverged, icaFit) only while
%   C.KeepUnconverged is on and C's iteration limit (MaxIterations, the
%   method's own for NaN: icaSolverDefaults) is the one it was fitted
%   under: such a fit stopped at the limit, so another limit fits another
%   model (it may converge), and with KeepUnconverged off the model is not
%   to be used. A model this refuses is fitted again (prepareICA); one
%   that is used keeps its key and the choice made on it. The fingerprint
%   (icaFingerprint) has neither option: a model that converged is the
%   same under any of them.
%
%   See also icaStateAtHand, EphysDataset.prepareICA, EphysDataset.icaProblems, icaFit.

tf = true;
if ~(isstruct(st) && isscalar(st) && isfield(st, 'converged')) || isempty(st.converged) ...
        || logical(st.converged(1))
    return
end
tf = false;
if ~isequal(c.KeepUnconverged, true)
    return
end
limit = c.MaxIterations;
if isnan(limit)
    limit = icaSolverDefaults(string(c.Method)).MaxIterations;
end
fitted = NaN;
if isfield(st, 'options') && isstruct(st.options) && isfield(st.options, 'MaxIterations') ...
        && isnumeric(st.options.MaxIterations) && isscalar(st.options.MaxIterations)
    fitted = double(st.options.MaxIterations);
end
tf = fitted == limit;
end
