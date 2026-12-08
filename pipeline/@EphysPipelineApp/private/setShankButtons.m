function setShankButtons(obj, shanks)
%setShankButtons  The Artifacts plot's Shanks row: a toggle per shank of SHANKS, all on.
%   setShankButtons(OBJ, SHANKS) replaces the buttons in ArtViewShankGrid
%   (ArtViewShankButtons, each with its shank number in UserData and as
%   its text). A button shows or hides its shank's channels in the plot;
%   drawArtifactView draws the shanks on and colors each button as the
%   plot draws its shank (filled while on, its color in its text while
%   off), so the row stands for the plot's legend. The last shank shown
%   stays on. With two shanks or more, an All button after them
%   (ArtViewShankAllButton, on while a shank is hidden) shows every shank
%   again. Without SHANKS (no probe) the row says so. The row's column
%   in the grid around it is sized to the buttons.
%
%   Called by buildArtifactsTab (none yet) and syncArtProbeControls (the
%   active dataset's probe).
%
%   See also drawArtifactView, syncArtProbeControls.

g = obj.ArtViewShankGrid;
delete(g.Children);
obj.ArtViewShankButtons(:) = [];
obj.ArtViewShankAllButton(:) = [];
shanks = reshape(shanks, 1, []);
n = numel(shanks);
if n == 0
    g.ColumnWidth = {'1x'};
    uilabel(g, "Text", "no probe", "FontColor", [0.5 0.5 0.5], "Tooltip", ...
        "Assign a probe to the dataset (Probe tab) to show its shanks apart, each in its color.");
    width = 60;
else
    g.ColumnWidth = repmat({30}, 1, n);
    for k = 1:n
        obj.ArtViewShankButtons(k) = uibutton(g, "state", "Text", string(shanks(k)), "Value", true, ...
            "UserData", shanks(k), "FontSize", 13, "Tooltip", ...
            "Shank " + shanks(k) + ": show or hide its channels (the lanes drawn in this color). " + ...
            "Filled while shown; one shank at least stays shown.", ...
            "ValueChangedFcn", @(src, ~) shankToggled(obj, src));
    end
    width = n * 30 + (n - 1) * g.ColumnSpacing;
    if n > 1
        g.ColumnWidth{n + 1} = 36;
        obj.ArtViewShankAllButton = uibutton(g, "Text", "All", "Tooltip", "Show every shank.", ...
            "ButtonPushedFcn", @(~, ~) allShanks(obj));
        styleButton(obj.ArtViewShankAllButton);   % built after buildUI's styling
        width = width + 36 + g.ColumnSpacing;
    end
end
row = g.Parent;
row.ColumnWidth{g.Layout.Column} = width;
end


function shankToggled(obj, b)
% A shank shown or hidden: the plot redrawn. The last one shown stays on.
if ~any([obj.ArtViewShankButtons.Value])
    b.Value = true;
    return
end
obj.drawArtifactView();
end


function allShanks(obj)
% All: every shank shown again, and the plot redrawn.
set(obj.ArtViewShankButtons, 'Value', true);
obj.drawArtifactView();
end
