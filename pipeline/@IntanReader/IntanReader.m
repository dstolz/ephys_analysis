classdef IntanReader < EphysReader
    % IntanReader  EphysReader for Intan RHD2000 recordings.
    %   Supports the three Intan layouts:
    %     "traditional"          one or more *.rhd files with embedded data
    %                            (microvolts = 0.195 * (uint16 - 32768))
    %     "one-file-per-signal"  info.rhd + amplifier.dat (+ time/digitalin/...)
    %     "one-file-per-channel" info.rhd + amp-<native>.dat per channel
    %                            (microvolts = 0.195 * int16, no offset)
    %   The header parser (parseIntanHeader), the split-format layout resolver
    %   (splitLayout) and the readers live in this class folder; nothing
    %   above EphysDataset touches them. Every layout allows bounded window
    %   reads (readWindowUV): traditional files are read block by block
    %   (sliceDataBlocks), the split layouts straight from the .dat files.
    %
    %   Traditional files saved before version 3.0 with the software notch
    %   on hold unfiltered data; the readers apply Intan's notch
    %   (notchFilter) as one stream over the recording's files, not file by
    %   file (recordingRows).
    %
    %   The recording start (AcqDate) is the time RHX puts in its names
    %   (<prefix>_yyMMdd_HHmmss.rhd; a split recording's folder
    %   <prefix>_yyMMdd_HHmmss), else a modification time less the data it
    %   ends: RHX stamps a file when it closes it.
    %
    %   The rows are the stored samples, numbered on from file to file, so a
    %   pause or dropped samples are invisible in them. refreshMetadata
    %   checks the acquisition clock instead (the 32-bit sample timestamp of
    %   every data block; time.dat of a split recording): a file that does
    %   not start where the one before it ended, or a jump between blocks,
    %   warns IntanReader:TimestampGap and is listed in Gaps (file, row,
    %   samples) and in PerFile (firstTimestamp, endTimestamp, numGaps,
    %   gapBefore).
    %
    %   RHX lets a channel be switched off, or on, while it records, and
    %   the traditional files from then on lack it, or hold it. The
    %   recording's channels are those every file holds, in the first
    %   file's order (refreshMetadata): a channel the files do not all
    %   hold is left out of every read, warned about
    %   (IntanReader:refreshMetadata:ChannelsDropped) and listed in
    %   DroppedChannels with the file and row it changes at. A channel
    %   switched off during a recording is thus off for all of it, as RHX
    %   would have written it had it been off from the start; to keep the
    %   rows it recorded before, split the recording at that file. Each
    %   file's rows are read as its own amplifier matrix (rhdRows,
    %   readData) through the columns that hold the recording's channels
    %   (fileColumns).
    %
    %   A stitched dataset (stitchRecordings: a folder with a
    %   recording-stitch.json) is read as one traditional recording whose
    %   Files are those of its recordings, in the order the JSON file lists
    %   them, relative to Folder ("../<recording>/<file>"). Every recording's
    %   clock starts at 0, so the time between two of them comes from their
    %   start times: it is in Gaps, PerFile.gapBefore and Stitch, without a
    %   warning. The notch filter starts anew at each recording, and a
    %   digital line high across a join is two events (joinFileRuns).
    %
    %   See also EphysReader, EphysDataset, READ_INTAN_RHD2000_FILE_MODIFIED.

    properties (Constant)
        Kind = "intan"
        NotchBandwidth = 10   % Hz: the 3-dB width of Intan's software notch (notchFilter)
        % What the reader keeps of each traditional file in the
        % RecordingFileIndex (rhdHeader, rhdClock). Raise the number when
        % parseIntanHeader's or scanTimestamps' answer changes, so the
        % entries kept before are read again.
        HeaderFacts = "rhd-header/1"
        ClockFacts = "rhd-clock/1"
    end

    properties (Access = private, Transient)
        % Cached split-format layout (info.rhd header + .dat file map + sample
        % count) so the per-window readers do not re-parse on every chunk.
        % Built lazily by splitLayout; cleared by discoverFiles.
        pSplitLayout = []
        % Cached parseIntanHeader structs of the traditional files read so
        % far (block layout for the window reads). Filled by refreshMetadata
        % and rhdHeader; cleared by discoverFiles.
        pHeaders = []
        % The traditional files as dir lists them (name, bytes, datenum):
        % what rhdHeader looks a file up in the RecordingFileIndex with.
        % Filled and cleared by discoverFiles.
        pListing = []
        % Each file's software notch, first row and the first row of its run
        % (fileNotch), kept so a window read does not look every header up
        % again. Filled by fileNotch; cleared by discoverFiles and
        % refreshMetadata.
        pNotch = []
        % Each traditional file's amplifier rows that hold the recording's
        % channels (fileColumns): struct array of name and columns, [] for
        % a file that holds exactly them in order. Filled by
        % refreshMetadata and fileColumns; cleared by discoverFiles.
        pColumns = []
        % The recording each file of a stitched dataset belongs to (index
        % into Stitch.parts, one per element of Files); [] for any other
        % recording. Set by discoverFiles.
        pPart = []
    end

    methods
        % --- methods defined in separate files ---
        refreshMetadata(obj)
        plan = streamPlan(obj, opts)
        X    = readChunkUV(obj, chunk)
        data = readData(obj, opts)
        E    = readDigitalEvents(obj, opts)
        data = readSplitAll(obj, opts)
        X    = readSplitWindow(obj, sampleOffset, nSamp)
        L    = splitLayout(obj)

        function obj = IntanReader(folder, options)
            arguments
                folder (1,1) string = ""
                options struct = struct()   % reader options (unused by Intan)
            end
            obj.Options = options;
            if folder == ""; return; end
            obj.Folder = string(folder);
            [~, leaf] = fileparts(char(obj.Folder));
            obj.Name = string(leaf);
        end

        function discoverFiles(obj)
            %discoverFiles  Inventory the recording folder for the detected layout.
            %   Traditional: every *.rhd data file, sorted chronologically by
            %   datenum. Split formats: the single info.rhd header stands in as
            %   the one "file"; the amplifier sample count comes from the .dat
            %   file(s) at metadata time (see refreshMetadata / splitLayout).
            %   AcqDate is the recording start (see startTime).
            obj.RecordingFormat = IntanReader.detectFormat(obj.Folder);
            obj.pSplitLayout = [];
            obj.pHeaders = [];
            obj.pListing = [];
            obj.pNotch = [];
            obj.pColumns = [];
            obj.pPart = [];
            obj.Stitch = struct([]);
            obj.AcqDate = NaT;

            switch obj.RecordingFormat
                case {"one-file-per-signal", "one-file-per-channel"}
                    obj.Files = "info.rhd";
                    obj.NumFiles = 1;

                case "traditional"
                    if isfile(fullfile(obj.Folder, EphysReader.StitchFile))
                        obj.discoverStitched();
                        return
                    end
                    D = dir(fullfile(obj.Folder, '*.rhd'));
                    if isempty(D)
                        obj.Files = string.empty(1,0);
                        obj.NumFiles = 0;
                        return
                    end
                    % In recording order: by the first sample's timestamp (the
                    % RHX software numbers the samples on through a session's
                    % files), then by modification time. A copy can reset the
                    % times, and the names turn back at a DST change, so neither
                    % alone orders the files.
                    obj.pListing = D;   % each file's size and time, for rhdHeader
                    t0 = NaN(1, numel(D));
                    for k = 1:numel(D)
                        try
                            hdr = obj.rhdHeader(D(k).name);
                            t0(k) = hdr.firstTimestamp;
                        catch
                            % an unreadable file is reported by refreshMetadata
                        end
                    end
                    if all(isfinite(t0))
                        [~, ix] = sortrows([t0(:), [D.datenum].']);
                    else
                        [~, ix] = sort([D.datenum]);
                    end
                    D = D(ix);
                    obj.Files = string({D.name});
                    obj.NumFiles = numel(D);

                otherwise
                    obj.Files = string.empty(1,0);
                    obj.NumFiles = 0;
                    return
            end
            obj.AcqDate = obj.startTime();
        end

        function tf = supportsRandomAccess(obj)
            %supportsRandomAccess  Every Intan layout allows bounded window reads.
            tf = ismember(obj.RecordingFormat, ["traditional" "one-file-per-signal" "one-file-per-channel"]);
        end

        function s = eventFingerprint(obj)
            %eventFingerprint  The decoding version, plus the digital files of a split recording.
            %   A split recording lists only info.rhd in Files, but its
            %   events come from digitalin.dat (one-file-per-signal) or the
            %   board-*.dat files (one-file-per-channel): their names, sizes
            %   and modification times are part of the fingerprint, so a
            %   replaced digital file is read again. A traditional
            %   recording's events are in the files Files lists.
            s = eventFingerprint@EphysReader(obj);
            if ~ismember(obj.RecordingFormat, ["one-file-per-signal" "one-file-per-channel"])
                return
            end
            L = obj.splitLayout();
            files = [L.digInFile, L.digInFiles];
            files = files(files ~= "");
            for f = files
                d = dir(char(f));
                [~, leaf, ext] = fileparts(char(f));
                if isscalar(d)
                    s = s + "|" + string(leaf) + string(ext) + ":" + d.bytes + ":" + round(d.datenum * 86400);
                else
                    s = s + "|" + string(leaf) + string(ext) + ":absent";
                end
            end
        end

        function S = storageFormat(obj)
            %storageFormat  0.195 uV per unit: uint16 less 32768 (traditional *.rhd), int16 (.dat).
            n = obj.NumChannels;
            if ~(n >= 0); n = 0; end
            S = struct('gainUV', repmat(0.195, 1, n), 'class', "int16", 'offset', 0);
            if obj.RecordingFormat == "traditional"
                S.class = "uint16";
                S.offset = 32768;
            elseif ~ismember(obj.RecordingFormat, ["one-file-per-signal" "one-file-per-channel"])
                S = storageFormat@EphysReader(obj);   % not an Intan layout: unknown
            end
        end

        function X = readWindowUV(obj, sampleOffset, nSamp)
            %readWindowUV  Samples [sampleOffset+1 .. sampleOffset+nSamp] in microvolts.
            %   Rows of the whole recording (every file, in order), all
            %   amplifier channels in header order; a window running past
            %   the end returns the rows there are. Traditional files are
            %   read from the data blocks the window covers (recordingRows),
            %   so a window costs its own size, not whole files (plus a
            %   lead-in of under 2 s with the software notch); split
            %   layouts read the .dat files (readSplitWindow).
            arguments
                obj (1,1) IntanReader
                sampleOffset (1,1) double {mustBeInteger, mustBeNonnegative}
                nSamp (1,1) double {mustBeInteger, mustBeNonnegative}
            end
            if obj.RecordingFormat ~= "traditional"
                X = obj.readSplitWindow(sampleOffset, nSamp);
                return
            end
            if isnan(obj.Fs) || isempty(obj.PerFile)
                obj.refreshMetadata();
            end
            nSamp = max(0, min(nSamp, sum([obj.PerFile.numAmplifierSamples]) - sampleOffset));
            X = obj.recordingRows(sampleOffset + 1, sampleOffset + nSamp);
        end
    end

    methods (Access = private)
        discoverStitched(obj)
        X = rhdRows(obj, name, lo, hi)
        X = recordingRows(obj, a, b)
        [ev, names, native] = splitDigitalEvents(obj, nSamp)

        function X = rawRows(obj, a, b)
            %rawRows  Rows A..B of a traditional recording as stored, in microvolts.
            %   Every file's rows in order (rhdRows), without the software
            %   notch; B is no more than the recording holds.
            counts = [obj.PerFile.numAmplifierSamples];
            ends = cumsum(counts);
            in = find(counts > 0 & ends >= a & ends - counts < b);   % the files holding the rows
            if isscalar(in)                                 % one file: no copy
                X = obj.rhdRows(obj.PerFile(in).name, a - (ends(in) - counts(in)), b - (ends(in) - counts(in)));
                return
            end
            X = zeros(max(0, b - a + 1), obj.NumChannels);
            for k = in
                lo = max(a, ends(k) - counts(k) + 1); hi = min(b, ends(k));
                X(lo - a + 1 : hi - a + 1, :) = obj.rhdRows(obj.PerFile(k).name, ...
                    lo - (ends(k) - counts(k)), hi - (ends(k) - counts(k)));
            end
        end

        function part = partOf(obj, names)
            %partOf  The recording each of the files NAMES belongs to: all 1 unless the dataset is stitched.
            part = ones(1, numel(names));
            if isempty(obj.pPart); return; end
            [in, at] = ismember(string(names), obj.Files);
            part(in) = obj.pPart(at(in));
        end

        function R = joinFileRuns(obj, runs, names)
            %joinFileRuns  One line's runs over the files NAMES, from the cell RUNS of each file's.
            %   A run high across a file boundary is one (EphysReader.joinRuns),
            %   but not across the boundary of two stitched recordings: the
            %   line was not watched in between.
            part = obj.partOf(names);
            R = zeros(0, 2);
            for p = unique(part, 'stable')
                R = [R; EphysReader.joinRuns(runs(part == p))]; %#ok<AGROW>
            end
        end

        function f = filePath(obj, name)
            %filePath  The path of the traditional file NAME, "<folder>/.." resolved.
            %   One path per file, so a stitched dataset finds what the
            %   RecordingFileIndex holds of its recordings' files.
            f = obj.Folder + string(filesep) + string(name);   % (fullfile costs as much as the index lookup)
            if ~isempty(obj.pPart); f = EphysReader.resolveDots(f); end
        end

        function [hz, first, runFirst] = fileNotch(obj)
            %fileNotch  Each file's software notch, first row and the first row of its run.
            %   HZ(k) is the notch READ_INTAN_RHD2000_FILE_MODIFIED applies
            %   to file k of PerFile (its notchFrequency when it was saved
            %   before version 3.0, else 0), FIRST(k) its first recording
            %   row and RUNFIRST(k) the first row of its run: the
            %   consecutive files with data and the same notch, which the
            %   notch filters as one stream (recordingRows). Worked out
            %   once per refreshMetadata, not for every window read.
            if ~isempty(obj.pNotch)
                hz = obj.pNotch.hz; first = obj.pNotch.first; runFirst = obj.pNotch.runFirst;
                return
            end
            counts = [obj.PerFile.numAmplifierSamples];
            first = cumsum([1, counts(1:end-1)]);
            hz = zeros(size(counts));
            for k = 1:numel(counts)
                hdr = obj.rhdHeader(obj.PerFile(k).name);
                hz(k) = hdr.notchFrequency * (hdr.mainVersion < 3);
            end
            part = obj.partOf([obj.PerFile.name]);          % a stitched recording starts its own stream
            runFirst = first;
            prev = 0;                                       % the file with data before k
            for k = find(counts > 0)
                if prev > 0 && hz(k) == hz(prev) && part(k) == part(prev)
                    runFirst(k) = runFirst(prev);
                end
                prev = k;
            end
            obj.pNotch = struct('hz', hz, 'first', first, 'runFirst', runFirst);
        end

        function [hz, zi] = notchEntry(obj, name, keep, prevName, prevState)
            %notchEntry  The software notch of file NAME and its state where the file starts.
            %   HZ is the notch the file needs (0: none). ZI is the
            %   notchFilter state of channels KEEP ([] = all) at the file's
            %   first row when its run is filtered as one stream: [] where
            %   the run starts (Intan's start), PREVSTATE when PREVNAME, the
            %   file read just before, is the run's file before it, else
            %   the state of the notchLeadIn rows before it (to rounding).
            %   A file the header parse did not see starts on its own.
            hdr = obj.rhdHeader(name);
            hz = hdr.notchFrequency * (hdr.mainVersion < 3);
            zi = [];
            if hz == 0; return; end
            if isnan(obj.Fs) || isempty(obj.PerFile)
                obj.refreshMetadata();
            end
            [~, first, runFirst] = obj.fileNotch();
            k = find([obj.PerFile.name] == string(name), 1);
            if isempty(k) || runFirst(k) == first(k); return; end
            counts = [obj.PerFile.numAmplifierSamples];
            j = find(counts(1:k-1) > 0, 1, 'last');          % the run's file before it
            if obj.PerFile(j).name == string(prevName) && ~isempty(prevState)
                zi = prevState;
                return
            end
            s = max(runFirst(k), first(k) - IntanReader.notchLeadIn(obj.Fs));
            R = obj.rawRows(s, first(k) - 1);
            if ~isempty(keep); R = R(:, keep); end
            [~, zi] = IntanReader.notchFilter(R, obj.Fs, hz);
        end

        function cols = fileColumns(obj, name)
            %fileColumns  The amplifier rows of the traditional file NAME that hold the recording's channels.
            %   COLS indexes the file's amplifier channels (header order,
            %   1-based) so that X(COLS, :) of its amplifier matrix holds the
            %   recording's channels (NativeNames) in order; [] when the file
            %   holds exactly them in order (the usual file: no copy). Worked
            %   out by refreshMetadata for the recording's files and kept;
            %   for another file, here, from its header. A file that lacks a
            %   channel of the recording is refused
            %   (IntanReader:fileColumns:ChannelMissing): the recording's
            %   channels are those every file holds, so refresh the metadata
            %   after adding a file.
            for pass = 1:2
                if ~isempty(obj.pColumns)
                    k = find([obj.pColumns.name] == string(name), 1);
                    if ~isempty(k)
                        cols = obj.pColumns(k).columns;
                        return
                    end
                end
                if pass == 2 || ~(isnan(obj.Fs) || isempty(obj.PerFile))
                    break
                end
                obj.refreshMetadata();                      % the recording's files, once
            end
            hdr = obj.rhdHeader(name);
            cols = [];                                      % a file without amplifier channels: nothing to pick
            if hdr.numAmplifierChannels > 0
                cols = IntanReader.channelColumns(hdr.nativeNames, obj.NativeNames);
            end
            if any(cols == 0)
                error('IntanReader:fileColumns:ChannelMissing', ...
                    '%s does not hold channel %s of the recording; refresh the metadata.', ...
                    name, obj.NativeNames(find(cols == 0, 1)));
            end
            obj.pColumns = [obj.pColumns, struct('name', string(name), 'columns', cols)];
        end

        function hdr = rhdHeader(obj, name)
            %rhdHeader  parseIntanHeader of the traditional file NAME (cached).
            %   Kept by the reader until its next discoverFiles, and on
            %   this machine in the RecordingFileIndex under the file's
            %   size and modification time: a file that has neither grown
            %   nor been written since it was parsed is not opened again,
            %   by this reader or the next scan's.
            hdr = [];
            if ~isempty(obj.pHeaders)
                hdr = obj.pHeaders([obj.pHeaders.name] == string(name));
            end
            if isempty(hdr)
                ffn = obj.filePath(name);
                e = [];
                if ~isempty(obj.pListing)
                    e = obj.pListing(string({obj.pListing.name}) == string(name));
                end
                if isempty(e); e = dir(char(ffn)); end
                if isscalar(e)
                    hdr = RecordingFileIndex.lookup(ffn, e.bytes, e.datenum, IntanReader.HeaderFacts);
                end
                if isempty(hdr)
                    hdr = IntanReader.parseIntanHeader(ffn);
                    % under the size and time the parse itself saw
                    RecordingFileIndex.store(ffn, hdr.bytes, hdr.datenum, IntanReader.HeaderFacts, hdr);
                else
                    hdr.name = string(e.name);   % as the folder spells it now
                end
                if ~isempty(obj.pPart); hdr.name = string(name); end   % with its recording's folder, as Files has it
                obj.pHeaders = [obj.pHeaders, hdr];
            end
            hdr = hdr(1);
        end

        function ts = rhdClock(obj, hdr)
            %rhdClock  scanTimestamps of the traditional file of header HDR.
            %   From the RecordingFileIndex while the file has the size and
            %   modification time HDR was parsed at; else read and kept
            %   there, so a file whose clock jumps is read stamp by stamp
            %   once, not at every scan.
            ffn = obj.filePath(hdr.name);
            ts = RecordingFileIndex.lookup(ffn, hdr.bytes, hdr.datenum, IntanReader.ClockFacts);
            if isempty(ts)
                ts = IntanReader.scanTimestamps(ffn, hdr.headerBytes, hdr.bytesPerBlock, ...
                    hdr.numDataBlocks, hdr.numSamplesPerDataBlock, ...
                    hdr.mainVersion == 1 && hdr.secondaryVersion < 2);
                RecordingFileIndex.store(ffn, hdr.bytes, hdr.datenum, IntanReader.ClockFacts, ts);
            end
        end

        function t = startTime(obj)
            %startTime  When the recording started (NaT when it cannot be told).
            %   RHX names a traditional file <prefix>_yyMMdd_HHmmss.rhd and a
            %   split recording's folder <prefix>_yyMMdd_HHmmss after the time
            %   it started, so that time is used when the name carries it.
            %   Otherwise the start is worked back from a modification time
            %   (to the second), which RHX sets when it closes a file: the
            %   first file's less that file's duration (traditional), or
            %   amplifier.dat's (the first amplifier file's) less the
            %   recording's duration (split).
            if obj.RecordingFormat == "traditional"
                [~, stem] = fileparts(obj.Files(1));
                t = IntanReader.nameTime(stem);
            else
                t = IntanReader.nameTime(obj.Name);
            end
            if ~isnat(t); return; end
            try
                if obj.RecordingFormat == "traditional"
                    hdr = obj.rhdHeader(obj.Files(1));
                    t = datetime(hdr.datenum, 'ConvertFrom', 'datenum') - seconds(hdr.recordTime);
                else
                    L = obj.splitLayout();
                    t = datetime(L.ampDatenum, 'ConvertFrom', 'datenum') - seconds(L.nSamp / L.Fs);
                end
            catch ME
                t = NaT;
                warning('IntanReader:NoStartTime', ...
                    'The start of %s cannot be told from its name or its files (%s); it is unknown.', ...
                    obj.Folder, ME.message);
            end
        end
    end

    methods (Static)
        hdr = parseIntanHeader(ffn)
        S   = sliceDataBlocks(raw, hdr, signals)
        [Y, zf] = notchFilter(X, Fs, fNotch, zi)
        S   = scanTimestamps(ffn, offset, stride, n, step, unsigned)
        [first, words] = blockLayout(hdr)

        function n = notchLeadIn(Fs)
            %notchLeadIn  Samples after which notchFilter has forgotten how it started.
            %   The notch's poles lie at radius d = exp(-pi*10/FS), so two
            %   starts' outputs differ by a ringing that falls as d^n: after
            %   N samples (1.76 s at any FS) to 1e-24 of the states'
            %   difference, below the filter's own rounding even with the
            %   ringing's gain of 1/sin(2*pi*50/FS) (~200 at 30 kHz).
            n = ceil(log(1e-24) / (-pi * IntanReader.NotchBandwidth / Fs));
        end

        function t = nameTime(name)
            %nameTime  The start time RHX puts at the end of a name (NaT if none).
            %   "rat01_260922_100000" -> 22-Sep-2026 10:00:00: the name's
            %   trailing _yyMMdd_HHmmss (a file name without its extension, or
            %   a folder name).
            t = NaT;
            tok = regexp(char(name), '_(\d{6}_\d{6})$', 'tokens', 'once');
            if isempty(tok); return; end
            try
                t = datetime(tok{1}, 'InputFormat', 'yyMMdd_HHmmss');
                t.Format = 'default';
            catch
                t = NaT;
            end
        end

        function cols = channelColumns(have, want)
            %channelColumns  Where the channels WANT lie among HAVE, by native name.
            %   COLS(j) is the position of WANT(j) in HAVE (0 when HAVE lacks
            %   it); [] when HAVE is exactly WANT in order, so a read of the
            %   usual file indexes nothing.
            have = reshape(string(have), 1, []);
            want = reshape(string(want), 1, []);
            if isequal(have, want)
                cols = [];
                return
            end
            [~, cols] = ismember(want, have);
            cols = reshape(cols, 1, []);
        end

        function nums = channelNumbersFor(nativeNames, where)
            %channelNumbersFor  Hardware numbers from native names ("A-012" -> 12).
            %   A multi-port recording repeats numbers (A-000, B-000), so the
            %   channels are then numbered by position (see
            %   EphysReader.checkChannelNumbers).
            nums = EphysReader.checkChannelNumbers(EphysReader.trailingNumbers(nativeNames), where);
        end

        function tf = claims(folder)
            %claims  True when FOLDER holds an Intan recording in any layout.
            tf = IntanReader.detectFormat(folder) ~= "unknown";
        end

        function folders = findRecordingFolders(root, recursive, options, files)
            %findRecordingFolders  Folders directly containing >=1 *.rhd file.
            %   info.rhd matches too, so the split layouts are found as well,
            %   and so is a stitched dataset's folder (recording-stitch.json).
            %   FILES is listTree(ROOT, RECURSIVE), when the caller has it.
            arguments
                root (1,1) string %#ok<INUSA>
                recursive (1,1) logical = true %#ok<INUSA>
                options struct = struct() %#ok<INUSA>
                files struct = listTree(root, recursive)
            end
            folders = string.empty(1, 0);
            D = matchFiles(files, ["*.rhd" EphysReader.StitchFile]);
            if isempty(D); return; end
            folders = unique(string({D.folder}), 'stable');
        end

        function fmt = detectFormat(folder)
            %detectFormat  Classify a folder's Intan acquisition file layout.
            %   "one-file-per-signal"  info.rhd + amplifier.dat
            %   "one-file-per-channel" info.rhd + amp-*.dat
            %   "traditional"          one or more *.rhd files (embedded data),
            %                          or a stitched dataset of such recordings
            %   "unknown"              no recognized Intan files
            arguments
                folder (1,1) string
            end
            folder = char(folder);
            if isfile(fullfile(folder, EphysReader.StitchFile))
                fmt = "traditional";
                return
            end
            if isfile(fullfile(folder, 'info.rhd'))
                if isfile(fullfile(folder, 'amplifier.dat'))
                    fmt = "one-file-per-signal";
                    return
                end
                if ~isempty(dir(fullfile(folder, 'amp-*.dat')))
                    fmt = "one-file-per-channel";
                    return
                end
            end
            if ~isempty(dir(fullfile(folder, '*.rhd')))
                fmt = "traditional";
            else
                fmt = "unknown";
            end
        end
    end
end
