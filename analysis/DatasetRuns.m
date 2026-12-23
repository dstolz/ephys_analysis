classdef DatasetRuns < handle
    %DatasetRuns  Per-dataset results, computed once and kept: a run engine and its cache.
    %   R = DatasetRuns() keeps one entry per (name, dataset key): the
    %   identity of what was computed (its idText), the stamp of the
    %   dataset's outputs it was computed from (outputsStamp), the status
    %   ("done" or "skipped"), a message, the seconds it took and the
    %   value. run() computes a function over datasets, reporting progress
    %   and stopping on a cancel, and reuses each dataset's entry while its
    %   identity and its stamp are the same:
    %
    %     runs = DatasetRuns();
    %     [values, T] = runs.run(runner, keys, @(src) height(src.trials), Name="nTrials");
    %     [values, T] = runs.run(runner, keys, fn, Name="psth", Id=ID);   % again: "cached", no I/O
    %
    %   epochMatrix keeps its parts here, and EphysDatasetBrowser.forEach keeps
    %   any per-dataset code's results.
    %
    %   MaxIds (default 1) is how many identities (settings) are kept per
    %   name and dataset: with 1, a new id replaces the entry; with more,
    %   the entries of earlier ids stay (switching back to them computes
    %   nothing) and the one used least recently goes once there are more.
    %   An entry of another stamp (the outputs changed) is dropped when the
    %   dataset is computed, whatever its id.
    %
    %   [VALUES, T] = run(R, SOURCE, KEYS, FN, Name=Value)
    %     SOURCE   an EphysAnalysisRunner that has found its datasets (each
    %              dataset's source is SOURCE.source(key), its outputs
    %              SOURCE.Outputs(k)), or a function SRC = SOURCE(key)
    %     KEYS     the dataset keys (string), in the order of VALUES and T
    %     FN       VALUE = FN(SRC), FN(SRC, INFO) or FN(SRC, INFO, CHECK) by
    %              nargin(FN): INFO is the dataset's row of Info (a one-row
    %              table; key and name without Info), CHECK the CheckFcn
    %              (a function that does nothing without one)
    %     VALUES   {numel(KEYS) x 1}: each dataset's value ([] where skipped,
    %              failed or canceled)
    %     T        table, one row per key: key, name, status ("done" =
    %              computed now, "cached" = the kept value, "skipped",
    %              "error" or "canceled"), message, seconds (what the
    %              computation took; a cached or skipped entry's, when it
    %              was computed). R.Last holds it too, also after a cancel
    %   Options
    %     Name         the cache name ("" = keep nothing: compute every
    %                  dataset, store none)
    %     Id           the identity of what FN computes (any value
    %                  jsonencode takes; see idText). A kept entry is used
    %                  only while its id text equals this one. Default:
    %                  defaultId(FN), FN's text and, for an anonymous
    %                  function, the values it captured. Edits to the code
    %                  FN calls do not change it: pass Recompute=true then
    %     StampFcn     STAMP = StampFcn(key): text that changes when the
    %                  dataset's outputs change (e.g. outputsStamp of its
    %                  DatasetOutputs), called before each dataset. A kept
    %                  entry, done or skipped, is used only while its stamp
    %                  equals this one; otherwise the dataset is computed
    %                  again, as for another id. A runner's source and
    %                  loaded data (also those a DatasetCache holds) read
    %                  under another stamp are dropped first, so a dataset
    %                  sorted or curated since is read again. []
    %                  (default): stamps are not compared, and the entries
    %                  computed keep "" as their stamp
    %     Info         table with a key column (and any others, e.g. name,
    %                  subject, date, tags): the row passed to FN; its name
    %                  column names the datasets in T
    %     Recompute    false (default); true: drop NAME's kept entries of
    %                  KEYS first, then compute every dataset, so a run that
    %                  fails or is canceled partway leaves no old entry of
    %                  the datasets it did not finish
    %     ProgressFcn  ProgressFcn(fraction, message) before each dataset
    %     CheckFcn     CheckFcn() called before each dataset, and passed to
    %                  FN as CHECK for its own cancel points
    %     LogFcn       LogFcn(message) after each dataset ([] = quiet, the
    %                  default)
    %     SkipIds      error identifiers that mean "nothing to compute"
    %                  (e.g. "selectUnits:NoUnits"): such a dataset is kept
    %                  as "skipped" with the message, and reported so
    %                  without I/O while the id and the stamp hold
    %     ReleaseFcn   ReleaseFcn(SRC) after each dataset computed here (not
    %                  one reused): the default clears SRC.outputs' cache
    %                  (DatasetOutputs.clearCache), so one dataset's signals
    %                  are held at a time; [] = none. A dataset computed on
    %                  a worker is always released with the default (its
    %                  source is the worker's own)
    %     LocalFcn     TF = LocalFcn(key), with Workers: true computes the
    %                  dataset here, not on a worker (e.g. its data are in
    %                  memory here: DatasetCache). Called once per dataset to
    %                  compute, in KEYS' order, before any goes to the
    %                  workers; [] (default) = none here
    %     Workers      0 (default): compute here, one dataset after the
    %                  other. N >= 1: when two or more datasets are to be
    %                  computed, compute up to N at once on process workers
    %                  (Parallel Computing Toolbox, parfeval): the open
    %                  process pool, else one of N workers started (parpool
    %                  "Processes"; it stays open until its idle timeout).
    %                  The stamps, the kept entries and the reports stay
    %                  here; a worker loads the dataset's source itself
    %                  (loadAnalysisSource of the runner's outputs, sent
    %                  without the data their cache holds here, which stay;
    %                  or SOURCE(key)), runs FN with
    %                  a CHECK that does nothing, and releases the source.
    %                  FN, SOURCE (a function) and what they capture are
    %                  copied to the workers: a handle they capture is a copy
    %                  there. ProgressFcn and LogFcn report each dataset as
    %                  it finishes; CheckFcn is called here while waiting,
    %                  and a cancel stops the workers' datasets. Without the
    %                  toolbox, or when no process pool can be had, the
    %                  datasets are computed here with the warning
    %                  DatasetRuns:Serial. On a worker Workers is ignored
    %   A dataset's kept entry (of this id, and with MaxIds 1 of any id) is
    %   dropped before the dataset is computed, so
    %   whatever happens next never leaves an old value behind. Any error
    %   but a skip leaves no entry: the dataset is "error", with the
    %   warning DatasetRuns:DatasetFailed, and is tried again next run (an
    %   error of StampFcn too, which leaves the entry as it was). An error
    %   whose identifier ends in ":Canceled" (from ProgressFcn, CheckFcn,
    %   StampFcn, SOURCE or FN) marks that dataset and the ones after it
    %   "canceled" (with Workers: every dataset not finished), keeps the
    %   ones finished, and raises DatasetRuns:Canceled (the original error
    %   as its cause).
    %
    %   Other methods
    %     ST = status(R, NAME, KEYS, ID, Stamps=)   per key: "current" (a
    %                  "done" entry of that id), "skipped" (a "skipped"
    %                  one), "old" (only entries of other ids, or, with
    %                  Stamps (text, one per key), of another stamp) or ""
    %                  (none)
    %     V = value(R, NAME, KEY, ID)   the kept value of that id ([] when
    %                  none); without ID, the entry used last, whatever its id
    %     M = message(R, NAME, KEY, ID)   the kept message: why a skipped
    %                  dataset was skipped ("" when none, or when it was
    %                  done); ID as for value
    %     forget(R), forget(R, NAME), forget(R, NAME, KEYS)   drop entries
    %                  (every one, NAME's, NAME's of KEYS; empty KEYS drops
    %                  nothing)
    %     S = toStruct(R); R = DatasetRuns.fromStruct(S)   a struct that
    %                  save(..., '-v7.3') holds, and back. A struct of an
    %                  older version gives an empty DatasetRuns, with the
    %                  warning DatasetRuns:OldVersion: its results are
    %                  computed again
    %     TXT = DatasetRuns.idText(ID)   the canonical text of an id
    %     ID = DatasetRuns.defaultId(FN)   run's default Id
    %
    %   Errors: DatasetRuns:Canceled, DatasetRuns:NeedId (no Id, and FN
    %   captured a value jsonencode cannot write, e.g. a handle or another
    %   function), DatasetRuns:BadSource, DatasetRuns:BadStruct. Warnings:
    %   DatasetRuns:DatasetFailed, DatasetRuns:OldVersion, DatasetRuns:Serial.
    %
    %   See also epochMatrix, epochMatrixSettings, outputsStamp,
    %   EphysAnalysisRunner.

    properties (SetAccess = private)
        Entries   % struct array: name, key, idText, stamp, status ("done" | "skipped"), message, seconds, value, created; of one name and key, the one used last is last
        Last table = table()   % the last run's T
    end

    properties
        MaxIds (1,1) double {mustBeInteger, mustBePositive} = 1   % the ids (settings) kept per name and dataset; the least recently used goes first
    end

    properties (Constant, Hidden)
        Schema = "dataset-runs"
        Version = 2   % 2: entries hold the outputs' stamp
    end

    methods
        function obj = DatasetRuns()
            obj.Entries = DatasetRuns.emptyEntries();
        end

        function [values, T] = run(obj, source, keys, fn, opts)
            %run  FN over the datasets KEYS of SOURCE, reusing the kept values (see the class help).
            arguments
                obj
                source
                keys
                fn (1,1) function_handle
                opts.Name (1,1) string = ""
                opts.Id = []
                opts.Info = []
                opts.Recompute (1,1) logical = false
                opts.ProgressFcn = []
                opts.CheckFcn = []
                opts.LogFcn = []
                opts.SkipIds (1,:) string = string.empty(1, 0)
                opts.ReleaseFcn = @releaseOutputs
                opts.StampFcn = []
                opts.Workers (1,1) double {mustBeInteger, mustBeNonnegative} = 0
                opts.LocalFcn = []
            end
            isRunner = isa(source, 'EphysAnalysisRunner');
            if ~isRunner && ~isa(source, 'function_handle')
                error('DatasetRuns:BadSource', 'SOURCE must be an EphysAnalysisRunner or a function @(key) src.');
            end
            keys = reshape(string(keys), [], 1);
            n = numel(keys);
            id = opts.Id;
            if isempty(id); id = DatasetRuns.defaultId(fn); end
            txt = DatasetRuns.idText(id);
            keep = opts.Name ~= "";
            check = opts.CheckFcn;
            if isempty(check); check = @() []; end
            say = opts.LogFcn;
            if isempty(say); say = @(msg) []; end
            nIn = nargin(fn);
            info = opts.Info;
            if ~isempty(info) && ~istable(info)
                error('DatasetRuns:BadSource', 'Info must be a table with a key column.');
            end
            useStamp = ~isempty(opts.StampFcn);
            if useStamp && ~isa(opts.StampFcn, 'function_handle')
                error('DatasetRuns:BadSource', 'StampFcn must be a function @(key) text.');
            end
            if keep && opts.Recompute
                obj.forget(opts.Name, keys);   % nothing old outlives a recompute stopped partway
            end

            names = keys;
            for j = 1:n
                names(j) = nameOf(keys(j), info, source, isRunner);
            end
            T = table(keys, names, strings(n, 1), strings(n, 1), NaN(n, 1), ...
                'VariableNames', {'key', 'name', 'status', 'message', 'seconds'});
            values = cell(n, 1);
            obj.Last = T;
            ctx = struct('keep', keep, 'name', opts.Name, 'txt', txt, 'skipIds', opts.SkipIds, 'n', n);
            ctx.say = say;

            % with Workers, the datasets to compute are gathered here and computed after the loop (computeTodo)
            par = opts.Workers >= 1 && ~onWorker();
            todo = zeros(1, 0);
            stamps = strings(n, 1);
            for j = 1:n
                key = keys(j);
                try
                    if ~isempty(opts.ProgressFcn)
                        if par
                            opts.ProgressFcn(nnz(T.status ~= "") / n, sprintf('Checking %d/%d %s', j, n, names(j)));
                        else
                            opts.ProgressFcn((j - 1) / n, sprintf('%d/%d %s', j, n, names(j)));
                        end
                    end
                    check();
                catch ME
                    if isCancel(ME); obj.cancelAt(T, [todo j:n], ME); end
                    rethrow(ME);
                end

                stamp = "";
                if useStamp
                    try
                        stamp = stampText(opts.StampFcn(key));
                    catch ME
                        if isCancel(ME); obj.cancelAt(T, [todo j:n], ME); end
                        T.status(j) = "error";
                        T.message(j) = "outputs stamp: " + string(ME.message);
                        warning('DatasetRuns:DatasetFailed', '%s failed: %s', names(j), T.message(j));
                        obj.Last = T;
                        say(sprintf('%s (%d/%d): error: %s', names(j), j, n, T.message(j)));
                        continue
                    end
                end
                stamps(j) = stamp;

                e = obj.entryIndex(opts.Name, key, txt);
                if keep && ~opts.Recompute && ~isempty(e) && (~useStamp || obj.Entries(e).stamp == stamp)
                    E = obj.Entries(e);
                    obj.touch(e);
                    if E.status == "done"
                        T.status(j) = "cached";
                        values{j} = E.value;
                    else
                        T.status(j) = E.status;
                    end
                    T.message(j) = E.message;
                    T.seconds(j) = E.seconds;
                    obj.Last = T;
                    say(sprintf('%s (%d/%d): %s', names(j), j, n, T.status(j)));
                    continue
                end
                if useStamp && isRunner; source.freshOutputs(key, stamp); end   % the source and data loaded from other outputs go
                if keep
                    obj.dropBefore(opts.Name, key, txt, stamp, useStamp);   % an error or a cancel below must not leave the old value
                end
                if par && ~(~isempty(opts.LocalFcn) && opts.LocalFcn(key))
                    todo(end+1) = j; %#ok<AGROW>
                    continue
                end

                res = computeOne(sourceLoader(source, isRunner, key, false), fn, nIn, infoRow(info, key, names(j)), ...
                    check, opts.ReleaseFcn);
                [T, values, canceled] = obj.settle(T, values, j, res, stamp, ctx);
                if canceled; obj.cancelAt(T, [j todo j+1:n], res.error); end   % (todo: those waiting for the workers)
            end
            if ~isempty(todo)
                job = struct('isRunner', isRunner, 'fn', fn, 'nIn', nIn, 'check', check, 'workers', opts.Workers);
                job.source = source;
                job.info = info;
                job.progress = opts.ProgressFcn;
                job.release = opts.ReleaseFcn;
                [T, values] = obj.computeTodo(T, values, todo, stamps, job, ctx);
            end
            obj.Last = T;
        end

        function st = status(obj, name, keys, id, opts)
            %status  Per key: "current", "skipped", "old" or "" (see the class help).
            %   Stamps= (text, one per key; [] = not compared): an entry of
            %   another stamp is "old", as run would compute it again.
            arguments
                obj
                name (1,1) string
                keys
                id
                opts.Stamps = []
            end
            keys = reshape(string(keys), [], 1);
            txt = DatasetRuns.idText(id);
            useStamp = ~isempty(opts.Stamps);
            if useStamp
                stamps = reshape(string(opts.Stamps), [], 1);
                if numel(stamps) ~= numel(keys)
                    error('DatasetRuns:BadSource', 'Stamps needs one stamp per key (%d, got %d).', numel(keys), numel(stamps));
                end
                stamps(ismissing(stamps)) = "";
            end
            st = strings(numel(keys), 1);
            for j = 1:numel(keys)
                if isempty(obj.entryIndex(name, keys(j))); continue; end
                e = obj.entryIndex(name, keys(j), txt);
                if isempty(e) || (useStamp && obj.Entries(e).stamp ~= stamps(j))
                    st(j) = "old";
                elseif obj.Entries(e).status == "done"
                    st(j) = "current";
                else
                    st(j) = "skipped";
                end
            end
        end

        function v = value(obj, name, key, id)
            %value  The kept value of (NAME, KEY) and ID; without ID, the entry used last whatever its id; [] when none.
            v = [];
            if nargin < 4
                e = obj.entryIndex(string(name), string(key));
            else
                e = obj.entryIndex(string(name), string(key), DatasetRuns.idText(id));
            end
            if ~isempty(e); v = obj.Entries(e).value; end
        end

        function m = message(obj, name, key, id)
            %message  The message kept with (NAME, KEY) and ID (without ID, the entry used last): why a dataset was skipped ("" for none, or when it was done).
            m = "";
            if nargin < 4
                e = obj.entryIndex(string(name), string(key));
            else
                e = obj.entryIndex(string(name), string(key), DatasetRuns.idText(id));
            end
            if ~isempty(e); m = string(obj.Entries(e).message); end
        end

        function set.MaxIds(obj, n)
            obj.MaxIds = n;
            obj.trim();
        end

        function forget(obj, name, keys)
            %forget  Drop entries: every one, NAME's, or NAME's for KEYS (empty KEYS: none).
            if nargin < 2
                obj.Entries = DatasetRuns.emptyEntries();
                return
            end
            if isempty(obj.Entries); return; end
            drop = [obj.Entries.name] == string(name);
            if nargin > 2
                if isempty(keys); return; end
                drop = drop & ismember([obj.Entries.key], reshape(string(keys), 1, []));
            end
            obj.Entries(drop) = [];
        end

        function s = toStruct(obj)
            %toStruct  schema, version and entries: a struct save(..., '-v7.3') holds.
            s = struct('schema', DatasetRuns.Schema, 'version', DatasetRuns.Version, 'entries', obj.Entries);
        end
    end

    methods (Static)
        function obj = fromStruct(s)
            %fromStruct  The DatasetRuns that toStruct gave S.
            if ~(isstruct(s) && isscalar(s) && isfield(s, 'schema') && string(s.schema) == DatasetRuns.Schema ...
                    && isfield(s, 'entries'))
                error('DatasetRuns:BadStruct', 'Not a DatasetRuns struct (schema "%s").', DatasetRuns.Schema);
            end
            if s.version > DatasetRuns.Version
                error('DatasetRuns:BadStruct', 'DatasetRuns version %g is newer than this code reads (%d).', ...
                    s.version, DatasetRuns.Version);
            end
            obj = DatasetRuns();
            E = s.entries;
            if s.version < DatasetRuns.Version
                warning('DatasetRuns:OldVersion', ['These kept results are of DatasetRuns version %g, older than ' ...
                    'this code''s (%d): their %d entries are dropped, and computed again when next asked for.'], ...
                    s.version, DatasetRuns.Version, numel(E));
                return
            end
            if isempty(E); return; end
            need = string(fieldnames(DatasetRuns.emptyEntries()));
            if ~isstruct(E) || ~all(isfield(E, need))
                error('DatasetRuns:BadStruct', 'The entries need the fields %s.', strjoin(need, ", "));
            end
            E = reshape(E, 1, []);
            for i = 1:numel(E)
                for f = ["name" "key" "idText" "stamp" "status" "message"]
                    E(i).(f) = string(E(i).(f));
                end
            end
            obj.Entries = orderfields(E, DatasetRuns.emptyEntries());
        end

        function txt = idText(id)
            %idText  The canonical text of an id: jsonencode, non-finite numbers as strings.
            %   TXT = DatasetRuns.idText(ID) sorts every struct's fields
            %   by name, writes Inf, -Inf and NaN as the strings "Inf",
            %   "-Inf" and "NaN" (stringifyNonFinite) and encodes the
            %   result (jsonencode), so the text is the same for row and
            %   column vectors, for char and string, and after the id has
            %   been written to JSON and read back (jsondecode), as long as
            %   the reader gives back the same values. An id that is
            %   already text is encoded like any other value.
            try
                txt = string(jsonencode(stringifyNonFinite(sortFields(id))));
            catch ME
                error('DatasetRuns:NeedId', 'The id cannot be written as JSON: %s', ME.message);
            end
        end

        function id = defaultId(fn)
            %defaultId  run's default Id: FN's text and, for an anonymous function, what it captured.
            %   DatasetRuns:NeedId when a captured value cannot be written
            %   as JSON (a handle object, another function, ...): pass Id.
            f = functions(fn);
            id = struct('function', string(func2str(fn)));
            if string(f.type) ~= "anonymous"; return; end
            ws = struct();
            if isfield(f, 'workspace') && ~isempty(f.workspace)
                ws = f.workspace;
                if iscell(ws); ws = ws{1}; end
            end
            bad = unencodable(ws, "");
            if bad ~= ""
                error('DatasetRuns:NeedId', ['The function captures %s, which cannot be written as JSON, so it ' ...
                    'cannot be part of the cache identity: pass Id= (any value that names what the function ' ...
                    'computes).'], bad);
            end
            id.workspace = ws;
            try
                DatasetRuns.idText(id);
            catch ME
                error('DatasetRuns:NeedId', '%s Pass Id=.', ME.message);
            end
        end
    end

    methods (Access = private)
        function e = entryIndex(obj, name, key, txt)
            %entryIndex  The entry of (NAME, KEY) and id text TXT; without TXT, the one used last whatever its id ([] = none).
            e = [];
            if isempty(obj.Entries) || name == ""; return; end
            hit = [obj.Entries.name] == name & [obj.Entries.key] == key;
            if nargin > 3; hit = hit & [obj.Entries.idText] == txt; end
            e = find(hit, 1, 'last');
        end

        function touch(obj, e)
            %touch  Entry E was used: it goes last (with MaxIds above 1 the first of its name and key goes first).
            if obj.MaxIds <= 1 || e == numel(obj.Entries); return; end
            E = obj.Entries(e);
            obj.Entries(e) = [];
            obj.Entries(end+1) = E;
        end

        function dropBefore(obj, name, key, txt, stamp, useStamp)
            %dropBefore  Before (NAME, KEY) is computed for id TXT: drop its entry of that id, those of another stamp, and with MaxIds 1 every one.
            if isempty(obj.Entries); return; end
            drop = [obj.Entries.name] == name & [obj.Entries.key] == key;
            if obj.MaxIds > 1
                other = [obj.Entries.idText] ~= txt;
                if useStamp; other = other & [obj.Entries.stamp] == stamp; end
                drop = drop & ~other;
            end
            obj.Entries(drop) = [];
        end

        function store(obj, name, key, txt, stamp, status, message, seconds, value)
            E = struct('name', name, 'key', key, 'idText', txt, 'stamp', stamp, 'status', status, 'message', string(message), ...
                'seconds', seconds, 'value', {value}, 'created', datetime('now'));
            e = obj.entryIndex(name, key, txt);
            if ~isempty(e); obj.Entries(e) = []; end
            if obj.MaxIds <= 1
                e = obj.entryIndex(name, key);
                if ~isempty(e); obj.Entries(e) = []; end
            end
            obj.Entries(end+1) = E;
            obj.trim();
        end

        function trim(obj)
            %trim  At most MaxIds entries per name and key: the ones used least recently (first) go.
            E = obj.Entries;
            if numel(E) <= obj.MaxIds; return; end
            [~, ~, g] = unique([E.name] + char(31) + [E.key]);
            drop = false(1, numel(E));
            for k = 1:max(g)
                at = find(g(:).' == k);
                if numel(at) > obj.MaxIds; drop(at(1:end - obj.MaxIds)) = true; end
            end
            if any(drop); obj.Entries(drop) = []; end
        end

        function [T, values, canceled] = settle(obj, T, values, j, res, stamp, ctx)
            %settle  Take dataset J's computeOne result RES: its row of T, its value, its entry, its log line.
            %   CANCELED: RES.error is a cancel; T has only the seconds, and
            %   the caller raises it (cancelAt).
            canceled = false;
            T.seconds(j) = res.seconds;
            ME = res.error;
            if isempty(ME)
                values{j} = res.value;
                T.status(j) = "done";
                if ctx.keep; obj.store(ctx.name, T.key(j), ctx.txt, stamp, "done", "", T.seconds(j), res.value); end
            elseif isCancel(ME)
                canceled = true;
                return
            else
                T.message(j) = string(ME.message);
                if ismember(string(ME.identifier), ctx.skipIds)
                    T.status(j) = "skipped";
                    if ctx.keep; obj.store(ctx.name, T.key(j), ctx.txt, stamp, "skipped", T.message(j), T.seconds(j), []); end
                else
                    T.status(j) = "error";
                    warning('DatasetRuns:DatasetFailed', '%s failed: %s', T.name(j), ME.message);
                end
            end
            obj.Last = T;
            msg = sprintf('%s (%d/%d): %s, %.1f s', T.name(j), j, ctx.n, T.status(j), T.seconds(j));
            if T.message(j) ~= ""; msg = msg + ": " + T.message(j); end
            ctx.say(msg);
        end

        function [T, values] = computeTodo(obj, T, values, todo, stamps, job, ctx)
            %computeTodo  The datasets TODO (rows of T) on process workers (run's Workers), else here.
            %   Two or more go to the workers, at most as many at once as
            %   there are workers; each is taken as it finishes. One, or no
            %   process pool (DatasetRuns:Serial), computes them here.
            pool = [];
            cap = 1;
            if numel(todo) >= 2
                [pool, cap, why] = workerPool(job.workers, ctx.say);
                if isempty(pool)
                    warning('DatasetRuns:Serial', 'The datasets are computed here, not on workers: %s.', why);
                end
            end
            nDone = ctx.n - numel(todo);   % reused, skipped or failed before
            if isempty(pool)
                for i = 1:numel(todo)
                    j = todo(i);
                    try
                        report(job, (nDone + i - 1) / ctx.n, sprintf('%d/%d %s', j, ctx.n, T.name(j)));
                        job.check();
                    catch ME
                        if isCancel(ME); obj.cancelAt(T, todo(i:end), ME); end
                        rethrow(ME);
                    end
                    res = computeOne(sourceLoader(job.source, job.isRunner, T.key(j), false), job.fn, job.nIn, ...
                        infoRow(job.info, T.key(j), T.name(j)), job.check, job.release);
                    [T, values, canceled] = obj.settle(T, values, j, res, stamps(j), ctx);
                    if canceled; obj.cancelAt(T, todo(i:end), res.error); end
                end
                return
            end

            ctx.say(sprintf('Computing %d dataset(s) on %d workers ...', numel(todo), cap));
            report(job, nDone / ctx.n, sprintf('%d dataset(s) on %d workers ...', numel(todo), cap));
            F = parallel.FevalFuture.empty(1, 0);
            of = zeros(1, 0);          % F(i) computes row of(i) of T
            active = false(1, 0);
            next = 1;
            try
                while next <= numel(todo) || any(active)
                    while next <= numel(todo) && nnz(active) < cap
                        j = todo(next);
                        next = next + 1;
                        try
                            [load, out] = sourceLoader(job.source, job.isRunner, T.key(j), true);
                        catch ME
                            [T, values] = obj.settle(T, values, j, failed(ME), stamps(j), ctx);
                            nDone = nDone + 1;
                            continue
                        end
                        kept = [];
                        if ~isempty(out); kept = out.detachCache(); end   % the outputs go to the worker without the data held here
                        try
                            F(end+1) = parfeval(pool, @DatasetRuns.computeRemote, 1, load, job.fn, job.nIn, ...
                                infoRow(job.info, T.key(j), T.name(j))); %#ok<AGROW> released there with the default (ReleaseFcn may hold handles of this MATLAB)
                        catch ME
                            if ~isempty(out); out.attachCache(kept); end
                            rethrow(ME);
                        end
                        if ~isempty(out); out.attachCache(kept); end
                        of(end+1) = j; %#ok<AGROW>
                        active(end+1) = true; %#ok<AGROW>
                    end
                    if ~any(active); continue; end
                    try
                        job.check();
                    catch ME
                        if isCancel(ME); obj.cancelAt(T, [of(active) todo(next:end)], ME); end
                        rethrow(ME);
                    end
                    live = find(active);
                    try
                        [i, res] = fetchNext(F(live), 0.25);
                    catch ME   % a worker failed outside FN (it died, ran out of memory, ...)
                        bad = live(arrayfun(@(f) ~isempty(f.Error), F(live)));
                        if isempty(bad); rethrow(ME); end
                        for i = bad
                            active(i) = false;
                            [T, values] = obj.settle(T, values, of(i), failed(F(i).Error), stamps(of(i)), ctx);
                            nDone = nDone + 1;
                        end
                        continue
                    end
                    if isempty(i); continue; end
                    i = live(i);
                    active(i) = false;
                    j = of(i);
                    [T, values, canceled] = obj.settle(T, values, j, res, stamps(j), ctx);
                    if canceled; obj.cancelAt(T, [j of(active) todo(next:end)], res.error); end
                    nDone = nDone + 1;
                    report(job, nDone / ctx.n, sprintf('%d/%d %s (%d running on %d workers)', ...
                        nDone, ctx.n, T.name(j), nnz(active), cap));
                end
            catch ME
                if any(active); cancel(F(active)); end   % a cancel or an error here stops the workers' datasets
                rethrow(ME);
            end
        end

        function cancelAt(obj, T, idx, ME)
            %cancelAt  Mark the datasets IDX (rows of T; IDX(1) the one canceled at) canceled, keep T, raise DatasetRuns:Canceled.
            T.status(idx) = "canceled";
            T.message(idx(1)) = string(ME.message);
            obj.Last = T;
            nDone = nnz(ismember(T.status, ["done" "cached"]));
            C = MException('DatasetRuns:Canceled', 'Canceled at %s (%d of %d): %d dataset(s) finished are kept.', ...
                T.name(idx(1)), idx(1), height(T), nDone);
            C = C.addCause(ME);
            throwAsCaller(C);
        end
    end

    methods (Static, Hidden)
        function res = computeRemote(load, fn, nIn, row)
            %computeRemote  computeOne on a process worker (run's Workers): FN's CHECK does nothing there; the source is released with the default.
            res = computeOne(load, fn, nIn, row, @() [], @releaseOutputs);
        end
    end

    methods (Static, Access = private)
        function E = emptyEntries()
            E = struct('name', {}, 'key', {}, 'idText', {}, 'stamp', {}, 'status', {}, 'message', {}, 'seconds', {}, ...
                'value', {}, 'created', {});
            E = reshape(E, 1, 0);
        end
    end
end


function tf = isCancel(ME)
tf = endsWith(string(ME.identifier), ":Canceled");
end


function s = stampText(v)
%stampText  A StampFcn's value as one string ("" for empty or missing; several lines joined).
if isempty(v)
    s = "";
    return
end
if ~(isstring(v) || ischar(v) || iscellstr(v))
    error('DatasetRuns:BadSource', 'StampFcn must return text (got a %s).', class(v));
end
s = string(v);
s(ismissing(s)) = "";
s = strjoin(reshape(s, 1, []), newline);
end


function releaseOutputs(src)
%releaseOutputs  The default ReleaseFcn: clear the source's outputs cache (its signals, sorting).
if isstruct(src) && isscalar(src) && isfield(src, 'outputs') && isa(src.outputs, 'DatasetOutputs')
    src.outputs.clearCache();
end
end


function release(fcn, src)
if isempty(fcn) || isempty(src); return; end
fcn(src);
end


function res = computeOne(load, fn, nIn, row, check, releaseFcn)
%computeOne  Load one dataset's source (LOAD()), compute FN on it, release it: RES.value, .seconds, .error ([] = none).
res = struct('value', [], 'seconds', NaN, 'error', []);
t0 = tic;
src = [];
try
    src = load();
    if nIn == 0
        v = fn();
    elseif nIn == 1
        v = fn(src);
    elseif nIn == 2
        v = fn(src, row);
    else   % 3 or more, or varargin
        v = fn(src, row, check);
    end
    res.value = v;
catch ME
    res.error = ME;
end
res.seconds = toc(t0);
release(releaseFcn, src);
end


function res = failed(ME)
%failed  A computeOne result of an error raised before or around FN.
res = struct('value', [], 'seconds', NaN, 'error', ME);
end


function [load, out] = sourceLoader(source, isRunner, key, remote)
%sourceLoader  LOAD() gives dataset KEY's source: SOURCE(key), the runner's, or (REMOTE) loaded afresh from its outputs.
%   REMOTE is for a worker: it captures only the dataset's outputs OUT, not
%   the runner; the caller takes OUT's cache out while LOAD is sent
%   (DatasetOutputs.detachCache), so the data held here are not copied
%   there and stay here. OUT is [] otherwise.
out = [];
if ~isRunner
    load = @() source(key);
elseif ~remote
    load = @() source.source(runnerIndex(source, key));
else
    out = source.Outputs(runnerIndex(source, key));
    load = @() loadAnalysisSource(out, Key=key);
end
end


function k = runnerIndex(runner, key)
k = runner.index(key);
if k == 0
    error('DatasetRuns:BadSource', 'The runner has no dataset "%s".', key);
end
end


function [pool, cap, why] = workerPool(n, say)
%workerPool  The process pool for run's Workers N, and how many datasets go to it at once ([] and WHY when none).
%   The open process pool is used (at most N of its workers); with none
%   open, one of N workers is started.
pool = [];
cap = 1;
why = "";
if ~(~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox'))
    why = "the Parallel Computing Toolbox is not available";
    return
end
p = gcp('nocreate');
if isempty(p)
    say(sprintf('Starting %d workers ...', n));
    try
        p = parpool("Processes", n);
    catch ME
        why = "no process pool could be started (" + string(ME.message) + ")";
        return
    end
end
if ~isa(p, 'parallel.ProcessPool')
    why = "the open pool is a " + string(class(p)) + ", not a process pool";
    return
end
pool = p;
cap = min(n, p.NumWorkers);
end


function tf = onWorker()
%onWorker  This MATLAB is a parallel worker (run's Workers is ignored there).
tf = exist('getCurrentTask', 'file') > 0 && ~isempty(getCurrentTask());
end


function report(job, fraction, message)
if ~isempty(job.progress); job.progress(fraction, message); end
end


function name = nameOf(key, info, source, isRunner)
%nameOf  A dataset's name: Info's name column, else the runner's name, else the key.
name = key;
if ~isempty(info) && ismember("name", string(info.Properties.VariableNames)) && ismember("key", string(info.Properties.VariableNames))
    r = find(string(info.key) == key, 1);
    if ~isempty(r) && string(info.name(r)) ~= ""
        name = string(info.name(r));
        return
    end
end
if isRunner
    k = source.index(key);
    if k > 0; name = source.Names(k); end
end
end


function row = infoRow(info, key, name)
%infoRow  The dataset's row of Info; a key and name table without one.
if ~isempty(info) && ismember("key", string(info.Properties.VariableNames))
    r = find(string(info.key) == key, 1);
    if ~isempty(r)
        row = info(r, :);
        return
    end
end
row = table(key, name, 'VariableNames', {'key', 'name'});
end


function v = sortFields(v)
%sortFields  Every struct's fields in name order, recursively (struct arrays and cells too).
if isstruct(v)
    if ~isempty(fieldnames(v)); v = orderfields(v); end
    f = fieldnames(v);
    for i = 1:numel(v)
        for k = 1:numel(f)
            v(i).(f{k}) = sortFields(v(i).(f{k}));
        end
    end
elseif iscell(v)
    for i = 1:numel(v)
        v{i} = sortFields(v{i});
    end
end
end


function bad = unencodable(v, path)
%unencodable  The path of the first value JSON cannot hold ("" = none): handles, functions, objects.
bad = "";
if isnumeric(v) || islogical(v) || ischar(v) || isstring(v) || isdatetime(v) || isduration(v) || iscategorical(v)
    return
end
if isstruct(v)
    f = string(fieldnames(v)).';
    for i = 1:numel(v)
        for k = f
            p = k;
            if path ~= ""; p = path + "." + k; end
            bad = unencodable(v(i).(k), p);
            if bad ~= ""; return; end
        end
    end
    return
end
if iscell(v)
    for i = 1:numel(v)
        bad = unencodable(v{i}, path + "{" + i + "}");
        if bad ~= ""; return; end
    end
    return
end
if istable(v)
    return
end
if path == ""; path = "a value"; end
bad = sprintf('"%s" (a %s)', path, class(v));
end
