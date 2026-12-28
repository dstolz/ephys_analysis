function test_StitchRecordings()
%test_StitchRecordings  Verification suite for stitched datasets.
%   Generates recordings of one session that was interrupted (Intan *.rhd
%   files and an Epsych2 file each, makeSyntheticRecording) in a temp folder
%   and checks stitchRecordings, recordingStitch and unstitchRecordings: what
%   is written, that a project lists the stitched dataset in place of its
%   recordings, that every read gives the rows of the recordings one after
%   the other, the manifest's stitch block, the trial pairing within each
%   recording, and what is refused.
%
%   Usage:  test_StitchRecordings

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = string(fullfile(tempdir, sprintf('Stitch_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF')))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's'));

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
    function id = errorOf(fcn)
        id = "";
        try
            fcn();
        catch ME
            id = string(ME.identifier);
        end
    end

% ---- fixtures: one session in two recordings of several files each -----------
Fs = 5000;
proj = fullfile(root, "proj");
mkdir(proj);
t1 = datetime(2026, 9, 22, 10, 0, 0);
t2 = datetime(2026, 9, 22, 10, 10, 0);
A = fullfile(proj, "SYN-01_260922_100000");
B = fullfile(proj, "SYN-01_260922_101000");
C = fullfile(proj, "SYN-02_260922_100000");
make = @(f, subj, t, varargin) makeSyntheticRecording(f, 'Subject', subj, 'Fs', Fs, 'NumChannels', 3, 'NumTrials', 5, ...
    'FileSeconds', 4, 'AcqTime', t, 'SortedOutput', false, varargin{:});
TA = make(A, "SYN-01", t1, 'Seed', 1);
TB = make(B, "SYN-01", t2, 'Seed', 2);
TC = make(C, "SYN-02", t1, 'Seed', 3);
nA = TA.nSamples;
nB = TB.nSamples;
gap = seconds(t2 - t1) - nA / Fs;               % between the recordings, by the clock
% the trial that was going when the first recording stopped: Epsych2 did not save it
L = load(TA.behaviorFile);
Data = L.Data(1:end-1); Info = L.Info;
save(TA.behaviorFile, 'Data', 'Info');
before = fileList(proj);

fprintf('\n== 1. Dry run ==\n');
P = EphysProject(proj);
P.refresh();
iA = P.findByKey("SYN-01_260922_100000"); iB = P.findByKey("SYN-01_260922_101000"); iC = P.findByKey("SYN-02_260922_100000");
check(all([iA iB iC] > 0) && P.NumDatasets == 3, 'before: three datasets');
dA = P.Datasets(iA); dB = P.Datasets(iB);
check(dA.BehaviorFile ~= "" && dB.BehaviorFile ~= "", 'each recording has its ePsych file');
dA.Tags = {'am'}; dB.Tags = {'restarted'};
dA.ExcludeChannels = 2; dB.ExcludeChannels = 3;
dB.ManualArtifacts = [1 2];
files0 = fileList(proj);
S = stitchRecordings([dB dA], DryRun=true);
check(S.name == "SYN-01_260922_100000_stitched" && EphysDataset.pathKey(S.folder) == EphysDataset.pathKey(A + "_stitched"), ...
    'named after the first recording, next to it');
check(isequal([S.parts.name], [dA.Name dB.Name]) && isequal([S.parts.num_samples], [nA nB]), ...
    'the recordings are put in time order, whatever order they are given in');
check(isnan(S.parts(1).gap_before_s) && abs(S.parts(2).gap_before_s - gap) < 0.01, 'the gap between them');
check(numel(S.behavior.sources) == 2 && isequal(S.behavior.recording_parts, [1 2]) ...
    && endsWith(S.behavior.file, "_stitched.mat"), 'the ePsych files to join, and whose they are');
check(any(contains(S.warnings, "manual artifact periods")), 'says what is not carried over');
check(~S.written && isequal(files0, fileList(proj)), 'a dry run writes nothing');

fprintf('\n== 2. What is written ==\n');
S = stitchRecordings([dB dA]);
X = S.folder;
check(S.written && isfile(fullfile(X, "recording-stitch.json")) && isfile(S.behavior.file) ...
    && isfile(fullfile(X, S.name + "_manifest.json")), 'the stitch file, the joined ePsych file and the manifest');
check(isempty(dir(fullfile(X, "*.rhd"))), 'no recording file is copied');
now1 = fileList(proj);
check(all(ismember(before(endsWith(before, ".rhd")), now1)), 'the recordings are as they were');
J = recordingStitch(X);
check(numel(J.parts) == 2 && isequal(J.part, [ones(1, numel(TA.files)) 2 * ones(1, numel(TB.files))]) ...
    && all(startsWith(J.files, "../SYN-01_")), 'recordingStitch lists the files, relative to the folder');
check(isempty(recordingStitch(A)), 'recordingStitch of another folder is []');
check(errorOf(@() stitchRecordings([dA dB])) == "stitchRecordings:AlreadyStitched", 'the same recordings are not stitched twice');

fprintf('\n== 3. One dataset for the project ==\n');
P = EphysProject(proj);
rep = P.refresh();
check(P.NumDatasets == 2 && P.findByKey(S.name) > 0 && P.findByKey(dA.Name) == 0 && P.findByKey(dB.Name) == 0, ...
    'the stitched dataset is listed in place of its recordings');
check(all(rep.Metadata) && all(rep.Manifest) && all(rep.Message == ""), 'refresh reads it without a problem');
P0 = EphysProject(proj, Recursive=false);
check(P0.NumDatasets == 2 && P0.findByKey(S.name) > 0, 'the same without Recursive');
Px = EphysProject(X);
check(Px.NumDatasets == 1 && Px.Datasets.NumFiles == numel(J.files), 'its own folder opened as a project');
d = P.Datasets(P.findByKey(S.name));
check(d.hasRecording() && d.NumSamples == nA + nB && d.NumFiles == numel(TA.files) + numel(TB.files) ...
    && d.AcqDate == t1 && d.Fs == Fs && d.NumChannels == 3, 'its metadata: both recordings');
id = d.unitIdentity();
check(id.subject == "SYN-01" && id.recordingStart == t1, 'its units are labeled with the subject and first start');
check(isequal(d.Tags(:).', {'am' 'restarted'}) && isequal(d.ExcludeChannels, [2 3]) && isempty(d.ManualArtifacts), ...
    'tags and excluded channels carried over, manual periods not');
check(isscalar(d.Gaps) && d.Gaps.row == nA + 1 && abs(d.Gaps.samples / Fs - gap) < 0.01, 'Gaps has the join');
check(isequal([d.Stitch.parts.first_row], [1 nA + 1]) && isequal([d.Stitch.parts.num_samples], [nA nB]), ...
    'Stitch says where each recording lies');
lastwarn("");
d.refreshMetadata();
[~, wid] = lastwarn();
check(wid ~= "IntanReader:TimestampGap", 'the known join gives no timestamp warning');

fprintf('\n== 4. Reads ==\n');
rA = dA.readData(); rB = dB.readData();
whole = [rA.amplifier; rB.amplifier];
r = d.readData();
check(isequal(r.amplifier, whole), 'readData: the rows of the first recording, then those of the second');
check(isequal(d.readWindowUV(nA - 700, 1500), whole(nA - 699:nA + 800, :)), 'a window across the join');
plan = d.streamPlan(MaxChunkSamples=6000);
Y = zeros(0, 3);
for k = 1:numel(plan); Y = [Y; d.readChunkUV(plan(k))]; end %#ok<AGROW>
check(isequal(Y, whole), 'the streamed chunks');
E = d.digitalEvents(); EA = dA.digitalEvents(); EB = dB.digitalEvents();
same = true; sameRead = true;
for f = string(fieldnames(E.events)).'
    want = [EA.events.(f); EB.events.(f) + nA / Fs];
    same = same && isequal(size(E.events.(f)), size(want)) && all(abs(E.events.(f) - want) < 1e-9, 'all');
    sameRead = sameRead && isequal(E.events.(f), r.events.(f));
end
check(same, 'the digital events, those of the second recording after the first');
check(sameRead, 'readData gives the same events');
check(d.isRecordingFile(fullfile(A, TA.files(1))), 'the recordings'' files count as its own (never written over)');

fprintf('\n== 5. A line high at both sides of the join ==\n');
h = fullfile(root, "high"); mkdir(h);
a = fullfile(h, "H_260101_100000"); b = fullfile(h, "H_260101_100100");
mkdir(a); mkdir(b);
n = 128 * 40; amp = uint16(32768 + (1:2).' * ones(1, n));
dig = zeros(1, n); dig(n-99:n) = 1; dig2 = zeros(1, n); dig2(1:100) = 1;
writeSyntheticRHD(fullfile(a, "H_260101_100000.rhd"), amp, dig, Fs, 128, NotchMode=1);
writeSyntheticRHD(fullfile(b, "H_260101_100100.rhd"), amp, dig2, Fs, 128, NotchMode=1);
SH = stitchRecordings([a b]);
dh = EphysDataset(SH.folder);
Eh = dh.digitalEvents(); rh = dh.readData();
line = string(fieldnames(Eh.events));
check(isequal(round(Eh.events.(line(1)) * Fs), [n-99 n; n+1 n+100]) && isequal(Eh.events, rh.events), ...
    'two events: the line was not watched in between');
sa = EphysDataset(a).readData(); sb = EphysDataset(b).readData();
check(isequal(rh.amplifier, [sa.amplifier; sb.amplifier]) ...
    && max(abs(dh.readWindowUV(n - 50, 100) - rh.amplifier(n-49:n+50, :)), [], 'all') < 1e-6, ...
    'the software notch starts anew at the second recording');
check(any(contains(SH.warnings, "None of the recordings has an ePsych file")), 'says when there is no ePsych file');

fprintf('\n== 6. The manifest ==\n');
m = readJsonFile(d.manifestFile());
check(isfield(m, 'stitch') && m.stitch.num_recordings == 2 && numel(m.stitch.parts) == 2, 'a stitch block');
check(isequal(string({m.stitch.parts.name}), [dA.Name dB.Name]) && isequal([m.stitch.parts.first_sample], [1 nA + 1]) ...
    && isequal([m.stitch.parts.num_samples], [nA nB]) && abs(m.stitch.parts(2).start_s - nA / Fs) < 1e-9 ...
    && isempty(m.stitch.parts(1).gap_before_s) && abs(m.stitch.parts(2).gap_before_s - gap) < 0.01 ...
    && string(m.stitch.parts(2).start) == "2026-09-22 10:10:00", 'each recording: name, samples, start and gap');
check(numel(m.stitch.behavior.sources) == 2 && isequal(m.stitch.behavior.recording_parts(:).', [1 2]), 'and the ePsych files joined');
check(~isfield(readJsonFile(P.Datasets(P.findByKey(TC.name)).manifestFile()), 'stitch'), 'no such block for another dataset');
V = ManifestViewerApp.summaryRows(m);
check(any(string(V.Section) == "Stitched recordings"), 'the manifest viewer shows it');

fprintf('\n== 7. Trials ==\n');
w = warning('off', 'pairEpsychTrials:CountMismatch');
restoreW = onCleanup(@() warning(w));
Q = d.pairTrials();
nT = TA.nTrials - 1 + TB.nTrials;
check(Q.nTrials == nT && Q.nIntervals == nT + 1, 'nine trials, ten intervals: the one cut off was not saved');
check(isequal(Q.interval.', [1:TA.nTrials-1, TA.nTrials + (1:TB.nTrials)]) && isequal(Q.unpairedIntervals, TA.nTrials), ...
    'each recording''s trials pair with its own intervals');
check(max(abs(Q.onset - [TA.trials.Onset(1:end-1); TB.trials.Onset + nA / Fs])) < 1e-6, 'at the right times');
check(Q.countMismatch && any(contains(Q.warnings, "Stitched recording 1 has 4 trial(s) and 5 interval(s)")) && Q.timingMismatch == 0, ...
    'flagged for review, and no timing mismatch');
t = d.readBehavior();
Z = pairEpsychTrials(t, E.events, Fs, NumSamples=E.nSamples, Warn=false);
check(isequal(Z.interval.', 1:nT) && Z.countMismatch, 'without the joins every later trial would be one interval off');
W = pairEpsychTrials(t([1:4 6:9], :), struct('InTrial', E.events.InTrial([1:4 7:10], :)), Fs, NumSamples=E.nSamples, Joins=nA + 1);
check(W.timingMismatch == 0 && W.nPaired == 8 && isempty(W.trialPart), 'with Joins alone the timing check starts over at the join');
iv = struct('InTrial', [10 20; 60 70] / 10);
low = pairEpsychTrials(t(1:3, :), iv, 10, NumSamples=100, InvertedLines="InTrial", Joins=40, TrialParts=[1 1 2], Warn=false);
check(isequal(round(low.intervals * 10), [1 9; 21 39; 40 59; 71 100]) && all(ismember([2 3], low.partialIntervals)), ...
    'an inverted line''s interval is cut at the join, both parts partial');
check(errorOf(@() pairEpsychTrials(t, E.events, Fs, Joins=nA + 1, TrialParts=[1 2])) == "pairEpsychTrials:TrialParts", ...
    'TrialParts of the wrong length are refused');

fprintf('\n== 8. Unstitch, and stitch again ==\n');
d.Tags = {'kept'};
d.writeManifest();
src = unstitchRecordings(d);
P = EphysProject(proj);
check(isequal(EphysDataset.pathKey(src), EphysDataset.pathKey([A B])) && P.NumDatasets == 3 && P.findByKey(S.name) == 0 ...
    && isfile(d.manifestFile()), 'the recordings are listed again; the folder keeps its files');
check(errorOf(@() unstitchRecordings(X)) == "unstitchRecordings:NotStitched", 'only a stitched dataset can be unstitched');
S2 = stitchRecordings([A B]);
P = EphysProject(proj); P.refresh();
d2 = P.Datasets(P.findByKey(S.name));
check(S2.reused && S2.name == S.name && isequal(d2.Tags(:).', {'kept'}) && ~isfile(fullfile(X, "recording-stitch-undone.json")), ...
    'stitched again: the folder and its manifest are taken up again (folders given instead of datasets)');

fprintf('\n== 9. What goes wrong ==\n');
check(errorOf(@() stitchRecordings(A)) == "stitchRecordings:TooFew" && errorOf(@() stitchRecordings([A A])) == "stitchRecordings:TooFew", ...
    'one recording is not enough');
check(errorOf(@() stitchRecordings([A C])) == "stitchRecordings:Subject", 'another subject is refused');
check(errorOf(@() stitchRecordings([X C])) == "stitchRecordings:AlreadyStitched", 'a stitched dataset is refused');
o = fullfile(root, "over"); mkdir(o);
O1 = fullfile(o, "SYN-01_260922_100000"); O2 = fullfile(o, "SYN-01_260922_100005"); O3 = fullfile(o, "SYN-01_260922_120000");
make(O1, "SYN-01", t1); make(O2, "SYN-01", t1 + seconds(5));
check(errorOf(@() stitchRecordings([O1 O2])) == "stitchRecordings:Overlap" && numel(dir(fullfile(o, "*_stitched*"))) == 0, ...
    'recordings that overlap are refused, and nothing is left behind');
make(O3, "SYN-01", t1 + hours(2), 'Format', "one-file-per-signal");
check(errorOf(@() stitchRecordings([O1 O3])) == "stitchRecordings:Format", 'another layout is refused');
first = fullfile(B, TB.files(1));
movefile(first, first + ".away");
lastwarn("");
P = EphysProject(proj);
[msg, ~] = lastwarn();
dm = P.Datasets(P.findByKey(S.name));
check(~dm.hasRecording() && contains(msg, "stitched recording"), 'a missing recording file: no reader, and the warning says which');
movefile(first + ".away", first);
fid = fopen(fullfile(X, "recording-stitch.json"), 'w'); fprintf(fid, '{"schema": 1'); fclose(fid);
P = EphysProject(proj);
check(P.findByKey(dA.Name) > 0 && errorOf(@() recordingStitch(X)) == "recordingStitch:Invalid", ...
    'a stitch file that cannot be read hides nothing');

fprintf('\n== 10. Three recordings, one ePsych file missing ==\n');
q = fullfile(root, "three"); mkdir(q);
f = fullfile(q, "SYN-01_260922_1" + ["00000" "01000" "02000"]);
T1 = make(f(1), "SYN-01", t1, 'Seed', 1); T2 = make(f(2), "SYN-01", t2, 'Seed', 2); T3 = make(f(3), "SYN-01", t2 + minutes(10), 'Seed', 3);
delete(T2.behaviorFile);
for k = 1:3; delete(fullfile(f(k), "*_manifest.json")); end   % it names the file that is gone
S3 = stitchRecordings(f);
d3 = EphysDataset(S3.folder); d3.applyManifest();
Q3 = d3.pairTrials(Warn=false);
check(isequal(S3.behavior.recording_parts, [1 3]) && any(contains(S3.warnings, "No ePsych file for SYN-01_260922_101000")), ...
    'the sessions belong to the first and third recording');
check(isequal(Q3.interval.', [1:T1.nTrials, T1.nTrials + T2.nTrials + (1:T3.nTrials)]), 'and their trials pair there');
check(isequal([d3.Stitch.parts.first_row], [1, 1 + T1.nSamples, 1 + T1.nSamples + T2.nSamples]) && numel(d3.Gaps) == 2, 'two joins');

fprintf('\n== 11. The pipeline''s steps ==\n');
cfg = EphysPipelineConfig();
cfg.Name = "stitched"; cfg.Project.Root = q; cfg.Project.OutputRoot = fullfile(root, "out");
cfg.Signals.Enabled = true; cfg.Signals.LFP = true; cfg.Signals.MUA = false;
cfg.Spikes.Enabled = true; cfg.Spikes.Filter = false; cfg.Behavior.Enabled = true;
pipe = EphysPipeline(cfg);
pipe.LogFcn = @(varargin) [];
pipe.run();
R = pipe.Results;
check(numel(pipe.selected()) == 1 && ~any(R.Status == "error") && any(R.Step == "spikes" & R.Status == "done") ...
    && any(R.Step == "signals" & R.Status == "done"), 'a run takes the stitched dataset as one: spikes and signals written');
ds3 = pipe.selected();
ts = ds3.outputs().Spikes.detected.ts;
last = max(cellfun(@(t) max([t(:); 0]), ts));
check(last > (T1.nSamples + T2.nSamples) / Fs, 'the spikes run on into the last recording');
ds3.toBin();
D3 = dir(ds3.BinFile);
check(isscalar(D3) && D3.bytes == 2 * 3 * ds3.NumSamples, 'the sorting .bin holds every row');

clear restoreW cleanup
fprintf('\n%d passed, %d failed\n', nPass, nFail);
if nFail > 0
    error('test_StitchRecordings:Failures', '%d checks failed.', nFail);
end
end


function f = fileList(folder)
%fileList  Every file under FOLDER with its size and time, as text.
D = dir(fullfile(folder, '**', '*'));
D = D(~[D.isdir]);
f = sort(string(fullfile({D.folder}, {D.name})));
end
