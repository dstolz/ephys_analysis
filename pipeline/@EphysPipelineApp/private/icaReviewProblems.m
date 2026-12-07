function p = icaReviewProblems(d, selection)
%icaReviewProblems  What a run would stop on in dataset D's ICA denoising, from its properties alone.
%   P = icaReviewProblems(D, SELECTION) is a string array, empty when
%   nothing stops a run: the cases of EphysDataset.icaProblems, worked out
%   from D's properties (ICARemoveSource, ICAModelKey, ICAState, its
%   reader) without fitting or loading a model, so the panel and the
%   previews can ask at no cost. SELECTION is the ICA.Selection in force
%   ("manual" or "auto"). Empty while D's ICA is off. A model fitted again
%   since the choice is only seen when D holds it (ICAState); the run's
%   plan, which calls icaProblems, sees it in <Name>_ica.mat too.
%
%   See also refreshICAPanel, EphysDataset.icaProblems, onDetectArtifacts.
p = strings(1, 0);
if isempty(d) || ~d.icaOn(); return; end
if ~isempty(d.Reader) && ~d.supportsRandomAccess()
    p(end+1) = "its recording cannot be read from any sample (no random access), which the ICA fit needs.";
end
if selection == "manual" && d.ICARemoveSource == "" && isempty(d.ICARemove)
    p(end+1) = "its ICA components were never reviewed: open ICA components..., tick the ones to remove and Save.";
end
st = d.ICAState;
chosen = ~isempty(d.ICARemove) || d.ICARemoveSource ~= "";
byHand = selection == "manual" || d.ICARemoveSource == "manual";   % under "auto" a voided suggestion is made again (icaProblems)
if chosen && byHand && d.ICAModelKey ~= "" && isstruct(st) && isfield(st, 'key') && string(st.key) ~= d.ICAModelKey
    p(end+1) = "its components were chosen on another model (fitted again since): review them again in ICA components....";
end
end
