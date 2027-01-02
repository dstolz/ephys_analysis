function onVizButtonUp(obj)
%onVizButtonUp  End the Visualize gesture in progress (pan or seek).
%   A press let go without a drag is a click: on a lane it picks the
%   lane's channel for the spectrum window (pickSpectrumChannel).

gesture = obj.VizGesture;
obj.VizGesture = "";
if gesture == ""; return; end
if isvalid(obj.Fig); obj.Fig.WindowButtonMotionFcn = ''; end
if gesture == "pan" && ~isempty(obj.Viewer) && isvalid(obj.Viewer)
    if ~obj.Viewer.endDrag(); obj.pickSpectrumChannel("visualize"); end
end
end
