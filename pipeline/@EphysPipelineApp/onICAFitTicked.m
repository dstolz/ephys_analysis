function onICAFitTicked(obj)
%onICAFitTicked  Fit the ICA model of every ticked dataset now, so their review needs no fit.
%   Fit ticked (the Artifacts tab's ICA tab) works out the ICA model of
%   each ticked dataset (Project tab) in turn, as ICA components... does
%   for the active one (EphysDataset.prepareICA, under one progress dialog:
%   prepareICAInDialog), and keeps it in <Name>_ica.mat. A model already
%   kept for the settings in force is only read back; nothing is fitted
%   again. Run it once over a batch of datasets (and leave it), then review
%   them one after another: ICA components... opens on each at once, its
%   model read from the file. The ICA settings as shown in the app go onto
%   the datasets first (applyArtifactConfigToProject); with ICA denoising
%   off an alert says to tick Enable.
%
%   Each dataset goes through the steps in the Denoise order. While the
%   automatic detection is placed before ICA, its fit leaves out the
%   periods the detection finds, so the detection comes first: the one
%   kept for the dataset's settings (Detect / Preview's, an earlier
%   fit's, or <Name>_artifacts.json), else detected now under the same
%   dialog and kept (in the app's store, and in the cache file while
%   Cache intervals is ticked), through one pipeline for all of them
%   (buildPipeline; prepareICAInDialog's Pipeline). The steps before ICA
%   (the line noise, the reference) are taken by the fit sample itself
%   (prepareICA). The status line says how many fits left those periods
%   out.
%
%   What prepareICA does to the components' choice is done here too: a
%   choice made on another model is voided (said in the alert at the end),
%   and under Selection "auto" a dataset never reviewed takes the
%   suggestion. The status line says how many models were fitted and read
%   back, and how many datasets still need their components reviewed
%   (icaReviewProblems); failures are listed in an alert, and so are the
%   models kept though their fit did not converge (ICA.KeepUnconverged on).
%   Cancel stops the
%   fit under way at its next report (nothing kept for that dataset) and
%   the rest; the models finished so far stay kept.
%
%   An ICA components window open on a dataset whose model was fitted
%   again here is closed at the end, its unsaved ticks dropped (said on
%   the status line; closeICADialog, Stale=true): its component numbers
%   belong to the old model, which is no longer the dataset's. A window
%   whose model is still the dataset's stays open. The Artifacts plot
%   then takes the active dataset's model as it now is
%   (refreshArtifactICA).
%
%   See also onICAComponents, prepareICAInDialog, onTrialsPrefetch,
%   EphysDataset.prepareICA.
dlgTitle = "Fit ICA models";
if obj.refuseWhileRunning(dlgTitle); return; end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    obj.alertNoProject(dlgTitle);
    return
end
obj.applyArtifactConfigToProject();   % the ICA section as shown, on the datasets (ArtifactConfig.ICA)
if ~obj.Config.ICA.Enabled
    uialert(obj.Fig, "ICA denoising is off. Tick Enable ICA denoising on the ICA tab first, then press " + ...
        "Fit ticked again.", dlgTitle, "Icon", "warning");
    return
end
idx = obj.tickedDatasetIndices();
if isempty(idx)
    uialert(obj.Fig, "Tick the datasets whose ICA models to fit in the Select column of the Project tab.", dlgTitle);
    return
end
selection = string(obj.Config.ICA.Selection);
% Detection placed before ICA: one pipeline for every fit's detection, its
% detections the app's (none built otherwise: no fit asks for them)
pipe = [];
if EphysDataset.detectsBefore(EphysPipeline.detectionConfig(obj.Config), "ICA")
    try
        pipe = obj.buildPipeline();
    catch
        pipe = [];   % each fit then detects on its own (prepareICAInDialog)
    end
end

n = numel(idx);
nFitted = 0; nKept = 0; nLeftOut = 0;   % nLeftOut: fits that left the detected periods out
voided = strings(1, 0); review = strings(1, 0); failed = strings(1, 0);
unconverged = strings(1, 0);   % models kept though their fit did not converge (ICA.KeepUnconverged)
nNotDone = 0;   % datasets left when Cancel was pressed
t0 = tic;
dlg = uiprogressdlg(obj.Fig, "Title", dlgTitle, "Message", "Starting ...", "Cancelable", "on", "Value", 0);
for k = 1:n
    drawnow
    if dlg.CancelRequested; nNotDone = n - k + 1; break; end
    d = obj.Project.Datasets(idx(k));
    head = sprintf("Dataset %d of %d: %s", k, n, d.Name);
    dlg.Indeterminate = "on";
    dlg.Message = char(head + newline + "Reading the model kept, or the recording for a fit ...");
    before = struct('remove', d.ICARemove, 'source', d.ICARemoveSource, 'model', d.ICAModelKey);
    try
        if isnan(d.Fs) || isempty(d.PerFile) || ~isfield(d.PerFile, 'numAmplifierSamples')
            d.refreshMetadata();   % the sampling rate and the length of the recording
        end
        [st, fitted] = prepareICAInDialog(d, dlg, Heading=head, Pipeline=@() pipe);
    catch ME
        if strcmp(ME.identifier, 'prepareICAInDialog:Canceled')
            nNotDone = n - k + 1;
            break
        end
        failed(end + 1) = d.Name + ": " + string(ME.message); %#ok<AGROW>
        continue
    end
    if isempty(st); continue; end   % ICA off for D: not with the section applied above
    if fitted
        nFitted = nFitted + 1;
        if isfield(st, 'fit') && isfield(st.fit, 'detected') && logical(st.fit.detected)
            nLeftOut = nLeftOut + 1;
        end
    else
        nKept = nKept + 1;
    end
    if isfield(st, 'converged') && ~isempty(st.converged) && ~logical(st.converged(1))
        unconverged(end + 1) = d.Name; %#ok<AGROW>
    end
    % prepareICA voided a choice made on another model (as onICAComponents tells it)
    hadChoice = ~isempty(before.remove) || before.source ~= "";
    hasChoice = ~isempty(d.ICARemove) || d.ICARemoveSource ~= "";
    if hadChoice && before.model ~= "" && (~hasChoice || d.ICAModelKey ~= before.model)
        voided(end + 1) = d.Name; %#ok<AGROW>
    end
    if ~isempty(icaReviewProblems(d, selection))
        review(end + 1) = d.Name; %#ok<AGROW>
    end
end
if isvalid(dlg); close(dlg); end
obj.refreshICAPanel();   % the active dataset's model, and a choice voided or suggested
obj.refreshDatasetFacts(idx);   % their models in the Artifacts tab's Dataset box notes
closedWindow = closeICADialog(obj, Stale=true);   % a window on a model refitted here: its ticks would be saved on the old one
try
    obj.refreshArtifactICA();   % the plot takes the active dataset's model as it now is
catch ME
    obj.setStatus("The Artifacts plot could not follow the new ICA model: " + string(ME.message));
end

msg = sprintf("Fit ticked: ICA models of %d dataset(s) ready (%d fitted, %d already kept) in %s", ...
    nFitted + nKept, nFitted, nKept, string(duration(0, 0, round(toc(t0)), "Format", "hh:mm:ss")));
if ~isempty(failed); msg = msg + sprintf("; %d failed", numel(failed)); end
if nNotDone > 0; msg = msg + sprintf("; canceled with %d not done", nNotDone); end
if nLeftOut > 0
    msg = msg + sprintf(". Detection comes before ICA: %d fit(s) left out the artifact periods it found", nLeftOut);
end
msg = msg + sprintf(". %d need their components reviewed.", numel(review));
if closedWindow
    msg = msg + " The ICA components window was closed: its dataset's model was fitted again, so its ticks " + ...
        "no longer apply (nothing was saved).";
end
hint = "";
if ~isempty(review)
    hint = "Pick each one in the Dataset box and press ICA components...: its model is read, not fitted.";
end
obj.setStatus(msg, hint);

details = strings(1, 0);
if ~isempty(voided)
    details(end + 1) = "Components chosen on another model (the model was fitted again with other settings, " + ...
        "channels or recording), so their choice is void: pick them again." + newline + "  " + ...
        strjoin(voided, newline + "  ");
end
if ~isempty(unconverged)
    details(end + 1) = "Kept though the fit did not converge (Keep a fit that did not converge is ticked): " + ...
        "their components may not be fully separated, so check them before removing any." + newline + "  " + ...
        strjoin(unconverged, newline + "  ");
end
if ~isempty(failed)
    details(end + 1) = "Failed:" + newline + "  " + strjoin(failed, newline + "  ");
end
if ~isempty(details)
    uialert(obj.Fig, strjoin([msg, details], [newline newline]), dlgTitle, "Icon", "warning");
end
end
