function onUseDataset(obj)
%onUseDataset  Take the recording rows from a dataset's ChannelNumbers.
%   From the pipeline app: pick one of the project's datasets.
%   Standalone: choose a recording folder, read as an EphysDataset.
d = EphysDataset.empty;
if ~isempty(obj.App) && isvalid(obj.App) && ~isempty(obj.App.Project) && obj.App.Project.NumDatasets > 0
    D = obj.App.Project.Datasets;
    items = strings(1, numel(D));
    for k = 1:numel(D)
        items(k) = sprintf("%s (%d channels)", D(k).Name, numel(D(k).ChannelNumbers));
    end
    [k, ok] = ChannelMapperApp.pickFromList(obj.Fig, 'Recording rows from a dataset', items, ...
        'The dataset whose channels (in recording order) are the rows:');
    if ~ok
        return
    end
    d = D(k);
else
    folder = uigetdir('', 'Choose a recording folder');
    figure(obj.Fig);
    if isequal(folder, 0)
        return
    end
    obj.setStatus("Reading " + folder + " ...", false);
    drawnow;
    try
        d = EphysDataset(folder);
    catch ME
        obj.setStatus("Could not read the recording: " + ME.message, true);
        return
    end
end
obj.useDataset(d);
end
