function T = panelTypes()
%panelTypes  The panel types of a figure: the data each draws and its options.
%   T = EphysAnalysisConfig.panelTypes() has one row per type of the
%   panels of a figure (the Figures section):
%     Type            "raster" | "psth" | "continuous" | "heatmap" |
%                     "waveforms" | "probemap" | "corrmap" | "rate" |
%                     "tuning" | "spectrum" | "spectrogram" | "coherence" |
%                     "itpc" | "eventTrace" | "trialDist" | "trialHist" |
%                     "trialScatter" | "strf" | "legend"
%     Label           name shown in the app
%     Short           one word: the type's part of an automatic figure id
%                     (autoFigureId: "Raster+PSTH units")
%     Categories      the source categories its layers draw
%                     (sourceCategories: point, continuous, unit, trial)
%     Aligned         true when it is cut into epochs around events (its
%                     ref and window are used)
%     SharesTime      its x axis is time from the event: while its ref and
%                     window are "default" it takes the figure's time axis,
%                     and it takes events layers (marks or a train)
%     OneGroup        it draws one trial group (options.group)
%     MultiLayer      it draws every enabled layer (else the first only)
%     DefaultBinding  what a new layer of the type binds to: "observation"
%                     (the previewed / generated unit or channel) or
%                     "fixed" (the units / channels / line it names)
%     Description     one line
%     DefaultOptions  the type's options struct (Panel.options): the
%                     fields and defaults normalizePanel coerces to. Field
%                     names repeat the Plot's where the meaning is the same
%                     (bins, measure, baseline, histStyle, rasterSort, ...)
%
%   Per-panel y and color limits (options.yLim, options.cLim: [] =
%   automatic, else [lo hi]; cLim also text whose ends name the data,
%   "0 max" or "min 80%max": colorLimits) live in the options because one figure holds
%   different axes; a figure's Style.YLim / Style.CLim are not used. Every
%   type with a y axis of values (PSTH, continuous, waveforms, rate,
%   tuning, spectrum, coherence, itpc, trial distribution and scatter)
%   takes options.yLimMode, one vocabulary
%   (EphysAnalysisConfig.YLimModes):
%     "auto"   (default) each axis fits its data (the type's own: an auROC,
%              a coherence and an ITPC 0 to 1); in a stack each row fits itself,
%              scaled to its own reach (its top named on the right axis)
%     "rows"   a stack's rows share one scale, the reach of them all (an
%              axis without rows: as "auto", its groups share it already)
%     "batch"  one range for every observation of a run of the figure
%              (EphysAnalysisRunner.run: Generate, Export): the union of
%              their extents (figureYExtents, figureBatchYLim), a stack's
%              rows on that one scale; drawn alone (the preview) a panel
%              takes its own range, as "rows"
%     "fixed"  options.yLim ([lo hi]; a stack: every row's range)
%
%   A PSTH or a heat map of spikes takes baseline Mode "auroc" (each bin's
%   auROC against the baseline window, spikePSTH's BaselineMode "auroc")
%   with its auroc settings (defaults("Auroc")).
%   Stacks, one vocabulary for every type that takes them
%   (EphysAnalysisConfig.stackModes): a PSTH, continuous, heat map (rows
%   "items"), tuning, spectrum, spectrogram, coherence or itpc panel with stack
%   "groups" draws one row per trial group (a tuning panel's series), the
%   first on top as a raster lists its groups, instead of the groups
%   overlaid (a heat map, a spectrogram, a coherogram: instead of the one
%   group options.group names); a continuous panel's stack "items" draws a
%   row per channel (or layer mean), the groups overlaid in each.
%   stackSpacing is the row step as a multiple of the row height, the
%   tallest row's (1: the rows touch; below 1 they overlap; an image's
%   rows never overlap). Line rows name their groups on the left axis and
%   each row's top (a PSTH's peak) on the right; image rows (a
%   spectrogram's, a coherogram's, a heat map's block of units) share the
%   time axis and one color scale and color bar, each with its group's
%   color strip at the left. A raster panel above a stacked PSTH draws
%   the rasters (a raster lists its groups in blocks already: it takes no
%   stack). The first-spike latencies and response onsets are the
%   figure's: its latency block (Figure.latency, defaults("Latency"):
%   the method, window, baseline and CUSUM) finds them once per unit and
%   alignment (figureLatencies), and the panels keep only how they are
%   drawn. A raster's firstSpike (defaults("FirstSpike")) marks each
%   epoch's first spike, a PSTH's latencyBox (defaults("LatencyBox"))
%   draws a box plot of those latencies per trial group in a band above
%   its traces (in each row when stacked, outside every row's y range
%   whatever its yLimMode). A raster's or PSTH's onsetLine draws the
%   unit's response onset as a vertical line: "unit" one over every
%   epoch, "groups" each trial group's in its color ("off": none). A
%   rasterSort "latency" (a raster, a heat map of trials; an event trace
%   has no spikes: time order) orders the epochs by those latencies
%   (epochs with none last).
%   A PSTH's trialCount says how many trials each group holds: "text"
%   writes "n = 24" per group in the group's color (a stack: at the right
%   end of each row; a heat map: beside each row), "legend" appends
%   "(n = 24)" to the group's legend entry (a heat map: to its row label).
%   A PSTH's smoothLine (enabled, smoothSec) draws a line over each
%   trace: the PSTH smoothed on its own, a Gaussian of SD smoothSec over
%   the unsmoothed bins (spikePSTH's R.rateUnsmoothed), so bins.SmoothSec
%   smooths the histogram alone and neither changes the other (smoothSec 0:
%   the unsmoothed PSTH as a line). It is the drawing's: changing it
%   computes nothing again. Not drawn as a heat map. smoothLine.legend
%   (true) gives the line its legend entry, "Smoothed (SD 25 ms)".
%   A PSTH's display "heatmap"
%   draws its first item (unit or mean) as an image instead: a row per
%   trial group, the first on top, colored on that item's own range
%   (cLim, else its rows' range; an auROC: 0 to 1) in colormap ("" = the
%   design's heat colormap); histStyle, fill, fillAlpha, stack,
%   stackSpacing and yLim are not used then.
%   A heat map, a PSTH drawn as one, a spectrogram, and a coherence or ITPC
%   panel over time place their color bar by options.colorbar
%   (placeColorbar): "auto" inside the axes when another time panel shares
%   the column (a coherogram: whenever it shares the time axis), "inside",
%   or "outside" on the right, where the panels whose edges line up with
%   it move in with it, so the time axes still line up. A rate panel shows each epoch
%   window's rate per trial group (firingRate), a tuning panel the rate against a trial
%   parameter (tuningCurve: param, "" = the figure's first groupBy
%   parameter, else the trials' first numeric one; seriesParam, "" = one
%   curve). Their baseline Modes are firingRate's: none, subtract, ratio,
%   zscore. A waveforms panel's layout "probe" draws every unit of its
%   first layer at its place on the probe; a further layer (e.g. one
%   following the observation) rings its units there. A probe map draws
%   each unit as a circle colored by its value (options.value "rate" or
%   "nSpikes"; "nUnits" colors the sites), or, with a waveform mode other
%   than "off", as its waveform (a glyph sized by the waveform's width
%   and height: the mean, with or without its band, spikes, both, or the
%   template), colored by its unit's value when waveColor is true;
%   unitLabels writes each unit's id beside it, clear of the
%   units, with an arrow to it.
%   A raster, PSTH, rate or tuning panel's waveform (defaults("Waveform"),
%   EphysAnalysisConfig.WaveformInsetTypes) with a mode other than "off"
%   draws its first unit's waveform as an inset (waveformInset): its time
%   span (timeMs), width and height, amplitude scale (ampScale, ampLim),
%   error band (band), place, box and label; a waveforms panel's waveform
%   is the panel's own drawing (its mode never "off"; width and height
%   size its probe glyphs). Mode "template" draws a sorted unit's template
%   (no spikes read; detected spikes have none).
%   A continuous panel draws each epoch's trace with trials "faint"
%   (behind the mean, pale and thin) or "only" (no mean), at most
%   maxTrials epochs (default 100; Inf = every one) picked evenly over
%   their order. A heat map's rows
%   "trials" draw one unit's epochs (a layer following the observation, or
%   fixed to one unit), binned as its PSTH, sorted as a raster
%   (rasterSort, rasterSortOrder, rasterByGroup); its group is not used.
%   The error a panel draws is its own: a PSTH's, rate's or tuning
%   panel's errorType ("off" | "sem" | "std" | "ci95",
%   EphysAnalysisConfig.PanelErrorTypes: a PSTH's band, a rate panel's
%   error bars (display "bar"), a tuning curve's error bars), a continuous
%   panel's ("off" | "sem" | "std" | "ci95" | "iqr", AuxErrorTypes), each
%   with errorResamples (ci95: the bootstrap's resamples, default 1000).
%   The look of the bands a PSTH, continuous, spectrum, coherence, itpc,
%   waveforms or probe map panel draws is its band (defaults("ErrorBand"): face color
%   and opacity, edge color, style and width); a waveform inset's band
%   takes its panel's.
%   Every aligned panel may take a trial selection of its own
%   (Panel.selection): its own groups, colors and legend.
%   The spectral types draw Chronux analyses (Chronux must be on the
%   MATLAB path: toolboxes/chronux; without it they are skipped with
%   "Chronux is not on the path"). Their options are chronuxSettings'
%   (figureChronuxSettings builds the settings from them; none is a shared
%   option, sharedFieldsOf). A "spectrum" panel draws each layer's power spectra
%   (chronuxSpectrum of a signal's channels, chronuxSpikeSpectrum of spike
%   trains), the groups overlaid. A "spectrogram" draws one channel's or
%   unit's power over time and frequency (chronuxSpecgram of a signal,
%   chronuxSpikeSpecgram of a spike train) for one trial group, on the
%   figure's time axis; its baseline Modes are chronuxNormalize's (none,
%   db, percent, zscore, ratio), its Window inside the panel's window; its
%   freqScale "log" draws the frequency axis logarithmic (the drawing's
%   alone: changing it computes nothing again, figureDataSpec). A
%   "coherence" panel takes exactly two layers, the seed then its partner,
%   and pairs the seed's first item with each partner item: signal x
%   signal (chronuxCoherence), spikes x signal or signal x spikes
%   (chronuxSpikeField) or spikes x spikes (chronuxUnitCoherence); with
%   overTime a coherogram over the moving window,
%   which on the epochs shares the figure's time axis; showPhase draws the
%   phase under the magnitude; freqScale "log" draws its frequency axis
%   logarithmic (the drawing's alone, as a spectrogram's). Spectrum and coherence take timeBase "range":
%   segments of the whole recording clear of its artifact periods, not
%   the figure's epochs. An "itpc" panel draws the inter-trial phase
%   coherence of its first layer's signal over the epochs
%   (phaseCoherence: the mean over the tapers of |mean over the trials of
%   exp(i*phase)|, 0 for random phases, 1 for the same phase in every
%   trial; it needs no Chronux), every channel by frequency with the
%   groups overlaid, the jackknife band (err "jackknife") and the level
%   random phases stay under at 1 - errP (err not "none"); with overTime
%   the first channel's ITPC over the moving window, an image over time
%   and frequency (a coherogram of one group, options.group) on the
%   figure's time axis. Its stack, stackSpacing, cLim, freqScale ("log":
%   a log frequency axis) and the band are the drawing's.
%   The types that draw signals (continuous, heatmap, spectrum,
%   spectrogram, coherence, itpc) take options.filter, a SignalFilter (enabled
%   false, the default: none): their signal layers (LFP, MUA, SPIKE, AUX, CSD)
%   are read through it, the whole recording filtered before the epochs
%   are cut (selectChannels' Filter), after the config's
%   Source.SignalFilter for that signal and at the rate the signal is read
%   at (Source.Downsample). A band-pass, band-stop, low-pass or high-pass;
%   Butterworth, Chebyshev I or II, elliptic or FIR; zero-phase (acausal)
%   or causal. Spike layers are not filtered. It is shared by those types
%   (sharedFieldsOf), so Apply to all panels copies it.
%   An "eventTrace" panel draws digital or derived lines as a logic
%   analyzer does, on the figure's time axis: each events layer (one line)
%   a row of its own, its intervals from onset to offset, clipped at the
%   window's edges, as solid bars or a logic-level trace (display "bars" |
%   "line"); every epoch overlaid in the row, translucent (trials
%   "overlay"), or a sub-row per epoch sorted as a raster's rows (trials
%   "rows": rasterSort, rasterSortOrder, rasterByGroup, as a heat map of
%   trials sorts them); colored per line (colorBy "layer": the layer's
%   color, else a palette color) or by trial group; with a baseline per
%   row. A bar narrower than minWidth points (a zero-length interval too)
%   also gets a tick minWidth wide through its middle, so it shows at any
%   size. It takes events layers only (categoryOf) and their eventsAs is
%   not used. A session figure draws every session's epochs in it, as a
%   raster does, its series (sessions, subjects or all) as the groups.
%   The trial panels (EphysAnalysisConfig.TrialPanelTypes: "trialDist",
%   "trialHist", "trialScatter") draw one number per trial: each trials
%   layer's measure (Layer.measure, a TrialMeasure: the delay from an
%   event A to an event B, A's interval's duration, the count of B events
%   after A, or a trial parameter; trialMeasure computes it), a scatter's
%   against its xMeasure. They take trials layers only, always fixed (the
%   measure names its events), and are not aligned: no ref or window of
%   their own, but a trial selection of their own (Panel.selection) is
%   theirs to take. Their values are grouped by categories (a
%   distribution's x axis) and series (the colors), each one of
%   TrialGroupings: the figure's trial groups, a trial parameter's levels
%   (categoryParam / seriesParam, binned by categoryBins / seriesBins: []
%   each value, n equal-width bins, or ascending edges), the session or
%   the layer. Each draws a summary (mean or median) with its error
%   (AuxErrorTypes), a group test (test: TrialTests; testPairs, adjust,
%   testAlpha: the significance level; alpha is a histogram's or scatter's
%   opacity, as an event trace's)
%   shown as brackets or text (testShow), a distribution as a swarm, box,
%   violin, points or line, a histogram as bars, an outline or an ECDF,
%   a scatter with a fit per series (TrialFits), a correlation and
%   marginal histograms; xScale / yScale "log" draw a log axis.
%   An "strf" panel draws the spectrotemporal receptive field (STRF) of
%   its first enabled layer's spikes (a unit, or a fixed layer's units
%   pooled) from TORC or dynamic moving ripple (DMR) / ripple noise
%   stimuli made by stimgen. options.stim says which stimulus each epoch
%   presented (rippleStimuli): a stimgen presentation log matched to the
%   onsets of the panel's line ("log"), or a trial column naming the
%   variant played ("parameter") with a log, bank or DMR export to read
%   it from. rippleStrf then estimates, per set of epochs (split "groups":
%   the trial groups; "item": the stimulus's bank item), the STRF on a
%   rate Hz grid at lags 0 to maxLag after leaving out skip s from each
%   onset (Escabi & Schreiner 2002 Eq. 10 for a DMR or ripple noise; Klein
%   et al. 2000 Eq. 38-39 for TORCs), its significant pixels (sigAlpha),
%   the ripple transfer function of the significant STRF (rtfPad) with
%   its best modulation rate and ripple density, a DMR's conditioned
%   response histogram (crhBins, crhLag), the energy, phase-locking index
%   and SNR, and the similarity and disparity indices between the sets.
%   view ("strf" | "rtf" | "crh"), showSig, contour, crhScale, stats,
%   cLim, group, stack and stackSpacing are the drawing's: switching the
%   view computes nothing again. Its envelopes are rebuilt by stimgen
%   (stimgen on the MATLAB path; without it the layer is skipped with the
%   reason). It is aligned (its ref, window and trial selection), but its
%   x axis is lag (or modulation rate), not time from the event.
%   A "legend" panel draws no data: it is where the figure's legend goes
%   (Style.LegendLocation "auto"), placed and sized as any panel (its rect
%   a frame the legend sits in, never scaled to fill it). It takes no
%   layers (no Categories, DefaultBinding ""), and a figure holds at most
%   one (validate). Its options: orientation ("auto": horizontal when the
%   rect is wider than tall, else vertical | "vertical" | "horizontal"),
%   align ("left" | "center" | "right") and valign ("top" | "middle" |
%   "bottom": where the legend sits in its rect when smaller) and columns
%   (0 = automatic from the rect's shape, else that many).
%
%   The table is built once and kept (it holds constants and defaults
%   only): the figure editor and the normalizers ask for it dozens of
%   times per edit.
%
%   See also EphysAnalysisConfig.sourceCategories, EphysAnalysisConfig.categoryOf,
%   EphysAnalysisConfig.defaultLayer.

persistent cached   % the table, once built (the function is pure: the same table every call)
if ~isempty(cached)
    T = cached;
    return
end
bins = struct('BinSec', 0.01, 'SmoothSec', 0.01);              % SmoothSec: Gaussian SD (0 = none)
smoothLine = struct('enabled', false, 'smoothSec', 0.025, 'legend', true);     % psth: a smoothed line over the histogram, its own Gaussian SD (s); legend: its legend entry
baseline = struct('Mode', "none", 'Window', [-0.2 0]);
waveform = EphysAnalysisConfig.defaults("Waveform");           % raster / psth / rate / tuning: the unit's waveform inset ("off" = none)
waveformsOwn = waveform;
waveformsOwn.mode = "both";                                    % a waveforms panel: the mean over a subsample
firstSpike = EphysAnalysisConfig.defaults("FirstSpike");       % raster: the first-spike latency marks' look (enabled false = none)
latencyBox = EphysAnalysisConfig.defaults("LatencyBox");       % psth: the latency box plot's look (enabled false = none)
auroc = EphysAnalysisConfig.defaults("Auroc");                % psth / heatmap of spikes: baseline Mode "auroc"
band = EphysAnalysisConfig.defaults("ErrorBand");             % psth / continuous / spectrum / coherence / itpc / waveforms / probemap: the bands' look
signalFilter = SignalFilter.defaults();                       % continuous / heatmap / spectral / itpc: the filter its signal layers are read through (off)

opts = struct();
opts.raster = struct( ...
    'rasterSort',      "", ...          % "" (trial order) | "stop" | "event" (rasterSortEvent's latency) | "latency" (first-spike latency: the figure's latency block) | a trial parameter
    'rasterSortEvent', [], ...          % rasterSort "event": [] or an EventRef
    'rasterSortOrder', "ascending", ... % "ascending" | "descending" (missing values last)
    'rasterByGroup',   true, ...        % rows by group first (false: one block)
    'maskAfterStop',   false, ...       % drop the ticks after each epoch's stop event
    'tickColor',       "groups", ...    % the ticks' color: "groups" (each group's) | a color name or hex code (every tick)
    'tickWidth',       0, ...           % the ticks' line width, points (0: the plot design's)
    'backColor',       "none", ...      % bands behind the rows: "none" | "groups" (each group's pale band) | a color name or hex code (every band)
    'yTicks',         false, ...       % show the y axis' tick marks and labels (the epoch numbers; a further block's name stays)
    'firstSpike',      firstSpike, ...  % a mark on each epoch's first spike (the figure's latency block finds it): marker, size, color, filled
    'onsetLine',       "off", ...       % the unit's response onset (the figure's latency block, CUSUM): "off" | "unit" (one line, over every epoch) | "groups" (each group's, in its color)
    'waveform',        waveform);       % the unit's waveform inset
opts.psth = struct( ...
    'bins',          bins, ...
    'measure',       "rate", ...        % "rate" (spikes/s) | "count" | "probability"
    'baseline',      baseline, ...      % Mode "none" | "subtract" | "zscore" | "percent" | "auroc"
    'auroc',         auroc, ...         % baseline Mode "auroc": the auROC's settings
    'display',       "trace", ...       % "trace" (bars or a line per group) | "heatmap" (an image: a row per group, the first on top)
    'errorType',     "sem", ...         % the band, over the epochs: "off" | "sem" | "std" | "ci95" (bootstrap 95% CI of the mean)
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'band',          band, ...          % the band's look
    'histStyle',     "bar", ...         % "bar" | "line"
    'fill',          true, ...          % filled bars / area under the line
    'fillAlpha',     NaN, ...           % fill opacity 0-1 (NaN: 0.5 where groups overlap, else 1)
    'smoothLine',    smoothLine, ...    % a smoothed line over each trace: enabled, smoothSec (its own Gaussian SD, s; bins.SmoothSec smooths the histogram alone)
    'normalize',     "none", ...        % "none" | "unitPeak" | "groupPeak" | "allPeak"
    'stack',         "off", ...         % "off" (the groups overlaid) | "groups" (a row per trial group, the first on top)
    'stackSpacing',  1.1, ...           % stack: the row step, x the row height (1: the rows touch; < 1 overlaps)
    'latencyBox',    latencyBox, ...    % a box plot of the first-spike latencies per trial group, in a band above the traces (stack "groups": in each row)
    'onsetLine',     "off", ...         % the unit's response onset (the figure's latency block, CUSUM): "off" | "unit" (one line) | "groups" (each group's, in its color)
    'trialCount',    "off", ...         % the trials in each group: "off" | "text" ("n = 24" per group, in its color) | "legend" (the legend entries read "<group> (n = 24)")
    'maskAfterStop', false, ...
    'yLimMode',      "auto", ...  % "auto" (each axis, each stacked row, fits itself) | "rows" (a stack's rows share one scale) | "batch" (one range for every observation of a run) | "fixed" (yLim)
    'yLim',          [], ...            % yLimMode "fixed": [lo hi]
    'colormap',      "", ...            % display "heatmap": "" (the design's heat colormap, Style.HeatColormap) | a colormap function
    'cLim',          [], ...            % display "heatmap": [] = the unit's own range (auROC: [0 1]), else [lo hi] or text ("0 max": colorLimits)
    'colorbar',      "auto", ...        % display "heatmap": where its color bar goes, "auto" | "inside" | "outside" (placeColorbar)
    'waveform',      waveform);
opts.continuous = struct( ...
    'filter',     signalFilter, ...     % its signal layers (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'baseline',     baseline, ...       % Mode "none" | "subtract"
    'statistic',    "mean", ...         % "mean" | "median" over the epochs, at each sample
    'transform',    "none", ...         % "none" | "rectify" (each epoch's absolute value, before the statistic) | "magnitude" (a layer's channels as one: their vector magnitude in each epoch, after the baseline)
    'errorType',    "sem", ...          % the band: "off" | "sem" | "std" | "ci95" | "iqr"
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'band',         band, ...           % the band's look
    'stack',        "off", ...          % "off" (overlaid) | "groups" (a row per trial group, the items overlaid in it) | "items" (a row per channel or layer mean, the groups overlaid in it)
    'stackSpacing', 1.1, ...            % stack: the row step, x the row height (1: the rows touch; < 1 overlaps)
    'trials',       "off", ...          % each epoch's trace: "off" | "faint" (pale and thin, behind the mean) | "only" (the traces, no mean)
    'maxTrials',    100, ...            % trials: at most this many epochs drawn, picked evenly over their order (Inf = every one)
    'yLimMode',     "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',         []);
opts.heatmap = struct( ...
    'filter',     signalFilter, ...     % its signal layers (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'bins',          bins, ...
    'measure',       "rate", ...
    'baseline',      baseline, ...      % spikes: Mode "none" | "subtract" | "zscore" | "percent" | "auroc"; a signal: "none" | "subtract"
    'auroc',         auroc, ...         % spikes, baseline Mode "auroc": the auROC's settings
    'rows',          "items", ...       % "items" (the layer's units or channels) | "trials" (one row per epoch of one unit)
    'order',         "probe", ...       % rows "items": "probe" (the style's SortDepth / SortShank) | "peak" | "modulation" (auROC: the mean in the modulation window)
    'rasterSort',      "", ...          % rows "trials": the epochs' order, as a raster's ("" | "stop" | "event" | "latency" | a trial parameter)
    'rasterSortEvent', [], ...          % rows "trials", rasterSort "event": [] or an EventRef
    'rasterSortOrder', "ascending", ... % rows "trials": "ascending" | "descending"
    'rasterByGroup',   true, ...        % rows "trials": by group first (a color strip at the left), else one block
    'group',         1, ...             % rows "items": the trial group drawn (not with stack "groups")
    'stack',         "off", ...         % rows "items": "off" (one group) | "groups" (a block of rows per trial group, the first on top)
    'stackSpacing',  1.1, ...           % stack: the block step, x the block's height (an image never overlaps: below 1 counts as 1)
    'cLim',          [], ...
    'colorbar',      "auto", ...        % where its color bar goes: "auto" (inside when another time panel shares its column) | "inside" | "outside" (placeColorbar)
    'maskAfterStop', false);
opts.waveforms = struct( ...
    'layout',   "grid", ...             % "grid" (the unit's waveform, or several overlaid) | "probe" (every unit at its place on the probe)
    'waveform', waveformsOwn, ...       % mode "mean" | "subsample" | "both" (never "off")
    'band',     band, ...               % the look of the mean's band (waveform.band)
    'yLimMode', "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',     []);
opts.probemap = struct( ...
    'value',      "rate", ...           % "rate" | "nSpikes" | "nUnits"
    'cLim',       [], ...
    'unitLabels', false, ...            % each unit's id beside it, an arrow from the label to the unit
    'waveColor',  false, ...            % waveform glyphs colored by their unit's value (rate / nSpikes), with a color bar
    'waveform',   waveform, ...         % mode "off": a circle per unit (colored by its value); else its waveform as a glyph
    'band',       band);                % the look of the glyphs' bands (waveform.band)
opts.corrmap = struct( ...
    'metric',      "mean", ...          % each epoch's "mean" or "peak" (binned) rate
    'correlation', "pearson", ...       % "pearson" | "spearman"
    'fisherZ',     false, ...
    'detrend',     true, ...            % unitCorrelation's Detrend: each unit's responses less their moving mean over the epochs
    'bins',        bins, ...
    'baseline',    baseline, ...        % Mode "none" | "subtract"
    'group',       1, ...
    'cLim',        []);
opts.rate = struct( ...
    'measure',  "rate", ...             % "rate" (spikes/s) | "count" (spikes per window) | "probability" (share of epochs with a spike)
    'baseline', baseline, ...           % Mode "none" | "subtract" | "ratio" | "zscore" (firingRate's Normalize)
    'display',  "bar", ...              % "bar" (mean, error bar) | "box" | "points" (each epoch, the mean as a bar)
    'errorType', "sem", ...             % display "bar": the error bars, over the epochs: "off" | "sem" | "std" | "ci95"
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'yLimMode', "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',     [], ...
    'waveform', waveform);              % the unit's waveform inset
opts.tuning = struct( ...
    'param',       "", ...              % the x axis: a trial parameter ("" = the figure's first groupBy one, else the first numeric one)
    'seriesParam', "", ...              % one curve per value of this trial parameter ("" = one curve)
    'stack',       "off", ...           % "off" (the series overlaid) | "groups" (a row per series, the first on top)
    'stackSpacing', 1.1, ...            % stack: the row step, x the row height
    'measure',     "rate", ...
    'baseline',    baseline, ...        % Mode "none" | "subtract" | "ratio" | "zscore"
    'errorType',   "sem", ...           % the error bars, over the epochs: "off" | "sem" | "std" | "ci95"
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'yLimMode',    "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',        [], ...
    'waveform',    waveform);           % the unit's waveform inset
% the Chronux spectral types (chronuxSettings' fields and defaults; none is a shared option)
opts.spectrum = struct( ...
    'filter',     signalFilter, ...     % its signal layers (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'timeBase',   "aligned", ...        % "aligned" (the panel's epochs) | "range" (segments of the recording, clear of artifact periods)
    'range',      [0 Inf], ...          % range: [from to] s on the continuous clock (to Inf = the end)
    'segmentSec', 2, ...                % range: each segment (a trial), s
    'taperMode',  "TWK", ...            % "TWK" (TW and K as given) | "Wp" (half bandwidth W Hz and p, over the trial)
    'TW',         3, ...
    'K',          5, ...
    'W',          4, ...
    'p',          1, ...
    'pad',        0, ...                % FFT padding (-1, 0, 1, ...)
    'fpass',      [0 100], ...          % [fmin fmax] Hz (fmax Inf = Nyquist)
    'err',        "jackknife", ...      % the band: "none" | "theoretical" | "jackknife"
    'errP',       0.05, ...             % its p (0.05: 95%)
    'band',       band, ...             % the band's look
    'detrend',    "constant", ...       % each trial's "none" | "constant" | "linear" trend removed
    'scale',      "db", ...             % "db" (10 log10) | "log" (a log y axis) | "linear"
    'spikeFs',    1000, ...             % point layers: the spike trains' time grid, Hz
    'stack',      "off", ...            % "off" (the groups overlaid) | "groups" (a row per trial group, the first on top)
    'stackSpacing', 1.1, ...            % stack: the row step, x the row height
    'yLimMode',   "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',       []);
opts.spectrogram = struct( ...
    'filter',     signalFilter, ...     % its signal layers (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'taperMode',  "TWK", ...
    'TW',         3, ...
    'K',          5, ...
    'W',          4, ...
    'p',          1, ...
    'pad',        0, ...
    'fpass',      [0 100], ...
    'detrend',    "constant", ...
    'scale',      "db", ...             % "db" and "log": the power in dB; "linear": as is (a baseline: in its own units)
    'freqScale',  "linear", ...         % the frequency (y) axis: "linear" | "log" (the 0 Hz bin left out)
    'spikeFs',    1000, ...             % a point layer: the spike train's time grid, Hz
    'movingwin',  [0.5 0.05], ...       % [window step] s
    'baseline',   struct('Mode', "none", 'Window', [-0.5 0]), ...   % Mode "none" | "db" | "percent" | "zscore" | "ratio" against Window
    'cLim',       [], ...
    'colorbar',   "auto", ...           % as a heat map's (placeColorbar)
    'group',      1, ...                % the trial group drawn (not with stack "groups")
    'stack',      "off", ...            % "off" (one group) | "groups" (an image row per trial group, the first on top, on one time axis)
    'stackSpacing', 1.1);               % stack: the block step, x the block's height (below 1 counts as 1)
opts.coherence = struct( ...
    'filter',     signalFilter, ...     % its signal layers (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'timeBase',   "aligned", ...
    'range',      [0 Inf], ...
    'segmentSec', 2, ...
    'taperMode',  "TWK", ...
    'TW',         3, ...
    'K',          5, ...
    'W',          4, ...
    'p',          1, ...
    'pad',        0, ...
    'fpass',      [0 100], ...
    'err',        "jackknife", ...      % "jackknife" gives the band and the confidence level, "theoretical" the level
    'errP',       0.05, ...
    'band',       band, ...             % the band's look
    'detrend',    "constant", ...
    'spikeFs',    1000, ...
    'overTime',   false, ...            % a coherogram over the moving window: an image over time
    'movingwin',  [0.5 0.05], ...
    'freqScale',  "linear", ...         % the frequency axis: "linear" | "log" (the drawing's alone; the 0 Hz bin is left out)
    'showPhase',  true, ...             % the phase under the magnitude (not over time)
    'yLimMode',   "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',       [], ...               % [] = [0 1]
    'cLim',       [], ...               % over time: [] = [0 1]
    'colorbar',   "auto", ...           % over time: as a heat map's (a coherogram's "auto": inside whenever it shares the time axis; placeColorbar)
    'group',      1, ...                % over time: the trial group drawn (not with stack "groups")
    'stack',      "off", ...            % "off" (the groups overlaid; over time one group) | "groups" (a row per trial group, the first on top)
    'stackSpacing', 1.1);               % stack: the row step, x the row height (an image's: below 1 counts as 1)
opts.itpc = struct( ...
    'filter',     signalFilter, ...     % its signal layer (LFP, MUA, SPIKE, AUX, CSD) filtered over the whole recording before the epochs are cut (SignalFilter; enabled false = none)
    'taperMode',  "TWK", ...            % the tapers, as the other spectral types' (chronuxSettings); TW 1, K 1: one taper, the usual ITPC
    'TW',         2, ...
    'K',          3, ...
    'W',          4, ...
    'p',          1, ...
    'pad',        0, ...
    'fpass',      [2 100], ...          % [fmin fmax] Hz (fmax Inf = Nyquist; 0 Hz and Nyquist are always left out: their phase is 0 or pi)
    'err',        "jackknife", ...      % "none" | "theoretical" (the level of random phases) | "jackknife" (that level and the band; not over time)
    'errP',       0.05, ...             % the level's and the band's p (0.05: 95%)
    'band',       band, ...             % the band's look
    'detrend',    "constant", ...       % each trial's "none" | "constant" | "linear" trend removed
    'overTime',   false, ...            % the ITPC over the moving window: an image over time and frequency (a coherogram), on the figure's time axis
    'movingwin',  [0.5 0.05], ...       % over time: [window step] s
    'freqScale',  "linear", ...         % the frequency axis: "linear" | "log" (the drawing's alone)
    'yLimMode',   "auto", ...  % as a PSTH's (EphysAnalysisConfig.YLimModes); "auto": 0 to 1
    'yLim',       [], ...
    'cLim',       [], ...               % over time: [] = [0 1]
    'colorbar',   "auto", ...           % over time: as a heat map's (placeColorbar)
    'group',      1, ...                % over time: the trial group drawn (not with stack "groups")
    'stack',      "off", ...            % "off" (the groups overlaid; over time one group) | "groups" (a row per trial group, the first on top)
    'stackSpacing', 1.1);               % stack: the row step, x the row height (an image's: below 1 counts as 1)
opts.eventTrace = struct( ...
    'display',       "bars", ...        % "bars" (solid, onset to offset) | "line" (a logic level: low, up at onset, down at offset)
    'trials',        "overlay", ...     % "overlay" (every epoch in the line's row, translucent) | "rows" (a sub-row per epoch, sorted as a raster)
    'rasterSort',      "", ...          % trials "rows": the epochs' order, as a raster's ("" | "stop" | "event" | "latency" | a trial parameter)
    'rasterSortEvent', [], ...          % trials "rows", rasterSort "event": [] or an EventRef
    'rasterSortOrder', "ascending", ... % trials "rows": "ascending" | "descending"
    'rasterByGroup',   true, ...        % trials "rows": by group first (on groupBands), else one block
    'colorBy',       "layer", ...       % "layer" (the layer's color, else a palette color per line) | "group" (the trial group's)
    'height',        0.6, ...           % the bar's / level's height, a share of the row (rows: of the epoch's sub-row)
    'alpha',         NaN, ...           % bars' and traces' opacity 0-1 (NaN: 0.3 overlaid, 1 in rows)
    'edgeColor',     "none", ...        % the bars' outline: "none" | "auto" (the bar's color) | a color
    'edgeWidth',     0.5, ...           % the outline's width, points
    'minWidth',      1, ...             % display "bars": a bar narrower than this (points; zero length too) also gets a tick this wide (0 = none)
    'lineWidth',     1.5, ...           % display "line": the trace's width, points
    'lineStyle',     "-", ...           % display "line": the trace's style (a layer's own lineStyle wins)
    'showBaseline',  true, ...          % a line along each row: through the bars' middle, or at the trace's low level
    'baselineColor', "", ...            % "" = gray; or a color
    'baselineStyle', ":", ...           % "-" | "--" | ":" | "-."
    'baselineWidth', 0.5, ...           % points
    'rowSpacing',    1.25, ...          % the step between the lines' rows, in row heights (1: the rows touch)
    'groupBands',    true);             % trials "rows": a pale band of each trial group's color behind its sub-rows
% the trial panels: one value per trial (a trials layer's measure), grouped; a grouping is "groups" (the figure's trial
% groups) | "param" (a trial parameter's levels: its *Param, binned by its *Bins) | "session" | "layer" (TrialGroupings)
opts.trialDist = struct( ...
    'categories',     "groups", ...     % the x axis: "groups" | "param" | "session" | "layer"
    'categoryParam',  "", ...           % categories "param": the trial parameter
    'categoryBins',   [], ...           % categories "param": [] (each value a level) | n (n equal-width bins) | >= 2 ascending edges
    'series',         "layer", ...      % the colors within each category: "layer" | "groups" | "param" | "session"
    'seriesParam',    "", ...           % series "param": the trial parameter
    'seriesBins',     [], ...           % series "param": as categoryBins
    'display',        "swarm", ...      % "swarm" | "box" | "violin" | "points" (jittered) | "line" (the summary per category, a line per series)
    'ordinalX',       false, ...        % display "line" / "points": numeric categories at their values (else evenly spaced)
    'summary',        "mean", ...       % "mean" | "median": the summary mark, the line display's points and the caption
    'errorType',      "sem", ...        % the summary's error: "off" | "sem" | "std" | "ci95" | "iqr" (AuxErrorTypes)
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'showSummary',    true, ...         % display "swarm" / "points" / "violin": the summary mark +/- its error over the values
    'test',           "auto", ...       % across the categories in each series: "auto" (ranksum for 2, kruskalwallis for more) | "none" | "ranksum" | "ttest2" | "kruskalwallis" | "anova1"
    'testPairs',      "all", ...        % the pairs compared: "all" | "first" (each category against the first)
    'adjust',         "holm", ...       % the pairs' p values adjusted (pAdjust): "holm" | "bh" | "bonferroni" | "none"
    'testAlpha',      0.05, ...         % the tests' significance level (0-1, exclusive)
    'testShow',       "brackets", ...   % "brackets" (pairs bracketed with stars, the omnibus p in a corner) | "text" (the omnibus p alone) | "off" (the caption only)
    'bracketPairs',   "significant", ...% testShow "brackets": "significant" (the pairs below alpha) | "all" (n.s. too)
    'markerSize',     4, ...            % the points' size, points
    'jitter',         0.3, ...          % display "points": the jitter's width, a share of the category's slot (0-1)
    'showN',          "off", ...        % "off" | "ticks" (each category's trial count in its tick label: "Hit (n = 12)")
    'yScale',         "linear", ...     % "linear" | "log"
    'yLimMode',       "auto", ...       % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',           []);
opts.trialHist = struct( ...
    'series',         "layer", ...      % a histogram each: "layer" | "groups" | "param" | "session"
    'seriesParam',    "", ...           % series "param": the trial parameter
    'seriesBins',     [], ...           % series "param": [] (each value a level) | n (n equal-width bins) | >= 2 ascending edges
    'display',        "bars", ...       % "bars" | "outline" (stairs) | "ecdf" (the empirical cumulative distribution)
    'normalization',  "count", ...      % bars / outline: "count" | "probability" | "pdf"
    'binMode',        "auto", ...       % "auto" (histcounts' rule, one set of edges for every series) | "count" (binCount bins) | "width" (binWidth)
    'binCount',       20, ...           % binMode "count": how many bins
    'binWidth',       10, ...           % binMode "width": the bin width, in the measure's unit
    'alpha',          0.5, ...          % the bars' opacity 0-1
    'showSummary',    true, ...         % a dotted vertical line at each series' summary
    'summary',        "mean", ...       % "mean" | "median"
    'errorType',      "sem", ...        % the summary's error (the caption): "off" | "sem" | "std" | "ci95" | "iqr"
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'test',           "auto", ...       % across the series: as a distribution's
    'testPairs',      "all", ...        % "all" | "first"
    'adjust',         "holm", ...       % pAdjust's method
    'testAlpha',      0.05, ...         % the tests' significance level (0-1, exclusive)
    'testShow',       "text", ...       % "text" (the omnibus p in a corner) | "off" (the caption only)
    'xScale',         "linear", ...     % "linear" | "log" (log-spaced bins)
    'xLim',           []);              % [] = automatic, else [lo hi] in the measure's unit
opts.trialScatter = struct( ...
    'series',         "layer", ...      % the colors: "layer" | "groups" | "param" | "session"
    'seriesParam',    "", ...           % series "param": the trial parameter
    'seriesBins',     [], ...           % series "param": [] (each value a level) | n (n equal-width bins) | >= 2 ascending edges
    'fit',            "none", ...       % per series: "none" | "linear" | "poly2" | "poly3" | "movmean" | "movmedian" (TrialFits)
    'fitBand',        true, ...         % fit linear / poly*: its 95% confidence band
    'fitWindow',      10, ...           % fit movmean / movmedian: the window, a whole number of points (>= 2)
    'corr',           "pearson", ...    % the correlation per series: "pearson" | "spearman" | "none"
    'marginals',      false, ...        % a histogram of x above the plot and of y beside it
    'marginalSize',   0.25, ...         % marginals: their strips' share of the panel's box (0.1-0.5)
    'markerSize',     5, ...            % the points' size, points
    'alpha',          0.7, ...          % the points' opacity 0-1
    'summary',        "mean", ...       % "mean" | "median": each series' y summary (the caption)
    'errorType',      "sem", ...        % its error: "off" | "sem" | "std" | "ci95" | "iqr"
    'errorResamples', 1000, ...         % errorType "ci95": bootstrap resamples
    'test',           "auto", ...       % y across the series: as a distribution's
    'testPairs',      "all", ...        % "all" | "first"
    'adjust',         "holm", ...       % pAdjust's method
    'testAlpha',      0.05, ...         % the tests' significance level (0-1, exclusive)
    'testShow',       "text", ...       % "text" (the omnibus p in a corner) | "off" (the caption only)
    'xScale',         "linear", ...     % "linear" | "log" (the fits are made in the scale drawn)
    'yScale',         "linear", ...     % "linear" | "log"
    'xLim',           [], ...           % [] = automatic, else [lo hi] in the x measure's unit
    'yLimMode',       "auto", ...       % as a PSTH's (EphysAnalysisConfig.YLimModes)
    'yLim',           []);
% the STRF of TORCs and dynamic moving ripples (rippleStimuli: the stimulus each epoch presented; rippleStrf: the analysis)
opts.strf = struct( ...
    'stim',       struct( ...           % where each epoch's stimulus (its stimgen generation record) comes from
        'source',    "log", ...         % "log" (a stimgen presentation log: the k-th onset of the panel's line is presentation k) | "parameter" (a trial column holds the variant played)
        'file',      "", ...            % the presentation log, or (source "parameter") a log, a stimgen bank (.spl) or a DMR envelope export; absolute or relative to the dataset's output folder
        'item',      "", ...            % a bank item's name or number ("" = every item of a log; the only one of a bank)
        'parameter', "", ...            % source "parameter": the trial column holding the variant (combination) index
        'tolerance', 0.05), ...         % source "log": s, how far an interval between two onsets may differ from the log's
    'split',      "groups", ...         % one STRF per "groups" (the trial groups) | "item" (bank item: e.g. a DMR and a ripple noise item)
    'rate',       4000, ...             % Hz: the time grid of the envelope and the STRF's lags (Escabi & Schreiner: 4 kHz)
    'maxLag',     0.1, ...              % s: the STRF's longest lag (0-100 ms)
    'skip',       NaN, ...              % s left out after each onset (NaN: a DMR's maxLag; a TORC's one ripple period with two or more, else 0)
    'sigAlpha',   0.002, ...            % the significance level of each pixel (p < 0.002: 3.09 SD)
    'rtfPad',     1, ...                % the RTF's zero padding, x in each dimension (1 = none)
    'crhBins',    [25 0.25], ...        % a DMR's CRH bins: [Fm Hz, ripple density c/o]
    'crhLag',     0, ...                % s: the CRH counts the Fm and density this long before each spike
    'view',       "strf", ...           % "strf" | "rtf" (ripple transfer function) | "crh" (conditioned response histogram, a DMR's)
    'showSig',    false, ...            % view "strf": the significant pixels only (else every pixel, the significant ones outlined)
    'contour',    true, ...             % view "strf": outline the significant pixels
    'crhScale',   "count", ...          % view "crh": "count" (spikes, as the paper) | "rate" (spikes per s the stimulus spent in the bin)
    'stats',      true, ...             % the statistics in the panel's corner (spikes, rate, bTM / bRD, energy, PLI, SNR, the comparison)
    'cLim',       [], ...
    'group',      1, ...                % the set drawn (a trial group or bank item; not with stack "groups")
    'stack',      "off", ...            % "off" (one set) | "groups" (an image row per set, the first on top)
    'stackSpacing', 1.1);               % stack: the block step, x the block's height (below 1 counts as 1)
opts.legend = struct( ...
    'orientation', "auto", ...          % "auto" (horizontal when the rect is wider than tall, else vertical) | "vertical" | "horizontal"
    'align',       "center", ...        % where the legend sits in its rect when narrower: "left" | "center" | "right"
    'valign',      "middle", ...        % ... and when shorter: "top" | "middle" | "bottom"
    'columns',     0);                  % 0 = automatic (NumColumns from the rect's aspect), else that many

%   Type        Label                Short          Categories               Aligned SharesTime OneGroup MultiLayer DefaultBinding  Description
rows = {
    "raster",     "Raster",            "Raster",      "point",                 true,   true,      false,   true,      "observation",  "Spike rasters: a row per epoch, by group; events as marks on the rows or as rows of their own"
    "psth",       "PSTH",              "PSTH",        "point",                 true,   true,      false,   true,      "observation",  "Peri-event firing rate, groups overlaid (or a heat map, a row per group); events as latency lines or as a PSTH of their own"
    "continuous", "Continuous signal", "Continuous",  "continuous",            true,   true,      false,   true,      "observation",  "The epochs' mean of LFP / MUA / SPIKE / AUX channels or CSD points, with an error band"
    "heatmap",    "Heat map",          "Heatmap",     ["point" "continuous"],  true,   true,      true,    false,     "fixed",        "Units or channels by time in color, one trial group"
    "waveforms",  "Unit waveforms",    "Waveforms",   "unit",                  false,  false,     false,   false,     "observation",  "A unit's mean waveform and a sample of its spikes"
    "probemap",   "Probe map",         "ProbeMap",    "unit",                  false,  false,     false,   false,     "fixed",        "The units' rates or spikes drawn on the units (or their waveforms), or the units per site on the probe sites"
    "corrmap",    "Unit correlation",  "Correlation", "unit",                  true,   false,     true,    false,     "fixed",        "Pairwise correlation of the units' per-epoch rates, one trial group"
    "rate",       "Firing rate",       "Rate",        "point",                 true,   false,     false,   true,      "observation",  "Each epoch window's firing rate per trial group: bars, boxes or points"
    "tuning",     "Tuning curve",      "Tuning",      "point",                 true,   false,     false,   true,      "observation",  "Firing rate against a trial parameter, one curve per series"
    "spectrum",   "Power spectrum",    "Spectrum",    ["point" "continuous"],  true,   false,     false,   true,      "observation",  "Multitaper power spectra (Chronux) of channels or spike trains over the epochs, groups overlaid"
    "spectrogram", "Spectrogram",      "Spectrogram", ["continuous" "point"],  true,   true,      true,    false,     "observation",  "A channel's or a unit's multitaper power over time from the event and frequency (Chronux), one trial group"
    "coherence",  "Coherence",         "Coherence",   ["point" "continuous"],  true,   false,     false,   true,      "observation",  "Multitaper coherence (Chronux) of a seed layer with a partner layer: field-field, spike-field or unit-unit"
    "itpc",       "Phase coherence (ITPC)", "ITPC",   "continuous",            true,   false,     false,   false,     "observation",  "Inter-trial phase coherence of a channel over the epochs: how alike each frequency's phase is from trial to trial, by frequency or over time (a coherogram)"
    "eventTrace", "Event traces",      "EventTraces", "point",                 true,   true,      false,   true,      "fixed",        "Digital or derived lines as a logic analyzer shows them: a row per line, a bar (or a level) from each onset to its offset, epochs overlaid or a sub-row each"
    "trialDist",  "Trial distribution", "Dist",       "trial",                 false,  false,     false,   true,      "fixed",        "One value per trial (a delay, duration, count or parameter) by category: swarm, box, violin, points or a line, with group tests"
    "trialHist",  "Trial histogram",   "Hist",        "trial",                 false,  false,     false,   true,      "fixed",        "The distribution of one value per trial: bars, an outline or the cumulative distribution, per series"
    "trialScatter", "Trial scatter",   "Scatter",     "trial",                 false,  false,     false,   true,      "fixed",        "One value per trial against another, per series: points, fits and correlations, marginal histograms"
    "strf",       "STRF (TORC / DMR)", "STRF",        "point",                 true,   false,     true,    false,     "observation",  "Spectrotemporal receptive field from TORC or dynamic moving ripple stimuli (stimgen): the STRF, its ripple transfer function or conditioned response histogram"
    "legend",    "Legend",            "Legend",      string.empty(1, 0),      false,  false,     false,   false,     "",             "The figure's legend in a panel of its own"
    };
n = size(rows, 1);
Type = strings(n, 1); Label = strings(n, 1); Short = strings(n, 1); DefaultBinding = strings(n, 1); Description = strings(n, 1);
Categories = cell(n, 1); DefaultOptions = cell(n, 1);
Aligned = false(n, 1); SharesTime = false(n, 1); OneGroup = false(n, 1); MultiLayer = false(n, 1);
for k = 1:n
    Type(k) = rows{k, 1};
    Label(k) = rows{k, 2};
    Short(k) = rows{k, 3};
    Categories{k} = rows{k, 4};
    Aligned(k) = rows{k, 5};
    SharesTime(k) = rows{k, 6};
    OneGroup(k) = rows{k, 7};
    MultiLayer(k) = rows{k, 8};
    DefaultBinding(k) = rows{k, 9};
    Description(k) = rows{k, 10};
    DefaultOptions{k} = opts.(Type(k));
end
T = table(Type, Label, Short, Categories, Aligned, SharesTime, OneGroup, MultiLayer, DefaultBinding, Description, DefaultOptions);
cached = T;
end
