function p = icaReviewProblems(d, selection)
%icaReviewProblems  What a run would stop on in dataset D's ICA denoising, from its properties alone.
%   P = icaReviewProblems(D, SELECTION) is a string array, empty when
%   nothing stops a run: the cases of EphysDataset.icaProblems that D's
%   properties tell (ICARemove, ICARemoveSource, ICAModelKey, ICAState,
%   its reader, its ICA options), without fitting, loading a model or
%   looking at a file. SELECTION is the ICA.Selection in force ("manual"
%   or "auto"). Empty while D's ICA is off.
%
%   It is called on every refresh of the Artifacts tab's ICA panel and on
%   every draw of Visualize (vizWithoutICA), where icaProblems' look at the
%   recording files and at <Name>_ica.mat would be paid on every control
%   change and every pan (slow on a network drive). The actions that read
%   the recording (Detect / Preview, the spikes preview, Visualize's load,
%   ICA components...) ask icaProblems itself. What only icaProblems sees:
%   a model fitted again since the choice while D does not hold it (only
%   in <Name>_ica.mat), and a component number past a model not held; the
%   first read settles those (EphysDataset.prepareICA), and this then
%   reports what it left.
%
%   The cases (see EphysDataset.prepareICA for the rules):
%     - an ICA option out of its range (EphysDataset.validateICA);
%     - a reader without random access while D holds no model (a model
%       kept in <Name>_ica.mat is not looked for);
%     - Selection "manual" and no choice (ICARemove empty, ICARemoveSource ""):
%       never reviewed, or a choice a refit voided;
%     - Selection "auto" and a hand-made choice a refit voided (ICARemove
%       empty, ICARemoveSource "", ICAModelKey the old model's: "waiting"):
%       no suggestion replaces it;
%     - a choice made by hand (or any choice under "manual") on another
%       model than the one D holds (ICAState.key ~= ICAModelKey).
%
%   See also refreshICAPanel, vizWithoutICA, EphysDataset.icaProblems.
p = strings(1, 0);
if isempty(d) || ~d.icaOn(); return; end
try
    EphysDataset.validateICA(EphysDataset.normalizeArtifactConfig(d.ArtifactConfig).ICA);
catch ME
    p(end+1) = "its ICA options cannot be used: " + string(ME.message);
    return
end
st = d.ICAState;
held = isstruct(st) && isscalar(st) && isfield(st, 'key');
if ~held && ~isempty(d.Reader) && ~d.supportsRandomAccess()
    p(end+1) = "its recording cannot be read from any sample (no random access), which the ICA fit needs.";
end
chosen = ~isempty(d.ICARemove) || d.ICARemoveSource ~= "";
waiting = ~chosen && d.ICAModelKey ~= "";
if selection == "manual" && ~chosen
    p(end+1) = "its ICA components were never reviewed: open ICA components..., tick the ones to remove and Save.";
elseif selection == "auto" && waiting
    p(end+1) = "its ICA components chosen by hand were voided when the model was fitted again, and " + ...
        "Selection ""auto"" does not replace a choice made by hand: open ICA components..., tick the ones to remove and Save.";
end
byHand = selection == "manual" || d.ICARemoveSource ~= "suggested";   % under "auto" a voided suggestion is made again
if chosen && byHand && d.ICAModelKey ~= "" && held && string(st.key) ~= d.ICAModelKey
    p(end+1) = "its components were chosen on another model (fitted again since): review them again in ICA components....";
end
end
