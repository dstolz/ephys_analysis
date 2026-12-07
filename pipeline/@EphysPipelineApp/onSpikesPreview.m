function onSpikesPreview(obj)
%onSpikesPreview  Detect on the first seconds of the active dataset.
%   Uses the Spikes-tab settings on a single in-memory block (no streaming
%   options), and lists per-channel thresholds, counts, rates and the
%   coincident copies found (on the dataset's probe, EphysPipeline.resolveProbe).
%   With ICA denoising on and the dataset's components not reviewed
%   (ICA.Selection "manual"), it says so and previews nothing.
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Spikes preview");
    return
end
if isnan(d.Fs) || isempty(d.PerFile); d.refreshMetadata(); end
p = icaReviewProblems(d, obj.Config.ICA.Selection);   % ICA on, its components not reviewed: a run would stop
if ~isempty(p)
    uialert(obj.Fig, "ICA denoising: " + strjoin(p, " "), "Spikes preview");
    return
end
K = obj.gatherSpikesSection();
secs = obj.SpkPreviewSecondsField.Value;
nWant = max(1, round(secs * d.Fs));
obj.SpkPreviewButton.Enable = "off";
cleanup = onCleanup(@() set(obj.SpkPreviewButton, "Enable", "on"));
obj.SpkPreviewLabel.Text = "Reading...";
drawnow;
try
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
    obj.SpkPreviewLabel.Text = txt;
catch ME
    obj.SpkPreviewLabel.Text = "Preview failed: " + string(ME.message);
end
end
