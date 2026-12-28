function S = stitchRecordings(datasets, opts)
%stitchRecordings  Make several recordings of one session a single dataset.
%   S = stitchRecordings(DATASETS) joins two or more recordings that were
%   split, for example because the acquisition stopped early and both the
%   recording and Epsych2 were started again. DATASETS are EphysDataset
%   objects or recording folders, in any order: they are joined in time order.
%   The next scan (EphysProject) lists the stitched dataset in place of its
%   recordings, and every step reads it as one recording.
%
%   It is never done on its own: only this function, or Stitch... on the
%   pipeline app's Project tab, stitches recordings.
%
%   What it writes
%     A folder <first recording>_stitched next to the first recording, with
%       recording-stitch.json   the recordings, their files, start times and
%                               the gap before each (see recordingStitch)
%       <first ePsych file>_stitched.mat   their ePsych sessions, joined
%                               (stitchEpsychSessions)
%       <Name>_manifest.json    the dataset's manifest, with a "stitch" block
%     The recordings are not copied, moved or changed: the stitched dataset
%     reads them where they are, so keep the folders. unstitchRecordings
%     undoes it.
%
%   Time
%     The rows run on from one recording to the next, as they do between the
%     files of one recording: the time between the recordings is not in the
%     signals or the event times. It is in the dataset's Gaps and Stitch, and
%     in the manifest. A digital line that is high at the end of one
%     recording and the start of the next gives two events, and trials are
%     paired within each recording (EphysDataset.pairTrials).
%
%   ePsych files
%     Each recording's own (BehaviorFile, else the one session file in its
%     folder). Two or more are joined; one is used as it is.
%
%   Carried over from the recordings: the probe (when they agree), the
%   excluded channels, the tags and the variables that do not disagree.
%   Marks made on one recording's own time or models (manual artifact
%   periods, ICA choices, bad channels, references) are not.
%
%   Options
%     DryRun   true: check everything and return S, write nothing (default false)
%     Parent   folder to make the stitched folder in (default: the one that
%              holds the first recording's folder)
%
%   S is a struct:
%     name, folder   the stitched dataset
%     parts          struct array, in time order: name, folder, start,
%                    duration_s, num_samples, gap_before_s, files, behavior_file
%     behavior       struct: file, sources, recording_parts
%     warnings       string list: what to know before going on
%     reused         true when an undone stitch of the same recordings is
%                    taken up again, with its manifest and outputs
%     written        true once it is written
%
%   Errors (stitchRecordings:<id>)
%     TooFew           fewer than two different recordings
%     Format           a recording is not Intan *.rhd files. The recordings of
%                      an Open Ephys session are joined by the Source settings
%     AlreadyStitched  a recording is itself a stitched dataset, or the same
%                      recordings are stitched already
%     Subject          the recordings' names give different subjects
%     SampleRate       their sample rates differ
%     Channels         they share no amplifier channel
%     NoStartTime      the start of one is not known
%     Overlap          one starts before the one before it ended
%     NoData           a recording holds no samples
%     BehaviorFile     an associated ePsych file is not there
%     Disk             the recordings are on different disks
%   and those of stitchEpsychSessions.
%
%   Example
%     P = EphysProject("D:\Data");
%     i = P.findByKey(["SUBJ-ID-1_261220_143732" "SUBJ-ID-1_261220_144533"]);
%     S = stitchRecordings(P.Datasets(i), DryRun=true);   % look first
%     disp(S.warnings.')
%     stitchRecordings(P.Datasets(i));
%     P.discover(); P.refresh();
%
%   See also unstitchRecordings, recordingStitch, stitchEpsychSessions,
%   EphysProject, EphysDataset.pairTrials.

arguments
    datasets (1,:)
    opts.DryRun (1,1) logical = false
    opts.Parent (1,1) string = ""
end

ds = asDatasets(datasets);
[ds, parts, warn] = checkRecordings(ds);
[b, parts, warn] = planBehavior(ds, parts, warn);
if opts.Parent == ""; opts.Parent = string(fileparts(char(noSlash(ds(1).Folder)))); end
for k = 1:numel(ds)
    if ~strcmpi(diskOf(ds(k).Folder), diskOf(opts.Parent))
        fail("Disk", "%s is on another disk than %s. Put the recordings under one project folder.", ds(k).Folder, opts.Parent);
    end
end
[folder, reused] = chooseFolder(opts.Parent, ds(1).Name, parts);
[~, leaf, ext] = fileparts(char(folder));
name = string([leaf ext]);
[carry, warn] = planCarry(ds, warn);

S = struct('name', name, 'folder', folder, 'parts', parts, 'behavior', b, ...
    'warnings', warn, 'reused', reused, 'written', false);
if numel(b.sources) > 1
    [~, stem] = fileparts(b.sources(1));
    S.behavior.file = string(fullfile(folder, stem + "_stitched.mat"));
end
if opts.DryRun; return; end

% --- write; a failure takes back what was written, so nothing is half stitched
made = ~isfolder(folder);
if made
    [ok, msg] = mkdir(folder);
    if ~ok; fail("CannotWrite", "%s could not be made: %s", folder, msg); end
end
jsonFile = fullfile(folder, EphysReader.StitchFile);
try
    if numel(b.sources) > 1
        stitchEpsychSessions(b.sources, OutFile=S.behavior.file);
    end
    writeJsonFile(jsonFile, jsonStruct(S));
    d = EphysDataset(folder, ReaderOptions=ds(1).ReaderOptions);
    if isempty(d.Reader); fail("CannotRead", "The stitched recording in %s could not be read.", folder); end
    if reused; d.applyManifest(); else; applyCarry(d, carry); end
    if d.BehaviorFile == ""; d.BehaviorFile = S.behavior.file; end
    if ~d.writeManifest(); fail("CannotWrite", "The manifest of %s could not be written.", folder); end
catch ME
    if made
        rmdir(folder, 's');           % holds only what was written above
    elseif isfile(jsonFile)
        delete(jsonFile);
    end
    rethrow(ME);
end
undone = fullfile(folder, EphysReader.StitchUndoneFile);
if isfile(undone); delete(undone); end
S.written = true;
end


function ds = asDatasets(x)
%asDatasets  The different recordings of X (EphysDataset objects or folders), their headers read.
if isa(x, 'EphysDataset')
    ds = reshape(x, 1, []);
else
    try
        f = reshape(string(x), 1, []);
    catch
        fail("TooFew", "Give the recordings as EphysDataset objects or folders.");
    end
    ds = EphysDataset.empty(1, 0);
    for k = 1:numel(f)
        ds(end + 1) = EphysDataset(f(k)); %#ok<AGROW>
        ds(end).associateFolderBehavior();
    end
end
if ~isempty(ds)
    [~, ix] = unique(EphysDataset.pathKey([ds.Folder]), 'stable');
    ds = ds(ix);
end
if numel(ds) < 2
    fail("TooFew", "Stitching needs at least two different recordings (got %d).", numel(ds));
end
end


function [ds, parts, warn] = checkRecordings(ds)
%checkRecordings  Refuse what cannot be one recording; else the recordings in time order.
warn = strings(1, 0);
for d = ds
    if isfile(fullfile(d.Folder, EphysReader.StitchFile))
        fail("AlreadyStitched", "%s is itself a stitched dataset. Unstitch it, then stitch all of its recordings together.", d.Name);
    end
    if ~d.hasRecording() || d.Reader.Kind ~= "intan" || d.RecordingFormat ~= "traditional"
        more = "";
        if d.hasRecording() && d.Reader.Kind == "openephys"
            more = " The recordings of one Open Ephys session are joined by the Open Ephys recordings setting (""concatenate"").";
        end
        fail("Format", "%s is not a recording of Intan *.rhd files with the data in them, the only kind that can be stitched.%s", d.Name, more);
    end
    if isnan(d.Fs) || isempty(d.PerFile); d.refreshMetadata(); end
    if ~(d.NumSamples > 0); fail("NoData", "%s holds no samples.", d.Name); end
    if isnat(d.AcqDate); fail("NoStartTime", "The start time of %s is not known.", d.Name); end
end

subject = strings(1, 0);
for d = ds
    id = EphysDataset.nameIdentity(d.Name, d.NamePattern);
    if id.ok; subject(end + 1) = id.subject; end %#ok<AGROW>
end
if numel(unique(subject)) > 1
    fail("Subject", "The recordings belong to different subjects: %s.", strjoin(unique(subject), ", "));
end
if numel(unique([ds.Fs])) > 1
    fail("SampleRate", "The recordings have different sample rates (%s Hz).", strjoin(string([ds.Fs]), ", "));
end

[~, ix] = sort([ds.AcqDate]);
ds = ds(ix);
n = numel(ds);
parts = struct('name', cell(1, n), 'folder', "", 'start', NaT, 'duration_s', NaN, 'num_samples', NaN, ...
    'gap_before_s', NaN, 'files', strings(1, 0), 'behavior_file', "");
for k = 1:n
    d = ds(k);
    parts(k).name = d.Name;
    parts(k).folder = d.Folder;
    parts(k).start = d.AcqDate;
    parts(k).num_samples = d.NumSamples;
    parts(k).duration_s = (d.NumSamples + sum([d.Gaps.samples])) / d.Fs;   % by the clock: a pause inside counts
    parts(k).files = d.Files;
    if k == 1; continue; end
    gap = seconds(d.AcqDate - ds(k-1).AcqDate) - parts(k-1).duration_s;
    if gap < -2   % the names give the start to the second
        fail("Overlap", "%s starts %.0f s before %s ended.", d.Name, -gap, ds(k-1).Name);
    end
    parts(k).gap_before_s = round(max(gap, 0), 3);
    if gap > 3600
        warn(end + 1) = sprintf("%s starts %.1f h after %s ended: are they one session?", d.Name, gap / 3600, ds(k-1).Name); %#ok<AGROW>
    end
end

% the amplifier channels every recording holds, as IntanReader keeps them
shared = ds(1).NativeNames;
every = shared;
for d = ds(2:end)
    shared = shared(ismember(shared, d.NativeNames));
    every = [every, d.NativeNames(~ismember(d.NativeNames, every))]; %#ok<AGROW>
end
if isempty(shared); fail("Channels", "The recordings share no amplifier channel."); end
lost = every(~ismember(every, shared));
if ~isempty(lost)
    warn(end + 1) = sprintf("%d channel(s) are not in every recording and are left out of the stitched dataset: %s. " + ...
        "Check that the probe still fits.", numel(lost), strjoin(lost, ", "));
end
for d = ds(2:end)
    if ~isequal(sort(d.DigInNativeNames), sort(ds(1).DigInNativeNames))
        warn(end + 1) = sprintf("The digital lines of %s are not those of %s: only the first recording's lines are read.", d.Name, ds(1).Name); %#ok<AGROW>
    end
end
end


function [b, parts, warn] = planBehavior(ds, parts, warn)
%planBehavior  The recordings' ePsych files, and the recording each session belongs to.
n = numel(ds);
file = strings(1, n);
for k = 1:n
    file(k) = ds(k).BehaviorFile;
    if file(k) ~= "" && ~isfile(file(k))
        fail("BehaviorFile", "The ePsych file of %s is not there: %s.", ds(k).Name, file(k));
    end
    parts(k).behavior_file = file(k);
end
key = EphysDataset.pathKey(file);
b = struct('file', "", 'sources', strings(1, 0), 'recording_parts', zeros(1, 0));
[~, first] = unique(key, 'stable');
first = first(file(first) ~= "");
b.sources = file(first);
if isempty(first)
    warn(end + 1) = "None of the recordings has an ePsych file: the stitched dataset has none either.";
    return
end
owner = arrayfun(@(i) sum(key == key(i)), first) == 1;   % the file of one recording only
if isscalar(first)
    b.file = b.sources;
    Info = sessionInfo(b.file);
    if isstruct(Info) && isfield(Info, 'Stitch') && isfield(Info.Stitch, 'Parts') && numel(Info.Stitch.Parts) == n
        b.recording_parts = 1:n;    % joined before (the Copy tab), one session for each recording
    elseif owner && ~(isstruct(Info) && isfield(Info, 'Stitch'))
        b.recording_parts = reshape(first, 1, []);
    end
else
    [~, Info] = stitchEpsychSessions(b.sources);   % its checks; nothing is written
    from = string({Info.Stitch.Parts.File});
    [~, at] = ismember(EphysDataset.pathKey(from), key);
    b.sources = from;                              % in time order, as they are joined
    if all(owner)
        b.recording_parts = reshape(at, 1, []);
        if ~issorted(at)
            warn(end + 1) = "The ePsych sessions are not in the order of their recordings: check which file belongs to which.";
        end
    end
end
none = [ds(file == "").Name];
if ~isempty(none) && numel(b.recording_parts) < n
    warn(end + 1) = "No ePsych file for " + strjoin(none, ", ") + ": trials run during it stay unpaired.";
end
end


function Info = sessionInfo(file)
%sessionInfo  The Info variable of an Epsych2 session file ([] when it cannot be read).
Info = [];
try
    L = load(file, 'Info');
    Info = L.Info;
catch
end
end


function [folder, reused] = chooseFolder(parent, first, parts)
%chooseFolder  <first>_stitched in PARENT, or the next free number; an undone stitch of the same recordings is taken up again.
reused = false;
for k = 1:1000
    folder = string(fullfile(parent, first + "_stitched"));
    if k > 1; folder = folder + k; end
    if ~isfolder(folder); return; end
    if isfile(fullfile(folder, EphysReader.StitchFile))
        if sameRecordings(folder, fullfile(folder, EphysReader.StitchFile), parts)
            fail("AlreadyStitched", "These recordings are stitched already, in %s. Press Scan to list it.", folder);
        end
    elseif sameRecordings(folder, fullfile(folder, EphysReader.StitchUndoneFile), parts)
        reused = true;
        return
    end
end
fail("CannotWrite", "No free folder name for %s_stitched in %s.", first, parent);
end


function tf = sameRecordings(folder, file, parts)
%sameRecordings  Whether the stitch file FILE of FOLDER lists the files of PARTS, in the same order.
tf = false;
m = readJsonFile(file, ErrorOnFail=false);
if ~isstruct(m) || ~isfield(m, 'parts') || ~isstruct(m.parts) || numel(m.parts) ~= numel(parts) ...
        || ~all(isfield(m.parts, {'folder', 'files'}))
    return
end
for k = 1:numel(parts)
    was = EphysReader.resolveDots(fullfile(folder, string(m.parts(k).folder)));
    if EphysDataset.pathKey(was) ~= EphysDataset.pathKey(parts(k).folder) ...
            || ~isequal(reshape(string(m.parts(k).files), 1, []), parts(k).files)
        return
    end
end
tf = true;
end


function [c, warn] = planCarry(ds, warn)
%planCarry  What the stitched dataset takes over from its recordings, and what it cannot.
c = struct('ProbeFile', "", 'Excluded', strings(1, 0), 'Tags', {{}}, 'Variables', struct());
probes = unique([ds.ProbeFile]);
probes = probes(probes ~= "");
if isscalar(probes)
    c.ProbeFile = probes;
elseif numel(probes) > 1
    warn(end + 1) = "The recordings have different probes: assign one to the stitched dataset.";
end
clash = strings(1, 0);
left = strings(1, 0);
for d = ds
    ch = d.ExcludeChannels(d.ExcludeChannels <= numel(d.NativeNames));
    c.Excluded = union(c.Excluded, d.NativeNames(ch));
    t = TagSet.union(c.Tags, d.Tags);
    if TagSet.checkCount(t)
        c.Tags = t;
    else
        warn(end + 1) = "The recordings have too many tags together: those of " + d.Name + " are left out."; %#ok<AGROW>
    end
    for f = string(fieldnames(d.Variables)).'
        if isfield(c.Variables, f) && ~isequaln(c.Variables.(f), d.Variables.(f))
            clash(end + 1) = f; %#ok<AGROW>
        end
        c.Variables.(f) = d.Variables.(f);
    end
    if ~isempty(d.ManualArtifacts) || ~isempty(d.ArtifactAdjustments); left(end + 1) = "manual artifact periods"; end %#ok<AGROW>
    if ~isempty(d.ICARemove) || d.ICARemoveSource ~= ""; left(end + 1) = "ICA components"; end %#ok<AGROW>
    if d.BadChannelsSource == "manual"; left(end + 1) = "bad channels set by hand"; end %#ok<AGROW>
    if d.ReferenceExcludeSource == "manual" || ~isempty(d.LocalReferenceMap); left(end + 1) = "reference channels"; end %#ok<AGROW>
end
clash = unique(clash);
if ~isempty(clash)
    c.Variables = rmfield(c.Variables, clash);
    warn(end + 1) = "Variables with different values in the recordings are left out: " + strjoin(clash, ", ") + ".";
end
left = unique(left);
if ~isempty(left)
    warn(end + 1) = "Set again on the stitched dataset: " + strjoin(left, ", ") + ".";
end
end


function applyCarry(d, c)
%applyCarry  Give the new dataset D what planCarry collected.
d.ProbeFile = c.ProbeFile;
d.ExcludeChannels = find(ismember(d.NativeNames, c.Excluded));
d.Tags = c.Tags;
if ~isempty(fieldnames(c.Variables)); d.setVariables(c.Variables); end
end


function m = jsonStruct(S)
%jsonStruct  S as recording-stitch.json holds it (recordingStitch reads it).
n = numel(S.parts);
p = cell(1, n);
for k = 1:n
    q = S.parts(k);
    p{k} = struct('name', q.name, 'folder', relativeFolder(S.folder, q.folder), ...
        'start', string(q.start, "yyyy-MM-dd HH:mm:ss"), 'duration_s', q.duration_s, ...
        'num_samples', q.num_samples, 'gap_before_s', q.gap_before_s, ...
        'files', {cellstr(q.files)}, 'behavior_file', q.behavior_file);
end
file = S.behavior.file;
if numel(S.behavior.sources) > 1   % the joined file is in the folder itself
    [~, a, e] = fileparts(file);
    file = a + e;
end
m = struct('schema', EphysReader.StitchSchema, 'tool', "stitchRecordings", ...
    'created', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), 'name', S.name, ...
    'parts', {p}, ...
    'behavior', struct('file', file, 'sources', {cellstr(S.behavior.sources)}, ...
        'recording_parts', {num2cell(S.behavior.recording_parts)}));
end


function r = relativeFolder(from, to)
%relativeFolder  The folder TO as seen from the folder FROM, with "/" and "..".
a = split(EphysProject.normalizeKey(EphysReader.resolveDots(from)), "/");
b = split(EphysProject.normalizeKey(EphysReader.resolveDots(to)), "/");
n = 0;
while n < min(numel(a), numel(b)) && (a(n+1) == b(n+1) || (ispc && strcmpi(a(n+1), b(n+1))))
    n = n + 1;
end
r = strjoin([repmat("..", numel(a) - n, 1); b(n+1:end)], "/");
end


function d = diskOf(p)
%diskOf  The drive ("C:") or share ("//server/share") of the path P; "" on other systems.
p = EphysProject.normalizeKey(p);
d = string(regexp(p, '^([A-Za-z]:|//[^/]+/[^/]+)', 'match', 'once'));
if ismissing(d); d = ""; end
end


function p = noSlash(p)
p = regexprep(string(p), '[\\/]+$', '');
end


function fail(id, msg, varargin)
error(char("stitchRecordings:" + id), char(msg), varargin{:});
end
