classdef DatasetOutputs < handle & matlab.mixin.CustomDisplay
    % DatasetOutputs  One dataset's processed files, found once and loaded on demand.
    %   A DatasetOutputs keeps track of every file the pipeline writes for one
    %   dataset -- derived signals, spikes, the NWB export, sorted units, the
    %   Epsych2 behavior session, the manifest and the artifact cache --
    %   wherever they live, and loads each one only when its property is read:
    %
    %     out = ds.outputs();                  % from an EphysDataset
    %     out = DatasetOutputs("D:\out\subj1_day1");   % or from a folder alone
    %     S   = out.Extract;                   % loads <Name>_extract.mat
    %     lfp = out.LFP;                       % only the file holding LFP
    %     u   = out.Units;                     % Kilosort4 / phy sorted units
    %
    %   Nothing is read from the recording itself, so analysis scripts work on
    %   a machine that only has the processed files.
    %
    %   Discovery
    %   ---------
    %   refresh() lists the *.mat files under the search roots whose names
    %   start with Name (followed by "_", "-", "." or a space) and classifies
    %   each one by the variables it holds, not by its suffix, so configured
    %   Signals/Spikes suffixes and output folders are found too:
    %     extract    Y + info                     (toMat; the Signals step)
    %     spikes     detected + conversion (spikesToMat)
    %     behavior   behavior + conversion         (behaviorToMat)
    %   and each *.nwb named like the dataset by the JSON in its
    %   /general/notes:
    %     nwb        notes.tool EphysDataset.exportNWB  (exportNWB)
    %   A file whose provenance (conversion struct, an .nwb's notes) names another
    %   dataset is skipped and listed in Foreign: another dataset name, or -
    %   built from a dataset - another recording folder (sourceFolder, see
    %   EphysDataset.isOwnSource), so of two recordings with the same name
    %   (mouse1/rec, mouse2/rec) neither picks up the other's files.
    %   <Name>_manifest.json and <Name>_artifacts.json are found by name; the
    %   manifest also in the recording folder the files' provenance names
    %   (sourceFolder), so a folder of outputs alone has its tags.
    %   When several files of one kind exist, the newest wins; every
    %   candidate is listed in Candidates. A -v7.3 .mat is read for its
    %   HDF5 root group's names only (whos sizes every variable, ~10 times
    %   slower over a network share), and what was read from each file is
    %   kept on this machine (OutputFileIndex, by path, size and
    %   modification time), so a later refresh opens only new or changed
    %   files.
    %
    %   Search roots: the dataset's outputFolder() and Folder (or FOLDER when
    %   constructed from a folder), plus SearchDirs, recursively unless
    %   Recursive=false. Sorted units come from the dataset's
    %   sortingResultsDir(), else the manifest's sorting.results_dir, else the
    %   standard kilosort4 layouts under the roots; a hand-picked folder (the
    %   dataset's SortingDir, or "manual" in the manifest) is kept even while
    %   it is not there, so no other sort is used instead. BehaviorFile is the
    %   <Name>_behavior.mat file; until one has been written it falls back to
    %   the associated Epsych2 session (the dataset's BehaviorFile, else the
    %   manifest's behavior.file), which loads into the same struct.
    %
    %   The lab database: with it on here (labclient.Settings), a kind the roots
    %   hold nothing of, whose step the manifest records (it was made, and
    %   has gone from here), is looked for in the output folders the
    %   database names for the dataset's session (its session file's id;
    %   LabLocator.sessionFiles), by the same rules: the name, the Foreign
    %   checks. pathSource is then "database". A file there whose size is
    %   not the one the database registered warns
    %   (DatasetOutputs:DatabaseSize). The database is asked at most once a
    %   refresh, for 2 s at most; while it does not answer, nothing is added.
    %
    %   Manual paths
    %   ------------
    %   The path properties (ExtractFiles, SpikesFile, NWBFile, SortingDir,
    %   BehaviorFile, ManifestFile, ArtifactsFile)
    %   always return the path in effect. Assigning one pins it; assigning ""
    %   returns it to discovery. pathSource(kind) says which applies.
    %
    %     out.SpikesFile = "E:\shared\subj1_day1_spk.mat";
    %     out.SortingDir = "E:\curated\subj1_day1";
    %
    %   Loading
    %   -------
    %     Extract      all signal files merged into one toMat-shaped struct
    %                  (Y, info, events, behavior, conversion); newer files win
    %     LFP, MUA, SPIKE, AUX, CSD   the toMat-shaped struct of the file
    %                  holding that signal, with Y / info trimmed to it (a
    %                  file made before the CSD existed has no Y.CSD: it
    %                  holds no CSD)
    %     Spikes       the file's variables as a struct
    %     NWB         file and notes (the decoded JSON the exporter records:
    %                  dataset, sources, provenance); read the data itself
    %                  with pynwb or MatNWB (see EphysDataset.exportNWB)
    %     Units        readSortedUnits (with a dataset) / readPhyUnits defaults
    %     Behavior     trials, info, meta, file, subject, startTime, nTrials
    %                  (the EphysDataset.behaviorStruct shape), from
    %                  <Name>_behavior.mat or the Epsych2 session itself
    %     Manifest, Artifacts   the decoded JSON
    %   Reading a property whose file is missing raises DatasetOutputs:Missing;
    %   has(kind) checks first. load(kind, vars...) loads selected variables
    %   only, readUnits(Name=Value) forwards unit-reading options,
    %   readWaveforms(unitId) cuts a sorted unit's spikes from the sorted
    %   data, resampled(signal, rate, cols) brings a signal's columns to
    %   a lower rate, anti-aliased (resampleSignal), and prepared(signal,
    %   cols, Rate=, Filter=) also filters them (SignalFilter).
    %   Set CacheData=true to keep loaded data in memory, resampled and
    %   filtered columns too (clearCache frees it).
    %
    %   What CacheData keeps, by kind ("extract", "LFP", "MUA", "SPIKE",
    %   "AUX", "CSD", "spikes", "sorting", "behavior", "manifest", "artifacts",
    %   "nwb"; a signal's resampled and filtered columns count as that
    %   signal, a unit's waveforms as "sorting"):
    %     clearCache(out)            drop all of it
    %     clearCache(out, KINDS)     drop only those kinds (e.g. "manifest"
    %                                after a tag edit, so the signals stay)
    %     N = cacheBytes(out, KINDS) the bytes it holds (of KINDS; all
    %                                without), as whos counts them
    %     adoptCache(out, OTHER, Except=KINDS)   take what another
    %                                DatasetOutputs of the same files keeps
    %                                (a new scan of an unchanged dataset)
    %     V = remember(out, KIND, ID, FN)   FN()'s value kept under KIND
    %                                and ID (a value computed from the
    %                                files, such as units with their
    %                                quality metrics)
    %
    %   Reads, the read ledger: every file a load (or readUnits: the sort's
    %   result files; readWaveforms: the sorted data file) read since
    %   clearReads(out), with its size and time as
    %   first read, cached reads included. EphysAnalysisRunner.run clears it
    %   at each run and gives what it holds to the lab database as the
    %   run's inputs (LabCapture.analysisRun). The manifest is left out.
    %
    %   See also EphysDataset.outputs, EphysPipeline.outputsFor, DatasetTracker,
    %   EphysDataset.toMat, EphysDataset.spikesToMat, EphysDataset.behaviorToMat,
    %   EphysDataset.exportNWB.

    properties
        Name       (1,1) string = ""      % dataset name; files must start with it
        Folder     (1,1) string = ""      % search root when not built from a dataset
        SearchDirs (1,:) string = string.empty(1,0)  % extra folders to search
        Recursive  (1,1) logical = true   % search sub-folders of every root
        CacheData  (1,1) logical = false  % keep loaded data in memory
    end

    properties (SetAccess = protected)
        Dataset = []                      % the EphysDataset, when built from one
        Candidates table = DatasetOutputs.emptyCandidates()  % every file found
        Foreign (:,1) string = strings(0, 1)  % files named like this dataset's whose provenance names another
        LastRefreshed datetime = NaT
        % The files the loads read since clearReads (path, bytes, mtime as
        % first read): the read ledger, a run's inputs for the lab database
        Reads table = table(strings(0, 1), zeros(0, 1), strings(0, 1), 'VariableNames', {'path', 'bytes', 'mtime'})
    end

    properties (Dependent)
        % Paths in effect. Assign to pin; assign "" to use discovery again.
        ExtractFiles    % derived-signal .mat file(s), newest first
        SpikesFile      % spikesToMat output
        NWBFile        % exportNWB output (<Name>.nwb)
        SortingDir      % Kilosort4 / phy results folder
        BehaviorFile    % <Name>_behavior.mat, else the Epsych2 session .mat
        ManifestFile    % <Name>_manifest.json
        ArtifactsFile   % <Name>_artifacts.json
    end

    properties (Dependent, SetAccess = private)
        % Data, loaded from the files above each time it is read.
        Extract
        LFP
        MUA
        SPIKE
        AUX
        CSD
        Spikes
        Units
        NWB
        Behavior
        Manifest
        Artifacts
        Roots           % folders searched by refresh()
    end

    properties (Constant)
        Kinds = ["extract" "spikes" "nwb" "sorting" "behavior" "manifest" "artifacts"]
        % The Signals step's signal types, in the order of its files: the
        % one list of them (EphysDataset.deriveSignals, toMat,
        % EphysPipelineConfig.signalTypes, ...)
        SignalTypes = ["LFP" "MUA" "SPIKE" "AUX" "CSD"]
    end

    properties (Constant, Access = private)
        PathProps = ["ExtractFiles" "SpikesFile" "NWBFile" "SortingDir" "BehaviorFile" "ManifestFile" "ArtifactsFile"]
    end

    properties (Access = private)
        Pinned = struct('extract', string.empty(1,0), 'spikes', string.empty(1,0), ...
            'nwb', string.empty(1,0), ...
            'sorting', string.empty(1,0), 'behavior', string.empty(1,0), ...
            'manifest', string.empty(1,0), 'artifacts', string.empty(1,0))
        Cache = []
        InfoSignals = []   % combined extract file -> the signal types its info holds (signalFile)
        Filtered (1,:) string = strings(1, 0)   % the filtered columns kept (prepared): their key bases, the least recently used first
        ReadDirs (1,:) string = strings(1, 0)   % the sort folders the read ledger lists already (pathKey)
        % What the lab database said, until the next refresh (askDatabase)
        DbAsked (1,:) string = strings(1, 0)     % the kinds it was asked for
        DbKnown (1,1) logical = false            % DbDirs and DbTable are its answer
        DbDirs (1,:) string = strings(1, 0)      % the session's output folders it named, other than the roots
        DbTable = []                             % its files there (LabLocator.sessionFiles)
        DbFiles (1,:) string = strings(1, 0)     % the candidates found in DbDirs (pathKey)
        DbFound (1,:) string = strings(1, 0)     % the same, as found
        DbSortingDir (1,1) string = ""           % the sort found in DbDirs
    end

    properties (Constant)
        MaxFiltered = 6   % prepared keeps the filtered columns of this many filter chains (signal, rate, filters) at most
    end

    methods
        function obj = DatasetOutputs(source, opts)
            %DatasetOutputs  Track the processed files of a dataset or a folder.
            %   out = DatasetOutputs(ds)        an EphysDataset
            %   out = DatasetOutputs(folder)    a folder holding the outputs
            %   out = DatasetOutputs()          empty; set Name/Folder, then refresh
            %   Options: Name (default ds.Name, or the folder's name: the
            %   dataset <name> of a version folder <name>_v<n> holding its
            %   outputs, see EphysProject.outputFolderName), SearchDirs,
            %   Recursive, CacheData, AutoRefresh (default true).
            arguments
                source = []
                opts.Name (1,1) string = ""
                opts.SearchDirs (1,:) string = string.empty(1,0)
                opts.Recursive (1,1) logical = true
                opts.CacheData (1,1) logical = false
                opts.AutoRefresh (1,1) logical = true
            end
            obj.Cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.InfoSignals = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.SearchDirs = opts.SearchDirs;
            obj.Recursive  = opts.Recursive;
            obj.CacheData  = opts.CacheData;
            obj.Name       = opts.Name;
            if isempty(source) || ((isstring(source) || ischar(source)) && strlength(string(source)) == 0)
                return
            end
            if isa(source, 'EphysDataset')
                obj.Dataset = source;
                if obj.Name == ""; obj.Name = source.Name; end
            elseif isstring(source) || ischar(source)
                folder = string(source);
                if ~isfolder(folder)
                    error('DatasetOutputs:NoFolder', 'Folder does not exist: %s', folder);
                end
                obj.Folder = folder;
                if obj.Name == ""
                    obj.Name = EphysProject.outputFolderName(folder);   % the leaf; <name> of a version folder <name>_v<n>
                end
            else
                error('DatasetOutputs:Source', 'Source must be an EphysDataset or a folder.');
            end
            if opts.AutoRefresh
                obj.refresh();
            end
        end

        function refresh(obj)
            %refresh  Re-scan the search roots and clear any cached data.
            if obj.Name == ""
                error('DatasetOutputs:NoName', 'Set Name before refreshing.');
            end
            obj.clearCache();
            remove(obj.InfoSignals, keys(obj.InfoSignals));
            obj.resetDatabase();
            [T, foreign, sources] = obj.scanFolders(obj.Roots, "");
            % The manifest beside the recording these files were made from
            % (their provenance's sourceFolder), so a folder of outputs
            % alone (an OutputRoot opened without the recording root) still
            % has the dataset's tags and associations; the newest wins.
            T = [T; sourceManifests(obj.Name, sources)];
            OutputFileIndex.save();   % what was read from the files, for the next scan
            [~, keep] = unique(lower(T.File), 'stable');
            T = T(keep, :);
            obj.Candidates = sortrows(T, 'Modified', 'descend');
            [~, keep] = unique(lower(foreign), 'stable');
            obj.Foreign = foreign(keep);
            obj.LastRefreshed = datetime('now');
        end

        function tf = has(obj, kind)
            %has  True when the file (or folder) for KIND exists.
            %   KIND: "extract" | "spikes" | "nwb" | "sorting" | "behavior" |
            %   "manifest" | "artifacts" | "LFP" | "MUA" | "SPIKE" | "AUX" |
            %   "CSD" (a signal: a file holds it, signalFile).
            kind = string(kind);
            if ismember(upper(kind), DatasetOutputs.SignalTypes)
                tf = ~isempty(obj.signalFile(upper(kind)));
                return
            end
            f = obj.resolve(kind);
            if isempty(f)
                tf = false;
            elseif DatasetOutputs.checkKind(kind) == "sorting"
                tf = isfile(fullfile(EphysDataset.resolvePhyDir(f), 'params.py'));
            else
                tf = all(isfile(f));
            end
        end

        function f = databaseFiles(obj)
            %databaseFiles  The files found in folders the lab database named since the last refresh (a sort: its folder; 1x0 for none).
            %   Asks nothing: it says what earlier lookups found (the run
            %   record's fromDatabase).
            f = obj.DbFound;
            if obj.DbSortingDir ~= ""; f = [f, obj.DbSortingDir]; end
        end

        function clearReads(obj)
            %clearReads  Start the read ledger again (EphysAnalysisRunner.run does at each run).
            obj.Reads = obj.Reads([], :);
            obj.ReadDirs = strings(1, 0);
        end

        function src = pathSource(obj, kind)
            %pathSource  Where KIND's path comes from.
            %   "manual" (pinned), "discovered" (refresh), "dataset" (the
            %   EphysDataset's association), "manifest", "database" (a folder
            %   the lab database names; see the class help), or "" (none).
            [~, src] = obj.resolve(kind);
        end

        function T = inventory(obj)
            %inventory  One row per kind: path in effect, its source and state.
            kinds = DatasetOutputs.Kinds(:);
            n = numel(kinds);
            Property = DatasetOutputs.PathProps(:);
            Path = strings(n, 1); Source = strings(n, 1);
            Exists = false(n, 1); Bytes = nan(n, 1);
            Modified = NaT(n, 1); NumCandidates = zeros(n, 1);
            for k = 1:n
                [f, Source(k)] = obj.resolve(kinds(k));
                Path(k) = strjoin(f, "; ");
                Exists(k) = obj.has(kinds(k));
                NumCandidates(k) = sum(obj.Candidates.Kind == kinds(k));
                if Exists(k) && kinds(k) ~= "sorting"
                    listing = cellfun(@dir, cellstr(f));
                    Bytes(k) = sum([listing.bytes]);
                    Modified(k) = datetime(max([listing.datenum]), 'ConvertFrom', 'datenum');
                end
            end
            Kind = kinds;
            T = table(Kind, Property, Path, Source, Exists, Bytes, Modified, NumCandidates);
        end

        function S = load(obj, kind, vars)
            %load  Load a kind's data, optionally only some variables.
            %   S = out.load("extract", "info", "events") reads just those
            %   variables. Without VARS it is the same as reading the property
            %   (out.load("LFP") == out.LFP).
            arguments
                obj (1,1) DatasetOutputs
                kind (1,1) string
            end
            arguments (Repeating)
                vars (1,1) string
            end
            vars = [vars{:}];
            if ismember(upper(kind), DatasetOutputs.SignalTypes)
                kind = upper(kind);
                files = obj.signalFile(kind);
            else
                kind = DatasetOutputs.checkKind(kind);
                files = obj.resolve(kind);
            end
            key = char(strjoin([kind, vars, files], "|"));
            obj.noteRead(kind, files);   % read now, or from what an earlier read kept: this data is used
            if obj.CacheData && isKey(obj.Cache, key)
                S = obj.Cache(key);
                return
            end
            if isempty(files) || ~obj.has(kind)
                obj.missing(kind);
            end
            if ismember(kind, DatasetOutputs.SignalTypes)
                kindOf = "signal";
            else
                kindOf = kind;
            end
            switch kindOf
                case "extract"
                    S = [];
                    for f = files
                        T = loadMat(f, vars);
                        if isempty(S); S = T; else; S = mergeExtract(S, T); end
                    end
                case "signal"   % LFP, MUA, SPIKE, AUX, CSD
                    S = trimToSignal(loadMat(files, vars), kind);
                case "spikes"
                    S = loadMat(files, vars);
                case "nwb"
                    S = struct('file', files, 'notes', nwbNotes(files));
                case "sorting"
                    S = obj.readUnits();
                case "behavior"
                    if ismember("behavior", matVars(files))
                        B = load(files, 'behavior');    % <Name>_behavior.mat
                        S = B.behavior;
                    else                                % the Epsych2 session itself
                        [trials, info, meta] = readEpsychSession(files);
                        S = struct('trials', trials, 'info', info, 'meta', meta, 'file', files, ...
                            'subject', meta.subject, 'startTime', meta.startTime, 'nTrials', meta.nTrials);
                    end
                case {"manifest", "artifacts"}
                    S = readJsonFile(files);
            end
            if obj.CacheData
                obj.Cache(key) = S;
            end
        end

        function [units, info] = readUnits(obj, varargin)
            %readUnits  Sorted units from SortingDir with reader options.
            %   [UNITS, INFO] = out.readUnits(Groups=["good" "mua"], ...) takes
            %   the options of EphysDataset.readSortedUnits (with a dataset) or
            %   EphysDataset.readPhyUnits (without one).
            if ~obj.has("sorting")
                obj.missing("sorting");
            end
            d = obj.resolve("sorting");
            obj.noteRead("sorting", d);
            if ~isempty(obj.Dataset)
                [units, info] = obj.Dataset.readSortedUnits('ResultsDir', d, varargin{:});
                return
            end
            [units, info] = EphysDataset.readPhyUnits(d, varargin{:});
        end

        function [W, info] = readWaveforms(obj, unitId, opts)
            %readWaveforms  A sorted unit's spikes on its peak channel, cut from the sorted data.
            %   [W, INFO] = out.readWaveforms(UNITID, MaxSpikes=N) reads at most N
            %   of the spikes of the sorted unit with cluster id UNITID (picked at
            %   random, the same ones each time; default 100) on its peak channel
            %   (units.ksChannel), with EphysDataset.readPhyWaveforms from the data
            %   the sort read: W is [nt x nSpikes] in INFO.units, INFO as
            %   readPhyWaveforms returns it. With CacheData they are kept, so a
            %   redraw does not read them again. readPhyWaveforms' errors pass
            %   through (EphysDataset:readPhyWaveforms:NoDataFile when the sorted
            %   .bin is not there); DatasetOutputs:NoUnit when the sort has no
            %   such unit.
            arguments
                obj (1,1) DatasetOutputs
                unitId (1,1) double
                opts.MaxSpikes (1,1) double {mustBePositive} = 100
            end
            d = obj.resolve("sorting");
            key = char(strjoin(["waveforms" d string(unitId) string(opts.MaxSpikes)], "|"));
            if obj.CacheData && isKey(obj.Cache, key)
                c = obj.Cache(key);
                W = c.W;
                info = c.info;
                if isfield(info, 'dataFile'); obj.noteRead("bin", info.dataFile); end   % the sorted data they were cut from
                return
            end
            U = obj.load("sorting");
            row = find(double(U.unitId) == unitId, 1);
            if isempty(row)
                error('DatasetOutputs:NoUnit', 'The sorting of %s has no unit %g.', obj.Name, unitId);
            end
            [W, info] = EphysDataset.readPhyWaveforms(d, U.samples{row}, Channels=U.ksChannel(row), ...
                MaxSpikes=opts.MaxSpikes);
            if isfield(info, 'dataFile'); obj.noteRead("bin", info.dataFile); end   % the sorted data they were cut from
            W = reshape(W, size(W, 1), []);
            if obj.CacheData
                obj.Cache(key) = struct('W', W, 'info', info);
            end
        end

        function [Y, fs] = resampled(obj, kind, rate, cols)
            %resampled  Columns of a signal at a lower rate, anti-aliased; with CacheData each column is kept once made.
            %   [Y, FS] = out.resampled(SIGNAL, RATE, COLS) is columns COLS
            %   (1-based, [] = all) of SIGNAL ("LFP" | "MUA" | "SPIKE" |
            %   "AUX" | "CSD": its columns are its points, labeled by
            %   info.CSD.labels) brought to RATE Hz by resampleSignal: low-pass
            %   filtered first (a linear-phase FIR, its delay taken out, so
            %   nothing shifts in time), flat to 0.38 x FS, everything that
            %   could fold into that band at least 60 dB down. Y is
            %   [nSamples x numel(COLS)] in the signal's class, row k at
            %   (k-1)/FS; FS is the rate reached (FsIn*p/q: RATE for the
            %   usual pairs). RATE at or above the rate on file returns the
            %   columns as they are, at that rate.
            %   With CacheData each column is kept once resampled (by the
            %   signal's files, RATE and the column), so a column read
            %   again (another panel, another redraw) is not filtered
            %   again; clearCache frees them with the rest.
            %   Errors: DatasetOutputs:BadSignal, DatasetOutputs:BadColumns.
            arguments
                obj (1,1) DatasetOutputs
                kind (1,1) string
                rate (1,1) double {mustBePositive}
                cols (1,:) double = []
            end
            kind = upper(kind);
            if ~ismember(kind, DatasetOutputs.SignalTypes)
                error('DatasetOutputs:BadSignal', 'Signals must be among %s.', strjoin(DatasetOutputs.SignalTypes, ", "));
            end
            S = obj.load(kind);
            X = S.Y.(kind);
            fsIn = double(S.info.(kind).Fs);
            nCol = size(X, 2);
            if isempty(cols); cols = 1:nCol; end
            if any(cols < 1 | cols > nCol | cols ~= round(cols))
                error('DatasetOutputs:BadColumns', '%s %s has %d column(s); asked for %s.', obj.Name, kind, nCol, mat2str(cols));
            end
            whole = isequal(cols, 1:nCol);
            if rate >= fsIn   % no lower rate: the columns as they are
                fs = fsIn;
                Y = X;
                if ~whole; Y = X(:, cols); end
                return
            end
            base = strjoin(["resampled" kind obj.signalFile(kind) string(rate)], "|") + "|";
            parts = cell(1, numel(cols));
            fs = NaN;
            if obj.CacheData
                for i = 1:numel(cols)
                    key = char(base + cols(i));
                    if isKey(obj.Cache, key)
                        c = obj.Cache(key);
                        parts{i} = c.y;
                        fs = c.fs;
                    end
                end
            end
            todo = cellfun(@isempty, parts);
            if any(todo)
                need = unique(cols(todo), 'stable');
                if isequal(need, 1:nCol)
                    [Z, fs] = resampleSignal(X, fsIn, rate);   % the cached signal itself: no copy of it
                else
                    [Z, fs] = resampleSignal(X(:, need), fsIn, rate);
                end
                [~, at] = ismember(cols(todo), need);
                parts(todo) = num2cell(Z(:, at), 1);
                if obj.CacheData
                    for j = 1:numel(need)
                        obj.Cache(char(base + need(j))) = struct('y', Z(:, j), 'fs', fs);
                    end
                end
            end
            Y = [parts{:}];
            if isempty(parts); Y = zeros(0, 0, class(X)); end
        end

        function [Y, fs] = prepared(obj, kind, cols, opts)
            %prepared  Columns of a signal as an analysis reads them: at a lower rate (anti-aliased) and filtered; with CacheData each column is kept once made.
            %   [Y, FS] = out.prepared(SIGNAL, COLS, Rate=R, Filter=F) is
            %   columns COLS (1-based, [] = all) of SIGNAL ("LFP" | "MUA" |
            %   "SPIKE" | "AUX" | "CSD"), the whole recording of each: brought to R
            %   Hz first when R is below the rate on file (resampled:
            %   resampleSignal's anti-aliasing, FS the rate reached; [] = the
            %   rate on file), then filtered by F (SignalFilter: one filter
            %   or a chain, applied in order at FS; its disabled filters
            %   skipped). No filter enabled: resampled's columns (as they
            %   are at the rate on file). Y is [nSamples x numel(COLS)] in
            %   the signal's class.
            %   With CacheData each filtered column is kept (by the signal's
            %   files, R, the chain's SignalFilter.key and the column), so a
            %   column read again with the same filters is not filtered
            %   again; the columns of the MaxFiltered chains used last are
            %   kept, an older chain's dropped (each new band tried in the
            %   analysis app would keep a copy of the signal otherwise).
            %   clearCache frees them with the rest.
            %   Errors: DatasetOutputs:BadSignal, DatasetOutputs:BadColumns,
            %   SignalFilter:Unusable (a cutoff at or above the Nyquist
            %   frequency of FS, a recording too short for the filter).
            arguments
                obj (1,1) DatasetOutputs
                kind (1,1) string
                cols (1,:) double = []
                opts.Rate double {mustBeScalarOrEmpty, mustBePositive} = []
                opts.Filter = []
            end
            kind = upper(kind);
            rate = opts.Rate;
            if isempty(rate); rate = Inf; end   % (resampled: at or above the rate on file, the columns as they are)
            F = SignalFilter.chain(opts.Filter);
            if isempty(F)
                [Y, fs] = obj.resampled(kind, rate, cols);
                return
            end
            if ~ismember(kind, DatasetOutputs.SignalTypes)
                error('DatasetOutputs:BadSignal', 'Signals must be among %s.', strjoin(DatasetOutputs.SignalTypes, ", "));
            end
            S = obj.load(kind);
            nCol = size(S.Y.(kind), 2);
            fsIn = double(S.info.(kind).Fs);
            cls = class(S.Y.(kind));
            if isempty(cols); cols = 1:nCol; end
            if any(cols < 1 | cols > nCol | cols ~= round(cols))
                error('DatasetOutputs:BadColumns', '%s %s has %d column(s); asked for %s.', obj.Name, kind, nCol, mat2str(cols));
            end
            at = "file";
            if rate < fsIn; at = string(rate); end
            base = strjoin(["filtered" kind obj.signalFile(kind) at SignalFilter.key(F)], "|") + "|";
            parts = cell(1, numel(cols));
            fs = NaN;
            if obj.CacheData
                for i = 1:numel(cols)
                    key = char(base + cols(i));
                    if isKey(obj.Cache, key)
                        c = obj.Cache(key);
                        parts{i} = c.y;
                        fs = c.fs;
                    end
                end
            end
            todo = cellfun(@isempty, parts);
            if any(todo)
                need = unique(cols(todo), 'stable');
                [Z, fs] = obj.resampled(kind, rate, need);
                Z = SignalFilter.apply(Z, fs, F);
                [~, where] = ismember(cols(todo), need);
                parts(todo) = num2cell(Z(:, where), 1);
                if obj.CacheData
                    for j = 1:numel(need)
                        obj.Cache(char(base + need(j))) = struct('y', Z(:, j), 'fs', fs);
                    end
                end
            end
            if obj.CacheData; obj.keepFiltered(base); end
            Y = [parts{:}];
            if isempty(parts); Y = zeros(0, 0, cls); end
        end

        function f = probeFile(obj)
            %probeFile  The probe .json this dataset was sorted with ("" when none is there).
            %   The manifest's probe.file, the path on the machine that wrote
            %   it; when no file is there (the outputs were copied to another
            %   machine) a file of the same name in the dataset's folder
            %   (analysisFiles copies it there).
            f = "";
            m = obj.manifestStruct();
            if ~(isfield(m, 'probe') && isstruct(m.probe) && isfield(m.probe, 'file')); return; end
            pf = string(m.probe.file);
            if ~isscalar(pf) || pf == ""; return; end
            if isfile(pf); f = pf; return; end
            [~, nm, ext] = fileparts(pf);
            for root = obj.Roots
                c = fullfile(root, nm + ext);
                if isfile(c); f = string(c); return; end
            end
        end

        function [T, notes] = analysisFiles(obj, opts)
            %analysisFiles  The files EphysFigGenApp needs to analyze this dataset.
            %   [T, NOTES] = out.analysisFiles(Signals=, Spikes=, Sorting=,
            %   SortedData=, Probe=) lists what the analysis reads, so a
            %   copy of just these files (into <folder>/<dataset key>) runs
            %   it on another machine. T has one row per file or folder:
            %   Kind ("manifest", "behavior", "favorites", "notes", "extract", "spikes",
            %   "sorting", "sorted data", "probe"), Path, Base (the folder the file's
            %   place in the copy is counted from: its path below it is kept;
            %   "" keeps the name only) and Bytes. NOTES says in words what
            %   is missing (no behavior file, no sorted units, ...).
            %
            %     Signals     ["LFP" "MUA" "AUX" "CSD"]  the extract files
            %                 holding these signals (any of SignalTypes); a
            %                 signal no file holds is a note, "no <TYPE> file"
            %                 (AUX and CSD are signals many datasets lack: the
            %                 same note, never an error); the smallest
            %                 extract file is always there (the digital
            %                 events live in it)
            %     Spikes      true      the detected spikes, <Name>_spikes.mat
            %     Sorting     "essential" (default): the sorting folder's files
            %                 the readers use (spike times, clusters,
            %                 templates, channel files, params.py,
            %                 settings.json, the cluster_*.tsv tables),
            %                 without the large feature files; "all": the whole
            %                 folder; "none"
            %     SortedData  false     the sorted binary params.py names (large;
            %                 the unit waveforms are cut from it, else the
            %                 templates are drawn)
            %     Probe       true      the probe .json (probeFile)
            %
            %   The manifest, <Name>_behavior.mat and, when it exists,
            %   <Name>_favorites.json (Kind "favorites") and <Name>_notes.json
            %   (Kind "notes") are always there.
            arguments
                obj (1,1) DatasetOutputs
                opts.Signals (1,:) string = ["LFP" "MUA" "AUX" "CSD"]
                opts.Spikes (1,1) logical = true
                opts.Sorting (1,1) string {mustBeMember(opts.Sorting, ["essential" "all" "none"])} = "essential"
                opts.SortedData (1,1) logical = false
                opts.Probe (1,1) logical = true
            end
            sigs = upper(opts.Signals);
            if ~all(ismember(sigs, DatasetOutputs.SignalTypes))
                error('DatasetOutputs:BadSignal', 'Signals must be among %s.', strjoin(DatasetOutputs.SignalTypes, ", "));
            end
            roots = obj.Roots;
            rows = cell(0, 3);   % kind, path, base
            notes = strings(0, 1);

            if obj.has("manifest")
                rows(end+1, :) = {"manifest", string(obj.ManifestFile), rootOf(obj.ManifestFile, roots)};
            else
                notes(end+1, 1) = "no manifest";
            end

            if obj.has("behavior")
                f = string(obj.BehaviorFile);
                if endsWith(lower(f), "_behavior.mat")
                    rows(end+1, :) = {"behavior", f, rootOf(f, roots)};
                else
                    notes(end+1, 1) = "the behavior is read from " + f + ", which is not <Name>_behavior.mat: " + ...
                        "run the Behavior step so the analysis finds it";
                end
            else
                notes(end+1, 1) = "no behavior file (no trials)";
            end

            for root = roots
                f = DatasetFavorites.fileFor(root, obj.Name);
                if isfile(f)
                    rows(end+1, :) = {"favorites", f, rootOf(f, roots)}; %#ok<AGROW>
                    break
                end
            end
            for root = roots
                f = DatasetNotes.fileFor(root, obj.Name);
                if isfile(f)
                    rows(end+1, :) = {"notes", f, rootOf(f, roots)}; %#ok<AGROW>
                    break
                end
            end

            files = strings(1, 0);
            for s = sigs
                f = obj.signalFile(s);
                if isempty(f)
                    notes(end+1, 1) = "no " + s + " file"; %#ok<AGROW>
                else
                    files(end+1) = f; %#ok<AGROW>
                end
            end
            if isempty(files)
                ex = obj.ExtractFiles;
                ex = ex(isfile(ex));
                if isempty(ex)
                    notes(end+1, 1) = "no extract file (no events)";
                else
                    b = arrayfun(@(e) fileBytes(e), ex);
                    [~, k] = min(b);
                    files = ex(k);
                end
            end
            for f = unique(files, 'stable')
                rows(end+1, :) = {"extract", f, rootOf(f, roots)}; %#ok<AGROW>
            end

            if opts.Spikes && obj.has("spikes")
                f = string(obj.SpikesFile);
                rows(end+1, :) = {"spikes", f, rootOf(f, roots)};
            end

            if opts.Sorting ~= "none" || opts.SortedData
                if obj.has("sorting")
                    d = string(EphysDataset.resolvePhyDir(obj.SortingDir));
                    r = rootOf(d, roots);
                    if r == ""; r = string(fileparts(d)); end   % kept as <folder name>/..., so the copy finds it
                    switch opts.Sorting
                        case "all"
                            rows(end+1, :) = {"sorting", d, r};
                        case "essential"
                            for f = DatasetOutputs.essentialSortFiles(d)
                                rows(end+1, :) = {"sorting", f, r}; %#ok<AGROW>
                            end
                    end
                    if opts.SortedData
                        f = DatasetOutputs.sortedDataFile(d);
                        if f == ""
                            notes(end+1, 1) = "the sorted data file is not there"; %#ok<AGROW>
                        elseif ~(opts.Sorting == "all" && startsWith(lower(f), lower(d) + filesep))
                            rows(end+1, :) = {"sorted data", f, rootOf(f, roots)};
                        end
                    end
                else
                    notes(end+1, 1) = "no sorted units";
                end
            end

            if opts.Probe
                f = obj.probeFile();
                if f ~= ""
                    rows(end+1, :) = {"probe", f, ""};
                else
                    notes(end+1, 1) = "no probe file";
                end
            end
            T = table(string(rows(:, 1)), string(rows(:, 2)), string(rows(:, 3)), ...
                cellfun(@pathBytes, rows(:, 2)), 'VariableNames', {'Kind', 'Path', 'Base', 'Bytes'});
        end

        function f = signalFile(obj, type)
            %signalFile  The extract file holding signal TYPE ("" when none).
            %   Per-type files (<...>_LFP.mat) and combined files are searched
            %   newest first; a combined file is checked by loading its info,
            %   once (until the file changes or refresh()).
            type = upper(string(type));
            f = string.empty(1,0);
            for c = obj.resolve("extract")
                if ~isfile(c); continue; end
                tok = regexp(c, signalFilePattern(), 'tokens', 'once');
                if ~isempty(tok)
                    if tok{1} == type; f = c; return; end
                    continue
                end
                if any(obj.infoSignals(c) == type)
                    f = c;
                    return
                end
            end
        end

        function clearCache(obj, kinds)
            %clearCache  Drop data kept by CacheData: all of it, or only KINDS ("LFP", "spikes", "sorting", "manifest", ...).
            %   A signal's kind drops its resampled and filtered columns
            %   too; "sorting" drops the units' waveforms too.
            if nargin < 2
                if ~isempty(obj.Cache)
                    remove(obj.Cache, keys(obj.Cache));
                end
                obj.Filtered = strings(1, 0);
                return
            end
            kinds = reshape(string(kinds), 1, []);
            if isempty(obj.Cache) || obj.Cache.Count == 0 || isempty(kinds); return; end
            k = string(keys(obj.Cache));
            drop = ismember(DatasetOutputs.cacheKinds(k), kinds);
            if any(drop); remove(obj.Cache, cellstr(k(drop))); end
            obj.Filtered = obj.Filtered(~ismember(DatasetOutputs.cacheKinds(obj.Filtered), kinds));
        end

        function n = cacheBytes(obj, kinds)
            %cacheBytes  The bytes CacheData holds (whos' count), of KINDS only when given.
            n = 0;
            if isempty(obj.Cache) || obj.Cache.Count == 0; return; end
            k = string(keys(obj.Cache));
            if nargin > 1
                k = k(ismember(DatasetOutputs.cacheKinds(k), reshape(string(kinds), 1, [])));
            end
            if isempty(k); return; end
            v = values(obj.Cache, cellstr(k)); %#ok<NASGU> measured by whos (no copy: the arrays are shared)
            w = whos('v');
            n = w.bytes;
        end

        function adoptCache(obj, other, opts)
            %adoptCache  Take what OTHER (a DatasetOutputs of the same files) keeps in its cache, but the kinds Except.
            %   For a dataset scanned again with its files unchanged: the new
            %   DatasetOutputs starts with the data the old one had loaded.
            %   Entries are keyed by their files, so only those of the files
            %   this one reads are ever found.
            arguments
                obj (1,1) DatasetOutputs
                other (1,1) DatasetOutputs
                opts.Except (1,:) string = string.empty(1, 0)
            end
            if obj == other || isempty(other.Cache) || other.Cache.Count == 0; return; end
            k = string(keys(other.Cache));
            k = k(~ismember(DatasetOutputs.cacheKinds(k), opts.Except));
            for j = 1:numel(k)
                obj.Cache(char(k(j))) = other.Cache(char(k(j)));
            end
            f = other.Filtered(~ismember(DatasetOutputs.cacheKinds(other.Filtered), opts.Except));
            obj.Filtered = [obj.Filtered(~ismember(obj.Filtered, f)), f];
        end

        function v = remember(obj, kind, id, fn)
            %remember  FN()'s value, kept with CacheData under KIND (a kind of data, so clearCache(KIND) drops it) and ID.
            %   V = out.remember("sorting", ID, FN) is FN() the first time and
            %   the kept value after, while CacheData holds (FN() every time
            %   without CacheData). ID names what FN computes from the files
            %   (their paths and the options that change the value).
            key = char(strjoin([string(kind), "remember", string(id)], "|"));
            if obj.CacheData && isKey(obj.Cache, key)
                v = obj.Cache(key);
                return
            end
            v = fn();
            if obj.CacheData; obj.Cache(key) = v; end
        end

        %% --- path properties -------------------------------------------------
        function f = get.ExtractFiles(obj);  f = obj.resolve("extract");   end
        function f = get.SpikesFile(obj);    f = obj.resolve("spikes");    end
        function f = get.NWBFile(obj);      f = obj.resolve("nwb");       end
        function f = get.SortingDir(obj);    f = obj.resolve("sorting");   end
        function f = get.BehaviorFile(obj);  f = obj.resolve("behavior");  end
        function f = get.ManifestFile(obj);  f = obj.resolve("manifest");  end
        function f = get.ArtifactsFile(obj); f = obj.resolve("artifacts"); end

        function set.ExtractFiles(obj, f);  obj.pin("extract", f);   end
        function set.SpikesFile(obj, f);    obj.pin("spikes", f);    end
        function set.NWBFile(obj, f);      obj.pin("nwb", f);       end
        function set.SortingDir(obj, f);    obj.pin("sorting", f);   end
        function set.BehaviorFile(obj, f);  obj.pin("behavior", f);  end
        function set.ManifestFile(obj, f);  obj.pin("manifest", f);  end
        function set.ArtifactsFile(obj, f); obj.pin("artifacts", f); end

        %% --- data properties -------------------------------------------------
        function S = get.Extract(obj);   S = obj.load("extract");   end
        function S = get.LFP(obj);       S = obj.load("LFP");       end
        function S = get.MUA(obj);       S = obj.load("MUA");       end
        function S = get.SPIKE(obj);     S = obj.load("SPIKE");     end
        function S = get.AUX(obj);       S = obj.load("AUX");       end
        function S = get.CSD(obj);       S = obj.load("CSD");       end
        function S = get.Spikes(obj);    S = obj.load("spikes");    end
        function S = get.Units(obj);     S = obj.load("sorting");   end
        function S = get.NWB(obj);      S = obj.load("nwb");       end
        function S = get.Behavior(obj);  S = obj.load("behavior");  end
        function S = get.Manifest(obj);  S = obj.load("manifest");  end
        function S = get.Artifacts(obj); S = obj.load("artifacts"); end

        function r = get.Roots(obj)
            r = string.empty(1,0);
            if ~isempty(obj.Dataset)
                r = [string(obj.Dataset.outputFolder()), obj.Dataset.Folder];
            elseif obj.Folder ~= ""
                r = obj.Folder;
            end
            r = stripSep([r, obj.SearchDirs]);
            r = r(strlength(r) > 0 & isfolder(r));
            [~, keep] = unique(lower(r), 'stable');
            r = r(sort(keep));
        end
    end

    methods (Access = private)
        function [T, foreign, sources] = scanFolders(obj, roots, only)
            %scanFolders  The files of this dataset in ROOTS (each searched as refresh does): candidates, foreign files, the recording folders they name.
            %   ONLY: one kind ("" = every kind).
            T = DatasetOutputs.emptyCandidates();
            foreign = strings(0, 1);
            sources = strings(1, 0);   % the recording folders this dataset's files name (sourceFolder)
            prefix = "^" + string(regexptranslate('escape', char(obj.Name))) + "([_\-. ].*)?";
            for root = roots
                tree = listTree(root, obj.Recursive);   % one walk for every pattern
                mats = listFiles(tree, "*.mat");
                for k = 1:numel(mats)
                    m = mats(k);
                    if isempty(regexpi(m.name, prefix + "\.mat$", 'once')); continue; end
                    [kind, owner] = matKind(m);
                    if kind == "" || (only ~= "" && kind ~= only); continue; end
                    if ~obj.ownsProvenance(owner)
                        foreign(end+1, 1) = m.path; %#ok<AGROW>
                        continue
                    end
                    sources = [sources, sourceOf(owner)]; %#ok<AGROW>
                    sig = "";
                    if kind == "extract"
                        tok = regexp(m.name, signalFilePattern(), 'tokens', 'once');
                        if ~isempty(tok); sig = string(tok{1}); end
                    end
                    T = [T; candidateRow(kind, m, sig)]; %#ok<AGROW>
                end
                nwbs = listFiles(tree, "*.nwb");
                if only ~= "" && only ~= "nwb"; nwbs = nwbs([]); end
                for k = 1:numel(nwbs)
                    m = nwbs(k);
                    if isempty(regexpi(m.name, prefix + "\.nwb$", 'once')); continue; end
                    meta = exportMeta(m, @nwbNotes);
                    if meta.tool ~= "EphysDataset.exportNWB"; continue; end
                    if ~obj.ownsProvenance(meta)
                        foreign(end+1, 1) = m.path; %#ok<AGROW>
                        continue
                    end
                    sources = [sources, sourceOf(meta)]; %#ok<AGROW>
                    T = [T; candidateRow("nwb", m, "")]; %#ok<AGROW>
                end
                for kind = ["manifest" "artifacts"]
                    if only ~= "" && kind ~= only; continue; end
                    js = listFiles(tree, obj.Name + "_" + kind + ".json");
                    for k = 1:numel(js)
                        T = [T; candidateRow(kind, js(k), "")]; %#ok<AGROW>
                    end
                end
            end
        end

        function keepFiltered(obj, base)
            %keepFiltered  BASE (a filter chain's key base, prepared) is the one used last; the filtered columns of the chains past MaxFiltered are dropped.
            obj.Filtered = [obj.Filtered(obj.Filtered ~= base), base];
            while numel(obj.Filtered) > DatasetOutputs.MaxFiltered
                old = obj.Filtered(1);
                obj.Filtered(1) = [];
                k = string(keys(obj.Cache));
                k = k(startsWith(k, old));
                if ~isempty(k); remove(obj.Cache, cellstr(k)); end
            end
        end

        function [f, src] = resolve(obj, kind)
            %resolve  Path(s) in effect for KIND and where they came from.
            kind = DatasetOutputs.checkKind(kind);
            p = obj.Pinned.(kind);
            if ~isempty(p)
                f = p; src = "manual";
                return
            end
            if isnat(obj.LastRefreshed) && obj.Name ~= ""
                obj.refresh();
            end
            f = string.empty(1,0); src = "";
            ds = obj.Dataset;
            switch kind
                case "sorting"
                    % A hand-picked folder is the association even while it
                    % is not there: no other sort is used instead.
                    if ~isempty(ds) && (ds.SortingDir ~= "" || isfile(fullfile(ds.sortingResultsDir(), 'params.py')))
                        f = string(ds.sortingResultsDir()); src = "dataset";
                        return
                    end
                    m = obj.manifestStruct();
                    if isfield(m, 'sorting') && isstruct(m.sorting) && isfield(m.sorting, 'results_dir')
                        d = string(m.sorting.results_dir);
                        manual = isfield(m.sorting, 'source') && string(m.sorting.source) == "manual";
                        if isscalar(d) && d ~= "" && (manual || isfile(fullfile(d, 'params.py')))
                            f = d; src = "manifest";
                            return
                        end
                    end
                    for root = obj.Roots
                        d = string(EphysDataset.resolvePhyDir(root));
                        if isfile(fullfile(d, 'params.py'))
                            f = d; src = "discovered";
                            return
                        end
                    end
                    if obj.DbSortingDir ~= ""
                        f = obj.DbSortingDir; src = "database";
                        return
                    end
                case "behavior"
                    f = obj.newest(kind);          % <Name>_behavior.mat
                    if ~isempty(f); src = obj.foundSource(f); return; end
                    if ~isempty(ds) && ds.BehaviorFile ~= ""
                        f = ds.BehaviorFile; src = "dataset";
                        return
                    end
                    m = obj.manifestStruct();
                    if isfield(m, 'behavior') && isstruct(m.behavior) && isfield(m.behavior, 'file')
                        b = string(m.behavior.file);
                        if b ~= ""; f = b; src = "manifest"; end
                    end
                case "manifest"
                    % The recording's own manifest; a dataset of outputs
                    % alone takes the newest found (its folder's copy, or
                    % the one beside the recording its files name).
                    if obj.ownManifest()
                        f = string(ds.manifestFile()); src = "dataset";
                        return
                    end
                    f = obj.newest(kind);
                    if ~isempty(f); src = "discovered"; end
                case "extract"
                    % Newest file per signal type plus the newest combined
                    % file, newest first (so a later run's signals win).
                    C = obj.Candidates(obj.Candidates.Kind == "extract", :);
                    pick = false(height(C), 1);
                    for sig = ["" DatasetOutputs.SignalTypes]
                        i = find(C.Signal == sig, 1);   % already newest first
                        pick(i) = true;
                    end
                    f = C.File(pick).';
                    if ~isempty(f); src = obj.foundSource(f); end
                otherwise
                    f = obj.newest(kind);
                    if ~isempty(f); src = obj.foundSource(f); end
            end
            if isempty(f) && obj.askDatabase(kind)
                [f, src] = obj.resolve(kind);   % again, with the files of the folders the lab database names
            end
        end

        function noteRead(obj, kind, files)
            %noteRead  Add FILES, read for KIND, to the read ledger (once each; a sort: its result files).
            %   The manifest is no data file of the dataset's (not recorded).
            if kind == "manifest" || isempty(files); return; end
            files = reshape(string(files), 1, []);
            if kind == "sorting"
                d = files(1);
                if any(obj.ReadDirs == EphysDataset.pathKey(d)); return; end   % listed once a ledger
                obj.ReadDirs(end + 1) = EphysDataset.pathKey(d);
                L = dir(d);
                L = L(~[L.isdir]);
                names = string({L.name});
                keep = ~ismember(names, LabCapture.SortingSkip) & ~startsWith(names, ".") ...
                    & ~endsWith(names, [".log" ".tmp" ".partial"]);
                files = string(fullfile(d, names(keep)));
            end
            have = EphysDataset.pathKey(obj.Reads.path);
            for p = files
                if any(have == EphysDataset.pathKey(p)); continue; end
                d = dir(p);
                if isempty(d) || d(1).isdir; continue; end
                snap = LabBridge.snapshot(p);
                obj.Reads = [obj.Reads; table(p, double(snap.bytes), string(snap.mtime), ...
                    'VariableNames', obj.Reads.Properties.VariableNames)];
                have(end + 1) = EphysDataset.pathKey(p); %#ok<AGROW>
            end
        end

        function src = foundSource(obj, f)
            %foundSource  "database" when the files F were found in a folder the lab database named, else "discovered".
            src = "discovered";
            if ~isempty(obj.DbFiles) && any(ismember(EphysDataset.pathKey(f), obj.DbFiles)); src = "database"; end
        end

        function resetDatabase(obj)
            %resetDatabase  Forget what the lab database said (refresh asks again when a kind is missing).
            obj.DbAsked = strings(1, 0);
            obj.DbKnown = false;
            obj.DbDirs = strings(1, 0);
            obj.DbTable = [];
            obj.DbFiles = strings(1, 0);
            obj.DbFound = strings(1, 0);
            obj.DbSortingDir = "";
        end

        function tf = askDatabase(obj, kind)
            %askDatabase  The files of KIND in the folders the lab database names for this dataset, added to Candidates; true when any was.
            %   Only for a kind the search roots hold nothing of, whose step
            %   the manifest records (processing.<step>), with the database on
            %   here, once per refresh. The folders are those of the session's
            %   present files (LabLocator.sessionFiles, by the session file's
            %   id), searched by the same rules as the roots (the name, the
            %   Foreign checks). A file whose size is not the one the database
            %   registered for it warns (DatasetOutputs:DatabaseSize). Never
            %   errors: a database that does not answer adds nothing.
            tf = false;
            step = DatasetOutputs.stepOf(kind);
            if step == "" || any(obj.DbAsked == kind); return; end
            obj.DbAsked(end + 1) = kind;
            try
                if ~LabCapture.enabled(); return; end
                m = obj.manifestStruct();
                if ~(isfield(m, 'processing') && isstruct(m.processing) && isfield(m.processing, step) ...
                        && isstruct(m.processing.(step))); return; end
                [dirs, F] = obj.databaseFolders();
            catch
                return
            end
            if isempty(dirs); return; end
            if kind == "sorting"
                for d = dirs
                    p = string(EphysDataset.resolvePhyDir(d));
                    if isfile(fullfile(p, 'params.py'))
                        obj.DbSortingDir = p;
                        under = startsWith(EphysDataset.pathKey(F.path), EphysDataset.pathKey(p) + "/");
                        obj.checkSizes(F.path(under & isfile(F.path)), F);
                        tf = true;
                        return
                    end
                end
                return
            end
            [T, foreign] = obj.scanFolders(dirs, kind);
            T = T(~ismember(lower(T.File), lower(obj.Candidates.File)), :);
            if ~isempty(foreign)
                obj.Foreign = unique([obj.Foreign; foreign], 'stable');
            end
            if height(T) == 0; return; end
            obj.Candidates = sortrows([obj.Candidates; T], 'Modified', 'descend');
            obj.DbFiles = [obj.DbFiles, reshape(EphysDataset.pathKey(T.File), 1, [])];
            obj.DbFound = [obj.DbFound, reshape(string(T.File), 1, [])];
            obj.checkSizes(T.File, F);
            tf = true;
        end

        function [dirs, F] = databaseFolders(obj)
            %databaseFolders  The output folders of this dataset's session the lab database names, other than the roots; and its files there (LabLocator.sessionFiles).
            if obj.DbKnown
                dirs = obj.DbDirs; F = obj.DbTable;
                return
            end
            obj.DbKnown = true;
            dirs = strings(1, 0);
            F = [];
            folder = obj.Folder;
            if ~isempty(obj.Dataset); folder = obj.Dataset.Folder; end
            ses = LabCapture.readSession(folder, obj.Name);
            if ses.session_id == ""; return; end
            F = LabLocator.sessionFiles(ses.session_id);
            dirs = unique(reshape(F.folder(F.folder ~= ""), 1, []), 'stable');
            dirs = dirs(~ismember(EphysDataset.pathKey(dirs), EphysDataset.pathKey(obj.Roots)));
            dirs = dirs(arrayfun(@(d) isfolder(d), dirs));
            obj.DbDirs = dirs;
            obj.DbTable = F;
        end

        function checkSizes(~, files, F)
            %checkSizes  Warn of each of FILES whose size is not the one the database registered for it (F: path, bytes).
            for f = reshape(string(files), 1, [])
                k = find(EphysDataset.pathKey(F.path) == EphysDataset.pathKey(f), 1);
                if isempty(k) || isnan(F.bytes(k)); continue; end
                d = dir(f);
                if isempty(d) || d(1).bytes == F.bytes(k); continue; end
                warning('DatasetOutputs:DatabaseSize', ['%s is %d bytes; the lab database registered %d bytes ' ...
                    'for it: it is not the file the database names (changed since, or another one).'], f, d(1).bytes, F.bytes(k));
            end
        end

        function f = newest(obj, kind)
            f = obj.Candidates.File(find(obj.Candidates.Kind == kind, 1)).';
        end

        function pin(obj, kind, f)
            f = stripSep(string(f));
            f = f(strlength(f) > 0);
            if kind ~= "extract" && numel(f) > 1
                error('DatasetOutputs:Pin', '%s takes one path.', ...
                    DatasetOutputs.PathProps(DatasetOutputs.Kinds == kind));
            end
            obj.Pinned.(kind) = reshape(f, 1, []);   % 1x0 = not pinned
            obj.clearCache();
        end

        function types = infoSignals(obj, file)
            %infoSignals  Signal types the info of a combined extract FILE holds.
            %   Loaded once per file, size and modification time.
            s = dir(file);
            k = char(lower(file) + sprintf("|%.15g|%d", max([s.datenum 0]), max([s.bytes 0])));
            if isKey(obj.InfoSignals, k)
                types = obj.InfoSignals(k);
                return
            end
            types = string.empty(1, 0);
            try
                I = load(file, 'info');
                if isfield(I, 'info') && isstruct(I.info)
                    types = intersect(DatasetOutputs.SignalTypes, string(fieldnames(I.info)).', 'stable');
                end
            catch ME
                warning('DatasetOutputs:Unreadable', ...
                    'Cannot read the info of %s (%s); its signals are left out.', file, ME.message);
            end
            obj.InfoSignals(k) = types;
        end

        function m = manifestStruct(obj)
            %manifestStruct  The decoded manifest, or struct() (never errors).
            %   The manifest in effect (resolve): the dataset's own, else the
            %   newest found, also for a dataset without its recording.
            m = struct();
            f = obj.Pinned.manifest;
            if isempty(f)
                if obj.ownManifest()
                    f = string(obj.Dataset.manifestFile());
                else
                    if isnat(obj.LastRefreshed) && obj.Name ~= ""; obj.refresh(); end
                    f = obj.newest("manifest");
                end
            end
            if isempty(f) || ~isfile(f); return; end
            s = readJsonFile(f, ErrorOnFail=false);
            if isstruct(s)
                m = s;
            else
                warning('DatasetOutputs:Unreadable', 'Cannot read the manifest %s; it is treated as empty.', f);
            end
        end

        function tf = ownManifest(obj)
            %ownManifest  True when the dataset's own manifest file is the one in effect: it is there, beside the recording.
            ds = obj.Dataset;
            tf = ~isempty(ds) && isfile(ds.manifestFile()) && ds.hasRecording();
        end

        function tf = ownsProvenance(obj, p)
            %ownsProvenance  False when provenance struct P names another
            %   dataset, or - built from a dataset - another recording folder
            %   (sourceFolder, EphysDataset.isOwnSource).
            tf = true;
            if ~isstruct(p); return; end
            if isfield(p, 'dataset') && strlength(string(p.dataset)) > 0
                tf = strcmpi(string(p.dataset), obj.Name);
            end
            if tf && ~isempty(obj.Dataset) && isfield(p, 'sourceFolder') && strlength(string(p.sourceFolder)) > 0
                tf = obj.Dataset.isOwnSource(string(p.sourceFolder));
            end
        end

        function missing(obj, kind)
            where = obj.Roots;
            if isempty(where); where = "(no folders)"; end
            where = "searched " + strjoin(where, ", ");
            if ismember(kind, DatasetOutputs.Kinds)
                prop = DatasetOutputs.PathProps(DatasetOutputs.Kinds == kind);
                f = obj.resolve(kind);
                if ~isempty(f)   % a path in effect, but nothing there (moved, or on a disk not connected?)
                    where = "not found at " + strjoin(f, ", ");
                end
            else
                prop = "ExtractFiles";
            end
            error('DatasetOutputs:Missing', ...
                'No %s output found for dataset "%s" (%s). Set %s to its location, or refresh() after writing it.', ...
                kind, obj.Name, where, prop);
        end
    end

    methods (Access = protected)
        function groups = getPropertyGroups(obj)
            %getPropertyGroups  Show paths only; data properties load files.
            if ~isscalar(obj)
                groups = getPropertyGroups@matlab.mixin.CustomDisplay(obj);
                return
            end
            groups = [ ...
                matlab.mixin.util.PropertyGroup({'Name', 'Folder', 'Dataset', 'Roots', ...
                    'SearchDirs', 'Recursive', 'CacheData', 'LastRefreshed'}), ...
                matlab.mixin.util.PropertyGroup(cellstr(DatasetOutputs.PathProps), ...
                    'Files in effect (assign to pin, "" to rediscover)')];
        end

        function s = getFooter(obj)
            if ~isscalar(obj); s = ''; return; end
            s = sprintf(['  Load on demand: Extract, LFP, MUA, SPIKE, AUX, CSD, Spikes, Units, ' ...
                'NWB, Behavior, Manifest, Artifacts\n' ...
                '  See inventory(), has(kind), load(kind, vars...), readUnits(...), readWaveforms(unitId)\n']);
        end
    end

    methods (Hidden)
        function kept = detachCache(obj)
            %detachCache  Take the cache out (this object's cache is empty after), to put back with attachCache.
            %   For copying this object to a process worker without its data
            %   (DatasetRuns), while the data stay here.
            kept = struct('cache', obj.Cache, 'filtered', obj.Filtered);
            obj.Cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.Filtered = strings(1, 0);
        end

        function attachCache(obj, kept)
            %attachCache  Put back what detachCache took out (what was cached meanwhile is dropped).
            obj.Cache = kept.cache;
            obj.Filtered = kept.filtered;
        end
    end

    methods (Static)
        function T = emptyCandidates()
            %emptyCandidates  Schema of the Candidates table.
            T = table(string.empty(0,1), string.empty(0,1), string.empty(0,1), ...
                NaT(0,1), zeros(0,1), ...
                'VariableNames', {'Kind', 'File', 'Signal', 'Modified', 'Bytes'});
        end
    end

    methods (Static, Access = private)
        function k = cacheKinds(keys)
            %cacheKinds  The kind of data of each cache key: its first part ("LFP|...", "spikes|..."), a resampled or
            %   filtered column's signal, "sorting" for a unit's waveforms.
            keys = reshape(string(keys), 1, []);
            k = strings(size(keys));
            for j = 1:numel(keys)
                p = split(keys(j), "|");
                k(j) = p(1);
                if ismember(p(1), ["resampled" "filtered"]) && numel(p) > 1
                    k(j) = p(2);
                elseif p(1) == "waveforms"
                    k(j) = "sorting";
                end
            end
        end

        function f = essentialSortFiles(d)
            %essentialSortFiles  The files of sorting folder D the unit readers use (not the large feature files).
            %   readPhyUnits and readPhyWaveforms read these (and the
            %   cluster_*.tsv tables); templates and whitening_mat_inv.npy
            %   give the unit waveforms, settings.json the scale.
            names = ["spike_times.npy" "spike_clusters.npy" "spike_templates.npy" "spike_positions.npy" ...
                "amplitudes.npy" "templates.npy" "whitening_mat_inv.npy" "channel_map.npy" ...
                "channel_positions.npy" "channel_shanks.npy" "params.py" "settings.json"];
            L = dir(d);
            L = L(~[L.isdir]);
            n = string({L.name});
            keep = ismember(lower(n), lower(names)) | (startsWith(n, "cluster_") & endsWith(lower(n), ".tsv"));
            f = reshape(string(fullfile(d, n(keep))), 1, []);
        end

        function f = sortedDataFile(d)
            %sortedDataFile  The binary sorting folder D's params.py names, or "" when it is not there.
            %   The place EphysDataset.readPhyWaveforms looks: dat_path, its
            %   name in D, and in the two folders above.
            f = "";
            pf = fullfile(d, 'params.py');
            if ~isfile(pf); return; end
            tok = regexp(fileread(pf), 'dat_path\s*=\s*\[?\s*[''"]([^''"]+)[''"]', 'tokens', 'once');
            if isempty(tok) || tok{1} == "no_path.bin"; return; end
            p = string(tok{1});
            if isempty(regexp(p, '^([A-Za-z]:|[\\/])', 'once')); p = string(fullfile(d, p)); end
            [~, nm, ext] = fileparts(p);
            up1 = fileparts(d);
            tried = [p, string(fullfile(d, nm + ext)), string(fullfile(up1, nm + ext)), ...
                string(fullfile(fileparts(up1), nm + ext))];
            hit = find(arrayfun(@isfile, tried), 1);
            if ~isempty(hit); f = tried(hit); end
        end

        function step = stepOf(kind)
            %stepOf  The processing record (the manifest's processing.<step>) that writes KIND's files ("" for the manifest).
            switch kind
                case "extract";  step = "signals";
                case "manifest"; step = "";
                otherwise;       step = kind;   % spikes, nwb, sorting, behavior, artifacts
            end
        end

        function kind = checkKind(kind)
            kind = lower(string(kind));
            if ~ismember(kind, DatasetOutputs.Kinds)
                error('DatasetOutputs:Kind', 'Unknown kind "%s" (expected %s).', ...
                    kind, strjoin(DatasetOutputs.Kinds, ", "));
            end
        end
    end
end


function p = stripSep(p)
p = regexprep(string(p), '[\\/]+$', '');
end


function p = signalFilePattern()
%signalFilePattern  The regular expression of a per-signal extract's name end, <...>_<TYPE>.mat, TYPE a token.
p = ['_(' char(strjoin(DatasetOutputs.SignalTypes, "|")) ')\.mat$'];
end


function r = rootOf(p, roots)
%rootOf  The first of ROOTS that P is below ("" for none): the folder its place in a copy is counted from.
r = "";
p = lower(string(p));
for k = reshape(string(roots), 1, [])
    if startsWith(p, lower(k) + filesep); r = k; return; end
end
end


function b = fileBytes(f)
d = dir(f);
b = Inf;
if ~isempty(d); b = d(1).bytes; end
end


function b = pathBytes(p)
%pathBytes  Bytes in the file P, or in the files below the folder P.
if isfolder(p)
    L = dir(fullfile(p, '**'));
    b = sum([L(~[L.isdir]).bytes]);
else
    b = fileBytes(p);
    if isinf(b); b = 0; end
end
end


function m = listFiles(tree, pattern)
%listFiles  Files of TREE (listTree) matching PATTERN: name, path, datenum, bytes.
d = matchFiles(tree, pattern);
d = d(~startsWith({d.name}, '~'));
m = struct('name', num2cell(string({d.name})), ...
    'path', num2cell(string(fullfile({d.folder}, {d.name}))), ...
    'datenum', {d.datenum}, 'bytes', {d.bytes});
end


function row = candidateRow(kind, m, sig)
row = table(string(kind), m.path, string(sig), ...
    datetime(m.datenum, 'ConvertFrom', 'datenum'), m.bytes, ...
    'VariableNames', {'Kind', 'File', 'Signal', 'Modified', 'Bytes'});
end


function s = sourceOf(owner)
%sourceOf  The sourceFolder a provenance struct OWNER names (1x0 when none).
s = strings(1, 0);
if isstruct(owner) && isfield(owner, 'sourceFolder')
    s = stripSep(textField(owner, 'sourceFolder'));
    s = s(strlength(s) > 0);
end
end


function T = sourceManifests(name, folders)
%sourceManifests  Candidate rows for <NAME>_manifest.json in each of FOLDERS that has one.
T = DatasetOutputs.emptyCandidates();
[~, keep] = unique(lower(folders), 'stable');
for f = folders(sort(keep))
    d = dir(fullfile(f, name + "_manifest.json"));
    if ~isscalar(d) || d.isdir; continue; end
    m = struct('name', string(d.name), 'path', string(fullfile(d.folder, d.name)), ...
        'datenum', d.datenum, 'bytes', d.bytes);
    T = [T; candidateRow("manifest", m, "")]; %#ok<AGROW>
end
end


function [kind, owner] = matKind(m)
%matKind  Output kind of the .mat M (a listFiles element; "" = not ours) and the owner its provenance names.
%   OWNER (dataset, sourceFolder; "" = not recorded) is for ownsProvenance.
%   Both come from the variable names (classifyMat) and the provenance
%   variable they point to (PROV), as the OutputFileIndex holds them while
%   M has the size and modification time they were read at; else they are
%   read from the file and stored there (not when a read failed, so the
%   warning comes again and the file is read again next time).
e = OutputFileIndex.lookup(m.path, m.bytes, m.datenum);
if ~isempty(e)
    [kind, prov] = classifyMat(split(e.vars, ",").');
    if prov == e.prov; owner = e; return; end   % the provenance read then is the one asked for now
end
[v, ok] = matVars(m.path);
[kind, prov] = classifyMat(v);
owner = struct('dataset', "", 'sourceFolder', "");
if kind ~= "" && prov ~= ""
    try
        P = load(m.path, prov);
        owner = struct('dataset', textField(P.(prov), 'dataset'), 'sourceFolder', textField(P.(prov), 'sourceFolder'));
    catch ME
        ok = false;
        warning('DatasetOutputs:Unreadable', ...
            'Cannot read the provenance of %s (%s); it is counted as this dataset''s.', m.path, ME.message);
    end
end
if ok
    OutputFileIndex.store(m.path, m.bytes, m.datenum, struct('vars', strjoin(v, ","), 'prov', prov, ...
        'tool', "", 'dataset', owner.dataset, 'sourceFolder', owner.sourceFolder));
end
end


function meta = exportMeta(m, read)
%exportMeta  The tool, dataset and sourceFolder the .nwb M records (READ: nwbNotes; "" = not recorded).
%   From the OutputFileIndex while M is unchanged since they were read,
%   else read from the file and stored there (not when the read failed).
meta = OutputFileIndex.lookup(m.path, m.bytes, m.datenum);
if ~isempty(meta); return; end
[M, ok] = read(m.path);
meta = struct('vars', "", 'prov', "", 'tool', textField(M, 'tool'), 'dataset', textField(M, 'dataset'), ...
    'sourceFolder', textField(M, 'sourceFolder'));
if ok; OutputFileIndex.store(m.path, m.bytes, m.datenum, meta); end
end


function s = textField(S, f)
%textField  Field F of struct S as one string; "" when S has no such text.
s = "";
if ~(isstruct(S) && isscalar(S) && isfield(S, f)); return; end
try
    t = string(S.(f));
catch
    return
end
if isscalar(t) && ~ismissing(t); s = t; end
end


function [kind, prov] = classifyMat(v)
%classifyMat  Output kind of a .mat from its variable names V ("" = not ours), and the variable naming its owner (PROV, "" = none).
kind = ""; prov = "";
v = v(v ~= "");
if all(ismember(["detected" "conversion"], v))
    kind = "spikes"; prov = "conversion";
elseif all(ismember(["Y" "info"], v))
    kind = "extract";
    if ismember("conversion", v); prov = "conversion"; end
elseif all(ismember(["behavior" "conversion"], v))
    kind = "behavior"; prov = "conversion";
end
end


function [meta, ok] = nwbNotes(file)
%nwbNotes  The decoded JSON of an NWB file's /general/notes ([] when it has none or it is not JSON).
%   OK is false when the file could not be read (with a warning).
meta = [];
ok = true;
try
    info = h5info(file, '/general');
    if ~any(string({info.Datasets.Name}) == "notes"); return; end
    v = string(h5read(file, '/general/notes'));
catch ME
    ok = false;
    warning('DatasetOutputs:Unreadable', 'Cannot read %s (%s); it is left out.', file, ME.message);
    return
end
try
    meta = jsondecode(char(v(1)));
catch
    meta = [];   % notes that are not JSON: another tool's file
end
end


function [v, ok] = matVars(file)
%matVars  Variable names in a .mat file (empty, OK false, when it cannot be read).
%   A -v7.3 file (HDF5) gives the names in its root group (hdf5Vars): a
%   few small reads, where whos('-file') also sizes every variable, which
%   over a network share is ~10 times slower. Other files go to whos.
ok = true;
try
    v = hdf5Vars(file);
    return
catch
end
try
    w = whos('-file', file);
    v = string({w.name});
catch ME
    v = string.empty(1,0);
    ok = false;
    warning('DatasetOutputs:Unreadable', 'Cannot read %s (%s); it is left out.', file, ME.message);
end
end


function v = hdf5Vars(file)
%hdf5Vars  The variables of a -v7.3 .mat: its HDF5 root group's links but MATLAB's own (#refs#, #subsystem#).
%   Errors when FILE is not an HDF5 file.
f = H5F.open(file, 'H5F_ACC_RDONLY', 'H5P_DEFAULT');
closeFile = onCleanup(@() H5F.close(f));
[~, ~, v] = H5L.iterate(f, 'H5_INDEX_NAME', 'H5_ITER_NATIVE', 0, @addLinkName, string.empty(1, 0));
v = v(~startsWith(v, "#"));
end


function [status, names] = addLinkName(~, name, names)
%addLinkName  H5L.iterate's callback: NAMES with NAME added; 0 = go on.
status = 0;
names(end+1) = string(name);
end


function S = loadMat(file, vars)
if isempty(vars)
    S = load(file);
else
    names = cellstr(vars);
    S = load(file, names{:});
end
end


function S = mergeExtract(S, T)
%mergeExtract  Add T's signals that S lacks; S (the newer file) wins.
if ~isfield(T, 'Y'); return; end
if ~isfield(S, 'Y'); S.Y = struct(); end
if ~isfield(S, 'info'); S.info = struct(); end
for sig = DatasetOutputs.SignalTypes
    if isfield(T.Y, sig) && ~isempty(T.Y.(sig)) ...
            && ~(isfield(S.Y, sig) && ~isempty(S.Y.(sig)))
        S.Y.(sig) = T.Y.(sig);
        if isfield(T, 'info') && isfield(T.info, sig)
            S.info.(sig) = T.info.(sig);
        end
    end
end
end


function S = trimToSignal(S, sig)
%trimToSignal  Keep only signal SIG in Y and info (as toMat's per-type files).
if isfield(S, 'Y') && isstruct(S.Y)
    if ~isfield(S.Y, sig) || isempty(S.Y.(sig))
        error('DatasetOutputs:SignalMissing', 'The extract holds no %s signal.', sig);
    end
    S.Y = struct(sig, S.Y.(sig));
end
if isfield(S, 'info') && isstruct(S.info)
    other = intersect(fieldnames(S.info), cellstr(setdiff(DatasetOutputs.SignalTypes, sig)));
    S.info = rmfield(S.info, other);
end
end
