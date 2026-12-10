function [X, lay] = figureChronuxLayer(src, L, lay, ctx)
%figureChronuxLayer  One layer of a spectral figure panel read for the Chronux analyses: a signal's columns or spike trains.
%   [X, LAY] = figureChronuxLayer(SRC, L, LAY, CTX) resolves the layer L
%   (figureFor's spec) of a spectrum, spectrogram or coherence panel for
%   CTX.observation (figureLayerItems) and reads it, filling LAY
%   (figurePanelLayers' entry: meta, name "" = automatic, skip):
%     LFP / MUA / SPIKE / AUX / CSD   selectChannels (the extract as cached), the
%         layer's columns copied (at its downsample rate when it has one
%         below the rate on file: figureFor's, Source.Downsample;
%         selectChannels' Rate, anti-aliased, each column kept once
%         made, X.D.fs and X.nRows then the lower rate's; then through its
%         filters, figureFor's L.filters: Source.SignalFilter's and the
%         panel's options.filter, the whole recording filtered at the rate
%         read, selectChannels' Filter, X.filters that chain; a filter
%         that cannot run at the rate skips the layer with the reason): X.kind "signal", X.D (chronuxBlockOf: the
%         whole recording of those columns, D.channels = 1:n), X.cols (the
%         extract's columns), X.nRows, X.names ("LFP ch 12": the recording
%         channel, else the column's label), X.keys (what each item is,
%         "LFP:12" by column: an item of two layers is the same signal
%         when its key is). With L.aggregate "magnitude" the columns are one
%         item, their vector magnitude: each column less its running mean
%         over MagnitudeStaticSec (2 s, centered: the static part, e.g. an
%         accelerometer axis's offset and gravity, as VeDBA takes it), then
%         sqrt of the sum of squares at every sample; X.D has that one
%         column, X.names(1) and the automatic layer name "magnitude of 3
%         AUX channels", X.keys(1) "AUX:|1 2 3|" (not for the CSD: its points are no
%         vector's axes, and the layer is skipped with the reason)
%     units / detected   selectUnits(src, units, Ref=CTX.ref,
%         Selection=CTX.selection): X.kind "spikes", X.SP (chronuxTrainsOf,
%         SP.index = 1:n), X.unitIds, X.names (shortUnitLabels), X.lastSpike
%   Data the dataset lacks skips the layer with the reason (figureLayerError;
%   X.kind "" then); EphysAnalysisRunner:Canceled passes through.
%
%   See also computeSpectrumPanel, computeSpectrogramPanel, computeCoherencePanel,
%   figureLayerItems, chronuxBlockOf, chronuxTrainsOf.
X = struct('kind', "", 'D', [], 'SP', [], 'cols', zeros(1, 0), 'unitIds', zeros(1, 0), 'nRows', NaN, ...
    'names', strings(1, 0), 'keys', strings(1, 0), 'lastSpike', NaN, 'source', L.source, ...
    'filters', repmat(SignalFilter.defaults(), 1, 0));
ctx.checkpoint();
if ismember(L.source, EphysAnalysisConfig.SignalSources)
    try
        [Y, fs, metaAll] = selectChannels(src, L.source, Channels=[]);   % every column, the cached signal itself
    catch ME
        lay.skip = figureLayerError(ME);
        return
    end
    it = figureLayerItems(L, ctx.observation, ctx.observe, metaAll);
    if it.skip ~= ""; lay.skip = it.skip; return; end
    nCh = height(metaAll);
    cols = reshape(double(it.columns), 1, []);
    if isempty(cols); cols = 1:nCh; end
    if any(cols < 1 | cols > nCh | cols ~= round(cols))
        lay.skip = sprintf("the %s extract has %d channel(s); the layer asks for %s", L.source, nCh, mat2str(cols));
        return
    end
    metaC = metaAll(cols, :);
    rate = figureLayerRate(L);
    F = figureLayerFilters(L);
    at = cols;   % the layer's columns in Y
    if (~isempty(rate) && rate < fs) || ~isempty(F)   % those columns at the lower rate, anti-aliased, then filtered (each kept once made)
        ctx.checkpoint();
        try
            [Y, fs] = selectChannels(src, L.source, Channels=cols, Rate=rate, Filter=F);
        catch ME
            lay.skip = figureLayerError(ME);
            return
        end
        at = 1:numel(cols);
    end
    names = strings(1, numel(cols));
    for i = 1:numel(cols)
        rc = NaN;
        if ismember("recordingChannel", string(metaC.Properties.VariableNames)); rc = metaC.recordingChannel(i); end
        if isfinite(rc)
            names(i) = L.source + " ch " + rc;
        else
            names(i) = L.source + " " + string(metaC.label(i));
        end
    end
    X.kind = "signal";
    X.filters = F;
    X.cols = cols;
    X.nRows = size(Y, 1);
    lay.meta = metaC;
    if L.aggregate == "magnitude" && L.source == "CSD"   % (validate refuses it too)
        lay.skip = "the magnitude aggregate (an accelerometer's axes as one) has no meaning for the CSD's points: draw them each";
        return
    end
    if L.aggregate == "magnitude"
        name = "magnitude of " + numel(cols) + " " + L.source + " channel";
        if ~isscalar(cols); name = name + "s"; end
        ctx.checkpoint();
        X.D = chronuxBlockOf(magnitudeOf(Y, at, fs), fs, metaC(1, :), L.source, name);
        X.names = name;
        X.keys = L.source + ":|" + strjoin(string(cols), " ") + "|";
        if lay.name == ""; lay.name = name; end
        return
    end
    X.D = chronuxBlockOf(Y(:, at), fs, metaC, L.source, names);
    X.names = names;
    X.keys = L.source + ":" + string(cols);
    if lay.name == ""
        if isscalar(cols)
            lay.name = names(1);
        else
            lay.name = L.source + " (" + numel(cols) + " " + itemWord(L.source) + ")";
        end
    end
    return
end
it = figureLayerItems(L, ctx.observation, ctx.observe, []);
if it.skip ~= ""; lay.skip = it.skip; return; end
try
    [st, meta] = selectUnits(src, it.units, Ref=ctx.ref, Selection=ctx.selection);
catch ME
    lay.skip = figureLayerError(ME);
    return
end
names = reshape(shortUnitLabels(meta.label), 1, []);
X.kind = "spikes";
X.SP = chronuxTrainsOf(st, meta, L.source, names);
X.unitIds = reshape(double(meta.unitId), 1, []);
X.names = names;
last = 0;
for u = 1:numel(st)
    if ~isempty(st{u}); last = max(last, max(st{u})); end
end
X.lastSpike = last;
lay.meta = meta;
if lay.name == ""; lay.name = figureUnitsName(meta, L); end
end


function m = magnitudeOf(Y, cols, fs)
%magnitudeOf  The vector magnitude of columns COLS of Y [nRows x 1] single, each column's running mean out first.
%   A column at a time in double (one copy of a column at most): its
%   centered running mean over MagnitudeStaticSec, an odd number of rows
%   (shrinking at the ends), is its static part.
MagnitudeStaticSec = 2;
w = 2 * floor(MagnitudeStaticSec * fs / 2) + 1;
m = zeros(size(Y, 1), 1);
for c = cols
    x = double(Y(:, c));
    m = m + (x - movmean(x, w)) .^ 2;
end
m = single(sqrt(m));
end


function w = itemWord(source)
%itemWord  What a signal's columns are, plural: "channels", the CSD's "points".
w = "channels";
if source == "CSD"; w = "points"; end
end
