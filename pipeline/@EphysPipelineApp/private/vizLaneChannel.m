function k = vizLaneChannel(obj, lane)
%vizLaneChannel  The channel (vizChannelIds) of the Visualize plot's trace lane LANE, [] when there is none.
%   vizLaneChannel(OBJ) is the lane under the figure's pointer.
%
%   See also EphysTraceViewer.laneAt, pickSpectrumChannel, onSpectrum.
k = [];
v = obj.Viewer;
if isempty(v) || ~isvalid(v) || isempty(v.Source); return; end
if nargin < 2
    ax = obj.VizAxes;
    pp = getpixelposition(ax, true);
    box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
    f = (obj.Fig.CurrentPoint - box(1:2)) ./ max(box(3:4), 1);
    if any(f < 0 | f > 1); return; end
    lane = v.laneAt(ax.YLim(1) + f(2) * diff(ax.YLim));
end
if isempty(lane) || lane < 1 || lane > numel(v.Channels); return; end
ids = vizChannelIds(v.Source);
k = ids(v.Channels(lane));
end
