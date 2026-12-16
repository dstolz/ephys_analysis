function Y = artICASignal(d, ica, state, remove)
%artICASignal  The Artifacts plot's window from the recording before ICA, with ICA components REMOVE taken out.
%   Y = artICASignal(D, ICA, STATE, REMOVE) takes ICA.raw (the window and
%   its margins, [rows x nChan], as the ICA model sees it: the recording as
%   stored through the denoising steps placed before ICA, showArtifactView)
%   through the rest of what a read does, in D's order (Denoise.Order,
%   EphysDataset.applyDenoise): the components REMOVE of the model STATE
%   out of the fitted channels, tapered as D's reads taper them
%   (EphysDataset.icaTaper, ICA.TaperUm), (icaProjection: X(:, ch) * P',
%   one matrix product, so for drawing; the reads' own arithmetic,
%   EphysDataset.applyICA, can differ in the last digits), then the steps
%   after ICA (by default the local and the common reference), then the
%   plot's filter (ICA.acfg: the one the preview detected with, unless the
%   plot's Filter says otherwise, artViewFilter), and drops the margin
%   (ICA.keep). REMOVE empty (or STATE []) gives the recording without ICA.
%
%   See also showArtifactView, refreshArtifactICA, artICAModel, icaProjection.

Y = double(ica.raw);
if ~isempty(state) && ~isempty(remove)
    ch = reshape(double(state.channels), 1, []);
    t = d.icaTaper(state);
    P = icaProjection(state, remove, TaperUm=t.um, Positions=t.xy);
    Y(:, ch) = Y(:, ch) * P.';
end
steps = d.denoiseSteps();
after = steps(~ismember(steps, [d.denoiseSteps(Until="ICA"), "ICA"]));   % the steps after ICA, in their order
Y = d.applyDenoise(Y, FirstRow=ica.raw0 + 1, Steps=after);
acfg = ica.acfg;
if acfg.Filter && size(Y, 1) > 6 * acfg.FilterOrder
    Y = d.filterContinuous(Y, Type=acfg.FilterType, Cutoff=acfg.FilterCutoff, Order=acfg.FilterOrder, Fs=ica.Fs);
end
Y = Y(ica.keep, :);
end
