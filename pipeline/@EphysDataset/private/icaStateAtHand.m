function [st, loaded] = icaStateAtHand(obj, c, useCache)
%icaStateAtHand  Dataset DS's ICA state, held or cached, without fitting.
%   [ST, LOADED] = icaStateAtHand(DS, C, USECACHE), C the ICA options
%   (ArtifactConfig.ICA, normalized): DS.ICAState when its inputs are
%   those C and DS give now (icaFingerprint); else, with USECACHE, the
%   state in <outputFolder>/<Name>_ica.mat when its fingerprint is theirs
%   (LOADED true: the caller, a method, keeps it in DS.ICAState, which
%   only methods may set); else []. A model whose fit did not converge
%   counts only while C keeps it (icaModelUsable: KeepUnconverged on, the
%   same MaxIterations). Nothing is fitted and the choice (ICARemove) is
%   not touched: prepareICA settles it.
%
%   See also EphysDataset.prepareICA, EphysDataset.icaProblems, icaFingerprint, icaModelUsable.

st = [];
loaded = false;
inputs = icaFingerprint(obj, c);
h = obj.ICAState;
if isstruct(h) && isscalar(h) && isfield(h, 'inputs') && isfield(h, 'key') && string(h.inputs) == inputs ...
        && icaModelUsable(h, c)
    st = h;
    return
end
if ~useCache
    return
end
cacheFile = fullfile(obj.outputFolder(), obj.Name + "_ica.mat");
if ~isfile(cacheFile)
    return
end
[~, ~, fp] = icaFingerprint(obj, c, true);
try
    C = load(cacheFile, 'icaState');
    if isfield(C, 'icaState') && isstruct(C.icaState) && isscalar(C.icaState) ...
            && all(isfield(C.icaState, {'fingerprint', 'inputs', 'key', 'U', 'A', 'channels'})) ...
            && string(C.icaState.fingerprint) == fp && icaModelUsable(C.icaState, c)
        st = C.icaState;
        loaded = true;
        fprintf('ICA of %s: model from %s.\n', obj.Name, cacheFile);
    end
catch
end
end
