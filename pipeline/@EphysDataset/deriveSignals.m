function [Y, ev, info, csdError] = deriveSignals(obj, opts)
%deriveSignals  Read the recording and derive LFP, MUA, spike-band and/or CSD signals.
%   [Y, EVENTS, INFO, CSDERROR] = ds.deriveSignals(Name=Value) reads the whole recording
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
%   it is on alone when Reference is "none".
%   While ArtifactConfig.ICA is on and the dataset removes components
%   (ICARemove), the signals icaSignals names (all of them by default) take
%   the ICA projection first, on the recording as stored: the removed
%   components' share is subtracted from every channel the model was
%   fitted on (prepareICA, icaProjection), and the local and the common
%   reference of those signals are taken over the cleaned channels.
%   This is the implementation behind INTAN2MATLAB, which is a thin wrapper
%   around it: option names, processing and outputs are the same.
%
%   Outputs
%   -------
%   Y       struct with fields LFP, MUA, SPIKE (nSamples x nChan single), AUX
%           and CSD. Only the fields requested in dataTypeOut are filled;
%           the others are single([]). Row k of a signal is at t = (k-1)/Fs,
%           Fs being INFO.<type>.Fs.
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
%       Y.CSD   the current source density along the probe's columns,
%               [nSamples x nPoints] single, uA/mm^3 (positive = source),
%               at CSD_Fs over the whole session: potentials derived for
%               it as an LFP is (resampled to CSD_Fs, then the CSD_bpLoHi /
%               CSD_NotchHz filters), in the state of its own icaSignals /
%               referenceSignals entries, the artifact periods erased
%               (not remapped: channelRemap does not apply), then one
%               linear estimator per column of the probe (csdEstimator:
%               iCSD, or kCSD with R and lambda chosen once on a sample of
%               the session, outside the artifact periods) applied to all
%               of it (csdApply). The bad columns (badChannels: the list
%               or the automatic detection), which the other signals take
%               interpolated, are left out of its inputs (the estimator's
%               channel table marks them bad: their sites stay points, the
%               spline iCSD and kCSD estimate there from the good sites;
%               delta, step and standard refuse them,
%               csdEstimator:BadChannel). The potentials are not kept.
%               Its columns are the CSD's points (INFO.CSD.labels,
%               INFO.CSD.points), not channels. A dataset whose kept
%               channels give no column (no probe positions, or no shank
%               column of 3 or more channels: laminarColumns) gets none:
%               Y.CSD stays empty, info.CSD is absent and a
%               EphysDataset:deriveSignals:NoCSD warning is issued, before
%               the read when the probe already says so.
%   CSDERROR  [] or the MException of the CSD's estimate (csdEstimator,
%           csdApply). Asked for, an estimate that fails costs the other
%           signals nothing: they are returned as usual, Y.CSD empty and
%           info.CSD absent (toMat writes the others' files and reports
%           it). Not asked for, the error is raised.
%   EVENTS  struct, one field per digital input line (named by labelField
%           and lineNames, see EphysDataset.relabelEvents), each [k x 2]
%           [t_on t_off] in seconds on the original amplifier time base.
%   INFO    struct: recordingFolder, filenames, recordingFormat, labels
%           (amplifier labels from labelField, in the column order of Y), origFs,
%           invertedLines (the lines whose events are low runs), badChannels
%           (the interpolation, see below), LFP/MUA/SPIKE sub-structs (Fs,
%           nSamples, reference: the reference subtracted from that
%           signal, "none" | "car" | "cmr", or with the local reference
%           first "local" (alone) or "local+car" / "local+cmr"; LFP also
%           bpLoHi, NotchHz,
%           NotchBW and a text description of the filter applied; MUA also
%           IntegrationHz and bpLoHi) for the requested types, AUX (Fs, nSamples, labels,
%           units) when present, CSD (Fs, bpLoHi, NotchHz, NotchBW,
%           filter and nSamples of its potentials, as the LFP's, then
%           reference and ica, then every field of the estimator
%           csdEstimator made: method, layout, grid, units, potentialUnits,
%           options, labels (the CSD's column labels; info.labels stays the
%           amplifier labels), points, columns (with each column's W),
%           skipped) when it was made, and importOptions (the options used, with
%           LFP_Fs / MUA_Fs / SPIKE_Fs / CSD_Fs the rates produced, SPIKE_Fs = origFs
%           when Inf, badChannels the columns actually interpolated, csd
%           the CSD options with their defaults filled (csdOptions), and
%           labelField / lineNames / invertedLines as resolved). The CSD's
%           options (CSD_Fs, CSD_bpLoHi, CSD_NotchHz, CSD_NotchBW, csd), and
%           "CSD" in icaSignals and referenceSignals, are left out of it
%           when dataTypeOut does not ask for the CSD, so the options of a
%           run without it are what they were before it existed.
%           INFO.badChannels: columns (the interpolated columns, before
%           channelRemap), channels (their recording channels), method per
%           column ("geometry" | "columns") and weights [nKept x nBad] (each
%           geometry column's weights over the kept columns, summing to 1;
%           zero for a "columns" fill).
%           INFO.reference: the common reference: mode ("none" | "car" |
%           "cmr"), channels (the recording channels it was taken over,
%           referenceChannels) and signals (the derived signals it was
%           subtracted from). mode is "none", with no channels or signals,
%           when it was subtracted from none of them. While the local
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
%           INFO.denoiseOrder (only when the steps taken did not follow
%           their default order; absent otherwise): their order, as
%           "ICA>LineNoise>Reference" (see Order). importOptions.denoiseOrder
%           holds it too.
%
%   Options
%   -------
%     dataTypeOut        string array  "LFP"   any of "LFP", "MUA", "SPIKE",
%                        "AUX", "CSD"
%     keepAmpChannels    integer vector []     1-based amplifier channels to
%                        read, in this order, before all processing
%     channelRemap       integer vector []     final column order (1-based into
%                        the kept channels), applied after processing;
%                        INFO.labels is reordered to match. A column past the
%                        kept channels is an error before the read
%                        (EphysDataset:deriveSignals:ChannelRemap)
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
%                        on the LFP after any LFP filtering; requires "LFP"
%                        (also next to the CSD, whose potentials are not
%                        looked at).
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
%     CSD_Fs             Hz  1000  the rate of the CSD's potentials (and so
%                        of Y.CSD), produced as LFP_Fs is
%     CSD_bpLoHi         [low high] Hz  [0 Inf]  the potentials' band
%                        limits, as LFP_bpLoHi (BUTTER(4, ...), FILTFILT at
%                        CSD_Fs; every finite edge < CSD_Fs/2)
%     CSD_NotchHz        Hz vector  []  the potentials' notches, as
%                        LFP_NotchHz
%     CSD_NotchBW        Hz  2  their width, as LFP_NotchBW
%     csd                struct  struct()  the estimator's options: the
%                        fields of csdOptions (Method, Layout, Columns,
%                        Grid, StepUm, Cond, ..., KSelect, KSampleN, ...;
%                        EphysPipelineConfig's Signals.CSD_* without the
%                        prefix), missing ones at their defaults. With
%                        Method "kcsd" and KSelect "cv" or "lcurve" R and
%                        lambda are chosen on KSampleN rows of the
%                        potentials, evenly spread outside the artifact
%                        periods. kCSD-python's folder and Python are this
%                        machine's settings (kcsdEstimate), not options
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
%                        and the CSD's columns
%                        (default "": the dataset's ProbeFile); EphysPipeline
%                        passes the probe it sorts with (probeFor), the config's
%                        default for a dataset without a probe of its own
%     referenceSignals   string array  ["MUA" "SPIKE"]  the signals the
%                        dataset's reference (the local reference while
%                        ArtifactConfig.LocalReference is on, then
%                        ArtifactConfig.Reference; nothing for neither) is subtracted from, sample by
%                        sample: any of "LFP", "MUA", "SPIKE", "CSD" (its
%                        potentials) ([] = none, the
%                        recording as stored, readChunkUV's Reference=false).
%                        The reference is taken over every channel of the
%                        recording, so with one all channels are read and
%                        keepAmpChannels picks from them. Reported in
%                        INFO.reference and INFO.<type>.reference
%     icaSignals         string array  ["LFP" "MUA" "SPIKE" "CSD"]  the
%                        signals that take the ICA projection (ArtifactConfig.ICA,
%                        the components ICARemove names; prepareICA fits
%                        the model once and keeps it), before the local
%                        and the common reference: any of "LFP", "MUA",
%                        "SPIKE", "CSD" ([] = none). Nothing is done, and nothing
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
%                        period to the mean of the 1 ms after it. LFP, MUA,
%                        SPIKE and the CSD's potentials all derive from the
%                        filled data (kCSD's sample is taken outside the
%                        periods); AUX is
%                        not touched. Reported in INFO.artifacts. The levels
%                        at the two ends are the 1 ms means beyond a guard
%                        that keeps them off the artifact's skirt: 1 ms
%                        less the padding the detection added
%                        (ArtifactConfig.PadMs), none when that is 1 ms or
%                        more.
%     lineNoise          struct  struct()  mains interference removed from
%                        every signal and from the reference itself:
%                        removeLineNoise over all of the amplifier data
%                        (on every read when the recording is read more
%                        than once), the artifact periods left out of its
%                        fits, at its place in ArtifactConfig.DenoiseOrder
%                        (by default before ICA and the reference; see
%                        Order). struct() (the default): the dataset's
%                        own, ArtifactConfig.LineNoise, which every read
%                        takes too (applyDenoise); a struct given takes its
%                        place. Fields (all optional): Enabled (false by
%                        default), Hz (the nominal line frequency, 60),
%                        Harmonics (1:3), and removeLineNoise's WindowSec,
%                        MaxDeviationHz, Tracking, SmoothWindows,
%                        PerChannel, Gate, MinSNR (EphysDataset.
%                        lineNoiseProblem: a value out of range is the
%                        error EphysDataset:deriveSignals:lineNoise).
%                        Reported in INFO.lineNoise.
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
%   more copy of the recording.
%   ICA adds the removed components' time courses ([nSamples x r] double,
%   r components) from the read until the kept columns are cleaned, in
%   place; a second read (see Order) holds the signals derived from the
%   first while it reads. The CSD adds its potentials (one more LFP-like
%   matrix at CSD_Fs; shared with the LFP while both are derived alike in
%   one state) until the estimate, and Y.CSD (its points at CSD_Fs).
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
%   recording is read once, as without ICA. The CSD's potentials take their
%   state like any other signal; the CSD itself is estimated from them once
%   the bad channels are interpolated, before the channel remap.
%
%   That is the default order of the denoising steps. ArtifactConfig.
%   DenoiseOrder may set another (the order every read of the dataset
%   takes, applyDenoise: ICA before the line noise, the reference before
%   ICA, ...); the signals then take their steps in it, each only the
%   steps it takes (the line noise all of them, ICA those of icaSignals,
%   the reference those of referenceSignals). With the reference before
%   ICA the ICA model is fitted on referenced data, so the signals of
%   icaSignals take the reference too, before ICA, whether
%   referenceSignals names them or not. When the steps this run
%   takes are not in their default order, the signals that take the same
%   steps are derived together from a read of their own, the steps taken
%   one after another over all of its channels before the kept channels
%   are picked: one read per such group (LFP as recorded and MUA, SPIKE
%   referenced: two reads). An order that changes nothing for the steps
%   taken (one step, or the default order) reads as above. Bad channels
%   found automatically before a reference are found on the read with the
%   line noise removed when it comes first, as recorded otherwise.
%
%   Requires the Signal Processing Toolbox (BUTTER, FILTFILT, RESAMPLE);
%   automatic bad-channel detection also needs MAD (Statistics and Machine
%   Learning Toolbox). The CSD needs the iCSD toolbox (toolboxes/iCSD) or,
%   for Method "kcsd", kCSD-python (kcsdEstimate).
%
%   See also INTAN2MATLAB, EphysDataset.toMat, EphysDataset.readData,
%   EphysDataset.channelLayout, EphysDataset.filterContinuous,
%   EphysDataset.prepareICA, icaProjection, EphysDataset.csdColumns,
%   csdOptions, csdEstimator, csdApply.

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
    opts.CSD_Fs (1,1) double {mustBePositive, mustBeFinite} = 1000
    opts.CSD_bpLoHi (1,2) double {mustBeNonnegative} = [0 Inf]
    opts.CSD_NotchHz (1,:) double {mustBePositive, mustBeFinite} = []
    opts.CSD_NotchBW (1,1) double {mustBePositive, mustBeFinite} = 2
    opts.csd (1,1) struct = struct()
    opts.labelField (1,1) string {mustBeMember(opts.labelField, ["" "custom" "native"])} = ""
    opts.lineNames {mustBeNameList} = []
    opts.invertedLines {mustBeNameList} = []
    opts.probeFile (1,1) string = ""
    opts.referenceSignals (1,:) string = ["MUA" "SPIKE"]
    opts.icaSignals (1,:) string = ["LFP" "MUA" "SPIKE" "CSD"]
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
if isempty(fieldnames(opts.lineNoise))   % none given: the dataset's own, which every read takes too
    dsLine = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LineNoise;
    if isequal(dsLine.Enabled, true)
        opts.lineNoise = dsLine;            % else off, with the defaults (as before the dataset had one)
    end
    clear dsLine
end
[lineArgs, opts.lineNoise] = lineNoiseArguments(opts.lineNoise);

% --- validate options (before reading anything) ---
allTypes = DatasetOutputs.SignalTypes;          % LFP MUA SPIKE AUX CSD
ampKnown = allTypes(allTypes ~= "AUX");         % those derived from the amplifier data
badType = setdiff(opts.dataTypeOut, allTypes);
if ~isempty(badType)
    error('EphysDataset:deriveSignals:dataTypeOut', ...
        'Unknown dataTypeOut value(s): %s. Use any of %s.', ...
        strjoin(badType, ', '), strjoin("""" + allTypes + """", ", "));
end
badRef = setdiff(opts.referenceSignals, ampKnown);
if ~isempty(badRef)
    error('EphysDataset:deriveSignals:referenceSignals', ...
        'Unknown referenceSignals value(s): %s. Use any of %s.', ...
        strjoin(badRef, ', '), strjoin("""" + ampKnown + """", ", "));
end
badIca = setdiff(opts.icaSignals, ampKnown);
if ~isempty(badIca)
    error('EphysDataset:deriveSignals:icaSignals', ...
        'Unknown icaSignals value(s): %s. Use any of %s.', ...
        strjoin(badIca, ', '), strjoin("""" + ampKnown + """", ", "));
end
% Without the CSD asked for, nothing of it is in info.importOptions (nor in
% the options' hash in the manifest): the options of a run without it are
% what they were before it existed.
csdAsked = any(opts.dataTypeOut == "CSD");
if ~csdAsked
    opts = rmfield(opts, {'CSD_Fs', 'CSD_bpLoHi', 'CSD_NotchHz', 'CSD_NotchBW', 'csd'});
    opts.icaSignals = opts.icaSignals(opts.icaSignals ~= "CSD");
    opts.referenceSignals = opts.referenceSignals(opts.referenceSignals ~= "CSD");
end
if opts.MUA_bpLoHi(1) >= opts.MUA_bpLoHi(2)
    error('EphysDataset:deriveSignals:MUA_bpLoHiOrder', ...
        'MUA_bpLoHi must be [low high] with low < high.');
end
if opts.SPIKE_bpLoHi(1) >= opts.SPIKE_bpLoHi(2)
    error('EphysDataset:deriveSignals:SPIKE_bpLoHiOrder', ...
        'SPIKE_bpLoHi must be [low high] with low < high.');
end
checkBandOrder(opts, "LFP");
if csdAsked
    checkBandOrder(opts, "CSD");
end

has.LFP   = any(opts.dataTypeOut == "LFP");
has.MUA   = any(opts.dataTypeOut == "MUA");
has.SPIKE = any(opts.dataTypeOut == "SPIKE");
has.AUX   = any(opts.dataTypeOut == "AUX");
has.CSD   = csdAsked;

% LFP filters are designed at LFP_Fs, which is known before reading; so are
% those of the CSD's potentials, at CSD_Fs.
lfpFilter = has.LFP && hasBandFilter(opts, "LFP");
if has.LFP
    validateBandFilter(opts, "LFP", opts.LFP_Fs);
end
if has.CSD
    validateBandFilter(opts, "CSD", opts.CSD_Fs);
    opts.csd = csdOptions(opts.csd);   % the defaults filled, the values checked (csdOptions:*)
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
end
% The dataset's bad channels, settled whatever the reference (they are out of
% the reference and of every read's step), as prepareBadChannels says.
obj.prepareBadChannels();
nKept = numel(opts.keepAmpChannels);
if nKept == 0; nKept = obj.NumChannels; end
if ~autoBad && ~isempty(opts.badChannels) && isfinite(nKept)
    checkBadChannels(opts.badChannels, nKept);
end
checkChannelRemap(obj, opts.channelRemap, nKept);
% The CSD's columns, from the kept channels' places on the probe
% (csdColumns), before the read: a dataset they give no column gets no CSD,
% and nothing is derived for it (the estimate says so again after the read
% when the channel count is not known yet).
csdPoints = NaN;   % the CSD's points, for the memory estimate (NaN: one per kept column)
if has.CSD && (~isempty(opts.keepAmpChannels) || isfinite(obj.NumChannels))
    keep0 = opts.keepAmpChannels(:).';
    if isempty(keep0); keep0 = 1:obj.NumChannels; end
    [csdCols, why] = obj.csdColumns(ProbeFile=opts.probeFile, Channels=keep0, Options=opts.csd);
    if isempty(csdCols)
        warnNoCSD(obj, why);
        has.CSD = false;
    else
        csdPoints = csdPointCount(csdCols, opts.csd);
    end
    clear csdCols
end
csdFilter = has.CSD && hasBandFilter(opts, "CSD");

artifacts = EphysDataset.mergeIntervals(opts.artifactIntervals);
opts = rmfield(opts, 'artifactIntervals');   % reported in info.artifacts, not importOptions

% The amplifier signals derived, and those the common reference is
% subtracted from (none when ArtifactConfig.Reference is "none"). The
% reference is taken over every channel of the recording, so with one the
% whole recording is read and the kept channels are picked after it. The
% CSD's potentials are one more of them.
ampTypes = ampKnown([has.LFP has.MUA has.SPIKE has.CSD]);
refMode = obj.referenceMode();
refTypes = ampTypes(ismember(ampTypes, opts.referenceSignals));
localOn = obj.localReferenceOn() && ~isempty(refTypes);   % the local reference first (applyLocalReference)
if (refMode == "none" && ~localOn) || isempty(refTypes)
    refMode = "none";
    refTypes = strings(1, 0);
end
referenced = refMode ~= "none" || localOn;   % a pass takes a reference: every channel is read
if referenced
    checkKeepChannels(obj, opts.keepAmpChannels);
    obj.prepareReference();   % with the local reference alone: the bad channels and its checks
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
% With the reference placed before ICA (ArtifactConfig.DenoiseOrder) the
% model is fitted on the referenced recording (prepareICA), so its
% components are removed only from referenced data: every signal that takes
% ICA takes the reference before it, whether referenceSignals names it or
% not (info.<type>.reference says so).
if icaActive && any(obj.denoiseSteps(Until="ICA") == "Reference")
    refTypes = ampTypes(ismember(ampTypes, [refTypes icaTypes]));
    if ~referenced   % no signal of referenceSignals took it: set up as above
        refMode = obj.referenceMode();
        localOn = obj.localReferenceOn();
        referenced = true;   % denoiseSteps: a common reference or the local one acts
        checkKeepChannels(obj, opts.keepAmpChannels);
        obj.prepareReference();
    end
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
% - ICA is applied to the kept columns once per read, at the first pass that
%   takes it; C follows B without applying it again. S_R is freed then.
% - D cannot follow B or C in place (the removed share cannot be added back
%   exactly in single precision): next to a signal that takes ICA it is read
%   again (read 2) and derived from that read exactly as without ICA.
% Without ICA, B and C are empty and D is read 1's second pass, as before.
%
% That is the default order of the denoising steps. In another
% (ArtifactConfig.DenoiseOrder), among the steps this run takes, the passes
% are the groups of signals that take the same steps, each from a read of
% its own, its steps taken over every channel in that order (steps; the
% passes of the default order have none, their steps being as above).
lnOn = opts.lineNoise.Enabled;
active = EphysDataset.DenoiseSteps([lnOn, icaActive, referenced]);
effOrder = EphysDataset.checkDenoiseOrder(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).DenoiseOrder);
effOrder = effOrder(ismember(effOrder, active));
generic = ~isequal(effOrder, active);   % not the default order: a read per group of signals
lnFirst = lnOn && effOrder(1) == "LineNoise";   % taken over the whole read, before anything else
isIca = ismember(ampTypes, icaTypes);
isRef = ismember(ampTypes, refTypes);
if generic
    passes = orderPasses(ampTypes, effOrder, lnOn, isIca, isRef);
    opts.denoiseOrder = strjoin(effOrder, ">");   % only then: the options of a run in the default order are as they were
else
    secondRead = icaActive && any(isRef & ~isIca);
    passes = struct('types', {ampTypes(~isIca & ~isRef), ampTypes(isIca & ~isRef), ampTypes(isIca & isRef), ...
        ampTypes(~isIca & isRef)}, 'ica', {false, true, true, false}, 'referenced', {false, false, true, true}, ...
        'read', {1, 1, 1, 1 + secondRead}, 'steps', {strings(1, 0)});
    passes = passes(arrayfun(@(p) ~isempty(p.types), passes));
end
if isempty(passes)
    passes = struct('types', strings(1, 0), 'ica', false, 'referenced', false, 'read', 1, ...
        'steps', {strings(1, 0)});   % AUX only: the periods are still erased
end
nReads = max([passes.read]);
refReads = unique([passes([passes.referenced]).read]);   % the reads with a referenced pass (one each at most)
nLocal = 0;
if localOn; nLocal = numel(obj.LocalReferenceMap); end
nIca = 0;
if icaActive; nIca = numel(obj.ICARemove); end

% The memory the whole recording and the working copies need, before the
% long read rather than after it.
checkMemory(obj, opts, has, refMode, passes, readKeep, nKept, memoryLimit, nLocal, nIca, csdPoints);

% Progress steps: one per file read (per read), then one per processing stage.
nRead  = obj.NumFiles;
nProc  = numel(passes) * ~isempty(artifacts) + has.LFP + lfpFilter + has.MUA + has.SPIKE + ~isempty(opts.badChannels) ...
    + ~isempty(opts.channelRemap) + 1 ...   % +1 = digital events
    + (autoBad && referenced) ...           % bad channels found before the reference
    + has.CSD * (1 + csdFilter + 2);        % the CSD: its potentials resampled, filtered; the estimator, then its application
if generic   % each pass's steps on its own read
    nProc = nProc + sum(arrayfun(@(p) lnOn + any(p.steps == "ICA") ...
        + any(p.steps == "Reference") * ((refMode ~= "none") + localOn), passes));
else
    nProc = nProc + numel(refReads) * ((refMode ~= "none") + localOn) ...   % the references, per read that takes them
        + nReads * lnOn ...    % mains removal (each read)
        + 2 * icaActive;       % ICA: the removed components' time courses, then the kept columns cleaned
end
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
[fillW, fillSkip] = fillEdges(origFs, EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).PadMs);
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
checkChannelRemap(obj, opts.channelRemap, nCol);   % the count may not have been known before the read

% --- mains interference, before ICA, the reference and every signal (when
% it comes first of the steps taken; else at its place, orderPasses) ---
lineInfo = struct('Enabled', false);
if lnFirst
    nDone = reportProgress(progressFcn, nDone, nSteps, ...
        sprintf('Removing %g Hz line noise (harmonics %s)', opts.lineNoise.Hz, mat2str(opts.lineNoise.Harmonics)));
    [AMPSIG, lnInfo] = removeLineNoise(AMPSIG, 'Fs', origFs, 'Exclude', runs, lineArgs{:});   % in place
    lineInfo = lineNoiseInfo(lnInfo);
    clear lnInfo
end

k = blockColumns(nCol);

% --- the bad channels the Signals step lists are out of the reference ---
% Interpolated, so replaced in the output, they must not feed the reference
% either. The automatic detection is made on the LFP, so with a reference it
% runs first, on the LFP as recorded (the periods erased; before ICA too,
% and after the line noise only when that comes first), before the
% reference is taken; the LFP is kept when it is a signal taken so.
lfpDone = single([]);
badRequested = ~isempty(opts.badChannels);   % a list, or the threshold of the automatic detection
if autoBad && referenced
    nDone = reportProgress(progressFcn, nDone, nSteps, 'Detecting bad channels from the LFP, before the reference');
    lfpDone = lfpColumns(AMPSIG, keep, runs, fillW, fillSkip, rates.LFP, opts, lfpFilter, k);
    opts.badChannels = autoBadColumns(lfpDone, abs(opts.badChannels), nCol);
    autoBad = false;   % found
    if any(refTypes == "LFP") || any(icaTypes == "LFP") || (lnOn && ~lnFirst)
        lfpDone = single([]);   % that LFP is not the one taken: derived below
    end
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
% subtracted later from the signals that take it. When the read's
% referenced pass takes ICA (C) the last two are taken over the ICA-cleaned
% channels.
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
setup = struct('progressFcn', [], 'nSteps', nSteps, 'M', [], 'refMode', refMode, ...
    'sigBad', sigBad, 'refChannels', ref.channels, ...
    'keep', keep, 'keepSubset', readAll && ~isempty(opts.keepAmpChannels), 'refPass', [], 'ica', [], 'again', false);
setup.progressFcn = progressFcn;
setup.M = M;
ica = [];
if icaActive
    ica = icaParts(icaState, obj.ICARemove, nAll, obj.Name, obj.icaTaper(icaState));
    clear icaState
    if ~generic   % in another order each pass takes ICA itself (applySteps)
        nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
            'ICA: the time courses of %d removed component(s) over %d fitted channel(s), for %s', ...
            nIca, numel(ica.channels), strjoin(icaTypes, ", ")));
        ica.SR = icaSources(AMPSIG, ica.channels, ica.UR);
    end
end
if generic   % each pass takes its steps over its read's every channel, then picks the kept ones (applySteps)
    loc = struct('LR', [], 'refOf', zeros(1, 0));   % the default order's, unused here
    R = [];
    stepArgs = struct('Fs', origFs, 'runs', runs, 'lineArgs', {lineArgs}, 'lineNoise', opts.lineNoise, ...
        'ica', {ica}, 'M', {M}, 'refMode', refMode, 'refChannels', ref.channels, 'sigBad', sigBad, ...
        'progressFcn', {progressFcn}, 'nSteps', nSteps);
else
    [AMPSIG, loc, R, nDone] = referenceSetup(obj, AMPSIG, setupFor(setup, passes, 1, ica), nDone);
end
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
POT   = single([]);   % the CSD's potentials, until the CSD is estimated from them
CSD   = single([]);

% --- per pass: ICA and the reference (the passes that take them, in place),
% erase the artifact periods, then filter / resample a block of channels at
% a time (blockColumns) into single outputs, filtering in double. AMPSIG is
% freed after its last use (the spike band at the original rate takes over
% its memory in a read's last pass, so it comes after every other signal of
% the pass) ---
% The erase is in place, run by run: a line across each period between the
% 1 ms levels on either side, so no signal carries an artifact or its filter
% ringing. A line depends only on the samples outside the periods, which an
% earlier pass's fill leaves as they were, so each pass's fill is its own
% (see the invariants above the passes).
curRead = 1;
cleaned = false;   % ICA applied to AMPSIG (in this read)
for p = 1:numel(passes)
    types = passes(p).types;
    last = p == numel(passes) || passes(p + 1).read ~= passes(p).read;   % the read's last use of AMPSIG
    if passes(p).read ~= curRead
        % The second read (D next to a signal that takes ICA): the recording
        % as stored again, the line noise removed again, and the references
        % taken over it as without ICA. In another order than the default,
        % each pass's own read, its steps taken below.
        curRead = passes(p).read;
        AMPSIG = []; %#ok<NASGU> the first read's freed before the next (the spike band may still hold it)
        why = strjoin(types, ", ") + " (the reference without ICA)";
        if generic
            why = strjoin(types, ", ") + " (" + stateText(passes(p)) + ")";
        end
        [AMPSIG, nDone] = readAgain(obj, opts, progressFcn, nDone, nSteps, nRead, [nSamp nAll], why, curRead);
        if lnFirst
            nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
                'Removing %g Hz line noise (harmonics %s) from %s', ...
                opts.lineNoise.Hz, mat2str(opts.lineNoise.Harmonics), readName(curRead)));
            AMPSIG = removeLineNoise(AMPSIG, 'Fs', origFs, 'Exclude', runs, lineArgs{:});   % in place
        end
        if ~generic
            [AMPSIG, loc, R, nDone] = referenceSetup(obj, AMPSIG, setupFor(setup, passes, curRead, []), nDone);
        end
        cleaned = false;
    end
    if generic
        % The pass's steps after the line noise taken first (lnFirst), in
        % their order, over every channel of its read; then the kept columns.
        steps = passes(p).steps;
        if lnFirst; steps = steps(2:end); end
        [AMPSIG, nDone, lnInfo] = applySteps(obj, AMPSIG, steps, stepArgs, types, nDone);
        if ~isempty(lnInfo) && ~lineInfo.Enabled
            lineInfo = lineNoiseInfo(lnInfo);
        end
        clear lnInfo
        if setup.keepSubset
            AMPSIG = AMPSIG(:, keep);
        end
    end
    if passes(p).ica && ~cleaned && ~generic
        % ICA in place: each kept column on a fitted channel minus the removed
        % components' share, x - S_R * AR(row, :)' (icaClean), the others as
        % they are. S_R is not needed after it: the reference trace and the
        % local reference's columns of this read were cleaned from it in
        % referenceSetup.
        nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
            'ICA: %d component(s) removed from %d of %d column(s), for %s', ...
            nIca, nnz(ica.rowOf(keep) > 0), nCol, strjoin(icaTypes, ", ")));
        AMPSIG = icaClean(AMPSIG, keep, ica, ':');   % in place
        ica.SR = [];
        cleaned = true;
    end
    if passes(p).referenced && ~generic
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
                "LFP: " + describeBandFilter(opts, "LFP"));
            if ~lfpReady
                LFP = filterBand(LFP, opts, "LFP");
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
    if any(types == "CSD")
        % The CSD's potentials, derived as an LFP with the CSD's own rate and
        % filters; the LFP itself (shared, not copied) when it was derived
        % alike in this pass.
        nDone = reportProgress(progressFcn, nDone, nSteps, ...
            sprintf('CSD: its potentials resampled to %g Hz', opts.CSD_Fs));
        asLFP = any(types == "LFP") && sameBand(opts, rates, "LFP", "CSD");
        if asLFP
            POT = LFP;
        else
            POT = resampleColumns(AMPSIG, rates.CSD, k);
        end
        if csdFilter
            nDone = reportProgress(progressFcn, nDone, nSteps, ...
                "CSD potentials: " + describeBandFilter(opts, "CSD"));
            if ~asLFP
                POT = filterBand(POT, opts, "CSD");
            end
        end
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
layout = [];
if badRequested || has.CSD
    layout = obj.channelLayout(ProbeFile=opts.probeFile);   % the bad channels' geometry, the CSD's columns
end
if badRequested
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
    if ~isempty(opts.badChannels) && ~isempty(ampTypes)   % not for AUX alone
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

% --- the CSD: its estimator over the kept columns' places on the probe,
% applied to the whole session (before the remap, which it does not take) ---
csdE = [];
csdError = [];
if has.CSD
    % The bad columns (the list, the automatic detection, the exclusions to
    % interpolate) are interpolated in the other signals, which would wreck
    % a second spatial derivative: the estimator leaves them out as inputs
    % (their sites stay points). The potentials themselves are not filled.
    chan = csdChannelTable(layout, keep, labels);
    chan.bad = ismember((1:nCol).', opts.badChannels(opts.badChannels > 0));
    nDone = reportProgress(progressFcn, nDone, nSteps, sprintf( ...
        'CSD: the estimator (%s, %s layout, grid "%s") over the probe''s columns', ...
        opts.csd.Method, opts.csd.Layout, opts.csd.Grid));
    try
        sampleArgs = {};
        if opts.csd.Method == "kcsd" && any(opts.csd.KSelect == ["cv" "lcurve"])
            sampleArgs = {'Sample', csdSample(POT, artifacts, rates.CSD.Fs, opts.csd.KSampleN)};
        end
        csdE = csdEstimator(chan, opts.csd, sampleArgs{:});
        if ~isempty(csdE.columns)
            CSD = csdApply(csdE, POT);
        end
    catch ME
        if nargout < 4; rethrow(ME); end   % the caller takes it as the fourth output
        csdError = ME;
        csdE = [];
    end
    nDone = reportProgress(progressFcn, nDone, nSteps, ...
        sprintf('CSD: applied to the whole session (%d point(s))', size(CSD, 2)));
    if isempty(csdError) && isempty(csdE.columns)
        warnNoCSD(obj, "no shank of the probe has a column of 3 or more of the kept channels with positions");
    end
    if ~isempty(csdError) || isempty(csdE.columns)
        has.CSD = false;
        CSD = single([]);
    end
    clear chan sampleArgs
end
POT = []; %#ok<NASGU> freed: the potentials are not kept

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

Y = struct('LFP', LFP, 'MUA', MUA, 'SPIKE', SPIKE, 'AUX', AUXSIG, 'CSD', CSD);
clear LFP MUA SPIKE AUXSIG CSD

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
if generic   % only then: the files of a run in the default order are as they were
    info.denoiseOrder = opts.denoiseOrder;   % the order the steps were taken in
end
if has.LFP
    info.LFP.Fs       = opts.LFP_Fs;
    info.LFP.bpLoHi   = opts.LFP_bpLoHi;
    info.LFP.NotchHz  = opts.LFP_NotchHz;
    info.LFP.NotchBW  = opts.LFP_NotchBW;
    info.LFP.filter   = describeBandFilter(opts, "LFP");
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
if has.CSD   % its potentials, as info.LFP; the estimator's fields below
    info.CSD.Fs       = opts.CSD_Fs;
    info.CSD.bpLoHi   = opts.CSD_bpLoHi;
    info.CSD.NotchHz  = opts.CSD_NotchHz;
    info.CSD.NotchBW  = opts.CSD_NotchBW;
    info.CSD.filter   = describeBandFilter(opts, "CSD");
    info.CSD.nSamples = size(Y.CSD, 1);
end
refText = refMode;   % the reference each signal carries: the local one first ("local", "local+car", ...)
if localOn && refMode == "none"
    refText = "local";
elseif localOn
    refText = "local+" + refMode;
end
for s = ampTypes   % the reference each signal carries (also in its own file)
    if ~isfield(info, s); continue; end   % a CSD the probe gave no column
    info.(s).reference = "none";
    if any(refTypes == s); info.(s).reference = refText; end
    if icaActive; info.(s).ica = any(icaTypes == s); end   % whether it took the ICA projection
end
if has.CSD   % the estimator (method, labels, points, columns with their W, ...)
    for f = string(fieldnames(csdE)).'
        info.CSD.(f) = csdE.(f);
    end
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


function checkChannelRemap(obj, remap, nCol)
%checkChannelRemap  Error when channelRemap lists a column past the NCOL kept
%   (NaN: not known yet), before anything is derived.
if isfinite(nCol) && any(remap > nCol)
    error('EphysDataset:deriveSignals:ChannelRemap', ...
        ['channelRemap lists column %d but %d channel(s) of %s are kept. channelRemap ' ...
         'indexes the kept channels (after keepAmpChannels; bad or excluded channels that ' ...
         'were dropped are not among them), not the recording channels.'], ...
        max(remap), nCol, obj.Name);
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


function R = referenceRows(obj, X, exclude, loc, ica)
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
    R(r) = obj.referenceTrace(Xb, Exclude=exclude);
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
%   through every filter, ICA and the reference.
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
%   "ICA, referenced" or "referenced"; in another order than the default,
%   its steps in their order ("ICA, then line noise removed, then
%   referenced").
if ~isempty(p.steps)
    words = ["line noise removed" "ICA" "referenced"];   % as EphysDataset.DenoiseSteps
    [~, at] = ismember(p.steps, EphysDataset.DenoiseSteps);
    t = strjoin(words(at), ", then ");
    return
end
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


function passes = orderPasses(ampTypes, order, lnOn, isIca, isRef)
%orderPasses  The passes in another order than the default: the signals
%   AMPTYPES grouped by the steps each takes (the line noise all of them
%   while LNON, ICA those of ISICA, the reference those of ISREF), those
%   steps in ORDER (the order of the steps this run takes), each group a
%   read of its own (read 1 the first group, in AMPTYPES' order: the LFP's
%   when it is derived). ica and referenced say whether the group takes
%   them; steps is the group's chain ("as recorded": none).
passes = struct('types', {}, 'ica', {}, 'referenced', {}, 'read', {}, 'steps', {});
keys = strings(1, 0);
for j = 1:numel(ampTypes)
    takes = EphysDataset.DenoiseSteps([lnOn, isIca(j), isRef(j)]);
    steps = order(ismember(order, takes));
    key = strjoin(steps, ">");
    g = find(keys == key, 1);
    if isempty(g)
        keys(end + 1) = key; %#ok<AGROW> at most four signals
        g = numel(keys);
        passes(g) = struct('types', strings(1, 0), 'ica', isIca(j), 'referenced', isRef(j), ...
            'read', g, 'steps', steps);
    end
    passes(g).types(end + 1) = ampTypes(j);
end
end


function [X, nDone, lnInfo] = applySteps(obj, X, steps, a, types, nDone)
%applySteps  The denoising steps STEPS taken in place over every channel of
%   the read X, one after another in their order (another order than the
%   default: see Order), for the signals TYPES. A (deriveSignals'): Fs,
%   runs (the artifact periods' rows, left out of the line noise's fits),
%   lineArgs, lineNoise, ica (icaParts; its SR made here, for this read),
%   M (the local reference map, [] while it is off), refMode, refChannels,
%   sigBad (left out of the common reference), progressFcn, nSteps. Each
%   step as the reads take it (applyDenoise): the line noise over the
%   whole read (removeLineNoise); ICA, the removed components' share taken
%   from every fitted channel (icaSources, icaClean); the reference, each
%   group's local reference channel subtracted (localColumns,
%   subtractLocal), then the common reference over the channels it is
%   taken over (referenceRows, subtractRows). LNINFO: removeLineNoise's
%   INFO when it ran, else [].
lnInfo = [];
for s = steps
    switch s
        case "LineNoise"
            nDone = reportProgress(a.progressFcn, nDone, a.nSteps, sprintf( ...
                'Removing %g Hz line noise (harmonics %s), for %s', ...
                a.lineNoise.Hz, mat2str(a.lineNoise.Harmonics), strjoin(types, ", ")));
            [X, lnInfo] = removeLineNoise(X, 'Fs', a.Fs, 'Exclude', a.runs, a.lineArgs{:});   % in place
        case "ICA"
            nDone = reportProgress(a.progressFcn, nDone, a.nSteps, sprintf( ...
                'ICA: %d component(s) removed from %d fitted channel(s), for %s', ...
                size(a.ica.UR, 1), numel(a.ica.channels), strjoin(types, ", ")));
            a.ica.SR = icaSources(X, a.ica.channels, a.ica.UR);
            X = icaClean(X, 1:size(X, 2), a.ica, ':');   % in place
            a.ica.SR = [];
        case "Reference"
            if ~isempty(a.M)
                nDone = reportProgress(a.progressFcn, nDone, a.nSteps, sprintf( ...
                    'Local reference: %d reference channel(s) subtracted from their groups, for %s', ...
                    numel(a.M), strjoin(types, ", ")));
                loc = localColumns(obj, X, a.M);
                X = subtractLocal(X, loc);   % in place
                clear loc
            end
            if a.refMode ~= "none"
                nDone = reportProgress(a.progressFcn, nDone, a.nSteps, sprintf( ...
                    'Common %s reference over %d channel(s), for %s', ...
                    upper(a.refMode), numel(a.refChannels), strjoin(types, ", ")));
                R = referenceRows(obj, X, a.sigBad, struct('LR', [], 'refOf', zeros(1, 0)), []);
                X = subtractRows(X, R);      % in place
            end
    end
end
end


function [X, nDone] = readAgain(obj, opts, progressFcn, nDone, nSteps, nRead, sz, why, rd)
%readAgain  Read RD of the recording (2 or more): every amplifier channel,
%   single, as stored, the progress naming WHY (the signals it is for); an
%   error (EphysDataset:deriveSignals:SecondRead) when it is not SZ, the
%   size of the first.
nDone0 = nDone;
readCb = [];
if ~isempty(progressFcn)
    readCb = @(i, n, name) progressFcn(nDone0 + i - 1, nSteps, sprintf( ...
        'Reading file %d/%d again, for %s: %s', i, n, why, name));
end
data = obj.readData(KeepChannels=[], Precision="single", ...
    LabelField=opts.labelField, LineNames=opts.lineNames, IncludeAux=false, ProgressFcn=readCb);
nDone = nDone + nRead;
X = data.amplifier;
checkFinite(obj, X, data.channelNames);
clear data
if ~isequal(size(X), sz)
    error('EphysDataset:deriveSignals:SecondRead', ...
        ['%s: %s of the recording gave %d samples x %d channel(s), the first %d x %d; ' ...
         'did the files change during the run?'], obj.Name, readName(rd), size(X, 1), size(X, 2), sz(1), sz(2));
end
end


function t = readName(rd)
%readName  "the second read", "the third read" or "read 5", for the messages.
names = ["the second read" "the third read" "the fourth read"];
if rd >= 2 && rd <= 4
    t = char(names(rd - 1));
else
    t = sprintf('read %d', rd);
end
end


function s = lineNoiseInfo(lnInfo)
%lineNoiseInfo  INFO.lineNoise from removeLineNoise's INFO: its settings as
%   run, with the median frequency and SNR it found.
s = struct('Enabled', true, 'LineHz', lnInfo.LineHz, 'Harmonics', lnInfo.Harmonics, ...
    'WindowSec', lnInfo.WindowSec, 'MaxDeviationHz', lnInfo.MaxDeviationHz, 'Tracking', lnInfo.Tracking, ...
    'Gate', lnInfo.Gate, 'MinSNR', lnInfo.MinSNR, ...
    'medianFrequencyHz', median(lnInfo.frequency, 'all', 'omitnan'), ...
    'medianSNRdB', median(lnInfo.snr, 'all', 'omitnan'));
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


function [X, loc, R, nDone] = referenceSetup(obj, X, s, nDone)
%referenceSetup  What one read's referenced pass needs of the whole
%   recording, then the kept columns. X: the read (every channel it read,
%   the line noise removed, nothing else changed). S: deriveSignals'
%   settings (setupFor): refPass, the read's referenced pass (empty: no
%   reference is taken), ica (icaParts with S_R when that pass takes ICA,
%   [] otherwise), M (the local reference map, [] while it is off),
%   refMode, sigBad, refChannels, keep and keepSubset (pick X(:, keep)),
%   progressFcn, nSteps, again (the second read, for the progress).
%   Returns the kept columns of X, the local reference LOC (localColumns,
%   refOf mapped to the kept columns; LR empty for none) and the common
%   reference R ([] for none).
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
loc = struct('LR', [], 'refOf', zeros(1, 0));
R = [];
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
        nDone = reportProgress(s.progressFcn, nDone, s.nSteps, sprintf( ...
            'Common %s reference over %d channel(s), for %s%s', ...
            upper(s.refMode), numel(s.refChannels), strjoin(p.types, ", "), how));
        R = referenceRows(obj, X, s.sigBad, loc, s.ica);
    end
end
if s.keepSubset
    X = X(:, s.keep);
end
if ~isempty(loc.LR)
    loc.refOf = loc.refOf(s.keep);   % the local reference column of each kept column
end
end


function ica = icaParts(st, remove, nAll, name, taper)
%icaParts  What deriveSignals takes of the ICA projection: the fitted
%   recording channels (st.channels, ascending), UR = U(remove, :) [r x
%   nGood] and AR = A(:, remove) [nGood x r] from icaProjection, in double
%   (AR tapered by TAPER, the dataset's icaTaper, as applyICA takes it),
%   rowOf ([1 x nAll]: the row of AR of each recording channel, 0 for one
%   not fitted) and SR, the removed components' time courses, filled later
%   (icaSources; [] until then).
[~, UR, AR] = icaProjection(st, remove, TaperUm=taper.um, Positions=taper.xy);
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
    [msg, field] = EphysDataset.lineNoiseProblem(out);   % the values in range, before the long read
    if msg ~= ""
        error('EphysDataset:deriveSignals:lineNoise', 'lineNoise.%s: %s', field, msg);
    end
    args = {'LineHz', out.Hz, 'Harmonics', out.Harmonics};
    for f = ["WindowSec" "MaxDeviationHz" "Tracking" "SmoothWindows" "PerChannel" "Gate" "MinSNR"]
        if isfield(out, f)
            args = [args, {char(f), out.(f)}]; %#ok<AGROW>
        end
    end
end
ln = out;
end


function checkMemory(obj, opts, has, refMode, passes, readKeep, nKept, limit, nLocal, nIca, csdPoints)
%checkMemory  Error when the recording and the working copies would not fit.
%   The peak of the three phases is estimated from the header before the
%   read: the read (the single-precision recording, twice for a reader that
%   joins its files' cells), the reference (the recording, the kept columns
%   copied out of it and the reference trace) and the passes (the kept
%   columns, the derived signals, one block of columns in double with its
%   working copies), and the NLOCAL columns of the local reference's channels. With
%   NICA components removed by ICA, their time courses ([nSamples x NICA]
%   double, held from the read to the ICA pass) count in the last two; a
%   second read (a pass with read 2) holds the signals derived from the
%   first (a spike band made in place included) while it reads, takes its
%   references and runs its pass. The CSD counts as its potentials (an LFP
%   at CSD_Fs) and its CSDPOINTS points at that rate (NaN: one per kept
%   column), with the derived signals. It is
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
% last pass of its read.
sp = find(arrayfun(@(p) any(p.types == "SPIKE"), passes), 1);
spikeCopy = ~isempty(sp) && sp < numel(passes) && passes(sp + 1).read == passes(sp).read;
amp = 4 * S * nCol;                                   % the kept columns
outputs = 0;
if has.LFP;   outputs = outputs + amp * rates.LFP.Fs / Fs;   end
if has.MUA;   outputs = outputs + amp * rates.MUA.Fs / Fs;   end
if has.CSD   % its potentials, then the CSD's points at the same rate
    if ~isfinite(csdPoints); csdPoints = nCol; end
    outputs = outputs + (amp + 4 * S * csdPoints) * rates.CSD.Fs / Fs;
end
if has.SPIKE
    if rates.SPIKE.p ~= rates.SPIKE.q
        outputs = outputs + amp * rates.SPIKE.Fs / Fs;
    elseif spikeCopy
        outputs = outputs + amp;                       % a copy: the next pass needs the data
    end
end
block = 3 * 8 * S * blockColumns(nCol);                % double working copies of one block
passPeak = amp + outputs + block + 4 * S * ((refMode ~= "none") + nLocal) + sr;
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
    lfp = filterBand(lfp, opts, "LFP");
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


function checkBandOrder(opts, p)
%checkBandOrder  <P>_bpLoHi ("LFP", or "CSD": its potentials) is [low high]
%   with a finite low below high.
lohi = opts.(p + "_bpLoHi");
if ~isfinite(lohi(1)) || lohi(1) >= lohi(2)
    error(char("EphysDataset:deriveSignals:" + p + "_bpLoHiOrder"), ...
        ['%s_bpLoHi must be [low high] with a finite low < high ' ...
         '(low = 0: no high-pass, high = Inf: no low-pass).'], p);
end
end


function tf = hasBandFilter(opts, p)
%hasBandFilter  Whether the band limits or notches of P ("LFP" | "CSD") filter at all.
lohi = opts.(p + "_bpLoHi");
tf = lohi(1) > 0 || isfinite(lohi(2)) || ~isempty(opts.(p + "_NotchHz"));
end


function tf = sameBand(opts, rates, a, b)
%sameBand  Whether signals A and B ("LFP", "CSD") are derived alike from the
%   same data: the same RESAMPLE factors and the same filters.
tf = rates.(a).p == rates.(b).p && rates.(a).q == rates.(b).q ...
    && isequal(opts.(a + "_bpLoHi"), opts.(b + "_bpLoHi")) ...
    && isequal(opts.(a + "_NotchHz"), opts.(b + "_NotchHz")) ...
    && (isempty(opts.(a + "_NotchHz")) || opts.(a + "_NotchBW") == opts.(b + "_NotchBW"));
end


function validateBandFilter(opts, p, fs)
%validateBandFilter  Check the filter edges of P ("LFP", or "CSD": its
%   potentials) against FS/2, the Nyquist rate of the resampled signal they
%   are designed and applied at.
nyq = fs / 2;
lo = opts.(p + "_bpLoHi")(1);
hi = opts.(p + "_bpLoHi")(2);
if lo >= nyq
    error(char("EphysDataset:deriveSignals:" + p + "_bpNyquist"), ...
        '%s_bpLoHi low edge (%g Hz) must be below %s_Fs/2 (%g Hz).', p, lo, p, nyq);
end
if isfinite(hi) && hi >= nyq
    error(char("EphysDataset:deriveSignals:" + p + "_bpNyquist"), ...
        ['%s_bpLoHi high edge (%g Hz) must be below %s_Fs/2 (%g Hz); ' ...
         'use Inf for no low-pass.'], p, hi, p, nyq);
end
bw = opts.(p + "_NotchBW");
for f = opts.(p + "_NotchHz")
    if f - bw/2 <= 0 || f + bw/2 >= nyq
        error(char("EphysDataset:deriveSignals:" + p + "_Notch"), ...
            ['%s notch %g Hz with width %g Hz spans [%g %g] Hz, which must lie ' ...
             'inside (0, %s_Fs/2 = %g Hz).'], p, f, bw, f - bw/2, f + bw/2, p, nyq);
    end
end
end


function s = describeBandFilter(opts, p)
%describeBandFilter  One-line text description of the filters of P ("LFP",
%   or "CSD": its potentials) requested.
lo = opts.(p + "_bpLoHi")(1);
hi = opts.(p + "_bpLoHi")(2);
parts = strings(1, 0);
if lo > 0 && isfinite(hi)
    parts(end+1) = sprintf("bandpass [%g %g] Hz (butter order 4)", lo, hi);
elseif lo > 0
    parts(end+1) = sprintf("high-pass %g Hz (butter order 4)", lo);
elseif isfinite(hi)
    parts(end+1) = sprintf("low-pass %g Hz (butter order 4)", hi);
end
if ~isempty(opts.(p + "_NotchHz"))
    parts(end+1) = sprintf("notch %s Hz, width %g Hz (butter order 2 band-stop)", ...
        strjoin(compose("%g", opts.(p + "_NotchHz")), "/"), opts.(p + "_NotchBW"));
end
if isempty(parts)
    s = "none (resample anti-aliasing only)";
else
    s = "zero-phase (filtfilt) at " + sprintf("%g", opts.(p + "_Fs")) + " Hz: " ...
        + strjoin(parts, "; ");
end
end


function X = filterBand(X, opts, p)
%filterBand  Apply the requested band-limit and notch filters of P ("LFP",
%   or "CSD": its potentials) at <P>_Fs.
%   Each filter is a Butterworth design converted to second-order sections
%   (numerically stable for cut-offs that are small relative to the rate) and
%   applied with FILTFILT. Channels are filtered one at a time in double
%   precision and stored back in X's class, bounding the extra memory to one
%   double-precision channel.
nyq = opts.(p + "_Fs") / 2;
lo = opts.(p + "_bpLoHi")(1);
hi = opts.(p + "_bpLoHi")(2);
filt = struct('sos', {}, 'g', {});
if lo > 0 && isfinite(hi)
    filt(end+1) = butterSOS(4, [lo hi] / nyq, 'bandpass');
elseif lo > 0
    filt(end+1) = butterSOS(4, lo / nyq, 'high');
elseif isfinite(hi)
    filt(end+1) = butterSOS(4, hi / nyq, 'low');
end
bw = opts.(p + "_NotchBW");
for f = opts.(p + "_NotchHz")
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
    validateBandFilter(opts, "LFP", rates.LFP.Fs);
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
if has.CSD   % its potentials, as the LFP
    rates.CSD = outputRate(opts.CSD_Fs, origFs);
    validateBandFilter(opts, "CSD", rates.CSD.Fs);
end
end


function warnNoCSD(obj, why)
%warnNoCSD  The dataset gets no CSD (EphysDataset:deriveSignals:NoCSD), WHY in words.
warning('EphysDataset:deriveSignals:NoCSD', '%s has no column for the CSD (%s); CSD is not written.', ...
    obj.Name, why);
end


function n = csdPointCount(C, o)
%csdPointCount  About how many points the CSD of columns C (laminarColumns)
%   has with options O (csdOptions): a site each on grid "sites"; on grid
%   "step" every StepUm (5 um up to the column's spacing) down the column,
%   past its ends by KExtMm for kCSD, across x too for a 2-D layout. For the
%   memory estimate only.
n = 0;
for c = reshape(C, 1, [])
    if o.Grid ~= "step"
        n = n + numel(c.rows);
        continue
    end
    h = 1000 * c.h_mm;
    if ~(isfinite(h) && h > 0); h = o.StepUm; end
    st = min(max(o.StepUm, 5), h);
    ext = 0;
    if o.Method == "kcsd"; ext = 1000 * o.KExtMm; end
    nz = floor((1000 * max(c.depth_mm) + 2 * ext) / st) + 1;
    nx = 1;
    if o.Layout == "2d"
        nx = floor((max(c.pos_mm(:, 1)) * 1000 + 2 * ext) / st) + 1;
    end
    n = n + nz * nx;
end
end


function T = csdChannelTable(layout, keep, labels)
%csdChannelTable  csdEstimator's channel table: a row per kept column, its
%   recording channel (KEEP), label (LABELS, before the remap) and place on
%   the probe (LAYOUT, channelLayout: x, y in um, shank; NaN off the probe).
nCol = numel(keep);
x = NaN(nCol, 1);
y = NaN(nCol, 1);
shank = NaN(nCol, 1);
on = keep(:) <= numel(layout.x);
x(on) = layout.x(keep(on));
y(on) = layout.y(keep(on));
shank(on) = layout.shank(keep(on));
T = table(double(keep(:)), string(labels(:)), x, y, shank, ...
    'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
end


function X = csdSample(POT, artifacts, fs, n)
%csdSample  N rows of the potentials POT (at FS), evenly spread over the
%   session outside the artifact periods (EphysDataset.intervalRows), as
%   double: the sample kCSD chooses R and lambda on. All of them when fewer.
nRows = size(POT, 1);
keepRow = true(nRows, 1);
rows = EphysDataset.intervalRows(artifacts, fs, nRows);
for r = 1:size(rows, 1)
    keepRow(rows(r, 1):rows(r, 2)) = false;
end
avail = find(keepRow);
if numel(avail) > n
    avail = avail(unique(round(linspace(1, numel(avail), n))));
end
X = double(POT(avail, :));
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
