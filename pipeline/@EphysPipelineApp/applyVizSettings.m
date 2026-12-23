function applyVizSettings(obj, what)
%applyVizSettings  Hand the Visualize controls to the viewer (without drawing).
%   obj.applyVizSettings(WHAT) applies one group of controls to obj.Viewer
%   for the dataset loaded (VizDataset, VizData):
%     "source"      the signal in the Show box; then its channels,
%                   processing and spikes as well; the Spacing label
%                   takes the signal's unit (uV, V, uA/mm^3 for the CSD)
%     "channels"    Channels (recording channels, "all" = every one) on
%                   the shanks the Shanks buttons show, in probe order
%                   when "Order channels by probe layout" is ticked (the
%                   dataset's probe, else the config's default probe:
%                   by shank, top of the shank first, a dotted line between
%                   shanks), colored by shank when asked, each shank labeled
%                   once beside its lanes (with a probe); the units' and
%                   channels' own lanes follow the same shanks and order.
%                   Both controls fit the probe first (syncVizShanks: kept
%                   while the probe file is the same, as on the Artifacts plot).
%                   A signal with a geometry of its own (the CSD's points,
%                   EphysTraceSource.Geometry) is placed by it, not by the
%                   probe at a recording channel: its shank and y, then x, so
%                   a CSD on the "step" grid has shanks and depth order too.
%                   Its Channels list takes the recording channel under each
%                   point (the "sites" grid), else the point's number
%     "processing"  Reference, High-pass / Low-pass / Filter order, Remove
%                   offset. A cut-off that cannot be applied (not below half
%                   the signal's sample rate, or a High-pass not below the
%                   Low-pass) is left out, and the line under Show says so in
%                   amber (sourceNote)
%     "spikes"      the Sorted units / Detected spikes layers: shown or
%                   not, ticks or waveforms, where they are drawn (always
%                   on lanes of their own over a CSD with no recording
%                   channel under its points, noChannelLanes), which
%                   units by label, units' waveforms on every channel they
%                   reach; and the counts under them
%     "events"      the digital-input events (VizData.events): drawn over
%                   the traces, above them as TTL rows, both or not; the
%                   lines picked in the Lines list
%     "lanes", "mode", "shading"   lanes shown, traces / heatmap and its
%                   colors and Clip to lanes (the traces only), the
%                   artifact periods shaded
%     "all"         everything
%   The caller draws (onVizControlsChanged, onPlotVisualization).
%
%   See also onVizControlsChanged, EphysTraceViewer, EphysDataset.channelLayout.

v = obj.Viewer;
D = obj.VizData;
d = obj.currentVizDataset();
if isempty(v) || ~isvalid(v) || isempty(D) || isempty(d); return; end
every = what == "all";

if every || what == "source"
    key = string(obj.VizSourceDropDown.Value);
    if what == "source"
        obj.VizSourceKind = key;   % the user's pick, kept across datasets (not a fallback)
    end
    src = [];
    for s = D.sources
        if sourceKey(s) == key; src = s; break; end
    end
    v.setSource(src);
    isRec = ~isempty(src) && src.Kind == "recording";
    obj.VizRefDropDown.Enable = matlab.lang.OnOffSwitchState(isRec);
    set([obj.VizBandDropDown, obj.VizHighpassField, obj.VizLowpassField, obj.VizOrderField, obj.VizOffsetCheckBox, ...
        obj.VizChannelsField, obj.VizSpacingField, obj.VizModeDropDown, ...
        obj.VizTraceColorDropDown], 'Enable', matlab.lang.OnOffSwitchState(~isempty(src)));
    sourceUnitsShown(obj, src);
    % (Shanks and probe order also order the spikes' own lanes: syncVizShanks, on the probe)
end

if every
    v.setLayers(D.layers);          % a newly loaded dataset's spikes
end

if every || what == "source" || what == "processing"
    before = {v.Filter, v.Reference};
    src = v.Source;
    if ~isempty(src) && src.Kind == "recording"
        ref = string(obj.VizRefDropDown.Value);
        if ref == "pipeline"
            src.Reference = "pipeline";
        else
            src.Reference = "none";
        end
        v.Reference = "none";
        if ref == "car" || ref == "cmr"; v.Reference = ref; end
    else
        v.Reference = "none";
    end
    % "As the pipeline" says so when the read leaves ICA out (components not reviewed)
    items = obj.VizRefDropDown.Items;
    items{1} = 'As the pipeline (Artifacts tab)';
    if vizWithoutICA(obj, d, src)
        items{1} = 'As the pipeline, but WITHOUT ICA (not reviewed)';
    end
    if ~isequal(items, obj.VizRefDropDown.Items)
        obj.VizRefDropDown.Items = items;   % the same ItemsData: the value stays
    end
    [f, why] = displayFilter(obj, src);
    v.Filter = f;
    sourceNote(obj, src, why);
    v.RemoveOffset = logical(obj.VizOffsetCheckBox.Value);
    if what == "processing" && ~isequal(before, {v.Filter, v.Reference})
        v.autoScale();              % a filter changes the scale of the signal
    end
end

if every || what == "source" || what == "channels"
    [layout, ok, pf] = probeLayout(obj, d);
    syncVizShanks(obj, layout, pf);   % the Shanks row and probe order, kept on the same probe
    rank = [];
    if ok && logical(obj.VizSortByProbeCheckBox.Value)
        rank(layout.order) = 1:numel(layout.order);
    end
    src = v.Source;
    if ~isempty(src)
        cols = channelColumns(obj, src);
        rc = src.RecordingChannels(cols);
        [shank, y, x] = laneGeometry(src, cols, layout);
        keep = onShownShank(obj, shank);   % the Shanks buttons (channels off the probe stay)
        if any(keep)
            cols = cols(keep); rc = rc(keep); shank = shank(keep); y = y(keep); x = x(keep);
        end
        breaks = double.empty(1, 0);
        if ~isempty(rank)
            if isempty(src.Geometry)
                r = inf(size(cols));
                inRank = isfinite(rc) & rc >= 1 & rc <= numel(rank);
                r(inRank) = rank(rc(inRank));
                [~, o] = sortrows([r(:), (1:numel(cols)).']);
            else   % a source with its own geometry (the CSD's points): as the probe orders channels
                [~, o] = sortrows([shank(:), -y(:), x(:), (1:numel(cols)).']);
            end
            cols = cols(o);
            shank = shank(o);
            y = y(o);
            breaks = find(~sameValue(shank(1:end-1), shank(2:end)));
        end
        shanks = layout.shanks;
        if ~isempty(src.Geometry)
            % the probe's shanks keep their places (the Shanks buttons' colors); a CSD shank the probe lacks follows
            own = unique(shank(isfinite(shank)));
            shanks = [reshape(shanks, 1, []), reshape(setdiff(own, shanks), 1, [])];
        end
        colors = traceColors(string(obj.VizTraceColorDropDown.Value), ...
            string(obj.VizColormapDropDown.Value), ok || ~isempty(src.Geometry), shank, shanks, y);
        % The shanks' labels are in their colors whatever Traces says; a channel on no shank (NaN) has none.
        v.setChannels(cols, colors, breaks, shank, shankColors(shank, shanks));
    end
    % The spike layers' own lanes in the same order.
    for L = v.Layers
        chanRank = L.channels;
        if ~isempty(rank)
            inRank = isfinite(L.channels) & L.channels >= 1 & L.channels <= numel(rank);
            chanRank(~inRank) = Inf;
            chanRank(inRank) = rank(L.channels(inRank));
        end
        [~, order] = sortrows([chanRank(:), (1:numel(L.channels)).']);
        v.setLayerGroups(L.name, layerShow(obj, D, L, layout), order(:).');
    end
    shankButtonColors(obj, layout, ok);
end

if every || what == "spikes"
    noChan = noChannelLanes(v.Source);   % the CSD between sites: spikes have no lane of a channel to sit on
    placement = string(obj.VizPlacementDropDown.Value);
    if noChan; placement = "raster"; end
    layout = probeLayout(obj, d);
    txt = strings(1, 0);
    for L = v.Layers
        show = layerShow(obj, D, L, layout);
        v.setLayerGroups(L.name, show);
        switch L.kind
            case "units"
                on = logical(obj.VizUnitsCheckBox.Value);
                style = string(obj.VizUnitStyleDropDown.Value);
                txt(end+1) = sprintf("%d of %d units, %s spikes", nnz(show), numel(show), ...
                    thousands(nnz(show(L.g)))); %#ok<AGROW>
            otherwise
                on = logical(obj.VizDetectedCheckBox.Value);
                style = string(obj.VizDetectedStyleDropDown.Value);
                if all(show)
                    txt(end+1) = sprintf("detected on %d channels, %s spikes", numel(L.labels), ...
                        thousands(numel(L.t))); %#ok<AGROW>
                else
                    txt(end+1) = sprintf("detected on %d of %d channels, %s spikes", nnz(show), ...
                        numel(L.labels), thousands(nnz(show(L.g)))); %#ok<AGROW>
                end
        end
        if ~on; style = "off"; end
        v.setLayerStyle(L.name, style, placement);
    end
    hasUnits = any(string({D.layers.kind}) == "units");
    hasDet = any(string({D.layers.kind}) == "detected");
    set([obj.VizUnitsCheckBox, obj.VizUnitStyleDropDown, obj.VizUnitGroupsDropDown], ...
        'Enable', matlab.lang.OnOffSwitchState(hasUnits));
    set([obj.VizDetectedCheckBox, obj.VizDetectedStyleDropDown], 'Enable', matlab.lang.OnOffSwitchState(hasDet));
    obj.VizPlacementDropDown.Enable = matlab.lang.OnOffSwitchState((hasUnits || hasDet) && ~noChan);
    if noChan
        obj.VizPlacementDropDown.Tooltip = "Off for this CSD: its points between electrode sites have no " + ...
            "recording channel, so the spikes are drawn on lanes of their own. (A CSD estimated at the " + ...
            "electrode sites puts them on their channel's lane.)";
    else
        obj.VizPlacementDropDown.Tooltip = string(obj.VizPlacementDropDown.UserData);
    end
    v.UnitFootprint = logical(obj.VizFootprintCheckBox.Value);
    obj.VizFootprintCheckBox.Enable = matlab.lang.OnOffSwitchState(hasUnits ...
        && string(obj.VizUnitStyleDropDown.Value) == "waveforms" && placement == "channels");
    if ~hasUnits; txt = ["no sorted units", txt]; end
    if ~hasDet; txt(end+1) = "no detected spikes"; end
    obj.VizSpikesLabel.Text = strjoin(txt, "; ") + ".";
end

if every || what == "events"
    E = EphysTraceViewer.emptyEvents();
    if isfield(D, 'events'); E = D.events; end
    v.setEvents(E);
    mode = string(obj.VizEventsDropDown.Value);
    v.EventOverlay = any(mode == ["overlay" "both"]);
    v.EventStrip = any(mode == ["strip" "both"]);
    if ~isempty(E)
        v.setEventShow(ismember([E.name], string(obj.VizEventLinesListBox.Value)));
    end
    obj.VizEventLinesListBox.Enable = matlab.lang.OnOffSwitchState(~isempty(E));
    fillEventJump(obj, E);
end

if every || what == "lanes"
    v.VisibleLanes = max(1, round(obj.VizLanesField.Value));
end

if every || what == "mode"
    v.Mode = string(obj.VizModeDropDown.Value);
    v.Colormap = string(obj.VizColormapDropDown.Value);
    v.ClipTraces = logical(obj.VizClipCheckBox.Value);
    obj.VizColormapDropDown.Enable = matlab.lang.OnOffSwitchState(v.Mode == "heatmap" || ...
        any(string(obj.VizTraceColorDropDown.Value) == ["depth" "channel"]));
end
if every || what == "source" || what == "mode"   % traces of a signal: the heatmap's colors saturate anyway
    obj.VizClipCheckBox.Enable = matlab.lang.OnOffSwitchState(~isempty(v.Source) && ...
        string(obj.VizModeDropDown.Value) == "traces");
end

if every || what == "shading"
    obj.refreshVizShading(false);
end

if what == "source"
    obj.applyVizSettings("spikes");   % where the spikes sit depends on the signal (noChannelLanes)
end
end


function sourceUnitsShown(obj, src)
% What the signal's unit changes in the controls: the Spacing label, and the
% Channels field's tooltip for a signal whose columns are not channels (the
% CSD's points). The Spacing label names the signal's unit (microvolts, volts
% for the auxiliary inputs, uA/mm^3 for the CSD).
u = "uV";
if ~isempty(src); u = src.Units; end
switch u
    case "uV", txt = "Spacing (" + char(181) + "V):";
    otherwise, txt = "Spacing (" + u + "):";
end
l = findobj(obj.VizSpacingField.Parent, 'Tag', 'VizSpacingLabel');
if ~isempty(l); set(l, 'Text', txt); end
tip = string(obj.VizChannelsField.UserData);
if ~isempty(src) && ~isempty(src.Geometry)
    if noChannelLanes(src)
        tip = "The CSD's points to draw, by their number in the list (the Lanes' order): all, or e.g. 1:16. " + ...
            "Between electrode sites a point has no recording channel.";
    else
        tip = "The CSD's points to draw, by the recording channel at their site (1-based): all, or a list such as 1:16 or 1 3 5.";
    end
end
if ~isempty(tip); obj.VizChannelsField.Tooltip = tip; end
end


function [shank, y, x] = laneGeometry(src, cols, layout)
% The shank and the place (y, x: um, probe coordinates) of source columns
% COLS: its own Geometry (the CSD's points) when it has one, else the probe's
% LAYOUT at their recording channels; NaN where there is none (a channel off
% the probe, an auxiliary input).
if ~isempty(src.Geometry)
    shank = src.Geometry.shank(cols);
    y = src.Geometry.y_um(cols);
    x = src.Geometry.x_um(cols);
    return
end
rc = src.RecordingChannels(cols);
shank = NaN(size(cols)); y = shank; x = shank;
onMap = isfinite(rc) & rc >= 1 & rc <= numel(layout.shank);
shank(onMap) = layout.shank(rc(onMap));
y(onMap) = layout.y(rc(onMap));
x(onMap) = layout.x(rc(onMap));
end


function tf = noChannelLanes(src)
% True for a signal with a geometry of its own and no recording channel under
% any of its columns (a CSD on the "step" grid).
tf = ~isempty(src) && ~isempty(src.Geometry) && ~any(isfinite(src.RecordingChannels));
end


function fillEventJump(obj, E)
% The toolbar's event line (the jump arrows): every line with its onset
% count. The line picked stays while the lines are the same; new lines
% (another dataset, events read) start on the dataset's trial line, else
% the first line with an onset.
dd = obj.VizEventJumpDropDown;
names = cell(1, 0);
if ~isempty(E); names = cellstr([E.name]); end
n = arrayfun(@(e) numel(e.on), E);
keep = isequal(dd.ItemsData, names) && ~isempty(names);
before = dd.Value;
set(dd, 'Items', cellstr(compose("%s (%d)", string(names(:)), n(:))).', 'ItemsData', names);
if keep
    dd.Value = before;
elseif ~isempty(names)
    trial = "";
    d = obj.currentVizDataset();
    if ~isempty(d) && isfield(d.TrialConfig, 'TrialLine'); trial = string(d.TrialConfig.TrialLine); end
    k = find([E.name] == trial, 1);
    if isempty(k); k = find(n > 0, 1); end
    if isempty(k); k = 1; end
    dd.Value = names{k};
end
on = matlab.lang.OnOffSwitchState(any(n > 0));
set([dd, obj.VizEventPrevButton, obj.VizEventNextButton], 'Enable', on);
end


function k = sourceKey(src)
switch src.Kind
    case "recording", k = "recording";
    case "bin",       k = "bin";
    otherwise,        k = src.Name;
end
end


function sourceNote(obj, src, why)
% The line under Show: what the signal is, and in amber WHY a cut-off typed is
% not applied ("" when they all are).
if isempty(src)
    txt = "Spikes only: one lane per unit or channel.";
else
    txt = sprintf("%s: %s, %.1f s.", src.Name, src.Note, src.Duration);
end
color = [0.4 0.4 0.4];
if why ~= ""
    txt = txt + " " + why;
    color = [0.75 0.4 0];
end
obj.VizSourceNoteLabel.Text = txt;
obj.VizSourceNoteLabel.FontColor = color;
end


function [f, why] = displayFilter(obj, src)
% The display filter from High-pass / Low-pass (blank or 0 = off), below
% Nyquist. WHY says which cut-off is left out, and why ("" = none).
why = "";
f = struct('type', "", 'cutoff', [], 'order', obj.VizOrderField.Value);
if isempty(src); return; end
[hp, whyHp] = usableCutoff("High-pass", obj.VizHighpassField.Value, src.Fs / 2);
[lp, whyLp] = usableCutoff("Low-pass", obj.VizLowpassField.Value, src.Fs / 2);
why = [whyHp, whyLp];
if ~isempty(hp) && ~isempty(lp) && hp >= lp   % the low-pass alone (below)
    why(end+1) = sprintf("High-pass %g Hz is not applied: it must be below the Low-pass (%g Hz).", hp, lp);
end
why = strjoin(why(why ~= ""), " ");
if ~isempty(hp) && ~isempty(lp) && hp < lp
    f.type = "bandpass"; f.cutoff = [hp lp];
elseif ~isempty(lp)
    f.type = "lowpass"; f.cutoff = lp;
elseif ~isempty(hp)
    f.type = "highpass"; f.cutoff = hp;
end
end


function [c, why] = usableCutoff(name, txt, nyq)
% The cut-off TXT typed in field NAME, [] when it is off or cannot be applied
% (WHY then says so; "" for off).
why = "";
c = firstNumber(txt);
if isempty(c) || c == 0
    if isempty(c) && strtrim(string(txt)) ~= ""
        why = name + " is not applied: it is not a number.";
    end
    c = [];
elseif ~(c > 0 && c < nyq)
    why = sprintf("%s %g Hz is not applied: it must be above 0 and below half this signal's sample rate (%g Hz).", name, c, nyq);
    c = [];
end
end


function c = firstNumber(s)
c = [];
v = sscanf(char(string(s)), '%g');
if ~isempty(v); c = v(1); end
end


function cols = channelColumns(obj, src)
% Source columns for the Channels field: recording channels (columns
% without one, such as AUX inputs, are numbered by column); "all" or
% blank = every column.
txt = strtrim(string(obj.VizChannelsField.Value));
cols = 1:src.NumChannels;
if txt == "" || lower(txt) == "all"; return; end
try
    ch = EphysDataset.parseChannelList(txt);
catch
    return
end
rc = src.RecordingChannels;
if all(isnan(rc)); rc = 1:src.NumChannels; end
pick = zeros(1, 0);
for c = ch(:).'
    k = find(rc == c, 1);
    if ~isempty(k); pick(end+1) = k; end %#ok<AGROW>
end
if ~isempty(pick); cols = pick; end
end


function [L, ok, pf] = probeLayout(obj, d)
% The dataset's channelLayout on its probe, else on the config's default
% probe (PF, the file used: activeProbeFile).
pf = activeProbeFile(obj, d);
L = d.channelLayout(ProbeFile=pf);
ok = L.hasProbe;
end


function keep = onShownShank(obj, shank)
% Which of the channels on shanks SHANK (NaN: off the probe) the Shanks
% buttons show: all while every shank is shown; a channel off the probe
% (an AUX input) always.
keep = true(size(shank));
b = obj.VizShankButtons(isvalid(obj.VizShankButtons));
if isempty(b) || all([b.Value]); return; end
keep = isnan(shank) | ismember(shank, [b([b.Value]).UserData]);
end


function show = layerShow(obj, D, L, layout)
% The units / channels of spike layer L drawn: the units by the Units box's
% labels, and both on the shanks shown (by the unit's peak channel).
show = true(1, numel(L.labels));
if L.kind == "units" && ~isempty(D.units)
    g = unitGroups(D.units, string(obj.VizUnitGroupsDropDown.Value));
    if numel(g) == numel(show); show = g; end
end
if numel(L.channels) ~= numel(show); return; end
shank = NaN(size(L.channels));
onMap = isfinite(L.channels) & L.channels >= 1 & L.channels <= numel(layout.shank);
shank(onMap) = layout.shank(L.channels(onMap));
show = show & onShownShank(obj, shank);
end


function shankButtonColors(obj, layout, ok)
% The Shanks buttons in their shanks' colors when the traces are drawn by
% shank (the plot's legend, as on the Artifacts plot), else dark.
b = obj.VizShankButtons(isvalid(obj.VizShankButtons));
if isempty(b); return; end
c = [0.1 0.1 0.1];
if ok && string(obj.VizTraceColorDropDown.Value) == "shank"
    c = shankColors([b.UserData], layout.shanks);
end
styleShankRow(b, obj.VizShankAllButton, c, ok);
end


function tf = sameValue(a, b)
tf = a == b | (isnan(a) & isnan(b));
end


function C = traceColors(kind, cmap, ok, shank, shanks, y)
% The lanes' colors for the Traces choice: [] = the viewer's one color
% (black), a named color for every lane, one per shank (by its place among
% the probe's SHANKS), or the colormap spread by depth on the probe (Y, the
% lanes' yc: top = first color) or by lane. Shank and depth need a probe (OK:
% a probe, or a signal with a geometry of its own); without one the traces
% stay black.
n = numel(shank);
solid = struct('black', [0.15 0.15 0.15], 'blue', [0.00 0.45 0.74], 'red', [0.85 0.20 0.20], ...
    'green', [0.13 0.55 0.13], 'magenta', [0.80 0.20 0.70], 'orange', [0.93 0.55 0.10], ...
    'gray', [0.55 0.55 0.55]);
C = [];
switch kind
    case "shank"
        if ok; C = shankColors(shank, shanks); end
    case "depth"
        if ok
            lo = min(y); hi = max(y);
            f = (hi - y) ./ max(hi - lo, eps);      % 0 at the top of the probe
            C = mapColors(cmap, f, n);
        end
    case "channel"
        C = mapColors(cmap, (0:n - 1) ./ max(n - 1, 1), n);
    otherwise
        if isfield(solid, kind); C = repmat(solid.(char(kind)), n, 1); end
end
end


function C = mapColors(cmap, f, n)
% The colormap at fractions F in [0 1] (NaN = gray, off the probe).
try
    M = feval(char(cmap), 256);
catch
    M = turbo(256);
end
C = repmat([0.55 0.55 0.55], n, 1);
ok = isfinite(f);
C(ok, :) = M(round(f(ok) * 255) + 1, :);
end


function show = unitGroups(units, pick)
% Which units the Units box keeps, by their label.
g = lower(string(units.group(:))).';
switch pick
    case "good",    show = g == "good";
    case "goodmua", show = g == "good" | g == "mua";
    otherwise,      show = true(1, numel(g));
end
end


function s = thousands(n)
% 1234567 -> "1,234,567".
s = string(regexprep(sprintf('%d', n), '(\d)(?=(\d{3})+$)', '$1,'));
end
