function fig = onSpikesStability(obj)
%onSpikesStability  Draw the active dataset's detection threshold, noise and event rate over time.
%   The Spikes tab's Threshold over time... button: plotThresholdStability
%   of the spikes file the Spikes step wrote for the active dataset (the
%   tab's output folder and suffix), in a plain MATLAB figure the app leaves
%   alone. The file is only read, under a progress dialog, since one with
%   waveforms can be large. FIG is the figure, empty when there is nothing
%   to draw; the button is off then, and its tooltip and the status bar say
%   why (syncSpikesEnableStates).
%
%   See also plotThresholdStability, thresholdStability, EphysDataset.spikesToMat.

fig = gobjects(0);
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Threshold over time");
    return
end
obj.syncSpikesEnableStates();   % the file may have gone, or come, since the button was set
b = obj.SpkStabilityButton;
if b.Enable == "off"
    obj.setStatus("Threshold over time: " + strjoin(string(b.Tooltip), " "), "");
    return
end
file = b.UserData.file;
dlg = uiprogressdlg(obj.Fig, "Title", "Threshold over time", "Indeterminate", "on", ...
    "Message", "Reading the spikes file of " + d.Name + "...");
closer = onCleanup(@() delete(dlg));
drawnow;
try
    [fig, T] = plotThresholdStability(file, Title="Detection threshold over time: " + d.Name);
catch ME
    clear closer
    obj.reportFailure("Threshold over time", "draw the threshold over time", d.Name, ME, ...
        "run the Spikes step again for this dataset with Overwrite existing ticked");
    return
end
clear closer
obj.setStatus(sprintf("Threshold over time of %s: %d of %d channel(s) flagged.", d.Name, nnz(T.Flagged), height(T)), "");
end
