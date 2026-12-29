function [T, row, kept] = pairCopySessions(T, rows)
%pairCopySessions  Merge a recording's row and an ePsych file's row into one paired session.
%   T = pairCopySessions(T, rows) takes a findCopySessions table and the
%   rows (indices or a logical mask), picked by hand, that hold one
%   recording folder and the one ePsych file that belongs to it, and replaces
%   them with one "paired" row, which copySessions copies as any other: the
%   recording and its ePsych file into one session folder. Use it where the
%   times in the names do not decide the pairing (ambiguous rows) or lie
%   outside the pairing window (recording_only and epsych_only rows).
%
%   The rows must hold exactly one recording folder and exactly one ePsych
%   file, of one subject. For a recording with several ePsych files use
%   stitchCopySessions. The times are not checked: the choice is yours, and
%   the Note says how far apart they are. The other rows are left as they
%   are, so an ePsych file you did not pick stays "ambiguous".
%
%   The paired row takes the recording folder row's place (RecordingDir,
%   RecordingTime, RecordingDuration, Reader, ImpedanceFile, DestDir are
%   kept); the ePsych file's row is removed. It has
%     Status        "paired"
%     EpsychFile, EpsychTime, EpsychTrials   the ePsych file's
%     DeltaT        EpsychTime - RecordingTime
%     Note          "paired by hand: " and the file, with its start relative
%                   to the recording
%
%   [T, ROW, KEPT] = pairCopySessions(...) also returns the paired row's
%   index in the returned T and a logical mask of the input rows that remain
%   (in order), to carry per-row state such as tick boxes along.
%
%   Errors with pairCopySessions:BadRows when ROWS name fewer than two
%   rows, several subjects, not exactly one recording folder, or not exactly
%   one ePsych file.
%
%   Example
%     T = findCopySessions("SUBJ-ID-1255", "260916");
%     T = pairCopySessions(T, [2 3]);        % an ambiguous recording and the right ePsych file
%     R = copySessions(T(T.Status == "paired", :), DryRun=false);
%
%   See also findCopySessions, stitchCopySessions, copySessions.

arguments
    T table
    rows {mustBeVector}
end

[rows, row, S] = pickedCopyRows(T, rows, 'pairCopySessions', 'pair');
files = [S.EpsychFile; vertcat(S.StitchFiles{:})];
files = unique(files(files ~= ""));
if isempty(files)
    error('pairCopySessions:BadRows', 'The rows hold no ePsych file to pair with the recording.');
elseif numel(files) > 1
    error('pairCopySessions:BadRows', ...
        'The rows must hold exactly one ePsych file to pair; they hold %d. To join several into one session, stitch them.', numel(files));
end
from = find(S.EpsychFile == files, 1);

T.Status(row) = "paired";
T.EpsychFile(row) = files;
T.EpsychTime(row) = S.EpsychTime(from);
T.DeltaT(row) = S.EpsychTime(from) - T.RecordingTime(row);
T.EpsychTrials(row) = S.EpsychTrials(from);
[~, n, x] = fileparts(files);
T.Note(row) = sprintf("paired by hand: %s (%+.0f s)", n + x, seconds(T.DeltaT(row)));

kept = true(height(T), 1);
kept(rows(rows ~= row)) = false;
T = T(kept, :);
row = nnz(kept(1:row));
end
