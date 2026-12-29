function [T, skipped] = findCopySessions(subjects, dateSpec, opts)
%findCopySessions  Pair ePsych behavior files with recordings on the source by name.
%   T = findCopySessions(subjects, dateSpec) lists the subjects' sessions on
%   the source tree for a day (or a range of days) and pairs each recording
%   folder (Intan RHX, Open Ephys GUI, TDT Synapse block or any other format a
%   registered EphysReader reads) with its ePsych behavior file from the
%   times in their names.
%   Nothing is written to either tree; of the files, only headers are read:
%   those of every recording taking part in the pairing (for
%   MinRecordingDuration and the RecordingDuration column) and the ePsych
%   files of the listed sessions (for the EpsychTrials column).
%
%   subjects
%     "SUBJ-ID-1255"          one subject, by its exact ID
%     "SUBJ-ID-12*"           every subject whose folder name matches the
%                             pattern, whole and case sensitive: * stands for
%                             any run of characters, ? for any one character
%     "" or "*"               every subject
%   or several of these, as a string list or one string separated by spaces,
%   commas or semicolons. A pattern is matched against the names of the
%   folders directly under EpsychRoot and RecordingRoots, so a subject with
%   a folder under any one of them is found. Each subject is paired on its
%   own: one subject's ePsych files never pair with another's recordings.
%
%   Names are matched whole, and the subject ID must match exactly
%   (SUBJ-ID-125 never matches SUBJ-ID-1255_...):
%     ePsych      <EpsychRoot>/<SUBJ>/<file>.mat                       (file)
%     recording   <RecordingRoot>/<SUBJ>/<name>                        (folder)
%   An ePsych file named <SUBJ>_<yyMMdd>T<HHmmss>.mat starts at that time.
%   Any other .mat is read (epsychSessionMeta): it is taken when it is an
%   Epsych2 session (Data + Info) of SUBJ, or of no named subject, with a
%   start time (Info.StartTime). ePsych itself names its files by the day
%   only (<SUBJ>_01-Jan-2026_4Hr.mat), so their time is the file's. A file
%   last written before the days asked for (less MaxLeadTime + MaxLagTime)
%   is not read: it started before them. When EpsychRoot has no folder for
%   SUBJ, the files named <SUBJ>_*.mat directly in EpsychRoot are used.
%   where <name> matches NamePattern (the project's, when given) or one of
%   NamePatterns with SubjectID = SUBJ (see parseNameTokens): by default
%   Intan's <SUBJ>_<yyMMdd>_<HHmmss>, the Open
%   Ephys GUI's <SUBJ>_<yyyy-MM-dd>_<HH-mm-ss>[<appended text>] and a TDT
%   Synapse block's <SUBJ>-<yyMMdd>-<HHmmss> (a tank named by the subject
%   holding its blocks). The Intan impedance files beside the recording
%   folders (<SUBJ>_<yyMMdd>_<HHmmss>_impedance.csv, saved by RHX) go
%   with the recordings (see ImpedanceFile below). Anything else
%   in the subject folders is logged and skipped (never guessed at); it is
%   also returned in SKIPPED.
%
%   Pairing. An ePsych file is a candidate for a recording when its time lies
%   in [RecordingTime - MaxLeadTime, RecordingTime + MaxLagTime] (ePsych
%   usually starts 1-3 min before the recording; the lag allows for clock
%   skew). Candidates are grouped into connected sets; within a set every
%   candidate pair is sorted by |DeltaT| and assigned greedily one-to-one, so
%   a conflict is resolved globally rather than by whichever file comes first.
%   When, at an assignment, the recording or the ePsych file has another
%   unassigned candidate whose |DeltaT| is within AmbiguityMargin, the whole
%   set is marked ambiguous: none of its files are paired, and copySessions
%   copies them only with IncludeAmbiguous=true.
%
%   A recording shorter than MinRecordingDuration (from its headers) takes
%   no part in the pairing: it is never a candidate, so it can neither claim
%   an ePsych file nor make a set ambiguous. It is listed as recording_only
%   with a Note. A recording whose headers cannot be read has no known
%   duration and is paired as usual.
%
%   dateSpec
%     datetime                one day (the time of day is ignored)
%     [datetime datetime]     an inclusive range of days
%     "yyMMdd"                one day, e.g. "260916"
%     ["yyMMdd" "yyMMdd"]     an inclusive range of days
%   A row is listed when its recording or its ePsych time falls on one of those
%   days, so a session that crosses midnight appears under either day.
%   Files up to MaxLeadTime + MaxLagTime outside the range take part in the
%   pairing so that edge sessions pair the same way whatever range is asked.
%
%   Options
%     EpsychRoot       (default "S:/RIG3_Backup_2025/epsych_files/Data")
%     RecordingRoots   string list (default "S:/RIG3_Backup_2025/intan_files/Data"):
%                      roots holding one folder of recording folders per subject
%     NamePatterns     recording folder name patterns (default
%                      [EphysDataset.DefaultNamePattern, OpenEphysReader.DefaultNamePattern,
%                      TDTReader.DefaultNamePattern])
%     NamePattern      the project's name pattern (Project.NamePattern), tried
%                      before NamePatterns, so folders named as the project
%                      names its datasets are found, e.g.
%                      "{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}" for
%                      SUBJ_Psychometric_251231_113438 (default "": none). One
%                      that cannot give a subject and a start time is logged
%                      and left out
%     ReaderOptions    reader options for reading the recordings' headers
%                      (a pipeline config's Acquisition section; default struct())
%     DestRoot         (default "D:/EPHYS") only fills the DestDir column
%     MaxLeadTime      duration, how long ePsych may start before the recording (default minutes(10))
%     MaxLagTime       duration, how long ePsych may start after the recording (default minutes(2))
%     AmbiguityMargin  duration (default seconds(30))
%     MinRecordingDuration  duration, shorter recordings are not paired
%                      (default minutes(2); 0 pairs every recording)
%     LogFcn          function handle taking one string (default: print it)
%     CancelFcn       @() logical, asked before each subject, each subject
%                     folder listing and each header read; true stops the
%                     search (error findCopySessions:Canceled). Default: never
%
%   T has one row per recording folder plus one per ePsych file left
%   unpaired, sorted by subject, then by time:
%     Subject        string
%     RecordingDir   string, full path ("" for an ePsych-only row)
%     RecordingTime  datetime from the folder name (NaT for an ePsych-only row)
%     EpsychFile     string, full path ("" when not paired)
%     EpsychTime     datetime (NaT when not paired)
%     DeltaT         duration EpsychTime - RecordingTime (negative: ePsych started first)
%     Status         "paired" | "recording_only" | "epsych_only" | "ambiguous"
%     DestDir        string, <DestRoot>/<SUBJ>/<recording folder name>; an
%                    unpaired ePsych row uses the ePsych file name without .mat
%     Note           string, why a row is ambiguous (its candidates) or unpaired
%                    (including a recording shorter than MinRecordingDuration)
%     RecordingDuration  duration of the recording from its headers (NaN
%                    without a folder or when they cannot be read)
%     Reader         the reader that reads it: "intan" | "openephys" |
%                    "tdt" | "binary" | "" (none, or no folder)
%     EpsychTrials   double, trials in the ePsych file (epsychSessionMeta;
%                    NaN without a file or when it cannot be read)
%     StitchFiles    cell, strings(0, 1) on every row: stitchCopySessions
%                    merges rows picked by hand into a "stitched" row that
%                    lists its ePsych files here
%     ImpedanceFile  string, the recording's impedance file: of the
%                    *_impedance.csv files beside its folder, the one
%                    measured on its day nearest its start, before or after
%                    it (impedanceFiles); "" when that day has none, and on
%                    an ePsych-only row. copySessions copies it into the
%                    session folder. A file of the days asked for that no
%                    recording takes is logged
%   A header that cannot be read is logged and leaves NaN.
%   For an ambiguous ePsych file the row carries EpsychFile / EpsychTime and
%   no recording folder.
%
%   SKIPPED is a table (Path, Reason) of names that did not parse.
%
%   Errors with findCopySessions:RootNotFound when EpsychRoot or a
%   RecordingRoots folder is not a folder (e.g. the source drive is not
%   mounted), with findCopySessions:BadPattern when one of NamePatterns
%   cannot give a subject and a start time, and with findCopySessions:BadSubject
%   when a subject holds a character a folder name cannot (\ / : " < > |),
%   and with findCopySessions:Canceled once CancelFcn returns true (no
%   rows are returned: a list missing some subjects would look complete).
%   A missing subject folder under an existing root is logged and treated
%   as empty; so is a subject pattern that matches no folder.
%
%   Examples
%     T = findCopySessions("SUBJ-ID-1255", "260916");
%     T = findCopySessions("SUBJ-ID-1255", datetime(2026,9,14) + [0 3], ...
%             MaxLeadTime=minutes(5));
%     T = findCopySessions("SUBJ-ID-12*", "260916");       % SUBJ-ID-120, SUBJ-ID-1255, ...
%     T = findCopySessions("", ["260914" "260916"]);        % every subject
%     R = copySessions(T(T.Status == "paired", :), DryRun=true);
%
%   See also copySessions, pairCopySessions, stitchCopySessions, findEpsychSessions,
%   matchEpsychSession, impedanceFiles.

arguments
    subjects string
    dateSpec {mustBeDateSpec}
    opts.EpsychRoot (1,1) string = "S:/RIG3_Backup_2025/epsych_files/Data"
    opts.RecordingRoots (1,:) string {mustBeNonempty} = "S:/RIG3_Backup_2025/intan_files/Data"
    opts.NamePatterns (1,:) string {mustBeNonempty} = [EphysDataset.DefaultNamePattern, OpenEphysReader.DefaultNamePattern, ...
        TDTReader.DefaultNamePattern]
    opts.NamePattern (1,1) string = ""
    opts.ReaderOptions struct = struct()
    opts.DestRoot (1,1) string = "D:/EPHYS"
    opts.MaxLeadTime (1,1) duration {mustBeNonnegativeDuration} = minutes(10)
    opts.MaxLagTime (1,1) duration {mustBeNonnegativeDuration} = minutes(2)
    opts.AmbiguityMargin (1,1) duration {mustBeNonnegativeDuration} = seconds(30)
    opts.MinRecordingDuration (1,1) duration {mustBeNonnegativeDuration} = minutes(2)
    opts.LogFcn = []
    opts.CancelFcn = []
end

logFcn = opts.LogFcn;
if isempty(logFcn)
    logFcn = @(msg) fprintf('%s\n', msg);
end
spec = subjectSpec(subjects);
[day0, day1] = parseDateSpec(dateSpec);

for r = [opts.EpsychRoot, opts.RecordingRoots]
    if ~isfolder(r)
        error('findCopySessions:RootNotFound', ...
            'Folder not found: %s (is the source drive mounted?)', r);
    end
end
for p = opts.NamePatterns
    id = EphysDataset.nameIdentity("", p);
    if id.reason == "pattern"
        error('findCopySessions:BadPattern', '%s', id.message);
    end
end
opts.NamePatterns = withProjectPattern(strtrim(opts.NamePattern), opts.NamePatterns, logFcn);

ids = resolveSubjects(spec, [opts.EpsychRoot, opts.RecordingRoots], logFcn);
T = emptySessions();
skipped = table(strings(0, 1), strings(0, 1), 'VariableNames', {'Path', 'Reason'});
for subj = ids.'
    stopIfCanceled(opts);
    [Ts, Ss] = subjectSessions(subj, day0, day1, opts, logFcn);
    T = [T; Ts];                   %#ok<AGROW>
    skipped = [skipped; Ss];       %#ok<AGROW>
end
T.DeltaT.Format = 'mm:ss';
T.RecordingDuration.Format = 'hh:mm:ss';

% --- one subject after another, each by time ---------------------------------------
sortTime = T.RecordingTime;
sortTime(isnat(sortTime)) = T.EpsychTime(isnat(sortTime));
[~, order] = sortrows(table(T.Subject, sortTime));
T = T(order, :);

if ~(isscalar(spec) && isscalar(ids) && spec == ids)   % a total, unless one subject was asked for by its ID
    counts = arrayfun(@(s) nnz(T.Status == s), ["paired" "recording_only" "epsych_only" "ambiguous"]);
    logFcn(sprintf("%s: %d subject(s), %s to %s: %d paired, %d recording only, %d ePsych only, %d ambiguous, %d name(s) skipped", ...
        specText(spec), numel(ids), string(day0, 'yyMMdd'), string(day1, 'yyMMdd'), counts, height(skipped)));
end
end


function [T, skipped] = subjectSessions(subjID, day0, day1, opts, logFcn)
%subjectSessions  One subject's rows of T, and the names skipped in its folders.
skipped = table(strings(0, 1), strings(0, 1), 'VariableNames', {'Path', 'Reason'});
    function skip(path, reason)
        skipped(end+1, :) = {string(path), string(reason)};
        logFcn(sprintf("Skipped %s: %s", path, reason));
    end

subj = regexptranslate('escape', char(subjID));
epsychExpr = ['^' subj '_(\d{6})T(\d{6})\.mat$'];

% Files up to MaxLeadTime + MaxLagTime outside the days asked for take part in
% the pairing, so that edge sessions pair the same way whatever range is asked.
pad = opts.MaxLeadTime + opts.MaxLagTime;
lo = day0 - pad; hi = day1 + days(1) + pad;

% --- ePsych files --------------------------------------------------------------
% The time is the name's (<SUBJ>_yyMMddTHHmmss.mat) or, for any other name,
% the session's own start (Info.StartTime): ePsych names its files by the day
% only (<SUBJ>_01-Jan-2026_4Hr.mat). A file last written before the padded
% range cannot have started in it, so it is not read.
eFile = strings(0, 1); eTime = NaT(0, 1); eTrials = zeros(0, 1);
eDir = fullfile(opts.EpsychRoot, subjID);
flat = ~isfolder(eDir);
if flat
    % No subject folder: the subject's files directly under the root, if any
    eDir = char(opts.EpsychRoot);
    D = dir(fullfile(eDir, '*.mat'));
    D = D(~[D.isdir] & startsWith({D.name}, [char(subjID) '_']));
    if isempty(D)
        logFcn(sprintf("No ePsych folder for %s: %s", subjID, fullfile(opts.EpsychRoot, subjID)));
    else
        logFcn(sprintf("No ePsych folder for %s: reading the %d file(s) named %s_*.mat in %s", ...
            subjID, numel(D), subjID, eDir));
    end
else
    D = dir(eDir);
end
for k = 1:numel(D)
    name = D(k).name;
    if any(strcmp(name, {'.', '..'})); continue; end
    path = string(fullfile(eDir, name));   % spelled from the root as given
    tok = regexp(name, epsychExpr, 'tokens', 'once');
    if D(k).isdir
        skip(path, "a folder, not an ePsych .mat file");
    elseif ~isempty(tok)
        t = nameTime(tok);
        if isnat(t)
            skip(path, "the name holds an invalid date or time");
        else
            eFile(end+1, 1) = path; %#ok<AGROW>
            eTime(end+1, 1) = t;    %#ok<AGROW>
            eTrials(end+1, 1) = NaN; %#ok<AGROW>   % read for the listed rows only
        end
    elseif ~endsWith(name, '.mat', 'IgnoreCase', true)
        skip(path, "not an ePsych .mat file");
    elseif datetime(D(k).datenum, 'ConvertFrom', 'datenum') < lo
        continue   % last written before the range: started before it
    else
        stopIfCanceled(opts);
        [t, n, why] = sessionStart(path, subjID);
        if why ~= ""
            skip(path, why);
        else
            eFile(end+1, 1) = path; %#ok<AGROW>
            eTime(end+1, 1) = t;    %#ok<AGROW>
            eTrials(end+1, 1) = n;  %#ok<AGROW>
        end
    end
end

% --- recording folders --------------------------------------------------------------
iDir = strings(0, 1); iTime = NaT(0, 1);
impDirs = strings(0, 1);   % the subject folders holding impedance files
for root = opts.RecordingRoots
    stopIfCanceled(opts);
    nDir = fullfile(root, subjID);
    if ~isfolder(nDir)
        logFcn(sprintf("No recording folder for %s: %s", subjID, nDir));
        continue
    end
    D = dir(nDir);
    isImp = ~[D.isdir] & endsWith({D.name}, '_impedance.csv', 'IgnoreCase', true);
    if any(isImp)
        impDirs(end+1, 1) = string(nDir); %#ok<AGROW>
    end
    for k = 1:numel(D)
        name = D(k).name;
        if any(strcmp(name, {'.', '..'})) || isImp(k); continue; end   % impedance files: paired below
        path = string(fullfile(nDir, name));
        [t, why] = recordingTime(string(name), subjID, opts.NamePatterns);
        if why ~= ""
            skip(path, why);
        elseif ~D(k).isdir
            skip(path, "a file, not a recording folder");
        else
            iDir(end+1, 1) = path; %#ok<AGROW>
            iTime(end+1, 1) = t;   %#ok<AGROW>
        end
    end
end

% --- pair within a padded window so edge sessions pair consistently ------------
keepE = eTime >= lo & eTime < hi;
keepI = iTime >= lo & iTime < hi;
eFile = eFile(keepE); eTime = eTime(keepE); eTrials = eTrials(keepE);
iDir = iDir(keepI); iTime = iTime(keepI);

% --- recording durations: a recording shorter than the minimum is not paired -------
iDur = duration(NaN(numel(iDir), 1), 0, 0, 'Format', 'hh:mm:ss');
iKind = strings(numel(iDir), 1);
for i = 1:numel(iDir)
    stopIfCanceled(opts);
    [iDur(i), iKind(i), msg] = recordingDuration(iDir(i), opts.ReaderOptions);
    if msg ~= ""; logFcn(sprintf("Could not read the headers of %s: %s", iDir(i), msg)); end
end
short = iDur < opts.MinRecordingDuration;   % false for NaN: an unknown duration pairs as usual

[pairOf, ambiguous, note] = pairSessions(iTime, eTime, ~short, opts, iDir, eFile);

% --- build rows ------------------------------------------------------------------
nI = numel(iDir); nE = numel(eFile);
usedE = false(nE, 1);
noDelta = duration(NaN, 0, 0);
rows = cell(0, 11);
for i = 1:nI
    [~, iName, iExt] = fileparts(iDir(i));
    dest = string(fullfile(opts.DestRoot, subjID, iName + iExt));
    if short(i)
        why = sprintf("recording is %s, shorter than the %s minimum; not paired", ...
            string(iDur(i), 'hh:mm:ss'), string(opts.MinRecordingDuration, 'hh:mm:ss'));
        logFcn(sprintf("Not paired: %s (%s)", iDir(i), why));
        rows(end+1, :) = {subjID, iDir(i), iTime(i), "", NaT, noDelta, "recording_only", dest, why, iDur(i), iKind(i)}; %#ok<AGROW>
    elseif ambiguous.recording(i)
        rows(end+1, :) = {subjID, iDir(i), iTime(i), "", NaT, noDelta, "ambiguous", dest, note.recording(i), iDur(i), iKind(i)}; %#ok<AGROW>
    elseif pairOf(i) > 0
        j = pairOf(i);
        usedE(j) = true;
        rows(end+1, :) = {subjID, iDir(i), iTime(i), eFile(j), eTime(j), eTime(j) - iTime(i), "paired", dest, "", iDur(i), iKind(i)}; %#ok<AGROW>
    else
        rows(end+1, :) = {subjID, iDir(i), iTime(i), "", NaT, noDelta, "recording_only", dest, ...
            "no ePsych file within the pairing window", iDur(i), iKind(i)}; %#ok<AGROW>
    end
end
for j = find(~usedE).'
    [~, eName] = fileparts(eFile(j));
    dest = string(fullfile(opts.DestRoot, subjID, eName));
    if ambiguous.epsych(j)
        rows(end+1, :) = {subjID, "", NaT, eFile(j), eTime(j), noDelta, "ambiguous", dest, note.epsych(j), noDelta, ""}; %#ok<AGROW>
    else
        dtShort = eTime(j) - iTime(short);
        if any(dtShort >= -opts.MaxLeadTime & dtShort <= opts.MaxLagTime)
            why = "no recording of at least " + string(opts.MinRecordingDuration, 'hh:mm:ss') + " within the pairing window";
        else
            why = "no recording folder within the pairing window";
        end
        rows(end+1, :) = {subjID, "", NaT, eFile(j), eTime(j), noDelta, "epsych_only", dest, why, noDelta, ""}; %#ok<AGROW>
    end
end

% --- keep rows touching the requested days -----------------------------------------
T = emptySessions();
if ~isempty(rows)
    T = cell2table(rows, 'VariableNames', T.Properties.VariableNames(1:size(rows, 2)));
    inRange = @(t) ~isnat(t) & t >= day0 & t < day1 + days(1);
    T = T(inRange(T.RecordingTime) | inRange(T.EpsychTime), :);
    T.EpsychTrials = NaN(height(T), 1);
    T.StitchFiles = repmat({strings(0, 1)}, height(T), 1);
    T.ImpedanceFile = strings(height(T), 1);
end

% --- each recording's impedance file: the one beside it measured on its day nearest its start ---
parent = strings(height(T), 1);
for k = find(T.RecordingDir ~= "").'
    parent(k) = string(fileparts(T.RecordingDir(k)));
end
for p = impDirs.'
    stopIfCanceled(opts);
    in = find(parent == p);
    if ~isempty(in)
        T.ImpedanceFile(in) = impedanceFiles(p, Near=T.RecordingTime(in));
    end
    [f, t] = impedanceFiles(p);
    for j = find(t >= day0 & t < day1 + days(1) & ~ismember(f, T.ImpedanceFile)).'
        logFcn(sprintf("Impedance file not copied: %s (no recording of %s on its day)", f(j), subjID));
    end
end

% --- trial count, for the listed rows only ------------------------------------------
for k = 1:height(T)
    if T.EpsychFile(k) ~= ""
        known = eTrials(eFile == T.EpsychFile(k));
        if ~isempty(known) && ~isnan(known(1))   % read already, for its start time
            T.EpsychTrials(k) = known(1);
            continue
        end
        stopIfCanceled(opts);
        [T.EpsychTrials(k), msg] = epsychTrials(T.EpsychFile(k));
        if msg ~= ""; logFcn(sprintf("Could not read the ePsych file %s: %s", T.EpsychFile(k), msg)); end
    end
end

counts = arrayfun(@(s) nnz(T.Status == s), ["paired" "recording_only" "epsych_only" "ambiguous"]);
logFcn(sprintf("%s, %s to %s: %d paired, %d recording only, %d ePsych only, %d ambiguous, %d name(s) skipped", ...
    subjID, string(day0, 'yyMMdd'), string(day1, 'yyMMdd'), counts, height(skipped)));
end


function spec = subjectSpec(subjects)
%subjectSpec  The subject IDs and patterns asked for, as a row; "*" (every subject) when none.
spec = split(strjoin(reshape(strtrim(subjects), 1, []), " "), regexpPattern("[,;\s]+")).';
spec = unique(spec(spec ~= ""), 'stable');
if isempty(spec) || any(spec == "*")
    spec = "*";
end
bad = spec(contains(spec, ["\", "/", ":", """", "<", ">", "|"]) | ismember(spec, [".", ".."]));
if ~isempty(bad)
    error('findCopySessions:BadSubject', 'Not a subject ID or pattern: %s', bad(1));
end
end


function patterns = withProjectPattern(project, patterns, logFcn)
%withProjectPattern  PATTERNS with the project's name pattern first (each once);
%   a project pattern that cannot give a subject and a start time is logged
%   and left out, so it never stops the search.
if project == ""
    return
end
id = EphysDataset.nameIdentity("", project);
if id.reason == "pattern"
    logFcn("Recording folders are not matched with the project's name pattern: " + id.message);
    return
end
patterns = unique([project, patterns], 'stable');
end


function stopIfCanceled(opts)
%stopIfCanceled  Error findCopySessions:Canceled once opts.CancelFcn returns true.
if ~isempty(opts.CancelFcn) && opts.CancelFcn()
    error('findCopySessions:Canceled', 'The search for sessions was canceled.');
end
end


function subjects = resolveSubjects(spec, roots, logFcn)
%resolveSubjects  The subjects SPEC names, sorted, each once (a column).
%   An exact ID is taken as it is (a missing folder is logged later, as for
%   any subject); a pattern (* or ?) stands for the subject folders under
%   ROOTS whose names it matches.
isPattern = contains(spec, ["*", "?"]);
subjects = spec(~isPattern).';
if any(isPattern)
    names = subjectFolders(roots);
    for p = spec(isPattern)
        rx = "^" + replace(string(regexptranslate('escape', char(p))), ["\*", "\?"], [".*", "."]) + "$";
        hit = names(~cellfun(@isempty, regexp(cellstr(names), rx, 'once')));
        if isempty(hit)
            logFcn(sprintf("No subject folder matches %s", p));
        else
            logFcn(sprintf("%s matches %d subject(s): %s", p, numel(hit), strjoin(hit, ", ")));
        end
        subjects = [subjects; hit]; %#ok<AGROW>
    end
end
subjects = unique(subjects);
end


function names = subjectFolders(roots)
%subjectFolders  Names of the folders directly under ROOTS: the subjects there (a column).
names = strings(0, 1);
for r = roots
    D = dir(r);
    D = D([D.isdir] & ~ismember({D.name}, {'.', '..'}));
    names = [names; reshape(string({D.name}), [], 1)]; %#ok<AGROW>
end
names = unique(names);
end


function s = specText(spec)
%specText  The subjects asked for, in words.
if isequal(spec, "*")
    s = "Every subject";
else
    s = strjoin(spec, ", ");
end
end


function T = emptySessions()
T = table(strings(0, 1), strings(0, 1), NaT(0, 1), strings(0, 1), NaT(0, 1), duration.empty(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), duration.empty(0, 1), strings(0, 1), zeros(0, 1), cell(0, 1), strings(0, 1), ...
    'VariableNames', {'Subject', 'RecordingDir', 'RecordingTime', 'EpsychFile', 'EpsychTime', 'DeltaT', 'Status', ...
    'DestDir', 'Note', 'RecordingDuration', 'Reader', 'EpsychTrials', 'StitchFiles', 'ImpedanceFile'});
end


function [t, why] = recordingTime(name, subjID, patterns)
%recordingTime  Start time of a recording folder named by one of PATTERNS for
%   SUBJID (the SubjectID token equal to it, exactly); WHY says why not.
t = NaT; why = "";
badTime = false;
for p = patterns
    id = EphysDataset.nameIdentity(name, p);
    if id.ok && id.subject == subjID
        t = id.recordingStart;
        t.Format = 'default';
        return
    end
    if id.reason == "datetime"
        v = parseNameTokens(name, p);
        [~, names] = parseNameTokens("", p);
        badTime = badTime || v(names == "SubjectID") == subjID;
    end
end
if badTime
    why = "the name holds an invalid date or time";
else
    why = "the name does not match " + strjoin(replace(patterns, "{SubjectID}", subjID), " or ");
end
end


function [d, kind, msg] = recordingDuration(folder, options)
%recordingDuration  Duration from the recording's headers, and the reader's kind; NaN and a message on failure.
%   An Open Ephys session is copied whole, so its duration is that of all
%   its recordings whatever the recording mode.
d = duration(NaN, 0, 0); kind = ""; msg = "";
if ~isfield(options, 'OpenEphys'); options.OpenEphys = struct(); end
options.OpenEphys.Recordings = "concatenate";
w = warning('off', 'all');
restore = onCleanup(@() warning(w));
try
    r = EphysReader.forFolder(folder, Options=options);
    if isempty(r)
        msg = "no recording files";
        return
    end
    kind = string(r.Kind);
    r.refreshMetadata();
    d = seconds(r.Duration);
catch ME
    msg = string(ME.message);
end
end


function [t, n, why] = sessionStart(file, subjID)
%sessionStart  Start time and trials of an ePsych session FILE of SUBJID, read
%   from the file (epsychSessionMeta); WHY says why it cannot be used.
t = NaT; n = NaN; why = "";
w = warning('off', 'epsychSessionMeta:BadStartTime');
restore = onCleanup(@() warning(w));
try
    meta = epsychSessionMeta(file);
catch ME
    if ME.identifier == "readEpsychSession:NotEpsych"
        why = "not an ePsych session file (it needs the variables Data and Info)";
    else
        why = "cannot read the file: " + string(ME.message);
    end
    return
end
if meta.subject ~= "" && ~strcmpi(meta.subject, subjID)
    why = "the session is of " + meta.subject + ", not " + subjID;
elseif isnat(meta.startTime)
    why = "neither the name (" + subjID + "_yyMMddTHHmmss.mat) nor the file (Info.StartTime) gives the start time";
else
    t = meta.startTime;
    t.TimeZone = '';   % local clock time, as the recordings' names give
    t.Format = 'default';
    n = meta.nTrials;
end
end


function [n, msg] = epsychTrials(file)
%epsychTrials  Trials in an ePsych session file (Data elements); NaN and a message on failure.
n = NaN; msg = "";
try
    meta = epsychSessionMeta(file);
    n = meta.nTrials;
catch ME
    msg = string(ME.message);
end
end


function [pairOf, ambiguous, note] = pairSessions(iTime, eTime, eligibleI, opts, iDir, eFile)
%pairSessions  One-to-one assignment by |DeltaT| within connected candidate sets.
%   Only the recording folders flagged in eligibleI can be candidates.
nI = numel(iTime); nE = numel(eTime);
pairOf = zeros(nI, 1);
ambiguous = struct('recording', false(nI, 1), 'epsych', false(nE, 1));
note = struct('recording', strings(nI, 1), 'epsych', strings(nE, 1));
if nI == 0 || nE == 0; return; end

% Candidate pairs: ePsych in [I - lead, I + lag].
[I, E] = ndgrid(1:nI, 1:nE);
I = I(:); E = E(:);   % columns even when nI or nE is 1
dt = eTime(E) - iTime(I);
ok = dt >= -opts.MaxLeadTime & dt <= opts.MaxLagTime & eligibleI(I);
C = [I(ok), E(ok)];
absDt = abs(seconds(dt(ok)));
if isempty(C); return; end

% Connected sets (nodes 1..nI are recordings, nI+1..nI+nE are ePsych).
comp = 1:(nI + nE);
    function r = findRoot(x)
        r = x;
        while comp(r) ~= r; r = comp(r); end
        comp(x) = r;
    end
for c = 1:size(C, 1)
    a = findRoot(C(c, 1)); b = findRoot(nI + C(c, 2));
    if a ~= b; comp(max(a, b)) = min(a, b); end
end
root = arrayfun(@findRoot, C(:, 1));

margin = seconds(opts.AmbiguityMargin);
for r = unique(root).'
    inSet = find(root == r);
    [~, order] = sort(absDt(inSet));
    inSet = inSet(order);
    takenI = false(nI, 1); takenE = false(nE, 1);
    tie = false;
    pairs = zeros(0, 2);
    for c = inSet.'
        i = C(c, 1); j = C(c, 2);
        if takenI(i) || takenE(j); continue; end
        rivals = inSet(inSet ~= c & (C(inSet, 1) == i | C(inSet, 2) == j));
        rivals = rivals(~takenI(C(rivals, 1)) & ~takenE(C(rivals, 2)));
        if any(absDt(rivals) - absDt(c) < margin)
            tie = true;
            break
        end
        takenI(i) = true; takenE(j) = true;
        pairs(end+1, :) = [i j]; %#ok<AGROW>
    end
    setI = unique(C(inSet, 1)); setE = unique(C(inSet, 2));
    if tie
        ambiguous.recording(setI) = true;
        ambiguous.epsych(setE) = true;
        for i = setI.'
            cand = C(inSet(C(inSet, 1) == i), 2);
            note.recording(i) = "ambiguous: candidate ePsych files " + candidateList(eFile(cand), eTime(cand) - iTime(i));
        end
        for j = setE.'
            cand = C(inSet(C(inSet, 2) == j), 1);
            note.epsych(j) = "ambiguous: candidate recording folders " + candidateList(iDir(cand), eTime(j) - iTime(cand));
        end
    else
        pairOf(pairs(:, 1)) = pairs(:, 2);
    end
end
end


function s = candidateList(paths, dts)
parts = strings(numel(paths), 1);
for k = 1:numel(paths)
    [~, n, x] = fileparts(paths(k));
    parts(k) = sprintf("%s (%+.0f s)", n + x, seconds(dts(k)));
end
s = strjoin(parts, "; ");
end


function t = nameTime(tok)
%nameTime  datetime from the yyMMdd and HHmmss name tokens (NaT when invalid).
t = NaT;
d = tok{1}; h = tok{2};
v = sscanf([d h], '%2d');   % yy MM dd HH mm ss
if numel(v) ~= 6 || v(2) < 1 || v(2) > 12 || v(3) < 1 || v(4) > 23 || v(5) > 59 || v(6) > 59
    return
end
c = datetime(2000 + v(1), v(2), v(3), v(4), v(5), v(6));
if day(c) ~= v(3)   % e.g. 31 February rolls over
    return
end
t = c;
end


function [day0, day1] = parseDateSpec(spec)
if isdatetime(spec)
    d = dateshift(spec(:), 'start', 'day');
else
    s = string(spec(:));
    d = NaT(numel(s), 1);
    for k = 1:numel(s)
        tok = regexp(s(k), '^(\d{6})$', 'tokens', 'once');
        t = NaT;
        if ~isempty(tok); t = nameTime({char(tok), '000000'}); end
        if isnat(t)
            error('findCopySessions:BadDate', 'Invalid date "%s": expected yyMMdd.', s(k));
        end
        d(k) = t;
    end
end
d.TimeZone = '';
day0 = d(1); day1 = d(end);
if any(isnat([day0 day1]))
    error('findCopySessions:BadDate', 'The date must not be NaT.');
end
if day1 < day0
    error('findCopySessions:BadDate', 'The date range ends (%s) before it starts (%s).', ...
        string(day1, 'yyMMdd'), string(day0, 'yyMMdd'));
end
end


function mustBeDateSpec(x)
ok = (isdatetime(x) && any(numel(x) == [1 2])) ...
    || ((isstring(x) || ischar(x) || iscellstr(x)) && any(numel(string(x)) == [1 2]));
if ~ok
    error('findCopySessions:BadDate', ...
        'dateSpec must be a datetime, two datetimes, a "yyMMdd" string or two of them.');
end
end


function mustBeNonnegativeDuration(x)
if x < 0
    error('findCopySessions:BadOption', 'Durations must not be negative.');
end
end
