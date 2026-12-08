function onCopyPrecomputeStop(obj)
%onCopyPrecomputeStop  Stop the precompute of Copy selected (SessionPrecompute.cancel).
%   The job stops at its next progress report: the step under way is
%   dropped, what was finished is kept. The sessions waiting for it are
%   dropped too. pollPrecompute reports the end.
obj.PrecomputeQueue = strings(1, 0);
job = obj.PrecomputeJob;
if isempty(job)
    obj.CopyPrecomputeStopButton.Enable = "off";
    return
end
try
    SessionPrecompute.cancel(job);
catch ME
    obj.copyLog("ERROR: the precompute could not be asked to stop: " + ME.message);
    return
end
obj.CopyPrecomputeStopButton.Enable = "off";
obj.CopyPrecomputeStatusLabel.Text = "Stopping the precompute ...";
obj.copyLog("Precompute: asked to stop.");
end
