function R = run(obj, opts)
%run  Validate, plan, then execute the enabled steps in order.
%   R = pipe.run() returns the Results table. Errors in the config
%   (validate) or in the plan (duplicate outputs, per-dataset "error:" rows)
%   stop before anything is written (EphysPipeline:ConfigInvalid /
%   EphysPipeline:PlanInvalid; see checkRun). Per-dataset failures inside a
%   step are recorded as "error" rows and the run continues; cancel() stops
%   the run at the next progress notification and returns what was done.
%   Each step starts with one progress event of its own (dataset "", index
%   0, message "starting"), so a listener sees every step begin, including
%   the ones that report nothing else.
%
%   Options
%     Steps    subset of EphysPipelineConfig.StepNames to run, in the
%              canonical order ([] = the enabled steps)
%     DryRun   true: every step runs with DryRun, so nothing is written
%              (no manifest, cache, behavior or output file, no run record
%              or script)
%              and no artifact detection streams the recording; each step
%              records "dry run" rows saying what it would do. Sorting
%              writes its config / script only (runKilosort DryRun);
%              Analysis draws nothing.
%
%   Artifacts and background sorting: when the run has both steps and
%   the sorting runs in the background (EphysPipeline.overlapSorting; not
%   a dry run), they go dataset by dataset (runSorting with
%   Artifacts=true): each dataset's sort starts as soon as its artifacts
%   are found, and sorts while the next datasets' artifacts are found. A
%   run that finds every Sorting.MaxConcurrent slot taken is held
%   ("queued") and starts when one frees, the detection going on
%   meanwhile. With Parallel.Enabled too, each dataset's .bin is written
%   on a worker of the process pool, so the detection does not wait for
%   it either (see runSorting). The log names the two steps together; each
%   still has its own rows and progress events.
%
%   Provenance: every output of the run records the code version, MATLAB,
%   host, user, the config and the run's id (pipe.provenance(), stored in
%   each file's conversion / export struct, or its JSON). When the run ends,
%   finished, canceled or failed, a run record goes to
%   <OutputRoot or Root>/pipeline_runs/<runId>_<name>.json (RunRecordFile):
%   the steps, datasets, config, code, machine and the Results rows.
%
%   Script: with Project.SaveScript on (the default), the run first saves
%   the config's standalone script, every setting written out, as
%   <Root>/pipeline_<name>.m (ScriptFile; see writeScript), replacing the
%   one the previous run saved; the run record names it.
%
%   Transfer: with Transfer.Enabled (not a dry run), each dataset's outputs
%   are copied or moved to <Transfer.Destination>/<dataset key> in the
%   background (Transfer, an OutputTransfer; see transferOutputs): with
%   When "step" each output as soon as its step has recorded it, with
%   "run" all of them once the steps are over (also after a cancel or an
%   error: what was written is copied). The transfer is then closed (a
%   move removes what it copied) and, with TransferWait (the default),
%   waited for before the run record is written; otherwise run() returns
%   while it goes on, and whoever follows it polls it (TransferFcn).
%
%   Local reference: with Reference.LocalAutoAssign, once the checks pass
%   (not a dry run), each selected dataset without a local reference map
%   takes its probe's default and keeps it in its manifest
%   (assignLocalReferenceDefaults); the log says which.
%
%   Locks: a run (not a dry run, and not one of the probe and behavior
%   steps alone) takes a run lock (RunLock, a file
%   <Name>_run.lock.json in each selected dataset's output folder, its
%   heartbeat refreshed as the run reports progress) for the whole run, so
%   a second session - another MATLAB, another machine on the share - does
%   not write the same files. A dataset another session holds is logged
%   and its writing steps (sorting, signals, spikes, export) record it as
%   "skipped" ("in use by another session (HOST, since T)"); plan() shows
%   such a row as "skip: in use by another session". A background sort
%   keeps its own sort lock until it ends.
%
%   Needs attention: after the finishing line of a run that was not
%   canceled, the log lists, one line per dataset, the rows that need the
%   user and the app tab for each (needsAttention, which gives them as a
%   table); nothing is logged when none does.
%
%   See also EphysPipeline.checkRun, EphysPipeline.plan, EphysPipelineConfig.validate.

arguments
    obj (1,1) EphysPipeline
    opts.Steps (1,:) string = string.empty(1,0)
    opts.DryRun (1,1) logical = false
end

c = obj.Config;
steps = opts.Steps;
if isempty(steps)
    steps = c.enabledSteps();
else
    bad = setdiff(steps, EphysPipelineConfig.StepNames);
    if ~isempty(bad)
        error('EphysPipeline:BadStep', 'Unknown step(s): %s', strjoin(bad, ', '));
    end
    steps = EphysPipelineConfig.StepNames(ismember(EphysPipelineConfig.StepNames, steps));
end
obj.checkRun(Steps=steps);

% Reference.LocalAutoAssign: each selected dataset without a local reference
% takes its probe's default now, saved in its manifest, before any step reads
% the recording (the plan above checked it with that map).
if c.Reference.LocalAutoAssign && ~opts.DryRun
    A = EphysPipeline.assignLocalReferenceDefaults(obj.selected(), c.Probe, c.Reference);
    for r = 1:height(A)
        if A.Status(r) == "assigned"
            obj.log("[reference] %s: local reference from the default of %s (%s)", A.Dataset(r), ...
                fileNameOf(A.Probe(r)), A.Map(r));
        else
            obj.log("[reference] %s: default local reference not given: %s", A.Dataset(r), A.Status(r));
        end
    end
end

obj.reset();
obj.RunRecordFile = "";
obj.ScriptFile = "";
obj.Transfer = [];
transfer = c.Transfer.Enabled && ~opts.DryRun;   % a dry run copies nothing
started = datetime('now');
obj.Provenance = ephysProvenance(Config=c, RunId=string(started, "yyyyMMdd'T'HHmmssSSS"));
obj.log("=== Pipeline '%s': %d dataset(s); steps: %s%s ===", c.Name, numel(obj.DatasetIdx), ...
    strjoin(steps, ", "), ternary(opts.DryRun, " [DRY RUN]", ""));
if isempty(obj.DatasetIdx)
    obj.log("No datasets selected; nothing to do.");
    R = obj.Results;
    return
end

if c.Project.SaveScript && ~opts.DryRun   % a dry run writes nothing
    obj.ScriptFile = obj.writeScript(steps);
    if obj.ScriptFile ~= ""; obj.log("Pipeline script: %s", obj.ScriptFile); end
end
if ~opts.DryRun && any(ismember(steps, ["artifacts" "sorting" "signals" "spikes" "export"]))   % a dry run, or a run that only checks, writes no outputs
    obj.lockDatasets(obj.Provenance.runId);
end
unlock = onCleanup(@() obj.unlockDatasets()); %#ok<NASGU>
quiet = LabBridge.suspend();   % the lab database is not sent to while the run goes (labclient.Sync)

t0 = tic;
outcome = "finished";
failure = [];
obj.TransferStep = transfer && c.Transfer.When == "step";   % addResult queues each row's outputs
overlap = ~opts.DryRun && EphysPipeline.overlapSorting(c, steps);   % artifacts + sorting, dataset by dataset
for step = steps
    if overlap && step == "sorting"
        continue   % went with the artifacts step
    end
    together = step;
    if overlap && step == "artifacts"
        together = ["artifacts" "sorting"];
        obj.log("--- steps: artifacts + sorting, dataset by dataset: each %s run starts once its dataset's artifacts are found ---", ...
            EphysDataset.sorterLabel(c.Sorting.Sorter));
    else
        obj.log("--- step: %s ---", step);
    end
    try
        if ~obj.CancelRequested   % once canceled, the step records its datasets as "canceled" itself
            for s = together
                obj.progress(s, "", 0, numel(obj.DatasetIdx), 0, 1, "starting");
            end
        end
        switch step
            case "probe";     obj.checkProbes(DryRun=opts.DryRun);
            case "behavior";  obj.checkBehavior(DryRun=opts.DryRun);
            case "artifacts"
                if overlap
                    obj.runSorting(Artifacts=true);
                else
                    obj.runArtifacts(DryRun=opts.DryRun);
                end
            case "sorting";   obj.runSorting(DryRun=opts.DryRun || c.Sorting.DryRun);
            case "signals";   obj.runSignals(DryRun=opts.DryRun);
            case "spikes";    obj.runSpikeDetection(DryRun=opts.DryRun);
            case "export";    obj.runExport(DryRun=opts.DryRun);
            case "analysis";  obj.runAnalysis(DryRun=opts.DryRun);
        end
    catch ME
        if strcmp(ME.identifier, 'EphysPipeline:Canceled')
            obj.log("=== canceled during %s after %.1f s ===", strjoin(together, " + "), toc(t0));
            outcome = "canceled";
        else
            outcome = "failed";
            failure = ME;
        end
        break
    end
end
obj.TransferStep = false;
if transfer
    rows = zeros(1, 0);   % "step": every row is queued already
    if c.Transfer.When == "run"; rows = 1:height(obj.Results); end
    try
        obj.transferOutputs(Rows=rows, Close=true, Wait=obj.TransferWait);
    catch ME
        obj.log("[transfer] ERROR %s", ME.message);
    end
end
if ~opts.DryRun   % a dry run writes nothing, a record included
    obj.RunRecordFile = obj.writeRunRecord(steps, started, outcome, failure);
    if obj.RunRecordFile ~= ""; obj.log("Run record: %s", obj.RunRecordFile); end
end
obj.Provenance = [];   % a step called on its own afterwards is not part of this run
clear quiet
if obj.FlushLabRecords && ~opts.DryRun && LabCapture.enabled()
    % What the run recorded goes to the lab database now, for 10 s at most;
    % what is left goes later (labclient.Sync). The app leaves it to its timer.
    sent = LabBridge.flush(Budget=10);
    obj.log("Lab database: %d record(s) sent, %d waiting, %d held, %d failed%s", sent.sent, ...
        sent.pending, sent.held, sent.failed, ternary(sent.message == "", "", " (" + sent.message + ")"));
end
if ~isempty(failure)
    rethrow(failure);
end
if outcome == "canceled"
    R = obj.Results;
    return
end
n = height(obj.Results);
obj.log("=== finished in %.1f s: %d ok, %d skipped, %d error(s), %d canceled ===", toc(t0), ...
    nnz(ismember(obj.Results.Status, ["done" "ok" "launched" "queued" "matched (prefix)" "matched (time)" "associated" "dry run"])), ...
    nnz(startsWith(obj.Results.Status, "skipped")), nnz(startsWith(obj.Results.Status, "error")), ...
    nnz(obj.Results.Status == "canceled"));
if n == 0; obj.log("(no results)"); end
for line = EphysPipeline.attentionLines(obj.needsAttention())   % nothing when no row needs the user
    obj.log("%s", line);
end
R = obj.Results;
end


function out = ternary(cond, a, b)
if cond; out = string(a); else; out = string(b); end
end


function s = fileNameOf(f)
%fileNameOf  A file's name and extension, without its folder.
[~, nm, ext] = fileparts(string(f));
s = string(nm) + string(ext);
end
