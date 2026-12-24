classdef SessionPrecompute
    %SessionPrecompute  Do the slow work of copied sessions before anyone curates them.
    %   Curation in EphysPipelineApp waits for a few slow things: the digital
    %   lines read before the Trials tab pairs the trials, the ICA model fitted
    %   before the ICA components window opens, the artifact detection behind
    %   the Artifacts tab's Detect / Preview and the envelope the strip under
    %   its plot (and the Visualize tab) draws. Each is kept in a file next to
    %   the dataset's outputs and reused while what made it is unchanged, so it
    %   can be done ahead of time: right after a copy, by the scheduled copy
    %   (CopySchedule) or after Copy selected on the Copy tab.
    %
    %     R = SessionPrecompute.run(folders, Config="my_pipeline.json");
    %     R = SessionPrecompute.run(folders, Config=cfg, Steps=["pairing" "ica"]);
    %
    %     job = SessionPrecompute.start(folders, Config=file);  % in a hidden MATLAB
    %     job = SessionPrecompute.poll(job);                     % until job.Done
    %     SessionPrecompute.cancel(job);                         % stop it
    %
    %   FOLDERS are session folders as copySessions makes them
    %   (<DestRoot>/<Subject>/<recording folder name>); each recording found in
    %   one (an Open Ephys session can hold several) is a dataset, with the
    %   pipeline config's settings applied as a pipeline run applies them
    %   (Config: an EphysPipelineConfig, or the file of one). Use the config
    %   you curate with: every file is kept with what made it, and a file
    %   made with other settings is made again when the app needs it. The
    %   datasets are worked on in the order given, every step of one before
    %   the next.
    %
    %   Steps (Steps, default all, in this order; with the automatic
    %   detection on and placed before ICA in Denoise.Order, artifacts
    %   runs before ica, as the denoising goes)
    %     pairing    the digital lines read once and kept (<Name>_events.mat,
    %                EphysDataset.digitalEvents) for a dataset with a trial
    %                source (an Epsych2 session, or a TDT block's epocs); with
    %                Behavior.AutoApprove its trials are paired and a pairing
    %                whose counts match without cuts is approved
    %                (EphysDataset.autoApproveTrialPairing), as the Trials
    %                tab's Prefetch does. A pairing that needs a person is
    %                left for the Trials tab, unrecorded.
    %     ica        with ICA.Enabled, the bad channels settled
    %                (prepareBadChannels) and the ICA model fitted
    %                (prepareICA, <Name>_ica.mat) as the app and a run fit
    %                it, the steps placed before ICA in Denoise.Order
    %                applied first. With the automatic detection on and
    %                placed before ICA the fit leaves out the periods it
    %                found: those of the artifacts step, run just before,
    %                or, that step not asked, detected and kept here as it
    %                keeps them. With ICA.Selection "auto" the suggested
    %                components are chosen; with "manual" they are left
    %                for the ICA components window.
    %     artifacts  the automatic artifact detection of the config's
    %                Artifacts, Reference and ICA settings, as the pipeline's
    %                artifacts step runs it (EphysPipeline.artifactIntervalsFor),
    %                kept in <Name>_artifacts.json with its per-channel counts,
    %                whatever Artifacts.Enabled and CacheIntervals say: the
    %                Artifacts tab shows it at once while its settings are
    %                the same (EphysPipeline.cachedDetection), and a pipeline
    %                run with detection on takes it. The reference channels
    %                and the bad channels are settled first, and the ICA model
    %                fitted when ICA is on and placed before the detection
    %                (Denoise.Order); there, with the components not chosen
    %                yet (Selection "manual"), the detection waits, as a run
    %                would: once they are chosen, the next precompute of the
    %                session detects. With the detection placed before ICA it
    %                reads without ICA and never waits on its components.
    %     envelope   the envelope of the recording as stored
    %                (<Name>_envelope_recording.dat, EphysTraceEnvelope), the
    %                signal of the strip under the Artifacts tab's plot and of
    %                the Visualize tab's overview; then, with ICA on and the
    %                dataset's ICA model there (fitted by the ica step, or
    %                kept in <Name>_ica.mat for these settings: it is never
    %                fitted here), the envelope of its components' activity
    %                (<Name>_envelope_components.dat,
    %                EphysTraceSource.components), the lines of that strip
    %                that show where ICA is active. Without a model that one
    %                waits (Message says so) for a later precompute or the
    %                app; with ICA off it is not made. The step's column is
    %                "computed" when either was built, "ready" when both
    %                were current.
    %   With Reference.LocalAutoAssign a dataset without a local reference
    %   first takes its probe's default, as on a scan or a run
    %   (EphysPipeline.assignLocalReferenceDefaults); with Project.AutoTag a
    %   dataset seen for the first time takes Project.NewDatasetTags, as on a
    %   scan.
    %
    %   What is already current is only checked, which takes seconds, so the
    %   same sessions can be passed again: the scheduled copy passes every
    %   copied session of its days on each run. A dataset that another
    %   session is running the pipeline on (RunLock) is left alone. While
    %   a dataset is worked on, this session holds its run lock.
    %
    %   Options of run
    %     Config       EphysPipelineConfig, or the file of one (required)
    %     Steps        string array of Steps (default all)
    %     UseParallel  false (default): one chunk at a time. true: artifact
    %                  detection on the config's process pool (its Parallel
    %                  section), as a pipeline run does
    %     Deadline     datetime after which no step is started (default NaT:
    %                  none); a step that has started finishes, and the steps
    %                  not started are "not reached"
    %     LogFcn       f(message), one line per event (default: print)
    %     ProgressFcn  f(fraction, message, info): fraction of the whole call;
    %                  INFO has Index, Count (the dataset, of all), Dataset,
    %                  Step
    %     CancelFcn    f() returning true to stop: the step under way stops
    %                  (what it was writing is not kept) and the rest are
    %                  "not reached"
    %     DoneFcn      f(row) with each dataset's row of R as it is done
    %                  (a hidden job reports it at once, so the app can read
    %                  that dataset's manifest again while the rest go on)
    %
    %   R is a table, one row per dataset (or per folder without one):
    %   Session (the folder given), Dataset, a column per step (Pairing, ICA,
    %   Artifacts, Envelope) and Message. A step's column is one of
    %     computed     done now
    %     ready        already current: nothing to do
    %     skipped      does not apply (no trial source, ICA off, no
    %                  recording, the dataset in use elsewhere: see Message)
    %     waiting      artifact detection waits for the ICA components
    %     failed       see Message
    %     not reached  the Deadline passed, or CancelFcn stopped the call
    %   and "" for a step not asked for.
    %
    %   In a hidden MATLAB. start launches MATLAB -batch, at below-normal
    %   priority and without a window, on a job folder under
    %   %LOCALAPPDATA%\ephys_analysis\precompute_jobs, and returns at once:
    %   the app keeps working while it runs. job.json holds what to do,
    %   status.json what the job has done so far (State "starting" |
    %   "running" | "done" | "failed" | "canceled", Fraction, Message,
    %   Results), log.txt its log and matlab.log MATLAB's output. poll reads
    %   them (Done once the job is over, or its MATLAB is gone; Results
    %   grows as each dataset is done); cancel asks it to stop at its next
    %   progress report. The job runs on if the app closes.
    %
    %   See also CopySchedule, copySessions, EphysPipeline, RunLock.

    properties (Constant)
        Steps = ["pairing" "ica" "artifacts" "envelope"]
        % The steps in words, as the app and the logs name them.
        StepLabels = ["trial pairing" "ICA fit" "artifact detection" "overview envelope"]
        % What a step's column of run's table can say.
        Statuses = ["computed" "ready" "skipped" "waiting" "failed" "not reached"]
    end

    methods (Static)
        function R = run(folders, opts)
            %run  Precompute the steps for the sessions in FOLDERS, in this MATLAB (see the class help).
            arguments
                folders (1,:) string
                opts.Config = []
                opts.Steps = SessionPrecompute.Steps
                opts.UseParallel (1,1) logical = false
                opts.Deadline (1,1) datetime = NaT
                opts.LogFcn = []
                opts.ProgressFcn = []
                opts.CancelFcn = []
                opts.DoneFcn = []
            end
            logFcn = opts.LogFcn;
            if isempty(logFcn); logFcn = @(m) fprintf('%s\n', m); end
            steps = SessionPrecompute.normalizeSteps(opts.Steps);
            R = emptyResults();
            folders = unique(strip(folders(folders ~= "")), 'stable');
            if isempty(steps) || isempty(folders)
                return
            end
            cfg = precomputeConfig(opts.Config);
            steps = stepsInOrder(steps, cfg);
            if ~opts.UseParallel
                cfg.Parallel.Enabled = false;   % one chunk at a time: the machine stays free for curating
            end
            ctx = struct('steps', steps, 'cfg', cfg, ...
                'deadline', opts.Deadline, 'log', logFcn, 'progress', {opts.ProgressFcn}, ...
                'cancel', {opts.CancelFcn}, 'count', 0, 'index', 0);

            % The datasets: each recording in each folder.
            [P, owner] = datasetsOf(folders, cfg);
            for f = folders(~ismember(folders, owner))
                R = [R; resultRow(f, "", steps, "skipped", "no recording found in " + f)]; %#ok<AGROW>
                logFcn("[precompute] " + leafName(f) + ": no recording found; nothing to do");
            end
            n = P.NumDatasets;
            if n == 0
                return
            end
            pipe = EphysPipeline(cfg, Project=P, Refresh=false);
            pipe.LogFcn = @(m) logFcn(string(m));
            newTags = {};
            if cfg.Project.AutoTag; newTags = cfg.Project.NewDatasetTags; end
            ctx.count = n;
            stopped = "";   % why the rest is not reached ("" while going on)
            for k = 1:n
                d = P.Datasets(k);
                row = resultRow(owner(k), d.Name, steps, "", "");
                ctx.index = k;
                if stopped == ""
                    stopped = stopReason(ctx);
                end
                if stopped ~= ""
                    row = fillRow(row, steps, "not reached", stopped);
                    R = [R; row]; %#ok<AGROW>
                    continue
                end
                [row, stopped] = precomputeDataset(pipe, d, k, row, ctx, newTags);
                R = [R; row]; %#ok<AGROW>
                if ~isempty(opts.DoneFcn)
                    opts.DoneFcn(row);
                end
            end
            if stopped ~= ""
                logFcn("[precompute] stopped: " + stopped);
            end
            if ~isempty(ctx.progress)   % not report: a stop asked now has nothing left to stop
                ctx.progress(1, "done", struct('Index', n, 'Count', n, 'Dataset', "", 'Step', "done"));
            end
        end

        function job = start(folders, opts)
            %start  Run the precompute in a hidden MATLAB; returns at once with the job (see the class help).
            %   JOB has Dir, Pid, Started, StatusFile, CancelFile, LogFile,
            %   Folders and the fields poll updates: State, Fraction,
            %   Message, Results (run's table), Done. Options: Config (the
            %   config's file: the hidden MATLAB reads it), Steps,
            %   UseParallel, Deadline, as for run.
            arguments
                folders (1,:) string
                opts.Config (1,1) string = ""
                opts.Steps = SessionPrecompute.Steps
                opts.UseParallel (1,1) logical = false
                opts.Deadline (1,1) datetime = NaT
            end
            steps = SessionPrecompute.normalizeSteps(opts.Steps);
            if opts.Config == "" || ~isfile(opts.Config)
                error('SessionPrecompute:NoConfig', 'The precompute needs a pipeline config file: %s', ...
                    ternary(opts.Config == "", "none named", opts.Config + " is not there"));
            end
            folders = unique(strip(folders(folders ~= "")), 'stable');
            root = SessionPrecompute.jobsFolder();
            makeFolder(root);
            pruneJobs(root);
            [~, token] = fileparts(tempname);
            dir_ = fullfile(root, string(datetime('now'), 'yyyyMMdd_HHmmss') + "_" + extractBefore(token + "xxxxxx", 7));
            makeFolder(dir_);
            spec = struct('version', 1, 'folders', {cellstr(folders)}, 'config', opts.Config, ...
                'steps', {cellstr(steps)}, 'useParallel', opts.UseParallel, ...
                'deadline', ternary(isnat(opts.Deadline), "", isoText(opts.Deadline)), ...
                'code', string(fileparts(mfilename('fullpath'))));
            specFile = fullfile(dir_, "job.json");
            writeJsonFile(specFile, spec);
            writeText(fullfile(dir_, "startup.m"), strjoin([
                "% startup.m of a precompute job (SessionPrecompute.start)."
                "% Its MATLAB starts in this folder (-sd), so it runs this file instead"
                "% of the user's own startup.m."], newline) + newline);
            job = struct('Dir', dir_, 'Folders', folders, 'Steps', steps, 'Pid', NaN, ...
                'Started', datetime('now'), 'StatusFile', fullfile(dir_, "status.json"), ...
                'CancelFile', fullfile(dir_, "cancel"), 'LogFile', fullfile(dir_, "log.txt"), ...
                'MatlabLog', fullfile(dir_, "matlab.log"), 'State', "starting", 'Fraction', 0, ...
                'Message', "starting MATLAB", 'Results', emptyResults(), 'Done', false);
            statement = sprintf("addpath('%s'); exit(SessionPrecompute.runJob('%s'))", ...
                replace(spec.code, "'", "''"), replace(specFile, "'", "''"));
            job.Pid = launchMatlab(dir_, statement, job.MatlabLog);
        end

        function job = poll(job)
            %poll  JOB as its status file says it now stands; Done once it is over (or its MATLAB is gone).
            if job.Done; return; end
            job = applyStatus(job);
            if ismember(job.State, ["done" "failed" "canceled"])
                job.Done = true;
                return
            end
            % Gone without saying so: killed, crashed, or never started. Its
            % MATLAB is given two minutes to start before that is told from
            % a start that is only slow.
            if ~RunLock.pidAlive(job.Pid) && (isfinite(job.Pid) || datetime('now') - job.Started > minutes(2))
                % The job may have written its last status and exited since
                % the read above: read it once more before calling that a crash.
                job = applyStatus(job);
                if ismember(job.State, ["done" "failed" "canceled"])
                    job.Done = true;
                    return
                end
                job.State = "failed";
                job.Message = "its MATLAB ended without finishing (see " + job.MatlabLog + ")";
                job.Done = true;
            end
        end

        function cancel(job)
            %cancel  Ask the job to stop at its next progress report (it says "canceled" once it has).
            writeText(job.CancelFile, "cancel" + newline);
        end

        function code = runJob(file)
            %runJob  A hidden MATLAB's work (start): returns its exit code (0 done or canceled, 1 failed).
            arguments
                file (1,1) string
            end
            folder = fileparts(file);
            statusFile = fullfile(folder, "status.json");
            cancelFile = fullfile(folder, "cancel");
            logFile = fullfile(folder, "log.txt");
            logFcn = @(m) appendLine(logFile, m);
            st = struct('State', "running", 'Pid', feature('getpid'), 'Started', isoText(datetime('now')), ...
                'Updated', isoText(datetime('now')), 'Fraction', 0, 'Message', "starting", 'Results', []);
            writeJsonFile(statusFile, st);
            code = 1;
            last = tic;
            try
                spec = readJsonFile(file);
                folders = string(spec.folders);
                deadline = NaT;
                if string(spec.deadline) ~= ""; deadline = isoDatetime(spec.deadline); end
                logFcn(sprintf("Precompute started: %s for %d session(s), config %s (process %d).", ...
                    strjoin(SessionPrecompute.labelsOf(string(spec.steps)), ", "), numel(folders), ...
                    string(spec.config), st.Pid));
                R = SessionPrecompute.run(folders, Config=string(spec.config), Steps=string(spec.steps), ...
                    UseParallel=logical(spec.useParallel), Deadline=deadline, LogFcn=logFcn, ...
                    ProgressFcn=@onProgress, CancelFcn=@onCancel, DoneFcn=@onDone);
                canceled = isfile(cancelFile);
                st.Results = resultsToStruct(R);
                st.State = ternary(canceled, "canceled", "done");
                st.Fraction = 1;
                st.Message = SessionPrecompute.countText(R);
                code = 0;
            catch ME
                st.State = "failed";
                st.Message = string(ME.message);
                logFcn("ERROR: " + getReport(ME, 'basic', 'hyperlinks', 'off'));
            end
            st.Updated = isoText(datetime('now'));
            writeJsonFile(statusFile, st);
            logFcn("Precompute " + st.State + ": " + st.Message);
            try
                if LabCapture.enabled()   % what the steps recorded for the lab database
                    r = LabBridge.flush(Budget=60);
                    logFcn(sprintf("Lab database: %d record(s) sent, %d waiting, %d held, %d failed%s", ...
                        r.sent, r.pending, r.held, r.failed, ternary(r.message == "", "", " (" + r.message + ")")));
                end
            catch ME
                logFcn("Lab database: nothing sent: " + ME.message);
            end

            function onProgress(fraction, message, ~)
                if toc(last) < 1; return; end   % the status file at most once a second
                last = tic;
                st.Fraction = fraction;
                st.Message = message;
                st.Updated = isoText(datetime('now'));
                try writeJsonFile(statusFile, st); catch; end
            end

            function tf = onCancel()
                tf = isfile(cancelFile);
            end

            function onDone(row)
                % Each dataset's row at once: the app reads its manifest again.
                st.Results = [st.Results; table2struct(row)];
                st.Updated = isoText(datetime('now'));
                try writeJsonFile(statusFile, st); catch; end
            end
        end

        function steps = normalizeSteps(steps)
            %normalizeSteps  STEPS as a row of Steps, in their order; errors on an unknown one.
            %   Takes a string array, a cell of char, or one string of names
            %   separated by commas, semicolons or spaces; "" or [] is none.
            if isempty(steps)
                steps = strings(1, 0);
                return
            end
            steps = lower(strtrim(split(strjoin(string(steps), " "), regexpPattern("[,;\s]+")))).';
            steps = steps(steps ~= "");
            bad = steps(~ismember(steps, SessionPrecompute.Steps));
            if ~isempty(bad)
                error('SessionPrecompute:BadStep', 'Not a precompute step: %s (the steps are %s).', ...
                    bad(1), strjoin(SessionPrecompute.Steps, ", "));
            end
            steps = SessionPrecompute.Steps(ismember(SessionPrecompute.Steps, steps));
        end

        function labels = labelsOf(steps)
            %labelsOf  The steps in words: "ICA fit", "artifact detection", ...
            steps = SessionPrecompute.normalizeSteps(steps);
            [~, i] = ismember(steps, SessionPrecompute.Steps);
            labels = SessionPrecompute.StepLabels(i);
        end

        function t = countText(R)
            %countText  "2 dataset(s): 5 computed, 3 ready, 1 failed" for run's table.
            if isempty(R) || height(R) == 0
                t = "no datasets";
                return
            end
            cells = strings(0, 1);
            for c = SessionPrecompute.columns()
                v = R.(c);
                cells = [cells; v(v ~= "")]; %#ok<AGROW>
            end
            names = SessionPrecompute.Statuses;
            n = arrayfun(@(x) nnz(cells == x), names);
            t = sprintf("%d dataset(s)", height(R));
            if any(n)
                t = t + ": " + strjoin(compose("%d %s", n(n > 0).', names(n > 0).'), ", ");
            end
        end

        function c = columns()
            %columns  run's table's step columns, in the order of Steps.
            c = ["Pairing" "ICA" "Artifacts" "Envelope"];
        end

        function lines = resultLines(R)
            %resultLines  One line per dataset of run's table that is not simply ready.
            %   "Name: ICA fit computed, artifact detection waiting (...)":
            %   what each step did, and the Message.
            lines = strings(0, 1);
            cols = SessionPrecompute.columns();
            for r = 1:height(R)
                parts = strings(1, 0);
                for c = 1:numel(cols)
                    v = R.(cols(c))(r);
                    if v ~= "" && v ~= "ready"
                        parts(end+1) = SessionPrecompute.StepLabels(c) + " " + v; %#ok<AGROW>
                    end
                end
                if isempty(parts); continue; end
                what = R.Dataset(r);
                if what == ""; what = R.Session(r); end
                line = what + ": " + strjoin(parts, ", ");
                if R.Message(r) ~= ""; line = line + " (" + R.Message(r) + ")"; end
                lines(end+1, 1) = line; %#ok<AGROW>
            end
        end

        function tf = anyFailed(R)
            %anyFailed  Whether a step of run's table R failed.
            tf = height(R) > 0 && any(R{:, cellstr(SessionPrecompute.columns())} == "failed", 'all');
        end

        function R = resultsTable(x)
            %resultsTable  run's table again from its rows as a JSON file keeps them (table2struct, jsondecode).
            %   An empty table for [] or for rows that are not run's.
            R = SessionPrecompute.run(strings(1, 0));
            if isempty(x) || ~(isstruct(x) || iscell(x)); return; end
            if iscell(x); x = [x{:}]; end
            names = R.Properties.VariableNames;
            if ~isstruct(x) || ~all(isfield(x, names)); return; end
            cols = cell(1, numel(names));
            for k = 1:numel(names)
                cols{k} = reshape(string({x.(names{k})}), [], 1);
            end
            R = table(cols{:}, 'VariableNames', names);
        end

        function f = jobsFolder()
            %jobsFolder  %LOCALAPPDATA%\ephys_analysis\precompute_jobs (tempdir without LOCALAPPDATA).
            base = string(getenv('LOCALAPPDATA'));
            if base == ""; base = string(tempdir); end
            f = fullfile(base, "ephys_analysis", "precompute_jobs");
        end
    end
end


% =============================================================================
% the datasets
% =============================================================================

function cfg = precomputeConfig(c)
%precomputeConfig  The config the datasets take, with what the precompute needs of it.
%   Every dataset found is worked on (Project.Selection "all"). The rest
%   is the config as it is: the datasets take it whole, Artifacts.Enabled
%   included, so the ICA model fitted is the one the app and a run use
%   (with Detection placed before ICA, whether the fit leaves out the
%   detected periods depends on it). The artifacts step detects and keeps
%   the detection whatever Artifacts.Enabled and CacheIntervals say
%   (artifactsStep), its file keyed as with detection on, as a pipeline
%   run with detection on writes and reads it.
if isstring(c) || ischar(c)
    if string(c) == "" || ~isfile(c)
        error('SessionPrecompute:NoConfig', 'The precompute needs a pipeline config file: %s', ...
            ternary(string(c) == "", "none named", string(c) + " is not there"));
    end
    cfg = EphysPipelineConfig.load(string(c));
elseif isa(c, 'EphysPipelineConfig') && isscalar(c)
    cfg = c;
else
    error('SessionPrecompute:NoConfig', 'Config must be an EphysPipelineConfig or the file of one.');
end
cfg.Project.Selection = "all";
end


function [P, owner] = datasetsOf(folders, cfg)
%datasetsOf  A project of the recordings in FOLDERS; OWNER(k) is dataset k's folder of FOLDERS.
%   The project's root is the folder the session folders share (a
%   destination's subject folder, or the destination itself for several
%   subjects), as the Copy tab opens copied sessions as a project.
root = commonParent(folders);
P = EphysProject(root, OutputRoot=cfg.Project.OutputRoot, PythonExe=cfg.Sorting.PythonExe, ...
    CondaEnv=cfg.Sorting.CondaEnv, NamePattern=cfg.Project.NamePattern, ...
    Recursive=cfg.Project.Recursive, ReaderOptions=cfg.Acquisition, AutoDiscover=false);
ds = EphysDataset.empty(1, 0);
owner = strings(1, 0);
for f = folders
    if ~isfolder(f); continue; end
    recs = EphysReader.findAllRecordingFolders(f, true, Options=cfg.Acquisition);
    for r = unique(recs, 'stable')
        d = EphysDataset(r, AutoMetadata=false, ReaderOptions=cfg.Acquisition);
        P.pushConfig(d);
        ds(end+1) = d; %#ok<AGROW>
        owner(end+1) = f; %#ok<AGROW>
    end
end
P.Datasets = ds;
end


function root = commonParent(folders)
%commonParent  The deepest folder holding all of FOLDERS (each one's parent for one).
parts = arrayfun(@(f) split(string(fileparts(fullfile(f, "x"))), filesep).', folders, 'UniformOutput', false);
parents = cellfun(@(p) p(1:end - 1), parts, 'UniformOutput', false);   % each folder's parent
root = parents{1};
for k = 2:numel(parents)
    p = parents{k};
    m = min(numel(root), numel(p));
    same = find(~strcmpi(root(1:m), p(1:m)), 1) - 1;
    if isempty(same); same = m; end
    root = root(1:same);
end
root = strjoin(root, filesep);
if root == "" || ~isfolder(root)
    root = string(fileparts(folders(1)));
end
end


% =============================================================================
% one dataset
% =============================================================================

function [row, stopped] = precomputeDataset(pipe, d, k, row, ctx, newTags)
%precomputeDataset  Every asked step on dataset D (K of the run), in order; ROW its result.
%   STOPPED is why the steps after the one under way were not started ("" when
%   none was left out): the deadline, or a stop.
stopped = "";
logFcn = ctx.log;
name = d.Name;
try
    % Headers and manifest (probe, channels, behavior file, tags). A manifest
    % is written only for a dataset seen for the first time, as a scan writes
    % it (with Project.AutoTag its tags): one revisited is left as it is.
    first = ~isfile(d.manifestFile());
    pipe.Project.refresh(Datasets=k, NewTags=newTags, WriteManifest=first);
    if ~d.hasRecording()
        row = fillRow(row, ctx.steps, "skipped", "the recording is not there");
        return
    end
    if isnan(d.Fs) || isempty(d.PerFile)
        d.refreshMetadata();
    end
catch ME
    row = fillRow(row, ctx.steps, "failed", "its recording could not be read: " + ME.message);
    logFcn("[precompute] " + name + ": FAILED to read the recording: " + ME.message);
    return
end
try
    RunLock.acquire(d, "run", "a precompute for curation (SessionPrecompute)");
catch ME
    if strcmp(ME.identifier, 'RunLock:Held')
        row = fillRow(row, ctx.steps, "skipped", strip(string(ME.message)) + "; left alone");
        logFcn("[precompute] " + name + ": " + strip(string(ME.message)) + "; left alone");
        return
    end
    logFcn("[precompute] " + name + ": no run lock (" + ME.message + ")");
end
unlock = onCleanup(@() releaseLock(d));

cfg = ctx.cfg;
if cfg.Reference.LocalAutoAssign
    try
        A = EphysPipeline.assignLocalReferenceDefaults(d, cfg.Probe, cfg.Reference);
        for r = find(A.Status == "assigned").'
            logFcn(sprintf("[precompute] %s: local reference from the default of its probe (%s)", name, A.Map(r)));
        end
    catch ME
        logFcn("[precompute] " + name + ": no default local reference: " + ME.message);
    end
end

notes = strings(1, 0);
cols = SessionPrecompute.columns();
nSteps = numel(ctx.steps);
for s = 1:nSteps
    step = ctx.steps(s);
    col = cols(SessionPrecompute.Steps == step);
    label = SessionPrecompute.StepLabels(SessionPrecompute.Steps == step);
    stopped = stopReason(ctx);
    if stopped ~= ""
        for t = ctx.steps(s:end)
            row.(cols(SessionPrecompute.Steps == t)) = "not reached";
        end
        notes(end+1) = stopped; %#ok<AGROW>
        break
    end
    rep = @(frac, msg) report(ctx, k, (s - 1 + min(max(frac, 0), 1)) / nSteps, name, label + ": " + msg);
    t0 = tic;
    try
        rep(0, "starting");
        switch step
            case "pairing";   [st, note] = pairingStep(d, cfg, rep);
            case "ica";       [st, note] = icaStep(pipe, d, rep);
            case "artifacts"; [st, note] = artifactsStep(pipe, d, cfg, rep);
            case "envelope";  [st, note] = envelopeStep(d, rep);
        end
    catch ME
        if strcmp(ME.identifier, 'SessionPrecompute:Canceled')
            for t = ctx.steps(s:end)
                row.(cols(SessionPrecompute.Steps == t)) = "not reached";
            end
            stopped = "stopped before it was done";
            notes(end+1) = label + " " + stopped; %#ok<AGROW>
            logFcn("[precompute] " + name + ": " + label + " stopped");
            break
        end
        st = "failed";
        note = string(ME.message);
    end
    row.(col) = st;
    if note ~= ""; notes(end+1) = label + ": " + note; end %#ok<AGROW>
    logFcn(sprintf("[precompute] %s: %s %s%s (%.1f s)", name, label, st, ...
        ternary(note == "", "", " - " + note), toc(t0)));
end
row.Message = strjoin(notes, "; ");
end


function [st, note] = pairingStep(d, cfg, rep)
%pairingStep  The digital lines kept, and with Behavior.AutoApprove a matching pairing approved.
note = "";
if trialSource(d) == ""
    st = "skipped";
    note = "no trial source (no Epsych2 session found, nor a TDT epoc store named as the trial line)";
    return
end
E = d.digitalEvents(ProgressFcn=@(i, nFiles, file) rep((i - 1) / max(nFiles, 1), "reading " + string(file)));
st = ternary(E.source == "cache", "ready", "computed");
if ~cfg.Behavior.AutoApprove
    return
end
[P, tf] = d.autoApproveTrialPairing(d.pairTrials(Events=E, Warn=false));
if tf
    st = "computed";
    note = "approved automatically (" + P.summary + ")";
elseif P.status ~= "approved"
    note = "needs review on the Trials tab (" + reviewReason(P) + ")";
end
end


function [st, note] = icaStep(pipe, d, rep)
%icaStep  The bad channels settled and the ICA model fitted (ICA.Enabled), as the app and a run fit it.
%   D takes the config as it is (Artifacts.Enabled included), so the model
%   is the one the app and a run use, its steps before ICA in
%   Denoise.Order taken by the fit sample (prepareICA). While the automatic
%   detection is on and placed before ICA, the fit leaves out the periods it
%   finds: the artifacts step ran first (stepsInOrder) and the pipeline
%   gives its detection back (artifactIntervalsFor), or, that step not
%   asked, it is made here and kept as that step keeps it (Always).
note = "";
if ~d.icaOn()
    st = "skipped";
    note = "ICA is off in the config";
    return
end
d.prepareBadChannels();
t0 = tic;
detect = @(done, total, msg) rep(0, "artifact detection before the fit: " + string(msg));   % as prepareICA's own: the fit's progress starts after it
s = d.prepareICA(ProgressFcn=@(done, total, msg) rep(done / max(total, 1), string(msg)), ...
    ArtifactPeriods=@() pipe.artifactIntervalsFor(d, detect, Always=true));
fitted = toc(t0) >= s.seconds;   % a model read from <Name>_ica.mat took that long once, when it was fitted
st = ternary(fitted, "computed", "ready");
if ~isempty(d.icaProblems())
    note = "components to choose in the ICA components window";
end
end


function [st, note] = artifactsStep(pipe, d, cfg, rep)
%artifactsStep  The automatic detection kept in <Name>_artifacts.json, unless it is current.
%   Whatever Artifacts.Enabled and CacheIntervals say (artifactIntervalsFor's
%   Always), with D's ArtifactConfig the config's own: the cache file is
%   written as with detection on, what the app's tab and a run with it on
%   read (cachedDetection, Preview=true).
note = "";
% It waits on the ICA components only while it reads through ICA (placed
% before "Detection"), as artifactIntervalsFor settles ICA only then.
if EphysDataset.configBefore(EphysPipeline.detectionConfig(cfg), "Detection").ICA.Enabled
    p = d.icaProblems();
    if ~isempty(p)
        st = "waiting";
        note = "waits for the ICA components to be chosen (" + strjoin(p, " ") + ")";
        return
    end
end
[ok, match] = EphysPipeline.cachedDetection(cfg, d, Preview=true);   % keyed as with detection on
if ok && match
    st = "ready";
    return
end
[~, source] = pipe.artifactIntervalsFor(d, @(done, total, msg) rep(done / max(total, 1), string(msg)), Always=true);
st = ternary(source == "computed", "computed", "ready");
end


function [st, note] = envelopeStep(d, rep)
%envelopeStep  The envelopes of the strip under the Artifacts tab's plot, each built when it is not there.
%   The recording as stored, then (ICA on, its model held or kept) the
%   ICA components' activity (EphysTraceSource.components): what the app
%   builds for the strip, with the same blocks (EphysTraceEnvelope.blocksFor),
%   so it finds them current. Progress: the recording's first half and the
%   components' second when both are built.
if ~(d.NumFiles > 0 && ~isempty(d.PerFile))
    st = "skipped";
    note = "the recording's length is not known";
    return
end
[model, note] = keptICAModel(d);
parts = 1 + ~isempty(model);
E = EphysTraceEnvelope(EphysTraceSource.recording(d, Reference="none"), UseThreads=false);
built = buildEnvelope(E, @(f) rep(f / parts, "building"));
if ~isempty(model)
    C = EphysTraceEnvelope(EphysTraceSource.components(d, model), UseThreads=false);
    built(2) = buildEnvelope(C, @(f) rep((1 + f) / parts, "building the ICA components' activity"));
end
st = ternary(any(built), "computed", "ready");
end


function built = buildEnvelope(E, progress)
%buildEnvelope  Build envelope E here unless it is current (BUILT false); PROGRESS(fraction) after each span.
built = ~E.isReady();
if built
    E.ProgressFcn = @(e) progress(e.Progress);
    E.build();
end
end


function [model, note] = keptICAModel(d)
%keptICAModel  D's ICA model when it has one for its settings, held or kept in <Name>_ica.mat; never fitted here.
%   [] with ICA off or no reader with random access (NOTE ""), or when no
%   model is there for the settings in force (NOTE says the components'
%   envelope waits for one). prepareICA reads a kept model back without
%   reporting progress: it reports only once a fit starts, which the
%   ProgressFcn given stops at once (the ica step fits).
model = [];
note = "";
if ~d.icaOn() || ~d.supportsRandomAccess()
    return
end
st = d.ICAState;
held = isstruct(st) && isscalar(st) && isfield(st, 'U');
if held || isfile(fullfile(d.outputFolder(), d.Name + "_ica.mat"))
    try
        model = d.prepareICA(ProgressFcn=@noFit);
    catch ME
        model = [];
        if ~strcmp(ME.identifier, 'SessionPrecompute:NoICAModel')
            note = "no ICA components' activity: " + string(ME.message);
            return
        end
    end
end
if isempty(model)
    note = "the ICA components' activity waits for the ICA model (ICA fit)";
end
end


function noFit(varargin)
%noFit  prepareICA's ProgressFcn in keptICAModel: a fit is not this step's to run.
error('SessionPrecompute:NoICAModel', 'No ICA model is kept for these settings.');
end


function src = trialSource(d)
%trialSource  "epsych2", "epocs" or "": where D's trials come from (as the Trials tab asks).
src = "";
if d.BehaviorFile ~= ""
    if isfile(d.BehaviorFile); src = "epsych2"; end
    return
end
try
    if d.behaviorSource() == "epocs"; src = "epocs"; end
catch
end
end


function why = reviewReason(P)
%reviewReason  Why autoApproveTrialPairing left P for review, in a few words.
kept = [P.nTrials - sum(P.cutTrials), P.nIntervals - sum(P.cutIntervals)];
if P.countMismatch
    why = sprintf("%d trial(s) vs %d interval(s)", kept(1), kept(2));
elseif any(P.cutTrials) || any(P.cutIntervals)
    why = "its cuts are not approved";
elseif isfield(P, 'timingMismatch') && any(P.timingMismatch)
    why = "the Epsych2 times do not agree with the trial line";
else
    why = "no trials, or a partial interval at an end";
end
end


function releaseLock(d)
try
    RunLock.release(d, "run");
catch
end
end


% =============================================================================
% progress, stopping, the table
% =============================================================================

function report(ctx, k, frac, name, message)
%report  Progress of dataset K at FRAC of its steps; throws SessionPrecompute:Canceled on a stop.
if ~isempty(ctx.cancel) && ctx.cancel()
    error('SessionPrecompute:Canceled', 'The precompute was stopped.');
end
if ~isempty(ctx.progress)
    n = max(ctx.count, 1);
    msg = string(message);
    if name ~= ""
        msg = sprintf("%d of %d: %s - %s", k, n, name, message);
    end
    ctx.progress((k - 1 + frac) / n, msg, struct('Index', k, 'Count', n, 'Dataset', name, 'Step', string(message)));
end
end


function why = stopReason(ctx)
%stopReason  Why no further step is started ("" to go on).
why = "";
if ~isempty(ctx.cancel) && ctx.cancel()
    why = "stopped before it was reached";
elseif ~isnat(ctx.deadline) && datetime('now') >= ctx.deadline
    why = "the time limit was reached (" + string(ctx.deadline, 'HH:mm') + "); a later precompute takes it";
end
end


function R = emptyResults()
R = table(strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
    'VariableNames', ["Session" "Dataset" SessionPrecompute.columns() "Message"]);
end


function steps = stepsInOrder(steps, cfg)
%stepsInOrder  STEPS in the order they run for config CFG: Steps' order, as Denoise.Order has it.
%   With the automatic detection on and placed before ICA (EphysDataset.detectsBefore),
%   "artifacts" runs before "ica": the ICA fit leaves out the periods the
%   detection found, so it takes them from that step (the pipeline keeps
%   them) instead of detecting them itself.
if all(ismember(["ica" "artifacts"], steps)) ...
        && EphysDataset.detectsBefore(EphysPipeline.detectionConfig(cfg), "ICA")
    i = find(steps == "ica");
    steps(steps == "artifacts") = [];
    steps = [steps(1:i-1) "artifacts" steps(i:end)];
end
end


function row = resultRow(session, name, steps, st, message)
row = emptyResults();
row(1, :) = {session, name, "", "", "", "", message};
row = fillRow(row, steps, st, message);
end


function row = fillRow(row, steps, st, message)
%fillRow  Every asked step's column of ROW set to ST, and its Message.
cols = SessionPrecompute.columns();
for s = steps
    row.(cols(SessionPrecompute.Steps == s)) = string(st);
end
row.Message = string(message);
end


function S = resultsToStruct(R)
%resultsToStruct  run's table as a struct array for a JSON file ([] for none).
S = [];
if height(R) > 0
    S = table2struct(R);
end
end


% =============================================================================
% the hidden MATLAB
% =============================================================================

function pid = launchMatlab(folder, statement, logFile)
%launchMatlab  Start MATLAB -batch STATEMENT in FOLDER, hidden and at below-normal priority; its PID.
%   On Windows through .NET (no window, no console, the PID at once); elsewhere
%   with nohup and nice.
args = sprintf('-sd "%s" -batch "%s" -logfile "%s"', folder, statement, logFile);
if ispc
    exe = fullfile(matlabroot, "bin", "win64", "MATLAB.exe");
    psi = System.Diagnostics.ProcessStartInfo(char(exe), char(args));
    psi.UseShellExecute = false;
    psi.CreateNoWindow = true;
    psi.WorkingDirectory = char(folder);
    p = System.Diagnostics.Process.Start(psi);
    pid = double(p.Id);
    try
        p.PriorityClass = System.Diagnostics.ProcessPriorityClass.BelowNormal;
    catch
        % it may have ended already; poll says so
    end
else
    exe = fullfile(matlabroot, "bin", "matlab");
    [status, out] = system(sprintf('cd "%s" && nohup nice -n 10 "%s" %s > /dev/null 2>&1 & echo $!', folder, exe, args));
    pid = str2double(strtrim(out));
    if status ~= 0 || isnan(pid)
        error('SessionPrecompute:LaunchFailed', 'Could not start MATLAB for the precompute: %s', out);
    end
end
end


function pruneJobs(root)
%pruneJobs  Delete job folders older than a week (their MATLAB is long gone).
D = dir(root);
D = D([D.isdir] & ~ismember({D.name}, {'.', '..'}));
for k = 1:numel(D)
    if now - D(k).datenum > 7 %#ok<TNOW1>
        try rmdir(fullfile(D(k).folder, D(k).name), 's'); catch; end
    end
end
end


% =============================================================================
% small helpers
% =============================================================================

function job = applyStatus(job)
%applyStatus  JOB with what its status file says now (State, Fraction, Message, Pid, Results); unchanged when unreadable.
st = readJsonFile(job.StatusFile, ErrorOnFail=false);
if isstruct(st) && isscalar(st) && isfield(st, 'State')
    job.State = string(st.State);
    job.Fraction = double(st.Fraction);
    job.Message = string(st.Message);
    if isfield(st, 'Pid') && isfinite(double(st.Pid)); job.Pid = double(st.Pid); end
    if isfield(st, 'Results')
        job.Results = SessionPrecompute.resultsTable(st.Results);
    end
end
end


function appendLine(f, msg)
%appendLine  Add one time-stamped line to a log, opening and closing it each time.
fid = fopen(f, 'a', 'n', 'UTF-8');
if fid < 0; return; end
fprintf(fid, '%s  %s\r\n', string(datetime('now'), 'yyyy-MM-dd HH:mm:ss'), msg);
fclose(fid);
end


function writeText(f, text)
fid = fopen(f, 'w', 'n', 'UTF-8');
if fid < 0
    error('SessionPrecompute:CannotWrite', 'Cannot write %s.', f);
end
fwrite(fid, char(text), 'char');
fclose(fid);
end


function makeFolder(p)
if isfolder(p); return; end
[ok, msg] = mkdir(p);
if ~ok
    error('SessionPrecompute:CannotWrite', 'Cannot create %s: %s', p, msg);
end
end


function s = leafName(p)
[~, n, e] = fileparts(p);
s = string(n) + string(e);
end


function s = isoText(t)
s = string(t, "yyyy-MM-dd'T'HH:mm:ss");
end


function t = isoDatetime(s)
t = NaT;
s = string(s);
if isscalar(s) && strlength(s) >= 19
    try
        t = datetime(extractBefore(s, 20), 'InputFormat', "yyyy-MM-dd'T'HH:mm:ss");
    catch
    end
end
end


function v = ternary(tf, a, b)
if tf; v = a; else; v = b; end
end
