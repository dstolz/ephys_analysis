function stylePhyButton(b, folder, text)
%stylePhyButton  An "Open in phy" button B as phy left sorted-output FOLDER.
%   Curated in phy (EphysDataset.phyStatus: a save that labeled, merged or
%   split a cluster): green ("confirm"), "Open in phy (curated)", and the
%   save time in the tooltip. Otherwise, or for FOLDER "" (no sort), the
%   ordinary look and text. With TEXT, B reads TEXT either way (a short
%   button: the color and the tooltip say it is curated). Used by the Sorting and Visualize tabs
%   (refreshSortingLabel) and the Review tab (loadReviewResults,
%   syncReviewDataset).
if isempty(b) || ~isvalid(b); return; end
if nargin < 3; text = ["Open in phy", "Open in phy (curated)"]; end   % not curated, curated
p = struct('modified', false);
if string(folder) ~= ""; p = EphysDataset.phyStatus(folder); end
if p.modified
    styleButton(b, "confirm");
    b.Text = text(end);
    b.Tooltip = "Curated in phy (saved " + string(datetime(p.saved, 'Format', 'yyyy-MM-dd HH:mm')) + ...
        "). Opens the sorted output in phy's template-gui.";
else
    styleButton(b);
    b.Text = text(1);
    b.Tooltip = "Not curated in phy yet. Opens the sorted output in phy's template-gui.";
end
end
