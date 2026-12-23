function test_EphysPipeline()
%test_EphysPipeline  Verification suite for the config-driven runner.
%   Builds a synthetic project (two recordings of one subject started in the
%   same minute, a probe, a phy fixture associated with one recording, an
%   Epsych2 session file, a hand-made extract) and checks dataset selection
%   by key, plan() (writes nothing; flags existing / duplicate outputs,
%   missing probe, missing sorting output, missing extract), the probe and
%   behavior preflights (the default probe, a session file that is not
%   there), the sorting dry run, spike detection against direct calls, the
%   NWB export (the file itself only with a Python that has pynwb and
%   nwbinspector: NWB_PYTHON, else pyenv's), the artifact cache (and cachedDetection, which asks it
%   without detecting), run(DryRun=true) writing nothing and
%   cancellation. Then, on projects of their own: two recordings with the
%   same name under one output root, an unsorted dataset that cannot label
%   units, associations whose files are offline, an unreadable manifest,
%   Kilosort4 runs already queued or going, and the manifest's own parsing.
%   ICA denoising (no model is fitted): the hashes are those of a config
%   without the ICA section while it is off and change with it, the fit
%   options, the components and the ticks (not with Selection, LineHz, the
%   suggestion rules, Device, MaxIterations, KeepUnconverged or a Tolerance
%   that is the method's own); the "error: ICA" plan rows of a dataset never
%   reviewed under Selection "manual" (none under "auto"; none on the
%   artifacts row, or on signals that only erase the detected periods,
%   while the detection is placed before ICA), checkRun and
%   prepareICAFor refusing it, the dry run's text.
%   The CSD: while Signals.CSD is off every hash is that of a config without
%   any CSD field (no output turns stale); on, the signals hash changes with
%   its options and the probe, not with CSD_Overwrite or the options its
%   estimator does not use. Its file (<Name><Suffix>_CSD.mat), plan rows,
%   per-file Overwrite, staleness, manifest record and DatasetOutputs; a
%   dataset without a probe ("skip: no probe column for CSD"); one combined
%   file (needs csdEstimator).
%   Steps needing the Signal Processing Toolbox (toMat) are checked only when
%   it is licensed.
%
%   Usage:  test_EphysPipeline

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('Pipe_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's')); %#ok<NASGU>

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
    function id = errorId(fcn)
        id = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
        end
    end

% ---- fixtures ---------------------------------------------------------------
rng(7);
Fs = 30000; numAmp = 4; spb = 128; nSamp = 4 * spb;
ampRaw = uint16(randi([0 65535], numAmp, nSamp));
digRaw = zeros(1, nSamp); digRaw(50:70) = 1;
proj = fullfile(root, 'proj');
f1 = fullfile(proj, 'mouse1', 'M1_260101_120000'); mkdir(f1);
f2 = fullfile(proj, 'mouse2', 'M1_260101_120030'); mkdir(f2);   % same subject, same start minute
writeSyntheticRHD(fullfile(f1, 'mouseA_260101T120000_260101_120004.rhd'), ampRaw, digRaw, Fs, spb);
writeSyntheticRHD(fullfile(f2, 'other_rec.rhd'), ampRaw, digRaw, Fs, spb);
probeFile = fullfile(root, 'probe.json');
writeJsonFile(probeFile, struct('chanMap', 0:numAmp-1, 'xc', zeros(1, numAmp), 'yc', (0:numAmp-1) * 20, ...
    'kcoords', zeros(1, numAmp), 'n_chan', numAmp));
bigProbe = fullfile(root, 'probe8.json');
writeJsonFile(bigProbe, struct('chanMap', 0:7, 'xc', zeros(1, 8), 'yc', (0:7) * 20, 'kcoords', zeros(1, 8), 'n_chan', 8));
phyDir = fullfile(root, 'phy_manual');
makePhyFixture(phyDir, Fs, ChannelMap=[0 1 2 3], SettingsJson=true);
ds1 = EphysDataset(f1);
ds1.SortingDir = phyDir;
ds1.ProbeFile = probeFile;
ds1.ManualArtifacts = [0.001 0.002];
ds1.writeManifest();
behDir = fullfile(root, 'beh'); mkdir(behDir);
Data = struct('ToneLevel', {60, 70}, 'RespCode', {uint32(1), uint32(2)}, 'TrialIndex', {1, 2}, ...
    'TrialID', {1, 2}, 'computerTimestamp', {datetime(2026,1,1,12,0,5), datetime(2026,1,1,12,0,9)}, 'isTest', {false, false});
Info = struct('Subject', struct('Name', "mouseA"), 'StartTime', datetime(2026,1,1,12,0,0), 'FormatVersion', 2); %#ok<NASGU>
save(fullfile(behDir, 'mouseA_260101T120000.mat'), 'Data', 'Info');
outRoot = fullfile(root, 'out');

cfg = EphysPipelineConfig();
cfg.Name = "unit test";
cfg.Project.Root = proj;
cfg.Project.OutputRoot = outRoot;
cfg.Project.Selection = "list";
cfg.Project.Datasets = "mouse1/M1_260101_120000";

fprintf('\n== 1. construction, selection, applyConfigToDatasets ==\n');
logs = strings(0, 1);
pipe = EphysPipeline(cfg);
pipe.LogFcn = @(m) evalin('base', '1;');       % replaced below
pipe.LogFcn = @(m) appendLog(m);
    function appendLog(m); logs(end+1, 1) = string(m); end
check(pipe.Project.NumDatasets == 2 && isequal(pipe.DatasetIdx, pipe.Project.findByKey("mouse1/M1_260101_120000")), ...
    'selection by root-relative key');
d1 = pipe.selected();
check(numel(d1) == 1 && d1.ProbeFile == string(probeFile) && d1.SortingDir == string(phyDir) ...
    && isequal(d1.ManualArtifacts, [0.001 0.002]), 'manifest state restored by the project refresh');
check(startsWith(d1.OutputDir, outRoot) && isequal(fieldnames(d1.ArtifactConfig), fieldnames(EphysDataset.defaultArtifactConfig())), ...
    'output dir under OutputRoot; artifact config pushed');
cfgR = cfg; cfgR.Reference = struct('Mode', "cmr", 'BadLow', 0.25, 'BadHigh', 2.5);
EphysPipeline.applyConfigToDatasets(cfgR, pipe.Project);
acR = d1.ArtifactConfig;
check(acR.Reference == "cmr" && acR.ReferenceBadLow == 0.25 && acR.ReferenceBadHigh == 2.5 ...
    && acR.Threshold == cfg.Artifacts.Threshold, ...
    'the Reference section is carried onto the datasets'' ArtifactConfig (Mode, BadLow, BadHigh)');
cfgBin = cfg; cfgBin.Sorting.BinDir = fullfile(root, 'binsOnly');
check(d1.BinDir == "" && string(fileparts(d1.BinFile)) == string(d1.outputFolder()), ...
    'no Sorting.BinDir: the .bin is in the dataset''s output folder');
EphysPipeline.applyConfigToDatasets(cfgBin, pipe.Project);
check(d1.BinDir == string(cfgBin.Sorting.BinDir) && string(fileparts(d1.BinFile)) == string(cfgBin.Sorting.BinDir) ...
    && startsWith(d1.outputFolder(), outRoot) && startsWith(d1.kilosortDir(), outRoot), ...
    'Sorting.BinDir is carried onto the datasets: the .bin goes there, the sorter''s folder stays under the output root');
EphysPipeline.applyConfigToDatasets(cfg, pipe.Project);
check(d1.BinDir == "", 'clearing Sorting.BinDir puts the .bin back in the output folder');
i2 = pipe.Project.findByKey("mouse2/M1_260101_120030");
check(isnan(pipe.Project.Datasets(i2).Fs) && ~isfile(pipe.Project.Datasets(i2).manifestFile()) && ~isnan(d1.Fs), ...
    'constructing the pipeline refreshes the selected datasets only');
cfg0 = cfg; cfg0.Project.OutputRoot = "";
pipe.Config = cfg0;
check(d1.OutputDir == "" && d1.outputFolder() == d1.Folder, 'clearing Project.OutputRoot puts the outputs next to the recording again');
pipe.Config = cfg;
cfgAll = cfg; cfgAll.Project.Selection = "all";
pAll = EphysPipeline(cfgAll, Project=pipe.Project, Refresh=false);
check(isequal(pAll.DatasetIdx, [1 2]), 'Selection="all" selects every dataset');
cfgBad = cfg; cfgBad.Project.Datasets = ["mouse1/M1_260101_120000" "nope/x"];
ws = warning('off', 'EphysPipeline:UnknownDataset');
pBad = EphysPipeline(cfgBad, Project=pipe.Project, Refresh=false);
warning(ws);
check(isequal(pBad.DatasetIdx, pipe.DatasetIdx), 'unknown keys are dropped with a warning');
check(strcmp(errorId(@() EphysPipeline(EphysPipelineConfig())), 'EphysPipeline:NoRoot'), 'no root -> clear error');

fprintf('\n== 2. plan ==\n');
cfg.Signals.Enabled = true; cfg.Spikes.Enabled = true; cfg.Export.Enabled = true; cfg.Export.Formats = "nwb";
cfg.Sorting.Enabled = true; cfg.Sorting.PythonExe = "C:\envs\ks\python.exe"; cfg.Sorting.Execution = "blocking";
check(EphysPipelineConfig.defaults("Sorting").SkipExisting, 'Sorting.SkipExisting is on by default: a re-sort takes hours');
cfg.Sorting.SkipExisting = false;   % the sections below sort a dataset that has a sort already
pipe.Config = cfg;
T = pipe.plan();
check(isempty(dir(fullfile(outRoot, '**', '*.mat'))) && ~isfolder(fullfile(outRoot, 'M1_260101_120000')), 'plan writes nothing');
check(all(ismember(["probe" "sorting" "signals" "spikes" "export:nwb"], T.Step)), 'one row per enabled step (export per format)');
check(T.Status(T.Step == "probe") == "ok" && T.Status(T.Step == "sorting") == "exists: will re-sort", 'probe ok; existing sorting output noted');
check(T.Status(T.Step == "signals") == "ready" && T.Status(T.Step == "spikes") == "ready", 'signals / spikes ready');
check(all(T.Status(startsWith(T.Step, "export")) == "ready"), 'export ready when Signals will produce the extract');
cfgE = cfg; cfgE.Signals.Enabled = false;
pipe.Config = cfgE;
T = pipe.plan();
check(all(T.Status(startsWith(T.Step, "export")) == "no extract file"), 'export without an extract is flagged');
pipe.Config = cfg;
cfgS = cfg; cfgS.Project.Datasets = "mouse2/M1_260101_120030";
p2 = EphysPipeline(cfgS, Project=pipe.Project, Refresh=false);
T2 = p2.plan();
check(T2.Status(T2.Step == "spikes") == "ready" && T2.Status(T2.Step == "probe") == "no probe" ...
    && T2.Status(T2.Step == "sorting") == "no probe" && all(startsWith(T2.Note(startsWith(T2.Step, "export")), "no sorted units (left out)")), ...
    'a missing probe is flagged; spikes needs no sort; export leaves the absent units out');
cfgD = cfg; cfgD.Project.Selection = "all";
pD = EphysPipeline(cfgD, Project=pipe.Project, Refresh=false);
TD = pD.plan(Steps="signals");
check(height(TD) == 2 && all(TD.Status == "ready"), 'recordings with different names share no output under one OutputRoot');
% Both fixtures are subject M1 starting 2026-01-01 12:00, so their unit labels would collide.
pU = EphysPipeline(cfgD, Project=pipe.Project, Refresh=false);
TU = pU.plan(Steps=["signals" "export"]);
isExp = startsWith(TU.Step, "export");
rowU = isExp & TU.Key == "mouse1/M1_260101_120000";
check(all(TU.Status(rowU) == "error: unit label collision") && all(contains(TU.Note(rowU), "mouse2/M1_260101_120030")) ...
    && all(TU.Status(isExp & ~rowU) == "ready"), ...
    'a sorted dataset sharing subject + start minute with another selected dataset cannot label its units');
check(strcmp(errorId(@() pU.run(Steps=["signals" "export"])), 'EphysPipeline:PlanInvalid'), 'run refuses unit label collisions');
cfgI = cfg; cfgI.Project.NamePattern = "X-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}";
pI = EphysPipeline(cfgI, Project=pipe.Project, Refresh=false);
check(all([pI.Project.Datasets.NamePattern] == cfgI.Project.NamePattern), 'the config''s NamePattern is pushed onto the datasets');
TI = pI.plan(Steps=["signals" "spikes" "export"]);
rowI = find(startsWith(TI.Step, "export"));
check(all(TI.Status(rowI) == "error: unit identity") && contains(TI.Note(rowI(1)), "does not match") ...
    && TI.Status(TI.Step == "signals") == "ready" && TI.Status(TI.Step == "spikes") == "ready", ...
    'a name that does not match NamePattern stops only the steps that read sorted units');
cfgI.Export.IncludeUnits = false;
pI.Config = cfgI;
TI = pI.plan(Steps=["signals" "spikes" "export"]);
check(~any(startsWith(TI.Status, "error")), 'steps that do not read sorted units ignore the name');
pipe.Config = cfg;
cfgN = cfg; cfgN.Signals.LFP_Fs = 60000;
pN = EphysPipeline(cfgN, Project=pipe.Project, Refresh=false);
TN = pN.plan(Steps="signals");
check(startsWith(TN.Status(1), "error: LFP_Fs"), 'a rate above the recording rate is flagged per dataset');
cfgP = cfg; cfgP.Probe.DefaultProbeFile = bigProbe; cfgP.Project.Datasets = "mouse2/M1_260101_120030";
pP = EphysPipeline(cfgP, Project=pipe.Project);   % refreshes mouse2: its channel count
TP = pP.plan(Steps="probe");
check(TP.Status(1) == "probe-channel mismatch" && contains(TP.Note(1), "default probe") && TP.Output(1) == string(bigProbe), ...
    'plan checks the default probe for a dataset without one');
TPs = pP.plan(Steps="sorting");
check(TPs.Status(1) == "error: probe-channel mismatch" && contains(TPs.Note(1), "8 sites") && contains(TPs.Note(1), "4 channels"), ...
    'the sorting row blocks on a probe with more sites than the recording has channels');
check(strcmp(errorId(@() pP.checkRun(Steps="sorting")), 'EphysPipeline:PlanInvalid'), 'a run is refused before the .bin is written');
pP.reset();
pP.runSorting();
check(pP.Results.Status(1) == "skipped" && contains(pP.Results.Message(1), "probe-channel mismatch") ...
    && ~isfile(pP.selected().BinFile), 'runSorting skips it too, writing no .bin');
pP.reset();
cfgV = cfg; cfgV.Sorting.PythonExe = "";
pV = EphysPipeline(cfgV, Project=pipe.Project, Refresh=false);
check(strcmp(errorId(@() pV.run()), 'EphysPipeline:ConfigInvalid'), 'run refuses an invalid config');

fprintf('\n== 2a. ICA denoising: hashes, plan rows, checkRun, prepareICAFor (nothing is fitted) ==\n');
pipe.Config = cfg;
keepICA = {d1.ICARemove, d1.ICARemoveSource, d1.ICAModelKey};
icaSteps = ["sorting" "signals" "spikes"];
hashes = @(c) [EphysPipeline.configHash(c, "sorting", d1), EphysPipeline.configHash(c, "signals", d1), ...
    EphysPipeline.configHash(c, "spikes", d1)];   % in the order of icaSteps
% The config as it was before the ICA section existed: no ICA section, no <TYPE>_ICA ticks
% (a standalone script's stepOptions made then looks like this).
noICA = struct('Probe', cfg.Probe, 'Reference', cfg.Reference, 'Artifacts', cfg.Artifacts, ...
    'Signals', rmfield(cfg.Signals, {'LFP_ICA', 'MUA_ICA', 'SPIKE_ICA'}), 'Spikes', cfg.Spikes, ...
    'Sorting', cfg.Sorting, 'Export', cfg.Export);
hOff = hashes(cfg);
check(isequal(hOff, hashes(noICA)), ...
    'ICA off: the sorting, signals and spikes hashes are those of the config without the ICA section and the <TYPE>_ICA ticks');
cfgTk = cfg; cfgTk.Signals.LFP_ICA = false; cfgTk.ICA.Method = "rica";
d1.ICARemove = [1 2]; d1.ICARemoveSource = "manual"; d1.ICAModelKey = "model-a";
check(isequal(hashes(cfgTk), hOff), 'ICA off: its settings, the ticks and the dataset''s components change no hash');
cfgOn = cfg; cfgOn.ICA.Enabled = true; cfgOn.ICA.Method = "rica";   % rica: the Statistics and Machine Learning Toolbox, no package to install
hOn = hashes(cfgOn);
check(all(hOn ~= hOff), 'ICA on: the sorting, signals and spikes hashes change');
d1.ICARemove = 2;
hRm = hashes(cfgOn);
check(all(hRm ~= hOn), 'another choice of components (ICARemove): every hash changes');
d1.ICAModelKey = "model-b";
hKey = hashes(cfgOn);
check(all(hKey ~= hRm), 'the same components of another model (ICAModelKey): every hash changes');
cRule = cfgOn; cRule.ICA.Selection = "auto"; cRule.ICA.LineHz = 50; cRule.ICA.Suggest_Breadth = 0.5;
cRule.ICA.Suggest_CarCorr = NaN; cRule.ICA.Suggest_LineRatio = 3; cRule.ICA.Suggest_Kurtosis = 4; cRule.ICA.Suggest_ArtifactRatio = 2;
check(isequal(hashes(cRule), hKey), ...
    'Selection, LineHz and the Suggest_* rules alone change no hash (the same components of the same model are removed)');
fitOk = true;
fitChange = {'Method', "picard"; 'NumComponents', 3; 'FitHighpassHz', 2; 'FitSegmentSec', 4; 'FitSamples', 5000; ...
    'Tolerance', 1e-5; 'Groups', "shank"; 'FitLowpassHz', 300};
for k = 1:size(fitChange, 1)
    cF = cfgOn; cF.ICA.(fitChange{k, 1}) = fitChange{k, 2};
    fitOk = fitOk && all(hashes(cF) ~= hKey);
end
check(fitOk, ['each fit option (Method, NumComponents, FitHighpassHz, FitSegmentSec, FitSamples, Tolerance, ' ...
    'Groups, FitLowpassHz) changes every hash']);
noLp = struct('Probe', cfgOn.Probe, 'Reference', cfgOn.Reference, 'ICA', rmfield(cfgOn.ICA, 'FitLowpassHz'), ...
    'Artifacts', cfgOn.Artifacts, 'Signals', cfgOn.Signals, 'Spikes', cfgOn.Spikes, 'Sorting', cfgOn.Sorting, ...
    'Export', cfgOn.Export);
check(cfgOn.ICA.FitLowpassHz == 0 && isequal(hashes(noLp), hKey), ...
    'FitLowpassHz 0 (no low-pass): the hashes of an ICA section without the field (outputs made before it stay current)');
cTa = cfgOn; cTa.ICA.TaperUm = 30;
cTa2 = cfgOn; cTa2.ICA.TaperUm = 60;
noGT = struct('Probe', cfgOn.Probe, 'Reference', cfgOn.Reference, 'ICA', rmfield(cfgOn.ICA, {'Groups', 'TaperUm'}), ...
    'Artifacts', cfgOn.Artifacts, 'Signals', cfgOn.Signals, 'Spikes', cfgOn.Spikes, 'Sorting', cfgOn.Sorting, ...
    'Export', cfgOn.Export);
check(all(hashes(cTa) ~= hKey) && all(hashes(cTa2) ~= hashes(cTa)) && isequal(hashes(noGT), hKey) ...
    && cfgOn.ICA.Groups == "all" && cfgOn.ICA.TaperUm == 0, ...
    ['TaperUm changes every hash (what is taken out), each width its own; Groups "all" and TaperUm 0 hash as an ' ...
     'ICA section without them (outputs made before the options stay current)']);
noTol = struct('Probe', cfgOn.Probe, 'Reference', cfgOn.Reference, 'ICA', rmfield(cfgOn.ICA, 'Tolerance'), ...
    'Artifacts', cfgOn.Artifacts, 'Signals', cfgOn.Signals, 'Spikes', cfgOn.Spikes, 'Sorting', cfgOn.Sorting, ...
    'Export', cfgOn.Export);
check(isnan(cfgOn.ICA.Tolerance) && isequal(hashes(noTol), hKey), ...
    'Tolerance NaN (the method''s own): the hashes of an ICA section without the field (outputs made before it stay current)');
cTr = cfgOn; cTr.ICA.Tolerance = icaSolverDefaults("rica").Tolerance;       % rica's own, typed in
cTp = cfgOn; cTp.ICA.Method = "picard";
cTp7 = cTp; cTp7.ICA.Tolerance = icaSolverDefaults("picard").Tolerance;     % Picard's own, typed in
cTx = cfgOn; cTx.ICA.Tolerance = icaSolverDefaults("picard").Tolerance;     % Picard's own, but the method is rica
check(isequal(hashes(cTr), hKey) && isequal(hashes(cTp7), hashes(cTp)) && all(hashes(cTx) ~= hKey), ...
    ['Tolerance the method''s own typed in (rica 1e-6, Picard 1e-7: the app''s Method''s default unticked) hashes ' ...
     'as NaN does (the same fit); another method''s own is a tolerance like any other']);
cDev = cfgOn; cDev.ICA.Method = "picard";
hPic = hashes(cDev);
cDev.ICA.Device = "gpu";
noDev = noTol; noDev.ICA = rmfield(cfgOn.ICA, 'Device');
check(cfgOn.ICA.Device == "cpu" && isequal(hashes(cDev), hPic) && isequal(hashes(noDev), hKey), ...
    ['Device changes no hash, and an ICA section without it hashes as before (where the model is fitted: ' ...
     'its key names it)']);
cIt = cfgOn; cIt.ICA.MaxIterations = 2000;
noIt = noTol; noIt.ICA = rmfield(cfgOn.ICA, 'MaxIterations');
check(isnan(cfgOn.ICA.MaxIterations) && isequal(hashes(cIt), hKey) && isequal(hashes(noIt), hKey), ...
    ['MaxIterations changes no hash, and an ICA section without it hashes as before (a fit stops where it ' ...
     'converges: the limit decides only whether a slow fit fails)']);
cKu = cfgOn; cKu.ICA.KeepUnconverged = true;
noKu = noTol; noKu.ICA = rmfield(cfgOn.ICA, 'KeepUnconverged');
check(~cfgOn.ICA.KeepUnconverged && isequal(hashes(cKu), hKey) && isequal(hashes(noKu), hKey), ...
    ['KeepUnconverged changes no hash, and an ICA section without it hashes as before (a fit kept though it ' ...
     'did not converge has a key of its own, which ICAModelKey carries)']);
ticksOk = true;
for t = ["LFP_ICA" "MUA_ICA" "SPIKE_ICA"]
    cT = cfgOn; cT.Signals.(t) = false;
    hT = hashes(cT);
    ticksOk = ticksOk && hT(2) ~= hKey(2) && hT(1) == hKey(1) && hT(3) == hKey(3);
end
check(ticksOk, 'each <TYPE>_ICA tick changes the signals hash only');
acOff = EphysPipeline.detectionConfig(cfg);
fpOff = EphysPipeline.artifactFingerprint(acOff, d1);
acOn = EphysPipeline.detectionConfig(cfgOn);
check(~contains(fpOff, """ICA""") && ~contains(fpOff, """ica""") && acOn.ICA.Enabled && acOn.ICA.Method == "rica", ...
    'ICA off: the artifact cache''s fingerprint holds nothing of it; the detection config carries the ICA section');
fpOn = EphysPipeline.artifactFingerprint(acOn, d1);
d1.ICARemove = [];
check(contains(fpOn, """ica""") && fpOn ~= fpOff && EphysPipeline.artifactFingerprint(acOn, d1) == fpOff, ...
    'ICA on: the fingerprint holds the model and the components taken out; none taken out, it is the one without ICA');
d1.ICARemove = 2;
fpOn2 = EphysPipeline.artifactFingerprint(acOn, d1);
fpTa = EphysPipeline.artifactFingerprint(EphysPipeline.detectionConfig(cTa), d1);
check(fpTa ~= fpOn2 && ~contains(fpOn2, """taper""") && contains(fpTa, """taper"""), ...
    'TaperUm: the artifact cache''s fingerprint holds the taper (none without it, as before)');
d1.ICARemove = [];

d1.ICARemove = []; d1.ICARemoveSource = ""; d1.ICAModelKey = "";   % never reviewed
pC = EphysPipeline(cfgOn, Project=pipe.Project, Refresh=false);
pC.LogFcn = @(m) appendLog(m);
check(d1.icaOn() && d1.ArtifactConfig.ICA.Method == "rica", 'the ICA section is carried onto the datasets'' ArtifactConfig');
TC = pC.plan(Steps=icaSteps);
probs = d1.icaProblems();
check(~isempty(probs) && height(TC) == 3 && all(TC.Status == "error: ICA") && all(TC.Note == strjoin(probs, " ")), ...
    'Selection "manual", components never chosen: the sorting, signals and spikes rows stop on the dataset (icaProblems'' text)');
check(strcmp(errorId(@() pC.checkRun(Steps=icaSteps)), 'EphysPipeline:PlanInvalid') ...
    && strcmp(errorId(@() pC.run(Steps="spikes", DryRun=true)), 'EphysPipeline:PlanInvalid'), ...
    'checkRun refuses it, and a dry run stops on it too');
heardICA = 0;
    function hearICA(varargin); heardICA = heardICA + 1; end
check(strcmp(errorId(@() pC.prepareICAFor(d1, @hearICA, [0 1])), 'EphysPipeline:ICA') && heardICA == 0, ...
    'a step called on its own stops on it before fitting anything (prepareICAFor: EphysPipeline:ICA)');
cfgOnA = cfgOn; cfgOnA.Artifacts.Enabled = true;
pC.Config = cfgOnA;
TA = pC.plan(Steps="artifacts");
cfgOnA.Artifacts.Enabled = false;
pC.Config = cfgOnA;
TA0 = pC.plan(Steps="artifacts");
check(TA.Status == "error: ICA" && TA0.Status == "ready", 'the artifacts row stops on it only while automatic detection is on');
cfgOnA.Artifacts.Enabled = true;
cfgOnA.Denoise.Order = ["Detection" "LineNoise" "ICA" "Reference"];
pC.Config = cfgOnA;
TAd = pC.plan(Steps="artifacts");
check(TAd.Status == "ready" && ~isempty(d1.icaProblems()), ...
    'Detection placed before ICA: the artifacts row goes on (it reads without ICA), the components still not chosen');
cfgOnS = cfgOn; cfgOnS.Signals.LFP_ICA = false; cfgOnS.Signals.BlankArtifacts = false;
pC.Config = cfgOnS;
TS = pC.plan(Steps=icaSteps);
check(TS.Status(TS.Step == "signals") == "ready" && all(TS.Status(TS.Step ~= "signals") == "error: ICA"), ...
    'no derived signal takes it: the signals row goes on');
cfgOnS.Signals.BlankArtifacts = true; cfgOnS.Artifacts.Enabled = true; cfgOnS.Artifacts.ApplyToSignals = true;
pC.Config = cfgOnS;
TSb = pC.plan(Steps="signals");
cfgOnS.Denoise.Order = ["Detection" "LineNoise" "ICA" "Reference"];
pC.Config = cfgOnS;
TSd = pC.plan(Steps="signals");
check(TSb.Status == "error: ICA" && TSd.Status == "ready", ...
    ['no derived signal takes it but they erase the detected periods: the signals row stops while the detection ' ...
     'reads through ICA, and goes on with Detection placed before ICA']);
cfgAuto = cfgOn; cfgAuto.ICA.Selection = "auto";
pC.Config = cfgAuto;
TC = pC.plan(Steps=icaSteps);
check(~any(TC.Status == "error: ICA"), 'Selection "auto": a dataset without a model or a choice is no error (the run fits and suggests)');
pC.Config = cfgOn;
d1.ICARemoveSource = "manual";   % reviewed: nothing to remove
TC = pC.plan(Steps=icaSteps);
check(~any(TC.Status == "error: ICA") && isempty(d1.icaProblems()), 'components reviewed by hand: no ICA error');
d1.ICARemoveSource = ""; d1.ICAModelKey = "model-old";   % a hand-made choice a refit voided: waiting for a person
pC.Config = cfgAuto;
TC = pC.plan(Steps=icaSteps);
check(all(TC.Status == "error: ICA") && ~isempty(d1.icaProblems()), ...
    'Selection "auto", a hand-made choice voided by a refit (waiting): every reading row stops on it');
d1.ICAModelKey = "";
cfgBadI = cfgOn; cfgBadI.ICA.FitSamples = 0;   % validate reports it, once
pC.Config = cfgBadI;
TC = pC.plan(Steps=icaSteps);
check(~any(TC.Status == "error: ICA") && any(cfgBadI.validate(CheckPaths=false).Field == "ICA.FitSamples"), ...
    'an ICA value out of range is validate''s issue, not an "error: ICA" row per dataset');
% ICA before a local reference it does not clean: a note on the rows that take both, never an error.
keepMap = d1.LocalReferenceMap;
cfgLoc = cfgAuto; cfgLoc.Artifacts.Enabled = false;
cfgLoc.Reference.Local = true; cfgLoc.Reference.Mode = "none";
cfgLoc.Signals.LFP_Reference = false;
d1.LocalReferenceMap = struct('reference', 1, 'channels', 1:4);
d1.ICARemove = []; d1.ICARemoveSource = ""; d1.ICAModelKey = "";
pC.Config = cfgLoc;
TL = pC.plan(Steps=icaSteps);
cfgLoc.Denoise.Order = ["LineNoise" "Reference" "ICA" "Detection"];
pC.Config = cfgLoc;
TLr = pC.plan(Steps=icaSteps);
noted = contains(TL.Note, "Local reference channel(s) 1 of") & contains(TL.Note, "comes back, inverted");
check(isequal(noted, TL.Step ~= "signals") && ~any(startsWith(TL.Status, "error")) && isequal(TL.Status, TLr.Status) ...
    && ~any(contains(TLr.Note, "comes back, inverted")), ...
    ['ICA before the local reference: the Note of the sorting and spikes rows says so, their Status stays; not the ' ...
     'signals row while no signal takes the reference, nor any with the reference first']);
cfgLoc.Artifacts.Enabled = true; cfgLoc.Signals.BlankArtifacts = false;
cfgLoc.Signals.LFP_Reference = true;
cfgLoc.Denoise.Order = ["LineNoise" "ICA" "Reference" "Detection"];
pC.Config = cfgLoc;
TLa = pC.plan(Steps=["artifacts" "signals"]);
cfgLoc.Denoise.Order = ["LineNoise" "ICA" "Detection" "Reference"];
pC.Config = cfgLoc;
TLd = pC.plan(Steps=["artifacts" "signals"]);
check(isequal(contains(TLa.Note, "comes back, inverted"), [true; true]) ...
    && isequal(contains(TLd.Note, "comes back, inverted"), TLd.Step == "signals") ...
    && all([TLa.Status; TLd.Status] == "ready"), ...
    'the artifacts row says it while the detection reads through both; the signals row when a signal takes both');
d1.LocalReferenceMap = keepMap;
pC.Config = cfgOn;
pC.reset();
pC.runSignals(DryRun=true);
check(contains(pC.Results.Message(1), "LFP ICA denoised"), 'the signals dry run names the signals that take ICA');
pipe.Config = cfg;
pipe.reset();
pipe.runSignals(DryRun=true);
check(~contains(pipe.Results.Message(1), "ICA"), 'with ICA off it says nothing of it');
nLog = numel(logs);
heardICA = 0;
check(~pipe.prepareICAFor(d1, @hearICA, [0 1]) && numel(logs) == nLog && heardICA == 0, ...
    'ICA off: prepareICAFor does nothing, reports and logs nothing (WORKED false)');
d1.ICARemove = keepICA{1}; d1.ICARemoveSource = keepICA{2}; d1.ICAModelKey = keepICA{3};
pipe.reset();

fprintf('\n== 2b. the CSD: no hash changes while it is off ==\n');
% The config as it was before the CSD existed: no CSD tick, no CSD_* field.
fS = string(fieldnames(cfg.Signals));
csdNames = cellstr(fS(fS == "CSD" | startsWith(fS, "CSD_")));
noCSD = struct('Probe', cfg.Probe, 'Reference', cfg.Reference, 'Artifacts', cfg.Artifacts, ...
    'Signals', rmfield(cfg.Signals, csdNames), 'Spikes', cfg.Spikes, 'Sorting', cfg.Sorting, 'Export', cfg.Export);
noCSDon = noCSD; noCSDon.Signals = rmfield(cfgOn.Signals, csdNames); noCSDon.ICA = cfgOn.ICA;
hOff = hashes(cfg);
check(~cfg.Signals.CSD && numel(csdNames) > 20 && isequal(hOff, hashes(noCSD)) && isequal(hashes(cfgOn), hashes(noCSDon)), ...
    ['CSD off: the sorting, signals and spikes hashes are those of the config without any CSD field, ICA off ' ...
     'and on (no output made before the CSD existed turns stale)']);
cfgCx = cfg; cfgCx.Signals.CSD_Method = "kcsd"; cfgCx.Signals.CSD_Fs = 500; cfgCx.Signals.CSD_ICA = false;
cfgCx.Signals.CSD_Overwrite = true;
check(isequal(hashes(cfgCx), hOff) ...
    && isequal(pipe.outputPathFor("signals", d1), EphysPipeline(cfgCx, Project=pipe.Project, Refresh=false).outputPathFor("signals", d1)), ...
    'CSD off: its settings change no hash and no file');
csdHash = @(c) EphysPipeline.configHash(c, "signals:csd", d1);
cfgCon = cfg; cfgCon.Signals.CSD = true;
hCon = csdHash(cfgCon);
cfgCo2 = cfgCon; cfgCo2.Signals.CSD_Overwrite = true;
cfgCk = cfgCon; cfgCk.Signals.CSD_KR = 0.5; cfgCk.Signals.CSD_KRs = "0.1"; cfgCk.Signals.CSD_StepUm = 10;
cfgCm = cfgCon; cfgCm.Signals.CSD_Method = "standard";
cfgCf = cfgCon; cfgCf.Signals.CSD_Fs = 500;
cfgCl = cfgCon; cfgCl.Signals.LFP_Fs = 500; cfgCl.Signals.MUA = true; cfgCl.Signals.ChannelRemap = "2 1";
cfgCs = cfgCon; cfgCs.Signals.BlankArtifacts = false;
check(isequal(hashes(cfgCon), hOff) && isequal(hashes(cfgCm), hOff) && startsWith(hCon, "cfg-") ...
    && ~ismember(hCon, hOff), ...
    ['CSD on, or a setting only it uses: the sorting, signals and spikes hashes are as without it (no other file ' ...
     'turns stale); the CSD file has a hash of its own ("signals:csd")']);
check(csdHash(cfgCo2) == hCon && csdHash(cfgCk) == hCon && csdHash(cfgCl) == hCon ...
    && csdHash(cfgCm) ~= hCon && csdHash(cfgCf) ~= hCon && csdHash(cfgCs) ~= hCon, ...
    ['the CSD file''s hash: not CSD_Overwrite, what its estimator does not use (kCSD''s settings with iCSD, the ' ...
     'step on the "sites" grid) nor the other signals'' own settings (the LFP''s rate, MUA, the remap); its method, ' ...
     'rate and a setting every signal shares do']);
cfgCa = cfgCon; cfgCa.Signals.BadMode = "auto";
cfgCa2 = cfgCa; cfgCa2.Signals.LFP_Fs = 500;
check(csdHash(cfgCa2) ~= csdHash(cfgCa), ...
    'BadMode "auto": the LFP''s own settings count for the CSD file too (its bad channels, left out, are found on the LFP)');
ownP = d1.ProbeFile;
d1.ProbeFile = bigProbe;
check(csdHash(cfgCon) ~= hCon && EphysPipeline.configHash(cfgCon, "signals", d1) == hOff(2), ...
    'another probe changes the CSD file''s hash (its columns are the probe''s), not the signals hash');
d1.ProbeFile = ownP;

fprintf('\n== 3. probe + behavior preflights ==\n');
pP.checkProbes();
dP = pP.selected();
mP = readJsonFile(dP.manifestFile());
check(dP.ProbeFile == "" && pP.Results.Output(1) == string(bigProbe) && pP.Results.Status(1) == "probe-channel mismatch" ...
    && string(mP.probe.file) == "", ...
    'the default probe is used, neither assigned nor saved; 8-site probe vs 4-channel recording is a mismatch');
cfgP2 = cfgP; cfgP2.Probe.DefaultProbeFile = probeFile;
pP.Config = cfgP2;
check(pP.probeFor(dP) == string(probeFile), 'an edited default probe applies at once');
cfgW = cfgP; cfgW.Probe.WriteDefaultToManifest = true;
pP.Config = cfgW; pP.reset();
pP.checkProbes(DryRun=true);
mP = readJsonFile(dP.manifestFile());
check(dP.ProbeFile == "" && string(mP.probe.file) == "" && contains(pP.Results.Message(1), "dry run"), ...
    'WriteDefaultToManifest in a dry run: the default is not saved');
pP.reset();
pP.checkProbes();
mP = readJsonFile(dP.manifestFile());
check(dP.ProbeFile == string(bigProbe) && string(mP.probe.file) == string(bigProbe) && mP.probe.exists, ...
    'WriteDefaultToManifest assigns the default probe and saves it');
dP.ProbeFile = "";
dP.writeManifest();
cfgR = cfgP; cfgR.Probe.DefaultProbeFile = bigProbe;
cfgR.Probe.RuleSubjects = ["zz*" "m?"]; cfgR.Probe.RuleProbes = string({bigProbe, probeFile});
pP.Config = cfgR; pP.reset();
[pf, src] = pP.probeFor(dP);
check(pf == string(bigProbe) && src == "default" && dP.DefaultProbeFile == string(bigProbe), ...
    ['probe rules are ignored without AutoAssign: the default applies, and is the dataset''s DefaultProbeFile ' ...
     '(the ICA''s shanks and taper)']);
cfgR.Probe.AutoAssign = true;
pP.Config = cfgR;
[pf, src] = pP.probeFor(dP);
check(pf == string(probeFile) && src == "rule" && pP.plan(Steps="probe").Status(1) == "ok" ...
    && dP.DefaultProbeFile == string(probeFile) && EphysPipeline.fallbackProbe(cfgR.Probe, dP) == string(probeFile), ...
    ['with AutoAssign the first matching rule (subject pattern, not case sensitive) beats the default; it is ' ...
     'also the dataset''s DefaultProbeFile before it is assigned (fallbackProbe)']);
[pf, k] = EphysPipeline.probeRule(dP, ["zz*" "*"], string({bigProbe, probeFile}));
check(pf == string(probeFile) && k == 2, 'a "*" rule matches every dataset');
pP.checkProbes(DryRun=true);
mP = readJsonFile(dP.manifestFile());
check(dP.ProbeFile == "" && string(mP.probe.file) == "" && contains(pP.Results.Message(1), "probe rule") ...
    && contains(pP.Results.Message(1), "dry run"), 'a dry run does not save the rule''s probe');
pP.reset();
pP.checkProbes();
mP = readJsonFile(dP.manifestFile());
check(dP.ProbeFile == string(probeFile) && string(mP.probe.file) == string(probeFile) && pP.Results.Status(1) == "ok", ...
    'the probe check assigns the rule''s probe and saves it in the manifest');
ownDs = pipe.Project.Datasets(1);
T = EphysPipeline.assignProbeRules(pipe.Project.Datasets, "*", bigProbe);
check(ownDs.ProbeFile == string(probeFile) && isempty(T), 'a dataset''s own probe is never replaced by a rule');
T = EphysPipeline.assignProbeRules(pipe.Project.Datasets, "*", fullfile(root, 'nope.json'));
check(isempty(T), 'a rule whose probe file is missing assigns nothing');
dP.ProbeFile = "";
T = EphysPipeline.assignProbeRules(pipe.Project.Datasets, "zz*", bigProbe);
check(isempty(T) && dP.ProbeFile == "", 'a subject no rule matches is left without a probe');
T = EphysPipeline.assignProbeRules(pipe.Project.Datasets, ["zz*" "m1"], string({bigProbe, bigProbe}));
check(height(T) == 1 && T.Dataset == string(dP.Name) && T.Saved && dP.ProbeFile == string(bigProbe), ...
    'assignProbeRules assigns by subject pattern and saves the manifest');
cfgBad = cfgR; cfgBad.Probe.RuleSubjects = ["a" "b"]; cfgBad.Probe.RuleProbes = string(probeFile);
check(any(contains(cfgBad.validate().Message, "one entry each")), 'validate flags rules with mismatched lists');
dP.ProbeFile = "";
dP.writeManifest();
cfg.Behavior.Enabled = true; cfg.Behavior.SearchDirs = behDir;
pipe.Config = cfg;
pipe.reset();
pipe.checkBehavior();
check(pipe.Results.Status(1) == "matched (prefix)" && d1.BehaviorFile == string(fullfile(behDir, 'mouseA_260101T120000.mat')), ...
    'behavior matched by file-name prefix');
m = readJsonFile(d1.manifestFile());
check(strcmp(m.behavior.subject, 'mouseA') && m.behavior.n_trials == 2, 'association written to the manifest');
behOut = pipe.outputPathFor("behavior", d1);
Bh = load(behOut);
check(any(pipe.Results.Step == "behavior:file" & pipe.Results.Output == behOut) && Bh.behavior.nTrials == 2, ...
    'behavior step writes <Name>_behavior.mat (Behavior.WriteFile)');
pipe.reset();
pipe.checkBehavior();
check(pipe.Results.Status(1) == "associated", 'existing association kept unless Overwrite');
% The session file offline (a disk or share not connected): the association stays.
behFile = d1.BehaviorFile;
movefile(behFile, behFile + ".offline");
pipe.reset();
pipe.checkBehavior();
Tb = pipe.plan(Steps="behavior");
rep = pipe.Project.refresh(Datasets=pipe.DatasetIdx);
m = readJsonFile(d1.manifestFile());
check(pipe.Results.Status(1) == "behavior file missing" && height(pipe.Results) == 1 && Tb.Status(1) == "behavior file missing" ...
    && d1.BehaviorFile == behFile && rep.Manifest && string(m.behavior.file) == behFile && ~m.behavior.exists, ...
    'a session file that is not there keeps its association (step, plan, refresh and manifest)');
movefile(behFile + ".offline", behFile);
% A dry run matches, but associates, pairs and writes nothing.
d1.BehaviorFile = "";
delete(behOut);
pipe.reset();
pipe.checkBehavior(DryRun=true);
R = pipe.Results;
m = readJsonFile(d1.manifestFile());
check(R.Status(R.Step == "behavior") == "dry run" && R.Output(R.Step == "behavior") == behFile && d1.BehaviorFile == "" ...
    && nnz(startsWith(R.Step, "behavior:")) == 2 && all(R.Status(startsWith(R.Step, "behavior:")) == "dry run") ...
    && ~isfile(behOut) && string(m.behavior.file) == behFile, ...
    'checkBehavior(DryRun=true) says what it would associate, pair and write, and changes nothing');
d1.BehaviorFile = behFile;
pipe.reset();
pipe.checkBehavior();
% Behavior.Search off: no folder is searched; the associated session is
% paired and written, a dataset without one is "no session".
cfgNS = cfg; cfgNS.Behavior.Search = false; cfgNS.Behavior.Overwrite = true;
cfgNS.Behavior.SearchDirs = fullfile(root, 'no_such_folder');
pipe.Config = cfgNS;
check(~any(cfgNS.validate(CheckPaths=true).Field == "SearchDirs"), 'Behavior.Search off: SearchDirs is not checked');
delete(behOut);
pipe.reset(); logs = strings(0, 1);
pipe.checkBehavior();
R = pipe.Results;
check(R.Status(R.Step == "behavior") == "associated" && d1.BehaviorFile == behFile && isfile(behOut) ...
    && any(R.Step == "behavior:file" & R.Status == "done") && ~any(contains(logs, "session file(s) under")) ...
    && any(contains(logs, "no search")), ...
    'Behavior.Search off: the associated session is kept (even with Overwrite) and its behavior file written, with no search');
d1.BehaviorFile = "";
delete(behOut);
pipe.reset();
pipe.checkBehavior();
R = pipe.Results;
Tb = pipe.plan(Steps="behavior");
check(height(R) == 1 && R.Status(1) == "no session" && ~isfile(behOut) && d1.BehaviorFile == "" ...
    && Tb.Status(1) == "no session", ...
    'Behavior.Search off: a dataset without a session is "no session" (step and plan), nothing matched or written');
d1.BehaviorFile = behFile;
d1.writeManifest();
pipe.Config = cfg;
pipe.reset();
pipe.checkBehavior();

fprintf('\n== 4. artifacts cache ==\n');
cfg.Artifacts.Enabled = true; cfg.Artifacts.Method = "microvolts"; cfg.Artifacts.Threshold = 3000; cfg.Artifacts.MinChannels = 1;
pipe.Config = cfg;
pipe.reset(); logs = strings(0, 1);
pipe.runArtifacts();
cacheFile = pipe.outputPathFor("artifacts", d1);
check(isfile(cacheFile) && contains(pipe.Results.Message(1), "computed"), 'intervals computed and cached');
mA = readJsonFile(d1.manifestFile()).artifacts;
cA = readJsonFile(cacheFile);
check(mA.exists && string(mA.file) == cacheFile && mA.detected == cA.nIntervals ...
    && abs(mA.detected_s - sum(diff(reshape(cA.intervals, [], 2), 1, 2))) < 1e-9 ...
    && string(mA.created) == string(cA.created), ...
    'a detection rewrites the manifest: its artifacts block names the interval file and counts the detected artifacts');
check(isstruct(mA.handling) && mA.handling.auto_detection && string(mA.handling.sorting.treatment) == "noise fill" ...
    && string(mA.handling.sorting.periods) == "manual + automatic", ...
    'the artifacts block records how the steps treat the periods (from the applied config)');
pipe.reset(); logs = strings(0, 1);
pipe.runArtifacts();
check(contains(pipe.Results.Message(1), "cache"), 'second run reuses the cache');
cached = readJsonFile(cacheFile);
% cachedDetection: does the cache hold what a config detects? Nothing detected or written.
cacheText = fileread(cacheFile); manText = fileread(d1.manifestFile());
acfg0 = d1.ArtifactConfig; refSource0 = d1.ReferenceExcludeSource; refExclude0 = d1.ReferenceExclude;
[ok, match, ivC] = EphysPipeline.cachedDetection(cfg, d1);
check(ok && match && isequal(ivC, reshape(cached.intervals, [], 2)) ...
    && EphysPipeline.artifactFingerprint(EphysPipeline.detectionConfig(cfg), d1) == string(cached.fingerprint), ...
    'cachedDetection: the cache holds what the current settings detect, and gives its intervals (artifactIntervalsFor''s fingerprint)');
cfgT = cfg; cfgT.Artifacts.Threshold = 2500;
[ok, match, ivT] = EphysPipeline.cachedDetection(cfgT, d1);
cfgS = cfg; cfgS.Artifacts.NoiseSeed = cfg.Artifacts.NoiseSeed + 1;
[okS, matchS] = EphysPipeline.cachedDetection(cfgS, d1);
check(ok && ~match && isempty(ivT) && okS && matchS, ...
    'another threshold: known, not a match; another noise seed (how periods are filled, not which): still a match');
cfgCM = cfg; cfgCM.Artifacts.CommonModeThreshold = 2000;
[okCM, matchCM] = EphysPipeline.cachedDetection(cfgCM, d1);
cfgCU = cfg; cfgCU.Artifacts.CommonModeUnreferenced = ~cfg.Artifacts.CommonModeUnreferenced;
[okCU, matchCU] = EphysPipeline.cachedDetection(cfgCU, d1);
check(okCM && ~matchCM && okCU && ~matchCU && cfg.Artifacts.CommonModeUnreferenced && cfg.Artifacts.CommonModeThreshold == 1500, ...
    'CommonModeUnreferenced / CommonModeThreshold are in the cache''s fingerprint: a changed value detects again (defaults true, 1500 uV)');
cfgOff = cfg; cfgOff.Artifacts.Enabled = false;
[ok, match] = EphysPipeline.cachedDetection(cfgOff, d1);
check(~ok && ~match, 'automatic detection off: cachedDetection cannot tell');
cfgR = cfg; cfgR.Reference.Mode = "car";
d1.ReferenceExcludeSource = "";
[okR, matchR] = EphysPipeline.cachedDetection(cfgR, d1);
d1.ReferenceExcludeSource = "manual";
[okM, matchM] = EphysPipeline.cachedDetection(cfgR, d1);
d1.ReferenceExcludeSource = refSource0;
check(~okR && ~matchR && okM && ~matchM, ...
    'a common reference whose left-out channels are not settled: cannot tell; once settled it can (here: other settings)');
[okP, matchP, ivP, sumP] = EphysPipeline.cachedDetection(cfgOff, d1, Preview=true);
check(okP && matchP && isequal(ivP, ivC) && isstruct(sumP) && numel(sumP.channelCounts) == d1.NumChannels ...
    && sumP.nIntervals == size(ivC, 1) && isequal(sumP.intervals, ivC) && isscalar(sumP.rmsWindowMs) ...
    && sumP.method == string(cfg.Artifacts.Method) && isfield(cached, 'summary') && ~isfield(cached.summary, 'intervals'), ...
    ['Preview: detection off is asked as on (the Artifacts tab''s preview); the cache keeps its detection''s summary ' ...
    '(per-channel counts), given back with the intervals']);
check(isequal(fileread(cacheFile), cacheText) && isequal(fileread(d1.manifestFile()), manText) ...
    && isequaln(d1.ArtifactConfig, acfg0) && d1.ReferenceExcludeSource == refSource0 && isequal(d1.ReferenceExclude, refExclude0), ...
    'cachedDetection writes nothing and changes nothing on the dataset');
writeJsonFile(cacheFile, rmfield(cached, 'summary'));   % a cache from before the summary was kept
[okO, matchO, ivO, sumO] = EphysPipeline.cachedDetection(cfg, d1);
fid = fopen(cacheFile, 'w'); fwrite(fid, cacheText, 'char'); fclose(fid);
check(okO && matchO && isequal(ivO, ivC) && isempty(sumO), ...
    'a cache without a summary still matches; it has no summary to give');
d1.ManualArtifacts = [0.001 0.002; 0.005 0.006];
pipe.reset();
pipe.runArtifacts();
ivM = pipe.artifactIntervalsFor(d1);
check(contains(pipe.Results.Message(1), "cache") && isequal(readJsonFile(cacheFile), cached) ...
    && isequal(ivM, d1.artifactIntervals()), ...
    'a new manual period needs no new detection: the cached detection is merged with the manual periods');
check(string(cached.schema) == "ephys-artifacts/3" && isequal(EphysDataset.mergeIntervals([d1.ManualArtifacts; ...
    reshape(cached.intervals, [], 2)]), ivM), 'the cache holds the automatic detection alone');
% A detected artifact moved by hand: applied to the cached detection, which stays as found.
autoC = reshape(cached.intervals, [], 2);
apart = ~EphysDataset.overlapsIntervals(autoC(:, 1), autoC(:, 2), d1.ManualArtifacts) & diff(autoC, 1, 2) >= 3 / d1.Fs;
[~, kC] = max(diff(autoC, 1, 2) .* apart);   % the longest clear of the manual periods
d1.setArtifactAdjustment(autoC(kC, :), autoC(kC, :) + [1 -1] / d1.Fs);
pipe.reset(); logs = strings(0, 1);
pipe.runArtifacts();
ivA = pipe.artifactIntervalsFor(d1);
check(contains(pipe.Results.Message(1), "cache") && isequal(readJsonFile(cacheFile), cached) ...
    && isequal(ivA, EphysDataset.mergeIntervals([d1.ManualArtifacts; d1.adjustArtifacts(autoC)])) ...
    && isequal(ivA, d1.artifactIntervals()) && ~isequal(ivA, ivM) && any(contains(logs, "1 with bounds moved by hand")), ...
    'a moved bound needs no new detection: the cached detection takes it (logged)');
d1.ArtifactAdjustments = zeros(0, 4);
cfgA = cfg; cfgA.Artifacts.Threshold = 2000;
pipe.Config = cfgA; pipe.reset(); pipe.runArtifacts();
check(contains(pipe.Results.Message(1), "computed"), 'changing the settings invalidates the cache');
pipe.Config = cfg;
d1.ExcludeChannels = 3;
pipe.reset(); pipe.runArtifacts();
check(contains(pipe.Results.Message(1), "computed"), 'changing the excluded channels invalidates the cache');
d1.ExcludeChannels = [];
d1.ManualArtifacts = [0.001 0.002];
d1.writeManifest();
cfgQ = cfg; cfgQ.Parallel.Enabled = true; cfgQ.Artifacts.CacheIntervals = false;
pipe.Config = cfgQ; pipe.reset(); logs = strings(0, 1);
pipe.runArtifacts();
ivQ = pipe.artifactIntervalsFor(d1);
check(contains(pipe.Results.Message(1), "computed") && isequal(ivQ, d1.artifactIntervals()) ...
    && any(contains(logs, "parallel")), 'Parallel.Enabled reaches artifactIntervals (one chunk: serial) and is logged');
check(any(contains(logs, "interval(s) computed") & contains(logs, "covering")), ...
    'the artifact log line reports how much of the recording the intervals cover');
check(any(contains(logs, "detected earlier in this run")), ...
    'without the cache file a detection is still made once per run (reused by the next step)');
manual0 = d1.ManualArtifacts;
d1.ManualArtifacts = [0 d1.NumSamples / d1.Fs];
logs = strings(0, 1);
pipe.artifactIntervalsFor(d1);
check(any(contains(logs, "(100%)") & contains(logs, "WARNING")), ...
    'silencing over half the recording is flagged in the log');
d1.ManualArtifacts = manual0;
% Always: detected and kept whatever Enabled and CacheIntervals say (the precompute after a copy).
cfgW = cfg; cfgW.Artifacts.Enabled = false; cfgW.Artifacts.CacheIntervals = false;
delete(cacheFile);
pipe.Config = cfgW; pipe.reset(); logs = strings(0, 1);
[ivW, srcW] = pipe.artifactIntervalsFor(d1, [], Always=true);
cW = readJsonFile(cacheFile, ErrorOnFail=false);
[okW, matchW] = EphysPipeline.cachedDetection(cfgW, d1, Preview=true);
check(srcW == "computed" && isstruct(cW) && okW && matchW && ~d1.ArtifactConfig.Enabled ...
    && isequal(ivW, EphysDataset.mergeIntervals([d1.ManualArtifacts; reshape(cW.intervals, [], 2)])), ...
    ['Always: detection off and not cached, it is detected and kept as with both on; the dataset''s ' ...
    'ArtifactConfig stays the config''s (Enabled off)']);
[~, srcN] = pipe.artifactIntervalsFor(d1);
check(startsWith(srcN, "manual"), 'without Always, detection off gives the manual periods only');
% Detections: pipelines built on one store share what they detect (the app's buildPipeline).
M = containers.Map('KeyType', 'char', 'ValueType', 'any');
pA = EphysPipeline(cfg, Project=pipe.Project, Refresh=false, Detections=M); pA.LogFcn = [];
pA.artifactIntervalsFor(d1);
pB = EphysPipeline(cfg, Project=pipe.Project, Refresh=false, Detections=M); pB.LogFcn = [];
[~, srcB] = pB.artifactIntervalsFor(d1);
pB.reset();
[~, srcR] = pB.artifactIntervalsFor(d1);
check(isKey(M, EphysPipeline.detectionKey(cfg, d1)) && isKey(M, EphysPipeline.detectionKey(cfgW, d1)) ...
    && srcB == "reused" && srcR == "cache" && M.Count == 1, ...
    ['Detections=M: a pipeline takes what another built on M detected (detectionKey, the same with detection ' ...
    'off: every detection is made with it on); reset starts a store of its own and leaves M']);
pipe.Config = cfg;

fprintf('\n== 5. sorting dry run ==\n');
cfg.Sorting.DryRun = true;
pipe.Config = cfg;
pipe.reset(); logs = strings(0, 1);
pipe.runSorting();
R = pipe.Results;
if R.Status(1) ~= "dry run"; disp(R); end
check(R.Status(1) == "dry run" && endsWith(R.Output(1), "settings.json") && isfile(R.Output(1)) ...
    && contains(R.Message(1), "settings.json"), 'dry run writes settings.json (runKilosort)');
check(~any(contains(logs, "[artifacts]")) && ~isfile(d1.BinFile), 'a sorting dry run detects no artifacts and writes no .bin');
st = readJsonFile(R.Output(1));
ks = EphysPipelineConfig.ks4Settings(cfg.Sorting);
check(all(isfield(st, setdiff(fieldnames(ks), 'shank_spacing'))) && ~isfield(st, 'shank_spacing'), ...
    'settings.json carries the config''s Kilosort4 settings (shank_spacing 0 is not one, so it is left out)');
cfg.Sorting.DryRun = false; cfg.Sorting.Enabled = false;

fprintf('\n== 6. spikes step ==\n');
cfg.Spikes.Filter = false; cfg.Spikes.ThresholdMethod = "absolute"; cfg.Spikes.Threshold = 2000;
cfg.Spikes.ArtifactMode = "reject";   % the checks below take the events out of the periods by hand; the default "erase" is test_EphysDataset's
cfgC = cfg;                          % coincident spikes on (the default): checked below
cfg.Spikes.Coincidence = "none";
pipe.Config = cfg;
pipe.reset();
pipe.runSpikeDetection();
R = pipe.Results;
check(R.Status(1) == "done" && isfile(R.Output(1)) && endsWith(R.Output(1), "M1_260101_120000_spikes.mat"), 'spikes file written under OutputRoot/<Name>');
M = load(R.Output(1));
iv = pipe.artifactIntervalsFor(d1);
[tsRef, ~, ~] = d1.detectSpikes(Filter=false, ThresholdMethod="absolute", Threshold=2000);
tsRef = cellfun(@(t) t(~any(t >= iv(:, 1).' & t <= iv(:, 2).', 2)), tsRef, 'UniformOutput', false);
check(isequal(M.detected.ts, tsRef), 'detected times equal detectSpikes with the artifact periods removed');
check(isequal(sort(fieldnames(M)), {'conversion'; 'detected'}), 'the spikes file holds the detections only (no units, no behavior)');
uRef = d1.readSortedUnits(Groups=["good" "mua"]);
check(uRef.label(1) == "su000_M1_260101T1200" && uRef.datasetKey(1) == "mouse1/M1_260101_120000" ...
    && uRef.subject(1) == "M1", 'sorted units carry the label and the project-relative dataset key');
pipe.reset();
pipe.runSpikeDetection();
check(pipe.Results.Status(1) == "skipped" && contains(pipe.Results.Message(1), "exists"), 'existing output is skipped without Overwrite');

fprintf('\n== 6a. up to date or stale; OverwriteStale ==\n');
check(contains(pipe.Results.Message(1), "up to date") && pipe.plan(Steps="spikes").Status(1) == "exists: up to date" ...
    && ~isempty(d1.Processing.spikes.options_hash) && startsWith(d1.Processing.spikes.options_hash, "cfg-"), ...
    'the output was made with these options: "exists: up to date", the record holds the config''s hash');
cfgT = cfg; cfgT.Spikes.Threshold = 2500;
pipe.Config = cfgT;
Tst = pipe.plan(Steps="spikes");
check(Tst.Status(1) == "exists: stale (options changed)" && contains(Tst.Note(1), "OverwriteStale"), ...
    'a changed option makes the output stale in the plan');
pipe.reset();
pipe.runSpikeDetection();
check(pipe.Results.Status(1) == "skipped" && contains(pipe.Results.Message(1), "stale"), 'a stale output is kept without Overwrite and OverwriteStale');
cfgT.Spikes.OverwriteStale = true;
pipe.Config = cfgT;
check(pipe.plan(Steps="spikes").Status(1) == "exists: overwrite (stale)", 'with OverwriteStale the plan says it is written again');
pipe.reset();
pipe.runSpikeDetection();
check(pipe.Results.Status(1) == "done" && pipe.plan(Steps="spikes").Status(1) == "exists: up to date" ...
    && pipe.outputState("spikes", d1) == "current", 'OverwriteStale writes the stale output again; it is then up to date');
pipe.reset();
pipe.runSpikeDetection();
check(pipe.Results.Status(1) == "skipped" && contains(pipe.Results.Message(1), "up to date"), 'OverwriteStale leaves an up to date output alone');
cfgT2 = cfgT; cfgT2.Reference.Mode = "car";
pipe.Config = cfgT2;
check(pipe.outputState("spikes", d1) == "stale", 'the reference counts: another one makes the output stale');
pipe.Config = cfgT;
dSave = d1.ManualArtifacts;
d1.ManualArtifacts = [0.003 0.004];
check(pipe.outputState("spikes", d1) == "stale", 'the dataset''s own artifact periods count too');
d1.ManualArtifacts = dSave;
check(pipe.outputState("spikes", d1) == "current", 'put back, it is up to date again');
recSave = d1.Processing.spikes;
d1.Processing.spikes.options_hash = "0123456789abcdef";   % a hash a script''s writer made of its own options
check(pipe.outputState("spikes", d1) == "unknown" && pipe.plan(Steps="spikes").Status(1) == "exists: skip", ...
    'a record without a pipeline hash cannot be compared: kept, "exists: skip"');
d1.Processing.spikes = [];
check(pipe.outputState("spikes", d1) == "unknown", 'no record: unknown');
d1.Processing.spikes = recSave;
pipe.Config = cfg;
cfgSK = cfg; cfgSK.Sorting.SkipExisting = true;
pipe.Config = cfgSK;
recSort = d1.Processing.sorting;
d1.Processing.sorting = struct('results_dir', string(phyDir), 'created', "2026-10-31 00:00:00", 'run_id', "", ...
    'options', struct(), 'options_hash', pipe.stepHash("sorting", d1));
Tsk = pipe.plan(Steps="sorting");
check(Tsk.Status(1) == "exists: skip (SkipExisting)" && endsWith(Tsk.Note(1), "; up to date"), ...
    'a sort made with these options: skipped, the note says up to date');
cfgSK2 = cfgSK; cfgSK2.Sorting.KS4ExtraJSON = '{"nblocks": 3}';
pipe.Config = cfgSK2;
Tsk = pipe.plan(Steps="sorting");
check(Tsk.Status(1) == "exists: skip (SkipExisting)" && contains(Tsk.Note(1), "stale: sorted with other options"), ...
    'other Kilosort4 settings: still skipped (a re-sort is never automatic), the note says stale');
d1.Processing.sorting = recSort;
pipe.Config = cfg;

fprintf('\n== 6b. a dataset another session works on ==\n');
lkFile = RunLock.file(d1, "run");
lk = struct('kind', "run", 'host', "OTHERHOST", 'pid', 4242, 'user', "someone", 'what', "pipeline run 'other'", 'run_id', "r1", ...
    'started', "2026-10-31 08:00:00", 'heartbeat', "2026-10-31 08:00:00", ...
    'heartbeat_epoch', posixtime(datetime('now', 'TimeZone', 'UTC')), 'status_file', "");
writeJsonFile(lkFile, lk);
[held, info] = RunLock.heldElsewhere(d1);
check(held && info.host == "OTHERHOST" && contains(RunLock.describe(info), "in use by another session (OTHERHOST, since 2026-10-31 08:00:00)"), ...
    'a fresh lock of another host is held elsewhere');
Tl = pipe.plan(Steps=["spikes" "signals"]);
check(all(Tl.Status == "skip: in use by another session") && all(contains(Tl.Note, "OTHERHOST")), ...
    'plan: the steps that write skip a dataset in use by another session');
cfgL = cfg; cfgL.Spikes.Overwrite = true;
pipe.Config = cfgL; pipe.reset();
nBefore = numel(dir(fullfile(d1.outputFolder(), '*_spikes.mat')));
pipe.runSpikeDetection();
check(pipe.Results.Status(1) == "skipped" && contains(pipe.Results.Message(1), "in use by another session") ...
    && numel(dir(fullfile(d1.outputFolder(), '*_spikes.mat'))) == nBefore, 'runSpikeDetection skips it, even with Overwrite');
check(strcmp(errorId(@() RunLock.acquire(d1, "run", "mine")), 'RunLock:Held'), 'a second session cannot take the lock');
lk.heartbeat_epoch = lk.heartbeat_epoch - 3600;   % silent for an hour: stale
writeJsonFile(lkFile, lk);
check(~RunLock.heldElsewhere(d1) && pipe.plan(Steps="spikes").Status(1) ~= "skip: in use by another session", 'a stale lock is ignored');
mine = RunLock.acquire(d1, "run", "mine");
check(mine.host == string(getenv('COMPUTERNAME')) && ~RunLock.heldElsewhere(d1) && RunLock.read(d1, "run").pid == feature('getpid'), ...
    'a stale lock is replaced; the lock of this process is never held elsewhere');
RunLock.release(d1, "run");
check(~isfile(lkFile), 'release deletes the lock');
lk.heartbeat_epoch = posixtime(datetime('now', 'TimeZone', 'UTC'));
writeJsonFile(lkFile, lk);
RunLock.release(d1, "run");
check(isfile(lkFile), 'release leaves the lock of another process');
delete(lkFile);
cfgR2 = cfg; cfgR2.Spikes.Overwrite = true;
cfgR2.Sorting.Enabled = false; cfgR2.Signals.Enabled = false; cfgR2.Export.Enabled = false;   % the run below is spikes alone
pipe.Config = cfgR2; pipe.reset();
nLogs = numel(logs);
pipe.run(Steps="spikes", DryRun=true);
check(~isfile(lkFile), 'a dry run takes no lock');
pipe.reset();
seen = false;
pipe.ProgressFcn = @(e) lockSeen(e);
    function lockSeen(~)
        seen = seen || isfile(lkFile);
    end
pipe.run(Steps="spikes");
pipe.ProgressFcn = [];
check(seen && ~isfile(lkFile) && isempty(pipe.LockedDatasets), 'run() holds the dataset''s lock while it runs and gives it up at the end');
writeJsonFile(lkFile, lk);
pipe.reset();
pipe.run(Steps="spikes");
Rl = pipe.Results;
check(Rl.Status(Rl.Step == "spikes") == "skipped" && contains(Rl.Message(Rl.Step == "spikes"), "in use by another session") ...
    && any(contains(logs(nLogs+1:end), "[lock]")) && isfile(lkFile), ...
    'run() logs a dataset another session holds and skips its writing steps; its lock stays');
delete(lkFile);
pipe.Config = cfg; pipe.reset();
cfgX = cfg; cfgX.Spikes.Channels = "list"; cfgX.Spikes.ChannelList = "2"; cfgX.Spikes.Overwrite = true;
pipe.Config = cfgX; pipe.reset(); pipe.runSpikeDetection();
M2 = load(pipe.Results.Output(1));
check(isequal(M2.detected.channels, 2), 'channel list');
cfgP = cfg; cfgP.Parallel.Enabled = true; cfgP.Spikes.Overwrite = true;
pipe.Config = cfgP; pipe.reset(); logs = strings(0, 1); pipe.runSpikeDetection();
M3 = load(pipe.Results.Output(1));
check(pipe.Results.Status(1) == "done" && M3.detected.detection.options.UseParallel && isequal(M3.detected.ts, tsRef) ...
    && any(contains(logs, "parallel")), 'Parallel.Enabled reaches spikesToMat (one chunk: serial) with the same result');
cfgC.Spikes.Overwrite = true;
pipe.Config = cfgC; pipe.reset(); pipe.runSpikeDetection();
MC = load(pipe.Results.Output(1));
Lp = d1.channelLayout(ProbeFile=pipe.probeFor(d1));
% "reject" drops the periods' events before the copies are found (RejectIntervals), as the step does
[tsC, ~, infoC] = d1.detectSpikes(Filter=false, ThresholdMethod="absolute", Threshold=2000, ...
    Coincidence="remove", SitePositions=[Lp.x; Lp.y].', RejectIntervals=iv);
check(pipe.Results.Status(1) == "done" && isequal(MC.detected.ts, tsC) && MC.detected.info.coincidence.mode == "remove" ...
    && MC.detected.detection.coincidence.probeFile == pipe.probeFor(d1) ...
    && contains(pipe.Results.Message(1), sprintf("%d coincident cop", sum(infoC.coincidence.nCopies))), ...
    'Spikes.Coincidence (on by default) removes the copies on the dataset''s probe, as detectSpikes does, and the result counts them');
pipe.Config = cfg;

fprintf('\n== 6c. plan over many datasets asks one listing of the output root ==\n');
proj8 = fullfile(root, 'proj8');
for q = 1:9
    fq = fullfile(proj8, sprintf('N%d_260101_1200%02d', q, q));
    mkdir(fq);
    writeSyntheticRHD(fullfile(fq, 'rec.rhd'), ampRaw(:, 1:spb), digRaw(1:spb), Fs, spb);
end
cfg8 = EphysPipelineConfig();
cfg8.Project.Root = proj8;
cfg8.Project.OutputRoot = fullfile(root, 'out8');
cfg8.Spikes.Enabled = true;
p8 = EphysPipeline(cfg8);
ds8 = p8.selected();
T0 = p8.plan(Steps="spikes");
made = [2 5];
for q = made
    out8 = p8.outputPathFor("spikes", ds8(q));
    mkdir(fileparts(out8));
    writelines("x", out8);
end
T1 = p8.plan(Steps="spikes");
check(numel(ds8) == 9 && all(T0.Status == "ready") && all(T1.Status(made) == "exists: skip") ...
    && all(T1.Status(setdiff(1:9, made)) == "ready"), ...
    'nine datasets: the existing outputs are found from one listing of the output root, the others are ready');

fprintf('\n== 7. export step (hand-made extract) ==\n');
extract = pipe.outputPathFor("signals", d1);
src = d1.readData();
Sx.Y = struct('LFP', single(src.amplifier(1:256, :)), 'MUA', single([]), 'SPIKE', single([]));
Sx.events = src.events;
Sx.info = struct('LFP', struct('Fs', Fs), 'labels', d1.ChannelNames, 'origFs', Fs); %#ok<STRNU>
save(extract, '-struct', 'Sx');
cfgY = cfg; cfgY.Spikes.Overwrite = true;                 % restore the full-channel spikes file
pipe.Config = cfgY; pipe.reset(); pipe.runSpikeDetection();
py = nwbPython();
cfg.Export.NWB.PythonExe = py;   % "" = the Sorting step's Python, which is not there: the row records the error
pipe.Config = cfg;
pipe.reset();
pipe.runExport();
R = pipe.Results;
nwbOut = pipe.outputPathFor("export:nwb", d1);
check(height(R) == 1 && R.Step == "export:nwb" && R.Output == nwbOut && endsWith(nwbOut, "M1_260101_120000.nwb"), ...
    'one row per format and dataset, writing <Name>.nwb');
if py ~= ""
    check(R.Status == "done" && isfile(nwbOut) && contains(R.Message, "2 unit(s)") && d1.outputs().has("nwb"), ...
        'the NWB file is written from the extract, with the sorted units, and DatasetOutputs finds it');
else
    check(R.Status == "error" && contains(R.Message, "nwb_export.py") && ~isfile(nwbOut) ...
        && isempty(dir(fullfile(d1.outputFolder(), '~*.nwbstage'))), ...
        'without a Python that has pynwb the row records the error, and nothing is left behind');
    fprintf('  (no Python with pynwb and nwbinspector: set NWB_PYTHON to write the file)\n');
end
madeOut = ~isfile(nwbOut);
if madeOut; writeJsonFile(nwbOut, struct()); end   % stands in for the file
pipe.reset(); pipe.runExport();
check(all(pipe.Results.Status == "skipped") && contains(pipe.Results.Message(1), "exists"), 'existing exports are skipped');
if madeOut; delete(nwbOut); end
cfgF = cfg; cfgF.Signals.MUA = true; cfgF.Signals.Enabled = false;   % an MUA file that was never written
pipe.Config = cfgF;
TF = pipe.plan(Steps="export");
cfgF.Export.Signals = "LFP";
pipe.Config = cfgF;
TF2 = pipe.plan(Steps="export");
check(all(TF.Status == "no extract file") && ~any(TF2.Status == "no extract file") ...
    && isequal(pipe.exportExtractFiles(d1), extract), ...
    'with Export.Signals (separate files) an export needs only the extract files of those signals');
pipe.Config = cfg;


fprintf('\n== 8. run(), dry run and cancel ==\n');
cfg.Sorting.Enabled = false; cfg.Signals.Enabled = false; cfg.Export.Overwrite = true; cfg.Spikes.Overwrite = true;
cfg.Behavior.PairTrials = true; cfg.Behavior.Overwrite = true;
pipe.Config = cfg;
before = fileState([string(d1.Folder) string(d1.outputFolder())]);
R = pipe.run(DryRun=true);
check(all(R.Status(R.Step == "spikes") == "dry run") && all(R.Status(startsWith(R.Step, "export")) == "dry run"), ...
    'run(DryRun=true) executes no writing step');
check(all(R.Status(ismember(R.Step, ["behavior" "behavior:pairing" "behavior:file" "artifacts"])) == "dry run") ...
    && isequal(fileState([string(d1.Folder) string(d1.outputFolder())]), before), ...
    'the behavior and artifacts steps of a dry run write nothing either (no manifest, cache or behavior file)');
cfg.Behavior.Overwrite = false;
pipe.Config = cfg;
R = pipe.run(Steps=["export" "spikes"]);
check(isequal(unique(R.Step, 'stable'), ["spikes"; "export:nwb"]) && all(R.Status(R.Step == "spikes") == "done"), ...
    'run(Steps=...) runs the given steps in canonical order');
check(strcmp(errorId(@() pipe.run(Steps="nope")), 'EphysPipeline:BadStep'), 'unknown step name errors');
evts = struct('step', {}, 'dataset', {}, 'index', {}, 'count', {}, 'done', {}, 'total', {}, 'message', {});
    function recordEvent(evt)
        evts(end+1) = evt;
    end
cfgE = cfg; cfgE.Artifacts.CacheIntervals = false;   % so Spikes has to detect the artifacts itself
pipe.Config = cfgE;
pipe.ProgressFcn = @recordEvent;
pipe.run(Steps=["probe" "spikes" "export"]);
names = [evts.step];
starts = evts([evts.index] == 0);
check(isequal([starts.step], ["probe" "spikes" "export"]) && all([starts.dataset] == "") ...
    && all([starts.message] == "starting"), 'run() announces each step as it starts (dataset "", index 0)');
[~, pos] = ismember(names, EphysPipelineConfig.StepNames);
check(all(pos > 0) && issorted(pos) && any(names == "spikes" & startsWith([evts.message], "artifact intervals, detecting")) ...
    && any(names == "export" & [evts.message] == "nwb: exporting"), ...
    'every event names its own step: the detection Spikes needs reports as spikes, the NWB file as export');
frac = arrayfun(@(e) (max(e.index, 1) - 1 + e.done / e.total) / e.count, evts);
grows = true;
for s = reshape(unique(names), 1, [])
    grows = grows && all(diff(frac(names == s)) >= 0);
end
check(grows && (py == "" || frac(find(names == "export", 1, 'last')) == 1), ...
    'each step''s fraction only grows, reaching 1 as export ends (once the file is written)');
evts = evts([]); logs = strings(0, 1);
pipe.run(Steps=["artifacts" "spikes"]);
names = [evts.step];
check(any(names == "artifacts" & startsWith([evts.message], "detecting")) ...
    && ~any(names == "spikes" & startsWith([evts.message], "artifact intervals, detecting")) ...
    && any(contains(logs, "detected earlier in this run")), ...
    'with CacheIntervals off, Spikes reuses the detection the artifacts step made in the same run');
pipe.ProgressFcn = @(evt) cancelOnProbe(evt, pipe);
    function cancelOnProbe(evt, p)
        if evt.step == "probe" && evt.index > 0; p.cancel(); end
    end
R = pipe.run(Steps=["probe" "artifacts"]);
check(all(R.Status(R.Step == "probe") ~= "canceled") && isequal(R.Status(R.Step == "artifacts"), "canceled"), ...
    'a cancel between steps is recorded by the next step, which does not announce itself');
pipe.ProgressFcn = [];
pipe.Config = cfg;
delete(pipe.outputPathFor("spikes", d1));
pipe.ProgressFcn = @(evt) cancelOnDetect(evt, pipe);
    function cancelOnDetect(evt, p)
        if evt.step == "spikes" && evt.done > 0 && ~p.CancelRequested
            p.cancel();
        end
    end
R = pipe.run(Steps="spikes");
check(any(R.Status == "canceled") && ~isfile(pipe.outputPathFor("spikes", d1)) ...
    && isempty(dir(fullfile(outRoot, 'M1_260101_120000', '~*.partial.mat'))), 'cancel stops the run and leaves no partial file');
check(any(contains(logs, "canceled")), 'the log records the cancellation');
pipe.ProgressFcn = [];

fprintf('\n== 9. signals step (needs the Signal Processing Toolbox) ==\n');
if license('test', 'Signal_Toolbox')
    cfg.Signals.Enabled = true; cfg.Signals.Overwrite = true; cfg.Signals.LFP_Fs = 1000;
    pipe.Config = cfg;
    pipe.reset();
    pipe.runSignals();
    R = pipe.Results;
    Mx = load(R.Output(1));
    % Signals.BlankArtifacts (default): the manual period and the detection, as Sorting takes them
    ivS = pipe.artifactIntervalsForStep(d1, cfg.Artifacts.ApplyToSignals, @(varargin) []);
    so = EphysPipelineConfig.signalOptions(cfg.Signals);
    so.artifactIntervals = ivS;
    ref = d1.toMat(File=fullfile(root, 'direct_extract.mat'), SignalOptions=so);
    Mr = load(ref.file);
    check(R.Status(1) == "done" && isequal(Mx.Y, Mr.Y) && isequal(Mx.events, Mr.events) && ~isfield(Mx, 'behavior'), ...
        'runSignals equals a direct toMat call with the dataset''s artifact periods (no behavior variable)');
    check(size(ivS, 1) > 1 && any(ivS(:, 1) <= 0.001 & ivS(:, 2) >= 0.002) && isequal(Mx.info.artifacts.intervals, ivS) ...
        && Mx.info.artifacts.nSamples > 0, ...
        'the manual period (merged with any detection it touches) and the automatic detection are erased and recorded in info.artifacts');
    check(contains(R.Message(1), sprintf("%d artifact period(s) erased", size(ivS, 1))), ...
        'the result row says how many periods were erased');
    cfgNo = cfg; cfgNo.Signals.BlankArtifacts = false;
    pipe.Config = cfgNo; pipe.reset(); pipe.runSignals();
    Mn = load(pipe.Results.Output(1));
    Mp = load(d1.toMat(File=fullfile(root, 'plain_extract.mat'), SignalOptions=EphysPipelineConfig.signalOptions(cfg.Signals)).file);
    check(isequal(Mn.Y, Mp.Y) && isempty(Mn.info.artifacts.intervals) && ~isequal(Mn.Y.LFP, Mx.Y.LFP), ...
        'Signals.BlankArtifacts off: the recording as it is, no periods recorded');
    cfgMan = cfg; cfgMan.Artifacts.ApplyToSignals = false;
    pipe.Config = cfgMan; pipe.reset(); pipe.runSignals();
    Mman = load(pipe.Results.Output(1));
    check(isequal(Mman.info.artifacts.intervals, d1.ManualArtifacts), ...
        'Artifacts.ApplyToSignals off: the manual periods only');
    check(Mx.info.reference.mode == "none", 'Reference.Mode "none": the signals are not referenced');
    cfgRef = cfg; cfgRef.Reference.Mode = "car";
    refState = {d1.ReferenceExclude, d1.ReferenceExcludeSource};
    d1.ReferenceExclude = []; d1.ReferenceExcludeSource = "manual";
    logs = strings(0, 1);
    ws = warning('off', 'EphysDataset:prepareReference:FewChannels');
    pipe.Config = cfgRef; pipe.reset(); pipe.runSignals();
    Mref0 = load(pipe.Results.Output(1));
    check(pipe.Results.Status(1) == "done" && Mref0.info.reference.mode == "none" && Mref0.info.LFP.reference == "none", ...
        'Reference.Mode "car" with Signals.LFP_Reference off (the default): the LFP is taken as recorded');
    cfgRef.Signals.LFP_Reference = true;
    logs = strings(0, 1);
    pipe.Config = cfgRef; pipe.reset(); pipe.runSignals();
    warning(ws);
    Mref = load(pipe.Results.Output(1));
    check(pipe.Results.Status(1) == "done" && Mref.info.reference.mode == "car" && Mref.info.LFP.reference == "car" ...
        && isequal(Mref.info.reference.channels, 1:numAmp) ...
        && any(contains(logs, "common CAR reference over 4 channel(s), subtracted from LFP")), ...
        'Signals.LFP_Reference on: the Signals step references the LFP too, and logs it');
    [d1.ReferenceExclude, d1.ReferenceExcludeSource] = refState{:};
    pipe.Config = cfg;
    cfgM = cfg; cfgM.Signals.MUA = true;
    pipe.Config = cfgM; pipe.reset(); pipe.runSignals();
    R = pipe.Results;
    files = pipe.outputPathFor("signals", d1);
    check(height(R) == 2 && all(R.Status == "done") && isequal(R.Output.', files) ...
        && endsWith(files(1), "M1_260101_120000_extract_LFP.mat") && endsWith(files(2), "M1_260101_120000_extract_MUA.mat"), ...
        'SeparateFiles writes one file (and one result row) per signal type');
    Ml = load(files(1)); Mm = load(files(2));
    check(~isempty(Ml.Y.LFP) && isempty(Ml.Y.MUA) && ~isfield(Ml.info, 'MUA') ...
        && ~isempty(Mm.Y.MUA) && isempty(Mm.Y.LFP) && ~isfield(Mm.info, 'LFP') && isfield(Mm, 'events'), ...
        'each per-type file holds only its signal, plus events');
    check(isequal(Ml.info.artifacts.intervals, ivS) && isequal(Mm.info.artifacts.intervals, ivS), ...
        'every per-type file records the artifact periods (LFP and MUA alike)');
    nw = d1.exportNWB(StageOnly=true, Units=false);
    A = readNPZ(fullfile(nw.stage, "stage.npz"));
    sL = readNPY(fullfile(nw.stage, "signal_LFP.npy"));
    sM = readNPY(fullfile(nw.stage, "signal_MUA.npy"));
    rmdir(nw.stage, 's');
    check(isequal(sort(nw.signals), ["LFP" "MUA"]) && size(sL, 2) == size(Ml.Y.LFP, 1) && size(sM, 2) == size(Mm.Y.MUA, 1), ...
        'the NWB export finds and merges the per-type files');
    check(isequal(A.invalid_times, ivS), 'and carries the periods the Signals step erased');
    % Per-signal Overwrite: LFP_Overwrite alone replaces the LFP file and keeps the MUA one
    check(all([cfgM.Signals.LFP_Overwrite cfgM.Signals.MUA_Overwrite cfgM.Signals.SPIKE_Overwrite cfgM.Signals.AUX_Overwrite]), ...
        'the legacy cfg.Signals.Overwrite = true set every signal''s Overwrite');
    cfgP = cfgM;
    cfgP.Signals.LFP_Overwrite = true; cfgP.Signals.MUA_Overwrite = false;
    cfgP.Signals.SPIKE_Overwrite = false; cfgP.Signals.AUX_Overwrite = false;
    keptMark = true; %#ok<NASGU>   % a variable only the old files hold
    save(files(1), 'keptMark', '-append'); save(files(2), 'keptMark', '-append');
    hasMark = @(f) ismember('keptMark', who('-file', f));
    pipe.Config = cfgP;
    Tp = pipe.plan(Steps="signals");
    check(isequal(Tp.Output.', files) && Tp.Status(1) == "exists: overwrite" && Tp.Status(2) == "exists: up to date", ...
        'plan: the LFP file is overwritten, the MUA file up to date and kept (the Overwrite switches are not hashed)');
    pipe.reset(); pipe.runSignals();
    R = pipe.Results;
    Mp = load(files(1));
    check(height(R) == 2 && any(R.Status == "done" & R.Output == files(1)) && any(R.Status == "skipped" & R.Output == files(2)) ...
        && ~hasMark(files(1)) && hasMark(files(2)) && isequal(Mp.Y.LFP, Ml.Y.LFP), ...
        'run: only the LFP file is written again (the same data), the MUA file is kept and has a skipped row');
    Tp2 = pipe.plan(Steps="signals");
    check(isequal(string(d1.Processing.signals.files), files(1)) && Tp2.Status(2) == "exists: up to date", ...
        'the record lists the file written and stays current while the kept file was current');
    cfgS = cfgP; cfgS.Signals.LFP_Fs = 500;   % other options: the MUA file is stale now
    pipe.Config = cfgS; pipe.reset(); pipe.runSignals();
    cfgK = cfgS; cfgK.Signals.LFP_Overwrite = false;
    pipe.Config = cfgK;
    Tk = pipe.plan(Steps="signals");
    check(any(pipe.Results.Status == "done" & pipe.Results.Output == files(1)) && hasMark(files(2)) ...
        && all(Tk.Status == "exists: stale (options changed)"), ...
        'a stale file kept beside a rewritten one keeps the record stale: no file reads as up to date');
    cfgK.Signals.OverwriteStale = true;
    pipe.Config = cfgK; pipe.reset(); pipe.runSignals();
    check(all(pipe.Results.Status == "done") && ~hasMark(files(2)), 'OverwriteStale then writes the kept file again');
    cfgA = cfgM; cfgA.Signals.AUX = true;
    pipe.Config = cfgA; pipe.reset(); pipe.runSignals();
    filesA = pipe.outputPathFor("signals", d1);
    cfgA.Signals.LFP_Overwrite = false; cfgA.Signals.MUA_Overwrite = false; cfgA.Signals.AUX_Overwrite = false;
    pipe.Config = cfgA;
    Ta = pipe.plan(Steps="signals");
    if isfile(filesA(3))
        check(Ta.Status(3) == "exists: up to date", 'a recorded AUX file is kept like the others');
    else
        check(Ta.Status(3) == "skip: no aux inputs recorded" && all(Ta.Status(1:2) == "exists: up to date"), ...
            'a recording without aux inputs: its missing _AUX file does not make the step run again');
        pipe.reset(); pipe.runSignals();
        check(all(pipe.Results.Status == "skipped"), 'and the run skips the dataset');
    end
    cfgO = cfgM; cfgO.Signals.SeparateFiles = false;
    pipe.Config = cfgO; pipe.reset(); pipe.runSignals();
    Mo = load(pipe.Results.Output(1));
    check(height(pipe.Results) == 1 && isequal(Mo.Y.LFP, Ml.Y.LFP) && isequal(Mo.Y.MUA, Mm.Y.MUA), ...
        'SeparateFiles=false writes one combined file with the same data');
    % The CSD: its own file and Overwrite, stale like the others, found by
    % DatasetOutputs; a dataset whose probe gives it no column says so in the plan.
    if exist('csdEstimator', 'file') == 2
        cfgC = cfgM; cfgC.Signals.CSD = true; cfgC.Signals.CSD_Method = "standard";
        cfgC.Signals.LFP_Overwrite = false; cfgC.Signals.MUA_Overwrite = false; cfgC.Signals.CSD_Overwrite = false;
        cfgC.Signals.SPIKE_Overwrite = false; cfgC.Signals.AUX_Overwrite = false;
        pipe.Config = cfgC;
        filesC = pipe.outputPathFor("signals", d1);
        Tc = pipe.plan(Steps="signals");
        check(numel(filesC) == 3 && isequal(filesC(1:2), files) && endsWith(filesC(3), "M1_260101_120000_extract_CSD.mat") ...
            && Tc.Status(3) == "ready" && all(Tc.Status(1:2) == "exists: stale (options changed)"), ...
            'CSD ticked: a third file, <Name><Suffix>_CSD.mat, ready; the files there are stale (the record is of one combined file)');
        cfgC.Signals.OverwriteStale = true;
        pipe.Config = cfgC; pipe.reset(); logs = strings(0, 1); pipe.runSignals();
        R = pipe.Results;
        Mc = load(filesC(3));
        check(height(R) == 3 && all(R.Status == "done") && ~isempty(Mc.Y.CSD) && isempty(Mc.Y.LFP) ...
            && isfield(Mc.info, 'CSD') && ~isfield(Mc.info, 'LFP') && size(Mc.Y.CSD, 2) == numel(Mc.info.CSD.labels) ...
            && Mc.info.CSD.Fs == 1000 && Mc.info.CSD.nSamples == size(Mc.Y.CSD, 1) && isfield(Mc, 'events') ...
            && isfield(Mc, 'conversion') && any(contains(logs, "CSD (standard)")), ...
            'runSignals writes the CSD file: Y.CSD and info.CSD (its potentials'' rate, the estimator), the events, the log says so');
        Ml2 = load(filesC(1));
        check(isequal(Ml2.Y.LFP, Ml.Y.LFP) && ~isfield(Ml2.info, 'CSD') && isempty(Ml2.Y.CSD), ...
            'the LFP file beside it is as without the CSD (its Y.CSD empty)');
        ps = d1.Processing.signals;
        check(any(string(ps.types) == "CSD") && isfield(ps, 'csd') && ps.csd.method == "standard" && ps.csd.fs == 1000 ...
            && ps.csd.reference == "none" && iscell(ps.csd.columns) && numel(ps.csd.columns) == 1 ...
            && ps.csd.columns{1}.channels == "1-4" && ~contains(string(jsonencode(ps)), """W""") && ps.csd.bad_channels == "" ...
            && ps.csd_hash == EphysPipeline.configHash(cfgC, "signals:csd", d1), ...
            'Processing.signals.csd: how the CSD was made, compact (method, rate, reference, each column''s channels, none left out), no W; csd_hash its own hash');
        out = pipe.outputsFor(d1);
        Sc = out.load("CSD");
        check(out.has("CSD") && out.signalFile("CSD") == filesC(3) && isequal(Sc.Y.CSD, Mc.Y.CSD) ...
            && isequal(fieldnames(Sc.Y), {'CSD'}) && isequal(out.CSD.Y.CSD, Mc.Y.CSD) && isfield(Sc.info, 'CSD'), ...
            'DatasetOutputs: has, signalFile, load and the CSD property find the CSD file, trimmed to it');
        cfgC.Signals.OverwriteStale = false;
        pipe.Config = cfgC;
        check(all(pipe.plan(Steps="signals").Status == "exists: up to date"), 'then every file, the CSD''s too, is up to date');
        save(filesC(1), 'keptMark', '-append'); save(filesC(3), 'keptMark', '-append');
        cfgC2 = cfgC; cfgC2.Signals.CSD_Overwrite = true;
        pipe.Config = cfgC2;
        Tc2 = pipe.plan(Steps="signals");
        pipe.reset(); pipe.runSignals();
        check(Tc2.Status(3) == "exists: overwrite" && all(Tc2.Status(1:2) == "exists: up to date") ...
            && ~hasMark(filesC(3)) && hasMark(filesC(1)) && any(pipe.Results.Status == "done" & pipe.Results.Output == filesC(3)) ...
            && any(pipe.Results.Status == "skipped" & pipe.Results.Output == filesC(1)), ...
            'CSD_Overwrite alone replaces the CSD file and keeps the others');
        cfgC3 = cfgC; cfgC3.Signals.CSD_Method = "delta";
        pipe.Config = cfgC3;
        Tc3 = pipe.plan(Steps="signals");
        cfgC4 = cfgC; cfgC4.Signals.CSD_KR = 0.5; cfgC4.Signals.CSD_StepUm = 10;
        pipe.Config = cfgC4;
        check(Tc3.Status(3) == "exists: stale (options changed)" && all(Tc3.Status(1:2) == "exists: up to date") ...
            && all(pipe.plan(Steps="signals").Status == "exists: up to date"), ...
            ['a CSD option changed: the CSD file is stale, the others not; one the estimator does not use (kCSD''s ' ...
             'with iCSD, the step on the "sites" grid): up to date']);
        % no probe: mouse2 has none, and no default probe
        cfgN2 = cfgC; cfgN2.Project.Datasets = "mouse2/M1_260101_120030";
        p2c = EphysPipeline(cfgN2, Project=pipe.Project);
        Tn = p2c.plan(Steps="signals");
        check(height(Tn) == 3 && Tn.Status(3) == "skip: no probe column for CSD" && contains(Tn.Note(3), "no probe") ...
            && all(Tn.Status(1:2) == "ready"), ...
            'a dataset without a probe: its CSD row says so before the run; its other files are ready');
        cfgN3 = cfgN2; cfgN3.Signals.LFP = false; cfgN3.Signals.MUA = false;
        p2c.Config = cfgN3; p2c.reset(); p2c.runSignals();
        fN3 = p2c.outputPathFor("signals", p2c.selected());
        cfgN4 = cfgN2; cfgN4.Signals.SeparateFiles = false;
        p2c.Config = cfgN4;
        Tn4 = p2c.plan(Steps="signals");
        check(height(p2c.Results) == 1 && p2c.Results.Status(1) == "skipped" && contains(p2c.Results.Message(1), "no CSD") ...
            && isscalar(fN3) && endsWith(fN3, "_CSD.mat") && ~isfile(fN3) && Tn4.Status(1) == "ready" ...
            && contains(Tn4.Note(1), "the CSD is left out"), ...
            'the CSD alone: the run skips the dataset, no file; one combined file: ready, its note says the CSD is left out');
        check(isequal(EphysDataset.recordedSignalFiles([filesC(1), string(fullfile(root, 'none_extract_CSD.mat'))]), filesC(1)), ...
            'a _CSD file never written is no missing extract (recordedSignalFiles, the Export step)');
        pipe.Config = cfgM;
        % one combined file holds the CSD too
        cfgCo = cfgC; cfgCo.Signals.SeparateFiles = false; cfgCo.Signals.LFP_Overwrite = true;
        pipe.Config = cfgCo; pipe.reset(); pipe.runSignals();
        Mco = load(pipe.Results.Output(1));
        check(height(pipe.Results) == 1 && isequal(Mco.Y.CSD, Mc.Y.CSD) && isequal(Mco.Y.LFP, Ml.Y.LFP) ...
            && isfield(Mco.info, 'CSD') && isfield(Mco.info, 'MUA'), ...
            'SeparateFiles=false: the one file holds the CSD too, the same data');
    else
        fprintf('  (CSD: skipped, no csdEstimator)\n');
    end
    pipe.Config = cfg;
    cfgQ = cfg; cfgQ.Signals.ExcludeHandling = "drop";
    d1.ExcludeChannels = 2;
    pipe.Config = cfgQ; pipe.reset(); pipe.runSignals();
    Mq = load(pipe.Results.Output(1));
    check(size(Mq.Y.LFP, 2) == numAmp - 1, 'ExcludeHandling="drop" removes manifest exclusions');
    cfgI = cfg; cfgI.Signals.ExcludeHandling = "interpolate"; cfgI.Probe.DefaultProbeFile = probeFile;
    own = d1.ProbeFile;
    d1.ProbeFile = "";
    pipe.Config = cfgI; pipe.reset(); pipe.runSignals();
    Mi = load(pipe.Results.Output(1));
    d1.ProbeFile = own;
    check(pipe.Results.Status(1) == "done" && isequal(Mi.info.badChannels.channels, 2) ...
        && isequal(Mi.info.badChannels.method, "geometry"), ...
        'an interpolated exclusion of a dataset without a probe is placed on the default probe');
    d1.ExcludeChannels = [];
else
    fprintf('  (skipped: no Signal Processing Toolbox)\n');
end

fprintf('\n== 9a. the CSD''s file on its own: its staleness, a CSD that cannot be made or fails ==\n');
if license('test', 'Signal_Toolbox') && exist('csdEstimator', 'file') == 2
    % One recording (8 channels, aux inputs) on one shank of 8 sites, the default probe.
    projC = fullfile(root, 'projCSD');
    makeSyntheticRecording(fullfile(projC, 'SYN-03_260103_100000'), Subject="SYN-03", Fs=20000, NumChannels=8, ...
        NumTrials=4, FileSeconds=10, SortedOutput=false, WriteManifest=false, Artifacts=false);
    probeC = fullfile(root, 'probeCSD.json');
    makeSyntheticProbe(8, SitesPerShank=8, File=probeC);
    cC = EphysPipelineConfig();
    cC.Name = "csd files"; cC.Project.Root = projC; cC.Project.OutputRoot = fullfile(root, 'outCSD');
    cC.Probe.DefaultProbeFile = probeC; cC.Artifacts.Enabled = false;
    cC.Signals.Enabled = true; cC.Signals.MUA = true; cC.Signals.AUX = true;
    pS = EphysPipeline(cC);
    pS.LogFcn = @(m) appendLog(m);
    pS.runSignals();
    dC = pS.selected();
    T0 = pS.plan(Steps="signals");
    check(height(T0) == 3 && all(pS.Results.Status == "done") && all(T0.Status == "exists: up to date"), ...
        'fixture: the LFP, MUA and AUX files, up to date');
    % Ticking the CSD stales none of them; the CSD file is up to date once written.
    cC1 = cC; cC1.Signals.CSD = true;
    pS.Config = cC1;
    T1 = pS.plan(Steps="signals");
    fC = pS.outputPathFor("signals", dC);
    check(numel(fC) == 4 && endsWith(fC(4), "_CSD.mat") && all(T1.Status(1:3) == "exists: up to date") && T1.Status(4) == "ready", ...
        'CSD ticked on a project whose files are up to date: they stay up to date; the CSD file is ready');
    logs = strings(0, 1);
    pS.reset(); pS.runSignals();
    T1b = pS.plan(Steps="signals");
    check(isfile(fC(4)) && sum(pS.Results.Status == "done") == 1 && any(pS.Results.Status == "done" & pS.Results.Output == fC(4)) ...
        && all(T1b.Status == "exists: up to date"), ...
        'the run writes the CSD file alone; right after it every file, the CSD''s too, is up to date');
    check(~any(contains(logs, "no aux")), ...
        'no "no aux inputs recorded" line when only the CSD file is written (the recording has aux inputs)');
    % A setting only the CSD uses stales only the CSD file.
    mark = true; %#ok<NASGU> a variable only the files as they are now hold
    for f = fC; save(f, 'mark', '-append'); end
    marked = @() arrayfun(@(f) ismember('mark', who('-file', f)), fC);
    cC2 = cC1; cC2.Signals.CSD_SmoothMm = 0.05;
    pS.Config = cC2;
    T2 = pS.plan(Steps="signals");
    check(all(T2.Status(1:3) == "exists: up to date") && T2.Status(4) == "exists: stale (options changed)", ...
        'a setting only the CSD uses changed: only the CSD file is stale');
    cC2.Signals.CSD_Overwrite = true;
    pS.Config = cC2; pS.reset(); pS.runSignals();
    cC2.Signals.CSD_Overwrite = false;
    pS.Config = cC2;
    T2b = pS.plan(Steps="signals");
    check(isequal(marked(), [true true true false]) && all(T2b.Status == "exists: up to date"), ...
        'CSD_Overwrite writes the CSD file alone; then every file is up to date');
    cC3 = cC2; cC3.Signals.BlankArtifacts = false;
    pS.Config = cC3;
    check(all(pS.plan(Steps="signals").Status == "exists: stale (options changed)"), ...
        'a setting every signal shares stales every file, the CSD''s too');
    % A CSD that would fail costs the LFP nothing; one written and failing is its own error row.
    cC4 = cC2; cC4.Signals.CSD_Method = "delta"; cC4.Signals.ExcludeHandling = "drop"; cC4.Signals.LFP_Overwrite = true;
    dC.ExcludeChannels = 4;   % a gap in the column, which the delta iCSD cannot take
    pS.Config = cC4; pS.reset(); pS.runSignals();
    R = pS.Results;
    check(~any(R.Status == "error") && any(R.Status == "done" & R.Output == fC(1)) && isequal(marked(), [false true true false]), ...
        'only the LFP file to write: the CSD is not derived, its failure cannot stop the LFP');
    cC4.Signals.CSD_Overwrite = true;
    pS.Config = cC4; pS.reset(); pS.runSignals();
    R = pS.Results;
    rowC = R(R.Output == fC(4), :);
    check(any(R.Status == "done" & R.Output == fC(1)) && height(rowC) == 1 && rowC.Status == "error" ...
        && contains(rowC.Message, "not equally spaced"), ...
        'the CSD written and failing: its row is the estimator''s error, its message intact; the LFP file is written');
    % A rerun that can no longer make the CSD (2 of 8 channels kept): the old file is kept, never up to date.
    dC.ExcludeChannels = 1:6;
    cC5 = cC2; cC5.Signals.ExcludeHandling = "drop"; cC5.Signals.OverwriteStale = true; cC5.Signals.CSD_Overwrite = true;
    pS.Config = cC5;
    S0 = dir(fC(4));
    T5 = pS.plan(Steps="signals");
    check(T5.Status(4) == "skip: no probe column for CSD" && contains(T5.Note(4), "kept") ...
        && all(T5.Status(1:3) == "exists: overwrite (stale)"), ...
        'the plan: no column from the kept channels, the CSD file there kept and said so (not "overwrite")');
    pS.reset(); pS.runSignals();
    R = pS.Results;
    rowC = R(R.Output == fC(4), :);
    S1 = dir(fC(4));
    cC5.Signals.OverwriteStale = false; cC5.Signals.CSD_Overwrite = false;
    pS.Config = cC5;
    T5b = pS.plan(Steps="signals");
    check(S1.datenum == S0.datenum && S1.bytes == S0.bytes && height(rowC) == 1 && rowC.Status == "skipped" ...
        && contains(rowC.Message, "no CSD") && T5b.Status(4) == "skip: no probe column for CSD" ...
        && all(T5b.Status(1:3) == "exists: up to date"), ...
        'the run keeps the old CSD file (not deleted, not rewritten) with a row that says why; it never reads up to date');
    % The CSD alone, from 2 kept channels: the plan and the run agree; nothing derived, the record kept.
    movefile(fC(4), fC(4) + ".bak");
    cC6 = cC5; cC6.Signals.LFP = false; cC6.Signals.MUA = false; cC6.Signals.AUX = false;
    pS.Config = cC6;
    filesBefore = string(dC.Processing.signals.files);
    T6 = pS.plan(Steps="signals");
    pS.reset(); pS.runSignals();
    R6 = pS.Results;
    check(height(T6) == 1 && T6.Status == "skip: no probe column for CSD" && height(R6) == 1 && R6.Status == "skipped" ...
        && contains(R6.Message, "no CSD") && ~isfile(fC(4)) && isequal(string(dC.Processing.signals.files), filesBefore), ...
        'the CSD alone from 2 kept channels: plan and run say "no CSD" alike, nothing written, the record of the files there kept');
    movefile(fC(4) + ".bak", fC(4));
    dC.ExcludeChannels = [];
    % One combined file: up to date once written, stale when its CSD part is.
    cC7 = cC2; cC7.Signals.SeparateFiles = false; cC7.Signals.LFP_Overwrite = true;
    pS.Config = cC7; pS.reset(); pS.runSignals();
    cC7.Signals.LFP_Overwrite = false;
    pS.Config = cC7;
    T7a = pS.plan(Steps="signals");
    cC7b = cC7; cC7b.Signals.CSD_SmoothMm = 0.2;
    pS.Config = cC7b;
    T7b = pS.plan(Steps="signals");
    check(T7a.Status == "exists: up to date" && T7b.Status == "exists: stale (options changed)", ...
        'one combined file: up to date once written; stale when its CSD part is');
else
    fprintf('  (skipped: no Signal Processing Toolbox or no csdEstimator)\n');
end

fprintf('\n== 10. Kilosort4 runs already queued or going; a cancel after the hand-off ==\n');
cfgK = cfg; cfgK.Sorting.Enabled = true; cfgK.Sorting.Execution = "background"; cfgK.Sorting.DryRun = false;
cfgK.Artifacts.ApplyToSorting = false;   % the manual periods only: no detection needed
pipe.Config = cfgK;
pipe.reset();
handed = struct('d', {}, 'res', {});
pipe.QueueFcn = @queueAndCancel;
    function queueAndCancel(d, res)
        handed(end+1) = struct('d', d, 'res', res);
        pipe.cancel();   % right after the hand-off: the run is queued and stays so
    end
ws = warning('off', 'EphysDataset:toBin:Clipping');   % full-range random samples
id = errorId(@() pipe.runSorting());
warning(ws);
R = pipe.Results;
check(strcmp(id, 'EphysPipeline:Canceled') && height(R) == 1 && R.Status(1) == "queued" && isscalar(handed), ...
    'a cancel after the run was handed to the queue keeps its "queued" row (no "canceled before launch")');
res = handed(1).res;
binTime = dir(d1.BinFile).datenum;
pipe.QueueFcn = [];
pipe.PriorRuns = EphysPipeline.sortRun(d1.Name, res, Queued=true);
writelines('{"state": "done"}', res.statusFile);   % a stale status of an earlier run: the run is still queued
Tk = pipe.plan(Steps="sorting");
pipe.reset();
pipe.runSorting();
R = pipe.Results;
check(R.Status(1) == "skipped" && contains(R.Message(1), "already queued") && Tk.Status(1) == "skip: Kilosort4 queued" ...
    && dir(d1.BinFile).datenum == binTime && pipe.PriorRuns.queued && isnat(pipe.PriorRuns.started), ...
    'a dataset with a queued Kilosort4 run is skipped (plan and step) and its .bin left alone');
delete(res.statusFile);
pipe.PriorRuns = EphysPipeline.sortRun(d1.Name, res);   % started, no status yet: running
pipe.reset();
pipe.runSorting();
check(pipe.Results.Status(1) == "skipped" && contains(pipe.Results.Message(1), "already running") ...
    && dir(d1.BinFile).datenum == binTime, 'a dataset whose Kilosort4 run is still going is skipped');
writelines('{"state": "done"}', res.statusFile);
Tk = pipe.plan(Steps="sorting");
check(~startsWith(Tk.Status(1), "skip:"), 'a finished run no longer holds the dataset back');
pipe.PriorRuns = EphysPipeline.emptyRuns();
pipe.Config = cfg;

fprintf('\n== 10a. Kilosort4 sorts the recording with the artifact periods erased ==\n');
cfgB = cfgK;
cfgB.Artifacts.Threshold = 6300; cfgB.Artifacts.MergeGapMs = 0; cfgB.Artifacts.PadMs = 0;   % a few % of the full-range noise, not most of it
cfgB.Artifacts.ApplyToSorting = true;
pipe.QueueFcn = @(d, res) [];   % write each run's .bin and files, start none
[binDir, binName] = fileparts(d1.BinFile);
binMeta = fullfile(binDir, binName + ".json");   % toBin's sidecar: the periods it erased
blanked = @(iv) nnz(d1.manualArtifactMask(d1.NumSamples, 0, d1.Fs, iv));
ws = warning('off', 'EphysDataset:toBin:Clipping');
pipe.Config = cfgB; pipe.reset();
pipe.runSorting();
ivAll = pipe.artifactIntervalsFor(d1);
ivManual = d1.artifactIntervals(IncludeAuto=false);
meta = readJsonFile(binMeta);
erased = reshape(meta.manual_artifacts, [], 2);
check(pipe.Results.Status(1) == "queued" && size(ivAll, 1) > size(ivManual, 1) ...
    && isequal(size(erased), size(ivAll)) && max(abs(erased - ivAll), [], 'all') < 1e-9 ...
    && meta.n_manual_blanked == blanked(ivAll) && meta.n_manual_blanked > blanked(ivManual), ...
    'the Sorting step writes the .bin with the manual and the automatic artifact periods erased');
cfgB.Artifacts.ApplyToSorting = false;
pipe.Config = cfgB; pipe.reset();
pipe.runSorting();
meta = readJsonFile(binMeta);
erased = reshape(meta.manual_artifacts, [], 2);
check(pipe.Results.Status(1) == "queued" && isequal(size(erased), size(ivManual)) ...
    && max(abs(erased - ivManual), [], 'all') < 1e-9 && meta.n_manual_blanked == blanked(ivManual), ...
    'with ApplyToSorting off the .bin has the manual periods erased only');
warning(ws);
pipe.QueueFcn = [];
pipe.Config = cfg;

fprintf('\n== 10b. Sorting.BinDir: the .bin is written to a folder of its own ==\n');
delete(fullfile(binDir, binName + ".bin"), fullfile(binDir, binName + ".json"));   % 10a's, in the output folder
cfgD = cfgB; cfgD.Artifacts.ApplyToSorting = false;
cfgD.Sorting.BinDir = fullfile(root, 'binsOnly');
pipe.QueueFcn = @(d, res) [];   % write the .bin and the run files, start nothing
pipe.Config = cfgD; pipe.reset();
ws = warning('off', 'EphysDataset:toBin:Clipping');
pipe.runSorting();
warning(ws);
pipe.QueueFcn = [];
settingsD = readJsonFile(fullfile(d1.kilosortDir(), 'settings.json'));
check(pipe.Results.Status(1) == "queued" && isfile(fullfile(cfgD.Sorting.BinDir, binName + ".bin")) ...
    && isfile(fullfile(cfgD.Sorting.BinDir, binName + ".json")) ...
    && ~isfile(fullfile(binDir, binName + ".bin")) && ~isfile(fullfile(binDir, binName + ".json")), ...
    'the Sorting step writes the .bin and its sidecar in Sorting.BinDir, none in the output folder');
check(string(strrep(settingsD.filename, '/', filesep)) == string(fullfile(cfgD.Sorting.BinDir, binName + ".bin")) ...
    && isfile(fullfile(d1.kilosortDir(), 'settings.json')) && startsWith(d1.kilosortDir(), outRoot), ...
    'Kilosort4 is pointed at that .bin, and its own folder is still under the output root');
pipe.Config = cfg;

fprintf('\n== 11. two recordings with the same name under one output root ==\n');
projS = fullfile(root, 'projS');
g1 = fullfile(projS, 'm1', 'rec'); g2 = fullfile(projS, 'm2', 'rec'); gc = fullfile(projS, 'calibration');
for g = string({g1, g2, gc})
    mkdir(g);
    writeSyntheticRHD(fullfile(g, 'a.rhd'), ampRaw, digRaw, Fs, spb);
end
cfgR = EphysPipelineConfig();
cfgR.Project.Root = projS; cfgR.Project.OutputRoot = fullfile(root, 'outS');
cfgR.Project.Selection = "list"; cfgR.Project.Datasets = "m2/rec";
cfgR.Signals.Enabled = true;
pR = EphysPipeline(cfgR);
pR.LogFcn = [];
TR = pR.plan();
check(all(startsWith(TR.Status(TR.Step ~= "probe"), "error: output folder shared with m1/rec")) ...
    && strcmp(errorId(@() pR.run()), 'EphysPipeline:PlanInvalid'), ...
    'a dataset whose output folder another discovered dataset maps to is refused, also when that one is not selected');
cfgR.Project.Datasets = "m1/rec";
pR.Config = cfgR;
TR = pR.plan();
check(startsWith(TR.Status(TR.Step == "signals"), "error: output folder shared with m2/rec"), '... either way round');
cfgR.Project.OutputRoot = "";
pR.Config = cfgR;
TR = pR.plan();
check(~any(startsWith(TR.Status, ["error" "duplicate"])), 'without an output root each recording keeps its outputs in its own folder');
cfgR.Sorting.Enabled = true; cfgR.Sorting.PythonExe = "C:\envs\ks\python.exe";
pR.Config = cfgR;
TR = pR.plan();
check(~any(startsWith(TR.Status(TR.Step == "sorting"), "error")), 'each recording writes its own .bin next to it');
cfgR.Sorting.BinDir = fullfile(root, 'sharedBins');
pR.Config = cfgR;
TR = pR.plan();
check(all(startsWith(TR.Status(TR.Step == "sorting"), "error: .bin shared with m2/rec")) ...
    && contains(TR.Note(TR.Step == "sorting"), "sharedBins") && ~any(startsWith(TR.Status(TR.Step ~= "sorting"), "error")), ...
    'one Sorting.BinDir for both: the sorting row of a same-named recording is refused, the other steps are not');
cfgR.Sorting.Enabled = false; cfgR.Sorting.BinDir = "";
pR.Config = cfgR;
cfgR.Signals.OutputDir = fullfile(root, 'sharedSignals');
pR.Config = cfgR;
TR = pR.plan();
check(TR.Status(TR.Step == "signals") == "duplicate output" && contains(TR.Note(TR.Step == "signals"), "m2/rec"), ...
    'one file name in a shared Signals.OutputDir: a duplicate output, the other dataset unselected');
cfgR.Signals.OutputDir = "";
cfgR.Project.OutputRoot = fullfile(root, 'outS');
pR.Config = cfgR;
PR = pR.Project;
e1 = PR.Datasets(PR.findByKey("m1/rec"));
e2 = PR.Datasets(PR.findByKey("m2/rec"));
foreignFile = string(fullfile(e1.outputFolder(), 'rec_extract_LFP.mat'));
mkdir(e1.outputFolder());
X = struct('Y', struct('LFP', single(1)), 'info', struct('LFP', struct('Fs', 1000)), ...
    'conversion', struct('dataset', "rec", 'sourceFolder', e1.Folder));
save(foreignFile, '-struct', 'X');
o1 = e1.outputs(); o2 = e2.outputs();
Tc = planLocalCleanup(e2, Remove="signals");
check(o1.has("LFP") && ~o2.has("LFP") && any(o2.Foreign == foreignFile) ...
    && Tc.Action(Tc.File == foreignFile) == "keep", ...
    'm2/rec neither loads nor cleans up the extract whose provenance names m1/rec (the same output folder)');
% An unsorted dataset whose name cannot label units: its export leaves the units out.
cfgR.Project.Datasets = "calibration";
cfgR.Export.Enabled = true; cfgR.Export.Formats = "nwb"; cfgR.Export.IncludeUnits = true;
pR.Config = cfgR;
TR = pR.plan(Steps=["signals" "export"]);
isExport = startsWith(TR.Step, "export:");
check(nnz(isExport) == 1 && all(TR.Status(isExport) == "ready") && all(contains(TR.Note(isExport), "left out")), ...
    'no unit identity error for an export that leaves the units out');

fprintf('\n== 12. associations offline, an unreadable manifest, manifest parsing ==\n');
projO = fullfile(root, 'projO');
h1 = fullfile(projO, 'M3_260103_090000'); mkdir(h1);
writeSyntheticRHD(fullfile(h1, 'a.rhd'), ampRaw, digRaw, Fs, spb);
usb = fullfile(root, 'usb');            % a disk that is not connected
curated = string(fullfile(usb, 'curated'));
offProbe = string(fullfile(usb, 'probe.json'));
offBeh = string(fullfile(usb, 'beh.mat'));
eo = EphysDataset(h1);
eo.SortingDir = curated; eo.ProbeFile = offProbe; eo.BehaviorFile = offBeh;
eo.writeManifest();
makePhyFixture(fullfile(h1, 'kilosort4'), Fs, ChannelMap=[0 1 2 3]);   % an uncurated sort next to the recording
cfgO = EphysPipelineConfig(); cfgO.Project.Root = projO;
cfgO.Spikes.Enabled = true; cfgO.Signals.Enabled = true;
cfgO.Export.Enabled = true; cfgO.Export.Formats = "nwb";   % IncludeUnits: reads the sorted units
cfgO.Sorting.Enabled = true; cfgO.Sorting.PythonExe = "C:\envs\ks\python.exe"; cfgO.Sorting.Execution = "blocking";
cfgO.Sorting.SkipExisting = true;
pO = EphysPipeline(cfgO);               % the scan applies the manifest and writes it again
pO.LogFcn = [];
eo = pO.selected();
mo = readJsonFile(eo.manifestFile());
check(eo.SortingDir == curated && eo.ProbeFile == offProbe && eo.BehaviorFile == offBeh ...
    && string(mo.sorting.source) == "manual" && string(mo.sorting.results_dir) == curated && ~mo.sorting.exists ...
    && string(mo.probe.file) == offProbe && ~mo.probe.exists && string(mo.behavior.file) == offBeh, ...
    'a scan while the associations are offline keeps them, in the dataset and in the rewritten manifest');
check(mo.kilosort.has_results && string(mo.kilosort.results_dir) == string(eo.kilosortDir()), ...
    'the manifest''s kilosort block describes the run in kilosortDir');
TO = pO.plan();
check(TO.Status(TO.Step == "export:nwb") == "error: sorting folder missing" && contains(TO.Note(TO.Step == "export:nwb"), curated) ...
    && TO.Status(TO.Step == "spikes") == "ready" ...
    && TO.Status(TO.Step == "probe") == "probe file missing" && TO.Status(TO.Step == "sorting") == "probe file missing", ...
    'plan names the missing folder and probe instead of using the kilosort4 sort next to the recording');
oo = eo.outputs();
check(oo.SortingDir == curated && ~oo.has("sorting") && strcmp(errorId(@() oo.Units), 'DatasetOutputs:Missing'), ...
    'DatasetOutputs keeps the hand-picked folder too: no fallback to the uncurated sort');
makePhyFixture(curated, Fs, ChannelMap=[0 1 2 3]);   % the disk is back
writeJsonFile(offProbe, struct('chanMap', 0:numAmp-1, 'xc', zeros(1, numAmp), 'yc', (0:numAmp-1) * 20, ...
    'kcoords', zeros(1, numAmp), 'n_chan', numAmp));
TO = pO.plan();
check(eo.hasKilosortResults() && TO.Status(TO.Step == "export:nwb") == "ready" ...
    && TO.Status(TO.Step == "sorting") == "exists: skip (SkipExisting)", 'with the disk back the association works again');
% Kilosort4 4.x writes its own cluster_group.tsv (a copy of cluster_KSLabel.tsv) on every run.
fid = fopen(fullfile(h1, 'kilosort4', 'cluster_group.tsv'), 'w');
fprintf(fid, 'cluster_id\tKSLabel\n0\tmua\n1\tgood\n2\tgood\n');
fclose(fid);
eo.SortingDir = "";
sAuto = eo.sortingStruct();
eo.SortingDir = curated;
sCur = eo.sortingStruct();
check(~sAuto.curated && sAuto.num_units == 3 && sCur.curated && EphysDataset.phyCurated(curated) ...
    && ~EphysDataset.phyCurated(fullfile(h1, 'kilosort4')), ...
    'curated means phy''s cluster_group.tsv (header "group"), not the copy Kilosort4 writes');
% phyStatus: what phy did in a sort folder (the Sorting tab's phy lamp).
ks = fullfile(h1, 'kilosort4');
pNone = EphysDataset.phyStatus(ks);
pCur = EphysDataset.phyStatus(curated);
check(pNone.state == "none" && ~pNone.modified && isnat(pNone.saved) ...
    && pCur.state == "saved" && pCur.modified && ~isnat(pCur.saved) && isequal(pCur.labels, ["good" "mua" "noise"]) ...
    && isequal(pCur.counts, [1 1 1]) && isnan(pCur.created) && isnan(pCur.clusters), ...
    'phyStatus: a fresh Kilosort4 sort shows no phy; phy''s cluster_group.tsv is a save with its labels counted');
phyDir2 = fullfile(root, 'phystate');
copyfile(ks, phyDir2);
fclose(fopen(fullfile(phyDir2, 'phy.log'), 'w'));
pOpen = EphysDataset.phyStatus(phyDir2);
fid = fopen(fullfile(phyDir2, 'cluster_info.tsv'), 'w');
fprintf(fid, 'cluster_id\tAmplitude\tKSLabel\n0\t1\tmua\n1\t2\tgood\n2\t3\tgood\n');
fclose(fid);
pSame = EphysDataset.phyStatus(phyDir2);
fid = fopen(fullfile(phyDir2, 'cluster_info.tsv'), 'w');
fprintf(fid, 'cluster_id\tAmplitude\tKSLabel\n2\t3\tgood\n3\t1\t\n4\t2\t\n');   % 0 and 1 merged, then split in two
fclose(fid);
fid = fopen(fullfile(phyDir2, 'cluster_group.tsv'), 'w');
fprintf(fid, 'cluster_id\tgroup\n2\tnoise\n3\tgood\n4\tgood\n');
fclose(fid);
pMod = EphysDataset.phyStatus(phyDir2);
check(pOpen.state == "opened" && ~pOpen.modified ...
    && pSame.state == "saved" && ~pSame.modified && pSame.created == 0 && pSame.clusters == 3 ...
    && pMod.modified && pMod.created == 2 && pMod.clusters == 3 ...
    && isequal(pMod.labels, ["good" "noise"]) && isequal(pMod.counts, [2 1]), ...
    'phyStatus: phy.log alone is opened; cluster_info.tsv alone a save with no change; ids past templates.npy''s rows are merges / splits');
% A manifest this code cannot read is neither applied nor replaced.
mf = eo.manifestFile();
for bad = ["{""schema"": ""intan-dataset-manifest/9"", ""probe"": {""file"": ""x""}}", "{not json"]
    writelines(bad, mf);
    txt0 = fileread(mf);
    ws = warning();
    warning('off', 'EphysDataset:applyManifest:Schema');
    warning('off', 'EphysDataset:applyManifest:Unreadable');
    warning('off', 'EphysDataset:writeManifest:Kept');
    rep = pO.Project.refresh();
    wrote = eo.writeManifest();
    warning(ws);
    check(strcmp(fileread(mf), txt0) && ~rep.Manifest(1) && contains(rep.Message(1), "manifest not read") && ~wrote, ...
        "a manifest " + ternaryText(startsWith(bad, "{not"), "that is not JSON", "of an unknown schema") + ...
        " is left as it is by a scan and by a later write");
end
% Channel lists in a manifest are parsed, never evaluated.
marker = fullfile(tempdir, "manifestEvalProbe" + string(datetime('now', 'Format', 'yyyyMMddHHmmssSSS')));
writeJsonFile(mf, struct('schema', "intan-dataset-manifest/2", 'exclude_channels', "mkdir('" + marker + "')", ...
    'reference_exclude', struct('channels', "1:3 5-6", 'source', "manual")));
eo.applyManifest();
evaluated = isfolder(marker);
if evaluated; rmdir(marker); end
check(~evaluated && isempty(eo.ExcludeChannels) && isequal(eo.ReferenceExclude, [1 2 3 5 6]), ...
    'manifest channel lists are parsed, never evaluated');
check(isequal(EphysDataset.parseChannelList("[1:4 9]"), [1 2 3 4 9]) ...
    && isequal(EphysDataset.parseChannelList("1, 3, 5 - 8"), [1 3 5 6 7 8]) ...
    && isequal(EphysDataset.parseChannelList("1:2:9"), [1 3 5 7 9]) && isempty(EphysDataset.parseChannelList("1, x")) ...
    && isempty(EphysDataset.parseChannelList("")) && isequal(EphysDataset.formatChannelList([1 3 5 6 7 8]), "1,3,5-8"), ...
    'channel lists: numbers, a-b / a:b ranges, steps and brackets; anything else gives no channels');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysPipeline:Failures', '%d checks failed.', nFail);
end
end


function S = fileState(folders)
%fileState  Every file under FOLDERS with its size and modification time, sorted.
S = strings(0, 1);
for f = unique(folders)
    D = dir(fullfile(f, '**', '*'));
    for k = find(~[D.isdir])
        S(end+1, 1) = sprintf("%s|%d|%.10f", fullfile(D(k).folder, D(k).name), D(k).bytes, D(k).datenum); %#ok<AGROW>
    end
end
S = sort(S);
end


function py = nwbPython()
%nwbPython  A Python with pynwb and nwbinspector: NWB_PYTHON, else pyenv's ("" for none).
py = "";
cands = string(getenv('NWB_PYTHON'));
try
    pe = pyenv;
    cands(end+1) = string(pe.Executable);
catch
end
for c = cands(cands ~= "")
    if ~isfile(c); continue; end
    [st, ~] = system(sprintf('"%s" -c "import pynwb, nwbinspector"', c));
    if st == 0; py = c; return; end
end
end


function t = ternaryText(cond, a, b)
if cond; t = string(a); else; t = string(b); end
end
