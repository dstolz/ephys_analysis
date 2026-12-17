function onRerunDenoising(obj, which)
%onRerunDenoising  Work out again what the denoising steps that are on keep, for the active or the ticked datasets.
%   obj.onRerunDenoising("current") does the Artifacts tab's active dataset,
%   obj.onRerunDenoising("ticked") every ticked one (Project tab), one after
%   another under one progress dialog, with the tab's settings and in the
%   Denoise order (the buttons Rerun current and Rerun ticked):
%     - automatic detection (while it is on): the recording is read again,
%       whatever detection is kept, and the new one takes its place (the
%       app's store, and <Name>_artifacts.json while Cache intervals is
%       ticked; the manifest);
%     - ICA denoising (while it is on): the model is fitted, or the one kept
%       in <Name>_ica.mat read back when its settings, channels, recording
%       and the steps before it are unchanged (EphysDataset.prepareICA), so
%       the components chosen on it stay chosen. To force a new fit, use
%       Fit again in the ICA components window.
%   Line noise removal and the references keep nothing to work out: every
%   read applies them. No signal, sorting .bin or spike file is written; the
%   pipeline's steps do that.
%
%   With ICA before "Detection" and a dataset's components not ready
%   (EphysDataset.icaProblems), its model is fitted and it is not detected:
%   an alert at the end names it, as it names the failures. Cancel stops at
%   the next report; what was finished stays. The active dataset's new
%   detection is shown on the tab.
%
%   See also EphysPipeline.artifactIntervalsFor, onDetectArtifacts, onICAFitTicked.
arguments
    obj (1,1) EphysPipelineApp
    which (1,1) string {mustBeMember(which, ["current" "ticked"])}
end
dlgTitle = "Rerun denoising";
if obj.refuseWhileRunning(dlgTitle); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject(dlgTitle);
    return
end
obj.applyArtifactConfigToProject();   % the tab's settings, on the datasets
if which == "current"
    ds = obj.currentDataset();
    idx = find(obj.Project.Datasets == ds, 1);
else
    idx = obj.tickedDatasetIndices();
end
if isempty(idx)
    uialert(obj.Fig, "Tick the datasets to rerun in the Select column of the Project tab.", dlgTitle);
    return
end
try
    pipe = obj.buildPipeline();   % its detections are the app's store
catch ME
    uialert(obj.Fig, string(ME.message), dlgTitle, "Icon", "warning");
    return
end
detect = logical(pipe.Config.Artifacts.Enabled);
ica = logical(pipe.Config.ICA.Enabled);
if ~detect && ~ica
    uialert(obj.Fig, "Nothing to rerun: automatic detection and ICA denoising are both off. Line noise " + ...
        "removal and the references are applied each time the recording is read.", dlgTitle);
    return
end
icaFirst = ica && ~EphysDataset.detectsBefore(EphysPipeline.detectionConfig(pipe.Config), "ICA");

n = numel(idx);
done = strings(1, 0); review = strings(1, 0); failed = strings(1, 0);
nNotDone = 0;
shown = [];   % the active dataset's new detection
active = obj.currentDataset();
dlg = uiprogressdlg(obj.Fig, "Title", dlgTitle, "Message", "Starting ...", "Cancelable", "on", "Value", 0);
closer = onCleanup(@() delete(dlg(isvalid(dlg))));
clock = ProgressClock();
for k = 1:n
    drawnow
    if dlg.CancelRequested; nNotDone = n - k + 1; break; end
    d = obj.Project.Datasets(idx(k));
    head = sprintf("Dataset %d of %d: %s", k, n, d.Name);
    dlg.Indeterminate = "on";
    dlg.Message = char(head);
    clock.restart();
    try
        if isnan(d.Fs) || isempty(d.PerFile) || ~isfield(d.PerFile, 'numAmplifierSamples')
            d.refreshMetadata();
        end
        % the steps in the Denoise order
        if icaFirst
            prepareICAInDialog(d, dlg, Heading=head);
            if detect && ~isempty(d.icaProblems())
                review(end + 1) = d.Name; %#ok<AGROW>
                continue
            end
        end
        if detect
            [~, ~, summary] = pipe.artifactIntervalsFor(d, ...
                @(part, total, msg) report(head, part / max(total, 1), msg), Refresh=true);
            if d == active; shown = summary; end
        end
        if ica && ~icaFirst
            clock.restart();
            prepareICAInDialog(d, dlg, Heading=head, Pipeline=@() pipe);
        end
        if ica && ~isempty(icaReviewProblems(d, string(pipe.Config.ICA.Selection)))
            review(end + 1) = d.Name; %#ok<AGROW>
        end
        done(end + 1) = d.Name; %#ok<AGROW>
    catch ME
        if any(string(ME.identifier) == ["prepareICAInDialog:Canceled" "EphysPipelineApp:RerunCanceled"])
            nNotDone = n - k + 1;
            break
        end
        failed(end + 1) = d.Name + ": " + string(ME.message); %#ok<AGROW>
    end
end
delete(closer);

obj.refreshReferencePanel();   % a first referenced read suggests the channels left out
obj.refreshICAPanel();
obj.refreshDatasetFacts(idx);
closedWindow = closeICADialog(obj, Stale=true);   % a window on a model refitted here
try
    obj.refreshArtifactICA();
    if ~isempty(shown)
        showDetection(obj, active, shown, sprintf("Detected %s again (%d file(s)).", active.Name, numel(shown.files)));
    end
catch ME
    obj.setStatus("The Artifacts plot could not follow the rerun: " + string(ME.message));
end

msg = sprintf("Rerun denoising: %d of %d dataset(s) done", numel(done), n);
if ~isempty(failed); msg = msg + sprintf("; %d failed", numel(failed)); end
if nNotDone > 0; msg = msg + sprintf("; canceled with %d not done", nNotDone); end
msg = msg + ".";
if ~isempty(review); msg = msg + sprintf(" %d need their ICA components reviewed.", numel(review)); end
if closedWindow
    msg = msg + " The ICA components window was closed: its dataset's model was fitted again (nothing was saved).";
end
obj.setStatus(msg);

details = strings(1, 0);
if ~isempty(review)
    details(end + 1) = "ICA components to review (ICA components..., on the ICA tab)" + ...
        ", then rerun any not detected:" + newline + "  " + strjoin(review, newline + "  ");
end
if ~isempty(failed)
    details(end + 1) = "Failed:" + newline + "  " + strjoin(failed, newline + "  ");
end
if ~isempty(details)
    uialert(obj.Fig, strjoin([msg, details], [newline newline]), dlgTitle, "Icon", "warning");
end

    function report(head, frac, text)
        %report  The detection's progress in the dialog; Cancel stops it here.
        if ~isvalid(dlg) || dlg.CancelRequested
            error('EphysPipelineApp:RerunCanceled', 'Canceled.');
        end
        frac = min(max(frac, 0), 1);
        dlg.Indeterminate = "off";
        dlg.Value = frac;
        dlg.Message = char(head + newline + clock.message(text, frac));
        drawnow limitrate
    end
end
