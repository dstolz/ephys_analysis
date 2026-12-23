classdef EphysTraceSource < handle
    % EphysTraceSource  One continuous signal of a dataset, read a window at a time.
    %   An EphysTraceSource is what the app's Visualize tab (EphysTraceViewer)
    %   draws: the recording itself, the Kilosort4 .bin the Sorting step
    %   wrote, or one derived signal of the Signals step (LFP, MUA, SPIKE,
    %   AUX, CSD). Every kind answers the same question -
    %
    %     X = src.read(r0, n)     rows r0 .. r0+n-1 (0-based) of every channel,
    %                             [n x NumChannels] single, in Units
    %
    %   - reading only those rows from disk wherever the format allows it,
    %   so a window of a long recording costs about what the window holds:
    %
    %     "recording"  the dataset's reader: readWindowUV for readers with
    %                  random access (every current reader), else the
    %                  streamPlan chunks holding the window, the last ones
    %                  kept in memory.
    %                  Reference "pipeline" reads it with the dataset's
    %                  denoising steps (the line noise, ICA and the local and
    %                  common reference, in the order in force) as every
    %                  step reads it, "none" as stored (none of them).
    %     "bin"        the int16 .bin (EphysDataset.toBin): channel-major
    %                  samples, read with fread, microvolts = (raw - offset) /
    %                  scale from its JSON sidecar. It is what Kilosort4
    %                  sorted: artifact periods filled, the common reference
    %                  subtracted when one was on.
    %     "signal"     Y.<TYPE> of an extract file (EphysDataset.toMat). A
    %                  -v7.3 file is HDF5 and its rows are read with h5read;
    %                  a -v7 file is loaded once and kept. The CSD's columns
    %                  are its points (info.CSD), not amplifier channels:
    %                  they are named by info.CSD.labels, Units is its own
    %                  ("uA/mm^3"), and Geometry says where each sits.
    %     "components" the activity of each component of an ICA model
    %                  (EphysDataset.prepareICA's state), one column per
    %                  component: the recording as the model was fitted on
    %                  it (readWindowUV, Until="ICA": the denoising steps
    %                  placed before ICA, none of them by default but the
    %                  line noise while it is on), its fitted
    %                  channels less the model's mean, times U.' .* g with
    %                  g = sqrt(mean(A.^2, 1)). Column k is then component
    %                  k's contribution to the fitted channels in
    %                  microvolts, as its RMS across them, signed. A long
    %                  read is taken in pieces of at most ReadValues
    %                  samples x recording channels. The strip under the
    %                  app's Artifacts plot draws where they are active from
    %                  its envelope; the Visualize tab does not list it
    %                  (forDataset leaves it out).
    %
    %   Row k (1-based) of every kind is at (k-1)/Fs seconds on the
    %   recording's clock, as sorted spike times and the artifact periods.
    %   RecordingChannels gives the recording channel (1-based) each column
    %   holds, so probe layouts and the peak channels of sorted units apply
    %   to any kind (NaN for AUX inputs and ICA components, and for the CSD's
    %   points between sites: only a CSD on the "sites" grid has the channel
    %   under each point). A source whose columns are not channels may also
    %   carry its own lane geometry, Geometry: the CSD's points have a shank
    %   and a place on it (including those with no recording channel) which
    %   the Visualize tab orders and filters its lanes by. Every other kind
    %   has Geometry [].
    %
    %   Sources are built with the static constructors:
    %
    %     S   = EphysTraceSource.forDataset(ds)    every kind the dataset has (not the components)
    %     src = EphysTraceSource.recording(ds)
    %     src = EphysTraceSource.binFile(ds)       or binFile(file) for any .bin
    %     src = EphysTraceSource.signal(file, "LFP")
    %     src = EphysTraceSource.components(ds)    or components(ds, st) for the model ST
    %
    %   Nothing is ever written, and no file is held open between reads.
    %   stamp() says what read() depends on (the files with their sizes and
    %   times, the reference, the ICA model), so a cache of it - the min /
    %   max envelope of EphysTraceEnvelope - knows when it is out of date.
    %
    %   See also EphysTraceViewer, EphysTraceEnvelope, EphysDataset.readWindowUV,
    %   EphysDataset.toBin, EphysDataset.toMat, DatasetOutputs.

    properties (SetAccess = private)
        Kind (1,1) string = ""                 % "recording" | "bin" | "signal" | "components"
        Name (1,1) string = ""                 % "Recording", "Sorting .bin", "LFP", "ICA components", ...
        Note (1,1) string = ""                 % what the signal is, in words
        File (1,1) string = ""                 % the file read ("" for the recording)
        Fs (1,1) double = NaN                  % sample rate (Hz)
        NumSamples (1,1) double = 0            % rows
        NumChannels (1,1) double = 0           % columns
        ChannelNames (1,:) string = string.empty(1,0)
        RecordingChannels (1,:) double = double.empty(1,0)   % recording channel of each column
        Units (1,1) string = "uV"              % "uV", "V" for AUX inputs, "uA/mm^3" for the CSD
        % Where each column sits, for a source whose columns are not recording
        % channels (the CSD's points): [] (no geometry of its own: the lanes
        % take the probe layout of RecordingChannels), else a struct of 1 x
        % NumChannels rows: shank, x_um, y_um (probe coordinates, as
        % EphysDataset.channelLayout: y_um larger = nearer the top of the
        % shank), depth_mm (below the top of the column).
        Geometry = []
        Dataset = []                           % the EphysDataset it belongs to ([] = a bare file)
    end

    properties
        % Recording only: "pipeline" reads with the dataset's ICA denoising
        % (ArtifactConfig.ICA) and common reference (ArtifactConfig.Reference:
        % the pipeline config's ICA and Reference sections), "none" as stored.
        Reference (1,1) string {mustBeMember(Reference, ["pipeline" "none"])} = "pipeline"
        % Recording chunks kept in memory for readers without random access (bytes).
        ChunkCacheBytes (1,1) double = 1.5e9
        % Components only: the most recording samples x channels one read of
        % the recording takes; a longer read() is made of such pieces, so the
        % memory it uses stays bounded whatever few components it returns.
        ReadValues (1,1) double {mustBePositive} = 2^23
    end

    properties (Dependent)
        Duration        % NumSamples / Fs (s)
    end

    properties (Access = private)
        Bin = struct()                         % dtype, bytes, scale, offset
        H5Path (1,1) string = ""               % dataset inside a -v7.3 extract
        SignalType (1,1) string = ""
        Loaded = []                            % a -v7 extract's signal, once loaded
        Plan = []                              % streamPlan (readers without random access)
        PlanStarts = []                        % first row of each chunk
        Chunks = struct('index', {}, 'key', {}, 'X', {})   % most recent last
        Model = []                             % components: key, nFitted, channels, mean and W (single)
    end

    methods
        function d = get.Duration(obj)
            d = obj.NumSamples / obj.Fs;
        end

        function X = read(obj, r0, n)
            %read  Rows R0 .. R0+N-1 (0-based) of every channel, [n x NumChannels] single.
            %   Clipped to the source: fewer rows (possibly none) come back
            %   past its end, and R0 < 0 starts at row 0.
            r0 = max(0, floor(r0));
            n = min(floor(n), obj.NumSamples - r0);
            if n <= 0
                X = zeros(0, obj.NumChannels, 'single');
                return
            end
            switch obj.Kind
                case "recording"
                    X = readRecording(obj, r0, n);
                case "bin"
                    X = readBin(obj, r0, n);
                case "signal"
                    X = readSignal(obj, r0, n);
                case "components"
                    X = readComponents(obj, r0, n);
                otherwise
                    error('EphysTraceSource:Empty', 'The source holds no signal.');
            end
        end

        function [mn, mx] = readMinMax(obj, r0, n, b, cols)
            %readMinMax  Min and max of every B rows of rows R0 .. R0+N-1, columns COLS.
            %   [nBins x numel(COLS)] single each; the last bin may be short.
            %   The same as binMinMax(read(r0, n)(:, cols), b), but a .bin
            %   takes them on its stored integers, before any conversion.
            r0 = max(0, floor(r0));
            n = min(floor(n), obj.NumSamples - r0);
            if n <= 0
                mn = zeros(0, numel(cols), 'single');
                mx = mn;
                return
            end
            if obj.Kind ~= "bin"
                X = obj.read(r0, n);
                [mn, mx] = EphysTraceSource.binMinMax(X(:, cols), b);
                return
            end
            raw = readBinRaw(obj, r0, n);            % [nChan x n], stored type
            if ~isequal(cols(:).', 1:obj.NumChannels)
                raw = raw(cols, :);
            end
            full = floor(n / b) * b;
            R = reshape(raw(:, 1:full), numel(cols), b, []);
            lo = reshape(min(R, [], 2), numel(cols), []);
            hi = reshape(max(R, [], 2), numel(cols), []);
            if full < n                              % the short last bin
                lo(:, end+1) = min(raw(:, full+1:end), [], 2);
                hi(:, end+1) = max(raw(:, full+1:end), [], 2);
            end
            s = single(obj.Bin.scale);
            o = single(obj.Bin.offset);
            mn = (single(lo).' - o) / s;
            mx = (single(hi).' - o) / s;
            if s < 0
                [mn, mx] = deal(mx, mn);
            end
        end

        function k = key(obj)
            %key  Text that changes whenever what read() returns may change.
            k = obj.Kind + "|" + obj.File + "|" + obj.SignalType + "|" + obj.Reference;
            if obj.Kind == "recording" && ~isempty(obj.Dataset)
                ica = obj.appliedICA();
                if ica ~= ""   % only then, so the keys of reads without ICA stay as they were
                    k = k + "|ica:" + ica;
                end
                [mode, ch, local] = obj.appliedReference();
                k = k + "|" + obj.Dataset.Folder + "|" + mode + "|" + strjoin(string(ch), ",");
                if ~isempty(local)
                    k = k + "|local:" + string(jsonencode(EphysDataset.localReferenceRecord(local)));
                end
                [ln, order] = obj.appliedDenoise();
                if ln ~= ""     % only then, so the keys of reads without it stay as they were
                    k = k + "|ln:" + ln;
                end
                if order ~= ""  % likewise: only in another order than the default
                    k = k + "|order:" + order;
                end
                k = k + readerKey(obj.Dataset);
            elseif obj.Kind == "components" && ~isempty(obj.Model)
                % the model read with: another fit (another key, or U of another size) is another signal
                k = k + "|" + obj.Dataset.Folder + "|model:" + obj.Model.key + "|" ...
                    + obj.NumChannels + "x" + obj.Model.nFitted + readerKey(obj.Dataset);
            end
        end

        function [h, nRemoved] = appliedICA(obj)
            %appliedICA  What decides the ICA projection read() takes out: a hash H, and the number of components removed.
            %   H is "" (and NREMOVED 0) unless the recording is read
            %   "pipeline", its dataset has ICA on and a component is
            %   removed (EphysDataset.icaHash not "") or may be (ICA.Selection
            %   "auto", a dataset never chosen for: ICARemove empty,
            %   ICARemoveSource "" and ICAModelKey "", which the first read
            %   suggests for); the other kinds carry the recording as stored
            %   or already denoised in their samples. Otherwise H hashes
            %   icaHash (the model the choice was made on and ICARemove),
            %   ICARemoveSource, the ICA options that decide the model
            %   (EphysDataset.icaModelOptions, as the model's fingerprint
            %   takes them) and the channels fitted (all but
            %   excludedChannels), and while the first read is still to
            %   suggest, ICA.LineHz and the Suggest_* rules too (the rules
            %   pick from the measures a model fitted at that read takes at
            %   LineHz). That is what decides the model and the choice, so a
            %   fit option or channel change changes H at once, before
            %   read() fits again and settles the choice
            %   (EphysDataset.prepareICA). What keeps the model and the
            %   choice does not change H: ICA.MaxIterations,
            %   KeepUnconverged, Device, Selection (it is "auto" whenever
            %   the first read suggests), a Tolerance equal to the method's
            %   own, and LineHz and the rules once a choice is made. (A
            %   model kept though its fit did not converge is fitted again
            %   at the next read when MaxIterations changes or
            %   KeepUnconverged goes off; H changes once that read settles
            %   the new model, whose key is another.) The fit is deterministic, so
            %   the same H means the same projection, and a cache keyed on
            %   it (key, stamp; the stamp also has the files' times) is not
            %   served after the model or the choice changes. (A suggested
            %   choice whose model a fit option replaced is suggested again
            %   at the next read, under the rules then in force, which H
            %   does not hold; that read settles the new choice, and H
            %   changes with it.) Nothing is fitted, read or written here: a
            %   key is built on every redraw. NREMOVED is numel(ICARemove):
            %   0 with H not "" while the first read is still to suggest
            %   them.
            %
            %   See also appliedReference, EphysDataset.icaHash, EphysDataset.prepareICA.
            h = "";
            nRemoved = 0;
            if obj.Kind ~= "recording" || obj.Reference ~= "pipeline" || isempty(obj.Dataset)
                return
            end
            d = obj.Dataset;
            c = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig).ICA;
            if ~isequal(c.Enabled, true)
                return
            end
            choice = string(d.icaHash());
            pending = isempty(d.ICARemove) && c.Selection == "auto" && d.ICARemoveSource == "" ...
                && d.ICAModelKey == "";   % never chosen for: the first read suggests (as EphysDataset's icaMayApply)
            if choice == "" && ~pending
                return   % nothing removed and nothing to suggest: read() takes nothing out (and fits nothing)
            end
            ch = reshape(setdiff(1:d.NumChannels, d.excludedChannels()), 1, []);
            s = struct('choice', choice, 'source', d.ICARemoveSource, ...
                'model', EphysDataset.icaModelOptions(c), 'channels', ch);
            if pending   % what the first read suggests: the rules, on measures taken at LineHz
                f = fieldnames(c);
                s.suggest = rmfield(c, f(~(startsWith(f, 'Suggest_') | strcmp(f, 'LineHz'))));
            end
            h = EphysDataset.optionsHash(s);
            nRemoved = numel(d.ICARemove);
        end

        function [ln, order] = appliedDenoise(obj)
            %appliedDenoise  The line noise read() removes and the order of the denoising steps, as text.
            %   LN is "" unless the recording is read "pipeline" and its
            %   dataset has ArtifactConfig.LineNoise on; then a hash of its
            %   options (EphysDataset.optionsHash). ORDER is
            %   EphysDataset.denoiseOrderKey: "" while the steps that act
            %   are in their default order. Both "" for the other kinds.
            %
            %   See also appliedICA, appliedReference, EphysDataset.applyDenoise.
            ln = "";
            order = "";
            if obj.Kind ~= "recording" || obj.Reference ~= "pipeline" || isempty(obj.Dataset)
                return
            end
            acfg = EphysDataset.normalizeArtifactConfig(obj.Dataset.ArtifactConfig);
            if isequal(acfg.LineNoise.Enabled, true)
                ln = string(EphysDataset.optionsHash(rmfield(acfg.LineNoise, 'Enabled')));
            end
            order = EphysDataset.denoiseOrderKey(acfg);
        end

        function [mode, ch, local] = appliedReference(obj)
            %appliedReference  The common reference read() subtracts: "car" | "cmr" over channels CH, or "none".
            %   The recording read "pipeline" takes the dataset's own
            %   (ArtifactConfig.Reference over referenceChannels, as every
            %   step reads it); the other kinds carry theirs in their
            %   samples, so read() subtracts none. LOCAL is the dataset's
            %   LocalReferenceMap while ArtifactConfig.LocalReference is on
            %   (subtracted first, EphysDataset.applyLocalReference), else [].
            mode = "none";
            ch = double.empty(1, 0);
            local = [];
            if obj.Kind ~= "recording" || obj.Reference ~= "pipeline" || isempty(obj.Dataset)
                return
            end
            d = obj.Dataset;
            acfg = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
            if acfg.LocalReference
                local = d.LocalReferenceMap;
            end
            if string(acfg.Reference) == "none"; return; end
            mode = string(acfg.Reference);
            ch = d.referenceChannels();
        end

        function S = stamp(obj)
            %stamp  What read() returns depends on, for a cache of it (EphysTraceEnvelope).
            %   The kind, the files read (name, bytes, modified time in whole
            %   seconds), the rate, rows and columns, and the reference
            %   subtracted (appliedReference, the local one included), the
            %   ICA components removed (appliedICA), the line noise removed
            %   and the steps' order (appliedDenoise) or the .bin's type, scale and
            %   offset, or for the components the recording's files and the
            %   model's key. For the recording and the components also the
            %   reader options set that pick or scale the samples (a TDT
            %   stream and gain, an Open Ephys Record Node and stream), only
            %   while they are not the defaults. A file written again
            %   changes it.
            S = struct('kind', obj.Kind, 'signal', obj.SignalType, 'fs', obj.Fs, ...
                'nSamples', obj.NumSamples, 'nChannels', obj.NumChannels);
            switch obj.Kind
                case "recording"
                    d = obj.Dataset;
                    S.files = fileStamps(fullfile(d.Folder, d.Files));
                    [S.reference, S.referenceChannels, local] = obj.appliedReference();
                    ica = obj.appliedICA();
                    if ica ~= ""               % the same: only while components are removed
                        S.ica = ica;
                    end
                    if ~isempty(local)         % the same: only while the local reference is on
                        S.referenceLocal = EphysDataset.localReferenceRecord(local);
                    end
                    [ln, order] = obj.appliedDenoise();
                    if ln ~= ""                % the same: only while the line noise is removed
                        S.lineNoise = ln;
                    end
                    if order ~= ""             % the same: only in another order than the default
                        S.denoiseOrder = order;
                    end
                    r = readerChoice(d);
                    if ~isempty(fieldnames(r)) % the same: only while such an option is set
                        S.reader = r;
                    end
                case "bin"
                    S.files = fileStamps(obj.File);
                    S.bin = obj.Bin;
                case "components"
                    d = obj.Dataset;
                    S.files = fileStamps(fullfile(d.Folder, d.Files));
                    S.model = obj.Model.key;
                    r = readerChoice(d);
                    if ~isempty(fieldnames(r)) % as for the recording
                        S.reader = r;
                    end
                otherwise
                    S.files = fileStamps(obj.File);
                    S.hdf5 = obj.H5Path ~= "";
            end
        end

        function tf = threadSafe(obj)
            %threadSafe  True when read() can run on a thread of backgroundPool.
            %   The recording (through a reader with random access) and the
            %   .bin read with fopen / fread, which threads support. A
            %   signal is not: a -v7.3 extract is read with h5read, which
            %   they do not support, and a -v7 one is held in memory (a copy
            %   for each thread would be as large). Not the recording read
            %   "pipeline" while its ICA model and choice are not settled
            %   (appliedICA not "" and ICAState not the model of ICAModelKey):
            %   a thread works on a copy of the dataset, so each would fit
            %   the model again and settle the choice on its copy only. The
            %   components are (they read the recording as the recording
            %   read "none" does, through a reader with random access: no
            %   ICA is applied and nothing is fitted; the model is the
            %   source's own).
            tf = obj.Kind == "bin" || (obj.Kind == "recording" && isempty(obj.Plan)) || obj.Kind == "components";
            if tf && obj.Kind == "recording" && obj.appliedICA() ~= ""
                st = obj.Dataset.ICAState;
                tf = isstruct(st) && isscalar(st) && isfield(st, 'key') ...
                    && string(st.key) == obj.Dataset.ICAModelKey && obj.Dataset.ICARemoveSource ~= "";
            end
        end

        function clearCache(obj)
            %clearCache  Let go of the recording chunks and a loaded -v7 signal.
            obj.Chunks = obj.Chunks([]);
            obj.Loaded = [];
        end
    end

    methods (Static)
        function [mn, mx] = binMinMax(X, b)
            %binMinMax  Min and max of every B rows of X (the last bin may be short).
            if b <= 1
                mn = X;
                mx = X;
                return
            end
            [n, c] = size(X);
            nb = ceil(n / b);
            if nb * b > n
                X(nb * b, c) = NaN;          % min / max leave NaN out
                X(n + 1:end, :) = NaN;
            end
            R = reshape(X, b, nb, c);
            mn = reshape(min(R, [], 1), nb, c);
            mx = reshape(max(R, [], 1), nb, c);
        end

        function [S, skipped] = forDataset(ds, opts)
            %forDataset  Every source a dataset has: recording, .bin, signals.
            %   S = EphysTraceSource.forDataset(DS) returns a 1 x k array, the
            %   recording first when its files can be read, then the .bin
            %   (DS.BinFile) when it exists, then the extract's LFP, MUA,
            %   SPIKE, AUX and CSD (DatasetOutputs.signalFile; an extract
            %   without Y.CSD has no CSD source). Not the ICA
            %   components (components): they are not a signal to view. A
            %   source that cannot be opened is left out: SKIPPED says why, one string
            %   each, or without that output a warning does
            %   (EphysTraceSource:Skipped). Outputs=OUT reuses a
            %   DatasetOutputs of DS instead of scanning again.
            arguments
                ds (1,1) EphysDataset
                opts.Outputs = []
            end
            S = EphysTraceSource.empty(1, 0);
            skipped = strings(1, 0);
            skip = @(what, ME) "Cannot read " + what + ": " + string(ME.message);
            try
                if ds.NumFiles == 0; ds.discoverFiles(); end
                if ds.NumFiles > 0 && (isnan(ds.Fs) || isempty(ds.PerFile)); ds.refreshMetadata(); end
                if ds.NumFiles > 0 && isfinite(ds.Fs) && isfinite(ds.NumSamples)
                    S(end+1) = EphysTraceSource.recording(ds);
                end
            catch ME
                skipped(end+1) = skip("the recording", ME);
            end
            if isfile(ds.BinFile)
                try
                    S(end+1) = EphysTraceSource.binFile(ds);
                catch ME
                    skipped(end+1) = skip(ds.BinFile, ME);
                end
            end
            out = opts.Outputs;
            if isempty(out)
                out = ds.outputs();
            end
            for type = DatasetOutputs.SignalTypes
                f = out.signalFile(type);
                if isempty(f); continue; end
                try
                    S(end+1) = EphysTraceSource.signal(f, type, Dataset=ds); %#ok<AGROW>
                catch ME
                    skipped(end+1) = skip(f + " (" + type + ")", ME); %#ok<AGROW>
                end
            end
            if nargout < 2
                for m = skipped
                    warning('EphysTraceSource:Skipped', '%s', m);
                end
            end
        end

        function src = recording(ds, opts)
            %recording  The dataset's recording, read through its reader.
            arguments
                ds (1,1) EphysDataset
                opts.Reference (1,1) string = "pipeline"
            end
            if isnan(ds.Fs) || isempty(ds.PerFile)
                ds.refreshMetadata();
            end
            src = EphysTraceSource();
            src.Kind = "recording";
            src.Name = "Recording";
            src.Dataset = ds;
            src.Fs = ds.Fs;
            src.NumSamples = ds.NumSamples;
            src.NumChannels = ds.NumChannels;
            src.ChannelNames = channelNames(ds.ChannelNames, ds.NumChannels);
            src.RecordingChannels = 1:ds.NumChannels;
            src.Reference = opts.Reference;
            src.Note = "the recording as read by every step";
            if ~ds.supportsRandomAccess()
                plan = ds.streamPlan();
                ns = [plan.nSamples];
                ns(~isfinite(ns)) = 0;
                src.Plan = plan;
                src.PlanStarts = [0, cumsum(ns)];
            end
        end

        function src = binFile(target)
            %binFile  The int16 .bin the Sorting step wrote, or any toBin .bin.
            %   binFile(DS) reads DS.BinFile; binFile(FILE) a .bin file. The
            %   JSON sidecar (<file>.json) gives the channel count, rate,
            %   type and scale; without one they come from the dataset.
            ds = [];
            if isa(target, 'EphysDataset')
                ds = target;
                file = string(ds.BinFile);
            else
                file = string(target);
            end
            if ~isfile(file)
                error('EphysTraceSource:NoFile', 'No .bin file at %s.', file);
            end
            [p, stem] = fileparts(file);
            meta = struct();
            side = fullfile(p, stem + ".json");
            if isfile(side)
                m = readJsonFile(side, ErrorOnFail=false);
                if isstruct(m); meta = m; end
            end
            nChan = field(meta, 'n_chan_bin', NaN);
            fs = field(meta, 'fs', NaN);
            dtype = string(field(meta, 'dtype', "int16"));
            scale = field(meta, 'scale', NaN);
            offset = field(meta, 'offset', 0);
            if ~isempty(ds)
                if isnan(ds.Fs); ds.refreshMetadata(); end
                if isnan(nChan); nChan = ds.NumChannels; end
                if isnan(fs); fs = ds.Fs; end
                if isnan(scale); scale = ds.binScale(dtype); end
            end
            if ~(nChan >= 1 && fs > 0 && scale ~= 0)
                error('EphysTraceSource:BinLayout', ...
                    'The channel count, rate or scale of %s is unknown (no JSON sidecar and no dataset).', file);
            end
            bytes = bytesOf(dtype);
            info = dir(file);
            src = EphysTraceSource();
            src.Kind = "bin";
            src.Name = "Sorting .bin";
            src.File = file;
            src.Dataset = ds;
            src.Fs = fs;
            src.NumChannels = nChan;
            src.NumSamples = floor(info.bytes / (bytes * nChan));
            src.RecordingChannels = 1:nChan;
            names = string.empty(1, 0);
            if ~isempty(ds) && ds.NumChannels == nChan; names = ds.ChannelNames; end
            src.ChannelNames = channelNames(names, nChan);
            src.Bin = struct('dtype', dtype, 'bytes', bytes, 'scale', scale, 'offset', offset);
            src.Note = binNote(meta);
        end

        function src = signal(file, type, opts)
            %signal  Derived signal TYPE ("LFP" | "MUA" | "SPIKE" | "AUX" | "CSD") of an extract file.
            %   Dataset=DS names the channels as DS does when the file has no labels.
            %   The columns of an LFP, MUA or SPIKE are amplifier channels
            %   named by info.labels; those of an AUX its inputs
            %   (info.AUX.labels, volts); those of the CSD its points:
            %   named by info.CSD.labels, in info.CSD.units (uA/mm^3),
            %   RecordingChannels the channel under each point
            %   (info.CSD.points.channel: NaN between sites) and Geometry
            %   their shank and place (info.CSD.points). Error
            %   EphysTraceSource:NoSignal when the file holds no such signal
            %   (an extract without Y.CSD has no info.CSD).
            arguments
                file (1,1) string
                type (1,1) string {mustBeMember(type, ["LFP" "MUA" "SPIKE" "AUX" "CSD"])}
                opts.Dataset = []
            end
            if ~isfile(file)
                error('EphysTraceSource:NoFile', 'No extract file at %s.', file);
            end
            I = load(file, 'info');
            if ~isfield(I, 'info') || ~isfield(I.info, type) || ~isfield(I.info.(type), 'Fs')
                error('EphysTraceSource:NoSignal', '%s holds no %s signal.', file, type);
            end
            info = I.info;
            src = EphysTraceSource();
            src.Kind = "signal";
            src.Name = type;
            src.File = file;
            src.SignalType = type;
            src.Dataset = opts.Dataset;
            src.Fs = double(info.(type).Fs);
            h5 = "/Y/" + type;
            nRows = NaN; nCols = NaN;
            if isHDF5(file)
                try
                    D = h5info(file, h5);
                    sz = double(D.Dataspace.Size);   % as h5read returns it: [rows cols]
                    nRows = sz(1);
                    nCols = 1;
                    if numel(sz) > 1; nCols = sz(2); end
                    src.H5Path = h5;
                catch
                end
            end
            if src.H5Path == ""
                W = whos('-file', file, 'Y');
                if isempty(W)
                    error('EphysTraceSource:NoSignal', '%s holds no Y variable.', file);
                end
                src.Loaded = [];      % loaded at the first read
            end
            if isnan(nRows)
                nRows = field(info.(type), 'nSamples', NaN);
                if isnan(nRows)       % an old file: load the signal to size it
                    Y = load(file, 'Y');
                    src.Loaded = single(Y.Y.(type));
                    nRows = size(src.Loaded, 1);
                    nCols = size(src.Loaded, 2);
                end
            end
            src.NumSamples = nRows;
            if type == "AUX"
                labels = string(field(info.AUX, 'labels', strings(0, 1)));
                src.Units = "V";
                src.Note = "auxiliary inputs (volts)";
            elseif type == "CSD"
                labels = string(field(info.CSD, 'labels', strings(0, 1)));
                src.Units = string(field(info.CSD, 'units', "uA/mm^3"));
                src.Note = signalNote(info, type);
            else
                labels = string(field(info, 'labels', strings(0, 1)));
                src.Note = signalNote(info, type);
            end
            if isnan(nCols); nCols = numel(labels); end
            if isnan(nCols) || nCols == 0
                Y = load(file, 'Y');
                src.Loaded = single(Y.Y.(type));
                nCols = size(src.Loaded, 2);
            end
            src.NumChannels = nCols;
            src.ChannelNames = channelNames(reshape(labels, 1, []), nCols);
            if type == "AUX"
                src.RecordingChannels = NaN(1, nCols);
            elseif type == "CSD"
                src.RecordingChannels = reshape(recordingChannels(info, nCols, "CSD"), 1, []);
                src.Geometry = csdGeometry(info.CSD, nCols);
            else
                src.RecordingChannels = amplifierChannels(info, nCols);
            end
        end

        function src = components(ds, st)
            %components  The activity of each component of the ICA model ST of dataset DS, one column each.
            %   SRC = EphysTraceSource.components(DS) takes DS.ICAState;
            %   components(DS, ST) the model ST (EphysDataset.prepareICA's
            %   state: U [nComp x nFitted], A [nFitted x nComp], mean [1 x
            %   nFitted], channels, the recording channels of U's columns,
            %   and key), e.g. the one the ICA components window shows.
            %   Column k ("IC<k>", microvolts) is component k's contribution
            %   to the fitted channels as its RMS across them, signed: the
            %   recording as stored less the mean, times U.' .* g, g =
            %   sqrt(mean(A.^2, 1)) (for a model fitted shank by shank,
            %   ST.group: the mean over the component's own shank's
            %   channels, its weight being 0 off them). Nothing is fitted or read here. Error
            %   EphysTraceSource:NoRandomAccess when DS's reader cannot read
            %   a window of the recording, EphysTraceSource:NoModel when ST
            %   is not such a model of DS's channels.
            arguments
                ds (1,1) EphysDataset
                st = ds.ICAState
            end
            if isnan(ds.Fs) || isempty(ds.PerFile)
                ds.refreshMetadata();
            end
            if ~ds.supportsRandomAccess()
                error('EphysTraceSource:NoRandomAccess', ...
                    'The ICA components of %s cannot be read: its reader cannot read a window of the recording.', ds.Name);
            end
            if ~(isstruct(st) && isscalar(st) && all(isfield(st, {'U', 'A', 'channels', 'key'})) && ~isempty(st.key))
                error('EphysTraceSource:NoModel', '%s has no ICA model (EphysDataset.prepareICA''s state) to read the components of.', ds.Name);
            end
            U = double(st.U);
            A = double(st.A);
            ch = reshape(double(st.channels), 1, []);
            [nComp, nFit] = size(U);
            if nComp < 1 || nFit < 1 || ~isequal(size(A), [nFit nComp]) || numel(ch) ~= nFit ...
                    || any(ch < 1 | ch > ds.NumChannels | ch ~= round(ch))
                error('EphysTraceSource:NoModel', ['The ICA model given for %s is not one of its channels: U %s, A %s, ' ...
                    '%d channel(s) fitted of %d.'], ds.Name, mat2str(size(U)), mat2str(size(A)), numel(ch), ds.NumChannels);
            end
            mu = zeros(1, nFit);
            if isfield(st, 'mean') && numel(st.mean) == nFit
                mu = reshape(double(st.mean), 1, []);
            end
            g = sqrt(mean(A .^ 2, 1));                % each component's RMS weight across the fitted channels
            if isfield(st, 'group') && isfield(st, 'channelGroup') && numel(st.group) == nComp ...
                    && numel(st.channelGroup) == nFit   % fitted shank by shank: across its own shank's channels
                nIn = accumarray(reshape(double(st.channelGroup), [], 1), 1);
                g = sqrt(sum(A .^ 2, 1) ./ reshape(nIn(double(st.group)), 1, []));
            end
            key = string(st.key);
            src = EphysTraceSource();
            src.Kind = "components";
            src.Name = "ICA components";
            src.Dataset = ds;
            src.Fs = ds.Fs;
            src.NumSamples = ds.NumSamples;
            src.NumChannels = nComp;
            src.ChannelNames = compose("IC%d", 1:nComp);
            src.RecordingChannels = NaN(1, nComp);
            src.Units = "uV";
            src.Reference = "none";                   % read as stored
            src.Note = "each ICA component's contribution, its RMS over the channels fitted, from the recording as the model was fitted on it";
            src.Model = struct('key', key(1), 'nFitted', nFit, 'channels', ch, 'mean', single(mu), ...
                'W', single(U.' .* g));
        end
    end

    methods (Access = private)
        function X = readRecording(obj, r0, n)
            d = obj.Dataset;
            ref = obj.Reference == "pipeline";
            if isempty(obj.Plan)
                X = single(d.readWindowUV(r0, n, Reference=ref));
                return
            end
            X = zeros(n, obj.NumChannels, 'single');
            starts = obj.PlanStarts;
            first = find(starts(1:end-1) <= r0, 1, 'last');
            last = find(starts(1:end-1) < r0 + n, 1, 'last');
            for i = first:last
                C = chunk(obj, i);
                a = max(r0, starts(i));
                b = min(r0 + n, starts(i) + size(C, 1));
                if b > a
                    X(a - r0 + 1 : b - r0, :) = C(a - starts(i) + 1 : b - starts(i), :);
                end
            end
        end

        function C = chunk(obj, i)
            % Chunk I of the stream plan as single, from memory when it was read lately.
            for j = numel(obj.Chunks):-1:1
                if obj.Chunks(j).index == i && obj.Chunks(j).key == obj.key()
                    c = obj.Chunks(j);
                    obj.Chunks(j) = [];
                    obj.Chunks(end+1) = c;     % most recent last
                    C = c.X;
                    return
                end
            end
            C = single(obj.Dataset.readChunkUV(obj.Plan(i), Reference=obj.Reference == "pipeline"));
            obj.Chunks(end+1) = struct('index', i, 'key', obj.key(), 'X', C);
            % Keep the latest chunks within the budget (at least the two newest,
            % so a window across a chunk boundary is not read twice).
            while numel(obj.Chunks) > 2 && sum(arrayfun(@(c) numel(c.X) * 4, obj.Chunks)) > obj.ChunkCacheBytes
                obj.Chunks(1) = [];
            end
        end

        function X = readComponents(obj, r0, n)
            % The components' activity over rows r0 .. r0+n-1: the recording
            % as the model was fitted on it (the steps placed before ICA; as
            % stored when none acts) in pieces of at most
            % ReadValues samples x recording channels, each reduced to the
            % components at once.
            d = obj.Dataset;
            M = obj.Model;
            X = zeros(n, obj.NumChannels, 'single');
            rows = max(1, floor(obj.ReadValues / max(1, d.NumChannels)));
            for a = 0:rows:n - 1
                k = min(rows, n - a);
                R = d.readWindowUV(r0 + a, k, Until="ICA");   % the steps before ICA (DenoiseOrder), as the fit sample
                if size(R, 1) ~= k
                    error('EphysTraceSource:Short', 'Only %d of %d rows could be read from %s.', ...
                        size(R, 1), k, d.Name);
                end
                X(a + (1:k), :) = (single(R(:, M.channels)) - M.mean) * M.W;
            end
        end

        function X = readBin(obj, r0, n)
            % Read in the stored type and convert once: several times faster
            % than fread converting as it reads.
            b = obj.Bin;
            X = single(readBinRaw(obj, r0, n).');
            if b.offset ~= 0
                X = X - single(b.offset);
            end
            X = X * single(1 / b.scale);
        end

        function raw = readBinRaw(obj, r0, n)
            % Rows r0 .. r0+n-1 of the .bin as stored, [nChan x n].
            b = obj.Bin;
            fid = fopen(obj.File, 'r', 'ieee-le');
            if fid < 0
                error('EphysTraceSource:Open', 'Could not open %s.', obj.File);
            end
            closer = onCleanup(@() fclose(fid));
            fseek(fid, r0 * obj.NumChannels * b.bytes, 'bof');
            raw = fread(fid, [obj.NumChannels, n], char("*" + b.dtype));
            if size(raw, 2) < n
                error('EphysTraceSource:Short', 'Only %d of %d rows could be read from %s.', ...
                    size(raw, 2), n, obj.File);
            end
        end

        function X = readSignal(obj, r0, n)
            if obj.H5Path ~= ""
                X = h5read(obj.File, obj.H5Path, [r0 + 1, 1], [n, obj.NumChannels]);
                X = single(X);
                return
            end
            if isempty(obj.Loaded)
                Y = load(obj.File, 'Y');
                obj.Loaded = single(Y.Y.(obj.SignalType));
            end
            X = obj.Loaded(r0 + 1 : r0 + n, :);
        end
    end
end


function v = field(s, name, default)
% S.NAME when it is there and not empty, else DEFAULT.
v = default;
if isstruct(s) && isfield(s, name) && ~isempty(s.(name))
    v = s.(name);
    if isnumeric(default) && ~isnumeric(v); v = default; end
end
end


function r = readerChoice(d)
% The reader options of dataset D that decide which samples its reader reads
% or their scale, and that its files do not tell (a TDT block lists every
% store's files, an NWB file holds every stream): a struct of those that are
% set, with no fields while they are at their defaults or D's format has none.
r = struct();
if d.RecordingFormat == "tdt"
    o = EphysReader.readerOptions(d.ReaderOptions, 'TDT');
    names = "Stream";
    gain = double(field(o, 'GainToMicrovolts', NaN));
    if ~all(isnan(gain)); r.GainToMicrovolts = gain; end
elseif startsWith(d.RecordingFormat, "openephys")
    o = EphysReader.readerOptions(d.ReaderOptions, 'OpenEphys');
    names = ["RecordNode" "Stream"];
else
    return
end
for n = names
    v = string(field(o, n, ""));
    if any(v ~= ""); r.(n) = v; end
end
end


function k = readerKey(d)
% readerChoice as the end of a key: "" while there is none.
k = "";
r = readerChoice(d);
if ~isempty(fieldnames(r))
    k = "|reader:" + string(jsonencode(r));
end
end


function S = fileStamps(files)
% Name, bytes and modified time (whole seconds) of each of FILES; a file
% that is not there has bytes -1.
files = reshape(string(files), 1, []);
S = struct('name', cellstr(files), 'bytes', -1, 'modified', 0);
for k = 1:numel(files)
    f = dir(files(k));
    if isscalar(f)
        S(k).bytes = f.bytes;
        S(k).modified = round(f.datenum * 86400);
    end
end
end


function names = channelNames(names, n)
% N channel names: NAMES when there are N of them, else "ch1".."chN".
names = reshape(string(names), 1, []);
if numel(names) ~= n || any(names == "")
    names = compose("ch%d", 1:n);
end
end


function b = bytesOf(dtype)
switch dtype
    case {"int16", "uint16"}, b = 2;
    case {"int32", "uint32", "single", "float32"}, b = 4;
    case {"double", "float64"}, b = 8;
    otherwise
        error('EphysTraceSource:Dtype', 'Unsupported .bin data type "%s".', dtype);
end
end


function tf = isHDF5(file)
% True for a -v7.3 MAT-file (an HDF5 file with a MATLAB header).
tf = false;
fid = fopen(file, 'r');
if fid < 0; return; end
hdr = fread(fid, 19, '*char').';
fclose(fid);
tf = startsWith(hdr, 'MATLAB 7.3');
end


function G = csdGeometry(csd, nCols)
% The shank and place of each of the CSD's NCOLS points (info.CSD.points):
% a struct of 1 x NCOLS rows (shank, x_um, y_um, depth_mm), or [] when the
% file holds no points that fit.
G = [];
if ~(isstruct(csd) && isfield(csd, 'points') && isstruct(csd.points))
    return
end
p = csd.points;
names = ["shank" "x_um" "y_um" "depth_mm"];
if ~all(isfield(p, names)) || any(arrayfun(@(n) numel(p.(n)) ~= nCols, names))
    return
end
G = struct();
for n = names
    G.(n) = reshape(double(p.(n)), 1, []);
end
end


function ch = amplifierChannels(info, nCols)
% The recording channel of each amplifier column: keepAmpChannels, then channelRemap
% (EphysDataset.deriveSignals), else 1..nCols (the CSD's: recordingChannels).
ch = 1:nCols;
if ~isfield(info, 'importOptions') || ~isstruct(info.importOptions); return; end
o = info.importOptions;
keep = [];
if isfield(o, 'keepAmpChannels'); keep = double(o.keepAmpChannels(:).'); end
remap = [];
if isfield(o, 'channelRemap'); remap = double(o.channelRemap(:).'); end
if isempty(keep)
    keep = 1:max([nCols, remap]);
end
if ~isempty(remap) && all(remap <= numel(keep))
    keep = keep(remap);
end
if numel(keep) == nCols
    ch = keep;
end
end


function s = binNote(meta)
% What was done to the .bin's samples, from its sidecar.
parts = "what Kilosort4 sorted";
if isfield(meta, 'reference') && isstruct(meta.reference) && isfield(meta.reference, 'local') ...
        && ~isempty(meta.reference.local)
    parts(end+1) = "local reference";
end
if isfield(meta, 'reference') && isstruct(meta.reference) && isfield(meta.reference, 'mode')
    mode = string(meta.reference.mode);
    if mode == "car"
        parts(end+1) = "common average reference";
    elseif mode == "cmr"
        parts(end+1) = "common median reference";
    end
end
if isfield(meta, 'artifact_fill')
    parts(end+1) = "artifact periods filled (" + string(meta.artifact_fill) + ")";
end
s = strjoin(parts, "; ");
end


function s = signalNote(info, type)
% What the derived signal is: its band, its reference and the artifact erase.
parts = strings(1, 0);
if type == "CSD"
    parts(end+1) = csdNote(info.CSD);
end
band = [];
if isfield(info, type) && isfield(info.(type), 'bpLoHi'); band = double(info.(type).bpLoHi); end
if numel(band) == 2
    if band(1) > 0 && isfinite(band(2))
        parts(end+1) = sprintf("%g-%g Hz", band(1), band(2));
    elseif band(1) > 0
        parts(end+1) = sprintf("above %g Hz", band(1));
    elseif isfinite(band(2))
        parts(end+1) = sprintf("below %g Hz", band(2));
    else
        parts(end+1) = "broadband";
    end
end
if type == "MUA" && isfield(info.MUA, 'IntegrationHz') && ~isempty(info.MUA.IntegrationHz)
    parts(end+1) = sprintf("rectified, smoothed below %g Hz", info.MUA.IntegrationHz);
end
if isfield(info, 'reference') && isstruct(info.reference) && isfield(info.reference, 'signals') ...
        && any(string(info.reference.signals) == type) && isfield(info.reference, 'mode')
    if isfield(info.reference, 'local') && ~isempty(info.reference.local)
        parts(end+1) = "local referenced";
    end
    if string(info.reference.mode) ~= "none"
        parts(end+1) = upper(string(info.reference.mode)) + " referenced";
    end
end
if isfield(info, 'artifacts') && isstruct(info.artifacts) && isfield(info.artifacts, 'intervals') ...
        && ~isempty(info.artifacts.intervals)
    parts(end+1) = sprintf("%d artifact period(s) erased", size(info.artifacts.intervals, 1));
end
s = strjoin(parts, "; ");
end


function s = csdNote(csd)
% What the CSD is: its unit, its method and where it is estimated.
how = "";
method = lower(string(field(csd, 'method', "")));
switch method
    case ""
    case "kcsd",     how = "kCSD";
    case "standard", how = "standard iCSD";
    otherwise,       how = method + " iCSD";
end
if how ~= "" && string(field(csd, 'layout', "1d")) == "2d"
    how = how + " (2-D)";
end
where = "";
switch string(field(csd, 'grid', ""))
    case "sites"
        where = "at the electrode sites";
    case "step"
        % the step each column used (the request, or the column's own spacing when that is smaller), not the request
        steps = double.empty(1, 0);
        if isfield(csd, 'columns') && isstruct(csd.columns) && isfield(csd.columns, 'step_um')
            steps = reshape(double([csd.columns.step_um]), 1, []);
            steps = steps(isfinite(steps));
        end
        where = "on a depth grid";
        if ~isempty(steps) && max(steps) - min(steps) < 1e-6
            where = sprintf("every %g um", steps(1));
        elseif ~isempty(steps)
            where = sprintf("every %g to %g um (by column)", min(steps), max(steps));
        end
end
s = "current source density in " + string(field(csd, 'units', "uA/mm^3")) + ", positive = source";
bits = [how, where];
bits = bits(bits ~= "");
if ~isempty(bits)
    s = s + ": " + strjoin(bits, " ");
end
nBad = badPoints(csd);
if nBad == 1
    s = s + "; 1 point estimated at a bad channel's site";
elseif nBad > 1
    s = s + sprintf("; %d points estimated at bad channels' sites", nBad);
end
end


function n = badPoints(csd)
% How many of the CSD's points sit at the site of a bad channel (a column's `bad`, which a file
% written before it existed lacks: 0). Only the "sites" grid has points at sites.
n = 0;
if ~(isfield(csd, 'grid') && string(csd.grid) == "sites" && isfield(csd, 'columns') && isstruct(csd.columns) ...
        && isfield(csd.columns, 'bad') && isfield(csd, 'points') && isstruct(csd.points) && isfield(csd.points, 'channel'))
    return
end
bad = [];
for k = 1:numel(csd.columns)
    bad = [bad, reshape(double(csd.columns(k).bad), 1, [])]; %#ok<AGROW>
end
n = nnz(ismember(double(csd.points.channel(:)), bad));
end
