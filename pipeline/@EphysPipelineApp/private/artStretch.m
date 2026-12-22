function span = artStretch(obj)
%artStretch  The stretch of the recording the Artifacts plot is on, [t0 t1] s ([] = an artifact, or nothing).
%   The stretch read (ArtView.free), or, once a pan moved the window read
%   along the recording (ArtView.panned: it then holds a margin around the
%   view), the view itself. Go to (s), paging, the strip and Go to peak
%   take their start and width from it.
%
%   See also syncArtPosition, onArtViewInput, showArtifactView.
span = obj.ArtView.free;
if ~isempty(span) && obj.ArtView.panned
    span = obj.ArtViewAxes.XLim;
end
end
