function [Y, ev, info] = deriveSignals(obj, opts)
%deriveSignals  Read the recording and derive LFP, MUA and/or spike-band signals.
%   [Y, EVENTS, INFO] = ds.deriveSignals(Name=Value) reads the whole recording
%   through EphysDataset.readData -- so every supported layout works
%   (traditional *.rhd, one-file-per-signal, one-file-per-channel) -- then
%   derives the requested continuous signals and the digital-input events.
%   The dataset's common reference (ArtifactConfig.Reference: CAR / CMR over
%   referenceChannels, referenceTrace) is subtracted, once, from the signals
%   referenceSignals names (MUA and SPIKE by default; the LFP is taken as
%   recorded), as the .bin and spike detection take it, and the artifact
%   periods (artifactIntervals) are erased after it, so every signal derives
%   from the cleaned recording. While ArtifactConfig.LocalReference is on,
%   those signals take the local reference first (applyLocalReference:
%   each group's reference channel, as recorded, from its channels), and
%   the common reference is taken over the locally referenced channels;
%   it is on alone when Reference is "none". With ArtifactConfig.Reference "wcar" (or
%   referenceMethod "weighted", whatever ArtifactConfig.Reference says)
%   those signals take the adaptive weighted CAR (weightedCAR, Khorasani
%   et al. 2019) instead, run once over the whole recording in memory.
%   While ArtifactConfig.ICA is on and the dataset removes components
%   (ICARemove), the signals icaSignals names (all three by default) take
%   the ICA projection first, on the recording as stored: the removed
%   components' share is subtracted from every channel the model was
%   fitted on (prepareICA, icaProjection), and the local and the common
%   reference of those signals are taken over the cleaned channels.
%   This is the implementation behind INTAN2MATLAB, which is a thin wrapper
%   around it: option names, processing and outputs are the same.
%
%   Outputs
%   -------
%   Y       struct with fields LFP, MUA, SPIKE (nSamples x nChan single) and
%           AUX. Only the fields requested in dataTypeOut are filled; the
%           others are single([]). Row k of a signal is at t = (k-1)/Fs, Fs
%           being INFO.<type>.Fs.
%       Y.LFP   amplifier data resampled to LFP_Fs, then (only if requested)
%               zero-phase Butterworth band-limiting LFP_bpLoHi and notch
%               filters LFP_NotchHz, designed and applied at LFP_Fs. With the
%               defaults no filter beyond RESAMPLE's anti-aliasing is applied.
%       Y.MUA   zero-phase 4th-order Butterworth bandpass MUA_bpLoHi,
%               rectified (ABS), integrated by a zero-phase 4th-order
%               Butterworth low-pass at MUA_IntegrationHz (both designed and
%               applied at the original rate), then resampled to MUA_Fs
%               (Lakatos et al. 2005, J Neurophysiol 94:1904: 300-5000 Hz,
%               rectified, "integrated down to 1 kHz (sampled at 2 kHz)").
%       Y.SPIKE optionally resampled to SPIKE_Fs (Inf = original rate), then a
%               zero-phase 4th-order Butterworth bandpass SPIKE_bpLoHi
%               designed at SPIKE_Fs.
%       Every filter runs in double precision, a block of channels at a
%       time: the MUA and SPIKE bandpasses through
%       EphysDataset.filterContinuous (FILTFILT), the LFP filters as
%       second-order sections with FILTFILT. The results are stored as
%       single.
%       Y.AUX   the auxiliary inputs (the headstage accelerometer, 3 per Intan
%               headstage) unprocessed, [nSamples x nAux] single VOLTS at their
%               own rate (info.AUX.Fs). Not affected by keepAmpChannels,
%               badChannels or channelRemap. When the recording has no aux
%               inputs Y.AUX stays empty, info.AUX is absent and a
%               EphysDataset:deriveSignals:NoAux warning is issued.
%   EVENTS  struct, one field per digital input line (named by labelField
%           and lineNames, see EphysDataset.relabelEvents), each [k x 2]
%           [t_on t_off] in seconds on the original amplifier time base.
%   INFO    struct: recordingFolder, filenames, recordingFormat, labels
%           (amplifier labels from labelField, in the column order of Y), origFs,
%           invertedLines (the lines whose events are low runs), badChannels
%           (the interpolation, see below), LFP/MUA/SPIKE sub-structs (Fs,
%           nSamples, reference: the reference subtracted from that
%           signal, "none" | "car" | "cmr" | "wcar", or with the local
%           reference first "local" (alone) or "local+car" / "local+cmr" /
%           "local+wcar"; LFP also bpLoHi, NotchHz,
%           NotchBW and a text description of the filter applied; MUA also
%           IntegrationHz and bpLoHi) for the requested types, AUX (Fs, nSamples, labels,
%           units) when present, and importOptions (the options used, with
%           LFP_Fs / MUA_Fs / SPIKE_Fs the rates produced, SPIKE_Fs = origFs
%           when Inf, badChannels the columns actually interpolated, and
%           labelField / lineNames / invertedLines as resolved).
%           INFO.badChannels: columns (the interpolated columns, before
%           channelRemap), channels (their recording channels), method per
%           column ("geometry" | "columns") and weights [nKept x nBad] (each
%           geometry column's weights over the kept columns, summing to 1;
%           zero for a "columns" fill).
%           INFO.reference: the common reference: mode ("none" | "car" |
%           "cmr" | "wcar"), channels (the recording channels it was taken
%           over, referenceChannels) and signals (the derived signals it was
%           subtracted from). mode is "none", with no channels or signals,
%           when it was subtracted from none of them. With "wcar" it also
%           holds wcar: weightedCAR's INFO (the parameters, alpha and V per
%           sample, the weights per column) with Q the value used and QAuto
%           true when it was worked out (wcarOptions.Q NaN). With ICA, wcar
%           is the run over the ICA-cleaned channels when a signal takes
%           both; when other signals take the weighted CAR without ICA as
%           well, their run (over the recording as stored) is wcarNoICA.
%           While the local
%           reference was subtracted (ArtifactConfig.LocalReference), it also
%           holds local: the LocalReferenceMap (reference, channels per
%           group), and mode is the common reference that followed it.
%           INFO.artifacts: the artifactIntervals option, what was erased
%           before any signal was derived: intervals ([k x 2] [tStart tEnd)
%           seconds on the recording's continuous clock, merged; zeros(0,2)
%           for none), fill ("line") and nSamples (recording samples
%           replaced). They hold for every signal and rate: row r of a
%           signal at Fs lies at (r-1)/Fs (EphysDataset.intervalRows).
%           INFO.lineNoise: Enabled (the lineNoise option) and, when on,
%           removeLineNoise's settings as run (LineHz, Harmonics, WindowSec,
%           MaxDeviationHz, Tracking, Gate, MinSNR) with the median
%           frequency and SNR it found.
%           INFO.ica (only when a signal took the ICA projection; absent
%           otherwise, so the files of a run without it are as they were):
%           EphysDataset.icaRecord (method, key, remove, source, channels,
%           UR and AR, which rebuild the projection: a fitted channel's
%           cleaned value is x - (x(channels) * UR') * AR(row, :)', options,
%           varianceRemoved) plus signals, the signals that took it. Then
%           INFO.<type>.ica (true | false) says, per amplifier signal,
%           whether it did.
%
%   Options
%   -------
%     dataTypeOut        string array  "LFP"   any of "LFP", "MUA", "SPIKE",
%                        "AUX"
%     keepAmpChannels    integer vector []     1-based amplifier channels to
%                        read, in this order, before all processing
%     channelRemap       integer vector []     final column order (1-based into
%                        the kept channels), applied after processing;
%                        INFO.labels is reordered to match
%     badChannels        integer vector or negative scalar []  COLUMNS of the
%                        kept data (after keepAmpChannels, before
%                        channelRemap: column c is recording channel
%                        keepAmpChannels(c)) replaced in every signal by
%                        interpolation from the probe geometry
%                        (channelLayout of probeFile, else of the dataset's
%                        ProbeFile): the inverse-distance
%                        weighted mean of the 4 nearest good sites on the same
%                        shank (and any as near as the 4th). Without a probe
%                        layout, and for a channel off the probe or with no
%                        good site on its shank, a
%                        EphysDataset:deriveSignals:BadChannelGeometry warning
%                        is issued and the channel is interpolated across the
%                        neighboring columns instead, FILLMISSING(...,
%                        'makima',2). A negative scalar flags channels whose
%                        LFP rms is a robust z (|rms - median| / (1.4826 *
%                        MAD) across the channels) above abs(value), computed
%                        on the LFP after any LFP filtering; requires "LFP".
%                        The channels flagged (or listed) are left out of
%                        the common reference and of the donors of every
%                        other bad channel's interpolation; so are the
%                        dataset's excludedChannels that the columns keep.
%                        With a reference the automatic detection runs
%                        first, on the LFP as recorded (before ICA and the
%                        reference, with the artifact periods erased), so
%                        the reference is taken without them; without one,
%                        on the LFP as derived (after ICA when the LFP
%                        takes it).
%     LFP_Fs             Hz  1000
%     LFP_bpLoHi         [low high] Hz  [0 Inf]  LFP band limits. low = 0 means
%                        no high-pass, high = Inf means no low-pass, so [0 Inf]
%                        (default) applies no filter, [1 Inf] is a high-pass,
%                        [0 300] a low-pass and [1 300] a bandpass. The filter
%                        is BUTTER(4, ...) ('high' | 'low' | 'bandpass'),
%                        applied with FILTFILT (zero phase) at LFP_Fs after
%                        resampling, so every finite edge must be < LFP_Fs/2.
%                        As with any FILTFILT IIR filter, the start and end
%                        of the recording carry edge transients: for a 1 Hz
%                        high-pass, up to ~2 s at each end, longer for lower
%                        cut-offs. The interior is unaffected.
%     LFP_NotchHz        Hz vector  []  notch (band-stop) center frequencies,
%                        e.g. 60 or [60 120 180]; [] = no notch. Each notch is
%                        BUTTER(2, [f-BW/2 f+BW/2], 'stop') applied with
%                        FILTFILT at LFP_Fs; needs f-BW/2 > 0 and
%                        f+BW/2 < LFP_Fs/2.
%     LFP_NotchBW        Hz  2  width of each notch: its edges f +/- BW/2 are
%                        the -3 dB points of the designed filter (FILTFILT
%                        applies it twice, so they are -6 dB in the output).
%     MUA_Fs             Hz  2000
%     MUA_IntegrationHz  Hz  1000  cutoff of the low-pass that integrates the
%                        rectified MUA (<= MUA_Fs/2, < original rate/2)
%     MUA_bpLoHi         [low high] Hz  [300 5000]  (high < original rate/2)
%     SPIKE_Fs           Hz  Inf (= original rate)
%     SPIKE_bpLoHi       [low high] Hz  [300 5000]  (high < SPIKE_Fs/2)
%     labelField         "custom" | "native": channel, aux and digital-line
%                        names (default "": TrialConfig.LabelField)
%     lineNames          string list  "native=name" digital-line names
%                        (e.g. "TTL4=InTrial"), overriding labelField
%                        (default []: TrialConfig.LineNames)
%     invertedLines      string list  digital lines with inverted TTL
%                        polarity (on while low): their EVENTS rows are the
%                        low runs, onset = falling edge, offset = last low
%                        sample (digitalLinePolarity); INFO.invertedLines
%                        lists the lines actually inverted (default []:
%                        TrialConfig.InvertedLines)
%     probeFile          probe .json whose geometry places the bad channels
%                        (default "": the dataset's ProbeFile); EphysPipeline
%                        passes the probe it sorts with (probeFor), the config's
%                        default for a dataset without a probe of its own
%     referenceSignals   string array  ["MUA" "SPIKE"]  the signals the
%                        dataset's reference (the local reference while
%                        ArtifactConfig.LocalReference is on, then
%                        ArtifactConfig.Reference; nothing for neither) is subtracted from, sample by
%                        sample: any of "LFP", "MUA", "SPIKE" ([] = none, the
%                        recording as stored, readChunkUV's Reference=false).
%                        The reference is taken over every channel of the
%                        recording, so with one all channels are read and
%                        keepAmpChannels picks from them. Reported in
%                        INFO.reference and INFO.<type>.reference
%     referenceMethod    "common" | "weighted"  "common"  what the
%                        referenceSignals take. "common": the dataset's
%                        ArtifactConfig.Reference, as above (for "wcar" the
%                        weighted CAR). "weighted": the adaptive weighted
%                        CAR (weightedCAR), each kept column minus its own
%                        Kalman-tracked share of the plain CAR over
%                        referenceChannels, even when ArtifactConfig.Reference
%                        is "none" (the ReferenceExclude suggestion then
%                        runs as for "car") or "car" / "cmr", which the
%                        sorting .bin, spike detection and the viewer then
%                        keep.
%     wcarOptions        struct  struct()  weightedCAR's options for the
%                        weighted CAR: any of Order, Alpha1k, DriftPerSec, Q,
%                        HighpassHz, Estimate, W0, P0, over the dataset's
%                        ArtifactConfig.ReferenceWCAR (missing ones take
%                        those, then weightedCAR's defaults). Q NaN =
%                        automatic: the median over the reference channels
%                        of (1.4826 * MAD(z_i - CAR))^2, the residual
%                        high-passed at HighpassHz (MAD over at most 2^22
%                        evenly spaced samples), the paper's q = E[s_i^2]
%                        for the plain-CAR residual (over the ICA-cleaned
%                        channels for signals that take ICA)
%     icaSignals         string array  ["LFP" "MUA" "SPIKE"]  the signals
%                        that take the ICA projection (ArtifactConfig.ICA,
%                        the components ICARemove names; prepareICA fits
%                        the model once and keeps it), before the local
%                        and the common reference: any of "LFP", "MUA",
%                        "SPIKE" ([] = none). Nothing is done, and nothing
%                        recorded, while ICA is off, ICARemove is empty or
%                        no signal derived is listed; a dataset ICA cannot
%                        be applied to (icaProblems: components not
%                        reviewed, a model they were not chosen on, a
%                        choice made by hand that a refit voided) is an
%                        error (EphysDataset:ICA:Problems), before the
%                        read and before any fit. The projection
%                        spans every fitted channel, so with it all
%                        channels are read and keepAmpChannels picks
%                        from them; a channel the
%                        model was not fitted on passes through unchanged.
%                        A signal that takes the reference but not ICA,
%                        next to one that takes ICA, costs a second read
%                        of the recording (see Order). Reported in
%                        INFO.ica and INFO.<type>.ica
%     artifactIntervals  [k x 2] seconds  zeros(0,2)  artifact periods
%                        (EphysDataset.artifactIntervals: recording-relative,
%                        half-open) erased in the amplifier data before any
%                        signal is derived, so no filter or resampler spreads
%                        an artifact past its period: the samples
%                        EphysDataset.artifactSamples names (those the .bin
%                        and spike rejection take) become, per channel, a
%                        straight line from the mean of the 1 ms before the
%                        period to the mean of the 1 ms after it. LFP, MUA
%                        and SPIKE all derive from the filled data; AUX is
%                        not touched. Reported in INFO.artifacts. The levels
%                        at the two ends are the 1 ms means beyond a guard
%                        that keeps them off the artifact's skirt: 1 ms
%                        less the padding the detection added
%                        (ArtifactConfig.PadMs), none when that is 1 ms or
%                        more. The weighted CAR tracks its weights through
%                        the recording as recorded, the periods included,
%                        and the periods are erased after it.
%     lineNoise          struct  struct()  mains interference removed, before
%                        ICA and the reference and so from every signal and
%                        from the reference itself: removeLineNoise on the
%                        amplifier data as read (on both reads when the
%                        recording is read twice), the artifact periods
%                        left out of its fits. The ICA model was fitted on
%                        the recording with its line noise.
%                        Fields (all optional): Enabled (false by default),
%                        Hz (the nominal line frequency, 60), Harmonics
%                        (1:3), and removeLineNoise's WindowSec,
%                        MaxDeviationHz, Tracking, SmoothWindows, PerChannel,
%                        Gate, MinSNR. Reported in INFO.lineNoise.
%     memoryLimit        bytes  NaN  the memory the read may need. The need is
%                        estimated before the recording is read (samples x
%                        channels x 4 bytes, times the copies the code
%                        holds at its peak) and EphysDataset:deriveSignals:
%                        Memory is raised when it exceeds this. NaN = 80% of
%                        MATLAB's largest possible array (the MEMORY
%                        function, Windows only; no check elsewhere).
%     ProgressFcn        function handle, called as ProgressFcn(nDone, nTotal,
%                        message) before each step (one per file read, then one
%                        per processing stage) and once more as
%                        ProgressFcn(nTotal, nTotal, "Done"). It may throw to
%                        abort. Not stored in INFO.importOptions.
%
%   Resampling: RESAMPLE needs an integer ratio P/Q. It is taken from RAT,
%   exact for any rate with a short decimal expansion (24414.0625 Hz to
%   1000 Hz is 128/3125), with P and Q up to 2^18; a ratio that needs larger
%   factors is approximated (at worst 1e-4 relative), and the rate actually
%   produced, origFs*P/Q, is the one reported in INFO.<type>.Fs and
%   INFO.importOptions.
%
%   Memory: the amplifier data are read as single (see readData Precision)
%   and each signal is derived one channel at a time (8 at a time from 16
%   channels up, where FILTER runs on several threads and the working
%   copies stay within about the size of the recording) into a preallocated
%   single matrix; the spike band at the original rate overwrites the
%   amplifier data in place. Peak memory is about the single-precision
%   recording plus the derived signals plus the double-precision working
%   copies of one block of channels (at most about the recording again).
%   The whole recording is held, so a long one can exceed memory (64
%   channels at 30 kHz for an hour is 28 GB as single): the need is
%   estimated before the read and EphysDataset:deriveSignals:Memory says
%   what it is, with the remedy, instead of failing after the read (see
%   memoryLimit). The streamed steps (the sorting .bin, spike detection)
%   read a recording in chunks and have no such limit.
%   The common reference is computed once, a block of rows at a time, as one
%   [nSamples x 1] trace, and subtracted in place from the kept columns once
%   the signals taken as recorded are derived; with a reference and
%   keepAmpChannels every channel is read, so the kept columns are copied
%   out of the whole recording once. A SPIKE band taken as recorded next to
%   a referenced signal cannot overwrite the amplifier data, so it costs one
%   more copy of the recording. The weighted CAR works in place too, one
%   column at a time; its gains ([Order x nSamples] double) are held whole.
%   ICA adds the removed components' time courses ([nSamples x r] double,
%   r components) from the read until the kept columns are cleaned, in
%   place; a second read (see Order) holds the signals derived from the
%   first while it reads.
%
%   Weighted CAR and artifact periods: the weights are tracked through the
%   recording before the periods are erased, so a large artifact can leave
%   a weight transient that outlasts its erased period by the adaptation
%   time (longer for smaller DriftPerSec). When the signals taken as recorded
%   (or with ICA alone) are derived first and the periods erased in them,
%   the samples of the periods are kept (they are small; ICA-cleaned when
%   the weighted CAR is taken over the cleaned channels) and put back
%   before the weighted CAR, so the weights see the recording whole, as
%   when every signal takes the reference.
%
%   Order: for each signal, the read (as stored) -> line-noise removal
%   (lineNoise) -> ICA (icaSignals) -> the local reference -> the common
%   reference (referenceSignals) -> the artifact periods erased -> the
%   signal's own filters and resampling. A signal is so in one of four
%   states: as recorded, ICA only, ICA and the reference, or the reference
%   only. The first three are reached in place on one read, in that order.
%   The fourth cannot follow ICA in place (adding the removed share back
%   would not be exact in single precision), so next to a signal that
%   takes ICA the recording is read a second time for it (the same read,
%   the line noise removed again) and it is derived from that read as
%   without ICA; the progress names that read. Without such a pair the
%   recording is read once, as without ICA.
%
%   Requires the Signal Processing Toolbox (BUTTER, FILTFILT, RESAMPLE);
%   automatic bad-channel detection also needs MAD, and the weighted CAR
%   MAD and PRCTILE (Statistics and Machine Learning Toolbox); the weighted
%   CAR runs its columns on a thread pool when the Parallel Computing
%   Toolbox is there.
%
%   See also INTAN2MATLAB, EphysDataset.toMat, EphysDataset.readData,
%   EphysDataset.channelLayout, EphysDataset.filterContinuous, weightedCAR,
%   EphysDataset.prepareICA, icaProjection.

arguments
    obj (1,1) EphysDataset
    opts.channelRemap (1,:) double {mustBeInteger, mustBePositive} = []
    opts.badChannels double = []
    opts.keepAmpChannels double {mustBeInteger, mustBePositive} = []
    opts.dataTypeOut (1,:) string = "LFP"
    opts.LFP_Fs (1,1) double {mustBePositive, mustBeFinite} = 1000
    opts.LFP_bpLoHi (1,2) double {mustBeNonnegative} = [0 Inf]
    opts.LFP_NotchHz (1,:) double {mustBePositive, mustBeFinite} = []
    opts.LFP_NotchBW (1,1) double {mustBePositive, mustBeFinite} = 2
    opts.MUA_Fs (1,1) double {mustBePositive, mustBeFinite} = 2000
    opts.SPIKE_Fs (1,1) double {mustBePositive} = inf
    opts.MUA_IntegrationHz (1,1) double {mustBePositive} = 1000
    opts.MUA_bpLoHi (1,2) double {mustBePositive} = [300 5000]
    opts.SPIKE_bpLoHi (1,2) double {mustBePositive} = [300 5000]
    opts.labelField (1,1) string {mustBeMember(opts.labelField, ["" "custom" "native"])} = ""
    opts.lineNames {mustBeNameList} = []
    opts.invertedLines {mustBeNameList} = []
    opts.probeFile (1,1) string = ""
    opts.referenceSignals (1,:) string = ["MUA" "SPIKE"]
    opts.referenceMethod (1,1) string {mustBeMember(opts.referenceMethod, ["common" "weighted"])} = "common"
    opts.wcarOptions (1,1) struct = struct()
    opts.icaSignals (1,:) string = ["LFP" "MUA" "SPIKE"]
    opts.artifactIntervals (:,2) double {mustBeFinite} = zeros(0, 2)
    opts.lineNoise (1,1) struct = struct()
    opts.memoryLimit (1,1) double = NaN
    opts.ProgressFcn = []
end

if ~isempty(opts.ProgressFcn) && ~isa(opts.ProgressFcn, 'function_handle')
    error('EphysDataset:deriveSignals:ProgressFcn', ...
        'ProgressFcn must be a function handle or [].');
end
progressFcn = opts.ProgressFcn;
opts = rmfield(opts, 'ProgressFcn');   % never stored in info.importOptions
memoryLimit = opts.memoryLimit;
opts = rmfield(opts, 'memoryLimit');   % a machine's limit, not part of how the signals were made
if ~isnan(memoryLimit) && ~(memoryLimit > 0)
    error('EphysDataset:deriveSignals:memoryLimit', 'memoryLimit must be NaN or a positive number of bytes.');
end
[lineArgs, opts.lineNoise] = lineNoiseArguments(opts.lineNoise);

% --- validate options (before reading anything) ---
badType = setdiff(opts.dataTypeOut, ["LFP" "MUA" "SPIKE" "AUX"]);
if ~isempty(badType)
    error('EphysDataset:deriveSignals:dataTypeOut', ...
        'Unknown dataTypeOut value(s): %s. Use "LFP", "MUA", "SPIKE" and/or "AUX".', ...
        strjoin(badType, ', '));
end
badRef = setdiff(opts.referenceSignals, ["LFP" "MUA" "SPIKE"]);
if ~isempty(badRef)
    error('EphysDataset:deriveSignals:referenceSignals', ...
        'Unknown referenceSignals value(s): %s. Use "LFP", "MUA" and/or "SPIKE".', ...
        strjoin(badRef, ', '));
end
badIca = setdiff(opts.icaSignals, ["LFP" "MUA" "SPIKE"]);
if ~isempty(badIca)
    error('EphysDataset:deriveSignals:icaSignals', ...
        'Unknown icaSignals value(s): %s. Use "LFP", "MUA" and/or "SPIKE".', ...
        strjoin(badIca, ', '));
end
% The weighted CAR's options: the dataset's (ArtifactConfig.ReferenceWCAR,
% which the streamed reads take too), then those given.
wcarOpt = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ReferenceWCAR;
for f = string(fieldnames(opts.wcarOptions)).'
    wcarOpt.(f) = opts.wcarOptions.(f);
end
[wcarArgs, wcarQ] = wcarArguments(wcarOpt);
if opts.MUA_bpLoHi(1) >= opts.MUA_bpLoHi(2)
    error('EphysDataset:deriveSignals:MUA_bpLoHiOrder', ...
        'MUA_bpLoHi must be [low high] with low < high.');
end
if opts.SPIKE_bpLoHi(1) >= opts.SPIKE_bpLoHi(2)
    error('EphysDataset:deriveSignals:SPIKE_bpLoHiOrder', ...
        'SPIKE_bpLoHi must be [low high] with low < high.');
end
if ~isfinite(opts.LFP_bpLoHi(1)) || opts.LFP_bpLoHi(1) >= opts.LFP_bpLoHi(2)
    error('EphysDataset:deriveSignals:LFP_bpLoHiOrder', ...
        ['LFP_bpLoHi must be [low high] with a finite low < high ' ...
         '(low = 0: no high-pass, high = Inf: no low-pass).']);
end

has.LFP   = any(opts.dataTypeOut == "LFP");
has.MUA   = any(opts.dataTypeOut == "MUA");
has.SPIKE = any(opts.dataTypeOut == "SPIKE");
has.AUX   = any(opts.dataTypeOut == "AUX");

% LFP filters are designed at LFP_Fs, which is known before reading.
lfpFilter = has.LFP && (opts.LFP_bpLoHi(1) > 0 || isfinite(opts.LFP_bpLoHi(2)) ...
    || ~isempty(opts.LFP_NotchHz));
if has.LFP
    validateLFPFilter(opts, opts.LFP_Fs);
end

autoBad = isscalar(opts.badChannels) && opts.badChannels < 0;
if autoBad && ~has.LFP
    error('EphysDataset:deriveSignals:AutoBadChannelsNeedLFP', ...
        ['Automatic bad-channel detection (negative scalar badChannels) is ' ...
         'computed from the LFP; include "LFP" in dataTypeOut.']);
end
if ~autoBad && ~isempty(opts.badChannels)
    opts.badChannels = checkBadChannels(opts.badChannels, NaN);
end

% Digital-line naming and polarity: "" / [] take the dataset's TrialConfig
% (as readData and digitalEvents do); explicit values win.
[opts.labelField, opts.lineNames] = obj.lineNaming(opts.labelField, opts.lineNames);
if isnumeric(opts.invertedLines)
    opts.invertedLines = string.empty(1, 0);
    if isfield(obj.TrialConfig, 'InvertedLines')
        opts.invertedLines = obj.TrialConfig.InvertedLines;
    end
end
opts.invertedLines = reshape(string(opts.invertedLines), 1, []);

if obj.NumFiles == 0
    obj.discoverFiles();
end
if obj.NumFiles == 0
    error('EphysDataset:deriveSignals:NoFiles', 'No recording files in %s', obj.Folder);
end
if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
% Header metadata: fail fast, before the long read.
if isfinite(obj.Fs)
    signalRates(opts, has, obj.Fs);
    if opts.referenceMethod == "weighted" || obj.referenceMode() == "wcar"
        wcarDefaults(wcarArgs, wcarQ, obj.Fs);
    end
end
% The dataset's bad channels, settled whatever the reference (they are out of
% the reference and of every read's step), as prepareBadChannels says.
obj.prepareBadChannels();
nKept = numel(opts.keepAmpChannels);
if nKept == 0; nKept = obj.NumChannels; end
if ~autoBad && ~isempty(opts.badChannels) && isfinite(nKept)
    checkBadChannels(opts.badChannels, nKept);
end

artifacts = EphysDataset.mergeIntervals(opts.artifactIntervals);
opts = rmfield(opts, 'artifactIntervals');   % reported in info.artifacts, not importOptions

% The amplifier signals derived, and those the common reference is
% subtracted from (none when ArtifactConfig.Reference is "none", unless the
% weighted CAR is asked for). ArtifactConfig.Reference "wcar" is the
% weighted CAR itself. The reference is taken over every channel of
% the recording, so with one the whole recording is read and the kept
% channels are picked after it.
ampTypes = ["LFP" "MUA" "SPIKE"];
ampTypes = ampTypes([has.LFP has.MUA has.SPIKE]);
refMode = string(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).Reference);
if opts.referenceMethod == "weighted"
    refMode = "wcar";
end
refTypes = ampTypes(ismember(ampTypes, opts.referenceSignals));
localOn = obj.localReferenceOn() && ~isempty(refTypes);   % the local reference first (applyLocalReference)
if (refMode == "none" && ~localOn) || isempty(refTypes)
    refMode = "none";
    refTypes = strings(1, 0);
end
referenced = refMode ~= "none" || localOn;   % a pass takes a reference: every channel is read
traceMode = refMode;   % the trace taken over the reference channels
if refMode == "wcar"
    traceMode = "car";   % the weighted CAR weighs the plain CAR
end
if referenced
    checkKeepChannels(obj, opts.keepAmpChannels);
    obj.prepareReference(Mode=traceMode);   % "none" with the local reference alone: the bad channels and its checks
end

% The ICA projection (ArtifactConfig.ICA): the signals icaSignals names take
% it while ICA is on and the dataset removes components (ICARemove). The
% model is fitted once and kept (prepareICA, which with Selection "auto"
% also fills ICARemove); a dataset it cannot be applied to stops here
% (requireICA: icaProblems, e.g. components never reviewed). When no
% signal takes it, nothing below differs from a run without ICA: the same
% read, passes and INFO, and icaSignals is left out of info.importOptions
% (and so of the options' hash in the manifest).
icaTypes = strings(1, 0);
icaState = [];
if any(ismember(ampTypes, opts.icaSignals)) && obj.icaOn()
    requireICA(obj, "deriveSignals");   % what prepareICA cannot settle, before a fit (it fits nothing)
    icaState = obj.prepareICA();
    requireICA(obj, "deriveSignals");   % EphysDataset:ICA:Problems (icaProblems), after prepareICA settled what it can
    if ~isempty(obj.ICARemove)
        icaTypes = ampTypes(ismember(ampTypes, opts.icaSignals));
    end
end
icaActive = ~isempty(icaTypes);
if ~icaActive
    opts = rmfield(opts, 'icaSignals');
    icaState = [];
end
% The projection's unmixing rows span every fitted channel, so with ICA, as
% with a reference, the whole recording is read and the kept channels are
% picked after it.
readAll = referenced || icaActive;
readKeep = opts.keepAmpChannels(:).';
if readAll
    checkKeepChannels(obj, readKeep);
    readKeep = [];
end

% The passes over the amplifier data, one per state a signal can be in, in
% the order the states are reached in place: as recorded (A), ICA (B), ICA
% and the reference (C), then the reference without ICA (D). Invariants:
% - Each step from one pass to the next (ICA, the local reference, CAR /
%   CMR) is a transform of each sample (row) on its own, computed from
%   values taken from the read before anything was changed (S_R, the local
%   reference's columns, the trace R). So outside the artifact periods the
%   data always equal that transform of the read, whatever earlier passes
%   erased, and each pass's erase (a line between levels taken outside the
%   periods, bridgeRuns) is that state's own: what it would be alone.
% - The weighted CAR is not per sample (its weights run through time): the
%   rows of the periods are kept before the read's first pass erases them
%   (keptRuns, cleaned when the weighted CAR takes ICA) and put back just
%   before it, after the ICA step, so it sees its input whole.
% - ICA is applied to the kept columns once per read, at the first pass that
%   takes it; C follows B without applying it again. S_R is freed then.
% - D cannot follow B or C in place (the removed share cannot be added back
%   exactly in single precision): next to a signal that takes ICA it is read
%   again (read 2) and derived from that read exactly as without ICA.
% Without ICA, B and C are empty and D is read 1's second pass, as before.
isIca = ismember(ampTypes, icaTypes);
isRef = ismember(ampTypes, refTypes);
secondRead = icaActive && any(isRef & ~isIca);
passes = struct('types', {ampTypes(~isIca & ~isRef), ampTypes(isIca & ~isRef), ampTypes(isIca & isRef), ...
    ampTypes(~isIca & isRef)}, 'ica', {false, true, true, false}, 'referenced', {false, false, true, true}, ...
    'read', {1, 1, 1, 1 + secondRead});
passes = passes(arrayfun(@(p) ~isempty(p.types), passes));
if isempty(passes)
    passes = struct('types', strings(1, 0), 'ica', false, 'referenced', false, 'read', 1);   % AUX only: the periods are still erased
end
nReads = 1 + secondRead;
refReads = unique([passes([passes.referenced]).read]);   % the reads with a referenced pass (one each at most)
nLocal = 0;
if localOn; nLocal = numel(obj.LocalReferenceMap); end
nIca = 0;
if icaActive; nIca = numel(obj.ICARemove); end

% The memory the whole recording and the working copies need, before the
% long read rather than after it.
checkMemory(obj, opts, has, refMode, passes, readKeep, nKept, artifacts, memoryLimit, wcarOpt, nLocal, nIca);

% Progress steps: one per file read (per read), then one per processing stage.
nRead  = obj.NumFiles;
nProc  = numel(refReads) * ((refMode ~= "none") + localOn + (refMode == "wcar")) ...   % the references, per read that takes them
    + numel(passes) * ~isempty(artifacts) + has.LFP + lfpFilter + has.MUA + has.SPIKE + ~isempty(opts.badChannels) ...
    + ~isempty(opts.channelRemap) + 1 ...   % +1 = digital events
    + nReads * opts.lineNoise.Enabled + (autoBad && referenced) ...   % mains removal (each read); bad channels found before the reference
    + 2 * icaActive;   % ICA: the removed components' time courses, then the kept columns cleaned
nSteps = nReads * nRead + nProc;

readCb = [];
if ~isempty(progressFcn)
    readCb = @(i, n, name) progressFcn(i - 1, nSteps, ...
        sprintf('Reading file %d/%d: %s', i, n, name));
end

% --- read (any layout), single precision, lines named by labelField / lineNames ---
data = obj.readData(KeepChannels=readKeep, Precision="single", ...
    LabelField=opts.labelField, LineNames=opts.lineNames, IncludeAux=has.AUX, ProgressFcn=readCb);
nDone = nRead;

AMPSIG = data.amplifier;
data.amplifier = [];
if isempty(AMPSIG)
    error('EphysDataset:deriveSignals:NoData', 'No amplifier data read from %s', obj.Folder);
end
origFs = data.Fs;
nSamp = size(AMPSIG, 1);
checkFinite(obj, AMPSIG, data.channelNames);

% The samples the artifact periods cover, erased in each pass below.
art = struct('intervals', artifacts, 'fill', "line", 'nSamples', 0);
runs = zeros(0, 2);
if ~isempty(artifacts)
    runs = EphysDataset.artifactSamples(artifacts, origFs, nSamp);
    art.nSamples = sum(runs(:, 2) - runs(:, 1) + 1);
end
% The line fill's edge levels are the 1 ms means beyond a guard that keeps
% them off the artifact's skirt: 1 ms less the padding the detection added.
fillW = max(1, round(1e-3 * origFs));
fillSkip = max(0, fillW - round(1e-3 * origFs * EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).PadMs));
% The rates the signals are produced at (RESAMPLE's P/Q), checked against
% the rate actually read; the options report them from here on.
rates = signalRates(opts, has, origFs);
for s = string(fieldnames(rates)).'
    opts.(s + "_Fs") = rates.(s).Fs;
end
% Columns: with a reference or ICA every channel was read and the kept ones
% are picked after it; keep is the recording channel of each kept column.
nAll = size(AMPSIG, 2);
keep = opts.keepAmpChannels(:).';
if isempty(keep); keep = 1:nAll; end
nCol = numel(keep);
if ~autoBad && ~isempty(opts.badChannels)
    checkBadChannels(opts.badChannels, nCol);
end

% --- mains interference, before ICA, the reference and every signal ---
if opts.lineNoise.Enabled
    nDone = reportProgress(progressFcn, nDone, nSteps, ...
        sprintf('Removing %g Hz line noise (harmonics %s)', opts.lineNoise.Hz, mat2str(opts.lineNoise.Harmonics)));
    [AMPSIG, lnInfo] = removeLineNoise(AMPSIG, 'Fs', origFs, 'Exclude', runs, lineArgs{:});   % in place
    lineInfo = struct('Enabled', true, 'LineHz', lnInfo.LineHz, 'Harmonics', lnInfo.Harmonics, ...
        'WindowSec', lnInfo.WindowSec, 'MaxDeviationHz', lnInfo.MaxDeviationHz, 'Tracking', lnInfo.Tracking, ...
        'Gate', lnInfo.Gate, 'MinSNR', lnInfo.MinSNR, ...
        'medianFrequencyHz', median(lnInfo.frequency, 'all', 'omitnan'), ...
        'medianSNRdB', median(lnInfo.snr, 'all', 'omitnan'));
    clear lnInfo
else
    lineInfo = struct('Enabled', false);
end

k = blockColumns(nCol);

% --- the bad channels the Signals step lists are out of the reference ---
% Interpolated, so replaced in the output, they must not feed the reference
% either. The automatic detection is made on the LFP, so with a reference it
% runs first, on the LFP as recorded (the periods erased; before ICA too),
% before the reference is taken; the LFP is kept when it is a signal taken
% as recorded.
lfpDone = single([]);
badRequested = ~isempty(opts.badChannels);   % a list, or the threshold of the automatic detection
if autoBad && referenced
    nDone = reportProgress(progressFcn, nDone, nSteps, 'Detecting bad channels from the LFP, before the reference');
    lfpDone = lfpColumns(AMPSIG, keep, runs, fillW, fillSkip, rates.LFP, opts, lfpFilter, k);
    opts.badChannels = autoBadColumns(lfpDone, abs(opts.badChannels), nCol);
    autoBad = false;   % found
    if any(refTypes == "LFP") || any(icaTypes == "LFP"); lfpDone = single([]); end   % that LFP is not as recorded: derived below
end
sigBad = zeros(1, 0);   % recording channels of the columns listed bad
if ~isempty(opts.badChannels) && ~autoBad
    sigBad = keep(opts.badChannels);
end

% --- ICA, the local and the common reference, over every channel; then the kept channels ---
% What a later pass needs of the recording beyond its kept columns is taken
% here, before they are picked (referenceSetup): ICA's removed components'
% time courses over every fitted channel, S_R = X(:, channels) * UR'; the
% local reference's channels (one column per group), subtracted later from
% the signals that take it, before the common reference; the common
% reference, one [nSamples x 1] trace over the locally referenced channels,
% subtracted later from the signals that take it (the weighted CAR weighs
% it per column); the weighted CAR's automatic Q, over the reference
% channels. When the read's referenced pass takes ICA (C) the last three
% are taken over the ICA-cleaned channels.
ref = struct('mode', refMode, 'channels', zeros(1, 0), 'signals', refTypes);
M = [];
if localOn
    M = obj.LocalReferenceMap;
    badRef = intersect([M.reference], sigBad);
    if ~isempty(badRef)
        error('EphysDataset:deriveSignals:LocalReferenceBad', ...
            ['%s: local reference channel(s) %s are among the bad channels of the Signals step; a reference ' ...
             'carries its fault onto its whole group. Pick another reference (Artifacts tab, Local reference...).'], ...
            obj.Name, EphysDataset.formatChannelList(badRef));
    end
    ref.local = M;
end
if refMode ~= "none"
    ref.channels = obj.referenceChannels(Exclude=sigBad);
end
wcarAuto = isnan(wcarQ);   % the Q given (NaN: worked out for each read that takes the weighted CAR)
wcarQSource = "";
if wcarAuto; wcarQSource = ", automatic"; end
setup = struct('progressFcn', [], 'nSteps', nSteps, 'M', [], 'refMode', refMode, 'traceMode', traceMode, ...
    'sigBad', sigBad, 'refChannels', ref.channels, 'wcarQ', wcarQ, 'hpHz', 0, 'Fs', origFs, ...
    'keep', keep, 'keepSubset', readAll && ~isempty(opts.keepAmpChannels), 'refPass', [], 'ica', [], 'again', false);
setup.progressFcn = progressFcn;
setup.M = M;
if refMode == "wcar"
    wcarDef = wcarDefaults(wcarArgs, wcarQ, origFs);
    setup.hpHz = wcarDef.HighpassHz;
end
ica = [];
if icaActive
    ica = icaParts(icaState, obj.ICARemove, nAll, obj.Name);
    clear icaState
    nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
        'ICA: the time courses of %d removed component(s) over %d fitted channel(s), for %s', ...
        nIca, numel(ica.channels), strjoin(icaTypes, ", ")));
    ica.SR = icaSources(AMPSIG, ica.channels, ica.UR);
end
[AMPSIG, loc, R, wcarQUsed, nDone] = referenceSetup(obj, AMPSIG, setupFor(setup, passes, 1, ica), nDone);
if setup.keepSubset
    data.channelNames = data.channelNames(keep);
    data.nativeNames = data.nativeNames(keep);
end

if opts.labelField == "native"
    labels = cellstr(data.nativeNames);
else
    labels = cellstr(data.channelNames);
end
[ev, invertedApplied] = digitalLinePolarity(data.events, opts.invertedLines, nSamp, origFs);
filenames = cellstr(data.files);
AUXSIG = single([]);
if has.AUX
    [AUXSIG, auxFs, auxLabels] = auxInputs(data, opts.labelField);
    if isempty(AUXSIG)
        warning('EphysDataset:deriveSignals:NoAux', ...
            '%s has no auxiliary (accelerometer) inputs; AUX is not written.', obj.Name);
        has.AUX = false;
    end
end
clear data

LFP   = single([]);
MUA   = single([]);
SPIKE = single([]);

% --- per pass: ICA and the reference (the passes that take them, in place),
% erase the artifact periods, then filter / resample a block of channels at
% a time (blockColumns) into single outputs, filtering in double. AMPSIG is
% freed after its last use (the spike band at the original rate takes over
% its memory in a read's last pass) ---
% The erase is in place, run by run: a line across each period between the
% 1 ms levels on either side, so no signal carries an artifact or its filter
% ringing. A line depends only on the samples outside the periods, which an
% earlier pass's fill leaves as they were, so each pass's fill is its own
% (see the invariants above the passes). The weighted CAR is the exception:
% it tracks its weights through its input whole, the periods included (R is
% the common average of that input), so the samples an earlier pass of the
% read erases are kept and put back before it (keptRuns).
savedRuns = keptRuns(AMPSIG, runs, passes, 1, refMode, ica, keep);
hasC = any([passes.ica] & [passes.referenced]);   % a signal takes ICA and the reference
curRead = 1;
cleaned = false;   % ICA applied to AMPSIG (in this read)
for p = 1:numel(passes)
    types = passes(p).types;
    last = p == numel(passes) || passes(p + 1).read ~= passes(p).read;   % the read's last use of AMPSIG
    if passes(p).read ~= curRead
        % The second read (D next to a signal that takes ICA): the recording
        % as stored again, the line noise removed again, and the references
        % taken over it as without ICA.
        curRead = passes(p).read;
        AMPSIG = [];   % the first read's (the spike band may still hold it)
        nDone0 = nDone;
        readCb = [];
        if ~isempty(progressFcn)
            readCb = @(i, n, name) progressFcn(nDone0 + i - 1, nSteps, sprintf( ...
                'Reading file %d/%d again, for %s (the reference without ICA): %s', i, n, strjoin(types, ", "), name));
        end
        data = obj.readData(KeepChannels=[], Precision="single", ...
            LabelField=opts.labelField, LineNames=opts.lineNames, IncludeAux=false, ProgressFcn=readCb);
        nDone = nDone + nRead;
        AMPSIG = data.amplifier;
        checkFinite(obj, AMPSIG, data.channelNames);
        clear data
        if ~isequal(size(AMPSIG), [nSamp nAll])
            error('EphysDataset:deriveSignals:SecondRead', ...
                ['%s: the second read of the recording gave %d samples x %d channel(s), the first %d x %d; ' ...
                 'did the files change during the run?'], obj.Name, size(AMPSIG, 1), size(AMPSIG, 2), nSamp, nAll);
        end
        if opts.lineNoise.Enabled
            nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
                'Removing %g Hz line noise (harmonics %s) from the second read', ...
                opts.lineNoise.Hz, mat2str(opts.lineNoise.Harmonics)));
            AMPSIG = removeLineNoise(AMPSIG, 'Fs', origFs, 'Exclude', runs, lineArgs{:});   % in place
        end
        [AMPSIG, loc, R, wcarQUsed, nDone] = referenceSetup(obj, AMPSIG, setupFor(setup, passes, curRead, []), nDone);
        savedRuns = keptRuns(AMPSIG, runs, passes, curRead, refMode, [], keep);   % {}: its referenced pass is its first
        cleaned = false;
    end
    if passes(p).ica && ~cleaned
        % ICA in place: each kept column on a fitted channel minus the removed
        % components' share, x - S_R * AR(row, :)' (icaClean), the others as
        % they are. S_R is not needed after it: the reference trace, the
        % local reference's columns and the kept periods of this read were
        % cleaned from it in referenceSetup / keptRuns.
        nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
            'ICA: %d component(s) removed from %d of %d column(s), for %s', ...
            nIca, nnz(ica.rowOf(keep) > 0), nCol, strjoin(icaTypes, ", ")));
        AMPSIG = icaClean(AMPSIG, keep, ica, ':');   % in place
        ica.SR = [];
        cleaned = true;
    end
    if passes(p).referenced && refMode == "wcar"
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('Weighted CAR: Kalman weights of %d column(s) (Order %d, %s estimate, Q %.4g uV^2%s)', ...
            nCol, wcarDef.Order, wcarDef.Estimate, wcarQUsed, wcarQSource));
        if ~isempty(savedRuns)
            AMPSIG = putRuns(AMPSIG, runs, savedRuns);   % after the ICA step: they were kept cleaned for a C pass
            savedRuns = {};
        end
        AMPSIG = subtractLocal(AMPSIG, loc);   % in place: the local reference first
        loc.LR = [];
        [AMPSIG, wInfo] = weightedCAR(AMPSIG, R, wcarArgs{:}, 'Fs', origFs, 'Q', wcarQUsed);   % in place
        wInfo.QAuto = wcarAuto;
        if passes(p).ica || ~hasC
            ref.wcar = wInfo;        % with ICA: the run over the cleaned channels when a signal takes both
        else
            ref.wcarNoICA = wInfo;   % the run of the signals that take it without ICA, next to those
        end
        clear wInfo
        R = [];
    elseif passes(p).referenced
        AMPSIG = subtractLocal(AMPSIG, loc);   % in place: the local reference first
        loc.LR = [];
        if ~isempty(R)
            AMPSIG = subtractRows(AMPSIG, R);
        end
        R = [];
    end
    if ~isempty(artifacts)
        forTypes = "";
        if numel(passes) > 1
            forTypes = ", for " + strjoin(types, ", ") + " (" + stateText(passes(p)) + ")";
        end
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('Erasing %d artifact period(s) (line fill)%s', size(artifacts, 1), forTypes));
        AMPSIG = bridgeRuns(AMPSIG, runs(:, 1), runs(:, 2), [], zeros(1, nCol, 'like', AMPSIG), ...
            [], fillW, fillSkip);
    end
    if any(types == "LFP")
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('LFP: resampling to %g Hz', opts.LFP_Fs));
        lfpReady = ~isempty(lfpDone);   % derived, filter included, before the reference from this same data
        if lfpReady
            LFP = lfpDone;
            lfpDone = single([]);
        else
            LFP = resampleColumns(AMPSIG, rates.LFP, k);
        end
        if lfpFilter
            nDone = reportProgress(progressFcn, nDone, nSteps, ...
                "LFP: " + describeLFPFilter(opts));
            if ~lfpReady
                LFP = filterLFP(LFP, opts);
            end
        end
    end
    if any(types == "MUA")
        % Bandpass -> rectify -> low-pass (integrate), all at origFs ->
        % resample to MUA_Fs.
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('MUA: bandpass [%g %g] Hz, rectify, integrate below %g Hz, resample to %g Hz', ...
            opts.MUA_bpLoHi, opts.MUA_IntegrationHz, opts.MUA_Fs));
        MUA = muaColumns(obj, AMPSIG, opts, origFs, rates.MUA, k);
    end
    if any(types == "SPIKE")
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('SPIKE: bandpass [%g %g] Hz', opts.SPIKE_bpLoHi));
        if last
            AMPSIG = spikeBand(obj, AMPSIG, opts, rates.SPIKE, k);   % in place: its last use in this read
            SPIKE = AMPSIG;
        else
            SPIKE = spikeBand(obj, AMPSIG, opts, rates.SPIKE, k);    % a copy: the next pass needs AMPSIG
        end
    end
end
clear AMPSIG

% --- interpolate bad channels, after processing, before remap ---
bad = struct('columns', zeros(1, 0), 'channels', zeros(1, 0), ...
    'method', strings(1, 0), 'weights', zeros(nCol, 0));
if badRequested
    layout = obj.channelLayout(ProbeFile=opts.probeFile);
    if layout.hasProbe
        how = 'probe geometry';
    else
        how = 'neighboring columns: no probe layout';
    end
    nDone = reportProgress(progressFcn, nDone, nSteps, ...
        sprintf('Interpolating bad channels (%s)', how));
    if autoBad   % no reference: the detection waited for the finished LFP
        opts.badChannels = autoBadColumns(LFP, abs(opts.badChannels), nCol);
    end
    if ~isempty(opts.badChannels) && (has.LFP || has.MUA || has.SPIKE)   % not for AUX alone
        % The channels the dataset leaves out and the columns keep are no donors either.
        notDonors = find(ismember(keep, obj.excludedChannels()));
        [W, method] = badChannelWeights(layout, keep, opts.badChannels, notDonors);
        if any(method == "columns")
            if layout.hasProbe
                why = 'they are off the probe or have no good site on their shank';
            else
                why = 'there is no probe layout (ProbeFile, or the probeFile option)';
            end
            warning('EphysDataset:deriveSignals:BadChannelGeometry', ...
                ['%s: bad column(s) %s are interpolated across the neighboring ' ...
                 'columns (fillmissing makima), not from the probe geometry: %s.'], ...
                obj.Name, mat2str(opts.badChannels(method == "columns")), why);
        end
        LFP   = fillBadChannels(LFP, opts.badChannels, W, method, notDonors);
        MUA   = fillBadChannels(MUA, opts.badChannels, W, method, notDonors);
        SPIKE = fillBadChannels(SPIKE, opts.badChannels, W, method, notDonors);
        bad = struct('columns', opts.badChannels, 'channels', keep(opts.badChannels), ...
            'method', method, 'weights', W);
    end
end

% --- final channel order ---
if ~isempty(opts.channelRemap)
    nDone = reportProgress(progressFcn, nDone, nSteps, 'Applying channel remap');
    LFP   = remapColumns(LFP, opts.channelRemap);
    MUA   = remapColumns(MUA, opts.channelRemap);
    SPIKE = remapColumns(SPIKE, opts.channelRemap);
    labels = labels(opts.channelRemap);   % keep labels matched to Y columns
end

% Digital events were extracted by readData (each HIGH run's first and last
% row / origFs, seconds on the original amplifier grid); this step only
% reports it.
nDone = reportProgress(progressFcn, nDone, nSteps, 'Extracting digital events');

Y = struct('LFP', LFP, 'MUA', MUA, 'SPIKE', SPIKE, 'AUX', AUXSIG);
clear LFP MUA SPIKE AUXSIG

% --- package info ---
info = struct();
info.recordingFolder = char(obj.Folder);
info.filenames       = filenames;
info.recordingFormat = obj.RecordingFormat;
info.labels          = labels(:);
info.origFs          = origFs;
info.invertedLines   = invertedApplied;   % digital lines whose events are low runs
info.badChannels     = bad;               % what was interpolated, and how
info.reference       = ref;               % the common reference, and the signals it was subtracted from
if icaActive   % only then: the files of a run without ICA are as they were
    info.ica         = obj.icaRecord();   % the model, the components removed, UR and AR (they rebuild the projection)
    info.ica.signals = icaTypes;          % the signals that took it
end
info.artifacts       = art;               % what was erased before deriving
info.lineNoise       = lineInfo;          % the mains removal, when it ran
if has.LFP
    info.LFP.Fs       = opts.LFP_Fs;
    info.LFP.bpLoHi   = opts.LFP_bpLoHi;
    info.LFP.NotchHz  = opts.LFP_NotchHz;
    info.LFP.NotchBW  = opts.LFP_NotchBW;
    info.LFP.filter   = describeLFPFilter(opts);
    info.LFP.nSamples = size(Y.LFP, 1);
end
if has.SPIKE
    info.SPIKE.Fs       = opts.SPIKE_Fs;
    info.SPIKE.nSamples = size(Y.SPIKE, 1);
end
if has.MUA
    info.MUA.Fs            = opts.MUA_Fs;
    info.MUA.IntegrationHz = opts.MUA_IntegrationHz;
    info.MUA.bpLoHi        = opts.MUA_bpLoHi;
    info.MUA.nSamples      = size(Y.MUA, 1);
end
refText = refMode;   % the reference each signal carries: the local one first ("local", "local+car", ...)
if localOn && refMode == "none"
    refText = "local";
elseif localOn
    refText = "local+" + refMode;
end
for s = ampTypes   % the reference each signal carries (also in its own file)
    info.(s).reference = "none";
    if any(refTypes == s); info.(s).reference = refText; end
    if icaActive; info.(s).ica = any(icaTypes == s); end   % whether it took the ICA projection
end
if has.AUX
    info.AUX.Fs       = auxFs;
    info.AUX.labels   = auxLabels(:);
    info.AUX.units    = "volts";
    info.AUX.nSamples = size(Y.AUX, 1);
end
info.importOptions = opts;

reportProgress(progressFcn, nDone, nSteps, 'Done');   % nDone == nSteps here
end


function mustBeNameList(v)
%mustBeNameList  [] (take the dataset's TrialConfig) or a list of names.
if ~((isnumeric(v) && isempty(v)) || isstring(v) || ischar(v) || iscellstr(v))
    error('EphysDataset:deriveSignals:NameList', ...
        'Must be [] (the dataset''s TrialConfig) or a string list.');
end
end


function bad = checkBadChannels(bad, nCol)
%checkBadChannels  Bad-channel columns as sorted unique positive integers.
%   With a known column count nCol (NaN: not known yet) they must also lie
%   in 1..nCol and leave at least one good column to interpolate from.
bad = unique(bad(:).');
if ~all(isfinite(bad) & bad >= 1 & bad == round(bad))
    error('EphysDataset:deriveSignals:BadChannels', ...
        ['badChannels must be positive integer column indices (after ' ...
         'keepAmpChannels, before channelRemap) or a negative scalar threshold.']);
end
if isfinite(nCol) && any(bad > nCol)
    error('EphysDataset:deriveSignals:BadChannels', ...
        ['badChannels %s: the data has %d columns (after keepAmpChannels); ' ...
         'badChannels are column indices, not recording channels.'], ...
        mat2str(bad(bad > nCol)), nCol);
end
if isfinite(nCol) && numel(bad) >= nCol
    error('EphysDataset:deriveSignals:BadChannels', ...
        'badChannels cover all %d columns: no good channel is left to interpolate from.', nCol);
end
end


function [X, Fs, labels] = auxInputs(data, labelField)
%auxInputs  The reader's aux inputs as [n x nAux] single volts, rate and labels.
X = single([]);
Fs = NaN;
labels = {};
if ~isfield(data, 'aux') || isempty(data.aux) || ~isnumeric(data.aux)
    return
end
X  = single(data.aux);
Fs = double(data.auxFs);
nAux = size(X, 2);
names = string.empty(1, 0);
if labelField == "native" && isfield(data, 'auxNativeNames')
    names = string(data.auxNativeNames);
elseif isfield(data, 'auxNames')
    names = string(data.auxNames);
end
if numel(names) ~= nAux
    names = "AUX" + string(1:nAux);
end
labels = cellstr(names);
end


function R = referenceRows(obj, X, mode, exclude, loc, ica)
%referenceRows  The common reference of X (referenceTrace, "car" | "cmr"),
%   [nRows x 1] in X's class, a block of rows at a time: each sample is
%   referenced on its own, so the result is the same as for the whole
%   matrix at once, with a bounded copy. EXCLUDE: recording channels left
%   out of it besides the dataset's own. ICA (icaParts with S_R; [] for
%   none): the removed components' share taken out of each block's fitted
%   channels first (icaClean, the same values the kept columns take), so
%   the reference is that of the cleaned channels (see referenceSetup).
%   LOC (localColumns; its LR empty for none, already cleaned with ICA):
%   the local reference, subtracted from each block next, so the common
%   reference is taken over the locally referenced channels.
nRows = size(X, 1);
R = zeros(nRows, 1, 'like', X);
blk = max(1, floor(2^24 / max(1, size(X, 2))));   % about 16M samples per block
for r0 = 1:blk:nRows
    r = r0:min(nRows, r0 + blk - 1);
    Xb = X(r, :);
    if ~isempty(ica)
        Xb = icaClean(Xb, 1:size(X, 2), ica, r);
    end
    if ~isempty(loc.LR)
        Xb = subtractLocal(Xb, struct('LR', loc.LR(r, :), 'refOf', loc.refOf));
    end
    R(r) = obj.referenceTrace(Xb, Mode=mode, Exclude=exclude);
end
end


function loc = localColumns(obj, X, M)
%localColumns  The local reference of X (all of the recording's channels,
%   as recorded): LR, [nRows x k] the reference channel of each group of M
%   (EphysDataset.LocalReferenceMap), copied before anything is subtracted,
%   and refOf, [1 x nChannels] the column of LR each channel takes (0: in no
%   group), as EphysDataset.applyLocalReference subtracts it.
refs = [M.reference];
top = max([refs, M.channels]);
if top > size(X, 2)
    error('EphysDataset:LocalReference:BadChannels', ...
        ['The local reference of %s names channel %d, but %d channel(s) were read; it needs all of the ' ...
         'recording''s amplifier channels.'], obj.Name, top, size(X, 2));
end
loc = struct('LR', X(:, refs), 'refOf', zeros(1, size(X, 2)));
for k = 1:numel(M)
    loc.refOf(M(k).channels) = k;
end
end


function X = subtractLocal(X, loc)
%subtractLocal  Each column of X minus its local reference channel
%   (loc.LR(:, loc.refOf(j)); columns with refOf 0 are left as they are),
%   in place (call as X = subtractLocal(X, loc)). Nothing when loc.LR is empty.
if isempty(loc.LR); return; end
for j = find(loc.refOf > 0)
    X(:, j) = X(:, j) - loc.LR(:, loc.refOf(j));
end
end

function checkKeepChannels(obj, keep)
%checkKeepChannels  Error when keepAmpChannels names a channel the recording
%   does not have (checked before the whole recording is read).
if isfinite(obj.NumChannels) && any(keep > obj.NumChannels)
    error('EphysDataset:deriveSignals:KeepChannels', ...
        'keepAmpChannels lists channel %d but %s has %d.', max(keep), obj.Name, obj.NumChannels);
end
end


function checkFinite(obj, X, names)
%checkFinite  Error when X (a read, columns named NAMES) holds a NaN or Inf
%   sample: a broken file (no reader produces one), and one would spread
%   through every filter, ICA, the reference and the weights.
colSum = sum(X, 1);   % non-finite when any sample of the column is
if ~all(isfinite(colSum))
    badCol = find(~isfinite(colSum));
    names = cellstr(string(names(badCol)));
    error('EphysDataset:deriveSignals:NonFinite', ...
        ['%s holds NaN or Inf samples in %d channel(s) (%s%s): a corrupt file or reader; ' ...
         'nothing is derived from it.'], obj.Name, numel(badCol), ...
        strjoin(names(1:min(numel(names), 5)), ', '), repmat('...', 1, numel(names) > 5));
end
end


function t = stateText(p)
%stateText  A pass's state in words, for the progress: "as recorded", "ICA",
%   "ICA, referenced" or "referenced".
if p.ica && p.referenced
    t = "ICA, referenced";
elseif p.ica
    t = "ICA";
elseif p.referenced
    t = "referenced";
else
    t = "as recorded";
end
end


function s = setupFor(s, passes, rd, ica)
%setupFor  referenceSetup's settings for read RD: its referenced pass
%   (refPass, empty for none; one per read at most) and, when that pass
%   takes ICA, ICA's parts (ica, with S_R), so the references are taken
%   over the cleaned channels.
s.refPass = passes([passes.read] == rd & [passes.referenced]);
s.ica = [];
if ~isempty(s.refPass) && s.refPass.ica
    s.ica = ica;
end
s.again = rd > 1;
end


function [X, loc, R, q, nDone] = referenceSetup(obj, X, s, nDone)
%referenceSetup  What one read's referenced pass needs of the whole
%   recording, then the kept columns. X: the read (every channel it read,
%   the line noise removed, nothing else changed). S: deriveSignals'
%   settings (setupFor): refPass, the read's referenced pass (empty: no
%   reference is taken), ica (icaParts with S_R when that pass takes ICA,
%   [] otherwise), M (the local reference map, [] while it is off),
%   refMode, traceMode, sigBad, refChannels, wcarQ (NaN: automatic), hpHz,
%   Fs, keep and keepSubset (pick X(:, keep)), progressFcn, nSteps, again
%   (the second read, for the progress).
%   Returns the kept columns of X, the local reference LOC (localColumns,
%   refOf mapped to the kept columns; LR empty for none), the common
%   reference R ([] for none) and the weighted CAR's Q (wcarQ, or the
%   automatic one).
%
%   With ICA every one of them is that of the cleaned recording Xc: on a
%   fitted channel c, Xc(:, c) = X(:, c) - S_R * a_c', with S_R = X(:,
%   channels) * UR' and a_c = AR(row of c, :); unchanged on the others
%   (a_c = 0). Exactly:
%   - local: LR_k = Xc(:, ref_k), each group's reference channel cleaned
%     (as recorded when it was not fitted).
%   - "car": R_c(t) = (1/n) sum_{c in Ref} (Xc(t, c) - LR(t, c))
%                   = R(t) - S_R(t, :) * ((1/n) sum_{c in Ref} a_c)'
%     with Ref the n reference channels, R the CAR of the read (with the
%     cleaned local reference) and a_c = 0 for a channel not fitted: the
%     mean of AR's rows is over all n reference channels, not over the
%     fitted ones only. It is computed as the mean of the cleaned values
%     themselves, block by block (referenceRows), which are the values the
%     kept columns take (icaClean), rather than by the closed form, which
%     rounds differently.
%   - "cmr": the median of the cleaned values over Ref, block by block
%     (no closed form: the median does not commute with the projection).
%   - "wcar": weightedCAR weighs the plain CAR above (traceMode "car") of
%     the cleaned channels; the automatic Q is the robust variance of the
%     cleaned residuals Xc(:, c) - LR - R_c (wcarAutoQ).
loc = struct('LR', [], 'refOf', zeros(1, 0));
R = [];
q = s.wcarQ;
p = s.refPass;
if ~isempty(p)
    how = "";
    if ~isempty(s.ica)
        how = " (over the ICA-cleaned channels)";
    elseif s.again
        how = " (the recording as stored, read again)";
    end
    if ~isempty(s.M)
        nDone = reportProgress(s.progressFcn, nDone, s.nSteps, sprintf( ...
            'Local reference: %d reference channel(s) subtracted from their groups, for %s%s', ...
            numel(s.M), strjoin(p.types, ", "), how));
        loc = localColumns(obj, X, s.M);
        if ~isempty(s.ica)
            loc.LR = icaClean(loc.LR, [s.M.reference], s.ica, ':');   % in place
        end
    end
    if s.refMode ~= "none"
        if s.refMode == "wcar"
            msg = sprintf(['Adaptive weighted CAR (Khorasani et al. 2019): the plain CAR over %d channel(s), ' ...
                'for %s%s'], numel(s.refChannels), strjoin(p.types, ", "), how);
        else
            msg = sprintf('Common %s reference over %d channel(s), for %s%s', ...
                upper(s.refMode), numel(s.refChannels), strjoin(p.types, ", "), how);
        end
        nDone = reportProgress(s.progressFcn, nDone, s.nSteps, msg);
        R = referenceRows(obj, X, s.traceMode, s.sigBad, loc, s.ica);
        if s.refMode == "wcar" && isnan(q)
            q = wcarAutoQ(obj, X, R, s.refChannels, s.hpHz, s.Fs, loc, s.ica);
        end
    end
end
if s.keepSubset
    X = X(:, s.keep);
end
if ~isempty(loc.LR)
    loc.refOf = loc.refOf(s.keep);   % the local reference column of each kept column
end
end


function saved = keptRuns(X, runs, passes, rd, refMode, ica, keep)
%keptRuns  The rows of the artifact periods (takeRuns) of X, the kept
%   columns (recording channels KEEP) of read RD as read, kept for its
%   weighted CAR when an earlier pass of that read erases them first; {}
%   otherwise. When that weighted CAR takes ICA (a C pass) they are kept
%   cleaned (icaClean, ICA's S_R still held), as its ICA step leaves the
%   rest of the columns, so that putting them back after that step gives
%   the cleaned recording whole.
saved = {};
inRead = passes([passes.read] == rd);
w = find([inRead.referenced], 1);
if refMode ~= "wcar" || isempty(w) || w == 1 || isempty(runs)
    return
end
saved = takeRuns(X, runs);
if inRead(w).ica
    for j = 1:numel(saved)
        saved{j} = icaClean(saved{j}, keep, ica, runs(j, 1):runs(j, 2));
    end
end
end


function ica = icaParts(st, remove, nAll, name)
%icaParts  What deriveSignals takes of the ICA projection: the fitted
%   recording channels (st.channels, ascending), UR = U(remove, :) [r x
%   nGood] and AR = A(:, remove) [nGood x r] from icaProjection, in double,
%   rowOf ([1 x nAll]: the row of AR of each recording channel, 0 for one
%   not fitted) and SR, the removed components' time courses, filled later
%   (icaSources; [] until then).
[~, UR, AR] = icaProjection(st, remove);
ch = double(st.channels(:).');
if isempty(ch) || any(ch > nAll) || any(ch < 1)
    error('EphysDataset:deriveSignals:ICAChannels', ...
        '%s: the ICA model was fitted on channel(s) %s, but %d channel(s) were read.', ...
        name, EphysDataset.formatChannelList(ch), nAll);
end
if size(UR, 2) ~= numel(ch) || size(AR, 1) ~= numel(ch) || size(UR, 1) ~= size(AR, 2)
    error('EphysDataset:deriveSignals:ICAModel', ...
        '%s: the ICA projection (UR %d x %d, AR %d x %d) does not match its %d fitted channel(s).', ...
        name, size(UR, 1), size(UR, 2), size(AR, 1), size(AR, 2), numel(ch));
end
ica = struct('channels', ch, 'UR', double(UR), 'AR', double(AR), 'rowOf', zeros(1, nAll), 'SR', []);
ica.rowOf(ch) = 1:numel(ch);
end


function SR = icaSources(X, ch, UR)
%icaSources  The removed components' time courses S_R = X(:, CH) * UR'
%   ([nRows x r] double), a block of rows at a time (the copy of a block in
%   double is bounded). X is single; its values are exact in double and the
%   sums are taken in double, so S_R carries no single-precision rounding
%   (r is small: S_R costs 8 bytes x r per sample, against 4 x nChannels
%   for the recording). The product is summed channel by channel in a
%   fixed order, element by element, as EphysDataset.applyICA sums it, so
%   with icaClean the cleaned columns are those of readChunkUV /
%   readWindowUV to the last bit, whatever the blocks.
nRows = size(X, 1);
SR = zeros(nRows, size(UR, 1));
blk = max(1, floor(2^24 / max(1, numel(ch))));   % about 16M samples per block
for r0 = 1:blk:nRows
    r = r0:min(nRows, r0 + blk - 1);
    Xb = double(X(r, ch));
    S = zeros(numel(r), size(UR, 1));
    for j = 1:numel(ch)
        S = S + Xb(:, j) .* UR(:, j).';
    end
    SR(r, :) = S;
end
end


function B = icaClean(B, chans, ica, rows)
%icaClean  ICA's projection of columns B: rows ROWS (':' for all) of the
%   recording channels CHANS. Each column on a fitted channel c becomes
%   x - S_R(rows, :) * AR(row of c, :)', worked in double and stored in B's
%   class; the others are left as they are. In place (call as B =
%   icaClean(B, ...)). The product is taken one component at a time, element
%   by element (no matrix product, whose rounding may depend on the
%   shape), in EphysDataset.applyICA's order, so a sample is computed the
%   same way whichever rows are cleaned together: the kept columns, the
%   blocks of the reference, the local reference's columns and the kept
%   periods take the same values, and those of the streamed reads.
for j = find(ica.rowOf(chans) > 0)
    a = ica.AR(ica.rowOf(chans(j)), :);
    x = double(B(:, j));
    for m = 1:numel(a)
        x = x - ica.SR(rows, m) .* a(m);   % element-wise, as applyICA's S(:, i) .* AR(:, i).'
    end
    B(:, j) = x;
end
end


function [args, ln] = lineNoiseArguments(ln)
%lineNoiseArguments  The lineNoise option as removeLineNoise name-value pairs
%   (none when it is not Enabled), and the option with its defaults filled.
known = ["Enabled" "Hz" "Harmonics" "WindowSec" "MaxDeviationHz" "Tracking" ...
    "SmoothWindows" "PerChannel" "Gate" "MinSNR"];
extra = setdiff(string(fieldnames(ln)).', known);
if ~isempty(extra)
    error('EphysDataset:deriveSignals:lineNoise', ...
        'Unknown lineNoise field(s): %s. Use any of %s.', strjoin(extra, ', '), strjoin(known, ', '));
end
out = struct('Enabled', false, 'Hz', 60, 'Harmonics', 1:3);
for f = string(fieldnames(ln)).'
    out.(f) = ln.(f);
end
if ~(isscalar(out.Enabled) && (islogical(out.Enabled) || isnumeric(out.Enabled)))
    error('EphysDataset:deriveSignals:lineNoise', 'lineNoise.Enabled must be true or false.');
end
out.Enabled = logical(out.Enabled);
if ~(isnumeric(out.Hz) && isscalar(out.Hz) && isfinite(out.Hz) && out.Hz > 0)
    error('EphysDataset:deriveSignals:lineNoise', 'lineNoise.Hz must be a positive number of Hz.');
end
args = {};
if out.Enabled
    args = {'LineHz', out.Hz, 'Harmonics', out.Harmonics};
    for f = ["WindowSec" "MaxDeviationHz" "Tracking" "SmoothWindows" "PerChannel" "Gate" "MinSNR"]
        if isfield(out, f)
            args = [args, {char(f), out.(f)}]; %#ok<AGROW>
        end
    end
end
ln = out;
end


function checkMemory(obj, opts, has, refMode, passes, readKeep, nKept, artifacts, limit, wcarOpt, nLocal, nIca)
%checkMemory  Error when the recording and the working copies would not fit.
%   The peak of the three phases is estimated from the header before the
%   read: the read (the single-precision recording, twice for a reader that
%   joins its files' cells), the reference (the recording, the kept columns
%   copied out of it and the reference trace) and the passes (the kept
%   columns, the derived signals, the samples kept for the weighted CAR, one
%   block of columns in double with its working copies, the weighted CAR's
%   gains), and the NLOCAL columns of the local reference's channels. With
%   NICA components removed by ICA, their time courses ([nSamples x NICA]
%   double, held from the read to the ICA pass) count in the last two; a
%   second read (a pass with read 2) holds the signals derived from the
%   first (a spike band made in place included) while it reads, takes its
%   references and runs its pass. It is
%   compared with LIMIT bytes, else 80% of MATLAB's largest
%   possible array (the MEMORY function, Windows only; no check elsewhere).
S = obj.NumSamples;
Fs = obj.Fs;
nCh = obj.NumChannels;
if ~(isfinite(S) && isfinite(Fs) && isfinite(nCh) && S > 0 && nCh > 0)
    return
end
source = "memoryLimit";
if isnan(limit)
    if ~ispc || ~exist('memory', 'file')
        return
    end
    try
        m = memory;
        limit = 0.8 * m.MaxPossibleArrayBytes;
    catch
        return
    end
    source = "80% of the largest array MATLAB can make";
end
nRead = nCh;
if refMode == "none" && nLocal == 0 && nIca == 0 && ~isempty(readKeep)
    nRead = numel(readKeep);
end
nCol = nKept;
if ~isfinite(nCol); nCol = nCh; end
rates = signalRates(opts, has, Fs);
rec = 4 * S * nRead;                                   % the recording, single
readPeak = rec * (1 + (obj.RecordingFormat == "traditional"));
sr = 8 * S * nIca;                                     % ICA's removed components' time courses, double
refPeak = 0;
if refMode ~= "none" || nLocal > 0 || nIca > 0
    refPeak = rec + 4 * S * nCol * (nCol ~= nRead) + 4 * S * ((refMode ~= "none") + nLocal) + sr;   % + the kept columns, the trace, the local channels, S_R
end
% The spike band at the original rate is a copy unless it is derived in the
% last pass of its read; the samples of the periods are kept for a weighted
% CAR that an earlier pass of its read erases before.
sp = find(arrayfun(@(p) any(p.types == "SPIKE"), passes), 1);
spikeCopy = ~isempty(sp) && sp < numel(passes) && passes(sp + 1).read == passes(sp).read;
refLate = false;
for rd = unique([passes.read])
    inRead = passes([passes.read] == rd);
    w = find([inRead.referenced], 1);
    refLate = refLate || (~isempty(w) && w > 1);
end
amp = 4 * S * nCol;                                    % the kept columns
outputs = 0;
if has.LFP;   outputs = outputs + amp * rates.LFP.Fs / Fs;   end
if has.MUA;   outputs = outputs + amp * rates.MUA.Fs / Fs;   end
if has.SPIKE
    if rates.SPIKE.p ~= rates.SPIKE.q
        outputs = outputs + amp * rates.SPIKE.Fs / Fs;
    elseif spikeCopy
        outputs = outputs + amp;                       % a copy: the next pass needs the data
    end
end
kept = 0;                                              % the samples the weighted CAR gets back
if refMode == "wcar" && refLate && ~isempty(artifacts)
    rows = EphysDataset.artifactSamples(artifacts, Fs, S);
    if ~isempty(rows)
        kept = 4 * nCol * sum(rows(:, 2) - rows(:, 1) + 1);
    end
end
block = 3 * 8 * S * blockColumns(nCol);                % double working copies of one block
wcar = 0;
if refMode == "wcar"
    wcar = 8 * S * (wcarOpt.Order + 4);                % gains, high-passed trace, a column in double
end
passPeak = amp + outputs + kept + block + wcar + 4 * S * ((refMode ~= "none") + nLocal) + sr;
need = max([readPeak, refPeak, passPeak]);
if any([passes.read] == 2)   % the second read, its references and its pass, the first read's signals held
    held = outputs;
    if ~isempty(sp) && passes(sp).read == 1 && rates.SPIKE.p == rates.SPIKE.q && ~spikeCopy
        held = held + amp;   % the first read's spike band, in place of its recording (not in outputs)
    end
    need = max([need, readPeak + held, refPeak - sr + held, passPeak - sr + held - outputs]);
end
if need <= limit
    return
end
gb = @(b) b / 2^30;
error('EphysDataset:deriveSignals:Memory', ...
    ['Deriving the signals of %s needs about %.1f GB (%d samples x %d channel(s) read, %d kept, held as single ' ...
     'with the derived signals and working copies), more than the %.1f GB allowed (%s). ' ...
     'Remedy: derive fewer channels (keepAmpChannels) or fewer signal types, split the recording, ' ...
     'or use a machine with more memory; the sorting .bin and spike detection read it in chunks and need none.'], ...
    obj.Name, gb(need), S, nRead, nCol, gb(limit), source);
end


function lfp = lfpColumns(X, cols, runs, w, skip, rate, opts, lfpFilter, k)
%lfpColumns  The LFP of columns COLS of X as the passes derive it: the
%   artifact periods erased (a line fill on a copy of K columns at a time, so
%   X is not changed), resampled, filtered. Used to find the bad channels
%   before the reference is taken; the same values the pass would give.
nCol = numel(cols);
lfp = single([]);
h = [];
for c0 = 1:k:nCol
    cc = c0:min(nCol, c0 + k - 1);
    B = X(:, cols(cc));
    if ~isempty(runs)
        B = bridgeRuns(B, runs(:, 1), runs(:, 2), [], zeros(1, numel(cc), 'like', B), [], w, skip);
    end
    [y, h] = resampleBlock(B, rate, h);
    if c0 == 1
        lfp = zeros(size(y, 1), nCol, 'like', y);
    end
    lfp(:, cc) = y;
end
if lfpFilter
    lfp = filterLFP(lfp, opts);
end
end


function bad = autoBadColumns(LFP, thr, nCol)
%autoBadColumns  The columns whose LFP rms is a robust z above THR.
%   A robust z (|rms - median| / (1.4826 * MAD) across the channels): with
%   mean and SD the outlier itself inflates the SD, and |z| cannot exceed
%   (n-1)/sqrt(n) (2.5 on 8 channels), so a threshold of 3 could never flag a
%   channel on a small probe.
r = rms(LFP, 1);
s = 1.4826 * mad(r, 1);
if s > 0
    zr = abs(r - median(r)) / s;
else
    zr = zeros(size(r));
end
bad = find(zr > thr);
if ~isempty(bad)
    checkBadChannels(bad, nCol);
end
end


function saved = takeRuns(X, runs)
%takeRuns  The rows of X inside the runs (rows [first last]), one cell per run.
saved = cell(size(runs, 1), 1);
for j = 1:size(runs, 1)
    saved{j} = X(runs(j, 1):runs(j, 2), :);
end
end


function X = putRuns(X, runs, saved)
%putRuns  Put the rows kept by takeRuns back (X is changed in place).
for j = 1:size(runs, 1)
    X(runs(j, 1):runs(j, 2), :) = saved{j};
end
end


function [args, Q] = wcarArguments(wo)
%wcarArguments  wcarOptions as weightedCAR name-value pairs, Q apart (NaN =
%   automatic).
known = ["Order" "Alpha1k" "DriftPerSec" "Q" "HighpassHz" "Estimate" "W0" "P0"];
f = string(fieldnames(wo)).';
bad = setdiff(f, known);
if ~isempty(bad)
    error('EphysDataset:deriveSignals:wcarOptions', ...
        'Unknown wcarOptions field(s): %s. Use any of %s.', strjoin(bad, ', '), strjoin(known, ', '));
end
Q = NaN;
if isfield(wo, 'Q')
    if ~(isnumeric(wo.Q) && isscalar(wo.Q) && (isnan(wo.Q) || wo.Q > 0))
        error('EphysDataset:deriveSignals:wcarOptions', ...
            'wcarOptions.Q must be NaN (automatic) or a positive number (uV^2).');
    end
    Q = double(wo.Q);
    wo = rmfield(wo, 'Q');
end
args = namedargs2cell(wo);
end


function d = wcarDefaults(args, Q, Fs)
%wcarDefaults  The weighted CAR's resolved options (weightedCAR's INFO on no
%   data), which also checks them against the rate Fs before any work.
if isnan(Q)
    Q = 1;   % any valid value: the automatic one comes later
end
[~, d] = weightedCAR(zeros(0, 1), zeros(0, 1), args{:}, 'Fs', Fs, 'Q', Q);
end


function q = wcarAutoQ(obj, X, R, ch, hpHz, Fs, loc, ica)
%wcarAutoQ  The weighted CAR's automatic observation variance: the median
%   over the reference channels CH of the robust variance
%   (1.4826 * MAD)^2 of the plain-CAR residual X(:, ch) - R, high-passed at
%   hpHz (0 = none) as weightedCAR high-passes its inputs. The MAD is taken
%   over at most 2^22 evenly spaced samples. LOC (localColumns; LR empty for
%   none): the local reference, subtracted from X(:, ch) first. ICA
%   (icaParts with S_R; [] for none): the columns cleaned before anything
%   (icaClean, as the pass cleans them), R then being the trace of the
%   cleaned channels, so Q is that of the cleaned residual.
nS = size(X, 1);
rows = 1:max(1, ceil(nS / 2^22)):nS;
v = zeros(1, numel(ch));
% Several channels at a time (the filter runs on several threads from 8
% columns), as many as fit in about 256 MB of double.
nBlk = min(8, max(1, floor(2^28 / (8 * nS))));
for j0 = 1:nBlk:numel(ch)
    jj = j0:min(numel(ch), j0 + nBlk - 1);
    B = X(:, ch(jj));
    if ~isempty(ica)
        B = icaClean(B, ch(jj), ica, ':');   % ICA first, as the passes take it
    end
    x = double(B) - double(R);
    clear B
    for i = 1:numel(jj)   % the local reference first, as the passes subtract it
        if ~isempty(loc.LR) && loc.refOf(ch(jj(i))) > 0
            x(:, i) = x(:, i) - double(loc.LR(:, loc.refOf(ch(jj(i)))));
        end
    end
    if hpHz > 0
        x = obj.filterContinuous(x, Type="highpass", Cutoff=hpHz, Fs=Fs);
    end
    for i = 1:numel(jj)
        v(jj(i)) = (1.4826 * mad(x(rows, i), 1))^2;
    end
end
q = median(v);
if ~(q > 0)
    error('EphysDataset:deriveSignals:wcarQ', ...
        ['The automatic weighted-CAR Q of %s is 0 (the reference channels match their ' ...
         'average); set wcarOptions.Q.'], obj.Name);
end
end


function X = subtractRows(X, R)
%subtractRows  X - R (the [nRows x 1] reference) from every column, in place,
%   a block of rows at a time, so the recording is not copied (call as
%   X = subtractRows(X, R)).
nRows = size(X, 1);
blk = max(1, floor(2^24 / max(1, size(X, 2))));
for r0 = 1:blk:nRows
    r = r0:min(nRows, r0 + blk - 1);
    X(r, :) = X(r, :) - R(r);
end
end


function nDone = reportProgress(fcn, nDone, nTotal, msg)
%reportProgress  Invoke the optional ProgressFcn and advance the step count.
if ~isempty(fcn)
    fcn(nDone, nTotal, msg);
end
nDone = nDone + 1;
end


function validateLFPFilter(opts, lfpFs)
%validateLFPFilter  Check the LFP filter edges against lfpFs/2, the Nyquist
%   rate of the resampled LFP they are designed and applied at.
nyq = lfpFs / 2;
lo = opts.LFP_bpLoHi(1);
hi = opts.LFP_bpLoHi(2);
if lo >= nyq
    error('EphysDataset:deriveSignals:LFP_bpNyquist', ...
        'LFP_bpLoHi low edge (%g Hz) must be below LFP_Fs/2 (%g Hz).', lo, nyq);
end
if isfinite(hi) && hi >= nyq
    error('EphysDataset:deriveSignals:LFP_bpNyquist', ...
        ['LFP_bpLoHi high edge (%g Hz) must be below LFP_Fs/2 (%g Hz); ' ...
         'use Inf for no low-pass.'], hi, nyq);
end
bw = opts.LFP_NotchBW;
for f = opts.LFP_NotchHz
    if f - bw/2 <= 0 || f + bw/2 >= nyq
        error('EphysDataset:deriveSignals:LFP_Notch', ...
            ['LFP notch %g Hz with width %g Hz spans [%g %g] Hz, which must lie ' ...
             'inside (0, LFP_Fs/2 = %g Hz).'], f, bw, f - bw/2, f + bw/2, nyq);
    end
end
end


function s = describeLFPFilter(opts)
%describeLFPFilter  One-line text description of the LFP filters requested.
lo = opts.LFP_bpLoHi(1);
hi = opts.LFP_bpLoHi(2);
parts = strings(1, 0);
if lo > 0 && isfinite(hi)
    parts(end+1) = sprintf("bandpass [%g %g] Hz (butter order 4)", lo, hi);
elseif lo > 0
    parts(end+1) = sprintf("high-pass %g Hz (butter order 4)", lo);
elseif isfinite(hi)
    parts(end+1) = sprintf("low-pass %g Hz (butter order 4)", hi);
end
if ~isempty(opts.LFP_NotchHz)
    parts(end+1) = sprintf("notch %s Hz, width %g Hz (butter order 2 band-stop)", ...
        strjoin(compose("%g", opts.LFP_NotchHz), "/"), opts.LFP_NotchBW);
end
if isempty(parts)
    s = "none (resample anti-aliasing only)";
else
    s = "zero-phase (filtfilt) at " + sprintf("%g", opts.LFP_Fs) + " Hz: " ...
        + strjoin(parts, "; ");
end
end


function X = filterLFP(X, opts)
%filterLFP  Apply the requested LFP band-limit and notch filters at LFP_Fs.
%   Each filter is a Butterworth design converted to second-order sections
%   (numerically stable for cut-offs that are small relative to LFP_Fs) and
%   applied with FILTFILT. Channels are filtered one at a time in double
%   precision and stored back in X's class, bounding the extra memory to one
%   double-precision channel.
nyq = opts.LFP_Fs / 2;
lo = opts.LFP_bpLoHi(1);
hi = opts.LFP_bpLoHi(2);
filt = struct('sos', {}, 'g', {});
if lo > 0 && isfinite(hi)
    filt(end+1) = butterSOS(4, [lo hi] / nyq, 'bandpass');
elseif lo > 0
    filt(end+1) = butterSOS(4, lo / nyq, 'high');
elseif isfinite(hi)
    filt(end+1) = butterSOS(4, hi / nyq, 'low');
end
bw = opts.LFP_NotchBW;
for f = opts.LFP_NotchHz
    filt(end+1) = butterSOS(2, [f - bw/2, f + bw/2] / nyq, 'stop'); %#ok<AGROW>
end
for c = 1:size(X, 2)
    x = double(X(:, c));
    for s = 1:numel(filt)
        x = filtfilt(filt(s).sos, filt(s).g, x);
    end
    X(:, c) = x;
end
end


function f = butterSOS(n, Wn, type)
%butterSOS  BUTTER design as second-order sections + gain (for FILTFILT).
[z, p, k] = butter(n, Wn, type);
[f.sos, f.g] = zp2sos(z, p, k);
end


function k = blockColumns(nCol)
%blockColumns  How many columns are resampled / filtered together. FILTER
%   runs on several threads from about 8 columns, which makes the MUA and
%   spike-band filtering several times faster; from 16 channels up the
%   double-precision working copies of 8 columns (8 x 8 bytes a sample) stay
%   within about the size of the single-precision recording (4 bytes x 16
%   channels), so smaller recordings go one column at a time.
k = 1;
if nCol >= 16
    k = 8;
end
end


function Y = resampleColumns(X, rate, k)
%resampleColumns  RESAMPLE X to rate.Fs, K columns at a time, in X's class,
%   into a preallocated matrix (the same result as RESAMPLE on the whole
%   matrix).
nCol = size(X, 2);
cc = 1:min(k, nCol);
[y, h] = resampleBlock(X(:, cc), rate, []);
Y = zeros(size(y, 1), nCol, 'like', y);
Y(:, cc) = y;
for c0 = k+1:k:nCol
    cc = c0:min(nCol, c0 + k - 1);
    Y(:, cc) = resampleBlock(X(:, cc), rate, h);
end
end


function M = muaColumns(obj, X, opts, origFs, rate, k)
%muaColumns  MUA envelope of X (bandpass MUA_bpLoHi, ABS, low-pass
%   MUA_IntegrationHz, all at origFs, then resample to MUA_Fs), in double, K
%   columns at a time, into single.
nCol = size(X, 2);
M = single([]);
h = [];
for c0 = 1:k:nCol
    cc = c0:min(nCol, c0 + k - 1);
    m = abs(obj.filterContinuous(double(X(:, cc)), 'Type', "bandpass", ...
        'Cutoff', opts.MUA_bpLoHi, 'Order', 4, 'Fs', origFs));
    m = obj.filterContinuous(m, 'Type', "lowpass", ...   % integrate
        'Cutoff', opts.MUA_IntegrationHz, 'Order', 4, 'Fs', origFs);
    [m, h] = resampleBlock(m, rate, h);
    if c0 == 1
        M = zeros(size(m, 1), nCol, 'single');
    end
    M(:, cc) = single(m);
end
end


function X = spikeBand(obj, X, opts, rate, k)
%spikeBand  Spike band of X: resample to SPIKE_Fs, then bandpass
%   SPIKE_bpLoHi, in double, K columns at a time. At the original rate each
%   result overwrites its columns of X, so no second full-size matrix is
%   made (call as X = spikeBand(obj, X, ...) to keep that in place).
nCol = size(X, 2);
band = @(x) obj.filterContinuous(x, 'Type', "bandpass", 'Cutoff', opts.SPIKE_bpLoHi, ...
    'Order', 4, 'Fs', rate.Fs);   % in double; returns the class of x
if rate.p == rate.q
    for c0 = 1:k:nCol
        cc = c0:min(nCol, c0 + k - 1);
        X(:, cc) = band(X(:, cc));
    end
    return
end
S = single([]);
h = [];
for c0 = 1:k:nCol
    cc = c0:min(nCol, c0 + k - 1);
    [x, h] = resampleBlock(double(X(:, cc)), rate, h);
    if c0 == 1
        S = zeros(size(x, 1), nCol, 'single');
    end
    S(:, cc) = single(band(x));
end
X = S;
end


function [y, h] = resampleBlock(x, rate, h)
%resampleBlock  RESAMPLE the columns of X by rate.p/rate.q. The
%   anti-aliasing filter H is designed on the first call and passed back in
%   afterwards, which gives the same result as a fresh design.
if rate.p == rate.q
    y = x;
elseif isempty(h)
    [y, h] = resample(x, rate.p, rate.q);
else
    y = resample(x, rate.p, rate.q, h);
end
end


function rates = signalRates(opts, has, origFs)
%signalRates  The rate (Fs) and RESAMPLE factors (p, q) of each requested
%   amplifier signal, checking every band edge against the Nyquist rate of
%   the data it is applied to.
rates = struct();
if has.LFP
    rates.LFP = outputRate(opts.LFP_Fs, origFs);
    validateLFPFilter(opts, rates.LFP.Fs);
end
if has.MUA
    if opts.MUA_bpLoHi(2) >= origFs/2
        error('EphysDataset:deriveSignals:MUA_bpNyquist', ...
            'MUA_bpLoHi high edge (%g Hz) must be below origFs/2 (%g Hz).', ...
            opts.MUA_bpLoHi(2), origFs/2);
    end
    rates.MUA = outputRate(opts.MUA_Fs, origFs);
    if opts.MUA_IntegrationHz > rates.MUA.Fs/2 || opts.MUA_IntegrationHz >= origFs/2
        error('EphysDataset:deriveSignals:MUA_IntegrationNyquist', ...
            ['MUA_IntegrationHz (%g Hz) must be at most MUA_Fs/2 (%g Hz) ' ...
             'and below origFs/2 (%g Hz).'], ...
            opts.MUA_IntegrationHz, rates.MUA.Fs/2, origFs/2);
    end
end
if has.SPIKE
    rates.SPIKE = outputRate(opts.SPIKE_Fs, origFs);
    if opts.SPIKE_bpLoHi(2) >= rates.SPIKE.Fs/2
        error('EphysDataset:deriveSignals:SPIKE_bpNyquist', ...
            'SPIKE_bpLoHi high edge (%g Hz) must be below SPIKE_Fs/2 (%g Hz).', ...
            opts.SPIKE_bpLoHi(2), rates.SPIKE.Fs/2);
    end
end
end


function r = outputRate(target, origFs)
%outputRate  The rate RESAMPLE produces for TARGET Hz from origFs, with its
%   factors: Inf (and origFs itself) keep the original rate.
if isinf(target) || target == origFs
    r = struct('Fs', origFs, 'p', 1, 'q', 1);
    return
end
[p, q] = resampleRatio(target, origFs);
r = struct('Fs', origFs * p / q, 'p', p, 'q', q);
end


function [p, q] = resampleRatio(fsOut, fsIn)
%resampleRatio  Integers P/Q ~ fsOut/fsIn for RESAMPLE, exact when possible.
%   RAT within 1e-12 (relative) is exact for any rate with a short decimal
%   expansion (24414.0625 -> 1000 Hz is 128/3125, 30000.5 -> 1000 Hz is
%   2000/60001). P and Q are capped at 2^18, which bounds RESAMPLE's
%   anti-aliasing filter (20*max(P,Q)+1 taps), and P*Q at UPFIRDN's int32
%   limit; a ratio that needs larger factors is approximated, the tolerance
%   loosened tenfold at a time up to 1e-4 (30000.132 -> 2000 Hz becomes
%   1/15, i.e. 2000.0088 Hz).
r = fsOut / fsIn;
for tol = 10 .^ (-12:-4)
    [p, q] = rat(r, tol * r);
    if p >= 1 && max(p, q) <= 2^18 && p * q <= double(intmax('int32'))
        return
    end
end
error('EphysDataset:deriveSignals:ResampleRatio', ...
    'Cannot resample from %.10g Hz to %g Hz: the ratio needs factors above 2^18.', fsIn, fsOut);
end


function [W, method] = badChannelWeights(layout, keep, bad, notDonors)
%badChannelWeights  Interpolation weights of the bad columns from the probe.
%   Column c is recording channel keep(c), placed by the probe layout
%   (EphysDataset.channelLayout). Column j of W holds bad column bad(j)'s
%   weights over the kept columns: the NearestSites good columns on its
%   shank nearest to it (and any as near as the last of those), each
%   1/distance, normalized to sum to 1. METHOD(j) is "geometry" for those,
%   and "columns" (weights all zero) for a bad column off the probe or with
%   no good site on its shank. The columns NOTDONORS (channels the dataset
%   leaves out that the columns keep) are not good sites either.
NearestSites = 4;
nCol = numel(keep);
x = NaN(1, nCol);
y = NaN(1, nCol);
shank = NaN(1, nCol);
on = keep <= numel(layout.x);
x(on) = layout.x(keep(on));
y(on) = layout.y(keep(on));
shank(on) = layout.shank(keep(on));
good = isfinite(x) & isfinite(y) & isfinite(shank);
good(bad) = false;
good(notDonors) = false;
W = zeros(nCol, numel(bad));
method = repmat("columns", 1, numel(bad));
for j = 1:numel(bad)
    b = bad(j);
    cand = find(good & shank == shank(b));
    if isempty(cand) || ~isfinite(x(b)) || ~isfinite(y(b))
        continue
    end
    [d, o] = sort(hypot(x(cand) - x(b), y(cand) - y(b)));
    n = nnz(d <= d(min(NearestSites, numel(d))) * (1 + 1e-9));   % ties with the last count too
    d = d(1:n);
    cand = cand(o(1:n));
    if d(1) == 0
        w = double(d == 0);   % the same site recorded in another column
    else
        w = 1 ./ d;
    end
    W(cand, j) = w / sum(w);
    method(j) = "geometry";
end
end


function X = fillBadChannels(X, bad, W, method, notDonors)
%fillBadChannels  Replace the bad columns of X: from the probe geometry
%   (X(:, good) * weights) or, for the "columns" method, by FILLMISSING
%   makima across the columns with every bad column, and the NOTDONORS
%   columns, missing. FILLMISSING works row by row, so it runs on blocks of
%   rows (the same result as on the whole matrix, with a bounded copy).
if isempty(X)
    return
end
col = method == "columns";
if any(col)
    nRow = max(1, floor(2^22 / size(X, 2)));
    for r0 = 1:nRow:size(X, 1)
        r = r0:min(size(X, 1), r0 + nRow - 1);
        B = X(r, :);
        B(:, [bad notDonors]) = NaN;
        B = fillmissing(B, 'makima', 2);
        X(r, bad(col)) = B(:, bad(col));
    end
end
for j = find(~col)
    src = find(W(:, j)).';
    X(:, bad(j)) = X(:, src) * W(src, j);
end
end


function X = remapColumns(X, remap)
%remapColumns  X(:, remap). A permutation of all the columns is applied in
%   place, one cycle at a time through a one-column buffer, so the spike
%   band is not copied; anything else is plain indexing.
if isempty(X)
    return
end
n = size(X, 2);
if numel(remap) ~= n || ~isequal(sort(remap), 1:n)
    X = X(:, remap);
    return
end
done = remap == 1:n;
for s = find(~done)
    if done(s); continue; end
    buf = X(:, s);            % X(:, k) takes X(:, remap(k)) around the cycle
    k = s;
    while remap(k) ~= s
        X(:, k) = X(:, remap(k));
        done(k) = true;
        k = remap(k);
    end
    X(:, k) = buf;
    done(k) = true;
end
end
