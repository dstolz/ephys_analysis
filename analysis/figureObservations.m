function [T, why] = figureObservations(src, spec, opts)
%figureObservations  The observations a dataset offers for a figure: its units, its channels, or itself.
%   T = figureObservations(SRC, SPEC) lists what the figure SPEC
%   (EphysAnalysisConfig.figureFor: observe.kind added) can be drawn
%   for on the dataset SRC (loadAnalysisSource), one row each: the preview's
%   observation picker, and what Generate repeats the figure over. By
%   SPEC.observe.kind (of observe.data):
%     "unit"     the sorted units ("units") or detection channels
%                ("detected") observe.units keeps: selectUnits(src,
%                observe.units, Ref=spec.ref, Selection=spec.selection)
%                (only their table is used; the spike trains stay in the
%                outputs' cache)
%     "channel"  the columns observe.channels names ([] = all) of the
%                observe.data extract (LFP, MUA, SPIKE, AUX; the CSD's points):
%                selectChannels' table
%     "dataset"  one row, the dataset itself
%   Units and channels are in probe order (probeOrder with spec.style:
%   SortShank, SortDepth; the CSD's points profile by profile, each from
%   the top down, whatever the style), so stepping through them walks the probe.
%
%   T columns
%     kind      "unit" | "channel" | "dataset"
%     label     the picker's text: "<unit>  <class>  ch <N>  <y> µm" for a
%               unit (the unit's short label, its class unless the label
%               starts with it, its recording channel, its probe y), "<SIG>
%               ch <N>  <y> µm" for a channel (an AUX channel, or a CSD point between sites: "<SIG>
%               <label>"), the dataset's name for the dataset
%     unitId    the unit's id (selectUnits' unitId: the sorter's id, the
%               channel of a detection); NaN for a channel or the dataset
%     channel   the 1-based recording channel (NaN: none, e.g. AUX, a CSD point between sites, or the
%               dataset)
%     column    the extract's column (a channel observation; NaN otherwise)
%     shank     the probe shank (NaN for the dataset)
%     depth     the probe y, µm (NaN when unknown)
%     meta      {1 x 1} cell: the unit's selectUnits row, the channel's
%               selectChannels row, or a one-row table of the dataset's
%               name
%     group     the trial group drawn (a row of epochTable's groups over
%               the figure's alignment): NaN = every group
%     groupLabel  that group's label ("" = every group)
%     starred   the observation is starred (DatasetFavorites of SRC: a
%               sorted unit on the sort in use, a detection channel or a
%               channel as its recording channel, the dataset by its own
%               star); figureCaption counts them
%   With SPEC.observe.starred only the starred rows are kept ("Starred
%   only"): no star, no observation.
%   With SPEC.observe.perGroup and a selection that groups trials
%   (selection.groupBy), each observation is listed once per trial group
%   with epochs (epochTable over SPEC.ref / window / selection, with the
%   baseline hull of the panels on it, as figureCompute reads them), the
%   observation's rows together in group order, its label ending in
%   " · <group label>"; figureCompute then keeps only that group's epochs.
%   A dataset that lacks the observed source (no sorted units, no
%   detections, no such extract) or keeps no unit gives an empty T with
%   these columns. EphysAnalysisRunner.computeFigure takes a row
%   (Observation=T(k,:)).
%
%   [T, WHY] = figureObservations(SRC, SPEC, Observation=OBS) keeps only
%   the rows that match one observation picked on another figure (the
%   app's Test report): OBS is a struct with kind ("unit" | "channel" |
%   "dataset"), data (that figure's observe.data), unitId, channel and
%   label. A unit figure on the same data keeps the unit of that id;
%   otherwise the match is by recording channel (a unit's channel figures,
%   a channel's units, a detection's sorted units and back). A figure of
%   the dataset keeps its one row whatever was picked: the dataset is the
%   picked observation's too. With the dataset picked, a unit or channel
%   figure keeps nothing. Every trial group of a match is kept. Starred
%   only does not apply: the observation picked is drawn, starred or not.
%   When nothing is kept, WHY says why (else "").
%
%   Options
%     Observation  a struct: only the rows matching it (above); default []
%     Favorites    the DatasetFavorites of SRC (the app's, in memory);
%                  default [] reads them from SRC's output folder (no file,
%                  or a source without outputs: no star)
%
%   See also EphysAnalysisRunner.computeFigure, figureSkipReason, probeOrder,
%   selectUnits, selectChannels, DatasetFavorites.

arguments
    src (1,1) struct
    spec (1,1) struct
    opts.Observation = []   % a struct: only the rows matching it (see above)
    opts.Favorites = []
end

ob = spec.observe;
T = emptyObservations();
why = "";
switch ob.kind
    case "unit"
        try
            [~, meta] = selectUnits(src, ob.units, Ref=spec.ref, Selection=spec.selection);
        catch ME
            if ismember(string(ME.identifier), ["selectUnits:NoUnits" "selectUnits:NoDetected" "selectUnits:NoneLeft"])
                return
            end
            rethrow(ME);
        end
        n = height(meta);
        meta = meta(probeOrder(meta, n, spec.style), :);
        short = shortUnitLabels(meta.label);
        label = strings(n, 1);
        for k = 1:n
            parts = short(k);
            if ~startsWith(short(k), meta.class(k)); parts(end+1) = meta.class(k); end %#ok<AGROW>
            if isfinite(meta.channel(k)) && short(k) ~= "ch" + meta.channel(k)
                parts(end+1) = "ch " + meta.channel(k); %#ok<AGROW>
            end
            parts(end+1) = depthText(meta.y(k)); %#ok<AGROW>
            label(k) = strjoin(parts(parts ~= ""), "  ");
        end
        T = table(repmat("unit", n, 1), label, double(meta.unitId), double(meta.channel), NaN(n, 1), ...
            double(meta.shank), double(meta.y), rowsOf(meta), ...
            'VariableNames', {'kind', 'label', 'unitId', 'channel', 'column', 'shank', 'depth', 'meta'});
    case "channel"
        sig = upper(ob.data);
        if ~isfield(src.signals, sig) || ~src.signals.(sig); return; end
        [~, ~, meta] = selectChannels(src, sig, Channels=[]);   % every column in order: the cached signal, not copied
        if ~isempty(ob.channels)
            meta = meta(ismember(meta.channel, ob.channels), :);
        end
        n = height(meta);
        if n == 0; return; end
        meta = meta(probeOrder(meta, n, spec.style), :);
        label = strings(n, 1);
        for k = 1:n
            rc = meta.recordingChannel(k);
            if isfinite(rc)
                parts = [sig + " ch " + rc, depthText(meta.y(k))];
            else
                parts = sig + " " + meta.label(k);
            end
            label(k) = strjoin(parts(parts ~= ""), "  ");
        end
        T = table(repmat("channel", n, 1), label, NaN(n, 1), double(meta.recordingChannel), double(meta.channel), ...
            double(meta.shank), double(meta.y), rowsOf(meta), ...
            'VariableNames', {'kind', 'label', 'unitId', 'channel', 'column', 'shank', 'depth', 'meta'});
    otherwise   % "dataset"
        T = table("dataset", string(src.name), NaN, NaN, NaN, NaN, NaN, {table(string(src.name), 'VariableNames', {'name'})}, ...
            'VariableNames', {'kind', 'label', 'unitId', 'channel', 'column', 'shank', 'depth', 'meta'});
end
T.group = NaN(height(T), 1);
T.groupLabel = strings(height(T), 1);
T.starred = starredRows(src, ob.data, T, opts.Favorites);
if isstruct(opts.Observation)
    [T, why] = matchObservation(T, ob, opts.Observation);   % before the trial groups: they follow the match
elseif isfield(ob, 'starred') && ob.starred
    T = T(T.starred, :);
end
if height(T) > 0 && isfield(ob, 'perGroup') && ob.perGroup
    T = perGroupRows(src, spec, T);
end
end


function T = perGroupRows(src, spec, T)
%perGroupRows  Each observation once per trial group of the figure's selection (its groupBy), in group order.
%   The groups are epochTable's over the figure's own alignment, those with
%   epochs; a selection without groupBy keeps T as it is, and an alignment
%   with no epoch on the dataset leaves none.
sel = spec.selection;
if ~isstruct(sel) || ~isfield(sel, 'groupBy') || isempty(sel.groupBy); return; end
try
    [~, G] = epochTable(src, spec.ref, Window=spec.window, Selection=sel, Baseline=figureBaselineHull(onFigure(spec)));
catch ME
    if ismember(string(ME.identifier), ["epochTable:NoEpochs" "resolveEvents:NoEvents"])
        T = T([], :);
        return
    end
    rethrow(ME);
end
g = find(G.n > 0);
n = height(T);
nG = numel(g);
rows = repelem((1:n).', nG, 1);
T = T(rows, :);
T.group = repmat(g(:), n, 1);
T.groupLabel = repmat(string(G.label(g)), n, 1);
T.label = T.label + " · " + T.groupLabel;
end


function [T, why] = matchObservation(T, ob, obs)
%matchObservation  The rows of T that match OBS (a unit or channel picked on another figure), and why none did.
%   A figure of the dataset: its one row (the dataset itself). The dataset
%   picked: no unit or channel. A unit figure on OBS's own data: the unit
%   of OBS's id. Any other unit or channel figure: the rows on OBS's
%   recording channel.
why = "";
if ob.kind == "dataset"
    return   % the dataset is every observation's: drawn as it is
end
if obs.kind == "dataset"
    T = T([], :);
    why = "it observes one " + ob.kind + ", and the dataset was picked";
    return
end
if ob.kind == "unit" && obs.kind == "unit" && ob.data == obs.data
    T = T(T.unitId == obs.unitId, :);
    if height(T) == 0; why = obs.label + " is not among its units"; end
    return
end
if ~isfinite(obs.channel)
    T = T([], :);
    why = obs.label + " has no recording channel to match";
    return
end
T = T(T.channel == obs.channel, :);
if height(T) == 0
    what = ob.data + " channel";
    if ob.kind == "unit"; what = "unit"; end
    if ob.data == "detected"; what = "detection"; end
    why = "no " + what + " on channel " + obs.channel + " (" + obs.label + ")";
end
end


function P = onFigure(spec)
%onFigure  The panels on the figure's own epochs (figureCompute's): aligned, with an enabled layer, its ref, window and selection.
PT = EphysAnalysisConfig.panelTypes();
keep = false(1, numel(spec.panels));
for k = 1:numel(spec.panels)
    p = spec.panels(k);
    row = PT.Type == p.type;
    sel = spec.selection;
    if isfield(p, 'selection') && isstruct(p.selection); sel = p.selection; end
    keep(k) = any(row) && PT.Aligned(row) && ~isempty(p.layers) && any([p.layers.enabled]) ...
        && isequaln(p.ref, spec.ref) && isequaln(p.window, spec.window) && isequaln(sel, spec.selection);
end
P = spec.panels(keep);
end


function tf = starredRows(src, data, T, fav)
%starredRows  Whether each row of T is starred: FAV (a DatasetFavorites), else the stars read from SRC's output folder.
%   A source without outputs, or stars that cannot be read, star nothing.
tf = false(height(T), 1);
if height(T) == 0; return; end
try
    if isempty(fav); fav = DatasetFavorites(src); end
    tf = fav.observationStarred(T, data);
catch   % a source without outputs: no star
end
end


function T = emptyObservations()
T = table(strings(0, 1), strings(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), cell(0, 1), ...
    zeros(0, 1), strings(0, 1), false(0, 1), ...
    'VariableNames', {'kind', 'label', 'unitId', 'channel', 'column', 'shank', 'depth', 'meta', 'group', 'groupLabel', 'starred'});
end


function c = rowsOf(meta)
%rowsOf  One cell per row of META, each holding that row.
c = cell(height(meta), 1);
for k = 1:height(meta)
    c{k} = meta(k, :);
end
end


function s = depthText(y)
s = "";
if isfinite(y); s = compose("%g µm", round(y)); end
end
