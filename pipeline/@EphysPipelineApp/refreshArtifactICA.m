function refreshArtifactICA(obj)
%refreshArtifactICA  The Artifacts plot follows the ICA components window: its ticks, the component it shows, its model.
%   obj.refreshArtifactICA() is the window's OnChange (onICAComponents):
%   called after a tick, Suggest, Clear, a component picked, Fit again,
%   and once the window closes. The window drawn (ArtView.win) takes out
%   the components the window has ticked while it is open, the dataset's
%   saved choice once it is closed (artICAModel), worked out again from
%   the recording as stored the window kept (win.ica.raw, artICASignal):
%   nothing is read. The component shown picks the lanes while Follow
%   component is ticked (drawArtifactView). The time zoom is kept.
%
%   A window read without the ICA view (no model then: read before the
%   ICA components window opened, or with ICA off) is read again
%   (showArtifactView), as stored. Nothing drawn: nothing to do.
%
%   See also onICAComponents, showArtifactView, drawArtifactView, artICAModel.

w = obj.ArtView.win;
if isempty(w) || ~isstruct(w) || isfield(w, 'error')
    return
end
d = obj.currentDataset();
if isempty(d); return; end
m = artICAModel(obj, d, false);
if ~isfield(w, 'ica') || isempty(w.ica)
    if ~isempty(m.state)
        obj.showArtifactView();   % read again, as stored
    end
    return
end
key = artICAKey(m);
changed = key ~= w.ica.key;
if changed
    st = m.state;
    if isempty(st)
        w.X = double(w.ica.before);   % no model to take components out with: the recording without ICA
    else
        w.X = artICASignal(d, w.ica, st, m.remove);
    end
    w.ica.key = key;
    w.ica.remove = m.remove;
    w.ica.dropped = m.dropped;
    w.ica.reviewed = m.reviewed;
end
w.ica.live = m.live;
obj.ArtView.win = w;
obj.drawArtifactView();
if changed && ~isempty(obj.ArtView.sel)
    obj.measureArtifactSelection();   % the stretch measured, scored on the signal as it now is
end
end
