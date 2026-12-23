function syncArtProbeControls(obj)
%syncArtProbeControls  Fit the Artifacts tab's probe controls to the active
%   dataset's probe: its ProbeFile, else its probe rule's, else the
%   config's default probe (activeProbeFile, as EphysPipeline.probeFor). When the dataset or that probe changed since
%   the last call (ArtView.layoutKey) this reads the dataset's channelLayout
%   into ArtView.layout, ticks "Order channels by probe layout" when there
%   is a probe (unticked and disabled without one: that is its default, so
%   a change of probe resets it) and gives the viewer's Shanks row a
%   toggle per shank of the probe, on but for the shanks last hidden on
%   that probe, in this session or an earlier one (setShankButtons,
%   shankMemory). When the
%   probe is the one already laid out (ArtView.layoutProbe: another
%   dataset on the same probe file), the checkbox keeps its value and,
%   with the same shanks, the Shanks row is kept as it is, so the shanks
%   hidden stay hidden. "Color by shank"
%   keeps its value. The per-channel table and the plot are then redrawn. Called when
%   the active dataset changes (selectDataset), after a probe is assigned
%   (onAssignProbe) and when the default probe changes (onConfigChanged,
%   applyConfig).
%
%   See also EphysDataset.channelLayout, drawArtifactView, refreshArtChannelTable.

if isempty(obj.ArtProbeOrderCheckBox) || ~isvalid(obj.ArtProbeOrderCheckBox); return; end
d = obj.currentDataset();
key = "";
pf = activeProbeFile(obj, d);
if ~isempty(d)
    key = string(d.Folder) + "|" + pf;
end
if key == obj.ArtView.layoutKey && ~isempty(obj.ArtView.layout); return; end

L = [];
if ~isempty(d); L = d.channelLayout(ProbeFile=pf); end
obj.ArtView.layout = L;
obj.ArtView.layoutKey = key;
has = ~isempty(L) && L.hasProbe;

sameProbe = has && pf == obj.ArtView.layoutProbe;
if ~sameProbe; obj.ArtProbeOrderCheckBox.Value = has; end
obj.ArtProbeOrderCheckBox.Enable = matlab.lang.OnOffSwitchState(has);
shanks = zeros(1, 0);
if has; shanks = reshape(L.shanks, 1, []); end
b = obj.ArtViewShankButtons(isvalid(obj.ArtViewShankButtons));
if ~(sameProbe && ~isempty(b) && isequal([b.UserData], shanks))
    setShankButtons(obj, shanks, pf);
end
obj.ArtView.layoutProbe = pf;

obj.refreshArtChannelTable();
obj.drawArtifactView();
end
