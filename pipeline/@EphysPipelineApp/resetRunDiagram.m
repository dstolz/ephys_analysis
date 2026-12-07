function resetRunDiagram(obj, steps, dryRun)
%resetRunDiagram  Start the Run tab's diagram afresh.
%   app.resetRunDiagram() previews the working config: the steps it would
%   run are drawn waiting ("will run") and the others as off. It follows the
%   Steps checklist until a run starts (syncStepEnableStates).
%   app.resetRunDiagram(STEPS, DRYRUN) starts a run of STEPS (names from
%   EphysPipelineConfig.StepNames; every other step is "not in this run"),
%   which updateRunDiagram follows event by event and finishRunDiagram
%   closes. The finished run stays drawn until the next one starts.
%
%   The model is obj.RunDiagram: the phase (idle | running | done |
%   canceled | error), the config name, the number of datasets, when the
%   run started and ended, the error message, the results so far and one
%   entry per step: key, title, what it does under this config, whether it
%   is in the run, its state (off | queued | running | done | canceled |
%   notrun | failed), its percentage and the dataset (index of count) and
%   message of its last event. refreshRunDiagram draws it. TOGETHER names
%   the steps that run at once, dataset by dataset (artifacts and sorting
%   when the sorting runs in the background, EphysPipeline.overlapSorting;
%   empty otherwise): updateRunDiagram keeps both underway.

cfg = obj.Config;
running = nargin >= 2;
if ~running
    steps = cfg.enabledSteps();
end
if nargin < 3; dryRun = false; end

names = EphysPipelineConfig.StepNames;
titles = ["Probe check" "Behavior" "Artifacts" "Sorting" "Signals" "Spikes" "Export" "Analysis"];
together = strings(1, 0);
if ~dryRun && EphysPipeline.overlapSorting(cfg, steps)
    together = ["artifacts" "sorting"];
end
S = struct('key', num2cell(names), 'title', num2cell(titles), ...
    'what', num2cell(stepWhat(cfg, queueOn(obj), ~isempty(together))), ...
    'inRun', num2cell(ismember(names, string(steps))), 'state', "queued", 'pct', 0, ...
    'index', 0, 'count', 0, 'dataset', "", 'message', "");
for k = find(~[S.inRun])
    S(k).state = "off";
end

nDatasets = 0;
started = NaT;
if running
    started = datetime('now');
    if ~isempty(obj.Pipe); nDatasets = numel(obj.Pipe.DatasetIdx); end
end
phase = "idle";
if running; phase = "running"; end
obj.RunDiagram = struct('phase', phase, 'dryRun', logical(dryRun), 'name', cfg.Name, ...
    'nDatasets', nDatasets, 'started', started, 'finished', NaT, 'note', "", ...
    'results', EphysPipeline.emptyResults(), 'together', together, 'steps', S);
obj.refreshRunDiagram();
end


function w = stepWhat(cfg, queued, overlap)
%stepWhat  What each step does under CFG, in a few words (StepNames order).
%   QUEUED: the Run queues the background runs that wait for a slot.
%   OVERLAP: each sort starts once its dataset's artifacts are found.
w = strings(1, 8);

w(1) = "assigned probes vs channel counts";
if cfg.Probe.DefaultProbeFile ~= ""
    [~, f, x] = fileparts(cfg.Probe.DefaultProbeFile);
    w(1) = w(1) + "; default " + f + x;
end

B = cfg.Behavior;
if B.Search
    w(2) = "match Epsych2 sessions";
else
    w(2) = "associated Epsych2 sessions (no search)";
end
if B.PairTrials; w(2) = w(2) + ", pair trials"; end
if B.WriteFile; w(2) = w(2) + ", write the behavior file"; end

A = cfg.Artifacts;
switch A.Method
    case "rms";        m = "running RMS";
    case "mad";        m = "robust z-score";
    case "microvolts"; m = "absolute amplitude";
    otherwise;         m = "common-mode mean";
end
if A.Enabled
    w(3) = "automatic detection: " + m;
else
    w(3) = "manual periods only (detection off)";
end

S = cfg.Sorting;
if S.Execution == "blocking"
    w(4) = EphysDataset.sorterLabel(S.Sorter) + ", waits for the sort";
else
    w(4) = EphysDataset.sorterLabel(S.Sorter) + ", launched in the background, " + S.MaxConcurrent + " at a time";
    if queued
        w(4) = w(4) + "; the rest queued";
    end
    if overlap
        w(4) = w(4) + "; each starts once its dataset's artifacts are found";
    end
end
if ~isempty(S.Devices); w(4) = w(4) + ", on " + strjoin(S.Devices, " / "); end
if S.DryRun; w(4) = w(4) + " (run files only)"; end

G = cfg.Signals;
types = ["LFP" "MUA" "SPIKE" "AUX"];
types = types([G.LFP G.MUA G.SPIKE G.AUX]);
if isempty(types)
    w(5) = "no signal ticked";
else
    w(5) = join(types, " + ") + " .mat";
    wcar = ["LFP" "MUA" "SPIKE"];
    wcar = wcar([G.LFP G.MUA G.SPIKE] & [G.LFP_Reference G.MUA_Reference G.SPIKE_Reference]);
    if cfg.Reference.Mode == "wcar" && ~isempty(wcar)
        w(5) = w(5) + ", " + join(wcar, " + ") + " weighted CAR";
    end
    ica = ["LFP" "MUA" "SPIKE"];
    ica = ica([G.LFP G.MUA G.SPIKE] & [G.LFP_ICA G.MUA_ICA G.SPIKE_ICA]);
    if cfg.ICA.Enabled && ~isempty(ica)   % named only while on: the line reads as before otherwise
        w(5) = w(5) + ", " + join(ica, " + ") + " ICA denoised";
    end
end

w(6) = "threshold detection .mat";

fmts = replace(cfg.Export.Formats, "nwb", "NWB");
if isempty(fmts)
    w(7) = "no format ticked";
else
    w(7) = join(fmts, " + ") + " files";
end

An = cfg.Analysis;
if strtrim(An.ConfigFile) == ""
    w(8) = "no analysis config chosen";
else
    [~, f, x] = fileparts(An.ConfigFile);
    out = ["figures" "report"];
    out = out([An.Figures An.Report]);
    if isempty(out); out = "plots drawn only"; end
    w(8) = f + x + ": " + join(out, " + ");
end
end


function tf = queueOn(obj)
%queueOn  Whether the Run tab's "Queue the waiting runs" is ticked.
tf = ~isempty(obj.RunKSQueueCheckBox) && isvalid(obj.RunKSQueueCheckBox) && obj.RunKSQueueCheckBox.Value;
end
