function drawArtifactOverview(obj)
%drawArtifactOverview  The strip under the Artifacts tab's plot: the active dataset's whole recording.
%   Draws on ArtOverviewAxes (ArtOverview, an EphysTraceOverview, as the
%   Visualize tab's overview strip) the active dataset's recording from its
%   start to its end: its signal, the detected artifacts of the last Detect /
%   Preview (orange, with the bounds moved by hand) and the manual periods
%   (purple; artifactColors), and a blue box where the plot above is (its
%   view, which every pan and zoom moves: syncArtPosition). A click on
%   the strip shows that time in the plot (buildArtifactsTab's
%   overviewClick): the detected artifact clicked, within three pixels of
%   it, else the recording around it; a drag from there moves the plot
%   along the recording (onArtViewInput).
%
%   The signal is the recording as stored (no ICA, no reference), so it
%   stays put while the settings on the left change, and a broad artifact a
%   reference would cancel still shows. It is drawn from the recording's
%   envelope (EphysTraceEnvelope of EphysTraceSource.recording(d,
%   Reference="none"): <Name>_envelope_recording.dat, the file the Visualize
%   tab draws the recording with, read as stored), over the channels a run
%   keeps (the Probe tab's exclusions and the bad channels left out). A
%   built one is used at once. While the Artifacts tab is showing, a missing
%   one is built in the background, on a thread (the caption says how far),
%   unless the Visualize tab is building the same file; the strip draws the
%   signal once it is there. Another active dataset stops the build, and so
%   does closing the app. The rest of the strip is drawn without it.
%
%   Where the ICA components are active. While the active dataset has an
%   ICA model (artICAModel: the ICA components window's while it is open
%   on it, else the dataset's while its ICA is on), the strip draws two
%   lines on one scale, the higher of the two at 90% of its height:
%     dark red  "ICA removed (at most about)": the components taken out
%               (the window's ticks, else the dataset's saved choice), per
%               pixel column the root sum of squares of their excursions;
%     teal      "ICA component <k>": the component the window shows, while
%               it is open with one picked.
%   A component's excursion is its contribution to the fitted channels as
%   their RMS (EphysTraceSource.components), as far as it goes from its
%   middle in the column (icaActivity): a peak, not an RMS, so an artifact
%   of a few milliseconds shows. The caption names the lines and the
%   microvolts at full height. They come from a second envelope,
%   ArtICAEnvelope, of the components' activity over the recording
%   (<Name>_envelope_components.dat, one level; EphysTraceEnvelope.blocksFor),
%   built in the background as the recording's is, while the Artifacts tab
%   is showing and the recording's envelope is not being built (one pass
%   over the recording at a time; the caption says how far). It is dropped,
%   its build stopped, for another dataset, another model (a fit, Fit
%   again, the window open on another) or none (ICA off), and when its file
%   goes. What it gives for the strip's columns is kept (ArtICAActivity)
%   until the envelope or the strip's width changes, so a redraw reads
%   nothing. No model, ICA off, or the envelope not built yet: no lines.
%
%   Called by drawArtifactView, so on every change to the plot, the periods,
%   the active dataset or the ICA components window (refreshArtifactICA),
%   and by refreshManualArtifactsTable (the Artifacts tab shown). Nothing
%   but the envelopes is read.
%
%   See also EphysTraceOverview, EphysTraceEnvelope, drawArtifactView,
%   showArtifactView, buildArtifactsTab, icaActivity, onICAComponents.

ov = obj.ArtOverview;
if isempty(ov) || ~isvalid(ov); return; end
d = obj.currentDataset();
dur = recordingSeconds(d);
onTab = isvalid(obj.Tabs) && obj.Tabs.SelectedTab == obj.TabArtifacts;

% the recording's envelope, then the ICA components' (one build at a time)
makeRec = [];
if ~isnan(dur) && d.NumFiles > 0 && ~isempty(d.PerFile)
    makeRec = @() EphysTraceSource.recording(d, Reference="none");
end
E = syncEnvelope(obj, "ArtEnvelope", d, makeRec, "", @(e) onTab && ~vizBuilding(obj, e));
m = artICAModel(obj, d, false);
[makeICA, icaKey] = componentsSource(d, m, makeRec);
syncEnvelope(obj, "ArtICAEnvelope", d, makeICA, icaKey, @(~) onTab && ~recordingBusy(obj));

if isnan(dur)
    ov.setDuration(1);
    ov.setSignal([]);
    ov.setShading([]);
    ov.setView([]);
    ov.setRate([]);
    if isempty(d)
        ov.Caption = "whole recording of the active dataset (scan a project first)";
    else
        ov.Caption = "whole recording: its length is not known yet (Go to (s) reads it)";
    end
    return
end
ov.setDuration(dur);
ov.setSignal(E, keptChannels(d));
col = artifactColors();
ov.setShading(struct('intervals', {d.adjustArtifacts(obj.ArtView.intervals), d.ManualArtifacts}, ...
    'color', {col.auto, col.manual}));
w = obj.ArtView.win;
if isstruct(w) && ~isfield(w, 'error') && ~isempty(w.X)
    if isequal(obj.ArtView.drawn.key, [w.k, w.s0, size(w.X, 1)])
        xl = obj.ArtViewAxes.XLim;       % drawn: the view on it
        ov.setView(xl(1), diff(xl));
    else
        ov.setView(w.s0 / w.Fs, (size(w.X, 1) - 1) / w.Fs);   % the window's first to last sample
    end
else
    ov.setView([]);
end
ov.Caption = caption(obj, E) + drawICALines(obj, ov, d, m);
end


function E = syncEnvelope(obj, prop, d, make, key, canStart)
% obj.(PROP) (ArtEnvelope or ArtICAEnvelope): the envelope of D's source
% MAKE() ([] = none: let go). Kept while it is D's (and its source's key is
% KEY, when KEY is not ""); replaced (its build stopped) for another
% dataset or key, or when its file went (stale) or appeared since (built
% by the Visualize tab or a precompute). A missing one is built while
% CANSTART(E) is true (the Artifacts tab showing, and no other build in
% the way).
E = obj.(prop);
if ~isempty(E) && (~isvalid(E) || isempty(d) || isempty(make) || E.Source.Dataset ~= d || E.State == "stale" ...
        || (E.State == "missing" && isfile(E.File)) || (key ~= "" && E.SourceKey ~= key))
    dropEnvelope(obj, prop);
    E = [];
end
if isempty(d) || isempty(make)
    return
end
if isempty(E)
    try
        E = EphysTraceEnvelope(make());
    catch
        E = [];
        return               % no envelope: the strip is drawn without what it would give
    end
    E.ProgressFcn = @(e) envelopeChanged(obj, prop, e, false);
    E.DoneFcn = @(e) envelopeChanged(obj, prop, e, true);
    obj.(prop) = E;
end
if E.State == "missing" && canStart(E)
    E.start();
end
end


function dropEnvelope(obj, prop)
% Let go of obj.(PROP); a build under way stops (its partial file is deleted).
E = obj.(prop);
obj.(prop) = [];
if prop == "ArtICAEnvelope"
    obj.ArtICAActivity = [];
end
if ~isempty(E) && isvalid(E)
    delete(E);
end
end


function [make, key] = componentsSource(d, m, makeRec)
% The ICA components' source of D's model M.state (artICAModel), as a
% function making it, with its key; [] and "" when there is none (no
% model, ICA off, the recording's length not known, or no random access).
make = [];
key = "";
if isempty(makeRec) || isempty(m.state)
    return
end
try
    src = EphysTraceSource.components(d, m.state);
catch
    return
end
make = @() src;
key = src.key();
end


function tf = recordingBusy(obj)
% True while the recording's envelope is being built, here or for the
% Visualize tab: the ICA components' waits (one pass over the recording at
% a time).
R = obj.ArtEnvelope;
tf = ~isempty(R) && isvalid(R) && (R.State == "building" || (R.State == "missing" && vizBuilding(obj, R)));
end


function tf = vizBuilding(obj, E)
% True when the Visualize tab is building E's file (the recording as
% stored, or "As the pipeline" with no ICA and no reference): one build is enough.
tf = false;
v = obj.Viewer;
if isempty(v) || ~isvalid(v); return; end
V = v.Envelope;
tf = ~isempty(V) && isvalid(V) && V.State == "building" && V.File == E.File;
end


function envelopeChanged(obj, prop, e, done)
% Envelope obj.(PROP)'s build went on (DONE: it ended): the caption says
% how far; once built, the strip draws what it gives (and the next build
% may start).
if ~isvalid(obj) || isempty(obj.(prop)) || ~isvalid(obj.(prop)) || obj.(prop) ~= e
    return
end
ov = obj.ArtOverview;
if isempty(ov) || ~isvalid(ov); return; end
if done
    obj.drawArtifactOverview();
else
    d = obj.currentDataset();
    ov.Caption = caption(obj, obj.ArtEnvelope) + drawICALines(obj, ov, d, artICAModel(obj, d, false));
end
end


function note = drawICALines(obj, ov, d, m)
% The strip's ICA lines (setRate) from ArtICAEnvelope, for the model and
% components M (artICAModel) and the component the ICA components window
% shows; NOTE, the caption's words for them: what the lines are and the
% microvolts at full height, how far the envelope is read, or "".
note = "";
R = [];
E = obj.ArtICAEnvelope;
if ~isempty(E) && isvalid(E)
    switch E.State
        case "building"
            note = sprintf("; reading ICA activity: %.0f%%", 100 * E.Progress);
        case "failed"
            note = "; ICA activity could not be read: " + E.Message;
        otherwise
            if E.isReady()
                [R, note] = icaLines(obj, ov, d, m, E);
            end
    end
end
ov.setRate(R);
end


function [R, note] = icaLines(obj, ov, d, m, E)
% The lines of the built envelope E: the components taken out (M.remove)
% and the one the window shows, binned to the strip's columns
% (icaActivity, kept in ArtICAActivity), on one scale.
R = [];
note = "";
try
    A = icaActivity(E, ov.columns(), obj.ArtICAActivity);
catch
    obj.ArtICAActivity = [];   % the file went or changed under it: built again on the next draw
    return
end
obj.ArtICAActivity = A;
nComp = size(A.amp, 2);
col = artifactColors();
v = {};
color = {};
name = strings(1, 0);
words = strings(1, 0);
r = m.remove(m.remove >= 1 & m.remove <= nComp);
if ~isempty(r)
    v{end+1} = sqrt(sum(double(A.amp(:, r)) .^ 2, 2));
    color{end+1} = col.icaRemoved;
    name(end+1) = "ICA removed (at most about)";
    words(end+1) = "ICA removed (red)";
end
dlg = icaDialogOn(obj, d);
if ~isempty(dlg) && isscalar(dlg.Selected) && dlg.Selected >= 1 && dlg.Selected <= nComp
    k = dlg.Selected;
    v{end+1} = double(A.amp(:, k));
    color{end+1} = col.icaComponent;
    name(end+1) = "ICA component " + k;
    words(end+1) = "component " + k + " (teal)";
end
if isempty(v)
    return
end
top = max(cellfun(@(x) max(x, [], 'omitnan'), v));
if ~(top > 0); top = 1; end
y = cellfun(@(x) 0.9 * x / top, v, 'UniformOutput', false);
R = struct('x', A.t, 'y', y, 'color', color, 'name', cellstr(name));
lbl = "; line: ";
if numel(v) > 1; lbl = "; lines: "; end
note = lbl + strjoin(words, ", ") + ", full height " + microvolts(top / 0.9) + " uV";
end


function s = microvolts(v)
% V in a few digits: "85", "7.2".
if v >= 10
    s = sprintf("%.0f", v);
else
    s = sprintf("%.2g", v);
end
end


function s = caption(obj, E)
% The strip's words: what a click does, and how far its signal is.
s = "whole recording, as stored: click or drag to show it above";
if isempty(E) || ~isvalid(E)
    return
end
switch E.State
    case "building"
        s = s + sprintf(" (reading its signal: %.0f%%)", 100 * E.Progress);
    case "failed"
        s = s + " (its signal could not be read: " + E.Message + ")";
    case "missing"
        if vizBuilding(obj, E)
            s = s + " (its signal is being read for the Visualize tab)";
        end
end
end


function dur = recordingSeconds(d)
% The recording's length (s), NaN when not known (no dataset, or its
% metadata not read yet).
dur = NaN;
if isempty(d); return; end
if isfinite(d.NumSamples) && d.NumSamples > 0 && isfinite(d.Fs) && d.Fs > 0
    dur = d.NumSamples / d.Fs;
end
end


function ch = keptChannels(d)
% The channels a run reads (the Probe tab's exclusions and the bad channels
% left out), all of them when that leaves none.
ch = setdiff(1:d.NumChannels, d.excludedChannels());
if isempty(ch)
    ch = 1:d.NumChannels;
end
end
