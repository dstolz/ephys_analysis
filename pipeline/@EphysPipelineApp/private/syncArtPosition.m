function syncArtPosition(obj)
%syncArtPosition  What says where the Artifacts plot is, after a draw or a pan or zoom.
%   The box on the strip of the whole recording is put at the view (the
%   axes' XLim). On a stretch of the recording (artStretch) the title and
%   Go to (s) say where it is, and < / > are on while there is a detected
%   artifact that way. Called with a window drawn; reads and draws nothing else.
%
%   See also artStretch, drawArtifactView, onArtViewInput, drawArtifactOverview.
ax = obj.ArtViewAxes;
xl = ax.XLim;
ov = obj.ArtOverview;
if ~isempty(ov) && isvalid(ov)
    ov.setView(xl(1), diff(xl));
end
if obj.ArtView.win.k > 0; return; end
span = artStretch(obj);
title(ax, sprintf('Recording from %.4f to %.4f s', span(1), span(2)));
obj.ArtViewGotoField.Value = max(span(1), 0);
on = obj.ArtView.intervals(:, 1);
obj.ArtViewPrevButton.Enable = matlab.lang.OnOffSwitchState(any(on < span(1)));
obj.ArtViewNextButton.Enable = matlab.lang.OnOffSwitchState(any(on >= span(1)));
end
