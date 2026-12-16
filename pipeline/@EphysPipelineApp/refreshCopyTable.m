function refreshCopyTable(obj)
%refreshCopyTable  Show CopySessions with the Copy ticks, the last copy results and row colors.
%   Unpaired rows are orange, ambiguous rows red (and cannot be ticked),
%   stitched rows blue (their ePsych files joined by " + "); a failed copy
%   result is red, a copied / already present one green. The row a background
%   copy is inside says how far through it is (showCopyProgress), so a long
%   batch can be read from the table as well as from the progress panel.
%
%   The table sorts. A header click is remembered (tableSort "Copy") and
%   the sessions are put in its order, so the table, CopySessions and the
%   ticks, results and messages stay one list in any order. Subject and
%   Date (the recording's day, else the ePsych file's) are columns of their own;
%   Impedance names the recording's impedance file, copied with it.

tbl = obj.CopyTable;
if isempty(tbl) || ~isvalid(tbl); return; end
removeStyle(tbl);
T = obj.CopySessions;
if isempty(T)
    T = findCopySessionsEmpty();
end
n = height(T);
if numel(obj.CopyTicked) ~= n;     obj.CopyTicked = false(n, 1); end
if numel(obj.CopyStatus) ~= n; obj.CopyStatus = strings(n, 1); end
if numel(obj.CopyMessage) ~= n;    obj.CopyMessage = strings(n, 1); end

epsych = leafName(T.EpsychFile);
for k = find(T.Status == "stitched").'
    epsych(k) = strjoin(leafName(T.StitchFiles{k}), " + ");
end
result = liveResults(obj, n);
day = T.RecordingTime;
day(isnat(day)) = T.EpsychTime(isnat(day));
impedance = strings(n, 1);   % a table made by hand may lack the column
if ismember("ImpedanceFile", string(T.Properties.VariableNames))
    impedance = leafName(string(T.ImpedanceFile));
end
D = table(obj.CopyTicked(:), T.Status, T.Subject, dayText(day), leafName(T.RecordingDir), readerText(T.Reader), timeText(T.RecordingTime), ...
    durationText(T.RecordingDuration), epsych, timeText(T.EpsychTime), trialsText(T.EpsychTrials), deltaText(T.DeltaT), ...
    impedance, T.DestDir, result, obj.CopyMessage(:), T.Note, ...
    'VariableNames', {'Copy', 'Status', 'Subject', 'Date', 'Recording folder', 'Format', 'Recording time', 'Duration', 'ePsych file', ...
    'ePsych time', 'Trials', 'ePsych - recording', 'Impedance', 'Destination', 'Result', 'Message', 'Note'});

% A header click's sort is kept by putting the sessions themselves in that order, so the
% rows of the table, CopySessions and its ticks, results and messages stay one list (the
% selection, ticks and a copy's results all go by row). While a background copy runs its
% rows are told apart by position (CopyRows), so the list is left as it is.
[Ds, ord] = TableSort.apply(D, obj.tableSort("Copy"));
if ~isequal(ord, (1:n).') && isempty(obj.CopyJob)
    obj.CopySessions = T(ord, :);
    obj.CopyTicked = obj.CopyTicked(ord);
    obj.CopyStatus = obj.CopyStatus(ord);
    obj.CopyMessage = obj.CopyMessage(ord);
    T = obj.CopySessions;
    D = Ds;
end
resultCol = find(D.Properties.VariableNames == "Result");
tbl.Data = D;
tbl.ColumnEditable = [true, false(1, width(D) - 1)];
tbl.ColumnWidth = {45, 95, 90, 84, 185, 75, 120, 70, 205, 120, 50, 110, 205, 'auto', 105, 'auto', 'auto'};

for k = 1:n
    switch T.Status(k)
        case {"recording_only", "epsych_only"}
            addStyle(tbl, uistyle("BackgroundColor", [1 0.92 0.78]), "row", k);
        case "ambiguous"
            addStyle(tbl, uistyle("BackgroundColor", [1 0.85 0.85]), "row", k);
        case "stitched"
            addStyle(tbl, uistyle("BackgroundColor", [0.86 0.92 1]), "row", k);
    end
    switch obj.CopyStatus(k)
        case {"copied", "already_present"}
            addStyle(tbl, uistyle("FontColor", [0.1 0.5 0.1], "FontWeight", "bold"), "cell", [k resultCol]);
        case {"failed", "canceled"}
            addStyle(tbl, uistyle("FontColor", [0.75 0.1 0.1], "FontWeight", "bold"), "cell", [k resultCol]);
        case "copying"
            if startsWith(D.Result(k), "waiting")
                addStyle(tbl, uistyle("FontColor", [0.45 0.45 0.45]), "cell", [k resultCol]);
            else
                addStyle(tbl, uistyle("FontColor", [0.15 0.45 0.80], "FontWeight", "bold"), "cell", [k resultCol]);
            end
    end
end

if n == 0
    if isempty(obj.CopySessions)
        obj.CopySummaryLabel.Text = "Enter the subjects (blank: every subject) and dates, then Find sessions.";
    else
        obj.CopySummaryLabel.Text = "No sessions found for these days.";
    end
else
    counts = arrayfun(@(s) nnz(T.Status == s), ["paired", "stitched", "recording_only", "epsych_only", "ambiguous"]);
    txt = sprintf("%d paired, %d stitched, %d recording only, %d ePsych only, %d ambiguous; %d ticked.", ...
        counts, nnz(obj.CopyTicked));
    nSubj = numel(unique(T.Subject));
    if nSubj > 1
        txt = sprintf("%d subjects: %s", nSubj, txt);
    end
    obj.CopySummaryLabel.Text = txt;
end
end


function result = liveResults(obj, n)
%liveResults  The Result column while a background copy is in flight.
%   copySessions marks every row of the batch "copying" when it starts, which
%   says nothing about where the engine is. The row it is inside carries its
%   percentage and the rows behind it in the batch are waiting their turn;
%   rows it has passed keep "copying" until the batch is verified and they
%   become copied or failed.
result = obj.CopyStatus(:);
if obj.CopyLivePos < 1; return; end
word = ternary(obj.CopyLivePhase == "verifying", "verifying", "copying");
for k = 1:min(n, numel(result))
    if result(k) ~= "copying"; continue; end
    pos = find(obj.CopyRows == k, 1);
    if isempty(pos); continue; end
    if pos == obj.CopyLivePos
        result(k) = sprintf("%s %.0f%%", word, 100 * obj.CopyLiveFrac);
    elseif pos > obj.CopyLivePos
        result(k) = "waiting";
    end
end
end


function v = ternary(c, a, b)
if c; v = a; else; v = b; end
end


function T = findCopySessionsEmpty()
T = table(strings(0, 1), strings(0, 1), NaT(0, 1), strings(0, 1), NaT(0, 1), duration.empty(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), duration.empty(0, 1), strings(0, 1), zeros(0, 1), cell(0, 1), strings(0, 1), ...
    'VariableNames', {'Subject', 'RecordingDir', 'RecordingTime', 'EpsychFile', 'EpsychTime', 'DeltaT', 'Status', ...
    'DestDir', 'Note', 'RecordingDuration', 'Reader', 'EpsychTrials', 'StitchFiles', 'ImpedanceFile'});
end


function s = readerText(kind)
%readerText  The recording format in words, from the reader's kind.
s = strings(size(kind));
s(kind == "intan") = "Intan";
s(kind == "openephys") = "Open Ephys";
s(kind == "binary") = "Binary";
other = kind ~= "" & s == "";
s(other) = kind(other);
end


function s = leafName(p)
s = strings(size(p));
for k = 1:numel(p)
    if p(k) == ""; continue; end
    [~, n, x] = fileparts(p(k));
    s(k) = n + x;
end
end


function s = dayText(t)
s = strings(size(t));
ok = ~isnat(t);
s(ok) = string(t(ok), 'yyyy-MM-dd');
end


function s = timeText(t)
s = strings(size(t));
ok = ~isnat(t);
s(ok) = string(t(ok), 'yy-MM-dd HH:mm:ss');
end


function s = durationText(d)
s = strings(size(d));
ok = ~isnan(d);
s(ok) = string(d(ok), 'hh:mm:ss');
end


function s = trialsText(n)
s = strings(size(n));
ok = ~isnan(n);
s(ok) = string(n(ok));
end


function s = deltaText(d)
s = strings(size(d));
ok = ~isnan(d);
s(ok) = string(d(ok), 'mm:ss');
end
