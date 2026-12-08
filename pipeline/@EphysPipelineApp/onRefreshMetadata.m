function onRefreshMetadata(obj)
%onRefreshMetadata  Force re-parse of headers for all datasets, then refresh.
%   Every recording file is opened again, also one the RecordingFileIndex
%   holds as unchanged since a scan read it (a scan opens only the files
%   that are new or changed); what is read replaces the index's entries.

if obj.refuseWhileRunning("Refresh metadata"); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject("Refresh metadata");
    return
end

fresh = RecordingFileIndex.bypass();
n = obj.Project.NumDatasets;
dlg = uiprogressdlg(obj.Fig, "Title", "Refreshing metadata", "Value", 0);
clock = ProgressClock();
for i = 1:n
    if dlg.CancelRequested; break; end
    dlg.Value = (i - 1) / n;
    dlg.Message = char(clock.message(sprintf("%d/%d: %s", i, n, obj.Project.Datasets(i).Name), (i - 1) / n));
    try
        obj.Project.Datasets(i).refreshMetadata();
    catch ME
        warning('EphysPipelineApp:MetaFailed', ...
            'Metadata failed for %s: %s', obj.Project.Datasets(i).Name, ME.message);
    end
end
close(dlg);
clear fresh
RecordingFileIndex.save();

obj.refreshDatasetsTable();
obj.populateDatasetPickers();
end
