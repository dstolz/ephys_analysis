function test_SortingConcurrency()
%test_SortingConcurrency  Background Kilosort4 runs go Sorting.MaxConcurrent at a time.
%   Uses stand-in "python" executables: .cmd files that note their start
%   and end in a shared timeline file, sleep ~2 s and write ks4_status.json
%   (or exit without one), so the pipeline's slot handling is checked
%   without Kilosort4 or a GPU. Checks EphysDataset.sortRunState,
%   sortingSlot and waitForSortingSlot, the pipeline with one and two
%   slots, a run that exits
%   without a status, runs started elsewhere (PriorRuns), a cancel while
%   waiting, blocking runs, GPUs shared out (Sorting.Devices, the
%   driver's --device), runs handed to a queue (QueueFcn, launchSorting),
%   restated result rows, stopping a run that is going (stopSortRun) and
%   counting its processes (sortRunProcesses), runs whose paths hold & ^
%   ( ) and spaces (ks4_launch.cmd), a new sort setting an earlier sort's
%   curation aside (previous_*), the warning for several runs at once
%   on one GPU, the run record of a run() that launched background
%   runs, and a run() of the artifacts and sorting steps together, dataset
%   by dataset (overlapSorting: each sort starts once its dataset's
%   artifacts are found, a run held while the slot is taken, a cancel
%   while one is held), and the .bin written apart from the run's files
%   (writeSortBin, runKilosort BinWritten) and, with Parallel on, on a
%   worker of the process pool while the next datasets' artifacts are
%   found. Windows only (the stand-ins are batch files).
%
%   Usage:  test_SortingConcurrency

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end

if ~ispc
    fprintf('  (skipped: the stand-in executables are Windows batch files)\n');
    return
end

root = fullfile(tempdir, sprintf('SortConc_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's')); %#ok<NASGU>

% ---- fixtures: three recordings, one probe --------------------------------------
rng(3);
Fs = 30000; numAmp = 4; spb = 128; nSamp = 4 * spb;
proj = fullfile(root, 'proj');
for s = 1:3
    f = fullfile(proj, sprintf('M%d_260101_120000', s));
    mkdir(f);
    writeSyntheticRHD(fullfile(f, sprintf('M%d_260101_120000.rhd', s)), ...
        uint16(randi([0 65535], numAmp, nSamp)), zeros(1, nSamp), Fs, spb);
end
probeFile = fullfile(root, 'probe.json');
writeJsonFile(probeFile, struct('chanMap', 0:numAmp-1, 'xc', zeros(1, numAmp), 'yc', (0:numAmp-1) * 20, ...
    'kcoords', zeros(1, numAmp), 'n_chan', numAmp));

fprintf('\n== 1. EphysDataset.sortRunState ==\n');
rd = fullfile(root, 'state'); mkdir(rd);
sf = fullfile(rd, 'ks4_status.json');
ex = fullfile(rd, char(EphysDataset.SortExitMarker));
check(EphysDataset.sortRunState(sf) == "running", 'no status and no exit marker: running');
writelines('{"state": "do', sf);
check(EphysDataset.sortRunState(sf) == "running", 'a status caught mid-write reads as running');
writelines('', ex);
[st, msg] = EphysDataset.sortRunState(sf);
check(st == "error" && contains(msg, "unreadable"), 'an unreadable status after the process exited is an error');
delete(sf);
[st, msg] = EphysDataset.sortRunState(sf);
check(st == "error" && contains(msg, "exited without writing"), 'exited without a status: error, saying so');
writelines('{"state": "error", "message": "CUDA out of memory"}', sf);
[st, msg] = EphysDataset.sortRunState(sf);
check(st == "error" && msg == "CUDA out of memory", 'the driver''s error state and message');
delete(ex);
writelines('{"state": "done", "num_units": 5}', sf);
check(EphysDataset.sortRunState(sf) == "done", 'the driver''s done state');

fprintf('\n== 2. sortingSlot and waitForSortingSlot ==\n');
t0 = tic;
r1 = struct('statusFile', string(sf), 'device', "");
dev = waitForSortingSlot(r1, 1);
waitForSortingSlot([], 1);
check(toc(t0) < 1 && dev == "", 'returns at once when the runs have finished (or there are none), with no device');
sf2 = string(fullfile(root, 'state2', 'ks4_status.json')); mkdir(fileparts(sf2));
r2 = struct('statusFile', sf2, 'device', "");
ticks = 0;
    function tick(nRunning, nFinished)
        ticks = ticks + 1;
        check(nRunning == 1 && nFinished == 1, 'TickFcn gets the running / finished counts');
        writelines('{"state": "done"}', sf2);   % the run finishes while waiting
    end
waitForSortingSlot([r1 r2], 2);
check(ticks == 0, 'one running of two slots: no wait');
waitForSortingSlot([r1 r2], 1, Period=0.1, TickFcn=@tick);
check(ticks == 1, 'one running of one slot: waits until it finishes');
% Devices: runs on cuda:0 (three, one of them done) and cuda:1 (one).
rs = struct('statusFile', {}, 'device', {});
for j = 1:4
    f = string(fullfile(root, sprintf('dev%d', j), 'ks4_status.json')); mkdir(fileparts(f));
    rs(j).statusFile = f;
end
[rs.device] = deal("cuda:0", "cuda:0", "cuda:1", "cuda:0");
writelines('{"state": "done"}', rs(4).statusFile);
[free, dev, nRun, nFin] = sortingSlot(rs, 4, ["cuda:0" "cuda:1"]);
check(free && dev == "cuda:1" && nRun == 3 && nFin == 1, 'the device the fewest running runs use (a finished run no longer counts)');
[~, dev] = sortingSlot(rs(3), 4, ["cuda:0" "cuda:1"]);
check(dev == "cuda:0", 'a device nothing runs on goes first');
[~, dev] = sortingSlot(rs([1 3]), 4, ["cuda:0" "cuda:1"]);
check(dev == "cuda:0", 'a tie goes to the first listed device');
free = sortingSlot(rs, 3, ["cuda:0" "cuda:1"]);
check(~free, 'three running of three slots: no slot');
[~, dev] = sortingSlot(rs, 4, strings(1, 0));
check(dev == "", 'no devices: no device');
check(isequal(EphysDataset.isTorchDevice(["cuda:1" "cpu" "cuda" "gpu1" "cuda:x" ""]), [true true true false false false]), ...
    'isTorchDevice accepts cpu / cuda / cuda:N only');

fprintf('\n== 3. one slot ==\n');
tl = fullfile(root, 'timeline3.txt');
fake = makeFake(root, 'fake3.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out3'));
check(numel(S.launched) == 3 && all(S.results.Status == "launched"), 'all three datasets launched');
[maxRun, nEvents] = concurrency(tl);
check(nEvents == 6 && maxRun == 1, sprintf('never more than one at a time (max %d over %d events)', maxRun, nEvents));
check(S.nWaitMsgs > 0 && max(S.waitingSeen) == 2, 'progress while waiting: a slot message, with 2 datasets still to start');
check(S.pipe.SortingWaiting == 0, 'SortingWaiting is 0 once every dataset has started');
check(S.allExited, 'each run left its exit marker once its process ended');
check(all(arrayfun(@(r) EphysDataset.sortRunState(r.statusFile) == "done", S.launched)), 'every run reports done');

fprintf('\n== 4. two slots ==\n');
tl = fullfile(root, 'timeline4.txt');
fake = makeFake(root, 'fake4.cmd', tl, true);
S = runScenario(proj, probeFile, 2, fake, fullfile(root, 'out4'));
[maxRun, nEvents] = concurrency(tl);
check(numel(S.launched) == 3 && nEvents == 6 && maxRun == 2, sprintf('two at a time (max %d over %d events)', maxRun, nEvents));
check(all(arrayfun(@(r) isfile(fullfile(r.resultsDir, 'settings.json')), S.launched)), ...
    'runKilosort wrote each run''s files before launching');

fprintf('\n== 5. a run that exits without a status frees its slot ==\n');
tl = fullfile(root, 'timeline5.txt');
fake = makeFake(root, 'fake5.cmd', tl, false);
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out5'));
[maxRun, nEvents] = concurrency(tl);
check(~S.timedOut && numel(S.launched) == 3 && nEvents == 6 && maxRun == 1, 'all three ran, one at a time, without hanging');
[st, msg] = EphysDataset.sortRunState(S.launched(1).statusFile);
check(st == "error" && contains(msg, "exited without writing"), 'the run counts as failed');

fprintf('\n== 6. runs started elsewhere take slots (PriorRuns) ==\n');
tl = fullfile(root, 'timeline6.txt');
fake = makeFake(root, 'fake6.cmd', tl, true);
priorDir = fullfile(root, 'prior'); mkdir(priorDir);
prior = EphysPipeline.sortRun("elsewhere", struct('statusFile', fullfile(priorDir, 'ks4_status.json'), ...
    'resultsDir', priorDir, 'stdoutLog', fullfile(priorDir, 'ks4_run.log'), 'device', ""));
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out6'), PriorRuns=prior);
check(S.waitedForPrior, 'the first dataset waited for the earlier run to finish');
check(numel(S.launched) == 3, 'then all three launched');

fprintf('\n== 7. cancel while waiting for a slot ==\n');
tl = fullfile(root, 'timeline7.txt');
fake = makeFake(root, 'fake7.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out7'), CancelOnWait=true);
check(S.errorId == "EphysPipeline:Canceled", 'runSorting ends with EphysPipeline:Canceled');
check(numel(S.launched) == 1 && isequal(S.results.Status.', ["launched" "canceled" "canceled"]), ...
    'the running dataset carries on; the other two are canceled');
sel = S.pipe.selected();
check(isfile(sel(2).BinFile) && ~isfile(RunLock.file(sel(2), "sort")) && ~isfile(RunLock.file(sel(3), "sort")), ...
    'the one canceled while it waited for a slot, its files written, gives its sort lock up');

fprintf('\n== 8. blocking runs go one at a time, without the slot wait ==\n');
tl = fullfile(root, 'timeline8.txt');
fake = makeFake(root, 'fake8.cmd', tl, true);
S = runScenario(proj, probeFile, 3, fake, fullfile(root, 'out8'), Execution="blocking");
[maxRun, nEvents] = concurrency(tl);
check(all(S.results.Status == "done") && isempty(S.launched) && S.nWaitMsgs == 0, 'three blocking runs, done, no background launches');
check(nEvents == 6 && maxRun == 1, 'blocking ignores MaxConcurrent: one at a time');

fprintf('\n== 9. two slots, two GPUs (Sorting.Devices) ==\n');
tl = fullfile(root, 'timeline9.txt');
fake = makeFake(root, 'fake9.cmd', tl, true);
S = runScenario(proj, probeFile, 2, fake, fullfile(root, 'out9'), Devices=["cuda:0" "cuda:1"]);
[maxRun, nEvents, shared] = concurrency(tl);
check(numel(S.launched) == 3 && nEvents == 6 && maxRun == 2, sprintf('two at a time (max %d over %d events)', maxRun, nEvents));
check(isequal([S.launched(1:2).device], ["cuda:0" "cuda:1"]) && ismember(S.launched(3).device, ["cuda:0" "cuda:1"]), ...
    'the first two runs get one GPU each, the third a freed one');
check(~shared, 'no two runs going at once shared a GPU (the drivers got --device)');
check(all(contains(S.results.Message, "background run on cuda:")), 'the result rows name the GPU');
tl = fullfile(root, 'timeline9b.txt');
fake = makeFake(root, 'fake9b.cmd', tl, true);
runScenario(proj, probeFile, 1, fake, fullfile(root, 'out9b'), Execution="blocking", Devices=["cuda:1" "cuda:0"]);
L = strtrim(readlines(tl)); L = L(startsWith(L, "start"));
check(numel(L) == 3 && all(endsWith(L, "--device cuda:1")), 'blocking runs go on the first device');

fprintf('\n== 10. runs handed to a queue (QueueFcn) ==\n');
tl = fullfile(root, 'timeline10.txt');
fake = makeFake(root, 'fake10.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out10'), Queue=true);
check(~isfile(tl) && isempty(S.launched) && S.nWaitMsgs == 0, 'the step started nothing and never waited for a slot');
check(numel(S.queued) == 3 && all(S.results.Status == "queued") && S.pipe.SortingWaiting == 0, ...
    'each dataset went to QueueFcn, its row "queued"');
check(all(arrayfun(@(q) ~q.res.launched && isfile(q.res.binFile) && isfile(q.res.settingsPath), S.queued)), ...
    'the queued runs have their .bin and run files written, not launched');
launched = [];
for q = S.queued
    device = waitForSortingSlot(launched, 1, Devices="cuda:0", Period=0.25);
    res = q.d.launchSorting(q.res, Wait=false, Device=device);
    launched = [launched, res]; %#ok<AGROW>
    S.pipe.updateResult("sorting", q.d.Name, res.resultsDir, "launched", "started from the queue");
end
waitForSortingSlot(launched, 1, Period=0.25);
[maxRun, nEvents] = concurrency(tl);
check(nEvents == 6 && maxRun == 1 && all(arrayfun(@(r) EphysDataset.sortRunState(r.statusFile) == "done", launched)), ...
    'launchSorting starts them later, one at a time, and they finish');
check(all(S.pipe.Results.Status == "launched") && all(startsWith(S.pipe.Results.Message, "started from the queue")), ...
    'updateResult restates each row');
check(all([launched.launched]) && all([launched.device] == "cuda:0") && all(contains(string({launched.command}), "--device cuda:0")), ...
    'launchSorting records the device and the command it ran');
waitForExits(launched);

fprintf('\n== 11. restating result rows ==\n');
T = EphysPipeline.emptyResults();
T(1, :) = {"sorting", "A", "launched", "background run", "C:/out/A/kilosort4", 12};
T(2, :) = {"sorting", "B", "launched", "background run", "C:/out/B/kilosort4", 5};
T2 = EphysPipeline.restateResult(T, "sorting", "B", "C:/out/B/kilosort4", "error", "Kilosort4 failed: boom", 100);
check(T2.Status(2) == "error" && T2.Message(2) == "Kilosort4 failed: boom" && T2.Seconds(2) == 105 && isequal(T2(1, :), T(1, :)), ...
    'the matching row takes the status and message, its Seconds grows, the others stay');
check(isequal(EphysPipeline.restateResult(T, "sorting", "C", "x", "done", "", 0), T), 'no matching row: unchanged');

fprintf('\n== 12. stopping a run that is going (stopSortRun) ==\n');
tl = fullfile(root, 'timeline12.txt');
fake = makeFake(root, 'fake12.cmd', tl, true, 30);   % would sort for ~30 s
S = runScenario(proj, probeFile, 1, fake, fullfile(root, 'out12'), Queue=true);
q = S.queued(1);
res = q.d.launchSorting(q.res, Wait=false);
t0 = tic;
while toc(t0) < 10 && ~isfile(tl); pause(0.1); end   % the stand-in has started
idle = string(fullfile(root, 'idle_run', 'ks4_status.json'));   % a folder nothing runs in
n = EphysDataset.sortRunProcesses([string(res.statusFile), idle]);
check(n(1) >= 1 && n(2) == 0, sprintf(['sortRunProcesses counts the processes of the run going (%g), ' ...
    'and none for a folder nothing runs in'], n(1)));
[stopped, msg] = EphysDataset.stopSortRun(res.statusFile);
[st, why] = EphysDataset.sortRunState(res.statusFile);
check(stopped && ~isempty(regexp(msg, '^stopped [1-9]\d* process\(es\)$', 'once')), ...
    sprintf('stopSortRun ended the run''s processes (%s)', msg));
check(st == "canceled" && why == "stopped by the user" && isfile(fullfile(res.resultsDir, EphysDataset.SortExitMarker)), ...
    'its status says canceled, and the exit marker is there');
pause(3);
L = strtrim(readlines(tl)); L(L == "") = [];
check(isscalar(L) && startsWith(L, "start"), 'the stand-in never reached its end (the process tree was killed)');
check(EphysDataset.sortRunProcesses(res.statusFile) == 0, 'no process of it is left');
check(~EphysDataset.stopSortRun(res.statusFile), 'a run that is not going is left alone');
[free, ~, nRun, nFin] = sortingSlot(res, 1);
check(free && nRun == 0 && nFin == 1, 'a stopped run frees its slot');

fprintf('\n== 13. paths with & ^ ( ) and spaces ==\n');
odd = fullfile(root, 'R&D (x)^y');   % the stand-in and the run folders below it
mkdir(odd);
tl = fullfile(root, 'timeline13.txt');
fake = makeFake(odd, 'fake py.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(odd, 'out 13'));
[maxRun, nEvents] = concurrency(tl);
check(numel(S.launched) == 3 && all(S.results.Status == "launched") && nEvents == 6 && maxRun == 1 ...
    && all(arrayfun(@(r) EphysDataset.sortRunState(r.statusFile) == "done", S.launched)), ...
    'background runs start, one at a time, and finish');
check(S.allExited && all(arrayfun(@(r) isfile(fullfile(r.resultsDir, 'ks4_launch.cmd')), S.launched)), ...
    'each left its exit marker, and its ks4_launch.cmd in the run folder');
tl = fullfile(root, 'timeline13b.txt');
fake = makeFake(odd, 'fake13b.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(odd, 'out 13b'), Execution="blocking");
[~, nEvents] = concurrency(tl);
check(all(S.results.Status == "done") && nEvents == 6, 'blocking runs');
tl = fullfile(root, 'timeline13d.txt');
fake = makeFake(root, 'fake13d.cmd', tl, true);
S = runScenario(proj, probeFile, 1, fake, fullfile(root, ['Donn' char(233) 'es ' char(181) 'V'], 'out 13d'));
check(numel(S.launched) == 3 && S.allExited && all(arrayfun(@(r) EphysDataset.sortRunState(r.statusFile) == "done", S.launched)), ...
    'run folders whose names are not ASCII (ks4_launch.cmd is UTF-8)');
tl = fullfile(root, 'timeline13c.txt');
fake = makeFake(odd, 'fake13c.cmd', tl, true, 30);
S = runScenario(proj, probeFile, 1, fake, fullfile(odd, 'out 13c'), Queue=true);
res = S.queued(1).d.launchSorting(S.queued(1).res, Wait=false);
t0 = tic;
while toc(t0) < 10 && ~isfile(tl); pause(0.1); end
check(EphysDataset.sortRunProcesses(res.statusFile) >= 1, 'sortRunProcesses finds the processes of such a run');
[stopped, msg] = EphysDataset.stopSortRun(res.statusFile);
check(stopped && ~isempty(regexp(msg, '^stopped [1-9]\d* process\(es\)$', 'once')) ...
    && EphysDataset.sortRunState(res.statusFile) == "canceled", sprintf('stopSortRun ends such a run (%s)', msg));
pause(3);
L = strtrim(readlines(tl)); L(L == "") = [];
check(isscalar(L) && startsWith(L, "start") && waitForExits(res), 'its stand-in never reached its end; the launcher closed');

fprintf('\n== 14. a new sort sets the earlier sort''s curation aside ==\n');
d = EphysDataset(fullfile(proj, 'M1_260101_120000'));
d.OutputDir = fullfile(root, 'out14');
d.ProbeFile = probeFile;
d.PythonExe = makeFake(root, 'fake14.cmd', fullfile(root, 'timeline14.txt'), true);
ks = d.kilosortDir();
makePhyFixture(ks, Fs);   % an earlier sort, curated in phy
EphysDataset.writeUnitNotes(ks, [0; 1], ["clear refractory period"; "two cells?"]);
writelines(["cluster_id" + sprintf('\t') + "quality"; "0" + sprintf('\t') + "great"], fullfile(ks, 'cluster_quality.tsv'));
writelines("cluster_id", fullfile(ks, 'cluster_info.tsv'));
mkdir(fullfile(ks, '.phy'));
writelines("cache", fullfile(ks, '.phy', 'memcache.pkl'));
curation = ["cluster_group.tsv" "cluster_info.tsv" "cluster_notes.tsv" "cluster_quality.tsv"];
res = d.runKilosort(Launch=false);
fid = fopen(fullfile(ks, 'cluster_notes.tsv'), 'r');   % held open, as phy would
errId = '';
try
    d.launchSorting(res, Wait=true);
catch ME
    errId = ME.identifier;
end
fclose(fid);
check(strcmp(errId, 'EphysDataset:launchSorting:SetAsideFailed') && all(isfile(fullfile(ks, curation))) ...
    && isempty(dir(fullfile(ks, 'previous_*'))), ...
    'a file that cannot be moved: nothing starts, the files moved so far are back');
res = d.launchSorting(res, Wait=true);
prev = res.previousDir;
check(startsWith(prev, fullfile(ks, 'previous_')) && all(isfile(fullfile(prev, curation))) ...
    && isfile(fullfile(prev, '.phy', 'memcache.pkl')) && res.status == 0, ...
    'moved: the notes, phy''s labels, a custom label, cluster_info.tsv and .phy');
check(~any(isfile(fullfile(ks, curation))) && ~isfolder(fullfile(ks, '.phy')) ...
    && all(isfile(fullfile(ks, ["cluster_KSLabel.tsv" "spike_clusters.npy" "templates.npy"]))), ...
    'Kilosort4''s own output stays for the new sort to overwrite');
[ids, notes] = EphysDataset.readUnitNotes(prev);
U = EphysDataset.readPhyUnits(ks, IncludeNoise=true);
check(isequal(ids, [0; 1]) && notes(2) == "two cells?" && all(U.notes == "") && ~U.curated, ...
    'the earlier notes are kept there, and none land on the new sort''s units');
runs = d.tracker().KilosortRuns;
check(isscalar(runs) && strcmp(runs.Dir, ks), 'DatasetTracker does not take the previous_ folder for a sort');
res = d.launchSorting(res, Wait=true);
check(res.previousDir == "" && isscalar(dir(fullfile(ks, 'previous_*'))), 'nothing to set aside: no new folder');
copyfile(fullfile(ks, 'cluster_KSLabel.tsv'), fullfile(ks, 'cluster_group.tsv'));
res = d.launchSorting(res, Wait=true);
check(res.previousDir == "" && isfile(fullfile(ks, 'cluster_group.tsv')), ...
    'Kilosort4''s own cluster_group.tsv (a copy of cluster_KSLabel.tsv) is not curation');

% A blocking run that fails before it touches the earlier sort: the curation goes back.
dF = EphysDataset(fullfile(proj, 'M1_260101_120000'));
dF.OutputDir = fullfile(root, 'out14f');
dF.ProbeFile = probeFile;
dF.PythonExe = makeFake(root, 'fake14f.cmd', fullfile(root, 'timeline14f.txt'), false, 1);   % exits with 3, writes nothing
ks = dF.kilosortDir();
makePhyFixture(ks, Fs);
EphysDataset.writeUnitNotes(ks, [0; 1], ["clear refractory period"; "two cells?"]);
curation = ["cluster_group.tsv" "cluster_notes.tsv"];
ws = warning('off', 'EphysDataset:launchSorting:NonZeroExit');
res = dF.launchSorting(dF.runKilosort(Launch=false), Wait=true);
check(res.status ~= 0 && res.previousDir == "" && isempty(dir(fullfile(ks, 'previous_*'))) ...
    && all(isfile(fullfile(ks, curation))) && EphysDataset.phyCurated(ks), ...
    'a blocking run that fails at startup: the earlier sort keeps its phy labels and notes');
% One that deleted the earlier sort's spikes first, as run_ks4.py does: it stays aside.
dF.PythonExe = string(fullfile(root, 'fake14g.cmd'));
writelines(["@echo off"; "del ""%~dp1spike_clusters.npy"""; "exit /b 3"], dF.PythonExe, LineEnding="\r\n");
res = dF.launchSorting(dF.runKilosort(Launch=false), Wait=true);
warning(ws);
check(res.status ~= 0 && ~isfile(fullfile(ks, 'spike_clusters.npy')) && res.previousDir ~= "" ...
    && all(isfile(fullfile(res.previousDir, curation))) && ~any(isfile(fullfile(ks, curation))), ...
    'one that fails after it deleted the earlier sort''s spikes: the curation stays in previous_*');

fprintf('\n== 15. runs at once on one GPU: checkRun warns ==\n');
cfg = EphysPipelineConfig();
cfg.Project.Root = proj;
cfg.Project.OutputRoot = fullfile(root, 'out15');
cfg.Probe.DefaultProbeFile = probeFile;
cfg.Sorting.Enabled = true;
cfg.Sorting.PythonExe = makeFake(root, 'fake15.cmd', fullfile(root, 'timeline15.txt'), true);
cfg.Sorting.MaxConcurrent = 2;
pipe = EphysPipeline(cfg);
logged = strings(0, 1);
pipe.LogFcn = @noteLog;
pipe.checkRun(Steps="sorting");
check(any(contains(logged, "[validate] warning: 2 Kilosort4 runs at once all go on one GPU, Kilosort4's first")), ...
    'two runs at once and no GPU listed: checkRun warns that they share one GPU, and lets the run go on');
cfg.Sorting.Devices = ["cuda:0" "cuda:1"];
pipe.Config = cfg;
logged = strings(0, 1);
pipe.checkRun(Steps="sorting");
check(~any(contains(logged, "all go on one GPU")), 'a GPU per run: no warning');

    function noteLog(msg)
        logged(end+1, 1) = string(msg);
    end

fprintf('\n== 16. run(): the run record lists the background runs ==\n');
cfg = EphysPipelineConfig();
cfg.Name = "background record";
cfg.Project.Root = proj;
cfg.Project.OutputRoot = fullfile(root, 'out16');
cfg.Project.SaveScript = false;
cfg.Probe.DefaultProbeFile = probeFile;
cfg.Sorting.Enabled = true;
cfg.Sorting.PythonExe = makeFake(root, 'fake16.cmd', fullfile(root, 'timeline16.txt'), true, 1);
cfg.Sorting.MaxConcurrent = 3;
pipe = EphysPipeline(cfg);
pipe.LogFcn = [];
lastwarn('');
pipe.run();
[~, warnId] = lastwarn();
rec = readJsonFile(pipe.RunRecordFile, ErrorOnFail=false);
bg = [];
if isstruct(rec) && isfield(rec, 'backgroundRuns'); bg = rec.backgroundRuns; end
if iscell(bg); bg = [bg{:}]; end
check(pipe.RunRecordFile ~= "" && ~strcmp(warnId, 'EphysPipeline:RunRecord') && numel(bg) == 3 ...
    && isequal(sort(string({bg.name})), sort([pipe.LaunchedRuns.Name])) ...
    && isequal(sort(string({bg.resultsDir})), sort([pipe.LaunchedRuns.resultsDir])), ...
    'a run that launched background sorts writes its run record, naming each run and its folder');
waitForSortingSlot(pipe.LaunchedRuns, 1, Period=0.25);
waitForExits(pipe.LaunchedRuns);

fprintf('\n== 17. the sort lock, the record of a finished run ==\n');
d17 = EphysDataset(fullfile(proj, 'M1_260101_120000'));
d17.OutputDir = fullfile(root, 'out17');
d17.ProbeFile = probeFile;
d17.PythonExe = makeFake(root, 'fake17.cmd', fullfile(root, 'timeline17.txt'), true, 1);
res = d17.runKilosort(Launch=false);
lkFile = RunLock.file(d17, "sort");
check(isfile(lkFile) && ~RunLock.heldElsewhere(d17) && isstruct(res.processing) && startsWith(res.processing.options_hash, "cfg-") == false ...
    && strlength(res.processing.options_hash) == 16 && isempty(d17.Processing.sorting), ...
    'runKilosort takes the sort lock, and its record waits in the result: Processing.sorting is not set at launch');
binFile17 = d17.BinFile;
binTime = dir(binFile17).datenum;
lk = RunLock.read(d17, "sort");
lk.host = "OTHERHOST";
lk.pid = 4242;
lk.heartbeat_epoch = posixtime(datetime('now', 'TimeZone', 'UTC'));
writeJsonFile(lkFile, rmfield(lk, 'file'));
check(strcmp(errorIdOf(@() d17.runKilosort(Launch=false)), 'RunLock:Held') && dir(binFile17).datenum == binTime, ...
    'another session''s sort lock keeps runKilosort from writing the .bin');
delete(lkFile);
res = d17.runKilosort(Launch=false);   % the .bin is of these data and settings: kept (toBin Reuse)
check(dir(binFile17).datenum == binTime, 'a second sort of the same data does not write the .bin again');
res = d17.launchSorting(res, Wait=true);
recordFile = fullfile(res.resultsDir, EphysDataset.SortRecordFile);
check(res.status == 0 && isstruct(d17.Processing.sorting) && d17.Processing.sorting.options_hash == res.processing.options_hash ...
    && ~isfile(recordFile) && ~isfile(lkFile), ...
    'a blocking run that is done: its record is in Processing.sorting, the record file and the sort lock are gone');
d17.Processing.sorting = [];
d17.PythonExe = makeFake(root, 'fake17f.cmd', fullfile(root, 'timeline17f.txt'), false, 1);   % exits with 3, no status
ws = warning('off', 'EphysDataset:launchSorting:NonZeroExit');
res = d17.runKilosort(Wait=true);
warning(ws);
check(res.status ~= 0 && isempty(d17.Processing.sorting) && ~isfile(recordFile) && ~isfile(lkFile), ...
    'a run that fails records nothing and gives up the lock');
d17.PythonExe = makeFake(root, 'fake17b.cmd', fullfile(root, 'timeline17b.txt'), true, 1);
res = d17.runKilosort(Wait=false);
check(isfile(recordFile) && isfile(lkFile) && isempty(d17.Processing.sorting) && RunLock.read(d17, "sort").status_file == string(res.statusFile), ...
    'a background run: its record waits in the run folder, the sort lock names its status file');
rec17 = readJsonFile(recordFile);
check(isfield(rec17, 'host') && string(rec17.host) == LabBridge.host(), 'the record names the computer the run was launched on');
waitForSortingSlot(res, 1, Period=0.25);
waitForExits(res);
d17.writeManifest();
check(isstruct(d17.Processing.sorting) && ~isfile(recordFile) && ~isfile(lkFile) ...
    && string(readJsonFile(d17.manifestFile()).processing.sorting.options_hash) == string(d17.Processing.sorting.options_hash), ...
    'the next writeManifest after the run is done takes the record into Processing.sorting and the manifest, and ends the lock');
lk2 = struct('kind', "sort", 'host', string(getenv('COMPUTERNAME')), 'pid', feature('getpid') + 1, 'user', "x", ...
    'what', "sort", 'run_id', "", 'started', "2026-10-31 08:00:00", 'heartbeat', "2026-10-31 08:00:00", ...
    'heartbeat_epoch', 0, 'status_file', string(res.statusFile));
writeJsonFile(lkFile, lk2);
check(~RunLock.heldElsewhere(d17), 'a sort lock whose run has ended is stale, whoever took it');
delete(lkFile);

fprintf('\n== 18. a run whose launcher was killed frees its slot ==\n');
deadDir = fullfile(root, 'dead_run');
mkdir(deadDir);
deadStatus = string(fullfile(deadDir, 'ks4_status.json'));
check(sortRunLive(deadStatus) == "running" && EphysDataset.sortRunState(deadStatus) == "running", ...
    'a run with no status and no exit marker reads "running" at first');
% Two more, whose records say where they were launched: another computer, this one.
hostDirs = [string(fullfile(root, 'run_elsewhere')), string(fullfile(root, 'run_here'))];
hostStatus = fullfile(hostDirs, "ks4_status.json");
hosts = ["OTHERHOST", LabBridge.host()];
for j = 1:2
    mkdir(hostDirs(j));
    writeJsonFile(fullfile(hostDirs(j), EphysDataset.SortRecordFile), ...
        struct('status_file', hostStatus(j), 'sorter', "kilosort4", 'host', hosts(j), 'record', struct('x', 1)));
end
sortRunLive(hostStatus);   % first seen
pause(31);   % sortRunLive counts the processes of such a run once it has been seen for 30 s
check(sortRunLive(deadStatus) == "error" && isfile(fullfile(deadDir, EphysDataset.SortExitMarker)) ...
    && EphysDataset.sortRunState(deadStatus) == "error", ...
    'with no process left it is an error, and its exit marker is written for every other reader');
check(isequal(sortRunLive(hostStatus), ["running" "error"]) ...
    && isequal(isfile(fullfile(hostDirs, EphysDataset.SortExitMarker)), [false true]), ...
    'a run launched on another computer has no process here: it stays "running", and no exit marker is written');
[free, ~, nRun] = sortingSlot(struct('statusFile', char(deadStatus), 'device', ""), 1);
check(free && nRun == 0, 'sortingSlot no longer counts it as running');

fprintf('\n== 19. run(): artifacts and background sorting go dataset by dataset ==\n');
cfg = EphysPipelineConfig();
cfg.Project.Root = proj;
cfg.Project.SaveScript = false;
cfg.Probe.DefaultProbeFile = probeFile;
% Detection on, its threshold above the fixture's noise (uniform over the
% full ADC range): every dataset is scanned, nothing found, so sorting
% does not refuse a recording that is all artifact.
cfg.Artifacts.Enabled = true; cfg.Artifacts.Method = "microvolts"; cfg.Artifacts.Threshold = 1e5; cfg.Artifacts.MinChannels = 1;
cfg.Sorting.Enabled = true;
cfg.Sorting.MaxConcurrent = 1;
check(EphysPipeline.overlapSorting(cfg, ["artifacts" "sorting"]) && ~EphysPipeline.overlapSorting(cfg, "sorting"), ...
    'overlapSorting: both steps, background sorting');
cB = cfg; cB.Sorting.Execution = "blocking";
cD = cfg; cD.Sorting.DryRun = true;
check(~EphysPipeline.overlapSorting(cB, ["artifacts" "sorting"]) && ~EphysPipeline.overlapSorting(cD, ["artifacts" "sorting"]), ...
    'not with blocking sorting, nor with the Sorting step''s DryRun');

% One slot and 6-s runs: the first sort starts right after the first
% dataset's artifacts, and the other two datasets' artifacts are found
% while it sorts (their runs held for the slot).
tl19 = fullfile(root, 'timeline19.txt');
cfg.Project.OutputRoot = fullfile(root, 'out19');
cfg.Sorting.PythonExe = makeFake(root, 'fake19.cmd', tl19, true, 6);
O = overlapScenario(cfg, "");
R = O.results;
artRows = R(R.Step == "artifacts", :);
sortRows = R(R.Step == "sorting", :);
check(O.errorId == "" && height(artRows) == 3 && all(artRows.Status == "done") ...
    && height(sortRows) == 3 && all(sortRows.Status == "launched"), ...
    'every dataset''s artifacts found and its sort launched, one row each');
check(any(contains(O.logged, "--- steps: artifacts + sorting, dataset by dataset")) ...
    && ~any(contains(O.logged, "--- step: sorting ---")), 'the log names the two steps together');
check(numel(O.artRowsAtLaunch) == 3 && O.artRowsAtLaunch(1) == 1, ...
    'the first sort starts once the first dataset''s artifacts are found, before the next dataset''s');
check(numel(O.artRowsAtLaunch) == 3 && all(O.artRowsAtLaunch(2:3) == 3), ...
    'the detection does not wait for a slot: every dataset''s artifacts are found before the second sort starts');
check(O.sawQueued && any(contains(O.logged, "every Kilosort4 slot is taken")), ...
    'a run that finds the slot taken is held, its row "queued", and restated "launched" when it starts');
[maxRun, nEvents] = concurrency(tl19);
check(nEvents == 6 && maxRun == 1, sprintf('still one run at a time (max %d over %d events)', maxRun, nEvents));
check(O.allExited && all(arrayfun(@(r) EphysDataset.sortRunState(r.statusFile) == "done", O.launched)) ...
    && O.pipe.SortingWaiting == 0, 'every run reports done; SortingWaiting is 0');

% A cancel while a run is held: it never starts.
cfg.Project.OutputRoot = fullfile(root, 'out19c');
cfg.Sorting.PythonExe = makeFake(root, 'fake19c.cmd', fullfile(root, 'timeline19c.txt'), true, 6);
O = overlapScenario(cfg, "queued");
R = O.results;
st = @(step, k) R.Status(R.Step == step & R.Dataset == O.names(k));
check(O.canceled && isscalar(O.launched) && st("sorting", 1) == "launched" && st("sorting", 2) == "canceled" ...
    && st("sorting", 3) == "canceled" && st("artifacts", 3) == "canceled", ...
    'a cancel while a run is held: the run going carries on, the held one and the datasets after it are canceled');
sel = O.pipe.selected();
check(isfile(sel(2).BinFile) && ~isfile(RunLock.file(sel(2), "sort")), 'the held run that never started gives its sort lock up');

fprintf('\n== 20. the .bin written apart (writeSortBin, BinWritten), on the process pool ==\n');
d20 = EphysDataset(fullfile(proj, 'M2_260101_120000'));
d20.OutputDir = fullfile(root, 'out20');
d20.ProbeFile = probeFile;
d20.PythonExe = makeFake(root, 'fake20.cmd', fullfile(root, 'timeline20.txt'), true, 1);
check(strcmp(errorIdOf(@() d20.runKilosort(Launch=false, BinWritten=true)), 'EphysDataset:runKilosort:BinMissing') ...
    && ~isfile(d20.BinFile) && ~isfile(RunLock.file(d20, "sort")), ...
    'BinWritten without the .bin: BinMissing, nothing written, the sort lock given up');
check(strcmp(errorIdOf(@() d20.writeSortBin(ArtifactIntervals=[0 1e6], Caller="runSpikeInterface")), ...
    'EphysDataset:runSpikeInterface:MostlySilenced') && ~isfile(d20.BinFile), ...
    'writeSortBin refuses a recording mostly erased, under its caller''s identifier');
rec20 = d20.writeSortBin(ArtifactIntervals=zeros(0, 2));
[bd, bn] = fileparts(d20.BinFile);
sidecar = fullfile(bd, bn + ".json");
delete(sidecar);   % a .bin that toBin's Reuse would not keep: runKilosort must not write it again
res = d20.runKilosort(Launch=false, BinWritten=true);
check(isstruct(rec20) && isequal(rec20, d20.Processing.bin) && isfile(d20.BinFile) && ~isfile(sidecar) ...
    && isfile(res.settingsPath) && ~res.launched, ...
    'writeSortBin writes the .bin and returns its record; runKilosort BinWritten=true writes the run files only');
RunLock.release(d20, "sort");

if license('test', 'Distrib_Computing_Toolbox') && exist('gcp', 'file')
    hadPool = ~isempty(gcp('nocreate'));
    tl20 = fullfile(root, 'timeline20p.txt');
    cfg.Project.OutputRoot = fullfile(root, 'out20p');
    cfg.Parallel.Enabled = true;
    cfg.Sorting.MaxConcurrent = 1;
    cfg.Sorting.PythonExe = makeFake(root, 'fake20p.cmd', tl20, true, 2);
    O = overlapScenario(cfg, "");
    R = O.results;
    sortRows = R(R.Step == "sorting", :);
    check(O.errorId == "" && height(sortRows) == 3 && all(sortRows.Status == "launched") && numel(O.launched) == 3, ...
        'Parallel on: every dataset''s .bin written on a worker, then its run launched');
    check(nnz(contains(O.logged, "its .bin is written on a parallel worker")) == 3, ...
        'the log says each .bin went to a worker');
    check(all(arrayfun(@(x) isfile(x.BinFile) && isstruct(x.Processing.bin), O.pipe.selected())), ...
        'each .bin is there, and its record came back from the worker into the dataset''s Processing.bin');
    [maxRun, nEvents] = concurrency(tl20);
    check(nEvents == 6 && maxRun == 1, sprintf('still one run at a time (max %d over %d events)', maxRun, nEvents));
    if ~hadPool
        delete(gcp('nocreate'));
    end
else
    fprintf('  (pool scenario skipped: no Parallel Computing Toolbox)\n');
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_SortingConcurrency:Failures', '%d checks failed.', nFail);
end

end


function S = runScenario(proj, probeFile, maxConcurrent, fake, outRoot, opts)
%runScenario  Sort the three datasets, then wait for every run to end.
arguments
    proj
    probeFile
    maxConcurrent
    fake
    outRoot
    opts.PriorRuns struct = EphysPipeline.emptyRuns()
    opts.CancelOnWait (1,1) logical = false
    opts.Execution (1,1) string = "background"
    opts.Devices (1,:) string = strings(1, 0)
    opts.Queue (1,1) logical = false
end
cfg = EphysPipelineConfig();
cfg.Project.Root = proj;
cfg.Project.OutputRoot = outRoot;
cfg.Probe.DefaultProbeFile = probeFile;
cfg.Sorting.Enabled = true;
cfg.Sorting.PythonExe = fake;
cfg.Sorting.Execution = opts.Execution;
cfg.Sorting.MaxConcurrent = maxConcurrent;
cfg.Sorting.Devices = opts.Devices;
pipe = EphysPipeline(cfg);
pipe.LogFcn = [];
pipe.checkProbes();
pipe.reset();
pipe.PriorRuns = opts.PriorRuns;
S = struct('pipe', pipe, 'launched', EphysPipeline.emptyRuns(), 'nWaitMsgs', 0, ...
    'waitingSeen', [], 'waitedForPrior', false, 'timedOut', false, 'errorId', "", ...
    'results', [], 'allExited', false, 'queued', struct('d', {}, 'res', {}));
started = tic;
pipe.LaunchFcn = @(run) onLaunch(run);
if opts.Queue
    pipe.QueueFcn = @(d, res) onQueue(d, res);
end
pipe.ProgressFcn = @(evt) onProgress(evt);
try
    pipe.runSorting();
catch ME
    S.errorId = string(ME.identifier);
end
S.results = pipe.Results;
% Let the last runs finish (their processes gone too) before the next
% scenario and the cleanup.
waitForSortingSlot(S.launched, 1, Period=0.25);
S.allExited = waitForExits(S.launched);

    function onLaunch(run)
        S.launched(end+1) = run;
    end

    function onQueue(d, res)
        S.queued(end+1) = struct('d', d, 'res', res);
    end

    function onProgress(evt)
        if ~contains(evt.message, "waiting for a free Kilosort4 slot"); return; end
        S.nWaitMsgs = S.nWaitMsgs + 1;
        S.waitingSeen(end+1) = pipe.SortingWaiting;
        if ~isempty(opts.PriorRuns) && isempty(S.launched) && ~S.waitedForPrior
            S.waitedForPrior = true;
            writelines('{"state": "done"}', opts.PriorRuns(1).statusFile);   % the earlier run finishes
        end
        if opts.CancelOnWait
            pipe.cancel();
        end
        if toc(started) > 120   % a stuck slot must not hang the suite
            S.timedOut = true;
            pipe.cancel();
        end
    end
end


function O = overlapScenario(cfg, cancelOn)
%overlapScenario  run() the artifacts and sorting steps; wait for every run to end.
%   CANCELON "queued": cancel once a sorting row says "queued". O holds
%   the Results, the runs launched, for each launch the number of
%   artifacts rows then, whether a row was seen "queued", the log lines.
pipe = EphysPipeline(cfg);
O = struct('pipe', pipe, 'results', [], 'launched', EphysPipeline.emptyRuns(), 'artRowsAtLaunch', [], ...
    'sawQueued', false, 'logged', strings(0, 1), 'errorId', "", 'canceled', false, 'allExited', false, ...
    'names', string({pipe.selected().Name}));
started = tic;
pipe.LogFcn = @(msg) noteLine(msg);
pipe.LaunchFcn = @(run) onLaunch(run);
pipe.ProgressFcn = @(evt) onProgress();
try
    pipe.run(Steps=["artifacts" "sorting"]);
catch ME
    O.errorId = string(ME.identifier);
end
O.canceled = pipe.CancelRequested;
O.results = pipe.Results;
waitForSortingSlot(O.launched, 1, Period=0.25);
O.allExited = waitForExits(O.launched);

    function noteLine(msg)
        O.logged(end+1, 1) = string(msg);
    end

    function onLaunch(run)
        O.launched(end+1) = run;
        O.artRowsAtLaunch(end+1) = nnz(pipe.Results.Step == "artifacts");
    end

    function onProgress()
        if any(pipe.Results.Status == "queued")
            O.sawQueued = true;
            if cancelOn == "queued"; pipe.cancel(); end
        end
        if toc(started) > 120   % a stuck slot must not hang the suite
            pipe.cancel();
        end
    end
end


function id = errorIdOf(fcn)
%errorIdOf  The identifier of the error FCN() throws ('' for none).
id = '';
try
    fcn();
catch ME
    id = ME.identifier;
end
end


function allExited = waitForExits(runs)
%waitForExits  Wait (up to 10 s) until every run's process has left its exit marker.
t0 = tic;
allExited = false;
while ~allExited && toc(t0) < 10
    allExited = all(arrayfun(@(r) isfile(fullfile(r.resultsDir, EphysDataset.SortExitMarker)), runs));
    if ~allExited; pause(0.25); end
end
end


function fake = makeFake(folder, name, timeline, writeStatus, seconds)
%makeFake  A stand-in python.exe: note start / end, sleep, write the status.
%   Called as <fake> <driver.py> <config.json> [--device <device>]; the
%   driver sits in the run folder, where the pipeline expects
%   ks4_status.json (%~dp1). The start / end lines carry the run folder (in
%   quotes, for folders with & in them) and the device arguments. It sleeps
%   about SECONDS (default 2).
if nargin < 5; seconds = 2; end
L = ["@echo off"
    "echo start ""%~dp1"" %3 %4>> """ + timeline + """"
    "ping -n " + (seconds + 1) + " 127.0.0.1 > nul"
    "echo end ""%~dp1"" %3 %4>> """ + timeline + """"];
if writeStatus
    L(end+1) = "echo {""state"": ""done"", ""num_units"": 0}> ""%~dp1ks4_status.json""";
else
    L(end+1) = "exit /b 3";
end
fake = string(fullfile(folder, name));
writelines(L, fake, LineEnding="\r\n");
end


function [maxRun, nEvents, shared] = concurrency(timeline)
%concurrency  Most runs going at once, from the start / end lines in order,
%   and whether two runs going at once had the same --device.
maxRun = 0; nEvents = 0; shared = false;
if ~isfile(timeline); return; end
L = strtrim(readlines(timeline));
L(L == "") = [];
nEvents = numel(L);
going = strings(1, 0);   % the devices of the runs going
for k = 1:nEvents
    dev = regexp(L(k), '--device (\S+)', 'tokens', 'once');
    if isempty(dev); dev = ""; else; dev = string(dev{1}); end
    if startsWith(L(k), "start")
        shared = shared || (dev ~= "" && any(going == dev));
        going(end+1) = dev; %#ok<AGROW>
    else
        going(find(going == dev, 1)) = [];
    end
    maxRun = max(maxRun, numel(going));
end
end

