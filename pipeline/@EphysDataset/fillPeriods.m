function [iv, source] = fillPeriods(obj, opts)
%fillPeriods  The artifact periods the reads fill at Detection's place.
%   IV = ds.fillPeriods() is [k x 2] [tStart tEnd) seconds, merged: the
%   periods the automatic detection finds over the whole recording, with the
%   bounds moved by hand (adjustArtifacts), and the manual periods
%   (ManualArtifacts), as artifactIntervals() gives them. A denoised read
%   that reaches Detection's place in ArtifactConfig.DenoiseOrder fills them
%   there while the detection is on and placed before a step that acts
%   (fillsAtDetection, applyDenoise), so the steps after it (ICA and its
%   fit, the references, the line noise) read no artifact. IV is empty
%   while the reads do not fill, as in the default order (Detection last).
%
%   The detection is not made on every read. In this order, the first that
%   matches what decides it now (detectionFingerprint) is taken:
%     "held"      the one the dataset holds (HeldDetection: holdDetection,
%                 which EphysPipeline.artifactIntervalsFor calls with each
%                 detection it makes or reads);
%     "cache"     the one in <outputFolder>/<Name>_artifacts.json, the
%                 pipeline's cache (EphysPipeline.artifactIntervalsFor),
%                 then held;
%     "detected"  a detection made here (artifactIntervals, IncludeManual
%                 false; the whole recording is read), then held.
%   The bounds moved by hand and the manual periods are taken as they stand
%   on every call, so changing them needs no new detection. SOURCE says
%   which ("none" while the reads do not fill; "manual" when Detect is false
%   and none was at hand: IV holds the manual periods alone).
%
%   Options
%     Detect       (1,1) logical  detect when none is at hand (default true)
%     ProgressFcn  function handle  artifactIntervals' ProgressFcn(i, nChunks,
%                  chunkName), while it detects
%
%   A caller that streams on a process pool (toBin, detectSpikes,
%   noiseLevels) finds the periods once on the client and passes them to
%   its reads (readChunkUV's FillPeriods), so no worker detects.
%
%   See also EphysDataset.applyDenoise, EphysDataset.holdDetection,
%   EphysDataset.fillsAtDetection, EphysDataset.artifactIntervals.

arguments
    obj (1,1) EphysDataset
    opts.Detect (1,1) logical = true
    opts.ProgressFcn = []
end
iv = zeros(0, 2);
source = "none";
if ~EphysDataset.fillsAtDetection(obj.ArtifactConfig)
    return
end
auto = [];
fp = obj.detectionFingerprint();
h = obj.HeldDetection;
if isstruct(h) && isfield(h, 'fingerprint') && string(h.fingerprint) == fp
    auto = h.auto;
    source = "held";
end
if source == "none"
    f = fullfile(obj.outputFolder(), obj.Name + "_artifacts.json");
    if isfile(f)
        c = readJsonFile(f, ErrorOnFail=false);
        if isstruct(c) && all(isfield(c, {'fingerprint', 'intervals'})) && string(c.fingerprint) == fp
            auto = double(reshape(c.intervals, [], 2));
            obj.holdDetection(auto);
            source = "cache";
        end
    end
end
if source == "none" && opts.Detect
    fprintf('%s: detecting artifacts over the recording, to fill them at Detection''s place in the Denoise order.\n', ...
        obj.Name);
    auto = obj.artifactIntervals(IncludeAuto=true, IncludeManual=false, ProgressFcn=opts.ProgressFcn);
    obj.holdDetection(auto);   % its fingerprint as the detection left the reference and ICA settled
    source = "detected";
end
if source == "none"
    source = "manual";
    auto = zeros(0, 2);
end
manual = obj.ManualArtifacts;
if isempty(manual); manual = zeros(0, 2); end
adj = zeros(0, 2);
if ~isempty(auto)
    adj = obj.adjustArtifacts(double(reshape(auto, [], 2)));
end
iv = EphysDataset.mergeIntervals([manual; adj]);
end
