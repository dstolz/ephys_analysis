function rescanReplaced(obj, gone, folders, text, hint)
%rescanReplaced  Scan again after other datasets took the place of datasets GONE (stitched, or unstitched).
%   obj.rescanReplaced(GONE, FOLDERS, TEXT, HINT): GONE are indices into the
%   project before the scan, FOLDERS the datasets that replace them. The
%   first of those becomes the active dataset, and all are ticked when one
%   of GONE was; the other ticks stay. TEXT and HINT go to the status bar.
%
%   See also onStitchRecordings, onUnstitchRecording, onScan.
ticked = obj.tickedDatasetIndices();
wasTicked = any(ismember(gone, ticked));
keep = reshape(arrayfun(@(i) string(obj.Project.datasetKey(i)), setdiff(ticked, gone)), 1, []);
if wasTicked   % else the scan would report them as ticked and not found
    obj.applySelectionToTable(struct('Selection', "list", 'Datasets', keep));
end
before = obj.Project;
obj.onScan();
if obj.Project == before   % canceled, or it failed
    obj.setStatus(text + " The project was not scanned again.", "Press Scan to list it.");
    return
end
keys = arrayfun(@(f) EphysProject.relativeKey(obj.Project.Root, f), reshape(folders, 1, []));
at = obj.Project.findByKey(keys);
if wasTicked
    obj.applySelectionToTable(struct('Selection', "list", 'Datasets', [keep, keys(at > 0)]));
    obj.onConfigChanged();
end
at = at(at > 0);
if ~isempty(at); obj.selectDataset(at(1)); end
obj.setStatus(text, hint);
end
