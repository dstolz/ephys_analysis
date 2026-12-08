function drawArtifactOverview(obj)
%drawArtifactOverview  The strip under the Artifacts tab's plot: the active dataset's whole recording.
%   Draws on ArtOverviewAxes (ArtOverview, an EphysTraceOverview, as the
%   Visualize tab's overview strip) the active dataset's recording from its
%   start to its end: its signal, the detected artifacts of the last Detect /
%   Preview (orange, with the bounds moved by hand) and the manual periods
%   (purple; artifactColors), and a blue box where the plot above is (the
%   window drawn: an artifact with its context, or a stretch). A click on
%   the strip shows that time in the plot (buildArtifactsTab's
%   overviewClick): the detected artifact clicked, within three pixels of
%   it, else the recording around it.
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
%   Called by drawArtifactView, so on every change to the plot, the periods
%   or the active dataset, and by refreshManualArtifactsTable (the
%   Artifacts tab shown). Nothing but the envelope is read.
%
%   See also EphysTraceOverview, EphysTraceEnvelope, drawArtifactView,
%   showArtifactView, buildArtifactsTab.

ov = obj.ArtOverview;
if isempty(ov) || ~isvalid(ov); return; end
d = obj.currentDataset();
syncEnvelope(obj, d);
E = obj.ArtEnvelope;
dur = recordingSeconds(d);
if isnan(dur)
    ov.setDuration(1);
    ov.setSignal([]);
    ov.setShading([]);
    ov.setView([]);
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
    ov.setView(w.s0 / w.Fs, (size(w.X, 1) - 1) / w.Fs);   % the window's first to last sample
else
    ov.setView([]);
end
ov.Caption = caption(obj, E);
end


function syncEnvelope(obj, d)
% ArtEnvelope: the envelope of D's recording as stored. Kept while it is
% D's; replaced (its build stopped) for another dataset, or when its file
% went (stale) or appeared since (built by the Visualize tab). A missing
% one is built while the Artifacts tab is showing.
E = obj.ArtEnvelope;
if ~isempty(E) && (~isvalid(E) || isempty(d) || E.Source.Dataset ~= d || E.State == "stale" ...
        || (E.State == "missing" && isfile(E.File)))
    dropEnvelope(obj);
    E = [];
end
if isempty(d) || isnan(recordingSeconds(d)) || ~(d.NumFiles > 0 && ~isempty(d.PerFile))
    return
end
if isempty(E)
    try
        E = EphysTraceEnvelope(EphysTraceSource.recording(d, Reference="none"));
    catch
        return               % no envelope: the strip draws the periods and the view only
    end
    E.ProgressFcn = @(e) envelopeChanged(obj, e, false);
    E.DoneFcn = @(e) envelopeChanged(obj, e, true);
    obj.ArtEnvelope = E;
end
if E.State == "missing" && isvalid(obj.Tabs) && obj.Tabs.SelectedTab == obj.TabArtifacts ...
        && ~vizBuilding(obj, E)
    E.start();
end
end


function dropEnvelope(obj)
% Let go of ArtEnvelope; a build under way stops (its partial file is deleted).
E = obj.ArtEnvelope;
obj.ArtEnvelope = [];
if ~isempty(E) && isvalid(E)
    delete(E);
end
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


function envelopeChanged(obj, e, done)
% The envelope's build went on (DONE: it ended): the caption says how far;
% once built, the strip draws the signal.
if ~isvalid(obj) || isempty(obj.ArtEnvelope) || ~isvalid(obj.ArtEnvelope) || obj.ArtEnvelope ~= e
    return
end
ov = obj.ArtOverview;
if isempty(ov) || ~isvalid(ov); return; end
if done
    obj.drawArtifactOverview();
else
    ov.Caption = caption(obj, e);
end
end


function s = caption(obj, E)
% The strip's words: what a click does, and how far its signal is.
s = "whole recording, as stored: click to show it above";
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
