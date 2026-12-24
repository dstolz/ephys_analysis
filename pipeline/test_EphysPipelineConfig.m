function test_EphysPipelineConfig()
%test_EphysPipelineConfig  Verification suite for the pipeline config class.
%   Covers defaults, normalization on set, exact JSON round trips (Inf, NaN,
%   [] nullables, one-element string lists, 1x2 bands), schema checks, the
%   Kilosort4 settings builder, probe-layout Kilosort4 defaults on synthetic
%   layouts, probe parameter files (write, load, refusals, the shipped
%   files), the derived-signal options builder (every
%   error id and each ExcludeHandling mode), the detection option builders
%   and validate(), the ICA denoising section, and the LineNoise and Denoise
%   sections (the move from Signals.LineNoise, the order). No
%   recordings or toolboxes are needed.
%
%   Usage:  test_EphysPipelineConfig

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('PipeCfg_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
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

fprintf('\n== 1. defaults and normalization ==\n');
cfg = EphysPipelineConfig();
check(cfg.Name == "Untitled" && all(isfield(cfg.toStruct(), cellstr(EphysPipelineConfig.Sections))), ...
    'a fresh config has every section');
check(isequal(EphysPipelineConfig.StepNames, ["probe" "behavior" "artifacts" "sorting" "signals" "spikes" "export" "analysis"]), ...
    'step order');
check(~cfg.Analysis.Enabled && cfg.Analysis.ConfigFile == "" && cfg.Analysis.Figures && cfg.Analysis.Report ...
    && cfg.stepSection("analysis").Figures, 'the Analysis section: off, no analysis config, figures and report on');
an = cfg; an.Analysis = struct('Enabled', "true", 'ConfigFile', 'x.json');
S = EphysPipelineConfig.analysisSource(an, ["a/rec1" "rec2"]);
check(an.Analysis.Enabled && an.Analysis.ConfigFile == "x.json" && S.Mode == "project" && S.Selection == "list" ...
    && isequal(S.Datasets, ["a/rec1" "rec2"]) && S.Root == an.Project.Root, ...
    'the Analysis section normalizes; analysisSource points an analysis config at this project''s datasets');
an.Signals.OutputDir = " C:\sig "; an.Spikes.OutputDir = "C:\sig"; an.Export.OutputDir = "D:\exp";
check(isequal(EphysPipelineConfig.outputSearchDirs(an), ["C:\sig" "D:\exp"]), 'outputSearchDirs: the step folders set apart, once each');
check(isequal(cfg.Spikes.Band, [500 5000]) && isnan(cfg.Spikes.Threshold) && isinf(cfg.Spikes.MaxAmplitudeUV) ...
    && isempty(cfg.Sorting.KS4.dmin) && isinf(cfg.Sorting.KS4.tmax) && cfg.Sorting.KS4.nblocks == 0 ...
    && islogical(cfg.Sorting.KS4.templates_from_data) && isequal(cfg.Sorting.KS4.drift_smoothing, [0.5 0.5 0.5]), ...
    'typed defaults (bands, NaN/Inf autos, nullable [], KS4 typed per spec)');
cfg.Spikes = struct('Threshold', "4", 'Band', {{"300", "3000"}}, 'Align', 'peak', 'Waveforms', "true");
check(cfg.Spikes.Threshold == 4 && isequal(cfg.Spikes.Band, [300 3000]) && cfg.Spikes.Align == "peak" ...
    && islogical(cfg.Spikes.Waveforms) && cfg.Spikes.Waveforms && cfg.Spikes.Polarity == "negative", ...
    'assigning a partial section fills the rest and coerces types');
cfg.Project.Datasets = "mouse1/sess1";
check(isstring(cfg.Project.Datasets) && isequal(size(cfg.Project.Datasets), [1 1]), 'a one-element string list stays a string array');
cfg.Project.Datasets = {'a', 'b'};
check(isequal(cfg.Project.Datasets, ["a" "b"]), 'cellstr lists become string rows');
cfg.Export.Formats = [];
check(isstring(cfg.Export.Formats) && isempty(cfg.Export.Formats), 'an empty list stays an empty string list');
[s, unknown] = EphysPipelineConfig.normalizeSection("Probe", struct('Nope', 1, 'DefaultProbeFile', 'p.json'));
check(isequal(unknown, "Probe.Nope") && s.DefaultProbeFile == "p.json" && islogical(s.WriteDefaultToManifest), ...
    'unknown fields are reported and dropped');
pr = EphysPipelineConfig.normalizeSection("Probe", struct('AutoAssign', "true", 'RuleSubjects', {{"a*", "b"}}, 'RuleProbes', "p.json"));
check(pr.AutoAssign && isequal(pr.RuleSubjects, ["a*" "b"]) && isequal(pr.RuleProbes, "p.json") ...
    && isempty(EphysPipelineConfig.defaults("Probe").RuleSubjects), 'probe rules: lists of subject patterns and probe files, none by default');
pt = EphysPipelineConfig.normalizeSection("Project", struct('AutoTag', "true", 'NewDatasetTags', {{'pilot'}}));
dp = EphysPipelineConfig.defaults("Project");
check(pt.AutoTag && isequal(pt.NewDatasetTags, "pilot") && ~dp.AutoTag && isequal(size(dp.NewDatasetTags), [1 0]), ...
    'tags for new datasets: Project.AutoTag and a string list Project.NewDatasetTags, off and none by default');
check(strcmp(errorId(@() EphysPipelineConfig.normalizeSection("Spikes", struct('Threshold', 'abc'))), ...
    'EphysPipelineConfig:BadValue'), 'a non-numeric value for a numeric field errors');
check(strcmp(errorId(@() EphysPipelineConfig.defaults("Nope")), 'EphysPipelineConfig:BadSection'), 'unknown section errors');
c2 = EphysPipelineConfig.fromStruct(struct('name', "x", 'Spikes', struct('Enabled', true, 'Bogus', 1), 'Extra', 2));
check(c2.Name == "x" && c2.Spikes.Enabled && numel(c2.LoadWarnings) == 2, 'fromStruct collects load warnings');
check(any(EphysPipelineConfig.Sections == "Parallel") && ~cfg.Parallel.Enabled && isnan(cfg.Parallel.MaxWorkers) ...
    && ~isfield(cfg.Spikes, 'UseParallel'), 'the Parallel section exists with its defaults; Spikes has no UseParallel');
cfg.Parallel = struct('MaxWorkers', "4");
check(cfg.Parallel.MaxWorkers == 4 && islogical(cfg.Parallel.Enabled) && ~cfg.Parallel.Enabled, ...
    'a partial Parallel section is coerced and completed');
c5 = EphysPipelineConfig.fromStruct(struct('Spikes', struct('UseParallel', true)));
check(any(contains(c5.LoadWarnings, "Spikes.UseParallel")), 'Spikes.UseParallel from an older file is dropped with a warning');
secs = EphysPipelineConfig.Sections;
check(find(secs == "Reference") == find(secs == "Probe") + 1 && ~cfg.isStep("reference") ...
    && cfg.Reference.Mode == "none" && cfg.Reference.BadLow == 0.3 && cfg.Reference.BadHigh == 2 ...
    && ~any(isfield(cfg.Artifacts, {'Reference', 'ReferenceBadLow', 'ReferenceBadHigh'})), ...
    'the Reference section (a setting, after Probe) holds the common reference; Artifacts does not');
cfg.Reference = struct('Mode', 'cmr', 'BadHigh', "3");
check(cfg.Reference.Mode == "cmr" && cfg.Reference.BadHigh == 3 && cfg.Reference.BadLow == 0.3, ...
    'a partial Reference section is coerced and completed');
c6 = EphysPipelineConfig.fromStruct(struct('Artifacts', struct('Reference', "car")));
check(any(contains(c6.LoadWarnings, "Artifacts.Reference")) && c6.Reference.Mode == "none", ...
    'Artifacts.Reference is not a field: dropped with a warning, the Reference section untouched');
cAC = EphysPipelineConfig();
check(EphysPipelineConfig.Sections(end) == "AnalysisCopy" && isequal(cAC.AnalysisCopy, struct('Enabled', false)) ...
    && ~cAC.isStep("analysiscopy"), 'the AnalysisCopy section exists, off by default, and is not a step');
cAC.AnalysisCopy.Enabled = true;
fAC = fullfile(root, 'analysis_copy.json');
cAC.save(fAC);
check(EphysPipelineConfig.load(fAC).isequalConfig(cAC) && EphysPipelineConfig.load(fAC).AnalysisCopy.Enabled, ...
    'AnalysisCopy.Enabled round-trips through JSON');
sOld = rmfield(cAC.toStruct(), 'AnalysisCopy');
cOld = EphysPipelineConfig.fromStruct(sOld);
check(~cOld.AnalysisCopy.Enabled && isempty(cOld.LoadWarnings), 'a config saved before the section existed loads with it off');
sR = struct('Export', struct('Enabled', true, 'Formats', {{'chronux'; 'fieldtrip'}}, 'IncludeDetected', true, ...
    'EpochWindow', [-0.1 0.3], 'MatVersion', "-v7", 'Validate', false, 'Groups', "good"));
cR = EphysPipelineConfig.fromStruct(sR);
check(cR.Export.Enabled && isequal(cR.Export.Formats, ["chronux" "fieldtrip"]) && cR.Export.Groups == "good" ...
    && isscalar(cR.LoadWarnings) && contains(cR.LoadWarnings, "IncludeDetected") && contains(cR.LoadWarnings, "EpochWindow") ...
    && ~any(isfield(cR.Export, {'IncludeDetected', 'EpochWindow', 'MatVersion', 'Validate'})), ...
    'an old shape is not migrated: the settings only the retired formats used are dropped with a warning, the formats stay as written');
iR = cR.validate(CheckPaths=false);
check(any(iR.Step == "export" & iR.Field == "Formats" & iR.Severity == "error" & contains(iR.Message, "chronux")), ...
    'an old shape is refused with a clear error: validate names the retired format');
sR.Export.Formats = {'nwb'};
cR = EphysPipelineConfig.fromStruct(sR);
iR = cR.validate(CheckPaths=false);
check(cR.Export.Enabled && isscalar(cR.LoadWarnings) && ~any(iR.Step == "export" & iR.Field == "Formats"), ...
    'with NWB alone only the retired settings are dropped (one warning), and the formats are fine');
sW = struct('Signals', struct('LFP', true, 'WCAR_Order', 3, 'ReferenceMethod', "weighted"));
cW = EphysPipelineConfig.fromStruct(sW);
check(isscalar(cW.LoadWarnings) && contains(cW.LoadWarnings, "WCAR_Order") && contains(cW.LoadWarnings, "ReferenceMethod") ...
    && ~isfield(cW.Signals, 'WCAR_Order') && ~isfield(cW.Reference, 'WCAR_Order'), ...
    'the weighted CAR options a Signals section once held are dropped with a warning');
sWR = struct('Reference', struct('Mode', "wcar", 'BadHigh', 2.5, 'WCAR_Order', 2, 'WCAR_Q', NaN, ...
    'WCAR_Estimate', "posterior"));
cWR = EphysPipelineConfig.fromStruct(sWR);
iWR = cWR.validate(CheckPaths=false);
check(isempty(cWR.LoadWarnings) && ~any(startsWith(fieldnames(cWR.Reference), 'WCAR_')) && cWR.Reference.BadHigh == 2.5 ...
    && cWR.Reference.Mode == "wcar" ...
    && any(iWR.Step == "reference" & iWR.Field == "Mode" & iWR.Severity == "error" & contains(iWR.Message, "removed")), ...
    ['a config saved while the adaptive weighted CAR existed: its WCAR_* options are dropped silently, and its ' ...
     'Reference.Mode "wcar" is an error that says the weighted CAR was removed']);
cWR.Reference.Mode = "car";
check(~any(cWR.validate(CheckPaths=false).Step == "reference"), 'with another reference it is valid');
sP = struct('Signals', struct('Enabled', true, 'OverwriteStale', true), 'Sorting', struct('SkipExisting', false));
cP = EphysPipelineConfig.fromStruct(sP);
check(cP.Signals.OverwriteStale && ~EphysPipelineConfig.defaults("Signals").OverwriteStale ...
    && ~EphysPipelineConfig.defaults("Spikes").OverwriteStale && ~EphysPipelineConfig.defaults("Export").OverwriteStale ...
    && EphysPipelineConfig.defaults("Sorting").SkipExisting && ~cP.Sorting.SkipExisting, ...
    'OverwriteStale (Signals, Spikes, Export) is off by default; Sorting.SkipExisting is on by default and a saved false stays');
Gd = EphysPipelineConfig.defaults("Signals");
owF = ["LFP_Overwrite" "MUA_Overwrite" "SPIKE_Overwrite" "AUX_Overwrite"];
ow = @(G) arrayfun(@(f) G.(f), owF);
cOn = EphysPipelineConfig.fromStruct(struct('Signals', struct('Overwrite', true)));
cOff = EphysPipelineConfig.fromStruct(struct('Signals', struct('Overwrite', "false", 'MUA_Overwrite', true)));
cSet = EphysPipelineConfig(); cSet.Signals.Overwrite = true;   % a script's line from before the per-signal switches
cOne = EphysPipelineConfig(); cOne.Signals.SPIKE_Overwrite = true;
check(~isfield(Gd, 'Overwrite') && ~any(ow(Gd)) ...
    && all(ow(cOn.Signals)) && ~isfield(cOn.Signals, 'Overwrite') && isempty(cOn.LoadWarnings) ...
    && isequal(ow(cOff.Signals), [false true false false]) && isempty(cOff.LoadWarnings) ...
    && all(ow(cSet.Signals)) && ~isfield(cSet.Signals, 'Overwrite') ...
    && isequal(ow(cOne.Signals), [false false true false]), ...
    'Signals.<TYPE>_Overwrite: off by default, one per signal; a saved (or set) Signals.Overwrite = true turns them all on, false leaves them, without a load warning');
A0 = EphysPipelineConfig.defaults("Artifacts");
acCM = EphysPipelineConfig.artifactConfig(A0, EphysPipelineConfig.defaults("Reference"));
cCM = EphysPipelineConfig(); cCM.Artifacts.Enabled = true; cCM.Artifacts.CommonModeThreshold = -5;
check(A0.CommonModeUnreferenced && A0.CommonModeThreshold == 1500 && acCM.CommonModeUnreferenced && acCM.CommonModeThreshold == 1500 ...
    && any(cCM.validate(CheckPaths=false).Field == "CommonModeThreshold"), ...
    'Artifacts.CommonModeUnreferenced / CommonModeThreshold: defaults, carried onto the datasets'' ArtifactConfig, a non-positive threshold is an error');
G0 = EphysPipelineConfig.defaults("Signals");
L0 = EphysPipelineConfig.defaults("LineNoise");
sNo = EphysPipelineConfig.signalOptions(G0);
G1 = G0; G1.LineNoise = L0; G1.LineNoise.Enabled = true; G1.LineNoise.Hz = 50; G1.LineNoise.Gate = "hard";   % a script from before the section
sLN = EphysPipelineConfig.signalOptions(G1);
cLN = EphysPipelineConfig(); cLN.Signals.Enabled = true; cLN.Signals.LineNoise.Enabled = true; cLN.Signals.LineNoise.SmoothWindows = 4;
cLN2 = cLN; cLN2.Signals.LineNoise.SmoothWindows = 5; cLN2.Signals.LineNoise.Hz = 0;
check(~isfield(G0, 'LineNoise') && ~L0.Enabled && L0.Hz == 60 && isequal(L0.Harmonics, 1:3) && ~isfield(sNo, 'lineNoise') ...
    && sLN.lineNoise.Enabled && sLN.lineNoise.Hz == 50 && sLN.lineNoise.Gate == "hard" && isequal(sLN.lineNoise.Harmonics, 1:3) ...
    && cLN.LineNoise.Enabled && cLN.LineNoise.SmoothWindows == 4 && ~isfield(cLN.Signals, 'LineNoise') ...
    && any(cLN.validate(CheckPaths=false).Field == "LineNoise.SmoothWindows") && any(cLN2.validate(CheckPaths=false).Field == "LineNoise.Hz"), ...
    ['LineNoise: a section of its own, off by default; a script''s Signals.LineNoise moves there (set.Signals), ' ...
     'and signalOptions still passes a Signals struct''s own LineNoise to deriveSignals; validated']);
check(EphysPipelineConfig.defaults("Acquisition").OpenEphys.EventStream == "" ...
    && EphysPipelineConfig.fromStruct(struct('Acquisition', struct('OpenEphys', struct('EventStream', "PXIe-6341")))).Acquisition.OpenEphys.EventStream == "PXIe-6341", ...
    'Acquisition.OpenEphys.EventStream defaults to "" and is read from a config');
for shipped = ["H64LP_4x16" "TESTRUN"]
    cS = EphysPipelineConfig.load(fullfile(fileparts(here), 'pipeline', 'pipeline_configs', shipped + ".json"));
    check(isempty(cS.LoadWarnings) && isempty(cS.Export.Formats), shipped + ".json loads in the current shape");
end
cAC.Project.Root = root;
cAC.Transfer.Enabled = true;
cAC.Transfer.Method = "move";
iAC = cAC.validate(CheckPaths=false);
check(any(iAC.Step == "analysiscopy" & iAC.Severity == "error" & contains(iAC.Message, "move")), ...
    'AnalysisCopy on with a Transfer that moves the outputs is an error');
cAC.Transfer.Method = "copy";
iAC = cAC.validate(CheckPaths=false);
check(~any(iAC.Step == "analysiscopy" & contains(iAC.Message, "move")), 'with Transfer copying, there is no such error');
cAC.AnalysisCopy.Enabled = false;
cAC.Transfer.Method = "move";
check(~any(cAC.validate(CheckPaths=false).Step == "analysiscopy"), 'AnalysisCopy off: not checked');
cfg.Artifacts = struct('FilterType', "bandpass", 'FilterCutoff', [300; 3000]);
cA = cfg; cA.Artifacts.Enabled = true; cA.Artifacts.Filter = true;
check(isequal(cfg.Artifacts.FilterCutoff, [300 3000]) && ~any(cA.validate(CheckPaths=false).Field == "FilterCutoff"), ...
    'a band-pass FilterCutoff [lo hi] is kept as a row (and validates)');
cfg.Artifacts.FilterCutoff = 250;
check(isequal(cfg.Artifacts.FilterCutoff, 250), 'a scalar FilterCutoff stays a scalar');

fprintf('\n== 2. save / load round trip ==\n');
cfg = EphysPipelineConfig();
cfg.Name = "roundtrip";
cfg.Description = "with awkward values";
cfg.Project.Root = "C:\data";
cfg.Project.Selection = "list";
cfg.Project.Datasets = "only/one";
cfg.Project.AutoTag = true;
cfg.Project.NewDatasetTags = ["cohort-3" "pilot"];
cfg.Project.Filters.Tokens.SubjectID = "12*, 13";
cfg.Project.Filters.Tags = "pilot";
cfg.Project.Filters.TagMode = "all";
cfg.Project.Filters.Status = "unsorted";
cfg.Sorting.Enabled = true;
cfg.Sorting.KS4.dmin = 25;
cfg.Sorting.KS4.tmax = 100;
cfg.Sorting.KS4.artifact_threshold = Inf;
cfg.Sorting.KS4.drift_smoothing = [1 2 3];
cfg.Sorting.KS4ExtraJSON = "{""foo"": 1}";
check(EphysPipelineConfig().Sorting.BinDir == "", 'the sorting .bin goes in the output folder unless Sorting.BinDir is set');
cfg.Sorting.BinDir = "E:\scratch\bins";
S0 = EphysPipelineConfig().Sorting;
check(S0.BinFilter && S0.BinHighpassHz == 300 && S0.BinLowpassHz == 6000, ...
    'the sorting .bin is written band-pass filtered, 300-6000 Hz, unless Sorting.BinFilter is off');
cBand = EphysPipelineConfig(); cBand.Sorting.BinLowpassHz = 200;
iBand = cBand.validate();
cBand.Sorting.BinLowpassHz = 0;
iBand0 = cBand.validate();
cBand.Sorting.BinFilter = false; cBand.Sorting.BinLowpassHz = 200;
iBandOff = cBand.validate();
check(any(iBand.Field == "BinLowpassHz" & iBand.Severity == "error") && ~any(iBand0.Field == "BinLowpassHz") ...
    && ~any(iBandOff.Field == "BinLowpassHz"), ...
    'a low-pass at or below the high-pass is an error; 0 (none) is not, nor anything while the filter is off');
cfg.Sorting.BinLowpassHz = 5000;
cfg.Spikes.Threshold = NaN;
cfg.Spikes.MaxAmplitudeUV = Inf;
cfg.Spikes.WindowMs = [-1 2];
cfg.Export.Groups = "good";
cfg.Export.Formats = "nwb";
cfg.Export.Signals = string.empty(1,0);
cfg.Behavior.SearchDirs = ["D:\beh" "E:\beh"];
cfg.Parallel.Enabled = true; cfg.Parallel.MaxWorkers = NaN;
cfg.Artifacts.FilterType = "bandpass"; cfg.Artifacts.FilterCutoff = [300 3000];
cfg.Reference.Mode = "cmr"; cfg.Reference.BadLow = 0.25; cfg.Reference.BadHigh = 2.5;
f = fullfile(root, 'cfg.json');
cfg = cfg.save(f);
check(isfile(f) && cfg.File == string(f), 'save writes the file and records File');
txt = fileread(f);
check(contains(txt, '"schema": "ephys-pipeline-config"') && contains(txt, '"version": 1') ...
    && contains(txt, '"Threshold": "NaN"') && contains(txt, '"MaxAmplitudeUV": "Inf"'), ...
    'JSON carries schema / version and Inf / NaN as strings');
c3 = EphysPipelineConfig.load(f);
check(c3.isequalConfig(cfg) && isequaln(c3.toStruct(), cfg.toStruct()), 'load reproduces the config exactly (isequaln)');
check(isequal(c3.Project.Datasets, "only/one") && isequal(c3.Export.Formats, "nwb") ...
    && isequal(c3.Export.Groups, "good") && isequal(size(c3.Export.Signals), [1 0]) ...
    && isequal(c3.Behavior.SearchDirs, ["D:\beh" "E:\beh"]), 'one-element and empty string lists survive');
check(c3.Project.AutoTag && isequal(c3.Project.NewDatasetTags, ["cohort-3" "pilot"]), 'the tags for new datasets survive');
check(isequal(c3.Project.Filters.Tokens, struct('SubjectID', "12*, 13")) && c3.Project.Filters.Tags == "pilot" ...
    && c3.Project.Filters.TagMode == "all" && isequal(c3.Project.Filters.Status, "unsorted"), ...
    'the Project table''s filters survive, the token filters by token name');
check(isequal(c3.Spikes.WindowMs, [-1 2]) && isequal(c3.Sorting.KS4.drift_smoothing, [1 2 3]) ...
    && c3.Sorting.KS4.dmin == 25 && isinf(c3.Sorting.KS4.artifact_threshold) && isempty(c3.Sorting.KS4.n_chan_bin), ...
    'rows, nullables and Inf survive');
check(c3.File == string(f) && isempty(c3.LoadWarnings), 'File is set and nothing was dropped');
check(c3.Parallel.Enabled && isnan(c3.Parallel.MaxWorkers) && contains(txt, '"MaxWorkers": "NaN"'), ...
    'the Parallel section round-trips (NaN MaxWorkers as a string)');
check(isequal(c3.Artifacts.FilterCutoff, [300 3000]), 'a band-pass FilterCutoff survives the JSON round trip');
check(c3.Sorting.BinDir == "E:\scratch\bins" && contains(txt, '"BinDir": "E:\\scratch\\bins"'), ...
    'Sorting.BinDir survives the JSON round trip');
check(c3.Sorting.BinFilter && c3.Sorting.BinLowpassHz == 5000, 'the .bin filter survives the JSON round trip');
js = jsondecode(txt);
R3 = EphysPipelineConfig.defaults("Reference");   % the Local* fields at their defaults
R3.Mode = "cmr"; R3.BadLow = 0.25; R3.BadHigh = 2.5;
check(isequaln(c3.Reference, R3) && isfield(js, 'Reference') ...
    && strcmp(js.Reference.Mode, 'cmr') && ~isfield(js.Artifacts, 'Reference'), ...
    'the Reference section round-trips as a JSON object of its own');
bad = fullfile(root, 'bad.json');
writeJsonFile(bad, struct('schema', "something-else", 'version', 1));
check(strcmp(errorId(@() EphysPipelineConfig.load(bad)), 'EphysPipelineConfig:BadSchema'), 'wrong schema is refused');
writeJsonFile(bad, struct('schema', "ephys-pipeline-config", 'version', 2));
check(strcmp(errorId(@() EphysPipelineConfig.load(bad)), 'EphysPipelineConfig:BadSchema'), 'wrong version is refused');
writeJsonFile(bad, struct('schema', "ephys-pipeline-config", 'version', 1, 'Spikes', struct('Weird', 3)));
ws = warning('off', 'EphysPipelineConfig:LoadWarnings');
c4 = EphysPipelineConfig.load(bad);
warning(ws);
check(numel(c4.LoadWarnings) == 1 && contains(c4.LoadWarnings(1), "Weird"), 'unknown fields on load are reported');

fprintf('\n== 3. ks4Settings ==\n');
S = EphysPipelineConfig.defaults("Sorting");
[ks, msg] = EphysPipelineConfig.ks4Settings(S);
check(msg == "" && ~isfield(ks, 'tmax') && ~isfield(ks, 'artifact_threshold') && ~isfield(ks, 'n_chan_bin') ...
    && ~isfield(ks, 'dmin') && ~isfield(ks, 'nt0min'), 'Inf and [] autos are omitted (KS4 default)');
check(ks.nblocks == 0 && ks.tmin == 0 && islogical(ks.templates_from_data) && ks.templates_from_data ...
    && isequal(ks.drift_smoothing, [0.5 0.5 0.5]) && ks.batch_size == 120000, 'typed named fields');
S.KS4.dmin = 20; S.KS4.tmax = 60; S.KS4.nblocks = 2.4;
S.KS4ExtraJSON = "{""nblocks"": 5, ""custom"": [1, 2]}";
[ks, msg] = EphysPipelineConfig.ks4Settings(S);
check(msg == "" && ks.dmin == 20 && ks.tmax == 60 && ks.nblocks == 5 && isequal(ks.custom(:).', [1 2]), ...
    'set autos are included, ints rounded, extra JSON merged last and overriding');
S.KS4ExtraJSON = "{not json";
[~, msg] = EphysPipelineConfig.ks4Settings(S);
check(msg ~= "", 'bad extra JSON is reported');
S0 = EphysPipelineConfig.defaults("Sorting");
S0.KS4.shank_spacing = 250;
ks = EphysPipelineConfig.ks4Settings(S0);
check(EphysPipelineConfig.defaults("Sorting").KS4.shank_spacing == 0 && ks.shank_spacing == 250, ...
    'shank_spacing (off by default) goes to runKilosort with the Kilosort4 settings');
cS = EphysPipelineConfig();
cS.Project.Root = root;
cS.Sorting.Enabled = true; cS.Sorting.PythonExe = "python.exe";
cS.Sorting.KS4.shank_spacing = -1;
iss = cS.validate(CheckPaths=false);
check(any(iss.Step == "sorting" & iss.Field == "KS4.shank_spacing" & iss.Severity == "error"), ...
    'a negative shank_spacing is an error');
cS.Sorting.KS4.shank_spacing = 300;
iss = cS.validate(CheckPaths=false);
check(~any(iss.Field == "KS4.shank_spacing"), 'a positive shank_spacing is fine');
check(EphysPipelineConfig.ks4ParamText('floatinf', Inf) == "Infinity" && EphysPipelineConfig.ks4ParamText('nullable', []) == "" ...
    && EphysPipelineConfig.ks4ParamText('vector', [1 2]) == "1, 2" && EphysPipelineConfig.ks4ParamText('int', 3) == "3", ...
    'ks4ParamText renders typed values');
[v1, ok1] = EphysPipelineConfig.ks4ParamFromText('floatinf', 'inf');
[v2, ok2] = EphysPipelineConfig.ks4ParamFromText('nullable', 'null');
[v3, ok3] = EphysPipelineConfig.ks4ParamFromText('vector', '1, 2 3');
[~, ok4] = EphysPipelineConfig.ks4ParamFromText('float', 'abc');
check(isinf(v1) && ok1 && isempty(v2) && ok2 && isequal(v3, [1 2 3]) && ok3 && ~ok4, 'ks4ParamFromText parses edit-field text');
[~, ok5] = EphysPipelineConfig.ks4ParamFromText('vector', '0.5;0.5;0.5');
[~, ok6] = EphysPipelineConfig.ks4ParamFromText('vector', '1 2 x');
check(~ok5 && ~ok6, 'ks4ParamFromText refuses a vector it cannot read to the end (no partial parse)');
check(EphysPipelineConfig.ks4ParamText('nullable', 0.1953125) == "0.1953125" ...
    && EphysPipelineConfig.ks4ParamText('float', 123.456789) == "123.456789" ...
    && EphysPipelineConfig.ks4ParamText('int', 120000) == "120000" && EphysPipelineConfig.ks4ParamText('float', 0.25) == "0.25", ...
    'ks4ParamText writes a value in full, in the shortest form (string() would round 0.1953125 to 0.19531)');
rng(11);
vals = [0.1953125, 123.456789, 1/3, pi, 1e-7, 6.02214076e23, -2.5, 12345.678901234, 100 * rand(1, 20)];
exact = true;
for kind = ["float" "floatinf" "nullable"]
    for v = vals
        exact = exact && EphysPipelineConfig.ks4ParamFromText(kind, EphysPipelineConfig.ks4ParamText(kind, v)) == v;
    end
end
exact = exact && isequal(EphysPipelineConfig.ks4ParamFromText('vector', EphysPipelineConfig.ks4ParamText('vector', vals)), vals);
check(exact, 'ks4ParamText -> ks4ParamFromText gives every value back exactly (float, floatinf, nullable, vector)');
nt = arrayfun(@EphysPipelineConfig.numberText, [30000 120000 0.1953125 0.25 1e-7 -2.5 Inf NaN 1e20]);
back = true;
for v = vals
    back = back && str2double(EphysPipelineConfig.numberText(v)) == v;
end
check(isequal(nt, ["30000" "120000" "0.1953125" "0.25" "1e-07" "-2.5" "Inf" "NaN" "1e+20"]) && back, ...
    'numberText: whole numbers in full, others in as few digits as read back exactly; Inf, NaN');

fprintf('\n== 3b. ks4ProbeDefaults ==\n');
S0 = EphysPipelineConfig.defaults("Sorting");
% 4 shanks x 16 sites in two staggered columns 17.32 um apart, rows 10 um apart
[xs, ys, kc] = deal([]);
for s = 0:3
    xs = [xs; 150*s + repmat([-8.66; 8.66], 8, 1)]; %#ok<AGROW>
    ys = [ys; (0:10:150).']; %#ok<AGROW>
    kc = [kc; repmat(s, 16, 1)]; %#ok<AGROW>
end
poly = struct('chanMap', (0:63).', 'xc', xs, 'yc', ys, 'kcoords', kc);
pf = fullfile(root, 'poly2.json');
writeJsonFile(pf, poly);
[V1, r1] = EphysPipelineConfig.ks4ProbeDefaults(pf);
G = r1.Geometry;
check(r1.Probe == string(pf) && G.NumSites == 64 && G.NumShanks == 4 && G.RowPitchUm == 10 ...
    && G.LateralPitchUm == 17.32 && G.NearestSiteUm == 20 && startsWith(r1.Summary, "64 sites on 4 shanks"), ...
    'geometry of a 4-shank staggered probe read from its file');
check(isequal(string(fieldnames(V1)).', EphysPipelineConfig.KS4ProbeParams) ...
    && isequal(string(fieldnames(r1.Reasons)).', EphysPipelineConfig.KS4ProbeParams) && all(structfun(@(t) t ~= "", r1.Reasons)), ...
    'one value and one reason per probe-dependent parameter');
check(V1.nblocks == 0 && V1.dmin == 10 && V1.dminx == 17.32 && V1.nearest_chans == 10 ...
    && V1.nearest_templates == 58 && V1.min_template_size == 15 && V1.x_centers == 4, ...
    '64 sites on 4 shanks: no drift correction, row / column spacing, one x center per shank');
check(isequaln(EphysPipelineConfig.ks4ProbeDefaults(poly), V1), 'a decoded probe struct gives the same values');
[V4, r4] = EphysPipelineConfig.ks4ProbeDefaults(poly, ExcludeChannels=[1 2 17 18 33 34 49 50]);
check(r4.Geometry.NumSites == 56 && r4.Geometry.NumExcluded == 8 && V4.nearest_templates == 56 && isempty(r4.Notes), ...
    'excluded channels (chanMap + 1) are dropped before counting sites');
site = (0:383).';
xp = [43 11 59 27];
[V5, r5] = EphysPipelineConfig.ks4ProbeDefaults(struct('xc', xp(mod(site, 4) + 1).', 'yc', 20 * floor(site / 2)));
check(V5.nblocks == 5 && V5.dmin == 20 && V5.dminx == 32 && V5.x_centers == 1 ...
    && V5.nearest_templates == 58 && r5.Geometry.NumShanks == 1, ...
    'a Neuropixels-like shank: non-rigid drift correction, dminx from same-row pairs (32 um)');
[xs, ys, kc] = deal([]);
for s = 0:3
    xs = [xs; 250*s + repmat([0; 32], 16, 1)]; %#ok<AGROW>
    ys = [ys; kron(15*(0:15).', [1; 1])]; %#ok<AGROW>
    kc = [kc; repmat(s, 32, 1)]; %#ok<AGROW>
end
V6 = EphysPipelineConfig.ks4ProbeDefaults(struct('xc', xs, 'yc', ys, 'kcoords', kc));
check(V6.nblocks == 1 && V6.dmin == 15 && V6.dminx == 32 && V6.x_centers == 4, ...
    'a dense 128-site 4-shank probe: rigid drift correction');
[V7, r7] = EphysPipelineConfig.ks4ProbeDefaults(struct('xc', zeros(8, 1), 'yc', 100 * (0:7).'));
check(V7.dmin == 100 && V7.dminx == 32 && V7.min_template_size == 50 && V7.nearest_chans == 8 ...
    && V7.nearest_templates == 8 && V7.x_centers == 1 && isnan(r7.Geometry.LateralPitchUm), ...
    'a sparse single column: wider templates, neighbor counts capped at the site count, dminx left at the default');
[gx, gy] = meshgrid(0:200:1800, 0:200:1800);
[V8, r8] = EphysPipelineConfig.ks4ProbeDefaults(struct('xc', gx(:), 'yc', gy(:)));
check(V8.x_centers == 9 && V8.nblocks == 0 && V8.dminx == 200 && isempty(r8.Notes), ...
    'a 2-D grid: one x center per 200 um of width, sparse rows skip drift correction');
[~, r9] = EphysPipelineConfig.ks4ProbeDefaults(rmfield(poly, 'kcoords'));
check(r9.Geometry.NumShanks == 1 && r9.Geometry.LateralPitchUm == 17.32 && isscalar(r9.Notes) && contains(r9.Notes, "kcoords"), ...
    'shanks without kcoords: rows aligned across shanks are not pairs, and a note asks for kcoords');
check(strcmp(errorId(@() EphysPipelineConfig.ks4ProbeDefaults(struct('xc', 1:3, 'yc', 1:2))), 'EphysPipelineConfig:BadProbe') ...
    && strcmp(errorId(@() EphysPipelineConfig.ks4ProbeDefaults(poly, ExcludeChannels=1:64)), 'EphysPipelineConfig:ProbeEmpty'), ...
    'mismatched coordinates and an all-excluded probe are refused');

fprintf('\n== 3c. probe parameter files (writeKS4Params, ks4ForProbe) ==\n');
paramsFile = EphysPipelineConfig.ks4ParamsFile(pf);
check(paramsFile == fullfile(string(root), "poly2.ks4.json"), 'a probe map''s parameter file is <name>.ks4.json next to it');
check(strcmp(errorId(@() EphysPipelineConfig.ks4ForProbe(S0, pf)), 'EphysPipelineConfig:NoProbeParams'), ...
    'loading for a probe without a parameter file errors');
written = EphysPipelineConfig.writeKS4Params(pf, V1, Description=r1.Summary, Reasons=r1.Reasons);
P = readJsonFile(paramsFile);
check(written == paramsFile && P.schema == "ephys-ks4-params/1" && P.probe == "poly2.json" ...
    && isequal(string(fieldnames(P.KS4)).', EphysPipelineConfig.KS4ProbeParams) && P.KS4.dminx == 17.32 ...
    && string(P.description) == r1.Summary && string(P.reasons.x_centers) == r1.Reasons.x_centers, ...
    'writeKS4Params writes the schema, the probe name, the description, the values and the reasons');
check(strcmp(errorId(@() EphysPipelineConfig.writeKS4Params(pf, V1)), 'EphysPipelineConfig:ParamsExist') ...
    && strcmp(errorId(@() EphysPipelineConfig.writeKS4Params(pf, struct('nblock', 1), Overwrite=true)), 'EphysPipelineConfig:BadParams') ...
    && strcmp(errorId(@() EphysPipelineConfig.writeKS4Params(pf, struct(), Overwrite=true)), 'EphysPipelineConfig:BadParams'), ...
    'an existing file, unknown names and an empty set are refused');
S = S0;
S.KS4.Th_learned = 7;
S.KS4.max_channel_distance = 8;
S.KS4ExtraJSON = "{""nblocks"": 2}";
[S1, rep] = EphysPipelineConfig.ks4ForProbe(S, pf);
check(S1.KS4.nblocks == 0 && S1.KS4.dmin == 10 && S1.KS4.dminx == 17.32 && S1.KS4.x_centers == 4 ...
    && S1.KS4.Th_learned == 7 && S1.KS4.max_channel_distance == 8 && S1.KS4ExtraJSON == S.KS4ExtraJSON, ...
    'ks4ForProbe sets the file''s parameters and keeps the others and the extra JSON');
check(rep.File == paramsFile && rep.Description == r1.Summary ...
    && isequal(rep.Changes.Parameter.', EphysPipelineConfig.KS4ProbeParams) ...
    && isequal(rep.Changes.Changed.', [false true true false false false false]) ...
    && rep.Changes.Old(2) == "" && rep.Changes.New(3) == "17.32" && rep.Changes.Reason(7) == r1.Reasons.x_centers, ...
    'the report lists each parameter with old / new text and the file''s reason');
check(isscalar(rep.Notes) && contains(rep.Notes, "nblocks"), 'an extra JSON entry overriding a loaded value is noted');
writeJsonFile(paramsFile, struct('schema', "ephys-ks4-params/1", ...
    'KS4', struct('x_centers', 2, 'artifact_threshold', "Inf", 'dmin', [], 'Th_universal', 8)));
S2 = S1;
S2.KS4.artifact_threshold = 500;
[S3, rep3] = EphysPipelineConfig.ks4ForProbe(S2, pf);
check(isinf(S3.KS4.artifact_threshold) && isempty(S3.KS4.dmin) && S3.KS4.Th_universal == 8 && S3.KS4.x_centers == 2 ...
    && S3.KS4.dminx == 17.32 && isequal(rep3.Changes.Parameter.', ["artifact_threshold" "dmin" "Th_universal" "x_centers"]) ...
    && rep3.Description == "" && all(rep3.Changes.Reason == ""), ...
    'a hand-written file loads only what it lists ("Inf", [] = blank), in parameter-spec order');
writeJsonFile(paramsFile, struct('schema', "ephys-ks4-params/1", 'KS4', struct('nblock', 1)));
idUnknown = errorId(@() EphysPipelineConfig.ks4ForProbe(S0, pf));
writeJsonFile(paramsFile, struct('schema', "something-else", 'KS4', struct('nblocks', 1)));
idSchema = errorId(@() EphysPipelineConfig.ks4ForProbe(S0, pf));
writeJsonFile(paramsFile, struct('schema', "ephys-ks4-params/1", 'KS4', struct('nblocks', "many")));
idValue = errorId(@() EphysPipelineConfig.ks4ForProbe(S0, pf));
check(strcmp(idUnknown, 'EphysPipelineConfig:BadParams') && strcmp(idSchema, 'EphysPipelineConfig:BadParams') ...
    && strcmp(idValue, 'EphysPipelineConfig:BadValue'), 'unknown names, another schema and a non-numeric value are refused');
probeDir = fullfile(here, 'probes');
shipped = dir(fullfile(probeDir, "*" + EphysPipelineConfig.KS4ParamsSuffix));
shipped = string({shipped.name});
loads = ~isempty(shipped);
for k = 1:numel(shipped)
    probeMap = fullfile(probeDir, extractBefore(shipped(k), EphysPipelineConfig.KS4ParamsSuffix) + ".json");
    try
        [~, rk] = EphysPipelineConfig.ks4ForProbe(S0, probeMap);
        loads = loads && isfile(probeMap) && height(rk.Changes) >= 1;
    catch
        loads = false;
    end
end
check(loads, 'every parameter file shipped in pipeline/probes belongs to a probe map and loads');

fprintf('\n== 4. signalOptions ==\n');
G = EphysPipelineConfig.defaults("Signals");
so = EphysPipelineConfig.signalOptions(G);
check(isequal(so.dataTypeOut, "LFP") && so.LFP_Fs == 1000 && ~isfield(so, 'LFP_bpLoHi') ...
    && ~isfield(so, 'keepAmpChannels') && so.labelField == "custom" && ~isfield(so, 'lineNames'), 'defaults -> LFP only, no filters');
G2 = G; G2.MUA = true; G2.SPIKE = true; G2.SPIKE_KeepOriginal = false; G2.LFP_HighpassOn = true; G2.LFP_LowpassOn = true;
G2.LFP_NotchOn = true; G2.LFP_NotchHz = "60, 120"; G2.KeepChannels = "1-4, 8"; G2.ChannelRemap = "4-1";
so = EphysPipelineConfig.signalOptions(G2);
check(isequal(so.dataTypeOut, ["LFP" "MUA" "SPIKE"]) && isequal(so.LFP_bpLoHi, [1 300]) && isequal(so.LFP_NotchHz, [60 120]) ...
    && so.SPIKE_Fs == 20000 && isequal(so.keepAmpChannels, [1 2 3 4 8]) && isequal(so.channelRemap, [4 3 2 1]), ...
    'all signals with filters, notch, keep list and descending remap');
G4 = G; G4.LFP = false; G4.AUX = true;
so = EphysPipelineConfig.signalOptions(G4);
check(isequal(so.dataTypeOut, "AUX") && ~isfield(so, 'LFP_Fs'), 'AUX alone -> dataTypeOut "AUX"');
errs = struct();
G3 = G; G3.LFP = false;                              errs.NoSignals       = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.BadMode = "manual";                       errs.BadList         = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.BadMode = "Manual"; G3.BadList = "5";     errs.BadMode         = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.BadMode = "auto"; G3.LFP = false; G3.MUA = true; errs.AutoBadNeedsLFP = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.BadMode = "auto"; G3.BadThreshold = 0;    errs.BadThreshold    = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.LFP_LowpassOn = true; G3.LFP_LowpassHz = 600; errs.LFPNyquist  = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.LFP_NotchOn = true; G3.LFP_NotchHz = "499"; errs.LFPNotch      = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.MUA = true; G3.MUA_bpLoHi = [5000 300];   errs.Band            = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.MUA = true; G3.MUA_IntegrationHz = 1500;  errs.MUAIntegration  = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.KeepChannels = "1, x";                    errs.IndexList       = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.LFP_NotchOn = true; G3.LFP_NotchHz = "60, -5"; errs.FreqList   = errorId(@() EphysPipelineConfig.signalOptions(G3));
G3 = G; G3.Suffix = "bad:name";                      errs.BadSuffix       = errorId(@() EphysPipelineConfig.signalOptions(G3));
allOk = true;
for fnm = string(fieldnames(errs)).'
    if ~strcmp(errs.(fnm), "EphysPipelineConfig:Signals" + fnm)
        allOk = false;
        fprintf(2, '    %s -> %s\n', fnm, errs.(fnm));
    end
end
check(allOk, 'every signalOptions error id is raised');
G3 = G; G3.BadMode = "none";
check(~isfield(EphysPipelineConfig.signalOptions(G3), 'badChannels'), 'BadMode "none": no bad channels');
G3 = G; G3.MUA = true; G3.MUA_bpLoHi = 300;
G4 = G; G4.SPIKE = true; G4.SPIKE_bpLoHi = 300;
check(strcmp(errorId(@() EphysPipelineConfig.signalOptions(G3)), 'EphysPipelineConfig:SignalsBand') ...
    && strcmp(errorId(@() EphysPipelineConfig.signalOptions(G4)), 'EphysPipelineConfig:SignalsBand'), ...
    'a one-number MUA_bpLoHi or SPIKE_bpLoHi is the Band error, not an index error');
G4 = G; G4.ExcludeHandling = "drop";
so = EphysPipelineConfig.signalOptions(G4, ExcludeChannels=[2 3], NumChannels=8);
check(isequal(so.keepAmpChannels, [1 4 5 6 7 8]), 'ExcludeHandling="drop" removes manifest exclusions');
G4.KeepChannels = "1-4";
so = EphysPipelineConfig.signalOptions(G4, ExcludeChannels=[2 3]);
check(isequal(so.keepAmpChannels, [1 4]), '"drop" intersects with an explicit keep list');
check(strcmp(errorId(@() EphysPipelineConfig.signalOptions(G4, ExcludeChannels=[1 2 3 4])), ...
    'EphysPipelineConfig:SignalsExcludeHandling'), 'dropping everything is an error');
G5 = G; G5.ExcludeHandling = "interpolate";
so = EphysPipelineConfig.signalOptions(G5, ExcludeChannels=[2 3]);
check(isequal(so.badChannels, [2 3]), 'ExcludeHandling="interpolate" makes them bad channels');
G5.BadMode = "manual"; G5.BadList = "5";
so = EphysPipelineConfig.signalOptions(G5, ExcludeChannels=[2 3]);
check(isequal(so.badChannels, [2 3 5]), '"interpolate" unions with a manual bad list');
G5.BadMode = "auto";
check(strcmp(errorId(@() EphysPipelineConfig.signalOptions(G5, ExcludeChannels=2)), ...
    'EphysPipelineConfig:SignalsExcludeHandling'), '"interpolate" + auto bad detection is refused');
so = EphysPipelineConfig.signalOptions(G5, ExcludeChannels=[]);
check(so.badChannels == -3, 'auto bad-channel threshold is encoded as a negative number');
G6 = G; G6.ChannelRemap = "8-1";
so = EphysPipelineConfig.signalOptions(G6, NumChannels=8);
msgRemap = "";
try
    EphysPipelineConfig.signalOptions(G6, BadChannels=5, NumChannels=8);
catch ME
    msgRemap = string(ME.identifier) + " " + string(ME.message);
end
check(isequal(so.channelRemap, 8:-1:1) && startsWith(msgRemap, "EphysPipelineConfig:SignalsChannelRemap ") ...
    && contains(msgRemap, "lists 8 but only 7 channel(s) are kept") && contains(msgRemap, "excluded channels 5"), ...
    'a channel remap past the channels kept once a bad one is dropped is an error that says so');

fprintf('\n== 5. detectOptions / spikeChannels / artifactConfig / exportOptions ==\n');
K = EphysPipelineConfig.defaults("Spikes");
d = EphysPipelineConfig.detectOptions(K);
check(~isfield(d, 'Threshold') && ~isfield(d, 'MaxChunkSamples') && ~isfield(d, 'EdgePadMs') ...
    && d.Filter && isequal(d.Band, [500 5000]) && d.ThresholdMethod == "mad" && ~d.Waveforms, ...
    'NaN autos are omitted from DetectOptions');
K.Threshold = 5; K.MaxChunkSamples = 2000;
d = EphysPipelineConfig.detectOptions(K);
check(d.Threshold == 5 && d.MaxChunkSamples == 2000, 'set values are forwarded');
check(~isfield(d, 'UseParallel') && ~isfield(d, 'MaxWorkers'), 'detectOptions carries no parallel options without a Parallel section');
dP = EphysPipelineConfig.detectOptions(K, struct('Enabled', true, 'MaxWorkers', NaN));
check(islogical(dP.UseParallel) && dP.UseParallel && ~isfield(dP, 'MaxWorkers'), ...
    'detectOptions(K, P) adds UseParallel and omits an automatic MaxWorkers');
po = EphysPipelineConfig.parallelOptions(struct('Enabled', true, 'MaxWorkers', 3));
check(po.UseParallel && po.MaxWorkers == 3 && isequal(fieldnames(EphysPipelineConfig.parallelOptions(struct())), {'UseParallel'}), ...
    'parallelOptions: UseParallel always, MaxWorkers only when set');
dsFake = struct('NumChannels', 6, 'ExcludeChannels', [2 5]);
K.Channels = "excludeManifest";
check(isequal(EphysPipelineConfig.spikeChannels(K, dsFake), [1 3 4 6]), 'excludeManifest channel selection');
K.Channels = "list"; K.ChannelList = "6-4";
check(isequal(EphysPipelineConfig.spikeChannels(K, dsFake), [6 5 4]), 'list channel selection');
K.Channels = "all";
check(isempty(EphysPipelineConfig.spikeChannels(K, dsFake)), 'all -> []');
A = EphysPipelineConfig.defaults("Artifacts"); A.Enabled = true; A.Filter = true; A.Threshold = 7;
Rf = EphysPipelineConfig.defaults("Reference"); Rf.Mode = "car"; Rf.BadHigh = 4;
ac = EphysPipelineConfig.artifactConfig(A, Rf);
check(isequal(sort(fieldnames(ac)), sort(fieldnames(EphysDataset.defaultArtifactConfig()))) ...
    && ac.Enabled && ac.Filter && ac.Threshold == 7 && ac.FilterCutoff == 300 ...
    && ac.Reference == "car" && ac.ReferenceBadLow == 0.3 && ac.ReferenceBadHigh == 4, ...
    'artifactConfig maps the Artifacts and Reference sections onto EphysDataset.ArtifactConfig');
check(strcmp(errorId(@() EphysPipelineConfig.artifactConfig(A)), 'MATLAB:minrhs'), ...
    'artifactConfig needs the Reference section too');
E = EphysPipelineConfig.defaults("Export"); E.IncludeUnits = false; E.Signals = "LFP";
E.NWB.Species = "Mus musculus"; E.NWB.PythonExe = "py.exe";
eo = EphysPipelineConfig.exportOptions(E);
check(islogical(eo.Units) && ~eo.Units && isequal(eo.Signals, "LFP") && eo.Events && eo.Trials && eo.Inspect ...
    && eo.PythonExe == "py.exe" && eo.Metadata.Species == "Mus musculus" && ~isfield(eo.Metadata, 'PythonExe') ...
    && ~any(isfield(eo, {'Detected', 'MatVersion', 'Validate', 'Behavior'})), ...
    'exportOptions for the NWB exporter (the default format)');
check(isequal(EphysPipelineConfig.exportOptions(E, "nwb"), eo) ...
    && startsWith(errorId(@() EphysPipelineConfig.exportOptions(E, "chronux")), 'MATLAB:validators'), ...
    'exportOptions takes the formats of ExportFormats only');

fprintf('\n== 6. validate ==\n');
cfg = EphysPipelineConfig();
iss = cfg.validate();
check(any(iss.Step == "project" & iss.Field == "Root" & iss.Severity == "error"), 'an empty root is an error');
cfg.Project.Root = root;
cfg.Spikes.Band = [5000 500];                         % invalid but the step is off
iss = cfg.validate();
check(~any(iss.Severity == "error") && any(iss.Field == "OutputRoot" & iss.Severity == "warning"), ...
    'disabled steps are not checked; missing output root warns');
cfg.Reference.BadHigh = 0.2;
iss = cfg.validate();
check(any(iss.Step == "reference" & iss.Field == "BadLow" & iss.Severity == "error"), ...
    'the Reference section is checked with every step off (BadHigh below BadLow)');
cfg.Reference.BadHigh = 2;
cfg.Parallel.MaxWorkers = 0;
iss = cfg.validate();
check(any(iss.Step == "parallel" & iss.Field == "MaxWorkers" & iss.Severity == "error"), 'MaxWorkers = 0 is an error');
cfg.Parallel.MaxWorkers = 2.5;
iss = cfg.validate();
check(any(iss.Step == "parallel" & iss.Field == "MaxWorkers" & iss.Severity == "error"), 'a fractional MaxWorkers is an error');
cfg.Parallel.MaxWorkers = NaN;
cfg.Parallel.Enabled = true;
iss = cfg.validate();
check(~any(iss.Step == "parallel" & iss.Severity == "error") ...
    && (license('test', 'Distrib_Computing_Toolbox') || any(iss.Step == "parallel" & iss.Severity == "warning")), ...
    'NaN MaxWorkers is fine; Parallel without the toolbox warns');
cfg.Parallel.Enabled = false;
cfg.Spikes.Enabled = true;
iss = cfg.validate();
check(any(iss.Step == "spikes" & iss.Field == "Band" & iss.Severity == "error"), 'enabled step settings are checked');
cfg.Spikes.Band = [500 5000];
cfg.Sorting.Enabled = true;
iss = cfg.validate();
check(any(iss.Step == "sorting" & iss.Field == "PythonExe" & iss.Severity == "error"), 'sorting needs PythonExe');
cfg.Sorting.PythonExe = "C:\nope\python.exe";
cfg.Export.Enabled = true;   % IncludeUnits: reads the sorted units
iss = cfg.validate();
check(any(iss.Step == "sorting" & iss.Field == "Execution" & iss.Severity == "error") ...
    && any(iss.Field == "PythonExe" & iss.Severity == "warning"), ...
    'background sorting feeding the sorted-unit consumers is an error; missing python warns');
cfg.Sorting.Execution = "blocking";
iss = cfg.validate();
check(~any(iss.Field == "Execution"), 'blocking sorting resolves the cross-step rule');
check(EphysPipelineConfig().Sorting.MaxConcurrent == 1 && ~any(iss.Field == "MaxConcurrent"), ...
    'one background Kilosort4 run at a time by default');
for bad = [0 1.5 Inf NaN]
    cfg.Sorting.MaxConcurrent = bad;
    iss = cfg.validate();
    check(any(iss.Step == "sorting" & iss.Field == "MaxConcurrent" & iss.Severity == "error"), ...
        sprintf('MaxConcurrent = %g is an error', bad));
end
cfg.Sorting.MaxConcurrent = 3;
check(~any(cfg.validate().Field == "MaxConcurrent"), 'MaxConcurrent = 3 is fine');
cfg.Sorting.MaxConcurrent = 1;
for bad = [60 -3 1.5 0]
    cfg.Sorting.KS4.nt = bad;
    iss = cfg.validate();
    check(any(iss.Step == "sorting" & iss.Field == "KS4.nt" & iss.Severity == "error"), ...
        sprintf('KS4.nt = %g is an error (must be a positive odd integer)', bad));
end
cfg.Sorting.KS4.nt = 61;
check(~any(cfg.validate().Field == "KS4.nt"), 'KS4.nt = 61 (default) is fine');
check(isempty(EphysPipelineConfig().Sorting.Devices) && ~any(cfg.validate().Field == "Devices"), ...
    'no GPUs listed by default (Kilosort4 picks its device)');
cfg.Sorting.Devices = ["cuda:0" "gpu1"];
iss = cfg.validate();
check(any(iss.Field == "Devices" & iss.Severity == "error" & contains(iss.Message, "gpu1")), ...
    'a device that is not a torch device is an error');
cfg.Sorting.Devices = ["cuda:0" "cuda:1"];
iss = cfg.validate();
check(any(iss.Field == "Devices" & iss.Severity == "warning" & contains(iss.Message, "first device, cuda:0")), ...
    'blocking runs with two devices: a warning that only the first is used');
cfg.Sorting.Execution = "background";
iss = cfg.validate();
check(any(iss.Field == "Devices" & iss.Severity == "warning" & contains(iss.Message, "cuda:1 stay(s) idle")), ...
    'more devices than runs at once: a warning naming the idle ones');
cfg.Sorting.MaxConcurrent = 2;
check(~any(cfg.validate().Field == "Devices") && ~any(cfg.validate().Field == "MaxConcurrent"), 'two devices, two runs at once: fine');
cfg.Sorting.Devices = string.empty(1, 0);
iss = cfg.validate();
check(any(iss.Step == "sorting" & iss.Field == "MaxConcurrent" & iss.Severity == "warning" ...
    & contains(iss.Message, "2 Kilosort4 runs at once all go on one GPU, Kilosort4's first") & contains(iss.Message, "CUDA out of memory")), ...
    'two runs at once and no device listed: a warning that they share Kilosort4''s first GPU');
cfg.Sorting.Devices = "cuda:1";
iss = cfg.validate();
check(any(iss.Field == "MaxConcurrent" & iss.Severity == "warning" & contains(iss.Message, "all go on one GPU, cuda:1")), ...
    'two runs at once and one device: a warning naming it');
cfg.Sorting.Devices = "cpu";
check(~any(cfg.validate().Field == "MaxConcurrent"), 'two runs at once on the CPU: no GPU warning');
cfg.Sorting.Devices = string.empty(1, 0);
cfg.Sorting.KS4ExtraJSON = '{"torch_device": "cpu"}';
check(~any(cfg.validate().Field == "MaxConcurrent"), 'nor with the extra settings'' torch_device on the CPU');
cfg.Sorting.KS4ExtraJSON = '{"torch_device": "cuda:0"}';
check(any(contains(cfg.validate().Message, "all go on one GPU, cuda:0")), 'the extra settings'' torch_device is the GPU named');
cfg.Sorting.KS4ExtraJSON = "";
cfg.Sorting.MaxConcurrent = 1;
check(~any(cfg.validate().Field == "MaxConcurrent"), 'one run at a time on one GPU: fine');
cfg.Sorting.MaxConcurrent = 3;
cfg.Sorting.Execution = "blocking";
check(~any(cfg.validate().Field == "MaxConcurrent"), 'blocking runs (one at a time): no GPU warning');
cfg.Sorting.Execution = "background";
cfg.Sorting.Devices = ["cuda:0" "cuda:1"];
cfg.Sorting.MaxConcurrent = 2;
cfg.Sorting.KS4ExtraJSON = '{"torch_device": "cuda:0"}';
iss = cfg.validate();
check(any(iss.Field == "Devices" & iss.Severity == "warning" & contains(iss.Message, "overrides torch_device")), ...
    'Devices next to a torch_device in the extra settings: a warning');
devFile = [tempname '.json'];
cfg.save(devFile);
cDev = EphysPipelineConfig.load(devFile);
delete(devFile);
check(isequal(cDev.Sorting.Devices, ["cuda:0" "cuda:1"]), 'Sorting.Devices survives a save and load');
cfg.Sorting.KS4ExtraJSON = "";
cfg.Sorting.Devices = string.empty(1, 0);
cfg.Sorting.Execution = "blocking";
cfg.Sorting.MaxConcurrent = 1;
cfg.save(devFile);
cDev = EphysPipelineConfig.load(devFile);
delete(devFile);
check(isequal(cDev.Sorting.Devices, string.empty(1, 0)), 'an empty Sorting.Devices survives a save and load');
check(~isfield(EphysPipelineConfig().Sorting, 'Engine') && ~isfield(EphysPipelineConfig().Sorting, 'SI'), ...
    'Kilosort4 is the only sorter: no Engine or SI settings');
cfg.Export.Enabled = true;
iss = cfg.validate();
check(any(iss.Step == "export" & iss.Field == "Formats" & iss.Severity == "error") ...
    && any(iss.Step == "export" & iss.Field == "Signals" & iss.Severity == "warning"), ...
    'export needs a format; warns when Signals is off');
cfg.Export.Formats = ["nwb" "bogus"];
iss = cfg.validate();
check(any(iss.Field == "Formats" & contains(iss.Message, "bogus")), 'unknown export format is reported');
cfg.Export.Formats = ["nwb" "chronux"];
iss = cfg.validate();
check(any(iss.Field == "Formats" & iss.Severity == "error" & contains(iss.Message, "chronux")), ...
    'a retired toolbox format set in code is an unknown format');
cfg.Export.Formats = "nwb";
check(isequal(cfg.enabledSteps(), ["probe" "sorting" "spikes" "export"]) && cfg.stepEnabled("probe") && ~cfg.stepEnabled("signals"), ...
    'enabledSteps / stepEnabled');
check(strcmp(errorId(@() cfg.stepSection("nope")), 'EphysPipelineConfig:BadStep'), 'unknown step errors');

cV = EphysPipelineConfig();
cV.Project.Root = root;
cV.Project.Selection = "List"; cV.Project.Datasets = ["a" "b"];   % would run every dataset
cV.Signals.Enabled = true; cV.Signals.BadMode = "Manual"; cV.Signals.BadList = "5";   % would interpolate nothing
iV = cV.validate(CheckPaths=false);
check(hasIssue(iV, "project", "Selection", "error") && hasIssue(iV, "signals", "BadMode", "error") ...
    && nnz(iV.Field == "BadMode") == 1, 'a misspelled Project.Selection or Signals.BadMode is an error');
cV.Project.Selection = "list"; cV.Signals.BadMode = "manual";
iV = cV.validate(CheckPaths=false);
check(~any(iV.Field == "Selection") && ~any(iV.Field == "BadMode"), 'spelled as documented, neither is reported');
cV.Signals.MUA = true; cV.Signals.MUA_bpLoHi = 300;
iV = cV.validate(CheckPaths=false);
check(any(iV.Step == "signals" & iV.Field == "Band" & contains(iV.Message, "MUA bandpass")), ...
    'a one-number Signals.MUA_bpLoHi is reported as the MUA band');
cV.Spikes.Enabled = true; cV.Spikes.Band = 500; cV.Spikes.WindowMs = 1;
iV = cV.validate(CheckPaths=false);
check(hasIssue(iV, "spikes", "Band", "error") && hasIssue(iV, "spikes", "WindowMs", "error"), ...
    'a one-number Spikes.Band or WindowMs is reported, naming the field');
cV.Spikes.Band = [300 3000 6000]; cV.Spikes.WindowMs = [-1 1 2];
iV = cV.validate(CheckPaths=false);
check(hasIssue(iV, "spikes", "Band", "error") && hasIssue(iV, "spikes", "WindowMs", "error"), ...
    'so is one of three numbers');

fprintf('\n== name tokens ==\n');
cfg = EphysPipelineConfig();
[v, n, ok] = parseNameTokens("SUBJ-ID-1245_260916_143015", cfg.Project.NamePattern);
check(ok && isequal(n, ["SubjectID" "Date" "Time"]) && isequal(v, ["SUBJ-ID-1245" "260916" "143015"]) ...
    && cfg.Project.TokenColumns == "SubjectID", 'the default pattern splits subject, yyMMdd, HHmmss; SubjectID is a column');
[v, ~, ok] = parseNameTokens("recA", cfg.Project.NamePattern);
check(~ok && isequal(v, ["" "" ""]), 'a non-matching name gives empty tokens');
cfgV = EphysPipelineConfig();
cfgV.Project.NamePattern = "{SubjectID}_{Date:yyMMdd}";
cfgV.Export.Enabled = true; cfgV.Export.IncludeUnits = true;
iss = cfgV.validate(CheckPaths=false);
check(any(iss.Field == "NamePattern" & iss.Severity == "error" & contains(iss.Message, "Time")), ...
    'steps reading sorted units need SubjectID, Date and Time tokens (they label the units)');
cfgV.Export.IncludeUnits = false;
iss = cfgV.validate(CheckPaths=false);
check(~any(iss.Field == "NamePattern"), 'without sorted units the pattern only feeds the dataset table');
[v, n, ok] = parseNameTokens("M7_rig(2)_260916_extra", "{Subject}_{Rig:rig\((\d)\)}_{Date:yyMMdd}*");
check(ok && isequal(n, ["Subject" "Rig" "Date"]) && isequal(v, ["M7" "rig(2)" "260916"]), ...
    'regex formats (inner groups do not shift tokens) and a trailing *');
check(strcmp(errorId(@() parseNameTokens("", "{a}_{a}")), 'parseNameTokens:BadPattern') ...
    && strcmp(errorId(@() parseNameTokens("", "{1x}")), 'parseNameTokens:BadPattern') ...
    && strcmp(errorId(@() parseNameTokens("", "{a")), 'parseNameTokens:BadPattern'), ...
    'duplicate / invalid / unclosed tokens error');
check(isequal(EphysPipelineConfig.parseTokenColumns(" Date; SubjectID,,Date "), ["Date" "SubjectID"]), ...
    'TokenColumns list text parses in order without repeats');
cfg.Project.TokenColumns = "SubjectID, Nope";
iss = cfg.validate(CheckPaths=false);
check(any(iss.Field == "TokenColumns" & iss.Severity == "warning" & contains(iss.Message, "Nope")), ...
    'a token column not in the pattern warns');
cfg.Project.NamePattern = "{bad";
iss = cfg.validate(CheckPaths=false);
check(any(iss.Field == "NamePattern" & iss.Severity == "error"), 'an invalid pattern is a validation error');
cfg.Project.NewDatasetTags = ["ok" "bad tag!"];
iss = cfg.validate(CheckPaths=false);
check(any(iss.Field == "NewDatasetTags" & iss.Severity == "warning" & contains(iss.Message, "bad tag!")), ...
    'a tag for new datasets that is no tag warns (a scan leaves it out)');
cfg.Project.NewDatasetTags = "t" + (1:13);
iss = cfg.validate(CheckPaths=false);
check(any(iss.Field == "NewDatasetTags" & iss.Severity == "warning" & contains(iss.Message, "1 over the limit")), ...
    'more tags for new datasets than TagSet.MaxTags warns');
cfg.Project.NewDatasetTags = "pilot";
check(~any(cfg.validate(CheckPaths=false).Field == "NewDatasetTags"), 'valid tags for new datasets: no issue');

fprintf('\n== 7. ICA denoising ==\n');
% The ICA section: EphysDataset.defaultICA is its one source; a setting, not a step.
dI = EphysDataset.defaultICA();
cI = EphysPipelineConfig();
check(isequaln(EphysPipelineConfig.defaults("ICA"), dI) && isequaln(cI.ICA, dI) && ~cI.ICA.Enabled ...
    && any(EphysPipelineConfig.Sections == "ICA") && ~cI.isStep("ica") ...
    && find(EphysPipelineConfig.Sections == "ICA") == find(EphysPipelineConfig.Sections == "Reference") + 1, ...
    'the ICA section (a setting, after Reference) equals EphysDataset.defaultICA, field for field, and is off');
check(isequal(fieldnames(EphysPipelineConfig.defaults("ICA")), fieldnames(dI)), ...
    'the ICA section has the dataset defaults'' fields in the same order');
G0 = EphysPipelineConfig.defaults("Signals");
fG = fieldnames(G0);
check(G0.LFP_ICA && G0.MUA_ICA && G0.SPIKE_ICA && G0.CSD_ICA ...
    && find(strcmp(fG, 'LFP_ICA')) == find(strcmp(fG, 'CSD_Reference')) + 1 ...
    && find(strcmp(fG, 'CSD_ICA')) == find(strcmp(fG, 'CSD_Reference')) + 4, ...
    'Signals.LFP_ICA / MUA_ICA / SPIKE_ICA / CSD_ICA are on by default, after the <TYPE>_Reference fields');
cI.ICA = struct('Enabled', "true", 'Method', "rica", 'NumComponents', "12", 'FitSamples', "100000", ...
    'Suggest_Breadth', "NaN", 'Suggest_Kurtosis', "5");
check(cI.ICA.Enabled && cI.ICA.Method == "rica" && cI.ICA.NumComponents == 12 && cI.ICA.FitSamples == 1e5 ...
    && isnan(cI.ICA.Suggest_Breadth) && cI.ICA.Suggest_Kurtosis == 5 && cI.ICA.FitSegmentSec == dI.FitSegmentSec, ...
    'a partial ICA section is coerced and completed');
cI.ICA.NumComponents = NaN; cI.ICA.Suggest_CarCorr = NaN; cI.ICA.Suggest_ArtifactRatio = 3; cI.ICA.Selection = "auto";
cI.Signals.MUA_ICA = false;
fI = fullfile(root, 'ica.json');
cI = cI.save(fI);
cI2 = EphysPipelineConfig.load(fI);
check(cI2.isequalConfig(cI) && isequaln(cI2.ICA, cI.ICA) && isnan(cI2.ICA.NumComponents) && isnan(cI2.ICA.Suggest_CarCorr) ...
    && cI2.ICA.Suggest_ArtifactRatio == 3 && cI2.ICA.Selection == "auto" && ~cI2.Signals.MUA_ICA && cI2.Signals.LFP_ICA ...
    && isempty(cI2.LoadWarnings), 'the ICA section and the Signals ICA ticks round-trip through JSON exactly (NaN included)');
sOld = cI.toStruct();
sOld = rmfield(sOld, 'ICA');
sOld.Signals = rmfield(sOld.Signals, {'LFP_ICA', 'MUA_ICA', 'SPIKE_ICA'});
cOld = EphysPipelineConfig.fromStruct(sOld);
check(isequaln(cOld.ICA, dI) && cOld.Signals.LFP_ICA && cOld.Signals.MUA_ICA && cOld.Signals.SPIKE_ICA && isempty(cOld.LoadWarnings), ...
    'an older config without the ICA section or the Signals ICA ticks loads with the defaults, without a warning');
[~, unkI] = EphysPipelineConfig.normalizeSection("ICA", struct('Method', "rica", 'Bogus', 1));
check(isequal(unkI, "ICA.Bogus"), 'an unknown ICA field is reported by normalizeSection');

% artifactConfig: the optional third argument
A0 = EphysPipelineConfig.defaults("Artifacts"); R0 = EphysPipelineConfig.defaults("Reference");
acDef = EphysDataset.defaultArtifactConfig();
ac2 = EphysPipelineConfig.artifactConfig(A0, R0);
Ix = dI; Ix.Enabled = true; Ix.Method = "rica"; Ix.Selection = "auto"; Ix.LineHz = 50;
ac3 = EphysPipelineConfig.artifactConfig(A0, R0, Ix);
check(isequaln(ac2.ICA, acDef.ICA) && isequaln(ac2, EphysPipelineConfig.artifactConfig(A0, R0)) ...
    && ~ac2.ICA.Enabled && isequaln(ac3.ICA, Ix) && ac3.ICA.LineHz == 50 ...
    && isequal(fieldnames(ac3), fieldnames(ac2)) && ac3.Reference == ac2.Reference, ...
    'artifactConfig: two arguments leave the dataset default ICA; the third sets ArtifactConfig.ICA');
ac3p = EphysPipelineConfig.artifactConfig(A0, R0, struct('Enabled', true));
check(ac3p.ICA.Enabled && ac3p.ICA.Method == dI.Method && ac3p.ICA.FitSamples == dI.FitSamples, ...
    'artifactConfig: a partial ICA section is completed');

% signalOptions: icaSignals
Gi = EphysPipelineConfig.defaults("Signals"); Gi.LFP = true; Gi.MUA = true; Gi.SPIKE = true;
check(isequal(EphysPipelineConfig.signalOptions(Gi).icaSignals, ["LFP" "MUA" "SPIKE"]) ...
    && isequal(EphysPipelineConfig.signalOptions(EphysPipelineConfig.defaults("Signals")).icaSignals, "LFP"), ...
    'signalOptions.icaSignals: the ticked signals, all ticked for ICA by default');
Gi.MUA_ICA = false;
check(isequal(EphysPipelineConfig.signalOptions(Gi).icaSignals, ["LFP" "SPIKE"]), 'signalOptions.icaSignals leaves out a type not ticked for ICA');
Gi.LFP_ICA = false; Gi.SPIKE_ICA = false;
sIc = EphysPipelineConfig.signalOptions(Gi);
check(isfield(sIc, 'icaSignals') && isempty(sIc.icaSignals) && isequal(sIc.dataTypeOut, ["LFP" "MUA" "SPIKE"]), ...
    'signalOptions.icaSignals is set, and empty, when no derived signal is ticked for ICA');
Gi = EphysPipelineConfig.defaults("Signals"); Gi.LFP = false; Gi.SPIKE = true; Gi.AUX = true;
check(isequal(EphysPipelineConfig.signalOptions(Gi).icaSignals, "SPIKE"), 'signalOptions.icaSignals: a type that is not derived is not listed (AUX never is)');

% validate
    function tf = hasIssue(iss, step, field, sev)
        tf = any(iss.Step == step & iss.Field == field & iss.Severity == sev);
    end
cV = EphysPipelineConfig(); cV.Project.Root = root;
check(~any(startsWith(cV.validate(CheckPaths=false).Field, "ICA")) && ~any(cV.validate(CheckPaths=false).Field == "LFP_ICA"), ...
    'ICA off, at its defaults: validate has nothing to say about it');
bad = {'Method', "ica"; 'NumComponents', 0; 'NumComponents', 2.5; 'NumComponents', -3; 'NumComponents', Inf; ...
       'FitHighpassHz', -1; 'FitHighpassHz', Inf; 'FitHighpassHz', NaN; ...
       'FitLowpassHz', -1; 'FitLowpassHz', Inf; 'FitLowpassHz', NaN; 'FitLowpassHz', 0.5; 'FitLowpassHz', 1; ...
       'FitSegmentSec', 0; 'FitSegmentSec', NaN; 'FitSamples', 0; 'FitSamples', 10.5; 'FitSamples', NaN; 'FitSamples', Inf; ...
       'Tolerance', 0; 'Tolerance', -1e-7; 'Tolerance', Inf; ...
       'MaxIterations', 0; 'MaxIterations', 2.5; 'MaxIterations', -100; 'MaxIterations', Inf; ...
       'Device', "tpu"; 'Device', "GPU"; 'Groups', "shanks"; 'Groups', "All"; ...
       'TaperUm', -1; 'TaperUm', Inf; 'TaperUm', NaN; ...
       'Selection', "semi"; 'LineHz', 0; 'LineHz', NaN; ...
       'Suggest_Breadth', 0; 'Suggest_Breadth', 1.5; 'Suggest_CarCorr', -0.1; 'Suggest_CarCorr', 2; ...
       'Suggest_LineRatio', 0; 'Suggest_LineRatio', -1; 'Suggest_LineRatio', Inf; ...
       'Suggest_Kurtosis', Inf; 'Suggest_Kurtosis', -Inf; 'Suggest_ArtifactRatio', 0; 'Suggest_ArtifactRatio', Inf};
allBad = true;
for k = 1:size(bad, 1)
    cB = cV; cB.ICA.(bad{k, 1}) = bad{k, 2};   % checked with ICA off too (a hand-edited file)
    allBad = allBad && hasIssue(cB.validate(CheckPaths=false), "reference", "ICA." + string(bad{k, 1}), "error");
end
check(allBad, 'validate: each ICA setting out of range is an error (reference step, Field "ICA.<name>")');
okVals = {'NumComponents', NaN; 'NumComponents', 8; 'FitHighpassHz', 0; 'FitLowpassHz', 0; 'FitLowpassHz', 300; ...
          'Method', "rica"; 'Selection', "auto"; 'FitSamples', 5000; ...
          'Tolerance', NaN; 'Tolerance', 1e-5; 'MaxIterations', NaN; 'MaxIterations', 1; 'MaxIterations', 2000; ...
          'KeepUnconverged', true; 'KeepUnconverged', false; ...
          'Device', "cpu"; 'Device', "gpu"; 'Groups', "all"; 'Groups', "shank"; 'TaperUm', 0; 'TaperUm', 75; ...
          'Suggest_Breadth', NaN; 'Suggest_Breadth', 1; 'Suggest_CarCorr', 0; 'Suggest_CarCorr', NaN; 'Suggest_LineRatio', NaN; ...
          'Suggest_Kurtosis', NaN; 'Suggest_Kurtosis', -2; 'Suggest_ArtifactRatio', NaN; 'Suggest_ArtifactRatio', 2};
noneBad = true;
for k = 1:size(okVals, 1)
    cB = cV; cB.ICA.(okVals{k, 1}) = okVals{k, 2};
    noneBad = noneBad && ~any(startsWith(cB.validate(CheckPaths=false).Field, "ICA."));
end
check(noneBad, 'validate: NaN (rule off), the boundaries and ordinary values of the ICA settings are accepted');
cL = cV; cL.ICA.FitHighpassHz = 0; cL.ICA.FitLowpassHz = 0.5;      % a low-pass alone may be below the default high-pass
cL2 = cV; cL2.ICA.FitHighpassHz = 300; cL2.ICA.FitLowpassHz = 300;  % a band of nothing
iL2 = cL2.validate(CheckPaths=false);
aL = EphysPipelineConfig.artifactConfig(cL.Artifacts, cL.Reference, cL.ICA).ICA;
check(cV.ICA.FitLowpassHz == 0 && ~any(startsWith(cL.validate(CheckPaths=false).Field, "ICA.")) ...
    && hasIssue(iL2, "reference", "ICA.FitLowpassHz", "error") && ~any(iL2.Field == "ICA.FitHighpassHz") ...
    && contains(iL2.Message(iL2.Field == "ICA.FitLowpassHz"), "above ICA.FitHighpassHz") && aL.FitLowpassHz == 0.5, ...
    ['ICA.FitLowpassHz: 0 (none) by default; a low-pass alone (FitHighpassHz 0) at any frequency is accepted, one ' ...
     'not above the high-pass is an error on FitLowpassHz (the band is empty); carried onto ArtifactConfig.ICA']);
cK = cV; cK.ICA.KeepUnconverged = "true";
cK2 = cV; cK2.ICA.KeepUnconverged = 0;
check(~cV.ICA.KeepUnconverged && islogical(cV.ICA.KeepUnconverged) && isequal(cK.ICA.KeepUnconverged, true) ...
    && isequal(cK2.ICA.KeepUnconverged, false) ...
    && EphysPipelineConfig.artifactConfig(cK.Artifacts, cK.Reference, cK.ICA).ICA.KeepUnconverged, ...
    ['ICA.KeepUnconverged: false by default, logical whatever it is given as ("true", 0), and carried onto the ' ...
     'datasets'' ArtifactConfig.ICA']);
cG = cV; cG.ICA.Groups = 'shank'; cG.ICA.TaperUm = 40;
aG = EphysPipelineConfig.artifactConfig(cG.Artifacts, cG.Reference, cG.ICA).ICA;
check(cV.ICA.Groups == "all" && cV.ICA.TaperUm == 0 && isstring(cG.ICA.Groups) && aG.Groups == "shank" && aG.TaperUm == 40, ...
    ['ICA.Groups "all" and ICA.TaperUm 0 (no taper) by default; Groups a string whatever it is given as, and both ' ...
     'carried onto the datasets'' ArtifactConfig.ICA']);

% The package the method needs, only when ICA is on. Written to hold with or without it.
havePicard = usePicard();
haveRica = ~isempty(which('rica'));
cP = cV; cP.ICA.Enabled = true; cP.ICA.Method = "picard";
iP = cP.validate(CheckPaths=false);
mP = iP.Message(iP.Step == "reference" & iP.Field == "ICA.Method" & iP.Severity == "error");
check(havePicard == isempty(mP) && (havePicard || (isscalar(mP) && contains(mP, "matlab_octave") && contains(mP, "PICARD_DIR"))), ...
    'validate: ICA on with "picard" is an error naming matlab_octave and PICARD_DIR, unless usePicard finds it');
cP.ICA.Enabled = false;
check(~hasIssue(cP.validate(CheckPaths=false), "reference", "ICA.Method", "error"), 'validate: with ICA off the missing Picard package is no problem');
cRi = cV; cRi.ICA.Enabled = true; cRi.ICA.Method = "rica";
iRi = cRi.validate(CheckPaths=false);
mRi = iRi.Message(iRi.Step == "reference" & iRi.Field == "ICA.Method" & iRi.Severity == "error");
check(haveRica == isempty(mRi) && (haveRica || (isscalar(mRi) && contains(mRi, "Statistics and Machine Learning Toolbox"))), ...
    'validate: ICA on with "rica" is an error naming the Statistics and Machine Learning Toolbox, unless rica is on the path');

% Device "gpu": a warning with RICA (it fits on the CPU), and without a GPU MATLAB can use; nothing with ICA off
cDv = cV; cDv.ICA.Enabled = true; cDv.ICA.Method = "picard"; cDv.ICA.Device = "gpu";
iDv = cDv.validate(CheckPaths=false);
mDv = iDv.Message(iDv.Step == "reference" & iDv.Field == "ICA.Device" & iDv.Severity == "warning");
haveGPU = canUseGPU();
check(~hasIssue(iDv, "reference", "ICA.Device", "error") && (haveGPU == isempty(mDv)) ...
    && (haveGPU || (isscalar(mDv) && contains(mDv, "Parallel Computing Toolbox"))), ...
    sprintf(['validate: ICA on with Device "gpu" and Picard: a warning naming the Parallel Computing Toolbox only ' ...
     'when MATLAB finds no GPU it can use (canUseGPU %d here)'], haveGPU));
cDv.ICA.Method = "rica";
iDv = cDv.validate(CheckPaths=false);
mDv = iDv.Message(iDv.Step == "reference" & iDv.Field == "ICA.Device" & iDv.Severity == "warning");
check(isscalar(mDv) && contains(mDv, "RICA fits on the CPU"), 'validate: Device "gpu" with RICA is a warning (RICA fits on the CPU)');
cDv.ICA.Enabled = false;
check(~any(cDv.validate(CheckPaths=false).Field == "ICA.Device"), 'validate: Device "gpu" with ICA off says nothing');

% selection "auto" with every rule off
cAu = cRi; cAu.ICA.Selection = "auto";
cAu.ICA.Suggest_Breadth = NaN; cAu.ICA.Suggest_LineRatio = NaN; cAu.ICA.Suggest_Kurtosis = NaN; cAu.ICA.Suggest_ArtifactRatio = NaN;
check(hasIssue(cAu.validate(CheckPaths=false), "reference", "ICA.Selection", "warning"), ...
    'validate: Selection "auto" with every rule off (Breadth, LineRatio, Kurtosis, ArtifactRatio NaN) is a warning');
cAu.ICA.Suggest_Breadth = 0.8; cAu.ICA.Suggest_CarCorr = NaN;
check(hasIssue(cAu.validate(CheckPaths=false), "reference", "ICA.Selection", "warning"), ...
    'validate: the global rule is off when CarCorr is NaN, whatever Breadth is');
cAu.ICA.Suggest_LineRatio = 10;
check(~hasIssue(cAu.validate(CheckPaths=false), "reference", "ICA.Selection", "warning"), ...
    'validate: one rule on is enough for "auto"');
cAu.ICA.Suggest_LineRatio = NaN; cAu.ICA.Suggest_CarCorr = 0.8; cAu.ICA.Selection = "manual"; cAu.ICA.Suggest_Breadth = NaN;
check(~hasIssue(cAu.validate(CheckPaths=false), "reference", "ICA.Selection", "warning"), 'validate: "manual" selection has no rules to warn about');

% Signals step with ICA on, none of the derived signals ticked for it
cSg = cRi; cSg.Signals.Enabled = true; cSg.Signals.LFP = true; cSg.Signals.MUA = true; cSg.Signals.SPIKE = false;
cSg.Signals.LFP_ICA = false; cSg.Signals.MUA_ICA = false; cSg.Signals.SPIKE_ICA = true;
iSg = cSg.validate(CheckPaths=false);
check(hasIssue(iSg, "signals", "LFP_ICA", "warning") && contains(iSg.Message(iSg.Field == "LFP_ICA"), "other reads still take it"), ...
    'validate: Signals on, ICA on and none of the derived signals ticked for it is a warning (the other reads still take it)');
cSg.Signals.MUA_ICA = true;
check(~hasIssue(cSg.validate(CheckPaths=false), "signals", "LFP_ICA", "warning"), 'validate: one derived signal ticked for ICA, no warning');
cSg.Signals.MUA_ICA = false; cSg.ICA.Enabled = false;
check(~hasIssue(cSg.validate(CheckPaths=false), "signals", "LFP_ICA", "warning"), 'validate: ICA off, no warning about the Signals ticks');
cSg.ICA.Enabled = true; cSg.Signals.Enabled = false;
check(~hasIssue(cSg.validate(CheckPaths=false), "signals", "LFP_ICA", "warning"), 'validate: Signals step off, no warning about the Signals ticks');

fprintf('\n== 8. the CSD ==\n');
Gd = EphysPipelineConfig.defaults("Signals");
fGd = string(fieldnames(Gd));
csdNames = fGd(fGd == "CSD" | startsWith(fGd, "CSD_"));
check(~Gd.CSD && ~Gd.CSD_Overwrite && ~Gd.CSD_Reference && Gd.CSD_ICA && Gd.CSD_Fs == 1000 && Gd.CSD_Method == "spline" ...
    && Gd.CSD_Grid == "sites" && Gd.CSD_KRs == "" && numel(csdNames) > 20, ...
    'Signals.CSD is off by default; CSD_Reference off, CSD_ICA on, its own rate (1000 Hz) and the estimator''s settings');
check(isequal(EphysPipelineConfig.signalTypes(Gd), "LFP") ...
    && isequal(EphysPipelineConfig.signalTypes(setfield(setfield(Gd, 'CSD', true), 'AUX', true)), ["LFP" "AUX" "CSD"]) ...
    && isequal(EphysPipelineConfig.signalTypes(rmfield(setfield(Gd, 'MUA', true), cellstr(csdNames))), ["LFP" "MUA"]), ...
    'signalTypes: the ticked types in the order of the files (CSD last); a section without the CSD''s fields has none');
G0 = rmfield(Gd, cellstr(csdNames));
check(isequal(EphysPipelineConfig.signalOptions(Gd), EphysPipelineConfig.signalOptions(G0)) ...
    && ~any(startsWith(string(fieldnames(EphysPipelineConfig.signalOptions(Gd))), ["CSD" "csd"])), ...
    'CSD off: signalOptions are those of a Signals section without any CSD field (nothing of the CSD is set)');
lo = EphysPipelineConfig.normalizeSection("Signals", struct('Overwrite', true));
check(lo.CSD_Overwrite && lo.LFP_Overwrite, 'the legacy Signals.Overwrite = true sets CSD_Overwrite too');
if exist('csdOptions', 'file') == 2
    Gc = Gd; Gc.CSD = true; Gc.CSD_Fs = 500; Gc.CSD_HighpassOn = true; Gc.CSD_HighpassHz = 2;
    Gc.CSD_NotchOn = true; Gc.CSD_NotchHz = "60"; Gc.CSD_NotchBW = 3; Gc.CSD_Reference = true;
    Gc.CSD_Method = "kcsd"; Gc.CSD_KRs = "0.1, 0.2 0.4"; Gc.CSD_KLambdas = "1e-6, 1e-5";
    sc = EphysPipelineConfig.signalOptions(Gc);
    check(isequal(sc.dataTypeOut, ["LFP" "CSD"]) && isequal(sc.referenceSignals, "CSD") && isequal(sc.icaSignals, ["LFP" "CSD"]) ...
        && sc.CSD_Fs == 500 && isequal(sc.CSD_bpLoHi, [2 Inf]) && sc.CSD_NotchHz == 60 && sc.CSD_NotchBW == 3 ...
        && sc.LFP_Fs == 1000 && ~isfield(sc, 'LFP_bpLoHi'), ...
        'CSD on: its own rate and filters as the LFP''s from its own fields; its reference and ICA ticks');
    check(isstruct(sc.csd) && sc.csd.Method == "kcsd" && isequal(sc.csd.KRs, [0.1 0.2 0.4]) && isequal(sc.csd.KLambdas, [1e-6 1e-5]) ...
        && isequaln(sc.csd, csdOptions(sc.csd)) && ~any(startsWith(string(fieldnames(sc.csd)), "CSD")) ...
        && ~any(contains(lower(string(fieldnames(sc.csd))), ["folder" "python"])), ...
        'csd: the estimator''s options without the prefix, the list texts as numbers, as csdOptions fills them (no machine settings)');
    Ga = Gd; Ga.LFP = false; Ga.CSD = true; Ga.BadMode = "auto";
    errC = struct();
    errC.AutoBadNeedsLFP = errorId(@() EphysPipelineConfig.signalOptions(Ga));
    Ge = Gd; Ge.CSD = true; Ge.CSD_LowpassOn = true; Ge.CSD_LowpassHz = 600;
    errC.CSDNyquist = errorId(@() EphysPipelineConfig.signalOptions(Ge));
    Ge = Gd; Ge.CSD = true; Ge.CSD_NotchOn = true; Ge.CSD_NotchHz = "499";
    errC.CSDNotch = errorId(@() EphysPipelineConfig.signalOptions(Ge));
    Ge = Gd; Ge.CSD = true; Ge.CSD_KRs = "0.1, x";
    errC.CSD_KRs = errorId(@() EphysPipelineConfig.signalOptions(Ge));
    Ge = Gd; Ge.CSD = true; Ge.CSD_KLambdas = "-1";
    errC.CSD_KLambdas = errorId(@() EphysPipelineConfig.signalOptions(Ge));
    allC = true;
    for fnm = string(fieldnames(errC)).'
        if ~strcmp(errC.(fnm), "EphysPipelineConfig:Signals" + fnm)
            allC = false;
            fprintf(2, '    %s -> %s\n', fnm, errC.(fnm));
        end
    end
    check(allC, 'the CSD''s signalOptions errors (BadMode "auto" still needs the LFP; filters at CSD_Fs; the list texts)');
    Ge = Gd; Ge.CSD = true; Ge.CSD_Method = "nope";
    check(startsWith(errorId(@() EphysPipelineConfig.signalOptions(Ge)), 'EphysPipelineConfig:SignalsCSD'), ...
        'a value csdOptions refuses comes as EphysPipelineConfig:SignalsCSD_<id>');
    cC = EphysPipelineConfig(); cC.Project.Root = root; cC.Signals.Enabled = true; cC.Signals.CSD = true;
    cC.Signals.CSD_Method = "nope";
    iC = cC.validate(CheckPaths=false);
    check(any(iC.Step == "signals" & startsWith(iC.Field, "CSD") & iC.Severity == "error"), ...
        'validate: an estimator option csdOptions refuses is an error row on a CSD field');
    cC.Signals.CSD_Method = "spline"; cC.Signals.CSD_Fs = 0;
    check(hasIssue(cC.validate(CheckPaths=false), "signals", "CSD_Fs", "error"), 'validate: CSD_Fs must be positive');
    cC.Signals.CSD_Fs = 1000; cC.ICA.Enabled = true; cC.ICA.Method = "rica";
    cC.Signals.LFP = false; cC.Signals.CSD_ICA = false;
    check(hasIssue(cC.validate(CheckPaths=false), "signals", "LFP_ICA", "warning"), ...
        'validate: ICA on and the CSD alone not ticked for it is the "none ticked" warning');
    cC.Signals.CSD_ICA = true;
    check(~hasIssue(cC.validate(CheckPaths=false), "signals", "LFP_ICA", "warning"), 'validate: the CSD ticked for ICA, no warning');
else
    fprintf('  (CSD on: skipped, no csdOptions)\n');
end
cT = EphysPipelineConfig(); cT.Signals.CSD = true; cT.Signals.CSD_Fs = 500;
tcC = EphysPipelineConfig.trialConfig(cT);
cT.Signals.CSD = false;
tc0 = EphysPipelineConfig.trialConfig(cT);
check(tcC.SignalFs.CSD == 500 && tcC.SignalFs.LFP == 1000 && ~isfield(tc0.SignalFs, 'CSD'), ...
    'trialConfig: SignalFs holds the CSD''s rate while it is on (the pairing''s TrialOnsetSample_CSD), nothing of it while off');
cR = EphysPipelineConfig(); cR.Signals.CSD = true; cR.Signals.CSD_KRs = "0.1, 0.3"; cR.Signals.CSD_StepUm = 10;
fR = fullfile(root, 'csd_roundtrip.json');
cR.save(fR);
cR2 = EphysPipelineConfig.load(fR);
check(cR2.isequalConfig(cR) && cR2.Signals.CSD && cR2.Signals.CSD_KRs == "0.1, 0.3" && isnan(cR2.Signals.CSD_CondTop), ...
    'the CSD''s fields survive a save / load round trip (NaN included)');

fprintf('\n== 9. the line noise and the denoise order ==\n');
c9 = EphysPipelineConfig();
check(~c9.LineNoise.Enabled && isequal(c9.Denoise.Order, EphysDataset.DefaultDenoiseOrder) ...
    && isequal(c9.Denoise.Order, ["LineNoise" "ICA" "Reference" "Detection"]) && ismember("LineNoise", c9.Sections) && ismember("Denoise", c9.Sections), ...
    'defaults: the line noise off, the order line noise, ICA, reference, then the detection; both are sections');
old3 = EphysPipelineConfig.fromStruct(struct('Denoise', struct('Order', ["Reference" "ICA" "LineNoise"])));
check(isequal(old3.Denoise.Order, ["Reference" "ICA" "LineNoise" "Detection"]) && isempty(old3.LoadWarnings), ...
    'a config saved with the three denoising steps alone loads with Detection last (where the detection read then)');
old9 = EphysPipelineConfig.fromStruct(struct('Signals', struct('Enabled', true, 'LineNoise', struct('Enabled', true, 'Hz', 50))));
check(old9.LineNoise.Enabled && old9.LineNoise.Hz == 50 && isequal(old9.LineNoise.Harmonics, 1:3) ...
    && ~isfield(old9.Signals, 'LineNoise') && old9.Signals.Enabled && isempty(old9.LoadWarnings), ...
    'a saved config with Signals.LineNoise loads it into the LineNoise section, without a load warning');
both9 = EphysPipelineConfig.fromStruct(struct('LineNoise', struct('Hz', 55), ...
    'Signals', struct('LineNoise', struct('Enabled', true, 'Hz', 50))));
check(both9.LineNoise.Hz == 55 && ~both9.LineNoise.Enabled, 'a LineNoise section saved beside the old field wins');
c9.LineNoise.Enabled = true; c9.LineNoise.Hz = 50; c9.LineNoise.Harmonics = [1 3 5];
c9.Denoise.Order = ["Reference" "LineNoise" "Detection" "ICA"];
f9 = fullfile(root, 'denoise_roundtrip.json');
c9.save(f9);
r9 = EphysPipelineConfig.load(f9);
check(r9.isequalConfig(c9) && r9.LineNoise.Enabled && isequal(r9.LineNoise.Harmonics, [1 3 5]) ...
    && isequal(r9.Denoise.Order, ["Reference" "LineNoise" "Detection" "ICA"]) && isempty(r9.LoadWarnings), ...
    'the LineNoise and Denoise sections survive a save / load round trip, Detection''s place included');
a9 = EphysPipelineConfig.artifactConfig(c9.Artifacts, c9.Reference, c9.ICA, c9.LineNoise, c9.Denoise);
a3 = EphysPipelineConfig.artifactConfig(c9.Artifacts, c9.Reference, c9.ICA);
check(a9.LineNoise.Enabled && a9.LineNoise.Hz == 50 && isequal(a9.DenoiseOrder, ["Reference" "LineNoise" "Detection" "ICA"]) ...
    && ~a3.LineNoise.Enabled && isequal(a3.DenoiseOrder, EphysDataset.DefaultDenoiseOrder), ...
    'artifactConfig(A, R, I, L, D): the line noise and the order onto the dataset''s ArtifactConfig; without them, the defaults');
c9t = c9; c9t.Denoise.Order = ["Reference" "LineNoise" "ICA"];
check(~hasIssue(c9.validate(CheckPaths=false), "reference", "Denoise.Order", "error") ...
    && ~hasIssue(c9t.validate(CheckPaths=false), "reference", "Denoise.Order", "error"), ...
    'validate: any order of the four steps, or of the three denoising steps alone');
c9b = c9; c9b.Denoise.Order = ["ICA" "ICA" "Reference"];
c9c = c9; c9c.LineNoise.Harmonics = 0;
c9d = c9; c9d.LineNoise.Tracking = "global";
c9e = c9; c9e.LineNoise.Enabled = false; c9e.LineNoise.Hz = -1;
check(hasIssue(c9b.validate(CheckPaths=false), "reference", "Denoise.Order", "error") ...
    && hasIssue(c9c.validate(CheckPaths=false), "reference", "LineNoise.Harmonics", "error") ...
    && hasIssue(c9d.validate(CheckPaths=false), "reference", "LineNoise.Tracking", "warning") ...
    && ~any(startsWith(c9e.validate(CheckPaths=false).Field, "LineNoise.")), ...
    ['validate: an order that is not the steps each once is an error; a harmonic below 1 an error; ' ...
     'Tracking "global" a warning; nothing of the line noise while it is off']);
d9 = c9; d9.Denoise.Order = EphysDataset.DenoiseSteps;   % the default order
k9 = @(c) EphysDataset.denoiseOrderKey(EphysPipelineConfig.artifactConfig(c.Artifacts, c.Reference, c.ICA, c.LineNoise, c.Denoise));
c9.Reference.Mode = "car"; d9.Reference.Mode = "car";
check(k9(d9) == "" && k9(c9) == "Reference>LineNoise", ...
    'denoiseOrderKey: "" in the default order; the steps that act, in their order, otherwise');
e9 = c9; e9.Reference.Mode = "none";   % only the line noise acts: the order changes no read
check(k9(e9) == "", 'denoiseOrderKey: "" while one step acts, whatever the order');
fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysPipelineConfig:Failures', '%d checks failed.', nFail);
end
end
