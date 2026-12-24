function s = defaults(section)
%defaults  Default settings of one config section (schema v1).
%   S = EphysPipelineConfig.defaults("Spikes") etc. The defaults are the
%   single source of truth for field names, types and shapes: normalizeSection
%   coerces every assigned value to match them.
%
%   Continuous-signal defaults mirror EphysDataset.deriveSignals; detection
%   defaults mirror EphysDataset.detectSpikes, but for Coincidence, on
%   ("remove") here, where the step finds each dataset's probe; the artifact and reference
%   defaults come from EphysDataset.defaultArtifactConfig.

arguments
    section (1,1) string
end

switch section
    case "Project"
        s = struct( ...
            'Root',       "", ...            % folder scanned for recordings
            'Recursive',  true, ...          % search every sub-folder; false = Root and the folders directly in it
            'OutputRoot', "", ...            % "" = outputs next to each recording
            'Selection',  "all", ...         % "all" | "list"
            'Datasets',   string.empty(1,0), ... % root-relative keys when "list"
            'NamePattern',  EphysDataset.DefaultNamePattern, ... % see parseNameTokens; labels sorted units
            'TokenColumns', "SubjectID", ...  % list text: tokens shown as dataset-table columns
            'SaveScript',   true, ...         % each run saves the standalone script as <Root>/pipeline_<Name>.m
            'AutoTag',      false, ...        % a scan tags each dataset it finds for the first time (no manifest yet)
            'NewDatasetTags', string.empty(1,0), ... % the tags those datasets get (TagSet rules, at most TagSet.MaxTags)
            'Filters', struct( ...            % the Project table's filters: what it shows, not what a run takes
                'Tokens',      struct(), ...  % name token -> filter text (* ? wildcards, commas separate alternatives)
                'Tags',        "", ...        % tags picked or typed, comma-separated ("" = any)
                'TagMode',     "any", ...     % "any" | "all" of Tags
                'ExcludeTags', "", ...        % leave out the datasets holding any of these
                'Search',      "", ...        % words in the name, key or tags
                'Status',      string.empty(1,0)));  % states ticked under Status: (datasetStatus keys)

    case "Acquisition"
        % Reader options (EphysReader): each reader reads its own sub-struct.
        s = struct( ...
            'OpenEphys', struct( ...
                'Recordings', "concatenate", ... % "concatenate" | "separate" | "single": several recordings in one session
                'RecordNode', "", ...            % Record Node id ("" = the only one; the lowest id when several)
                'Stream',     "", ...            % continuous stream ("" = the one with the most headstage channels)
                'EventStream', ""), ...          % stream whose TTL events to use when they sit on another stream than the continuous data ("" = the stream's own); matched by folder or stream name, case ignored
            'TDT', struct( ...
                'Stream',           "", ...      % stream store read as the amplifier channels ("" = the most channels, then the highest rate)
                'GainToMicrovolts', NaN));       % microvolts per stored unit (NaN = 1e6 for float streams, which TDT stores in volts)

    case "Parallel"
        s = struct( ...
            'Enabled',    false, ...  % artifacts + spike detection chunks, and the background sorting .bin, on a process pool
            'MaxWorkers', NaN);       % cap on chunks in flight; NaN = from free memory

    case "Probe"
        s = struct( ...
            'DefaultProbeFile',       "", ...  % assigned to datasets without a probe
            'WriteDefaultToManifest', false, ...
            'AutoAssign',   false, ...                % apply the rules below to datasets without a probe (on Scan, in the probe check)
            'RuleSubjects', string.empty(1,0), ...    % subject patterns (* and ?; "*" = every dataset), first match wins
            'RuleProbes',   string.empty(1,0));       % the probe file of each rule

    case "Reference"
        % The common reference every step subtracts once from its read of the
        % recording (carried onto the datasets' ArtifactConfig).
        a = EphysDataset.defaultArtifactConfig();
        s = struct( ...
            'Mode',    a.Reference, ...         % "none" | "car" | "cmr"
            'BadLow',  a.ReferenceBadLow, ...   % suggested out of the reference below this x median noise
            'BadHigh', a.ReferenceBadHigh, ...  % ... and above this
            'Local',            a.LocalReference, ... % subtract each dataset's local reference (a channel per shank or probe, its manifest) before Mode
            'LocalAutoAssign',    false, ...             % a dataset without a local reference takes its probe's default (on Scan, and as a run starts)
            'LocalDefaultProbes', string.empty(1,0), ... % the probe files that have a default local reference (matched by file name)
            'LocalDefaultMaps',   string.empty(1,0));    % each one's map, on the probe's channels (c = chanMap value c-1): "17: 1-16; 40: 33-48"

    case "ICA"
        % ICA denoising of the amplifier data: fitted once per dataset on a sample of
        % the recording, the components chosen are projected out of every read
        % (before the references). EphysDataset.defaultICA is the one source.
        i = EphysDataset.defaultICA();
        s = struct( ...
            'Enabled',       i.Enabled, ...       % fit the model and remove the chosen components in every step
            'Method',        i.Method, ...        % "picard" (bundled: toolboxes/picard_matlab) | "rica" (Statistics and Machine Learning Toolbox)
            'Groups',        i.Groups, ...        % "all" (one model of every channel) | "shank" (a model per shank of the probe, kcoords)
            'NumComponents', i.NumComponents, ... % NaN = the rank of the fit sample (one per channel when full rank)
            'FitHighpassHz', i.FitHighpassHz, ... % zero-phase high-pass of the fit sample only (the data are not filtered); 0 = none
            'FitLowpassHz',  i.FitLowpassHz, ...  % zero-phase low-pass of the fit sample only; 0 = none (default); with the high-pass, a band-pass
            'FitSegmentSec', i.FitSegmentSec, ... % length of each segment of the fit sample, seconds
            'FitSamples',    i.FitSamples, ...    % rows wanted in the fit sample (at least 30 x channels^2 are used)
            'Tolerance',     i.Tolerance, ...     % convergence threshold of the fit; NaN = the method's own (picard 1e-7, rica 1e-6)
            'MaxIterations', i.MaxIterations, ... % iterations the fit may take before it fails; NaN = the method's own (picard 500, rica 1000)
            'KeepUnconverged', i.KeepUnconverged, ... % keep a fit that did not converge, as it ended, instead of failing (its components may not be fully separated)
            'Device',        i.Device, ...        % "cpu" | "gpu": where picard's fit runs (gpu: Parallel Computing Toolbox, an NVIDIA GPU; rica always on the CPU)
            'TaperUm',       i.TaperUm, ...       % 0 = none; else each removed component is taken out in full at its peak site and less with distance (a Gaussian of this width, um)
            'Selection',     i.Selection, ...     % "manual" (pick the components in the app) | "auto" (take the suggestion)
            'LineHz',        i.LineHz, ...        % mains frequency the line-noise measure looks at (Hz)
            'Suggest_Breadth',       i.Suggest_Breadth, ...       % global rule: mixing weights spread over this share of the channels (0-1] ...
            'Suggest_CarCorr',       i.Suggest_CarCorr, ...       % ... and the source correlates with the channel mean at least this much [0, 1]; either NaN = rule off
            'Suggest_LineRatio',     i.Suggest_LineRatio, ...     % line-noise rule: power at the mains peaks over its neighbors, at least this; NaN = off
            'Suggest_Kurtosis',      i.Suggest_Kurtosis, ...      % kurtosis at least this (spiky sources); NaN = off
            'Suggest_ArtifactRatio', i.Suggest_ArtifactRatio);    % energy share in the artifact periods over their share of rows, at least this; NaN = off

    case "LineNoise"
        % Mains interference removed from every read of the recording
        % (removeLineNoise), at its place in Denoise.Order; carried onto the
        % datasets' ArtifactConfig.LineNoise. EphysDataset.defaultLineNoise is
        % the one source.
        l = EphysDataset.defaultLineNoise();
        s = struct( ...
            'Enabled',        l.Enabled, ...         % remove it in every step
            'Hz',             l.Hz, ...              % the nominal line frequency (50 in Europe)
            'Harmonics',      l.Harmonics, ...       % 1 = Hz itself
            'WindowSec',      l.WindowSec, ...       % the fit window
            'MaxDeviationHz', l.MaxDeviationHz, ...  % how far the line may be from Hz
            'Tracking',       l.Tracking, ...        % "window" | "global" | "fixed"
            'SmoothWindows',  l.SmoothWindows, ...   % odd: running median of the window frequencies
            'PerChannel',     l.PerChannel, ...      % one frequency for all channels
            'Gate',           l.Gate, ...            % "soft" | "hard" | "none"
            'MinSNR',         l.MinSNR);             % dB: the "hard" gate's threshold

    case "Denoise"
        % The order every read takes the line noise, ICA and the reference in
        % (EphysDataset.applyDenoise), with the place the automatic artifact
        % detection reads the recording at ("Detection": the steps before it
        % only); carried onto the datasets' ArtifactConfig.DenoiseOrder.
        s = struct( ...
            'Order', EphysDataset.DefaultDenoiseOrder);   % a permutation of "LineNoise" "ICA" "Reference" "Detection"

    case "Behavior"
        s = struct( ...
            'Enabled',           false, ...
            'Search',            true, ...    % look in SearchDirs for a session per dataset (off: associated sessions only)
            'SearchDirs',        string.empty(1,0), ...
            'Match',             "prefix-then-time", ...  % "prefix" | "time" | "prefix-then-time"
            'MaxStartOffsetMin', 30, ...
            'Overwrite',         false, ...   % re-match datasets that already have a file
            'WriteFile',         true, ...    % save <Name>_behavior.mat for associated datasets
            'PairTrials',        true, ...    % pair trials in order with TrialLine intervals (needs review)
            'AutoApprove',       false, ...   % approve a pairing whose trial / interval counts match without cuts
            'TrialLine',         "InTrial", ...  % digital line that is on during each trial
            'DerivedEvents',     repmat(EphysPipelineConfig.defaults("DerivedEvent"), 1, 0));  % new lines cut from a line by trial conditions (deriveEvents)

    case "DerivedEvent"
        % One entry of Behavior.DerivedEvents (see deriveEvents).
        s = struct( ...
            'Name',       "", ...                 % the new line's name (a valid identifier)
            'Line',       "Trial", ...            % the line whose intervals are taken ("Trial" = the trial line)
            'Conditions', string.empty(1,0), ...  % logical expressions over the trial columns, e.g. "Depth >= -6"
            'Combine',    "all", ...              % "all": every condition holds; "any": at least one
            'InDataset',  false);                 % also in the extract's events and as a trials column

    case "Artifacts"
        a = EphysDataset.defaultArtifactConfig();
        s = struct( ...
            'Enabled',        false, ...       % automatic detection (manual periods always apply)
            'ExcludeBadChannels', a.ExcludeBadChannels, ... % leave each dataset's bad channels (Reference.BadLow / BadHigh) out of every step
            'Method',         a.Method, ...
            'Threshold',      a.Threshold, ...
            'RmsWindowMs',    a.RmsWindowMs, ...
            'MergeGapMs',     a.MergeGapMs, ...
            'MinChannels',    a.MinChannels, ...
            'PadMs',          a.PadMs, ...
            'Filter',         a.Filter, ...
            'FilterType',     a.FilterType, ...
            'FilterCutoff',   a.FilterCutoff, ...
            'FilterOrder',    a.FilterOrder, ...
            'CommonModeUnreferenced', a.CommonModeUnreferenced, ... % under a reference, also flag the unreferenced common mode
            'CommonModeThreshold',    a.CommonModeThreshold, ...    % uV: that test's threshold
            'Fill',           a.Fill, ...          % erase artifacts with noise or zeros
            'NoiseBandHz',    a.NoiseBandHz, ...   % band the noise level is measured in
            'NoiseSeed',      a.NoiseSeed, ...     % RNG seed for the fill
            'ApplyToSorting', true, ...        % automatic periods too (manual ones always apply)
            'ApplyToSpikes',  true, ...
            'ApplyToSignals', true, ...
            'CacheIntervals', true);

    case "Sorting"
        ks4 = struct();
        spec = EphysPipelineConfig.kilosortParamSpec();
        for i = 1:numel(spec)
            ks4.(spec(i).name) = ks4Default(spec(i));
        end
        s = struct( ...
            'Enabled',      false, ...
            'Sorter',       "kilosort4", ...   % "kilosort4" (native, KS4 below) | a SpikeInterface sorter ("spykingcircus2", ...)
            'PythonExe',    "", ...
            'CondaEnv',     "", ...
            'Execution',    "background", ...  % "background" | "blocking"
            'MaxConcurrent', 1, ...             % background runs at once; the rest wait for a free slot
            'Devices',      string.empty(1,0), ...   % torch devices shared out ("cuda:0" "cuda:1"); none = Kilosort4's choice
            'DryRun',       false, ...
            'SkipExisting', true, ...           % skip datasets that already have results (a re-sort takes hours and sets the curation aside)
            'BinDir',       "", ...             % folder the sorting .bin is written to; "" = each dataset's output folder
            'BinFilter',    true, ...           % write the .bin band-pass filtered (the sorter and phy see the spike band)
            'BinHighpassHz', 300, ...           % its high-pass cut-off, Hz (Kilosort4's own highpass_cutoff by default)
            'BinLowpassHz', 6000, ...           % its low-pass cut-off, Hz (0 = none: high-pass only)
            'KS4',          ks4, ...
            'KS4ExtraJSON', "", ...
            'SIParams',     struct(), ...       % per SpikeInterface sorter: SIParams.<sorter> = its parameters as JSON text ("" = defaults)
            'Quality',      unitQualityCriteria());   % good-unit criteria: the Review tab and the QC report (unitQualityPass)

    case "Signals"
        s = struct( ...
            'Enabled',            false, ...
            'OutputDir',          "", ...
            'Suffix',             "_extract", ...
            'SeparateFiles',      true, ...    % one <Name><Suffix>_<TYPE>.mat per signal type
            'MatVersion',         "-v7.3", ...
            'OverwriteStale',     false, ...   % with <TYPE>_Overwrite off, still write again a file made with other options than these (plan: "exists: stale")
            'LFP',                true, ...
            'MUA',                false, ...
            'SPIKE',              false, ...
            'AUX',                false, ...   % aux (accelerometer) inputs, when recorded
            'CSD',                false, ...   % current source density along the probe's columns (iCSD / kCSD), from potentials derived at CSD_Fs
            'LFP_Overwrite',      false, ...   % replace an existing LFP file (off: keep it); one combined file is replaced when any computed signal's is on
            'MUA_Overwrite',      false, ...   % ... the MUA file
            'SPIKE_Overwrite',    false, ...   % ... the SPIKE file
            'AUX_Overwrite',      false, ...   % ... the AUX file
            'CSD_Overwrite',      false, ...   % ... the CSD file
            'BlankArtifacts',     true, ...    % erase the artifact periods before deriving; recorded in every file
            'LFP_Reference',      false, ...   % subtract the reference (the Reference section) from the LFP
            'MUA_Reference',      true, ...    % ... from the MUA
            'SPIKE_Reference',    true, ...    % ... from the SPIKE band
            'CSD_Reference',      false, ...   % ... from the potentials the CSD is estimated from
            'LFP_ICA',            true, ...    % remove the ICA components (the ICA section, when on) from the LFP
            'MUA_ICA',            true, ...    % ... from the MUA
            'SPIKE_ICA',          true, ...    % ... from the SPIKE band
            'CSD_ICA',            true, ...    % ... from the potentials the CSD is estimated from
            'LFP_Fs',             1000, ...
            'LFP_HighpassOn',     false, ...
            'LFP_HighpassHz',     1, ...
            'LFP_LowpassOn',      false, ...
            'LFP_LowpassHz',      300, ...
            'LFP_NotchOn',        false, ...
            'LFP_NotchHz',        "60", ...    % list text, e.g. "60, 120, 180"
            'LFP_NotchBW',        2, ...
            'MUA_Fs',             2000, ...
            'MUA_IntegrationHz',  1000, ...
            'MUA_bpLoHi',         [300 5000], ...
            'SPIKE_KeepOriginal', true, ...
            'SPIKE_Fs',           20000, ...   % used only when KeepOriginal is off
            'SPIKE_bpLoHi',       [300 5000], ...
            'CSD_Fs',             1000, ...    % the CSD's potentials: their own rate and filters, as the LFP's
            'CSD_HighpassOn',     false, ...
            'CSD_HighpassHz',     1, ...
            'CSD_LowpassOn',      false, ...
            'CSD_LowpassHz',      300, ...
            'CSD_NotchOn',        false, ...
            'CSD_NotchHz',        "60", ...    % list text, e.g. "60, 120, 180"
            'CSD_NotchBW',        2, ...
            'CSD_Method',         "spline", ...  % iCSD: "spline" | "delta" | "step" | "standard"; kCSD-python: "kcsd"
            'CSD_Layout',         "1d", ...    % "1d": a depth profile per column | "2d": (x, depth) over each shank (kcsd only)
            'CSD_Columns',        "auto", ...  % a shank with several x positions, 1-D (laminarColumns): "auto" | "separate" | "merged"
            'CSD_Grid',           "sites", ... % where the CSD is estimated: "sites" (at the electrodes) | "step" (every CSD_StepUm)
            'CSD_StepUm',         20, ...      % um, for CSD_Grid "step": from 5 up to a column's own channel spacing (a larger step is that spacing)
            'CSD_Cond',           0.3, ...     % S/m, the tissue's conductivity (iCSD and kCSD)
            'CSD_CondTop',        NaN, ...     % S/m, the medium above the surface (iCSD); NaN = CSD_Cond
            'CSD_DiamMm',         0.5, ...     % mm, the active column's diameter (iCSD delta / step / spline)
            'CSD_SmoothMm',       0.1, ...     % mm, the Gaussian smoothing (iCSD spline / step); 0 = none
            'CSD_ThreePoint',     true, ...    % the 3-point (Hamming) smoothing of iCSD delta / standard
            'CSD_Vaknin',         true, ...    % iCSD standard: duplicate the end channels (Vaknin)
            'CSD_SurfaceMm',      NaN, ...     % mm, the top channel's depth below the surface (iCSD); NaN = one channel spacing
            'CSD_KSelect',        "cv", ...    % kCSD's R and lambda: "cv" (cross-validated on a sample) | "lcurve" (L-curve on a sample) | "fixed"
            'CSD_KR',             0.23, ...    % mm, the basis width R ("fixed")
            'CSD_KLambda',        0, ...       % the ridge lambda ("fixed")
            'CSD_KRs',            "", ...      % list text, mm: the Rs tried ("cv" / "lcurve"); "" = from each column's spacing
            'CSD_KLambdas',       "", ...      % list text: the lambdas tried; "" = kCSD's own
            'CSD_KSampleN',       2000, ...    % samples of the session R and lambda are chosen on (evenly spread, outside the artifact periods)
            'CSD_KH',             1, ...       % mm, the thickness the sources fill (kCSD's h)
            'CSD_KNSources',      1000, ...    % basis sources requested (kCSD's n_src_init)
            'CSD_KSrcType',       "gauss", ... % "gauss" | "step" | "gauss_lim"
            'CSD_KExtMm',         0, ...       % mm the estimate extends past the channels (CSD_Grid "step")
            'LabelField',         "custom", ...  % "custom" | "native": channel, aux and digital-line names
            'LineNames',          string.empty(1,0), ...  % "native=name" digital-line names, e.g. "TTL4=InTrial"
            'InvertedLines',      string.empty(1,0), ...  % digital lines on while low (onset = falling edge)
            'KeepChannels',       "", ...
            'BadMode',            "none", ...  % "none" | "manual" | "auto"
            'BadThreshold',       3, ...
            'BadList',            "", ...
            'ChannelRemap',       "", ...
            'ExcludeHandling',    "none");     % "none" | "drop" | "interpolate" (manifest exclusions)

    case "Spikes"
        s = struct( ...
            'Enabled',         false, ...
            'Filter',          true, ...
            'Band',            [500 5000], ...
            'FilterOrder',     4, ...
            'Polarity',        "negative", ...
            'ThresholdMethod', "mad", ...
            'Threshold',       NaN, ...        % NaN = detectSpikes' default for the method
            'ThresholdScope',  "chunk", ...    % noise per "chunk" | over the whole "recording" (a first pass)
            'Align',           "auto", ...   % the extremum Polarity looks for: trough / peak / extremum
            'AlignWindowMs',   1, ...
            'MinPeriodMs',     1, ...
            'MaxAmplitudeUV',  Inf, ...
            'Coincidence',     "remove", ...   % one spike on neighboring sites: "remove" the copies (keep the largest) | "tag" them | "none"
            'CoincidenceRadiusUm', 50, ...     % sites this close on the probe are neighbors
            'CoincidenceJitterMs', 0.5, ...    % troughs this close in time are one spike
            'Waveforms',       false, ...
            'WindowMs',        [-0.5 1.5], ...
            'WaveformSource',  "filtered", ...
            'EdgeHandling',    "nan", ...
            'Channels',        "all", ...      % "all" | "excludeManifest" | "list"
            'ChannelList',     "", ...
            'ArtifactMode',    "erase", ...   % artifact periods: "erase" them before detection | "reject" the events in them | "none"
            'MaxChunkSamples', NaN, ...
            'EdgePadMs',       NaN, ...
            'OutputDir',       "", ...
            'Suffix',          "_spikes", ...
            'MatVersion',      "-v7.3", ...
            'Overwrite',       false, ...
            'OverwriteStale',  false);    % with Overwrite off, still write again a file made with other options than these (plan: "exists: stale")

    case "Export"
        s = struct( ...
            'Enabled',         false, ...
            'Formats',         string.empty(1,0), ...   % subset of EphysPipelineConfig.ExportFormats
            'Signals',         string.empty(1,0), ...   % [] = every signal in the extract
            'IncludeUnits',    true, ...
            'UnitQuality',     true, ...        % the units carry their quality metrics (EphysDataset.unitQuality)
            'IncludeEvents',   true, ...
            'Groups',          ["good" "mua"], ...
            'NWB',             nwbDefaults(), ...  % the "nwb" format: metadata and the Python that writes it
            'OutputDir',       "", ...
            'Overwrite',       false, ...
            'OverwriteStale',  false);    % with Overwrite off, still write again a file made with other options than these (plan: "exists: stale")

    case "Analysis"
        % An EphysFigGenApp config run over the pipeline's selected
        % datasets (EphysPipeline.runAnalysis); its own Source is not used.
        s = struct( ...
            'Enabled',    false, ...
            'ConfigFile', "", ...     % the analysis config (.json), read when the step runs
            'Figures',    true, ...   % write the figure files (the analysis config's Export section: formats, folder, names)
            'Report',     true);      % write the report (its Report section: HTML / PDF, folder, one or one per dataset)

    case "Transfer"
        % Copy or move each dataset's outputs to <Destination>/<dataset key>
        % (the raw data's subject/session folders), in the background
        % (OutputTransfer; EphysPipeline.run, transferOutputs). Not a step.
        s = struct( ...
            'Enabled',     false, ...
            'Destination', "", ...         % the folder the dataset folders go in (a full path)
            'Method',      "copy", ...     % "copy" | "move": copy, then remove the copied files here once the run is over
            'When',        "step", ...     % "step": each output once its step has written it | "run": every output once the run is over
            'IfExists',    "version", ...  % the dataset's folder is there: "version" (a new <key>_v2, _v3, ...) | "overwrite" | "skip" (files already there)
            'Verify',      "size");        % "size" (and time) | "hash" (SHA-256 of each file and its copy)

    case "AnalysisCopy"
        % Copy the files EphysFigGenApp reads (AnalysisCopyDialog) once a Run
        % has made them. What is copied and where is not here: it is the
        % settings last used in the copy window (AnalysisCopyDialog.settings).
        % Not a step; EphysPipelineApp acts on it.
        s = struct('Enabled', false);

    otherwise
        error('EphysPipelineConfig:BadSection', 'Unknown section "%s".', section);
end
end


function v = ks4Default(p)
%ks4Default  Typed default of one Kilosort4 parameter (see kilosortParamSpec).
switch p.kind
    case 'bool',     v = logical(p.default);
    case {'int', 'float'}, v = double(p.default);
    case 'floatinf'
        [v, ~] = EphysPipelineConfig.ks4ParamFromText('floatinf', p.default);
    case 'nullable'
        [v, ~] = EphysPipelineConfig.ks4ParamFromText('nullable', p.default);
    case 'vector'
        [v, ~] = EphysPipelineConfig.ks4ParamFromText('vector', p.default);
    otherwise
        v = p.default;
end
end


function n = nwbDefaults()
%nwbDefaults  Export.NWB: the NWB file's metadata (nothing is made up: "" is
%   not written) and the Python, with pynwb and nwbinspector, that writes it.
n = struct( ...
    'SessionDescription',    "", ...                 % "" = "<Name>: extracellular recording, exported by ephys_analysis"
    'ExperimentDescription', "", ...
    'Experimenter',          string.empty(1,0), ...  % "Last, First" per person
    'Lab',                   "", ...
    'Institution',           "", ...
    'Keywords',              string.empty(1,0), ...
    'Location',              "", ...                 % brain region of the electrodes ("" = "unknown")
    'SubjectId',             "", ...                 % "" = the name pattern's SubjectID, else the behavior's
    'Species',               "", ...                 % e.g. "Mus musculus" (Latin binomial or NCBI taxonomy URL)
    'Sex',                   "", ...                 % "F" | "M" | "U" (unknown) | "O" (other)
    'Age',                   "", ...                 % ISO 8601 duration, e.g. "P90D"
    'SubjectDescription',    "", ...
    'Strain',                "", ...
    'Genotype',              "", ...
    'TimeZone',              "", ...                 % IANA name of the recording's time zone ("" = this computer's)
    'SessionStartTime',      "", ...                 % "yyyy-MM-dd HH:mm:ss" ("" = the recording's start)
    'Trials',                true, ...               % the paired trials of the behavior file
    'Inspect',               true, ...               % check the file with nwbinspector
    'PythonExe',             "", ...                 % "" = the Sorting step's
    'CondaEnv',              "");                    % "" = the Sorting step's
end
