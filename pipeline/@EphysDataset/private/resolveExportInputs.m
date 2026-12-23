function in = resolveExportInputs(obj, opts, who)
%resolveExportInputs  Input resolution for the export<Format> methods (exportNWB).
%   Turns the exporter options into concrete data:
%     in.S         toMat-shaped extract struct (Y, events, info)
%     in.infoOf    the info each signal of in.signals was derived with, a
%                  field per signal: its own file's. The channels, labels,
%                  options and bad channels of a signal are read from it,
%                  not from in.S.info (the first file's): the files may
%                  come from runs with different options
%     in.fileOf    the file each of them is in ("" for a struct)
%     in.notes     what the user should know of the inputs (a row of texts)
%     in.signals   signals to export (present in in.S.Y), among
%                  DatasetOutputs.SignalTypes (LFP MUA SPIKE AUX CSD). An
%                  extract without a Y field of a type (older files, a
%                  dataset without a CSD) holds none of it; "CSD" asked for
%                  among other signals is then left out with the warning
%                  EphysDataset:<who>:NoCSD (asked for alone, it is an error)
%     in.units     readSortedUnits struct or []
%     in.events   dig-in events struct (or empty struct), with every
%                  derived event of the behavior file added (whether or not
%                  it is in the extract: readDerivedEvents)
%     in.derived   those derived events (deriveEvents' D, 1 x 0 without)
%     in.eventFs   the recording rate, the clock the event times count rows
%                  of (t = row/eventFs): info.origFs, else the dataset's Fs,
%                  else NaN
%     in.artifacts the artifact periods erased before the signals were
%                  derived: info.artifacts (intervals [k x 2] s on the
%                  continuous clock, fill, nSamples), with no intervals for
%                  an extract passed as a struct without them. When the
%                  files of the signals (AUX, never erased, aside) differ in
%                  them: the periods of all, merged, with the warning
%                  EphysDataset:<who>:MixedArtifacts
%     in.sources   provenance (extractFile, sortingDir)
%
%   opts fields: Extract, Signals, Units, Events, Groups, Sources, and
%   UnitQuality (true: the units are read with their quality metrics,
%   readSortedUnits(Quality=true)).
%
%   Extract may be one file, several files (e.g. the per-signal-type files of
%   toMat(SeparateFiles=true), merged here: Y / info signals from every file,
%   everything else from the first; in.infoOf keeps each file's) or a struct. The default "" is
%   <outputFolder>/<Name>_extract.mat, or when that does not exist the
%   <Name>_extract_<TYPE>.mat files that do. With Signals given, a per-type
%   file (<...>_<TYPE>.mat) of another signal is not read.
%
%   Sources (extractFile, sortingDir) is the provenance of inputs passed in
%   as structs; what is read from files here replaces it.

in = struct('S', [], 'signals', string.empty(1,0), 'units', [], ...
    'events', struct(), 'eventFs', NaN, 'artifacts', [], 'sources', struct(), ...
    'infoOf', struct(), 'fileOf', struct(), 'notes', strings(1, 0));
firstFile = "";
[~, in.derived] = deriveEvents(struct(), table(), []);
src = struct('extractFile', "", 'sortingDir', "");
if isfield(opts, 'Sources')
    for fld = intersect(string(fieldnames(opts.Sources)).', string(fieldnames(src)).')
        src.(fld) = string(opts.Sources.(fld));
    end
end

% --- extract (continuous signals) ------------------------------------------
ex = opts.Extract;
if isstruct(ex)
    S = ex;
elseif isstring(ex) || ischar(ex) || iscellstr(ex)
    f = string(ex);
    f = f(:).';
    if isscalar(f) && f == ""
        f = string(fullfile(obj.outputFolder(), obj.Name + "_extract.mat"));
        if ~isfile(f)
            perType = EphysDataset.signalFiles(f, DatasetOutputs.SignalTypes);
            if any(isfile(perType))
                f = perType(isfile(perType));
            end
        end
    end
    if ~isempty(opts.Signals)
        % the per-type files of other signals are not read (when none is left,
        % every file is, and the missing signal is reported below)
        keep = ~endsWith(f, "_" + DatasetOutputs.SignalTypes + ".mat", 'IgnoreCase', true) ...
            | endsWith(f, "_" + opts.Signals + ".mat", 'IgnoreCase', true);
        if any(keep); f = f(keep); end
    end
    missingFiles = f(~isfile(f));
    if isempty(f) || ~isempty(missingFiles)
        error(['EphysDataset:' who ':NoExtract'], ...
            ['No extract file %s. Run toMat (the Signals step) first, or pass ' ...
             'Extract=<file(s) or struct>.'], strjoin(missingFiles, ', '));
    end
    S = load(f(1));
    for k = 2:numel(f)
        T = load(f(k));
        [S, added] = mergeExtract(S, T, f(k), who);
        for sig = added
            in.infoOf.(sig) = T.info;
            in.fileOf.(sig) = f(k);
        end
    end
    firstFile = f(1);
    src.extractFile = strjoin(f, "; ");
else
    error(['EphysDataset:' who ':Extract'], 'Extract must be a file path or a toMat-shaped struct.');
end
if ~isstruct(S) || ~all(isfield(S, {'Y', 'info'}))
    error(['EphysDataset:' who ':Extract'], 'The extract has no Y / info variables.');
end
in.S = S;

present = string.empty(1, 0);
for sig = DatasetOutputs.SignalTypes   % an extract of before a type existed has no Y field of it: none
    if isfield(S.Y, sig) && ~isempty(S.Y.(sig)) && isfield(S.info, sig)
        present(end+1) = sig; %#ok<AGROW>
        if ~isfield(in.infoOf, sig)
            in.infoOf.(sig) = S.info;
            in.fileOf.(sig) = firstFile;
        end
    end
end
want = opts.Signals;
if isempty(want)
    in.signals = present;
else
    missing = setdiff(want, present);
    % A CSD exists only for a dataset whose probe gives it a column: asked for among other
    % signals, a dataset without one is exported without it (a warning), not refused.
    if any(missing == "CSD") && any(want ~= "CSD")
        warning(['EphysDataset:' who ':NoCSD'], ...
            '%s: the extract holds no CSD; the other signals are exported without it.', obj.Name);
        want = want(want ~= "CSD");
        missing = setdiff(want, present);
    end
    if ~isempty(missing)
        error(['EphysDataset:' who ':SignalMissing'], ...
            'The extract holds no %s signal (present: %s).', strjoin(missing, ', '), strjoin(present, ', '));
    end
    in.signals = want;
end

% --- events -------------------------------------------------------------------
if opts.Events && isfield(S, 'events') && isstruct(S.events)
    in.events = S.events;
end
if opts.Events
    [in.derived, other] = obj.readDerivedEvents();
    if other ~= "" && ~givenBehavior(obj, opts)
        % the derived lines the extract holds are of that other session too
        in.events = mergeDerivedEvents(in.events, S.info, in.derived);
        in.S.events = in.events;
    end
    for k = 1:numel(in.derived)
        in.events.(in.derived(k).name) = in.derived(k).intervals;
    end
    if ~isempty(in.derived); in.S.events = in.events; end   % what reads the extract struct sees them too
end
if isfield(S.info, 'origFs'); in.eventFs = double(S.info.origFs); end
if ~isfinite(in.eventFs) && ~isnan(obj.Fs); in.eventFs = obj.Fs; end

% --- artifact periods (the same in every file of one run) ---------------------
derived = in.signals(in.signals ~= "AUX");   % AUX is stored as recorded: nothing is erased in it
if isempty(derived)
    in.artifacts = artifactsOf(S.info);
else
    in.artifacts = artifactsOf(in.infoOf.(derived(1)));
    per = arrayfun(@(sig) periodsOf(in.infoOf.(sig)), derived, 'UniformOutput', false);
    if ~all(cellfun(@(p) isequal(p, per{1}), per))
        in.artifacts.intervals = EphysDataset.mergeIntervals(vertcat(per{:}));
        in.notes(end+1) = "the signals were derived with different artifact periods erased (" + ...
            strjoin(derived + ": " + cellfun(@(p) size(p, 1), per), ", ") + "); invalid_times holds the periods of all of them";
        warning(['EphysDataset:' who ':MixedArtifacts'], ...
            '%s: %s. Run the Signals step again with Overwrite on for one consistent set. Files: %s.', ...
            obj.Name, in.notes(end), strjoin(unique(cellfun(@(sig) char(in.fileOf.(sig)), cellstr(derived), 'UniformOutput', false), 'stable'), '; '));
    end
end

% --- sorted units -----------------------------------------------------------
u = opts.Units;
if isstruct(u)
    in.units = u;
elseif islogical(u) && ~u
    in.units = [];
elseif isempty(u)
    if obj.hasKilosortResults()
        [in.units, uinfo] = obj.readSortedUnits(Groups=opts.Groups);
        if isfield(opts, 'UnitQuality') && opts.UnitQuality
            try
                in.units = obj.unitQuality(in.units, uinfo);
                % whether the metrics came from the sort's cache is not part of the export
                in.units.quality = rmfield(in.units.quality, 'cache');
            catch ME
                warning(['EphysDataset:' who ':NoUnitQuality'], ...
                    'The quality metrics of the units of %s could not be computed (%s); the units are exported without them.', ...
                    obj.Name, ME.message);
            end
        end
        src.sortingDir = string(obj.sortingResultsDir());
    end
else
    error(['EphysDataset:' who ':Units'], 'Units must be a units struct, [] (auto) or false.');
end

in.sources = src;
end


function A = artifactsOf(info)
%artifactsOf  An extract info's artifacts (no intervals when it has none).
A = struct('intervals', zeros(0, 2), 'fill', "none", 'nSamples', 0);
if isfield(info, 'artifacts') && isstruct(info.artifacts); A = info.artifacts; end
end


function iv = periodsOf(info)
%periodsOf  The [k x 2] periods erased in an extract with this INFO.
iv = double(artifactsOf(info).intervals);
if isempty(iv); iv = zeros(0, 2); end
end


function tf = givenBehavior(obj, opts)
%givenBehavior  True when the caller names its own behavior: a struct, or a file that is not the dataset's.
tf = false;
if ~isfield(opts, 'Behavior'); return; end
b = opts.Behavior;
if isstruct(b); tf = true; return; end
if ~(isstring(b) || ischar(b)) || all(string(b) == ""); return; end
tf = EphysDataset.pathKey(string(b)) ~= EphysDataset.pathKey(fullfile(obj.outputFolder(), obj.Name + "_behavior.mat"));
end


function [S, added] = mergeExtract(S, T, file, who)
%mergeExtract  Add the signals of extract T (loaded from FILE) to extract S; ADDED names them.
added = strings(1, 0);
if ~all(isfield(T, {'Y', 'info'}))
    error(['EphysDataset:' who ':Extract'], '%s has no Y / info variables.', file);
end
for sig = DatasetOutputs.SignalTypes
    if isfield(T.Y, sig) && ~isempty(T.Y.(sig)) && isfield(T.info, sig)
        if isfield(S.Y, sig) && ~isempty(S.Y.(sig))
            error(['EphysDataset:' who ':Extract'], ...
                'Signal %s is present in more than one extract file (%s).', sig, file);
        end
        S.Y.(sig) = T.Y.(sig);
        S.info.(sig) = T.info.(sig);
        added(end+1) = sig; %#ok<AGROW>
    end
end
end
