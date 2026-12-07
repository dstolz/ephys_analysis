function [write, status, message, prov] = signalsDecision(c, d, exists, prov)
%signalsDecision  Which of the Signals step's files a run writes for dataset D.
%   [WRITE, STATUS, MESSAGE] = EphysPipeline.signalsDecision(C, D, EXISTS)
%   for the files the Signals step writes for D (pipe.outputPathFor
%   "signals": one per computed signal type, in the order LFP, MUA, SPIKE,
%   AUX, with Signals.SeparateFiles; else one file holding them all),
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
%       aux inputs gets its file).
%   The step derives every computed signal, whichever files it writes, so a
%   file written is the one a run writing every file would write
%   (EphysDataset.toMat's Types).
%
%   [..., PROV] = EphysPipeline.signalsDecision(C, D, EXISTS, PROV) also
%   adjusts the provenance the writer records (PROV.optionsHash, the
%   config's hash: EphysPipeline.configHash) when a run keeps a file there
%   that was not made with the config as it is: the record keeps the hash
%   of the files it kept (stale), or none that the plan can compare
%   (unknown), so a kept file never reads as up to date.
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
types = ["LFP" "MUA" "SPIKE" "AUX"];
types = types([G.LFP G.MUA G.SPIKE G.AUX]);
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
state = "";
noAux = false(1, n);
for j = 1:n
    if exists(j)
        [write(j), status(j), message(j), state] = EphysPipeline.outputDecision(c, "signals", d, ...
            fileOw(j), G.OverwriteStale);
    elseif separate && fileTypes(j) == "AUX" && ~fileOw(j) && auxAbsent(d)
        noAux(j) = true;
        status(j) = "skip: no aux inputs recorded";
        message(j) = "the last run asked for AUX and the recording had no aux (accelerometer) inputs; " + ...
            "tick Overwrite for AUX to look again";
    else
        write(j) = true;
        status(j) = "ready";
    end
end
if any(write) && any(noAux)   % derived anyway: written if the recording has them after all
    write(noAux) = true;
    status(noAux) = "ready";
    message(noAux) = "written if the recording has aux inputs";
end

if ~isempty(prov) && isstruct(prov) && any(write) && any(exists & ~write) && ismember(state, ["stale" "unknown"])
    % A kept file was made with other options (or with none on record):
    % the record this run writes must not call it current.
    prov.optionsHash = "";
    r = d.Processing.signals;
    if state == "stale" && isstruct(r) && isscalar(r) && isfield(r, 'options_hash')
        prov.optionsHash = string(r.options_hash);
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
