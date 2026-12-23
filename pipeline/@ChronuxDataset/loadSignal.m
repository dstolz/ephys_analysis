function loadSignal(obj, opts)
%loadSignal  Read the configured continuous signal into memory (once).
%   cx.loadSignal() populates Data, Fs, ChannelLabels, Events and Info from the
%   source this connector was constructed with, and does nothing if the signal
%   is already loaded. Every data method calls it, so you rarely need to: call
%   it explicitly to control when the (possibly long) read happens, or with
%   Force=true to re-read (a recording processed again, say). After a change of
%   Signal (or, for an EphysDataset, SignalOptions) the next call reads the new
%   signal; a matrix source has only the one it was given.
%
%   What is read, by source
%   -----------------------
%     EphysDataset, Signal "LFP"/"MUA"/"SPIKE"/"AUX"/"CSD"
%         EphysDataset.deriveSignals(SignalOptions..., dataTypeOut=Signal).
%         Data is that signal (single, microvolts), Fs its derived rate,
%         ChannelLabels info.labels, Events the digital-input events.
%     EphysDataset, Signal "RAW"
%         EphysDataset.readData, i.e. the broadband amplifier data at the
%         recording rate, unfiltered. Only keepAmpChannels, labelField,
%         lineNames and invertedLines are honoured from SignalOptions (mapped
%         to KeepChannels / LabelField / LineNames, and the line polarity);
%         any other field is an error, because the derived-signal options
%         have no meaning here. labelField, lineNames and invertedLines that
%         are not set (or are "" / []) come from the dataset's TrialConfig,
%         as for pairTrials; a string list, even an empty one, is used as is.
%     EphysDataset, Signal "AUX"
%         The same, with the aux (accelerometer) inputs: volts at the aux
%         rate, ChannelLabels info.AUX.labels; an error when none were recorded.
%     EphysDataset, Signal "CSD"
%         The same, with the current source density (SignalOptions.csd its
%         estimator's options, as deriveSignals takes them): uA/mm^3 at
%         CSD_Fs, a column per point, ChannelLabels info.CSD.labels; an error
%         when the probe gives no column (no CSD was made).
%     .mat written by EphysDataset.toMat, or a toMat-shaped struct
%         Variables Y, events and info; Data is Y.(Signal), which must have
%         been requested in that conversion's dataTypeOut. "RAW" is not stored
%         in such a file.
%     numeric matrix
%         Nothing to read; Data was set at construction.
%
%   No values are modified: the samples are the ones deriveSignals / readData
%   produced, in microvolts, sample k at t = (k-1)/Fs seconds. Info.origFs is
%   the recording rate, the clock the digital-input event times count rows
%   of (t = row/origFs); a matrix source has none.
%
%   See also EphysDataset.deriveSignals, EphysDataset.readData,
%   EphysDataset.toMat.

arguments
    obj (1,1) ChronuxDataset
    opts.Force (1,1) logical = false     % re-read even when already loaded
end

if obj.isCurrent() && ~opts.Force
    return
end

switch obj.SourceType
    case "matrix"
        if isempty(obj.Data)
            error('ChronuxDataset:NoData', 'This connector holds no data.');
        end
        obj.Loaded = true;

    case "mat"
        loadFromMat(obj);

    case "struct"
        loadFromToMatStruct(obj, obj.SourceStruct, "struct", "");

    case "dataset"
        loadFromDataset(obj);

    otherwise
        error('ChronuxDataset:NoSource', ...
            ['This ChronuxDataset has no data source. Construct it with an ' ...
             'EphysDataset, a recording folder, a toMat .mat file or a matrix.']);
end
obj.LoadedOptions = obj.SignalOptions;

if isempty(obj.ChannelLabels) && ~isempty(obj.Data)
    obj.ChannelLabels = "ch" + string(1:size(obj.Data, 2));
end
if numel(obj.ChannelLabels) ~= size(obj.Data, 2)
    warning('ChronuxDataset:LabelCount', ...
        ['%d channel labels for %d channels; labels are replaced by ch1..chN ' ...
         'so they cannot be mismatched.'], numel(obj.ChannelLabels), size(obj.Data, 2));
    obj.ChannelLabels = "ch" + string(1:size(obj.Data, 2));
end
end


function loadFromMat(obj)
%loadFromMat  Populate from a .mat written by EphysDataset.toMat.
if obj.Signal == "RAW"
    error('ChronuxDataset:RawFromMat', ...
        ['Signal "RAW" is not stored in a toMat .mat file (it holds the derived ' ...
         'LFP/MUA/SPIKE signals). Point this connector at the recording folder ' ...
         'instead.']);
end
vars = string(who('-file', obj.SourceFile)).';
missing = setdiff(["Y" "info"], vars);
if ~isempty(missing)
    error('ChronuxDataset:BadMat', ...
        '%s has no "%s" variable; is it an EphysDataset.toMat output?', ...
        obj.SourceFile, strjoin(missing, '", "'));
end
sel = cellstr(intersect(["Y" "events" "info"], vars));
S = load(obj.SourceFile, sel{:});
loadFromToMatStruct(obj, S, "mat", obj.SourceFile);
end


function loadFromToMatStruct(obj, S, sourceLabel, file)
%loadFromToMatStruct  Populate from a toMat-shaped struct (Y, info, events).
%   Shared by the .mat and in-memory struct sources so both behave identically.
if obj.Signal == "RAW"
    error('ChronuxDataset:RawFromMat', ...
        ['Signal "RAW" is not stored in toMat output (it holds the derived ' ...
         'LFP/MUA/SPIKE signals). Point this connector at the recording folder ' ...
         'instead.']);
end
where = file;
if where == ""; where = "the struct source"; end
if ~isstruct(S) || ~all(isfield(S, {'Y', 'info'}))
    error('ChronuxDataset:BadMat', '%s has no Y / info; is it an EphysDataset.toMat output?', where);
end
sig = obj.Signal;
if ~isfield(S.Y, sig) || isempty(S.Y.(sig))
    error('ChronuxDataset:SignalMissing', ...
        ['%s holds no %s signal (it was not in that conversion''s dataTypeOut). ' ...
         'Available: %s.'], where, sig, availableSignals(S.Y));
end
if ~isfield(S.info, sig) || ~isfield(S.info.(sig), 'Fs')
    error('ChronuxDataset:SignalMissing', ...
        '%s has no info.%s.Fs, so the %s sample rate is unknown.', where, sig, sig);
end

obj.Data = S.Y.(sig);
obj.Fs   = double(S.info.(sig).Fs);
[obj.ChannelLabels, units] = signalLabelsUnits(S.info, sig);
if isfield(S, 'events') && isstruct(S.events)
    obj.Events = S.events;
end
origFs = NaN;                       % unknown in a hand-made struct without it
if isfield(S.info, 'origFs'); origFs = double(S.info.origFs); end
obj.Info = struct('source', sourceLabel, 'file', file, 'signal', sig, ...
    'fs', obj.Fs, 'units', units, 'origFs', origFs, 'derived', S.info);
obj.Loaded = true;
end


function loadFromDataset(obj)
%loadFromDataset  Populate from the EphysDataset (derived or raw).
ds = obj.Dataset;
if isempty(ds) || ~isa(ds, 'EphysDataset')
    error('ChronuxDataset:NoSource', 'No EphysDataset attached.');
end

if obj.Signal == "RAW"
    so = obj.SignalOptions;
    known = ["keepAmpChannels", "labelField", "lineNames", "invertedLines"];
    extra = setdiff(string(fieldnames(so)).', known);
    if ~isempty(extra)
        error('ChronuxDataset:RawOptions', ...
            ['Signal "RAW" reads through EphysDataset.readData, which does not ' ...
             'take the derived-signal options %s. Only keepAmpChannels, ' ...
             'labelField, lineNames and invertedLines apply.'], strjoin(extra, ', '));
    end
    % Line naming and polarity: SignalOptions, else ("" / [] / unset) the
    % dataset's TrialConfig, as readData and pairTrials resolve them.
    labelField = "";
    lineNames  = [];
    inv        = [];
    if isfield(so, 'labelField');    labelField = string(so.labelField); end
    if isfield(so, 'lineNames');     lineNames  = so.lineNames;          end
    if isfield(so, 'invertedLines'); inv        = so.invertedLines;      end
    [labelField, lineNames] = ds.lineNaming(labelField, lineNames);
    if isnumeric(inv)
        inv = ds.TrialConfig.InvertedLines;
    end
    args = {'LabelField', labelField, 'LineNames', lineNames};
    if isfield(so, 'keepAmpChannels')
        args = [args, {'KeepChannels', so.keepAmpChannels}];
    end
    d = ds.readData(args{:});
    obj.Data = d.amplifier;
    obj.Fs   = d.Fs;
    if labelField == "native"
        obj.ChannelLabels = d.nativeNames;
    else
        obj.ChannelLabels = d.channelNames;
    end
    [obj.Events, inverted] = digitalLinePolarity(d.events, reshape(string(inv), 1, []), ...
        size(d.amplifier, 1), d.Fs);
    obj.Info = struct('source', "dataset", 'folder', ds.Folder, 'name', ds.Name, ...
        'signal', "RAW", 'fs', obj.Fs, 'units', "microvolts", 'origFs', d.Fs, ...
        'recordingFormat', ds.RecordingFormat, 'files', d.files, ...
        'invertedLines', inverted, 'filtered', false);
    obj.Loaded = true;
    return
end

if isfield(obj.SignalOptions, 'dataTypeOut')
    error('ChronuxDataset:DataTypeOut', ...
        ['Do not set dataTypeOut in SignalOptions; the Signal property ' ...
         '("%s") selects which signal this connector serves.'], obj.Signal);
end
% Only what SignalOptions sets is passed on, so deriveSignals resolves the
% rest itself (the line naming and polarity from the dataset's TrialConfig).
args = namedargs2cell(obj.SignalOptions);
[Y, ev, info] = ds.deriveSignals(args{:}, 'dataTypeOut', obj.Signal);

sig = obj.Signal;
if ~isfield(info, sig)
    error('ChronuxDataset:SignalMissing', '%s has no %s signal.', ds.Name, sig);
end
obj.Data = Y.(sig);
obj.Fs   = double(info.(sig).Fs);
[obj.ChannelLabels, units] = signalLabelsUnits(info, sig);
obj.Events = ev;
obj.Info = struct('source', "dataset", 'folder', ds.Folder, 'name', ds.Name, ...
    'signal', sig, 'fs', obj.Fs, 'units', units, ...
    'recordingFormat', ds.RecordingFormat, 'origFs', info.origFs, ...
    'derived', info);
obj.Loaded = true;
end


function [labels, units] = signalLabelsUnits(info, sig)
%signalLabelsUnits  Channel labels and units of one derived signal.
%   AUX carries its own labels and units ("volts"), the CSD its points' labels
%   and "uA/mm^3" (info.CSD.labels, .units); the amplifier-derived
%   signals use info.labels and are microvolts.
labels = string.empty(1, 0);
units  = "microvolts";
if isfield(info.(sig), 'labels')
    labels = string(info.(sig).labels(:)).';
elseif isfield(info, 'labels')
    labels = string(info.labels(:)).';
end
if isfield(info.(sig), 'units')
    units = string(info.(sig).units);
end
end


function s = availableSignals(Y)
%availableSignals  Comma-separated list of the non-empty signals in Y.
fn = string(fieldnames(Y)).';
have = fn(arrayfun(@(f) ~isempty(Y.(f)), fn));
if isempty(have)
    s = "none";
else
    s = strjoin(have, ", ");
end
end
