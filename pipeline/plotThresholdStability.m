function [fig, T] = plotThresholdStability(source, opts)
%plotThresholdStability  Draw each channel's detection threshold, noise and event rate over a recording.
%   FIG = plotThresholdStability(SOURCE) draws what
%   EphysDataset.detectSpikes measured in each chunk of a recording
%   (info.chunkThreshold), as three plots over one time axis, in seconds on
%   the clock of the spike times:
%     - the threshold applied (uV, a magnitude)
%     - the noise estimate (uV; empty, with a note, for the methods that
%       measure none: "percentile", "absolute")
%     - the events kept per second (Hz)
%   Each channel is a line with one step per chunk. It breaks where the
%   channel had no usable threshold (a flat, empty or erased signal). Every
%   y axis starts at 0, so a small change looks small. The lines above the
%   plots say what thresholdStability found.
%
%   With up to 7 channels each has its own color and a legend entry. With
%   more, the channels are gray and the flagged ones (thresholdStability's
%   Flagged) stand out: the 7 with the largest relative range in colors of
%   their own, named in the legend, any others in orange. A flagged
%   channel's line is thick.
%
%   SOURCE is what thresholdStability takes: the path of a
%   <Name>_spikes.mat, detectSpikes' INFO, or its chunkThreshold struct.
%   [FIG, T] = ... also returns thresholdStability's table.
%
%   Options
%     MaxRelativeRange, Channels, ChannelNames   as in thresholdStability
%     Title     the figure's title (default the file's name)
%     Visible   "on" (default) | "off"
%
%   Example
%     [fig, T] = plotThresholdStability("D:\out\subj1_day1\subj1_day1_spikes.mat");
%
%   See also thresholdStability, EphysDataset.detectSpikes,
%   EphysDataset.spikesToMat.

arguments
    source
    opts.MaxRelativeRange (1,1) double {mustBeNonnegative} = 0.5
    opts.Channels (1,:) double {mustBeInteger, mustBePositive} = []
    opts.ChannelNames (1,:) string = string.empty(1, 0)
    opts.Title (1,1) string = ""
    opts.Visible (1,1) matlab.lang.OnOffSwitchState = "on"
end

[T, meta] = thresholdStability(source, MaxRelativeRange=opts.MaxRelativeRange, ...
    Channels=opts.Channels, ChannelNames=opts.ChannelNames);
c = meta.chunks;
ttl = opts.Title;
if ttl == ""
    ttl = "Detection threshold over time";
    if ischar(source) || isstring(source)
        [~, leaf] = fileparts(string(source));
        ttl = ttl + ": " + leaf;
    end
end

% Each chunk's value holds from its start to the next one's; the last to its end.
x = [double(c.startSec(:)); double(c.startSec(end)) + double(c.durationSec(end))];
bad = logical(c.degenerate) | ~isfinite(c.threshold);

fig = figure('Name', ttl, 'NumberTitle', 'off', 'Color', 'w', 'Visible', opts.Visible);
scr = get(groot, 'ScreenSize');
if scr(3) > 400 && scr(4) > 400
    fig.Position(3:4) = [min(scr(3) - 80, 1000), min(scr(4) - 160, 720)];
    movegui(fig, 'center');
end
t = tiledlayout(fig, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(t, ttl, 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 11);
subtitle(t, cellstr(meta.summary), 'Interpreter', 'none', 'FontSize', 9);

noNoise = "No usable chunk";
if ismember(meta.method, ["percentile" "absolute"])
    noNoise = "The method """ + meta.method + """ measures no noise level";
end
named = namedChannels(T);
ax = gobjects(3, 1);
ax(1) = nexttile(t);
[h, labels] = drawChannels(ax(1), x, c.threshold, bad, T, named, "Threshold (µV)", "No usable chunk");
ax(2) = nexttile(t);
drawChannels(ax(2), x, c.noise, bad, T, named, "Noise (µV)", noNoise);
ax(3) = nexttile(t);
drawChannels(ax(3), x, c.rate, bad, T, named, "Event rate (Hz)", "No usable chunk");
xlabel(ax(3), "Time in the recording (s)");
linkaxes(ax, 'x');
if x(end) > x(1); xlim(ax(1), [x(1) x(end)]); end
if ~isempty(named)
    lg = legend(ax(1), h, cellstr(labels), 'Interpreter', 'none', 'AutoUpdate', 'off');
    lg.Layout.Tile = 'east';
end
end


function named = namedChannels(T)
%namedChannels  The rows of T drawn in colors of their own: all of up to 7, else the flagged ones with the largest range.
maxNamed = 7;   % the colors lines() has before it repeats
if height(T) <= maxNamed
    named = 1:height(T);
    return
end
named = reshape(find(T.Flagged), 1, []);
[~, order] = sort(T.ThresholdRelRange(named), 'descend');
named = named(order);
named = named(1:min(maxNamed, end));
end


function [h, labels] = drawChannels(ax, x, Y, bad, T, named, yText, emptyText)
%drawChannels  One plot: each channel of Y [nChunks x nChan] as stairs over the chunk edges X.
%   H and LABELS are the legend's entries: the NAMED channels, then one for
%   the other flagged channels and one for the rest, when there are any.
Y = double(Y);
Y(bad) = NaN;
Y = [Y; Y(end, :)];
flagged = reshape(T.Flagged, 1, []);
others = true(1, height(T));
others(named) = false;
hold(ax, 'on');
hRest = gobjects(0); hHot = gobjects(0);
if any(others & ~flagged)
    hRest = stairs(ax, x, Y(:, others & ~flagged), 'Color', [0.72 0.72 0.72], 'LineWidth', 0.5, 'Tag', 'other');
end
if any(others & flagged)
    hHot = stairs(ax, x, Y(:, others & flagged), 'Color', [0.93 0.55 0.15], 'LineWidth', 1.5, 'Tag', 'otherFlagged');
end
colors = lines(7);
h = gobjects(1, 0);
labels = strings(1, 0);
for k = 1:numel(named)
    i = named(k);
    labels(end+1) = T.Name(i); %#ok<AGROW>
    if flagged(i); labels(end) = labels(end) + " (flagged)"; end
    h(end+1) = stairs(ax, x, Y(:, i), 'Color', colors(k, :), 'LineWidth', 1 + flagged(i), ...
        'Tag', 'channel', 'DisplayName', char(labels(end))); %#ok<AGROW>
end
if ~isempty(hHot);  h(end+1) = hHot(1);  labels(end+1) = "other flagged channels"; end
if ~isempty(hRest); h(end+1) = hRest(1); labels(end+1) = "other channels"; end
hold(ax, 'off');
grid(ax, 'on');
ylabel(ax, yText);
top = max(Y(isfinite(Y)));
if isempty(top)
    text(ax, 0.5, 0.5, emptyText, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
        'Color', [0.4 0.4 0.4], 'Interpreter', 'none');
end
if isempty(top) || top <= 0; top = 1; end
ylim(ax, [0 1.08 * top]);
end
