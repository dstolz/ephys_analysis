function S = recordingStitch(folder)
%recordingStitch  The recordings a stitched dataset's folder joins, from its recording-stitch.json.
%   S = recordingStitch(FOLDER) reads FOLDER/recording-stitch.json
%   (EphysReader.StitchFile), the file stitchRecordings writes to make
%   several recordings one dataset, and returns
%     file        the JSON file
%     folder      FOLDER
%     name, created   the stitched dataset's name; when it was stitched
%     parts       struct array, one element per recording, in time order:
%                   name            the recording's folder name
%                   folder          its folder now (found from FOLDER, so the
%                                   project can be moved as a whole)
%                   relative        that folder as the JSON has it ("../<name>")
%                   start           when it started (datetime)
%                   duration_s, num_samples
%                   gap_before_s    seconds between the end of the recording
%                                   before it and its start (NaN: the first)
%                   files           its files, in recording order (names)
%                   behavior_file   its ePsych file ("" = none)
%     files       every file, in order, relative to FOLDER ("../<name>/<file>")
%     part        the recording (index into parts) of each of those files
%     behavior    struct: file (the stitched dataset's ePsych file, "" = none),
%                 sources (the files it was joined from) and recording_parts
%                 (the recording each of those sessions belongs to; [] when
%                 that is not known)
%   S is [] when FOLDER has no such file. A file that is there but cannot be
%   used raises recordingStitch:Invalid, which says why.
%
%   Example
%     S = recordingStitch("D:\Data\SUBJ-ID-1_261220_143732_stitched");
%     struct2table(S.parts)
%
%   See also stitchRecordings, unstitchRecordings, IntanReader.

arguments
    folder (1,1) string
end

S = [];
file = string(fullfile(folder, EphysReader.StitchFile));
if ~isfile(file); return; end
m = readJsonFile(file, ErrorOnFail=false);
if ~isstruct(m) || ~isscalar(m)
    invalid(file, "it is not valid JSON");
end
if ~isfield(m, 'schema') || string(m.schema) ~= EphysReader.StitchSchema
    invalid(file, "its schema is not """ + EphysReader.StitchSchema + """");
end
need = {'name', 'folder', 'start', 'duration_s', 'num_samples', 'gap_before_s', 'files', 'behavior_file'};
if ~isfield(m, 'parts') || ~isstruct(m.parts) || numel(m.parts) < 2 || ~all(isfield(m.parts, need))
    invalid(file, "it does not list two or more recordings with their " + strjoin(string(need), ", "));
end

n = numel(m.parts);
parts = struct('name', cell(1, n), 'folder', "", 'relative', "", 'start', NaT, 'duration_s', NaN, ...
    'num_samples', NaN, 'gap_before_s', NaN, 'files', strings(1, 0), 'behavior_file', "");
files = strings(1, 0);
part = zeros(1, 0);
for k = 1:n
    p = m.parts(k);
    f = reshape(string(p.files), 1, []);
    if isempty(f) || any(f == "")
        invalid(file, sprintf("recording %d lists no files", k));
    end
    parts(k).name = string(p.name);
    parts(k).relative = string(p.folder);
    parts(k).folder = EphysReader.resolveDots(fullfile(folder, parts(k).relative));
    try
        parts(k).start = datetime(string(p.start), 'InputFormat', 'yyyy-MM-dd HH:mm:ss');
    catch
        invalid(file, sprintf("the start of recording %d is not a time", k));
    end
    parts(k).duration_s = number(p.duration_s);
    parts(k).num_samples = number(p.num_samples);
    parts(k).gap_before_s = number(p.gap_before_s);
    parts(k).files = f;
    parts(k).behavior_file = text(p.behavior_file);
    files = [files, parts(k).relative + "/" + f]; %#ok<AGROW>
    part = [part, repmat(k, 1, numel(f))]; %#ok<AGROW>
end
if numel(unique(files)) < numel(files)
    invalid(file, "it lists a file twice");
end

b = struct('file', "", 'sources', strings(1, 0), 'recording_parts', zeros(1, 0));
if isfield(m, 'behavior') && isstruct(m.behavior) && isscalar(m.behavior)
    if isfield(m.behavior, 'file'); b.file = text(m.behavior.file); end
    if isfield(m.behavior, 'sources') && ~isempty(m.behavior.sources)
        b.sources = reshape(string(m.behavior.sources), 1, []);
    end
    if isfield(m.behavior, 'recording_parts') && isnumeric(m.behavior.recording_parts)
        b.recording_parts = reshape(double(m.behavior.recording_parts), 1, []);
    end
    if any(~ismember(b.recording_parts, 1:n))
        invalid(file, "its ePsych sessions belong to recordings it does not list");
    end
end

S = struct('file', file, 'folder', folder, 'name', "", 'created', "", 'parts', parts, ...
    'files', files, 'part', part, 'behavior', b);
if isfield(m, 'name'); S.name = text(m.name); end
if isfield(m, 'created'); S.created = text(m.created); end
end


function x = number(x)
%number  A JSON number, NaN for null.
if isempty(x); x = NaN; end
x = double(x);
end


function s = text(s)
%text  A JSON string, "" for null.
s = string(s);
if isempty(s) || ismissing(s(1)); s = ""; end
s = s(1);
end


function invalid(file, why)
error('recordingStitch:Invalid', '%s cannot be used: %s.', file, why);
end
