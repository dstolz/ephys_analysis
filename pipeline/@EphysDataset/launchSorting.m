function result = launchSorting(obj, result, opts)
%launchSorting  Start a sort run that runKilosort or runSpikeInterface prepared.
%   RESULT = ds.launchSorting(RESULT) starts the run described by RESULT,
%   the struct ds.runKilosort(Launch=false) (or runSpikeInterface) returned
%   once every file of the run (the .bin included) was written. RESULT.sorter
%   says which ("kilosort4", else a SpikeInterface sorter): it names the run
%   in the log and the launcher, and says which label files are the
%   sorter's own (below). Keeping the two apart lets a caller
%   write a run's files, then start it later: EphysPipeline.runSorting
%   waits for a free slot in between, and the app's monitor starts queued
%   runs as slots free. runKilosort calls this itself unless
%   Launch=false.
%
%   Options
%     Wait    (1,1) logical  block until Kilosort4 finishes (default true).
%             When false, the process is launched detached with
%             stdout/stderr redirected to RESULT.stdoutLog, and the call
%             returns at once; RESULT.status is then the launcher's status,
%             not Kilosort4's exit code.
%     Device  (1,1) string  torch device for this run ("cuda:0", "cuda:1",
%             "cpu"; see EphysDataset.isTorchDevice), passed to the driver
%             as --device. It overrides a torch_device in the run's
%             settings. "" (default) leaves the device to those settings or
%             to Kilosort4 (the first GPU when there is one).
%
%   The run folder's ks4_status.json and exit marker are deleted first, so
%   they reflect this run only. A background run leaves an empty
%   EphysDataset.SortExitMarker beside its status once its process exits
%   (EphysDataset.sortRunState). On Windows it is started through a batch
%   file written to the run folder, ks4_launch.cmd (si_launch.cmd for a
%   SpikeInterface sorter), so that paths with & or
%   ^ in them survive; a launcher that does not start writes the exit marker
%   and throws EphysDataset:launchSorting:LaunchFailed.
%
%   Kilosort4 (as run_si.py) overwrites its own output in the results
%   folder but not the curation of an earlier sort there, and its cluster
%   ids start again at 0, so that sort's notes and phy labels would land on
%   unrelated units. They are moved first into <results
%   folder>\previous_<yyyyMMdd_HHmmss> (never deleted): cluster_notes.tsv,
%   phy's cluster_group.tsv (header "cluster_id<TAB>group"; the sorter's own
%   copy of its labels stays), cluster_info.tsv, any other cluster_*.tsv but
%   the sorter's own, and phy's .phy cache. The sorter's own are Kilosort4's
%   cluster_KSLabel / ContamPct / Amplitude, or for a SpikeInterface sorter
%   run_si.py's cluster_SILabel / si_unit_ids / channel_group. Phy's
%   merges and splits live in spike_clusters.npy, which the new sort
%   replaces. When a file cannot be moved (phy has the folder open), the
%   ones already moved go back and EphysDataset:launchSorting:SetAsideFailed
%   is thrown before anything starts.
%
%   The old sort's curation goes aside when the run starts, not when it
%   ends: run_ks4.py removes the old sort's files at its start, Kilosort4
%   rewrites cluster_group.tsv (which would be phy's) and its cluster ids
%   start again, so the old labels belong to nothing from then on. A launch
%   that does not start puts the files back, and so does a blocking run
%   that fails before it touched the earlier sort (a missing Python, conda
%   env or package): every .npy file, the sorter's own cluster_*.tsv and
%   params.py are as they were, spike_clusters.npy among them. After any
%   other failure of a blocking run the files stay in the previous_*
%   folder, which the warning names; after a background run that fails
%   they stay there too.
%
%   How the run was set up (RESULT.processing, which runKilosort and
%   runSpikeInterface made) is not in Processing.sorting yet: it goes into
%   the run folder's EphysDataset.SortRecordFile and is taken into
%   Processing.sorting (settleSortRun) once the run is "done" - at once for a
%   blocking run that exits cleanly, for a background run by whoever next
%   writes the dataset's manifest after it. A run that fails records nothing.
%   The record is stamped at launch (LabCapture.launchStamp: its event_id,
%   started_at, the person who launched it and the code), so the computer
%   that settles the run records it under that id, for the lab database.
%   The record file also names this computer (host): only here can the
%   run's processes be counted (sortRunLive).
%   The sort lock (RunLock) taken by runKilosort gets the run's status file,
%   so another session sees the run is going, and is released when a
%   blocking run ends.
%
%   RESULT comes back with command (as run, --device included), status,
%   wait, background, device, launched (true) and previousDir (the
%   previous_* folder, "" when there was nothing to move or it all went
%   back) set.
%
%   See also EphysDataset.runKilosort, EphysDataset.runSpikeInterface,
%   EphysDataset.sortRunState, waitForSortingSlot.

arguments
    obj (1,1) EphysDataset
    result (1,1) struct
    opts.Wait (1,1) logical = true
    opts.Device (1,1) string = ""
end

if result.dryRun
    error('EphysDataset:launchSorting:DryRun', 'A dry run cannot be launched (%s).', result.resultsDir);
end
if opts.Device ~= "" && ~EphysDataset.isTorchDevice(opts.Device)
    error('EphysDataset:launchSorting:BadDevice', ...
        'Device "%s" is not a torch device (cpu, mps, cuda or cuda:N).', opts.Device);
end

statusFile = char(result.statusFile);
exitFile   = fullfile(fileparts(statusFile), char(EphysDataset.SortExitMarker));
command    = char(result.driverCommand);
if opts.Device ~= ""
    command = sprintf('%s --device %s', command, opts.Device);
end
sorter = "kilosort4";
if isfield(result, 'sorter') && result.sorter ~= ""; sorter = string(result.sorter); end
what = EphysDataset.sorterLabel(sorter);
title = char(what);
launcherName = 'ks4_launch.cmd';
if sorter ~= "kilosort4"; launcherName = 'si_launch.cmd'; end

% The earlier sort's curation goes aside, then any stale status / exit
% marker, so they reflect this run only.
previousDir = "";
recordFile = fullfile(result.resultsDir, char(EphysDataset.SortRecordFile));
try
    previousDir = setAsideCuration(result.resultsDir, sorter);
    if isfile(statusFile)
        delete(statusFile);
    end
    if isfile(exitFile)
        delete(exitFile);
    end
    RunLock.setStatusFile(obj, statusFile);   % another session sees the run is going
    if isfile(recordFile); delete(recordFile); end
    if isfield(result, 'processing') && ~isempty(result.processing)
        % The run's id, start and launcher now, so whoever settles it
        % records it under them, once (LabCapture.launchStamp).
        result.processing = LabCapture.launchStamp(result.processing);
        writeJsonFile(recordFile, struct('status_file', string(statusFile), 'sorter', sorter, ...
            'host', LabBridge.host(), 'record', result.processing), NonFinite="string");   % Processing.sorting once the run is done
    end

    if opts.Wait
        fprintf('Launching %s (blocking):\n  %s\n', what, command);
        before = sortOutput(result.resultsDir);
        [status, out] = system(command);
        fid = fopen(result.stdoutLog, 'w');   % tee the output to the log
        if fid >= 0
            fwrite(fid, out, 'char');
            fclose(fid);
        end
        if status ~= 0
            aside = "";
            if previousDir ~= ""
                if ~isempty(before) && isequal(before, sortOutput(result.resultsDir))
                    try   % the earlier sort is as it was: its curation belongs to it
                        putBackCuration(previousDir, result.resultsDir);
                    catch
                        % what could not be moved stays in previousDir, named below
                    end
                end
                if isfolder(previousDir)
                    aside = ". The earlier sort's curation is in " + previousDir;
                else
                    aside = ". The earlier sort is as it was, its curation included";
                    previousDir = "";
                end
            end
            warning('EphysDataset:launchSorting:NonZeroExit', ...
                '%s exited with status %d. See log: %s%s', what, status, result.stdoutLog, aside);
        end
    else
        launcher = fullfile(result.runDir, launcherName);
        bgCommand = backgroundCommand(command, result.stdoutLog, exitFile, launcher, title);
        fprintf('Launching %s (background):\n  %s\n', what, bgCommand);
        status = system(bgCommand);   % returns immediately
        if status ~= 0
            fclose(fopen(exitFile, 'w'));   % nothing runs: sortRunState reports an error, the slot is free
            error('EphysDataset:launchSorting:LaunchFailed', ...
                'The background launch of %s returned status %d: %s', what, status, bgCommand);
        end
    end
catch ME
    if previousDir ~= ""; putBackCuration(previousDir, result.resultsDir); end   % nothing started
    if isfile(recordFile); delete(recordFile); end
    RunLock.release(obj, "sort");
    rethrow(ME);
end
if opts.Wait
    % Over: the record goes into Processing.sorting when the run finished,
    % and the sort lock is given up.
    if status == 0
        obj.settleSortRun(result);
    elseif isfile(recordFile)
        delete(recordFile);
    end
    RunLock.release(obj, "sort");
end

result.command    = command;
result.status     = status;
result.wait       = opts.Wait;
result.background = ~opts.Wait;
result.device     = opts.Device;
result.launched   = true;
result.previousDir = previousDir;

if ~isempty(obj.Manifest) && isa(obj.Manifest, 'Manifest')
    obj.Manifest.add("launchSorting", "Spawned " + what, ...
        struct('command', command, 'status', status, 'wait', opts.Wait, ...
        'device', opts.Device, 'resultsDir', result.resultsDir, 'previousDir', previousDir));
end
end


function s = sortOutput(resultsDir)
%sortOutput  The names, sizes and times of the sort in RESULTSDIR, [] without a spike_clusters.npy.
%   Equal before and after a run: the run left the earlier sort alone (both
%   drivers delete that sort's files before they sort).
L = [dir(fullfile(resultsDir, '*.npy')); dir(fullfile(resultsDir, 'cluster_*.tsv')); ...
    dir(fullfile(resultsDir, 'params.py'))];
s = [];
if any(strcmpi({L.name}, 'spike_clusters.npy'))
    s = {{L.name}, [L.bytes], [L.datenum]};
end
end


function putBackCuration(previousDir, resultsDir)
%putBackCuration  Move the curation setAsideCuration moved to PREVIOUSDIR back into RESULTSDIR.
%   For a run that did not start, or failed before it touched the earlier
%   sort: that sort is as it was.
L = dir(previousDir);
for k = reshape(L(~ismember({L.name}, {'.', '..'})), 1, [])
    if ~isfile(fullfile(resultsDir, k.name)) && ~isfolder(fullfile(resultsDir, k.name))
        movefile(fullfile(previousDir, k.name), fullfile(resultsDir, k.name));
    end
end
[~, ~] = rmdir(previousDir);   % only when it is empty now
end


function previous = setAsideCuration(resultsDir, sorter)
%setAsideCuration  Move an earlier sort's curation out of RESULTSDIR.
%   Returns the previous_<yyyyMMdd_HHmmss> folder the files went to, ""
%   when there was nothing to move. See launchSorting's help for the files;
%   SORTER says which label files are the sorter's own.
if sorter == "kilosort4"
    ksOwn = ["cluster_KSLabel.tsv" "cluster_ContamPct.tsv" "cluster_Amplitude.tsv"];
else
    ksOwn = ["cluster_SILabel.tsv" "cluster_si_unit_ids.tsv" "cluster_channel_group.tsv"];
end
D = dir(fullfile(resultsDir, 'cluster_*.tsv'));
names = string({D(~[D.isdir]).name});
names = names(~ismember(lower(names), lower(ksOwn)));
group = strcmpi(names, "cluster_group.tsv");
if any(group) && ~EphysDataset.phyCurated(resultsDir)
    names(group) = [];                            % the sorter's copy of cluster_KSLabel / SILabel.tsv
end
if isfolder(fullfile(resultsDir, '.phy'))
    names(end+1) = ".phy";
end
previous = "";
if isempty(names); return; end
stamp = "previous_" + string(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
previous = string(fullfile(resultsDir, stamp));
n = 1;
while isfolder(previous) || isfile(previous)   % a second new sort within the same second
    n = n + 1;
    previous = string(fullfile(resultsDir, stamp + "_" + n));
end
mkdir(previous);
for k = 1:numel(names)
    [ok, msg] = movefile(fullfile(resultsDir, names(k)), fullfile(previous, names(k)));
    if ~ok
        for j = 1:k - 1                           % put them back: a retry starts over
            movefile(fullfile(previous, names(j)), fullfile(resultsDir, names(j)));
        end
        [~, ~] = rmdir(previous);
        error('EphysDataset:launchSorting:SetAsideFailed', ...
            ['Could not move %s of the earlier sort out of the way of the new one (%s). ' ...
             'Close phy if it has %s open.'], names(k), msg, resultsDir);
    end
end
fprintf('Moved the earlier sort''s curation (%s) to %s\n', strjoin(names, ", "), previous);
end
