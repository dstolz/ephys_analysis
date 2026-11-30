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
%   after each launch / completion.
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
%   keeps its row.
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
ds = obj.selected(opts.Datasets);
n = numel(ds);
if opts.Artifacts && n > 0 && ~opts.DryRun; obj.logParallel("artifacts"); end

% The runs held for a slot (holdRuns), in dataset order; heldRun starts those
% a free slot lets start, from this loop and from progress() (SortPoll).
held = struct('d', {}, 'res', {}, 'k', {});
if holdRuns
    obj.SortPoll = @() heldRun();
    obj.SortPollTick = [];
end
unpoll = onCleanup(@() obj.stopSortPoll());   % holds OBJ itself: this workspace is gone by then

% Decide the skips up front, so a background step can say how many
% datasets are still waiting to start.
why = strings(1, n);
whyOut = strings(1, n);
for k = 1:n
    [why(k), whyOut(k)] = skipReason(obj, ds(k), S);
end
obj.SortingWaiting = nnz(why == "");

for k = 1:n
    d = ds(k);
    if opts.Artifacts
        obj.artifactsOf(d, k, n, opts.DryRun);   % its row; a cancel during it is recorded there
    end
    if obj.CancelRequested
        obj.addResult("sorting", d.Name, "canceled", "not run");
        continue
    end
    heldRun();   % a slot that freed meanwhile goes to the runs held before this dataset's
    t0 = tic;
    if why(k) ~= ""
        obj.addResult("sorting", d.Name, "skipped", why(k), whyOut(k), toc(t0));
        continue
    end
    isHeld = false;
    try
        if dry
            iv = [];   % a dry run writes no .bin: nothing to blank, so nothing to detect
        else
            obj.progress("sorting", d.Name, k, n, 0, 2, "artifact intervals");
            iv = obj.artifactIntervalsForStep(d, c.Artifacts.ApplyToSorting, ...   % a detection fills the first half
                @(done, total, msg) obj.progress("sorting", d.Name, k, n, done / max(total, 1), 2, "artifact intervals, " + msg));
        end
        lo = 1;   % of 2: the artifact intervals fill the first half, then the weighted CAR's state a quarter
        if ~dry
            lo = 1 + 0.5 * obj.prepareWCARFor(d, @(done, total, msg) obj.progress("sorting", d.Name, k, n, ...
                1 + done / max(total, 1), 2, msg), [0 0.5]);
        end
        obj.progress("sorting", d.Name, k, n, lo, 2, ternary(dry, "writing run files", "writing the .bin and run files"));
        if si
            if ~dry; d.prepareBadChannels(); end   % settled first: the options hash holds the channels left out
            res = d.runSpikeInterface(Sorter=S.Sorter, Params=EphysPipelineConfig.siParams(S), ...
                Quality=S.Quality, NJobs=nJobs, ProbeFile=obj.probeFor(d), ArtifactIntervals=iv, ...
                DryRun=dry, Launch=false, Provenance=obj.provenanceFor("sorting", d));
        else
            if ~dry; d.prepareBadChannels(); end
            res = d.runKilosort(ProbeFile=obj.probeFor(d), ExtraSettings=ks4, ArtifactIntervals=iv, ...
                DryRun=dry, Launch=false, Provenance=obj.provenanceFor("sorting", d));
        end
        if dry
            obj.log("[sorting] %s: dry run, wrote %s", d.Name, res.settingsPath);
            obj.addResult("sorting", d.Name, "dry run", ternary(si, "wrote settings.json, si_params.json + driver", ...
                "wrote settings.json + driver"), res.settingsPath, toc(t0));
        elseif blocking
            device = "";
            if ~isempty(S.Devices); device = S.Devices(1); end
            obj.progress("sorting", d.Name, k, n, lo, 2, "running " + what + onDevice(device));
            res = d.launchSorting(res, Wait=true, Device=device);
            if res.status == 0
                obj.log("[sorting] %s: done -> %s%s", d.Name, res.resultsDir, asideNote(res));
                obj.addResult("sorting", d.Name, "done", what + " finished" + asideNote(res), res.resultsDir, toc(t0));
            else
                obj.log("[sorting] %s: %s exited with status %d", d.Name, what, res.status);
                obj.addResult("sorting", d.Name, "error", sprintf("exit status %d (see %s)", res.status, res.stdoutLog), ...
                    res.resultsDir, toc(t0));
            end
        elseif queued
            obj.QueueFcn(d, res);
            obj.log("[sorting] %s: queued, starts when a %s slot is free -> %s", d.Name, what, res.resultsDir);
            obj.addResult("sorting", d.Name, "queued", "waiting for a free " + what + " slot", res.resultsDir, toc(t0));
        elseif holdRuns
            held(end+1) = struct('d', d, 'res', res, 'k', k); %#ok<AGROW>
            obj.addResult("sorting", d.Name, "queued", "waiting for a free " + what + " slot", res.resultsDir, toc(t0));
            heldRun();   % at once when a slot is free
            isHeld = ~isempty(held) && held(end).k == k;
            if isHeld
                obj.log("[sorting] %s: every %s slot is taken; it starts when one frees, while the next datasets go on", ...
                    d.Name, what);
            end
        else
            device = waitForSlot(obj, S, d.Name, k, n, lo, what);
            obj.progress("sorting", d.Name, k, n, lo, 2, "launching " + what + onDevice(device));
            [res, run] = launchRun(obj, d, res, device);
            obj.LaunchedRuns(end+1) = run;
            obj.addResult("sorting", d.Name, "launched", "background run" + onDevice(device) + asideNote(res), ...
                res.resultsDir, toc(t0));
            if ~isempty(obj.LaunchFcn)
                obj.LaunchFcn(run);
            end
        end
        obj.SortingWaiting = nnz(why(k+1:end) == "") + numel(held);
        if ~dry && ~isHeld; d.writeManifest(); end   % a dry run writes nothing; a held run's once it starts
        try
            obj.progress("sorting", d.Name, k, n, 2, 2, "done");
        catch
            % The run has started (or finished, or is queued) and carries on:
            % its row stands. A cancel raised here stops the datasets still
            % to start (CancelRequested).
        end
    catch ME
        obj.SortingWaiting = nnz(why(k+1:end) == "") + numel(held);   % whether or not it launched
        if strcmp(ME.identifier, 'EphysPipeline:Canceled')
            obj.addResult("sorting", d.Name, "canceled", "canceled before launch", "", toc(t0));
            continue
        end
        obj.log("[sorting] %s: ERROR %s", d.Name, ME.message);
        obj.addResult("sorting", d.Name, "error", string(ME.message), "", toc(t0));
    end
end
% The runs still held wait for slots now, in order. progress() no longer
% starts them: the wait below does, so it never waits for a slot a tick
% has just taken.
obj.SortPoll = [];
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
