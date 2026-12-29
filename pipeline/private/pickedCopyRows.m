function [rows, row, S] = pickedCopyRows(T, rows, who, verb)
%pickedCopyRows  Check the session rows picked by hand to become one session.
%   [ROWS, ROW, S] = pickedCopyRows(T, ROWS, WHO, VERB) takes a
%   findCopySessions table and rows of it (indices or a logical mask). ROWS
%   comes back as sorted indices, ROW is the one that holds the recording
%   folder, and S is T(ROWS, :). WHO is the calling function: it errors
%   with <WHO>:BadRows when ROWS name fewer than two rows, several
%   subjects, or not exactly one recording folder. VERB ("stitch", "pair")
%   completes the message.
%
%   See also stitchCopySessions, pairCopySessions.
id = [who ':BadRows'];
if islogical(rows)
    rows = find(rows);
end
rows = unique(double(rows(:)));
if numel(rows) < 2 || any(rows < 1 | rows > height(T) | rows ~= round(rows))
    error(id, 'Pick at least two rows of the session table to %s.', verb);
end
S = T(rows, :);
subjects = unique(S.Subject);
if numel(subjects) > 1
    error(id, 'The rows belong to different subjects: %s.', strjoin(subjects, ", "));
end
row = rows(S.RecordingDir ~= "");
if numel(row) ~= 1
    error(id, 'The rows must hold exactly one recording folder; they hold %d.', numel(row));
end
end
