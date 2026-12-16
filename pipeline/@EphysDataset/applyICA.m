function X = applyICA(obj, X)
%applyICA  Take the chosen ICA components out of [nSamples x nChan] data.
%   Y = ds.applyICA(X): X holds all of the recording's amplifier channels,
%   in recording order, as stored (microvolts, double or single). While
%   ArtifactConfig.ICA.Enabled is on and ICARemove names components, the
%   fitted channels (ICAState.channels, prepareICA) lose those components'
%   share, sample by sample:
%       Y(:, ch) = X(:, ch) - (X(:, ch) * UR') * AR'
%   with UR = U(ICARemove, :) and AR = A(:, ICARemove) of the model
%   (icaProjection), the same as X(:, ch) * P' with P = I - AR * UR. While
%   ICA.TaperUm is above 0, AR is tapered by each channel's distance from
%   the component's peak site (icaTaper: the probe's site positions;
%   icaProjection's TaperUm), so a channel far from it loses less. The
%   other channels (ExcludeChannels and the bad channels in force when the
%   model was fitted) are returned unchanged. No mean is subtracted: the
%   projection is linear and memoryless, so the result does not depend on
%   how the recording is cut into chunks or windows. The products are
%   taken channel by channel in a fixed order (element-wise), so a row of
%   Y is the same, to the last bit, whatever the rows read with it.
%
%   The projection is computed as (all in double; g = numel(ch), r =
%   numel(ICARemove); no matrix product, whose rounding can depend on the
%   number of rows):
%       Xg = double(X(:, ch));  S = zeros(n, r);
%       for k = 1:g, S = S + Xg(:, k) .* UR(:, k).'; end
%       for i = 1:r, Xg = Xg - S(:, i) .* AR(:, i).'; end
%       X(:, ch) = cast(Xg, class(X));
%   Each element is one IEEE multiply and one add per term, in that
%   order: S(t, i) = (...((0 + x1*u1) + x2*u2) ...) + xg*ug, then
%   y(t, j) = (...(x(t, j) - s1*a1) ...) - sr*ar. deriveSignals repeats it.
%
%   X is returned unchanged while ICA is off or no component is removed.
%   It settles the model and the choice first (prepareICA: it may fit the
%   model, void a choice made on another model, or suggest the components
%   under Selection "auto"); with nothing chosen and nothing to suggest it
%   fits nothing.
%
%   readChunkUV and readWindowUV call it (applyDenoise) at ICA's place in
%   ArtifactConfig.DenoiseOrder: by default after the line noise and
%   before the local and the common reference (applyReference), unless
%   Denoise is false. X is then the recording as the steps placed before
%   ICA leave it, the signal the model was fitted on (prepareICA).
%
%   A component ICARemove names that the model does not have is an error
%   (EphysDataset:applyICA:BadComponents), and so is an X without the
%   recording's NumChannels columns (EphysDataset:applyICA:BadChannels) or
%   of an integer class (EphysDataset:applyICA:NotFloat).
%
%   See also EphysDataset.prepareICA, icaProjection, EphysDataset.readChunkUV,
%   EphysDataset.applyReference, EphysDataset.icaHash.

if isempty(X)
    return
end
st = icaInForce(obj);
if isempty(st)
    return
end
R = obj.ICARemove;
nComp = size(st.U, 1);
if any(R > nComp)
    error('EphysDataset:applyICA:BadComponents', ...
        ['ICARemove of %s names component(s) %s, but its ICA model has %d component(s). ' ...
         'Choose the components again.'], obj.Name, EphysDataset.formatChannelList(R(R > nComp)), nComp);
end
ch = st.channels;
if size(X, 2) ~= obj.NumChannels || max(ch) > size(X, 2)
    error('EphysDataset:applyICA:BadChannels', ...
        ['The ICA model of %s is fitted on channel(s) %s of %d, but the data has %d column(s); ' ...
         'it must hold all of the recording''s amplifier channels, in recording order.'], ...
        obj.Name, EphysDataset.formatChannelList(ch), obj.NumChannels, size(X, 2));
end
if ~isfloat(X)
    error('EphysDataset:applyICA:NotFloat', ...
        'applyICA takes double or single data (microvolts), not %s: the result would be rounded.', class(X));
end
t = obj.icaTaper(st);
[~, UR, AR] = icaProjection(st, R, TaperUm=t.um, Positions=t.xy);   % UR [r x g], AR [g x r] (tapered)
cls = class(X);
Xg = double(X(:, ch));                % [n x g], the fitted channels
S = zeros(size(Xg, 1), numel(R));     % the removed components' time courses, [n x r]
for k = 1:numel(ch)
    S = S + Xg(:, k) .* UR(:, k).';
end
for i = 1:numel(R)
    Xg = Xg - S(:, i) .* AR(:, i).';
end
X(:, ch) = cast(Xg, cls);
end
