function drawArtifactView(obj)
%drawArtifactView  Draw one detected artifact, or a stretch: what a run removes and keeps.
%   Draws ArtView.win (read by showArtifactView) on the Artifacts tab's
%   axes: the channels the artifact is largest on (ArtViewChannelsField;
%   on a stretch of the recording, the largest in it), one
%   lane each, against recording time (s). Samples a
%   run would remove are red and the ones it keeps black. Detected
%   (automatic) artifacts are shaded orange and manual periods purple
%   (artifactColors), as on the Visualize tab, while
%   the shading is on (ArtViewShadeButton, the S key); the chosen artifact's
%   bounds are dashed lines either way, the ones a Ctrl+drag moves
%   (onArtViewInput). Detected artifacts are drawn with the bounds moved by
%   hand (EphysDataset.adjustArtifacts); a moved one also shows where the
%   detector put them (dotted gray). What is removed follows the controls as they are now:
%   manual periods always, the detected artifacts when automatic detection
%   is enabled and silences them in sorting or rejects spikes inside them.
%   The line above the axes says which, and flags a preview whose detection
%   settings have since changed. Scale (ArtViewScaleDropDown) fits the lanes
%   to the whole window or to the spread of the signal outside the
%   artifacts, and ArtView.gain scales that fit (onArtViewInput); Manual
%   takes the lane spacing typed in Lanes (ArtViewLanesField), which
%   otherwise shows the spacing drawn. Larger values cross into the
%   neighboring lanes, or, with Clip to lanes ticked (ArtViewClipCheckBox,
%   off by default), are cut at the lane's edges. The y label gives the
%   lane spacing in microvolts, and says when values were cut.
%
%   With a probe assigned to the dataset (ArtView.layout, from
%   syncArtProbeControls) the channels come from the shanks toggled on in
%   Shanks (ArtViewShankButtons; all on: every channel, those off the
%   probe too), the lanes follow the probe layout ("Order channels by probe
%   layout": by shank, top of the shank first, dotted lines between shanks)
%   and the kept signal is colored by shank ("Color by shank"). Each Shanks
%   button takes its shank's color as the lanes draw it, filled while on,
%   so the row is the plot's legend: the plot has none, and its other
%   colors are told by the "?" beside Reset view and the line above it.
%   Otherwise the lanes are in recording order. In either order a bar in the
%   shank's color at the left edge spans the lanes of each shank, with one
%   "Shank N" label per shank (EphysTraceViewer.drawShankLabels, as on the
%   Visualize plot; onArtViewInput keeps it at the edge as the plot pans).
%
%   ICA view (a window read with one, showArtifactView: win.ica): ICA
%   (ArtViewICADropDown) draws the window without ICA ("original"), with
%   the components taken out ("after": the ICA components window's ticks
%   while it is open, saved or not, else the dataset's choice;
%   refreshArtifactICA), that with the original under it in light blue
%   ("overlay"), or what the components take out: the window without ICA
%   less the one with them out ("removed"). I over the plot switches to
%   the original and back (onArtViewInput). While the window is open and
%   Follow component (ArtViewICAFollowCheckBox) is ticked, the lanes are
%   the channels that carry most of the component it shows (the largest
%   |mixing weight|, on the chosen shank; Channels: how many). The
%   subtitle says which components are out, or why none is (not reviewed,
%   the ICA fit canceled). With ICA unticked on its tab since the read,
%   the window is drawn without ICA, as a run would read it.
%
%   Heatmap (ArtViewHeatDropDown) draws a colored picture of the lanes'
%   channels against time under them: blue negative, white zero, red
%   positive (blueWhiteRed), full color at half the lane spacing, which the
%   y label gives, so the voltage scale and Scale act on it as on the
%   lanes. It shows what the component picked in the ICA components window
%   brings to each channel ("component": the window without ICA less the
%   window with that component alone taken out, kept with the window in
%   win.ica.heat so a redraw does not work it out again), what the ticked
%   components together take out ("removed"), both on a window with an
%   ICA view and ICA on, or the signal the lanes draw ("signal"); each is
%   centered as the lanes are, and a long window's bins are colored by
%   their sample farthest from zero (EphysTraceViewer.signedExtreme). With
%   Traces on top (ArtViewHeatTracesCheckBox) unticked it is drawn alone,
%   a row for every channel on the shanks shown (Channels and Follow
%   component do not apply, and are off), the scale fitted to it; past 40
%   rows about 32 are labeled. The shading is drawn over it. The subtitle
%   says which heatmap is drawn, or why none is (ICA off, no component
%   picked); ArtView.drawn.heat says which for the marking band
%   (onArtViewInput).
%
%   Events (ArtViewEventsDropDown) draws the dataset's digital lines picked
%   in Lines (artEventLines: kept, nothing is read here), as on the
%   Visualize plot and with its geometry (EphysTraceViewer.eventMarkXY,
%   ttlTraceXY, eventRowHeight): over the traces, a solid line at each
%   onset and a dotted one at each offset across the lanes, in the line's
%   color; above the traces, each line as a TTL trace in a row of its own
%   (about 16 pixels, at most 40% of the plot), named at the left, high
%   while it is on, over a gray line at the top lanes' edge; or both.
%
%   The dataset's bad channels and the Probe tab's exclusions are drawn
%   light gray, "(bad)" / "(excluded)" after their names (the bad channels
%   are left out of every step). A right-click on a lane marks
%   its channel bad or not (buildArtifactsTab).
%
%   A redraw of the same window keeps the time zoom (the axes' XLim); a new
%   window starts on its whole span, or on the view a zoom out past the
%   last one asked for when it read this one (ArtView.nextView, used by the
%   next draw only; onArtViewInput). A pan, a zoom out or a lane scroll keeps
%   the channels' ranking and the voltage fit of the draw before (ArtView.hold,
%   held), until another setting that decides them changes. Once the lanes
%   were scrolled (ArtView.lane) they are neighboring channels in lane order,
%   as on the Visualize plot, not the ones the artifact is largest on. Long windows are drawn as a min / max
%   envelope, finer as the zoom narrows (ArtView.drawn). Without a
%   window it shows why (no preview yet, nothing detected, a read error).
%   Called on every change to those controls; it never reads data. It also
%   sets which of the viewer's controls apply, Mark artifacts and Go to (s)
%   included: marking stops when no window is drawn. The strip of the whole
%   recording under the plot follows (drawArtifactOverview).
%
%   See also showArtifactView, onArtViewInput, onDetectArtifacts, refreshVizShading,
%   drawArtifactOverview, refreshArtifactICA, EphysTraceViewer.signedExtreme.

ax = obj.ArtViewAxes;
if isempty(ax) || ~isvalid(ax); return; end
obj.drawArtifactOverview();
V = obj.ArtView;
obj.ArtView.nextView = [];           % for this draw only
n = size(V.intervals, 1);
L = V.layout;
hasProbe = ~isempty(L) && L.hasProbe;
d = obj.currentDataset();
ivAll = V.intervals;                 % the preview's detections, bounds as moved by hand
moved = false(n, 1);
if ~isempty(d)
    [ivAll, moved] = d.adjustArtifacts(ivAll);
end
syncControls(obj, n, hasProbe, moved);
[obj.ArtViewNoteLabel.Text, obj.ArtViewNoteLabel.FontColor] = removalNote(obj, V);

prevX = ax.XLim;
cla(ax);
title(ax, "");
subtitle(ax, "");
xlabel(ax, "");
ylabel(ax, "");
set(ax, 'XLimMode', 'auto', 'YLimMode', 'auto', 'XTickMode', 'auto', ...
    'YTickMode', 'auto', 'YTickLabelMode', 'auto', 'Box', 'on');

w = V.win;
sel = V.sel;                         % the stretch measured, while its window is drawn
if ~isempty(sel) && (isempty(w) || isfield(w, 'error') || ~isequal(sel.key, [w.k, w.s0, size(w.X, 1)]))
    sel = [];
    obj.ArtView.sel = [];
    obj.measureArtifactSelection();  % back to its empty state
end
if isempty(w) || isfield(w, 'error')
    obj.ArtView.drawn.key = [];
    obj.ArtView.drawn.heat = "off";
    if isstruct(w) && isfield(w, 'error')
        msg = "Could not read the artifact: " + w.error;
    elseif ~V.previewed
        msg = "Press Detect / Preview to step through the detected artifacts here," + newline + ...
            "or Go to (s) to show the recording and mark manual periods on it.";
    elseif n == 0
        msg = "No artifacts detected with these settings." + newline + ...
            "Go to (s) shows the recording, to mark manual periods on it.";
    else
        msg = "";
    end
    set(ax, 'XLim', [0 1], 'YLim', [0 1], 'XTick', [], 'YTick', []);
    text(ax, 0.5, 0.5, msg, 'HorizontalAlignment', 'center', ...
        'Color', [0.45 0.45 0.45], 'Interpreter', 'none');
    markSpectrumLane(obj, "artifacts");   % no lane: the band goes
    return
end

% --- the ICA view: the window without ICA, with the components out, or both -----
[Xmain, Xorig, icaNote, comp] = icaView(obj, d, w);
% --- the heatmap: which one, and whether the lanes are drawn over it ---------------
[heat, heatNote, hk] = heatChoice(obj, d, w);
heatOnly = heat ~= "off" && ~logical(obj.ArtViewHeatTracesCheckBox.Value);

% --- what a run removes -------------------------------------------------------
[m, nCh] = size(Xmain);
inWin = @(iv) iv(:, 2) >= w.s0 / w.Fs & iv(:, 1) <= (w.s0 + m - 1) / w.Fs;
manual = zeros(0, 2);
if ~isempty(d) && ~isempty(d.ManualArtifacts)
    manual = d.ManualArtifacts;
    manual = manual(inWin(manual), :);
end
shown = inWin(ivAll);                % the detected artifacts in the window
chosen = zeros(0, 2);                % none on a stretch of the recording
isMoved = false;
if w.k > 0
    chosen = ivAll(w.k, :);
    isMoved = moved(w.k);
end
maskManual = false(m, 1);
maskDetected = false(m, 1);
if ~isempty(d)
    maskManual = d.manualArtifactMask(m, w.s0, w.Fs, manual);
    maskDetected = d.manualArtifactMask(m, w.s0, w.Fs, ivAll(shown, :));
end
removed = maskManual | (autoRemoved(obj) & maskDetected);

% --- channels: the ones the artifact stands out most on (on the chosen shank) --
kept = ~removed;
if ~any(kept); kept = true(m, 1); end
Xc = Xmain - median(Xmain(kept, :), 1);      % centerd on the kept signal
sd = 1.4826 * median(abs(Xc(kept, :)), 1);   % its robust SD per channel
good = sd > 0 & isfinite(sd);
sd(~good) = max([sd(good), 1]);
focus = w.maskFocus;
if ~any(focus); focus = true(m, 1); end

useProbe = hasProbe && numel(L.shank) == nCh;
pool = 1:nCh;
onShanks = [];                               % the shanks toggled on, [] = all of them
if useProbe
    b = obj.ArtViewShankButtons(isvalid(obj.ArtViewShankButtons));
    on = logical([b.Value]);
    if any(on) && ~all(on)
        onShanks = [b(on).UserData];
        pool = find(ismember(L.shank, onShanks));
    end
end
if isempty(pool)                             % none of their channels recorded
    pool = 1:nCh;
    onShanks = [];
end
scale = string(obj.ArtViewScaleDropDown.Value);
filt = [];
if w.acfg.Filter; filt = w.acfg.FilterCutoff; end
heldKey = string(jsonencode({scale, heat, heatOnly, icaNote, filt, pool, comp.k, obj.ArtViewChannelsField.Value}));
H = V.held;
hold1 = V.hold && H.key == heldKey;          % moved or scrolled: the ranking and the fit stay
if hold1
    ord = H.ord;
else
    [~, ord] = sort(max(abs(Xc(focus, pool)), [], 1) ./ sd(pool), 'descend');
end
nShow = min(numel(pool), max(1, round(obj.ArtViewChannelsField.Value)));
if heatOnly
    nShow = numel(pool);                     % the heatmap alone: every channel on the shanks shown
end
ch = pool(ord(1:nShow));
followed = false;                            % the lanes follow the ICA component shown
if ~isempty(comp.k) && ~heatOnly
    fch = reshape(double(comp.state.channels), 1, []);
    wt = reshape(abs(double(comp.state.A(:, comp.k))), 1, []);
    on = ismember(fch, pool);
    fch = fch(on);
    wt = wt(on);
    if ~isempty(fch)
        [~, o] = sort(wt, 'descend');
        nShow = min(numel(fch), max(1, round(obj.ArtViewChannelsField.Value)));
        ch = fch(o(1:nShow));
        followed = true;
    end
end
byProbe = useProbe && logical(obj.ArtProbeOrderCheckBox.Value);
if byProbe
    pos(L.order) = 1:nCh;                    % place on the probe
    [~, i] = sort(pos(ch));
    ch = ch(i);
else
    ch = sort(ch);
end
all_ = sort(pool);                           % every channel the lanes can scroll through
if byProbe
    [~, i] = sort(pos(all_));
    all_ = all_(i);
end
lane = 0;
if V.lane > 0 && ~heatOnly                   % scrolled: neighboring lanes, in lane order
    nShow = min(numel(all_), max(1, round(obj.ArtViewChannelsField.Value)));
    if nShow < numel(all_)
        lane = min(V.lane, numel(all_) - nShow + 1);
    end
    ch = all_(max(lane, 1) + (0:nShow - 1));
    followed = false;
end
obj.ArtView.lane = lane;
Y = Xc(:, ch);
Yo = [];                                     % the original under it (overlay)
if ~isempty(Xorig)
    Yo = Xorig(:, ch) - median(Xorig(kept, ch), 1);
end
E = heatRows(obj, d, w, heat, hk, ch, kept, Y);   % the heatmap, a column per lane ([] = none)

laneColor = repmat([0.1 0.1 0.1], nShow, 1);
byShank = useProbe && logical(obj.ArtViewShankColorCheckBox.Value);
if byShank
    pal = shankPalette();
    [~, si] = ismember(L.shank(ch), L.shanks);   % 0 off the probe
    on = si > 0;
    laneColor(on, :) = pal(mod(si(on) - 1, size(pal, 1)) + 1, :);
end
[outName, outLabel] = leftOutLanes(d, ch);
isOut = outName ~= "";
laneColor(isOut, :) = repmat(leftOutColor(), nnz(isOut), 1);

% --- lanes ---------------------------------------------------------------------
fitTo = Y;                                   % what the scale is fitted to: the lanes,
if heatOnly; fitTo = E; end                  % or the heatmap drawn alone
fixed = scale == "manual" && obj.ArtViewLanesField.Value > 0;
if fixed
    half = obj.ArtViewLanesField.Value / 2.1;   % the spacing set by hand
elseif hold1 && isfinite(H.fit)
    half = H.fit;
elseif scale == "kept"
    % Robust spread of the signal outside every artifact, so leftovers at an
    % artifact's edges (or artifacts a run keeps) are not fitted.
    bg = ~(maskManual | maskDetected);
    if ~any(bg); bg = kept; end
    half = min(6 * max(1.4826 * median(abs(fitTo(bg, :)), 1)), max(abs(fitTo), [], 'all'));
else
    half = max(abs(fitTo), [], 'all');
end
fit = NaN;                                   % none with a spacing set by hand
if ~fixed
    if ~(half > 0); half = 1; end
    fit = half;
    half = half / V.gain;
end
clipped = false;                             % Clip to lanes: the lanes cut at their edges
if logical(obj.ArtViewClipCheckBox.Value) && ~heatOnly
    clipped = any(abs(Y) > half, 'all') || any(abs(Yo) > half, 'all');
    Y = min(max(Y, -half), half);
    Yo = min(max(Yo, -half), half);          % [] stays []
end
obj.ArtView.held = struct('key', heldKey, 'ord', ord, 'fit', fit);
spacing = 2.1 * half;
obj.ArtViewLanesField.Value = spacing;         % shows the spacing drawn
offsets = (nShow - 1:-1:0) * spacing;         % first channel on top

% --- time: the whole window, or the zoom kept from the last draw of it ---------
t = (w.s0 + (0:m - 1)') / w.Fs;   % recording time (s)
span = [t(1) t(end)];
if span(2) <= span(1); span = span(1) + [-1 1] * 1e-3; end
key = [w.k, w.s0, m];
xl = span;
if isequal(V.drawn.key, key)
    xl = clampView(prevX, span);
elseif ~isempty(V.nextView)          % a zoom out read this window: the view it asked for
    xl = clampView(V.nextView, span);
end
detail = 2 ^ max(0, ceil(log2(diff(span) / diff(xl)) - 1e-9));   % finer envelope when zoomed in
maxBins = 10000 * detail;
if ~isempty(Yo)
    [~, Yo] = envelope(t, Yo, removed, maxBins);   % binned as Y is: the same times
end
tHeat = t;
if ~isempty(E)                               % binned as Y is, a bin colored by its extreme
    [tHeat, E] = envelope(t, E, removed, maxBins);
    if m > 2 * maxBins                       % each bin's min and max, interleaved
        E = EphysTraceViewer.signedExtreme(E(1:2:end, :), E(2:2:end, :));
        tHeat = (tHeat(1:2:end) + tHeat(2:2:end)) / 2;   % the bin's middle
    end
end
[t, Y, removed] = envelope(t, Y, removed, maxBins);
obj.ArtView.drawn = struct('key', key, 'span', span, 'factor', detail, ...
    'decimated', m > 2 * maxBins, 'ch', ch, 'all', all_, 'spacing', spacing, 'heat', heat);

% Removed samples are drawn one sample wider each side, so the red joins the black.
wide = removed | [removed(2:end); false] | [false; removed(1:end-1)];
yKept = Y + offsets;    yKept(removed, :) = NaN;
yRem  = Y + offsets;    yRem(~wide, :) = NaN;

hold(ax, 'on');
if ~isempty(E)                               % the heatmap, under everything else
    drawHeat(ax, tHeat, E, offsets, spacing, span);
    colormap(ax, blueWhiteRed(256));
    set(ax, 'CLim', [-1 1] * half, 'YDir', 'normal');
end
overHeat = heat ~= "off";                    % the shading drawn over the heatmap
col = artifactColors();
if logical(obj.ArtViewShadeButton.Value)
    for i = find(shown).'
        r = xregion(ax, ivAll(i, 1), ivAll(i, 2), ...
            'FaceColor', col.auto, 'FaceAlpha', 0.18, 'DisplayName', "Detected (automatic)");
        if i == w.k
            r.Tag = 'artChosen';             % follows a Ctrl+drag of its bounds
        end
        onTop(r, overHeat);
    end
    for i = 1:size(manual, 1)
        onTop(xregion(ax, manual(i, 1), manual(i, 2), ...
            'FaceColor', col.manual, 'FaceAlpha', 0.2, 'DisplayName', "Manual period"), overHeat);
    end
end
if ~isempty(sel)                     % the stretch measured (Measure), shading or not
    onTop(xregion(ax, sel.span(1), sel.span(2), 'FaceColor', col.selection, 'FaceAlpha', 0.22, ...
        'DisplayName', "Measured", 'Tag', 'artSelection'), overHeat);
end
% The chosen artifact's bounds, the lines a Ctrl+drag moves; where the
% detector put them when they have been moved.
if isMoved
    xline(ax, [w.on w.off], ':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'Tag', 'artDetected');
end
if ~isempty(chosen)
    xline(ax, chosen(1), '--', 'Color', [0.8 0.4 0], 'LineWidth', 1.2, 'Tag', 'artOnset');
    xline(ax, chosen(2), '--', 'Color', [0.8 0.4 0], 'LineWidth', 1.2, 'Tag', 'artOffset');
end
if byProbe
    sh = L.shank(ch);                        % a dotted line between shanks
    for i = find(~sameShank(sh(1:end-1), sh(2:end)))
        yline(ax, offsets(i) - spacing / 2, ':', 'Color', [0.55 0.55 0.55]);   % visible, so cla clears it
    end
end
red = [0.85 0.1 0.1];
keptName = repmat("Kept", 1, nShow);
if byShank
    keptName = "Shank " + L.shank(ch);
    keptName(isnan(L.shank(ch))) = "Not on the probe";
end
keptName(isOut) = outName(isOut);
% No legend: the Shanks buttons name the shanks' colors (syncControls) and
% "?" the rest, so the plot keeps its height. The names stay on the lines.
if ~heatOnly                                 % the lanes, unless the heatmap is drawn alone
    if ~isempty(Yo)                          % under the rest, a little wider, so it shows around it
        drawLanes(ax, t, Yo + offsets, repmat(origColor(), nShow, 1), ...
            repmat("Original (before ICA)", 1, nShow), 1.6);
    end
    drawLanes(ax, t, yRem, repmat(red, nShow, 1), repmat("Removed (replaced)", 1, nShow));
    drawLanes(ax, t, yKept, laneColor, keptName);
end
binW = 1 / w.Fs;                             % the event marks: one per sample, per envelope bin when binned
if m > 2 * maxBins; binW = diff(span) / maxBins; end
S = drawEvents(obj, ax, span, -0.5 * spacing, (nShow - 0.5) * spacing, binW);
if useProbe                                  % which lanes are on which shank, over everything else
    EphysTraceViewer.drawShankLabels(ax, L.shank(ch), offsets, spacing, shankColors(L.shank(ch), L.shanks), xl);
end
hold(ax, 'off');
% Right-click on a lane offers to mark its channel bad (buildArtifactsTab's
% menu); the lines and shadings carry the axes' menu, as theirs is their own.
set(findobj(ax.Children, 'flat', '-property', 'ContextMenu'), 'ContextMenu', ax.ContextMenu);

yTick = (0:nShow - 1) * spacing;             % bottom lane first
yTickLabel = w.names(ch(end:-1:1)) + outLabel(end:-1:1);
if nShow > 40                                % about 32 labels, evenly spaced, so they stay legible
    labeled = unique(round(linspace(1, nShow, 32)));
    yTick = yTick(labeled);
    yTickLabel = yTickLabel(labeled);
end
set(ax, 'XLim', xl, 'YLim', [-0.5 * spacing, S.top], 'TickLabelInterpreter', 'none', ...
    'YTick', [yTick, fliplr(S.y)], 'YTickLabel', [yTickLabel, fliplr(S.names)]);   % the TTL rows above the lanes
xlabel(ax, "Recording time (s)");
ax.XAxis.Exponent = 0;                       % whole seconds, not an offset or a power of ten
if w.k > 0 && isMoved
    title(ax, sprintf('Artifact %d of %d at %.4f s, %s long (bounds moved by hand)', ...
        w.k, w.n, chosen(1), durationText(diff(chosen))));
elseif w.k > 0                               % a stretch's title: syncArtPosition
    title(ax, sprintf('Artifact %d of %d at %.4f s, %s long', w.k, w.n, chosen(1), durationText(diff(chosen))));
end
where = "";
if isscalar(onShanks)
    where = " on shank " + onShanks;
elseif ~isempty(onShanks)
    where = " on shanks " + strjoin(string(onShanks), ", ");
end
if lane > 0
    chText = sprintf("lanes %d to %d of %d channels%s", lane, lane + nShow - 1, numel(pool), where);
elseif followed
    chText = sprintf("the %d channel(s)%s carrying most of ICA component %d", nShow, where, comp.k);
elseif nShow == numel(pool)
    chText = sprintf("all %d channels%s", nShow, where);
elseif w.k == 0
    chText = sprintf("the %d of %d channels%s largest here", nShow, numel(pool), where);
else
    chText = sprintf("the %d of %d channels%s it is largest on", nShow, numel(pool), where);
end
view = w.view + icaNote + heatNote;
sub = chText + " | " + view;
if strlength(sub) > 60
    sub = chText + newline + view;           % two lines fit a narrow plot
end
subtitle(ax, sub, 'Interpreter', 'none');
if spacing >= 100
    scaleText = sprintf('Lanes %.0f uV apart', spacing);
else
    scaleText = sprintf('Lanes %.3g uV apart', spacing);
end
if clipped; scaleText = scaleText + ", larger values clipped"; end
if heat ~= "off"                             % the microvolts at full color (CLim)
    scaleText = scaleText + sprintf(", color %s%.3g uV", char(177), half);
end
ylabel(ax, scaleText, 'Interpreter', 'none');
syncArtPosition(obj);                        % the strip's box, a stretch's title and Go to
markSpectrumLane(obj, "artifacts");          % the channel picked for the spectrum window,
obj.followSpectrum("artifacts");             % which goes along when it follows this plot
end


function [what, note, k] = heatChoice(obj, d, w)
% The heatmap drawn under the lanes (WHAT: "off" | "component" | "removed" |
% "signal"), the subtitle's words on it (NOTE, "" when none was asked for)
% and the component it shows (K, "component" only): Heatmap
% (ArtViewHeatDropDown) as the window W allows. "signal" works on any
% window drawn; "removed" and "component" need its ICA view with ICA on,
% and "component" the ICA components window open on D with a component
% picked (Selected). Cheap, it works nothing out: syncControls calls it too.
what = "off";
note = "";
k = [];
if isempty(w) || ~isstruct(w) || isfield(w, 'error'); return; end
want = string(obj.ArtViewHeatDropDown.Value);
switch want
    case "signal"
        what = want;
        note = ", heatmap: the signal";
    case {"removed", "component"}
        if ~(isfield(w, 'ica') && ~isempty(w.ica) && logical(obj.ICAEnableCheckBox.Value))
            note = ", no heatmap (it needs ICA denoising on and a fitted model)";
        elseif want == "removed"
            what = want;
            note = ", heatmap: what ICA removes";
        else
            dlg = icaDialogOn(obj, d);
            if isempty(dlg) || isempty(dlg.Selected)
                note = ", no heatmap (pick a component in ICA components...)";
            else
                what = want;
                k = dlg.Selected;
                note = sprintf(", heatmap: ICA component %d", k);
            end
        end
end
end


function E = heatRows(obj, d, w, heat, k, ch, kept, Y)
% The heatmap HEAT ([m x numel(CH)] microvolts, a column per lane; [] for
% "off"): the lanes' signal Y ("signal"), as drawn; what the ticked
% components take out ("removed": the window without ICA less the one with
% them out, w.X); what component K brings ("component": componentHeat).
% The last two are differences of signals as stored, which carry their DC,
% so they are centered on the KEPT samples as the lanes are.
switch heat
    case "signal"
        E = Y;
        return
    case "removed"
        E = double(w.ica.before(:, ch)) - w.X(:, ch);
    case "component"
        H = componentHeat(obj, d, w, k);
        E = double(H(:, ch));
    otherwise
        E = [];
        return
end
E = E - median(E(kept, :), 1);
end


function H = componentHeat(obj, d, w, k)
% What ICA component K of the open ICA components window's model brings to
% every channel of the window W ([m x nChan] microvolts, single): the window
% without ICA less the window with K alone taken out (artICASignal: through
% the reference and the filter, so it stays right under a median
% reference, where A(:, k) * s_k would not). Kept with the window
% (ArtView.win.ica.heat, under artICAKey of the model and K), since every
% redraw (the voltage scale, the shading, a zoom) would work it out again.
dlg = icaDialogOn(obj, d);   % open: heatChoice picked "component"
st = dlg.State;
key = artICAKey(struct('state', st, 'remove', k));
if isfield(w.ica, 'heat') && isstruct(w.ica.heat) && w.ica.heat.key == key
    H = w.ica.heat.H;
    return
end
H = single(double(w.ica.before) - artICASignal(d, w.ica, st, k));
obj.ArtView.win.ica.heat = struct('key', key, 'H', H);
end


function drawHeat(ax, t, E, offsets, spacing, span)
% The heatmap E ([bins x lanes], a column per lane, top first) as an image
% under the lanes: a row per lane at its offset (OFFSETS), a column per bin
% at its time T, colored through the axes' CLim. One lane is drawn a lane
% (SPACING) tall rather than a microvolt, one bin across SPAN. It takes no
% clicks, so a right-click reaches the axes' menu (the lane's channel).
yd = [offsets(1), offsets(end)];
if size(E, 2) == 1
    E = [E, E];
    yd = [spacing, -spacing] / 4;
end
xd = [t(1), t(end)];
if size(E, 1) == 1
    E = [E; E];
    xd = span;
end
image(ax, 'CData', E.', 'XData', xd, 'YData', yd, 'CDataMapping', 'scaled', ...
    'HitTest', 'off', 'PickableParts', 'none', 'Tag', 'artHeat');
end


function S = drawEvents(obj, ax, span, bottom, base, binW)
% The digital lines picked in Lines (artEventLines, kept) as Events
% (ArtViewEventsDropDown) says, over the window's SPAN (s): across the
% lanes, from BOTTOM to BASE (their edges), a solid line at each onset and
% a dotted one at each offset, at most one in a bin BINW (s) wide; above
% BASE a TTL row each, top row first. S: the y of the top (TOP, BASE with
% no rows), the rows' centers (Y, top first) and their lines' NAMES, for
% the axes' limits and ticks. They take no clicks, so a right-click
% reaches the axes' menu (the lane's channel), as the Visualize plot's.
S = struct('top', base, 'y', zeros(1, 0), 'names', strings(1, 0));
mode = string(obj.ArtViewEventsDropDown.Value);
if mode == "off"; return; end
E = artEventLines(obj, "kept");
if isempty(E); return; end
E = E([E.show]);
if isempty(E); return; end
overlay = any(mode == ["overlay" "both"]);
strip = any(mode == ["strip" "both"]);
n = numel(E);
h = 0;
if strip                                     % rows as tall as the Visualize plot's (EventRowPixels)
    h = EphysTraceViewer.eventRowHeight(n, 16, ax.InnerPosition(4), base - bottom);
    S.y = base + (n - (1:n) + 0.5) * h;
    S.names = reshape([E.name], 1, []);
    S.top = base + n * h;
    line(ax, span, [base base], 'Color', [0.7 0.7 0.7], 'LineWidth', 0.75, 'Tag', 'artEventStrip', ...
        'HitTest', 'off', 'PickableParts', 'none');
end
styles = ["-" ":"];
for i = 1:n
    if overlay
        t = {E(i).on, E(i).off};
        for k = 1:2
            [x, y] = EphysTraceViewer.eventMarkXY(t{k}, span, [bottom base], [span(1) binW]);
            if isempty(x); continue; end
            line(ax, x, y, 'Color', E(i).color, 'LineStyle', styles(k), 'LineWidth', 1, ...
                'Tag', 'artEventMark', 'DisplayName', E(i).name, 'HitTest', 'off', 'PickableParts', 'none');
        end
    end
    if strip
        [x, y] = EphysTraceViewer.ttlTraceXY(E(i).on, E(i).off, span, S.y(i) + [-0.3 0.3] * h);
        line(ax, x, y, 'Color', E(i).color, 'LineWidth', 1, 'Tag', 'artEventTTL', ...
            'DisplayName', E(i).name, 'HitTest', 'off', 'PickableParts', 'none');
    end
end
end


function onTop(r, tf)
% The shading R drawn over the heatmap while TF (xregion draws it under the
% image otherwise); a release without the Layer property leaves it.
if tf && isprop(r, 'Layer')
    r.Layer = 'top';
end
end


function [name, label] = leftOutLanes(d, ch)
% The line's name (NAME) and the tick-label suffix (LABEL) of each channel
% of CH a run leaves out, "" for the others: the Probe tab's exclusions,
% and the bad channels (always left out, as if not recorded).
name = strings(1, numel(ch));
label = strings(1, numel(ch));
if isempty(d); return; end
isBad = ismember(ch, d.BadChannels);
name(isBad) = "Bad channel (left out)";
label(isBad) = " (bad)";
isExcl = ismember(ch, d.ExcludeChannels);
name(isExcl) = "Excluded (Probe tab)";
label(isExcl) = " (excluded)";
end


function c = leftOutColor()
% Light gray, apart from the shank colors, the red of the removed samples
% and the black of the kept signal.
c = [0.68 0.68 0.68];
end


function h = drawLanes(ax, t, Y, colors, names, width)
% One line per lane (a column of Y, in the color of its row of COLORS,
% named by its entry of NAMES, WIDTH wide: 0.8 by default), leaving out
% lanes with nothing to draw: their entries of H stay placeholders. A single
% line holding every lane breaks the uifigure renderer (R2025a: "Could not
% find node in peer tree") when it is redrawn beside one that is all NaN.
if nargin < 6; width = 0.8; end
h = gobjects(size(Y, 2), 1);
for j = find(any(~isnan(Y), 1))
    h(j) = plot(ax, t, Y(:, j), 'Color', colors(j, :), 'LineWidth', width, 'DisplayName', names(j));
end
end


function c = origColor()
% Light blue: the recording without ICA, drawn under the signal with the
% components taken out (ICA: overlay); apart from the black kept signal, the
% gray of the left-out channels and the red of the removed samples.
c = [0.60 0.78 1.00];
end


function [X, Xo, note, comp] = icaView(obj, d, w)
% What the lanes draw (X: the window without ICA, with the components out,
% or what they take out), the original drawn under them (Xo, [] = none),
% the subtitle's words on ICA (NOTE, "" without an ICA view) and the
% component whose channels the lanes follow (COMP.k [] = none, with its
% model COMP.state): from the window's ICA view (win.ica), ICA
% (ArtViewICADropDown), the ICA components window open on D and Follow
% component.
X = w.X;
Xo = [];
note = "";
comp = struct('k', [], 'state', []);
if ~isfield(w, 'ica') || isempty(w.ica)
    return
end
ica = w.ica;
if ~logical(obj.ICAEnableCheckBox.Value)     % ICA unticked since the read: a run reads without it
    X = double(ica.before);
    note = ", ICA off";
    return
end
r = ica.remove;
if ~isempty(r)
    after = "ICA component(s) " + strjoin(string(r), ", ") + " removed";
    if ica.live; after = after + " (ticked, not saved)"; end
elseif ~ica.reviewed
    after = "NOT ICA denoised (components not reviewed)";
elseif isfield(ica, 'why') && ica.why ~= ""
    after = "NOT ICA denoised (" + ica.why + ")";   % no model: its fit canceled (artICAModel)
elseif ica.live
    after = "no ICA component ticked";
else
    after = "no ICA component removed";
end
switch string(obj.ArtViewICADropDown.Value)
    case "original"
        X = double(ica.before);
        note = ", original (without ICA)";
    case "overlay"
        Xo = double(ica.before);
        note = ", " + after + ", original in light blue";
    case "removed"                           % what the components take out
        X = double(ica.before) - w.X;
        if ~isempty(r)
            note = ", what ICA component(s) " + strjoin(string(r), ", ") + " take out";
            if ica.live; note = note + " (ticked, not saved)"; end
        else
            note = ", what ICA removes: nothing (" + after + ")";
        end
    otherwise
        note = ", " + after;
end
if ~isempty(ica.dropped)
    note = note + ", component(s) " + strjoin(string(ica.dropped), ", ") + " not in the model left out";
end
dlg = icaDialogOn(obj, d);
if ~isempty(dlg) && logical(obj.ArtViewICAFollowCheckBox.Value) && ~isempty(dlg.Selected)
    comp.k = dlg.Selected;
    comp.state = dlg.State;
end
end


function tf = sameShank(a, b)
% A == B elementwise, NaN (not on the probe) matching NaN.
tf = a == b | (isnan(a) & isnan(b));
end


function v = clampView(v, span)
% Time limits V moved inside SPAN (and no wider); SPAN when V is unusable.
if numel(v) ~= 2 || ~all(isfinite(v)) || v(2) <= v(1)
    v = span;
    return
end
wid = min(v(2) - v(1), span(2) - span(1));
a = min(max(v(1), span(1)), span(2) - wid);
v = [a, a + wid];
end


function syncControls(obj, n, hasProbe, moved)
% Spinner range, the count (with how many have bounds moved by hand) and the
% enable state of the viewer's controls. MOVED flags the moved ones. The
% display controls apply while a window is drawn (an artifact or a
% stretch), Go to while a dataset is active, Mark artifacts while a
% window is drawn; marking stops when none is. Channels and Follow
% component and Clip to lanes do not apply while the heatmap is drawn alone
% (heatChoice, as the draw that follows decides it), Traces on top while Heatmap is Off,
% Lines while Events is Off; the Lines button says how many are drawn.
has = n > 0;
w = obj.ArtView.win;
drawn = isstruct(w) && ~isfield(w, 'error');
free = drawn && w.k == 0;
heatOnly = heatChoice(obj, obj.currentDataset(), w) ~= "off" && ~logical(obj.ArtViewHeatTracesCheckBox.Value);
onOff = @(tf) matlab.lang.OnOffSwitchState(tf);
sp = obj.ArtViewSpinner;
sp.Limits = [1 max(n, 1)];     % clamps Value
sp.Enable = onOff(has);
obj.ArtViewCountLabel.Text = "of " + n;
if any(moved)
    obj.ArtViewCountLabel.Text = sprintf("of %d, %d moved", n, nnz(moved));
end
k = min(max(round(sp.Value), 1), max(n, 1));
obj.ArtViewRestoreButton.Enable = onOff(has && drawn && ~free && moved(min(k, end)));
obj.ArtViewShadeButton.Enable = onOff(drawn);
if free
    iv = obj.ArtView.intervals;
    obj.ArtViewPrevButton.Enable = onOff(any(iv(:, 1) < obj.ArtView.free(1)));
    obj.ArtViewNextButton.Enable = onOff(any(iv(:, 1) >= obj.ArtView.free(1)));
    obj.ArtViewGotoField.Value = obj.ArtView.free(1);
else
    obj.ArtViewPrevButton.Enable = onOff(has && sp.Value > 1);
    obj.ArtViewNextButton.Enable = onOff(has && sp.Value < n);
    obj.ArtViewGotoField.Value = [];   % no stretch shown: any time typed is a change, 0 included
end
obj.ArtViewContextField.Enable = onOff(has && ~free);
obj.ArtViewChannelsField.Enable = onOff(drawn && ~heatOnly);
obj.ArtViewScaleDropDown.Enable = onOff(drawn);
obj.ArtViewLanesField.Enable = onOff(drawn);
obj.ArtViewClipCheckBox.Enable = onOff(drawn && ~heatOnly);
styleShankButtons(obj, drawn && hasProbe);
obj.ArtViewShankColorCheckBox.Enable = onOff(drawn && hasProbe);
obj.ArtViewResetButton.Enable = onOff(drawn);
icaOn = drawn && isfield(w, 'ica') && ~isempty(w.ica) && logical(obj.ICAEnableCheckBox.Value);
obj.ArtViewICADropDown.Enable = onOff(icaOn);
obj.ArtViewICAFollowCheckBox.Enable = onOff(icaOn && ~isempty(icaDialogOn(obj, obj.currentDataset())) && ~heatOnly);
obj.ArtViewHeatDropDown.Enable = onOff(drawn);
obj.ArtViewHeatTracesCheckBox.Enable = onOff(drawn && string(obj.ArtViewHeatDropDown.Value) ~= "off");
obj.ArtViewEventsDropDown.Enable = onOff(drawn);
obj.ArtViewEventLinesButton.Enable = onOff(drawn && string(obj.ArtViewEventsDropDown.Value) ~= "off");
artEventLines(obj, "kept");                  % the Lines button says how many are drawn
obj.ArtViewGotoField.Enable = onOff(~isempty(obj.currentDataset()));
if ~isempty(obj.ArtMarkButton) && isvalid(obj.ArtMarkButton)   % in the Manual periods window, while it is open
    obj.ArtMarkButton.Enable = onOff(drawn);
end
if ~isempty(obj.ArtMeasureButton)
    obj.ArtMeasureButton.Enable = onOff(drawn);
end
if ~drawn && obj.ArtView.mark.on
    obj.onArtViewInput("stop", []);
end
end


function styleShankButtons(obj, enable)
% The Shanks buttons (setShankButtons), on while ENABLE: each in the color
% its shank's lanes are drawn in (shankPalette by its place among the
% probe's shanks, as the lanes; the kept signal's black with Color by shank
% unticked), filled with white bold text while its shank is shown, its
% color in its text on the ordinary face (styleShankRow) while hidden.
b = obj.ArtViewShankButtons(isvalid(obj.ArtViewShankButtons));
if isempty(b); return; end
c = [0.1 0.1 0.1];
if logical(obj.ArtViewShankColorCheckBox.Value)
    c = shankColors(1:numel(b), 1:numel(b));   % by place, as the lanes
end
styleShankRow(b, obj.ArtViewShankAllButton, c, enable);
end


function tf = autoRemoved(obj)
% Whether a run removes the detected artifacts, with the controls as they are.
tf = logical(obj.ArtEnableCheckBox.Value) && any(autoUses(obj));
end


function u = autoUses(obj)
% [sorting spikes signals]: the steps that take the detected artifacts. Spike
% detection ignores every period when its Artifacts mode is "none", and the
% signals erase none unless the Signals tab erases the periods first.
u = [logical(obj.ArtApplySortingCheckBox.Value), ...
    logical(obj.ArtApplySpikesCheckBox.Value) && string(obj.SpkArtifactModeDropDown.Value) ~= "none", ...
    logical(obj.ArtApplySignalsCheckBox.Value) && logical(obj.SigBlankArtifactsCheckBox.Value)];
end


function [s, color] = removalNote(obj, V)
% One line on what red and black mean on a run, and whether the preview is stale.
s = "";
color = [0.3 0.3 0.3];
if ~V.previewed
    if isstruct(V.win) && ~isfield(V.win, 'error')
        s = "Red is what a run removes: the manual periods (purple). Black is kept. " + ...
            "Detect / Preview shades the detected artifacts too (orange).";
    end
    return
end
if autoRemoved(obj)
    u = autoUses(obj);
    uses = strings(1, 0);
    if u(1)
        uses(end+1) = "replaced on every channel for sorting";
    end
    if u(2) && string(obj.SpkArtifactModeDropDown.Value) == "erase"
        uses(end+1) = "erased before spike detection";
    elseif u(2)
        uses(end+1) = "spikes inside are rejected";
    end
    if u(3)
        uses(end+1) = "erased in the signals (LFP / MUA / SPIKE / CSD)";
    end
    s = "Red is what a run removes: " + strjoin(uses, "; ") + ". Black is kept.";
elseif logical(obj.ArtEnableCheckBox.Value)
    s = "No step takes the detected artifacts (erasing in sorting or in the signals, spike detection's " + ...
        "Artifacts mode), so a run keeps them (black). Manual periods (purple) are always removed.";
else
    s = "Automatic detection is off, so a run keeps the detected artifacts (black). " + ...
        "Manual periods (purple) are always removed.";
end
cur = EphysDataset.normalizeArtifactConfig(EphysPipelineConfig.artifactConfig( ...
    obj.gatherArtifactsSection(), obj.gatherReferenceSection(), obj.gatherICASection(), ...
    obj.gatherLineNoiseSection(), obj.gatherDenoiseSection()));
d = obj.currentDataset();
if cur.LocalReference && ~isempty(d)   % the active dataset's map, as the preview recorded it (onDetectArtifacts)
    cur.LocalReferenceMap = d.LocalReferenceMap;
end
if ~isequaln(rmfield(cur, 'Enabled'), rmfield(V.settings, 'Enabled'))
    s = "Detection settings changed since this preview: press Detect / Preview to update. " + s;
    color = [0.8 0.35 0];
elseif ~isempty(d) && d.detectionFingerprint(V.settings) ~= V.fingerprint   % what the detection read of the dataset itself
    s = "The bad channels, the reference channels or the ICA components changed since this preview: " + ...
        "press Detect / Preview to update. " + s;
    color = [0.8 0.35 0];
end
end


function [t, Y, r] = envelope(t, Y, r, maxBins)
% Min / max per bin when there are far more samples than pixels, so long
% windows draw quickly with their peaks intact. A bin is removed when any of
% its samples is.
m = numel(t);
if m <= 2 * maxBins; return; end
bsz = ceil(m / maxBins);
nb = ceil(m / bsz);
extra = nb * bsz - m;
dt = t(2) - t(1);
t = reshape([t; t(end) + (1:extra)' * dt], bsz, nb);
Y = reshape([Y; repmat(Y(end, :), extra, 1)], bsz, nb, []);
r = any(reshape([r; repmat(r(end), extra, 1)], bsz, nb), 1);
t = reshape([t(1, :); t(end, :)], [], 1);
Y = reshape([min(Y, [], 1); max(Y, [], 1)], 2 * nb, []);
r = reshape([r; r], [], 1);
end


function s = durationText(sec)
% "5.63 ms" or "1.25 s".
if sec < 1
    s = sprintf('%.3g ms', sec * 1e3);
else
    s = sprintf('%.3g s', sec);
end
end
