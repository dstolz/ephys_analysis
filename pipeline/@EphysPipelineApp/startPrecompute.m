function startPrecompute(obj, folders)
%startPrecompute  Precompute the session FOLDERS for curation in a hidden MATLAB (SessionPrecompute.start).
%   Called once Copy selected has copied them (finishCopyRun), with the
%   Precompute panel's steps, config and process pool; nothing without a
%   step ticked. The app stays free: pollPrecompute follows the job, shows
%   where it is on the panel's second row and, as each dataset is done,
%   reads its manifest again. While a job runs, FOLDERS wait
%   (PrecomputeQueue) and go in the next one, which starts when it ends.
steps = obj.copyPrecomputeSteps();
folders = unique(string(folders(:).'), 'stable');
folders = folders(folders ~= "");
if isempty(steps) || isempty(folders)
    return
end
lbl = obj.CopyPrecomputeStatusLabel;
if ~isempty(obj.PrecomputeJob)
    obj.PrecomputeQueue = unique([obj.PrecomputeQueue, folders], 'stable');
    obj.copyLog(sprintf("Precompute: %d session(s) wait for the precompute under way.", numel(folders)));
    return
end
[file, why] = obj.copyPrecomputeConfig();
if why ~= ""
    obj.copyLog("Precompute not started: " + why + ".");
    lbl.Text = "Precompute not started: " + why + ".";
    lbl.FontColor = [0.75 0.1 0.1];
    return
end
try
    job = SessionPrecompute.start(folders, Config=file, Steps=steps, ...
        UseParallel=logical(obj.CopyPrecomputeParallelCheckBox.Value));
catch ME
    obj.copyLog("ERROR: the precompute did not start: " + ME.message);
    lbl.Text = "The precompute did not start: " + string(ME.message);
    lbl.FontColor = [0.75 0.1 0.1];
    return
end
job.Applied = 0;   % rows of job.Results whose datasets the app has read again (pollPrecompute)
obj.PrecomputeJob = job;
obj.copyLog(sprintf("Precompute started in the background: %s for %d session(s), config %s (log: %s).", ...
    strjoin(SessionPrecompute.labelsOf(steps), ", "), numel(folders), file, job.LogFile));
lbl.Text = sprintf("Precomputing %d session(s) in the background: starting MATLAB ...", numel(folders));
lbl.Tooltip = "Log: " + job.LogFile;
lbl.FontColor = [0.15 0.45 0.80];
obj.CopyPrecomputeStopButton.Enable = "on";

t = obj.PrecomputeTimer;
if isempty(t) || ~isvalid(t) || ~strcmp(t.Running, 'on')
    obj.stopPrecomputeMonitor();
    obj.PrecomputeTimer = timer("Name", "EphysPipelineAppPrecompute", ...
        "ExecutionMode", "fixedSpacing", "Period", 2, "StartDelay", 1, "BusyMode", "drop", ...
        "TimerFcn", @(tm, ~) tick(obj, tm));
    start(obj.PrecomputeTimer);
end
end


function tick(obj, tm)
%tick  Timer callback; the app may have gone without closing through onClose.
if ~isvalid(obj) || isempty(obj.Fig) || ~isvalid(obj.Fig)
    stop(tm);
    delete(tm);
    return
end
obj.pollPrecompute();
end
