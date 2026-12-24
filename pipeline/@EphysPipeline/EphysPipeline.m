classdef EphysPipeline < handle
    % EphysPipeline  Run an EphysPipelineConfig over a project's datasets.
    %   The one runner shared by the GUI, generated scripts and the command
    %   line. It owns no settings of its own: everything comes from the config,
    %   per-dataset state (probe, exclusions, manual artifacts, sorting and
    %   behavior associations) from each dataset's manifest.
    %
    %     cfg  = EphysPipelineConfig.load("my_pipeline.json");
    %     pipe = EphysPipeline(cfg);           % scans cfg.Project.Root
    %     disp(pipe.plan())                    % what would run, writes nothing
    %     R = pipe.run();                      % every enabled step, in order
    %     R = pipe.run(Steps=["signals" "export"]);
    %
    %   Steps, in execution order (EphysPipelineConfig.StepNames):
    %     probe      checkProbes        check each probe (the default where none is
    %                                   assigned, see probeFor) against the channel count
    %     behavior   checkBehavior      associate Epsych2 sessions (matchEpsychSession;
    %                                   Behavior.Search), pair trials with the
    %                                   trial line (pairTrials), write the behavior file
    %     artifacts  runArtifacts       compute + cache artifact intervals
    %     sorting    runSorting         Kilosort4 on a .bin (runKilosort), or a
    %                                   SpikeInterface sorter (runSpikeInterface)
    %     signals    runSignals         derived LFP/MUA/SPIKE/AUX/CSD .mat (toMat)
    %     spikes     runSpikeDetection  threshold-detected spikes .mat (spikesToMat)
    %     export     runExport          NWB 2 files (Export.Formats)
    %     analysis   runAnalysis        an EphysFigGenApp config's figures and report
    %                                   (Analysis.ConfigFile; needs the analysis folder)
    %   Each step method can be called directly (it then runs even if the
    %   step is disabled in the config); call checkRun() first for the checks
    %   run() makes before any step (config errors, blocking plan rows). Each
    %   takes DryRun=true: it then writes nothing and records "dry run" rows
    %   saying what it would do.
    %
    %   Progress and cancellation
    %     ProgressFcn(evt) receives struct(step, dataset, index, count, done,
    %     total, message): STEP is one of the step names above (artifact
    %     detection that Sorting or Spikes needs reports as that step), INDEX
    %     of COUNT places the dataset in the step's selection and DONE of
    %     TOTAL is how far that dataset is, so the step is
    %     (INDEX - 1 + DONE/TOTAL) / COUNT done. run() also sends one event
    %     with dataset "" and INDEX 0 as each step starts.
    %     cancel() (e.g. from a GUI button) makes the next
    %     progress notification throw EphysPipeline:Canceled; the current
    %     dataset is marked "canceled" (its output, written atomically, is
    %     never left half-done) and the run stops. LogFcn(msg) receives one
    %     line per event (default: fprintf).
    %
    %   Results is a table (Step, Dataset, Status, Message, Output, Seconds),
    %   one row per step x dataset. LaunchedRuns lists background Kilosort4
    %   runs (same shape the app's KSRuns monitor consumes).
    %
    %   Background Kilosort4 runs
    %     At most Sorting.MaxConcurrent run at once: runSorting waits for a
    %     free slot before each launch and returns once the last dataset has
    %     started. LaunchFcn(run) receives each run (a LaunchedRuns element)
    %     as it starts, so a monitor can follow it while the rest wait.
    %     SortingWaiting is how many datasets the step has still to start.
    %     PriorRuns lists runs started elsewhere (e.g. by an earlier run the
    %     app still monitors), in LaunchedRuns' shape, queued ones (queued
    %     true, see sortRun) included; while they are going they take slots
    %     too. A dataset with a run in PriorRuns or LaunchedRuns that is
    %     queued or still going is skipped (activeRun), so its .bin is never
    %     rewritten under Kilosort4. Sorting.Devices shares GPUs out: each
    %     run gets the one the fewest running runs use (sortingSlot).
    %     With QueueFcn set, runSorting starts nothing itself: it writes
    %     each dataset's run files and passes the prepared run to
    %     QueueFcn(d, res), whose owner starts it later with
    %     d.launchSorting(res, Wait=false, Device=...). The step then
    %     returns without waiting for a slot. updateResult restates a row
    %     once such a run starts or ends.
    %     When run() has the artifacts step too, the two go dataset by
    %     dataset (overlapSorting, runSorting Artifacts=true): each
    %     dataset's run starts once its artifacts are found, so the first
    %     sorts while the next ones' artifacts are found; a run that finds
    %     no free slot is held ("queued") while the detection goes on.
    %
    %   Copying the outputs elsewhere (the Transfer section)
    %     With Transfer.Enabled, run() copies or moves each dataset's
    %     outputs to <Transfer.Destination>/<dataset key> in the background
    %     (OutputTransfer): each output as soon as its step has written it
    %     (When "step"), or all of them once the run is over ("run"). Each
    %     dataset has a "transfer" result row. Transfer is that run's
    %     OutputTransfer; TransferFcn(X) is called with it as it is made,
    %     so a caller can follow it. With TransferWait (the default) run()
    %     waits for it at the end (at most TransferTimeout seconds, then it
    %     logs the timeout and returns; the copy goes on as long as
    %     something polls it); without, it returns and the copy goes
    %     on as long as something polls it (X.poll, X.wait).
    %     transferOutputs() copies the outputs of the Results rows on its
    %     own, for a script that calls the step methods one by one.
    %
    %   See also EphysPipelineConfig, EphysPipelineScript, EphysProject, EphysDataset.

    properties
        Config      EphysPipelineConfig   % assigning a new config re-applies it to the datasets
        Project     EphysProject
        DatasetIdx  (1,:) double = double.empty(1,0)   % selected datasets (indices into Project.Datasets)
        ProgressFcn = []
        LogFcn      = @(msg) fprintf('%s\n', msg)
        LaunchFcn   = []
        QueueFcn    = []
        PriorRuns   struct = EphysPipeline.emptyRuns()
        TransferFcn = []                       % TransferFcn(X): the run's OutputTransfer, as it is made
        TransferWait (1,1) logical = true      % run() waits at the end for its output transfer
        TransferTimeout (1,1) double = 86400   % seconds run() / transferOutputs wait for it at most (Inf: no limit)
        FlushLabRecords (1,1) logical = true   % run() sends what waits for the lab database when it ends (10 s at most); false in the app, whose timer sends it
    end

    properties (SetAccess = protected)
        CancelRequested (1,1) logical = false
        Results table = EphysPipeline.emptyResults()
        LaunchedRuns struct = EphysPipeline.emptyRuns()
        SortingWaiting (1,1) double = 0

        % What this pipeline's outputs record (ephysProvenance: the code,
        % MATLAB, host and user, the config and, inside run(), the run id).
        % Made once per run, or on the first write of a step called on its
        % own; [] until then and after the config changes. See provenance.
        Provenance = []

        % The run record the last run() wrote ("" for a dry run, or when it
        % could not be written): <OutputRoot or Root>/pipeline_runs/<runId>_<name>.json.
        RunRecordFile (1,1) string = ""

        % The script the last run() saved ("" when Project.SaveScript is
        % off, for a dry run, or when it was not saved): <Root>/pipeline_<name>.m.
        % See writeScript.
        ScriptFile (1,1) string = ""

        % The OutputTransfer copying the outputs of the last run() elsewhere
        % (Transfer section; [] when it is off, for a dry run, and until the
        % run has an output to copy). See transferOutputs.
        Transfer = []
    end

    properties (SetAccess = protected, Transient)
        % The datasets of the running run() whose run lock (RunLock) this
        % pipeline holds; the others were in use by another session and are
        % skipped by the steps that write. Empty outside run().
        LockedDatasets EphysDataset = EphysDataset.empty(1, 0)
    end

    properties (Constant)
        % How the header line of a script writeScript saved starts ("% "
        % before it): only such a file is replaced by the next run.
        ScriptMarker = "Saved by EphysPipeline"
        % What starts the note of clipped .bin values at the end of a
        % sorting row's Message (runSorting; kept by restateResult).
        ClippingMark = "; clipping: "
        % The schema of the artifact cache <Name>_artifacts.json
        % (artifactIntervalsFor), part of its fingerprint.
        ArtifactsSchema = EphysDataset.DetectionSchema   % "ephys-artifacts/3"
    end

    properties (Access = private)
        % Automatic artifact detections of this run (artifactIntervalsFor),
        % by dataset folder and fingerprint, so the steps that need them
        % detect once even with Artifacts.CacheIntervals off. reset() empties it.
        Detections = []
        % Inside run() with Transfer.When "step": each result row's outputs
        % are queued for the transfer as the row is recorded (addResult).
        TransferStep (1,1) logical = false
        TransferTick = []   % when progress() last polled the transfer
        % While runSorting (Artifacts=true) holds prepared runs for a
        % slot: SortPoll() starts those a free slot lets start;
        % progress() calls it (pollHeldSorts). [] otherwise.
        SortPoll = []
        SortPollTick = []
    end

    methods
        % --- methods defined in separate files ---
        T = plan(obj, opts)
        R = run(obj, opts)
        runSorting(obj, opts)
        runSignals(obj, opts)
        runSpikeDetection(obj, opts)
        runExport(obj, opts)
        runAnalysis(obj, opts)
        T = analysisTargets(obj, acfg, idx)
        X = transferOutputs(obj, opts)
        h = stepHash(obj, step, d)
        state = outputState(obj, step, d)
        [write, status, message] = existingOutput(obj, step, d, overwrite, overwriteStale)
        busy = inUse(obj, d)
        lockDatasets(obj, runId)
        unlockDatasets(obj)

        function obj = EphysPipeline(cfg, opts)
            %EphysPipeline  Build the project for a config (or use a given one).
            %   The project's datasets are found and the config applied to
            %   them all; only the selected ones are then refreshed (headers
            %   and manifests, EphysProject.refresh; with Project.AutoTag a
            %   dataset found for the first time takes Project.NewDatasetTags).
            %   Refresh=false skips that (e.g. for a Project= the app has
            %   scanned already). Detections=M (a containers.Map) keeps the
            %   automatic detections (artifactIntervalsFor) in M, shared
            %   with the caller: the app keeps one for its session, so its
            %   ICA fits take the detection Detect / Preview found. run()
            %   starts its own (reset), so a run never takes them.
            arguments
                cfg (1,1) EphysPipelineConfig
                opts.Project = []
                opts.Refresh (1,1) logical = true
                opts.Detections = []
            end
            if isa(opts.Detections, 'containers.Map')
                obj.Detections = opts.Detections;
            else
                obj.Detections = containers.Map('KeyType', 'char', 'ValueType', 'any');
            end
            if isempty(opts.Project)
                if cfg.Project.Root == "" || ~isfolder(cfg.Project.Root)
                    error('EphysPipeline:NoRoot', 'Project root does not exist: "%s".', cfg.Project.Root);
                end
                obj.Project = EphysProject(cfg.Project.Root, OutputRoot=cfg.Project.OutputRoot, ...
                    PythonExe=cfg.Sorting.PythonExe, CondaEnv=cfg.Sorting.CondaEnv, ...
                    NamePattern=cfg.Project.NamePattern, Recursive=cfg.Project.Recursive, ...
                    ReaderOptions=cfg.Acquisition);
            else
                obj.Project = opts.Project;
            end
            obj.Config = cfg;   % set.Config pushes the settings onto the datasets and selects them
            if opts.Refresh
                newTags = {};
                if cfg.Project.AutoTag; newTags = cfg.Project.NewDatasetTags; end
                obj.Project.refresh(Datasets=obj.DatasetIdx, NewTags=newTags);
            end
        end

        function set.Config(obj, cfg)
            %set.Config  Re-apply the config to the project and re-select datasets.
            obj.Config = cfg;
            obj.Provenance = []; %#ok<MCSUP> the outputs record the config in use
            if ~isempty(obj.Project) %#ok<MCSUP>
                EphysPipeline.applyConfigToDatasets(cfg, obj.Project); %#ok<MCSUP>
                obj.selectDatasets(); %#ok<MCSUP>
            end
        end

        function selectDatasets(obj)
            %selectDatasets  DatasetIdx from Project.Selection / Project.Datasets.
            P = obj.Project;
            n = P.NumDatasets;
            if obj.Config.Project.Selection == "list"
                keys = obj.Config.Project.Datasets;
                idx = P.findByKey(keys);
                missing = keys(idx == 0);
                if ~isempty(missing)
                    warning('EphysPipeline:UnknownDataset', ...
                        'Selected dataset key(s) not found under %s: %s', P.Root, strjoin(missing, ', '));
                end
                obj.DatasetIdx = idx(idx > 0);
            else
                obj.DatasetIdx = 1:n;
            end
        end

        function T = needsAttention(obj, R)
            %needsAttention  The result rows that need something from the user.
            %   T = pipe.needsAttention() reads pipe.Results;
            %   pipe.needsAttention(R) reads a Results table R, such as the
            %   one run() returned. T has one row per thing to do, grouped
            %   by dataset: Dataset ("" for a row over all datasets), Step,
            %   Status, Needs (what to do, in words) and Tab (the tab of
            %   EphysPipelineApp where it is done). run() logs the same list
            %   after its finishing line.
            %
            %   In the list: errors; a trial pairing to review or without its
            %   trial line; a derived event left out; a behavior session that
            %   is ambiguous, not found (unless the trials came from TDT
            %   epocs) or whose file is not there; a probe file that is not
            %   there or does not fit; no probe, only when another row of the
            %   dataset shows a step needed one (sorting or the CSD skipped,
            %   coincident spike copies kept); a step skipped because a sort
            %   is still going, another session uses the dataset, the
            %   sorted-output folder or the extract is not there (not when
            %   the Signals step ran, dry-ran or failed for the dataset in
            %   the same results), or an output made with other settings was
            %   kept (a CSD file that cannot be made again among them); and a
            %   sorting .bin with clipped values. Not in it: "done" rows,
            %   outputs skipped as up to date or as existing, and canceled
            %   rows.
            %
            %   See also EphysPipeline.run.
            if nargin < 2; R = obj.Results; end
            T = EphysPipeline.attentionRows(R);
        end

        function cancel(obj)
            %cancel  Stop at the next progress notification.
            obj.CancelRequested = true;
        end

        function reset(obj)
            %reset  Clear Results, LaunchedRuns, this run's artifact detections and the cancel flag.
            obj.Results = EphysPipeline.emptyResults();
            obj.LaunchedRuns = EphysPipeline.emptyRuns();
            obj.SortingWaiting = 0;
            obj.CancelRequested = false;
            obj.Detections = containers.Map('KeyType', 'char', 'ValueType', 'any');
        end

        function T = checkRun(obj, opts)
            %checkRun  The checks run() makes before any step: validate, then plan.
            %   T = pipe.checkRun(Steps=...) errors with
            %   EphysPipeline:ConfigInvalid on a config error (validate; its
            %   warnings are logged) and with EphysPipeline:PlanInvalid on a
            %   blocking plan row (Status "duplicate ..." or "error: ..."), else
            %   returns the plan of the steps (default: the enabled ones). A
            %   script that calls the step methods one by one calls it first.
            %   The plan's note that ICA comes before a local reference it
            %   does not clean (EphysDataset.icaProblems) is logged, once per
            %   dataset, so a run started without looking at the plan says it.
            %
            %   See also EphysPipeline.run, EphysPipeline.plan, EphysPipelineConfig.validate.
            arguments
                obj (1,1) EphysPipeline
                opts.Steps (1,:) string = string.empty(1,0)
            end
            issues = obj.Config.validate();
            if any(issues.Severity == "error")
                e = issues(issues.Severity == "error", :);
                error('EphysPipeline:ConfigInvalid', 'The config has %d error(s):\n%s', height(e), ...
                    strjoin(e.Step + "." + e.Field + ": " + e.Message, newline));
            end
            for w = issues.Message(issues.Severity == "warning").'
                obj.log("[validate] warning: %s", w);
            end
            T = obj.plan(Steps=opts.Steps);
            blocking = T(startsWith(T.Status, "duplicate") | startsWith(T.Status, "error"), :);
            if ~isempty(blocking)
                error('EphysPipeline:PlanInvalid', 'The plan has %d blocking row(s):\n%s', height(blocking), ...
                    strjoin(blocking.Step + " " + blocking.Dataset + ": " + blocking.Status + " " + blocking.Note, newline));
            end
            noted = T(contains(T.Note, "are left out of the ICA model"), :);   % icaProblems' note: once per dataset
            [~, one] = unique(noted.Key, 'stable');
            for r = reshape(one, 1, [])
                obj.log("[plan] %s: %s", noted.Dataset(r), noted.Note(r));
            end
        end

        function [f, source] = probeFor(obj, d)
            %probeFor  The probe file dataset D is sorted with.
            %   Its own ProbeFile (from its manifest), else - with
            %   Probe.AutoAssign - the first probe rule matching its subject
            %   (probeRule), else the config's Probe.DefaultProbeFile, read at
            %   each call, so an edited default applies at once; "" for none.
            %   SOURCE is "own", "rule", "default" or "". A rule's probe is
            %   assigned to D (and saved) by checkProbes / assignProbeRules; the
            %   default only with Probe.WriteDefaultToManifest.
            [f, source] = EphysPipeline.resolveProbe(obj.Config.Probe, d);
        end

        function run = activeRun(obj, d)
            %activeRun  A sort run for dataset D that is queued or still going, [] when none.
            %   Looks through PriorRuns and LaunchedRuns for a run writing into
            %   one of D's sort run folders (resultsDir: kilosort4 or
            %   si_<sorter>, in D's output folder, beside the .bin every
            %   sorter reads) that is not done: queued, or running by its
            %   status file (EphysDataset.sortRunState; sortRunLive also counts a
            %   run whose process is gone as ended). runSorting skips such
            %   a dataset, whichever sorter the config has now.
            run = [];
            runs = [obj.PriorRuns(:); obj.LaunchedRuns(:)];
            if isempty(runs); return; end
            parents = arrayfun(@(r) string(fileparts(char(r.resultsDir))), runs);
            mine = runs(EphysDataset.pathKey(parents) == EphysDataset.pathKey(string(d.outputFolder())));
            for r = reshape(mine, 1, [])
                if ~r.done && (r.queued || sortRunLive(string(r.statusFile)) == "running")
                    run = r;
                    return
                end
            end
        end

        function log(obj, fmt, varargin)
            %log  Send one line to LogFcn.
            if isempty(obj.LogFcn); return; end
            if nargin > 2
                msg = sprintf(fmt, varargin{:});
            else
                msg = char(string(fmt));
            end
            obj.LogFcn(string(msg));
        end

        function progress(obj, step, dataset, index, count, done, total, message)
            %progress  Notify ProgressFcn; throws EphysPipeline:Canceled after cancel().
            %   It also advances the run's output transfer, twice a second at
            %   most, so the copies go on while the steps work.
            if obj.CancelRequested
                error('EphysPipeline:Canceled', 'Canceled by user.');
            end
            obj.pollTransfer();
            obj.pollHeldSorts();
            for held = obj.LockedDatasets   % the run locks stay live while the run reports progress
                RunLock.touch(held, "run");
            end
            if ~isempty(obj.ProgressFcn)
                evt = struct('step', string(step), 'dataset', string(dataset), 'index', index, ...
                    'count', count, 'done', done, 'total', total, 'message', string(message));
                obj.ProgressFcn(evt);
            end
        end

        function p = provenance(obj)
            %provenance  What the outputs of this pipeline record (ephysProvenance).
            %   P = pipe.provenance() is the code version, MATLAB, host and
            %   user, the config (EphysPipelineConfig.toStruct) and, inside
            %   run(), the run id. Every step passes it to the writers
            %   (Provenance=), so each output and the run record agree. It
            %   is made once and kept until the config changes or the next
            %   run() starts.
            if isempty(obj.Provenance)
                obj.Provenance = ephysProvenance(Config=obj.Config);
            end
            p = obj.Provenance;
        end

        function p = provenanceFor(obj, step, d)
            %provenanceFor  provenance() with the hash of the options STEP runs with on dataset D.
            %   P = pipe.provenanceFor(STEP, D) is what a step passes its
            %   writer as Provenance=: the writer records P.optionsHash
            %   (stepHash) as options_hash in the output's Processing
            %   record, which plan() compares with the config as it stands.
            p = obj.provenance();
            p.optionsHash = obj.stepHash(step, d);
        end

        function file = writeRunRecord(obj, steps, started, outcome, failure)
            %writeRunRecord  Write the run record of a run() (see run, file-formats.md).
            %   FILE = pipe.writeRunRecord(STEPS, STARTED, OUTCOME, FAILURE)
            %   writes <OutputRoot or Root>/pipeline_runs/<runId>_<name>.json:
            %   schema ephys-pipeline-run/1, the run id, the outcome
            %   ("finished" | "canceled" | "failed", with the error), when it
            %   started and finished, the steps, the datasets (key, name,
            %   tags, variables as a struct of values, folders), the code and
            %   machine (provenance), the config and the Results rows, and
            %   labEvents: the steps' records this run wrote (dataset key,
            %   kind, event_id: their ids in the lab database). A
            %   record that cannot be written is a warning
            %   (EphysPipeline:RunRecord), never an error: the run's outputs
            %   are already on disk.
            file = "";
            try
                prov = obj.provenance();
                root = obj.Project.OutputRoot;
                if root == ""; root = obj.Project.Root; end
                name = regexprep(char(obj.Config.Name), '[^\w\-]', '_');
                if isempty(name); name = 'pipeline'; end
                file = string(fullfile(root, "pipeline_runs", prov.runId + "_" + name + ".json"));
                finished = datetime('now');
                ds = obj.Project.Datasets(obj.DatasetIdx);
                dsets = cell(1, numel(ds));
                for k = 1:numel(ds)
                    dsets{k} = struct('key', string(EphysPipelineConfig.datasetKey(obj.Project.Root, ds(k).Folder)), ...
                        'name', ds(k).Name, 'tags', {ds(k).Tags}, 'variables', DatasetVariables.values(ds(k).Variables), 'folder', ds(k).Folder, 'outputFolder', string(ds(k).outputFolder()));
                end
                runs = cell(1, numel(obj.LaunchedRuns));
                for k = 1:numel(obj.LaunchedRuns)
                    r = obj.LaunchedRuns(k);
                    runs{k} = struct('name', string(r.Name), 'resultsDir', string(r.resultsDir), 'device', string(r.device));
                end
                rec = struct();
                rec.schema = "ephys-pipeline-run/1";
                rec.runId = prov.runId;
                rec.name = obj.Config.Name;
                rec.outcome = string(outcome);
                rec.error = "";
                if ~isempty(failure)
                    rec.error = string(failure.identifier) + ": " + string(failure.message);
                end
                rec.started = string(started, "yyyy-MM-dd'T'HH:mm:ss");
                rec.finished = string(finished, "yyyy-MM-dd'T'HH:mm:ss");
                rec.seconds = seconds(finished - started);
                rec.steps = cellstr(steps);
                rec.datasets = dsets;
                rec.results = num2cell(table2struct(obj.Results)).';
                rec.backgroundRuns = runs;
                rec.script = obj.ScriptFile;
                rec.labEvents = EphysPipeline.labEvents(ds, prov.runId);
                rec.provenance = rmfield(prov, 'config');
                rec.config = obj.Config.toStruct();
                writeJsonFile(file, rec, NonFinite="string");
            catch ME
                warning('EphysPipeline:RunRecord', 'The run record could not be written (%s): %s', file, ME.message);
                file = "";
            end
        end

        function file = writeScript(obj, steps)
            %writeScript  Save the config's standalone script in the project root.
            %   FILE = pipe.writeScript(STEPS) writes <Root>/pipeline_<name>.m
            %   (scriptFileFor): EphysPipelineScript.standalone of the config,
            %   every setting written out, so the file holds what the run
            %   used even when the config is not saved to a file. run()
            %   calls it before the first step when Project.SaveScript is on
            %   (not for a dry run). Its header names the run ("% Saved by
            %   EphysPipeline.run, run <runId>": the id the run record and
            %   every output of the run carry; called outside a run, "% Saved
            %   by EphysPipeline.writeScript, outside a run"). STEPS are the
            %   steps of that run, and when they are not the config's enabled
            %   steps the header says so (the script runs the enabled steps).
            %   Each run replaces the file writeScript saved before; a file of
            %   that name it did not save (no "% " + ScriptMarker line in its
            %   header) is left as it is (warning EphysPipeline:ScriptExists).
            %   A script that cannot be written is a warning
            %   (EphysPipeline:Script), never an error. FILE is "" when
            %   nothing was saved.
            arguments
                obj (1,1) EphysPipeline
                steps (1,:) string = obj.Config.enabledSteps()
            end
            file = "";
            try
                file = EphysPipeline.scriptFileFor(obj.Project.Root, obj.Config.Name);
                if isfile(file) && ~EphysPipeline.isSavedScript(file)
                    warning('EphysPipeline:ScriptExists', ...
                        '%s is not a script a pipeline run saved; it is left as it is, and this run''s script is not saved.', file);
                    file = "";
                    return
                end
                prov = obj.provenance();
                if prov.runId ~= ""
                    note = EphysPipeline.ScriptMarker + ".run, run " + prov.runId + " (Project.SaveScript is on).";
                else
                    note = EphysPipeline.ScriptMarker + ".writeScript, outside a run.";
                end
                note(end+1) = "The next run of this config replaces this file: copy it to keep changes.";
                enabled = obj.Config.enabledSteps();
                if ~isequal(steps, enabled)
                    note(end+1) = "That run ran " + strjoin(steps, ", ") + " only; this script runs the enabled steps (" + ...
                        strjoin(enabled, ", ") + ").";
                end
                EphysPipelineScript.standalone(obj.Config, File=file, Note=note);
            catch ME
                warning('EphysPipeline:Script', 'The pipeline script could not be saved (%s): %s', file, ME.message);
                file = "";
            end
        end

        function addResult(obj, step, dataset, status, message, output, seconds)
            %addResult  Append one row to Results.
            if nargin < 7; seconds = 0; end
            if nargin < 6; output = ""; end
            obj.Results(end+1, :) = {string(step), string(dataset), string(status), ...
                string(message), string(output), seconds};
            if startsWith(string(status), "error") || (string(status) == "canceled" && seconds > 0)
                obj.captureFailure(step, dataset, status, message, seconds);   % for the lab database
            end
            if obj.TransferStep && ~startsWith(string(step), "transfer")
                try
                    obj.transferOutputs(Rows=height(obj.Results), Close=false, Wait=false);   % its outputs, at once
                catch ME
                    obj.log("[transfer] %s: not queued: %s", string(dataset), ME.message);
                end
            end
        end

        function captureFailure(obj, step, dataset, status, message, seconds)
            %captureFailure  A step that failed on DATASET, or was canceled while it ran, for the lab database.
            %   The steps that write files only (artifacts, sorting,
            %   signals, spikes, the behavior file, export); never an error.
            kinds = struct("artifacts", "artifacts", "sorting", "sorting", "signals", "signals", ...
                "spikes", "spikes", "behavior_file", "behavior", "export_nwb", "nwb");
            key = matlab.lang.makeValidName(replace(string(step), ":", "_"));
            if ~isfield(kinds, key) || ~LabCapture.enabled(); return; end
            try
                ds = obj.Project.Datasets([obj.Project.Datasets.Name] == string(dataset));
                if isempty(ds); return; end
                section = EphysPipelineConfig.StepSections(EphysPipelineConfig.StepNames == ...
                    extractBefore(string(step) + ":", ":"));
                par = struct();
                cs = obj.Config.toStruct();
                if ~isempty(section) && isfield(cs, section); par = cs.(section); end
                outcome = "failed";
                if string(status) == "canceled"; outcome = "canceled"; end
                prov = obj.Provenance;
                runId = "";
                if isstruct(prov) && isfield(prov, 'runId'); runId = string(prov.runId); end
                LabCapture.failure(ds(1), kinds.(key), Outcome=outcome, Message=string(message), ...
                    Seconds=seconds, Parameters=par, Provenance=prov, RunId=runId);
            catch ME
                obj.log("Lab database: the failed %s step of %s was not recorded (%s).", string(step), ...
                    string(dataset), ME.message);
            end
        end

        function pollTransfer(obj)
            %pollTransfer  Advance the run's output transfer (twice a second at most).
            X = obj.Transfer;
            if isempty(X) || X.Done; return; end
            if ~isempty(obj.TransferTick) && toc(obj.TransferTick) < 0.5; return; end
            obj.TransferTick = tic;
            try
                X.poll();
            catch ME
                obj.log("[transfer] %s", ME.message);
            end
        end

        function updateResult(obj, step, dataset, output, status, message, addSeconds)
            %updateResult  Restate the Results row of STEP x DATASET x OUTPUT.
            %   For work that ends after its step has returned, such as a
            %   background Kilosort4 run: the last matching row takes STATUS
            %   and MESSAGE, and ADDSECONDS (default 0) is added to its
            %   Seconds. Without a matching row nothing changes. See
            %   restateResult.
            if nargin < 7; addSeconds = 0; end
            obj.Results = EphysPipeline.restateResult(obj.Results, step, dataset, output, ...
                status, message, addSeconds);
        end

        function logParallel(obj, step)
            %logParallel  One log line per step when the Parallel section is on.
            P = obj.Config.Parallel;
            if ~P.Enabled; return; end
            if isnan(P.MaxWorkers); w = "auto"; else; w = string(P.MaxWorkers); end
            obj.log("[%s] parallel: chunks on the process pool (MaxWorkers=%s)", step, w);
        end

        function ds = selected(obj, idx)
            %selected  The selected datasets (or the given indices).
            if nargin < 2 || isempty(idx); idx = obj.DatasetIdx; end
            ds = obj.Project.Datasets(idx);
        end

        function f = outputPathFor(obj, step, d)
            %outputPathFor  Where a step writes for dataset D.
            %   Blank OutputDir settings mean the dataset's output folder
            %   (<OutputRoot>/<Name>, or the recording folder without an
            %   output root). "signals" gives one file per ticked signal type
            %   when Signals.SeparateFiles (see EphysDataset.signalFiles);
            %   "signals:base" is the name those are derived from.
            c = obj.Config;
            switch string(step)
                case "signals:base"
                    f = fullfile(dirOr(c.Signals.OutputDir, d), d.Name + string(c.Signals.Suffix) + ".mat");
                case "signals"
                    f = obj.outputPathFor("signals:base", d);
                    types = EphysPipelineConfig.signalTypes(c.Signals);   % LFP MUA SPIKE AUX CSD, those ticked
                    if c.Signals.SeparateFiles && ~isempty(types)
                        f = EphysDataset.signalFiles(f, types);
                    end
                case "spikes"
                    f = fullfile(dirOr(c.Spikes.OutputDir, d), d.Name + string(c.Spikes.Suffix) + ".mat");
                case "export:nwb"
                    f = fullfile(dirOr(c.Export.OutputDir, d), d.Name + ".nwb");
                case "sorting"
                    f = string(d.sortRunDir(c.Sorting.Sorter));
                case "artifacts"
                    f = EphysPipeline.artifactsFile(d);
                case "behavior"
                    f = fullfile(d.outputFolder(), d.Name + "_behavior.mat");
                otherwise
                    f = "";
            end
            f = string(f);
            function p = dirOr(setting, d)
                if strlength(strtrim(string(setting))) == 0
                    p = string(d.outputFolder());
                else
                    p = string(setting);
                end
            end
        end

        function f = exportExtractFiles(obj, d)
            %exportExtractFiles  The extract files the Export step reads for dataset D.
            %   The Signals step's files (outputPathFor "signals"), or - with
            %   Signals.SeparateFiles and a non-empty Export.Signals - only the
            %   <Name><Suffix>_<TYPE>.mat files of those signal types. An _AUX
            %   or _CSD file that was never written is left out
            %   (recordedSignalFiles).
            c = obj.Config;
            if c.Signals.SeparateFiles && ~isempty(c.Export.Signals)
                f = EphysDataset.signalFiles(obj.outputPathFor("signals:base", d), upper(c.Export.Signals));
            else
                f = obj.outputPathFor("signals", d);
            end
            f = EphysDataset.recordedSignalFiles(f);
        end

        function o = outputsFor(obj, d, varargin)
            %outputsFor  DatasetOutputs for dataset D, including the step folders.
            %   OUT = pipe.outputsFor(d) is d.outputs() with the configured
            %   Signals / Spikes / Export OutputDir folders added to SearchDirs,
            %   so files written elsewhere by this config are found too. D is an
            %   EphysDataset or an index into Project.Datasets; further
            %   Name=Value options go to DatasetOutputs.
            %
            %   See also DatasetOutputs, EphysDataset.outputs.
            if isnumeric(d); d = obj.Project.Datasets(d); end
            o = d.outputs('SearchDirs', EphysPipelineConfig.outputSearchDirs(obj.Config), varargin{:});
        end

        function [acfg, msg] = analysisConfig(obj, idx)
            %analysisConfig  The Analysis step's EphysAnalysisConfig, set to run on datasets IDX.
            %   [ACFG, MSG] = pipe.analysisConfig(IDX) loads
            %   Analysis.ConfigFile (EphysPipelineConfig.loadAnalysisConfig)
            %   and replaces its Source by this project and the keys of
            %   datasets IDX (indices into Project.Datasets; default the
            %   selected ones), in that order (analysisSource). ACFG is []
            %   and MSG says why when it cannot be loaded.
            if nargin < 2; idx = obj.DatasetIdx; end
            [acfg, msg] = EphysPipelineConfig.loadAnalysisConfig(obj.Config.Analysis.ConfigFile);
            if isempty(acfg); return; end
            keys = obj.Project.datasetKeys();
            acfg.Source = EphysPipelineConfig.analysisSource(obj.Config, keys(idx));
        end

        function t = analysisTokens(obj, d)
            %analysisTokens  Dataset D's tokens for an analysis config's folder patterns.
            %   The figureFileName (Kind "folder") tokens EphysAnalysisRunner
            %   fills for D when it runs over this project: OutputFolder (D's
            %   output folder), OutputRoot (Project.OutputRoot, else Root),
            %   Root and Name.
            P = obj.Config.Project;
            root = P.OutputRoot;
            if root == ""; root = P.Root; end
            t = struct('OutputFolder', string(d.outputFolder()), 'OutputRoot', root, 'Root', P.Root, 'Name', d.Name);
        end

        %% --- preflight steps ----------------------------------------------------
        function checkProbes(obj, opts)
            %checkProbes  Check each dataset's probe against its channel count.
            %   The probe is the dataset's own, else Probe.DefaultProbeFile
            %   (probeFor). With Probe.WriteDefaultToManifest the default is
            %   assigned (ProbeFile) and saved to the manifest; otherwise it
            %   is only used, never assigned, so no later manifest write
            %   records it and an edited default applies at once. Status:
            %   "ok", "no probe", "probe file missing" or "probe-channel
            %   mismatch". DryRun: the default is not saved (the note says it
            %   would be).
            arguments
                obj (1,1) EphysPipeline
                opts.Datasets (1,:) double = []
                opts.DryRun (1,1) logical = false
            end
            c = obj.Config.Probe;
            ds = obj.selected(opts.Datasets);
            for k = 1:numel(ds)
                d = ds(k);
                obj.progress("probe", d.Name, k, numel(ds), 0, 1, "checking the probe");
                t0 = tic;
                [probe, src] = obj.probeFor(d);
                note = "";
                if src == "rule"
                    if ~isfile(probe)
                        note = "probe rule, not assigned";   % a missing file is reported below, never saved
                    elseif opts.DryRun
                        note = "probe rule, would be saved to the manifest (dry run)";
                    else
                        d.ProbeFile = probe;
                        d.writeManifest();
                        note = "probe rule, saved to the manifest";
                    end
                elseif d.ProbeFile == "" && probe ~= ""
                    note = "default probe";
                    if c.WriteDefaultToManifest && opts.DryRun
                        note = "default probe, would be saved to the manifest (dry run)";
                    elseif c.WriteDefaultToManifest
                        d.ProbeFile = probe;
                        d.writeManifest();
                        note = "default probe, saved to the manifest";
                    end
                end
                [st, detail] = EphysPipeline.probeStatus(probe, d);
                parts = [note detail];
                note = strjoin(parts(parts ~= ""), "; ");
                obj.log("[probe] %s: %s %s", d.Name, st, note);
                obj.addResult("probe", d.Name, st, note, probe, toc(t0));
            end
        end

        function checkBehavior(obj, opts)
            %checkBehavior  Associate Epsych2 session files (see matchEpsychSession).
            %   With Behavior.WriteFile, every dataset that has a session
            %   afterwards (matched now or kept) also gets
            %   <outputFolder>/<Name>_behavior.mat (behaviorToMat), rewritten
            %   each run: the one file that carries the behavior data.
            %   With Behavior.PairTrials the trials are first paired, in
            %   order, with the TrialLine intervals (EphysDataset.pairTrials;
            %   the digital events are read once and cached). A reviewed
            %   pairing recorded in the manifest (its cuts) is reused while it
            %   still matches. With Behavior.AutoApprove, a pairing whose
            %   trial and interval counts match without cuts is approved
            %   ("auto-approved"; EphysDataset.autoApproveTrialPairing).
            %   Anything else is recorded as "unreviewed" and reported as
            %   "needs review", or "count mismatch" when the numbers of
            %   trials and intervals differ (a "behavior:pairing" result row,
            %   and a WARNING log line; resolve it on the app's Trials tab).
            %   The pairing columns are written into the behavior file either
            %   way, with the derived events of Behavior.DerivedEvents
            %   (deriveEvents; an existing extract's events follow, see
            %   EphysDataset.writeExtractEvents).
            %
            %   An associated session is kept unless Behavior.Overwrite, also
            %   while its file is not there ("behavior file missing": a disk or
            %   share that is not connected), so no other session replaces it.
            %   With Behavior.Search off, SearchDirs is not searched and
            %   nothing is matched: only the sessions already associated (by
            %   hand, or the one in the recording folder) are paired and
            %   written, and a dataset without one is reported "no session".
            %   DryRun: sessions are matched, but nothing is associated,
            %   paired or written; "dry run" rows say what would be.
            %
            %   A TDT block without an Epsych2 session whose TrialLine is one
            %   of its epoc stores is paired and written from its epocs
            %   (EphysDataset.behaviorSource "epocs"): the association row
            %   still reports the Epsych2 outcome, and the pairing is approved
            %   automatically ("auto-approved"), the epocs and the trial line
            %   being the same events.
            arguments
                obj (1,1) EphysPipeline
                opts.Datasets (1,:) double = []
                opts.DryRun (1,1) logical = false
            end
            c = obj.Config.Behavior;
            ds = obj.selected(opts.Datasets);
            if c.Search
                T = findEpsychSessions(c.SearchDirs);
                obj.log("[behavior] %d Epsych2 session file(s) under %s", height(T), strjoin(c.SearchDirs, "; "));
            else
                obj.log("[behavior] no search (Behavior.Search is off): the associated sessions only");
            end
            for k = 1:numel(ds)
                d = ds(k);
                obj.progress("behavior", d.Name, k, numel(ds), 0, 1, "Epsych2 session");
                t0 = tic;
                session = d.BehaviorFile;
                if session == "" && ~c.Search
                    obj.log("[behavior] %s: no associated session", d.Name);
                    obj.addResult("behavior", d.Name, "no session", ...
                        "no session associated (Behavior.Search is off: associate one by hand)", "", toc(t0));
                elseif session ~= "" && (~c.Overwrite || ~c.Search)
                    if isfile(session)
                        obj.addResult("behavior", d.Name, "associated", "kept existing association", session, toc(t0));
                    else
                        obj.log("[behavior] %s: the associated session file is not there: %s", d.Name, session);
                        obj.addResult("behavior", d.Name, "behavior file missing", ...
                            "the association is kept while its file is not there (Behavior.Overwrite re-matches)", session, toc(t0));
                    end
                else
                    m = matchEpsychSession(T, d, Match=c.Match, MaxStartOffsetMin=c.MaxStartOffsetMin);
                    msg = m.reason;
                    if m.file ~= "" && opts.DryRun
                        st = "dry run";
                        msg = "would associate it (" + m.method + "): " + m.reason;
                        session = m.file;
                    elseif m.file ~= ""
                        d.BehaviorFile = m.file;
                        d.writeManifest();
                        st = "matched (" + m.method + ")";
                        session = m.file;
                    elseif m.ambiguous
                        st = "ambiguous";
                    else
                        st = "unmatched";
                    end
                    obj.log("[behavior] %s: %s - %s", d.Name, st, msg);
                    obj.addResult("behavior", d.Name, st, msg, m.file, toc(t0));
                end
                if session == ""
                    % No Epsych2 session: a TDT block's epocs can give the trials.
                    src = ""; store = "";
                    try
                        [src, store] = d.behaviorSource();
                    catch ME
                        obj.log("[behavior] %s: the epoc trials could not be checked: %s", d.Name, ME.message);
                    end
                    if src ~= "epocs"; continue; end
                    obj.log("[behavior] %s: no Epsych2 session; the trials are the epocs of %s", d.Name, store);
                elseif ~isfile(session)
                    continue
                end
                out = obj.outputPathFor("behavior", d);
                if opts.DryRun
                    if c.PairTrials
                        obj.addResult("behavior:pairing", d.Name, "dry run", ...
                            "would pair the trials with the " + c.TrialLine + " intervals", d.manifestFile(), 0);
                    end
                    if c.WriteFile
                        obj.addResult("behavior:file", d.Name, "dry run", "would write the behavior file", out, 0);
                    end
                    continue
                end
                P = [];
                if c.PairTrials
                    P = obj.pairTrialsFor(d, k, numel(ds));
                end
                if c.WriteFile
                    try
                        r = d.behaviorToMat(File=out, Overwrite=true, Pairing=P, Provenance=obj.provenance());
                        d.writeManifest();   % its processing block: how the file was made
                        msg = sprintf("%d trials", r.nTrials);
                        if ~isempty(r.derivedEvents)
                            msg = msg + "; derived events " + strjoin(r.derivedEvents, ", ");
                        end
                        if ~isempty(r.extractFiles)
                            msg = msg + "; the extract's events updated";
                        end
                        obj.log("[behavior] %s: wrote %s (%s)", d.Name, r.file, msg);
                        obj.addResult("behavior:file", d.Name, "done", msg, r.file, r.seconds);
                        for m = r.derivedFailed
                            obj.log("[behavior] %s: WARNING %s", d.Name, m);
                            obj.addResult("behavior:derived", d.Name, "left out", m, r.file, 0);
                        end
                    catch ME
                        obj.log("[behavior] %s: ERROR writing %s: %s", d.Name, out, ME.message);
                        obj.addResult("behavior:file", d.Name, "error", string(ME.message), out, 0);
                    end
                end
            end
        end

        function P = pairTrialsFor(obj, d, k, n)
            %pairTrialsFor  Pair D's trials, record the result, report it.
            %   A new result is recorded as unreviewed, or approved when
            %   Behavior.AutoApprove is on and its counts match. Returns the
            %   pairTrials struct, or [] when pairing failed.
            t0 = tic;
            P = [];
            try
                cb = @(i, nFiles, name) obj.progress("behavior", d.Name, k, n, i - 1, nFiles, ...
                    "reading digital events: " + string(name));
                P = d.pairTrials(ProgressFcn=cb, Warn=false);
                if obj.Config.Behavior.AutoApprove
                    P = d.autoApproveTrialPairing(P);
                end
                if ~P.recorded
                    % "unreviewed", or "approved" for trials from a TDT block's epocs
                    d.setTrialPairing(P, P.status, Auto=P.autoApproved);
                end
                if P.status ~= "approved"
                    st = "needs review";
                elseif P.autoApproved
                    st = "auto-approved";
                else
                    st = "approved";
                end
                msg = P.summary;
                if P.stale
                    msg = msg + " (the recorded pairing no longer matched and its cuts were dropped)";
                end
                if P.countMismatch
                    if st ~= "approved"; st = "count mismatch"; end
                    obj.log("[behavior] %s: WARNING %s", d.Name, strjoin(P.warnings, " "));
                    msg = msg + " - " + strjoin(P.warnings, " ");
                end
                obj.log("[behavior] %s: pairing %s - %s", d.Name, st, msg);
                obj.addResult("behavior:pairing", d.Name, st, msg, d.manifestFile(), toc(t0));
            catch ME
                if strcmp(ME.identifier, 'EphysPipeline:Canceled'); rethrow(ME); end
                st = "error";
                if strcmp(ME.identifier, 'pairEpsychTrials:NoTrialLine'); st = "no trial line"; end
                obj.log("[behavior] %s: pairing %s: %s", d.Name, upper(st), ME.message);
                obj.addResult("behavior:pairing", d.Name, st, string(ME.message), "", toc(t0));
            end
        end

        %% --- artifacts ----------------------------------------------------------------
        function runArtifacts(obj, opts)
            %runArtifacts  Compute (and cache) the artifact intervals of each dataset.
            %   See artifactIntervalsFor. DryRun: nothing is read or written;
            %   a "dry run" row says what would be done.
            arguments
                obj (1,1) EphysPipeline
                opts.Datasets (1,:) double = []
                opts.DryRun (1,1) logical = false
            end
            ds = obj.selected(opts.Datasets);
            n = numel(ds);
            if n > 0 && ~opts.DryRun; obj.logParallel("artifacts"); end
            for k = 1:n
                obj.artifactsOf(ds(k), k, n, opts.DryRun);
            end
            if obj.CancelRequested
                error('EphysPipeline:Canceled', 'Canceled by user.');
            end
        end

        function [iv, source, summary] = artifactIntervalsFor(obj, d, report, opts)
            %artifactIntervalsFor  Artifact intervals for D: the manual periods plus the automatic detection.
            %   The automatic detection alone is cached
            %   (<outputFolder>/<Name>_artifacts.json, when
            %   Artifacts.CacheIntervals) and kept for the rest of the run
            %   (until reset), keyed by a fingerprint of what decides it
            %   (artifactFingerprint): the schema, the detector settings,
            %   the channels of the common reference (settled first,
            %   EphysDataset.prepareReference), ExcludeChannels, the
            %   recording files and, while ICA.Enabled is on, the ICA
            %   components taken out (the model and the choice settled
            %   first, prepareICAFor); a change to any of them detects again.
            %   The reference, ICA and the line noise count only while they
            %   are placed before "Detection" in Denoise.Order: the
            %   detection reads the recording as those steps leave it
            %   (EphysDataset.configBefore), and ICA placed after it is
            %   neither settled nor read here.
            %   cachedDetection asks whether the cache matches without
            %   detecting. The bounds moved by hand
            %   (d.ArtifactAdjustments, EphysDataset.adjustArtifacts) are
            %   applied and the manual periods merged in on every call
            %   (EphysDataset.mergeIntervals), so moving a bound on the
            %   Artifacts tab or marking a period on its plot needs
            %   no new detection. Schema 3: half-open
            %   [tStart tEnd) intervals of the automatic detection. SOURCE is
            %   "computed", "cache", "reused" (detected earlier in this run) or
            %   the manual-only note. REPORT(done, total, message) hears how
            %   far a detection is, so the step that needs the intervals can
            %   report it as its own progress; by default it goes out as the
            %   artifacts step on dataset 1 of 1.
            %
            %   artifactIntervalsFor(D, REPORT, Always=true) detects, and
            %   keeps the detection in the cache file, whatever
            %   Artifacts.Enabled and CacheIntervals say: as with both on
            %   (the precompute after a copy, SessionPrecompute). D's
            %   ArtifactConfig is the config's own all the same (Enabled as
            %   it is), so what D does with it after, its ICA fit above all,
            %   is what a run with this config does.
            %
            %   artifactIntervalsFor(D, REPORT, Refresh=true) reads the
            %   recording again, whatever is kept (earlier in this run, or in
            %   the cache file), and keeps what it finds in their place (the
            %   app's Rerun denoising). The ICA model is prepareICA's to
            %   refit, not this option's.
            %
            %   [IV, SOURCE, SUMMARY] = ... also gives the detection as
            %   EphysDataset.analyzeArtifacts returns it (per channel; its
            %   intervals the automatic ones, before the bounds moved by hand
            %   and the manual periods) when SOURCE is "computed"; else [].
            %
            %   D holds the detection it gives (EphysDataset.holdDetection),
            %   so while the detection is placed before a step that acts,
            %   the reads that fill its periods there take it without
            %   detecting again (EphysDataset.fillPeriods).
            arguments
                obj (1,1) EphysPipeline
                d (1,1) EphysDataset
                report = []
                opts.Always (1,1) logical = false
                opts.Refresh (1,1) logical = false
            end
            summary = [];
            if isempty(report)
                report = @(done, total, msg) obj.progress("artifacts", d.Name, 1, 1, done, total, msg);
            end
            a = obj.Config.Artifacts;
            keep = a.CacheIntervals || opts.Always;   % the cache file read and written
            acfg = EphysPipeline.detectionConfig(obj.Config);
            d.ArtifactConfig = acfg;
            if ~acfg.Enabled && ~opts.Always
                iv = d.artifactIntervals(IncludeAuto=false);
                source = "manual periods only (auto-detection off)";
                return
            end
            acfg.Enabled = true;   % detected, and recorded, as with it on
            % Detection reads the recording as the steps placed before it in
            % Denoise.Order leave it (SEEN: those after it off). With
            % ICA among them it runs on the ICA-denoised signal: the ICA
            % model and the components taken out are settled first, so the
            % fingerprint holds them; a fit is reported in the first quarter
            % of the detection's progress. ICA placed after the detection is
            % not read here (its fit leaves these periods out instead).
            seen = EphysDataset.configBefore(acfg, "Detection");
            icaLo = 0;
            if seen.ICA.Enabled
                icaLo = 0.25 * obj.prepareICAFor(d, report, [0 0.25]);
            end
            % With a reference among them it runs on the common-referenced
            % signal: the channels the reference leaves out are settled
            % first (nothing to do without a reference; the bad channels
            % are settled either way), so the fingerprint holds those it is
            % taken over.
            if d.prepareReference()
                obj.log("[artifacts] %s: common reference leaves out suggested channel(s) [%s]", ...
                    d.Name, EphysDataset.formatChannelList(d.ReferenceExclude));
            end
            schema = EphysPipeline.ArtifactsSchema;
            [key, fp] = EphysPipeline.detectionKey(obj.Config, d);
            cacheFile = obj.outputPathFor("artifacts", d);
            source = "";
            if ~opts.Refresh && isKey(obj.Detections, key)
                auto = obj.Detections(key);
                source = "reused";
                how = "detected earlier in this run";
            elseif ~opts.Refresh && keep && isfile(cacheFile)
                c = readJsonFile(cacheFile, ErrorOnFail=false);
                if isstruct(c) && all(isfield(c, {'fingerprint', 'intervals'})) && string(c.fingerprint) == fp
                    auto = double(reshape(c.intervals, [], 2));
                    source = "cache";
                    how = "from cache";
                    % The detection the steps take, for the manifest: the
                    % settings the fingerprint holds, the reference as
                    % configured (its channels settled above), as the
                    % detection reads it (the steps placed before it).
                    ref = struct('mode', char(seen.Reference), 'channels', double.empty(1, 0));
                    if string(seen.Reference) ~= "none"; ref.channels = d.referenceChannels(); end
                    if seen.LocalReference
                        ref.local = d.LocalReferenceMap;   % subtracted first, as referenceInfo records it
                    end
                    if seen.ICA.Enabled && d.icaOn()
                        ref.ica = d.icaRecord();   % taken out before both, as referenceInfo records it
                    end
                    created = "";
                    if isfield(c, 'created'); created = string(c.created); end
                    d.recordDetection(EphysDataset.detectionSettings(seen), auto, ref, ...
                        File=cacheFile, Created=created, Capture=false);   % written by an earlier run
                    d.writeManifest();
                end
            end
            if source == ""
                lo = icaLo;   % after an ICA fit, the detection's progress takes the rest
                cb = @(i, nChunks, name) report(lo + (1 - lo) * (i - 1) / max(nChunks, 1), 1, "detecting: " + string(name));
                popt = namedargs2cell(EphysPipelineConfig.parallelOptions(obj.Config.Parallel));
                detectStarted = datetime('now', 'TimeZone', 'local');
                [auto, detected] = d.artifactIntervals('IncludeAuto', true, 'IncludeManual', false, 'ProgressFcn', cb, ...
                    'CommonModeUnreferenced', acfg.CommonModeUnreferenced, 'CommonModeThreshold', acfg.CommonModeThreshold, popt{:});
                source = "computed";
                how = "computed";
                recorded = isstruct(d.Processing.artifacts);   % by artifactIntervals, when it detected
                if isstruct(detected.summary)
                    summary = cachedSummary(rmfield(detected.summary, ...
                        intersect(fieldnames(detected.summary), {'intervals', 'nIntervals'})), auto);
                end
                if keep
                    c = struct('schema', schema, 'dataset', d.Name, ...
                        'fingerprint', fp, 'intervals', auto, 'nIntervals', size(auto, 1), ...
                        'created', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
                    if isstruct(detected.summary)
                        % What the Artifacts tab shows of a detection (its
                        % per-channel table): cachedDetection gives it back.
                        c.summary = rmfield(detected.summary, intersect(fieldnames(detected.summary), {'intervals', 'nIntervals'}));
                    end
                    writeJsonFile(cacheFile, c);
                end
                if recorded
                    % The detection's record again, now with its run and the
                    % file it is cached in (setProcessing: the file is one this
                    % run wrote, for the lab database).
                    r = d.Processing.artifacts;
                    r.run_id = string(obj.provenance().runId);
                    if keep; r.file = string(cacheFile); end
                    r.event_id = "";
                    d.setProcessing("artifacts", r, StartedAt=detectStarted, Provenance=obj.provenance());
                end
                d.writeManifest();   % its artifacts and processing blocks now hold this detection
            end
            obj.Detections(key) = auto;
            d.holdDetection(auto);   % for the reads that fill the periods at Detection's place (EphysDataset.fillPeriods)
            [adj, moved] = d.adjustArtifacts(auto);
            iv = EphysDataset.mergeIntervals([d.ManualArtifacts; adj]);
            movedNote = "";
            if any(moved)
                movedNote = sprintf(" (%d with bounds moved by hand)", nnz(moved));
            end
            obj.log("[artifacts] %s: %d interval(s) %s%s, %d manual period(s)%s", d.Name, size(auto, 1), how, ...
                movedNote, size(d.ManualArtifacts, 1), coverageNote(iv, d));
        end

        function worked = prepareICAFor(obj, d, report, span)
            %prepareICAFor  Dataset D's ICA model and components (ICA.Enabled) before a step reads it.
            %   WORKED = pipe.prepareICAFor(D, REPORT, SPAN) is
            %   EphysDataset.prepareICA, with REPORT(fraction, 1, message)
            %   hearing the fit, FRACTION going through SPAN ([lo hi],
            %   default [0 1]) of the caller's share: the fit is the
            %   progress of the step that reads the dataset first, its bar
            %   moving. D's bad channels are settled first (prepareBadChannels): the model
            %   is fitted on the channels they leave. A model
            %   fitted or read from <Name>_ica.mat is logged, with the
            %   components taken out and whether they were chosen by hand
            %   or suggested (Selection "auto": icaSuggest, for a dataset
            %   never reviewed); a changed choice is logged too. WORKED is
            %   true when the model was fitted here (its progress reported),
            %   so the caller's next progress starts after SPAN; false when
            %   nothing was done: ICA is off, D held the model or it was
            %   read. A dataset a run must not read (icaProblems: Selection
            %   "manual" and its components never chosen, a choice made on
            %   another model, no random access) stops the step on it,
            %   before and after the fit (requireICA; plan() shows it as
            %   "error: ICA"). While the automatic detection is placed
            %   before ICA in Denoise.Order, a fit leaves out the periods it
            %   finds: they are taken from artifactIntervalsFor (its cache,
            %   or a detection the artifacts step then reuses), only when a
            %   model is fitted.
            %
            %   See also EphysDataset.prepareICA, EphysDataset.icaProblems,
            %   EphysPipeline.requireICA.
            if nargin < 4; span = [0 1]; end
            worked = false;
            if ~d.icaOn()
                return
            end
            % The channels fitted leave out the bad channels in force: settled
            % first, so a model held from before they were (ICAState) is not
            % taken here and fitted again at the step's first read, under a
            % key the step's options hash (stepHash) would not hold.
            d.prepareBadChannels();
            EphysPipeline.requireICA(d);
            before = d.ICAState;
            choice = {d.ICARemove, d.ICARemoveSource, d.ICAModelKey};
            t0 = tic;
            fitReport = @(done, total, msg) report(span(1) + (span(2) - span(1)) * done / max(total, 1), 1, msg);
            % The periods a fit leaves out while the detection comes before
            % ICA: the run's own detection (cached), asked only for a fit.
            st = d.prepareICA(ProgressFcn=fitReport, ArtifactPeriods=@() obj.artifactIntervalsFor(d, fitReport));
            EphysPipeline.requireICA(d);   % a model fitted again voids the choice made on the one before
            made = ~isequaln(before, d.ICAState);   % isequaln: a model holds NaN (artifactRatio without manual periods, iterations)
            if made
                worked = toc(t0) >= st.seconds;   % a model read from <Name>_ica.mat took longer once, when it was fitted
                how = string(st.method);
                if isfield(st, 'options') && isfield(st.options, 'Device') && st.options.Device == "gpu"
                    how = how + " on the GPU";    % icaFit's Device as run (a model fitted before the option has none)
                end
                obj.log("[ica] %s: ICA model over %d channel(s), %d component(s) (%s; fitted in %.1f s, kept in %s_ica.mat)", ...
                    d.Name, numel(st.channels), st.nComponents, how, st.seconds, d.Name);
            end
            if made || ~isequal(choice, {d.ICARemove, d.ICARemoveSource, d.ICAModelKey})
                obj.log("[ica] %s: %s", d.Name, EphysPipeline.icaChoiceText(d));
            end
        end

        function [iv, source] = artifactIntervalsForStep(obj, d, applyAuto, report)
            %artifactIntervalsForStep  Manual + (optionally cached auto) intervals.
            %   REPORT and SOURCE as in artifactIntervalsFor; SOURCE is
            %   "manual" when the automatic detections do not apply.
            if applyAuto
                [iv, source] = obj.artifactIntervalsFor(d, report);
            else
                iv = d.artifactIntervals(IncludeAuto=false);
                source = "manual";
            end
        end
    end

    methods (Access = private)
        function artifactsOf(obj, d, k, n, dryRun)
            %artifactsOf  The artifacts step on one dataset, D (K of N), and its result row.
            %   runArtifacts calls it for each dataset, and runSorting
            %   (Artifacts=true) just before it sorts each one. A
            %   failure, or a cancel during the detection, is recorded in
            %   the row ("error", "canceled"), never thrown.
            if obj.CancelRequested
                obj.addResult("artifacts", d.Name, "canceled", "not run");
                return
            end
            t0 = tic;
            if dryRun
                A = obj.Config.Artifacts;
                out = obj.outputPathFor("artifacts", d);
                if ~A.Enabled
                    what = "would use the manual periods only (auto-detection off)";
                elseif A.CacheIntervals && isfile(out)
                    what = "would reuse the cached detection when the settings match, else detect";
                else
                    what = "would detect artifacts over the whole recording";
                end
                obj.log("[artifacts] %s: dry run - %s", d.Name, what);
                obj.addResult("artifacts", d.Name, "dry run", what, out, toc(t0));
                return
            end
            try
                obj.progress("artifacts", d.Name, k, n, 0, 1, "artifact intervals");
                [iv, src] = obj.artifactIntervalsFor(d, ...
                    @(done, total, msg) obj.progress("artifacts", d.Name, k, n, done, total, msg));
                obj.addResult("artifacts", d.Name, "done", sprintf("%d interval(s), %s", size(iv, 1), src), ...
                    obj.outputPathFor("artifacts", d), toc(t0));
            catch ME
                if strcmp(ME.identifier, 'EphysPipeline:Canceled')
                    obj.addResult("artifacts", d.Name, "canceled", "canceled during detection", "", toc(t0));
                    return
                end
                obj.log("[artifacts] %s: ERROR %s", d.Name, ME.message);
                obj.addResult("artifacts", d.Name, "error", string(ME.message), "", toc(t0));
            end
        end

        function pollHeldSorts(obj)
            %pollHeldSorts  Start the sorting runs held for a slot (every 2 s at most).
            %   runSorting (Artifacts=true) sets SortPoll while it holds
            %   prepared runs, so a slot that frees while the next dataset's
            %   artifacts are detected is taken at once. A failure is
            %   logged, never thrown into the step that reported progress.
            if isempty(obj.SortPoll); return; end
            if ~isempty(obj.SortPollTick) && toc(obj.SortPollTick) < 2; return; end
            obj.SortPollTick = tic;
            try
                obj.SortPoll();
            catch ME
                obj.log("[sorting] %s", ME.message);
            end
        end

        function stopSortPoll(obj)
            %stopSortPoll  Stop starting held sorting runs from progress() (runSorting's cleanup).
            obj.SortPoll = [];
        end
    end

    methods (Static)
        h = configHash(c, step, d)
        [write, status, message, state] = outputDecision(c, step, d, overwrite, overwriteStale)
        [write, status, message, prov] = signalsDecision(c, d, exists, prov)

        function tf = overlapSorting(cfg, steps)
            %overlapSorting  Whether run() sorts each dataset as soon as its artifacts are found.
            %   TF = EphysPipeline.overlapSorting(CFG, STEPS) is true when
            %   STEPS hold both "artifacts" and "sorting" and CFG's sorting
            %   runs in the background (Sorting.Execution "background", not
            %   Sorting.DryRun). run() (not a dry run) then takes the two
            %   steps dataset by dataset (runSorting with Artifacts=true):
            %   the first dataset's sort starts once its artifacts are found,
            %   and goes on while the next datasets' are. A blocking sort
            %   holds MATLAB, so the steps then go one after the other.
            tf = all(ismember(["artifacts" "sorting"], string(steps))) && ...
                cfg.Sorting.Execution == "background" && ~logical(cfg.Sorting.DryRun);
        end

        function applyConfigToDatasets(cfg, P)
            %applyConfigToDatasets  Push the config's shared settings onto every dataset.
            %   Sets PythonExe, CondaEnv, Sorter (Sorting.Sorter: whose run
            %   folder is the dataset's sorted output), DefaultProbeFile
            %   (fallbackProbe: the probe a dataset without its own is used
            %   with, its subject's probe rule or Probe.DefaultProbeFile,
            %   which the ICA's shanks and taper read), ArtifactConfig (the Artifacts,
            %   Reference and ICA sections, EphysPipelineConfig.artifactConfig), TrialConfig,
            %   ReaderOptions (Acquisition), OutputDir (<OutputRoot>/<Name>, or
            %   "" - outputs next to the recording - without an output root or
            %   for a dataset without its recording, whose outputs are its folder),
            %   BinDir (Sorting.BinDir: where the sorting .bin goes; "" = the
            %   output folder), BinFilter, BinHighpassHz and BinLowpassHz (Sorting.BinFilter /
            %   BinHighpassHz / BinLowpassHz: the sorting .bin written band-pass filtered), and the NamePattern and DatasetKey that label
            %   sorted units. Two
            %   recordings with the same name share <OutputRoot>/<Name>: plan()
            %   stops a run on either. A changed Acquisition section changes which
            %   folders are recordings (Open Ephys modes): rescan the project
            %   (EphysProject.discover) for that. Never touches
            %   the per-dataset manifest state: ProbeFile, ExcludeChannels,
            %   ManualArtifacts, SortingDir, BehaviorFile, nor the ICA choice
            %   (ICARemove, ICARemoveSource, ICAModelKey) or the model a
            %   dataset holds: EphysDataset.prepareICA fits again when the
            %   ICA settings that decide the model changed (its
            %   fingerprint), and only a new model voids the choice.
            arguments
                cfg (1,1) EphysPipelineConfig
                P (1,1) EphysProject
            end
            P.PythonExe  = cfg.Sorting.PythonExe;
            P.CondaEnv   = cfg.Sorting.CondaEnv;
            P.OutputRoot = cfg.Project.OutputRoot;
            P.NamePattern = cfg.Project.NamePattern;
            P.ReaderOptions = cfg.Acquisition;
            acfg = EphysPipelineConfig.artifactConfig(cfg.Artifacts, cfg.Reference, cfg.ICA, cfg.LineNoise, cfg.Denoise);
            tcfg = EphysPipelineConfig.trialConfig(cfg);
            handling = EphysPipelineConfig.artifactHandling(cfg);
            quiet = warning('off', 'EphysPipeline:probeFor:BadPattern');   % on every config change: the run's probe check says it
            restore = onCleanup(@() warning(quiet));
            for k = 1:P.NumDatasets
                d = P.Datasets(k);
                d.ArtifactHandling = handling;
                d.PythonExe      = cfg.Sorting.PythonExe;
                d.CondaEnv       = cfg.Sorting.CondaEnv;
                d.Sorter         = cfg.Sorting.Sorter;
                d.BinDir         = cfg.Sorting.BinDir;
                d.BinFilter      = cfg.Sorting.BinFilter;
                if cfg.Sorting.BinHighpassHz > 0; d.BinHighpassHz = cfg.Sorting.BinHighpassHz; end   % validate() reports one that is not
                if cfg.Sorting.BinLowpassHz >= 0; d.BinLowpassHz = cfg.Sorting.BinLowpassHz; end
                d.ArtifactConfig = acfg;
                d.TrialConfig    = tcfg;
                d.ReaderOptions  = cfg.Acquisition;
                d.NamePattern    = cfg.Project.NamePattern;
                d.DefaultProbeFile = EphysPipeline.fallbackProbe(cfg.Probe, d);   % a rule's probe, else the default: the ICA's shanks and taper
                d.DatasetKey     = EphysProject.relativeKey(P.Root, d.Folder);
                if cfg.Project.OutputRoot ~= "" && d.hasRecording()
                    d.OutputDir = fullfile(cfg.Project.OutputRoot, d.Name);
                else
                    d.OutputDir = "";
                end
            end
        end

        function acfg = detectionConfig(cfg)
            %detectionConfig  The dataset ArtifactConfig CFG detects artifacts with.
            %   ACFG = EphysPipeline.detectionConfig(CFG): the detector
            %   settings, the common reference, the ICA denoising, the line
            %   noise and the order of the three as an
            %   EphysDataset.ArtifactConfig (EphysPipelineConfig.artifactConfig),
            %   what artifactIntervalsFor gives each dataset and
            %   cachedDetection compares with.
            acfg = EphysPipelineConfig.artifactConfig(cfg.Artifacts, cfg.Reference, cfg.ICA, cfg.LineNoise, cfg.Denoise);
        end

        function [key, fp] = detectionKey(cfg, d)
            %detectionKey  The key a pipeline keeps dataset D's automatic detection under, for config CFG.
            %   [KEY, FP] = EphysPipeline.detectionKey(CFG, D): FP is the
            %   fingerprint of what decides the detection
            %   (artifactFingerprint of detectionConfig(CFG), as though
            %   automatic detection were on: every detection is made and
            %   kept with it on), the cache file's; KEY is D's folder with
            %   FP, the key of the detections a pipeline keeps
            %   (artifactIntervalsFor, the constructor's Detections). D's
            %   reference channels and ICA components count as they stand,
            %   so settle them first, as a detection does. The app keeps
            %   what Detect / Preview found under it, for the ICA fits.
            acfg = EphysPipeline.detectionConfig(cfg);
            acfg.Enabled = true;
            fp = EphysPipeline.artifactFingerprint(acfg, d);
            key = char(EphysDataset.pathKey(d.Folder) + "|" + fp);
        end

        function [fp, referenced] = artifactFingerprint(acfg, d)
            %artifactFingerprint  What decides dataset D's automatic artifact detection, as JSON text.
            %   [FP, REFERENCED] = EphysPipeline.artifactFingerprint(ACFG, D),
            %   ACFG a dataset ArtifactConfig (detectionConfig): the cache
            %   schema, the detector settings (CommonModeUnreferenced and
            %   CommonModeThreshold too; not the fill fields: they say
            %   how the periods are erased, not which they are), the channels
            %   the common reference is taken over (detection runs on the
            %   referenced signal), the channels left out (excludedChannels), the recording files and
            %   the sample count, while ArtifactConfig.LocalReference is on
            %   D's local reference map (LocalReferenceMap), and while
            %   ArtifactConfig.ICA.Enabled is on and D takes components out
            %   (ICARemove) the model's key and those components, and the
            %   taper while ICA.TaperUm is above 0 (icaTaperKey: TaperUm and
            %   the probe's site positions; the other ICA
            %   options only decide the model, whose key holds
            %   them; with ICA off, or nothing taken out, the reads and so the
            %   fingerprint are what they were without it), while
            %   ArtifactConfig.LineNoise.Enabled is on its options, and while
            %   the steps that act are not in their default order that order
            %   (EphysDataset.denoiseOrderKey; each absent otherwise, for the
            %   same reason). <Name>_artifacts.json is used while its
            %   fingerprint is FP (artifactIntervalsFor, cachedDetection).
            %   REFERENCED is true when ACFG has a common reference. Nothing
            %   is read or written: the reference channels are D's as they
            %   stand (EphysDataset.referenceChannels), so a run settles them
            %   first (EphysDataset.prepareReference); so are the ICA
            %   components (EphysPipeline.prepareICAFor).
            %
            %   All of it as the detection reads the recording: ACFG with
            %   the steps placed after "Detection" in its DenoiseOrder
            %   turned off (EphysDataset.configBefore), since the detection
            %   does not read them. A detection that reads the same steps
            %   has the same fingerprint wherever it is placed, and in the
            %   default order (Detection last) the fingerprint is the one it
            %   always was. It is D's own (EphysDataset.detectionFingerprint),
            %   which a dataset holds its detection under for the reads that
            %   fill at Detection's place (EphysDataset.fillPeriods).
            [fp, referenced] = d.detectionFingerprint(acfg);
        end

        function [ok, match, iv, summary] = cachedDetection(cfg, d, opts)
            %cachedDetection  Whether dataset D's artifact cache holds what CFG detects, without detecting.
            %   [OK, MATCH, IV] = EphysPipeline.cachedDetection(CFG, D) reads
            %   <outputFolder>/<Name>_artifacts.json (the cache of
            %   artifactIntervalsFor) and compares its fingerprint with the
            %   one CFG's detection settings give for D as it stands
            %   (artifactFingerprint):
            %     OK     false when that cannot be known without reading the
            %            recording: automatic detection is off in CFG, a common
            %            reference is on while D's ReferenceExcludeSource is ""
            %            (the first referenced read suggests the channels it
            %            leaves out, which the fingerprint holds), bad channels
            %            are on while D's BadChannelsSource is "" (likewise), ICA
            %            denoising is on while D's ICARemoveSource is "" (its
            %            components are not chosen yet), or D's
            %            sample count is not known
            %     MATCH  true when the file holds a detection with that
            %            fingerprint, so CFG detects the same periods; false
            %            when there is no file or it was made with other
            %            settings (or another recording, channels or reference)
            %     IV     [k x 2] that detection (half-open [tStart tEnd) s,
            %            before the bounds moved by hand and the manual
            %            periods; EphysDataset.adjustArtifacts), empty unless
            %            MATCH
            %   Nothing is written or detected, and D is not changed.
            %
            %   [OK, MATCH, IV, SUMMARY] = EphysPipeline.cachedDetection(CFG, D,
            %   Preview=true) asks as the Artifacts tab's Detect / Preview
            %   does: as though automatic detection were on (the tab
            %   previews it either way; every cache is written with it on),
            %   and SUMMARY is the detection as EphysDataset.analyzeArtifacts
            %   returns it, IV as its intervals, when the cache keeps one
            %   (written since the cache kept the per-channel counts); []
            %   otherwise. SessionPrecompute fills the cache ahead of the tab.
            arguments
                cfg (1,1) EphysPipelineConfig
                d (1,1) EphysDataset
                opts.Preview (1,1) logical = false
            end
            ok = false;
            match = false;
            iv = zeros(0, 2);
            summary = [];
            acfg = EphysPipeline.detectionConfig(cfg);
            if opts.Preview
                acfg.Enabled = true;
            end
            if ~acfg.Enabled || ~isfinite(d.NumSamples) || ~isfinite(d.NumChannels)
                return
            end
            acfg = EphysDataset.configBefore(acfg, "Detection");   % the steps the detection reads (a reference or ICA after it is not read)
            [fp, referenced] = EphysPipeline.artifactFingerprint(acfg, d);
            if (referenced && d.ReferenceExcludeSource == "") ...
                    || (acfg.ExcludeBadChannels && d.BadChannelsSource == "") ...
                    || (acfg.ICA.Enabled && d.ICARemoveSource == "")
                return
            end
            ok = true;
            c = readJsonFile(EphysPipeline.artifactsFile(d), ErrorOnFail=false);
            if ~(isstruct(c) && all(isfield(c, {'fingerprint', 'intervals'}))) || string(c.fingerprint) ~= fp
                return
            end
            match = true;
            iv = double(reshape(c.intervals, [], 2));
            if isfield(c, 'summary') && isstruct(c.summary) && isscalar(c.summary)
                summary = cachedSummary(c.summary, iv);
            end
        end

        function f = artifactsFile(d)
            %artifactsFile  The artifact cache of dataset D: <outputFolder>/<Name>_artifacts.json.
            f = string(fullfile(d.outputFolder(), d.Name + "_artifacts.json"));
        end

        function requireICA(d)
            %requireICA  Stop when dataset D's recording must not be read for ICA denoising.
            %   EphysPipeline.requireICA(D) errors (EphysPipeline:ICA) with
            %   what EphysDataset.icaProblems names - with ICA.Selection
            %   "manual", components never chosen for D; a choice made on
            %   another model; with Selection "auto", a choice made by hand
            %   that a refit voided (waiting for a person); an ICA option out
            %   of range; no random access - while ICA.Enabled is on;
            %   does nothing otherwise. prepareICAFor calls it, and so does
            %   the standalone script (EphysPipelineScript.standalone)
            %   before its steps, so both stop with the same message; plan()
            %   shows the same problems as "error: ICA" rows.
            if ~d.icaOn(); return; end
            p = d.icaProblems();
            if ~isempty(p)
                error('EphysPipeline:ICA', '%s: ICA denoising cannot be applied: %s', d.Name, strjoin(p, " "));
            end
        end

        function t = icaChoiceText(d)
            %icaChoiceText  The ICA components dataset D's reads take out, and who chose them, in words.
            %   "removes component(s) 1,3 (chosen by hand)" / "(suggested)",
            %   or "removes no component (...)". For the log (prepareICAFor).
            switch d.ICARemoveSource
                case "manual";    who = "chosen by hand";
                case "suggested"; who = "suggested";
                otherwise;        who = "none chosen";
            end
            if isempty(d.ICARemove)
                t = "removes no component (" + who + ")";
            else
                t = "removes component(s) " + EphysDataset.formatChannelList(d.ICARemove) + " (" + who + ")";
            end
        end

        function file = scriptFileFor(root, name)
            %scriptFileFor  Where a run saves its script: <ROOT>/pipeline_<NAME>.m.
            %   NAME, the config name, becomes a MATLAB name: every run of
            %   characters other than letters, digits and _ is one _, and
            %   leading / trailing _ go ("" -> "config").
            arguments
                root (1,1) string
                name (1,1) string
            end
            stem = regexprep(char(name), '\W+', '_');
            stem = regexprep(stem, '^_+|_+$', '');
            if isempty(stem); stem = 'config'; end
            file = string(fullfile(char(root), ['pipeline_' stem '.m']));
        end

        function tf = isSavedScript(file)
            %isSavedScript  Whether FILE is a script writeScript saved.
            %   True when one of its first 10 lines starts with
            %   "% " + ScriptMarker.
            arguments
                file (1,1) string
            end
            tf = false;
            fid = fopen(file, 'r');
            if fid < 0; return; end
            closer = onCleanup(@() fclose(fid)); %#ok<NASGU>
            for k = 1:10
                line = fgetl(fid);
                if ~ischar(line); break; end
                if startsWith(strtrim(string(line)), "% " + EphysPipeline.ScriptMarker)
                    tf = true;
                    return
                end
            end
        end

        function T = emptyResults()
            T = table('Size', [0 6], ...
                'VariableTypes', {'string', 'string', 'string', 'string', 'string', 'double'}, ...
                'VariableNames', {'Step', 'Dataset', 'Status', 'Message', 'Output', 'Seconds'});
        end

        function s = emptyRuns()
            %emptyRuns  0x0 struct array in the shape of LaunchedRuns.
            %   Name, statusFile, resultsDir (the run's kilosort4 folder: it
            %   identifies the dataset, see activeRun), logFile (ks4_run.log),
            %   logPos (bytes of the log already shown), done, device (torch
            %   device, "" = Kilosort4's choice), started (datetime; NaT while
            %   queued) and queued (true for a prepared run not started yet).
            s = struct('Name', {}, 'statusFile', {}, 'resultsDir', {}, ...
                'logFile', {}, 'logPos', {}, 'done', {}, 'device', {}, 'started', {}, 'queued', {});
        end

        function run = sortRun(name, res, opts)
            %sortRun  The LaunchedRuns element for a run launchSorting started.
            %   RUN = EphysPipeline.sortRun(NAME, RES): NAME is the dataset's,
            %   RES what EphysDataset.launchSorting returned.
            %   RUN = EphysPipeline.sortRun(NAME, RES, Queued=true) describes a
            %   run prepared (runKilosort with Launch=false, RES its result) and
            %   waiting in a queue, for PriorRuns: queued, started NaT.
            arguments
                name
                res (1,1) struct
                opts.Queued (1,1) logical = false
            end
            started = datetime('now');
            if opts.Queued; started = NaT; end
            run = struct('Name', string(name), 'statusFile', string(res.statusFile), ...
                'resultsDir', string(res.resultsDir), 'logFile', string(res.stdoutLog), ...
                'logPos', 0, 'done', false, 'device', string(res.device), 'started', started, ...
                'queued', opts.Queued);
        end

        function [f, source] = resolveProbe(c, d)
            %resolveProbe  probeFor from a config's Probe section C, without a pipeline.
            %   [F, SOURCE] = EphysPipeline.resolveProbe(cfg.Probe, D): D's own
            %   ProbeFile, else (Probe.AutoAssign) the first probe rule matching
            %   its subject, else Probe.DefaultProbeFile; SOURCE "own", "rule",
            %   "default" or "" for none. The app's previews use it.
            f = d.ProbeFile;
            source = "own";
            if f == ""
                [f, source] = EphysPipeline.fallbackProbe(c, d);
            end
        end

        function [f, source] = fallbackProbe(c, d)
            %fallbackProbe  The probe dataset D is used with while it has none of its own.
            %   [F, SOURCE] = EphysPipeline.fallbackProbe(cfg.Probe, D): with
            %   Probe.AutoAssign the first probe rule matching D's subject
            %   (probeRule; SOURCE "rule"), else Probe.DefaultProbeFile
            %   ("default"); "" (SOURCE "") for none. resolveProbe's choice
            %   for a dataset without a ProbeFile, whatever ProbeFile D has;
            %   applyConfigToDatasets gives it to each dataset as its
            %   DefaultProbeFile (the ICA's shanks and taper).
            f = "";
            source = "";
            if c.AutoAssign
                f = EphysPipeline.probeRule(d, c.RuleSubjects, c.RuleProbes);
                source = "rule";
            end
            if f == ""
                f = c.DefaultProbeFile;
                source = "default";
            end
            if f == ""; source = ""; end
        end

        function [probe, rule] = probeRule(d, subjects, probes)
            %probeRule  The probe of the first rule whose subject pattern matches dataset D.
            %   [PROBE, RULE] = EphysPipeline.probeRule(D, SUBJECTS, PROBES):
            %   SUBJECTS(k) is a pattern (* and ?, not case sensitive; "*"
            %   matches every dataset) for the SubjectID that D's name
            %   carries (D.NamePattern), PROBES(k) the probe file of that rule.
            %   The first match wins. PROBE is "" and RULE 0 for none; a name
            %   that does not parse has no subject and only a "*" rule matches
            %   it.
            probe = "";
            rule = 0;
            subjects = string(subjects); probes = string(probes);
            n = min(numel(subjects), numel(probes));
            if n == 0; return; end
            subject = "";
            try
                [v, names, ok] = parseNameTokens(d.Name, d.NamePattern);
                if ok && any(names == "SubjectID"); subject = v(names == "SubjectID"); end
            catch ME
                warning('EphysPipeline:probeFor:BadPattern', ...
                    'The name pattern "%s" does not parse (%s); only "*" probe rules can match %s.', ...
                    d.NamePattern, ME.message, d.Name);
            end
            for k = 1:n
                pat = strtrim(subjects(k));
                if pat == ""; continue; end
                rx = "^" + string(regexptranslate('wildcard', char(pat))) + "$";
                if pat == "*" || (subject ~= "" && ~isempty(regexpi(subject, rx, 'once')))   % "*" also matches no subject
                    probe = strtrim(probes(k));
                    rule = k;
                    return
                end
            end
        end

        function T = assignProbeRules(datasets, subjects, probes, opts)
            %assignProbeRules  Assign each dataset without a probe the probe of its matching rule.
            %   T = EphysPipeline.assignProbeRules(DATASETS, SUBJECTS, PROBES)
            %   sets ProbeFile on every dataset that has none and matches a
            %   rule (probeRule) and saves its manifest; a dataset's own probe
            %   is never replaced (Overwrite=true replaces it), nor is a rule
            %   whose probe file is not there applied. DryRun=true
            %   changes nothing. T has one row per assigned (or, dry,
            %   assignable) dataset: Dataset, Subject rule, Probe, Saved
            %   (the manifest was written; false in a dry run).
            arguments
                datasets (1,:) EphysDataset
                subjects (1,:) string
                probes (1,:) string
                opts.Overwrite (1,1) logical = false
                opts.DryRun (1,1) logical = false
            end
            T = table('Size', [0 4], 'VariableTypes', {'string', 'string', 'string', 'logical'}, ...
                'VariableNames', {'Dataset', 'Rule', 'Probe', 'Saved'});
            for d = datasets
                if d.ProbeFile ~= "" && ~opts.Overwrite; continue; end
                [pf, k] = EphysPipeline.probeRule(d, subjects, probes);
                if k == 0 || pf == d.ProbeFile || ~isfile(pf); continue; end   % a missing probe file is never saved
                saved = false;
                if ~opts.DryRun
                    d.ProbeFile = pf;
                    saved = d.writeManifest();
                end
                T(end+1, :) = {d.Name, strtrim(subjects(k)), pf, saved}; %#ok<AGROW>
            end
        end

        function [M, pf, why, has] = localReferenceDefault(d, probeSection, referenceSection)
            %localReferenceDefault  The local reference map dataset D would take from its probe's default.
            %   [M, PF, WHY, HAS] = EphysPipeline.localReferenceDefault(D, cfg.Probe, cfg.Reference):
            %   PF is the probe the steps use for D (resolveProbe). HAS is
            %   true when Reference.LocalDefaultProbes names a file of PF's
            %   name (the folder may differ); M is then that probe's default
            %   map (Reference.LocalDefaultMaps, on the probe's channels:
            %   channel c is chanMap value c-1, as on a recording of every
            %   channel) moved onto D's own channels, matched by hardware
            %   number (EphysDataset.recordedProbe, translateLocalReferenceMap),
            %   as Save to ticked datasets does. M is empty, and WHY says
            %   why, when D has no probe, its probe has no default, the probe
            %   cannot be read, the default is not a valid map, or D did not
            %   record one of its reference channels. Whether D has a map of
            %   its own, or Reference.LocalAutoAssign is on, is not asked.
            %
            %   See also assignLocalReferenceDefaults, localReferenceKey,
            %   EphysDataset.LocalReferenceMap.
            M = struct('reference', {}, 'channels', {});
            why = "";
            has = false;
            pf = EphysPipeline.resolveProbe(probeSection, d);
            if pf == ""
                why = "no probe";
                return
            end
            r = EphysPipelineConfig.normalizeSection("Reference", referenceSection);
            k = [];
            if ~isempty(r.LocalDefaultProbes)
                k = find(lower(fileNameOf(r.LocalDefaultProbes)) == lower(fileNameOf(pf)), 1);
            end
            if isempty(k) || k > numel(r.LocalDefaultMaps)
                why = "probe " + fileNameOf(pf) + " has no default local reference";
                return
            end
            has = true;
            try
                def = EphysDataset.parseLocalReferenceText(r.LocalDefaultMaps(k));
            catch ME
                why = "the default local reference of probe " + fileNameOf(pf) + " cannot be read: " + string(ME.message);
                return
            end
            if isempty(def)
                why = "the default local reference of probe " + fileNameOf(pf) + " is empty";
                return
            end
            probe = [];
            if isfile(pf); probe = readJsonFile(pf, ErrorOnFail=false); end
            if isempty(probe) || ~isstruct(probe)
                why = "the probe " + pf + " cannot be read";
                return
            end
            top = max([0, [def.reference], def.channels]);
            [M, lost] = EphysDataset.translateLocalReferenceMap(def, 0:top - 1, ...
                EphysPipeline.localReferenceKey(d, probe));
            if ~isempty(lost)
                M = struct('reference', {}, 'channels', {});
                why = "the default local reference of probe " + fileNameOf(pf) + " has reference channel(s) " + ...
                    EphysDataset.formatChannelList(lost) + ", which " + d.Name + " did not record";
            end
        end

        function T = assignLocalReferenceDefaults(datasets, probeSection, referenceSection, opts)
            %assignLocalReferenceDefaults  Give each dataset without a local reference its probe's default.
            %   T = EphysPipeline.assignLocalReferenceDefaults(DATASETS, cfg.Probe, cfg.Reference)
            %   sets LocalReferenceMap (and LocalReferenceProbe) on every
            %   dataset of DATASETS that has no map of its own and whose
            %   probe has a default (localReferenceDefault, on the
            %   dataset's own channels), and saves its manifest. A dataset's
            %   own map is never replaced. DryRun=true changes nothing. T
            %   has a row per dataset without a map whose probe has a
            %   default: Dataset, Probe, Map (localReferenceText of what it
            %   got, or would get), Status ("assigned", "would assign" in a
            %   dry run, or why it was not: e.g. it did not record a
            %   reference channel), Saved (the manifest was written).
            %   With Reference.LocalAutoAssign on, the app calls it on each
            %   scan and the pipeline as a run starts.
            %
            %   See also localReferenceDefault, assignProbeRules.
            arguments
                datasets (1,:) EphysDataset
                probeSection (1,1) struct
                referenceSection (1,1) struct
                opts.DryRun (1,1) logical = false
            end
            T = table('Size', [0 5], 'VariableTypes', {'string', 'string', 'string', 'string', 'logical'}, ...
                'VariableNames', {'Dataset', 'Probe', 'Map', 'Status', 'Saved'});
            r = EphysPipelineConfig.normalizeSection("Reference", referenceSection);
            if isempty(r.LocalDefaultProbes); return; end
            for d = datasets
                if ~isempty(d.LocalReferenceMap); continue; end
                [M, pf, why, has] = EphysPipeline.localReferenceDefault(d, probeSection, r);
                if ~has; continue; end
                if isempty(M)
                    T(end+1, :) = {d.Name, pf, "", why, false}; %#ok<AGROW>
                    continue
                end
                saved = false;
                st = "would assign";
                if ~opts.DryRun
                    d.LocalReferenceMap = M;
                    d.LocalReferenceProbe = pf;
                    saved = d.writeManifest();
                    st = "assigned";
                end
                T(end+1, :) = {d.Name, pf, EphysDataset.localReferenceText(M), st, saved}; %#ok<AGROW>
            end
        end

        function key = localReferenceKey(d, probe, top)
            %localReferenceKey  Each channel of dataset D as a chanMap value of PROBE.
            %   KEY = EphysPipeline.localReferenceKey(D, PROBE): KEY(c) is
            %   the chanMap value of D's channel c (EphysDataset.recordedProbe
            %   INFO.probeChannel: its hardware number when channels were
            %   disabled at acquisition). Without a channel count, the
            %   channels are taken as the probe's rows: 0..TOP-1 (TOP: the
            %   probe's site count by default). Local reference maps move
            %   between recordings and to a probe's default through it
            %   (EphysDataset.translateLocalReferenceMap).
            if nargin < 3
                top = 0;
                if isstruct(probe) && isfield(probe, 'chanMap'); top = numel(probe.chanMap); end
            end
            [~, info] = d.recordedProbe(probe);
            key = info.probeChannel;
            if isempty(key); key = 0:top - 1; end
        end

        function [st, note] = probeStatus(probe, d)
            %probeStatus  How the probe file PROBE fits dataset D, and a note.
            %   ST is "no probe", "probe file missing", "probe-channel
            %   mismatch" (more sites than recorded channels) or "ok"; NOTE is
            %   the file, or the two counts. Shared by checkProbes and plan.
            %   A recording with channels disabled at acquisition is checked
            %   against the probe as its channels sit on it
            %   (EphysDataset.recordedProbe: the sites not recorded left
            %   out), which the sorters use: "ok", the note saying so.
            note = "";
            if probe == ""
                st = "no probe";
            elseif ~isfile(probe)
                st = "probe file missing";
                note = probe;
            else
                [P, info] = d.recordedProbe(readJsonFile(probe, ErrorOnFail=false));
                pm = DatasetTracker.probeMeta(P);
                if isfinite(pm.nChan) && ~isnan(d.NumChannels) && pm.nChan > d.NumChannels
                    st = "probe-channel mismatch";
                    note = sprintf("probe has %d sites, recording %d channels", pm.nChan, d.NumChannels);
                else
                    st = "ok";
                    note = probe;
                    if info.remapped && ~isempty(info.missing)
                        note = note + sprintf(" (%d channel(s) disabled at acquisition: their sites left out, the others matched by hardware number)", ...
                            numel(info.missing));
                    elseif info.remapped
                        note = note + " (channels disabled at acquisition, none of them on the probe: the sites matched by hardware number)";
                    end
                end
            end
        end

        function T = restateResult(T, step, dataset, output, status, message, addSeconds)
            %restateResult  A Results table with one row restated.
            %   T = EphysPipeline.restateResult(T, STEP, DATASET, OUTPUT,
            %   STATUS, MESSAGE, ADDSECONDS): the last row of T with that
            %   Step, Dataset and Output takes STATUS and MESSAGE, and
            %   ADDSECONDS is added to its Seconds. T is unchanged without
            %   such a row. A note of clipped .bin values the row's Message
            %   ends with (ClippingMark) stays at the end of the new one.
            %   See updateResult.
            if isempty(T) || ~istable(T); return; end
            i = find(T.Step == string(step) & T.Dataset == string(dataset) & T.Output == string(output), 1, 'last');
            if isempty(i); return; end
            message = string(message);
            mark = EphysPipeline.ClippingMark;
            if contains(T.Message(i), mark) && ~contains(message, mark)
                message = message + mark + extractAfter(T.Message(i), mark);
            end
            T.Status(i) = string(status);
            T.Message(i) = message;
            T.Seconds(i) = T.Seconds(i) + addSeconds;
        end

        function key = transferKey(d)
            %transferKey  The folder below Transfer.Destination that dataset D's outputs go to.
            %   Its DatasetKey (the recording folder below the project root,
            %   e.g. "SUBJ-ID-1255/SUBJ-ID-1255_260916_110907"), so the copies
            %   have the raw data's folders; its Name when the recording is
            %   the root itself or not below it.
            key = d.DatasetKey;
            if key == "" || key == "." || contains(key, ":") || startsWith(key, ["/" "\"])
                key = d.Name;
            end
        end

        function note = repointMovedSort(d, folder, newFolder)
            %repointMovedSort  A moved sort folder stays dataset D's sorted output.
            %   NOTE = EphysPipeline.repointMovedSort(D, FOLDER, NEWFOLDER):
            %   when FOLDER, moved to NEWFOLDER by the output transfer, was
            %   D's sorted output (sortingResultsDir), NEWFOLDER becomes its
            %   sorting folder (SortingDir, saved in the manifest), so the
            %   Review tab, Export and the analysis read the units there.
            %   NOTE says so ("" when FOLDER was not D's sorted output).
            note = "";
            if EphysDataset.pathKey(d.sortingResultsDir()) ~= EphysDataset.pathKey(folder); return; end
            d.SortingDir = string(newFolder);
            d.writeManifest();
            note = "the dataset's sorting folder is now " + string(newFolder);
        end
    end

    methods (Static, Hidden)
        function T = attentionRows(R)
            %attentionRows  The rows of a Results table R that need the user (see needsAttention).
            T = table(strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
                'VariableNames', {'Dataset', 'Step', 'Status', 'Needs', 'Tab'});
            if ~istable(R) || height(R) == 0; return; end
            % Datasets whose trials had a source (a session, or TDT epocs).
            withTrials = R.Dataset(R.Step == "behavior:pairing" | R.Step == "behavior:file");
            % Datasets a step of these results could not serve for want of a
            % probe: the probe check alone does not say any step needs one.
            noProbeMatters = R.Dataset((R.Status == "skipped" & (R.Message == "no probe" | ...
                startsWith(R.Message, "no CSD: no probe file"))) | ...
                (R.Step == "spikes" & contains(R.Message, ", no probe: coincident copies kept")));
            % Datasets whose Signals step is part of these results: an export
            % that found no extract then has nothing more to ask.
            withSignals = R.Dataset(R.Step == "signals" & ismember(R.Status, ["done" "dry run" "error"]));
            mark = EphysPipeline.ClippingMark;
            for r = 1:height(R)
                [needs, tab] = attentionOf(R.Step(r), R.Status(r), R.Message(r));
                if (R.Status(r) == "unmatched" && ismember(R.Dataset(r), withTrials)) || ...
                        (R.Status(r) == "no probe" && ~ismember(R.Dataset(r), noProbeMatters)) || ...
                        (startsWith(R.Message(r), "no extract file") && ismember(R.Dataset(r), withSignals))
                    needs = "";
                end
                if needs ~= ""
                    T(end+1, :) = {R.Dataset(r), R.Step(r), R.Status(r), needs, tab}; %#ok<AGROW>
                end
                if contains(R.Message(r), mark)
                    T(end+1, :) = {R.Dataset(r), R.Step(r), R.Status(r), ...
                        "large spikes may be distorted: " + extractAfter(R.Message(r), mark), "Sorting"}; %#ok<AGROW>
                end
            end
            if height(T) == 0; return; end
            [~, ~, g] = unique(T.Dataset, 'stable');
            [~, order] = sort(g);   % stable: each dataset's rows keep their order
            T = T(order, :);
        end

        function lines = attentionLines(T)
            %attentionLines  The log lines for the rows T of attentionRows: one per dataset, capped.
            maxDatasets = 10;
            maxItems = 3;
            lines = strings(1, 0);
            if height(T) == 0; return; end
            names = reshape(unique(T.Dataset, 'stable'), 1, []);
            lines(end+1) = sprintf("Needs attention: %d dataset(s); the results table has the details.", numel(names));
            for name = names(1:min(end, maxDatasets))
                rows = T(T.Dataset == name, :);
                what = rows.Needs + " (" + rows.Tab + " tab)";
                [u, ~, g] = unique(what, 'stable');
                items = strings(1, numel(u));
                for i = 1:numel(u)
                    steps = reshape(unique(rows.Step(g == i), 'stable'), 1, []);
                    items(i) = strjoin(steps, ", ") + ": " + u(i);
                end
                if numel(items) > maxItems
                    items = [items(1:maxItems), "and " + (numel(items) - maxItems) + " more"];
                end
                label = name;
                if label == ""; label = "(all datasets)"; end
                lines(end+1) = "  " + label + " - " + strjoin(items, "; "); %#ok<AGROW>
            end
            if numel(names) > maxDatasets
                lines(end+1) = sprintf("  and %d more dataset(s)", numel(names) - maxDatasets);
            end
        end

        function L = labEvents(ds, runId)
            %labEvents  The records run RUNID wrote in datasets DS: name, kind, event_id (a cell row of structs).
            L = {};
            if string(runId) == ""; return; end
            for k = 1:numel(ds)
                P = ds(k).Processing;
                for kind = string(fieldnames(P)).'
                    r = P.(kind);
                    if ~isstruct(r) || ~isscalar(r) || ~isfield(r, 'run_id') || ~isfield(r, 'event_id'); continue; end
                    if string(r.run_id) ~= string(runId); continue; end
                    L{end + 1} = struct('name', ds(k).Name, 'kind', kind, 'event_id', string(r.event_id)); %#ok<AGROW>
                end
            end
        end
    end
end


function s = coverageNote(iv, d)
%coverageNote  ", covering X of Y s (Z%)" for artifact intervals IV.
%   Adds a warning past EphysDataset.MaxSilencedFraction, the share at which
%   sorting refuses to run.
[share, covered] = EphysDataset.silencedFraction(iv, d.NumSamples / d.Fs);
if isempty(iv) || isnan(share)
    s = "";
    return
end
s = string(sprintf(", covering %.4g of %.4g s (%.0f%%)", covered, d.NumSamples / d.Fs, 100 * share));
if share > EphysDataset.MaxSilencedFraction
    s = s + sprintf(" - WARNING: sorting refuses to silence more than %.0f%%; check the artifact settings", ...
        100 * EphysDataset.MaxSilencedFraction);
end
end


function s = fileNameOf(f)
%fileNameOf  A file's name and extension, without its folder ("" for "").
[~, nm, ext] = fileparts(string(f));
s = string(nm) + string(ext);
end


function s = cachedSummary(c, iv)
%cachedSummary  The summary an artifact cache keeps, in analyzeArtifacts' shape.
%   C is the cache's summary as jsondecode reads it (one channel's counts or
%   name come back as a scalar, a string array as a cell or char, NaN as
%   []); IV its intervals.
s = c;
for f = ["threshold" "rmsWindowMs" "mergeGapMs" "minChannels" "padMs" "fs" "nSamples" ...
        "durationSec" "nChan" "nBlanked" "fraction" "pctDuration"]
    if isfield(s, f) && isempty(s.(f)); s.(f) = NaN; end
end
for f = ["channelCounts" "channelPct"]
    if isfield(s, f); s.(f) = reshape(double(s.(f)), 1, []); end
end
if isfield(s, 'channelNames'); s.channelNames = reshape(string(s.channelNames), 1, []); end
if isfield(s, 'files'); s.files = reshape(string(s.files), 1, []); end
if isfield(s, 'method'); s.method = string(s.method); end
s.intervals = iv;
s.nIntervals = size(iv, 1);
end

function [needs, tab] = attentionOf(step, status, message)
%attentionOf  What a Results row needs from the user ("" = nothing) and the app tab for it.
needs = "";
tab = "";
kind = extractBefore(step + ":", ":");
if startsWith(status, "error")
    first = strtrim(extractBefore(message + newline, newline));
    if strlength(first) > 80; first = extractBefore(first, 78) + "..."; end
    needs = "fix the error: " + first;
    tab = stepTab(kind);
    return
end
switch status
    case "no probe"
        needs = "assign a probe"; tab = "Probe";
    case "probe file missing"
        needs = "the probe file is not there: assign it again"; tab = "Probe";
    case "probe-channel mismatch"
        needs = "the probe has more sites than the recording has channels: pick another"; tab = "Probe";
    case "ambiguous"
        needs = "more than one behavior session fits: associate one by hand"; tab = "Project";
    case "unmatched"
        needs = "no behavior session was found: associate one by hand"; tab = "Project";
    case "behavior file missing"
        needs = "the associated behavior session file is not there"; tab = "Project";
    case "needs review"
        needs = "review the trial pairing"; tab = "Trials";
    case "count mismatch"
        needs = "trial and interval counts differ: review the pairing"; tab = "Trials";
    case "no trial line"
        needs = "the trial line was not found: choose it"; tab = "Trials";
    case "left out"
        needs = "a derived event was left out: check its definition"; tab = "Trials";
    case "skipped"
        if message == "no probe"
            needs = "assign a probe"; tab = "Probe";
        elseif message == "probe file missing"
            needs = "the probe file is not there: assign it again"; tab = "Probe";
        elseif startsWith(message, "probe-channel mismatch")
            needs = "the probe has more sites than the recording has channels: pick another"; tab = "Probe";
        elseif contains(message, "is already queued for this dataset") || contains(message, "is already running for this dataset")
            needs = "not sorted now, an earlier sort is still going: run again once it is done if you want a new one"; tab = "Run";
        elseif startsWith(message, "a sort of this dataset is still running")
            needs = "run the export again once the sort is done"; tab = "Run";
        elseif startsWith(message, "in use by another session")
            needs = "another session was using it: run again when it is free"; tab = "Run";
        elseif startsWith(message, "the sorted-output folder is not there") || contains(message, "its folder is not there now")
            needs = "the sorted-output folder is not there: reconnect it or choose another"; tab = "Sorting";
        elseif startsWith(message, "no extract file")
            needs = "there is no extract file: run the Signals step first"; tab = "Signals";
        elseif startsWith(message, "no CSD: ") && contains(message, "not up to date")
            % Overwrite never writes this file: the probe and the kept channels decide.
            needs = "the CSD file there is out of date and cannot be made again: check the probe and the channels kept";
            tab = "Probe";
        elseif contains(message, "(stale)")
            needs = "an output made with other settings was kept: see Overwrite"; tab = stepTab(kind);
        elseif message == "not written"
            needs = "an output was not written: see the log"; tab = stepTab(kind);
        end
end
end


function tab = stepTab(kind)
%stepTab  The EphysPipelineApp tab of a step (the first part of a Results row's Step).
names = ["probe" "behavior" "artifacts" "sorting" "signals" "spikes" "export" "analysis"];
tabs = ["Probe" "Trials" "Artifacts" "Sorting" "Signals" "Spikes" "Export" "Analysis"];
tab = "Run";   % transfer: its settings and the results are there
if any(names == kind); tab = tabs(names == kind); end
end
