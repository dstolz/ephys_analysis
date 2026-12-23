function [p, notes] = icaProblems(obj)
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
%   Components chosen by hand (icaChosenByHand) lock their model
%   (prepareICA): it is checked by its key alone, whatever the options or
%   the steps before ICA would fit now, and the one problem is that model
%   missing (neither <Name>_ica.mat nor <Name>_ica_<key>.mat holds it), which
%   prepareICA refuses (EphysDataset:prepareICA:CuratedModelMissing).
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
%   [P, NOTES] = ds.icaProblems() also returns what stops nothing but
%   should be known (a string row, none when there is nothing to say), for
%   the caller to show; the pipeline's plan adds it to the row's Note.
%   With one output it is a warning instead
%   (EphysDataset:icaProblems:LocalReferenceNotCleaned, given once per
%   MATLAB session for a dataset as it stands). The one such case is a
%   local reference channel the model is not fitted on (one in its own group is left out of the
%   fit, excludedChannels) while ICA comes before the reference in
%   ArtifactConfig.DenoiseOrder. applyICA leaves that channel as it is, so
%   what ICA takes out of the group's other channels is still in it and
%   comes back, inverted, when it is subtracted from them. Placing
%   "Reference" before "ICA" avoids it: the model must then be fitted and
%   its components chosen again.
%
%   See also EphysDataset.prepareICA, EphysDataset.applyICA,
%   EphysDataset.localReferenceProblems.

p = strings(1, 0);
notes = strings(1, 0);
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
if icaChosenByHand(obj)   % the model is locked (prepareICA, icaCuratedState): used whatever changed since
    st = icaCuratedState(obj, c, false);
    if ~isempty(st)
        nComp = size(st.U, 1);
        ch = st.channels;
    else
        [nComp, ch] = curatedSummary(obj);
    end
    if isnan(nComp)
        p(end + 1) = sprintf(['The ICA components of %s (%s) were chosen by hand on model %s, which is not ' ...
            'in %s_ica.mat nor kept as %s_ica_%s.mat: put that file back, or fit again in the ICA components ' ...
            'window and choose the components of the new model.'], obj.Name, ...
            EphysDataset.formatChannelList(obj.ICARemove), obj.ICAModelKey, obj.Name, obj.Name, obj.ICAModelKey);
    elseif any(obj.ICARemove > nComp)
        p(end + 1) = sprintf('ICARemove of %s names component(s) %s; its ICA model has %d.', obj.Name, ...
            EphysDataset.formatChannelList(obj.ICARemove(obj.ICARemove > nComp)), nComp);
    end
    notes = localReferenceNote(obj, ch);
    if nargout < 2; warnOnce(obj, notes); end
    return
end
st = icaStateAtHand(obj, c, false);
if isempty(st)
    [~, ch, fp] = icaFingerprint(obj, c, true);   % ch: the channels a fit takes, and a cached model with this fingerprint took
    [key, nComp] = cachedSummary(obj, fp, c);   % "": no model yet, its key unknown until the fit
    if key == "" && ~obj.supportsRandomAccess()
        p(end + 1) = sprintf(['The ICA model of %s cannot be fitted: its reader cannot read a window ' ...
            'of the recording. Turn ICA off for it.'], obj.Name);
    end
else
    key = string(st.key);
    nComp = size(st.U, 1);
    ch = st.channels;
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
notes = localReferenceNote(obj, ch);
if nargout < 2; warnOnce(obj, notes); end
end


function note = localReferenceNote(obj, ch)
%localReferenceNote  Says that what ICA removes comes back through a local reference (a string row, none when it does not).
%   CH: the channels the ICA model is fitted on ([]: not known, nothing is
%   said). A local reference channel outside CH is not cleaned by applyICA,
%   so with ICA before the reference (DenoiseOrder) what ICA took out of the
%   group's other channels is still in it when it is subtracted from them.
%   Nothing is said when the components were reviewed and none is removed,
%   nor for a single group with a common reference: that one is taken over
%   the group's channels (referenceChannels) and takes the local reference
%   channel out again.
note = strings(1, 0);
M = obj.LocalReferenceMap;
if isempty(ch) || isempty(M) || ~obj.localReferenceOn() ...
        || (isempty(obj.ICARemove) && obj.ICARemoveSource ~= "") ...
        || (isscalar(M) && obj.referenceMode() ~= "none")
    return
end
try
    order = EphysDataset.checkDenoiseOrder(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).DenoiseOrder);
catch
    return   % not an order of the steps: the reads refuse it
end
refs = setdiff([M.reference], reshape(double(ch), 1, []));
if isempty(refs) || find(order == "Reference") < find(order == "ICA")
    return
end
note = string(sprintf(['Local reference channel(s) %s of %s are left out of the ICA model, and ICA comes before ' ...
    'the reference in the Denoise order: what ICA removes from the other channels is still in the reference ' ...
    'channel and comes back, inverted, when it is subtracted from its group. Put Reference before ICA in the ' ...
    'Denoise order, then fit the ICA model again and choose its components again.'], ...
    EphysDataset.formatChannelList(refs), obj.Name));
end


function warnOnce(obj, notes)
%warnOnce  Each of NOTES as a warning, once per MATLAB session: the entry points call icaProblems again and again.
persistent told
if isempty(told); told = strings(1, 0); end
for text = notes
    id = string(obj.outputFolder()) + "|" + text;
    if any(told == id); continue; end
    told(end + 1) = id; %#ok<AGROW>
    warning('EphysDataset:icaProblems:LocalReferenceNotCleaned', '%s', text);
end
end


function [nComp, ch] = curatedSummary(obj)
%curatedSummary  The component count of the model DS's components were
%   chosen on by hand (ICAModelKey), from the small variables of
%   <Name>_ica.mat or <Name>_ica_<key>.mat, whichever holds that key, without
%   the model and whatever its fingerprint; NaN when neither does. CH: the
%   channels it was fitted on, from its fingerprint (icaFingerprint); []
%   when they cannot be told.
nComp = NaN;
ch = [];
base = fullfile(obj.outputFolder(), obj.Name + "_ica");
for f = [base + ".mat", base + "_" + obj.ICAModelKey + ".mat"]
    if ~isfile(f); continue; end
    try
        vars = who('-file', f);
        if all(ismember({'key', 'nComponents'}, vars))
            S = load(f, 'key', 'nComponents');
            k = string(S.key);
            n = double(S.nComponents);
            fitted = [];
        else
            C = load(f, 'icaState');
            k = string(C.icaState.key);
            n = size(C.icaState.U, 1);
            fitted = C.icaState.channels;
        end
        if k == obj.ICAModelKey
            nComp = n;
            if isempty(fitted) && ismember('fingerprint', vars)
                F = jsondecode(char(load(f, 'fingerprint').fingerprint));
                fitted = jsondecode(char(F.inputs)).channels;
            end
            ch = fitted;
            return
        end
    catch
    end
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
