function k = artICAKey(m)
%artICAKey  What the ICA view's window with components taken out depends on: the model and the components.
%   K = artICAKey(M) is a string from artICAModel's M: the model's key (its
%   component count without one) and the components removed. Two Ms with
%   the same K give the same window (artICASignal), so refreshArtifactICA
%   redraws without working it out again.
%
%   See also artICAModel, refreshArtifactICA.

k = "none";
st = m.state;
if isempty(st); return; end
mk = "";
if isfield(st, 'key') && ~isempty(st.key)
    mk = string(st.key);
    mk = mk(1);
end
k = sprintf("%s|%dx%d|%s", mk, size(st.U, 1), size(st.U, 2), mat2str(reshape(double(m.remove), 1, [])));
end
