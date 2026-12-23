function applyFigureEditor(obj, opts)
%applyFigureEditor  Show the selected figure, its selected panel and that panel's selected layer in the editor.
%   The figure's own rows (id, title, observations and their Pages -- one
%   per observation, across datasets, on the probe -- alignment, first-spike latency, appearance, looks), then
%   the panel's (SelectedPanel: type, title, its own event and window or
%   the figure's, its type's options, its unit waveform, its layers) and the layer's
%   (SelectedLayer), and the panel's text note and overlays (the first
%   picked); a trial panel's rows (applyTrial) and a trials layer's
%   measures by name (trialMeasureLabel), and a Trial measure window open
%   on another figure, panel or layer closes (closeTrialMeasureDialog).
%   The line and parameter lists come from the active
%   dataset, and so does the Observe list's order: what the dataset
%   holds first, a type it lacks after the dataset, marked "(not in
%   <dataset>)". syncFigureEditor then shows the rows they use, and the
%   Layout section's place rows in the units picked (showPanelPlace: the
%   panel's rect, Boxes mean, Padding, Snap).
%
%   applyFigureEditor(OBJ, Scope="panel") leaves the figure's own rows as
%   they are and fills the panel's and its layer's alone: another panel or
%   layer of the same figure picked (onPanelSelected, onLayerSelected),
%   while the figure's rows show its values already. It skips the figure's
%   rows, its page size and preview shape (showFigureSize, fitFigureViews)
%   and its alignment rows. Scope "figure" (the default) fills them all:
%   another figure, an edit, a config opened.
%   Either scope clears FigureSelectPending (an Arrange press's light
%   select: selectLightly), since the panel's rows then show the selected
%   panel.
arguments
    obj (1,1) EphysFigGenApp
    opts.Scope (1,1) string {mustBeMember(opts.Scope, ["figure" "panel"])} = "figure"
end
obj.FigureSelectPending = false;   % (the rows show the selected panel now: an Arrange press's light select is done)
E = obj.FigureEditor;
k = obj.SelectedFigure;
if k < 1 || k > numel(obj.Config.Figures)
    obj.SelectedPanel = 0;
    obj.SelectedLayer = 0;
    obj.FigureEditorPanel.Title = "Figure";
    showFigureId(obj);
    closeTrialMeasureDialog(obj);
    closePanelFilterDialog(obj);
    closeProbePickDialog(obj);
    obj.syncFigureEditor();
    return
end
wasApplying = obj.Applying;
obj.Applying = true;
restore = onCleanup(@() setApplying(obj, wasApplying));
fig = obj.Config.Figures(k);
np = numel(fig.panels);
obj.SelectedPanel = min(max(obj.SelectedPanel, 1), np);
[lines, params] = sourceItems(obj);
if opts.Scope == "figure"
    applyFigureRows(obj, E, fig, params);
end
[ref, win, sel] = figureAlignment(obj, fig);   % what the panel's alignment rows show while it has none of its own
if opts.Scope == "figure"
    obj.fillAlignItems(obj.FigureAlignControls);
    obj.applyAlignControls(obj.FigureAlignControls, ref, win, sel);
    obj.fillAlignItems(obj.PanelAlignControls);   % (the active dataset's lines: the same for every panel)
end

% the panel, its alignment, options and layers
j = obj.SelectedPanel;
if j >= 1
    p = fig.panels(j);
    applyPanel(obj, E, fig, p, ref, win, sel, lines, params);
else
    obj.SelectedLayer = 0;
    set(E.layerList, "Items", {}, "ItemsData", []);
    overlayList(E, repmat(EphysAnalysisConfig.defaults("Overlay"), 1, 0), 0);
end
closeTrialMeasureDialog(obj);   % a Trial measure window open on a layer not shown now goes
closePanelFilterDialog(obj);   % ... and a Filter window open on a panel not shown now
closeProbePickDialog(obj);   % ... and a Probe... window open on another figure or layer
obj.syncFigureEditor();
end


function applyFigureRows(obj, E, fig, params)
%applyFigureRows  The figure's own rows: id and title, the observations, across sessions, on the probe, the latency, appearance, looks, the alignment's Defaults boxes.
showFigureId(obj);   % the editor's title too
E.title.Value = char(fig.title);
E.enabled.Value = fig.enabled;
obj.showFigureSize();
obj.fitFigureViews();   % the preview in the shape of this figure's page

% observations
o = fig.observe;
observeItems(obj, E.observe, o.data);
u = o.units;
for c = string(fieldnames(E.obsClasses)).'
    E.obsClasses.(c).Value = ismember(c, u.classes);
end
E.obsIds.Value = listText(u.ids);
E.obsMaxUnits.Value = char(string(u.maxUnits));
E.obsQuality.Value = logical(u.quality.enabled);
rs = u.response;
E.obsResponse.Value = logical(rs.enabled);
E.obsRespTest.Value = char(pickFrom(rs.test, string(E.obsRespTest.ItemsData), "evoked"));
offerItems(E.obsRespDirection, ["any" "excited" "suppressed"], rs.direction);
E.obsRespBaseFrom.Value = rs.baseline(1);
E.obsRespBaseTo.Value = rs.baseline(2);
E.obsRespFrom.Value = rs.window(1);
E.obsRespTo.Value = rs.window(2);
offerItems(E.obsRespParam, ["" params], rs.param);
E.obsRespCorrection.Value = char(pickFrom(rs.correction, string(E.obsRespCorrection.ItemsData), "bh"));
E.obsRespAlpha.Value = min(1, max(eps, rs.alpha));
aurocTo(E, "obsRa", rs.auroc);
E.obsShanks.Value = char(numbersText(u.shanks));
E.obsUnitChannels.Value = char(numbersText(u.channels));
E.obsChannels.Value = char(numbersText(o.channels));
E.obsStarred.Value = logical(o.starred);
E.obsPerGroup.Value = logical(o.perGroup);
E.pages.Value = char(pagesOf(fig));   % (Pages: across datasets or on the probe, else one per observation)

% across sessions (the Sessions section)
ss = fig.sessions;
E.sesDatasets.Value = char(pickFrom(ss.datasets, ["ticked" "list"], "ticked"));
E.sesKeys.Value = char(strjoin(ss.datasetKeys, ", "));
E.sesFacet.Value = char(pickFrom(ss.facet, EphysAnalysisConfig.SessionFacets, "none"));
E.sesSeries.Value = char(pickFrom(ss.series, EphysAnalysisConfig.SessionSeries, "session"));
E.sesColorOrder.Value = char(pickFrom(ss.colorOrder, EphysAnalysisConfig.SessionColorOrders, "palette"));
E.sesShowMembers.Value = logical(ss.showMembers);
E.sesError.Value = char(pickFrom(ss.error, EphysAnalysisConfig.SessionErrors, "sem"));
E.sesMatch.Value = char(pickFrom(ss.match, EphysAnalysisConfig.FigureSessionMatches, "site"));
E.sesMappingFile.Value = char(ss.mappingFile);
E.sesMinSessions.Value = max(1, ss.minSessions);
E.sesTrialGroups.Value = char(pickFrom(ss.trialGroups, EphysAnalysisConfig.SessionTrialGroups, "pool"));

% on the probe (the Probe layout section)
pr = fig.probe;
E.prbLayout.Value = char(pickFrom(pr.layout, string(E.prbLayout.ItemsData), "schematic"));
E.prbOverlap.Value = char(pickFrom(pr.overlap, string(E.prbOverlap.ItemsData), "nudge"));
E.prbLanes.Value = max(1, round(pr.lanes));
E.prbShanks.Value = char(numbersText(pr.shanks));
E.prbChannels.Value = char(numbersText(pr.channels));
E.prbDepth.Value = listText(pr.depthRange);
E.prbMaxTiles.Value = max(1, round(pr.maxTiles));
E.prbPerSite.Value = max(1, round(pr.maxPerSite));
E.prbTileWidth.Value = min(E.prbTileWidth.Limits(2), max(E.prbTileWidth.Limits(1), pr.tileWidth));
E.prbTileHeight.Value = min(E.prbTileHeight.Limits(2), max(E.prbTileHeight.Limits(1), pr.tileHeight));
if isfinite(pr.tileScale) && pr.tileScale > 0; E.prbScale.Value = pr.tileScale; else; E.prbScale.Value = 1; end
E.prbLabels.Value = char(pickFrom(pr.labels, string(E.prbLabels.ItemsData), "short"));
E.prbSharedY.Value = logical(pr.sharedY);
E.prbScaleTile.Value = logical(pr.scaleTile);
E.prbShowSites.Value = logical(pr.showSites);
E.prbLeaders.Value = logical(pr.leaders);

% the first-spike latency and response onset (the First-spike latency section: the figure's, for all its panels)
L = fig.latency;
E.latMethod.Value = char(pickFrom(L.method, EphysAnalysisConfig.LatencyMethods, "first"));
E.latFrom.Value = 1000 * L.minSec;
if isfinite(L.maxSec); E.latTo.Value = 1000 * L.maxSec; else; E.latTo.Value = []; end
E.latBaseline.Value = char(pickFrom(L.baseline, EphysAnalysisConfig.LatencyBaselines, "pre"));
bw = [-0.1 0];   % the baseline window's fields: its bounds, else a start for typing
if numel(L.baselineWindow) == 2 && all(isfinite(L.baselineWindow)); bw = L.baselineWindow; end
E.latBaseFrom.Value = 1000 * bw(1);
E.latBaseTo.Value = 1000 * bw(2);
E.latRate.Value = char(pickFrom(L.baselineRate, EphysAnalysisConfig.LatencyRates, "unit"));
E.latSurprise.Value = max(eps, L.surprise);
E.latMinSpikes.Value = min(E.latMinSpikes.Limits(2), max(2, round(L.minSpikes)));
E.latAlpha.Value = min(1 - eps, max(eps, L.alpha));
E.latCusum.Value = max(eps, 1000 * L.cusumBinSec);
E.latCusumSustain.Value = max(0, 1000 * L.cusumSustainSec);
E.latCusumSD.Value = max(eps, L.cusumThreshold);
E.latCusumDrift.Value = max(0, L.cusumDrift);

% appearance, looks (the Layout section's place rows: showPanelPlace, from syncFigureEditor)
s = fig.style;
E.fontSize.Value = min(E.fontSize.Limits(2), max(E.fontSize.Limits(1), s.FontSize));
E.lineWidth.Value = min(E.lineWidth.Limits(2), max(E.lineWidth.Limits(1), s.LineWidth));
E.siteSize.Value = min(E.siteSize.Limits(2), max(E.siteSize.Limits(1), s.SiteSize));
offerItems(E.colormap, string(E.colormap.Items), pick(s.Colormap, "lines"));
offerItems(E.heatColormap, string(E.heatColormap.Items), pick(s.HeatColormap, "auto"));
E.sortDepth.Value = s.SortDepth;
E.sortShank.Value = s.SortShank;
E.labelDepth.Value = s.LabelDepth;
E.labelShank.Value = s.LabelShank;
E.showStop.Value = s.ShowStop;
E.showArtifactNote.Value = s.ShowArtifactNote;
E.legend.Value = s.Legend;
E.grid.Value = s.Grid;
E.legendLoc.Value = char(pickFrom(s.LegendLocation, string(E.legendLoc.ItemsData), "auto"));
E.legendOrient.Value = char(pickFrom(s.LegendOrientation, string(E.legendOrient.ItemsData), "auto"));
E.legendBox.Value = s.LegendBox;

n = numel(fig.aesthetics);
E.looksText.Text = sprintf("%d remembered look(s); right-click the preview to edit.", n);
E.looksForget.Enable = matlab.lang.OnOffSwitchState(n > 0);

% the figure's alignment: its own, or the Defaults it uses (its rows: applyFigureEditor)
E.defaultRef.Value = isequal(fig.ref, "default");
E.defaultWindow.Value = isequal(fig.window, "default");
E.defaultSelection.Value = isequal(fig.selection, "default");
end


function applyPanel(obj, E, ~, p, ref, win, sel, lines, params)
%applyPanel  The selected panel P's rows: type, title, alignment, options, layers (its place: showPanelPlace).
PT = EphysAnalysisConfig.panelTypes();
if any(PT.Type == p.type); E.panelType.Value = char(p.type); end
E.panelTitle.Value = char(p.title);
E.panelBox.Value = char(pickFrom(p.box, string(E.panelBox.ItemsData), "auto"));
E.panelXLabel.Value = char(p.xLabel);
E.panelYLabel.Value = char(p.yLabel);
E.panelXSide.Value = char(pickFrom(p.xSide, EphysAnalysisConfig.PanelXSides, "bottom"));
E.panelYSide.Value = char(pickFrom(p.ySide, EphysAnalysisConfig.PanelYSides, "left"));
E.panelXShow.Value = char(pickFrom(p.xShow, EphysAnalysisConfig.PanelAxisShows, "all"));
E.panelYShow.Value = char(pickFrom(p.yShow, EphysAnalysisConfig.PanelAxisShows, "all"));
own = [isstruct(p.ref) isstruct(p.window)];
E.panelSame.Value = ~any(own);
E.panelSame.UserData = own;   % which part the panel has of its own (onPanelAlignEdited, gatherFigureEditor)
pref = ref;
pwin = win;
psel = sel;
if own(1); pref = p.ref; end
if own(2); pwin = p.window; end
E.panelSameSel.Value = ~isstruct(p.selection);   % its own trial selection, else the figure's (locked)
if isstruct(p.selection); psel = p.selection; end
obj.applyAlignControls(obj.PanelAlignControls, pref, pwin, psel);

% options: the rows of the panel type's fields
op = p.options;
first = "";
on = [p.layers.enabled];
if any(on); first = p.layers(find(on, 1)).source; end
ch = figureEditorChoices(p.type, first);
if isfield(op, 'group'); E.group.Value = min(E.group.Limits(2), max(1, round(op.group))); end
if isfield(op, 'bins')
    E.binMs.Value = max(E.binMs.Limits(1), 1000 * op.bins.BinSec);
    E.smoothMs.Value = max(0, 1000 * op.bins.SmoothSec);
end
if isfield(op, 'measure'); offerItems(E.measure, ["rate" "count" "probability"], op.measure); end
if isfield(op, 'baseline')
    offerItems(E.baselineMode, ch.BaselineModes, op.baseline.Mode);
    E.baseFrom.Value = op.baseline.Window(1);
    E.baseTo.Value = op.baseline.Window(2);
end
if isfield(op, 'auroc'); aurocPlotTo(E, "au", op.auroc); end
if isfield(op, 'param')   % a tuning curve's parameters
    offerItems(E.param, ["" params], op.param);
    offerItems(E.seriesParam, ["" params], op.seriesParam);
end
if p.type == "rate"; E.rateDisplay.Value = char(pickFrom(op.display, string(E.rateDisplay.ItemsData), "bar")); end
if p.type == "legend"   % where the figure's legend goes: its entries and its place in the panel
    E.legOrient.Value = char(pickFrom(op.orientation, string(E.legOrient.ItemsData), "auto"));
    E.legColumns.Value = min(E.legColumns.Limits(2), max(0, round(op.columns)));
    E.legAlign.Value = char(pickFrom(op.align, string(E.legAlign.Items), "center"));
    E.legVAlign.Value = char(pickFrom(op.valign, string(E.legVAlign.Items), "middle"));
end
if isfield(op, 'layout'); E.waveLayout.Value = char(pickFrom(op.layout, string(E.waveLayout.ItemsData), "grid")); end
if isfield(op, 'rasterSort')
    sorts = ["" "stop" "event" "latency" params];
    if p.type == "eventTrace"; sorts(sorts == "latency") = []; end   % no spikes to take a latency from
    offerItems(E.rasterSort, sorts, op.rasterSort);
    offerItems(E.rasterSortOrder, ["ascending" "descending"], op.rasterSortOrder);
    se = op.rasterSortEvent;   % none: a blank line to pick
    if isempty(se); se = EphysAnalysisConfig.defaults("EventRef"); se.line = ""; end
    offerItems(E.sortLine, ["" lines], se.line);
    offerItems(E.sortEdge, ["onset" "offset"], se.edge);
    closeSequenceDialog(obj, E.sortSeqText);
    AlignControls.setSequenceHolder(E.sortSeqText, struct('sequence', se.sequence, 'alignStep', se.alignStep));
    E.rasterByGroup.Value = op.rasterByGroup;
end
if isfield(op, 'yTicks'); E.yTicks.Value = logical(op.yTicks); end
if isfield(op, 'tickColor'); offerItems(E.tickColor, string(E.tickColor.Items), string(op.tickColor)); end
if isfield(op, 'tickWidth'); E.tickWidth.Value = min(E.tickWidth.Limits(2), max(E.tickWidth.Limits(1), op.tickWidth)); end
if isfield(op, 'backColor'); offerItems(E.backColor, string(E.backColor.Items), string(op.backColor)); end
if isfield(op, 'firstSpike'); E.firstSpike.Text = latencySummary(op.firstSpike, "firstSpike"); end   % its look: latencyDialog
if isfield(op, 'latencyBox'); E.latencyBox.Text = latencySummary(op.latencyBox, "latencyBox"); end
if isfield(op, 'onsetLine'); E.onsetLine.Value = char(pickFrom(op.onsetLine, EphysAnalysisConfig.OnsetLines, "off")); end
if isfield(op, 'trialCount'); E.trialCount.Value = char(pickFrom(op.trialCount, string(E.trialCount.ItemsData), "off")); end
if isfield(op, 'maskAfterStop'); E.maskAfterStop.Value = op.maskAfterStop; end
if isfield(op, 'smoothLine')
    E.smoothLine.Value = op.smoothLine.enabled;
    E.smoothLineMs.Value = max(0, 1000 * op.smoothLine.smoothSec);
    E.smoothLineLegend.Value = ~isfield(op.smoothLine, 'legend') || logical(op.smoothLine.legend);
end
if isfield(op, 'histStyle')
    offerItems(E.histStyle, ["bar" "line"], op.histStyle);
    E.fill.Value = op.fill;
    if isnan(op.fillAlpha); E.fillAlpha.Value = []; else; E.fillAlpha.Value = min(1, max(0, op.fillAlpha)); end
    E.normalize.Value = char(pickFrom(op.normalize, string(E.normalize.ItemsData), "none"));
end
if p.type == "psth"; E.psthDisplay.Value = char(pickFrom(op.display, string(E.psthDisplay.ItemsData), "trace")); end
if isfield(op, 'colormap'); offerItems(E.panelColormap, string(E.panelColormap.Items), pick(op.colormap, "auto")); end
if isfield(op, 'stack')   % the type's stack values (stackModes)
    stackChoices(E.stack, p.type, op.stack);
    if isfinite(op.stackSpacing) && op.stackSpacing > 0; E.stackSpacing.Value = op.stackSpacing; else; E.stackSpacing.Value = 1.1; end
end
if isfield(op, 'filter')   % a signal panel's filter (the Filter row: its UserData)
    showPanelFilter(E, op.filter);
else
    showPanelFilter(E, SignalFilter.defaults());
end
if p.type == "continuous"
    E.statistic.Value = char(pickFrom(op.statistic, string(E.statistic.ItemsData), "mean"));
    E.transform.Value = char(pickFrom(op.transform, string(E.transform.ItemsData), "none"));
    E.contTrials.Value = char(pickFrom(op.trials, string(E.contTrials.ItemsData), "off"));
    E.maxTrials.Value = max(1, op.maxTrials);
end
if isfield(op, 'errorType')   % the panel's own error (a PSTH's or continuous signal's band, a rate's or tuning curve's bars)
    errorTypeItems(E.errorType, p.type);
    E.errorType.Value = char(pickFrom(op.errorType, string(E.errorType.ItemsData), "sem"));
end
if isfield(op, 'errorResamples')
    E.errResamples.Value = min(E.errResamples.Limits(2), max(E.errResamples.Limits(1), round(op.errorResamples)));
end
if isfield(op, 'band')   % its bands' look
    b = op.band;
    offerItems(E.errFace, string(E.errFace.Items), pick(b.faceColor, "auto"));
    if isnan(b.faceAlpha); E.errAlpha.Value = []; else; E.errAlpha.Value = min(1, max(0, b.faceAlpha)); end
    offerItems(E.errEdge, string(E.errEdge.Items), pick(b.edgeColor, "none"));
    E.errEdgeStyle.Value = char(pickFrom(b.edgeStyle, string(E.errEdgeStyle.ItemsData), "-"));
    E.errEdgeWidth.Value = min(E.errEdgeWidth.Limits(2), max(E.errEdgeWidth.Limits(1), b.edgeWidth));
end
if isfield(op, 'rows'); E.heatRows.Value = char(pickFrom(op.rows, string(E.heatRows.ItemsData), "items")); end
if isfield(op, 'order'); offerItems(E.order, ["probe" "peak" "modulation"], op.order); end
if isfield(op, 'value'); offerItems(E.value, ["rate" "nSpikes" "nUnits"], op.value); end
if isfield(op, 'unitLabels'); E.unitLabels.Value = logical(op.unitLabels); end
if isfield(op, 'waveColor'); E.waveColor.Value = logical(op.waveColor); end
if isfield(op, 'metric')
    offerItems(E.metric, ["mean" "peak"], op.metric);
    E.correlation.Value = char(pickFrom(op.correlation, string(E.correlation.ItemsData), "pearson"));
    E.fisherZ.Value = logical(op.fisherZ);
    E.detrend.Value = logical(op.detrend);
end
if isfield(op, 'yLim'); E.yLim.Value = listText(op.yLim); end
if isfield(op, 'yLimMode'); E.yLimMode.Value = char(pickFrom(op.yLimMode, EphysAnalysisConfig.YLimModes, "auto")); end
if isfield(op, 'cLim'); E.cLim.Value = listText(op.cLim); end
if isfield(op, 'colorbar'); E.colorbarLoc.Value = char(pickFrom(op.colorbar, string(E.colorbarLoc.ItemsData), "auto")); end
if isfield(op, 'waveform')
    wv = op.waveform;
    fallback = ch.WaveModes(1);
    if p.type == "waveforms"; fallback = "both"; end
    setChoices(E.waveMode, ch.WaveLabels, ch.WaveModes, pickFrom(wv.mode, ch.WaveModes, fallback));
    E.waveBand.Value = char(pickFrom(wv.band, EphysAnalysisConfig.WaveformBands, "off"));
    E.waveSpikes.Value = min(E.waveSpikes.Limits(2), max(E.waveSpikes.Limits(1), round(wv.maxSpikes)));
    span = [-Inf Inf];   % the time span: a blank field is the cut's edge
    if numel(wv.timeMs) == 2; span = wv.timeMs; end
    if ~isfinite(span(2)); E.waveTo.Value = []; else; E.waveTo.Value = span(2); end
    if ~isfinite(span(1)); E.waveFrom.Value = []; else; E.waveFrom.Value = span(1); end
    setChoices(E.waveAmp, ch.WaveAmpLabels, ch.WaveAmps, pickFrom(wv.ampScale, ch.WaveAmps, "unit"));
    lim = [-100 100];   % the fixed range's fields: its limits, else a start for typing
    if numel(wv.ampLim) == 2; lim = wv.ampLim; end
    E.waveAmpLo.Value = lim(1);
    E.waveAmpHi.Value = lim(2);
    E.waveWidth.Value = min(E.waveWidth.Limits(2), max(E.waveWidth.Limits(1), wv.width));
    E.waveHeight.Value = min(E.waveHeight.Limits(2), max(E.waveHeight.Limits(1), wv.height));
    E.waveLocation.Value = char(pickFrom(wv.location, string(E.waveLocation.ItemsData), "northeast"));
    E.waveBox.Value = wv.box;
    E.wavePP.Value = wv.showPP;
    E.waveCount.Value = wv.showCount;
    E.waveSites.Value = wv.showSites;
    E.waveNames.Value = wv.showNames;
end
if isfield(op, 'taperMode')   % a spectral panel's Chronux rows
    applySpectral(E, op);
end
if p.type == "eventTrace"
    applyEventTrace(E, op);
end
if p.type == "strf"
    applyStrf(E, op);
end
if ismember(p.type, EphysAnalysisConfig.TrialPanelTypes)
    applyTrial(E, op, p.type, params);
end

% its text note and overlays
applyNote(E, p.note);
overlayList(E, p.overlays, 1);
if ~isempty(p.overlays); overlayShow(E, p.overlays(1)); end

% layers: the list, the sources Add offers, the layer picked
nl = numel(p.layers);
obj.SelectedLayer = min(max(obj.SelectedLayer, 1), nl);
if nl == 0
    set(E.layerList, "Items", {}, "ItemsData", []);
else
    labels = strings(1, nl);
    for i = 1:nl; labels(i) = layerLabel(p.layers(i), p.type); end
    set(E.layerList, "Items", cellstr(labels), "ItemsData", 1:nl, "Value", obj.SelectedLayer);
end
add = obj.FigureAddSource;
if ~ismember(add, ch.Sources) && ~isempty(ch.Sources); add = ch.Sources(1); end
if isempty(ch.Sources)
    setChoices(E.addSource, "(none)", "", "");
else
    setChoices(E.addSource, ch.SourceLabels, ch.Sources, add);
end
if obj.SelectedLayer >= 1
    applyLayer(obj, E, p.layers(obj.SelectedLayer), p.type, lines, params);
end
end


function applyNote(E, nt)
%applyNote  The panel's text note NT (defaults("Note")) in the Annotations' Text note rows.
E.annText.Value = cellstr(splitlines(nt.text));
E.annPlace.Value = char(pickFrom(nt.placement, string(E.annPlace.ItemsData), "below"));
E.annX.Value = min(E.annX.Limits(2), max(E.annX.Limits(1), nt.x));
E.annY.Value = min(E.annY.Limits(2), max(E.annY.Limits(1), nt.y));
E.annAlign.Value = char(pickFrom(nt.align, string(E.annAlign.ItemsData), "left"));
E.annVAlign.Value = char(pickFrom(nt.valign, string(E.annVAlign.ItemsData), "middle"));
E.annRotation.Value = min(E.annRotation.Limits(2), max(E.annRotation.Limits(1), nt.rotation));
offerItems(E.annFont, string(E.annFont.Items), pick(nt.fontName, "auto"));
if isfinite(nt.fontSize)
    E.annSize.Value = min(E.annSize.Limits(2), max(E.annSize.Limits(1), nt.fontSize));
else
    E.annSize.Value = [];
end
E.annBold.Value = nt.bold;
E.annItalic.Value = nt.italic;
E.annBox.Value = nt.box;
offerItems(E.annColor, string(E.annColor.Items), pick(nt.color, "auto"));
offerItems(E.annBackground, string(E.annBackground.Items), pick(nt.background, "none"));
E.annInterp.Value = char(pickFrom(nt.interpreter, string(E.annInterp.ItemsData), "none"));
end


function applyEventTrace(E, op)
%applyEventTrace  An event-trace panel's rows.
E.etDisplay.Value = char(pickFrom(op.display, string(E.etDisplay.ItemsData), "bars"));
E.etTrials.Value = char(pickFrom(op.trials, string(E.etTrials.ItemsData), "overlay"));
E.etGroupBands.Value = logical(op.groupBands);
E.etColorBy.Value = char(pickFrom(op.colorBy, string(E.etColorBy.ItemsData), "layer"));
E.etHeight.Value = min(E.etHeight.Limits(2), max(E.etHeight.Limits(1), op.height));
if isfinite(op.alpha); E.etAlpha.Value = min(1, max(0, op.alpha)); else; E.etAlpha.Value = []; end
offerItems(E.etEdge, string(E.etEdge.Items), pick(op.edgeColor, "none"));
E.etEdgeWidth.Value = min(E.etEdgeWidth.Limits(2), max(E.etEdgeWidth.Limits(1), op.edgeWidth));
E.etMinWidth.Value = min(E.etMinWidth.Limits(2), max(E.etMinWidth.Limits(1), op.minWidth));
E.etLineStyle.Value = char(pickFrom(op.lineStyle, string(E.etLineStyle.ItemsData), "-"));
E.etLineWidth.Value = min(E.etLineWidth.Limits(2), max(E.etLineWidth.Limits(1), op.lineWidth));
E.etBaseline.Value = logical(op.showBaseline);
offerItems(E.etBaseColor, string(E.etBaseColor.Items), pick(op.baselineColor, "auto"));
E.etBaseStyle.Value = char(pickFrom(op.baselineStyle, string(E.etBaseStyle.ItemsData), ":"));
E.etBaseWidth.Value = min(E.etBaseWidth.Limits(2), max(E.etBaseWidth.Limits(1), op.baselineWidth));
E.etRowSpacing.Value = max(eps, op.rowSpacing);
end


function applyStrf(E, op)
%applyStrf  An STRF panel's rows: its stimulus (options.stim), its analysis (ms in the fields, s in the options), what it draws.
st = op.stim;
E.strfSource.Value = char(pickFrom(st.source, string(E.strfSource.ItemsData), "log"));
E.strfFile.Value = char(st.file);
E.strfItem.Value = char(st.item);
E.strfParam.Value = char(st.parameter);
if isfinite(st.tolerance) && st.tolerance > 0; E.strfTolerance.Value = st.tolerance; end
E.strfSplit.Value = char(pickFrom(op.split, string(E.strfSplit.ItemsData), "groups"));
if isfinite(op.rate) && op.rate > 0; E.strfRate.Value = op.rate; end
if isfinite(op.maxLag) && op.maxLag > 0; E.strfMaxLag.Value = 1000 * op.maxLag; end
if isnan(op.skip); E.strfSkip.Value = ''; else; E.strfSkip.Value = sprintf('%.15g', 1000 * op.skip); end
if op.sigAlpha > 0 && op.sigAlpha < 1; E.strfAlpha.Value = op.sigAlpha; end
E.strfPad.Value = min(E.strfPad.Limits(2), max(1, round(op.rtfPad)));
if numel(op.crhBins) == 2 && all(op.crhBins > 0)
    E.strfCrhFm.Value = op.crhBins(1);
    E.strfCrhOmega.Value = op.crhBins(2);
end
E.strfCrhLag.Value = max(0, 1000 * op.crhLag);
E.strfView.Value = char(pickFrom(op.view, string(E.strfView.ItemsData), "strf"));
E.strfCrhScale.Value = char(pickFrom(op.crhScale, string(E.strfCrhScale.ItemsData), "count"));
E.strfShowSig.Value = logical(op.showSig);
E.strfContour.Value = logical(op.contour);
E.strfStats.Value = logical(op.stats);
end


function applySpectral(E, op)
%applySpectral  A spectrum, spectrogram, coherence or phase coherence (itpc) panel's multitaper rows (the fields its type has).
E.spTaperMode.Value = char(pickFrom(op.taperMode, string(E.spTaperMode.ItemsData), "TWK"));
E.spTW.Value = max(eps, op.TW);
E.spK.Value = max(1, round(op.K));
E.spW.Value = max(eps, op.W);
E.spP.Value = max(0, round(op.p));
E.spPad.Value = min(E.spPad.Limits(2), max(E.spPad.Limits(1), round(op.pad)));
E.spFmin.Value = max(0, op.fpass(1));
E.spFmax.Value = max(eps, op.fpass(2));
E.spDetrend.Value = char(pickFrom(op.detrend, string(E.spDetrend.ItemsData), "constant"));
if isfield(op, 'timeBase')
    E.spTimeBase.Value = char(pickFrom(op.timeBase, string(E.spTimeBase.ItemsData), "aligned"));
    E.spRangeFrom.Value = max(0, op.range(1));
    E.spRangeTo.Value = max(0, op.range(2));
    E.spSegment.Value = max(eps, op.segmentSec);
end
if isfield(op, 'err')
    offerItems(E.spErr, ["none" "theoretical" "jackknife"], op.err);
    E.spErrP.Value = min(1 - eps, max(eps, op.errP));
end
if isfield(op, 'scale'); E.spScale.Value = char(pickFrom(op.scale, string(E.spScale.ItemsData), "db")); end
if isfield(op, 'freqScale'); E.spFreqScale.Value = char(pickFrom(op.freqScale, ["linear" "log"], "linear")); end
if isfield(op, 'spikeFs'); E.spSpikeFs.Value = max(eps, op.spikeFs); end
if isfield(op, 'movingwin')
    E.spWin.Value = max(eps, op.movingwin(1));
    E.spStep.Value = max(eps, op.movingwin(2));
end
if isfield(op, 'overTime'); E.spOverTime.Value = logical(op.overTime); end
if isfield(op, 'showPhase'); E.spShowPhase.Value = logical(op.showPhase); end
end


function applyLayer(obj, E, L, type, lines, ~)
%applyLayer  The rows of layer L of a panel of TYPE.
ch = figureEditorChoices(type, L.source);
srcs = ch.Sources;
labels = ch.SourceLabels;
if ~ismember(L.source, srcs); srcs(end+1) = L.source; labels(end+1) = L.source; end   % kept, for Validate to report
setChoices(E.layerSource, labels, srcs, L.source);
E.layerName.Value = char(L.name);
E.layerEnabled.Value = L.enabled;
E.layerBinding.Value = char(pickFrom(L.binding, ["observation" "fixed"], "fixed"));
u = L.units;
for c = string(fieldnames(E.layerClasses)).'
    E.layerClasses.(c).Value = ismember(c, u.classes);
end
E.layerIds.Value = listText(u.ids);
E.layerQuality.Value = logical(u.quality.enabled);
E.layerResponse.Value = logical(u.response.enabled);
E.layerMaxUnits.Value = char(string(u.maxUnits));
E.layerShanks.Value = char(numbersText(u.shanks));
E.layerUnitChannels.Value = char(numbersText(u.channels));
E.layerChannels.Value = char(numbersText(L.channels));
setChoices(E.layerAggregate, ch.AggregateLabels, ch.Aggregates, pickFrom(L.aggregate, ch.Aggregates, "each"));
ev = L.event;
offerItems(E.evLine, lines, ev.line);
offerItems(E.evEdge, ["onset" "offset"], ev.edge);
closeSequenceDialog(obj, E.evSeqText);
AlignControls.setSequenceHolder(E.evSeqText, struct('sequence', ev.sequence, 'alignStep', ev.alignStep));
drawAsChoices(E.evDrawAs, type, pickFrom(L.eventsAs, ["marks" "train" "span"], "marks"));
E.evMarker.Value = char(pickFrom(ev.marker, string(E.evMarker.ItemsData), "diamond"));
E.evSize.Value = min(E.evSize.Limits(2), max(E.evSize.Limits(1), ev.size));
offerItems(E.evColor, string(E.evColor.Items), pick(ev.color, "auto"));
E.evSpanStyle.Value = char(pickFrom(ev.spanStyle, string(E.evSpanStyle.ItemsData), "-"));
E.evSpanWidth.Value = min(E.evSpanWidth.Limits(2), max(E.evSpanWidth.Limits(1), ev.spanWidth));
E.evSpanAlpha.Value = min(1, max(0, ev.spanAlpha));
offerItems(E.layerColor, string(E.layerColor.Items), pick(L.color, "auto"));
E.layerLineStyle.Value = char(pickFrom(pick(L.lineStyle, "auto"), string(E.layerLineStyle.ItemsData), "auto"));
% a trials layer's measures, by name (the Trial measure window edits them: trialMeasureDialog)
for f = ["measure" "xMeasure"]
    ctl = E.trMeasure;
    if f == "xMeasure"; ctl = E.trXMeasure; end
    try
        txt = trialMeasureLabel(L.(f));
    catch ME
        txt = "(" + string(ME.message) + ")";
    end
    set(ctl, "Text", txt, "Tooltip", txt);
end
end


function applyTrial(E, op, type, params)
%applyTrial  A trial distribution's, histogram's or scatter's rows (its options OP of TYPE; PARAMS the dataset's trial parameters).
%   Its error and y limits are shown with every type's (applyPanel). Show
%   tests offers a distribution brackets, the others the corner p and
%   off (syncFigureEditor's trialEnable keeps the same lists).
groupings = EphysAnalysisConfig.TrialGroupings;
if isfield(op, 'categories')
    E.trCategories.Value = char(pickFrom(op.categories, groupings, "groups"));
    offerItems(E.trCategoryParam, ["" params], op.categoryParam);
    E.trCategoryBins.Value = listText(op.categoryBins);
end
E.trSeries.Value = char(pickFrom(op.series, groupings, "layer"));
offerItems(E.trSeriesParam, ["" params], op.seriesParam);
E.trSeriesBins.Value = listText(op.seriesBins);
E.trSummary.Value = char(pickFrom(op.summary, ["mean" "median"], "mean"));
E.trTest.Value = char(pickFrom(op.test, EphysAnalysisConfig.TrialTests, "auto"));
E.trPairs.Value = char(pickFrom(op.testPairs, ["all" "first"], "all"));
E.trAdjust.Value = char(pickFrom(op.adjust, string(E.trAdjust.ItemsData), "holm"));
if isfinite(op.testAlpha) && op.testAlpha > 0 && op.testAlpha < 1; E.trAlpha.Value = op.testAlpha; else; E.trAlpha.Value = 0.05; end
shows = ["text" "off"];
labels = ["the p in a corner" "off (the caption only)"];
if type == "trialDist"
    shows = ["brackets" shows];
    labels = ["brackets, stars and the p" labels];
end
setChoices(E.trTestShow, labels, shows, pickFrom(op.testShow, shows, shows(1)));
clip = @(c, x) min(c.Limits(2), max(c.Limits(1), x));
switch type
    case "trialDist"
        E.trBracketPairs.Value = char(pickFrom(op.bracketPairs, ["significant" "all"], "significant"));
        E.trDisplay.Value = char(pickFrom(op.display, string(E.trDisplay.ItemsData), "swarm"));
        E.trOrdinalX.Value = logical(op.ordinalX);
        E.trMarker.Value = clip(E.trMarker, op.markerSize);
        E.trJitter.Value = clip(E.trJitter, op.jitter);
        E.trShowSummary.Value = logical(op.showSummary);
        E.trShowN.Value = op.showN == "ticks";
        E.trYScale.Value = char(pickFrom(op.yScale, ["linear" "log"], "linear"));
        E.trXScale.Value = 'linear';   % (a distribution's x is its categories: grayed out)
    case "trialHist"
        E.trHistDisplay.Value = char(pickFrom(op.display, string(E.trHistDisplay.ItemsData), "bars"));
        E.trNormalization.Value = char(pickFrom(op.normalization, string(E.trNormalization.ItemsData), "count"));
        E.trBins.Value = char(pickFrom(op.binMode, string(E.trBins.ItemsData), "auto"));
        E.trBinCount.Value = clip(E.trBinCount, round(op.binCount));
        if isfinite(op.binWidth) && op.binWidth > 0; E.trBinWidth.Value = op.binWidth; end
        E.trOpacity.Value = clip(E.trOpacity, op.alpha);
        E.trShowSummary.Value = logical(op.showSummary);
        E.trXScale.Value = char(pickFrom(op.xScale, ["linear" "log"], "linear"));
        E.trYScale.Value = 'linear';   % (a histogram's y is its counts: grayed out)
        E.trXLim.Value = listText(op.xLim);
    case "trialScatter"
        E.trFit.Value = char(pickFrom(op.fit, EphysAnalysisConfig.TrialFits, "none"));
        E.trFitBand.Value = logical(op.fitBand);
        E.trFitWindow.Value = clip(E.trFitWindow, round(op.fitWindow));
        E.trCorr.Value = char(pickFrom(op.corr, ["pearson" "spearman" "none"], "pearson"));
        E.trMarginals.Value = logical(op.marginals);
        E.trMarginalSize.Value = clip(E.trMarginalSize, op.marginalSize);
        E.trMarker.Value = clip(E.trMarker, op.markerSize);
        E.trOpacity.Value = clip(E.trOpacity, op.alpha);
        E.trXScale.Value = char(pickFrom(op.xScale, ["linear" "log"], "linear"));
        E.trYScale.Value = char(pickFrom(op.yScale, ["linear" "log"], "linear"));
        E.trXLim.Value = listText(op.xLim);
end
end


function [ref, win, sel] = figureAlignment(obj, fig)
%figureAlignment  The figure's event reference, window and selection: its own, else the Defaults.
D = obj.Config.Defaults;
ref = D.EventRef; win = D.Window; sel = D.Selection;
if isstruct(fig.ref); ref = fig.ref; end
if isstruct(fig.window); win = fig.window; end
if isstruct(fig.selection); sel = fig.selection; end
end


function observeItems(obj, dd, data)
%observeItems  The Observe drop-down DD: the data types (ObserveData), what the active dataset holds first, DATA picked.
%   Sorted units, Detected spikes (per channel), each signal (LFP, MUA,
%   SPIKE, AUX, CSD) and The dataset, in that order; a type the active dataset
%   lacks (its loaded source: observeHeld) goes after
%   The dataset, marked "(not in <dataset>)", and can still be picked.
%   Without an active dataset every type is listed plain. A DATA that is
%   none of them (validate says so) is listed as it is.
types = EphysAnalysisConfig.ObserveData;
names = types;
names(types == "units") = "Sorted units";
names(types == "detected") = "Detected spikes (per channel)";
names(types == "dataset") = "The dataset";
has = true(size(types));
src = [];
if ~isempty(obj.Runner) && obj.ActiveIdx >= 1
    try
        src = obj.Runner.source(obj.ActiveIdx);   % loaded when it became active (selectDataset)
    catch
    end
end
if isstruct(src)
    has = observeHeld(src);
    names(~has) = names(~has) + " (not in " + src.name + ")";
end
ord = [find(has) find(~has)];
items = names(ord);
data0 = types(ord);
if ~ismember(data, data0)
    items(end+1) = data;
    data0(end+1) = data;
end
if ~isequal(string(dd.Items), items) || ~isequal(string(dd.ItemsData), data0)   % (set only when they change)
    dd.ItemsData = [];   % the old values need not be among the new items
    set(dd, "Items", items, "ItemsData", data0);
end
dd.Value = data;
end


function [lines, params] = sourceItems(obj)
%sourceItems  The active dataset's lines ("Trial", its digital and trial lines) and trial parameters.
lines = "Trial";
params = string.empty(1, 0);
if isempty(obj.Runner) || obj.ActiveIdx < 1; return; end
try
    src = obj.Runner.source(obj.ActiveIdx);
    params = src.paramNames;
    lines = [lines string(fieldnames(src.events)).'];
    if src.hasTrials && height(src.trials) > 0; lines = [lines string(fieldnames(src.trials.TrialEvents)).']; end
catch
end
lines = unique(lines, 'stable');
end


function aurocTo(E, pre, a)
%aurocTo  Show the response test's auROC settings A in the editor's fields PRE* (buildFiguresTab's aurocRows).
E.(pre + "Method").Value = char(pickFrom(a.method, string(E.(pre + "Method").ItemsData), "psth"));
offerItems(E.(pre + "Windows"), ["tiled" "sliding"], a.windows);
E.(pre + "WinMs").Value = max(1e-6, 1000 * a.windowSec);
E.(pre + "StepMs").Value = max(1e-6, 1000 * a.stepSec);
E.(pre + "BinMs").Value = max(1e-6, 1000 * a.binSec);
E.(pre + "Cutoff").Value = char(pickFrom(a.cutoff, string(E.(pre + "Cutoff").ItemsData), "ci"));
E.(pre + "Threshold").Value = min(0.499, max(0, a.threshold));
offerItems(E.(pre + "Test"), ["bootstrap" "ranksum" "shuffle"], a.test);
E.(pre + "Resamples").Value = max(1, round(a.nResamples));
end


function aurocPlotTo(E, pre, a)
%aurocPlotTo  Show a PSTH's or heat map's auROC settings A (defaults("Auroc")) in the editor's fields PRE* (aurocRows, ISPLOT).
E.(pre + "Method").Value = char(pickFrom(a.method, string(E.(pre + "Method").ItemsData), "psth"));
offerItems(E.(pre + "Windows"), ["tiled" "sliding"], a.windows);
E.(pre + "WinMs").Value = max(1e-6, 1000 * a.windowSec);
E.(pre + "StepMs").Value = max(1e-6, 1000 * a.stepSec);
m = a.modulationWindow;
if numel(m) == 2
    E.(pre + "ModFrom").Value = m(1);
    E.(pre + "ModTo").Value = m(2);
end
E.(pre + "Cutoff").Value = char(pickFrom(a.cutoff, string(E.(pre + "Cutoff").ItemsData), "ci"));
E.(pre + "Threshold").Value = min(0.499, max(0, a.threshold));
offerItems(E.(pre + "Test"), ["bootstrap" "ranksum" "shuffle"], a.test);
E.(pre + "Resamples").Value = max(1, round(a.nResamples));
E.(pre + "Correction").Value = char(pickFrom(a.correction, string(E.(pre + "Correction").ItemsData), "bh"));
E.(pre + "Alpha").Value = min(1, max(eps, a.alpha));
E.(pre + "Marks").Value = logical(a.marks);
E.(pre + "ModOnly").Value = logical(a.modulatedOnly);
end


function setChoices(dd, labels, data, v)
%setChoices  Give drop-down DD these labels and values, and show V.
%   The lists are set only when they change (a switch of figure keeps most).
if ~isequal(string(dd.Items), reshape(string(labels), 1, [])) || ~isequal(string(dd.ItemsData), reshape(string(data), 1, []))
    dd.ItemsData = [];
    dd.Items = labels;
    dd.ItemsData = data;
end
dd.Value = v;
end


function v = pick(v, default)
if v == ""; v = default; end
end


function p = pagesOf(fig)
%pagesOf  The Pages choice a figure shows: "sessions" (across datasets) or "probe" (on the probe) when its block is on, else "each".
%   A config with both blocks on (a file written by hand) shows across datasets; gathering then turns the probe off.
p = "each";
if fig.sessions.enabled
    p = "sessions";
elseif fig.probe.enabled
    p = "probe";
end
end


function v = pickFrom(v, allowed, default)
if ~ismember(v, allowed); v = default; end
end


function t = listText(v)
%listText  A list of numbers (or text, as it is) as a field shows it, '' for []: each number with the digits it takes to read back exactly.
%   gatherFigureEditor reads every field on every edit: a number shown
%   rounded (string(v) keeps about 4 decimals) would be stored rounded.
if isempty(v)
    t = '';
    return
end
if ~isnumeric(v)
    t = char(strjoin(string(v), " "));
    return
end
v = reshape(double(v), 1, []);
s = compose("%.15g", v);   % 0.1 as "0.1"
for d = 16:17   % more digits only where 15 do not give the number back
    short = str2double(s) ~= v;
    if any(short); s(short) = compose("%." + d + "g", v(short)); end
end
t = char(strjoin(s, " "));
end


function setApplying(obj, tf)
if isvalid(obj); obj.Applying = tf; end
end
