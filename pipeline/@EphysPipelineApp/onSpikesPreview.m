function onSpikesPreview(obj)
%onSpikesPreview  Detect on the first seconds of the active dataset.
%   Uses the Spikes-tab settings on a single in-memory block (no streaming
%   options), and lists per-channel thresholds, counts, rates and the
%   coincident copies found (on the dataset's probe, EphysPipeline.resolveProbe).
%   Artifact periods are neither erased nor rejected here; unless the step
%   ignores them (ArtifactMode "none") the label says so. A Spikes field
%   that does not read as a number (gatherSpikesSection) previews nothing,
%   and the label says why.
%
%   With ICA denoising on, the block is read denoised, as the step reads
%   it, and the ICA model is worked out before the read, never fitted
%   unseen by it: read back, or fitted under a progress dialog with
%   Cancel, made only once a fit starts (prepareICAInDialog, as the
%   Artifacts plot does, artICAModel). Cancel previews nothing and keeps
%   nothing (said on the label and the status line). With the dataset's
%   components not reviewed (ICA.Selection "manual"), or any other thing
%   a run would stop on (EphysDataset.icaProblems), an alert says so and
%   nothing is previewed. That is asked before the fit and again after
%   it, since a model fitted again (an ICA setting changed since the
%   review) voids a choice made on the old one. An ICA components window
%   left open on a model that this fit replaced is closed, its unsaved
%   ticks dropped (closeICADialog, Stale=true; said on the status line).
%
%   See also EphysDataset.detectSpikes, onDetectArtifacts, prepareICAInDialog.
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Spikes preview");
    return
end
if isnan(d.Fs) || isempty(d.PerFile); d.refreshMetadata(); end
p = d.icaProblems();   % ICA on and a run would stop (chiefly: components not reviewed); nothing fitted
if ~isempty(p)
    stopOnICA(obj, d, p, "");
    return
end
try
    K = obj.gatherSpikesSection();
catch ME   % a mistyped number
    obj.SpkPreviewLabel.Text = "Preview failed: " + string(ME.message);
    return
end
secs = obj.SpkPreviewSecondsField.Value;
nWant = max(1, round(secs * d.Fs));
obj.SpkPreviewButton.Enable = "off";
cleanup = onCleanup(@() set(obj.SpkPreviewButton, "Enable", "on"));
obj.SpkPreviewLabel.Text = "Reading...";
drawnow;
try
    % The ICA model first: the read would fit a missing one without a word.
    % The dialog is made only once a fit starts (none for a model held or
    % read back, none with ICA off).
    prepareICAInDialog(d, @() uiprogressdlg(obj.Fig, "Title", "Spikes preview: ICA model", ...
        "Indeterminate", "on", "Cancelable", "on", "Message", "Fitting the ICA components of " + d.Name + ...
        " for the preview: no model is kept for the settings and channels in force."), Pipeline=@() obj.buildPipeline());
    if d.icaOn()
        obj.refreshICAPanel();   % the model, and a choice it voided or suggested
    end
    closedNote = "";
    if closeICADialog(obj, Stale=true)   % a window on the model just replaced: its ticks would be saved on the old one
        closedNote = " The ICA model was fitted again (an ICA setting changed), so the ICA components " + ...
            "window on the old model was closed (nothing saved).";
    end
    p = d.icaProblems();   % with the model at hand: a choice the new fit voided
    if ~isempty(p)
        stopOnICA(obj, d, p, closedNote);
        return
    end
    if d.supportsRandomAccess()
        X = d.readWindowUV(0, nWant);
    else
        plan = d.streamPlan();
        if isempty(plan); error('No recording files.'); end
        X = d.readChunkUV(plan(1));
        X = X(1:min(nWant, end), :);
    end
    ch = EphysPipelineConfig.spikeChannels(K, d);
    if isempty(ch); ch = 1:size(X, 2); end
    X = X(:, ch);
    dopt = EphysPipelineConfig.detectOptions(K);
    for f = ["MaxChunkSamples" "EdgePadMs" "ThresholdScope"]   % streaming options; the preview is one block
        if isfield(dopt, f); dopt = rmfield(dopt, f); end
    end
    dopt.Waveforms = false;
    % Coincident spikes are compared on the dataset's probe, as the step does.
    probeNote = "";
    if dopt.Coincidence ~= "none"
        pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
        L = d.channelLayout(ProbeFile=pf);
        if L.hasProbe
            dopt.SitePositions = [L.x(ch); L.y(ch)].';
        else
            dopt.Coincidence = "none";
            probeNote = " No probe, so coincident copies are kept.";
        end
    end
    args = namedargs2cell(dopt);
    [ts, ~, info] = d.detectSpikes(X, args{:});
    nS = size(X, 1);
    thr = nan(1, numel(ts));
    if isfield(info, 'threshold') && ~isempty(info.threshold)
        thr = double(info.threshold(1, :));
    end
    counts = cellfun(@numel, ts);
    names = strings(1, numel(ch));
    okName = ch <= numel(d.ChannelNames);
    names(okName) = d.ChannelNames(ch(okName));
    copies = info.coincidence.nCopies;
    C = cell(numel(ch), 6);
    for c = 1:numel(ch)
        C(c, :) = {ch(c), char(names(c)), round(thr(min(c, numel(thr))), 1), counts(c), ...
            round(counts(c) / (nS / d.Fs), 2), copies(c)};
    end
    obj.SpkPreviewTable.Data = C;
    txt = sprintf("%s: %.2f s, %d channel(s), %d event(s) (%s, %s).", d.Name, nS / d.Fs, ...
        numel(ch), sum(counts), K.ThresholdMethod, K.Polarity);
    switch info.coincidence.mode
        case "remove"; txt = txt + sprintf(" %d coincident copies removed.", sum(copies));
        case "tag";    txt = txt + sprintf(" %d coincident copies tagged (counted in Events).", sum(copies));
    end
    txt = txt + probeNote;
    if K.ThresholdScope == "recording" && K.ThresholdMethod ~= "absolute"
        txt = txt + " Thresholds from this window; the step measures the whole recording.";
    end
    switch K.ArtifactMode
        case "erase";  txt = txt + " Artifact periods are not applied in this preview (the step erases them before detection).";
        case "reject"; txt = txt + " Artifact periods are not applied in this preview (the step drops the events inside them).";
    end
    obj.SpkPreviewLabel.Text = txt;
    if closedNote ~= ""
        obj.setStatus("Spikes preview of " + d.Name + "." + closedNote, ...
            "Open ICA components... on the Artifacts tab to check the new model's components.");
    end
catch ME
    if strcmp(ME.identifier, 'prepareICAInDialog:Canceled')
        obj.refreshICAPanel();
        obj.SpkPreviewLabel.Text = "Not previewed: the ICA fit of " + d.Name + " was canceled, so nothing was kept.";
        obj.setStatus("Spikes preview: the ICA fit of " + d.Name + " was canceled; nothing was kept.", ...
            "Fit ticked on the Artifacts tab's ICA tab fits the model once for good.");
    else
        obj.SpkPreviewLabel.Text = "Preview failed: " + string(ME.message);
    end
end
end


function stopOnICA(obj, d, p, note)
%stopOnICA  Say that the preview stops on dataset D's ICA denoising: P is
%   what a run would stop on (EphysDataset.icaProblems), in an alert;
%   NOTE is added to the status line ("" for none).
AppDialog.alert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Spikes preview");
obj.SpkPreviewLabel.Text = "Not previewed: a run would stop on the ICA denoising of " + d.Name + ...
    " (see the alert).";
obj.setStatus("Spikes preview: " + d.Name + "'s ICA components need a look first." + note, ...
    "Open ICA components... on the Artifacts tab.");
end
