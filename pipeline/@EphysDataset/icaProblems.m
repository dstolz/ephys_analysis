function p = icaProblems(obj)
%icaProblems  Why a run cannot take the ICA denoising of this dataset as it stands.
%   P = ds.icaProblems() returns a sentence per problem (a string row; none
%   when a run may go on, and none while ArtifactConfig.ICA.Enabled is off
%   or the recording is not there):
%     - the model is neither held nor cached and the reader cannot read a
%       window of the recording, which the fit needs;
%     - the components chosen were chosen on another model than the one a
%       run takes (ICAModelKey not "" and not the key of the model held,
%       cached or, when it must be fitted, the one the fit will have): a
%       run voids the choice (prepareICA). With Selection "auto" only a
%       choice made by hand counts, since a suggestion is made again;
%     - Selection "manual" and no components chosen (ICARemoveSource ""
%       and ICARemove empty, or a choice that is void as above): review
%       them first;
%     - ICARemove names a component the model does not have.
%   Nothing is fitted and the choice is not changed; a model cached in
%   <Name>_ica.mat is read into ICAState. The channels are the dataset's
%   as they stand: a run settles the bad channels first.
%
%   The pipeline's plan and run check stop on these; toBin, detectSpikes
%   and artifactIntervals refuse to run on them (EphysDataset:ICA:Problems)
%   once prepareICA has settled what it can.
%
%   See also EphysDataset.prepareICA, EphysDataset.applyICA,
%   EphysDataset.localReferenceProblems.

p = strings(1, 0);
c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA;
if ~c.Enabled || ~obj.hasRecording()
    return
end
if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
if ~(isfinite(obj.NumSamples) && isfinite(obj.NumChannels))
    return   % nothing can be read; the steps say so themselves
end
[st, loaded] = icaStateAtHand(obj, c, true);
if loaded
    obj.ICAState = st;
end
if isempty(st)
    if ~obj.supportsRandomAccess()
        p(end + 1) = sprintf(['The ICA model of %s cannot be fitted: its reader cannot read a window ' ...
            'of the recording. Turn ICA off for it.'], obj.Name);
    end
    [~, ~, ~, key] = icaFingerprint(obj, c, "fit");   % the key the fit will have
else
    key = string(st.key);
end
chosen = ~isempty(obj.ICARemove) || obj.ICARemoveSource ~= "";
void = chosen && obj.ICAModelKey ~= "" && obj.ICAModelKey ~= key;
if void && (c.Selection == "manual" || obj.ICARemoveSource == "manual")
    p(end + 1) = sprintf(['The ICA components of %s (%s) were chosen on another model than the one ' ...
        'the run takes (fitted again: other settings, channels or recording); choose them again.'], ...
        obj.Name, EphysDataset.formatChannelList(obj.ICARemove));
elseif c.Selection == "manual" && (~chosen || void)
    p(end + 1) = sprintf(['The ICA components of %s are not chosen (ICA Selection "manual"): review ' ...
        'them, or set Selection "auto".'], obj.Name);
end
if ~void && ~isempty(st) && any(obj.ICARemove > size(st.U, 1))
    p(end + 1) = sprintf('ICARemove of %s names component(s) %s; its ICA model has %d.', obj.Name, ...
        EphysDataset.formatChannelList(obj.ICARemove(obj.ICARemove > size(st.U, 1))), size(st.U, 1));
end
end
