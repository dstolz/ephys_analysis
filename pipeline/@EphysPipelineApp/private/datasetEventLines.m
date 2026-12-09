function [E, note] = datasetEventLines(d, out, read)
%datasetEventLines  A dataset's digital-input event lines, for the Visualize and Artifacts plots.
%   [E, NOTE] = datasetEventLines(D, OUT, READ) finds the events of dataset
%   D (OUT: its EphysDataset.outputs), taking the first of
%     1. the Signals step's extract: its events, with the lines named and
%        their polarity applied as when the step ran
%     2. the dataset's events cache, <Name>_events.mat (written by the
%        Trials tab, a Signals run or Read events), when it exists
%     3. with READ only, the recording itself (EphysDataset.digitalEvents,
%        which can mean reading all of it, and then writes the cache)
%   and gives 2 and 3 the polarity of the dataset's
%   TrialConfig.InvertedLines (digitalLinePolarity), then adds the derived
%   events of the behavior file (EphysDataset.readDerivedEvents) to
%   whichever it took. E is EphysTraceViewer.eventLines (on the traces'
%   clock, every line shown); NOTE says where they came from and how many
%   there are, or why there are none.
%
%   See also loadVizEvents, artEventLines, EphysTraceViewer.eventLines,
%   EphysDataset.digitalEvents.

E = EphysTraceViewer.emptyEvents();
note = "";
if out.has("extract")
    w = warning('off', 'MATLAB:load:variableNotFound');
    restore = onCleanup(@() warning(w));
    try
        S = out.load("extract", "events", "info");
        if isfield(S, 'events') && isstruct(S.events) && isscalar(S.events) && ~isempty(fieldnames(S.events))
            fs = NaN;
            if isfield(S, 'info') && isstruct(S.info) && isfield(S.info, 'origFs')
                fs = double(S.info.origFs);
            end
            E = EphysTraceViewer.eventLines(withDerived(S.events, d), fs);
            note = "Events from the Signals step's extract.";
        end
    catch ME
        note = "The extract's events were not read: " + string(ME.message) + " ";
    end
    clear restore
end
cacheFile = fullfile(d.outputFolder(), d.Name + "_events.mat");
if isempty(E) && (read || isfile(cacheFile))
    try
        R = d.digitalEvents();
        inverted = string.empty(1, 0);
        if isfield(d.TrialConfig, 'InvertedLines')
            inverted = reshape(string(d.TrialConfig.InvertedLines), 1, []);
        end
        ev = digitalLinePolarity(R.events, inverted, R.nSamples, R.Fs);
        E = EphysTraceViewer.eventLines(withDerived(ev, d), R.Fs);
        if R.source == "cache"
            note = "Events from " + d.Name + "_events.mat.";
        else
            note = "Events read from the recording.";
        end
    catch ME
        note = note + "The recording's events were not read: " + string(ME.message);
    end
end
if isempty(E) && note == ""
    note = "No events yet: none in a Signals extract or an events file. " + ...
        "Read events reads the recording's digital inputs.";
elseif ~isempty(E)
    n = arrayfun(@(e) numel(e.on), E);
    note = note + sprintf(" %d line(s), %d with events.", numel(E), nnz(n));
end
end


function ev = withDerived(ev, d)
%withDerived  The events with the behavior file's derived events added.
try
    D = d.readDerivedEvents();
catch
    return   % an unreadable behavior file leaves the recorded lines
end
for k = 1:numel(D)
    ev.(D(k).name) = D(k).intervals;
end
end
