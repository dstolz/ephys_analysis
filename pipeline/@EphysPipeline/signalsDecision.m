function [write, status, message, prov] = signalsDecision(c, d, exists, prov)
%signalsDecision  Which of the Signals step's files a run writes for dataset D.
%   [WRITE, STATUS, MESSAGE] = EphysPipeline.signalsDecision(C, D, EXISTS)
%   for the files the Signals step writes for D (pipe.outputPathFor
%   "signals": one per computed signal type, in the order LFP, MUA, SPIKE,
%   AUX, CSD, with Signals.SeparateFiles; else one file holding them all),
%   EXISTS saying which of them are there now. C is the config or a struct
%   with the sections the step reads (a standalone script's stepOptions),
%   as in outputDecision. WRITE, STATUS and MESSAGE have one element per
%   file:
%     - a file not there is written ("ready");
%     - a file there is replaced when its signal's <TYPE>_Overwrite is on,
%       or OverwriteStale is on and it is stale (outputDecision gives its
%       STATUS and, for a kept one, the MESSAGE of its result row). One
%       file holding every signal is replaced when the <TYPE>_Overwrite of
%       any signal it holds is on: it cannot be written in part;
%     - an _AUX file not there, when D's last Signals record asked for AUX
%       and the recording gave none, is "skip: no aux inputs recorded"
%       unless AUX_Overwrite is on (look again), or another file of D is
%       written anyway (the signals are all derived then: a recording with
%       aux inputs gets its file);
%     - the _CSD file (or the one file, when it would hold the CSD alone),
%       when the channels the run keeps give the CSD no column, is "skip:
%       no probe column for CSD", there or not, MESSAGE saying why: no
%       probe file, or no shank column of 3 or more of the kept channels
%       with positions (csdAbsent: EphysDataset.csdColumns of the channels
%       signalOptions keeps - KeepChannels, ExcludeHandling "drop", D's
%       bad channels in force - on the probe C's Probe section gives D,
%       with Signals.CSD_Layout and CSD_Columns: the check deriveSignals
%       makes before its read; only the probe file is read) and, for a
%       file there, that it was made with other settings and is kept, not
%       up to date. It is never written, CSD_Overwrite or not, and never
%       deleted. One file holding other signals too is decided as without
%       the CSD, MESSAGE saying the CSD is left out;
%     - the _CSD file there is decided on the CSD's own hash
%       (outputDecision "signals:csd": Processing.signals.csd_hash), the
%       other files on "signals" (options_hash), so ticking the CSD or
%       changing a setting only it uses stales no other file; one file
%       holding the CSD and the others is stale when either part is.
%   The step derives every computed signal but the CSD whichever files it
%   writes, so a file written is the one a run writing every file would
%   write (EphysDataset.toMat's Types); the CSD only when its file is
%   written (it feeds no other signal).
%
%   [..., PROV] = EphysPipeline.signalsDecision(C, D, EXISTS, PROV) also
%   sets the provenance the writer records: PROV.csdHash, the CSD file's
%   hash (configHash "signals:csd"; "" without a CSD), and PROV.optionsHash
%   (the config's hash, configHash "signals") adjusted when a run keeps an
%   LFP / MUA / SPIKE / AUX file there that was not made with the config as
%   it is: the record keeps the hash of the files it kept (stale), or none
%   that the plan can compare (unknown), so a kept file never reads as up
%   to date; and when it writes none of them, the record keeps the hash it
%   had (toMat keeps csd_hash likewise when the CSD file is not written).
%
%   See also EphysPipeline.outputDecision, EphysPipeline.plan,
%   EphysPipeline.runSignals, EphysDataset.toMat.

arguments
    c (1,1)
    d (1,1) EphysDataset
    exists (1,:) logical
    prov = []
end

G = c.Signals;
types = EphysPipelineConfig.signalTypes(G);   % LFP MUA SPIKE AUX CSD, those ticked
ow = false(1, numel(types));
for k = 1:numel(types)
    ow(k) = overwriteOf(G, types(k));
end
separate = G.SeparateFiles && ~isempty(types);
if separate
    fileTypes = types;
    fileOw = ow;
else
    fileTypes = strjoin(types, "+");
    fileOw = any(ow);
end
if numel(exists) ~= numel(fileTypes)
    error('EphysPipeline:signalsDecision:Files', ...
        'EXISTS has %d element(s); the Signals step writes %d file(s) for %s.', ...
        numel(exists), numel(fileTypes), d.Name);
end

n = numel(fileTypes);
write = false(1, n);
status = strings(1, n);
message = strings(1, n);
state = strings(1, n);        % per file: "current" | "stale" | "unknown" ("" for a file not there)
noAux = false(1, n);
hasCsd = any(types == "CSD");
csdFile = fileTypes == "CSD";   % the CSD's own file, or the one file holding it alone
noCsd = "";   % why D's kept channels give the CSD no column ("" = they do, or it is not asked)
if hasCsd
    noCsd = csdAbsent(c, d);
end
for j = 1:n
    if csdFile(j) && noCsd ~= ""
        % Never written, CSD_Overwrite or not: the probe and the kept channels decide.
        status(j) = "skip: no probe column for CSD";
        if exists(j)
            message(j) = "no CSD: " + noCsd + "; the CSD file there was made with other settings: kept, " + ...
                "not up to date (the step does not delete it)";
        else
            message(j) = "no CSD: " + noCsd + "; the CSD is estimated along the probe's columns";
        end
    elseif exists(j) && csdFile(j)
        [write(j), status(j), message(j), state(j)] = EphysPipeline.outputDecision(c, "signals:csd", d, ...
            fileOw(j), G.OverwriteStale);
    elseif exists(j) && ~separate && hasCsd && noCsd == ""
        % One file holding the CSD and the others: stale when either part is.
        [w1, s1, m1, st1] = EphysPipeline.outputDecision(c, "signals", d, fileOw(j), G.OverwriteStale);
        [w2, s2, m2, st2] = EphysPipeline.outputDecision(c, "signals:csd", d, fileOw(j), G.OverwriteStale);
        rank = @(s) find(["current" "unknown" "stale"] == s, 1);
        if rank(st2) > rank(st1)
            [write(j), status(j), message(j), state(j)] = deal(w2, s2, m2, st2);
        else
            [write(j), status(j), message(j), state(j)] = deal(w1, s1, m1, st1);
        end
    elseif exists(j)
        [write(j), status(j), message(j), state(j)] = EphysPipeline.outputDecision(c, "signals", d, ...
            fileOw(j), G.OverwriteStale);
        if ~separate && noCsd ~= ""
            message(j) = strjoin([message(j), "the CSD is left out: " + noCsd], "; ");
        end
    elseif separate && fileTypes(j) == "AUX" && ~fileOw(j) && auxAbsent(d)
        noAux(j) = true;
        status(j) = "skip: no aux inputs recorded";
        message(j) = "the last run asked for AUX and the recording had no aux (accelerometer) inputs; " + ...
            "tick Overwrite for AUX to look again";
    else
        write(j) = true;
        status(j) = "ready";
        if ~separate && noCsd ~= ""
            message(j) = "the CSD is left out: " + noCsd;
        end
    end
end
if any(write & ~csdFile) && any(noAux)   % derived anyway: written if the recording has them after all
    write(noAux) = true;
    status(noAux) = "ready";
    message(noAux) = "written if the recording has aux inputs";
end

if ~isempty(prov) && isstruct(prov)
    % What the record this run writes says of the files: options_hash the
    % LFP / MUA / SPIKE / AUX files' (one file: all of it), csd_hash the CSD
    % file's (toMat records it when it writes the CSD and keeps the earlier
    % one otherwise). A kept file made with other options (or with none on
    % record) must not read as current: the record then keeps the hash it
    % had (stale), or none (unknown); so does a run that writes none of them.
    r = d.Processing.signals;
    old = "";
    if isstruct(r) && isscalar(r) && isfield(r, 'options_hash'); old = string(r.options_hash); end
    rest = ~csdFile;
    if any(rest) && ~any(write & rest)
        prov.optionsHash = old;   % none of them written: the record of those there stays
    elseif any(write & rest) && any(exists & ~write & rest)
        kept = state(exists & ~write & rest);
        if any(kept == "stale")
            prov.optionsHash = old;
        elseif any(kept == "unknown")
            prov.optionsHash = "";
        end
    elseif ~any(rest)
        prov.optionsHash = old;   % the CSD alone: no other file to vouch for
    end
    prov.csdHash = "";
    if hasCsd && noCsd == ""
        prov.csdHash = EphysPipeline.configHash(c, "signals:csd", d);
    end
end
end


function tf = overwriteOf(G, type)
%overwriteOf  G.<TYPE>_Overwrite (false in a struct made before the field existed).
f = type + "_Overwrite";
tf = isfield(G, f) && logical(G.(f));
if ~isfield(G, f) && isfield(G, 'Overwrite')   % a standalone script's stepOptions from before
    tf = logical(G.Overwrite);
end
end


function why = csdAbsent(c, d)
%csdAbsent  Why D's kept channels give the CSD no column, "" when they do
%   (or when it cannot be told: D's channel count unknown, a Signals
%   section signalOptions refuses; the run says). The channels are those
%   the run keeps (signalOptions: KeepChannels, ExcludeHandling "drop" of
%   D's exclusions, D's bad channels in force), placed on the probe C's
%   Probe section gives D (EphysPipeline.resolveProbe: its own, a rule, the
%   default; the probe runSignals gives deriveSignals), grouped with the
%   Signals section's CSD_Layout and CSD_Columns: EphysDataset.csdColumns,
%   which deriveSignals asks with the same channels before its read. Only
%   the probe file is read.
why = "";
hasProbe = (isstruct(c) && isfield(c, 'Probe')) || (~isstruct(c) && isprop(c, 'Probe'));
if ~(isfinite(d.NumChannels) && d.NumChannels > 0) || ~hasProbe
    return
end
G = c.Signals;
try
    [~, bad] = d.excludedChannels();
    so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=d.ExcludeChannels, BadChannels=bad, ...
        NumChannels=d.NumChannels);
catch
    return
end
keep = 1:d.NumChannels;
if isfield(so, 'keepAmpChannels'); keep = so.keepAmpChannels; end
o = struct();
if isfield(so, 'csd'); o = so.csd; end
probe = EphysPipeline.resolveProbe(c.Probe, d);
ws = warning('off', 'EphysDataset:channelLayout:BadProbe');   % the probe check says it
restore = onCleanup(@() warning(ws));
[~, why] = d.csdColumns(ProbeFile=probe, Channels=keep, Options=o);
if why ~= "" && ~isequal(keep, 1:d.NumChannels)
    why = why + sprintf(" (%d of its %d channels kept)", numel(keep), d.NumChannels);
end
end


function tf = auxAbsent(d)
%auxAbsent  D's Signals record asked for AUX and holds none: no aux inputs recorded.
tf = false;
r = d.Processing.signals;
if ~(isstruct(r) && isscalar(r) && isfield(r, 'options') && isfield(r, 'types')) ...
        || ~(isstruct(r.options) && isfield(r.options, 'dataTypeOut'))
    return
end
try
    asked = upper(string(r.options.dataTypeOut));
    got = upper(string(r.types));
catch
    return
end
tf = any(asked == "AUX") && ~any(got == "AUX");
end
