function onUnstitchRecording(obj, idx, opts)
%onUnstitchRecording  Undo the stitch of a dataset (Dataset > Unstitch recording...).
%   obj.onUnstitchRecording() works on the dataset of the row selected in
%   the Project table, the active one when none is selected. After asking,
%   its recordings are datasets of their own again (unstitchRecordings) and
%   the project is scanned again (rescanReplaced). Nothing is deleted:
%   stitching the same recordings again brings the stitched dataset back
%   with its manifest and outputs. Refused while a run is going.
%   obj.onUnstitchRecording(IDX) works on dataset IDX.
%
%   Name-value: Confirm, as for onStitchRecordings.
%
%   See also unstitchRecordings, onStitchRecordings.
arguments
    obj (1,1) EphysPipelineApp
    idx (1,:) double = selectedRowDatasets(obj)
    opts.Confirm function_handle = function_handle.empty
end
title = "Unstitch recording";
confirm = opts.Confirm;
if isempty(confirm); confirm = @(varargin) askStitch(obj, varargin{:}); end
if obj.refuseWhileRunning(title); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject(title);
    return
end
if isempty(idx); idx = obj.SelectedDatasetIdx; end
idx = unique(idx(idx >= 1 & idx <= obj.Project.NumDatasets));
if ~isscalar(idx) || ~isfile(fullfile(obj.Project.Datasets(idx).Folder, EphysReader.StitchFile))
    AppDialog.alert(obj.Fig, "Select the row of one stitched dataset in the Project table.", title);
    return
end
d = obj.Project.Datasets(idx);
msg = "Unstitch " + d.Name + "?" + newline + newline + ...
    "Its recordings are listed as datasets of their own again. Nothing is deleted: the stitched dataset's manifest, " + ...
    "tags, trial pairing and outputs stay on disk, and stitching the same recordings again brings them back.";
if ~confirm(msg, title, "Unstitch"); obj.setStatus("Unstitch canceled; nothing was changed.", ""); return; end
try
    folders = unstitchRecordings(d);
catch ME
    stitchRefused(obj, title, "unstitch " + d.Name, ME);
    return
end
obj.rescanReplaced(idx, folders, "Unstitched " + d.Name + ".", "");
end
