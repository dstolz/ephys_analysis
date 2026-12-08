function closeManualArtifactsDialog(obj)
%closeManualArtifactsDialog  Close the Manual periods window: Mark artifacts off, where it was left kept.
%   closeManualArtifactsDialog(OBJ) turns Mark artifacts off, since its
%   button goes with the window (Measure, on the tab, is left as it is),
%   keeps the window's position for the next one (preference
%   ManualDialogPosition), and deletes the window. Nothing happens when it
%   is not open.
%
%   The window's close box calls it, and so does onClose.
%
%   See also onManualArtifacts, onArtViewInput.
fig = obj.ArtManualDialog;
if isempty(fig) || ~isvalid(fig)
    return
end
M = obj.ArtView.mark;
if M.on && M.kind == "mark"
    obj.onArtViewInput("stop", []);
end
AppPrefs.setpref(obj.PrefGroup, 'ManualDialogPosition', fig.Position);
delete(fig);
obj.ArtManualDialog = [];
end
