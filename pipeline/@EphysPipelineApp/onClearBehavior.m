function onClearBehavior(obj)
%onClearBehavior  Remove the active dataset's Epsych2 association.
%   A <Name>_behavior.mat written earlier stays on disk; the status bar
%   says so. The Trials tab is emptied (clearTrialsView): its pairing was
%   made for the session cleared.
if obj.refuseWhileRunning("Clear"); return; end
d = obj.currentDataset();
if isempty(d); return; end
changed = d.BehaviorFile ~= "";
d.BehaviorFile = "";
obj.saveManifests(d);
obj.refreshDatasetsTable();
if changed; obj.clearTrialsView(); end   % its pairing is of the session cleared
msg = d.Name + ": behavior association cleared.";
if isfile(fullfile(d.outputFolder(), d.Name + "_behavior.mat"))
    msg = msg + " " + d.Name + "_behavior.mat, written earlier, is still on disk; the NWB export does not use it " ...
        + "until the Behavior step is run again.";
end
obj.setStatus(msg, "");
end
