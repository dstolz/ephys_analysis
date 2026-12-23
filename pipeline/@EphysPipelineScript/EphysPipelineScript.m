classdef EphysPipelineScript
    % EphysPipelineScript  Generate MATLAB scripts that reproduce a config's run.
    %   Two forms:
    %     compact(cfg, ConfigFile=)   a short script that loads the JSON config,
    %                                 makes run()'s checks (checkRun: config
    %                                 errors and blocking plan rows stop it),
    %                                 gives the default local references as
    %                                 run() does (Reference.LocalAutoAssign)
    %                                 and calls one EphysPipeline method per
    %                                 step (disabled steps are written out
    %                                 commented). Keep the config next to it.
    %     standalone(cfg)             every parameter written out as MATLAB
    %                                 literals; calls EphysProject /
    %                                 EphysDataset (and the pure option
    %                                 builders of EphysPipelineConfig) directly,
    %                                 never the EphysPipeline runner, so it
    %                                 documents exactly what a run does and
    %                                 needs no config file. Each step does what
    %                                 the runner's does (the behavior step's
    %                                 trial pairing and approval included; an
    %                                 output is kept, or written again with
    %                                 Overwrite or OverwriteStale, by
    %                                 EphysPipeline.outputDecision and its hash
    %                                 recorded); the runner's cache of artifact
    %                                 detections and its plan checks are left out. The
    %                                 Analysis step runs EphysAnalysisRunner on
    %                                 the analysis config, written out as its
    %                                 JSON as it was when the script was made.
    %   Both return the script text; pass File= to write it (write()).
    %   standalone(cfg, Note=) adds comment lines to its header (a pipeline
    %   run's saved script names the run there; EphysPipeline.writeScript).
    %   With ICA.Enabled the standalone script carries the ICA section
    %   (artifactConfig.ICA, stepOptions.ICA), stops before any step on a
    %   dataset a run must not read (EphysPipeline.requireICA: with
    %   Selection "manual", components never chosen) and settles each
    %   dataset's ICA model and components (EphysDataset.prepareICA) before
    %   the steps, as the runner does; with it off, nothing of ICA is
    %   written but the config listing. Likewise the line noise
    %   (artifactConfig.LineNoise, stepOptions.LineNoise) only while
    %   LineNoise.Enabled is on, and the order of the denoising steps
    %   (artifactConfig.DenoiseOrder, stepOptions.Denoise) only while
    %   Denoise.Order is not the default.
    %
    %   The literal(value) helper renders strings, string lists, numbers
    %   (including Inf / NaN / []), logicals and structs so that
    %   eval(literal(v)) reproduces v.
    %
    %   See also EphysPipelineConfig, EphysPipeline.

    methods (Static)
        function txt = compact(cfg, opts)
            %compact  Script that loads the config JSON and drives EphysPipeline.
            arguments
                cfg (1,1) EphysPipelineConfig
                opts.ConfigFile (1,1) string = ""
                opts.File (1,1) string = ""
            end
            configFile = opts.ConfigFile;
            if configFile == ""; configFile = cfg.File; end
            if configFile == ""
                error('EphysPipelineScript:NoConfigFile', ...
                    'The compact script needs the config saved to a file: pass ConfigFile= or save the config first.');
            end
            L = strings(0, 1);
            L(end+1, 1) = "%% Preprocessing pipeline: " + cfg.Name;
            L(end+1, 1) = "% Generated " + string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')) + " by EphysPipelineScript.compact.";
            L(end+1, 1) = "% Loads the saved config and runs one pipeline step per line. Edit the JSON";
            L(end+1, 1) = "% (or set fields on cfg below) and run again. Disabled steps are commented out.";
            if cfg.Description ~= ""
                L(end+1, 1) = "% " + cfg.Description;
            end
            L(end+1, 1) = "";
            L(end+1, 1) = "cfg = EphysPipelineConfig.load(" + EphysPipelineScript.literal(configFile) + ");";
            L(end+1, 1) = "";
            L(end+1, 1) = "% --- overrides (uncomment to change without editing the JSON) ---";
            L(end+1, 1) = "% cfg.Project.OutputRoot = " + EphysPipelineScript.literal(cfg.Project.OutputRoot) + ";";
            L(end+1, 1) = "% cfg.Project.Selection = ""all"";";
            L(end+1, 1) = "% cfg.Sorting.Execution = ""blocking"";";
            L(end+1, 1) = "% cfg.Sorting.MaxConcurrent = 2;   % background Kilosort4 runs at once";
            L(end+1, 1) = "";
            L(end+1, 1) = "pipe = EphysPipeline(cfg);      % scans the project root, applies the manifests";
            L(end+1, 1) = "planned = pipe.checkRun();      % run()'s checks: a config error or a blocking plan row stops here";
            L(end+1, 1) = "disp(planned);                  % what will run";
            L(end+1, 1) = "if cfg.Reference.LocalAutoAssign   % as run(): a dataset without a local reference takes its probe's default, saved in its manifest";
            L(end+1, 1) = "    localDefaults = EphysPipeline.assignLocalReferenceDefaults(pipe.Project.Datasets(pipe.DatasetIdx), cfg.Probe, cfg.Reference);";
            L(end+1, 1) = "    if ~isempty(localDefaults); disp(localDefaults); end";
            L(end+1, 1) = "end";
            L(end+1, 1) = "";
            calls = struct('probe', "pipe.checkProbes();", 'behavior', "pipe.checkBehavior();", ...
                'artifacts', "pipe.runArtifacts();", 'sorting', "pipe.runSorting();", ...
                'signals', "pipe.runSignals();", 'spikes', "pipe.runSpikeDetection();", ...
                'export', "pipe.runExport();", 'analysis', "pipe.runAnalysis();");
            for step = EphysPipelineConfig.StepNames
                line = calls.(step);
                if cfg.stepEnabled(step)
                    L(end+1, 1) = line + "   % " + step; %#ok<AGROW>
                else
                    L(end+1, 1) = "% " + line + "   % " + step + " (disabled in the config)"; %#ok<AGROW>
                end
            end
            if cfg.Transfer.Enabled
                L(end+1, 1) = "pipe.transferOutputs();   % copy the outputs to " + cfg.Transfer.Destination + ...
                    "\<subject>\<session> (Transfer) and wait";
            else
                L(end+1, 1) = "% pipe.transferOutputs();   % copy the outputs elsewhere (Transfer: off in the config)";
            end
            L(end+1, 1) = "";
            L(end+1, 1) = "disp(pipe.Results);";
            L(end+1, 1) = "% pipe.run();   % or: validate + plan + every enabled step in one call";
            txt = strjoin(L, newline) + newline;
            if opts.File ~= ""
                EphysPipelineScript.write(opts.File, txt);
            end
        end

        function txt = standalone(cfg, opts)
            %standalone  Script with every parameter written out; no config file needed.
            arguments
                cfg (1,1) EphysPipelineConfig
                opts.File (1,1) string = ""
                opts.Note (1,:) string = string.empty(1,0)   % comment lines after the "Generated" line
            end
            lit = @EphysPipelineScript.literal;
            L = strings(0, 1);
            L(end+1, 1) = "%% Preprocessing pipeline: " + cfg.Name + " (standalone)";
            L(end+1, 1) = "% Generated " + string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')) + " by EphysPipelineScript.standalone.";
            for n = opts.Note
                L(end+1, 1) = "% " + n; %#ok<AGROW>
            end
            L(end+1, 1) = "% Every setting is written out below; the script calls EphysProject / EphysDataset";
            L(end+1, 1) = "% directly and needs no config file. The config it came from, for reference:";
            for jl = splitlines(string(jsonencode(cfg.toStruct(), 'PrettyPrint', true))).'
                L(end+1, 1) = "%   " + jl; %#ok<AGROW>
            end
            L(end+1, 1) = "";

            % --- project + selection ---------------------------------------------
            L(end+1, 1) = "%% Project";
            L(end+1, 1) = "root       = " + lit(cfg.Project.Root) + ";";
            L(end+1, 1) = "outputRoot = " + lit(cfg.Project.OutputRoot) + ";";
            L = [L; EphysPipelineScript.structLiteral("readerOptions", cfg.Acquisition)];
            L(end+1, 1) = "P = EphysProject(root, OutputRoot=outputRoot, PythonExe=" + lit(cfg.Sorting.PythonExe) + ...
                ", CondaEnv=" + lit(cfg.Sorting.CondaEnv) + ", NamePattern=" + lit(cfg.Project.NamePattern) + ...
                ", Recursive=" + lit(cfg.Project.Recursive) + ", ReaderOptions=readerOptions);";
            if cfg.Project.Selection == "list"
                L(end+1, 1) = "keys = " + lit(cfg.Project.Datasets) + ";   % root-relative dataset keys";
                L(end+1, 1) = "idx = P.findByKey(keys);";
                L(end+1, 1) = "idx = idx(idx > 0);";
            else
                L(end+1, 1) = "idx = 1:P.NumDatasets;             % every dataset under the root";
            end
            if cfg.Project.AutoTag && ~isempty(cfg.Project.NewDatasetTags)
                L(end+1, 1) = "newTags = " + lit(cfg.Project.NewDatasetTags) + ";   % given to each dataset found for the first time (no manifest yet)";
                L(end+1, 1) = "P.refresh(Datasets=idx, NewTags=newTags);   % headers + per-dataset manifests (probe, exclusions, ...)";
            else
                L(end+1, 1) = "P.refresh(Datasets=idx);           % headers + per-dataset manifests (probe, exclusions, ...)";
            end
            L(end+1, 1) = "I = P.unitIdentities(Among=idx);   % subject + recording start that label sorted units";
            L(end+1, 1) = "if any(I.Status ~= ""ok""); disp(I(I.Status ~= ""ok"", [""Key"" ""Status"" ""Message""])); end";
            L(end+1, 1) = "";
            L(end+1, 1) = "% Shared settings pushed onto every dataset";
            ica = logical(cfg.ICA.Enabled);
            acfg = EphysPipelineConfig.artifactConfig(cfg.Artifacts, cfg.Reference, cfg.ICA, cfg.LineNoise, cfg.Denoise);
            G = cfg.Signals;
            if ~ica
                % ICA off: written as before the section existed (the
                % dataset's own default is off, the hash drops the ticks).
                acfg = rmfield(acfg, 'ICA');
                G = rmfield(G, intersect(fieldnames(G), {'LFP_ICA', 'MUA_ICA', 'SPIKE_ICA', 'CSD_ICA'}));
            end
            lineOn = logical(cfg.LineNoise.Enabled);
            if ~lineOn
                acfg = rmfield(acfg, 'LineNoise');   % off: written as before the section existed (the dataset's default is off)
            end
            orderSet = ~isequal(cfg.Denoise.Order, EphysDataset.DefaultDenoiseOrder);   % the config holds the four steps (normalizeSection)
            if ~orderSet
                acfg = rmfield(acfg, 'DenoiseOrder');   % the default order: likewise
            end
            csdOn = logical(cfg.Signals.CSD);
            if ~csdOn
                % CSD off: written as before it existed (signalOptions fills
                % the fields again, the hash drops them while it is off).
                f = fieldnames(G);
                G = rmfield(G, f(strcmp(f, 'CSD') | startsWith(f, 'CSD_')));
            end
            L = [L; EphysPipelineScript.structLiteral("artifactConfig", acfg)];
            L = [L; EphysPipelineScript.structLiteral("trialConfig", EphysPipelineConfig.trialConfig(cfg))];
            L = [L; EphysPipelineScript.structLiteral("parallelOpts", EphysPipelineConfig.parallelOptions(cfg.Parallel))];
            L(end+1, 1) = "parallelArgs = namedargs2cell(parallelOpts);   % UseParallel / MaxWorkers for the chunked steps";
            L(end+1, 1) = "% What decides the outputs of Signals, Spikes and Export: each records its hash, and a";
            L(end+1, 1) = "% file whose recorded hash differs was made with other options (OverwriteStale).";
            stepOptions = struct('Probe', cfg.Probe, 'Reference', cfg.Reference, ...
                'Artifacts', cfg.Artifacts, 'Signals', G, 'Spikes', cfg.Spikes, 'Export', cfg.Export);
            if ica
                stepOptions.ICA = cfg.ICA;   % EphysPipeline.configHash hashes it while it is on
            end
            if lineOn
                stepOptions.LineNoise = cfg.LineNoise;   % likewise: the line noise every read takes
            end
            if orderSet
                stepOptions.Denoise = cfg.Denoise;       % likewise: the order the reads take the steps in
            end
            L = [L; EphysPipelineScript.structLiteral("stepOptions", stepOptions)];
            L(end+1, 1) = "provenance = ephysProvenance();";
            L(end+1, 1) = "provenanceFor = @(step, d) setfield(provenance, 'optionsHash', EphysPipeline.configHash(stepOptions, step, d));";
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    d.PythonExe = " + lit(cfg.Sorting.PythonExe) + ";";
            L(end+1, 1) = "    d.CondaEnv = " + lit(cfg.Sorting.CondaEnv) + ";";
            if cfg.Sorting.Sorter ~= "kilosort4"
                L(end+1, 1) = "    d.Sorter = " + lit(cfg.Sorting.Sorter) + ";   % its run folder si_<sorter> is the sorted output";
            end
            if cfg.Sorting.BinDir ~= ""
                L(end+1, 1) = "    d.BinDir = " + lit(cfg.Sorting.BinDir) + ";   % the sorting .bin goes here, apart from the other outputs";
            end
            if ~cfg.Sorting.BinFilter
                L(end+1, 1) = "    d.BinFilter = false;   % the sorting .bin is written unfiltered (broadband)";
            else
                if cfg.Sorting.BinHighpassHz ~= 300
                    L(end+1, 1) = "    d.BinHighpassHz = " + EphysPipelineConfig.numberText(cfg.Sorting.BinHighpassHz) + ...
                        ";   % the sorting .bin's high-pass cut-off";
                end
                if cfg.Sorting.BinLowpassHz ~= 6000
                    L(end+1, 1) = "    d.BinLowpassHz = " + EphysPipelineConfig.numberText(cfg.Sorting.BinLowpassHz) + ...
                        ";   % the sorting .bin's low-pass cut-off (0 = none)";
                end
            end
            L(end+1, 1) = "    d.ArtifactConfig = artifactConfig;";
            if ica && (cfg.ICA.Groups == "shank" || cfg.ICA.TaperUm > 0)
                L(end+1, 1) = "    d.DefaultProbeFile = EphysPipeline.fallbackProbe(stepOptions.Probe, d);   % ICA's shanks and taper " + ...
                    "without a probe of its own: its probe rule, else the default";
            end
            L(end+1, 1) = "    d.TrialConfig = trialConfig;        % trial line, line names and polarity, signal rates";
            L(end+1, 1) = "end";
            if cfg.Reference.LocalAutoAssign && ~isempty(cfg.Reference.LocalDefaultProbes)
                % Before anything reads a recording (the ICA fit below takes the reference), as run() does.
                L(end+1, 1) = "% A dataset without a local reference takes its probe's default (Reference.LocalDefaultMaps)";
                L(end+1, 1) = "localDefaults = EphysPipeline.assignLocalReferenceDefaults(P.Datasets(idx), stepOptions.Probe, stepOptions.Reference);   % never replaces a dataset's own map; saves the manifests";
                L(end+1, 1) = "if ~isempty(localDefaults); disp(localDefaults); end";
            end
            % The steps that read a recording through it, as plan() has them:
            % sorting and spikes always; signals when a derived signal takes it
            % or the periods they erase are detected (on the denoised recording).
            sigICA = ica && cfg.stepEnabled("signals") && (any([G.LFP && G.LFP_ICA, G.MUA && G.MUA_ICA, G.SPIKE && G.SPIKE_ICA, ...
                csdOn && cfg.Signals.CSD_ICA]) || (G.BlankArtifacts && cfg.Artifacts.Enabled && cfg.Artifacts.ApplyToSignals));
            if ica && (cfg.stepEnabled("sorting") || cfg.stepEnabled("spikes") || sigICA)
                L(end+1, 1) = "% ICA denoising (artifactConfig.ICA): every step that reads a recording takes its";
                L(end+1, 1) = "% components out first. Each dataset's must be usable before any step runs (with";
                L(end+1, 1) = "% Selection ""manual"": chosen in EphysPipelineApp's ICA components window, kept in its manifest).";
                L(end+1, 1) = "hasRecording = @(d) d.NumFiles > 0 && d.RecordingFormat ~= ""unknown"";   % no step reads the others";
                L(end+1, 1) = "for k = idx";
                L(end+1, 1) = "    d = P.Datasets(k);";
                L(end+1, 1) = "    if hasRecording(d); EphysPipeline.requireICA(d); end   % stops with what EphysDataset.icaProblems names";
                L(end+1, 1) = "end";
                L(end+1, 1) = "for k = idx   % the model (fitted, or read from <Name>_ica.mat) and, with Selection ""auto"", the suggestion";
                L(end+1, 1) = "    d = P.Datasets(k);";
                L(end+1, 1) = "    if ~hasRecording(d); continue; end";
                L(end+1, 1) = "    d.prepareBadChannels();   % the channels fitted leave out the bad channels in force";
                L(end+1, 1) = "    d.prepareICA();";
                L(end+1, 1) = "    EphysPipeline.requireICA(d);   % a model fitted again voids the choice made on the one before";
                L(end+1, 1) = "end";
            end
            L(end+1, 1) = "";

            % --- probe ---------------------------------------------------------------
            L(end+1, 1) = "%% Probe (preflight)";
            L(end+1, 1) = "defaultProbe = " + lit(cfg.Probe.DefaultProbeFile) + ";   % for datasets without a probe of their own";
            if cfg.Probe.AutoAssign && ~isempty(cfg.Probe.RuleSubjects)
                L(end+1, 1) = "ruleSubjects = " + lit(cfg.Probe.RuleSubjects) + ";   % probe rules: subject pattern -> probe file, first match wins";
                L(end+1, 1) = "ruleProbes   = " + lit(cfg.Probe.RuleProbes) + ";";
                L(end+1, 1) = "assigned = EphysPipeline.assignProbeRules(P.Datasets(idx), ruleSubjects, ruleProbes);   % never replaces a dataset's own probe; saves the manifests";
                L(end+1, 1) = "if ~isempty(assigned); disp(assigned); end";
            end
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    probe = d.ProbeFile;";
            L(end+1, 1) = "    if probe == """"; probe = defaultProbe; end";
            if cfg.Probe.WriteDefaultToManifest
                L(end+1, 1) = "    if d.ProbeFile == """" && probe ~= """"";
                L(end+1, 1) = "        d.ProbeFile = probe;   % the default, saved to the manifest (Probe.WriteDefaultToManifest)";
                L(end+1, 1) = "        d.writeManifest();";
                L(end+1, 1) = "    end";
            end
            L(end+1, 1) = "    fprintf('%s: probe %s\n', d.Name, probe);";
            L(end+1, 1) = "end";
            L(end+1, 1) = "";

            % --- behavior ------------------------------------------------------------
            L = [L; EphysPipelineScript.stepHeader("Behavior (Epsych2 sessions)", cfg.stepEnabled("behavior"))];
            B = cfg.Behavior;
            if B.Search
                L(end+1, 1) = "sessions = findEpsychSessions(" + lit(B.SearchDirs) + ");";
            end
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            if B.Search
                match = "matchEpsychSession(sessions, d, Match=" + lit(B.Match) + ", MaxStartOffsetMin=" + lit(B.MaxStartOffsetMin) + ")";
                ind = "    ";
                note = "   % Behavior.Overwrite: matched again";
                if ~B.Overwrite
                    L(end+1, 1) = "    if d.BehaviorFile ~= """"   % an association is kept, also while its file is not there";
                    L(end+1, 1) = "        fprintf('%s: behavior %s (kept)\n', d.Name, d.BehaviorFile);";
                    L(end+1, 1) = "    else";
                    ind = "        ";
                    note = "";
                end
                L(end+1, 1) = ind + "m = " + match + ";" + note;
                L(end+1, 1) = ind + "if m.file ~= """"";
                L(end+1, 1) = ind + "    d.BehaviorFile = m.file;";
                L(end+1, 1) = ind + "    d.writeManifest();";
                L(end+1, 1) = ind + "end";
                L(end+1, 1) = ind + "fprintf('%s: behavior %s (%s)\n', d.Name, m.file, m.reason);";
                if ~B.Overwrite
                    L(end+1, 1) = "    end";
                end
            else
                L(end+1, 1) = "    % Behavior.Search is off: only a session already associated (by hand, or in the recording folder)";
                L(end+1, 1) = "    if d.BehaviorFile == """"; fprintf('%s: no session associated\n', d.Name); end";
            end
            L(end+1, 1) = "    % without an Epsych2 session, a TDT block's epocs give the trials when the trial line is an epoc store";
            L(end+1, 1) = "    if d.BehaviorFile == """" && d.behaviorSource() ~= ""epocs""; continue; end";
            L(end+1, 1) = "    if d.BehaviorFile ~= """" && ~isfile(d.BehaviorFile); continue; end";
            L(end+1, 1) = "    pairing = [];";
            if B.PairTrials
                L(end+1, 1) = "    try   % the trials, in order, with the " + B.TrialLine + " intervals (a recorded pairing's cuts are reused)";
                L(end+1, 1) = "        pairing = d.pairTrials(Warn=false);";
                if B.AutoApprove
                    L(end+1, 1) = "        pairing = d.autoApproveTrialPairing(pairing);   % Behavior.AutoApprove: counts that match without cuts";
                end
                L(end+1, 1) = "        if ~pairing.recorded; d.setTrialPairing(pairing, pairing.status, Auto=pairing.autoApproved); end   % ""unreviewed"", or approved epoc trials";
                L(end+1, 1) = "        fprintf('%s: pairing %s - %s\n', d.Name, pairing.status, pairing.summary);";
                L(end+1, 1) = "        if pairing.countMismatch; fprintf(2, '%s: WARNING %s\n', d.Name, strjoin(pairing.warnings, "" "")); end";
                L(end+1, 1) = "    catch ME";
                L(end+1, 1) = "        fprintf(2, '%s: pairing FAILED: %s\n', d.Name, ME.message);";
                L(end+1, 1) = "        pairing = [];";
                L(end+1, 1) = "    end";
            end
            if B.WriteFile
                L(end+1, 1) = "    try   % <outputFolder>/<Name>_behavior.mat, the one copy of the behavior data";
                L(end+1, 1) = "        r = d.behaviorToMat(Overwrite=true, Pairing=pairing);";
                L(end+1, 1) = "        d.writeManifest();   % its processing block: how the file was made";
                L(end+1, 1) = "        fprintf('%s: wrote %s\n', d.Name, r.file);";
                L(end+1, 1) = "    catch ME";
                L(end+1, 1) = "        fprintf(2, '%s: behavior file FAILED: %s\n', d.Name, ME.message);";
                L(end+1, 1) = "    end";
            end
            L(end+1, 1) = "end";
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("behavior"))];

            % --- artifacts helper ----------------------------------------------------
            L(end+1, 1) = "%% Artifact intervals (manual periods always; automatic detection when enabled)";
            L(end+1, 1) = "artifactIntervals = @(d) d.artifactIntervals(parallelArgs{:});";
            L(end+1, 1) = "";

            % --- sorting -------------------------------------------------------------
            S = cfg.Sorting;
            si = S.Sorter ~= "kilosort4";
            background = S.Execution == "background" && ~S.DryRun;
            if si
                % A SpikeInterface sorter (runSpikeInterface) on the same .bin.
                L = [L; EphysPipelineScript.stepHeader("Sorting: " + S.Sorter + " (SpikeInterface, via a .bin)", cfg.stepEnabled("sorting"))];
                L(end+1, 1) = "sorter = " + lit(S.Sorter) + ";";
                p = strtrim(EphysPipelineConfig.siParams(S));
                if p == ""
                    L(end+1, 1) = "siParams = """";   % SpikeInterface's defaults";
                else
                    L(end+1, 1) = "siParams = strjoin([ ...   % JSON, over SpikeInterface's defaults";
                    for ln = splitlines(p).'
                        L(end+1, 1) = "    " + lit(ln); %#ok<AGROW>
                    end
                    L(end+1, 1) = "    ], newline);";
                end
                L = [L; EphysPipelineScript.structLiteral("quality", S.Quality)];   % good / mua labels
                if background
                    L(end+1, 1) = "nJobs = max(1, floor(feature('numcores') / " + lit(S.MaxConcurrent) + "));   % the runs at once share the cores";
                else
                    L(end+1, 1) = "nJobs = feature('numcores');";
                end
                sortCall = "d.runSpikeInterface(Sorter=sorter, Params=siParams, Quality=quality, NJobs=nJobs, ProbeFile=probe, ArtifactIntervals=iv";
            else
                L = [L; EphysPipelineScript.stepHeader("Sorting: Kilosort4 (via a .bin)", cfg.stepEnabled("sorting"))];
                [ks4, ~] = EphysPipelineConfig.ks4Settings(S);
                L = [L; EphysPipelineScript.structLiteral("ks4", ks4)];
                sortCall = "d.runKilosort(ProbeFile=probe, ExtraSettings=ks4, ArtifactIntervals=iv";
            end
            devices = ~isempty(S.Devices) && ~S.DryRun && ~si;
            if background
                L(end+1, 1) = "maxConcurrent = " + lit(S.MaxConcurrent) + ";   % background runs at once; the next waits for a free slot";
                if devices
                    L(end+1, 1) = "devices = " + lit(S.Devices) + ";   % torch devices: each run gets the one the fewest running runs use";
                end
                L(end+1, 1) = "launched = [];   % each run started (launchSorting results)";
            end
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    probe = d.ProbeFile;";
            L(end+1, 1) = "    if probe == """"; probe = defaultProbe; end";
            L(end+1, 1) = "    if probe == """"; fprintf('%s: no probe, skipped\n', d.Name); continue; end";
            L(end+1, 1) = "    if ~isfile(probe); fprintf('%s: probe file missing (%s), skipped\n', d.Name, probe); continue; end";
            if S.SkipExisting
                L(end+1, 1) = "    if d.hasKilosortResults() || d.sortingMissing(); fprintf('%s: already sorted, skipped\n', d.Name); continue; end";
            end
            L(end+1, 1) = "    try";
            if S.DryRun
                L(end+1, 1) = "        iv = [];   % a dry run writes no .bin, so nothing is blanked";
            elseif cfg.Artifacts.ApplyToSorting
                L(end+1, 1) = "        iv = artifactIntervals(d);";
            else
                L(end+1, 1) = "        iv = d.artifactIntervals(IncludeAuto=false);";
            end
            if background
                L(end+1, 1) = "        res = " + sortCall + ", Launch=false);   % write the run files";
                if devices
                    L(end+1, 1) = "        device = waitForSortingSlot(launched, maxConcurrent, Devices=devices);";
                    L(end+1, 1) = "        res = d.launchSorting(res, Wait=false, Device=device);";
                else
                    L(end+1, 1) = "        waitForSortingSlot(launched, maxConcurrent);";
                    L(end+1, 1) = "        res = d.launchSorting(res, Wait=false);";
                end
                L(end+1, 1) = "        launched = [launched, res];";
            else
                devArg = "";
                if devices; devArg = ", Device=" + lit(S.Devices(1)); end
                L(end+1, 1) = "        res = " + sortCall + ", DryRun=" + ...
                    lit(logical(S.DryRun)) + ", Wait=" + lit(S.Execution == "blocking") + devArg + ");";
            end
            L(end+1, 1) = "        d.writeManifest();";
            L(end+1, 1) = "        fprintf('%s: sorting -> %s\n', d.Name, res.resultsDir);";
            L(end+1, 1) = "    catch ME";
            L(end+1, 1) = "        fprintf(2, '%s: sorting FAILED: %s\n', d.Name, ME.message);";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "end";
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("sorting"))];

            % --- signals -------------------------------------------------------------
            L = [L; EphysPipelineScript.stepHeader("Signals: derived LFP / MUA / SPIKE / AUX / CSD (toMat)", cfg.stepEnabled("signals"))];
            sigTypes = EphysPipelineConfig.signalTypes(G);   % those ticked, in the order of the files
            % Files the Signals step writes for dataset d (one per type when SeparateFiles).
            if G.SeparateFiles && ~isempty(sigTypes)
                sigFilesExpr = "EphysDataset.signalFiles(fullfile(" + EphysPipelineScript.outDirExpr(G.OutputDir) + ...
                    ", d.Name + " + lit(G.Suffix) + " + "".mat""), " + lit(sigTypes) + ")";
            else
                sigFilesExpr = "string(fullfile(" + EphysPipelineScript.outDirExpr(G.OutputDir) + ", d.Name + " + lit(G.Suffix) + " + "".mat""))";
            end
            L = [L; EphysPipelineScript.structLiteral("signals", G)];
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    outFile = fullfile(" + EphysPipelineScript.outDirExpr(G.OutputDir) + ", d.Name + " + lit(G.Suffix) + " + "".mat"");";
            L(end+1, 1) = "    outFiles = " + sigFilesExpr + ";";
            if csdOn   % the bad channels settled first: the CSD's file is decided from the channels kept
                L(end+1, 1) = "    try; d.prepareBadChannels(); catch ME; fprintf(2, '%s: signals FAILED: %s\n', d.Name, ME.message); continue; end";
            end
            L(end+1, 1) = "    there = isfile(outFiles);   % each file kept unless its signal's <TYPE>_Overwrite (or OverwriteStale) says otherwise";
            L(end+1, 1) = "    [toWrite, ~, why] = EphysPipeline.signalsDecision(stepOptions, d, there);";
            L(end+1, 1) = "    if ~any(toWrite); fprintf('%s: skipped, %s: %s\n', d.Name, strjoin(unique(why), '; '), strjoin(outFiles, ', ')); continue; end";
            L(end+1, 1) = "    for j = find(~toWrite); fprintf('%s: kept %s (%s)\n', d.Name, outFiles(j), why(j)); end";
            L(end+1, 1) = "    try";
            if ~csdOn
                L(end+1, 1) = "        d.prepareBadChannels();";
            end
            L(end+1, 1) = "        [~, bad] = d.excludedChannels();";
            L(end+1, 1) = "        sigOpts = EphysPipelineConfig.signalOptions(signals, ExcludeChannels=d.ExcludeChannels, BadChannels=bad, NumChannels=d.NumChannels);";
            if csdOn
                L(end+1, 1) = "        writeTypes = sigOpts.dataTypeOut;   % every signal but the CSD is derived; only the files to write are saved";
                L(end+1, 1) = "        if signals.SeparateFiles; writeTypes = writeTypes(toWrite); end";
                L(end+1, 1) = "        if signals.SeparateFiles && ~any(writeTypes == ""CSD"")   % the CSD feeds no other signal: derived only when its file is written";
                L(end+1, 1) = "            sigOpts.dataTypeOut = sigOpts.dataTypeOut(sigOpts.dataTypeOut ~= ""CSD"");";
                L(end+1, 1) = "            sigOpts.referenceSignals = sigOpts.referenceSignals(sigOpts.referenceSignals ~= ""CSD"");";
                L(end+1, 1) = "            sigOpts.icaSignals = sigOpts.icaSignals(sigOpts.icaSignals ~= ""CSD"");";
                L(end+1, 1) = "        end";
                L(end+1, 1) = "        if isfield(sigOpts, 'badChannels') || any(sigOpts.dataTypeOut == ""CSD"")   % the geometry for them, the CSD's columns: its own probe, else the default";
            else
                L(end+1, 1) = "        if isfield(sigOpts, 'badChannels')   % the geometry for them: its own probe, else the default";
            end
            L(end+1, 1) = "            sigOpts.probeFile = d.ProbeFile;";
            L(end+1, 1) = "            if sigOpts.probeFile == """"; sigOpts.probeFile = defaultProbe; end";
            L(end+1, 1) = "        end";
            if G.BlankArtifacts
                % erased before any signal is derived, recorded in every file (info.artifacts)
                if cfg.Artifacts.ApplyToSignals
                    L(end+1, 1) = "        sigOpts.artifactIntervals = artifactIntervals(d);   % erased before deriving";
                else
                    L(end+1, 1) = "        sigOpts.artifactIntervals = d.artifactIntervals(IncludeAuto=false);   % erased before deriving";
                end
            end
            if ~csdOn   % (with the CSD: set above, before it may leave dataTypeOut)
                L(end+1, 1) = "        writeTypes = sigOpts.dataTypeOut;   % every signal is derived; only the files to write are saved";
                L(end+1, 1) = "        if signals.SeparateFiles; writeTypes = writeTypes(toWrite); end";
            end
            L(end+1, 1) = "        [~, ~, ~, prov] = EphysPipeline.signalsDecision(stepOptions, d, there, provenanceFor(""signals"", d));";
            L(end+1, 1) = "        r = d.toMat(File=outFile, SeparateFiles=signals.SeparateFiles, Types=writeTypes, SignalOptions=sigOpts, MatVersion=signals.MatVersion, Overwrite=any(there(toWrite)), Provenance=prov);";
            L(end+1, 1) = "        d.writeManifest();   % its processing block: how the signals were made";
            L(end+1, 1) = "        fprintf('%s: wrote %s\n', d.Name, strjoin(r.file, ', '));";
            if csdOn
                L(end+1, 1) = "        if ~isempty(r.csdError); fprintf(2, '%s: CSD FAILED (the other files are written): %s\n', d.Name, r.csdError.message); end";
            end
            L(end+1, 1) = "    catch ME";
            L(end+1, 1) = "        fprintf(2, '%s: signals FAILED: %s\n', d.Name, ME.message);";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "end";
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("signals"))];

            % --- spikes --------------------------------------------------------------
            L = [L; EphysPipelineScript.stepHeader("Spikes: threshold detection (spikesToMat)", cfg.stepEnabled("spikes"))];
            K = cfg.Spikes;
            L = [L; EphysPipelineScript.structLiteral("spikes", K)];
            L = [L; EphysPipelineScript.structLiteral("detectOptions", EphysPipelineConfig.detectOptions(K, cfg.Parallel))];
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    outFile = fullfile(" + EphysPipelineScript.outDirExpr(K.OutputDir) + ", d.Name + " + lit(K.Suffix) + " + "".mat"");";
            L(end+1, 1) = "    overwrite = spikes.Overwrite;";
            L(end+1, 1) = "    if isfile(outFile)";
            L(end+1, 1) = "        [overwrite, ~, kept] = EphysPipeline.outputDecision(stepOptions, ""spikes"", d, spikes.Overwrite, spikes.OverwriteStale);";
            L(end+1, 1) = "        if ~overwrite; fprintf('%s: skipped, %s: %s\n', d.Name, kept, outFile); continue; end";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "    try";
            L(end+1, 1) = "        d.prepareBadChannels();";
            L(end+1, 1) = "        channels = EphysPipelineConfig.spikeChannels(spikes, d);";
            if K.ArtifactMode ~= "none"
                if cfg.Artifacts.ApplyToSpikes
                    L(end+1, 1) = "        iv = artifactIntervals(d);";
                else
                    L(end+1, 1) = "        iv = d.artifactIntervals(IncludeAuto=false);";
                end
                L(end+1, 1) = "        extra = {'ArtifactIntervals', iv};";
            else
                L(end+1, 1) = "        extra = {};";
            end
            L(end+1, 1) = "        probe = d.ProbeFile;   % the sites coincident spikes are compared on";
            L(end+1, 1) = "        if probe == """"; probe = defaultProbe; end";
            L(end+1, 1) = "        r = d.spikesToMat('File', outFile, 'DetectOptions', detectOptions, ...";
            L(end+1, 1) = "            'Channels', channels, 'ProbeFile', probe, 'ArtifactMode', spikes.ArtifactMode, ...";
            L(end+1, 1) = "            'MatVersion', spikes.MatVersion, 'Overwrite', overwrite, 'Provenance', provenanceFor(""spikes"", d), extra{:});";
            L(end+1, 1) = "        d.writeManifest();   % its processing block: how the detections were made";
            L(end+1, 1) = "        fprintf('%s: wrote %s\n', d.Name, r.file);";
            L(end+1, 1) = "    catch ME";
            L(end+1, 1) = "        fprintf(2, '%s: spikes FAILED: %s\n', d.Name, ME.message);";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "end";
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("spikes"))];

            % --- export --------------------------------------------------------------
            L = [L; EphysPipelineScript.stepHeader("Export: NWB 2 files", cfg.stepEnabled("export"))];
            E = cfg.Export;
            % The extract files Export reads (EphysPipeline.exportExtractFiles):
            % with separate files, only those of Export.Signals when it lists any.
            if G.SeparateFiles && ~isempty(E.Signals)
                exFilesExpr = "EphysDataset.signalFiles(fullfile(" + EphysPipelineScript.outDirExpr(G.OutputDir) + ...
                    ", d.Name + " + lit(G.Suffix) + " + "".mat""), " + lit(upper(E.Signals)) + ")";
            else
                exFilesExpr = sigFilesExpr;
            end
            if any(E.Formats == "nwb")
                L(end+1, 1) = "for k = idx";
                L(end+1, 1) = "    d = P.Datasets(k);";
                L(end+1, 1) = "    extract = EphysDataset.recordedSignalFiles(" + exFilesExpr + ");";
                L(end+1, 1) = "    if isempty(extract) || ~all(isfile(extract)); fprintf('%s: no extract file, skipped\n', d.Name); continue; end";
                if E.IncludeUnits
                    L(end+1, 1) = "    if d.sortingMissing(); fprintf(2, '%s: the sorted-output folder %s is not there, skipped\n', d.Name, d.SortingDir); continue; end";
                end
                L(end+1, 1) = "    out = fullfile(" + EphysPipelineScript.outDirExpr(E.OutputDir) + ", d.Name + "".nwb"");";
                L(end+1, 1) = "    overwrite = stepOptions.Export.Overwrite;";
                L(end+1, 1) = "    if isfile(out)";
                L(end+1, 1) = "        [overwrite, ~, kept] = EphysPipeline.outputDecision(stepOptions, ""export:nwb"", d, stepOptions.Export.Overwrite, stepOptions.Export.OverwriteStale);";
                L(end+1, 1) = "        if ~overwrite; fprintf('%s: skipped, %s: %s\n', d.Name, kept, out); continue; end";
                L(end+1, 1) = "    end";
                L(end+1, 1) = "    try";
                L(end+1, 1) = "        o = EphysPipelineConfig.exportOptions(" + EphysPipelineScript.inlineStruct(E) + ", ""nwb"");";
                L(end+1, 1) = "        o.Overwrite = overwrite;";
                L(end+1, 1) = "        o.Provenance = provenanceFor(""export:nwb"", d);";
                L(end+1, 1) = "        o.Extract = extract;";
                L(end+1, 1) = "        % the probe in effect, the Sorting step's Python when Export.NWB has none, the behavior file's trials";
                L(end+1, 1) = "        o.ProbeFile = d.ProbeFile;";
                L(end+1, 1) = "        if o.ProbeFile == """"; o.ProbeFile = defaultProbe; end";
                L(end+1, 1) = "        if o.PythonExe == """"; o.PythonExe = " + lit(cfg.Sorting.PythonExe) + "; o.CondaEnv = " + lit(cfg.Sorting.CondaEnv) + "; end";
                L(end+1, 1) = "        o.Behavior = fullfile(d.outputFolder(), d.Name + ""_behavior.mat"");";
                L(end+1, 1) = "        if ~isfile(o.Behavior); o.Behavior = """"; end";
                L(end+1, 1) = "        args = namedargs2cell(o);";
                L(end+1, 1) = "        r = d.exportNWB('File', out, args{:});";
                L(end+1, 1) = "        d.writeManifest();   % its processing block: how the file was made";
                L(end+1, 1) = "        fprintf('%s: wrote %s\n', d.Name, r.file);";
                L(end+1, 1) = "    catch ME";
                L(end+1, 1) = "        fprintf(2, '%s: export (nwb) FAILED: %s\n', d.Name, ME.message);";
                L(end+1, 1) = "    end";
                L(end+1, 1) = "end";
            else
                L(end+1, 1) = "% no export format ticked";
            end
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("export"))];

            % --- analysis ------------------------------------------------------------
            L = [L; EphysPipelineScript.stepHeader("Analysis: figures and report (EphysAnalysisRunner)", cfg.stepEnabled("analysis"))];
            L = [L; EphysPipelineScript.analysisLines(cfg)];
            L = [L; EphysPipelineScript.stepFooter(cfg.stepEnabled("analysis"))];

            % --- copy the outputs elsewhere (Transfer, not a step) ---------------------
            if cfg.Transfer.Enabled
                L = [L; EphysPipelineScript.transferLines(cfg, sigFilesExpr)];
            end

            txt = strjoin(L, newline) + newline;
            if opts.File ~= ""
                EphysPipelineScript.write(opts.File, txt);
            end
        end

        function write(file, txt)
            %write  Write script text to FILE (creating the folder).
            arguments
                file (1,1) string
                txt (1,1) string
            end
            d = fileparts(file);
            if strlength(d) > 0 && ~isfolder(d); mkdir(d); end
            fid = fopen(file, 'w');
            if fid < 0
                error('EphysPipelineScript:CannotWrite', 'Cannot open %s for writing.', file);
            end
            fwrite(fid, char(txt), 'char');
            fclose(fid);
        end

        function s = literal(v)
            %literal  MATLAB source text that evaluates back to V.
            if isstring(v) || ischar(v)
                v = string(v);
                if isscalar(v)
                    s = """" + replace(v, """", """""") + """";
                elseif isempty(v)
                    s = "string.empty(1,0)";
                else
                    parts = arrayfun(@(x) """" + replace(x, """", """""") + """", v(:).');
                    s = "[" + strjoin(parts, " ") + "]";
                end
            elseif islogical(v)
                if isempty(v)
                    s = "logical.empty(1,0)";
                elseif isscalar(v)
                    if v; s = "true"; else; s = "false"; end
                else
                    s = "logical(" + string(mat2str(double(v))) + ")";
                end
            elseif isnumeric(v)
                if isempty(v)
                    s = "[]";
                else
                    s = string(mat2str(double(v), 15));
                end
            elseif isstruct(v)
                if isempty(fieldnames(v))
                    s = "struct()";
                elseif isempty(v)
                    % An empty struct array keeps its fields: repmat of one with them, 1x0.
                    f = string(fieldnames(v)).';
                    s = "repmat(struct(" + strjoin("'" + f + "', []", ", ") + "), 1, 0)";
                elseif ~isscalar(v)
                    parts = arrayfun(@(x) EphysPipelineScript.literal(x), reshape(v, 1, []));
                    s = "[" + strjoin(parts, " ") + "]";
                else
                    parts = strings(1, 0);
                    for f = string(fieldnames(v)).'
                        val = v.(f);
                        if iscell(val) || (isstruct(val) && ~isscalar(val))
                            parts(end+1) = "'" + f + "', {" + EphysPipelineScript.literal(val) + "}"; %#ok<AGROW>
                        else
                            parts(end+1) = "'" + f + "', " + EphysPipelineScript.literal(val); %#ok<AGROW>
                        end
                    end
                    s = "struct(" + strjoin(parts, ", ") + ")";
                end
            elseif iscell(v)
                parts = cellfun(@(x) EphysPipelineScript.literal(x), v(:).', 'UniformOutput', false);
                s = "{" + strjoin(string(parts), ", ") + "}";
            else
                error('EphysPipelineScript:Literal', 'Cannot render a %s as a literal.', class(v));
            end
        end

        function L = structLiteral(name, s)
            %structLiteral  Lines "name = struct(); name.field = ...;" for a struct.
            L = strings(0, 1);
            L(end+1, 1) = name + " = struct();";
            for f = string(fieldnames(s)).'
                v = s.(f);
                if isstruct(v) && isscalar(v)
                    L = [L; EphysPipelineScript.structLiteral(name + "." + f, v)]; %#ok<AGROW>
                else
                    L(end+1, 1) = name + "." + f + " = " + EphysPipelineScript.literal(v) + ";"; %#ok<AGROW>
                end
            end
        end
    end

    methods (Static, Access = private)
        function s = inlineStruct(v)
            s = EphysPipelineScript.literal(v);
        end

        function e = outDirExpr(setting)
            %outDirExpr  Expression for a step's output folder for dataset d.
            if strlength(strtrim(string(setting))) == 0
                e = "d.outputFolder()";
            else
                e = EphysPipelineScript.literal(string(setting));
            end
        end

        function L = analysisLines(cfg)
            %analysisLines  The standalone script's Analysis step.
            %   The analysis config is written out as its JSON (what
            %   EphysAnalysisConfig.save writes, as it was when the script was
            %   written), so the script needs no config file; when it cannot
            %   be read now, the script loads the file when it runs. Its Source
            %   becomes the project and datasets above (the step's
            %   EphysPipelineConfig.analysisSource); a dataset whose outputs
            %   cannot be read is left out, as the step leaves it out.
            lit = @EphysPipelineScript.literal;
            An = cfg.Analysis;
            L = strings(0, 1);
            if strtrim(An.ConfigFile) == ""
                L(end+1, 1) = "% No analysis config is chosen (Analysis.ConfigFile): nothing to run.";
                return
            end
            [acfg, msg] = EphysPipelineConfig.loadAnalysisConfig(An.ConfigFile);
            if isempty(acfg)
                L(end+1, 1) = "% The analysis config could not be read when this script was written (" + msg + ").";
                L(end+1, 1) = "acfg = EphysAnalysisConfig.load(" + lit(An.ConfigFile) + ");";
            else
                L(end+1, 1) = "% The analysis config " + An.ConfigFile + " (EphysFigGenApp), as it was when";
                L(end+1, 1) = "% this script was written; it runs over the datasets above, not its own Source.";
                L(end+1, 1) = "analysisJson = [";
                for jl = splitlines(strip(acfg.toJson(), "right")).'
                    L(end+1, 1) = "    " + lit(jl); %#ok<AGROW>
                end
                L(end+1, 1) = "    ];";
                L(end+1, 1) = "acfg = EphysAnalysisConfig(jsondecode(join(analysisJson, newline)));";
            end
            L(end+1, 1) = "allKeys = P.datasetKeys();";
            L(end+1, 1) = "acfg.Source = struct('Mode', ""project"", 'Root', root, 'OutputRoot', outputRoot, 'NamePattern', " + ...
                lit(cfg.Project.NamePattern) + ", ...";
            L(end+1, 1) = "    'Recordings', readerOptions.OpenEphys.Recordings, 'Selection', ""list"", 'Datasets', allKeys(idx), 'Folders', string.empty(1,0));";
            L(end+1, 1) = "runner = EphysAnalysisRunner(acfg, SearchDirs=" + lit(EphysPipelineConfig.outputSearchDirs(cfg)) + ...
                ");   % the step output folders set apart";
            L(end+1, 1) = "readable = true(1, numel(runner.Names));";
            L(end+1, 1) = "for j = 1:numel(runner.Names)   % each dataset's outputs first: one that cannot be read is left out";
            L(end+1, 1) = "    try";
            L(end+1, 1) = "        runner.source(j);";
            L(end+1, 1) = "    catch ME";
            L(end+1, 1) = "        readable(j) = false;";
            L(end+1, 1) = "        fprintf(2, '%s: analysis FAILED, its outputs could not be read: %s\n', runner.Names(j), ME.message);";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "end";
            L(end+1, 1) = "if any(readable)";
            L(end+1, 1) = "    analysisResults = runner.run(Datasets=find(readable), Export=" + lit(logical(An.Figures)) + ...
                ", Report=" + lit(logical(An.Report)) + ");";
            L(end+1, 1) = "    disp(analysisResults);";
            L(end+1, 1) = "    if ~isempty(runner.ReportFiles); fprintf('Report: %s\n', strjoin(runner.ReportFiles, ', ')); end";
            L(end+1, 1) = "end";
        end

        function L = transferLines(cfg, sigFilesExpr)
            %transferLines  The standalone script's copy of the outputs (Transfer section).
            %   Once every step above is done (whatever Transfer.When says:
            %   the script runs its steps one after the other), the files
            %   the enabled steps write for each dataset, the sort folder
            %   (a background run once it has ended) and the manifest go
            %   to <Destination>/<dataset key> through an OutputTransfer,
            %   as EphysPipeline.transferOutputs sends them; a moved sort
            %   folder stays the dataset's sorted output.
            lit = @EphysPipelineScript.literal;
            X = cfg.Transfer;
            S = cfg.Sorting;
            E = cfg.Export;
            L = strings(0, 1);
            L(end+1, 1) = "%% Copy the outputs to <destination>\<subject>\<session> (Transfer), once the steps above are done";
            L(end+1, 1) = "transfer = OutputTransfer(" + lit(X.Destination) + ", Method=" + lit(X.Method) + ...
                ", IfExists=" + lit(X.IfExists) + ", Verify=" + lit(X.Verify) + ");";
            L(end+1, 1) = "for k = idx";
            L(end+1, 1) = "    d = P.Datasets(k);";
            L(end+1, 1) = "    key = d.DatasetKey;   % the recording folder below the root: subject/session";
            L(end+1, 1) = "    if key == """" || key == ""."" || contains(key, "":""); key = d.Name; end";
            L(end+1, 1) = "    out = strings(1, 0);   % what the steps above write for d";
            if cfg.stepEnabled("behavior") && cfg.Behavior.WriteFile
                L(end+1, 1) = "    out = [out, string(fullfile(d.outputFolder(), d.Name + ""_behavior.mat""))];";
            end
            if cfg.stepEnabled("sorting") && ~S.DryRun && S.Execution == "blocking"
                L(end+1, 1) = "    if isfile(fullfile(d.sortRunDir(), ""params.py"")); out = [out, string(d.sortRunDir())]; end";
            end
            if cfg.stepEnabled("signals")
                L(end+1, 1) = "    out = [out, " + sigFilesExpr + "];";
            end
            if cfg.stepEnabled("spikes")
                L(end+1, 1) = "    out = [out, string(fullfile(" + EphysPipelineScript.outDirExpr(cfg.Spikes.OutputDir) + ...
                    ", d.Name + " + lit(cfg.Spikes.Suffix) + " + "".mat""))];";
            end
            if cfg.stepEnabled("export") && ~isempty(E.Formats)
                L(end+1, 1) = "    out = [out, string(fullfile(" + EphysPipelineScript.outDirExpr(E.OutputDir) + ...
                    ", d.Name + "".nwb""))];";
            end
            if cfg.stepEnabled("analysis") && strtrim(cfg.Analysis.ConfigFile) ~= ""
                L(end+1, 1) = "    if exist('analysisResults', 'var')   % the figures and per-dataset reports written";
                L(end+1, 1) = "        mine = analysisResults(analysisResults.Dataset == d.Name & analysisResults.Status == ""done"", :);";
                L(end+1, 1) = "        if ~isempty(mine); out = [out, strtrim(split(strjoin(mine.Files, ""; ""), ""; "")).']; end";
                L(end+1, 1) = "    end";
            end
            L(end+1, 1) = "    out = unique(out(strlength(out) > 0 & (isfile(out) | isfolder(out))), 'stable');";
            L(end+1, 1) = "    if ~isempty(out)";
            L(end+1, 1) = "        transfer.add(key, out, Base=d.outputFolder(), Dataset=d.Name, Label=""outputs"", ...";
            L(end+1, 1) = "            OnMoved=@(f, n) EphysPipeline.repointMovedSort(d, f, n));   % a moved sort folder stays its sorted output";
            L(end+1, 1) = "    end";
            if cfg.stepEnabled("sorting") && ~S.DryRun && S.Execution == "background"
                L(end+1, 1) = "    mine = [];   % its background sort, copied once the run has ended";
                L(end+1, 1) = "    if ~isempty(launched); mine = launched(EphysDataset.pathKey(string({launched.resultsDir})) == EphysDataset.pathKey(d.sortRunDir())); end";
                L(end+1, 1) = "    for run = mine";
                L(end+1, 1) = "        transfer.add(key, string(run.resultsDir), Base=d.outputFolder(), Dataset=d.Name, Label=""sorting"", ...";
                L(end+1, 1) = "            WaitFor=string(run.statusFile), Since=NaT, OnMoved=@(f, n) EphysPipeline.repointMovedSort(d, f, n));";
                L(end+1, 1) = "        out = string(run.resultsDir);";
                L(end+1, 1) = "    end";
            end
            L(end+1, 1) = "    if ~isempty(out) && isfile(d.manifestFile())   % copied, never removed by a move";
            L(end+1, 1) = "        transfer.add(key, d.manifestFile(), Base=d.outputFolder(), Dataset=d.Name, Label=""manifest"", Keep=d.manifestFile());";
            L(end+1, 1) = "    end";
            L(end+1, 1) = "end";
            L(end+1, 1) = "transfer.close();";
            L(end+1, 1) = "transfer.wait();   % the copies run outside MATLAB; this waits for them (and for a background sort)";
            L(end+1, 1) = "disp(transfer.table());";
            L(end+1, 1) = "";
        end

        function L = stepHeader(title, enabled)
            L = strings(0, 1);
            if enabled
                L(end+1, 1) = "%% " + title;
            else
                L(end+1, 1) = "%% " + title + " (disabled in the config: skipped)";
                L(end+1, 1) = "if false   % set to true to run this step";
            end
        end

        function L = stepFooter(enabled)
            L = strings(0, 1);
            if ~enabled
                L(end+1, 1) = "end";
            end
            L(end+1, 1) = "";
        end
    end
end
