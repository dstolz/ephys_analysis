function [ch, bad] = excludedChannels(obj)
%excludedChannels  The channels every step leaves out.
%   CH = ds.excludedChannels() returns, 1-based and sorted, ExcludeChannels
%   (set on the Probe tab) and BadChannels. A channel marked bad is treated
%   as if it had not been recorded: it takes no part in the common
%   reference, the ICA fit, artifact detection or sorting (dropped from the
%   sorter's chanMap; it stays in the .bin), it is left out of spike
%   detection and dropped by the Signals step, so the exports hold none of
%   them. ExcludeChannels are, there, as Spikes.Channels and
%   Signals.ExcludeHandling say. ArtifactConfig.ExcludeBadChannels does not
%   decide this: it only lets a run find the bad channels of a dataset
%   whose list was never set (prepareBadChannels). Nothing is worked out
%   here: a run settles BadChannels first.
%
%   [CH, BAD] = ds.excludedChannels() also returns the bad channels alone.
%
%   While ArtifactConfig.LocalReference is on, the channels the local
%   reference makes all zeros (localReferenceZeroed: a reference channel in
%   its own group) are bad channels too, in CH and BAD: every step leaves
%   them out as it does the bad channels.
%
%   See also EphysDataset.prepareBadChannels, EphysDataset.referenceChannels,
%   EphysDataset.localReferenceZeroed.

bad = unique(obj.BadChannels);
zeroed = obj.localReferenceZeroed();
if ~isempty(zeroed)
    bad = unique([reshape(bad, 1, []), zeroed]);
end
if isempty(bad)
    bad = double.empty(1, 0);
end
ch = unique([obj.ExcludeChannels, bad]);
if isempty(ch)
    ch = double.empty(1, 0);
end
end
