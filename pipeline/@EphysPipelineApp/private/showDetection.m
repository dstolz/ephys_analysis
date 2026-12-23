function showDetection(obj, d, summary, note)
%showDetection  Show a detection of the active dataset D on the Artifacts tab.
%   showDetection(OBJ, D, SUMMARY, NOTE): SUMMARY as
%   EphysDataset.analyzeArtifacts returns it, found with the tab's settings
%   (on D.ArtifactConfig). It fills the per-channel table and the summary,
%   puts NOTE under Detect / Preview, and shows the detected artifacts in the
%   viewer, from the first.
%
%   See also showCachedArtifacts, onRerunDenoising, onDetectArtifacts.
obj.ArtView.summary = summary;
obj.refreshArtChannelTable();
obj.ArtSummaryLabel.Text = artifactSummaryText(summary, logical(obj.ArtEnableCheckBox.Value));
obj.ArtStatusLabel.Text = note;
obj.ArtView.intervals = summary.intervals;
obj.ArtView.previewed = true;
obj.ArtView.settings = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
if obj.ArtView.settings.LocalReference   % the map it read through: another one makes the preview stale
    obj.ArtView.settings.LocalReferenceMap = d.LocalReferenceMap;
end
obj.ArtView.fingerprint = d.detectionFingerprint(obj.ArtView.settings);   % and the dataset's channels and ICA choice it read with
obj.ArtViewSpinner.Value = 1;
obj.showArtifactView("artifact");
end
