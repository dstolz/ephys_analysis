function tf = datasetBoxTabShown(obj)
%datasetBoxTabShown  True when the tab shown lists datasets in a Dataset box or the Review tab's Datasets table.
%   TF = datasetBoxTabShown(OBJ): the tab shown holds a Dataset box
%   (datasetPicker: Trials, Probe, Artifacts, Sorting, Spikes, Visualize)
%   or is the Review tab. These list only the ticked datasets
%   (keepActiveTicked).
tf = false;
if isempty(obj.Tabs) || ~isvalid(obj.Tabs); return; end
tab = obj.Tabs.SelectedTab;
tf = isequal(tab, obj.TabReview);
for dd = obj.DatasetPickers(isvalid(obj.DatasetPickers))
    if tf; return; end
    h = dd.Parent;   % up to the app's own tab: a box may sit in a tab group of its tab
    while ~isempty(h) && isvalid(h) && ~isequal(h.Parent, obj.Tabs)
        h = h.Parent;
    end
    tf = isequal(h, tab);
end
end
