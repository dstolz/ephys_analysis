function tf = onArtViewInput(obj, kind, evt)
%onArtViewInput  The Artifacts tab's plot: scale it, shade it, move a bound, mark a period.
%   TF = obj.onArtViewInput(KIND, EVT) acts on the figure's wheel ("scroll"),
%   key ("key", "release") and button ("down", "up") events, passed on by
%   routeFigureInput while the Artifacts tab is showing (key releases on
%   any tab), on Reset view ("reset"), Shade artifacts ("shade"),
%   Restore bounds ("restore"), Mark artifacts ("mark", EVT its value) and
%   Measure ("measure", EVT its value), on a press on the strip under the
%   plot ("strip"), turns Mark or Measure off and ends a drag ("stop"), and
%   returns whether it took the event. The
%   wheel and the keys act with the pointer over the plot, as on the
%   Visualize plot (onVizInput) wherever both plots have the action:
%     wheel ...................... zoom time about the pointer
%     Ctrl+wheel ................. scale the voltage (Ctrl+Shift+wheel too)
%     Shift+wheel ................ scroll the lanes
%     Shift+up / down arrow ...... scroll the lanes by one
%     left / right arrow ......... pan time by a quarter of the view
%     Ctrl+left / right arrow .... pan time by a whole view
%     Shift+left / right arrow ... zoom time out / in about the view's center
%     up / down arrow, + / - ..... scale the voltage up / down
%     page down / n, page up / p . next / previous artifact (Shift: 10 on);
%                                  on a stretch of the recording (Go to),
%                                  the next / previous stretch as wide
%     end, home .................. last / first artifact; on a stretch, the
%                                  end / start of the recording
%     a .......................... auto scale: the voltage at the Scale fit
%                                  (from Manual, Fit the artifact), the
%                                  time zoom kept
%     s .......................... shading on / off (as Shade artifacts)
%     r .......................... reset (as Reset view)
%     m .......................... Measure on / off
%     i .......................... ICA (ArtViewICADropDown) to Original and
%                                  back to the view shown before it (its
%                                  UserData; ICA removed at first), while
%                                  the list is on
%     f .......................... the spectrum of the lane under the pointer
%                                  (onSpectrum); a click on a lane picks its
%                                  channel for that window (pickSpectrumChannel)
%     h .......................... hide the controls above the plot, or show
%                                  them again (showPlotControls), with or
%                                  without a window drawn
%     escape ..................... Mark artifacts / Measure off (anywhere)
%   A plain drag over the plot pans too (startPan), along time and, once the
%   lanes were scrolled, across them; a drag on the strip moves the view
%   to the pointer's time. Scrolling the lanes goes from the channels the
%   artifact is largest on to neighboring channels in lane order
%   (ArtView.lane), until a reset or another artifact. The voltage
%   scale is ArtView.gain, a factor on the Scale fit kept from one artifact
%   to the next until a reset or a new Scale (with Scale: Manual they
%   change the lane spacing, ArtViewLanesField); the time zoom is the axes'
%   XLim, kept while the same window is drawn (drawArtifactView). A zoom
%   out past the window drawn reads a wider one (widenWindow: about twice
%   the view, holding the window drawn, inside the recording and no wider
%   than showArtifactView's widestWindow), the artifact still chosen, and
%   shows the view asked for on it. A pan past the window reads the next
%   part of the recording (moveWindow: about twice the view, most of it
%   ahead), the artifact still chosen, and keeps the lanes and the voltage
%   (ArtView.hold); it stops at the recording's ends (win.reach). Reset
%   shows the whole window at the Scale fit; after a pan, the artifact on
%   its Context again, or the stretch in view. Wheel events carry no
%   modifiers, so the wheel reads ArtView.mods (kept by routeFigureInput).
%
%   Moving a bound: while Ctrl is held the pointer over the plot turns into
%   a left or right resize arrow for the chosen artifact's bound nearer to
%   it (onset or offset), and Ctrl+drag moves that bound, on the sample
%   grid and at least a sample from the other. Letting go of the button
%   records the new bounds for the dataset (EphysDataset.
%   setArtifactAdjustment, saved in its manifest) and every step that uses
%   the detected artifacts takes them so (artifactIntervals). Restore
%   bounds puts them back as detected. Refused while a run is under way.
%
%   Marking a manual period: Mark artifacts is in the Manual periods window
%   (onManualArtifacts), which does not block the app. With it on, the pointer is a
%   crosshair and a left-button drag over the plot marks the time dragged
%   over (a purple band follows the pointer; EphysDataset.addArtifact
%   merges it with the periods it touches), kept inside the window drawn;
%   a click (under four pixels of movement) on a manual period removes it.
%   The drag that pans gives way to it (the wheel and the arrows still
%   move the view), and Ctrl+drag still moves a bound. The periods go to
%   the dataset's ManualArtifacts and its manifest (saveManifests), and
%   the periods table, the plot and a Visualize plot of the dataset follow.
%   Marking is refused while a run is under way, and stops with Escape
%   (over the plot or in the window), on leaving the tab (onTabChanged),
%   when no window is drawn (drawArtifactView) and when the Manual periods
%   window closes (closeManualArtifactsDialog).
%
%   Measuring a stretch: Measure is the same drag in another mode (one of
%   the two is on at a time; turning one on turns the other off). The time
%   dragged over becomes ArtView.sel, kept with the window drawn and shaded
%   blue on it, and measureArtifactSelection scores it with every detection
%   method on the Selection tab, which comes to the front; a click clears
%   it. Nothing is written, so it works during a run too.
%
%   See also drawArtifactView, routeFigureInput, EphysDataset.adjustArtifacts,
%   EphysDataset.addArtifact.

tf = false;
switch kind
    case "release"
        if string(evt.Key) == "control"
            armBound(obj, false);
        end
        return
    case "down"
        obj.ArtView.pressed = true;
        tf = startBound(obj) || startMark(obj) || startPan(obj);
        return
    case "up"
        obj.ArtView.pressed = false;
        tf = finishBound(obj) || finishMark(obj) || finishPan(obj);
        return
    case "strip"
        tf = startStrip(obj);
        return
    case "mark"
        tf = setMarking(obj, logical(evt), "mark");
        return
    case "measure"
        tf = setMarking(obj, logical(evt), "measure");
        return
    case "stop"
        dropPan(obj);
        tf = setMarking(obj, false);     % whichever drag mode is on
        return
    case "shade"
        shadeChanged(obj);
        tf = true;
        return
    case "restore"
        tf = restoreBounds(obj);
        return
    case "key"
        if obj.ArtView.edit.armed && string(evt.Key) ~= "control" && ~any(string(evt.Modifier) == "control")
            armBound(obj, false);            % Ctrl was let go outside the figure
        end
        if string(evt.Key) == "escape" && obj.ArtView.mark.on
            tf = setMarking(obj, false);
            return
        end
        if string(evt.Key) == "h" && isempty(evt.Modifier) && overAxes(obj, obj.ArtViewAxes)
            obj.showPlotControls("artifacts");   % with or without a window drawn
            tf = true;
            return
        end
end
w = obj.ArtView.win;
if isempty(w) || isfield(w, 'error'); return; end   % nothing drawn
if kind == "reset"
    obj.ArtView.gain = 1;
    obj.ArtView.lane = 0;
    obj.ArtView.hold = false;
    if obj.ArtView.panned && w.k > 0
        obj.showArtifactView("artifact");     % back to it
    elseif obj.ArtView.panned
        obj.showArtifactView(artStretch(obj));
    else
        obj.ArtView.drawn.key = [];      % the next draw starts on the whole window
        obj.drawArtifactView();
    end
    tf = true;
    return
end
if kind == "key" && string(evt.Key) == "control"
    armBound(obj, true);
    tf = true;
    return
end
ax = obj.ArtViewAxes;
if ~overAxes(obj, ax); return; end

switch kind
    case "scroll"
        mods = obj.ArtView.mods;
        sc = evt.VerticalScrollCount;
        if any(mods == "control" | mods == "command")
            scaleVoltage(obj, 1.25 ^ (-sc));
        elseif any(mods == "shift")
            scrollLanes(obj, sign(sc) * max(1, round(numel(obj.ArtView.drawn.ch) / 8)) * ceil(abs(sc)));
        else
            zoomTime(obj, 1.25 ^ sc, ax.CurrentPoint(1, 1));
        end
    case "key"
        mods = string(evt.Modifier);
        key = string(evt.Key);
        ctrl = any(mods == "control" | mods == "command");
        if any(mods == "alt"); return; end
        if ctrl && ~ismember(key, ["leftarrow" "rightarrow"]); return; end   % Ctrl+arrows pan a view
        shift = any(mods == "shift");
        switch key
            case "uparrow"
                if shift; scrollLanes(obj, -1); else; scaleVoltage(obj, 1.25); end
            case "downarrow"
                if shift; scrollLanes(obj, 1); else; scaleVoltage(obj, 1 / 1.25); end
            case {"equal", "add"}
                scaleVoltage(obj, 1.25);
            case {"hyphen", "subtract"}
                scaleVoltage(obj, 1 / 1.25);
            case "rightarrow"
                if shift; zoomTime(obj, 1 / 1.5, []); elseif ctrl; panTime(obj, 1); else; panTime(obj, 0.25); end
            case "leftarrow"
                if shift; zoomTime(obj, 1.5, []); elseif ctrl; panTime(obj, -1); else; panTime(obj, -0.25); end
            case "a"
                autoScale(obj);
            case {"pagedown", "n"}
                if w.k == 0
                    pageStretch(obj, 1);
                else
                    gotoArtifact(obj, obj.ArtViewSpinner.Value + ifelse(shift, 10, 1));
                end
            case {"pageup", "p"}
                if w.k == 0
                    pageStretch(obj, -1);
                else
                    gotoArtifact(obj, obj.ArtViewSpinner.Value - ifelse(shift, 10, 1));
                end
            case "home"
                if w.k == 0; pageStretch(obj, -Inf); else; gotoArtifact(obj, 1); end
            case "end"
                if w.k == 0; pageStretch(obj, Inf); else; gotoArtifact(obj, Inf); end
            case "s"
                obj.ArtViewShadeButton.Value = ~obj.ArtViewShadeButton.Value;
                shadeChanged(obj);
            case "r"
                tf = obj.onArtViewInput("reset", []);
                return
            case "m"
                M = obj.ArtView.mark;
                setMarking(obj, ~(M.on && M.kind == "measure"), "measure");
            case "i"
                if ~flipICAView(obj); return; end
            case "f"
                obj.onSpectrum("artifacts", Channel=artLaneChannel(obj));
            otherwise
                return
        end
    otherwise
        return
end
tf = true;
end


function tf = flipICAView(obj)
% I: ICA (ArtViewICADropDown) to Original, the view shown kept in its
% UserData, or from Original back to that view (ICA removed when there is
% none, or it is not one of the list's); then redrawn. False, and nothing
% done, while the list is off (no ICA view on the window drawn).
dd = obj.ArtViewICADropDown;
tf = strcmp(dd.Enable, 'on');
if ~tf; return; end
if string(dd.Value) == "original"
    v = dd.UserData;
    if ~((ischar(v) || (isstring(v) && isscalar(v))) && ismember(string(v), string(dd.ItemsData)) ...
            && string(v) ~= "original")
        v = 'after';
    end
    dd.Value = char(v);
else
    dd.UserData = char(dd.Value);
    dd.Value = 'original';
end
obj.drawArtifactView();
end


function gotoArtifact(obj, k)
% Show artifact K (in recording order), kept inside 1 to the count.
sp = obj.ArtViewSpinner;
k = min(max(round(k), sp.Limits(1)), sp.Limits(2));
if k ~= sp.Value
    sp.Value = k;
    obj.showArtifactView("artifact");
end
end


function pageStretch(obj, step)
% A stretch of the recording (Go to): the next (STEP 1) or previous (-1)
% one as wide, or as wide at the recording's end (Inf) or start (-Inf);
% showArtifactView keeps it inside the recording.
free = artStretch(obj);
wid = diff(free);
if isinf(step)
    d = obj.currentDataset();
    t0 = 0;
    if step > 0 && isfinite(d.NumSamples)
        t0 = (d.NumSamples - 1) / d.Fs - wid;   % finite, so the stretch keeps its width
    end
else
    t0 = free(1) + step * wid;
end
obj.showArtifactView([t0, t0 + wid]);
end


function scaleVoltage(obj, f)
% Lanes F times taller (within limits), redrawn. A scale set by hand
% (Scale: Manual) changes the lane spacing instead.
if obj.ArtViewScaleDropDown.Value == "manual" && obj.ArtViewLanesField.Value > 0
    obj.ArtViewLanesField.Value = obj.ArtViewLanesField.Value / f;
    obj.drawArtifactView();
    return
end
obj.ArtView.gain = min(max(obj.ArtView.gain * f, 1 / 64), 1024);
obj.drawArtifactView();
end


function autoScale(obj)
% A: the voltage at the Scale fit again (gain 1; from Scale: Manual, Fit the
% artifact), the time zoom kept, as Visualize's A fits its traces.
if obj.ArtViewScaleDropDown.Value == "manual"
    obj.ArtViewScaleDropDown.Value = 'artifact';
end
obj.ArtView.gain = 1;
obj.ArtView.hold = false;                % fitted to the window shown now
obj.drawArtifactView();
end


function zoomTime(obj, f, anchor)
% The view F times wider, ANCHOR (s; [] = the view's center) staying put.
% No narrower than 20 samples. Wider than the window drawn, a wider window
% is read (widenWindow), as far as the recording allows; past that, the
% whole window.
ax = obj.ArtViewAxes;
xl = ax.XLim;
if isempty(anchor) || ~isfinite(anchor); anchor = mean(xl); end
anchor = min(max(anchor, xl(1)), xl(2));
span = obj.ArtView.drawn.span;
wid = max(diff(xl) * f, min(20 / obj.ArtView.win.Fs, diff(span)));
a = anchor - (anchor - xl(1)) * wid / diff(xl);
if wid > diff(span) * (1 + 1e-9) && widenWindow(obj, [a, a + wid])
    return
end
wid = min(wid, diff(span));
a = anchor - (anchor - xl(1)) * wid / diff(xl);
setTime(obj, [a, a + wid]);
end


function tf = widenWindow(obj, view)
% A zoom out past the window drawn: read a wider window and show VIEW (s)
% on it. The window read holds the one drawn and is about twice VIEW, about
% its center, so the next steps out need no read; it stays inside what the
% window can take in (win.reach: the recording, or for a reader without
% random access the chunk read) and no wider than win.widest (or the window
% drawn, when Context made that wider). On an artifact the artifact stays
% chosen (ArtView.wide, which showArtifactView joins to its Context); a
% stretch becomes a wider stretch. False, and nothing read, when the window
% can grow no wider.
tf = false;
w = obj.ArtView.win;
span = obj.ArtView.drawn.span;
reach = w.reach;
wid = min([2 * diff(view), max(w.widest, diff(span)), diff(reach)]);
if wid <= diff(span) + 1 / w.Fs
    return
end
t0 = mean(view) - wid / 2;
t0 = min(max(t0, span(2) - wid), span(1));    % holds the window drawn
t0 = min(max(t0, reach(1)), reach(2) - wid);  % inside the recording (or chunk)
readWindow(obj, [t0, t0 + wid], view);
tf = true;
end


function readWindow(obj, win, view)
% Read WIN (s) and show VIEW on it, the channels and the voltage kept: the
% artifact stays chosen (ArtView.wide), a stretch becomes WIN.
obj.ArtView.nextView = view;
obj.ArtView.hold = true;
if obj.ArtView.win.k > 0
    obj.ArtView.wide = win;
else
    obj.ArtView.free = win;
end
obj.showArtifactView();
end


function moveWindow(obj, view)
% A pan past the window drawn: read the recording around VIEW (s), about
% twice as wide (or as wide as the window drawn), three quarters of the
% margin on the side the pan goes to, inside win.reach. A read asked for
% during another (a drag's motion) is left out: the next motion, or the
% release, asks again.
if obj.ArtView.reading; return; end
w = obj.ArtView.win;
have = diff(obj.ArtView.drawn.span);
wid = min([max(2 * diff(view), have), max(w.widest, have), diff(w.reach)]);
margin = max(wid - diff(view), 0);
was = obj.ArtViewAxes.XLim;
gap = view(1) - was(1);
behind = 0.5;                            % a jump (the strip): as much on both sides
if abs(gap) <= diff(view) * (1 + 1e-9)
    behind = ifelse(gap > 0, 0.25, 0.75);
end
t0 = min(max(view(1) - behind * margin, w.reach(1)), w.reach(2) - wid);
% on the sample grid, a quarter sample in, so that rounding cannot take it
% to the sample before (another file's, for a reader without random access)
t0 = (round(t0 * w.Fs) + 0.25) / w.Fs;
n = round(wid * w.Fs);
obj.ArtView.reading = true;
done = onCleanup(@() doneReading(obj));
obj.ArtView.panned = true;
readWindow(obj, [t0, t0 + (n - 0.5) / w.Fs], view);
end


function doneReading(obj)
if isvalid(obj); obj.ArtView.reading = false; end
end


function panTime(obj, frac)
% The view moved by FRAC of its width.
xl = obj.ArtViewAxes.XLim;
setTime(obj, xl + frac * diff(xl));
end


function drew = setTime(obj, xl)
% Show XL (s), moved inside the recording (win.reach); DREW: whether that took
% a redraw, not just new axis limits. Past the window drawn,
% the recording there is read (moveWindow). A zoom finer than the envelope
% drawn is redrawn (drawArtifactView keeps the XLim set here). The view
% stays inside the window drawn when the recording's length is not known,
% and after a canceled ICA fit, which every read would start again.
drew = false;
D = obj.ArtView.drawn;
w = obj.ArtView.win;
reach = w.reach;
if ~all(isfinite(reach)) || (isstruct(w.ica) && w.ica.why ~= "")
    reach = D.span;
end
wid = min(diff(xl), diff(D.span));
a = min(max(xl(1), reach(1)), reach(2) - wid);
if a < D.span(1) - 1 / w.Fs || a + wid > D.span(2) + 1 / w.Fs
    drew = ~obj.ArtView.reading;         % (a read asked for during another is left out)
    moveWindow(obj, [a, a + wid]);
    return
end
a = min(max(a, D.span(1)), D.span(2) - wid);
obj.ArtViewAxes.XLim = [a, a + wid];
EphysTraceViewer.placeShankLabels(findobj(obj.ArtViewAxes.Children, 'flat', '-regexp', 'Tag', '^shank'), [a, a + wid]);
syncArtPosition(obj);
if D.decimated && 2 ^ ceil(log2(diff(D.span) / wid) - 1e-9) > D.factor
    obj.drawArtifactView();
    drew = true;
end
end


function scrollLanes(obj, n)
% The lanes N further down (up when negative) through the channels of the
% shanks shown, in lane order; from the largest ones, starting at the top lane.
first = obj.ArtView.lane;
if first == 0
    first = find(obj.ArtView.drawn.all == obj.ArtView.drawn.ch(1), 1);
end
setLane(obj, first + n);
end


function setLane(obj, k)
% Show the lanes from K on (pickLane).
if pickLane(obj, k); obj.drawArtifactView(); end
end


function tf = pickLane(obj, k)
% The next draw shows the lanes from K on (kept in range), the voltage kept;
% false when that changes nothing, or every channel has its lane already.
tf = false;
D = obj.ArtView.drawn;
last = numel(D.all) - numel(D.ch) + 1;
k = min(max(round(k), 1), last);
if last <= 1 || k == obj.ArtView.lane; return; end
obj.ArtView.lane = k;
obj.ArtView.hold = true;
tf = true;
end


%% --- panning by a drag (the plot, the strip under it) ---------------------------
function tf = startPan(obj)
% A plain left press over the plot box, with neither Mark artifacts nor
% Measure on, starts a pan: the content follows the pointer (panMotion).
tf = false;
w = obj.ArtView.win;
if isempty(w) || isfield(w, 'error') || obj.ArtView.mark.on || obj.ArtView.edit.armed ...
        || ~strcmp(obj.Fig.SelectionType, 'normal')
    return
end
[~, inside] = pointerTime(obj);
if ~inside; return; end
ax = obj.ArtViewAxes;
beginDrag(obj, struct('strip', false, 'p0', obj.Fig.CurrentPoint, 't0', ax.XLim(1), 'lane0', obj.ArtView.lane, ...
    'secPerPix', diff(ax.XLim) / max(ax.InnerPosition(3), 1), ...
    'lanesPerPix', numel(obj.ArtView.drawn.ch) / max(ax.InnerPosition(4), 1), 'moved', false));
tf = true;
end


function tf = startStrip(obj)
% The strip pressed (its click has shown that time already): a drag from
% here centers the view on the pointer's time. None when the button was let
% go while the click was still being shown: its release has passed, and
% nothing would end the drag.
tf = false;
w = obj.ArtView.win;
if ~obj.ArtView.pressed || isempty(w) || isfield(w, 'error'); return; end
beginDrag(obj, struct('strip', true, 'p0', obj.Fig.CurrentPoint, 'moved', false));
tf = true;
end


function beginDrag(obj, P)
P.busy = false;                          % a motion being drawn (panMotion)
P.at = P.p0;                             % the pointer the view was last drawn for (panTo)
obj.ArtView.pan = P;
obj.Fig.WindowButtonMotionFcn = @(~, ~) panMotion(obj);
end


function panMotion(obj)
% The pointer moved during a drag. What came in while the last motion was
% drawn runs first (drawnow): motions waiting are passed over (busy), and a
% release ends the drag there, so a plot slow to draw does not go on moving
% after the button was let go.
if isempty(obj.ArtView.pan) || obj.ArtView.pan.busy; return; end
obj.ArtView.pan.busy = true;
drawnow;
if ~isvalid(obj) || isempty(obj.ArtView.pan); return; end   % let go
panTo(obj);
if isvalid(obj) && ~isempty(obj.ArtView.pan); obj.ArtView.pan.busy = false; end
end


function panTo(obj)
% The view where the pointer is, in one redraw at most, and none when it is
% there already; under three pixels it is still a click.
P = obj.ArtView.pan;
w = obj.ArtView.win;
at = obj.Fig.CurrentPoint;
if isempty(P) || isempty(w) || isfield(w, 'error') || obj.ArtView.reading || isequal(at, P.at); return; end
obj.ArtView.pan.at = at;
d = at - P.p0;
if ~P.moved
    if all(abs(d) < 3); return; end
    obj.ArtView.pan.moved = true;
end
wid = diff(obj.ArtViewAxes.XLim);
lanes = false;
if P.strip
    a = pointerTime(obj, obj.ArtOverviewAxes) - wid / 2;
else
    if P.lane0 > 0
        lanes = pickLane(obj, P.lane0 + d(2) * P.lanesPerPix);
    end
    a = P.t0 - d(1) * P.secPerPix;
end
if ~setTime(obj, [a, a + wid]) && lanes
    obj.drawArtifactView();
end
end


function tf = finishPan(obj)
% The button let go: the view where the pointer is now, and the drag over.
tf = ~isempty(obj.ArtView.pan);
if ~tf; return; end
panTo(obj);
clicked = ~obj.ArtView.pan.moved && ~obj.ArtView.pan.strip;
dropPan(obj);
if clicked; obj.pickSpectrumChannel("artifacts"); end   % a click on a lane: the spectrum window's channel
end


function dropPan(obj)
% A drag under way ends; the figure's motion goes back to a bound's arrows
% while Ctrl is held.
if isempty(obj.ArtView.pan); return; end
obj.ArtView.pan = [];
if obj.ArtView.edit.armed
    obj.Fig.WindowButtonMotionFcn = @(~, ~) hoverBound(obj);
else
    obj.Fig.WindowButtonMotionFcn = '';
end
end


function tf = overAxes(obj, ax)
% True when the pointer is inside AX (pixel coordinates).
pp = getpixelposition(ax, true);
cp = obj.Fig.CurrentPoint;
tf = cp(1) >= pp(1) && cp(1) <= pp(1) + pp(3) && cp(2) >= pp(2) && cp(2) <= pp(2) + pp(4);
end


function shadeChanged(obj)
% Shade artifacts toggled (its button or S): amber while on, then redrawn.
b = obj.ArtViewShadeButton;
if b.Value
    styleButton(b, "active");
else
    styleButton(b);
end
obj.drawArtifactView();
end


%% --- moving a bound (Ctrl+drag) ----------------------------------------------
function armBound(obj, on)
% Ctrl pressed (ON) or let go. While it is held the figure's motion shows,
% in the pointer, which bound a drag would move (hoverBound), and the axes'
% own pan and data tips give way to that drag. Entering keeps the pointer
% and interactions to put back; a drag under way keeps them until it ends.
E = obj.ArtView.edit;
if on
    if ~E.armed && E.bound == ""
        E = enterEdit(obj, E);
    end
    E.armed = true;
    obj.ArtView.edit = E;
    hoverBound(obj);
elseif E.armed
    E.armed = false;
    obj.ArtView.edit = E;
    if E.bound == ""
        leaveEdit(obj);
    end
end
end


function E = enterEdit(obj, E)
% Keep the pointer and the axes' interactions, then follow the pointer.
ax = obj.ArtViewAxes;
E.pointer = obj.Fig.Pointer;
E.interactions = ax.Interactions;
ax.Interactions = [];
obj.Fig.WindowButtonMotionFcn = @(~, ~) hoverBound(obj);
end


function leaveEdit(obj)
% Put back the pointer and the interactions enterEdit kept.
E = obj.ArtView.edit;
fig = obj.Fig;
if isvalid(fig)
    fig.WindowButtonMotionFcn = '';
    fig.Pointer = E.pointer;
end
ax = obj.ArtViewAxes;
if isvalid(ax) && ~isempty(E.interactions)
    ax.Interactions = E.interactions;
end
E.interactions = [];
obj.ArtView.edit = E;
end


function hoverBound(obj)
% The pointer while Ctrl is held: a resize arrow over the plot for the bound
% a drag would move, the pointer kept by enterEdit elsewhere.
b = nearBound(obj);
switch b
    case "on";  p = 'left';
    case "off"; p = 'right';
    otherwise;  p = obj.ArtView.edit.pointer;
end
if ~strcmp(obj.Fig.Pointer, p)
    obj.Fig.Pointer = p;
end
end


function [b, x] = nearBound(obj)
% The chosen artifact's bound nearer the pointer ("on" / "off") and the
% pointer's time X (s); "" with the pointer off the plot box (over the
% labels, say), nothing drawn, no artifact chosen (a stretch of the
% recording) or the artifact out of view (panned away from).
b = "";
x = NaN;
w = obj.ArtView.win;
if isempty(w) || isfield(w, 'error') || w.k == 0 || isempty(obj.currentDataset())
    return
end
[x, inside] = pointerTime(obj);
if ~inside
    x = NaN;
    return
end
c = chosenBounds(obj);
xl = obj.ArtViewAxes.XLim;
if c(2) < xl(1) || c(1) > xl(2)
    x = NaN;
    return
end
if abs(x - c(1)) <= abs(x - c(2))
    b = "on";
else
    b = "off";
end
end


function [x, inside] = pointerTime(obj, ax)
% The figure's pointer as a time X (s) on the plot (or on AX, the strip), and
% whether it is in the plot box. Read from the figure's CurrentPoint through the axes' inner
% box (getpixelposition gives the outer one, in the figure), as a uiaxes'
% own CurrentPoint cannot be set.
if nargin < 2; ax = obj.ArtViewAxes; end
pp = getpixelposition(ax, true);
box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
f = (obj.Fig.CurrentPoint - box(1:2)) ./ max(box(3:4), 1);
x = ax.XLim(1) + f(1) * diff(ax.XLim);
inside = all(f >= 0 & f <= 1);
end


function c = chosenBounds(obj)
% The chosen artifact's [onset offset] as a run uses them, in the plot's s.
w = obj.ArtView.win;
c = obj.currentDataset().adjustArtifacts([w.on w.off]);
end


function tf = startBound(obj)
% A button press: Ctrl+press (SelectionType "alt") on the plot starts
% moving the nearer bound; a plain press ("normal") shows Ctrl is no longer
% held (let go outside the figure), so the editing ends.
tf = false;
E = obj.ArtView.edit;
if ~E.armed; return; end
switch string(obj.Fig.SelectionType)
    case "normal"
        armBound(obj, false);
        return
    case "alt"
    otherwise
        return                           % a double-click, Shift+press
end
[b, x] = nearBound(obj);
if b == ""; return; end
if obj.refuseWhileRunning("Move an artifact's bound")
    armBound(obj, false);
    return
end
E.bound = b;
E.x = NaN;                               % until the pointer moves
obj.ArtView.edit = E;
obj.Fig.Pointer = ifelse(b == "on", 'left', 'right');
obj.Fig.WindowButtonMotionFcn = @(~, ~) dragBound(obj);
dragBound(obj, x);
tf = true;
end


function dragBound(obj, x)
% The bound being moved follows the pointer (X, s; default the pointer's),
% on the sample grid, inside the view and at least a sample from the other.
E = obj.ArtView.edit;
if E.bound == ""; return; end
w = obj.ArtView.win;
ax = obj.ArtViewAxes;
if nargin < 2
    x = pointerTime(obj);
end
xl = ax.XLim;
x = min(max(x, xl(1)), xl(2));
x = round(x * w.Fs) / w.Fs;   % the sample grid
c = chosenBounds(obj);
one = 1 / w.Fs;
if E.bound == "on"
    x = min(x, c(2) - one);
    c(1) = x;
    tag = 'artOnset';
else
    x = max(x, c(1) + one);
    c(2) = x;
    tag = 'artOffset';
end
E.x = x;
obj.ArtView.edit = E;
set(findobj(ax, 'Tag', tag), 'Value', x);
set(findobj(ax, 'Tag', 'artChosen'), 'Value', c);
end


function tf = finishBound(obj)
% The button let go: record the moved bound for the dataset (its manifest)
% and redraw with it; a press that never moved changes nothing.
tf = false;
E = obj.ArtView.edit;
if E.bound == ""; return; end
bound = E.bound;
x = E.x;
E.bound = "";
E.x = NaN;
obj.ArtView.edit = E;
if E.armed
    obj.Fig.WindowButtonMotionFcn = @(~, ~) hoverBound(obj);
    hoverBound(obj);
else
    leaveEdit(obj);
end
tf = true;
w = obj.ArtView.win;
d = obj.currentDataset();
if isnan(x) || isempty(w) || isfield(w, 'error') || isempty(d)
    obj.drawArtifactView();              % the lines back where they were
    return
end
detected = [w.on w.off];
bounds = d.adjustArtifacts(detected);
was = bounds;
bounds(1 + (bound == "off")) = x;
if isequal(round(bounds * w.Fs), round(was * w.Fs))
    obj.drawArtifactView();
    return
end
try
    d.setArtifactAdjustment(detected, bounds);
catch ME
    obj.drawArtifactView();
    obj.setStatus("Could not move the bound: " + string(ME.message));
    return
end
obj.saveManifests(d);                    % the bounds persist in the manifest
obj.drawArtifactView();
obj.setStatus(boundNote(w, bound, bounds, was));
end


function tf = restoreBounds(obj)
% Restore bounds: the chosen artifact as the detector found it.
tf = false;
w = obj.ArtView.win;
d = obj.currentDataset();
if isempty(w) || isfield(w, 'error') || w.k == 0 || isempty(d); return; end
if obj.refuseWhileRunning("Restore bounds"); return; end
[~, moved] = d.adjustArtifacts([w.on w.off]);
if ~moved; return; end
d.setArtifactAdjustment([w.on w.off]);
obj.saveManifests(d);
obj.drawArtifactView();
obj.setStatus(sprintf("Artifact %d is back as detected: %.4f to %.4f s.", w.k, w.on, w.off));
tf = true;
end


%% --- marking a manual period (Mark artifacts) ----------------------------------
function tf = setMarking(obj, on, kind)
% Mark artifacts or Measure (KIND "mark" / "measure"; default the one on)
% on or off: the buttons' text and color, the pointer, and the axes' own
% pan and data tips given way to the drag (kept to put back; while a bound
% edit holds them, in its place). Turning one on while the other is on
% switches the drag over. Marking stays off with no window drawn or a run
% under way, measuring with no window; turning off drops a drag in progress.
tf = true;
M = obj.ArtView.mark;
if nargin < 3; kind = M.kind; end
w = obj.ArtView.win;
if on && (isempty(w) || isfield(w, 'error') || isempty(obj.currentDataset()))
    on = false;
end
if on && kind == "mark" && obj.refuseWhileRunning("Mark artifacts")
    on = false;
end
if ~on && M.on && M.kind ~= kind
    modeButtons(obj, true, M.kind);      % the other mode stays on
    return
end
modeButtons(obj, on, kind);
E = obj.ArtView.edit;
editing = E.armed || E.bound ~= "";
ax = obj.ArtViewAxes;
fig = obj.Fig;
if on && M.on                            % switched over: the pointer stays given way
    M = dropDrag(M, ax, fig, editing);
    M.kind = kind;
    obj.ArtView.mark = M;
    return
end
if M.on == on; return; end
if on
    if editing
        M.interactions = E.interactions;
        E.interactions = [];
        E.pointer = 'crosshair';
    else
        M.interactions = ax.Interactions;
        ax.Interactions = [];
        if isvalid(fig); fig.Pointer = 'crosshair'; end
    end
else
    M = dropDrag(M, ax, fig, editing);
    if editing
        E.interactions = M.interactions;
        E.pointer = 'arrow';
    else
        if isvalid(ax); ax.Interactions = M.interactions; end
        if isvalid(fig); fig.Pointer = 'arrow'; end
    end
    M.interactions = [];
end
M.on = on;
M.kind = kind;
obj.ArtView.mark = M;
obj.ArtView.edit = E;
end


function M = dropDrag(M, ax, fig, editing)
% A drag in progress (marking or measuring) is dropped.
if isnan(M.x0); return; end
M.x0 = NaN;
delete(findobj(ax, 'Tag', 'artMarkBand'));
if isvalid(fig) && ~editing; fig.WindowButtonMotionFcn = ''; end
end


function modeButtons(obj, on, kind)
% Mark artifacts and Measure as the drag mode says: the one on in amber.
% Mark artifacts is in the Manual periods window, so only while it is open.
b = obj.ArtMarkButton;
if ~isempty(b) && isvalid(b)
    b.Value = on && kind == "mark";
    if b.Value
        b.Text = "Mark artifacts: ON (drag on the plot)";
        styleButton(b, "active");
    else
        b.Text = "Mark artifacts: off";
        styleButton(b);
    end
end
b = obj.ArtMeasureButton;
if isempty(b) || ~isvalid(b); return; end
b.Value = on && kind == "measure";
if b.Value
    b.Text = "Measure: ON";
    styleButton(b, "active");
else
    b.Text = "Measure: off";
    styleButton(b);
end
end


function tf = startMark(obj)
% A plain left press over the plot box with marking on starts a mark: the
% figure's motion stretches a band from there (markMotion).
tf = false;
M = obj.ArtView.mark;
if ~M.on || ~strcmp(obj.Fig.SelectionType, 'normal'); return; end
[x, inside] = pointerTime(obj);
if ~inside; return; end
M.x0 = x;
obj.ArtView.mark = M;
obj.Fig.WindowButtonMotionFcn = @(~, ~) markMotion(obj);
tf = true;
end


function markMotion(obj)
% The band between where the mark started and the pointer, inside the
% window; over a heatmap (ArtView.drawn.heat) on top of it, so it shows.
x0 = obj.ArtView.mark.x0;
if isnan(x0); return; end
ax = obj.ArtViewAxes;
span = markSpan(obj, x0, pointerTime(obj));
h = findobj(ax, 'Tag', 'artMarkBand');
if span(2) <= span(1)
    delete(h);
elseif isempty(h)
    col = artifactColors();
    face = col.manual;
    if obj.ArtView.mark.kind == "measure"
        face = col.selection;
    end
    r = xregion(ax, span(1), span(2), 'FaceColor', face, 'FaceAlpha', 0.35, ...
        'Tag', 'artMarkBand');   % visible, so findobj finds it
    D = obj.ArtView.drawn;
    if isfield(D, 'heat') && D.heat ~= "off" && isprop(r, 'Layer')   % xregion draws under the image otherwise
        r.Layer = 'top';
    end
else
    h(1).Value = span;
end
end


function span = markSpan(obj, x0, x1)
% [start end] (s) between X0 and X1, inside the window drawn.
D = obj.ArtView.drawn.span;
span = [max(min(x0, x1), D(1)), min(max(x0, x1), D(2))];
end


function tf = finishMark(obj)
% The button let go after startMark: a drag adds the period dragged over, a
% click (under four pixels) removes the manual period under it. Saved in the
% dataset's manifest; the table, this plot and a Visualize plot follow.
tf = false;
M = obj.ArtView.mark;
if isnan(M.x0); return; end
x0 = M.x0;
M.x0 = NaN;
obj.ArtView.mark = M;
tf = true;
fig = obj.Fig;
if obj.ArtView.edit.armed
    fig.WindowButtonMotionFcn = @(~, ~) hoverBound(obj);
else
    fig.WindowButtonMotionFcn = '';
end
ax = obj.ArtViewAxes;
delete(findobj(ax, 'Tag', 'artMarkBand'));
x1 = pointerTime(obj);
secPerPix = diff(ax.XLim) / max(ax.InnerPosition(3), 1);
dragged = abs(x1 - x0) >= 4 * secPerPix;
if M.kind == "measure"
    finishMeasure(obj, dragged, markSpan(obj, x0, x1));
    return
end
d = obj.currentDataset();
if isempty(d) || obj.refuseWhileRunning("Mark artifacts"); return; end

if dragged
    span = markSpan(obj, x0, x1);
    if span(2) <= span(1); return; end
    d.addArtifact(span(1), span(2));
    msg = sprintf("%s: manual period %.4f to %.4f s marked (saved in the manifest).", d.Name, span(1), span(2));
else
    iv = d.ManualArtifacts;
    hit = [];
    if ~isempty(iv)
        hit = find(x0 >= iv(:, 1) & x0 <= iv(:, 2), 1);
    end
    if isempty(hit); return; end
    msg = sprintf("%s: manual period %.4f to %.4f s removed.", d.Name, iv(hit, 1), iv(hit, 2));
    iv(hit, :) = [];
    d.ManualArtifacts = iv;
end
obj.saveManifests(d);                    % periods persist in the manifest
obj.refreshManualArtifactsTable();       % redraws this plot too
shown = obj.currentVizDataset();
if ~isempty(shown) && shown == d
    obj.refreshVizShading();
end
obj.updateVizArtStatus();
obj.setStatus(msg);
end


function finishMeasure(obj, dragged, span)
% Measure: a drag selects SPAN on the window drawn and scores it (the
% Selection tab comes to the front, its column shown if it was hidden); a
% click clears the selection.
w = obj.ArtView.win;
if isempty(w) || isfield(w, 'error'); return; end
if dragged && span(2) > span(1)
    obj.ArtView.sel = struct('span', span, 'key', [w.k, w.s0, size(w.X, 1)], 'cmX', []);
    obj.showArtResults(true);
    obj.ArtResultTabs.SelectedTab = obj.ArtSelectionTab;
elseif isempty(obj.ArtView.sel)
    return
else
    obj.ArtView.sel = [];
end
obj.drawArtifactView();
obj.measureArtifactSelection();
end


function s = boundNote(w, bound, cur, was)
% The status line after a move: which bound, how far, the span now.
if bound == "on"
    name = "onset";
    dt = cur(1) - was(1);
else
    name = "offset";
    dt = cur(2) - was(2);
end
way = ifelse(dt < 0, "earlier", "later");
s = sprintf("Artifact %d: %s moved %.3g ms %s; now %.4f to %.4f s (saved in the manifest).", ...
    w.k, name, abs(dt) * 1e3, way, cur(1), cur(2));
end


function v = ifelse(c, a, b)
if c; v = a; else; v = b; end
end
