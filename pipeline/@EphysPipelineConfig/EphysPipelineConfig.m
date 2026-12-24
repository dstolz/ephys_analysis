classdef EphysPipelineConfig
    % EphysPipelineConfig  Everything a pipeline run needs, in one value.
    %   A config holds the parameters of every pipeline step, which steps are
    %   enabled, the project root / output root and the dataset selection. It
    %   has no GUI dependency: the app edits one, EphysPipeline runs one, and
    %   generated scripts load one. It round-trips through JSON exactly
    %   (Inf / NaN / empty values included).
    %
    %   Sections (one struct property each; see defaults(section))
    %     Project    Root, OutputRoot, Selection "all"|"list", Datasets (keys),
    %                NamePattern (dataset-name tokens, see parseNameTokens),
    %                TokenColumns (tokens shown as dataset-table columns),
    %                SaveScript (each run saves its standalone script in
    %                Root, see EphysPipeline.writeScript), Filters (the
    %                app's Project table filters: Tokens, Tags, TagMode,
    %                ExcludeTags, Search, Status; a view, no step reads them)
    %     Acquisition  reader options: OpenEphys.Recordings ("concatenate" |
    %                "separate" | "single"), OpenEphys.RecordNode,
    %                OpenEphys.Stream, OpenEphys.EventStream (the stream whose
    %                TTL events to use when they are on another stream than
    %                the continuous data; see OpenEphysReader); TDT.Stream,
    %                TDT.GainToMicrovolts (see TDTReader)
    %     Parallel   Enabled, MaxWorkers (NaN = automatic): run the chunks of
    %                the artifacts and spike-detection steps on a process pool
    %     Probe      DefaultProbeFile, WriteDefaultToManifest, AutoAssign +
    %                RuleSubjects / RuleProbes (probe rules by subject pattern)
    %     Reference  Mode ("none" | "car" | "cmr": the common reference every
    %                step subtracts once from its read of the recording:
    %                artifact detection, the sorting .bin, spike detection,
    %                the signals of Signals.<TYPE>_Reference), BadLow /
    %                BadHigh (the noise bounds that suggest channels to leave
    %                out of it); carried onto the datasets' ArtifactConfig.
    %                Local (each dataset's local reference first),
    %                LocalAutoAssign + LocalDefaultProbes / LocalDefaultMaps
    %                (a probe's default local reference, "17: 1-16; 40:
    %                33-48" on the probe's channels, taken by each dataset on
    %                it without a map of its own: on Scan, as a run starts)
    %     ICA        Enabled, Method ("picard" | "rica"), Groups ("all": one
    %                model; "shank": one per shank of the probe),
    %                NumComponents (per shank under "shank"),
    %                FitHighpassHz / FitLowpassHz (0 = none) / FitSegmentSec /
    %                FitSamples (the sample the model is fitted on, filtered;
    %                the data themselves are not), Tolerance (the fit's
    %                convergence threshold; NaN = the method's own),
    %                MaxIterations (the fit's iteration limit; NaN = the
    %                method's own), KeepUnconverged (keep a fit that did
    %                not converge instead of failing; default false),
    %                Device ("cpu" | "gpu": where Picard's fit runs),
    %                TaperUm (um; each removed component taken out less
    %                with distance from its peak site; 0 = none),
    %                Selection ("manual" | "auto"),
    %                LineHz and the Suggest_* thresholds of the automatic
    %                suggestion: independent-component denoising of the
    %                amplifier data. The components to remove are chosen per
    %                dataset (EphysDataset.ICARemove); every read then
    %                projects them out at ICA's place in Denoise.Order (by
    %                default before the references). A setting, not a step;
    %                carried onto the datasets' ArtifactConfig.ICA
    %     LineNoise  Enabled, Hz (60; 50 in Europe), Harmonics, WindowSec,
    %                MaxDeviationHz, Tracking ("window" | "global" |
    %                "fixed"), SmoothWindows, PerChannel, Gate ("soft" |
    %                "hard" | "none"), MinSNR: the mains interference
    %                removed from every read of the recording
    %                (removeLineNoise): artifact detection, the sorting
    %                .bin, spike detection, the derived signals, the ICA
    %                fit when it comes before ICA. A setting, not a step;
    %                carried onto the datasets' ArtifactConfig.LineNoise.
    %                Configs saved before it had it as Signals.LineNoise,
    %                which loads here
    %     Denoise    Order: the order every read takes the line noise, ICA
    %                and the reference in, and where the automatic artifact
    %                detection reads the recording ("Detection": as the steps
    %                before it leave it), a permutation of "LineNoise" "ICA"
    %                "Reference" "Detection" (the default, in that order; the
    %                first three alone put Detection last). The ICA model is
    %                fitted on the recording as the steps before it leave it,
    %                leaving out the detected periods when Detection is among
    %                them, so changing them fits it again. Carried onto the
    %                datasets' ArtifactConfig.DenoiseOrder
    %     Behavior   Enabled, Search (off: the associated sessions only, no
    %                search), SearchDirs, Match, MaxStartOffsetMin, Overwrite,
    %                WriteFile, PairTrials, AutoApprove, TrialLine
    %     Artifacts  Enabled + detector / filter settings, Fill, ApplyTo*,
    %                CacheIntervals
    %     Sorting    Enabled, PythonExe, CondaEnv, Execution, MaxConcurrent (background runs at
    %                once; the others wait for a free slot), Devices
    %                (torch devices such as "cuda:0" "cuda:1" shared out
    %                among the runs; none = Kilosort4's choice), DryRun,
    %                SkipExisting, BinDir (the folder the sorting .bin is
    %                written to, apart from the other outputs; "" = the
    %                dataset's output folder), BinFilter / BinHighpassHz /
    %                BinLowpassHz (write the .bin band-pass filtered, on at
    %                300-6000 Hz by default, so phy shows the spike band;
    %                BinLowpassHz 0 = high-pass only), KS4 (typed per kilosortParamSpec),
    %                KS4ExtraJSON, Quality (good-unit criteria on the quality
    %                metrics, unitQualityCriteria: the Review tab, the QC
    %                report)
    %     Signals    Enabled + the derived-signal (toMat) settings,
    %                BlankArtifacts (erase the artifact periods before
    %                deriving, and record them in every file; the automatic
    %                ones with Artifacts.ApplyToSignals), LFP_Reference /
    %                MUA_Reference / SPIKE_Reference (which signals the
    %                common reference of the Reference section is subtracted
    %                from; not the LFP by default), LFP_ICA / MUA_ICA /
    %                SPIKE_ICA (which signals the ICA projection of the ICA
    %                section is applied to; all by default), CSD (the current
    %                source density along the probe's columns, its own file
    %                <Name><Suffix>_CSD.mat) with CSD_Overwrite,
    %                CSD_Reference / CSD_ICA (off / on by default) and the
    %                CSD_* settings: its potentials' rate and filters (as the
    %                LFP's) and the estimator's (csdOptions, without the
    %                prefix), ExcludeHandling, LabelField ("custom" | "native" names),
    %                LineNames ("native=name" digital-line names) and
    %                InvertedLines (digital-line polarity); the line naming
    %                and polarity are also used by the trial pairing
    %     Spikes     Enabled, threshold-detection settings, output settings
    %                (sorted units stay in the sorting folder)
    %     Export     Enabled, Formats (a subset of ExportFormats: NWB 2),
    %                what to include (UnitQuality: the units carry their
    %                quality metrics), NWB (the NWB file's metadata and the
    %                Python that writes it). The analysis-toolbox inputs
    %                (Chronux, FieldTrip, kCSD, ...) and event-organized
    %                epochs are the EphysDatasetBrowser's, not the pipeline's
    %     Analysis   Enabled, ConfigFile (an EphysFigGenApp config, read
    %                when the step runs and run over the pipeline's
    %                selected datasets: analysisSource), Figures (write the
    %                figure files), Report (write the report); where and how
    %                both are written is the analysis config's own Export and
    %                Report sections. Needs the repository's analysis folder
    %                on the path (loadAnalysisConfig)
    %     Transfer   Enabled, Destination, Method ("copy" | "move"), When
    %                ("step": each output as soon as its step has written
    %                it | "run": once the run is over), IfExists ("version"
    %                | "overwrite" | "skip"), Verify ("size" | "hash"): copy
    %                or move each dataset's outputs to
    %                <Destination>/<dataset key>, the raw data's
    %                subject/session folders, in the background
    %                (OutputTransfer, EphysPipeline.transferOutputs). Not a
    %                step
    %     AnalysisCopy  Enabled: once a Run has made the files, copy the ones
    %                EphysFigGenApp reads (AnalysisCopyDialog,
    %                DatasetOutputs.analysisFiles). What is copied, where to
    %                and what to do when the folder has files are the
    %                settings last used in that window, not part of the
    %                config. EphysPipelineApp acts on it (EphysPipeline.run
    %                does not). Not a step
    %
    %   Usage
    %     cfg = EphysPipelineConfig();                 % defaults
    %     cfg.Project.Root = "D:\EPHYS";
    %     cfg.Signals.Enabled = true;                  % sections are normalized on set
    %     cfg.save("my_pipeline.json");
    %     cfg = EphysPipelineConfig.load("my_pipeline.json");
    %     issues = cfg.validate();                     % table of problems
    %     pipe = EphysPipeline(cfg); pipe.run();
    %
    %   Values are coerced to the type and shape of the corresponding default
    %   whenever a section is assigned (so a 1-element string list read back
    %   from JSON is a string array again, "Inf" is Inf, ...). Unknown fields
    %   are dropped with a warning (LoadWarnings lists them after load).
    %
    %   See also EphysPipeline, EphysPipelineScript, EphysPipelineConfig.defaults,
    %   EphysPipelineConfig.validate.

    properties
        Name        (1,1) string = "Untitled"
        Description (1,1) string = ""
        Project     struct = EphysPipelineConfig.defaults("Project")
        Acquisition struct = EphysPipelineConfig.defaults("Acquisition")
        Parallel    struct = EphysPipelineConfig.defaults("Parallel")
        Probe       struct = EphysPipelineConfig.defaults("Probe")
        Reference   struct = EphysPipelineConfig.defaults("Reference")
        ICA         struct = EphysPipelineConfig.defaults("ICA")
        LineNoise   struct = EphysPipelineConfig.defaults("LineNoise")
        Denoise     struct = EphysPipelineConfig.defaults("Denoise")
        Behavior    struct = EphysPipelineConfig.defaults("Behavior")
        Artifacts   struct = EphysPipelineConfig.defaults("Artifacts")
        Sorting     struct = EphysPipelineConfig.defaults("Sorting")
        Signals     struct = EphysPipelineConfig.defaults("Signals")
        Spikes      struct = EphysPipelineConfig.defaults("Spikes")
        Export      struct = EphysPipelineConfig.defaults("Export")
        Analysis    struct = EphysPipelineConfig.defaults("Analysis")
        Transfer    struct = EphysPipelineConfig.defaults("Transfer")
        AnalysisCopy struct = EphysPipelineConfig.defaults("AnalysisCopy")
    end

    properties (Transient)
        File         (1,1) string = ""            % where it was loaded from / saved to
        LoadWarnings (1,:) string = string.empty(1,0)
    end

    properties (Constant)
        Schema   = "ephys-pipeline-config"
        Version  = 1
        Sections = ["Project" "Acquisition" "Parallel" "Probe" "Reference" "ICA" "LineNoise" "Denoise" "Behavior" "Artifacts" "Sorting" "Signals" "Spikes" "Export" "Analysis" "Transfer" "AnalysisCopy"]
        % Execution order of the steps (Project, Acquisition, Parallel, Reference, ICA, LineNoise, Denoise, Transfer and AnalysisCopy are not steps; Probe is a preflight).
        StepNames = ["probe" "behavior" "artifacts" "sorting" "signals" "spikes" "export" "analysis"]
        % Section that holds each step's settings.
        StepSections = ["Probe" "Behavior" "Artifacts" "Sorting" "Signals" "Spikes" "Export" "Analysis"]
        % Export formats the Export step can write. Each has an
        % EphysDataset.export<Format> method.
        ExportFormats = "nwb"
        % Kilosort4 parameters that depend on the probe layout: what
        % ks4ProbeDefaults derives and what a probe's parameter file holds
        % when it is created from the Sorting tab.
        KS4ProbeParams = ["nblocks" "dmin" "dminx" "nearest_chans" "nearest_templates" "min_template_size" "x_centers"]
        % A probe map <name>.json keeps its Kilosort4 parameters in <name>.ks4.json.
        KS4ParamsSuffix = ".ks4.json"
        KS4ParamsSchema = "ephys-ks4-params/1"
        % ... and, when ChannelMapperApp wrote it, the chain it came from in
        % <name>.chanmap.json (ChannelMap.exportKS4).
        ChanMapSidecarSuffix = ".chanmap.json"
    end

    methods
        % --- methods defined in separate files ---
        issues = validate(obj, opts)

        function obj = EphysPipelineConfig(s)
            %EphysPipelineConfig  Defaults, or from a struct (see fromStruct).
            if nargin > 0 && ~isempty(s)
                obj = EphysPipelineConfig.fromStruct(s);
            end
        end

        %% --- normalizing setters -------------------------------------------
        function obj = set.Project(obj, s);   obj.Project   = EphysPipelineConfig.normalizeSection("Project", s);   end
        function obj = set.Acquisition(obj, s); obj.Acquisition = EphysPipelineConfig.normalizeSection("Acquisition", s); end
        function obj = set.Parallel(obj, s);  obj.Parallel  = EphysPipelineConfig.normalizeSection("Parallel", s);  end
        function obj = set.Probe(obj, s);     obj.Probe     = EphysPipelineConfig.normalizeSection("Probe", s);     end
        function obj = set.Reference(obj, s); obj.Reference = EphysPipelineConfig.normalizeSection("Reference", s); end
        function obj = set.ICA(obj, s);       obj.ICA       = EphysPipelineConfig.normalizeSection("ICA", s);       end
        function obj = set.LineNoise(obj, s); obj.LineNoise = EphysPipelineConfig.normalizeSection("LineNoise", s); end
        function obj = set.Denoise(obj, s);   obj.Denoise   = EphysPipelineConfig.normalizeSection("Denoise", s);   end
        function obj = set.Behavior(obj, s);  obj.Behavior  = EphysPipelineConfig.normalizeSection("Behavior", s);  end
        function obj = set.Artifacts(obj, s); obj.Artifacts = EphysPipelineConfig.normalizeSection("Artifacts", s); end
        function obj = set.Sorting(obj, s);   obj.Sorting   = EphysPipelineConfig.normalizeSection("Sorting", s);   end
        function obj = set.Signals(obj, s)
            % Signals.LineNoise moved to the LineNoise section: a script's
            % cfg.Signals.LineNoise.Enabled = true (or a whole struct) goes there.
            if isstruct(s) && isscalar(s) && isfield(s, 'LineNoise')
                obj.LineNoise = mergeFields(obj.LineNoise, s.LineNoise); %#ok<MCSUP> the section it moved to
                s = rmfield(s, 'LineNoise');
            end
            obj.Signals = EphysPipelineConfig.normalizeSection("Signals", s);
        end
        function obj = set.Spikes(obj, s);    obj.Spikes    = EphysPipelineConfig.normalizeSection("Spikes", s);    end
        function obj = set.Export(obj, s);    obj.Export    = EphysPipelineConfig.normalizeSection("Export", s);    end
        function obj = set.Analysis(obj, s);  obj.Analysis  = EphysPipelineConfig.normalizeSection("Analysis", s);  end
        function obj = set.Transfer(obj, s);  obj.Transfer  = EphysPipelineConfig.normalizeSection("Transfer", s);  end
        function obj = set.AnalysisCopy(obj, s); obj.AnalysisCopy = EphysPipelineConfig.normalizeSection("AnalysisCopy", s); end

        %% --- struct / JSON --------------------------------------------------
        function s = toStruct(obj)
            %toStruct  Plain struct (schema, version, name, description, sections).
            s = struct('schema', EphysPipelineConfig.Schema, 'version', EphysPipelineConfig.Version, ...
                'name', obj.Name, 'description', obj.Description);
            for sec = EphysPipelineConfig.Sections
                s.(sec) = obj.(sec);
            end
        end

        function obj = save(obj, file)
            %save  Write the config as pretty JSON (atomic; Inf/NaN as strings).
            arguments
                obj (1,1) EphysPipelineConfig
                file (1,1) string
            end
            writeJsonFile(file, obj.toStruct(), NonFinite="string");
            obj.File = file;
        end

        function tf = isStep(~, name)
            tf = ismember(string(name), EphysPipelineConfig.StepNames);
        end

        function s = stepSection(obj, step)
            %stepSection  The settings struct of a step ("sorting" -> Sorting).
            ix = find(EphysPipelineConfig.StepNames == string(step), 1);
            if isempty(ix)
                error('EphysPipelineConfig:BadStep', 'Unknown step "%s".', string(step));
            end
            s = obj.(EphysPipelineConfig.StepSections(ix));
        end

        function tf = stepEnabled(obj, step)
            %stepEnabled  Whether a step runs (probe is always on).
            s = obj.stepSection(step);
            if isfield(s, 'Enabled'); tf = logical(s.Enabled); else; tf = true; end
        end

        function names = enabledSteps(obj)
            names = EphysPipelineConfig.StepNames(arrayfun(@(n) obj.stepEnabled(n), EphysPipelineConfig.StepNames));
        end

        function tf = isequalConfig(obj, other)
            %isequalConfig  True when two configs hold the same values (NaN == NaN).
            tf = isequaln(obj.toStruct(), other.toStruct());
        end
    end

    methods (Static)
        % --- methods defined in separate files ---
        spec  = kilosortParamSpec()
        s     = defaults(section)
        [s, unknown] = normalizeSection(section, s)
        [ks4, errMsg] = ks4Settings(sorting)
        [sorting, report] = ks4ForProbe(sorting, probeFile)
        [values, report] = ks4ProbeDefaults(probe, opts)
        file  = ks4ParamsFile(probeFile)
        file  = writeKS4Params(probeFile, values, opts)
        s     = signalOptions(signals, opts)
        v     = parseOrderedList(txt, what)
        v     = parseFreqList(txt, what)
        t     = numberText(v)

        function t = signalTypes(signals)
            %signalTypes  The signal types a Signals section computes, in the order of its files.
            %   T = EphysPipelineConfig.signalTypes(cfg.Signals): the types of
            %   DatasetOutputs.SignalTypes (LFP, MUA, SPIKE, AUX, CSD) the
            %   section ticks, in that order: signalOptions' dataTypeOut and
            %   the Signals step's files (EphysPipeline.outputPathFor). A
            %   type the struct has no field for (a standalone script's
            %   stepOptions written before it existed, or with the CSD's
            %   fields left out while it is off) is not ticked.
            arguments
                signals (1,1) struct
            end
            types = DatasetOutputs.SignalTypes;
            on = arrayfun(@(s) isfield(signals, s) && logical(signals.(s)), types);
            t = types(on);
        end

        function txt = siParams(sorting, sorter)
            %siParams  A SpikeInterface sorter's parameters as JSON text.
            %   TXT = EphysPipelineConfig.siParams(S) is S.SIParams.<S.Sorter>,
            %   SORTER names another sorter; "" (its defaults) when the
            %   section has none for it. S is a Sorting section.
            arguments
                sorting (1,1) struct
                sorter (1,1) string = sorting.Sorter
            end
            txt = "";
            if isfield(sorting, 'SIParams') && isstruct(sorting.SIParams) && isvarname(sorter) ...
                    && isfield(sorting.SIParams, sorter)
                txt = string(sorting.SIParams.(sorter));
            end
        end

        function obj = fromStruct(s)
            %fromStruct  Build a config from a struct (e.g. decoded JSON).
            %   Missing sections take their defaults; unknown fields are dropped
            %   and listed in LoadWarnings.
            arguments
                s (1,1) struct
            end
            obj = EphysPipelineConfig();
            warn = string.empty(1, 0);
            if isfield(s, 'name');        obj.Name = string(s.name);               end
            if isfield(s, 'description'); obj.Description = string(s.description); end
            % A config saved before the LineNoise section had it as
            % Signals.LineNoise: it moves there (normalizeSection drops it
            % from Signals without a word).
            if ~isfield(s, 'LineNoise') && isfield(s, 'Signals') && isstruct(s.Signals) && isscalar(s.Signals) ...
                    && isfield(s.Signals, 'LineNoise')
                s.LineNoise = s.Signals.LineNoise;
            end
            for sec = EphysPipelineConfig.Sections
                if isfield(s, sec)
                    [v, unknown] = EphysPipelineConfig.normalizeSection(sec, s.(sec));
                    obj.(sec) = v;
                    if ~isempty(unknown)
                        warn(end+1) = sec + ": dropped unknown field(s) " + strjoin(unknown, ", "); %#ok<AGROW>
                    end
                end
            end
            known = ["schema" "version" "name" "description" EphysPipelineConfig.Sections];
            extra = setdiff(string(fieldnames(s)).', known);
            if ~isempty(extra)
                warn(end+1) = "dropped unknown top-level field(s) " + strjoin(extra, ", ");
            end
            obj.LoadWarnings = warn;
        end

        function obj = load(file)
            %load  Read a config JSON; errors on a wrong schema or version.
            arguments
                file (1,1) string
            end
            s = readJsonFile(file);
            if ~isstruct(s) || ~isfield(s, 'schema') || string(s.schema) ~= EphysPipelineConfig.Schema
                error('EphysPipelineConfig:BadSchema', ...
                    '%s is not an %s file.', file, EphysPipelineConfig.Schema);
            end
            if ~isfield(s, 'version') || double(s.version) ~= EphysPipelineConfig.Version
                error('EphysPipelineConfig:BadSchema', ...
                    '%s has config version %s; this code reads version %d only.', ...
                    file, string(jsonencode(s.version)), EphysPipelineConfig.Version);
            end
            obj = EphysPipelineConfig.fromStruct(s);
            obj.File = file;
            if ~isempty(obj.LoadWarnings)
                warning('EphysPipelineConfig:LoadWarnings', '%s: %s', file, strjoin(obj.LoadWarnings, '; '));
            end
        end

        function validateSuffix(sfx)
            %validateSuffix  Error (EphysPipelineConfig:SignalsBadSuffix) on file-name characters.
            if ~isempty(regexp(char(string(sfx)), '[\\/:*?"<>|]', 'once'))
                error('EphysPipelineConfig:SignalsBadSuffix', ...
                    'File suffix contains characters not allowed in file names: \\ / : * ? " < > |');
            end
        end

        function names = parseTokenColumns(txt)
            %parseTokenColumns  Project.TokenColumns list text -> string row of token names.
            t = strtrim(split(string(txt), [",", ";"])).';
            names = unique(t(t ~= ""), 'stable');
        end

        function key = datasetKey(root, folder)
            %datasetKey  Root-relative key used in Project.Datasets (see EphysProject.relativeKey).
            key = EphysProject.relativeKey(root, folder);
        end

        %% --- per-step option builders ----------------------------------------
        function tc = trialConfig(cfg)
            %trialConfig  EphysDataset.TrialConfig from the Behavior section
            %   (plus Signals.LabelField / LineNames / InvertedLines, the
            %   digital-line naming and polarity every events output shares).
            %   DerivedEvents are Behavior.DerivedEvents (see deriveEvents).
            %   SignalFs holds the rate of every enabled derived signal (LFP,
            %   MUA, SPIKE, CSD; SPIKE only when resampled) so the pairing
            %   adds sample columns for each (TrialOnsetSample_<SIG>: the
            %   CSD's rows are at CSD_Fs).
            B = cfg.Behavior;
            S = cfg.Signals;
            fs = struct();
            if S.LFP;   fs.LFP = S.LFP_Fs; end
            if S.MUA;   fs.MUA = S.MUA_Fs; end
            if S.SPIKE && ~S.SPIKE_KeepOriginal; fs.SPIKE = S.SPIKE_Fs; end
            if S.CSD;   fs.CSD = S.CSD_Fs; end
            tc = EphysDataset.defaultTrialConfig();
            tc.TrialLine      = B.TrialLine;
            tc.InvertedLines  = S.InvertedLines;
            tc.SignalFs       = fs;
            tc.LabelField     = S.LabelField;
            tc.LineNames      = S.LineNames;
            tc.DerivedEvents  = B.DerivedEvents;
        end

        function cfg = artifactConfig(a, r, i, l, d)
            %artifactConfig  The Artifacts, Reference, ICA, LineNoise and Denoise sections as an EphysDataset.ArtifactConfig.
            %   CFG = EphysPipelineConfig.artifactConfig(A, R, I, L, D): the
            %   detection and fill settings of the Artifacts section A, the
            %   common reference of the Reference section R (Mode, BadLow,
            %   BadHigh as Reference, ReferenceBadLow, ReferenceBadHigh; Local
            %   as LocalReference), the ICA denoising of the ICA section I
            %   (as ICA, field for field), the line noise of the LineNoise
            %   section L (as LineNoise, field for field) and the order of
            %   the Denoise section D (Order as DenoiseOrder), which every
            %   read of the dataset's recording takes. Without I, L or D
            %   their fields keep the dataset's defaults (ICA and the line
            %   noise off, the default order), so CFG = artifactConfig(A, R)
            %   is as it was before the ICA section existed, and
            %   artifactConfig(A, R, I) as before the line noise and the
            %   order did.
            %
            %   See also EphysDataset.defaultArtifactConfig, EphysDataset.applyDenoise.
            a = EphysPipelineConfig.normalizeSection("Artifacts", a);
            r = EphysPipelineConfig.normalizeSection("Reference", r);
            cfg = EphysDataset.defaultArtifactConfig();
            for f = string(fieldnames(cfg)).'
                if isfield(a, f); cfg.(f) = a.(f); end
            end
            cfg.Reference        = r.Mode;
            cfg.ReferenceBadLow  = r.BadLow;
            cfg.ReferenceBadHigh = r.BadHigh;
            cfg.LocalReference   = r.Local;
            if nargin > 2
                cfg.ICA = EphysPipelineConfig.normalizeSection("ICA", i);
            end
            if nargin > 3
                cfg.LineNoise = EphysPipelineConfig.normalizeSection("LineNoise", l);
            end
            if nargin > 4
                cfg.DenoiseOrder = EphysPipelineConfig.normalizeSection("Denoise", d).Order;
            end
        end

        function h = artifactHandling(cfg)
            %artifactHandling  How each step treats the artifact periods, for the manifest.
            %   H = EphysPipelineConfig.artifactHandling(CFG): a struct with
            %   auto_detection (the Artifacts section's Enabled), and for
            %   sorting, spikes and signals a struct of periods ("manual +
            %   automatic", "manual only" or "" when the step leaves the
            %   periods alone) and treatment: "noise fill" (a line across
            %   the period plus Gaussian noise matched to each channel) or
            %   "zero fill" for the sorting .bin; "events rejected",
            %   "erased" (a line across the period) or "none" for spikes;
            %   "erased" or "none" for signals. noise_band_hz and noise_seed
            %   are the fill's settings. Read from the config as it stands,
            %   not from what a run did (EphysDataset.manifestStruct).
            arguments
                cfg (1,1) EphysPipelineConfig
            end
            A = cfg.Artifacts;
            auto = logical(A.Enabled);
            h = struct('auto_detection', auto);
            fill = "zero fill";
            if string(A.Fill) == "noise"; fill = "noise fill"; end
            h.sorting = step(A.ApplyToSorting, fill);
            sm = string(cfg.Spikes.ArtifactMode);
            tr = struct('reject', "events rejected", 'erase', "erased", 'none', "none");
            h.spikes = step(A.ApplyToSpikes, tr.(sm), sm ~= "none");
            h.signals = step(A.ApplyToSignals, "erased", logical(cfg.Signals.BlankArtifacts));
            h.noise_band_hz = A.NoiseBandHz;
            h.noise_seed = A.NoiseSeed;

            function s = step(applyAuto, treatment, used)
                if nargin < 3; used = true; end
                if ~used
                    s = struct('periods', "", 'treatment', "none");
                elseif applyAuto && auto
                    s = struct('periods', "manual + automatic", 'treatment', treatment);
                else
                    s = struct('periods', "manual only", 'treatment', treatment);
                end
            end
        end

        function d = detectOptions(sp, par)
            %detectOptions  The Spikes section as spikesToMat DetectOptions.
            %   NaN-valued "auto" settings (Threshold, MaxChunkSamples,
            %   EdgePadMs) are left out so detectSpikes uses its own defaults,
            %   and so is ThresholdScope "chunk" (its default).
            %   With a Parallel section as the second argument its options
            %   (parallelOptions: UseParallel, MaxWorkers) are added.
            sp = EphysPipelineConfig.normalizeSection("Spikes", sp);
            d = struct('Filter', sp.Filter, 'Band', sp.Band, 'FilterOrder', sp.FilterOrder, ...
                'Polarity', sp.Polarity, 'ThresholdMethod', sp.ThresholdMethod, ...
                'Align', sp.Align, 'AlignWindowMs', sp.AlignWindowMs, ...
                'MinPeriodMs', sp.MinPeriodMs, 'MaxAmplitudeUV', sp.MaxAmplitudeUV, ...
                'Coincidence', sp.Coincidence, 'CoincidenceRadiusUm', sp.CoincidenceRadiusUm, ...
                'CoincidenceJitterMs', sp.CoincidenceJitterMs, ...
                'Waveforms', sp.Waveforms, 'WindowMs', sp.WindowMs, ...
                'WaveformSource', sp.WaveformSource, 'EdgeHandling', sp.EdgeHandling);
            if isfinite(sp.Threshold);       d.Threshold       = sp.Threshold;       end
            if sp.ThresholdScope ~= "chunk"; d.ThresholdScope  = sp.ThresholdScope;  end
            if isfinite(sp.MaxChunkSamples); d.MaxChunkSamples = sp.MaxChunkSamples; end
            if isfinite(sp.EdgePadMs);       d.EdgePadMs       = sp.EdgePadMs;       end
            if nargin > 1
                p = EphysPipelineConfig.parallelOptions(par);
                for f = string(fieldnames(p)).'
                    d.(f) = p.(f);
                end
            end
        end

        function p = parallelOptions(par)
            %parallelOptions  The Parallel section as UseParallel / MaxWorkers options.
            %   A struct for namedargs2cell: UseParallel always, MaxWorkers only
            %   when set (NaN = the automatic, memory-derived cap is left to the
            %   dataset methods).
            par = EphysPipelineConfig.normalizeSection("Parallel", par);
            p = struct('UseParallel', logical(par.Enabled));
            if isfinite(par.MaxWorkers); p.MaxWorkers = par.MaxWorkers; end
        end

        function ch = spikeChannels(sp, ds)
            %spikeChannels  1-based channels to detect on for dataset DS.
            %   The dataset's bad channels in force (EphysDataset.excludedChannels)
            %   are left out whatever Spikes.Channels says. DS may also be a
            %   struct with NumChannels and ExcludeChannels (no bad channels).
            %   [] means every channel ("all" with no bad channel, or a
            %   channel count still unknown); a selection that leaves no
            %   channel (every listed channel bad, or everything excluded) is
            %   an error, EphysPipelineConfig:NoSpikeChannels, not a
            %   detection on every channel.
            sp = EphysPipelineConfig.normalizeSection("Spikes", sp);
            if isa(ds, 'EphysDataset')
                [excl, bad] = ds.excludedChannels();
            else
                excl = ds.ExcludeChannels;
                bad = [];
            end
            n = ds.NumChannels;
            switch sp.Channels
                case "all"
                    if isnan(n) || isempty(bad); ch = []; else; ch = setdiff(1:n, bad); end
                    none = ~isnan(n) && ~isempty(bad) && isempty(ch);
                case "excludeManifest"
                    if isnan(n); ch = []; else; ch = setdiff(1:n, excl); end
                    none = ~isnan(n) && isempty(ch);
                case "list"
                    ch = EphysPipelineConfig.parseOrderedList(sp.ChannelList, "Spikes channel list");
                    ch = ch(~ismember(ch, bad));
                    none = isempty(ch);
            end
            if none
                error('EphysPipelineConfig:NoSpikeChannels', ...
                    ['Spikes.Channels "%s" leaves no channel to detect on (every channel is excluded ' ...
                     'or bad). Change the selection, or the bad channels on the Artifacts tab.'], sp.Channels);
            end
        end

        function o = exportOptions(e, fmt)
            %exportOptions  Name-value struct for the export<Format> method of FMT.
            %   FMT is one of ExportFormats ("nwb", the default). The
            %   caller adds ProbeFile and, when Export.NWB leaves them "",
            %   the Sorting step's PythonExe / CondaEnv.
            arguments
                e
                fmt (1,1) string {mustBeMember(fmt, "nwb")} = "nwb"
            end
            e = EphysPipelineConfig.normalizeSection("Export", e);
            n = e.NWB;
            o = struct();
            if ~isempty(e.Signals); o.Signals = e.Signals; end
            if e.IncludeUnits; o.Units = []; else; o.Units = false; end
            o.UnitQuality = logical(e.UnitQuality);
            o.Events = logical(e.IncludeEvents);
            o.Groups = e.Groups;
            o.Overwrite = logical(e.Overwrite);
            o.Trials = logical(n.Trials);
            o.Inspect = logical(n.Inspect);
            o.PythonExe = n.PythonExe;
            o.CondaEnv = n.CondaEnv;
            o.Metadata = rmfield(n, ["Trials" "Inspect" "PythonExe" "CondaEnv"]);
        end

        function dirs = outputSearchDirs(cfg)
            %outputSearchDirs  The step output folders set apart from the datasets' own.
            %   DIRS = EphysPipelineConfig.outputSearchDirs(CFG): the
            %   Signals, Spikes and Export OutputDir settings that are not
            %   blank, where those steps write instead of each dataset's
            %   output folder. Whatever reads their files searches them too
            %   (EphysPipeline.outputsFor, the Analysis step).
            arguments
                cfg (1,1) EphysPipelineConfig
            end
            dirs = strtrim([string(cfg.Signals.OutputDir), string(cfg.Spikes.OutputDir), string(cfg.Export.OutputDir)]);
            dirs = unique(dirs(strlength(dirs) > 0), 'stable');
        end

        function S = analysisSource(cfg, keys)
            %analysisSource  An analysis config's Source over this pipeline's project.
            %   S = EphysPipelineConfig.analysisSource(CFG, KEYS) is the
            %   Source section (EphysAnalysisConfig) the Analysis step runs
            %   with: Mode "project" on CFG's Root, OutputRoot, NamePattern
            %   and Open Ephys recording mode, Selection "list" of the
            %   root-relative dataset KEYS (the pipeline's selection, in its
            %   order). The analysis config's own Source is never used by
            %   the step.
            arguments
                cfg (1,1) EphysPipelineConfig
                keys (1,:) string
            end
            P = cfg.Project;
            S = struct('Mode', "project", 'Root', P.Root, 'OutputRoot', P.OutputRoot, ...
                'NamePattern', P.NamePattern, 'Recordings', cfg.Acquisition.OpenEphys.Recordings, ...
                'Selection', "list", 'Datasets', keys, 'Folders', string.empty(1, 0));
        end

        function [acfg, msg] = loadAnalysisConfig(file)
            %loadAnalysisConfig  The Analysis step's EphysAnalysisConfig, or why there is none.
            %   [ACFG, MSG] = EphysPipelineConfig.loadAnalysisConfig(FILE)
            %   loads FILE (EphysAnalysisConfig.load; its LoadWarnings stay
            %   on ACFG instead of a warning). ACFG is [] and MSG says why
            %   when FILE is blank or not there, when the analysis module
            %   (the repository's analysis folder) is not on the path, or
            %   when FILE is not an analysis config. The pipeline needs the
            %   module for this step only.
            arguments
                file (1,1) string
            end
            acfg = [];
            msg = "";
            if strtrim(file) == ""
                msg = "No analysis config is chosen (Analysis.ConfigFile).";
            elseif exist('EphysAnalysisConfig', 'class') ~= 8
                msg = "The analysis module is not on the MATLAB path: add the repository's analysis folder (addpath_nogit adds it).";
            elseif ~isfile(file)
                msg = "Analysis config not found: " + file;
            else
                ws = warning('off', 'EphysAnalysisConfig:LoadWarnings');
                restore = onCleanup(@() warning(ws)); %#ok<NASGU>
                try
                    acfg = EphysAnalysisConfig.load(file);
                catch ME
                    msg = "Analysis config " + file + ": " + string(ME.message);
                end
            end
        end

        function txt = ks4ParamText(kind, value)
            %ks4ParamText  Typed KS4 value -> text for an edit field.
            %   Numbers are written in the shortest form that reads back as
            %   the same double (numberText), so a gather / save never
            %   rounds a value: 0.1953125 stays "0.1953125" (string() would
            %   give "0.19531").
            switch string(kind)
                case "floatinf"
                    if isempty(value) || ~isfinite(value); txt = "Infinity"; else; txt = EphysPipelineConfig.numberText(value); end
                case "nullable"
                    if isempty(value) || (isnumeric(value) && any(isnan(value))); txt = ""; else; txt = EphysPipelineConfig.numberText(value); end
                case "vector"
                    if isempty(value); txt = ""; else; txt = strjoin(arrayfun(@EphysPipelineConfig.numberText, value(:).'), ", "); end
                otherwise
                    if isnumeric(value) && isscalar(value)
                        txt = EphysPipelineConfig.numberText(value);
                    else
                        txt = string(value);
                    end
            end
        end

        function [value, ok] = ks4ParamFromText(kind, txt)
            %ks4ParamFromText  Edit-field text -> typed KS4 value ([] / Inf / row).
            ok = true;
            t = strtrim(string(txt));
            switch string(kind)
                case "floatinf"
                    if t == "" || any(lower(t) == ["inf" "+inf" "infinity"])
                        value = Inf;
                    else
                        value = str2double(t); ok = ~isnan(value);
                    end
                case "nullable"
                    if t == "" || any(lower(t) == ["null" "none" "nan"])
                        value = [];
                    else
                        value = str2double(t); ok = ~isnan(value);
                    end
                case "vector"
                    if t == ""
                        value = double.empty(1, 0);
                    else
                        % Every character must be read: sscanf stops at the
                        % first thing that is no number ("0.5;0.5" gives 0.5).
                        s = char(replace(t, ",", " "));
                        [value, ~, ~, next] = sscanf(s, '%g');
                        value = value.';
                        ok = ~isempty(value) && ~any(isnan(value)) && next > numel(s);
                    end
                case "bool"
                    value = any(lower(t) == ["1" "true" "yes" "on"]);
                case "int"
                    value = round(str2double(t)); ok = ~isnan(value);
                otherwise
                    value = str2double(t); ok = ~isnan(value);
            end
        end
    end
end


function c = mergeFields(c, v)
%mergeFields  Section C with the fields of the struct V put in (any other V
%   is ignored); the setter normalizes the result.
if isstruct(v) && isscalar(v)
    for f = string(fieldnames(v)).'
        c.(f) = v.(f);
    end
end
end
