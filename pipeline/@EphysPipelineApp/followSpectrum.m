function followSpectrum(obj, which, ch)
%followSpectrum  The plot WHICH moved or changed: the spectrum window, when it follows that plot, goes along.
%   Called after every draw and every move of the Visualize plot
%   (onVizViewChanged) and of the Artifacts plot (drawArtifactView, and a
%   listener on its time limits, onSpectrum), so it is cheap: nothing when
%   no window is open, it follows the other plot or it is locked, and
%   otherwise only the stretch is handed over. The window waits until the
%   plot rests before it works anything out (SpectrumViewer.follow). Other
%   signals are given first when the plot shows another dataset, source or
%   filter, or the denoising steps changed (spectrumView). An error is said
%   in the status line: the plot goes on. CH changes the channel too
%   (NaN: kept); unlocking the window gives the one picked meanwhile.
%
%   See also onSpectrum, spectrumView, spectrumSignals.
if nargin < 3; ch = NaN; end
V = obj.Spectrum;
if isempty(V) || ~isvalid(V) || ~V.isOpen() || obj.SpectrumFrom ~= which || V.Locked; return; end
try
    [t0, width, key, kind] = spectrumView(obj, which);
    if isnan(t0); return; end
    if kind ~= obj.SpectrumKind
        [S, names, title] = spectrumSignals(obj, which);
        if isempty(S); return; end
        obj.SpectrumKind = kind;
        V.setSignals(S, ChannelNames=names, Title=title);
    end
    V.follow(t0, width, Key=key, Channel=ch);
catch ME
    obj.setStatus("The spectrum window could not follow the plot: " + string(ME.message));
end
end
