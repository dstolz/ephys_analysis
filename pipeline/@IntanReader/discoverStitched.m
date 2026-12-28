function discoverStitched(obj)
%discoverStitched  The files of a stitched dataset: those of the recordings its recording-stitch.json lists.
%   Fills Files (relative to Folder, "../<recording>/<file>", in the order of
%   the JSON file, never sorted again: every recording's clock starts at 0),
%   NumFiles, AcqDate (the first recording's start) and Stitch, and keeps
%   each file's size, time and recording for the reads.
%
%   A file that is not there is refused (IntanReader:StitchedFileMissing):
%   rows cannot be left out without moving every later time. A recording
%   that holds *.rhd files the JSON file does not list warns
%   (IntanReader:StitchedFilesNew); they are not read.
%
%   See also recordingStitch, stitchRecordings, IntanReader.refreshMetadata.

J = recordingStitch(obj.Folder);
listing = cell(1, numel(J.parts));
for k = 1:numel(J.parts)
    p = J.parts(k);
    D = dir(fullfile(p.folder, '*.rhd'));      % one listing per recording, not one look-up per file
    names = string({D.name});
    [in, at] = ismember(lower(p.files), lower(names));
    if ~all(in)
        error('IntanReader:StitchedFileMissing', ...
            ['%d of the %d file(s) of the stitched recording %s are not in %s (first: %s). ' ...
             'Put them back, or unstitch the dataset.'], nnz(~in), numel(in), p.name, p.folder, p.files(find(~in, 1)));
    end
    if numel(names) > numel(in)
        warning('IntanReader:StitchedFilesNew', ...
            ['%s holds %d *.rhd file(s) that were not there when it was stitched; they are not read. ' ...
             'To include them, unstitch the dataset and stitch it again.'], p.folder, numel(names) - numel(in));
    end
    D = D(at);
    rel = cellstr(p.relative + "/" + p.files);
    [D.name] = rel{:};                         % as Files has them: what rhdHeader looks up
    listing{k} = D(:);
end
obj.pListing = vertcat(listing{:});
obj.pPart = J.part;
obj.Files = J.files;
obj.NumFiles = numel(J.files);

P = struct('name', {J.parts.name}, 'folder', {J.parts.relative}, 'start', {J.parts.start}, ...
    'first_row', NaN, 'num_samples', {J.parts.num_samples}, 'duration_s', {J.parts.duration_s}, ...
    'gap_before_s', {J.parts.gap_before_s}, ...
    'num_files', num2cell(arrayfun(@(p) numel(p.files), J.parts)), 'behavior_file', {J.parts.behavior_file});
obj.Stitch = struct('file', EphysReader.StitchFile, 'created', J.created, 'behavior', J.behavior, 'parts', P);
obj.AcqDate = J.parts(1).start;
end
