classdef EphysTraceViewer < handle
    % EphysTraceViewer  Fast multichannel trace view with spike overlays, one window at a time.
    %   V = EphysTraceViewer(AX) draws into the axes AX (a uiaxes or axes):
    %   one continuous signal (an EphysTraceSource: the recording, the
    %   Sorting .bin, or a derived LFP / MUA / SPIKE / AUX / CSD signal) as stacked
    %   lanes, spike layers over it (sorted units, detected spikes) and
    %   shaded periods (artifacts). It is what the app's Visualize tab shows.
    %
    %     v = EphysTraceViewer(ax, OverviewAxes=ax2);
    %     v.setSource(EphysTraceSource.recording(ds), 1:64);
    %     v.setLayers(EphysTraceViewer.unitLayer(ds.readSortedUnits()));
    %     v.setView(10, 2);            % 10 .. 12 s
    %
    %   Speed
    %   -----
    %   Only the window shown is read, with one window of margin on each
    %   side (less when a wide window would read more than MaxReadSamples),
    %   and each lane is reduced to one min / max pair per pixel column, so a
    %   draw costs about the same at any zoom and never scales with the
    %   recording's length. Panning inside the margin moves the axes limits
    %   only; a zoom or a pan past the margin draws again from the samples
    %   kept in memory (CacheSamples) and reads the disk only for rows it
    %   does not hold. Lanes of one color are drawn as one line, and each
    %   spike color as one line, so the number of graphics objects stays
    %   small whatever the channel or unit count. Interactions that arrive
    %   faster than a draw are merged (RenderDelay).
    %
    %   Wider views: the envelope
    %   -------------------------
    %   A view read at full rate is at most MaxReadSamples wide. For each
    %   source it shows, the viewer keeps an EphysTraceEnvelope: the min /
    %   max of every channel over blocks of samples, at several block sizes,
    %   cached in a file next to the dataset's outputs and, when there is
    %   none yet (BuildEnvelope), built in the background while the viewer
    %   is used (EnvelopeChangedFcn hears how far it is, envelopeNote says
    %   it in words). Once it is built, a view wider than one full-rate read
    %   - up to the whole recording - is drawn from its coarsest level with
    %   a block per pixel column or less, as the samples are stored (so only
    %   with no display Filter and Reference "none"; with either, the view
    %   stays within one full-rate read), and the overview strip draws the
    %   signal itself: per pixel column the median, over the lanes'
    %   channels, of each channel's min and max about its own middle. The
    %   strip (OverviewAxes) is an EphysTraceOverview: the signal, the
    %   spike density, the shaded periods and the view.
    %
    %   Lanes
    %   -----
    %   Lane k is centerd at y = -(k-1), one unit apart; a signal value v is
    %   drawn at center + (v - offset) / Spacing, so Spacing is the voltage
    %   between neighboring lanes (source units, Source.Units: microvolts,
    %   volts for AUX, uA/mm^3 for the CSD, which the scale bar says). The trace
    %   lanes (Channels, in order) come first; a spike layer placed on its
    %   own lanes ("raster") adds one lane per unit or channel after them.
    %   A large deflection crosses into the neighboring lanes; with
    %   ClipTraces (off by default) each trace is cut at its lane's edges,
    %   half a lane above and below its center (the waveforms recolored on
    %   it too), so it stays in its lane.
    %   With the lanes' shanks given (setChannels), a colored bar at the
    %   left edge spans the lanes of each shank, with one "Shank N" label
    %   per shank, among those shown (drawShankLabels); it stays there as
    %   the view pans.
    %   Row k of the source is drawn at (k-1)/Fs s and a spike at its time,
    %   so both share the recording's clock. A binned point is drawn at its
    %   bin's first sample.
    %
    %   Spike layers (unitLayer, detectedLayer) are drawn as
    %     "ticks"      a tick per spike: in the top half of its channel's
    %                  trace lane (detected spikes: the bottom half), or
    %                  across its own lane. Ticks are 2 points wide, edged in
    %                  the axes' color and drawn in front of the traces,
    %                  so a dense trace does not hide them
    %     "waveforms"  on a trace lane, the trace itself is recolored over
    %                  each spike's window (as phy's trace view does); on
    %                  its own lane (or with no trace), the stored waveform:
    %                  the detected snippet, or the unit's template. Stored
    %                  waveforms in microvolts are drawn RasterSpacing
    %                  apart, a scale of their own picked from the layers'
    %                  waveforms (LastRender.notes gives it), not the
    %                  traces' Spacing. More than MaxWaveforms spikes in
    %                  view, or a trace below 10 kHz, fall back to ticks
    %                  (LastRender.notes says so). With UnitFootprint, a
    %                  sorted unit's spike is recolored on every trace lane
    %                  of its footprint (the channels its template reaches,
    %                  unitLayer), not only on its peak channel's
    %   Each unit or channel takes a color of Palette.
    %
    %   exportSVG(FILE) saves the view shown as an SVG of vectors: a path
    %   per trace lane, a path per unit or channel on top of them, the
    %   event lines, the scale bar and the axes; not the shaded periods.
    %   exportFigure draws the same into an invisible figure of its own
    %   (for exportgraphics to another format, or edits first).
    %
    %   Events (setEvents, eventLines): digital-input lines, each drawn
    %     over the traces   (EventOverlay) a solid line at every onset and
    %                       a dotted one at every offset, across the lanes
    %     above the traces  (EventStrip) as a TTL trace, one row per line
    %                       (EventRowPixels tall) above the top lane
    %   An event line's ON is its first on row and OFF the first row after
    %   it, on the traces' clock, so a marker sits on the sample it names.
    %   jumpToEvent steps the view to a line's next or previous onset,
    %   shown EventJumpLead of the way into the window.
    %
    %   Interaction (the app routes the figure's events here)
    %   -----------------------------------------------------
    %     handleScroll(count, mods, t)  wheel: zoom time about T; Ctrl: scale
    %                                   the voltage; Shift: scroll the lanes
    %     handleKey(key, mods)          arrows: pan time / scale voltage;
    %                                   Shift+arrows: zoom time / scroll lanes;
    %                                   Ctrl+left/right, PageUp/Down, p/n:
    %                                   a window; Home/End; +/-: voltage;
    %                                   a: auto scale; r: reset
    %     beginDrag / dragTo / endDrag  drag to pan time (and lanes)
    %     seekOverview(t)               center the view on T (overview strip)
    %   and programmatically: setView, zoomTime, panTime, scaleVoltage,
    %   setSpacing, autoScale, scrollLanes, setVisibleLanes, resetView,
    %   jumpToEvent; setEvents / setEventShow with EventOverlay / EventStrip;
    %   maxWidth (the widest view) and envelopeNote.
    %
    %   See also EphysTraceSource, EphysPipelineApp.

    properties (SetAccess = private)
        Axes                                   % the axes drawn into
        OverviewAxes = []                      % optional strip: the whole recording
        Source = []                            % EphysTraceSource, or [] (spikes only)
        Layers struct = EphysTraceViewer.emptyLayers()
        Events struct = EphysTraceViewer.emptyEvents()   % event lines (eventLines)
        Channels (1,:) double = double.empty(1,0)   % source columns, in lane order
        TStart (1,1) double = 0                % left edge of the view (s)
        TWidth (1,1) double = 2                % width of the view (s)
        Spacing (1,1) double = 100             % source units between lanes
        RasterSpacing (1,1) double = NaN       % microvolts between own lanes, for stored waveforms (NaN = pick at the next draw)
        FirstLane (1,1) double = 1             % top lane shown
        % The last jumpToEvent (empty until one): the line's name, the
        % onset's index of count, its time t, and the view it set (tStart,
        % width; the view has not moved since while they match it).
        EventJump struct = struct('name', {}, 'index', {}, 'count', {}, 't', {}, 'tStart', {}, 'width', {})
        % The last draw: its bin (samples), whether it read the source at
        % full rate, the envelope level it was drawn from (0: the samples
        % themselves), its time, spikes, spike styles, notes and error.
        LastRender struct = struct('bin', NaN, 'read', false, 'level', 0, 'seconds', 0, ...
            'nSpikes', 0, 'styles', strings(1, 0), 'notes', strings(1, 0), 'error', "")
        Envelope = []                          % EphysTraceEnvelope of Source ([] = none)
    end

    properties
        VisibleLanes (1,1) double {mustBePositive} = 16   % lanes shown at once
        LaneColors = []                        % [numel(Channels) x 3]; [] = TraceColor
        LaneBreaks (1,:) double = double.empty(1,0)  % dotted line below these trace lanes
        LaneShanks (1,:) double = double.empty(1,0)  % the shank of each of Channels (NaN: none); empty = no shank labels
        LaneShankColors = []                   % [numel(Channels) x 3] the shank bars' colors; [] = TraceColor
        TraceColor (1,3) double = [0.15 0.15 0.15]
        Mode (1,1) string {mustBeMember(Mode, ["traces" "heatmap"])} = "traces"
        Colormap (1,1) string = "turbo"
        Filter struct = struct('type', "", 'cutoff', [], 'order', 4)   % display filter ("" = none)
        Reference (1,1) string {mustBeMember(Reference, ["none" "car" "cmr"])} = "none"   % across the channels shown
        RemoveOffset (1,1) logical = true      % center each lane on its median in view
        ClipTraces (1,1) logical = false       % cut each trace at its lane's edges (half a lane either side)
        Shading struct = struct('intervals', {}, 'color', {}, 'alpha', {})   % shaded periods (s)
        EventOverlay (1,1) logical = false     % event onsets / offsets drawn across the lanes
        EventStrip (1,1) logical = false       % event lines drawn as TTL traces above the lanes
        EventRowPixels (1,1) double {mustBePositive} = 16   % height of a TTL row (at most 40% of the plot together)
        EventJumpLead (1,1) double {mustBeInRange(EventJumpLead, 0, 1)} = 0.25   % where jumpToEvent puts the onset (fraction of the window)
        Duration (1,1) double = NaN            % time axis length without a source (s)
        DefaultWidth (1,1) double = 2          % window of resetView (s)
        MaxReadSamples (1,1) double = 2^27     % samples x channels one draw may read
        CacheSamples (1,1) double = 2^26       % samples x channels kept at full rate
        PieceSamples (1,1) double = 2^23       % samples x channels per read
        MaxWaveforms (1,1) double = 4000       % more spikes in view: ticks
        UnitFootprint (1,1) logical = false    % units' waveforms on every channel of their footprint, not only the peak's
        RenderDelay (1,1) double = 0.03        % merge interactions this close (s); 0 = draw at once
        BuildEnvelope (1,1) logical = true     % build a source's envelope in the background when it has none
        ViewChangedFcn = []                    % f(viewer) after the view changes
        EnvelopeChangedFcn = []                % f(viewer) as the envelope's build goes on, and when it ends
        BusyFcn = []                           % f(message) before a long read, f("") after
        Palette (:,3) double = EphysTraceViewer.defaultPalette()
    end

    properties (Dependent)
        TotalDuration   % the time axis: the source's length, else Duration (s)
        NumLanes        % trace lanes + raster lanes
    end

    properties (Access = private)
        TraceLines = gobjects(0, 1)
        SpikeLines = gobjects(0, 1)    % waveforms, one line per palette color
        TickLines = gobjects(0, 1)     % ticks, one line per palette color
        TickHalo = gobjects(0)         % every tick, wider, in the axes' color behind them
        EventMarks = gobjects(0, 1)    % per event line: onsets (2i-1), offsets (2i)
        EventTraces = gobjects(0, 1)   % per event line: its TTL trace
        StripLine = gobjects(0)        % between the TTL rows and the lanes
        StripBase (1,1) double = 0.5   % y of the top lanes' edge (the TTL rows sit above)
        ShadePatches = gobjects(0, 1)
        Image = gobjects(0)
        BreakLine = gobjects(0)
        ShankMarks = gobjects(0, 1)    % the shanks' bars and labels (drawShankLabels)
        ShankKey = {}                  % what they were drawn for
        SelectPatch = gobjects(0)
        ScaleLine = gobjects(0)
        ScaleText = gobjects(0)
        Message = gobjects(0)
        Overview = []           % EphysTraceOverview on OverviewAxes ([] = none)
        Env = []            % reduced samples: key, b, r0, mn, mx, offset, set, level (0: from full rate)
        Cache = []          % processed full-rate samples: key, r0, X, set
        Drawn = []          % what the axes show: span, b
        LastDraw = []       % the last draw's trace samples T, lanes, vis, span (exportSVG)
        Timer = []
        AxesListener = []   % deletes the viewer with its axes
        Drag = []
        AutoPending (1,1) logical = true
        Rate = []           % overview spike density ([] = work it out at the next draw)
        InRender (1,1) logical = false     % a draw is under way
        RenderAgain (1,1) logical = false  % a draw was asked for during it
        NoEnvelope (1,1) string = ""       % key of the source whose envelope could not be made
    end

    methods
        function obj = EphysTraceViewer(ax, opts)
            arguments
                ax (1,1)
                opts.OverviewAxes = []
            end
            obj.Axes = ax;
            obj.OverviewAxes = opts.OverviewAxes;
            setupTraceAxes(ax);
            obj.Image = image(ax, 'CData', zeros(1, 1, 'single'), 'CDataMapping', 'scaled', ...
                'Visible', 'off', 'HitTest', 'off', 'PickableParts', 'none');
            obj.BreakLine = line(ax, NaN, NaN, 'Color', [0.6 0.6 0.6], 'LineStyle', ':', ...
                'HitTest', 'off', 'PickableParts', 'none');
            obj.StripLine = line(ax, NaN, NaN, 'Color', [0.7 0.7 0.7], 'LineWidth', 0.75, ...
                'HitTest', 'off', 'PickableParts', 'none');
            obj.TickHalo = line(ax, NaN, NaN, 'Color', [1 1 1], 'LineWidth', 4, 'Visible', 'off', ...
                'Tag', 'TickHalo', 'HitTest', 'off', 'PickableParts', 'none');
            obj.SelectPatch = patch(ax, 'XData', NaN, 'YData', NaN, 'FaceColor', [0.85 0.2 0.2], ...
                'FaceAlpha', 0.15, 'EdgeColor', 'none', 'Visible', 'off', 'HitTest', 'off', 'PickableParts', 'none');
            obj.ScaleLine = line(ax, NaN, NaN, 'Color', [0 0 0], 'LineWidth', 2, ...
                'HitTest', 'off', 'PickableParts', 'none', 'Clipping', 'off');
            obj.ScaleText = text(ax, NaN, NaN, "", 'HorizontalAlignment', 'right', ...
                'VerticalAlignment', 'middle', 'FontSize', 10, 'Interpreter', 'none', ...
                'Color', [0 0 0], 'BackgroundColor', [1 1 1], 'Margin', 1, 'HitTest', 'off', 'PickableParts', 'none');
            obj.Message = text(ax, 0.5, 0.5, "", 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'Color', [0.4 0.4 0.4], 'FontSize', 12, ...
                'Interpreter', 'none', 'HitTest', 'off', 'PickableParts', 'none');
            if ~isempty(obj.OverviewAxes)
                obj.Overview = EphysTraceOverview(obj.OverviewAxes);
            end
            obj.AxesListener = listener(ax, 'ObjectBeingDestroyed', @(~, ~) delete(obj));
            obj.render();
        end

        function delete(obj)
            if ~isempty(obj.Timer) && isvalid(obj.Timer)
                stop(obj.Timer);
                delete(obj.Timer);
            end
            if ~isempty(obj.Envelope) && isvalid(obj.Envelope)
                delete(obj.Envelope);       % a build under way stops
            end
            if ~isempty(obj.Overview) && isvalid(obj.Overview)
                delete(obj.Overview);
            end
            delete(obj.AxesListener);
        end

        function d = get.TotalDuration(obj)
            if ~isempty(obj.Source)
                d = obj.Source.Duration;
            else
                d = obj.Duration;
            end
            if ~(d > 0); d = 1; end
        end

        function n = get.NumLanes(obj)
            n = numel(obj.Channels) + numel(rasterLanes(obj));
        end

        %% --- content ---------------------------------------------------------
        function setSource(obj, src, channels)
            %setSource  Show SRC (an EphysTraceSource, or [] for none) on CHANNELS.
            %   CHANNELS: source columns in lane order (default all). A new
            %   source is scaled automatically at its first draw. Its
            %   envelope is looked for (and, with BuildEnvelope, built in the
            %   background); the build of the previous source's stops.
            arguments
                obj (1,1) EphysTraceViewer
                src = []
                channels (1,:) double = []
            end
            same = ~isempty(src) && ~isempty(obj.Source) && src == obj.Source;
            obj.Source = src;
            if isempty(src)
                obj.Channels = double.empty(1, 0);
            elseif isempty(channels)
                obj.Channels = 1:src.NumChannels;
            else
                obj.Channels = channels(channels >= 1 & channels <= src.NumChannels);
            end
            if numel(obj.LaneColors) / 3 ~= numel(obj.Channels)
                obj.LaneColors = [];
            end
            if ~same
                obj.LaneShanks = double.empty(1, 0);   % another source's lanes: setChannels gives theirs
                obj.LaneShankColors = [];
                obj.Env = [];
                obj.Cache = [];
                obj.AutoPending = true;
            end
            obj.Drawn = [];
            obj.FirstLane = 1;
            obj.syncEnvelope();
            obj.clampView();
            obj.updateRate();
        end

        function setChannels(obj, channels, colors, breaks, shanks, shankColors)
            %setChannels  Lanes: source columns CHANNELS, their COLORS ([] = one color), BREAKS.
            %   SHANKS: the shank number of each lane (NaN: on none), labeled
            %   at the left edge in SHANKCOLORS (a row per lane, [] = one
            %   color); default none, no labels.
            arguments
                obj (1,1) EphysTraceViewer
                channels (1,:) double
                colors = []
                breaks (1,:) double = double.empty(1,0)
                shanks (1,:) double = double.empty(1,0)
                shankColors = []
            end
            if isempty(obj.Source); return; end
            obj.Channels = channels(channels >= 1 & channels <= obj.Source.NumChannels);
            obj.LaneColors = colors;
            if size(colors, 1) ~= numel(obj.Channels); obj.LaneColors = []; end
            obj.LaneBreaks = breaks;
            obj.LaneShanks = shanks;
            obj.LaneShankColors = shankColors;
            obj.Drawn = [];
            obj.clampView();
        end

        function setLayers(obj, layers)
            %setLayers  Spike layers to overlay (unitLayer / detectedLayer structs).
            if isempty(layers)
                layers = EphysTraceViewer.emptyLayers();
            end
            obj.Layers = layers;
            obj.RasterSpacing = NaN;
            obj.Drawn = [];
            obj.clampView();
            obj.updateRate();
        end

        function setLayerStyle(obj, name, style, placement)
            %setLayerStyle  STYLE ("ticks" | "waveforms" | "off") and PLACEMENT of layer NAME.
            arguments
                obj (1,1) EphysTraceViewer
                name (1,1) string
                style (1,1) string {mustBeMember(style, ["ticks" "waveforms" "off"])}
                placement (1,1) string {mustBeMember(placement, ["channels" "raster"])} = "channels"
            end
            i = find(string({obj.Layers.name}) == name, 1);
            if isempty(i); return; end
            obj.Layers(i).style = style;
            obj.Layers(i).placement = placement;
            obj.Drawn = [];
            obj.clampView();
            obj.updateRate();
        end

        function setLayerGroups(obj, name, show, order)
            %setLayerGroups  Which units / channels of layer NAME are drawn (SHOW), and their lane ORDER.
            arguments
                obj (1,1) EphysTraceViewer
                name (1,1) string
                show (1,:) logical
                order (1,:) double = []
            end
            i = find(string({obj.Layers.name}) == name, 1);
            if isempty(i); return; end
            if numel(show) == numel(obj.Layers(i).labels)
                obj.Layers(i).show = show;
            end
            if ~isempty(order)
                obj.Layers(i).order = order;
            end
            obj.Drawn = [];
            obj.clampView();
            obj.updateRate();
        end

        function setEvents(obj, events)
            %setEvents  Event lines to draw (an eventLines struct; [] = none).
            if isempty(events)
                events = EphysTraceViewer.emptyEvents();
            end
            obj.Events = events;
            obj.EventJump = obj.EventJump([]);
            obj.Drawn = [];
        end

        function setEventShow(obj, show)
            %setEventShow  Which event lines are drawn (SHOW, one per line).
            arguments
                obj (1,1) EphysTraceViewer
                show (1,:) logical
            end
            if numel(show) ~= numel(obj.Events); return; end
            for i = 1:numel(show)
                obj.Events(i).show = show(i);
            end
            obj.Drawn = [];
        end

        function setSelection(obj, iv)
            %setSelection  Shade [t0 t1] as a selection being made ([] = none).
            if isempty(iv)
                set(obj.SelectPatch, 'Visible', 'off', 'XData', NaN, 'YData', NaN);
                return
            end
            y = laneExtent(obj);
            set(obj.SelectPatch, 'XData', [iv(1) iv(2) iv(2) iv(1)], ...
                'YData', [y(1) y(1) y(2) y(2)], 'Visible', 'on');
        end

        %% --- view --------------------------------------------------------------
        function setView(obj, t0, width)
            %setView  Show T0 .. T0+WIDTH seconds (clamped to the recording).
            if nargin < 3 || isempty(width); width = obj.TWidth; end
            oldWidth = obj.TWidth;
            obj.TWidth = width;
            obj.TStart = t0;
            obj.clampView();
            D = obj.Drawn;
            if ~isempty(D) && abs(obj.TWidth - oldWidth) <= 1e-9 * oldWidth ...
                    && obj.TStart >= D.span(1) - 1e-12 && obj.TStart + obj.TWidth <= D.span(2) + 1e-12
                % Inside what is drawn: move the limits only.
                obj.Axes.XLim = [obj.TStart, obj.TStart + obj.TWidth];
                obj.placeScale();
                EphysTraceViewer.placeShankLabels(obj.ShankMarks, obj.Axes.XLim);
                obj.updateOverviewView();
                obj.notifyView();
                return
            end
            obj.requestRender();
        end

        function zoomTime(obj, f, anchor)
            %zoomTime  The view F times wider, ANCHOR (s; default the center) staying put.
            if nargin < 3 || isempty(anchor) || ~isfinite(anchor)
                anchor = obj.TStart + obj.TWidth / 2;
            end
            anchor = min(max(anchor, obj.TStart), obj.TStart + obj.TWidth);
            w = clampWidth(obj, obj.TWidth * f);
            obj.setView(anchor - (anchor - obj.TStart) * w / obj.TWidth, w);
        end

        function panTime(obj, frac)
            %panTime  Move the view by FRAC of its width.
            obj.setView(obj.TStart + frac * obj.TWidth, obj.TWidth);
        end

        function scaleVoltage(obj, f)
            %scaleVoltage  Traces, and the waveforms on their own lanes, F times taller.
            if ~(f > 0 && isfinite(f)); return; end
            obj.RasterSpacing = obj.RasterSpacing / f;
            obj.setSpacing(obj.Spacing / f);
        end

        function setSpacing(obj, s)
            %setSpacing  S source units (Source.Units, microvolts for a voltage) between neighboring lanes.
            if ~(s > 0 && isfinite(s)); return; end
            obj.Spacing = s;
            obj.AutoPending = false;
            obj.requestRender();
        end

        function autoScale(obj)
            %autoScale  Pick Spacing from the signal in view, RasterSpacing from the waveforms (and draw).
            obj.AutoPending = true;
            obj.RasterSpacing = NaN;
            obj.requestRender();
        end

        function scrollLanes(obj, n)
            %scrollLanes  Move the lanes shown by N (positive = further down).
            obj.setFirstLane(obj.FirstLane + n);
        end

        function setFirstLane(obj, k)
            %setFirstLane  Show lanes from K.
            k = min(max(1, round(k)), max(1, obj.NumLanes - obj.VisibleLanes + 1));
            if k == obj.FirstLane; return; end
            obj.FirstLane = k;
            obj.requestRender();
        end

        function setVisibleLanes(obj, n)
            %setVisibleLanes  Show N lanes at once.
            obj.VisibleLanes = max(1, round(n));
            obj.FirstLane = min(obj.FirstLane, max(1, obj.NumLanes - obj.VisibleLanes + 1));
            obj.requestRender();
        end

        function resetView(obj)
            %resetView  DefaultWidth from the current start, top lane, automatic scale.
            obj.FirstLane = 1;
            obj.TWidth = obj.DefaultWidth;
            obj.AutoPending = true;
            obj.RasterSpacing = NaN;
            obj.clampView();
            obj.requestRender();
        end

        function seekOverview(obj, t)
            %seekOverview  Center the view on T seconds.
            obj.setView(t - obj.TWidth / 2, obj.TWidth);
        end

        function [t, k, n] = jumpToEvent(obj, name, direction)
            %jumpToEvent  Show the next (DIRECTION 1) or previous (-1) onset of event line NAME.
            %   The onset is put EventJumpLead of the way into the window, the
            %   width kept. The step counts from the onset last jumped to while
            %   the view has not moved since (so a view held at either end of
            %   the recording still steps one onset at a time), else from the
            %   point EventJumpLead into the view. T is the onset shown, K its
            %   number and N the line's onsets; T and K are [] (the view left
            %   alone) when there is no such onset.
            arguments
                obj (1,1) EphysTraceViewer
                name (1,1) string
                direction (1,1) double {mustBeMember(direction, [-1 1])}
            end
            t = []; k = []; n = 0;
            i = find([obj.Events.name] == name, 1);
            if isempty(i); return; end
            on = obj.Events(i).on;
            n = numel(on);
            J = obj.EventJump;
            if ~isempty(J) && J.name == name && J.tStart == obj.TStart && J.width == obj.TWidth
                ref = J.t;
            else
                ref = obj.TStart + obj.EventJumpLead * obj.TWidth;
            end
            tol = 1e-6;   % s: well under a sample, above the rounding of TStart + lead
            if direction > 0
                k = find(on > ref + tol, 1);
            else
                k = find(on < ref - tol, 1, 'last');
            end
            if isempty(k); k = []; return; end
            t = on(k);
            % Where setView will put the view, kept before it draws (and
            % notifies), so ViewChangedFcn already sees the jump.
            obj.TStart = t - obj.EventJumpLead * obj.TWidth;
            obj.clampView();
            obj.EventJump = struct('name', name, 'index', k, 'count', n, 't', t, ...
                'tStart', obj.TStart, 'width', obj.TWidth);
            obj.setView(obj.TStart, obj.TWidth);
        end

        %% --- input -------------------------------------------------------------
        function handleScroll(obj, count, mods, t)
            %handleScroll  A wheel turn of COUNT notches with modifiers MODS at time T.
            mods = string(mods);
            if any(mods == "control" | mods == "command")
                obj.scaleVoltage(1.25 ^ (-count));
            elseif any(mods == "shift")
                obj.scrollLanes(sign(count) * max(1, round(obj.VisibleLanes / 8)) * abs(count));
            else
                obj.zoomTime(1.25 ^ count, t);
            end
        end

        function tf = handleKey(obj, key, mods)
            %handleKey  Act on KEY (a KeyData.Key) with modifiers MODS; TF = taken.
            mods = string(mods);
            tf = true;
            shift = any(mods == "shift");
            ctrl = any(mods == "control" | mods == "command");
            if ctrl && strlength(string(key)) == 1   % Ctrl+letter: the menus' (Ctrl+N, Ctrl+R)
                tf = false;
                return
            end
            switch string(key)
                case "rightarrow"
                    if shift; obj.zoomTime(1 / 1.5); elseif ctrl; obj.panTime(1); else; obj.panTime(0.25); end
                case "leftarrow"
                    if shift; obj.zoomTime(1.5); elseif ctrl; obj.panTime(-1); else; obj.panTime(-0.25); end
                case {"pagedown", "n"}
                    obj.panTime(1);
                case {"pageup", "p"}
                    obj.panTime(-1);
                case "uparrow"
                    if shift; obj.scrollLanes(-1); else; obj.scaleVoltage(1.25); end
                case "downarrow"
                    if shift; obj.scrollLanes(1); else; obj.scaleVoltage(1 / 1.25); end
                case {"equal", "add"}
                    obj.scaleVoltage(1.25);
                case {"hyphen", "subtract"}
                    obj.scaleVoltage(1 / 1.25);
                case "home"
                    obj.setView(0, obj.TWidth);
                case "end"
                    obj.setView(obj.TotalDuration - obj.TWidth, obj.TWidth);
                case "a"
                    obj.autoScale();
                case "r"
                    obj.resetView();
                otherwise
                    tf = false;
            end
        end

        function beginDrag(obj, point)
            %beginDrag  Start panning at POINT (figure pixels).
            pp = plotPixels(obj.Axes);
            obj.Drag = struct('p0', point(1:2), 't0', obj.TStart, 'lane0', obj.FirstLane, ...
                'secPerPix', obj.TWidth / max(pp(3), 1), 'lanesPerPix', obj.VisibleLanes / max(pp(4), 1), ...
                'moved', false);
        end

        function dragTo(obj, point)
            %dragTo  Pan so the content follows the pointer to POINT (figure pixels).
            D = obj.Drag;
            if isempty(D); return; end
            d = point(1:2) - D.p0;
            obj.Drag.moved = D.moved || any(abs(d) >= 2);
            lane = D.lane0 + round(d(2) * D.lanesPerPix);
            if lane ~= obj.FirstLane && obj.NumLanes > obj.VisibleLanes
                obj.FirstLane = min(max(1, lane), max(1, obj.NumLanes - obj.VisibleLanes + 1));
                obj.Drawn = [];
            end
            obj.setView(D.t0 - d(1) * D.secPerPix, obj.TWidth);
        end

        function k = laneAt(obj, y)
            %laneAt  The trace lane drawn at Y on the axes (an index into Channels), [] when none is.
            k = 1 - round(y);   % lane k is at -(k - 1)
            if k < max(1, obj.FirstLane) || k > min(numel(obj.Channels), obj.FirstLane + obj.VisibleLanes - 1)
                k = [];
            end
        end

        function x = shownSamples(obj, r0, n, col)
            %shownSamples  N samples of source column COL from row R0 (0-based), as the lanes draw them.
            %   At full rate, with the display reference and filter; not
            %   centered (RemoveOffset). From the samples kept for the plot
            %   when they hold the rows, else read.
            r0 = max(0, round(r0));
            z = min(obj.Source.NumSamples, r0 + round(n));
            C = obj.Cache;
            if ~isempty(C) && C.key == obj.dataKey() && ismember(col, C.set) && C.r0 <= r0 && C.r0 + size(C.X, 1) >= z
                x = double(C.X(r0 - C.r0 + 1 : z - C.r0, C.set == col));
                return
            end
            set = col;
            if obj.Reference ~= "none"; set = unique([obj.Channels, col]); end   % it is over the channels shown
            X = obj.readPieces(r0, z, set);
            x = double(X(:, set == col));
        end

        function k = shownKey(obj)
            %shownKey  Changes whenever shownSamples of the same rows would.
            k = string(obj.dataKey());
        end

        function moved = endDrag(obj)
            %endDrag  Finish a pan; MOVED is false for a click that did not move.
            moved = ~isempty(obj.Drag) && obj.Drag.moved;
            obj.Drag = [];
        end

        function tf = isOver(obj, fig, ax)
            %isOver  True when FIG's pointer is inside AX (default the trace axes).
            if nargin < 3; ax = obj.Axes; end
            tf = false;
            if isempty(ax) || ~isvalid(ax); return; end
            pp = getpixelposition(ax, true);
            cp = fig.CurrentPoint;
            tf = cp(1) >= pp(1) && cp(1) <= pp(1) + pp(3) && cp(2) >= pp(2) && cp(2) <= pp(2) + pp(4);
        end

        %% --- drawing -------------------------------------------------------------
        function requestRender(obj)
            %requestRender  Draw soon, merging requests that come faster than RenderDelay.
            if obj.RenderDelay <= 0
                obj.render();
                return
            end
            if isempty(obj.Timer) || ~isvalid(obj.Timer)
                obj.Timer = timer('ExecutionMode', 'singleShot', 'StartDelay', obj.RenderDelay, ...
                    'Name', 'EphysTraceViewer', 'ObjectVisibility', 'off', ...
                    'TimerFcn', @(~, ~) onTimer(obj));
            end
            if strcmp(obj.Timer.Running, 'off')
                start(obj.Timer);
            end
        end

        function render(obj)
            %render  Draw the view now (reading what is not in memory).
            %   A draw asked for while one is under way (by a callback run
            %   in its drawnow, such as the envelope's build ending) follows
            %   it.
            if obj.InRender
                obj.RenderAgain = true;
                return
            end
            obj.InRender = true;
            try
                obj.drawView();
            catch ME
                obj.InRender = false;
                rethrow(ME);
            end
            obj.InRender = false;
            if obj.RenderAgain && isvalid(obj)
                obj.RenderAgain = false;
                obj.requestRender();
            end
        end

        function w = maxWidth(obj)
            %maxWidth  The widest view (s).
            %   The whole recording once the source's envelope is built and
            %   the samples are drawn as stored (no display Filter, Reference
            %   "none"); else what one full-rate read allows (MaxReadSamples).
            w = obj.TotalDuration;
            src = obj.Source;
            if isempty(src) || obj.envelopeInUse()
                return
            end
            w = min(w, obj.MaxReadSamples / (src.NumChannels * src.Fs));
        end

        function s = envelopeNote(obj)
            %envelopeNote  What the status line says of the source's envelope ("" when nothing).
            %   While it is built, how far along; when the build failed, why.
            s = "";
            E = obj.Envelope;
            if isempty(E) || ~isvalid(E); return; end
            switch E.State
                case "building"
                    s = sprintf("building the envelope of %s for wider views: %d%%", ...
                        E.Source.Name, floor(100 * E.Progress));
                case "failed"
                    s = "the envelope of " + E.Source.Name + " could not be built: " + E.Message;
            end
        end

        function file = exportSVG(obj, file, opts)
            %exportSVG  Save the view shown as an SVG of vectors.
            %   V.exportSVG(FILE) writes exportFigure's picture of the view
            %   to FILE (".svg" added when missing) and returns FILE.
            %   Size= as exportFigure.
            arguments
                obj (1,1) EphysTraceViewer
                file (1,1) string
                opts.Size (1,2) double = [NaN NaN]
            end
            if ~endsWith(lower(file), ".svg"); file = file + ".svg"; end
            fig = obj.exportFigure(Size=opts.Size);
            closer = onCleanup(@() delete(fig));
            old = warning('off', 'MATLAB:print:ContentTypeImageSuggested');
            restoreWarning = onCleanup(@() warning(old));
            print(fig, char(file), '-dsvg', '-vector');
            clear restoreWarning closer
        end

        function fig = exportFigure(obj, opts)
            %exportFigure  The view shown, in an invisible figure of its own, for export.
            %   FIG = V.exportFigure() draws the window and lanes on screen
            %   into a new invisible figure (delete it when done): the
            %   traces, one line per lane (Tag "trace", DisplayName the
            %   lane's name; in heatmap mode the heatmap, as an image); the
            %   spikes on top of them, one line per unit or channel shown
            %   (Tag "<layer kind>:<ticks|waveforms>", DisplayName its label;
            %   its ticks or waveforms in its color, as drawn, with
            %   UnitFootprint on every lane of the footprint); the event
            %   lines over the traces and the TTL rows above them; the
            %   dotted lane breaks, the shanks' bars and labels, the scale
            %   bar, the lane names and the time axis. Every line is cut at the window's edges. The
            %   shaded periods (artifacts), a selection being made, the
            %   overview strip and the ticks' halo are left out. Size=
            %   [width height] in pixels (default the plot's on screen).
            arguments
                obj (1,1) EphysTraceViewer
                opts.Size (1,2) double = [NaN NaN]
            end
            if isempty(obj.LastDraw) || isempty(obj.Drawn)
                obj.render();
            end
            D = obj.LastDraw;
            ax = obj.Axes;
            sz = opts.Size;
            if any(~(sz > 0))
                pos = getpixelposition(ax);
                sz = max(pos(3:4), [200 150]);
            end
            fig = figure('Visible', 'off', 'Units', 'pixels', 'Position', [20 20 sz], ...
                'Color', [1 1 1], 'InvertHardcopy', 'off', 'PaperPositionMode', 'auto', ...
                'HandleVisibility', 'off', 'Name', 'EphysTraceViewer export');
            try
                ex = axes(fig, 'Units', 'normalized', 'OuterPosition', [0 0 1 1]);
                hold(ex, 'on');
                xl = ax.XLim;
                set(ex, 'XLim', xl, 'YLim', ax.YLim, 'XLimMode', 'manual', 'YLimMode', 'manual', ...
                    'YTick', ax.YTick, 'YTickLabel', ax.YTickLabel, 'TickDir', 'out', 'Box', 'on', ...
                    'TickLabelInterpreter', 'none', 'FontSize', ax.FontSize, 'Layer', 'top', ...
                    'Color', axesColor(ax), 'YDir', ax.YDir);
                xlabel(ex, ax.XLabel.String);
                tl = string(ax.Title.String);
                if any(tl ~= ""); title(ex, tl, 'Interpreter', 'none'); end

                % Traces: a path per lane, back to front as drawn.
                T = D.T;
                if ~isempty(T) && ~isempty(T.lanes)
                    if obj.Mode == "traces"
                        colors = repmat(obj.TraceColor, numel(obj.Channels), 1);
                        if ~isempty(obj.LaneColors); colors = obj.LaneColors; end
                        for j = 1:numel(T.lanes)
                            k = T.lanes(j);
                            [x, y] = clipToX(T.x, -(k - 1) + toLane(T.y(:, j), obj.Spacing, obj.ClipTraces), xl);
                            if isempty(x); continue; end
                            line(ex, x, y, 'Color', colors(k, :), 'LineWidth', 0.5, ...
                                'Tag', 'trace', 'DisplayName', D.lanes.label(k));
                        end
                    elseif isgraphics(obj.Image) && strcmp(obj.Image.Visible, 'on')
                        copyobj(obj.Image, ex);
                        colormap(ex, char(obj.Colormap));
                        ex.CLim = ax.CLim;
                    end
                end
                % Breaks and events as drawn, cut at the window.
                keep = [obj.BreakLine; obj.EventTraces(:); obj.StripLine; obj.EventMarks(:)];
                for h = keep(isgraphics(keep)).'
                    if ~strcmp(h.Visible, 'on'); continue; end
                    [x, y] = clipToX(h.XData, h.YData, xl);
                    if isempty(x); continue; end
                    c = copyobj(h, ex);
                    set(c, 'XData', x, 'YData', y);
                end
                % Spikes on top: a path per unit or channel.
                R0 = struct('nSpikes', 0, 'styles', strings(1, 0), 'notes', strings(1, 0));
                P = obj.spikeGeometry(T, D.lanes, D.vis, D.span, R0, "group");
                for p = P
                    [x, y] = clipToX(p.x, p.y, xl);
                    if isempty(x); continue; end
                    width = 1.2;
                    if p.kind == "ticks"; width = 2; end
                    line(ex, x, y, 'Color', obj.Palette(p.color, :), 'LineWidth', width, ...
                        'Tag', char(obj.Layers(p.layer).kind + ":" + p.kind), 'DisplayName', p.label);
                end
                % The shanks' bars and labels, the scale bar and its label.
                for h = obj.ShankMarks(isgraphics(obj.ShankMarks)).'
                    copyobj(h, ex);
                end
                for h = [obj.ScaleLine, obj.ScaleText]
                    if isgraphics(h) && strcmp(h.Visible, 'on'); copyobj(h, ex); end
                end
            catch ME
                delete(fig);
                rethrow(ME);
            end
        end
    end

    methods (Access = private)
        function drawView(obj)
            % render's draw.
            if ~isempty(obj.Timer) && isvalid(obj.Timer) && strcmp(obj.Timer.Running, 'on')
                stop(obj.Timer);
            end
            ax = obj.Axes;
            if ~isvalid(ax); return; end
            tic0 = tic;
            R = struct('bin', NaN, 'read', false, 'level', 0, 'seconds', 0, 'nSpikes', 0, ...
                'styles', strings(1, 0), 'notes', strings(1, 0), 'error', "");
            obj.syncEnvelope();
            obj.clampView();
            lanes = obj.laneTable();
            vis = obj.FirstLane : min(obj.NumLanes, obj.FirstLane + obj.VisibleLanes - 1);
            msg = "";
            T = [];                                    % the trace samples drawn
            span = [obj.TStart - 0.5 * obj.TWidth, obj.TStart + 1.5 * obj.TWidth];
            span = [max(0, span(1)), min(obj.TotalDuration, span(2))];
            try
                if ~isempty(obj.Source) && ~isempty(obj.Channels)
                    [T, R] = obj.traceSlice(span, vis, lanes, R);
                    if ~isempty(T); span = T.span; end   % empty: a source with no samples
                end
            catch ME
                R.error = string(ME.message);
                msg = "Could not read " + obj.Source.Name + ": " + R.error;
                T = [];
            end
            if isempty(obj.Source) && isempty(lanes.kind)
                msg = "Nothing to show: pick a signal or a spike layer.";
            end
            R.notes = [R.notes, obj.widthNote()];
            obj.drawTraces(T, lanes, vis);
            R = obj.drawSpikes(T, lanes, vis, span, R);
            obj.drawShading(span, lanes);
            obj.drawBreaks(span, lanes, vis);
            S = obj.stripRows(vis);
            obj.drawEvents(span, S);
            obj.Drawn = struct('span', span);
            obj.LastDraw = struct('T', T, 'lanes', lanes, 'vis', vis, 'span', span);
            obj.Message.String = msg;

            % Axes: the view, the lanes shown and the TTL rows above them, their names.
            ax.XLim = [obj.TStart, obj.TStart + obj.TWidth];
            ticks = zeros(1, 0);
            labels = strings(1, 0);
            if ~isempty(vis)
                every = max(1, ceil(numel(vis) / 48));
                shown = vis(end:-every:1);
                shown = shown(shown >= vis(1));
                ticks = -(shown - 1);
                labels = lanes.label(shown);
            end
            ax.YLim = [S.bottom, S.base + numel(S.idx) * S.h];
            ax.YTick = [ticks, fliplr(S.y)];
            ax.YTickLabel = [labels, fliplr([obj.Events(S.idx).name])];
            obj.placeScale();
            obj.drawShanks(vis);
            obj.updateOverview();
            R.seconds = toc(tic0);
            obj.LastRender = R;
            obj.notifyView();
        end
    end

    methods (Static)
        function L = emptyLayers()
            %emptyLayers  The struct every spike layer has (no layers).
            L = struct('name', {}, 'kind', {}, 'style', {}, 'placement', {}, 'labels', {}, ...
                'channels', {}, 'colorIndex', {}, 'order', {}, 'show', {}, 't', {}, 'g', {}, 'k', {}, ...
                'wf', {}, 'template', {}, 'wfTimeMs', {}, 'templateUV', {}, 'winMs', {}, 'wfPeak', {}, ...
                'footprint', {});
        end

        function E = emptyEvents()
            %emptyEvents  The struct every event line has (no lines).
            %   name, on / off [k x 1] (s, the traces' clock: the first on row
            %   and the first row after it), color, show.
            E = struct('name', {}, 'on', {}, 'off', {}, 'color', {}, 'show', {});
        end

        function E = eventLines(events, eventFs, opts)
            %eventLines  Event lines from a digital-input events struct.
            %   EVENTS has one field per line, [k x 2] [t_on t_off] seconds at
            %   t = row/EVENTFS (the first and last on rows, as the readers,
            %   digitalLinePolarity and the Signals step's extract give them).
            %   On the traces' clock, (row-1)/Fs, a line turns on at
            %   t_on - 1/EVENTFS and off at t_off (the first row after its
            %   last on row). EVENTFS NaN (unknown) leaves the times as they
            %   are. Each line takes a color of Palette.
            arguments
                events
                eventFs (1,1) double = NaN
                opts.Palette (:,3) double = EphysTraceViewer.eventPalette()
            end
            E = EphysTraceViewer.emptyEvents();
            if ~isstruct(events) || ~isscalar(events); return; end
            shift = 0;
            if eventFs > 0 && isfinite(eventFs); shift = 1 / eventFs; end
            names = string(fieldnames(events)).';
            nP = size(opts.Palette, 1);
            for k = 1:numel(names)
                iv = double(events.(names(k)));
                if isempty(iv); iv = zeros(0, 2); end
                iv = sortrows(reshape(iv, [], 2));
                E(end+1) = struct('name', names(k), 'on', iv(:, 1) - shift, 'off', iv(:, 2), ...
                    'color', opts.Palette(mod(k - 1, nP) + 1, :), 'show', true); %#ok<AGROW>
            end
        end

        function P = eventPalette()
            %eventPalette  Colors of the event lines, apart from the spikes' palette.
            P = [0.80 0.00 0.55
                 0.00 0.50 0.25
                 0.95 0.45 0.00
                 0.25 0.25 0.95
                 0.55 0.40 0.00
                 0.00 0.55 0.70
                 0.60 0.00 0.00
                 0.40 0.40 0.40];
        end

        function L = unitLayer(units, opts)
            %unitLayer  A spike layer of sorted units (the readSortedUnits / readPhyUnits struct).
            %   Order= gives the units' lane order (default by peak channel,
            %   then id). Each unit's lane label is its class and id
            %   ("su042"); its channel is its peak recording channel; its
            %   waveform is its template on the peak channel, and its
            %   wfPeak the template's largest absolute value. With every
            %   channel's template (units.templateFull, readSortedUnits
            %   FullTemplates=true), its footprint is the recording channels
            %   (units.channelMap) whose template is at least
            %   FootprintFraction of the peak channel's peak to peak, the
            %   peak channel first; without it, just the peak channel.
            arguments
                units (1,1) struct
                opts.Order (1,:) double = []
                opts.FootprintFraction (1,1) double {mustBeInRange(opts.FootprintFraction, 0, 1)} = 0.25
                opts.Name (1,1) string = "Sorted units"
                opts.Style (1,1) string = "ticks"
                opts.Placement (1,1) string = "channels"
                opts.Palette (:,3) double = EphysTraceViewer.defaultPalette()
            end
            nU = numel(units.unitId);
            times = reshape(units.times, [], 1);
            labels = strings(1, nU);
            for u = 1:nU
                labels(u) = string(regexp(char(units.label(u)), '^[a-z]+\d+', 'match', 'once'));
                if labels(u) == ""; labels(u) = string(units.label(u)); end
            end
            order = opts.Order;
            if isempty(order)
                [~, order] = sortrows([double(units.channel(:)), double(units.unitId(:))]);
                order = order(:).';
            end
            rank(order) = 1:numel(order);
            tmpl = cell(1, nU);
            tms = [];
            uv = false;
            if isfield(units, 'templateWaveform') && numel(units.templateWaveform) == nU
                tmpl = reshape(units.templateWaveform, 1, []);
                tms = double(units.templateTimeMs(:)).';
                uv = isfield(units, 'templateUnits') && string(units.templateUnits) == "uV";
            end
            win = [-0.5 1];
            if ~isempty(tms)
                win = [max(-1, tms(1)), min(1.5, tms(end))];
            end
            L = makeLayer(opts.Name, "units", times, labels, double(units.channel(:)).', ...
                mod(rank - 1, size(opts.Palette, 1)) + 1, order);
            L.template = tmpl;
            L.wfTimeMs = tms;
            L.templateUV = uv;
            L.winMs = win;
            for u = 1:nU
                if ~isempty(tmpl{u}); L.wfPeak(u) = max(abs(double(tmpl{u}(:)))); end
            end
            L.footprint = unitFootprints(units, opts.FootprintFraction);
            L.style = opts.Style;
            L.placement = opts.Placement;
        end

        function L = detectedLayer(detected, opts)
            %detectedLayer  A spike layer of detected spikes (the spikes file's DETECTED struct).
            %   One lane per channel, colored by channel; the waveforms are
            %   the stored snippets (detected.wf) when there are any, and a
            %   channel's wfPeak the median of its snippets' largest
            %   absolute values.
            arguments
                detected (1,1) struct
                opts.Name (1,1) string = "Detected spikes"
                opts.Style (1,1) string = "ticks"
                opts.Placement (1,1) string = "channels"
                opts.Palette (:,3) double = EphysTraceViewer.defaultPalette()
            end
            ts = reshape(detected.ts, [], 1);
            nC = numel(ts);
            ch = 1:nC;
            if isfield(detected, 'channels') && numel(detected.channels) == nC
                ch = double(detected.channels(:)).';
            end
            names = compose("ch%d", ch);
            if isfield(detected, 'channelNames') && numel(detected.channelNames) == nC
                names = reshape(string(detected.channelNames), 1, []);
            end
            L = makeLayer(opts.Name, "detected", ts, names, ch, ...
                mod(ch - 1, size(opts.Palette, 1)) + 1, 1:nC);
            win = [-0.5 1.5];
            tms = [];
            if isfield(detected, 'info') && isstruct(detected.info)
                if isfield(detected.info, 'windowMs') && numel(detected.info.windowMs) == 2
                    win = double(detected.info.windowMs(:)).';
                end
                if isfield(detected.info, 'waveformTimeMs')
                    tms = double(detected.info.waveformTimeMs(:)).';
                end
            end
            if isfield(detected, 'wf') && numel(detected.wf) == nC && any(~cellfun(@isempty, detected.wf))
                L.wf = reshape(detected.wf, 1, []);
                if isempty(tms) || numel(tms) ~= size(L.wf{find(~cellfun(@isempty, L.wf), 1)}, 2)
                    nW = size(L.wf{find(~cellfun(@isempty, L.wf), 1)}, 2);
                    tms = linspace(win(1), win(2), nW);
                end
                for c = 1:nC
                    w = L.wf{c};
                    if isempty(w); continue; end
                    L.wfPeak(c) = double(median(max(abs(w), [], 2), 'omitnan'));
                end
            end
            L.wfTimeMs = tms;
            L.winMs = win;
            L.style = opts.Style;
            L.placement = opts.Placement;
        end

        function P = defaultPalette()
            %defaultPalette  Twelve spike colors, distinct from the gray traces.
            P = [0.00 0.45 0.74
                 0.85 0.33 0.10
                 0.47 0.67 0.19
                 0.49 0.18 0.56
                 0.93 0.69 0.13
                 0.30 0.75 0.93
                 0.64 0.08 0.18
                 0.00 0.60 0.50
                 0.90 0.40 0.70
                 0.55 0.35 0.15
                 0.20 0.20 0.80
                 0.60 0.60 0.00];
        end

        function s = niceSpacing(v)
            %niceSpacing  V rounded up to 1, 2 or 5 times a power of ten.
            if ~(v > 0 && isfinite(v)); s = 100; return; end
            e = 10 ^ floor(log10(v));
            m = v / e;
            steps = [1 2 5 10];
            s = steps(find(steps >= m - 1e-9, 1)) * e;
        end

        function E = signedExtreme(mn, mx)
            %signedExtreme  Of each bin's minimum MN and maximum MX, the one farther from zero.
            %   What a heatmap of a min / max envelope colors a bin by, so a
            %   peak of either sign keeps its size and its sign (the
            %   viewer's heatmap, and the Artifacts plot's in the app).
            E = mx;
            useMin = abs(mn) > abs(mx);
            E(useMin) = mn(useMin);
        end

        function [x, y] = eventMarkXY(t, span, yRange, bin)
            %eventMarkXY  Event times drawn across the lanes: one line's XData and YData.
            %   The times T (s) inside SPAN ([t0 t1] s), each a vertical
            %   segment from YRANGE(1) to YRANGE(2), NaN between them; of the
            %   times in one bin BIN ([origin width] s: a pixel column) the
            %   first only. Empty when none. The viewer's EventOverlay, and
            %   the Artifacts plot's events in the app.
            t = reshape(t, [], 1);
            t = t(t >= span(1) & t <= span(2));
            [~, first] = unique(floor((t - bin(1)) / bin(2)), 'stable');
            t = t(first);
            n = numel(t);
            x = reshape([t, t, NaN(n, 1)].', [], 1);
            y = repmat([yRange(1); yRange(2); NaN], n, 1);
        end

        function [x, y] = ttlTraceXY(on, off, span, yRange)
            %ttlTraceXY  An event line as a TTL trace: its XData and YData.
            %   Low (YRANGE(1)) across SPAN ([t0 t1] s) and high (YRANGE(2))
            %   from each onset ON to its offset OFF (s, sorted, as
            %   eventLines gives them) that reaches into SPAN, cut at SPAN's
            %   ends. The viewer's EventStrip, and the Artifacts plot's
            %   events in the app.
            k0 = bsearch(off, span(1)) + 1;   % the periods that reach into SPAN
            k1 = bsearch(on, span(2));
            on = reshape(max(on(k0:k1), span(1)), [], 1);
            off = reshape(min(off(k0:k1), span(2)), [], 1);
            n = numel(on);
            lo = yRange(1);
            hi = yRange(2);
            x = [span(1); reshape([on, on, off, off].', [], 1); span(2)];
            y = [lo; repmat([lo; hi; hi; lo], n, 1); lo];
        end

        function h = drawShankLabels(ax, shank, y, height, colors, xl)
            %drawShankLabels  Bars at the left edge that say which lanes are on which shank.
            %   H = EphysTraceViewer.drawShankLabels(AX, SHANK, Y, HEIGHT,
            %   COLORS, XL) draws, inside the left edge XL(1) of the time
            %   limits XL, a bar beside every run of neighboring lanes on one
            %   shank, and one label per shank, "Shank N", at the middle of
            %   its longest run (the first of equal ones). SHANK: each lane's
            %   shank number, top lane first (NaN: on none, no bar); Y: the
            %   lanes' centers; HEIGHT: a lane's height (the bars stop short of
            %   its edges, so neighboring shanks' bars do not touch); COLORS: a
            %   row per lane. H: the bars (rectangles, Tag "shankBar") and
            %   labels (text, Tag "shankLabel"), for placeShankLabels after a
            %   pan. The Artifacts plot draws its shanks with it too.
            h = gobjects(0, 1);
            if isempty(shank); return; end
            shank = reshape(shank, 1, []);
            first = find([true, diff(shank) ~= 0]);      % NaN differs from NaN: runs of one, left out
            last = [first(2:end) - 1, numel(shank)];
            on = ~isnan(shank(first));
            first = first(on);
            last = last(on);
            if isempty(first); return; end               % no lane on a shank (no probe)
            off = {'HitTest', 'off', 'PickableParts', 'none'};
            for i = 1:numel(first)
                h(end+1, 1) = rectangle(ax, 'Position', [xl(1), y(last(i)) - 0.42 * height, ...
                    diff(xl), y(first(i)) - y(last(i)) + 0.84 * height], ...
                    'FaceColor', colors(first(i), :), 'EdgeColor', 'none', 'Tag', 'shankBar', off{:}); %#ok<AGROW>
            end
            for s = unique(shank(first))
                runs = find(shank(first) == s);
                [~, k] = max(last(runs) - first(runs));
                i = runs(k);
                h(end+1, 1) = text(ax, xl(1), (y(first(i)) + y(last(i))) / 2, "Shank " + s, ...
                    'Color', colors(first(i), :), 'BackgroundColor', [1 1 1], 'Margin', 1, ...
                    'FontSize', 11, 'FontWeight', 'bold', 'Interpreter', 'none', 'Clipping', 'on', ...
                    'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', 'Tag', 'shankLabel', off{:}); %#ok<AGROW>
            end
            EphysTraceViewer.placeShankLabels(h, xl);
        end

        function placeShankLabels(h, xl)
            %placeShankLabels  Move drawShankLabels' bars and labels H to the left edge of time limits XL.
            for g = reshape(h(isgraphics(h)), 1, [])
                p = g.Position;
                if strcmp(g.Type, 'rectangle')
                    p([1 3]) = [xl(1), 0.006 * diff(xl)];
                else
                    p(1) = xl(1) + 0.011 * diff(xl);
                end
                g.Position = p;
            end
        end

        function h = eventRowHeight(n, rowPixels, plotHeight, laneRange)
            %eventRowHeight  The height of a TTL row above the lanes, in axes units.
            %   N rows ROWPIXELS tall, together at most 40% of a plot
            %   PLOTHEIGHT pixels tall (taken as 50 at least) whose lanes
            %   span LANERANGE axes units. 0 for no rows. The viewer's
            %   EventStrip, and the Artifacts plot's events in the app.
            h = 0;
            if n < 1; return; end
            P = max(plotHeight, 50);
            stripPx = min(n * rowPixels, 0.4 * P);
            h = stripPx / n * laneRange / (P - stripPx);
        end
    end

    methods (Access = private)
        function clampView(obj)
            % Keep the view inside the recording and its width inside the limits.
            obj.TWidth = clampWidth(obj, obj.TWidth);
            dur = obj.TotalDuration;
            obj.TStart = min(max(0, obj.TStart), max(0, dur - obj.TWidth));
            obj.VisibleLanes = max(1, obj.VisibleLanes);
            obj.FirstLane = min(max(1, obj.FirstLane), max(1, obj.NumLanes - obj.VisibleLanes + 1));
        end

        function notifyView(obj)
            if ~isempty(obj.ViewChangedFcn)
                obj.ViewChangedFcn(obj);
            end
        end

        function busy(obj, msg)
            if ~isempty(obj.BusyFcn)
                obj.BusyFcn(msg);
            end
        end

        %% lanes
        function L = laneTable(obj)
            % Every lane: kind (1 trace, 2 raster), column or layer + group, label.
            nC = numel(obj.Channels);
            R = rasterLanes(obj);
            L = struct();
            L.kind = [ones(1, nC), 2 * ones(1, numel(R))];
            L.col = [obj.Channels, zeros(1, numel(R))];
            L.layer = [zeros(1, nC), [R.layer]];
            L.group = [zeros(1, nC), [R.group]];
            names = strings(1, 0);
            if nC > 0
                names = obj.Source.ChannelNames(obj.Channels);
            end
            L.label = [names, string({R.label})];
            % The recording channel of each trace lane, for spikes.
            L.traceChannel = double.empty(1, 0);
            if nC > 0
                L.traceChannel = obj.Source.RecordingChannels(obj.Channels);
            end
            % Raster lane of each layer's group.
            L.rasterLane = cell(1, numel(obj.Layers));
            for i = 1:numel(obj.Layers)
                L.rasterLane{i} = zeros(1, numel(obj.Layers(i).labels));
            end
            for j = 1:numel(R)
                L.rasterLane{R(j).layer}(R(j).group) = nC + j;
            end
        end

        function y = laneExtent(obj)
            % [bottom top] of every lane, for shading that covers them all.
            y = [-(max(obj.NumLanes, 1) - 1) - 0.5, 0.5];
        end

        %% traces
        function [T, R] = traceSlice(obj, span, vis, lanes, R)
            % The samples of the visible trace lanes over SPAN, reduced to
            % about one min / max pair per pixel column.
            src = obj.Source;
            fs = src.Fs;
            pp = plotPixels(obj.Axes);
            px = max(200, pp(3));
            wide = obj.TWidth * fs * src.NumChannels > obj.MaxReadSamples * (1 + 1e-9);
            if wide && ~obj.envelopeInUse()
                obj.clampView();                % the envelope went out of date since the view was set
                wide = false;
            end
            b = max(1, floor(obj.TWidth * fs / px));
            if wide
                env = obj.fromEnvelope(b);      % wider than one full-rate read
                R.notes(end+1) = sprintf("drawn from the envelope (min / max of every %.3g ms)", 1e3 * env.b / fs);
            else
                env = obj.ensureEnvelope(b);
            end
            b = env.b;   % a reused envelope may be finer than asked
            R.bin = b;
            R.read = env.didRead;
            R.level = env.level;
            if isempty(env.mn)
                T = [];
                return
            end
            % Bins of the envelope inside SPAN.
            k0 = max(1, floor((span(1) * fs - env.r0) / b) + 1);
            k1 = min(size(env.mn, 1), ceil((span(2) * fs - env.r0) / b) + 1);
            if k1 < k0
                k1 = k0;
            end
            k0 = min(k0, size(env.mn, 1));
            tb = (env.r0 + ((k0:k1).' - 1) * b) / fs;
            traceVis = vis(lanes.kind(vis) == 1);
            [~, cols] = ismember(lanes.col(traceVis), env.set);
            mn = env.mn(k0:k1, cols) - env.offset(cols);
            mx = env.mx(k0:k1, cols) - env.offset(cols);
            T = struct('b', b, 'fs', fs, 'r0', env.r0 + (k0 - 1) * b, 'lanes', traceVis, ...
                'mn', mn, 'mx', mx, 'span', [tb(1), tb(end) + b / fs]);
            if obj.AutoPending
                obj.Spacing = obj.autoSpacing(env, cols);
                obj.AutoPending = false;
            end
            if b == 1
                T.x = tb;
                T.y = mn;
            else
                T.x = reshape([tb.'; tb.'], [], 1);
                T.y = reshape(permute(cat(3, mn, mx), [3 1 2]), 2 * size(mn, 1), []);
            end
        end

        function env = ensureEnvelope(obj, b)
            % The reduced samples covering the view plus its margin, at bin
            % size B: reused when they cover the view at about this
            % resolution, else reduced again from memory or the disk.
            src = obj.Source;
            fs = src.Fs;
            key = obj.dataKey();
            set = unique(obj.Channels);
            view = [floor(obj.TStart * fs), ceil((obj.TStart + obj.TWidth) * fs)];
            E = obj.Env;
            if ~isempty(E) && E.key == key && all(ismember(set, E.set)) && E.b <= b && E.b * 2 > b ...
                    && E.r0 <= view(1) && E.r0 + size(E.mn, 1) * E.b >= min(view(2), src.NumSamples)
                env = E;
                env.didRead = false;
                return
            end
            % One window of margin each side, less when that would read too much.
            rate = src.NumChannels;
            w = obj.TWidth * fs;
            m = min(1, max(0, (obj.MaxReadSamples / (rate * max(w, 1)) - 1) / 2));
            a = max(0, floor(view(1) - m * w));
            z = min(src.NumSamples, ceil(view(2) + m * w));
            a = floor(a / b) * b;
            [mn, mx, didRead] = obj.reduceRows(a, z, b, set, key);
            env = struct('key', key, 'b', b, 'r0', a, 'mn', mn, 'mx', mx, 'set', set, ...
                'offset', zeros(1, numel(set), 'single'), 'didRead', didRead, 'level', 0);
            env.offset = obj.laneOffsets(env, view);
            obj.Env = env;
        end

        function env = fromEnvelope(obj, b)
            % As ensureEnvelope, from the source's envelope (Envelope): the
            % view and a window each side from its coarsest level whose
            % blocks are no longer than B samples, M of its blocks per bin
            % so a bin is about B samples. Nothing is read at full rate.
            src = obj.Source;
            fs = src.Fs;
            P = obj.Envelope;
            key = obj.dataKey() + "|envelope";
            chans = unique(obj.Channels);
            view = [floor(obj.TStart * fs), ceil((obj.TStart + obj.TWidth) * fs)];
            E = obj.Env;
            if ~isempty(E) && E.key == key && all(ismember(chans, E.set)) && E.b <= b && E.b * 2 > b ...
                    && E.r0 <= view(1) && E.r0 + size(E.mn, 1) * E.b >= min(view(2), src.NumSamples)
                env = E;
                return
            end
            L = P.levelFor(b);
            B = P.Blocks(L);
            m = max(1, floor(b / B));
            w = obj.TWidth * fs;
            a = max(0, floor((view(1) - w) / (m * B)) * m * B);
            z = min(src.NumSamples, ceil(view(2) + w));
            [mn, mx] = P.read(L, a / B, ceil((z - a) / B), chans);
            if m > 1
                mn = EphysTraceSource.binMinMax(mn, m);
                [~, mx] = EphysTraceSource.binMinMax(mx, m);
            end
            env = struct('key', key, 'b', m * B, 'r0', a, 'mn', mn, 'mx', mx, 'set', chans, ...
                'offset', zeros(1, numel(chans), 'single'), 'didRead', false, 'level', L);
            env.offset = obj.laneOffsets(env, view);
            obj.Env = env;
        end

        function off = laneOffsets(obj, env, view)
            % Each lane's median over the rows VIEW of ENV (RemoveOffset), else 0.
            off = zeros(1, numel(env.set), 'single');
            if ~obj.RemoveOffset || isempty(env.mn); return; end
            k0 = max(1, floor((view(1) - env.r0) / env.b) + 1);
            k1 = min(size(env.mn, 1), max(k0, ceil((view(2) - env.r0) / env.b)));
            mid = (env.mn(k0:k1, :) + env.mx(k0:k1, :)) / 2;
            off = median(mid, 1, 'omitnan');
            off(~isfinite(off)) = 0;
        end

        function [mn, mx, didRead] = reduceRows(obj, a, z, b, set, key)
            % Rows [A, Z) of the channels SET, processed, as min / max per B rows.
            didRead = false;
            C = obj.Cache;
            if ~isempty(C) && C.key == key && all(ismember(set, C.set)) ...
                    && C.r0 <= a && C.r0 + size(C.X, 1) >= z
                [~, cols] = ismember(set, C.set);
                [mn, mx] = EphysTraceSource.binMinMax(C.X(a - C.r0 + 1 : z - C.r0, cols), b);
                return
            end
            src = obj.Source;
            didRead = true;
            total = (z - a) * src.NumChannels;
            if total > obj.PieceSamples * 4
                obj.busy(sprintf("Reading %.3g s of %s...", (z - a) / src.Fs, src.Name));
                cleaner = onCleanup(@() obj.busy(""));
            end
            if total <= obj.CacheSamples
                X = obj.readProcessed(a, z, set);
                obj.Cache = struct('key', key, 'r0', a, 'X', X, 'set', set);
                [mn, mx] = EphysTraceSource.binMinMax(X, b);
                return
            end
            % Too long to keep: read in pieces of whole bins and reduce each
            % (as stored, when nothing is done to the samples).
            plain = plainDisplay(obj);
            P = max(b, floor(obj.PieceSamples / src.NumChannels / b) * b);
            nb = ceil((z - a) / b);
            mn = zeros(nb, numel(set), 'single');
            mx = mn;
            k = 0;
            for p = a:P:z - 1
                if plain
                    [pmn, pmx] = src.readMinMax(p, min(p + P, z) - p, b, set);
                else
                    X = obj.readProcessed(p, min(p + P, z), set);
                    [pmn, pmx] = EphysTraceSource.binMinMax(X, b);
                end
                mn(k + (1:size(pmn, 1)), :) = pmn;
                mx(k + (1:size(pmx, 1)), :) = pmx;
                k = k + size(pmn, 1);
            end
            mn = mn(1:k, :);
            mx = mx(1:k, :);
        end

        function X = readPieces(obj, a, z, set)
            % readProcessed in pieces of PieceSamples, so a long stretch never holds every channel at once.
            P = max(1, floor(obj.PieceSamples / obj.Source.NumChannels));
            X = zeros(max(0, z - a), numel(set), 'single');
            for p = a:P:z - 1
                q = min(p + P, z);
                X(p - a + 1 : q - a, :) = obj.readProcessed(p, q, set);
            end
        end

        function X = readProcessed(obj, a, z, set)
            % Rows [A, Z) of the channels SET, display-referenced and filtered.
            src = obj.Source;
            pad = obj.filterPad();
            a0 = max(0, a - pad);
            z0 = min(src.NumSamples, z + pad);
            X = src.read(a0, z0 - a0);
            if ~isequal(set, 1:src.NumChannels)
                X = X(:, set);
            end
            if obj.Reference ~= "none" && size(X, 2) > 1
                if obj.Reference == "car"
                    X = X - mean(X, 2);
                else
                    X = X - median(X, 2);
                end
            end
            f = obj.Filter;
            if isstruct(f) && isfield(f, 'type') && f.type ~= "" && size(X, 1) > 12 * f.order
                X = EphysDataset().filterContinuous(X, Type=f.type, Cutoff=f.cutoff, ...
                    Order=f.order, Fs=src.Fs);
            end
            X = X(a - a0 + 1 : min(size(X, 1), z - a0), :);
        end

        function pad = filterPad(obj)
            % Samples read beyond each end so the display filter settles.
            pad = 0;
            f = obj.Filter;
            if ~isstruct(f) || ~isfield(f, 'type') || f.type == "" || isempty(obj.Source); return; end
            lo = min(f.cutoff);
            pad = round(obj.Source.Fs * min(1, max(0.01, 3 / lo)));
        end

        function k = dataKey(obj)
            % Changes whenever the processed samples would.
            f = obj.Filter;
            fk = "";
            if isstruct(f) && isfield(f, 'type') && f.type ~= ""
                fk = f.type + mat2str(f.cutoff) + "o" + f.order;
            end
            k = obj.Source.key() + "|" + fk + "|" + obj.Reference + "|" + obj.RemoveOffset;
            if obj.Reference ~= "none"
                k = k + "|" + strjoin(string(unique(obj.Channels)), ",");
            end
        end

        function s = autoSpacing(obj, env, cols)
            % Twice the 99th percentile of |signal| in view, across the lanes, rounded up.
            fs = obj.Source.Fs;
            k0 = max(1, floor((obj.TStart * fs - env.r0) / env.b) + 1);
            k1 = min(size(env.mn, 1), max(k0, ceil(((obj.TStart + obj.TWidth) * fs - env.r0) / env.b)));
            if isempty(cols); cols = 1:numel(env.set); end
            V = [env.mn(k0:k1, cols); env.mx(k0:k1, cols)] - env.offset(cols);
            a = zeros(1, size(V, 2));
            for j = 1:size(V, 2)
                v = sort(abs(V(:, j)));
                v = v(isfinite(v));
                if isempty(v); continue; end
                a(j) = v(max(1, ceil(0.99 * numel(v))));
            end
            a = median(a(a > 0));
            if isempty(a) || ~(a > 0)
                s = obj.Spacing;
            else
                s = EphysTraceViewer.niceSpacing(2 * a);
            end
        end

        function drawTraces(obj, T, lanes, vis) %#ok<INUSD>
            % The visible trace lanes: one line per lane color, or the heatmap.
            ax = obj.Axes;
            nUsed = 0;
            if ~isempty(T) && ~isempty(T.lanes) && obj.Mode == "traces"
                colors = repmat(obj.TraceColor, numel(obj.Channels), 1);
                if ~isempty(obj.LaneColors); colors = obj.LaneColors; end
                laneColor = colors(T.lanes, :);
                [uc, ~, ci] = unique(laneColor, 'rows', 'stable');
                center = -(T.lanes - 1);
                Y = center + toLane(T.y, obj.Spacing, obj.ClipTraces);
                nP = numel(T.x);
                for c = 1:size(uc, 1)
                    j = find(ci == c);
                    XX = repmat([T.x; NaN], numel(j), 1);
                    YY = [Y(:, j); NaN(1, numel(j))];
                    h = obj.poolLine("TraceLines", c);
                    set(h, 'XData', XX, 'YData', YY(:), 'Color', uc(c, :), 'Visible', 'on');
                end
                nUsed = size(uc, 1);
                if nP == 0; nUsed = 0; end
            end
            for c = nUsed + 1:numel(obj.TraceLines)
                set(obj.TraceLines(c), 'XData', [], 'YData', [], 'Visible', 'off');
            end
            % Heatmap: each bin's extreme per lane.
            if ~isempty(T) && ~isempty(T.lanes) && obj.Mode == "heatmap"
                ext = EphysTraceViewer.signedExtreme(T.mn, T.mx);
                tb = T.x(1:(1 + (T.b > 1)):end);
                set(obj.Image, 'CData', ext.', 'XData', [tb(1), tb(end)], ...
                    'YData', [-(T.lanes(1) - 1), -(T.lanes(end) - 1)], 'Visible', 'on');
                colormap(ax, char(obj.Colormap));
                ax.CLim = [-1 1] * obj.Spacing;
            else
                obj.Image.Visible = 'off';
            end
        end

        function h = poolLine(obj, pool, i)
            % Line I of POOL ("TraceLines" | "SpikeLines" | "TickLines" |
            % "EventMarks" | "EventTraces"), made when it is new; its Tag
            % is the pool's name.
            H = obj.(pool);
            if i <= numel(H) && isgraphics(H(i))   % a gap left by a later line is a placeholder
                h = H(i);
                return
            end
            switch pool
                case "TraceLines", width = 0.5;
                case "SpikeLines", width = 1.2;
                case "TickLines",  width = 2;
                otherwise,         width = 1;     % the events
            end
            h = line(obj.Axes, NaN, NaN, 'LineWidth', width, 'Tag', char(pool), ...
                'HitTest', 'off', 'PickableParts', 'none');
            H(i, 1) = h;
            obj.(pool) = H;
            obj.restack();
        end

        function restack(obj)
            % Front to back: text, scale, shank labels, selection, spike waveforms, ticks
            % and their halo, event markers, traces, TTL traces, breaks,
            % shading, heatmap.
            ax = obj.Axes;
            front = [obj.Message; obj.ScaleText; obj.ScaleLine; flipud(obj.ShankMarks(:)); obj.SelectPatch; obj.SpikeLines(:); ...
                obj.TickLines(:); obj.TickHalo; obj.EventMarks(:); obj.TraceLines(:); obj.EventTraces(:); ...
                obj.StripLine; obj.BreakLine; obj.ShadePatches(:); obj.Image];
            front = front(isgraphics(front));
            kids = ax.Children;
            others = kids(~ismember(kids, front));
            ax.Children = [front; others];
        end

        %% spikes
        function R = drawSpikes(obj, T, lanes, vis, span, R)
            % Ticks and waveforms of every layer: per palette color one
            % line of waveforms and one of ticks, the ticks over a halo.
            [P, R] = obj.spikeGeometry(T, lanes, vis, span, R, "color");
            nPal = size(obj.Palette, 1);
            X = cell(nPal, 1);        % waveforms
            Y = cell(nPal, 1);
            TX = cell(nPal, 1);       % ticks
            TY = cell(nPal, 1);
            for p = P
                c = p.color;
                if p.kind == "ticks"
                    TX{c} = [TX{c}; p.x];
                    TY{c} = [TY{c}; p.y];
                else
                    X{c} = [X{c}; p.x];
                    Y{c} = [Y{c}; p.y];
                end
            end
            obj.fillPool("SpikeLines", X, Y);
            obj.fillPool("TickLines", TX, TY);
            tx = vertcat(TX{:});
            if isempty(tx)
                set(obj.TickHalo, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
            else
                set(obj.TickHalo, 'XData', tx, 'YData', vertcat(TY{:}), ...
                    'Color', axesColor(obj.Axes), 'Visible', 'on');
            end
        end

        function [P, R] = spikeGeometry(obj, T, lanes, vis, span, R, by)
            % The spikes of every layer drawn over SPAN, as pieces: BY
            % "color" one per layer, palette color and kind; BY "group" one
            % per layer, unit / channel and kind. Each piece has its layer,
            % group (0 by color), label ("" by color), palette color, kind
            % ("ticks" | "waveforms") and vertices x, y (NaN after each
            % spike). R gains the spike count, styles and notes.
            P = struct('layer', {}, 'group', {}, 'label', {}, 'color', {}, 'kind', {}, 'x', {}, 'y', {});
            visSet = false(1, max(numel(lanes.kind), 1));
            visSet(vis) = true;
            pp = plotPixels(obj.Axes);
            px = max(200, pp(3));
            haveTrace = ~isempty(T) && ~isempty(T.lanes) && obj.Mode == "traces";
            for i = 1:numel(obj.Layers)
                L = obj.Layers(i);
                if L.style == "off" || isempty(L.t); continue; end
                i0 = bsearch(L.t, span(1)) + 1;
                i1 = bsearch(L.t, span(2));
                idx = (i0:i1).';
                g = double(L.g(idx));
                raster = L.placement == "raster" || isempty(obj.Source);
                if raster
                    lane = lanes.rasterLane{i}(g);
                    lane = lane(:);
                else
                    % The first trace lane of each group's channel (0 = not shown).
                    [~, laneOfGroup] = ismember(L.channels, lanes.traceChannel);
                    lane = reshape(laneOfGroup(g), [], 1);
                end
                all0 = struct('idx', idx, 'g', g, 'lane', lane);   % before the lanes shown
                keep = lane > 0 & reshape(L.show(g), [], 1);
                keep(keep) = visSet(lane(keep));
                idx = idx(keep); g = g(keep); lane = lane(keep);
                R.nSpikes = R.nSpikes + numel(idx);
                style = L.style;
                if style == "waveforms"
                    if numel(idx) > obj.MaxWaveforms
                        style = "ticks";
                        R.notes(end+1) = sprintf("%s: %d spikes in view, ticks shown (zoom in for waveforms)", ...
                            L.name, numel(idx));
                    elseif ~raster && ~(haveTrace && T.fs >= 1e4)
                        if haveTrace
                            R.notes(end+1) = L.name + ": waveforms need a spike-band trace (10 kHz or more), ticks shown";
                        end
                        style = "ticks";
                    elseif raster && all(cellfun(@isempty, [L.wf, L.template]))
                        style = "ticks";
                    end
                end
                R.styles(end+1) = style;
                if style == "waveforms" && ~raster && obj.UnitFootprint && L.kind == "units"
                    % Every trace lane of each unit's footprint shown.
                    [idx, g, lane] = footprintLanes(L, all0, lanes);
                    keep = lane > 0 & reshape(L.show(g), [], 1);
                    keep(keep) = visSet(lane(keep));
                    idx = idx(keep); g = g(keep); lane = lane(keep);
                end
                t = L.t(idx);
                ci = L.colorIndex(g);
                ci = ci(:);
                if by == "group"
                    key = g(:);
                else
                    key = ci;
                end
                center = -(lane - 1);
                if style == "ticks"
                    % One tick per lane, pixel column and piece.
                    col = floor((t - obj.TStart) / obj.TWidth * px);
                    [~, first] = unique([lane, col, key], 'rows', 'stable');
                    t = t(first); center = center(first); key = key(first); ci = ci(first);
                    if raster
                        y0 = center - 0.4; y1 = center + 0.4;
                    elseif L.kind == "detected"
                        y0 = center - 0.45; y1 = center - 0.15;   % below: apart from units' ticks
                    else
                        y0 = center + 0.15; y1 = center + 0.45;
                    end
                    xs = [t, t, NaN(numel(t), 1)].';
                    ys = [y0, y1, NaN(numel(t), 1)].';
                elseif ~raster
                    % Recolor the trace over each spike's window.
                    [xs, ys] = traceSegments(T, t, lane, L.winMs, obj.Spacing, obj.ClipTraces);
                else
                    % The stored waveform on the spike's own lane, microvolts
                    % on the own lanes' scale (RasterSpacing).
                    rs = obj.rasterSpacing();
                    [xs, ys] = storedWaveforms(L, idx, t, center, rs);
                    if microvoltWaveforms(L)
                        R.notes(end+1) = sprintf("%s: waveforms on their own lanes, %s between lanes", ...
                            L.name, spacingText(rs, "uV"));
                    end
                end
                kind = "waveforms";
                if style == "ticks"; kind = "ticks"; end
                for c = unique(key).'
                    s = key == c;
                    j = find(s, 1);
                    grp = 0; lbl = "";
                    if by == "group"; grp = c; lbl = L.labels(c); end
                    P(end+1) = struct('layer', i, 'group', grp, 'label', lbl, 'color', ci(j), ...
                        'kind', kind, 'x', reshape(xs(:, s), [], 1), 'y', reshape(ys(:, s), [], 1)); %#ok<AGROW>
                end
            end
        end

        function fillPool(obj, pool, X, Y)
            % The non-empty X{c}, Y{c} as lines of POOL in palette color c;
            % the pool's other lines hidden.
            n = 0;
            for c = 1:numel(X)
                if isempty(X{c}); continue; end
                n = n + 1;
                set(obj.poolLine(pool, n), 'XData', X{c}, 'YData', Y{c}, ...
                    'Color', obj.Palette(c, :), 'Visible', 'on');
            end
            for k = n + 1:numel(obj.(pool))
                obj.hidePooled(pool, k);
            end
        end

        function s = rasterSpacing(obj)
            % Microvolts between own lanes for the stored waveforms: picked
            % once (until setLayers, autoScale or resetView) as twice the
            % median of the microvolt layers' unit / channel peaks (wfPeak),
            % rounded up, so the median peak reaches 0.2 to 0.5 of the way to
            % the next lane; Spacing when there are none.
            if ~(obj.RasterSpacing > 0)
                p = zeros(1, 0);
                for i = 1:numel(obj.Layers)
                    if microvoltWaveforms(obj.Layers(i))
                        p = [p, obj.Layers(i).wfPeak]; %#ok<AGROW>
                    end
                end
                p = p(isfinite(p) & p > 0);
                if isempty(p)
                    s = obj.Spacing;
                    return
                end
                obj.RasterSpacing = EphysTraceViewer.niceSpacing(2 * median(p));
            end
            s = obj.RasterSpacing;
        end

        %% events
        function S = stripRows(obj, vis)
            % The lanes' bottom and top edges (bottom, base) and the TTL rows
            % above them: the event lines drawn there (idx), their centers
            % (y, top row first) and the row height (h, axes units, so a row
            % is EventRowPixels tall; the rows at most 40% of the plot).
            if isempty(vis)
                S = struct('bottom', -0.5, 'base', 0.5);
            else
                S = struct('bottom', -(vis(end) - 1) - 0.5, 'base', -(vis(1) - 1) + 0.5);
            end
            S.idx = zeros(1, 0);
            if obj.EventStrip && ~isempty(obj.Events)
                S.idx = find([obj.Events.show]);
            end
            n = numel(S.idx);
            S.h = 0;
            if n > 0
                pp = plotPixels(obj.Axes);
                S.h = EphysTraceViewer.eventRowHeight(n, obj.EventRowPixels, pp(4), S.base - S.bottom);
            end
            S.y = S.base + (n - (1:n) + 0.5) * S.h;
            obj.StripBase = S.base;
        end

        function drawEvents(obj, span, S)
            % Each event line shown: its onsets (solid) and offsets (dotted)
            % across the lanes, one per pixel column (EventOverlay), and its
            % TTL trace in its row above them (EventStrip, rows S).
            E = obj.Events;
            pp = plotPixels(obj.Axes);
            px = max(200, pp(3));
            row = zeros(1, numel(E));
            row(S.idx) = 1:numel(S.idx);
            styles = ["-" ":"];
            bin = [obj.TStart, obj.TWidth / px];   % a pixel column of the view
            for i = 1:numel(E)
                ev = E(i);
                t = {ev.on, ev.off};
                for m = 1:2
                    x = zeros(0, 1);
                    if obj.EventOverlay && ev.show
                        [x, y] = EphysTraceViewer.eventMarkXY(t{m}, span, [S.bottom, S.base], bin);
                    end
                    k = 2 * (i - 1) + m;
                    if isempty(x)
                        obj.hidePooled("EventMarks", k);
                        continue
                    end
                    set(obj.poolLine("EventMarks", k), 'XData', x, 'YData', y, 'Color', ev.color, ...
                        'LineStyle', styles(m), 'Visible', 'on');
                end
                if row(i) == 0
                    obj.hidePooled("EventTraces", i);
                    continue
                end
                [x, y] = EphysTraceViewer.ttlTraceXY(ev.on, ev.off, span, S.y(row(i)) + [-0.3 0.3] * S.h);
                set(obj.poolLine("EventTraces", i), 'XData', x, 'YData', y, 'Color', ev.color, 'Visible', 'on');
            end
            for k = 2 * numel(E) + 1:numel(obj.EventMarks)
                obj.hidePooled("EventMarks", k);
            end
            for k = numel(E) + 1:numel(obj.EventTraces)
                obj.hidePooled("EventTraces", k);
            end
            if isempty(S.idx)
                set(obj.StripLine, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
            else
                set(obj.StripLine, 'XData', span, 'YData', [S.base S.base], 'Visible', 'on');
            end
        end

        function hidePooled(obj, pool, i)
            % Empty and hide line I of POOL, when it was ever made.
            H = obj.(pool);
            if i <= numel(H) && isgraphics(H(i))
                set(H(i), 'XData', [], 'YData', [], 'Visible', 'off');
            end
        end

        %% shading, breaks, scale, overview
        function drawShading(obj, span, lanes) %#ok<INUSD>
            S = obj.Shading;
            y = laneExtent(obj);
            for i = 1:numel(S)
                if i > numel(obj.ShadePatches) || ~isvalid(obj.ShadePatches(i))
                    obj.ShadePatches(i, 1) = patch(obj.Axes, 'XData', NaN, 'YData', NaN, ...
                        'EdgeColor', 'none', 'HitTest', 'off', 'PickableParts', 'none');
                    obj.restack();
                end
                iv = S(i).intervals;
                if ~isempty(iv)
                    iv = iv(iv(:, 2) >= span(1) & iv(:, 1) <= span(2), :);
                end
                h = obj.ShadePatches(i);
                if isempty(iv)
                    set(h, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
                    continue
                end
                n = size(iv, 1);
                set(h, 'XData', [iv(:, 1) iv(:, 2) iv(:, 2) iv(:, 1)].', ...
                    'YData', repmat([y(1); y(1); y(2); y(2)], 1, n), ...
                    'FaceColor', S(i).color, 'FaceAlpha', S(i).alpha, 'Visible', 'on');
            end
            for i = numel(S) + 1:numel(obj.ShadePatches)
                set(obj.ShadePatches(i), 'XData', NaN, 'YData', NaN, 'Visible', 'off');
            end
        end

        function drawBreaks(obj, span, lanes, vis)
            b = obj.LaneBreaks(ismember(obj.LaneBreaks, vis) & obj.LaneBreaks < numel(obj.Channels));
            b = b(lanes.kind(b) == 1);
            nC = numel(obj.Channels);
            if any(lanes.kind(vis) == 2) && nC > 0 && ismember(nC, vis)
                b = [b, nC];               % between the traces and the rasters
            end
            if isempty(b)
                set(obj.BreakLine, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
                return
            end
            y = -(b - 1) - 0.5;
            XX = repmat([span(1); span(2); NaN], 1, numel(b));
            YY = [y; y; NaN(1, numel(b))];
            set(obj.BreakLine, 'XData', XX(:), 'YData', YY(:), 'Visible', 'on');
        end

        function drawShanks(obj, vis)
            % The shanks' bars and labels beside the trace lanes shown
            % (LaneShanks); made again only when those lanes changed.
            xl = obj.Axes.XLim;
            lanes = vis(vis <= numel(obj.Channels));
            if numel(obj.LaneShanks) ~= numel(obj.Channels); lanes = zeros(1, 0); end
            colors = repmat(obj.TraceColor, numel(obj.Channels), 1);
            if size(obj.LaneShankColors, 1) == numel(obj.Channels); colors = obj.LaneShankColors; end
            key = {lanes, obj.LaneShanks(lanes), colors(lanes, :)};
            if isequaln(key, obj.ShankKey) && all(isgraphics(obj.ShankMarks))
                EphysTraceViewer.placeShankLabels(obj.ShankMarks, xl);
                return
            end
            delete(obj.ShankMarks(isgraphics(obj.ShankMarks)));
            obj.ShankMarks = EphysTraceViewer.drawShankLabels(obj.Axes, key{2}, -(lanes - 1), 1, key{3}, xl);
            obj.ShankKey = key;
            obj.restack();
        end

        function placeScale(obj)
            % A bar one lane tall at the view's right edge, labeled with Spacing.
            ax = obj.Axes;
            xl = ax.XLim;
            yl = ax.YLim;
            txt = spacingText(obj.Spacing, unitsOf(obj));
            if isempty(obj.Source) || isempty(obj.Channels)
                set(obj.ScaleLine, 'XData', NaN, 'YData', NaN);
                obj.ScaleText.String = "";
                return
            end
            x = xl(2) - 0.012 * diff(xl);
            yl(2) = min(yl(2), obj.StripBase);   % below the TTL rows
            top = yl(2) - 0.15;
            if obj.Mode == "heatmap"
                set(obj.ScaleLine, 'XData', NaN, 'YData', NaN);
                set(obj.ScaleText, 'Position', [x, top - 0.3, 0], 'String', "color ±" + txt);
                return
            end
            h = min(1, 0.8 * diff(yl));
            set(obj.ScaleLine, 'XData', [x x], 'YData', [top - h, top]);
            set(obj.ScaleText, 'Position', [x - 0.006 * diff(xl), top - h / 2, 0], 'String', txt);
        end

        function updateRate(obj)
            % Forget the spike density; the next draw works it out (rate).
            obj.Rate = [];
        end

        function R = rate(obj)
            % Spike density of the layers shown over the whole recording,
            % for the overview strip (struct x, y; empty without spikes).
            if ~isempty(obj.Rate)
                R = obj.Rate;
                return
            end
            R = struct('x', NaN, 'y', NaN);
            obj.Rate = R;
            t = zeros(0, 1);
            for i = 1:numel(obj.Layers)
                L = obj.Layers(i);
                if L.style ~= "off"; t = [t; L.t(L.show(L.g))]; end %#ok<AGROW>
            end
            if isempty(t); return; end
            edges = linspace(0, obj.TotalDuration, 401);
            c = histcounts(t, edges);
            R = struct('x', edges(1:end-1) + diff(edges) / 2, 'y', 0.9 * c / max([c 1]));
            obj.Rate = R;
        end

        function updateOverview(obj)
            % The strip: the time axis, the signal (from the envelope, once
            % built), the spike density, the shaded periods and the view.
            ov = obj.Overview;
            if isempty(ov) || ~isvalid(ov); return; end
            ov.setDuration(obj.TotalDuration);
            ov.setSignal(obj.Envelope, obj.Channels);
            ov.setRate(obj.rate());
            ov.setShading(obj.Shading);
            obj.updateOverviewView();
        end

        function updateOverviewView(obj)
            ov = obj.Overview;
            if isempty(ov) || ~isvalid(ov); return; end
            ov.setView(obj.TStart, obj.TWidth);
        end

        %% envelope
        function syncEnvelope(obj)
            % The envelope of the source shown: kept while the source reads
            % the same signal (a source made again by Reload data is
            % rebound to it), else replaced, the old one's build stopped;
            % with BuildEnvelope, one without a cache file is built.
            src = obj.Source;
            if isempty(src) || ~(src.NumSamples > 0)
                obj.dropEnvelope();
                return
            end
            E = obj.Envelope;
            keep = ~isempty(E) && isvalid(E) && E.State ~= "stale" ...
                && ((E.Source == src && E.SourceKey == src.key()) || (E.State ~= "failed" && E.rebind(src)));
            if ~keep
                obj.dropEnvelope();
                if obj.NoEnvelope == src.key(); return; end   % it could not be made: asked once
                try
                    E = EphysTraceEnvelope(src);
                catch ME
                    obj.NoEnvelope = src.key();
                    warning('EphysTraceViewer:Envelope', 'No envelope for %s: %s', src.Name, ME.message);
                    return
                end
                obj.NoEnvelope = "";
                E.ProgressFcn = @(e) envelopeChanged(obj, e, false);
                E.DoneFcn = @(e) envelopeChanged(obj, e, true);
                obj.Envelope = E;
            end
            if obj.BuildEnvelope && E.State == "missing"
                E.start();
            end
        end

        function dropEnvelope(obj)
            % Let go of the envelope (its build stops) and what was drawn from it.
            E = obj.Envelope;
            obj.Envelope = [];
            if ~isempty(E) && isvalid(E)
                delete(E);
            end
            if ~isempty(obj.Overview) && isvalid(obj.Overview)
                obj.Overview.setSignal([]);
            end
            if ~isempty(obj.Env) && endsWith(obj.Env.key, "|envelope")
                obj.Env = [];
            end
        end

        function tf = envelopeInUse(obj)
            % True when views wider than one full-rate read are drawn from
            % the envelope: it is built, and the samples are drawn as stored.
            E = obj.Envelope;
            tf = ~isempty(E) && isvalid(E) && plainDisplay(obj) && E.isReady();
        end

        function s = widthNote(obj)
            % Why the view is no wider, when it is as wide as one full-rate
            % read allows and the recording is longer (the envelope's own
            % state is in envelopeNote).
            s = strings(1, 0);
            src = obj.Source;
            if isempty(src) || isempty(obj.Channels); return; end
            cap = obj.MaxReadSamples / (src.NumChannels * src.Fs);
            if obj.TWidth < cap * (1 - 1e-9) || obj.TotalDuration <= cap * (1 + 1e-9) || obj.envelopeInUse()
                return
            end
            E = obj.Envelope;
            if ~plainDisplay(obj)
                s = sprintf("a view wider than %.3g s needs the display filter off and no reference of the view's own", cap);
            elseif isempty(E) || ~isvalid(E) || any(E.State == ["missing" "stale"])
                s = sprintf("views at most %.3g s wide: no envelope", cap);
            end
        end
    end
end


function onTimer(obj)
if isvalid(obj)
    try
        obj.render();
    catch ME
        warning('EphysTraceViewer:Render', 'Drawing failed: %s', ME.message);
    end
end
end


function w = clampWidth(obj, w)
% A view no narrower than 20 samples (1 ms without a source), no wider
% than maxWidth: the recording, or what MaxReadSamples lets one draw read
% until the envelope is built.
lo = 1e-3;
hi = obj.maxWidth();
if ~isempty(obj.Source)
    lo = 20 / obj.Source.Fs;
end
w = min(max(w, min(lo, hi)), hi);
end


function tf = plainDisplay(obj)
% True when the samples are drawn as the source holds them: no display
% filter and no reference of the view's own.
f = obj.Filter;
tf = obj.Reference == "none" && ~(isstruct(f) && isfield(f, 'type') && f.type ~= "");
end


function envelopeChanged(obj, e, done)
% The envelope's build went on (DONE: it ended): tell EnvelopeChangedFcn;
% once it is built, draw again (the overview's signal, wider views).
if ~isvalid(obj) || isempty(obj.Envelope) || obj.Envelope ~= e
    return
end
if done
    obj.requestRender();
end
if ~isempty(obj.EnvelopeChangedFcn)
    obj.EnvelopeChangedFcn(obj);
end
end


function R = rasterLanes(obj)
% The lanes the layers placed on their own lanes add: layer, group, label.
R = struct('layer', {}, 'group', {}, 'label', {});
for i = 1:numel(obj.Layers)
    L = obj.Layers(i);
    if L.style == "off" || ~(L.placement == "raster" || isempty(obj.Source)); continue; end
    for g = L.order(L.show(L.order))
        R(end+1) = struct('layer', i, 'group', g, 'label', L.labels(g)); %#ok<AGROW>
    end
end
end


function L = makeLayer(name, kind, times, labels, channels, colorIndex, order)
% A layer from per-group spike times: every spike, sorted by time, with
% its group and its place in the group.
nG = numel(times);
n = cellfun(@numel, times);
t = zeros(sum(n), 1);
g = zeros(sum(n), 1, 'uint32');
k = zeros(sum(n), 1, 'uint32');
at = 0;
for j = 1:nG
    t(at + (1:n(j))) = double(times{j}(:));
    g(at + (1:n(j))) = j;
    k(at + (1:n(j))) = 1:n(j);
    at = at + n(j);
end
[t, s] = sort(t);
L = EphysTraceViewer.emptyLayers();
L(1).name = name;
L.kind = kind;
L.style = "ticks";
L.placement = "channels";
L.labels = reshape(string(labels), 1, []);
L.channels = reshape(double(channels), 1, []);
L.colorIndex = reshape(colorIndex, 1, []);
L.order = reshape(order, 1, []);
L.show = true(1, nG);
L.t = t;
L.g = g(s);
L.k = k(s);
L.wf = {};
L.template = {};
L.wfTimeMs = [];
L.templateUV = false;
L.winMs = [-0.5 1];
L.wfPeak = NaN(1, nG);
L.footprint = repmat({zeros(1, 0)}, 1, nG);
end


function [x, y] = clipToX(x, y, xl)
% The polyline X, Y (NaN between its pieces) cut to xl(1) <= x <= xl(2):
% points outside are dropped, and where a segment crosses an edge a point
% is put on the edge (two, for a segment across the whole window). Columns;
% empty when nothing is inside.
x = double(x(:)); y = double(y(:));
n = numel(x);
bad = isnan(x) | isnan(y);
in = ~bad & x >= xl(1) & x <= xl(2);
if all(in | bad)
    [x, y] = dropNaNRuns(x, y, bad);
    return
end
if n < 2
    x = zeros(0, 1); y = x;
    return
end
a = x(1:n-1); b = x(2:n); ya = y(1:n-1); yb = y(2:n);
seg = ~bad(1:n-1) & ~bad(2:n) & a ~= b;
s1 = (xl(1) - a) ./ (b - a);
s2 = (xl(2) - a) ./ (b - a);
lo = max(0, min(s1, s2));
hi = min(1, max(s1, s2));
enter = seg & lo < hi & lo > 0;           % the segment comes in at LO
leave = seg & lo < hi & hi < 1;           % and goes out at HI
X = NaN(3, n); Y = NaN(3, n);
X(1, in) = x(in); Y(1, in) = y(in);       % outside: a break
X(2, 1:n-1) = a + lo .* (b - a); Y(2, 1:n-1) = ya + lo .* (yb - ya);
X(3, 1:n-1) = a + hi .* (b - a); Y(3, 1:n-1) = ya + hi .* (yb - ya);
use = [true(1, n); [enter.'; leave.'], false(2, 1)];
x = X(use); y = Y(use);
[x, y] = dropNaNRuns(x, y, isnan(x) | isnan(y));
end


function [x, y] = dropNaNRuns(x, y, gap)
% One NaN between pieces: no NaN first or last, none repeated.
x(gap) = NaN; y(gap) = NaN;
drop = gap & [true; gap(1:end-1)];
x(drop) = []; y(drop) = [];
if ~isempty(x) && isnan(x(end))
    x(end) = []; y(end) = [];
end
end


function [idx, g, lane] = footprintLanes(L, A, lanes)
% Each spike of A (idx, g, lane: the spikes in the span, on their peak
% channel's lane) once per trace lane of its unit's footprint (L.footprint,
% recording channels; the peak channel's lane when it has none on a lane).
nG = numel(L.labels);
laneSets = cell(1, nG);
for u = unique(A.g(:)).'
    ln = zeros(0, 1);
    if numel(L.footprint) >= u && ~isempty(L.footprint{u})
        [~, ln] = ismember(L.footprint{u}(:), lanes.traceChannel);
        ln = ln(ln > 0);
    end
    if isempty(ln)
        ln = A.lane(find(A.g == u, 1));
    end
    laneSets{u} = ln(:);
end
n = zeros(numel(A.idx), 1);
for u = unique(A.g(:)).'
    n(A.g == u) = numel(laneSets{u});
end
idx = repelem(A.idx(:), n);
g = repelem(A.g(:), n);
lane = vertcat(laneSets{A.g(:)});
if isempty(lane); lane = zeros(0, 1); end
end


function fp = unitFootprints(units, frac)
% Per unit, the recording channels its template reaches: the peak channel,
% then every other sorted channel (in channelMap order) whose template's
% peak to peak is at least FRAC of the peak channel's. Just the peak
% channel without every channel's template (templateFull) and channelMap.
nU = numel(units.unitId);
fp = cell(1, nU);
for u = 1:nU
    fp{u} = double(units.channel(u));
end
if ~isfield(units, 'templateFull') || ~isfield(units, 'channelMap') || ndims(units.templateFull) < 2 ...
        || size(units.templateFull, 3) ~= nU || size(units.templateFull, 2) ~= numel(units.channelMap)
    return
end
map = double(units.channelMap(:)).';
for u = 1:nU
    p2p = max(units.templateFull(:, :, u), [], 1) - min(units.templateFull(:, :, u), [], 1);
    top = max(p2p);
    if ~(top > 0); continue; end
    ch = map(p2p >= frac * top);
    fp{u} = [fp{u}, ch(ch ~= fp{u}(1))];
end
end


function i = bsearch(t, x)
% The number of elements of the sorted T below X.
lo = 0;
hi = numel(t);
while lo < hi
    mid = floor((lo + hi + 1) / 2);
    if t(mid) < x
        lo = mid;
    else
        hi = mid - 1;
    end
end
i = lo;
end


function [xs, ys] = traceSegments(T, t, lane, winMs, spacing, clip)
% The drawn trace over each spike's window ([nPts+1 x n], NaN row last):
% the points of the spike's lane from T+winMs(1) to T+winMs(2), cut at the
% lane's edges while CLIP, as the trace is (toLane).
n = numel(t);
m = 1 + (T.b > 1);                         % points per bin
nb = size(T.mn, 1);
row = round((t + winMs(1) / 1e3) * T.fs);  % the window's first sample (0-based)
first = floor((row - T.r0) / T.b) + 1;
L = max(1, ceil(diff(winMs) / 1e3 * T.fs / T.b) + 1);
B = first(:).' + (0:L - 1).';              % [L x n] bins
B = min(max(B, 1), nb);
if m == 1
    P = B;
else
    P = reshape(permute(cat(3, 2 * B - 1, 2 * B), [3 1 2]), 2 * L, n);
end
[~, col] = ismember(lane(:).', T.lanes);
center = -(lane(:).' - 1);
nP = numel(T.x);
ys = center + toLane(T.y(P + (col - 1) * nP), spacing, clip);
xs = T.x(P);
if n == 1; xs = xs(:); ys = ys(:); end
xs = [xs; NaN(1, n)];
ys = [ys; NaN(1, n)];
end


function y = toLane(v, spacing, clip)
% Signal values V as offsets from their lane's center, in lanes (SPACING
% source units each); while CLIP, cut at the lane's edges, half a lane
% either side. NaN (a gap) stays NaN.
y = v / spacing;
if clip
    y(y > 0.5) = 0.5;
    y(y < -0.5) = -0.5;
end
end


function [xs, ys] = storedWaveforms(L, idx, t, center, spacing)
% [nW+1 x n] snippets (NaN row last): detected waveforms in microvolts and
% templates in microvolts SPACING apart (the own lanes' scale), other
% templates scaled to 0.8 lane.
tms = L.wfTimeMs(:);
nW = numel(tms);
n = numel(idx);
ys = NaN(nW + 1, n);
g = double(L.g(idx));
k = double(L.k(idx));
for j = 1:n
    if ~isempty(L.wf)
        w = L.wf{g(j)};
        if isempty(w) || k(j) > size(w, 1); continue; end
        v = double(w(k(j), :)).' / spacing;
    else
        w = L.template{g(j)};
        if isempty(w); continue; end
        v = double(w(:));
        if L.templateUV
            v = v / spacing;
        else
            v = 0.8 * v / max(abs(v));
        end
    end
    if numel(v) == nW
        ys(1:nW, j) = center(j) + v;
    end
end
xs = [t(:).' + tms / 1e3; NaN(1, n)];
end


function tf = microvoltWaveforms(L)
% True when layer L's stored waveforms are in microvolts: detected
% snippets, or templates with templateUV.
tf = ~isempty(L.wf) || isequal(L.templateUV, true);
end


function c = axesColor(ax)
% The axes' background color (white when it has none): the ticks' halo.
c = ax.Color;
if ~(isnumeric(c) && numel(c) == 3); c = [1 1 1]; end
end


function u = unitsOf(obj)
u = "uV";
if ~isempty(obj.Source); u = obj.Source.Units; end
end


function s = spacingText(v, units)
% "200 uV", "1.5 mV", "0.2 V", or in any other unit as it is ("50 uA/mm^3").
if units == "V"
    s = sprintf('%.3g V', v);
elseif units ~= "uV"
    s = sprintf('%.3g %s', v, units);
elseif v >= 1000
    s = sprintf('%.3g mV', v / 1000);
else
    s = sprintf('%.3g uV', v);
end
end
