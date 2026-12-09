function loadVizEvents(obj, out, read)
%loadVizEvents  The plotted dataset's digital-input events, for the Visualize plot.
%   obj.loadVizEvents(OUT, READ) finds the events of VizDataset (OUT: its
%   EphysDataset.outputs) as datasetEventLines does: from the Signals
%   step's extract, else the dataset's <Name>_events.mat, else, with READ
%   only, the recording itself. It sets VizData.events
%   (EphysTraceViewer.eventLines: on the traces' clock) and
%   VizData.eventsNote, fills the Lines list (a line picked before stays
%   picked, else every line with an event is) and enables Read events
%   while there are none. The caller hands them to the viewer
%   (applyVizSettings "events") and draws. The Artifacts plot finds its
%   own the same way (artEventLines).
%
%   See also onVizReadEvents, applyVizSettings, datasetEventLines,
%   EphysTraceViewer.eventLines, EphysDataset.digitalEvents.

d = obj.VizDataset;
[E, note] = datasetEventLines(d, out, read);
obj.VizData.events = E;
obj.VizData.eventsNote = note;

% The Lines list: every line, the ones picked before (else those with events) selected.
names = cell(1, 0);
if ~isempty(E); names = cellstr([E.name]); end
before = string(obj.VizEventLinesListBox.Value);
had = string(obj.VizEventLinesListBox.Items);
obj.VizEventLinesListBox.Items = names;
if ~isempty(E) && any(ismember(had, [E.name]))
    obj.VizEventLinesListBox.Value = cellstr(intersect([E.name], before, 'stable'));
elseif ~isempty(E)
    obj.VizEventLinesListBox.Value = names(arrayfun(@(e) ~isempty(e.on), E));
end
obj.VizEventsLabel.Text = note;
obj.VizEventsReadButton.Enable = matlab.lang.OnOffSwitchState(isempty(E));
end
