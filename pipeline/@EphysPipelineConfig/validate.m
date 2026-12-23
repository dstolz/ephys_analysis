function issues = validate(obj, opts)
%validate  Check the config for problems, enabled steps only.
%   ISSUES = cfg.validate() returns a table (Step, Field, Severity, Message)
%   with Severity "error" (the run cannot start) or "warning". Project,
%   Acquisition, Parallel, Probe, Reference, ICA, LineNoise (while it is
%   on) and Denoise are always checked, their rows under step "reference"
%   (Field "ICA.<name>", "LineNoise.<name>", "Denoise.Order"); step
%   sections only when Enabled.
%   Cross-step rules are checked too (e.g. a background sorting run cannot
%   feed the sorted-unit consumers in the same run). An empty table means clean.
%   The Analysis step's config (Analysis.ConfigFile) is loaded and checked
%   too, its own Source aside (the step replaces it): its issues are rows
%   of step "analysis", Field <Section>.<Field> of the analysis config.
%   The Transfer section is checked when it is on (rows of step
%   "transfer"), and AnalysisCopy when it is on (rows of step
%   "analysiscopy": Windows only, and not together with a Transfer that
%   moves the outputs).
%
%   Options: CheckPaths (default true) also checks that Root / files exist,
%   and reads the analysis config; without it nothing on disk is read.
%
%   See also EphysPipelineConfig, EphysPipeline.plan.

arguments
    obj (1,1) EphysPipelineConfig
    opts.CheckPaths (1,1) logical = true
end

Step = strings(0, 1); Field = strings(0, 1); Severity = strings(0, 1); Message = strings(0, 1);
    function add(step, field, sev, msg)
        Step(end+1, 1) = step; Field(end+1, 1) = field; Severity(end+1, 1) = sev; Message(end+1, 1) = msg;
    end

% --- Project -------------------------------------------------------------------
P = obj.Project;
if P.Root == ""
    add("project", "Root", "error", "Project root is empty.");
elseif opts.CheckPaths && ~isfolder(P.Root)
    add("project", "Root", "error", "Project root does not exist: " + P.Root);
end
if P.OutputRoot == ""
    add("project", "OutputRoot", "warning", "No output root: outputs are written next to each recording.");
end
if ~ismember(P.Selection, ["all" "list"])   % anything but "list" runs every dataset
    add("project", "Selection", "error", "Project.Selection must be ""all"" or ""list"".");
elseif P.Selection == "list" && isempty(P.Datasets)
    add("project", "Datasets", "warning", "Selection is ""list"" but no datasets are listed; nothing will run.");
end
patternParses = true;
try
    [~, tokenNames] = parseNameTokens("", P.NamePattern);
    for t = setdiff(EphysPipelineConfig.parseTokenColumns(P.TokenColumns), tokenNames, 'stable')
        add("project", "TokenColumns", "warning", "Token column """ + t + """ is not in the name pattern.");
    end
catch ME
    patternParses = false;
    add("project", "NamePattern", "error", string(ME.message));
end
[newTags, ~, why] = TagSet.parse(P.NewDatasetTags);   % a hand-edited file: what a scan leaves out
for w = why
    add("project", "NewDatasetTags", "warning", "Tags for new datasets: " + w + "; a scan leaves it out.");
end
[fits, why] = TagSet.checkCount(newTags);
if ~fits
    add("project", "NewDatasetTags", "warning", "Tags for new datasets: " + why + "; a scan gives only the first " + TagSet.MaxTags + ".");
end

% --- Acquisition (always) ------------------------------------------------------
OE = obj.Acquisition.OpenEphys;
if ~ismember(OE.Recordings, ["concatenate" "separate" "single"])
    add("acquisition", "OpenEphys.Recordings", "error", ...
        "OpenEphys.Recordings must be ""concatenate"", ""separate"" or ""single"".");
end
if OE.RecordNode ~= "" && isempty(regexp(OE.RecordNode, '^\d+$', 'once'))
    add("acquisition", "OpenEphys.RecordNode", "error", ...
        "OpenEphys.RecordNode must be empty or a Record Node id (digits, e.g. 101).");
end
if ~(isstring(OE.EventStream) && isscalar(OE.EventStream))
    add("acquisition", "OpenEphys.EventStream", "error", ...
        "OpenEphys.EventStream must be a stream or folder name (text), or empty for the stream's own events.");
end
TD = obj.Acquisition.TDT;
if ~(isnan(TD.GainToMicrovolts) || (isfinite(TD.GainToMicrovolts) && TD.GainToMicrovolts > 0))
    add("acquisition", "TDT.GainToMicrovolts", "error", ...
        "TDT.GainToMicrovolts must be NaN (automatic) or a positive number of microvolts per stored unit.");
end

% --- Probe (always) ------------------------------------------------------------
if obj.Probe.DefaultProbeFile ~= "" && opts.CheckPaths && ~isfile(obj.Probe.DefaultProbeFile)
    add("probe", "DefaultProbeFile", "error", "Default probe file not found: " + obj.Probe.DefaultProbeFile);
end
PR = obj.Probe;
if numel(PR.RuleSubjects) ~= numel(PR.RuleProbes)
    add("probe", "RuleSubjects", "error", "RuleSubjects and RuleProbes must have one entry each per rule.");
else
    for k = 1:numel(PR.RuleSubjects)
        if strtrim(PR.RuleSubjects(k)) == "" || strtrim(PR.RuleProbes(k)) == ""
            add("probe", "RuleSubjects", "error", sprintf("Probe rule %d needs both a subject pattern and a probe file.", k));
        elseif opts.CheckPaths && ~isfile(PR.RuleProbes(k))
            add("probe", "RuleProbes", "error", sprintf("Probe rule %d (%s): probe file not found: %s", k, PR.RuleSubjects(k), PR.RuleProbes(k)));
        end
    end
end

% --- Parallel (always) -----------------------------------------------------------
PL = obj.Parallel;
if ~isnan(PL.MaxWorkers) && ~(PL.MaxWorkers >= 1 && PL.MaxWorkers == round(PL.MaxWorkers))
    add("parallel", "MaxWorkers", "error", "MaxWorkers must be a whole number >= 1, or NaN for automatic.");
end
if PL.Enabled && ~license('test', 'Distrib_Computing_Toolbox')
    add("parallel", "Enabled", "warning", "Parallel is on but the Parallel Computing Toolbox is not licensed; the steps run serially.");
end

% --- Reference (always) ----------------------------------------------------------
% Every step that reads the recording takes it, whichever steps are on.
R = obj.Reference;
if R.Mode == "wcar"   % a config saved while the adaptive weighted CAR existed
    add("reference", "Mode", "error", "Reference.Mode ""wcar"" (the adaptive weighted CAR) was removed; " + ...
        "choose ""none"", ""car"" or ""cmr"".");
elseif ~ismember(R.Mode, ["none" "car" "cmr"])
    add("reference", "Mode", "error", "Reference.Mode must be ""none"", ""car"" or ""cmr"".");
end
if ~(R.BadLow >= 0 && R.BadHigh > R.BadLow)
    add("reference", "BadLow", "error", ...
        "The reference noise bounds must satisfy 0 <= BadLow < BadHigh.");
end
% The probes' default local references (LocalDefaultProbes / LocalDefaultMaps):
% a map per probe, each one readable, one per probe file name.
if numel(R.LocalDefaultProbes) ~= numel(R.LocalDefaultMaps)
    add("reference", "LocalDefaultMaps", "error", ...
        "LocalDefaultProbes and LocalDefaultMaps must have one entry each per probe.");
else
    [~, nm, ext] = fileparts(R.LocalDefaultProbes);
    names = lower(string(nm) + string(ext));
    for k = 1:numel(R.LocalDefaultProbes)
        what = "The default local reference of probe " + names(k);
        if strtrim(R.LocalDefaultProbes(k)) == ""
            add("reference", "LocalDefaultProbes", "error", sprintf("Default local reference %d names no probe file.", k));
            continue
        end
        if any(names(1:k-1) == names(k))
            add("reference", "LocalDefaultProbes", "error", what + " is given twice; keep one.");
        end
        try
            if isempty(EphysDataset.parseLocalReferenceText(R.LocalDefaultMaps(k)))
                add("reference", "LocalDefaultMaps", "error", what + " is empty.");
            end
        catch ME
            add("reference", "LocalDefaultMaps", "error", what + ": " + string(ME.message));
        end
        if opts.CheckPaths && ~isfile(R.LocalDefaultProbes(k))
            add("reference", "LocalDefaultProbes", "warning", "Probe file not found: " + R.LocalDefaultProbes(k) + ...
                " (its default local reference still applies to datasets on a probe file of that name).");
        end
    end
end
if R.LocalAutoAssign && isempty(R.LocalDefaultProbes)
    add("reference", "LocalAutoAssign", "warning", ...
        "LocalAutoAssign is on but no probe has a default local reference; no dataset is given one.");
end

% --- ICA (always) ----------------------------------------------------------------
% Every step that reads the recording takes it when it is on; the settings are
% checked whether or not it is (a hand-edited file), the packages only when on.
I = obj.ICA;
if ~ismember(I.Method, ["picard" "rica"])
    add("reference", "ICA.Method", "error", "ICA.Method must be ""picard"" or ""rica"".");
end
if ~(isnan(I.NumComponents) || (isfinite(I.NumComponents) && I.NumComponents >= 1 && I.NumComponents == round(I.NumComponents)))
    add("reference", "ICA.NumComponents", "error", "ICA.NumComponents must be NaN (the rank of the fit sample) or a positive whole number.");
end
if ~(isfinite(I.FitHighpassHz) && I.FitHighpassHz >= 0)
    add("reference", "ICA.FitHighpassHz", "error", "ICA.FitHighpassHz must be 0 (none) or a positive number of Hz.");
end
if ~(isfinite(I.FitLowpassHz) && I.FitLowpassHz >= 0)
    add("reference", "ICA.FitLowpassHz", "error", "ICA.FitLowpassHz must be 0 (none) or a positive number of Hz.");
elseif I.FitLowpassHz > 0 && I.FitHighpassHz > 0 && I.FitLowpassHz <= I.FitHighpassHz
    add("reference", "ICA.FitLowpassHz", "error", sprintf("ICA.FitLowpassHz (%g Hz) must be above " + ...
        "ICA.FitHighpassHz (%g Hz), or 0 (none): the fit sample is band-passed between them.", I.FitLowpassHz, I.FitHighpassHz));
end
if ~(isfinite(I.FitSegmentSec) && I.FitSegmentSec > 0)
    add("reference", "ICA.FitSegmentSec", "error", "ICA.FitSegmentSec must be a positive number of seconds.");
end
if ~(isfinite(I.FitSamples) && I.FitSamples >= 1 && I.FitSamples == round(I.FitSamples))
    add("reference", "ICA.FitSamples", "error", "ICA.FitSamples must be a positive whole number.");
end
if ~(isnan(I.Tolerance) || (isfinite(I.Tolerance) && I.Tolerance > 0))
    add("reference", "ICA.Tolerance", "error", "ICA.Tolerance must be NaN (the method's default) or a positive number.");
end
if ~(isnan(I.MaxIterations) || (isfinite(I.MaxIterations) && I.MaxIterations >= 1 && I.MaxIterations == round(I.MaxIterations)))
    add("reference", "ICA.MaxIterations", "error", "ICA.MaxIterations must be NaN (the method's default) or a positive whole number.");
end
if ~ismember(I.Device, ["cpu" "gpu"])
    add("reference", "ICA.Device", "error", "ICA.Device must be ""cpu"" or ""gpu"".");
end
if ~ismember(I.Selection, ["manual" "auto"])
    add("reference", "ICA.Selection", "error", "ICA.Selection must be ""manual"" or ""auto"".");
end
if ~ismember(I.Groups, ["all" "shank"])
    add("reference", "ICA.Groups", "error", "ICA.Groups must be ""all"" (one model) or ""shank"" (one per shank of the probe).");
end
if ~(isfinite(I.TaperUm) && I.TaperUm >= 0)
    add("reference", "ICA.TaperUm", "error", "ICA.TaperUm must be 0 (no taper) or a positive number of micrometers.");
end
if ~(isfinite(I.LineHz) && I.LineHz > 0)
    add("reference", "ICA.LineHz", "error", "ICA.LineHz must be a positive line frequency in Hz (60, or 50).");
end
if ~(isnan(I.Suggest_Breadth) || (I.Suggest_Breadth > 0 && I.Suggest_Breadth <= 1))
    add("reference", "ICA.Suggest_Breadth", "error", "ICA.Suggest_Breadth must be NaN (off) or lie in (0, 1].");
end
if ~(isnan(I.Suggest_CarCorr) || (I.Suggest_CarCorr >= 0 && I.Suggest_CarCorr <= 1))
    add("reference", "ICA.Suggest_CarCorr", "error", "ICA.Suggest_CarCorr must be NaN (off) or lie in [0, 1].");
end
if ~(isnan(I.Suggest_LineRatio) || (isfinite(I.Suggest_LineRatio) && I.Suggest_LineRatio > 0))
    add("reference", "ICA.Suggest_LineRatio", "error", "ICA.Suggest_LineRatio must be NaN (off) or a positive number.");
end
if ~(isnan(I.Suggest_Kurtosis) || isfinite(I.Suggest_Kurtosis))
    add("reference", "ICA.Suggest_Kurtosis", "error", "ICA.Suggest_Kurtosis must be NaN (off) or a finite number.");
end
if ~(isnan(I.Suggest_ArtifactRatio) || (isfinite(I.Suggest_ArtifactRatio) && I.Suggest_ArtifactRatio > 0))
    add("reference", "ICA.Suggest_ArtifactRatio", "error", "ICA.Suggest_ArtifactRatio must be NaN (off) or a positive number.");
end
if I.Enabled
    if I.Method == "picard" && ~usePicard()
        add("reference", "ICA.Method", "error", ...
            "ICA.Method ""picard"" needs Picard's MATLAB code, which was not found in toolboxes/picard_matlab (bundled with this repository; was the folder removed?). " + ...
            "Restore it, or put its matlab_octave folder on the MATLAB path, or set the environment variable PICARD_DIR to it. Or use ""rica"".");
    elseif I.Method == "rica" && isempty(which('rica'))
        add("reference", "ICA.Method", "error", ...
            "ICA.Method ""rica"" needs the Statistics and Machine Learning Toolbox (rica is not on the path). Install it, or use ""picard"".");
    end
    if I.Device == "gpu" && I.Method == "rica"
        add("reference", "ICA.Device", "warning", ...
            "ICA.Device ""gpu"" applies to Picard only: RICA fits on the CPU.");
    elseif I.Device == "gpu" && ~canUseGPU()
        add("reference", "ICA.Device", "warning", ...
            "ICA.Device is ""gpu"" but MATLAB finds no GPU it can use here (it needs the Parallel Computing " + ...
            "Toolbox and a supported NVIDIA GPU); the ICA fit runs on the CPU.");
    end
    if I.Selection == "auto" && (isnan(I.Suggest_Breadth) || isnan(I.Suggest_CarCorr)) ...
            && isnan(I.Suggest_LineRatio) && isnan(I.Suggest_Kurtosis) && isnan(I.Suggest_ArtifactRatio)
        add("reference", "ICA.Selection", "warning", ...
            "ICA.Selection is ""auto"" but every suggestion rule is off; no component is ever removed.");
    end
end

% --- Line noise (always) -----------------------------------------------------------
% Every step that reads the recording takes it when it is on (applyDenoise),
% so its settings are checked whatever steps are on, while it is.
LN = obj.LineNoise;
if LN.Enabled
    [msg, field] = EphysDataset.lineNoiseProblem(LN);
    if msg ~= ""
        add("reference", "LineNoise." + field, "error", "LineNoise." + msg);
    else
        % What removeLineNoise refuses for any rate: a window too short for
        % the search and the background beside each harmonic (at a rate high
        % enough for every harmonic to stay below Nyquist).
        args = EphysDataset.lineNoiseArgs(LN);
        try
            removeLineNoise(zeros(0, 1), 'Fs', 1e6, args{:});
        catch ME
            add("reference", "LineNoise." + string(regexprep(ME.identifier, '^removeLineNoise:', '')), ...
                "error", "LineNoise: " + string(ME.message));
        end
    end
    if LN.Tracking == "global"
        add("reference", "LineNoise.Tracking", "warning", ...
            "LineNoise.Tracking ""global"" finds one frequency in what is read at once: the steps that read " + ...
            "the recording in chunks find one per chunk. ""window"" follows the line the same way in every step.");
    end
end

% --- Denoise (always) --------------------------------------------------------------
denoiseOrder = strings(1, 0);   % the order in force (empty: refused)
try
    denoiseOrder = EphysDataset.checkDenoiseOrder(obj.Denoise.Order);
catch ME
    add("reference", "Denoise.Order", "error", "Denoise." + string(regexprep(ME.message, '^DenoiseOrder', 'Order')));
end

% --- Behavior --------------------------------------------------------------------
B = obj.Behavior;
if B.Enabled
    if ~B.Search
        % the associated sessions only: SearchDirs is not read
    elseif isempty(B.SearchDirs)
        add("behavior", "SearchDirs", "warning", "No search folders for Epsych2 sessions; nothing can be matched.");
    elseif opts.CheckPaths
        for d = B.SearchDirs
            if ~isfolder(d); add("behavior", "SearchDirs", "warning", "Search folder not found: " + d); end
        end
    end
    if ~(B.MaxStartOffsetMin > 0)
        add("behavior", "MaxStartOffsetMin", "error", "MaxStartOffsetMin must be positive.");
    end
    if B.PairTrials && strtrim(B.TrialLine) == ""
        add("behavior", "TrialLine", "error", "TrialLine must name the digital line that is on during trials.");
    end
    if ~isempty(B.DerivedEvents) && ~B.PairTrials
        add("behavior", "DerivedEvents", "warning", ...
            "Derived events need paired trials; with PairTrials off the behavior step adds none.");
    end
end
% Derived events (Behavior.DerivedEvents) are checked whether or not the step is
% on: the Trials tab and a behavior file written by hand use them too. Their
% lines and trial columns are checked when they are computed (deriveEvents).
names = strings(1, 0);
for k = 1:numel(B.DerivedEvents)
    e = B.DerivedEvents(k);
    nm = strtrim(e.Name);
    what = sprintf("Derived event %d (%s)", k, nm);
    if ~isvarname(nm)
        add("behavior", "DerivedEvents", "error", ...
            sprintf("Derived event %d: ""%s"" is not a valid name (letters, digits and _, starting with a letter).", k, nm));
    elseif ismember(nm, names) || nm == "Trial" || nm == strtrim(B.TrialLine)
        add("behavior", "DerivedEvents", "error", what + ": the name is used twice, or is ""Trial"" or the trial line.");
    end
    names(end+1) = nm; %#ok<AGROW>
    if strtrim(e.Line) == ""
        add("behavior", "DerivedEvents", "error", what + ": Line must name the line whose intervals are taken (""Trial"" = the trial line).");
    end
    if ~ismember(e.Combine, ["all" "any"])
        add("behavior", "DerivedEvents", "error", what + ": Combine must be ""all"" or ""any"".");
    end
    conds = strtrim(e.Conditions);
    conds = conds(conds ~= "");
    if isempty(conds)
        add("behavior", "DerivedEvents", "error", what + ": it needs at least one condition.");
    end
    for c = conds
        try
            tableFilterFcn(c);   % syntax only; the trial columns are checked when it is computed
        catch ME
            add("behavior", "DerivedEvents", "error", what + ": " + string(ME.message));
        end
    end
end

% --- Artifacts -------------------------------------------------------------------
A = obj.Artifacts;
% The fill applies to the manual periods too, so it is checked whether or
% not automatic detection is on.
if ~ismember(A.Fill, ["noise" "zero"])
    add("artifacts", "Fill", "error", "Fill must be ""noise"" or ""zero"".");
end
if ~(isscalar(A.NoiseBandHz) && isfinite(A.NoiseBandHz) && A.NoiseBandHz >= 0)
    add("artifacts", "NoiseBandHz", "error", "NoiseBandHz must be 0 (broadband) or a positive frequency.");
end
if ~(isscalar(A.NoiseSeed) && (isnan(A.NoiseSeed) || (A.NoiseSeed >= 0 && A.NoiseSeed == round(A.NoiseSeed))))
    add("artifacts", "NoiseSeed", "error", "NoiseSeed must be a non-negative integer, or NaN for a new draw each run.");
end
if A.Enabled
    if ~ismember(A.Method, ["rms" "mad" "microvolts" "commonmode"])
        add("artifacts", "Method", "error", "Unknown artifact method """ + A.Method + """.");
    end
    if ~(A.Threshold > 0)
        add("artifacts", "Threshold", "error", "Threshold must be positive.");
    elseif ismember(A.Method, ["microvolts" "commonmode"]) && A.Threshold < 50
        % A robust-SD multiplier (the rms / mad default, 9) read as microvolts
        % sits inside the noise and flags almost every sample.
        add("artifacts", "Threshold", "warning", sprintf(['The %s threshold is in microvolts; ' ...
            '%g uV is within the noise and flags almost every sample (the default is 1500).'], ...
            A.Method, A.Threshold));
    end
    if ~(A.MinChannels >= 1); add("artifacts", "MinChannels", "error", "MinChannels must be >= 1."); end
    if ~(isscalar(A.CommonModeThreshold) && isfinite(A.CommonModeThreshold) && A.CommonModeThreshold > 0)
        add("artifacts", "CommonModeThreshold", "error", "CommonModeThreshold must be a positive number of microvolts.");
    end
    if A.Filter
        if any(~(A.FilterCutoff > 0)); add("artifacts", "FilterCutoff", "error", "Filter cut-off must be positive."); end
        if A.FilterType == "bandpass" && numel(A.FilterCutoff) ~= 2
            add("artifacts", "FilterCutoff", "error", "A band-pass filter needs [lo hi] cut-offs.");
        end
    end
end

% --- Sorting ---------------------------------------------------------------------
S = obj.Sorting;
if ~ismember(S.Quality.unknown, ["pass" "fail"])
    add("sorting", "Quality", "error", "Quality.unknown must be ""pass"" or ""fail"".");
end
for f = ["isiViolationsRatioMax" "presenceRatioMin" "amplitudeCutoffMax" "snrMin" "driftPtpMax" "firingRateMin"]
    if S.Quality.(f) < 0
        add("sorting", "Quality", "error", "Quality." + f + " must be NaN (not applied) or at least 0.");
    end
end
if S.BinFilter
    if ~(isscalar(S.BinHighpassHz) && isfinite(S.BinHighpassHz) && S.BinHighpassHz > 0)
        add("sorting", "BinHighpassHz", "error", "BinHighpassHz (the .bin's high-pass cut-off) must be a frequency above 0 Hz.");
    elseif ~(isscalar(S.BinLowpassHz) && isfinite(S.BinLowpassHz) && (S.BinLowpassHz == 0 || S.BinLowpassHz > S.BinHighpassHz))
        add("sorting", "BinLowpassHz", "error", "BinLowpassHz (the .bin's low-pass cut-off) must be 0 (none) or above " + ...
            "the high-pass cut-off, " + S.BinHighpassHz + " Hz.");
    end
end
if S.Enabled
    what = EphysDataset.sorterLabel(S.Sorter);   % "Kilosort4", "<sorter> (SpikeInterface)"
    if S.Sorter ~= "kilosort4" && ~EphysDataset.isSpikeInterfaceSorter(S.Sorter)
        add("sorting", "Sorter", "error", "Sorter must be ""kilosort4"" or the name of a SpikeInterface sorter " + ...
            "(spykingcircus2, tridesclous2, ...), not """ + S.Sorter + """.");
    end
    if S.PythonExe == ""
        add("sorting", "PythonExe", "error", "PythonExe is required to run " + what + ".");
    elseif opts.CheckPaths && ~isfile(S.PythonExe)
        add("sorting", "PythonExe", "warning", "Python executable not found: " + S.PythonExe);
    end
    if ~ismember(S.Execution, ["background" "blocking"])
        add("sorting", "Execution", "error", "Execution must be ""background"" or ""blocking"".");
    end
    if ~(isfinite(S.MaxConcurrent) && S.MaxConcurrent >= 1 && S.MaxConcurrent == round(S.MaxConcurrent))
        add("sorting", "MaxConcurrent", "error", "MaxConcurrent (" + what + " runs at once) must be a whole number >= 1.");
    end
    if S.Sorter ~= "kilosort4"
        % A SpikeInterface sorter: the Kilosort4 settings do not apply.
        problem = EphysDataset.sorterParamsProblem(EphysPipelineConfig.siParams(S));
        if problem ~= ""
            add("sorting", "SIParams", "error", "SIParams." + S.Sorter + ": " + problem);
        end
        badDev = S.Devices(~EphysDataset.isTorchDevice(S.Devices));
        if ~isempty(badDev)
            add("sorting", "Devices", "error", "Not a torch device: " + strjoin(badDev, ", ") + ...
                " (use cuda:0, cuda:1, ... or cpu).");
        elseif ~isempty(S.Devices)
            add("sorting", "Devices", "warning", "Devices are for Kilosort4: " + what + " does not use them.");
        end
    else
        if ~(S.KS4.nt > 0 && S.KS4.nt == round(S.KS4.nt) && mod(S.KS4.nt, 2) == 1)
            add("sorting", "KS4.nt", "error", "nt (spike template width) must be a positive odd integer.");
        end
        if ~(isfinite(S.KS4.shank_spacing) && S.KS4.shank_spacing >= 0)
            add("sorting", "KS4.shank_spacing", "error", "shank_spacing (extra distance between shanks for sorting) must be 0 um or more.");
        end
        [ks4, msg] = EphysPipelineConfig.ks4Settings(S);
        if msg ~= ""; add("sorting", "KS4ExtraJSON", "error", msg); end
        badDev = S.Devices(~EphysDataset.isTorchDevice(S.Devices));
        if ~isempty(badDev)
            add("sorting", "Devices", "error", "Not a torch device: " + strjoin(badDev, ", ") + ...
                " (use cuda:0, cuda:1, ... or cpu).");
        elseif S.Execution == "blocking" && numel(S.Devices) > 1
            add("sorting", "Devices", "warning", "Blocking runs go one at a time on the first device, " + S.Devices(1) + ".");
        elseif S.Execution == "background" && isfinite(S.MaxConcurrent) && S.MaxConcurrent >= 1 ...
                && numel(S.Devices) > S.MaxConcurrent
            add("sorting", "Devices", "warning", sprintf("%d devices but %d Kilosort4 run(s) at once: %s stay(s) idle.", ...
                numel(S.Devices), S.MaxConcurrent, strjoin(S.Devices(floor(S.MaxConcurrent)+1:end), ", ")));
        elseif S.Execution == "background" && isfinite(S.MaxConcurrent) && S.MaxConcurrent >= 2 && numel(S.Devices) <= 1
            % Every run goes on the one device, else the extra settings'
            % torch_device, else Kilosort4's first GPU: a small card runs out of memory.
            dev = "Kilosort4's first (no Devices listed)";
            if isscalar(S.Devices)
                dev = S.Devices;
            elseif msg == "" && isfield(ks4, 'torch_device') && isscalar(string(ks4.torch_device))
                dev = string(ks4.torch_device);
            end
            if dev ~= "cpu"
                add("sorting", "MaxConcurrent", "warning", sprintf(['%d Kilosort4 runs at once all go on one GPU, %s: ' ...
                    'together they can run out of its memory (CUDA out of memory). List a device per run, or lower MaxConcurrent.'], ...
                    S.MaxConcurrent, dev));
            end
        end
        if ~isempty(S.Devices) && msg == "" && isfield(ks4, 'torch_device')
            add("sorting", "Devices", "warning", "Devices overrides torch_device in the extra Kilosort4 settings.");
        end
    end
end

% --- Signals ---------------------------------------------------------------------
G = obj.Signals;
if G.Enabled || B.Enabled
    % Line naming also names the lines the Behavior step pairs trials with.
    if ~ismember(G.LabelField, ["custom" "native"])
        add("signals", "LabelField", "error", "LabelField must be ""custom"" or ""native"".");
    end
    try
        EphysDataset.parseLineNames(G.LineNames);
    catch ME
        add("signals", "LineNames", "error", string(ME.message));
    end
end
if G.Enabled
    checked = G;
    if ~ismember(G.BadMode, ["none" "manual" "auto"])
        add("signals", "BadMode", "error", "BadMode must be ""none"", ""manual"" or ""auto"".");
        checked.BadMode = "none";   % reported above; signalOptions checks the rest
    end
    try
        EphysPipelineConfig.signalOptions(checked, NumChannels=64);
    catch ME
        add("signals", string(regexprep(ME.identifier, '^.*:Signals', '')), "error", string(ME.message));
    end
    if ~ismember(G.MatVersion, ["-v7.3" "-v7"])
        add("signals", "MatVersion", "error", "MatVersion must be -v7.3 or -v7.");
    end
    if G.MUA && ~(G.MUA_Fs > 0); add("signals", "MUA_Fs", "error", "MUA_Fs must be positive."); end
    if G.LFP && ~(G.LFP_Fs > 0); add("signals", "LFP_Fs", "error", "LFP_Fs must be positive."); end
    if G.CSD && ~(G.CSD_Fs > 0); add("signals", "CSD_Fs", "error", "CSD_Fs must be positive."); end
    derived = [G.LFP G.MUA G.SPIKE G.CSD];
    if obj.ICA.Enabled && any(derived) && ~any(derived & [G.LFP_ICA G.MUA_ICA G.SPIKE_ICA G.CSD_ICA])
        add("signals", "LFP_ICA", "warning", ...
            "ICA is on but none of the derived signals (LFP, MUA, SPIKE, CSD) is ticked for it; the other reads still take it.");
    end
    % The reference before ICA: the model is fitted on referenced data, so a
    % signal ticked for ICA takes the reference too (deriveSignals).
    refOn = obj.Reference.Mode ~= "none" || isequal(obj.Reference.Local, true);
    if obj.ICA.Enabled && refOn && ~isempty(denoiseOrder) ...
            && find(denoiseOrder == "Reference") < find(denoiseOrder == "ICA")
        ampT = ["LFP" "MUA" "SPIKE" "CSD"];
        also = ampT(derived & [G.LFP_ICA G.MUA_ICA G.SPIKE_ICA G.CSD_ICA] ...
            & ~[G.LFP_Reference G.MUA_Reference G.SPIKE_Reference G.CSD_Reference]);
        if ~isempty(also)
            add("signals", also(1) + "_Reference", "warning", ...
                "The reference comes before ICA (Denoise order), so " + join(also, ", ") + ...
                " also take the reference, though not ticked for it: the ICA model is fitted on the " + ...
                "referenced recording.");
        end
    end
end

% --- Spikes ----------------------------------------------------------------------
K = obj.Spikes;
if K.Enabled
    if K.Filter && ~(numel(K.Band) == 2 && K.Band(1) < K.Band(2) && K.Band(1) > 0)
        add("spikes", "Band", "error", "Band must be [lo hi] with 0 < lo < hi.");
    end
    if isfinite(K.Threshold) && ~(K.Threshold > 0)
        add("spikes", "Threshold", "error", "Threshold must be positive (or NaN for the method default).");
    end
    if ~(numel(K.WindowMs) == 2 && K.WindowMs(1) < K.WindowMs(2))
        add("spikes", "WindowMs", "error", "WindowMs must be [before after] with before < after.");
    end
    if ~ismember(K.ThresholdScope, ["chunk" "recording"])
        add("spikes", "ThresholdScope", "error", "ThresholdScope must be chunk or recording.");
    end
    if ~ismember(K.Coincidence, ["remove" "tag" "none"])
        add("spikes", "Coincidence", "error", "Coincidence must be remove, tag or none.");
    elseif K.Coincidence ~= "none"
        if ~(isfinite(K.CoincidenceRadiusUm) && K.CoincidenceRadiusUm > 0)
            add("spikes", "CoincidenceRadiusUm", "error", "CoincidenceRadiusUm must be a positive distance in um.");
        end
        if ~(isfinite(K.CoincidenceJitterMs) && K.CoincidenceJitterMs >= 0)
            add("spikes", "CoincidenceJitterMs", "error", "CoincidenceJitterMs must be 0 or more ms.");
        end
        if K.Align == "none"
            add("spikes", "Coincidence", "warning", ...
                "Align is none, so coincident spikes are compared at their threshold crossings, not their troughs.");
        end
    end
    if ~ismember(K.ArtifactMode, ["reject" "erase" "none"])
        add("spikes", "ArtifactMode", "error", "ArtifactMode must be reject, erase or none.");
    end
    if ~ismember(K.Channels, ["all" "excludeManifest" "list"])
        add("spikes", "Channels", "error", "Channels must be all, excludeManifest or list.");
    elseif K.Channels == "list"
        try
            ch = EphysPipelineConfig.parseOrderedList(K.ChannelList, "Spikes channel list");
            if isempty(ch); add("spikes", "ChannelList", "error", "Channels is ""list"" but the list is empty."); end
        catch ME
            add("spikes", "ChannelList", "error", string(ME.message));
        end
    end
    try
        EphysPipelineConfig.validateSuffix(K.Suffix);
    catch ME
        add("spikes", "Suffix", "error", string(ME.message));
    end
end

% --- Export ----------------------------------------------------------------------
E = obj.Export;
if E.Enabled
    if isempty(E.Formats)
        add("export", "Formats", "error", "Export is enabled but no format is selected (" + strjoin(obj.ExportFormats, " / ") + ").");
    else
        bad = setdiff(E.Formats, obj.ExportFormats);
        if ~isempty(bad); add("export", "Formats", "error", "Unknown export format(s): " + strjoin(bad, ", ")); end
    end
    if ~G.Enabled
        add("export", "Signals", "warning", "The Signals step is off; each dataset needs an existing extract file.");
    end
    if any(E.Formats == "nwb")
        N = E.NWB;
        py = N.PythonExe;
        if py == ""; py = obj.Sorting.PythonExe; end
        if py == ""
            add("export", "NWB.PythonExe", "error", ...
                "The NWB export runs Python (pynwb, nwbinspector): set Export.NWB.PythonExe or the Sorting step's PythonExe.");
        end
        if N.Sex ~= "" && ~ismember(N.Sex, ["F" "M" "U" "O"])
            add("export", "NWB.Sex", "error", "NWB.Sex is F, M, U (unknown) or O (other).");
        end
        if N.Age ~= "" && isempty(regexp(N.Age, '^P(\d+Y)?(\d+M)?(\d+W)?(\d+D)?(T(\d+H)?(\d+M)?(\d+(\.\d+)?S)?)?(/.*)?$', 'once'))
            add("export", "NWB.Age", "error", "NWB.Age is an ISO 8601 duration, e.g. P90D (90 days) or P12W.");
        end
        if N.TimeZone ~= ""
            try
                datetime('now', 'TimeZone', N.TimeZone);
            catch
                add("export", "NWB.TimeZone", "error", "Unknown time zone """ + N.TimeZone + """ (an IANA name, e.g. America/New_York).");
            end
        end
        if N.SessionStartTime ~= ""
            try
                datetime(N.SessionStartTime, 'InputFormat', 'yyyy-MM-dd HH:mm:ss');
            catch
                add("export", "NWB.SessionStartTime", "error", "NWB.SessionStartTime is ""yyyy-MM-dd HH:mm:ss"".");
            end
        end
        unset = ["Species" "Sex" "Age"];
        unset = unset(arrayfun(@(f) N.(f) == "", unset));
        if ~isempty(unset)
            add("export", "NWB", "warning", "NWB." + strjoin(unset, ", NWB.") + ...
                " not set: nwbinspector reports a subject without them (nothing is made up for them).");
        end
    end
end

% --- Analysis --------------------------------------------------------------------
% The analysis config is read (and checked) only with CheckPaths: without it
% nothing on disk is looked at.
An = obj.Analysis;
analysisUnits = false;   % an enabled figure of the analysis config reads sorted units
if An.Enabled
    if strtrim(An.ConfigFile) == ""
        add("analysis", "ConfigFile", "error", "Analysis is enabled but no analysis config is chosen.");
    elseif opts.CheckPaths
        [acfg, msg] = EphysPipelineConfig.loadAnalysisConfig(An.ConfigFile);
        if isempty(acfg)
            add("analysis", "ConfigFile", "error", msg);
        else
            lw = acfg.LoadWarnings;
            if ~isempty(lw) && startsWith(lw(1), "config version 1")
                % a version-1 file is migrated on every load (the pipeline never saves it): one warning, not every note
                add("analysis", "ConfigFile", "warning", "analysis config " + An.ConfigFile + " is version 1: open and save it " + ...
                    "in the analysis app to migrate it once.");
                lw = lw(~startsWith(lw, ["config version 1" "plot " "session plot " "Plots: " "SessionPlots: "]));
            end
            for w = lw
                add("analysis", "ConfigFile", "warning", "The analysis config: " + w);
            end
            % The step runs it over this project: its own Source is replaced.
            acfg.Source = EphysPipelineConfig.analysisSource(obj, P.Datasets);
            if P.Selection ~= "list"; acfg.Source.Selection = "all"; end
            ai = acfg.validate(CheckPaths=true);
            ai = ai(ai.Section ~= "Source", :);
            for r = 1:height(ai)
                add("analysis", ai.Section(r) + "." + ai.Field(r), ai.Severity(r), "The analysis config: " + ai.Message(r));
            end
            for fid = [acfg.enabledFigures() acfg.enabledSessionFigures()]   % a figure observing sorted units, or with a units layer, reads them too (across sessions as well)
                fs = acfg.figureFor(fid);
                L = [fs.panels.layers];
                analysisUnits = analysisUnits || fs.observe.data == "units" ...
                    || (~isempty(L) && any([L.enabled] & [L.source] == "units"));
            end
        end
    end
    if ~An.Figures && ~An.Report
        add("analysis", "Figures", "warning", "Neither the figure files nor the report are written: the step only draws the figures.");
    end
    if ~G.Enabled
        add("analysis", "ConfigFile", "warning", "The Signals step is off; the analysis reads each dataset's existing extract files (signals and events).");
    end
end

% --- Transfer (not a step) ------------------------------------------------------
X = obj.Transfer;
if X.Enabled
    dest = strtrim(X.Destination);
    if ~platformSupport("copy")
        add("transfer", "Enabled", "error", "Copying the outputs needs Windows (robocopy and PowerShell).");
    end
    if dest == ""
        add("transfer", "Destination", "error", "Copying the outputs is on but no destination folder is set.");
    elseif ~OutputTransfer.isFullPath(dest)
        add("transfer", "Destination", "error", "The destination must be a full path (a drive letter, or \\server\share): " + dest);
    else
        d = EphysDataset.pathKey(dest);
        r = EphysDataset.pathKey(P.Root);
        o = EphysDataset.pathKey(P.OutputRoot);
        if P.Root ~= "" && d == r
            add("transfer", "Destination", "error", ...
                "The destination is the project root: the outputs would be copied into the recording folders.");
        elseif P.OutputRoot ~= "" && (d == o || startsWith(d, o + "/"))
            add("transfer", "Destination", "error", ...
                "The destination is in the output root, among the outputs it would receive copies of: " + dest);
        elseif opts.CheckPaths && ~isfolder(dest)
            add("transfer", "Destination", "warning", "The destination folder is not there now; the first copy creates it: " + dest);
        end
    end
    if ~ismember(X.Method, ["copy" "move"])
        add("transfer", "Method", "error", "Transfer.Method must be ""copy"" or ""move"".");
    end
    if ~ismember(X.When, ["step" "run"])
        add("transfer", "When", "error", "Transfer.When must be ""step"" or ""run"".");
    end
    if ~ismember(X.IfExists, ["version" "overwrite" "skip"])
        add("transfer", "IfExists", "error", "Transfer.IfExists must be ""version"", ""overwrite"" or ""skip"".");
    end
    if ~ismember(X.Verify, ["size" "hash"])
        add("transfer", "Verify", "error", "Transfer.Verify must be ""size"" or ""hash"".");
    end
end

% --- AnalysisCopy (not a step) ----------------------------------------------------
if obj.AnalysisCopy.Enabled
    if ~platformSupport("copy")
        add("analysiscopy", "Enabled", "error", "Copying the files for the analysis app needs Windows (robocopy and PowerShell).");
    end
    if X.Enabled && X.Method == "move"
        add("analysiscopy", "Enabled", "error", ...
            "Transfer.Method ""move"" removes the outputs here once they are copied, while the files for the analysis app are read from them: " + ...
            "use ""copy"" or turn one of the two off.");
    end
end

% --- cross-step ------------------------------------------------------------------
needsSorted = (E.Enabled && E.IncludeUnits) || analysisUnits;
if needsSorted && patternParses
    id = EphysDataset.nameIdentity("", P.NamePattern);
    if id.reason == "pattern"
        add("project", "NamePattern", "error", id.message + " Sorted units are labeled from the dataset name.");
    end
end
if S.Enabled && S.Execution == "background" && ~S.DryRun && needsSorted
    add("sorting", "Execution", "error", ...
        "Sorting runs in the background but a later step in this run uses the sorted units; " + ...
        "set Execution to ""blocking"" or run those steps after sorting finishes.");
end

issues = table(Step, Field, Severity, Message);
end
