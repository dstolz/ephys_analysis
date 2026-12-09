function p = icaProblems(obj)
%icaProblems  Why a run cannot take the ICA denoising of this dataset as it stands.
%   P = ds.icaProblems() returns a sentence per problem (a string row; none
%   when a run may go on, and none while ArtifactConfig.ICA.Enabled is off,
%   the recording is not there or an ICA option is out of its range, which
%   EphysPipelineConfig.validate reports and prepareICA refuses,
%   EphysDataset.validateICA):
%     - the model is neither held nor cached and the reader cannot read a
%       window of the recording, which the fit needs;
%     - the components were chosen on another model than the one a run
%       takes (ICAModelKey not "" and not the key of the model held or
%       cached): a run voids the choice (prepareICA). When the model must
%       be fitted its key is not known before the fit (it is made from the
%       model, see prepareICA), so this is not reported then: the entry
%       points that write call requireICA again after prepareICA, which
%       catches a voided choice. With Selection "auto" a voided
%       suggestion is made again, so only a choice made by hand (source
%       "manual", or components set without a source) counts;
%     - with Selection "auto", a choice made by hand that a refit voided
%       (ICARemove empty, ICARemoveSource "", ICAModelKey the old model's):
%       it is not replaced by a suggestion, so a person must choose again;
%     - Selection "manual" and no components chosen (ICARemoveSource ""
%       and ICARemove empty, or a choice that is void as above): review
%       them first;
%     - ICARemove names a component the model does not have.
%   Nothing is fitted, nothing is loaded into ICAState and the choice is
%   not changed: when no model is held, only the small variables
%   fingerprint, key, nComponents, converged and maxIterations of
%   <Name>_ica.mat are read (the whole state of a file written without
%   the first three). A model whose fit did not converge counts as no
%   model while the options do not keep it (icaModelUsable): a run fits it
%   again. The channels are the dataset's as they stand: a run settles the
%   bad channels first.
%
%   The pipeline's plan and run check stop on these; toBin, detectSpikes,
%   artifactIntervals and deriveSignals refuse to run on them
%   (EphysDataset:ICA:Problems), before and after prepareICA.
%
%   See also EphysDataset.prepareICA, EphysDataset.applyICA,
%   EphysDataset.localReferenceProblems.

p = strings(1, 0);
c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA;
if isequal(c.Enabled, false) || ~obj.hasRecording()
    return
end
try
    c = EphysDataset.validateICA(c);
catch
    return   % an option out of range: the config's validate reports it, prepareICA refuses it
end
if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
if ~(isfinite(obj.NumSamples) && isfinite(obj.NumChannels))
    return   % nothing can be read; the steps say so themselves
end
st = icaStateAtHand(obj, c, false);
if isempty(st)
    [~, ~, fp] = icaFingerprint(obj, c, true);
    [key, nComp] = cachedSummary(obj, fp, c);   % "": no model yet, its key unknown until the fit
    if key == "" && ~obj.supportsRandomAccess()
        p(end + 1) = sprintf(['The ICA model of %s cannot be fitted: its reader cannot read a window ' ...
            'of the recording. Turn ICA off for it.'], obj.Name);
    end
else
    key = string(st.key);
    nComp = size(st.U, 1);
end
R = obj.ICARemove;
chosen = ~isempty(R) || obj.ICARemoveSource ~= "";
void = chosen && obj.ICAModelKey ~= "" && key ~= "" && obj.ICAModelKey ~= key;
byHand = obj.ICARemoveSource ~= "suggested";
waiting = ~chosen && obj.ICAModelKey ~= "";   % a hand-made choice a refit voided (prepareICA)
if void && (c.Selection == "manual" || byHand)
    p(end + 1) = sprintf(['The ICA components of %s (%s) were chosen on another model than the one ' ...
        'the run takes (fitted again: other settings, channels or recording, or another fit); choose them again.'], ...
        obj.Name, EphysDataset.formatChannelList(R));
elseif waiting && c.Selection == "auto"
    p(end + 1) = sprintf(['The ICA components of %s chosen by hand were voided when its model was fitted ' ...
        'again; Selection "auto" does not replace a choice made by hand: choose them again.'], obj.Name);
elseif c.Selection == "manual" && (~chosen || void)
    p(end + 1) = sprintf(['The ICA components of %s are not chosen (ICA Selection "manual"): review ' ...
        'them, or set Selection "auto".'], obj.Name);
end
if ~void && isfinite(nComp) && any(R > nComp)
    p(end + 1) = sprintf('ICARemove of %s names component(s) %s; its ICA model has %d.', obj.Name, ...
        EphysDataset.formatChannelList(R(R > nComp)), nComp);
end
end


function [key, nComp] = cachedSummary(obj, fp, c)
%cachedSummary  The key and component count of the model cached in
%   <Name>_ica.mat when its fingerprint is FP and the ICA options C may
%   use it (icaModelUsable), without the model: the small variables
%   prepareICA saves beside icaState (the whole state of a file written
%   without them; a file without converged holds a fit that converged).
%   KEY "" when there is no such file or model.
key = "";
nComp = NaN;
f = fullfile(obj.outputFolder(), obj.Name + "_ica.mat");
if ~isfile(f)
    return
end
try
    w = warning('off', 'MATLAB:load:variableNotFound');
    restore = onCleanup(@() warning(w)); %#ok<NASGU>
    S = load(f, 'fingerprint', 'key', 'nComponents', 'converged', 'maxIterations');
    if ~all(isfield(S, {'fingerprint', 'key', 'nComponents'}))
        C = load(f, 'icaState');
        if ~(isfield(C, 'icaState') && isstruct(C.icaState) && isscalar(C.icaState) ...
                && all(isfield(C.icaState, {'fingerprint', 'key', 'U'})))
            return
        end
        S = struct('fingerprint', C.icaState.fingerprint, 'key', C.icaState.key, ...
            'nComponents', size(C.icaState.U, 1));
        if ~icaModelUsable(C.icaState, c); return; end
    elseif isfield(S, 'converged')
        maxIter = NaN;
        if isfield(S, 'maxIterations'); maxIter = S.maxIterations; end
        if ~icaModelUsable(struct('converged', S.converged, 'options', struct('MaxIterations', maxIter)), c)
            return
        end
    end
    if string(S.fingerprint) == fp
        key = string(S.key);
        nComp = double(S.nComponents);
    end
catch
end
end
