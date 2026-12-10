function buildFlowTab(obj)
%buildFlowTab  Flow tab: a flow chart of the processing the working config does.
%   The View drop-down picks what it draws (a preference, DiagramView; the
%   overview by default):
%   - Every parameter (flowChartHTML): one tree from the raw recording, a
%     branch per step that reads it (Artifacts, Signals, Spikes; Sorting,
%     and Signals / Spikes while they erase the periods, hang from the
%     artifact periods), drawn top-down through every filter / reference / detection stage
%     with its parameters to the files written, with the steps that read
%     those files instead hanging from them (sorted units under Sorting,
%     Export under the Signals extract). The Layout drop-down switches to a
%     tree per step instead (then the steps that read their outputs as
%     downstream trees); it is a preference (DiagramLayout).
%   - Data-flow overview (flowOverviewHTML): every step as one box with the
%     files it writes, and an arrow from each input or file to every step
%     that reads it. Layout does not apply.
%   The Direction drop-down draws either view from top to bottom (the default)
%   or from left to right; it is a preference (DiagramDirection).
%   The Hide unused box (a preference, DiagramHideUnused) leaves out what the
%   working config does not use, in either view.
%   Shown in an HTML component; refreshed when the tab is shown and whenever
%   the config changes while it is (syncStepEnableStates). Clicking a box
%   opens the setting it draws (onFlowNavigate). The page zooms (its buttons,
%   the mouse wheel) and pans (a drag) in place (flowZoom); each view keeps
%   its zoom across redraws for the session (FlowZoom).

g = uigridlayout(obj.TabFlow, [2 1]);
g.RowHeight = {'fit', '1x'};
g.Padding   = [10 10 10 10];

% The bar, in the order it is used: Refresh (an icon), what to draw (View,
% Layout, Direction, Hide unused), the summary of what is drawn, which takes
% the room left, and at the right end the two buttons that write the chart
% out (Save as HTML..., Open in Browser).
bar = uigridlayout(g, [1 11]);
bar.Layout.Row = 1;
bar.ColumnWidth = {34, 'fit', 160, 'fit', 130, 'fit', 130, 'fit', '1x', 'fit', 'fit'};
bar.RowHeight   = {30};
bar.Padding     = [0 0 0 0];
bar.ColumnSpacing = 8;   % leaves the summary the room it had before the buttons took icons
obj.FlowRefreshButton = uibutton(bar, "Text", "", "Icon", buttonIcon("redraw"), ...
    "Tooltip", "Refresh: draw the diagram again from the working config.", ...
    "ButtonPushedFcn", @(~,~) obj.refreshFlowChart());
uilabel(bar, "Text", "View:", "HorizontalAlignment", "right");
obj.FlowViewDropDown = uidropdown(bar, "Items", ["Every parameter", "Data-flow overview"], ...
    "ItemsData", ["detail", "overview"], "Value", "overview", ...
    "Tooltip", "Every step with all its parameters, or an overview of how the data flows from step to step.", ...
    "ValueChangedFcn", @(~,~) obj.onFlowViewChanged());
uilabel(bar, "Text", "Layout:", "HorizontalAlignment", "right");
obj.FlowLayoutDropDown = uidropdown(bar, "Items", ["One tree", "Tree per step"], ...
    "ItemsData", ["tree", "steps"], "Value", "tree", ...
    "Tooltip", "One tree from the raw recording, or a tree of its own for each step (Every parameter view).", ...
    "ValueChangedFcn", @(~,~) obj.onFlowLayoutChanged());
uilabel(bar, "Text", "Direction:", "HorizontalAlignment", "right");
obj.FlowDirectionDropDown = uidropdown(bar, "Items", ["Top to bottom", "Left to right"], ...
    "ItemsData", ["vertical", "horizontal"], "Value", "vertical", ...
    "Tooltip", "Draw the flow from top to bottom, or from left to right.", ...
    "ValueChangedFcn", @(~,~) obj.onFlowLayoutChanged());
obj.FlowHideCheckBox = uicheckbox(bar, "Text", "Hide unused", "Value", false, ...
    "Tooltip", "Leave out the steps, stages, files and arrows the working config does not use.", ...
    "ValueChangedFcn", @(~,~) obj.onFlowHideChanged());
obj.FlowSummaryLabel = uilabel(bar, "Text", "", "FontColor", [0.4 0.4 0.4]);
obj.FlowSaveButton = uibutton(bar, "Text", "Save as HTML...", "Icon", buttonIcon("save"), ...
    "Tooltip", "Write the chart as a standalone .html file (opens in any browser, prints to PDF).", ...
    "ButtonPushedFcn", @(~,~) obj.onSaveFlowChart());
obj.FlowOpenButton = uibutton(bar, "Text", "Open in Browser", "Icon", buttonIcon("browser"), ...
    "Tooltip", "Open the chart in your default web browser.", ...
    "ButtonPushedFcn", @(~,~) obj.onOpenFlowChartInBrowser());

obj.FlowHTML = uihtml(g, "HTMLEventReceivedFcn", @(~, evt) obj.onFlowNavigate(evt));
obj.FlowHTML.Layout.Row = 2;
end
