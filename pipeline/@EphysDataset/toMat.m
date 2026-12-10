function out = toMat(obj, opts)
%toMat  Derive LFP / MUA / SPIKE / AUX / CSD signals and save them to .mat file(s).
%   OUT = ds.toMat(Name=Value) runs EphysDataset.deriveSignals and saves its
%   outputs -- variables Y, events and info, plus a small "conversion"
%   provenance struct -- to one MAT-file, or with SeparateFiles=true to one
%   MAT-file per signal type. The recording files are only read. Behavior
%   data is not stored here; it has its own file (behaviorToMat).
%
%   Separate files are named <File without .mat>_<TYPE>.mat (see
%   EphysDataset.signalFiles), e.g. rec_extract_LFP.mat. Each has the same
%   variables as the combined file, but Y holds only that signal (the other
%   Y fields are single([])) and info only that signal's sub-struct, so every
%   reader of the combined file reads it too. The derivation runs once.
%   Every file carries info.artifacts, the artifact periods erased before
%   the signals were derived (SignalOptions.artifactIntervals; see
%   deriveSignals), so whatever reads one signal knows which of its rows
%   they cover. When a signal took the ICA projection (deriveSignals'
%   icaSignals, ArtifactConfig.ICA), every file carries info.ica (the
%   model's key, the components removed and the UR / AR that rebuild the
%   projection, and the signals that took it) and info.<TYPE>.ica; a run
%   without it writes neither.
%   The events are the recording's digital lines plus the derived events
%   of the behavior file marked InDataset (readDerivedEvents; deriveEvents),
%   which info.derivedEvents lists; the behavior step keeps them up to date
%   in an existing extract (writeExtractEvents).
%   AUX (the accelerometer inputs) is written only when the recording has
%   them: a requested AUX that is absent gets no _AUX file. So is the CSD
%   only when the probe gives it a column (deriveSignals' NoCSD): no _CSD
%   file otherwise.
%   ds.Processing.signals records how the signals were made (every option as
%   run, the reference and the signals it was subtracted from, the ICA
%   projection when one was taken out (icaCompactRecord: method, key,
%   components, source, channels, plus the signals), the channels
%   interpolated, the artifact periods erased, and how the CSD was made
%   (csd: method, layout, grid, step_um, fs, filter, reference, ica, units,
%   skipped and per column shank, x_um, channels, points and for kCSD
%   kcsd_select, kcsd_r_mm, kcsd_lambda; not the estimator's W, which the
%   file keeps in info.CSD) for the manifest's processing block.
%
%   The file is written to "~<name>.partial.mat" next to the target and
%   renamed only after save() finishes without warnings and every variable is
%   confirmed present, so a failed or canceled run never leaves a
%   complete-looking file behind. (save() reports a variable it could not
%   store, e.g. over 2 GB with -v7, as a warning and omits it; that is treated
%   as a failure here.)
%
%   Options
%   -------
%     File           target .mat path (default:
%                    <outputFolder()>/<Name>_extract.mat); the base name
%                    of the per-type files when SeparateFiles
%     SeparateFiles  false (default): one file; true: one file per signal
%     Types          with SeparateFiles, the signal types whose files are
%                    written (default: every type of dataTypeOut). The
%                    others are still derived, so every file written is
%                    the one a write of them all gives (the automatic bad
%                    channels, for one, come from the LFP); the Signals
%                    step writes only the files it replaces or misses
%                    (EphysPipeline.signalsDecision). The CSD is the
%                    exception: it feeds no other signal, so it is
%                    derived only when its file is among Types. Without
%                    SeparateFiles it is ignored.
%     SignalOptions  struct of deriveSignals options (dataTypeOut, LFP_Fs,
%                    keepAmpChannels, ...); omitted fields use its defaults
%                    (labelField, lineNames and invertedLines: TrialConfig)
%     MatVersion     "-v7.3" (default, any size) | "-v7"
%     Overwrite      false (default): error if File (or any per-type
%                    file) already exists
%     ProgressFcn    as in deriveSignals, called as ProgressFcn(nDone, nTotal,
%                    message); the save is counted as one extra step. It may
%                    throw to abort; once the file is complete, an error from
%                    the final "Done" notification is ignored.
%
%   OUT fields: file (one per file written, in dataTypeOut order when
%   SeparateFiles), types (the signal type(s) in each file), bytes (per file), seconds, matVersion, recordingFormat, origFs,
%   signals (struct array: name, nSamples, nChannels, class, Fs), events
%   (struct array: name, count), badChannels (the columns actually
%   interpolated, from info.importOptions; info.badChannels says how),
%   reference (info.reference: the common reference subtracted first),
%   artifacts (info.artifacts: the periods erased and the samples replaced),
%   csdError ([] or the MException of the CSD's estimate: the other files
%   are written all the same, without the CSD; when the CSD's file was the
%   only one to write, the error is raised instead, as it was). A run that
%   writes no file (the CSD alone, which the probe gives no column) leaves
%   ds.Processing.signals as it was.
%
%   See also EphysDataset.deriveSignals, INTAN2MATLAB.

arguments
    obj (1,1) EphysDataset
    opts.File (1,1) string = ""
    opts.SignalOptions (1,1) struct = struct()
    opts.MatVersion (1,1) string {mustBeMember(opts.MatVersion, ["-v7.3", "-v7"])} = "-v7.3"
    opts.SeparateFiles (1,1) logical = false
    opts.Types (1,:) string = string.empty(1, 0)
    opts.Overwrite (1,1) logical = false
    opts.ProgressFcn = []
    opts.Provenance = []   % ephysProvenance() of the run writing it ([] = made here)
end
prov = opts.Provenance;
if isempty(prov); prov = ephysProvenance(); end
started = datetime('now', 'TimeZone', 'local');   % for the lab database (setProcessing)

file = opts.File;
if file == ""
    file = string(fullfile(obj.outputFolder(), obj.Name + "_extract.mat"));
end
if opts.SeparateFiles
    if isfield(opts.SignalOptions, 'dataTypeOut')
        types = unique(string(opts.SignalOptions.dataTypeOut), 'stable');
    else
        types = "LFP";   % deriveSignals' default
    end
    if ~isempty(opts.Types)   % derived all the same; only these are saved
        unknownTypes = setdiff(upper(opts.Types), upper(types));
        if ~isempty(unknownTypes)
            error('EphysDataset:toMat:Types', ...
                'Types lists %s, which dataTypeOut (%s) does not derive.', ...
                strjoin(unknownTypes, ", "), strjoin(types, ", "));
        end
        types = types(ismember(upper(types), upper(opts.Types)));
        if ~any(types == "CSD") && isfield(opts.SignalOptions, 'dataTypeOut')   % it feeds no other signal: not derived
            so = string(opts.SignalOptions.dataTypeOut);
            opts.SignalOptions.dataTypeOut = so(so ~= "CSD");
        end
    end
    files = EphysDataset.signalFiles(file, types);
else
    files = file;
end
existing = files(isfile(files));
if ~isempty(existing) && ~opts.Overwrite
    error('EphysDataset:toMat:Exists', ...
        '%s already exists (pass Overwrite=true to replace it).', strjoin(existing, ', '));
end
outDir = fileparts(file);
if strlength(outDir) > 0 && ~isfolder(outDir)
    [ok, msg] = mkdir(outDir);
    if ~ok
        error('EphysDataset:toMat:MkdirFailed', 'Could not create %s: %s', outDir, msg);
    end
end
if isfield(opts.SignalOptions, 'ProgressFcn')
    error('EphysDataset:toMat:ProgressFcn', ...
        'Pass ProgressFcn to toMat itself, not inside SignalOptions.');
end

% Forward progress with one extra step for the save: deriveSignals' final
% (n, n, "Done") becomes (n, n+1, "Saving ...").
steps = containers.Map({'total'}, {NaN});
cb = [];
if ~isempty(opts.ProgressFcn)
    cb = @(d, n, m) forwardProgress(opts.ProgressFcn, steps, d, n, m, strjoin(files, ", "));
end

t0 = tic;
args = namedargs2cell(opts.SignalOptions);
[Y, ev, info, csdError] = obj.deriveSignals(args{:}, 'ProgressFcn', cb);   % a failed CSD costs the others nothing
[ev, info] = mergeDerivedEvents(ev, info, obj.readDerivedEvents());   % the behavior file's, marked InDataset

conversion = struct( ...
    'tool',            "EphysDataset.toMat (deriveSignals / intan2matlab)", ...
    'created',         string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), ...
    'dataset',         obj.Name, ...
    'tags',            {obj.Tags}, ...
    'variables',       DatasetVariables.values(obj.Variables), ...
    'variableInfo',    {DatasetVariables.info(obj.Variables)}, ...
    'sourceFolder',    obj.Folder, ...
    'recordingFormat', obj.RecordingFormat, ...
    'matFileVersion',  opts.MatVersion, ...
    'matlabVersion',   string(version));
conversion.provenance = prov;
if opts.SeparateFiles
    written = isfield(info, cellstr(types));   % a requested AUX may be absent, a CSD fail or have no column
    files = files(written);
    types = types(written);
end
if isempty(files) && ~isempty(csdError)
    rethrow(csdError)   % the CSD alone was to be written: its error is the run's, as it was
end
bytes = zeros(1, numel(files));
for k = 1:numel(files)
    S = struct();
    if opts.SeparateFiles
        [S.Y, S.info] = onlySignal(Y, info, types(k));
    else
        S.Y = Y;
        S.info = info;
    end
    S.events = ev;
    S.conversion = conversion;
    EphysDataset.saveAtomically(files(k), S, opts.MatVersion);
    clear S
    d = dir(files(k));
    bytes(k) = d.bytes;
end

out = struct();
out.file            = files;
if opts.SeparateFiles
    out.types       = types;
else
    out.types       = strjoin(string(info.importOptions.dataTypeOut(isfield(info, ...
        cellstr(info.importOptions.dataTypeOut)))), "+");
end
out.bytes           = bytes;
out.seconds         = toc(t0);
out.matVersion      = opts.MatVersion;
out.recordingFormat = obj.RecordingFormat;
out.origFs          = info.origFs;
out.signals         = signalSummary(Y, info);
out.events          = eventSummary(ev);
out.badChannels     = info.importOptions.badChannels;
out.reference       = info.reference;
out.artifacts       = info.artifacts;
out.csdError        = csdError;

if ~isempty(files)   % nothing written: the record of the files there stays as it is
    if ~isempty(obj.Manifest) && isa(obj.Manifest, 'Manifest')
        obj.Manifest.add("toMat", "Wrote derived signals .mat", ...
            struct('file', files, 'dataTypeOut', info.importOptions.dataTypeOut, ...
            'bytes', out.bytes));
    end
    r = signalsRecord(files, info, opts, prov, obj.Processing.signals);
    obj.setProcessing("signals", r, StartedAt=started, Provenance=prov);   % how they were made, for the manifest
end

if ~isempty(opts.ProgressFcn)
    try
        n1 = steps('total');
        opts.ProgressFcn(n1, n1, "Done");
    catch
        % The file is already complete; a cancel raised here must not turn a
        % finished conversion into a reported failure.
    end
end
end


function r = signalsRecord(files, info, opts, prov, prev)
%signalsRecord  How the derived signals were made, for the manifest
%   (Processing.signals): the files, every deriveSignals option as run
%   (info.importOptions: the rates produced, the filters, the channels kept
%   and interpolated, the line names, ...) with toMat's own, the signal
%   types the recording gave (types; a requested AUX is missing from it
%   when there are no aux inputs; the files written, with Types only some
%   of them, are files), the common reference and the signals it was subtracted
%   from, the ICA projection taken out first (only when a signal took it,
%   so a record made without it is as it was), the LFP filters as
%   designed, how the bad channels were filled and the artifact periods
%   erased. And the CSD's: csd (csdRecord) and csd_hash, PROV.csdHash
%   (EphysPipeline.configHash "signals:csd"), when the CSD was written; the
%   ones of PREV (the record before) when the files are separate and the
%   CSD file was not written now (the one there is the older one).
o = info.importOptions;
o.MatVersion = opts.MatVersion;
o.SeparateFiles = opts.SeparateFiles;
r = EphysDataset.processingRecord("files", files, prov, o);
types = DatasetOutputs.SignalTypes;
r.types = cellstr(types(isfield(info, cellstr(types))));
r.orig_fs = info.origFs;
r.reference = EphysDataset.referenceRecord(info.reference);
if isfield(info, 'ica')
    r.ica = EphysDataset.icaCompactRecord(info.ica);   % without UR / AR: the files keep them
    r.ica.signals = cellstr(string(info.ica.signals));   % a JSON list, also of one
end
if isfield(info, 'LFP'); r.lfp_filter = string(info.LFP.filter); end
r.bad_channels = struct('channels', EphysDataset.formatChannelList(info.badChannels.channels), ...
    'method', {cellstr(string(info.badChannels.method))});
r.artifacts = struct('periods', size(info.artifacts.intervals, 1), ...
    'erased_s', info.artifacts.nSamples / info.origFs, 'fill', string(info.artifacts.fill));
csdWritten = isfield(info, 'CSD') && (~opts.SeparateFiles || any(endsWith(string(files), "_CSD.mat")));
hasPrev = isstruct(prev) && isscalar(prev);
if csdWritten   % only when made: a record without it is as it was
    r.csd = csdRecord(info.CSD);
    if isstruct(prov) && isfield(prov, 'csdHash') && strlength(string(prov.csdHash)) > 0
        r.csd_hash = string(prov.csdHash);   % the CSD file's own hash (the plan's "signals:csd")
    end
elseif opts.SeparateFiles && hasPrev   % the CSD file there, if any, is the one made before
    if isfield(prev, 'csd'); r.csd = prev.csd; end
    if isfield(prev, 'csd_hash'); r.csd_hash = string(prev.csd_hash); end
end
end


function c = csdRecord(I)
%csdRecord  How the CSD was made, compact, for the manifest: the method,
%   layout and grid (with its step), its potentials' rate, filter, reference
%   and ICA, its units, the channels in no column, the bad channels left
%   out as inputs (bad_channels: their sites are still points), and per
%   column (a JSON list, also of one) the shank, x, channels (text),
%   points, bad (when any) and, for kCSD, how R and lambda were chosen and
%   their values. Not the W matrices.
c = struct('method', string(I.method), 'layout', string(I.layout), 'grid', string(I.grid));
if string(I.grid) == "step" && isfield(I, 'options') && isfield(I.options, 'StepUm')
    c.step_um = I.options.StepUm;
end
c.fs = I.Fs;
c.filter = string(I.filter);
c.reference = string(I.reference);
if isfield(I, 'ica'); c.ica = logical(I.ica); end
c.units = string(I.units);
c.skipped = EphysDataset.formatChannelList(I.skipped);
left = zeros(1, 0);
cols = cell(1, numel(I.columns));
for k = 1:numel(I.columns)
    C = I.columns(k);
    e = struct('shank', C.shank, 'x_um', C.x_um, 'channels', EphysDataset.formatChannelList(C.channels), ...
        'points', numel(C.points));
    if isfield(C, 'bad') && ~isempty(C.bad)
        e.bad = EphysDataset.formatChannelList(C.bad);
        left = [left, reshape(double(C.bad), 1, [])]; %#ok<AGROW>
    end
    if isfield(C, 'kcsd') && isstruct(C.kcsd) && ~isempty(C.kcsd)
        K = C.kcsd;
        if isfield(K, 'select'); e.kcsd_select = string(K.select); end
        if isfield(K, 'R');      e.kcsd_r_mm = K.R; end
        if isfield(K, 'lambd');  e.kcsd_lambda = K.lambd; end
    end
    cols{k} = e;
end
c.columns = cols;
c.bad_channels = EphysDataset.formatChannelList(left);
end


function [Ys, infoS] = onlySignal(Y, info, type)
%onlySignal  Y / info reduced to one signal type (the others emptied / removed).
Ys = Y;
infoS = info;
for f = DatasetOutputs.SignalTypes
    if f ~= type
        Ys.(f) = single([]);
        if isfield(infoS, f); infoS = rmfield(infoS, f); end
    end
end
end


function forwardProgress(fcn, steps, d, n, m, file)
%forwardProgress  Relay deriveSignals progress with one extra (save) step.
steps('total') = n + 1;   % containers.Map is a handle: visible to toMat
if d >= n
    fcn(n, n + 1, "Saving " + file);
else
    fcn(d, n + 1, m);
end
end


function s = signalSummary(Y, info)
%signalSummary  Size / class / rate of each derived signal that was requested.
s = struct('name', {}, 'nSamples', {}, 'nChannels', {}, 'class', {}, 'Fs', {});
for f = DatasetOutputs.SignalTypes   % the CSD's "channels" are its points
    if isfield(info, f)   % info.<type> exists only for requested types
        X = Y.(f);
        s(end+1) = struct('name', f, 'nSamples', size(X, 1), ...
            'nChannels', size(X, 2), 'class', string(class(X)), ...
            'Fs', info.(f).Fs); %#ok<AGROW>
    end
end
end


function s = eventSummary(events)
%eventSummary  Number of [on off] intervals per digital-input line.
fn = fieldnames(events);
s = struct('name', {}, 'count', {});
for k = 1:numel(fn)
    s(end+1) = struct('name', string(fn{k}), 'count', size(events.(fn{k}), 1)); %#ok<AGROW>
end
end
