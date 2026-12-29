function onCopyUnstitch(obj)
%onCopyUnstitch  Put the selected rows paired or stitched by hand back as findCopySessions found them.
%   The rows holding the recording folder and its ePsych files come back
%   from CopyFound with their pairing status; paired rows are ticked again.
%   A row that Find sessions paired itself is left alone.

T = obj.CopySessions;
title = "Unpair / unstitch";
F = obj.CopyFound;
sel = [];
if ~isempty(T)
    sel = unique(obj.CopyTable.Selection(:));
    sel = sel(sel <= height(T));
    byHand = T.Status(sel) == "stitched";
    for k = find(T.Status(sel) == "paired").'
        byHand(k) = ~any(F.Status == "paired" & F.RecordingDir == T.RecordingDir(sel(k)) ...
            & F.EpsychFile == T.EpsychFile(sel(k)));
    end
    sel = sel(byHand);
end
if isempty(sel)
    uialert(obj.Fig, "Select a row you paired or stitched by hand.", title);
    return
end

back = false(height(F), 1);
for r = sel.'
    back = back | (F.RecordingDir ~= "" & F.RecordingDir == T.RecordingDir(r)) ...
        | (F.EpsychFile ~= "" & ismember(F.EpsychFile, [T.EpsychFile(r); T.StitchFiles{r}]));
end
keep = true(height(T), 1);
keep(sel) = false;
restored = F(back, :);

U = [T(keep, :); restored];
ticked = [obj.CopyTicked(keep); restored.Status == "paired"];
copyStatus = [obj.CopyStatus(keep); strings(height(restored), 1)];
message = [obj.CopyMessage(keep); strings(height(restored), 1)];

% in time order, as findCopySessions lists them
t = U.RecordingTime;
t(isnat(t)) = U.EpsychTime(isnat(t));
[~, order] = sort(t);
obj.CopySessions = U(order, :);
obj.CopyTicked = ticked(order);
obj.CopyStatus = copyStatus(order);
obj.CopyMessage = message(order);
obj.refreshCopyTable();

obj.copyLog(sprintf("Unpaired or unstitched %d row(s): %s", numel(sel), strjoin(T.RecordingDir(sel), ", ")));
obj.setStatus(sprintf("Copy: %s", obj.CopySummaryLabel.Text), "");
end
