function refreshManualArtifactsTable(obj)
%refreshManualArtifactsTable  Show the active dataset's manual periods: their count, and their list in the Manual periods window.
%   The Artifacts tab's Manual periods... button counts them; the Manual
%   periods window (onManualArtifacts), while it is open, lists them and
%   names the dataset. The artifact viewer is redrawn too, as it shades
%   them, or with no window drawn the strip of the whole recording under it.
if isempty(obj.ArtManualButton) || ~isvalid(obj.ArtManualButton); return; end
if ~isempty(obj.ArtView.win)
    obj.drawArtifactView();
else
    obj.drawArtifactOverview();
end
d = obj.currentDataset();
if isempty(d)
    iv = zeros(0, 2);
    obj.ArtManualButton.Text = "Manual periods...";
else
    iv = d.ManualArtifacts;
    obj.ArtManualButton.Text = sprintf("Manual periods (%d)...", size(iv, 1));
end
fig = obj.ArtManualDialog;
if isempty(fig) || ~isvalid(fig); return; end
if isempty(d)
    fig.Name = "Manual periods";
    obj.ArtManualLabel.Text = "Manual periods (scan a project first)";
else
    fig.Name = "Manual periods: " + d.Name;
    obj.ArtManualLabel.Text = sprintf("Manual periods of %s (%d, saved in its manifest)", d.Name, size(iv, 1));
end
if isempty(iv)
    obj.ArtManualTable.Data = {};
else
    obj.ArtManualTable.Data = [iv(:, 1), iv(:, 2), iv(:, 2) - iv(:, 1)];
end
end
