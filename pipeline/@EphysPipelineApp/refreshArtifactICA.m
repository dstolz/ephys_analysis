function refreshArtifactICA(obj)
%refreshArtifactICA  The Artifacts plot follows the ICA components window: its ticks, the component it shows, its model.
%   obj.refreshArtifactICA() is the window's OnChange (onICAComponents):
%   called after a tick, Suggest, Clear, a component picked, Fit again,
%   and once the window closes. The window drawn (ArtView.win) takes out
%   the components the window has ticked while it is open, the dataset's
%   saved choice once it is closed (artICAModel), worked out again from
%   the recording as stored the window kept (win.ica.raw, artICASignal):
%   nothing is read. The component shown picks the lanes while Follow
%   component is ticked (drawArtifactView). The time zoom is kept. The
%   signal is worked out again only when the model or the components
%   taken out changed (artICAKey), and the Selection tab is then measured
%   again (measureArtifactSelection: it scores the signal); what the
%   subtitle says (reviewed or not, the window's ticks or the saved
%   choice, the components the model lacks, why there is no model) follows
%   on every call, so a review saved with nothing ticked, which keeps the
%   signal, no longer reads "NOT ICA denoised".
%
%   A window read without the ICA view (no model then: read before the
%   ICA components window opened, or with ICA off) is read again
%   (showArtifactView), as stored. Nothing drawn: only the strip under the
%   plot follows (drawArtifactOverview: its ICA lines, the ticks and the
%   component shown), as it does on every redraw.
%
%   See also onICAComponents, showArtifactView, drawArtifactView, artICAModel,
%   drawArtifactOverview.

w = obj.ArtView.win;
if isempty(w) || ~isstruct(w) || isfield(w, 'error')
    obj.drawArtifactOverview();   % the strip's ICA lines follow the window all the same
    return
end
d = obj.currentDataset();
if isempty(d)
    obj.drawArtifactOverview();
    return
end
m = artICAModel(obj, d, false);
if ~isfield(w, 'ica') || isempty(w.ica)
    if ~isempty(m.state)
        obj.showArtifactView();   % read again, as stored
    else
        obj.drawArtifactOverview();
    end
    return
end
key = artICAKey(m);
changed = key ~= w.ica.key;   % the signal: the model or the components taken out
if changed
    st = m.state;
    if isempty(st)
        w.X = double(w.ica.before);   % no model to take components out with: the recording without ICA
    else
        w.X = artICASignal(d, w.ica, st, m.remove);
    end
    w.ica.key = key;
end
% what the subtitle says follows the model on every call: a review saved with nothing ticked
% keeps the key (the same model, nothing out) but is reviewed now
w.ica.remove = m.remove;
w.ica.dropped = m.dropped;
w.ica.reviewed = m.reviewed;
w.ica.live = m.live;
w.ica.why = m.why;
obj.ArtView.win = w;
obj.drawArtifactView();
if changed && ~isempty(obj.ArtView.sel)
    obj.measureArtifactSelection();   % the stretch measured, scored on the signal as it now is
end
end
