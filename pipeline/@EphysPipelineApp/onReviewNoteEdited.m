function onReviewNoteEdited(obj, evt)
%onReviewNoteEdited  Save a Notes cell of the Review units table.
%   The note belongs to the cluster in column 1 of the edited row and is
%   written with EphysDataset.writeUnitNotes to cluster_notes.tsv next to the
%   sort, the file phy reads and writes as its "notes" label, so every later
%   read (spikes step, exports, unitTable) carries it. A failed write puts the
%   previous text back and says why. The table is filled again in its sort
%   (showReviewUnits). evt.Indices is the edited cell in Data, whatever the
%   sort shows. Nothing is written, and an alert says why, while a sort of
%   the folder is running or once its spike_clusters.npy no longer matches
%   the loaded table (staleSort): a new sort numbers its clusters from 0
%   again, so the note would land on another unit.
if isempty(obj.ReviewData) || isempty(evt.Indices)
    return
end
row = evt.Indices(1);
C = obj.ReviewUnitsTable.Data;
if ~iscell(C) || size(C, 1) < row
    return
end
cid = C{row, 1};
u = find(obj.ReviewData.clusterID == cid, 1);
if isempty(u)
    return
end
note = strtrim(regexprep(string(evt.NewData), '[\t\r\n]+', ' '));
why = staleSort(obj);
if why ~= ""
    obj.showReviewUnits();   % the note as it was
    AppDialog.alert(obj.Fig, sprintf("The note for unit %d was not saved. %s", cid, why), "Review");
    return
end
try
    EphysDataset.writeUnitNotes(obj.ReviewData.folder, cid, note);
catch ME
    obj.showReviewUnits();   % the note as it was
    uialert(obj.Fig, sprintf("Could not save the note for unit %d:\n%s", cid, ME.message), "Review");
    return
end
obj.ReviewData.notes(u) = note;
obj.ReviewData.units.notes(u) = note;
obj.showReviewUnits();
obj.setStatus(sprintf("Saved the note for %s.", obj.ReviewData.unitLabel(u)), ...
    "Notes are kept in cluster_notes.tsv next to the sort.");
end


function why = staleSort(obj)
%staleSort  Why the Review table may no longer describe the sort in its folder ("" when it does).
%   A followed sorting run of the folder is going, or spike_clusters.npy
%   (Kilosort4, phy) does not hold the cluster of every spike as loaded.
R = obj.ReviewData;
why = "";
key = @(p) EphysDataset.pathKey(string(EphysDataset.resolvePhyDir(p)));
going = obj.KSRuns(~[obj.KSRuns.done]);
if any(arrayfun(@(r) key(r.resultsDir) == key(R.folder), going))
    why = "A sort of this folder is running. When it ends, press Refresh on the Review tab.";
    return
end
try
    now = double(readNPY(fullfile(R.folder, 'spike_clusters.npy')));
    same = isequal(now(:), reshape(R.clusterID(R.spikeUnitIdx), [], 1));
catch
    same = false;
end
if ~same
    why = "The sort in this folder changed since it was loaded (sorted again, or saved in phy), " + ...
        "so the unit numbers may not mean the same units. Press Refresh on the Review tab and type the note again.";
end
end
