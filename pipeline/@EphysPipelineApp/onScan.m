function onScan(obj)
%onScan  Build an EphysProject from the parent dir, gather metadata.
%   The active dataset, and the dataset a Visualize plot shows, stay the
%   same recordings (matched by folder) when they are still there, whatever
%   their new places in the project; else the first dataset becomes active
%   and the plot is flagged as out of date. Refused while a run is under
%   way. Datasets whose headers or manifest could not be read are listed in
%   an alert (EphysProject.refresh): a manifest that cannot be read is
%   neither used nor overwritten. When the app last closed with a
%   Kilosort4 queue kept for this root, the scan then offers it back
%   (offerKeptKSQueue). While the app starts (the constructor's scan of
%   the last config's project) the progress goes to the splash instead of
%   a dialog, its alerts wait for the window (AppSplash.alert), and the
%   constructor offers the kept queue once the window shows. With "Tag new
%   datasets" on (Project.AutoTag), each dataset found for the first time
%   (no manifest yet) takes Project.NewDatasetTags (EphysProject.refresh,
%   NewTags), and the status bar says how many were tagged. With "Give new
%   datasets their probe's default" on (Reference.LocalAutoAssign), each
%   dataset without a local reference takes its probe's default, after the
%   probe rules (EphysPipeline.assignLocalReferenceDefaults), and the status
%   bar says how many did, and names those that could not. The scan does
%   not print IntanReader:refreshMetadata:ChannelsDropped: the channels a
%   recording leaves out are in its DroppedChannels and manifest. Cancel on
%   the progress dialog stops at the next dataset and leaves the project as
%   it was (the datasets not reached have not had their manifests read).
%   Ticked datasets of the config that the scan does not find are named in
%   an alert and dropped from the working config's selection, as the table
%   shows it.

if obj.refuseWhileRunning("Scan"); return; end
root = string(obj.RootPathField.Value);
if root == ""
    obj.alertNoProject("Scan");
    return
end
if ~isfolder(root)
    obj.Splash.alert(obj.Fig, AppDialog.failure("scan the project", "", "The project root " + root + " was not found.", ...
        Try="check the path on the Project tab, or press Browse... to choose the folder"), "Scan", "Icon", "warning");
    return
end

obj.savePreferences();
obj.ScanButton.Enable = "off";
cleanup = onCleanup(@() set(obj.ScanButton, "Enable", "on"));
% Channels switched on or off mid-recording are kept in each dataset's
% DroppedChannels (and its manifest); the scan does not print them.
ws = warning('off', 'IntanReader:refreshMetadata:ChannelsDropped');
restoreWarn = onCleanup(@() warning(ws));

starting = obj.Splash.isActive();   % the window is hidden: no dialog on it
if starting
    dlg = [];
    obj.Splash.progress(0, "Discovering the recording folders under " + root + " ...");
else
    dlg = uiprogressdlg(obj.Fig, "Title", "Scanning", ...
        "Message", "Discovering recording folders...", "Indeterminate", "on", "Cancelable", "on");
    drawnow;
end

active = obj.currentDataset();   % found again by folder in the new project
try
    % Discovery inventories each folder (AutoMetadata=false inside discover());
    % an Intan *.rhd header is read only when the RecordingFileIndex lacks it.
    obj.Config = obj.gatherConfig();
    P = EphysProject(root, Recursive=obj.Config.Project.Recursive, ...
        ReaderOptions=obj.Config.Acquisition);

    % Push the config's shared settings (python / output root / artifacts).
    EphysPipeline.applyConfigToDatasets(obj.Config, P);

    if P.NumDatasets == 0
        closeDialog(dlg);
        obj.Project = P;
        obj.refreshDatasetsTable();
        obj.populateDatasetPickers();
        obj.ScanStatusLabel.Text = sprintf("No recordings found under %s", root);
        hint = "Pick a different parent folder and Scan again.";
        if ~P.Recursive
            hint = "Only the root and the folders directly in it were searched: tick Recursive, or pick a different parent folder, and Scan again.";
        end
        obj.setStatus(sprintf("Scan complete: no recordings found under %s.", root), hint);
        if ~starting; obj.offerKeptKSQueue(); end
        return
    end

    % Header-only metadata + manifest restore/refresh, one dataset at a time,
    % with progress (EphysProject.refresh is what scripts and the pipeline
    % call too, so the app and headless runs agree on what a scan does).
    n = P.NumDatasets;
    newTags = {};   % given to the datasets found for the first time
    if obj.Config.Project.AutoTag; newTags = obj.Config.Project.NewDatasetTags; end
    if starting
        report = P.refresh(NewTags=newTags, ProgressFcn=@(i, n, name) obj.Splash.progress(i / n, ...
            sprintf("Reading headers %d/%d: %s", i, n, name)), CancelFcn=@() obj.Splash.skipRequested());
        if obj.Splash.skipRequested()   % Skip scan on the splash: leave the project unscanned
            obj.ScanStatusLabel.Text = "Scan skipped.";
            obj.setStatus("The scan of " + root + " was skipped at startup.", "Press Scan on the Project tab once the folder can be reached.");
            return
        end
    else
        dlg.Indeterminate = "off";
        report = P.refresh(NewTags=newTags, ProgressFcn=@(i, n, name) showScanProgress(dlg, i, n, name), ...
            CancelFcn=@() dlg.CancelRequested);
        close(dlg);
        if any(report.Message == "canceled")   % the datasets not reached hold no manifest state: keep what was listed
            obj.ScanStatusLabel.Text = "Scan canceled.";
            obj.setStatus("Scan canceled: the project was not loaded again; what was listed before stays.", ...
                "Press Scan on the Project tab to read the folders again.");
            return
        end
    end
    nTagged = 0;
    if ~isempty(newTags); nTagged = nnz(report.New); end

    nRule = 0;   % datasets that took the probe of a matching probe rule
    if obj.Config.Probe.AutoAssign
        nRule = height(EphysPipeline.assignProbeRules(P.Datasets, obj.Config.Probe.RuleSubjects, obj.Config.Probe.RuleProbes));
    end
    localTaken = 0; localRefused = strings(1, 0);   % datasets given their probe's default local reference, and those that could not take it
    if obj.Config.Reference.LocalAutoAssign   % after the probe rules: a dataset's probe decides its default
        A = EphysPipeline.assignLocalReferenceDefaults(P.Datasets, obj.Config.Probe, obj.Config.Reference);
        localTaken = nnz(A.Status == "assigned");
        localRefused = A.Dataset(A.Status ~= "assigned").';
    end

    obj.Project = P;
    obj.SelectedDatasetIdx = sameFolder(P, active);   % 0: the first dataset (populateDatasetPickers)
    ix = sameFolder(P, obj.VizDataset);
    if ix > 0   % the plot shows that recording still, loaded again through the new dataset
        obj.VizDataset = P.Datasets(ix);
        obj.VizData = [];   % its sources read through the old dataset object
    end
    obj.refreshDatasetsTable();
    obj.applySelectionToTable(obj.Config.Project);
    obj.populateDatasetPickers();
    obj.syncStepEnableStates();
    missing = strings(1, 0);   % ticked in the config, not found by this scan
    if obj.Config.Project.Selection == "list"
        found = arrayfun(@(i) string(P.datasetKey(i)), 1:n);
        missing = obj.Config.Project.Datasets(~ismember(lower(obj.Config.Project.Datasets), lower(found)));
    end
    if ~isempty(missing)
        obj.onConfigChanged();   % the selection is the ticks now, and the Run tab counts them
    end
    obj.ScanStatusLabel.Text = sprintf("Found %d dataset(s) under %s", n, root);
    scanMsg = sprintf("Scanned %s: found %d dataset(s).", root, n);
    if nRule > 0
        scanMsg = scanMsg + sprintf(" Probe rules assigned a probe to %d.", nRule);
    end
    if localTaken > 0
        scanMsg = scanMsg + sprintf(" %d dataset(s) without a local reference took their probe's default.", localTaken);
    end
    if ~isempty(localRefused)
        scanMsg = scanMsg + sprintf(" %d could not take their probe's default local reference (%s): see the Artifacts tab.", ...
            numel(localRefused), strjoin(localRefused, ", "));
    end
    if nTagged > 0
        scanMsg = scanMsg + sprintf(" Tagged %d new dataset(s) with %s.", nTagged, ...
            TagSet.toText(TagSet.parse(newTags), TagSet.DisplayDelimiter));
    end
    missingNote = "";
    if ~isempty(missing)
        missingNote = sprintf(" %d ticked dataset(s) were not found and are no longer ticked.", numel(missing));
        scanMsg = scanMsg + missingNote;
    end
    obj.setStatus(scanMsg, namePatternHint(P, obj.Config.Project.NamePattern));
    if ~starting; obj.offerKeptKSQueue(); end
    bad = report(report.Message ~= "" & report.Message ~= "canceled", :);
    if height(bad) > 0
        hint = strings(1, 0);
        if any(~bad.Manifest)   % a manifest that was not read; a read one with a message only dropped tags
            hint(end+1) = "A manifest that cannot be read is left as it is: fix or delete it, then Scan again.";
        end
        if any(bad.Manifest & contains(bad.Message, "tag(s) dropped"))
            hint(end+1) = "Invalid tags were dropped from the manifest.";
        end
        obj.setStatus(sprintf("Scanned %s: found %d dataset(s), %d with a problem.", root, n, height(bad)) + missingNote, ...
            strjoin(hint, " "));
        obj.Splash.alert(obj.Fig, strjoin(["These datasets were scanned with a problem:"; ""; bad.Dataset + ": " + bad.Message], newline), ...
            "Scan", "Icon", "warning");
    end
    if ~isempty(missing)
        names = missing(1:min(numel(missing), 10));
        if numel(missing) > 10; names(end+1) = sprintf("... and %d more", numel(missing) - 10); end
        after = "If their folders were renamed or moved, tick them again on the Project tab. " + ...
            "The config file lists them until you save it.";
        if isempty(obj.tickedDatasetIndices())
            after = sprintf("No dataset is ticked now, so a run takes all %d. ", n) + after;
        end
        obj.Splash.alert(obj.Fig, strjoin(["These ticked datasets were not found by this scan:", "", names(:).', "", after], newline), ...
            "Scan", "Icon", "warning");
    end
catch ME
    closeDialog(dlg);
    obj.LastError = ME;                      % Help > Report an issue sends it with its stack
    obj.LastErrorTime = datetime('now');
    if ~starting; obj.runLog("ERROR: scan of %s failed: %s", root, ME.message); end   % (a log line paints the hidden window)
    obj.Splash.alert(obj.Fig, AppDialog.failure("scan the project", "", string(ME.message), ...
        Try="check the project root on the Project tab and press Scan again", Details="Run tab > Log"), ...
        "Scan failed", "Icon", "error");
    obj.setStatus("Scan failed: " + string(ME.message), ...
        "Check the project root path and try Scan again.");
end
end


function ix = sameFolder(P, d)
%sameFolder  Index of the dataset of project P in dataset D's folder (0: none).
ix = 0;
if isempty(d) || ~isvalid(d) || P.NumDatasets == 0; return; end
hit = find(EphysDataset.pathKey([P.Datasets.Folder]) == EphysDataset.pathKey(d.Folder), 1);
if ~isempty(hit); ix = hit; end
end


function hint = namePatternHint(P, pattern)
%namePatternHint  Suggest the Open Ephys name pattern when Open Ephys
%   session names do not match the current one.
hint = "";
oe = arrayfun(@(d) ~isempty(d.Reader) && d.Reader.Kind == "openephys", P.Datasets);
if ~any(oe); return; end
ok = true(1, 0);
for d = P.Datasets(oe)
    try
        [~, ~, ok(end+1)] = parseNameTokens(d.Name, pattern); %#ok<AGROW>
    catch
        return
    end
end
if all(ok); return; end
hint = sprintf("%d Open Ephys session name(s) do not match the name pattern; Open Ephys folders match %s.", ...
    nnz(~ok), OpenEphysReader.DefaultNamePattern);
end


function closeDialog(dlg)
%closeDialog  Close the progress dialog, when there is one (none while the app starts).
if ~isempty(dlg) && isvalid(dlg); close(dlg); end
end


function showScanProgress(dlg, i, n, name)
if ~isvalid(dlg); return; end
dlg.Value = i / n;
dlg.Message = sprintf("Reading headers %d/%d: %s", i, n, name);
end
