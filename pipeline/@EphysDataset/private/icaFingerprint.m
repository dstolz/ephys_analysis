function [inputs, ch, fp, groups] = icaFingerprint(obj, c, ~)
%icaFingerprint  What decides dataset DS's ICA model.
%   [INPUTS, CH] = icaFingerprint(DS, C), C the ICA options
%   (ArtifactConfig.ICA, normalized): CH the recording channels fitted
%   (1-based, ascending: all NumChannels but excludedChannels, the bad
%   channels among them, as they stand) and INPUTS, as JSON text, what the model depends on but the
%   files' modified times: the reader, the recording files, the sample
%   count, rate and channel count, CH, and the options Method,
%   NumComponents, FitHighpassHz, FitSegmentSec, FitSamples, Tolerance and
%   FitLowpassHz (EphysDataset.icaModelOptions, the one list of them).
%   FitLowpassHz only when it is not 0 (no low-pass: the fingerprint made
%   before the option existed). Tolerance only
%   when it is set: not NaN and not the method's own (icaSolverDefaults:
%   1e-7 for picard, 1e-6 for rica, which fit the same model as NaN). A
%   fingerprint without it is the one made before the option existed, so
%   the models fitted then are reused and keep their keys, and ticking or
%   unticking the app's Method's default without changing the number
%   keeps the model and the choice made on it. Not the
%   manual artifact periods (left out of the fit), MaxIterations (a fit
%   stops where it converges, so the limit decides only whether a slow
%   fit fails, never which model a fit that converged gives),
%   KeepUnconverged (a fit that converged is the same either way; a model
%   that did not converge is used only while the two keep it,
%   icaModelUsable, and has a key of its own), Device (the CPU and the
%   GPU fit the same model up to rounding: a model fitted on either is
%   kept when it changes), Selection, LineHz or the Suggest_* rules:
%   changing those keeps the model. A held state
%   (ICAState.inputs) is used while INPUTS match; the files are not
%   looked at on every read.
%
%   [INPUTS, CH, FP] = icaFingerprint(DS, C, true) also looks at the
%   files: FP is INPUTS with their modified times (a file written again is
%   fitted again), the fingerprint <Name>_ica.mat is reused under. The
%   model's key (ICAModelKey) is not made here: prepareICA makes it from FP
%   and the fitted model itself (its U, to jsonencode's digits), so a
%   refit that does not reproduce the model has another key and voids the
%   choice.
%
%   Under ICA.Groups "shank", INPUTS also hold Groups (icaModelOptions) and
%   the probe file the dataset is laid out on (ProbeFile, else
%   DefaultProbeFile: probeLayout), and [INPUTS, CH, FP, GROUPS] =
%   icaFingerprint(DS, C, true) reads that probe: GROUPS [1 x numel(CH)]
%   is each fitted channel's shank (kcoords; NaN off the probe, all NaN
%   without one), icaFit's Groups, and FP holds it too, so a probe whose
%   shanks changed fits again once the state is read back (a held state is
%   used while INPUTS, the probe's path, match). GROUPS is [] under
%   "all", and FP and INPUTS are then as they were before the option.
%
%   While a denoising step comes before ICA in ArtifactConfig.DenoiseOrder
%   and acts (denoiseSteps(Until="ICA"): the line noise, the reference),
%   INPUTS also hold before: those steps in their order and what decides
%   each (the line-noise options; the reference's mode, channels and local
%   map), since the fit sample is taken through them (prepareICA). Changing
%   one fits the model again, and the components chosen on the old one are
%   voided. The automatic detection counts as such a step while it is on
%   and placed before ICA (EphysDataset.detectsBefore): the fit then leaves
%   out the periods it finds and reads them filled (prepareICA), so before
%   holds it at its place in order, its detector settings (detection: what
%   decides the periods but the steps it reads, which before holds already,
%   and the channels, INPUTS' own) and fill "line" (the models fitted while
%   the sample still carried the artifacts fit again). Absent while no step before ICA acts (the default order with
%   the line noise off), so the models fitted before the order existed
%   keep their keys.
%
%   See also EphysDataset.prepareICA, EphysDataset.icaProblems.

N = obj.NumSamples;
nCh = obj.NumChannels;
ch = setdiff(1:nCh, obj.excludedChannels());   % the bad channels among them
ch = reshape(ch, 1, []);
s = struct('schema', "ica-state/1", 'reader', string(obj.Reader.Kind), ...
    'files', {cellstr(obj.Files(:).')}, 'nSamples', N, 'fs', obj.Fs, 'nChannels', nCh, 'channels', ch);
m = EphysDataset.icaModelOptions(c);   % Method .. FitSamples, then Tolerance only when set and not the method's own, Groups only when not "all"
for f = string(fieldnames(m)).'
    s.(f) = m.(f);
end
byShank = isfield(m, 'Groups') && m.Groups == "shank";
if byShank   % the probe the shanks come from (its path: the files are not looked at here)
    s.probe = obj.ProbeFile;
    if s.probe == ""; s.probe = obj.DefaultProbeFile; end
end
b = stepsBefore(obj);   % only when a step comes before ICA: the models fitted before the order existed keep theirs
if ~isempty(fieldnames(b))
    s.before = b;
end
inputs = string(jsonencode(s));
fp = "";
groups = [];
if nargout < 3
    return
end
modified = zeros(1, numel(obj.Files));   % a file written again (a replaced recording) is fitted again
for k = 1:numel(obj.Files)
    f = dir(fullfile(obj.Folder, obj.Files(k)));
    if isscalar(f); modified(k) = round(f.datenum * 86400); end
end
F = struct('inputs', inputs, 'modified', modified);
if byShank   % each fitted channel's shank, as the probe has it now
    L = obj.probeLayout();
    groups = NaN(1, numel(ch));
    in = ch <= numel(L.shank);
    groups(in) = L.shank(ch(in));
    F.shanks = groups;
end
fp = string(jsonencode(F));
end


function b = stepsBefore(obj)
%stepsBefore  The denoising steps the fit sample takes before ICA
%   (denoiseSteps(Until="ICA"): those placed before it in DenoiseOrder that
%   act), and what decides each: order, the steps in their order;
%   lineNoise, ArtifactConfig.LineNoise but Enabled; reference, its mode,
%   the channels it is taken over (referenceChannels) and, while the local
%   reference is on, LocalReferenceMap (localReferenceRecord); detection,
%   the detector settings while the automatic detection is placed before
%   ICA (order then holds "Detection" at its place). An empty struct when
%   no step before ICA acts.
b = struct();
pre = obj.denoiseSteps(Until="ICA");
acfg = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig);
detects = EphysDataset.detectsBefore(acfg, "ICA");
if isempty(pre) && ~detects
    return
end
order = pre;
if detects
    whole = EphysDataset.checkDenoiseOrder(acfg.DenoiseOrder);
    order = whole(ismember(whole, [pre "Detection"]));
end
b.order = strjoin(order, ">");
if any(pre == "LineNoise")
    b.lineNoise = rmfield(acfg.LineNoise, 'Enabled');
end
if any(pre == "Reference")
    r = struct('mode', obj.referenceMode(), 'channels', double.empty(1, 0));
    if r.mode ~= "none"
        r.channels = obj.referenceChannels();
    end
    if obj.localReferenceOn()
        r.local = EphysDataset.localReferenceRecord(obj.LocalReferenceMap);
    end
    b.reference = r;
end
if detects
    b.detection = detectorSettings(obj, acfg);
    b.fill = "line";   % the sample reads the periods filled (applyDenoise): a model fitted before that fits again
end
end


function s = detectorSettings(obj, acfg)
%detectorSettings  What decides the periods the automatic detection finds,
%   but the steps it reads through (stepsBefore holds them) and the channels
%   (the fingerprint's own): the detector and its filter, and the
%   common-mode test of the recording as stored while a reference is
%   placed before the detection (artifactRun: it is skipped otherwise).
f = ["Method" "Threshold" "RmsWindowMs" "MergeGapMs" "MinChannels" "PadMs" ...
    "Filter" "FilterType" "FilterCutoff" "FilterOrder"];
if any(obj.denoiseSteps(Until="Detection") == "Reference")
    f = [f "CommonModeUnreferenced" "CommonModeThreshold"];
end
s = struct();
for k = f
    s.(k) = acfg.(k);
end
end
