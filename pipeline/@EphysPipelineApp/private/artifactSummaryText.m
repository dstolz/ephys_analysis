function t = artifactSummaryText(s, enabled)
%artifactSummaryText  Aggregate artifact statistics as a monospaced block, its lines
%   short enough for the Artifacts tab's right column. S is an
%   EphysDataset.analyzeArtifacts summary (onDetectArtifacts) or a cached
%   one (showCachedArtifacts); ENABLED whether automatic detection is on.
if s.nChan > 0
    [pkPct, pkCh] = max(s.channelPct);
else
    pkPct = 0; pkCh = 0;
end
if strcmp(char(s.method), 'rms') && ~isnan(s.rmsWindowMs)
    winStr = sprintf('%.2f ms', s.rmsWindowMs);
else
    winStr = 'n/a';
end
onRun = 'not applied: detection is off';
if enabled; onRun = 'applied: detection is on'; end
lines = {
    sprintf('Method      %s, threshold %g', char(s.method), s.threshold)
    sprintf('RMS window  %s', winStr)
    sprintf('Stitch gap  %g ms, pad %g ms', s.mergeGapMs, s.padMs)
    sprintf('Min chans   %d', s.minChannels)
    sprintf('Duration    %.2f s, %d ch', s.durationSec, s.nChan)
    sprintf('            %d samples, %g Hz', s.nSamples, s.fs)
    ''
    sprintf('Blanked     %d samples (%.3f%%)', s.nBlanked, s.pctDuration)
    sprintf('Intervals   %d', s.nIntervals)
    sprintf('Worst ch    %d (%.3f%% flagged)', pkCh, pkPct)
    ''
    sprintf('On a run    %s', onRun)
    };
t = strjoin(lines, newline);
end
