function [E, looked] = artEventLines(obj, how)
%artEventLines  The active dataset's digital lines, for the Artifacts plot.
%   [E, LOOKED] = artEventLines(OBJ, HOW) returns the event lines kept for
%   the active dataset in ArtView.events (EphysTraceViewer.eventLines on
%   the recording's clock, as the plot's; E(i).show: picked in Lines), []
%   when there are none, after looking for them as HOW says:
%     "kept"   nothing is looked for: what is kept for the active dataset
%              (drawArtifactView, which never reads)
%     "find"   from the Signals step's extract or <Name>_events.mat
%              (datasetEventLines; never the recording), the first time
%              for this dataset and only while Events
%              (ArtViewEventsDropDown) draws them: showArtifactView, on
%              each window it reads
%     "again"  as "find", whatever Events says, also when none were found
%              before (a run, the Trials tab or Visualize may have kept
%              them since): the Events box, the Lines menu
%     "read"   the recording's digital inputs (Read events in the Lines
%              menu: can mean reading all of it; kept in <Name>_events.mat
%              for next time)
%   LOOKED says whether they were looked for for the active dataset (E []:
%   none found). A line picked in Lines before stays picked when the new
%   lines have it, else every line with an event is, as in the Visualize
%   tab's Lines list. The Lines button (ArtViewEventLinesButton) says how
%   many lines are drawn, its tooltip where they came from.
%
%   See also datasetEventLines, drawArtifactView, loadVizEvents.

E = [];
d = obj.currentDataset();
ev = obj.ArtView.events;
key = "";
if ~isempty(d)
    key = string(d.Folder) + "|" + d.Name;
end
looked = key ~= "" && ev.key == key;
switch how
    case "find"
        doLoad = ~looked && string(obj.ArtViewEventsDropDown.Value) ~= "off";
    case "again"
        doLoad = ~looked || isempty(ev.E);
    case "read"
        doLoad = true;
    otherwise   % "kept"
        doLoad = false;
end
if doLoad && key ~= ""
    try
        [Enew, note] = datasetEventLines(d, d.outputs(), how == "read");
    catch ME
        Enew = EphysTraceViewer.emptyEvents();
        note = "The events were not found: " + string(ME.message);
    end
    ev = struct('key', key, 'E', keepPicks(Enew, ev.E), 'note', note);
    obj.ArtView.events = ev;
    looked = true;
end
if looked && ~isempty(ev.E)
    E = ev.E;
end
syncLinesButton(obj, E, looked, ev.note);
end


function E = keepPicks(E, before)
% The lines E shown as picked BEFORE (the lines kept until now, maybe
% another dataset's): those picked there when E has any of its lines,
% else every line with an event.
if isempty(E); return; end
names = [E.name];
had = strings(1, 0);
picked = strings(1, 0);
if ~isempty(before)
    had = [before.name];
    picked = had([before.show]);
end
if any(ismember(names, had))
    show = ismember(names, picked);
else
    show = arrayfun(@(e) ~isempty(e.on), E);
end
for i = 1:numel(E)
    E(i).show = show(i);
end
end


function syncLinesButton(obj, E, looked, note)
% The Lines button: how many of the lines are drawn ("Lines..." before
% they are looked for), and in its tooltip where they came from.
b = obj.ArtViewEventLinesButton;
if isempty(b) || ~isvalid(b); return; end
tip = "The digital lines to draw: a menu of them, each ticked while it is drawn, and Read events, " + ...
    "which reads the recording's digital inputs while none are found (it can mean reading all of " + ...
    "it; kept in <Name>_events.mat for next time). Lines with no event start unpicked.";
if ~looked
    b.Text = "Lines...";
elseif isempty(E)
    b.Text = "Lines: none";
    tip = tip + newline + newline + note;
else
    b.Text = sprintf("Lines: %d of %d", nnz([E.show]), numel(E));
    tip = tip + newline + newline + note;
end
b.Tooltip = tip;
end
