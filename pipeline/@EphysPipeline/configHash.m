function h = configHash(c, step, d)
%configHash  A hash of the config options the output of STEP is made with, for dataset D.
%   H = EphysPipeline.configHash(C, STEP, D), C the config or a struct with
%   the sections STEP reads (a standalone script's stepOptions; a pipeline's is
%   pipe.stepHash), STEP "sorting", "signals", "signals:csd", "spikes" or
%   "export:<format>": "cfg-" and 16 hexadecimal digits
%   (EphysDataset.optionsHash) of the step's section of the config - but
%   for what only says where or whether the file is written (Enabled,
%   Overwrite (Signals: <TYPE>_Overwrite), OverwriteStale, OutputDir, Suffix, MatVersion, how a sort is
%   run: Execution, MaxConcurrent, Devices, DryRun, SkipExisting, PythonExe,
%   CondaEnv, BinDir; and the sort's BinFilter / BinHighpassHz / BinLowpassHz while the
%   filter is off, so a sort of an unfiltered .bin keeps the hash it had
%   before the option existed) - with what else decides the result for D: the common
%   reference (and, while Reference.Local is on, D's local reference map),
%   while ICA.Enabled is on the ICA denoising (icaPart: the fit options
%   with D's chosen components and the model they were chosen on; for
%   "signals" only when a derived signal takes it, or the periods it erases
%   were detected on the denoised recording), the channels left out, the artifact periods (the Artifacts
%   section and D's manual periods and moved bounds) when the step erases
%   them, the probe when the step reads its geometry and, for an export,
%   the sorted units folder and the signals it reads (their own hash).
%   The line noise (the LineNoise section, which every read takes) is
%   hashed by the signals where Signals.LineNoise was before it had a
%   section of its own (so their hashes are what they were), and by
%   "sorting" and "spikes" only while it is on; the order of the denoising
%   steps (Denoise.Order) only while the steps that act are not in their
%   default order (withOrder), and where the automatic detection reads in
%   it only while the step erases the periods and the detection is not
%   after every step that acts (artifactPart), so the outputs made before
%   either existed stay current. A detection placed before ICA does not
%   read it, so the ICA part is then hashed for the Signals only when a
%   signal takes it (the ICA model then leaves the detected periods out,
%   and its key says which model it is).
%
%   The CSD's file has a hash of its own, so that ticking the CSD, or
%   changing a setting only it uses, turns no other signal file stale:
%   "signals" is the hash of the LFP / MUA / SPIKE / AUX files and holds
%   nothing of the CSD (neither its tick nor any CSD_* field, whether the
%   CSD is on or off: it is the hash the Signals step had before the CSD
%   existed); "signals:csd" is the CSD file's: the settings every signal
%   shares, the CSD's own and the probe (csdHashParts says which).
%
%   The writers record it as options_hash of the step's Processing record
%   (they get it in the Provenance they are called with, see
%   EphysDataset.processingRecord); the Signals step records "signals:csd"
%   as csd_hash of Processing.signals (PROV.csdHash, EphysDataset.toMat).
%   outputState compares the recorded
%   hash with this one, so a step whose config changed since is "stale".
%   The "cfg-" prefix tells it from the hash a writer makes of its own
%   options when it is called without the pipeline.
%
%   While ICA.Enabled is off - or C has no ICA section at all (the
%   stepOptions of a script made before the section existed) - neither
%   the ICA section nor the Signals ticks LFP_ICA, MUA_ICA, SPIKE_ICA and
%   CSD_ICA are hashed, so the hash is what it was before ICA denoising existed
%   and no output made then turns stale. The ticks are hashed only while
%   a derived signal takes the projection. Only what decides the
%   projection is hashed: the fit options (Method, NumComponents,
%   FitHighpassHz, FitSegmentSec, FitSamples, and Tolerance while it is
%   set, not NaN and not the method's own - icaSolverDefaults, which fits
%   the same model as NaN - so that the outputs made before it existed
%   stay current; Groups while it is "shank"; FitLowpassHz while it is
%   not 0; EphysDataset.icaModelOptions,
%   as the model's fingerprint takes them), D's ICAModelKey and its
%   ICARemove, the taper while TaperUm is above 0 (with D's probe's site
%   positions, icaTaperKey) - not Selection, LineHz or the Suggest_* rules, which only
%   decide which components a dataset never reviewed gets: changing a rule
%   while the same components are removed leaves the outputs current; nor
%   Device, where the model is fitted (its key says which model it is),
%   nor MaxIterations, which decides only whether a slow fit fails, nor
%   KeepUnconverged (a fit kept though it did not converge has a key of its
%   own, from its U, which ICAModelKey carries once a choice is made on it).
%   Nothing is fitted or read: the components are D's as they stand
%   (ICARemove, ICAModelKey), so a run settles them first
%   (EphysPipeline.prepareICAFor) and records the hash after it; the next
%   plan, reading them back from D's manifest, gives the same hash. The ICA
%   part is hashed whenever ICA.Enabled is on, also while ICARemove is
%   empty (the reads then equal those without ICA): a dataset not settled
%   yet (never fitted, or a voided suggestion, under Selection "auto")
%   also has none, so an output made without ICA must read stale until a
%   run has settled it; and the outputs' records note ICA as on
%   (icaRecord) whatever is removed. A choice reviewed with nothing
%   removed hashes with the key of the model it was made on.
%
%   See also EphysPipeline.stepHash, EphysPipeline.outputDecision, EphysPipeline.plan,
%   EphysPipeline.prepareICAFor, EphysDataset.optionsHash.

arguments
    c (1,1)
    step (1,1) string
    d (1,1) EphysDataset
end

key = extractBefore(step + ":", ":");
ica = icaEnabled(c);
o = struct('step', char(step));
switch key
    case "signals"
        if step == "signals:csd"   % the CSD's file: a hash of its own
            o = csdHashParts(o, c, d, ica);
        else                       % the LFP / MUA / SPIKE / AUX files: nothing of the CSD
            G = without(c.Signals, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir" "Suffix" "MatVersion" ...
                "LFP_Overwrite" "MUA_Overwrite" "SPIKE_Overwrite" "AUX_Overwrite"]);
            G = without(G, csdFields(G));
            takesICA = ica && signalsTakeICA(G);
            if ~takesICA   % the ticks decide nothing then (and a config from before them hashes as it did)
                G = without(G, ["LFP_ICA" "MUA_ICA" "SPIKE_ICA"]);
            else
                G = referencedBeforeICA(G, c, ["LFP" "MUA" "SPIKE"]);
            end
            if ~isfield(G, 'LineNoise')   % where Signals.LineNoise was, so the hashes made then stay as they were
                G.LineNoise = lineNoisePart(c);
            end
            o.Signals = G;
            o.Reference = referencePart(c, d);
            if takesICA || (ica && G.BlankArtifacts && autoDetected(c, "ApplyToSignals"))
                o.ICA = icaPart(c, d);   % the signals take it, or the periods they erase were detected on the denoised recording
            end
            o = withOrder(o, c);
            o.Exclude = d.excludedChannels();
            if G.BlankArtifacts
                o.Artifacts = artifactPart(c, d);
            end
        end
    case "spikes"
        K = without(c.Spikes, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir" "Suffix" "MatVersion"]);
        o.Spikes = K;
        o.Reference = referencePart(c, d);
        if ica
            o.ICA = icaPart(c, d);
        end
        o = withLineNoise(o, c);
        o = withOrder(o, c);
        o.Exclude = d.excludedChannels();
        if K.ArtifactMode ~= "none"
            o.Artifacts = artifactPart(c, d);
        end
        if K.Coincidence ~= "none"
            o.Probe = EphysPipeline.resolveProbe(c.Probe, d);
        end
    case "sorting"
        S = without(c.Sorting, ["Enabled" "Execution" "MaxConcurrent" "Devices" "DryRun" "SkipExisting" ...
            "PythonExe" "CondaEnv" "BinDir"]);
        if ~(isfield(S, 'BinFilter') && logical(S.BinFilter))   % an unfiltered .bin hashes as before the option existed
            S = without(S, ["BinFilter" "BinHighpassHz" "BinLowpassHz"]);
        end
        if S.Sorter == "kilosort4"
            S = without(S, ["SIParams" "Quality"]);
        else
            S.SIParams = EphysPipelineConfig.siParams(c.Sorting);   % this sorter's own
        end
        o.Sorting = S;
        o.Reference = referencePart(c, d);
        if ica
            o.ICA = icaPart(c, d);
        end
        o = withLineNoise(o, c);
        o = withOrder(o, c);
        o.Exclude = d.excludedChannels();
        o.Artifacts = artifactPart(c, d);
        o.Probe = EphysPipeline.resolveProbe(c.Probe, d);
    case "export"
        E = without(c.Export, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir"]);
        o.Export = E;
        o.Probe = EphysPipeline.resolveProbe(c.Probe, d);
        o.Signals = recordedHash(d, "signals");
        if E.IncludeUnits
            o.Units = string(d.sortingResultsDir());
            o.Sorted = recordedHash(d, "sorting");
        end
    otherwise
        error('EphysPipeline:BadStep', 'configHash: "%s" is not a step that writes an output.', step);
end
h = "cfg-" + EphysDataset.optionsHash(o);
end


function s = without(s, names)
%without  The section S less the fields NAMES that it has.
drop = intersect(fieldnames(s), cellstr(names));
if ~isempty(drop); s = rmfield(s, drop); end
end


function r = referencePart(c, d)
%referencePart  The Reference section, with D's local reference map while
%   Reference.Local is on. Local itself is dropped while it is off, so a
%   config without the local reference hashes as it did before Local
%   existed (its outputs are not stale for it). The probes' default maps
%   and whether new datasets take them (LocalAutoAssign) are dropped: they
%   decide only which map a dataset gets, and its map is what is hashed.
%   The removed weighted CAR's options are hashed as the section held them
%   (removedWCAR), so the outputs made before its removal stay current.
r = without(c.Reference, ["LocalAutoAssign" "LocalDefaultProbes" "LocalDefaultMaps"]);
r = removedWCAR(r);
if isfield(r, 'Local') && r.Local
    r.LocalMap = EphysDataset.localReferenceRecord(d.LocalReferenceMap);
elseif isfield(r, 'Local')
    r = rmfield(r, 'Local');
end
end


function r = removedWCAR(r)
%removedWCAR  The Reference section R with the adaptive weighted CAR's
%   options (WCAR_*), which it held until the weighted CAR was removed, put
%   back after BadHigh at their defaults, so the hash of every output made
%   before the removal with those defaults is what it was. R that has them
%   (a standalone script's stepOptions written before the removal) is left
%   as it is.
if isfield(r, 'WCAR_Order')
    return
end
w = struct('WCAR_Order', 1, 'WCAR_Alpha1k', 1, 'WCAR_DriftPerSec', 1, 'WCAR_Q', NaN, ...
    'WCAR_HighpassHz', 0.5, 'WCAR_Estimate', "prior");
f = fieldnames(r);
k = find(strcmp(f, 'BadHigh'), 1);
if isempty(k); k = numel(f); end
v = struct2cell(r);
r = cell2struct([v(1:k); struct2cell(w)], [f(1:k); fieldnames(w)], 1);
for j = k+1:numel(f)
    r.(f{j}) = v{j};
end
end


function tf = icaEnabled(c)
%icaEnabled  Whether C's ICA section is on; false when C has none (a script's
%   stepOptions made before the section existed).
if isstruct(c)
    tf = isfield(c, 'ICA') && logical(c.ICA.Enabled);
else
    tf = logical(c.ICA.Enabled);
end
end


function L = lineNoisePart(c)
%lineNoisePart  The line noise every read of the step takes: C's LineNoise
%   section; a script's stepOptions written before it had it as
%   Signals.LineNoise; with neither, the default (off).
if hasSection(c, 'LineNoise')
    L = c.LineNoise;
elseif hasSection(c, 'Signals') && isfield(c.Signals, 'LineNoise')
    L = c.Signals.LineNoise;
else
    L = EphysPipelineConfig.defaults("LineNoise");
end
end


function o = withLineNoise(o, c)
%withLineNoise  O with LineNoise, the line noise the step's reads take, only
%   while it is on: so the hashes made before every read took it stay as
%   they were. (The signals hash it always, where Signals.LineNoise was.)
L = lineNoisePart(c);
if logical(L.Enabled)
    o.LineNoise = L;
end
end


function o = withOrder(o, c)
%withOrder  O with Order, the order the step's reads take the denoising
%   steps that act in (EphysDataset.denoiseOrderKey), only while it is not
%   their default order: so an order that changes no read (one step, or
%   none) turns nothing stale, and the hashes made before the order existed
%   stay as they were. Nothing for C without the Denoise section (a
%   script's stepOptions written before it).
if ~hasSection(c, 'Denoise')
    return
end
k = EphysDataset.denoiseOrderKey(orderConfig(c));
if k ~= ""
    o.Order = k;
end
end


function tf = hasSection(c, name)
%hasSection  Whether C, a config or a script's stepOptions, has section NAME.
if isstruct(c)
    tf = isfield(c, name);
else
    tf = isprop(c, name);
end
end


function tf = signalsTakeICA(G)
%signalsTakeICA  Whether a derived signal of the LFP / MUA / SPIKE files of the Signals section G takes the ICA projection.
%   A tick G lacks is on, as the section's defaults have it.
tick = @(t) ~isfield(G, t) || logical(G.(t));
tf = any([G.LFP && tick('LFP_ICA'), G.MUA && tick('MUA_ICA'), G.SPIKE && tick('SPIKE_ICA')]);
end


function f = csdFields(G)
%csdFields  The CSD's fields of the Signals section G: the CSD tick and every CSD_*.
f = string(fieldnames(G));
f = f(f == "CSD" | startsWith(f, "CSD_"));
end


function o = csdHashParts(o, c, d, ica)
%csdHashParts  What decides D's CSD file ("signals:csd"): the settings every
%   signal shares, the CSD's own and the probe. Of the Signals section: the
%   CSD's rate, filters, Reference and ICA ticks and the estimator's options,
%   but not those the estimator does not use (the kCSD ones, CSD_K*, with an
%   iCSD method; CSD_StepUm on the "sites" grid) nor CSD_Overwrite; and the
%   settings every signal shares (BlankArtifacts, the channels kept and bad,
%   ExcludeHandling, the line naming, LineNoise), not what says where or
%   whether a file is written (Enabled, OverwriteStale, OutputDir, Suffix,
%   MatVersion, SeparateFiles) nor ChannelRemap (the CSD does not take it),
%   nor any field of the LFP / MUA / SPIKE / AUX - but the LFP's own while
%   BadMode is "auto" (the bad channels, which the CSD leaves out, are found
%   on the LFP). Then the reference (while CSD_Reference is on, or the bad
%   channels are found automatically), the ICA denoising (while CSD_ICA
%   takes it, or the periods erased were detected on the denoised
%   recording), the channels left out, the artifact periods (BlankArtifacts)
%   and the probe (EphysPipeline.resolveProbe: the CSD's columns are its).
S = c.Signals;
if ~isfield(S, 'LineNoise')   % where Signals.LineNoise was, so the hashes made then stay as they were
    S.LineNoise = lineNoisePart(c);
end
f = string(fieldnames(S));
perType = ismember(f, ["LFP" "MUA" "SPIKE" "AUX"]) | startsWith(f, ["LFP_" "MUA_" "SPIKE_" "AUX_"]);
auto = isfield(S, 'BadMode') && string(S.BadMode) == "auto";
if auto   % the automatic detection's LFP
    perType = perType & ~ismember(f, ["LFP_Fs" "LFP_HighpassOn" "LFP_HighpassHz" "LFP_LowpassOn" ...
        "LFP_LowpassHz" "LFP_NotchOn" "LFP_NotchHz" "LFP_NotchBW" "LFP_Reference" "LFP_ICA"]);
end
drop = f(perType | ismember(f, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir" "Suffix" "MatVersion" ...
    "SeparateFiles" "ChannelRemap" "CSD_Overwrite"]));
if ~(isfield(S, 'CSD_Method') && string(S.CSD_Method) == "kcsd")
    drop = [drop; f(startsWith(f, "CSD_K"))];
end
if ~(isfield(S, 'CSD_Grid') && string(S.CSD_Grid) == "step")
    drop = [drop; f(f == "CSD_StepUm")];
end
G = without(S, drop);
tick = @(t) ~isfield(G, t) || logical(G.(t));
takesICA = ica && (tick('CSD_ICA') || (auto && tick('LFP_ICA')));
if ~takesICA
    G = without(G, ["CSD_ICA" "LFP_ICA"]);
else
    G = referencedBeforeICA(G, c, "CSD");
end
o.Signals = G;
if (isfield(G, 'CSD_Reference') && logical(G.CSD_Reference)) || auto
    o.Reference = referencePart(c, d);
end
if takesICA || (ica && G.BlankArtifacts && autoDetected(c, "ApplyToSignals"))
    o.ICA = icaPart(c, d);
end
o = withOrder(o, c);
o.Exclude = d.excludedChannels();
if G.BlankArtifacts
    o.Artifacts = artifactPart(c, d);
end
o.Probe = EphysPipeline.resolveProbe(c.Probe, d);
end


function tf = autoDetected(c, apply)
%autoDetected  Whether the step's artifact periods include the automatic
%   detection (Artifacts.Enabled and Artifacts.<APPLY>) and it reads the
%   ICA-denoised recording: ICA placed before "Detection" in Denoise.Order
%   (always, for C without the Denoise section).
A = c.Artifacts;
tf = logical(A.Enabled) && isfield(A, apply) && logical(A.(apply));
if tf && hasSection(c, 'Denoise')
    tf = ~EphysDataset.detectsBefore(orderConfig(c), "ICA");
end
end


function p = icaPart(c, d)
%icaPart  The ICA denoising the step's reads take on D: the fit options of
%   the ICA section (EphysDataset.icaModelOptions, those the model's
%   fingerprint takes: Method, NumComponents, FitHighpassHz, FitSegmentSec,
%   FitSamples, and Tolerance while it is set, not NaN and not the
%   method's own: a hash without it is the one made before the option
%   existed, and the method's own fits the same model as NaN), with D's
%   chosen components (ICARemove) and the key of the model they were
%   chosen on (ICAModelKey). Not Selection, LineHz or the Suggest_* rules: they
%   decide only what a dataset never reviewed is suggested, and ICARemove
%   holds what came of it. Not Device either: it decides where the model
%   is fitted, not which model (ModelKey names the one in force); nor
%   MaxIterations: a fit stops where it converges, so the limit decides
%   only whether a slow fit fails, not which model a fit gives; nor
%   KeepUnconverged (a fit kept though it did not converge stopped at the
%   limit, but its model has a key of its own, ModelKey). Only while
%   ICA.Enabled is on. Groups only while "shank" and FitLowpassHz only
%   while not 0 (icaModelOptions), and
%   Taper (TaperUm and the probe's site positions, D's icaTaperKey) only
%   while ICA.TaperUm is above 0, so the hashes made before either option
%   existed stay as they were.
p = EphysDataset.icaModelOptions(c.ICA);   % the fields the section has, in the order they were always hashed
p.Remove = d.ICARemove;
p.ModelKey = d.ICAModelKey;
taper = d.icaTaperKey(c.ICA);
if ~isempty(taper)
    p.Taper = taper;
end
end


function a = artifactPart(c, d)
%artifactPart  What decides the artifact periods a step erases: the Artifacts
%   section and D's own periods, and where the detection reads
%   (EphysDataset.detectionOrderKey: Order) only while it is not after every
%   denoising step that acts, so the hashes made before it could be placed
%   stay as they were.
a = struct('Config', c.Artifacts, 'Manual', d.ManualArtifacts, 'Adjusted', d.ArtifactAdjustments);
if hasSection(c, 'Denoise')
    k = EphysDataset.detectionOrderKey(orderConfig(c));
    if k ~= ""
        a.Order = k;
    end
end
end


function G = referencedBeforeICA(G, c, types)
%referencedBeforeICA  G (the Signals section as hashed) with <TYPE>_Reference
%   on for each of TYPES computed and ticked for ICA, while the reference
%   acts and comes before ICA in C's Denoise.Order: deriveSignals then
%   references them before ICA, ticked for it or not (the ICA model is
%   fitted on referenced data), so their files are those a ticked reference
%   makes. For a caller whose signals take ICA (ICA on). Nothing for C
%   without the Denoise section (a script's stepOptions written before it).
if ~hasSection(c, 'Denoise')
    return
end
a = orderConfig(c);
if string(a.Reference) == "none" && ~a.LocalReference
    return
end
order = EphysDataset.checkDenoiseOrder(a.DenoiseOrder);
if find(order == "ICA") < find(order == "Reference")
    return
end
tick = @(t) ~isfield(G, t) || logical(G.(t));   % a tick G lacks is on, as the defaults have it
for t = types
    if isfield(G, t) && logical(G.(t)) && isfield(G, t + "_Reference") && tick(t + "_ICA")
        G.(t + "_Reference") = true;
    end
end
end


function a = orderConfig(c)
%orderConfig  What of C decides the order the steps act in, as an ArtifactConfig
%   (EphysDataset.denoiseOrderKey, detectionOrderKey): the steps that act,
%   the automatic detection and Denoise.Order.
a = struct('Reference', c.Reference.Mode, ...
    'LocalReference', isfield(c.Reference, 'Local') && logical(c.Reference.Local), ...
    'ICA', struct('Enabled', icaEnabled(c)), 'LineNoise', lineNoisePart(c), 'DenoiseOrder', c.Denoise.Order, ...
    'Enabled', hasSection(c, 'Artifacts') && logical(c.Artifacts.Enabled));
end


function h = recordedHash(d, key)
%recordedHash  The options_hash of D's Processing record KEY, "" when it has none.
h = "";
r = d.Processing.(key);
if isstruct(r) && isscalar(r) && isfield(r, 'options_hash')
    h = string(r.options_hash);
end
end
