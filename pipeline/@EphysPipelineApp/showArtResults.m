function showArtResults(obj, on)
%showArtResults  Show or hide the Artifacts tab's right column.
%   showArtResults(OBJ, true) shows the column of the Preview and Selection
%   tabs (ArtResultTabs); showArtResults(OBJ, false) hides it, and its
%   width goes to the plot. The Preview / Selection button at the right end
%   of the plot's top row (ArtResultsButton) calls it and follows it.
%   Hidden when the app opens (buildArtifactsTab); a Measure drag shows it,
%   since the stretch's scores are on the Selection tab (onArtViewInput).
on = logical(on);
obj.ArtResultsButton.Value = on;
obj.ArtResultTabs.Visible = on;
g = obj.ArtResultTabs.Parent;   % the tab's three columns
if on
    g.ColumnWidth{3} = 350;
else
    g.ColumnWidth{3} = 0;
end
end
