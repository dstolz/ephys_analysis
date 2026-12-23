function test_EphysPipelineScript()
%test_EphysPipelineScript  Verification suite for the script generator.
%   Generates the compact and the standalone script for a config over a
%   synthetic project (spike detection enabled, the NWB export too when a
%   Python has pynwb and nwbinspector, sorting as a dry run), checks both
%   with checkcode, runs each into its own output root and requires the
%   spikes file, the NWB file and settings.json to match between the two.
%   Then runs both on copies of one synthetic recording with its Epsych2
%   session (behavior step pairing and approving the trials) and requires
%   the same pairing and behavior file. Also checks that disabled steps are
%   commented out in the compact script, that it stops on run()'s checks, that
%   the standalone script never uses the EphysPipeline runner, that
%   literal(v) round-trips through eval, and that ICA denoising is written
%   into the script only while it is on (its stepOptions then hash as the
%   pipeline does). The CSD likewise: nothing of it while it is off; on,
%   the script carries its settings (never kCSD's machine settings), hashes
%   as the pipeline does and writes the same _CSD file as the runner.
%
%   Usage:  test_EphysPipelineScript

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('PipeScript_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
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

fprintf('\n== 1. literal round trips ==\n');
vals = {"a", "q""uote", ["a" "b"], string.empty(1,0), 3, [1 2 3], Inf, -Inf, NaN, [], true, false, ...
    [-0.5 1.5], struct('x', 1, 'y', "s", 'z', [1 2]), struct('n', struct('m', Inf)), {1, "a"}};
ok = true;
for k = 1:numel(vals)
    v = vals{k};
    txt = EphysPipelineScript.literal(v);
    w = eval(char(txt));
    if ~isequaln(w, v) || ~strcmp(class(w), class(v))
        ok = false;
        fprintf(2, '    literal #%d: %s -> class %s\n', k, txt, class(w));
    end
end
check(ok, 'eval(literal(v)) reproduces every value and class');
L = EphysPipelineScript.structLiteral("s", struct('a', 1, 'b', struct('c', "x")));
check(numel(L) == 4 && L(1) == "s = struct();" && L(3) == "s.b = struct();" && L(4) == "s.b.c = ""x"";", ...
    'structLiteral emits nested assignments');

% ---- fixtures ---------------------------------------------------------------
rng(3);
Fs = 30000; numAmp = 4; spb = 128; nSamp = 4 * spb;
ampRaw = uint16(randi([0 65535], numAmp, nSamp));
digRaw = zeros(1, nSamp); digRaw(50:70) = 1;
proj = fullfile(root, 'proj');
f1 = fullfile(proj, 'A1_260101_120000'); mkdir(f1);
writeSyntheticRHD(fullfile(f1, 'A1_260101_120000.rhd'), ampRaw, digRaw, Fs, spb);
probeFile = fullfile(root, 'probe.json');
writeJsonFile(probeFile, struct('chanMap', 0:numAmp-1, 'xc', zeros(1, numAmp), 'yc', (0:numAmp-1) * 20, ...
    'kcoords', zeros(1, numAmp), 'n_chan', numAmp));
phyDir = fullfile(root, 'phy');
makePhyFixture(phyDir, Fs, ChannelMap=[0 1 2 3], SettingsJson=true);
d = EphysDataset(f1);
d.SortingDir = phyDir;
d.ProbeFile = probeFile;
d.writeManifest();

cfg = EphysPipelineConfig();
cfg.Name = "script test";
cfg.Description = "generated-script equivalence";
cfg.Project.Root = proj;
cfg.Sorting.Enabled = true; cfg.Sorting.PythonExe = "C:\envs\ks\python.exe"; cfg.Sorting.DryRun = true;
cfg.Sorting.Execution = "blocking"; cfg.Sorting.KS4.nblocks = 2; cfg.Sorting.KS4ExtraJSON = "{""x_centers"": 2}";
cfg.Sorting.SkipExisting = false;   % the dataset has a sorted output (phyDir), and the dry run writes settings.json all the same
cfg.Spikes.Enabled = true; cfg.Spikes.Filter = false;
cfg.Spikes.ThresholdMethod = "absolute"; cfg.Spikes.Threshold = 2000;
py = nwbPython();   % the NWB export runs only with a Python that has pynwb and nwbinspector
cfg.Export.Enabled = py ~= ""; cfg.Export.Formats = "nwb"; cfg.Export.NWB.PythonExe = py;
cfg.Artifacts.Enabled = false;
% signals off: an extract is written by hand into each output root instead
cfg.Signals.Enabled = false;

outA = fullfile(root, 'outA'); outB = fullfile(root, 'outB');
src = d.readData();
Sx.Y = struct('LFP', single(src.amplifier(1:256, :)), 'MUA', single([]), 'SPIKE', single([]));
Sx.events = src.events;
Sx.info = struct('LFP', struct('Fs', Fs), 'labels', d.ChannelNames, 'origFs', Fs); %#ok<STRNU>
for o = [string(outA) string(outB)]
    mkdir(fullfile(o, 'A1_260101_120000'));
    save(fullfile(o, 'A1_260101_120000', 'A1_260101_120000_extract_LFP.mat'), '-struct', 'Sx');   % Signals.SeparateFiles (default)
end

fprintf('\n== 2. generate ==\n');
cfgA = cfg; cfgA.Project.OutputRoot = outA;
cfgB = cfg; cfgB.Project.OutputRoot = outB;
cfgFile = fullfile(root, 'pipeline.json');
cfgA = cfgA.save(cfgFile);
compactFile = fullfile(root, 'scripts', 'run_compact.m');
standaloneFile = fullfile(root, 'scripts', 'run_standalone.m');
txtC = EphysPipelineScript.compact(cfgA, File=compactFile);
txtS = EphysPipelineScript.standalone(cfgB, File=standaloneFile);
check(isfile(compactFile) && isfile(standaloneFile), 'both scripts written');
check(contains(txtC, "EphysPipelineConfig.load(") && contains(txtC, "pipe.runSpikeDetection();   % spikes") ...
    && contains(txtC, "% pipe.runSignals();   % signals (disabled") && contains(txtC, "% pipe.checkBehavior();") ...
    && contains(txtC, "% pipe.runAnalysis();   % analysis (disabled"), ...
    'compact script loads the config and comments out disabled steps');
check(contains(txtC, "planned = pipe.checkRun();") && ~contains(txtC, "disp(pipe.plan())") ...
    && strfind(txtC, "pipe.checkRun()") < strfind(txtC, "pipe.checkProbes()"), ...
    'compact script makes run()''s checks before the first step');
check(~contains(txtS, "EphysPipeline(") && ~contains(txtS, "EphysPipelineConfig.load(") && ~contains(txtS, "pipe."), ...
    'standalone script never uses the runner or a config file');
cfgPr = cfgB; cfgPr.Probe.RuleSubjects = ["su04*" "su05"]; cfgPr.Probe.RuleProbes = ["a.json" "b.json"];
check(~contains(EphysPipelineScript.standalone(cfgPr), "assignProbeRules"), 'the script ignores probe rules without AutoAssign');
cfgPr.Probe.AutoAssign = true;
txtPr = EphysPipelineScript.standalone(cfgPr);
check(contains(txtPr, 'ruleSubjects = ["su04*" "su05"];') && contains(txtPr, 'ruleProbes   = ["a.json" "b.json"];') ...
    && contains(txtPr, "EphysPipeline.assignProbeRules(P.Datasets(idx), ruleSubjects, ruleProbes)"), ...
    'standalone script assigns the probe rules before the probe check');
cfgTg = cfgB; cfgTg.Project.NewDatasetTags = ["cohort-3" "pilot"];
check(~contains(EphysPipelineScript.standalone(cfgTg), "NewTags"), 'the script ignores the tags for new datasets without AutoTag');
cfgTg.Project.AutoTag = true;
txtTg = EphysPipelineScript.standalone(cfgTg);
check(contains(txtTg, 'newTags = ["cohort-3" "pilot"];') && contains(txtTg, "P.refresh(Datasets=idx, NewTags=newTags);"), ...
    'standalone script gives the tags for new datasets in its refresh (Project.AutoTag)');
cfgBg = cfgB; cfgBg.Sorting.Execution = "background"; cfgBg.Sorting.DryRun = false; cfgBg.Sorting.MaxConcurrent = 2;
txtBg = EphysPipelineScript.standalone(cfgBg);
check(contains(txtBg, "maxConcurrent = 2;") && contains(txtBg, "launched = [];") ...
    && contains(txtBg, "res = d.runKilosort(ProbeFile=probe, ExtraSettings=ks4, ArtifactIntervals=iv, Launch=false);") ...
    && contains(txtBg, "waitForSortingSlot(launched, maxConcurrent);") && contains(txtBg, "res = d.launchSorting(res, Wait=false);") ...
    && contains(txtBg, "launched = [launched, res];") && ~contains(txtBg, "devices ="), ...
    'standalone script writes each run''s files, waits for a slot (Sorting.MaxConcurrent at a time), then starts it');
check(~contains(txtS, "waitForSortingSlot"), 'blocking / dry-run sorting in the standalone script has no slot wait');
cfgBin = cfgB; cfgBin.Sorting.BinDir = "E:\scratch\bins";
check(~contains(txtS, "d.BinDir") && contains(EphysPipelineScript.standalone(cfgBin), 'd.BinDir = "E:\scratch\bins";'), ...
    'standalone script sets each dataset''s BinDir from Sorting.BinDir, and only when there is one');
cfgNoF = cfgB; cfgNoF.Sorting.BinFilter = false;
cfgLp = cfgB; cfgLp.Sorting.BinLowpassHz = 0;
check(~contains(txtS, "d.BinFilter") && ~contains(txtS, "d.BinLowpassHz") ...
    && contains(EphysPipelineScript.standalone(cfgNoF), "d.BinFilter = false;") ...
    && contains(EphysPipelineScript.standalone(cfgLp), "d.BinLowpassHz = 0;"), ...
    'standalone script sets the .bin filter only where it differs from a dataset''s default (300-6000 Hz)');
cfgGpu = cfgBg; cfgGpu.Sorting.Devices = ["cuda:0" "cuda:1"];
gpuFile = fullfile(root, 'scripts', 'run_gpus.m');
txtGpu = EphysPipelineScript.standalone(cfgGpu, File=gpuFile);
check(contains(txtGpu, "devices = [""cuda:0"" ""cuda:1""];") ...
    && contains(txtGpu, "device = waitForSortingSlot(launched, maxConcurrent, Devices=devices);") ...
    && contains(txtGpu, "res = d.launchSorting(res, Wait=false, Device=device);"), ...
    'standalone script shares Sorting.Devices out among the background runs');
cfgGpuB = cfgGpu; cfgGpuB.Sorting.Execution = "blocking";
txtGpuB = EphysPipelineScript.standalone(cfgGpuB);
check(contains(txtGpuB, "Wait=true, Device=""cuda:0"");") && ~contains(txtGpuB, "waitForSortingSlot"), ...
    'blocking runs in the standalone script go on the first device');
check(contains(txtS, "NamePattern=""{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}""") && contains(txtS, "P.unitIdentities(Among=idx)"), ...
    'standalone script builds the project with the name pattern that labels sorted units');
check(contains(txtS, ", Recursive=true, ReaderOptions=readerOptions);") ...
    && contains(txtS, "readerOptions.OpenEphys.Recordings = ""concatenate"";"), ...
    'standalone script scans the project as Project.Recursive and Acquisition say');
check(contains(txtS, "ks4.nblocks = 2;") && contains(txtS, "ks4.x_centers = 2;") && contains(txtS, "detectOptions.Threshold = 2000;") ...
    && contains(txtS, '"schema": "ephys-pipeline-config"'), 'standalone script carries the parameters and the config JSON as a comment');
check(contains(txtS, "if false   % set to true to run this step"), 'standalone disabled steps are wrapped in if false');
check(contains(txtS, "res = d.runKilosort(ProbeFile=probe, ExtraSettings=ks4, ArtifactIntervals=iv"), ...
    'standalone sorting runs Kilosort4 (runKilosort) with the probe in effect');
check(contains(txtS, "d.TrialConfig = trialConfig;") && contains(txtS, "trialConfig.TrialLine = ""InTrial"";") ...
    && contains(txtS, "if probe == """"; probe = defaultProbe; end") && ~contains(txtS, "d.ProbeFile = defaultProbe"), ...
    'standalone script pushes the trial config and uses the default probe without assigning it');
check(contains(txtS, "parallelOpts.UseParallel = false;") && contains(txtS, "parallelArgs{:}") ...
    && contains(txtS, "detectOptions.UseParallel = false;"), 'standalone script carries the Parallel section into the chunked steps');
check(contains(txtS, "out = fullfile(d.outputFolder(), d.Name + "".nwb"");") && contains(txtS, "o.Extract = extract;") ...
    && contains(txtS, "r = d.exportNWB('File', out, args{:});") && contains(txtS, "if o.ProbeFile == """"; o.ProbeFile = defaultProbe; end") ...
    && contains(txtS, "o.Behavior = fullfile(d.outputFolder(), d.Name + ""_behavior.mat"");") ...
    && contains(txtS, "if d.sortingMissing();") && ~contains(txtS, "load(extract("), ...
    'standalone export writes <Name>.nwb with exportNWB from the extract files, the probe in effect and the behavior file''s trials');
cfgNo0 = cfgB; cfgNo0.Export.Formats = strings(1, 0);
check(contains(EphysPipelineScript.standalone(cfgNo0), "% no export format ticked") ...
    && ~contains(EphysPipelineScript.standalone(cfgNo0), "exportNWB"), 'no export format: the export section writes nothing');
cfgES = cfgB; cfgES.Signals.MUA = true; cfgES.Export.Signals = "LFP";
txtES = EphysPipelineScript.standalone(cfgES);
check(contains(txtES, "extract = EphysDataset.recordedSignalFiles(EphysDataset.signalFiles(fullfile(d.outputFolder(), " + ...
    "d.Name + ""_extract"" + "".mat""), ""LFP""));"), 'standalone export reads the extract files of Export.Signals only');
check(contains(txtS, "if isfield(sigOpts, 'badChannels')") && contains(txtS, "sigOpts.probeFile = d.ProbeFile;") ...
    && contains(txtS, "if sigOpts.probeFile == """"; sigOpts.probeFile = defaultProbe; end"), ...
    'standalone signals place interpolated channels on the probe in effect (its own, else the default)');
cfgNo = cfgB; cfgNo.Signals.BlankArtifacts = false;
cfgMan = cfgB; cfgMan.Artifacts.ApplyToSignals = false;
check(contains(txtS, "sigOpts.artifactIntervals = artifactIntervals(d);") ...
    && contains(EphysPipelineScript.standalone(cfgMan), "sigOpts.artifactIntervals = d.artifactIntervals(IncludeAuto=false);") ...
    && ~contains(EphysPipelineScript.standalone(cfgNo), "sigOpts.artifactIntervals"), ...
    'standalone signals erase the artifact periods (the manual ones only without ApplyToSignals; none without BlankArtifacts)');
cfgRf = cfgB; cfgRf.Reference.Mode = "cmr"; cfgRf.Reference.BadHigh = 2.5;
txtRf = EphysPipelineScript.standalone(cfgRf);
check(contains(txtS, "artifactConfig.Reference = ""none"";") && contains(txtRf, "artifactConfig.Reference = ""cmr"";") ...
    && contains(txtRf, "artifactConfig.ReferenceBadHigh = 2.5;") && contains(txtRf, """Reference"": {"), ...
    'the Reference section reaches the standalone script''s dataset ArtifactConfig and its config listing');
mC = checkcode(compactFile, '-id');
mS = checkcode(standaloneFile, '-id');
isErr = @(m) arrayfun(@(x) startsWith(x.id, 'SYNER') || contains(x.message, 'Parse error'), m);
check(isempty(mC) || ~any(isErr(mC)), 'compact script has no checkcode errors');
check(isempty(mS) || ~any(isErr(mS)), 'standalone script has no checkcode errors');
if ~isempty(mS) && any(isErr(mS)); disp(mS(isErr(mS))); end
mG = checkcode(gpuFile, '-id');
check(isempty(mG) || ~any(isErr(mG)), 'the standalone script with background runs on two GPUs has no checkcode errors');
% ICA denoising: nothing of it is written while it is off, whatever its
% settings; with it on, the script carries the section, stops where a run
% stops and settles each dataset's model before the steps.
cfgIoff = cfgB; cfgIoff.ICA.Method = "rica"; cfgIoff.ICA.NumComponents = 3; cfgIoff.Signals.LFP_ICA = false;
check(isequal(scriptBody(txtS), scriptBody(EphysPipelineScript.standalone(cfgIoff))) ...
    && ~contains(txtS, "artifactConfig.ICA") && ~contains(txtS, "stepOptions.ICA") && ~contains(txtS, "_ICA = ") ...
    && ~contains(txtS, "prepareICA") && ~contains(txtS, "requireICA"), ...
    'ICA off: the standalone script holds nothing of it but the config listing');
cfgIon = cfgB; cfgIon.ICA.Enabled = true; cfgIon.ICA.Method = "rica";
icaFile = fullfile(root, 'scripts', 'run_ica.m');
txtI = EphysPipelineScript.standalone(cfgIon, File=icaFile);
check(contains(txtI, "artifactConfig.ICA.Enabled = true;") && contains(txtI, "artifactConfig.ICA.Method = ""rica"";") ...
    && contains(txtI, "stepOptions.ICA.Method = ""rica"";") && contains(txtI, "stepOptions.Signals.LFP_ICA = true;") ...
    && contains(txtI, "EphysPipeline.requireICA(d)") && contains(txtI, "d.prepareICA();") ...
    && strfind(txtI, "d.prepareICA();") < strfind(txtI, "%% Probe (preflight)"), ...
    'ICA on: the script carries the section, stops on a dataset a run must not read and settles each model before the steps');
mI = checkcode(icaFile, '-id');
check(isempty(mI) || ~any(isErr(mI)), 'the standalone script with ICA has no checkcode errors');
fallbackLine = "d.DefaultProbeFile = EphysPipeline.fallbackProbe(stepOptions.Probe, d);";
cfgIg = cfgIon; cfgIg.ICA.Groups = "shank";
cfgIt = cfgIon; cfgIt.ICA.TaperUm = 40;
txtIg = EphysPipelineScript.standalone(cfgIg);
check(~contains(txtI, fallbackLine) && contains(txtIg, fallbackLine) ...
    && contains(EphysPipelineScript.standalone(cfgIt), fallbackLine) ...
    && strfind(txtIg, fallbackLine) < strfind(txtIg, "d.prepareICA();"), ...
    ['ICA by shank or with a taper: each dataset without a probe of its own is laid out on its rule''s or the ' ...
     'default probe (fallbackProbe) before its model is settled; neither: no such line']);
d.ICARemove = 1; d.ICARemoveSource = "manual"; d.ICAModelKey = "model-a";   % set by hand: nothing is fitted
soOff = scriptStepOptions(txtS);
soOn = scriptStepOptions(txtI);
check(EphysPipeline.configHash(soOff, "spikes", d) == EphysPipeline.configHash(cfgB, "spikes", d) ...
    && EphysPipeline.configHash(soOn, "spikes", d) == EphysPipeline.configHash(cfgIon, "spikes", d) ...
    && EphysPipeline.configHash(soOn, "spikes", d) ~= EphysPipeline.configHash(soOff, "spikes", d), ...
    'the script''s stepOptions give the hash a pipeline run with the config records, with ICA off and on');
d.ICARemove = []; d.ICARemoveSource = ""; d.ICAModelKey = "";
% The probes' default local references are given where run() gives them:
% before anything reads a recording, the ICA fit included.
check(contains(txtC, "if cfg.Reference.LocalAutoAssign") ...
    && contains(txtC, "EphysPipeline.assignLocalReferenceDefaults(pipe.Project.Datasets(pipe.DatasetIdx), cfg.Probe, cfg.Reference);") ...
    && strfind(txtC, "pipe.checkRun()") < strfind(txtC, "EphysPipeline.assignLocalReferenceDefaults(") ...
    && strfind(txtC, "EphysPipeline.assignLocalReferenceDefaults(") < strfind(txtC, "pipe.checkProbes()"), ...
    'compact script gives the default local references between run()''s checks and the first step');
cfgLr = cfgIon; cfgLr.Reference.Local = true; cfgLr.Reference.LocalAutoAssign = true;
cfgLr.Reference.LocalDefaultProbes = probeFile; cfgLr.Reference.LocalDefaultMaps = "1: 1-4";
txtLr = EphysPipelineScript.standalone(cfgLr);
check(count(txtLr, "EphysPipeline.assignLocalReferenceDefaults(") == 1 ...
    && all(strfind(txtLr, "EphysPipeline.assignLocalReferenceDefaults(") < strfind(txtLr, "d.prepareICA();")), ...
    'standalone script gives the default local references before it fits or reads any ICA model');

fprintf('\n== 3. run both ==\n');
outC = runScript(compactFile);
check(contains(outC, "A1_260101_120000") && isfile(fullfile(outA, 'A1_260101_120000', 'A1_260101_120000_spikes.mat')), 'compact script ran and wrote the spikes file');
outS = runScript(standaloneFile);
check(isfile(fullfile(outB, 'A1_260101_120000', 'A1_260101_120000_spikes.mat')), 'standalone script ran and wrote the spikes file');
check(~contains(outS, "FAILED"), 'standalone script reported no failures');
if contains(outS, "FAILED"); disp(outS); end
A = stripVolatile(load(fullfile(outA, 'A1_260101_120000', 'A1_260101_120000_spikes.mat')));
B = stripVolatile(load(fullfile(outB, 'A1_260101_120000', 'A1_260101_120000_spikes.mat')));
check(isequaln(A, B), "identical A1_260101_120000_spikes.mat from both scripts");
if py ~= ""
    nA = fullfile(outA, 'A1_260101_120000', 'A1_260101_120000.nwb');
    nB = fullfile(outB, 'A1_260101_120000', 'A1_260101_120000.nwb');
    check(isfile(nA) && isfile(nB) ...
        && isequal(h5read(nA, '/processing/ecephys/LFP/LFP/data'), h5read(nB, '/processing/ecephys/LFP/LFP/data')) ...
        && isequal(h5read(nA, '/units/spike_times'), h5read(nB, '/units/spike_times')) ...
        && isequal(h5read(nA, '/general/extracellular_ephys/electrodes/rel_y'), h5read(nB, '/general/extracellular_ephys/electrodes/rel_y')), ...
        'the same NWB file (signals, units, electrodes on the probe) from both scripts');
else
    fprintf('  (no Python with pynwb and nwbinspector: the NWB export is not run; set NWB_PYTHON)\n');
end
paths = {'filename', 'probe', 'results_dir', 'provenance'};   % under each script's own output root; when and how it ran
stA = rmfield(readJsonFile(fullfile(outA, 'A1_260101_120000', 'kilosort4', 'dryrun', 'settings.json')), paths);
stB = rmfield(readJsonFile(fullfile(outB, 'A1_260101_120000', 'kilosort4', 'dryrun', 'settings.json')), paths);
check(isequaln(stA, stB) && stA.nblocks == 2 && stA.x_centers == 2, 'identical settings.json (dry run) from both scripts');
cfgBad = cfgA; cfgBad.Signals.Enabled = true; cfgBad.Signals.LFP_Fs = 60000;   % above the recording rate: a plan error
badFile = fullfile(root, 'scripts', 'run_bad.m');
cfgBad = cfgBad.save(fullfile(root, 'bad.json'));
EphysPipelineScript.compact(cfgBad, File=badFile);
delete(fullfile(outA, 'A1_260101_120000', 'A1_260101_120000_spikes.mat'));
errBad = '';
try
    runScript(badFile);
catch ME
    errBad = ME.identifier;
end
check(strcmp(errBad, 'EphysPipeline:PlanInvalid') && ~isfile(fullfile(outA, 'A1_260101_120000', 'A1_260101_120000_spikes.mat')), ...
    'a compact script whose plan has an error stops before any step');

fprintf('\n== 4. behavior pairing: both scripts do what the runner does ==\n');
nm = "SYN-01_260102_100000";
synA = fullfile(root, 'projBA', nm);
synB = fullfile(root, 'projBB', nm);
makeSyntheticRecording(synA, Subject="SYN-01", Fs=5000, NumChannels=4, NumTrials=4, FileSeconds=10, ...
    SortedOutput=false, WriteManifest=false, Artifacts=false);
copyfile(synA, synB);                     % the same recording, with its Epsych2 session, twice
outBA = fullfile(root, 'outBA'); outBB = fullfile(root, 'outBB');
cfgBeh = EphysPipelineConfig();
cfgBeh.Name = "behavior parity";
cfgBeh.Behavior.Enabled = true; cfgBeh.Behavior.AutoApprove = true;   % PairTrials, WriteFile, TrialLine "InTrial": defaults
cfgBehA = cfgBeh; cfgBehA.Project.Root = fileparts(synA); cfgBehA.Project.OutputRoot = outBA;
cfgBehB = cfgBeh; cfgBehB.Project.Root = fileparts(synB); cfgBehB.Project.OutputRoot = outBB;
cfgBehA = cfgBehA.save(fullfile(root, 'behavior.json'));
behCompact = fullfile(root, 'scripts', 'run_behavior_compact.m');
behStandalone = fullfile(root, 'scripts', 'run_behavior_standalone.m');
EphysPipelineScript.compact(cfgBehA, File=behCompact);
txtBeh = EphysPipelineScript.standalone(cfgBehB, File=behStandalone);
check(contains(txtBeh, "pairing = d.pairTrials(Warn=false);") && contains(txtBeh, "pairing = d.autoApproveTrialPairing(pairing);") ...
    && contains(txtBeh, "d.setTrialPairing(pairing, pairing.status, Auto=pairing.autoApproved)") ...
    && contains(txtBeh, "r = d.behaviorToMat(Overwrite=true, Pairing=pairing);"), ...
    'the standalone behavior step pairs, approves matching counts, records the pairing and writes it into the behavior file');
mB = checkcode(behStandalone, '-id');
check(isempty(mB) || ~any(isErr(mB)), 'the standalone script with the behavior step has no checkcode errors');
cfgBehNS = cfgBehB; cfgBehNS.Behavior.Search = false;
behNoSearch = fullfile(root, 'scripts', 'run_behavior_nosearch.m');
txtNS = EphysPipelineScript.standalone(cfgBehNS, File=behNoSearch);
mNS = checkcode(behNoSearch, '-id');
check(~contains(txtNS, "findEpsychSessions") && ~contains(txtNS, "matchEpsychSession") ...
    && contains(txtNS, "r = d.behaviorToMat(Overwrite=true, Pairing=pairing);") && (isempty(mNS) || ~any(isErr(mNS))), ...
    'Behavior.Search off: the standalone behavior step pairs and writes the associated sessions without a search');
runScript(behCompact);
outS = runScript(behStandalone);
check(~contains(outS, "FAILED"), 'the standalone behavior script reported no failures');
if contains(outS, "FAILED"); disp(outS); end
mfA = readJsonFile(fullfile(synA, nm + "_manifest.json"));
mfB = readJsonFile(fullfile(synB, nm + "_manifest.json"));
check(strcmp(mfA.behavior.pairing.status, 'approved') && mfA.behavior.pairing.auto_approved ...
    && strcmp(mfB.behavior.pairing.status, 'approved') && mfB.behavior.pairing.auto_approved, ...
    'both record the pairing as approved automatically (the counts match without cuts)');
BA = load(fullfile(outBA, nm, nm + "_behavior.mat"));
BB = load(fullfile(outBB, nm, nm + "_behavior.mat"));
check(isequaln(BA.behavior.trials, BB.behavior.trials) && isequaln(BA.behavior.pairing, BB.behavior.pairing) ...
    && ismember("TrialOnset", string(BB.behavior.trials.Properties.VariableNames)) && BB.behavior.pairing.status == "approved", ...
    'identical behavior files from both scripts, with the pairing columns');

fprintf('\n== 5. the standalone script keeps or rewrites an output as the runner does ==\n');
% Spikes off the Filter with a high threshold, on a recording of its own.
rngBefore = rng(5);
Xst = uint16(randi([32000 33500], 4, 4 * 128));
rng(rngBefore);
stDir = fullfile(root, 'projST', 'S1_260101_120000');
mkdir(stDir);
writeSyntheticRHD(fullfile(stDir, 'S1_260101_120000.rhd'), Xst, zeros(1, 4 * 128), 30000, 128);
cfgSt = EphysPipelineConfig();
cfgSt.Name = "stale";
cfgSt.Project.Root = fileparts(stDir);
cfgSt.Project.OutputRoot = fullfile(root, 'outST');
cfgSt.Probe.DefaultProbeFile = fullfile(root, 'stale_probe.json');
writeProbeMap(cfgSt.Probe.DefaultProbeFile, struct('chanMap', 0:3, 'xc', zeros(1, 4), 'yc', (0:3) * 20, ...
    'kcoords', zeros(1, 4), 'n_chan', 4));
cfgSt.Spikes.Enabled = true;
cfgSt.Spikes.Filter = false;
cfgSt.Spikes.ThresholdMethod = "absolute";
cfgSt.Spikes.Threshold = 2000;
stScript = fullfile(root, 'scripts', 'run_stale.m');
stFile = fullfile(cfgSt.Project.OutputRoot, 'S1_260101_120000', 'S1_260101_120000_spikes.mat');
writtenAt = @() dir(stFile).datenum;
setDate = @() java.io.File(stFile).setLastModified(int64(1.0e12));
EphysPipelineScript.standalone(cfgSt, File=stScript);
outSt = runScript(stScript);
check(isfile(stFile) && ~contains(outSt, "FAILED"), 'the script writes the spikes file');
pipeSt = EphysPipeline(cfgSt);
dSt = pipeSt.Project.Datasets(1);
check(pipeSt.outputState("spikes", dSt) == "current" && startsWith(string(dSt.Processing.spikes.options_hash), "cfg-"), ...
    'its record holds the hash a pipeline run with this config computes: up to date');
setDate();
stamp = writtenAt();
outSt = runScript(stScript);
check(writtenAt() == stamp && contains(outSt, "up to date"), 'a second run keeps the file, up to date');
cfgSt.Spikes.Threshold = 3000;
EphysPipelineScript.standalone(cfgSt, File=stScript);
outSt = runScript(stScript);
check(writtenAt() == stamp && contains(outSt, "stale"), 'options changed, OverwriteStale off: kept, and says stale');
cfgSt.Spikes.OverwriteStale = true;
EphysPipelineScript.standalone(cfgSt, File=stScript);
runScript(stScript);
check(writtenAt() ~= stamp, 'OverwriteStale on: the stale file is written again');
setDate();
stamp = writtenAt();
runScript(stScript);
check(writtenAt() == stamp, 'OverwriteStale leaves the file it just wrote alone');
pipeSt = EphysPipeline(cfgSt);
check(pipeSt.outputState("spikes", pipeSt.Project.Datasets(1)) == "current", ...
    'a pipeline run with the config agrees it is up to date');
cfgSt.Export.Formats = "nwb";
txtStale = EphysPipelineScript.standalone(cfgSt);
check(count(txtStale, "EphysPipeline.outputDecision(stepOptions") == 2 ...
    && count(txtStale, "EphysPipeline.signalsDecision(stepOptions") == 2 && ~contains(txtStale, "exists, skipped"), ...
    'Signals (per signal file, signalsDecision), Spikes and Export all decide by the runner''s rule');

fprintf('\n== 6. the CSD: written only while it is on, made as the runner makes it ==\n');
check(~any(contains(scriptBody(txtS), "CSD_")) && ~contains(txtS, "stepOptions.Signals.CSD") ...
    && EphysPipeline.configHash(scriptStepOptions(txtS), "signals", d) == EphysPipeline.configHash(cfgB, "signals", d), ...
    'CSD off: the standalone script holds nothing of it but the config listing, and its stepOptions hash as the config''s');
cfgCs = EphysPipelineConfig();
cfgCs.Name = "csd";
cfgCs.Project.Root = proj;
cfgCs.Signals.Enabled = true; cfgCs.Signals.CSD = true; cfgCs.Signals.CSD_Method = "standard";
cfgCs.Artifacts.Enabled = false;
csdScript = fullfile(root, 'scripts', 'run_csd.m');
cfgCs2 = cfgCs; cfgCs2.Project.OutputRoot = fullfile(root, 'outCsdS');
txtCs = EphysPipelineScript.standalone(cfgCs2, File=csdScript);
mCs = checkcode(csdScript, '-id');
check(contains(txtCs, "signals.CSD = true;") && contains(txtCs, "signals.CSD_Method = ""standard"";") ...
    && contains(txtCs, "stepOptions.Signals.CSD_Method = ""standard"";") ...
    && contains(txtCs, "if isfield(sigOpts, 'badChannels') || any(sigOpts.dataTypeOut == ""CSD"")") ...
    && ~contains(lower(txtCs), "kcsdfolder") && ~contains(lower(txtCs), "kcsdpython") && (isempty(mCs) || ~any(isErr(mCs))), ...
    ['CSD on: the script carries its settings (no machine setting: kCSD''s folder and Python), places its ' ...
     'columns on the probe in effect, and has no checkcode errors']);
soCs = scriptStepOptions(txtCs);
check(EphysPipeline.configHash(soCs, "signals", d) == EphysPipeline.configHash(cfgCs2, "signals", d) ...
    && EphysPipeline.configHash(soCs, "signals:csd", d) == EphysPipeline.configHash(cfgCs2, "signals:csd", d), ...
    'CSD on: the script''s stepOptions give the hashes a pipeline run with the config records (the signals'' and the CSD file''s)');
check(contains(txtCs, "writeTypes = writeTypes(toWrite); end") && contains(txtCs, "~any(writeTypes == ""CSD"")") ...
    && contains(txtCs, "r.csdError") && min(strfind(txtCs, "d.prepareBadChannels()")) < min(strfind(txtCs, "EphysPipeline.signalsDecision(stepOptions, d, there);")), ...
    ['CSD on: the script settles the bad channels before it decides the files, derives the CSD only when its file ' ...
     'is written and says when its estimate failed']);
if exist('csdEstimator', 'file') == 2 && license('test', 'Signal_Toolbox')
    outCs = runScript(csdScript);
    cfgCs1 = cfgCs; cfgCs1.Project.OutputRoot = fullfile(root, 'outCsdP');
    pipeCs = EphysPipeline(cfgCs1);
    pipeCs.runSignals();
    fS = fullfile(cfgCs2.Project.OutputRoot, 'A1_260101_120000', 'A1_260101_120000_extract_CSD.mat');
    fP = fullfile(cfgCs1.Project.OutputRoot, 'A1_260101_120000', 'A1_260101_120000_extract_CSD.mat');
    check(~contains(outCs, "FAILED") && isfile(fS) && isfile(fP) && all(pipeCs.Results.Status == "done"), ...
        'the standalone script and the runner both write the _CSD file');
    if isfile(fS) && isfile(fP)
        CS = load(fS); CP = load(fP);
        check(isequal(CS.Y, CP.Y) && isequaln(CS.info.CSD, CP.info.CSD) && ~isempty(CS.Y.CSD) ...
            && isequaln(CS.info.importOptions, CP.info.importOptions), ...
            'the same CSD (Y.CSD, info.CSD, the options as run) from the script and the runner');
    end
    if contains(outCs, "FAILED"); disp(outCs); end
else
    fprintf('  (CSD run skipped: no csdEstimator or no Signal Processing Toolbox)\n');
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysPipelineScript:Failures', '%d checks failed.', nFail);
end
end


function L = scriptBody(txt)
%scriptBody  A script's lines but the date and the config listing of its header.
L = splitlines(string(txt));
L = L(~startsWith(L, "%   ") & ~startsWith(L, "% Generated "));
end


function s = scriptStepOptions(txt)
%scriptStepOptions  The stepOptions struct a standalone script's text builds.
L = splitlines(string(txt));
L = L(startsWith(L, "stepOptions = ") | startsWith(L, "stepOptions."));
stepOptions = struct(); %#ok<NASGU> built by the lines below
eval(char(strjoin(L, newline)));
s = stepOptions;
end


function out = runScript(file)
%runScript  Run a script in a plain (non-static) workspace and capture its output.
out = evalc('run(file)');
end


function S = stripVolatile(S)
%stripVolatile  Drop timestamps / paths that legitimately differ between runs.
if isfield(S, 'conversion')
    S = rmfield(S, 'conversion');
end
if isfield(S, 'units') && isstruct(S.units) && isfield(S.units, 'readAt')
    S.units = rmfield(S.units, 'readAt');
end
if isfield(S, 'detected') && isstruct(S.detected)
    S.detected.detection = rmfield(S.detected.detection, 'options');
end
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
