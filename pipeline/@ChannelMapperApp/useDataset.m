function ok = useDataset(obj, d)
%useDataset  Take the recording rows from the EphysDataset D (no dialogs).
%   The rows are D.ChannelNumbers. For an Intan recording from two or more
%   ports, whose numbers repeat, they are told apart by port with the
%   chain's headstages and channel offsets (ChannelMap.portNumbers). OK is
%   false, the rows stay as they were and the status line says why when D
%   has no channel numbers, or its channels cannot be told apart.
ok = false;
if isempty(d.ChannelNumbers)
    obj.setStatus("The dataset " + d.Name + " has no channel numbers yet (scan it first).", true);
    return
end
cells = zeros(0, 1);
if obj.HeadstageId ~= "" && obj.Bank.has(obj.HeadstageId)
    F = obj.Bank.get(obj.HeadstageId).Faces;
    for k = 1:numel(F)
        cells = [cells; str2double(F(k).Cells(:))]; %#ok<AGROW>
    end
end
[nums, why] = ChannelMap.portNumbers(d.ChannelNumbers, d.NativeNames, cells, obj.Offsets);
if why ~= ""
    obj.setStatus("Rows not taken from " + d.Name + ". " + why, true);
    return
end
obj.setRows("dataset", nums, d.Name);
obj.setStatus(sprintf('Rows from %s: %d channels.', d.Name, numel(nums)), false);
ok = true;
end
