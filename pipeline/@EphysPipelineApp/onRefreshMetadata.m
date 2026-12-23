function onRefreshMetadata(obj)
%onRefreshMetadata  Force re-parse of headers for all datasets, then refresh.
%   Every recording file is opened again, also one the RecordingFileIndex
%   holds as unchanged since a scan read it (a scan opens only the files
%   that are new or changed); what is read replaces the index's entries.
%   Datasets whose metadata could not be read (an error, or no recording
%   files found) keep what was read before and are named in an alert and the
%   status bar. Cancel on the progress dialog stops before the next dataset.

if obj.refuseWhileRunning("Refresh metadata"); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject("Refresh metadata");
    return
end

fresh = RecordingFileIndex.bypass();
n = obj.Project.NumDatasets;
dlg = uiprogressdlg(obj.Fig, "Title", "Refreshing metadata", "Value", 0, "Cancelable", "on");
clock = ProgressClock();
failed = strings(1, 0);   % "name: why" of the datasets that could not be read
nDone = 0;
for i = 1:n
    if dlg.CancelRequested; break; end
    dlg.Value = (i - 1) / n;
    dlg.Message = char(clock.message(sprintf("%d/%d: %s", i, n, obj.Project.Datasets(i).Name), (i - 1) / n));
    try
        lastwarn("");
        obj.Project.Datasets(i).refreshMetadata();
        [wmsg, wid] = lastwarn();   % a folder not reached only warns
        if strcmp(wid, 'EphysDataset:refreshMetadata:NoFiles')
            failed(end+1) = obj.Project.Datasets(i).Name + ": " + wmsg; %#ok<AGROW>
        end
    catch ME
        warning('EphysPipelineApp:MetaFailed', ...
            'Metadata failed for %s: %s', obj.Project.Datasets(i).Name, ME.message);
        failed(end+1) = obj.Project.Datasets(i).Name + ": " + string(ME.message); %#ok<AGROW>
    end
    nDone = i;
end
close(dlg);
clear fresh
RecordingFileIndex.save();

obj.refreshDatasetsTable();
obj.populateDatasetPickers();

msg = "";
if nDone < n
    msg = sprintf("Refresh metadata canceled after %d of %d dataset(s); the rest keep what was read before.", nDone, n);
end
if ~isempty(failed)
    msg = strip(msg + sprintf(" Refresh metadata: %d of %d dataset(s) could not be read.", numel(failed), n));
end
if msg ~= ""; obj.setStatus(msg, ""); end
if ~isempty(failed)
    lines = failed(1:min(numel(failed), 10));
    if numel(failed) > 10; lines(end+1) = sprintf("... and %d more", numel(failed) - 10); end
    AppDialog.alert(obj.Fig, strjoin(["These datasets could not be read; the table shows what was read before for them:", "", lines], newline), ...
        "Refresh metadata", "Icon", "warning");
end
end
