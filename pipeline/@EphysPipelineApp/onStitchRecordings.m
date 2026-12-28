function onStitchRecordings(obj, idx, opts)
%onStitchRecordings  Make the selected recordings one dataset, or undo that (Project tab: Stitch...).
%   obj.onStitchRecordings() (Stitch... and Dataset > Stitch recordings...)
%   works on the datasets of the rows selected in the Project table, ticked
%   or not. Two or more recordings are joined, in time order, into one
%   stitched dataset (stitchRecordings), for a session that was interrupted
%   and restarted: a dialog first lists them with their start times, the
%   time between them, their ePsych files and what to check. Nothing is
%   stitched on its own: only this command does it.
%
%   With one stitched dataset selected it offers to unstitch it
%   (onUnstitchRecording), as Dataset > Unstitch recording... does.
%   obj.onStitchRecordings(IDX) works on datasets IDX.
%
%   Afterwards the project is scanned again, which lists the stitched
%   dataset in place of its recordings (rescanReplaced); it is made active,
%   and ticked when one of them was. Refused while a run is going.
%
%   Name-value: Confirm, the function that asks, Confirm(message, title,
%   button) -> true to go on (default: a uiconfirm on the window). Tests
%   pass a stand-in.
%
%   See also stitchRecordings, onUnstitchRecording, onEditTags, onScan.
arguments
    obj (1,1) EphysPipelineApp
    idx (1,:) double = selectedRowDatasets(obj)
    opts.Confirm function_handle = function_handle.empty
end
title = "Stitch recordings";
confirm = opts.Confirm;
if isempty(confirm); confirm = @(varargin) askStitch(obj, varargin{:}); end
if obj.refuseWhileRunning(title); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject(title);
    return
end
idx = unique(idx(idx >= 1 & idx <= obj.Project.NumDatasets));
root = obj.Project.Root;
if EphysDataset.pathKey(string(obj.RootPathField.Value)) ~= EphysDataset.pathKey(root)
    AppDialog.alert(obj.Fig, "The project root was changed after the last scan. Press Scan first.", title);
    return
end
ds = obj.Project.Datasets(idx);
if isscalar(ds) && isfile(fullfile(ds.Folder, EphysReader.StitchFile))
    obj.onUnstitchRecording(idx, Confirm=opts.Confirm);
    return
end
if numel(ds) < 2
    AppDialog.alert(obj.Fig, "Select the rows of the recordings to join in the Project table (Ctrl+click), at least two, " + ...
        "then press Stitch... To undo a stitch, select the stitched dataset's row.", title);
    return
end

% a recording in the root itself: the stitched folder goes into the root, where a scan finds it
parent = "";
if any(arrayfun(@(i) obj.Project.datasetKey(i) == ".", idx)); parent = root; end
try
    S = stitchRecordings(ds, DryRun=true, Parent=parent);
catch ME
    stitchRefused(obj, title, "stitch these recordings", ME);
    return
end
if ~confirm(describe(S), title, "Stitch"); obj.setStatus("Stitch canceled; nothing was changed.", ""); return; end
try
    S = stitchRecordings(ds, Parent=parent);
catch ME
    stitchRefused(obj, title, "stitch these recordings", ME);
    return
end
obj.rescanReplaced(idx, S.folder, sprintf("Stitched %d recordings into %s.", numel(S.parts), S.name), ...
    "Review its trial pairing on the Trials tab.");
end


function msg = describe(S)
%describe  The dialog's text: the recordings in order, what happens, and what to check.
n = numel(S.parts);
lines = sprintf("Join these %d recordings into one dataset, %s?", n, S.name);
lines(end + 1) = "";
for k = 1:n
    p = S.parts(k);
    if k > 1; lines(end + 1) = "     gap of " + timeText(p.gap_before_s); end %#ok<AGROW>
    f = "no ePsych file";
    if p.behavior_file ~= ""
        [~, a, e] = fileparts(p.behavior_file);
        f = a + e;
    end
    lines(end + 1) = k + ". " + p.name + ": started " + string(p.start, "yyyy-MM-dd HH:mm:ss") + ...
        ", lasted " + timeText(p.duration_s) + ", " + f; %#ok<AGROW>
end
lines = [lines, "", "The project then lists the stitched dataset in place of these recordings. The raw files stay where " + ...
    "they are, unchanged: keep their folders. Outputs already made from the single recordings are not used.", ...
    "To undo it, use Dataset > Unstitch recording..."];
if S.reused
    lines = [lines, "", "These recordings were stitched before: that dataset is taken up again, with its manifest and outputs."];
end
if ~isempty(S.warnings)
    lines = [lines, "", "Check first:", "• " + S.warnings];
end
msg = strjoin(lines, newline);
end


function s = timeText(sec)
%timeText  A duration as h:mm:ss.
s = string(seconds(round(sec)), "hh:mm:ss");
end
