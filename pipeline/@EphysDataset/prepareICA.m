function st = prepareICA(obj, opts)
%prepareICA  The ICA model of the recording, fitted once and kept, and the components' choice settled.
%   ST = ds.prepareICA() readies the ICA denoising for the reads when
%   ArtifactConfig.ICA.Enabled is on, and returns its state; ST is [] while
%   it is off. readChunkUV and readWindowUV take the projection it gives
%   (applyICA) out of the recording as stored, before the local and the
%   common reference, so every streaming consumer - artifact detection,
%   the noise levels of the fill, the sorting .bin, spike detection and
%   the app's views - reads the denoised signal. The streaming entry points
%   (toBin, artifactIntervals, analyzeArtifacts, noiseLevels, detectSpikes)
%   call it before any chunk is read, so a process-pool worker gets the
%   state with the dataset (ICAState) and never fits it again.
%
%   The model (icaFit) is fitted on the channels every step keeps: all but
%   ExcludeChannels and the bad channels in force (excludedChannels; the
%   bad channels are settled first, prepareBadChannels). The others pass
%   through every read unchanged. The fit sample: segments of
%   ICA.FitSegmentSec seconds spread evenly over the recording, enough of
%   them for max(ICA.FitSamples, 30 x channels^2) rows (the whole
%   recording, but a last part shorter than a segment, when it is
%   shorter), each read as stored (the reader's readWindowUV) with
%   padding on both sides for the zero-phase high-pass at
%   ICA.FitHighpassHz (filterContinuous; the padding is where the filter's
%   memory of an edge has fallen to 1e-6) and trimmed back to the segment.
%   The rows inside the manual artifact periods (ManualArtifacts) are left
%   out of the fit (icaFit's Exclude) and used for its artifactRatio
%   measure. The sample must fit in memory: on Windows, its rows x
%   channels in double, with icaFit's working copies, are compared with
%   80% of the largest array MATLAB can make, and a sample that does not
%   fit is an error (EphysDataset:prepareICA:Memory) that names
%   ICA.FitSamples; it is never fitted on fewer rows than asked.
%
%   The state is kept in ds.ICAState and saved as
%   <outputFolder>/<Name>_ica.mat (variable icaState), reused while its
%   fingerprint matches: the reader, the recording files (names, modified
%   times), the sample count, rate and channel count, the channels fitted,
%   and ICA.Method, NumComponents, FitHighpassHz, FitSegmentSec and
%   FitSamples. Not the manual periods, Selection, LineHz or the Suggest_*
%   rules: changing those keeps the model (the measures icaSuggest reads
%   were taken at the LineHz of the fit). ST.key names the model: a model
%   fitted again from the same fingerprint has the same key (icaFit is
%   deterministic), any other another.
%
%   The choice (ICARemove, ICARemoveSource, ICAModelKey) is settled on
%   every call, held state or not:
%     - a choice made on another model (ICAModelKey not "" and not ST.key)
%       is voided: ICARemove none, ICARemoveSource "", with the warning
%       EphysDataset:prepareICA:ChoiceVoided (components are numbered per
%       fit and do not carry from one model to another);
%     - ICAModelKey becomes ST.key;
%     - components set by hand without a source (a script setting
%       ICARemove) are marked "manual";
%     - with ICA.Selection "auto" and ICARemoveSource "", icaSuggest
%       chooses them (its rules from the Suggest_* options), marked
%       "suggested".
%   The manifest is written when the choice was voided or suggested, as
%   prepareReference does for ReferenceExclude. With Selection "manual" a
%   dataset whose components were never chosen reads as without ICA
%   (applyICA removes nothing) and a run stops on it (icaProblems).
%
%   Options
%     Refresh       false (default); true fits the model again
%     Cache         true (default): read and write <Name>_ica.mat
%     ProgressFcn   ProgressFcn(done, total, message) before each segment
%                   of the fit sample and before the fit; it may throw to
%                   abort
%     Model         a model to use in place of a fit ([] default): a
%                   struct with icaFit's fields, at least U [nComp x nGood]
%                   and A [nGood x nComp] for the channels the fit would
%                   take (a model fitted elsewhere, or a test's). It is
%                   kept and cached as a fit is, under a key of its own.
%
%   ST fields: icaFit's model (schema, method, options, Fs, nSamples,
%   nChannels, nComponents, rank, mean, U, A, converged, iterations,
%   measures, channelShare) plus key, fingerprint, inputs (the fingerprint
%   without the files' times, which a held state is compared with),
%   channels (the recording channels fitted, U's columns), fit (segments,
%   segmentSamples, samplesWanted, starts: each segment's first sample,
%   0-based, excludedIntervals: the manual periods left out, highpassHz),
%   seconds and created.
%
%   Needs a reader with random access (supportsRandomAccess) to fit
%   (EphysDataset:prepareICA:NoRandomAccess), the Signal Processing
%   Toolbox (BUTTER, FILTFILT) and what icaFit needs for ICA.Method.
%
%   See also icaFit, icaSuggest, icaProjection, EphysDataset.applyICA,
%   EphysDataset.icaProblems, EphysDataset.icaRecord, EphysDataset.prepareWCAR.

arguments
    obj (1,1) EphysDataset
    opts.Refresh (1,1) logical = false
    opts.Cache (1,1) logical = true
    opts.ProgressFcn = []
    opts.Model = []
end

st = [];
acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
c = acfg.ICA;
if ~c.Enabled
    return
end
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

% The state at hand (every read asks): its channels were settled before it
% was fitted, so they are not settled again.
if ~opts.Refresh && ~given
    held = icaStateAtHand(obj, c, false);
    if ~isempty(held)
        st = settleChoice(obj, held, c);
        return
    end
end
obj.prepareBadChannels();   % the channels fitted leave out the bad channels in force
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
    [~, ~, fp, key] = icaFingerprint(obj, c, givenTag(model));
    fit = struct('segments', 0, 'segmentSamples', NaN, 'samplesWanted', NaN, 'starts', zeros(1, 0), ...
        'excludedIntervals', zeros(0, 2), 'highpassHz', NaN);
    fprintf('ICA of %s: a model given over %d channel(s), %d component(s).\n', obj.Name, nGood, size(model.U, 1));
else
    if ~obj.supportsRandomAccess()
        error('EphysDataset:prepareICA:NoRandomAccess', ...
            ['The ICA model of %s cannot be fitted: its reader cannot read a window of the recording, ' ...
             'which the fit sample (segments spread over the recording) needs. Turn ICA off for it.'], obj.Name);
    end
    [~, ~, fp, key] = icaFingerprint(obj, c, "fit");

    % The segments: FitSegmentSec each, enough for the rows wanted, spread
    % evenly; the whole recording (cut into segments) when it is shorter.
    want = max(c.FitSamples, 30 * nGood^2);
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
    checkFitMemory(obj, nRows, nGood, c, want);
    pad = highpassPad(c.FitHighpassHz, Fs, 1e-6);
    total = nSeg + 1;
    fprintf(['ICA of %s: fitting (%s) on %d channel(s), %d segment(s) of %.4g s (%d rows), ' ...
        'high-pass %.4g Hz.\n'], obj.Name, c.Method, nGood, nSeg, segLen / Fs, nRows, c.FitHighpassHz);

    % The fit sample, as stored (no ICA, no reference), high-passed.
    manualRows = EphysDataset.artifactSamples(obj.ManualArtifacts, Fs, N);   % [first last], 1-based
    X = zeros(nRows, nGood);
    exclude = false(nRows, 1);
    for i = 1:nSeg
        report(i - 1, total, sprintf('ICA: fit sample, segment %d/%d', i, nSeg));
        a = starts(i);
        r0 = max(0, a - pad);
        r1 = min(N, a + segLen + pad);
        R = obj.Reader.readWindowUV(r0, r1 - r0);
        if size(R, 1) ~= r1 - r0 || size(R, 2) ~= nCh
            error('EphysDataset:prepareICA:ShortRead', ...
                '%s returned %d x %d for rows %d-%d (expected %d x %d).', obj.Name, ...
                size(R, 1), size(R, 2), r0 + 1, r1, r1 - r0, nCh);
        end
        R = double(R(:, ch));
        if c.FitHighpassHz > 0
            R = obj.filterContinuous(R, Type="highpass", Cutoff=c.FitHighpassHz, Fs=Fs);
        end
        rows = (i - 1) * segLen + (1:segLen);
        X(rows, :) = R(a - r0 + (1:segLen), :);
        for k = 1:size(manualRows, 1)   % the manual periods inside this segment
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
            ['ICA of %s: %d of the %d rows of the fit sample are outside the manual artifact periods, ' ...
             'fewer than twice the %d channel(s).'], obj.Name, nnz(~exclude), nRows, nGood);
    end
    fit = struct('segments', nSeg, 'segmentSamples', segLen, 'samplesWanted', want, 'starts', starts, ...
        'excludedIntervals', periodsIn(obj.ManualArtifacts, starts, segLen, Fs), 'highpassHz', c.FitHighpassHz);
    report(nSeg, total, sprintf('ICA: fitting (%s)', c.Method));
    model = icaFit(X, Fs=Fs, Method=c.Method, NumComponents=c.NumComponents, Exclude=exclude, ...
        SegmentSamples=segLen, LineHz=c.LineHz);
    X = []; %#ok<NASGU> frees the sample
end

st = model;
st.key = key;
st.fingerprint = fp;
st.inputs = inputs;
st.channels = ch;
st.fit = fit;
st.seconds = toc(t0);
st.created = string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
obj.ICAState = st;
fprintf('ICA of %s: %d component(s) over %d channel(s), in %.1f s (model %s).\n', obj.Name, ...
    size(st.U, 1), nGood, st.seconds, key);
if opts.Cache
    icaState = st; %#ok<NASGU> saved by name
    try
        outDir = fileparts(cacheFile);
        if ~isfolder(outDir); mkdir(outDir); end
        save(cacheFile, 'icaState');
    catch ME
        warning('EphysDataset:prepareICA:Cache', ...
            'Could not save the ICA model of %s: %s', obj.Name, ME.message);
    end
end
st = settleChoice(obj, st, c);

    function report(done, total, msg)
        if ~isempty(opts.ProgressFcn)
            opts.ProgressFcn(done, total, string(msg));
        end
    end
end


function st = settleChoice(obj, st, c)
%settleChoice  The components' choice made valid for the model ST (see the help).
changed = false;
chosen = ~isempty(obj.ICARemove) || obj.ICARemoveSource ~= "";
if obj.ICAModelKey ~= "" && obj.ICAModelKey ~= st.key && chosen
    warning('EphysDataset:prepareICA:ChoiceVoided', ...
        ['The ICA components of %s (%s, %s) were chosen on model %s, but its model is now %s ' ...
         '(fitted again: other settings, channels or recording). Components are numbered per model, ' ...
         'so the choice is voided; choose them again.'], obj.Name, ...
        EphysDataset.formatChannelList(obj.ICARemove), obj.ICARemoveSource, obj.ICAModelKey, st.key);
    obj.ICARemove = double.empty(1, 0);
    obj.ICARemoveSource = "";
    changed = true;
end
if obj.ICAModelKey ~= st.key
    obj.ICAModelKey = st.key;
end
if ~isempty(obj.ICARemove) && obj.ICARemoveSource == ""
    obj.ICARemoveSource = "manual";   % set by hand (a script) without saying where it came from
end
if c.Selection == "auto" && obj.ICARemoveSource == ""
    rules = struct('Breadth', c.Suggest_Breadth, 'CarCorr', c.Suggest_CarCorr, ...
        'LineRatio', c.Suggest_LineRatio, 'Kurtosis', c.Suggest_Kurtosis, ...
        'ArtifactRatio', c.Suggest_ArtifactRatio);
    [remove, why] = icaSuggest(st, rules);
    remove = reshape(double(remove), 1, []);
    obj.ICARemove = remove;
    obj.ICARemoveSource = "suggested";
    if isempty(remove)
        fprintf('ICA of %s: no component suggested (Selection "auto").\n', obj.Name);
    else
        fprintf('ICA of %s: component(s) %s suggested (%s).\n', obj.Name, ...
            EphysDataset.formatChannelList(remove), strjoin(string(why), "; "));
    end
    changed = true;
end
if changed
    obj.writeManifest();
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
model.U = U;
model.A = A;
if ~isfield(model, 'method'); model.method = "given"; end
if ~isfield(model, 'nComponents'); model.nComponents = size(U, 1); end
if ~isfield(model, 'nChannels'); model.nChannels = nGood; end
if ~isfield(model, 'options'); model.options = struct('Method', c.Method); end
end


function tag = givenTag(model)
%givenTag  The text a given model's key is made with: its size and sums,
%   so two different models given for one recording have two keys.
U = model.U;
A = model.A;
w = @(M) sum((1:numel(M)).' .* M(:));
tag = "given " + string(jsonencode(struct('U', size(U), 'A', size(A), ...
    'sums', [sum(U(:)), sum(U(:).^2), w(U), sum(A(:)), sum(A(:).^2), w(A)])));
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


function checkFitMemory(obj, nRows, nGood, c, want)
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
    obj.Name, nRows, nGood, gb(need), gb(limit), c.FitSamples, 30 * nGood^2, want);
end
