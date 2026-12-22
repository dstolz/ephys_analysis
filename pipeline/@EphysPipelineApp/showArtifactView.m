function showArtifactView(obj, span)
%showArtifactView  Read the signal around one detected artifact, or a stretch of the recording, and draw it.
%   obj.showArtifactView("artifact") takes artifact ArtViewSpinner.Value of
%   ArtView.intervals (the detected artifacts of the last Detect / Preview
%   of the active dataset) and reads the recording from Context before its
%   start to Context after its end (ArtViewContextField; 0 = twice its
%   length, 25 ms to 5 s), as the detector saw it: filtered when the
%   preview filtered before detecting, broadband otherwise. Its start and
%   end are the detector's and, when they were moved by hand
%   (EphysDataset.adjustArtifacts), the moved ones too.
%
%   obj.showArtifactView([T0 T1]) reads the recording from T0 to T1 s
%   instead (Go to, a page on from a stretch, the Visualize tab's Mark
%   artifacts here, a zoom out past a stretch), kept inside the recording
%   and no wider than widestWindow (at least 10 s), with no artifact chosen
%   (ArtView.free holds it), so manual periods can be marked anywhere. It
%   is filtered as the last preview detected, else as the dataset's
%   detection settings say. obj.showArtifactView() reads again what is
%   shown: the stretch, else the artifact, over ArtView.wide too (the
%   window a zoom out past it asked for, onArtViewInput). The other two
%   forms drop ArtView.wide, a pan (below) and the scale held, so a new artifact, or the same one at a new
%   Context, starts on its Context.
%
%   A pan past the window (onArtViewInput) moves it along the recording
%   (ArtView.panned): with an artifact chosen, ArtView.wide is then the
%   window itself, no longer joined to the Context, so the artifact may be
%   out of it; a stretch moves with ArtView.free.
%
%   The plot's Filter (ArtViewFilterDropDown, artViewFilter) can draw it
%   otherwise: As detected (default) is the above; Raw recording has no
%   filter; As the ICA fit takes the
%   ICA tab's Fit high-pass and Fit low-pass; Custom the plot's own
%   High-pass and Low-pass (0 = none); an EEG band (Theta) its edges
%   (displayBands). The display only. The subtitle names
%   the filter drawn; a Filter that cannot be applied (a low-pass not above
%   the high-pass, a cut-off not below the Nyquist frequency) is said in
%   the plot and the status line, and the stretch shown is kept.
%
%   The window and the chosen artifact's detected span (none for a stretch)
%   go to ArtView.win, and drawArtifactView draws them with the detected
%   artifacts and the manual periods. The window also says how far a zoom
%   out may widen it: win.reach, the [first last] s it can take in (the
%   recording, or for a reader without random access the chunk read), and
%   win.widest (widestWindow). Display only: nothing is written. With
%   Events on (ArtViewEventsDropDown), the first window drawn of a dataset
%   finds its digital lines too (artEventLines "find": the Signals extract
%   or <Name>_events.mat, never the recording).
%
%   ICA view: while the dataset has an ICA model to take components out
%   with (artICAModel: the ICA components window open on it, or ICA on and
%   its choice reviewed), the window is read as stored, the denoising
%   steps placed before ICA (Denoise.Order: by default the line noise)
%   are taken once, and the ICA projection, the steps after it (by default
%   the reference) and the filter are taken here (artICASignal), so that
%   ArtView.win.ica keeps the window as the ICA model sees it (raw, with
%   the filter margin, and the line noise's while it is on: for
%   refreshArtifactICA to take other components out without reading
%   again) and the window without ICA
%   (before); win.X is the window with the components taken out (the
%   window's ticks while it is open, else the dataset's choice).
%   drawArtifactView draws one, the other or both (ArtViewICADropDown).
%   An open ICA components window is then told the stretch drawn and the
%   filter it is drawn with (artICADialogFilter), for its time course and
%   spectrum.
%
%   Detection placed before a denoising step that acts (Denoise.Order,
%   EphysDataset.fillsAtDetection): the reads fill the artifact periods at
%   Detection's place, so the steps after it (ICA, the references) read no
%   artifact. The window is read so, and the rows inside those periods are
%   then drawn as the detection reads them (filledAsDetected: the steps
%   placed before Detection, the plot's filter), so the artifacts stay in
%   view and red still shows what a run removes; the subtitle says so. A
%   reader without random access draws them filled.
%
%   Settling the model may fit it (the model missing, or kept for other
%   ICA settings or bad channels): never unseen. The fit runs under a
%   progress dialog with Cancel, shown only once a fit starts (a model
%   held or read back from <Name>_ica.mat shows none; artICAModel,
%   prepareICAInDialog). On Cancel nothing is kept, the window is read as
%   stored and drawn without ICA (its subtitle: "NOT ICA denoised (the ICA
%   fit was canceled)"), and the status line says why; the next read asks
%   again.
%
%   Readers with random access read just the window. The others read the
%   chunk holding the artifact (one *.rhd file) and keep it in ArtView.chunk,
%   so stepping through the artifacts of one file reads it once; the window
%   is then clipped to that chunk, as detection was.
%
%   See also drawArtifactView, refreshArtifactICA, onDetectArtifacts,
%   EphysDataset.analyzeArtifacts, EphysDataset.manualArtifactMask.

if nargin < 2
    span = obj.ArtView.free;          % what is shown
else
    obj.ArtView.wide = [];            % a new window: no zoom out kept, nor a pan
    obj.ArtView.panned = false;
    obj.ArtView.hold = false;         % its own channels and voltage fit
    if isequal(span, "artifact")
        span = [];
        obj.ArtView.lane = 0;         % the channels it is largest on
    end
end
obj.ArtView.win = [];
obj.ArtView.free = [];
iv = obj.ArtView.intervals;
n = size(iv, 1);
d = obj.currentDataset();
if isempty(d) || (n == 0 && isempty(span))
    obj.drawArtifactView();
    return
end

if isempty(span)
    k = min(max(round(obj.ArtViewSpinner.Value), 1), n);
    Fs = d.Fs;
    on = iv(k, 1);                        % as detected
    off = iv(k, 2);
    bounds = d.adjustArtifacts(iv(k, :)); % as a run uses it
    ctxMs = obj.ArtViewContextField.Value;
    if ctxMs <= 0
        ctxMs = min(max(25, 2e3 * diff(bounds)), 5000);
    end
    acfg = obj.ArtView.settings;          % what the preview detected with

    % Window in 0-based recording samples (the manualArtifactMask convention:
    % sample g is at g / Fs).
    a = max(0, floor((min(on, bounds(1)) - ctxMs / 1e3) * Fs));
    b = ceil((max(off, bounds(2)) + ctxMs / 1e3) * Fs);
    wide = obj.ArtView.wide;              % widened by a zoom out past it (onArtViewInput)
    if ~isempty(wide) && obj.ArtView.panned   % moved along the recording by a pan
        a = max(0, floor(wide(1) * Fs));
        b = ceil(wide(2) * Fs);
    elseif ~isempty(wide)
        a = min(a, max(0, floor(wide(1) * Fs)));
        b = max(b, ceil(wide(2) * Fs));
    end
    anchor = round(on * Fs);              % the artifact's first sample picks the chunk
else
    k = 0;                                % no artifact chosen
    try
        if d.NumFiles == 0; d.discoverFiles(); end
        if d.NumFiles > 0 && (isnan(d.Fs) || isempty(d.PerFile)); d.refreshMetadata(); end
    catch ME
        obj.ArtView.win = struct('error', string(ME.message));
        obj.drawArtifactView();
        return
    end
    Fs = d.Fs;
    if ~isfinite(Fs)
        obj.ArtView.win = struct('error', "the recording of " + d.Name + " cannot be read");
        obj.drawArtifactView();
        return
    end
    dur = Inf;
    if isfinite(d.NumSamples); dur = d.NumSamples / Fs; end
    wid = min(max(span(2) - span(1), 20 / Fs), min(widestWindow(d, Fs), dur));
    t0 = min(max(span(1), 0), max(0, dur - wid));
    if ~isfinite(t0); t0 = 0; end         % the end of a recording of unknown length
    span = [t0, t0 + wid];
    on = span(1);
    off = span(2);
    if obj.ArtView.previewed
        acfg = obj.ArtView.settings;
    else
        acfg = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
    end
    a = floor(span(1) * Fs);
    b = ceil(span(2) * Fs);
    anchor = a;
end

% The plot's Filter: as detected (ACFG's own), as the ICA fit, or its own.
try
    [acfg, how] = artViewFilter(obj, acfg, Fs);
catch ME
    if k == 0; obj.ArtView.free = span; end   % the stretch stays the one shown: a fixed filter reads it again
    obj.ArtView.win = struct('error', string(ME.message));
    obj.drawArtifactView();
    obj.setStatus(string(ME.message));
    return
end

% A margin that absorbs the filter's edges.
pad = 0;
if acfg.Filter
    pad = round(max(0.05, 10 / min(acfg.FilterCutoff)) * Fs);
end

ica = [];
seen = []; %#ok<NASGU> the filled periods' rows as the detection reads them (filledAsDetected), set in both reads
try
    im = artICAModel(obj, d, true);    % a model to take components out with: read as stored (a fit shown, with Cancel)
    % a canceled fit: as stored too, without ICA (a denoised read would start the fit again, unseen)
    asStored = ~isempty(im.state) || im.why ~= "";
    padRead = pad;
    if asStored && any(d.denoiseSteps() == "LineNoise")   % the line noise is fitted on the margins too (lineNoiseMargin)
        padRead = max(pad, d.lineNoiseMargin());
    end
    [X, s0, reach] = readSpan(obj, d, max(0, a - padRead), b + padRead, anchor, asStored);
    g = s0 + (0:size(X, 1) - 1)';      % recording sample of each row
    keep = g >= a & g <= b;             % drop the filter margin
    first = find(keep, 1);
    if isempty(first)
        error('EphysPipelineApp:ArtifactView:Empty', 'No samples around the artifact.');
    end
    if asStored   % the window as the ICA model sees it: the steps before ICA taken (Denoise.Order), once
        raw = X;
        X = d.applyDenoise(double(X), FirstRow=s0 + 1, Steps=d.denoiseSteps(Until="ICA"));
        ica = struct('raw', single(X), 'raw0', s0, 'keep', keep, 'Fs', Fs, 'acfg', acfg, 'before', [], 'key', "", ...
            'remove', zeros(1, 0), 'live', false, 'reviewed', im.reviewed, 'dropped', im.dropped, 'why', im.why, ...
            'seen', []);
        ica.seen = filledAsDetected(d, raw, s0, keep, acfg, Fs);   % artICASignal draws the filled periods so
        clear raw
        ica.before = single(artICASignal(d, ica, [], []));
        X = artICASignal(d, ica, im.state, im.remove);
        ica.key = artICAKey(im);
        ica.remove = im.remove;
        ica.live = im.live;
        seen = ica.seen;
    else
        if acfg.Filter && size(X, 1) > 6 * acfg.FilterOrder
            X = d.filterContinuous(X, Type=acfg.FilterType, Cutoff=acfg.FilterCutoff, ...
                Order=acfg.FilterOrder, Fs=Fs);
        end
        X = X(keep, :);
        seen = filledAsDetected(d, [], s0, keep, acfg, Fs);
        if isstruct(seen)
            X(seen.mask, :) = seen.X;
        end
    end
    s0 = s0 + first - 1;
catch ME
    obj.ArtView.win = struct('error', string(ME.message));
    obj.drawArtifactView();
    if k > 0
        obj.setStatus("Could not read artifact " + k + ": " + string(ME.message));
    else
        obj.setStatus("Could not read the recording: " + string(ME.message));
    end
    return
end

m = size(X, 1);
names = string(d.ChannelNames);
if numel(names) ~= size(X, 2)
    names = compose("ch%d", 1:size(X, 2));
end

w = struct();
w.k = k;                  % 0: a stretch of the recording, no artifact chosen
w.n = n;
w.X = X;                  % [m x nChan] microvolts, as detected
w.s0 = s0;                % 0-based recording sample of row 1
w.Fs = Fs;
w.on = on;                % the artifact as detected (recording s); the stretch asked for
w.off = off;
w.names = reshape(names, 1, []);
% The detected samples pick the channels drawn, so moving a bound keeps
% them; a stretch picks them over all of it.
if k > 0
    w.maskFocus = d.manualArtifactMask(m, s0, Fs, iv(k, :));
else
    w.maskFocus = true(m, 1);
    obj.ArtView.free = [s0, s0 + m - 1] / Fs;   % as read (a chunk may clip it)
end
w.view = viewNote(acfg, how);
if isempty(ica) && ~isempty(icaReviewProblems(d, obj.Config.ICA.Selection))   % ICA on, not reviewed: read without it
    w.view = w.view + ", NOT ICA denoised (components not reviewed)";
end
if isstruct(seen)   % the steps after Detection read these periods filled (EphysDataset.fillPeriods)
    w.view = w.view + ", artifact periods as detected (the steps after Detection read them filled)";
end
w.acfg = acfg;            % the settings it was read with (measureArtifactSelection)
w.ica = ica;              % the ICA view ([] = none: X is the recording as read)
w.reach = reach / Fs;     % [first last] s a zoom out may widen it to (onArtViewInput)
w.widest = widestWindow(d, Fs);   % and how wide (s)
artEventLines(obj, "find");   % the dataset's digital lines, the first window drawn with Events on
obj.ArtView.win = w;
obj.drawArtifactView();
pushICAStretch(obj, d);
if isstruct(ica) && ica.why ~= ""
    obj.setStatus("Artifacts plot: the ICA fit of " + d.Name + " was canceled, so the recording is shown " + ...
        "without ICA denoising; nothing was kept.", ...
        "Fit ticked or ICA components... fit the model under their own progress; the plot then takes it out.");
end
end


function pushICAStretch(obj, d)
%pushICAStretch  The open ICA components window shows its time course over the stretch drawn, filtered as it is drawn.
dlg = icaDialogOn(obj, d);
w = obj.ArtView.win;
if isempty(dlg) || ~isstruct(w) || isfield(w, 'error'); return; end
m = size(w.X, 1);
t = (w.s0 + m / 2) / w.Fs;   % the window's samples exactly: off = s0, n = m
wid = m / w.Fs;
f = artICADialogFilter(w);   % the plot's Filter
if abs(dlg.TimeSec - t) > 0.5 / w.Fs || abs(dlg.WindowSec - wid) > 0.5 / w.Fs
    dlg.setStretch(t, wid, Filter=f);
elseif ~isequaln(dlg.Filter, f)
    dlg.setFilter(f);
end
end


function [X, s0, reach] = readSpan(obj, d, a, b, anchor, asStored)
%readSpan  Recording samples a..b (0-based, inclusive) in microvolts.
%   Clipped to the recording with random access, and otherwise to the chunk
%   holding sample ANCHOR, which is read once and kept in ArtView.chunk.
%   S0 is the recording sample of X's first row. ASSTORED true reads the
%   recording as stored (no ICA, no reference: the ICA view takes them).
%   REACH is what it is clipped to: [first last] sample (last Inf for a
%   recording of unknown length).
if d.supportsRandomAccess()
    reach = [0, Inf];
    if isfinite(d.NumSamples)
        b = min(b, d.NumSamples - 1);
        reach(2) = d.NumSamples - 1;
    end
    X = d.readWindowUV(a, max(0, b - a + 1), Reference=~asStored);
    s0 = a;
    return
end

c = obj.ArtView.chunk;
if isempty(c) || c.folder ~= string(d.Folder) || c.asStored ~= asStored || anchor < c.offset ...
        || anchor >= c.offset + size(c.X, 1)
    plan = d.streamPlan();
    ns = [plan.nSamples];
    ns(~isfinite(ns)) = 0;
    starts = [0, cumsum(ns)];
    i = find(anchor >= starts(1:end-1) & anchor < starts(2:end), 1);
    if isempty(i)
        error('EphysPipelineApp:ArtifactView:OutOfRange', ...
            'Sample %d is past the end of %s.', anchor, d.Name);
    end
    obj.ArtView.chunk = [];            % let the previous chunk go before reading
    dlg = uiprogressdlg(obj.Fig, "Title", "Artifacts", "Indeterminate", "on", ...
        "Message", "Reading " + plan(i).name + "...");
    closer = onCleanup(@() delete(dlg));
    c = struct('folder', string(d.Folder), 'offset', starts(i), 'asStored', asStored, ...
        'X', single(d.readChunkUV(plan(i), Reference=~asStored)));
    obj.ArtView.chunk = c;
    clear closer
end
reach = [c.offset, c.offset + size(c.X, 1) - 1];
a = max(a, reach(1));
b = min(b, reach(2));
X = double(c.X(a - c.offset + 1 : b - c.offset + 1, :));
s0 = a;
end


function s = widestWindow(d, Fs)
%widestWindow  The widest window the plot reads for a stretch or a zoom out (s).
%   As wide as 2^25 samples x channels (about 17 s of 64 channels at
%   30 kHz, 35 s of 32), and never less than 10 s. The plot holds a window
%   a few times over (the ICA view, the draw's copies), about 1.3 GB at
%   that size, and a redraw goes over all of it.
s = 10;
if d.NumChannels > 0 && Fs > 0
    s = max(s, 2^25 / (d.NumChannels * Fs));
end
end


function s = viewNote(acfg, how)
%viewNote  The signal shown, in words: its filter, then HOW (artViewFilter:
%   ", as detected", ", as the ICA fit", ", display filter" or ", theta band").
if ~acfg.Filter
    s = "broadband" + how;
    return
end
cut = strjoin(compose("%g", acfg.FilterCutoff), "-");
switch string(acfg.FilterType)
    case "highpass", s = "high-passed at " + cut + " Hz" + how;
    case "lowpass",  s = "low-passed at " + cut + " Hz" + how;
    otherwise,       s = "band-passed " + cut + " Hz" + how;
end
end


function S = filledAsDetected(d, raw, s0, keep, acfg, Fs)
%filledAsDetected  The rows of the window that D's reads fill at Detection's
%   place, as the automatic detection reads them, so the plot draws the
%   artifacts it reviews. [] while D's reads fill nothing (the detection last
%   in the Denoise order, or off: EphysDataset.fillsAtDetection), when no
%   period reaches the window, or when it cannot be read again (a reader
%   without random access: the plot then draws the periods filled). Else
%   struct(mask, X): MASK [m x 1] the kept rows (KEEP of the rows read from
%   recording sample S0) inside the periods filled (EphysDataset.fillPeriods,
%   held by the read just made), X their rows read through the steps placed
%   before Detection (RAW as stored when given, else read again) and
%   filtered as the plot is (ACFG). Everything else in the window stays as
%   the steps after Detection leave it.
S = [];
if ~any(d.denoiseSteps() == "Detection")
    return
end
first = find(keep, 1);
mask = d.manualArtifactMask(nnz(keep), s0 + first - 1, Fs, d.fillPeriods(Detect=false));
if ~any(mask)
    return
end
if isempty(raw)
    if ~d.supportsRandomAccess()
        return
    end
    R = d.readWindowUV(s0, numel(keep), Until="Detection");
else
    R = d.applyDenoise(double(raw), FirstRow=s0 + 1, Steps=d.denoiseSteps(Until="Detection"));
end
if acfg.Filter && size(R, 1) > 6 * acfg.FilterOrder
    R = d.filterContinuous(R, Type=acfg.FilterType, Cutoff=acfg.FilterCutoff, Order=acfg.FilterOrder, Fs=Fs);
end
R = R(keep, :);
S = struct('mask', mask, 'X', single(R(mask, :)));
end
