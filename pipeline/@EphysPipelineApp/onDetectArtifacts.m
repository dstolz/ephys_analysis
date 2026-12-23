function onDetectArtifacts(obj)
%onDetectArtifacts  Run the artifact detector over a dataset and show the summary.
%   Pushes the current detection settings onto every scanned dataset, then
%   streams the active dataset one *.rhd file at a time
%   (EphysDataset.analyzeArtifacts) and fills the per-channel table
%   (refreshArtChannelTable, from ArtView.summary) and summary label with the
%   number of samples flagged per channel and the percent of the recording
%   that would be blanked, then shows the first detected artifact in the
%   viewer (showArtifactView). Read-only: nothing is written to disk but,
%   with ICA denoising on and placed before "Detection" in the Denoise
%   order (the detection then reads the ICA-denoised recording), the ICA
%   model (<Name>_ica.mat), which is worked out first under the dialog
%   (prepareICAInDialog); the dialog says the time left. There, with the
%   dataset's components not reviewed (ICA.Selection "manual"), or any
%   other thing a run would stop on (EphysDataset.icaProblems), it says so
%   and previews nothing. An ICA components window left open on a model
%   that this fit replaced (an ICA setting changed since it opened) is
%   closed, its unsaved ticks dropped (closeICADialog, Stale=true). With
%   "Detection" placed before ICA the detection reads the recording as the
%   steps before it leave it, without ICA (analyzeArtifacts): nothing of
%   ICA is fitted or asked, so the periods can be found before the
%   components are chosen, and the ICA fit then leaves them out
%   (EphysDataset.prepareICA).
%
%   What it finds is kept in the app's store (keepArtDetection): with
%   Detection placed before ICA, the ICA fit that follows (ICA
%   components..., Fit ticked, the plot's) leaves these periods out
%   without detecting again (prepareICAInDialog). The dataset holds it too
%   (EphysDataset.holdDetection): with Detection placed before a step that
%   acts, its reads fill these periods there, so ICA, its fit and the
%   references read no artifact (EphysDataset.fillPeriods).
%
%   A detection kept in <Name>_artifacts.json with these very settings
%   and its per-channel counts (a pipeline run's, or the precompute's after
%   a copy, SessionPrecompute) is shown instead, and nothing is read
%   (showCachedArtifacts).
%
%   See also EphysDataset.analyzeArtifacts, buildArtifactsTab, showArtifactView.

if obj.refuseWhileRunning("Detect / Preview"); return; end
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Artifacts");
    return
end

% Make sure Fs / per-file counts are known (needed to convert the RMS window
% from ms to samples and to report duration).
if isnan(d.Fs) || isempty(d.PerFile) || ~isfield(d.PerFile, 'numAmplifierSamples')
    d.refreshMetadata();
end

% Persist the current settings onto every dataset so the batch write matches.
obj.applyArtifactConfigToProject();

% Whether the detection reads through ICA: ICA on and placed before
% "Detection" in the Denoise order (as analyzeArtifacts asks). Placed after
% it, the detection reads without ICA, and the ICA fit leaves the periods it
% finds out: nothing of ICA is settled or asked here.
icaRead = any(d.denoiseSteps(Until="Detection") == "ICA");

% ICA read and the components never reviewed (Selection "manual"): a run
% would stop on it, and the preview would read the recording without them;
% said before any fit.
p = strings(1, 0);
if icaRead
    p = d.icaProblems();   % cheap: nothing fitted or loaded
end
if ~isempty(p)
    AppDialog.alert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Detect artifacts");
    obj.setStatus("Detect / Preview: " + d.Name + "'s ICA components need a look first.", ...
        "Open ICA components... on the Artifacts tab.");
    return
end

% A detection kept with these very settings (a run's, or the precompute's
% after a copy): shown as it is, nothing read.
if obj.showCachedArtifacts()
    s = obj.ArtView.summary;
    obj.setStatus(sprintf("%s: %.3f%% flagged in %d interval(s), as kept in %s_artifacts.json.", ...
        d.Name, s.pctDuration, s.nIntervals, d.Name), ...
        "It was detected with these settings; change one and Detect / Preview reads the recording again.");
    return
end

obj.ArtDetectButton.Enable = "off";
cleanup = onCleanup(@() set(obj.ArtDetectButton, "Enable", "on"));
dlg = uiprogressdlg(obj.Fig, "Title", "Detecting artifacts", ...
    "Message", "Reading data...", "Value", 0, "Cancelable", "off");

try
    closedNote = "";
    if icaRead
        prepareICAInDialog(d, dlg);    % the ICA model first (the detection reads through it), its fit shown
        if closeICADialog(obj, Stale=true)   % a window on the model just replaced: its ticks would be saved on the old one
            closedNote = " The ICA model was fitted again (an ICA setting changed), so the ICA components " + ...
                "window on the old model was closed (nothing saved).";
        end
        p = d.icaProblems();           % with the model at hand: what a run would stop on
        if ~isempty(p)
            if isvalid(dlg); close(dlg); end
            AppDialog.alert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Detect artifacts");
            obj.setStatus("Detect / Preview: " + d.Name + "'s ICA components need a look first." + closedNote, ...
                "Open ICA components... on the Artifacts tab.");
            return
        end
    end
    clock = ProgressClock();
    progress = @(i, n, name) updateProgress(dlg, clock, i, n, name);
    popt = namedargs2cell(EphysPipelineConfig.parallelOptions(obj.Config.Parallel));
    summary = d.analyzeArtifacts('ProgressFcn', progress, popt{:});   % settings from d.ArtifactConfig
    keepArtDetection(obj, d, summary.intervals);   % an ICA fit that leaves these periods out takes them, not detecting again

    if isvalid(dlg); close(dlg); end
    obj.refreshReferencePanel();   % a first referenced read suggests the channels left out

    obj.ArtView.summary = summary;
    obj.refreshArtChannelTable();
    obj.ArtSummaryLabel.Text = artifactSummaryText(summary, ...
        logical(obj.ArtEnableCheckBox.Value));
    obj.ArtStatusLabel.Text = sprintf("Analyzed %s (%d file(s)).", ...
        d.Name, numel(summary.files));

    % The viewer steps through what was just detected, from the first.
    obj.ArtView.intervals = summary.intervals;
    obj.ArtView.previewed = true;
    obj.ArtView.settings = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
    if obj.ArtView.settings.LocalReference   % the map it read through: another one makes the preview stale
        obj.ArtView.settings.LocalReferenceMap = d.LocalReferenceMap;
    end
    obj.ArtView.fingerprint = d.detectionFingerprint(obj.ArtView.settings);   % and the dataset's channels and ICA choice it read with
    obj.ArtViewSpinner.Value = 1;
    obj.showArtifactView("artifact");

    if logical(obj.ArtEnableCheckBox.Value) && d.icaOn() && EphysDataset.detectsBefore(d.ArtifactConfig, "ICA")
        artHint = "Detection comes before ICA: ICA and its fit read these periods filled. " + ...
            "ICA components... fits the model on the rest; then choose the components.";
    elseif logical(obj.ArtEnableCheckBox.Value)
        artHint = "Automatic detection is enabled; it applies on the next run.";
    else
        artHint = "Enable automatic detection above to apply it on a run.";
    end
    obj.setStatus(sprintf("Analyzed %s: %.3f%% flagged in %d interval(s).", ...
        d.Name, summary.pctDuration, summary.nIntervals) + closedNote, artHint);
catch ME
    if isvalid(dlg); close(dlg); end
    obj.reportFailure("Detect artifacts", "detect artifacts", string(d.Name), ME, ...
        "check that the recording files are there and the Probe tab has a probe for this dataset, then press Detect / Preview again");
    obj.setStatus("Artifact detection failed: " + string(ME.message));
end
end


function updateProgress(dlg, clock, i, n, name)
if ~isvalid(dlg); return; end
frac = max(0, min(1, (i - 1) / max(n, 1)));
dlg.Value   = frac;
dlg.Message = char(clock.message(sprintf("Chunk %d/%d: %s", i, n, name), frac));
end
