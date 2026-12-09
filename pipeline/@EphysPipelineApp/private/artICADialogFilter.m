function f = artICADialogFilter(w)
%artICADialogFilter  The filter the Artifacts plot drew with, as the ICA components window takes it.
%   F = artICADialogFilter(W): from the window the plot drew (ArtView.win,
%   its acfg: the plot's Filter, artViewFilter), ICAComponentsDialog's
%   Filter: a struct of Type, Cutoff and Order; [] when it was drawn
%   unfiltered or nothing is drawn (W empty, or a read that failed). The
%   window then draws its time course filtered as the plot is.
%
%   See also artViewFilter, showArtifactView, onICAComponents, ICAComponentsDialog.

f = [];
if ~(isstruct(w) && isfield(w, 'acfg') && isstruct(w.acfg) && isfield(w.acfg, 'Filter') && w.acfg.Filter)
    return
end
f = struct('Type', string(w.acfg.FilterType), 'Cutoff', reshape(double(w.acfg.FilterCutoff), 1, []), ...
    'Order', double(w.acfg.FilterOrder));
end
