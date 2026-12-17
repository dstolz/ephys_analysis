function setShankButtons(obj, shanks, pf)
%setShankButtons  The Artifacts plot's Shanks row: a toggle per shank of SHANKS.
%   setShankButtons(OBJ, SHANKS, PF) replaces the buttons in ArtViewShankGrid
%   (ArtViewShankButtons, each with its shank number in UserData and as
%   its text; shankButtonRow builds them). A button shows or hides its
%   shank's channels in the plot; drawArtifactView draws the shanks on and
%   colors each button as the plot draws its shank (styleShankRow: filled
%   while on, its color in its text while off), so the row stands for the
%   plot's legend. The last shank shown stays on. With two shanks or more,
%   an All button after them (ArtViewShankAllButton, on while a shank is
%   hidden) shows every shank again. Without SHANKS (no probe) the row says
%   so. The row's column in the grid around it is sized to the buttons.
%
%   PF is the probe file the shanks are on: the shanks last hidden on that
%   probe, in this session or an earlier one, start off, and each toggle
%   is remembered for it (shankMemory). Without PF every shank starts on.
%
%   Called by buildArtifactsTab (none yet) and syncArtProbeControls (the
%   active dataset's probe, unless it is the probe the row already has).
%
%   See also drawArtifactView, syncArtProbeControls, shankButtonRow, shankMemory.

if nargin < 3; pf = ""; end
[obj.ArtViewShankButtons, obj.ArtViewShankAllButton] = shankButtonRow(obj.ArtViewShankGrid, shanks, ...
    @() shanksChanged(obj, pf), ...
    What="show or hide its channels (the lanes drawn in this color)", ...
    EmptyText="no probe", ...
    EmptyTip="Assign a probe to the dataset (Probe tab) to show its shanks apart, each in its color.", ...
    Hidden=shankMemory(obj, "Artifacts", pf));
end


function shanksChanged(obj, pf)
% A shank shown or hidden: remembered for the probe, and the plot again.
shankMemory(obj, "Artifacts", pf, obj.ArtViewShankButtons);
obj.drawArtifactView();
end
