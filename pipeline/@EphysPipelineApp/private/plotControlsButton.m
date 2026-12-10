function b = plotControlsButton(obj, which, home, block, noteRow)
%plotControlsButton  The Hide controls button of a plot's column (Artifacts, Visualize).
%   B = plotControlsButton(OBJ, WHICH, HOME, BLOCK, NOTEROW) makes the icon
%   button that folds BLOCK, the grid of the controls above the plot, away
%   and back (showPlotControls; H over the plot does the same). It is made
%   in HOME, the controls' row it sits in while they are shown; while they
%   are hidden it sits in the column's second column, on row NOTEROW,
%   beside the note under the controls. WHICH is "artifacts" or
%   "visualize". Its UserData keeps where it goes.
%
%   See also showPlotControls, buildArtifactsTab, buildVisualizeTab.
b = uibutton(home, "Text", "", "Icon", buttonIcon("hideControls"), ...
    "Tooltip", "Hide controls: fold away the controls above the plot, so that the plot takes their height (H over the plot).", ...
    "ButtonPushedFcn", @(~, ~) obj.showPlotControls(which));
b.UserData = struct('block', block, 'home', home, 'noteRow', noteRow);
end
