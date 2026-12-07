function requireICA(obj, who)
%requireICA  Stop before a step reads the recording when its ICA denoising cannot be used.
%   requireICA(DS, WHO) does nothing while ArtifactConfig.ICA.Enabled is
%   off or icaProblems finds nothing; otherwise it is an error
%   (EphysDataset:ICA:Problems) that names WHO (the step) and each
%   problem: chiefly, components never chosen under ICA.Selection
%   "manual", which would leave the output without the denoising asked
%   for. The entry points that write an output (toBin, detectSpikes,
%   artifactIntervals, deriveSignals) call it before prepareICA (no fit
%   for a dataset that would be refused) and after it (a refit may void
%   the choice; an "auto" suggestion may settle it).
%
%   See also EphysDataset.icaProblems, EphysDataset.prepareICA.

p = obj.icaProblems();
if ~isempty(p)
    error('EphysDataset:ICA:Problems', '%s: the ICA denoising of %s cannot be used. %s', ...
        who, obj.Name, strjoin(p, " "));
end
end
