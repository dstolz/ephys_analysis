function m = artICAModel(obj, d, settle)
%artICAModel  The ICA model and the components the Artifacts plot takes out of dataset D.
%   M = artICAModel(OBJ, D, SETTLE) is a struct:
%     state     the ICA model (EphysDataset.prepareICA's state), [] = none:
%               the plot then draws the recording as read, with no ICA view
%     remove    the components taken out (a row; none = after equals before)
%     live      true while the ICA components window is open on D: state and
%               remove are the window's (its ticks, saved or not)
%     reviewed  false when a run would stop on D's ICA choice
%               (icaReviewProblems: components never reviewed, a voided
%               choice), so nothing is taken out
%     dropped   component numbers of D's choice its model lacks (left out)
%   While the window is open on D (icaDialogOn) its model and ticks are
%   used. Otherwise, with D's ICA on and its choice reviewed, the model is
%   D's: with SETTLE true it is settled as a read settles it
%   (EphysDataset.prepareICA: the model kept, or fitted, and the choice
%   voided or suggested), with SETTLE false the one D holds (ICAState; no
%   file is looked at). The choice is D's ICARemove.
%
%   See also showArtifactView, refreshArtifactICA, artICASignal, icaDialogOn.

m = struct('state', [], 'remove', zeros(1, 0), 'live', false, 'reviewed', true, 'dropped', zeros(1, 0));
if isempty(d); return; end
dlg = icaDialogOn(obj, d);
if ~isempty(dlg)
    m.state = dlg.State;
    m.remove = dlg.remove();
    m.live = true;
    return
end
if ~d.icaOn(); return; end
if ~isempty(icaReviewProblems(d, obj.Config.ICA.Selection))
    m.state = d.ICAState;   % for Original / ICA removed to say so: nothing is taken out
    m.reviewed = false;
    return
end
if settle
    m.state = d.prepareICA();
else
    m.state = d.ICAState;
end
if isempty(m.state) || ~isstruct(m.state) || ~isfield(m.state, 'U')
    m.state = [];
    return
end
r = reshape(double(d.ICARemove), 1, []);
ok = r >= 1 & r <= size(m.state.U, 1) & r == round(r);
m.remove = unique(r(ok));
m.dropped = r(~ok);
end
