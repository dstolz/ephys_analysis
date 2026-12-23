function key = figureViewKey(obj, k)
%figureViewKey  What figure K's preview is drawn from: a preview drawn with another key is out of date.
%   KEY = figureViewKey(OBJ, K) is a struct of
%     figure       Config.Figures(K), its event reference, epoch window and
%                  trial selection taken from Defaults where "default" (as
%                  figureFor resolves them: its panels' "default" are the
%                  figure's), enabled set (a figure that is off is
%                  previewed too)
%     data         the active dataset's key; for a figure across sessions
%                  the keys of the ticked datasets instead (it does not
%                  use the active one)
%     observation  the observation it shows (FigureObservation, by id)
%     downsample   the rates its layers' signals are read at
%                  (Source.Downsample of those signals alone: a field per
%                  signal its layers read, [] = the rate on file)
%     signalFilter the filters its layers' signals are read through
%                  (Source.SignalFilter of those signals alone, a field
%                  each; a panel's own filter is in the figure)
%     generation   FigurePreviewGeneration (a scan reads the data again)
%     variables    the values of the active dataset's variables (a cell
%                  of DatasetVariables.values, datasetVariableSets: the
%                  labels that name them print them); {} for a figure
%                  across sessions
%     stars        for a figure on the probe with Starred only: the active
%                  dataset's starred units (else channels), which pick its
%                  tiles while its observation stays "the probe: 5 units on
%                  1 shank"; [] for any other figure (its observation says
%                  which starred one it shows)
%     page         the page it is exported on, [width height] cm
%                  (figurePage: the figure's own size, else the Export
%                  tab's Width and Height; Dpi for a size in px), which
%                  the preview is shaped like and scaled to (fitFigureViews,
%                  previewScale) and a run draws on (newExportFigure). Not
%                  what it is computed from: previewDataKey leaves it out,
%                  so another page draws the preview again from what was
%                  computed (redrawFigurePreview, quickFigurePreview)
%   refreshFigurePreview keeps the key it drew with (FigurePreviewDrawn,
%   FigureViews.Drawn); its tails (finishPreview), previewFigureView,
%   markFigureTree and the drawing's other readers (Open in window, Export
%   preview: figureViewFresh) compare. So
%   an edit of one figure leaves the others' previews current, an edit of
%   the defaults reaches the figures that use them, a signal's new rate
%   or filter the figures that read that signal, another dataset or a
%   scan every figure, a dataset's variables edited the figures drawn
%   from it, a star set or cleared the probe figures with Starred
%   only, the Export tab's page the figures that follow it, and an
%   edit undone makes a preview current again.
%   The design is not in it: choosing one redraws every drawn preview in
%   place, the hidden ones too (PlotDesign.redrawAll). Nor is the
%   preview's own width on screen (the window's size): a resize lays the
%   drawing out again (fitFigureViews) and leaves it current.
%
%   See also syncFigureView, previewFigureView, markFigureTree, figureViewFresh.
key = [];
if k < 1 || k > numel(obj.Config.Figures); return; end
fig = obj.Config.Figures(k);
fig.enabled = true;
D = obj.Config.Defaults;
if isequal(fig.ref, "default");       fig.ref = D.EventRef;        end
if isequal(fig.window, "default");    fig.window = D.Window;       end
if isequal(fig.selection, "default"); fig.selection = D.Selection; end
data = "";
vars = {};
stars = [];
if ~isempty(obj.Runner)
    if fig.sessions.enabled   % (drawn on Preview alone: its datasets' variables are not read on each edit)
        data = reshape(string(obj.Runner.Keys(obj.tickedDatasetIndices())), 1, []);
    elseif obj.ActiveIdx >= 1 && obj.ActiveIdx <= numel(obj.Runner.Keys)
        data = string(obj.Runner.Keys(obj.ActiveIdx));
        vars = cellfun(@DatasetVariables.values, obj.datasetVariableSets(obj.ActiveIdx), 'UniformOutput', false);
        if fig.probe.enabled && fig.observe.starred && numel(obj.Favorites) >= obj.ActiveIdx
            fav = obj.Favorites(obj.ActiveIdx);
            stars = fav.Channels;
            if fig.observe.data == "units"; stars = fav.UnitIds; end
        end
    end
end
obs = "";
if isa(obj.FigureObservation, 'containers.Map') && isKey(obj.FigureObservation, char(fig.id))
    obs = string(obj.FigureObservation(char(fig.id)));
end
key = struct('figure', fig, 'data', data, 'observation', obs, 'downsample', signalRates(fig, sourceRates(obj.Config.Source)), ...
    'signalFilter', signalRates(fig, sourceFilters(obj.Config.Source)), 'generation', obj.FigurePreviewGeneration, ...
    'variables', {vars}, 'stars', stars, 'page', figurePage(obj, fig));
end


function d = signalRates(fig, rates)
%signalRates  The rates (Source.Downsample), or filters (Source.SignalFilter), of the signals FIG's layers read: a field each, in signal order.
read = strings(1, 0);
for p = reshape(fig.panels, 1, [])
    if ~isempty(p.layers); read = [read, reshape([p.layers.source], 1, [])]; end %#ok<AGROW>
end
d = struct();
for s = reshape(string(fieldnames(rates)), 1, [])
    if ismember(s, read); d.(s) = rates.(s); end
end
end
