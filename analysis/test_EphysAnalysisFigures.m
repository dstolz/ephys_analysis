function test_EphysAnalysisFigures(opts)
%test_EphysAnalysisFigures  Verification suite for the analysis config's figures.
%   Config sections (1-6): the defaults of Figure (its layout) / Panel
%   (its rect) / Layer / Observe and the constants (BoxesMeans,
%   RectUnits, RectTol); panelTypes (the legend panel type too),
%   sourceCategories, categoryOf, observeKind, followedData and
%   defaultLayer; addFigure's templates (rasterPsth's flush halves), ids
%   (in reading order) and the data each observes; figureFor's resolution
%   (Defaults, panel overrides, sharesTime, units.source, the observe kind,
%   options completed and re-seeded on a type change); a JSON round trip
%   with every panel type at rects of their own, a layout of its own, an
%   events layer with a sequence,
%   fixed and following layers and "default" sentinels, a cell Figures
%   from jsondecode, unknown fields in LoadWarnings; panel placement
%   (placePanel in the free space, beside an anchor, at a rect, the first
%   panel; removePanel; placeBlock's mapping, ids and Alignment;
%   freeRect, rectOverlaps, panelOrder, orderPanel; figureNeighbors,
%   figureRectConvert and figureAlign);
%   DuplicateFigureId / DuplicatePanelId; every validate rule of the
%   Figures section ("No figure is enabled." when none is), the style's
%   messages (checkStyle); a panel's text note and overlays (defaults, an
%   overlay's panel always "all", a JSON round trip, the validate rules
%   at the panel's fields).
%   Compute (7), on makeAnalysisFixture's "clean" dataset:
%   figureObservations (the filter's units in probe order, a tightened
%   filter, the LFP channels of a continuous figure, one row for a dataset
%   figure); computeFigure of the raster + PSTH figure (the first
%   observation by default, one unit in each layer, the PSTH equal to
%   spikePSTH's, Observation= as a row or a struct); an LFP layer
%   following the unit (its recording channel's column), a fixed AUX layer
%   with aggregate "mean" (R.layerMean) and an AUX layer following the unit
%   (skipped with its reason, in figureSkipReason too); a fixed layer of
%   three units averaged; events as marks (epochEvents) and as a train (a
%   one-unit PSTH peaking at 0 when aligned to its own line); a panel's own
%   window (its epochs, the figure's groups); a channel observation (its
%   column, the MUA column of the same channel, the units on it); a raster sorted by a
%   missing parameter skipped while the PSTH under it is computed; a
%   signal's baseline with no sample in the window skipping its layer;
%   probemap and corrmap as the compute functions give them (unitSummary +
%   probeMapValues, unitCorrelation), waveforms; PollFcn checkpoints
%   and cancel; figureCompute (no runner) equal to computeFigure, its
%   Check=; figureOutputName's names and figureCaption; a rate panel and a
%   tuning panel equal to firingRate's / tuningCurve's of the unit (the
%   tuning parameter from groupBy, else the first numeric one; a series
%   and the waveform inset; a missing parameter skipping the panel); a
%   rate layer of three units' mean (with the waveform inset read); an auROC PSTH equal to spikePSTH's;
%   a stacked PSTH; the waveforms' probe layout (a following layer to
%   ring); one observation faster than spikePSTH over every unit; the
%   first-spike latency (the figure's latency block: a PSTH with latencyBox
%   keeping the raster's rows, one latency per unit for the raster and the
%   PSTH equal to firstSpikeLatency and to the unit's own train, kept in
%   the cache: a method edit takes the latencies again and no panel, a
%   look edit nothing, an onset line the onset alone; the caption);
%   figureCompute's Reuse (the same spec: every step taken again; a look
%   edit: nothing computed; the PSTH's bins: that panel only, as from
%   scratch; another observation: its panels) and the runner's
%   FigureCache (computeFigure Reuse=true; clearSources forgets it); a
%   trial distribution panel (three trials layers: a delay equal to
%   eventLatency by trial, a count against a hand count, RespLatency of
%   the kept trials; categories the selection's TrialType groups, the
%   first series' test ranksum, the statistics shared) and its skip
%   reasons ("no line Foo", "no paired trials").
%   Render (8): figureArea (the page in its margin, the title band, the
%   area under it) and figurePlace (a labeled side at the page's edge
%   moved in by its inset and the padding, an unlabeled one not; two
%   panels apart given the room their facing labels need, split by their
%   insets; a flush pair kept flush, edges within Tol snapped together;
%   edges in line taking the largest move; "outer" boxes; overlapping
%   rects left alone; MinSize; a note band and a phase strip under the
%   title band; the panels' order not mattering; a legend panel never
%   moved); renderFigure's layout (a flush raster over a PSTH with the
%   raster's tick labels dropped, a gap keeping its labels clear, outer
%   boxes, FigureLayoutResult; the legend inside the first panel without
%   free space, floating in free space with every plot area as without
%   it, in a legend panel: vertical and centered, horizontal at its left,
%   a note in a preview only when it holds none; the title over the
%   panels, laid out again when the figure is resized); a compute and a
%   draw function for every panel type, the legend panel's too;
%   every panel type drawn by renderFigure into an axes, a uiaxes, a
%   figure, a uipanel and a grid layout, every component tagged with a
%   known role and the tiles named by panel; the title (automatic, and the
%   figure's own with the observation on the top-left panel); the artifact
%   note under it (epochs kept with an artifact period, by panel when the
%   counts differ, Style.ShowArtifactNote off); one time axis
%   down a stack (the window on every time panel, tick labels and "Time
%   (s)" at the bottom only, a panel's own window kept); one legend, each
%   group once; skipped layers' notes; events marks on a raster and as
%   latency lines and a rug on a PSTH; a stacked continuous panel of marks
%   alone; a raster of
%   five blocks keeping every block's name; a raster over a waveforms
%   panel keeping its time axis; a stacked PSTH (rows, the legend's
%   groups once, one group overlaid, a second layer in the rows), an
%   auROC PSTH (0-1, chance line, modulation window, calls; stacked too)
%   and heat map (diverging, 0-1), rate panels (bars, boxes of two
%   layers with the inset's place, size and time span, points), tuning curves (a series, the inset), the waveforms'
%   probe layout with the observed unit framed;
%   the trial panels (section 7's Stim onset -> Platform offset delay): a
%   swarm by Depth with brackets, an ECDF and a scatter with
%   marginal histograms and a linear fit among the targets above;
%   figurePlace's marginal split (and mirrored); the scatter's plot and
%   strips inside its box, flush, a share of it each, linked limits, no
%   strip tick labels, the title over the x strip, laid out again at a new
%   size, at Scale 0.5, in place with Reuse, mirrored with its axes on top
%   and right; the brackets (as many as the significant pairs, or all;
%   none overlapping on a level; over the data), testShow's corner text,
%   a log y axis, the five displays' roles and TrialRows; TrialDataExport
%   (the columns, by id, tab-separated text, a CSV round trip through
%   readtable, its errors) and the right-click items (once), a point's and
%   a bracket's data tips;
%   Editable, OnRemember and the context's redraw; the editor's colormap;
%   renderFigure Reuse (an edit of two panels draws those again, the
%   third kept with its menu, the drawing as a whole one; a title of the
%   figure's own draws every panel; an edit of text alone -- labels, a
%   panel title, the figure title -- set on the axes drawn, the drawing
%   a whole one's, the data tips and editor context following; InPlaceOnly
%   drawing nothing for a side, a title back to none drawn; new rects, a
%   new padding or boxesMean laid out in place, the lines kept; PlaceMoved
%   laying out the panel moved alone, where the whole layout puts it; a move
%   that breaks a stack drawn; panels kept by id, each against a whole
%   drawing: the bottom of a stack removed (the panel above tells the
%   time), the top-left one removed and put back (the observation's title
%   moves and leaves), the PSTH that gave the legend its groups removed,
%   down to one panel (tileTicks undone), a reorder (the handles kept, in
%   panel order), a heat map left alone in its column drawn again (its
%   color bar outside); KeptOnly; LayoutOnly dropping a panel, a legend
%   panel's index following, the next Reuse keeping the rest);
%   one observation drawn in under a second; data tips (FigureDataTips:
%   a PSTH line's rows, a raster tick's trial and group, a heat map cell's
%   and a heat map of trials' tips, a bar's rows, the chosen fields a
%   preference followed on refresh, DataTipFieldsDialog, the time they
%   add); a panel's note (below: in a
%   band of its tile; northeast: in its axes) and overlays (on its own
%   axes), their looks as rules under the figure's own; the first-spike
%   marks on their epochs' ticks (by group, descending with the groups
%   mixed, five blocks; their look and legend entry) and the PSTH's
%   latency box plot (prctile's quartiles, Tukey's whiskers, a band above
%   the traces; stacked, one box per row above its PSTH); the response
%   onset's lines (the unit's over the raster's rows, each group's across
%   the PSTH, the legend entry).
%   Spectral (9): the spectral templates and validate's rules (a coherence
%   panel's two layers, chronuxSettings' errors, a spectrogram's baseline
%   window, a coherogram of spikes and a spectrogram of units valid, a
%   spectrogram of events refused, a range spectrum's window, aggregate
%   "magnitude" where aggregates() offers it), figureFor's
%   shared time; with Chronux on the path (toolboxes/chronux, added for the
%   section; skipped with a note without it) on section 7's fixture: a
%   spectrum of the observed unit's LFP channel and of the unit, a
%   spectrogram, coherences LFP x LFP, spike-field and unit-unit, an AUX
%   magnitude (with the unit, with an LFP column at another rate, as a
%   seed with its axes, its spectrum against one computed here), a
%   spectrogram of the unit and spike coherograms (computed, drawn), the range
%   time base, the drawing (dB, a spectrogram on the raster's time axis,
%   the phase axes, every role known, a coherence in one axes), a
%   spectrogram's freqScale "log" (the same compute, each bin at its
%   frequency on rows of log10 Hz, ticks in Hz, the rows' frequencies for
%   the data tips; validate refusing another value) and the skip reason
%   with Chronux off the path.
%   Session figures (10), on makeAnalysisFixture's two datasets ("clean",
%   "late-start"): figureSessionObservations by site (each session's units
%   on the channel, minSessions) and by a mapping file (writeUnitMapping);
%   a raster + PSTH merged over both sessions (a series per session equal
%   to each session's own PSTH, every epoch), drawn with known roles and
%   "(2 sessions, n epochs)" in its title; series "all" with each session
%   a memberLine; trialGroups "combine" in line styles; a continuous
%   figure by channel; facet "subject" x trialGroups "each"; a probe map
%   skipped (and a validate error, a skip reason); events marks skipped;
%   minSessions per trial group ("each": a group one session holds is
%   skipped at 2, drawn from that session at 1); site matching with session
%   2's unit renamed and split in two on the site (plantUnits).
%   Stacks (11): stackModes (the types that stack, a continuous panel's
%   items), every stacking type's defaults, validate's stack rules and
%   Apply to all panels' (a stack a type does not take is kept); on the
%   "clean" fixture every stacking type drawn (PSTH, continuous by groups
%   and by channels, heat map, tuning; with Chronux the spectrum,
%   spectrogram, coherence and coherogram): a row per group, the first on
%   top, named on the y axis, the groups in the legend, every part a known
%   role, line rows on a yyaxis with a StackMap'd row line each, image
%   rows an image each with its color strip and one color bar (a stacked
%   spectrogram with freqScale "log": each block its bins on log10 Hz); a
%   continuous stack's traces read back through their StackMap. Y limits:
%   yLimMode on every type with yLim (YLimModes, validate, Apply to all
%   panels keeping a "fixed" mode from a panel without limits), the modes
%   on a continuous stack (auto: each row its own scale; rows: one; batch
%   without a range: as rows; fixed and batch: their range per row) and a
%   PSTH's axis, figureBatchYLim's union; a run (EphysAnalysisRunner.run)
%   of a figure with a batch panel: r.BatchYLim the union of every
%   observation's own extent, each page drawn at it, the caption and the
%   standalone script saying so.
%   One edit to other figures (12): figureEditChanges (a panel option,
%   figure settings (the layout's padding and boxesMean among them),
%   nothing for an id, title, place (rect), layer or note text,
%   one field of an own event reference), changeTargets (the panels whose
%   type takes the value, a row per figure for figure settings, the
%   targets that have it already, an alignment from the Defaults),
%   panelTakes' rules (stack, baseline, a type's own option) and
%   applyChanges to the rows picked.
%   Figure size (13): the default size, figureExportSize and newExportFigure (the
%   Export size however many panels, an own size in px at the dpi, in and cm),
%   figureSizeConvert, the suggestions and typed sizes (figureSizeParse,
%   figureSizeText), validate's size rules and a JSON round trip.
%   Scale (14), on the "clean" fixture: a raster + PSTH (a boxed note
%   below, an overlay) and a tuning curve drawn at Scale 1.5 into a panel
%   1.5 times the export page: every size of every part (fonts, lines,
%   markers, caps, the labels' fonts) 1.5 times the export's, the plot
%   areas in the same proportion to the page, the layout's padding and
%   margin in px times the scale; the scale kept on the root
%   (PlotAesthetics.drawScale), getValue and setValue speaking of the
%   exported sizes; Reuse at a scale the same as a whole drawing.
%   Probe figures (15): defaults("FigureProbe") and the Figure's probe
%   block, the constants, probeFigureIds / isProbeFigure, validate's probe
%   rules at "<figure>.probe.<field>" (each value and number rule's
%   message, a session figure or a dataset observation too, perGroup and
%   a probe inside the probe layout warning; the default block clean), a
%   JSON round trip; on the "clean" fixture figureProbeTiles (every unit
%   at its site, the counts, channels, maxPerSite, maxTiles, depthRange,
%   shanks, a channel figure, the probe map's sites), figureProbeCompute
%   (each tile figureCompute's figure of its unit, the shared steps once,
%   Reuse, an edit of the looks or the probe layout computing nothing),
%   computeProbeFigure (FigureCache, ProgressFcn, PollFcn and cancel),
%   figureSkipReason ("no probe map"), figureOutputName ({Unit} "probe"),
%   figureCaption, figureExportSize and newExportFigure (probeTileLayout's
%   rows), runDataset writing one page (Observation= ignored), plan's
%   Source "probe" and the standalone and preview scripts.
%   Probe figures (16): probeTileLayout on synthetic probes (a 4 x 8
%   probe's columns and rows, nothing overlapping, all on the page; a
%   staggered shank; level pairs of sites in one row; two units on a site
%   side by side; a tile without a position; physical "allow" overlapping,
%   "nudge" clearing in order with the moved tiles marked, "lanes",
%   "shrink"; no tile, one tile, no included site); on the "clean"
%   fixture a raster + PSTH probe figure (figureProbeCompute, its tiles
%   repeated over the 8 sites) drawn by renderProbeFigure: the tiles' axes
%   (ProbeTile, FigurePanel), inside the canvas and apart, the probe axes
%   under them, one legend and title, the scale tile's ticks, each tile's
%   panels at their rects in it, sharedY, a color bar of its own on a tile
%   of another color range, a panel's own event under the title, the
%   tile labels, a skipped tile's note, renderFigure's dispatch, a resize,
%   every component a known role, a uipanel and a grid layout, Scale 0.5,
%   the time it takes.
%   Label variables (17), on the "clean" fixture: figureLabelVariables'
%   list; figureFileName Kind="label" (unknown and TeX braces left as
%   typed); the values for a figure and a panel of its own alignment, with
%   and without F, a sequence's aligned step, PerObservation=false;
%   renderFigure filling the title, a panel's labels, note and a layer's
%   name (the top-left panel untitled under a title naming {Unit}); the
%   right-click editor's text as typed (ownLabels, typedLabel) and an
%   in-place label edit; {Group} in a per-group title; a TeX note's values
%   escaped; validate's warnings for names that are no variable; dataset
%   variables (listed with Variables=, valued from F.variables or a merged
%   figure's sessions, {var_Depth} for a built-in's name, one the dataset
%   lacks left as typed; validate's DatasetVariables=); the report's
%   heading and caption.
%   Downsampled signals (18), on the "clean" fixture: Source.Downsample's
%   defaults and save / load; validate (a bad rate; a spectrum's fpass
%   past the band a downsampled LFP keeps flat warns); figureFor's layer
%   rates; selectChannels' Rate against resampleSignal (the columns kept,
%   a rate above the one on file, refusals); a continuous LFP layer at
%   200 Hz against evokedPotential on the resampled column, its panel at
%   the rate on file not reused; a spectrum at 200 Hz against the one at
%   the rate on file (5-50 Hz); the preview script's Rate.
%   Filtered signals (19), on the "clean" fixture: Source.SignalFilter's
%   and options.filter's defaults (the five signal types, shared) and save
%   / load; figureFor's layer filters (the signal's, then the panel's);
%   selectChannels' Filter against SignalFilter.apply (kept, after Rate,
%   a filter off, a band past Nyquist refused); a continuous LFP layer
%   through a notch and theta against evokedPotential on the filtered
%   column, its unfiltered panel not reused; a ripple band at 200 Hz
%   skipped with the reason; a spectrum through theta (20-50 Hz against
%   5-7 Hz); validate's errors and warnings; the preview script's Filter.
%   The CSD as a signal (20), on two "clean" fixtures of a two-shank probe
%   (16 channels) whose Signals step derived the CSD: the iCSD spline at
%   the sites, a column per shank (fixtureC), and every 10 um between the
%   sites, a column per x, two per shank (fixtureS): selectChannels'
%   points (labels, recording channels, shank, x, y from info.CSD; at the
%   sites each its site's channel, place and label); a config saved
%   without the CSD's Downsample and SignalFilter fields loading with
%   their defaults; a heat map of the CSD, SortShank off and on (each
%   column of the CSD one block of rows from the top of the probe down,
%   read back from the image's data against the file's points, a dark line
%   between the blocks, the y axis naming them "sh0" or "sh0 x8", each
%   row's label for the data tips, limits symmetric about 0, a diverging
%   map, the color bar in µA/mm³) while an LFP heat map keeps its rows and
%   labels; its observations (column by column, "CSD ch <N>  <y> µm"); a
%   following continuous layer (its axis in µA/mm³), an LFP layer
%   following a CSD point and a CSD layer following a unit (by recording
%   channel; validate's warning); a stack of every point in that order;
%   LFP and CSD layers on one continuous panel (overlaid "Amplitude (mixed
%   units)", stacked by items each row on its own scale named with its
%   unit, by groups "mixed units", validate's warning); the magnitude
%   refused (no aggregate, validate's errors, the computes' skips); with
%   Chronux a spectrum in (µA/mm³)²/Hz; "no CSD extract" and its remedy;
%   epochMatrix and sessionData (a row per point, picked by its site's
%   channel and by shank; their values the file's Y.CSD, read with load,
%   row for row); ChronuxDataset on the CSD file; epochMatrixCSD and
%   sessionDataCSD refusing the saved CSD; the pipeline's step grid (no
%   recording channel, each point on its column's x; a heat map of four
%   blocks named by shank and x; observations by label; following layers
%   skipped with the reason; a pick by channel refused saying what to do,
%   by shank kept, the file's values).
%
%   The sections run on their own after the setup (TestSections): 1-6, 12 and 13 need
%   no data, 7, 9, 11, 14, 15, 16, 17 and 18 build the "clean" fixture once (fixtureA), 8 needs
%   7's results (declared), 10 builds its own two-dataset fixture, 20 the two CSD fixtures
%   (fixtureC, fixtureS).
%
%   Usage:  test_EphysAnalysisFigures
%           test_EphysAnalysisFigures(Sections="8")          % 8 pulls 7 in
%           run_all_tests({'test_EphysAnalysisFigures:1,2,3,4,5,6'})

arguments
    opts.Sections (1,:) string = string.empty(1, 0)
end

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'pipeline'));
addpath(repo);
addpath(genpath(fullfile(repo, 'vendor')));   % ternary, which EphysAnalysisScript calls: on the path whatever suite ran before this one

root = fullfile(tempdir, sprintf('AnaFigures_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's'));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end
    function id = errorId(fcn)
        id = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
        end
    end
    function tf = has(cfg, field, sev)
        % a Figures issue with exactly this Field and Severity
        I = cfg.validate(CheckPaths=false);
        tf = any(I.Section == "Figures" & I.Field == field & I.Severity == sev);
    end
    function I = figIssues(cfg)
        I = cfg.validate(CheckPaths=false);
        I = I(I.Section == "Figures", :);
    end
    function m = issueMessages(cfg, field)
        % the messages of the Figures issues at exactly this Field
        I = figIssues(cfg);
        m = I.Message(I.Field == field);
    end

% what a section needs from the data: makeAnalysisFixture's "clean" dataset (FX; sections 7 and 9)
% and the figures renderFigure draws into (sections 8 and 9), each made once
FX = []; cleanFixture = []; %#ok<NASGU>
    function fixtureA()
        if ~isempty(FX); return; end
        froot = string(root) + "_fixture";
        cleanFixture = onCleanup(@() rmdirQuiet(froot));
        FX = makeAnalysisFixture(froot, Scenarios="clean", NumTrials=12);
    end
% section 20's: the "clean" dataset of a two-shank probe (16 channels) with the CSD the Signals step derived, made
% once each: the iCSD spline at the sites (a column per shank, its staggered sites merged: FC), and every 10 um
% between the sites with a column per x (two per shank: FCS)
FC = []; cleanFixtureC = []; FCS = []; cleanFixtureS = []; %#ok<NASGU>
    function fixtureC()
        if ~isempty(FC); return; end
        frootC = string(root) + "_csd";
        cleanFixtureC = onCleanup(@() rmdirQuiet(frootC));
        FC = makeAnalysisFixture(frootC, Scenarios="clean", NumTrials=12, CSD=true, NumChannels=16);
    end
    function fixtureS()
        if ~isempty(FCS); return; end
        frootS = string(root) + "_csdstep";
        cleanFixtureS = onCleanup(@() rmdirQuiet(frootS));
        FCS = makeAnalysisFixture(frootS, Scenarios="clean", NumTrials=12, CSD=true, NumChannels=16, ...
            CSDGrid="step", CSDStepUm=10, CSDColumns="separate");
    end
fig = []; ufig = []; fe1 = []; closeFigs = []; %#ok<NASGU>
    function drawTargets()
        if ~isempty(fig) && isgraphics(fig); return; end
        fig = figure('Visible', 'off', 'Position', [100 100 700 800]);
        ufig = uifigure('Visible', 'off', 'Position', [100 100 700 800]);
        fe1 = figure('Visible', 'off', 'Position', [100 100 700 800]);
        closeFigs = onCleanup(@() delete([fig ufig fe1]));
    end

% section 7's oracles and counters, section 8's pixel probe, row readers and callback (nested: they
% share this function's variables, which their sections set before calling them)
    function [E, G] = epochsOf(baseline, columns)
        if nargin < 2; columns = string.empty(1, 0); end
        [E, G] = epochTable(src, D.EventRef, Window=wD, Selection=D.Selection, Baseline=baseline, Columns=columns);
    end
    function [st, m] = unitsOf(ids)
        hUnits = U0;
        if nargin > 0; hUnits.ids = ids; end
        [st, m] = selectUnits(src, hUnits, Ref=D.EventRef, Selection=D.Selection);
    end
    function [ep, on, off] = intervalsOf(line, E)
        % the oracle: every interval of the line overlapping each epoch's window, s from its event
        iv = double(src.events.(line));
        ep = zeros(0, 1); on = zeros(0, 1); off = zeros(0, 1);
        for hE = 1:height(E)
            hIn = find(iv(:, 1) <= E.tStop(hE) & iv(:, 2) >= E.tStart(hE));
            ep = [ep; repmat(hE, numel(hIn), 1)]; %#ok<AGROW>
            on = [on; iv(hIn, 1) - E.t0(hE)]; %#ok<AGROW>
            off = [off; iv(hIn, 2) - E.t0(hE)]; %#ok<AGROW>
        end
    end
    function countPoll()
        nPolls = nPolls + 1;
    end
    function countCheck()
        nChk = nChk + 1;
    end
    function px = rasterPixel(xv, yv)   % the pixel at data x XV, and fraction YV down the raster's box
        xl = xlim(axV);
        fpx = getpixelposition(fig);   % boxV is in the figure's pixels, the image scaled by the print resolution
        px = double(squeeze(imgV(max(1, round((1 - (boxV(2) + boxV(4) * (1 - yv)) / fpx(4)) * size(imgV, 1))), ...
            max(1, round((boxV(1) + boxV(3) * (xv - xl(1)) / diff(xl)) / fpx(3) * size(imgV, 2))), :))).';
    end
    function [hEp, hMid] = traceRows(hAx, hR, hW, hLabel)
        % each drawn bar of the layer HLABEL: its epoch (hR.epoch, the bars kept in the window) and its middle's y
        hB = findall(hAx, 'Tag', 'eventBar', 'Type', 'patch');
        hB = hB(arrayfun(@(x) string(getappdata(x, 'PlotGroup')) == hLabel && ~isempty(x.Faces), hB));
        hLo = max(hW(1), hR.window(hR.epoch, 1));
        hHi = min(hW(2), hR.window(hR.epoch, 2));
        hEp = hR.epoch(min(hR.off, hHi) >= max(hR.on, hLo));
        hMid = NaN(size(hEp));
        if isscalar(hB)
            hVy = hB.Vertices(:, 2);
            hMid = mean(reshape(hVy(hB.Faces.'), 4, []), 1).';
        end
    end
    function hOk = rowsAgree(hR, hO, hEp, hMid)
        % the bars' sub-rows (top = 1) are figEpochOrder's for the options hO
        [hOrd, ~] = figEpochOrder(hR, hO);
        hSlot = zeros(hR.nEpochs, 1);
        hSlot(hOrd) = 1:hR.nEpochs;
        [~, ~, hRank] = unique(-round(hMid, 9));   % the y order of the bars, top first
        [~, ~, hWant] = unique(hSlot(hEp));
        hOk = numel(hMid) == numel(hEp) && ~isempty(hEp) && isequal(hRank, hWant);
    end
    function remember(r)
        remembered = r;
    end

T = EphysAnalysisConfig.panelTypes();
types = ["raster" "psth" "continuous" "heatmap" "waveforms" "probemap" "corrmap" "rate" "tuning"];
place = @EphysAnalysisConfig.placePanel;
remove = @EphysAnalysisConfig.removePanel;
layerOf = @EphysAnalysisConfig.defaultLayer;
spectralTypes = ["spectrum" "spectrogram" "coherence" "itpc"];   % the multitaper types (itpc: phaseCoherence, no Chronux)
trialTypes = ["trialDist" "trialHist" "trialScatter"];
FT = EphysAnalysisConfig.figureTemplates();
roles = PlotAesthetics.roles().Role;

% the sections: each runs alone after this setup; 8 reads 7's results, so it pulls 7 in
S = TestSections(mfilename, opts.Sections, Needs=["8" "7"]);
timing = onCleanup(@() S.done()); %#ok<NASGU>

%% ============================================================================ config
if S.sec("1", "config: defaults and the tables")
    F = EphysAnalysisConfig.defaults("Figure");
    check(F.id == "" && F.autoId && F.enabled && F.title == "" && F.observe.data == "units" && isequal(F.ref, "default") ...
        && isequal(F.window, "default") && isequal(F.selection, "default") && isequaln(F.style, EphysAnalysisConfig.defaults("Style")) ...
        && isempty(F.aesthetics) && isstruct(F.panels) && isempty(F.panels), 'defaults("Figure")');
    check(isequal(F.layout, struct('boxesMean', "plot", 'padding', 0.15)) && ~isfield(F, 'grid'), ...
        'a figure''s layout: its boxes are plot areas, 0.15 cm padding; no grid');
    mc = ?EphysAnalysisConfig;
    cn = string({mc.PropertyList.Name});
    check(isequal(EphysAnalysisConfig.BoxesMeans, ["plot" "outer"]) && isequal(EphysAnalysisConfig.RectUnits, ["normalized" "%" "cm" "in" "px"]) ...
        && EphysAnalysisConfig.RectTol == 0.005 && ~any(ismember(["GridSpacings" "GridSpacingPx" "GridGapUnits" "PanelAligns" "PanelVAligns"], cn)), ...
        'the constants BoxesMeans, RectUnits and RectTol; the grid''s are gone');
    check(EphysAnalysisConfig.defaults("Style").LegendLocation == "auto", 'Style.LegendLocation: auto');
    check(isequal(fieldnames(F.panels), fieldnames(EphysAnalysisConfig.defaults("Panel"))), 'Figure.panels is an empty list of Panels');
    P = EphysAnalysisConfig.defaults("Panel");
    check(P.id == "" && P.type == "psth" && P.title == "" && isequal(P.rect, [0 0 1 1]) ...
        && ~any(isfield(P, ["row" "col" "rowSpan" "colSpan" "size" "align" "valign"])) ...
        && isequal(P.ref, "default") && isequal(P.window, "default") && isempty(P.layers) ...
        && isequal(fieldnames(P.layers), fieldnames(EphysAnalysisConfig.defaults("Layer"))) ...
        && isequaln(P.options, T.DefaultOptions{T.Type == "psth"}), 'defaults("Panel"): a PSTH over the whole page with its options, no layers');
    L = EphysAnalysisConfig.defaults("Layer");
    fnL = string(fieldnames(L)).';
    check(L.name == "" && L.enabled && L.source == "units" && L.binding == "observation" && ~isfield(L.units, 'source') ...
        && isequaln(L.units, rmfield(EphysAnalysisConfig.defaults("UnitSelection"), 'source')) && isequal(L.channels, []) ...
        && L.aggregate == "each" && isequaln(L.event, EphysAnalysisConfig.defaults("EventMark")) && L.eventsAs == "marks" ...
        && L.color == "" && L.lineStyle == "" && ~isfield(L, 'yParam') && ~isfield(L, 'seriesParam'), 'defaults("Layer")');
    check(isequaln(L.measure, EphysAnalysisConfig.defaults("TrialMeasure")) && L.xMeasure.kind == "delay" ...
        && L.xMeasure.from.line == "Trial" && L.xMeasure.from.edge == "onset" && isequaln(L.xMeasure.to, EphysAnalysisConfig.defaults("EventRef")) ...
        && isequal(fnL(find(fnL == "eventsAs") + (1:2)), ["measure" "xMeasure"]), ...
        'defaults("Layer"): measure (a TrialMeasure) and xMeasure (Trial onset -> Stim onset) after eventsAs');
    TM = EphysAnalysisConfig.defaults("TrialMeasure");
    TMto = EphysAnalysisConfig.defaults("EventRef"); TMto.line = "Trial"; TMto.edge = "offset";
    check(isequal(string(fieldnames(TM)).', ["kind" "from" "to" "direction" "maxGapSec" "param" "unit" "label"]) && TM.kind == "delay" ...
        && isequaln(TM.from, EphysAnalysisConfig.defaults("EventRef")) && TM.from.line == "Stim" && isequaln(TM.to, TMto) ...
        && TM.direction == "after" && isinf(TM.maxGapSec) && TM.param == "" && TM.unit == "ms" && TM.label == "" ...
        && isequal(EphysAnalysisConfig.TrialMeasureKinds, ["delay" "duration" "count" "param"]) ...
        && isequal(EphysAnalysisConfig.TrialGroupings, ["groups" "param" "session" "layer"]) ...
        && isequal(EphysAnalysisConfig.TrialTests, ["auto" "none" "ranksum" "ttest2" "kruskalwallis" "anova1"]) ...
        && isequal(EphysAnalysisConfig.TrialFits, ["none" "linear" "poly2" "poly3" "movmean" "movmedian"]), ...
        'defaults("TrialMeasure"): a delay from Stim onset to Trial offset, after, no gap limit, in ms; the trial constants');
    TMs = TM; TMs.from.sequence = struct('line', "Trough", 'maxGapSec', 2); TMs.to.which = "nth"; TMs.to.n = 2;
    Ln = EphysAnalysisConfig.normalizeLayer(struct('source', "trials", 'measure', TMs, 'xMeasure', struct('kind', "param", 'param', "Depth")));
    check(isscalar(Ln.measure.from.sequence) && Ln.measure.from.sequence.line == "Trough" && Ln.measure.from.sequence.maxGapSec == 2 ...
        && Ln.measure.from.sequence.relation == "followedBy" && Ln.measure.to.which == "nth" && Ln.measure.to.n == 2 ...
        && Ln.xMeasure.kind == "param" && Ln.xMeasure.param == "Depth" && Ln.xMeasure.from.line == "Trial", ...
        'normalizeLayer: a measure''s nested event references and their sequences completed (SequenceStep each); a partial xMeasure completed from the Layer''s (from Trial onset)');
    check(trialMeasureLabel(TM) == "Stim onset → Trial offset (ms)" && trialMeasureLabel(L.xMeasure) == "Trial onset → Stim onset (ms)" ...
        && trialMeasureLabel(struct('to', struct('line', "Platform", 'edge', "offset"), 'direction', "before")) == "Platform offset before Stim onset (ms)" ...
        && trialMeasureLabel(struct('kind', "duration", 'from', struct('line', "Platform"))) == "Platform duration (ms)" ...
        && trialMeasureLabel(struct('kind', "count", 'to', struct('line', "Trough", 'edge', "onset"))) == "Trough onsets after Stim onset" ...
        && trialMeasureLabel(struct('kind', "param", 'param', "RespLatency")) == "RespLatency" ...
        && trialMeasureLabel(struct('to', struct('line', "Platform", 'edge', "offset", 'which', "last"), 'unit', "s")) == "Stim onset → last Platform offset (s)" ...
        && trialMeasureLabel(struct('to', struct('line', "Trough", 'edge', "onset", 'which', "nth", 'n', 2))) == "Stim onset → 2nd Trough onset (ms)" ...
        && trialMeasureLabel(struct('kind', "count", 'to', struct('line', "Trough", 'edge', "onset"), 'maxGapSec', 2)) == "Trough onsets after Stim onset within 2 s" ...
        && trialMeasureLabel(struct('label', "Time off the platform")) == "Time off the platform" ...
        && trialMeasureLabel(TMs) == "Stim onset then Trough onset within 2 s → 2nd Trial offset (ms)", ...
        'trialMeasureLabel: delay after / before, duration, count, param, which last / nth, a gap, a label of its own, a sequence');
    O = EphysAnalysisConfig.defaults("Observe");
    check(isequal(string(fieldnames(O)).', ["data" "units" "channels" "starred" "perGroup"]) && O.data == "units" && ~isfield(O.units, 'source') ...
        && isequal(O.channels, []) && ~O.starred && ~O.perGroup, 'defaults("Observe"): data (sorted units), units, channels, starred, perGroup');
    FS = EphysAnalysisConfig.defaults("FigureSessions");
    check(~FS.enabled && FS.datasets == "ticked" && isstring(FS.datasetKeys) && isequal(size(FS.datasetKeys), [1 0]) ...
        && FS.facet == "none" && FS.series == "session" && FS.colorOrder == "palette" && ~FS.showMembers && FS.error == "sem" ...
        && FS.match == "site" && FS.mappingFile == "" && FS.minSessions == 1 && FS.trialGroups == "pool" ...
        && isequaln(EphysAnalysisConfig.defaults("Figure").sessions, FS), 'defaults("FigureSessions"), the Figure''s sessions block');

    check(isequal(T.Type.', [types spectralTypes "eventTrace" trialTypes "strf" "legend"]) && isequal(string(T.Properties.VariableNames), ["Type" "Label" "Short" "Categories" "Aligned" ...
        "SharesTime" "OneGroup" "MultiLayer" "DefaultBinding" "Description" "DefaultOptions"]) && isequal(EphysAnalysisConfig.TrialPanelTypes, trialTypes), ...
        'panelTypes: the nineteen types (the trial panels, then the STRF, before the legend: TrialPanelTypes) and the columns');
    check(isequal(T.Short.', ["Raster" "PSTH" "Continuous" "Heatmap" "Waveforms" "ProbeMap" "Correlation" "Rate" "Tuning" ...
        "Spectrum" "Spectrogram" "Coherence" "ITPC" "EventTraces" "Dist" "Hist" "Scatter" "STRF" "Legend"]) && all(~contains(T.Short, [" " "+"])), ...
        'panelTypes: a one-word Short name per type (the automatic figure id''s part)');
    check(isequal(T.SharesTime.', [true true true true false false false false false false true false false true false false false false false]) ...
        && isequal(T.Aligned.', [true true true true false false true true true true true true true true false false false true false]) ...
        && isequal(T.OneGroup.', [false false false true false false true false false false true false false false false false false true false]) ...
        && isequal(T.MultiLayer.', [true true true false false false false true true true false true false true true true true false false]) ...
        && isequal(T.DefaultBinding.', ["observation" "observation" "observation" "fixed" "observation" "fixed" "fixed" "observation" "observation" ...
            "observation" "observation" "observation" "observation" "fixed" "fixed" "fixed" "fixed" "observation" ""]) && T.Label(14) == "Event traces" && isequal(T.Categories{14}, "point") ...
        && T.Label(18) == "STRF (TORC / DMR)" && isequal(T.Categories{T.Type == "strf"}, "point") ...
        && isequal(T.Label(15:17).', ["Trial distribution" "Trial histogram" "Trial scatter"]) && all(cellfun(@(c) isequal(c, "trial"), T.Categories(15:17))) ...
        && isequal(T.Categories{T.Type == "spectrum"}, ["point" "continuous"]) && isequal(T.Categories{T.Type == "spectrogram"}, ["continuous" "point"]) ...
        && isequal(T.Categories{T.Type == "coherence"}, ["point" "continuous"]) && isequal(T.Label(10:13).', ["Power spectrum" "Spectrogram" "Coherence" "Phase coherence (ITPC)"]) ...
        && isequal(T.Categories{T.Type == "itpc"}, "continuous") ...
        && isequal(T.Categories{T.Type == "rate"}, "point") && isequal(T.Categories{T.Type == "tuning"}, "point") && T.Label(8) == "Firing rate" && T.Label(9) == "Tuning curve" ...
        && isequal(T.Categories{T.Type == "heatmap"}, ["point" "continuous"]), 'panelTypes: aligned, shared time, one group, layers, binding, categories');
    O = T.DefaultOptions;
    check(isempty(O{1}.rasterSortEvent) && O{1}.rasterSortOrder == "ascending" && O{1}.waveform.mode == "off" ...
        && O{2}.bins.BinSec == 0.01 && O{2}.histStyle == "bar" && isnan(O{2}.fillAlpha) && isequal(O{2}.yLim, []) ...
        && O{2}.display == "trace" && O{2}.colormap == "" && isequal(O{2}.cLim, []) ...
        && O{3}.stack == "off" && O{3}.errorType == "sem" && O{3}.stackSpacing == 1.1 ...
        && O{2}.errorType == "sem" && O{2}.errorResamples == 1000 && isequaln(O{2}.band, EphysAnalysisConfig.defaults("ErrorBand")) ...
        && O{3}.errorResamples == 1000 && isequaln(O{3}.band, O{2}.band) && O{8}.errorType == "sem" && O{9}.errorType == "sem" ...
        && all(cellfun(@(o) isfield(o, 'band'), O([5 6 10 12 13]))) && ~any(cellfun(@(o) isfield(o, 'band'), O([1 4 7 8 9 11]))) ...
        && O{4}.order == "probe" && O{4}.group == 1 && O{5}.waveform.mode == "both" ...
        && O{6}.value == "rate" && O{7}.metric == "mean" && O{7}.correlation == "pearson" && ~O{7}.fisherZ ...
        && O{2}.stack == "off" && O{2}.stackSpacing == 1.1 && isequaln(O{2}.auroc, EphysAnalysisConfig.defaults("Auroc")) ...
        && isequaln(O{4}.auroc, EphysAnalysisConfig.defaults("Auroc")) && O{5}.layout == "grid" ...
        && isequal(string(fieldnames(O{8})).', ["measure" "baseline" "display" "errorType" "errorResamples" "yLimMode" "yLim" "waveform"]) && O{8}.display == "bar" && O{8}.measure == "rate" ...
        && O{8}.waveform.mode == "off" && isempty(O{8}.waveform.timeMs) && O{8}.waveform.ampScale == "unit" && isempty(O{8}.waveform.ampLim) ...
        && O{8}.waveform.width == 1 && O{8}.waveform.height == 1 && ~isfield(O{8}.waveform, 'scale') ...
        && O{8}.baseline.Mode == "none" && isequal(O{8}.yLim, []) ...
        && isequal(string(fieldnames(O{9})).', ["param" "seriesParam" "stack" "stackSpacing" "measure" "baseline" "errorType" "errorResamples" "yLimMode" "yLim" "waveform"]) && O{9}.param == "" ...
        && O{9}.seriesParam == "" && O{9}.waveform.mode == "off", ...
        'panelTypes: each type''s DefaultOptions (psth stack / auroc, heatmap auroc, waveforms layout, rate and its inset, tuning)');
    srcCat = EphysAnalysisConfig.sourceCategories();
    check(isequal(srcCat.Category.', ["point" "continuous" "unit" "trial"]) && isequal(srcCat.Sources{1}, ["units" "detected" "events"]) ...
        && isequal(srcCat.Sources{3}, ["units" "detected"]) && isequal(srcCat.Sources{4}, "trials") && isequal(srcCat.Aligned.', [true true false false]) ...
        && srcCat.Label(4) == "Trial measure", 'sourceCategories: point, continuous, unit and the trial category (trials, not aligned)');
    check(isequal(EphysAnalysisConfig.FigureSources, ["units" "detected" "events" "LFP" "MUA" "SPIKE" "AUX" "CSD" "trials"]) && isequal(srcCat.Sources{2}, ["LFP" "MUA" "SPIKE" "AUX" "CSD"]) ...
        && isequal(EphysAnalysisConfig.SignalSources, DatasetOutputs.SignalTypes), 'FigureSources: trials last; the continuous category every signal, the CSD too');
    catOf = @EphysAnalysisConfig.categoryOf;
    check(catOf("units", "raster") == "point" && catOf("detected", "waveforms") == "unit" && catOf("units", "corrmap") == "unit" ...
        && catOf("LFP", "heatmap") == "continuous" && catOf("units", "heatmap") == "point" ...
        && catOf("trials", "heatmap") == "" && catOf("units", "behavior") == "" && catOf("LFP", "raster") == "" && catOf("units", "continuous") == "" && catOf("units", "nope") == "", ...
        'categoryOf: the category a type draws a source in, else ""');
    check(catOf("events", "continuous") == "point" && catOf("events", "heatmap") == "point" && catOf("events", "raster") == "point" ...
        && catOf("events", "waveforms") == "" && catOf("events", "probemap") == "", 'categoryOf: events fit every time panel, and no other');
    Le = layerOf("eventTrace");
    Oe = T.DefaultOptions{T.Type == "eventTrace"};
    check(catOf("events", "eventTrace") == "point" && catOf("units", "eventTrace") == "" && catOf("detected", "eventTrace") == "" ...
        && catOf("LFP", "eventTrace") == "" && Le.source == "events" && Le.binding == "fixed" && Le.event.line == "Stim" ...
        && isempty(EphysAnalysisConfig.sharedFieldsOf("eventTrace")), ...
        'an event-trace panel draws events layers only (its default layer: an events layer, fixed); it shares no option with other types');
    check(isequal(string(fieldnames(Oe)).', ["display" "trials" "rasterSort" "rasterSortEvent" "rasterSortOrder" "rasterByGroup" ...
        "colorBy" "height" "alpha" "edgeColor" "edgeWidth" "minWidth" "lineWidth" ...
        "lineStyle" "showBaseline" "baselineColor" "baselineStyle" "baselineWidth" "rowSpacing" "groupBands"]) && Oe.display == "bars" ...
        && Oe.trials == "overlay" && Oe.rasterSort == "" && isempty(Oe.rasterSortEvent) && Oe.rasterSortOrder == "ascending" ...
        && Oe.rasterByGroup && Oe.minWidth == 1 && Oe.colorBy == "layer" && Oe.height == 0.6 && isnan(Oe.alpha) && Oe.edgeColor == "none" ...
        && Oe.showBaseline && Oe.baselineColor == "" && Oe.rowSpacing == 1.25 && Oe.groupBands, ...
        'panelTypes: the event-trace panel''s DefaultOptions (bars, every epoch overlaid, sorted by group then time, a 1 pt narrowest bar, colored per line, a baseline)');
    trialOk = true;
    for tt = trialTypes
        Lt = layerOf(tt);
        trialOk = trialOk && catOf("trials", tt) == "trial" && catOf("units", tt) == "" && catOf("events", tt) == "" ...
            && catOf("LFP", tt) == "" && Lt.source == "trials" && Lt.binding == "fixed" && isequaln(Lt.measure, TM) ...
            && isequal(EphysAnalysisConfig.stackModes(tt), string.empty(1, 0)) && EphysAnalysisConfig.baselineModes(tt) == "none" ...
            && EphysAnalysisConfig.aggregates(tt, "trials") == "each";
    end
    check(trialOk && catOf("trials", "psth") == "" && catOf("trials", "eventTrace") == "" && catOf("trials", "legend") == "", ...
        'the trial panels draw trials layers only, and only they do; their default layer: a fixed trials layer (Stim onset -> Trial offset); no stack, baseline or aggregate');
    Otd = T.DefaultOptions{T.Type == "trialDist"};
    Oth = T.DefaultOptions{T.Type == "trialHist"};
    Ots = T.DefaultOptions{T.Type == "trialScatter"};
    check(isequal(string(fieldnames(Otd)).', ["categories" "categoryParam" "categoryBins" "series" "seriesParam" "seriesBins" "display" ...
            "ordinalX" "summary" "errorType" "errorResamples" "showSummary" "test" "testPairs" "adjust" "testAlpha" "testShow" "bracketPairs" ...
            "markerSize" "jitter" "showN" "yScale" "yLimMode" "yLim"]) ...
        && Otd.categories == "groups" && Otd.categoryParam == "" && isequal(Otd.categoryBins, []) && Otd.series == "layer" ...
        && Otd.display == "swarm" && ~Otd.ordinalX && Otd.summary == "mean" && Otd.errorType == "sem" && Otd.errorResamples == 1000 ...
        && Otd.showSummary && Otd.test == "auto" && Otd.testPairs == "all" && Otd.adjust == "holm" && Otd.testAlpha == 0.05 && ~isfield(Otd, 'alpha') ...
        && Otd.testShow == "brackets" && Otd.bracketPairs == "significant" && Otd.markerSize == 4 && Otd.jitter == 0.3 ...
        && Otd.showN == "off" && Otd.yScale == "linear" && Otd.yLimMode == "auto" && isequal(Otd.yLim, []), ...
        'panelTypes: the trial distribution''s DefaultOptions (by trial group, a series per layer, a swarm with mean +/- SEM, auto tests with brackets)');
    check(isequal(string(fieldnames(Oth)).', ["series" "seriesParam" "seriesBins" "display" "normalization" "binMode" "binCount" "binWidth" ...
            "alpha" "showSummary" "summary" "errorType" "errorResamples" "test" "testPairs" "adjust" "testAlpha" "testShow" "xScale" "xLim"]) ...
        && Oth.display == "bars" && Oth.normalization == "count" && Oth.binMode == "auto" && Oth.binCount == 20 && Oth.binWidth == 10 ...
        && Oth.alpha == 0.5 && Oth.testAlpha == 0.05 && Oth.showSummary && Oth.testShow == "text" && Oth.xScale == "linear" && isequal(Oth.xLim, []) ...
        && isequal(string(fieldnames(Ots)).', ["series" "seriesParam" "seriesBins" "fit" "fitBand" "fitWindow" "corr" "marginals" ...
            "marginalSize" "markerSize" "alpha" "summary" "errorType" "errorResamples" "test" "testPairs" "adjust" "testAlpha" "testShow" ...
            "xScale" "yScale" "xLim" "yLimMode" "yLim"]) ...
        && Ots.fit == "none" && Ots.fitBand && Ots.fitWindow == 10 && Ots.corr == "pearson" && ~Ots.marginals && Ots.marginalSize == 0.25 ...
        && Ots.markerSize == 5 && Ots.alpha == 0.7 && Ots.testShow == "text" && Ots.yScale == "linear" && Ots.testAlpha == 0.05, ...
        'panelTypes: the trial histogram''s and scatter''s DefaultOptions (alpha their opacity, testAlpha the tests'' level)');
    cfoT = @EphysAnalysisConfig.sharedFieldsOf;
    trialShared = ["series" "seriesParam" "seriesBins" "summary" "errorType" "errorResamples" "test" "testPairs" "adjust" "testAlpha" "testShow"];
    check(isequal(cfoT("trialDist"), [trialShared "yScale" "yLimMode"]) && isequal(cfoT("trialHist"), [trialShared "xScale"]) ...
        && isequal(cfoT("trialScatter"), [trialShared "xScale" "yScale" "yLimMode"]) && ~ismember("categories", cfoT("trialDist")), ...
        'sharedFieldsOf: the trial panels share their series, summary, error, tests and scales (a distribution''s categories are its own)');
    pTd = EphysAnalysisConfig.normalizePanel(struct('type', "trialDist", 'options', struct('errorType', "iqr", 'testShow', "brackets", 'yLimMode', "fixed", 'yLim', [0 1])));
    pTh = EphysAnalysisConfig.normalizePanel(struct('type', "trialHist"));
    pTs = EphysAnalysisConfig.normalizePanel(struct('type', "trialScatter"));
    pPs = EphysAnalysisConfig.normalizePanel(struct('type', "psth"));
    [okE, ~] = EphysAnalysisConfig.panelTakes(pTd, pTh, "errorType");
    [okE2, kE2] = EphysAnalysisConfig.panelTakes(pTd, pPs, "errorType", AnyType=true);
    [okS, kS] = EphysAnalysisConfig.panelTakes(pTd, pTh, "testShow");
    pTd2 = pTd; pTd2.options.testShow = "text";
    [okS2, ~] = EphysAnalysisConfig.panelTakes(pTd2, pTs, "testShow");
    [okY, ~] = EphysAnalysisConfig.panelTakes(pTd, pTs, "yLimMode");
    [okC, ~] = EphysAnalysisConfig.panelTakes(pTd, pTs, "categories", AnyType=true);
    check(okE && ~okE2 && kE2 == "errorType" && ~okS && kS == "testShow" && okS2 && ~okY && ~okC, ...
        'panelTakes: a trial panel''s iqr error goes to another trial panel, not to a PSTH; brackets only to a distribution; a fixed yLimMode needs a yLim; categories are a distribution''s alone');
    pTg = pTh; pTg.options.series = "groups";   % the distribution's categories are the groups (its default)
    pTp = pTh; pTp.options.series = "param"; pTp.options.seriesParam = "Depth";
    pTq = pTd; pTq.options.categories = "param"; pTq.options.categoryParam = "Depth";
    pTr = pTq; pTr.options.categoryParam = "TrialType";
    [okG, kG] = EphysAnalysisConfig.panelTakes(pTg, pTd, "series");
    [okP, kP] = EphysAnalysisConfig.panelTakes(pTp, pTq, "seriesParam");
    check(~okG && kG == "series" && ~okP && kP == "series" && EphysAnalysisConfig.panelTakes(pTg, pTs, "series") ...
        && EphysAnalysisConfig.panelTakes(pTg, pTq, "series") && EphysAnalysisConfig.panelTakes(pTp, pTr, "series"), ...
        'panelTakes: series that repeat a trial distribution''s categories do not go to it (kept "series"); to a scatter, or beside other categories or another parameter''s, they do');
    sTd = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "trialDist", 'layers', layerOf("trialDist"))}}));
    sEt = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "eventTrace", 'layers', layerOf("eventTrace"))}}));
    dTd = figureDataSpec(sTd);
    dEt = figureDataSpec(sEt);
    [eT, nT] = figureErrorType(setfield(sTd.panels(1), 'options', setfield(sTd.panels(1).options, 'errorType', "iqr"))); %#ok<SFLD>
    sTh = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "trialHist", 'layers', layerOf("trialHist"))}}));
    dTh = figureDataSpec(sTh);
    check(isfield(dTd.panels.options, 'testAlpha') && ~isfield(dEt.panels.options, 'alpha') && ~isfield(dTh.panels.options, 'alpha') ...
        && isfield(dTh.panels.options, 'testAlpha') && ~any(isfield(dTh.panels.options, ["binMode" "binCount" "binWidth" "normalization" "xLim"])) ...
        && isfield(dTd.panels.options, 'display') ...
        && isfield(dTd.panels.options, 'yScale') && ~any(isfield(dTd.panels.options, ["testShow" "bracketPairs" "markerSize" "jitter" "showN" "showSummary" "ordinalX"])) ...
        && eT == "iqr" && nT == 1000, ...
        'figureDataSpec: a trial panel''s testAlpha (its tests'' level), display and scales are computed with, its looks (alpha: an opacity, the bins) are not; figureErrorType: its errorType');
    Ol = T.DefaultOptions{T.Type == "legend"};
    Ll = layerOf("legend");
    check(T.Label(T.Type == "legend") == "Legend" && T.Description(T.Type == "legend") == "The figure's legend in a panel of its own" ...
        && isempty(T.Categories{T.Type == "legend"}) && isequal(Ol, struct('orientation', "auto", 'align', "center", 'valign', "middle", 'columns', 0)) ...
        && isstruct(Ll) && isempty(Ll) && isequal(fieldnames(Ll), fieldnames(EphysAnalysisConfig.defaults("Layer"))) ...
        && catOf("units", "legend") == "" && catOf("events", "legend") == "" && isempty(EphysAnalysisConfig.sharedFieldsOf("legend")) ...
        && ~any(FT.Template == "legend"), ...
        'the legend panel type: no layers (defaultLayer none, no source fits), not on the time axis, its options; no figure template of its own');
    Em = EphysAnalysisConfig.defaults("EventMark");
    check(Em.spanStyle == "-" && Em.spanWidth == 1.5 && Em.spanAlpha == 1 && ~isfield(eventMarkRef(Em), 'spanStyle') ...
        && ~isfield(eventMarkRef(Em), 'spanAlpha'), 'EventMark: a span''s look (style, width, opacity), left out of its event reference');
    D1 = layerOf("continuous");
    D2 = layerOf("probemap");
    D3 = layerOf("heatmap");
    D4 = layerOf("waveforms");
    check(D1.source == "LFP" && D1.binding == "observation" && D2.source == "units" && D2.binding == "fixed" ...
        && D3.source == "units" && D3.binding == "fixed" && D4.source == "units" && D4.binding == "observation", ...
        'defaultLayer: the type''s first source with its default binding');
    D5 = layerOf("trialScatter");
    check(D5.source == "trials" && D5.binding == "fixed" && D5.xMeasure.from.line == "Trial" && D5.measure.to.line == "Trial" ...
        && D5.measure.to.edge == "offset", 'defaultLayer of a trial scatter: a fixed trials layer, y Stim onset -> Trial offset, x Trial onset -> Stim onset');
    check(strcmp(errorId(@() layerOf("violin")), 'EphysAnalysisConfig:BadValue') && strcmp(errorId(@() layerOf("behavior")), 'EphysAnalysisConfig:BadValue'), ...
        'defaultLayer of an unknown type (behavior is not a panel type): BadValue');
    fnF = string(fieldnames(F)).';
    check(~isfield(F, 'common') && find(fnF == "panels") == find(fnF == "layout") + 1 ...
        && strcmp(errorId(@() EphysAnalysisConfig.defaults("FigureCommon")), 'EphysAnalysisConfig:BadSection'), ...
        'a figure has no options of its own for its panels: panels right after layout');
    fnP = string(fieldnames(P)).';
    check(~isfield(P, 'common') && find(fnP == "selection") == find(fnP == "window") + 1 ...
        && find(fnP == "layers") == find(fnP == "selection") + 1 && isequal(P.selection, "default"), ...
        'Panel.selection: "default", after window, then layers (its options are its own)');
    check(isequaln(P.note, EphysAnalysisConfig.defaults("Note")) && isstruct(P.overlays) && isempty(P.overlays) ...
        && isequal(fieldnames(P.overlays), fieldnames(EphysAnalysisConfig.defaults("Overlay"))) ...
        && find(fnP == "note") == find(fnP == "options") + 1 && find(fnP == "overlays") == numel(fnP), ...
        'Panel.note: a Note (no text); Panel.overlays: an empty list of Overlays; both after options');
    check(P.box == "auto" && find(fnP == "box") == find(fnP == "title") + 1 && T.DefaultOptions{T.Type == "raster"}.yTicks == false ...
        && ~isfield(T.DefaultOptions{T.Type == "heatmap"}, 'yTicks'), ...
        'Panel.box: "auto", after title; the raster''s options.yTicks is false (no other type has it)');
    check(P.xLabel == "" && P.yLabel == "" && P.xSide == "bottom" && P.ySide == "left" ...
        && isequal(fnP(find(fnP == "box") + (1:4)), ["xLabel" "yLabel" "xSide" "ySide"]), ...
        'Panel.xLabel / yLabel: "" (automatic), xSide "bottom", ySide "left", after box');
    pn = EphysAnalysisConfig.normalizePanel(struct('type', "psth", 'note', struct('text', "n = 12", 'placement', "northeast"), ...
        'overlays', struct('shape', "region", 'panel', "raster", 'from', 0, 'to', 0.2)));
    check(isscalar(pn.overlays) && pn.overlays.panel == "all" && pn.overlays.shape == "region" && pn.overlays.to == 0.2 ...
        && pn.note.text == "n = 12" && pn.note.placement == "northeast" && pn.note.align == "left", ...
        'normalizePanel: a note completed from the defaults; an overlay''s panel is always "all" (its own axes)');
    Oc = T.DefaultOptions{T.Type == "continuous"};
    Oh = T.DefaultOptions{T.Type == "heatmap"};
    check(Oc.trials == "off" && Oc.maxTrials == 100 && Oh.rows == "items" && Oh.rasterSort == "" && isempty(Oh.rasterSortEvent) ...
        && Oh.rasterSortOrder == "ascending" && Oh.rasterByGroup && ~EphysAnalysisConfig.defaults("Observe").perGroup, ...
        'continuous trials "off", maxTrials 100; heat map rows "items" with a raster''s sort fields; observe.perGroup false');
    cfo = @EphysAnalysisConfig.sharedFieldsOf;
    stk = ["stack" "stackSpacing"];
    check(isequal(cfo("raster"), ["maskAfterStop" "waveform"]) && isequal(cfo("psth"), ["bins" "measure" "baseline" "auroc" "maskAfterStop" "waveform" stk "yLimMode"]) ...
        && isequal(cfo("continuous"), ["baseline" stk "yLimMode" "filter"]) && isequal(cfo("heatmap"), ["bins" "measure" "baseline" "auroc" "maskAfterStop" stk "filter"]) ...
        && isequal(cfo("rate"), ["measure" "baseline" "waveform" "yLimMode"]) && isequal(cfo("tuning"), ["measure" "baseline" "waveform" stk "yLimMode"]) ...
        && isequal(cfo("waveforms"), "yLimMode") && isequal(cfo("corrmap"), ["bins" "baseline"]) && isequal(cfo("spectrogram"), [stk "filter"]) ...
        && isequal(cfo("spectrum"), [stk "yLimMode" "filter"]) ...
        && isempty(cfo("probemap")) && isempty(cfo("violin")), ...
        'sharedFieldsOf(type): the options several types share (a waveforms panel''s waveform is its own, not an inset; the spectral types share the stack and the filter)');
    cbm = @EphysAnalysisConfig.baselineModes;
    check(isequal(cbm("psth"), ["none" "subtract" "zscore" "percent" "auroc"]) && isequal(cbm("heatmap"), cbm("psth")) ...
        && isequal(cbm("heatmap", "units"), cbm("psth")) && isequal(cbm("heatmap", "LFP"), ["none" "subtract"]) ...
        && isequal(cbm("continuous"), ["none" "subtract"]) && isequal(cbm("corrmap"), ["none" "subtract"]) ...
        && isequal(cbm("rate"), ["none" "subtract" "ratio" "zscore"]) && isequal(cbm("tuning"), cbm("rate")) ...
        && isequal(cbm("spectrogram"), ["none" "db" "percent" "zscore" "ratio"]) && isequal(cbm("raster"), "none") ...
        && isequal(cbm("waveforms"), "none"), ...
        'baselineModes(type, source): the baseline Modes a type takes (a heat map of a signal none and subtract; "none" for a type without one)');
    Osp = T.DefaultOptions{T.Type == "spectrum"};
    Osg = T.DefaultOptions{T.Type == "spectrogram"};
    Och = T.DefaultOptions{T.Type == "coherence"};
    cxs = chronuxSettings();
    check(Osp.timeBase == "aligned" && isequal(Osp.range, [0 Inf]) && Osp.segmentSec == 2 && Osp.taperMode == "TWK" && Osp.TW == cxs.TW ...
        && Osp.K == cxs.K && Osp.W == cxs.W && Osp.p == cxs.p && Osp.pad == 0 && isequal(Osp.fpass, cxs.fpass) && Osp.err == cxs.err ...
        && Osp.errP == 0.05 && Osp.detrend == cxs.detrend && Osp.scale == "db" && Osp.spikeFs == 1000 && isequal(Osp.yLim, []) ...
        && ~isfield(Osg, 'timeBase') && isequal(Osg.movingwin, cxs.movingwin) && Osg.baseline.Mode == "none" && isequal(Osg.baseline.Window, [-0.5 0]) ...
        && Osg.group == 1 && isequal(Osg.cLim, []) && ~Och.overTime && Och.showPhase && isequal(Och.movingwin, cxs.movingwin) && ~isfield(Och, 'scale') ...
        && Och.group == 1 && isequal(cfo("spectrum"), ["stack" "stackSpacing" "yLimMode" "filter"]) && isequal(cfo("spectrogram"), ["stack" "stackSpacing" "filter"]) ...
        && isequal(cfo("coherence"), ["stack" "stackSpacing" "yLimMode" "filter"]), ...
        'the spectral types'' DefaultOptions are chronuxSettings'' defaults (a spectrogram''s baseline a {Mode, Window}); none but the stack, yLimMode and the filter is a shared option');
    check(catOf("LFP", "spectrum") == "continuous" && catOf("units", "spectrum") == "point" && catOf("events", "spectrum") == "" ...
        && catOf("LFP", "spectrogram") == "continuous" && catOf("units", "spectrogram") == "point" && catOf("events", "spectrogram") == "point" ...
        && catOf("detected", "coherence") == "point" && catOf("AUX", "coherence") == "continuous" && catOf("events", "coherence") == "", ...
        'categoryOf: spectra, spectrograms and coherence of spikes or signals; a spectrogram''s events marks');
    FTs = EphysAnalysisConfig.figureTemplates();
    ctp = FTs.Figure{FTs.Template == "coherence"}.panels{1};
    check(layerOf("spectrum").source == "units" && layerOf("spectrogram").source == "LFP" && layerOf("spectrogram").binding == "observation" ...
        && numel(ctp.layers) == 2 && isequal([ctp.layers.source], ["units" "LFP"]) && all([ctp.layers.binding] == "observation"), ...
        'defaultLayer of the spectral types; the coherence template: the observed unit with its channel''s LFP');
    Oit = T.DefaultOptions{T.Type == "itpc"};
    Lit = layerOf("itpc");
    check(isequal(string(fieldnames(Oit)).', ["filter" "taperMode" "TW" "K" "W" "p" "pad" "fpass" "err" "errP" "band" "detrend" ...
            "overTime" "movingwin" "freqScale" "yLimMode" "yLim" "cLim" "colorbar" "group" "stack" "stackSpacing"]) ...
        && Oit.TW == 2 && Oit.K == 3 && isequal(Oit.fpass, [2 100]) && Oit.err == "jackknife" && Oit.errP == 0.05 && ~Oit.overTime ...
        && isequal(Oit.movingwin, cxs.movingwin) && Oit.freqScale == "linear" && ~isfield(Oit, 'timeBase') && ~isfield(Oit, 'spikeFs') ...
        && isequal(cfo("itpc"), ["stack" "stackSpacing" "yLimMode" "filter"]) && isequal(EphysAnalysisConfig.stackModes("itpc"), ["off" "groups"]) ...
        && isequal(EphysAnalysisConfig.aggregates("itpc", "AUX"), ["each" "magnitude"]) && EphysAnalysisConfig.baselineModes("itpc") == "none" ...
        && catOf("LFP", "itpc") == "continuous" && catOf("units", "itpc") == "" && catOf("events", "itpc") == "" ...
        && Lit.source == "LFP" && Lit.binding == "observation" && isscalar(FTs.Figure{FTs.Template == "itpc"}.panels{1}.layers) ...
        && ismember("itpc", EphysAnalysisConfig.FigureSessionUnmerged) && figureChronuxSettings("itpc", Oit, [-0.2 0.8]).analysis == "itpc", ...
        'the phase coherence (itpc) type: its options (the spectral panels'' tapers, no time base or spike grid), its shared options, stacks and magnitude aggregate; a signal layer following the observation; not merged across sessions');

    fu = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "raster", 'layers', layerOf("raster"))}}));
    fc = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "continuous", 'layers', layerOf("continuous"))}}));
    fd = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "probemap", 'layers', layerOf("probemap"))}}));
    foff = fu; foff.panels(1).layers(1).enabled = false;
    fdet = fu; fdet.panels(1).layers(1).source = "detected";
    fmua = fc; fmua.panels(1).layers(1).source = "MUA";
    fboth = fc; fboth.panels(1).layers(end+1) = layerOf("raster");
    check(EphysAnalysisConfig.followedData(fu) == "units" && EphysAnalysisConfig.followedData(fdet) == "detected" ...
        && EphysAnalysisConfig.followedData(fc) == "LFP" && EphysAnalysisConfig.followedData(fmua) == "MUA" ...
        && EphysAnalysisConfig.followedData(fboth) == "units" && EphysAnalysisConfig.followedData(fd) == "dataset" ...
        && EphysAnalysisConfig.followedData(foff) == "dataset", ...
        'followedData: units, detected, the first signal a following layer reads (spikes first), else the dataset (a disabled layer does not count)');
    kindOf = @(d) EphysAnalysisConfig.observeKind(setfield(fd, 'observe', setfield(fd.observe, 'data', d))); %#ok<SFLD>
    check(isequal(EphysAnalysisConfig.ObserveData, ["units" "detected" "LFP" "MUA" "SPIKE" "AUX" "CSD" "dataset"]) ...
        && kindOf("units") == "unit" && kindOf("detected") == "unit" && all(arrayfun(@(s) kindOf(s) == "channel", ["LFP" "MUA" "SPIKE" "AUX" "CSD"])) ...
        && kindOf("dataset") == "dataset" && kindOf("bogus") == "dataset" && EphysAnalysisConfig.observeKind(fu) == "unit", ...
        'observeKind follows observe.data: units and detected -> unit, a signal -> channel, the dataset (an unknown value too) -> dataset; the layers do not change it');
end

if S.sec("2", "config: addFigure, templates and ids")
    check(FT.Template(1) == "rasterPsth" && FT.Label(1) == "Raster over PSTH (per unit)" ...
        && isequal(FT.Template(2:end-1).', ["psth" "raster" "continuous" "eventTrace" trialTypes "heatmap" "waveforms" "probemap" "corrmap" "rate" "tuning" spectralTypes "strf"]) ...
        && FT.Template(end) == "blank", 'figureTemplates: rasterPsth first, one per type (the trial panels after the event traces, the STRF after the spectral types), blank last');
    cTr = EphysAnalysisConfig();
    idsTr = strings(1, 0);
    for tt = trialTypes
        [cTr, idsTr(end+1)] = cTr.addFigure(tt); %#ok<AGROW>
    end
    pTr = [cTr.Figures.panels];
    check(isequal(idsTr, ["Dist trials" "Hist trials" "Scatter trials"]) && all([cTr.Figures.autoId]) ...
        && all(arrayfun(@(g) g.observe.data == "dataset", cTr.Figures)) && isequal([pTr.id], trialTypes + "_1") ...
        && all(arrayfun(@(p) isscalar(p.layers) && p.layers.source == "trials" && p.layers.binding == "fixed", pTr)) ...
        && isequal(FT.Label(ismember(FT.Template, trialTypes)).', ["Trial distribution" "Trial histogram" "Trial scatter"]), ...
        'the trial templates: one panel with a fixed trials layer, the figure drawn for the dataset; automatic ids "Dist trials", "Hist trials", "Scatter trials"');
    ct = EphysAnalysisConfig();
    ct = ct.addFigure("rate");
    ct = ct.addFigure("tuning");
    check(ct.Figures(1).panels.id == "rate_1" && ct.Figures(2).panels.id == "tuning_1" && isscalar(ct.Figures(1).panels.layers) ...
        && ct.Figures(1).panels.layers.source == "units" && ct.Figures(1).panels.layers.binding == "observation" ...
        && ct.Figures(2).panels.layers.source == "units" && ct.Figures(2).panels.layers.binding == "observation" ...
        && FT.Label(FT.Template == "rate") == "Firing rate" && FT.Label(FT.Template == "tuning") == "Tuning curve", ...
        'the rate and tuning templates: one panel, one units layer following the observed unit');
    cfg = EphysAnalysisConfig();
    [cfg, id1] = cfg.addFigure();
    f1 = cfg.Figures(1);
    check(id1 == "Raster+PSTH units" && f1.autoId && isequal([f1.panels.id], ["raster_1" "psth_1"]) ...
        && isequal(vertcat(f1.panels.rect), [0 0.5 1 0.5; 0 0 1 0.5]) && isequal(f1.layout, EphysAnalysisConfig.defaults("Figure").layout), ...
        'addFigure(): an automatic id ("Raster+PSTH units"), raster_1 on the top half flush over psth_1 on the bottom half');
    fe0 = EphysAnalysisConfig.normalizeFigure(FT.Figure{FT.Template == "spectrum"});
    check(isequal(fe0.panels.rect, [0 0 1 1]) && isempty(EphysAnalysisConfig.normalizeFigure(FT.Figure{end}).panels), ...
        'a panel type''s template: one panel over the whole page; blank: no panels');
    check(isscalar(f1.panels(1).layers) && isscalar(f1.panels(2).layers) && f1.panels(1).layers.source == "units" ...
        && f1.panels(1).layers.binding == "observation" && f1.panels(2).layers.binding == "observation", ...
        'rasterPsth: each panel one units layer following the observation');
    [cfg, id2] = cfg.addFigure("continuous");
    [cfg, id3] = cfg.addFigure("blank", Id="empty");
    [cfg, id4] = cfg.addFigure(struct('panels', struct('type', "heatmap")));
    check(isequal([id2 id3 id4], ["Continuous LFP" "empty" "Blank dataset"]) && cfg.Figures(2).panels.id == "continuous_1" ...
        && cfg.Figures(2).panels.layers.source == "LFP" && isempty(cfg.Figures(3).panels) && cfg.Figures(4).panels.id == "heatmap_1" ...
        && isequal([cfg.Figures.autoId], [true true false true]), ...
        'addFigure: automatic ids (a heat map panel without layers is not active: "Blank dataset"), a given id is the figure''s own, a partial struct gets panel ids');
    [cfg5, id5] = cfg.addFigure(struct('observe', struct('data', "MUA"), 'panels', struct('type', "raster", 'layers', layerOf("raster"))));
    check(f1.observe.data == "units" && cfg.Figures(2).observe.data == "LFP" && cfg.Figures(3).observe.data == "dataset" ...
        && cfg.Figures(4).observe.data == "dataset" && cfg5.Figures(cfg5.figureIndex(id5)).observe.data == "MUA", ...
        'addFigure observes what the following layers read (units, LFP; the dataset for a blank figure or fixed layers) unless observe.data is given');
    check(strcmp(errorId(@() cfg.addFigure("nope")), 'EphysAnalysisConfig:BadValue'), 'an unknown template: BadValue');
    check(strcmp(errorId(@() cfg.addFigure("psth", Id="empty")), 'EphysAnalysisConfig:DuplicateFigureId'), 'a taken id: DuplicateFigureId');
    cfg.Figures(3).enabled = false;
    check(isequal(cfg.figureIds(), ["Raster+PSTH units" "Continuous LFP" "empty" "Blank dataset"]) && cfg.figureIndex("empty") == 3 && cfg.figureIndex("x") == 0 ...
        && isequal(cfg.enabledFigures(), ["Raster+PSTH units" "Continuous LFP" "Blank dataset"]), 'figureIds, figureIndex, enabledFigures');
    c2 = cfg.removeFigure("empty");
    check(isequal(c2.figureIds(), ["Raster+PSTH units" "Continuous LFP" "Blank dataset"]) && strcmp(errorId(@() cfg.removeFigure("x")), 'EphysAnalysisConfig:NoFigure'), ...
        'removeFigure (NoFigure for an unknown id)');
    c2.Figures = {struct(), struct('id', "figure_1"), struct('autoId', false)};
    check(isequal(c2.figureIds(), ["Blank units" "figure_1" "figure_2"]) && isequal([c2.Figures.autoId], [true false false]), ...
        'a cell of partial figures: no id -> an automatic id; an id given -> its own; autoId false and no id -> "figure_<n>"');

    % automatic ids (autoFigureId): the active panel types in reading order, then the data; " (n)" for uniqueness
    ca = EphysAnalysisConfig();
    [ca, a1] = ca.addFigure("rasterPsth");
    [ca, a2] = ca.addFigure("rasterPsth");
    [ca, a3] = ca.addFigure("coherence");
    [ca, a4] = ca.addFigure("eventTrace");
    fa = ca.Figures(1);
    fa = place(fa, struct('type', "continuous", 'layers', layerOf("continuous")), "below", "psth_1");
    ca.Figures(1) = fa;
    check(isequal([a1 a2 a3 a4], ["Raster+PSTH units" "Raster+PSTH units (2)" "Coherence units+LFP" "EventTraces events"]) ...
        && ca.Figures(1).id == "Raster+PSTH+Continuous units+LFP" && ca.Figures(2).id == "Raster+PSTH units (2)", ...
        'autoFigureId: types in reading order (top first) joined by +, then observe.data and the layers'' sources; the second gets " (2)", and keeps it when the first is renamed');
    fr = ca.Figures(1);
    fr.panels(3).rect = [0 0.5 1 0.5];   % the continuous panel on the top half, over the others
    fr.panels(1).rect = [0 0.25 1 0.25];
    fr.panels(2).rect = [0 0 1 0.25];
    check(EphysAnalysisConfig.autoFigureId(fr) == "Continuous+Raster+PSTH units+LFP", 'autoFigureId follows the panels'' places, not their order in the list');
    ca.Figures(1).panels(1).layers(1).enabled = false;   % an inactive panel (no enabled layer) is not named
    check(ca.Figures(1).id == "PSTH+Continuous units+LFP", 'a panel with no enabled layer is not in the id');
    fe = ca.Figures(2);
    ev = layerOf("eventTrace");
    fe.panels(1).layers(end+1) = ev;   % marks annotate: not data
    fe.panels(1).layers(end).eventsAs = "train";
    fe.id = "";
    fe.autoId = true;
    ca = ca.addFigure(fe);
    check(ca.Figures(end).id == "Raster+PSTH units+events" && endsWith(EphysAnalysisConfig.autoFigureId(ca.Figures(2)), "units"), ...
        'events count as data only drawn as a train (or on an event-trace panel), not as marks');
    ca.Figures(2).panels(1).type = "heatmap";
    check(ca.Figures(2).id == "Heatmap+PSTH units" && ca.Figures(2).autoId, 'the id follows a type change');
    ca.Figures(2).observe.data = "MUA";
    check(ca.Figures(2).id == "Heatmap+PSTH MUA+units", 'and observe.data');
    ca.Figures(2).autoId = false;
    ca.Figures(2).panels(1).type = "raster";
    check(ca.Figures(2).id == "Heatmap+PSTH MUA+units", 'autoId false: the id stays whatever the panels');
    ca.Figures(2).id = "mine";
    ca.Figures(2).autoId = true;
    check(ca.Figures(2).id == "Raster+PSTH MUA+units", 'autoId true again: back to the automatic id');
    [ca, d1] = ca.duplicateFigure(2);
    [ca, d2] = ca.duplicateFigure(2);
    check(d1 == "Raster+PSTH MUA+units (2)" && d2 == "Raster+PSTH MUA+units (3)" && isequal(ca.figureIds(), ...
        ["PSTH+Continuous units+LFP" "Raster+PSTH MUA+units" "Raster+PSTH MUA+units (3)" "Raster+PSTH MUA+units (2)" "Coherence units+LFP" ...
        "EventTraces events" "Raster+PSTH units+events"]) && ca.Figures(3).autoId, ...
        'duplicateFigure: right after the figure, "<id> (n)" with the next free n, still automatic');
    ca.Figures(2).autoId = false;   % first: an automatic id would take over an id typed while autoId is true
    ca.Figures(2).id = "unit_card";
    [ca, d3] = ca.duplicateFigure("unit_card");
    [ca, d4] = ca.duplicateFigure("unit_card (2)");
    check(d3 == "unit_card (2)" && d4 == "unit_card (3)" && ~ca.Figures(3).autoId && strcmp(errorId(@() ca.duplicateFigure("x")), ...
        'EphysAnalysisConfig:NoFigure'), 'an id of one''s own duplicates as "<id> (n)" (a " (n)" it ends in is not doubled), still its own');
    cb = EphysAnalysisConfig();
    cb = cb.addFigure("psth", Id="psth units");   % names the same files as "PSTH units" ({Plot}, case-blind)
    [cb, b1] = cb.addFigure("psth");
    check(b1 == "PSTH units (2)" && EphysAnalysisConfig.nextFreeId("PSTH units", ["PSTH_units" "x"]) == "PSTH units (2)" ...
        && EphysAnalysisConfig.nextFreeId("a", "b") == "a" && EphysAnalysisConfig.nextFreeId("a", "b", Suffix=true) == "a (2)", ...
        'an automatic id never names the files another figure names (compared as {Plot} writes them, case-blind)');
    fj2 = string(tempname) + ".json";
    ca.save(fj2);
    cl = EphysAnalysisConfig.load(fj2);
    delete(fj2);
    check(isequal(cl.figureIds(), ca.figureIds()) && isequal([cl.Figures.autoId], [ca.Figures.autoId]), 'automatic ids and autoId survive save / load');
    fOwn = cfg.Figures(1);
    fOwn.autoId = false;
    c3 = setFigures(c2, [cfg.Figures(1) cfg.Figures(1)]);
    check(strcmp(errorId(@() setFigures(c2, [fOwn fOwn])), 'EphysAnalysisConfig:DuplicateFigureId') ...
        && isequal(c3.figureIds(), ["Raster+PSTH units" "Raster+PSTH units (2)"]), ...
        'two figures with one id of their own: DuplicateFigureId; two with one automatic id: the second gets " (2)"');
    dupPanels = struct('panels', {{struct('id', "a", 'type', "psth"), struct('id', "a", 'type', "raster")}});
    check(strcmp(errorId(@() setFigures(c2, dupPanels)), 'EphysAnalysisConfig:DuplicatePanelId'), 'two panels with one id: DuplicatePanelId');
    c2.Figures = [];
    check(isempty(c2.Figures) && isstruct(c2.Figures), 'Figures = [] empties them');
end

if S.sec("3", "config: figureFor")
    cfg = EphysAnalysisConfig();
    cfg.Defaults.EventRef.line = "Platform";
    cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.5, 'post', 1.5);
    cfg.Defaults.Selection.groupBy = "Depth";
    cfg = cfg.addFigure();
    cfg = cfg.addFigure("continuous");
    cfg = cfg.addFigure("probemap");
    s = cfg.figureFor(1);
    check(isequaln(s.ref, cfg.Defaults.EventRef) && isequaln(s.window, cfg.Defaults.Window) && isequaln(s.selection, cfg.Defaults.Selection), ...
        'figureFor: the figure''s "default" ref / window / selection from Defaults');
    check(s.observe.kind == "unit" && s.observe.data == "units" && s.observe.units.source == "units" ...
        && isequal(fieldnames(s.observe.units), fieldnames(EphysAnalysisConfig.defaults("UnitSelection"))), ...
        'figureFor: observe.kind added (unit for sorted units), and a complete observe.units (source = observe.data)');
    cd0 = cfg; cd0.Figures(1).observe.data = "detected";
    sd0 = cd0.figureFor(1);
    check(sd0.observe.kind == "unit" && sd0.observe.units.source == "detected", 'figureFor: detected -> a unit observation of detections');
    check(all([s.panels.aligned]) && all([s.panels.sharesTime]) && isequaln(s.panels(1).ref, s.ref) && isequaln(s.panels(2).window, s.window), ...
        'figureFor: panels take the figure''s ref and window, aligned and sharing its time');
    Lr = s.panels(1).layers;
    check(Lr.category == "point" && Lr.units.source == "units" && isequal(fieldnames(Lr.units), fieldnames(EphysAnalysisConfig.defaults("UnitSelection"))), ...
        'figureFor: a layer''s category and units.source');
    check(isequal(sort(fieldnames(s.panels(2).options)), sort(fieldnames(T.DefaultOptions{T.Type == "psth"}))), 'figureFor: options complete');
    cfg.Figures(1).panels(2).window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.3);
    cfg.Figures(1).panels(1).ref = struct('line', "Stim", 'edge', "offset");
    s = cfg.figureFor(1);
    check(~s.panels(1).sharesTime && ~s.panels(2).sharesTime && s.panels(2).window.post == 0.3 && s.panels(1).ref.edge == "offset" ...
        && isequaln(s.panels(1).window, s.window) && isequaln(s.panels(2).ref, s.ref), ...
        'a panel''s own ref or window: kept, the other part from the figure, and it no longer shares time');
    s = cfg.figureFor(2);
    check(s.observe.kind == "channel" && s.observe.data == "LFP" && s.panels.layers.category == "continuous" && s.panels.layers.units.source == "LFP", ...
        'figureFor: LFP observed (the continuous template) -> channel observations');
    s = cfg.figureFor(3);
    check(s.observe.kind == "dataset" && ~s.panels.aligned && ~s.panels.sharesTime && s.panels.layers.category == "unit", ...
        'figureFor: a probe map with a fixed layer -> the dataset; not aligned');
    check(strcmp(errorId(@() cfg.figureFor("x")), 'EphysAnalysisConfig:NoFigure') && strcmp(errorId(@() cfg.figureFor(9)), 'EphysAnalysisConfig:NoFigure'), ...
        'figureFor: NoFigure');
    cfg.Figures(1).panels(2).options.bins.BinSec = 0.02;
    cfg.Figures(1).panels(2).options.histStyle = "line";
    cfg.Figures(1).panels(2).type = "heatmap";
    op = cfg.Figures(1).panels(2).options;
    check(isequal(sort(fieldnames(op)), sort(fieldnames(T.DefaultOptions{T.Type == "heatmap"}))) && op.bins.BinSec == 0.02 && ~isfield(op, 'histStyle'), ...
        'a type change re-seeds the options: the new type''s fields, shared values kept, the others dropped');
    cfg.Figures(1).panels(2).type = "violin";
    s = cfg.figureFor(1);
    check(isempty(fieldnames(cfg.Figures(1).panels(2).options)) && ~s.panels(2).aligned && s.panels(2).layers.category == "", ...
        'an unknown type keeps empty options (validate reports it)');
    cc = EphysAnalysisConfig();
    cc = cc.addFigure();
    cc = cc.addFigure("waveforms", Id="wf");
    cc.Figures(1).panels(1).options.waveform.mode = "mean";
    cc.Figures(1).panels(2).options.histStyle = "line";
    cc.Figures(1).panels(2).options.bins = struct('BinSec', 0.002, 'SmoothSec', 0);
    cc.Figures(1).panels(2).options.baseline = struct('Mode', "zscore", 'Window', [-0.3 0]);
    s = cc.figureFor(1);
    check(~isfield(s, 'common') && ~isfield(s.panels, 'common') && s.panels(2).options.bins.BinSec == 0.002 ...
        && s.panels(2).options.bins.SmoothSec == 0 && s.panels(2).options.baseline.Mode == "zscore" && s.panels(2).options.histStyle == "line" ...
        && s.panels(2).options.waveform.mode == "off" && s.panels(1).options.waveform.mode == "mean", ...
        'figureFor: each panel draws its own options (the PSTH''s bins and baseline, the raster''s inset; nothing from the figure)');
    check(cc.figureFor("wf").panels.options.waveform.mode == "both", 'figureFor: a waveforms panel''s own waveform, mode "both" by default');
    ca = EphysAnalysisConfig();
    ca.Defaults.Selection.groupBy = "Depth";
    ca = ca.addFigure();
    ca = ca.addFigure("heatmap", Id="hm");
    ca = ca.addFigure("rate", Id="rt");
    ca = ca.addFigure("tuning", Id="tc");
    ca.Figures(1).panels(2).options.baseline = struct('Mode', "auroc", 'Window', [-0.3 0]);
    ca.Figures(1).panels(2).options.auroc.windowSec = 0.05;
    ca.Figures(1).panels(2).options.auroc.cutoff = "fixed";
    ca.Figures(1).panels(2).options.stack = "groups";
    ca.Figures(1).panels(2).options.stackSpacing = 1.4;
    ca.Figures(2).panels.options.baseline.Mode = "auroc";
    ca.Figures(2).panels.options.auroc.modulationWindow = [0 0.2];
    ca.Figures(3).panels.options.measure = "count";
    ca.Figures(3).panels.options.baseline = struct('Mode', "zscore", 'Window', [-0.4 0]);
    ca.Figures(3).panels.options.display = "points";
    ca.Figures(4).panels.options.param = "Depth";
    ca.Figures(4).panels.options.seriesParam = "TrialType";
    ca.Figures(4).panels.options.waveform.mode = "mean";
    s = ca.figureFor(1);
    s2 = ca.figureFor("hm");
    s3 = ca.figureFor("rt");
    s4 = ca.figureFor("tc");
    check(s.panels(2).options.baseline.Mode == "auroc" && s.panels(2).options.auroc.windowSec == 0.05 && s.panels(2).options.auroc.cutoff == "fixed" ...
        && s.panels(2).options.stack == "groups" && s.panels(2).options.stackSpacing == 1.4 && ~isfield(s.panels(1).options, 'auroc') ...
        && s2.panels.options.baseline.Mode == "auroc" && isequal(s2.panels.options.auroc.modulationWindow, [0 0.2]), ...
        'figureFor: a PSTH and a heat map with their own auroc settings; the PSTH''s stack options');
    check(s3.panels.aligned && ~s3.panels.sharesTime && s3.panels.options.measure == "count" && s3.panels.options.baseline.Mode == "zscore" ...
        && s3.panels.options.display == "points" && s3.panels.layers.category == "point" ...
        && s4.panels.aligned && ~s4.panels.sharesTime && s4.panels.options.param == "Depth" && s4.panels.options.seriesParam == "TrialType" ...
        && s4.panels.options.waveform.mode == "mean" && s4.observe.kind == "unit", ...
        'figureFor: rate and tuning panels: aligned, not on the time axis, their measure / baseline / waveform, display / param / series');
    cw = EphysAnalysisConfig();
    cw = cw.addFigure("waveforms");
    cw.Figures(1).panels.options.layout = "probe";
    cw2 = cw; cw2.Figures(1).panels.options.layout = "grid";
    check(cw.figureFor(1).panels.options.layout == "probe" && cw2.figureFor(1).panels.options.layout == "grid", 'figureFor: the waveforms layout');
    cs = EphysAnalysisConfig();
    cs.Defaults.Selection.groupBy = "Depth";
    cs = cs.addFigure();
    cs.Figures(1).panels(2).selection = struct('groupBy', "TrialType");
    s = cs.figureFor(1);
    check(isequaln(s.panels(1).selection, cs.Defaults.Selection) && isstruct(s.panels(2).selection) ...
        && isequal(s.panels(2).selection.groupBy, "TrialType") && s.panels(2).sharesTime && s.panels(1).sharesTime, ...
        'figureFor: a panel''s "default" selection is the figure''s; its own is kept, and time stays shared (ref + window only)');
    ap2 = cs.Figures(1);
    ap2.panels(1).window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.2);
    al3 = EphysAnalysisConfig.adoptPanelAlignment(ap2, "psth_1");
    rl3 = EphysAnalysisConfig.relinkPanels(ap2);
    check(isequal(al3.selection.groupBy, "TrialType") && all(arrayfun(@(p) isequal(p.selection, "default"), al3.panels)) ...
        && isequal(al3.window, "default") && all(arrayfun(@(p) isequal(p.selection, "default") && isequal(p.window, "default"), rl3.panels)), ...
        'adoptPanelAlignment takes a panel''s own selection as the figure''s; both link every panel''s selection again');
end

if S.sec("4", "config: a JSON round trip")
    cfg = EphysAnalysisConfig();
    cfg.Source.Root = root;
    Pc = cell(1, numel(types));
    for t = 1:numel(types)
        Pc{t} = struct('type', types(t), 'rect', [0.5 * (1 - mod(t, 2)), 1 - 0.2 * ceil(t / 2), 0.5, 0.2], 'layers', layerOf(types(t)));   % two columns, five rows
    end
    ev = layerOf("raster");
    ev.source = "events"; ev.binding = "fixed"; ev.name = "licks after a trough";
    ev.event.line = "Lick"; ev.event.marker = "|"; ev.event.color = "#ff0000"; ev.event.size = 6;
    ev.event.sequence = struct('line', {"Trough" "Stim"}, 'maxGapSec', {1 Inf}, 'relation', {"followedBy" "notFollowedBy"});
    Pc{1}.layers = [Pc{1}.layers, ev];
    Pc{1}.options = struct('rasterSort', "event", 'rasterSortEvent', struct('line', "Platform", 'edge', "offset"), 'waveform', struct('mode', "mean"));
    fixedUnits = layerOf("psth");
    fixedUnits.binding = "fixed"; fixedUnits.units.ids = [3 5]; fixedUnits.aggregate = "mean"; fixedUnits.color = "#1f77b4"; fixedUnits.lineStyle = "--";
    Pc{2}.layers = [Pc{2}.layers, fixedUnits];
    Pc{2}.options = struct('yLim', [0 50], 'baseline', struct('Mode', "zscore", 'Window', [-0.3 0]), 'stack', "groups", 'stackSpacing', 1.3, ...
        'auroc', struct('windows', "sliding", 'stepSec', 0.02, 'modulationWindow', [0 0.3]));
    Pc{2}.window = struct('mode', "fixed", 'pre', -0.5, 'post', 1);
    aux = layerOf("continuous");
    aux.source = "AUX"; aux.binding = "fixed"; aux.channels = [1 2]; aux.aggregate = "mean";
    Pc{3}.layers = [Pc{3}.layers, aux];
    Pc{3}.options = struct('errorType', "std", 'stack', "items");
    Pc{4}.layers.source = "LFP"; Pc{4}.layers.channels = [1 2 3];
    Pc{4}.options = struct('cLim', [-1 1], 'group', 2);
    Pc{6}.options = struct('value', "nUnits");
    Pc{7}.ref = struct('line', "Platform");
    Pc{7}.window = struct('mode', "between", 'pre', 0, 'post', 0, 'stop', struct('line', "Platform", 'edge', "offset"));
    Pc{5}.options = struct('layout', "probe");
    Pc{8}.options = struct('display', "points", 'measure', "probability", 'baseline', struct('Mode', "ratio", 'Window', [-0.3 0]));
    Pc{9}.options = struct('param', "Depth", 'seriesParam', "TrialType", 'yLim', [0 20]);
    Pc{2}.note = struct('text', "Stim at 0" + newline + "n = 12", 'placement', "right", 'color', "#1f77b4", 'fontSize', 8);
    Pc{3}.rect = [0.05 0.62 0.3 0.15];   % a panel of its own size anywhere on the page
    Pc{2}.overlays = struct('name', {"stim" "window"}, 'shape', {"line" "region"}, 'value', {0 0}, 'from', {0 0.05}, ...
        'to', {0.1 0.25}, 'layer', {"over" "under"}, 'faceAlpha', {0.25 0.4});
    allTypes = struct('id', "all_types", 'title', "Every panel type", ...
        'observe', struct('data', "units", 'units', struct('classes', "su", 'maxUnits', 4)), ...
        'sessions', struct('datasets', "list", 'datasetKeys', ["S1/a" "S2/b"]), ...
        'layout', struct('boxesMean', "outer", 'padding', 0.3), ...
        'panels', {Pc}, 'ref', struct('line', "Stim", 'timeRange', [0 Inf]), 'selection', struct('groupBy', ["Depth" "TrialType"]), ...
        'aesthetics', struct('role', "rate", 'group', "", 'property', "LineWidth", 'value', 2));
    cfg = cfg.addFigure(allTypes);
    cfg = cfg.addFigure("rasterPsth", Id="unit_card");
    cfg.Figures(2).panels(1).rect = [0 0.6 1 0.4];
    cfg.Figures(2).panels(2).rect = [0 0 1 0.6];
    f = fullfile(root, 'figures.json');
    cfg.save(f);
    txt = fileread(f);
    c2 = EphysAnalysisConfig.load(f);
    check(cfg.isequalConfig(c2) && isempty(c2.LoadWarnings), 'a config with figures survives save / load exactly');
    % color limits that follow the data (colorLimits): text ends min, max, a percentage of either, a number
    vC = [2 -1 NaN 4 Inf];
    gotC = {colorLimits([], vC, [0 1]), colorLimits([1 3], vC, [0 1]), colorLimits("0 max", vC, [0 1]), ...
        colorLimits("min 0.5", vC, [0 1]), colorLimits("MIN 50% of max", vC, [0 1]), colorLimits("-max, max", vC, [0 1]), ...
        colorLimits("25%min 75%max", vC, [0 1]), colorLimits([0 "max"], vC, [0 1]), colorLimits("max min", vC, [0 1]), ...
        colorLimits("0 max", [NaN Inf], [0 1]), colorLimits("0 mx", vC, [0 1]), colorLimits("min 0", [2 4], [])};
    wantC = {[0 1], [1 3], [0 4], [-1 0.5], [-1 2], [-4 4], [-0.25 3], [0 4], [0 1], [0 1], [0 1], []};
    check(isequal(gotC, wantC), sprintf(['colorLimits: [] automatic, [lo hi], "0 max", "min 0.5", a percentage ("50%% of max"), ' ...
        '"-max max", "25%%min 75%%max", a string array; the automatic scale when the ends are not ascending, no value is finite or ' ...
        'an end is unknown (got %s)'], strjoin(cellfun(@mat2str, gotC, 'UniformOutput', false), " ")));
    [sC1, mC1] = colorLimits("Min 80% of MAX");
    [sC2, mC2] = colorLimits('0, 30');
    [sC3, mC3] = colorLimits("");
    [~, mC4] = colorLimits("0 mx");
    [~, mC5] = colorLimits("max");
    [~, mC6] = colorLimits([2 1]);
    [~, mC7] = colorLimits("30 0");
    check(sC1 == "min 80%max" && mC1 == "" && isequal(sC2, [0 30]) && mC2 == "" && isnumeric(sC3) && isempty(sC3) && mC3 == "" ...
        && contains(mC4, """mx""") && mC5 ~= "" && mC6 ~= "" && mC7 ~= "", ...
        'colorLimits(spec) tidies text ("min 80%max"), takes two numbers as [lo hi] and blank as []; an unknown end, one end and descending numbers have a reason');
    cCt = EphysAnalysisConfig().addFigure("heatmap", Id="hm_text");
    cCt.Figures(1).panels.options.cLim = "Min 80% of MAX";
    cCn = cCt; cCn.Figures(1).panels.options.cLim = "0, 30";
    fCt = fullfile(root, 'clim_text.json');
    cCt.save(fCt);
    cCl = EphysAnalysisConfig.load(fCt);
    check(cCt.Figures(1).panels.options.cLim == "min 80%max" && cCl.isequalConfig(cCt) && isempty(cCl.LoadWarnings) ...
        && isequal(cCn.Figures(1).panels.options.cLim, [0 30]), ...
        'a panel''s color limits as text: kept tidied ("min 80%max") through save / load; text of two numbers is [lo hi]');
    fn = string(fieldnames(cfg.toStruct())).';
    check(isequal(fn, ["schema" "version" "name" "description" "Source" "Defaults" "Figures" "Export" "Report"]) ...
        && contains(txt, '"Figures"') && contains(txt, '"rect"') && contains(txt, '"boxesMean"') && ~contains(txt, '"Plots"') ...
        && ~contains(txt, '"grid"') && ~contains(txt, '"rowSpan"'), ...
        'toStruct writes Figures after Defaults (no Plots or SessionPlots)');
    g = c2.Figures(1);
    check(max(abs([g.panels(1:2).rect] - [0 0.8 0.5 0.2 0.5 0.8 0.5 0.2])) < 1e-12 && isequal(g.panels(3).rect, [0.05 0.62 0.3 0.15]) ...
        && isequal(vertcat(g.panels.rect), vertcat(cfg.Figures(1).panels.rect)) ...
        && isequal(size(g.panels(4).rect), [1 4]) && isequal(vertcat(c2.Figures(2).panels.rect), [0 0.6 1 0.4; 0 0 1 0.6]), ...
        'each panel''s rect comes back as a row of four, exactly');
    check(g.layout.boxesMean == "outer" && g.layout.padding == 0.3 && isequal(c2.Figures(2).layout, EphysAnalysisConfig.defaults("Figure").layout), ...
        'the layout (outer boxes, a padding of its own) survives save / load; a figure without one keeps the default');
    check(isequal([g.panels.type], types) && isequal([g.panels.id], types + "_1") && g.panels(3).options.stack == "items" ...
        && g.panels(6).options.value == "nUnits" && g.panels(4).options.group == 2, ...
        'every panel type, with its options');
    check(g.panels(2).options.stack == "groups" && g.panels(2).options.stackSpacing == 1.3 && g.panels(2).options.auroc.windows == "sliding" ...
        && g.panels(2).options.auroc.stepSec == 0.02 && isequal(g.panels(2).options.auroc.modulationWindow, [0 0.3]) ...
        && g.panels(2).options.auroc.windowSec == 0.1 && g.panels(5).options.layout == "probe" ...
        && g.panels(8).options.display == "points" && g.panels(8).options.measure == "probability" && g.panels(8).options.baseline.Mode == "ratio" ...
        && g.panels(9).options.param == "Depth" && g.panels(9).options.seriesParam == "TrialType" && isequal(g.panels(9).options.yLim, [0 20]), ...
        'the PSTH''s stack and auroc, the waveforms layout, the rate and tuning options');
    e = g.panels(1).layers(2);
    check(e.source == "events" && e.binding == "fixed" && numel(e.event.sequence) == 2 && e.event.sequence(2).relation == "notFollowedBy" ...
        && isinf(e.event.sequence(2).maxGapSec) && e.event.sequence(1).maxGapSec == 1 && e.event.marker == "|" && e.event.color == "#ff0000" ...
        && e.event.size == 6 && e.name == "licks after a trough", 'an events layer with a sequence');
    check(isequal(g.panels(2).layers(2).units.ids, [3 5]) && g.panels(2).layers(2).aggregate == "mean" && g.panels(2).layers(1).binding == "observation" ...
        && g.panels(2).layers(2).lineStyle == "--" && isequal(g.panels(3).layers(2).channels, [1 2]) && isequal(g.panels(4).layers.channels, [1 2 3]), ...
        'fixed and following layers');
    check(isequal(c2.Figures(2).ref, "default") && isequal(c2.Figures(2).window, "default") && isequal(c2.Figures(2).panels(1).ref, "default") ...
        && isstruct(g.panels(2).window) && isequal(g.panels(2).ref, "default") && isstruct(g.panels(7).window.stop) ...
        && g.panels(7).window.mode == "between" && isequal(g.ref.timeRange, [0 Inf]), '"default" sentinels and overrides');
    check(isequal(g.sessions.datasetKeys, ["S1/a" "S2/b"]) && g.sessions.datasets == "list" && ~g.sessions.enabled && isequal(g.observe.units.classes, "su") && g.observe.units.maxUnits == 4 ...
        && isequal(g.selection.groupBy, ["Depth" "TrialType"]) && isscalar(g.aesthetics) && isstruct(g.panels(1).options.rasterSortEvent) ...
        && g.panels(1).options.rasterSortEvent.edge == "offset" && isnan(g.panels(2).options.fillAlpha) && g.panels(2).options.baseline.Mode == "zscore", ...
        'lists of one and two, an event to sort by, NaN and aesthetics');
    nt2 = g.panels(2).note;
    ov2 = g.panels(2).overlays;
    check(nt2.text == "Stim at 0" + newline + "n = 12" && nt2.placement == "right" && nt2.color == "#1f77b4" && nt2.fontSize == 8 ...
        && isnan(g.panels(1).note.fontSize) && g.panels(1).note.text == "" && numel(ov2) == 2 && isequal([ov2.name], ["stim" "window"]) ...
        && isequal([ov2.shape], ["line" "region"]) && ov2(2).to == 0.25 && ov2(2).faceAlpha == 0.4 && ov2(2).layer == "under" ...
        && all([ov2.panel] == "all") && isempty(g.panels(1).overlays) && contains(txt, '"overlays"'), ...
        'a panel''s note (two lines) and two overlays survive save / load; the other panels keep none');

    % the trial panels: a distribution, a histogram and a scatter, measures with a sequence step, a shift and bin edges
    ct = EphysAnalysisConfig();
    ct.Source.Root = root;
    Ld = layerOf("trialDist");
    Ld.measure.to = struct('line', "Platform", 'edge', "offset", 'which', "last");
    Ld.measure.from.sequence = struct('line', "Trough", 'edge', "onset", 'n', 2, 'maxGapSec', 1.5);
    Ld.measure.maxGapSec = 3;
    Ld.measure.label = "Time to leave";
    Ld2 = layerOf("trialDist");
    Ld2.measure = struct('kind', "param", 'param', "RespLatency", 'unit', "s");
    Ld2.color = "#d62728";
    Lh = layerOf("trialHist");
    Lh.measure = struct('kind', "count", 'from', struct('line', "Stim", 'offsetParam', "RespLatency"), 'to', struct('line', "Trough", 'edge', "onset"), 'maxGapSec', 2);
    Ls = layerOf("trialScatter");
    Ls.measure.kind = "duration";
    Ls.measure.from.line = "Platform";
    Ls.xMeasure.direction = "before";
    Ls.xMeasure.unit = "s";
    trialFig = struct('id', "trials", 'panels', {{ ...
        struct('type', "trialDist", 'rect', [0 0.5 0.5 0.5], 'layers', [Ld Ld2], 'selection', struct('groupBy', "TrialType"), ...
            'options', struct('categories', "param", 'categoryParam', "Depth", 'categoryBins', [0 100 250 500], 'series', "layer", ...
            'display', "box", 'test', "kruskalwallis", 'testPairs', "first", 'adjust', "bh", 'testAlpha', 0.01, 'yScale', "log")), ...
        struct('type', "trialHist", 'rect', [0.5 0.5 0.5 0.5], 'layers', Lh, ...
            'options', struct('series', "param", 'seriesParam', "Depth", 'seriesBins', 3, 'display', "ecdf", 'binMode', "width", 'binWidth', 0.5, 'xLim', [0 5])), ...
        struct('type', "trialScatter", 'rect', [0 0 1 0.5], 'layers', Ls, ...
            'options', struct('series', "groups", 'fit', "poly2", 'marginals', true, 'marginalSize', 0.3, 'xScale', "log", 'alpha', 0.4))}});
    ct = ct.addFigure(trialFig);
    ftr = fullfile(root, 'trials.json');
    ct.save(ftr);
    txtT = fileread(ftr);
    ctl = EphysAnalysisConfig.load(ftr);
    gt = ctl.Figures(1);
    md = gt.panels(1).layers(1).measure;
    check(ct.isequalConfig(ctl) && isempty(ctl.LoadWarnings) && isequal([gt.panels.type], trialTypes) && gt.observe.data == "dataset" ...
        && contains(txtT, '"measure"') && contains(txtT, '"xMeasure"') && contains(txtT, '"categoryBins"'), ...
        'a figure of a trial distribution, histogram and scatter survives save / load exactly');
    check(md.to.which == "last" && md.to.line == "Platform" && isscalar(md.from.sequence) && md.from.sequence.n == 2 ...
        && md.from.sequence.maxGapSec == 1.5 && md.maxGapSec == 3 && md.label == "Time to leave" && isinf(gt.panels(3).layers.measure.maxGapSec) ...
        && gt.panels(1).layers(2).measure.kind == "param" && gt.panels(1).layers(2).measure.param == "RespLatency" ...
        && gt.panels(1).layers(2).measure.unit == "s" && gt.panels(1).layers(2).color == "#d62728" ...
        && gt.panels(2).layers.measure.from.offsetParam == "RespLatency" && gt.panels(2).layers.measure.kind == "count" ...
        && gt.panels(3).layers.measure.kind == "duration" && gt.panels(3).layers.xMeasure.direction == "before" ...
        && gt.panels(3).layers.xMeasure.unit == "s" && gt.panels(3).layers.xMeasure.from.line == "Trial", ...
        'the measures: a sequence step, which last, a gap, a label, a parameter, a shift by a parameter, a scatter''s x measure');
    check(isequal(gt.panels(1).options.categoryBins, [0 100 250 500]) && gt.panels(1).options.categoryParam == "Depth" ...
        && gt.panels(1).options.display == "box" && gt.panels(1).options.testAlpha == 0.01 && gt.panels(1).options.yScale == "log" ...
        && isequal(gt.panels(1).selection.groupBy, "TrialType") && gt.panels(2).options.seriesBins == 3 ...
        && gt.panels(2).options.display == "ecdf" && isequal(gt.panels(2).options.xLim, [0 5]) && gt.panels(2).options.binWidth == 0.5 ...
        && gt.panels(3).options.marginals && gt.panels(3).options.marginalSize == 0.3 && gt.panels(3).options.fit == "poly2" ...
        && gt.panels(3).options.alpha == 0.4 && isempty(gt.panels(1).options.seriesBins), ...
        'the trial options: bin edges, a bin count, [] bins, a panel''s own selection, the scales, the scatter''s marginals and fit');

    s = cfg.toStruct();
    s.Figures(1).bogus = 1;
    s.Figures(1).observe.qux = 1;
    s.Figures(1).panels(1).foo = 1;
    s.Figures(1).panels(1).layers(1).bar = 1;
    s.Figures(1).panels(1).options.baz = 1;
    f2 = fullfile(root, 'unknown.json');
    writeJsonFile(f2, s, NonFinite="string");
    ws = warning('off', 'EphysAnalysisConfig:LoadWarnings');
    c3 = EphysAnalysisConfig.load(f2);
    warning(ws);
    w = strjoin(c3.LoadWarnings, " | ");
    check(contains(w, "Figures: dropped unknown field(s)") && contains(w, "Figures(1).bogus") && contains(w, "Figures(1).observe.qux") ...
        && contains(w, "Figures(1).panels(1).foo") && contains(w, "Figures(1).panels(1).layers(1).bar") ...
        && contains(w, "Figures(1).panels(1).options.baz") && ~contains(w, "top-level"), ...
        'unknown figure, observe, panel, layer and options fields are dropped and listed in LoadWarnings');
    check(c3.isequalConfig(cfg), 'and the rest loads unchanged');
    check(~contains(txt, '"common"'), 'the file holds no figure-level options block and no panel link flag: each panel''s options are its own');
    fj = fullfile(root, 'template.json');
    rpt = EphysAnalysisConfig();
    rpt = rpt.addFigure("rasterPsth");
    rpt.save(fj);
    check(rpt.isequalConfig(EphysAnalysisConfig.load(fj)), 'the rasterPsth template round-trips');
    rn4 = EphysAnalysisConfig();
    rn4 = rn4.addFigure("rasterPsth");
    rn4 = rn4.addFigure("continuous", Id="ct4");
    rn4 = rn4.addFigure("heatmap", Id="hm4");
    rn4.Figures(1).observe.perGroup = true;
    rn4.Figures(1).panels(2).selection = struct('groupBy', "TrialType", 'filter', "Depth > 0");
    rn4.Figures(2).panels.options.trials = "faint";
    rn4.Figures(2).panels.options.maxTrials = 25;
    rn4.Figures(3).panels.options.rows = "trials";
    rn4.Figures(3).panels.options.rasterSort = "Depth";
    rn4.Figures(3).panels.options.rasterSortOrder = "descending";
    rn4.save(fj);
    rn5 = EphysAnalysisConfig.load(fj);
    check(rn4.isequalConfig(rn5) && isempty(rn5.LoadWarnings) && rn5.Figures(1).observe.perGroup ...
        && isequal(rn5.Figures(1).panels(2).selection.groupBy, "TrialType") && rn5.Figures(1).panels(2).selection.filter == "Depth > 0" ...
        && isequal(rn5.Figures(1).panels(1).selection, "default") && rn5.Figures(2).panels.options.trials == "faint" ...
        && rn5.Figures(2).panels.options.maxTrials == 25 && rn5.Figures(3).panels.options.rows == "trials" ...
        && rn5.Figures(3).panels.options.rasterSort == "Depth" && rn5.Figures(3).panels.options.rasterSortOrder == "descending", ...
        'perGroup, a panel''s own selection, continuous trials / maxTrials and a heat map of trials survive save / load');
    v = jsondecode('[{"id": "a", "panels": [{"type": "raster"}]}, {"layout": {"padding": 0.3}, "panels": {"type": "psth", "rect": [0, 0, 1, 0.5]}}]');
    c4 = EphysAnalysisConfig();
    c4.Figures = v;
    check(iscell(v) && isequal(c4.figureIds(), ["a" "Blank units"]) && c4.Figures(1).panels.id == "raster_1" ...
        && c4.Figures(2).layout.padding == 0.3 && c4.Figures(2).layout.boxesMean == "plot" && isequal(c4.Figures(2).panels.rect, [0 0 1 0.5]), ...
        'a cell Figures from jsondecode (figures with different fields)');
    c5 = EphysAnalysisConfig(struct('schema', EphysAnalysisConfig.Schema, 'version', EphysAnalysisConfig.Version, 'Figures', struct('id', "solo")));
    check(isequal(c5.figureIds(), "solo") && isempty(c5.LoadWarnings), 'one figure as a JSON object (not a list)');
    s = rmfield(cfg.toStruct(), 'Figures');
    fo = fullfile(root, 'no_figures.json');
    writeJsonFile(fo, s, NonFinite="string");
    co = EphysAnalysisConfig.load(fo);
    check(isempty(co.Figures) && isstruct(co.Figures) && isempty(co.LoadWarnings), ...
        'a config file without Figures loads with none and no warning');
end

if S.sec("5", "config: panel placement")
    rectsOf = @(F) vertcat(F.panels.rect);
    near = @(a, b) isequal(size(a), size(b)) && max(abs(a(:) - b(:))) < 1e-12;

    % placePanel: the first panel, the free space, beside an anchor, at a rect
    f = EphysAnalysisConfig.normalizeFigure(struct());
    f = place(f, struct('type', "raster", 'rect', [0.2 0.2 0.1 0.1]), "left", "nobody");
    check(isscalar(f.panels) && f.panels.id == "raster_1" && isequal(f.panels.rect, [0 0 1 1]), ...
        'placePanel: the first panel fills the page, whatever the place asked (no anchor needed, a rect given not used)');
    f = place(f, struct('type', "psth"), "below", "raster_1");
    check(isequal(rectsOf(f), [0 0.5 1 0.5; 0 0 1 0.5]) && f.panels(2).id == "psth_1", ...
        'below: the anchor keeps its top half, the new panel takes the bottom half, flush');
    a1 = place(f, struct('type', "psth"), "above", "psth_1");
    l1 = place(f, struct('type', "psth"), "left", "raster_1");
    r1 = place(f, struct('type', "psth"), "right", "raster_1");
    check(isequal(rectsOf(a1), [0 0.5 1 0.5; 0 0 1 0.25; 0 0.25 1 0.25]) && a1.panels(3).id == "psth_2" ...
        && isequal(rectsOf(l1), [0.5 0.5 0.5 0.5; 0 0 1 0.5; 0 0.5 0.5 0.5]) ...
        && isequal(rectsOf(r1), [0 0.5 0.5 0.5; 0 0 1 0.5; 0.5 0.5 0.5 0.5]), ...
        'above / left / right: the anchor''s rect split in two flush halves, the new panel on that side; the others unmoved');
    q = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('id', "A", 'type', "psth", 'rect', [0 0.5 0.5 0.5])}}));
    q1 = place(q, struct('id', "B", 'type', "psth"));
    q2 = place(q1, struct('id', "C", 'type', "psth"));
    check(isequal(q1.panels(2).rect, [0 0 1 0.5]) && isequal(q2.panels(3).rect, [0.5 0.5 0.5 0.5]) && isequal(q2.panels(1).rect, [0 0.5 0.5 0.5]), ...
        'free (the default): the largest empty space (two of one area: the lower), then the corner left; no panel moves');
    full = place(q2, struct('id', "D", 'type', "psth"), "free", "C");
    check(isequal(full.panels(3).rect, [0.5 0.75 0.5 0.25]) && isequal(full.panels(4).rect, [0.5 0.5 0.5 0.25]) ...
        && strcmp(errorId(@() place(q2, struct('type', "psth"))), 'EphysAnalysisConfig:NoRoom'), ...
        'free on a full page: below the anchor; with no anchor: NoRoom');
    g = place(q, struct('id', "R", 'type', "psth"), "rect", "", [0.5 -0.25 0.75 0.5]);
    check(isequal(g.panels(2).rect, [0.5 0 0.5 0.25]) && isequal(g.panels(1).rect, q.panels(1).rect) ...
        && strcmp(errorId(@() place(q, struct('type', "psth"), "rect", "", [1.2 0 0.5 0.5])), 'EphysAnalysisConfig:BadRect') ...
        && strcmp(errorId(@() place(q, struct('type', "psth"), "rect", "", [0 0 NaN 1])), 'EphysAnalysisConfig:BadRect') ...
        && strcmp(errorId(@() place(q, struct('type', "psth"), "rect")), 'EphysAnalysisConfig:BadRect'), ...
        '"rect": the rect given, clipped to the page, no anchor needed; nothing left on the page, not 4 finite numbers or none: BadRect');
    check(strcmp(errorId(@() place(q, struct('type', "psth"), "below", "Z")), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() place(q, struct('type', "psth"), "below")), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() place(q, struct('id', "A", 'type', "psth"), "rect", "", [0 0 1 1])), 'EphysAnalysisConfig:DuplicatePanelId') ...
        && strcmp(errorId(@() remove(q, "Z")), 'EphysAnalysisConfig:NoPanel'), ...
        'placePanel / removePanel: NoPanel (no or an unknown anchor), DuplicatePanelId');
    x = remove(a1, "psth_1");
    check(isequal([x.panels.id], ["raster_1" "psth_2"]) && isequal(rectsOf(x), [0 0.5 1 0.5; 0 0.25 1 0.25]) ...
        && isequal(EphysAnalysisConfig.freeRect(x), [0 0 1 0.25]) && isempty(remove(remove(x, "psth_2"), "raster_1").panels), ...
        'removePanel: the panel goes, nothing else moves (its space is free again); the last one leaves no panels');

    % placeBlock: a whole figure's panels as one block, its arrangement kept
    blk = EphysAnalysisConfig.normalizeFigure(FT.Figure{1});   % raster_1 over psth_1, flush
    one = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('type', "psth", 'rect', [0 0.5 1 0.5])}}));
    [pb, pids] = EphysAnalysisConfig.placeBlock(one, blk);
    check(isequal(pids, ["raster_1" "psth_2"]) && isequal([pb.panels.type], ["psth" "raster" "psth"]) ...
        && isequal(rectsOf(pb), [0 0.5 1 0.5; 0 0.25 1 0.25; 0 0 1 0.25]) && isequaln(pb.panels(3).layers, blk.panels(2).layers) ...
        && isequaln(pb.layout, one.layout), ...
        'placeBlock: in the free space, the block''s page mapped onto it (still flush), an id taken made free; the figure keeps its layout');
    [pr, ~] = EphysAnalysisConfig.placeBlock(one, blk, "right", "psth_1");
    pa = EphysAnalysisConfig.placeBlock(one, blk, "above", "psth_1");
    check(isequal(rectsOf(pr), [0 0.5 0.5 0.5; 0.5 0.75 0.5 0.25; 0.5 0.5 0.5 0.25]) ...
        && isequal(rectsOf(pa), [0 0.5 1 0.25; 0 0.875 1 0.125; 0 0.75 1 0.125]), ...
        'beside an anchor: the anchor''s half on that side holds the block, in its proportions');
    side = blk;
    side.panels(1).rect = [0 0 0.25 1];
    side.panels(2).rect = [0.25 0 0.75 1];
    ps = EphysAnalysisConfig.placeBlock(one, side, "rect", "", [0.2 0.1 0.8 0.4]);
    check(near(rectsOf(ps), [0 0.5 1 0.5; 0.2 0.1 0.2 0.4; 0.4 0.1 0.6 0.4]), ...
        'a block side by side, at a rect: x'' = x0 + x w0, y'' = y0 + y h0, the sizes scaled');
    own = blk;
    own.ref = EphysAnalysisConfig.defaults("EventRef");
    own.ref.line = "Stim";
    own.panels(2).ref = EphysAnalysisConfig.defaults("EventRef");
    own.panels(2).ref.line = "Lick";
    po = EphysAnalysisConfig.placeBlock(one, own, "below", "psth_1", Alignment="own");
    pf = EphysAnalysisConfig.placeBlock(one, own, "below", "psth_1");
    pe = EphysAnalysisConfig.placeBlock(EphysAnalysisConfig.normalizeFigure(struct()), blk, "left", "nobody");
    check(isstruct(po.panels(2).ref) && po.panels(2).ref.line == "Stim" && po.panels(3).ref.line == "Lick" ...
        && isequal(po.panels(2).window, "default") && isequal(pf.panels(2).ref, "default") ...
        && isequaln(pe.panels, blk.panels), ...
        'Alignment "own": the block''s own event where its panels took the figure''s (a panel''s own kept); a figure without panels takes the block whole');
    check(strcmp(errorId(@() EphysAnalysisConfig.placeBlock(one, EphysAnalysisConfig.normalizeFigure(struct()))), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() EphysAnalysisConfig.placeBlock(one, blk, "below", "Z")), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() EphysAnalysisConfig.placeBlock(one, blk, "below")), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() EphysAnalysisConfig.placeBlock(full, blk)), 'EphysAnalysisConfig:NoRoom'), ...
        'placeBlock: NoPanel (a block without panels, no or an unknown anchor), NoRoom (a full page, no anchor)');

    % freeRect, rectOverlaps, panelOrder, orderPanel
    fr0 = EphysAnalysisConfig.normalizeFigure(struct());
    L3 = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('id', "a", 'type', "psth", 'rect', [0 0 0.5 1]), ...
        struct('id', "b", 'type', "psth", 'rect', [0.5 0.6 0.5 0.4])}}));
    thin = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('id', "a", 'type', "psth", 'rect', [0 0 0.95 1])}}));
    check(isequal(EphysAnalysisConfig.freeRect(fr0), [0 0 1 1]) && isequal(EphysAnalysisConfig.freeRect(L3), [0.5 0 0.5 0.6]) ...
        && isempty(EphysAnalysisConfig.freeRect(thin)) && near(EphysAnalysisConfig.freeRect(thin, MinSize=0.01), [0.95 0 0.05 1]) ...
        && isempty(EphysAnalysisConfig.freeRect(full)), ...
        'freeRect: the whole page, the largest gap (flush against its neighbors), none under MinSize, none on a full page');
    ov = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('id', "a", 'type', "psth", 'rect', [0 0 0.6 0.6]), ...
        struct('id', "b", 'type', "psth", 'rect', [0.5 0.5 0.5 0.5]), struct('id', "c", 'type', "psth", 'rect', [0.6 0 0.4 0.5]), ...
        struct('id', "d", 'type', "psth", 'rect', [0.597 0 0.003 0.5]), struct('id', "e", 'type', "psth", 'rect', [0 0 0.1 0.1])}}));
    check(isequal(EphysAnalysisConfig.rectOverlaps(ov), [1 2; 1 5]) && isempty(EphysAnalysisConfig.rectOverlaps(f)) ...
        && isequal(size(EphysAnalysisConfig.rectOverlaps(fr0)), [0 2]), ...
        'rectOverlaps: pairs sharing more than RectTol both ways (flush and a hair deep do not)');
    rd = EphysAnalysisConfig.normalizeFigure(struct('panels', {{struct('id', "low", 'type', "psth", 'rect', [0 0 1 0.3]), ...
        struct('id', "right", 'type', "psth", 'rect', [0.5 0.3 0.5 0.7]), struct('id', "left", 'type', "psth", 'rect', [0 0.3 0.5 0.6999])}}));
    check(isequal(EphysAnalysisConfig.panelOrder(rd), [3 2 1]) && isequal(EphysAnalysisConfig.panelOrder(fr0), zeros(1, 0)) ...
        && isequal(EphysAnalysisConfig.panelOrder(a1), [1 3 2]), ...
        'panelOrder: top first, then left to right (tops within 0.0005 level)');
    Rd = rectsOf(rd);
    [o1, k1] = EphysAnalysisConfig.orderPanel(rd, "low", 1);
    [o2, k2] = EphysAnalysisConfig.orderPanel(rd, "low", -1);
    [o3, k3] = EphysAnalysisConfig.orderPanel(rd, "left", -Inf);
    [o4, k4] = EphysAnalysisConfig.orderPanel(rd, "low", Inf);
    check(isequal([o1.panels.id], ["right" "low" "left"]) && k1 == 2 && isequaln(o2, rd) && k2 == 1 ...
        && isequal([o3.panels.id], ["left" "low" "right"]) && k3 == 1 && isequal([o4.panels.id], ["right" "left" "low"]) && k4 == 3 ...
        && isequal(rectsOf(o1), Rd([2 1 3], :)) && strcmp(errorId(@() EphysAnalysisConfig.orderPanel(rd, "zz", 1)), 'EphysAnalysisConfig:NoPanel'), ...
        'orderPanel: forward / back one place, to the front / back (Inf), stopping at the ends; the rects ride along; NoPanel');

    % figureNeighbors, figureRectConvert
    N = figureNeighbors([0 0.5 1 0.5; 0 0 0.6 0.5; 0.6 0 0.4 0.4]);
    check(N.below(1, 2) && N.above(2, 1) && ~N.below(1, 3) && ~N.below(2, 1) && N.right(2, 3) && ~N.left(2, 3) && N.left(3, 2) ...
        && N.flushV(1, 2) && N.flushV(2, 1) && ~N.flushV(1, 3) && ~N.flushH(1, 2) && N.flushH(2, 3) ...
        && N.inColumn(1, 2) && N.inColumn(1, 3) && ~N.inColumn(2, 3) && ~any(diag(N.inColumn)) && abs(N.xShare(1, 3) - 1) < 1e-12 && abs(N.xShare(2, 3)) < 1e-12 ...
        && abs(N.gapY(1, 3) - 0.1) < 1e-12 && abs(N.gapX(2, 3)) < 1e-12 && abs(N.gapX(1, 2) + 0.6) < 1e-12 && all(isnan(diag(N.gapX))), ...
        'figureNeighbors: below / above by a touching edge and half the narrower width, left / right, flush, a column, shares and gaps (signed)');
    N2 = figureNeighbors([0 0.5 1 0.5; 0 0.2 1 0.29], 0.005);
    N3 = figureNeighbors([0 0.5 1 0.5; 0 0.2 1 0.297], 0.005);
    check(~N2.below(1, 2) && N2.inColumn(1, 2) && N3.below(1, 2) && N3.flushV(1, 2), 'figureNeighbors: a gap over TOL is no touch; one within TOL is');
    R = [0 0.5 1 0.5; 0.1 0.2 0.3 0.4];
    cmR = figureRectConvert(R, "normalized", "cm", [18 12], 150, "rect");
    check(near(cmR, [0 6 18 6; 1.8 2.4 5.4 4.8]) && near(figureRectConvert(R, "normalized", "%", [], [], "rect"), 100 * R) ...
        && near(figureRectConvert(cmR, "cm", "normalized", [18 12], 150, "rect"), R) ...
        && near(figureRectConvert(figureRectConvert(R, "normalized", "px", [18 12], 300, "rect"), "px", "in", [18 12], 300, "rect"), cmR / 2.54) ...
        && near(figureRectConvert(figureRectConvert(R(2, :), "%", "in", [18 12], 150, "rect"), "in", "%", [18 12], 150, "rect"), R(2, :)) ...
        && near(figureRectConvert(9, "cm", "normalized", [18 12], 150, "x"), 0.5) && near(figureRectConvert(9, "cm", "normalized", [18 12], 150, "y"), 0.75) ...
        && strcmp(errorId(@() figureRectConvert(R, "normalized", "cm")), 'figureRectConvert:NoPage'), ...
        'figureRectConvert: normalized, %, cm, in and px, round trips; x along the width, y along the height; a length needs the page');

    % figureAlign: boxes lined up and spaced evenly (pure)
    R = [0.1 0.6 0.3 0.3; 0.2 0.1 0.3 0.3; 0.5 0.5 0.2 0.2];
    [aL, iL] = figureAlign(R, [1 2], "left");
    aC = figureAlign(R, [2 1], "center", To="first");
    aR = figureAlign(R, 1:3, "right", To="page");
    aT = figureAlign(R, [1 3], "top");
    aM = figureAlign(R, [1 3], "middle");
    aB = figureAlign(R, 3, "bottom", To="page");
    [aH, iH] = figureAlign([0.8 0 0.1 0.2; 0 0.5 0.5 0.2], [1 2], "left", To="first");
    check(near(aL, [0.1 0.6 0.3 0.3; 0.1 0.1 0.3 0.3; R(3, :)]) && isequal(iL.moved, [false true false]) && ~any(iL.held) ...
        && near(aC(1, :), [0.2 0.6 0.3 0.3]) && near(aC(2:3, :), R(2:3, :)) ...
        && near(aR(:, 1), [0.7; 0.7; 0.8]) && near(aR(:, 2:4), R(:, 2:4)) ...
        && near(aT(:, 2), [0.6; 0.1; 0.7]) && near(aM(:, 2), [0.55; 0.1; 0.6]) && near(aB(3, :), [0.5 0 0.2 0.2]) ...
        && near(aH(2, :), [0.5 0.5 0.5 0.2]) && isequal(iH.held, [false true]), ...
        ['figureAlign: left edges to the leftmost, centers to the first, right edges to the page, tops to the highest, ' ...
        'middles to the selection''s middle, one panel''s bottom to the page''s; only those moved; a rect stays on the ' ...
        'page (held)']);
    row = [0 0.5 0.2 0.4; 0.3 0.5 0.2 0.4; 0.75 0.5 0.15 0.4];
    [sE, iE] = figureAlign(row, 1:3, "spaceX");
    [s2, i2] = figureAlign(row, [1 3], "spaceX");
    sG = figureAlign(row, 1:3, "spaceX", Gap=0.05);
    sF = figureAlign(row, [2 1 3], "spaceX", Gap=0.05, To="first");
    sP = figureAlign(row, 1:3, "spaceX", To="page");
    sPg = figureAlign(row, 1:3, "spaceX", Gap=0.05, To="page");
    [~, iN] = figureAlign(row, 1:3, "spaceX", Gap=0.3, To="page");
    grid = [0 0.5 0.3 0.4; 0 0 0.3 0.4; 0.5 0.5 0.2 0.4; 0.8 0 0.2 0.4];
    [sQ, iQ] = figureAlign(grid, 1:4, "spaceX");
    sY = figureAlign([0 0.7 1 0.3; 0 0.3 1 0.2; 0 0 1 0.1], 1:2, "spaceY", Gap=0.1);
    check(near(sE(:, 1), [0; 0.375; 0.75]) && abs(iE.gap - 0.175) < 1e-12 && iE.groups == 3 && near(s2, row) && ~any(i2.moved) && i2.groups == 2 ...
        && near(sG(:, 1), [0; 0.25; 0.5]) && near(sF(:, 1), [0.05; 0.3; 0.55]) && near(sP(:, 1), [0; 0.425; 0.85]) ...
        && near(sPg(:, 1), [0.175; 0.425; 0.675]) && ~iN.room && ~any(iN.moved) ...
        && near(sQ([1 2 4], :), grid([1 2 4], :)) && near(sQ(3, :), [0.45 0.5 0.2 0.4]) && iQ.groups == 3 ...
        && near(sY(2, :), [0 0.4 1 0.2]) && near(sY(3, :), [0 0 1 0.1]), ...
        ['figureAlign: Space evenly across: the outermost stay and the gaps between match (two: nothing to do); a Gap ' ...
        'from the leftmost, or from the first selected; to the page, edge to edge or centered with a Gap, refused when ' ...
        'they do not fit; a grid''s columns move as one; up the page with a Gap, from the topmost']);
    % by the axes and by the labels, through the layout (figurePlace): a panel's labels near the page's edge move its axes in
    lay = struct('size', [400 300], 'top', 0, 'margin', 0, 'scale', 1, 'how', {{'Mode', "plot", 'Padding', 6}}, ...
        'cells', [placeCell([0.3 0.55 0.6 0.4], [20 0 0 0]) placeCell([0.05 0.05 0.7 0.4], [50 0 0 0])]);
    R = [0.3 0.55 0.6 0.4; 0.05 0.05 0.7 0.4];
    xA = figureAlign(R, 1:2, "left", Feature="axes", Layout=lay);
    xL = figureAlign(R, 1:2, "left", Feature="labels", Layout=lay);
    xB = figureAlign(R, 1:2, "left", Layout=lay);
    [xP, iP] = figureAlign(R, 1:2, "left", Feature="axes", To="page", Layout=lay);
    [xQ, iQ] = figureAlign(R, 1:2, "left", Feature="labels", To="page", Layout=lay);
    check(abs(xA(1, 1) - 56 / 400) < 1e-3 && near(xA(2, :), R(2, :)) && abs(xL(1, 1) - 26 / 400) < 1e-3 && near(xB(1, 1), 0.05) ...
        && isequal(iP.held, [true true]) && abs(xP(1, 1) - 26 / 400) < 1e-3 && near(xP(2, :), R(2, :)) ...
        && ~any(iQ.held) && abs(xQ(1, 1) - 26 / 400) < 1e-3 && near(xQ(2, :), R(2, :)) ...
        && strcmp(errorId(@() figureAlign(R, 1:2, "left", Feature="axes")), 'figureAlign:layout'), ...
        sprintf(['figureAlign by the axes: the upper panel moves until its plot area lines up with the lower one''s, ' ...
        'which its 50 px of labels hold in from the page''s edge (x %.4f, want %.4f); by the labels, until their labels ' ...
        'line up (%.4f, want %.4f); by the boxes, the rects; the axes to the page, both held by their labels, the rect ' ...
        'moved only as far as its axes went (%.4f); the labels to the page, the padding from its edge, none held; the ' ...
        'axes need the layout'], xA(1, 1), 56 / 400, xL(1, 1), 26 / 400, xP(1, 1)));

    % apply to all panels, re-link
    ap = EphysAnalysisConfig.normalizeFigure(struct('panels', {{ ...
        struct('id', "p1", 'type', "psth", 'rect', [0 0.75 1 0.25], 'ref', struct('line', "Platform"), ...
            'options', struct('bins', struct('BinSec', 0.05), 'baseline', struct('Mode', "zscore"), 'histStyle', "line", 'yLim', [0 9], ...
            'waveform', struct('mode', "mean"))), ...
        struct('id', "p2", 'type', "psth", 'rect', [0 0.5 1 0.25], 'window', struct('mode', "fixed", 'pre', -1, 'post', 2)), ...
        struct('id', "c1", 'type', "continuous", 'rect', [0 0.25 1 0.25], 'options', struct('statistic', "median")), ...
        struct('id', "h1", 'type', "heatmap", 'rect', [0 0 1 0.25], 'options', struct('order', "peak"))}}));
    [ad, chg] = EphysAnalysisConfig.adoptPanelOptions(ap, "p1");
    check(ad.panels(2).options.bins.BinSec == 0.05 && ad.panels(2).options.baseline.Mode == "zscore" && ad.panels(2).options.histStyle == "line" ...
        && isequal(ad.panels(2).options.yLim, [0 9]) && ad.panels(2).options.waveform.mode == "mean" ...
        && ad.panels(4).options.bins.BinSec == 0.05 && ad.panels(4).options.baseline.Mode == "zscore" && ad.panels(4).options.order == "peak" ...
        && isequaln(ad.panels(3).options, ap.panels(3).options) && isequaln(ad.panels(1), ap.panels(1)) ...
        && isequal(ad.panels(2).window, ap.panels(2).window), ...
        ['adoptPanelOptions: the shared rows go to every panel that has them (the heat map''s bins and baseline), every option to ' ...
        'the panel of the same type; the continuous panel keeps its baseline (it takes no zscore)']);
    check(isequal([chg.id], ["p2" "c1" "h1"]) && isempty(setxor(chg(1).fields, ["bins" "baseline" "histStyle" "yLim" "waveform"])) ...
        && isempty(chg(1).kept) && isempty(chg(2).fields) && chg(2).kept == "baseline" ...
        && isempty(setxor(chg(3).fields, ["bins" "baseline"])) && isempty(chg(3).kept), ...
        'adoptPanelOptions says what changed: each panel''s changed options, and the panel that kept its baseline');
    [ad2, chg2] = EphysAnalysisConfig.adoptPanelOptions(ad, "p2");
    check(isequaln(ad2, ad) && isequal([chg2.id], "c1"), 'applied again: nothing changes (the continuous panel still keeps its baseline)');
    apS = ap;
    apS.panels(1).xSide = "top"; apS.panels(1).ySide = "right"; apS.panels(1).xLabel = "Lag (s)"; apS.panels(1).yLabel = "Rate";
    [adS, chgS] = EphysAnalysisConfig.adoptPanelOptions(apS, "p1");
    check(all([adS.panels.xSide] == "top") && all([adS.panels.ySide] == "right") && all([adS.panels(2:4).xLabel] == "") ...
        && all([adS.panels(2:4).yLabel] == "") && adS.panels(1).xLabel == "Lag (s)" && isequal([chgS.id], ["p2" "c1" "h1"]) ...
        && all(arrayfun(@(c) all(ismember(["xSide" "ySide"], c.fields)), chgS)) && isequaln(adS.panels(3).options, ap.panels(3).options), ...
        'adoptPanelOptions: the axis sides go to every panel, of any type (listed with the changed fields); the label texts stay the panel''s own');
    % Fields=: only those names (a section's Apply to all panels), the sides by the pseudo-names
    [adF, chgF] = EphysAnalysisConfig.adoptPanelOptions(ap, "p1", Fields=["bins" "yLim"]);
    check(adF.panels(2).options.bins.BinSec == 0.05 && isequal(adF.panels(2).options.yLim, [0 9]) ...
        && isequaln(rmfield(adF.panels(2).options, ["bins" "yLim"]), rmfield(ap.panels(2).options, ["bins" "yLim"])) ...
        && adF.panels(4).options.bins.BinSec == 0.05 && isequaln(rmfield(adF.panels(4).options, "bins"), rmfield(ap.panels(4).options, "bins")) ...
        && isequaln(adF.panels(3).options, ap.panels(3).options) && isequaln(adF.panels(1), ap.panels(1)) ...
        && isequal([chgF.id], ["p2" "h1"]) && isempty(setxor(chgF(1).fields, ["bins" "yLim"])) && isequal(chgF(2).fields, "bins") ...
        && all([adF.panels.xSide] == [ap.panels.xSide]), ...
        'adoptPanelOptions Fields=: only the named options are copied, where the type takes them; no side, no other option, no entry for a panel that took none');
    [adB, chgB] = EphysAnalysisConfig.adoptPanelOptions(ap, "p1", Fields="baseline");
    check(adB.panels(2).options.baseline.Mode == "zscore" && isequaln(adB.panels(3).options, ap.panels(3).options) ...
        && isequal([chgB.id], ["p2" "c1" "h1"]) && chgB(2).kept == "baseline" && isequal(chgB(1).fields, "baseline"), ...
        'adoptPanelOptions Fields=: the type''s rule still decides (the continuous panel keeps its baseline, and says so)');
    [adX, chgX] = EphysAnalysisConfig.adoptPanelOptions(apS, "p1", Fields=["xSide" "ySide"]);
    check(all([adX.panels.xSide] == "top") && all([adX.panels.ySide] == "right") && isequal([chgX.id], ["p2" "c1" "h1"]) ...
        && all(arrayfun(@(c) isequal(c.fields, ["xSide" "ySide"]), chgX)) && all(arrayfun(@(i) isequaln(adX.panels(i).options, apS.panels(i).options), 1:4)) ...
        && all([adX.panels(2:4).xLabel] == ""), ...
        'adoptPanelOptions Fields=["xSide" "ySide"]: the sides go to every panel and no option');
    adY = EphysAnalysisConfig.adoptPanelOptions(apS, "p1", Fields="ySide");
    adN = EphysAnalysisConfig.adoptPanelOptions(apS, "p1", Fields=string.empty(1, 0));
    check(all([adY.panels.ySide] == "right") && all([adY.panels(2:4).xSide] == [ap.panels(2:4).xSide]) && isequaln(adN, apS) ...
        && isequaln(EphysAnalysisConfig.adoptPanelOptions(apS, "p1"), adS), ...
        'adoptPanelOptions Fields=: "ySide" alone leaves the x sides; none copies nothing; left out is the old behavior');
    al = EphysAnalysisConfig.adoptPanelAlignment(ap, "p1");
    al2 = EphysAnalysisConfig.adoptPanelAlignment(ap, "p2");
    check(isstruct(al.ref) && al.ref.line == "Platform" && isequal(al.window, "default") && all([al.panels.ref] == "default") ...
        && all([al.panels.window] == "default") && isequal(al2.ref, "default") && al2.window.pre == -1, ...
        'adoptPanelAlignment: the panel''s own ref / window become the figure''s; every panel follows it');
    rl = EphysAnalysisConfig.relinkPanels(ap);
    check(all([rl.panels.ref] == "default") && all([rl.panels.window] == "default") ...
        && all(arrayfun(@(i) isequaln(rl.panels(i).options, ap.panels(i).options), 1:4)), ...
        'relinkPanels: every panel''s ref, window and selection linked again; the options stay each panel''s own');
    check(strcmp(errorId(@() EphysAnalysisConfig.adoptPanelOptions(ap, "zz")), 'EphysAnalysisConfig:NoPanel') ...
        && strcmp(errorId(@() EphysAnalysisConfig.adoptPanelAlignment(ap, "zz")), 'EphysAnalysisConfig:NoPanel'), ...
        'adoptPanelOptions / adoptPanelAlignment: NoPanel');
end

if S.sec("6", "config: validate")
    base = EphysAnalysisConfig();
    base.Source.Root = root;
    base = base.addFigure(Id="figure_1");   % an id of its own: the edits below keep it
    check(isempty(figIssues(base)), 'the rasterPsth figure validates clean');
    tc = base;
    for t = FT.Template.'
        tc = tc.addFigure(t, Id="t_" + t);
    end
    I = figIssues(tc);
    check(isempty(I(~startsWith(I.Field, "t_blank."), :)), 'every template validates clean but blank');
    check(has(tc, "t_blank.panels", "warning"), 'a blank figure has no panels');
    nf = EphysAnalysisConfig();
    nf.Source.Root = root;
    nf = nf.addFigure();
    I = nf.validate(CheckPaths=false);
    nf.Figures(1).enabled = false;
    I0 = nf.validate(CheckPaths=false);
    check(~any(I.Field == "enabled" & I.Severity == "error") && any(I0.Section == "Figures" & I0.Field == "enabled" ...
        & I0.Severity == "error" & I0.Message == "No figure is enabled."), ...
        'the "nothing enabled" rule counts figures: one enabled figure is something to run; none is "No figure is enabled."');

    % 1. ids
    b = base.addFigure("psth", Id="Figure_1");
    check(has(b, "Figure_1.id", "error"), 'figure ids that name the same files');
    b = base.addFigure("psth", Id="a:b");
    check(has(b, "a:b.id", "error"), 'a figure id that is not file-name safe');

    % 2. observe
    b = base; b.Figures(1).observe.data = "bogus";
    check(has(b, "figure_1.observe.data", "error"), 'observe.data is one of ObserveData');
    b = base; b.Figures(1).observe.channels = 0.5;
    check(has(b, "figure_1.observe.channels", "error"), 'observe.channels are whole numbers >= 1');
    b = base; b.Figures(1).observe.units.maxUnits = 0;
    check(has(b, "figure_1.observe.units.maxUnits", "error"), 'observe.units.maxUnits >= 1');
    b = base; b.Figures(1).sessions.datasets = "some";
    check(has(b, "figure_1.sessions.datasets", "error"), 'sessions.datasets is ticked or list');
    b = base; b.Figures(1).sessions.enabled = true; b.Figures(1).sessions.datasets = "list";
    check(has(b, "figure_1.sessions.datasetKeys", "warning"), 'a session figure''s "list" without dataset keys warns');
    b = base; b.Figures(1).observe.data = "dataset";
    check(has(b, "figure_1.observe.data", "error"), 'a layer following a dataset observation');
    b = base.addFigure("probemap", Id="pm"); b.Figures(2).observe.data = "units";
    check(has(b, "pm.observe.data", "warning") && ~has(base.addFigure("probemap", Id="pm"), "pm.observe.data", "warning"), ...
        'a unit observation that no layer follows warns (the probe map template observes the dataset: no warning)');
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).observe.data = "MUA";
    check(has(b, "ct.continuous_1.layers(1).source", "warning"), 'an LFP layer following a MUA channel warns (the channel''s number)');
    auxFollow = layerOf("continuous"); auxFollow.source = "AUX";
    b = base; b.Figures(1) = place(b.Figures(1), struct('type', "continuous", 'layers', auxFollow), "below", "psth_1");
    check(has(b, "figure_1.continuous_1.layers(1).binding", "error"), 'AUX cannot follow a unit (no recording channel)');
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).panels.layers.source = "AUX";   % it observes LFP
    I = figIssues(b);
    check(any(I.Field == "ct.continuous_1.layers(1).binding" & I.Severity == "error" ...
        & I.Message == "AUX has no recording channel: bind it to fixed channels.") && ~has(b, "ct.continuous_1.layers(1).source", "warning"), ...
        'AUX cannot follow an LFP channel (no recording channel): an error, as the compute skips it');
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).observe.data = "AUX";
    I = figIssues(b);
    check(any(I.Field == "ct.continuous_1.layers(1).binding" & I.Severity == "error" ...
        & I.Message == "The observed AUX channel has no recording channel for LFP to follow.") && ~has(b, "ct.continuous_1.layers(1).source", "warning"), ...
        'an LFP layer cannot follow an AUX channel (no recording channel): an error, as the compute skips it');

    % 3. the layout and the panels' places
    b = base; b.Figures(1).layout.boxesMean = "cell";
    b2 = base; b2.Figures(1).layout.padding = -0.1;
    b3 = base; b3.Figures(1).layout.padding = Inf;
    check(has(b, "figure_1.layout.boxesMean", "error") && has(b2, "figure_1.layout.padding", "error") && has(b3, "figure_1.layout.padding", "error"), ...
        'layout.boxesMean is plot or outer; layout.padding a finite length >= 0');
    b = base; b.Figures(1).layout = struct('boxesMean', "outer", 'padding', 0);
    check(isempty(figIssues(b)), 'outer boxes with no padding: clean');
    rectMsg = "A panel's rect is [x y width height], inside 0-1 of the page, with a positive width and height.";
    bad = {[0 0 1 1.01], [-0.1 0 0.5 0.5], [0.6 0 0.5 0.5], [0 0 0 1], [0 0 1 -0.5], [0 0 NaN 1], [0 0 1]};
    ok = true;
    for i = 1:numel(bad)
        b = base; b.Figures(1).panels(1).rect = bad{i};
        ok = ok && isequal(issueMessages(b, "figure_1.raster_1.rect"), rectMsg);
    end
    check(ok, 'a rect outside the page, without a width or height, not finite or not 4 numbers: one error, at the panel''s rect');
    b = base; b.Figures(1).panels(1).rect = [0 0.4 1 0.6];
    I = figIssues(b);
    check(isequal(I.Field, "figure_1.psth_1.rect") && I.Severity == "warning" ...
        && I.Message == "Panels ""raster_1"" and ""psth_1"" overlap: the later one is drawn on top.", ...
        'overlapping panels warn, at the later one''s rect: it is drawn on top');
    b = base; b.Figures(1).panels(1).rect = [0 0.497 1 0.503];
    b2 = base; b2.Figures(1).panels(1).rect = [0 0.6 1 0.4];
    check(isempty(figIssues(b)) && isempty(figIssues(b2)), 'two panels a hair into each other (under RectTol), or apart: clean');
    lg = base.addFigure(struct('panels', {{struct('type', "psth", 'layers', layerOf("psth"), 'rect', [0 0 0.75 1]), ...
        struct('type', "legend", 'rect', [0.75 0 0.25 1])}}), Id="lg");
    check(isempty(figIssues(lg)), 'a PSTH beside a legend panel: clean (the legend panel draws no layer and is not warned for it)');
    b = lg; b.Figures(2) = place(b.Figures(2), struct('type', "legend"), "below", "legend_1");
    I = figIssues(b);
    check(isequal(I.Field, "lg.legend_2.type") && I.Severity == "error" && I.Message == "A figure has one legend panel at most (legend_1, legend_2).", ...
        'a second legend panel: an error');
    b = lg; b.Figures(2).panels(2).options = struct('orientation', "diagonal", 'align', "middle", 'valign', "center", 'columns', 1.5);
    o0 = "lg.legend_1.options.";
    b2 = lg; b2.Figures(2).panels(2).options.columns = -1;
    b3 = lg; b3.Figures(2).panels(2).layers = layerOf("raster");
    check(has(b, o0 + "orientation", "error") && has(b, o0 + "align", "error") && has(b, o0 + "valign", "error") && has(b, o0 + "columns", "error") ...
        && has(b2, o0 + "columns", "error") && has(b3, "lg.legend_1.layers", "warning") && ~any(figIssues(b3).Severity == "error"), ...
        'a legend panel''s orientation, align, valign and whole columns >= 0; a layer on it warns (it draws none)');

    % 4. panels
    b = base; b.Figures(1).panels(1).type = "violin";
    check(has(b, "figure_1.raster_1.type", "error"), 'an unknown panel type');

    % 5. layers
    evL = layerOf("raster"); evL.source = "events"; evL.binding = "fixed"; evL.event.line = "Stim";
    b = base; b.Figures(1).panels(1).layers(1).source = "spikes";
    check(has(b, "figure_1.raster_1.layers(1).source", "error"), 'a layer source not in FigureSources');
    b = base.addFigure("waveforms", Id="wf"); b.Figures(2).panels.layers.source = "LFP";
    I = figIssues(b);
    check(any(I.Field == "wf.waveforms_1.layers(1).source" & I.Severity == "error" ...
        & I.Message == "A unit waveforms panel draws unit-summary layers, not LFP."), 'a source the panel type does not draw');
    b = base; b.Figures(1).panels(1).layers(1).source = "trials";
    check(has(b, "figure_1.raster_1.layers(1).source", "error"), 'a trials layer on a raster: an error (trials layers go on the trial panels only)');
    b = base; b.Figures(1).panels(1).layers(1).binding = "both";
    check(has(b, "figure_1.raster_1.layers(1).binding", "error"), 'binding is observation or fixed');
    b = base; ev2 = evL; ev2.binding = "observation"; b.Figures(1).panels(1).layers(2) = ev2;
    check(has(b, "figure_1.raster_1.layers(2).binding", "error"), 'an events layer is always fixed');
    b = base.addFigure("heatmap", Id="hm"); b.Figures(2).panels.layers.binding = "observation";
    check(has(b, "hm.heatmap_1.layers(1).binding", "error"), 'a heat map''s layers are fixed');
    b = base; b.Figures(1).panels(1).layers(1).enabled = false;
    check(has(b, "figure_1.raster_1.layers", "warning"), 'a panel without an enabled layer warns');
    b = base.addFigure("waveforms", Id="wf"); b.Figures(2).panels.layers(2) = layerOf("waveforms");
    check(has(b, "wf.waveforms_1.layers", "warning"), 'two layers on a one-layer type warn');
    b = base; b.Figures(1).panels(2).layers(1).binding = "fixed";
    b2 = b; b2.Figures(1).panels(2).layers(1).units.ids = [1 2];
    check(has(b, "figure_1.psth_1.layers(1).units.maxUnits", "warning") && ~has(b2, "figure_1.psth_1.layers(1).units.maxUnits", "warning"), ...
        'a fixed layer of possibly more than 8 units drawn each in a PSTH warns');
    b = base.addFigure("heatmap", Id="hm"); b.Figures(2).panels.type = "psth";   % a heat map's fixed all-units layer, its panel made a PSTH
    check(has(b, "hm.heatmap_1.layers(1).units.maxUnits", "warning"), ...
        'so does a heat map''s fixed all-units layer left in a panel made a PSTH (the app makes it follow the observation)');
    b = base; b.Figures(1).panels(1).layers(1).aggregate = "sum";
    check(has(b, "figure_1.raster_1.layers(1).aggregate", "error"), 'aggregate is each or mean');
    b = base; b.Figures(1).panels(1).layers(1).units.maxUnits = 0;
    check(has(b, "figure_1.raster_1.layers(1).units.maxUnits", "error"), 'a layer''s maxUnits >= 1');
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).panels.layers.channels = 1.5;
    check(has(b, "ct.continuous_1.layers(1).channels", "error"), 'a layer''s channels are whole numbers >= 1');
    b = base; b.Figures(1).panels(1).type = "behavior";
    check(has(b, "figure_1.raster_1.type", "error") && strcmp(errorId(@() base.addFigure("behavior")), 'EphysAnalysisConfig:BadValue'), ...
        'behavior is no panel type, nor a figure template');
    b = base; b.Figures(1).panels(1).layers(1).color = "plaid";
    check(has(b, "figure_1.raster_1.layers(1).color", "warning"), 'a layer color that is not one warns');
    b = base; b.Figures(1).panels(1).layers(1).lineStyle = "~";
    check(has(b, "figure_1.raster_1.layers(1).lineStyle", "error"), 'a layer''s line style');

    % 6. events layers
    b = base; b.Figures(1).panels(1).layers(2) = evL;
    check(isempty(figIssues(b)), 'events marks on a raster with rows validate clean');
    b = base.addFigure("probemap", Id="pm"); b.Figures(2).panels.layers(2) = evL;
    check(has(b, "pm.probemap_1.layers(2).source", "error"), 'events layers only on time panels');
    b = base.addFigure("continuous", Id="ct"); evT = evL; evT.eventsAs = "train"; b.Figures(2).panels.layers(2) = evT;
    b2 = base.addFigure("continuous", Id="ct"); b2.Figures(2).panels.layers(2) = evL;
    check(has(b, "ct.continuous_1.layers(2).eventsAs", "error") && isempty(figIssues(b2)), 'a train only on raster / psth / heatmap (marks on continuous)');
    b = base; evB = evL; evB.eventsAs = "bogus"; b.Figures(1).panels(1).layers(2) = evB;
    check(has(b, "figure_1.raster_1.layers(2).eventsAs", "error"), 'eventsAs is marks, train or span');
    evS = evL; evS.eventsAs = "span";
    b = base; b.Figures(1).panels(1).layers(2) = evS; b.Figures(1).panels(2).layers(2) = evS;
    b2 = base.addFigure("continuous", Id="ct"); b2.Figures(2).panels.layers(2) = evS;
    b3 = base; b3.Figures(1).panels(1).layers(1) = evS;
    check(isempty(figIssues(b)) && isempty(figIssues(b2)) && has(b3, "figure_1.raster_1.layers", "error"), ...
        'spans validate clean on a raster with rows, a PSTH and a continuous panel; a raster of spans alone has no rows');
    b = base; evS2 = evS; evS2.event.spanStyle = "~"; evS2.event.spanWidth = 0; evS2.event.spanAlpha = 2; b.Figures(1).panels(1).layers(2) = evS2;
    check(has(b, "figure_1.raster_1.layers(2).event.spanStyle", "error") && has(b, "figure_1.raster_1.layers(2).event.spanWidth", "error") ...
        && has(b, "figure_1.raster_1.layers(2).event.spanAlpha", "error"), 'a span''s line style, width and opacity');
    b = base.addFigure("eventTrace", Id="et");
    b.Figures(2).panels.layers(2) = evT;   % a train: eventsAs is not used on an event-trace panel
    b.Figures(2).panels.layers(3) = layerOf("raster");
    b.Figures(2).panels.layers(3).binding = "fixed";
    I = figIssues(b);
    check(isempty(I(I.Field ~= "et.eventTrace_1.layers(3).source", :)) && any(I.Field == "et.eventTrace_1.layers(3).source" & I.Severity == "error" ...
        & I.Message == "An event traces panel draws events layers only (a digital or derived line each), not units."), ...
        'an event-trace panel takes events layers only (a train among them is fine: eventsAs is not used there)');
    b = base.addFigure("eventTrace", Id="et");
    o = b.Figures(2).panels.options;
    o.display = "dots"; o.trials = "all"; o.colorBy = "unit"; o.height = 1.5; o.alpha = 2; o.edgeColor = "plaid"; o.edgeWidth = 0;
    o.lineStyle = "~"; o.baselineColor = "plaid"; o.baselineStyle = ""; o.baselineWidth = -1; o.rowSpacing = 0; o.lineWidth = NaN;
    o.minWidth = -1;
    b.Figures(2).panels.options = o;
    bad = ["display" "trials" "colorBy" "height" "alpha" "edgeWidth" "lineStyle" "baselineStyle" "baselineWidth" "rowSpacing" "lineWidth" ...
        "minWidth"];
    check(all(arrayfun(@(f) has(b, "et.eventTrace_1.options." + f, "error"), bad)) && has(b, "et.eventTrace_1.options.edgeColor", "warning") ...
        && has(b, "et.eventTrace_1.options.baselineColor", "warning"), 'an event-trace panel''s options: ' + strjoin(bad, ", ") + ...
        ' errors, a color that is not one a warning');
    b = base.addFigure("eventTrace", Id="et");
    o = b.Figures(2).panels.options;
    o.rasterSort = "event"; o.rasterSortOrder = "up";
    b.Figures(2).panels.options = o;
    b2 = b; b2.Figures(2).panels.options.trials = "rows";
    check(~has(b, "et.eventTrace_1.options.rasterSortEvent", "error") && ~has(b, "et.eventTrace_1.options.rasterSortOrder", "error") ...
        && has(b2, "et.eventTrace_1.options.rasterSortEvent", "error") && has(b2, "et.eventTrace_1.options.rasterSortOrder", "error"), ...
        'an event trace''s sort is checked as a raster''s with trials "rows" (no sort event, a bad order), not when overlaid');
    b = base.addFigure("eventTrace", Id="et"); b.Figures(2).sessions.enabled = true;
    check(~has(b, "et.eventTrace_1.type", "error") && figureSessionSkipReason(b.figureFor("et"), "") == "" ...
        && ~ismember("eventTrace", EphysAnalysisConfig.FigureSessionUnmerged), ...
        'a session figure may hold an event-trace panel (validate, figureSessionSkipReason)');
    b = base; b.Figures(1).panels(1).layers(1) = evL;
    b2 = base; b2.Figures(1).panels(1).layers(1) = evT;
    check(has(b, "figure_1.raster_1.layers", "error") && ~has(b2, "figure_1.raster_1.layers", "error"), 'a raster of marks alone has no rows (a train has)');
    b = base; evE = evL; evE.event.line = ""; b.Figures(1).panels(1).layers(2) = evE;
    check(has(b, "figure_1.raster_1.layers(2).event", "error"), 'the mark''s event reference is checked');
    b = base; evM = evL; evM.event.marker = "star"; evM.event.size = 0; evM.event.color = "nope"; b.Figures(1).panels(1).layers(2) = evM;
    check(has(b, "figure_1.raster_1.layers(2).event.marker", "error") && has(b, "figure_1.raster_1.layers(2).event.size", "error") ...
        && has(b, "figure_1.raster_1.layers(2).event.color", "warning"), 'the mark''s marker, size and color');

    % 7. the figure's alignment
    b = base; b.Figures(1).ref = struct('line', "Stim", 'edge', "middle");
    check(has(b, "figure_1.ref", "error"), 'the figure''s ref');
    b = base; b.Figures(1).window = struct('mode', "fixed", 'pre', 1, 'post', 0);
    check(has(b, "figure_1.window", "error"), 'the figure''s window');
    b = base; b.Figures(1).selection = struct('groupBy', ["A" "B" "C"]);
    check(has(b, "figure_1.selection", "error"), 'the figure''s selection (groupBy <= 2)');

    % 8. a panel's alignment
    b = base.addFigure("probemap", Id="pm"); b.Figures(2).panels.ref = struct('line', "Stim");
    check(has(b, "pm.probemap_1.ref", "error"), 'a panel''s own ref only on aligned types');
    b = base; b.Figures(1).panels(2).window = struct('mode', "fixed", 'pre', 1, 'post', 0);
    check(has(b, "figure_1.psth_1.window", "error"), 'a panel''s own window is checked');
    between = struct('mode', "between", 'pre', 0, 'post', 0, 'stop', struct('line', "Platform"));
    b = base; b.Figures(1).window = between;
    b2 = base.addFigure("corrmap", Id="cm"); b2.Figures(2).window = between;
    check(has(b, "figure_1.raster_1.window", "error") && has(b, "figure_1.psth_1.window", "error") && isempty(figIssues(b2)), ...
        'a "between" window only on a unit correlation panel');

    % 9. options
    ub = base;
    o = "figure_1.raster_1.options.";
    b = base; b.Figures(1).panels(1).options.rasterSortOrder = "up";
    check(has(b, o + "rasterSortOrder", "error"), 'raster: rasterSortOrder');
    b = base; b.Figures(1).panels(1).options.rasterSort = "event";
    b2 = b; b2.Figures(1).panels(1).options.rasterSortEvent = struct('line', "Platform", 'edge', "middle");
    check(has(b, o + "rasterSortEvent", "error") && has(b2, o + "rasterSortEvent", "error"), 'raster: rasterSort "event" needs a valid rasterSortEvent');
    b = ub; b.Figures(1).panels(1).options.waveform.mode = "huge";
    check(has(b, o + "waveform.mode", "error"), 'raster: the waveform inset''s mode');
    b = ub; b.Figures(1).panels(1).options.waveform = struct('mode', "mean", 'width', 5, 'height', 0, 'location', "up", 'maxSpikes', 0.5, ...
        'ampScale', "x", 'timeMs', [1 -1]);
    check(has(b, o + "waveform.width", "error") && has(b, o + "waveform.height", "error") && has(b, o + "waveform.location", "error") ...
        && has(b, o + "waveform.maxSpikes", "error") && has(b, o + "waveform.ampScale", "error") && has(b, o + "waveform.timeMs", "error"), ...
        'raster: the waveform inset''s width, height, location, maxSpikes, ampScale, time span');
    b = ub; b.Figures(1).panels(1).options.waveform = struct('mode', "both", 'ampScale', "fixed");
    b2 = ub; b2.Figures(1).panels(1).options.waveform = struct('mode', "both", 'ampScale', "fixed", 'ampLim', [-80 40], 'timeMs', [-Inf 1]);
    check(has(b, o + "waveform.ampLim", "error") && ~has(b2, o + "waveform.ampLim", "error") && ~has(b2, o + "waveform.timeMs", "error"), ...
        'raster: a fixed waveform amplitude needs ampLim [lo hi]; a time span may run to the cut''s edge (-Inf)');
    o = "figure_1.psth_1.options.";
    b = ub; b.Figures(1).panels(2).options.bins.BinSec = 0; b.Figures(1).panels(2).options.bins.SmoothSec = -1;
    check(has(b, o + "bins.BinSec", "error") && has(b, o + "bins.SmoothSec", "error"), 'psth: bins');
    b = ub; b.Figures(1).panels(2).options.measure = "volts";
    check(has(b, o + "measure", "error"), 'psth: measure');
    b = ub; b.Figures(1).panels(2).options.baseline.Mode = "ratio";
    b2 = ub; b2.Figures(1).panels(2).options.baseline = struct('Mode', "subtract", 'Window', [0 -1]);
    check(has(b, o + "baseline.Mode", "error") && has(b2, o + "baseline.Window", "error"), 'psth: baseline mode (no ratio) and window');
    haveAuroc = license('test', 'Statistics_Toolbox') && exist('tiedrank', 'file');
    b = ub; b.Figures(1).panels(2).options.baseline.Mode = "auroc";
    b2 = b; b2.Figures(1).panels(2).options.auroc.windowSec = 0.015; b2.Figures(1).panels(2).options.auroc.cutoff = "maybe";
    b3 = b; b3.Figures(1).panels(2).options.auroc.modulatedOnly = true; b3.Figures(1).panels(2).options.auroc.cutoff = "none";
    check(~has(b, o + "baseline.Mode", "error") && has(b, o + "auroc", "error") == ~haveAuroc && has(b2, o + "auroc.windowSec", "error") ...
        && has(b2, o + "auroc.cutoff", "error") && has(b3, o + "auroc.modulatedOnly", "error"), ...
        'psth: the auROC baseline, its settings checked as a plot''s (windows of whole bins, cutoff, modulatedOnly)');
    b = ub; b.Figures(1).panels(2).options.stackSpacing = 0;
    b2 = ub; b2.Figures(1).panels(2).options.stack = "groups";
    b3 = ub; b3.Figures(1).panels(2).options.stack = "true";
    check(has(b, o + "stackSpacing", "error") && isempty(figIssues(b2)) && has(b3, o + "stack", "error"), ...
        'psth: stack (off or groups), and a positive stackSpacing');
    b = base; b.Figures(1).panels(2).options.histStyle = "pie"; b.Figures(1).panels(2).options.normalize = "max";
    b.Figures(1).panels(2).options.fillAlpha = 2; b.Figures(1).panels(2).options.yLim = [1 0];
    check(has(b, o + "histStyle", "error") && has(b, o + "normalize", "error") && has(b, o + "fillAlpha", "error") && has(b, o + "yLim", "error"), ...
        'psth: histStyle, normalize, fillAlpha, yLim');
    b = ub; b.Figures(1).panels(2).options.display = "image"; b.Figures(1).panels(2).options.cLim = [2 1];
    b2 = ub; b2.Figures(1).panels(2).options.colormap = "noSuchColormap";
    b3 = ub; b3.Figures(1).panels(2).options.display = "heatmap"; b3.Figures(1).panels(2).options.colormap = "turbo";
    b3.Figures(1).panels(2).options.cLim = [0 40];
    check(has(b, o + "display", "error") && has(b, o + "cLim", "error") && has(b2, o + "colormap", "warning") ...
        && ~has(b2, o + "colormap", "error") && isempty(figIssues(b3)), ...
        'psth: display (trace or heatmap), a colormap that is no function (a warning), cLim');
    b = base.addFigure("continuous", Id="ct");
    b.Figures(2).panels.options = struct('stack', "rows", 'statistic', "mode", 'transform', "log", 'errorType', "mad", 'stackSpacing', -1, ...
        'baseline', struct('Mode', "zscore"));
    o = "ct.continuous_1.options.";
    check(has(b, o + "stack", "error") && has(b, o + "statistic", "error") && has(b, o + "transform", "error") && has(b, o + "errorType", "error") ...
        && has(b, o + "stackSpacing", "error") && has(b, o + "baseline.Mode", "error"), 'continuous: stack, statistic, transform, errorType, stackSpacing, baseline');
    haveBoot = license('test', 'Statistics_Toolbox') && exist('bootci', 'file');
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).panels.options.errorType = "ci95";
    check(has(b, o + "errorType", "error") == ~haveBoot, 'continuous: the bootstrap CI needs the Statistics and Machine Learning Toolbox');
    dw = EphysAnalysisConfig.defaults("EpochWindow");   % the window a panel takes by default: the baselines below sit outside it
    b = base.addFigure("continuous", Id="ct"); b.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', dw.pre - [1 0.5]);
    b2 = base.addFigure("continuous", Id="ct"); b2.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', [-0.5 -0.1]);
    b3 = base.addFigure("continuous", Id="ct"); b3.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', [-0.2 -0.15]);
    b3.Figures(2).panels.window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.3);
    b4 = base.addFigure("heatmap", Id="hm"); b4.Figures(2).panels.layers.source = "LFP";
    b4.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', dw.post + [0.5 1.5]);
    b5 = base.addFigure("heatmap", Id="hm"); b5.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', dw.post + [0.5 1.5]);
    hasBase = [has(b, o + "baseline", "error"), ~has(b2, o + "baseline", "error"), has(b3, o + "baseline", "error"), ...
        has(b4, "hm.heatmap_1.options.baseline", "error"), ~has(b5, "hm.heatmap_1.options.baseline", "error")];
    check(all(hasBase), sprintf(['a signal''s baseline window must overlap the panel''s resolved window (continuous, a heat ' ...
        'map of a signal; not of spikes) (cases met: %s)'], mat2str(hasBase)));
    b = base.addFigure("heatmap", Id="hm"); b.Figures(2).panels.options.order = "modulation"; b.Figures(2).panels.options.group = 0;
    b.Figures(2).panels.options.cLim = [2 1];
    o = "hm.heatmap_1.options.";
    check(has(b, o + "order", "error") && has(b, o + "group", "error") && has(b, o + "cLim", "error"), 'heatmap: order, group, cLim');
    okC = arrayfun(@(t) ~has(withCLim(base.addFigure("heatmap", Id="hm"), t), o + "cLim", "error"), ...
        ["0 max" "min 80% of max" "-max max" "10%min 0.5"]);
    badC = arrayfun(@(t) has(withCLim(base.addFigure("heatmap", Id="hm"), t), o + "cLim", "error"), ...
        ["0 mx" "max" "30, 0" "0 max 1"]);
    check(all(okC) && all(badC), sprintf(['heatmap: cLim text naming the data is valid (0 max, min 80%% of max, -max max, ' ...
        '10%%min 0.5: %s); an unknown end, one end, descending numbers, three ends are errors (%s)'], mat2str(okC), mat2str(badC)));
    b = base.addFigure("heatmap", Id="hm"); b.Figures(2).panels.options.baseline.Mode = "auroc"; b.Figures(2).panels.options.order = "modulation";
    b2 = b; b2.Figures(2).panels.layers.source = "LFP";
    check(~has(b, o + "order", "error") && ~has(b, o + "baseline.Mode", "error") && has(b2, o + "baseline.Mode", "error") ...
        && has(b2, o + "order", "error"), 'heatmap: the auROC baseline and modulation order for spikes, not for a signal');
    b = base.addFigure("heatmap", Id="hm"); b.Figures(2).panels.layers.source = "LFP"; b.Figures(2).panels.options.baseline.Mode = "zscore";
    b2 = base.addFigure("heatmap", Id="hm"); b2.Figures(2).panels.options.baseline.Mode = "zscore";
    check(has(b, o + "baseline.Mode", "error") && isempty(figIssues(b2)), 'heatmap: z-score for spikes, not for a signal');
    b = base.addFigure("waveforms", Id="wf"); b.Figures(2).panels.options.waveform.mode = "off";
    check(has(b, "wf.waveforms_1.options.waveform.mode", "error"), 'waveforms: the mode is never off');
    b = base.addFigure("waveforms", Id="wf"); b.Figures(2).panels.options.layout = "map";
    b2 = base.addFigure("waveforms", Id="wf"); b2.Figures(2).panels.options.layout = "probe";
    b3 = b2; b3.Figures(2).panels.layers(1).binding = "fixed"; b3.Figures(2).panels.layers(2) = layerOf("waveforms");
    check(has(b, "wf.waveforms_1.options.layout", "error") && has(b2, "wf.waveforms_1.options.layout", "warning") ...
        && isempty(figIssues(b3)), 'waveforms: layout grid or probe; a probe of the observed unit alone warns; a fixed layer ringing a following one is clean');
    b = base.addFigure("rate", Id="rt");
    b.Figures(2).panels.options = struct('display', "pie", 'measure', "volts", 'baseline', struct('Mode', "percent", 'Window', [-0.2 0]), 'yLim', [3 1]);
    o = "rt.rate_1.options.";
    b2 = base.addFigure("rate", Id="rt"); b2.Figures(2).panels.options.baseline.Mode = "percent";
    b3 = base.addFigure("rate", Id="rt"); b3.Figures(2).panels.options.baseline.Mode = "ratio";
    b4 = base.addFigure("rate", Id="rt"); b4.Figures(2).window = between;
    b5 = base.addFigure("rate", Id="rt"); b5.Figures(2).panels.layers.binding = "fixed";
    check(has(b, o + "display", "error") && has(b, o + "measure", "error") && has(b, o + "baseline.Mode", "error") && has(b, o + "yLim", "error") ...
        && has(b2, o + "baseline.Mode", "error") && isempty(figIssues(b3)) && isempty(figIssues(b4)) ...
        && has(b5, "rt.rate_1.layers(1).units.maxUnits", "warning"), ...
        'rate: display, measure, baseline (firingRate''s modes: ratio, not percent), yLim; a "between" window; many fixed units warn');
    b = base.addFigure("tuning", Id="tc");
    b.Figures(2).panels.options.param = "Depth"; b.Figures(2).panels.options.seriesParam = "Depth"; b.Figures(2).panels.options.waveform.mode = "huge";
    b2 = base.addFigure("tuning", Id="tc"); b2.Figures(2).panels.options.param = "not a name";
    b3 = base.addFigure("tuning", Id="tc"); b3.Figures(2).panels.options.param = "Depth"; b3.Figures(2).panels.options.seriesParam = "TrialType";
    b3.Figures(2).window = between;
    b4 = base.addFigure("tuning", Id="tc"); b4.Figures(2).panels.options.baseline.Mode = "auroc";
    o = "tc.tuning_1.options.";
    check(has(b, o + "seriesParam", "error") && has(b, o + "waveform.mode", "error") && has(b2, o + "param", "error") ...
        && isempty(figIssues(b3)) && has(b4, o + "baseline.Mode", "error"), ...
        'tuning: param and seriesParam (names, not the same), its waveform inset; a "between" window; no auROC baseline');
    b = base.addFigure("probemap", Id="pm"); b.Figures(2).panels.options.value = "x";
    check(has(b, "pm.probemap_1.options.value", "error"), 'probemap: value');
    b = base.addFigure("probemap", Id="pm"); b.Figures(2).panels.options.waveform.mode = "huge";
    b.Figures(2).panels.options.waveform.band = "ci";
    b2 = base.addFigure("probemap", Id="pm"); b2.Figures(2).panels.options.waveform.mode = "template";
    b2.Figures(2).panels.options.waveform.band = "sem"; b2.Figures(2).panels.options.unitLabels = true;
    check(has(b, "pm.probemap_1.options.waveform.mode", "error") && has(b, "pm.probemap_1.options.waveform.band", "error") ...
        && ~any(startsWith(figIssues(b2).Field, "pm.")), ...
        'probemap: its waveform''s mode and band are checked; template, a band and unit labels are fine');
    pm = base.addFigure("probemap", Id="pm").figureFor("pm").panels.options;
    check(pm.waveform.mode == "off" && pm.waveform.band == "off" && ~pm.unitLabels ...
        && ~ismember("waveform", EphysAnalysisConfig.sharedFieldsOf("probemap")), ...
        'probemap: circles and no labels by default; its waveform is not shared with the insets');
    b = base.addFigure("corrmap", Id="cm"); b.Figures(2).panels.options.metric = "max"; b.Figures(2).panels.options.correlation = "kendall";
    b2 = base.addFigure("corrmap", Id="cm"); b2.Figures(2).panels.options.metric = "peak"; b2.Figures(2).panels.options.bins.BinSec = 0;
    check(has(b, "cm.corrmap_1.options.metric", "error") && has(b, "cm.corrmap_1.options.correlation", "error") ...
        && has(b2, "cm.corrmap_1.options.bins.BinSec", "error"), 'corrmap: metric, correlation, bins of a peak rate');
    % a baseline or bin with which the compute skips the layer: a warning (the run goes on)
    b = base.addFigure("corrmap", Id="cm"); b.Figures(2).panels.options.metric = "peak";
    b2 = b; b2.Figures(2).panels.options.bins.BinSec = 100;
    b3 = base; b3.Figures(1).panels(2).options.bins.BinSec = 0.1;
    b3.Figures(1).panels(2).options.baseline = struct('Mode', "zscore", 'Window', [-0.1 0]);
    b4 = b3; b4.Figures(1).panels(2).options.baseline.Window = [-0.2 0];
    b5 = base.addFigure("rate", Id="rt"); b5.Figures(2).window = struct('pre', 0, 'post', 1);
    b5.Figures(2).panels.options.measure = "probability";
    b5.Figures(2).panels.options.baseline = struct('Mode', "subtract", 'Window', [-0.2 0]);
    b6 = b5; b6.Figures(2).window.post = 0.2;
    check(isempty(figIssues(b)) && has(b2, "cm.corrmap_1.options.bins.BinSec", "warning") ...
        && has(b3, "figure_1.psth_1.options.baseline.Window", "warning") && isempty(figIssues(b4)) ...
        && has(b5, "rt.rate_1.options.baseline.Window", "warning") && isempty(figIssues(b6)), ...
        'a peak rate''s bin longer than the window, a z-score baseline of one bin and a probability baseline not as long as the window warn');
    b3 = base; b3.Figures(1).panels(2).options.baseline.Mode = "auroc";
    b3.Figures(1).panels(2).options.bins.BinSec = 0.04;   % its bins: the 0.1 s auROC windows no longer fit
    check(has(b3, "figure_1.psth_1.options.auroc.windowSec", "error"), 'a PSTH''s auROC windows must be whole numbers of its bins');
    b = base.addFigure("waveforms", Id="wf");
    check(isempty(figIssues(b)), 'a waveforms panel''s own default waveform (mode "both") validates');

    % 10. the style (checkStyle) and a panel's own error (checkPanelError)
    st = base.Figures(1).style;
    st.MaxTiles = 0; st.TileSpacing = "wide"; st.LegendLocation = "northeast"; st.LegendOrientation = "diagonal";
    st.FontSize = 0; st.LineWidth = 0; st.SiteSize = 0;
    st.Colormap = "nope"; st.HeatColormap = "notacolormap";
    expect = [ ...
        "MaxTiles"          "error"   "MaxTiles must be >= 1."
        "TileSpacing"       "error"   "TileSpacing is loose, compact, tight or none."
        "LegendLocation"    "error"   "LegendLocation is auto (the legend panel, else free space, else inside the first panel), inside or none."
        "LegendOrientation" "error"   "LegendOrientation is auto, vertical or horizontal."
        "FontSize"          "error"   "FontSize must be positive."
        "LineWidth"         "error"   "LineWidth must be positive."
        "SiteSize"          "error"   "SiteSize must be positive."
        "Colormap"          "warning" "No colormap function or color ""nope""; the default is used."
        "HeatColormap"      "warning" "No colormap function ""notacolormap""; the default is used."];
    b = base; b.Figures(1).style = st;
    I = figIssues(b);
    I = I(startsWith(I.Field, "figure_1.style."), :);
    check(isequal(I.Field, "figure_1.style." + expect(:, 1)) && isequal(I.Severity, expect(:, 2)) && isequal(I.Message, expect(:, 3)), ...
        'a figure''s style: every value checked, with these messages');
    op = base.Figures(1).panels(2).options;   % the PSTH's own error and its bands' look
    op.errorType = "iqr"; op.errorResamples = 2.5;
    op.band.faceAlpha = 1.5; op.band.faceColor = "plaid"; op.band.edgeColor = "nope"; op.band.edgeStyle = "~"; op.band.edgeWidth = 0;
    expect = [ ...
        "errorType"      "error"   "The errorType is one of off, sem, std, ci95 (off: none; sem: +/- SEM; std: +/- SD; ci95: bootstrap 95% CI)."
        "errorResamples" "error"   "errorResamples is a whole number of bootstrap resamples, at least 1."
        "band.faceAlpha" "error"   "The band's faceAlpha is an opacity from 0 to 1 (NaN = opaque, the trace's color paled)."
        "band.faceColor" "warning" "No color ""plaid""; the bands take their trace's color."
        "band.edgeColor" "warning" "No color ""nope""; the bands have no edge."
        "band.edgeStyle" "error"   "The band's edgeStyle is one of -  --  :  -.."
        "band.edgeWidth" "error"   "The band's edgeWidth must be positive (points)."];
    b = base; b.Figures(1).panels(2).options = op;
    I = figIssues(b);
    I = I(startsWith(I.Field, "figure_1.psth_1.options." + ["error" "band"]), :);
    check(isequal(I.Field, "figure_1.psth_1.options." + expect(:, 1)) && isequal(I.Severity, expect(:, 2)) && isequal(I.Message, expect(:, 3)), ...
        'a PSTH''s own error, its resamples and its bands'' look: every value checked, with these messages');
    b = base; b.Figures(1).panels(2).options.errorType = "ci95";
    b2 = base; b2.Figures(1).panels(2).options.errorType = "off";
    check(has(b, "figure_1.psth_1.options.errorType", "error") == ~haveBoot && ~has(b2, "figure_1.psth_1.options.errorType", "error"), ...
        'a PSTH''s bootstrap CI needs the toolbox; Off is a valid error');

    % phase 4b: per-trial traces, a heat map of trials, a panel's own selection, per trial group
    b = base.addFigure("continuous", Id="ct");
    b.Figures(2).panels.options.trials = "faint";
    b.Figures(2).panels.options.maxTrials = 40;
    check(isempty(figIssues(b)), 'continuous trials "faint" with maxTrials 40 validates clean');
    b.Figures(2).panels.options.trials = "some";
    b.Figures(2).panels.options.maxTrials = 0.5;
    check(has(b, "ct.continuous_1.options.trials", "error") && has(b, "ct.continuous_1.options.maxTrials", "error"), ...
        'continuous trials is off / faint / only, maxTrials a whole number >= 1');
    hmT = EphysAnalysisConfig.defaultLayer("heatmap");
    hmT.binding = "observation";
    b = base.addFigure(struct('panels', {{struct('id', "ht", 'type', "heatmap", 'layers', hmT, ...
        'options', struct('rows', "trials", 'rasterSort', "stop"))}}), Id="trialmap");
    check(isempty(figIssues(b)), 'a heat map of trials following the observed unit validates clean (it may follow)');
    b2 = b; b2.Figures(2).panels.options.rows = "rows";
    check(has(b2, "trialmap.ht.options.rows", "error"), 'heat map rows are items or trials');
    b2 = b; b2.Figures(2).panels.layers.binding = "fixed";
    check(has(b2, "trialmap.ht.layers(1).units", "error"), 'a heat map of trials fixed to every unit: one unit only');
    b2.Figures(2).panels.layers.units.ids = 7;
    check(~has(b2, "trialmap.ht.layers(1).units", "error"), '... one fixed id is fine');
    b2 = b; b2.Figures(2).panels.layers.source = "LFP";
    check(has(b2, "trialmap.ht.options.rows", "error"), 'a heat map of trials of a signal: an error');
    b2 = b; b2.Figures(2).panels.options.baseline.Mode = "auroc";
    check(has(b2, "trialmap.ht.options.baseline.Mode", "error"), 'a heat map of trials takes no auROC baseline');
    b2 = b; b2.Figures(2).panels.options.rasterSort = "event";
    check(has(b2, "trialmap.ht.options.rasterSortEvent", "error"), 'a heat map of trials sorted by "event" needs its event (the raster''s rule)');
    b2 = b; b2.Figures(2).panels.options.rows = "items";
    check(has(b2, "trialmap.ht.layers(1).binding", "error"), 'a heat map of items still draws fixed layers only');
    b2 = b; b2.Figures(2).panels.layers.source = "detected";   % the observed units are sorted: the detections on its channel
    b3 = b; b3.Figures(2).observe.data = "LFP";               % every unit on the observed channel
    check(~has(b, "trialmap.ht.layers(1).binding", "error") && has(b2, "trialmap.ht.layers(1).binding", "error") ...
        && has(b3, "trialmap.ht.layers(1).binding", "error"), ...
        'a heat map of trials following through a channel (the other spike source, a channel observation): several units, an error');
    b = base; b.Figures(1).panels(2).selection = struct('groupBy', "TrialType");
    check(isempty(figIssues(b)), 'a PSTH with a trial selection of its own validates clean');
    b.Figures(1).panels(2).selection = struct('groupBy', ["A" "B" "C"]);
    check(has(b, "figure_1.psth_1.selection", "error"), 'a panel''s own selection is checked as the figure''s (groupBy <= 2)');
    b = base.addFigure("probemap", Id="pm6");
    b.Figures(2).panels.selection = struct('groupBy', "TrialType");
    check(has(b, "pm6.probemap_1.selection", "error"), 'a selection of its own only on an aligned panel type');
    b = base; b.Figures(1).observe.perGroup = true;
    b2 = b; b2.Defaults.Selection.groupBy = "Depth";
    check(has(b, "figure_1.observe.perGroup", "warning") && ~has(b2, "figure_1.observe.perGroup", "warning"), ...
        'perGroup warns while the figure''s selection groups by nothing');

    % 11. a panel's text note and overlays: the plot's rules, at "<figure>.<panel>.note.<field>" / ".overlays(<k>).<field>"
    b = base;
    nb = EphysAnalysisConfig.defaults("Note");
    nb.text = "n = 12";
    b.Figures(1).panels(2).note = nb;
    b.Figures(1).panels(2).overlays = EphysAnalysisConfig.defaults("Overlay");
    check(isempty(figIssues(b)), 'a panel with a note and an overlay validates clean');
    bx = b; bx.Figures(1).panels(2).box = "on";
    bx2 = b; bx2.Figures(1).panels(2).box = "maybe";
    check(isempty(figIssues(bx)) && has(bx2, "figure_1.psth_1.box", "error"), 'a panel''s box is auto, on or off (anything else is an error)');
    bx = b; bx.Figures(1).panels(2).xSide = "top"; bx.Figures(1).panels(2).ySide = "right"; bx.Figures(1).panels(2).xLabel = "Lag (s)";
    bx2 = b; bx2.Figures(1).panels(2).xSide = "left"; bx2.Figures(1).panels(2).ySide = "top";
    check(isempty(figIssues(bx)) && has(bx2, "figure_1.psth_1.xSide", "error") && has(bx2, "figure_1.psth_1.ySide", "error"), ...
        'a panel''s xSide is bottom or top, its ySide left or right (anything else is an error); a label is any text');
    bx = b; bx.Figures(1).panels(2).xShow = "ticks"; bx.Figures(1).panels(2).yShow = "none";
    bx2 = b; bx2.Figures(1).panels(2).yShow = "labels";
    check(isempty(figIssues(bx)) && has(bx2, "figure_1.psth_1.yShow", "error"), ...
        'a panel''s xShow / yShow is one of PanelAxisShows (anything else is an error)');
    nb.placement = "nowhere"; nb.align = "justify"; nb.valign = "up"; nb.interpreter = "latex"; nb.rotation = NaN;
    nb.fontSize = -1; nb.color = "plaid";
    b2 = b; b2.Figures(1).panels(2).note = nb;
    n0 = "figure_1.psth_1.note.";
    check(has(b2, n0 + "placement", "error") && has(b2, n0 + "align", "error") && has(b2, n0 + "valign", "error") ...
        && has(b2, n0 + "interpreter", "error") && has(b2, n0 + "rotation", "error") && has(b2, n0 + "fontSize", "error") ...
        && has(b2, n0 + "color", "warning"), 'a panel''s note: placement, alignments, interpreter, rotation, font size (errors), color (a warning)');
    b3 = b2; b3.Figures(1).panels(2).note.text = "";
    b4 = b; b4.Figures(1).panels(2).note.placement = "custom"; b4.Figures(1).panels(2).note.x = NaN;
    check(isempty(figIssues(b3)) && has(b4, n0 + "x", "error"), 'a note without text is not checked; a custom place needs a finite x and y');
    ov = EphysAnalysisConfig.defaults("Overlay");
    o1 = ov; o1.value = Inf;
    o2 = ov; o2.shape = "region"; o2.from = 0.1; o2.to = 0.1;
    o3 = ov; o3.axis = "z"; o3.layer = "middle"; o3.lineStyle = "~"; o3.lineWidth = 0; o3.alpha = 2; o3.color = "plaid";
    o4 = ov; o4.name = "Stim";
    o0 = "figure_1.psth_1.overlays";
    b5 = b; b5.Figures(1).panels(2).overlays = [o1 o2 o3 o4 o4];
    check(has(b5, o0 + "(1).value", "error") && has(b5, o0 + "(2).to", "error") && has(b5, o0 + "(3).axis", "error") ...
        && has(b5, o0 + "(3).layer", "error") && has(b5, o0 + "(3).lineStyle", "error") && has(b5, o0 + "(3).lineWidth", "error") ...
        && has(b5, o0 + "(3).alpha", "error") && has(b5, o0 + "(3).color", "warning") && has(b5, o0 + "(5).name", "warning") ...
        && ~has(b5, o0 + "(4).name", "warning"), ...
        'a panel''s overlays: a line''s position, a region''s edges, axis, layer, line style and width, opacity (errors), color and a shared name (warnings)');
    b6 = b; b6.Figures(1).panels(1).overlays = setfield(ov, 'panel', "data"); %#ok<SFLD>
    I6 = figIssues(b6);
    check(b6.Figures(1).panels(1).overlays.panel == "all" && ~any(contains(I6.Field, ".overlays(1).panel")), ...
        'a panel''s overlay names no panel: set to "data", it is "all" (its own axes), and no panel warning comes');
    I7 = b5.validate(CheckPaths=false);
    I7 = I7(contains(I7.Field, ".overlays(5).name"), :);
    check(height(I7) == 1 && contains(I7.Message, "Another overlay of this figure"), 'the shared-name warning names the figure');
    b8 = b; b8.Figures(1).panels(1).overlays = o4; b8.Figures(1).panels(2).overlays = o4;
    check(has(b8, "figure_1.psth_1.overlays(1).name", "warning") && ~has(b8, "figure_1.raster_1.overlays(1).name", "warning"), ...
        'two panels'' overlays of one name warn (one aesthetics rule on the name reaches both)');
    bCo = b; bCo.Figures(1).panels(2).options.colorbar = "outside";
    bCx = b; bCx.Figures(1).panels(2).options.colorbar = "left";
    check(~has(bCo, "figure_1.psth_1.options.colorbar", "error") && has(bCx, "figure_1.psth_1.options.colorbar", "error"), ...
        'a PSTH''s colorbar: auto, inside or outside; anything else is an error');
    bR = base; kR = find([bR.Figures(1).panels.type] == "raster", 1);
    bRg = bR; bRg.Figures(1).panels(kR).options.tickColor = "groups";
    bRb = bR; bRb.Figures(1).panels(kR).options.tickColor = "";
    bRw = bR; bRw.Figures(1).panels(kR).options.tickWidth = 2;
    bRn = bR; bRn.Figures(1).panels(kR).options.tickWidth = -1;
    check(bR.Figures(1).panels(kR).options.tickColor == "groups" && bR.Figures(1).panels(kR).options.tickWidth == 0 ...
        && ~has(bRg, "figure_1.raster_1.options.tickColor", "warning") && has(bRb, "figure_1.raster_1.options.tickColor", "warning") ...
        && ~has(bRw, "figure_1.raster_1.options.tickWidth", "error") && has(bRn, "figure_1.raster_1.options.tickWidth", "error"), ...
        'a raster''s tickColor is "groups" or a color (default "groups"), its tickWidth 0 (the design''s) or a width in points');
    kP = find([bR.Figures(1).panels.type] == "psth", 1);
    bF = bR; bF.Figures(1).panels(kR).options.firstSpike.enabled = true;
    bF.Figures(1).panels(kP).options.latencyBox.enabled = true;
    bFw = bF; bFw.Figures(1).latency.minSec = 0.2; bFw.Figures(1).latency.maxSec = 0.1;
    bFo = bF; bFo.Figures(1).latency.minSec = 10;
    bFc = bF; bFc.Figures(1).panels(kR).options.firstSpike.color = "nocolor";
    bFm = bF; bFm.Figures(1).panels(kR).options.firstSpike.marker = "blob";
    bFh = bF; bFh.Figures(1).panels(kP).options.latencyBox.boxHeight = 0.9;
    bFs = bF; bFs.Figures(1).panels(kP).options.latencyBox.lineStyle = "~";
    bFa = bF; bFa.Figures(1).panels(kP).options.latencyBox.fillAlpha = 2;
    bFx = bF; bFx.Figures(1).panels(kP).options.latencyBox.outlierMarker = "none";
    bFoff = bR; bFoff.Figures(1).panels(kP).options.latencyBox.boxHeight = 0.9;   % off: not checked
    oF = bR.Figures(1).panels(kR).options.firstSpike;
    oB = bR.Figures(1).panels(kP).options.latencyBox;
    oL = bR.Figures(1).latency;
    rF = "figure_1.raster_1.options.firstSpike.";
    pB = "figure_1.psth_1.options.latencyBox.";
    fL = "figure_1.latency.";
    check(~oF.enabled && ~isfield(oF, 'minSec') && oF.marker == "o" && oF.color == "groups" && ~oB.enabled ...
        && ~isfield(oB, 'maxSec') && oB.boxHeight == 0.1 && oL.method == "first" && oL.minSec == 0 && oL.maxSec == Inf ...
        && isempty(figIssues(bF)) && has(bFw, fL + "minSec", "error") ...
        && has(bFo, fL + "minSec", "warning") && ~has(bFo, fL + "minSec", "error") && has(bFc, rF + "color", "warning") ...
        && has(bFm, rF + "marker", "error") && has(bFh, pB + "boxHeight", "error") && has(bFs, pB + "lineStyle", "error") ...
        && has(bFa, pB + "fillAlpha", "error") && isempty(figIssues(bFx)) && isempty(figIssues(bFoff)), ...
        ['a raster''s firstSpike and a PSTH''s latencyBox are looks: off by default (groups), checked while on (a color, a ' ...
        'marker, boxHeight 0.02-0.5, line style, fillAlpha); the figure''s latency block finds the latencies (first spike, ' ...
        '0 to the window''s end): minSec <= maxSec, a window past the figure''s warns']);
    bLm = bF; bLm.Figures(1).latency.method = "bogus";
    bLb = bF; bLb.Figures(1).latency.baselineWindow = [0 -0.1];
    bLa = bF; bLa.Figures(1).latency.alpha = 1;
    bLs = bF; bLs.Figures(1).latency.surprise = 0;
    bLk = bF; bLk.Figures(1).latency.minSpikes = 1;
    bLc = bF; bLc.Figures(1).latency.cusumBinSec = 0;
    bLt = bF; bLt.Figures(1).latency.cusumThreshold = -1;
    bLd = bF; bLd.Figures(1).latency.cusumDrift = -1;
    bLr = bF; bLr.Figures(1).latency.baselineRate = "session";
    bLo = bF; bLo.Figures(1).panels(kR).options.onsetLine = "every";
    bLg = bF; bLg.Figures(1).panels(kP).options.onsetLine = "groups";
    bLp = bF; bLp.Figures(1).latency.method = "poisson"; bLp.Defaults.Window.pre = 0;   % no time before the event: no baseline
    bLf = bF; bLf.Defaults.Window.pre = 0;   % "first" needs none
    bLw = bLp; bLw.Figures(1).latency.baseline = "window"; bLw.Figures(1).latency.baselineWindow = [1 2];
    check(has(bLm, fL + "method", "error") && has(bLb, fL + "baselineWindow", "error") && has(bLa, fL + "alpha", "error") ...
        && has(bLs, fL + "surprise", "error") && has(bLk, fL + "minSpikes", "error") && has(bLc, fL + "cusumBinSec", "error") ...
        && has(bLt, fL + "cusumThreshold", "error") && has(bLd, fL + "cusumDrift", "error") ...
        && has(bLr, fL + "baselineRate", "error") && has(bLo, "figure_1.raster_1.options.onsetLine", "error") ...
        && isempty(figIssues(bLg)) && has(bLp, fL + "baseline", "warning") && ~has(bLf, fL + "baseline", "warning") ...
        && has(bLw, fL + "baselineWindow", "warning"), ...
        ['the figure''s latency block: method, baseline rate, the baseline window, alpha, surprise, minSpikes and the ' ...
        'CUSUM''s settings checked; a raster''s or PSTH''s onsetLine off / unit / groups; a Poisson method with no time ' ...
        'before the event warns (the first-spike rule needs none), as does a baseline window off the figure''s window']);
    bTc = bR; bTc.Figures(1).panels(kP).options.trialCount = "text";
    bTl = bR; bTl.Figures(1).panels(kP).options.trialCount = "legend";
    bTx = bR; bTx.Figures(1).panels(kP).options.trialCount = "all";
    bSl = bR; bSl.Figures(1).panels(kR).options.rasterSort = "latency";
    check(bR.Figures(1).panels(kP).options.trialCount == "off" && isempty(figIssues(bTc)) && isempty(figIssues(bTl)) ...
        && has(bTx, "figure_1.psth_1.options.trialCount", "error") && isempty(figIssues(bSl)), ...
        'a PSTH''s trialCount is off, text or legend (off by default); a raster may sort by latency');
    bSm = bR; bSm.Figures(1).panels(kP).options.smoothLine = struct('enabled', true, 'smoothSec', 0);
    bSn = bR; bSn.Figures(1).panels(kP).options.smoothLine.smoothSec = -0.01;
    bSi = bR; bSi.Figures(1).panels(kP).options.smoothLine.smoothSec = Inf;
    bSg = bR; bSg.Figures(1).panels(kP).options.smoothLine.legend = false;
    sl0 = bR.Figures(1).panels(kP).options.smoothLine;
    check(~sl0.enabled && sl0.smoothSec == 0.025 && sl0.legend && isempty(figIssues(bSm)) && isempty(figIssues(bSg)) ...
        && has(bSn, "figure_1.psth_1.options.smoothLine.smoothSec", "error") && has(bSi, "figure_1.psth_1.options.smoothLine.smoothSec", "error"), ...
        'a PSTH''s smoothLine: off by default, 25 ms, in the legend (legend false: clean); its smoothSec 0 or more (0: the unsmoothed PSTH), finite');
    I9 = figIssues(b4);
    I9 = I9(I9.Field == n0 + "x", :);
    b10 = b2; b10.Figures(1).panels(2).type = "bogus";
    check(height(I9) == 1 && contains(I9.Message, "up the panel") && has(b10, "figure_1.psth_1.type", "error") ...
        && has(b10, n0 + "placement", "error"), 'a custom note''s message names the panel; a panel of an unknown type still has its note checked');

    % the trial panels: trials layers only (and only there), always fixed; a selection of their own; the measure; the options
    tD = "td.trialDist_1.";
    tdOf = @() base.addFigure("trialDist", 'Id', "td");
    b = tdOf(); b.Figures(2).panels.selection = struct('groupBy', "TrialType", 'filter', "Depth > 0");
    b2 = tdOf(); b2.Figures(2).panels.ref = struct('line', "Platform");
    b3 = tdOf(); b3.Figures(2).panels.window = struct('pre', 0, 'post', 1);
    b4 = tdOf(); b4.Figures(2).panels.selection = struct('groupBy', ["Depth" "TrialType" "Level"]);
    check(isempty(figIssues(b)) && has(b2, tD + "ref", "error") && has(b3, tD + "window", "error") && has(b4, tD + "selection", "error"), ...
        'a trial panel is not aligned: a selection of its own is fine (checked as the figure''s), a ref or window of its own is not');
    b = tdOf(); b.Figures(2).panels.layers(2) = layerOf("raster"); b.Figures(2).panels.layers(2).binding = "fixed";
    b2 = tdOf(); b2.Figures(2).panels.layers(2) = layerOf("eventTrace");
    b3 = base; b3.Figures(1).panels(2).layers(2) = layerOf("trialDist");
    b4 = tdOf(); b4.Figures(2).panels.layers.binding = "observation";
    check(any(issueMessages(b, tD + "layers(2).source") == "A trial distribution panel draws trials layers only (a trial measure each), not units.") ...
        && has(b2, tD + "layers(2).source", "error") && has(b3, "figure_1.psth_1.layers(2).source", "error") ...
        && any(issueMessages(b4, tD + "layers(1).binding") == "A trials layer is always fixed: its measure names its events or parameter.") ...
        && contains(strjoin(issueMessages(b3, "figure_1.psth_1.layers(2).source")), "go on trial distribution"), ...
        'a trial panel draws trials layers only (no units, no events), a trials layer goes on a trial panel only, and is always fixed');
    tM = tD + "layers(1).measure.";
    b = tdOf(); mT = b.Figures(2).panels.layers.measure;
    mT.kind = "speed"; mT.direction = "around"; mT.maxGapSec = 0; mT.unit = "min"; mT.label = "{Measur}";
    b.Figures(2).panels.layers.measure = mT;
    b2 = tdOf(); b2.Figures(2).panels.layers.measure.from.line = "";
    b3 = tdOf(); b3.Figures(2).panels.layers.measure.to.n = 0;
    b4 = b3; b4.Figures(2).panels.layers.measure.kind = "duration";   % no B: its to is not read
    b5 = tdOf(); b5.Figures(2).panels.layers.measure.kind = "param";
    b6 = b5; b6.Figures(2).panels.layers.measure.param = "RespLatency";
    check(all(arrayfun(@(x) has(b, tM + x, "error"), ["kind" "direction" "maxGapSec" "unit"])) && has(b, tM + "label", "warning") ...
        && has(b2, tM + "from", "error") && has(b3, tM + "to", "error") && ~has(b4, tM + "to", "error") ...
        && has(b5, tM + "param", "error") && isempty(figIssues(b6)), ...
        'a trial measure: kind, direction, maxGapSec > 0, unit, the label''s variables, from and (delay, count) to as event references, a param kind''s parameter');
    b = base.addFigure("trialScatter", Id="ts");
    b.Figures(2).panels.layers.measure.to.which = "all";
    b2 = base.addFigure("trialScatter", Id="ts"); b2.Figures(2).panels.layers.xMeasure.unit = "h";
    b3 = tdOf(); b3.Figures(2).panels.layers.measure.to.which = "all";
    check(has(b, "ts.trialScatter_1.layers(1).measure.to.which", "warning") && has(b2, "ts.trialScatter_1.layers(1).xMeasure.unit", "error") ...
        && isempty(figIssues(b3)), ...
        'a scatter''s delay to every B warns (the first value per trial is paired), not a distribution''s; a scatter''s xMeasure is checked');
    b = tdOf(); o = b.Figures(2).panels.options;
    o.categories = "unit"; o.series = "color"; o.display = "pie"; o.summary = "mode"; o.errorType = "range"; o.test = "chi2"; o.testPairs = "some";
    o.adjust = "fdr"; o.testShow = "stars"; o.bracketPairs = "few"; o.showN = "legend"; o.yScale = "sqrt"; o.testAlpha = 1; o.markerSize = 0;
    o.jitter = 2; o.yLim = [1 0]; o.categoryBins = [3 2 1]; o.seriesBins = 2.5;
    b.Figures(2).panels.options = o;
    badT = ["categories" "series" "display" "summary" "errorType" "test" "testPairs" "adjust" "testShow" "bracketPairs" "showN" "yScale" ...
        "testAlpha" "markerSize" "jitter" "yLim" "categoryBins" "seriesBins"];
    check(all(arrayfun(@(x) has(b, tD + "options." + x, "error"), badT)), 'a trial distribution''s options: ' + strjoin(badT, ", "));
    b = tdOf(); b.Figures(2).panels.options.categories = "param";
    b2 = b; b2.Figures(2).panels.options.categoryParam = "Depth";
    b3 = tdOf(); b3.Figures(2).panels.options.series = "groups";
    b4 = b2; b4.Figures(2).panels.options.series = "param"; b4.Figures(2).panels.options.seriesParam = "Depth";
    b5 = b4; b5.Figures(2).panels.options.seriesParam = "TrialType";
    b6 = tdOf(); b6.Figures(2).panels.options.seriesParam = "not a name";
    check(has(b, tD + "options.categoryParam", "error") && isempty(figIssues(b2)) && has(b3, tD + "options.series", "error") ...
        && has(b4, tD + "options.series", "error") && isempty(figIssues(b5)) && has(b6, tD + "options.seriesParam", "error"), ...
        'categories / series "param" name their parameter; the series may not group as the categories do (two parameters may)');
    tH = "th.trialHist_1.options.";
    b = base.addFigure("trialHist", Id="th"); o = b.Figures(2).panels.options;
    o.display = "swarm"; o.normalization = "cdf"; o.binMode = "fixed"; o.binCount = 0; o.binWidth = -1; o.alpha = 2; o.testAlpha = 0; o.testShow = "brackets";
    o.xScale = "ln"; o.xLim = [2 2];
    b.Figures(2).panels.options = o;
    badH = ["display" "normalization" "binMode" "binCount" "binWidth" "alpha" "testAlpha" "testShow" "xScale" "xLim"];
    tS = "ts.trialScatter_1.options.";
    b2 = base.addFigure("trialScatter", Id="ts"); o = b2.Figures(2).panels.options;
    o.fit = "spline"; o.fitWindow = 1; o.corr = "kendall"; o.marginalSize = 0.6; o.alpha = -0.1; o.xScale = "log2"; o.yLimMode = "fixed";
    b2.Figures(2).panels.options = o;
    badS = ["fit" "fitWindow" "corr" "marginalSize" "alpha" "xScale" "yLim"];
    b3 = base.addFigure("trialScatter", Id="ts"); b3.Figures(2).panels.options.fit = "movmedian"; b3.Figures(2).panels.options.xScale = "log";
    b3.Figures(2).panels.options.marginals = true; b3.Figures(2).panels.options.test = "none";
    check(all(arrayfun(@(x) has(b, tH + x, "error"), badH)) && all(arrayfun(@(x) has(b2, tS + x, "error"), badS)) && isempty(figIssues(b3)), ...
        'a trial histogram''s options (' + strjoin(badH, ", ") + ') and a scatter''s (' + strjoin(badS, ", ") + ')');
    b = tdOf(); b.Figures(2).panels.options.errorType = "iqr"; b.Figures(2).panels.options.errorResamples = 0.5;
    check(~has(b, tD + "options.errorType", "error") && has(b, tD + "options.errorResamples", "error"), ...
        'a trial panel''s error is one of AuxErrorTypes (iqr too); its errorResamples is checked as every panel''s');
    b = tdOf(); b.Figures(2).sessions.enabled = true;
    b2 = b; b2.Figures(2).sessions.trialGroups = "each";
    b3 = b; b3.Figures(2).panels.options.categories = "session";
    check(has(b, "td.trialDist_1.options.categories", "warning") && ~has(b2, "td.trialDist_1.options.categories", "warning") ...
        && ~has(b3, "td.trialDist_1.options.categories", "warning") && ~has(b, "td.trialDist_1.type", "error"), ...
        'a session figure may hold a trial panel; grouped by the trial groups under trialGroups "pool" it warns');
    % several layers, measures of the same trials: not tested against each other, and not pooled
    b = tdOf(); b.Figures(2).panels.layers(2) = layerOf("trialDist");   % no trial groups: the series are the layers
    b2 = b; b2.Figures(2).selection = struct('groupBy', "TrialType");
    b3 = b; b3.Figures(2).panels.options.test = "none";
    b4 = b; b4.Figures(2).panels.layers(2).enabled = false;
    b5 = b2; b5.Figures(2).panels.options.categories = "layer"; b5.Figures(2).panels.options.series = "groups";
    b6 = b; b6.Figures(2).sessions.enabled = true; b6.Figures(2).panels.options.categories = "session";
    noTest = issueMessages(b, tD + "options.test");
    check(isequal(figIssues(b).Field, tD + "options.test") && has(b, tD + "options.test", "warning") ...
        && startsWith(noTest, "A trial distribution panel runs no test between its layers") ...
        && isequal(figIssues(b5).Field, tD + "options.test") && isempty(figIssues(b2)) && isempty(figIssues(b3)) ...
        && isempty(figIssues(b4)) && ~has(b6, tD + "options.test", "warning"), ...
        'a trial panel whose compared levels are its layers warns that no test is run; trial groups, sessions, test none or one layer do not');
    b7 = b; b7.Figures(2).panels.options.categories = "param"; b7.Figures(2).panels.options.categoryParam = "Depth";
    b7.Figures(2).panels.options.series = "groups";
    b8 = b7; b8.Figures(2).enabled = false;
    b9 = base.addFigure("trialHist", Id="th"); b9.Figures(2).panels.layers(2) = layerOf("trialHist"); b9.Figures(2).panels.options.series = "groups";
    pooled = issueMessages(b8, tD + "layers");
    check(isequal(figIssues(b7).Field, tD + "layers") && has(b7, tD + "layers", "warning") && has(b8, tD + "layers", "warning") ...
        && isscalar(pooled) && endsWith(pooled, "(this figure is off: it is not drawn)") ...
        && ~any(contains(issueMessages(b7, tD + "layers"), "is off")) && isequal(figIssues(b9).Field, "th.trialHist_1.layers"), ...
        'several layers with neither the categories nor the series by layer warn that only the first measure is drawn; so does a figure that is off, saying it is');
end

%% ============================================================================ compute
if S.sec("7", "compute: observations, bindings, panels and layers")
    fixtureA();
    cfg = EphysAnalysisConfig();
    cfg.Source.Root = FX.proj;
    cfg.Defaults.EventRef.line = "Stim";
    cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cfg.Defaults.Selection.groupBy = "Depth";
    cfg = cfg.addFigure("rasterPsth", Id="rp");
    cfg = cfg.addFigure("continuous", Id="ct");
    cfg = cfg.addFigure("probemap", Id="pm");
    rn = EphysAnalysisRunner(cfg, LogFcn=[]);
    src = rn.source(1);
    spec = cfg.figureFor("rp");
    % the oracles: the compute functions called directly, as a figure's panels call them (Defaults' alignment, every unit)
    D = cfg.Defaults;
    wD = D.Window;
    U0 = EphysAnalysisConfig.defaults("UnitSelection");
    varsObs =["kind" "label" "unitId" "channel" "column" "shank" "depth" "meta" "group" "groupLabel" "starred"];

    % observations
    Tu = figureObservations(src, spec);
    [~, mU] = selectUnits(src, spec.observe.units);
    ordU = probeOrder(mU, height(mU), spec.style);
    nU = height(Tu);
    check(nU == height(mU) && nU >= 2 && all(Tu.kind == "unit") && isequal(Tu.unitId, mU.unitId(ordU)) ...
        && isequal(Tu.channel, mU.channel(ordU)) && isequaln(Tu.depth, mU.y(ordU)) && all(isnan(Tu.column)) ...
        && isequal(string(Tu.Properties.VariableNames), varsObs) && isequal(Tu.meta{1}.unitId, Tu.unitId(1)) ...
        && all(arrayfun(@(k) contains(Tu.label(k), "ch " + Tu.channel(k)), 1:nU)), ...
        sprintf('figureObservations: the filter''s %d units in probe order ("%s", ...)', nU, Tu.label(1)));
    s2 = spec; s2.observe.units.ids = Tu.unitId([1 end]).';
    T2 = figureObservations(src, s2);
    s3 = spec; s3.observe.units.ids = 9999;
    T3 = figureObservations(src, s3);
    check(height(T2) == 2 && isequal(sort(T2.unitId), sort(Tu.unitId([1 end]))) && height(T3) == 0 ...
        && isequal(string(T3.Properties.VariableNames), varsObs), 'a tightened filter lists its units only; none left gives an empty table');
    sc = cfg.figureFor("ct");
    Tc = figureObservations(src, sc);
    [~, ~, mL] = selectChannels(src, "LFP");
    check(sc.observe.kind == "channel" && height(Tc) == height(mL) && all(Tc.kind == "channel") && isequal(sort(Tc.column), sort(mL.channel)) ...
        && isequal(Tc.channel, mL.recordingChannel(Tc.column)) && all(startsWith(Tc.label, "LFP ch ")) && all(isnan(Tc.unitId)), ...
        sprintf('figureObservations: the LFP channels of a continuous-only figure ("%s", ...)', Tc.label(1)));
    sp = cfg.figureFor("pm");
    Td = figureObservations(src, sp);
    check(sp.observe.kind == "dataset" && isscalar(Td.kind) && Td.kind == "dataset" && Td.label == src.name && isnan(Td.unitId), ...
        'figureObservations: one row, the dataset, for a dataset figure');

    % the stars (DatasetFavorites beside the data): the starred column, Starred only (observe.starred), the caption
    favS = DatasetFavorites(src);
    cleanStars = onCleanup(@() deleteQuiet(favS.File));
    check(~any(Tu.starred) && ~any(Tc.starred) && ~Td.starred, 'figureObservations: no favorites file, no star');
    favS.star("unit", Tu.unitId([1 end]));
    favS.star("channel", Tc.channel(2));
    sS = spec; sS.observe.starred = true;
    TuS = figureObservations(src, spec);
    TuF = figureObservations(src, sS);
    check(isequal(TuS.starred, ismember(TuS.unitId, Tu.unitId([1 end]))) && height(TuF) == 2 && all(TuF.starred) ...
        && isequal(TuF.unitId, Tu.unitId([1 end])) && isequal(string(TuF.Properties.VariableNames), varsObs), ...
        'figureObservations: the starred column marks the starred units; Starred only keeps just them, in probe order');
    scS = sc; scS.observe.starred = true;
    TcF = figureObservations(src, scS);
    check(isscalar(TcF.channel) && TcF.channel == Tc.channel(2) && TcF.starred, 'Starred only on an extract keeps the starred channel');
    sdet = cfg.figureFor("rp"); sdet.observe.data = "detected"; sdet.observe.kind = "unit"; sdet.observe.units.source = "detected";
    if src.hasDetected
        TdA = figureObservations(src, sdet);
        sdet.observe.starred = true;
        TdF = figureObservations(src, sdet);
        check(isequal(TdA.starred, TdA.channel == Tc.channel(2)) && height(TdF) == nnz(TdA.starred) && all(TdF.starred), ...
            'a detection channel is starred as its recording channel; Starred only keeps those');
    end
    spS = sp; spS.observe.starred = true;
    TdNo = figureObservations(src, spS);
    favS.star("dataset");
    TdYes = figureObservations(src, spS);
    check(height(TdNo) == 0 && isscalar(TdYes.kind) && TdYes.starred, 'Starred only on a dataset figure: the dataset only when it is starred');
    favMem = DatasetFavorites(src);
    favMem.star("unit", Tu.unitId(2));   % Favorites= is used as given, not read again
    TuM = figureObservations(src, sS, Favorites=favMem);
    check(height(TuM) == 3 && ismember(Tu.unitId(2), TuM.unitId), 'figureObservations Favorites=: the stars given');
    favMem.star("unit", Tu.unitId(2), false);
    capS = figureCaption(spec, TuS, Dataset=src.name);
    capF = figureCaption(sS, TuF);
    capN = figureCaption(spec, Tu);
    check(contains(capS, sprintf("%d observations (sorted units", nU)) && contains(capS, "; 2 starred) of " + src.name) ...
        && startsWith(capF, "rp: 2 observations (sorted units") && contains(capF, "; starred only);") ...
        && ~contains(capN, "starred"), "figureCaption: the stars counted, Starred only named: " + capS + " / " + capF);
    favS.star("dataset", [], false);
    favS.star("unit", Tu.unitId([1 end]), false);
    favS.star("channel", Tc.channel(2), false);
    check(~isfile(favS.File), 'the stars taken away again');

    % raster + PSTH of one unit
    F1 = rn.computeFigure(src, spec);
    L1 = F1.panels(1).layers;
    L2 = F1.panels(2).layers;
    check(F1.kind == "figure" && F1.id == "rp" && F1.dataset == src.name && F1.observation.kind == "unit" ...
        && F1.observation.unitId == Tu.unitId(1) && F1.observation.label == Tu.label(1) && isequal([F1.panels.id], ["raster_1" "psth_1"]) ...
        && all([F1.panels.sharesTime]) && isempty(F1.panels(1).epochs) && istable(F1.epochs) && isequal(F1.panels(2).groups, F1.groups), ...
        'computeFigure: the first observation by default; both panels on the figure''s epochs and groups');
    check(isscalar(L1) && L1.skip == "" && L2.skip == "" && isscalar(L1.R.raster) && size(L2.R.rate, 2) == 1 ...
        && L1.meta.unitId == Tu.unitId(1) && L2.meta.unitId == Tu.unitId(1) && L2.name == shortUnitLabels(Tu.meta{1}.label) ...
        && L2.binding == "observation" && L2.category == "point", 'one unit in each layer''s R: the observed one, named by its label');
    [Eo, Go] = epochsOf([]);
    [sto, mo] = unitsOf();
    Rp = spikePSTH(sto, Eo, Window=[wD.pre wD.post], BinSec=0.01, SmoothSec=0.01, Measure="rate", Raster=true, Groups=Go, Meta=mo, ...
        ErrorType="sem", ErrorResamples=1000);
    u1 = find(Rp.meta.unitId == Tu.unitId(1));
    check(isscalar(u1) && isequaln(L2.R.rate, Rp.rate(:, u1, :)) && isequaln(L2.R.err.lo, Rp.err.lo(:, u1, :)) ...
        && isequaln(F1.epochs.t0, Eo.t0), 'the PSTH layer is spikePSTH''s PSTH of that unit over every unit''s epochs (the same epochs, bins and band)');
    F2 = rn.computeFigure(src, spec, Observation=Tu(2, :));
    Fs = rn.computeFigure(src, spec, Observation=struct('kind', "unit", 'unitId', Tu.unitId(2), 'channel', Tu.channel(2)));
    check(F2.observation.unitId == Tu.unitId(2) && F2.panels(2).layers(1).meta.unitId == Tu.unitId(2) ...
        && isequaln(Fs.panels(2).layers(1).R.rate, F2.panels(2).layers(1).R.rate), 'Observation= picks another unit (a table row or a struct)');

    % what an earlier compute made is taken again (Reuse): a look edit computes nothing, a data edit its panel only
    [Fr1, K1] = figureCompute(src, spec, Observation=Tu(1, :));
    [Fr2, K2] = figureCompute(src, spec, Observation=Tu(1, :), Reuse=K1);
    sl = spec;   % looks only: the titles, the layout and a panel's place, a font, a tick color, a layer's color, a note
    sl.title = "Looks"; sl.layout.padding = 0.4; sl.panels(1).rect = [0 0.4 1 0.6]; sl.style.FontSize = 13; sl.panels(1).title = "Rows";
    sl.panels(1).options.tickColor = "red"; sl.panels(2).layers(1).color = "#ff0000"; sl.panels(2).note.text = "a note";
    [Fr3, K3] = figureCompute(src, sl, Observation=Tu(1, :), Reuse=K2);
    sd = spec;   % the PSTH's bins
    sd.panels(2).options.bins.BinSec = 0.02;
    [Fr4, K4] = figureCompute(src, sd, Observation=Tu(1, :), Reuse=[K3 K2]);
    Fr5 = figureCompute(src, sd, Observation=Tu(1, :));
    [~, K6] = figureCompute(src, spec, Observation=Tu(2, :), Reuse=K2);
    made = @(K) sort(unique([K([K.from] == 0).kind]));
    check(~isempty(K1) && all([K1.from] == 0) && isequal(sort(unique([K1.kind])), ["epochs" "panel" "skip"]) ...
        && all([K2.from] > 0) && isequaln(Fr2.panels, Fr1.panels) && isequaln(Fr2.epochs, Fr1.epochs) && isequaln(Fr2.groups, Fr1.groups), ...
        'figureCompute Reuse: the same spec and observation take every step again (skip reasons, epochs, each panel), the same result');
    check(all([K3.from] > 0) && isequaln(Fr3.panels, Fr1.panels) && isequaln(Fr3.spec, sl), ...
        'an edit of the looks only (titles, layout and places, font, a tick or layer color, a note) computes nothing again');
    check(isequal(made(K4), ["panel" "skip"]) && nnz([K4.from] == 0 & [K4.kind] == "panel") == 1 && isequaln(Fr4.panels(1), Fr1.panels(1)) ...
        && isequaln(noCreated(Fr4.panels(2)), noCreated(Fr5.panels(2))) && ~isequaln(noCreated(Fr4.panels(2)), noCreated(Fr1.panels(2))), ...
        'an edit of the PSTH''s bins computes that panel (and the skip reasons) again, as a compute from scratch; the raster is taken again');
    check(isequal(made(K6), "panel") && nnz([K6.from] == 0) == 2, 'another observation computes its panels again, on the epochs kept');
    % the figure's own epochs, as the Export code script takes them: figureCompute's
    [Ee, Ge] = figureEpochs(src, spec);
    sb = spec;   % a PSTH baseline reaching before the recording for the first event, a raster sorted by a trial parameter
    sb.panels(2).options.baseline.Mode = "subtract";
    sb.panels(2).options.baseline.Window = [-(min(Ee.t0) + 0.005) 0];
    sb.panels(1).options.rasterSort = "Depth";
    Fb = figureCompute(src, sb, Observation=Tu(1, :));
    [Eb, Gb] = figureEpochs(src, sb);
    check(isequaln(Ee, Fr1.epochs) && isequaln(Ge, Fr1.groups) && isequaln(Eb, Fb.epochs) && isequaln(Gb, Fb.groups) ...
        && height(Eb) == height(Ee) - 1 && ismember("Depth", string(Eb.Properties.VariableNames)), ...
        'figureEpochs: the figure''s epochs and groups as figureCompute aligns them (a panel''s baseline drops the epoch it takes out of the recording, a raster''s sort parameter is copied)');
    rnC = EphysAnalysisRunner(cfg, LogFcn=[]);
    srcC = rnC.source(1);
    FC1 = rnC.computeFigure(srcC, spec, Observation=Tu(1, :), Reuse=true);
    nC = numel(rnC.FigureCache);
    FC2 = rnC.computeFigure(srcC, sl, Observation=Tu(1, :), Reuse=true);
    nC2 = numel(rnC.FigureCache);
    rnC.computeFigure(srcC, spec, Observation=Tu(1, :));   % a run's compute: nothing kept
    nC3 = numel(rnC.FigureCache);
    % CacheOnly: the cache alone, or figureCompute:CacheMiss with the cache untouched
    FC3 = rnC.computeFigure(srcC, sl, Observation=Tu(1, :), Reuse=true, CacheOnly=true);
    cacheBefore = rnC.FigureCache;
    missId = '';
    try
        rnC.computeFigure(srcC, sd, Observation=Tu(1, :), Reuse=true, CacheOnly=true);
    catch me
        missId = me.identifier;
    end
    FC4 = rnC.computeFigure(srcC, sl, Observation=Tu(1, :), Reuse=true, CacheOnly=true);
    check(isequaln(FC3.panels, FC1.panels) && strcmp(missId, 'figureCompute:CacheMiss') && isequaln(rnC.FigureCache, cacheBefore) ...
        && isequaln(FC4.panels, FC1.panels), ...
        'computeFigure CacheOnly: a cached spec returns the same figure, a changed panel throws figureCompute:CacheMiss, the cache serves the first spec after');
    rnC.clearSources();
    check(nC == numel(K1) && nC2 == nC && nC3 == nC && isempty(rnC.FigureCache) && isequaln(FC2.panels, FC1.panels) ...
        && isequaln(arrayfun(@noCreated, FC1.panels, 'UniformOutput', false), arrayfun(@noCreated, Fr1.panels, 'UniformOutput', false)) && rnC.FigureCacheMB > 0, ...
        sprintf(['computeFigure Reuse=true keeps what it computed in FigureCache (%d entries) and takes it again for a look edit; ' ...
        'a compute without Reuse keeps nothing; clearSources forgets it'], nC));

    % a continuous panel: LFP following the unit, AUX fixed, AUX following (skipped)
    lfpL = EphysAnalysisConfig.defaultLayer("continuous");
    auxL = lfpL; auxL.source = "AUX"; auxL.binding = "fixed"; auxL.channels = [1 2]; auxL.aggregate = "mean";
    auxF = lfpL; auxF.source = "AUX";
    stack = EphysAnalysisConfig.placePanel(cfg.Figures(cfg.figureIndex("rp")), ...
        struct('id', "sig", 'type', "continuous", 'layers', [lfpL auxL auxF]), "below", "psth_1");
    stack.id = "stack";
    cfg = cfg.addFigure(stack);
    ss = cfg.figureFor("stack");
    F3 = rn.computeFigure(src, ss, Observation=Tu(2, :));
    Ls = F3.panels(3).layers;
    [Yl, fsl] = selectChannels(src, "LFP");
    col = find(mL.recordingChannel == Tu.channel(2), 1);
    Rref = evokedPotential(Yl, fsl, F3.epochs, Window=[ss.window.pre ss.window.post], Channels=col, Groups=F3.groups, Meta=mL(col, :));
    check(Ls(1).skip == "" && isequal(Ls(1).R.channels, col) && isequaln(Ls(1).R.mean, Rref.mean) && Ls(1).name == "LFP ch " + Tu.channel(2) ...
        && Ls(1).meta.recordingChannel == Tu.channel(2), 'an LFP layer following the unit reads the column of its recording channel, as evokedPotential does');
    d2 = Ls(2).R.layerMean;
    check(Ls(2).skip == "" && isequal(Ls(2).R.channels(:).', [1 2]) && Ls(2).R.units == "V" && size(Ls(2).R.mean, 2) == 2 ...
        && isequaln(d2.mean, mean(Ls(2).R.mean, 2, 'omitnan')) && isequal(size(d2.lo), size(d2.mean)) && d2.over == "channels" && d2.n == 2, ...
        'a fixed AUX layer reads its columns; aggregate "mean" adds their mean with a band across them (R.layerMean)');
    auxMsg = "AUX has no recording channel: bind it to fixed channels";
    [~, lr] = figureSkipReason(src, ss);
    hit = [lr.panel] == "sig" & [lr.layer] == 3;
    check(Ls(3).skip == auxMsg && isempty(Ls(3).R) && F3.panels(3).skip == "" && isscalar(lr(hit)) && lr(hit).reason == auxMsg ...
        && all([lr(~hit).reason] == ""), 'an AUX layer following a unit is skipped with its reason (figureSkipReason''s too); the others are computed');
    sm = ss;
    sm.panels(3).layers = auxL;
    sm.panels(3).options.transform = "magnitude";
    sm.panels(3).options.baseline.Mode = "subtract";
    sm.panels(3).options.baseline.Window = [ss.window.pre 0];
    Fm = rn.computeFigure(src, sm, Observation=Tu(2, :));
    Lm = Fm.panels(3).layers(1);
    [Ya, fsa, mA] = selectChannels(src, "AUX");
    Rm = evokedPotential(Ya, fsa, Fm.epochs, Window=[ss.window.pre ss.window.post], Channels=[1 2], Baseline=[ss.window.pre 0], ...
        Groups=Fm.groups, Meta=mA([1 2], :), Units=mA.units(1), Magnitude=true);
    check(Lm.skip == "" && size(Lm.R.mean, 2) == 1 && Lm.R.magnitude && isequaln(Lm.R.mean, Rm.mean) ...
        && Lm.name == "magnitude of 2 AUX channels", ...
        'transform "magnitude": the AUX layer''s channels as one trace, their vector magnitude after the baseline (evokedPotential''s Magnitude)');

    % a fixed point layer keeping three units, aggregate "mean"
    n3 = min(3, nU);
    fx = EphysAnalysisConfig.defaultLayer("psth");
    fx.binding = "fixed"; fx.units.ids = Tu.unitId(1:n3).'; fx.aggregate = "mean";
    cfg = cfg.addFigure(struct('panels', {{struct('id', "mean3", 'type', "psth", 'layers', fx)}}), Id="agg");
    sa = cfg.figureFor("agg");
    Fa = rn.computeFigure(src, sa);
    Ra = Fa.panels(1).layers(1).R;
    semU = std(Ra.rate, 0, 2, 'omitnan') / sqrt(n3);
    check(sa.observe.kind == "dataset" && Fa.observation.kind == "dataset" && size(Ra.rate, 2) == n3 && isequal(sort(Ra.meta.unitId), sort(Tu.unitId(1:n3))) ...
        && isequaln(Ra.layerMean.mean, mean(Ra.rate, 2, 'omitnan')) && Ra.layerMean.n == n3 && Ra.layerMean.over == "units" ...
        && max(abs(Ra.layerMean.hi - Ra.layerMean.mean - semU), [], 'all') < 1e-9 && Fa.panels(1).layers(1).name == "mean of " + n3 + " units", ...
        sprintf('a fixed layer keeping %d units, aggregate "mean": each in R.rate, their mean +/- SEM across them in R.layerMean', n3));

    % events: marks and a train
    ev = EphysAnalysisConfig.defaultLayer("raster");
    ev.source = "events"; ev.binding = "fixed"; ev.event.line = "Stim";
    tr = ev; tr.eventsAs = "train";
    fe = cfg.Figures(cfg.figureIndex("rp"));
    fe.id = "events";
    fe.panels(1).layers = [fe.panels(1).layers ev tr];
    fe.panels(2).layers = tr;
    cfg = cfg.addFigure(fe);
    se = cfg.figureFor("events");
    Fe = rn.computeFigure(src, se, Observation=Tu(1, :));
    Lm = Fe.panels(1).layers(2);
    Lt = Fe.panels(1).layers(3);
    Lp = Fe.panels(2).layers(1);
    M = epochEvents(src, Fe.epochs, Sequences=eventMarkRef(ev.event));
    nE = height(Fe.epochs);
    check(Lm.skip == "" && Lm.R.kind == "events" && isequaln(Lm.R.marks, M) && Lm.name == "Stim onset" && Lm.eventsAs == "marks", ...
        'events marks: epochEvents of the line over the figure''s epochs, named by the line');
    at0 = abs(Lt.R.raster.times) < 1e-9;
    check(Lt.skip == "" && Lt.name == "Stim onset" && Lt.R.labels == "Stim onset" && Lt.R.meta.class == "event" && Lt.eventsAs == "train" ...
        && isscalar(Lt.R.raster) && isequal(unique(Lt.R.raster.epoch(at0)).', 1:nE), ...
        'events as a train: a one-unit spike train named by the line, with a raster event at 0 in every epoch');
    [~, kPk] = max(sum(Lp.R.rate, 3));
    check(Lp.skip == "" && abs(Lp.R.edges(kPk)) < 1e-9 && nnz(abs(M.t) < 1e-9) == nE && nnz(at0) == nE, ...
        'the train''s PSTH of the Stim line peaks in the bin from 0 when aligned to Stim onset, as epochEvents'' latencies of 0 say');

    % events as spans, and an event-trace panel (the Stim and Platform lines, a units layer it refuses); intervalsOf is the oracle
    spanL = ev; spanL.eventsAs = "span";
    fSpan = cfg.Figures(cfg.figureIndex("rp"));
    fSpan.id = "spans";
    fSpan.panels(1).layers = [fSpan.panels(1).layers spanL];
    fSpan.panels(2).layers = [fSpan.panels(2).layers spanL];
    cfg = cfg.addFigure(fSpan);
    Fsp = rn.computeFigure(src, cfg.figureFor("spans"), Observation=Tu(1, :));
    Ss = Fsp.panels(1).layers(2);
    [epS, onS, offS] = intervalsOf("Stim", Fsp.epochs);
    check(Ss.skip == "" && Ss.R.kind == "events" && isempty(Ss.R.marks) && isequal(Ss.R.spans.epoch, epS) ...
        && max(abs(Ss.R.spans.on - onS)) < 1e-9 && max(abs(Ss.R.spans.off - offS)) < 1e-9 ...
        && Ss.eventsAs == "span" && Ss.name == "Stim onset" && isequaln(Fsp.panels(2).layers(2).R.spans, Ss.R.spans), ...
        sprintf('events as spans: each epoch''s Stim intervals from onset to offset (%d), the same on the raster and the PSTH', numel(onS)));
    et2 = ev; et2.event.line = "Platform";
    etU = layerOf("raster"); etU.binding = "fixed";
    cfg = cfg.addFigure(struct('panels', {{struct('id', "et", 'type', "eventTrace", 'layers', [ev et2 etU])}}), Id="trace");
    Ftrace = rn.computeFigure(src, cfg.figureFor("trace"));
    Lt1 = Ftrace.panels(1).layers(1);
    Lt2 = Ftrace.panels(1).layers(2);
    [epP, onP, offP] = intervalsOf("Platform", Ftrace.epochs);
    check(Ftrace.panels(1).sharesTime && Lt1.skip == "" && Lt1.R.kind == "eventTrace" && Lt1.name == "Stim" && Lt2.name == "Platform" ...
        && isequal(Lt2.R.epoch, epP) && max(abs(Lt2.R.on - onP)) < 1e-9 && max(abs(Lt2.R.off - offP)) < 1e-9 ...
        && Lt1.R.nEpochs == height(Ftrace.epochs) && isequal(size(Lt1.R.window), [height(Ftrace.epochs) 2]) ...
        && contains(Ftrace.panels(1).layers(3).skip, "event-trace panels do not draw units"), ...
        sprintf('an event-trace panel: each line''s intervals overlapping each epoch (%d Platform), named by the line; a units layer skipped', numel(onP)));
    srcZ = src;
    srcZ.events.Stim(:, 2) = srcZ.events.Stim(:, 1);   % every interval a single instant
    check(strcmp(errorId(@() epochIntervals(srcZ, Ftrace.epochs, eventMarkRef(ev.event))), 'epochIntervals:NoOffsets') ...
        && isempty(epochIntervals(src, Ftrace.epochs, struct('line', "Stim", 'which', "all", 'timeRange', [1e6 Inf], 'scope', "recording")).on), ...
        'a line without an offset after its onsets is refused (epochIntervals:NoOffsets); a reference picking no event gives no interval');
    check(isequal(Lt1.R.epochGroup, double(Ftrace.epochs.groupIndex)) && isequaln(Lt1.R.epochStop, Ftrace.epochs.t1 - Ftrace.epochs.t0) ...
        && isequal(Lt1.R.groups, Ftrace.groups) && height(Lt1.R.epochs) == height(Ftrace.epochs) && ~isfield(Lt1.R, 'rasterSortEvent'), ...
        'an event trace''s result holds what sorts its sub-rows: each epoch''s group and stop latency, the groups and the epochs');
    srcZ1 = src;   % one Stim interval in the first epoch made zero length: kept among the others
    kZ = find(src.events.Stim(:, 1) >= Ftrace.epochs.tStart(1) & src.events.Stim(:, 1) <= Ftrace.epochs.tStop(1), 1);
    srcZ1.events.Stim(kZ, 2) = srcZ1.events.Stim(kZ, 1);
    FtZ = rn.computeFigure(srcZ1, cfg.figureFor("trace"));
    RZ = FtZ.panels(1).layers(1).R;
    zOn = src.events.Stim(kZ, 1) - Ftrace.epochs.t0(1);
    check(numel(RZ.on) == numel(Lt1.R.on) && any(RZ.on == RZ.off & abs(RZ.on - zOn) < 1e-9 & RZ.epoch == 1), ...
        'a zero-length interval among longer ones is kept (onset = offset), not dropped');
    cfg = cfg.addFigure(struct('panels', {{struct('id', "et", 'type', "eventTrace", 'layers', [ev et2], 'options', ...
        struct('trials', "rows", 'rasterSort', "event", 'rasterSortEvent', struct('line', "Platform", 'edge', "onset")))}}), Id="traceSort");
    FtS = rn.computeFigure(src, cfg.figureFor("traceSort"));
    oS = FtS.spec.panels(1).options;
    [tS, labS] = eventLatency(src, FtS.epochs, oS.rasterSortEvent);
    check(all(arrayfun(@(l) isequaln(l.R.rasterSortEvent.t, tS) && l.R.rasterSortEvent.label == labS, FtS.panels(1).layers)), ...
        sprintf('trials "rows" sorted by an event: each layer''s result holds the epochs'' latencies to it (%s)', labS));

    % a panel's own window
    fo = cfg.Figures(cfg.figureIndex("rp"));
    fo.id = "own";
    fo.panels(2).window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.3);
    cfg = cfg.addFigure(fo);
    so = cfg.figureFor("own");
    Fo = rn.computeFigure(src, so, Observation=Tu(1, :));
    Po = Fo.panels(2);
    check(istable(Po.epochs) && ~Po.sharesTime && Fo.panels(1).sharesTime && isempty(Fo.panels(1).epochs) ...
        && all(abs(Po.epochs.tStop - Po.epochs.t0 - 0.3) < 1e-9) && all(abs(Po.epochs.tStart - Po.epochs.t0 + 0.1) < 1e-9) ...
        && isequal(Po.groups.label, Fo.groups.label) && sum(Po.groups.n) == height(Po.epochs) ...
        && all(abs(Po.layers(1).R.window - [-0.1 0.3]) < 1e-9) && isequal(Po.layers(1).R.groups.label, Fo.groups.label), ...
        'a panel''s own window: its own epochs over it, with the figure''s groups');

    % a channel observation
    k1 = find(Tc.channel == Tu.channel(1), 1);
    fc = cfg.Figures(cfg.figureIndex("ct"));
    fc.id = "chan";
    fc.observe.data = "LFP";
    muaL = lfpL; muaL.source = "MUA";
    fc.panels(1).layers = [fc.panels(1).layers muaL];
    fc = EphysAnalysisConfig.placePanel(fc, struct('id', "r", 'type', "raster", 'layers', EphysAnalysisConfig.defaultLayer("raster")), ...
        "below", "continuous_1");
    cfg = cfg.addFigure(fc);
    sch = cfg.figureFor("chan");
    Fc = rn.computeFigure(src, sch, Observation=Tc(k1, :));
    [~, ~, mM] = selectChannels(src, "MUA");
    Lc = Fc.panels(1).layers;
    check(isscalar(k1) && Fc.observation.kind == "channel" && Fc.observation.column == Tc.column(k1) && isequal(Lc(1).R.channels, Tc.column(k1)) ...
        && isequal(Lc(2).R.channels, find(mM.recordingChannel == Tc.channel(k1), 1)) && Fc.panels(2).layers(1).skip == "" ...
        && all(Fc.panels(2).layers(1).meta.channel == Tc.channel(k1)) && any(Fc.panels(2).layers(1).meta.unitId == Tu.unitId(1)), ...
        'a channel observation: its own column, the same recording channel in the MUA extract, the units on that channel');

    % a panel whose only layer is skipped (an AUX layer following a unit)
    auxOnly = EphysAnalysisConfig.defaultLayer("continuous");
    auxOnly.source = "AUX";
    cfg = cfg.addFigure(struct('observe', struct('data', "units"), 'panels', {{struct('id', "auxonly", 'type', "continuous", ...
        'layers', auxOnly)}}), Id="auxonly");
    Fn = rn.computeFigure(src, cfg.figureFor("auxonly"), Observation=Tu(1, :));
    check(Fn.panels(1).skip == "" && Fn.panels(1).layers(1).skip == auxMsg && isempty(Fn.panels(1).layers(1).R), ...
        'a panel whose only layer is skipped keeps the layer and its reason');

    % a parameter or a baseline the panel cannot use skips it, not the figure
    fr = cfg.Figures(cfg.figureIndex("rp"));
    fr.id = "nosort";
    fr.panels(1).options.rasterSort = "NoSuchSort";
    cfg = cfg.addFigure(fr);
    Fr = rn.computeFigure(src, cfg.figureFor("nosort"), Observation=Tu(1, :));
    check(~ismember("NoSuchSort", string(src.trials.Properties.VariableNames)) && Fr.panels(1).skip == "no trial parameter NoSuchSort" ...
        && Fr.panels(1).layers(1).skip == "no trial parameter NoSuchSort" && isempty(Fr.panels(1).layers(1).R) ...
        && Fr.panels(2).skip == "" && Fr.panels(2).layers(1).skip == "" && isequaln(Fr.panels(2).layers(1).R.rate, L2.R.rate), ...
        'a raster sorted by a parameter the trials lack is skipped with that reason; the PSTH under it is still computed');
    fbb = cfg.Figures(cfg.figureIndex("ct"));
    fbb.id = "badbase";
    fbb.panels(1).options.baseline = struct('Mode', "subtract", 'Window', [-1 -0.5]);
    cfg = cfg.addFigure(fbb);
    Fbb = rn.computeFigure(src, cfg.figureFor("badbase"), Observation=Tc(1, :));
    check(Fbb.panels(1).skip == "" && startsWith(Fbb.panels(1).layers(1).skip, "Baseline [") && isempty(Fbb.panels(1).layers(1).R), ...
        sprintf('a signal''s baseline with no sample in the window skips the layer with the reason ("%s")', Fbb.panels(1).layers(1).skip));
    fzb = cfg.Figures(cfg.figureIndex("rp"));   % a z-score over one whole bin: the PSTH is skipped, the raster over it is not
    fzb.id = "zbase";
    fzb.panels(2).options.bins.BinSec = 0.1;
    fzb.panels(2).options.baseline.Mode = "zscore";
    fzb.panels(2).options.baseline.Window = [-0.1 0];
    Fzb = rn.computeFigure(src, cfg.addFigure(fzb).figureFor("zbase"), Observation=Tu(1, :));
    crb = cfg.addFigure("rate", Id="pbase");    % a probability over the 1-s window against a 0.2-s baseline
    krb = crb.figureIndex("pbase");
    crb.Figures(krb).panels(1).options.measure = "probability";
    crb.Figures(krb).panels(1).options.baseline.Mode = "subtract";
    crb.Figures(krb).panels(1).options.baseline.Window = [-0.2 0];
    Frb = rn.computeFigure(src, crb.figureFor("pbase"), Observation=Tu(1, :));
    ccb = cfg.addFigure("corrmap", Id="longbin");   % a peak rate in bins longer than every window
    kcb = ccb.figureIndex("longbin");
    ccb.Figures(kcb).panels(1).options.metric = "peak";
    ccb.Figures(kcb).panels(1).options.bins.BinSec = 100;
    Fcb = rn.computeFigure(src, ccb.figureFor("longbin"));
    check(startsWith(Fzb.panels(2).layers(1).skip, "BaselineMode ""zscore""") && isempty(Fzb.panels(2).layers(1).R) ...
        && Fzb.panels(1).layers(1).skip == "" && isstruct(Fzb.panels(1).layers(1).R) ...
        && startsWith(Frb.panels(1).layers(1).skip, "Measure ""probability""") && isempty(Frb.panels(1).layers(1).R) ...
        && startsWith(Fcb.panels(1).layers(1).skip, "Every epoch window is shorter") && isempty(Fcb.panels(1).layers(1).R), ...
        'a z-score or probability baseline the measure cannot use, or a unit correlation''s bin longer than the windows, skips the layer with the reason, not the figure');

    % probemap, corrmap, waveforms
    Fp = rn.computeFigure(src, sp);
    Lpm = Fp.panels(1).layers(1);
    if isempty(src.probe)
        check(Fp.panels(1).skip == "no probe map", 'probemap: no probe map in the fixture, the panel says so');
    else
        Tsum = unitSummary(src, Source="units", Units=U0, Ref=D.EventRef, Selection=D.Selection);
        Rpm = probeMapValues(Tsum, src.probe, Value="rate");
        check(Lpm.skip == "" && Lpm.R.kind == "probemap" && isequaln(Lpm.R.value, Rpm.value) && isempty(Fp.epochs) && isempty(Fp.panels(1).groups), ...
            'probemap: the units'' rates on the units, as unitSummary + probeMapValues give them; no epochs');
    end
    cfg = cfg.addFigure("corrmap", Id="cm");
    Fcm = rn.computeFigure(src, cfg.figureFor("cm"));
    Rcm = unitCorrelation(sto, Eo, Metric="mean", Type="pearson", FisherZ=false, BinSec=0.01, SmoothSec=0.01, Baseline=[], ...
        BaselineMode="none", Groups=Go, Meta=mo);
    Lcm = Fcm.panels(1).layers(1);
    check(Lcm.skip == "" && Lcm.R.kind == "corrmap" && isequaln(Lcm.R.r, Rcm.r) && size(Lcm.R.r, 1) == height(Rcm.meta) && size(Lcm.R.r, 1) >= 2, ...
        'corrmap: the units'' pairwise correlations, as unitCorrelation gives them');
    cmRaw = cfg.Figures(cfg.figureIndex("cm"));
    cmRaw.id = "cmRaw";
    cmRaw.panels(1).options.detrend = false;
    Fraw = rn.computeFigure(src, cfg.addFigure(cmRaw).figureFor("cmRaw"));
    Rraw = unitCorrelation(sto, Eo, Metric="mean", Type="pearson", FisherZ=false, Detrend=false, BinSec=0.01, SmoothSec=0.01, ...
        Baseline=[], BaselineMode="none", Groups=Go, Meta=mo);
    check(cfg.figureFor("cm").panels(1).options.detrend && Lcm.R.detrend && ~Fraw.panels(1).layers(1).R.detrend ...
        && isequaln(Fraw.panels(1).layers(1).R.r, Rraw.r), ...
        'corrmap: its detrend option (on by default, as unitCorrelation''s Detrend) reaches unitCorrelation');
    cfg = cfg.addFigure("waveforms", Id="wf");
    sw = cfg.figureFor("wf");
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Fw = rn.computeFigure(src, sw, Observation=Tu(1, :));
    warning(wsn); warning(wsw);
    Lw = Fw.panels(1).layers(1);
    check(sw.observe.kind == "unit" && Lw.skip == "" && Lw.R.kind == "waveforms" && Lw.R.n == 1 && Lw.meta.unitId == Tu.unitId(1) ...
        && isscalar(Lw.R.waveforms.mean) && ismember(Lw.R.waveforms.from, ["spikes" "template"]) && isempty(Fw.epochs), ...
        'waveforms: the observed unit''s mean waveform (unitWaveforms); not aligned, no epochs');

    % cancel, checkpoints
    nPolls = 0;
    rn.clearCancel();
    rn.PollFcn = @countPoll;
    Fq = rn.computeFigure(src, spec, Observation=Tu(1, :));
    rn.PollFcn = @() rn.cancel();
    cid = string(errorId(@() rn.computeFigure(src, spec, Observation=Tu(1, :))));
    rn.PollFcn = [];
    rn.clearCancel();
    check(nPolls >= 5 && isequaln(Fq.panels(2).layers(1).R.rate, L2.R.rate) && cid == "EphysAnalysisRunner:Canceled", ...
        sprintf('with PollFcn set, computeFigure reaches %d checkpoints; a cancel() there stops it (EphysAnalysisRunner:Canceled)', nPolls));

    % figureCompute: the runner's computeFigure without a runner
    Fg = figureCompute(src, spec, Observation=Tu(2, :));
    Fr2 = rn.computeFigure(src, spec, Observation=Tu(2, :));
    nChk = 0;
    Fg2 = figureCompute(src, spec, Observation=Tu(2, :), Check=@countCheck);
    cidF = string(errorId(@() figureCompute(src, spec, Observation=Tu(2, :), Check=@() error('test:Stop', 'stop'))));
    check(isequaln(noCreatedFigure(Fg), noCreatedFigure(Fr2)) && isequaln(noCreatedFigure(Fg2), noCreatedFigure(Fr2)) ...
        && nChk >= 5 && cidF == "test:Stop", ...
        sprintf('figureCompute equals computeFigure''s result (but the creation times); Check= is called at %d checkpoints and what it throws stops the compute', nChk));

    % figureOutputName: {Plot} the figure, {Unit} the observation, "_<Unit>" when the pattern does not tell them apart
    pat = "{Name}_{Plot}";
    u2 = shortUnitLabels(Tu.meta{2}.label);
    n1 = figureOutputName(pat, "DS-1", spec, Tu(2, :), 2, nU);
    n2 = figureOutputName("{Name}_{Plot}_{Unit}", "DS-1", spec, Tu(2, :), 2, nU);
    n3 = figureOutputName("{Plot}_{Index}_{Kind}", "DS-1", spec, Tu(2, :), 2, nU);
    n4 = figureOutputName(pat, "DS-1", spec, Tu(2, :), 1, 1);
    n5 = figureOutputName(pat, "DS-1", sc, Tc(1, :), 1, height(Tc));
    n6 = figureOutputName(pat, "DS-1", sp, Td, 1, 1);
    n7 = figureOutputName(pat, "DS-1", spec, struct('kind', "unit", 'unitId', 7), 1, 2);
    check(n1 == "DS-1_rp_" + u2 && n2 == "DS-1_rp_" + u2 && n3 == "rp_2_figure" && n4 == "DS-1_rp" ...
        && n5 == "DS-1_ct_ch" + Tc.channel(1) && n6 == "DS-1_pm" && n7 == "DS-1_rp_u7", ...
        sprintf('figureOutputName: "%s", "%s" ({Unit}), "%s" ({Index}: no suffix), "%s" (one observation), "%s", "%s", "%s"', ...
        n1, n2, n3, n4, n5, n6, n7));

    detObs = @(lbl, ch) struct('kind', "unit", 'unitId', ch, 'meta', table(lbl, ch, "det", 'VariableNames', {'label', 'unitId', 'class'}));
    d1 = figureOutputName(pat, "DS-1", spec, detObs("Shank_1", 1), 1, 2);
    d2 = figureOutputName(pat, "DS-1", spec, detObs("Shank_2", 2), 2, 2);
    check(d1 == "DS-1_rp_Shank_1" && d2 == "DS-1_rp_Shank_2", ...
        sprintf('figureOutputName: detections keep their channel''s whole name ("%s", "%s"), never one shared short label', d1, d2));

    % figureCaption
    capU =figureCaption(spec, Tu, Dataset=src.name);
    capD = figureCaption(sp, Td);
    check(startsWith(capU, sprintf("rp: %d observations (sorted units", nU)) && contains(capU, " of " + src.name) ...
        && contains(capU, "panels: raster, PSTH") && contains(capU, "aligned to Stim onset") && contains(capU, "window [-0.2 0.8] s") ...
        && contains(capU, "groups by Depth") && startsWith(capD, "pm: 1 observation (the dataset); panels: probe map") ...
        && ~contains(capD, "aligned") && endsWith(capD, "."), "figureCaption: " + capU + " / " + capD);
    % ... panels with an event, a window or trials of their own (raster_1, psth_1)
    sOwn = spec;
    sOwn.panels(2).ref.edge = "offset";
    capO1 = figureCaption(sOwn, Tu);
    check(contains(capO1, "aligned to Stim onset; window [-0.2 0.8] s; groups by Depth; psth_1: aligned to Stim offset") ...
        && ~contains(capU, "psth_1:"), "figureCaption names the panel with an event of its own: " + capO1);
    sOwn.panels(1).ref.edge = "offset";
    capO2 = figureCaption(sOwn, Tu);
    check(~contains(capO2, "Stim onset") && contains(capO2, "raster_1: aligned to Stim offset; psth_1: aligned to Stim offset"), ...
        "figureCaption leaves out the figure's event when no panel uses it: " + capO2);
    sOwn = spec;
    sOwn.panels(1).window.pre = -0.1;
    sOwn.panels(1).window.post = 0.3;
    sOwn.panels(1).selection.response = "Hit";
    sOwn.panels(1).selection.filter = "Depth > 0";
    sOwn.panels(1).selection.groupBy = string.empty(1, 0);
    capO3 = figureCaption(sOwn, Tu);
    check(contains(capO3, "aligned to Stim onset; window [-0.2 0.8] s; groups by Depth; " + ...
        "raster_1: window [-0.1 0.3] s, its own trials (Hit, filter Depth > 0, not grouped)"), ...
        "figureCaption names the panel with a window and trials of its own: " + capO3);

    % firing rate and tuning curve panels, an auROC PSTH, a stacked PSTH, the waveforms' probe layout
    m3 = min(3, nU);
    cfg = cfg.addFigure("rate", Id="rt");
    Frt = rn.computeFigure(src, cfg.figureFor("rt"), Observation=Tu(1, :));
    [st1, m1] = unitsOf(Tu.unitId(1));
    Rrt = firingRate(st1, Eo, Measure="rate", Baseline=[], Normalize="none", Groups=Go, Meta=m1, ErrorType="sem", ErrorResamples=1000);
    Lrt = Frt.panels(1).layers(1);
    check(Lrt.skip == "" && Lrt.R.kind == "rate" && size(Lrt.R.meanRate, 1) == 1 && Lrt.meta.unitId == Tu.unitId(1) ...
        && isequaln(Lrt.R.meanRate, Rrt.meanRate) && isequaln(Lrt.R.rate, Rrt.rate) && isequaln(Lrt.R.err.lo, Rrt.err.lo) ...
        && isequal(Lrt.R.groups.label, Rrt.groups.label) && ~Frt.panels(1).sharesTime && istable(Frt.epochs), ...
        'a rate panel of the observed unit is firingRate''s rates of that unit (the same epochs, groups and error)');
    fr3 = cfg.Figures(cfg.figureIndex("rt"));
    fr3.id = "rt3";
    fx3 = EphysAnalysisConfig.defaultLayer("rate");
    fx3.binding = "fixed"; fx3.units.ids = Tu.unitId(1:m3).'; fx3.aggregate = "mean";
    fr3.panels(1).layers = [fr3.panels(1).layers fx3];
    fr3.panels(1).options.display = "box";
    fr3.panels(1).options.waveform = struct('mode', "both", 'location', "southwest", 'width', 1.5, 'height', 0.75, ...
        'timeMs', [-0.5 1], 'ampScale', "fixed", 'ampLim', [-300 150]);
    cfg = cfg.addFigure(fr3);
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Frt3 = rn.computeFigure(src, cfg.figureFor("rt3"), Observation=Tu(2, :));
    warning(wsn); warning(wsw);
    Lr3 = Frt3.panels(1).layers(2);
    check(Lr3.skip == "" && size(Lr3.R.meanRate, 1) == m3 && isequaln(Lr3.R.layerMean.mean, reshape(mean(Lr3.R.meanRate, 1, 'omitnan'), 1, 1, [])) ...
        && Lr3.R.layerMean.n == m3 && Frt3.panels(1).layers(1).meta.unitId == Tu.unitId(2), ...
        'a rate panel''s second layer: three fixed units and their mean (R.layerMean over the units'' means)');
    check(isfield(Frt3.panels(1).layers(1).R, 'waveforms') && ~isfield(Frt.panels(1).layers(1).R, 'waveforms'), ...
        'a rate panel with its waveform on reads its units'' waveforms (the inset); off, none');
    cfg = cfg.addFigure("tuning", Id="tc");
    stc = cfg.figureFor("tc");
    Ftc = rn.computeFigure(src, stc, Observation=Tu(1, :));
    Et = epochsOf([], "Depth");
    Ft = firingRate(st1, Et, Measure="rate", Baseline=[], Normalize="none", Groups=Go, Meta=m1);
    Rtc = tuningCurve(Ft.rate, Et.Depth, Series=[], Param="Depth", SeriesParam="", Meta=m1, Units=Ft.units, ErrorType="sem", ...
        ErrorResamples=1000);
    Ltc = Ftc.panels(1).layers(1);
    check(Ltc.skip == "" && Ltc.R.kind == "tuning" && Ltc.R.param == "Depth" && stc.panels.options.param == "" ...
        && isequal(Ltc.R.x, Rtc.x) && isequaln(Ltc.R.mean, Rtc.mean) && isequaln(Ltc.R.err.lo, Rtc.err.lo) && isequal(Ltc.R.series, Rtc.series) ...
        && ismember("Depth", string(Ftc.epochs.Properties.VariableNames)), ...
        'a tuning panel (param "" = the figure''s groupBy, Depth) is tuningCurve''s curve of that unit (firingRate over Depth)');
    ft2 = cfg.Figures(cfg.figureIndex("tc"));
    ft2.id = "tc2";
    ft2.panels(1).options.seriesParam = "TrialType";
    ft2.panels(1).options.waveform.mode = "mean";
    ft2.selection = struct('groupBy', string.empty(1, 0));
    cfg = cfg.addFigure(ft2);
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Ftc2 = rn.computeFigure(src, cfg.figureFor("tc2"), Observation=Tu(1, :));
    warning(wsn); warning(wsw);
    Lt2 = Ftc2.panels(1).layers(1);
    expParam = figureTuningParamOf(src);
    check(Lt2.skip == "" && Lt2.R.param == expParam && Lt2.R.seriesParam == "TrialType" && height(Lt2.R.groups) >= 1 ...
        && isfield(Lt2.R, 'waveforms') && isequal(sort(string(Ftc2.epochs.Properties.VariableNames(end-1:end))), sort([expParam "TrialType"])), ...
        sprintf('a tuning panel without groupBy tunes over the first numeric trial parameter (%s), a series per TrialType, with the waveform inset', expParam));
    fm2 = cfg.Figures(cfg.figureIndex("tc"));
    fm2.id = "tcmiss";
    fm2.panels(1).options.param = "NoSuchParam";
    cfg = cfg.addFigure(fm2);
    Ftm = rn.computeFigure(src, cfg.figureFor("tcmiss"), Observation=Tu(1, :));
    [rm, lrm] = figureSkipReason(src, cfg.figureFor("tcmiss"));
    check(rm == "" && Ftm.panels(1).skip == "no trial parameter NoSuchParam" && Ftm.panels(1).layers(1).skip == "no trial parameter NoSuchParam" ...
        && isempty(Ftm.panels(1).layers(1).R) && any([lrm.reason] == "no trial parameter NoSuchParam"), ...
        'a tuning panel over a parameter the trials lack is skipped: "no trial parameter NoSuchParam" (figureSkipReason too)');
    fa4 = cfg.Figures(cfg.figureIndex("rp"));
    fa4.id = "auroc";
    fa4.panels(2).options.baseline = struct('Mode', "auroc", 'Window', [-0.2 0]);
    cfg = cfg.addFigure(fa4);
    wa1 = warning('off', 'aurocCall:NoCutoff');
    wa2 = warning('off', 'aurocCall:WideCutoff');
    Fau = rn.computeFigure(src, cfg.figureFor("auroc"), Observation=Tu(1, :));
    [Ea, Ga] = epochsOf([-0.2 0]);
    Rau = spikePSTH(st1, Ea, Window=[wD.pre wD.post], BinSec=0.01, SmoothSec=0.01, Measure="rate", Baseline=[-0.2 0], ...
        BaselineMode="auroc", Raster=true, Groups=Ga, Meta=m1, Auroc=EphysAnalysisConfig.defaults("Auroc"), ErrorType="sem", ...
        ErrorResamples=1000);
    warning(wa2); warning(wa1);
    Lau = Fau.panels(2).layers(1);
    check(Lau.skip == "" && isfield(Lau.R, 'auroc') && ~isempty(Lau.R.auroc) && Lau.R.units == "auROC" && isequaln(Lau.R.rate, Rau.rate) ...
        && isequaln(Lau.R.t, Rau.t) && isequal(Lau.R.auroc.direction, Rau.auroc.direction) && isequaln(Lau.R.auroc.mean, Rau.auroc.mean), ...
        'an auROC PSTH (its baseline Mode "auroc") is spikePSTH''s PSTH with the auROC baseline, its calls too');
    fs4 = cfg.Figures(cfg.figureIndex("rp"));
    fs4.id = "stacked";
    fs4.panels(2).options.stack = "groups";
    fs4.panels(2).options.stackSpacing = 1.5;
    cfg = cfg.addFigure(fs4);
    Fst = rn.computeFigure(src, cfg.figureFor("stacked"), Observation=Tu(1, :));
    check(Fst.panels(2).layers(1).skip == "" && isequaln(Fst.panels(2).layers(1).R.rate, L2.R.rate) && height(Fst.groups) >= 2, ...
        sprintf('a stacked PSTH computes as an overlaid one (%d groups; stacking is the draw''s)', height(Fst.groups)));
    % first-spike latency: the figure's block, taken once per unit for the raster's marks and the PSTH's box plot (a PSTH
    % keeps the raster's rows for its box)
    ffs = cfg.Figures(cfg.figureIndex("rp"));
    ffs.id = "fsl";
    ffs.panels(1).options.firstSpike = struct('enabled', true);
    ffs.panels(2).options.latencyBox = struct('enabled', true);
    ffs.latency.minSec = 0.005;
    ffs.latency.maxSec = 0.3;
    cfg = cfg.addFigure(ffs);
    Ffs = rn.computeFigure(src, cfg.figureFor("fsl"), Observation=Tu(1, :));
    ffsS = cfg.Figures(cfg.figureIndex("fsl"));
    ffsS.id = "fslstack";
    ffsS.panels(2).options.stack = "groups";
    cfg = cfg.addFigure(ffsS);
    FfsS = rn.computeFigure(src, cfg.figureFor("fslstack"), Observation=Tu(1, :));
    Rfr = Ffs.panels(1).layers(1).R;
    Rfp = Ffs.panels(2).layers(1).R;
    Lfs = firstSpikeLatency(Rfr, MinSec=0.005, MaxSec=0.3);
    Lfs.why = "";
    stF = unitsOf(Tu.unitId(1));
    EF = Rfr.epochs;
    wantF = NaN(height(EF), 1);   % the oracle: from the spike train itself, s from each epoch's event on the spikes' clock
    for eF = 1:height(EF)
        dF = stF{1} - EF.t0Continuous(eF);
        dF = dF(dF >= 0.005 - 1e-9 & dF <= 0.3 + 1e-9);
        if ~isempty(dF); wantF(eF) = min(dF); end
    end
    check(Ffs.panels(1).layers(1).skip == "" && isequal(Rfp.raster, Rfr.raster) && ~isempty(Rfp.raster(1).times) ...
        && all(arrayfun(@(r) isempty(r.times), L2.R.raster)) && isequaln(Rfp.rate, L2.R.rate) && isequal(size(Lfs.lat), [height(EF) 1]) ...
        && isequal(isnan(Lfs.lat), isnan(wantF)) && max(abs(Lfs.lat - wantF), [], 'omitnan') < 1e-12 && nnz(isfinite(wantF)) >= 2 ...
        && isequal(Lfs.n, accumarray(EF.groupIndex(isfinite(wantF)), 1, [height(Ffs.groups) 1])) ...
        && isequaln(FfsS.panels(2).layers(1).R.raster, Rfp.raster) ...
        && isequaln(Rfr.latency, Lfs) && isequaln(Rfp.latency, Lfs) && isscalar(Ffs.latency.entries) ...
        && isequal(Ffs.latency.entries.panels, ["raster_1" "psth_1"]) && isequaln(Ffs.latency.entries.lat, Lfs.lat) ...
        && ~isfield(L2.R, 'latency') && ~isfield(Rfr, 'onset'), ...
        sprintf(['first-spike latency (the figure''s block, 5 to 300 ms): the PSTH keeps the raster''s rows for its box plot ' ...
        '(one without it, none), its rates unchanged; one latency per unit for both panels (R.latency, F.latency: one ' ...
        'entry), equal to firstSpikeLatency of the raster and to the first spike in the window from the unit''s own ' ...
        'train (%d of %d epochs); a figure without a panel that reads it takes none'], nnz(isfinite(wantF)), height(EF)));
    % computed once: an edit of the latency block takes the latencies again (kind "latency"), every panel's layers kept;
    % an edit of a look keeps the latencies too; an onset line takes the onset ("onset") alone
    sFs = cfg.figureFor("fsl");
    [~, K1] = figureCompute(src, sFs, Observation=Tu(1, :), Reuse=struct('kind', {}, 'dataset', {}, 'key', {}, ...
        'value', {}, 'bytes', {}, 'from', {}));
    sM = sFs;
    sM.latency.method = "surprise";
    [FM, K2] = figureCompute(src, sM, Observation=Tu(1, :), Reuse=K1);
    sLk = sFs;
    sLk.panels(1).options.firstSpike.marker = "square";
    [~, K3] = figureCompute(src, sLk, Observation=Tu(1, :), Reuse=K1);
    sOn = sFs;
    sOn.panels(1).options.onsetLine = "unit";
    [FOn, K4] = figureCompute(src, sOn, Observation=Tu(1, :), Reuse=K1);
    made = @(K, kind) nnz([K.kind] == kind & [K.from] == 0);
    LM = firstSpikeLatency(Rfr, MinSec=0.005, MaxSec=0.3, Method="surprise");
    OOn = responseOnset(Rfr, MinSec=0.005, MaxSec=0.3, BinSec=sOn.latency.cusumBinSec, Threshold=sOn.latency.cusumThreshold, ...
        Drift=sOn.latency.cusumDrift, SustainSec=sOn.latency.cusumSustainSec);
    check(made(K1, "latency") == 1 && made(K1, "panel") == 2 && made(K2, "latency") == 1 && made(K2, "panel") == 0 ...
        && made(K2, "skip") == 0 && made(K3, "latency") == 0 && made(K3, "panel") == 0 && made(K4, "onset") == 1 ...
        && made(K4, "latency") == 0 && made(K4, "panel") == 0 && isequaln(FM.panels(2).layers(1).R.latency.lat, LM.lat) ...
        && FM.panels(1).layers(1).R.latency.method == "surprise" && isequaln(FOn.panels(1).layers(1).R.onset.onset, OOn.onset) ...
        && ~isfield(FOn.panels(2).layers(1).R, 'onset'), ...
        sprintf(['the latencies are computed once per unit (1 for the raster and the PSTH) and kept: a method edit takes ' ...
        'them again and no panel (%d latency, %d panel made), a look edit nothing, an onset line the onset alone ' ...
        '(%d onset) for the panel that draws it'], made(K2, "latency"), made(K2, "panel"), made(K4, "onset")));
    capF = figureCaption(cfg.figureFor("fsl"), Tu);
    capS = figureCaption(cfg.figureFor("fslstack"), Tu);
    capM = figureCaption(sM, Tu);
    capO = figureCaption(sOn, Tu);
    check(contains(capF, "each epoch's first-spike latency (the first spike in [5 300] ms) marked on the raster") ...
        && contains(capF, "a box plot of the first-spike latencies per trial group over the PSTH") ...
        && contains(capS, "per trial group in each row of the PSTH") && ~contains(figureCaption(spec, Tu), "first spike") ...
        && contains(capM, "Poisson surprise of at least 3") && contains(capM, "Legendy & Salcman 1985") ...
        && contains(capO, "the unit's response onset (the CUSUM of the PSTH") && contains(capO, "drawn on the raster"), ...
        "figureCaption names the first-spike marks and the latency box plot with the figure's rule and window, and the onset: " + capF);
    fwp = cfg.Figures(cfg.figureIndex("wf"));
    fwp.id = "wfprobe";
    fwp.panels(1).options.layout = "probe";
    fxw = EphysAnalysisConfig.defaultLayer("waveforms");
    fxw.binding = "fixed"; fxw.units.ids = Tu.unitId(1:m3).';
    fwp.panels(1).layers = [fxw EphysAnalysisConfig.defaultLayer("waveforms")];
    cfg = cfg.addFigure(fwp);
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Fwp = rn.computeFigure(src, cfg.figureFor("wfprobe"), Observation=Tu(2, :));
    warning(wsn); warning(wsw);
    Lwp = Fwp.panels(1).layers;
    check(numel(Lwp) == 2 && Lwp(1).skip == "" && Lwp(1).R.kind == "waveforms" && Lwp(1).R.n == m3 && numel(Lwp(1).R.waveforms.mean) == m3 ...
        && Lwp(2).skip == "" && Lwp(2).R.kind == "ring" && Lwp(2).meta.unitId == Tu.unitId(2) && ~isfield(Lwp(2).R, 'waveforms'), ...
        'a waveforms panel in the probe layout: its first layer''s units with their waveforms, a following layer naming the unit to ring');

    % per-trial continuous traces: every epoch's, and at most maxTrials of them
    ftr = cfg.Figures(cfg.figureIndex("ct"));
    ftr.id = "trials";
    ftr.panels.options.trials = "faint";
    cfg = cfg.addFigure(ftr);
    str = cfg.figureFor("trials");
    Ttr = figureObservations(src, str);
    Ftr = rn.computeFigure(src, str, Observation=Ttr(1, :));
    Rtr = Ftr.panels.layers(1).R;
    nK = numel(Rtr.keptEpochs);
    gTr = Ftr.epochs.groupIndex(ismember(Ftr.epochs.epoch, Rtr.keptEpochs));
    m1 = mean(double(Rtr.data(:, 1, Rtr.trialGroup == 1)), 3);
    check(Ftr.panels.layers(1).skip == "" && isequal(size(Rtr.data, [1 2 3]), [numel(Rtr.t) 1 nK]) && isa(Rtr.data, 'single') ...
        && isequal(Rtr.trialEpochs, Rtr.keptEpochs(:)) && isequal(Rtr.trialGroup, gTr) ...
        && max(abs(m1 - Rtr.mean(:, 1, 1))) <= 1e-4 * max(abs(Rtr.mean(:, 1, 1))) + 1e-9, ...
        sprintf('continuous trials "faint": R.data holds every epoch''s trace [%d x 1 x %d], their epochs and groups; a group''s traces average to its mean', ...
        numel(Rtr.t), nK));
    ftr5 = ftr;
    ftr5.id = "trials5";
    ftr5.panels.options.trials = "only";
    ftr5.panels.options.maxTrials = 5;
    cfg = cfg.addFigure(ftr5);
    Ftr5 = rn.computeFigure(src, cfg.figureFor("trials5"), Observation=Ttr(1, :));
    R5 = Ftr5.panels.layers(1).R;
    pick = unique(round(linspace(1, nK, 5)));
    check(nK > 5 && size(R5.data, 3) == 5 && isequal(R5.trialEpochs, reshape(Rtr.keptEpochs(pick), [], 1)) ...
        && isequaln(R5.data, Rtr.data(:, :, pick)) && isequaln(R5.trialGroup, Rtr.trialGroup(pick)) && isequaln(R5.mean, Rtr.mean), ...
        'maxTrials 5: five epochs picked evenly over their order (the mean still over every epoch)');
    check(isempty(F3.panels(3).layers(1).R.data) && ~isfield(F3.panels(3).layers(1).R, 'trialEpochs'), 'trials "off" keeps no traces');
    E300 = Ftr.epochs(repmat((1:height(Ftr.epochs)).', 25, 1), :);   % 300 epochs: the fixture's, 25 times over
    E300.epoch = (1:height(E300)).';
    obsC = struct('kind', "channel", 'unitId', NaN, 'channel', Ttr.channel(1), 'column', Ttr.column(1));
    ctx300 = struct('checkpoint', @() [], 'check', [], 'observation', obsC, 'observe', str.observe, 'errorType', "sem", 'nBoot', 1000);
    lay300 = figurePanelLayers(str.panels(1));
    lay300 = figureSignalLayer(src, str.panels(1).layers(1), lay300(1), E300, Ftr.groups, ctx300, ...
        Window=[str.window.pre str.window.post], KeepEpochs=true, MaxTrials=str.panels(1).options.maxTrials);
    check(str.panels(1).options.maxTrials == 100 && lay300.skip == "" && size(lay300.R.data, 3) == 100 && numel(lay300.R.trialEpochs) == 100 ...
        && isa(lay300.R.data, 'single') && size(Rtr.data, 3) == nK, ...
        'maxTrials defaults to 100: a layer over 300 epochs keeps 100 traces (single); 12 epochs keep all 12');

    % a heat map of one unit's trials
    hmL = EphysAnalysisConfig.defaultLayer("heatmap");
    hmL.binding = "observation";
    fth = struct('panels', {{struct('id', "tm", 'type', "heatmap", 'layers', hmL, 'options', struct('rows', "trials", ...
        'measure', "count", 'bins', struct('BinSec', 0.02, 'SmoothSec', 0), 'rasterSort', "Depth", 'rasterSortOrder', "descending"))}});
    cfg = cfg.addFigure(fth, Id="trialmap");
    sth = cfg.figureFor("trialmap");
    Fth = rn.computeFigure(src, sth, Observation=Tu(1, :));
    Rth = Fth.panels.layers(1).R;
    nEh = height(Fth.epochs);
    withSpikes = unique(Rth.raster.epoch);
    e1 = withSpikes(1);
    byHand = histcounts(Rth.raster.times(Rth.raster.epoch == e1) + 1e-9, Rth.edges);
    okMean = true;
    for g = 1:height(Fth.groups)
        okMean = okMean && max(abs(mean(Rth.trialMatrix(Rth.trialGroup == g, :), 1).' - Rth.rate(:, 1, g)), [], 'omitnan') < 1e-12;
    end
    check(Fth.panels.layers(1).skip == "" && sth.observe.kind == "unit" && Fth.panels.layers(1).meta.unitId == Tu.unitId(1) ...
        && isequal(size(Rth.trialMatrix), [nEh numel(Rth.t)]) && isequal(Rth.trialMatrix(e1, :), byHand) && okMean, ...
        sprintf('a heat map of trials: [%d epochs x %d bins], epoch %d''s row the raster binned by hand; each group''s rows average to its PSTH', ...
        nEh, numel(Rth.t), e1));
    og = Rth.trialGroup(Rth.trialOrder);
    dep = Fth.epochs.Depth(Rth.trialOrder);
    okOrder = isequal(sort(Rth.trialOrder(:)), (1:nEh).') && issorted(og);
    for g = reshape(unique(og), 1, [])
        okOrder = okOrder && issorted(flipud(dep(og == g)));
    end
    check(okOrder && Rth.trialRowsName == "Epoch (by Depth), descending", ...
        'its rows go as a raster sorts them: by group, then Depth descending');
    check(~isfield(Rth, 'trains'), 'the trains the rows were binned from are not kept in the result');
    fth2 = cfg.Figures(cfg.figureIndex("trialmap"));
    fth2.id = "trialmap2";
    fth2.panels.layers.binding = "fixed";
    fth2.panels.layers.units.ids = Tu.unitId(1:2).';
    fth2.panels.layers.units.classes = string.empty(1, 0);
    cfg = cfg.addFigure(fth2);
    Fth2 = rn.computeFigure(src, cfg.figureFor("trialmap2"));
    check(Fth2.panels.layers(1).skip == "A heat map of trials draws one unit: this layer keeps 2" && isempty(Fth2.panels.layers(1).R), ...
        'a heat map of trials whose layer keeps two units is skipped, saying so');
    fth3 = cfg.Figures(cfg.figureIndex("trialmap"));
    fth3.id = "trialmap3";
    fth3.window = struct('mode', "fixed", 'pre', -0.2, 'post', 3, 'stop', struct('line', "Stim", 'edge', "offset"));
    fth3.panels.options.maskAfterStop = true;
    fth3.panels.options.rasterSort = "";
    fth3.panels.options.bins.BinSec = 0.037;   % an odd bin: the stops fall inside bins
    cfg = cfg.addFigure(fth3);
    Fth3 = rn.computeFigure(src, cfg.figureFor("trialmap3"), Observation=Tu(1, :));
    R3 = Fth3.panels.layers(1).R;
    stopIn = R3.epochStop(isfinite(R3.epochStop));
    inBin = any(abs(stopIn / 0.037 - round(stopIn / 0.037)) > 1e-6);   % a stop inside a bin: that bin is masked too
    okMask = Fth3.panels.layers(1).skip == "" && any(isnan(R3.trialMatrix(:)));
    for g = 1:height(Fth3.groups)
        gm = mean(R3.trialMatrix(R3.trialGroup == g, :), 1, 'omitnan').';
        okMask = okMask && isequal(isnan(gm), isnan(R3.rate(:, 1, g))) && max(abs(gm - R3.rate(:, 1, g)), [], 'omitnan') < 1e-12;
    end
    check(okMask && inBin, 'with maskAfterStop (the stop inside a bin) each group''s rows still average to its PSTH, masked bins alike');

    % a panel with a trial selection of its own: its own epochs and groups
    fos = cfg.Figures(cfg.figureIndex("rp"));
    fos.id = "ownsel";
    fos.panels(2).selection = struct('groupBy', string.empty(1, 0));
    cfg = cfg.addFigure(fos);
    Fos = rn.computeFigure(src, cfg.figureFor("ownsel"), Observation=Tu(1, :));
    check(~Fos.panels(1).ownSelection && Fos.panels(2).ownSelection && height(Fos.groups) > 1 && height(Fos.panels(2).groups) == 1 ...
        && istable(Fos.panels(2).epochs) && height(Fos.panels(2).epochs) == height(Fos.epochs) && size(Fos.panels(2).layers(1).R.rate, 3) == 1 ...
        && Fos.panels(2).sharesTime && isempty(Fos.panels(1).epochs), ...
        sprintf('a PSTH with a selection of its own (no groupBy): its own epochs and one group, the raster on the figure''s %d groups', ...
        height(Fos.groups)));

    % one figure per trial group
    fpg = cfg.Figures(cfg.figureIndex("rp"));
    fpg.id = "pergroup";
    fpg.observe.perGroup = true;
    cfg = cfg.addFigure(fpg);
    spg = cfg.figureFor("pergroup");
    Tpg = figureObservations(src, spg);
    gOn = find(F1.groups.n > 0);
    nGg = numel(gOn);
    check(nGg >= 2 && height(Tpg) == nU * nGg && isequal(Tpg.unitId, repelem(Tu.unitId, nGg)) && isequal(Tpg.group(1:nGg), gOn) ...
        && isequal(Tpg.groupLabel(1:nGg), string(F1.groups.label(gOn))) && all(endsWith(Tpg.label, " · " + Tpg.groupLabel)) ...
        && all(isnan(Tu.group)) && all(Tu.groupLabel == ""), ...
        sprintf('perGroup: one observation per unit and trial group (%d units x %d groups), the label ending in its group', nU, nGg));
    Fpg = rn.computeFigure(src, spg, Observation=Tpg(2, :));
    g2 = Tpg.group(2);
    check(height(Fpg.groups) == 1 && string(Fpg.groups.label) == Tpg.groupLabel(2) && Fpg.groups.n == F1.groups.n(g2) ...
        && height(Fpg.epochs) == F1.groups.n(g2) && all(Fpg.epochs.groupIndex == 1) && all(string(Fpg.epochs.group) == Tpg.groupLabel(2)) ...
        && isequaln(Fpg.panels(2).layers(1).R.rate, F1.panels(2).layers(1).R.rate(:, :, g2)) && Fpg.observation.groupLabel == Tpg.groupLabel(2), ...
        'a per-group figure keeps that group''s epochs only (one group, n recounted): its PSTH is the unit''s PSTH of the group');
    fpo = fpg;
    fpo.id = "pergroupown";
    fpo.panels(2).selection = struct('groupBy', string.empty(1, 0));
    cfg = cfg.addFigure(fpo);
    Fpo = rn.computeFigure(src, cfg.figureFor("pergroupown"), Observation=Tpg(2, :));
    check(height(Fpo.epochs) == F1.groups.n(g2) && height(Fpo.panels(2).epochs) == height(F1.epochs), ...
        'a panel with a selection of its own is not cut to the observation''s group');
    Fgone = rn.computeFigure(src, spg, Observation=struct('kind', "unit", 'unitId', Tu.unitId(1), 'channel', Tu.channel(1), ...
        'group', 99, 'groupLabel', "nope"));
    hgone = renderFigure(Fgone, Fgone.spec, figure('Visible', 'off'));
    goneNotes = signText(hgone.layout);
    close(ancestor(hgone.layout, 'figure'));
    check(contains(Fgone.skip, "nope") && all([Fgone.panels.skip] == Fgone.skip) && height(Fgone.epochs) == 0 && contains(goneNotes, "nope"), ...
        'an observation of a trial group with no epoch here is no error: F.skip and its panels say why, and it draws with notes');
    fpb = fpg;
    fpb.id = "pergroupbase";
    fpb.panels(2).options.baseline = struct('Mode', "subtract", 'Window', [-6 -5.9]);   % far back: early epochs lose their baseline
    cfg = cfg.addFigure(fpb);
    spb = cfg.figureFor("pergroupbase");
    Tpb = figureObservations(src, spb);
    try
        [~, Gb] = epochTable(src, spb.ref, Window=spb.window, Selection=spb.selection, Baseline=[-6 -5.9]);
        wantG = string(Gb.label(Gb.n > 0));
    catch
        wantG = strings(0, 1);
    end
    okB = isequal(unique(Tpb.groupLabel, 'stable'), wantG);
    if height(Tpb) > 0
        for i = find(Tpb.unitId == Tpb.unitId(1)).'   % the first unit's groups
            okB = okB && rn.computeFigure(src, spb, Observation=Tpb(i, :)).skip == "";
        end
    end
    check(okB, sprintf('perGroup lists the groups with epochs after the panels'' baseline hull, as compute reads them (%d of %d groups)', ...
        numel(wantG), height(F1.groups)));
    u1 = figureOutputName("{Unit}", "DS", spg, Tu(1, :), 1, 1);
    gs = regexprep(Tpg.groupLabel(2), '[^\w\-\.]', '_');
    nm1 = figureOutputName("{Name}_{Plot}", "DS", spg, Tpg(2, :), 2, height(Tpg));
    nm2 = figureOutputName("{Name}_{Plot}_{Group}", "DS", spg, Tpg(2, :), 2, height(Tpg));
    nm3 = figureOutputName("{Name}_{Plot}_{Index}", "DS", spg, Tpg(2, :), 2, height(Tpg));
    check(nm1 == "DS_pergroup_" + u1 + "_" + gs && nm2 == "DS_pergroup_" + gs + "_" + u1 && nm3 == "DS_pergroup_2" ...
        && contains(figureCaption(spg, Tpg), "one figure per trial group") && ~contains(figureCaption(spec, Tu), "per trial group"), ...
        sprintf('figureOutputName: {Group} = the group ("%s"; "_<Group>" appended without {Group} or {Index}); figureCaption says per trial group', nm1));

    % one observation computes its own unit, not every unit with one picked after (spikePSTH's bootstrap bands
    % are batched over the units, so a timing comparison no longer tells the two apart)
    Fone = rn.computeFigure(src, cfg.figureFor("rp"), Observation=Tu(1, :));
    nPsth = 0; okOne = true;
    for k = 1:numel(Fone.panels)
        for j = 1:numel(Fone.panels(k).layers)
            Rk = Fone.panels(k).layers(j).R;
            if isstruct(Rk) && isfield(Rk, 'rate') && isfield(Rk, 'raster')
                nPsth = nPsth + 1;
                okOne = okOne && size(Rk.rate, 2) == 1 && numel(Rk.raster) == 1;
            end
        end
    end
    check(nU >= 2 && nPsth >= 1 && okOne, sprintf(['one observation of the raster + PSTH figure computes its own unit only ' ...
        '(%d PSTH layer(s); the dataset has %d units)'], nPsth, nU));

    % trial panels (trialDist): trialMeasure on the fixture against eventLatency, a hand count and the trial column;
    % the categories are selectTrials' groups; the test is ranksum; a missing line and no trials are skip reasons
    tmSel = trialSelection(groupBy="TrialType");
    tmM = EphysAnalysisConfig.defaults("TrialMeasure");
    tmM.from = eventRef(line="Stim");
    tmM.to = eventRef(line="Platform", edge="offset");
    tmD = layerOf("trialDist"); tmD.measure = tmM;
    tmC = tmD; tmC.measure.kind = "count"; tmC.measure.to = eventRef(line="Trough");
    tmP = tmD; tmP.measure.kind = "param"; tmP.measure.param = "RespLatency";
    cfg = cfg.addFigure(struct('panels', {{struct('id', "td", 'type', "trialDist", 'selection', tmSel, ...
        'options', struct('categories', "groups", 'series', "layer"), 'layers', [tmD tmC tmP])}}), Id="tmeas");
    tmSpec = cfg.figureFor("tmeas");
    tmF = rn.computeFigure(src, tmSpec);
    tmL = tmF.panels(1).layers;
    [tmMask, tmG, tmGi] = selectTrials(src, tmSel);
    tmE = epochTable(src, eventRef(line="Stim"), Window=wD, Selection=tmSel);
    tmLat = eventLatency(src, tmE, eventRef(line="Platform", edge="offset"));
    tmR = tmL(1).R;
    [tmHas, tmAt] = ismember(tmE.trial, tmR.values.trial);
    check(all([tmL.skip] == "") && tmR.kind == "trialDist" && all(tmHas | isnan(tmLat)) ...
        && max(abs(tmR.values.value(tmAt(tmHas)) - 1000 * tmLat(tmHas))) < 1e-6 && tmR.unit == "ms" ...
        && all(ismember(tmR.values.trial, find(tmMask))), ...
        sprintf('trialDist delay: Stim onset to Platform offset is eventLatency of the same trial, in ms (%d trials)', height(tmR.values)));
    tmOn = resolveEvents(src, eventRef(line="Stim"), tmMask);
    tmTr = sort(src.events.Trough(:, 1));
    tmRows = find(tmMask);
    tmWant = zeros(numel(tmRows), 1);
    for tmI = 1:numel(tmRows)
        tmK = tmRows(tmI);
        tmA = tmOn(tmOn >= src.trials.TrialOnset(tmK) & tmOn <= src.trials.TrialOffset(tmK));
        tmWant(tmI) = nnz(tmTr >= tmA(1) & tmTr <= src.trials.TrialOffset(tmK) + 1 / src.fs);
    end
    tmRc = tmL(2).R;
    check(isequal(tmRc.values.trial, tmRows) && isequal(tmRc.values.value, tmWant) && tmRc.unit == "", ...
        sprintf('trialDist count: the Trough onsets from each Stim onset to the trial''s end, by hand (%d in all)', sum(tmWant)));
    tmRL = src.trials.RespLatency(tmRows);
    tmRp = tmL(3).R;
    check(isequal(tmRp.values.value, tmRL(isfinite(tmRL))) && tmRp.drops.nNoValue == nnz(~isfinite(tmRL)) && tmRp.label == "RespLatency", ...
        'trialDist param: RespLatency of the kept trials, the misses (NaN) left out and counted');
    tmV = tmR.values.value;
    tmTT = tmR.values.TrialType;
    tmP0 = NaN;
    if nnz(tmTT == 0) >= 2 && nnz(tmTT == 1) >= 2; tmP0 = ranksum(tmV(tmTT == 0), tmV(tmTT == 1)); end
    check(isequal(tmR.categories.label, tmG.label) && isequal(tmR.values.category, tmGi(tmR.values.trial)) ...
        && height(tmR.series) == 3 && isequaln(tmL(2).R.stats, tmR.stats) && tmR.stats.test(1).across == "categories" ...
        && (isequaln(tmR.stats.test(1).p, tmP0) || abs(tmR.stats.test(1).p - tmP0) < 1e-12), ...
        sprintf('trialDist: categories = the trial groups (%s), one series per layer, the same statistics in each; the first series'' test is ranksum (p = %.3g)', ...
        strjoin(tmG.label, ", "), tmR.stats.test(1).p));
    tmS2 = tmSpec;
    tmS2.panels(1).layers(1).measure.to = eventRef(line="Foo");
    [~, tmLR] = figureSkipReason(src, tmS2);
    tmN = src; tmN.hasTrials = false;
    [~, tmLRn] = figureSkipReason(tmN, tmSpec);
    check(tmLR([tmLR.layer] == 1).reason == "no line Foo" && tmLR([tmLR.layer] == 2).reason == "" ...
        && tmLRn([tmLRn.layer] == 0).reason == "no paired trials", ...
        'figureSkipReason: a trial measure''s missing line is "no line Foo" for its layer; without paired trials the panel says "no paired trials"');
end

%% ============================================================================ render
if S.sec("8", "render: renderFigure, its layout, the draw functions")
    % figureArea and figurePlace: the layout's arithmetic (pure)
    Am = figureArea([600 400], Top=30, Margin=6, Scale=2);
    An = figureArea([600 400]);
    check(isequal(Am.page, [12 12 576 376]) && isequal(Am.title, [12 358 576 30]) && isequal(Am.area, [12 12 576 346]) ...
        && isequal(An.page, [6 6 588 388]) && isequal(An.area, An.page) && isempty(An.title), ...
        'figureArea: the page inside the margin (6 px times the scale), the title band at its top, the area under it; no title, no band');
    A0 = figureArea([400 300], Margin=0);
    L1 = figurePlace(A0, placeCell([0 0 1 1], [30 20 0 0]), Padding=6);
    check(isequal(L1.panels(1).box, [36 26 364 274]) && isequal(L1.panels(1).nudged, [36 26 0 0]) && isequal(L1.panels(1).outer, [0 0 400 300]) ...
        && ~L1.panels(1).clipped && isequal(L1.page, A0.page) && isequal(L1.area, A0.area), ...
        'figurePlace: at the page''s edge a side with labels moves in by its inset and the padding (36, 26 px), a side without stays at the rect');
    cSep = [placeCell([0 0.55 1 0.45], [30 20 0 0]) placeCell([0 0 1 0.5], [40 20 0 10])];
    Lg = figurePlace(A0, cSep, Padding=6);
    gapG = Lg.panels(1).box(2) - sum(Lg.panels(2).box([2 4]));
    check(abs(gapG - 36) < 1e-9 && abs(Lg.panels(1).nudged(2) - 21 * 23 / 36) < 1e-9 && abs(Lg.panels(2).nudged(4) - 21 * 13 / 36) < 1e-9 ...
        && Lg.panels(1).box(1) == 46 && Lg.panels(2).box(1) == 46 && ~Lg.neighbors.below(1, 2), ...
        sprintf(['figurePlace: two panels 15 px apart get the room their facing labels need (20 + 10 + 6 px: %.1f between the plot ' ...
        'areas), the 21 px split 23 : 13 by their insets and half the padding each; their left edges in line at the larger (46 px)'], gapG));
    cFl = [placeCell([0 0.5 1 0.5], [30 20 0 0]) placeCell([0 0 1 0.5], [40 20 0 10])];
    Lf = figurePlace(A0, cFl, Padding=6);
    Ls = figurePlace(A0, [placeCell([0 0.501 1 0.499], [0 20 0 0]) placeCell([0 0 1 0.5], [0 20 0 10])], Padding=6);
    check(Lf.panels(1).box(2) == 150 && sum(Lf.panels(2).box([2 4])) == 150 && Lf.panels(1).nudged(2) == 0 && Lf.panels(2).nudged(4) == 0 ...
        && Lf.neighbors.below(1, 2) && Lf.neighbors.above(2, 1) && abs(Ls.panels(1).box(2) - 150.15) < 1e-9 ...
        && abs(sum(Ls.panels(2).box([2 4])) - 150.15) < 1e-9 && abs(Ls.panels(1).outer(2) - 150.15) < 1e-9, ...
        ['figurePlace: panels put flush stay flush, whatever labels face each other (nothing moves at 150 px); edges within Tol ' ...
        '(0.3 px apart) are snapped to their mean and held flush']);
    La = figurePlace(A0, [placeCell([0 0.5 0.5 0.5], [30 0 0 0]) placeCell([0 0 0.5 0.4], [50 20 0 0]) placeCell([0.6 0 0.4 1], [20 20 0 0])], ...
        Padding=6);
    near = @(a, b) isequal(size(a), size(b)) && max(abs(double(a(:)) - double(b(:)))) < 1e-9;
    check(La.panels(1).box(1) == 56 && La.panels(2).box(1) == 56 && near(La.panels(3).box(1), 240) && La.panels(3).box(2) == 26 ...
        && La.panels(2).box(2) == 26, ...
        ['figurePlace: left edges in line take the largest inset of them (50 + 6 px for both), bottoms in line too; a panel 40 px ' ...
        'clear of its neighbors'' unlabeled sides stays at its rect on that side']);
    Lo = figurePlace(A0, cSep, Padding=6, Mode="outer");
    Lof = figurePlace(A0, cFl, Padding=6, Mode="outer");
    check(near(Lo.panels(1).box, [46 191 354 109]) && near(Lo.panels(2).box, [46 26 354 108]) ...
        && Lof.panels(1).box(2) == 150 && sum(Lof.panels(2).box([2 4])) == 150, ...
        ['figurePlace "outer": the rect less inset and padding on each side with labels (left edges in line: the larger), the ' ...
        'unlabeled sides at the rect; a flush pair stays flush']);
    Lv = figurePlace(A0, [placeCell([0 0 0.6 0.6], [10 10 10 10]) placeCell([0.4 0.4 0.6 0.6], [10 10 10 10])], Padding=6);
    check(isequal(Lv.panels(1).nudged, [16 16 0 0]) && isequal(Lv.panels(2).nudged, [0 0 16 16]), ...
        'figurePlace: two overlapping rects are left alone (only the page''s edges move them in)');
    Lm = figurePlace(figureArea([100 100], Margin=0), placeCell([0 0 1 1], [60 0 50 0]), MinSize=12);
    check(Lm.panels(1).clipped && abs(Lm.panels(1).box(3) - 12) < 1e-9 && abs(Lm.panels(1).nudged(1) - 48) < 1e-9 ...
        && abs(Lm.panels(1).nudged(3) - 40) < 1e-9, ...
        'figurePlace: labels wider than the panel leave its plot area MinSize (12 px) wide, the moves cut back in proportion, clipped');
    Ab = figureArea([400 400], Top=20, Margin=0);
    cb = placeCell([0 0 1 1], [0 0 0 0]);
    cb.band = "below"; cb.need = 50; cb.shares = [2 1];
    Lb = figurePlace(Ab, cb);
    Xb = Lb.panels(1).axes;
    check(isequal(Lb.panels(1).band, [0 0 400 50]) && isequal(Lb.panels(1).box, [0 50 400 330]) && isequal(Lb.panels(1).outer, [0 0 400 400]) ...
        && abs(Xb(1, 4) - 220) < 1e-9 && abs(Xb(2, 4) - 110) < 1e-9 && abs(Xb(1, 2) - Xb(2, 2) - Xb(2, 4)) < 1e-9 && isequal(Lb.title, [0 380 400 20]), ...
        'figurePlace: a panel over the whole page kept under the title band; a note band below; a phase strip a third under its axes');
    cO = [cSep placeCell([0.6 0.6 0.4 0.4], [12 8 4 6]) placeCell([0 0.5 0.3 0.05], [5 5 5 5])];
    Lp1 = figurePlace(A0, cO, Padding=6);
    Lp2 = figurePlace(A0, cO([3 1 4 2]), Padding=6);
    B1 = vertcat(Lp1.panels.box);
    B2 = vertcat(Lp2.panels.box);
    check(max(abs(B1([3 1 4 2], :) - B2), [], 'all') < 1e-9, 'figurePlace does not depend on the order of the panels');
    cLg = [placeCell([0 0 0.75 1], [30 20 10 0]) placeCell([0.75 0 0.25 1], [5 5 5 5])];
    cLg(2).fixed = true;
    Ll = figurePlace(A0, cLg, Padding=6);
    check(isequal(Ll.panels(2).nudged, [0 0 0 0]) && near(Ll.panels(2).box, [300 0 100 300]) && abs(Ll.panels(1).nudged(3) - 16) < 1e-9, ...
        ['figurePlace: a legend panel (fixed) has no labels and is never moved for any; a panel flush with it keeps its own ' ...
        'labels clear of it (10 + 6 px)']);

    % the registry
    reg = figurePanelRegistry();
    okReg = all(arrayfun(@(t) isfield(reg, t) && isa(reg.(t).compute, 'function_handle') && isa(reg.(t).draw, 'function_handle'), T.Type));
    check(okReg && isequal(sort(string(fieldnames(reg))), sort(T.Type)) && isfield(reg, 'legend'), ...
        'figurePanelRegistry: a compute and a draw function for every panel type, the legend panel''s too');

    % two more figures: a heat map, and a PSTH with latency marks
    cfg = cfg.addFigure("heatmap", Id="hm");
    Fh = rn.computeFigure(src, cfg.figureFor("hm"));
    evOff = ev;
    evOff.event.edge = "offset";
    fm = cfg.Figures(cfg.figureIndex("rp"));
    fm.id = "marks";
    fm.panels(2).layers = [fm.panels(2).layers evOff];
    cfg = cfg.addFigure(fm);
    Fm = rn.computeFigure(src, cfg.figureFor("marks"), Observation=Tu(1, :));

    % three trial panels on section 7's delay layer (tmD: Stim onset to Platform offset): a swarm by Depth (each value a
    % category) with every pair bracketed, an ECDF, a scatter with marginal histograms and a linear fit
    cfg = cfg.addFigure(struct('panels', {{struct('id', "tsw", 'type', "trialDist", 'selection', tmSel, 'options', ...
        struct('categories', "param", 'categoryParam', "Depth", 'categoryBins', [], 'series', "layer", 'display', "swarm", ...
        'testShow', "brackets", 'bracketPairs', "all"), 'layers', tmD)}}), Id="tswarm");
    cfg = cfg.addFigure(struct('panels', {{struct('id', "tec", 'type', "trialHist", 'options', struct('display', "ecdf"), ...
        'layers', tmD)}}), Id="tecdf");
    cfg = cfg.addFigure(struct('panels', {{struct('id', "tsc", 'type', "trialScatter", 'title', "Delay by onset", 'options', ...
        struct('fit', "linear", 'fitBand', true, 'corr', "pearson", 'marginals', true), 'layers', tmD)}}), Id="tscatter");
    Ftsw = rn.computeFigure(src, cfg.figureFor("tswarm"));
    Ftec = rn.computeFigure(src, cfg.figureFor("tecdf"));
    Ftsc = rn.computeFigure(src, cfg.figureFor("tscatter"));

    % every panel type into every kind of target
    drawTargets();
    rcases = {
        "raster + PSTH",                    F1
        "raster / PSTH / continuous stack", F3
        "events as marks and a train",      Fe
        "events as spans",                  Fsp
        "event traces",                     Ftrace
        "PSTH with latency marks",          Fm
        "a layer's mean of three units",    Fa
        "a panel's own window",             Fo
        "a channel observation",            Fc
        "heat map",                         Fh
        "a panel of one skipped layer",     Fn
        "probe map",                        Fp
        "unit correlation",                 Fcm
        "unit waveforms",                   Fw
        "firing rate",                      Frt
        "a rate of a unit and a 3-unit mean (box)", Frt3
        "tuning curve",                     Ftc
        "tuning curves per series, inset",  Ftc2
        "an auROC PSTH",                    Fau
        "a stacked PSTH",                   Fst
        "first-spike marks, a latency box plot", Ffs
        "a stacked PSTH's latency boxes",   FfsS
        "unit waveforms on the probe",      Fwp
        "continuous trials, faint",         Ftr
        "continuous trials only, 5 of them", Ftr5
        "a heat map of trials",             Fth
        "a PSTH with its own selection",    Fos
        "one trial group's figure",         Fpg
        "a trial swarm with brackets",      Ftsw
        "a trial ECDF",                     Ftec
        "a trial scatter: marginals, a linear fit", Ftsc};
    for k = 1:size(rcases, 1)
        Fk = rcases{k, 2};
        ids = [Fk.panels.id];
        okAll = true;
        msgs = "";
        for mode = ["axes" "uiaxes" "figure" "panel" "grid"]
            try
                switch mode
                    case "axes",   clf(fig); tg = axes(fig); %#ok<LAXES>
                    case "uiaxes", delete(ufig.Children); tg = uiaxes(ufig);
                    case "figure", tg = fig;
                    case "panel",  delete(ufig.Children); tg = uipanel(ufig);
                    case "grid",   delete(ufig.Children); tg = uigridlayout(ufig, [1 1]);
                end
                h = renderFigure(Fk, Fk.spec, tg);
                drawnow;
                ok = ~isempty(h.axes) && all(isgraphics(h.axes)) && ~isempty(h.axes(1).Children) && h.title ~= "" ...
                    && isequal([h.panels.id], ids);
                if ismember(mode, ["axes" "uiaxes"])
                    ok = ok && isempty(h.layout) && isscalar(h.axes) && h.axes == tg;
                    C = PlotAesthetics.components(tg);
                else
                    ok = ok && ~isempty(h.layout) && numel(h.axes) == numel(ids) && figTitle(h) == h.title;
                    C = PlotAesthetics.components(h.layout);
                    named = all(ismember(ids, C.TileName(C.Tile > 0)));
                    if ~named; msgs = msgs + mode + ": tiles " + strjoin(unique(C.TileName(C.Tile > 0)), ", ") + "  "; end
                    ok = ok && named;
                end
                bad = C.Role == "" | ~ismember(C.Role, roles);
                if any(bad); msgs = msgs + mode + ": untagged " + strjoin(C.Type(bad) + " " + C.Role(bad), ", ") + "  "; end
                ok = ok && ~any(bad);
                tbOn = ~arrayfun(@(a) a.Toolbar.Visible == "off", findall(tg, 'Type', 'axes'));
                if any(tbOn); msgs = msgs + mode + ": " + nnz(tbOn) + " axes show the axes toolbar  "; end
                ok = ok && ~any(tbOn);
            catch ME
                ok = false;
                msgs = msgs + mode + ": " + ME.message + "  ";
            end
            okAll = okAll && ok;
        end
        msg = rcases{k, 1} + " draws into an axes, a uiaxes, a figure, a uipanel and a grid layout, every component tagged, the tiles named by panel, no axes toolbar";
        if msgs ~= ""; msg = msg + " (" + msgs + ")"; end
        check(okAll, msg);
    end

    % the trial panels (drawTrialDistPanel, drawTrialHistPanel, drawTrialScatterPanel): the scatter's marginal strips
    % laid out in its box, the brackets, the corner's test, a log axis, the displays, the data table and its menu items
    Lmg = figurePlace(A0, setfield(placeCell([0 0 1 1], [0 0 0 0]), 'layout', ...
        struct('kind', "marginals", 'size', 0.25, 'xStrip', "top", 'yStrip', "right"))); %#ok<SFLD>
    Lmm = figurePlace(A0, setfield(placeCell([0 0 1 1], [0 0 0 0]), 'layout', ...
        struct('kind', "marginals", 'size', 0.25, 'xStrip', "bottom", 'yStrip', "left"))); %#ok<SFLD>
    check(near(Lmg.panels(1).axes, [0 0 300 225; 0 225 300 75; 300 0 100 225]) ...
        && near(Lmm.panels(1).axes, [100 75 300 225; 100 0 300 75; 0 75 100 225]), ...
        ['figurePlace: a scatter''s marginals split its box, the plot (1 - f) of it each way, the x strip f high over it ' ...
        '(under it when its x axis is on top), the y strip f wide right of it (left when its y axis is on the right), flush']);
    drawTargets();
    fMg = Ftsc.spec.panels(1).options.marginalSize;
    clf(fig);
    hMg = renderFigure(Ftsc, Ftsc.spec, fig);
    drawnow;
    [okMg, whyMg] = marginalsPlaced(hMg, fig, fMg);
    SMg = getappdata(fig, 'FigureLayout');
    aMg = hMg.panels(1).axes;
    xMg = hMg.panels(1).extraAxes;
    okMt = okMg && isstruct(SMg.panels(1).layout) && SMg.panels(1).layout.kind == "marginals" ...
        && strjoin(string(xMg(1).Title.String), "") == "Delay by onset" && strjoin(string(aMg.Title.String), "") == "" ...
        && isempty(xMg(1).XTickLabel) && isempty(xMg(2).YTickLabel) && ~isempty(aMg.XTickLabel) && ~isempty(aMg.YTickLabel) ...
        && all(arrayfun(@(a) string(a.Tag) == "axes" && string(getappdata(a, 'PlotTile')) == "tsc", xMg));
    aMg.XLim = aMg.XLim + [0 1];   % a zoom of the plot: the x strip follows
    okLink = isequal(xMg(1).XLim, aMg.XLim);
    check(okMt && okLink, sprintf(['a trial scatter''s marginals: three axes inside its box, the strips flush with the plot, %g of the ' ...
        'box each, their limits linked to the plot''s, no tick labels, tagged as the panel''s tiles, the title over the x strip (%s)'], ...
        fMg, whyMg));
    fig.Position(3:4) = [600 640];
    figureLayout(fig);   % (an invisible figure runs no SizeChangedFcn)
    [okRs, whyRs] = marginalsPlaced(hMg, fig, fMg);
    fig.Position(3:4) = [700 800];
    hMs = renderFigure(Ftsc, Ftsc.spec, fig, Scale=0.5);
    [okSc, whySc] = marginalsPlaced(hMs, fig, fMg);
    check(okRs && okSc, sprintf('the marginals stay in place laid out again at a new size (%s) and drawn at Scale 0.5 (%s)', whyRs, whySc));
    delete(ufig.Children);
    pMg = uipanel(ufig, 'Units', 'pixels', 'Position', [1 1 690 790], 'BorderType', 'none');
    renderFigure(Ftsc, Ftsc.spec, pMg, Reuse=true);
    DMg = getappdata(pMg, 'FigureDrawing');
    sMg = Ftsc.spec;
    sMg.panels(1).rect = [0.1 0.1 0.6 0.6];
    [hMr, howMr] = renderFigure(Ftsc, sMg, pMg, Reuse=true);
    [okMr, whyMr] = marginalsPlaced(hMr, pMg, fMg);
    sMg.panels(1).xSide = "top";
    sMg.panels(1).ySide = "right";
    hMf = renderFigure(Ftsc, sMg, pMg, Reuse=true);
    [okMf, whyMf] = marginalsPlaced(hMf, pMg, fMg);
    xF = hMf.panels(1).extraAxes;
    aF = figureBox(hMf.panels(1).axes, ufig);
    check(howMr == "inplace" && isequal(hMr.panels(1).extraAxes, DMg.extra{1}) && okMr && okMf ...
        && figureBox(xF(1), ufig) * [0; 1; 0; 1] <= aF(2) + 0.5 && figureBox(xF(2), ufig) * [1; 0; 1; 0] <= aF(1) + 0.5 ...
        && strcmp(hMf.panels(1).axes.XAxisLocation, 'top') && all(strcmp({xF.YAxisLocation}, 'right')), ...
        sprintf(['Reuse: a new rect lays the plot and its strips out again in place (%s); its axes on top and right put the ' ...
        'x strip under the plot and the y strip left of it (%s)'], whyMr, whyMf));
    delete(pMg);

    sBr = Ftsw.spec;
    axOf = @(h) h.panels(1).axes;
    RBr = Ftsw.panels(1).layers(1).R;
    Pbr = RBr.stats.pairs;
    nSig = nnz(Pbr.sig & isfinite(Pbr.pAdj));
    nAll = nnz(isfinite(Pbr.p));
    nTst = nnz(arrayfun(@(t) t.name ~= "none" && isfinite(t.p), RBr.stats.test));
    sBr.panels(1).options.bracketPairs = "significant";
    clf(fig);
    nB1 = numel(findall(axOf(renderFigure(Ftsw, sBr, fig)), 'Tag', 'sigBracket'));
    sBr.panels(1).options.bracketPairs = "all";
    hBr = renderFigure(Ftsw, sBr, fig);
    bBr = findall(axOf(hBr), 'Tag', 'sigBracket');
    tBr = findall(axOf(hBr), 'Tag', 'sigText');
    yv = RBr.values.value;
    lvOk = true;   % brackets on one level do not overlap
    for i = 1:numel(bBr)
        for j = i + 1:numel(bBr)
            if abs(max(bBr(i).YData) - max(bBr(j).YData)) < 1e-9 * max(abs(yv))
                lvOk = lvOk && (max(bBr(i).XData) <= min(bBr(j).XData) || max(bBr(j).XData) <= min(bBr(i).XData));
            end
        end
    end
    yTopBr = max([bBr.YData]);
    check(nB1 == nSig && numel(bBr) == nAll && numel(tBr) == nAll && nAll >= 1 && lvOk && min([bBr.YData]) > max(yv) ...
        && ylim(axOf(hBr)) * [0; 1] >= yTopBr && all(arrayfun(@(b) isappdata(b, 'SigPair'), bBr)), ...
        sprintf(['a trial distribution''s brackets: %d for the significant pairs (%d), %d for all (%d), each with its stars, ' ...
        'over the data, none overlapping another on its level, the y axis grown to hold them'], nB1, nSig, numel(bBr), nAll));
    nStat = zeros(1, 3);
    nBrk = zeros(1, 3);
    shows = ["brackets" "text" "off"];
    for i = 1:3
        sBr.panels(1).options.testShow = shows(i);
        hS = renderFigure(Ftsw, sBr, fig);
        nStat(i) = numel(findall(axOf(hS), 'Tag', 'statText'));
        nBrk(i) = numel(findall(axOf(hS), 'Tag', 'sigBracket'));
    end
    check(nTst >= 1 && isequal(nStat, [1 1 0]) && isequal(nBrk, [nAll 0 0]), ...
        sprintf('testShow: "brackets" the brackets and the omnibus p in the corner, "text" the p alone, "off" neither (%s; %s)', ...
        mat2str(nStat), mat2str(nBrk)));
    sLg = Ftsw.spec;
    sLg.panels(1).options.yScale = "log";
    lastwarn('');
    hLg = renderFigure(Ftsw, sLg, fig);
    [~, wLg] = lastwarn;
    bLg = findall(axOf(hLg), 'Tag', 'sigBracket');
    pLg = findall(axOf(hLg), 'Tag', 'distPoints');
    check(strcmp(axOf(hLg).YScale, 'log') && string(wLg) == "" && sum(arrayfun(@(o) numel(o.YData), pLg)) == nnz(yv > 0) ...
        && ~isempty(bLg) && min([bLg.YData]) > max(yv), ...
        'yScale "log": a log y axis, every value over 0 drawn, the brackets stepped over the data, no warning');
    want = struct('swarm', "distPoints", 'box', "distBox", 'violin', "distViolin", 'points', "distPoints", 'line', "distLine");
    okD = exist('violinplot', 'file') == 2;   % (R2024b and later; R2025a has it)
    whyD = strings(1, 0);
    for d = string(fieldnames(want)).'
        sD = Ftsw.spec;
        sD.panels(1).options.display = d;
        lastwarn('');
        hD = renderFigure(Ftsw, sD, fig);
        [~, wD2] = lastwarn;
        hasRole = ~isempty(findall(axOf(hD), 'Tag', want.(d)));
        summ = ~isempty(findall(axOf(hD), 'Tag', 'distSummary'));
        ok = hasRole && string(wD2) == "" && summ == ismember(d, ["swarm" "points" "violin"]);
        if ~ok; whyD(end+1) = d; end %#ok<AGROW>
        okD = okD && ok;
    end
    pts = findall(axOf(renderFigure(Ftsw, Ftsw.spec, fig)), 'Tag', 'distPoints');
    TR = cell2mat(arrayfun(@(o) reshape(double(o.YData), [], 1), pts, 'UniformOutput', false));
    okRows = ~isempty(pts) && all(arrayfun(@(o) isappdata(o, 'TrialRows') && size(getappdata(o, 'TrialRows'), 1) == numel(o.YData), pts));
    if okRows
        rr = cell2mat(arrayfun(@(o) getappdata(o, 'TrialRows'), pts, 'UniformOutput', false));
        okRows = isequal(sort(rr(:, 2)), (1:height(RBr.values)).') && max(abs(sort(RBr.values.value(rr(:, 2))) - sort(TR(:)))) < 1e-9;
    end
    check(okD && okRows, "a trial distribution draws as a swarm, boxes, violins, points or a line, each its own role, the summary " + ...
        "marks over the swarm, points and violins; every point carries its row of R.values (TrialRows)" + ...
        strjoin(" (failed: " + whyD + ")", ""));

    TV = TrialDataExport.valuesTable(Ftsw);
    lead = ["figure" "panel" "layer" "measure" "dataset" "session" "sessionKey" "trial" "group" "groupLabel" "category" ...
        "categoryLabel" "series" "seriesLabel" "value" "x" "tA" "tB"];
    vnT = string(TV.Properties.VariableNames);
    RV = RBr.values;
    okTV = numel(vnT) > 18 && isequal(vnT(1:18), lead) && height(TV) == height(RV) && isequal(TV.value, RV.value) ...
        && isequal(TV.trial, RV.trial) && all(TV.figure == "tswarm") && all(TV.panel == "tsw") && all(TV.dataset == string(src.name)) ...
        && ismember("Depth", vnT) && isequal(TV.categoryLabel, string(RBr.categories.label(RV.category))) ...
        && isequaln(TrialDataExport.valuesTable(Ftsw, "tsw"), TV) && all(isnan(TV.x)) ...
        && strcmp(errorId(@() TrialDataExport.valuesTable(F1, 1)), 'TrialDataExport:NotTrialPanel') ...
        && strcmp(errorId(@() TrialDataExport.valuesTable(Ftsw, "nope")), 'TrialDataExport:NoPanel');
    Fvar = Ftsw;
    Fvar.variables = struct('probeDepth', 1200, 'cohort', "A");   % the dataset's variables (figureCompute: F.variables)
    TVv = TrialDataExport.valuesTable(Fvar);
    check(height(TVv) == height(TV) && all(TVv.var_probeDepth == 1200) && all(TVv.var_cohort == "A") && ~any(startsWith(vnT, "var_")) ...
        && strcmp(string(TVv.Properties.VariableNames{end - 1}), "var_probeDepth"), ...
        "TrialDataExport: a var_<name> column per dataset variable (F.variables), after the parameters; none without");
    txT = splitlines(strip(TrialDataExport.tableText(TV), 'right'));
    csvT = string(tempname) + ".csv";
    TrialDataExport.export(Ftsw, [], csvT);
    TR2 = readtable(csvT, 'TextType', 'string');
    deleteQuiet(csvT);
    TS = TrialDataExport.valuesTable(Ftsc);
    check(okTV && numel(txT) == height(TV) + 1 && txT(1) == strjoin(vnT, char(9)) && height(TR2) == height(TV) ...
        && isequal(string(TR2.Properties.VariableNames), vnT) && max(abs(TR2.value - TV.value)) < 1e-6 && all(TR2.figure == "tswarm") ...
        && isequal(TR2.trial, TV.trial) && all(isfinite(TS.x)) && isequal(TS.x, Ftsc.panels(1).layers(1).R.values.x), ...
        sprintf(['TrialDataExport: one row per value with the columns %s, then the trial parameters (Depth); tab-separated ' ...
        'text with a header; written as CSV, readtable gives it back (%d rows); a scatter''s x; not a trial panel and no ' ...
        'such panel are errors'], strjoin(lead, ", "), height(TR2)));
    fT = figure('Visible', 'off', 'Position', [100 100 700 800]);   % (an editable drawing leaves its context on the figure)
    renderFigure(Ftsw, Ftsw.spec, fT, Editable=true, DataTips=true);
    hMn = renderFigure(Ftsw, Ftsw.spec, fT, Editable=true, DataTips=true);
    pMn = findall(axOf(hMn), 'Tag', 'distPoints');
    bMn = findall(axOf(hMn), 'Tag', 'sigBracket');
    itA = string({PlotAesthetics.menuOf(axOf(hMn)).Children.Text});
    itP = string({PlotAesthetics.menuOf(pMn(1)).Children.Text});
    nAgain = TrialDataExport.attach(Ftsw, hMn);
    itA2 = string({PlotAesthetics.menuOf(axOf(hMn)).Children.Text});
    Lp = FigureDataTips.tipText(pMn(1), 1);
    Lb = FigureDataTips.tipText(bMn(1), 1);
    hMs2 = renderFigure(Ftsc, Ftsc.spec, fT, Editable=true);
    itS = string({PlotAesthetics.menuOf(hMs2.panels(1).extraAxes(1)).Children.Text});
    delete(fT);
    items = ["Copy data table" "Export data (CSV)..."];
    check(all(ismember(items, itA)) && all(ismember(items, itP)) && all(ismember(items, itS)) && nAgain == 0 ...
        && nnz(itA2 == items(1)) == 1 && any(startsWith(Lp, "Trial: ")) && any(startsWith(Lp, "Depth: ")) ...
        && any(startsWith(Lb, "Pair test: ranksum p = ")), ...
        sprintf(['the trial panels'' right-click menus (their axes, points, a scatter''s strips) hold "Copy data table" and ' ...
        '"Export data (CSV)...", once; a point''s tip names its trial and category (%s), a bracket''s its test (%s)'], ...
        strjoin(Lp, " | "), strjoin(Lb, " | ")));

    % a panel's text note and overlays (phase 6): drawn on that panel, their looks as rules, the figure's own winning
    sN = F1.spec;
    nPs = EphysAnalysisConfig.defaults("Note");
    nPs.text = "n = 12";
    nPs.color = "#ff0000";
    nPs.placement = "below";
    sN.panels(2).note = nPs;
    nR = EphysAnalysisConfig.defaults("Note");
    nR.text = "raster note";
    nR.placement = "northeast";
    nR.bold = true;
    sN.panels(1).note = nR;
    oR = EphysAnalysisConfig.defaults("Overlay");
    oR.shape = "region"; oR.from = 0; oR.to = 0.05; oR.faceColor = "#00ff00"; oR.name = "window";
    sN.panels(1).overlays = oR;
    sN.panels(2).overlays = EphysAnalysisConfig.defaults("Overlay");
    sN.aesthetics = struct('role', "overlayRegion", 'group', "window", 'property', "FaceAlpha", 'value', 0.6);
    clf(fig);
    hN = renderFigure(F1, sN, fig);
    drawnow;
    tP = hN.panels(2).note;
    tR = hN.panels(1).note;
    gR = hN.panels(1).overlays;
    gL = hN.panels(2).overlays;
    band = ancestor(tP, 'axes');
    bP = figureBox(band, fig);
    aP = figureBox(hN.panels(2).axes, fig);
    check(isscalar(tP) && isgraphics(tP) && string(tP.String) == "n = 12" && string(tP.Tag) == "note" && isequal(tP.Color, [1 0 0]) ...
        && string(band.Tag) == "noteHost" && band.Visible == "off" && band.Parent == hN.layout && bP(2) + bP(4) <= aP(2) + 0.5 ...
        && abs(bP(1) - aP(1)) < 0.5 && abs(bP(3) - aP(3)) < 0.5, ...
        'a note below a panel sits in a band under its axes, as wide (a hidden noteHost axes), its own color a rule');
    check(isscalar(tR) && ancestor(tR, 'axes') == hN.panels(1).axes && string(tR.FontWeight) == "bold" && string(tR.String) == "raster note" ...
        && hN.panels(1).axes.Parent == hN.layout, 'a note over a panel (northeast) is in its axes; that panel keeps its plain tile');
    check(isscalar(gR) && string(gR.Tag) == "overlayRegion" && isequal(gR.FaceColor, [0 1 0]) && abs(gR.FaceAlpha - 0.6) < 1e-9 ...
        && ancestor(gR, 'axes') == hN.panels(1).axes && isscalar(gL) && string(gL.Tag) == "overlayLine" ...
        && ancestor(gL, 'axes') == hN.panels(2).axes, ...
        'each panel''s overlays are drawn on its own axes (a region on the raster, a line on the PSTH); the figure''s rule wins over the overlay''s own opacity');
    CN = PlotAesthetics.components(hN.layout);
    check(~any(CN.Role == "" | ~ismember(CN.Role, roles)) && any(CN.Role == "note" & CN.TileName == "raster_1") ...
        && any(CN.Role == "overlayRegion" & CN.Group == "window") && any(CN.Role == "overlayLine"), ...
        'the note over a panel and every overlay are tagged components of that panel''s tile');
    % a patch overlay over a raster is seen: its group bands are opaque, and a constant region (xregion) is drawn behind them
    sV = F1.spec;
    oV = EphysAnalysisConfig.defaults("Overlay");
    oV.shape = "region"; oV.from = 0.1; oV.to = 0.3; oV.faceColor = "#00ff00"; oV.faceAlpha = 1; oV.name = "seen";
    oU = oV; oU.from = 0.5; oU.to = 0.7; oU.layer = "under"; oU.name = "hidden";
    oY = oV; oY.axis = "y"; oY.from = 2; oY.to = 5; oY.name = "rows";
    sV.panels(1).overlays = [oV oU oY];
    sV.panels(1).options.backColor = "groups";   % the raster's group bands are what hides an "under" region
    clf(fig);
    hV = renderFigure(F1, sV, fig);
    drawnow;
    axV = hV.panels(1).axes;
    gV = hV.panels(1).overlays;
    gX = gV(arrayfun(@(g) string(getappdata(g, 'PlotGroup')) == "seen", gV));
    bandsV = findall(axV, 'Tag', 'rasterBand');
    imgV = print(fig, '-RGBImage', '-r60');
    boxV = figureBox(axV, fig);
    green = [0 255 0];
    check(isscalar(gX) && isa(gX, 'matlab.graphics.primitive.Patch') && string(gX.Tag) == "overlayRegion" && all(isgraphics(gV)) ...
        && isequal(sort(unique(gX.XData)).', [0.1 0.3]) && isequal(sort(unique(gX.YData)).', ylim(axV)), ...
        'a patch overlay is a patch object (a region of the raster, over its whole height), tagged overlayRegion');
    check(max(abs(rasterPixel(0.2, 0.5) - green)) <= 3 && max(abs(rasterPixel(0.2, 0.95) - green)) <= 3 ...
        && max(abs(rasterPixel(0.6, 0.5) - green)) > 40 && ~isempty(bandsV), ...
        sprintf('over the raster''s opaque group bands a patch "over" the data shows (pixel %s), one "under" them does not (%s)', ...
        mat2str(rasterPixel(0.2, 0.5)), mat2str(rasterPixel(0.6, 0.5))));
    xlim(axV, [0.15 0.25]);
    ylim(axV, [3 4]);
    yR = gV(arrayfun(@(g) string(getappdata(g, 'PlotGroup')) == "rows", gV));
    check(isequal(sort(unique(gX.XData)).', [0.15 0.25]) && isequal(sort(unique(gX.YData)).', [3 4]) && isequal(sort(unique(yR.YData)).', [3 4]) ...
        && isequal(sort(unique(yR.XData)).', [0.15 0.25]), ...
        'the patches follow the axes'' limits (a region is clamped to them, so it never widens the axes)');
    sV.panels(1).overlays = oV;
    sV.panels(2).overlays = oV;
    clf(fig);
    hV = renderFigure(F1, sV, fig);
    drawnow;
    imgV = print(fig, '-RGBImage', '-r60');
    axV = hV.panels(2).axes;
    boxV = figureBox(axV, fig);
    check(max(abs(rasterPixel(0.2, 0.5) - green)) <= 3 && isa(hV.panels(2).overlays, 'matlab.graphics.primitive.Patch'), ...
        'a patch overlay on a PSTH panel shows too');
    % a raster has no y tick marks or labels unless options.yTicks; the y label stays
    rY = F1.spec;
    clf(fig);
    hY = renderFigure(F1, rY, fig);
    drawnow;
    axY = hY.panels(1).axes;
    check(rY.panels(1).options.yTicks == false && isempty(axY.YTick) && isempty(axY.YTickLabel) && string(axY.YLabel.String) ~= "", ...
        'a raster panel hides its y tick marks and labels by default, the y label stays');
    rY.panels(1).options.yTicks = true;
    clf(fig);
    hY = renderFigure(F1, rY, fig);
    drawnow;
    check(numel(hY.panels(1).axes.YTick) >= 2 && numel(hY.panels(1).axes.YTickLabel) >= 2, 'options.yTicks brings the raster''s y ticks back');
    % the ticks are each group's color (a line per group, tagged with its label), no bands; tickColor makes every tick one
    % color; backColor "groups" gives each group a pale band, a color one color on every band and the axes behind them
    rC = F1.spec;
    clf(fig);
    hC = renderFigure(F1, rC, fig);
    drawnow;
    axC = hC.panels(1).axes;
    tkC = rasterTickLines(axC);
    tk0 = vertcat(tkC.Color);   % values: the redraw deletes these objects
    lab0 = arrayfun(@(t) string(getappdata(t, 'PlotGroup')), tkC);
    nBd0 = numel(findall(axC, 'Tag', 'rasterBand'));
    rC.panels(1).options.backColor = "groups";
    clf(fig);
    hC = renderFigure(F1, rC, fig);
    drawnow;
    bdG = vertcat(findall(hC.panels(1).axes, 'Tag', 'rasterBand').FaceColor);   % values: the redraw deletes these objects
    rC.panels(1).options.tickColor = "red";
    rC.panels(1).options.backColor = "#102030";
    clf(fig);
    hC = renderFigure(F1, rC, fig);
    drawnow;
    axC = hC.panels(1).axes;
    tk1 = rasterTickLines(axC);
    bd1 = findall(axC, 'Tag', 'rasterBand');
    check(numel(tkC) == nnz(F1.groups.n > 0) && isequal(sort(lab0), sort(string(F1.groups.label(F1.groups.n > 0)))) ...
        && size(unique(tk0, 'rows'), 1) == numel(tkC) && ~any(all(tk0 == 0, 2)) && nBd0 == 0, ...
        'raster ticks: one line per trial group in the group''s color (as the PSTH''s traces), tagged with the group; no bands by default');
    check(size(bdG, 1) == numel(tkC) && ~any(all(bdG == [16 32 48] / 255, 2)), ...
        'options.backColor "groups": a pale band of each group''s color behind its rows');
    check(numel(tk1) == numel(tkC) && all(arrayfun(@(t) isequal(t.Color, [1 0 0]), tk1)) && ~isempty(bd1) ...
        && all(arrayfun(@(b) isequal(b.FaceColor, [16 32 48] / 255), bd1)) && isequal(axC.Color, [16 32 48] / 255), ...
        'options.tickColor colors every raster tick alike, a color for options.backColor every band and the axes');
    % a layer's own color draws its block's ticks, over the groups' colors
    rC = F1.spec;
    rC.panels(1).layers(1).color = "blue";
    clf(fig);
    hC = renderFigure(F1, rC, fig);
    drawnow;
    tk2 = rasterTickLines(hC.panels(1).axes);
    check(numel(tk2) == numel(tkC) && all(arrayfun(@(t) isequal(t.Color, [0 0 1]), tk2)), ...
        'a raster layer''s own color draws its ticks in it, as a PSTH layer''s color draws its traces');
    % a design keeps the groups' colors (it sets the tick width, not the color); a rule for one group's ticks recolors just them
    rC = F1.spec;
    clf(fig);
    hC = renderFigure(F1, rC, fig, Design="Journal", UserAesthetics=false);
    drawnow;
    tkJ = rasterTickLines(hC.panels(1).axes);
    labJ = arrayfun(@(t) string(getappdata(t, 'PlotGroup')), tkJ);
    colJ = vertcat(tkJ.Color);
    rC.aesthetics = PlotAesthetics.normalizeRules(struct('role', "rasterTicks", 'group', labJ(1), 'property', "Color", 'value', [0 1 0]));
    clf(fig);
    hC = renderFigure(F1, rC, fig, Design="Journal", UserAesthetics=false);
    drawnow;
    tk3 = rasterTickLines(hC.panels(1).axes);
    lab3 = arrayfun(@(t) string(getappdata(t, 'PlotGroup')), tk3);
    col3 = vertcat(tk3.Color);
    own = lab3 == labJ(1);
    check(size(unique(colJ, 'rows'), 1) == numel(tkJ) && all(col3(own, :) == [0 1 0], 'all') && isequal(col3(~own, :), colJ(labJ ~= labJ(1), :)) ...
        && all([tk3.LineWidth] == 0.5), ...
        'a design leaves the raster ticks'' group colors; a rule for one group recolors only that group''s ticks');
    % tickWidth: 0 follows the design's tick width; a width wins over it (and over the user's kind rules), not over the figure's own rules
    rW = F1.spec;
    clf(fig);
    hW = renderFigure(F1, rW, fig, Design="Talk", UserAesthetics=false);
    drawnow;
    tkT = rasterTickLines(hW.panels(1).axes);
    wT = [tkT.LineWidth];   % values: the redraw deletes these objects
    rW.panels(1).options.tickWidth = 3;
    clf(fig);
    hW = renderFigure(F1, rW, fig, Design="Talk", UserAesthetics=false);
    drawnow;
    wW = [rasterTickLines(hW.panels(1).axes).LineWidth];
    rW.aesthetics = PlotAesthetics.normalizeRules(struct('role', "rasterTicks", 'group', "", 'property', "LineWidth", 'value', 2));
    clf(fig);
    hW = renderFigure(F1, rW, fig, Design="Talk", UserAesthetics=false);
    drawnow;
    wF = [rasterTickLines(hW.panels(1).axes).LineWidth];
    rW.panels(1).options.tickColor = "red";
    rW.aesthetics = PlotAesthetics.emptyRules();
    clf(fig);
    hW = renderFigure(F1, rW, fig, Design="Talk", UserAesthetics=false);
    drawnow;
    tkR = rasterTickLines(hW.panels(1).axes);
    wR = [tkR.LineWidth];
    cR = vertcat(tkR.Color);
    check(all(wT == 1.25) && numel(wW) == numel(wT) && all(wW == 3) && all(wF == 2) ...
        && all(wR == 3) && all(cR == [1 0 0], 'all'), ...
        'options.tickWidth 0 leaves the design''s tick width (Talk 1.25), a width overrides it, the figure''s own rules override that, and it goes with a tickColor');
    % a panel's box: "on" / "off" win over the design's rule and the figure's own aesthetics; "auto" leaves them
    sBx = F1.spec;
    sBx.panels(1).box = "on";
    sBx.panels(2).box = "auto";
    clf(fig);
    hBx = renderFigure(F1, sBx, fig, Design="Journal", UserAesthetics=false);
    drawnow;
    check(string(hBx.panels(1).axes.Box) == "on" && string(hBx.panels(2).axes.Box) == "off", ...
        'a panel''s box "on" shows the box a design turns off; "auto" keeps the design''s');
    sBx.panels(1).box = "off";
    sBx.panels(2).box = "on";
    sBx.aesthetics = PlotAesthetics.normalizeRules(struct('role', "axes", 'group', "", 'property', "Box", 'value', "on"));
    clf(fig);
    hBx = renderFigure(F1, sBx, fig, Design="Journal", UserAesthetics=false);
    drawnow;
    check(string(hBx.panels(1).axes.Box) == "off" && string(hBx.panels(2).axes.Box) == "on", ...
        'a panel''s box "off" and "on" also win over the figure''s own aesthetics rule');
    % a panel's axis sides and labels; the time stack (raster over PSTH) tells the time once, on the side its axes take
    xshown = @(ax) ~isempty(ax.XTickLabel) && strjoin(string(ax.XLabel.String), "") ~= "";
    sAx = F1.spec;
    sAx.panels(2).yLabel = "Spikes per second";
    sAx.panels(2).xLabel = "Latency (s)";
    sAx.panels(1).ySide = "right";
    clf(fig);
    hAx = renderFigure(F1, sAx, fig);
    drawnow;
    [ra, pa] = deal(hAx.panels(1).axes, hAx.panels(2).axes);
    check(~xshown(ra) && xshown(pa) && string(pa.XLabel.String) == "Latency (s)" && string(pa.YLabel.String) == "Spikes per second" ...
        && strcmp(ra.YAxisLocation, 'right') && strcmp(pa.YAxisLocation, 'left') && strcmp(pa.XAxisLocation, 'bottom'), ...
        'xLabel / yLabel replace the drawn labels (a time axis: where it tells the time); ySide "right" moves that panel''s y axis only');
    sAx = F1.spec;
    [sAx.panels.xSide] = deal("top");
    clf(fig);
    hAx = renderFigure(F1, sAx, fig);
    drawnow;
    [ra, pa] = deal(hAx.panels(1).axes, hAx.panels(2).axes);
    check(strcmp(ra.XAxisLocation, 'top') && strcmp(pa.XAxisLocation, 'top') && xshown(ra) && ~xshown(pa) ...
        && string(ra.XLabel.String) == "Time (s)", ...
        'a stack whose x axes are all on top tells the time once, at its top panel');
    sAx.panels(1).xSide = "bottom";   % the raster's at its bottom, on a PSTH whose x axis is on top: the PSTH's tells the time between them
    clf(fig);
    hAx = renderFigure(F1, sAx, fig);
    drawnow;
    check(~xshown(hAx.panels(1).axes) && xshown(hAx.panels(2).axes) && strcmp(hAx.panels(2).axes.XAxisLocation, 'top'), ...
        'a panel with its x axis at the bottom drops it over a time panel whose x axis is on top (that one tells the time)');
    sAx.panels(1).xSide = "top";
    sAx.panels(2).xSide = "bottom";
    clf(fig);
    hAx = renderFigure(F1, sAx, fig);
    drawnow;
    check(xshown(hAx.panels(1).axes) && xshown(hAx.panels(2).axes), ...
        'x axes facing away from each other (the top panel''s on top, the bottom one''s at the bottom) both keep their ticks');
    % what a panel's axes show (xShow, yShow): the label, the ticks or both blanked, after the time stack named the label
    sSh = F1.spec;
    sSh.panels(2).xShow = "ticks";    % the PSTH tells the time: its ticks without "Time (s)"
    sSh.panels(2).yShow = "label";    % its y label without ticks
    sSh.panels(1).yShow = "none";     % the raster's y axis bare
    clf(fig);
    hSh = renderFigure(F1, sSh, fig, Reuse=true);
    drawnow;
    [ra, pa] = deal(hSh.panels(1).axes, hSh.panels(2).axes);
    labelOf = @(lab) strjoin(string(lab.String), "");
    check(~isempty(pa.XTick) && ~isempty(pa.XTickLabel) && labelOf(pa.XLabel) == "" && isempty(pa.YTick) ...
        && labelOf(pa.YLabel) ~= "" && isempty(ra.YTick) && labelOf(ra.YLabel) == "" && ~xshown(ra), ...
        'xShow "ticks" blanks the label a time stack names; yShow "label" blanks the ticks, "none" the label and ticks');
    sSh2 = sSh;
    sSh2.panels(2).xLabel = "Latency (s)";   % a text edit while the label is blanked: drawn in place, still blank
    [hSh2, howSh] = renderFigure(F1, sSh2, fig, Reuse=true);
    drawnow;
    check(howSh == "inplace" && labelOf(hSh2.panels(2).axes.XLabel) == "", ...
        sprintf('a new xLabel on a panel whose label is blanked keeps it blank (drawn: %s)', howSh));
    sSh3 = sSh2;
    sSh3.panels(2).xShow = "all";
    hSh3 = renderFigure(F1, sSh3, fig, Reuse=true);
    drawnow;
    check(labelOf(hSh3.panels(2).axes.XLabel) == "Latency (s)" && ~isempty(hSh3.panels(2).axes.XTickLabel), ...
        'xShow back to "all" draws the panel''s own label and ticks again');
    clf(fig);   % the note-band checks below use the figure drawn with the notes
    hN = renderFigure(F1, sN, fig);
    drawnow;
    xlR = xlim(hN.panels(1).axes);
    check(isequal(xlR, xlim(hN.panels(2).axes)) && isempty(hN.panels(1).axes.XTickLabel), ...
        'with a note band under the PSTH the raster still shares its time axis (no tick labels above the PSTH)');
    % a band below keeps the axes' left edge and width those of the plain panel under it; a band beside them keeps both panels' tick labels
    sB = F1.spec;
    sB.panels(1).options.yTicks = true;   % a nested note tile's inner edge follows its tick labels: with none the raster is a few pixels wider than the PSTH
    nB = EphysAnalysisConfig.defaults("Note");
    nB.text = "a band" + newline + "of two lines";
    nB.placement = "below";
    sB.panels(1).note = nB;
    clf(fig);
    hB = renderFigure(F1, sB, fig);
    drawnow;
    r1 = figureBox(hB.panels(1).axes, fig);
    r2 = figureBox(hB.panels(2).axes, fig);
    check(abs(r1(1) - r2(1)) <= 1 && abs(r1(3) - r2(3)) <= 1 && isempty(hB.panels(1).axes.XTickLabel) ...
        && string(ancestor(hB.panels(1).note, 'axes').Tag) == "noteHost", ...
        sprintf('a raster with a note below keeps the left edge and width of the PSTH under it (x %.1f / %.1f px, width %.1f / %.1f px)', ...
        r1(1), r2(1), r1(3), r2(3)));
    nB.placement = "right";
    sB.panels(1).note = nB;
    clf(fig);
    hB = renderFigure(F1, sB, fig);
    drawnow;
    r1 = figureBox(hB.panels(1).axes, fig);
    check(r1(3) < r2(3) - 5 && ~isempty(hB.panels(1).axes.XTickLabel) && ~isempty(hB.panels(2).axes.XTickLabel) ...
        && string(hB.panels(1).axes.XLabel.String) == "Time (s)", ...
        'a raster with a note right of it is narrower than the PSTH under it, so each keeps its own time tick labels');
    nB.placement = "below";
    nB.text = join(repmat("a long note line", 1, 4), newline);
    nB.fontSize = 14;
    sB.panels(2).note = nB;
    sB.panels(1).note = EphysAnalysisConfig.defaults("Note");
    clf(fig);
    hB = renderFigure(F1, sB, fig);
    drawnow;
    tB = hB.panels(2).note;
    bandB = ancestor(tB, 'axes');
    tB.Units = 'normalized';
    eB = tB.Extent;
    tB.Units = 'pixels';
    pxB = tB.Extent;
    check(eB(2) >= -0.02 && eB(2) + eB(4) <= 1.02 && bandB.Position(4) > pxB(4), ...
        sprintf('a four-line note below at 14 pt gets a band it fits in (its extent %s of the band)', mat2str(eB, 2)));
    nR = EphysAnalysisConfig.defaults("Note");
    nR.text = "turned";
    nR.placement = "left";
    nR.rotation = 90;
    nR.valign = "top";
    sB.panels(2).note = nR;
    clf(fig);
    hB = renderFigure(F1, sB, fig);
    drawnow;
    tR = hB.panels(2).note;
    check(string(tR.HorizontalAlignment) == "right" && string(tR.VerticalAlignment) == "middle" && tR.Position(2) > 0.8, ...
        'a note turned 90 degrees, valign top: right-aligned along y, at the band''s top');
    clf(fig);
    axN = axes(fig);
    hA = renderFigure(F1, sN, axN);
    check(isscalar(hA.panels(1).note) && ancestor(hA.panels(1).note, 'axes') == axN && isscalar(hA.panels(1).overlays), ...
        'into one axes the first panel draws its note and overlays in that axes');

    % title and subtitle
    h1 = renderFigure(F1, F1.spec, fig);
    want = "rp: " + F1.observation.label + " — " + eventRefLabel(F1.spec.ref) + " (" + height(F1.epochs) + " epochs)";
    [t1, s1] = figTitle(h1);
    check(h1.title == want && t1 == want && s1 == src.name ...
        && isequal([h1.panels.type], ["raster" "psth"]) && isequal(h1.panels(2).axes, h1.axes(2)), ...
        sprintf('the title names the figure, the observation, the event and the epochs ("%s"); the dataset is the subtitle', want));
    sOwnT = F1.spec;
    sOwnT.panels(2).ref.edge = "offset";
    oneOwn = figureAutoTitle(F1, sOwnT);
    sOwnT.panels(1).ref.edge = "offset";
    check(oneOwn == want && figureAutoTitle(F1, sOwnT) == "rp: " + F1.observation.label, ...
        'the title leaves out the figure''s event and epochs when every panel has an event of its own');
    sT = F1.spec;
    sT.title = "My figure";
    hT = renderFigure(F1, sT, fig);
    check(hT.title == "My figure" && figTitle(hT) == "My figure" ...
        && string(hT.axes(1).Title.String) == F1.observation.label && string(hT.axes(2).Title.String) == "", ...
        'a title of the figure''s own: the top-left panel names the observation');
    % a panel with an event, a window or trials of its own says so in its title, in the caption's words
    titleOf = @(a) strjoin(string(a.Title.String), " ");
    sMk = F1.spec;
    sMk.panels(2).ref.edge = "offset";
    sMk.panels(2).window.pre = -0.1;
    sMk.panels(2).window.post = 0.3;
    hMk = renderFigure(F1, sMk, fig);
    markT = [titleOf(hMk.axes(1)) titleOf(hMk.axes(2))];
    check(isequal(markT, ["" "aligned to Stim offset, window [-0.1 0.3] s"]), ...
        "a panel with an event and a window of its own says so in its title, the others say nothing: " + strjoin(markT, " / "));
    sMk.title = "My figure";
    sMk.panels(1).selection.response = "Hit";
    sMk.panels(1).selection.filter = "Depth > 0";
    sMk.panels(1).selection.groupBy = string.empty(1, 0);
    sMk.panels(2).window = F1.spec.window;
    sMk.panels(2).title = "Rate";
    hMk = renderFigure(F1, sMk, fig, Reuse=true);
    markT = [titleOf(hMk.axes(1)) titleOf(hMk.axes(2))];
    sMk.panels(2).title = "Firing";
    [hMk, howMk] = renderFigure(F1, sMk, fig, Reuse=true);
    check(isequal(markT, [F1.observation.label + " (its own trials (Hit, filter Depth > 0, not grouped))", "Rate (aligned to Stim offset)"]) ...
        && howMk == "inplace" && titleOf(hMk.axes(2)) == "Firing (aligned to Stim offset)", ...
        "... after the observation's name or the panel's own title, also when that title is edited in place: " + strjoin(markT, " / "));
    hMk = renderFigure(Fh, Fh.spec, fig);
    plainMk = titleOf(hMk.axes(1));
    sMk = Fh.spec;
    sMk.panels(1).ref.edge = "offset";
    hMk = renderFigure(Fh, sMk, fig);
    check(plainMk ~= "" && ~contains(plainMk, "aligned") && titleOf(hMk.axes(1)) == plainMk + " (aligned to Stim offset)", ...
        "a heat map with an event of its own keeps its type's title: " + titleOf(hMk.axes(1)));
    % epochs kept with an artifact period (excludeArtifacts off): a line under the subtitle, by panel when their counts differ
    cfgA = cfg;
    cfgA.Defaults.Selection.excludeArtifacts = false;
    sA = cfgA.figureFor("rp");
    srcA = src;
    srcA.artifacts = [F1.epochs.t0Continuous(1:2) F1.epochs.t0Continuous(1:2) + 0.005];
    FA = rn.computeFigure(srcA, sA, Observation=Tu(1, :));
    nA = nnz(FA.epochs.artifact);
    wantA = sprintf("%d of %d epochs touch an artifact period", nA, height(FA.epochs));
    [~, sAn] = figTitle(renderFigure(FA, sA, fig));
    sOff = sA;
    sOff.style.ShowArtifactNote = false;
    [~, sOffT] = figTitle(renderFigure(FA, sOff, fig));
    FB = FA;   % the PSTH on epochs of its own, none with an artifact
    FB.panels(2).epochs = FA.epochs;
    FB.panels(2).epochs.artifact(:) = false;
    [~, sB] = figTitle(renderFigure(FB, sA, fig));
    wantB = sprintf("Epochs that touch an artifact period: %d of %d (raster_1)", nA, height(FA.epochs));
    check(nA >= 2 && height(FA.epochs) == height(F1.epochs) && sAn == src.name + " " + wantA && sOffT == src.name ...
        && sB == src.name + " " + wantB && s1 == src.name, ...
        sprintf('excludeArtifacts off: "%s" under the dataset; "%s" when a panel''s count differs; none with ShowArtifactNote off or clear epochs', ...
        wantA, wantB));

    % the layout: a flush stack, a gap that keeps the labels clear, outer boxes, the legend (inside, floating, in a legend
    % panel), the title, a resize
    sL = F1.spec;
    pad = sL.layout.padding * 96 / 2.54;   % px at Scale 1
    hL = renderFigure(F1, sL, fig);
    drawnow;
    rA = figureBox(hL.panels(1).axes, fig);
    rB = figureBox(hL.panels(2).axes, fig);
    check(isequal(sL.panels(1).rect, [0 0.5 1 0.5]) && isequal(sL.panels(2).rect, [0 0 1 0.5]) && abs(rA(2) - rB(2) - rB(4)) < 0.5 ...
        && abs(rA(1) - rB(1)) < 0.5 && abs(rA(3) - rB(3)) < 0.5 && isempty(hL.panels(1).axes.XTickLabel) && ~isempty(hL.panels(2).axes.XTickLabel), ...
        sprintf(['rects put flush: the raster sits flush on the PSTH (%.2f px apart), with its left edge and width, its time ' ...
        'tick labels dropped'], rA(2) - rB(2) - rB(4)));
    lgL = findall(fig, 'Type', 'legend');
    RL = getappdata(fig, 'FigureLayoutResult');
    check(isscalar(lgL) && RL.legendMode == "inside" && string(lgL.Location) == "best" && isempty(RL.legend) ...
        && isequal(hL.panels(1).axes.Legend, lgL) && isequal(RL.ids, ["raster_1" "psth_1"]) && numel(RL.panels) == 2 ...
        && RL.page(1) == 6 && RL.area(4) < RL.page(4) && isequal(RL.area(1:3), RL.page(1:3)), ...
        ['panels over the whole page: no free space for the legend, inside the first panel (Location best); FigureLayoutResult ' ...
        'keeps the page, the area under the title and each panel''s place']);
    sL.panels(1).rect = [0 0.53 1 0.47];   % a gap under the raster: its own time axis, its labels kept clear of the PSTH
    hL = renderFigure(F1, sL, fig);
    drawnow;
    rA = figureBox(hL.panels(1).axes, fig);
    rB = figureBox(hL.panels(2).axes, fig);
    tiA = hL.panels(1).axes.TightInset;
    RL = getappdata(fig, 'FigureLayoutResult');
    check(~isempty(hL.panels(1).axes.XTickLabel) && string(hL.panels(1).axes.XLabel.String) == "Time (s)" ...
        && rA(2) - rB(2) - rB(4) >= tiA(2) + pad - 0.5 && RL.panels(1).nudged(2) > 0 && RL.panels(2).nudged(4) == 0, ...
        sprintf(['a gap under the raster: it keeps its time axis, and its labels %.1f px clear of the PSTH (labels %.1f px, ' ...
        'padding %.1f px; the raster moved up, the PSTH, unlabeled on top, not)'], rA(2) - rB(2) - rB(4) - tiA(2), tiA(2), pad));
    sL.panels(1).rect = [0 0.5 1 0.5];
    sL.layout.boxesMean = "outer";
    hL = renderFigure(F1, sL, fig);
    drawnow;
    RL = getappdata(fig, 'FigureLayoutResult');
    rB = figureBox(hL.panels(2).axes, fig);
    tiB = hL.panels(2).axes.TightInset;
    check(rB(1) >= RL.panels(2).outer(1) + tiB(1) + pad - 1 && abs(rB(2) - RL.panels(2).outer(2) - tiB(2) - pad) < 1 ...
        && abs(RL.panels(1).box(2) - sum(RL.panels(2).box([2 4]))) < 1e-9 && isempty(hL.panels(1).axes.XTickLabel), ...
        ['boxesMean "outer": a rect holds its panel with its labels (the plot area the labels and the padding in from the ' ...
        'rect''s edge); a flush stack stays flush']);
    sL.layout.boxesMean = "plot";
    sF = F1.spec;   % room beside the panels: the legend floats there
    sF.panels(1).rect = [0 0.5 0.7 0.5];
    sF.panels(2).rect = [0 0 0.7 0.5];
    sF0 = sF;
    sF0.style.Legend = false;
    hF0 = renderFigure(F1, sF0, fig);
    drawnow;
    b0 = [figureBox(hF0.panels(1).axes, fig); figureBox(hF0.panels(2).axes, fig)];
    hF = renderFigure(F1, sF, fig);
    drawnow;
    bF = [figureBox(hF.panels(1).axes, fig); figureBox(hF.panels(2).axes, fig)];
    RF = getappdata(fig, 'FigureLayoutResult');
    lgF = findall(fig, 'Type', 'legend');
    lgF.Units = 'pixels';
    pF = lgF.Position;
    check(isscalar(lgF) && RF.legendMode == "float" && string(lgF.Location) == "none" && near(RF.legend, pF) ...
        && pF(1) >= RF.panels(1).outer(1) + RF.panels(1).outer(3) && abs(pF(1) + pF(3) / 2 - (RF.area(1) + 0.85 * RF.area(3))) < 1 ...
        && abs(pF(2) + pF(4) / 2 - (RF.area(2) + RF.area(4) / 2)) < 1 && max(abs(bF - b0), [], 'all') < 0.5, ...
        ['room beside the panels: the legend floats in the middle of it (FigureLayoutResult''s legend), every plot area where ' ...
        'it is without a legend']);
    fl = cfg.Figures(cfg.figureIndex("rp"));   % a legend panel right of the stack
    fl.id = "rpLegend";
    fl.panels(1).rect = [0 0.5 0.75 0.5];
    fl.panels(2).rect = [0 0 0.75 0.5];
    fl = EphysAnalysisConfig.placePanel(fl, struct('type', "legend"), "rect", "", [0.75 0 0.25 1]);
    cfg = cfg.addFigure(fl);
    Fl = rn.computeFigure(src, cfg.figureFor("rpLegend"), Observation=Tu(1, :));
    hP = renderFigure(Fl, Fl.spec, fig);
    drawnow;
    RP = getappdata(fig, 'FigureLayoutResult');
    lgP = findall(fig, 'Type', 'legend');
    lgP.Units = 'pixels';
    pP = lgP.Position;
    bx = RP.panels(3).box;
    axL = hP.panels(3).axes;
    CP = PlotAesthetics.components(hP.layout);
    check(isscalar(lgP) && RP.legendMode == "panel" && isequal(axL.Legend, lgP) && axL.Visible == "off" && string(axL.Tag) == "legendHost" ...
        && abs(pP(1) + pP(3) / 2 - (bx(1) + bx(3) / 2)) < 1 && abs(pP(2) + pP(4) / 2 - (bx(2) + bx(4) / 2)) < 1 ...
        && string(lgP.Orientation) == "vertical" && near(RP.legend, pP) && all(RP.panels(3).nudged(1:3) == 0) ...
        && abs(bx(2) + bx(4) - RP.area(2) - RP.area(4)) < 1e-9 && RP.panels(1).nudged(3) == 0 && RP.panels(2).nudged(3) == 0 ...
        && any(CP.Role == "legend") && ~any(CP.TileName == "legend_1") && ~any(CP.Role == "" | ~ismember(CP.Role, roles)), ...
        ['a legend panel: the legend on its hidden axes (legendHost, no tile of its own), centered in its box at its natural ' ...
        'size, vertical in a tall box; the box kept under the title band, else at its rect; no panel moved for it']);
    sW = Fl.spec;   % a wide legend panel under the stack, its legend at the left
    sW.panels(1).rect = [0 0.55 1 0.45];
    sW.panels(2).rect = [0 0.1 1 0.45];
    sW.panels(3).rect = [0 0 1 0.1];
    sW.panels(3).options.align = "left";
    hW = renderFigure(Fl, sW, fig);
    drawnow;
    RW = getappdata(fig, 'FigureLayoutResult');
    lgW = findall(fig, 'Type', 'legend');
    lgW.Units = 'pixels';
    pW = lgW.Position;
    check(string(lgW.Orientation) == "horizontal" && abs(pW(1) - RW.panels(3).box(1)) < 1 && all(RW.panels(3).nudged == 0) ...
        && RW.panels(2).nudged(2) > 0 && ~isempty(hW.panels(2).axes.XTickLabel), ...
        ['a wide legend panel: the legend laid out horizontally, at its left (align); the PSTH flush on it keeps its time ' ...
        'axis, moved up clear of it']);
    sI = Fl.spec;
    sI.style.LegendLocation = "inside";
    hI = renderFigure(Fl, sI, fig, Editable=true);
    nI = findobj(hI.panels(3).axes, '-depth', 1, 'Type', 'text');   % (its title and labels have no visible handles)
    okI = isscalar(nI) && contains(string(nI.String), "inside") && isequal(nI.Color, [0.65 0.65 0.65]) ...
        && isscalar(findall(fig, 'Type', 'legend')) && ~isempty(hI.panels(1).axes.Legend);
    hE0 = renderFigure(Fl, sI, fig);   % an export (an invisible figure, not editable): no note
    check(okI && isempty(findobj(hE0.panels(3).axes, '-depth', 1, 'Type', 'text')), ...
        'a legend panel holding no legend (Legend location inside) says so in light gray in a preview, nothing in an export');

    % the title, and a resize
    hL = renderFigure(F1, F1.spec, fig);
    drawnow;
    rA = figureBox(hL.panels(1).axes, fig);
    rB = figureBox(hL.panels(2).axes, fig);
    [~, sTitle] = figTitle(hL);
    thL = findall(hL.layout, 'Type', 'axes', 'Tag', 'titleHost');
    check(sTitle == src.name && figureBox(thL, fig) * [0 1 0 0].' >= rA(2) + rA(4) - 0.5 ...
        && all(ismember(["plotTitle" "plotSubtitle"], PlotAesthetics.components(hL.layout).Role)), ...
        'the title and subtitle over the panels (the editor''s plotTitle and plotSubtitle)');
    wB = rB(3);
    fig.Position(3) = fig.Position(3) + 200;
    fig.SizeChangedFcn(fig, []);   % MATLAB runs it for a visible figure only
    rA = figureBox(hL.panels(1).axes, fig);
    rB = figureBox(hL.panels(2).axes, fig);
    fig.Position(3) = fig.Position(3) - 200;
    fig.SizeChangedFcn(fig, []);
    check(abs(rB(3) - wB - 200) < 1 && abs(rA(2) - rB(2) - rB(4)) < 0.5, ...
        sprintf('the figure 200 px wider is laid out again (its SizeChangedFcn): the PSTH %.1f px wider, still flush', rB(3) - wB));

    % one time axis down a stack
    h3 = renderFigure(F3, F3.spec, fig);
    A = h3.axes;
    W = [F3.spec.window.pre F3.spec.window.post];
    check(numel(A) == 3 && all(arrayfun(@(a) isequal(xlim(a), W), A)), ...
        sprintf('the three time panels of a stack all show the figure''s window [%g %g]', W));
    check(isempty(A(1).XTickLabel) && isempty(A(2).XTickLabel) && ~isempty(A(3).XTickLabel) ...
        && string(A(3).XLabel.String) == "Time (s)" && string(A(1).XLabel.String) == "" && string(A(2).XLabel.String) == "", ...
        'the upper time panels of a column drop their x tick labels; the bottom one has them and "Time (s)"');
    ho = renderFigure(Fo, Fo.spec, fig);
    check(~isempty(ho.axes(1).XTickLabel) && ~isempty(ho.axes(2).XTickLabel) && isequal(xlim(ho.axes(2)), [-0.1 0.3]) ...
        && isequal(xlim(ho.axes(1)), [Fo.spec.window.pre Fo.spec.window.post]), ...
        'a panel with a window of its own keeps its own time axis, and the panel above keeps its tick labels');
    hr = renderFigure(F3, F3.spec, fig);
    lg = findall(fig, 'Type', 'legend');
    ls3 = string(lg(1).String);
    check(isscalar(lg) && all(arrayfun(@(g) nnz(ls3 == g) == 1, string(F3.groups.label))) && numel(unique(ls3)) == numel(ls3) ...
        && isequal(ls3(1:height(F3.groups)), reshape(string(F3.groups.label), 1, [])) && isgraphics(hr.layout), ...
        sprintf('one legend for the figure: each group once, first, then the layers (%s)', strjoin(ls3, ", ")));

    % per-trial traces, a heat map of trials, a panel's own legend, one group's figure
    htr = renderFigure(Ftr, Ftr.spec, fig);
    tt = findall(htr.axes(1), 'Tag', 'trialTrace');
    mt = findall(htr.axes(1), 'Tag', 'trace');
    nGtr = height(Ftr.groups);
    check(numel(tt) == nGtr && numel(mt) == nGtr && all(arrayfun(@(x) nnz(isnan(x.YData)), tt) >= 1) ...
        && sum(arrayfun(@(x) nnz(isnan(x.YData)), tt)) == nK && ismember("trialTrace", PlotAesthetics.roles().Role) ...
        && PlotAesthetics.roleLabel("trialTrace") == "Trial traces" && tt(1).LineWidth < mt(1).LineWidth ...
        && ~isequal(tt(1).Color, mt(1).Color), ...
        sprintf('trials "faint": one NaN-joined pale line of traces per group (%d epochs in all) under each mean, role trialTrace', nK));
    drawnTr = true;   % each group's traces drawn at their own values: they average to a drawn mean (not scaled by their count)
    for x = reshape(tt, 1, [])
        if isscalar(x.YData); continue; end   % a group without traces
        Y = reshape(double(x.YData), numel(Rtr.t) + 1, []);
        Y = mean(Y(1:end-1, :), 2);
        drawnTr = drawnTr && any(arrayfun(@(m) max(abs(Y - double(m.YData(:)))) <= 1e-4 * max(abs(double(m.YData))) + 1e-9, mt));
    end
    check(drawnTr, 'trials "faint": the traces are drawn at their values, so each group''s traces average to its drawn mean');
    kids = htr.axes(1).Children;   % top first
    tags = string(get(kids, 'Tag'));
    iT = find(tags == "trialTrace");
    iM = find(ismember(tags, ["trace" "sem"]));
    check(~isempty(iT) && ~isempty(iM) && min(iT) > max(iM), ...
        'every group''s trial traces lie under every band and mean (drawn first: below them in the axes'' children)');
    ht5 = renderFigure(Ftr5, Ftr5.spec, fig);
    lg5 = findall(fig, 'Type', 'legend');
    check(numel(findall(ht5.axes(1), 'Tag', 'trialTrace')) == nGtr && isempty(findall(ht5.axes(1), 'Tag', 'trace')) ...
        && isempty(findall(ht5.axes(1), 'Tag', 'sem')) && (nGtr < 2 || (isscalar(lg5) && numel(lg5.String) >= nGtr)), ...
        'trials "only": the traces without the mean or its band; they stand for the groups in the legend');
    hth = renderFigure(Fth, Fth.spec, fig);
    ath = hth.axes(1);
    img = findall(ath, 'Tag', 'image');
    bands = findall(ath, 'Tag', 'rasterBand');
    check(isscalar(img) && isequal(size(img.CData), [nEh numel(Rth.t)]) && isequaln(img.CData, Rth.trialMatrix(Rth.trialOrder, :)) ...
        && numel(bands) >= height(Fth.groups) && string(ath.YLabel.String) == "Epoch (by Depth), descending" ...
        && isequal(xlim(ath), [Fth.spec.window.pre Fth.spec.window.post]) && string(ath.YDir) == "reverse", ...
        'a heat map of trials draws a row per epoch in its order, the groups as a strip at the left, y label "Epoch (by ...)"');
    hos = renderFigure(Fos, Fos.spec, fig);
    check(string(hos.axes(2).Title.String) == "all trials" && isscalar(findall(fig, 'Type', 'legend')), ...
        'a PSTH with a selection of its own that groups by nothing: titled "all trials", no legend of one group');
    fod = cfg.Figures(cfg.figureIndex("rp"));
    fod.id = "ownsel2";
    fod.panels(2).selection = struct('groupBy', "Depth", 'groupOrder', "descending");
    cfg = cfg.addFigure(fod);
    Fod = rn.computeFigure(src, cfg.figureFor("ownsel2"), Observation=Tu(1, :));
    hod = renderFigure(Fod, Fod.spec, fig);
    lgs = findall(fig, 'Type', 'legend');
    mine = arrayfun(@(l) isequal(l.Axes, hod.axes(2)), lgs);
    inPanel = lgs(mine);
    outer = lgs(~mine);
    gl = reshape(string(Fod.groups.label), 1, []);
    check(Fod.panels(2).ownSelection && numel(lgs) == 2 && isscalar(inPanel) && isscalar(outer) && string(inPanel.Location) == "best" ...
        && isequal(string(inPanel.String), reshape(string(Fod.panels(2).groups.label), 1, [])) && isequal(string(inPanel.String), fliplr(gl)) ...
        && isequal(string(outer.String(1:numel(gl))), gl) && string(hod.axes(2).Title.String) == "", ...
        'a PSTH with its own selection (groups in descending order): its own legend inside it; the figure''s legend the raster''s groups');
    hpg = renderFigure(Fpg, Fpg.spec, fig);
    sTg = Fpg.spec;
    sTg.title = "Card";
    hpg2 = renderFigure(Fpg, sTg, fig);
    check(endsWith(hpg.title, "(" + height(Fpg.epochs) + " epochs)") && contains(hpg.title, Tpg.label(2)) ...
        && hpg2.title == "Card · " + Tpg.groupLabel(2), ...
        sprintf('one trial group''s figure names its group in the title ("%s")', hpg.title));

    % skipped layers say why: a "cannot draw" sign holds the reason, no text in the panel
    hr = renderFigure(F3, F3.spec, fig);   % again: the checks above drew other figures into fig
    sr = signsIn(hr.layout);
    noteText = signText(hr.layout);
    words = "";
    for tx = reshape(findall(hr.layout, 'Type', 'text'), 1, [])
        words = words + " " + strjoin(string(tx.String), " ");
    end
    noWords = ~contains(words, auxMsg);
    check(~isempty(sr) && contains(noteText, auxMsg) && noWords, sprintf('a skipped layer: a sign holds its reason, not written in the panel ("%s")', noteText));
    hn = renderFigure(Fn, Fn.spec, fig);
    sn = signsIn(hn.layout);
    okMid = false;
    okTip = false;
    if isscalar(sn)
        axn = ancestor(sn, 'axes');
        okMid = abs(sn.XData - mean(axn.XLim)) < 1e-9 * max(1, diff(axn.XLim)) && abs(sn.YData - mean(axn.YLim)) < 1e-9 * max(1, diff(axn.YLim));
        tipText = "";
        for r = reshape(sn.DataTipTemplate.DataTipRows, 1, [])
            tipText = tipText + " " + string(r.Value);
        end
        okTip = contains(tipText, extractBefore(auxMsg + " ", 20));
    end
    check(isscalar(sn) && contains(signText(hn.layout), auxMsg) && okMid && okTip && numel(findall(hn.layout, 'Tag', 'layerNote')) == 2 ...
        && isempty(findall(hn.layout, 'Type', 'text', 'Tag', 'layerNote')), ...
        sprintf('a panel with nothing to draw: one sign (square and cross) in its middle (%d), its reason its data tip (%d), no text', okMid, okTip));
    % in a visible app's panel: a clear image over the sign tells the reason on hover, follows the axes, goes with them
    uv = uifigure('Position', [100 100 700 500]);
    pv = uipanel(uv, 'Units', 'pixels', 'Position', [1 1 700 500], 'BorderType', 'none');
    hv = renderFigure(Fn, Fn.spec, pv);
    drawnow;
    sv = signsIn(hv.layout);
    ov = findall(pv, 'Tag', 'layerNoteTip');
    okOv = false;
    okMove = false;
    if isscalar(sv) && isscalar(ov)
        axv = ancestor(sv, 'axes');
        mid = @() axv.InnerPosition(1:2) + axv.InnerPosition(3:4) / 2;
        okOv = norm(ov.Position(1:2) + ov.Position(3:4) / 2 - mid()) < 1 && contains(strjoin(string(ov.Tooltip), " "), extractBefore(auxMsg + " ", 20)) ...
            && isa(ov.ImageClickedFcn, 'function_handle');
        axv.Position = axv.Position + [20 10 -40 -20];
        drawnow;
        okMove = norm(ov.Position(1:2) + ov.Position(3:4) / 2 - mid()) < 1;
    end
    renderFigure(Fn, Fn.spec, pv, Reuse=true);
    hv2 = renderFigure(Fn, Fn.spec, pv, Reuse=true);   % drawn again with Reuse: one image still
    drawnow;
    nKept = numel(findall(pv, 'Tag', 'layerNoteTip'));
    renderFigure(F3, F3.spec, pv);   % drawn over: one image per sign, none left behind
    drawnow;
    nOver = numel(findall(pv, 'Tag', 'layerNoteTip'));
    check(okOv && okMove && isscalar(signsIn(hv2.layout)) && nKept == 1 && nOver == numel(signsIn(pv)), ...
        sprintf('in a visible panel the sign has a clear image whose tooltip is the reason (%d), it follows the axes (%d); kept by Reuse %d, drawn over %d', ...
        okOv, okMove, nKept, nOver));
    delete(uv);
    fw = figure('Visible', 'off');
    renderFigure(Fn, Fn.spec, fw);
    check(isempty(findall(fw, 'Tag', 'layerNoteTip')), 'an invisible figure (an export) gets no image over its sign');
    delete(fw);

    % events: raster marks, PSTH latency lines and rug
    he = renderFigure(Fe, Fe.spec, fig);
    rm = findall(he.axes(1), 'Tag', 'rasterEvent');
    okE = ~isempty(rm) && any(arrayfun(@(x) string(getappdata(x, 'PlotGroup')) == "Stim onset", rm)) ...
        && isequal(xlim(he.axes(1)), [Fe.spec.window.pre Fe.spec.window.post]);
    check(okE, 'events marks on a raster: every block''s rows marked in the mark''s look');
    hm = renderFigure(Fm, Fm.spec, fig);
    el = findall(hm.axes(2), 'Tag', 'eventLine');
    er = findall(hm.axes(2), 'Tag', 'eventRug');
    lg = findall(fig, 'Type', 'legend');
    check(~isempty(el) && numel(el) <= height(Fm.groups) && isscalar(er) && string(getappdata(er, 'PlotGroup')) == "Stim offset" ...
        && all(arrayfun(@(x) string(getappdata(x, 'PlotGroup')) == "Stim offset", el)) && any(string(lg(1).String) == "Stim offset"), ...
        sprintf('events marks on a PSTH: %d latency line(s) (one per group) and a rug, in the legend', numel(el)));

    % events as spans: a line on every raster row from onset to offset; a line per group on the PSTH, near its top
    hs = renderFigure(Fsp, Fsp.spec, fig);
    Wsp = [Fsp.spec.window.pre Fsp.spec.window.post];
    rs = findall(hs.axes(1), 'Tag', 'eventSpan', 'Type', 'line');
    rs = rs(arrayfun(@(x) any(isfinite(x.XData)), rs));
    inW = min(offS, Wsp(2)) >= max(onS, Wsp(1));
    okR = isscalar(rs) && nnz(isfinite(rs.XData)) == 2 * nnz(inW) && min(rs.XData) >= Wsp(1) - 1e-9 && max(rs.XData) <= Wsp(2) + 1e-9 ...
        && all(rs.YData(1:3:end) == rs.YData(2:3:end)) && string(getappdata(rs, 'PlotGroup')) == "Stim onset";
    ps = findall(hs.axes(2), 'Tag', 'eventSpan', 'Type', 'line');
    ps = ps(arrayfun(@(x) any(isfinite(x.XData)), ps));
    ylP = ylim(hs.axes(2));
    lg = findall(fig, 'Type', 'legend');
    check(okR && ~isempty(ps) && numel(ps) <= height(Fsp.groups) && all(arrayfun(@(x) x.YData(1) > ylP(1) + 0.8 * diff(ylP), ps)) ...
        && all(arrayfun(@(x) diff(x.XData) > 0, ps)) && any(string(lg(1).String) == "Stim onset"), ...
        sprintf('spans: %d raster rows each a horizontal line clipped to the window; %d PSTH line(s) (one per group) near the top; in the legend', ...
        nnz(inW), numel(ps)));

    % an event-trace panel: a row per line, bars clipped to the window, a baseline each; the rows display, by group
    ht = renderFigure(Ftrace, Ftrace.spec, fig);
    axT = ht.axes(1);
    Wt = [Ftrace.spec.window.pre Ftrace.spec.window.post];
    bars = findall(axT, 'Tag', 'eventBar', 'Type', 'patch');
    bars = bars(arrayfun(@(x) ~isempty(x.Faces), bars));
    bl = findall(axT, 'Tag', 'eventBaseline');
    groupsOf = reshape(string(arrayfun(@(x) string(getappdata(x, 'PlotGroup')), bars)), 1, []);
    kept = @(on, off) nnz(min(off, Wt(2)) >= max(on, Wt(1)));
    vx = vertcat(bars.Vertices);
    bPlat = bars(groupsOf == "Platform");
    check(numel(bars) == 2 && isequal(sort(groupsOf), ["Platform" "Stim"]) && size(bPlat.Faces, 1) == kept(onP, offP) ...
        && min(vx(:, 1)) >= Wt(1) - 1e-9 && max(vx(:, 1)) <= Wt(2) + 1e-9 && abs(bPlat.FaceAlpha - 0.3) < 1e-9 ...
        && numel(bl) == 2 && isequal(string(axT.YTickLabel).', ["Platform" "Stim"]) && isequal(xlim(axT), Wt) ...
        && contains(signText(axT), "do not draw units"), ...
        sprintf('event traces: a row per line (Stim on top), %d Platform bars clipped to the window, translucent when overlaid, a baseline each; the units layer noted', ...
        size(bPlat.Faces, 1)));
    long = offP > Wt(2) | onP < Wt(1);
    check(~any(long) || any(abs(vx(:, 1) - Wt(1)) < 1e-9 | abs(vx(:, 1) - Wt(2)) < 1e-9), ...
        'an interval that starts before or ends after the window is drawn to its edge');
    sTrace = Ftrace.spec;
    sTrace.panels(1).options.display = "line";
    sTrace.panels(1).options.trials = "rows";
    sTrace.panels(1).options.colorBy = "group";
    sTrace.panels(1).options.showBaseline = false;
    ht2 = renderFigure(Ftrace, sTrace, fig);
    lv = findall(ht2.axes(1), 'Tag', 'eventLevel');
    gb = findall(ht2.axes(1), 'Tag', 'eventGroupBand');
    gb = gb(arrayfun(@(x) all(isfinite(x.XData(:))), gb));
    lvGroups = unique(string(arrayfun(@(x) string(getappdata(x, 'PlotGroup')), lv)));
    nGt = height(Ftrace.groups);
    lg = findall(fig, 'Type', 'legend');
    check(~isempty(lv) && numel(lv) <= 2 * nGt && all(ismember(lvGroups, string(Ftrace.groups.label))) && numel(gb) == nGt ...
        && isempty(findall(ht2.axes(1), 'Tag', 'eventBaseline')) && all(arrayfun(@(x) all(isnan(x.XData(:))), findall(ht2.axes(1), 'Tag', 'eventBar'))) ...
        && all(ismember(string(Ftrace.groups.label), string(lg(1).String))), ...
        sprintf('event traces as logic levels, a sub-row per epoch, by group: %d level lines in the groups'' colors, a band per group, no baseline, the groups in the legend', numel(lv)));
    check(all(arrayfun(@(x) isa(x, 'matlab.graphics.primitive.Patch') && strcmp(x.FaceColor, 'none') && x.EdgeAlpha == 1, lv)) ...
        && isempty(findall(ht2.axes(1), 'Type', 'line', 'Tag', 'eventLevel')), ...
        'the logic levels are patch edges (EdgeAlpha: the opacity, documented), not lines with an RGBA color');

    % the sub-rows in a raster's order (figEpochOrder): the default by group then time; descending time, groups mixed; by an event
    % (traceRows reads the drawn bars' epochs and heights, rowsAgree compares them with figEpochOrder's order)
    sRows = Ftrace.spec;
    sRows.panels(1).options.trials = "rows";
    ht3 = renderFigure(Ftrace, sRows, fig);
    [epF, yF] = traceRows(ht3.axes(1), Lt1.R, Wt, "Stim");
    okDefault = rowsAgree(Lt1.R, sRows.panels(1).options, epF, yF);
    gF = Lt1.R.epochGroup(epF);
    okGroups = all(arrayfun(@(g) issorted(-yF(gF == g)), unique(gF)));   % in a group, a later epoch lower
    sRows.panels(1).options.rasterByGroup = false;
    sRows.panels(1).options.rasterSortOrder = "descending";
    ht3 = renderFigure(Ftrace, sRows, fig);
    [epF2, yF2] = traceRows(ht3.axes(1), Lt1.R, Wt, "Stim");
    check(okDefault && okGroups && rowsAgree(Lt1.R, sRows.panels(1).options, epF2, yF2) && issorted(yF2) && yF2(end) > yF2(1), ...
        'trials "rows": by group then time by default (as before); descending, groups mixed: the last epoch on top');
    htS = renderFigure(FtS, FtS.spec, fig);
    RS1 = FtS.panels(1).layers(1).R;
    [epS1, yS1] = traceRows(htS.axes(1), RS1, Wt, "Stim");
    check(rowsAgree(RS1, oS, epS1, yS1), 'trials "rows" sorted by the Platform latency (by group first): the sub-rows in figEpochOrder''s order');

    % a zero-length (or very short) bar: a tick minWidth points wide through its middle, in its color; none with minWidth 0
    htZ = renderFigure(FtZ, FtZ.spec, fig);
    tk = findall(htZ.axes(1), 'Tag', 'eventTick');
    tk = tk(arrayfun(@(x) string(getappdata(x, 'PlotGroup')) == "Stim", tk));
    bZ = findall(htZ.axes(1), 'Tag', 'eventBar', 'Type', 'patch');
    bZ = bZ(arrayfun(@(x) string(getappdata(x, 'PlotGroup')) == "Stim" && ~isempty(x.Faces), bZ));
    okTick = isscalar(tk) && isscalar(bZ) && tk.LineWidth == FtZ.spec.panels(1).options.minWidth && isequal(tk.EdgeColor, bZ.FaceColor) ...
        && abs(tk.EdgeAlpha - bZ.FaceAlpha) < 1e-9 && any(abs(tk.XData - zOn) < 1e-9) && strcmp(tk.FaceColor, 'none');
    svgZ = fullfile(root, "eventTick.svg");
    exportgraphics(fig, svgZ, 'ContentType', 'vector');
    txtZ = fileread(svgZ);
    sZ = FtZ.spec;
    sZ.panels(1).options.minWidth = 0;
    htZ0 = renderFigure(FtZ, sZ, fig);
    check(okTick && contains(txtZ, "stroke-opacity=""0.3") && isempty(findall(htZ0.axes(1), 'Tag', 'eventTick')), ...
        'a zero-length interval: a tick minWidth (1 pt) wide in the bar''s color and opacity, which the SVG keeps (stroke-opacity 0.3); none with minWidth 0');
    sL = Ftrace.spec;
    sL.panels(1).options.display = "line";   % overlaid: translucent levels
    renderFigure(Ftrace, sL, fig);
    svgL = fullfile(root, "eventLevel.svg");
    exportgraphics(fig, svgL, 'ContentType', 'vector');
    check(contains(fileread(svgL), "stroke-opacity=""0.3"), 'translucent logic levels keep their opacity in an SVG export (stroke-opacity 0.3)');

    % a stacked continuous panel whose only signal layer is skipped still draws its marks
    cfg = cfg.addFigure(struct('observe', struct('data', "LFP"), 'panels', {{struct('id', "sig", 'type', "continuous", ...
        'layers', [auxF ev], 'options', struct('stack', "items"))}}), Id="cmarks");   % the AUX layer cannot follow an LFP channel
    try
        Fk1 = rn.computeFigure(src, cfg.figureFor("cmarks"));
        hk1 = renderFigure(Fk1, Fk1.spec, fig);
        noteText = signText(hk1.axes(1));
        sk1 = Fk1.panels(1).layers(1).skip;
        ok1 = sk1 ~= "" && sk1 ~= "disabled" && Fk1.panels(1).layers(2).skip == "" ...
            && isscalar(findall(hk1.axes(1), 'Tag', 'eventRug')) && contains(noteText, sk1);
        msg1 = "";
    catch ME
        ok1 = false;
        msg1 = " (" + ME.message + ")";
    end
    check(ok1, "a stacked continuous panel whose signal layers are all skipped still draws its marks, and says why" + msg1);

    % a raster of five or more blocks keeps every block's name on a flush stack
    fixedAll = EphysAnalysisConfig.defaultLayer("raster");
    fixedAll.binding = "fixed";
    trOff = tr;
    trOff.event.edge = "offset";
    fr5 = cfg.Figures(cfg.figureIndex("rp"));
    fr5.id = "blocks";
    fr5.panels(1).layers = [fr5.panels(1).layers fixedAll tr trOff];
    cfg = cfg.addFigure(fr5);
    F5 = rn.computeFigure(src, cfg.figureFor("blocks"), Observation=Tu(1, :));
    h5 = renderFigure(F5, F5.spec, fig);
    ra = h5.axes(1);
    nb = 1 + numel(F5.panels(1).layers(2).R.raster) + 2;
    check(nb >= 5 && numel(ra.YTick) == nb && numel(ra.YTickLabel) == nb && string(ra.YTickLabel{end}) == "Stim offset" ...
        && isempty(ra.XTickLabel), sprintf('a raster of %d blocks over a PSTH keeps every block''s name (no seam clearing of named ticks)', nb));

    % a raster over a waveforms panel over a PSTH keeps its own time axis
    fw3 = cfg.Figures(cfg.figureIndex("rp"));
    fw3.id = "rwp";
    fw3 = EphysAnalysisConfig.placePanel(fw3, struct('id', "wave", 'type', "waveforms", ...
        'layers', EphysAnalysisConfig.defaultLayer("waveforms")), "below", "raster_1");
    cfg = cfg.addFigure(fw3);
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Fw3 = rn.computeFigure(src, cfg.figureFor("rwp"), Observation=Tu(1, :));
    warning(wsn); warning(wsw);
    h6 = renderFigure(Fw3, Fw3.spec, fig);
    axOf = @(id) h6.panels([h6.panels.id] == id).axes;
    r6 = axOf("raster_1");
    check(isequal(Fw3.spec.panels([Fw3.spec.panels.id] == "wave").rect, [0 0.5 1 0.25]) && ~isempty(r6.XTickLabel) ...
        && string(r6.XLabel.String) == "Time (s)" && ~isempty(axOf("psth_1").XTickLabel) && string(axOf("psth_1").XLabel.String) == "Time (s)", ...
        'a raster flush over a waveforms panel keeps its tick labels and "Time (s)": the panel it sits on has no time axis');

    % a stacked PSTH, an auROC PSTH, rate and tuning panels, the waveforms' probe layout
    hs = renderFigure(Fst, Fst.spec, fig);
    as = hs.axes(2);
    nGs = height(Fst.groups);
    sb = findall(as, 'Tag', 'stackBase');
    lg = findall(fig, 'Type', 'legend');
    lgs = string(lg(1).String);
    check(numel(as.YAxis) == 2 && numel(sb) == nGs && numel(as.YAxis(1).TickValues) == nGs ...
        && all(arrayfun(@(g) nnz(lgs == g) == 1, string(Fst.groups.label))) && string(as.YAxis(1).Label.String) == "Depth" ...
        && isequal(xlim(as), [Fst.spec.window.pre Fst.spec.window.post]) && isempty(findall(as, 'Tag', 'chanceLine')), ...
        sprintf('a stacked PSTH: %d rows (a baseline each, the groups'' values on the left axis, named Depth), each group once in the legend', nGs));
    sbY = arrayfun(@(h) h.YData(1), sb);
    sbG = arrayfun(@(h) string(getappdata(h, 'PlotGroup')), sb);
    [~, top] = max(sbY);
    [~, bot] = min(sbY);
    lbl = string(as.YAxis(1).TickLabels);
    rl = rowLabels(Fst.panels(2).layers(1).R);
    check(sbG(top) == string(Fst.groups.label(1)) && sbG(bot) == string(Fst.groups.label(end)) && lbl(end) == rl(1), ...
        'a stacked PSTH lists its groups as a raster does: the first on top, its value the top tick label');
    fs5 = Fst;   % the PSTH's result cut to one group (figSliceGroup)
    fs5.panels(2).layers(1).R = figSliceGroup(Fst.panels(2).layers(1).R, 1);
    h1g = renderFigure(fs5, fs5.spec, fig);
    check(numel(h1g.axes(2).YAxis) == 1 && isempty(findall(h1g.axes(2), 'Tag', 'stackBase')), 'a stack of one group is drawn overlaid');
    fixedM = EphysAnalysisConfig.defaultLayer("psth");
    fixedM.binding = "fixed"; fixedM.units.ids = Tu.unitId(1:m3).'; fixedM.aggregate = "mean";
    cfgS = cfg;
    k4 = cfgS.figureIndex("stacked");
    cfgS.Figures(k4).panels(2).layers = [cfgS.Figures(k4).panels(2).layers fixedM];
    Fs2 = rn.computeFigure(src, cfgS.figureFor("stacked"), Observation=Tu(1, :));
    hs2 = renderFigure(Fs2, Fs2.spec, fig);
    yl2 = ylim(hs2.axes(2));
    rl2 = findall(hs2.axes(2), 'Tag', 'rate');
    lg = findall(fig, 'Type', 'legend');
    lgs2 = string(lg(1).String);
    check(any(lgs2 == Fs2.panels(2).layers(2).name) && numel(rl2) >= 2 * nGs && yl2(2) > 0, ...
        'a stacked PSTH with a second layer: its mean drawn into the same rows, named in the legend');

    % first-spike latency: a mark on each epoch's first spike (the figure's latencies), on that epoch's tick, whatever the
    % rows' order
    Rfr = Ffs.panels(1).layers(1).R;
    Lfr = Rfr.latency;
    sF = Ffs.spec;
    hF = renderFigure(Ffs, sF, fig);
    [okF, nF, epF] = marksOnTicks(hF.axes(1), Lfr.lat);
    lgF = findall(fig, 'Type', 'legend');
    lgF = string(lgF(1).String);   % before the redraw deletes it
    sF.panels(1).options.rasterByGroup = false;
    sF.panels(1).options.rasterSortOrder = "descending";
    sF.panels(1).options.firstSpike.marker = "square";
    sF.panels(1).options.firstSpike.color = "red";
    sF.panels(1).options.firstSpike.filled = true;
    sF.panels(1).options.firstSpike.size = 7;
    hF2 = renderFigure(Ffs, sF, fig);
    [okF2, nF2] = marksOnTicks(hF2.axes(1), Lfr.lat);
    mk2 = findall(hF2.axes(1), 'Tag', 'firstSpike');
    mk2 = mk2(arrayfun(@(h) any(isfinite(h.XData)), mk2));
    look2 = all(arrayfun(@(h) strcmp(h.Marker, 'square') && h.MarkerSize == 7 && isequal(h.Color, [1 0 0]) ...
        && isequal(h.MarkerFaceColor, [1 0 0]), mk2));
    yAll = cell2mat(arrayfun(@(h) h.YData(:), mk2, 'UniformOutput', false));
    check(okF && okF2 && nF == nnz(isfinite(Lfr.lat)) && nF2 == nF && isequal(sort(epF), find(isfinite(Lfr.lat))) && look2 ...
        && any(lgF == "First spike") && numel(unique(yAll)) == nF, ...
        sprintf(['first-spike marks: one per epoch with a spike in [5 300] ms (%d), at its latency on that epoch''s tick, by ' ...
        'group and time, then descending with the groups mixed; marker, size, color and fill from the options; "First spike" ' ...
        'in the legend'], nF));
    sF.panels(1).options.firstSpike.color = "gray";   % a name validatecolor lacks, which the editor's list offers
    hFg = renderFigure(Ffs, sF, fig);
    mkG = findall(hFg.axes(1), 'Tag', 'firstSpike');
    mkG = mkG(arrayfun(@(h) any(isfinite(h.XData)), mkG));
    check(~isempty(mkG) && all(arrayfun(@(h) isequal(h.Color, [0.5 0.5 0.5]), mkG)), ...
        'first-spike marks in "gray" are gray, not their group''s color');
    sF5 = F5.spec;   % the five blocks: the further blocks' bands (rasterInto's stack mode) carry their own marks
    sF5.panels(1).options.firstSpike = EphysAnalysisConfig.normalizeSection("FirstSpike", struct('enabled', true));
    sF5.latency.maxSec = 0.3;
    F5m = rn.computeFigure(src, sF5, Observation=Tu(1, :));   % the marks read the figure's latencies: computed with them
    hF5 = renderFigure(F5m, sF5, fig);
    want5 = 0;
    for jF = 1:numel(F5m.panels(1).layers)
        RF = F5m.panels(1).layers(jF).R;
        if F5m.panels(1).layers(jF).skip ~= "" || ~isfield(RF, 'raster') || isempty(RF.raster); continue; end
        LF = firstSpikeLatency(RF, MaxSec=0.3);
        want5 = want5 + nnz(isfinite(LF.lat));
    end
    [ok5, n5] = marksOnTicks(hF5.axes(1), []);
    check(ok5 && n5 == want5 && n5 > nF, sprintf(['first-spike marks in a raster of several blocks: every block''s ' ...
        'unit marked on its own ticks (%d marks)'], n5));
    % a PSTH's box plot: prctile's statistics per group, in a band above the traces
    Rfp = Ffs.panels(2).layers(1).R;
    Lfp = Rfp.latency;
    hF = renderFigure(Ffs, Ffs.spec, fig);   % drawn again: the redraws above replaced its axes
    ap = hF.axes(2);
    okB = true;
    nBox = 0;
    for gB = 1:height(Ffs.groups)
        glF = string(Ffs.groups.label(gB));
        vF = Lfp.lat(Lfp.epochGroup == gB);
        vF = vF(isfinite(vF));
        bxF = findall(ap, 'Tag', 'latencyBox', '-function', @(h) string(getappdata(h, 'PlotGroup')) == glF);
        mdF = findall(ap, 'Tag', 'latencyMedian', '-function', @(h) string(getappdata(h, 'PlotGroup')) == glF);
        wkF = findall(ap, 'Tag', 'latencyWhisker', '-function', @(h) string(getappdata(h, 'PlotGroup')) == glF);
        if isempty(vF); okB = okB && isempty(bxF); continue; end
        nBox = nBox + 1;
        qF = prctile(vF, [25 50 75]);
        iqF = qF(3) - qF(1);
        inF = vF >= qF(1) - 1.5 * iqF & vF <= qF(3) + 1.5 * iqF;
        stB = getappdata(bxF, 'LatencyStats');
        okB = okB && isscalar(bxF) && isscalar(mdF) && isscalar(wkF) && max(abs(sort(unique(bxF.XData(:))).' - qF([1 3]))) < 1e-12 ...
            && all(abs(mdF.XData - qF(2)) < 1e-12) && abs(min(wkF.XData) - min(vF(inF))) < 1e-12 && abs(max(wkF.XData) - max(vF(inF))) < 1e-12 ...
            && stB.n == numel(vF) && stB.nEpochs == nnz(Lfp.epochGroup == gB);
    end
    trF = [findall(ap, 'Tag', 'rate'); findall(ap, 'Tag', 'rateFill'); findall(ap, 'Tag', 'sem')];
    yTr = cell2mat(arrayfun(@(h) reshape(h.YData, [], 1), trF, 'UniformOutput', false));
    yTr = yTr(isfinite(yTr));
    bxAll = findall(ap, '-regexp', 'Tag', '^latency');
    yBx = cell2mat(arrayfun(@(h) reshape(h.YData, [], 1), bxAll, 'UniformOutput', false));
    yBx = yBx(isfinite(yBx));
    ylp = ylim(ap);
    check(okB && nBox >= 1 && min(yBx) > max(yTr) && max(yBx) <= ylp(2) && all(ap.YTick < min(yBx)), ...
        sprintf(['a PSTH''s latency box plot: one box per group with a first spike (%d), its box, median and whiskers ' ...
        'prctile''s quartiles and Tukey''s 1.5 IQR, in a band above every trace, the y ticks under it'], nBox));
    % stacked: one box per row, in that row's lane above its PSTH, under the next row up
    hS = renderFigure(FfsS, FfsS.spec, fig);
    aS = hS.axes(2);
    sbS = findall(aS, 'Tag', 'stackBase');
    baseOf = containers.Map(arrayfun(@(h) char(string(getappdata(h, 'PlotGroup'))), sbS, 'UniformOutput', false), ...
        arrayfun(@(h) h.YData(1), sbS, 'UniformOutput', false));
    bases = sort(cell2mat(values(baseOf)));
    okS = true;
    nS = 0;
    for gB = 1:height(FfsS.groups)
        glF = char(string(FfsS.groups.label(gB)));
        bxF = findall(aS, 'Tag', 'latencyBox', '-function', @(h) string(getappdata(h, 'PlotGroup')) == glF);
        if isempty(bxF); continue; end
        nS = nS + 1;
        b0 = baseOf(glF);
        above = bases(bases > b0 + 1e-9);
        trgF = findall(aS, '-regexp', 'Tag', '^(rate|rateFill|sem)$', '-function', @(h) string(getappdata(h, 'PlotGroup')) == glF);
        ygF = cell2mat(arrayfun(@(h) reshape(h.YData, [], 1), trgF, 'UniformOutput', false));
        ygF = ygF(isfinite(ygF));
        okS = okS && isscalar(bxF) && min(bxF.YData) > max(ygF) && (isempty(above) || max(bxF.YData) < min(above));
    end
    check(okS && nS == nBox && numel(sbS) == height(FfsS.groups), sprintf(['a stacked PSTH''s latency boxes: one per row ' ...
        '(%d), each above its own PSTH and under the next row up'], nS));
    % with the y limits: the band stays outside the traces' range in every yLimMode, and the panel's yExtent is the traces'
    okY = true;
    for ym = ["auto" "rows" "fixed" "batch"]
        sY = FfsS.spec;
        sY.panels(2).options.yLimMode = ym;
        sY.panels(2).options.yLim = [0 5];
        hY = renderFigure(FfsS, sY, fig, BatchYLim=struct('id', sY.panels(2).id, 'lim', [0 7], 'n', 2));
        aY = hY.panels(2).axes;
        sbY = findall(aY, 'Tag', 'stackBase');
        for h = reshape(sbY, 1, [])
            glY = string(getappdata(h, 'PlotGroup'));
            mp = getappdata(h, 'StackMap');
            bxY = findall(aY, 'Tag', 'latencyBox', '-function', @(x) string(getappdata(x, 'PlotGroup')) == glY);
            if isempty(bxY); continue; end
            topY = NaN;   % the row's top value on the axis: its range's top in a shared mode, its reach (any group's trace) in auto
            switch ym
                case "fixed", topY = mp(1) + mp(2) * 5;
                case "batch", topY = mp(1) + mp(2) * 7;
                otherwise
                    trY = findall(aY, '-regexp', 'Tag', '^(rate|rateFill|sem)$', '-function', @(x) string(getappdata(x, 'PlotGroup')) == glY);
                    yv = cell2mat(arrayfun(@(x) reshape(x.YData, [], 1), trY, 'UniformOutput', false));
                    topY = max(yv(isfinite(yv)));
            end
            above = sort(arrayfun(@(x) x.YData(1), sbY));
            above = above(above > mp(1) + 1e-9);
            okY = okY && min(bxY.YData) > topY && (isempty(above) || max(bxY.YData) < min(above));
        end
    end
    sO = Ffs.spec;
    sO.panels(2).options.yLimMode = "fixed";
    sO.panels(2).options.yLim = [0 10];
    hO = renderFigure(Ffs, sO, fig);
    bxO = findall(hO.panels(2).axes, '-regexp', 'Tag', '^latency');
    yO = cell2mat(arrayfun(@(h) reshape(h.YData, [], 1), bxO, 'UniformOutput', false));
    eO = figureYExtents(Ffs, setfield(sO, 'panels', setfield(sO.panels, {2}, 'options', ...
        setfield(sO.panels(2).options, 'yLimMode', "batch"))));   %#ok<SFLD>
    hA = renderFigure(Ffs, Ffs.spec, fig);
    check(okY && min(yO(isfinite(yO))) > 10 && isequal(hO.panels(2).yExtent, [0 10]) ...
        && isscalar(eO) && eO.lim(2) < max(ylim(hA.panels(2).axes)), ...
        ['the latency boxes stay outside the traces'' range in every yLimMode (stacked: above each row''s top, under the next ' ...
        'row; overlaid fixed: above yLim), and the panel''s yExtent (a run''s batch range) is the traces'' range, not the band']);
    % rasterSort "latency": the rows by the figure's first-spike latencies, epochs without one last, within the groups
    sL = Ffs.spec;
    sL.panels(1).options.rasterSort = "latency";
    hL = renderFigure(Ffs, sL, fig);
    [okL, nL] = marksOnTicks(hL.axes(1), Lfr.lat);
    oL = struct('rasterSort', "latency", 'rasterSortOrder', "ascending", 'rasterByGroup', true);
    [ordL, nameL] = figEpochOrder(Rfr, oL, 1);
    rowL = zeros(size(ordL)); rowL(ordL) = 1:numel(ordL);
    okRowL = true;   % each mark on its epoch's row in that order
    for h = reshape(findall(hL.axes(1), 'Tag', 'firstSpike'), 1, [])
        eL = reshape(getappdata(h, 'PlotEpochs'), [], 1);
        if ~isempty(eL); okRowL = okRowL && isequal(h.YData(:), rowL(eL)); end
    end
    okOrdL = issorted(Rfr.epochGroup(ordL));
    for gL = reshape(unique(Rfr.epochGroup), 1, [])
        vL = Lfr.lat(ordL(Rfr.epochGroup(ordL) == gL));
        kL = find(isnan(vL), 1);
        okOrdL = okOrdL && issorted(vL(~isnan(vL))) && (isempty(kL) || all(isnan(vL(kL:end))));
    end
    oLd = oL; oLd.rasterSortOrder = "descending"; oLd.rasterByGroup = false;
    [ordD, nameD] = figEpochOrder(Rfr, oLd, 1);
    vD = Lfr.lat(ordD);
    nanD = find(isnan(vD), 1);
    Lw = firstSpikeLatency(Rfr, MinSec=0.1, MaxSec=0.3);   % the latencies move the key
    RfrW = Rfr;
    RfrW.latency = Lw;
    [ordW, ~] = figEpochOrder(RfrW, oL, 1);
    [~, wantW] = sortrows([Rfr.epochGroup(:) Lw.lat(:) (1:numel(ordW)).'], [1 2 3]);
    Rno = rmfield(Rfr, 'latency');   % no latencies: time order, as for any key a result lacks
    ordN = figEpochOrder(Rno, oL, 1);
    [~, wantN] = sort(Rno.epochGroup(:));
    check(okL && okRowL && okOrdL && nL == nnz(isfinite(Lfr.lat)) && nameL == "Epoch (by first-spike latency)" ...
        && issorted(vD(1:(min([nanD numel(vD) + 1]) - 1)), 'descend') && (isempty(nanD) || all(isnan(vD(nanD:end)))) ...
        && nameD == "Epoch (by first-spike latency), descending, groups mixed" && isequal(ordW(:), wantW(:)) ...
        && isequal(ordN(:), wantN(:)), ...
        ['a raster sorted by rasterSort "latency": within each group ascending by the figure''s first-spike latency ' ...
        'with the epochs without one last, the marks on their epochs'' rows; descending with the groups mixed; ' ...
        'other latencies move the key; a result without latencies keeps the time order']);
    % the response onset: a dashed line over the raster's rows (the unit's) and across the PSTH (each group's, in its color)
    sOL = Ffs.spec;
    sOL.panels(1).options.onsetLine = "unit";
    sOL.panels(2).options.onsetLine = "groups";
    sOL.latency.minSec = 0;
    FOL = rn.computeFigure(src, sOL, Observation=Tu(1, :));
    hOL = renderFigure(FOL, sOL, fig);
    OR = FOL.panels(1).layers(1).R.onset;
    OP = FOL.panels(2).layers(1).R.onset;
    lnR = findall(hOL.axes(1), 'Tag', 'latencyOnset');
    lnR = lnR(arrayfun(@(h) all(isfinite(h.XData)), lnR));
    lnP = findall(hOL.axes(2), 'Tag', 'latencyOnset');
    lnP = lnP(arrayfun(@(h) isa(h, 'matlab.graphics.chart.decoration.ConstantLine'), lnP));
    lgO = findall(fig, 'Type', 'legend');
    lgO = string(lgO(1).String);
    gOk = true;
    for h = reshape(lnP, 1, [])
        gl = string(getappdata(h, 'PlotGroup'));
        gi = find(string(FOL.groups.label) == gl, 1);
        gOk = gOk && ~isempty(gi) && abs(h.Value - OP.groupOnset(gi, 1)) < 1e-12;
    end
    nOn = nnz(isfinite(OP.groupOnset(:, 1)));
    check(isequaln(OR.onset, OP.onset) && (isnan(OR.onset) || (isscalar(lnR) && all(abs(lnR.XData - OR.onset) < 1e-12) ...
        && isfield(getappdata(lnR, 'LatencyOnset'), 'onset'))) && numel(lnP) == nOn && gOk && (nOn == 0 || any(lgO == "Response onset")), ...
        sprintf(['the response onset (CUSUM, the figure''s): the unit''s as a line over the raster''s rows (%.4g s), each ' ...
        'group''s across the PSTH at its onset (%d), "Response onset" in the legend'], OR.onset, nOn));
    % the PSTH's trial counts: "n = 24" per group in the plot, in the legend entries, at the rows' right ends, beside a heat map's rows
    nEp = double(Rfp.nEpochs(:));
    glC = string(Ffs.groups.label);
    sC = Ffs.spec;
    sC.panels(2).options.trialCount = "text";
    hC = renderFigure(Ffs, sC, fig);
    txC = findall(hC.panels(2).axes, 'Tag', 'trialCount');
    okTx = numel(txC) == height(Ffs.groups);
    for gC = 1:height(Ffs.groups)
        tC = findall(txC, '-function', @(h) string(getappdata(h, 'PlotGroup')) == glC(gC));
        okTx = okTx && isscalar(tC) && string(tC.String) == "n = " + nEp(gC);
    end
    sC.panels(2).options.trialCount = "legend";
    hC = renderFigure(Ffs, sC, fig);
    lgC = findall(fig, 'Type', 'legend');
    lgC = string(lgC(1).String);
    okLg = isempty(findall(hC.panels(2).axes, 'Tag', 'trialCount')) && all(ismember(glC + " (n = " + nEp + ")", lgC));
    sC = FfsS.spec;
    sC.panels(2).options.trialCount = "text";
    hC = renderFigure(FfsS, sC, fig);
    aC = hC.panels(2).axes;
    txS = findall(aC, 'Tag', 'trialCount');
    okSt = numel(txS) == height(FfsS.groups);
    for gC = 1:height(FfsS.groups)   % at the right end of the group's row, above its baseline
        tC = findall(txS, '-function', @(h) string(getappdata(h, 'PlotGroup')) == string(FfsS.groups.label(gC)));
        bC = findall(aC, 'Tag', 'stackBase', '-function', @(h) string(getappdata(h, 'PlotGroup')) == string(FfsS.groups.label(gC)));
        okSt = okSt && isscalar(tC) && isscalar(bC) && tC.Position(2) > bC.YData(1) ...
            && abs(tC.Position(1) - FfsS.panels(2).layers(1).R.edges(end)) < 1e-9 && strtrim(string(tC.String)) == "n = " + nEp(gC);   % padded by a space
    end
    sC = Ffs.spec;
    sC.panels(2).options.display = "heatmap";
    sC.panels(2).options.trialCount = "text";
    hC = renderFigure(Ffs, sC, fig);
    txH = findall(hC.panels(2).axes, 'Tag', 'trialCount');
    okHt = numel(txH) == height(Ffs.groups) && isequal(sort(arrayfun(@(h) h.Position(2), txH)).', 1:height(Ffs.groups));
    sC.panels(2).options.trialCount = "legend";
    hC = renderFigure(Ffs, sC, fig);
    ylC = string(hC.panels(2).axes.YTickLabel);
    okHl = isempty(findall(hC.panels(2).axes, 'Tag', 'trialCount')) && all(endsWith(ylC(:), ")")) && all(contains(ylC(:), "(n = "));
    check(okTx && okLg && all(nEp > 0), ...
        ['a PSTH''s trialCount: text "n = <trials>" per group, tagged with the group; "legend" appends it to the legend ' ...
        'entries instead']);
    check(okSt, 'a stacked PSTH''s trialCount: the text at the right end of each row, above its baseline');
    check(okHt && okHl, 'a PSTH heat map''s trialCount: the text beside each row (text), or in the row''s label (legend)');
    % a heat map of more than 40 rows still names them by the parameter's values (every ceil(41 / 30) = 2nd), never
    % by MATLAB's row numbers
    F41 = Ffs;
    R41 = F41.panels(2).layers(1).R;
    for f = ["rate" "rateUnsmoothed" "sem"]; R41.(f) = repmat(R41.(f)(:, :, 1), [1 1 41]); end
    R41.err.lo = repmat(R41.err.lo(:, :, 1), [1 1 41]);
    R41.err.hi = repmat(R41.err.hi(:, :, 1), [1 1 41]);
    G41 = R41.groups(ones(41, 1), :);
    G41.index = (1:41).';
    G41.Depth = (101:141).';
    G41.label = string(G41.Depth);
    R41.groups = G41;
    F41.panels(2).layers(1).R = R41;
    s41 = Ffs.spec;
    s41.panels(2).options.display = "heatmap";
    h41 = renderFigure(F41, s41, fig);
    a41 = h41.panels(2).axes;
    check(isequal(a41.YTick, 1:2:41) && isequal(reshape(string(a41.YTickLabel), 1, []), string(101:2:141)), ...
        'a PSTH heat map of 41 rows: a tick every second row, labeled with that row''s value of the parameter');
    % the PSTH's smoothed line: the unsmoothed rates smoothed by the line's own SD, over each group's trace, apart from
    % the histogram's smoothing; a look (nothing computed again); divided as the rates are; stacked, in each row
    sSl = Ffs.spec;
    sSl.panels(2).options.smoothLine = struct('enabled', true, 'smoothSec', 0.03);
    s0 = Ffs.spec;
    s0.panels(2).options.bins.SmoothSec = 0;
    F0 = rn.computeFigure(src, s0, Observation=Tu(1, :));
    R0 = F0.panels(2).layers(1).R;
    dtS = median(diff(Rfp.t));
    finiteLines = @(h) h(arrayfun(@(x) any(isfinite(x.YData(:))), h));   % not the legend's entry
    ofGroup = @(h, gl) findall(h, '-function', @(x) string(getappdata(x, 'PlotGroup')) == gl);
    hS = renderFigure(Ffs, sSl, fig);
    aS = hS.panels(2).axes;
    lnS = finiteLines(findall(aS, 'Tag', 'smoothLine'));
    okN = numel(lnS) == height(Ffs.groups);
    okU = max(abs(Rfp.rateUnsmoothed - R0.rate), [], 'all') < 1e-9 && ~isequaln(Rfp.rate, R0.rate);
    okD = isequaln(figureDataSpec(sSl), figureDataSpec(Ffs.spec));   % (isequaln: a spec holds NaN)
    okV = true;
    for gS = 1:height(Ffs.groups)
        hG = ofGroup(lnS, string(Ffs.groups.label(gS)));
        want = gaussianSmooth(R0.rate(:, 1, gS), 0.03 / dtS);
        okV = okV && isscalar(hG) && max(abs(hG.YData(:) - want)) < 1e-9 && max(abs(hG.XData(:) - Rfp.t(:))) < 1e-12;
    end
    kids = allchild(aS);
    iL = find(ismember(kids, lnS));
    iT = find(arrayfun(@(x) ismember(string(x.Tag), ["rate" "rateFill"]) && any(isfinite(x.YData(:))), kids));
    okO = ~isempty(iT) && ~isempty(iL) && max(iL) < min(iT);   % over the traces: earlier among the children
    lgS = findall(fig, 'Type', 'legend');
    lgS = string(lgS(1).String);
    okL = any(lgS == "Smoothed (SD 30 ms)");
    sSq = sSl;
    sSq.panels(2).options.smoothLine.legend = false;   % the lines drawn, their legend entry left out
    hSq = renderFigure(Ffs, sSq, fig);
    lgQ = findall(fig, 'Type', 'legend');
    lgQ = string(lgQ(1).String);
    okL = okL && ~any(startsWith(lgQ, "Smoothed")) && numel(finiteLines(findall(hSq.panels(2).axes, 'Tag', 'smoothLine'))) == numel(lnS);
    okSl = okN && okU && okD && okV && okO && okL;
    sSn = sSl;
    sSn.panels(2).options.normalize = "unitPeak";
    hSn = renderFigure(Ffs, sSn, fig);
    hG = ofGroup(finiteLines(findall(hSn.panels(2).axes, 'Tag', 'smoothLine')), string(Ffs.groups.label(1)));
    want = gaussianSmooth(Rfp.rateUnsmoothed(:, 1, 1), 0.03 / dtS) / max(abs(Rfp.rate), [], 'all');
    okSn = isscalar(hG) && max(abs(hG.YData(:) - want)) < 1e-9;
    sSs = FfsS.spec;
    sSs.panels(2).options.smoothLine = struct('enabled', true, 'smoothSec', 0.03);
    hSs = renderFigure(FfsS, sSs, fig);
    aSs = hSs.panels(2).axes;
    lnSs = finiteLines(findall(aSs, 'Tag', 'smoothLine'));
    yyaxis(aSs, 'left');
    ylSs = ylim(aSs);
    okSs = numel(lnSs) == height(FfsS.groups);
    for gS = 1:height(FfsS.groups)   % in the group's row: from its baseline up, inside the axes
        glS = string(FfsS.groups.label(gS));
        hG = ofGroup(lnSs, glS);
        bG = findall(aSs, 'Tag', 'stackBase', '-function', @(x) string(getappdata(x, 'PlotGroup')) == glS);
        okSs = okSs && isscalar(hG) && isscalar(bG) && min(hG.YData) >= bG.YData(1) - 1e-9 && max(hG.YData) <= ylSs(2) + 1e-9;
    end
    sSh = sSl;
    sSh.panels(2).options.display = "heatmap";
    hSh = renderFigure(Ffs, sSh, fig);
    Fno = Ffs;
    Fno.panels(2).layers(1).R = rmfield(Fno.panels(2).layers(1).R, 'rateUnsmoothed');
    hNo = renderFigure(Fno, sSl, fig);
    ntNo = "";
    ntNo = ntNo + " " + signText(hNo.panels(2).axes);
    okSh = isempty(findall(hSh.panels(2).axes, 'Tag', 'smoothLine')) ...
        && isempty(finiteLines(findall(hNo.panels(2).axes, 'Tag', 'smoothLine'))) && any(contains(ntNo, "no smoothed line"));
    check(okSl, sprintf(['a PSTH''s smoothed line: each group''s unsmoothed rates (spikePSTH''s rateUnsmoothed, the same ' ...
        'as with SmoothSec 0) smoothed by its own SD, over every trace, "Smoothed (SD 30 ms)" in the legend; a look alone ' ...
        '(lines %d, unsmoothed %d, data spec %d, values %d, on top %d, legend %d)'], okN, okU, okD, okV, okO, okL));
    check(okSn, 'a PSTH''s smoothed line is divided as the rates are (normalize unitPeak)');
    check(okSs, 'a stacked PSTH''s smoothed line: one per row, from the row''s baseline, inside the axes');
    sPk = FfsS.spec;
    sPk.panels(2).options.normalize = "unitPeak";
    hPk = renderFigure(FfsS, sPk, fig);
    aPk = hPk.panels(2).axes;
    yyaxis(aPk, 'right');
    check(string(aPk.YLabel.String) == "Peak (" + Rfp.units + ")", ...
        'a stacked, normalized PSTH of a unit: its right axis holds the raw peak rates, named by the rates'' unit');
    check(okSh, 'no smoothed line on a PSTH heat map; a result without rateUnsmoothed draws none and says so');
    ha = renderFigure(Fau, Fau.spec, fig);
    aa = ha.axes(2);
    check(isscalar(findall(aa, 'Tag', 'chanceLine')) && isequal(ylim(aa), [0 1]) && ~isempty(findall(aa, '-regexp', 'Tag', '^rate(Fill)?$')) ...
        && (Lau.R.auroc.cutoff == "none" || (isscalar(findall(aa, 'Tag', 'modWindow')) && isscalar(findall(aa, 'Tag', 'modMarks')))) ...
        && string(aa.YLabel.String) == "auROC", ...
        'an auROC PSTH: on 0-1 from the chance line at 0.5, the modulation window shaded and the unit''s calls marked');
    if Lau.R.auroc.cutoff ~= "none"
        mk = string(findall(aa, 'Tag', 'modMarks').String);
        mk = strtrim(split(regexprep(mk, '\\color\[rgb\]\{[^}]*\}', ''), "  "));
        dirs = Lau.R.auroc.direction(1, :);
        want = repmat("-", 1, numel(dirs));
        want(dirs == "increase") = "\uparrow";
        want(dirs == "decrease") = "\downarrow";
        want(dirs == "none") = "n.s.";
        check(isequal(reshape(mk, 1, []), want), ...
            'an auROC PSTH''s marks: per trial group the unit''s call, an up or down arrow or n.s., in the group''s color');
    end
    acA = figureAurocCalls(Fau);
    capA = figureCaption(cfg.figureFor("auroc"), Tu(1, :), Dataset="d1", Auroc={acA});
    capCalls = "units called over [0 0.5] s by the 95% CI cutoff";
    check(isstruct(acA) && acA.cutoff == Lau.R.auroc.cutoff && acA.nUnits == Lau.R.auroc.nUnits ...
        && contains(capA, "auROC against the baseline [-0.2 0] s, from the PSTH's bins in 100 ms windows, tiled") ...
        && (acA.cutoff == "none" || (contains(capA, capCalls) && contains(capA, sprintf("(of %d units)", acA.nUnits)))) ...
        && ~contains(figureCaption(cfg.figureFor("rp"), Tu(1, :)), "auROC"), ...
        'an auROC figure''s caption: how the auROC is made, and with the calls (figureAurocCalls) what the cutoff called');
    % one figure per trial group: a unit tested on two pages is one unit; pages that repeat a fixed layer's units count them once
    sFx = cfg.figureFor("auroc");
    sFx.panels(2).options.auroc.cutoff = "fixed";
    cA = acA;
    cA.labels = "A"; cA.nIncrease = 1; cA.nDecrease = 0; cA.nUnits = 1; cA.pool = "unit 1";
    cB = cA; cB.labels = "B"; cB.nIncrease = 0; cB.nDecrease = 1;
    cA2 = cA; cA2.pool = "unit 2";
    cB2 = cB; cB2.pool = "unit 2"; cB2.nDecrease = 0;
    capPg = figureCaption(sFx, Tu, Auroc={cA, cB, cA2, cB2});
    cF = cA; cF.labels = ["A"; "B"]; cF.nIncrease = [2; 1]; cF.nDecrease = [0; 1]; cF.nUnits = 5; cF.pool = "fixed 2.1";
    capFx = figureCaption(sFx, Tu, Auroc={cF, cF, cF});
    check(acA.pool == "unit " + Tu.unitId(1) && contains(capPg, "A 2 up, 0 down; B 0 up, 1 down (of 2 units)") ...
        && contains(capFx, "A 2 up, 0 down; B 1 up, 1 down (of 5 units)"), ...
        "an auROC caption counts each unit once over the trial groups' pages, and a fixed layer's units once: " + capPg + " / " + capFx);
    if acA.cutoff ~= "none"
        fShuf = cfg.figureFor("auroc");
        for k = 1:numel(fShuf.panels)
            if isfield(fShuf.panels(k).options, 'auroc'); fShuf.panels(k).options.auroc.cutoff = "shuffle"; end
        end
        acS = acA;
        [acS.cutoff] = deal("shuffle");
        [acS.cutoffValue] = deal(0.123);
        capS = figureCaption(fShuf, Tu(1, :), Dataset="d1", Auroc={acS});
        check(contains(capS, "units called over [0 0.5] s by the shuffle cutoff (+/-0.123, the 95% quantile of the shuffled modulation)"), ...
            'the caption words the shuffle cutoff: its value and the quantile of the shuffled modulation');
    end
    fau2 =cfg.Figures(cfg.figureIndex("auroc"));
    fau2.id = "aurocStack";
    fau2.panels(2).options.stack = "groups";
    cfgA = cfg.addFigure(fau2);
    wa1 = warning('off', 'aurocCall:NoCutoff');
    wa2 = warning('off', 'aurocCall:WideCutoff');
    Fas = rn.computeFigure(src, cfgA.figureFor("aurocStack"), Observation=Tu(1, :));
    warning(wa2); warning(wa1);
    hAs = renderFigure(Fas, Fas.spec, fig);
    check(numel(findall(hAs.axes(2), 'Tag', 'stackBase')) == nGs && numel(hAs.axes(2).YAxis) == 2, 'an auROC PSTH can be stacked too');
    % a PSTH drawn as a heat map (display "heatmap"): a row per trial group, colored on the unit's own range
    sh = F1.spec;
    sh.panels(2).options.display = "heatmap";
    hh = renderFigure(F1, sh, fig);
    ah = hh.axes(2);
    imh = findall(ah, 'Type', 'image');
    Rh = F1.panels(2).layers(1).R;
    nGh = height(Rh.groups);
    Mh = reshape(Rh.rate(:, 1, :), [], nGh).';
    cl1 = [min(Mh, [], 'all') max(Mh, [], 'all')];
    [rlh, rnh] = rowLabels(Rh);
    cbh = ah.Colorbar;
    Ch = PlotAesthetics.components(hh.layout);
    check(nGh >= 2 && isscalar(imh) && isequaln(imh.CData, Mh) && isequal(reshape(imh.XData([1 end]), [], 1), reshape(Rh.t([1 end]), [], 1)) && strcmp(ah.YDir, 'reverse') ...
        && isequal(ah.YTick, 1:nGh) && isequal(reshape(string(ah.YTickLabel), 1, []), reshape(rlh(1:nGh), 1, [])) ...
        && string(ah.YLabel.String) == rnh && rnh == "Depth" && isequal(clim(ah), cl1) && ~isempty(cbh) ...
        && string(cbh.Label.String) == Rh.units && string(cbh.Location) == "east" && isempty(findall(ah, '-regexp', 'Tag', '^rate(Fill)?$')) ...
        && isscalar(findall(ah, 'Tag', 'zeroLine')) && isequal(xlim(ah), [F1.spec.window.pre F1.spec.window.post]) ...
        && all(Ch.Role ~= "") && all(ismember(Ch.Role, roles)), ...
        sprintf(['a PSTH as a heat map: one image, a row per trial group (%d) in order, the first on top, labeled with ' ...
        'Depth''s values; colored on the unit''s own range, its color bar in %s inside the axes (a raster shares its column); ' ...
        'every part a known role'], nGh, Rh.units));
    F1b = rn.computeFigure(src, spec, Observation=Tu(2, :));
    hh2 = renderFigure(F1b, sh, fig);
    Mh2 = reshape(F1b.panels(2).layers(1).R.rate(:, 1, :), [], nGh).';
    cl2 = [min(Mh2, [], 'all') max(Mh2, [], 'all')];
    check(isequal(clim(hh2.axes(2)), cl2) && ~isequal(cl1, cl2), sprintf(['two units with other rates each fill their own color ' ...
        'range: [%.3g %.3g] and [%.3g %.3g], never one scale across units'], cl1, cl2));
    sc2 = sh;
    sc2.panels(2).options.colormap = "gray";
    sc2.panels(2).options.cLim = [0 5];
    hc2 = renderFigure(F1, sc2, fig);
    cl3 = clim(hc2.axes(2));
    cm3 = hc2.axes(2).Colormap;
    sc3 = sh;
    sc3.panels(2).options.colormap = "noSuchColormap";
    hc3 = renderFigure(F1, sc3, fig);
    check(isequal(cl3, [0 5]) && isequal(cm3, gray(256)) && ~isequal(hc3.axes(2).Colormap, gray(256)) ...
        && size(hc3.axes(2).Colormap, 2) == 3, 'a PSTH heat map''s colormap and color limits are honored; a name that is no colormap takes the design''s');
    sc4 = sh;
    sc4.panels(2).options.cLim = "0 max";
    cl4 = clim(renderFigure(F1, sc4, fig).axes(2));
    sc4.panels(2).options.cLim = "10%max 90%max";
    cl5 = clim(renderFigure(F1, sc4, fig).axes(2));
    sc4.panels(2).options.cLim = "max min";
    cl6 = clim(renderFigure(F1, sc4, fig).axes(2));
    sc4.panels(2).options.cLim = "0 max";
    cl7 = clim(renderFigure(F1b, sc4, fig).axes(2));
    check(isequal(cl4, [0 cl1(2)]) && isequal(cl5, [0.1 0.9] * cl1(2)) && isequal(cl6, cl1) && isequal(cl7, [0 cl2(2)]), ...
        sprintf(['a PSTH heat map''s color limits from its data: "0 max" [0 %.3g] (another unit: [0 %.3g]), "10%%max 90%%max", ' ...
        'and "max min" (not ascending) its automatic range'], cl1(2), cl2(2)));
    ex = exportFigure(fig, string(tempname), Format=["png" "svg"]);
    check(numel(ex) == 2 && all(isfile(ex)), 'a PSTH heat map exports (PNG, SVG)');
    for f = reshape(ex(isfile(ex)), 1, []); delete(f); end
    st2 = sh;
    st2.panels(2).options.display = "trace";
    ht2 = renderFigure(F1, st2, fig);
    check(isempty(findall(ht2.axes(2), 'Type', 'image')) && ~isempty(findall(ht2.axes(2), '-regexp', 'Tag', '^rate(Fill)?$')) ...
        && isempty(ht2.axes(2).Colorbar), 'display back to "trace": the PSTH''s bars, no image or color bar');
    sm = Fs2.spec;
    sm.panels(2).options.display = "heatmap";   % stack stays ticked: not used by a heat map
    hm2 = renderFigure(Fs2, sm, fig);
    im2 = findall(hm2.axes(2), 'Type', 'image');
    nt2 = signsIn(hm2.axes(2));
    check(isscalar(im2) && isequaln(im2.CData, reshape(Fs2.panels(2).layers(1).R.rate(:, 1, :), [], nGs).') && isscalar(nt2) ...
        && contains(signText(hm2.axes(2)), "not in the heat map") && contains(signText(hm2.axes(2)), Fs2.panels(2).layers(2).name) ...
        && isempty(findall(hm2.axes(2), 'Tag', 'stackBase')), ...
        'a PSTH heat map of two layers draws the first item; the other is noted at the bottom left; stack is not used');
    sa2 = Fau.spec;
    sa2.panels(2).options.display = "heatmap";
    hA2 = renderFigure(Fau, sa2, fig);
    aA2 = hA2.axes(2);
    mw2 = findall(aA2, 'Tag', 'modWindow');
    check(isequal(clim(aA2), [0 1]) && isempty(findall(aA2, 'Type', 'constantregion')) && string(aA2.Colorbar.Label.String) == "auROC" ...
        && (Lau.R.auroc.cutoff == "none" || (isscalar(mw2) && isa(mw2, 'matlab.graphics.primitive.Line') ...
        && isequal(mw2.XData(:), Lau.R.auroc.modulationWindow(:)))), ...
        'an auROC PSTH as a heat map: on 0-1, the modulation window a bar over the image (a line, not an xregion)');
    fhm = cfg.Figures(cfg.figureIndex("hm"));
    fhm.id = "hmAuroc";
    fhm.panels(1).options.baseline = struct('Mode', "auroc", 'Window', [-0.2 0]);
    fhm.panels(1).options.order = "modulation";
    cfgH = cfg.addFigure(fhm);
    wa1 = warning('off', 'aurocCall:NoCutoff');
    wa2 = warning('off', 'aurocCall:WideCutoff');
    Fha = rn.computeFigure(src, cfgH.figureFor("hmAuroc"));
    warning(wa2); warning(wa1);
    feA = figure('Visible', 'off', 'Position', [100 100 700 800]);   % its own: fe1 must start without an editor below
    hha = renderFigure(Fha, Fha.spec, feA, Editable=true);
    ctxA = getappdata(feA, PlotAesthetics.ContextKey);
    im = findall(hha.axes(1), 'Type', 'image');
    check(isfield(Fha.panels(1).layers(1).R, 'auroc') && isscalar(im) && isequal(clim(hha.axes(1)), [0 1]) && ctxA.mapField == "diverging", ...
        'a heat map of auROCs: on 0-1, its group''s calls kept (figSliceGroup), the editor''s colormap diverging');
    delete(feA);
    hrt = renderFigure(Frt, Frt.spec, fig);
    art = hrt.axes(1);
    bars = findall(art, 'Tag', 'bar');
    check(numel(bars) == height(Frt.groups) && isequal(art.XTick, 1:height(Frt.groups)) && string(art.XLabel.String) == "Depth" ...
        && string(art.YLabel.String) == Lrt.R.units && ~isempty(findall(art, 'Tag', 'errorBar')), ...
        'a rate panel: a bar per trial group along x (named by Depth), with error bars, the rate''s unit on y');
    hr3 = renderFigure(Frt3, Frt3.spec, fig);
    lg = findall(fig, 'Type', 'legend');
    lgr = string(lg(1).String);
    check(numel(findall(hr3.axes(1), 'Tag', 'box')) >= 2 && any(lgr == Frt3.panels(1).layers(2).name) ...
        && any(lgr == Frt3.panels(1).layers(1).name), 'a rate panel of two layers: boxes side by side, each layer in the legend');
    ar3 = hr3.axes(1);
    wb = findall(ar3, 'Tag', 'waveBox');
    wm = findall(ar3, 'Tag', 'waveMean');
    W3 = Frt3.panels(1).layers(1).R.waveforms;
    nIn = nnz(W3.timeMs{1} >= -0.5 & W3.timeMs{1} <= 1);
    check(isscalar(wb) && isscalar(wm) && abs(max(wb.XData) - min(wb.XData) - 0.5 * diff(ar3.XLim)) < 1e-9 ...
        && abs(max(wb.YData) - min(wb.YData) - 0.25 * diff(ar3.YLim)) < 1e-9 && abs(min(wb.XData) - ar3.XLim(1) - 0.03 * diff(ar3.XLim)) < 1e-9 ...
        && abs(min(wb.YData) - ar3.YLim(1) - 0.03 * diff(ar3.YLim)) < 1e-9 && numel(wm.XData) == nIn, ...
        'a rate panel''s waveform inset: the first unit''s, south-west, 1.5 x a third wide and 0.75 x a third high, the samples of [-0.5 1] ms');
    fpts = Frt; fpts.spec.panels(1).options.display = "points";
    hpt = renderFigure(fpts, fpts.spec, fig);
    check(~isempty(findall(hpt.axes(1), 'Tag', 'points')) && ~isempty(findall(hpt.axes(1), 'Tag', 'meanBar')), ...
        'a rate panel''s points display: each epoch a dot over its mean''s bar');
    htc = renderFigure(Ftc, Ftc.spec, fig);
    atc = htc.axes(1);
    cv = findall(atc, 'Tag', 'curve');
    check(isscalar(cv) && isequal(cv.XData(:), double(Ltc.R.x(:))) && string(atc.XLabel.String) == "Depth" ...
        && string(atc.YLabel.String) == Ltc.R.units, 'a tuning panel: the curve over Depth''s values, labeled');
    htc2 = renderFigure(Ftc2, Ftc2.spec, fig);
    cv2 = findall(htc2.axes(1), 'Tag', 'curve');
    check(numel(cv2) == height(Lt2.R.groups) && ~isempty(findall(htc2.axes(1), 'Tag', 'waveMean')), ...
        sprintf('a tuning panel with a series: %d curves, and the unit''s waveform inset', numel(cv2)));
    hwp = renderFigure(Fwp, Fwp.spec, fig);
    awp = hwp.axes(1);
    ring = findall(awp, 'Tag', 'unitDots');
    check(~isempty(findall(awp, 'Tag', 'waveMean')) && startsWith(string(awp.XLabel.String), "x (") ...
        && (isscalar(ring) || ~all(isfinite(Tu.meta{2}.y))), ...
        'a waveforms panel in the probe layout: the units at their places, the observed unit framed');
    Fwx = Fwp;   % the ring layer made a detected one naming a sorted unit's id: its id is a channel, not that unit
    Fwx.panels(1).layers(2).source = "detected";
    Fwx.panels(1).layers(2).R.source = "detected";
    hwx = renderFigure(Fwx, Fwx.spec, fig);
    fwd = cfg.Figures(cfg.figureIndex("wfprobe"));
    fwd.id = "wfprobeDet";
    fwd.panels(1).layers(2).source = "detected";
    cfgD = cfg.addFigure(fwd);
    wsw = warning('off', 'unitWaveforms:Templates');
    wsn = warning('off', 'unitWaveforms:NoWaveforms');
    Fwd = rn.computeFigure(src, cfgD.figureFor("wfprobeDet"), Observation=Tu(2, :));
    warning(wsn); warning(wsw);
    hwd = renderFigure(Fwd, Fwd.spec, fig);
    check(ismember(Tu.unitId(2), Fwx.panels(1).layers(2).R.meta.unitId) && isempty(findall(hwx.axes(1), 'Tag', 'unitDots')) ...
        && Fwd.panels(1).layers(2).skip == "" && Fwd.panels(1).layers(2).R.source == "detected" ...
        && isempty(findall(hwd.axes(1), 'Tag', 'unitDots')), ...
        'a probe layout of sorted units rings nothing a detected layer names (its unit ids are channels)');

    % editing, OnRemember and redraw
    remembered = [];
    renderFigure(F1, F1.spec, fe1);
    noCtx = ~isappdata(fe1, PlotAesthetics.ContextKey);
    hE = renderFigure(F1, F1.spec, fe1, Editable=true, OnRemember=@remember);
    ctx = getappdata(fe1, PlotAesthetics.ContextKey);
    menus = findall(fe1, 'Type', 'uicontextmenu', 'Tag', PlotAesthetics.MenuTag);
    check(noCtx && isstruct(ctx) && ctx.kind == "figure" && ctx.id == "rp" && isequal(ctx.root, hE.layout) && isequal(ctx.target, fe1) ...
        && ~isempty(menus) && ctx.mapField == "" && isempty(ctx.plotRules) && isa(ctx.redraw, 'function_handle'), ...
        sprintf('Editable=true installs the aesthetics editor (%d context menus, context kind "figure"); "auto" in an invisible figure does not', numel(menus)));
    rules = PlotAesthetics.normalizeRules(struct('role', "rasterTicks", 'group', "", 'property', "LineWidth", 'value', 2));
    ctx.onRemember(rules);
    ctx.redraw(rules);
    ctx2 = getappdata(fe1, PlotAesthetics.ContextKey);
    tk = findall(fe1, 'Tag', 'rasterTicks');
    check(isequaln(remembered, rules) && isequaln(ctx2.plotRules, rules) && ~isvalid(hE.axes(1)) && ~isempty(tk) && all([tk.LineWidth] == 2), ...
        'OnRemember receives the rules; the context''s redraw draws the figure again with them as its own aesthetics');
    renderFigure(Fh, Fh.spec, fe1, Editable=true);
    ctxH = getappdata(fe1, PlotAesthetics.ContextKey);
    renderFigure(Fcm, Fcm.spec, fe1, Editable=true);
    ctxC = getappdata(fe1, PlotAesthetics.ContextKey);
    check(ctxH.mapField == "heat" && ctxC.mapField == "diverging", 'the editor''s colormap: "heat" for a heat map, "diverging" for a correlation map');

    % Reuse: an edit of one panel draws that panel again, the others kept; the figure as a whole drawing makes it
    drawTargets();
    delete(ufig.Children);
    pA = uipanel(ufig, 'Units', 'pixels', 'Position', [1 1 690 790], 'BorderType', 'none');
    pB = uipanel(ufig, 'Units', 'pixels', 'Position', [1 1 690 790], 'BorderType', 'none', 'Visible', 'off');
    s3 = F3.spec;
    renderFigure(F3, s3, pA, Reuse=true, Editable=true, DataTips=true);
    D0 = getappdata(pA, 'FigureDrawing');
    m0 = D0.axes(1).ContextMenu;
    s3b = s3;
    s3b.panels(2).options.histStyle = "line";   % the PSTH's look
    s3b.panels(3).title = "Signals";            % the continuous panel's title
    hR = renderFigure(F3, s3b, pA, Reuse=true, Editable=true, DataTips=true);
    D1 = getappdata(pA, 'FigureDrawing');
    renderFigure(F3, s3b, pB, Editable=true, DataTips=true);
    drawnow;
    [same1, why1] = sameDrawing(pA, pB);
    keptR = D1.axes(1) == D0.axes(1) && ~any(D1.axes(2:3) == D0.axes(2:3));
    tipsR = ~isempty(findall(D1.axes(2), '-function', @(o) isappdata(o, FigureDataTips.InfoKey)));
    check(keptR && same1 && isequal(D1.axes(1).ContextMenu, m0) && tipsR && isequal(hR.axes, D1.axes) && figTitle(hR) == hR.title, ...
        sprintf(['renderFigure Reuse: an edit of two panels draws those again and keeps the raster (its menu too), the drawing ' ...
        'the same as a whole one (%s)'], why1));
    s3c = s3b;
    s3c.title = "Own title";   % a title of the figure's own: the top-left panel names the observation, every panel is drawn
    renderFigure(F3, s3c, pA, Reuse=true);
    D2 = getappdata(pA, 'FigureDrawing');
    renderFigure(F3, s3c, pB);
    drawnow;
    [same2, why2] = sameDrawing(pA, pB);
    renderFigure(F3, s3c, pA);   % without Reuse: nothing kept for next time
    check(~any(D2.axes == D1.axes) && same2 && ~isappdata(pA, 'FigureDrawing'), ...
        sprintf('a change that reaches every panel (a title of the figure''s own) draws them all; a drawing without Reuse keeps nothing (%s)', why2));
    % Reuse, text alone: new label, panel title and figure title texts set on what is drawn (inPlace), the drawing a whole one's
    renderFigure(F3, s3c, pA, Reuse=true, Editable=true, DataTips=true);
    D3 = getappdata(pA, 'FigureDrawing');
    s3d = s3c;
    s3d.panels(2).yLabel = "Firing (Hz)";   % the PSTH's y label: its own text over the type's
    s3d.panels(3).xLabel = "Lag (s)";       % the stack's time label, at its bottom
    s3d.panels(1).xLabel = "Hidden";        % the raster's, which the stack hides: kept, nothing shown
    s3d.panels(3).title = "LFP and AUX";    % a panel title of its own, before and after
    s3d.title = "Own title, again";         % the figure's own title, before and after
    [hI, howI] = renderFigure(F3, s3d, pA, Reuse=true, Editable=true, DataTips=true);
    DI = getappdata(pA, 'FigureDrawing');
    ctxI = getappdata(pA, PlotAesthetics.ContextKey);
    renderFigure(F3, s3d, pB, Editable=true, DataTips=true);
    drawnow;
    [sameI, whyI] = sameDrawing(pA, pB);
    [textI, whyT] = sameTexts(pA, pB);
    rI = findall(DI.axes(2), '-regexp', 'Tag', '^(rate|rateFill)$');
    rI = rI(arrayfun(@(o) ~all(isnan(o.XData(:))), rI));
    LrI = strings(0, 1);
    if ~isempty(rI); LrI = FigureDataTips.tipText(rI(1), 2); end
    check(howI == "inplace" && isequal(DI.axes, D3.axes) && isequal(DI.title, D3.title) && sameI && textI ...
        && string(DI.axes(3).XLabel.String) == "Lag (s)" && string(DI.axes(2).YLabel.String) == "Firing (Hz)" ...
        && strjoin(string(DI.axes(1).XLabel.String), "") == "" && string(DI.axes(3).Title.String) == "LFP and AUX" ...
        && figTitle(hI) == "Own title, again" && hI.title == "Own title, again" && isequal(hI.axes, DI.axes) ...
        && isequaln(DI.spec, s3d) && ctxI.title == hI.title && any(startsWith(LrI, "Firing: ")), ...
        sprintf(['renderFigure Reuse, text alone (labels, a panel title, the figure title): set on the axes drawn (inPlace), ' ...
        'nothing drawn again, the drawing a whole one''s (%s; texts: %s); the PSTH''s data tips name the new quantity; ' ...
        'the editor''s context takes the new spec'], whyI, whyT));
    s3e = s3d;
    s3e.panels(2).yLabel = "Rate";
    s3e.panels(2).ySide = "right";   % a side: the place keys change, so it is drawn
    [hN, howN] = renderFigure(F3, s3e, pA, InPlaceOnly=true, Editable=true, DataTips=true);
    DN = getappdata(pA, 'FigureDrawing');
    keptN = isempty(hN) && howN == "" && isequal(DN.axes, DI.axes) && string(DN.axes(2).YLabel.String) == "Firing (Hz)";
    [~, howE] = renderFigure(F3, s3e, pA, Reuse=true, Editable=true, DataTips=true);
    DE = getappdata(pA, 'FigureDrawing');
    s3f = s3d;
    s3f.panels(3).title = "";   % back to no title of its own: not set in place
    renderFigure(F3, s3d, pB, Reuse=true);
    [~, howF] = renderFigure(F3, s3f, pB, Reuse=true);
    check(keptN && howE == "drawn" && ~isequal(DE.axes, DI.axes) && strcmp(DE.axes(2).YAxisLocation, 'right') ...
        && string(DE.axes(2).YLabel.String) == "Rate" && howF == "drawn", ...
        ['InPlaceOnly with an edit that is not text alone (a side) draws nothing and says so; Reuse draws it; a title ' ...
        'that goes back to none is drawn']);
    renderFigure(F3, s3c, pA, Reuse=true, Scale=0.7);   % drawn at a scale (the app's preview): the text set, every size left scaled
    DS = getappdata(pA, 'FigureDrawing');
    [~, howS] = renderFigure(F3, s3d, pA, Reuse=true, Scale=0.7);
    renderFigure(F3, s3d, pB, Scale=0.7);
    drawnow;
    [sameS, whyS] = sameDrawing(pA, pB);
    [textS, whyTS] = sameTexts(pA, pB);
    check(howS == "inplace" && isequal(getappdata(pA, 'FigureDrawing').axes, DS.axes) && sameS && textS ...
        && isequal(drawnSizes(pA), drawnSizes(pB)), ...
        sprintf('drawn at Scale 0.7, a text edit is set in place too: the drawing, its texts and every size a whole one''s at that scale (%s; texts: %s)', ...
        whyS, whyTS));
    % Reuse, places alone: new rects or a new layout laid out again on what is drawn (inPlace); a move that changes which
    % panels touch which is drawn
    renderFigure(F3, s3, pA, Reuse=true);
    DP = getappdata(pA, 'FigureDrawing');
    lnP = allchild(DP.axes(2));   % what the PSTH drew (bars, band, lines)
    s3g = s3;
    s3g.panels(1).rect = [0 0.4 1 0.6];
    s3g.panels(2).rect = [0 0.25 1 0.15];   % the raster taller, the PSTH thinner: still a flush stack
    [~, howG] = renderFigure(F3, s3g, pA, Reuse=true);
    DG = getappdata(pA, 'FigureDrawing');
    RG = getappdata(pA, 'FigureLayoutResult');
    rG = figureBox(DG.axes(1), ufig);
    qG = figureBox(DG.axes(2), ufig);
    check(howG == "inplace" && isequal(DG.axes, DP.axes) && ~isempty(lnP) && all(isvalid(lnP)) && isequaln(DG.spec, s3g) ...
        && abs(rG(2) - qG(2) - qG(4)) < 0.5 && rG(4) > 3 * qG(4) && isempty(DG.axes(1).XTickLabel) ...
        && abs(RG.panels(1).outer(4) / RG.page(4) - 0.6) < 1e-9, ...
        sprintf(['renderFigure Reuse, new rects alone: laid out again on the axes drawn (inPlace: "%s"), the PSTH''s %d parts ' ...
        'kept, the stack flush (a raster %.0f px high over a PSTH of %.0f)'], howG, numel(lnP), rG(4), qG(4)));
    % PlaceMoved: the panel moved alone laid out (the others' last measures), where the whole layout puts every panel
    s3m = s3g;
    s3m.panels(2).rect = [0 0.25 0.8 0.15];   % the PSTH narrower: the stack as it was
    axAll = @() [DG.parts{:}];
    [~, howM] = renderFigure(F3, s3m, pA, InPlaceOnly=true, PlaceMoved=true);
    posM = cell2mat(get(axAll(), 'Position'));
    RM = getappdata(pA, 'FigureLayoutResult');
    renderFigure(F3, s3g, pA, InPlaceOnly=true);
    [~, howW] = renderFigure(F3, s3m, pA, InPlaceOnly=true);   % the whole layout, from where the drawing starts
    posW = cell2mat(get(axAll(), 'Position'));
    RW = getappdata(pA, 'FigureLayoutResult');
    check(howM == "inplace" && howW == "inplace" && max(abs(posM - posW), [], 'all') < 1 ...
        && isequal(RM.ids, RW.ids) && max(abs(RM.panels(2).box - RW.panels(2).box)) < 1 && isequal(RM.rects, RW.rects), ...
        sprintf(['renderFigure InPlaceOnly with PlaceMoved: the PSTH narrowed is laid out alone, every axes where the whole ' ...
        'layout puts it (%.2f px apart at most) and the layout result alike'], max(abs(posM - posW), [], 'all')));
    % RectsOnly: the caller's word that only rects changed; the same places, and nothing done when the stack changes
    renderFigure(F3, s3g, pA, InPlaceOnly=true);
    [~, howR] = renderFigure(F3, s3m, pA, InPlaceOnly=true, RectsOnly=true);
    posR = cell2mat(get(axAll(), 'Position'));
    DR = getappdata(pA, 'FigureDrawing');
    s3x = s3m;
    s3x.panels(1).rect = [0 0.45 1 0.55];   % the raster lifted off the PSTH: its time labels would change
    [hX, howX] = renderFigure(F3, s3x, pA, InPlaceOnly=true, RectsOnly=true);
    check(howR == "inplace" && max(abs(posR - posW), [], 'all') < 1 && isequal(DR.spec.panels(2).rect, s3m.panels(2).rect) ...
        && howX == "" && isempty(hX) && isequal(cell2mat(get(axAll(), 'Position')), posR), ...
        sprintf(['renderFigure RectsOnly: the PSTH narrowed laid out as PlaceMoved lays it out (%.2f px apart), the drawing ' ...
        'recording its rect; a move that breaks the stack does nothing ("%s")'], max(abs(posR - posW), [], 'all'), howX));
    renderFigure(F3, s3g, pA, InPlaceOnly=true);
    s3h = s3g;
    s3h.layout.padding = 0.6;
    [~, howH] = renderFigure(F3, s3h, pA, Reuse=true);
    RH = getappdata(pA, 'FigureLayoutResult');
    s3k = s3h;
    s3k.layout.boxesMean = "outer";
    [~, howK] = renderFigure(F3, s3k, pA, Reuse=true);
    check(howH == "inplace" && howK == "inplace" && isequal(getappdata(pA, 'FigureDrawing').axes, DP.axes) ...
        && RH.panels(2).nudged(1) - RG.panels(2).nudged(1) > 10, ...
        sprintf(['a new padding, then boxesMean "outer", laid out in place too: the labeled sides move in by the extra ' ...
        'padding (%.1f px more)'], RH.panels(2).nudged(1) - RG.panels(2).nudged(1)));
    s3j = s3g;
    s3j.panels(1).rect = [0 0.45 1 0.55];   % the raster lifted off the PSTH: a gap, so it tells its own time
    [~, howJ] = renderFigure(F3, s3j, pA, Reuse=true);
    DJ = getappdata(pA, 'FigureDrawing');
    rJ = figureBox(DJ.axes(1), ufig);
    qJ = figureBox(DJ.axes(2), ufig);
    tiJ = DJ.axes(1).TightInset;
    check(howJ == "drawn" && DJ.axes(1) ~= DP.axes(1) && ~isempty(DJ.axes(1).XTickLabel) && string(DJ.axes(1).XLabel.String) == "Time (s)" ...
        && rJ(2) - qJ(2) - qJ(4) >= tiJ(2) + s3j.layout.padding * 96 / 2.54 - 0.5, ...
        'a move that breaks the stack (a gap under the raster) is drawn: the raster tells its own time, its labels clear of the PSTH');
    % Reuse by id: a panel removed or moved up the list keeps the others, dressed anew as a whole drawing dresses them
    ids3 = [s3.panels.id];   % a flush stack: raster, PSTH, continuous
    renderFigure(F3, s3, pA, Reuse=true);
    D0 = getappdata(pA, 'FigureDrawing');
    hid0 = isempty(D0.axes(2).XTickLabel);   % the PSTH in the stack: no time tick labels
    [F3r, s3r] = dropPanels(F3, s3, ids3(3));   % the bottom one: the PSTH over it tells the time now
    [~, howR] = renderFigure(F3r, s3r, pA, Reuse=true);
    DR = getappdata(pA, 'FigureDrawing');
    renderFigure(F3r, s3r, pB);
    drawnow;
    [sameR, whyR] = sameDrawing(pA, pB);
    [textR, whyTR] = sameTexts(pA, pB);
    labR = strjoin(string(DR.axes(2).XLabel.String), "");
    check(howR == "kept" && isequal(DR.axes, D0.axes(1:2)) && hid0 && ~isempty(DR.axes(2).XTickLabel) ...
        && labR ~= "" && sameR && textR && isequal(drawnSizes(pA), drawnSizes(pB)), ...
        sprintf(['Reuse with the bottom panel of a stack removed: the other two kept ("%s"), the PSTH over it now tells the ' ...
        'time ("%s"), the drawing, texts and sizes a whole one''s (%s; texts: %s)'], howR, labR, whyR, whyTR));
    renderFigure(F3, s3c, pA, Reuse=true);   % a title of the figure's own: the top-left panel names the observation
    DT0 = getappdata(pA, 'FigureDrawing');
    obsT = string(F3.observation.label);
    wasT = strjoin(string(DT0.axes(1).Title.String), "") == obsT && strjoin(string(DT0.axes(2).Title.String), "") == "";
    [F3t, s3t] = dropPanels(F3, s3c, ids3(1));   % the raster, top left
    [~, howT] = renderFigure(F3t, s3t, pA, Reuse=true);
    DT = getappdata(pA, 'FigureDrawing');
    renderFigure(F3t, s3t, pB);
    drawnow;
    [sameT, whyT1] = sameDrawing(pA, pB);
    [textT, whyT2] = sameTexts(pA, pB);
    movedT = wasT && strjoin(string(DT.axes(1).Title.String), "") == obsT;
    [~, howU] = renderFigure(F3, s3c, pA, Reuse=true);   % put back: it takes the title again, the PSTH's goes
    DU = getappdata(pA, 'FigureDrawing');
    renderFigure(F3, s3c, pB);
    drawnow;
    [sameU, whyU] = sameDrawing(pA, pB);
    [textU, whyTU] = sameTexts(pA, pB);
    check(howT == "kept" && isequal(DT.axes, DT0.axes(2:3)) && movedT && sameT && textT && howU == "drawn" ...
        && isequal(DU.axes(2:3), DT0.axes(2:3)) && DU.axes(1) ~= DT0.axes(1) && strjoin(string(DU.axes(2).Title.String), "") == "" ...
        && strjoin(string(DU.axes(1).Title.String), "") == obsT && sameU && textU, ...
        sprintf(['Reuse with the top-left panel removed: the observation''s title ("%s") moves to the PSTH, now top left, the ' ...
        'others kept (%s; texts: %s); put back, it leaves the PSTH again (%s; texts: %s)'], obsT, whyT1, whyT2, whyU, whyTU));
    renderFigure(F3, s3, pA, Reuse=true);
    DL0 = getappdata(pA, 'FigureDrawing');
    lg0 = findall(pA, 'Type', 'legend');
    [F3l, s3l] = dropPanels(F3, s3, ids3(2));   % the PSTH, whose groups the legend lists first
    [~, howL] = renderFigure(F3l, s3l, pA, Reuse=true);
    DL = getappdata(pA, 'FigureDrawing');
    renderFigure(F3l, s3l, pB);
    drawnow;
    [sameL, whyL] = sameDrawing(pA, pB);
    [textL, whyTL] = sameTexts(pA, pB);
    lgL = findall(pA, 'Type', 'legend');
    lgB = findall(pB, 'Type', 'legend');
    check(howL == "kept" && isequal(DL.axes, DL0.axes([1 3])) && ~isempty(lg0) && isscalar(lgL) && isscalar(lgB) ...
        && isequal(lgL.String, lgB.String) && sameL && textL && ~isempty(DL.axes(1).XTickLabel), ...
        sprintf(['Reuse with the PSTH that gave the legend its groups removed: the legend made again from the panels kept ' ...
        '(%s), the raster over the gap tells its own time (%s; texts: %s)'], strjoin(string(lgL.String), ", "), whyL, whyTL));
    renderFigure(F3, s3, pA, Reuse=true);
    DO0 = getappdata(pA, 'FigureDrawing');
    fsO = DO0.axes(1).FontSize;   % the raster's tick font in the stack (tileTicks)
    [F3o, s3o] = dropPanels(F3, s3, ids3(2:3));   % down to one panel: no small tiles' ticks
    [~, howO] = renderFigure(F3o, s3o, pA, Reuse=true);
    DO = getappdata(pA, 'FigureDrawing');
    renderFigure(F3o, s3o, pB);
    drawnow;
    [sameO, whyO] = sameDrawing(pA, pB);
    [textO, whyTO] = sameTexts(pA, pB);
    check(howO == "kept" && DO.axes == DO0.axes(1) && DO.axes.FontSize ~= fsO && sameO && textO ...
        && isequal(drawnSizes(pA), drawnSizes(pB)), ...
        sprintf(['Reuse down to one panel: the raster kept, tileTicks'' tick font (%g in the stack) undone (%g), the drawing, ' ...
        'texts and sizes a whole one''s (%s; texts: %s)'], fsO, DO.axes.FontSize, whyO, whyTO));
    renderFigure(F3, s3, pA, Reuse=true);
    DQ0 = getappdata(pA, 'FigureDrawing');
    ordQ = [3 1 2];   % moved up the list: the same places, another order
    s3q = s3;
    s3q.panels = s3.panels(ordQ);
    F3q = F3;
    F3q.panels = F3.panels(ordQ);
    [~, howQ] = renderFigure(F3q, s3q, pA, Reuse=true);
    DQ = getappdata(pA, 'FigureDrawing');
    renderFigure(F3q, s3q, pB);
    drawnow;
    [sameQ, whyQ] = sameDrawing(pA, pB);
    kidsQ = flipud(findall(pA, '-depth', 1, 'Type', 'axes'));
    kidsQ = kidsQ(ismember(kidsQ, DQ.axes));
    check(howQ == "kept" && isequal(DQ.axes, DQ0.axes(ordQ)) && isequal(reshape(kidsQ, 1, []), DQ.axes) && sameQ, ...
        sprintf('Reuse with the panels in another order: every one kept, the canvas''s axes in the new panel order, the drawing a whole one''s (%s)', whyQ));
    sHm = F1.spec;   % a PSTH heat map under a raster: its color bar inside, in line with the raster's time axis
    sHm.panels(2).options.display = "heatmap";
    renderFigure(F1, sHm, pA, Reuse=true);
    DH0 = getappdata(pA, 'FigureDrawing');
    locH0 = "none";
    if ~isempty(DH0.axes(2).Colorbar); locH0 = string(DH0.axes(2).Colorbar.Location); end
    [F1h, sHm1] = dropPanels(F1, sHm, sHm.panels(1).id);   % alone in its column now: its color bar outside
    [~, howH1] = renderFigure(F1h, sHm1, pA, Reuse=true);
    DH = getappdata(pA, 'FigureDrawing');
    renderFigure(F1h, sHm1, pB);
    drawnow;
    [sameH1, whyH1] = sameDrawing(pA, pB);
    locH = "none";
    if ~isempty(DH.axes(1).Colorbar); locH = string(DH.axes(1).Colorbar.Location); end
    check(howH1 == "drawn" && DH.axes(1) ~= DH0.axes(2) && locH0 == "east" && locH == "eastoutside" && sameH1, ...
        sprintf(['Reuse with a heat map left alone in its column: drawn again, its color bar now %s (%s with the raster), ' ...
        'the drawing a whole one''s (%s)'], locH, locH0, whyH1));
    sOut = sHm;   % options.colorbar "outside" under the raster: the bar outside, the raster narrowed with the heat map
    sOut.panels(2).options.colorbar = "outside";
    [~, howO2] = renderFigure(F1, sOut, pA, Reuse=true);
    DO2 = getappdata(pA, 'FigureDrawing');
    renderFigure(F1, sOut, pB);
    drawnow;
    [sameO2, whyO2] = sameDrawing(pA, pB);
    locO2 = "none";
    if ~isempty(DO2.axes(2).Colorbar); locO2 = string(DO2.axes(2).Colorbar.Location); end
    pr = getpixelposition(DO2.axes(1));
    ph = getpixelposition(DO2.axes(2));
    check(howO2 == "drawn" && locO2 == "eastoutside" && abs((pr(1) + pr(3)) - (ph(1) + ph(3))) <= 1 && abs(pr(1) - ph(1)) <= 1 && sameO2, ...
        sprintf(['colorbar "outside" with the raster in its column: the bar %s, the raster''s plot [%g %g] and the heat map''s ' ...
        '[%g %g] (px, left and right) in line, the drawing a whole one''s (%s)'], locO2, pr(1), pr(1) + pr(3), ph(1), ph(1) + ph(3), whyO2));
    sIn = sHm1;   % options.colorbar "inside" alone in its column: inside all the same
    sIn.panels(1).options.colorbar = "inside";
    renderFigure(F1h, sIn, pB);
    cbI2 = findall(pB, 'Type', 'colorbar');
    locI2 = "none";
    if isscalar(cbI2); locI2 = string(cbI2.Location); end
    check(locI2 == "east", sprintf('colorbar "inside" alone in its column: the bar %s (inside all the same)', locI2));
    % KeptOnly: nothing done when a panel must be drawn; "kept" when none must
    renderFigure(F3, s3, pA, Reuse=true);
    DK0 = getappdata(pA, 'FigureDrawing');
    kidsK0 = allchild(pA);
    [hK1, howK1] = renderFigure(F3, s3b, pA, KeptOnly=true);   % a PSTH look and a panel title: two panels to draw
    DK1 = getappdata(pA, 'FigureDrawing');
    noneK = isempty(hK1) && howK1 == "" && isequal(allchild(pA), kidsK0) && all(isvalid(kidsK0)) && isequal(DK1.axes, DK0.axes) ...
        && isequaln(DK1.spec, DK0.spec);
    [hK2, howK2] = renderFigure(F3r, s3r, pA, KeptOnly=true);
    DK2 = getappdata(pA, 'FigureDrawing');
    check(noneK && howK2 == "kept" && isequal(DK2.axes, DK0.axes(1:2)) && isequal(hK2.axes, DK2.axes), ...
        sprintf(['KeptOnly: an edit that draws a panel does nothing ("%s", the drawing as it was); a panel removed keeps the ' ...
        'rest ("%s")'], howK1, howK2));
    % LayoutOnly with a panel left out: its parts go at once, the next Reuse keeps the rest by id
    renderFigure(F3, s3, pA, Reuse=true);
    DY0 = getappdata(pA, 'FigureDrawing');
    [hY, howY] = renderFigure(F3r, s3r, pA, LayoutOnly=true);
    DY = getappdata(pA, 'FigureDrawing');
    SY = getappdata(pA, 'FigureLayout');
    goneY = ~isvalid(DY0.axes(3)) && isequal(DY.axes, DY0.axes(1:2)) && isequal(string({SY.panels.id}), ids3(1:2)) ...
        && isequal(hY.axes, DY0.axes(1:2)) && isempty(DY0.axes(2).XTickLabel);
    [~, howY2] = renderFigure(F3r, s3r, pA, Reuse=true);
    DY2 = getappdata(pA, 'FigureDrawing');
    renderFigure(F3r, s3r, pB);
    drawnow;
    [sameY, whyY] = sameDrawing(pA, pB);
    check(howY == "layout" && goneY && howY2 == "kept" && isequal(DY2.axes, DY0.axes(1:2)) && sameY, ...
        sprintf(['LayoutOnly with a panel left out: its axes deleted, the rest laid out (%s; the time labels as drawn); the ' ...
        'next Reuse keeps them (%s) and dresses them as a whole drawing (%s)'], howY, howY2, whyY));
    renderFigure(Fl, Fl.spec, pA, Reuse=true);   % a legend panel after the stack: its index in the layout follows
    DY3 = getappdata(pA, 'FigureDrawing');
    [Flr, slr] = dropPanels(Fl, Fl.spec, Fl.spec.panels(1).id);   % the raster: the PSTH (the legend's groups) stays
    [~, howY3] = renderFigure(Flr, slr, pA, LayoutOnly=true);
    SY3 = getappdata(pA, 'FigureLayout');
    RY3 = getappdata(pA, 'FigureLayoutResult');
    lgY3 = findall(pA, 'Type', 'legend');
    legY3 = isstruct(SY3.legend) && isequal(SY3.legend.panel, 2);
    inY3 = isscalar(lgY3) && isequal(DY3.axes(3).Legend, lgY3);
    [~, howY4] = renderFigure(Flr, slr, pA, KeptOnly=true);
    renderFigure(Flr, slr, pB);
    drawnow;
    [sameY4, whyY4] = sameDrawing(pA, pB);
    check(howY3 == "layout" && legY3 && RY3.legendMode == "panel" && inY3 && howY4 == "kept" && sameY4, ...
        sprintf(['LayoutOnly leaving out the raster before a legend panel: the legend stays in its panel, now the 2nd ' ...
        '(%s; S.legend.panel 2: %d; mode "%s"; on the legend panel: %d); KeptOnly then keeps both (%s), the drawing a ' ...
        'whole one''s (%s)'], howY3, legY3, RY3.legendMode, inY3, howY4, whyY4));
    delete([pA pB]);

    % one observation draws fast
    renderFigure(F1, F1.spec, fig);
    drawnow;
    tR = Inf;
    for rep = 1:3
        tc0 = tic;
        renderFigure(F1, F1.spec, fig);
        drawnow;
        tR = min(tR, toc(tc0));
    end
    check(tR < 1, sprintf('the raster + PSTH figure of one observation renders in %.3f s (under 1 s)', tR));

    % data tips: named quantities, a raster tick's trial, a heat map's rows; the fields a preference
    prefsTips = AppPrefs.useTemporary();
    tipKey = FigureDataTips.InfoKey;
    renderFigure(F1, F1.spec, fe1);
    noTips = isempty(findall(fe1, '-function', @(o) isappdata(o, tipKey)));
    renderFigure(F3, F3.spec, fe1, Editable=true, DataTips=true);
    pl = findall(fe1, '-regexp', 'Tag', '^(trace|channelTrace)$');
    pl = pl(arrayfun(@(o) isprop(o, 'DataTipTemplate') && ~all(isnan(o.XData)), pl));
    labs = strings(1, 0);
    if ~isempty(pl); labs = string({pl(1).DataTipTemplate.DataTipRows.Label}); end
    arrayfun(@PlotAesthetics.fillMenu, findall(fe1, 'Type', 'uicontextmenu', 'Tag', PlotAesthetics.MenuTag));   % (their items are made when they open)
    check(noTips && ~isempty(pl) && any(startsWith(labs, "Time from")) && any(labs == "Trial group") ...
        && all(ismember(["Panel" "Observation" "Dataset"], labs)) && ~isempty(findall(fe1, 'Tag', FigureDataTips.MenuTag)), ...
        sprintf('DataTips=true: a continuous trace''s tip rows are %s; the right-click menus have "Data tip fields..."; "auto" in an invisible figure gives none', ...
        strjoin(labs, " | ")));
    renderFigure(F1, F1.spec, fe1, Editable=true, DataTips=true);
    rf = findall(fe1, '-regexp', 'Tag', '^(rate|rateFill)$');
    rf = rf(arrayfun(@(o) ~all(isnan(o.XData(:))), rf));
    Lrf = strings(0, 1);
    if ~isempty(rf); Lrf = FigureDataTips.tipText(rf(1), 2); end
    check(~isempty(rf) && any(startsWith(Lrf, "Time from")) && any(startsWith(Lrf, "Rate: ")) && any(startsWith(Lrf, "Trial group: ")) ...
        && any(startsWith(Lrf, "Panel: psth")), sprintf('a PSTH''s tip names the time, the rate in its unit, the group and panel (%s)', strjoin(Lrf, " | ")));
    tk = rasterTickLines(fe1);
    Ltk = strings(0, 1);
    if ~isempty(tk); Ltk = FigureDataTips.tipText(tk(1), 1); end
    check(~isempty(tk) && any(startsWith(Ltk, "Trial: ")) && any(startsWith(Ltk, "Trial group: ")) && any(startsWith(Ltk, "Time from")) ...
        && ~any(startsWith(Ltk, "Y")) && any(startsWith(Ltk, "Dataset: ")), ...
        sprintf('a raster tick''s tip: its trial and trial group, time, dataset (%s)', strjoin(Ltk, " | ")));
    renderFigure(Fh, Fh.spec, fe1, DataTips=true);
    im = findall(fe1, 'Type', 'image');
    Lim = strings(0, 1);
    if ~isempty(im); Lim = FigureDataTips.tipText(im(1), [im(1).XData(1) im(1).YData(1)]); end
    renderFigure(Fth, Fth.spec, fe1, DataTips=true);
    it = findall(fe1, 'Type', 'image');
    Lit = strings(0, 1);
    if ~isempty(it); Lit = FigureDataTips.tipText(it(1), [it(1).XData(1) it(1).YData(1)]); end
    check(~isempty(im) && numel(Lim) >= 4 && any(startsWith(Lim, "Time from")) && ~isempty(it) && any(startsWith(Lit, "Trial: ")), ...
        sprintf('a heat map cell''s tip: %s; a heat map of trials: %s', strjoin(Lim, " | "), strjoin(Lit, " | ")));
    renderFigure(Frt, Frt.spec, fe1, DataTips=true);
    br = findall(fe1, 'Type', 'bar');
    blabs = strings(1, 0);
    if ~isempty(br); blabs = string({br(1).DataTipTemplate.DataTipRows.Label}); end
    check(~isempty(br) && all(ismember(["Panel" "Dataset"], blabs)), sprintf('a rate panel''s bar: %s', strjoin(blabs, " | ")));
    renderFigure(F3, F3.spec, fe1, DataTips=true);
    FigureDataTips.setChosen(["x" "dataset"]);
    nR = FigureDataTips.refresh(fe1);
    pl = findall(fe1, '-regexp', 'Tag', '^(trace|channelTrace)$');
    pl = pl(arrayfun(@(o) isprop(o, 'DataTipTemplate') && ~all(isnan(o.XData)), pl));
    labs2 = string({pl(1).DataTipTemplate.DataTipRows.Label});
    tk = rasterTickLines(fe1);
    Ltk2 = FigureDataTips.tipText(tk(1), 1);
    FigureDataTips.setChosen(strings(1, 0));
    FigureDataTips.refresh(fe1);
    labs3 = string({pl(1).DataTipTemplate.DataTipRows.Label});
    check(nR > 0 && numel(labs2) == 2 && startsWith(labs2(1), "Time from") && labs2(2) == "Dataset" && numel(Ltk2) == 2 ...
        && isequal(labs3, ["X" "Y"]), ...
        'the chosen fields (a preference) follow on refresh: time and dataset only; none gives MATLAB''s X and Y');
    d = DataTipFieldsDialog(Visible=false);
    nBox = numel(fieldnames(d.Boxes));
    d.reset();
    dflt = d.Chosen;
    d.none();
    d.setField("trial", true);
    d.setField("dataset", true);
    d.ok();
    afterOk = FigureDataTips.chosen();
    d = DataTipFieldsDialog(Visible=false);
    d.all();
    d.cancel();
    check(nBox == height(FigureDataTips.fields()) && isequal(dflt, FigureDataTips.fields().Key(FigureDataTips.fields().Default).') ...
        && isequal(afterOk, ["trial" "dataset"]) && isequal(FigureDataTips.chosen(), ["trial" "dataset"]) ...
        && isequal(string({pl(1).DataTipTemplate.DataTipRows.Label}), "Dataset"), ...
        'DataTipFieldsDialog: a box per field; Reset the defaults; OK keeps the choice and shows it on the figures on screen; Cancel keeps nothing');
    FigureDataTips.setChosen([]);
    tOff = Inf; tOn = Inf;
    for rep = 1:3
        tc0 = tic; renderFigure(F1, F1.spec, fe1, DataTips=false); drawnow; tOff = min(tOff, toc(tc0));
        tc0 = tic; renderFigure(F1, F1.spec, fe1, DataTips=true); drawnow; tOn = min(tOn, toc(tc0));
    end
    check(tOn - tOff < 0.25, sprintf('data tips add %.3f s to the raster + PSTH figure (%.3f s without, %.3f s with)', tOn - tOff, tOff, tOn));
    clear prefsTips
end

%% ============================================================================ spectral
if S.sec("9", "spectral panels (Chronux)")
    % the config side needs no Chronux: chronuxSettings is the repository's
    cv = EphysAnalysisConfig();
    cv.Source.Root = root;
    cv.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cv = cv.addFigure("coherence", Id="coh");
    cv = cv.addFigure("spectrogram", Id="sg");
    cv = cv.addFigure("spectrum", Id="sp");
    check(isempty(figIssues(cv)), 'the spectral templates validate clean');
    c1 = cv; c1.Figures(1).panels.layers(2) = [];
    c2 = cv; c2.Figures(1).panels.options.TW = -1;
    c3 = cv; c3.Figures(2).panels.options.baseline = struct('Mode', "db", 'Window', [-0.6 0]);
    c4 = cv; c4.Figures(1).panels.options.overTime = true;
    c5 = cv; c5.Figures(2).panels.options.baseline = struct('Mode', "zscore", 'Window', [-0.2 0]); c5.Figures(2).panels.options.movingwin = [0.2 0.05];
    c10 = cv; c10.Figures(2).panels.options.baseline = struct('Mode', "zscore", 'Window', [-0.2 0]);   % 0.2 s: shorter than the 0.5 s moving window
    c6 = cv; c6.Figures(3).panels.options.timeBase = "range"; c6.Figures(3).panels.options.segmentSec = 0;
    c7 = cv; c7.Figures(3).panels.options.timeBase = "range"; c7.Figures(3).window = struct('mode', "between", 'pre', 0, 'post', 0, ...
        'stop', struct('line', "Stim", 'edge', "offset"));
    c8 = cv; c8.Figures(2).panels.layers(1).source = "units";
    c9 = cv; c9.Figures(2).panels.layers(1).source = "events";
    I2 = figIssues(c2);
    I3 = figIssues(c3);
    I6 = figIssues(c6);
    I10 = figIssues(c10);
    check(has(c1, "coh.coherence_1.layers", "error") && has(c2, "coh.coherence_1.options", "error") && any(contains(I2.Message, "TW")) ...
        && has(c3, "sg.spectrogram_1.options", "error") && any(contains(I3.Message, "inside the window")) ...
        && has(c10, "sg.spectrogram_1.options", "error") && any(contains(I10.Message, "shorter than the 0.5 s moving window")) ...
        && isempty(figIssues(c4)) && isempty(figIssues(c5)) && isempty(figIssues(c8)) && has(c9, "sg.spectrogram_1.layers", "error") ...
        && has(c6, "sp.spectrum_1.options", "error") && any(contains(I6.Message, "segmentSec")) ...
        && ~any(contains(figIssues(c7).Field, "sp.spectrum_1")), ...
        ['validate: a coherence panel''s two layers; chronuxSettings'' errors with their messages (TW, a range segment); a spectrogram''s ' ...
        'baseline window inside its window and at least one moving window long; a coherogram of spikes and a spectrogram of units validate, ' ...
        'a spectrogram of events marks only does not; a range spectrum needs no fixed window']);
    am = layerOf("continuous"); am.source = "AUX"; am.binding = "fixed"; am.channels = 1:3; am.aggregate = "magnitude";
    ag1 = cv; ag1.Figures(1).panels.layers = [ag1.Figures(1).panels.layers(1) am];   % the unit x an accelerometer's magnitude
    ag2 = cv; ag2.Figures(1).panels.layers = [am ag2.Figures(1).panels.layers(1)];   % the magnitude seeds: one item, three channels
    ag3 = cv; ag3.Figures(1).panels.layers(2).aggregate = "magnitude";               % the template's LFP layer follows the unit
    ag4 = cv.addFigure(struct('id', "ct", 'panels', {{struct('id', "c", 'type', "continuous", 'layers', am)}}));
    check(~any(figIssues(ag1).Severity == "error") && ~any(startsWith(figIssues(ag2).Field, "coh.coherence_1.layers(1)")) ...
        && has(ag3, "coh.coherence_1.layers(2).binding", "error") && has(ag4, "ct.c.layers(1).aggregate", "error") ...
        && isequal(EphysAnalysisConfig.aggregates("coherence", "AUX"), ["each" "magnitude"]) ...
        && isequal(EphysAnalysisConfig.aggregates("spectrum", "units"), "each") && isequal(EphysAnalysisConfig.aggregates("psth", "units"), ["each" "mean"]), ...
        'validate: aggregate "magnitude" on a fixed signal layer of a spectral panel (a seed of three channels without the one-channel warning), not on a following layer or a continuous panel (aggregates)');
    s0 = cv.figureFor("coh");
    s4 = c4.figureFor("coh");
    check(~s0.panels.sharesTime && s4.panels.sharesTime && cv.figureFor("sg").panels.sharesTime && ~cv.figureFor("sp").panels.sharesTime, ...
        'figureFor: a spectrogram shares the figure''s time axis, a coherence panel only over time, a spectrum never');
    % a phase coherence (ITPC) panel: its template, validate's checks, the time axis over time
    cvI = cv.addFigure("itpc", Id="it");
    cI2 = cvI; cI2.Figures(end).panels.layers(2) = layerOf("itpc");
    cI3 = cvI; cI3.Figures(end).panels.options.overTime = true; cI3.Figures(end).panels.options.movingwin = [2 0.05];
    cI4 = cvI; cI4.Figures(end).panels.options.freqScale = "ln";
    cI5 = cvI; cI5.Figures(end).panels.layers(1).source = "units";
    cI6 = cvI; cI6.Figures(end).panels.options.overTime = true;
    check(isempty(figIssues(cvI)) && has(cI2, "it.itpc_1.layers", "warning") && has(cI3, "it.itpc_1.options.movingwin", "warning") ...
        && has(cI4, "it.itpc_1.options.freqScale", "error") && has(cI5, "it.itpc_1.layers(1).source", "error") && isempty(figIssues(cI6)) ...
        && ~cvI.figureFor("it").panels.sharesTime && cI6.figureFor("it").panels.sharesTime, ...
        ['a phase coherence panel: the template validates clean; validate warns of a second layer and of a moving window longer ' ...
        'than the window, refuses a freqScale but linear or log and a spike layer; it shares the time axis only over time']);

    % the computes and the drawing need the toolbox: toolboxes/chronux, on the path for this section only
    cxAdded = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        cxAdded = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(cxAdded);
    end
    cxBack = onCleanup(@() rmpathQuiet(cxAdded));   % Chronux's findpeaks must not stay ahead of MATLAB's
    if ~ChronuxDataset.hasChronux()
        fprintf('  SKIP: Chronux is not on the path and toolboxes/chronux is missing: the spectral computes are not tested\n');
    else
        fixtureA();       % section 7's "clean" dataset, and the figures to draw into
        drawTargets();
        cs = EphysAnalysisConfig();
        cs.Source.Root = FX.proj;
        cs.Defaults.EventRef.line = "Stim";
        cs.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
        cs.Defaults.Selection.groupBy = "Depth";
        lfpU = layerOf("continuous");          % LFP following the observed unit: its channel's column
        unitU = layerOf("raster");             % the observed unit
        lfpA = lfpU; lfpA.binding = "fixed"; lfpA.channels = 1;
        lfpB = lfpA; lfpB.channels = [2 3];
        lfpF = lfpA; lfpF.channels = 2;
        figS = struct('id', "spectral", 'observe', struct('data', "units"), 'panels', {{ ...
            struct('id', "ras", 'type', "raster", 'rect', cellRect(1, 1, 3, 2), 'layers', unitU), ...
            struct('id', "spec_lfp", 'type', "spectrum", 'rect', cellRect(1, 2, 3, 2), 'layers', lfpU), ...
            struct('id', "sgram", 'type', "spectrogram", 'rect', cellRect(2, 1, 3, 2), 'layers', lfpU), ...
            struct('id', "spec_unit", 'type', "spectrum", 'rect', cellRect(2, 2, 3, 2), 'layers', unitU), ...
            struct('id', "coh_lfp", 'type', "coherence", 'rect', cellRect(3, 1, 3, 2), 'layers', [lfpA lfpB]), ...
            struct('id', "coh_sf", 'type', "coherence", 'rect', cellRect(3, 2, 3, 2), 'layers', [unitU lfpF])}});
        cs = cs.addFigure(figS);
        Is = figIssues(cs);
        check(~any(Is.Severity == "error"), sprintf('a figure of every spectral kind validates (%d issue(s))', height(Is)));
        rs = EphysAnalysisRunner(cs, LogFcn=[]);
        srcS = rs.source(1);
        specS = cs.figureFor("spectral");
        Ts = figureObservations(srcS, specS);
        t0 = tic;
        Fs = rs.computeFigure(srcS, specS, Observation=Ts(1, :));
        tS = toc(t0);
        pid = [Fs.panels.id];
        nG = height(Fs.groups);
        Ll = Fs.panels(pid == "spec_lfp").layers;
        Lu = Fs.panels(pid == "spec_unit").layers;
        Lg = Fs.panels(pid == "sgram").layers;
        Lc = Fs.panels(pid == "coh_lfp").layers;
        Lsf = Fs.panels(pid == "coh_sf").layers;
        Rl = Ll.R; Ru = Lu.R; Rg = Lg.R;
        check(Ll.skip == "" && Rl.kind == "chronuxSpectrum" && iscolumn(Rl.f) && isequal(size(Rl.S), [numel(Rl.f) 1 nG]) ...
            && isequal(size(Rl.Slo), size(Rl.S)) && Ll.meta.recordingChannel == Ts.channel(1) && endsWith(Rl.units, "²/Hz") ...
            && all(Rl.f >= 0 & Rl.f <= 100) && isequal(Rl.groups.label, Fs.groups.label) && all(Rl.nTrials(:) > 0) && Ll.name == "LFP ch " + Ts.channel(1), ...
            sprintf('a spectrum of the observed unit''s LFP channel ("%s"): f [%d x 1], S [nF x 1 x %d groups], jackknife bars (%.1f s for the figure)', ...
            Ll.name, numel(Rl.f), nG, tS));
        check(Lu.skip == "" && Ru.kind == "chronuxSpikeSpectrum" && isequal(size(Ru.S), [numel(Ru.f) 1 nG]) && isequal(size(Ru.rate), [1 nG]) ...
            && Lu.meta.unitId == Ts.unitId(1) && Ru.units == "spikes/s", 'a spike spectrum of the observed unit, with its mean rate per group');
        check(Lg.skip == "" && Rg.kind == "chronuxSpecgram" && isequal(size(Rg.S), [numel(Rg.t) numel(Rg.f) 1 nG]) && all(Rg.t > -0.2 & Rg.t < 0.8) ...
            && Rg.aligned && Lg.meta.recordingChannel == Ts.channel(1), 'a spectrogram of the observed unit''s LFP channel over the epochs');
        Rc = Lc(1).R;
        check(all([Lc.skip] == "") && Rc.kind == "chronuxCoherence" && isequal(size(Rc.C), [numel(Rc.f) 2 nG]) && ~isempty(Rc.Clo) ...
            && all(startsWith(Rc.labels, Lc(1).name + " x LFP ch ")) && isequal(Rc.labels, reshape(Rc.pairs.label, 1, [])) ...
            && Lc(2).R.kind == "coherencePartner" && all(isfinite(Rc.confC(:))), ...
            sprintf('a coherence of LFP x LFP (two fixed columns): the seed with each partner column ("%s", ...)', Rc.labels(1)));
        Rsf = Lsf(1).R;
        check(all([Lsf.skip] == "") && Rsf.kind == "chronuxSpikeField" && isequal(size(Rsf.C), [numel(Rsf.f) 1 nG]) ...
            && Rsf.labels == Lsf(1).name + " x " + Lsf(2).name, sprintf('a spike-field coherence: the observed unit x a fixed LFP column ("%s")', Rsf.labels));
        fixU = unitU; fixU.binding = "fixed"; fixU.units.ids = Ts.unitId(2);
        cs = cs.addFigure(struct('id', "unitcoh", 'observe', struct('data', "units"), ...
            'panels', {{struct('id', "cu", 'type', "coherence", 'layers', [unitU fixU])}}));
        Fu = rs.computeFigure(srcS, cs.figureFor("unitcoh"), Observation=Ts(1, :));
        Luc = Fu.panels.layers;
        Ruc = Luc(1).R;
        check(all([Luc.skip] == "") && Ruc.kind == "chronuxUnitCoherence" && isequal(size(Ruc.C), [numel(Ruc.f) 1 nG]) ...
            && Ruc.labels == Luc(1).name + " x " + Luc(2).name && Luc(2).meta.unitId == Ts.unitId(2), ...
            sprintf('a unit-unit coherence: the observed unit x a fixed unit ("%s")', Ruc.labels));
        % an accelerometer's vector magnitude (AUX, aggregate "magnitude") as one item: with the unit, with an LFP column (the
        % AUX is at a quarter of the amplifier rate, the LFP at its own), as a seed with the axes themselves, and its spectrum
        auxM = lfpA; auxM.source = "AUX"; auxM.channels = 1:3; auxM.aggregate = "magnitude";
        auxE = auxM; auxE.aggregate = "each";
        cs = cs.addFigure(struct('id', "auxmag", 'observe', struct('data', "units"), 'panels', {{ ...
            struct('id', "uxm", 'type', "coherence", 'rect', cellRect(1, 1, 3, 2), 'layers', [unitU auxM]), ...
            struct('id', "lxm", 'type', "coherence", 'rect', cellRect(1, 2, 3, 2), 'layers', [lfpA auxM]), ...
            struct('id', "mxa", 'type', "coherence", 'rect', cellRect(2, 1, 3, 2), 'layers', [auxM auxE]), ...
            struct('id', "mxm", 'type', "coherence", 'rect', cellRect(2, 2, 3, 2), 'layers', [auxM auxM]), ...
            struct('id', "sm", 'type', "spectrum", 'rect', cellRect(3, 1, 3, 2), 'layers', auxM)}}));
        Im = figIssues(cs);
        specM = cs.figureFor("auxmag");
        FmA = rs.computeFigure(srcS, specM, Observation=Ts(1, :));
        pidM = [FmA.panels.id];
        Lum = FmA.panels(pidM == "uxm").layers;
        Llm = FmA.panels(pidM == "lxm").layers;
        Lma = FmA.panels(pidM == "mxa").layers;
        Lmm = FmA.panels(pidM == "mxm").layers;
        Lsm = FmA.panels(pidM == "sm").layers;
        [Yaux, fsa] = selectChannels(srcS, "AUX");
        [~, fsl] = selectChannels(srcS, "LFP");
        wAux = 2 * floor(2 * fsa / 2) + 1;   % each axis's 2 s running mean out, then the magnitude
        Maux = zeros(size(Yaux, 1), 1);
        for kAux = 1:3
            xAux = double(Yaux(:, kAux));
            Maux = Maux + (xAux - movmean(xAux, wAux)) .^ 2;
        end
        Maux = single(sqrt(Maux));
        pm = specM.panels([specM.panels.id] == "sm");
        TBm = chronuxTimeBaseOf(srcS, FmA.epochs, FmA.groups, pm, Fs=fsa, NRows=numel(Maux));
        Rm0 = chronuxSpectrum(chronuxBlockOf(Maux, fsa, [], "AUX", "m"), TBm, figureChronuxSettings("spectrum", pm.options, [pm.window.pre pm.window.post]));
        mag = "magnitude of 3 AUX channels";
        Rum = Lum(1).R; Rlm = Llm(1).R; Rma = Lma(1).R;
        check(~any(Im.Severity == "error" & startsWith(Im.Field, "auxmag")) && all([Lum.skip Llm.skip Lma.skip Lsm.skip] == "") ...
            && Lum(2).name == mag && Rum.kind == "chronuxSpikeField" && isequal(size(Rum.C), [numel(Rum.f) 1 nG]) ...
            && Rum.labels == Lum(1).name + " x " + mag && Rum.fs == fsa && height(Lum(2).meta) == 3, ...
            sprintf('a spike-field coherence of the observed unit with an accelerometer''s magnitude ("%s"), at the AUX rate', Rum.labels));
        check(fsa ~= fsl && Rlm.kind == "chronuxCoherence" && isequal(size(Rlm.C), [numel(Rlm.f) 1 nG]) && Rlm.fs == min(fsa, fsl) ...
            && Rlm.labels == Llm(1).name + " x " + mag && all(isfinite(Rlm.C(:))), ...
            sprintf('an LFP column x the AUX magnitude at two rates (%g and %g Hz): the faster resampled to %g Hz', fsl, fsa, Rlm.fs));
        check(isequal(size(Rma.C), [numel(Rma.f) 3 nG]) && all(startsWith(Rma.labels, mag + " x AUX ")) ...
            && all([Lmm.skip] == "the partner is the seed's channel itself: pick another"), ...
            'the magnitude as the seed: paired with each of its own axes (another item), but not with the same magnitude');
        check(isequaln(Lsm.R.S, Rm0.S) && isequal(size(Lsm.R.S), [numel(Lsm.R.f) 1 nG]) && isequal(Lsm.R.names, mag) && Lsm.name == mag, ...
            'a power spectrum of the magnitude: chronuxSpectrum of sqrt of the sum of the axes'' squares, each less its 2 s running mean');
        % sorted units in every spectral panel: a spike spectrogram, spike-field and unit-unit coherograms
        cs = cs.addFigure(struct('id', "spikegrams", 'observe', struct('data', "units"), 'panels', {{ ...
            struct('id', "sgu", 'type', "spectrogram", 'rect', cellRect(1, 1, 3, 1), 'layers', unitU, ...
                'options', struct('baseline', struct('Mode', "db", 'Window', [-0.2 0.1]), 'movingwin', [0.25 0.05])), ...
            struct('id', "cgf", 'type', "coherence", 'rect', cellRect(2, 1, 3, 1), 'layers', [unitU lfpF], 'options', struct('overTime', true)), ...
            struct('id', "cgu", 'type', "coherence", 'rect', cellRect(3, 1, 3, 1), 'layers', [unitU fixU], 'options', struct('overTime', true))}}));
        Ig = figIssues(cs);
        Ig = Ig(startsWith(Ig.Field, "spikegrams."), :);
        specG = cs.figureFor("spikegrams");
        Fg = rs.computeFigure(srcS, specG, Observation=Ts(1, :));
        Lsg = Fg.panels(1).layers;
        Lcf = Fg.panels(2).layers;
        Lcu = Fg.panels(3).layers;
        Rsg = Lsg.R;
        check(~any(Ig.Severity == "error") && Lsg.skip == "" && Rsg.kind == "chronuxSpikeSpecgram" && isequal(size(Rsg.S, [1 2 3 4]), [numel(Rsg.t) numel(Rsg.f) 1 nG]) ...
            && all(Rsg.t > -0.2 & Rsg.t < 0.8) && Rsg.baseline.units == "dB change" && Lsg.meta.unitId == Ts.unitId(1) && Rsg.units == "spikes/s", ...
            'a spectrogram of the observed unit (chronuxSpikeSpecgram) over the epochs, against its baseline');
        check(all([Lcf.skip] == "") && Lcf(1).R.kind == "chronuxCohgram" && isequal(size(Lcf(1).R.C, [1 2 3]), [numel(Lcf(1).R.t) numel(Lcf(1).R.f) 1]) ...
            && Lcf(1).R.aligned && size(Lcf(1).R.C, 4) == nG && Lcf(1).R.labels == Lcf(1).name + " x " + Lcf(2).name ...
            && all([Lcu.skip] == "") && Lcu(1).R.kind == "chronuxCohgram" && size(Lcu(1).R.C, 4) == nG && Lcu(1).R.labels == Lcu(1).name + " x " + Lcu(2).name, ...
            'coherograms of spikes: the observed unit x a fixed LFP column, and x a fixed unit, over time from the event');
        hG = renderFigure(Fg, specG, fig);
        drawnow;
        imgs = arrayfun(@(p) ~isempty(findobj(p.axes, 'Tag', 'image')), hG.panels);
        C = PlotAesthetics.components(hG.layout);
        check(all(imgs) && string(hG.panels(1).axes.YLabel.String) == "Frequency (Hz)" && ~any(C.Role == "" | ~ismember(C.Role, roles)), ...
            'the spike spectrogram and both spike coherograms are drawn as images over time, every component tagged');
        % the range time base: segments of the recording, whatever the figure's alignment
        cs = cs.addFigure(struct('id', "ranged", 'observe', struct('data', "units"), 'ref', struct('line', "NoSuchLine"), ...
            'panels', {{struct('id', "sr", 'type', "spectrum", 'layers', lfpU, 'options', struct('timeBase', "range", 'segmentSec', 1))}}));
        Frg = rs.computeFigure(srcS, cs.figureFor("ranged"), Observation=Ts(1, :));
        Rr = Frg.panels.layers.R;
        check(Frg.panels.layers.skip == "" && Rr.timeBase.mode == "range" && height(Rr.groups) == 1 && Rr.nTrials(1) >= 2 ...
            && isempty(Frg.epochs) && isempty(Rr.epochs) && size(Rr.S, 1) == numel(Rr.f) && size(Rr.S, 2) == 1 && size(Rr.S, 3) == 1, ...
            sprintf('the range time base: %d one-second segments of the recording, one group, no epochs (the figure''s missing line not needed)', Rr.nTrials(1)));
        % what validate cannot see skips the layer, not the figure: a baseline a window long that the window grid
        % (starting at -0.2 s, stepped 0.05 s) never fits inside, fpass above Nyquist
        [~, fsL] = selectChannels(srcS, "LFP", Channels=1);
        cs = cs.addFigure(struct('id', "edges", 'observe', struct('data', "units"), 'panels', {{ ...
            struct('id', "sgb", 'type', "spectrogram", 'rect', cellRect(1, 1, 3, 1), 'layers', lfpU, ...
                'options', struct('baseline', struct('Mode', "db", 'Window', [-0.17 0.33]), 'movingwin', [0.5 0.05])), ...
            struct('id', "spu", 'type', "spectrum", 'rect', cellRect(2, 1, 3, 1), 'layers', unitU, 'options', struct('spikeFs', 100, 'fpass', [60 100])), ...
            struct('id', "spl", 'type', "spectrum", 'rect', cellRect(3, 1, 3, 1), 'layers', lfpU, 'options', struct('fpass', [fsL 2 * fsL]))}}));
        Ie = figIssues(cs);
        Ie = Ie(startsWith(Ie.Field, "edges."), :);
        Fe2 = rs.computeFigure(srcS, cs.figureFor("edges"), Observation=Ts(1, :));
        sk = [Fe2.panels(1).layers.skip Fe2.panels(2).layers.skip Fe2.panels(3).layers.skip];
        check(~any(Ie.Severity == "error") && contains(sk(1), "baseline") && contains(sk(2), "Nyquist") && contains(sk(3), "Nyquist") ...
            && all(arrayfun(@(P) isempty(P.layers.R), Fe2.panels)), ...
            sprintf('a spectrogram baseline no moving window lies wholly inside, and fpass above a layer''s Nyquist (spikeFs 100; %g Hz LFP): validate passes, each layer is skipped with the reason ("%s")', ...
            fsL, sk(1)));
        % a range panel ignores the panel's window: a "between" window of pre = post = 0 does not matter
        cs = cs.addFigure(struct('id', "rangedBetween", 'observe', struct('data', "units"), ...
            'window', struct('mode', "between", 'pre', 0, 'post', 0, 'stop', struct('line', "Stim", 'edge', "offset")), 'panels', {{ ...
            struct('id', "srb", 'type', "spectrum", 'rect', cellRect(1, 1, 1, 2), 'layers', lfpU, 'options', struct('timeBase', "range", 'segmentSec', 1)), ...
            struct('id', "crb", 'type', "coherence", 'rect', cellRect(1, 2, 1, 2), 'layers', [lfpA lfpF], 'options', struct('timeBase', "range", 'segmentSec', 1))}}));
        Ib = figIssues(cs);
        Ib = Ib(startsWith(Ib.Field, "rangedBetween."), :);
        Fb = rs.computeFigure(srcS, cs.figureFor("rangedBetween"), Observation=Ts(1, :));
        Lb = Fb.panels(1).layers;
        Lcb = Fb.panels(2).layers;
        check(~any(Ib.Severity == "error") && Lb.skip == "" && Lb.R.timeBase.mode == "range" && all([Lcb.skip] == "") ...
            && Lcb(1).R.kind == "chronuxCoherence" && Lcb(1).R.timeBase.mode == "range", ...
            'range spectrum and coherence panels under a "between" window of pre = post = 0 compute: the window they do not use is not checked');

        % drawing
        hS = renderFigure(Fs, specS, fig);
        drawnow;
        axOf = @(id) hS.panels([hS.panels.id] == id).axes;
        want = 10 * log10(Rl.S(:, 1, 1));
        tr = findobj(axOf("spec_lfp"), 'Tag', 'trace');
        dbOk = any(arrayfun(@(h) numel(h.YData) == numel(want) && max(abs(h.YData(:) - want(:))) < 1e-6, tr));
        check(dbOk && string(axOf("spec_lfp").XLabel.String) == "Frequency (Hz)" && startsWith(string(axOf("spec_lfp").YLabel.String), "Power (dB re 1 ") ...
            && ~isempty(findall(axOf("spec_lfp"), 'Tag', 'sem')) && ~isempty(findall(axOf("spec_unit"), 'Tag', 'rateLine')), ...
            'a spectrum drawn in dB (10 log10 of its power) over its band, x Frequency (Hz); the spike spectrum''s rate line');
        as = axOf("sgram");
        ar = axOf("ras");
        cb = findobj(hS.layout, 'Type', 'colorbar', 'Tag', 'colorbar');
        check(isequal(xlim(ar), [-0.2 0.8]) && isequal(xlim(as), [-0.2 0.8]) && isempty(ar.XTickLabel) && string(as.XLabel.String) == "Time (s)" ...
            && ~isempty(findobj(as, 'Tag', 'image')) && string(as.YLabel.String) == "Frequency (Hz)" && any(arrayfun(@(c) strcmp(c.Location, 'east'), cb)), ...
            'a spectrogram shares the time axis with the raster above it (the raster''s tick labels go), its color bar inside');
        pxs = hS.panels([hS.panels.id] == "coh_lfp").extraAxes;
        ac = axOf("coh_lfp");
        check(isscalar(pxs) && isgraphics(pxs) && isequal(ylim(pxs), [-pi pi]) && ~isempty(findall(pxs, 'Tag', 'phase')) && isequal(ylim(ac), [0 1]) ...
            && ~isempty(findall(ac, 'Tag', 'confLine')) && numel(findobj(ac, 'Tag', 'channelTrace')) >= 2 && string(getappdata(pxs, 'PlotTile')) == "coh_lfp" ...
            && string(pxs.XLabel.String) == "Frequency (Hz)" && ac.Parent == hS.layout && pxs.Parent == hS.layout ...
            && abs(ac.Position(2) - pxs.Position(2) - pxs.Position(4)) < 0.5 && abs(ac.Position(4) - 2 * pxs.Position(4)) < 0.5 ...
            && abs(ac.Position(1) - pxs.Position(1)) < 0.5 && isempty(ac.XTickLabel), ...
            'a coherence panel: magnitude 0-1 with its confidence lines, the phase axes flush under it (a third of the panel), both tagged with the panel id');
        C = PlotAesthetics.components(hS.layout);
        bad = C.Role == "" | ~ismember(C.Role, roles);
        check(~any(bad), sprintf('every component of the spectral figure is tagged with a known role (%d components%s)', height(C), ...
            strjoin("; untagged " + C.Type(bad) + " " + C.Role(bad), "")));
        hu = renderFigure(Fu, Fu.spec, axes(fig));
        check(isscalar(hu.axes) && isempty(hu.panels.extraAxes) && ~isempty(findobj(hu.axes, 'Tag', 'trace')), ...
            'a coherence panel drawn into one axes: the magnitude, no phase axes');

        % a logarithmic frequency axis: the drawing's alone (nothing computed again), each bin at its frequency
        specL = specS;
        kgL = find([specL.panels.id] == "sgram");
        specL.panels(kgL).options.freqScale = "log";
        hL = renderFigure(Fs, specL, fig);
        drawnow;
        aL = hL.panels([hL.panels.id] == "sgram").axes;
        imL = findobj(aL, 'Tag', 'image');
        gL = min(max(1, round(specL.panels(kgL).options.group)), nG);
        fpL = Rg.f(Rg.f > 0);
        ycL = linspace(imL.YData(1), imL.YData(end), size(imL.CData, 1));   % the rows' centers, log10 Hz
        [~, r20] = min(abs(ycL - log10(20)));
        [~, b20] = min(abs(Rg.f - 10 ^ ycL(r20)));   % the bin that row lies in
        rlL = string(getappdata(imL, 'RowLabels'));
        tkL = reshape(str2double(string(aL.YTickLabel)), 1, []);
        check(isscalar(imL) && isequaln(figureDataSpec(specL), figureDataSpec(specS)) ...
            && max(abs(imL.CData(r20, :) - 10 * log10(Rg.S(:, b20, 1, gL)).')) < 1e-9 && abs(Rg.f(b20) - 20) <= mean(diff(Rg.f)) / 2 + 1e-9 ...
            && max(abs(ylim(aL) - log10(reshape(fpL([1 end]), 1, 2)))) < 1e-9 && numel(tkL) >= 3 && all(ismember(tkL, [1 2 5 10 20 50 100])) ...
            && numel(rlL) == size(imL.CData, 1) && rlL(r20) == sprintf("%.3g Hz", Rg.f(b20)) && string(aL.YLabel.String) == "Frequency (Hz)", ...
            ['a spectrogram with freqScale "log": the same compute (figureDataSpec), rows evenly spaced in log10 Hz from the first ' ...
            'bin above 0 Hz, the row at 20 Hz the 20 Hz bin''s dB, ticks at 2, 5, 10, 20 ... labeled in Hz, each row''s frequency for the data tips']);
        prefsL = AppPrefs.useTemporary();   % the default tip fields
        hTl = renderFigure(Fs, specS, fig, DataTips=true);   % freqScale "linear"
        imT = findobj(hTl.panels([hTl.panels.id] == "sgram").axes, 'Tag', 'image');
        bT = numel(Rg.f) - 1;   % a frequency bin
        LTl = FigureDataTips.tipText(imT, [Rg.t(1) Rg.f(bT)]);
        clear prefsL
        check(any(LTl == sprintf("Frequency: %.4g Hz", Rg.f(bT))), ...
            sprintf('a spectrogram''s data tip on a linear frequency axis: the row''s frequency, not its number (%s)', strjoin(LTl, " | ")));
        kfL = find([cs.Figures.id] == "spectral", 1);
        cBad = cs;
        cBad.Figures(kfL).panels([cBad.Figures(kfL).panels.id] == "sgram").options.freqScale = "ln";
        Ibad = figIssues(cBad);
        check(any(Ibad.Field == "spectral.sgram.options.freqScale" & Ibad.Severity == "error") ...
            && ~any(figIssues(cs).Field == "spectral.sgram.options.freqScale"), 'validate: a spectrogram''s freqScale is "linear" or "log"');

        % a coherence panel's log frequency axis: the drawing's alone, the 0 Hz bin left out, the phase strip alike
        specC = specS;
        kcL = find([specC.panels.id] == "coh_lfp");
        check(string(specC.panels(kcL).options.freqScale) == "linear", 'a coherence panel''s freqScale is "linear" by default');
        specC.panels(kcL).options.freqScale = "log";
        hC = renderFigure(Fs, specC, fig);
        drawnow;
        pC = hC.panels([hC.panels.id] == "coh_lfp");
        aC = pC.axes;
        pxC = pC.extraAxes;
        trC = findobj(aC, 'Tag', 'trace');
        if isempty(trC); trC = findobj(aC, 'Tag', 'channelTrace'); end
        xC = cell2mat(arrayfun(@(h) reshape(double(h.XData), 1, []), trC(:).', 'UniformOutput', false));
        xC = xC(isfinite(xC));   % (the legend's stand-in lines are NaN)
        check(isequaln(figureDataSpec(specC), figureDataSpec(specS)) && aC.XScale == "log" && pxC.XScale == "log" ...
            && all(xC > 0) && all(xlim(aC) > 0) && isequal(xlim(aC), xlim(pxC)) && ~isempty(findall(aC, 'Tag', 'confLine')), ...
            sprintf(['a coherence panel with freqScale "log": the same compute (figureDataSpec), a log x axis on the magnitude and the phase, ' ...
            'the 0 Hz bin left out (spec %d, scales %s/%s, min x %g, xlim %s | %s, confLine %d)'], ...
            isequaln(figureDataSpec(specC), figureDataSpec(specS)), aC.XScale, pxC.XScale, min([xC Inf]), mat2str(xlim(aC)), mat2str(xlim(pxC)), ...
            numel(findall(aC, 'Tag', 'confLine'))));
        cBadC = cs;
        cBadC.Figures(kfL).panels([cBadC.Figures(kfL).panels.id] == "coh_lfp").options.freqScale = "ln";
        check(any(figIssues(cBadC).Field == "spectral.coh_lfp.options.freqScale" & figIssues(cBadC).Severity == "error"), ...
            'validate: a coherence panel''s freqScale is "linear" or "log"');

        % phase coherence (ITPC) panels: over time under a raster (a coherogram on its time axis), and by frequency
        cs = cs.addFigure(struct('id', "itpcs", 'observe', struct('data', "units"), 'panels', {{ ...
            struct('id', "ras", 'type', "raster", 'rect', cellRect(1, 1, 3, 1), 'layers', unitU), ...
            struct('id', "itt", 'type', "itpc", 'rect', cellRect(2, 1, 3, 1), 'layers', lfpU, 'options', struct('overTime', true, ...
                'freqScale', "log", 'fpass', [4 60], 'movingwin', [0.25 0.025], 'TW', 1, 'K', 1)), ...
            struct('id', "itf", 'type', "itpc", 'rect', cellRect(3, 1, 3, 1), 'layers', lfpB)}}));
        Ii = figIssues(cs);
        Ii = Ii(startsWith(Ii.Field, "itpcs."), :);
        specI = cs.figureFor("itpcs");
        FI = rs.computeFigure(srcS, specI, Observation=Ts(1, :));
        Lt = FI.panels(2).layers;
        Lf = FI.panels(3).layers;
        Rt = Lt.R;
        Rf = Lf.R;
        check(isempty(Ii) && specI.panels(2).sharesTime && ~specI.panels(3).sharesTime && Lt.skip == "" && Rt.kind == "phaseCoherence" ...
            && Rt.overTime && isequal(size(Rt.C, [1 2 3 4]), [numel(Rt.t) numel(Rt.f) 1 nG]) && all(Rt.t > -0.2 & Rt.t < 0.8) ...
            && all(Rt.f >= 4 & Rt.f <= 60) && Lt.meta.recordingChannel == Ts.channel(1) && Rt.tapers.K == 1 && isempty(Rt.Clo), ...
            'a phase coherence panel over time: the ITPC of the observed unit''s LFP channel over the moving window, one taper, per group');
        check(Lf.skip == "" && ~Rf.overTime && isequal(size(Rf.C, [1 2 3]), [numel(Rf.f) 2 nG]) && ~isempty(Rf.Clo) ...
            && all(isfinite(Rf.confC(:))) && all(Rf.C(:) >= 0 & Rf.C(:) <= 1 + 1e-12) && numel(Rf.names) == 2 && all(Rf.f > 0), ...
            'a phase coherence panel by frequency: two fixed LFP columns, 0 to 1, the jackknife bars and the level of random phases');
        hI = renderFigure(FI, specI, fig);
        drawnow;
        axI = @(id) hI.panels([hI.panels.id] == id).axes;
        at = axI("itt");
        af = axI("itf");
        cbI = findobj(hI.layout, 'Type', 'colorbar', 'Tag', 'colorbar');
        tkI = reshape(str2double(string(at.YTickLabel)), 1, []);
        check(isequal(xlim(at), [-0.2 0.8]) && isequal(xlim(axI("ras")), [-0.2 0.8]) && ~isempty(findobj(at, 'Tag', 'image')) ...
            && any(arrayfun(@(c) string(c.Label.String) == "ITPC", cbI)) && isequal(clim(at), [0 1]) && string(at.YLabel.String) == "Frequency (Hz)" ...
            && ~isempty(tkI) && all(ismember(tkI, [1 2 5 10 20 50 100])), ...
            'over time: an image on the raster''s time axis, 0 to 1 with an "ITPC" color bar, its log frequency axis labeled in Hz');
        check(isequal(ylim(af), [0 1]) && ~isempty(findall(af, 'Tag', 'confLine')) && ~isempty(findall(af, 'Tag', 'sem')) ...
            && numel(findobj(af, 'Tag', 'channelTrace')) >= 2 && string(af.XLabel.String) == "Frequency (Hz)" && string(af.YLabel.String) == "ITPC", ...
            'by frequency: a trace per channel (colored along the colormap), the jackknife band, the dashed level, y "ITPC" 0 to 1');
        CI = PlotAesthetics.components(hI.layout);
        badI = CI.Role == "" | ~ismember(CI.Role, roles);
        check(~any(badI), sprintf('every component of the phase coherence figure is tagged with a known role (%d components%s)', height(CI), ...
            strjoin("; untagged " + CI.Type(badI) + " " + CI.Role(badI), "")));
        specI2 = specI;
        specI2.panels(3).options.stack = "groups";
        specI2.panels(3).options.freqScale = "log";
        hI2 = renderFigure(FI, specI2, fig);
        drawnow;
        af2 = hI2.panels([hI2.panels.id] == "itf").axes;
        check(isequaln(figureDataSpec(specI2), figureDataSpec(specI)) && af2.XScale == "log" && ~isempty(findall(af2, 'Tag', 'stackBase')), ...
            'by frequency, stacked by group on a log frequency axis: the drawing''s alone (the same compute), a row per group');

        % four channels or pairs (the computed ones repeated): four colors, never one twice, and the groups' line styles
        % as gray entries for the legend
        cases = {FI, specI, "itf"; Fs, specS, "coh_lfp"; Fs, specS, "spec_lfp"};
        for q = 1:size(cases, 1)
            FQ = cases{q, 1};
            idQ = cases{q, 3};
            kq = find([FQ.panels.id] == idQ, 1);
            RQ = FQ.panels(kq).layers(1).R;
            four = ones(1, 4);
            for f = ["C" "Clo" "Chi" "phi" "S" "Slo" "Shi"]
                if isfield(RQ, f) && ~isempty(RQ.(f)); RQ.(f) = RQ.(f)(:, four, :); end
            end
            namesQ = ["q1" "q2" "q3" "q4"];
            if isfield(RQ, 'confC'); RQ.confC = RQ.confC(four, :); end
            if isfield(RQ, 'pairs'); RQ.pairs = RQ.pairs(four, :); RQ.pairs.label = namesQ(:); end
            RQ.names = namesQ;
            RQ.labels = namesQ;
            FQ.panels(kq).layers(1).R = RQ;
            hQ = renderFigure(FQ, cases{q, 2}, fig);
            aQ = hQ.panels([hQ.panels.id] == idQ).axes;
            hl = findobj(aQ, 'Tag', 'channelTrace');
            drawnQ = arrayfun(@(h) any(isfinite(h.YData(:))), hl);
            colQ = cell2mat(arrayfun(@(h) h.Color, reshape(hl(drawnQ), [], 1), 'UniformOutput', false));
            grayQ = arrayfun(@(h) isequal(h.Color, [0.4 0.4 0.4]), hl(~drawnQ));
            nGq = height(RQ.groups);
            lgQ = findall(fig, 'Type', 'legend');
            lgQ = string(lgQ(1).String);
            wantGray = 0;
            if nGq > 1; wantGray = nGq; end
            check(nnz(drawnQ) == 4 * nGq && size(unique(colQ, 'rows'), 1) == 4 && all(ismember(namesQ, lgQ)) ...
                && nnz(grayQ) == wantGray && (nGq < 2 || all(ismember(string(RQ.groups.label) + " (line style)", lgQ))), ...
                sprintf(['%s with four channels or pairs: four colors (%d), each named in the legend, the %d groups'' line ' ...
                'styles as gray entries (%d)'], idQ, size(unique(colQ, 'rows'), 1), nGq, nnz(grayQ)));
        end

        % without Chronux on the path: the spectral panels say so, the others are drawn
        if cxAdded ~= ""
            rmpath(cxAdded);
            [~, LRoff] = figureSkipReason(srcS, specS);
            Foff = rs.computeFigure(srcS, specS, Observation=Ts(1, :));
            FIoff = rs.computeFigure(srcS, specI, Observation=Ts(1, :));
            addpath(cxAdded);
            itpcOff = FIoff.panels([FIoff.panels.type] == "itpc");
            check(all(arrayfun(@(P) P.skip == "" && all([P.layers.skip] == ""), itpcOff)) && numel(itpcOff) == 2, ...
                'Chronux off the path: a phase coherence panel still computes (phaseCoherence needs no Chronux)');
            spectral = ismember([Foff.panels.type], ["spectrum" "spectrogram" "coherence"]);
            offOk = all(arrayfun(@(P) P.skip == "Chronux is not on the path" && all([P.layers.skip] == "Chronux is not on the path"), Foff.panels(spectral)));
            hOff = renderFigure(Foff, specS, fig);
            notes = signText(hOff.layout);
            check(offOk && Foff.panels(pid == "ras").layers.skip == "" && any([LRoff.reason] == "Chronux is not on the path") ...
                && contains(notes, "Chronux is not on the path"), ...
                'Chronux off the path: every spectral panel is skipped with "Chronux is not on the path" (and says so), the raster is drawn');
        else
            fprintf('  SKIP: Chronux was on the path before the suite (not toolboxes/chronux): the check without it is left out\n');
        end
    end
    rmpathQuiet(cxAdded);
end

%% ============================================================================ session figures
if S.sec("10", "session figures: one figure across datasets")
    sroot = string(root) + "_sessions";
    cleanSessions = onCleanup(@() rmdirQuiet(sroot));
    FS2 = makeAnalysisFixture(sroot, Scenarios=["clean" "late-start"], NumTrials=12);
    sc = EphysAnalysisConfig();
    sc.Source.Root = FS2.proj;
    sc.Defaults.EventRef.line = "Stim";
    sc.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    sc.Defaults.Selection.groupBy = "Depth";
    sc = sc.addFigure("rasterPsth", Id="srp");
    sc.Figures(1).sessions.enabled = true;
    sc = sc.addFigure("continuous", Id="sct");
    sc.Figures(2).sessions.enabled = true;
    rq = EphysAnalysisRunner(sc, LogFcn=[]);
    check(isempty(sc.enabledFigures()) && isequal(sc.enabledSessionFigures(), ["srp" "sct"]) && sc.isSessionFigure("srp") ...
        && isequal(sc.sessionFigureIds(), ["srp" "sct"]), 'session figures are listed apart: enabledFigures (per dataset) leaves them out');
    sp1 = sc.figureFor("srp");
    [Tq, Sq, srcQ] = rq.sessionFigureObservations(sp1);
    perOwn = cellfun(@(s) figureObservations(s, setfield(sp1, 'observe', setfield(sp1.observe, 'perGroup', false))), srcQ, 'UniformOutput', false); %#ok<SFLD>
    chs = intersect(perOwn{1}.channel, perOwn{2}.channel);
    okIds = true;
    for i = 1:height(Tq)
        for s = 1:2
            okIds = okIds && isequal(sort(Tq.unitIds{i}{s}(:)), sort(perOwn{s}.unitId(perOwn{s}.channel == Tq.channel(i))));
        end
    end
    check(height(Sq) == 2 && all(Sq.status == "done") && height(Tq) >= 1 && all(Tq.kind == "unit") && all(startsWith(Tq.label, "site ch ")) ...
        && all(ismember(Tq.channel(Tq.nSessions == 2), chs)) && all(Tq.nSessions >= 1) && okIds ...
        && all(cellfun(@(P) height(P) == 2 && islogical(P.present), Tq.perSession)), ...
        sprintf('figureSessionObservations by site: %d sites ("%s", ...), each session''s units on the channel', height(Tq), Tq.label(1)));
    both = find(Tq.nSessions == 2, 1);
    sc2 = sc; sc2.Figures(1).sessions.minSessions = 2;
    Tq2 = figureSessionObservations(srcQ, sc2.figureFor("srp"));
    check(~isempty(both) && height(Tq2) == nnz(Tq.nSessions == 2) && all(Tq2.nSessions == 2), 'minSessions 2 keeps the sites both sessions hold');

    % the stars across sessions: a match is starred when it is starred on any of its sessions, and Starred only keeps it whole
    favQ = DatasetFavorites(srcQ{1});
    cleanStarsQ = onCleanup(@() deleteQuiet(favQ.File));
    check(~any(Tq.starred), 'figureSessionObservations: no star, no starred match');
    favQ.star("unit", Tq.unitIds{both}{1}(1));   % starred on the first session only
    TqA = figureSessionObservations(srcQ, sp1);
    spQ = sp1; spQ.observe.starred = true;
    TqS = figureSessionObservations(srcQ, spQ);
    check(isequal(TqA.starred, (1:height(TqA)).' == both) && isscalar(TqS.channel) && TqS.channel == Tq.channel(both) ...
        && TqS.nSessions == 2 && TqS.starred && all(TqS.perSession{1}.present) && ~TqS.perSession{1}.starred(2), ...
        'a site starred on one session is starred; Starred only keeps it, still drawn on both sessions');
    capQ = figureCaption(spQ, TqS, Sessions=Sq);
    capQ2 = figureCaption(sp1, TqA, Sessions=Sq);
    check(contains(capQ, Tq.label(both) + " (starred) across 2 sessions") && contains(capQ2, "matched by site; 1 starred) across 2 sessions"), ...
        "figureCaption across sessions: " + capQ + " / " + capQ2);
    favQ.star("unit", Tq.unitIds{both}{1}(1), false);

    % observations by a mapping file
    mapFile = fullfile(sroot, "unit_map.csv");
    P1 = Tq.perSession{both};
    M = table(["cellA"; "cellB"], [P1.unitId(1); P1.unitId(1)], [P1.unitId(2); NaN], 'VariableNames', ["cell" Sq.key(1) Sq.key(2)]);
    writeUnitMapping(mapFile, M, Overwrite=true);
    sm = sc; sm.Figures(1).sessions.match = "mapping"; sm.Figures(1).sessions.mappingFile = mapFile;
    Tm = figureSessionObservations(srcQ, sm.figureFor("srp"));
    check(isequal(Tm.label, ["cellA"; "cellB"]) && isequal(Tm.nSessions, [2; 1]) && Tm.unitIds{1}{1} == P1.unitId(1) ...
        && Tm.unitIds{1}{2} == P1.unitId(2) && isempty(Tm.unitIds{2}{2}) && ~Tm.perSession{2}.present(2), ...
        'figureSessionObservations by mapping: a row per cell, each session''s unit from its column (none where empty)');

    % a raster + PSTH merged over the two sessions: a color per session
    [resQ, SQ, ~, FsQ] = rq.computeSessionFigure("srp", [], Observation=Tq(both, :));
    Fq = resQ(1).F;
    Rq = Fq.panels(2).layers(1).R;
    Rr = Fq.panels(1).layers(1).R;
    own = arrayfun(@(s) FsQ{s}.panels(2).layers(1).R, 1:2);
    check(isscalar(resQ) && resQ(1).status == "done" && all(SQ.status == "done") && height(Fq.sessions) == 2 && Fq.nSessions == 2 ...
        && height(Rq.sessions) == 2 && height(Rq.groups) == 2 && Rq.sessionSeries.mode == "session" && size(Rq.rate, 2) == 1 ...
        && isequaln(Rq.rate(:, 1, 1), own(1).rate) && isequaln(Rq.rate(:, 1, 2), own(2).rate) && ~isequal(Rq.groups.color(1, :), Rq.groups.color(2, :)) ...
        && height(Fq.epochs) == height(FsQ{1}.epochs) + height(FsQ{2}.epochs) && contains(Fq.dataset, "2 sessions") ...
        && height(Rr.epochs) == height(Fq.epochs) && isscalar(Rr.raster) && Fq.observation.label == Tq.label(both), ...
        'computeSessionFigure: each session''s PSTH of its unit on the site is one series of the merged layer (sessions, colors, every epoch)');
    fgS = figure('Visible', 'off', 'Position', [0 0 900 700]);
    closeS = onCleanup(@() close(fgS));
    hq = renderFigure(Fq, sp1, fgS, Editable=false);
    Cq = PlotAesthetics.components(hq.layout);
    check(contains(hq.title, "(2 sessions, " + height(Fq.epochs) + " epochs)") && all(ismember(Cq.Role(Cq.Role ~= ""), roles)) && all(Cq.Role ~= "") ...
        && numel(findall(fgS, 'Type', 'Legend')) >= 1, sprintf('the merged figure renders: "%s", every component a known role', hq.title));

    % series "all" with members; trial groups combined by line style
    sa = sc; sa.Figures(1).sessions.series = "all"; sa.Figures(1).sessions.showMembers = true;
    ra = EphysAnalysisRunner(sa, LogFcn=[]);
    resA = ra.computeSessionFigure("srp", [], Observation=Tq(both, :));
    Ra = resA(1).F.panels(2).layers(1).R;
    clf(fgS);
    renderFigure(resA(1).F, sa.figureFor("srp"), fgS, Editable=false);
    check(height(Ra.groups) == 1 && Ra.groups.label == "All sessions" && isequal(size(Ra.members.rate), [size(Ra.rate, 1) 1 2]) ...
        && numel(findall(fgS, 'Tag', 'memberLine')) == 2 && ismember("memberLine", roles), ...
        'series "all" with showMembers: one series, each session a pale memberLine under it');
    sb = sc; sb.Figures(1).sessions.trialGroups = "combine";
    rb = EphysAnalysisRunner(sb, LogFcn=[]);
    resB = rb.computeSessionFigure("srp", [], Observation=Tq(both, :));
    Rb = resB(1).F.panels(2).layers(1).R;
    clf(fgS);
    renderFigure(resB(1).F, sb.figureFor("srp"), fgS, Editable=false);
    styles = unique(string(get(findall(fgS, 'Tag', 'rate', 'Type', 'line'), 'LineStyle')));
    check(ismember("lineStyle", string(Rb.groups.Properties.VariableNames)) && height(Rb.groups) > 2 && numel(unique(Rb.groups.base)) == 2 ...
        && numel(styles) >= 2 && figureSessionSpec(sb.figureFor("srp")).panels(2).options.histStyle == "line", ...
        sprintf('trialGroups "combine": %d series (session x group), the groups drawn in %d line styles', height(Rb.groups), numel(styles)));
    sbh = sb.figureFor("srp");
    sbh.panels(2).options.display = "heatmap";
    clf(fgS);
    hbh = renderFigure(resB(1).F, sbh, fgS, Editable=false);
    imb = findall(hbh.axes(2), 'Type', 'image');
    [~, rnb] = rowLabels(Rb);
    Cb = PlotAesthetics.components(hbh.layout);
    check(isscalar(imb) && size(imb.CData, 1) == height(Rb.groups) && string(hbh.axes(2).YLabel.String) == rnb ...
        && isempty(findall(fgS, 'Tag', 'memberLine')) && all(Cb.Role ~= "") && all(ismember(Cb.Role, roles)), ...
        sprintf('a merged PSTH as a heat map: a row per series (%d, named "%s"), every part a known role', height(Rb.groups), rnb));

    % a continuous figure by channel
    spc = sc.figureFor("sct");
    [Tc2, ~, srcC] = rq.sessionFigureObservations(spc);
    resC = rq.computeSessionFigure("sct", [], Observation=Tc2(1, :));
    Rc = resC(1).F.panels(1).layers(1).R;
    clf(fgS);
    renderFigure(resC(1).F, spc, fgS, Editable=false);
    check(all(Tc2.kind == "channel") && all(Tc2.nSessions == 2) && resC(1).status == "done" && Rc.kind == "evoked" && size(Rc.mean, 2) == 1 ...
        && height(Rc.groups) == 2 && Rc.sessionSeries.match == "channel" && numel(srcC) == 2, ...
        sprintf('a continuous session figure by channel: "%s" across both sessions, one channel, a series each', Tc2.label(1)));

    % a member session's trace in a stack of channels: its data tip gives its own amplitude, not its place on the axis
    sk = sc; sk.Figures(2).sessions.series = "all"; sk.Figures(2).sessions.showMembers = true;
    sk.Figures(2).panels(1).options.stack = "items";
    spk = sk.figureFor("sct");
    rmk = EphysAnalysisRunner(sk, LogFcn=[]);
    resK = rmk.computeSessionFigure("sct", [], Observation=Tc2(1, :));
    Mk = double(reshape(resK(1).F.panels(1).layers(1).R.members.mean, [], 2));   % [nTime x 2 sessions]
    [~, iK] = max(abs(Mk(:, 1)));
    prefsK = AppPrefs.useTemporary();   % the default tip fields
    clf(fgS);
    renderFigure(resK(1).F, spk, fgS, Editable=false, DataTips=true);
    mlK = findall(fgS, 'Tag', 'memberLine');
    gotK = NaN(1, numel(mlK));
    for q = 1:numel(mlK)
        LK = FigureDataTips.tipText(mlK(q), iK);
        gotK(q) = str2double(extractBefore(extractAfter(LK(2), ": ") + " ", " "));   % the lines: the time, the amplitude, ...
    end
    clear prefsK
    check(numel(gotK) == 2 && all(abs(sort(gotK) - sort(Mk(iK, :))) <= 1e-3 * max(abs(Mk(iK, :)))), ...
        sprintf('a stacked member session''s data tip: its own amplitude (%s; the sessions'' means there: %s)', ...
        mat2str(gotK, 4), mat2str(Mk(iK, :), 4)));

    % facet "subject" and trialGroups "each": several figures
    se = sc; se.Figures(1).sessions.trialGroups = "each"; se.Figures(1).sessions.facet = "subject";
    spe = se.figureFor("srp");
    Sx = Sq; Sx.subject(2) = "SYNTH-99";   % two subjects
    resE = figureSessionCompute(srcQ, Sx, spe, Observation=Tq(both, :));
    facetsE = unique([resE.facet]);
    check(numel(resE) > 2 && numel(facetsE) == 2 && all([resE.group] ~= "") && all(contains([resE.label], " / ")), ...
        sprintf('facet "subject" x trialGroups "each": %d figures over %d subjects, one per trial group', numel(resE), numel(facetsE)));
    okE = resE([resE.status] == "done");
    check(~isempty(okE) && all(arrayfun(@(e) e.F.observation.groupLabel == e.group && height(e.F.panels(2).layers(1).R.groups) == 1, okE)), ...
        'each figure of a trial group holds that group alone, named in its observation');

    % unsupported panels: skipped with the reason, an error to validate, a skip reason
    su = sc;
    fu = su.Figures(1);
    fu = EphysAnalysisConfig.placePanel(fu, struct('id', "pm", 'type', "probemap"), "right", "psth_1");
    su.Figures(1) = fu;
    Iu = su.validate(CheckPaths=false);
    spu = su.figureFor("srp");
    resU = figureSessionCompute(srcQ, Sq, spu, Observation=Tq(both, :));
    pu = resU(1).F.panels([resU(1).F.panels.id] == "pm");
    check(any(Iu.Section == "Figures" & Iu.Field == "srp.pm.type" & Iu.Severity == "error" ...
        & Iu.Message == "A session figure cannot hold probe map panels: combineSessions does not merge them across sessions.") ...
        && pu.skip == "probe map panels are not merged across sessions" ...
        && figureSessionSkipReason(spu, ["" ""]) == "probe map panels are not merged across sessions" && resU(1).status == "done", ...
        'a probe map in a session figure: a validate error, the panel skipped with the reason (its label, no article), the rest drawn');

    % an event-trace panel in a session figure: every session's epochs, the sessions as its groups
    st = sc;
    etP = struct('id', "et", 'type', "eventTrace", 'layers', EphysAnalysisConfig.defaultLayer("eventTrace"), ...
        'options', struct('trials', "rows", 'colorBy', "group"));
    st.Figures(1) = EphysAnalysisConfig.placePanel(st.Figures(1), etP, "right", "psth_1");
    It = st.validate(CheckPaths=false);
    spt = st.figureFor("srp");
    [resT, ~, FsT] = figureSessionCompute(srcQ, Sq, spt, Observation=Tq(both, :));
    kT = find([resT(1).F.panels.id] == "et");
    RT = resT(1).F.panels(kT).layers(1).R;
    ownT = cellfun(@(f) f.panels(kT).layers(1).R, FsT, 'UniformOutput', false);
    nOwn = cellfun(@(r) r.nEpochs, ownT);
    clf(fgS);
    hT = renderFigure(resT(1).F, spt, fgS, Editable=false);
    bT = findall(hT.panels(kT).axes, 'Tag', 'eventBar', 'Type', 'patch');
    bT = bT(arrayfun(@(x) any(isfinite(x.Vertices(:))), bT));   % not the legend's swatches
    gT = string(arrayfun(@(x) string(getappdata(x, 'PlotGroup')), bT));
    check(~any(It.Field == "srp.et.type") && figureSessionSkipReason(spt, ["" ""]) == "" && resT(1).status == "done" ...
        && resT(1).F.panels(kT).skip == "" && RT.kind == "eventTrace" && RT.nEpochs == sum(nOwn) && numel(RT.on) == numel(ownT{1}.on) + numel(ownT{2}.on) ...
        && isequal(RT.epoch, [ownT{1}.epoch; nOwn(1) + ownT{2}.epoch]) && isequal(RT.epochGroup, [ones(nOwn(1), 1); 2 * ones(nOwn(2), 1)]) ...
        && height(RT.groups) == 2 && isequal(sort(gT(:)), sort(string(RT.groups.label(:)))), ...
        sprintf(['an event-trace panel in a session figure: merged as a raster is (%d + %d epochs, a sub-row each), ' ...
        'its bars in each session''s color'], nOwn(1), nOwn(2)));
    check(figureSessionSkipReason(sp1, ["" "no line Stim"], Labels=["a" "b"]) == "" && contains(figureSessionSkipReason(sc2.figureFor("srp"), ["" "no line Stim"], Labels=["a" "b"]), "fewer than 2") ...
        && figureSessionSkipReason(setfield(sp1, 'enabled', false), ["" ""]) == "disabled", ...
        'figureSessionSkipReason: minSessions against the sessions'' own reasons; disabled'); %#ok<SFLD>
    evS = sc; evS.Figures(1).panels(1).layers(end+1) = EphysAnalysisConfig.defaultLayer("raster");
    evS.Figures(1).panels(1).layers(end).source = "events"; evS.Figures(1).panels(1).layers(end).binding = "fixed";
    evS.Figures(1).panels(1).layers(end).event.line = "Stim";
    resV = figureSessionCompute(srcQ, Sq, evS.figureFor("srp"), Observation=Tq(both, :));
    check(resV(1).F.panels(1).layers(end).skip == "event marks are not drawn across sessions" && resV(1).F.panels(1).layers(1).skip == "", ...
        'events drawn as marks are skipped across sessions with the reason; the raster''s rows are drawn');

    % trialGroups "each" with minSessions 2: a group only one session holds is skipped, not drawn from one session.
    % The fixture's sessions ran the same depths, so session 2's first depth is moved (in a copy of its source)
    % to a depth only it ran: then each session holds a group the other lacks.
    srcG = srcQ;
    dep = srcG{2}.trials.Depth;
    d1 = dep(find(~ismissing(dep), 1));
    if isnumeric(dep); srcG{2}.trials.Depth(dep == d1) = max(dep) + 1000; else; srcG{2}.trials.Depth(dep == d1) = "elsewhere"; end
    sg = sc; sg.Figures(1).sessions.trialGroups = "each"; sg.Figures(1).sessions.minSessions = 2;
    spg = sg.figureFor("srp");
    resG = figureSessionCompute(srcG, Sq, spg, Observation=Tq(both, :));
    [~, Gq2] = selectTrials(srcG{2}, trialSelection(struct('groupBy', "Depth")));
    [~, Gq1] = selectTrials(srcG{1}, trialSelection(struct('groupBy', "Depth")));
    gl1 = string(Gq1.label); gl2 = string(Gq2.label);
    only1 = setxor(gl1, gl2);   % a depth only one of the sessions ran
    okG = true;
    for e = resG
        if ismember(e.group, only1)
            okG = okG && e.status == "skipped" && contains(e.message, "fewer than 2");
        elseif e.status == "done"
            okG = okG && e.F.nSessions == 2 && all(e.F.sessions.status == "done") && contains(e.F.dataset, "2 sessions") ...
                && sum(e.F.sessions.nEpochs) == height(e.F.epochs);
        end
    end
    check(okG && any([resG.status] == "done"), sprintf(['minSessions per trial group: a group held by one session is skipped ' ...
        '(%s), the others count only that group''s sessions and epochs'], strjoin(only1, ", ")));
    check(~isempty(only1), 'the fixture''s two sessions differ in their trial groups (the case above is not vacuous)');
    sg1 = sg; sg1.Figures(1).sessions.minSessions = 1;
    resG1 = figureSessionCompute(srcG, Sq, sg1.figureFor("srp"), Observation=Tq(both, :));
    e1 = resG1(ismember([resG1.group], only1));
    check(isempty(only1) || (~isempty(e1) && e1(1).status == "done" && e1(1).F.nSessions == 1 ...
        && any(e1(1).F.sessions.status == "missing") && contains(e1(1).F.dataset, "1 session")), ...
        'with minSessions 1 that group is drawn from its one session: nSessions 1, the other session "missing", the title''s count agrees');

    % trial panels across sessions: every session's per-trial values in one table, each in its series; the
    % statistics made again over them (trialPanelStats after the merge), so "session" groups by the sessions
    tsM = EphysAnalysisConfig.defaults("TrialMeasure");
    tsM.from = eventRef(line="Stim");
    tsM.to = eventRef(line="Platform", edge="offset");
    tsD = layerOf("trialDist"); tsD.measure = tsM;
    tsH = layerOf("trialHist"); tsH.measure = tsM;
    tsS = layerOf("trialScatter"); tsS.measure = tsM;
    sd = sc.addFigure(struct('panels', {{struct('id', "td", 'type', "trialDist", 'rect', [0 0.5 1 0.5], 'layers', tsD, ...
        'options', struct('categories', "session", 'series', "layer")), ...
        struct('id', "th", 'type', "trialHist", 'rect', [0 0 0.5 0.5], 'layers', tsH, 'options', struct('series', "session")), ...
        struct('id', "ts", 'type', "trialScatter", 'rect', [0.5 0 0.5 0.5], 'layers', tsS, ...
        'options', struct('series', "session", 'fit', "linear"))}}), Id="strial");
    kd = sd.figureIndex("strial");
    sd.Figures(kd).observe.data = "dataset";
    sd.Figures(kd).sessions.enabled = true;
    spd = sd.figureFor("strial");
    Td = figureSessionObservations(srcQ, spd);
    [resD, ~, FsD] = figureSessionCompute(srcQ, Sq, spd, Observation=Td(1, :));
    FD = resD(1).F;
    RD = FD.panels(1).layers(1).R;
    ownD = cellfun(@(f) f.panels(1).layers(1).R, FsD, 'UniformOutput', false);
    vD = RD.values.value;
    pD = NaN;
    if nnz(RD.values.session == 1) >= 2 && nnz(RD.values.session == 2) >= 2
        pD = ranksum(vD(RD.values.session == 1), vD(RD.values.session == 2));
    end
    check(isscalar(resD) && resD(1).status == "done" && RD.kind == "trialDist" && isequal(unique(RD.values.session).', [1 2]) ...
        && height(RD.values) == height(ownD{1}.values) + height(ownD{2}.values) && RD.n == height(RD.values) ...
        && isequal(RD.values.value, [ownD{1}.values.value; ownD{2}.values.value]) ...
        && isequal(RD.values.sessionKey, [repmat(Sq.key(1), height(ownD{1}.values), 1); repmat(Sq.key(2), height(ownD{2}.values), 1)]) ...
        && height(RD.categories) == 2 && isequal(RD.categories.label, Sq.label) && isequal(RD.values.category, RD.values.session) ...
        && height(RD.groups) == 2 && isequal(string(RD.groups.label), Sq.label) && isequal(RD.values.group, RD.values.session) ...
        && RD.drops.nNoB == ownD{1}.drops.nNoB + ownD{2}.drops.nNoB && RD.drops.nNoSeries == 0 ...
        && height(RD.sessions) == 2 && all(RD.sessions.status == "done") && RD.sessionSeries.match == "none" ...
        && isfinite(RD.stats.test(1).p) && abs(RD.stats.test(1).p - pD) < 1e-12 && isequaln(FD.panels(1).groups, RD.groups), ...
        sprintf(['a trial distribution across 2 sessions: %d + %d values stacked (session, sessionKey), categories "session" = ' ...
        'the sessions (%s), the series the sessions'' (pool), the rank-sum over the merged values (p = %.3g)'], ...
        height(ownD{1}.values), height(ownD{2}.values), strjoin(RD.categories.label, ", "), RD.stats.test(1).p));
    RH = FD.panels(2).layers(1).R;
    RS = FD.panels(3).layers(1).R;
    check(RH.kind == "trialHist" && height(RH.values) == height(RD.values) && height(RH.series) == 2 && isfinite(RH.stats.test(1).p) ...
        && RS.kind == "trialScatter" && isequal(unique(RS.values.session).', [1 2]) && all(isfinite(RS.values.x)) && height(RS.series) == 2 ...
        && numel(RS.stats.fit) == 2 && numel(RS.stats.corr) == 2 && RS.xLabel ~= "", ...
        'a trial histogram and a trial scatter merge too: series "session" two levels, the scatter''s fit and correlation per session');
    tsTxt = trialStatsText(FD);
    capD = figureCaption(spd, Td, Sessions=FD.sessions, Results={FD});
    check(numel(tsTxt) == 3 && startsWith(tsTxt(1), "td: " + Sq.label(1) + " ") && contains(tsTxt(1), "(n = ") ...
        && contains(tsTxt(1), "Rank-sum p = ") && contains(tsTxt(3), "Pearson r = ") && contains(tsTxt(3), "linear fit R") ...
        && contains(capD, "trial measure: " + trialMeasureLabel(tsM)) && contains(capD, "categories by session") ...
        && contains(capD, "across 2 sessions") && contains(capD, tsTxt(1)), ...
        "trialStatsText per trial panel and figureCaption Results=: " + tsTxt(1));
    % showN "ticks" over sessions: the same trial numbers in both sessions count once each per session. One category
    % that holds both sessions' trials (every Depth in one bin: by "groups" each pooled category is one session)
    sn = sd;
    sn.Figures(kd).panels(1).layers(1).measure.to = EphysAnalysisConfig.defaults("TrialMeasure").to;   % Stim onset -> Trial offset: nearly every trial has one
    sn.Figures(kd).panels(1).options.categories = "param";
    sn.Figures(kd).panels(1).options.categoryParam = "Depth";
    sn.Figures(kd).panels(1).options.categoryBins = 1;
    sn.Figures(kd).panels(1).options.showN = "ticks";
    spn = sn.figureFor("strial");
    resN = figureSessionCompute(srcQ, Sq, spn, Observation=Td(1, :));
    RN = resN(1).F.panels(1).layers(1).R;
    clf(fgS);
    hN = renderFigure(resN(1).F, spn, fgS, Editable=false);
    tickN = reshape(string(hN.panels(1).axes.XTickLabel), 1, []);
    trialsN = @(k, ses) numel(unique(RN.values.trial(RN.values.category == k & RN.values.session == ses & isfinite(RN.values.trial))));
    wantN = arrayfun(@(k) trialsN(k, 1) + trialsN(k, 2), 1:height(RN.categories));
    pooled = arrayfun(@(k) numel(unique(RN.values.trial(RN.values.category == k))), 1:height(RN.categories));
    check(isequal(tickN, reshape(string(RN.categories.label), 1, []) + " (n = " + wantN + ")") && any(wantN > pooled), ...
        "a merged trial distribution's tick counts are every session's trials: " + strjoin(tickN, ", "));
    for tgMode = ["each" "combine"]
        st2 = sd; st2.Figures(kd).sessions.trialGroups = tgMode;
        st2.Figures(kd).panels(1).options.categories = "groups";
        [resM, ~, FsM] = figureSessionCompute(srcQ, Sq, st2.figureFor("strial"), Observation=Td(1, :));
        ownM = cellfun(@(f) f.panels(1).layers(1).R, FsM, 'UniformOutput', false);
        nG = cellfun(@(r) height(r.groups), ownM);
        okM = all([resM.status] == "done");
        if tgMode == "each"
            Ge = unique([string(ownM{1}.groups.label); string(ownM{2}.groups.label)]);
            nIn = 0;
            for e = resM([resM.status] == "done")
                Re = e.F.panels(1).layers(1).R;
                okM = okM && height(Re.groups) == e.F.nSessions && all(Re.values.group >= 1) ...
                    && isequal(string(Re.groups.label(Re.values.group)), Sq.label(Re.values.session)) ...
                    && height(Re.categories) == height(Re.groups);   % the groups of the merged result: the sessions holding the group
                nIn = nIn + height(Re.values);
            end
            okM = okM && numel(resM) == numel(Ge) && nIn == nnz(ownM{1}.values.group > 0) + nnz(ownM{2}.values.group > 0);
            msg = sprintf('trialGroups "each": a figure per trial group (%d), each with the sessions holding it as its series, every grouped value once', numel(resM));
        else
            Rc = resM(1).F.panels(1).layers(1).R;
            okM = okM && isscalar(resM) && height(Rc.groups) == sum(nG) && ismember("lineStyle", string(Rc.groups.Properties.VariableNames)) ...
                && height(Rc.categories) == height(Rc.groups) && height(Rc.values) == height(ownM{1}.values) + height(ownM{2}.values) ...
                && all(Rc.values.group >= 1 & Rc.values.group <= height(Rc.groups)) ...
                && isequal(Rc.groups.base(Rc.values.group), Rc.values.session);
            % one trial group sliced from each session's own result (combineSessions Group=: sliceGroup)
            g1 = string(ownM{1}.groups.label(1));
            Rg = combineSessions(ownM, Sq, Group=g1);
            nWant = nnz(ownM{1}.values.group == 1) + nnz(ownM{2}.values.group == find(string(ownM{2}.groups.label) == g1, 1));
            okM = okM && Rg.kind == "trialDist" && height(Rg.values) == nWant && Rg.n == nWant && all(ismember(Rg.values.group, [1 2])) ...
                && height(Rg.groups) == 2 && Rg.sessionSeries.group == g1;
            msg = sprintf(['trialGroups "combine": a series per session and trial group (%d), categories "groups" = those series; ' ...
                'Group= slices one trial group from each session''s values (%s: %d)'], height(Rc.groups), g1, nWant);
        end
        check(okM, msg);
    end

    % site matching with different unit ids, and two units on one site (planted in session 2's sorting folder)
    u1 = P1.unitId(1);
    u2 = P1.unitId(2);
    dir2 = string(EphysDataset.resolvePhyDir(srcQ{2}.outputs.SortingDir));
    plantUnits(dir2, u2, 900, 901);   % session 2's unit on the site becomes 900, half its spikes 901: two units there
    rp = EphysAnalysisRunner(sc, LogFcn=[]);
    Tp = rp.sessionFigureObservations(sp1);
    r = find(Tp.channel == Tq.channel(both), 1);
    Pp = Tp.perSession{r};
    check(~isempty(r) && Pp.unitId(1) == u1 && ismember(Pp.unitId(2), [900 901]) && isequal(sort(Tp.unitIds{r}{2}(:)).', [900 901]) ...
        && ismember(u1, Tp.unitIds{r}{1}) && isnan(Tp.unitId(r)), ...
        sprintf('site matching: session 2''s units on ch %d are 900 and 901 (ids of their own), the first in probe order (%d) is drawn', ...
        Tq.channel(both), Pp.unitId(2)));
    [resP, ~, ~, FsP] = rp.computeSessionFigure("srp", [], Observation=Tp(r, :));
    Rp = resP(1).F.panels(2).layers(1).R;
    check(resP(1).status == "done" && size(Rp.rate, 2) == 1 && height(Rp.sessions) == 2 && all(Rp.sessions.status == "done") ...
        && Rp.meta.unitId(1) == u1 && FsP{2}.panels(2).layers(1).meta.unitId == Pp.unitId(2) ...
        && FsP{1}.panels(2).layers(1).meta.unitId == u1 && isequaln(Rp.rate(:, 1, 2), FsP{2}.panels(2).layers(1).R.rate), ...
        'the merged PSTH has one tile: session 1''s unit and session 2''s own (another id), the merged meta keeps session 1''s id');
    clear closeS
end

%% ============================================================================ stacks
if S.sec("11", "stacks and y limits: every panel type that stacks, one vocabulary; yLimMode auto / rows / batch / fixed")
    % the vocabulary: which types stack, how validate and adoptPanelOptions treat it
    sm = @EphysAnalysisConfig.stackModes;
    check(isequal(sm("psth"), ["off" "groups"]) && isequal(sm("continuous"), ["off" "groups" "items"]) ...
        && isequal(sm("heatmap"), sm("psth")) && isequal(sm("tuning"), sm("psth")) && isequal(sm("spectrum"), sm("psth")) ...
        && isequal(sm("spectrogram"), sm("psth")) && isequal(sm("coherence"), sm("psth")) ...
        && all(arrayfun(@(t) isempty(sm(t)), ["raster" "rate" "waveforms" "probemap" "corrmap" "eventTrace"])), ...
        'stackModes: PSTH, continuous (also items), heat map, tuning and the spectral types stack; raster, rate, waveforms, probe map, unit correlation and event traces do not');
    PTk = EphysAnalysisConfig.panelTypes();
    okDef = true;
    for t = reshape(PTk.Type, 1, [])
        o0 = PTk.DefaultOptions{PTk.Type == t};
        okDef = okDef && isfield(o0, 'stack') == ~isempty(sm(t));
        if isfield(o0, 'stack'); okDef = okDef && o0.stack == "off" && o0.stackSpacing == 1.1; end
    end
    check(okDef && ~isfield(PTk.DefaultOptions{PTk.Type == "continuous"}, 'display'), ...
        'every type that stacks has stack "off" and stackSpacing 1.1 by default, no other type has them; a continuous panel has no display');
    cv = EphysAnalysisConfig();
    cv.Source.Root = root;
    cv.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cv = cv.addFigure("psth", Id="p");
    cv = cv.addFigure("heatmap", Id="h");
    cv = cv.addFigure("spectrum", Id="s");
    v1 = cv; v1.Figures(1).panels.options.stack = "items";
    v2 = cv; v2.Figures(2).panels.options.rows = "trials"; v2.Figures(2).panels.layers(1).binding = "observation";
    v2.Figures(2).panels.options.stack = "groups";
    v3 = cv; v3.Figures(3).panels.options.stackSpacing = 0;
    v4 = cv; v4.Figures(3).panels.options.stack = "groups"; v4.Figures(3).panels.options.stackSpacing = 0.8;
    check(has(v1, "p.psth_1.options.stack", "error") && has(v2, "h.heatmap_1.options.stack", "warning") ...
        && has(v3, "s.spectrum_1.options.stackSpacing", "error") && ~any(startsWith(figIssues(v4).Field, "s.")), ...
        'validate: a stack the type does not take (items on a PSTH), a heat map of trials'' stack (a warning: not used), a positive stackSpacing (below 1 overlaps: fine)');
    ap = EphysAnalysisConfig.normalizeFigure(struct('panels', {{ ...
        struct('id', "p1", 'type', "psth", 'rect', cellRect(1, 1, 3, 1), 'options', struct('stack', "groups", 'stackSpacing', 1.4)), ...
        struct('id', "c1", 'type', "continuous", 'rect', cellRect(2, 1, 3, 1), 'options', struct('stack', "items")), ...
        struct('id', "r1", 'type', "rate", 'rect', cellRect(3, 1, 3, 1))}}));
    [ad, chg] = EphysAnalysisConfig.adoptPanelOptions(ap, "p1");
    [ad2, chg2] = EphysAnalysisConfig.adoptPanelOptions(ap, "c1");
    check(ad.panels(2).options.stack == "groups" && ad.panels(2).options.stackSpacing == 1.4 && ~isfield(ad.panels(3).options, 'stack') ...
        && isempty(setxor(chg([chg.id] == "c1").fields, ["stack" "stackSpacing"])) ...
        && ad2.panels(1).options.stack == "groups" && ad2.panels(1).options.stackSpacing == 1.4 && ismember("stack", chg2([chg2.id] == "p1").kept), ...
        'Apply to all panels: a PSTH''s stack goes to a continuous panel; a continuous panel''s "items" does not go to a PSTH, which keeps its own (kept "stack")');

    % the drawing, on section 7's "clean" dataset: every stacking type, its rows, their order, labels and roles
    fixtureA();
    drawTargets();
    ck = EphysAnalysisConfig();
    ck.Source.Root = FX.proj;
    ck.Defaults.EventRef.line = "Stim";
    ck.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    ck.Defaults.Selection.groupBy = "Depth";
    ck = ck.addFigure("psth", Id="k_psth");
    ck.Figures(end).panels(1).options.stack = "groups";
    ck = ck.addFigure("continuous", Id="k_cgroups");
    ck.Figures(end).panels(1).options.stack = "groups";
    ck = ck.addFigure("continuous", Id="k_citems");
    ck.Figures(end).panels(1).layers(1).binding = "fixed";
    ck.Figures(end).panels(1).layers(1).channels = [1 2 3];
    ck.Figures(end).panels(1).options.stack = "items";
    ck = ck.addFigure("heatmap", Id="k_heat");
    ck.Figures(end).panels(1).options.stack = "groups";
    ck = ck.addFigure("tuning", Id="k_tuning");
    ck.Figures(end).selection = EphysAnalysisConfig.defaults("TrialSelection");
    ck.Figures(end).selection.groupBy = "TrialType";
    ck.Figures(end).panels(1).options.param = "Depth";
    ck.Figures(end).panels(1).options.seriesParam = "TrialType";
    ck.Figures(end).panels(1).options.stack = "groups";
    kIds = ["k_psth" "k_cgroups" "k_citems" "k_heat" "k_tuning"];
    cxAdded = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        cxAdded = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(cxAdded);
    end
    cxBack = onCleanup(@() rmpathQuiet(cxAdded));
    if ChronuxDataset.hasChronux()
        for t = ["spectrum" "spectrogram" "coherence"]
            ck = ck.addFigure(t, Id="k_" + t);
            ck.Figures(end).panels(1).options.stack = "groups";
            kIds(end+1) = "k_" + t; %#ok<AGROW>
        end
        ck = ck.addFigure("coherence", Id="k_cohgram");
        ck.Figures(end).panels(1).options.overTime = true;
        ck.Figures(end).panels(1).options.stack = "groups";
        kIds(end+1) = "k_cohgram";
    else
        fprintf('  SKIP: Chronux is not on the path: the spectral stacks are not drawn\n');
    end
    Ik = figIssues(ck);
    check(~any(Ik.Severity == "error"), sprintf('the stacked figures validate (%d issue(s))', height(Ik)));
    rk = EphysAnalysisRunner(ck, LogFcn=[]);
    srcK = rk.source(1);
    images = ["k_heat" "k_spectrogram" "k_cohgram"];
    why = strings(1, 0);
    for id = kIds
        try
            spK = ck.figureFor(id);
            Tk = figureObservations(srcK, spK);
            Fk = rk.computeFigure(srcK, spK, Observation=Tk(1, :));
            hk = renderFigure(Fk, spK, fig);
            ax = hk.panels(1).axes;
            R = Fk.panels(1).layers(find([Fk.panels(1).layers.skip] == "", 1)).R;
            if id == "k_tuning"
                nRow = numel(R.series); first = string(R.series(1)); names = string(R.series);
            elseif id == "k_citems"
                nRow = size(R.mean, 2); first = ""; names = strings(1, 0);
            else
                nRow = height(R.groups); first = string(R.groups.label(1)); names = string(R.groups.label);
            end
            Cm = PlotAesthetics.components(hk.layout);
            sb = findall(ax, 'Tag', 'stackBase');
            lg = findall(fig, 'Type', 'legend');
            lgs = strings(1, 0);
            if ~isempty(lg); lgs = string(lg(1).String); end
            if ismember(id, images)
                im = findall(ax, 'Tag', 'image');
                gIm = arrayfun(@(x) string(getappdata(x, 'PlotGroup')), im);
                yIm = arrayfun(@(x) mean(x.YData), im);
                [~, topI] = max(yIm);
                if strcmp(ax.YDir, 'reverse'); [~, topI] = min(yIm); end
                ok = numel(im) == nRow && gIm(topI) == first && numel(findall(ax, 'Tag', 'rasterBand', 'Type', 'patch')) >= nRow ...
                    && numel(findall(fig, 'Type', 'colorbar')) == 1 && numel(ax.YTick) == nRow ...
                    && all(ismember(names, lgs));
            else
                yb = arrayfun(@(x) x.YData(1), sb);
                gb = arrayfun(@(x) string(getappdata(x, 'PlotGroup')), sb);
                [~, topB] = max(yb);
                ok = numel(ax.YAxis) == 2 && numel(sb) == nRow && numel(ax.YAxis(1).TickValues) == nRow ...
                    && (first == "" || gb(topB) == first || id == "k_cgroups" || id == "k_psth") ...
                    && all(arrayfun(@(x) isappdata(x, 'StackMap'), sb));
                if id ~= "k_citems"; ok = ok && all(ismember(names, lgs)); end
            end
            ok = ok && ~any(Cm.Role == "" | ~ismember(Cm.Role, roles));
            if ~ok; why(end+1) = id; end %#ok<AGROW>
        catch ME
            why(end+1) = id + ": " + ME.message; %#ok<AGROW>
        end
    end
    failTxt = "";
    if ~isempty(why); failTxt = ": failed " + strjoin(why, "; "); end
    check(isempty(why), sprintf(['every stacking type draws a row per group (a continuous panel''s items: per channel), the first ' ...
        'on top, named on the y axis, its groups in the legend, every part a known role: line rows a yyaxis with a row line each ' ...
        '(StackMap), image rows an image each with its color strip and one color bar (%s)%s'], strjoin(kIds, ", "), ...
        failTxt));
    if ismember("k_spectrogram", kIds)   % a stack of spectrograms on a log frequency axis: each block log10 Hz
        spG = ck.figureFor("k_spectrogram");
        spG.panels(1).options.freqScale = "log";
        TkG = figureObservations(srcK, spG);
        FkG = rk.computeFigure(srcK, spG, Observation=TkG(1, :));
        hG = renderFigure(FkG, spG, fig);
        axG = hG.panels(1).axes;
        RG = FkG.panels(1).layers(find([FkG.panels(1).layers.skip] == "", 1)).R;
        imG = findall(axG, 'Tag', 'image');
        fpG = RG.f(RG.f > 0);
        dfG = median(diff(RG.f));
        blockG = arrayfun(@(x) diff(x.YData([1 end])) * size(x.CData, 1) / (size(x.CData, 1) - 1), imG);   % each block's height
        wantG = log10(fpG(end) + dfG / 2) - log10(fpG(1) - dfG / 2);   % its bins' edges, log10 Hz
        check(numel(imG) == height(RG.groups) && all(abs(blockG - wantG) < 1e-9) && all(arrayfun(@(x) size(x.CData, 1), imG) > numel(fpG)) ...
            && contains(string(axG.YLabel.String), sprintf("%.3g-%.3g Hz per row, log scale", fpG(1), fpG(end))), ...
            sprintf(['a stack of spectrograms with freqScale "log": an image block per group, each its bins above 0 Hz on rows ' ...
            'evenly spaced in log10 Hz (%.3g log10 Hz high), the y label "... (%.3g-%.3g Hz per row, log scale)"'], wantG, fpG(1), fpG(end)));
    end
    % the order and labels of a stack of groups: the first group's row on top, its value the top tick label
    spP = ck.figureFor("k_psth");
    TkP = figureObservations(srcK, spP);
    FkP = rk.computeFigure(srcK, spP, Observation=TkP(1, :));
    spC = ck.figureFor("k_cgroups");
    TkC = figureObservations(srcK, spC);
FkC = rk.computeFigure(srcK, spC, Observation=TkC(1, :));
    hC = renderFigure(FkC, spC, fig);
    axC = hC.panels(1).axes;
    RC = FkC.panels(1).layers(1).R;
    rlC = rowLabels(RC);
    sbC = findall(axC, 'Tag', 'stackBase');
    [~, iTop] = max(arrayfun(@(x) x.YData(1), sbC));
    lblC = string(axC.YAxis(1).TickLabels);
    mC = findall(axC, 'Tag', 'trace');
    gm = arrayfun(@(x) string(getappdata(x, 'PlotGroup')), mC);
    m1 = mC(gm == string(RC.groups.label(1)));
    k1 = getappdata(m1(1), 'StackMap');
    check(string(getappdata(sbC(iTop), 'PlotGroup')) == rlC(1) && lblC(end) == rlC(1) && numel(axC.YAxis) == 2 ...
        && max(abs((m1(1).YData(:) - k1(1)) / k1(2) - double(RC.mean(:, 1, 1)))) < 1e-6 ...
        && contains(string(axC.YAxis(1).Label.String), "own scale"), ...
        'a continuous stack of groups: the first group on top (its value the top tick label), each trace its own values through its row''s StackMap, "... (each row on its own scale)" on the y axis (yLimMode auto)');
    hP = renderFigure(FkP, spP, fig);
    check(numel(hP.panels(1).axes.YAxis) == 2 && numel(findall(hP.panels(1).axes, 'Tag', 'stackBase')) == height(FkP.groups), ...
        'a PSTH stack of groups: a row each, a y axis on each side');

    % y limits: one yLimMode on every type with yLim; auto / rows / fixed / batch on a stack and an axis
    okY = true;
    for t = reshape(PTk.Type, 1, [])
        o0 = PTk.DefaultOptions{PTk.Type == t};
        okY = okY && isfield(o0, 'yLimMode') == isfield(o0, 'yLim');
        if isfield(o0, 'yLimMode'); okY = okY && o0.yLimMode == "auto"; end
    end
    check(okY && isequal(EphysAnalysisConfig.YLimModes, ["auto" "rows" "batch" "fixed"]) ...
        && ismember("yLimMode", EphysAnalysisConfig.sharedFieldsOf("continuous")) && ~ismember("yLim", EphysAnalysisConfig.sharedFieldsOf("rate")), ...
        'every type with yLim has yLimMode "auto" by default (YLimModes); it is a shared option, yLim itself is not');
    y1 = cv; y1.Figures(1).panels.options.yLimMode = "free";
    y2 = cv; y2.Figures(1).panels.options.yLimMode = "fixed";
    y3 = y2; y3.Figures(1).panels.options.yLim = [0 40];
    y4 = cv; y4.Figures(3).panels.options.yLimMode = "batch";
    check(has(y1, "p.psth_1.options.yLimMode", "error") && has(y2, "p.psth_1.options.yLim", "error") ...
        && ~any(startsWith(figIssues(y3).Field, "p.")) && ~any(startsWith(figIssues(y4).Field, "s.")), ...
        'validate: yLimMode one of YLimModes; "fixed" needs its yLim; "batch" on a spectrum is fine');
    ay = EphysAnalysisConfig.normalizeFigure(struct('panels', {{ ...
        struct('id', "p1", 'type', "psth", 'rect', cellRect(1, 1, 2, 1), 'options', struct('yLimMode', "fixed", 'yLim', [0 30])), ...
        struct('id', "c1", 'type', "continuous", 'rect', cellRect(2, 1, 2, 1))}}));
    [ady, chy] = EphysAnalysisConfig.adoptPanelOptions(ay, "p1");
    ay2 = ay; ay2.panels(1).options.yLimMode = "batch";
    ady2 = EphysAnalysisConfig.adoptPanelOptions(ay2, "p1");
    check(ady.panels(2).options.yLimMode == "auto" && isempty(ady.panels(2).options.yLim) && ismember("yLimMode", chy.kept) ...
        && ady2.panels(2).options.yLimMode == "batch", ...
        'Apply to all panels: yLimMode goes to a panel of another type, but "fixed" not to one without limits of its own (kept); yLim stays the type''s');

    % the modes on a continuous stack of groups (each row's StackMap) and on a PSTH's axis
    mapsOf = @(ax) cell2mat(arrayfun(@(x) getappdata(x, 'StackMap'), findall(ax, 'Tag', 'stackBase'), 'UniformOutput', false));
    yMode = @(sp, m, lim) setfield(sp, 'panels', setfield(sp.panels, 'options', ...
        setfield(setfield(sp.panels.options, 'yLimMode', m), 'yLim', lim))); %#ok<SFLD>
    hA = renderFigure(FkC, yMode(spC, "auto", []), fig);
    mA = mapsOf(hA.panels(1).axes);
    yA = string(hA.panels(1).axes.YAxis(1).Label.String);
    extC = hA.panels(1).yExtent;
    hR = renderFigure(FkC, yMode(spC, "rows", []), fig);
    mR = mapsOf(hR.panels(1).axes);
    hB0 = renderFigure(FkC, yMode(spC, "batch", []), fig);
    mB0 = mapsOf(hB0.panels(1).axes);
    hF = renderFigure(FkC, yMode(spC, "fixed", [-500 500]), fig);
    LF = hF.panels(1).axes.YAxis(1).Label.String;
    hB = renderFigure(FkC, yMode(spC, "batch", []), fig, BatchYLim=struct('id', spC.panels.id, 'lim', [-400 400], 'n', 7));
    LB = hB.panels(1).axes.YAxis(1).Label.String;
    check(numel(unique(round(mA(:, 2), 9))) > 1 && contains(yA, "own scale") && all(mR(:, 2) == 1) ...
        && isequal(mB0, mR) && contains(string(LF), "1e+03") && contains(string(LB), "800") ...
        && all(isfinite(extC)) && extC(2) > extC(1), ...
        ['a continuous stack: Auto scales each row to itself ("each row on its own scale"), Shared by rows puts every row on one ' ...
        'scale, Batch without a run''s range is as rows, Fixed spans yLim per row (1e+03 µV per row), Batch with BatchYLim its range (800); ' ...
        'its yExtent is the rows'' reach in µV']);
    spPf = spP; spPf.panels.options.yLimMode = "fixed"; spPf.panels.options.yLim = [0 77]; spPf.panels.options.stack = "off";
    hPf = renderFigure(FkP, spPf, fig);
    ylF = ylim(hPf.panels(1).axes);
    spPb = spPf; spPb.panels.options.yLimMode = "batch";
    hPb = renderFigure(FkP, spPb, fig, BatchYLim=struct('id', spPb.panels.id, 'lim', [-3 66], 'n', 2));
    ylB = ylim(hPb.panels(1).axes);
    hPa = renderFigure(FkP, setfield(spPf, 'panels', setfield(spPf.panels, 'options', setfield(spPf.panels.options, 'yLimMode', "auto"))), fig); %#ok<SFLD>
    check(isequal(ylF, [0 77]) && isequal(ylB, [-3 66]) && ~isequal(ylim(hPa.panels(1).axes), [0 77]) ...
        && all(isfinite(hPa.panels(1).yExtent)) && diff(hPa.panels(1).yExtent) > 0, ...
        'an overlaid PSTH: Fixed at yLim, Batch at the run''s range, Auto from the data (its yExtent the axis'' limits as drawn)');
    Bu = figureBatchYLim({struct('id', "a", 'lim', [0 5]), struct('id', {"a" "b"}, 'lim', {[-1 3] [NaN NaN]}), struct('id', "a", 'lim', [2 9])});
    check(isequal([Bu.id], ["a" "b"]) && isequal(Bu(1).lim, [-1 9]) && Bu(1).n == 3 && all(isnan(Bu(2).lim)) && Bu(2).n == 0 ...
        && isequal(figureBatchPanels(spPb), spPb.panels.id) && isempty(figureBatchPanels(spPf)), ...
        'figureBatchYLim: the union of the observations'' extents per panel, how many gave one; figureBatchPanels lists the batch panels');

    % a run (EphysAnalysisRunner.run: Generate and Export): every observation of the run on one range
    cb = ck;
    kb = cb.figureIndex("k_psth");
    cb.Figures(kb).panels.options.stack = "off";
    cb.Figures(kb).panels.options.yLimMode = "batch";
    cb.Export.Folder = string(fullfile(root, "batch_out"));
    cb.Export.Formats = "png";
    rb = EphysAnalysisRunner(cb, LogFcn=[]);
    Rb = rb.run(Figures="k_psth", Export=true, Report=false);
    spB = cb.figureFor("k_psth");
    srcB = rb.source(1);
    TB = figureObservations(srcB, spB);
    own = zeros(0, 2);
    drawn = zeros(0, 2);
    for i = 1:height(TB)
        FB = rb.computeFigure(srcB, spB, Observation=TB(i, :));
        Ei = figureYExtents(FB, spB);
        own(end+1, :) = Ei.lim; %#ok<AGROW>
        hBi = renderFigure(FB, spB, fig, BatchYLim=rb.BatchYLim);
        drawn(end+1, :) = ylim(hBi.panels(1).axes); %#ok<AGROW>
    end
    BB = rb.BatchYLim;
    check(all(Rb.Status == "done") && isscalar(BB) && BB.figure == "k_psth" && BB.n == height(TB) ...
        && isequal(BB.lim, [min(own(:, 1)) max(own(:, 2))]) && size(unique(drawn, 'rows'), 1) == 1 && isequal(drawn(1, :), BB.lim) ...
        && size(unique(own, 'rows'), 1) > 1 && isempty(rb.BatchCache), ...
        sprintf(['a run of a figure with Y limits shared by batch measures every observation first: r.BatchYLim is the union of ' ...
        'their own extents (%d observations, [%g %g]), and every page drawn with it has that one y range; the figures kept ' ...
        'while measuring are gone after the run'], height(TB), BB.lim));
    capB = figureCaption(spB, TB, YShared=BB.n);
    txtB = EphysAnalysisScript.standalone(cb);
    check(contains(capB, sprintf("y shared across %d observations", BB.n)) && contains(figureCaption(spB, TB), "y shared across the run's observations") ...
        && ~contains(figureCaption(spP, TB), "y shared") && contains(txtB, "figureBatchYLim(yext)") && contains(txtB, "BatchYLim=batchYLim"), ...
        'the caption says the y range is shared across the run''s observations; the standalone script measures them first and draws with BatchYLim');
    clear cxBack
end

if S.sec("12", "config: one edit given to other figures (figureEditChanges, changeTargets, applyChanges, panelTakes)")
    ca = EphysAnalysisConfig();
    ca = ca.addFigure("rasterPsth", Id="rp");
    ca = ca.addFigure("psth", Id="p");
    ca = ca.addFigure("continuous", Id="c");
    ca = ca.addFigure("rate", Id="r");
    D = ca.Defaults;
    F0 = ca.Figures;
    F1 = F0;
    F1(1).panels(2).options.stack = "groups";
    C = EphysAnalysisConfig.figureEditChanges(F0(1), F1(1), 2);
    ca.Figures = F1;
    T = EphysAnalysisConfig.changeTargets(ca.Figures, D, 1, 2, C);
    check(isscalar(C) && C.scope == "panel" && C.path == "options.stack" && C.value == "groups" ...
        && isequal(string({T.figureId}), ["p" "c"]) && all([T.panel] == 1) && ~any([T.same]) && isequal(T(1).current, {"off"}) ...
        && isequal(string({T.panelType}), ["psth" "continuous"]), ...
        'a PSTH''s stack edited: one change, options.stack; the other figures'' PSTH and continuous panels can take it, "off" now (not the raster beside it, not a rate panel: no stack)');
    G = EphysAnalysisConfig.applyChanges(ca.Figures, D, T(2), C);
    check(G(3).panels(1).options.stack == "groups" && G(2).panels(1).options.stack == "off" && isequaln(G([1 2 4]), ca.Figures([1 2 4])), ...
        'applyChanges gives it to the row picked only (the continuous panel)');
    F2 = ca.Figures;
    F2(3).panels(1).options.stack = "items";
    C2 = EphysAnalysisConfig.figureEditChanges(ca.Figures(3), F2(3), 1);
    T2 = EphysAnalysisConfig.changeTargets(F2, D, 3, 1, C2);
    [tf1, k1] = EphysAnalysisConfig.panelTakes(F2(3).panels(1), F2(2).panels(1), "stack");
    [tf2, k2] = EphysAnalysisConfig.panelTakes(F2(2).panels(1), F2(1).panels(1), "stack");
    Pz = F2(2).panels(1);
    Pz.options.baseline.Mode = "zscore";
    [tf3, k3] = EphysAnalysisConfig.panelTakes(Pz, F2(3).panels(1), "baseline.Mode");
    tf4 = EphysAnalysisConfig.panelTakes(Pz, F2(3).panels(1), "baseline.Window");
    tf5 = EphysAnalysisConfig.panelTakes(Pz, F2(1).panels(2), "histStyle");
    tf6 = EphysAnalysisConfig.panelTakes(Pz, F2(3).panels(1), "histStyle");
    check(isempty(T2) && ~tf1 && k1 == "stack" && ~tf2 && k2 == "" && ~tf3 && k3 == "baseline" && tf4 && tf5 && ~tf6, ...
        ['panelTakes: a continuous panel''s "items" goes to no other type (kept "stack"); a raster has no stack; a zscore ' ...
        'baseline does not go to a continuous panel, its window does; a PSTH''s own options go to PSTHs only']);
    F3 = ca.Figures;
    F3(2).panels(1).options.stack = "groups";
    T3 = EphysAnalysisConfig.changeTargets(F3, D, 2, 1, EphysAnalysisConfig.figureEditChanges(ca.Figures(2), F3(2), 1));
    check(isequal(string({T3.figureId}), ["rp" "c"]) && isequal([T3.same], [true false]), 'a target with the value already is marked same');
    F4 = ca.Figures;
    F4(2).style.FontSize = 15;
    F4(2).layout.padding = 0.4;
    F4(2).panels(1).rect = [0 0 0.5 1];   % a place: the panel's own
    C4 = EphysAnalysisConfig.figureEditChanges(ca.Figures(2), F4(2), 1);
    T4 = EphysAnalysisConfig.changeTargets(F4, D, 2, 1, C4);
    G4 = EphysAnalysisConfig.applyChanges(F4, D, T4, C4);
    check(isequal(sort([C4.path]), sort(["style.FontSize" "layout.padding"])) && all([C4.scope] == "figure") ...
        && isequal(string({T4.figureId}), ["rp" "c" "r"]) && all([T4.panel] == 0) ...
        && all(arrayfun(@(f) f.style.FontSize == 15 && f.layout.padding == 0.4, G4)) && isequal(G4(3).panels(1).rect, [0 0 1 1]), ...
        'figure settings (font size, the layout''s padding): every other figure is a row, one per figure; applied, every figure has them; a panel''s rect is not given');
    F4b = ca.Figures;
    F4b(2).layout.boxesMean = "outer";
    C4b = EphysAnalysisConfig.figureEditChanges(ca.Figures(2), F4b(2), 0);
    check(isscalar(C4b) && C4b.path == "layout.boxesMean" && C4b.value == "outer", 'what the boxes mean is a figure setting too');
    F5 = ca.Figures;
    F5(1).title = "t";
    F5(1).id = "rp2";
    F5(1).panels(2).title = "x";
    F5(1).panels(2).layers(1).enabled = false;
    F5(1).panels(2).note.text = "n";
    F5(1).panels(2).rect = [0 0 0.5 0.5];
    check(isempty(EphysAnalysisConfig.figureEditChanges(ca.Figures(1), F5(1), 2)), ...
        'a figure''s id and title, a panel''s title, place (rect), layers and note text are each one''s own: no change to give');
    % several panels selected together in the app (AnyType, Labels): an option a panel of another type has goes to it,
    % its value still one its type takes; a panel's title and axis labels are compared too
    Ra = F2(1).panels(1);   % rp's raster
    Ra.options.onsetLine = "groups";
    Ps = F2(1).panels(2);   % rp's PSTH
    tfA = EphysAnalysisConfig.panelTakes(Ra, Ps, "onsetLine");
    tfB = EphysAnalysisConfig.panelTakes(Ra, Ps, "onsetLine", AnyType=true);
    Ci = F2(3).panels(1);
    Ci.options.errorType = "iqr";
    [tfC, kC] = EphysAnalysisConfig.panelTakes(Ci, Ps, "errorType", AnyType=true);
    Ci.options.errorType = "std";
    tfD = EphysAnalysisConfig.panelTakes(Ci, Ps, "errorType", AnyType=true);
    [tfE, kE] = EphysAnalysisConfig.panelTakes(Pz, F2(3).panels(1), "baseline.Mode", AnyType=true);
    F8 = F2;
    F8(1).panels(1) = Ra;
    C8 = EphysAnalysisConfig.figureEditChanges(F2(1), F8(1), 1);
    T8 = EphysAnalysisConfig.changeTargets(F8, D, 1, 1, C8);
    T8a = EphysAnalysisConfig.changeTargets(F8, D, 1, 1, C8, AnyType=true);
    F9 = F2;
    F9(1).panels(2).yLabel = "Rate, {Line}";
    C9 = EphysAnalysisConfig.figureEditChanges(F2(1), F9(1), 2, Labels=true);
    check(~tfA && tfB && ~tfC && kC == "errorType" && tfD && ~tfE && kE == "baseline" && isscalar(C8) ...
        && C8.path == "options.onsetLine" && isempty(T8) && numel(T8a) == 2 && all(string({T8a.panelType}) == "psth") ...
        && isempty(EphysAnalysisConfig.figureEditChanges(F2(1), F9(1), 2)) && isscalar(C9) && C9.path == "yLabel", ...
        ['AnyType: a raster''s onset line goes to a PSTH (not otherwise: no shared option), a continuous panel''s "iqr" ' ...
        'error does not (kept "errorType"), its "std" does, a zscore baseline still not to a continuous panel; ' ...
        'Labels: a panel''s Y label is a change too']);
    F6 = ca.Figures;
    F6(1).ref = D.EventRef;
    ca.Figures = F6;
    F7 = ca.Figures;
    F7(1).ref.edge = "offset";
    C7 = EphysAnalysisConfig.figureEditChanges(ca.Figures(1), F7(1), 1);
    T7 = EphysAnalysisConfig.changeTargets(F7, D, 1, 1, C7);
    G7 = EphysAnalysisConfig.applyChanges(F7, D, T7(1), C7);
    check(isscalar(C7) && C7.path == "ref.edge" && numel(T7) == 3 && isequal(T7(1).current, {D.EventRef.edge}) ...
        && isstruct(G7(2).ref) && G7(2).ref.edge == "offset" && isequaln(rmfield(G7(2).ref, 'edge'), rmfield(D.EventRef, 'edge')) ...
        && isequal(G7(3).ref, "default"), ...
        'one field of a figure''s own event reference: a figure using the Defaults'' shows theirs, and takes it as its own, the Defaults'' with the field changed');
    % a panel's own event, window or selection goes only to panels that can have one (validate's rules)
    cg = EphysAnalysisConfig();
    cg = cg.addFigure("rasterPsth", Id="rp");
    cg = cg.addFigure("waveforms", Id="w");
    cg = cg.addFigure("rate", Id="r");
    cg = cg.addFigure("trialDist", Id="td");
    Fg = cg.Figures;
    refG = D.EventRef;
    refG.line = "Lick";
    winG = D.Window;
    winG.mode = "between";
    winG.stop = eventRef(line="Lick");
    change = @(path, value) struct('scope', "panel", 'path', path, 'value', {value});
    typesG = @(path, value) sort(string({EphysAnalysisConfig.changeTargets(Fg, D, 1, 2, change(path, value)).panelType}));
    check(isequal(typesG("ref", refG), ["raster" "rate"]) && isequal(typesG("ref.line", "Lick"), ["raster" "rate"]) ...
        && isequal(typesG("window", D.Window), ["raster" "rate"]) && isequal(typesG("window.pre", -1), ["raster" "rate"]) ...
        && isequal(typesG("selection", D.Selection), ["raster" "rate" "trialDist"]), ...
        'changeTargets: a PSTH''s own event or window goes to aligned panels only (not a waveforms or a trial panel), its trial selection to a trial panel too');
    check(isequal(typesG("window", winG), "rate") && isequal(typesG("window.mode", "between"), "rate") ...
        && isequal(typesG("ref", "default"), ["raster" "rate" "trialDist" "waveforms"]), ...
        'changeTargets: a "between" window goes to a firing rate panel, not to a raster; "default" (the figure''s) goes to every panel');
end

if S.sec("13", "figure size: the page a figure is exported on (figureExportSize, newExportFigure, the suggestions and typed sizes, validate, JSON)")
    cz = EphysAnalysisConfig();
    cz = cz.addFigure("rasterPsth", Id="rp");
    cz = cz.addFigure("psth", Id="p");
    sz0 = EphysAnalysisConfig.defaults("Figure").size;
    check(isequal(sz0, struct('source', "export", 'width', 18, 'height', 12, 'units', "cm", 'lock', false)) && isequal(cz.Figures(1).size, sz0), ...
        'a figure''s size defaults to the Export tab''s (source export), 18 x 12 cm kept for an own size');
    X = cz.Export;
    fp = cz.figureFor(1);
    check(all(abs(figureExportSize(X, [], fp) - [18 12]) < 1e-12) && all(abs(figureExportSize(X) - [18 12]) < 1e-12), ...
        'source export: the Export size (a 2-row figure fits in 12 cm)');
    fp5 = fp;
    for k5 = 1:3
        fp5.panels(end+1) = fp5.panels(end);
        fp5.panels(end).id = "psth_" + (k5 + 1);
    end
    check(all(abs(figureExportSize(X, [], fp5) - [18 12]) < 1e-12), 'source export: the Export size as it is, however many panels are stacked');
    fp.size = struct('source', "own", 'width', 1200, 'height', 800, 'units', "px", 'lock', false);
    X.Dpi = 150;
    check(all(abs(figureExportSize(X, [], fp) - [1200 800] / 150 * 2.54) < 1e-12), 'source own, px: pixels of the PNG at the Export dpi (rows do not matter)');
    X.Dpi = 300;
    check(all(abs(figureExportSize(X, [], fp) - [1200 800] / 300 * 2.54) < 1e-12), 'px follow the dpi');
    fp.size.units = "in";
    fp.size.width = 7;
    fp.size.height = 4.5;
    check(all(abs(figureExportSize(X, [], fp) - [7 4.5] * 2.54) < 1e-12), 'source own, in');
    fp.size.units = "cm";
    check(all(abs(figureExportSize(X, [], fp) - [7 4.5]) < 1e-12), 'source own, cm');
    fz = newExportFigure(X, [], fp);
    posz = fz.Position(3:4);
    papz = fz.PaperSize;
    close(fz);
    check(all(abs(posz - [7 4.5]) < 1e-9) && all(abs(papz - [7 4.5]) < 1e-9), 'newExportFigure draws the export page at the own size');
    fz = newExportFigure(cz.Export, [], cz.figureFor(1));
    posz = fz.Position(3:4);
    close(fz);
    check(all(abs(posz - [18 12]) < 1e-9), 'newExportFigure without an own size: the Export size');

    % the units, the suggestions and what is typed
    check(abs(figureSizeConvert(2.54, "cm", "in") - 1) < 1e-12 && abs(figureSizeConvert(150, "px", "in", 150) - 1) < 1e-12 ...
        && abs(figureSizeConvert(1, "in", "px", 300) - 300) < 1e-12 && isequal(figureSizeConvert([1 2], "cm", "cm"), [1 2]), ...
        'figureSizeConvert: cm, in and px (a pixel is 1 / dpi inch)');
    T = figureSizePresets();
    check(T.Label(1) == "Export tab size" && T.Label(end) == "Fit preview" && all(isnan(T.Width([1 end]))) && all(isfinite(T.Width(2:end - 1))) ...
        && all(ismember(T.Units(2:end - 1), EphysAnalysisConfig.FigureSizeUnits)) && numel(unique(T.Label)) == height(T), ...
        'the suggestions: Export tab size first, Fit preview last, the rest with a size in px, in or cm');
    ok = true;
    for i = 2:height(T) - 1
        [s, good] = figureSizeParse(T.Label(i));
        ok = ok && good && s.width == T.Width(i) && s.height == T.Height(i) && s.units == T.Units(i) ...
            && figureSizeText(s.width, s.height, s.units) == T.Label(i);
    end
    check(ok, 'every suggestion parses to its size, and figureSizeText gives its label back');
    [s1, g1] = figureSizeParse("6 x 4 in");
    [s2, g2] = figureSizeParse("1200x800 px");
    [s3, g3] = figureSizeParse("15 X 10", "in");
    [s4, g4] = figureSizeParse("150 x 100 mm");
    [s5, g5] = figureSizeParse("  3.5*2.25 inches ");
    [s6, g6] = figureSizeParse("8 x 5");
    check(g1 && isequal(s1, struct('width', 6, 'height', 4, 'units', "in")) && g2 && s2.width == 1200 && s2.units == "px" ...
        && g3 && s3.units == "in" && g4 && abs(s4.width - 15) < 1e-12 && s4.units == "cm" && g5 && s5.width == 3.5 && s5.height == 2.25 && s5.units == "in" ...
        && g6 && s6.units == "cm", ...
        'typed sizes: "6 x 4 in", "1200x800 px", a capital X, mm (kept in cm), inches, no unit = the units given (cm)');
    bad = ["" "abc" "6 x" "x 4 in" "0 x 4 in" "6 x 4 furlongs" "Export tab size" "Fit preview"];
    nbad = 0;
    for b = bad
        [~, g] = figureSizeParse(b);
        nbad = nbad + ~g;
    end
    check(nbad == numel(bad) && figureSizeText(7.25, 4.5, "in") == "7.25 x 4.5 in", ...
        'text that is no size (and the two labels without one) is not read; figureSizeText of a size with no suggestion');

    % validate, normalize, JSON
    cv = cz;
    cv.Source.Root = root;
    cv.Figures(1).size = struct('source', "own", 'width', 7, 'height', 4.5, 'units', "in", 'lock', true);
    check(~has(cv, "rp.size", "error") && ~has(cv, "rp.size.units", "error") && ~has(cv, "rp.size.source", "error"), 'an own size in inches validates');
    cb = cv;
    cb.Figures(1).size.width = 0;
    cb2 = cv;
    cb2.Figures(1).size.units = "mm";
    cb3 = cv;
    cb3.Figures(1).size.source = "fixed";
    check(has(cb, "rp.size", "error") && has(cb2, "rp.size.units", "error") && has(cb3, "rp.size.source", "error"), ...
        'a size of 0, units mm and a source "fixed" are errors');
    cb4 = cv;
    cb4.Figures(1).size.source = "export";
    cb4.Figures(1).size.width = 0;
    check(~has(cb4, "rp.size", "error"), 'the own width and height are not checked while the source is export');
    fj = [tempname '.json'];
    cv.save(fj);
    cl = EphysAnalysisConfig.load(fj);
    delete(fj);
    check(isequal(cl.Figures(1).size, cv.Figures(1).size) && isequal(cl.Figures(2).size, sz0), 'the size round-trips through JSON; a figure without one keeps the default');
    pk = EphysAnalysisConfig.figureEditChanges(cv.Figures(1), cz.Figures(1), 0);
    check(any([pk.path] == "size.source") && any([pk.path] == "size.width"), 'a size edit is a change another figure can take (Apply to figures)');
end

%% ============================================================================ scale
if S.sec("14", "render at a scale: the preview in proportion to the export page (renderFigure Scale, PlotAesthetics.drawScale)")
    fixtureA();
    cs = EphysAnalysisConfig();
    cs.Source.Root = FX.proj;
    cs.Defaults.EventRef.line = "Stim";
    cs.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cs = cs.addFigure("rasterPsth", Id="z_rp");
    nt = EphysAnalysisConfig.defaults("Note");
    nt.text = "n = 12"; nt.placement = "below"; nt.box = true;
    cs.Figures(1).panels(2).note = nt;
    ov = EphysAnalysisConfig.defaults("Overlay");
    ov.value = 0.1;
    cs.Figures(1).panels(2).overlays = ov;
    cs = cs.addFigure("tuning", Id="z_tu");
    cs.Figures(2).panels(1).options.param = "Depth";
    rz = EphysAnalysisRunner(cs, LogFcn=[]);
    srcZ = rz.source(1);
    sc = 1.5;
    uz = uifigure('Visible', 'off', 'Position', [50 50 1100 760]);
    closeUz = onCleanup(@() delete(uz));
    for id = ["z_rp" "z_tu"]
        spZ = cs.figureFor(id);
        Tz = figureObservations(srcZ, spZ);
        Fz = rz.computeFigure(srcZ, spZ, Observation=Tz(1, :));
        fz = newExportFigure(cs.Export, Fz, spZ);
        hE = renderFigure(Fz, spZ, fz);
        pg = getpixelposition(fz);
        delete(uz.Children);
        pz = uipanel(uz, 'Units', 'pixels', 'Position', [1 1 round(sc * pg(3:4))], 'BorderType', 'none');
        hP = renderFigure(Fz, spZ, pz, Scale=sc);
        E = drawnSizes(fz);
        V = drawnSizes(pz);
        k = 1 + (V.prop == "SizeData");
        same = height(E) == height(V) && all(E.key == V.key) && all(E.prop == V.prop);
        dev = Inf;
        worst = "the parts differ";
        if same
            [dev, iw] = max(abs(V.val ./ (E.val .* sc .^ k) - 1));
            worst = sprintf('%s %s %g vs %g', V.key(iw), V.prop(iw), V.val(iw), E.val(iw));
        end
        wE = hE.panels(1).axes.InnerPosition(3) / pg(3);
        wP = hP.panels(1).axes.InnerPosition(3) / (sc * pg(3));
        check(same && dev < 1e-6 && abs(wP / wE - 1) < 0.02, ...
            sprintf(['%s at Scale %g: every size of its %d parts %g times the export''s (largest deviation %.2g: %s; fonts, lines, ' ...
            'markers, caps, labels), the first plot area %.3f of the page''s width vs %.3f exported'], ...
            id, sc, height(E), sc, dev, worst, wP, wE));
        if id == "z_rp"
            Se = getappdata(fz, 'FigureLayout');
            Sp = getappdata(pz, 'FigureLayout');
            Re = getappdata(fz, 'FigureLayoutResult');
            Rp = getappdata(pz, 'FigureLayoutResult');
            check(abs(Se.layout.paddingPx - spZ.layout.padding * 96 / 2.54) < 1e-9 && abs(Sp.layout.paddingPx / Se.layout.paddingPx - sc) < 1e-9 ...
                && abs(Rp.page(1) / Re.page(1) - sc) < 1e-9, ...
                sprintf(['the layout''s padding (%g cm: %.2f px at 96 dpi exported) and margin scale with the drawing (%g times ' ...
                'the export''s px)'], spZ.layout.padding, Se.layout.paddingPx, sc));
            ax = hP.panels(2).axes;
            lw = ax.LineWidth;
            v0 = PlotAesthetics.getValue(ax, "LineWidth");
            PlotAesthetics.setValue(ax, "LineWidth", 1);
            check(PlotAesthetics.drawScale(pz) == sc && PlotAesthetics.drawScale(ax) == sc && abs(v0 - lw / sc) < 1e-6 ...
                && abs(ax.LineWidth - sc) < 1e-9 && PlotAesthetics.drawScale(fz) == 1, ...
                'the root keeps the scale; getValue gives a size as exported, setValue takes one so (1 pt is drawn 1.5 pt); an export has scale 1');
            renderFigure(Fz, spZ, pz, Reuse=true, Scale=sc);
            s2 = spZ;
            s2.panels(2).options.histStyle = "line";
            renderFigure(Fz, s2, pz, Reuse=true, Scale=sc);
            pw = uipanel(uz, 'Units', 'pixels', 'Position', pz.Position, 'BorderType', 'none', 'Visible', 'off');
            renderFigure(Fz, s2, pw, Scale=sc);
            drawnow;
            [sameR, whyR] = sameDrawing(pz, pw);
            Ra = drawnSizes(pz);
            Rb = drawnSizes(pw);
            sizesR = height(Ra) == height(Rb) && all(Ra.key == Rb.key) && all(Ra.prop == Rb.prop) && all(abs(Ra.val - Rb.val) <= 1e-9 * Rb.val);
            check(sameR && sizesR, ...
                sprintf('Reuse at a scale: the kept raster is not scaled twice, the drawing the same as a whole one (%s)', whyR));
            renderFigure(Fz, spZ, pz);
            check(PlotAesthetics.drawScale(pz) == 1, 'drawn again at Scale 1, the root keeps no scale');
        end
        close(fz);
    end
end

%% ============================================================================ probe figures
if S.sec("15", "probe figures: config, tiles, compute, run")
    % the config: the block, the methods, validate's rules, a JSON round trip
    pbD = EphysAnalysisConfig.defaults("FigureProbe");
    check(isequal(string(fieldnames(pbD)).', ["enabled" "layout" "overlap" "lanes" "shanks" "channels" "depthRange" "maxTiles" ...
        "maxPerSite" "tileWidth" "tileHeight" "tileScale" "labels" "sharedY" "scaleTile" "showSites" "leaders"]) ...
        && ~pbD.enabled && pbD.layout == "schematic" && pbD.overlap == "nudge" && pbD.lanes == 2 && isequal(pbD.shanks, []) ...
        && isequal(pbD.channels, []) && isequal(pbD.depthRange, []) && pbD.maxTiles == 64 && pbD.maxPerSite == 3 ...
        && pbD.tileWidth == 0.9 && pbD.tileHeight == 0.9 && pbD.tileScale == 1 && pbD.labels == "short" && pbD.sharedY ...
        && pbD.scaleTile && pbD.showSites && pbD.leaders, 'defaults("FigureProbe"): off, schematic, nudge, every site, 64 tiles, 3 per site');
    pbF = EphysAnalysisConfig.defaults("Figure");
    pbFn = string(fieldnames(pbF)).';
    check(isequaln(pbF.probe, pbD) && find(pbFn == "probe") == find(pbFn == "sessions") + 1 ...
        && isequal(EphysAnalysisConfig.ProbeLayouts, ["schematic" "physical"]) ...
        && isequal(EphysAnalysisConfig.ProbeOverlaps, ["nudge" "lanes" "shrink" "allow"]) ...
        && isequal(EphysAnalysisConfig.ProbeTileLabels, ["short" "full" "none"]), ...
        'the Figure''s probe block, right after sessions; the constants ProbeLayouts, ProbeOverlaps, ProbeTileLabels');
    pbC = EphysAnalysisConfig();
    pbC.Source.Root = root;
    pbC = pbC.addFigure("rasterPsth", Id="pr");
    pbC = pbC.addFigure("continuous", Id="ct");
    pbI = pbC;
    pbI.Figures(1).probe.enabled = true;
    pbI.Figures(1).enabled = false;
    check(isequal(pbI.probeFigureIds(), "pr") && pbI.isProbeFigure("pr") && pbI.isProbeFigure(1) && ~pbI.isProbeFigure("ct") ...
        && ~pbI.isProbeFigure(2) && ~pbI.isProbeFigure("nope") && ~pbI.isProbeFigure(9) && isempty(pbC.probeFigureIds()) ...
        && isequal(pbI.enabledFigures(), "ct"), ...
        'probeFigureIds lists the probe figures, enabled or not; isProbeFigure takes an id or an index (false for an unknown one)');
    pbOk = pbC;
    pbOk.Figures(1).probe.enabled = true;
    check(~any(startsWith(figIssues(pbC).Field, "pr.probe")) && ~any(contains(figIssues(pbOk).Field, "probe")) ...
        && ~any(figIssues(pbOk).Field == "pr.observe.perGroup"), ...
        'the default probe block raises nothing, off or on (a raster + PSTH of units)');
    pbCases = {
        "layout",     "diagonal", "A probe figure's layout is one of schematic, physical, not ""diagonal""."
        "overlap",    "stack",    "A probe figure's overlap is one of nudge, lanes, shrink, allow, not ""stack""."
        "labels",     "long",     "A probe figure's labels is one of short, full, none, not ""long""."
        "lanes",      0,          "A probe figure's lanes is a whole number, at least 1."
        "maxTiles",   2.5,        "A probe figure's maxTiles is a whole number, at least 1."
        "maxPerSite", Inf,        "A probe figure's maxPerSite is a whole number, at least 1."
        "tileWidth",  0,          "A probe figure's tileWidth is a share of its band or row: above 0, at most 1."
        "tileHeight", 1.5,        "A probe figure's tileHeight is a share of its band or row: above 0, at most 1."
        "tileScale",  -1,         "A probe figure's tileScale is a finite number above 0."
        "shanks",     0.5,        "The probe's shanks are kcoords shank numbers: whole numbers ([] = all)."
        "channels",   [0 3],      "The probe's channels are recording channels: whole numbers, at least 1 ([] = all)."
        "depthRange", [100 50],   "The probe's depthRange is [] (all) or [lo hi] µm of probe y, lo < hi."
        "depthRange", [1 2 3],    "The probe's depthRange is [] (all) or [lo hi] µm of probe y, lo < hi."
        };
    for q = 1:size(pbCases, 1)
        pbQ = pbC;
        pbQ.Figures(1).probe.(pbCases{q, 1}) = pbCases{q, 2};
        pbM = issueMessages(pbQ, "pr.probe." + pbCases{q, 1});
        check(isscalar(pbM) && pbM == pbCases{q, 3} && has(pbQ, "pr.probe." + pbCases{q, 1}, "error"), ...
            sprintf('validate: probe.%s = %s is an error at pr.probe.%s ("%s")', pbCases{q, 1}, strjoin(string(pbCases{q, 2}), " "), ...
            pbCases{q, 1}, pbCases{q, 3}));
    end
    pbQ = pbC;
    pbQ.Figures(1).probe.shanks = [0 2];
    pbQ.Figures(1).probe.channels = [1 7];
    pbQ.Figures(1).probe.depthRange = [-50 200];
    check(~any(startsWith(figIssues(pbQ).Field, "pr.probe")), 'shank 0 (kcoords), channels >= 1 and an ordered depth range are valid');
    pbQ = pbOk;
    pbQ.Figures(1).sessions.enabled = true;
    check(any(issueMessages(pbQ, "pr.probe.enabled") == "A figure is laid out on the probe or drawn across sessions, not both: " + ...
        "untick probe.enabled or sessions.enabled."), 'a probe figure that is also a session figure is an error at pr.probe.enabled');
    pbQ = pbOk;
    pbQ.Figures(1).observe.data = "dataset";
    check(any(issueMessages(pbQ, "pr.probe.enabled") == "A probe figure lays out units or channels at their sites: observe units, " + ...
        "detections or a signal's channels, not the dataset."), 'a probe figure observing the dataset is an error at pr.probe.enabled');
    pbQ = pbOk;
    pbQ.Figures(1).observe.perGroup = true;
    pbG = pbC;
    pbG.Figures(1).observe.perGroup = true;
    check(isequal(issueMessages(pbQ, "pr.observe.perGroup"), "A probe figure draws each observation once, as its tile: perGroup is ignored.") ...
        && has(pbQ, "pr.observe.perGroup", "warning") && isscalar(issueMessages(pbG, "pr.observe.perGroup")) ...
        && startsWith(issueMessages(pbG, "pr.observe.perGroup"), "perGroup draws each observation once per trial group"), ...
        'perGroup on a probe figure is one warning, that it is ignored (the selection-groups-by-nothing warning is not given)');
    pbQ = pbC.addFigure("probemap", Id="pm");
    pbQ.Figures(3).observe.data = "units";
    pbQ.Figures(3).probe.enabled = true;
    pbQ = pbQ.addFigure("waveforms", Id="wf");
    pbQ.Figures(4).panels(1).options.layout = "probe";
    pbQ.Figures(4).probe.enabled = true;
    pbW = pbQ.Figures(4).panels(1).id;
    check(isequal(issueMessages(pbQ, "pm." + pbQ.Figures(3).panels(1).id + ".type"), ...
        "A probe map in a probe figure draws the probe again inside each tile of the probe layout.") ...
        && has(pbQ, "pm." + pbQ.Figures(3).panels(1).id + ".type", "warning") ...
        && any(issueMessages(pbQ, "wf." + pbW + ".options.layout") == ...
        "A waveforms panel in the probe layout draws the probe again inside each tile of the probe figure.") ...
        && ~any(figIssues(pbC.addFigure("probemap", Id="pm")).Field == "pm." + pbQ.Figures(3).panels(1).id + ".type"), ...
        'a probe map panel, or a waveforms panel in the probe layout, in a probe figure warns (a probe inside each tile); not on another figure');
    pbJ = pbOk;
    pbJ.Figures(1).probe.shanks = [1 2];
    pbJ.Figures(1).probe.channels = [3 5 7];
    pbJ.Figures(1).probe.layout = "physical";
    pbJ.Figures(2).probe.channels = 4;
    pbJ.Figures(2).probe.depthRange = [0 100];
    pbFile = string(tempname) + ".json";
    pbJ.save(pbFile);
    pbL = EphysAnalysisConfig.load(pbFile);
    delete(pbFile);
    pbLeg = EphysAnalysisConfig.normalizeFigure(struct('id', "old", 'panels', {{}}));   % a figure written before the probe block: it gets the defaults
    check(isequaln(pbL.Figures(1).probe, pbJ.Figures(1).probe) && isequaln(pbL.Figures(2).probe, pbJ.Figures(2).probe) ...
        && isequal(pbL.Figures(1).probe.shanks, [1 2]) && isequal(size(pbL.Figures(2).probe.shanks), [0 0]) ...
        && isequal(pbL.Figures(2).probe.channels, 4) && isempty(pbL.Figures(1).probe.depthRange) && isempty(pbL.LoadWarnings) ...
        && isequaln(pbLeg.probe, pbD), ...
        'a JSON round trip keeps the probe block ([] lists, one channel, two shanks, a depth range); a figure without it gets the defaults');

    % the tiles, on the "clean" fixture
    fixtureA();
    pbC = EphysAnalysisConfig();
    pbC.Source.Root = FX.proj;
    pbC.Defaults.EventRef.line = "Stim";
    pbC.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    pbC = pbC.addFigure("rasterPsth", Id="pr");
    pbC = pbC.addFigure("continuous", Id="pc");
    pbC.Figures(1).probe.enabled = true;
    pbC.Figures(2).probe.enabled = true;
    pbR = EphysAnalysisRunner(pbC, LogFcn=[]);
    pbSrc = pbR.source(1);
    pbSp = pbC.figureFor("pr");
    pbT0 = figureObservations(pbSrc, pbSp);
    [pbT, pbLeft, pbSites] = figureProbeTiles(pbSrc, pbSp);
    pbN = height(pbT0);
    pbCnt = arrayfun(@(i) nnz(pbT0.channel(1:i) == pbT0.channel(i)), (1:pbN).');   % each unit's place on its channel, in probe order
    pbX = cellfun(@(m) double(m.x(1)), pbT0.meta);
    check(pbN >= 2 && pbLeft.total == pbN && pbLeft.noPosition == 0 && pbLeft.filtered == 0 && pbLeft.overSite == nnz(pbCnt > 3) ...
        && pbLeft.overMax == 0 && pbLeft.kept == height(pbT) ...
        && pbLeft.total == pbLeft.noPosition + pbLeft.filtered + pbLeft.overSite + pbLeft.overMax + pbLeft.kept ...
        && isequal(pbT.unitId, pbT0.unitId(pbCnt <= 3)) && isequal(pbT.x, pbX(pbCnt <= 3)) && isequaln(pbT.y, pbT.depth) ...
        && all(isfinite(pbT.x) & isfinite(pbT.y)) && isequal(string(pbT.Properties.VariableNames), ...
        [string(pbT0.Properties.VariableNames) "x" "y"]), ...
        sprintf(['figureProbeTiles: every unit of the fixture has a site (x, y from its meta), at most 3 per channel, in probe ' ...
        'order (%d tiles of %d units); the counts add up'], height(pbT), pbN));
    check(height(pbSites) == numel(pbSrc.probe.chanMap) && isequal(pbSites.channel, double(pbSrc.probe.chanMap(:)) + 1) ...
        && isequal(pbSites.y, double(pbSrc.probe.yc(:))) && all(pbSites.included), ...
        'figureProbeTiles'' sites: every site of the probe map (1-based channel, x, y, shank), all included by default');
    pbS = pbSp;
    pbS.probe.channels = pbT.channel(1);
    [pbTc, pbLc] = figureProbeTiles(pbSrc, pbS);
    [~, ~, pbSitesC] = figureProbeTiles(pbSrc, pbS);
    check(height(pbTc) == min(3, nnz(pbT0.channel == pbT.channel(1))) && all(pbTc.channel == pbT.channel(1)) ...
        && pbLc.filtered == nnz(pbT0.channel ~= pbT.channel(1)) && isequal(pbSitesC.included, pbSitesC.channel == pbT.channel(1)), ...
        'probe.channels keeps the tiles (and sites) of those recording channels; the others are counted as filtered');
    pbS = pbSp;
    pbS.probe.maxPerSite = 1;
    pbT1 = figureProbeTiles(pbSrc, pbS);
    [~, pbFirst] = unique(pbT0.channel, 'first');
    check(numel(unique(pbT1.channel)) == height(pbT1) && isequal(sort(pbT1.unitId), sort(pbT0.unitId(pbFirst))), ...
        'maxPerSite 1: one tile per recording channel, its first unit in probe order');
    pbS = pbSp;
    pbS.probe.maxTiles = 2;
    [pbT2, pbL2] = figureProbeTiles(pbSrc, pbS);
    check(height(pbT2) == 2 && isequal(pbT2.unitId, pbT.unitId([1 end])) && pbL2.overMax == height(pbT) - 2 ...
        && pbL2.total == pbL2.noPosition + pbL2.filtered + pbL2.overSite + pbL2.overMax + pbL2.kept, ...
        'maxTiles 2: the first and the last of the probe order (round(linspace(1, n, 2))), the rest counted as overMax');
    pbS = pbSp;
    pbMid = median(pbT.y);
    pbS.probe.depthRange = [min(pbT.y) - 1, pbMid];
    pbTd = figureProbeTiles(pbSrc, pbS);
    pbS.probe.depthRange = [];
    pbS.probe.shanks = max(pbSites.shank) + 1;
    [pbTs, pbLs, pbSitesS] = figureProbeTiles(pbSrc, pbS);
    check(height(pbTd) == nnz(pbT.y <= pbMid) && all(pbTd.y <= pbMid) && height(pbTs) == 0 && pbLs.filtered == pbN - pbLs.noPosition ...
        && ~any(pbSitesS.included), 'depthRange keeps the tiles inside it; a shank the probe lacks keeps none (no error)');
    pbSc = pbC.figureFor("pc");
    [pbTch, pbLch] = figureProbeTiles(pbSrc, pbSc);
    check(height(pbTch) == height(figureObservations(pbSrc, pbSc)) && all(pbTch.kind == "channel") && pbLch.noPosition == 0, ...
        'a channel figure: every LFP channel a tile at its site');

    % the compute: each tile is figureCompute's figure of that observation
    [pbPF, pbK1] = figureProbeCompute(pbSrc, pbSp);
    pbSame = true;
    for i = 1:height(pbT)
        pbFi = figureCompute(pbSrc, pbSp, Observation=pbT0(pbT0.unitId == pbT.unitId(i), :));
        pbTi = pbPF.tiles(i);
        pbSame = pbSame && pbTi.skip == "" && isequaln(arrayfun(@noCreated, pbTi.F.panels, 'UniformOutput', false), ...
            arrayfun(@noCreated, pbFi.panels, 'UniformOutput', false)) && isequaln(pbTi.F.epochs, pbFi.epochs) ...
            && isequaln(pbTi.F.groups, pbFi.groups) && isequaln(pbTi.observation, pbFi.observation) ...
            && pbTi.x == pbT.x(i) && pbTi.y == pbT.y(i) && pbTi.channel == pbT.channel(i) && isequaln(pbTi.shank, pbT.shank(i));
    end
    check(pbSame && pbPF.kind == "probeFigure" && pbPF.nTiles == height(pbT) && numel(pbPF.tiles) == height(pbT) ...
        && pbPF.id == "pr" && pbPF.dataset == pbSrc.name && isequaln(pbPF.spec, pbSp) && isequal(pbPF.left, pbLeft) ...
        && height(pbPF.sites) == numel(pbSrc.probe.chanMap) && isequaln(pbPF.probe, pbSrc.probe) ...
        && isequaln(pbPF.epochs, pbPF.tiles(1).F.epochs) && isequaln(pbPF.groups, pbPF.tiles(1).F.groups) ...
        && pbPF.observation.kind == "probe" && pbPF.observation.label == sprintf("%d units at their sites", height(pbT)) ...
        && isnan(pbPF.observation.unitId) && isequal(pbPF.observation.meta, {}) && pbPF.observation.groupLabel == "", ...
        sprintf(['figureProbeCompute: %d tiles in figureProbeTiles'' order, each figureCompute''s figure of its unit (but its ' ...
        'creation time); kind probeFigure, the probe map''s sites, the first tile''s epochs and groups; "%s"'], ...
        height(pbT), pbPF.observation.label));
    pbKinds = [pbK1.kind];
    check(all([pbK1.from] == 0) && nnz(pbKinds == "skip") == 1 && nnz(pbKinds == "epochs") == 1 ...
        && nnz(pbKinds == "panel") == 2 * height(pbT), ...
        'its steps: the skip reasons and the figure''s epochs once for every tile (taken from the first), each tile''s two panels');
    [pbPF2, pbK2] = figureProbeCompute(pbSrc, pbSp, Reuse=pbK1);
    pbSl = pbSp;   % the looks and the probe layout only
    pbSl.title = "Looks"; pbSl.probe.layout = "physical"; pbSl.probe.maxTiles = 50; pbSl.probe.tileWidth = 0.5;
    [~, pbK3] = figureProbeCompute(pbSrc, pbSl, Reuse=pbK1);
    pbPanels = @(PF) arrayfun(@(t) t.F.panels, PF.tiles, 'UniformOutput', false);
    check(numel(pbK2) == numel(pbK1) && all([pbK2.from] > 0) && isequal(sort([pbK2.from]), 1:numel(pbK1)) ...
        && isequaln(pbPanels(pbPF2), pbPanels(pbPF)) && all([pbK3.from] > 0), ...
        ['figureProbeCompute Reuse: the same spec takes every step again (each once), the same tiles; an edit of the looks or ' ...
        'of the probe layout computes nothing']);
    pbR.clearSources();
    pbSrc = pbR.source(1);
    nChk = 0;
    pbRF = pbR.computeProbeFigure(pbSrc, pbSp, Reuse=true, ProgressFcn=@(i, n, lab) countCheck());
    pbNC = numel(pbR.FigureCache);
    pbRF2 = pbR.computeProbeFigure(pbSrc, pbSp, Reuse=true);
    pbNC2 = numel(pbR.FigureCache);
    pbNoCr = @(PF) arrayfun(@(t) arrayfun(@noCreated, t.F.panels, 'UniformOutput', false), PF.tiles, 'UniformOutput', false);
    check(pbRF.kind == "probeFigure" && pbRF.nTiles == pbPF.nTiles && isequaln(pbNoCr(pbRF), pbNoCr(pbPF)) && nChk == height(pbT) ...
        && pbNC == numel(pbK1) && pbNC2 == pbNC && isequaln(pbPanels(pbRF2), pbPanels(pbRF)), ...
        sprintf(['computeProbeFigure: figureProbeCompute''s tiles, ProgressFcn before each of the %d; Reuse=true keeps every ' ...
        'tile''s steps in FigureCache (%d) and a second call takes them all, computing nothing new'], height(pbT), pbNC));
    nPolls = 0;
    pbR.clearCancel();
    pbR.PollFcn = @countPoll;
    pbR.computeProbeFigure(pbSrc, pbSp);
    pbR.PollFcn = @() pbR.cancel();
    pbCid = string(errorId(@() pbR.computeProbeFigure(pbSrc, pbSp)));
    pbR.PollFcn = [];
    pbR.clearCancel();
    check(nPolls > height(pbT) && pbCid == "EphysAnalysisRunner:Canceled", ...
        sprintf('with PollFcn set, computeProbeFigure reaches %d checkpoints (between the tiles too); a cancel() stops it', nPolls));

    % skip reasons, names, caption, page size
    pbNoMap = pbSrc;
    pbNoMap.probe = [];
    pbDs = pbSp;
    pbDs.observe.kind = "dataset";
    check(figureSkipReason(pbSrc, pbSp) == "" && figureSkipReason(pbNoMap, pbSp) == "no probe map" ...
        && figureSkipReason(pbSrc, pbDs) == "a probe figure observes units or channels, not the dataset" ...
        && string(errorId(@() figureProbeCompute(pbNoMap, pbSp))) == "EphysAnalysisRunner:FigureSkipped" ...
        && figureSkipReason(pbNoMap, pbC.figureFor("pr")) == "no probe map", ...
        'figureSkipReason: a probe figure without a probe map ("no probe map"), or observing the dataset; figureProbeCompute throws FigureSkipped');
    pbObs = struct('kind', "probe", 'label', "probe");
    check(figureOutputName("{Plot}_{Unit}", "ds", pbSp, pbObs, 1, 1) == "pr_probe" ...
        && figureOutputName("{Name}_{Plot}", "ds", pbSp, pbObs, 1, 1) == "ds_pr" ...
        && figureOutputName("{Name}_{Plot}", "ds", pbSp, pbObs, 1, 3) == "ds_pr", ...
        'figureOutputName: a probe page''s {Unit} is "probe", never appended');
    pbCap = figureCaption(pbSp, pbT, Dataset=pbSrc.name);
    pbCap1 = figureCaption(pbSp, pbT(1, :));
    check(startsWith(pbCap, sprintf("pr: %d units laid out at their sites on the probe (1 shank) of %s; panels: raster, PSTH; aligned to ", ...
        height(pbT), pbSrc.name)) && endsWith(pbCap, "; each panel's y shared across the tiles.") && ~contains(pbCap, "observation") ...
        && startsWith(pbCap1, "pr: 1 unit laid out at its site on the probe (1 shank); panels: ") ...
        && ~contains(figureCaption(setfield(pbSp, 'probe', setfield(pbSp.probe, 'sharedY', false)), pbT), "shared"), ...
        sprintf('figureCaption of a probe figure: "%s"', pbCap));
    pbX = pbC.Export;
    pbLay = probeTileLayout(pbPF, pbSp.probe);
    pbSz = figureExportSize(pbX, pbPF, pbSp);
    pbPF0 = pbPF;
    pbPF0.tiles = pbPF.tiles([]);
    pbPF0.nTiles = 0;
    pbFg = newExportFigure(pbX, pbPF, pbSp);
    pbPap = pbFg.PaperSize;
    pbPos = pbFg.Position(3:4);
    close(pbFg);
    pbSz0 = figureExportSize(pbX, pbPF0, pbSp);
    pbSz2 = figureExportSize(pbX, pbPF);
    pbR4 = reshape([pbSp.panels.rect], 4, []);
    pbLevels = numel(unique(round(pbR4(2, :) + pbR4(4, :), 2)));   % the panels' top edges: raster over PSTH, 2
    check(pbLevels == 2 && all(abs(pbSz - [pbX.FigureSizeCm(1) max(pbX.FigureSizeCm(2), min(80, 2 + pbLay.nRows * pbLevels * 1.5))]) < 1e-12), ...
        sprintf(['figureExportSize of a probe figure: the Export width, 1.5 cm a level of panels (%d, their rects'' top ' ...
        'edges) of each of its %d rows of tiles and 2 cm (%.1f x %.1f cm)'], pbLevels, pbLay.nRows, pbSz));
    check(all(abs(pbSz0 - pbX.FigureSizeCm) < 1e-12), sprintf('figureExportSize of a probe figure without a tile: FigureSizeCm (%.1f x %.1f cm)', pbSz0));
    check(all(abs(pbSz2 - pbSz) < 1e-12), sprintf('figureExportSize of a probe figure without a spec: its own (%.1f x %.1f cm)', pbSz2));
    % the page is drawn at that size (exportFigure writes the figure's own size, and sets the PDF's paper from it); MATLAB
    % adjusts the paper of a figure taller than the screen by a percent or two (the paper is 18.2 x 25.7 cm for 18 x 26)
    check(all(abs(pbPos - pbSz) < 1e-9) && all(abs(pbPap ./ pbSz - 1) < 0.03), ...
        sprintf('newExportFigure of a probe figure: a page drawn at that size (%.3f x %.3f cm; paper %.3f x %.3f cm)', pbPos, pbPap));

    % a run: one page per dataset, the plan, the scripts
    pbC.Export.Folder = string(fullfile(root, "probe_out"));
    pbC.Export.Formats = "png";
    pbRR = EphysAnalysisRunner(pbC, LogFcn=[]);
    pbRows = pbRR.runDataset(1, Figures="pr", Export=true, Report=false);
    pbFiles = split(pbRows.Files, "; ");
    pbPl = pbRR.plan();
    check(height(pbRows) == 1 && pbRows.Status == "done" && pbRows.Message == sprintf("%d tile(s)", height(pbT)) ...
        && isscalar(pbFiles) && isfile(pbFiles) && endsWith(pbFiles, "_pr.png") ...
        && all(pbPl.Source(pbPl.Plot == "pr") == "probe") && all(pbPl.Source(pbPl.Plot == "pc") == "probe"), ...
        sprintf('runDataset draws a probe figure on one page ("%s", "%s"); plan says its Source is probe', pbRows.Message, pbFiles(1)));
    pbObsU = struct('kind', "unit", 'data', "units", 'unitId', pbT.unitId(1), 'channel', pbT.channel(1), 'label', pbT.label(1));
    pbRowsO = pbRR.runDataset(1, Figures="pr", Export=false, Report=false, Observation=pbObsU);
    check(pbRowsO.Status == "done" && pbRowsO.Message == pbRows.Message, 'Observation= of a run: a probe figure draws the probe whatever is picked');
    pbTxt = EphysAnalysisScript.standalone(pbC);
    pbPv = EphysAnalysisScript.preview(pbC, "pr", Datasets=pbRR.Keys(1));
    check(contains(pbTxt, "tilesT = figureProbeTiles(src, fspec);") && contains(pbTxt, "PF = figureProbeCompute(src, fspec);") ...
        && contains(pbTxt, "fig = newExportFigure(exportOpts, PF, fspec);") && contains(pbPv, "obsT = figureProbeTiles(src, spec);") ...
        && contains(pbPv, "F = figureProbeCompute(src, spec);") && ~contains(pbPv, "obs = obsT(i, :);"), ...
        'the standalone and preview scripts compute a probe figure with figureProbeTiles and figureProbeCompute, one page');
end

%% ============================================================================ probe figures: layout and render
if S.sec("16", "probe figures: layout and render (probeTileLayout, renderProbeFigure, renderFigure's dispatch)")
    % probeTileLayout on synthetic probes (pure)
    pageOk = @(B) all(B(:, 1) >= -1e-9 & B(:, 2) >= -1e-9 & B(:, 1) + B(:, 3) <= 1 + 1e-9 & B(:, 2) + B(:, 4) <= 1 + 1e-9);
    [gx, gy] = meshgrid(0:200:600, 0:25:175);   % a 4 x 8 probe: shanks 200 um apart, 25 um pitch
    gk = repmat(1:4, 8, 1);
    P4 = synthProbeFigure(gx(:), gy(:), gk(:), gx(:), gy(:), gk(:));
    L4 = probeTileLayout(P4, probeOpts());
    check(L4.n == 32 && L4.nCols == 4 && L4.nRows == 8 && isequal(L4.cols.shank, 1:4) && ~boxesOverlap(L4.box) && pageOk(L4.box) ...
        && isequal(L4.rows.um, 0:25:175) && all(diff(L4.rows.y) > 0) && ~any(L4.moved) && all(L4.row == repmat((1:8).', 4, 1)) ...
        && isequal(L4.depthTicks.label, compose("%g", 0:25:175)), ...
        'probeTileLayout schematic, a 4 x 8 probe: 4 columns (shanks 1-4), 8 rows from the bottom (0-175 um), no two tiles overlapping, every tile on the page');
    check(all(abs(L4.box(:, 4) - 0.9 / 8) < 1e-12) && all(abs(L4.box(:, 3) - 0.9 / 4) < 1e-12) ...
        && all(abs(L4.box(:, 2) + L4.box(:, 4) / 2 - L4.anchor(:, 2)) < 1e-12), ...
        'schematic tiles: tileHeight of a row high, tileWidth of a band wide, centered on their row');
    by = (0:20:140).';   % a Buzsaki-like shank: x alternating, y every 20 um
    bx = repmat([-10; 10], 4, 1);
    PB = synthProbeFigure(bx, by, ones(8, 1), bx, by, ones(8, 1));
    LB = probeTileLayout(PB, probeOpts());
    side = sign(LB.anchor(:, 1) - LB.cols.center);
    check(LB.nCols == 1 && LB.nRows == 8 && isequal(LB.rows.um, by.') && isequal(side, repmat([-1; 1], 4, 1)) && ~boxesOverlap(LB.box), ...
        'a staggered (Buzsaki-like) shank: one column, a row per 20 um step, the sites'' anchors left and right of the shank''s middle');
    nx = [0; 32; 16; 48; 0; 32; 16; 48];   % pairs of sites level with each other (Neuropixels-like)
    ny = [0; 0; 20; 20; 40; 40; 60; 60];
    PN = synthProbeFigure(nx, ny, ones(8, 1), nx, ny, ones(8, 1));
    LN = probeTileLayout(PN, probeOpts());
    check(LN.nCols == 1 && LN.nRows == 4 && isequal(LN.rows.n, [2 2 2 2]) && isequal(LN.rows.um, [0 20 40 60]) && ~boxesOverlap(LN.box) ...
        && pageOk(LN.box), 'level pairs of sites cluster into one row each (4 rows of 2), their tiles side by side');
    sy1 = (0:25:175).';
    s0 = zeros(8, 1);
    P2 = synthProbeFigure(s0, sy1, ones(8, 1), [0; 0; 0; NaN], [50; 50; 125; NaN], ones(4, 1));   % two units on one site, one more, one without a position
    L2 = probeTileLayout(P2, probeOpts());
    L2p = probeTileLayout(P2, probeOpts('layout', "physical"));
    check(L2.n == 4 && L2.nRows == 8 && abs(L2.box(1, 2) - L2.box(2, 2)) < 1e-12 && L2.box(1, 1) + L2.box(1, 3) <= L2.box(2, 1) + 1e-12 ...
        && abs(L2.box(1, 3) - 0.9 / 2) < 1e-12 && ~boxesOverlap(L2.box) && all(isnan(L2.box(4, :))) && all(isnan(L2.anchor(4, :))) ...
        && ~boxesOverlap(L2p.box) && abs(L2p.box(1, 2) - L2p.box(2, 2)) < 1e-12 && all(isnan(L2p.box(4, :))), ...
        'two units on one site share their band side by side (schematic and physical); a tile without a position has a NaN box');
    P3 = synthProbeFigure(s0, sy1, ones(8, 1), [0; 0; 0], [0; 25; 50], ones(3, 1));   % three units 25 um apart, tiles three pitches tall
    La = probeTileLayout(P3, probeOpts('layout', "physical", 'overlap', "allow", 'tileScale', 3));
    Ln = probeTileLayout(P3, probeOpts('layout', "physical", 'overlap', "nudge", 'tileScale', 3));
    [~, ordA] = sort(La.anchor(:, 2));
    [~, ordN] = sort(Ln.box(:, 2));
    check(boxesOverlap(La.box) && ~any(La.moved) && ~boxesOverlap(Ln.box) && pageOk(Ln.box) && isequal(ordA, ordN) ...
        && isequal(Ln.moved, [false; true; true]) && max(abs(Ln.anchor(:) - La.anchor(:))) < 1e-12 && Ln.nRows >= 1 && isempty(Ln.rows.y), ...
        'physical at tileScale 3: the tiles overlap where they fall ("allow"); "nudge" slides them apart in order, the moved ones marked, the anchors unchanged');
    P4l = synthProbeFigure(s0, sy1, ones(8, 1), zeros(4, 1), [0; 25; 50; 75], ones(4, 1));
    Ll = probeTileLayout(P4l, probeOpts('layout', "physical", 'overlap', "lanes", 'lanes', 2, 'tileScale', 3));
    check(Ll.box(1, 1) < Ll.box(2, 1) && abs(Ll.box(1, 1) - Ll.box(3, 1)) < 1e-12 && abs(Ll.box(2, 1) - Ll.box(4, 1)) < 1e-12 ...
        && ~boxesOverlap(Ll.box) && pageOk(Ll.box) && all(Ll.moved), ...
        '"lanes" 2: alternate tiles in the left and right lanes of the band, nudged within each lane, none overlapping');
    Ls = probeTileLayout(P3, probeOpts('layout', "physical", 'overlap', "shrink", 'tileScale', 3));
    check(Ls.shrink < 1 && Ls.shrink > 0 && ~boxesOverlap(Ls.box) && ~any(Ls.moved) && abs(Ls.box(1, 4) / La.box(1, 4) - Ls.shrink) < 1e-9 ...
        && abs(Ls.box(1, 3) / La.box(1, 3) - Ls.shrink) < 1e-9, ...
        sprintf('"shrink": every tile %.3f of its size (w and h alike), centered on its site, none overlapping', Ls.shrink));
    P0 = synthProbeFigure(s0, sy1, ones(8, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1));
    L0 = probeTileLayout(P0, probeOpts());
    P1 = synthProbeFigure(s0, sy1, ones(8, 1), 0, 75, 1);
    L1 = probeTileLayout(P1, probeOpts());
    L1p = probeTileLayout(P1, probeOpts('layout', "physical"));
    PX = P1;
    PX.sites.included(:) = false;
    LX = probeTileLayout(PX, probeOpts());
    check(L0.n == 0 && L0.nRows == 0 && isequal(size(L0.box), [0 4]) && L1.n == 1 && L1.nCols == 1 && pageOk(L1.box) ...
        && all(isfinite(L1.box)) && pageOk(L1p.box) && LX.nCols == 1 && LX.nRows == 1 && all(isfinite(LX.box)), ...
        'no tile: n 0, no rows; one tile: on the page (schematic and physical); no included site: the tiles stand for the sites');

    % renderProbeFigure on the "clean" fixture: a raster + PSTH tile at each of the probe's 8 sites
    fixtureA();
    cp = EphysAnalysisConfig();
    cp.Source.Root = FX.proj;
    cp.Defaults.EventRef.line = "Stim";
    cp.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cp = cp.addFigure("rasterPsth", Id="z_probe");
    rp = EphysAnalysisRunner(cp, LogFcn=[]);
    srcP = rp.source(1);
    spP = cp.figureFor("z_probe");
    spP.probe.enabled = true;   % a probe figure, laid out as the defaults say
    PFu = figureProbeCompute(srcP, spP);
    PF8 = PFu;   % 8 tiles: the units' results, one at each site
    nS = height(PF8.sites);
    PF8.tiles = PFu.tiles(mod(0:nS - 1, numel(PFu.tiles)) + 1);
    for i = 1:nS
        PF8.tiles(i).x = PF8.sites.x(i);
        PF8.tiles(i).y = PF8.sites.y(i);
        PF8.tiles(i).channel = PF8.sites.channel(i);
    end
    PF8.nTiles = nS;
    np = numel(spP.panels);
    iPsth = find([spP.panels.type] == "psth", 1);
    tileAxesOf = @(c) findall(c, 'Type', 'axes', '-function', @(a) isappdata(a, 'ProbeTile'));
    fgP = figure('Visible', 'off', 'Position', [100 100 800 800]);
    closeFgP = onCleanup(@() delete(fgP));
    tP = tic;
    hP = renderProbeFigure(PF8, spP, fgP);
    drawnow;
    secs = toc(tP);
    check(numel(PFu.tiles) >= 1 && nS == 8 && secs < 20, sprintf('a page of %d tiles (%d units of the fixture) drawn in %.1f s (under 20 s)', ...
        nS, numel(PFu.tiles), secs));
    ta = tileAxesOf(fgP);
    okPanel = all(arrayfun(@(a) ismember(string(getappdata(a, 'FigurePanel')), [spP.panels.id]) && ismember(string(a.Tag), ["axes" "rasterAxes"]), ta));
    check(numel(ta) == nS * np && okPanel && numel(hP.axes) == nS * np && isequaln(hP.layout, probeTileLayout(PF8, spP.probe)), ...
        sprintf('%d tiles x %d panels: %d axes with appdata ProbeTile and FigurePanel, tagged as panels (%d found)', nS, np, nS * np, numel(ta)));
    tbOn = ~arrayfun(@(a) a.Toolbar.Visible == "off", findall(fgP, 'Type', 'axes'));
    check(~any(tbOn), sprintf('no tile''s axes nor the probe axes shows the axes toolbar (%d do)', nnz(tbOn)));
    [okIn, okApart, why] = tilesPlaced(hP, fgP);
    check(okIn && okApart, sprintf('every tile''s axes inside the canvas, no two tiles overlapping (pixels; %s)', why));
    pa = findall(fgP, 'Type', 'axes', 'Tag', 'probeAxes');
    kids = fgP.Children;
    check(isscalar(pa) && isequal(getappdata(pa, 'ProbeAxes'), true) && pa == hP.probeAxes ...
        && all(arrayfun(@(a) find(kids == a) < find(kids == pa), ta)) && numel(findall(fgP, 'Tag', 'shankLabels')) == hP.layout.nCols ...
        && numel(findall(fgP, 'Tag', 'probeBody')) == 1 && ~isempty(findall(fgP, 'Tag', 'probeSites')) ...
        && all(arrayfun(@(x) x.HitTest == "off", findall(pa, 'Tag', 'probeSites'))), ...
        'the probe axes (tagged probeAxes) under every tile''s axes; its body, sites (taking no clicks) and one shank label per column');
    fgR = figure('Visible', 'off', 'Position', [100 100 700 800]);
    closeFgR = onCleanup(@() delete(fgR));
    renderFigure(PF8.tiles(1).F, spP, fgR);
    nLeg = numel(findall(fgR, 'Type', 'legend'));
    th = findall(fgP, 'Type', 'axes', 'Tag', 'titleHost');
    check(numel(findall(fgP, 'Type', 'legend')) == nLeg && nLeg <= 1 && isscalar(th) && contains(strjoin(string(th.Subtitle.String), " "), srcP.name) ...
        && strjoin(string(th.Title.String), " ") == hP.title && contains(hP.title, "z_probe"), ...
        sprintf('one legend as a tile''s figure has (%d), one title host with the title "%s" and the dataset as subtitle', nLeg, hP.title));
    lowY = arrayfun(@(t) t.box(2), hP.tiles);
    lowX = arrayfun(@(t) t.box(1), hP.tiles);
    cand = find(abs(lowY - min(lowY)) < 1e-6);
    [~, j] = min(lowX(cand));
    iS = cand(j);
    others = setdiff(1:nS, iS);
    bare = all(arrayfun(@(i) all(arrayfun(@(a) isempty(a.XTick) && isempty(a.YTick) && strjoin(string(a.XLabel.String), "") == "" ...
        && isempty(a.Colorbar), hP.tiles(i).axes)), others));
    sa = hP.tiles(iS).axes;
    rP4 = reshape([spP.panels.rect], 4, []);
    [~, iBot] = min(rP4(2, :));   % the bottom panel
    check(bare && ~isempty(sa(iPsth).YTick) && ~isempty(sa(iBot).XTickLabel) && strjoin(string(sa(iBot).XLabel.String), "") ~= "", ...
        sprintf('the scale tile (tile %d, bottom left) keeps its ticks and the bottom panel''s x label; every other tile has none', iS));
    tbS = hP.tiles(iS).box;
    dR = 0;
    for k = 1:np
        aR = sa(k);
        uR = aR.Units;
        aR.Units = 'pixels';
        rk = spP.panels(k).rect;
        dR = max(dR, max(abs(aR.Position - [tbS(1:2) + rk(1:2) .* tbS(3:4), rk(3:4) .* tbS(3:4)])));
        aR.Units = uR;
    end
    check(dR < 0.5, sprintf('a tile''s panels at their rects scaled into the tile''s box, flush (largest difference %.2g px)', dR));
    YL = cell2mat(arrayfun(@(t) t.axes(iPsth).YLim, hP.tiles, 'UniformOutput', false).');
    sF = spP;
    sF.probe.sharedY = false;
    fgF = figure('Visible', 'off', 'Position', [100 100 800 800]);
    closeFgF = onCleanup(@() delete(fgF));
    hF = renderProbeFigure(PF8, sF, fgF);
    YF = cell2mat(arrayfun(@(t) t.axes(iPsth).YLim, hF.tiles, 'UniformOutput', false).');
    check(all(abs(YL - YL(1, :)) < 1e-9, 'all') && max(abs(YL(1, :) - [min(YF(:, 1)) max(YF(:, 2))])) < 1e-9, ...
        sprintf('sharedY: every PSTH tile on one y range [%g %g], the union of the tiles'' own (sharedY false keeps each its own)', YL(1, :)));
    % the PSTH as a heat map, every tile one unit's but one at twice its rates: that one is on another color range
    sC = spP;
    sC.panels(iPsth).options.display = "heatmap";
    sC.panels(iPsth).ref.edge = "offset";
    PFc = PF8;
    for i = 1:nS; PFc.tiles(i).F = PFu.tiles(1).F; end
    i2 = others(1);
    PFc.tiles(i2).F.panels(iPsth).layers(1).R.rate = 2 * PFc.tiles(i2).F.panels(iPsth).layers(1).R.rate;
    hC = renderProbeFigure(PFc, sC, fgF);
    barOn = arrayfun(@(t) ~isempty(t.axes(iPsth).Colorbar), hC.tiles);
    cl1 = hC.tiles(iS).axes(iPsth).CLim;
    cl2 = hC.tiles(i2).axes(iPsth).CLim;
    ownBar = hC.tiles(i2).axes(iPsth).Colorbar;
    check(isequal(reshape(find(barOn), 1, []), sort([iS i2])) && max(abs(cl2 - 2 * cl1)) < 1e-9 * max(cl2) ...
        && string(ownBar.Location) == "east" && isequal(double(ownBar.Ticks), double(cl2)), ...
        sprintf(['color bars on the scale tile (tile %d, [%g %g]) and on the one tile of another color range (tile %d, [%g %g]), ' ...
        'its ticks its own limits; none on the tiles the scale tile''s bar is true for (bars on %s)'], iS, cl1, i2, cl2, mat2str(find(barOn))));
    subC = strjoin(string(hC.titleHost.Subtitle.String), " | ");
    check(contains(subC, spP.panels(iPsth).id + ": aligned to Stim offset") && ~contains(strjoin(string(th.Subtitle.String), " "), "aligned"), ...
        "a probe page names the panel with an event of its own under its title: " + subC);
    sC.panels(iPsth).options.cLim = [0 50];
    hC = renderProbeFigure(PFc, sC, fgF);
    barOn = arrayfun(@(t) ~isempty(t.axes(iPsth).Colorbar), hC.tiles);
    check(isequal(find(barOn), iS), 'with fixed color limits every tile is on the scale tile''s color bar: no other tile has one');
    nLab = numel(findall(fgP, 'Tag', 'tileLabels'));
    sN = spP;
    sN.probe.labels = "none";
    renderProbeFigure(PF8, sN, fgF);
    check(nLab == nS && isempty(findall(fgF, 'Tag', 'tileLabels')), sprintf('a label per tile (%d), none with labels "none"', nLab));
    PFs = PF8;
    PFs.tiles(3).skip = "no spikes here";
    PFs.tiles(3).F = [];
    hS = renderProbeFigure(PFs, spP, fgF);
    nt = signsIn(hS.tiles(3).note);
    check(hS.tiles(3).skipped && isgraphics(hS.tiles(3).note) && isscalar(nt) && signText(hS.tiles(3).note) == "no spikes here" ...
        && ~any(isgraphics(hS.tiles(3).axes)) && numel(tileAxesOf(fgF)) == (nS - 1) * np + 1, ...
        'a skipped tile is one empty axes with a "cannot draw" sign that holds why; the others drawn');
    hD = renderFigure(PF8, spP, fgF);
    check(isfield(hD, 'probeAxes') && numel(tileAxesOf(fgF)) == nS * np && numel(hD.tiles) == nS, ...
        'renderFigure draws a probe figure (kind "probeFigure") through renderProbeFigure');
    check(strcmp(errorId(@() renderProbeFigure(PF8, spP, axes(fgR))), 'renderProbeFigure:BadTarget'), 'an axes target is refused');
    pz0 = getpixelposition(pa);
    fgP.Position(3:4) = [560 700];
    fgP.SizeChangedFcn(fgP, []);   % MATLAB runs it for a visible figure only
    [okIn, okApart, why] = tilesPlaced(hP, fgP);
    pz = getpixelposition(pa);
    check(okIn && okApart && pz(3) < 560 && pz(4) < 700 && pz(3) < pz0(3) - 200, ...
        sprintf('resized to 560 x 700 px: laid out again (the probe axes %.0f px wide, were %.0f), every tile inside, none overlapping (%s)', ...
        pz(3), pz0(3), why));
    C = PlotAesthetics.components(hP.canvas);
    bad = C.Role == "" | ~ismember(C.Role, roles);
    check(~any(bad) && all(ismember(["probeAxes" "probeBody" "probeSites" "shankLabels" "tileLabels" "axes"], C.Role)), ...
        sprintf('every component of the page is tagged with a known role (%d components%s)', height(C), ...
        strjoin(" " + C.Type(bad) + " " + C.Role(bad), ",")));
    uP = uifigure('Visible', 'off', 'Position', [50 50 1100 760]);
    closeUP = onCleanup(@() delete(uP));
    okT = true;
    for mode = ["panel" "grid"]
        delete(uP.Children);
        if mode == "panel"; tg = uipanel(uP, 'Units', 'pixels', 'Position', [1 1 1000 740]); else; tg = uigridlayout(uP, [1 1]); end
        hT = renderProbeFigure(PF8, spP, tg);
        okT = okT && numel(tileAxesOf(hT.canvas)) == nS * np && isgraphics(hT.probeAxes);
    end
    check(okT, 'drawn into a uipanel and a grid layout too');
    % Scale: half the export page, every size half the export's
    delete(uP.Children);
    p1 = uipanel(uP, 'Units', 'pixels', 'Position', [1 1 800 700], 'BorderType', 'none');
    p2 = uipanel(uP, 'Units', 'pixels', 'Position', [1 1 400 350], 'BorderType', 'none', 'Visible', 'off');
    h1 = renderProbeFigure(PF8, spP, p1);
    h2 = renderProbeFigure(PF8, spP, p2, Scale=0.5);
    E = drawnSizes(p1);
    V = drawnSizes(p2);
    k = 1 + (V.prop == "SizeData");
    same = height(E) == height(V) && all(E.key == V.key) && all(E.prop == V.prop);
    dev = Inf;
    if same; dev = max(abs(V.val ./ (E.val .* 0.5 .^ k) - 1)); end
    w1 = h1.tiles(1).box(3) / 800;
    w2 = h2.tiles(1).box(3) / 400;
    check(same && dev < 1e-6 && abs(w2 / w1 - 1) < 0.03 && PlotAesthetics.drawScale(h2.canvas) == 0.5, ...
        sprintf('Scale 0.5: every size of the page''s %d parts half the export''s (largest deviation %.2g), a tile %.3f of the width vs %.3f', ...
        height(E), dev, w2, w1));
end

%% ============================================================================ label variables
if S.sec("17", "label variables: the list, their values, filled in by renderFigure, the right-click editor, validate, the report")
    fixtureA();
    cfg = EphysAnalysisConfig();
    cfg.Source.Root = FX.proj;
    cfg.Defaults.EventRef.line = "Stim";
    cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cfg.Defaults.Selection.groupBy = "Depth";
    cfg = cfg.addFigure("rasterPsth", Id="rp");
    rn = EphysAnalysisRunner(cfg, LogFcn=[]);
    src = rn.source(1);
    spec = cfg.figureFor("rp");
    Tu = figureObservations(src, spec);
    F = figureCompute(src, spec, Observation=Tu(1, :));
    kP = find([spec.panels.type] == "psth");
    kR = find([spec.panels.type] == "raster");

    % the list, and figureFileName's label kind
    L = figureLabelVariables();
    check(height(L) == 24 && numel(unique(L.Name)) == height(L) && all(ismember(["Line" "Edge" "Response" "Unit" "Epochs" "Name" "Measure" "MeasureX"], L.Name)) ...
        && isequal(string(L.Properties.VariableNames), ["Name" "Topic" "Meaning" "Example"]) && all(L.Meaning ~= "") && all(L.Example ~= ""), ...
        'figureLabelVariables(): a row per variable (name, topic, meaning, example), {Line} {Response} {Unit} among them');
    V0 = struct('Line', "Stim", 'Edge', "onset");
    check(figureFileName("Time (s) re {Line} {Edge}", V0, Kind="label") == "Time (s) re Stim onset" ...
        && figureFileName("x^{2} {Nope} {line}", V0, Kind="label") == "x^{2} {Nope} {line}" ...
        && figureFileName("no braces", V0, Kind="label") == "no braces" && figureFileName("{Line}/{Line}", V0, Kind="label") == "Stim/Stim" ...
        && strcmp(errorId(@() figureFileName("{Line}", V0)), 'figureFileName:UnknownToken'), ...
        'figureFileName Kind="label": each {Name} given filled, any other brace (unknown, wrong case, TeX) left as typed; file names unchanged');

    % the values: the figure's alignment and trials, the observation and data from F, a panel's own alignment
    sv = spec;
    sv.selection.response = ["Hit" "FA"];
    for q = 1:numel(sv.panels); sv.panels(q).selection.response = ["Hit" "FA"]; end   % (figureFor gives each panel the figure's)
    sv.panels(kP).ref = sv.ref;
    sv.panels(kP).ref.line = "Trial";
    sv.panels(kP).ref.edge = "offset";
    [T0, V] = figureLabelVariables(sv, F);
    [~, Vp] = figureLabelVariables(sv, F, Panel=kP);
    [~, Vn] = figureLabelVariables(sv, []);
    unitTxt = figureOutputName("{Unit}", src.name, spec, Tu(1, :), 1, 1);
    okV = V.Line == "Stim" && V.Edge == "onset" && V.Event == eventRefLabel(sv.ref) && V.Window == "-0.2 to 0.8 s" ...
        && V.Response == "Hit or FA" && V.Filter == "" && V.GroupBy == "Depth" && V.Group == "all" ...
        && V.Epochs == string(height(F.epochs)) && V.Unit == unitTxt && V.Observation == F.observation.label ...
        && V.Channel == string(F.observation.channel) && V.Name == src.name && V.Subject == F.subject && V.Sessions == "1" ...
        && V.Figure == "rp" && V.Panel == "" && V.Bin == "" && V.Date == string(datetime('now', 'Format', 'yyyy-MM-dd')) ...
        && isequal(T0.Value, arrayfun(@(n) V.(n), T0.Name));
    okP = Vp.Line == "Trial" && Vp.Edge == "offset" && Vp.Panel == sv.panels(kP).id && Vp.Bin == "10" && Vp.Smooth == "10" ...
        && Vp.Response == "Hit or FA";
    okN = Vn.Line == "Stim" && Vn.Unit == "<Unit>" && Vn.Epochs == "<Epochs>" && Vn.Name == "<Name>";
    check(okV && okP && okN, sprintf(['the values: the figure''s event, window and trials, F''s observation (%s), dataset and epochs (%s); ' ...
        'a panel''s own event and bins; without F "<Unit>"'], V.Unit, V.Epochs));
    subjName = subjectAndDate(string(src.name), string(cfg.Source.NamePattern));
    subjFile = loadAnalysisSource(rn.Outputs(1)).subject;
    check(V.Subject ~= "" && (V.Subject == subjFile || subjFile == "" && V.Subject == subjName), sprintf( ...
        '{Subject} is filled (%s): the behavior file''s subject ("%s"), else the name''s SubjectID (%s) as the Data tab lists it', ...
        V.Subject, subjFile, subjName));
    bf = string(rn.Outputs(1).BehaviorFile);   % a behavior file without a subject: the name's SubjectID
    bk = tempname + ".mat";
    copyfile(bf, bk);
    restoreB = onCleanup(@() copyfile(bk, bf));
    Bf = load(bf, 'behavior');
    Bf.behavior.subject = "";
    save(bf, '-struct', 'Bf', '-append');
    rn.clearSources();
    srcB = rn.source(1);
    copyfile(bk, bf);
    rn.clearSources();
    check(subjName ~= "" && srcB.subject == subjName, sprintf( ...
        'a behavior file naming no subject: the source''s subject is the name''s SubjectID (%s, want %s)', srcB.subject, subjName));
    clear restoreB
    sq = sv;
    st = EphysAnalysisConfig.defaults("SequenceStep");
    st.line = "Resp";
    st.edge = "offset";
    sq.ref.sequence = st;
    sq.ref.alignStep = Inf;
    [~, Vq] = figureLabelVariables(sq, []);
    sq.ref.alignStep = 0;
    [~, Vq0] = figureLabelVariables(sq, []);
    [~, Vo] = figureLabelVariables(sv, F, PerObservation=false);
    check(Vq.Line == "Resp" && Vq.Edge == "offset" && Vq0.Line == "Stim" && contains(Vq.Event, "then Resp offset") ...
        && Vo.Unit == "<Unit>" && Vo.Name == src.name, ...
        '{Line} and {Edge} follow the sequence step aligned to (alignStep); PerObservation=false leaves the observation''s "<Unit>"');
    % {Measure} and {MeasureX}: a trial panel's first enabled trials layer's measure (the figure's own text: its first trial panel's)
    cM = cfg.addFigure("trialScatter", Id="sc");
    cM.Figures(2).panels(1).layers(1).measure = struct('to', struct('line', "Platform", 'edge', "offset"));
    Lm2 = cM.Figures(2).panels(1).layers(1);
    Lm2.measure = struct('kind', "param", 'param', "RespLatency");
    cM.Figures(2).panels(1).layers = [cM.Figures(2).panels(1).layers(1) Lm2];
    cM.Figures(2).panels(1).layers(1).enabled = false;   % the first enabled one is the parameter's
    sM = cM.figureFor("sc");
    [~, Vm] = figureLabelVariables(sM, [], Panel=1);
    [~, Vm0] = figureLabelVariables(sM, []);
    sM.panels(1).type = "trialDist";
    [~, Vmd] = figureLabelVariables(sM, [], Panel=1);
    check(Vm.Measure == "RespLatency" && Vm.MeasureX == "Trial onset → Stim onset (ms)" && Vm0.Measure == "RespLatency" ...
        && Vmd.Measure == "RespLatency" && Vmd.MeasureX == "" && V.Measure == "" && Vp.Measure == "" && Vp.MeasureX == "" ...
        && figureFileName("{Measure} vs {MeasureX}", Vm, Kind="label") == "RespLatency vs Trial onset → Stim onset (ms)", ...
        '{Measure}: a trial panel''s first enabled trials layer''s measure (trialMeasureLabel; the figure''s own text: its first trial panel''s), {MeasureX} a scatter''s x measure; blank elsewhere');

    % renderFigure fills them in: the title, labels, note and a layer's name, each panel with its own values
    sr = spec;
    sr.title = "{Figure}: {Unit}, {Response} trials";
    sr.panels(kP).xLabel = "Time (s) re {Line} {Edge}";
    sr.panels(kP).yLabel = "Rate ({Bin} ms bins)";
    sr.panels(kP).note.text = "n = {Epochs}";
    sr.panels(kP).layers(1).name = "{Unit} PSTH";
    Fr = figureCompute(src, sr, Observation=Tu(1, :));   % (a layer's name is data: the compute keeps it as typed)
    drawTargets();
    delete(ufig.Children);
    pL = uipanel(ufig, 'Units', 'pixels', 'Position', [1 1 690 790], 'BorderType', 'none');
    hV = renderFigure(Fr, sr, pL, Reuse=true, Editable=true);
    axP = hV.panels(kP).axes;
    axR = hV.panels(kR).axes;
    noteTxt = "";
    if ~isempty(hV.panels(kP).note); noteTxt = strjoin(string(hV.panels(kP).note.String), " "); end
    [~, Ff] = figureLabelFill(Fr, sr);
    check(figTitle(hV) == "rp: " + V.Unit + ", all trials" && strjoin(string(axP.XLabel.String), "") == "Time (s) re Stim onset" ...
        && strjoin(string(axP.YLabel.String), "") == "Rate (10 ms bins)" && noteTxt == "n = " + V.Epochs ...
        && strjoin(string(axR.Title.String), "") == "" && Ff.panels(kP).layers(1).name == V.Unit + " PSTH", ...
        sprintf(['renderFigure fills the variables in: title "%s", the PSTH''s labels, its note "%s" and layer name; a title naming ' ...
        '{Unit} leaves the top-left panel untitled'], figTitle(hV), noteTxt));
    % the right-click editor edits the texts as typed; an edit of one is set in place, filled in
    ctx = getappdata(pL, PlotAesthetics.ContextKey);
    pid = sr.panels(kP).id;
    okCtx = isfield(ctx, 'ownLabels') && ctx.ownLabels.x(kP) == "Time (s) re {Line} {Edge}" ...
        && PlotAesthetics.typedLabel(ctx, pid, "x", "shown") == "Time (s) re {Line} {Edge}" ...
        && PlotAesthetics.typedLabel(ctx, sr.panels(kR).id, "y", "shown") == "shown";
    sr2 = sr;
    sr2.panels(kP).yLabel = "Spikes/s re {Line}";
    [~, how] = renderFigure(Fr, sr2, pL, Reuse=true, Editable=true);
    ctx2 = getappdata(pL, PlotAesthetics.ContextKey);
    check(okCtx && how == "inplace" && strjoin(string(axP.YLabel.String), "") == "Spikes/s re Stim" ...
        && ctx2.ownLabels.y(kP) == "Spikes/s re {Line}", ...
        'the right-click editor starts from the label as typed (an automatic one: as shown); a new label is set in place, filled in');

    % special characters: a TeX character name prints as its character in every text drawn as typed (figureLabelSymbols)
    mu = char(181);   % the micro sign, as in the figures' own "µm"
    tS = figureLabelSymbols(["Amplitude (\muV)" "\infty \int \in \inV" "\leftrightarrow \leftarrow \leq" ...
        "Phase (^\circ), ^{\circ}, 90\circ" "\Deltat \delta \Omega" "unit_12 x^2 x_{i} \foo C:\data \" "plain"]);
    wantS = ["Amplitude (" + mu + "V)" "∞ ∫ ∈ ∈V" "↔ ← ≤" "Phase (°), °, 90°" "Δt δ Ω" "unit_12 x^2 x_{i} \foo C:\data \" "plain"];
    check(isequal(tS, wantS) && isequal(figureLabelSymbols(tS), tS) && isequal(figureLabelSymbols('\pm 1'), '± 1') ...
        && ismissing(figureLabelSymbols(string(missing))) && trialMeasureLabel(struct('label', "\Deltat (\mus)")) == "Δt (" + mu + "s)", ...
        ['figureLabelSymbols: each name the longest that matches (\muV, \infty, \leftrightarrow), ^\circ a degree; _, ^, braces ' ...
        'and other backslashes as typed; twice is once; a char stays a char; a trial measure''s own label prints them']);
    Fs = Fr;
    Fs.observation.label = "su1_\mu";   % a value filled in is never read as a name
    Fs.panels(kP).layers(1).name = "\Delta {Unit}";
    ss = sr;
    ss.title = "{Observation} \alpha";
    ss.panels(kP).xLabel = "Time (\mus)";
    ss.panels(kP).note.text = "mean \pm SEM";
    ss.panels(kR).note.text = "\mu {Observation}";
    ss.panels(kR).note.interpreter = "tex";   % TeX reads its own names: kept, its values escaped
    [ssF, FsF] = figureLabelFill(Fs, ss);
    [~, Vs] = figureLabelVariables(ss, Fs, Panel=kP);
    sn = spec;
    sn.title = "\mu only";   % no brace anywhere: the names still print
    sn = figureLabelFill(F, sn);
    check(ssF.title == "su1_\mu α" && ssF.panels(kP).xLabel == "Time (" + mu + "s)" && ssF.panels(kP).note.text == "mean ± SEM" ...
        && ssF.panels(kR).note.text == "\mu su1\_\\mu" && FsF.panels(kP).layers(1).name == "Δ " + Vs.Unit && sn.title == mu + " only", ...
        sprintf(['figureLabelFill: the title ("%s"), an axis label, a note as typed and a layer''s name print their special characters, ' ...
        'before the variables are filled in (a value''s \\mu stays); a TeX note keeps its names; a text without braces too'], ssF.title));
    sr4 = sr2;
    sr4.panels(kP).xLabel = "Time (\mus) re {Line}";
    [~, how4] = renderFigure(Fr, sr4, pL, Reuse=true, Editable=true);
    ctx4 = getappdata(pL, PlotAesthetics.ContextKey);
    check(how4 == "inplace" && strjoin(string(axP.XLabel.String), "") == "Time (" + mu + "s) re Stim" ...
        && string(axP.XLabel.Interpreter) == "none" && ctx4.ownLabels.x(kP) == "Time (\mus) re {Line}", ...
        sprintf(['renderFigure draws "Time (\\mus) re {Line}" as "%s" (interpreter none), set in place; the right-click ' ...
        'editor keeps the text as typed'], strjoin(string(axP.XLabel.String), "")));
    % a per-group observation: a title naming {Group} gets no " · <group>"; a TeX note gets its values escaped
    Fg = F;
    Fg.observation.groupLabel = "Depth = 100";
    sg = sr;
    sg.title = "{Group} trials";
    [sg, ~, tvg] = figureLabelFill(Fg, sg);
    so = sr;
    so.title = "Own";
    [so, ~, tvo] = figureLabelFill(Fg, so);
    Fx = F;
    Fx.observation.label = "su1_RAT^2";
    sx = sr;
    sx.panels(kP).note.text = "{Observation}";
    sx.panels(kP).note.interpreter = "tex";
    sx = figureLabelFill(Fx, sx);
    check(figureAutoTitle(Fg, sg, tvg) == "Depth = 100 trials" && figureAutoTitle(Fg, so, tvo) == "Own · Depth = 100" && isequal(tvg, "Group") ...
        && sx.panels(kP).note.text == "su1\_RAT\^2", ...
        'a title naming {Group} is not told the group again (an own title is: "· <group>"); a TeX note''s values escaped');

    % validate: a name in braces that is no variable warns, with the one it likely meant; TeX braces do not
    cv = cfg;
    k = cv.figureIndex("rp");
    cv.Figures(k).title = "{line} {Foo} {Line}";
    cv.Figures(k).panels(kP).note.text = "x^{2} {epochs}";
    cv.Figures(k).panels(kP).note.interpreter = "tex";
    cv.Figures(k).panels(kP).xLabel = "{Bin} ms";
    mt = issueMessages(cv, "rp.title");
    mn = issueMessages(cv, "rp." + pid + ".note.text");
    mx = issueMessages(cv, "rp." + pid + ".xLabel");
    check(numel(mt) == 2 && any(contains(mt, "did you mean {Line}")) && any(contains(mt, "{Foo}") & contains(mt, "Label variables")) ...
        && isscalar(mn) && contains(mn, "did you mean {Epochs}") && isempty(mx) && ~has(cfg, "rp.title", "warning"), ...
        'validate: {line} and {Foo} warn (did you mean {Line}?); in a TeX note only a variable''s name in the wrong case; {Bin} is fine');

    % dataset variables: listed with Variables= (one named as a built-in is var_<name>), each valued from F's dataset; a
    % merged figure's sessions' values joined; a dataset without one leaves it as typed; validate knows them with DatasetVariables=
    setA = struct('probeDepth', DatasetVariables.entry("Probe Depth", 1200, Units="um"), 'Depth', DatasetVariables.entry("Depth", 3));
    setB = struct('probeDepth', DatasetVariables.entry("Probe Depth", 1400, Units="um"), 'cohort', DatasetVariables.entry("Cohort", "A"));
    Ld = figureLabelVariables(Variables={setA, setB});
    rD = Ld(Ld.Topic == "Dataset variables", :);
    Fd = F;
    Fd.variables = struct('probeDepth', 1200, 'Depth', 3);   % (figureCompute: F.variables, the dataset's values)
    [Td, Vd] = figureLabelVariables(sv, Fd, Variables={setA, setB});
    [Tdn, Vdn] = figureLabelVariables(sv, [], Variables={setA, setB});
    Fm = Fd;   % a figure merged across sessions: the sessions merged ("done"), their values joined
    Fm.sessions = table(["done"; "done"; "error"], [1200; 1400; 900], 'VariableNames', {'status', 'var_probeDepth'});
    [~, Vdm] = figureLabelVariables(sv, Fm);
    sd = sr;
    sd.title = "Depth {probeDepth} um, {cohort} {var_Depth}";
    sdF = figureLabelFill(Fd, sd);
    check(height(figureLabelVariables()) == 24 && isequal(rD.Name, ["probeDepth"; "var_Depth"; "cohort"]) ...
        && rD.Meaning(1) == "Probe Depth (um)" && rD.Example(1) == "1200, 1400" && rD.Example(3) == "A" ...
        && Vd.probeDepth == "1200" && Vd.var_Depth == "3" && Vd.Depth == V.Depth && ~isfield(Vd, 'cohort') ...
        && Td.Value(Td.Name == "probeDepth") == "1200" && Td.Value(Td.Name == "cohort") == "" ...
        && Tdn.Value(Tdn.Name == "probeDepth") == "<probeDepth>" && ~isfield(Vdn, 'probeDepth') ...
        && Vdm.probeDepth == "1200, 1400" && ~isfield(Vdm, 'var_Depth') && sdF.title == "Depth 1200 um, {cohort} 3", ...
        sprintf(['dataset variables: listed with Variables= (Depth as {var_Depth}), {probeDepth} prints the dataset''s ' ...
        'value, a merged figure''s sessions'' values joined, one the dataset lacks left as typed (title: "%s")'], sdF.title));
    cdv = cfg;
    cdv.Figures(k).title = "{probeDepth} {probedepth}";
    Ia = cdv.validate(CheckPaths=false);
    Ib = cdv.validate(CheckPaths=false, DatasetVariables={setA});
    ma = Ia.Message(Ia.Field == "rp.title");
    mb = Ib.Message(Ib.Field == "rp.title");
    check(numel(ma) == 2 && all(contains(ma, "unless it names a dataset variable")) && isscalar(mb) ...
        && contains(mb, "{probedepth}") && contains(mb, "did you mean {probeDepth}") && contains(mb, "nor a variable of the datasets"), ...
        'validate: without the datasets a name may be a dataset variable''s; with DatasetVariables= {probeDepth} is fine, {probedepth} meant it');

    % the report: one entry for every observation, so the observation's variables stay "<Unit>"
    sc = spec;
    sc.title = "{Line} {Unit} {Name}";
    cap = figureCaption(sc, Tu, Dataset=src.name);
    rep = newAnalysisReport();
    rep = addReportDataset(rep, src);
    rep = addReportFigure(rep, sc, F);
    check(contains(cap, "(Stim <Unit> " + src.name + ")") && rep.datasets(1).entries(1).title == "Stim <Unit> " + src.name, ...
        'the report''s heading and caption: the figure''s variables filled in, the observation''s left "<Unit>"');
    sc.title = "\Delta {Line}";
    cap = figureCaption(sc, Tu, Dataset=src.name);
    rep = addReportFigure(rep, sc, F);
    check(contains(cap, "(Δ Stim)") && rep.datasets(1).entries(end).title == "Δ Stim", ...
        'the report''s heading and caption print the title''s special characters (\Delta: Δ), as the figure does');
end

%% ============================================================================ downsampled signals
if S.sec("18", "downsampled signals: Source.Downsample, figureFor's layer rates, selectChannels' Rate, a continuous and a spectral layer at the lower rate, validate, JSON, the preview script")
    fixtureA();
    % the config: a rate per signal, [] (the rate on file) by default; save / load keeps it
    d0 = EphysAnalysisConfig().Source.Downsample;
    check(isequal(string(fieldnames(d0)).', DatasetOutputs.SignalTypes) && all(structfun(@isempty, d0)), ...
        'Source.Downsample: a field per signal (LFP, MUA, SPIKE, AUX, CSD), each [] (the rate on file) by default');
    cfg = EphysAnalysisConfig();
    cfg.Source.Root = FX.proj;
    cfg.Defaults.EventRef.line = "Stim";
    cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cfg = cfg.addFigure("continuous", Id="ct");
    cfg = cfg.addFigure("rasterPsth", Id="rp");
    cfg = cfg.addFigure("spectrum", Id="sp");
    lfpSp = layerOf("continuous");   % the template's spectrum is of the unit's spikes: a fixed LFP column instead
    lfpSp.binding = "fixed";
    lfpSp.channels = 1;
    cfg.Figures(cfg.figureIndex("sp")).panels(1).layers = lfpSp;
    cD = cfg;
    cD.Source.Downsample.LFP = 200;
    cD.Source.Downsample.AUX = 100;
    fj = fullfile(root, 'downsample.json');
    cD.save(fj);
    cJ = EphysAnalysisConfig.load(fj);
    check(cD.isequalConfig(cJ) && isequal(cJ.Source.Downsample.LFP, 200) && isequal(cJ.Source.Downsample.AUX, 100) ...
        && isempty(cJ.Source.Downsample.MUA) && isempty(cJ.LoadWarnings), ...
        'the rates survive save / load; a signal without one stays [] (the rate on file)');

    % validate: a bad rate; a spectrum past the band a downsampled signal keeps flat
    cB = cfg;
    cB.Source.Downsample.LFP = -5;
    cB.Source.Downsample.MUA = [250 500];
    IB = cB.validate(CheckPaths=false);
    I0 = cfg.validate(CheckPaths=false);
    check(any(IB.Section == "Source" & IB.Field == "Downsample.LFP" & IB.Severity == "error") ...
        && any(IB.Section == "Source" & IB.Field == "Downsample.MUA" & IB.Severity == "error") ...
        && ~any(I0.Section == "Source" & startsWith(I0.Field, "Downsample")), ...
        'validate: a rate below 0, or two rates, is an error at Source.Downsample.<signal>; no rate set, no issue');
    kSp = cD.figureIndex("sp");
    pSp = cD.Figures(kSp).panels(1);
    fpF = "sp." + pSp.id + ".options.fpass";
    c300 = cD; c300.Source.Downsample.LFP = 300;   % flat to 114 Hz
    c60 = cD; c60.Figures(kSp).panels(1).options.fpass = [0 60];
    mW = issueMessages(cD, fpF);
    check(pSp.layers(1).source == "LFP" && isequal(pSp.options.fpass, [0 100]) && isscalar(mW) && has(cD, fpF, "warning") ...
        && contains(mW, "0-76 Hz") && contains(mW, "Source.Downsample.LFP") && contains(mW, "at least 264 Hz") ...
        && isempty(issueMessages(c300, fpF)) && isempty(issueMessages(c60, fpF)) && isempty(issueMessages(cfg, fpF)), ...
        ['validate: a spectrum to 100 Hz of an LFP read at 200 Hz (flat to 76 Hz) warns, naming the band and the rate that would ' ...
        'keep 100 Hz; none at 300 Hz, with fmax 60 Hz, or without a rate']);

    % figureFor: each signal layer takes its signal's rate
    sCt = cD.figureFor("ct");
    sRp = cD.figureFor("rp");
    kC = find([sCt.panels.type] == "continuous", 1);
    lCt = sCt.panels(kC).layers(1);
    noRate = @(spec) all(arrayfun(@(p) all(arrayfun(@(L) isempty(L.downsample), p.layers)), spec.panels));
    check(lCt.source == "LFP" && isequal(lCt.downsample, 200) && noRate(sRp) && noRate(cfg.figureFor("ct")), ...
        'figureFor: a signal layer takes its signal''s rate (LFP 200 Hz); spike layers, and a config without rates, take none');

    % selectChannels' Rate: the columns asked for, anti-aliased (resampleSignal), each kept once made
    rn = EphysAnalysisRunner(cD, LogFcn=[]);
    src = rn.source(1);
    fsL = src.signalFs.LFP;
    [YL, fsY, mAll] = selectChannels(src, "LFP");
    [Y2, fs2, m2] = selectChannels(src, "LFP", Channels=[2 1], Rate=200);
    [Yw, fsw] = resampleSignal(YL(:, [2 1]), fsY, 200);
    [Y3, fs3] = selectChannels(src, "LFP", Channels=[2 1], Rate=200);   % again: the columns kept (CacheData)
    [Y4, fs4] = src.outputs.resampled("LFP", 200, 1);
    [Yh, fsh] = selectChannels(src, "LFP", Channels=2, Rate=2 * fsL);
    check(fsL > 200 && fs2 == 200 && fsw == 200 && isequal(Y2, Yw) && isa(Y2, 'single') && isequal(Y3, Y2) && fs3 == 200 ...
        && isequal(Y4, Y2(:, 2)) && fs4 == 200 && isequal(m2, mAll([2 1], :)) && fsh == fsL && isequal(Yh, YL(:, 2)) ...
        && ~isempty(errorId(@() selectChannels(src, "LFP", Rate=-1))) ...
        && strcmp(errorId(@() src.outputs.resampled("LFP", 200, 99)), 'DatasetOutputs:BadColumns'), ...
        sprintf(['selectChannels Rate=200: the columns asked for at 200 Hz, as resampleSignal brings them (%g Hz on file), ' ...
        'the same when read again; a rate above the one on file changes nothing; a bad rate or column is refused'], fsL));

    % a continuous layer at the lower rate; its panel at the rate on file is not taken from the cache
    sCt0 = cfg.figureFor("ct");
    Tc = figureObservations(src, sCt);
    obsC = Tc(1, :);
    [F0, K0] = figureCompute(src, sCt0, Observation=obsC);
    [FD, KD] = figureCompute(src, sCt, Observation=obsC, Reuse=K0);
    R0 = F0.panels(kC).layers(1).R;
    RD = FD.panels(kC).layers(1).R;
    oC = sCt.panels(kC).options;
    wC = sCt.panels(kC).window;
    bC = [];
    if oC.baseline.Mode ~= "none"; bC = oC.baseline.Window; end
    Yd = selectChannels(src, "LFP", Channels=obsC.column, Rate=200);
    RO = evokedPotential(Yd, 200, FD.epochs, Window=[wC.pre wC.post], Channels=1, Baseline=bC, Groups=FD.groups, ...
        Rectify=oC.transform == "rectify", Magnitude=oC.transform == "magnitude", Statistic=oC.statistic);
    made = KD([KD.kind] == "panel");
    check(R0.fs == fsL && R0.fsFile == fsL && RD.fs == 200 && RD.fsFile == fsL && all(abs(diff(RD.t) - 1 / 200) < 1e-9) ...
        && numel(RD.t) < numel(R0.t) && isequal(size(RD.mean), size(RO.mean)) ...
        && max(abs(RD.mean(:) - RO.mean(:))) <= 1e-6 * max(abs(RO.mean(:))) ...
        && ~isempty(made) && all([made.from] == 0) && FD.panels(kC).layers(1).name == F0.panels(kC).layers(1).name, ...
        sprintf(['a continuous LFP layer at 200 Hz: its epochs'' mean (%d samples; %d at %g Hz on file) as evokedPotential ' ...
        'gives on the resampled column, R.fsFile the rate on file; the panel cached at the rate on file computed again'], ...
        numel(RD.t), numel(R0.t), fsL));

    % a spectrum at the lower rate (Chronux: the bundled copy, on the path for these checks only)
    cxAdded = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        cxAdded = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(cxAdded);
    end
    cxBack = onCleanup(@() rmpathQuiet(cxAdded));
    if ChronuxDataset.hasChronux()
        c60.Source.Downsample.LFP = 200;
        c60f = cfg; c60f.Figures(kSp).panels(1).options.fpass = [0 60];
        sSpD = c60.figureFor("sp");
        Tsp = figureObservations(src, sSpD);
        FSD = figureCompute(src, sSpD, Observation=Tsp(1, :));
        FS0 = figureCompute(src, c60f.figureFor("sp"), Observation=Tsp(1, :));
        LSD = FSD.panels(1).layers(1);
        LS0 = FS0.panels(1).layers(1);
        band = @(R) R.f >= 5 & R.f <= 50;
        pD = mean(LSD.R.S(band(LSD.R), :), 'all');
        p0 = mean(LS0.R.S(band(LS0.R), :), 'all');
        check(LSD.skip == "" && LS0.skip == "" && LSD.R.fs == 200 && LS0.R.fs == fsL && all(LSD.R.f <= 60) ...
            && abs(pD / p0 - 1) < 0.1, ...
            sprintf(['a spectrum of the LFP read at 200 Hz: computed at 200 Hz, its power from 5 to 50 Hz within 10%% of the ' ...
            'spectrum at %g Hz on file (ratio %.3f): the anti-aliasing filter keeps the band below 0.38 x the rate'], fsL, pD / p0));
    else
        fprintf('  (Chronux not found: the spectrum at the lower rate is not checked)\n');
    end
    clear cxBack

    % the preview script reads the figure's signal at the rate its layers read it
    pv = EphysAnalysisScript.preview(cD, "ct", Datasets=rn.Keys(1));
    pv0 = EphysAnalysisScript.preview(cfg, "ct", Datasets=rn.Keys(1));
    check(contains(pv, "selectChannels(src, ""LFP"", Channels=spec.observe.channels, Rate=200)") && ~contains(pv0, "Rate="), ...
        'the preview script reads the channel figure''s LFP at 200 Hz, as its layers do; without a rate, at the rate on file');
end

%% ============================================================================ filtered signals
if S.sec("19", "filtered signals: Source.SignalFilter and a panel's options.filter, figureFor's layer filters, selectChannels' Filter, a continuous and a spectral layer filtered, a filter past Nyquist, validate, JSON, the preview script")
    fixtureA();
    % the config: a filter per signal, each off; options.filter (off) on the five signal types, a shared option of theirs
    f0 = EphysAnalysisConfig().Source.SignalFilter;
    T = EphysAnalysisConfig.panelTypes();
    sigTypes = ["continuous" "heatmap" "spectrum" "spectrogram" "coherence" "itpc"];
    hasF = false(1, height(T));
    for q = 1:height(T); hasF(q) = isfield(T.DefaultOptions{q}, 'filter'); end
    sharesF = true;
    for t = sigTypes; sharesF = sharesF && ismember("filter", EphysAnalysisConfig.sharedFieldsOf(t)); end
    check(isequal(string(fieldnames(f0)).', DatasetOutputs.SignalTypes) && ~any(structfun(@(f) f.enabled, f0)) ...
        && isequal(sort(T.Type(hasF)).', sort(sigTypes)) && sharesF ...
        && isequal(T.DefaultOptions{T.Type == "continuous"}.filter, SignalFilter.defaults()), ...
        ['Source.SignalFilter: a field per signal, each off; options.filter (off) on the continuous, heat map and spectral ' ...
        'types, a shared option of theirs']);
    cfg = EphysAnalysisConfig();
    cfg.Source.Root = FX.proj;
    cfg.Defaults.EventRef.line = "Stim";
    cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cfg = cfg.addFigure("continuous", Id="ct");
    cfg = cfg.addFigure("rasterPsth", Id="rp");
    cfg = cfg.addFigure("spectrum", Id="sp");
    lfpSp = layerOf("continuous");   % the template's spectrum is of the unit's spikes: a fixed LFP column instead
    lfpSp.binding = "fixed";
    lfpSp.channels = 1;
    kSp = cfg.figureIndex("sp");
    cfg.Figures(kSp).panels(1).layers = lfpSp;
    kCt = cfg.figureIndex("ct");
    jC = find([cfg.Figures(kCt).panels.type] == "continuous", 1);
    pid = cfg.Figures(kCt).panels(jC).id;
    theta = SignalFilter.preset("theta");
    notch = SignalFilter.preset("notch60");
    cF = cfg;
    cF.Source.SignalFilter.LFP = notch;
    cF.Figures(kCt).panels(jC).options.filter = theta;
    fj = fullfile(root, 'filters.json');
    cF.save(fj);
    cJ = EphysAnalysisConfig.load(fj);
    check(cF.isequalConfig(cJ) && isequal(cJ.Source.SignalFilter.LFP, notch) && isequal(cJ.Figures(kCt).panels(jC).options.filter, theta) ...
        && ~cJ.Source.SignalFilter.AUX.enabled && isempty(cJ.LoadWarnings), ...
        'the filters survive save / load: the LFP''s notch, the continuous panel''s theta band; the others off');

    % figureFor: a signal layer reads its signal's filter, then its panel's; spike layers none
    sCt = cF.figureFor("ct");
    lC = sCt.panels(jC).layers(1);
    noFilters = @(spec) all(arrayfun(@(p) all(arrayfun(@(L) isempty(L.filters), p.layers)), spec.panels));
    check(lC.source == "LFP" && isequal(lC.filters, [notch theta]) && noFilters(cF.figureFor("rp")) && noFilters(cfg.figureFor("ct")) ...
        && isequal(cF.figureFor("sp").panels(1).layers(1).filters, notch), ...
        ['figureFor: a signal layer reads the signal''s filter then its panel''s (the notch, then theta); the spectrum''s LFP ' ...
        'the notch alone; spike layers, and a config without filters, none']);

    % selectChannels' Filter: the columns through SignalFilter.apply, over the whole recording, at the rate read, each kept once made
    rn = EphysAnalysisRunner(cF, LogFcn=[]);
    src = rn.source(1);
    fsL = src.signalFs.LFP;
    YL = selectChannels(src, "LFP");
    [Y2, fs2] = selectChannels(src, "LFP", Channels=[2 1], Filter=theta);
    Yw = SignalFilter.apply(YL(:, [2 1]), fsL, theta);
    [Y3, fs3] = selectChannels(src, "LFP", Channels=1, Filter=theta);   % again: the column kept (CacheData)
    [Yr, fsr] = selectChannels(src, "LFP", Channels=1, Rate=200, Filter=[notch theta]);
    Yrw = SignalFilter.apply(selectChannels(src, "LFP", Channels=1, Rate=200), 200, [notch theta]);
    [Yo, fso] = src.outputs.prepared("LFP", 1, Filter=SignalFilter.defaults());
    check(fs2 == fsL && isequal(Y2, Yw) && isa(Y2, 'single') && isequal(Y3, Y2(:, 2)) && fs3 == fsL ...
        && fsr == 200 && isequal(Yr, Yrw) && fso == fsL && isequal(Yo, YL(:, 1)) ...
        && strcmp(errorId(@() selectChannels(src, "LFP", Channels=1, Rate=200, Filter=SignalFilter.preset("ripple"))), 'SignalFilter:Unusable'), ...
        sprintf(['selectChannels Filter=: the columns through SignalFilter.apply over the whole recording (%g Hz), the same when ' ...
        'read again; with Rate=200 filtered at 200 Hz after the downsampling; a filter off reads the column as it is; a band ' ...
        'past the Nyquist frequency is refused'], fsL));

    % a continuous layer read through its filters: the epochs' mean of the filtered column; the panel cached unfiltered computes again
    Tc = figureObservations(src, sCt);
    obsC = Tc(1, :);
    [F0, K0] = figureCompute(src, cfg.figureFor("ct"), Observation=obsC);
    [FF, KF] = figureCompute(src, sCt, Observation=obsC, Reuse=K0);
    R0 = F0.panels(jC).layers(1).R;
    RF = FF.panels(jC).layers(1).R;
    oC = sCt.panels(jC).options;
    wC = sCt.panels(jC).window;
    bC = [];
    if oC.baseline.Mode ~= "none"; bC = oC.baseline.Window; end
    Yf = selectChannels(src, "LFP", Channels=obsC.column, Filter=[notch theta]);
    RO = evokedPotential(Yf, fsL, FF.epochs, Window=[wC.pre wC.post], Channels=1, Baseline=bC, Groups=FF.groups, ...
        Rectify=oC.transform == "rectify", Magnitude=oC.transform == "magnitude", Statistic=oC.statistic);
    made = KF([KF.kind] == "panel");
    check(isempty(R0.filters) && isequal(RF.filters, [notch theta]) && RF.fs == fsL && isequal(size(RF.mean), size(RO.mean)) ...
        && max(abs(RF.mean(:) - RO.mean(:))) <= 1e-6 * max(abs(RO.mean(:))) && ~isequal(RF.mean, R0.mean) ...
        && ~isempty(made) && all([made.from] == 0), ...
        ['a continuous LFP layer read through the notch, then theta: its epochs'' mean as evokedPotential gives on the ' ...
        'filtered column (the whole recording filtered, then cut); R.filters the chain; the panel cached unfiltered computed again']);

    % a filter that cannot run at the layer's rate: the layer skipped with the reason; validate says it before the run
    cN = cfg;
    cN.Figures(kCt).panels(jC).options.filter = SignalFilter.preset("ripple");   % 150-250 Hz
    cN.Source.Downsample.LFP = 200;
    FN = figureCompute(src, cN.figureFor("ct"), Observation=obsC);
    LN = FN.panels(jC).layers(1);
    check(contains(LN.skip, "Nyquist frequency (100 Hz)") && isempty(LN.R) && has(cN, "ct." + pid + ".options.filter.cutoff", "error"), ...
        sprintf(['a ripple band (150-250 Hz) on an LFP read at 200 Hz: the layer skipped ("%s"); validate refuses it at ' ...
        'its options.filter.cutoff'], LN.skip));

    % a spectrum read through theta (Chronux: the bundled copy, on the path for these checks only)
    cxAdded = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        cxAdded = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(cxAdded);
    end
    cxBack = onCleanup(@() rmpathQuiet(cxAdded));
    if ChronuxDataset.hasChronux()
        c0S = cfg;
        c0S.Figures(kSp).panels(1).options.fpass = [0 60];
        cS = c0S;
        cS.Figures(kSp).panels(1).options.filter = theta;
        sS = cS.figureFor("sp");
        Tsp = figureObservations(src, sS);
        FSf = figureCompute(src, sS, Observation=Tsp(1, :));
        FS0 = figureCompute(src, c0S.figureFor("sp"), Observation=Tsp(1, :));
        Lf = FSf.panels(1).layers(1);
        L0 = FS0.panels(1).layers(1);
        inBand = @(R) R.f >= 5 & R.f <= 7;
        above = @(R) R.f >= 20 & R.f <= 50;
        rel = @(R) mean(R.S(above(R), :), 'all') / mean(R.S(inBand(R), :), 'all');
        drop = rel(L0.R) / rel(Lf.R);
        check(Lf.skip == "" && L0.skip == "" && isequal(Lf.R.filters, theta) && isempty(L0.R.filters) && drop > 30, ...
            sprintf('a spectrum of the LFP read through theta: the power at 20-50 Hz against 5-7 Hz falls %.3g-fold', drop));
    else
        fprintf('  (Chronux not found: the filtered spectrum is not checked)\n');
    end
    clear cxBack

    % validate: bad settings (Source and a panel); a cutoff past the band a downsampled signal keeps; a filter with no signal layer
    cB = cfg;
    badS = theta;
    badS.cutoff = [8 4];
    cB.Source.SignalFilter.AUX = badS;
    badP = theta;
    badP.order = 40;
    cB.Figures(kCt).panels(jC).options.filter = badP;
    IB = cB.validate(CheckPaths=false);
    cW = cfg;
    cW.Source.Downsample.LFP = 350;   % flat to 133 Hz
    cW.Source.SignalFilter.LFP = SignalFilter.preset("highGamma");   % 60-150 Hz
    IW = cW.validate(CheckPaths=false);
    cU = cfg.addFigure("spectrum", Id="su");   % the template's: the unit's spikes
    kSu = cU.figureIndex("su");
    cU.Figures(kSu).panels(1).options.filter = theta;
    pSu = cU.Figures(kSu).panels(1);
    I0 = cfg.validate(CheckPaths=false);
    check(any(IB.Section == "Source" & IB.Field == "SignalFilter.AUX.cutoff" & IB.Severity == "error") ...
        && any(IB.Section == "Figures" & IB.Field == "ct." + pid + ".options.filter.order" & IB.Severity == "error") ...
        && any(IW.Section == "Source" & IW.Field == "SignalFilter.LFP.cutoff" & IW.Severity == "warning") ...
        && ~any(IW.Section == "Source" & IW.Severity == "error") ...
        && pSu.layers(1).source == "units" && has(cU, "su." + pSu.id + ".options.filter", "warning") ...
        && ~any(startsWith(I0.Field, "SignalFilter") | contains(I0.Field, ".options.filter")), ...
        ['validate: a band-pass''s cutoffs reversed (Source) and an order of 40 (a panel) are errors; high gamma on an LFP ' ...
        'downsampled to 350 Hz warns (past the 133 Hz it keeps flat); a spectrum of spikes with a filter warns; no filter, no issue']);

    % the preview script reads the channel figure's signal through Source.SignalFilter, written out
    pv = EphysAnalysisScript.preview(cF, "ct", Datasets=rn.Keys(1));
    pv0 = EphysAnalysisScript.preview(cfg, "ct", Datasets=rn.Keys(1));
    check(contains(pv, "Filter=struct(") && contains(pv, """60 Hz line noise""") && ~contains(pv0, "Filter="), ...
        'the preview script reads the channel figure''s LFP through the notch (Source.SignalFilter, written out); without one, as recorded');
end

%% ============================================================================ the CSD
if S.sec("20", "the CSD as a signal: selectChannels' points, a config without its fields, the observations, a heat map, following layers, a spectrum, the magnitude refused, the skip reason, epochMatrix and sessionData, a CSD between the sites")
    fixtureC();
    drawTargets();
    cc = EphysAnalysisConfig();
    cc.Source.Root = FC.proj;
    cc.Defaults.EventRef.line = "Stim";
    cc.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
    cc = cc.addFigure("heatmap", Id="csd_hm");
    cc.Figures(cc.figureIndex("csd_hm")).panels.layers.source = "CSD";
    cc = cc.addFigure("continuous", Id="csd_ct");
    kCt = cc.figureIndex("csd_ct");
    cc.Figures(kCt).observe.data = "CSD";
    cc.Figures(kCt).panels.layers.source = "CSD";   % following the observation: the observed point
    pCt = cc.Figures(kCt).panels(1).id;
    rc = EphysAnalysisRunner(cc, LogFcn=[]);
    srcC = rc.source(1);
    IC = load(srcC.outputs.signalFile("CSD"), 'info');
    IC = IC.info.CSD;
    nP = numel(IC.labels);

    % selectChannels: a column per point, described from info.CSD; at the sites, each point is its site's channel
    [Yc, fsC, mC] = selectChannels(srcC, "CSD");
    [~, ~, mL] = selectChannels(srcC, "LFP");
    [onSite, at] = ismember(mC.recordingChannel, mL.recordingChannel);
    check(srcC.signals.CSD && fsC == IC.Fs && srcC.signalFs.CSD == IC.Fs && isa(Yc, 'single') && size(Yc, 2) == nP && nP >= 3 ...
        && isequal(mC.label, string(IC.labels(:))) && isequal(mC.channel, (1:nP).') ...
        && isequal(mC.recordingChannel, double(IC.points.channel(:))) && isequal(mC.shank, double(IC.points.shank(:))) ...
        && isequal(mC.x, double(IC.points.x_um(:))) && isequal(mC.y, double(IC.points.y_um(:))) && all(mC.units == "uA/mm^3") ...
        && all(onSite) && isequal(mC.y, mL.y(at)) && isequal(mC.shank, mL.shank(at)) && isequal(mC.label, mL.label(at)), ...
        sprintf(['selectChannels of the CSD: a column per point (%d), each described from info.CSD (label, recording channel, ' ...
        'shank, x, y; uA/mm^3); estimated at the sites, each point has its site''s channel, place and label'], nP));

    % a config saved before the CSD existed (no CSD under Source.Downsample and Source.SignalFilter) loads with its defaults
    fO = fullfile(root, 'csd_old.json');
    sO = cc.toStruct();
    sO.Source.Downsample = rmfield(sO.Source.Downsample, 'CSD');
    sO.Source.SignalFilter = rmfield(sO.Source.SignalFilter, 'CSD');
    writeJsonFile(fO, sO, NonFinite="string");
    cO = EphysAnalysisConfig.load(fO);
    check(isfield(cO.Source.Downsample, 'CSD') && isempty(cO.Source.Downsample.CSD) && ~cO.Source.SignalFilter.CSD.enabled ...
        && isempty(cO.LoadWarnings) && cc.isequalConfig(cO) && ~any(figIssues(cc).Severity == "error"), ...
        'a config saved without the CSD''s Downsample and SignalFilter fields loads with them at their defaults; the CSD figures validate');

    % a heat map of the CSD: each column of the CSD (here a shank) one block of rows from the top of the probe down, whatever
    % the style's SortShank / SortDepth (its default sorts by depth alone: the shanks' rows would alternate), the blocks
    % parted by a line and named on the y axis; colored about 0 in a diverging map, in µA/mm³
    ordC = csdDisplayOrder(IC);   % the points by column, each column from its top down (1-D columns: as the file has them)
    check(numel(unique(IC.points.shank)) == 2 && numel(IC.columns) == 2 && isequal(ordC(:).', 1:nP), ...
        sprintf('the CSD fixture: two shanks, a column each, the file''s points column by column from the top down (%d points)', nP));
    for sortShank = [false true]
        cH = cc;
        cH.Figures(cH.figureIndex("csd_hm")).style.SortShank = sortShank;
        Fh = rc.computeFigure(srcC, cH.figureFor("csd_hm"));
        Lh = Fh.panels(1).layers(1);
        clf(fig);
        hh = renderFigure(Fh, Fh.spec, fig);
        axH = hh.axes(1);
        imH = findall(axH, 'Type', 'image');
        cmH = colormap(axH);
        climH = clim(axH);
        gH = min(max(1, round(Fh.spec.panels(1).options.group)), height(Lh.R.groups));
        rowsH = imageColumns(imH, Lh.R.mean(:, :, gH));
        [tickH, tickY] = deal(string(axH.YTickLabel(:)), axH.YTick(:));
        divH = findall(axH, 'Tag', 'columnDivider');
        check(Lh.skip == "" && Lh.R.units == "uA/mm^3" && Lh.name == "CSD (" + nP + " points)" && isscalar(imH) ...
            && isequal(rowsH(:), Lh.meta.channel(ordC)) && string(axH.YLabel.String) == "CSD points" ...
            && isequal(tickH.', ["sh0" "sh1"]) && isequal(round(tickY.'), round([nP / 4 + 0.5, 3 * nP / 4 + 0.5])) ...
            && numel(divH) == 1 && abs(mean(divH(1).YData) - (nP / 2 + 0.5)) < 1e-9 ...
            && isequal(string(getappdata(imH, 'RowLabels')), mC.label(ordC)) && string(axH.Colorbar.Label.String) == "µA/mm³" ...
            && climH(1) < 0 && abs(sum(climH)) <= 1e-9 * max(abs(climH)) && cmH(1, 3) > cmH(1, 1) && cmH(end, 1) > cmH(end, 3) ...
            && all(cmH(round(end / 2), :) > 0.85), ...
            sprintf(['a heat map of the CSD (SortShank %d): a block of rows per shank, each from the top of the probe down ' ...
            '(the image''s rows, read back: %s ...), a line between the blocks, the y axis naming them (%s), each row''s ' ...
            'label for the data tips; limits symmetric about 0 (%.3g), a diverging map, its color bar in µA/mm³'], sortShank, ...
            strjoin(mC.label(rowsH(1:3)), " "), strjoin(tickH, ", "), climH(2)));
    end
    % an LFP heat map keeps its order: by depth across the shanks (the style's SortDepth), no block, a label per row
    cL = cc;
    cL.Figures(cL.figureIndex("csd_hm")).panels.layers.source = "LFP";
    FhL = rc.computeFigure(srcC, cL.figureFor("csd_hm"));
    LhL = FhL.panels(1).layers(1);
    clf(fig);
    hhL = renderFigure(FhL, FhL.spec, fig);
    imL = findall(hhL.axes(1), 'Type', 'image');
    rowsL = imageColumns(imL, LhL.R.mean(:, :, 1));
    check(isequal(rowsL(:), probeOrder(LhL.meta, height(LhL.meta), FhL.spec.style)) && numel(hhL.axes(1).YTick) == height(LhL.meta) ...
        && isempty(findall(hhL.axes(1), 'Tag', 'columnDivider')) && string(hhL.axes(1).YLabel.String) == "Channels", ...
        'an LFP heat map is drawn as before: probeOrder''s rows (the style''s sort), a label per row, no block');

    % the observations of a figure observing the CSD: its points, column by column from the top down, named by their sites' channels
    sc = cc.figureFor("csd_ct");
    T = figureObservations(srcC, sc);
    check(height(T) == nP && all(T.kind == "channel") && isequal(T.channel, mC.recordingChannel(T.column)) ...
        && isequal(T.column, mC.channel(ordC)) && T.depth(1) == max(mC.y) ...
        && T.label(1) == "CSD ch " + T.channel(1) + "  " + max(mC.y) + " µm", ...
        sprintf('figureObservations of the CSD: its points column by column, each from the top down ("%s"), by their sites'' channels', T.label(1)));
    Fc = rc.computeFigure(srcC, sc, Observation=T(2, :));
    Lc = Fc.panels(1).layers(1);
    clf(fig);
    hc = renderFigure(Fc, Fc.spec, fig);
    check(Lc.skip == "" && isequal(Lc.meta.channel, T.column(2)) && Lc.name == "CSD ch " + T.channel(2) && Lc.R.units == "uA/mm^3" ...
        && contains(strjoin(string(hc.axes(1).YLabel.String), " "), "Amplitude (µA/mm³)"), ...
        'a continuous layer following the observed point: that point, named by its site''s channel, its axis in µA/mm³');
    % an LFP layer following the observed point (its site's channel), a CSD layer following a unit (the point at its site)
    sc2 = sc;
    Lf = sc2.panels(1).layers(1);
    Lf.source = "LFP";
    sc2.panels(1).layers(2) = Lf;
    Fc2 = rc.computeFigure(srcC, sc2, Observation=T(2, :));
    cU = cc;
    cU.Figures(kCt).observe.data = "units";
    specU = cU.figureFor("csd_ct");
    Tu = figureObservations(srcC, specU);
    uOn = find(ismember(Tu.channel, mC.recordingChannel), 1);
    Fu = rc.computeFigure(srcC, specU, Observation=Tu(uOn, :));
    check(Fc2.panels(1).layers(2).skip == "" && Fc2.panels(1).layers(2).meta.recordingChannel == T.channel(2) ...
        && ~isempty(uOn) && Fu.panels(1).layers(1).skip == "" && Fu.panels(1).layers(1).meta.recordingChannel == Tu.channel(uOn) ...
        && has(cU, "csd_ct." + pCt + ".layers(1).source", "warning") ...
        && any(contains(issueMessages(cU, "csd_ct." + pCt + ".layers(1).source"), "estimated at the sites")), ...
        ['following by recording channel: an LFP layer takes the observed point''s site''s channel, a CSD layer the point at ' ...
        'the observed unit''s site (validate warns it needs a CSD estimated at the sites)']);

    % a continuous panel of every CSD point stacked by items: its rows column by column from the top down; with an LFP
    % layer beside it (two units on one panel): the axis states no unit some traces are not in, a stack of items puts
    % each row on its own scale and names its unit, validate warns
    cS0 = cc.addFigure("continuous", Id="csd_mix");
    kMx = cS0.figureIndex("csd_mix");
    pMx = cS0.Figures(kMx).panels(1).id;
    Lcs = layerOf("continuous");
    Lcs.source = "CSD";
    Lcs.binding = "fixed";
    cS0.Figures(kMx).panels(1).layers = Lcs;
    cS0.Figures(kMx).panels(1).options.stack = "items";
    cS0.Figures(kMx).panels(1).options.yLimMode = "rows";
    Fst = rc.computeFigure(srcC, cS0.figureFor("csd_mix"));
    clf(fig);
    hst = renderFigure(Fst, Fst.spec, fig);
    [~, oT] = sort(hst.axes(1).YAxis(1).TickValues, 'descend');
    rowsSt = string(hst.axes(1).YAxis(1).TickLabels(oT));
    check(isequal(rowsSt(:), "CSD ch " + mC.recordingChannel(ordC)) && ~any(figIssues(cS0).Field == "csd_mix." + pMx + ".layers"), ...
        sprintf('a stack of every CSD point: its rows column by column, each from the top down (%s ...); one unit: no warning', ...
        strjoin(rowsSt(1:3), ", ")));
    Lfx = Lcs; Lfx.source = "LFP"; Lfx.channels = 1;
    Lcx = Lcs; Lcx.channels = 1;
    cMx = cS0;
    cMx.Figures(kMx).panels(1).layers = [Lfx Lcx];
    cMx.Figures(kMx).panels(1).options.stack = "off";
    Fmx = rc.computeFigure(srcC, cMx.figureFor("csd_mix"));
    clf(fig);
    hmx = renderFigure(Fmx, Fmx.spec, fig);
    yOver = strjoin(string(hmx.axes(1).YLabel.String), " ");
    cMx.Figures(kMx).panels(1).options.stack = "items";
    Fmi = rc.computeFigure(srcC, cMx.figureFor("csd_mix"));
    clf(fig);
    hmi = renderFigure(Fmi, Fmi.spec, fig);
    yItems = strjoin(string(hmi.axes(1).YAxis(1).Label.String), " ");
    rowsMi = string(hmi.axes(1).YAxis(1).TickLabels);
    cMx.Figures(kMx).panels(1).options.stack = "groups";
    Fmg = rc.computeFigure(srcC, cMx.figureFor("csd_mix"));
    clf(fig);
    hmg = renderFigure(Fmg, Fmg.spec, fig);
    yGroups = strjoin(string(hmg.axes(1).YAxis(1).Label.String), " ");
    msgMx = issueMessages(cMx, "csd_mix." + pMx + ".layers");
    check(yOver == "Amplitude (mixed units)" && contains(yItems, "each row on its own scale") && ~contains(yItems, "µ") ...
        && any(endsWith(rowsMi, "(µV)")) && any(endsWith(rowsMi, "(µA/mm³)")) && ~contains(yGroups, "µ") && contains(yGroups, "mixed units") ...
        && has(cMx, "csd_mix." + pMx + ".layers", "warning") && any(contains(msgMx, "µV") & contains(msgMx, "µA/mm³")), ...
        sprintf(['LFP and CSD layers on one continuous panel: overlaid "%s"; stacked by items "%s", each row naming its unit ' ...
        '(%s); stacked by groups "%s"; validate warns: %s'], yOver, yItems, strjoin(rowsMi, ", "), yGroups, strjoin(msgMx, " | ")));

    % the magnitude (an accelerometer's axes as one) is refused for the CSD: no aggregate, validate's errors, the compute's skip
    cM = cc.addFigure("spectrum", Id="csd_sp");
    kSp = cM.figureIndex("csd_sp");
    pSp = cM.Figures(kSp).panels(1).id;
    Lsp = layerOf("continuous");
    Lsp.source = "CSD";
    Lsp.binding = "fixed";
    Lsp.channels = [1 2];
    cM.Figures(kSp).panels(1).layers = Lsp;
    cM.Figures(kSp).panels(1).layers.aggregate = "magnitude";
    cM.Figures(kCt).panels(1).options.transform = "magnitude";
    scM = cM.figureFor("csd_ct");
    FcM = rc.computeFigure(srcC, scM, Observation=T(1, :));
    check(isequal(EphysAnalysisConfig.aggregates("spectrum", "CSD"), "each") && isequal(EphysAnalysisConfig.aggregates("spectrum", "LFP"), ["each" "magnitude"]) ...
        && any(contains(issueMessages(cM, "csd_sp." + pSp + ".layers(1).aggregate"), "no meaning for the CSD's points")) ...
        && any(contains(issueMessages(cM, "csd_ct." + pCt + ".options.transform"), "no meaning for the CSD's points")) ...
        && startsWith(FcM.panels(1).layers(1).skip, "the magnitude transform"), ...
        'the magnitude: not offered for a CSD layer, an error on a spectrum''s CSD layer and a continuous panel''s transform, a skipped layer');

    % a spectrum of CSD points: its power in (µA/mm³)²/Hz; a magnitude layer skipped with the reason (with Chronux)
    cxAddedC = "";
    if ~ChronuxDataset.hasChronux() && isfolder(fullfile(repo, 'toolboxes', 'chronux'))
        cxAddedC = string(genpath(fullfile(repo, 'toolboxes', 'chronux')));
        addpath(cxAddedC);
    end
    cxBackC = onCleanup(@() rmpathQuiet(cxAddedC)); %#ok<NASGU>
    if ChronuxDataset.hasChronux()
        cS = cM;
        cS.Figures(kSp).panels(1).layers.aggregate = "each";
        Fsp = rc.computeFigure(srcC, cS.figureFor("csd_sp"));   % (its one layer is fixed: whatever the figure observes)
        Fsm = rc.computeFigure(srcC, cM.figureFor("csd_sp"));
        Lsp = Fsp.panels(1).layers(1);
        check(Lsp.skip == "" && Lsp.R.units == "(µA/mm³)²/Hz" && startsWith(Fsm.panels(1).layers(1).skip, "the magnitude aggregate"), ...
            sprintf('a spectrum of two CSD points: power in %s; the magnitude aggregate skipped with the reason', Lsp.R.units));
    else
        fprintf('  SKIP: Chronux is not on the path: the CSD''s spectrum is not tested\n');
    end
    rmpathQuiet(cxAddedC);

    % a dataset without the CSD: its figures skipped, the reason worded
    srcN = srcC;
    srcN.signals.CSD = false;
    rN = figureSkipReason(srcN, sc);
    check(rN == "no CSD extract" && contains(figureSkipRemedy(rN), "switch on CSD in the pipeline's Signals tab"), ...
        sprintf('without a CSD file: "%s" (%s)', rN, figureSkipRemedy(rN)));

    % epochMatrix and sessionData: a row (a column) per point, picked by its site's channel and by shank, in uA/mm^3
    Se = epochMatrixSettings([], data="CSD", ref=eventRef(line="Stim"), window=epochWindow(pre=-0.2, post=0.5));
    Re = epochMatrix(rc, Se, LogFcn=[]);
    pick = mC.recordingChannel([2 3]).';
    Re2 = epochMatrix(rc, epochMatrixSettings(Se, signal=struct('channels', pick)), LogFcn=[]);
    Dc = sessionData(srcC, epochMatrixSettings(Se, signal=struct('channels', pick)));
    Dsh = sessionData(srcC, epochMatrixSettings(Se, signal=struct('shanks', mC.shank(1))));
    check(height(Re.rows) == nP && isequal(Re.rows.label, mC.label) && isequal(Re.rows.y, mC.y) && Re.valueUnits == "uA/mm^3" ...
        && Re.labels.rows == "CSD points" && isequal(Re2.rows.label, mC.label([2 3])) && Dc.data == "CSD" ...
        && isequal(Dc.channels.label, mC.label([2 3])) && isequal(Dc.signal, Yc(:, [2 3])) && size(Dsh.signal, 2) == nnz(mC.shank == mC.shank(1)), ...
        'epochMatrix and sessionData of the CSD: a row per point (its label, place, uA/mm^3), picked by its site''s channel and by shank');
    ReK = epochMatrix(rc, epochMatrixSettings(Se, keepEpochs=true), LogFcn=[]);
    check(strcmp(errorId(@() epochMatrixCSD(ReK)), 'epochMatrixCSD:AlreadyCSD') && strcmp(errorId(@() sessionDataCSD(Dc)), 'sessionDataCSD:AlreadyCSD'), ...
        'epochMatrixCSD and sessionDataCSD (a CSD estimated after the fact) say plainly that the saved CSD is one already');

    % the values: epochMatrix's rows and sessionData's columns are Y.CSD's as the file holds it (read here with load), row
    % for row by each row's channel (its column of the CSD)
    YF = load(srcC.outputs.signalFile("CSD"), 'Y');
    YF = YF.Y.CSD;
    [Ev, Gv] = epochTable(srcC, Se.ref, Window=Se.window, Selection=Se.selection);
    Pv = evokedPotential(YF, fsC, Ev, Window=[Se.window.pre Se.window.post], Channels=Re.rows.channel.', Groups=Gv, Units="uA/mm^3");
    dV = max(abs(permute(Re.data, [2 1 3]) - Pv.mean), [], 'all');
    check(size(YF, 2) == nP && dV <= 1e-9 * max(abs(Pv.mean), [], 'all') && isequal(Dc.signal, YF(:, Dc.channels.channel)) ...
        && isequal(Dsh.signal, YF(:, Dsh.channels.channel)), ...
        sprintf(['epochMatrix''s rows and sessionData''s columns are the file''s Y.CSD columns their rows name (epoch means ' ...
        'within %.2g of evokedPotential on the file''s own Y.CSD)'], dV));
    % ChronuxDataset on the CSD file itself: Y.CSD, the points' labels, uA/mm^3
    cxC = ChronuxDataset(string(srcC.outputs.signalFile("CSD")), Signal="CSD");
    dxC = cxC.continuous();
    check(isequal(size(dxC), size(YF)) && isequal(dxC, double(YF)) && cxC.Fs == fsC && isequal(cxC.ChannelLabels(:), mC.label) ...
        && cxC.Info.units == "uA/mm^3", 'ChronuxDataset of the CSD file: Y.CSD at its rate, a column per point with its label, in uA/mm^3');

    % a CSD between the sites, made by the pipeline (its "step" grid, every 10 um; a column per x: two per shank): no point
    % has a recording channel and each lies on its column's line (its x); the heat map draws a block per column, each from
    % the top down, named by shank and x; the observations go by label, column by column; following and picking by
    % channel stop, saying why; picking by shank keeps the shank's points
    fixtureS();
    cS = cc;
    cS.Source.Root = FCS.proj;
    rS = EphysAnalysisRunner(cS, LogFcn=[]);
    srcS = rS.source(1);
    IS = load(srcS.outputs.signalFile("CSD"), 'info');
    IS = IS.info.CSD;
    nS = numel(IS.labels);
    ordS = csdDisplayOrder(IS);
    [~, ~, mS] = selectChannels(srcS, "CSD");
    colX = arrayfun(@(c) IS.columns(c).x_um, double(IS.points.column(:)));
    perCol = accumarray(double(IS.points.column(:)), 1).';
    check(IS.grid == "step" && numel(IS.columns) == 4 && all(perCol == arrayfun(@(c) numel(IS.columns(c).points), 1:4)) ...
        && all(isnan(mS.recordingChannel)) && isequal(mS.x, colX) && isequal(mS.shank, double(IS.points.shank(:))) ...
        && isequal(ordS(:).', 1:nS), ...
        sprintf(['the pipeline''s step grid, a column per x (%d columns, %s points): no recording channel, each point on its ' ...
        'column''s x; the file''s points column by column from the top down'], numel(IS.columns), mat2str(perCol)));
    FhS = rS.computeFigure(srcS, cS.figureFor("csd_hm"));
    LhS = FhS.panels(1).layers(1);
    clf(fig);
    hhS = renderFigure(FhS, FhS.spec, fig);
    imS = findall(hhS.axes(1), 'Type', 'image');
    rowsS = imageColumns(imS, LhS.R.mean(:, :, 1));
    tickS = string(hhS.axes(1).YTickLabel(:)).';
    namesS = "sh" + [0 0 1 1] + " x" + round(arrayfun(@(c) IS.columns(c).x_um, 1:4));
    check(isequal(rowsS(:), LhS.meta.channel(ordS)) && isequal(tickS, namesS) ...
        && numel(findall(hhS.axes(1), 'Tag', 'columnDivider')) == 3, ...
        sprintf('a heat map of the step grid''s CSD: a block per column, each from the top down, named %s', strjoin(tickS, ", ")));
    TS = figureObservations(srcS, sc);
    FuS = rS.computeFigure(srcS, specU, Observation=Tu(uOn, :));
    Fc2S = rS.computeFigure(srcS, sc2, Observation=TS(1, :));
    msgS = "";
    try
        sessionData(srcS, epochMatrixSettings(Se, signal=struct('channels', pick)));
    catch ME
        msgS = string(ME.identifier) + ": " + ME.message;
    end
    DshS = sessionData(srcS, epochMatrixSettings(Se, signal=struct('shanks', 1)));
    YS = load(srcS.outputs.signalFile("CSD"), 'Y');
    check(height(TS) == nS && all(isnan(TS.channel)) && all(startsWith(TS.label, "CSD sh")) && isequal(TS.column, mS.channel(ordS)) ...
        && startsWith(FuS.panels(1).layers(1).skip, "the CSD's points lie between the sites") ...
        && startsWith(Fc2S.panels(1).layers(2).skip, "the observed CSD point lies between sites") ...
        && startsWith(msgS, "epochMatrix:NoChannels") && contains(msgS, "pick its points by shank alone") ...
        && all(DshS.channels.shank == 1) && height(DshS.channels) == nnz(mS.shank == 1) ...
        && isequal(DshS.signal, YS.Y.CSD(:, DshS.channels.channel)), ...
        sprintf(['the step grid''s CSD: the observations by label, column by column ("%s"); a following layer skipped either ' ...
        'way; a pick by channel refused with what to do; a pick by shank its points, the file''s values'], TS.label(1)));
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysAnalysisFigures:Failures', '%d checks failed.', nFail);
end
end


function F = noCreatedFigure(F)
%noCreatedFigure  A computed figure without its own and its layers' creation times (computes made in different seconds).
F = rmfield(F, 'created');
for k = 1:numel(F.panels)
    F.panels(k) = noCreated(F.panels(k));
end
end


function P = noCreated(P)
%noCreated  A panel result without its layers' creation times (a compute made at another second).
for j = 1:numel(P.layers)
    if isstruct(P.layers(j).R) && isfield(P.layers(j).R, 'created'); P.layers(j).R = rmfield(P.layers(j).R, 'created'); end
end
end


function [F, s] = dropPanels(F, s, ids)
%dropPanels  A computed figure F and its spec S without the panels IDS, as EphysAnalysisConfig.removePanel leaves a spec (the others where they were).
for id = reshape(string(ids), 1, [])
    k = find([s.panels.id] == id, 1);
    s = EphysAnalysisConfig.removePanel(s, id);
    F.panels(k) = [];
end
end


function [ok, why] = sameTexts(A, B)
%sameTexts  The titles and axis labels of two drawings of renderFigure alike: every axes in order, each text's string, place and look.
why = "the same";
a = flipud(findall(A, 'Type', 'axes'));
b = flipud(findall(B, 'Type', 'axes'));
ok = numel(a) == numel(b);
if ~ok; why = sprintf('%d vs %d axes', numel(a), numel(b)); return; end
props = {'Interpreter', 'FontSize', 'FontWeight', 'FontAngle', 'Color', 'Visible', 'HorizontalAlignment', 'Rotation'};
for i = 1:numel(a)
    ta = [a(i).Title a(i).Subtitle a(i).XLabel reshape([a(i).YAxis.Label], 1, [])];
    tb = [b(i).Title b(i).Subtitle b(i).XLabel reshape([b(i).YAxis.Label], 1, [])];
    if numel(ta) ~= numel(tb); ok = false; why = sprintf('axes %d: its texts', i); return; end
    for j = 1:numel(ta)
        if ~isequal(string(ta(j).String), string(tb(j).String)) || any(abs(ta(j).Position - tb(j).Position) > 1e-6)
            ok = false; why = sprintf('axes %d (%s): text %d "%s"', i, a(i).Tag, j, strjoin(string(ta(j).String), " ")); return
        end
        for p = props
            if ~isequal(get(ta(j), p{1}), get(tb(j), p{1}))
                ok = false; why = sprintf('axes %d (%s): text %d %s', i, a(i).Tag, j, p{1}); return
            end
        end
    end
end
end


function T = drawnSizes(root)
%drawnSizes  Every size a scale multiplies (PlotAesthetics.SizeProps) of the parts renderFigure tagged in ROOT, its panels' axes and their labels: key, prop, val, sorted.
%   The hidden hosts of the title and of a note band (their own font shows
%   nothing) are left out; a vector (a legend's ItemTokenSize) gives its first value.
key = strings(0, 1); prop = strings(0, 1); val = zeros(0, 1);
for o = reshape(findall(root), 1, [])
    if ~startsWith(class(o), "matlab.graphics.") || o.Tag == "" || ismember(o.Tag, ["titleHost" "noteHost"]); continue; end
    parts = {o, string(class(o)) + ":" + o.Tag};
    if isa(o, 'matlab.graphics.axis.Axes')
        parts = [parts; {o.XLabel, o.Tag + ":xlabel"; o.YLabel, o.Tag + ":ylabel"; o.Title, o.Tag + ":title"}]; %#ok<AGROW>
    end
    for i = 1:size(parts, 1)
        for p = PlotAesthetics.SizeProps
            if ~isprop(parts{i, 1}, p); continue; end
            v = double(get(parts{i, 1}, p));
            if isempty(v); continue; end
            key(end+1, 1) = parts{i, 2}; %#ok<AGROW>
            prop(end+1, 1) = p; %#ok<AGROW>
            val(end+1, 1) = v(1); %#ok<AGROW>
        end
    end
end
T = sortrows(table(key, prop, val), {'key', 'prop', 'val'});
end


function [ok, why] = sameDrawing(A, B)
%sameDrawing  Two drawings of renderFigure alike: every axes in order (place, limits, ticks, labels, children), the legends and color bars.
%   A color bar kept from an earlier drawing may sit within a pixel of a
%   new one.
why = "the same";
a = flipud(findall(A, 'Type', 'axes'));
b = flipud(findall(B, 'Type', 'axes'));
ok = numel(a) == numel(b);
if ~ok; why = sprintf('%d vs %d axes', numel(a), numel(b)); return; end
props = {'Position', 'XLim', 'YLim', 'XTick', 'YTick', 'XTickLabel', 'YTickLabel', 'FontSize', 'Visible', 'Tag', ...
    'XAxisLocation', 'YAxisLocation', 'Color', 'Box'};
for i = 1:numel(a)
    for p = props
        va = get(a(i), p{1});
        vb = get(b(i), p{1});
        if isnumeric(va)
            same = isequal(size(va), size(vb)) && all(abs(va(:) - vb(:)) < 1e-6 | (isnan(va(:)) & isnan(vb(:))));
        else
            same = isequal(va, vb);
        end
        if ~same; ok = false; why = sprintf('axes %d (%s): %s', i, a(i).Tag, p{1}); return; end
    end
    for t = {'Title', 'XLabel', 'YLabel'}
        if ~isequal(string(a(i).(t{1}).String), string(b(i).(t{1}).String)) || ~isequal(a(i).(t{1}).FontSize, b(i).(t{1}).FontSize)
            ok = false; why = sprintf('axes %d: %s', i, t{1}); return
        end
    end
    ka = allchild(a(i));
    kb = allchild(b(i));
    if numel(ka) ~= numel(kb); ok = false; why = sprintf('axes %d: %d vs %d children', i, numel(ka), numel(kb)); return; end
    for j = 1:numel(ka)
        if ~strcmp(class(ka(j)), class(kb(j))) || ~strcmp(ka(j).Tag, kb(j).Tag)
            ok = false; why = sprintf('axes %d: child %d', i, j); return
        end
        for p = {'Color', 'LineWidth', 'FaceColor', 'XData', 'YData', 'Visible', 'LineStyle'}
            if isprop(ka(j), p{1}) && ~isequaln(get(ka(j), p{1}), get(kb(j), p{1}))
                ok = false; why = sprintf('axes %d: child %d (%s) %s', i, j, ka(j).Tag, p{1}); return
            end
        end
    end
end
la = findall(A, 'Type', 'legend');
lb = findall(B, 'Type', 'legend');
if numel(la) ~= numel(lb); ok = false; why = "the legends"; return; end
for i = 1:numel(la)
    if ~isequal(la(i).String, lb(i).String) || any(abs(la(i).Position - lb(i).Position) > 1e-6); ok = false; why = "legend " + i; return; end
end
ca = findall(A, 'Type', 'colorbar');
cb = findall(B, 'Type', 'colorbar');
if numel(ca) ~= numel(cb); ok = false; why = "the color bars"; return; end
px = getpixelposition(A);
for i = 1:numel(ca)
    if any(abs(ca(i).Position - cb(i).Position) .* px([3 4 3 4]) > 1); ok = false; why = "color bar " + i; return; end
end
end


function [ok, n, ep] = marksOnTicks(ax, lat)
%marksOnTicks  Every first-spike mark in AX sits on a tick of its row: a tick at its x whose middle is at its y.
%   N: the marks; EP: their epochs (appdata PlotEpochs, every mark line's); with LAT (a column, [] = not checked) each mark's
%   x is LAT of its epoch.
mk = findall(ax, 'Tag', 'firstSpike');
mk = mk(arrayfun(@(h) any(isfinite(h.XData)), mk));
tk = rasterTickLines(ax);
TX = zeros(0, 1); TY = zeros(0, 1);
for t = reshape(tk, 1, [])
    TX = [TX; reshape(t.XData(1:3:end), [], 1)]; %#ok<AGROW>
    TY = [TY; reshape((t.YData(1:3:end) + t.YData(2:3:end)) / 2, [], 1)]; %#ok<AGROW>
end
ok = ~isempty(mk);
n = 0;
ep = zeros(0, 1);
for h = reshape(mk, 1, [])
    x = h.XData(:);
    y = h.YData(:);
    e = reshape(getappdata(h, 'PlotEpochs'), [], 1);
    n = n + numel(x);
    ep = [ep; e]; %#ok<AGROW>
    for i = 1:numel(x)
        ok = ok && any(abs(TX - x(i)) < 1e-12 & abs(TY - y(i)) < 1e-9);
    end
    if ~isempty(lat); ok = ok && numel(e) == numel(x) && max(abs(lat(e) - x)) < 1e-12; end
end
end


function tk = rasterTickLines(h)
%rasterTickLines  The raster tick lines under H that hold ticks (not the legend's empty swatches).
tk = findall(h, 'Tag', 'rasterTicks');
tk = tk(arrayfun(@(t) ~all(isnan(t.XData(:))), tk));
end


function plantUnits(sortDir, from, to, splitId)
%plantUnits  Rename cluster FROM to TO in a phy folder (spike_clusters.npy and every cluster_*.tsv), then give every
%   other spike of TO to a new cluster SPLITID (same templates: the same peak channel, i.e. a second unit on the site).
f = fullfile(sortDir, 'spike_clusters.npy');
c = readNPY(f);
cls = class(c);
c = double(c);
c(c == from) = to;
mine = find(c == to);
c(mine(2:2:end)) = splitId;
writeNPY(f, cast(c, cls));
for t = reshape(dir(fullfile(sortDir, 'cluster_*.tsv')), 1, [])
    p = fullfile(t.folder, t.name);
    L = splitlines(string(fileread(p)));
    L = L(L ~= "");
    keep = L(1);
    extra = strings(0, 1);
    for i = 2:numel(L)
        parts = split(L(i), sprintf('\t'));
        if str2double(parts(1)) == from
            parts(1) = string(to);
            L(i) = strjoin(parts, sprintf('\t'));
            parts(1) = string(splitId);
            extra(end+1, 1) = strjoin(parts, sprintf('\t')); %#ok<AGROW>
        end
        keep(end+1, 1) = L(i); %#ok<AGROW>
    end
    writelines([keep; extra], p);
end
end


function p = figureTuningParamOf(src)
%figureTuningParamOf  The parameter a tuning panel without param or groupBy tunes over: the first numeric one with two values.
p = "";
for n = reshape(string(src.paramNames), 1, [])
    if n == "TrialType" || ~ismember(n, string(src.trials.Properties.VariableNames)); continue; end
    v = src.trials.(n);
    if (isnumeric(v) || islogical(v)) && numel(unique(double(v(isfinite(double(v)))))) >= 2
        p = n;
        return
    end
end
end


function cfg = setFigures(cfg, f)
cfg.Figures = f;
end


function cfg = withCLim(cfg, c)
%withCLim  The config with its last figure's (one-panel) color limits set to C.
cfg.Figures(end).panels.options.cLim = c;
end


function rmpathQuiet(p)
%rmpathQuiet  Take the folders P (a path string; "" = none) off the MATLAB path, quietly (also when they are already off).
if p == ""; return; end
w = warning('off', 'MATLAB:rmpath:DirNotFound');
restore = onCleanup(@() warning(w));
rmpath(char(p));
end


function rmdirQuiet(root)
if isfolder(root)
    try
        rmdir(root, 's');
    catch
    end
end
end


function r = figureBox(ax, ~)
%figureBox  An axes' plot box in its figure's pixels, [x y w h] (renderFigure places it in pixels on what it draws into).
u = ax.Units;
ax.Units = 'pixels';
r = ax.InnerPosition;
ax.Units = u;
if ~isa(ax.Parent, 'matlab.ui.Figure')
    p = getpixelposition(ax.Parent, true);
    r(1:2) = r(1:2) + p(1:2) - 1;
end
end


function [t, s] = figTitle(h)
%figTitle  The title and subtitle renderFigure gave a figure drawn on its canvas (its hidden titleHost axes').
th = findall(h.layout, 'Type', 'axes', 'Tag', 'titleHost');
t = "";
s = "";
if ~isscalar(th); return; end
t = strjoin(string(th.Title.String), " ");
s = strjoin(string(th.Subtitle.String), " ");
end


function [ok, why] = marginalsPlaced(h, canvas, f)
%marginalsPlaced  A trial scatter's plot and marginal strips (H.panels(1)) inside its laid-out box, flush, each strip a share F of it, the limits linked.
%   The x strip over or under the plot, the y strip right or left of it (as its layout says); positions in CANVAS's pixels.
ok = false;
A = [h.panels(1).axes reshape(h.panels(1).extraAxes, 1, [])];
if numel(A) ~= 3 || ~all(isgraphics(A)) || ~isappdata(canvas, 'FigureLayoutResult')
    why = "no plot with two strips";
    return
end
R = getappdata(canvas, 'FigureLayoutResult');
b = R.panels(1).box;
q = zeros(3, 4);
for i = 1:3
    u = A(i).Units;
    A(i).Units = 'pixels';
    q(i, :) = A(i).Position;
    A(i).Units = u;
end
m = q(1, :); x = q(2, :); y = q(3, :);
in = @(r) r(1) >= b(1) - 0.5 && r(2) >= b(2) - 0.5 && r(1) + r(3) <= b(1) + b(3) + 0.5 && r(2) + r(4) <= b(2) + b(4) + 0.5;
xFlush = (abs(x(2) - m(2) - m(4)) < 0.5 || abs(x(2) + x(4) - m(2)) < 0.5) && abs(x(1) - m(1)) < 0.5 && abs(x(3) - m(3)) < 0.5;
yFlush = (abs(y(1) - m(1) - m(3)) < 0.5 || abs(y(1) + y(3) - m(1)) < 0.5) && abs(y(2) - m(2)) < 0.5 && abs(y(4) - m(4)) < 0.5;
ok = in(m) && in(x) && in(y) && xFlush && yFlush && abs(x(4) - f * b(4)) < 0.5 && abs(y(3) - f * b(3)) < 0.5 ...
    && isequal(A(2).XLim, A(1).XLim) && isequal(A(3).YLim, A(1).YLim);
why = sprintf('box %s, plot %s, x strip %s, y strip %s', mat2str(round(b)), mat2str(round(m)), mat2str(round(x)), mat2str(round(y)));
end


function c = placeCell(rect, inset)
%placeCell  A panel for figurePlace: its rect and its labels' room, no band, one axes, not a legend panel.
c = struct('rect', rect, 'inset', inset, 'band', "", 'need', 0, 'shares', 1, 'fixed', false);
end


function r = cellRect(row, col, nRows, nCols)
%cellRect  The rect of a cell of an even grid of NROWS x NCOLS on the page, row 1 at the top: [x y width height].
r = [(col - 1) / nCols, (nRows - row) / nRows, 1 / nCols, 1 / nRows];
end


function deleteQuiet(f)
%deleteQuiet  Delete file F when it is there.
if isfile(f); delete(f); end
end


function S = signsIn(root)
%signsIn  The "cannot draw" signs under ROOT (brokenGraphic): their squares, each holding its message.
S = findall(root, '-function', @(o) isappdata(o, 'LayerNoteSign'));
end


function t = signText(root)
%signText  The messages of the "cannot draw" signs under ROOT, joined by " | " ("" without one).
t = strings(1, 0);
for s = reshape(signsIn(root), 1, [])
    t(end+1) = string(getappdata(s, 'LayerNote')); %#ok<AGROW>
end
if isempty(t); t = ""; else; t = strjoin(t, " | "); end
end


function o = probeOpts(varargin)
%probeOpts  A probe figure's layout settings (Figure.probe's defaults, enabled) with NAME, VALUE pairs set.
o = struct('enabled', true, 'layout', "schematic", 'overlap', "nudge", 'lanes', 2, 'shanks', [], 'channels', [], ...
    'depthRange', [], 'maxTiles', 64, 'maxPerSite', 3, 'tileWidth', 0.9, 'tileHeight', 0.9, 'tileScale', 1, ...
    'labels', "short", 'sharedY', true, 'scaleTile', true, 'showSites', true, 'leaders', true);
for i = 1:2:numel(varargin)
    o.(varargin{i}) = varargin{i + 1};
end
end


function PF = synthProbeFigure(sx, sy, sk, tx, ty, tk)
%synthProbeFigure  What probeTileLayout reads of a probe figure, on synthetic positions: PF.sites (every site included) and PF.tiles (x, y, shank, the nearest site's channel).
n = numel(sx);
sites = table((1:n).', sx(:), sy(:), sk(:), true(n, 1), 'VariableNames', {'channel', 'x', 'y', 'shank', 'included'});
tiles = struct('x', {}, 'y', {}, 'shank', {}, 'channel', {});
for i = 1:numel(tx)
    [~, c] = min(hypot(sx(:) - tx(i), sy(:) - ty(i)));
    if ~isfinite(tx(i)); c = NaN; end
    tiles(end+1) = struct('x', tx(i), 'y', ty(i), 'shank', tk(i), 'channel', c); %#ok<AGROW>
end
PF = struct('sites', sites, 'tiles', {tiles});
end


function tf = boxesOverlap(B)
%boxesOverlap  Whether any two boxes [x y w h] (rows of B; rows with a NaN left out) overlap by more than 1e-9 both across and up.
B = B(all(isfinite(B), 2), :);
tf = false;
for i = 1:size(B, 1) - 1
    for j = i + 1:size(B, 1)
        ox = min(B(i, 1) + B(i, 3), B(j, 1) + B(j, 3)) - max(B(i, 1), B(j, 1));
        oy = min(B(i, 2) + B(i, 4), B(j, 2) + B(j, 4)) - max(B(i, 2), B(j, 2));
        if ox > 1e-9 && oy > 1e-9
            tf = true;
            return
        end
    end
end
end


function [okIn, okApart, why] = tilesPlaced(h, canvas)
%tilesPlaced  Every drawn tile's axes inside CANVAS (pixels), and no two tiles (the box round each one's axes) overlapping.
q = getpixelposition(canvas);
B = NaN(numel(h.tiles), 4);
okIn = true;
why = "every tile placed";
for i = 1:numel(h.tiles)
    A = h.tiles(i).axes(isgraphics(h.tiles(i).axes));
    if isempty(A); continue; end
    P = zeros(numel(A), 4);
    for j = 1:numel(A)
        u = A(j).Units;
        A(j).Units = 'pixels';
        P(j, :) = A(j).Position;
        A(j).Units = u;
    end
    lo = min(P(:, 1:2), [], 1);
    hi = max(P(:, 1:2) + P(:, 3:4), [], 1);
    B(i, :) = [lo hi - lo];
    if any(lo < 0) || hi(1) > q(3) + 1 || hi(2) > q(4) + 1
        okIn = false;
        why = sprintf('tile %d at [%.1f %.1f %.1f %.1f] on %g x %g px', i, B(i, :), q(3), q(4));
    end
end
okApart = ~boxesOverlap(B);
end


function ord = csdDisplayOrder(I)
%csdDisplayOrder  Section 20's oracle: a CSD's points (info.CSD I) column by column (a 2-D column by x within it), each from its top (largest y) down.
P = I.points;
n = numel(I.labels);
col = double(P.column(:));
x = double(P.x_um(:));
dim2 = arrayfun(@(c) I.columns(c).dim == 2, col);
xk = zeros(n, 1);
xk(dim2) = x(dim2);
[~, ord] = sortrows([col xk -double(P.y_um(:)) (1:n).']);
end


function cols = imageColumns(im, M)
%imageColumns  Which column of M ([nTime x nCols], a result's mean) each row of the image IM draws: read back from its CData.
cols = zeros(0, 1);
if ~isscalar(im) || ~isgraphics(im); return; end
C = double(im.CData);
M = double(M).';
cols = zeros(size(C, 1), 1);
for i = 1:size(C, 1)
    [~, cols(i)] = min(max(abs(M - C(i, :)), [], 2));
end
end
