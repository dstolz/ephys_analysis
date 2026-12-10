function s = defaults(section)
%defaults  Default settings of one analysis-config section (config version 2).
%   S = EphysAnalysisConfig.defaults(SECTION) is the single source of truth
%   for field names, types and shapes: normalizeSection coerces every
%   assigned value to match them, and eventRef / epochWindow /
%   trialSelection / selectUnits / renderFigure fill what a caller leaves
%   out from here. (Version 1's Plot, SessionPlot and Aux sections live on
%   only to migrate a version-1 file: private/legacyPlotDefaults.)
%
%   Config sections   Source, Defaults, Export, Report, Figure (one entry
%                     of Figures)
%   Building blocks   EventRef, SequenceStep (one step of an EventRef's
%                     sequence), EpochWindow, TrialSelection, UnitSelection,
%                     Style, ErrorBand (an error band's look: a panel's
%                     options.band), Auroc, Waveform, Latency (a figure's
%                     first-spike latency and response onset: how they are
%                     found, once for all its panels), FirstSpike (a
%                     raster's first-spike latency marks: their look),
%                     LatencyBox (a PSTH's box plot of the first-spike
%                     latencies: its look), Note, Overlay (one
%                     entry of a panel's overlays), EventMark (an events
%                     layer's event: an EventRef and its mark's look),
%                     TrialMeasure (a trials layer's measure: one number
%                     per trial from its events or a trial parameter);
%                     a figure's Observe (what it is drawn for),
%                     FigureSessions (drawn across datasets), FigureProbe
%                     (laid out on the probe), Panel (one entry
%                     of its panels; options from panelTypes) and Layer
%                     (one entry of a panel's layers)
%
%   Each section is built once and kept: it is made of constants alone,
%   and normalizing a figure asks for its sections hundreds of times.
%   (A struct is a value: a caller that changes the one it gets changes
%   its copy, never the kept one.)
%
%   See also EphysAnalysisConfig, EphysAnalysisConfig.normalizeSection.

arguments
    section (1,1) string
end

persistent cache   % section -> its defaults, built on first use (pure: constants and other sections only)
if isempty(cache); cache = containers.Map('KeyType', 'char', 'ValueType', 'any'); end
key = char(section);
if isKey(cache, key)
    s = cache(key);
    return
end
s = build(section);
cache(key) = s;
end


function s = build(section)
%build  The defaults of SECTION, made anew (defaults keeps them).
switch section
    case "Source"
        s = struct( ...
            'Mode',        "project", ...           % "project" (a pipeline project root) | "folders"
            'Root',        "", ...                  % project root (Mode "project")
            'OutputRoot',  "", ...                  % "" = outputs next to each recording
            'NamePattern', EphysDataset.DefaultNamePattern, ...
            'Recordings',  "concatenate", ...       % Open Ephys sessions with several recordings: "concatenate" | "separate" | "single" (the pipeline config's Acquisition.OpenEphys.Recordings)
            'Downsample',  downsampleDefaults(), ... % the rate (Hz) each signal is brought to before any figure reads it; [] = the rate on file (selectChannels' Rate: anti-aliased, resampleSignal)
            'SignalFilter', signalFilterDefaults(), ... % the filter each signal is read through by every figure, the whole recording before the epochs are cut (a SignalFilter each; enabled false = none; selectChannels' Filter)
            'Selection',   "all", ...               % "all" | "list"
            'Datasets',    string.empty(1,0), ...   % when "list": root-relative keys (Mode "project"), the folders to run (Mode "folders")
            'Folders',     string.empty(1,0), ...   % output folders (Mode "folders")
            'Filter',      struct( ...              % the analysis app's Data tab filter (which rows show; never what runs): datasetFilter's options, "" = off
                'Subjects',        "", ...          % comma-separated, * ? wildcards
                'ExcludeSubjects', "", ...
                'Tags',            "", ...          % comma-separated
                'TagMode',         "any", ...       % "any" | "all" of Tags
                'ExcludeTags',     "", ...
                'Search',          ""));            % words that must all appear in the name, key, subject or tags

    case "Defaults"
        s = struct( ...
            'EventRef',  EphysAnalysisConfig.defaults("EventRef"), ...
            'Window',    EphysAnalysisConfig.defaults("EpochWindow"), ...
            'Selection', EphysAnalysisConfig.defaults("TrialSelection"));

    case "EventRef"
        s = struct( ...
            'line',           "Stim", ...      % digital line; "Trial" = the paired trial line
            'edge',           "onset", ...     % "onset" | "offset"
            'which',          "first", ...     % "first" | "last" | "all" | "nth"
            'n',              1, ...           % which = "nth"
            'scope',          "auto", ...      % "trial" | "recording" | "auto" (trial when paired)
            'minDurationSec', 0, ...           % keep intervals at least this long
            'maxDurationSec', Inf, ...         % ... and at most this long
            'stitchGapSec',   0, ...           % intervals at most this far apart become one (0: none; cleanIntervals)
            'refractorySec',  0, ...           % an interval starting less than this after the one before ends is dropped (0: none)
            'timeRange',      [-Inf Inf], ...  % s from trial onset (trial scope) or recording start
            'offsetSec',      0, ...           % added to every event time
            'offsetParam',    "", ...          % "" | a trial parameter: its value on the event's trial is added too (e.g. RespLatency)
            'offsetParamUnit', "ms", ...       % offsetParam's unit: "ms" | "s"
            'sequence',       repmat(EphysAnalysisConfig.defaults("SequenceStep"), 1, 0), ...  % steps that must (or must not) follow each event (followSequence)
            'alignStep',      Inf);            % the step aligned to: 0 = the line's own event, k = sequence(k), Inf = the last "followedBy" step

    case "SequenceStep"
        % one step of an EventRef's sequence: an event that must (or must not) follow the one before
        s = struct( ...
            'relation',       "followedBy", ... % "followedBy" | "notFollowedBy"
            'line',           "", ...          % digital line; "Trial" = the paired trial line
            'edge',           "onset", ...     % "onset" | "offset"
            'n',              1, ...           % followedBy: the nth such event after the one before
            'maxGapSec',      Inf, ...         % at most this long after the event before (never past the next trial's onset)
            'minDurationSec', 0, ...           % count intervals at least this long
            'maxDurationSec', Inf, ...         % ... and at most this long
            'stitchGapSec',   0, ...           % the step's intervals at most this far apart become one (0: none)
            'refractorySec',  0);              % one starting less than this after the one before ends is dropped (0: none)

    case "EpochWindow"
        s = struct( ...
            'mode', "fixed", ...   % "fixed": [t0+pre, t0+post]; "between": [t0+pre, t1+post]
            'pre',  -1, ...
            'post', 1, ...
            'stop', []);           % [] or an EventRef: the event that ends each epoch (t1)

    case "TrialSelection"
        s = struct( ...
            'filter',       "", ...                 % expression over the trials table
            'response',     string.empty(1,0), ...  % any of respCodeBits' words
            'pairingFlags', "ok", ...               % PairingFlag values kept ([] = all)
            'trials',       [], ...                 % explicit trial rows ([] = all)
            'groupBy',      string.empty(1,0), ...  % 0-2 trial parameters
            'groupOrder',   "ascending", ...        % "ascending" | "descending" | "appearance"
            'maxGroups',    100, ...
            'excludeArtifacts', true, ...           % drop the epochs that touch an artifact period
            'minArtifactSec',   0);                 % ... one at least this long (shorter periods do not count)

    case "UnitSelection"
        s = struct( ...
            'source',   "units", ...            % "units" (sorted) | "detected" (threshold, per channel)
            'classes',  ["su" "mua"], ...       % sorted-unit classes kept ([] = all)
            'groups',   string.empty(1,0), ...  % phy groups kept ([] = all)
            'ids',      [], ...                 % unit ids kept ([] = all)
            'channels', [], ...                 % 1-based recording channels kept ([] = all)
            'shanks',   [], ...                 % shanks kept ([] = all)
            'maxUnits', Inf, ...
            'merge',    mergeDefaults(), ...    % source "detected": join the channels of neighboring sites that hold one neuron's spikes (groupDetected)
            'quality',  qualityDefaults(), ...  % keep the sorted units that meet good-unit criteria (unitQualityPass)
            'response', responseDefaults());    % keep the units that respond to the event (responseStats)

    case "Style"
        s = struct( ...
            'LineWidth',    1.2, ...
            'ShowStop',     true, ...
            'ShowZeroLine', true, ...
            'ShowArtifactNote', true, ...       % a note under the title when drawn epochs touch an artifact period (excludeArtifacts off)
            'Colormap',     "lines", ...    % group colors: "lines" keeps selectTrials' colors; a colormap function; or one color ("black", "#1f77b4")
            'HeatColormap', "", ...         % heatmap / probe map / corrmap colors ("" = parula; blueWhiteRed for corrmap)
            'FontSize',     9, ...
            'SiteSize',     8, ...          % probe map: site marker size (points)
            'YLim',        [], ...
            'XLim',         [], ...
            'CLim',         [], ...
            'Grid',         true, ...
            'Legend',       true, ...
            'LegendLocation',    "auto", ...  % "auto" (the figure's legend panel when it has one, else floating in the largest free space when the legend fits there, else inside the first panel) | "inside" (in the first panel) | "none"; never shrinks a plot area
            'LegendOrientation', "auto", ...  % inside or floating: "auto" (vertical) | "vertical" | "horizontal" (a legend panel has its own options.orientation)
            'LegendBox',         false, ...   % the legend's outline and background
            'SortDepth',   true, ...       % units / channels: top of the probe first (probe y)
            'SortShank',    false, ...      % ... grouped by shank first (depth then orders within a shank)
            'LabelDepth',   false, ...      % append the probe depth (y, µm) to unit / channel labels
            'LabelShank',   false, ...      % append the shank to unit / channel labels
            'MaxTiles',     16, ...         % tiles per page in grid layouts
            'TileSpacing',  "compact", ...  % space between the tiles of a grid: "loose" | "compact" | "tight" | "none"
            'StackSpacing', NaN);           % evoked "stack" offset (NaN = automatic)

    case "ErrorBand"
        % an error band's look (errorPatch): a panel's options.band (psth, continuous, spectrum, coherence,
        % waveforms, probemap), or a renderer's Band (renderWaveforms, renderProbeMap, renderChronux, renderPopulation)
        s = struct( ...
            'faceColor', "", ...            % "" = the trace's color; or a color
            'faceAlpha', NaN, ...           % NaN = opaque, the trace's color paled towards the ground; 0-1 = that opacity
            'edgeColor', "none", ...        % "none" | "auto" (the face color) | a color
            'edgeStyle', "-", ...           % the edge's line style ("-" | "--" | ":" | "-.")
            'edgeWidth', 0.5);              % the edge's width, points

    case "Auroc"
        % a psth / heatmap panel's baseline Mode "auroc" (aurocCurves; spikePSTH's Auroc)
        s = struct( ...
            'method',           "psth", ...      % "psth": the trial-averaged PSTH's bins (the paper) | "epochs": each epoch's count
            'windows',          "tiled", ...     % "tiled": back to back, edged at the event | "sliding": one every stepSec
            'windowSec',        0.1, ...         % the auROC window: a whole number of bins
            'stepSec',          0.01, ...        % sliding: the step, a whole number of bins
            'modulationWindow', [0 0.5], ...     % s from the event: the windows inside it decide each unit's call
            'cutoff',           "ci", ...        % "ci" (the paper's 95% CI) | "fixed" (threshold) | "shuffle" (the 1 - alpha quantile of the shuffled phasic modulation) | "test" (a p per unit) | "none"
            'threshold',        0.1, ...         % fixed: modulated when |mean auROC - 0.5| is above this
            'test',             "bootstrap", ... % test: "bootstrap" (epochs) | "ranksum" | "shuffle" (circular time shift)
            'nResamples',       1000, ...        % bootstrap / shuffle (the test, or the shuffle cutoff)
            'correction',       "bh", ...        % test: over the units and groups (pAdjust)
            'alpha',            0.05, ...        % test: modulated when the adjusted p is at most alpha; shuffle: the cutoff is the 1 - alpha quantile
            'marks',            true, ...        % draw each unit's call (PSTH titles, heatmap rows)
            'modulatedOnly',    false);          % keep only the units modulated in some group

    case "Waveform"
        % a panel's unit waveform (the figure editor's Waveform section): an inset in a raster / psth / rate / tuning
        % panel (EphysAnalysisConfig.WaveformInsetTypes; unitWaveforms, waveformInset), or a waveforms panel's own
        % (renderWaveforms: location and box unused; width and height size its probe glyphs), or a probe map's units
        % drawn as glyphs (renderProbeMap; "off" = a circle per unit)
        s = struct( ...
            'mode',      "off", ...         % "off" | "mean" | "subsample" (individual spikes) | "both" (the mean over the spikes) | "template" (a sorted unit's template, no spikes read)
            'band',      "off", ...         % the mean's error band: "off" | "std" (the SD of the spikes the mean is over) | "sem" (none on a template)
            'maxSpikes', 100, ...           % the individual spikes: per unit, at random (the same each time); a sorted unit's mean is over them
            'timeMs',    [], ...            % x: the span drawn, [from to] ms from the spike (-Inf / Inf: the cut's edge); [] = the whole cut
            'width',     1, ...             % x: an inset's width, 1 = a third of the tile's (at most 3); a probe glyph's, 1 = its default
            'ampScale',  "unit", ...        % y: "unit" (each fills its box / tile / glyph) | "common" (one scale for the units drawn together) | "fixed" (ampLim)
            'ampLim',    [], ...            % y, ampScale "fixed": [lo hi] in the waveform's units (unitWaveforms' units: uV for most)
            'height',    1, ...             % y: an inset's height, 1 = a third of the tile's (at most 3); a probe glyph's, 1 = its default
            'location',  "northeast", ...   % an inset's compass point of the tile: north, south, east, west, northeast, northwest, southeast, southwest
            'box',       true, ...          % an inset's outline and pale ground (false: the waveform alone)
            'showPP',    true, ...          % the mean's peak-to-peak amplitude in the label
            'showCount', false, ...         % the unit's total spike count, in the label
            'showSites', true, ...          % waveforms panel, probe layout: the probe's sites behind the waveforms
            'showNames', false);            % waveforms panel, probe layout: each unit's name beside its waveform

    case "Latency"
        % a figure's first-spike latency (each epoch's: firstSpikeLatency) and response onset (each unit's, by CUSUM:
        % responseOnset), found once per unit and alignment for every panel that reads them (figureLatencies): a raster's
        % marks and latency sort, a PSTH's latency box plot, a heat map of trials' latency sort, the onset lines
        s = struct( ...
            'method',          "first", ...     % per trial: "first" (the first spike in the window) | "surprise" (the first burst's first spike, Poisson surprise: Legendy & Salcman 1985) | "poisson" (the first spike whose count since the window's start is improbable at the baseline rate: Chase & Young 2007)
            'minSec',          0, ...           % the window searched: the earliest latency (and onset), s from the event (included)
            'maxSec',          Inf, ...         % the latest, s (included; Inf = each panel's window's end)
            'baseline',        "pre", ...       % the baseline rate's window: "pre" (the window's part before the event) | "window" (baselineWindow)
            'baselineWindow',  [-0.1 0], ...    % baseline "window": [lo hi] s from the event
            'baselineRate',    "unit", ...      % "surprise" / "poisson": "unit" (every epoch's baseline counted together) | "trial" (each epoch's own)
            'alpha',           0.01, ...        % "poisson": the count's improbability, P(N >= k) below it
            'surprise',        3, ...           % "surprise": the least surprise of a burst, -log10 P
            'minSpikes',       3, ...           % "surprise": the fewest spikes a burst starts with (at least 2)
            'cusumBinSec',     0.002, ...       % the onset: the PSTH's bins, s
            'cusumThreshold',  5, ...           % the onset: the CUSUM's threshold, baseline SDs
            'cusumDrift',      1, ...           % the onset: the allowance each bin takes off, baseline SDs (0: the plain excess)
            'cusumSustainSec', 0.005, ...       % the onset: how long the CUSUM stays over the threshold and rising, s
            'cusumDirection',  "up", ...        % the onset: "up" (the rate rises) | "down" (it falls) | "both" (either)
            'cusumGate',       "evoked", ...    % the onset: "evoked" (kept only for a unit that responds: a signed rank test of the epochs' rates, search window against baseline) | "none"
            'cusumGateAlpha',  0.05);           % the onset, gate "evoked": the test's p value

    case "FirstSpike"
        % a raster panel's first-spike latency marks: a mark on each epoch's first spike (the figure's latency block finds it:
        % figureLatencies; rasterInto draws it)
        s = struct( ...
            'enabled', false, ...           % mark each epoch's first spike
            'marker',  "o", ...             % a line marker (PlotAesthetics' list: o, square, diamond, ^, v, |, ...)
            'size',    5, ...               % marker size, points
            'color',   "groups", ...        % "groups" (each trial group's color) | a color name or hex code
            'filled',  false);              % a filled marker (false: its outline only, the tick showing through)

    case "LatencyBox"
        % a PSTH panel's box plot of the first-spike latencies (the figure's latency block finds them: figureLatencies;
        % drawPsthPanel): a box per trial group in a band of its own above the traces (a stacked PSTH: in each row, above its trace)
        s = struct( ...
            'enabled',       false, ...     % draw the box plot
            'color',         "groups", ...  % "groups" (each trial group's color) | a color name or hex code
            'lineStyle',     "-", ...       % the box's outline and whiskers: "-" | "--" | ":" | "-."
            'lineWidth',     1, ...         % points
            'boxHeight',     0.1, ...       % each box's lane, a share of the PSTH's height (0.02 to 0.5)
            'fillAlpha',     0.3, ...       % the box's fill opacity 0-1 (0: an outline)
            'outlierMarker', "o", ...       % the outliers' marker (PlotAesthetics' list; "none": not drawn)
            'outlierSize',   3);            % points

    case "Note"
        % a panel's descriptive text (drawNote): one block of text, placed in or beside the panel ("the plot" below)
        s = struct( ...
            'text',       "", ...           % the words; new lines break the lines ("" = no note)
            'placement',  "below", ...      % outside the plot: below | above | right | left; over it: northwest | north | northeast | west | center | east | southwest | south | southeast; or custom (x, y)
            'x',          0.5, ...          % custom: the anchor point, 0-1 across the plot (0 = left edge)
            'y',          0.5, ...          % custom: 0-1 up the plot (0 = bottom edge)
            'align',      "left", ...       % the text's horizontal alignment: left | center | right (below / above: where it sits across the plot)
            'valign',     "middle", ...     % vertical alignment: top | middle | bottom (right / left: where it sits up the plot)
            'rotation',   0, ...            % degrees, counter-clockwise
            'fontName',   "", ...           % "" = the design's / the plot's font
            'fontSize',   NaN, ...          % points (NaN = the plot's font size)
            'bold',       false, ...
            'italic',     false, ...
            'color',      "", ...           % "" = the design's text color; or a name / #rrggbb
            'background', "", ...           % "" = none; or a name / #rrggbb behind the text
            'box',        false, ...        % an outline round the text
            'interpreter', "none");         % "none" (as typed) | "tex" (\mu, x^2, x_i, \bf)

    case "EventMark"
        % an events layer's event (Layer.event): an event reference -- usually which "all", often with a sequence --
        % whose events are marked on each raster row (epochEvents), or drawn as latency lines or a train, and its look
        s = EphysAnalysisConfig.defaults("EventRef");
        s.which = "all";                % every event in the epoch's window ...
        s.scope = "recording";          % ... in the trials or between them
        s.marker = "diamond";           % a line marker (PlotAesthetics' list: o, square, diamond, ^, v, |, ...)
        s.size = 4;                     % marker size, points
        s.color = "";                   % "" = the mark's automatic color (rasterMarkColor); or a name / #rrggbb
        s.spanStyle = "-";              % eventsAs "span": the onset-to-offset line's style ("-" | "--" | ":" | "-.")
        s.spanWidth = 1.5;              % ... its width, points
        s.spanAlpha = 1;                % ... its opacity 0-1

    case "TrialMeasure"
        % a trials layer's measure (Layer.measure, a scatter's Layer.xMeasure): one number per trial from the trial's
        % events (A = from, B = to) or from a trial parameter (trialMeasure computes it, trialMeasureLabel names it)
        to = EphysAnalysisConfig.defaults("EventRef");
        to.line = "Trial";
        to.edge = "offset";
        s = struct( ...
            'kind',      "delay", ...       % "delay" (A to B) | "duration" (A's interval, onset to offset) | "count" (B events after A) | "param" (a trial parameter)
            'from',      EphysAnalysisConfig.defaults("EventRef"), ...   % A: which / n / sequence / shifts pick it in each trial
            'to',        to, ...            % B (delay, count): which "first" | "last" | "nth" | "all" (all: a value per B, several per trial)
            'direction', "after", ...       % delay: "after" (the first B at or after A) | "before" (the last B at or before A: negative values)
            'maxGapSec', Inf, ...           % delay: |B - A| above this is dropped (and counted); count: the window ends at A + maxGapSec at the latest
            'param',     "", ...            % kind "param": the numeric trial parameter
            'unit',      "ms", ...          % delay, duration: "ms" | "s" (count: none; param: as recorded)
            'label',     "");               % "" = automatic (trialMeasureLabel)

    case "Overlay"
        % one graphic drawn on a panel's axes in data units (drawOverlays): a line across the axis, or a semitransparent
        % patch between two values; a panel holds any number of them (Panel.overlays), each with its own look
        s = struct( ...
            'name',      "", ...            % what the list and the aesthetics editor call it ("" = "Overlay <n>")
            'enabled',   true, ...          % unticked, it stays in the config but is not drawn
            'shape',     "line", ...        % "line" | "region" (a patch between from and to)
            'axis',      "x", ...           % "x": a vertical line, or a patch between two x values | "y": a horizontal line / a patch between two y values
            'value',     0, ...             % line: where it crosses the axis (data units)
            'from',      0, ...             % region: one edge (data units)
            'to',        0.1, ...           % region: the other edge
            'panel',     "all", ...         % always "all": a panel's overlays go on its own axes (normalizePanel)
            'layer',     "over", ...        % "over" | "under" the panel's data
            'color',     "#d62728", ...     % line: color (a name or #rrggbb)
            'alpha',     1, ...             % line: opacity 0-1
            'lineStyle', "--", ...          % line, and a region's outline: "-" | "--" | ":" | "-."
            'lineWidth', 1.5, ...           % line, and a region's outline: points
            'faceColor', "#808080", ...     % region: fill color (a name or #rrggbb)
            'faceAlpha', 0.25, ...          % region: fill opacity 0-1
            'edgeColor', "none");           % region: outline color ("none" = no outline)

    case "Export"
        s = struct( ...
            'Enabled',         true, ...
            'Formats',         ["png" "svg"], ...                     % any of png, eps, svg, pdf
            'Folder',          "{OutputRoot}" + filesep + "analysis", ...   % the report's folder too: every dataset's files beside it ({Name}_ keeps them apart)
            'FilenamePattern', "{Name}_{Plot}", ...                   % tokens: Name Plot Kind Group Unit Index Date
            'Dpi',             150, ...
            'FigureSizeCm',    [18 12], ...
            'Overwrite',       true, ...
            'SessionsFolder',  "{OutputRoot}" + filesep + "analysis" + filesep + "sessions", ...   % session figures' files (one folder for every dataset: {OutputFolder} is the first dataset's)
            'Data',            struct( ...                            % session figures' data files (.mat); Overwrite applies
                'Enabled',         false, ...
                'Folder',          "{OutputRoot}" + filesep + "analysis" + filesep + "data", ...
                'FilenamePattern', "{Name}_{Plot}", ...               % {Name} = "all"
                'MatVersion',      "-v7.3"));                         % "-v7.3" | "-v7"

    case "Report"
        s = struct( ...
            'Enabled',           true, ...
            'Format',            "html", ...    % "html" | "pdf" | "both"
            'Title',             "{Name}", ...      % {Name} = the config's name, {Date} = today
            'Folder',            "{OutputRoot}" + filesep + "analysis", ...
            'FileName',          "analysis_report", ...
            'PerDataset',        false, ...     % one report per dataset (Folder may use {OutputFolder})
            'Order',             "figure", ...  % within a dataset: "figure" (a figure's observations together) | "unit" (an observation's figures together)
            'FiguresPerPage',    1, ...         % figure pages on one sheet (1 = a page each, at its drawn size): PDF sheets of PageSize, HTML tiles side by side
            'PageSize',          "letter", ...  % the sheet when FiguresPerPage > 1: "letter" | "a4"
            'PageOrientation',   "auto", ...    % "auto" (whichever draws the pages larger, per sheet) | "portrait" | "landscape"
            'EmbedFormat',       "png", ...     % HTML images: "png" | "svg"
            'Dpi',               110, ...
            'IncludeSummary',    true, ...
            'IncludeParameters', true, ...
            'IncludeConfig',     true);

    case "Layer"
        % one data binding of a figure panel (Panel.layers): a source, and either the observation (the previewed /
        % generated unit or channel) or the fixed items it names
        u = EphysAnalysisConfig.defaults("UnitSelection");
        xm = EphysAnalysisConfig.defaults("TrialMeasure");
        xm.from.line = "Trial";             % a scatter's x: Trial onset -> Stim onset
        xm.to = EphysAnalysisConfig.defaults("EventRef");
        s = struct( ...
            'name',        "", ...              % legend / aesthetics label ("" = automatic: the unit label, "LFP ch 3", the event label, the measure's label)
            'enabled',     true, ...            % unticked, it stays in the config but is not drawn
            'source',      "units", ...         % one of FigureSources: units | detected | events | LFP | MUA | SPIKE | AUX | CSD | trials
            'binding',     "observation", ...   % "observation" (the observed unit / channel) | "fixed" (units / channels / event / measure); events and trials are always fixed
            'units',       rmfield(u, 'source'), ...   % fixed point / unit layers: which units (may keep several)
            'channels',    [], ...              % fixed continuous layers: the extract's columns ([] = all)
            'aggregate',   "each", ...          % several units / channels: "each" (a trace or block each) | "mean" (their mean, a band across them) | "magnitude" (a spectral panel's signal: the channels as one, their vector magnitude; aggregates())
            'event',       EphysAnalysisConfig.defaults("EventMark"), ...   % source events: the line, edge, which / scope / sequence, and the mark's look
            'eventsAs',    "marks", ...         % source events: "marks" (on raster rows; latency lines elsewhere) | "train" (the events as a spike train) | "span" (a line from each onset to its offset)
            'measure',     EphysAnalysisConfig.defaults("TrialMeasure"), ...   % source trials: the value per trial (a TrialMeasure; a scatter's y)
            'xMeasure',    xm, ...              % source trials on a trial scatter: the x value per trial (default Trial onset -> Stim onset)
            'color',       "", ...              % "" = the group's color; else a name / #rrggbb for every trace of this layer
            'lineStyle',   "");                 % "" = by layer order (- -- : -.); else one of OverlayLineStyles

    case "Panel"
        % one panel of a figure (Figure.panels): a type, its place on the page (rect), optional alignment overrides,
        % the type's options and the layers it draws; the later of two overlapping panels is drawn on top
        T = EphysAnalysisConfig.panelTypes();
        s = struct( ...
            'id',      "", ...                  % unique within the figure ("" = "<type>_<n>")
            'type',    "psth", ...              % one of panelTypes().Type
            'title',   "", ...                  % "" = automatic
            'box',     "auto", ...              % the axes' box: "auto" (the design's, and the looks remembered for the panel's kind) | "on" | "off" (these win over them)
            'xLabel',  "", ...                  % the x axis' label: "" = automatic (the type's, "Time (s)" on a time axis)
            'yLabel',  "", ...                  % the y axis' label: "" = automatic
            'xSide',   "bottom", ...            % where the x axis' ticks and label go: "bottom" | "top"
            'ySide',   "left", ...              % ... and the y axis': "left" | "right" (not a stacked PSTH's: it has one on each side)
            'xShow',   "all", ...               % what the x axis shows (PanelAxisShows): "all" (label and ticks) | "ticks" (no label) | "label" (no ticks) | "none"
            'yShow',   "all", ...               % ... and the y axis'
            'rect',    [0 0 1 1], ...           % [x y width height], normalized 0-1 of the page, origin bottom-left (as a MATLAB Position); its box (Figure.layout.boxesMean)
            'ref',     "default", ...           % "default" (the figure's) or an EventRef
            'window',  "default", ...           % "default" (the figure's) or an EpochWindow (own epochs, the figure's selection)
            'selection', "default", ...         % "default" (the figure's) or a TrialSelection (own epochs and groups: its own colors and legend)
            'layers',  repmat(EphysAnalysisConfig.defaults("Layer"), 1, 0), ...
            'options', T.DefaultOptions{T.Type == "psth"}, ...   % the type's options (panelTypes().DefaultOptions)
            'note',    EphysAnalysisConfig.defaults("Note"), ...   % descriptive text on or beside the panel (renderFigure; drawNote)
            'overlays', repmat(EphysAnalysisConfig.defaults("Overlay"), 1, 0));   % lines and patches on the panel's axes (drawOverlays; panel "all")

    case "Observe"
        % what a figure is drawn for: what Generate iterates and the preview picker lists
        u = EphysAnalysisConfig.defaults("UnitSelection");
        s = struct( ...
            'data',        "units", ...         % ObserveData: "units" (each sorted unit) | "detected" (each channel's detections) | a signal ("LFP" | "MUA" | "SPIKE" | "AUX" | "CSD": each channel of its extract, the CSD's each point) | "dataset" (one figure)
            'units',       rmfield(u, 'source'), ...   % units / detected: the filter
            'channels',    [], ...              % a signal: the extract's columns ([] = all)
            'starred',     false, ...           % true: only the starred units, channels or dataset (DatasetFavorites; a session figure: starred on any session)
            'perGroup',    false);              % true: each observation drawn once per trial group of the figure's selection (its groupBy)

    case "FigureSessions"
        % a figure drawn across several datasets (Figure.sessions): with enabled, Generate / Run draw it once over the
        % ticked (or listed) datasets, each layer's results merged across them (combineSessions), not once per dataset
        s = struct( ...
            'enabled',     false, ...               % true: a session figure
            'datasets',    "ticked", ...            % "ticked" (the run's datasets) | "list" (datasetKeys)
            'datasetKeys', string.empty(1,0), ...   % the dataset keys when "list"
            'facet',       "none", ...              % "none" | "subject" (one figure per subject)
            'series',      "session", ...           % what gets a color: "session" | "subject" | "all"
            'colorOrder',  "palette", ...           % "palette" | "sequential" (by date)
            'showMembers', false, ...               % series subject / all: each session drawn faintly under its summary
            'error',       "sem", ...               % series subject / all: the band across sessions, "sem" | "sd" | "ci95" | "none"
            'match',       "site", ...              % unit observations: "site" (the observed recording channel) | "mapping" (a cell of mappingFile)
            'mappingFile', "", ...                  % match "mapping": CSV, column cell then one per dataset key holding unit ids
            'minSessions', 1, ...                   % an observation is kept with data from at least this many sessions
            'trialGroups', "pool");                 % the figure's trial groups: "pool" | "each" (a figure each) | "combine" (line styles)

    case "FigureProbe"
        % a figure laid out on the probe (Figure.probe): with enabled, the whole figure is drawn once per unit (or
        % channel) as a small tile at its site on the probe, every tile on one page per dataset (figureProbeCompute)
        s = struct( ...
            'enabled',     false, ...               % true: a probe figure
            'layout',      "schematic", ...         % "schematic" (each shank a column, the sites in rows) | "physical" (y in proportion to the µm)
            'overlap',     "nudge", ...             % physical: "nudge" (slide apart along the shank) | "lanes" | "shrink" | "allow"
            'lanes',       2, ...                   % overlap "lanes": lanes beside each shank (whole, >= 1)
            'shanks',      [], ...                  % [] = all; else the kcoords shank numbers whose sites are laid out
            'channels',    [], ...                  % [] = all; else the recording channels (1-based) whose sites are laid out
            'depthRange',  [], ...                  % [] = all; else [lo hi] µm of probe y kept (lo < hi)
            'maxTiles',    64, ...                  % the most tiles on the page (whole, >= 1): more keep every k-th in probe order
            'maxPerSite',  3, ...                   % the most units drawn on one site (whole, >= 1): the first in probe order
            'tileWidth',   0.9, ...                 % a tile's share (0, 1] of its column band's width
            'tileHeight',  0.9, ...                 % schematic: a tile's share (0, 1] of its row's height; physical: of the median site pitch
            'tileScale',   1, ...                   % physical: multiplies the tiles' size (> 0)
            'labels',      "short", ...             % each tile's label: "short" (su12, ch 7) | "full" (the observation's label) | "none"
            'sharedY',     true, ...                % every tile's panel on one y range per panel (the union of the tiles' extents)
            'scaleTile',   true, ...                % the bottom-left tile keeps its tick and axis labels, as the page's scale
            'showSites',   true, ...                % the shank bodies and sites drawn pale behind the tiles
            'leaders',     true);                   % physical: a line from a moved tile to its site

    case "Figure"
        % one figure (Figures): one observation's panels, each placed freely on the page (Panel.rect); the preview draws
        % one observation, Generate many
        s = struct( ...
            'id',         "", ...               % unique among figures; with autoId, autoFigureId's ("" and not autoId = "figure_<n>")
            'autoId',     true, ...             % the id follows the panels and data (autoFigureId) until one of the user's own is typed
            'enabled',    true, ...
            'title',      "", ...               % "" = automatic: "<id>: <observation> - <ref label> (<n> epochs)"
            'size',       struct( ...           % the figure's page when exported (figureExportSize), and the preview's shape
                'source',     "export", ...     % "export" (the Export section's FigureSizeCm) | "own" (width x height in units)
                'width',      18, ...           % own: in units
                'height',     12, ...
                'units',      "cm", ...         % "px" (at the Export dpi) | "in" | "cm"
                'lock',       false), ...       % the editor keeps the aspect ratio when one side is edited
            'observe',    EphysAnalysisConfig.defaults("Observe"), ...
            'layout',     struct( ...           % how the panels' rects are read (BoxesMeans); the rects themselves are the panels'
                'boxesMean',  "plot", ...       % "plot" (a rect is the panel's plot area; its labels are kept clear of the neighbors and the page edge) | "outer" (a rect encloses the panel with its labels)
                'padding',    0.15), ...        % cm: the clear space between a panel's labels and its neighbors or the page edge (outer: between the rect's edge and the labels); two panels put flush stay flush
            'panels',     repmat(EphysAnalysisConfig.defaults("Panel"), 1, 0), ...
            'ref',        "default", ...        % "default" (Defaults.EventRef) or an EventRef
            'window',     "default", ...        % "default" (Defaults.Window) or an EpochWindow
            'selection',  "default", ...        % "default" (Defaults.Selection) or a TrialSelection
            'sessions',   EphysAnalysisConfig.defaults("FigureSessions"), ...   % drawn across datasets (enabled) instead of per dataset
            'probe',      EphysAnalysisConfig.defaults("FigureProbe"), ...   % laid out on the probe (enabled): a tile per unit or channel, a page per dataset
            'latency',    EphysAnalysisConfig.defaults("Latency"), ...   % how the first-spike latencies and response onsets its panels read are found
            'style',      EphysAnalysisConfig.defaults("Style"), ...   % YLim / CLim / MaxTiles / TileSpacing unused (panel options, the panels' rects)
            'aesthetics', PlotAesthetics.emptyRules());

    otherwise
        error('EphysAnalysisConfig:BadSection', 'Unknown section "%s".', section);
end
end


function d = downsampleDefaults()
%downsampleDefaults  Source.Downsample: a field per signal (DatasetOutputs.SignalTypes), each [] (the rate on file).
d = struct();
for s = DatasetOutputs.SignalTypes
    d.(s) = [];
end
end


function d = signalFilterDefaults()
%signalFilterDefaults  Source.SignalFilter: a field per signal (DatasetOutputs.SignalTypes), each SignalFilter.defaults() (off).
d = struct();
for s = DatasetOutputs.SignalTypes
    d.(s) = SignalFilter.defaults();
end
end


function m = mergeDefaults()
%mergeDefaults  UnitSelection.merge: off; groupDetected's settings.
m = struct( ...
    'enabled',      false, ...
    'radiusUm',     50, ...        % sites this close on the probe can hold one neuron
    'refractoryMs', 1.5, ...       % no two spikes of one neuron are closer: the gap that joins two channels
    'flankMs',      [5 30], ...    % the lags (ms) that give the count a gap is compared with
    'minExpected',  20, ...        % fewest events expected in the gap to test a pair
    'maxRatio',     0.25, ...      % a pair joins when its gap holds at most this share of the expected events
    'alpha',        0.001);        % ... and the Poisson p of that is at most this
end


function q = qualityDefaults()
%qualityDefaults  UnitSelection.quality: off, with unitQualityCriteria's thresholds.
q = struct('enabled', false);
c = unitQualityCriteria();
for f = string(fieldnames(c)).'
    q.(f) = c.(f);
end
end


function r = responseDefaults()
%responseDefaults  UnitSelection.response: off; the tests of responseStats.
r = struct( ...
    'enabled',    false, ...
    'test',       "evoked", ...   % "evoked" (response vs baseline, signrank) | "tuning" (across param's levels, kruskalwallis) | "either" | "both" | "auroc" (aurocCurves)
    'baseline',   [-0.2 0], ...   % s from the event
    'window',     [0 0.2], ...    % the response window, s from the event
    'param',      "", ...         % the trial parameter of the tuning test
    'direction',  "any", ...      % evoked: "any" | "excited" | "suppressed"
    'correction', "bh", ...       % over the units tested: "bh" | "holm" | "bonferroni" | "none" (pAdjust)
    'alpha',      0.05, ...       % a unit passes when its adjusted p is at most alpha
    'auroc',      aurocTestDefaults());   % test "auroc": window = the modulation window; correction and alpha above
end


function a = aurocTestDefaults()
%aurocTestDefaults  UnitSelection.response.auroc: Auroc's settings of the auROC itself and its call, and its own bins.
a = EphysAnalysisConfig.defaults("Auroc");
a = rmfield(a, ["modulationWindow" "correction" "alpha" "marks" "modulatedOnly"]);
a.binSec = 0.01;   % the bins counted (the panel's own bins are not used)
end
