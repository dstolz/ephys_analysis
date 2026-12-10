function on = showPlotControls(obj, which, on)
%showPlotControls  Show or hide the controls above the Artifacts or the Visualize plot.
%   showPlotControls(OBJ, WHICH, true) shows them, showPlotControls(OBJ,
%   WHICH, false) hides them, and showPlotControls(OBJ, WHICH) turns them
%   the other way; ON = showPlotControls(...) is whether they are shown
%   after. WHICH is "artifacts" (the stepper, what is drawn, ICA and the
%   heatmap, the scale and the digital lines, the plot's buttons) or
%   "visualize" (the toolbar and the lanes' row).
%
%   Hidden, their row of the plot's column takes no height, so the plot
%   takes it; the note under them (the Artifacts plot's note, the Visualize
%   status line) stays, with the button that shows them again (Show
%   controls) at its right. Shown, the column is as it was built, the
%   button (Hide controls) at the right end of the controls. The button
%   (ArtControlsButton, VizControlsButton; plotControlsButton) and H over
%   the plot (onArtViewInput, onVizInput) call it. The plot's keys work
%   either way. Each tab keeps its own state while the app is open.
%
%   See also plotControlsButton, buildArtifactsTab, buildVisualizeTab.
arguments
    obj
    which (1,1) string {mustBeMember(which, ["artifacts" "visualize"])}
    on = []
end
if which == "artifacts"
    b = obj.ArtControlsButton;
else
    b = obj.VizControlsButton;
end
U = b.UserData;
block = U.block;
col = block.Parent;   % the plot's column: the controls, the note, the plot, the overview
if isempty(on)
    on = ~logical(block.Visible);
end
on = logical(on);
block.Visible = on;
if on
    col.RowHeight{block.Layout.Row} = 'fit';
    b.Parent = U.home;
    b.Layout.Row = 1;
    b.Layout.Column = numel(U.home.ColumnWidth);   % the right end
    col.ColumnWidth{2} = 0;
    col.ColumnSpacing = 0;
    b.Icon = buttonIcon("hideControls");
    b.Tooltip = "Hide controls: fold away the controls above the plot, so that the plot takes " + ...
        "their height (H over the plot).";
else
    col.RowHeight{block.Layout.Row} = 0;
    b.Parent = col;
    b.Layout.Row = U.noteRow;
    b.Layout.Column = 2;
    col.ColumnWidth{2} = 30;
    col.ColumnSpacing = 6;
    b.Icon = buttonIcon("showControls");
    b.Tooltip = "Show controls: the controls above the plot, hidden (H over the plot). " + ...
        "The plot's keys and mouse work without them.";
end
end
