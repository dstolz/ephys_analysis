function stopPrecomputeMonitor(obj)
%stopPrecomputeMonitor  Stop and delete the timer that follows the precompute job.
%   This only stops watching: the job's hidden MATLAB keeps going.
t = obj.PrecomputeTimer;
if ~isempty(t) && isvalid(t)
    try
        stop(t);
    catch
    end
    try
        delete(t);
    catch
    end
end
obj.PrecomputeTimer = [];
end
