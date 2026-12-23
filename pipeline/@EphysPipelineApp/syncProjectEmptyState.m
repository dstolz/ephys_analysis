function syncProjectEmptyState(obj)
%syncProjectEmptyState  Show the "No project is loaded yet" card until a project is scanned, the datasets table after.
%   The card (buildProjectTab) offers Choose project root... and Try with
%   made-up data; the table takes its place once the project holds a dataset.
%   After a scan that found nothing, the card says so and names the folder.
if isempty(obj.ProjectEmptyPanel) || ~isvalid(obj.ProjectEmptyPanel); return; end
empty = isempty(obj.Project) || obj.Project.NumDatasets == 0;
heading = "No project is loaded yet.";
advice = "Choose the folder that holds your recordings (the project root) and the app lists them here. Or try it first on made-up data.";
if empty && ~isempty(obj.Project)
    heading = "No recordings found under " + obj.Project.Root;
    advice = "Choose the folder that holds the recordings, or tick Recursive, then press Scan.";
    if obj.Project.Recursive
        advice = "Choose the folder that holds the recordings, then press Scan.";
    end
end
set(findall(obj.ProjectEmptyPanel, "Tag", "ProjectEmptyHeading"), "Text", heading);
set(findall(obj.ProjectEmptyPanel, "Tag", "ProjectEmptyText"), "Text", advice);
obj.ProjectEmptyPanel.Visible = empty;
if ~isempty(obj.DatasetsTable) && isvalid(obj.DatasetsTable)
    obj.DatasetsTable.Visible = ~empty;
end
end
