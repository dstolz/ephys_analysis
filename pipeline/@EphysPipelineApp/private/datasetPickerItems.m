function [items, states, info] = datasetPickerItems(obj, tab, idx, F)
%datasetPickerItems  A tab's Dataset box items: each dataset marked, named and noted for that tab.
%   [ITEMS, STATES] = datasetPickerItems(OBJ, TAB, IDX, F) gives one item
%   per dataset IDX (indices into Project.Datasets), "<mark> <name>",
%   followed by "  (<note>)" when there is one, and its state, for the
%   Dataset box of TAB. F is what the datasets' files say
%   (datasetFacts(OBJ, IDX)); the rest comes from what each dataset holds
%   (its trial pairing, probe, exclusions, ICA choice and model, Processing
%   records) and from the app (the config, the sort runs going and queued),
%   so no file is read here but the probe files (one look per file).
%   The states and their marks:
%     "done"  ✓  what the tab is for is done for the dataset
%     "todo"  ○  still to do (the box's Next ○ goes to the next of these)
%     "none"  –  nothing to do there (a dataset without a trial source on
%                the Trials tab)
%   Per tab, what is done and what the note says:
%     trials     ✓ the pairing approved, – no trial source; the note says
%                whether the digital lines are prefetched (kept in
%                <Name>_events.mat, or loaded on the tab) and how the
%                pairing stands: "pairing approved" (" (auto)": by Auto
%                approve), "pairing to review" (recorded, not approved),
%                "not paired"
%     probe      ✓ a probe (its own, a probe rule's or the default) whose
%                file is there; the note names it ("default: ...",
%                "rule: ...", "missing: ...", "no probe") and counts the
%                excluded channels
%     artifacts  ✓ when the automatic detection is on, a detection is kept
%                ("12 artifacts detected": a run's or the precompute's,
%                which the tab shows at once), and when ICA is on, its
%                model is fitted and nothing stops a run
%                (icaReviewProblems): "ICA: 2 removed", "ICA fitted" (the
%                rules pick on the first read), "ICA to review", "ICA not
%                fitted". – with both off and nothing detected
%     sorting    ✓ sorted: "sorted: 12 good units", "curated in phy: 9 good
%                units"; ○ "not sorted", "sorting now", "queued to sort",
%                "sorted output missing" (a pinned folder not there)
%     spikes     ✓ the spikes file written ("detected 2026-12-01"),
%                ○ "not detected"
%     visualize  what there is to show over the recording: "sorted",
%                "signals", "spikes"; beside them, an output of a step
%                switched on that is not there yet reads "not sorted", "no
%                signals", "no spikes"; "recording only" when there is
%                nothing else. ✓ every step on has its output, ○ one is
%                missing, – no step on and nothing to show
%
%   [~, ~, INFO] = datasetPickerItems(OBJ, TAB) gives what the box says of
%   itself: INFO.label (the tab's name), INFO.legend (what its marks and
%   notes mean: its tooltip) and INFO.todo (what "still to do" means there:
%   the Next ○ button's tooltip).
%
%   See also datasetPicker, refreshDatasetPickers, onDatasetStep, datasetFacts.
arguments
    obj (1,1) EphysPipelineApp
    tab (1,1) string
    idx (1,:) double = zeros(1, 0)
    F = []
end
mark = struct('done', char(10003), 'todo', char(9675), 'none', char(8211));
info = describe(tab, mark);
n = numel(idx);
items = cell(1, n);
states = strings(1, n);
if n == 0; return; end
if isempty(F); F = datasetFacts(obj, idx); end

ctx = struct('cfg', obj.Config, 'probeThere', containers.Map('KeyType', 'char', 'ValueType', 'logical'));
if tab == "sorting"
    [ctx.running, ctx.queued] = sortFolders(obj);
end
for k = 1:n
    i = idx(k);
    d = obj.Project.Datasets(i);
    switch tab
        case "trials";    [st, note] = trialsNote(obj, d, i, F(k));
        case "probe";     [st, note] = probeNote(d, ctx);
        case "artifacts"; [st, note] = artifactsNote(d, F(k), ctx.cfg);
        case "sorting";   [st, note] = sortingNote(d, F(k), ctx);
        case "spikes";    [st, note] = spikesNote(d, F(k));
        case "visualize"; [st, note] = visualizeNote(F(k), ctx.cfg);
        otherwise;        st = "none"; note = "";
    end
    txt = string(mark.(st)) + " " + d.Name;
    if note ~= ""
        txt = txt + "  (" + note + ")";
    end
    items{k} = char(txt);
    states(k) = st;
end
end


% =============================================================================
% the tabs
% =============================================================================

function [st, note] = trialsNote(obj, d, i, F)
%trialsNote  Trials: prefetched or not, and how the pairing stands.
if F.trialSource == ""
    st = "none";
    note = "no trial source";
    return
end
loaded = obj.TrialsEventsIdx == i && ~isempty(obj.TrialsEvents);
if F.events || loaded
    pre = "prefetched";
else
    pre = "not prefetched";
end
P = d.TrialPairing;
st = "todo";
if isempty(P)
    pairing = "not paired";
elseif P.status == "approved"
    st = "done";
    pairing = "pairing approved";
    if isfield(P, 'auto_approved') && logical(P.auto_approved)
        pairing = pairing + " (auto)";
    end
else
    pairing = "pairing to review";
end
note = pre + ", " + pairing;
end


function [st, note] = probeNote(d, ctx)
%probeNote  Probe: the probe the dataset is sorted with, and its excluded channels.
[f, src] = EphysPipeline.resolveProbe(ctx.cfg.Probe, d);
st = "todo";
if f == ""
    note = "no probe";
else
    [~, nm, ext] = fileparts(f);
    nm = string(nm) + ext;
    key = char(f);
    if ~isKey(ctx.probeThere, key)
        ctx.probeThere(key) = isfile(f);   % a handle: one look per probe file per call
    end
    if ~ctx.probeThere(key)
        note = "missing: " + nm;
    else
        st = "done";
        switch src
            case "default"; note = "default: " + nm;
            case "rule";    note = "rule: " + nm;
            otherwise;      note = nm;
        end
    end
end
nx = numel(d.ExcludeChannels);
if nx > 0
    note = note + sprintf(", %d excluded", nx);
end
end


function [st, note] = artifactsNote(d, F, cfg)
%artifactsNote  Artifacts: a detection kept, and how ICA stands.
parts = strings(1, 0);
todo = false;
detOn = logical(cfg.Artifacts.Enabled);
if F.artifacts
    r = d.Processing.artifacts;
    if isstruct(r) && isfield(r, 'detected') && isnumeric(r.detected) && isscalar(r.detected)
        parts(end+1) = sprintf("%d artifact%s detected", r.detected, plural(r.detected));
    else
        parts(end+1) = "detected";
    end
elseif detOn
    parts(end+1) = "not detected";
    todo = true;
end
if logical(cfg.ICA.Enabled)
    model = d.ICAState;   % held: fitted or read back in this session
    fitted = (isstruct(model) && isscalar(model) && isfield(model, 'key')) || F.ica;
    problems = icaReviewProblems(d, string(cfg.ICA.Selection));
    chosen = ~isempty(d.ICARemove) || d.ICARemoveSource ~= "";
    if ~fitted
        parts(end+1) = "ICA not fitted";
        todo = true;
    elseif ~isempty(problems)
        parts(end+1) = "ICA to review";
        todo = true;
    elseif chosen && isempty(d.ICARemove)
        parts(end+1) = "ICA: none removed";
    elseif chosen
        parts(end+1) = sprintf("ICA: %d removed", numel(d.ICARemove));
    else
        parts(end+1) = "ICA fitted";
    end
end
note = strjoin(parts, ", ");
if todo
    st = "todo";
elseif isempty(parts)
    st = "none";
else
    st = "done";
end
end


function [st, note] = sortingNote(d, F, ctx)
%sortingNote  Sorting: sorted (and curated), going, queued or not.
out = EphysDataset.pathKey(string(d.outputFolder()));
S = F.sort;
st = "todo";
if ismember(out, ctx.running)
    note = "sorting now";
elseif ismember(out, ctx.queued)
    note = "queued to sort";
elseif S.missing
    note = "sorted output missing";
elseif S.there
    st = "done";
    note = "sorted";
    if S.curated; note = "curated in phy"; end
    if isfinite(S.good)
        note = note + sprintf(": %d good unit%s", S.good, plural(S.good));
    end
else
    note = "not sorted";
end
end


function [st, note] = spikesNote(d, F)
%spikesNote  Spikes: the spikes file written, and when.
if ~F.spikes
    st = "todo";
    note = "not detected";
    return
end
st = "done";
note = "detected";
r = d.Processing.spikes;
if isstruct(r) && isfield(r, 'created')
    when = extractBefore(string(r.created) + " ", " ");   % its date
    if strlength(when) > 0; note = note + " " + when; end
end
end


function [st, note] = visualizeNote(F, cfg)
%visualizeNote  Visualize: what there is to show over the recording.
steps = ["sorting" "signals" "spikes"];
there = [F.sort.there, F.signals, F.spikes];
on = arrayfun(@(s) cfg.stepEnabled(s), steps);
yes = ["sorted" "signals" "spikes"];
no = ["not sorted" "no signals" "no spikes"];
words = strings(1, 0);
for k = 1:numel(steps)
    if there(k)
        words(end+1) = yes(k); %#ok<AGROW>
    elseif on(k)
        words(end+1) = no(k); %#ok<AGROW>
    end
end
note = strjoin(words, ", ");
if ~any(there)
    note = "recording only";   % (what a step switched on would add is missing: the mark says so)
end
if any(on)
    st = "todo";
    if all(there(on)); st = "done"; end
elseif any(there)
    st = "done";
else
    st = "none";
end
end


% =============================================================================
% helpers
% =============================================================================

function [running, queued] = sortFolders(obj)
%sortFolders  The output folders (pathKey) of the datasets a sort run is
%   going for (KSRuns not done) and of those queued to sort (KSQueue): a
%   run's folder is in its dataset's output folder (EphysPipeline.activeRun).
running = strings(1, 0);
queued = strings(1, 0);
R = obj.KSRuns;
if ~isempty(R)
    R = R(~[R.done]);
    running = arrayfun(@(r) EphysDataset.pathKey(string(fileparts(char(r.resultsDir)))), R);
end
Q = obj.KSQueue;
if ~isempty(Q)
    queued = arrayfun(@(q) EphysDataset.pathKey(string(fileparts(char(q.prepared.resultsDir)))), Q);
end
running = reshape(string(running), 1, []);
queued = reshape(string(queued), 1, []);
end


function s = plural(n)
%plural  "s" unless N is 1.
s = "";
if n ~= 1; s = "s"; end
end


function info = describe(tab, mark)
%describe  What a tab's Dataset box says of itself: its marks and notes, and its Next ○.
m = @(st) string(mark.(st));
switch tab
    case "trials"
        label = "Trials";
        legend = m("done") + " pairing approved, " + m("todo") + " to pair or to approve, " + m("none") + ...
            " no trial source. The note says whether the digital lines are prefetched (kept, so Load " + ...
            "reads them at once: Prefetch ticked) and how the pairing stands.";
        todo = "a trial pairing to approve";
    case "probe"
        label = "Probe";
        legend = m("done") + " a probe whose file is there, " + m("todo") + " no probe, or its file missing. " + ...
            "The note names the probe (its own, a probe rule's or the default) and counts the excluded channels.";
        todo = "no probe, or its file missing";
    case "artifacts"
        label = "Artifacts";
        legend = m("done") + " done, " + m("todo") + " still to do: the automatic artifact detection " + ...
            "(when on) kept by a run or the precompute, and the ICA model (when on) fitted with its " + ...
            "components chosen. " + m("none") + " both off.";
        todo = "artifacts not detected, or an ICA model to fit or review";
    case "sorting"
        label = "Sorting";
        legend = m("done") + " sorted (the good units counted; curated in phy once phy changed it), " + ...
            m("todo") + " not sorted, sorting now, queued, or its pinned folder missing.";
        todo = "not sorted";
    case "spikes"
        label = "Spikes";
        legend = m("done") + " its spikes file written (the date it was), " + m("todo") + " not yet.";
        todo = "no spikes file";
    case "visualize"
        label = "Visualize";
        legend = "What there is to show over the recording: sorted units, signals, spikes. " + ...
            m("done") + " every step switched on has its output, " + m("todo") + " one is missing, " + ...
            m("none") + " no step on and nothing to show.";
        todo = "an output of a step switched on missing";
    otherwise
        label = tab; legend = ""; todo = "";
end
info = struct('label', label, 'legend', legend, 'todo', todo);
end
