function m = artICAModel(obj, d, settle)
%artICAModel  The ICA model and the components the Artifacts plot takes out of dataset D.
%   M = artICAModel(OBJ, D, SETTLE) is a struct:
%     state     the ICA model (EphysDataset.prepareICA's state), [] = none:
%               the plot then draws the recording without ICA
%     remove    the components taken out (a row; none = after equals before)
%     live      true while the ICA components window is open on D: state and
%               remove are the window's (its ticks, saved or not)
%     reviewed  false when a run would stop on D's ICA choice
%               (icaReviewProblems: components never reviewed, a voided
%               choice), so nothing is taken out
%     dropped   component numbers of D's choice its model lacks (left out)
%     why       why there is no model although D's ICA is on and its
%               choice reviewed ("" otherwise): "the ICA fit was canceled"
%               (SETTLE true), "its ICA model is not fitted yet" (SETTLE false)
%   While the window is open on D (icaDialogOn) its model and ticks are
%   used. Otherwise, with D's ICA on and its choice reviewed, the model is
%   D's: with SETTLE true it is settled as a read settles it
%   (EphysDataset.prepareICA: the model kept, read back from
%   <Name>_ica.mat, or fitted, and the choice voided or suggested), with
%   SETTLE false the one D holds (ICAState; no file is looked at). The
%   choice is D's ICARemove.
%
%   SETTLE true never fits unseen: a fit (the model missing, or kept for
%   other settings or bad channels) runs under a progress dialog with
%   Cancel (prepareICAInDialog), made only once the fit starts, so a model
%   held or read back shows no dialog. Cancel keeps nothing: STATE is []
%   and WHY says so, and the plot draws the recording without ICA
%   (showArtifactView). A fit that fails throws, as a read would.
%
%   See also showArtifactView, refreshArtifactICA, artICASignal, icaDialogOn.

m = struct('state', [], 'remove', zeros(1, 0), 'live', false, 'reviewed', true, 'dropped', zeros(1, 0), ...
    'why', "");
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
    try
        m.state = prepareICAInDialog(d, @() uiprogressdlg(obj.Fig, "Title", "Artifacts: ICA model", ...
            "Indeterminate", "on", "Cancelable", "on", "Message", "Fitting the ICA components of " + d.Name + ...
            " for the Artifacts plot: no model is kept for the settings and channels in force."), ...
            Pipeline=@() obj.buildPipeline());
    catch ME
        if ~strcmp(ME.identifier, 'prepareICAInDialog:Canceled')
            rethrow(ME);
        end
        m.state = [];
        m.why = "the ICA fit was canceled";
        return
    end
    if ~isempty(icaReviewProblems(d, obj.Config.ICA.Selection))
        m.reviewed = false;   % the settled choice was voided (a new model): nothing is taken out
        return
    end
else
    m.state = d.ICAState;
end
if isempty(m.state) || ~isstruct(m.state) || ~isfield(m.state, 'U')
    m.state = [];
    m.why = "its ICA model is not fitted yet";
    return
end
r = reshape(double(d.ICARemove), 1, []);
ok = r >= 1 & r <= size(m.state.U, 1) & r == round(r);
m.remove = unique(r(ok));
m.dropped = r(~ok);
end
