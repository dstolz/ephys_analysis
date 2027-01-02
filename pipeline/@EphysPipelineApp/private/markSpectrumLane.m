function markSpectrumLane(obj, which)
%markSpectrumLane  A faint band over the lane of the channel picked for the spectrum window, on the plot WHICH.
%   WHICH is "visualize" or "artifacts". The channel is SpectrumChannel
%   (pickSpectrumChannel); no band when none is picked or its lane is not
%   drawn. Called after each draw of the plot (an empty one too: the band
%   is hidden from cla) and after each pick.
%
%   See also pickSpectrumChannel, drawArtifactView, onVizViewChanged.
ch = obj.SpectrumChannel;
y = [];
if which == "artifacts"
    ax = obj.ArtViewAxes;
    D = obj.ArtView.drawn;
    i = find(D.ch == ch, 1);
    if ~isempty(i) && ~isempty(D.key)
        y = (numel(D.ch) - i + [-0.5 0.5]) * D.spacing;
    end
else
    ax = obj.VizAxes;
    v = obj.Viewer;
    if ~isempty(v) && isvalid(v) && ~isempty(v.Source)
        ids = vizChannelIds(v.Source);
        i = find(ids(v.Channels) == ch, 1);
        if ~isempty(i); y = -(i - 1) + [-0.5 0.5]; end   % lane i is at -(i - 1) (EphysTraceViewer)
    end
end
if isempty(ax) || ~isvalid(ax); return; end
h = findall(ax, 'Tag', 'spectrumLane');
if isempty(y)
    delete(h);
elseif isempty(h)
    yregion(ax, y(1), y(2), "FaceColor", [0.15 0.45 0.80], "FaceAlpha", 0.12, "Tag", "spectrumLane", ...
        "HitTest", "off", "HandleVisibility", "off");   % not one of the plot's shadings, and findobj does not take it for one
elseif ~isequal(reshape(h(1).Value, 1, []), y)
    h(1).Value = y;
end
end
