function onCopyStitch(obj)
%onCopyStitch  Merge the selected source rows into one recording with stitched ePsych files (stitchCopySessions).
%   Select the recording folder's row and the rows of the ePsych files recorded
%   during it (Ctrl- or Shift-click), then Stitch. The stitched row is ticked
%   and its last copy result cleared; Unpair / unstitch puts the rows back.

M = obj.mergeCopyRows("Stitch ePsych files", ...
    "Select the recording folder's row and the rows of its ePsych files (Ctrl-click), then Stitch.", @stitchCopySessions);
if isempty(M); return; end
[~, name, ext] = fileparts(M.RecordingDir);
obj.copyLog(sprintf("Stitched %s: %s", M.RecordingDir, M.Note));
obj.setStatus(sprintf("Copy: stitched %d ePsych files with %s.", numel(M.StitchFiles{1}), name + ext), ...
    "The stitched row is ticked; Preview or Copy selected.");
end
