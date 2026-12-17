function [html, summary] = detail(cfg, d, opts)
%detail  The pipeline diagram with every parameter, as a standalone HTML page.
%   [HTML, SUMMARY] = PipelineDiagram.detail(CFG, D, Layout="tree") draws
%   the pipeline config CFG (an EphysPipelineConfig) for the dataset D (an
%   EphysDataset, or [] for none: its rate, channel count, probe and
%   exclusions), so it mirrors what EphysPipeline would run. It is the
%   pipeline app's Diagram tab, "Every parameter"
%   (EphysPipelineApp.flowChartHTML), and works without the app.
%
%   The detail view draws one tree from the raw
%   recording. Under it, Leave out channels: the channels every step leaves
%   out (the dataset's bad channels and its Probe-tab exclusions;
%   EphysDataset.excludedChannels). The
%   line noise removal (the LineNoise section, when it is on), the ICA
%   denoising (the ICA section, when it is on) and the common reference
%   (the Reference section) come next, each drawn once, in the order every
%   read takes them (Denoise.Order; by default line noise, ICA, then the
%   local and the common reference): every step takes them once out of its
%   own read of the recording (the Signals ICA leaves out, such as the LFP,
%   say so on its box). The tree then branches into Artifacts, Signals (LFP / MUA /
%   SPIKE / AUX / CSD / digital events) and Spikes (threshold detection). With
%   the automatic detection placed before a denoising step that acts
%   (Denoise.Order, detectionPlace), the Artifacts branch leaves the run at
%   Detection's place instead, and the boxes after it, from Fill artifact
%   periods (the reads fill them there), lead on to every other step,
%   Sorting included. The tree runs
%   each through its stages, with their filter and detection parameters, to
%   what the step writes. In the default order, Sorting (the selected sorter on a .bin), Signals and Spikes
%   hang from the artifact periods when they erase them from the recording
%   before they read it: the .bin always, the amplifier data the LFP / MUA /
%   SPIKE / CSD are derived from while Signals.BlankArtifacts, the trace spikes
%   are detected on while Spikes.ArtifactMode is "erase"; otherwise the step
%   hangs from the reference.
%   Export and Analysis read outputs rather than the recording, so they
%   hang from the file they read first: the Signals extract.
%   Each step's branch starts with a box in its color. Stages the config
%   leaves off are drawn dashed; disabled steps are faded. Artifact periods
%   feeding Sorting / Signals / Spikes are marked in the Artifacts color.
%
%   HideUnused=true leaves out what the config does not use: the stages it
%   leaves off, and the boxes of a disabled step (the artifact periods stay
%   while they are read; an enabled step hung from a hidden box moves up).
%
%   Its Layout is "tree" (the one tree above) or "steps" (a tree of its own
%   for each step that reads the recording, each from the recording box,
%   then the steps hung from another step's output -- Sorting and Signals
%   from the artifact periods too -- as downstream trees, each under the box
%   it reads), as Layout says. Direction="horizontal" draws each tree from
%   left to right instead of from top to bottom, one under the other.
%
%   Each box names the control(s) that set what it shows (its node target,
%   written into the page as data-nav). In the app a click on a box sends
%   them to onFlowNavigate, which opens that control's tab; in a saved page
%   the boxes are plain, because only the app calls the page's setup().
%
%   The page draws in a viewport it zooms and pans (zoomFrame), opening at
%   100% (left to right, from the recording at its left edge). SUMMARY is a
%   one-line description.
%
%   See also PipelineDiagram.overview, PipelineDiagram.zoomFrame,
%   EphysPipelineApp.flowChartHTML, EphysDataset.deriveSignals,
%   EphysDataset.detectSpikes, EphysDataset.detectArtifacts,
%   EphysDataset.runKilosort.

arguments
    cfg (1,1) EphysPipelineConfig
    d = []
    opts.Layout (1,1) string {mustBeMember(opts.Layout, ["tree" "steps"])} = "tree"
    opts.HideUnused (1,1) logical = false
    opts.Direction (1,1) string {mustBeMember(opts.Direction, ["vertical" "horizontal"])} = "vertical"
end
layout = opts.Layout;
lr = opts.Direction == "horizontal";
dsName = "<Name>";
if ~isempty(d); dsName = d.Name; end

sorting = sortingTree(cfg, d);
signals = signalsTree(cfg, dsName, {exportTree(cfg, dsName), analysisTree(cfg)});
spikes = spikesTree(cfg, dsName);
% With the automatic detection placed before a denoising step that acts
% (detectionPlace), the reads fill the periods at Detection's place: the
% Artifacts branch leaves the run of denoising boxes there, and the rest of
% the run (POST, from a box for the fill) leads on to every other step.
split = cfg.Artifacts.Enabled && ~isempty(detectionPlace(cfg));
% Otherwise the steps that erase the artifact periods before they read the
% recording hang from them: Sorting always, Signals while BlankArtifacts is
% on, Spikes while its ArtifactMode is "erase". The others hang from the
% reference. (Each step's own branch draws its erase either way.)
hung = {};
steps = {sorting};
if ~split
    hung = {sorting};
    steps = {};
end
if cfg.Signals.BlankArtifacts && ~split; hung{end+1} = signals; else; steps{end+1} = signals; end
if cfg.Spikes.ArtifactMode == "erase" && ~split; hung{end+1} = spikes; else; steps{end+1} = spikes; end
artifacts = artifactsTree(cfg, hung);
steps = [{artifacts}, steps];
% The recording, the channels every step leaves out and, once, the line
% noise, ICA and the reference every step's read takes, in Denoise.Order.
L = channelsLeftOut(cfg, d);
pre = {};
post = {};
if split
    post = {node("link", "Fill artifact periods", ["the detected + manual periods, at Detection's place", ...
        "a straight line on each channel", "for the steps after it"], "ArtDenoiseOrderDropDown,ArtManualButton")};
end
past = false;   % past Detection's place
for s = EphysDataset.checkDenoiseOrder(cfg.Denoise.Order)
    switch s
        case "LineNoise"; boxes = lineNoiseNodes(cfg);
        case "ICA";       boxes = icaNodes(cfg, d);
        case "Reference"; boxes = {referenceNode(cfg, d, L)};
        otherwise         % Detection: no box of its own, the Artifacts branch hangs here
            past = split;
            continue
    end
    if past; post = [post, boxes]; else; pre = [pre, boxes]; end %#ok<AGROW>
end
raw = chain([{rawNode(d), leftOutNode(L, d)}, pre]);
if ~isempty(post); post = {chain(post)}; end
if opts.HideUnused
    kept = pruneUnused(raw);
    raw = kept{1};
    if ~isempty(post); post = pruneUnused(post{1}); end
    steps = cellfun(@pruneUnused, steps, "UniformOutput", false);
    steps = [steps{:}];
end

% Sorting and Signals read the recording too, wherever they hang.
readers = {artifacts, sorting, signals, spikes};
nOn = sum(cellfun(@(s) ~s.dim, readers));
summary = sprintf("%d of %d raw-data step(s) enabled", nOn, numel(readers));
if ~isempty(d)
    summary = summary + " | recording: " + d.Name;
end

pageTitle = "Preprocessing diagram: " + cfg.Name;
zoom = PipelineDiagram.zoomFrame("detail_" + layout + ternary(lr, "_lr", ""), "actual", ternary(lr, "left", ""));
body = "<h1>" + esc(pageTitle) + "</h1>" + legendHTML() ...
    + ternary(opts.HideUnused, "<div class=""note"">Hiding what this config does not use: stages left off and disabled steps.</div>", "") ...
    + "<div class=""hint"">Click any box to open the setting it draws. Scroll to zoom, drag to pan.</div>" ...
    + zoom.open + ternary(layout == "steps", stepsHTML(raw, steps, post), treeHTML(raw, steps, post)) + zoom.close ...
    + "<script>" + zoom.js + newline + js() + "</script>";
html = "<!DOCTYPE html><html><head><meta charset=""utf-8""><title>" + esc(pageTitle) + "</title><style>" ...
    + zoom.css + css() + "</style></head><body" + ternary(lr, " class=""lr""", "") + ">" + body + "</body></html>";
end


% =========================================================================
% trees
% =========================================================================

function kept = pruneUnused(n)
%pruneUnused  N without the boxes the config does not use, as a cell array:
%   a box that is off or faded is replaced by whatever of its children stays
%   (the steps hung from it); the recording and the artifact periods stay.
kids = {};
for k = 1:numel(n.children)
    kids = [kids, pruneUnused(n.children{k})]; %#ok<AGROW>
end
if n.kind ~= "src" && n.kind ~= "link" && (n.kind == "off" || n.dim)
    kept = kids;
else
    n.children = kids;
    kept = {n};
end
end


function n = rawNode(d)
if isempty(d)
    n = node("src", "Raw recording", "amplifier channels (no active dataset)", "RootPathField");
    return
end
info = string(d.RecordingFormat);
if isfinite(d.Fs); info = sprintf("%g kHz, ", d.Fs / 1000) + info; end
if isfinite(d.NumChannels); info = sprintf("%d ch, ", d.NumChannels) + info; end
n = node("src", "Raw recording", [d.Name, info], "RootPathField,DatasetsTable");
end


function n = artifactsTree(cfg, readers)
%artifactsTree  The detection chain, ending in the artifact periods that
%   READERS (the steps that erase them before reading the recording:
%   Sorting's .bin, Signals' amplifier data, Spikes' detection trace) and
%   the Spikes rejection read.
A = cfg.Artifacts;
K = cfg.Spikes;
filtTarget = "ArtFilterCheckBox,ArtHighpassField";
if A.Filter
    filt = node("op", "Butterworth " + A.FilterType, ...
        [numList(A.FilterCutoff) + " Hz, order " + A.FilterOrder, "detector runs on the filtered copy"], filtTarget);
else
    filt = node("off", "Detection filter", "off (broadband)", filtTarget);
end
thr = A.Threshold;
detTarget = "ArtMethodDropDown,ArtThresholdField";
switch A.Method
    case "rms"
        det = node("op", "Running RMS", ["window " + msOrAuto(A.RmsWindowMs, "auto (~1 ms)"), ...
            "flag > " + numOr(thr, "9") + " robust SD above baseline"], detTarget + ",ArtRmsWindowField");
    case "mad"
        det = node("op", "Robust z-score", ["|x - median| / (1.4826 MAD)", "flag z > " + numOr(thr, "8")], detTarget);
    case "microvolts"
        det = node("op", "Absolute amplitude", "flag |x| > " + numOr(thr, "1500") + " uV", detTarget);
    otherwise
        det = node("op", "Common-mode mean", ["mean across channels", "flag |mean| > " + numOr(thr, "1500") + " uV", ...
            "on the recording as stored (the reference is that mean)"], detTarget);
end
if A.Method == "commonmode"
    coinc = node("off", "Channel coincidence", "n/a for commonmode", "ArtMinChannelsField");
else
    coinc = node("op", "Channel coincidence", ">= " + A.MinChannels + " channel(s) at once", "ArtMinChannelsField");
end
merge = onOff(A.MergeGapMs > 0, "Merge gaps", sprintf("gaps <= %g ms stitched", A.MergeGapMs), "off (0 ms)", "ArtMergeGapField");
pad = onOff(A.PadMs > 0, "Pad intervals", sprintf("+/- %g ms", A.PadMs), "off (0 ms)", "ArtPadField");
out = node("out", "Automatic intervals", ["[t_on t_off] s", ...
    ternary(A.CacheIntervals, "cached while recording + settings match", "recomputed by each step")], ...
    "ArtCacheCheckBox,ArtDetectButton");

% Spikes erasing the periods is one of the READERS; rejecting or ignoring
% them, it hangs from the reference and gets a box here.
switch K.ArtifactMode
    case "reject"
        readers{end+1} = linkNode(K.Enabled, A.Enabled && A.ApplyToSpikes, ...
            "Reject in Spikes", "ApplyToSpikes", "ArtApplySpikesCheckBox,SpkArtifactModeDropDown");
    case "none"
        readers{end+1} = node("off", "Spikes", "ignores the periods", "SpkArtifactModeDropDown");
end
periods = node("link", "Artifact periods", ...
    [ternary(A.Enabled, "automatic + manual", "manual only (detection off)"), "manual: marked on Artifacts"], ...
    "ArtManualButton");
periods.children = readers;

readLines = ["one file / bounded window per chunk", parallelText(cfg.Parallel)];
readTarget = "RunParallelCheckBox,RunMaxWorkersField";
place = detectionPlace(cfg);
if ~isempty(place)   % Detection placed before a step that acts: said, as before the option otherwise
    readLines = [readLines, place];
    readTarget = readTarget + ",ArtDenoiseOrderDropDown";
end
n = step("artifacts", "Artifacts", A.Enabled, ...
    ternary(A.Enabled, "", "Detection is off: only the manual periods reach Sorting / Signals / Spikes."), ...
    "ArtEnableCheckBox", ...
    {node("op", "Read in chunks", readLines, readTarget), ...
    filt, det, coinc, merge, pad, out});
% Hung on after step(): the manual periods apply with detection off too, so
% they do not fade with it.
n = hangFromEnd(n, {periods});
end


function n = leftOutNode(L, d)
%leftOutNode  The channels left out before any step reads the recording
%   (EphysDataset.excludedChannels; L from channelsLeftOut): the dataset's
%   bad channels, out of every step as if not recorded,
%   and the Probe tab's exclusions, out of the reference, artifact detection
%   and sorting (Signals and Spikes as their channel settings say). Drawn
%   once, above the common reference, which none of them takes part in.
target = "ArtBadCheckBox,ArtBadField,ArtBadSuggestButton,ExcludeChannelsField";
settled = ~isempty(d) && L.source ~= "";
lines = strings(1, 0);
if ~isempty(L.bad) || (L.on && ~settled)
    lines(end+1) = "bad: " + L.text + ", out of every step";
elseif L.text ~= ""
    lines(end+1) = "bad: " + L.text;
else
    lines(end+1) = "bad channels: none";
end
if ~isempty(L.probe)
    lines(end+1) = "Probe tab: " + EphysDataset.formatChannelList(L.probe) + ", out of reference / artifacts / sorting";
end
if ~isempty(L.all) || (L.on && ~settled)
    n = node("op", "Leave out channels", lines, target);
else
    n = node("off", "Leave out channels", [lines, "every channel is read"], target);
end
end


function list = lineNoiseNodes(cfg)
%lineNoiseNodes  The line noise box (the LineNoise section) as a cell array: {} while it is off, so the
%   page is what it was without the feature.
%   Drawn once, at its place in Denoise.Order: every step subtracts the
%   mains interference fitted on its own read (EphysDataset.applyDenoise,
%   removeLineNoise).
N = EphysDataset.normalizeLineNoise(cfg.LineNoise);
if ~N.Enabled
    list = {};
    return
end
target = "LineNoiseEnableCheckBox,LineNoiseHzField,LineNoiseHarmonicsField,LineNoiseWindowField," + ...
    "LineNoiseMaxDevField,LineNoiseTrackingDropDown,LineNoiseSmoothField,LineNoisePerChannelCheckBox," + ...
    "LineNoiseGateDropDown,LineNoiseMinSNRField";
lines = sprintf("%g Hz, harmonics %s", N.Hz, EphysDataset.formatChannelList(unique(N.Harmonics)));
switch N.Tracking
    case "window"; lines(end+1) = sprintf("frequency tracked in %g s windows (within %g Hz)", N.WindowSec, N.MaxDeviationHz);
    case "global"; lines(end+1) = sprintf("one frequency for the recording (within %g Hz), %g s windows", N.MaxDeviationHz, N.WindowSec);
    otherwise;     lines(end+1) = sprintf("fixed at %g Hz, %g s windows", N.Hz, N.WindowSec);
end
if N.PerChannel
    lines(end+1) = "each channel its own frequency";
end
switch N.Gate
    case "hard"; lines(end+1) = sprintf("removed where it stands %g dB above the background", N.MinSNR);
    case "none"; lines(end+1) = "always removed whole";
    otherwise;   lines(end+1) = "removed as far as it stands out of the background";
end
list = {node("op", "Line noise", lines, target)};
end


function list = icaNodes(cfg, d)
%icaNodes  The ICA denoising box (the ICA section) as a cell array: {} while ICA is off, so the
%   page is what it was without the feature.
%   Drawn once, at its place in Denoise.Order: every step projects the components
%   chosen out of its read of the recording (EphysDataset.applyICA;
%   the signals' own <TYPE>_ICA ticks decide which of Signals take it). The
%   state of the dataset D is read from its properties only (ICARemove,
%   ICARemoveSource, ICAModelKey): nothing here fits a model.
I = cfg.ICA;
if ~I.Enabled
    list = {};
    return
end
G = cfg.Signals;
target = "ICAEnableCheckBox,ICAMethodDropDown,ICAComponentsAutoCheckBox,ICAComponentsField," + ...
    "ICAHighpassField,ICALowpassField,ICAToleranceDefaultCheckBox,ICAToleranceField,ICAMaxIterDefaultCheckBox," + ...
    "ICAMaxIterField,ICAKeepUnconvergedCheckBox,ICADeviceDropDown,ICASelectionDropDown," + ...
    "ICAGroupsDropDown,ICATaperField,ICAComponentsButton,ICAFitTickedButton";
if isnan(I.NumComponents)
    comps = "components: automatic";
else
    comps = sprintf("components: %d", I.NumComponents);
end
if I.FitHighpassHz > 0 && I.FitLowpassHz > 0
    hp = sprintf("fit on %g-%g Hz", I.FitHighpassHz, I.FitLowpassHz);
elseif I.FitHighpassHz > 0   % no low-pass: as before the option
    hp = sprintf("fit on > %g Hz", I.FitHighpassHz);
elseif I.FitLowpassHz > 0
    hp = sprintf("fit on < %g Hz", I.FitLowpassHz);
else
    hp = "fit on the unfiltered data";
end
lines = [sprintf("%s, %s", I.Method, comps), ...
    hp + sprintf(", %g s segments", I.FitSegmentSec), ...
    sprintf("fit sample about %.0f rows", I.FitSamples)];
if I.Groups == "shank"   % all the channels together otherwise: not said, as before the option
    lines(end+1) = "each shank fitted on its own";
end
if ~isnan(I.Tolerance)   % the method's own otherwise: not said, as before the option
    lines(end+1) = sprintf("convergence tolerance %.3g", I.Tolerance);
end
if ~isnan(I.MaxIterations)   % the method's own otherwise: not said, as before the option
    lines(end+1) = sprintf("at most %d iterations", I.MaxIterations);
end
if I.KeepUnconverged   % off otherwise: not said, as before the option
    lines(end+1) = "a fit that did not converge is kept";
end
if I.Device == "gpu" && I.Method == "picard"   % the CPU otherwise: not said, as before the option
    lines(end+1) = "fitted on the GPU";
end
if I.Selection == "manual"
    lines(end+1) = "components picked by hand";
else
    rules = strings(1, 0);
    if isfinite(I.Suggest_Breadth) && isfinite(I.Suggest_CarCorr); rules(end+1) = "global"; end
    if isfinite(I.Suggest_LineRatio); rules(end+1) = "line noise"; end
    if isfinite(I.Suggest_Kurtosis); rules(end+1) = "spiky"; end
    if isfinite(I.Suggest_ArtifactRatio); rules(end+1) = "artifact periods"; end
    if isempty(rules); rules = "no rule on"; end
    lines(end+1) = "components picked automatically: " + join(rules, ", ");
end
lines(end+1) = "taken out of each read " + icaPlace(cfg);
if cfg.Artifacts.Enabled && detectionBefore(cfg, "ICA")   % the manual periods only otherwise: not said, as before the option
    lines(end+1) = "fit leaves out the detected artifact periods too";
    target = target + ",ArtDenoiseOrderDropDown";
end
if I.TaperUm > 0   % no taper otherwise: not said, as before the option
    lines(end+1) = sprintf("tapered with distance from each component's peak (%g µm)", I.TaperUm);
end
types = ["LFP" "MUA" "SPIKE" "CSD"];
off = types([G.LFP G.MUA G.SPIKE G.CSD] & ~[G.LFP_ICA G.MUA_ICA G.SPIKE_ICA G.CSD_ICA]);
if ~isempty(off)
    lines(end+1) = "not Signals' " + join(off, " / ");
    target = target + ",SigICALFPCheckBox,SigICAMUACheckBox,SigICASPIKECheckBox,SigICACSDCheckBox";
end
if ~isempty(d)
    if ~isempty(d.ICARemove)
        lines(end+1) = "removed: " + EphysDataset.formatChannelList(d.ICARemove) + ...
            " (" + ternary(d.ICARemoveSource == "manual", "set by hand", "suggested") + ")";
    elseif d.ICARemoveSource ~= ""
        lines(end+1) = "removed: none (" + ternary(d.ICARemoveSource == "manual", "set by hand", "suggested") + ")";
    elseif d.ICAModelKey ~= ""   % a hand-made choice a refit voided: no suggestion replaces it
        lines(end+1) = "choice voided by a new fit: a run stops until components are picked";
    elseif I.Selection == "auto"
        lines(end+1) = "not reviewed: suggested at the first read";
    else
        lines(end+1) = "not reviewed: a run stops until components are picked";
    end
end
list = {node("op", "ICA denoising", lines, target)};
end


function tf = icaBeforeReference(cfg)
%icaBeforeReference  ICA comes before the reference in every read (Denoise.Order; true by default).
order = EphysDataset.checkDenoiseOrder(cfg.Denoise.Order);
tf = find(order == "ICA") < find(order == "Reference");
end


function tf = detectionBefore(cfg, s)
%detectionBefore  The automatic detection comes before the step S in Denoise.Order.
order = EphysDataset.checkDenoiseOrder(cfg.Denoise.Order);
tf = find(order == "Detection") < find(order == s);
end


function s = icaPlace(cfg)
%icaPlace  Where ICA sits in each read, in words: after the steps before it that act.
order = EphysDataset.checkDenoiseOrder(cfg.Denoise.Order);
before = order(1:find(order == "ICA") - 1);
words = strings(1, 0);
for b = before
    if b == "LineNoise" && cfg.LineNoise.Enabled
        words(end+1) = "the line noise"; %#ok<AGROW>
    elseif b == "Reference" && (cfg.Reference.Mode ~= "none" || cfg.Reference.Local)
        words(end+1) = "the references"; %#ok<AGROW>
    end
end
if isempty(words)
    s = "as stored";
else
    s = "after " + join(words, " and ");
end
end


function n = referenceNode(cfg, d, L)
%referenceNode  The common reference (the Reference section), drawn once
%   between the recording and the steps: each step subtracts it once,
%   sample by sample, from its own read of the recording - artifact
%   detection, the sorting .bin (the sorter's own reference then kept out), spike
%   detection and the Signals ticked for it (EphysDataset.applyReference /
%   referenceTrace). What leaves it out is listed: the channels left
%   out above (L, channelsLeftOut) and the dataset D's own Left out list
%   (ReferenceExclude), with the count it is taken over once both are known.
%   With Reference.Local on, the local reference comes first (a reference
%   channel per shank or per probe, EphysDataset.applyLocalReference), and
%   D's map is summed up.
A = cfg.Artifacts;
G = cfg.Signals;
R = cfg.Reference;
target = "ArtRefDropDown,ArtRefLowField,ArtRefHighField,ArtRefExcludeField";
switch R.Mode
    case "car"; n = node("op", "Common average reference", "mean of the good channels, subtracted once from each", target);
    case "cmr"; n = node("op", "Common median reference", "median of the good channels, subtracted once from each", target);
    otherwise;  n = node("off", "Common reference", "none (as recorded)", target);
end
if R.Local
    localLine = "first: each shank minus its own reference channel (as recorded)";
    if n.kind ~= "op"
        n = node("op", "Local reference", "each shank minus its own reference channel (as recorded)", target);
    else
        n.title = "Local reference, then " + lower(extractBefore(n.title, 2)) + extractAfter(n.title, 1);
        n.detail = [localLine, reshape(n.detail, 1, [])];
    end
    n.target = n.target + ",ArtRefLocalCheckBox,ArtRefLocalButton";
    if ~isempty(d)
        if isempty(d.LocalReferenceMap)
            n.detail(end+1) = "its local reference: not set, so a run stops";
        else
            n.detail(end+1) = ManifestText.localReference(EphysDataset.localReferenceRecord(d.LocalReferenceMap));
        end
    end
end
types = ["LFP" "MUA" "SPIKE" "CSD"];
ticked = [G.LFP G.MUA G.SPIKE G.CSD];
referenced = [G.LFP_Reference G.MUA_Reference G.SPIKE_Reference G.CSD_Reference];
if cfg.ICA.Enabled && ~icaBeforeReference(cfg)   % before ICA: the signals that take ICA take it too
    referenced = referenced | [G.LFP_ICA G.MUA_ICA G.SPIKE_ICA G.CSD_ICA];
end
if n.kind ~= "op"
    return
end
n.target = n.target + ",SigRefLFPCheckBox,SigRefMUACheckBox,SigRefSPIKECheckBox,SigRefCSDCheckBox";
n.detail(end+1) = "as each step reads the recording";
off = types(ticked & ~referenced);
if ~isempty(off)
    n.detail(end+1) = "not Signals' " + join(off, " / ");
end
if A.Method == "commonmode"
    n.detail(end+1) = "not the common-mode artifact detector";
end
if ~isempty(L.all) || L.on
    n.detail(end+1) = "not the channels left out above";
end
if isempty(d)
    return
end
if d.ReferenceExcludeSource == ""
    n.detail(end+1) = "its own Left out: suggested at the first read";
elseif ~isempty(d.ReferenceExclude)
    n.detail(end+1) = "its own Left out: " + EphysDataset.formatChannelList(d.ReferenceExclude);
end
if isfinite(d.NumChannels) && d.ReferenceExcludeSource ~= "" && ~(L.on && L.source == "")
    n.detail(end+1) = sprintf("over %d of %d channels", ...
        numel(setdiff(1:d.NumChannels, [L.all, d.ReferenceExclude])), d.NumChannels);
end
end


function n = linkNode(stepOn, applyAuto, title, field, target)
if ~stepOn
    n = node("off", title, "step not run", target);
elseif applyAuto
    n = node("link", title, "manual + automatic", target);
else
    n = node("link", title, "manual only (" + field + " or detection off)", target);
end
end


function n = sortingTree(cfg, d)
% The recording, with the common reference and the artifact periods
% erased, goes to a .bin and into Kilosort4, which crops (tmin/tmax) and,
% only when the .bin carries no common reference, references (do_CAR)
% itself. A SpikeInterface sorter takes the same .bin (spikeInterfaceTree).
S = cfg.Sorting; K = S.KS4;
A = cfg.Artifacts;

if K.tmin > 0 || isfinite(K.tmax)
    crop = node("op", "Crop", sprintf("%g - %s s", K.tmin, ternary(isfinite(K.tmax), sprintf("%g", K.tmax), "end")), "ks4.tmin,ks4.tmax");
else
    crop = node("off", "Crop", "whole recording", "ks4.tmin,ks4.tmax");
end

if ~isempty(d) && d.ProbeFile ~= ""
    probe = fileName(d.ProbeFile);
elseif cfg.Probe.DefaultProbeFile ~= ""
    probe = "default: " + fileName(cfg.Probe.DefaultProbeFile);
else
    probe = "per-dataset probe (none set)";
end
left = channelsLeftOut(cfg, d).all;   % the Probe tab's and the bad channels
if ~isempty(left)
    probe(end+1) = "excluding " + compactList(left);
end

blank = node("link", "Blank artifact periods", ...
    [ternary(A.Enabled && A.ApplyToSorting, "manual + automatic", "manual periods only"), ...
    ternary(A.Fill == "noise", "noise-filled", "zeroed") + " before the .bin is written"], ...
    "ArtApplySortingCheckBox,ArtFillDropDown");
binFile = "<Name>.bin (toBin)";
if S.BinDir ~= ""
    binLeaf = fileName(regexprep(S.BinDir, '[\\/]+$', ''));   % the folder's own name: a whole path overflows the box
    if binLeaf == ""; binLeaf = S.BinDir; end
    binFile = "<Name>.bin in " + binLeaf + " (toBin)";
end
binLines = ["the recording, int16, channel-interleaved", binFile];
if cfg.ICA.Enabled && icaBeforeReference(cfg)
    binLines = ["the recording, ICA denoised first,", "int16, channel-interleaved", binFile];
elseif cfg.ICA.Enabled
    binLines = ["the recording, referenced, then ICA denoised,", "int16, channel-interleaved", binFile];
end
if isfield(S, 'BinFilter') && S.BinFilter
    if S.BinLowpassHz > 0
        band = sprintf("band-pass %g-%g Hz", S.BinHighpassHz, S.BinLowpassHz);
    else
        band = sprintf("high-pass %g Hz", S.BinHighpassHz);
    end
    binLines = [binLines(1:end-1), band + " (also what phy shows)", binLines(end)];
else
    binLines = [binLines(1:end-1), "broadband (unfiltered)", binLines(end)];
end
writeBin = node("stage", "Write .bin", binLines, "SortBinDirField,SortBinFilterCheckBox,PythonExeField,CondaEnvField");
attach = node("op", "Attach probe map", [probe, "chanMap indexes .bin rows"], "ProbeDatasetDropDown,ProbeDefaultField,ExcludeChannelsField");
if S.Sorter ~= "kilosort4"
    n = spikeInterfaceTree(cfg, S, {blank, writeBin, attach});
    return
end

hp = node("op", "KS4 high-pass", sprintf("%g Hz", K.highpass_cutoff), "ks4.highpass_cutoff");
ks4 = EphysPipelineConfig.ks4Settings(S);
if cfg.Reference.Mode ~= "none"
    ksCar = node("off", "KS4 CAR", ["off (do_CAR = false): the .bin", ...
        ternary(cfg.ICA.Enabled, "already carries ICA and the common reference", "already carries the common reference")], "ArtRefDropDown");
elseif isfield(ks4, 'do_CAR') && isequal(ks4.do_CAR, false)
    ksCar = node("off", "KS4 CAR", "off (do_CAR = false in the extra settings)", "ExtraSettingsArea");
else
    ksCar = node("op", "KS4 CAR", ["do_CAR: median across the probe's channels", "the one common reference here"], "ExtraSettingsArea");
end
art = onOff(isfinite(K.artifact_threshold), "KS4 artifact threshold", ...
    sprintf("zero batches >= %g ADC counts", K.artifact_threshold), "off", "ks4.artifact_threshold");
white = node("op", "Whitening", [sprintf("%d nearest channels", K.whitening_range), ...
    sprintf("batch %d samples", K.batch_size)], "ks4.whitening_range,ks4.batch_size,ks4.nskip");
drift = onOff(K.nblocks > 0, "Drift correction", ...
    [sprintf("nblocks %d", K.nblocks), sprintf("sig_interp %g um", K.sig_interp)], "off (nblocks = 0)", ...
    "ks4.nblocks,ks4.sig_interp,ks4.binning_depth,ks4.dmin,ks4.dminx");
det = node("op", "Template matching", [sprintf("Th_universal %g, Th_learned %g", K.Th_universal, K.Th_learned), ...
    sprintf("Th_single_ch %g, nt %d samples", K.Th_single_ch, K.nt)], ...
    "ks4.Th_universal,ks4.Th_learned,ks4.Th_single_ch,ks4.nt");
clu = node("op", "Clustering", sprintf("ACG %g, CCG %g", K.acg_threshold, K.ccg_threshold), ...
    "ks4.acg_threshold,ks4.ccg_threshold,ks4.cluster_neighbors,ks4.x_centers");
outTarget = "SortDatasetDropDown,SortUseFolderButton,SortPhyButton";
ksStage = "KSOptimizeButton,KSResetButton";

out = node("out", "Sorted units", ["kilosort4/", "phy-ready"], outTarget);

n = step("sorting", "Sorting", S.Enabled, sortingNote(S), ...
    "SortEnableCheckBox,SortSkipExistingCheckBox,ExecModeDropDown,DryRunCheckBox", ...
    {blank, writeBin, attach, ...
    node("stage", "Kilosort4", "run_kilosort", ksStage), ...
    crop, hp, ksCar, art, white, drift, det, clu, out});
end


function n = spikeInterfaceTree(cfg, S, first)
% A SpikeInterface sorter on the .bin Kilosort4 would sort (FIRST: the
% artifact periods erased, the .bin, the probe): its own preprocessing,
% less a second common reference, then run_si.py's templates and labels.
sorter = S.Sorter;
target = "SortSorterDropDown,SIParamsArea";
if cfg.Reference.Mode ~= "none"
    ref = node("off", "Its common reference", ["kept out: the .bin", ...
        ternary(cfg.ICA.Enabled, "already carries ICA and the common reference", "already carries the common reference")], "ArtRefDropDown");
else
    ref = node("op", "Its common reference", ["its own (spykingcircus2, tridesclous2, ...", "on 32 channels or more): the one here"], target);
end
p = strtrim(EphysPipelineConfig.siParams(S));
params = node(ternary(p == "", "off", "op"), "Parameters", ...
    ternary(p == "", "SpikeInterface's defaults", "Sorting.SIParams." + sorter + " over the defaults"), target);
own = node("op", "Its own preprocessing", ["filtering, whitening, drift correction", "as " + sorter + " does them"], target);
post = node("op", "Templates, amplitudes, positions", ["300 Hz high-pass of the .bin", "(SortingAnalyzer, quality metrics)"], "");
labels = node("op", "Labels", ["good / mua by the", "good-unit criteria (Review tab)"], "LoadReviewButton");
out = node("out", "Sorted units", ["si_" + sorter + "/", "phy-ready"], "SortDatasetDropDown,SortUseFolderButton,SortPhyButton");
n = step("sorting", "Sorting", S.Enabled, sortingNote(S), ...
    "SortEnableCheckBox,SortSkipExistingCheckBox,ExecModeDropDown,DryRunCheckBox", ...
    [first, {node("stage", sorter, ["SpikeInterface", "run_sorter (run_si.py)"], target), ...
    ref, params, own, post, labels, out}]);
end


function txt = sortingNote(S)
txt = EphysDataset.sorterLabel(S.Sorter) + " on a .bin, runs " + S.Execution;
if S.Execution == "background"
    txt = txt + " (" + S.MaxConcurrent + " at a time)";
end
if ~isempty(S.Devices); txt = txt + ", on " + strjoin(S.Devices, " / "); end
if S.DryRun; txt = txt + ", dry run (writes run files only)"; end
if S.SkipExisting; txt = txt + ", skips datasets already sorted"; end
txt = txt + ".";
end


function n = signalsTree(cfg, dsName, downstream)
%signalsTree  DOWNSTREAM (the steps reading the extract, a cell array)
%   hang from the first signal file.
%   The channel selection comes first, and the artifact periods are erased
%   in the amplifier data LFP / MUA / SPIKE derive from. Each of those says
%   whether it takes the common reference drawn above the steps (taken over
%   every channel, before the selection); AUX and the digital inputs come
%   from the read as they are.
G = cfg.Signals;
A = cfg.Artifacts;
types = ["LFP" "MUA" "SPIKE" "AUX" "CSD"];
host = types(find([G.LFP G.MUA G.SPIKE G.AUX G.CSD], 1));
kids = @(type) downstreamUnder(host, type, downstream);
refFirst = ~icaBeforeReference(cfg);
% With the reference before ICA, a signal that takes ICA takes the reference
% too (the model is fitted on referenced data), ticked for it or not.
stage = @(type, on) ampHead(cfg.Reference.Mode, type, on || (refFirst && cfg.ICA.Enabled && G.(type + "_ICA")), ...
    cfg.Reference.Local, cfg.ICA.Enabled, G.(type + "_ICA"), refFirst);

sel = strings(1, 0);
if G.KeepChannels ~= ""; sel(end+1) = "keep " + G.KeepChannels; end
if G.ExcludeHandling == "drop"; sel(end+1) = "drop manifest exclusions"; end
chanTarget = "ConvKeepChannelsField,ConvExcludeHandlingDropDown";
if isempty(sel)
    chan = node("off", "Channel selection", "all amplifier channels", chanTarget);
else
    chan = node("op", "Channel selection", sel, chanTarget);
end

branches = cell(1, 6);   % LFP, MUA, SPIKE, AUX, the events, CSD
if G.LFP
    [band, notch] = rateFilterNodes(G, "LFP", "LFP rate");
    branches{1} = chain([stage("LFP", G.LFP_Reference), { ...
        node("op", "Resample", sprintf("-> %g Hz (anti-aliased)", G.LFP_Fs), "ConvLFPFsField"), band, notch}, ampTail(G, "LFP", dsName, kids("LFP"))]);
else
    branches{1} = node("off", "LFP", "not computed", "ConvLFPCheckBox");
end
if G.MUA
    branches{2} = chain([stage("MUA", G.MUA_Reference), { ...
        node("op", "Butterworth bandpass", [sprintf("%g - %g Hz, order 4", G.MUA_bpLoHi), "zero-phase at original rate"], ...
            "ConvMUALoField,ConvMUAHiField"), ...
        node("op", "Rectify", "|x|", "ConvMUACheckBox"), ...
        node("op", "Integrate", [sprintf("Butterworth low-pass %g Hz, order 4", G.MUA_IntegrationHz), "zero-phase at original rate"], ...
            "ConvMUAIntegrationField"), ...
        node("op", "Resample", sprintf("-> %g Hz", G.MUA_Fs), "ConvMUAFsField")}, ampTail(G, "MUA", dsName, kids("MUA"))]);
else
    branches{2} = node("off", "MUA", "not computed", "ConvMUACheckBox");
end
if G.SPIKE
    rs = onOff(~G.SPIKE_KeepOriginal, "Resample", sprintf("-> %g Hz", G.SPIKE_Fs), "off (original rate)", ...
        "ConvSpikeOrigCheckBox,ConvSpikeFsField");
    branches{3} = chain([stage("SPIKE", G.SPIKE_Reference), {rs, ...
        node("op", "Butterworth bandpass", [sprintf("%g - %g Hz, order 4", G.SPIKE_bpLoHi), "zero-phase"], ...
            "ConvSpikeLoField,ConvSpikeHiField")}, ampTail(G, "SPIKE", dsName, kids("SPIKE"))]);
else
    branches{3} = node("off", "SPIKE", "not computed", "ConvSPIKECheckBox");
end
if G.AUX
    branches{4} = chain({node("stage", "AUX", "headstage accelerometer", "ConvAUXCheckBox"), ...
        node("op", "No processing", "volts at the aux rate", "ConvAUXCheckBox"), outNode(G, "AUX", dsName, kids("AUX"))});
else
    branches{4} = node("off", "AUX", "not computed", "ConvAUXCheckBox");
end
if G.CSD
    [band, notch] = rateFilterNodes(G, "CSD", "the CSD potentials' rate");
    branches{6} = chain([stage("CSD", G.CSD_Reference), { ...
        node("op", "Resample", sprintf("-> %g Hz (anti-aliased)", G.CSD_Fs), "ConvCSDFsField"), band, notch, ...
        csdEstimateNode(G), outNode(G, "CSD", dsName, kids("CSD"))}]);
else
    branches{6} = node("off", "CSD", "not computed", "ConvCSDCheckBox");
end
ev = "[t_on t_off] s per line";
if ~isempty(G.InvertedLines); ev(end+1) = "inverted: " + join(G.InvertedLines, ", "); end
named = G.LabelField + " names";
if ~isempty(G.LineNames); named = [named, numel(G.LineNames) + " renamed (Trials tab)"]; end
events = node("out", "Events", "in every extract file", "ConvLabelFieldDropDown");
if isempty(host); events.children = downstream; end
branches{5} = chain({node("stage", "Digital inputs", named, "ConvLabelFieldDropDown"), ...
    node("op", "Edge detection", ev, "TrialsLinesTable"), events});

eraseTarget = "SigBlankArtifactsCheckBox,ArtApplySignalsCheckBox";
if G.BlankArtifacts
    erase = node("link", "Erase artifact periods", ...
        [ternary(A.Enabled && A.ApplyToSignals, "manual + automatic", "manual periods only"), ...
        "a line across each, before any filter", "recorded in every file"], eraseTarget);
else
    erase = node("off", "Erase artifact periods", "off (as recorded)", eraseTarget);
end
erase.children = branches([1:3 6]);
chan.children = {erase};
read = node("op", "Read whole recording", "single precision, uV", "SigEnableCheckBox");
read.children = [{chan}, branches(4:5)];
n = step("signals", "Signals", G.Enabled, "", "SigEnableCheckBox", {read});
end


function head = ampHead(ref, type, on, local, ica, icaOn, refFirst)
%ampHead  The first box of an amplifier signal's branch: the signal, which
%   says the ICA denoising (ICA: ICA.Enabled; ICAON: its <TYPE>_ICA) and
%   the reference it takes (ON: its <TYPE>_Reference; LOCAL:
%   Reference.Local, the local reference first). ICA and ICAON are left
%   out for the page drawn without ICA. REFFIRST (false): the reference
%   comes before ICA (Denoise.Order), so ICA is said after it.
if nargin < 5; ica = false; icaOn = false; end
if nargin < 7; refFirst = false; end
target = "Conv" + type + "CheckBox,SigRef" + type + "CheckBox";
pre = "";
if on && local; pre = "local, then "; end
if on && ref ~= "none"
    lines = ["amplifier", pre + "common " + upper(ref) + " referenced"];
elseif on && local
    lines = ["amplifier", "local referenced (no common reference)"];
else
    lines = ["amplifier", "as recorded (no common reference)"];
end
if ica   % in the order the reads take them: ICA first by default, before what it says about the reference
    target = target + ",SigICA" + type + "CheckBox";
    if icaOn && lines(2) == "as recorded (no common reference)"
        lines(2) = "no common reference";   % denoised: no longer as recorded
    end
    icaLine = ternary(icaOn, "ICA denoised", "no ICA (not ticked)");
    if refFirst
        lines = [lines, icaLine];
    else
        lines = [lines(1), icaLine, lines(2)];
    end
end
head = {node("stage", type, lines, target)};
end


function k = downstreamUnder(host, type, downstream)
%downstreamUnder  DOWNSTREAM under the file of signal HOST, {} under the others.
if isequal(host, type); k = downstream; else; k = {}; end
end


function [band, notch] = rateFilterNodes(G, type, rateText)
%rateFilterNodes  The band filter and the notch boxes of an LFP-like signal
%   (TYPE "LFP" or "CSD": <TYPE>_HighpassOn ... <TYPE>_NotchBW); RATETEXT
%   names the rate the zero-phase filters are designed at.
on = [G.(type + "_HighpassOn"), G.(type + "_LowpassOn")];
hz = [G.(type + "_HighpassHz"), G.(type + "_LowpassHz")];
bandTarget = "Conv" + type + "HighpassCheckBox,Conv" + type + "HighpassField,Conv" + type + "LowpassCheckBox,Conv" + type + "LowpassField";
if all(on)
    band = node("op", "Butterworth bandpass", [sprintf("%g - %g Hz, order 4", hz), "zero-phase at " + rateText], bandTarget);
elseif on(1)
    band = node("op", "Butterworth high-pass", [sprintf("%g Hz, order 4", hz(1)), "zero-phase at " + rateText], bandTarget);
elseif on(2)
    band = node("op", "Butterworth low-pass", [sprintf("%g Hz, order 4", hz(2)), "zero-phase at " + rateText], bandTarget);
else
    band = node("off", "Band filter", "none (resample anti-aliasing only)", bandTarget);
end
notch = onOff(G.(type + "_NotchOn"), "Notch", [G.(type + "_NotchHz") + " Hz", ...
    sprintf("width %g Hz, order 2, zero-phase", G.(type + "_NotchBW"))], "off", ...
    "Conv" + type + "NotchCheckBox,Conv" + type + "NotchField,Conv" + type + "NotchBWField");
end


function n = csdEstimateNode(G)
%csdEstimateNode  The box that estimates the CSD from the potentials: the
%   method, how R and lambda are chosen (kCSD), the tissue (iCSD) and the
%   depths it is estimated at (Signals.CSD_Method ... CSD_KExtMm).
target = "ConvCSDMethodDropDown";
lines = strings(1, 0);
switch G.CSD_Method
    case "spline";   title = "iCSD spline";
    case "delta";    title = "iCSD delta source";
    case "step";     title = "iCSD step";
    case "standard"; title = "iCSD standard (second difference)";
    otherwise;       title = "kCSD";
end
if G.CSD_Method == "kcsd"
    if G.CSD_Layout == "2d"
        lines(end+1) = "(x, depth) over each shank";
    else
        lines(end+1) = "a depth profile per column";
    end
    switch G.CSD_KSelect
        case "cv";     lines(end+1) = sprintf("R and lambda: cross-validated on %g samples", G.CSD_KSampleN);
        case "lcurve"; lines(end+1) = sprintf("R and lambda: L-curve on %g samples", G.CSD_KSampleN);
        otherwise;     lines(end+1) = sprintf("R %g mm, lambda %g (fixed)", G.CSD_KR, G.CSD_KLambda);
    end
    target = target + ",ConvCSDLayoutDropDown,ConvCSDKSelectDropDown";
else
    lines(end+1) = sprintf("conductivity %g S/m", G.CSD_Cond);
    switch G.CSD_Method
        case "spline"; lines(end+1) = sprintf("diameter %g mm, smoothing %g mm", G.CSD_DiamMm, G.CSD_SmoothMm);
        case "step";   lines(end+1) = sprintf("diameter %g mm, smoothing %g mm", G.CSD_DiamMm, G.CSD_SmoothMm);
        case "delta";  lines(end+1) = sprintf("diameter %g mm, %s", G.CSD_DiamMm, ternary(G.CSD_ThreePoint, "3-point smoothing", "no smoothing"));
        otherwise;     lines(end+1) = ternary(G.CSD_ThreePoint, "3-point smoothing", "no smoothing") + ...
                           ternary(G.CSD_Vaknin, ", Vaknin end channels", "");
    end
    target = target + ",ConvCSDCondField";
end
if G.CSD_Grid == "step"
    lines(end+1) = sprintf("every %g um (at most a column's spacing)", G.CSD_StepUm);
else
    lines(end+1) = "at the electrode sites";
end
bad = G.BadMode ~= "none" || G.ExcludeHandling == "interpolate";   % the channels the step would interpolate for the other signals
if bad
    lines(end+1) = "bad channels: their potentials are left out, never interpolated";
    if ismember(G.CSD_Method, ["delta" "step" "standard"])
        lines(end+1) = "a column with one stops with an error (use spline or kCSD)";
    elseif G.CSD_Grid == "sites"
        lines(end+1) = "their sites are still points, estimated from the good sites";
    end
    target = target + ",ConvBadModeDropDown,ConvBadListField";
end
lines(end+1) = "uA/mm^3, positive = source";
target = target + ",ConvCSDGridDropDown,ConvCSDStepUmField";
n = node("op", "Estimate the CSD", [title, lines], target);
end


function n = badNode(G)
%badNode  The bad-channel interpolation box of an amplifier signal.
lines = strings(1, 0);
switch G.BadMode
    case "manual"; lines(end+1) = "list: " + G.BadList;
    case "auto";   lines(end+1) = sprintf("auto: |z(RMS of LFP)| > %g", G.BadThreshold);
end
if G.ExcludeHandling == "interpolate"; lines(end+1) = "+ manifest exclusions"; end
badTarget = "ConvBadModeDropDown,ConvBadThresholdField,ConvBadListField";
if isempty(lines)
    n = node("off", "Bad channels", "none interpolated", badTarget);
else
    n = node("op", "Interpolate bad channels", [lines, "from the nearest probe sites", "(makima across columns without a probe)"], badTarget);
end
end


function tail = ampTail(G, type, dsName, kids)
%ampTail  Bad-channel interpolation, remap and the file of one amplifier signal.
remap = onOff(G.ChannelRemap ~= "", "Channel remap", G.ChannelRemap, "off", "ConvRemapField");
tail = {badNode(G), remap, outNode(G, type, dsName, kids)};
end


function n = outNode(G, type, dsName, kids)
if G.SeparateFiles
    f = dsName + G.Suffix + "_" + type + ".mat";
else
    f = dsName + G.Suffix + ".mat";
end
n = node("out", type + " file", [f, G.MatVersion], ...
    "ConvOutputDirField,ConvSuffixField,ConvSeparateFilesCheckBox,ConvMatVersionDropDown,SigOverwrite" + type + "CheckBox");
n.children = kids;
end


function n = spikesTree(cfg, dsName)
K = cfg.Spikes;
A = cfg.Artifacts;

chunk = ["max chunk " + numOr(K.MaxChunkSamples, "auto") + " samples", ...
    "edge pad " + msOrAuto(K.EdgePadMs, "auto (>= 10 ms)"), parallelText(cfg.Parallel)];
if cfg.ICA.Enabled && icaBeforeReference(cfg)
    chunk(end+1) = "ICA denoised, then the reference";
elseif cfg.ICA.Enabled
    chunk(end+1) = "the reference, then ICA denoised";
end
switch K.Channels
    case "all";             ch = "all";
    case "excludeManifest"; ch = "all minus manifest exclusions";
    otherwise;              ch = "list: " + K.ChannelList;
end
filtTarget = "SpkFilterCheckBox,SpkBandLoField,SpkBandHiField,SpkFilterOrderField";
if K.Filter
    filt = node("op", "Butterworth bandpass", sprintf("%g - %g Hz, order %d", K.Band, K.FilterOrder), filtTarget);
else
    filt = node("off", "Bandpass filter", "off (raw trace)", filtTarget);
end

switch K.Polarity
    case "negative"; pol = "x < -thr";
    case "positive"; pol = "x > thr";
    otherwise;       pol = "|x| > thr";
end
switch K.ThresholdMethod
    case "mad";        how = "thr = " + numOr(K.Threshold, "4") + " x MAD/0.6745";
    case "std";        how = "thr = " + numOr(K.Threshold, "4") + " x SD";
    case "rms";        how = "thr = " + numOr(K.Threshold, "4") + " x RMS";
    case "percentile"; how = "thr = " + numOr(K.Threshold, "99.9") + "th percentile of |x|";
    otherwise;         how = "thr = " + numOr(K.Threshold, "?") + " uV";
end
lines = [pol, how];
if K.ThresholdMethod ~= "absolute" && K.ThresholdScope == "recording"
    lines(end+1) = "per channel, noise over the whole recording";
elseif K.ThresholdMethod ~= "absolute"
    lines(end+1) = "per chunk and channel";
end
thr = node("op", "Threshold", lines, "SpkThreshMethodDropDown,SpkThresholdField,SpkPolarityDropDown,SpkThreshScopeDropDown");

align = onOff(K.Align ~= "none", "Align", sprintf("to %s within %g ms", K.Align, K.AlignWindowMs), "off (first crossing)", ...
    "SpkAlignDropDown,SpkAlignWindowField");
minP = node("op", "Minimum period", sprintf("%g ms between events", K.MinPeriodMs), "SpkMinPeriodField");
maxA = onOff(isfinite(K.MaxAmplitudeUV), "Amplitude cap", sprintf("drop |amplitude| > %g uV", K.MaxAmplitudeUV), "off", "SpkMaxAmpField");
coinc = onOff(K.Coincidence ~= "none", "Coincident spikes", ...
    [sprintf("sites within %g um on the probe, troughs within %g ms", K.CoincidenceRadiusUm, K.CoincidenceJitterMs), ...
    ternary(K.Coincidence == "tag", "copies tagged (eventId, primary)", "copies removed, the largest kept")], ...
    "off (each channel on its own)", "SpkCoincModeDropDown,SpkCoincRadiusField,SpkCoincJitterField");
wave = onOff(K.Waveforms, "Waveforms", [sprintf("[%g %g] ms", K.WindowMs), K.WaveformSource + " trace", "edges: " + K.EdgeHandling], ...
    "off (timestamps only)", "SpkWaveformsCheckBox,SpkWinBeforeField,SpkWinAfterField,SpkWaveSourceDropDown,SpkEdgeDropDown");
% The artifact periods: erased before the filter (the step then hangs from
% them), or the events inside them rejected after detection.
artTarget = "SpkArtifactModeDropDown,ArtApplySpikesCheckBox";
periods = ternary(A.Enabled && A.ApplyToSpikes, "manual + automatic", "manual periods only");
erase = {};
switch K.ArtifactMode
    case "erase"
        erase = {node("link", "Erase artifact periods", [periods, "NaN: out of the thresholds,", "a line across each for the filter"], artTarget)};
        rej = {};
    case "reject"
        rej = {node("link", "Reject artifact periods", [periods, "events inside them dropped"], artTarget)};
    otherwise
        rej = {node("off", "Artifact periods", "ignored", artTarget)};
end
out = node("out", "Detected spikes", [dsName + K.Suffix + ".mat", K.MatVersion], ...
    "SpkOutputDirField,SpkSuffixField,SpkOverwriteCheckBox,SpkMatVersionDropDown");

n = step("spikes", "Spikes", K.Enabled, "", "SpkEnableCheckBox", ...
    [{node("op", "Stream chunks", chunk, "SpkChunkField,SpkEdgePadField"), ...
    node("op", "Channels", ch, "SpkChannelsDropDown,SpkChannelListField")}, erase, ...
    {filt, thr, align, minP, maxA, coinc, wave}, rej, {out}]);
end


function n = exportTree(cfg, dsName)
E = cfg.Export;
in = "Signals extract: " + joinOr(E.Signals, "every signal");
if E.IncludeUnits; in(end+1) = "sorted units: " + joinOr(E.Groups, "every non-noise cluster"); end
if E.IncludeEvents; in(end+1) = "digital events"; end

kids = {};
if ismember("nwb", E.Formats)
    kids{end+1} = chain({node("op", "NWB 2 (pynwb)", ["electrodes on the probe, signals, units with quality metrics", ...
        "paired trials, digital lines, erased periods", ternary(E.NWB.Inspect, "checked with nwbinspector", "not inspected")], ...
        "ExpNWBCheckBox,ExpNWBLocationField,ExpNWBSpeciesField,ExpNWBPythonField,ExpNWBInspectCheckBox"), ...
        node("out", "NWB file", [dsName + ".nwb", "HDF5"], "ExpOutputDirField,ExpOverwriteCheckBox")});
end
if isempty(kids)
    kids = {node("off", "Formats", "none ticked", "ExpNWBCheckBox")};
end
inputs = node("data", "Export inputs", in, "ExpSignalsField,ExpUnitsCheckBox,ExpGroupsField,ExpEventsCheckBox");
inputs.children = kids;
n = step("export", "Export", E.Enabled, "", "ExpEnableCheckBox", {inputs});
end


function n = analysisTree(cfg)
%analysisTree  The Analysis step: the analysis config it runs (read here for
%   its figures, when it can be), what it reads and the files it writes.
An = cfg.Analysis;
fileTarget = "AnaConfigField,AnaFiguresTable";
f = strtrim(An.ConfigFile);
acfg = [];
if f == ""
    plots = node("off", "Analysis config", "none chosen", fileTarget);
else
    [~, b, x] = fileparts(f);
    [acfg, msg] = EphysPipelineConfig.loadAnalysisConfig(f);
    if isempty(acfg)
        plots = node("off", "Analysis config", [string(b) + string(x), msg], fileTarget);
    else
        [~, ~, what] = figureUse(acfg);
        ref = acfg.Defaults.EventRef;
        win = acfg.Defaults.Window;
        plots = node("op", "Figures of " + string(b) + string(x), [what, ...
            sprintf("aligned to the %s of %s, [%g %g] s", ref.edge, ref.line, win.pre, win.post)], fileTarget);
    end
end
in = ["Signals extract: events and signals", "behavior file: the paired trials"];
units = true;
detected = true;
if ~isempty(acfg); [units, detected] = figureUse(acfg); end
if units; in(end+1) = "sorted units"; end
if detected; in(end+1) = "detected spikes (Spikes file)"; end
outs = {onOff(An.Figures, "Figure files", "each figure's pages, as the analysis config's Export says", ...
    "off (Write the figure files)", "AnaFiguresCheckBox"), ...
    onOff(An.Report, "Report", "HTML / PDF over the selected datasets, as its Report says", ...
    "off (Write the report)", "AnaReportCheckBox")};
for k = 1:numel(outs)
    if outs{k}.kind == "op"; outs{k}.kind = "out"; end
end
plots.children = outs;
inputs = node("data", "Analysis inputs", in, fileTarget);
inputs.children = {plots};
n = step("analysis", "Analysis", An.Enabled, "the selected datasets, not the config's own source", ...
    "AnaEnableCheckBox", {inputs});
end


% =========================================================================
% node helpers
% =========================================================================

function n = node(kind, title, detail, target)
%node  One box: kind src | step | stage | op | off | link | data | out.
%   TARGET is what a click on the box opens: the app property name of a
%   control, ks4.<parameter> for a Kilosort4 field, or several of those
%   separated by commas (the first one decides the tab). "" = not clickable.
%   Set n.children afterwards to hang boxes under it.
if nargin < 3; detail = strings(1, 0); end
if nargin < 4; target = ""; end
n = struct('kind', string(kind), 'title', string(title), 'detail', {string(detail)}, ...
    'target', string(target), 'children', {{}}, 'key', "", 'dim', false);
end


function n = step(key, title, enabled, note, target, stages)
%step  One step's branch: its box (in the step's color, with its enabled
%   badge and NOTE; TARGET is what the box opens) over the chain of STAGES.
%   A disabled step's boxes are faded, down to the next step that hangs
%   from it, which fades by its own state.
n = node("step", title, note, target);
n.key = string(key);
n = chain([{n}, stages]);
if ~enabled
    n = fade(n);
end
end


function n = fade(n)
n.dim = true;
for k = 1:numel(n.children)
    if n.children{k}.kind ~= "step"
        n.children{k} = fade(n.children{k});
    end
end
end


function n = onOff(on, title, detailOn, detailOff, target)
if nargin < 5; target = ""; end
if on
    n = node("op", title, detailOn, target);
else
    n = node("off", title, detailOff, target);
end
end


function n = chain(list)
%chain  Nest LIST{k+1} under LIST{k}: a straight run of stages.
n = list{end};
for k = numel(list) - 1:-1:1
    p = list{k};
    p.children = [p.children, {n}];
    n = p;
end
end


function n = hangFromEnd(n, kids)
%hangFromEnd  Hang KIDS under the last box of the straight run N starts
%   (chain, step), keeping their own faded state.
if isempty(n.children)
    n.children = kids;
else
    n.children{end} = hangFromEnd(n.children{end}, kids);
end
end


% =========================================================================
% rendering
% =========================================================================

function h = treeHTML(raw, steps, post)
%treeHTML  The "tree" layout: every step hangs from one recording box
%   (under the last box of RAW's run). With POST (the denoising after
%   Detection's place: {} or one run), Artifacts hangs at the end of RAW
%   and the other steps under the end of POST, which hangs beside it.
if ~isempty(post)
    art = cellfun(@(s) s.key == "artifacts", steps);
    steps = [steps(art), {hangFromEnd(post{1}, steps(~art))}];
end
raw = hangFromEnd(raw, steps);
h = "<div class=""card""><div class=""tree""><ul>" + nodeHTML(raw) + "</ul></div></div>";
end


function h = stepsHTML(raw, steps, post)
%stepsHTML  The "steps" layout: a tree per step from the recording box, then
%   the steps hung from their outputs as downstream trees, each under a box
%   for the file it reads. With POST (as treeHTML), every step but
%   Artifacts reads through POST too.
top = strings(1, 0); down = strings(1, 0);
for k = 1:numel(steps)
    [s, cut] = detach(steps{k}, steps{k}.title);
    if ~isempty(post) && s.key ~= "artifacts"
        s = hangFromEnd(post{1}, {s});
    end
    r = hangFromEnd(raw, {s});
    top(end+1) = treeCard(r); %#ok<AGROW>
    for j = 1:numel(cut)
        down(end+1) = treeCard(cut{j}); %#ok<AGROW>
    end
end
h = "<h2>From the raw recording</h2><div class=""cards"">" + join(top, "") + "</div>";
if ~isempty(down)
    h = h + "<h2>Downstream (reads step outputs)</h2><div class=""cards"">" + join(down, "") + "</div>";
end
end


function [n, cut] = detach(n, owner)
%detach  Take the step boxes hung below N off it. CUT holds each one under a
%   copy of the box it hung from, drawn as an input from step OWNER.
cut = {};
keep = true(1, numel(n.children));
for k = 1:numel(n.children)
    c = n.children{k};
    if c.kind == "step"
        in = node("data", n.title, "from " + owner, n.target);
        [c, more] = detach(c, c.title);
        in.children = {c};
        cut = [cut, {in}, more]; %#ok<AGROW>
        keep(k) = false;
    else
        [n.children{k}, more] = detach(c, owner);
        cut = [cut, more]; %#ok<AGROW>
    end
end
n.children = n.children(keep);
end


function h = treeCard(root)
h = "<div class=""card""><div class=""tree""><ul>" + nodeHTML(root) + "</ul></div></div>";
end


function h = nodeHTML(n)
%nodeHTML  One box and, below it, the boxes hung from it. A step box sets
%   its step's color for its whole branch (class c-<key> on its <li>).
detail = "";
if ~isempty(n.detail)
    detail = "<div class=""d"">" + join(esc(n.detail), "<br>") + "</div>";
end
title = esc(n.title);
if n.kind == "step"
    title = title + ternary(n.dim, " <span class=""badge"">disabled</span>", " <span class=""badge on"">enabled</span>");
end
li = "<li>";
if n.key ~= ""; li = "<li class=""c-" + n.key + """>"; end
h = li + "<span class=""cl""></span><span class=""cr""></span><div class=""n k-" + n.kind + ternary(n.dim, " dim", "") + """" ...
    + navAttr(n.target, n.title) + "><div class=""t"">" + title + "</div>" + detail + "</div>";
if ~isempty(n.children)
    h = h + "<span class=""stem""></span><ul>" + joinHTML(cellfun(@nodeHTML, n.children, "UniformOutput", false)) + "</ul>";
end
h = h + "</li>";
end


function a = navAttr(target, title)
%navAttr  The attributes setup() looks for to make a box open its controls.
if strlength(target) == 0
    a = "";
else
    a = " data-nav=""" + esc(target) + """ data-title=""" + esc(title) + """";
end
end


function h = joinHTML(parts)
%joinHTML  Concatenate a cell array of HTML strings.
h = join([string.empty(1, 0), parts{:}], "");
if isempty(h); h = ""; end
end


function h = legendHTML()
items = [ ...
    "<span class=""n k-src"">recording</span>", ...
    "<span class=""n k-step"">step</span>", ...
    "<span class=""n k-stage"">stage</span>", ...
    "<span class=""n k-op"">processing</span>", ...
    "<span class=""n k-off"">off in this config</span>", ...
    "<span class=""n k-link"">artifact periods</span>", ...
    "<span class=""n k-data"">input from a step</span>", ...
    "<span class=""n k-out"">written</span>"];
h = "<div class=""legend"">" + join(items, "") + "</div>";
end


function s = js()
%js  Page script: make every box with a target open it in the app.
%   setup() is called only by the app's HTML component (matlab.ui.control.HTML),
%   so a saved page keeps its boxes plain: the class it adds to <body> is what
%   turns on the pointer, the hover and the hint line. It also puts the page
%   back at the zoom it was left in, and reports each zoom or pan (flowZoom).
s = join([ ...
    "function setup(htmlComponent) {"
    "  document.body.classList.add('live');"
    "  flowZoom.restore(htmlComponent.Data);"
    "  flowZoom.onChange(function (v) { htmlComponent.sendEventToMATLAB('zoom', v); });"
    "  var boxes = document.querySelectorAll('[data-nav]');"
    "  for (var i = 0; i < boxes.length; i++) {"
    "    (function (el) {"
    "      el.setAttribute('tabindex', '0');"
    "      el.setAttribute('role', 'button');"
    "      el.title = 'Open this setting';"
    "      var open = function (e) {"
    "        e.preventDefault();"
    "        el.classList.add('picked');"
    "        window.setTimeout(function () { el.classList.remove('picked'); }, 500);"
    "        htmlComponent.sendEventToMATLAB('navigate', {"
    "          nav: el.getAttribute('data-nav'), title: el.getAttribute('data-title')});"
    "      };"
    "      el.addEventListener('click', open);"
    "      el.addEventListener('keydown', function (e) {"
    "        if (e.key === 'Enter' || e.key === ' ') { open(e); }"
    "      });"
    "    })(boxes[i]);"
    "  }"
    "}"
    ], newline);
end


function s = css()
s = join([ ...
    "body{font:12px/1.35 'Segoe UI',system-ui,sans-serif;color:#1f2328;background:#f4f5f7;margin:0;padding:10px 14px}"
    "h1{font-size:15px;margin:0 0 6px}"
    "h2{font-size:13px;margin:16px 0 8px;color:#57606a;font-weight:600}"
    ".zoomview{margin-top:6px;border-top:1px solid #d0d7de}"
    ".legend{--acc:#8c959f;--tint:#f0f1f3;display:flex;flex-wrap:wrap;gap:6px}"
    ".legend .n{display:inline-block;padding:2px 8px;min-width:0}"
    ".card{--acc:#8c959f;--tint:#f0f1f3;display:inline-block;min-width:100%;margin-top:12px;background:#fff;border:1px solid #d0d7de;border-radius:8px;padding:12px;box-sizing:border-box}"
    ".cards{display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start}"
    ".cards .card{min-width:0;max-width:100%;margin-top:0;overflow-x:auto}"
    ".badge{font-size:11px;font-weight:400;padding:0 6px;border-radius:9px;background:#eaeef2;color:#57606a}"
    ".badge.on{background:#dafbe1;color:#116329}"
    ".c-artifacts{--acc:#d9822b;--tint:#fdf0e2}"
    ".c-sorting{--acc:#8250df;--tint:#f1eafd}"
    ".c-signals{--acc:#1f7fbf;--tint:#e3f0fa}"
    ".c-spikes{--acc:#2e9e5b;--tint:#e3f5ea}"
    ".c-export{--acc:#6e7781;--tint:#eef0f2}"
    ".c-analysis{--acc:#9a6700;--tint:#fbf1d0}"
    ".tree ul{display:flex;justify-content:center;margin:0;padding:0}"
    ".tree li{list-style:none;position:relative;display:flex;flex-direction:column;align-items:center;padding:14px 5px 0}"
    ".tree li:only-child{padding-top:0}"
    ".tree .stem{width:2px;height:14px;background:#9aa4ae;flex:none}"
    ".tree .cl,.tree .cr{position:absolute;top:0;width:50%;height:14px;box-sizing:border-box;border-top:2px solid #9aa4ae}"
    ".tree .cl{left:0}"
    ".tree .cr{left:50%;margin-left:-1px;border-left:2px solid #9aa4ae}"
    ".tree li:first-child>.cl,.tree li:last-child>.cr{border-top:0 none}"
    ".tree li:only-child>.cl,.tree li:only-child>.cr{display:none}"
    % Left to right (<body class="lr">): the same tree with its axes swapped.
    "body.lr .zoomstage{width:max-content}"
    "body.lr .cards{flex-direction:column}"
    "body.lr .cards .card{max-width:none;overflow-x:visible}"
    "body.lr .tree ul{flex-direction:column;align-items:flex-start}"
    "body.lr .tree li{flex-direction:row;padding:5px 0 5px 14px}"
    "body.lr .tree li:only-child{padding:0}"
    "body.lr .tree .stem{width:14px;height:2px}"
    "body.lr .tree .cl,body.lr .tree .cr{left:0;width:14px;height:50%;margin-left:0;border-top:0 none;border-left:2px solid #9aa4ae}"
    "body.lr .tree .cl{top:0}"
    "body.lr .tree .cr{top:50%;margin-top:-1px;border-top:2px solid #9aa4ae}"
    "body.lr .tree li:first-child>.cl,body.lr .tree li:last-child>.cr{border-left:0 none}"
    ".n{box-sizing:border-box;min-width:120px;max-width:220px;padding:4px 8px;border:1px solid #d0d7de;border-left:4px solid var(--acc);border-radius:6px;background:#fff;text-align:left}"
    ".n .t{font-weight:600}"
    ".n .d{color:#57606a;font-size:11px}"
    ".k-src{background:#24292f;border-color:#24292f;color:#fff}"
    ".k-src .d{color:#d0d7de}"
    ".k-step{background:var(--tint);border-color:var(--acc);border-width:2px;border-left-width:6px;font-size:13px}"
    ".k-stage{background:var(--tint);font-size:12.5px}"
    ".k-off{border-style:dashed;border-left-style:dashed;border-left-color:#afb8c1;background:#f6f8fa;color:#8c959f}"
    ".k-off .d{color:#8c959f}"
    ".k-link{border-color:#d9822b;border-left-color:#d9822b;background:#fdf0e2;border-radius:12px}"
    ".k-data{border-style:double;border-width:3px;border-left-width:4px;background:#fff}"
    ".k-out{background:var(--tint);border-color:var(--acc)}"
    ".dim{opacity:.55}"
    % Clickable only in the app: setup() adds .live to <body> (see js()).
    ".note{font-size:11px;color:#57606a;margin:6px 0 0}"
    ".hint{display:none;font-size:11px;color:#57606a;margin:6px 0 0}"
    "body.live .hint{display:block}"
    "body.live [data-nav]{cursor:pointer}"
    "body.live .n[data-nav]:hover{border-color:var(--acc);box-shadow:0 0 0 2px rgba(31,127,191,.25)}"
    "body.live .n[data-nav]:focus-visible{outline:2px solid #1f7fbf;outline-offset:1px}"
    "body.live [data-nav].picked{box-shadow:0 0 0 3px rgba(31,127,191,.55)}"
    ], "");
end


% =========================================================================
% text helpers
% =========================================================================

function s = esc(s)
%esc  HTML-escape, then typeset the ASCII arrows / comparisons / units.
s = string(s);
s = replace(s, "&", "&amp;");
s = replace(s, "<", "&lt;");
s = replace(s, ">", "&gt;");
s = replace(s, """", "&quot;");
s = replace(s, "-&gt;", "&rarr;");
s = replace(s, "&gt;=", "&ge;");
s = replace(s, "&lt;=", "&le;");
s = replace(s, "+/-", "&plusmn;");
s = regexprep(s, " u([Vm])\>", " &micro;$1");
end


function t = numOr(v, fallback)
if isempty(v) || ~isfinite(v)
    t = string(fallback);
else
    t = sprintf("%g", v);
end
end


function t = msOrAuto(v, fallback)
if isfinite(v); t = sprintf("%g ms", v); else; t = string(fallback); end
end


function t = numList(v)
t = join(compose("%g", v(:).'), " - ");
end


function t = compactList(v)
v = sort(v(:).');
if numel(v) > 8
    t = join(compose("%d", v(1:8)), ", ") + sprintf(", ... (%d)", numel(v));
else
    t = join(compose("%d", v), ", ");
end
end


function t = joinOr(v, fallback)
if isempty(v); t = string(fallback); else; t = join(string(v), ", "); end
end


function t = parallelText(P)
if ~P.Enabled
    t = "serial";
elseif isfinite(P.MaxWorkers)
    t = sprintf("process pool, <= %g workers", P.MaxWorkers);
else
    t = "process pool, workers from free memory";
end
end


function t = fileName(p)
[~, b, e] = fileparts(p);
t = string(b) + string(e);
end


function v = ternary(tf, a, b)
if tf; v = string(a); else; v = string(b); end
end
