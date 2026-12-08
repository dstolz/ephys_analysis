function pollPrecompute(obj)
%pollPrecompute  Timer callback: follow the precompute of Copy selected (SessionPrecompute.poll).
%   Shows where the job is on the Precompute panel's second row. As each
%   dataset is done, the open project's dataset of that recording (if it
%   is there) reads its manifest again (EphysDataset.applyManifest): the
%   bad channels and reference channels suggested, the ICA components
%   chosen and the trial pairings approved are then the app's too, and
%   the Artifacts tab shows its detection at once (showCachedArtifacts).
%   When the job is over the row says how it went and the sessions that
%   waited for it (PrecomputeQueue) start in a new one.
job = obj.PrecomputeJob;
if isempty(job)
    obj.stopPrecomputeMonitor();
    return
end
try
    job = SessionPrecompute.poll(job);
catch ME
    job.State = "failed";
    job.Message = "its state cannot be read: " + string(ME.message);
    job.Done = true;
end
lbl = obj.CopyPrecomputeStatusLabel;

% The datasets done since the last tick: read again.
R = job.Results;
if height(R) > job.Applied
    applyPrecomputed(obj, R(job.Applied + 1:end, :));
    job.Applied = height(R);
end
obj.PrecomputeJob = job;

n = numel(job.Folders);
if ~job.Done
    lbl.Text = sprintf("Precomputing %d session(s) in the background (%.0f%%): %s", ...
        n, 100 * job.Fraction, job.Message);
    lbl.FontColor = [0.15 0.45 0.80];
    return
end

obj.PrecomputeJob = [];
obj.stopPrecomputeMonitor();
obj.CopyPrecomputeStopButton.Enable = "off";
counts = SessionPrecompute.countText(R);
switch job.State
    case "done"
        txt = "Precompute done at " + string(datetime('now'), 'HH:mm') + ": " + counts + ".";
    case "canceled"
        txt = "Precompute stopped at " + string(datetime('now'), 'HH:mm') + ": " + counts + ".";
    otherwise
        txt = "Precompute FAILED: " + job.Message;
end
bad = job.State == "failed" || SessionPrecompute.anyFailed(R);
lbl.Text = txt;
lbl.Tooltip = strjoin([SessionPrecompute.resultLines(R); "Log: " + job.LogFile], newline);
lbl.FontColor = ternary(bad, [0.75 0.1 0.1], [0.35 0.35 0.35]);
obj.copyLog(txt + " (log: " + job.LogFile + ")");
for line = SessionPrecompute.resultLines(R).'
    obj.copyLog("  " + line);
end

if ~isempty(obj.PrecomputeQueue)
    next = obj.PrecomputeQueue;
    obj.PrecomputeQueue = strings(1, 0);
    obj.startPrecompute(next);
end
end


function applyPrecomputed(obj, R)
%applyPrecomputed  The open project's datasets of the rows of R read their manifests again.
P = obj.Project;
if isempty(P) || P.NumDatasets == 0; return; end
names = arrayfun(@(d) string(d.Name), P.Datasets);
folders = arrayfun(@(d) string(d.Folder), P.Datasets);
changed = zeros(1, 0);
for r = 1:height(R)
    if R.Dataset(r) == ""; continue; end
    s = R.Session(r);
    idx = find(names == R.Dataset(r) & (strcmpi(folders, s) | startsWith(lower(folders), lower(s + filesep))));
    for i = idx
        try
            P.Datasets(i).applyManifest();
            changed(end+1) = i; %#ok<AGROW>
        catch ME
            obj.copyLog("Precompute: " + R.Dataset(r) + "'s manifest could not be read again: " + ME.message);
        end
    end
end
if isempty(changed); return; end
obj.refreshDatasetsTable();
if ismember(obj.SelectedDatasetIdx, changed) && obj.Tabs.SelectedTab == obj.TabArtifacts
    obj.refreshReferencePanel();
    if ~obj.ArtView.previewed
        obj.showCachedArtifacts();
    end
end
end


function v = ternary(c, a, b)
if c; v = a; else; v = b; end
end
