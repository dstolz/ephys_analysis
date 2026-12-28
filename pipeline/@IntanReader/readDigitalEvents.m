function E = readDigitalEvents(obj, opts)
%readDigitalEvents  Digital-input events without reading the amplifier data.
%   E = r.readDigitalEvents() returns what EphysReader.readDigitalEvents
%   returns - events (keyed by the native line names, [k x 2] [t_on t_off]
%   seconds, t = row/Fs), Fs, nSamples, digInNames, digInNativeNames: the
%   events, rate, sample count and line names readData gives - but decodes
%   only the digital inputs, one bounded piece at a time, so memory does not
%   grow with the recording:
%     traditional   only each data block's digital-input words are read, in
%                   batches (a strided fread, IntanReader.blockLayout)
%     split         digitalin.dat, or each line's board-*.dat file, window
%                   by window (splitDigitalEvents)
%   ProgressFcn(i, nFiles, fileName) is called before each traditional file
%   (once, "info.rhd", for the split layouts).
%
%   Traditional recordings follow readData: the lines are the first file's,
%   found in each later file by native name (later extra lines are ignored; a
%   later file without a line has it low), a file without amplifier data adds
%   no samples, and a line high across a file boundary gives one interval
%   (two across the join of two stitched recordings).
%
%   See also EphysReader.readDigitalEvents, EphysDataset.digitalEvents,
%   IntanReader.readData.

arguments
    obj (1,1) IntanReader
    opts.ProgressFcn = []
end

if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
if obj.NumFiles == 0
    error('IntanReader:readDigitalEvents:NoFiles', 'No Intan files in %s', obj.Folder);
end

if obj.RecordingFormat ~= "traditional"
    if ~isempty(opts.ProgressFcn)
        opts.ProgressFcn(1, 1, "info.rhd");
    end
    L = obj.splitLayout();
    n = L.nSamp;
    if L.format == "one-file-per-channel"
        for f = L.ampFiles                  % readSplitAll stops at the shortest file
            d = dir(f);
            n = min(n, floor(d.bytes / 2));
        end
    end
    [events, names, native] = obj.splitDigitalEvents(n);
    E = struct('events', events, 'Fs', L.Fs, 'nSamples', n, ...
        'digInNames', names, 'digInNativeNames', native);
    return
end

hdr1   = obj.rhdHeader(obj.Files(1));
names  = hdr1.digInNames;
native = hdr1.digInNativeNames;
nLine  = numel(native);
runs   = cell(nLine, obj.NumFiles);
n = 0;                                          % samples so far
for i = 1:obj.NumFiles
    if ~isempty(opts.ProgressFcn)
        opts.ProgressFcn(i, obj.NumFiles, obj.Files(i));
    end
    hdr = obj.rhdHeader(obj.Files(i));
    if hdr.numAmplifierChannels == 0 || hdr.numDataBlocks == 0
        continue                                % readData skips a file without amplifier data
    end
    runs(:, i) = fileRuns(obj, hdr, native, n);
    n = n + hdr.numAmplifierSamples;
end

events = struct();
if nLine > 0 && n > 0
    keys = matlab.lang.makeValidName(cellstr(native));
    for j = 1:nLine
        events.(keys{j}) = obj.joinFileRuns(runs(j, :), obj.Files) ./ hdr1.sampleRate;
    end
end
E = struct('events', events, 'Fs', hdr1.sampleRate, 'nSamples', n, ...
    'digInNames', names, 'digInNativeNames', native);
end


function R = fileRuns(obj, hdr, native, offset)
%fileRuns  Runs of the digital inputs NATIVE (native names) in one traditional file.
%   R{j}: [k x 2] rows (+ OFFSET) of line NATIVE(j), found among the file's
%   own lines by its native name (that line's native_order is the bit); a
%   line the file does not have stays low.
R = repmat({zeros(0, 2)}, numel(native), 1);
[~, col] = ismember(native, hdr.digInNativeNames);
have = reshape(find(col > 0), 1, []);           % the recording's lines this file holds
if isempty(have)
    return
end
ffn = fullfile(obj.Folder, hdr.name);
fid = fopen(ffn, 'r');
if fid < 0
    error('IntanReader:readDigitalEvents:OpenFailed', 'Could not open %s', ffn);
end
closer = onCleanup(@() fclose(fid));
if fseek(fid, hdr.headerBytes, 'bof') ~= 0
    error('IntanReader:readDigitalEvents:SeekFailed', 'Could not seek to the data of %s', ffn);
end
% Only the digital-input words are read: spb words of each block, a strided
% fread that skips the rest of the block (the amplifier samples are most of
% it), a batch of blocks at a time.
spb = hdr.numSamplesPerDataBlock;
first = IntanReader.blockLayout(hdr);
dinByte = 2 * first(7);                         % bytes before the digital-input words in a block
per = 2^16;                                     % blocks per read: spb*per words, ~16 MB
parts = cell(numel(native), ceil(hdr.numDataBlocks / per));
row = offset;
for k = 1:size(parts, 2)
    nb = min(per, hdr.numDataBlocks - (k - 1) * per);
    at = hdr.headerBytes + (k - 1) * per * hdr.bytesPerBlock + dinByte;
    if fseek(fid, at, 'bof') ~= 0
        error('IntanReader:readDigitalEvents:SeekFailed', 'Could not seek to the data of %s', ffn);
    end
    w = fread(fid, spb * nb, sprintf('%d*uint16=>uint16', spb), hdr.bytesPerBlock - 2 * spb);
    if numel(w) < spb * nb
        error('IntanReader:readDigitalEvents:ShortRead', ...
            '%s holds fewer data blocks than its header parse counted; refresh the metadata.', ffn);
    end
    for j = have
        parts{j, k} = EphysReader.highRuns(EphysReader.wordBit(w, hdr.digInNativeOrders(col(j))), row);
    end
    row = row + nb * spb;
end
for j = have
    R{j} = EphysReader.joinRuns(parts(j, :));
end
end
