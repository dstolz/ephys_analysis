classdef EphysDataset < handle
    % EphysDataset  One recording folder -> processing, sorting and exports.
    %   An EphysDataset represents a single recording. All raw-data access goes
    %   through an EphysReader chosen for the folder (see Reader): IntanReader
    %   for the Intan RHX layouts, BinaryReader for the universal recording.json
    %   + flat binary format, OpenEphysReader for Open Ephys GUI sessions
    %   (Binary, Open Ephys and NWB formats), TDTReader for TDT Synapse
    %   blocks, or any registered reader, so
    %   nothing above this class depends on the acquisition system.
    %   It discovers the files, gathers header metadata cheaply (without reading
    %   amplifier data), reads/filters/screens the data, streams a Kilosort4 .bin
    %   file to disk, and spawns Kilosort4 - identically across formats, because
    %   all data access goes through the format-agnostic streamPlan/readChunkUV
    %   primitives.
    %
    %   Digital lines: readers key their events by each line's native name
    %   (DIGITAL-IN-04, TTL4); readData and digitalEvents rename them by
    %   TrialConfig.LabelField ("custom" | "native") and TrialConfig.LineNames
    %   ("native=name" entries, e.g. "TTL4=InTrial"), see relabelEvents.
    %
    %   Existing helpers are reused, never forked:
    %     read_Intan_RHD2000_file_modified  traditional reader (via readChunkUV)
    %     matrix2kilosort                   in-memory .bin writer (matrixToBin)
    %
    %   Construction
    %   ------------
    %     ds = EphysDataset(folder)                       % auto-refresh metadata
    %     ds = EphysDataset(folder, AutoMetadata=false)   % inventory the folder only; metadata later
    %     ds = EphysDataset(folder, ProbeFile=..., PythonExe=..., OutputDir=...)
    %
    %   Typical workflow
    %   ----------------
    %     ds = EphysDataset("D:\rec\subj1_day1");
    %     T  = ds.PerFile;                 % per-file header summary
    %     ds.ProbeFile = "probe.json";
    %     ds.PythonExe = "C:\miniconda3\python.exe";
    %     res = ds.runKilosort();          % toBin, then Kilosort4
    %
    %   Derived signals (the intan2matlab conversion, any layout)
    %   ---------------------------------------------------------
    %     [Y, ev, info] = ds.deriveSignals(dataTypeOut=["LFP" "MUA"]);
    %     out = ds.toMat(File="D:\out\subj1.mat", ...
    %                    SignalOptions=struct('dataTypeOut', "LFP"));
    %     % the current source density along the probe's columns (iCSD spline)
    %     [Y, ~, info] = ds.deriveSignals(dataTypeOut="CSD", csd=struct('Method', "spline"));
    %
    %   Neurodata Without Borders
    %   -------------------------
    %     out = ds.exportNWB(PythonExe=..., Metadata=struct('Species', "Mus musculus"));   % <Name>.nwb
    %
    %
    %   Processed files, loaded on demand
    %   ---------------------------------
    %     out = ds.outputs();              % DatasetOutputs: finds every output
    %     S   = out.Extract;               % loads <Name>_extract.mat
    %
    %   See also EPHYSPROJECT, DATASETOUTPUTS, READ_INTAN_RHD2000_FILE_MODIFIED,
    %   MATRIX2KILOSORT, EXTRACT_TRIALS, INTAN2MATLAB.

    properties
        Folder   (1,1) string = ""      % recording folder
        Files    (1,:) string = string.empty(1,0)  % recording files (relative to Folder), from the reader
        Name     (1,1) string = ""      % dataset name (defaults to folder name)
    end

    properties (SetAccess = protected)
        % On-disk layout of the recording, from its reader (see
        % EphysDataset.detectFormat): Intan "traditional" | "one-file-per-signal"
        % | "one-file-per-channel", "binary" (recording.json), Open Ephys
        % "openephys-binary" | "openephys-legacy" | "openephys-nwb", or
        % "unknown" when no reader recognizes the folder. Recorded in the
        % manifest.
        RecordingFormat (1,1) string = "unknown"
    end

    properties (SetAccess = protected)
        % Header metadata (filled by refreshMetadata; no amplifier data read)
        Fs           (1,1) double = NaN          % amplifier sample rate (Hz)
        NumChannels  (1,1) double = NaN          % amplifier channel count
        ChannelNames (1,:) string = string.empty(1,0)  % custom channel names
        NativeNames  (1,:) string = string.empty(1,0)  % native (hardware) channel names
        ChannelNumbers (1,:) double = double.empty(1,0) % 0-based hardware numbers (units.channelNumber); probe chanMap values are .bin rows, matched to these when channels were disabled at acquisition (recordedProbe)
        DigInNames   (1,:) string = string.empty(1,0)  % digital-line custom names
        DigInNativeNames (1,:) string = string.empty(1,0) % digital-line native names (DIGITAL-IN-04, TTL4)
        Duration     (1,1) double = NaN          % total recording duration (s)
        AcqDate      datetime = NaT              % recording start
        NumFiles     (1,1) double = 0            % number of recording files / parts
        PerFile      struct = struct([])         % per-file (per-part) summary (struct array)
        Gaps         struct = struct('file', {}, 'row', {}, 'samples', {})   % jumps of the acquisition clock the rows hide (EphysReader.Gaps)
        DroppedChannels struct = struct('native', {}, 'name', {}, 'file', {}, 'row', {})   % channels the files do not all hold, left out (EphysReader.DroppedChannels)
        Stitch       struct = struct([])         % the recordings a stitched dataset joins, struct([]) for any other (EphysReader.Stitch, stitchRecordings)
    end

    properties
        % Configuration (also pushed down from EphysProject)
        ProbeFile (1,1) string = ""              % existing KS4 probe .json (validated, never generated)

        % The probe this dataset is laid out on while ProbeFile is "": the
        % probe of its subject's probe rule, else the pipeline config's
        % Probe.DefaultProbeFile (EphysPipeline.fallbackProbe), set by
        % EphysPipeline.applyConfigToDatasets ("" = none). Not saved in the
        % manifest (ProbeFile is the dataset's own). channelLayout reads it
        % when ProbeFile is "", and so does the ICA (its shanks, ICA.Groups
        % "shank"; its site positions, ICA.TaperUm). See probeLayout.
        DefaultProbeFile (1,1) string = ""

        % Amplifier channels to exclude from Kilosort4 sorting, as 1-based
        % indices into this recording's channels (matching the .bin row order
        % written by toBin, i.e. probe chanMap value + 1). May differ per
        % recording (bad/disconnected sites vary across sessions). Excluded
        % channels are still written to the .bin (n_chan_bin is unchanged); they
        % are simply dropped from the probe's chanMap/xc/yc/kcoords at run time
        % so Kilosort4 ignores them. The recording files and probe .json are never
        % modified. See runKilosort, parseChannelList, formatChannelList.
        ExcludeChannels (1,:) double = double.empty(1,0)

        % The user's tags on this dataset: a cellstr row, unique, sorted and
        % lowercase, {} when there are none. Metadata only: no step reads
        % them. TagSet holds every rule (what a tag is, at most TagSet.MaxTags
        % of them); set.Tags runs every assignment through TagSet.require, so
        % an invalid tag errors (TagSet:Invalid, TagSet:TooMany). Saved as
        % the manifest's top-level "tags" array and written beside the
        % dataset's metadata in the exports. Declared without a size on
        % purpose: (1,:) would turn the default {} into a 1x0 cell, and the
        % set always equals what TagSet.require returns, {} (0x0) when empty.
        Tags = {}

        % Channels left out of the common reference (ArtifactConfig.Reference
        % "car" / "cmr"), 1-based like ExcludeChannels, which are left out
        % too. The reference is still subtracted from them. Filled by
        % suggestReferenceExclude (the noise-floor rule of Ludwig et al.
        % 2009) or set by hand; saved in the manifest. See
        % ReferenceExcludeSource, referenceChannels.
        ReferenceExclude (1,:) double = double.empty(1,0)

        % Where ReferenceExclude came from: "" = never set (the first
        % referenced read suggests it, see prepareReference), "suggested" or
        % "manual".
        ReferenceExcludeSource (1,1) string {mustBeMember(ReferenceExcludeSource, ["" "suggested" "manual"])} = ""

        % The local reference (ArtifactConfig.LocalReference): a struct array,
        % one element per reference channel, with fields reference (the
        % 1-based recording channel subtracted) and channels (the recording
        % channels it is subtracted from, sorted). While LocalReference is on,
        % every referenced read subtracts, sample by sample, each group's
        % reference channel, as recorded, from the group's channels, before
        % the common reference (applyLocalReference). No channel is in two
        % groups. A reference channel in its own group is all zeros after
        % it, so it is left out of every step (localReferenceZeroed,
        % excludedChannels). Set on the Artifacts tab (Local reference...)
        % or by hand; saved in the manifest. See LocalReferenceProbe,
        % localReferenceProblems.
        LocalReferenceMap = struct('reference', {}, 'channels', {})   % set.LocalReferenceMap normalizes ([] = none)

        % The probe file LocalReferenceMap was drawn on ("" = none): a run
        % refuses a map drawn on another probe than the dataset's own.
        LocalReferenceProbe (1,1) string = ""

        % Bad channels, 1-based like ExcludeChannels: treated as if they
        % had not been recorded, left out of every step (excludedChannels):
        % the common reference, the ICA fit, artifact detection, spike
        % detection, the sorter's chanMap (they stay in the .bin) and the
        % signals, so the exports.
        % Filled by the noise-floor rule of the common reference
        % (suggestReferenceExclude, ReferenceBadLow / ReferenceBadHigh) or
        % set by hand; saved in the manifest. See BadChannelsSource,
        % prepareBadChannels.
        BadChannels (1,:) double = double.empty(1,0)

        % Where BadChannels came from: "" = never set (the first read with
        % ExcludeBadChannels on finds them, see prepareBadChannels),
        % "suggested" or "manual".
        BadChannelsSource (1,1) string {mustBeMember(BadChannelsSource, ["" "suggested" "manual"])} = ""

        % The ICA components removed from every read while
        % ArtifactConfig.ICA.Enabled is on (applyICA, before the local and
        % the common reference): the component numbers of the model
        % prepareICA fitted (ICAState), sorted, none = nothing removed.
        % Filled by icaSuggest (ICA.Selection "auto") or set by hand; saved
        % in the manifest. Numbers belong to one model: see ICAModelKey.
        ICARemove (1,:) double {mustBeInteger, mustBePositive} = double.empty(1,0)

        % Where ICARemove came from: "" = never chosen (a run stops on it
        % with ICA.Selection "manual", see icaProblems; "auto" suggests),
        % "suggested" or "manual".
        ICARemoveSource (1,1) string {mustBeMember(ICARemoveSource, ["" "suggested" "manual"])} = ""

        % The key of the model ICARemove was chosen on ("" = no choice). A
        % model with another key (fitted again: other settings, other
        % channels, the recording changed) voids the choice (prepareICA);
        % under ICA.Selection "auto" a voided choice made by hand keeps the
        % old key with ICARemove empty and ICARemoveSource "": it waits
        % for a person and is not replaced by a suggestion (icaProblems).
        ICAModelKey (1,1) string = ""

        PythonExe (1,1) string = ""              % python/conda exe path for KS4 spawn
        CondaEnv  (1,1) string = ""              % conda env name (uses `conda run -n` when set)
        % .bin units per microvolt. NaN (default) = from the recording
        % (binScale): its own resolution when that is lossless, else
        % DefaultScale. A number sets it for every .bin this dataset writes.
        Scale     (1,1) double = NaN
        Dtype     (1,1) string {mustBeMember(Dtype, ...
            ["int16","uint16","int32","single","float32"])} = "int16"
        OutputDir (1,1) string = ""              % output dir for .bin / KS4 results (default = Folder)

        % Folder the sorting .bin and its JSON sidecar are written to, apart
        % from the rest of the outputs (the .bin is as large as the recording).
        % "" = outputFolder(). Set from the pipeline config's Sorting.BinDir
        % (EphysPipeline.applyConfigToDatasets). The sorter's results and
        % every other output stay in outputFolder(). See BinFile, binFolder.
        BinDir    (1,1) string = ""

        % Whether the sorting .bin (writeSortBin, what runKilosort and
        % runSpikeInterface sort) is written band-pass filtered, and the
        % cut-offs in Hz: a zero-phase 4th-order Butterworth, so phy, which
        % reads the .bin, shows the spike band the sorter sorted (on at
        % 300-6000 Hz by default; 300 Hz is Kilosort4's own highpass_cutoff,
        % and the sorter still filters as it always does). BinLowpassHz 0
        % = high-pass only. Set from the pipeline config's Sorting.BinFilter
        % / BinHighpassHz / BinLowpassHz (EphysPipeline.applyConfigToDatasets).
        BinFilter     (1,1) logical = true
        BinHighpassHz (1,1) double {mustBePositive} = 300
        BinLowpassHz  (1,1) double {mustBeNonnegative} = 6000

        % Reader options: the pipeline config's Acquisition section (e.g.
        % OpenEphys.Recordings / RecordNode / Stream). Passed to the reader
        % chosen for Folder; changing it drops the reader, so the next access
        % rebuilds it (call refreshMetadata for fresh metadata).
        ReaderOptions struct = struct()

        % Sorted-output association. "" = auto-discover the Kilosort4/phy
        % results under outputFolder() (see kilosortResultsDir); a non-empty
        % folder pins the association explicitly (e.g. results sorted elsewhere
        % or a phy-curated copy), and nothing replaces it while the folder is
        % not there (sortingMissing). Persisted in the manifest as
        % sorting.source "manual". See sortingResultsDir, readSortedUnits.
        SortingDir (1,1) string = ""

        % The sorter whose run folder is the auto sorted output (sortRunDir,
        % sortingResultsDir): "kilosort4" (runKilosort, outputFolder/kilosort4)
        % or a SpikeInterface sorter name such as "spykingcircus2"
        % (runSpikeInterface, outputFolder/si_<sorter>). Set from the
        % pipeline config's Sorting.Sorter (EphysPipeline.applyConfigToDatasets);
        % the manifest records it (kilosort.sorter) but does not set it: a
        % reader without the config (DatasetOutputs) finds a SpikeInterface
        % sort through the manifest's sorting.results_dir instead.
        Sorter (1,1) string = "kilosort4"

        % Unit identity. NamePattern (parseNameTokens) splits Name into the
        % SubjectID, Date and Time that label this recording's sorted units
        % ("su042_1255_260908T1039"); DatasetKey is the folder relative to the
        % project root ("" = the absolute folder). Both are pushed from
        % EphysProject / the pipeline config. See unitIdentity, nameIdentity.
        NamePattern (1,1) string = EphysDataset.DefaultNamePattern
        DatasetKey  (1,1) string = ""

        % Epsych2 behavioral session file (.mat with Data + Info) associated
        % with this recording. "" = none. Persisted in the manifest under
        % behavior.file. A scan (EphysProject.refresh) fills it from the one
        % Epsych2 file in the recording folder when none is associated (see
        % associateFolderBehavior). See readBehavior, readEpsychSession.
        % Without one, a TDT block's epocs can give the trials (see
        % behaviorSource).
        BehaviorFile (1,1) string = ""

        % How Epsych2 trials are paired with a digital line (pairTrials) and
        % how the digital lines are named: TrialLine, InvertedLines, SignalFs
        % (derived-signal rates for sample columns), LabelField, LineNames
        % and DerivedEvents. Pushed from the config's Behavior and Signals
        % sections.
        % See defaultTrialConfig.
        TrialConfig struct = EphysDataset.defaultTrialConfig()

        % The reviewed trial pairing, persisted in the manifest under
        % behavior.pairing; struct([]) until one is recorded. Fields: status
        % ("unreviewed" | "approved"), auto_approved (true when approved by
        % autoApproveTrialPairing rather than by a review), cut_trials and
        % cut_intervals ([start end] counts dropped before pairing in order),
        % drop_intervals (indices of single trial-line intervals dropped
        % from the middle of the list, e.g. a glitch pulse; [1 x k], empty
        % by default), fingerprint (behavior session + trial line intervals it applies
        % to), trial_line, summary, updated. See pairTrials, setTrialPairing.
        TrialPairing struct = struct([])
        Manifest                                  % optional Manifest for provenance

        % Manually defined artifact periods to blank before writing the .bin.
        % [k x 2] of [tStart tEnd] in seconds, recording-relative (file 1 = t0),
        % set on the Visualize tab. toBin zeros these samples on every channel;
        % the recording files are never modified. See addArtifact /
        % manualArtifactMask.
        ManualArtifacts (:,2) double = zeros(0,2)

        % Detected artifacts whose bounds were moved by hand (Artifacts tab):
        % [k x 4] of [detStart detEnd tStart tEnd] in seconds,
        % recording-relative. The detected artifact [detStart detEnd) - one
        % row of the detector's output, as analyzeArtifacts lists it - is
        % used as [tStart tEnd) wherever the automatic detection applies
        % (adjustArtifacts: artifactIntervals, EphysPipeline, the Visualize
        % overlay); an adjustment whose artifact the detector no longer
        % finds is left alone. Saved in the manifest. See
        % setArtifactAdjustment.
        ArtifactAdjustments (:,4) double = zeros(0,4)

        % Automatic artifact-detection configuration applied by toBin (when
        % Enabled) to zero large per-channel amplitude deviations before the
        % .bin is written; never touches the recording files. Set from the Artifacts
        % tab. RmsWindowMs/MergeGapMs/PadMs are in milliseconds (converted to
        % samples with Fs). See detectArtifacts, analyzeArtifacts, toBin and
        % defaultArtifactConfig.
        ArtifactConfig struct = EphysDataset.defaultArtifactConfig()

        % How the steps treat the artifact periods, as the pipeline config
        % says (EphysPipelineConfig.artifactHandling, set with the rest of
        % the config by EphysPipeline.applyConfigToDatasets). Written to the
        % manifest's artifacts block; [] (written as null) until a config
        % has been applied.
        ArtifactHandling = []

        % How each output was made, as its writer recorded it while writing
        % it: artifacts (the automatic artifact detection, artifactIntervals),
        % bin (toBin), sorting (runKilosort, runSpikeInterface), signals
        % (toMat), spikes (spikesToMat), behavior (behaviorToMat) and the
        % export nwb (exportNWB), each [] until
        % written. Every record names its file, when and in which pipeline
        % run it was written, every option it was made with
        % (processingRecord) and what was worked out on the way (the common
        % reference applied, referenceRecord; the artifact periods erased;
        % the inputs read). Saved to and restored from the manifest's
        % processing block, so it describes the outputs on disk, not the
        % config as it stands. Writers store their record with
        % setProcessing, which adds what the lab database needs (event_id,
        % created_at, started_at, performer, code_version and outputs: each
        % file written with its size, time, id and SHA-256 when known;
        % LabCapture). See processingManifest.
        Processing (1,1) struct = EphysDataset.emptyProcessing()

        % The manifest's "custom" block: the fields a script added with
        % addToManifest, as jsondecode returns them. Metadata only: no step
        % reads it. addToManifest writes it into the file as text (the rest
        % of the file is never decoded and encoded again); applyManifest
        % restores it and writeManifest carries it, so a Scan, a pipeline
        % step or the app keeps what a script added. struct() = none.
        Custom (1,1) struct = struct()
    end

    properties (SetAccess = private)
        % The user's variables on this dataset (a probe's depth, a dose, a
        % cohort): a set as DatasetVariables keeps it, a struct with a
        % field per name (label, value, units, description, created,
        % updated); struct() when none. Saved as the manifest's
        % "variables" object, restored by applyManifest, and written into
        % the outputs (values beside the tags in the MAT files' info, the
        % NWB file's notes). Set it with setVariables (or
        % writeManifestVariables), which also logs the change in
        % VariableHistory. Metadata only: no step reads them.
        Variables (1,1) struct = struct()
    end

    properties (SetAccess = private, Hidden)
        % When each variable was created, updated, renamed or removed,
        % oldest first (DatasetVariables: time, action, name, which part
        % changed, who), never what it held: only the latest value is
        % kept (Variables). The manifest's "variable_history" list, shown
        % by the manifest viewer. Rows are only ever added.
        VariableHistory struct = DatasetVariables.emptyHistory()
    end

    properties (SetAccess = protected)
        % The acquisition reader for Folder (an EphysReader subclass such as
        % IntanReader or BinaryReader), chosen by EphysReader.forFolder in
        % discoverFiles. [] when no registered reader recognizes the folder.
        Reader = []

        % The ICA model and how it was fitted (prepareICA), [] until a read
        % with ArtifactConfig.ICA.Enabled needs it. Not transient: a
        % process-pool worker gets it with the dataset, so no worker fits it
        % again.
        ICAState = []

        % The automatic detection the reads fill at Detection's place
        % (fillPeriods, holdDetection): struct(fingerprint, auto), AUTO the
        % periods as the detector found them ([k x 2] s, before the bounds
        % moved by hand and the manual periods), held while FINGERPRINT is
        % detectionFingerprint's. [] until a read that fills needs it. Not
        % transient: a process-pool worker gets it with the dataset.
        HeldDetection = []
    end

    properties (Access = private)
        % True once discoverFiles has asked the readers about Folder with the
        % current ReaderOptions, so an empty Reader means no reader claims
        % it (see hasRecording).
        ReaderSearched (1,1) logical = false

        % The manifest as this object last read or wrote it: stamp (the
        % file's "updated" value and size, manifestStamp), state (the
        % editable properties then, editableState) and links (the probe,
        % sorting folder and behavior file it held then, manifestLinks: a
        % link that is gone since was cleared). writeManifest compares
        % the file's stamp with it to see that another session has saved
        % since, and keeps that session's edits (mergeManifest). [] until
        % the object has read or written the file.
        ManifestSeen = []

        % The session details behaviorManifest read from BehaviorFile, with
        % the file's size and time they were read at: writeManifest runs
        % several times per dataset in a run, and opening a session .mat on a
        % share costs a good part of a second. [] until read.
        BehaviorMetaCache = []

        % The channel layout probeLayout read last, with the probe file and
        % its size and time then: the ICA asks for it on every read (the
        % shanks, the taper's site positions), and a probe .json on a
        % share costs a read. [] until read.
        ProbeLayoutCache = []
    end

    properties (Dependent)
        BinFile     % full path to the .bin (binFolder/Name.bin, or Name_ks4.bin, see get.BinFile)
        NumSamples  % total amplifier samples across files (sum of PerFile)
    end

    properties (Constant)
        % Dataset manifest schema written by manifestStruct, the only one
        % readManifest and applyManifest accept: a manifest of another
        % schema is left as it is (EphysDataset:writeManifest:Kept) for the
        % owner to fix or delete.
        ManifestSchema = "intan-dataset-manifest/2"
        ManifestSchemasAccepted = EphysDataset.ManifestSchema

        % Default Project.NamePattern: "<subject>_<yyMMdd>_<HHmmss>" (Intan RHX
        % names files from the recording start). Open Ephys session folders use
        % OpenEphysReader.DefaultNamePattern.
        DefaultNamePattern = "{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"

        % .bin units per microvolt when the recording's own resolution cannot
        % be used (binScale): one unit per 0.195 uV, the Intan / Open Ephys
        % headstage resolution, so +/-6.39 mV fit an int16 .bin.
        DefaultScale = 1/0.195

        % Per-unit notes next to a sort, in phy's custom-label format.
        UnitNotesFile = "cluster_notes.tsv"

        % Sorting refuses to zero more than this share of a recording as
        % artifacts: Kilosort4 then finds no spikes and fails deep inside its
        % template SVD. See silencedFraction.
        MaxSilencedFraction = 0.5

        % A common reference over fewer channels warns (prepareReference):
        % one large unit can then dominate the average (Ludwig et al. 2009).
        MinReferenceChannels = 5

        % The denoising steps a read of the recording takes, in their
        % default order: the line noise removed (removeLineNoise), the ICA
        % components taken out (applyICA), the local then the common
        % reference subtracted (applyReference). See applyDenoise.
        DenoiseSteps = ["LineNoise" "ICA" "Reference"]

        % The default ArtifactConfig.DenoiseOrder: the denoising steps, then
        % "Detection", the automatic artifact detection, which reads the
        % recording as the steps placed before it leave it. Placed before a
        % step that acts, it also fills the periods it finds at its place,
        % so the steps after it read them filled (fillsAtDetection,
        % applyDenoise); last, as by default, it changes no read. The order
        % in force is a permutation of these four (checkDenoiseOrder; one
        % of the three alone puts Detection last).
        DefaultDenoiseOrder = ["LineNoise" "ICA" "Reference" "Detection"]

        % The schema of the automatic detection's cache
        % <outputFolder>/<Name>_artifacts.json, part of its fingerprint
        % (detectionFingerprint; EphysPipeline.ArtifactsSchema is this).
        DetectionSchema = "ephys-artifacts/3"

        % Empty file a background Kilosort4 run leaves next to its
        % ks4_status.json once its process exits (see sortRunState).
        SortExitMarker = "ks4_exit.txt"

        % The record of how a launched sort was set up, kept in its run
        % folder until the run ends (launchSorting writes it, settleSortRun
        % takes it into Processing.sorting once the run is "done"; a failed
        % run records nothing).
        SortRecordFile = "sorting_record.json"
    end

    methods
        % --- methods defined in separate files in this @-folder ---
        X      = filterContinuous(obj, X, opts)
        [mask, intervals, stats] = detectArtifacts(obj, X, opts)
        M      = measureArtifacts(obj, X, rows, opts)
        [ts, wf, info] = detectSpikes(obj, X, opts)
        [units, info] = readSortedUnits(obj, opts)
        [units, Q] = unitQuality(obj, units, info, opts)
        out    = spikesToMat(obj, opts)
        out    = exportNWB(obj, opts)
        [trials, info, meta] = readBehavior(obj)
        [src, store] = behaviorSource(obj)
        b      = behaviorStruct(obj, opts)
        out    = behaviorToMat(obj, opts)
        [D, other] = readDerivedEvents(obj, opts)
        files  = writeExtractEvents(obj, D)
        tf     = associateFolderBehavior(obj)
        E      = digitalEvents(obj, opts)
        P      = pairTrials(obj, opts)
        [file, saved] = setTrialPairing(obj, P, status, opts)
        [P, tf] = autoApproveTrialPairing(obj, P)
        summary = analyzeArtifacts(obj, opts)
        nl     = noiseLevels(obj, opts)
        X      = applyReference(obj, X)
        X      = applyLocalReference(obj, X)
        [p, notes] = localReferenceProblems(obj, opts)
        ch     = localReferenceZeroed(obj)
        r      = referenceTrace(obj, X, opts)
        [bad, info] = suggestReferenceExclude(obj, opts)
        tf     = prepareReference(obj)
        [tf, info] = prepareBadChannels(obj)
        st     = prepareICA(obj, opts)
        X      = applyICA(obj, X)
        X      = applyDenoise(obj, X, opts)
        r      = icaRecord(obj)
        [p, notes] = icaProblems(obj)
        ch     = referenceChannels(obj, opts)
        [ch, bad] = excludedChannels(obj)
        X      = blankArtifacts(obj, X, mask, opts)
        mask   = manualArtifactMask(obj, nSamp, sampleOffset, Fs, iv)
        addArtifact(obj, t0, t1)
        [iv, adjusted, row] = adjustArtifacts(obj, iv)
        setArtifactAdjustment(obj, detected, bounds)
        info   = toBin(obj, opts)
        info   = matrixToBin(obj, X, opts)
        rec    = writeSortBin(obj, opts)
        result = runKilosort(obj, opts)
        result = runSpikeInterface(obj, opts)
        result = launchSorting(obj, result, opts)
        r      = setProcessing(obj, kind, r, opts)
        [iv, detected] = artifactIntervals(obj, opts)
        [iv, source] = fillPeriods(obj, opts)
        L      = channelLayout(obj, opts)
        [C, why] = csdColumns(obj, opts)
        [P, info] = recordedProbe(obj, P)
        [Y, ev, info, csdError] = deriveSignals(obj, opts)   % "events" is reserved in classdef
        out    = toMat(obj, opts)

        function obj = EphysDataset(folder, opts)
            %EphysDataset  Construct from a recording folder (any registered reader).
            arguments
                folder (1,1) string = ""
                opts.AutoMetadata (1,1) logical = true
                opts.Name (1,1) string = ""
                opts.ProbeFile (1,1) string = ""
                opts.PythonExe (1,1) string = ""
                opts.CondaEnv  (1,1) string = ""
                opts.Scale     (1,1) double = NaN
                opts.Dtype     (1,1) string = "int16"
                opts.OutputDir (1,1) string = ""
                opts.BinDir    (1,1) string = ""
                opts.Manifest  = []
                opts.ReaderOptions struct = struct()
            end

            if folder == ""
                return  % allow empty default object (arrays, preallocation)
            end
            if ~isfolder(folder)
                error('EphysDataset:NoFolder', 'Folder does not exist: %s', folder);
            end

            obj.Folder    = string(folder);
            obj.Name      = opts.Name;
            obj.ProbeFile = opts.ProbeFile;
            obj.PythonExe = opts.PythonExe;
            obj.CondaEnv  = opts.CondaEnv;
            obj.Scale     = opts.Scale;
            obj.Dtype     = opts.Dtype;
            obj.OutputDir = opts.OutputDir;
            obj.BinDir    = opts.BinDir;
            obj.ReaderOptions = opts.ReaderOptions;
            if ~isempty(opts.Manifest)
                obj.Manifest = opts.Manifest;
            end

            if obj.Name == ""
                [~, leaf] = fileparts(char(obj.Folder));
                obj.Name = string(leaf);
            end

            obj.discoverFiles();

            if opts.AutoMetadata
                obj.refreshMetadata();
            end
        end

        function set.ReaderOptions(obj, v)
            if ~isequaln(obj.ReaderOptions, v)
                obj.ReaderOptions = v;
                obj.Reader = []; %#ok<MCSUP> rebuilt with the new options on next use
                obj.ReaderSearched = false; %#ok<MCSUP>
            end
        end

        function set.Tags(obj, v)
            obj.Tags = TagSet.require(v);
        end

        function set.LocalReferenceMap(obj, v)
            obj.LocalReferenceMap = EphysDataset.normalizeLocalReferenceMap(v);
        end

        function set.ICARemove(obj, v)
            % Sorted and unique, so one choice has one hash (icaHash).
            if ~isempty(v); v = unique(v); end
            obj.ICARemove = v;
        end

        function added = setVariables(obj, s, opts)
            %setVariables  Make S the dataset's variables, logging each change in VariableHistory.
            %   ADDED = ds.setVariables(S) takes the whole new set S (a
            %   struct of entries, DatasetVariables.entry; struct() for
            %   none): a name not there before is "created", one whose
            %   label, value, units or description changed "updated", one
            %   missing from S "removed" (DatasetVariables.update), each
            %   with the time and the user. Renamed= ([k x 2] string: old
            %   name, new name) logs a rename instead of a removal and a
            %   creation. ADDED holds the history rows added (none when
            %   nothing changed). The manifest is not written: call
            %   writeManifest (writeManifestVariables does both). S is
            %   checked whole first, and an error changes nothing.
            arguments
                obj (1,1) EphysDataset
                s
                opts.Renamed string = strings(0, 2)
            end
            [v, h, added] = DatasetVariables.update(obj.Variables, obj.VariableHistory, s, Renamed=opts.Renamed);
            obj.Variables = v;
            obj.VariableHistory = h;
        end

        function discoverFiles(obj)
            %discoverFiles  Pick the reader for Folder and inventory its files.
            %   The registered EphysReader classes (IntanReader, BinaryReader,
            %   OpenEphysReader, ...) are asked in turn; the first that claims
            %   the folder, built with ReaderOptions, becomes obj.Reader and
            %   supplies RecordingFormat / Files / NumFiles.
            obj.Reader = EphysReader.forFolder(obj.Folder, Options=obj.ReaderOptions);
            obj.ReaderSearched = true;
            if isempty(obj.Reader)
                obj.RecordingFormat = "unknown";
                obj.Files = string.empty(1,0);
                obj.NumFiles = 0;
                return
            end
            obj.RecordingFormat = obj.Reader.RecordingFormat;
            obj.Files    = obj.Reader.Files;
            obj.NumFiles = obj.Reader.NumFiles;
            if ~isnat(obj.Reader.AcqDate); obj.AcqDate = obj.Reader.AcqDate; end
        end

        function refreshMetadata(obj)
            %refreshMetadata  Fill header metadata for the recording (no data read).
            %   Re-scans the folder, then asks the reader for Fs, channel names,
            %   duration, the per-file summary (PerFile) and the jumps of the
            %   acquisition clock (Gaps: file, row, samples). Header-only: no
            %   amplifier data is read. A folder that holds the dataset's
            %   pipeline outputs but not its recording (see hasRecording)
            %   takes Fs, NumChannels, ChannelNames and Duration from them
            %   (metadataFromOutputs) instead.
            obj.discoverFiles();
            if isempty(obj.Reader) && obj.metadataFromOutputs()
                return
            end
            if isempty(obj.Reader) || obj.NumFiles == 0
                warning('EphysDataset:refreshMetadata:NoFiles', ...
                    'No recording files found in %s', obj.Folder);
                return
            end
            r = obj.Reader;
            r.refreshMetadata();
            obj.Fs           = r.Fs;
            obj.NumChannels  = r.NumChannels;
            obj.ChannelNames = r.ChannelNames;
            obj.NativeNames  = r.NativeNames;
            obj.ChannelNumbers = r.ChannelNumbers;
            obj.DigInNames   = r.DigInNames;
            obj.DigInNativeNames = r.DigInNativeNames;
            obj.Duration     = r.Duration;
            obj.PerFile      = r.PerFile;
            obj.Gaps         = r.Gaps;
            obj.DroppedChannels = r.DroppedChannels;
            obj.Stitch       = r.Stitch;
            obj.Files        = r.Files;
            obj.NumFiles     = r.NumFiles;
            if ~isnat(r.AcqDate); obj.AcqDate = r.AcqDate; end

            if ~isempty(obj.Manifest) && isa(obj.Manifest, 'Manifest')
                obj.Manifest.add("metadata", "Parsed recording headers", ...
                    struct('folder', obj.Folder, 'reader', string(r.Kind), ...
                    'format', obj.RecordingFormat, 'numFiles', obj.NumFiles, ...
                    'fs', obj.Fs, 'numChannels', obj.NumChannels, ...
                    'duration', obj.Duration));
            end
        end

        function plan = streamPlan(obj, opts)
            %streamPlan  Reader-agnostic list of streaming chunks (see EphysReader).
            %   Each element (kind, name, file, sampleOffset, nSamples) is read
            %   with readChunkUV, so every streaming caller (toBin, artifacts,
            %   detectSpikes, the Visualize tab) shares one loop.
            arguments
                obj (1,1) EphysDataset
                opts.Files (1,:) string = string.empty(1,0)
                opts.MaxChunkSamples (1,1) double = NaN
            end
            if isnan(obj.Fs) || isempty(obj.PerFile)
                obj.refreshMetadata();
            end
            if isempty(obj.Reader)
                plan = repmat(struct('kind', "", 'name', "", 'file', "", ...
                    'sampleOffset', 0, 'nSamples', 0), 1, 0);
                return
            end
            plan = obj.Reader.streamPlan(Files=opts.Files, MaxChunkSamples=opts.MaxChunkSamples);
        end

        function X = readChunkUV(obj, chunk, opts)
            %readChunkUV  One streamPlan chunk as [nSamp x nChan] double microvolts.
            %   The chunk takes the denoising steps of applyDenoise, in the
            %   order ArtifactConfig.DenoiseOrder gives them (by default the
            %   line noise, then ICA, then the reference): the line noise
            %   removed while ArtifactConfig.LineNoise.Enabled is on
            %   (removeLineNoise), the ICA components ICARemove taken out
            %   while ArtifactConfig.ICA.Enabled is on (applyICA), and the
            %   local reference (ArtifactConfig.LocalReference) then the
            %   common reference of ArtifactConfig.Reference (CAR / CMR)
            %   subtracted (applyReference). So every streaming consumer -
            %   the .bin, artifact detection, noise levels, spike detection
            %   and the app's views - sees the denoised, referenced signal.
            %   The line noise is fitted over windows of seconds: with it,
            %   the chunk is read with lineNoiseMargin() rows of the
            %   recording on either side (readers with random access),
            %   which every step before it takes too, and the margins are
            %   dropped after, so the chunk is what a read of the whole
            %   recording gives (Tracking "window" or "fixed").
            %   readChunkUV(CHUNK, Reference=false) returns it as recorded.
            %   Denoise (default: the value of Reference) sets the line
            %   noise and ICA on their own: Reference=false, Denoise=true
            %   is the denoised recording without any reference (the
            %   reference stays when it comes before ICA, as the ICA model
            %   is fitted on referenced data). Until
            %   ("" by default, or a step of DefaultDenoiseOrder): only the
            %   steps placed before that one in the order (still as
            %   Reference and Denoise say), so readChunkUV(CHUNK,
            %   Until="ICA") is the recording as the ICA model is fitted on
            %   and applied to, and Until="Detection" the recording as the
            %   automatic artifact detection reads it.
            %
            %   While the automatic detection is placed before a step that
            %   acts (fillsAtDetection), a denoised read that reaches
            %   Detection's place fills the artifact periods there
            %   (denoiseSteps gives "Detection" among its steps;
            %   applyDenoise): FillPeriods ([k x 2] s; default NaN: the
            %   dataset's own, fillPeriods). The chunk is then read with
            %   the rows each period that reaches it takes its fill's levels
            %   from (readers with random access), so a period cut by the
            %   chunk's edge is filled as in a read of the whole recording.
            %   A caller that streams on a process pool passes FillPeriods,
            %   found once on the client.
            arguments
                obj (1,1) EphysDataset
                chunk (1,1) struct
                opts.Reference (1,1) logical = true
                opts.Denoise (1,:) logical {mustBeScalarOrEmpty} = logical.empty(1, 0)   % empty = Reference
                opts.Until (1,1) string {mustBeMember(opts.Until, ["" "LineNoise" "ICA" "Reference" "Detection"])} = ""
                opts.FillPeriods double = NaN
            end
            obj.requireReader('readChunkUV');
            steps = obj.denoiseSteps(Reference=opts.Reference, Denoise=denoiseOption(opts), Until=opts.Until);
            fill = readFill(obj, steps, opts.FillPeriods);
            m = 0;
            if any(steps == "LineNoise")
                m = obj.lineNoiseMargin();
            end
            if (m > 0 || ~isempty(fill)) && isfinite(chunk.sampleOffset) && isfinite(chunk.nSamples) ...
                    && chunk.nSamples > 0 && obj.supportsRandomAccess()
                X = readMargined(obj, chunk.sampleOffset, chunk.nSamples, m, steps, fill);
                return
            end
            X = obj.Reader.readChunkUV(chunk);
            first = 1;
            if isfinite(chunk.sampleOffset); first = chunk.sampleOffset + 1; end
            X = obj.applyDenoise(X, FirstRow=first, Steps=steps, FillPeriods=fill);
        end

        function X = readWindowUV(obj, sampleOffset, nSamp, opts)
            %readWindowUV  Bounded random-access read (readers that support it).
            %   Denoised (applyDenoise: the line noise, ICA and the
            %   reference in the order in force) and referenced as
            %   readChunkUV is, with the line noise's margins read around
            %   the window and dropped; Reference=false skips the
            %   reference, Denoise (default: the value of Reference) sets
            %   the line noise and ICA on their own, Until stops before
            %   the step it names, and FillPeriods are the periods filled
            %   at Detection's place, read with the rows their fill takes
            %   its levels from (readChunkUV).
            arguments
                obj (1,1) EphysDataset
                sampleOffset (1,1) double
                nSamp (1,1) double
                opts.Reference (1,1) logical = true
                opts.Denoise (1,:) logical {mustBeScalarOrEmpty} = logical.empty(1, 0)   % empty = Reference
                opts.Until (1,1) string {mustBeMember(opts.Until, ["" "LineNoise" "ICA" "Reference" "Detection"])} = ""
                opts.FillPeriods double = NaN
            end
            obj.requireReader('readWindowUV');
            steps = obj.denoiseSteps(Reference=opts.Reference, Denoise=denoiseOption(opts), Until=opts.Until);
            fill = readFill(obj, steps, opts.FillPeriods);
            m = 0;
            if any(steps == "LineNoise")
                m = obj.lineNoiseMargin();
            end
            if m > 0 || ~isempty(fill)
                X = readMargined(obj, sampleOffset, nSamp, m, steps, fill);
                return
            end
            X = obj.Reader.readWindowUV(sampleOffset, nSamp);
            X = obj.applyDenoise(X, FirstRow=sampleOffset + 1, Steps=steps, FillPeriods=fill);
        end

        function steps = denoiseSteps(obj, opts)
            %denoiseSteps  The denoising steps a read takes, in the order in force.
            %   STEPS = ds.denoiseSteps(): those of DenoiseSteps
            %   ("LineNoise", "ICA", "Reference") that act on this dataset's
            %   reads, in ArtifactConfig.DenoiseOrder's order: "LineNoise"
            %   while ArtifactConfig.LineNoise.Enabled is on, "ICA" while
            %   ArtifactConfig.ICA.Enabled is on (applyICA settles the
            %   components; it removes nothing while none are chosen),
            %   "Reference" while ArtifactConfig.Reference is not "none" or
            %   LocalReference is on. "Detection" at its place only while
            %   it fills (fillsAtDetection: the automatic detection on and
            %   placed before a step that acts) and the read reaches it
            %   denoised, or takes a step placed after it: applyDenoise
            %   then fills the artifact periods there (fillPeriods). In
            %   the default order (Detection last) never. Options as readChunkUV's: Reference
            %   (true) keeps "Reference" (false drops it, except where it
            %   comes before an "ICA" that is kept: the model is fitted on
            %   referenced data), Denoise (default: Reference)
            %   keeps "LineNoise" and "ICA", Until ("" = all) keeps only the
            %   steps placed before the one it names in the order, whether
            %   that one acts or not: Until="Detection" gives the steps the
            %   automatic artifact detection reads through. An order that
            %   checkDenoiseOrder refuses is the error
            %   EphysDataset:DenoiseOrder.
            arguments
                obj (1,1) EphysDataset
                opts.Reference (1,1) logical = true
                opts.Denoise (1,:) logical {mustBeScalarOrEmpty} = logical.empty(1, 0)   % empty = Reference
                opts.Until (1,1) string = ""
            end
            acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
            order = EphysDataset.checkDenoiseOrder(acfg.DenoiseOrder);
            denoise = denoiseOption(opts);
            if opts.Until ~= ""
                order = order(1:find(order == opts.Until, 1) - 1);
            end
            on = [denoise && isequal(acfg.LineNoise.Enabled, true), ...
                denoise && isequal(acfg.ICA.Enabled, true), ...
                string(acfg.Reference) ~= "none" || isequal(acfg.LocalReference, true)];
            % The ICA model is fitted on the recording as the steps before
            % ICA leave it, so a read that takes ICA takes the reference
            % placed before it too, whatever Reference says.
            k = find(order == "ICA", 1);
            refBeforeIca = on(2) && ~isempty(k) && any(order(1:k-1) == "Reference");
            on(3) = on(3) && (opts.Reference || refBeforeIca);
            act = EphysDataset.DenoiseSteps(on);
            steps = order(ismember(order, act));
            % The fill at Detection's place: a denoised read that reaches it,
            % or one that takes a step placed after it.
            d = find(order == "Detection", 1);
            if ~isempty(d) && EphysDataset.fillsAtDetection(acfg) && (denoise || any(ismember(order(d+1:end), act)))
                steps = order(ismember(order, [act "Detection"]));
            end
        end

        function holdDetection(obj, auto)
            %holdDetection  Keep the automatic detection AUTO for the reads that fill at Detection's place.
            %   ds.holdDetection(AUTO): AUTO the periods ([k x 2] s) as the
            %   detector found them over the whole recording, before the
            %   bounds moved by hand and the manual periods (artifactIntervals
            %   with IncludeManual false), under the dataset's ArtifactConfig
            %   as it stands. Held while what decides the detection
            %   (detectionFingerprint) stays as it is now, so fillPeriods
            %   gives them without detecting again. EphysPipeline's
            %   artifactIntervalsFor holds each detection it makes or reads.
            %   Nothing to hold while the reads do not fill
            %   (fillsAtDetection).
            if ~EphysDataset.fillsAtDetection(obj.ArtifactConfig)
                return
            end
            obj.HeldDetection = struct('fingerprint', obj.detectionFingerprint(), ...
                'auto', double(reshape(auto, [], 2)));
        end

        function [fp, referenced] = detectionFingerprint(obj, acfg)
            %detectionFingerprint  What decides the dataset's automatic artifact detection, as JSON text.
            %   [FP, REFERENCED] = ds.detectionFingerprint(ACFG), ACFG an
            %   ArtifactConfig (default: the dataset's, with Enabled on):
            %   the cache schema (DetectionSchema), the detector settings
            %   (CommonModeUnreferenced and CommonModeThreshold too; not the
            %   fill fields: they say how the periods are erased, not which
            %   they are), the channels the common reference is taken over
            %   (detection runs on the referenced signal), the channels left
            %   out (excludedChannels), the recording files and the sample
            %   count, while ArtifactConfig.LocalReference is on the local
            %   reference map (LocalReferenceMap), and while
            %   ArtifactConfig.ICA.Enabled is on and components are taken
            %   out (ICARemove) the model's key and those components, and the
            %   taper while ICA.TaperUm is above 0 (icaTaperKey; the other
            %   ICA options only decide the model, whose key holds them;
            %   with ICA off, or nothing taken out, the reads and so the
            %   fingerprint are what they were without it), while
            %   ArtifactConfig.LineNoise.Enabled is on its options, and while
            %   the steps that act are not in their default order that order
            %   (denoiseOrderKey; each absent otherwise, for the same reason).
            %   REFERENCED is true when ACFG has a common reference. Nothing
            %   is read or written: the reference channels and the ICA
            %   components are the dataset's as they stand, so a run
            %   settles them first (prepareReference, prepareICA).
            %
            %   All of it as the detection reads the recording: ACFG with
            %   the steps placed after "Detection" in its DenoiseOrder
            %   turned off (configBefore), since the detection does not read
            %   them. A detection that reads the same steps has the same
            %   fingerprint wherever it is placed, and in the default order
            %   (Detection last) the fingerprint is the one it always was.
            %   EphysPipeline.artifactFingerprint is this; the cache
            %   <Name>_artifacts.json is used while its fingerprint is FP.
            if nargin < 2
                acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
                acfg.Enabled = true;   % a detection is made, and kept, with it on
            end
            acfg = EphysDataset.configBefore(acfg, "Detection");
            det = rmfield(acfg, intersect(fieldnames(acfg), {'Fill', 'NoiseBandHz', 'NoiseSeed', 'ICA', 'LineNoise', 'DenoiseOrder'}));
            if ~acfg.LocalReference   % only while on, so the fingerprints without it stay as they were
                det = rmfield(det, 'LocalReference');
            end
            referenced = string(acfg.Reference) ~= "none";   % a common reference: its channels must be settled
            refCh = [];
            if referenced
                refCh = obj.referenceChannels();
            end
            s = struct('schema', EphysDataset.DetectionSchema, 'config', det, ...
                'reference', refCh, 'exclude', obj.excludedChannels(), 'files', cellstr(obj.Files(:).'), ...
                'nSamples', obj.NumSamples);   % one element per file, as it always was
            if acfg.LocalReference   % wrapped only then, so the fingerprints without it stay as they were
                s = struct('fingerprint', {s}, 'local', {EphysDataset.localReferenceRecord(obj.LocalReferenceMap)});
            end
            if acfg.ICA.Enabled && ~isempty(obj.ICARemove)   % likewise: only while components are taken out
                ica = struct('model', obj.ICAModelKey, 'remove', obj.ICARemove);
                taper = obj.icaTaperKey(acfg.ICA);
                if ~isempty(taper)   % likewise: only while the removal is tapered (ICA.TaperUm)
                    ica.taper = taper;
                end
                s = struct('fingerprint', {s}, 'ica', {ica});
            end
            if isequal(acfg.LineNoise.Enabled, true)   % likewise: only while every read removes the line noise
                s = struct('fingerprint', {s}, 'lineNoise', {rmfield(acfg.LineNoise, 'Enabled')});
            end
            order = EphysDataset.denoiseOrderKey(acfg);
            if order ~= ""   % likewise: only while the steps that act are not in their default order
                s = struct('fingerprint', {s}, 'order', order);
            end
            fp = string(jsonencode(s));
        end

        function tf = lineNoiseOn(obj)
            %lineNoiseOn  ArtifactConfig.LineNoise.Enabled: true when every denoised read removes the line noise (applyDenoise).
            tf = isequal(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LineNoise.Enabled, true);
        end

        function m = lineNoiseMargin(obj)
            %lineNoiseMargin  The rows a read takes on either side of its window for the line noise to settle.
            %   M = ds.lineNoiseMargin(): removeLineNoise's MarginRows for
            %   ArtifactConfig.LineNoise at the recording's rate (0 while
            %   it is off): a piece read with M more rows on either side
            %   gives, between them, what a run over the whole recording
            %   gives. Tracking "global" (one frequency for all the data
            %   at hand) has no such margin; a read then takes that of
            %   "fixed" (two hops), and its frequency is the read's own.
            %   Options out of range are the error EphysDataset:LineNoise:Bad
            %   (lineNoiseProblem), as applyDenoise gives it.
            m = 0;
            if ~obj.lineNoiseOn(); return; end
            if isnan(obj.Fs) || isempty(obj.PerFile)
                obj.refreshMetadata();
            end
            c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LineNoise;
            [msg, field] = EphysDataset.lineNoiseProblem(c);
            if msg ~= ""   % as applyDenoise refuses them
                error('EphysDataset:LineNoise:Bad', 'ArtifactConfig.LineNoise.%s: %s', field, msg);
            end
            args = EphysDataset.lineNoiseArgs(c);
            [~, info] = removeLineNoise(zeros(0, 1), 'Fs', obj.Fs, args{:});
            m = info.MarginRows;
            if ~isfinite(m)   % "global": as "fixed"
                m = 2 * round(info.HopSec * info.Fs);
            end
            m = ceil(m);
        end

        function mode = referenceMode(obj)
            %referenceMode  ArtifactConfig.Reference: "none" | "car" | "cmr".
            mode = string(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).Reference);
        end

        function tf = localReferenceOn(obj)
            %localReferenceOn  ArtifactConfig.LocalReference: true when every referenced read subtracts LocalReferenceMap first.
            tf = logical(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LocalReference);
        end

        function tf = icaOn(obj)
            %icaOn  ArtifactConfig.ICA.Enabled: true when every denoised read takes the ICA projection (applyICA).
            tf = logical(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA.Enabled);
        end

        function h = icaHash(obj)
            %icaHash  A hash of the ICA choice as the dataset holds it: "" when there is none.
            %   H = ds.icaHash() is "" while ArtifactConfig.ICA.Enabled is
            %   off or ICARemove is empty; else optionsHash of ICAModelKey
            %   and ICARemove. A pure query of the properties: it fits
            %   nothing, settles nothing and writes nothing, so it names the
            %   projection the reads take only once prepareICA has settled
            %   the choice (it voids a choice made on another model and
            %   suggests under Selection "auto"); call prepareICA first
            %   where that matters.
            %   While ICA.TaperUm is above 0, the taper too (icaTaperKey:
            %   TaperUm and the probe's site positions); a hash without a
            %   taper is the one made before the option existed.
            h = "";
            if ~obj.icaOn() || isempty(obj.ICARemove); return; end
            s = struct('key', obj.ICAModelKey, 'remove', obj.ICARemove);
            t = obj.icaTaperKey();
            if ~isempty(t)
                s.taper = t;
            end
            h = EphysDataset.optionsHash(s);
        end

        function t = icaTaper(obj, st)
            %icaTaper  The distance taper the reads give the removed ICA components (ICA.TaperUm).
            %   T = ds.icaTaper(ST), ST an ICA state (prepareICA's, or a
            %   struct with its channels): T.um, ArtifactConfig.ICA.TaperUm
            %   (0 = no taper), and T.xy [numel(ST.channels) x 2], the site
            %   positions (x, y in um) of the channels fitted on the probe
            %   the dataset is laid out on (probeLayout), NaN off the probe;
            %   [] while T.um is 0. What applyICA, icaRecord and
            %   deriveSignals give icaProjection (TaperUm=T.um,
            %   Positions=T.xy), so they take out the same thing.
            c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA;
            t = struct('um', 0, 'xy', []);
            um = c.TaperUm;
            if ~(isnumeric(um) && isscalar(um) && isfinite(um) && um > 0)
                return
            end
            L = obj.probeLayout();
            ch = reshape(double(st.channels), [], 1);
            n = numel(L.x);
            xy = NaN(numel(ch), 2);
            in = ch >= 1 & ch <= n;
            xy(in, :) = [L.x(ch(in)).', L.y(ch(in)).'];
            t = struct('um', double(um), 'xy', xy);
        end

        function t = icaTaperKey(obj, c)
            %icaTaperKey  What decides the ICA taper, for the hashes: [] while there is none.
            %   T = ds.icaTaperKey() is [] while ICA is off or
            %   ArtifactConfig.ICA.TaperUm is 0; else a struct of um
            %   (TaperUm) and x and y, the site positions of every channel
            %   on the probe the dataset is laid out on (probeLayout; NaN
            %   off the probe). icaHash and the outputs' hashes
            %   (EphysPipeline.configHash, artifactFingerprint) hold it, so a
            %   new taper or probe makes the denoised reads new. Reads the
            %   probe only when its file changed. T = ds.icaTaperKey(C)
            %   takes the ICA options C (an ICA section, as a config holds
            %   it) in place of the dataset's own.
            t = [];
            if nargin < 2
                c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).ICA;
            else
                c = EphysDataset.normalizeICA(c);
            end
            um = c.TaperUm;
            if ~isequal(c.Enabled, true) || ~(isnumeric(um) && isscalar(um) && isfinite(um) && um > 0)
                return
            end
            L = obj.probeLayout();
            t = struct('um', double(um), 'x', L.x, 'y', L.y);
        end

        function [L, probeFile] = probeLayout(obj)
            %probeLayout  The channel layout of the probe the dataset is laid out on, read again only when its file changes.
            %   [L, PROBEFILE] = ds.probeLayout(): channelLayout of
            %   PROBEFILE, the dataset's ProbeFile, else DefaultProbeFile
            %   ("" for none: L without a probe). The file's size and time
            %   are looked at on every call, and the file read only when
            %   they changed (or the path did); the ICA asks on every read
            %   (its shanks under ICA.Groups "shank", the taper's site
            %   positions).
            probeFile = obj.ProbeFile;
            if probeFile == ""; probeFile = obj.DefaultProbeFile; end
            stamp = "";
            if probeFile ~= ""
                f = dir(probeFile);
                if isscalar(f); stamp = sprintf('%d|%.9f', f.bytes, f.datenum); end
            end
            nChan = obj.NumChannels;
            cache = obj.ProbeLayoutCache;
            if isstruct(cache) && cache.file == probeFile && cache.stamp == stamp && isequaln(cache.nChan, nChan)
                L = cache.layout;
                return
            end
            L = obj.channelLayout(ProbeFile=probeFile);
            obj.ProbeLayoutCache = struct('file', probeFile, 'stamp', string(stamp), 'nChan', nChan, 'layout', L);
        end

        function tf = supportsRandomAccess(obj)
            %supportsRandomAccess  True when readWindowUV works for this recording.
            tf = ~isempty(obj.Reader) && obj.Reader.supportsRandomAccess();
        end

        function tf = hasRecording(obj)
            %hasRecording  True when a registered reader claims Folder: the recording is there.
            %   False for a folder that holds only the dataset's pipeline
            %   outputs (a copy of an output root, or a recording deleted
            %   after processing; EphysProject finds these when a root holds
            %   no recording). Its outputs are still read (outputs()) and its
            %   metadata comes from them (refreshMetadata), but nothing that
            %   reads the recording can run. The readers are asked once per
            %   ReaderOptions.
            if ~obj.ReaderSearched
                obj.discoverFiles();
            end
            tf = ~isempty(obj.Reader);
        end

        function data = readData(obj, opts)
            %readData  The whole recording as the universal data struct.
            %   DATA = ds.readData(Name=Value) reads through the reader with
            %   Files, KeepChannels, IncludeADC, IncludeAux, Concatenate,
            %   ProgressFcn and Precision ("double"|"single"), then names the
            %   digital lines: LabelField ("custom" | "native", default
            %   TrialConfig.LabelField) picks each line's default name and
            %   LineNames ("native=name" entries, default TrialConfig.LineNames)
            %   overrides it (relabelEvents). The struct (amplifier in
            %   microvolts [nSamples x nChan], Fs, t, channel names, events keyed
            %   by the final line names, digInNames = those names, ...) is the
            %   same for every reader; see EphysReader for the field list.
            arguments
                obj (1,1) EphysDataset
                opts.Files (1,:) string = string.empty(1,0)
                opts.KeepChannels (1,:) double {mustBeInteger, mustBePositive} = []
                opts.IncludeADC (1,1) logical = false
                opts.IncludeAux (1,1) logical = false
                opts.Concatenate (1,1) logical = true
                opts.ProgressFcn = []
                opts.Precision (1,1) string {mustBeMember(opts.Precision, ["double", "single"])} = "double"
                opts.LabelField (1,1) string = ""
                opts.LineNames = []
            end
            if obj.NumFiles == 0 || isempty(obj.Reader)
                obj.discoverFiles();
            end
            if isempty(obj.Reader) || obj.NumFiles == 0
                error('EphysDataset:readData:NoFiles', 'No recording files in %s', obj.Folder);
            end
            [labelField, lineNames] = obj.lineNaming(opts.LabelField, opts.LineNames);
            data = obj.Reader.readData(Files=opts.Files, KeepChannels=opts.KeepChannels, ...
                IncludeADC=opts.IncludeADC, IncludeAux=opts.IncludeAux, ...
                Concatenate=opts.Concatenate, ProgressFcn=opts.ProgressFcn, Precision=opts.Precision);
            E = EphysDataset.relabelEvents(struct('events', data.events, ...
                'digInNames', string(data.digInNames), 'digInNativeNames', string(data.digInNativeNames)), ...
                labelField, lineNames);
            data.events = E.events;
            data.digInNames = E.digInNames;
            data.digInNativeNames = E.digInNativeNames;
            data.source = struct('Folder', obj.Folder, 'Name', obj.Name);
        end

        function [labelField, lineNames] = lineNaming(obj, labelField, lineNames)
            %lineNaming  LabelField / LineNames, falling back to TrialConfig ("" / []).
            if labelField == ""
                labelField = string(obj.TrialConfig.LabelField);
            end
            if isnumeric(lineNames)
                lineNames = string.empty(1, 0);
                if isfield(obj.TrialConfig, 'LineNames')
                    lineNames = reshape(string(obj.TrialConfig.LineNames), 1, []);
                end
            end
            lineNames = reshape(string(lineNames), 1, []);
        end

        %% Dependent getters
        function f = get.BinFile(obj)
            % <binFolder>/<Name>.bin, or <Name>_ks4.bin when <Name>.bin or
            % its <Name>.json sidecar is one of the recording's own files (a
            % binary-format recording keeps its samples in <folder leaf>.bin),
            % so toBin never writes over the recording.
            stem = obj.Name;
            if obj.isRecordingFile(fullfile(obj.binFolder(), stem + [".bin" ".json"]))
                stem = stem + "_ks4";
            end
            f = fullfile(obj.binFolder(), stem + ".bin");
        end

        function n = get.NumSamples(obj)
            if isempty(obj.PerFile) || ~isfield(obj.PerFile, 'numAmplifierSamples')
                n = NaN;
                return
            end
            n = sum([obj.PerFile.numAmplifierSamples]);
        end

        function requireReader(obj, what)
            if isempty(obj.Reader)
                obj.discoverFiles();
            end
            if isempty(obj.Reader)
                error('EphysDataset:NoReader', ...
                    '%s: no registered reader recognizes %s.', what, obj.Folder);
            end
        end

        function [scale, source] = binScale(obj, dtype)
            %binScale  The .bin's units per microvolt for this recording.
            %   [SCALE, SOURCE] = ds.binScale(DTYPE) is what toBin, matrixToBin and
            %   runKilosort use when no Scale= is passed (DTYPE: the .bin's, default
            %   ds.Dtype):
            %     - ds.Scale when it is a number (SOURCE "set: ds.Scale");
            %     - else the recording's own resolution, 1 / its microvolts per
            %       stored unit (EphysReader.storageFormat), when every channel
            %       has the same one and one stored unit maps onto one unit of
            %       an int16 .bin without clipping: int16 samples, uint16 less
            %       32768 (Intan's *.rhd) or int8. The .bin then holds the
            %       recording's own integers: nothing is quantised again
            %       (SOURCE starts "native");
            %     - else DefaultScale (1/0.195), and SOURCE starts "default" and
            %       says why (floating-point samples, mixed resolutions, wider
            %       integers, a float .bin, or a reader that cannot tell).
            %   Filtering, a common reference or an artifact fill change the
            %   values, so only an unprocessed .bin is lossless.
            arguments
                obj (1,1) EphysDataset
                dtype (1,1) string = ""
            end
            if dtype == ""; dtype = obj.Dtype; end
            if isfinite(obj.Scale)
                scale = obj.Scale;
                source = "set: ds.Scale";
                return
            end
            scale = EphysDataset.DefaultScale;
            if dtype ~= "int16"
                source = "default: the .bin is " + dtype + ", so the recording's resolution needs no matching";
                return
            end
            try
                if isempty(obj.Reader); obj.discoverFiles(); end
                if isempty(obj.Reader)
                    source = "default: no reader claims the folder";
                    return
                end
                S = obj.Reader.storageFormat();
            catch ME
                source = "default: the reader cannot tell how the samples are stored (" + string(ME.message) + ")";
                return
            end
            g = double(S.gainUV);
            if isempty(g) || any(~isfinite(g)) || any(g <= 0)
                source = "default: the reader does not give the recording's resolution";
            elseif any(abs(g - g(1)) > 1e-9 * g(1))
                source = "default: the channels are stored at different resolutions";
            elseif ismember(S.class, ["single" "double"])
                source = "default: the recording stores floating-point samples";
            elseif ~((S.class == "int16" && S.offset == 0) || (S.class == "uint16" && S.offset == 32768) ...
                    || (S.class == "int8" && S.offset == 0))
                source = "default: the recording's " + S.class + " samples (offset " + S.offset + ...
                    ") do not map one-to-one onto int16";
            else
                scale = 1 / g(1);
                source = "native: one unit of the .bin is one stored unit of the recording (" + ...
                    string(g(1)) + " uV)";
            end
        end

        function p = outputFolder(obj)
            %outputFolder  Resolve OutputDir, defaulting to the dataset Folder.
            if obj.OutputDir == ""
                p = obj.Folder;
            else
                p = obj.OutputDir;
            end
        end

        function p = binFolder(obj)
            %binFolder  The folder BinFile is in: BinDir, defaulting to outputFolder().
            if obj.BinDir == ""
                p = obj.outputFolder();
            else
                p = obj.BinDir;
            end
        end

        function tf = isRecordingFile(obj, files)
            %isRecordingFile  True when any of FILES (full paths) is one of the recording's own files.
            %   The reader's Files, below Folder. See BinFile.
            tf = false;
            if isempty(obj.Files) || obj.Folder == ""; return; end
            own = EphysDataset.pathKey(fullfile(obj.Folder, obj.Files));
            tf = any(ismember(EphysDataset.pathKey(files), own));
        end

        function tf = isOwnSource(obj, folder)
            %isOwnSource  Whether FOLDER, the source folder an output recorded, is this recording's.
            %   TF = ds.isOwnSource(FOLDER) for the sourceFolder in an output's
            %   provenance (conversion / export) or the source_folder of a .bin
            %   sidecar: true when it is Folder, or ends with the dataset's
            %   DatasetKey (its folder below the project root), so outputs still
            %   count after the project moved to another drive or root. Without
            %   a key (no project, or the root itself) the folder's name is
            %   compared. False for another recording's folder: for the dataset
            %   mouse2/rec, the outputs of mouse1/rec, whose files have the same
            %   names. A version folder of copied outputs, <Name>_v<n>
            %   (EphysProject.outputFolderName), stands for the folder <Name>:
            %   the outputs in mouse1/rec_v2 came from mouse1/rec. See
            %   DatasetOutputs.
            f = EphysDataset.pathKey(folder);
            if f == EphysDataset.pathKey(obj.Folder)
                tf = true;
                return
            end
            key = EphysDataset.pathKey(obj.DatasetKey);
            if key == "" || key == "." || startsWith(key, "/") || ~isempty(regexp(key, '^[a-zA-Z]:', 'once'))
                key = string(regexp(char(EphysDataset.pathKey(obj.Folder)), '[^/]+$', 'match', 'once'));
            end
            if obj.Name ~= "" && ~isempty(regexpi(char(key), "(^|/)" + regexptranslate('escape', obj.Name) + "_v\d+$", 'once'))
                key = regexprep(key, "_v\d+$", "");   % the copy's version folder: its source is the dataset's own folder
            end
            tf = strlength(key) > 0 && (f == key || endsWith(f, "/" + key));
        end

        function dt = tracker(obj)
            %tracker  A DatasetTracker inventory of this dataset's artifacts.
            %   Scans outputFolder() (where toBin / runKilosort write, and which
            %   defaults to Folder) so callers get a uniform view of this
            %   dataset's *.bin, probe maps and kilosort4 runs without
            %   re-implementing the scans. Returns a point-in-time snapshot; call
            %   again (or dt.refresh) after writing new outputs.
            %
            %   See also DATASETTRACKER, EphysDataset.toBin, EphysDataset.runKilosort.
            out = obj.outputFolder();
            if out == "" || ~isfolder(out)
                % Output folder not created yet (e.g. a configured OutputRoot
                % whose per-dataset subfolder is written only by toBin /
                % runKilosort). No outputs exist, so return an empty inventory
                % rather than letting the DatasetTracker constructor error.
                dt = DatasetTracker();
                dt.Name = obj.Name;
                return
            end
            dt = DatasetTracker(out, Name=obj.Name, ReaderOptions=obj.ReaderOptions);
        end

        function o = outputs(obj, varargin)
            %outputs  A DatasetOutputs over this dataset's processed files.
            %   OUT = ds.outputs(Name=Value) finds the extract, spikes, behavior
            %   and NWB files, the sorted units and the manifest under
            %   outputFolder() and Folder, and loads each one when its
            %   property is read (S = OUT.Extract). Options are those of
            %   DatasetOutputs (SearchDirs, Recursive, CacheData, AutoRefresh).
            %
            %   See also DATASETOUTPUTS, EphysPipeline.outputsFor.
            o = DatasetOutputs(obj, varargin{:});
        end

        %% --- Kilosort4 output location (cheap, no scan) ------------------
        function p = kilosortDir(obj)
            %kilosortDir  Default Kilosort4 run folder (outputFolder/kilosort4).
            %   This is the folder runKilosort writes the run files and the
            %   phy/npy output into.
            p = fullfile(char(obj.outputFolder()), 'kilosort4');
        end

        function p = kilosortResultsDir(obj)
            %kilosortResultsDir  Folder that actually holds the KS4 phy output.
            %   Kilosort4's files (params.py, spike_*.npy, templates.npy,
            %   cluster_*.tsv) sit directly in kilosortDir(), so this is
            %   kilosortDir(); phy, the Review tab and hasPhyOutput go through
            %   it.
            p = obj.kilosortDir();
        end

        function p = sortRunDir(obj, sorter)
            %sortRunDir  Run folder of a sorter: where its run files and phy output go.
            %   P = ds.sortRunDir() is the folder of the dataset's Sorter,
            %   P = ds.sortRunDir(SORTER) that of SORTER: kilosortDir() for
            %   "kilosort4", else outputFolder/si_<sorter> (runSpikeInterface).
            arguments
                obj (1,1) EphysDataset
                sorter (1,1) string = obj.Sorter
            end
            if sorter == "" || sorter == "kilosort4"
                p = obj.kilosortDir();
            else
                p = fullfile(char(obj.outputFolder()), char("si_" + sorter));
            end
        end

        function p = sortingResultsDir(obj)
            %sortingResultsDir  Folder holding the sorted units for this dataset.
            %   Returns SortingDir when it is set (an explicit association, e.g.
            %   a phy-curated copy or results sorted on another machine), else
            %   the auto-discovered sortRunDir() of the dataset's Sorter (its
            %   kilosort4 folder, or si_<sorter>). Every consumer of
            %   sorted output (Review tab, phy launch, readSortedUnits,
            %   ChronuxDataset.spikes) goes through this accessor. A SortingDir
            %   that is not there is still returned (see sortingMissing).
            if obj.SortingDir ~= ""
                p = char(obj.SortingDir);
            else
                p = obj.sortRunDir();
            end
        end

        function tf = sortingMissing(obj)
            %sortingMissing  True when the hand-picked SortingDir holds no sorted output now.
            %   The association is kept (e.g. a phy-curated copy on a disk
            %   that is not connected): the steps that read sorted units
            %   report the missing folder instead of using another sort.
            tf = obj.SortingDir ~= "" && ~isfile(fullfile(obj.SortingDir, 'params.py'));
        end

        function id = unitIdentity(obj)
            %unitIdentity  Subject, recording start and key labeling this dataset's units.
            %   ID = ds.unitIdentity() is EphysDataset.nameIdentity(Name, NamePattern)
            %   (subject, recordingStart, labelSuffix) plus datasetKey (DatasetKey, else
            %   the absolute folder with forward slashes). Throws
            %   EphysDataset:unitIdentity:Pattern | :NoMatch | :Subject | :DateTime when
            %   the name cannot label units, so no unit is ever written without the
            %   recording it came from.
            id = EphysDataset.nameIdentity(obj.Name, obj.NamePattern);
            if ~id.ok
                switch id.reason
                    case "pattern";  what = "Pattern";
                    case "subject";  what = "Subject";
                    case "datetime"; what = "DateTime";
                    otherwise;       what = "NoMatch";
                end
                error("EphysDataset:unitIdentity:" + what, ...
                    'Dataset "%s": %s Rename the recording folder or change Project.NamePattern.', ...
                    obj.Name, id.message);
            end
            id.datasetKey = obj.DatasetKey;
            if id.datasetKey == ""
                id.datasetKey = EphysProject.normalizeKey(obj.Folder);
            end
            id = rmfield(id, ["ok" "reason" "message"]);
        end

        function tf = hasPhyOutput(obj)
            %hasPhyOutput  True when the sorting results dir holds a params.py
            %   (what phy needs to open). Cheap; see sortingResultsDir. For a
            %   full inventory use tracker().
            tf = isfile(fullfile(obj.sortingResultsDir(), 'params.py'));
        end

        function tf = hasKilosortResults(obj)
            %hasKilosortResults  True when the sorting results dir holds spike
            %   output (spike_clusters.npy). Cheap; see sortingResultsDir.
            tf = isfile(fullfile(obj.sortingResultsDir(), 'spike_clusters.npy'));
        end

        %% --- Dataset manifest (JSON state file in the dataset folder) ----
        function f = manifestFile(obj)
            %manifestFile  Path to this dataset's JSON manifest (in the folder).
            f = fullfile(obj.Folder, obj.Name + "_manifest.json");
        end

        function m = manifestStruct(obj)
            %manifestStruct  Snapshot of this dataset (metadata, probe, channel
            %   exclusions, .bin and Kilosort4 output state, how each output
            %   was made) ready for jsonencode.
            %   The kilosort block describes the run in sortRunDir() (the
            %   dataset's Sorter: Kilosort4 or a SpikeInterface sorter)
            %   (DatasetTracker.kilosortRunAt, as the GUI tables do). The
            %   associations (probe, sorting, behavior) are written as recorded,
            %   with "exists" saying whether their file or folder is there now.
            m = struct();
            m.schema           = EphysDataset.ManifestSchema;
            m.name             = obj.Name;
            m.folder           = obj.Folder;
            m.recording_format = obj.RecordingFormat;
            m.reader           = "";
            if ~isempty(obj.Reader); m.reader = string(obj.Reader.Kind); end
            m.updated          = string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));

            acq = "";
            if ~isnat(obj.AcqDate)
                acq = string(datetime(obj.AcqDate, 'Format', 'yyyy-MM-dd HH:mm:ss'));
            end
            m.metadata = struct( ...
                'fs', obj.Fs, 'num_channels', obj.NumChannels, ...
                'channel_numbers', {num2cell(obj.ChannelNumbers)}, ...   % hardware numbers, a list also of one: the analysis places the probe's sites with them (probeOnChannels)
                'duration_s', obj.Duration, 'num_files', obj.NumFiles, ...
                'acq_date', acq, 'files', obj.Files, ...
                'per_file', {num2cell(perFileSummary(obj.PerFile))}, 'gaps', {num2cell(reshape(obj.Gaps, 1, []))}, ...
                'dropped_channels', {num2cell(reshape(obj.DroppedChannels, 1, []))});   % lists, also of one

            % The recordings a stitched dataset joins (stitchRecordings); no
            % such block in any other dataset's manifest.
            if ~isempty(obj.Stitch); m.stitch = stitchRecord(obj.Stitch, obj.Fs); end

            probe = struct('file', obj.ProbeFile, 'exists', false, 'num_channels', NaN, ...
                'num_shanks', NaN, 'depth_um', NaN, 'notes', "");
            if obj.ProbeFile ~= "" && isfile(obj.ProbeFile)
                pm = DatasetTracker.probeMeta(DatasetTracker.readJson(obj.ProbeFile));
                probe.exists       = true;
                probe.num_channels = pm.nChan;
                probe.num_shanks   = pm.nShank;
                probe.depth_um     = pm.depth;
                probe.notes        = pm.notes;
            end
            m.probe = probe;

            m.exclude_channels = EphysDataset.formatChannelList(obj.ExcludeChannels);

            % The user's tags (a JSON array of strings, [] for none).
            m.tags = obj.Tags;

            % The user's variables (an object keyed by name, {} for none)
            % and every change to them (a list, [] for none).
            m.variables = obj.Variables;
            m.variable_history = DatasetVariables.historyCell(obj.VariableHistory);

            % Channels left out of the common reference, and whether they
            % were suggested or set by hand ("" = never set).
            m.reference_exclude = struct( ...
                'channels', EphysDataset.formatChannelList(obj.ReferenceExclude), ...
                'source', obj.ReferenceExcludeSource);

            % The local reference: each group's reference channel and the
            % channels it is subtracted from (a list, [] for none), whether it
            % is on (LocalReference), and the probe it was drawn on.
            m.local_reference = struct( ...
                'enabled', logical(EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LocalReference), ...
                'probe', obj.LocalReferenceProbe, ...
                'groups', {EphysDataset.localReferenceRecord(obj.LocalReferenceMap)});

            % Bad channels: whether a run finds them for a dataset whose
            % list was never set (ExcludeBadChannels), which (always left
            % out), where they came from ("" = never set), and the noise
            % band that suggests them.
            acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
            m.bad_channels = struct( ...
                'enabled', logical(acfg.ExcludeBadChannels), ...
                'channels', EphysDataset.formatChannelList(obj.BadChannels), ...
                'source', obj.BadChannelsSource, ...
                'low', acfg.ReferenceBadLow, 'high', acfg.ReferenceBadHigh, ...
                'excluded', EphysDataset.formatChannelList(obj.excludedChannels()));

            % The ICA components removed, where the choice came from and the
            % model it was made on; only once one of them is set, so the
            % manifests of datasets without ICA stay as they were.
            if ~isempty(obj.ICARemove) || obj.ICARemoveSource ~= "" || obj.ICAModelKey ~= ""
                m.ica = struct( ...
                    'remove', EphysDataset.formatChannelList(obj.ICARemove), ...
                    'source', obj.ICARemoveSource, ...
                    'model', obj.ICAModelKey);
            end

            % Manual artifact periods ([k x 2] seconds, recording-relative) so
            % periods marked on the Artifacts tab survive a rescan / restart.
            ma = obj.ManualArtifacts;
            if isempty(ma); ma = zeros(0, 2); end
            m.manual_artifacts = ma;

            % Detected artifacts moved by hand ([k x 4]: the detected bounds,
            % then the bounds used; see ArtifactAdjustments).
            aa = obj.ArtifactAdjustments;
            if isempty(aa); aa = zeros(0, 4); end
            m.artifact_adjustments = aa;

            m.artifacts = obj.artifactsManifest();

            m.bin =struct('file', obj.BinFile, 'exists', isfile(obj.BinFile));

            % How each output was made: the reference and settings its
            % writer applied (Processing).
            m.processing = obj.processingManifest();

            ks = struct('sorter', obj.Sorter, 'has_results', false, 'results_dir', "", ...
                'num_units', NaN, 'state', "");
            run = DatasetTracker.kilosortRunAt(obj.sortRunDir());
            if ~isempty(run)
                ks.has_results = run.HasResults;
                ks.results_dir = run.Dir;
                ks.num_units   = run.NumUnits;
                ks.state       = run.State;
            end
            m.kilosort = ks;

            % Sorted-output association (see sortingResultsDir / SortingDir).
            m.sorting = obj.sortingStruct();

            % Epsych2 behavioral session association (see BehaviorFile).
            m.behavior = obj.behaviorManifest();

            % The fields a script added (addToManifest); none, none written.
            if ~isempty(fieldnames(obj.Custom)); m.custom = obj.Custom; end
        end

        function tf = writeManifest(obj)
            %writeManifest  Write/refresh this dataset's JSON manifest on disk.
            %   Called by the app whenever metadata, the assigned probe/exclusions,
            %   or Kilosort4 output change. TF is true when it was written.
            %   A manifest file this code cannot read (not JSON, or an unknown
            %   schema such as a newer version's) is never replaced: it warns
            %   (EphysDataset:writeManifest:Kept) and leaves the file for you to
            %   fix or delete. Other failures warn too but never interrupt the
            %   caller (the manifest is a convenience, not the source of truth).
            %   The file is rewritten from this object, so what another session
            %   saved into it since this object last read or wrote it (its
            %   "updated" value and size differ from what the object noted)
            %   is read back first (mergeManifest): the editable state -
            %   tags, variables (one by one; the history keeps the rows of
            %   both), manual periods, probe, exclusions, pairing, sorting
            %   folder, the custom block (addToManifest), the records of how
            %   each output was made - is restored from the file, except
            %   what this object changed since, which stays and is saved.
            %   An object that has never read or written the file overwrites
            %   it, but for the custom block and the variables.
            tf = false;
            if obj.Folder == "" || ~isfolder(obj.Folder); return; end
            f = obj.manifestFile();
            [old, why] = EphysDataset.readManifest(f);
            if why ~= "" && why ~= "missing"
                warning('EphysDataset:writeManifest:Kept', ...
                    'Not writing the manifest of %s: %s cannot be read (%s). It is left as it is; fix or delete it.', ...
                    obj.Name, f, why);
                return
            end
            try
                if why == ""; obj.mergeManifest(old, f); end
                obj.settleSortRun();   % the record of a sort that has finished since
                m = obj.manifestStruct();
                writeJsonFile(f, m);
                obj.noteManifest(f, m);
                tf = true;
            catch ME
                warning('EphysDataset:writeManifest:Failed', ...
                    'Could not write manifest for %s: %s', obj.Name, ME.message);
            end
        end

        function [tf, why] = applyManifest(obj)
            %applyManifest  Restore the editable per-dataset state from the
            %   on-disk manifest (if present) so a re-scan recovers prior work:
            %   probe file, channel exclusions, tags (those that are not
            %   valid, or are past TagSet.MaxTags, are dropped with a warning,
            %   EphysDataset:applyManifest:Tags), manual artifact periods, the
            %   detected artifacts' bounds moved by hand, an
            %   explicit ("manual") sorting folder, the behavior file and the
            %   records of how each output was made (Processing) and the
            %   custom block (Custom, addToManifest) and the variables with their
            %   history (Variables, VariableHistory; invalid ones are dropped
            %   with a warning, EphysDataset:applyManifest:Variables). The object notes the
            %   file's "updated" value and size and the state it restored,
            %   which writeManifest compares to see that another session has
            %   saved since. The
            %   probe, sorting folder and behavior file are restored as
            %   recorded even while they are not there (an unplugged disk, a
            %   share that is down): the steps then report them missing rather
            %   than use something else, and the next writeManifest keeps them.
            %   TF is true when a manifest was found and read. WHY is "" then,
            %   and when there is none; otherwise it says why the manifest was
            %   ignored ("not valid JSON", "unknown schema ..."), with a warning
            %   (EphysDataset:applyManifest:Unreadable / :Schema). Header
            %   metadata is always re-parsed. Only the current schema
            %   (ManifestSchema) is read.
            tf = false;
            f = obj.manifestFile();
            [m, why] = EphysDataset.readManifest(f);
            if why == "missing"
                why = "";
                return
            elseif startsWith(why, "unknown schema")
                warning('EphysDataset:applyManifest:Schema', 'Ignoring manifest %s: %s.', f, why);
                return
            elseif why ~= ""
                warning('EphysDataset:applyManifest:Unreadable', 'Ignoring manifest %s: %s.', f, why);
                return
            end
            if isfield(m, 'probe') && isstruct(m.probe) && isfield(m.probe, 'file')
                pf = string(m.probe.file);
                if isscalar(pf) && pf ~= ""
                    if ~isfile(pf)   % outputs copied to another machine: the probe file copied beside them
                        [~, nm, ext] = fileparts(pf);
                        beside = fullfile(obj.outputFolder(), nm + ext);
                        if isfile(beside); pf = string(beside); end
                    end
                    obj.ProbeFile = pf;
                end
            end
            if isfield(m, 'exclude_channels')
                obj.ExcludeChannels = EphysDataset.parseChannelList(string(m.exclude_channels));
            end
            if isfield(m, 'tags')
                [t, bad] = TagSet.parse(m.tags);   % jsondecode gives an Nx1 cell, a char or []
                if numel(t) > TagSet.MaxTags       % a hand-edited file: keep the first MaxTags, as sorted
                    bad = [bad, t(TagSet.MaxTags+1:end)];
                    t = t(1:TagSet.MaxTags);
                end
                obj.Tags = t;
                if ~isempty(bad)
                    warning('EphysDataset:applyManifest:Tags', ...
                        'Manifest of %s: %d tag(s) dropped as invalid or over the limit of %d (%s); %d kept.', ...
                        obj.Name, numel(bad), TagSet.MaxTags, strjoin(string(bad), ", "), numel(t));
                end
            end
            [v, bad] = DatasetVariables.parse(fieldOrEmpty(m, 'variables'));
            obj.Variables = v;
            obj.VariableHistory = DatasetVariables.parseHistory(fieldOrEmpty(m, 'variable_history'));
            if ~isempty(bad)
                warning('EphysDataset:applyManifest:Variables', ...
                    'Manifest of %s: %d variable(s) dropped as not valid (%s); %d kept.', ...
                    obj.Name, numel(bad), strjoin(bad, ", "), numel(fieldnames(v)));
            end
            if isfield(m, 'reference_exclude') && isstruct(m.reference_exclude) ...
                    && all(isfield(m.reference_exclude, {'channels', 'source'})) ...
                    && ismember(string(m.reference_exclude.source), ["" "suggested" "manual"])
                obj.ReferenceExclude = EphysDataset.parseChannelList(string(m.reference_exclude.channels));
                obj.ReferenceExcludeSource = string(m.reference_exclude.source);
            end
            if isfield(m, 'local_reference') && isstruct(m.local_reference) && isscalar(m.local_reference) ...
                    && isfield(m.local_reference, 'groups')
                try
                    obj.LocalReferenceMap = EphysDataset.parseLocalReferenceRecord(m.local_reference.groups);
                    pf = "";
                    if isfield(m.local_reference, 'probe'); pf = string(m.local_reference.probe); end
                    if ~isscalar(pf); pf = ""; end
                    obj.LocalReferenceProbe = pf;
                catch ME
                    warning('EphysDataset:applyManifest:LocalReference', ...
                        'Manifest of %s: the local reference cannot be read (%s); it is left unset.', ...
                        obj.Name, ME.message);
                    obj.LocalReferenceMap = struct('reference', {}, 'channels', {});
                    obj.LocalReferenceProbe = "";
                end
            end
            if isfield(m, 'bad_channels') && isstruct(m.bad_channels) ...
                    && all(isfield(m.bad_channels, {'channels', 'source'})) ...
                    && ismember(string(m.bad_channels.source), ["" "suggested" "manual"])
                obj.BadChannels = EphysDataset.parseChannelList(string(m.bad_channels.channels));
                obj.BadChannelsSource = string(m.bad_channels.source);
            end
            % The ICA choice; none when the block is not there (written
            % only once something is set), so a choice another session
            % cleared is cleared here too (mergeManifest).
            obj.ICARemove = double.empty(1, 0);
            obj.ICARemoveSource = "";
            obj.ICAModelKey = "";
            if isfield(m, 'ica') && isstruct(m.ica) && isscalar(m.ica) ...
                    && all(isfield(m.ica, {'remove', 'source', 'model'})) ...
                    && isscalar(string(m.ica.source)) && ismember(string(m.ica.source), ["" "suggested" "manual"]) ...
                    && isscalar(string(m.ica.model))
                obj.ICARemove = EphysDataset.parseChannelList(m.ica.remove);
                obj.ICARemoveSource = string(m.ica.source);
                obj.ICAModelKey = string(m.ica.model);
            end
            if isfield(m, 'manual_artifacts')
                ma = m.manual_artifacts;
                if isempty(ma)
                    ma = zeros(0, 2);
                elseif isnumeric(ma) && isvector(ma) && numel(ma) == 2
                    ma = double(ma(:)).';           % jsondecode collapsed 1x2
                elseif isnumeric(ma)
                    ma = double(ma);
                else
                    ma = zeros(0, 2);
                end
                if size(ma, 2) == 2
                    obj.ManualArtifacts = ma;
                end
            end
            if isfield(m, 'artifact_adjustments')
                aa = m.artifact_adjustments;
                if isnumeric(aa) && isvector(aa) && numel(aa) == 4
                    aa = double(aa(:)).';           % jsondecode collapsed 1x4
                elseif isnumeric(aa) && size(aa, 2) == 4
                    aa = double(aa);
                else
                    aa = zeros(0, 4);
                end
                obj.ArtifactAdjustments = aa;
            end
            if isfield(m, 'sorting') && isstruct(m.sorting) ...
                    && isfield(m.sorting, 'source') && isfield(m.sorting, 'results_dir')
                if string(m.sorting.source) == "manual"
                    sd = string(m.sorting.results_dir);
                    if isscalar(sd) && sd ~= ""; obj.SortingDir = sd; end
                end
            end
            if isfield(m, 'behavior') && isstruct(m.behavior) && isfield(m.behavior, 'file')
                bf = string(m.behavior.file);
                if isscalar(bf) && bf ~= ""; obj.BehaviorFile = bf; end
            end
            if isfield(m, 'behavior') && isstruct(m.behavior) && isfield(m.behavior, 'pairing')
                obj.TrialPairing = EphysDataset.normalizeTrialPairing(m.behavior.pairing);
            end
            if isfield(m, 'processing') && isstruct(m.processing) && isscalar(m.processing)
                p = EphysDataset.emptyProcessing();
                for k = string(fieldnames(p)).'
                    if isfield(m.processing, k) && isstruct(m.processing.(k)) && isscalar(m.processing.(k))
                        r = m.processing.(k);
                        if isfield(r, 'exists'); r = rmfield(r, 'exists'); end   % worked out at each write
                        p.(k) = r;
                    end
                end
                obj.Processing = p;
            end
            if isfield(m, 'custom') && isstruct(m.custom) && isscalar(m.custom)
                obj.Custom = m.custom;
            else
                obj.Custom = struct();   % none, or "custom": [] in a hand-edited file
            end
            obj.noteManifest(f, m);
            tf = true;
        end

        function f = artifactsFile(obj)
            %artifactsFile  Path of the artifact-interval file (<outputFolder>/<Name>_artifacts.json).
            %   Written by EphysPipeline.artifactIntervalsFor when
            %   Artifacts.CacheIntervals is on; it is not there otherwise.
            f = fullfile(obj.outputFolder(), obj.Name + "_artifacts.json");
        end

        function s = artifactsManifest(obj)
            %artifactsManifest  Manifest block describing the dataset's artifacts.
            %   file / exists / created / detected / detected_s come from the
            %   artifact-interval file (artifactsFile): the number of
            %   automatically detected artifacts and their total length in
            %   seconds, null when there is no readable file. manual and
            %   adjusted count the manual periods and the detected artifacts
            %   moved by hand. handling is ArtifactHandling (null before a
            %   config is applied). The intervals themselves stay in the file.
            f = obj.artifactsFile();
            s = struct('file', f, 'exists', isfile(f), 'created', "", ...
                'detected', NaN, 'detected_s', NaN, ...
                'manual', size(obj.ManualArtifacts, 1), ...
                'adjusted', size(obj.ArtifactAdjustments, 1), ...
                'handling', []);
            if s.exists
                c = readJsonFile(f, ErrorOnFail=false);
                if isstruct(c) && isfield(c, 'intervals')
                    iv = double(reshape(c.intervals, [], 2));
                    s.detected   = size(iv, 1);
                    s.detected_s = sum(iv(:, 2) - iv(:, 1));
                    if isfield(c, 'created'); s.created = string(c.created); end
                end
            end
            if isstruct(obj.ArtifactHandling)
                s.handling = obj.ArtifactHandling;
            end
        end

        function s = processingManifest(obj)
            %processingManifest  Manifest block: how each output was made (Processing).
            %   Every record as its writer made it ([] for one not written
            %   yet), each that names a file with exists: whether its file
            %   (signals: every one of its files; sorting: its results
            %   folder) is there now.
            s = obj.Processing;
            for k = string(fieldnames(s)).'
                r = s.(k);
                if ~isstruct(r) || ~isscalar(r); s.(k) = []; continue; end
                if isfield(r, 'files')
                    f = string(r.files);
                    r.exists = ~isempty(f) && all(isfile(f));
                elseif isfield(r, 'file')
                    r.exists = isfile(string(r.file));
                elseif isfield(r, 'results_dir')
                    r.exists = isfolder(string(r.results_dir));
                end
                s.(k) = r;
            end
        end

        function r = referenceInfo(obj, opts)
            %referenceInfo  The common reference the dataset's streamed reads subtract.
            %   R = ds.referenceInfo(Until=STEP) is that of a read that
            %   stops before STEP (readChunkUV's Until): what a step that
            %   is not placed before STEP in DenoiseOrder would add is left
            %   out, as though it were off. Until="Detection" is what the
            %   automatic artifact detection reads through.
            %
            %   R = ds.referenceInfo(): mode ("none" | "car" | "cmr",
            %   ArtifactConfig.Reference) and channels (the 1-based channels
            %   it is taken over, referenceChannels; none for "none"). While
            %   ArtifactConfig.LocalReference is on, also
            %   local: the LocalReferenceMap subtracted first (absent while it
            %   is off, so the records of the other references stay as they
            %   were). What readChunkUV and readWindowUV subtract, so what
            %   toBin's .bin and spikesToMat's detections carry. While
            %   ArtifactConfig.ICA.Enabled is on, also ica: the ICA
            %   projection taken out at its place in DenoiseOrder (icaRecord,
            %   with UR and AR, so the file alone rebuilds it); absent while
            %   it is off, so the records, the .bin's fingerprint and the
            %   caches made without it stay as they were. While
            %   ArtifactConfig.LineNoise.Enabled is on, also lineNoise: its
            %   options (ArtifactConfig.LineNoise); and while the steps
            %   that act do not take their default order, order: that
            %   order (denoiseOrderKey, "ICA>LineNoise", ...). Each absent
            %   otherwise, for the same reason.
            arguments
                obj (1,1) EphysDataset
                opts.Until (1,1) string = ""
            end
            acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
            pre = EphysDataset.DenoiseSteps;   % every step, as it is on or off
            if opts.Until ~= ""
                pre = obj.denoiseSteps(Until=opts.Until);   % the steps that act before it
            end
            mode = "none";
            if any(pre == "Reference")
                mode = obj.referenceMode();
            end
            r = struct('mode', char(mode), 'channels', double.empty(1, 0));
            if mode ~= "none"
                r.channels = obj.referenceChannels();
            end
            if any(pre == "Reference") && obj.localReferenceOn()
                r.local = obj.LocalReferenceMap;
            end
            if any(pre == "ICA") && obj.icaOn()
                r.ica = obj.icaRecord();
            end
            if any(pre == "LineNoise") && isequal(acfg.LineNoise.Enabled, true)
                r.lineNoise = acfg.LineNoise;
            end
            k = EphysDataset.denoiseOrderKey(EphysDataset.configBefore(acfg, opts.Until));
            if k ~= ""
                r.order = k;
            end
        end

        function recordDetection(obj, settings, auto, ref, opts)
            %recordDetection  Note in Processing.artifacts how the automatic artifact detection ran.
            %   ds.recordDetection(SETTINGS, AUTO, REF, Name=Value): SETTINGS
            %   the detector settings as run (detectionSettings, with any
            %   per-call overrides), AUTO the [k x 2] periods it found, REF
            %   the common reference the detection read through
            %   (referenceInfo). Options: File (the interval cache it is kept
            %   in, "" for none), Created (when it was found; default now),
            %   RunId (the pipeline run), StartedAt (when the detection
            %   started), Provenance (the writer's ephysProvenance) and
            %   Capture (false for a detection read back from its cache:
            %   no new file), for setProcessing. artifactIntervals calls it, and
            %   EphysPipeline.artifactIntervalsFor for a detection read
            %   from its cache.
            arguments
                obj (1,1) EphysDataset
                settings (1,1) struct
                auto (:,2) double
                ref (1,1) struct
                opts.File (1,1) string = ""
                opts.Created (1,1) string = string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'))
                opts.RunId (1,1) string = ""
                opts.StartedAt (1,1) datetime = NaT
                opts.Provenance = []
                opts.Capture (1,1) logical = true
            end
            key = "file";
            if opts.File == ""; key = ""; end
            r = EphysDataset.processingRecord(key, opts.File, struct('runId', opts.RunId), settings);
            r.created = opts.Created;
            r.reference = EphysDataset.referenceRecord(ref);
            r.channels = EphysDataset.formatChannelList(setdiff(1:obj.NumChannels, obj.excludedChannels()));
            r.detected = size(auto, 1);
            r.detected_s = sum(auto(:, 2) - auto(:, 1));
            obj.setProcessing("artifacts", r, StartedAt=opts.StartedAt, Provenance=opts.Provenance, ...
                Capture=opts.Capture);
        end

        function s = behaviorManifest(obj)
            %behaviorManifest  Manifest block for the associated Epsych2 session.
            %   file (as recorded, even while it is not there), exists,
            %   subject, start_time, n_trials (only Info is read, once while the
            %   file's size and time stay the same; any read
            %   failure leaves the summary fields empty) and pairing (the
            %   recorded TrialPairing, [] when none).
            s = struct('file', obj.BehaviorFile, 'exists', false, 'subject', "", 'start_time', "", ...
                'n_trials', NaN, 'pairing', []);
            if ~isempty(obj.TrialPairing); s.pairing = obj.TrialPairing; end
            if obj.BehaviorFile == "" || ~isfile(obj.BehaviorFile); return; end
            s.exists = true;
            try
                L = dir(obj.BehaviorFile);
                stamp = sprintf('%d|%.9f', L(1).bytes, L(1).datenum);
                cache = obj.BehaviorMetaCache;
                if isstruct(cache) && cache.file == obj.BehaviorFile && strcmp(cache.stamp, stamp)
                    meta = cache.meta;   % the file is as it was when it was read
                else
                    meta = epsychSessionMeta(obj.BehaviorFile);
                    obj.BehaviorMetaCache = struct('file', obj.BehaviorFile, 'stamp', stamp, 'meta', meta);
                end
                s.subject  = meta.subject;
                s.n_trials = meta.nTrials;
                if ~isnat(meta.startTime)
                    s.start_time = string(datetime(meta.startTime, 'Format', 'yyyy-MM-dd HH:mm:ss'));
                end
            catch ME
                warning('EphysDataset:writeManifest:BehaviorMeta', ...
                    'Cannot read the session details of %s (%s); the manifest leaves them blank.', ...
                    obj.BehaviorFile, ME.message);
            end
        end

        function s = sortingStruct(obj)
            %sortingStruct  Manifest block describing the sorted-output association.
            %   results_dir  SortingDir when set (as recorded, even while it is
            %                not there), else the Sorter's run folder
            %                (sortRunDir: kilosort4, or si_<sorter>) once it holds
            %                params.py ("" before)
            %   source       "manual" when SortingDir is set, else "auto"
            %   exists       true when results_dir holds params.py
            %   curated      true when phy saved the unit labels there
            %                (EphysDataset.phyCurated)
            %   num_units    rows of the label table (NaN when none)
            %   updated      modification time of spike_clusters.npy ("" if none)
            s = struct('results_dir', "", 'source', "auto", 'exists', false, 'curated', false, ...
                'num_units', NaN, 'updated', "");
            if obj.SortingDir ~= ""
                s.source = "manual";
                s.results_dir = obj.SortingDir;
            end
            p = obj.sortingResultsDir();
            if ~isfile(fullfile(p, 'params.py')); return; end
            s.results_dir = string(p);
            s.exists = true;
            s.curated = EphysDataset.phyCurated(p);
            grp = fullfile(p, 'cluster_group.tsv');
            if ~s.curated && isfile(fullfile(p, 'cluster_KSLabel.tsv'))
                grp = fullfile(p, 'cluster_KSLabel.tsv');
            end
            if isfile(grp)
                try
                    lines = splitlines(strtrim(string(fileread(grp))));
                    s.num_units = max(numel(lines) - 1, 0);   % minus header
                catch ME
                    warning('EphysDataset:writeManifest:UnitCount', ...
                        'Cannot read %s (%s); the manifest gives no unit count.', grp, ME.message);
                end
            end
            spk = dir(fullfile(p, 'spike_clusters.npy'));
            if ~isempty(spk)
                s.updated = string(datetime(spk.datenum, 'ConvertFrom', 'datenum', ...
                    'Format', 'yyyy-MM-dd HH:mm:ss'));
            end
        end
    end

    methods (Access = private)
        function tf = metadataFromOutputs(obj)
            %metadataFromOutputs  Header metadata from the pipeline outputs in Folder.
            %   For a folder no reader claims. TF is true when Folder holds an
            %   output of this dataset: a .mat, .npz or .nwb named after it
            %   (Name, then "_", "-", "." or a space, as DatasetOutputs finds
            %   them) or a sort (a kilosort4 or si_<sorter> folder with
            %   params.py, or the sorted output in SortingDir). Fs,
            %   NumChannels, ChannelNames and Duration then come from the
            %   info that toMat saves with the derived signals (origFs, the
            %   amplifier channel labels, a signal's nSamples / Fs); without
            %   one they are left as they are. Only the info variable is read.
            tf = false;
            if obj.Folder == "" || ~isfolder(obj.Folder); return; end
            L = dir(obj.Folder);
            names = string({L(~[L.isdir]).name});
            own = ~cellfun('isempty', regexpi(cellstr(names), ...
                "^" + regexptranslate('escape', obj.Name) + "([_\-. ].*)?\.(mat|npz|nwb)$", 'once'));
            runs = L([L.isdir] & (strcmpi({L.name}, 'kilosort4') | startsWith({L.name}, 'si_', 'IgnoreCase', true)));
            sorted = any(arrayfun(@(r) isfile(fullfile(r.folder, r.name, 'params.py')), runs));
            tf = any(own) || sorted || obj.hasPhyOutput();
            mats = names(own & endsWith(names, ".mat", 'IgnoreCase', true));
            % A per-signal extract (<Name><Suffix>_<TYPE>.mat) first: it holds info.
            perSignal = ~cellfun('isempty', regexpi(cellstr(mats), ...
                "_(" + strjoin(DatasetOutputs.SignalTypes, "|") + ")\.mat$", 'once'));
            mats = [mats(perSignal), mats(~perSignal)];
            ws = warning('off', 'MATLAB:load:variableNotFound');
            restore = onCleanup(@() warning(ws));
            for f = mats
                try
                    S = load(fullfile(obj.Folder, f), 'info');
                catch
                    continue   % unreadable: the next file may hold it
                end
                if ~isfield(S, 'info') || ~isstruct(S.info) || ~isfield(S.info, 'origFs'); continue; end
                I = S.info;
                obj.Fs = double(I.origFs);
                if isfield(I, 'labels')
                    obj.ChannelNames = reshape(string(I.labels), 1, []);
                    obj.NumChannels = numel(obj.ChannelNames);
                end
                for sig = DatasetOutputs.SignalTypes
                    if isfield(I, sig) && isstruct(I.(sig)) && all(isfield(I.(sig), {'nSamples', 'Fs'}))
                        obj.Duration = double(I.(sig).nSamples) / double(I.(sig).Fs);
                        break
                    end
                end
                return
            end
        end

        function mergeManifest(obj, m, f)
            %mergeManifest  Read back what another session saved into the manifest.
            %   obj.mergeManifest(M, FILE), M the decoded manifest in FILE,
            %   before writeManifest rewrites it. When the file's stamp is
            %   the one this object noted when it last read or wrote it,
            %   nothing has changed behind its back and nothing is done.
            %   Otherwise the file's state is restored (applyManifest) and
            %   every editable property this object changed since it last
            %   read or wrote the file (EditableProperties) is put back, a
            %   record of Processing by record: the other session's edits
            %   stay unless this object changed the same thing. A probe,
            %   sorting folder or behavior file the other session cleared
            %   (applyManifest only sets them) is cleared here too; one the
            %   file never held (given to the constructor) stays.
            %   An object that has never read or written the file keeps its
            %   state, but takes the custom block when it has none.
            seen = obj.ManifestSeen;
            if isempty(seen)
                if isempty(fieldnames(obj.Custom)) && isfield(m, 'custom') && isstruct(m.custom) && isscalar(m.custom)
                    obj.Custom = m.custom;
                end
                if isempty(fieldnames(obj.Variables)) && isempty(obj.VariableHistory)
                    obj.Variables = DatasetVariables.parse(fieldOrEmpty(m, 'variables'));
                    obj.VariableHistory = DatasetVariables.parseHistory(fieldOrEmpty(m, 'variable_history'));
                end
                return
            end
            if manifestStamp(f, m) == seen.stamp; return; end
            mine = editableState(obj);
            obj.applyManifest();
            links = manifestLinks(m);
            for name = intersect(string(fieldnames(links)), string(fieldnames(seen.links))).'
                if links.(name) == "" && seen.links.(name) ~= ""; obj.(name) = ""; end
            end
            for name = string(fieldnames(mine)).'
                if name == "Processing"
                    for k = string(fieldnames(mine.Processing)).'
                        if ~isequaln(mine.Processing.(k), seen.state.Processing.(k))
                            obj.Processing.(k) = mine.Processing.(k);
                        end
                    end
                elseif name == "Variables"
                    % Variable by variable: the file's, but for those this
                    % object made, changed or removed since.
                    v = obj.Variables;
                    for k = unique([DatasetVariables.names(mine.Variables), DatasetVariables.names(seen.state.Variables)], 'stable')
                        a = []; b = [];
                        if isfield(mine.Variables, k); a = mine.Variables.(k); end
                        if isfield(seen.state.Variables, k); b = seen.state.Variables.(k); end
                        if isequaln(a, b); continue; end
                        if isempty(a)
                            if isfield(v, k); v = rmfield(v, k); end
                        else
                            v.(k) = a;
                        end
                    end
                    obj.Variables = v;
                elseif name == "VariableHistory"
                    % The rows this object added since go after the file's.
                    new = mine.VariableHistory(numel(seen.state.VariableHistory) + 1:end);
                    h = obj.VariableHistory;
                    for k = 1:numel(new)
                        if ~any(arrayfun(@(r) isequaln(r, new(k)), h)); h(end+1, 1) = new(k); end %#ok<AGROW>
                    end
                    obj.VariableHistory = h;
                elseif ~isequaln(mine.(name), seen.state.(name))
                    obj.(name) = mine.(name);
                end
            end
        end

        function settleSortRun(obj, result)
            %settleSortRun  Take the record of a sort run that has ended into Processing.sorting.
            %   obj.settleSortRun() looks in the run folders of the dataset's
            %   sorters for the SortRecordFile launchSorting left. A run that
            %   has finished ("done", sortRunLive) gives its record to
            %   Processing.sorting; one that failed or was stopped records
            %   nothing; one still going is left for later. The file goes
            %   with a run that has ended, and so does the sort lock
            %   (RunLock). writeManifest calls it, so whoever writes the
            %   manifest after the run adopts the record.
            %   obj.settleSortRun(RESULT) settles the run of RESULT (a
            %   launchSorting result with a processing field) at once, from
            %   the record in memory, without waiting for the live check.
            if nargin > 1
                if ~isfield(result, 'processing') || isempty(result.processing); return; end
                if EphysDataset.sortRunState(result.statusFile) == "done"
                    obj.setProcessing("sorting", result.processing);
                end
                f = fullfile(fileparts(char(result.statusFile)), char(EphysDataset.SortRecordFile));
                if isfile(f); delete(f); end
                RunLock.releaseEnded(obj);
                return
            end
            folders = unique(string({obj.sortRunDir(), obj.sortRunDir("kilosort4")}));
            for folder = folders
                f = fullfile(folder, EphysDataset.SortRecordFile);
                if ~isfile(f); continue; end
                rec = readJsonFile(f, ErrorOnFail=false);
                if ~(isstruct(rec) && all(isfield(rec, {'status_file', 'record'})))
                    delete(f);
                    continue
                end
                state = sortRunLive(string(rec.status_file));
                if state == "running"; continue; end
                if state == "done" && isstruct(rec.record) && isscalar(rec.record)
                    r = rec.record;
                    if isfield(r, 'exists'); r = rmfield(r, 'exists'); end   % worked out at each write
                    obj.setProcessing("sorting", r);
                end
                delete(f);
                RunLock.releaseEnded(obj);
            end
        end

        function noteManifest(obj, f, m)
            %noteManifest  Note the manifest FILE (decoded or written as M) as this object has it.
            obj.ManifestSeen = struct('stamp', manifestStamp(f, m), 'state', editableState(obj), 'links', manifestLinks(m));
        end

        function [session, known] = associatedSession(obj)
            %associatedSession  The Epsych2 session this dataset names ("" = none).
            %   SESSION is BehaviorFile. An object that has not read or
            %   written its manifest may have none only because nobody told
            %   it: SESSION is then what the manifest on disk records, and
            %   KNOWN is false when there is no manifest to say.
            session = obj.BehaviorFile;
            known = true;
            if session ~= "" || ~isempty(obj.ManifestSeen); return; end
            [m, why] = EphysDataset.readManifest(obj.manifestFile());
            known = why == "";
            f = fieldOrEmpty(fieldOrEmpty(m, 'behavior'), 'file');
            if (ischar(f) || isstring(f)) && isscalar(string(f)); session = string(f); end
        end

        function why = otherSession(obj, b)
            %otherSession  Why a behavior struct is not of the session the dataset names now ("" = it is).
            %   WHY = obj.otherSession(B) compares B.file, the session the
            %   behavior file was made from ("": a TDT block's epocs), with
            %   associatedSession. The same file name in another folder is
            %   the same session, copied or moved, unless both start times
            %   are known and differ. "" too when it cannot be told (B
            %   names no file, or the dataset has no manifest and no
            %   BehaviorFile). WHY = obj.otherSession([]), for a dataset
            %   without a behavior file, says when it has no trials at all.
            why = "";
            [session, known] = obj.associatedSession();
            if ~known; return; end
            if isempty(b)
                if session == "" && obj.behaviorSource() == ""; why = "no session is associated with the dataset"; end
                return
            end
            if ~isstruct(b) || ~isscalar(b) || ~isfield(b, 'file') || ~isscalar(string(b.file)); return; end
            made = string(b.file);
            if ismissing(made) || made == session; return; end
            if session == ""
                why = "it was made from the session " + made + ", and no session is associated with the dataset now" + ...
                    " (a script that set BehaviorFile itself saves it with writeManifest)";
                return
            elseif made == ""
                why = "it was made from the recording's own epocs, and the dataset is associated with " + session + " now";
                return
            end
            leaf = @(p) lower(regexp(p, '[^\\/]+$', 'match', 'once'));
            if leaf(made) == leaf(session)
                t = "";
                if isfield(b, 'startTime') && isdatetime(b.startTime) && isscalar(b.startTime) && ~isnat(b.startTime)
                    t = string(datetime(b.startTime, 'Format', 'yyyy-MM-dd HH:mm:ss'));
                end
                current = obj.behaviorManifest().start_time;   % "" without BehaviorFile's file
                if t == "" || current == "" || t == current; return; end
            end
            why = "it was made from the session " + made + ", and the dataset is associated with " + session + " now";
        end
    end

    methods (Static)
        % --- static methods defined in separate files in this @-folder ---
        [stopped, message] = stopSortRun(statusFile)
        n = sortRunProcesses(statusFiles)
        [sorters, info] = spikeInterfaceSorters(opts)
        [P, info] = probeOnChannels(P, channelNumbers)

        function fmt = detectFormat(folder, opts)
            %detectFormat  RecordingFormat of the reader that claims FOLDER.
            %   "traditional" | "one-file-per-signal" | "one-file-per-channel"
            %   (IntanReader), "binary" (BinaryReader), "openephys-binary" |
            %   "openephys-legacy" | "openephys-nwb" (OpenEphysReader), "tdt"
            %   (TDTReader), or "unknown" when no registered reader recognizes
            %   the folder.
            %   ReaderOptions= passes the reader options.
            arguments
                folder (1,1) string
                opts.ReaderOptions struct = struct()
            end
            r = EphysReader.forFolder(folder, Options=opts.ReaderOptions);
            if isempty(r)
                fmt = "unknown";
            else
                fmt = r.RecordingFormat;
            end
        end

        function cfg = defaultArtifactConfig()
            %defaultArtifactConfig  Default automatic artifact-detection settings.
            %   Used to initialize ArtifactConfig. RmsWindowMs/MergeGapMs/PadMs
            %   are in milliseconds (converted to samples with Fs at run time);
            %   RmsWindowMs NaN means "auto" (~1 ms).
            %   Filter/FilterType/FilterCutoff/FilterOrder make the detector run
            %   on a filtered view of each chunk (e.g. high-pass 300 Hz) instead
            %   of broadband; they apply everywhere the config is consulted
            %   (artifactIntervals, analyzeArtifacts, the Visualize overlay).
            %   CommonModeUnreferenced/CommonModeThreshold: under a common
            %   reference the automatic detection also flags the samples where
            %   the unreferenced recording's mean across the channels that take
            %   part exceeds the threshold (artifactIntervals; the reference
            %   removes a broad artifact from the signals that take it, not
            %   from the ones derived without it).
            %   Fill/NoiseBandHz/NoiseSeed say how the flagged periods are
            %   erased rather than which ones they are: by default with
            %   Gaussian noise matched to the recording's own noise level
            %   (noiseLevels), because Kilosort4 reads a block of zeros across
            %   every channel as a signal discontinuity - its whitening,
            %   threshold and drift estimates all assume continuous noise.
            %   Reference/ReferenceBadLow/ReferenceBadHigh set the common
            %   reference subtracted from every read at its place in
            %   DenoiseOrder (applyReference; last by default): "none", "car" (mean) or "cmr" (median) of
            %   the channels whose noise floor lies within [Low High] times
            %   the median across channels (suggestReferenceExclude). The
            %   pipeline sets them from its config's Reference section
            %   (Mode, BadLow, BadHigh; EphysPipelineConfig.artifactConfig).
            %   LocalReference
            %   (Reference.Local) subtracts the dataset's LocalReferenceMap
            %   first, a reference channel per shank or per probe
            %   (applyLocalReference); the common reference is then taken
            %   over the locally referenced channels. ICA (defaultICA; the
            %   config's ICA section) takes the dataset's ICA components
            %   ICARemove out of the recording (prepareICA, applyICA).
            %   LineNoise (defaultLineNoise; the config's LineNoise
            %   section) removes the mains interference (removeLineNoise).
            %   DenoiseOrder (the config's Denoise.Order) is the order the
            %   three take in every read (applyDenoise), with "Detection",
            %   the automatic detection, at the place it reads the
            %   recording: a permutation of DefaultDenoiseOrder, by default
            %   the line noise, then ICA, then the local and the common
            %   reference, then the detection (checkDenoiseOrder).
            cfg = struct( ...
                'Reference',    "none", ...  % "none" | "car" (mean) | "cmr" (median)
                'ReferenceBadLow',  0.3, ... % x median noise: quieter channels are left out of the reference
                'ReferenceBadHigh', 2, ...   % x median noise: noisier channels are left out of the reference
                'LocalReference', false, ... % subtract LocalReferenceMap (a channel per shank / probe) before Reference
                'ExcludeBadChannels', false, ... % find BadChannels (noise floor outside [ReferenceBadLow ReferenceBadHigh]) for a dataset whose list was never set; BadChannels are left out of every step either way
                'Enabled',      false, ...   % toBin blanks only when true
                'Method',       "rms", ...   % running-RMS amplitude deviation
                'Threshold',    9, ...       % robust SDs above per-channel baseline
                'RmsWindowMs',  NaN, ...     % ms; NaN = auto (~1 ms)
                'MergeGapMs',   0, ...       % ms; stitch gaps <= this
                'MinChannels',  2, ...       % channels exceeding simultaneously
                'PadMs',        0, ...       % ms to expand each flagged run
                'Filter',       false, ...   % detect on a filtered view
                'FilterType',   "highpass", ...
                'FilterCutoff', 300, ...     % Hz (scalar, or [lo hi] for bandpass)
                'FilterOrder',  4, ...
                'CommonModeUnreferenced', true, ... % under a reference, also flag the unreferenced recording's common mode (artifactIntervals)
                'CommonModeThreshold',    1500, ... % uV: that test's threshold
                'Fill',         "noise", ... % "noise" (Gaussian) | "zero"
                'NoiseBandHz',  300, ...     % Hz; band the noise level is measured in (0 = broadband)
                'NoiseSeed',    0, ...       % RNG seed for the fill (NaN = a new draw each run)
                'ICA',          EphysDataset.defaultICA(), ...   % ICA denoising (prepareICA, applyICA)
                'LineNoise',    EphysDataset.defaultLineNoise(), ...   % mains interference removed (removeLineNoise)
                'DenoiseOrder', EphysDataset.DefaultDenoiseOrder);   % the order of the line noise, ICA, the reference (applyDenoise) and the detection's read
        end

        function c = defaultLineNoise()
            %defaultLineNoise  The line-noise options (ArtifactConfig.LineNoise; the config's LineNoise section).
            %   Enabled (false): every denoised read removes the mains
            %   interference (applyDenoise, removeLineNoise), at its place
            %   in DenoiseOrder. Hz: the nominal line frequency (60; 50 in
            %   Europe). Harmonics: those removed (1 = Hz itself).
            %   WindowSec, MaxDeviationHz, Tracking ("window" | "global" |
            %   "fixed"), SmoothWindows (odd), PerChannel, Gate ("soft" |
            %   "hard" | "none") and MinSNR (dB) are removeLineNoise's.
            c = struct( ...
                'Enabled',        false, ...
                'Hz',             60, ...      % the nominal line frequency (50 in Europe)
                'Harmonics',      1:3, ...     % 1 = Hz itself
                'WindowSec',      2, ...       % the fit window
                'MaxDeviationHz', 0.25, ...    % how far the line may be from Hz
                'Tracking',       "window", ...  % "window" | "global" | "fixed"
                'SmoothWindows',  5, ...       % odd: running median of the window frequencies
                'PerChannel',     false, ...   % one frequency for all channels
                'Gate',           "soft", ...  % "soft" | "hard" | "none"
                'MinSNR',         6);          % dB: the "hard" gate's threshold
        end

        function c = normalizeLineNoise(c)
            %normalizeLineNoise  The line-noise options (ArtifactConfig.LineNoise) filled from defaultLineNoise.
            %   Field by field (unknown fields are dropped); Enabled and
            %   PerChannel as logical, Tracking and Gate as strings when
            %   they convert. Nothing is refused here: lineNoiseProblem
            %   names a value out of its range.
            d = EphysDataset.defaultLineNoise();
            if isstruct(c) && isscalar(c)
                for f = string(fieldnames(d)).'
                    if isfield(c, f); d.(f) = c.(f); end
                end
            end
            c = d;
            for f = ["Enabled" "PerChannel"]
                v = c.(f);
                if isscalar(v) && (islogical(v) || isnumeric(v)) && ismember(double(v), [0 1])
                    c.(f) = logical(v);
                end
            end
            for f = ["Tracking" "Gate"]
                try
                    c.(f) = string(c.(f));
                catch
                end
            end
        end

        function [msg, field] = lineNoiseProblem(c)
            %lineNoiseProblem  What is wrong with the line-noise options C, "" when nothing.
            %   [MSG, FIELD] = EphysDataset.lineNoiseProblem(C): the first
            %   value out of its range (Hz more than 0, Harmonics whole
            %   numbers of 1 or more, WindowSec more than 0,
            %   MaxDeviationHz 0 or more, Tracking "window", "global" or
            %   "fixed", SmoothWindows odd and 1 or more, Gate "soft",
            %   "hard" or "none", MinSNR a number) and its field name; ""
            %   for both when there is none. The config's validate and the
            %   reads (applyDenoise) ask it.
            c = EphysDataset.normalizeLineNoise(c);
            num = @(v) isnumeric(v) && isscalar(v) && isreal(v);
            msg = "";
            field = "";
            if ~(num(c.Hz) && isfinite(c.Hz) && c.Hz > 0)
                field = "Hz"; msg = "Hz must be a positive line frequency in Hz (60, or 50).";
            elseif ~(isnumeric(c.Harmonics) && ~isempty(c.Harmonics) && all(isfinite(c.Harmonics(:))) ...
                    && all(c.Harmonics(:) >= 1 & c.Harmonics(:) == round(c.Harmonics(:))))
                field = "Harmonics"; msg = "Harmonics must be positive whole numbers (1 = the line itself).";
            elseif ~(num(c.WindowSec) && isfinite(c.WindowSec) && c.WindowSec > 0)
                field = "WindowSec"; msg = "WindowSec must be a positive number of seconds.";
            elseif ~(num(c.MaxDeviationHz) && isfinite(c.MaxDeviationHz) && c.MaxDeviationHz >= 0)
                field = "MaxDeviationHz"; msg = "MaxDeviationHz must be 0 or more Hz.";
            elseif ~(isstring(c.Tracking) && isscalar(c.Tracking) && ismember(c.Tracking, ["window" "global" "fixed"]))
                field = "Tracking"; msg = "Tracking must be ""window"", ""global"" or ""fixed"".";
            elseif ~(num(c.SmoothWindows) && isfinite(c.SmoothWindows) && c.SmoothWindows >= 1 && mod(c.SmoothWindows, 2) == 1)
                field = "SmoothWindows"; msg = "SmoothWindows must be an odd number of windows.";
            elseif ~(isstring(c.Gate) && isscalar(c.Gate) && ismember(c.Gate, ["soft" "hard" "none"]))
                field = "Gate"; msg = "Gate must be ""soft"", ""hard"" or ""none"".";
            elseif ~(num(c.MinSNR) && ~isnan(c.MinSNR))
                field = "MinSNR"; msg = "MinSNR must be a number of dB.";
            end
        end

        function args = lineNoiseArgs(c)
            %lineNoiseArgs  The line-noise options C as removeLineNoise's name-value arguments (all but Fs and Exclude).
            c = EphysDataset.normalizeLineNoise(c);
            args = {'LineHz', c.Hz, 'Harmonics', c.Harmonics, 'WindowSec', c.WindowSec, ...
                'MaxDeviationHz', c.MaxDeviationHz, 'Tracking', c.Tracking, 'SmoothWindows', c.SmoothWindows, ...
                'PerChannel', c.PerChannel, 'Gate', c.Gate, 'MinSNR', c.MinSNR};
        end

        function order = checkDenoiseOrder(order)
            %checkDenoiseOrder  ArtifactConfig.DenoiseOrder as a string row of the four steps, or the error EphysDataset:DenoiseOrder.
            %   ORDER = EphysDataset.checkDenoiseOrder(ORDER): a permutation
            %   of DefaultDenoiseOrder ("LineNoise", "ICA", "Reference",
            %   "Detection"), each once, as it is; a permutation of
            %   DenoiseSteps (the three alone: an order saved before
            %   "Detection" could be placed) with "Detection" added last,
            %   where the detection read until then; else the error.
            try
                order = reshape(string(order), 1, []);
            catch
                order = strings(1, 0);
            end
            all3 = EphysDataset.DenoiseSteps;
            all4 = EphysDataset.DefaultDenoiseOrder;
            if numel(order) == numel(all3) && all(ismember(all3, order))
                order = [order "Detection"];
            elseif ~(numel(order) == numel(all4) && all(ismember(all4, order)))
                error('EphysDataset:DenoiseOrder', ...
                    ['DenoiseOrder must hold "LineNoise", "ICA", "Reference" and "Detection", each once, in any ' ...
                     'order (or the first three alone: "Detection" is then last) (it is %s).'], ...
                    strjoin("""" + order + """", ", "));
            end
        end

        function c = configBefore(acfg, step)
            %configBefore  An ArtifactConfig as a read that stops before STEP sees it.
            %   C = EphysDataset.configBefore(ACFG, STEP): ACFG (normalized)
            %   with the denoising steps not placed before STEP in its
            %   DenoiseOrder turned off: LineNoise.Enabled and ICA.Enabled
            %   false, Reference "none" and LocalReference false. STEP is a
            %   step of DefaultDenoiseOrder; "" leaves ACFG as it is.
            %   configBefore(ACFG, "Detection") is the configuration the
            %   automatic detection reads the recording under, so its
            %   fingerprints and records hold only what it reads
            %   (EphysPipeline.artifactFingerprint, referenceInfo). In the
            %   default order (Detection last) it is ACFG.
            c = EphysDataset.normalizeArtifactConfig(acfg);
            if step == ""
                return
            end
            order = EphysDataset.checkDenoiseOrder(c.DenoiseOrder);
            k = find(order == step, 1);
            if isempty(k)
                error('EphysDataset:DenoiseOrder', 'Unknown step "%s": use %s.', step, ...
                    strjoin("""" + EphysDataset.DefaultDenoiseOrder + """", ", "));
            end
            after = order(k:end);
            if any(after == "LineNoise")
                c.LineNoise.Enabled = false;
            end
            if any(after == "ICA")
                c.ICA.Enabled = false;
            end
            if any(after == "Reference")
                c.Reference = "none";
                c.LocalReference = false;
            end
        end

        function tf = detectsBefore(acfg, step)
            %detectsBefore  Whether the automatic detection reads the recording before STEP.
            %   TF = EphysDataset.detectsBefore(ACFG, STEP): ACFG.Enabled
            %   is on (the automatic detection runs) and "Detection" is
            %   placed before STEP ("LineNoise", "ICA" or "Reference") in
            %   ACFG.DenoiseOrder. ICA's fit then leaves the detected
            %   periods out, as it leaves the manual ones, and reads them
            %   filled (prepareICA, fillsAtDetection).
            acfg = EphysDataset.normalizeArtifactConfig(acfg);
            order = EphysDataset.checkDenoiseOrder(acfg.DenoiseOrder);
            tf = isequal(logical(acfg.Enabled), true) && find(order == "Detection") < find(order == step);
        end

        function tf = fillsAtDetection(acfg)
            %fillsAtDetection  Whether the reads fill the artifact periods at Detection's place.
            %   TF = EphysDataset.fillsAtDetection(ACFG): the automatic
            %   detection is on (ACFG.Enabled) and placed before a
            %   denoising step that acts (detectionOrderKey is not ""). A
            %   denoised read that reaches Detection's place then fills the
            %   periods there (denoiseSteps, applyDenoise: the detected ones,
            %   with the bounds moved by hand, and the manual ones,
            %   fillPeriods), so the steps placed after it (ICA, its fit, the
            %   references, the line noise) read no artifact. False in the
            %   default order (Detection last), where no read changes.
            tf = EphysDataset.detectionOrderKey(acfg) ~= "";
        end

        function k = detectionOrderKey(acfg)
            %detectionOrderKey  Where the automatic detection reads and fills, when it is not after every step that acts; "" otherwise.
            %   K = EphysDataset.detectionOrderKey(ACFG): "" while the
            %   automatic detection is off (ACFG.Enabled) or placed after
            %   every denoising step that acts (LineNoise.Enabled,
            %   ICA.Enabled, a Reference not "none" or LocalReference), as
            %   it always read; otherwise those steps and the detection in
            %   their order joined by ">", the detection named
            %   "Detection+fill" since it fills its periods there for the
            %   steps after it (fillsAtDetection): "LineNoise>Detection+fill>ICA",
            %   ... The hashes of the outputs that erase the detected periods
            %   hold it only when it is not "" (EphysPipeline.configHash,
            %   the .bin's fingerprint), so a detection that reads as it
            %   always did turns nothing stale, and the outputs made while a
            %   detection placed before a step did not fill are stale.
            acfg = EphysDataset.normalizeArtifactConfig(acfg);
            order = EphysDataset.checkDenoiseOrder(acfg.DenoiseOrder);
            k = "";
            if ~isequal(logical(acfg.Enabled), true)
                return
            end
            on = [isequal(acfg.LineNoise.Enabled, true), isequal(acfg.ICA.Enabled, true), ...
                string(acfg.Reference) ~= "none" || isequal(acfg.LocalReference, true)];
            eff = order(ismember(order, [EphysDataset.DenoiseSteps(on) "Detection"]));
            if eff(end) ~= "Detection"
                eff(eff == "Detection") = "Detection+fill";
                k = strjoin(eff, ">");
            end
        end

        function k = denoiseOrderKey(acfg)
            %denoiseOrderKey  The order of the denoising steps that act, when it is not their default order; "" otherwise.
            %   K = EphysDataset.denoiseOrderKey(ACFG), ACFG an
            %   ArtifactConfig (or a struct with LineNoise, ICA,
            %   Reference, LocalReference and DenoiseOrder): of the steps
            %   that act (LineNoise.Enabled, ICA.Enabled, a Reference not
            %   "none" or LocalReference), their order in DenoiseOrder
            %   joined by ">" ("ICA>LineNoise", ...), or "" when that is
            %   their order in DenoiseSteps: no two steps act, or they act
            %   in the default order. "Detection" is never in it: where the
            %   detection reads changes no read (detectionOrderKey says
            %   where it reads). The fingerprints and hashes of what a
            %   read gives hold it only when it is not "" (EphysPipeline.
            %   configHash, artifactFingerprint, referenceInfo), so an order
            %   changed while it changes no read (one step acting, or none)
            %   turns nothing stale, and those made before the order existed
            %   stay as they were.
            acfg = EphysDataset.normalizeArtifactConfig(acfg);
            order = EphysDataset.checkDenoiseOrder(acfg.DenoiseOrder);
            on = [isequal(acfg.LineNoise.Enabled, true), isequal(acfg.ICA.Enabled, true), ...
                string(acfg.Reference) ~= "none" || isequal(acfg.LocalReference, true)];
            act = EphysDataset.DenoiseSteps(on);
            eff = order(ismember(order, act));
            k = "";
            if ~isequal(eff, act)
                k = strjoin(eff, ">");
            end
        end

        function c = defaultICA()
            %defaultICA  The ICA denoising options (ArtifactConfig.ICA; the config's ICA section).
            %   Enabled (false): every denoised read takes out the dataset's
            %   ICARemove components (applyICA). Method "picard" | "rica"
            %   (icaFit). NumComponents NaN = the fit sample's numerical
            %   rank. The fit sample (prepareICA): segments of FitSegmentSec
            %   seconds spread evenly over the recording, high-passed at
            %   FitHighpassHz (0 = none) and low-passed at FitLowpassHz (0 =
            %   none, the default; with both, one band-pass between them),
            %   max(FitSamples, 30 x channels^2) rows; the components are
            %   still taken out of the broadband read. Tolerance: the fit's
            %   convergence threshold (icaFit's
            %   Tolerance; NaN = the method's own, 1e-7 for picard, 1e-6 for
            %   rica). MaxIterations: the most iterations the fit may take
            %   before it is an error (icaFit's MaxIterations; NaN = the
            %   method's own, 500 for picard, 1000 for each of rica's
            %   fits). KeepUnconverged (false): true keeps a fit that did
            %   not converge, as the fit left it, in place of the error
            %   (icaFit's KeepUnconverged; prepareICA reuses such a model
            %   only while it stays on and MaxIterations is the same).
            %   Device "cpu" | "gpu": where picard's fit runs
            %   (icaFit's Device; rica always on the CPU). Groups "all"
            %   (default: one model over all the channels fitted) | "shank"
            %   (each shank of the probe fitted on its own, icaFit's Groups:
            %   the probe's kcoords, the channels off the probe together;
            %   NumComponents is then per shank). TaperUm (0 = none): the
            %   removed components are taken out of each channel by a
            %   Gaussian of its distance from the component's peak site, of
            %   this many micrometers (icaProjection's TaperUm; it keeps the
            %   model and the choice). Selection
            %   "manual" (a run stops on a dataset whose components were
            %   not chosen, icaProblems) | "auto" (icaSuggest chooses for a
            %   dataset never reviewed). LineHz and the
            %   Suggest_* thresholds are icaFit's line ratio and icaSuggest's
            %   rules (Breadth, CarCorr, LineRatio, Kurtosis, ArtifactRatio;
            %   NaN = rule off).
            c = struct( ...
                'Enabled',       false, ...
                'Method',        "picard", ...   % "picard" | "rica"
                'Groups',        "all", ...      % "all" | "shank": one model, or one per shank of the probe
                'NumComponents', NaN, ...        % NaN = the numerical rank (per shank under Groups "shank")
                'FitHighpassHz', 1, ...          % Hz; high-pass of the fit sample (0 = none)
                'FitLowpassHz',  0, ...          % Hz; low-pass of the fit sample (0 = none)
                'FitSegmentSec', 2, ...          % s; length of each segment of the fit sample
                'FitSamples',    2^20, ...       % rows of the fit sample (at least 30 x channels^2)
                'Tolerance',     NaN, ...        % convergence threshold of the fit; NaN = the method's own
                'MaxIterations', NaN, ...        % iteration limit of the fit; NaN = the method's own
                'KeepUnconverged', false, ...    % keep a fit that did not converge (else it is an error)
                'Device',        "cpu", ...      % "cpu" | "gpu": where picard's fit runs
                'TaperUm',       0, ...          % um; distance taper of the removal around each component's peak site (0 = none)
                'Selection',     "manual", ...   % "manual" | "auto"
                'LineHz',        60, ...         % line frequency of the lineRatio measure
                'Suggest_Breadth',       0.8, ...
                'Suggest_CarCorr',       0.8, ...
                'Suggest_LineRatio',     10, ...
                'Suggest_Kurtosis',      NaN, ...
                'Suggest_ArtifactRatio', NaN);
        end

        function cfg = defaultTrialConfig()
            %defaultTrialConfig  Default trial-pairing and line-naming settings.
            %   TrialLine       digital line held high during each trial
            %   InvertedLines   lines with inverted polarity: on while low,
            %                   onset = falling edge (default none)
            %   SignalFs        struct of derived-signal rates (e.g. LFP: 1000)
            %                   for per-signal sample columns
            %   LabelField      "custom" | "native": each line's default name
            %   LineNames       "native=name" entries renaming lines (e.g.
            %                   "TTL4=InTrial"); see relabelEvents
            %   DerivedEvents   new lines cut from a line by trial conditions,
            %                   added by behaviorStruct (struct array, see
            %                   deriveEvents; default none)
            %   TrialLine and InvertedLines use the final names.
            cfg = struct('TrialLine', "InTrial", 'InvertedLines', string.empty(1,0), ...
                'SignalFs', struct(), 'LabelField', "custom", 'LineNames', string.empty(1,0), ...
                'DerivedEvents', repmat(EphysPipelineConfig.defaults("DerivedEvent"), 1, 0));
        end

        function p = normalizeTrialPairing(p)
            %normalizeTrialPairing  A TrialPairing record from a manifest block.
            %   Returns struct([]) for anything that is not a usable record
            %   (status, fingerprint and the two [start end] cut counts).
            if isempty(p) || ~isstruct(p) || ~isscalar(p) ...
                    || ~all(isfield(p, {'status', 'fingerprint', 'cut_trials', 'cut_intervals'}))
                p = struct([]);
                return
            end
            cuts = {p.cut_trials, p.cut_intervals};       % each [1x2] non-negative integers
            for k = 1:2
                v = cuts{k};
                if ~isnumeric(v) || numel(v) ~= 2
                    p = struct([]);
                    return
                end
                v = double(reshape(v, 1, 2));
                if ~all(isfinite(v) & v >= 0 & v == round(v))
                    p = struct([]);
                    return
                end
                cuts{k} = v;
            end
            drops = zeros(1, 0);                          % drop_intervals: positive integers, none by default
            if isfield(p, 'drop_intervals') && ~isempty(p.drop_intervals)
                drops = p.drop_intervals;
                if ~isnumeric(drops) || ~all(isfinite(drops(:)) & drops(:) >= 1 & drops(:) == round(drops(:)))
                    p = struct([]);
                    return
                end
                drops = reshape(unique(double(drops)), 1, []);
            end
            q = struct('status', string(p.status), 'auto_approved', false, ...
                'cut_trials', cuts{1}, 'cut_intervals', cuts{2}, 'drop_intervals', drops, ...
                'fingerprint', string(p.fingerprint), 'trial_line', "", 'summary', "", 'updated', "");
            if isfield(p, 'auto_approved') && isscalar(p.auto_approved)
                q.auto_approved = logical(p.auto_approved) && q.status == "approved";
            end
            for f = ["trial_line" "summary" "updated"]
                if isfield(p, f) && ~isempty(p.(f)); q.(f) = string(p.(f)); end
            end
            p = q;
        end

        function cfg = normalizeArtifactConfig(cfg)
            %normalizeArtifactConfig  Fill missing fields from the defaults.
            %   Tolerates partial/stale ArtifactConfig structs (e.g. a project
            %   saved before a field such as RmsWindowMs was added) by merging
            %   the given struct onto defaultArtifactConfig; unknown extra
            %   fields are dropped.
            def = EphysDataset.defaultArtifactConfig();
            if isempty(cfg) || ~isstruct(cfg)
                cfg = def;
                return
            end
            fn = fieldnames(def);
            for k = 1:numel(fn)
                if isfield(cfg, fn{k})
                    def.(fn{k}) = cfg.(fn{k});
                end
            end
            def.ICA = EphysDataset.normalizeICA(def.ICA);
            def.LineNoise = EphysDataset.normalizeLineNoise(def.LineNoise);
            try
                def.DenoiseOrder = reshape(string(def.DenoiseOrder), 1, []);   % checked where it is used (checkDenoiseOrder)
            catch
            end
            cfg = def;
        end

        function c = normalizeICA(c)
            %normalizeICA  The ICA options (ArtifactConfig.ICA) filled from defaultICA.
            %   C = EphysDataset.normalizeICA(C): field by field, so a
            %   partial struct keeps the defaults (unknown fields are
            %   dropped); Enabled and KeepUnconverged as logical and
            %   Method, Groups, Device and Selection as strings when they
            %   convert. Nothing is refused here, as for
            %   the other ArtifactConfig settings (an invalid value is
            %   refused where it is used): validateICA checks the values,
            %   and prepareICA and icaProblems call it.
            d = EphysDataset.defaultICA();
            if isstruct(c) && isscalar(c)
                for f = string(fieldnames(d)).'
                    if isfield(c, f); d.(f) = c.(f); end
                end
            end
            c = d;
            for f = ["Enabled" "KeepUnconverged"]
                v = c.(f);
                if isscalar(v) && (islogical(v) || isnumeric(v)) && ismember(double(v), [0 1])
                    c.(f) = logical(v);
                end
            end
            for f = ["Method" "Groups" "Device" "Selection"]
                try
                    c.(f) = string(c.(f));
                catch
                end
            end
        end

        function c = validateICA(c)
            %validateICA  The ICA options (ArtifactConfig.ICA) normalized and checked.
            %   C = EphysDataset.validateICA(C): normalizeICA, then a value
            %   out of its range is an error (EphysDataset:ICA:Bad): Enabled
            %   true or false, Method "picard" or "rica", NumComponents NaN
            %   or a whole number of 1 or more, FitHighpassHz 0 or more,
            %   FitLowpassHz 0 or more and, while both are above 0, above
            %   FitHighpassHz (below the Nyquist frequency is checked where
            %   the rate is known, prepareICA),
            %   FitSegmentSec more than 0, FitSamples a whole number of 1 or
            %   more, Tolerance NaN (the method's own) or more than 0,
            %   MaxIterations NaN (the method's own) or a whole number of 1
            %   or more, KeepUnconverged true or false, Device "cpu" or
            %   "gpu", Groups "all" or "shank", TaperUm 0 or more (finite),
            %   Selection "manual" or "auto", LineHz more than 0,
            %   each Suggest_* a number (NaN = rule off).
            c = EphysDataset.normalizeICA(c);
            bad = @(what) error('EphysDataset:ICA:Bad', 'ArtifactConfig.ICA.%s', what);
            if ~(isscalar(c.Enabled) && islogical(c.Enabled))
                bad("Enabled must be true or false.");
            end
            if ~(isscalar(c.KeepUnconverged) && islogical(c.KeepUnconverged))
                bad("KeepUnconverged must be true or false.");
            end
            if ~(isstring(c.Method) && isscalar(c.Method) && ismember(c.Method, ["picard" "rica"]))
                bad("Method must be ""picard"" or ""rica"".");
            end
            if ~(isstring(c.Device) && isscalar(c.Device) && ismember(c.Device, ["cpu" "gpu"]))
                bad("Device must be ""cpu"" or ""gpu"".");
            end
            if ~(isstring(c.Selection) && isscalar(c.Selection) && ismember(c.Selection, ["manual" "auto"]))
                bad("Selection must be ""manual"" or ""auto"".");
            end
            if ~(isstring(c.Groups) && isscalar(c.Groups) && ismember(c.Groups, ["all" "shank"]))
                bad("Groups must be ""all"" or ""shank"".");
            end
            num = @(v) isnumeric(v) && isscalar(v) && isreal(v);
            if ~(num(c.TaperUm) && isfinite(c.TaperUm) && c.TaperUm >= 0)
                bad("TaperUm must be 0 (no taper) or a positive number of micrometers.");
            end
            if ~(num(c.NumComponents) && (isnan(c.NumComponents) || (c.NumComponents >= 1 && c.NumComponents == round(c.NumComponents) && isfinite(c.NumComponents))))
                bad("NumComponents must be NaN (the rank) or a whole number of 1 or more.");
            end
            if ~(num(c.FitHighpassHz) && isfinite(c.FitHighpassHz) && c.FitHighpassHz >= 0)
                bad("FitHighpassHz must be 0 (none) or a positive frequency.");
            end
            if ~(num(c.FitLowpassHz) && isfinite(c.FitLowpassHz) && c.FitLowpassHz >= 0)
                bad("FitLowpassHz must be 0 (none) or a positive frequency.");
            end
            if c.FitLowpassHz > 0 && c.FitHighpassHz > 0 && c.FitLowpassHz <= c.FitHighpassHz
                bad(sprintf("FitLowpassHz (%g Hz) must be above FitHighpassHz (%g Hz), or 0 (none).", ...
                    c.FitLowpassHz, c.FitHighpassHz));
            end
            if ~(num(c.FitSegmentSec) && isfinite(c.FitSegmentSec) && c.FitSegmentSec > 0)
                bad("FitSegmentSec must be a positive number of seconds.");
            end
            if ~(num(c.FitSamples) && isfinite(c.FitSamples) && c.FitSamples >= 1 && c.FitSamples == round(c.FitSamples))
                bad("FitSamples must be a whole number of 1 or more.");
            end
            if ~(num(c.Tolerance) && (isnan(c.Tolerance) || (isfinite(c.Tolerance) && c.Tolerance > 0)))
                bad("Tolerance must be NaN (the method's default) or a positive number.");
            end
            if ~(num(c.MaxIterations) && (isnan(c.MaxIterations) || (isfinite(c.MaxIterations) ...
                    && c.MaxIterations >= 1 && c.MaxIterations == round(c.MaxIterations))))
                bad("MaxIterations must be NaN (the method's default) or a whole number of 1 or more.");
            end
            if ~(num(c.LineHz) && isfinite(c.LineHz) && c.LineHz > 0)
                bad("LineHz must be a positive frequency.");
            end
            for f = ["Suggest_Breadth" "Suggest_CarCorr" "Suggest_LineRatio" "Suggest_Kurtosis" "Suggest_ArtifactRatio"]
                if ~num(c.(f))
                    bad(f + " must be a number (NaN = the rule is off).");
                end
            end
        end

        function [m, why] = readManifest(file)
            %readManifest  A dataset manifest decoded, or why it cannot be used.
            %   [M, WHY] = EphysDataset.readManifest(FILE): WHY is "" when FILE
            %   holds a manifest of an accepted schema (ManifestSchemasAccepted)
            %   and M is its struct; else M is [] and WHY is "missing" (no
            %   FILE), "not valid JSON" or "unknown schema ""<schema>""".
            m = [];
            if ~isfile(file)
                why = "missing";
                return
            end
            s = readJsonFile(file, ErrorOnFail=false);
            if isempty(s) || ~isstruct(s) || ~isscalar(s)
                why = "not valid JSON";
                return
            end
            schema = "";
            if isfield(s, 'schema') && (ischar(s.schema) || isstring(s.schema)) && isscalar(string(s.schema))
                schema = string(s.schema);
            end
            if ~ismember(schema, EphysDataset.ManifestSchemasAccepted)
                why = "unknown schema """ + schema + """";
                return
            end
            m = s;
            why = "";
        end

        function tf = isSpikeInterfaceSorter(name)
            %isSpikeInterfaceSorter  True for a name runSpikeInterface can run.
            %   A SpikeInterface sorter name ("spykingcircus2", "tridesclous2",
            %   "mountainsort5", ...): a valid identifier, and not
            %   "kilosort4", which runKilosort runs natively. Whether the
            %   sorter is installed is not checked (spikeInterfaceSorters).
            name = string(name);
            tf = arrayfun(@(n) n ~= "" && isvarname(n) && lower(n) ~= "kilosort4", name);
        end

        function label = sorterLabel(sorter)
            %sorterLabel  How the logs name a sorter: "Kilosort4", or
            %   "<sorter> (SpikeInterface)".
            sorter = string(sorter);
            if sorter == "" || sorter == "kilosort4"
                label = "Kilosort4";
            else
                label = sorter + " (SpikeInterface)";
            end
        end

        function sorter = sorterOfRunDir(folder)
            %sorterOfRunDir  The sorter of a run folder by its name: "<sorter>"
            %   for si_<sorter> (sortRunDir), else "kilosort4".
            [~, leaf] = fileparts(char(folder));
            sorter = "kilosort4";
            tok = regexp(leaf, '^si_(\w+)$', 'tokens', 'once');
            if ~isempty(tok) && EphysDataset.isSpikeInterfaceSorter(tok{1})
                sorter = string(tok{1});
            end
        end

        function msg = sorterParamsProblem(text)
            %sorterParamsProblem  Why TEXT is not a SpikeInterface sorter's
            %   parameters ("" when it is: blank, or a JSON object). NaN and
            %   Infinity, which Python's json reads, are accepted.
            msg = "";
            text = strtrim(string(text));
            if text == ""; return; end
            t = regexprep(text, '(?<![\w"])-?(Infinity|NaN)(?![\w"])', 'null');
            try
                v = jsondecode(char(t));
            catch ME
                msg = "not valid JSON (" + string(ME.message) + ")";
                return
            end
            if ~(isstruct(v) && isscalar(v)) && ~(isempty(v) && startsWith(text, "{"))
                msg = "must be a JSON object, {""name"": value, ...}";
            end
        end

        function tf = phyCurated(resultsDir)
            %phyCurated  True when phy saved the unit labels in RESULTSDIR.
            %   phy writes cluster_group.tsv with the header
            %   "cluster_id<TAB>group". Kilosort4 (4.1.7) also writes a
            %   cluster_group.tsv on every run - a copy of cluster_KSLabel.tsv
            %   that keeps the "KSLabel" header - so only the header tells a
            %   curated sort. Only the first line is read.
            tf = false;
            fid = fopen(fullfile(char(resultsDir), 'cluster_group.tsv'), 'r');
            if fid < 0; return; end
            head = fgetl(fid);
            fclose(fid);
            if ~ischar(head); return; end
            cols = strtrim(split(string(head), char(9)));
            tf = numel(cols) >= 2 && strcmpi(cols(2), "group");
        end

        function s = phyStatus(resultsDir)
            %phyStatus  What phy has done in the sorted-output folder RESULTSDIR.
            %   S.state     "none"   no sign of phy
            %               "opened" phy opened the folder (its phy.log or .phy
            %                        cache is there) but saved nothing
            %               "saved"  phy saved there: cluster_info.tsv, which phy
            %                        writes on every save and no sorter writes,
            %                        or phy's cluster_group.tsv (phyCurated)
            %   S.modified  true when the save changed the sort: a cluster
            %               labeled in phy, or one phy made by a merge or split
            %   S.saved     when phy last saved (cluster_info.tsv's modification
            %               time, else cluster_group.tsv's; NaT when not saved)
            %   S.labels    the labels set in phy ([1 x n] string, "good" /
            %   S.counts    "mua" / "noise" first) and how many clusters have
            %               each. phy reads its group column from its own
            %               cluster_group.tsv only (the sorter's copy there is
            %               headed KSLabel / SILabel), so every one was set in phy.
            %   S.created   clusters phy made by merging or splitting: ids in
            %               cluster_info.tsv past the sorter's (templates.npy's
            %               rows), as phy numbers new clusters from the largest
            %               id on; NaN when either file is missing
            %   S.clusters  clusters at the last save (rows of cluster_info.tsv;
            %               NaN when there is none)
            %   Reads only the .tsv files and templates.npy's header.
            dir0 = char(resultsDir);
            s = struct('state', "none", 'modified', false, 'saved', NaT, ...
                'labels', strings(1, 0), 'counts', zeros(1, 0), 'created', NaN, 'clusters', NaN);
            if isfile(fullfile(dir0, 'phy.log')) || isfolder(fullfile(dir0, '.phy'))
                s.state = "opened";
            end
            info = fullfile(dir0, 'cluster_info.tsv');
            curated = EphysDataset.phyCurated(dir0);
            if ~isfile(info) && ~curated; return; end
            s.state = "saved";
            f = dir(info);
            if isempty(f); f = dir(fullfile(dir0, 'cluster_group.tsv')); end
            s.saved = datetime(f(1).datenum, 'ConvertFrom', 'datenum');
            if curated
                [~, grp] = tsvColumns(fullfile(dir0, 'cluster_group.tsv'));
                grp = grp(grp ~= "");
                [names, ~, k] = unique(grp);
                names = names(:).';
                counts = accumarray(k(:), 1, [numel(names) 1]).';
                [~, order] = sort(arrayfun(@(n) find([n == ["good" "mua" "noise"], true], 1), names));
                s.labels = names(order);
                s.counts = counts(order);
            end
            if isfile(info)
                ids = tsvColumns(info);
                s.clusters = numel(ids);
                tpl = fullfile(dir0, 'templates.npy');
                if isfile(tpl)
                    try
                        [~, shape] = readNPY(tpl, Range=[1 0]);
                        s.created = sum(ids >= shape(1));
                    catch ME
                        warning('EphysDataset:phyStatus:Templates', ...
                            'Cannot read %s (%s); merges and splits in phy are not counted.', tpl, ME.message);
                    end
                end
            end
            s.modified = sum(s.counts) > 0 || s.created > 0;
        end

        function h = phyHistory(resultsDir)
            %phyHistory  The last save phy noted in the sorted-output folder RESULTSDIR.
            %   A phy that keeps phy_curation_history.jsonl there adds one
            %   line to it (a JSON object) after the files of each save
            %   are written, and names the save in it: the id of the phy
            %   session and the time of the save.
            %   H.session_id  those two members of the file's last
            %   H.saved_at    "curation_saved" line, as written ("" both when
            %                 the file is absent or cannot be read, has no
            %                 such line, or that line lacks one of them)
            %   H.noted       the file's modification time, read as
            %                 phyStatus reads S.saved (NaT when absent): a
            %                 save phyStatus dates after it is one this file
            %                 does not name
            %   Only the end of the file is read (its last 64 KiB; a line is
            %   well under 1 KiB). Never an error.
            h = struct('session_id', "", 'saved_at', "", 'noted', NaT);
            try
                file = string(fullfile(char(resultsDir), 'phy_curation_history.jsonl'));
                f = dir(file);
                if ~isscalar(f) || f.isdir; return; end
                h.noted = datetime(f.datenum, 'ConvertFrom', 'datenum');
                lines = readNewLines(file, max(0, f.bytes - 65536));
                for k = numel(lines):-1:1
                    try
                        e = jsondecode(char(lines(k)));
                    catch
                        continue   % the cut first line of the part read, or a line that is no JSON
                    end
                    if ~(isstruct(e) && isscalar(e) && isfield(e, 'event') && ischar(e.event) ...
                            && strcmp(e.event, 'curation_saved'))
                        continue
                    end
                    % the last save noted: it names the save, or nothing does
                    if isfield(e, 'session_id') && isfield(e, 'saved_at') ...
                            && ischar(e.session_id) && isrow(e.session_id) ...
                            && ischar(e.saved_at) && isrow(e.saved_at)
                        h.session_id = string(e.session_id);
                        h.saved_at = string(e.saved_at);
                    end
                    return
                end
            catch
                h.session_id = "";
                h.saved_at = "";
            end
        end

        function c = labelCounts(resultsDir)
            %labelCounts  How many clusters of the sort in RESULTSDIR carry each label.
            %   The labels readPhyUnits gives the units: phy's
            %   cluster_group.tsv, else the sorter's cluster_KSLabel.tsv or
            %   cluster_SILabel.tsv (the sorter's own copy in
            %   cluster_group.tsv is read the same way). C.total (clusters,
            %   NaN when no label file is there), C.good, C.mua, C.noise
            %   (NaN alike), and C.source: "phy" when phy wrote the labels,
            %   "sorter" for the sorter's, "none". Reads one small .tsv and
            %   cluster_group.tsv's header, so it is cheap where many sorts
            %   are counted (the Review tab's Datasets table).
            c = struct('total', NaN, 'good', NaN, 'mua', NaN, 'noise', NaN, 'source', "none");
            dir0 = char(resultsDir);
            for name = ["cluster_group.tsv", "cluster_KSLabel.tsv", "cluster_SILabel.tsv"]
                [ids, grp] = tsvColumns(fullfile(dir0, char(name)));
                if isempty(ids); continue; end
                grp = lower(grp);
                c.total = numel(ids);
                c.good = nnz(grp == "good");
                c.mua = nnz(grp == "mua");
                c.noise = nnz(grp == "noise");
                c.source = "sorter";
                if name == "cluster_group.tsv" && EphysDataset.phyCurated(dir0)
                    c.source = "phy";
                end
                return
            end
        end

        function k = pathKey(p)
            %pathKey  Paths as comparable keys: "/" separators, no trailing
            %   separator, lower case on Windows (whose paths ignore case);
            %   "<folder>/.." is resolved (a stitched dataset's Files).
            k = EphysProject.normalizeKey(p);
            up = contains(k, "/../");
            if any(up); k(up) = EphysProject.normalizeKey(EphysReader.resolveDots(k(up))); end
            if ispc; k = lower(k); end
        end

        function iv = mergeIntervals(iv)
            %mergeIntervals  Sorted union of [k x 2] half-open second intervals.
            %   Overlapping or touching periods ([a b) and [b c)) become one;
            %   empty ones are dropped. Returns zeros(0, 2) for none. The rule
            %   of artifactIntervals, for callers that merge cached automatic
            %   detections with the manual periods.
            if isempty(iv)
                iv = zeros(0, 2);
                return
            end
            iv = iv(iv(:, 2) > iv(:, 1), :);
            if isempty(iv)
                iv = zeros(0, 2);
                return
            end
            iv = sortrows(iv, 1);
            out = iv(1, :);
            for k = 2:size(iv, 1)
                if iv(k, 1) <= out(end, 2)
                    out(end, 2) = max(out(end, 2), iv(k, 2));
                else
                    out(end+1, :) = iv(k, :); %#ok<AGROW>
                end
            end
            iv = out;
        end

        function rows = artifactSamples(iv, Fs, nSamp)
            %artifactSamples  The samples [k x 2] artifact periods replace.
            %   ROWS = EphysDataset.artifactSamples(IV, FS, NSAMP) returns the
            %   [first last] 1-based rows of a recording at FS (NSAMP rows)
            %   inside the [k x 2] second periods IV, merged where they touch.
            %   A period [a b) covers 0-based samples round(a*FS) ..
            %   round(b*FS) - 1, the samples a detectArtifacts interval came
            %   from, so every route that erases or rejects them (the .bin,
            %   the derived signals, spike rejection) takes the same samples.
            %   A reversed period (b < a) is empty, as in mergeIntervals.
            %   See also manualArtifactMask, intervalRows.
            rows = zeros(0, 2);
            if isempty(iv) || nSamp < 1; return; end
            iv = iv(iv(:, 2) > iv(:, 1), :);
            r = [max(1, round(iv(:, 1) * Fs) + 1), min(nSamp, round(iv(:, 2) * Fs))];
            rows = mergeRows(r(r(:, 2) >= r(:, 1), :));
        end

        function rows = intervalRows(iv, Fs, nRows)
            %intervalRows  The rows of a signal at any rate that periods touch.
            %   ROWS = EphysDataset.intervalRows(IV, FS, NROWS) returns the
            %   [first last] 1-based rows of a signal at FS (row r at
            %   (r-1)/FS, NROWS rows) whose sample period [(r-1)/FS, r/FS)
            %   overlaps a [k x 2] second period of IV, merged where they
            %   touch. At the recording rate that is artifactSamples' rows for
            %   periods on the sample grid; at a derived rate every row the
            %   period falls in is kept, so a period shorter than one row is
            %   never lost.
            rows = zeros(0, 2);
            if isempty(iv) || nRows < 1; return; end
            tol = 1e-6;                  % rows, for times one rounding off a row
            r = [max(1, floor(iv(:, 1) * Fs + tol) + 1), min(nRows, ceil(iv(:, 2) * Fs - tol))];
            rows = mergeRows(r(r(:, 2) >= r(:, 1), :));
        end

        function tf = overlapsIntervals(tStart, tStop, iv)
            %overlapsIntervals  Which [tStart tStop] windows touch a period.
            %   TF = EphysDataset.overlapsIntervals(TSTART, TSTOP, IV) is true
            %   for each window (closed, seconds) that overlaps one of the
            %   half-open [k x 2] second periods IV: a <= tStop and b > tStart.
            %   Windows and periods on the same clock (the continuous one,
            %   row r at (r-1)/Fs, for artifact periods). The edges are
            %   compared 1 ns apart, far below a sample, so a window edge
            %   that should equal a period edge but is one rounding off it
            %   (0.3 - 0.1 vs 0.2) counts as equal.
            tf = false(size(tStart));
            iv = EphysDataset.mergeIntervals(iv);
            if isempty(iv) || isempty(tStart); return; end
            tol = 1e-9;
            % The only period that can overlap is the last one starting at or
            % before tStop (the merged periods are disjoint and sorted).
            j = discretize(tStop + tol, [iv(:, 1); Inf]);
            has = ~isnan(j);
            tf(has) = reshape(iv(j(has), 2), [], 1) > reshape(tStart(has), [], 1) + tol;
        end

        [units, info] = readPhyUnits(resultsDir, opts)
        [units, Q] = unitQualityOf(units, info, opts)
        [W, info] = readPhyWaveforms(resultsDir, samples, opts)
        id = nameIdentity(name, pattern)
        E = relabelEvents(E, labelField, lineNames)
        [natives, names] = parseLineNames(lineNames)
        [ids, notes, file] = readUnitNotes(resultsDir)
        file = writeUnitNotes(resultsDir, unitIds, notes)

        function files = signalFiles(file, types)
            %signalFiles  Per-signal-type file names derived from one base file.
            %   FILES = EphysDataset.signalFiles("D:\out\rec_extract.mat", ["LFP" "MUA"])
            %   returns ["D:\out\rec_extract_LFP.mat" "D:\out\rec_extract_MUA.mat"],
            %   the names toMat(SeparateFiles=true) writes.
            arguments
                file (1,1) string
                types (1,:) string
            end
            [p, base, ext] = fileparts(file);
            if ext == ""; ext = ".mat"; end
            files = strings(1, numel(types));
            for k = 1:numel(types)
                files(k) = string(fullfile(p, base + "_" + types(k) + ext));
            end
        end

        function files = recordedSignalFiles(files)
            %recordedSignalFiles  Signal files minus an _AUX or _CSD file that was not written.
            %   toMat writes <base>_AUX.mat only when the recording has aux
            %   (accelerometer) inputs, and <base>_CSD.mat only when the
            %   probe gives the CSD a column (deriveSignals' NoCSD), so a
            %   missing one is not a missing extract. FILES =
            %   EphysDataset.recordedSignalFiles(FILES) drops them; every
            %   other file is kept whether it exists or not.
            arguments
                files (1,:) string
            end
            files = files(isfile(files) | ~endsWith(files, ["_AUX.mat" "_CSD.mat"], 'IgnoreCase', true));
        end

        function saveAtomically(outFile, S, matVersion)
            %saveAtomically  save() the fields of S to a temp file, verify, rename.
            %   EphysDataset.saveAtomically(file, S, "-v7.3") writes
            %   "~<name>.partial.mat" next to FILE and renames it into place only
            %   after save() finished without warnings and every field of S is
            %   confirmed present, so a failed or canceled run never leaves a
            %   complete-looking file behind. (save() reports a variable it could
            %   not store, e.g. over 2 GB with -v7, as a warning and omits it;
            %   that is treated as a failure here.) Shared by toMat, spikesToMat
            %   and the exporters (export<Format>).
            arguments
                outFile (1,1) string
                S (1,1) struct
                matVersion (1,1) string {mustBeMember(matVersion, ["-v7.3", "-v7"])} = "-v7.3"
            end
            [outDir, base] = fileparts(outFile);
            if strlength(outDir) > 0 && ~isfolder(outDir)
                [ok, msg] = mkdir(outDir);
                if ~ok
                    error('EphysDataset:saveAtomically:MkdirFailed', ...
                        'Could not create %s: %s', outDir, msg);
                end
            end
            tmp = fullfile(outDir, "~" + base + ".partial.mat");
            if isfile(tmp); delete(tmp); end
            lastwarn('');
            try
                save(tmp, '-struct', 'S', char(matVersion));
                [wmsg, wid] = lastwarn;
                if ~isempty(wmsg)
                    error('EphysDataset:saveAtomically:SaveWarning', ...
                        'save() raised a warning, so the output was discarded (%s): %s', wid, wmsg);
                end
                w = whos('-file', tmp);
                missing = setdiff(fieldnames(S), {w.name});
                if ~isempty(missing)
                    error('EphysDataset:saveAtomically:SaveIncomplete', ...
                        'Saved file is missing variable(s): %s', strjoin(missing, ', '));
                end
                [ok, msg] = movefile(tmp, outFile, 'f');
                if ~ok
                    error('EphysDataset:saveAtomically:MoveFailed', ...
                        'Could not rename %s to %s: %s', tmp, outFile, msg);
                end
            catch ME
                if isfile(tmp); delete(tmp); end
                rethrow(ME);
            end
        end

        function p = resolvePhyDir(folder)
            %resolvePhyDir  Folder that actually holds params.py under FOLDER.
            %   Accepts the results folder itself, a kilosort4 run folder or a
            %   dataset output folder (Kilosort4 writes the phy output into
            %   kilosort4/ directly). Returns FOLDER unchanged when neither
            %   holds a params.py.
            folder = char(folder);
            if isfile(fullfile(folder, 'params.py'))
                p = folder;
                return
            end
            if isfile(fullfile(folder, 'kilosort4', 'params.py'))
                p = fullfile(folder, 'kilosort4');
            else
                p = folder;
            end
        end

        function [useFilter, fType, fCut, fOrd] = resolveFilterOptions(cfg, filt, fType, fCut, fOrd)
            %resolveFilterOptions  Per-call filter options falling back to a config.
            %   Empty / "" / NaN inputs take the ArtifactConfig values, so a
            %   config with Filter=true is honored unless the caller overrides.
            cfg = EphysDataset.normalizeArtifactConfig(cfg);
            if isempty(filt);   useFilter = logical(cfg.Filter); else; useFilter = logical(filt); end
            if fType == "";    fType = string(cfg.FilterType);   end
            if isempty(fCut);   fCut  = cfg.FilterCutoff;          end
            if isnan(fOrd);     fOrd  = cfg.FilterOrder;           end
            if useFilter && (isempty(fCut) || any(~isfinite(fCut)) || any(fCut <= 0))
                error('EphysDataset:resolveFilterOptions:Cutoff', ...
                    'FilterCutoff must be positive and finite when Filter is enabled.');
            end
            if useFilter && (~isfinite(fOrd) || fOrd < 1 || fOrd ~= round(fOrd))
                error('EphysDataset:resolveFilterOptions:Order', ...
                    'FilterOrder must be a positive integer when Filter is enabled.');
            end
        end

        function [share, covered] = silencedFraction(iv, duration)
            %silencedFraction  Share of a recording covered by artifact intervals.
            %   [SHARE, COVERED] = EphysDataset.silencedFraction(IV, DURATION)
            %   clips the [k x 2] second intervals IV to [0 DURATION] and
            %   returns the covered seconds of their union and that as a share
            %   of DURATION (NaN when DURATION is unknown).
            covered = 0;
            if ~isempty(iv)
                iv = sortrows([max(iv(:, 1), 0), min(iv(:, 2), duration)], 1);
                reach = 0;
                for k = 1:size(iv, 1)
                    a = max(iv(k, 1), reach);
                    if iv(k, 2) > a
                        covered = covered + iv(k, 2) - a;
                        reach = iv(k, 2);
                    end
                end
            end
            share = NaN;
            if duration > 0; share = covered / duration; end
        end

        function [state, message] = sortRunState(statusFile)
            %sortRunState  How a background Kilosort4 run stands.
            %   [STATE, MESSAGE] = EphysDataset.sortRunState(STATUSFILE) reads
            %   the ks4_status.json that runKilosort
            %   drivers write when they finish: STATE is its "done" or
            %   "error" ("canceled" for a run ended by stopSortRun), and
            %   "running" while there is none yet (or it is caught
            %   mid-write). A run whose process has exited (the
            %   SortExitMarker beside the status file) without writing a
            %   status is an "error". MESSAGE is the driver's error
            %   message, or why the run counts as failed ("" otherwise).
            statusFile = char(statusFile);
            % The marker is written after the process exits, so once it is
            % there the status file (if any) is complete.
            exited = isfile(fullfile(fileparts(statusFile), char(EphysDataset.SortExitMarker)));
            state = "running";
            message = "";
            if isfile(statusFile)
                try
                    s = jsondecode(fileread(statusFile));
                    state = "done";
                    if isfield(s, 'state'); state = string(s.state); end
                    if isfield(s, 'message'); message = string(s.message); end
                    return
                catch
                    if ~exited; return; end   % mid-write: read it again next time
                    message = "unreadable " + string(statusFile);
                end
            elseif exited
                message = "the process exited without writing ks4_status.json (see ks4_run.log)";
            else
                return
            end
            state = "error";
        end

        function tf = isTorchDevice(s)
            %isTorchDevice  Whether S names a torch device a Kilosort4 run can use.
            %   TF = EphysDataset.isTorchDevice(S): "cpu", "mps", "cuda" or
            %   "cuda:N" (the GPU with index N), elementwise for a string
            %   array. See launchSorting's Device option.
            tf = ~cellfun(@isempty, regexp(cellstr(string(s)), '^(cpu|mps|cuda(:\d+)?)$', 'once'));
            tf = reshape(tf, size(string(s)));
        end

        function ch = parseChannelList(s)
            %parseChannelList  Parse "1,3,5-8" / "1 3 5:8" / "[1:4 9]" / [] into channel indices.
            %   Accepts a numeric vector, or text of numbers and ranges
            %   separated by commas, semicolons or spaces, optionally in
            %   brackets: N, N-M or N:M (inclusive), N:S:M or N-S-M (step S).
            %   The text is parsed, never evaluated (it comes from manifests
            %   and edit fields). Returns a sorted, unique row vector of
            %   positive integers; empty when nothing is given or any part is
            %   not of that form.
            ch = double.empty(1, 0);
            if isnumeric(s)
                v = double(s(:).');
            else
                t = regexprep(char(strjoin(string(s), " ")), '[\[\],;]', ' ');
                t = strtrim(regexprep(t, '\s*([-:])\s*', '$1'));   % "5 - 8" -> "5-8"
                if isempty(t); return; end
                v = [];
                for tok = regexp(t, '\s+', 'split')
                    p = strsplit(tok{1}, {'-', ':'});
                    if numel(p) > 3 || any(cellfun(@isempty, regexp(p, '^\d+(\.\d*)?$', 'once')))
                        return   % not a number or range: nothing is parsed
                    end
                    p = str2double(p);
                    switch numel(p)
                        case 1; v = [v, p]; %#ok<AGROW>
                        case 2; v = [v, p(1):p(2)]; %#ok<AGROW>
                        case 3; v = [v, p(1):p(2):p(3)]; %#ok<AGROW>
                    end
                end
            end
            if isempty(v); return; end
            v = round(v);
            ch = unique(v(v >= 1));
        end

        function s = formatChannelList(ch)
            %formatChannelList  Compact a channel vector to "1,3,5-8" form.
            ch = EphysDataset.parseChannelList(ch);
            if isempty(ch); s = ""; return; end
            d = [true, diff(ch) ~= 1];          % run starts
            starts = ch(d);
            ends   = ch([d(2:end), true]);      % run ends
            parts = strings(1, numel(starts));
            for k = 1:numel(starts)
                if starts(k) == ends(k)
                    parts(k) = string(starts(k));
                else
                    parts(k) = starts(k) + "-" + ends(k);
                end
            end
            s = strjoin(parts, ",");
        end

        function p = emptyProcessing()
            %emptyProcessing  Processing before anything is written: a []
            %   per kind - artifacts (the automatic artifact detection),
            %   bin, sorting, signals, spikes, behavior and the export nwb.
            p = struct('artifacts', [], 'bin', [], 'sorting', [], 'signals', [], 'spikes', [], ...
                'behavior', [], 'nwb', []);
        end

        function r = processingRecord(fileKey, file, prov, options)
            %processingRecord  The head of a Processing record.
            %   R = EphysDataset.processingRecord(FILEKEY, FILE, PROV, OPTIONS):
            %   FILE under FILEKEY ("file", "files" for a list, "results_dir"
            %   for a folder, or "" for none), created (now), run_id
            %   (PROV.runId: the pipeline run, "" outside one) and options:
            %   every setting the output was made with, as run (optionsRecord),
            %   and options_hash: the hash of those options (optionsHash), or
            %   PROV.optionsHash when the caller gives one - the pipeline
            %   gives the hash of the config options a step ran with
            %   (EphysPipeline.stepHash, "cfg-..."), which plan() compares with
            %   the config as it stands to tell a stale output from an up to
            %   date one.
            %   The writer adds what it worked out (the reference applied, the
            %   artifact periods erased, the inputs read, ...).
            r = struct();
            if fileKey == "files"
                r.files = cellstr(string(file));   % a JSON list, also of one
            elseif fileKey ~= ""
                r.(fileKey) = string(file);
            end
            r.created = string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
            r.run_id = string(prov.runId);
            r.options = EphysDataset.optionsRecord(options);
            r.options_hash = EphysDataset.optionsHash(options);
            if isfield(prov, 'optionsHash') && strlength(string(prov.optionsHash)) > 0
                r.options_hash = string(prov.optionsHash);
            end
        end

        function h = optionsHash(options)
            %optionsHash  A hash of an options struct: 16 hexadecimal digits.
            %   H = EphysDataset.optionsHash(OPTIONS) hashes the JSON text of
            %   optionsRecord(OPTIONS), so two structs the manifest would
            %   record alike hash alike, whatever their field order in memory
            %   (the order is the struct's, so build them in one place).
            %   Two FNV-1a hashes of 32 bits each, in MATLAB: no Java and no
            %   toolbox. It tells a changed option from an unchanged one, it
            %   is not a security hash.
            h = string(textHash(jsonencode(EphysDataset.optionsRecord(options))));
        end

        function o = optionsRecord(o)
            %optionsRecord  Options as the manifest's processing block holds them.
            %   O = EphysDataset.optionsRecord(O): every field of the options
            %   struct O but ProgressFcn and Provenance, which are no settings.
            %   A value that is data rather than a setting - over 64 kB in
            %   memory (an extract passed in, a units table, event times), a
            %   table, a function handle or another object - becomes a note
            %   of its class and size, "<struct 1x1>"; a nested struct is
            %   treated the same way, field by field. Non-finite numbers are
            %   written "Inf" / "-Inf" / "NaN" (stringifyNonFinite), as a
            %   config file holds them, so NaN ("automatic") and Inf ("no
            %   limit") read back as they were.
            if ~isstruct(o) || ~isscalar(o)
                o = struct();
                return
            end
            drop = intersect(fieldnames(o), {'ProgressFcn', 'Provenance'});
            if ~isempty(drop); o = rmfield(o, drop); end
            for f = string(fieldnames(o)).'
                v = o.(f);
                w = whos('v');
                if w.bytes > 65536 || istable(v) || istimetable(v) || isa(v, 'function_handle') ...
                        || (isobject(v) && ~isstring(v) && ~isdatetime(v) && ~iscategorical(v))
                    o.(f) = "<" + class(v) + " " + strjoin(string(size(v)), "x") + ">";
                elseif isstruct(v) && isscalar(v)
                    o.(f) = EphysDataset.optionsRecord(v);
                end
            end
            o = stringifyNonFinite(o);
        end

        function o = detectionSettings(acfg)
            %detectionSettings  The fields of an ArtifactConfig that decide
            %   which periods the automatic detection finds: all but the fill
            %   (Fill, NoiseBandHz, NoiseSeed), which says how they are erased.
            %   LocalReference only while it is on, so the settings (and the
            %   hashes of them) of a configuration without it stay as they were;
            %   the map itself is in the reference record (referenceInfo).
            %   Never ICA: the projection a detection read through is in the
            %   reference record (referenceInfo's ica, its model key and the
            %   components removed), and the settings of a configuration
            %   without ICA stay as they were. Nor LineNoise or
            %   DenoiseOrder, likewise (referenceInfo's lineNoise and
            %   order).
            o = EphysDataset.normalizeArtifactConfig(acfg);
            o = rmfield(o, {'Fill', 'NoiseBandHz', 'NoiseSeed', 'ICA', 'LineNoise', 'DenoiseOrder'});
            if ~o.LocalReference
                o = rmfield(o, 'LocalReference');
            end
        end

        function M = normalizeLocalReferenceMap(M)
            %normalizeLocalReferenceMap  A local reference map in its one form, or an error.
            %   M = EphysDataset.normalizeLocalReferenceMap(M): a struct array
            %   (or a cell array of scalar structs) with fields reference and
            %   channels, returned as a 1 x k struct array of exactly those
            %   fields: reference a positive whole number, channels a sorted
            %   row of distinct positive whole numbers, at least one. Groups
            %   are sorted by their first channel. A channel in two groups,
            %   or two groups with one reference channel, is an error
            %   (EphysDataset:LocalReference:Bad): each channel takes one
            %   reference, and one channel's groups are one group. [] or an
            %   empty struct is no map.
            empty = struct('reference', {}, 'channels', {});
            if isempty(M)
                M = empty;
                return
            end
            if iscell(M)
                if ~all(cellfun(@(c) isstruct(c) && isscalar(c), M))
                    error('EphysDataset:LocalReference:Bad', 'A local reference map is a list of groups (reference, channels).');
                end
                M = cellfun(@(c) EphysDataset.normalizeLocalReferenceMap(c), M(:).', 'UniformOutput', false);
                M = [empty, M{:}];
            end
            if ~isstruct(M) || ~all(isfield(M, {'reference', 'channels'}))
                error('EphysDataset:LocalReference:Bad', ...
                    'A local reference map is a struct array with fields reference and channels.');
            end
            out = repmat(struct('reference', 0, 'channels', zeros(1, 0)), 1, numel(M));
            for k = 1:numel(M)
                r = double(M(k).reference);
                c = M(k).channels;
                if isstring(c) || ischar(c); c = EphysDataset.parseChannelList(string(c)); end
                c = double(c);
                if ~(isscalar(r) && isfinite(r) && r >= 1 && r == round(r))
                    error('EphysDataset:LocalReference:Bad', ...
                        'Group %d: the reference must be one channel number, 1 or more.', k);
                end
                c = reshape(c, 1, []);
                if isempty(c) || ~all(isfinite(c) & c >= 1 & c == round(c))
                    error('EphysDataset:LocalReference:Bad', ...
                        'Group %d (reference %d): its channels must be channel numbers, 1 or more, at least one.', k, r);
                end
                out(k).reference = r;
                out(k).channels = unique(c);
            end
            if numel(unique([out.reference])) < numel(out)
                error('EphysDataset:LocalReference:Bad', ...
                    'Two groups have the same reference channel; make them one group.');
            end
            every = [out.channels];
            [u, ~, j] = unique(every);
            n = accumarray(j(:), 1);
            if any(n > 1)
                error('EphysDataset:LocalReference:Bad', ...
                    'Channel(s) %s are in more than one group; each channel takes one reference.', ...
                    EphysDataset.formatChannelList(reshape(u(n > 1), 1, [])));
            end
            first = arrayfun(@(g) g.channels(1), out);
            [~, ord] = sort(first);
            M = out(ord);
        end

        function [M, lost] = translateLocalReferenceMap(M, fromChannels, toChannels)
            %translateLocalReferenceMap  A local reference map moved to another recording's channels.
            %   [M, LOST] = EphysDataset.translateLocalReferenceMap(M, FROM, TO):
            %   M names channels (rows, 1-based) of a recording whose channel
            %   c is the probe's chanMap value FROM(c); it is returned on the
            %   rows of a recording whose channel c is TO(c) (each recording's
            %   recordedProbe INFO.probeChannel: hardware numbers when
            %   channels were disabled at acquisition). A channel TO does not
            %   have is left out of its group; a group left with none is
            %   dropped, and so is a group whose reference TO does not have:
            %   its reference (as M names it) is in LOST. FROM shorter than
            %   M's channels: those channels are not recorded (NaN).
            %
            %   See also EphysDataset.recordedProbe, EphysPipelineApp.saveLocalReference.
            M = EphysDataset.normalizeLocalReferenceMap(M);
            top = max([0, [M.reference], M.channels]);
            fromChannels = reshape(double(fromChannels), 1, []);
            fromChannels(end + 1:top) = NaN;
            toChannels = reshape(double(toChannels), 1, []);
            out = struct('reference', {}, 'channels', {});
            lost = zeros(1, 0);
            for g = reshape(M, 1, [])
                [ok, ref] = ismember(fromChannels(g.reference), toChannels);
                if ~ok
                    lost(end + 1) = g.reference; %#ok<AGROW>
                    continue
                end
                [tf, loc] = ismember(fromChannels(g.channels), toChannels);
                if ~any(tf); continue; end
                out(end + 1) = struct('reference', ref, 'channels', sort(loc(tf))); %#ok<AGROW>
            end
            M = EphysDataset.normalizeLocalReferenceMap(out);
        end

        function G = localReferenceRecord(M)
            %localReferenceRecord  A local reference map as the manifest gives it.
            %   G = EphysDataset.localReferenceRecord(M): a cell row (a JSON
            %   list, also of one; [] for none), one struct per group with the
            %   reference channel and its channels as a compact list
            %   (formatChannelList).
            M = EphysDataset.normalizeLocalReferenceMap(M);
            G = cell(1, numel(M));
            for k = 1:numel(M)
                G{k} = struct('reference', M(k).reference, ...
                    'channels', EphysDataset.formatChannelList(M(k).channels));
            end
        end

        function M = parseLocalReferenceRecord(G)
            %parseLocalReferenceRecord  The map a manifest's local_reference.groups holds (localReferenceRecord's inverse).
            %   jsondecode gives a struct array, a cell array (fields that
            %   differ) or [] for none; a value that is not a valid map is an
            %   error (EphysDataset:LocalReference:Bad).
            if isempty(G)
                M = struct('reference', {}, 'channels', {});
                return
            end
            if isstruct(G); G = num2cell(G); end
            M = EphysDataset.normalizeLocalReferenceMap(G);
        end

        function s = localReferenceText(M)
            %localReferenceText  A local reference map as one line of text: "2: 1-2; 3: 3-4".
            %   S = EphysDataset.localReferenceText(M): each group as its
            %   reference channel, a colon and its channels as a compact
            %   list (formatChannelList), the groups separated by
            %   semicolons; "" for no map. parseLocalReferenceText reads it
            %   back. The config keeps the probes' default maps so
            %   (Reference.LocalDefaultMaps).
            M = EphysDataset.normalizeLocalReferenceMap(M);
            s = "";
            if isempty(M); return; end
            parts = arrayfun(@(g) string(g.reference) + ": " + EphysDataset.formatChannelList(g.channels), M);
            s = strjoin(parts, "; ");
        end

        function M = parseLocalReferenceText(s)
            %parseLocalReferenceText  The map a line of text gives (localReferenceText's inverse).
            %   M = EphysDataset.parseLocalReferenceText("17: 1-16; 40: 33-48"):
            %   groups separated by semicolons, each a reference channel, a
            %   colon and its channels (numbers and ranges, separated by
            %   commas or spaces: parseChannelList). "" is no map. Text that
            %   is not of that form, or not a valid map, is an error
            %   (EphysDataset:LocalReference:Bad).
            s = strtrim(string(s));
            M = struct('reference', {}, 'channels', {});
            if isempty(s) || all(s == ""); return; end
            parts = strtrim(split(strjoin(s, ";"), ";"));
            parts = parts(parts ~= "");
            for k = 1:numel(parts)
                tok = regexp(parts(k), '^(\d+)\s*:\s*(\S.*)$', 'tokens', 'once');
                ch = [];
                if ~isempty(tok); ch = EphysDataset.parseChannelList(tok(2)); end
                if isempty(ch)
                    error('EphysDataset:LocalReference:Bad', ...
                        'Local reference group "%s": write it as the reference channel, a colon and its channels, e.g. "17: 1-16".', parts(k));
                end
                M(end + 1) = struct('reference', str2double(tok(1)), 'channels', ch); %#ok<AGROW>
            end
            M = EphysDataset.normalizeLocalReferenceMap(M);
        end

        function r = referenceRecord(ref)
            %referenceRecord  A common reference as the manifest's processing block gives it.
            %   R = EphysDataset.referenceRecord(REF), REF as referenceInfo or
            %   deriveSignals' INFO.reference: mode, channels as a compact
            %   list (formatChannelList) and signals when REF names them (the
            %   derived signals it was subtracted from). When REF has local (the local reference subtracted first,
            %   referenceInfo), local: its groups as localReferenceRecord
            %   gives them. When REF has ica (the ICA projection taken out
            %   first, icaRecord), ica: icaCompactRecord's (enabled, and
            %   while it is enabled method, key, remove and channels as
            %   compact lists; without UR and AR, which the outputs' own
            %   files keep). When REF has lineNoise (referenceInfo, while
            %   the line noise is removed), line_noise: its options; when
            %   it has order (the steps' order, while not their default),
            %   order.
            r = struct('mode', string(ref.mode), 'channels', EphysDataset.formatChannelList(ref.channels));
            if isfield(ref, 'signals')
                r.signals = cellstr(string(ref.signals));   % a JSON list, also of one
            end
            if isfield(ref, 'local')
                r.local = EphysDataset.localReferenceRecord(ref.local);
            end
            if isfield(ref, 'ica') && isstruct(ref.ica) && isscalar(ref.ica)
                r.ica = EphysDataset.icaCompactRecord(ref.ica);
            end
            if isfield(ref, 'lineNoise') && isstruct(ref.lineNoise) && isscalar(ref.lineNoise)
                r.line_noise = ref.lineNoise;   % the mains removal's options, while it is on
            end
            if isfield(ref, 'order') && string(ref.order) ~= ""
                r.order = string(ref.order);    % the steps' order, while it is not their default
            end
        end

        function c = icaCompactRecord(rec)
            %icaCompactRecord  An ICA record (icaRecord) without UR, AR and the measures.
            %   C = EphysDataset.icaCompactRecord(REC): enabled and, while
            %   REC is enabled, method, key, and remove and channels as
            %   compact lists (formatChannelList), and taper_um while REC's
            %   options have a TaperUm above 0. What the manifest's
            %   records and the caches' fingerprints keep: the key names
            %   the model, so key and remove name the projection. Not the
            %   choice's source (the manifest's ica block has it): marking
            %   the same components "manual" changes no output.
            c = struct('enabled', isfield(rec, 'enabled') && logical(rec.enabled));
            if ~c.enabled; return; end
            c.method = string(rec.method);
            c.key = string(rec.key);
            c.remove = EphysDataset.formatChannelList(rec.remove);
            c.channels = EphysDataset.formatChannelList(rec.channels);
            if isfield(rec, 'options') && isstruct(rec.options) && isfield(rec.options, 'TaperUm') ...
                    && isnumeric(rec.options.TaperUm) && isscalar(rec.options.TaperUm) && rec.options.TaperUm > 0
                c.taper_um = double(rec.options.TaperUm);   % only then, so the records without a taper are as they were
            end
        end
    end

    methods (Static, Hidden)
        function s = icaModelOptions(c)
            %icaModelOptions  The ICA options that decide which model a fit gives, as fingerprints and hashes take them.
            %   S = EphysDataset.icaModelOptions(C), C an ICA section
            %   (ArtifactConfig.ICA, or a pipeline config's ICA section,
            %   whole or not): those of its fields Method, NumComponents,
            %   FitHighpassHz, FitSegmentSec and FitSamples that C has, in
            %   that order, and Tolerance when it is set: not NaN and not
            %   the method's own (icaSolverDefaults; picard's when C has no
            %   Method, as normalizeICA fills it). A Tolerance equal to the
            %   method's own fits the same model as NaN, so both give the S
            %   made before the option existed. Groups, when C has it
            %   and it is not "all" (one model per shank is another model;
            %   "all" gives the S made before the option existed).
            %   FitLowpassHz last, when C has it and it is not 0 (a
            %   low-passed sample fits another model; 0, no low-pass, gives
            %   the S made before the option existed). Not
            %   TaperUm: it keeps the model (icaHash and the outputs' hashes
            %   hold it, icaTaperKey). Not MaxIterations (a fit
            %   stops where it converges; a fit kept under KeepUnconverged
            %   stopped at the limit, but its model has a key of its own,
            %   from its U, and prepareICA fits it again when the limit
            %   changes), KeepUnconverged (a fit that converged is the same
            %   either way), Device (the CPU and the GPU fit
            %   the same model up to rounding), Selection, LineHz or the
            %   Suggest_* rules (they decide only which components a
            %   dataset never reviewed is suggested): changing those keeps
            %   the model. The one list of them: the model's fingerprint
            %   (prepareICA), the outputs' hashes (EphysPipeline.configHash)
            %   and the key of the denoised recording's envelope
            %   (EphysTraceSource.appliedICA) take S, so they agree on what
            %   fits another model.
            s = struct();
            for f = ["Method" "NumComponents" "FitHighpassHz" "FitSegmentSec" "FitSamples"]
                if isfield(c, f); s.(f) = c.(f); end
            end
            if isfield(c, 'Tolerance')
                t = c.Tolerance;
                method = EphysDataset.defaultICA().Method;
                if isfield(c, 'Method'); method = c.Method; end
                known = ((ischar(method) && isrow(method)) || isStringScalar(method)) && ismember(string(method), ["picard" "rica"]);
                own = isnumeric(t) && isscalar(t) && (isnan(t) || (known && t == icaSolverDefaults(method).Tolerance));
                if ~own   % only then, so the method's own typed in, NaN and a section from before the option agree
                    s.Tolerance = t;
                end
            end
            if isfield(c, 'Groups') && ~isequal(string(c.Groups), "all")   % only then, likewise
                s.Groups = string(c.Groups);
            end
            if isfield(c, 'FitLowpassHz') && ~isequal(c.FitLowpassHz, 0)   % only then, likewise
                s.FitLowpassHz = c.FitLowpassHz;
            end
        end
    end

end


function s = stitchRecord(S, Fs)
%stitchRecord  The manifest's stitch block: the recordings joined, where each lies in the rows and in time.
n = numel(S.parts);
p = cell(1, n);
for k = 1:n
    q = S.parts(k);
    p{k} = struct('name', q.name, 'folder', q.folder, 'start', string(q.start, "yyyy-MM-dd HH:mm:ss"), ...
        'first_sample', q.first_row, 'num_samples', q.num_samples, 'start_s', (q.first_row - 1) / Fs, ...
        'duration_s', q.duration_s, 'gap_before_s', q.gap_before_s, 'num_files', q.num_files, ...
        'behavior_file', q.behavior_file);
end
s = struct('file', S.file, 'created', S.created, 'num_recordings', n, 'parts', {p}, ...
    'behavior', struct('file', S.behavior.file, 'sources', {cellstr(S.behavior.sources)}, ...
        'recording_parts', {num2cell(S.behavior.recording_parts)}));
end


function s = perFileSummary(pf)
%perFileSummary  The manifest's per-file list: name, samples and, where the reader
%   found the acquisition clock jump (PerFile.numGaps, .gapBefore), the number
%   of jumps inside the file and the samples missing before it (null for the
%   first file). [] when the reader gave no per-file summary.
s = struct('name', {}, 'samples', {}, 'num_gaps', {}, 'gap_before', {});
for k = 1:numel(pf)
    e = struct('name', "", 'samples', NaN, 'num_gaps', NaN, 'gap_before', NaN);
    if isfield(pf, 'name'); e.name = string(pf(k).name); end
    if isfield(pf, 'numAmplifierSamples'); e.samples = pf(k).numAmplifierSamples; end
    if isfield(pf, 'numGaps') && ~isempty(pf(k).numGaps); e.num_gaps = pf(k).numGaps; end
    if isfield(pf, 'gapBefore') && ~isempty(pf(k).gapBefore); e.gap_before = pf(k).gapBefore; end
    s(end+1) = e; %#ok<AGROW>
end
end


function h = textHash(txt)
%textHash  Two 32-bit FNV-1a hashes of the UTF-8 bytes of TXT, as 16 hexadecimal digits.
b = uint64(unicode2native(char(txt), 'UTF-8'));
m = uint64(4294967296);
h1 = uint64(2166136261); p1 = uint64(16777619);
h2 = uint64(2654435769); p2 = uint64(2246822519);
for k = 1:numel(b)
    h1 = mod(bitxor(h1, b(k)) * p1, m);
    h2 = mod(bitxor(h2, b(k)) * p2, m);
end
h = sprintf('%08x%08x', h1, h2);
end


function s = manifestStamp(file, m)
%manifestStamp  What identifies the state of a manifest file: its "updated"
%   value and its size in bytes, "<updated>|<bytes>". M is the manifest
%   decoded or written (a hand-edited file may have no "updated").
u = "";
if isstruct(m) && isfield(m, 'updated') && (ischar(m.updated) || (isstring(m.updated) && isscalar(m.updated)))
    u = string(m.updated);
end
d = dir(file);
b = 0;
if ~isempty(d); b = d(1).bytes; end
s = u + "|" + b;
end


function X = readMargined(obj, off, n, m, steps, fill)
%readMargined  Rows OFF .. OFF+N-1 (0-based) of the recording taken through
%   STEPS (applyDenoise), read with M rows of the recording on either side
%   (as far as it goes: the reader's window read stops at its end) so the
%   line noise settles over them, then the margins dropped. FILL ([k x 2]
%   s, the periods filled at Detection's place, [] for none): each period
%   that reaches those rows is read whole, with the rows its fill takes its
%   levels from (fillEdges) and M more around them, so it is filled as in a
%   read of the whole recording.
if nargin < 6; fill = zeros(0, 2); end
N = obj.NumSamples;
lo = off - m;
hi = off + n + m;   % exclusive
if ~isempty(fill)
    Nr = N;
    if ~isfinite(Nr); Nr = Inf; end
    rows = EphysDataset.artifactSamples(fill, obj.Fs, Nr) - 1;   % 0-based [first last]
    reach = rows(:, 2) >= lo & rows(:, 1) < hi;
    if any(reach)
        [w, skip] = fillEdges(obj.Fs, EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).PadMs);
        lo = min(lo, min(rows(reach, 1)) - w - skip - m);
        hi = max(hi, max(rows(reach, 2)) + 1 + w + skip + m);
    end
end
a = max(0, lo);
b = hi;
if isfinite(N); b = min(b, N); end
X = obj.Reader.readWindowUV(a, max(0, b - a));
X = obj.applyDenoise(X, FirstRow=a + 1, Steps=steps, FillPeriods=fill);
k = off - a;
X = X(k + 1 : min(size(X, 1), k + n), :);
end


function fill = readFill(obj, steps, given)
%readFill  The periods a read through STEPS fills at Detection's place: none
%   ([]) when STEPS holds no "Detection" (denoiseSteps), else GIVEN (the
%   read's FillPeriods) or, when that is NaN, the dataset's own (fillPeriods).
fill = zeros(0, 2);
if ~any(steps == "Detection")
    return
end
if isequaln(given, NaN)
    fill = obj.fillPeriods();
else
    fill = double(reshape(given, [], 2));
end
end


function tf = denoiseOption(opts)
%denoiseOption  The Denoise option of readChunkUV / readWindowUV: the value
%   of Reference when it is not given.
tf = opts.Reference;
if ~isempty(opts.Denoise); tf = opts.Denoise; end
end


function s = editableState(obj)
%editableState  The properties the manifest holds that someone can change:
%   what applyManifest restores and writeManifest writes back, as a struct.
%   mergeManifest compares it with the state noted at the last read or write.
s = struct();
for name = ["ProbeFile" "ExcludeChannels" "Tags" "ReferenceExclude" "ReferenceExcludeSource" ...
        "LocalReferenceMap" "LocalReferenceProbe" "BadChannels" "BadChannelsSource" ...
        "ICARemove" "ICARemoveSource" "ICAModelKey" "ManualArtifacts" "ArtifactAdjustments" "SortingDir" ...
        "BehaviorFile" "TrialPairing" "Processing" "Custom" "Variables" "VariableHistory"]
    s.(name) = obj.(name);
end
end


function s = manifestLinks(m)
%manifestLinks  The probe, sorting folder and behavior file a manifest M records ("" = none).
%   A struct with the fields ProbeFile, SortingDir (only one picked by hand,
%   source "manual") and BehaviorFile; one whose block M does not have is
%   left out. M is the manifest decoded or written.
s = struct();
links = ["ProbeFile" "probe" "file"; "SortingDir" "sorting" "results_dir"; "BehaviorFile" "behavior" "file"];
for k = 1:height(links)
    b = fieldOrEmpty(m, links(k, 2));
    v = fieldOrEmpty(b, links(k, 3));
    if ~(ischar(v) || isstring(v)) || ~isscalar(string(v)); continue; end
    s.(links(k, 1)) = string(v);
    if links(k, 1) == "SortingDir" && ~isequal(string(fieldOrEmpty(b, 'source')), "manual"); s.SortingDir = ""; end
end
end


function v = fieldOrEmpty(s, f)
%fieldOrEmpty  S.(F), or [] when S has no such field.
v = [];
if isstruct(s) && isfield(s, f); v = s.(f); end
end


function [ids, vals] = tsvColumns(file)
%tsvColumns  Columns 1 (as numbers) and 2 (trimmed text, unquoted) of a phy
%   .tsv below its header row; empty when the file is missing or unreadable.
ids = zeros(0, 1); vals = strings(0, 1);
try
    lines = splitlines(string(fileread(file)));
catch
    return
end
lines = lines(strtrim(lines) ~= "");
if numel(lines) < 2; return; end
tab = sprintf('\t');
rows = lines(2:end) + tab;
rest = extractAfter(rows, tab) + tab;
ids  = str2double(strip(strtrim(extractBefore(rows, tab)), '"'));
vals = strip(strtrim(extractBefore(rest, tab)), '"');
end


function rows = mergeRows(rows)
%mergeRows  Sorted union of [k x 2] inclusive [first last] row ranges; ranges
%   that overlap or touch ([3 5] and [6 9]) become one.
if isempty(rows)
    rows = zeros(0, 2);
    return
end
rows = sortrows(rows, 1);
out = rows(1, :);
for k = 2:size(rows, 1)
    if rows(k, 1) <= out(end, 2) + 1
        out(end, 2) = max(out(end, 2), rows(k, 2));
    else
        out(end+1, :) = rows(k, :); %#ok<AGROW>
    end
end
rows = out;
end
