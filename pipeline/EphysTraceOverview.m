classdef EphysTraceOverview < handle
    % EphysTraceOverview  A strip under a trace plot: the whole recording, its periods, and where the plot is.
    %   OV = EphysTraceOverview(AX) draws into the axes AX (a uiaxes or
    %   axes; a short strip, about 64 pixels tall, under the plot) a
    %   recording from its start to its end. EphysTraceViewer draws its
    %   OverviewAxes with one (the Visualize tab), and the app's Artifacts
    %   tab draws the strip under its plot with another:
    %
    %     ov = EphysTraceOverview(ax, Caption="whole recording: click to go there");
    %     ov.setDuration(src.Duration);       % the time axis: 0 .. the recording's end (s)
    %     ov.setSignal(env, 1:64);            % the signal, once its envelope is built
    %     ov.setShading(struct('intervals', {iv}, 'color', {[0.95 0.6 0.1]}));
    %     ov.setView(120, 2);                 % the plot shows 120 .. 122 s
    %
    %   What it draws, back to front:
    %     the signal      (setSignal) from an EphysTraceEnvelope once it is
    %                     built: its coarsest level with a block per pixel
    %                     column or more; per column the median, over the
    %                     channels given, of each channel's min and max
    %                     about its own middle (its median), scaled so a
    %                     typical column spans 40% of the strip, so a larger
    %                     excursion (an artifact) reaches its edge. Gray,
    %                     tagged 'OverviewSignal'; hidden while the envelope
    %                     is not built
    %     lines           (setRate) x (s), y (0 .. 1), each in its color and
    %                     named (DisplayName): the viewer's spike density
    %                     (one dark gray line), the app's ICA components'
    %                     activity (two lines). Tagged 'OverviewRate'; the
    %                     ones not given are hidden
    %     the view        (setView) a blue box, at least 0.4% of the strip
    %                     wide so a short view stays visible
    %     the caption     (Caption) small black words just above the top edge, at the left
    %     shaded periods  (setShading) each set in its color, the strip's
    %                     full height, each period at least a pixel wide
    %                     (Duration / 1500) so a short one still shows;
    %                     tagged 'OverviewShade'
    %
    %   Every object drawn lets a click through to the axes, so the owner sets
    %   AX.ButtonDownFcn and reads the time clicked from the event's
    %   IntersectionPoint(1). The strip goes when its axes do. columns()
    %   is its width in pixel columns, the bins setSignal draws (and an
    %   owner bins its lines to).
    %
    %   See also EphysTraceViewer, EphysTraceEnvelope.

    properties (SetAccess = private)
        Axes                                   % the strip's axes
        Duration (1,1) double = 1              % its time axis: 0 .. Duration (s)
        View double = [0 1]                    % the view boxed, [start width] (s); [] = none
    end

    properties (Dependent)
        Caption                                % the words at the strip's top left
    end

    properties (Constant)
        RateColor = [0.35 0.35 0.35]           % setRate's color when a line has none (dark gray)
    end

    properties (Access = private)
        FrameLines = gobjects(0)               % the frame's top and right edges
        SignalLine = gobjects(0)
        RateLines = gobjects(0, 1)             % setRate's lines, the first made with the strip; more as needed
        ViewBox = gobjects(0)
        CaptionText = gobjects(0)
        ShadePatches = gobjects(0, 1)          % one per set of periods
        Band = []                              % the signal drawn: key, x, y
        AxesListener = []                      % deletes the strip with its axes
    end

    methods
        function obj = EphysTraceOverview(ax, opts)
            arguments
                ax (1,1)
                opts.Caption (1,1) string = "whole recording: click or drag to go there"
            end
            obj.Axes = ax;
            setupTraceAxes(ax);
            set(ax, 'YLim', [0 1], 'YTick', [], 'XLim', [0 1], 'Box', 'off');
            % Box off drops the ticks mirrored on the top edge; draw the frame's top and right edges instead
            obj.FrameLines = line(ax, [0 1], [1 1], 'Color', ax.XColor, 'LineWidth', 0.5, 'Tag', 'OverviewFrame', 'HitTest', 'off', 'PickableParts', 'none');
            obj.FrameLines(2) = line(ax, [1 1], [0 1], 'Color', ax.XColor, 'LineWidth', 0.5, 'Tag', 'OverviewFrame', 'HitTest', 'off', 'PickableParts', 'none');
            obj.SignalLine = line(ax, NaN, NaN, 'Color', [0.68 0.68 0.68], 'LineWidth', 0.5, 'Visible', 'off', ...
                'Tag', 'OverviewSignal', 'HitTest', 'off', 'PickableParts', 'none');
            obj.RateLines = line(ax, NaN, NaN, 'Color', EphysTraceOverview.RateColor, 'Tag', 'OverviewRate', ...
                'HitTest', 'off', 'PickableParts', 'none');
            obj.ViewBox = patch(ax, 'XData', [0 1 1 0], 'YData', [0 0 1 1], 'FaceColor', [0 0.45 0.74], ...
                'FaceAlpha', 0.25, 'EdgeColor', [0 0.45 0.74], 'Tag', 'OverviewView', ...
                'HitTest', 'off', 'PickableParts', 'none');
            % The axes' title, so the layout leaves room for it above the top edge.
            obj.CaptionText = title(ax, opts.Caption, 'FontSize', 8, 'FontWeight', 'normal', 'Color', [0 0 0], ...
                'Interpreter', 'none', 'Tag', 'OverviewCaption', 'HitTest', 'off', 'PickableParts', 'none');
            ax.TitleHorizontalAlignment = 'left';
            obj.AxesListener = listener(ax, 'ObjectBeingDestroyed', @(~, ~) delete(obj));
        end

        function delete(obj)
            delete(obj.AxesListener);
        end

        function s = get.Caption(obj)
            s = "";
            if isgraphics(obj.CaptionText)
                s = string(obj.CaptionText.String);
            end
        end

        function set.Caption(obj, s)
            if isgraphics(obj.CaptionText)
                obj.CaptionText.String = string(s);
            end
        end

        function setDuration(obj, dur)
            %setDuration  The time axis: 0 .. DUR seconds (1 when DUR is not a positive number).
            if ~(dur > 0 && isfinite(dur)); dur = 1; end
            obj.Duration = dur;
            obj.Axes.XLim = [0 dur];
            if all(isgraphics(obj.FrameLines))
                obj.FrameLines(1).XData = [0 dur];
                obj.FrameLines(2).XData = [dur dur];
            end
        end

        function setSignal(obj, E, channels)
            %setSignal  The signal of envelope E over CHANNELS (its columns); hidden while E is not built.
            %   setSignal([]) hides it. The columns drawn are worked out once
            %   per envelope, channels and strip width, and kept.
            h = obj.SignalLine;
            if ~isgraphics(h); return; end
            if nargin < 3; channels = []; end
            if isempty(channels) || isempty(E) || ~isvalid(E) || ~E.isReady()
                set(h, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
                obj.Band = [];
                return
            end
            px = obj.columns();
            chans = unique(channels);
            key = E.File + "|" + E.Fingerprint + "|" + strjoin(string(chans), ",") + "|" + px;
            if isempty(obj.Band) || obj.Band.key ~= key
                try
                    obj.Band = band(E, chans, px, key);
                catch
                    set(h, 'XData', NaN, 'YData', NaN, 'Visible', 'off');   % the file went or changed under it
                    obj.Band = [];
                    return
                end
            end
            set(h, 'XData', obj.Band.x, 'YData', obj.Band.y, 'Visible', 'on');
        end

        function px = columns(obj)
            %columns  The strip's width in pixel columns (at least 100): the bins setSignal draws.
            pp = plotPixels(obj.Axes);
            px = max(100, round(pp(3)));
        end

        function setRate(obj, R)
            %setRate  Lines across the strip: R(i).x (s), R(i).y (0 .. 1); [] = none.
            %   R is a struct array, one line each, with the optional fields
            %   color (default RateColor, dark gray) and name (the line's
            %   DisplayName, default ""). The lines are kept from one call
            %   to the next (tagged 'OverviewRate', a click goes through
            %   them), those not given hidden; the ones added later are
            %   stacked with the first, under the view box and the shading.
            if isempty(R); R = struct('x', {}, 'y', {}); end
            for i = 1:numel(R)
                h = obj.rateLine(i);
                c = EphysTraceOverview.RateColor;
                if isfield(R, 'color') && ~isempty(R(i).color); c = R(i).color; end
                name = "";
                if isfield(R, 'name') && ~isempty(R(i).name); name = string(R(i).name); end
                set(h, 'XData', R(i).x, 'YData', R(i).y, 'Color', c, 'DisplayName', name, 'Visible', 'on');
            end
            for i = numel(R) + 1:numel(obj.RateLines)
                if isgraphics(obj.RateLines(i))
                    set(obj.RateLines(i), 'XData', NaN, 'YData', NaN, 'Visible', 'off');
                end
            end
        end

        function setShading(obj, S)
            %setShading  Shade each set of periods S(i).intervals ([k x 2] s) in S(i).color; [] = none.
            if isempty(S); S = struct('intervals', {}, 'color', {}); end
            dur = obj.Duration;
            for i = 1:numel(S)
                if i > numel(obj.ShadePatches) || ~isvalid(obj.ShadePatches(i))
                    obj.ShadePatches(i, 1) = patch(obj.Axes, 'XData', NaN, 'YData', NaN, 'EdgeColor', 'none', ...
                        'Tag', 'OverviewShade', 'HitTest', 'off', 'PickableParts', 'none');
                end
                iv = S(i).intervals;
                if isempty(iv)
                    set(obj.ShadePatches(i), 'XData', NaN, 'YData', NaN);
                    continue
                end
                % At least a pixel wide, so a short period still shows.
                w = max(iv(:, 2) - iv(:, 1), dur / 1500);
                n = size(iv, 1);
                set(obj.ShadePatches(i), 'XData', [iv(:, 1), iv(:, 1) + w, iv(:, 1) + w, iv(:, 1)].', ...
                    'YData', repmat([0; 0; 1; 1], 1, n), 'FaceColor', S(i).color, 'FaceAlpha', 0.6);
            end
            for i = numel(S) + 1:numel(obj.ShadePatches)
                set(obj.ShadePatches(i), 'XData', NaN, 'YData', NaN);
            end
        end

        function setView(obj, t0, width)
            %setView  Box the view T0 .. T0+WIDTH s, at least 0.4% of the strip wide; setView([]) hides it.
            if nargin < 2 || isempty(t0)
                obj.View = [];
                set(obj.ViewBox, 'Visible', 'off');
                return
            end
            obj.View = [t0 width];
            w = max(width, obj.Duration / 250);
            a = t0 + width / 2 - w / 2;
            set(obj.ViewBox, 'XData', [a, a + w, a + w, a], 'Visible', 'on');
        end
    end

    methods (Access = private)
        function h = rateLine(obj, i)
            % setRate's line I, made when there is none yet: stacked just above
            % the first (so under the view box, the caption and the shading).
            if i <= numel(obj.RateLines) && isgraphics(obj.RateLines(i))
                h = obj.RateLines(i);
                return
            end
            ax = obj.Axes;
            h = line(ax, NaN, NaN, 'Color', EphysTraceOverview.RateColor, 'Tag', 'OverviewRate', ...
                'HitTest', 'off', 'PickableParts', 'none');
            obj.RateLines(i, 1) = h;
            ch = ax.Children;                          % the top of the stack first
            first = obj.RateLines(1);
            if isgraphics(first) && first ~= h
                ch(ch == h) = [];
                at = find(ch == first, 1);
                if ~isempty(at)
                    ax.Children = [ch(1:at - 1); h; ch(at:end)];
                end
            end
        end
    end
end


function B = band(E, chans, px, key)
% The signal's columns: x, y (two points a column) of envelope E over
% channels CHANS for a strip PX pixels wide, with its KEY.
L = find(E.NumBlocks >= px, 1, 'last');
if isempty(L); L = 1; end
[mn, mx] = E.read(L, 0, E.NumBlocks(L), chans);
m = max(1, floor(size(mn, 1) / px));
if m > 1
    mn = EphysTraceSource.binMinMax(mn, m);
    [~, mx] = EphysTraceSource.binMinMax(mx, m);
end
mid = median((mn + mx) / 2, 1, 'omitnan');
mid(~isfinite(mid)) = 0;
lo = double(median(mn - mid, 2, 'omitnan'));
hi = double(median(mx - mid, 2, 'omitnan'));
s = 2.5 * median(hi - lo, 'omitnan');
if ~(s > 0); s = max(abs([lo; hi])); end
if ~(s > 0); s = 1; end
y = min(max(0.5 + [lo, hi] / s, 0.02), 0.98);
t = (0:numel(lo) - 1).' * m * E.Blocks(L) / E.Source.Fs;   % each column at its first sample
B = struct('key', key, 'x', reshape([t, t].', [], 1), 'y', reshape(y.', [], 1));
end
