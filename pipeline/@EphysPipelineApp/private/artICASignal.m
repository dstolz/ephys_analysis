function Y = artICASignal(d, ica, state, remove)
%artICASignal  The Artifacts plot's window from the recording as stored, with ICA components REMOVE taken out.
%   Y = artICASignal(D, ICA, STATE, REMOVE) takes ICA.raw (the window and
%   its filter margin, as stored, [rows x nChan]) through what a read does,
%   in its order: the components REMOVE of the model STATE out of the
%   fitted channels (icaProjection: X(:, ch) * P', one matrix product, so
%   for drawing; the reads' own arithmetic, EphysDataset.applyICA, can
%   differ in the last digits), then the local and the common reference
%   (EphysDataset.applyReference) unless ICA.referenced is false (the
%   weighted CAR, which a window cannot take on its own), then the filter
%   the preview detected with (ICA.acfg), and drops the margin (ICA.keep).
%   REMOVE empty (or STATE []) gives the recording without ICA.
%
%   See also showArtifactView, refreshArtifactICA, artICAModel, icaProjection.

Y = double(ica.raw);
if ~isempty(state) && ~isempty(remove)
    ch = reshape(double(state.channels), 1, []);
    P = icaProjection(state, remove);
    Y(:, ch) = Y(:, ch) * P.';
end
if ica.referenced
    Y = d.applyReference(Y);
end
acfg = ica.acfg;
if acfg.Filter && size(Y, 1) > 6 * acfg.FilterOrder
    Y = d.filterContinuous(Y, Type=acfg.FilterType, Cutoff=acfg.FilterCutoff, Order=acfg.FilterOrder, Fs=ica.Fs);
end
Y = Y(ica.keep, :);
end
