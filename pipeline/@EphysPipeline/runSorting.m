function runSorting(obj, opts)
%runSorting  Kilosort4, or a SpikeInterface sorter, for each selected dataset.
%   With Sorting.Sorter "kilosort4", EphysDataset.runKilosort writes the
%   recording to a .bin and Kilosort4 runs on it, with the config's typed
%   Kilosort4 settings (EphysPipelineConfig.ks4Settings). With a
%   SpikeInterface sorter ("spykingcircus2", ...),
%   EphysDataset.runSpikeInterface writes the same .bin and runs that
%   sorter on it with its parameters (EphysPipelineConfig.siParams), the
%   units labeled by the good-unit criteria (Sorting.Quality), into
%   <output folder>\si_<sorter>. Either way with the dataset's probe
%   (probeFor: its own, else Probe.DefaultProbeFile) and the artifact
%   intervals (manual periods always; the cached automatic detection when
%   Artifacts.ApplyToSorting) blanked in the .bin. The manifest is rewritten
%   after each launch / completion. With ICA.Enabled the .bin is written
%   denoised: the dataset's ICA model and components are settled first
%   (prepareICAFor; a dataset whose components a run must not take, EphysDataset.icaProblems, is an
%   "error" row). Kilosort4's own CAR (do_CAR) is decided by the
%   reference alone, as without ICA (runKilosort).
%
%   Each dataset's run files and .bin are written first (Launch=false), then
%   the run starts
%   (EphysDataset.launchSorting):
%     blocking    (Sorting.Execution) at once; the step waits for each run
%                 to finish, so they go one at a time.
%     background  at most Sorting.MaxConcurrent at a time: the launch waits
%                 for a free slot. A slot frees when a run finishes, fails
%                 or its process exits (EphysDataset.sortRunState). Runs in
%                 PriorRuns take slots too (queued ones do not). The step
%                 returns once the last dataset has started. Each launch is
%                 appended to LaunchedRuns and passed to LaunchFcn.
%                 SortingWaiting counts the datasets still to start.
%     queued      background with QueueFcn set: nothing starts here. Each
%                 prepared run goes to QueueFcn(d, res) and its row says
%                 "queued"; the owner of QueueFcn starts it with
%                 d.launchSorting(res, Wait=false, Device=...) when a slot
%                 frees. The step returns once the last dataset's files are
%                 written.
%   Sorting.Devices shares torch devices out: a background run gets the one
%   the fewest running runs use (sortingSlot), a blocking run the first.
%
%   Skipped ("skipped" rows): a dataset without recording files, one with a
%   sort run (of any sorter) queued or still going (activeRun: PriorRuns or
%   LaunchedRuns), so its .bin is never rewritten under a running sort,
%   one another session works on (inUse: its run or sort lock, RunLock),
%   one without a probe or whose probe file is not there, one whose probe
%   has more sites than the recording has channels (the .bin would be
%   written and Kilosort4 fail on it), and with
%   Sorting.SkipExisting (on by default) one already sorted (also when its
%   hand-picked sorted-output folder is not there now). A cancel stops the datasets not
%   started yet; a run already launched, queued or finished carries on and
%   keeps its row. A run whose files were written but that never started
%   gives its sort lock up, so another session can sort the dataset.
%
%   With Artifacts=true the artifacts step goes dataset by dataset with
%   this one (run() does so for background sorting, see
%   EphysPipeline.overlapSorting): each dataset's artifacts are found
%   (its "artifacts" row, as runArtifacts records it), then its run files
%   written and its run started, so the first dataset sorts while the next
%   ones' artifacts are found. A background run that finds every slot
%   taken is not waited for: it is held, its row "queued" ("waiting for a
%   free <sorter> slot"), and the next dataset goes on. Held runs start in
%   order as slots free, checked between datasets and every 2 s while the
%   next ones report progress (pollHeldSorts); their rows then say
%   "launched". Once the last dataset's files are written, the step waits
%   for slots for the runs still held. A cancel drops the held runs (rows
%   "canceled"). With QueueFcn, nothing is held: each prepared run goes to
%   QueueFcn as it is ready.
%
%   Writing the .bin is most of what a dataset's sort waits for before it
%   can start. With Artifacts=true, background sorting and the Parallel
%   section on (Parallel.Enabled), it is not waited for either: each
%   dataset's .bin is written on a worker of the process pool
%   (EphysDataset.writeSortBin, parfeval; the open pool, else a new one),
%   and the next dataset's artifacts are found meanwhile. The sort lock is
%   taken here first. Once the worker is done (checked between datasets
%   and every 2 s, as for held runs) the .bin's record goes into the
%   dataset's Processing.bin, its run files are written (runKilosort /
%   runSpikeInterface BinWritten=true) and the run is queued or held as
%   above; its row is added then. Once the last dataset's artifacts are
%   found, the step waits for the .bin files still being written. A
%   failure on the worker is the dataset's "error" row, its message the
%   worker's; a cancel stops the writes still going (rows "canceled"; no
%   partial .bin is kept). Without the Parallel Computing Toolbox or a
%   process pool, the .bin is written here, as with Parallel off.
%
%   Clipped values: when values of the .bin a run reads were clipped at its
%   integer limits (Processing.bin n_clipped, toBin), the row's Message ends
%   with how many and what percent of all values; its Status is unchanged.
%
%   Options: Datasets (indices), DryRun (write settings.json + the driver
%   only; no .bin, so no artifact detection), Artifacts (see above).

arguments
    obj (1,1) EphysPipeline
    opts.Datasets (1,:) double = []
    opts.DryRun (1,1) logical = false
    opts.Artifacts (1,1) logical = false
end

c = obj.Config;
S = c.Sorting;
si = S.Sorter ~= "kilosort4";            % a SpikeInterface sorter
what = EphysDataset.sorterLabel(S.Sorter);
if si
    problem = EphysDataset.sorterParamsProblem(EphysPipelineConfig.siParams(S));
    if problem ~= ""
        error('EphysPipeline:SIParams', 'The %s parameters (Sorting.SIParams.%s): %s', S.Sorter, S.Sorter, problem);
    end
    nJobs = feature('numcores');
    if S.Execution == "background"
        nJobs = max(1, floor(nJobs / S.MaxConcurrent));   % the runs at once share the cores
    end
else
    [ks4, msg] = EphysPipelineConfig.ks4Settings(S);
    if msg ~= ""
        error('EphysPipeline:KS4Settings', '%s', msg);
    end
end
blocking = S.Execution == "blocking";
queued = ~blocking && ~isempty(obj.QueueFcn);
dry = opts.DryRun || logical(S.DryRun);   % the config's DryRun applies to direct calls too
holdRuns = opts.Artifacts && ~blocking && ~queued && ~dry;   % a run that finds no slot waits while the next datasets go on
% With the Parallel section on, each .bin goes to a worker of the process
% pool (writeSortBin), so the next dataset's artifacts are found meanwhile.
asyncBin = opts.Artifacts && ~blocking && ~dry && c.Parallel.Enabled;
binPool = [];   % opened at the first .bin (binPoolFor); [] = written here
ds = obj.selected(opts.Datasets);
n = numel(ds);
if opts.Artifacts && n > 0 && ~opts.DryRun; obj.logParallel("artifacts"); end

% The runs held for a slot (holdRuns), in dataset order; heldRun starts those
% a free slot lets start, from this loop and from progress() (SortPoll).
% The .bin files being written on the pool (asyncBin), in dataset order;
% finishBins prepares and starts (or queues, or holds) each run whose .bin
% is written.
held = struct('d', {}, 'res', {}, 'k', {});
pending = struct('d', {}, 'k', {}, 'future', {}, 't0', {});
kNow = 0;   % the dataset the loop is on (SortingWaiting)
if holdRuns || asyncBin
    obj.SortPoll = @() pollSorts();
    obj.SortPollTick = [];
end
unpoll = onCleanup(@() obj.stopSortPoll());   % holds OBJ itself: this workspace is gone by then
binFutures = containers.Map(); binFutures('all') = {};   % a handle: the cleanup below reads it later
unpend = onCleanup(@() cancelFutures(binFutures('all')));   % an error out of the step: no worker writes on

% Decide the skips up front, so a background step can say how many
% datasets are still waiting to start.
why = strings(1, n);
whyOut = strings(1, n);
for k = 1:n
    [why(k), whyOut(k)] = skipReason(obj, ds(k), S);
end
obj.SortingWaiting = nnz(why == "");

for k = 1:n
    kNow = k;
    d = ds(k);
    if opts.Artifacts
        obj.artifactsOf(d, k, n, opts.DryRun);   % its row; a cancel during it is recorded there
    end
    if obj.CancelRequested
        obj.addResult("sorting", d.Name, "canceled", "not run");
        continue
    end
    pollSorts();   % a .bin written or a slot freed meanwhile: those runs go first
    t0 = tic;
    if why(k) ~= ""
        obj.addResult("sorting", d.Name, "skipped", why(k), whyOut(k), toc(t0));
        continue
    end
    isHeld = false;
    unlaunched = false;   % prepared below and not started yet: it holds the sort lock
    try
        if dry
            iv = [];   % a dry run writes no .bin: nothing to blank, so nothing to detect
        else
            obj.progress("sorting", d.Name, k, n, 0, 2, "artifact intervals");
            iv = obj.artifactIntervalsForStep(d, c.Artifacts.ApplyToSorting, ...   % a detection fills the first half
                @(done, total, msg) obj.progress("sorting", d.Name, k, n, done / max(total, 1), 2, "artifact intervals, " + msg));
        end
        % Of 2: the artifact intervals fill the first half; then the ICA
        % model, when it is fitted here, an eighth ([1 1.25]).
        lo = 1;
        if ~dry
            report = @(done, total, msg) obj.progress("sorting", d.Name, k, n, 1 + done / max(total, 1), 2, msg);
            lo = 1 + 0.25 * obj.prepareICAFor(d, report, [0 0.25]);
        end
        if ~dry; d.prepareBadChannels(); end   % settled first: the options hash (and the .bin's fingerprint) holds the channels left out
        if asyncBin && submitBin(d, k, iv, t0)
            % The .bin is written on the pool; finishBins starts the run
            % (its row, its manifest) once it is there.
            obj.SortingWaiting = waiting();
            try
                obj.progress("sorting", d.Name, k, n, 2, 2, "the .bin is being written in the background");
            catch
                % A cancel here: the .bin is dropped at the end (CancelRequested).
            end
            continue
        end
        obj.progress("sorting", d.Name, k, n, lo, 2, ternary(dry, "writing run files", "writing the .bin and run files"));
        res = prepareRun(d, iv, false);
        unlaunched = ~dry && ~queued && ~holdRuns;   % a queued or held run's lock is given up where it is dropped
        clip = "";   % how much of the .bin was clipped, for the row's message
        if ~dry; clip = clippingNote(d, res); end
        if clip ~= ""; obj.log("[sorting] %s: %s", d.Name, extractAfter(clip, EphysPipeline.ClippingMark)); end
        if dry
            obj.log("[sorting] %s: dry run, wrote %s", d.Name, res.settingsPath);
            obj.addResult("sorting", d.Name, "dry run", ternary(si, "wrote settings.json, si_params.json + driver", ...
                "wrote settings.json + driver"), res.settingsPath, toc(t0));
        elseif blocking
            device = "";
            if ~isempty(S.Devices); device = S.Devices(1); end
            obj.progress("sorting", d.Name, k, n, lo, 2, "running " + what + onDevice(device));
            unlaunched = false;   % launchSorting gives the lock up
            res = d.launchSorting(res, Wait=true, Device=device);
            if res.status == 0
                obj.log("[sorting] %s: done -> %s%s", d.Name, res.resultsDir, asideNote(res));
                obj.addResult("sorting", d.Name, "done", what + " finished" + asideNote(res) + clip, res.resultsDir, toc(t0));
            else
                obj.log("[sorting] %s: %s exited with status %d%s", d.Name, what, res.status, asideNote(res));
                obj.addResult("sorting", d.Name, "error", ...
                    sprintf("exit status %d (see %s)", res.status, res.stdoutLog) + asideNote(res) + clip, ...
                    res.resultsDir, toc(t0));
            end
        elseif queued || holdRuns
            isHeld = queueOrHold(d, k, res, toc(t0), clip);
        else
            device = waitForSlot(obj, S, d.Name, k, n, lo, what);
            obj.progress("sorting", d.Name, k, n, lo, 2, "launching " + what + onDevice(device));
            unlaunched = false;   % from here the lock is the run's (a launch that fails gives it up)
            [res, run] = launchRun(obj, d, res, device);
            obj.LaunchedRuns(end+1) = run;
            obj.addResult("sorting", d.Name, "launched", "background run" + onDevice(device) + asideNote(res) + clip, ...
                res.resultsDir, toc(t0));
            if ~isempty(obj.LaunchFcn)
                obj.LaunchFcn(run);
            end
        end
        obj.SortingWaiting = waiting();
        if ~dry && ~isHeld; d.writeManifest(); end   % a dry run writes nothing; a held run's once it starts
        try
            obj.progress("sorting", d.Name, k, n, 2, 2, "done");
        catch
            % The run has started (or finished, or is queued) and carries on:
            % its row stands. A cancel raised here stops the datasets still
            % to start (CancelRequested).
        end
    catch ME
        obj.SortingWaiting = waiting();   % whether or not it launched
        if unlaunched; RunLock.release(d, "sort"); end   % nothing runs: another session may sort it
        if strcmp(ME.identifier, 'EphysPipeline:Canceled')
            obj.addResult("sorting", d.Name, "canceled", "canceled before launch", "", toc(t0));
            continue
        end
        obj.log("[sorting] %s: ERROR %s", d.Name, ME.message);
        obj.addResult("sorting", d.Name, "error", string(ME.message), "", toc(t0));
    end
end
kNow = n;
% The .bin files still being written, then the runs still held: progress()
% no longer starts them, the waits below do, so a wait is never for a slot
% a tick has just taken. Each run whose .bin is there goes on as it would
% have in the loop (queued, or held for a slot).
obj.SortPoll = [];
while ~isempty(pending) && ~obj.CancelRequested
    pollSorts();
    if isempty(pending); break; end
    try
        obj.progress("sorting", pending(1).d.Name, pending(1).k, n, 2, 2, ...
            sprintf("waiting for %d .bin file(s) being written in the background", numel(pending)));
    catch ME
        if ~strcmp(ME.identifier, 'EphysPipeline:Canceled'); rethrow(ME); end
        break
    end
    wait(pending(1).future, 'finished', 1);   % at most 1 s: a failed future is seen at the next pass
end
for c2 = pending   % canceled while their .bin was written: the worker stops, no partial .bin is kept (toBin)
    cancelFutures({c2.future});
    RunLock.release(c2.d, "sort");
    obj.addResult("sorting", c2.d.Name, "canceled", "canceled while its .bin was written", "", toc(c2.t0));
end
pending = pending([]);
while ~isempty(held) && ~obj.CancelRequested
    heldRun();
    if isempty(held); break; end
    try
        waitForSlot(obj, S, held(1).d.Name, held(1).k, n, 2, what);
    catch ME
        if ~strcmp(ME.identifier, 'EphysPipeline:Canceled'); rethrow(ME); end
    end
end
for c1 = held   % canceled before they started
    RunLock.release(c1.d, "sort");
    obj.updateResult("sorting", c1.d.Name, c1.res.resultsDir, "canceled", "canceled before launch");
end
held = held([]);
obj.SortingWaiting = 0;
if obj.CancelRequested
    error('EphysPipeline:Canceled', 'Canceled by user.');
end

    function heldRun()
        %heldRun  Start the held runs, first held first, while slots are free.
        %   Nested, so it shares HELD; its own variables are named apart
        %   from runSorting's.
        while ~isempty(held)
            hGoing = [obj.PriorRuns(:); obj.LaunchedRuns(:)];
            hGoing = hGoing(~[hGoing.queued]);
            [hFree, hDevice] = sortingSlot(hGoing, S.MaxConcurrent, S.Devices);
            if ~hFree; return; end
            hRun = held(1);
            held(1) = [];
            obj.SortingWaiting = max(obj.SortingWaiting - 1, 0);
            try
                [hRes, hLaunched] = launchRun(obj, hRun.d, hRun.res, hDevice);
                obj.LaunchedRuns(end+1) = hLaunched;
                obj.updateResult("sorting", hRun.d.Name, hRun.res.resultsDir, "launched", ...
                    "background run" + onDevice(hDevice) + asideNote(hRes));
                if ~isempty(obj.LaunchFcn)
                    obj.LaunchFcn(hLaunched);
                end
                hRun.d.writeManifest();
            catch hErr
                obj.log("[sorting] %s: ERROR %s", hRun.d.Name, hErr.message);
                obj.updateResult("sorting", hRun.d.Name, hRun.res.resultsDir, "error", string(hErr.message));
            end
        end
    end

    function pollSorts()
        %pollSorts  The runs whose .bin is written go on (finishBins), then the held runs a free slot lets start.
        finishBins();
        heldRun();
    end

    function n2 = waiting()
        %waiting  The datasets still to start: those after the one the loop is on, held, or with their .bin being written.
        n2 = nnz(why(kNow+1:end) == "") + numel(held) + numel(pending);
    end

    function pRes = prepareRun(pD, pIv, pBinWritten)
        %prepareRun  Dataset pD's run files and, unless pBinWritten, its .bin; not launched.
        if si
            pRes = pD.runSpikeInterface(Sorter=S.Sorter, Params=EphysPipelineConfig.siParams(S), ...
                Quality=S.Quality, NJobs=nJobs, ProbeFile=obj.probeFor(pD), ArtifactIntervals=pIv, ...
                DryRun=dry, Launch=false, BinWritten=pBinWritten, Provenance=obj.provenanceFor("sorting", pD));
        else
            pRes = pD.runKilosort(ProbeFile=obj.probeFor(pD), ExtraSettings=ks4, ArtifactIntervals=pIv, ...
                DryRun=dry, Launch=false, BinWritten=pBinWritten, Provenance=obj.provenanceFor("sorting", pD));
        end
    end

    function qHeld = queueOrHold(qD, qK, qRes, qSeconds, qClip)
        %queueOrHold  Hand a prepared background run on: to QueueFcn, or held for a slot.
        %   Its row says "queued" either way. QHELD is true when it is held
        %   (holdRuns) and did not start at once: heldRun writes its
        %   manifest when it starts.
        qHeld = false;
        if queued
            obj.QueueFcn(qD, qRes);
            obj.log("[sorting] %s: queued, starts when a %s slot is free -> %s", qD.Name, what, qRes.resultsDir);
            obj.addResult("sorting", qD.Name, "queued", "waiting for a free " + what + " slot" + qClip, ...
            qRes.resultsDir, qSeconds);
            return
        end
        held(end+1) = struct('d', qD, 'res', qRes, 'k', qK);
        obj.addResult("sorting", qD.Name, "queued", "waiting for a free " + what + " slot" + qClip, ...
            qRes.resultsDir, qSeconds);
        heldRun();   % at once when a slot is free
        qHeld = ~isempty(held) && held(end).k == qK;
        if qHeld
            obj.log("[sorting] %s: every %s slot is taken; it starts when one frees, while the next datasets go on", ...
                qD.Name, what);
        end
    end

    function ok = submitBin(bD, bK, bIv, bT0)
        %submitBin  Write dataset bD's .bin on a worker of the process pool (writeSortBin).
        %   The sort lock is taken here, as runKilosort takes it, since a
        %   lock belongs to the MATLAB process that holds it (RunLock). OK
        %   is false when no process pool can be had: the caller writes the
        %   .bin itself, and so do the datasets after it.
        ok = false;
        if isempty(binPool)
            binPool = binPoolFor(obj);
            if isempty(binPool)
                asyncBin = false;
                return
            end
        end
        % The ICA model and components (prepared in the loop already: the
        % worker's copy holds them, ICAState) and the reference's channels
        % settled here (a suggestion is written to the manifest), so the
        % worker's copy of the dataset changes nothing but the .bin and its
        % record. Kilosort4's own CAR is decided by the reference alone
        % (runKilosort), with or without ICA.
        bD.prepareICA();
        bD.prepareReference();
        bProv = obj.provenanceFor("sorting", bD);
        RunLock.acquire(bD, "sort", "sort of " + bD.Name + " (" + what + ")", RunId=string(bProv.runId));
        try
            bF = parfeval(binPool, @writeSortBin, 1, bD, "ArtifactIntervals", bIv, "Provenance", bProv, ...
                "Caller", ternary(si, "runSpikeInterface", "runKilosort"), "What", what);
        catch bErr
            RunLock.release(bD, "sort");
            rethrow(bErr);
        end
        binFutures('all') = [binFutures('all'), {bF}];
        pending(end+1) = struct('d', bD, 'k', bK, 'future', bF, 't0', bT0);
        obj.log("[sorting] %s: its .bin is written on a parallel worker; %s starts once it is there, " + ...
            "while the next datasets go on", bD.Name, what);
        ok = true;
    end

    function finishBins()
        %finishBins  For each .bin the pool has finished: the run's files written, the run queued or held (started when a slot is free).
        fj = 1;
        while fj <= numel(pending)
            if ismember(string(pending(fj).future.State), ["pending" "queued" "running"])
                fj = fj + 1;
                continue
            end
            fP = pending(fj);
            pending(fj) = [];
            fD = fP.d;
            fErr = [];
            if ~isempty(fP.future.Error)
                fErr = workerError(fP.future.Error);
                RunLock.release(fD, "sort");
            else
                try
                    fRec = fetchOutputs(fP.future);
                    if isstruct(fRec) && isscalar(fRec)
                        fD.Processing.bin = fRec;   % recorded on the worker's copy of the dataset
                    end
                    fRes = prepareRun(fD, [], true);   % the run's files; the .bin is there
                    fClip = clippingNote(fD, fRes);
                    if fClip ~= ""; obj.log("[sorting] %s: %s", fD.Name, extractAfter(fClip, EphysPipeline.ClippingMark)); end
                    if ~queueOrHold(fD, fP.k, fRes, toc(fP.t0), fClip)
                        fD.writeManifest();
                    end
                catch fErr
                    fErr = workerError(fErr);
                    RunLock.release(fD, "sort");   % nothing started (runKilosort gives it up itself)
                end
            end
            if ~isempty(fErr)
                obj.log("[sorting] %s: ERROR %s", fD.Name, fErr.message);
                obj.addResult("sorting", fD.Name, "error", string(fErr.message), "", toc(fP.t0));
            end
            obj.SortingWaiting = waiting();
        end
    end
end


function pool = binPoolFor(obj)
%binPoolFor  The process pool the sorting .bin files are written on, [] for none.
%   The open pool, else a new one ("Processes" profile); [] without the
%   Parallel Computing Toolbox or when the open pool is not a process pool
%   (each .bin is then written by runSorting itself, as with the Parallel
%   section off).
pool = [];
if ~(license('test', 'Distrib_Computing_Toolbox') && exist('gcp', 'file'))
    obj.log("[sorting] no Parallel Computing Toolbox: each .bin is written before its run starts");
    return
end
try
    p = gcp('nocreate');
    if isempty(p)
        obj.log("[sorting] opening a process pool for the .bin files");
        p = parpool("Processes");
    end
catch ME
    obj.log("[sorting] no process pool (%s): each .bin is written before its run starts", ME.message);
    return
end
if ~isa(p, 'parallel.ProcessPool')
    obj.log("[sorting] the open pool is a %s, not a process pool: each .bin is written before its run starts", class(p));
    return
end
pool = p;
end


function cancelFutures(F)
%cancelFutures  Stop the .bin writes of the futures in cell F still going.
%   A canceled write leaves no partial .bin (toBin writes <bin>.partial and
%   renames it once whole).
for i = 1:numel(F)
    try
        if ismember(string(F{i}.State), ["pending" "queued" "running"])
            cancel(F{i});
        end
    catch
        % gone with its pool: nothing writes
    end
end
end


function ME = workerError(ME)
%workerError  The worker's own error inside the ParallelException that carries it.
%   Its identifier is then the one the dataset's method raised.
if isa(ME, 'ParallelException') && ~isempty(ME.remotecause) && isa(ME.remotecause{1}, 'MException')
    ME = ME.remotecause{1};
end
end


function [res, run] = launchRun(obj, d, res, device)
%launchRun  Start dataset D's prepared background run RES on DEVICE.
%   RES is then what launchSorting returned, RUN its LaunchedRuns entry.
res = d.launchSorting(res, Wait=false, Device=device);
obj.log("[sorting] %s: launched in the background%s -> %s%s", d.Name, onDevice(device), ...
    res.resultsDir, asideNote(res));
run = EphysPipeline.sortRun(d.Name, res);
end


function [why, out] = skipReason(obj, d, S)
%skipReason  Why dataset D is not sorted ("" = it is) and the output to show.
why = "";
out = "";
probe = obj.probeFor(d);
run = obj.activeRun(d);
if d.NumFiles == 0 || d.RecordingFormat == "unknown"
    why = "no recording files";
elseif ~isempty(run)
    why = EphysDataset.sorterLabel(EphysDataset.sorterOfRunDir(run.resultsDir)) + " is already " + ...
        ternary(run.queued, "queued", "running") + " for this dataset";
    out = run.resultsDir;
else
    busy = obj.inUse(d);
    if busy ~= ""
        why = busy;
        return
    end
    if probe == ""
        why = "no probe";
    elseif ~isfile(probe)
        why = "probe file missing";
        out = probe;
    elseif S.SkipExisting && d.hasKilosortResults()
        why = "sorted output exists (SkipExisting)";
        out = string(d.sortingResultsDir());
    elseif S.SkipExisting && d.sortingMissing()
        why = "sorted output recorded (SkipExisting), its folder is not there now";
        out = d.SortingDir;
    else
        [st, note] = EphysPipeline.probeStatus(probe, d);
        if st == "probe-channel mismatch"
            why = "probe-channel mismatch: " + note;
            out = probe;
        end
    end
end
end


function device = waitForSlot(obj, S, name, k, n, done, what)
%waitForSlot  Wait for one of the Sorting.MaxConcurrent slots, reporting the
%   counts (a cancel ends the wait; DONE of 2 is how far the dataset is);
%   the device the run is to use. Queued runs in PriorRuns are not going,
%   so they take no slot.
runs = [obj.PriorRuns(:); obj.LaunchedRuns(:)];
runs = runs(~[runs.queued]);
device = waitForSortingSlot(runs, S.MaxConcurrent, Devices=S.Devices, ...
    TickFcn=@(nRunning, nFinished) obj.progress("sorting", name, k, n, done, 2, ...
    sprintf("waiting for a free %s slot (%d at a time): %d running, %d finished, %d still to start", ...
    what, S.MaxConcurrent, nRunning, nFinished, obj.SortingWaiting)));
end


function t = onDevice(device)
%onDevice  " on cuda:1", or "" without a device.
t = "";
if device ~= ""; t = " on " + device; end
end


function t = clippingNote(d, res)
%clippingNote  "; clipping: N of M .bin values (P% ...)" when the .bin the run reads was clipped, else "".
%   N is dataset D's Processing.bin.n_clipped (toBin), M the channels x
%   samples of the .bin's sidecar. A kept (reused) .bin has the record of
%   when it was written; a record that is not of this .bin's sidecar (another
%   file, or written more than a minute apart) says nothing. Never an error.
t = "";
try
    r = d.Processing.bin;
    if ~(isstruct(r) && isscalar(r) && all(isfield(r, {'n_clipped', 'file', 'created'}))); return; end
    n = double(r.n_clipped);
    if ~(isscalar(n) && n > 0) || EphysDataset.pathKey(r.file) ~= EphysDataset.pathKey(res.binFile); return; end
    [folder, name] = fileparts(char(res.binFile));
    meta = readJsonFile(fullfile(folder, [name '.json']), ErrorOnFail=false);
    if ~(isstruct(meta) && all(isfield(meta, {'n_chan_bin', 'n_samples', 'dtype', 'created'}))); return; end
    fmt = 'yyyy-MM-dd HH:mm:ss';
    apart = datetime(string(r.created), 'InputFormat', fmt) - datetime(string(meta.created), 'InputFormat', fmt);
    if abs(apart) > minutes(1); return; end
    total = double(meta.n_chan_bin) * double(meta.n_samples);
    t = EphysPipeline.ClippingMark + string(sprintf( ...
        '%d of %d .bin values (%.3g%%, all channels) were clipped at the %s limits', ...
        n, total, 100 * n / total, char(string(meta.dtype))));
catch
    t = "";
end
end


function t = asideNote(res)
%asideNote  "; the earlier sort's curation moved to <folder>" when launchSorting
%   set it aside (res.previousDir), else "".
t = "";
if isfield(res, 'previousDir') && res.previousDir ~= ""
    t = "; the earlier sort's curation moved to " + res.previousDir;
end
end


function out = ternary(cond, a, b)
if cond; out = string(a); else; out = string(b); end
end
