function runSignals(obj, opts)
%runSignals  Derived LFP / MUA / SPIKE / AUX / CSD .mat for each selected dataset (toMat).
%   The options come from EphysPipelineConfig.signalOptions (with the
%   dataset's manifest exclusions applied per Signals.ExcludeHandling).
%   Behavior data is written by the behavior step, not here. The common
%   reference of the Reference section (CAR / CMR; the datasets'
%   ArtifactConfig) is subtracted, once, from the signals whose
%   Signals.<TYPE>_Reference is on (MUA and SPIKE by default, not the LFP;
%   see deriveSignals' referenceSignals). With ICA.Enabled, the dataset's ICA
%   components (ICARemove) are taken out of the signals whose
%   Signals.<TYPE>_ICA is on (deriveSignals' icaSignals; logged as ICA),
%   at ICA's place in Denoise.Order (by default after the line noise,
%   before the references), and with LineNoise.Enabled the mains
%   interference of every amplifier signal: the model and the components are settled before the
%   signals are derived (prepareICAFor; a dataset whose components a run
%   must not take, EphysDataset.icaProblems, is an "error" row). With
%   Signals.BlankArtifacts the dataset's artifact periods (the manual ones,
%   plus the automatic detection when Artifacts.ApplyToSignals, as Sorting
%   and Spikes take them: artifactIntervalsForStep) are erased before any
%   signal is derived and recorded in every file (info.artifacts). Output:
%   <Signals.OutputDir or output folder>/
%   <Name><Suffix>.mat, or <Name><Suffix>_<TYPE>.mat per signal type when
%   Signals.SeparateFiles. A file there is kept unless its signal's
%   Signals.<TYPE>_Overwrite is on, or Signals.OverwriteStale and it was
%   made with other options than the config's now; a missing one is
%   written (signalsDecision). Every computed signal is derived, and only
%   the files to write are saved (toMat's Types), so with LFP_Overwrite
%   alone the LFP file is replaced and the MUA file kept. A dataset whose
%   files are all kept is skipped. A dataset another session works on
%   (RunLock) is skipped. One result row per output file.
%   With Signals.CSD the current source density is estimated along the
%   columns of the dataset's probe (probeFor: its own, a rule, the
%   default), from potentials derived with the CSD_* settings; a dataset
%   whose kept channels give it no column gets no _CSD file (signalsDecision's
%   "skip: no probe column for CSD", decided from the same channels the run
%   keeps; a _CSD file there is kept, never called up to date). The CSD is
%   derived only when its file is written (it feeds no other signal). An
%   estimator error (e.g. an iCSD method on a column with a gap, where a
%   dropped channel was) is the CSD file's error row, its message as the
%   estimator gave it, and the other files are written all the same. A
%   planned file the run does not write has a row saying why. The datasets'
%   bad channels are settled (prepareBadChannels) before the files are
%   decided.
%
%   Options: Datasets (indices), DryRun (log only).

arguments
    obj (1,1) EphysPipeline
    opts.Datasets (1,:) double = []
    opts.DryRun (1,1) logical = false
end

c = obj.Config;
G = c.Signals;
ds = obj.selected(opts.Datasets);
n = numel(ds);

for k = 1:n
    d = ds(k);
    if obj.CancelRequested
        obj.addResult("signals", d.Name, "canceled", "not run");
        continue
    end
    t0 = tic;
    out = obj.outputPathFor("signals", d);
    if d.NumFiles == 0 || d.RecordingFormat == "unknown"
        addRows("skipped", "no recording files");
        continue
    end
    busy = obj.inUse(d);
    if busy ~= ""
        addRows("skipped", busy);
        continue
    end
    try
        d.prepareBadChannels();   % settled before the channels are picked (and the CSD's decided)
    catch ME
        obj.log("[signals] %s: ERROR %s", d.Name, ME.message);
        addRows("error", string(ME.message));
        continue
    end
    there = isfile(out);
    [wr, ~, why] = EphysPipeline.signalsDecision(c, d, there);
    if ~any(wr)
        for jj = 1:numel(out)
            obj.addResult("signals", d.Name, "skipped", why(jj), out(jj), toc(t0));
        end
        continue
    end
    for jj = find(~wr)   % kept while the others are written
        obj.addResult("signals", d.Name, "skipped", why(jj), out(jj), 0);
    end
    out = out(wr);   % the rows below are the files written
    try
        [~, bad] = d.excludedChannels();
        sigOpts = EphysPipelineConfig.signalOptions(G, ExcludeChannels=d.ExcludeChannels, ...
            BadChannels=bad, NumChannels=d.NumChannels);
        writeTypes = sigOpts.dataTypeOut;   % one file holds them all
        if G.SeparateFiles
            writeTypes = writeTypes(wr);   % the files to write, in outputPathFor's order
            if ~any(writeTypes == "CSD")   % the CSD feeds no other signal: not derived when its file is not written
                sigOpts.dataTypeOut = sigOpts.dataTypeOut(sigOpts.dataTypeOut ~= "CSD");
                sigOpts.referenceSignals = sigOpts.referenceSignals(sigOpts.referenceSignals ~= "CSD");
                sigOpts.icaSignals = sigOpts.icaSignals(sigOpts.icaSignals ~= "CSD");
            end
        end
        if isfield(sigOpts, 'badChannels') || any(sigOpts.dataTypeOut == "CSD")
            sigOpts.probeFile = obj.probeFor(d);   % the geometry for them, the CSD's columns: its own probe, else the default
        end
        takesICA = c.ICA.Enabled && ~isempty(sigOpts.icaSignals);   % a signal takes the ICA projection
        if opts.DryRun
            what = "would write " + strjoin(writeTypes, "+");
            if ~all(wr)
                what = what + " (derives " + strjoin(sigOpts.dataTypeOut, "+") + ")";
            end
            if takesICA
                what = what + ", " + strjoin(sigOpts.icaSignals, "+") + " ICA denoised";
            end
            if (c.Reference.Mode ~= "none" || c.Reference.Local) && ~isempty(sigOpts.referenceSignals)
                how = upper(c.Reference.Mode);
                if c.Reference.Local && c.Reference.Mode == "none"
                    how = "locally";
                elseif c.Reference.Local
                    how = "locally then " + how;
                end
                what = what + ", " + strjoin(sigOpts.referenceSignals, "+") + " " + how + " referenced";
            end
            if G.BlankArtifacts
                what = what + ", artifact periods erased (" + ...
                    ternary(c.Artifacts.ApplyToSignals && c.Artifacts.Enabled, "manual + automatic", "manual") + ")";
            end
            obj.log("[signals] %s: dry run -> %s (%s)", d.Name, strjoin(out, ", "), what);
            addRows("dry run", what);
            continue
        end
        lo = 0;   % share of this dataset's progress an artifact detection took
        if G.BlankArtifacts
            obj.progress("signals", d.Name, k, n, 0, 1, "artifact intervals");
            [iv, src] = obj.artifactIntervalsForStep(d, c.Artifacts.ApplyToSignals, ...   % a detection fills the first half
                @(done, total, msg) obj.progress("signals", d.Name, k, n, done / max(total, 1) / 2, 1, "artifact intervals, " + msg));
            if src == "computed"; lo = 0.5; end
            sigOpts.artifactIntervals = iv;
        end
        if takesICA   % the model and its components first, in a quarter of what is left when it is fitted here
            if obj.prepareICAFor(d, @(done, total, msg) obj.progress("signals", d.Name, k, n, done / max(total, 1), 1, msg), ...
                    [lo, lo + (1 - lo) / 4])
                lo = lo + (1 - lo) / 4;
            end
        end
        cb = @(done, total, msg) obj.progress("signals", d.Name, k, n, lo + (1 - lo) * done / max(total, 1), 1, msg);
        % the hash after prepareICAFor settled the components; kept files not
        % made with these options keep the record from reading as up to date
        [~, ~, ~, prov] = EphysPipeline.signalsDecision(c, d, there, obj.provenanceFor("signals", d));
        r = d.toMat(File=obj.outputPathFor("signals:base", d), SeparateFiles=G.SeparateFiles, ...
            Types=writeTypes, SignalOptions=sigOpts, MatVersion=G.MatVersion, ...
            Overwrite=any(there(wr)), ProgressFcn=cb, Provenance=prov);
        d.writeManifest();   % its processing block: how the signals were made
        derived = string([r.signals.name]);   % the signals the run made (not only the files written)
        csdFailed = ~isempty(r.csdError);
        if any(sigOpts.dataTypeOut == "AUX") && ~any(derived == "AUX")
            obj.log("[signals] %s: no aux (accelerometer) inputs recorded; AUX not written", d.Name);
        end
        if csdFailed
            obj.log("[signals] %s: CSD ERROR %s; the other signals are written", d.Name, r.csdError.message);
        elseif any(sigOpts.dataTypeOut == "CSD") && ~any(derived == "CSD")
            obj.log("[signals] %s: the kept channels give the CSD no column on the probe (3 or more channels with positions on a shank); CSD not written", d.Name);
        elseif any(sigOpts.dataTypeOut == "CSD")
            obj.log("[signals] %s: CSD (%s) along the probe's columns, its potentials at %g Hz", d.Name, ...
                sigOpts.csd.Method, sigOpts.CSD_Fs);
        end
        if takesICA
            obj.log("[signals] %s: ICA denoising (%s), taken out of %s first", d.Name, ...
                EphysPipeline.icaChoiceText(d), strjoin(sigOpts.icaSignals, ", "));
        end
        if isfield(r.reference, 'local') && ~isempty(r.reference.local)
            obj.log("[signals] %s: local reference (%s), subtracted from %s first", d.Name, ...
                ManifestText.localReference(EphysDataset.localReferenceRecord(r.reference.local)), ...
                strjoin(r.reference.signals, ", "));
        end
        if r.reference.mode ~= "none"
            obj.log("[signals] %s: common %s reference over %d channel(s), subtracted from %s", d.Name, ...
                upper(r.reference.mode), numel(r.reference.channels), strjoin(r.reference.signals, ", "));
        end
        erased = "";
        if G.BlankArtifacts
            nIv = size(r.artifacts.intervals, 1);
            obj.log("[signals] %s: %d artifact period(s) erased before deriving (%s, %d samples)", ...
                d.Name, nIv, src, r.artifacts.nSamples);
            erased = sprintf(", %d artifact period(s) erased", nIv);
        end
        for j = 1:numel(r.file)
            what = r.types(min(j, numel(r.types)));
            if ~G.SeparateFiles && csdFailed
                what = what + " (the CSD left out: " + string(r.csdError.message) + ")";
            end
            obj.log("[signals] %s: wrote %s (%.1f MB, %.1f s)", d.Name, r.file(j), r.bytes(j) / 2^20, r.seconds);
            obj.addResult("signals", d.Name, "done", what + sprintf(", %.1f MB", r.bytes(j) / 2^20) + erased, ...
                r.file(j), toc(t0));
        end
        % A planned file the run did not write: its own row, saying why.
        for f = out(~ismember(EphysDataset.pathKey(out), EphysDataset.pathKey(r.file)))
            if endsWith(f, "_CSD.mat", 'IgnoreCase', true) && csdFailed
                obj.addResult("signals", d.Name, "error", string(r.csdError.message), f, toc(t0));
            elseif endsWith(f, "_CSD.mat", 'IgnoreCase', true)
                obj.addResult("signals", d.Name, "skipped", "no CSD: the kept channels give it no column on the probe " + ...
                    "(3 or more channels with positions on a shank); nothing written", f, toc(t0));
            elseif endsWith(f, "_AUX.mat", 'IgnoreCase', true)
                obj.addResult("signals", d.Name, "skipped", "no aux (accelerometer) inputs recorded; nothing written", ...
                    f, toc(t0));
            else
                obj.addResult("signals", d.Name, "skipped", "not written", f, toc(t0));
            end
        end
    catch ME
        if strcmp(ME.identifier, 'EphysPipeline:Canceled')
            obj.log("[signals] %s: canceled (nothing written)", d.Name);
            addRows("canceled", "canceled; nothing written");
            continue
        end
        obj.log("[signals] %s: ERROR %s", d.Name, ME.message);
        addRows("error", string(ME.message));
    end
end
if obj.CancelRequested
    error('EphysPipeline:Canceled', 'Canceled by user.');
end

    function addRows(status, message)
        % One result row per output file of the current dataset.
        for jj = 1:numel(out)
            obj.addResult("signals", d.Name, status, message, out(jj), toc(t0));
        end
    end
end


function out = ternary(cond, a, b)
if cond; out = a; else; out = b; end
end
