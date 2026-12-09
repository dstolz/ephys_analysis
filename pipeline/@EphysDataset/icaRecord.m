function r = icaRecord(obj)
%icaRecord  The ICA projection the denoised reads take, for provenance.
%   R = ds.icaRecord() is struct('enabled', false) while
%   ArtifactConfig.ICA.Enabled is off. Otherwise (prepareICA first, which
%   may fit the model and settles the choice) a struct with
%     enabled          true
%     method           the model's method ("picard" | "rica")
%     key              the model's key (ICAModelKey)
%     remove           the components removed (ICARemove; none: the reads
%                      are as without ICA)
%     source           where the choice came from (ICARemoveSource)
%     channels         the recording channels fitted (1-based), the columns
%                      of UR and the rows of AR
%     UR, AR           U(remove, :) [r x nGood] and A(:, remove) [nGood x r]
%                      (icaProjection): channels(j) of a read X takes
%                      X(:, channels) - (X(:, channels) * UR') * AR', so a
%                      file holding the record rebuilds the projection;
%                      AR tapered, as the reads take it, while
%                      options.TaperUm is above 0 (icaTaper)
%     options          the ICA options (ArtifactConfig.ICA)
%     varianceRemoved  [1 x nGood] each fitted channel's share of the fit
%                      sample's variance the removed components carry (the
%                      model's channelShare, each component's share times
%                      its taper squared; NaN for a model without it)
%   referenceInfo carries it (so toBin's sidecar and spikesToMat's file);
%   the manifest's records keep its compact form (icaCompactRecord: no UR,
%   AR), as the fingerprints of the caches do.
%
%   See also EphysDataset.prepareICA, EphysDataset.icaHash,
%   EphysDataset.referenceInfo, icaProjection.

c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA;
if ~c.Enabled
    r = struct('enabled', false);
    return
end
st = obj.prepareICA();
R = obj.ICARemove;
g = numel(st.channels);
UR = zeros(0, g);
AR = zeros(g, 0);
vr = zeros(1, g);
if ~isempty(R)
    if any(R > size(st.U, 1))
        error('EphysDataset:applyICA:BadComponents', ...
            'ICARemove of %s names component(s) %s, but its ICA model has %d component(s).', ...
            obj.Name, EphysDataset.formatChannelList(R(R > size(st.U, 1))), size(st.U, 1));
    end
    t = obj.icaTaper(st);
    [~, UR, AR, T] = icaProjection(st, R, TaperUm=t.um, Positions=t.xy);
    vr = NaN(1, g);
    if isfield(st, 'channelShare') && isequal(size(st.channelShare), [g, size(st.U, 1)])
        vr = reshape(sum(st.channelShare(:, R) .* T.^2, 2), 1, []);   % T: the taper (all 1 without one)
    end
end
method = "";
if isfield(st, 'method'); method = string(st.method); end
r = struct('enabled', true, 'method', method, 'key', string(st.key), 'remove', R, ...
    'source', obj.ICARemoveSource, 'channels', st.channels, 'UR', UR, 'AR', AR, ...
    'options', c, 'varianceRemoved', vr);
end
