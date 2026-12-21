function populateDatasetPickers(obj)
%populateDatasetPickers  Fill the Dataset menu and every tab's Dataset box from the scanned project.
%   One "All datasets" menu item per dataset; the ticked datasets at the
%   top of the menu and in every tab's Dataset box are listed again
%   (refreshDatasetMenu, refreshDatasetPickers), since the datasets changed. The active dataset
%   stays active when it still exists (else the first one does), and the
%   views of per-dataset results are reset, since the datasets were rebuilt,
%   and the Review tab's Datasets table reads every dataset's sort again.
%   An unticked dataset picked under "All datasets" while a tab with a
%   Dataset box is shown opens the Project tab, where its row is
%   highlighted: the boxes list only the ticked datasets (keepActiveTicked).
obj.ReviewDatasetStats(:) = [];
delete(obj.DatasetMenuItems(isvalid(obj.DatasetMenuItems)));
obj.DatasetMenuItems = matlab.ui.container.Menu.empty(1, 0);

n = 0;
if ~isempty(obj.Project); n = obj.Project.NumDatasets; end
if n == 0
    obj.DatasetAllMenu.Enable = "off";
    obj.refreshDatasetMenu();
    obj.selectDataset(0, Reset=true);
    return
end

names = [obj.Project.Datasets.Name];
for k = 1:n
    % Double any '&' so it shows literally instead of underlining the next
    % character as a mnemonic.
    obj.DatasetMenuItems(k) = uimenu(obj.DatasetAllMenu, "Text", strrep(names(k), "&", "&&"), ...
        "MenuSelectedFcn", @(~,~) pickedFromAll(obj, k));
end
obj.DatasetAllMenu.Enable = "on";
obj.refreshDatasetMenu();

idx = obj.SelectedDatasetIdx;
if idx < 1 || idx > n; idx = 1; end
obj.selectDataset(idx, Reset=true);
end


function pickedFromAll(obj, k)
%pickedFromAll  An "All datasets" menu item: make dataset K active.
%   The Dataset boxes list only the ticked datasets, so an unticked one
%   picked while a tab with a box is shown (datasetBoxTabShown) is shown
%   on the Project tab.
if ismember(k, obj.selectedDatasetIndices()) || ~datasetBoxTabShown(obj)
    obj.selectDataset(k);
else
    obj.selectTab(obj.TabProject);   % first: the tab left never loads it (Visualize)
    obj.selectDataset(k);
    obj.setStatus(obj.Project.Datasets(k).Name + " is not ticked, so it is shown here: " + ...
        "the Dataset boxes list only the ticked datasets. Tick it to work on it on the other tabs.");
end
end
