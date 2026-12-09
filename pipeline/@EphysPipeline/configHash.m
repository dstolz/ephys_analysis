function h = configHash(c, step, d)
%configHash  A hash of the config options the output of STEP is made with, for dataset D.
%   H = EphysPipeline.configHash(C, STEP, D), C the config or a struct with
%   the sections STEP reads (a standalone script's stepOptions; a pipeline's is
%   pipe.stepHash), STEP "sorting", "signals", "spikes" or
%   "export:<format>": "cfg-" and 16 hexadecimal digits
%   (EphysDataset.optionsHash) of the step's section of the config - but
%   for what only says where or whether the file is written (Enabled,
%   Overwrite (Signals: <TYPE>_Overwrite), OverwriteStale, OutputDir, Suffix, MatVersion, how a sort is
%   run: Execution, MaxConcurrent, Devices, DryRun, SkipExisting, PythonExe,
%   CondaEnv, BinDir) - with what else decides the result for D: the common
%   reference (and, while Reference.Local is on, D's local reference map),
%   while ICA.Enabled is on the ICA denoising (icaPart: the fit options
%   with D's chosen components and the model they were chosen on; for
%   "signals" only when a derived signal takes it, or the periods it erases
%   were detected on the denoised recording), the channels left out, the artifact periods (the Artifacts
%   section and D's manual periods and moved bounds) when the step erases
%   them, the probe when the step reads its geometry and, for an export,
%   the sorted units folder and the signals it reads (their own hash).
%
%   The writers record it as options_hash of the step's Processing record
%   (they get it in the Provenance they are called with, see
%   EphysDataset.processingRecord); outputState compares the recorded
%   hash with this one, so a step whose config changed since is "stale".
%   The "cfg-" prefix tells it from the hash a writer makes of its own
%   options when it is called without the pipeline.
%
%   While ICA.Enabled is off - or C has no ICA section at all (the
%   stepOptions of a script made before the section existed) - neither
%   the ICA section nor the Signals ticks LFP_ICA, MUA_ICA and SPIKE_ICA
%   are hashed, so the hash is what it was before ICA denoising existed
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
        G = without(c.Signals, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir" "Suffix" "MatVersion" ...
            "LFP_Overwrite" "MUA_Overwrite" "SPIKE_Overwrite" "AUX_Overwrite"]);
        takesICA = ica && signalsTakeICA(G);
        if ~takesICA   % the ticks decide nothing then (and a config from before them hashes as it did)
            G = without(G, ["LFP_ICA" "MUA_ICA" "SPIKE_ICA"]);
        end
        o.Signals = G;
        o.Reference = referencePart(c, d);
        if takesICA || (ica && G.BlankArtifacts && autoDetected(c, "ApplyToSignals"))
            o.ICA = icaPart(c, d);   % the signals take it, or the periods they erase were detected on the denoised recording
        end
        o.Exclude = d.excludedChannels();
        if G.BlankArtifacts
            o.Artifacts = artifactPart(c, d);
        end
    case "spikes"
        K = without(c.Spikes, ["Enabled" "Overwrite" "OverwriteStale" "OutputDir" "Suffix" "MatVersion"]);
        o.Spikes = K;
        o.Reference = referencePart(c, d);
        if ica
            o.ICA = icaPart(c, d);
        end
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
s = rmfield(s, intersect(fieldnames(s), cellstr(names)));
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


function tf = signalsTakeICA(G)
%signalsTakeICA  Whether a derived signal the Signals section G writes takes the ICA projection.
%   A tick G lacks is on, as the section's defaults have it.
tick = @(t) ~isfield(G, t) || logical(G.(t));
tf = any([G.LFP && tick('LFP_ICA'), G.MUA && tick('MUA_ICA'), G.SPIKE && tick('SPIKE_ICA')]);
end


function tf = autoDetected(c, apply)
%autoDetected  Whether the step's artifact periods include the automatic
%   detection (Artifacts.Enabled and Artifacts.<APPLY>), which reads the
%   denoised recording.
A = c.Artifacts;
tf = logical(A.Enabled) && isfield(A, apply) && logical(A.(apply));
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
%artifactPart  What decides the artifact periods a step erases: the Artifacts section and D's own periods.
a = struct('Config', c.Artifacts, 'Manual', d.ManualArtifacts, 'Adjusted', d.ArtifactAdjustments);
end


function h = recordedHash(d, key)
%recordedHash  The options_hash of D's Processing record KEY, "" when it has none.
h = "";
r = d.Processing.(key);
if isstruct(r) && isscalar(r) && isfield(r, 'options_hash')
    h = string(r.options_hash);
end
end
