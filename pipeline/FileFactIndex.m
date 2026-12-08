classdef FileFactIndex < handle
    % FileFactIndex  Facts about files, kept on this machine under each file's path, size and modification time.
    %   Finding out what a file holds (an output file's variables, a
    %   recording file's header) means opening it, and a scan that opens
    %   every file is slow. An index keeps those facts per file, so a later
    %   scan (in any MATLAB on this machine) opens only the files that are
    %   new or changed since. OutputFileIndex (the pipeline's output files)
    %   and RecordingFileIndex (the recordings' own files) each keep one, in
    %   a file of their own:
    %
    %     ix = FileFactIndex.open(file, MaxEntries=, Columns=, WarningId=, What=)
    %     facts = ix.lookup(key, bytes, modified)   % [] = not known, or changed since
    %     ix.store(key, bytes, modified, facts)
    %     ix.save()     % write what store added, merged with what the file holds now
    %
    %   KEY names the file (FileFactIndex.key(path): the path, lower-case on
    %   Windows; a caller may add to it to keep several facts of one file).
    %   BYTES and MODIFIED are the file's dir() bytes and datenum. FACTS is
    %   a scalar struct; the index does not look inside it, but every entry
    %   has the same fields (facts with other fields start the index
    %   again). With Columns "string" (the default) each fact is a string
    %   scalar; with "cell" it is any value.
    %
    %   open reads FILE once a session and hands back the same index after
    %   that; close forgets it (tests). The index keeps the MaxEntries
    %   entries stored last. Deleting the file costs only the next scan's
    %   time; a file that cannot be read counts as empty, and one that
    %   cannot be written warns once a session (WarningId, naming it WHAT).
    %   The file holds one variable, index: key, bytes, modified, stored and
    %   facts (one column per field).
    %
    %   See also OutputFileIndex, RecordingFileIndex.

    properties (SetAccess = private)
        File (1,1) string = ""
        MaxEntries (1,1) double = 20000
        Columns (1,1) string = "string"      % "string" | "cell": what a fact is
        WarningId (1,1) string = "FileFactIndex:Save"
        What (1,1) string = "file index"     % names the index in the warning
        Keys (:,1) string = strings(0, 1)
        Bytes (:,1) double = zeros(0, 1)
        Modified (:,1) double = zeros(0, 1)
        Stored (:,1) double = zeros(0, 1)    % datenum it was stored (MaxEntries keeps the latest)
        Facts struct = struct()              % one column per facts field
        Added (1,:) string = string.empty(1, 0)   % keys stored since the last save
    end

    properties (Access = private)
        Rows = []   % containers.Map key -> row
        Warned (1,1) logical = false
    end

    methods (Static)
        function ix = open(file, opts)
            %open  The index kept in FILE: read once a session, the same object after that.
            %   The options count when the file is first opened.
            arguments
                file (1,1) string
                opts.MaxEntries (1,1) double {mustBePositive} = 20000
                opts.Columns (1,1) string {mustBeMember(opts.Columns, ["string" "cell"])} = "string"
                opts.WarningId (1,1) string = "FileFactIndex:Save"
                opts.What (1,1) string = "file index"
            end
            held = FileFactIndex.held();
            k = char(file);
            if isKey(held, k)
                ix = held(k);
                if isvalid(ix); return; end
            end
            ix = FileFactIndex(file, opts);
            held(k) = ix; %#ok<NASGU> a handle: the map open keeps
        end

        function close(file)
            %close  Forget the index of FILE: what it stored and did not save is dropped.
            %   The index object is deleted, so whoever holds it opens the
            %   file again.
            held = FileFactIndex.held();
            k = char(string(file));
            if ~isKey(held, k); return; end
            ix = held(k);
            remove(held, k);
            if isvalid(ix); delete(ix); end
        end

        function k = key(file)
            %key  The key of the file FILE: its path, lower-case on Windows.
            k = string(file);
            if ispc; k = lower(k); end
        end
    end

    methods
        function facts = lookup(obj, key, bytes, modified)
            %lookup  The facts stored under KEY while the file has this size and modification time; [] otherwise.
            facts = [];
            k = char(key);
            if ~isKey(obj.Rows, k); return; end
            r = obj.Rows(k);
            if obj.Bytes(r) ~= bytes || obj.Modified(r) ~= modified; return; end
            facts = struct();
            for f = reshape(string(fieldnames(obj.Facts)), 1, [])
                if obj.Columns == "cell"
                    facts.(f) = obj.Facts.(f){r};
                else
                    facts.(f) = obj.Facts.(f)(r);
                end
            end
        end

        function store(obj, key, bytes, modified, facts)
            %store  Keep FACTS under KEY at this size and modification time (save writes them).
            arguments
                obj (1,1) FileFactIndex
                key (1,1) string
                bytes (1,1) double
                modified (1,1) double
                facts (1,1) struct
            end
            obj.put(key, bytes, modified, now, facts); %#ok<TNOW1> a datenum, as dir's
        end

        function save(obj)
            %save  Write the facts stored since the last save into the index file.
            %   What the file holds now (another MATLAB may have written it)
            %   is kept beside them; a key stored again replaces its entry.
            if isempty(obj.Added); return; end
            obj.writeMerged();
        end
    end

    methods (Static, Access = private)
        function m = held()
            %held  The indexes open in this session: containers.Map file -> FileFactIndex.
            persistent kept
            if isempty(kept)
                kept = containers.Map('KeyType', 'char', 'ValueType', 'any');
            end
            m = kept;
        end

        function D = noEntries()
            D = struct('key', strings(0, 1), 'bytes', zeros(0, 1), 'modified', zeros(0, 1), ...
                'stored', zeros(0, 1), 'facts', struct());
        end

        function D = readFile(file, columns)
            %readFile  The index file's entries (a struct of columns), or none when it is not there or cannot be read.
            D = FileFactIndex.noEntries();
            if ~isfile(file); return; end
            try
                L = load(file, 'index');
                I = L.index;
                n = numel(I.key);
                if columns == "cell"
                    isColumn = @(c) iscell(c) && numel(c) == n;
                else
                    isColumn = @(c) isstring(c) && numel(c) == n;
                end
                ok = isstruct(I.facts) && all(structfun(isColumn, I.facts)) ...
                    && numel(I.bytes) == n && numel(I.modified) == n && numel(I.stored) == n;
                if ok
                    D = struct('key', I.key(:), 'bytes', I.bytes(:), 'modified', I.modified(:), ...
                        'stored', I.stored(:), 'facts', structfun(@(c) c(:), I.facts, 'UniformOutput', false));
                end
            catch
            end
        end
    end

    methods (Access = private)
        function obj = FileFactIndex(file, opts)
            obj.File = file;
            obj.MaxEntries = opts.MaxEntries;
            obj.Columns = opts.Columns;
            obj.WarningId = opts.WarningId;
            obj.What = opts.What;
            obj.take(FileFactIndex.readFile(file, obj.Columns));
        end

        function take(obj, D)
            %take  Hold the entries D (readFile's columns) and nothing added.
            obj.Keys = D.key; obj.Bytes = D.bytes; obj.Modified = D.modified; obj.Stored = D.stored;
            obj.Facts = D.facts;
            obj.Rows = containers.Map('KeyType', 'char', 'ValueType', 'double');
            if ~isempty(obj.Keys)
                obj.Rows = containers.Map(cellstr(obj.Keys), num2cell(1:numel(obj.Keys)));
            end
            obj.Added = string.empty(1, 0);
        end

        function put(obj, k, bytes, modified, stored, facts)
            %put  Hold one entry (replacing one under the same key); facts with other fields start again.
            fields = string(fieldnames(facts));
            if ~isequal(sort(fields), sort(string(fieldnames(obj.Facts)))) && ~isempty(fieldnames(obj.Facts))
                obj.take(FileFactIndex.noEntries());
            end
            if isempty(fieldnames(obj.Facts))
                for f = reshape(fields, 1, [])
                    if obj.Columns == "cell"
                        obj.Facts.(f) = cell(numel(obj.Keys), 1);
                    else
                        obj.Facts.(f) = strings(numel(obj.Keys), 1);
                    end
                end
            end
            if isKey(obj.Rows, char(k))
                r = obj.Rows(char(k));
            else
                r = numel(obj.Keys) + 1;
                obj.Rows(char(k)) = r;
            end
            obj.Keys(r, 1) = k; obj.Bytes(r, 1) = bytes; obj.Modified(r, 1) = modified; obj.Stored(r, 1) = stored;
            for f = reshape(fields, 1, [])
                if obj.Columns == "cell"
                    obj.Facts.(f){r, 1} = facts.(f);
                else
                    obj.Facts.(f)(r, 1) = string(facts.(f));
                end
            end
            obj.Added(end+1) = k;   % a key put twice is listed twice; writeMerged takes each once
        end

        function writeMerged(obj)
            %writeMerged  The file's entries now, this index's added ones over them, the latest MaxEntries; written and held.
            mine = cellfun(@(k) obj.Rows(k), cellstr(unique(obj.Added, 'stable')));
            added = struct('key', obj.Keys(mine), 'bytes', obj.Bytes(mine), 'modified', obj.Modified(mine), 'stored', obj.Stored(mine));
            added.facts = structfun(@(c) c(mine), obj.Facts, 'UniformOutput', false);
            obj.take(FileFactIndex.readFile(obj.File, obj.Columns));   % what another MATLAB wrote meanwhile
            for i = 1:numel(added.key)
                facts = struct();
                for f = reshape(string(fieldnames(added.facts)), 1, [])
                    if obj.Columns == "cell"
                        facts.(f) = added.facts.(f){i};
                    else
                        facts.(f) = added.facts.(f)(i);
                    end
                end
                obj.put(added.key(i), added.bytes(i), added.modified(i), added.stored(i), facts);
            end
            if numel(obj.Keys) > obj.MaxEntries
                [~, o] = sort(obj.Stored, 'descend');
                keep = sort(o(1:obj.MaxEntries));
                D = struct('key', obj.Keys(keep), 'bytes', obj.Bytes(keep), 'modified', obj.Modified(keep), ...
                    'stored', obj.Stored(keep), 'facts', structfun(@(c) c(keep), obj.Facts, 'UniformOutput', false));
                obj.take(D);
            end
            index = struct('key', obj.Keys, 'bytes', obj.Bytes, 'modified', obj.Modified, ...
                'stored', obj.Stored, 'facts', obj.Facts);   % saved by name
            try
                folder = fileparts(obj.File);
                if folder ~= "" && ~isfolder(folder); mkdir(folder); end
                [~, tag] = fileparts(tempname);
                tmp = obj.File + "." + string(tag) + ".mat";
                save(tmp, 'index', '-v7');
                movefile(tmp, obj.File, 'f');   % whole, so another MATLAB never reads it half written
            catch ME
                if ~obj.Warned
                    warning(obj.WarningId, 'Cannot write the %s %s (%s); the next scan opens the files again.', ...
                        obj.What, obj.File, ME.message);
                    obj.Warned = true;
                end
            end
            obj.Added = string.empty(1, 0);
        end
    end
end
