function sources = unstitchRecordings(folder)
%unstitchRecordings  Undo stitchRecordings: the recordings are datasets of their own again.
%   SOURCES = unstitchRecordings(FOLDER) takes the folder of a stitched
%   dataset (or its EphysDataset) and renames its recording-stitch.json to
%   recording-stitch-undone.json. The next scan then lists the recordings
%   again and no longer the stitched dataset. SOURCES are their folders ([]
%   when the file could not be read).
%
%   Nothing is deleted: the recordings were never changed, and the stitched
%   dataset's manifest, its joined ePsych file and any outputs stay in FOLDER
%   (or the output root). Stitching the same recordings again takes the
%   folder up again, with everything that was saved in its manifest.
%
%   Errors with unstitchRecordings:NotStitched when FOLDER is not a stitched
%   dataset's.
%
%   See also stitchRecordings, recordingStitch.

if isa(folder, 'EphysDataset'); folder = folder.Folder; end
folder = string(folder);
file = fullfile(folder, EphysReader.StitchFile);
if ~isscalar(folder) || ~isfile(file)
    error('unstitchRecordings:NotStitched', 'Not a stitched dataset: %s', strjoin(folder, ", "));
end
sources = strings(1, 0);
try
    S = recordingStitch(folder);
    sources = [S.parts.folder];
catch ME   % a file that cannot be read is still put aside, which brings the recordings back
    warning('unstitchRecordings:Unreadable', '%s', ME.message);
end
[ok, msg] = movefile(file, fullfile(folder, EphysReader.StitchUndoneFile), 'f');
if ~ok
    error('unstitchRecordings:CannotWrite', '%s could not be renamed: %s', file, msg);
end
end
