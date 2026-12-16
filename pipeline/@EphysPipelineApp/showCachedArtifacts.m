function tf = showCachedArtifacts(obj)
%showCachedArtifacts  Show the active dataset's kept artifact detection on the Artifacts tab, without reading the recording.
%   TF = obj.showCachedArtifacts() looks for a detection kept in
%   <Name>_artifacts.json that holds what the tab's settings detect
%   (EphysPipeline.cachedDetection, Preview=true: automatic detection on or
%   off) with its per-channel counts: one a pipeline run wrote, or the
%   precompute after a copy (SessionPrecompute). When there is one, the tab
%   shows it as Detect / Preview shows what it has just found: the
%   per-channel table, the summary, the detected artifacts in the viewer
%   (from the first) and on the strip under it, and TF is true. Otherwise
%   nothing changes and TF is false: there is none, it was made with other
%   settings, or what it was made with cannot be known without reading the
%   recording (the bad channels, the reference channels or the ICA
%   components not settled yet; see cachedDetection).
%
%   Called when the Artifacts tab is shown (onTabChanged) or shows another
%   dataset (selectDataset), when the precompute has just done the active
%   dataset (pollPrecompute) - each time only while the tab shows no
%   preview yet - and by Detect / Preview first (onDetectArtifacts), which
%   reads the recording only when this finds nothing. Only the cache file is
%   read, and nothing is written; the detection shown is kept for the
%   ICA fit too (keepArtDetection).
%
%   See also EphysPipeline.cachedDetection, onDetectArtifacts, SessionPrecompute.
tf = false;
d = obj.currentDataset();
if isempty(d) || obj.RunActive
    return
end
try
    obj.applyArtifactConfigToProject();   % the tab's settings, as Detect / Preview takes them
    [ok, match, iv, summary] = EphysPipeline.cachedDetection(obj.Config, d, Preview=true);
catch
    return
end
if ~(ok && match && isstruct(summary))
    return
end
keepArtDetection(obj, d, iv);   % for an ICA fit that leaves these periods out (Detection before ICA)
obj.ArtView.summary = summary;
obj.refreshArtChannelTable();
obj.ArtSummaryLabel.Text = artifactSummaryText(summary, logical(obj.ArtEnableCheckBox.Value));
[~, f, e] = fileparts(EphysPipeline.artifactsFile(d));
obj.ArtStatusLabel.Text = sprintf("Kept detection of %s (%s%s, %d file(s)): the recording was not read again.", ...
    d.Name, f, e, numel(summary.files));
obj.ArtView.intervals = summary.intervals;
obj.ArtView.previewed = true;
obj.ArtView.settings = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
if obj.ArtView.settings.LocalReference   % the map it read through: another one makes the preview stale
    obj.ArtView.settings.LocalReferenceMap = d.LocalReferenceMap;
end
obj.ArtViewSpinner.Value = 1;
obj.showArtifactView("artifact");
tf = true;
end
