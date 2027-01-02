function k = artLaneChannel(obj)
%artLaneChannel  The channel of the Artifacts plot's lane under the figure's pointer, [] when there is none.
%   Read through the axes' inner box, as onArtViewInput reads the time.
%   The plot's right-click menu (buildArtifactsTab) and the spectrum
%   window's channel (pickSpectrumChannel, onSpectrum) take it.
%
%   See also drawArtifactView, onArtViewInput, pickSpectrumChannel.
k = [];
w = obj.ArtView.win;
D = obj.ArtView.drawn;
if isempty(w) || isfield(w, 'error') || isempty(D.key) || isempty(D.ch); return; end
ax = obj.ArtViewAxes;
pp = getpixelposition(ax, true);
box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
f = (obj.Fig.CurrentPoint - box(1:2)) ./ max(box(3:4), 1);
if any(f < 0 | f > 1); return; end
y = ax.YLim(1) + f(2) * diff(ax.YLim);
i = numel(D.ch) - round(y / D.spacing);   % lane i sits at (n - i) * spacing
if i >= 1 && i <= numel(D.ch)
    k = D.ch(i);
end
end
