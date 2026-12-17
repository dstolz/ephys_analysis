function syncVizShanks(obj, L, pf)
%syncVizShanks  Fit the Visualize tab's Shanks row and probe order to a probe.
%   syncVizShanks(OBJ, L, PF): L is the dataset's channelLayout on probe
%   file PF (the dataset's probe, else the default probe; [] or no probe:
%   none). As on the Artifacts plot (syncArtProbeControls): a toggle per
%   shank of the probe, on but for the shanks last hidden on that probe in
%   this session or an earlier one (shankMemory, the Visualize tab's own),
%   and All with two shanks or more (shankButtonRow), and "Order channels
%   by probe layout" on, off and turned off without a probe. While the
%   probe file stays the same (VizShankKey) both are kept as they are, so
%   the shanks hidden and the order chosen carry from one dataset to the
%   next on that probe. A
%   toggle draws the lanes again (applyVizSettings: the shanks' lanes, and
%   the units' and channels' own lanes, on the shanks shown).
%
%   Called by buildVisualizeTab (no probe yet) and applyVizSettings.
%
%   See also shankButtonRow, styleShankRow, syncArtProbeControls, applyVizSettings.

if isempty(obj.VizShankGrid) || ~isvalid(obj.VizShankGrid); return; end
if nargin < 3; pf = ""; end
has = ~isempty(L) && L.hasProbe;
if ~has; pf = ""; end
shanks = zeros(1, 0);
if has; shanks = reshape(L.shanks, 1, []); end
b = obj.VizShankButtons(isvalid(obj.VizShankButtons));
sameProbe = has && pf == obj.VizShankKey;
if ~sameProbe
    obj.VizSortByProbeCheckBox.Value = has;
end
obj.VizSortByProbeCheckBox.Enable = matlab.lang.OnOffSwitchState(has);
if ~(sameProbe && ~isempty(b) && isequal([b.UserData], shanks)) && ~(isempty(shanks) && isempty(b) ...
        && ~isempty(obj.VizShankGrid.Children))
    [obj.VizShankButtons, obj.VizShankAllButton] = shankButtonRow(obj.VizShankGrid, shanks, ...
        @() shanksChanged(obj, pf), ...
        What="show or hide its channels' lanes (drawn in this color with Traces: By shank)", ...
        EmptyText="no probe", ...
        EmptyTip="Assign a probe to the dataset (Probe tab) to show its shanks apart, each in its color.", ...
        Hidden=shankMemory(obj, "Visualize", pf));
end
obj.VizShankKey = pf;
end


function shanksChanged(obj, pf)
% A shank shown or hidden: remembered for the probe; its lanes, and the
% spikes' own lanes and counts.
shankMemory(obj, "Visualize", pf, obj.VizShankButtons);
v = obj.Viewer;
if isempty(v) || ~isvalid(v) || isempty(obj.VizData); return; end
obj.applyVizSettings("channels");
obj.applyVizSettings("spikes");
v.render();
end
