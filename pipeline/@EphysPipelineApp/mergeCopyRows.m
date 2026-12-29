function M = mergeCopyRows(obj, title, ask, mergeFcn)
%mergeCopyRows  Make the Copy table's selected rows one session, and tick it.
%   M = mergeCopyRows(obj, TITLE, ASK, MERGEFCN) calls MERGEFCN
%   (stitchCopySessions or pairCopySessions) on the selected rows, carries
%   the other rows' ticks and copy results along, selects the merged row
%   and returns it (a one-row table). M is [] when nothing was merged, and
%   an alert titled TITLE has said why (ASK: with fewer than two rows
%   selected).
M = [];
T = obj.CopySessions;
if isempty(T) || height(T) == 0
    uialert(obj.Fig, "Find sessions first.", title);
    return
end
sel = unique(obj.CopyTable.Selection(:));
sel = sel(sel <= height(T));
if numel(sel) < 2
    uialert(obj.Fig, ask, title);
    return
end
try
    [S, row, kept] = mergeFcn(T, sel);
catch ME
    uialert(obj.Fig, ME.message, title);
    return
end

M = S(row, :);
obj.CopySessions = S;
obj.CopyTicked = obj.CopyTicked(kept);
obj.CopyStatus = obj.CopyStatus(kept);
obj.CopyMessage = obj.CopyMessage(kept);
obj.CopyTicked(row) = true;
obj.CopyStatus(row) = "";
obj.CopyMessage(row) = "";
obj.refreshCopyTable();   % in the remembered sort, which may move the row
obj.CopyTable.Selection = find(obj.CopySessions.RecordingDir == M.RecordingDir, 1);
end
