function onFilterChanged(obj)
%onFilterChanged  A filter over the datasets table changed: show the rows it
%   keeps, then take the filters into the config (Project.Filters), which
%   Save writes and opening the config restores.
obj.refreshDatasetsTable();
obj.onConfigChanged();
end
