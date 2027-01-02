function tf = onVizInput(obj, kind, evt)
%onVizInput  The wheel and the keys on the Visualize plot.
%   TF = obj.onVizInput(KIND, EVT) takes the figure's wheel ("scroll") and
%   key ("key") events while the Visualize tab is showing (passed on by
%   routeFigureInput) and returns whether it acted. They act only with the
%   pointer over the plot, so typing in a field is left alone. They match
%   the Artifacts plot's (onArtViewInput) wherever both plots have the
%   action:
%     wheel ............ zoom time about the pointer
%     Ctrl+wheel ....... scale the voltage
%     Shift+wheel ...... scroll the lanes
%     s ................ shading on / off (Shade artifact periods)
%     f ................ the spectrum of the lane under the pointer
%                        (onSpectrum)
%     h ................ hide the toolbar and the lanes' row above the
%                        plot, or show them again (showPlotControls), with
%                        or without a dataset loaded
%     keys ............. EphysTraceViewer.handleKey (arrows, Ctrl+arrows,
%                        Page Up / Down and P / N, Home / End, + / -,
%                        A auto scale, R reset)
%   Wheel events carry no modifiers, so the wheel reads ArtView.mods (the
%   keys held, kept by routeFigureInput).
%
%   See also routeFigureInput, EphysTraceViewer.handleScroll,
%   EphysTraceViewer.handleKey, onArtViewInput.

tf = false;
v = obj.Viewer;
if kind == "key" && string(evt.Key) == "h" && isempty(evt.Modifier) ...
        && ~isempty(v) && isvalid(v) && v.isOver(obj.Fig)
    obj.showPlotControls("visualize");   % with or without a dataset loaded
    tf = true;
    return
end
if ~obj.vizActive() || ~v.isOver(obj.Fig); return; end
switch kind
    case "scroll"
        v.handleScroll(evt.VerticalScrollCount, obj.ArtView.mods, obj.VizAxes.CurrentPoint(1, 1));
        tf = true;
    case "key"
        mods = string(evt.Modifier);
        if string(evt.Key) == "s" && isempty(mods)
            cb = obj.VizShadingCheckBox;
            if strcmp(cb.Enable, 'off'); return; end
            cb.Value = ~cb.Value;
            obj.onVizControlsChanged("shading");
            tf = true;
            return
        end
        if string(evt.Key) == "f" && isempty(mods)
            obj.onSpectrum("visualize", Channel=vizLaneChannel(obj));
            tf = true;
            return
        end
        tf = v.handleKey(evt.Key, evt.Modifier);
end
end
