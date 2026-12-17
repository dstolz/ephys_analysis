function keepArtDetection(obj, d, auto)
%keepArtDetection  Keep AUTO, dataset D's automatic detection under the settings in force, for its ICA fit.
%   keepArtDetection(OBJ, D, AUTO): AUTO the [k x 2] periods (s) the
%   automatic detection found over the whole recording with the app's
%   settings (OBJ.Config, as applyArtifactConfigToProject put them on D),
%   before the bounds moved by hand and the manual periods: what Detect /
%   Preview found (analyzeArtifacts), or the detection the tab showed from
%   <Name>_artifacts.json. It is kept in the app's store
%   (artDetectionStore) under EphysPipeline.detectionKey, so an ICA fit
%   that leaves the detected periods out (Detection placed before ICA)
%   takes them from there instead of detecting again
%   (EphysPipeline.artifactIntervalsFor). Call it once the detection's
%   reference channels and ICA components are settled (as after the
%   detection). Nothing is kept when the key cannot be made. D holds it
%   too (EphysDataset.holdDetection): while the detection is placed before
%   a step that acts, D's reads fill these periods at its place (the
%   Artifacts plot, the ICA components window, the Visualize tab), and
%   take them from there.
%
%   See also artDetectionStore, onDetectArtifacts, showCachedArtifacts.
d.holdDetection(auto);
try
    key = EphysPipeline.detectionKey(obj.Config, d);
catch
    return
end
M = artDetectionStore(obj);
M(key) = double(reshape(auto, [], 2)); %#ok<NASGU> a handle: kept in the store
end
