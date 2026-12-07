function applyArtifactConfigToProject(obj)
%applyArtifactConfigToProject  Push the Artifacts, Reference and ICA sections onto every dataset.
%   Not while a run is under way: the datasets keep the settings it started
%   with.
if isempty(obj.Project) || obj.Project.NumDatasets == 0 || obj.RunActive; return; end
if ~obj.Applying
    obj.Config.Artifacts = obj.gatherArtifactsSection();
    obj.Config.Reference = obj.gatherReferenceSection();
    obj.Config.ICA = obj.gatherICASection();
end
acfg = EphysPipelineConfig.artifactConfig(obj.Config.Artifacts, obj.Config.Reference, obj.Config.ICA);
for k = 1:obj.Project.NumDatasets
    obj.Project.Datasets(k).ArtifactConfig = acfg;
end
end
