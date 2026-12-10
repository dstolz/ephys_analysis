function onManualArtifacts(obj)
%onManualArtifacts  Open the Manual periods window: the active dataset's manual periods, marked on the Artifacts plot.
%   The Artifacts tab's Manual periods... button (and the Visualize tab's
%   Mark manual periods). The window lists the active dataset's manual
%   periods (EphysDataset.ManualArtifacts, saved in its manifest) in
%   recording seconds, and holds Mark artifacts and Clear all
%   (onClearManualArtifacts). With Mark artifacts on, a drag over the
%   Artifacts tab's plot marks a period and a click on a purple one removes
%   it (onArtViewInput), so the window never blocks the app.
%
%   Keep on top of the app (ticked by default) keeps the window in front of
%   the app (WindowStyle "alwaysontop"), so it stays in view while the plot
%   is used; unticked, the app can cover it (WindowStyle "normal"). Either
%   way the app stays usable. The choice is kept (preference
%   ManualDialogOnTop), and so is where the window was left
%   (ManualDialogPosition; the first time, the app's bottom-left corner,
%   over the settings and clear of the plot).
%
%   The window follows the active dataset (refreshManualArtifactsTable
%   fills it). Esc in it turns marking off, as over the plot. Closing it,
%   or the app, turns Mark artifacts off (closeManualArtifactsDialog).
%   Called while the window is open, it brings it to the front.
%
%   See also refreshManualArtifactsTable, closeManualArtifactsDialog,
%   onArtViewInput, onClearManualArtifacts, buildArtifactsTab.

fig = obj.ArtManualDialog;
if ~isempty(fig) && isvalid(fig)
    figure(fig);   % to the front
    return
end

prefs = obj.PrefGroup;
onTop = true;
if AppPrefs.ispref(prefs, 'ManualDialogOnTop')
    v = AppPrefs.getpref(prefs, 'ManualDialogOnTop');
    if isscalar(v) && (islogical(v) || isnumeric(v))
        onTop = logical(v);
    end
end
pos = [];
if AppPrefs.ispref(prefs, 'ManualDialogPosition')
    pos = AppPrefs.getpref(prefs, 'ManualDialogPosition');
end
if ~(isnumeric(pos) && numel(pos) == 4 && all(isfinite(pos)) && all(pos(3:4) > 0))
    p = obj.Fig.Position;
    pos = [p(1) + 20, p(2) + 40, 400, 440];   % over the settings column, clear of the plot
end
fig = uifigure("Name", "Manual periods", "Visible", "off", "Tag", "ManualArtifactsDialog", ...
    "Position", fitToScreen(double(reshape(pos, 1, 4))), "WindowStyle", windowStyle(onTop));
fig.CloseRequestFcn = @(~, ~) closeManualArtifactsDialog(obj);
fig.WindowKeyPressFcn = @(~, evt) dialogKey(obj, evt);
% It goes with the app's figure, however that goes (onClose closes it
% first, keeping where it was); the listener lives as long as the window.
fig.UserData = listener(obj.Fig, 'ObjectBeingDestroyed', @(~, ~) deleteIfValid(fig));
obj.ArtManualDialog = fig;

g = uigridlayout(fig, [5 2]);
g.RowHeight = {'fit', 'fit', '1x', 30, 'fit'};
g.ColumnWidth = {'1x', 'fit'};
g.Padding = [10 10 10 10];
g.RowSpacing = 6;
obj.ArtManualLabel = uilabel(g, "Text", "", "FontWeight", "bold", "WordWrap", "on");
obj.ArtManualLabel.Layout.Row = 1; obj.ArtManualLabel.Layout.Column = [1 2];
intro = uilabel(g, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Turn on Mark artifacts, then drag over the Artifacts plot to mark a period (purple); click a purple " + ...
    "period to remove it. Esc turns marking off. Go to (s) above the plot shows any stretch of the " + ...
    "recording. A run erases these periods from the .bin and the signals, whether or not automatic " + ...
    "detection is on.");
intro.Layout.Row = 2; intro.Layout.Column = [1 2];
obj.ArtManualTable = uitable(g, "ColumnName", {'Start (s)', 'End (s)', 'Duration (s)'}, ...
    "ColumnWidth", {'1x', '1x', '1x'}, "RowName", {});
obj.ArtManualTable.Layout.Row = 3; obj.ArtManualTable.Layout.Column = [1 2];
makeSortable(obj, obj.ArtManualTable);
% Mark artifacts takes the row's width (its text grows while it is on); Clear all, which
% cannot be undone, is apart at the right end. Both carry icons (buttonIcon).
obj.ArtMarkButton = uibutton(g, "state", "Text", "Mark artifacts: off", "Icon", buttonIcon("manualPeriods"), ...
    "Enable", "off", ...
    "Tooltip", ["Toggle manual marking on the Artifacts plot. When on: drag over the plot to mark a period " ...
        "(purple); click a purple period to remove it (Esc turns it off). The plot shows a detected " ...
        "artifact, or any stretch of the recording with Go to (s). Periods are saved to the " ...
        "dataset's manifest and erased from the .bin and the signals by a run."], ...
    "ValueChangedFcn", @(src, ~) obj.onArtViewInput("mark", src.Value));
obj.ArtMarkButton.Layout.Row = 4; obj.ArtMarkButton.Layout.Column = 1;
obj.ArtManualClearButton = uibutton(g, "Text", "Clear all", "Icon", buttonIcon("clear"), "Tooltip", ...
    "Remove every period you marked by hand on this dataset (asks first; this cannot be undone).", ...
    "ButtonPushedFcn", @(~,~) obj.onClearManualArtifacts());
obj.ArtManualClearButton.Layout.Row = 4; obj.ArtManualClearButton.Layout.Column = 2;
obj.ArtManualOnTopCheckBox = uicheckbox(g, "Text", "Keep on top of the app", "Value", onTop, ...
    "Tooltip", "Keep this window in front of the app while you mark on the plot; the app stays usable " + ...
    "either way. Untick to let the app cover it.", ...
    "ValueChangedFcn", @(src, ~) setOnTop(obj, src.Value));
obj.ArtManualOnTopCheckBox.Layout.Row = 5; obj.ArtManualOnTopCheckBox.Layout.Column = [1 2];
styleButton(obj.ArtMarkButton);
styleButton(obj.ArtManualClearButton, "danger");

% What the window shows: the active dataset's periods (the plot redrawn,
% which sets Mark artifacts' Enable), and Mark artifacts as the drag mode is.
obj.refreshManualArtifactsTable();
M = obj.ArtView.mark;
obj.onArtViewInput("mark", M.on && M.kind == "mark");
fig.Visible = "on";
end


function s = windowStyle(onTop)
% The window's style: in front of the app, or not; never modal.
if onTop
    s = "alwaysontop";
else
    s = "normal";
end
end


function setOnTop(obj, tf)
% Keep on top of the app: the window's style now, and the choice for the next one.
obj.ArtManualDialog.WindowStyle = windowStyle(tf);
AppPrefs.setpref(obj.PrefGroup, 'ManualDialogOnTop', logical(tf));
end


function deleteIfValid(fig)
% The window, deleted unless it is gone already.
if isvalid(fig)
    delete(fig);
end
end


function dialogKey(obj, evt)
% Esc in the window turns marking (or Measure) off, as it does over the plot.
if string(evt.Key) == "escape" && obj.ArtView.mark.on
    obj.onArtViewInput("stop", []);
end
end
