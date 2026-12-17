function st = prepareICA(obj, opts)
%prepareICA  The ICA model of the recording, fitted once and kept, and the components' choice settled.
%   ST = ds.prepareICA() readies the ICA denoising for the reads when
%   ArtifactConfig.ICA.Enabled is on, and returns its state; ST is [] while
%   it is off. readChunkUV and readWindowUV take the projection it gives
%   (applyICA) out of the recording at ICA's place in
%   ArtifactConfig.DenoiseOrder (applyDenoise; by default after the line
%   noise and before the local and the common reference), so every
%   streaming consumer - artifact detection,
%   the noise levels of the fill, the sorting .bin, spike detection and
%   the app's views - reads the denoised signal. The streaming entry points
%   (toBin, artifactIntervals, analyzeArtifacts, noiseLevels, detectSpikes)
%   call it before any chunk is read, so a process-pool worker gets the
%   state with the dataset (ICAState) and never fits it again. analyzeArtifacts
%   and noiseLevels call it only while the reads may take
%   a projection (nothing chosen under Selection "manual" reads as without
%   ICA, so they fit nothing); the others stop on such a dataset first
%   (icaProblems).
%
%   The model (icaFit) is fitted on the channels every step keeps: all but
%   ExcludeChannels and the bad channels (excludedChannels; the bad
%   channels are settled first, prepareBadChannels). The others pass
%   through every read unchanged. With ICA.Groups "shank" each shank of
%   the probe the dataset is laid out on (ProbeFile, else
%   DefaultProbeFile: probeLayout; its kcoords) is fitted on its own
%   (icaFit's Groups, GroupName "shank"; the channels off the probe
%   together, as one more group; without a probe, or with one shank, all
%   together), and the model is the shanks' side by side (ST.groups,
%   ST.group: the shank of each component). The fit sample: segments of
%   ICA.FitSegmentSec seconds spread evenly over the recording, enough of
%   them for max(ICA.FitSamples, 30 x channels^2) rows (channels: those of
%   the largest shank under Groups "shank"; the whole
%   recording, but a last part shorter than a segment, when it is
%   shorter), each read as stored (the reader's readWindowUV) with
%   padding on both sides for the zero-phase filter of the sample and
%   trimmed back to the segment. The denoising steps placed before ICA in
%   ArtifactConfig.DenoiseOrder that act (denoiseSteps(Until="ICA"): in
%   the default order, line noise, ICA, reference, the line noise while
%   it is on; none while it is off, and the sample is then as stored)
%   are taken first, over all channels (applyDenoise; the padding is at
%   least lineNoiseMargin() with the line noise), so the model is fitted
%   on the signal it is applied to; a reference placed before ICA has its
%   channels settled first (prepareReference). The filter (filterContinuous, 4th-order
%   Butterworth; the padding is where its memory of an edge has fallen to
%   1e-6): a high-pass at ICA.FitHighpassHz, a low-pass at
%   ICA.FitLowpassHz, a band-pass between them when both are above 0, none
%   when both are 0. Both must be below the Nyquist frequency
%   (EphysDataset:prepareICA:FilterAboveNyquist). Only the fit sample is
%   filtered: the components are taken out of the broadband read. The
%   model's measures (icaFit) are taken on the filtered sample too, so a
%   low-pass below 6 kHz lowers spikeBand (at 300 Hz or below it is about 0, and
%   icaSpikeLike flags nothing), and the line harmonics above it no longer
%   count in lineRatio.
%   The rows inside the manual artifact periods (ManualArtifacts) are left
%   out of the fit (icaFit's Exclude) and used for its artifactRatio
%   measure. While the automatic detection is on and placed before ICA in
%   DenoiseOrder (detectsBefore(ArtifactConfig, "ICA")), the periods it
%   finds are left out too, with their bounds moved by hand
%   (ArtifactPeriods: by default fillPeriods(), the detection the dataset
%   holds or its cache, else one made on the recording as the steps before
%   "Detection" leave it, so before ICA); and the sample takes them filled
%   at Detection's place among its steps, before its filter (applyDenoise:
%   a line between the levels on either side, on every channel), as every
%   read the model is applied to does, so no artifact, nor its filter's
%   ringing, reaches the fit. Their rows then hold that line, and the
%   artifactRatio measure (icaFit) says about nothing of them. In the
%   default order the detection reads the denoised recording, after ICA,
%   and only the manual periods are left out. ICA.Tolerance is icaFit's Tolerance, the fit's convergence
%   threshold (NaN = the method's own); a fit that does not reach it is
%   the error icaFit:NotConverged. ICA.MaxIterations is icaFit's
%   MaxIterations, the most iterations the fit may take before it is that
%   error (NaN = the method's own). ICA.KeepUnconverged is icaFit's
%   KeepUnconverged: true keeps a fit that did not converge, as the fit
%   left it (ST.converged false, the warning icaFit:NotConverged), cached
%   and used as any other while it stays on and MaxIterations is the one
%   it was fitted under (icaModelUsable); else it is fitted again (a new
%   limit may converge; with KeepUnconverged off, that fit is the error
%   again). ICA.Device is icaFit's Device: "gpu"
%   runs picard's fit on the GPU when MATLAB has one it can use (else on
%   the CPU, with a warning); the model records where it ran
%   (options.Device). The sample must fit in memory: on Windows, its rows x
%   channels in double, with icaFit's working copies, are compared with
%   80% of the largest array MATLAB can make, and a sample that does not
%   fit is an error (EphysDataset:prepareICA:Memory) that names
%   ICA.FitSamples; it is never fitted on fewer rows than asked.
%
%   The state is kept in ds.ICAState and saved as
%   <outputFolder>/<Name>_ica.mat (variable icaState, with fingerprint, key,
%   nComponents, converged and maxIterations beside it, which icaProblems
%   reads without the model),
%   reused while its fingerprint matches: the reader, the recording files
%   (names, modified times), the sample count, rate and channel count, the
%   channels fitted, and ICA.Method, NumComponents, FitHighpassHz,
%   FitSegmentSec, FitSamples, Tolerance, Groups and FitLowpassHz
%   (EphysDataset.icaModelOptions; Tolerance only when set, not NaN and
%   not the method's own, icaSolverDefaults: the method's own fits the
%   same model as NaN, so both keep the models fitted before the option
%   existed, and their keys; Groups only when "shank", with the probe's
%   path and each channel's shank, icaFingerprint; FitLowpassHz only when
%   not 0, so the models fitted before it existed keep theirs), and the
%   steps placed before ICA with what decides each (only when there is
%   one, icaFingerprint: so changing the order or such a step's settings
%   fits the model again and voids the components chosen on it; the
%   detection placed before ICA counts as such a step, with its detector
%   settings). Not the manual periods (nor the bounds moved by hand),
%   MaxIterations, KeepUnconverged, Device, TaperUm (it shapes
%   what is taken out, not the model: icaProjection), Selection, LineHz or
%   the Suggest_* rules: changing those keeps the model (the measures
%   icaSuggest reads were taken at the LineHz of the fit; a fit stops where
%   it converges, so the iteration limit only decides whether a slow one
%   fails; the CPU and the GPU fit the same model up to rounding), all but
%   a model that did not converge, which the two options decide on (above).
%   ST.key names the
%   model itself: optionsHash of the fingerprint, how it was made ("fit" or
%   "given"), the channels fitted and U (a chain of optionsHash over U's
%   rows, so to jsonencode's digits). A model fitted again (a deleted
%   <Name>_ica.mat, Refresh, another machine or release) keeps its key, and
%   the choice made on it, only when it reproduces U; any other model has
%   another key and voids the choice (below). Before <Name>_ica.mat is
%   written over by another model, the model in it is kept as
%   <Name>_ica_<key>.mat beside it while a choice made by hand (ICARemove or
%   ICARemoveSource set, the source not "suggested") names its components
%   (ICAModelKey is its key), with that choice added as the variable choice
%   (remove, source, model, replacedBy: the new model's key, kept: when);
%   the voided choice's warning names the file. When that copy cannot be
%   made, <Name>_ica.mat is not written over (the warning
%   EphysDataset:prepareICA:Keep; the new model is held, not cached).
%
%   Components chosen by hand lock their model (icaChosenByHand: ICARemove
%   or ICARemoveSource set, the source not "suggested", ICAModelKey not
%   ""): without Refresh or Model, prepareICA returns the model whose key is
%   ICAModelKey (held, else read from <Name>_ica.mat or
%   <Name>_ica_<key>.mat: icaCuratedState) whatever its fingerprint, so a
%   change of the ICA options, the steps before ICA, the bad channels, the
%   recording's metadata or the code fits nothing and the choice, the
%   manifest and the files stay as they are. Nothing else is done first:
%   no channel is settled and no manifest written. When that model is not
%   at hand, or no longer fits the recording's channels, it is the error
%   EphysDataset:prepareICA:CuratedModelMissing and nothing is fitted or
%   voided. Only Refresh (the ICA components window's Fit again) or a model
%   given replaces it; the rules below then apply. What follows describes
%   every other dataset.
%
%   The choice (ICARemove, ICARemoveSource, ICAModelKey: the key of the
%   model the choice was made on, "" while there is no choice) is settled
%   on every call, held state or not:
%     - a choice made on another model (ICAModelKey not "" and not ST.key)
%       is voided: ICARemove none, ICARemoveSource "", with the warning
%       EphysDataset:prepareICA:ChoiceVoided (components are numbered per
%       fit and do not carry from one model to another). ICAModelKey goes
%       back to "", except for a choice made by hand (source "manual", or
%       components set without a source) under Selection "auto": it keeps
%       the old key, which marks the dataset as waiting for a person. Such a
%       choice is never replaced by a suggestion: until components are
%       chosen again the reads take nothing out and icaProblems stops the
%       steps that write (toBin, detectSpikes, artifactIntervals,
%       deriveSignals);
%     - components set without a source (a script setting ICARemove) are
%       marked "manual";
%     - a choice ("manual" or "suggested") made before any model takes
%       ICAModelKey = ST.key;
%     - with ICA.Selection "auto", ICARemoveSource "" and ICAModelKey ""
%       (never chosen, or a voided suggestion), icaSuggest chooses (its
%       rules from the Suggest_* options), marked "suggested", ICAModelKey
%       ST.key.
%   The manifest is written when any of these changed something, as
%   prepareReference does for ReferenceExclude; never from a pool worker
%   (the entry points settle the choice on the client first). With
%   Selection "manual" a dataset whose components were never chosen reads
%   as without ICA (applyICA removes nothing) and a run stops on it
%   (icaProblems). To choose from a script: st = ds.prepareICA(); then
%   ds.ICARemove = [...]; ds.ICARemoveSource = "manual";
%   ds.ICAModelKey = st.key (the components of that model).
%
%   The ICA options are checked first (EphysDataset.validateICA: error
%   EphysDataset:ICA:Bad for a value out of its range).
%
%   Options
%     Refresh       false (default); true fits the model again
%     Cache         true (default): read and write <Name>_ica.mat
%     ProgressFcn   ProgressFcn(done, total, message) before each segment
%                   of the fit sample, before the fit, during it (icaFit's
%                   ProgressFcn: every Picard iteration, before each rica
%                   fit) and before the components are measured; it may
%                   throw to abort. done / total goes from 0 to 1 over the
%                   whole work, never back: reading the sample is its
%                   first quarter, the fit (usually far the longer) the
%                   rest. A ProgressFcn that takes a fourth argument gets
%                   INFO too: INFO.phase, "sample" (reading the fit
%                   sample) or "fit", and INFO.fraction, 0 to 1 within that
%                   phase (the progress dialog restarts its estimate of
%                   the time left at a new phase).
%     Model         a model to use in place of a fit ([] default): a
%                   struct with icaFit's fields, at least U [nComp x nGood]
%                   and A [nGood x nComp] for the channels the fit would
%                   take (a model fitted elsewhere, or a test's), finite.
%                   It is kept and cached as a fit is, under a key of its
%                   own (so a later call without Model reuses it from the
%                   cache, as a fit, until Refresh). Without icaFit's
%                   measures, Selection "auto" cannot suggest from it.
%     ArtifactPeriods  the artifact periods the fit leaves out while the
%                   automatic detection is placed before ICA: a [k x 2]
%                   matrix of [tStart tEnd) seconds, the manual periods
%                   merged with the detected ones (artifactIntervals'
%                   output), or a function that returns one, called only
%                   when a model is fitted ([] default: fillPeriods(), the
%                   detection held or cached, else one over the whole
%                   recording). The sample is read with them filled.
%                   EphysPipeline.prepareICAFor passes its cached detection
%                   (artifactIntervalsFor). Not used otherwise: the fit
%                   then leaves out the manual periods alone.
%
%   ST fields: icaFit's model (schema, method, options, Fs, nSamples,
%   nChannels, nComponents, rank, mean, U, A, converged, iterations,
%   convergence, measures, channelShare) plus key, fingerprint, inputs (the fingerprint
%   without the files' times, which a held state is compared with),
%   channels (the recording channels fitted, U's columns), fit (segments,
%   segmentSamples, samplesWanted, starts: each segment's first sample,
%   0-based, excludedIntervals: the artifact periods left out (the manual
%   ones, and the detected ones while the detection comes before ICA),
%   detected: true when the detected ones were among them, highpassHz,
%   lowpassHz: the filter's cut-offs, 0 = none; NaN for a model given; a
%   model fitted before the low-pass existed has no lowpassHz), seconds
%   and created.
%
%   Needs a reader with random access (supportsRandomAccess) to fit
%   (EphysDataset:prepareICA:NoRandomAccess), the Signal Processing
%   Toolbox (BUTTER, FILTFILT) and what icaFit needs for ICA.Method.
%
%   See also icaFit, icaSuggest, icaProjection, EphysDataset.applyICA,
%   EphysDataset.icaProblems, EphysDataset.icaRecord.

arguments
    obj (1,1) EphysDataset
    opts.Refresh (1,1) logical = false
    opts.Cache (1,1) logical = true
    opts.ProgressFcn = []
    opts.Model = []
    opts.ArtifactPeriods = []
end

st = [];
acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
c = acfg.ICA;
if isequal(c.Enabled, false)
    return
end
c = EphysDataset.validateICA(c);   % EphysDataset:ICA:Bad for a value out of range
given = ~isempty(opts.Model);
obj.requireReader('prepareICA');
if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
Fs = obj.Fs;
N = obj.NumSamples;
nCh = obj.NumChannels;
if ~(isfinite(Fs) && Fs > 0 && isfinite(N) && N > 0 && isfinite(nCh) && nCh > 0)
    error('EphysDataset:prepareICA:NoMetadata', ...
        'The rate, sample count or channel count of %s is unknown.', obj.Name);
end

% Components chosen by hand lock their model: it is used as it is, whatever
% changed since, and nothing is fitted, settled or written (icaCuratedState).
% Only Refresh (Fit again) or a model given replaces it.
if ~opts.Refresh && ~given && icaChosenByHand(obj)
    [held, loaded] = icaCuratedState(obj, c, true);
    if isempty(held)
        error('EphysDataset:prepareICA:CuratedModelMissing', ...
            ['The ICA components of %s (%s) were chosen by hand on model %s, which is not in %s ' ...
             '(nor kept as %s), or no longer fits the recording''s channels. Nothing is fitted, so the ' ...
             'choice is not lost: put that file back, or press Fit again in the ICA components window ' ...
             '(prepareICA(Refresh=true)) to fit a new model and choose its components.'], ...
            obj.Name, EphysDataset.formatChannelList(obj.ICARemove), obj.ICAModelKey, ...
            obj.Name + "_ica.mat", obj.Name + "_ica_" + obj.ICAModelKey + ".mat");
    end
    if loaded; obj.ICAState = held; end
    st = held;   % its key is ICAModelKey: settleChoice would change nothing
    return
end

% The state at hand (every read asks): its channels were settled before it
% was fitted, so they are not settled again.
if ~opts.Refresh && ~given
    held = icaStateAtHand(obj, c, false);
    if ~isempty(held)
        st = settleChoice(obj, held, c);
        return
    end
end
pre = obj.denoiseSteps(Until="ICA");   % the steps the fit sample takes before ICA (DenoiseOrder: by default the line noise, while it is on)
if any(pre == "Reference")
    obj.prepareReference();    % the reference's channels settled before the sample is referenced (and the bad channels)
else
    obj.prepareBadChannels();  % the channels fitted leave out the bad channels (icaFingerprint)
end
if ~opts.Refresh && ~given
    [held, loaded] = icaStateAtHand(obj, c, opts.Cache);
    if ~isempty(held)
        if loaded; obj.ICAState = held; end
        st = settleChoice(obj, held, c);
        return
    end
end

[inputs, ch] = icaFingerprint(obj, c);
nGood = numel(ch);
if nGood < 2
    error('EphysDataset:prepareICA:TooFewChannels', ...
        'ICA of %s needs at least two channels; %d are left once the excluded and bad channels are out.', ...
        obj.Name, nGood);
end
cacheFile = fullfile(obj.outputFolder(), obj.Name + "_ica.mat");
t0 = tic;

if given
    model = givenModel(opts.Model, nGood, c, obj.Name);
    [~, ~, fp] = icaFingerprint(obj, c, true);
    tag = "given";
    fit = struct('segments', 0, 'segmentSamples', NaN, 'samplesWanted', NaN, 'starts', zeros(1, 0), ...
        'excludedIntervals', zeros(0, 2), 'detected', false, 'highpassHz', NaN, 'lowpassHz', NaN);
    fprintf('ICA of %s: a model given over %d channel(s), %d component(s).\n', obj.Name, nGood, size(model.U, 1));
else
    if ~obj.supportsRandomAccess()
        error('EphysDataset:prepareICA:NoRandomAccess', ...
            ['The ICA model of %s cannot be fitted: its reader cannot read a window of the recording, ' ...
             'which the fit sample (segments spread over the recording) needs. Turn ICA off for it.'], obj.Name);
    end
    [~, ~, fp, groups] = icaFingerprint(obj, c, true);   % groups: each channel's shank under Groups "shank", else []
    tag = "fit";
    [nWide, byShank] = widestGroup(groups, nGood);

    % The segments: FitSegmentSec each, enough for the rows wanted, spread
    % evenly; the whole recording (cut into segments) when it is shorter.
    want = max(c.FitSamples, 30 * nWide^2);
    segLen = min(N, max(1, round(c.FitSegmentSec * Fs)));
    nWhole = floor(N / segLen);
    nSeg = ceil(want / segLen);
    if nSeg >= nWhole
        nSeg = nWhole;
        starts = (0:nSeg - 1) * segLen;
    else
        starts = round(linspace(0, N - segLen, nSeg));
    end
    nRows = nSeg * segLen;
    checkFitMemory(obj, nRows, nGood, c, want, nWide);
    [fType, fCut, fText] = fitFilter(c, Fs, obj.Name);
    pad = filterPad(fType, fCut, Fs, 1e-6);
    if any(pre == "LineNoise")
        pad = max(pad, obj.lineNoiseMargin());   % the line noise settles over its margins too
    end
    total = 4 * nSeg;   % the sample's nSeg segments, then the fit as 3 * nSeg (see ProgressFcn)
    fprintf('ICA of %s: fitting (%s%s) on %d channel(s)%s, %d segment(s) of %.4g s (%d rows), %s.\n', ...
        obj.Name, c.Method, onGPU(c.Method == "picard" && c.Device == "gpu"), ...
        nGood, shankText(groups, byShank), nSeg, segLen / Fs, nRows, fText);

    % The artifact periods left out of the fit: the manual ones, and the
    % detected ones while the detection is placed before ICA (fitPeriods).
    [periods, detected] = fitPeriods(obj, acfg, opts.ArtifactPeriods, ...
        @(i, n, name) report(0, total, sprintf('ICA: artifact detection before the fit, %s (%d/%d)', name, i, n), ...
        "sample", 0));

    % The fit sample, as stored but for the steps placed before ICA (by
    % default the line noise, while it is on), filtered (fitFilter).
    manualRows = EphysDataset.artifactSamples(periods, Fs, N);   % [first last], 1-based
    X = zeros(nRows, nGood);
    exclude = false(nRows, 1);
    for i = 1:nSeg
        report(i - 1, total, sprintf('ICA: fit sample, segment %d/%d', i, nSeg), "sample", (i - 1) / nSeg);
        a = starts(i);
        r0 = max(0, a - pad);
        r1 = min(N, a + segLen + pad);
        R = obj.Reader.readWindowUV(r0, r1 - r0);
        if size(R, 1) ~= r1 - r0 || size(R, 2) ~= nCh
            error('EphysDataset:prepareICA:ShortRead', ...
                '%s returned %d x %d for rows %d-%d (expected %d x %d).', obj.Name, ...
                size(R, 1), size(R, 2), r0 + 1, r1, r1 - r0, nCh);
        end
        R = obj.applyDenoise(double(R), FirstRow=r0 + 1, Steps=pre, FillPeriods=periods);   % over all channels: the reference takes them; the periods filled at Detection's place
        R = R(:, ch);
        if fType ~= ""
            R = obj.filterContinuous(R, Type=fType, Cutoff=fCut, Fs=Fs);
        end
        rows = (i - 1) * segLen + (1:segLen);
        X(rows, :) = R(a - r0 + (1:segLen), :);
        for k = 1:size(manualRows, 1)   % the artifact periods inside this segment
            lo = max(manualRows(k, 1), a + 1);
            hi = min(manualRows(k, 2), a + segLen);
            if hi >= lo
                exclude((i - 1) * segLen + (lo - a : hi - a)) = true;
            end
        end
    end
    R = []; %#ok<NASGU> frees the last segment
    if nnz(~exclude) < 2 * nGood
        error('EphysDataset:prepareICA:TooFewRows', ...
            ['ICA of %s: %d of the %d rows of the fit sample are outside the %s, ' ...
             'fewer than twice the %d channel(s).'], obj.Name, nnz(~exclude), nRows, ...
            ternaryText(detected, 'artifact periods (manual and detected)', 'manual artifact periods'), nGood);
    end
    fit = struct('segments', nSeg, 'segmentSamples', segLen, 'samplesWanted', want, 'starts', starts, ...
        'excludedIntervals', periodsIn(periods, starts, segLen, Fs), 'detected', detected, ...
        'highpassHz', c.FitHighpassHz, 'lowpassHz', c.FitLowpassHz);
    report(nSeg, total, sprintf('ICA: fitting (%s)', c.Method), "fit", 0);
    fitProgress = [];
    if ~isempty(opts.ProgressFcn)
        fitProgress = @(f, msg) report(nSeg + 3 * nSeg * f, total, msg, "fit", f);
    end
    model = icaFit(X, Fs=Fs, Method=c.Method, NumComponents=c.NumComponents, Exclude=exclude, ...
        SegmentSamples=segLen, LineHz=c.LineHz, Tolerance=c.Tolerance, MaxIterations=c.MaxIterations, ...
        KeepUnconverged=c.KeepUnconverged, Device=c.Device, ProgressFcn=fitProgress, ...
        Groups=groups, GroupName="shank");
    X = []; %#ok<NASGU> frees the sample
end

st = model;
key = modelKey(fp, tag, ch, model.U);
st.key = key;
st.fingerprint = fp;
st.inputs = inputs;
st.channels = ch;
st.fit = fit;
st.seconds = toc(t0);
st.created = string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
obj.ICAState = st;
converged = ~isfield(st, 'converged') || isempty(st.converged) || logical(st.converged(1));
unconverged = '';
if ~converged
    unconverged = ', kept though the fit did not converge (ICA.KeepUnconverged)';
end
fprintf('ICA of %s: %d component(s) over %d channel(s), in %.1f s%s%s (model %s).\n', obj.Name, ...
    size(st.U, 1), nGood, st.seconds, onGPU(isfield(st, 'options') && isfield(st.options, 'Device') ...
    && st.options.Device == "gpu"), unconverged, key);
kept = "";
if opts.Cache
    icaState = st; %#ok<NASGU> saved by name
    fingerprint = st.fingerprint; %#ok<NASGU> and, small, what icaProblems reads without the model
    key = st.key;
    nComponents = size(st.U, 1); %#ok<NASGU>
    maxIterations = NaN;   % the limit a fit that did not converge stopped at (icaModelUsable)
    if isfield(st, 'options') && isstruct(st.options) && isfield(st.options, 'MaxIterations')
        maxIterations = st.options.MaxIterations;
    end
    [kept, mayWrite] = keepChosenModel(obj, cacheFile, key);   % the model a choice by hand was made on, before it is written over
    if mayWrite
        try
            outDir = fileparts(cacheFile);
            if ~isfolder(outDir); mkdir(outDir); end
            save(cacheFile, 'icaState', 'fingerprint', 'key', 'nComponents', 'converged', 'maxIterations');
        catch ME
            warning('EphysDataset:prepareICA:Cache', ...
                'Could not save the ICA model of %s: %s', obj.Name, ME.message);
        end
    end
end
st = settleChoice(obj, st, c, kept);

    function report(done, total, msg, phase, fraction)
        if isempty(opts.ProgressFcn); return; end
        if takesInfo(opts.ProgressFcn)
            opts.ProgressFcn(done, total, string(msg), struct('phase', phase, 'fraction', fraction));
        else
            opts.ProgressFcn(done, total, string(msg));
        end
    end
end


function [type, cutoff, text] = fitFilter(c, Fs, name)
%fitFilter  The zero-phase filter of the fit sample, as filterContinuous
%   takes it: TYPE "highpass" at ICA.FitHighpassHz, "lowpass" at
%   ICA.FitLowpassHz, "bandpass" [FitHighpassHz FitLowpassHz] when both are
%   above 0, "" (none) when both are 0; CUTOFF in Hz, and TEXT for the
%   message ("high-pass 1 Hz" as it always said without a low-pass). A
%   cut-off at or above the Nyquist frequency FS/2 is the error
%   EphysDataset:prepareICA:FilterAboveNyquist (validateICA checked the
%   rest: both 0 or more, the low-pass above the high-pass).
hp = c.FitHighpassHz;
lp = c.FitLowpassHz;
nyq = Fs / 2;
for f = ["FitHighpassHz" "FitLowpassHz"]
    if c.(f) >= nyq
        error('EphysDataset:prepareICA:FilterAboveNyquist', ...
            ['ICA.%s (%g Hz) must be below the Nyquist frequency of %s (%g Hz, half its rate of %g Hz), ' ...
             'or 0 (none).'], f, c.(f), name, nyq, Fs);
    end
end
if lp == 0
    type = "";
    cutoff = hp;
    if hp > 0; type = "highpass"; end
    text = sprintf('high-pass %.4g Hz', hp);
elseif hp == 0
    type = "lowpass";
    cutoff = lp;
    text = sprintf('low-pass %.4g Hz', lp);
else
    type = "bandpass";
    cutoff = [hp lp];
    text = sprintf('band-pass %.4g-%.4g Hz', hp, lp);
end
end


function t = onGPU(tf)
%onGPU  " on the GPU" for the messages when TF, else "".
t = '';
if tf; t = ' on the GPU'; end
end


function [n, byShank] = widestGroup(groups, nGood)
%widestGroup  The channel count of the largest group fitted on its own
%   (Groups "shank": GROUPS, each channel's shank, NaN off the probe,
%   together; else all NGOOD channels) and whether there is more than one.
byShank = false;
n = nGood;
if isempty(groups); return; end
g = groups;
g(isnan(g)) = Inf;                    % off the probe: one group
[~, ~, idx] = unique(g);
counts = accumarray(idx(:), 1);
n = max(counts);
byShank = numel(counts) > 1;
end


function t = shankText(groups, byShank)
%shankText  ", each of 4 shanks on its own" for the messages under Groups
%   "shank"; ", together (Groups ""shank"": ...)" when there is one group.
t = '';
if isempty(groups); return; end
if ~byShank
    t = ' together (ICA.Groups "shank", but the probe gives them one shank, or there is no probe)';
    return
end
n = numel(unique(groups(~isnan(groups))));
t = sprintf(', each of %d shank(s) on its own', n);
if any(isnan(groups))
    t = [t ' (the channels off the probe together, as one more)'];
end
end


function tf = takesInfo(f)
%takesInfo  True when the progress function F takes a fourth argument (INFO), or any number (varargin).
tf = false;
try
    n = nargin(f);
    tf = n >= 4 || n < 0;
catch
end
end


function st = settleChoice(obj, st, c, kept)
%settleChoice  The components' choice made valid for the model ST (see the
%   help). KEPT is the file keepChosenModel kept the old model in ("" for none),
%   named in the warning of a voided choice.
if nargin < 4; kept = ""; end
changed = false;
key = string(st.key);
chosen = ~isempty(obj.ICARemove) || obj.ICARemoveSource ~= "";
if chosen && obj.ICAModelKey ~= "" && obj.ICAModelKey ~= key
    byHand = obj.ICARemoveSource ~= "suggested";   % "manual", or set by a script without a source
    wait = byHand && c.Selection == "auto";
    more = '';
    if kept ~= ""
        more = sprintf(' The model they were chosen on is kept in %s, with the choice (variable choice).', kept);
    end
    if wait
        more = [more ' It is not replaced by a suggestion (Selection "auto" suggests only for a dataset ' ...
            'whose components were never chosen by hand); until they are chosen again the reads take ' ...
            'no component out and the steps that write stop on it (icaProblems).'];
    end
    warning('EphysDataset:prepareICA:ChoiceVoided', ...
        ['The ICA components of %s (%s, %s) were chosen on model %s, but its model is now %s ' ...
         '(fitted again: other settings, channels or recording, or a fit that did not reproduce the ' ...
         'model). Components are numbered per model, ' ...
         'so the choice is voided; choose them again.%s'], obj.Name, ...
        EphysDataset.formatChannelList(obj.ICARemove), obj.ICARemoveSource, obj.ICAModelKey, key, more);
    obj.ICARemove = double.empty(1, 0);
    obj.ICARemoveSource = "";
    if ~wait
        obj.ICAModelKey = "";   % no choice, so no model it was made on
    end                         % else the old key marks a hand-made choice voided (icaProblems)
    changed = true;
end
if ~isempty(obj.ICARemove) && obj.ICARemoveSource == ""
    obj.ICARemoveSource = "manual";   % set by hand (a script) without saying where it came from
    changed = true;
end
if obj.ICARemoveSource ~= "" && obj.ICAModelKey ~= key
    obj.ICAModelKey = key;            % the model the choice is made on (a choice set before any fit)
    changed = true;
end
if c.Selection == "auto" && obj.ICARemoveSource == "" && obj.ICAModelKey == ""
    rules = struct('Breadth', c.Suggest_Breadth, 'CarCorr', c.Suggest_CarCorr, ...
        'LineRatio', c.Suggest_LineRatio, 'Kurtosis', c.Suggest_Kurtosis, ...
        'ArtifactRatio', c.Suggest_ArtifactRatio);
    [remove, why] = icaSuggest(st, rules);
    remove = reshape(double(remove), 1, []);
    obj.ICARemove = remove;
    obj.ICARemoveSource = "suggested";
    obj.ICAModelKey = key;
    if isempty(remove)
        fprintf('ICA of %s: no component suggested (Selection "auto").\n', obj.Name);
    else
        fprintf('ICA of %s: component(s) %s suggested (%s).\n', obj.Name, ...
            EphysDataset.formatChannelList(remove), strjoin(string(why), "; "));
    end
    changed = true;
end
if changed && ~onWorker()
    obj.writeManifest();   % never from a pool worker: the client settled the choice before the chunks
end
end


function [kept, mayWrite] = keepChosenModel(obj, cacheFile, newKey)
%keepChosenModel  Keep the model a choice by hand was made on before CACHEFILE is written over.
%   [KEPT, MAYWRITE] = keepChosenModel(DS, CACHEFILE, NEWKEY), before the
%   model NEWKEY is saved as CACHEFILE (<Name>_ica.mat): while DS holds a
%   choice made by hand (ICARemove or ICARemoveSource set, the source not
%   "suggested") on the model CACHEFILE holds (its key is ICAModelKey, and not
%   NEWKEY), that file is copied to <Name>_ica_<key>.mat beside it, with the
%   variable choice added (remove, source, model: the key it was made on,
%   replacedBy: NEWKEY, kept: when), so a refit (other settings, channels or
%   code) never destroys the model whose component numbers the choice names.
%   KEPT is that file ("" when nothing needed keeping). MAYWRITE is false
%   when the old model could not be kept (or its key not read): CACHEFILE is
%   then left as it is, with the warning EphysDataset:prepareICA:Keep.
kept = "";
mayWrite = true;
if ~isfile(cacheFile) || ~icaChosenByHand(obj)
    return
end
try
    if ismember('key', who('-file', cacheFile))
        S = load(cacheFile, 'key');
        oldKey = string(S.key);
    else   % a file written before the key was saved beside the state
        S = load(cacheFile, 'icaState');
        oldKey = string(S.icaState.key);
    end
catch ME
    mayWrite = false;
    warning('EphysDataset:prepareICA:Keep', ...
        ['Could not read the key of the ICA model of %s in %s, on which components were chosen by hand ' ...
         '(%s), so the file is not written over: %s'], obj.Name, cacheFile, ...
        EphysDataset.formatChannelList(obj.ICARemove), ME.message);
    return
end
if oldKey ~= obj.ICAModelKey || oldKey == string(newKey)
    return   % not the model the choice was made on, or that very model again
end
[folder, base] = fileparts(cacheFile);
target = string(fullfile(folder, base + "_" + oldKey + ".mat"));
try
    copyfile(cacheFile, target, 'f');
    choice = struct('remove', reshape(double(obj.ICARemove), 1, []), 'source', obj.ICARemoveSource, ...
        'model', oldKey, 'replacedBy', string(newKey), ...
        'kept', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'))); %#ok<NASGU> saved by name
    save(target, 'choice', '-append');
    kept = target;
    fprintf('ICA of %s: the model %s, on which component(s) %s were chosen by hand, is kept in %s.\n', ...
        obj.Name, oldKey, EphysDataset.formatChannelList(obj.ICARemove), target);
catch ME
    mayWrite = false;
    warning('EphysDataset:prepareICA:Keep', ...
        ['Could not keep the ICA model of %s on which components were chosen by hand (%s) in %s, ' ...
         'so %s is not written over: %s'], obj.Name, EphysDataset.formatChannelList(obj.ICARemove), ...
        target, cacheFile, ME.message);
end
end


function tf = onWorker()
%onWorker  True on a parallel pool worker (getCurrentTask), false otherwise
%   and without the Parallel Computing Toolbox.
tf = false;
try
    tf = ~isempty(getCurrentTask());
catch
end
end


function model = givenModel(model, nGood, c, name)
%givenModel  A model given to prepareICA, checked against the channels fitted.
if ~(isstruct(model) && isscalar(model) && all(isfield(model, {'U', 'A'})))
    error('EphysDataset:prepareICA:BadModel', 'Model must be a struct with at least U and A (icaFit''s fields).');
end
U = double(model.U);
A = double(model.A);
if size(U, 2) ~= nGood || ~isequal(size(A), [nGood, size(U, 1)]) || isempty(U)
    error('EphysDataset:prepareICA:BadModel', ...
        ['The model given for %s has U %s and A %s; the fit takes %d channel(s), so U must be ' ...
         '[components x %d] and A [%d x components].'], name, mat2str(size(U)), mat2str(size(A)), nGood, nGood, nGood);
end
if ~all(isfinite(U), 'all') || ~all(isfinite(A), 'all')
    error('EphysDataset:prepareICA:BadModel', 'The model given for %s has NaN or Inf in U or A.', name);
end
model.U = U;
model.A = A;
if ~isfield(model, 'method'); model.method = "given"; end
if ~isfield(model, 'nComponents'); model.nComponents = size(U, 1); end
if ~isfield(model, 'nChannels'); model.nChannels = nGood; end
if ~isfield(model, 'options'); model.options = struct('Method', c.Method); end
end


function key = modelKey(fp, tag, ch, U)
%modelKey  The model's key: optionsHash of the fingerprint FP, TAG ("fit"
%   or "given"), the channels fitted CH and the unmixing matrix U. U enters
%   as a chain of optionsHash over its rows (each row's jsonencode text, so
%   to jsonencode's digits; optionsRecord would reduce a whole U over
%   64 kB to its size), so a model that differs in any weight, order or
%   sign has another key, and a fit that reproduces the model bit for bit
%   (the same input, machine and release) the same one.
h = "";
for k = 1:size(U, 1)
    h = EphysDataset.optionsHash(struct('previous', h, 'row', double(U(k, :))));
end
key = EphysDataset.optionsHash(struct('fingerprint', string(fp), 'model', string(tag), ...
    'channels', ch, 'nComponents', size(U, 1), 'U', h));
end


function iv = periodsIn(iv, starts, segLen, Fs)
%periodsIn  The [k x 2] second periods IV that overlap a segment of the fit sample.
if isempty(iv)
    iv = zeros(0, 2);
    return
end
a = starts(:).' / Fs;
b = (starts(:).' + segLen) / Fs;
keep = false(size(iv, 1), 1);
for k = 1:size(iv, 1)
    keep(k) = iv(k, 2) > iv(k, 1) && any(iv(k, 1) < b & iv(k, 2) > a);
end
iv = iv(keep, :);
end


function [iv, detected] = fitPeriods(obj, acfg, given, progress)
%fitPeriods  The artifact periods (s) the fit leaves out: DS's manual periods,
%   merged with the detected ones (bounds moved by hand included) while the
%   automatic detection is placed before ICA (EphysDataset.detectsBefore).
%   GIVEN is prepareICA's ArtifactPeriods: those periods, a function that
%   gives them, or [] for fillPeriods() (the detection held or cached, else
%   one made here: PROGRESS hears its chunks). DETECTED is whether the
%   detected periods are among them.
iv = obj.ManualArtifacts;
if isempty(iv); iv = zeros(0, 2); end
detected = EphysDataset.detectsBefore(acfg, "ICA");
if ~detected
    return
end
if isa(given, 'function_handle')
    given = given();
elseif isequal(given, [])
    given = obj.fillPeriods(ProgressFcn=progress);   % never reads ICA: it is placed after the detection
end
iv = EphysDataset.mergeIntervals([iv; double(reshape(given, [], 2))]);
end


function t = ternaryText(tf, a, b)
if tf; t = a; else; t = b; end
end


function checkFitMemory(obj, nRows, nGood, c, want, nWide)
%checkFitMemory  Refuse a fit sample that would not fit in memory: its rows
%   x channels in double, four times (the sample, its centered and whitened
%   copies, icaFit's working copy), against 80% of the largest array MATLAB
%   can make (the MEMORY function, Windows only; no check elsewhere).
if ~ispc || ~exist('memory', 'file')
    return
end
try
    m = memory;
    limit = 0.8 * m.MaxPossibleArrayBytes;
catch
    return
end
need = 4 * 8 * nRows * nGood;
if need <= limit
    return
end
gb = @(b) b / 2^30;
error('EphysDataset:prepareICA:Memory', ...
    ['The ICA fit sample of %s, %d rows x %d channel(s), needs about %.1f GB, more than the %.1f GB ' ...
     'allowed (80%% of the largest array MATLAB can make). Lower ICA.FitSamples (now %d; the sample takes ' ...
     'at least 30 x channels^2 = %d rows whatever it says, %d here), or fit on a machine with more memory.'], ...
    obj.Name, nRows, nGood, gb(need), gb(limit), c.FitSamples, 30 * nWide^2, want);
end
