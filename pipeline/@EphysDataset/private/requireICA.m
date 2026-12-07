function requireICA(obj, who)
%requireICA  Stop before a step reads the recording when its ICA denoising cannot be used.
%   requireICA(DS, WHO) does nothing while ArtifactConfig.ICA.Enabled is
%   off or icaProblems finds nothing; otherwise it is an error
%   (EphysDataset:ICA:Problems) that names WHO (the step) and each
%   problem: chiefly, components never chosen under ICA.Selection
%   "manual", which would leave the output without the denoising asked
%   for. The streaming entry points that write an output (toBin,
%   detectSpikes, artifactIntervals) call it after prepareICA, which has
%   settled what it can (a voided choice, an "auto" suggestion).
%
%   See also EphysDataset.icaProblems, EphysDataset.prepareICA.

p = obj.icaProblems();
if ~isempty(p)
    error('EphysDataset:ICA:Problems', '%s: the ICA denoising of %s cannot be used. %s', ...
        who, obj.Name, strjoin(p, " "));
end
end
