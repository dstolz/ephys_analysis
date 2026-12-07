function onDetectArtifacts(obj)
%onDetectArtifacts  Run the artifact detector over a dataset and show the summary.
%   Pushes the current detection settings onto every scanned dataset, then
%   streams the active dataset one *.rhd file at a time
%   (EphysDataset.analyzeArtifacts) and fills the per-channel table
%   (refreshArtChannelTable, from ArtView.summary) and summary label with the
%   number of samples flagged per channel and the percent of the recording
%   that would be blanked, then shows the first detected artifact in the
%   viewer (showArtifactView). Read-only: nothing is written to disk but,
%   with Reference "wcar", the weighted CAR's state (<Name>_wcar.mat), which
%   is worked out first under the dialog (prepareWCARInDialog), and with
%   ICA denoising on, the ICA model before it (prepareICAInDialog, kept in
%   <Name>_ica.mat). The dialog says the time left of each. With ICA on
%   and the dataset's components not reviewed (ICA.Selection "manual"), or
%   any other thing a run would stop on (EphysDataset.icaProblems), it
%   says so and previews nothing. An ICA components window left open on a
%   model that this fit replaced (an ICA setting changed since it opened)
%   is closed, its unsaved ticks dropped (closeICADialog, Stale=true).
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

% ICA on and the components never reviewed (Selection "manual"): a run would
% stop on it, and the preview would read the recording without them; said
% before any fit.
p = d.icaProblems();   % cheap: nothing fitted or loaded
if ~isempty(p)
    uialert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Detect artifacts");
    obj.setStatus("Detect / Preview: " + d.Name + "'s ICA components need a look first.", ...
        "Open ICA components... on the Artifacts tab.");
    return
end

obj.ArtDetectButton.Enable = "off";
cleanup = onCleanup(@() set(obj.ArtDetectButton, "Enable", "on"));
dlg = uiprogressdlg(obj.Fig, "Title", "Detecting artifacts", ...
    "Message", "Reading data...", "Value", 0, "Cancelable", "off");

try
    prepareICAInDialog(d, dlg);    % the ICA model first (it comes before the reference), its fit shown
    closedNote = "";
    if closeICADialog(obj, Stale=true)   % a window on the model just replaced: its ticks would be saved on the old one
        closedNote = " The ICA model was fitted again (an ICA setting changed), so the ICA components " + ...
            "window on the old model was closed (nothing saved).";
    end
    p = d.icaProblems();           % with the model at hand: what a run would stop on
    if ~isempty(p)
        if isvalid(dlg); close(dlg); end
        uialert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Detect artifacts");
        obj.setStatus("Detect / Preview: " + d.Name + "'s ICA components need a look first." + closedNote, ...
            "Open ICA components... on the Artifacts tab.");
        return
    end
    prepareWCARInDialog(d, dlg);   % a weighted CAR's state first, its windows shown
    clock = ProgressClock();
    progress = @(i, n, name) updateProgress(dlg, clock, i, n, name);
    popt = namedargs2cell(EphysPipelineConfig.parallelOptions(obj.Config.Parallel));
    summary = d.analyzeArtifacts('ProgressFcn', progress, popt{:});   % settings from d.ArtifactConfig

    if isvalid(dlg); close(dlg); end
    obj.refreshReferencePanel();   % a first referenced read suggests the channels left out

    obj.ArtView.summary = summary;
    obj.refreshArtChannelTable();
    obj.ArtSummaryLabel.Text = summaryText(summary, ...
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
    obj.ArtViewSpinner.Value = 1;
    obj.showArtifactView("artifact");

    if logical(obj.ArtEnableCheckBox.Value)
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


function t = summaryText(s, enabled)
%summaryText  Aggregate artifact statistics as a monospaced block, its lines
%   short enough for the Artifacts tab's right column.
if s.nChan > 0
    [pkPct, pkCh] = max(s.channelPct);
else
    pkPct = 0; pkCh = 0;
end
if strcmp(char(s.method), 'rms') && ~isnan(s.rmsWindowMs)
    winStr = sprintf('%.2f ms', s.rmsWindowMs);
else
    winStr = 'n/a';
end
lines = {
    sprintf('Method      %s, threshold %g', char(s.method), s.threshold)
    sprintf('RMS window  %s', winStr)
    sprintf('Stitch gap  %g ms, pad %g ms', s.mergeGapMs, s.padMs)
    sprintf('Min chans   %d', s.minChannels)
    sprintf('Duration    %.2f s, %d ch', s.durationSec, s.nChan)
    sprintf('            %d samples, %g Hz', s.nSamples, s.fs)
    ''
    sprintf('Blanked     %d samples (%.3f%%)', s.nBlanked, s.pctDuration)
    sprintf('Intervals   %d', s.nIntervals)
    sprintf('Worst ch    %d (%.3f%% flagged)', pkCh, pkPct)
    ''
    sprintf('On a run    %s', ternary(enabled, 'applied: detection is on', ...
        'not applied: detection is off'))
    };
t = strjoin(lines, newline);
end


function out = ternary(c, a, b)
if c; out = a; else; out = b; end
end
