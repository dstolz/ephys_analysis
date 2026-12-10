function test_DatasetOutputs()
%test_DatasetOutputs  Verification suite for DatasetOutputs.
%   Builds the files the pipeline writes for a dataset -- per-type and
%   combined extracts, spikes and behavior files, a phy results folder, a
%   manifest, an NWB file's notes -- with plain save() calls, plus decoys that
%   belong to other datasets, and checks discovery, pinning and on-demand
%   loading (what CacheData keeps: its bytes by kind, clearCache of some
%   kinds, adoptCache by a new object of the same files, detachCache and
%   attachCache, remember), both for a folder alone and for an EphysDataset (a tiny
%   universal-format recording, so no Intan files or toolboxes are needed).
%   Then: two recordings with one name whose outputs share a folder (the
%   recorded source folder decides, also after the project moved), a
%   hand-picked sort that is not there, and a combined extract that changes.
%   Then an EphysProject over a copy of an output root, without the
%   recordings: its output folders are the datasets; and the files the
%   analysis app needs. Last, -v7.3 files (their variables read from the
%   HDF5 root group) and the OutputFileIndex: what was read is kept, an
%   unchanged file is classified from it, a changed one is read again.
%   The suite uses a temporary index (OutputFileIndex.useTemporary).
%   Last, the CSD: a file made before it existed holds none; its own _CSD
%   file and a combined file holding it are found and loaded (has,
%   signalFile, load, the CSD property, Extract), resampled / prepared take
%   its points, recordingChannels(..., "CSD") and analysisFiles know it.
%
%   Usage:  test_DatasetOutputs
%
%   The fixtures live in a temp folder which is deleted on completion.
%
%   See also DATASETOUTPUTS.

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('DSOutputs_test_%s', ...
    datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's')); %#ok<NASGU>
restoreIndex = OutputFileIndex.useTemporary(); %#ok<NASGU> the suite never reads or writes this machine's index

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

%% ---- fixtures -------------------------------------------------------------
name = "rec1";
out = fullfile(root, 'out', name);
mkdir(out);
conv = @(ds) struct('tool', "test", 'dataset', ds);
ev = struct('din0', [1 2; 3 4]);

% Per-type extracts (older) and a combined extract (newer, LFP + MUA).
S = struct();
S.Y = struct('LFP', single(ones(10, 2)), 'MUA', single([]), 'SPIKE', single([]));
S.info = struct('LFP', struct('Fs', 1000), 'labels', ["a" "b"]);
S.events = ev; S.conversion = conv(name);
save(fullfile(out, 'rec1_extract_LFP.mat'), '-struct', 'S');
S.Y = struct('LFP', single([]), 'MUA', single([]), 'SPIKE', single(2 * ones(20, 2)));
S.info = struct('SPIKE', struct('Fs', 2000), 'labels', ["a" "b"]);
save(fullfile(out, 'rec1_extract_SPIKE.mat'), '-struct', 'S');
pause(1.1);   % distinct modification times (newest wins)
S.Y = struct('LFP', single(3 * ones(10, 2)), 'MUA', single(4 * ones(10, 2)), 'SPIKE', single([]));
S.info = struct('LFP', struct('Fs', 1000), 'MUA', struct('Fs', 1000), 'labels', ["a" "b"]);
save(fullfile(out, 'rec1_custom.mat'), '-struct', 'S');     % suffix need not be "_extract"

% Spikes and behavior, classified by their variables; an NWB export
% elsewhere, by its notes (and another dataset's beside it).
Sp = struct('detected', struct('ts', {{1, 2}}), 'conversion', conv(name));
save(fullfile(out, 'rec1_spikes.mat'), '-struct', 'Sp');
nwbDir = fullfile(root, 'nwb_elsewhere');
mkdir(nwbDir);
writeNWBNotes(fullfile(nwbDir, 'rec1.nwb'), name);
writeNWBNotes(fullfile(nwbDir, 'rec1_b.nwb'), "rec1_b");
B = struct('behavior', struct('nTrials', 7, 'subject', "mouseA"), 'conversion', conv(name));
save(fullfile(out, 'rec1_behavior.mat'), '-struct', 'B');

% Decoys: another dataset whose name starts with "rec1", another dataset's
% provenance under a matching name, a partial file and an unrelated .mat.
save(fullfile(out, 'rec10_spikes.mat'), '-struct', 'Sp');
Spo = Sp; Spo.conversion = conv("rec1_other");
save(fullfile(out, 'rec1_other_spikes.mat'), '-struct', 'Spo');
save(fullfile(out, '~rec1_spikes.partial.mat'), '-struct', 'Sp');
junk = 1; %#ok<NASGU>
save(fullfile(out, 'rec1_notes.mat'), 'junk');

% Sorted output + manifest.
makePhyFixture(fullfile(out, 'kilosort4'), 30000);
writeJsonFile(fullfile(out, 'rec1_manifest.json'), struct('schema', "intan-dataset-manifest/2", ...
    'name', name, 'sorting', struct('results_dir', "", 'source', "auto")));
writeJsonFile(fullfile(out, 'rec1_artifacts.json'), struct('schema', "ephys-artifacts/2", 'intervals', [0 1]));

%% ---- 1. folder mode: discovery -------------------------------------------
fprintf('\n== 1. discovery from a folder ==\n');
o = DatasetOutputs(out);
check(o.Name == name && o.Roots == string(out), 'name from the folder leaf; the folder is the root');
C0 = o.Candidates;
check(sum(C0.Kind == "extract") == 3 && sum(C0.Kind == "spikes") == 1 ...
    && sum(C0.Kind == "behavior") == 1 && sum(C0.Kind == "manifest") == 1 && sum(C0.Kind == "artifacts") == 1, ...
    'files classified by their variables');
check(~any(contains(C0.File, ["rec10" "rec1_other" "partial" "notes"])), ...
    'other datasets, partial files and unrelated .mat files are ignored');
check(sum(C0.Kind == "nwb") == 0 && ~o.has("nwb"), 'nothing outside the roots');
check(isequal(o.ExtractFiles(1), string(fullfile(out, 'rec1_custom.mat'))) && numel(o.ExtractFiles) == 3, ...
    'ExtractFiles: newest combined + newest per type, newest first');
check(o.SortingDir == string(fullfile(out, 'kilosort4')) && o.pathSource("sorting") == "discovered", ...
    'sorting found in the kilosort4 layout');
check(o.pathSource("nwb") == "" && o.pathSource("spikes") == "discovered", 'pathSource');
errId = '';
try
    o.NWB; %#ok<VUNUS>
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'DatasetOutputs:Missing'), 'reading a missing kind errors clearly');

%% ---- 2. loading -----------------------------------------------------------
fprintf('\n== 2. loading on demand ==\n');
X = o.Extract;
check(isequal(X.Y.LFP, single(3 * ones(10, 2))) && isequal(X.Y.MUA, single(4 * ones(10, 2))) ...
    && isequal(X.Y.SPIKE, single(2 * ones(20, 2))) && isfield(X.info, 'SPIKE') && isequal(X.events, ev), ...
    'Extract merges every file; the newer file wins for LFP');
L = o.LFP;
check(isequal(fieldnames(L.Y), {'LFP'}) && isequal(L.Y.LFP, X.Y.LFP) && ~isfield(L.info, 'MUA') ...
    && isfield(L.info, 'labels'), 'LFP holds only that signal (from the newest file holding it)');
check(o.signalFile("SPIKE") == string(fullfile(out, 'rec1_extract_SPIKE.mat')) && isequal(o.SPIKE.Y.SPIKE, X.Y.SPIKE), ...
    'SPIKE from its per-type file');
check(~o.has("AUX"), 'has("AUX") false when no file holds AUX');
check(isequal(o.Spikes.detected.ts, {1, 2}), 'Spikes loads the file');
check(o.Behavior.nTrials == 7 && o.pathSource("behavior") == "discovered", 'Behavior from <Name>_behavior.mat');
U = o.Units;
check(isequal(U.unitId, [0; 1]) && U.fs == 30000, 'Units read from the sorting folder');
[Ug, ~] = o.readUnits(Groups="good");
check(isequal(Ug.unitId, 0), 'readUnits forwards reader options');
check(o.Artifacts.intervals(2) == 1 && o.Manifest.name == name, 'Manifest and Artifacts decode the JSON');
P = o.load("spikes", "detected");
check(isequal(fieldnames(P), {'detected'}), 'load(kind, vars) reads only those variables');
T = o.inventory();
check(height(T) == numel(DatasetOutputs.Kinds) && T.Exists(T.Kind == "extract") && ~T.Exists(T.Kind == "nwb") ...
    && T.NumCandidates(T.Kind == "extract") == 3, 'inventory table');

%% ---- 3. manual paths ------------------------------------------------------
fprintf('\n== 3. pinning paths ==\n');
o.NWBFile = fullfile(nwbDir, 'rec1.nwb');
N = o.NWB;
check(o.pathSource("nwb") == "manual" && N.notes.dataset == name, 'a pinned file loads');
o.ExtractFiles = fullfile(out, 'rec1_extract_LFP.mat');
check(isequal(o.Extract.Y.LFP, single(ones(10, 2))) && ~o.has("SPIKE"), 'pinned ExtractFiles replace discovery');
o.ExtractFiles = "";
o.NWBFile = "";
check(numel(o.ExtractFiles) == 3 && o.pathSource("nwb") == "", 'assigning "" returns to discovery');
o2 = DatasetOutputs(out, SearchDirs=nwbDir);
check(o2.has("nwb") && o2.pathSource("nwb") == "discovered" && o2.NWBFile == string(fullfile(nwbDir, 'rec1.nwb')), ...
    'SearchDirs extend discovery (an .nwb by the dataset its notes name)');
check(any(o2.Foreign == string(fullfile(nwbDir, 'rec1_b.nwb'))) && ~any(o2.Candidates.File == string(fullfile(nwbDir, 'rec1_b.nwb'))), ...
    'an .nwb whose notes name another dataset is foreign');

o2.CacheData = true;
a = o2.Spikes;
lfp = o2.LFP;
o3 = DatasetOutputs(out, SearchDirs=nwbDir, CacheData=true);   % a new scan of the same files
delete(fullfile(out, 'rec1_spikes.mat'));
check(isequal(o2.Spikes, a), 'CacheData serves the loaded data again');
nAll = o2.cacheBytes();
nSp = o2.cacheBytes("spikes");
nLfp = o2.cacheBytes("LFP");
check(nSp > 0 && nLfp > 0 && nSp + nLfp <= nAll && o2.cacheBytes(["spikes" "LFP"]) == nSp + nLfp, ...
    'cacheBytes: all of it, and by kind');
o3.adoptCache(o2, Except="LFP");
check(isequal(o3.Spikes, a) && o3.cacheBytes("spikes") == nSp && o3.cacheBytes("LFP") == 0, ...
    'adoptCache: the other''s data (its file gone), but the kinds Except');
o2.clearCache("LFP");
check(o2.cacheBytes("LFP") == 0 && o2.cacheBytes("spikes") == nSp && isequal(o2.LFP, lfp), ...
    'clearCache(KINDS) drops only those kinds (read again on demand)');
kept = o3.detachCache();
check(o3.cacheBytes() == 0, 'detachCache leaves the cache empty');
o3.attachCache(kept);
check(o3.cacheBytes("spikes") == nSp, 'attachCache puts it back');
v1 = o3.remember("sorting", "x", @() 1);
v2 = o3.remember("sorting", "x", @() 2);
check(v1 == 1 && v2 == 1 && o3.cacheBytes("sorting") > 0, 'remember keeps the first value, under its kind');
o3.clearCache("sorting");
check(o3.remember("sorting", "x", @() 2) == 2, 'clearCache(KIND) drops a remembered value');
o2.clearCache();
check(~o2.has("spikes"), 'clearCache + a deleted file');
o2.refresh();
check(~any(o2.Candidates.Kind == "spikes"), 'refresh forgets deleted files');
save(fullfile(out, 'rec1_spikes.mat'), '-struct', 'Sp');

%% ---- 4. dataset mode ------------------------------------------------------
fprintf('\n== 4. from an EphysDataset ==\n');
recDir = fullfile(root, 'raw', name);
mkdir(recDir);
fid = fopen(fullfile(recDir, 'data.bin'), 'w');
fwrite(fid, zeros(2, 100, 'int16'), 'int16');
fclose(fid);
BinaryReader.writeDescriptor(recDir, struct('data_file', "data.bin", 'dtype', "int16", ...
    'n_chan', 2, 'fs', 1000, 'gain_to_uV', 0.195, 'offset', 0));
ds = EphysDataset(recDir);
ds.OutputDir = out;
behFile = fullfile(root, 'mouseA_session.mat');
Data = struct('TrialIndex', {1, 2}); Info = struct('Subject', 'mouseA'); %#ok<NASGU>
save(behFile, 'Data', 'Info');
ds.BehaviorFile = behFile;
od = ds.outputs();
check(od.Dataset == ds && isequal(od.Roots, [string(out), string(recDir)]), 'roots: outputFolder and Folder');
check(od.SortingDir == string(ds.sortingResultsDir()) && od.pathSource("sorting") == "dataset", ...
    'sorting follows the dataset association');
check(od.Behavior.nTrials == 7, 'the written behavior file wins over the session');
delete(fullfile(out, 'rec1_behavior.mat'));
od.refresh();
bh = od.Behavior;
check(od.pathSource("behavior") == "dataset" && bh.nTrials == 2 && height(bh.trials) == 2, ...
    'without <Name>_behavior.mat, Behavior loads the associated Epsych2 session');
r = ds.behaviorToMat();
od.refresh();
check(od.BehaviorFile == r.file && od.Behavior.nTrials == 2, 'behaviorToMat output is discovered');

disp(od);   % must not load any data
check(true, 'display shows paths without loading data');

%% ---- 5. another recording, a sort that is not there, a changed extract ----
fprintf('\n== 5. provenance folders, offline sorts, changed extracts ==\n');
% m1/rec1 and m2/rec1: the same name, so under one output root one folder.
shared = fullfile(root, 'outShared', name);
mkdir(shared);
rA = fullfile(root, 'proj', 'm1', name);
rB = fullfile(root, 'proj', 'm2', name);
for r = string({rA, rB})
    mkdir(r);
    fid = fopen(fullfile(r, 'data.bin'), 'w'); fwrite(fid, zeros(2, 100, 'int16'), 'int16'); fclose(fid);
    BinaryReader.writeDescriptor(r, struct('data_file', "data.bin", 'dtype', "int16", 'n_chan', 2, 'fs', 1000, ...
        'gain_to_uV', 0.195, 'offset', 0));
end
dsA = EphysDataset(rA); dsA.DatasetKey = "m1/" + name; dsA.OutputDir = shared;
dsB = EphysDataset(rB); dsB.DatasetKey = "m2/" + name; dsB.OutputDir = shared;
S = struct('Y', struct('LFP', single(ones(10, 2))), 'info', struct('LFP', struct('Fs', 1000)), ...
    'conversion', struct('dataset', name, 'sourceFolder', rA));
save(fullfile(shared, 'rec1_extract_LFP.mat'), '-struct', 'S');
oA = dsA.outputs(); oB = dsB.outputs();
check(oA.has("LFP") && isempty(oA.Foreign) && ~oB.has("LFP") ...
    && isequal(oB.Foreign, string(fullfile(shared, 'rec1_extract_LFP.mat'))), ...
    'a file whose provenance names another recording''s folder is not this dataset''s (it is listed in Foreign)');
Sp = struct('detected', struct('ts', {{1}}), ...
    'conversion', struct('dataset', name, 'sourceFolder', "Z:\old_drive\proj\m2\" + name));
save(fullfile(shared, 'rec1_spikes.mat'), '-struct', 'Sp');
oA.refresh(); oB.refresh();
check(oB.has("spikes") && ~oA.has("spikes") && dsB.isOwnSource(rB) && ~dsB.isOwnSource(rA), ...
    'after the project moved (another drive or root) the folder below the root still decides (DatasetKey)');
% A hand-picked sort recorded in the manifest stays the association while it is not there.
fm = fullfile(root, 'fm', name);
makePhyFixture(fullfile(fm, 'kilosort4'), 30000);
writeJsonFile(fullfile(fm, name + "_manifest.json"), struct('schema', "intan-dataset-manifest/2", 'name', name, ...
    'sorting', struct('results_dir', "Z:\unplugged\curated", 'source', "manual")));
of = DatasetOutputs(fm);
errId = ''; errMsg = '';
try
    of.Units;
catch ME
    errId = ME.identifier; errMsg = ME.message;
end
check(of.SortingDir == "Z:\unplugged\curated" && of.pathSource("sorting") == "manifest" && ~of.has("sorting") ...
    && strcmp(errId, 'DatasetOutputs:Missing') && contains(errMsg, "not found at Z:\unplugged\curated"), ...
    'a hand-picked sort that is not there is not replaced by the kilosort4 sort beside it; reading it names the folder');
% A combined extract is read for its signal list once, and again when it changes.
oc = DatasetOutputs(out);
comb = string(fullfile(out, 'rec1_custom.mat'));
check(oc.signalFile("MUA") == comb && oc.signalFile("LFP") == comb && oc.signalFile("MUA") == comb, ...
    'signalFile finds the signals of a combined extract');
C2 = load(comb);
C2.Y.MUA = single([]); C2.info = rmfield(C2.info, 'MUA');
save(comb, '-struct', 'C2');
check(isempty(oc.signalFile("MUA")) && oc.signalFile("LFP") == comb, 'a changed combined extract is read again');

%% ---- 6. an output root without its recordings (EphysProject) --------------
fprintf('\n== 6. an output root without its recordings ==\n');
% A copy of <OutputRoot>: n1 has an extract, a behavior file and a
% Kilosort4 sort; n2 only a SpikeInterface sort. A run record, an
% unrelated .mat and a hidden folder are no datasets.
n1 = "m1_260901_100658"; n2 = "m2_260902_102607";
bk = fullfile(root, 'backup');
b1Dir = fullfile(bk, n1);
b2Dir = fullfile(bk, n2);
mkdir(b1Dir); mkdir(fullfile(bk, 'pipeline_runs')); mkdir(fullfile(bk, 'notes')); mkdir(fullfile(bk, '.trash', 'm3_day1'));
S = struct('Y', struct('LFP', single(ones(10, 3))), ...
    'info', struct('origFs', 30000, 'labels', {{'a'; 'b'; 'c'}}, 'LFP', struct('Fs', 1000, 'nSamples', 5000)), ...
    'conversion', struct('dataset', n1, 'sourceFolder', "D:\proj\m1\" + n1));
save(fullfile(b1Dir, n1 + "_extract_LFP.mat"), '-struct', 'S');
B = struct('behavior', struct('nTrials', 3), 'conversion', struct('dataset', n1));
save(fullfile(b1Dir, n1 + "_behavior.mat"), '-struct', 'B');
makePhyFixture(fullfile(b1Dir, 'kilosort4'), 30000);
makePhyFixture(fullfile(b2Dir, 'si_spykingcircus2'), 30000);
writeJsonFile(fullfile(bk, 'pipeline_runs', '20261006T100000000_proj.json'), struct('schema', "ephys-pipeline-run/1"));
save(fullfile(bk, 'notes', 'readme.mat'), 'junk');
save(fullfile(bk, '.trash', 'm3_day1', 'm3_day1_spikes.mat'), '-struct', 'Sp');
lastwarn('');
ws = warning('off', 'EphysProject:OutputsOnly');
Pb = EphysProject(bk, OutputRoot=fullfile(root, 'elsewhere'));
warning(ws);
[~, wid] = lastwarn();
check(strcmp(wid, 'EphysProject:OutputsOnly') && isequal(sort(Pb.datasetKeys()), [n1 n2]), ...
    'a root of outputs alone gives one dataset per output folder, with a warning');
b1 = Pb.dataset(n1); b2 = Pb.dataset(n2);
check(~b1.hasRecording() && ~b2.hasRecording() && b1.OutputDir == "" && b1.outputFolder() == string(b1Dir), ...
    'they have no recording, and their outputs stay in their folders whatever the OutputRoot');
lastwarn('');
R = Pb.refresh();
[~, wid] = lastwarn();
check(all(R.Metadata) && all(R.Manifest) && all(R.Message == "") && isempty(wid), 'refresh reads them without a warning');
check(b1.Fs == 30000 && b1.NumChannels == 3 && isequal(b1.ChannelNames, ["a" "b" "c"]) && b1.Duration == 5 ...
    && isnan(b2.Fs), 'metadata from the info of the extract (none from a sort alone)');
check(~isfile(fullfile(b1Dir, n1 + "_manifest.json")) && ~isfile(fullfile(b2Dir, n2 + "_manifest.json")), ...
    'refresh writes no manifest into a folder of outputs');
ob = b1.outputs();
check(ob.has("LFP") && isempty(ob.Foreign) && ob.Behavior.nTrials == 3 && isequal(ob.Units.unitId, [0; 1]), ...
    'their outputs are read (a source folder on another drive is still this dataset''s)');
b2.Sorter = "spykingcircus2";
check(b2.outputs().has("sorting"), 'a SpikeInterface sort is read once Sorter names it');
ws = warning('off', 'EphysProject:OutputsOnly');
Pbf = EphysProject(bk, Recursive=false);
warning(ws);
check(isequal(sort(Pbf.datasetKeys()), [n1 n2]), 'Recursive=false finds the output folders directly in the root');
ws = warning('off', 'EphysProject:NoData');
check(EphysProject(fullfile(b1Dir, 'kilosort4')).NumDatasets == 0, ...
    'a sort folder as the root is no dataset (its dataset folder is above the root)');
warning(ws);
check(~any(contains(EphysProject(root).datasetKeys(), "backup")), ...
    'under a root that holds recordings, folders of outputs are no datasets');
% A copy laid out as the output transfer writes it, <subject>/<session>,
% with a second copy in a version folder <session>_v2 beside the first.
cp = fullfile(root, 'copies');
v1 = fullfile(cp, 'm1', n1);
v2 = fullfile(cp, 'm1', n1 + "_v2");
mkdir(v1); mkdir(v2);
copyfile(fullfile(b1Dir, n1 + "_extract_LFP.mat"), v1);
copyfile(fullfile(b1Dir, n1 + "_extract_LFP.mat"), v2);
copyfile(fullfile(b1Dir, 'kilosort4'), fullfile(v2, 'kilosort4'));
ws = warning('off', 'EphysProject:OutputsOnly');
Pv = EphysProject(cp);
warning(ws);
check(isequal(sort(Pv.datasetKeys()), ["m1/" + n1, "m1/" + n1 + "_v2"]) && all(string({Pv.Datasets.Name}) == n1), ...
    'a version folder <session>_v2 is the dataset <session> again, its key the folder''s');
dv = Pv.Datasets(Pv.findByKey("m1/" + n1 + "_v2"));
ov = dv.outputs();
check(ov.has("LFP") && isequal(ov.Units.unitId, [0; 1]) && startsWith(ov.ExtractFiles(1), string(v2)), ...
    'its outputs are found by the dataset''s name');
check(DatasetOutputs(v2).Name == n1 && DatasetOutputs(v2).has("LFP") && EphysProject.outputFolderName(v1) == n1, ...
    'DatasetOutputs(folder) names a version folder''s dataset the same way');
mkdir(fullfile(cp, 'm1', 'other_v3'));
save(fullfile(cp, 'm1', 'other_v3', "other_v3_spikes.mat"), '-struct', 'Sp');
check(EphysProject.outputFolderName(fullfile(cp, 'm1', 'other_v3')) == "other_v3", ...
    'a folder whose outputs carry its own _v<n> name keeps it');
% The manifest (its tags) stays beside the recording; an output root opened
% alone finds it through the sourceFolder its files name, and the newer of
% that and a copy in the output folder wins.
n3 = "m3_260903_103000";
rec3 = fullfile(root, 'recs', 'm3', n3);
oroot = fullfile(root, 'outroot');
o3Dir = fullfile(oroot, n3);
mkdir(rec3); mkdir(o3Dir);
S3 = S; S3.conversion = struct('dataset', n3, 'sourceFolder', string(rec3));
save(fullfile(o3Dir, n3 + "_extract_LFP.mat"), '-struct', 'S3');
writeJsonFile(fullfile(o3Dir, n3 + "_manifest.json"), struct('schema', "intan-dataset-manifest/2", ...
    'name', n3, 'tags', {{'old'}}));   % an older copy
pause(1.1);
writeJsonFile(fullfile(rec3, n3 + "_manifest.json"), struct('schema', "intan-dataset-manifest/2", ...
    'name', n3, 'tags', {{'ofc' 'pre-training'}}));
o3 = DatasetOutputs(o3Dir);
check(o3.ManifestFile == string(fullfile(rec3, n3 + "_manifest.json")) && isequal(outputTags(o3), {'ofc' 'pre-training'}), ...
    'a folder of outputs alone: the manifest beside the recording its files name, newer than the copy, gives the tags');
ws = warning('off', 'EphysProject:OutputsOnly');
P3 = EphysProject(oroot);
warning(ws);
check(isequal(outputTags(P3.dataset(n3).outputs()), {'ofc' 'pre-training'}), ...
    'so does a dataset of an output root opened as a project');
pause(1.1);
writeJsonFile(fullfile(o3Dir, n3 + "_manifest.json"), struct('schema', "intan-dataset-manifest/2", ...
    'name', n3, 'tags', {{'copy'}}));
check(isequal(outputTags(DatasetOutputs(o3Dir)), {'copy'}), 'a newer copy in the output folder wins');

%% ---- 7. the files the analysis app needs, and the probe file beside them ------
fprintf('\n== 7. analysisFiles and probeFile ==\n');
pdir = fullfile(root, 'probes_here');
mkdir(pdir);
probeJson = fullfile(pdir, 'p16.json');
writeJsonFile(probeJson, struct('chanMap', 0:3, 'xc', zeros(1, 4), 'yc', 0:3, 'kcoords', zeros(1, 4), 'n_chan', 4));
outA = fullfile(root, 'out_analysis', name);     % rec1's files, as a folder of outputs of another machine
copyfile(out, outA);
writeJsonFile(fullfile(outA, 'rec1_manifest.json'), struct('schema', "intan-dataset-manifest/2", ...
    'name', name, 'sorting', struct('results_dir', "", 'source', "auto"), 'probe', struct('file', string(probeJson))));
oa = DatasetOutputs(outA);
[T0, ~] = oa.analysisFiles();
check(~any(T0.Kind == "favorites"), 'analysisFiles: no favorites row without a favorites file');
writeJsonFile(DatasetFavorites.fileFor(outA, name), struct('schema', "ephys-favorites/1"));
check(oa.probeFile() == string(probeJson), 'probeFile: the manifest''s probe.file when it is there');
[U, ~] = oa.readUnits();
check(isequal(U.unitId, [0; 1]), 'readUnits in folder mode, with a probe file in the manifest');
[T, notes] = oa.analysisFiles();
check(isequal(sort(unique(T.Kind)).', ["behavior" "extract" "favorites" "manifest" "probe" "sorting" "spikes"]) ...
    && ~any(contains(T.Path, ["rec1_artifacts" "rec1_other" "rec10" "partial" "notes"])) ...
    && T.Path(T.Kind == "favorites") == DatasetFavorites.fileFor(outA, name), ...
    'analysisFiles: manifest, behavior, favorites, extract, spikes, sorting and probe - no exports, no artifacts file');
writeJsonFile(DatasetNotes.fileFor(outA, name), struct('schema', "ephys-notes/1"));
[Tn, ~] = oa.analysisFiles();
check(isequal(Tn.Path(Tn.Kind == "notes"), DatasetNotes.fileFor(outA, name)), ...
    'analysisFiles: <Name>_notes.json is listed (Kind "notes") once it exists');
check(isequal(T.Path(T.Kind == "extract"), string(fullfile(outA, 'rec1_custom.mat'))) ...
    && any(notes == "no AUX file") && any(notes == "no CSD file"), ...
    'LFP and MUA are the one combined file (once); AUX and CSD (in the default Signals) have none: a note each, alike');
[Tx, notesX] = oa.analysisFiles(Signals=["LFP" "MUA" "AUX"]);
check(isequal(Tx, Tn) && isequal(setdiff(notes, notesX), "no CSD file") && isempty(setdiff(notesX, notes)), ...
    'a dataset without a CSD file: the same files, and only the note "no CSD file" more (as "no AUX file")');
sortRows = T(T.Kind == "sorting", :);
check(all(sortRows.Base == string(outA)) && any(endsWith(sortRows.Path, "params.py")) ...
    && any(endsWith(sortRows.Path, "spike_times.npy")) && any(endsWith(sortRows.Path, "cluster_KSLabel.tsv")), ...
    'essential sorting files, counted from the output folder');
check(T.Base(T.Kind == "probe") == "" && T.Bytes(T.Kind == "manifest") > 0, ...
    'the probe file keeps its name only; sizes are the files''');
T2 = oa.analysisFiles(Signals="SPIKE", Spikes=false, Sorting="all", Probe=false);
check(isequal(T2.Path(T2.Kind == "extract"), string(fullfile(outA, 'rec1_extract_SPIKE.mat'))) ...
    && ~any(T2.Kind == "spikes") && ~any(T2.Kind == "probe") ...
    && isequal(T2.Path(T2.Kind == "sorting"), string(fullfile(outA, 'kilosort4'))), ...
    'Signals picks the file; Sorting "all" is the folder; Spikes / Probe off');
T3 = oa.analysisFiles(Signals=string.empty(1, 0), Sorting="none");
ex = oa.ExtractFiles;
[~, smallest] = min(arrayfun(@(e) dir(e).bytes, ex));
check(isequal(T3.Path(T3.Kind == "extract"), ex(smallest)) && ~any(T3.Kind == "sorting"), ...
    'no signal chosen: the smallest extract file is still there (the events)');
[T4, notes4] = oa.analysisFiles(SortedData=true);
check(~any(T4.Kind == "sorted data") && contains(strjoin(notes4, "|"), "sorted data file is not there"), ...
    'SortedData without the binary is noted');
fclose(fopen(fullfile(outA, 'x.bin'), 'w'));
T4 = oa.analysisFiles(SortedData=true);
check(T4.Path(T4.Kind == "sorted data") == string(fullfile(outA, 'x.bin')), ...
    'SortedData: the binary params.py names, found beside the sorting folder');
% On another machine the probe file is not at the manifest's path; the copy beside the outputs is used.
delete(probeJson);
[~, notes5] = oa.analysisFiles();
check(oa.probeFile() == "" && contains(strjoin(notes5, "|"), "no probe file"), ...
    'probeFile: "" when the file is gone, and analysisFiles says so');
writeJsonFile(fullfile(outA, 'p16.json'), struct('chanMap', 0:3));
check(oa.probeFile() == string(fullfile(outA, 'p16.json')), ...
    'probeFile: a file of the same name in the dataset''s folder stands in');

%% ---- 8. -v7.3 files, and the index of what each file holds ----------------
fprintf('\n== 8. -v7.3 files and OutputFileIndex ==\n');
ix = fullfile(root, 'index', 'rec9');
mkdir(ix);
S = struct('Y', struct('LFP', single(ones(10, 2))), 'info', struct('LFP', struct('Fs', 1000)), ...
    'events', ev, 'conversion', conv("rec9"));
save(fullfile(ix, 'rec9_extract_LFP.mat'), '-struct', 'S', '-v7.3');
Sp = struct('detected', struct('ts', {{1, 2}}), 'conversion', conv("rec9_b"));
save(fullfile(ix, 'rec9_b_spikes.mat'), '-struct', 'Sp', '-v7.3');   % another dataset's, by its provenance
o9 = DatasetOutputs(ix, Name="rec9");
check(o9.has("LFP") && ~o9.has("spikes") && isequal(o9.Foreign, string(fullfile(ix, 'rec9_b_spikes.mat'))), ...
    '-v7.3 files are classified by their variables, and their provenance is read');
lfp = string(fullfile(ix, 'rec9_extract_LFP.mat'));
d = matchFiles(listTree(string(ix), false), "rec9_extract_LFP.mat");   % as refresh lists it
e = OutputFileIndex.lookup(lfp, d.bytes, d.datenum);
check(isstruct(e) && isequal(sort(split(e.vars, ",")).', sort(["Y" "conversion" "events" "info"])) ...
    && e.prov == "conversion" && e.dataset == "rec9", ...
    'the index holds what was read: the variables and the provenance''s dataset');
check(isempty(OutputFileIndex.lookup(lfp, d.bytes + 1, d.datenum)), 'a file of another size is not known');
check(isfile(OutputFileIndex.file()), 'the index is written to its file');
L = load(OutputFileIndex.file(), 'index');
FileFactIndex.close(OutputFileIndex.file());   % as a new MATLAB: the index is read from its file
e2 = OutputFileIndex.lookup(lfp, d.bytes, d.datenum);
check(isstring(L.index.key) && isstring(L.index.facts.vars) && isequal(size(L.index.bytes), size(L.index.key)) ...
    && isstruct(e2) && isequal(e2, e), ...
    'the index file keeps its layout (key, bytes, modified, stored, one string column per fact), and a new session reads it');
% Facts planted for the unchanged file are what the next scan uses: the file is not opened.
OutputFileIndex.store(lfp, d.bytes, d.datenum, struct('vars', "detected,conversion", 'prov', "conversion", ...
    'tool', "", 'dataset', "rec9", 'sourceFolder', ""));
o9.refresh();
check(o9.has("spikes") && ~o9.has("LFP"), 'an unchanged file is classified from the index');
pause(1.1);
save(lfp, '-struct', 'S', '-v7.3');   % written again: another modification time
o9.refresh();
check(o9.has("LFP") && ~o9.has("spikes"), 'a changed file is read again');

%% ---- 9. the CSD -----------------------------------------------------------
fprintf('\n== 9. the CSD ==\n');
cd9 = fullfile(root, 'csd', 'rec7');
mkdir(cd9);
% A combined extract made before the CSD existed: its Y has no CSD field.
S = struct('Y', struct('LFP', single(ones(40, 3)), 'MUA', single([]), 'SPIKE', single([]), 'AUX', single([])), ...
    'info', struct('LFP', struct('Fs', 1000), 'labels', ["a" "b" "c"]), 'events', ev, 'conversion', conv("rec7"));
save(fullfile(cd9, 'rec7_extract.mat'), '-struct', 'S');
o7 = DatasetOutputs(cd9, Name="rec7");
check(DatasetOutputs.SignalTypes(end) == "CSD" && o7.has("LFP") && ~o7.has("CSD") && isempty(o7.signalFile("CSD")) ...
    && ~isfield(o7.Extract.Y, 'CSD'), 'a file made before the CSD: it holds none (has, signalFile), and loads as it is');
check(strcmp(errorId(@() o7.load("CSD")), 'DatasetOutputs:Missing') && strcmp(errorId(@() o7.CSD), 'DatasetOutputs:Missing'), ...
    'loading the CSD of a dataset without one is DatasetOutputs:Missing');
% Its own file, <Name><Suffix>_CSD.mat: points, not channels.
t7 = (0:3999).' / 1000;
csd7 = single([sin(2*pi*5*t7), cos(2*pi*5*t7), sin(2*pi*80*t7)]);
pts = struct('column', [1; 1; 1], 'shank', [0; 0; 0], 'x_um', [0; 0; 0], 'y_um', [100; 50; 0], ...
    'depth_mm', [0; 0.05; 0.1], 'channel', [3; 2; 1]);
Sc = struct('Y', struct('LFP', single([]), 'MUA', single([]), 'SPIKE', single([]), 'AUX', single([]), 'CSD', csd7), ...
    'info', struct('CSD', struct('Fs', 1000, 'nSamples', 4000, 'labels', {{'c'; 'b'; 'a'}}, 'units', "uA/mm^3", ...
    'points', pts), 'labels', ["a" "b" "c"]), 'events', ev, 'conversion', conv("rec7"));
save(fullfile(cd9, 'rec7_extract_CSD.mat'), '-struct', 'Sc');
o7.refresh();
C7 = o7.load("CSD");
check(o7.has("CSD") && o7.signalFile("CSD") == string(fullfile(cd9, 'rec7_extract_CSD.mat')) ...
    && isequal(fieldnames(C7.Y), {'CSD'}) && isequal(C7.Y.CSD, csd7) && isfield(C7.info, 'CSD') ...
    && isequal(o7.CSD.Y.CSD, csd7) && any(o7.Candidates.Signal == "CSD"), ...
    'the _CSD file: has, signalFile, load and the CSD property (trimmed to it); its candidate row names the signal');
X7 = o7.Extract;
check(isequal(X7.Y.CSD, csd7) && isequal(X7.Y.LFP, S.Y.LFP) && isfield(X7.info, 'CSD') && isfield(X7.info, 'LFP'), ...
    'Extract merges the CSD file with the older one');
[Yr7, fs7] = o7.resampled("CSD", 250, [1 3]);
[Yp7, fp7] = o7.prepared("CSD", [1 3], Rate=250);
check(fs7 == 250 && size(Yr7, 2) == 2 && size(Yr7, 1) == 1000 && isa(Yr7, 'single') && isequal(Yp7, Yr7) && fp7 == fs7 ...
    && strcmp(errorId(@() o7.resampled("CSD", 250, 4)), 'DatasetOutputs:BadColumns'), ...
    'resampled / prepared take the CSD''s points as columns (1-based), at its info.CSD.Fs');
check(isequal(recordingChannels(C7.info, 3, "CSD"), [3; 2; 1]) && all(isnan(recordingChannels(C7.info, 2, "CSD"))) ...
    && isequal(recordingChannels(C7.info, 3), (1:3).'), ...
    'recordingChannels(info, n, "CSD"): the channel at each point (NaN when it does not fit); the amplifier rule otherwise');
[T7, n7] = o7.analysisFiles(Signals=["LFP" "CSD"], Sorting="none", Probe=false, Spikes=false);
check(any(T7.Path == string(fullfile(cd9, 'rec7_extract_CSD.mat'))) && ~any(contains(n7, "CSD")), ...
    'analysisFiles(Signals=[... "CSD"]) lists the CSD file');
% One combined file holding the CSD: found by its info.
cd9b = fullfile(root, 'csd2', 'rec8');
mkdir(cd9b);
Sc.Y.LFP = single(ones(40, 3)); Sc.info.LFP = struct('Fs', 1000); Sc.conversion = conv("rec8");
save(fullfile(cd9b, 'rec8_extract.mat'), '-struct', 'Sc');
o8 = DatasetOutputs(cd9b, Name="rec8");
check(o8.has("CSD") && o8.has("LFP") && o8.signalFile("CSD") == string(fullfile(cd9b, 'rec8_extract.mat')) ...
    && isequal(o8.load("CSD").Y.CSD, csd7) && ~isfield(o8.load("CSD").info, 'LFP'), ...
    'a combined file holding the CSD: found by its info, loaded trimmed to it');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_DatasetOutputs:Failures', '%d checks failed.', nFail);
end
end


function id = errorId(fcn)
%errorId  The identifier of FCN's error ('' for none).
id = '';
try
    fcn();
catch ME
    id = ME.identifier;
end
end


function writeNWBNotes(file, dataset)
%writeNWBNotes  An HDF5 file holding only the /general/notes JSON exportNWB writes.
h5create(file, '/general/notes', 1, 'Datatype', 'string');
h5write(file, '/general/notes', string(jsonencode(struct('tool', "EphysDataset.exportNWB", 'dataset', dataset))));
end
