function tf = icaMayApply(obj)
%icaMayApply  Whether the denoised reads may take an ICA projection, without fitting anything.
%   TF = icaMayApply(DS) is true while ArtifactConfig.ICA.Enabled is on and
%   either components are chosen (ICARemove) or ICA.Selection "auto" will
%   choose them for a dataset never reviewed (ICARemoveSource ""). False
%   means every read returns the recording as it would without ICA, so
%   nothing needs the model: no fit is started for it.
%
%   See also icaInForce, EphysDataset.applyICA, EphysDataset.prepareICA.

tf = false;
acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
if ~acfg.ICA.Enabled
    return
end
tf = ~isempty(obj.ICARemove) || (acfg.ICA.Selection == "auto" && obj.ICARemoveSource == "");
end
