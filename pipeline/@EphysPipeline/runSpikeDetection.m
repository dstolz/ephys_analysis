function runSpikeDetection(obj, opts)
%runSpikeDetection  Threshold-detected spikes .mat per dataset (spikesToMat).
%   Detection options come from EphysPipelineConfig.detectOptions, the
%   channels from Spikes.Channels (all / manifest exclusions removed / list),
%   the sites Spikes.Coincidence compares from the dataset's probe
%   (probeFor; without one every copy is kept and the result says so),
%   the artifact periods (Spikes.ArtifactMode "erase", the default: erased
%   before detection; "reject": the events inside them dropped before the
%   coincidence pass) from the manual periods
%   plus the cached automatic detection when Artifacts.ApplyToSpikes.
%   With ICA.Enabled the dataset's ICA model and components are settled
%   first (prepareICAFor; a dataset whose components a run must not take,
%   EphysDataset.icaProblems, is an "error" row) and every read takes them out.
%   Output: <Spikes.OutputDir or output folder>/<Name><Suffix>.mat, kept
%   when it exists unless Spikes.Overwrite, or Spikes.OverwriteStale and it
%   was made with other options than the config's now (existingOutput); a
%   dataset another session works on (RunLock) is skipped.
%
%   Options: Datasets (indices), DryRun (log only).

arguments
    obj (1,1) EphysPipeline
    opts.Datasets (1,:) double = []
    opts.DryRun (1,1) logical = false
end

c = obj.Config;
K = c.Spikes;
dopt = EphysPipelineConfig.detectOptions(K, c.Parallel);
ds = obj.selected(opts.Datasets);
n = numel(ds);
if n > 0; obj.logParallel("spikes"); end
noProbe = warning('off', 'EphysDataset:spikesToMat:NoProbe');   % each result says so instead
restoreNoProbe = onCleanup(@() warning(noProbe)); %#ok<NASGU>

for k = 1:n
    d = ds(k);
    if obj.CancelRequested
        obj.addResult("spikes", d.Name, "canceled", "not run");
        continue
    end
    t0 = tic;
    out = obj.outputPathFor("spikes", d);
    if d.NumFiles == 0 || d.RecordingFormat == "unknown"
        obj.addResult("spikes", d.Name, "skipped", "no recording files", out, toc(t0));
        continue
    end
    busy = obj.inUse(d);
    if busy ~= ""
        obj.addResult("spikes", d.Name, "skipped", busy, out, toc(t0));
        continue
    end
    overwrite = K.Overwrite;
    if isfile(out)
        [overwrite, ~, kept] = obj.existingOutput("spikes", d, K.Overwrite, K.OverwriteStale);
        if ~overwrite
            obj.addResult("spikes", d.Name, "skipped", kept, out, toc(t0));
            continue
        end
    end
    try
        d.prepareBadChannels();   % settled before the channels are picked
        channels = EphysPipelineConfig.spikeChannels(K, d);
        if opts.DryRun
            obj.log("[spikes] %s: dry run -> %s", d.Name, out);
            obj.addResult("spikes", d.Name, "dry run", "would detect on " + numel(channels) + " channel(s)", out, toc(t0));
            continue
        end
        args = {};
        lo = 0;   % share of this dataset's progress an artifact detection took
        if K.ArtifactMode ~= "none"
            obj.progress("spikes", d.Name, k, n, 0, 1, "artifact intervals");
            [iv, src] = obj.artifactIntervalsForStep(d, c.Artifacts.ApplyToSpikes, ...   % a detection fills the first half
                @(done, total, msg) obj.progress("spikes", d.Name, k, n, done / max(total, 1) / 2, 1, "artifact intervals, " + msg));
            if src == "computed"; lo = 0.5; end
            args = {'ArtifactIntervals', iv};
        end
        % The ICA model (ICA.Enabled), when it is fitted here, takes a
        % quarter of what is left; then the weighted CAR's state, worked out
        % over the denoised channels, half of what is left after it.
        report = @(done, total, msg) obj.progress("spikes", d.Name, k, n, done / max(total, 1), 1, msg);
        span = [lo, lo + (1 - lo) / 4];
        if obj.prepareICAFor(d, report, span)
            lo = span(2);
        end
        span = [lo, (1 + lo) / 2];
        if obj.prepareWCARFor(d, report, span)
            lo = span(2);
        end
        cb =@(done, total, msg) obj.progress("spikes", d.Name, k, n, lo + (1 - lo) * done / max(total, 1), 1, msg);
        r = d.spikesToMat('File', out, 'DetectOptions', dopt, 'Channels', channels, ...
            'ProbeFile', obj.probeFor(d), 'ArtifactMode', K.ArtifactMode, 'MatVersion', K.MatVersion, ...
            'Overwrite', overwrite, 'ProgressFcn', cb, 'Provenance', obj.provenanceFor("spikes", d), args{:});
        d.writeManifest();   % its processing block: how the detections were made
        msg = sprintf("%d detected event(s), %d rejected", sum(r.nDetected), sum(r.nRejectedArtifact));
        if K.ArtifactMode == "erase"
            msg = msg + sprintf(", %d artifact period(s) erased before detection", size(iv, 1));
        end
        switch r.coincidence
            case "remove"
                msg = msg + sprintf(", %d coincident cop%s removed", sum(r.nCoincident), plural(sum(r.nCoincident)));
            case "tag"
                msg = msg + sprintf(", %d coincident cop%s tagged", sum(r.nCoincident), plural(sum(r.nCoincident)));
            otherwise
                if r.coincidenceNote ~= ""
                    msg = msg + ", " + r.coincidenceNote + ": coincident copies kept";
                end
        end
        obj.log("[spikes] %s: wrote %s (%s)", d.Name, r.file, msg);
        obj.addResult("spikes", d.Name, "done", msg, r.file, toc(t0));
    catch ME
        if strcmp(ME.identifier, 'EphysPipeline:Canceled')
            obj.log("[spikes] %s: canceled (nothing written)", d.Name);
            obj.addResult("spikes", d.Name, "canceled", "canceled; nothing written", out, toc(t0));
            continue
        end
        obj.log("[spikes] %s: ERROR %s", d.Name, ME.message);
        obj.addResult("spikes", d.Name, "error", string(ME.message), out, toc(t0));
    end
end
if obj.CancelRequested
    error('EphysPipeline:Canceled', 'Canceled by user.');
end
end


function s = plural(n)
if n == 1; s = "y"; else; s = "ies"; end
end
