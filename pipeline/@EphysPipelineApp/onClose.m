function onClose(obj, opts)
%onClose  Ask about unsaved changes, stop background work, persist prefs, close.
%   With a Run under way it asks first ("A run is in progress (sorting 2/5).
%   Closing cancels it: the dataset in progress may be left unfinished (marked
%   canceled)."): Keep running leaves
%   the app open, Cancel run and close asks the pipeline to stop (as the
%   Cancel button does) and closes. onClose(Confirm=false) closes without
%   that question (the tests).
%   A background copy is not canceled: the copy engine runs outside MATLAB, so
%   it finishes on its own. Closing only stops watching it, and the app says so
%   rather than leaving the copy looking abandoned. The same goes for the
%   output copies of a Run (Copy outputs), which it asks about too. A scheduled copy is a
%   Windows task and does not depend on the app at all. The files for the
%   analysis app that wait for a sorting run to end (AnalysisCopyWaiting)
%   are not copied once the app is closed, which it asks about. With Kilosort4 runs
%   queued, it asks whether to keep the queue for next time (offered back
%   once the project is scanned again), drop it, or stay open. Background
%   runs going carry on as processes and are kept, to be followed again at
%   the next launch (keepKSRuns).
arguments
    obj (1,1) EphysPipelineApp
    opts.Confirm (1,1) logical = true
end
if ~obj.confirmDiscard(); return; end
if opts.Confirm && obj.RunActive && ~isempty(obj.Pipe)
    where = strtrim(string(obj.RunOverallText.Text));
    if where ~= ""; where = " (" + where + ")"; end
    answer = uiconfirm(obj.Fig, "A run is in progress" + where + ". Closing cancels it: the dataset in progress may be left unfinished (marked canceled).", ...
        "Run in progress", "Options", ["Keep running", "Cancel run and close"], "DefaultOption", 1, "CancelOption", 1, "Icon", "warning");
    if answer ~= "Cancel run and close"; return; end
end
if ~isempty(obj.CopyJob)
    answer = uiconfirm(obj.Fig, ...
        "A copy is still running. The files will finish copying on their own, but " + ...
        "nothing is left to verify them or write their session_manifest.json." + newline + newline + ...
        "Running Copy again later finishes the job: the sessions are checked and " + ...
        "any that are still incomplete are completed." + newline + newline + ...
        "Close anyway?", "Copy still running", ...
        "Options", ["Close anyway", "Stay open"], "DefaultOption", 2, "CancelOption", 2);
    if answer ~= "Close anyway"; return; end
end
live = obj.Transfers(~arrayfun(@(X) X.Done, obj.Transfers));
if ~isempty(live)
    answer = uiconfirm(obj.Fig, ...
        "The outputs of the last Run are still being copied to " + live(1).Destination + ". " + ...
        "The files being copied now finish on their own, but nothing checks them, " + ...
        "the outputs not copied yet are not copied, and a move removes nothing here." + newline + newline + ...
        "Running the pipeline again with Copy outputs on copies them (the files already there: as If it is there says)." + ...
        newline + newline + "Close anyway?", "Outputs still being copied", ...
        "Options", ["Close anyway", "Stay open"], "DefaultOption", 2, "CancelOption", 2);
    if answer ~= "Close anyway"; return; end
end
if ~isempty(obj.AnalysisCopyWaiting)
    names = unique(arrayfun(@(w) string(w.dataset.Name), obj.AnalysisCopyWaiting), 'stable');
    answer = uiconfirm(obj.Fig, ...
        "The files for the analysis app of " + strjoin(names, ", ") + " are copied once their sorting runs end, " + ...
        "and closing the app drops that wait. Copy them later with File > Copy files for the analysis app..." + ...
        newline + newline + "Close anyway?", "Analysis copy waiting", ...
        "Options", ["Close anyway", "Stay open"], "DefaultOption", 2, "CancelOption", 2);
    if answer ~= "Close anyway"; return; end
end
keepQueue = false;
if ~isempty(obj.KSQueue)
    keep = "Keep the queue for next time";
    answer = uiconfirm(obj.Fig, ...
        sprintf("%d %s run(s) are queued and have not started. Their run files are written.", numel(obj.KSQueue), ...
        sortersLabel(arrayfun(@(q) string(q.prepared.resultsDir), obj.KSQueue))) + ...
        newline + newline + keep + ": once this project is scanned again, the app offers to queue them again." + ...
        newline + "Drop the queue: running the Sorting step again writes and starts them." + newline + newline + ...
        "The runs already going finish on their own either way; the app follows them again when it next opens.", ...
        "Sorting runs queued", "Options", [keep, "Drop the queue", "Cancel"], "DefaultOption", 1, "CancelOption", 3);
    if answer == "Cancel"; return; end
    keepQueue = answer == keep;
end
if obj.RunActive && ~isempty(obj.Pipe)
    obj.Pipe.cancel();
end
obj.stopTimers();
try
    obj.keepKSRuns(keepQueue);
catch ME
    warning('EphysPipelineApp:KeepRunsFailed', 'Could not keep the sorting runs for the next launch: %s', ME.message);
end
if ~keepQueue
    for q = obj.KSQueue   % a dropped run never starts: its dataset is free for other sessions while MATLAB stays open
        try
            RunLock.release(q.dataset, "sort");
        catch
            % a dataset that is gone has no lock to give up
        end
    end
end
try
    obj.savePreferences();
catch ME
    warning('EphysPipelineApp:SavePrefsFailed', 'Could not save preferences: %s', ME.message);
end
if ~isempty(obj.TrialsDerivedDialog) && isvalid(obj.TrialsDerivedDialog)
    delete(obj.TrialsDerivedDialog);
end
if ~isempty(obj.SpkNeighborsDialog) && isvalid(obj.SpkNeighborsDialog)
    delete(obj.SpkNeighborsDialog);
end
if ~isempty(obj.ArtRefLocalDialog) && isvalid(obj.ArtRefLocalDialog)
    delete(obj.ArtRefLocalDialog);
end
if ~isempty(obj.ICADialog) && isvalid(obj.ICADialog)
    delete(obj.ICADialog);
end
if ~isempty(obj.SpectrumListener) && isvalid(obj.SpectrumListener); delete(obj.SpectrumListener); end
if ~isempty(obj.Spectrum) && isvalid(obj.Spectrum)
    delete(obj.Spectrum);              % its timer goes with it
end
closeManualArtifactsDialog(obj);   % where it was left kept for the next session
if ~isempty(obj.TagDialog) && isvalid(obj.TagDialog)
    delete(obj.TagDialog);
end
if ~isempty(obj.VariableDialog) && isvalid(obj.VariableDialog)
    delete(obj.VariableDialog);
end
delete(obj.Fig);
end
