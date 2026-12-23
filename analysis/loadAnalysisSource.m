function src = loadAnalysisSource(out, opts)
%loadAnalysisSource  What one dataset offers for analysis, without its bulk data.
%   SRC = loadAnalysisSource(OUT) takes a DatasetOutputs (or a folder, which
%   becomes DatasetOutputs(folder, CacheData=true)) and reads the small
%   things every analysis needs: the digital events, the paired trials, the
%   recording's rate and duration, which signals / spikes / units exist and
%   the probe map. No signal (Y) and no spike times are loaded; selectUnits
%   and selectChannels load those through SRC.outputs when a plot needs
%   them.
%
%   SRC fields
%     name, key         dataset name; key (Key= option, else the name)
%     folder            the dataset's output folder
%     outputs           the DatasetOutputs
%     fs, durationSec   recording rate and length (the manifest's metadata,
%                       else the extract: info.origFs and info.<SIG>.nSamples
%                       / Fs, else the pairing), NaN when unknown. Rates and
%                       counts use durationSec, never the time of the last
%                       spike. fs is also the rate the digital-event times
%                       count rows of (t = row/fs), which epochTable uses to
%                       place events on the clock of the signals and spikes
%     events            struct: line -> [k x 2] [t_on t_off] s, t = row/Fs,
%                       polarity applied (from the extract; struct() when
%                       there is none), plus every derived event of the
%                       behavior file (derivedEvents)
%     derivedEvents     the behavior file's derived events (deriveEvents'
%                       D: name, line, conditions, combine, expression,
%                       description, intervals, ...; 1 x 0 without). Each
%                       is a line of events and of every trial's
%                       TrialEvents, so it aligns like a recorded line; one
%                       marked InDataset is also a logical trial column
%     artifacts         [k x 2] [tStart tEnd) s on the continuous clock (row
%                       r at (r-1)/Fs): the artifact periods the Signals
%                       step erased (the extract's info.artifacts.intervals;
%                       zeros(0,2) when none). epochTable drops the epochs
%                       that touch one, for spike plots too. Only these
%                       periods count: with Signals.BlankArtifacts off the
%                       periods erased before sorting or detection are not
%                       here
%     tags              the dataset's tags (the manifest's tags, TagSet): a
%                       1 x N cellstr, sorted, lowercase; {} when none or
%                       without a manifest
%     variables         the dataset's variables (the manifest's variables,
%                       DatasetVariables.values): a struct with a field per
%                       variable holding its value, S.probeDepth = 1200;
%                       struct() when none
%     variableInfo      table, a row per variable: Name, Label, Value (a
%                       cell), Units, Description, Created, Updated
%                       (DatasetVariables.info); no rows when none
%     invertedLines     lines whose polarity was inverted
%     lines             table: Line, Count, MeanDurationSec, First, Last,
%                       Inverted, Derived (a derived event's description,
%                       "" for a recorded line)
%     labels            amplifier channel labels (extract info.labels)
%     signals           struct LFP / MUA / SPIKE / AUX / CSD -> logical: extract
%                       file present
%     signalFs          struct: signal -> Hz (from the extract's
%                       importOptions / info; NaN when not known yet)
%     hasBehavior       a behavior file (or Epsych2 session) was found
%     hasTrials         the behavior carries the pairing (TrialOnset, ...)
%     nTrials, trials   behavior.trials (text columns as string)
%     pairing           behavior.pairing ([] without pairing): status,
%                       trialLine, invertedLines, Fs, signalFs, countMismatch
%     paramNames        every trial column but the pairing's times and
%                       samples (TrialOnset, TrialEvents, ...), in
%                       alphabetical order (ignoring case)
%     respField         "RespCode" | "ResponseCode" | ""
%     trialLine         the pairing's trial line ("" without pairing)
%     subject, startTime   from the behavior ("" / NaT without)
%     probe, probeFile  the probe map (decoded JSON: chanMap 0-based, xc, yc,
%                       kcoords) from the manifest's probe.file (DatasetOutputs.probeFile);
%                       without one, the map the sort used (its
%                       channel_map.npy, channel_positions.npy and
%                       channel_shanks.npy, the same fields); else []
%     probeSource       "manifest" | "sorting" | "": where probe came from
%     hasUnits          the sorting folder holds sorted units
%     hasDetected       the spikes file holds threshold detections
%     spikesFile        the spikes file ("" when none)
%
%   See also DatasetOutputs, selectTrials, resolveEvents, epochTable,
%   selectUnits, selectChannels.

arguments
    out
    opts.Key (1,1) string = ""
end

if isstring(out) || ischar(out)
    out = DatasetOutputs(string(out), CacheData=true);
elseif ~isa(out, 'DatasetOutputs')
    error('loadAnalysisSource:BadSource', 'Pass a DatasetOutputs or an output folder.');
end

src = struct();
src.name = out.Name;
src.key = opts.Key;
if src.key == ""; src.key = out.Name; end
if ~isempty(out.Dataset)
    src.folder = string(out.Dataset.outputFolder());
else
    src.folder = out.Folder;
end
src.outputs = out;

% --- manifest: rate, duration, probe --------------------------------------------
m = struct();
if out.has("manifest")
    try
        m = out.Manifest;
    catch ME
        warning('loadAnalysisSource:Manifest', ...
            'Cannot read the manifest of %s (%s); its rate and duration come from the extract, if any.', ...
            src.name, ME.message);
    end
end
src.fs = NaN;
src.durationSec = NaN;
if isfield(m, 'metadata') && isstruct(m.metadata)
    src.fs = numOr(m.metadata, 'fs', NaN);
    src.durationSec = numOr(m.metadata, 'duration_s', NaN);
end
src.tags = {};
if isfield(m, 'tags')
    src.tags = TagSet.parse(m.tags);
end
varSet = struct();
if isfield(m, 'variables')
    varSet = DatasetVariables.parse(m.variables);
end
src.variables = DatasetVariables.values(varSet);
src.variableInfo = DatasetVariables.info(varSet);
src.probeFile = out.probeFile();
src.probe = [];
if src.probeFile ~= ""
    src.probe = readJsonFile(src.probeFile, ErrorOnFail=false);
    % Channels disabled at acquisition: the sites matched to the recording's
    % rows by hardware number, the sites not recorded left out.
    if isfield(m, 'metadata') && isstruct(m.metadata) && isfield(m.metadata, 'channel_numbers')
        hw = m.metadata.channel_numbers;
        if iscell(hw); hw = [hw{:}]; end
        if isnumeric(hw)
            src.probe = EphysDataset.probeOnChannels(src.probe, hw);
        end
    end
end

% --- extract: events, labels, signal rates (the smallest file's info) -----------
sigs = DatasetOutputs.SignalTypes;
src.signals = cell2struct(num2cell(false(1, numel(sigs))), cellstr(sigs), 2);
src.signalFs = cell2struct(num2cell(NaN(1, numel(sigs))), cellstr(sigs), 2);
src.events = struct();
src.artifacts = zeros(0, 2);
src.invertedLines = string.empty(1, 0);
src.labels = string.empty(0, 1);
ex = struct('hasInverted', false, 'inverted', string.empty(1, 0), 'fs', NaN, 'signals', zeros(0, 2));   % what the extract says, to check the pairing against
files = string.empty(1, 0);
for sig = sigs
    f = out.signalFile(sig);
    if ~isempty(f)
        src.signals.(sig) = true;
        files(end+1) = f; %#ok<AGROW>
    end
end
files = unique(files, 'stable');
if ~isempty(files)
    bytes = arrayfun(@(f) fileBytes(f), files);
    [~, smallest] = min(bytes);
    f = files(smallest);
    L = load(f, 'info', 'events');
    if isfield(L, 'events') && isstruct(L.events)
        src.events = L.events;
    end
    if isfield(L, 'info') && isstruct(L.info)
        I = L.info;
        if isfield(I, 'invertedLines')
            src.invertedLines = reshape(string(I.invertedLines), 1, []);
            ex.hasInverted = true;
            ex.inverted = src.invertedLines;
        end
        if isfield(I, 'origFs'); ex.fs = double(I.origFs); end
        if isfield(I, 'labels'); src.labels = reshape(string(I.labels), [], 1); end
        if isfield(I, 'artifacts') && isstruct(I.artifacts)
            src.artifacts = reshape(double(I.artifacts.intervals), [], 2);
        end
        if isnan(src.fs) && isfield(I, 'origFs'); src.fs = double(I.origFs); end
        if isfield(I, 'importOptions') && isstruct(I.importOptions)
            o = I.importOptions;
            src.signalFs.LFP = numOr(o, 'LFP_Fs', NaN);
            src.signalFs.MUA = numOr(o, 'MUA_Fs', NaN);
            src.signalFs.SPIKE = numOr(o, 'SPIKE_Fs', NaN);
            src.signalFs.CSD = numOr(o, 'CSD_Fs', NaN);   % (only when the CSD was derived)
        end
        for sig = sigs
            if isfield(I, sig) && isstruct(I.(sig)) && isfield(I.(sig), 'Fs')
                src.signalFs.(sig) = double(I.(sig).Fs);
                if isnan(src.durationSec) && isfield(I.(sig), 'nSamples')
                    src.durationSec = double(I.(sig).nSamples) / double(I.(sig).Fs);
                end
                if isfield(I.(sig), 'nSamples')
                    ex.signals(end+1, :) = [double(I.(sig).nSamples) double(I.(sig).Fs)];
                end
            end
        end
    end
end
for sig = sigs
    if ~src.signals.(sig); src.signalFs.(sig) = NaN; end
end

% --- behavior ---------------------------------------------------------------------
src.hasBehavior = false;
src.hasTrials = false;
src.trials = table();
src.nTrials = 0;
src.pairing = [];
src.paramNames = string.empty(1, 0);
src.respField = "";
src.trialLine = "";
src.subject = "";
src.startTime = NaT;
[~, src.derivedEvents] = deriveEvents(struct(), table(), []);
if out.has("behavior")
    B = out.Behavior;
    src.hasBehavior = true;
    why = otherSessionWhy(out, m, B);
    if why ~= ""
        warning('loadAnalysisSource:OtherSession', ...
            ['%s: the behavior file may be of another session than the dataset''s: %s. Its trials and derived events ' ...
             'are used here as they are; if they are not this recording''s, run the pipeline''s Behavior step again ' ...
             'or delete the file.'], src.name, why);
    end
    T = textToString(B.trials);
    src.trials = T;
    src.nTrials = height(T);
    vars = string(T.Properties.VariableNames);
    if isfield(B, 'pairing') && ~isempty(B.pairing) && ismember("TrialOnset", vars)
        src.pairing = B.pairing;
        src.hasTrials = true;
        st = "";
        if isfield(B.pairing, 'status'); st = string(B.pairing.status); end
        src.pairingStatus = st;
        if st ~= "approved"
            warning('loadAnalysisSource:UnreviewedPairing', ...
                ['%s: the trial pairing is "%s", not approved (review it on the pipeline app''s Trials tab): ' ...
                 'a mispaired trial gives its epochs another trial''s values.'], src.name, st);
        end
        if isfield(B.pairing, 'trialLine'); src.trialLine = string(B.pairing.trialLine); end
        if isnan(src.fs) && isfield(B.pairing, 'Fs'); src.fs = double(B.pairing.Fs); end
        if isnan(src.durationSec) && isfield(B.pairing, 'nSamples') && isfield(B.pairing, 'Fs')
            src.durationSec = double(B.pairing.nSamples) / double(B.pairing.Fs);
        end
        why = pairingMismatch(B.pairing, ex);
        if ~isempty(why)
            warning('loadAnalysisSource:PairingMismatch', ...
                ['%s: the trial pairing and the extract disagree (%s). The trial times were measured on ' ...
                 'another version of the digital lines than the extract''s events: pair the trials and ' ...
                 'make the extract again with the same line polarity.'], src.name, strjoin(why, "; "));
        end
        if isempty(src.invertedLines) && isfield(B.pairing, 'invertedLines')
            src.invertedLines = reshape(string(B.pairing.invertedLines), 1, []);
        end
    end
    for f = ["RespCode" "ResponseCode"]
        if ismember(f, vars); src.respField = f; break; end
    end
    timing = ["TrialOnset" "TrialOffset" "TrialOnsetSample" "TrialOffsetSample" "TrialEvents" "TrialEventSamples"];
    wp = vars(~ismember(vars, timing) & ~startsWith(vars, "TrialOnsetSample_") & ~startsWith(vars, "TrialOffsetSample_"));
    [~, ord] = sort(lower(wp));
    src.paramNames = wp(ord);
    if isfield(B, 'derivedEvents') && isstruct(B.derivedEvents) && ~isempty(B.derivedEvents)
        src.derivedEvents = reshape(B.derivedEvents, 1, []);
        for k = 1:numel(src.derivedEvents)
            src.events.(src.derivedEvents(k).name) = src.derivedEvents(k).intervals;
        end
    end
    if isfield(B, 'subject'); src.subject = string(B.subject); end
    if isfield(B, 'startTime') && isdatetime(B.startTime); src.startTime = B.startTime; end
end

% --- lines table ----------------------------------------------------------------------
src.lines = linesTable(src.events, src.invertedLines, src.derivedEvents);

% --- spikes / units -----------------------------------------------------------------------
src.spikesFile = "";
src.hasDetected = false;
src.hasUnits = out.has("sorting");
if out.has("spikes")
    src.spikesFile = string(out.SpikesFile);
    w = whos('-file', src.spikesFile);
    names = string({w.name});
    src.hasDetected = any(names == "detected") && prod(w(names == "detected").size) > 0;
end

% --- probe map without a probe file: the sort's ----------------------------------------
% A dataset sorted with the pipeline's default probe has no probe file in its
% manifest unless Probe.WriteDefaultToManifest. The sorted units carry their
% sites from the sort folder; detections and signals need this map for theirs.
src.probeSource = "";
if ~isempty(src.probe)
    src.probeSource = "manifest";
elseif src.hasUnits
    src.probe = sortingProbe(string(EphysDataset.resolvePhyDir(out.SortingDir)), src.name);
    if ~isempty(src.probe); src.probeSource = "sorting"; end
end
end


function p = sortingProbe(d, name)
%sortingProbe  The probe map a sort used, from sort folder D ([] when it has none).
%   Kilosort4 and runSpikeInterface write channel_map.npy as 0-based .bin
%   rows, which are recording rows (readPhyUnits maps the units' channels the
%   same way), channel_positions.npy as the sites' probe x, y (µm) and
%   channel_shanks.npy as the probe's kcoords (padded with 0 or cut to the
%   channels, 0 when it is not there, as readPhyUnits takes it).
p = [];
fMap = fullfile(d, "channel_map.npy");
fPos = fullfile(d, "channel_positions.npy");
if ~(isfile(fMap) && isfile(fPos)); return; end
try
    cm = double(readNPY(fMap));
    xy = double(readNPY(fPos));
    k = zeros(0, 1);
    fSh = fullfile(d, "channel_shanks.npy");
    if isfile(fSh); k = double(readNPY(fSh)); end
catch ME
    warning('loadAnalysisSource:SortingProbe', ...
        'Cannot read the probe map of the sort of %s (%s); its channels have no sites.', name, ME.message);
    return
end
cm = cm(:);
n = numel(cm);
if n == 0 || size(xy, 1) ~= n || size(xy, 2) < 2
    warning('loadAnalysisSource:SortingProbe', ...
        ['The sort of %s has %d channels in channel_map.npy and %d in channel_positions.npy; ' ...
         'its channels have no sites.'], name, n, size(xy, 1));
    return
end
k = k(:);
k(end+1:n, 1) = 0;
p = struct('chanMap', cm, 'xc', xy(:, 1), 'yc', xy(:, 2), 'kcoords', k(1:n));
end


function v = numOr(s, f, d)
v = d;
if isfield(s, f) && ~isempty(s.(f))
    x = s.(f);
    if isstring(x) || ischar(x); x = str2double(x); end
    if isnumeric(x) && isscalar(x); v = double(x); end
end
end


function why = otherSessionWhy(out, m, B)
%otherSessionWhy  Why <Name>_behavior.mat (B) is not of the session the dataset names now; "" when it is, or cannot be told.
%   EphysDataset.otherSession's rule, by which exportNWB and
%   readDerivedEvents leave such trials out: B.file is the Epsych2 session
%   the file was made from ("": a TDT block's epocs); the dataset's is its
%   BehaviorFile, else the manifest M's behavior.file. The same file name
%   in another folder is the same session, unless both start times are
%   known and differ. A behavior file of another name is taken as given.
why = "";
[~, stem, ext] = fileparts(string(out.BehaviorFile));
if ~strcmpi(stem + ext, out.Name + "_behavior.mat") || ~isfield(B, 'file') || ~isscalar(string(B.file)); return; end
made = string(B.file);
if ismissing(made); return; end
recorded = "";
started = "";
if isfield(m, 'behavior') && isstruct(m.behavior)
    if isfield(m.behavior, 'file') && isscalar(string(m.behavior.file)); recorded = string(m.behavior.file); end
    if isfield(m.behavior, 'start_time') && isscalar(string(m.behavior.start_time)); started = string(m.behavior.start_time); end
end
session = "";
if ~isempty(out.Dataset); session = string(out.Dataset.BehaviorFile); end
if session == ""
    if isempty(fieldnames(m)); return; end   % no manifest to say
    session = recorded;
end
if made == session; return; end
if session == ""
    why = "it was made from the session " + made + ", and no session is associated with the dataset now" + ...
        " (a script that set BehaviorFile itself saves it with writeManifest)";
    return
elseif made == ""
    why = "it was made from the recording's own epocs, and the dataset is associated with " + session + " now";
    return
end
leaf = @(p) lower(regexp(p, '[^\\/]+$', 'match', 'once'));
if leaf(made) == leaf(session)
    t = "";
    if isfield(B, 'startTime') && isdatetime(B.startTime) && isscalar(B.startTime) && ~isnat(B.startTime)
        t = string(datetime(B.startTime, 'Format', 'yyyy-MM-dd HH:mm:ss'));
    end
    if t == "" || recorded ~= session || started == "" || t == started; return; end
end
why = "it was made from the session " + made + ", and the dataset is associated with " + session + " now";
end


function why = pairingMismatch(pairing, ex)
%pairingMismatch  How the pairing and the extract disagree about the digital lines (EX: what the extract says), as text.
%   The pairing's trial times come from the events with a polarity applied
%   (InvertedLines) at a sample rate (Fs) over a recording of nSamples; the
%   extract's events were made with its own. When they differ, TrialOnset
%   and the extract's events are on different versions of the lines. The
%   extract's signals are at their own rates, so their length is compared
%   as seconds with the rounding of the resampling.
why = strings(1, 0);
if ex.hasInverted && isfield(pairing, 'invertedLines')
    p = reshape(string(pairing.invertedLines), 1, []);
    if ~isempty(setxor(ex.inverted, p))
        why(end+1) = sprintf("inverted lines: pairing {%s}, extract {%s}", strjoin(p, ", "), strjoin(ex.inverted, ", ")); %#ok<AGROW>
    end
end
if isfield(pairing, 'Fs') && isscalar(pairing.Fs) && isfinite(pairing.Fs) && isfinite(ex.fs) ...
        && abs(double(pairing.Fs) - ex.fs) > 1e-6 * double(pairing.Fs)
    why(end+1) = sprintf("sample rate: pairing %g Hz, extract %g Hz", double(pairing.Fs), ex.fs); %#ok<AGROW>
end
if isfield(pairing, 'nSamples') && isfield(pairing, 'Fs') && isscalar(pairing.nSamples) && isscalar(pairing.Fs) ...
        && isfinite(pairing.nSamples) && pairing.nSamples > 0 && isfinite(pairing.Fs) && pairing.Fs > 0 && ~isempty(ex.signals)
    pDur = double(pairing.nSamples) / double(pairing.Fs);
    eDur = ex.signals(:, 1) ./ ex.signals(:, 2);
    slack = 2 ./ ex.signals(:, 2) + 2 / double(pairing.Fs);
    [worst, k] = max(abs(eDur - pDur) - slack);
    if worst > 0
        why(end+1) = sprintf("length: pairing %d samples (%.3f s), extract %.3f s", ...
            double(pairing.nSamples), pDur, eDur(k)); %#ok<AGROW>
    end
end
end


function b = fileBytes(f)
d = dir(f);
b = Inf;
if ~isempty(d); b = d(1).bytes; end
end


function T = textToString(T)
%textToString  cellstr / char columns as string, so filters compare with ==.
for v = string(T.Properties.VariableNames)
    x = T.(v);
    if iscellstr(x) || ischar(x) %#ok<ISCLSTR>
        T.(v) = string(x);
    end
end
end


function L = linesTable(events, inverted, derived)
%linesTable  One row per digital line: counts, durations and extent.
names = string(fieldnames(events));
n = numel(names);
Count = zeros(n, 1); MeanDurationSec = NaN(n, 1); First = NaN(n, 1); Last = NaN(n, 1);
for k = 1:n
    iv = double(events.(names(k)));
    Count(k) = size(iv, 1);
    if Count(k) > 0
        MeanDurationSec(k) = mean(iv(:, 2) - iv(:, 1));
        First(k) = iv(1, 1);
        Last(k) = iv(end, 1);
    end
end
Line = names;
Inverted = ismember(names, inverted);
Derived = strings(n, 1);
for d = derived
    Derived(names == d.name) = d.description;
end
L = table(Line, Count, MeanDurationSec, First, Last, Inverted, Derived);
end
