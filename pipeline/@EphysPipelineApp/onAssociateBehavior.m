function onAssociateBehavior(obj)
%onAssociateBehavior  Pick an Epsych2 session file for the active dataset.
%   A <Name>_behavior.mat written for another session stays on disk; the
%   status bar says so. Another session than before empties the Trials tab
%   (clearTrialsView), so the pairing shown there, made for the session
%   before, is never approved or written with this one.
if obj.refuseWhileRunning("Associate file"); return; end
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Behavior");
    return
end
start = char(d.BehaviorFile);
if isempty(start)
    dirs = obj.gatherBehaviorSection().SearchDirs;
    if ~isempty(dirs) && isfolder(dirs(1)); start = char(dirs(1)); else; start = pwd; end
end
[f, p] = uigetfile({'*.mat', 'Epsych2 session (*.mat)'}, "Associate an Epsych2 session with " + d.Name, start);
figure(obj.Fig);
if isequal(f, 0); return; end
file = fullfile(p, f);
try
    meta = epsychSessionMeta(file);
catch ME
    uialert(obj.Fig, "Not an Epsych2 session file:" + newline + string(ME.message), "Behavior");
    return
end
changed = d.BehaviorFile ~= string(file);
d.BehaviorFile = string(file);
obj.saveManifests(d);
obj.refreshDatasetsTable();
if changed; obj.clearTrialsView(); end   % its pairing is of the session before
msg = string(sprintf("%s: associated %s (%s, %d trials).", d.Name, f, meta.subject, meta.nTrials));
if changed && isfile(fullfile(d.outputFolder(), d.Name + "_behavior.mat"))
    msg = msg + " The " + d.Name + "_behavior.mat on disk was written before this; when it is of another session, " ...
        + "the NWB export does not use it until the Behavior step is run again.";
end
obj.setStatus(msg, "");
end
