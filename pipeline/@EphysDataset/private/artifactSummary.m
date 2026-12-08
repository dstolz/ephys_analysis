function summary = artifactSummary(res, det, Fs, channelNames, files)
%artifactSummary  What one automatic artifact detection found, as the Artifacts tab shows it.
%   SUMMARY = artifactSummary(RES, DET, FS, CHANNELNAMES, FILES) turns
%   artifactRun's RES into analyzeArtifacts' SUMMARY: the settings DET ran
%   with (method, threshold, mergeGapMs, minChannels, padMs; the running-RMS
%   window as RES resolved it), the recording's size, the samples each
%   channel exceeded its threshold and the samples the intervals cover.
%   artifactIntervals returns it too (its DETECTED output), so the pipeline's
%   artifact cache can keep it and the Artifacts tab show a cached detection
%   as it shows one it has just run (EphysPipeline.cachedDetection).
%
%   See also artifactRun, EphysDataset.analyzeArtifacts,
%   EphysDataset.artifactIntervals.
channelCounts = res.channelCounts;     % [1 x nChan], from the chunks that held data
if isempty(channelCounts); channelCounts = zeros(1, 0); end
nSamples = res.nSamples;

summary = struct();
summary.method      = det.method;
summary.threshold   = det.threshold;
summary.rmsWindowMs = res.rmsWindowMs;
summary.mergeGapMs  = det.mergeGapMs;
summary.minChannels = det.minChannels;
summary.padMs       = det.padMs;
summary.fs          = Fs;
summary.nSamples    = nSamples;
summary.durationSec = nSamples / max(Fs, 1);
summary.nChan       = numel(channelCounts);
summary.channelNames = channelNames;
summary.channelCounts = channelCounts;
summary.channelPct  = 100 * channelCounts / max(nSamples, 1);
summary.nBlanked    = res.nBlanked;
summary.fraction    = res.nBlanked / max(nSamples, 1);
summary.pctDuration = 100 * res.nBlanked / max(nSamples, 1);
summary.nIntervals  = res.numIntervals;
summary.intervals   = res.intervals;
summary.files       = files;
end
