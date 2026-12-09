function setShankButtons(obj, shanks)
%setShankButtons  The Artifacts plot's Shanks row: a toggle per shank of SHANKS, all on.
%   setShankButtons(OBJ, SHANKS) replaces the buttons in ArtViewShankGrid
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
%   Called by buildArtifactsTab (none yet) and syncArtProbeControls (the
%   active dataset's probe, unless it is the probe the row already has).
%
%   See also drawArtifactView, syncArtProbeControls, shankButtonRow.

[obj.ArtViewShankButtons, obj.ArtViewShankAllButton] = shankButtonRow(obj.ArtViewShankGrid, shanks, ...
    @() obj.drawArtifactView(), ...
    What="show or hide its channels (the lanes drawn in this color)", ...
    EmptyText="no probe", ...
    EmptyTip="Assign a probe to the dataset (Probe tab) to show its shanks apart, each in its color.");
end
