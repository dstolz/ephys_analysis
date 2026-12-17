function [st, loaded] = icaCuratedState(obj, c, useCache)
%icaCuratedState  The ICA model dataset DS's components were chosen on by hand, whatever changed since.
%   [ST, LOADED] = icaCuratedState(DS, C, USECACHE), C the ICA options
%   (ArtifactConfig.ICA, normalized): while the components were chosen by a
%   person (icaChosenByHand), the model they were chosen on, whose key is
%   ICAModelKey: DS.ICAState when it is that model; else, with USECACHE,
%   the model in <outputFolder>/<Name>_ica.mat, or in <Name>_ica_<key>.mat
%   (a model kept when a refit replaced it, prepareICA), when its key is
%   ICAModelKey (LOADED true: the caller, a method, keeps it in
%   DS.ICAState). Its fingerprint is not compared: a model a person chose
%   components on is used as it is, whatever the ICA options, the steps
%   before ICA, the bad channels or the code would fit now. Only an
%   explicit refit (prepareICA's Refresh, the ICA components window's Fit
%   again) or a model given (Model) replaces it. [] when no choice was made
%   by hand, or that model is not at hand, or it no longer fits the
%   recording (a fitted channel past NumChannels, or U and channels that
%   do not agree): prepareICA then goes on as without a lock.
%
%   When LOADED and its fingerprint is not the one C and DS give now, a
%   line says the model is kept though a fit would differ.
%
%   See also icaChosenByHand, icaStateAtHand, EphysDataset.prepareICA.

st = [];
loaded = false;
if ~icaChosenByHand(obj)
    return
end
key = obj.ICAModelKey;
h = obj.ICAState;
if isstruct(h) && isscalar(h) && isfield(h, 'key') && string(h.key) == key && applies(h, obj)
    st = h;
    return
end
if ~useCache
    return
end
base = fullfile(obj.outputFolder(), obj.Name + "_ica");
for f = [base + ".mat", base + "_" + key + ".mat"]
    if ~isfile(f)
        continue
    end
    try
        if ismember('key', who('-file', f))
            S = load(f, 'key');
            k = string(S.key);
        else   % a file written before the key was saved beside the state
            S = load(f, 'icaState');
            k = string(S.icaState.key);
        end
        if k ~= key
            continue
        end
        C = load(f, 'icaState');
        if ~(isfield(C, 'icaState') && applies(C.icaState, obj))
            continue
        end
        st = C.icaState;
        loaded = true;
        note = '';
        if isfield(st, 'inputs') && string(st.inputs) ~= icaFingerprint(obj, c)
            note = [' Its settings, channels or the steps before ICA differ from what a fit would take now; ' ...
                'it is kept because its components were chosen by hand (Fit again in the ICA components ' ...
                'window fits it again).'];
        end
        fprintf('ICA of %s: model %s, on which component(s) %s were chosen by hand, from %s.%s\n', ...
            obj.Name, key, EphysDataset.formatChannelList(obj.ICARemove), f, note);
        return
    catch
    end
end
end


function tf = applies(st, obj)
%applies  Whether the model ST can still be applied to DS's recording: U,
%   A and channels agree, and every fitted channel is one of the recording's.
tf = isstruct(st) && isscalar(st) && all(isfield(st, {'U', 'A', 'channels', 'key'})) ...
    && size(st.U, 2) == numel(st.channels) && size(st.A, 1) == numel(st.channels) ...
    && ~isempty(st.channels) && min(st.channels) >= 1;
if tf && isfinite(obj.NumChannels)
    tf = max(st.channels) <= obj.NumChannels;
end
end
