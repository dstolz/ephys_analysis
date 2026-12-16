function applyArtifactConfigToProject(obj)
%applyArtifactConfigToProject  Push the Artifacts, Reference, ICA, LineNoise and Denoise sections onto every dataset.
%   Not while a run is under way: the datasets keep the settings it started
%   with.
if isempty(obj.Project) || obj.Project.NumDatasets == 0 || obj.RunActive; return; end
if ~obj.Applying
    obj.Config.Artifacts = obj.gatherArtifactsSection();
    obj.Config.Reference = obj.gatherReferenceSection();
    obj.Config.ICA = obj.gatherICASection();
    obj.Config.LineNoise = obj.gatherLineNoiseSection();
    obj.Config.Denoise = obj.gatherDenoiseSection();
end
acfg = EphysPipelineConfig.artifactConfig(obj.Config.Artifacts, obj.Config.Reference, obj.Config.ICA, ...
    obj.Config.LineNoise, obj.Config.Denoise);
for k = 1:obj.Project.NumDatasets
    obj.Project.Datasets(k).ArtifactConfig = acfg;
end
end
