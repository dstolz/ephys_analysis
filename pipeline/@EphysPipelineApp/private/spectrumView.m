function [t0, width, key, kind] = spectrumView(obj, which)
%spectrumView  The stretch the plot WHICH shows, and what its samples depend on.
%   T0 and WIDTH (s), NaN when it shows none. KEY changes whenever the
%   samples of the same stretch would (the display filter, the reference,
%   the ICA components taken out): the spectrum window then reads them
%   again. KIND changes when the window must be given other signals
%   (spectrumSignals): another dataset, source, filter in words or set of
%   denoising steps.
%
%   See also followSpectrum, spectrumSignals, SpectrumViewer.follow.
t0 = NaN;
width = NaN;
key = "";
kind = "";
if which == "visualize"
    v = obj.Viewer;
    d = obj.currentVizDataset();
    if isempty(d) || isempty(v) || ~isvalid(v); return; end
    t0 = v.TStart;
    width = v.TWidth;
    src = "";
    if ~isempty(v.Source)
        key = v.shownKey();
        src = v.Source.Kind + "|" + v.Source.Name + "|" + v.Source.File;
    end
    look = string(jsonencode({v.Filter, v.Reference}));
else
    d = obj.currentDataset();
    w = obj.ArtView.win;
    if isempty(d) || ~isstruct(w) || isfield(w, 'error') || isempty(w.X); return; end
    span = [w.s0, w.s0 + size(w.X, 1)] / w.Fs;
    xl = obj.ArtViewAxes.XLim;
    xl = [max(xl(1), span(1)), min(xl(2), span(2))];
    if ~(xl(2) > xl(1)); return; end   % the axes while they are redrawn
    t0 = xl(1);
    width = diff(xl);
    ica = "";
    if isfield(w, 'ica') && ~isempty(w.ica); ica = string(w.ica.key); end
    key = string(jsonencode({w.view, ica, obj.ArtViewICADropDown.Value, obj.ICAEnableCheckBox.Value}));
    src = "window" + (ica ~= "");
    look = w.view;
end
kind = strjoin([string(d.Folder), src, look, d.denoiseSteps(), string(isempty(d.ICARemove))], "|");
key = key + "|" + string(d.icaHash());   % the dataset's own signals after ICA
end
