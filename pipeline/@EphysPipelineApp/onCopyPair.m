function onCopyPair(obj)
%onCopyPair  Pair the selected recording with the selected ePsych file (pairCopySessions).
%   Select the recording folder's row and the row of the ePsych file that
%   belongs to it (Ctrl-click), then Pair. The paired row is ticked and its
%   last copy result cleared; Unpair / unstitch puts the rows back.

M = obj.mergeCopyRows("Pair a recording with an ePsych file", ...
    "Select the recording folder's row and the row of its ePsych file (Ctrl-click), then Pair.", @pairCopySessions);
if isempty(M); return; end
[~, name, ext] = fileparts(M.RecordingDir);
[~, eName, eExt] = fileparts(M.EpsychFile);
obj.copyLog(sprintf("Paired %s: %s", M.RecordingDir, M.Note));
obj.setStatus(sprintf("Copy: paired %s with %s.", eName + eExt, name + ext), ...
    "The paired row is ticked; Preview or Copy selected.");
end
