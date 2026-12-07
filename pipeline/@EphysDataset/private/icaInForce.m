function st = icaInForce(obj)
%icaInForce  The ICA state whose projection the denoised reads take, or [].
%   ST = icaInForce(DS) is [] when no component is removed: ICA off, or
%   nothing chosen and nothing to suggest (icaMayApply), or the choice
%   empty once prepareICA has settled it (a voided choice, a suggestion of
%   none). Otherwise it is prepareICA's state, the choice settled (voided
%   when made on another model, suggested under Selection "auto"), and
%   ICARemove names the components taken out of it. applyICA and icaHash
%   use it, so both agree on whether a projection is taken.
%
%   See also icaMayApply, EphysDataset.applyICA, EphysDataset.icaHash.

st = [];
if ~icaMayApply(obj)
    return
end
s = obj.prepareICA();
if isempty(s) || isempty(obj.ICARemove)
    return
end
st = s;
end
