function test_EphysTraceViewer()
%test_EphysTraceViewer  Verification suite for EphysTraceSource, EphysTraceEnvelope and EphysTraceViewer.
%   Builds a small universal-format recording (8 channels at 20 kHz, 3 s,
%   one large spike on channel 3 at 1.5 s), a Kilosort4-style .bin with
%   its JSON sidecar, a -v7.3 LFP extract (columns in reverse channel
%   order) and a -v7 MUA extract, then checks:
%     - EphysTraceSource: which sources a dataset has, and that every kind
%       reads exactly the rows asked for (recording, .bin scale, HDF5
%       windows, a loaded -v7 signal), with its channels' recording numbers
%     - EphysTraceViewer: samples drawn at (row-1)/Fs, a binned spike at its
%       bin's first sample, the samples kept in memory (a zoom in reads
%       nothing), panning inside the margin moving the limits only, the
%       voltage scale, traces cut at their lanes' edges (ClipTraces, off by
%       default), lanes and their names, heatmap mode, shading,
%       sorted-unit and detected-spike layers as ticks (in front of the
%       traces, over a halo), as the trace recolored and as stored
%       waveforms on their own lanes (on a scale of their own), spikes only
%       (no trace), the read limit, the wheel, keys and drags, and event
%       lines over the traces (onset on its own sample) and as TTL rows
%     - EphysTraceOverview: shaded periods, the view box, the caption, and
%       its lines (setRate): one gray line, or several in their colors and
%       names under the box and the shading, hidden by setRate([])
%     - EphysTraceEnvelope: block sizes, one cache file per source, every
%       level's min / max equal to those of the full-rate samples, a
%       stale fingerprint (the .bin written again) never used and built
%       again, a build on a thread, on a timer and canceled, a removed
%       cache file noticed (Clean up); the viewer
%       drawing the whole recording from it without a full-rate read, the
%       overview strip's signal, and a display filter keeping the view
%       within one read.
%     - the CSD (section 7): two 16-channel recordings on a two-shank probe
%       whose CSD toMat writes ("sites" grid in a -v7.3 file beside an LFP,
%       "step" grid in a -v7 file): the source's labels, rate, sample count,
%       unit (uA/mm^3) and geometry, an extract without Y.CSD holding no CSD
%       source, the viewer's scale bar and lane names, and the envelope's
%       cache file (<Name>_envelope_CSD.dat) and its use.
%
%   Usage:  test_EphysTraceViewer
%
%   The fixtures live in a temp folder which is deleted on completion; the
%   figure is invisible.
%
%   See also EphysTraceSource, EphysTraceViewer.

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('TraceViewer_test_%s', ...
    datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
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

%% ---- fixtures -------------------------------------------------------------
Fs = 20000; nCh = 8; nS = 3 * Fs;
name = "recV_260101_120000";
folder = fullfile(root, name);
mkdir(folder);
rng(1);
raw = int16(round(20 * randn(nS, nCh)));      % microvolts (gain 1)
raw = raw + int16(100 * (1:nCh));              % a different level per channel
sp = 1.5 * Fs;                                 % 0-based sample of the spike
raw(sp + 1, 3) = 2000;
fid = fopen(fullfile(folder, 'data.bin'), 'w');
fwrite(fid, raw.', 'int16');
fclose(fid);
BinaryReader.writeDescriptor(folder, struct('data_file', "data.bin", 'dtype', "int16", ...
    'n_chan', nCh, 'fs', Fs, 'gain_to_uV', 1, 'name', name));
d = EphysDataset(folder);
d.ArtifactConfig.Reference = "none";

% The Sorting .bin: 5 counts per microvolt, as toBin writes it.
scale = 5;
fid = fopen(d.BinFile, 'w');
fwrite(fid, int16(double(raw) * scale).', 'int16');
fclose(fid);
writeJsonFile(fullfile(folder, name + ".json"), struct('n_chan_bin', nCh, 'fs', Fs, ...
    'dtype', "int16", 'n_samples', nS, 'scale', scale, 'offset', 0, ...
    'reference', struct('mode', "cmr", 'channels', 1:nCh), 'artifact_fill', "noise"));

% A -v7.3 LFP extract (1 kHz, columns = channels 8..1) and a -v7 MUA extract.
lfpFs = 1000;
lfp = single(reshape(1:(3 * lfpFs * nCh), [], nCh));
S = struct();
S.Y = struct('LFP', lfp);
S.info = struct('LFP', struct('Fs', lfpFs, 'nSamples', size(lfp, 1)), ...
    'labels', {cellstr(compose("L%d", nCh:-1:1))}, ...
    'importOptions', struct('keepAmpChannels', [], 'channelRemap', nCh:-1:1));
S.conversion = struct('tool', "test", 'dataset', name, 'sourceFolder', folder);
save(fullfile(folder, name + "_extract_LFP.mat"), '-struct', 'S', '-v7.3');
muaFs = 2000;
mua = single(-reshape(1:(3 * muaFs * nCh), [], nCh));
S.Y = struct('MUA', mua);
S.info = struct('MUA', struct('Fs', muaFs, 'nSamples', size(mua, 1)), ...
    'labels', {cellstr(compose("M%d", 1:nCh))});
save(fullfile(folder, name + "_extract_MUA.mat"), '-struct', 'S', '-v7');

fprintf('\n== 1. EphysTraceSource ==\n');
srcs = EphysTraceSource.forDataset(d);
check(isequal([srcs.Name], ["Recording" "Sorting .bin" "LFP" "MUA"]) && isequal([srcs.Kind], ["recording" "bin" "signal" "signal"]), ...
    'a dataset''s sources: the recording, the .bin, then the extract''s signals');
rec = srcs(1); bin = srcs(2); L = srcs(3); M = srcs(4);
X = rec.read(sp - 5, 10);
check(isa(X, 'single') && isequal(size(X), [10 nCh]) && isequal(X, single(raw(sp - 4:sp + 5, :))), ...
    'the recording reads rows r0 .. r0+n-1 (0-based) of every channel, in microvolts');
check(isequal(size(rec.read(nS - 3, 10)), [3 nCh]) && isempty(rec.read(nS + 5, 10)) && isequal(rec.read(-4, 2), single(raw(1:2, :))), ...
    'reads are clipped to the recording');
Xb = bin.read(sp - 5, 10);
check(bin.NumSamples == nS && bin.Fs == Fs && max(abs(Xb - X), [], 'all') < 1e-4 ...
    && contains(bin.Note, "common median reference") && contains(bin.Note, "filled"), ...
    'the .bin reads back in microvolts through its scale, and says what was done to it');
[mn1, mx1] = bin.readMinMax(100, 1003, 10, [2 5]);
[mn2, mx2] = EphysTraceSource.binMinMax(bin.read(100, 1003), 10);
check(size(mn1, 1) == 101 && max(abs(mn1 - mn2(:, [2 5])), [], 'all') < 1e-4 && max(abs(mx1 - mx2(:, [2 5])), [], 'all') < 1e-4, ...
    'a .bin''s min / max per bin, taken on its stored integers, equal those of the samples read (the short last bin too)');
Xl = L.read(1000, 5);
check(isequal(Xl, lfp(1001:1005, :)) && L.Fs == lfpFs && L.NumSamples == 3 * lfpFs ...
    && isequal(L.RecordingChannels, nCh:-1:1) && L.ChannelNames(1) == "L8", ...
    'a -v7.3 signal reads a window of rows; its columns carry their recording channels (channelRemap) and labels');
Xm = M.read(10, 3);
check(isequal(Xm, mua(11:13, :)) && M.NumChannels == nCh && isequal(M.RecordingChannels, 1:nCh), ...
    'a -v7 signal is loaded and indexed');

fprintf('\n== 2. EphysTraceViewer: traces ==\n');
fig = uifigure('Visible', 'off', 'Position', [50 50 1000 700]);
figCleanup = onCleanup(@() delete(fig));
ax = uiaxes(fig, 'Position', [60 120 900 560]);
ov = uiaxes(fig, 'Position', [60 20 900 60]);
v = EphysTraceViewer(ax, OverviewAxes=ov);
v.RenderDelay = 0;
v.RemoveOffset = false;
v.BuildEnvelope = false;                       % no envelope until section 6
v.setSource(rec);
v.setVisibleLanes(8);
v.setSpacing(1000);
v.setView(1.5 - 5 / Fs, 10 / Fs);           % 10 samples: one point per sample
tr = traceLines(ax);
[x, y] = lanePoints(tr, 3);
k = find(abs(x - 1.5) < 0.1 / Fs);
check(v.LastRender.bin == 1 && ~isempty(k) && abs(y(k) - (-2 + 2000 / 1000)) < 1e-6, ...
    'zoomed in, each sample is drawn at (row-1)/Fs: the spike at 1.5 s on lane 3 (centerd at -2)');
v.setView(0, 3);
b = v.LastRender.bin;
[x, y] = lanePoints(traceLines(ax), 3);
[~, iPk] = max(y);
check(b > 1 && x(iPk) <= 1.5 && x(iPk) > 1.5 - b / Fs && v.LastRender.read, ...
    'zoomed out, lanes are min / max per bin and the spike is drawn at its bin''s first sample');
v.setView(1, 0.5);
check(~v.LastRender.read && v.LastRender.bin < b, 'a zoom in draws again from the samples in memory, reading nothing');
r0 = v.LastRender;
v.setView(1.1, 0.5);
check(isequal(ax.XLim, [1.1 1.6]) && isequal(v.LastRender, r0), ...
    'a pan inside the margin moves the axes limits only (no draw)');
v.setView(2.2, 0.5);
check(v.TStart == 2.2 && ax.XLim(1) == 2.2 && ~isequal(v.LastRender, r0), 'a pan past the margin draws again');
v.setView(1.25, 0.5);
b0 = v.LastRender.bin;
v.setView(1.1875, 0.625);                   % one wheel notch out: the finer samples in memory still serve
[x, y] = lanePoints(traceLines(ax), 3);
[~, iPk] = max(y);
check(~v.LastRender.read && v.LastRender.bin == b0 && x(iPk) <= 1.5 && x(iPk) > 1.5 - b0 / Fs, ...
    'a small zoom out redraws from the finer samples in memory, each bin at its own time');
check(isequal(ax.YTickLabel(end), {'ch1'}) && numel(ax.YTick) == 8 && isequal(ax.YLim, [-7.5 0.5]), ...
    'lanes: first channel on top, their names as ticks');
v.setView(0, 3);
[~, y1] = lanePoints(traceLines(ax), 3);
v.scaleVoltage(2);
[~, y2] = lanePoints(traceLines(ax), 3);
check(v.Spacing == 500 && abs((max(y2) + 2) - 2 * (max(y1) + 2)) < 1e-6, 'scaleVoltage(2) doubles the traces about their lanes');
clipOff = ~v.ClipTraces && max(y2) > -2 + 0.5;   % off by default: the spike reaches into the lanes above
v.ClipTraces = true;
v.render();
[~, y3] = lanePoints(traceLines(ax), 3);
f2 = v.exportFigure();
yx = get(findall(f2, 'Tag', 'trace', 'DisplayName', 'ch3'), 'YData');
delete(f2);
check(clipOff && abs(max(y3) - (-1.5)) < 1e-9 && min(y3) >= -2.5 - 1e-9 ...
    && isnumeric(yx) && ~isempty(yx) && max(yx) <= -1.5 + 1e-9, ...
    'ClipTraces (off by default): each trace cut at its lane''s edges, half a lane either side; exportFigure as drawn');
v.ClipTraces = false;
v.RemoveOffset = true;
v.autoScale();
check(ismember(v.Spacing / 10 ^ floor(log10(v.Spacing)), [1 2 5]) && v.Spacing < 1000, ...
    'autoScale picks a round spacing from the signal in view (offsets removed)');
v.setVisibleLanes(4);
v.scrollLanes(10);
check(v.FirstLane == 5 && isequal(ax.YLim, [-7.5 -3.5]), 'lanes scroll, no further than the last');
v.setVisibleLanes(8);
v.Mode = "heatmap";
v.render();
im = findall(ax, 'Type', 'image');
check(strcmp(im.Visible, 'on') && size(im.CData, 1) == 8 && all(strcmp(get(traceLines(ax), 'Visible'), 'off')), ...
    'heatmap mode: one image row per lane, the trace lines hidden');
check(isequal(EphysTraceViewer.signedExtreme([-3 1; -2 -1], [1 2; 2 0.5]), [-3 2; 2 -1]), ...
    'signedExtreme: of each bin''s min and max, the one farther from zero (the max on a tie)');
v.Mode = "traces";
v.Shading = struct('intervals', {[0.1 0.2; 1.0 1.1; 2.9 3.0], [0.5 0.6]}, ...
    'color', {[0.95 0.6 0.1], [0.85 0.2 0.2]}, 'alpha', {0.15, 0.18});
v.setView(0, 1);
v.render();
p = findall(ax, 'Type', 'patch', 'Visible', 'on');
nFaces = arrayfun(@(h) size(h.XData, 2), p);
check(numel(p) == 2 && isequal(sort(nFaces(:)).', [1 2]), 'shading: one patch per set, one rectangle per period in the drawn span');

fprintf('\n== 3. spike layers ==\n');
units = struct('unitId', [7; 9], 'label', ["su007_x"; "mua009_x"], 'channel', [3; 5], ...
    'times', {{[0.5; 1.5; 2.0]; 1.2}}, 'templateWaveform', {{[0; -50; 20]; [0; -10; 5]}}, ...
    'templateTimeMs', [-0.05 0 0.05], 'templateUnits', "uV");
U = EphysTraceViewer.unitLayer(units);
check(isequal(U.t, [0.5; 1.2; 1.5; 2.0]) && isequal(double(U.g), [1; 2; 1; 1]) && isequal(U.labels, ["su007" "mua009"]), ...
    'unitLayer: every spike sorted by time with its unit; short unit labels');
v.RemoveOffset = false;
v.setSpacing(1000);
v.setLayers(U);
v.setView(0, 3);
[sx, sy] = tickPoints(ax);
t15 = abs(sx - 1.5) < 1e-9;
check(any(t15) && all(sy(t15) >= -2 + 0.15 - 1e-9 & sy(t15) <= -2 + 0.45 + 1e-9) && any(abs(sx - 1.2) < 1e-9), ...
    'ticks on the trace lane of the unit''s peak channel, in its top half');
tk = findall(ax, 'Tag', 'TickLines', 'Visible', 'on');
halo = findall(ax, 'Tag', 'TickHalo');
[~, iTk] = ismember(tk, ax.Children);
[~, iHalo] = ismember(halo, ax.Children);
[~, iTr] = ismember(traceLines(ax), ax.Children);
hx = halo.XData(:); hy = halo.YData(:);
check(~isempty(tk) && all([tk.LineWidth] == 2) && isscalar(halo) && halo.Visible == "on" && halo.LineWidth > 2 ...
    && isequal(sortrows([hx(~isnan(hx)), hy(~isnan(hy))]), sortrows([sx(~isnan(sx)), sy(~isnan(sy))])) ...
    && max(iTk) < iHalo && iHalo < min(iTr), ...
    'ticks are 2 points wide, in front of the traces, over a wider halo of every tick');
v.setLayerStyle("Sorted units", "waveforms");
v.setView(1.49, 0.02);
[sx, sy] = spikePoints(ax);
check(v.LastRender.styles == "waveforms" && any(abs(sy - (-2 + 2)) < 1e-6) && all(sx(~isnan(sx)) >= 1.5 + U.winMs(1) / 1e3 - 1 / Fs), ...
    'waveforms: the trace is recolored over the spike''s window (the spike''s own sample included)');
v.MaxWaveforms = 1;
v.setView(0, 3);
check(v.LastRender.styles == "ticks" && any(contains(v.LastRender.notes, "ticks shown")), ...
    'more spikes in view than MaxWaveforms: ticks, with a note');
v.MaxWaveforms = 4000;
v.setLayerStyle("Sorted units", "ticks", "raster");
v.setVisibleLanes(nCh + 2);
v.setView(0, 3);
check(v.NumLanes == nCh + 2 && any(strcmp(ax.YTickLabel, 'su007')), 'raster placement: one lane per unit after the traces, named by unit');
v.setLayerStyle("Sorted units", "waveforms", "raster");
v.setView(1.49, 0.02);
[sx, sy] = spikePoints(ax);
% Templates of peak 50 and 10 uV: twice their median, rounded up, is 100 uV.
check(v.Spacing == 1000 && v.RasterSpacing == 100 && v.LastRender.styles == "waveforms" ...
    && any(abs(sx - 1.5) < 1e-9 & abs(sy - (-nCh - 50 / 100)) < 1e-9) ...
    && any(contains(v.LastRender.notes, "100 uV between lanes")), ...
    'waveforms on their own lanes: a uV template on the own lanes'' scale (RasterSpacing), not the traces'' Spacing');
v.scaleVoltage(2);
check(v.RasterSpacing == 50 && v.Spacing == 500, 'scaleVoltage scales the own lanes'' waveforms with the traces');
v.setSpacing(1000);
v.setSource(L);
v.setLayerStyle("Sorted units", "ticks", "channels");
v.setView(0, 3);
[sx, sy] = tickPoints(ax);
t15 = abs(sx - 1.5) < 1e-9;
check(any(t15) && all(sy(t15) >= -5 + 0.15 - 1e-9 & sy(t15) <= -5 + 0.45 + 1e-9), ...
    'on a signal whose columns are reordered, a unit lands on the lane of its recording channel');
det = struct('ts', {{[], [], [0.7; 1.5]}}, 'wf', {{[], [], single([0 -80 30; 0 -60 20])}}, ...
    'channels', [1 2 3], 'channelNames', ["A-0" "A-1" "A-2"], ...
    'info', struct('windowMs', [-0.05 0.05], 'waveformTimeMs', [-0.05 0 0.05]));
D = EphysTraceViewer.detectedLayer(det);
v.setSource([]);
v.Duration = 3;
v.setLayers(D);
v.setLayerStyle("Detected spikes", "waveforms", "raster");
v.setVisibleLanes(8);
v.setView(1.4999, 0.0002);
[sx, sy] = spikePoints(ax);
% Snippet peaks 80 and 60 uV: twice their median, rounded up, is 200 uV.
check(v.NumLanes == 3 && v.LastRender.styles == "waveforms" && any(abs(sx - (1.5 - 0.05e-3)) < 1e-9) ...
    && v.RasterSpacing == 200 && any(abs(sy - (-2 - 60 / 200)) < 1e-9), ...
    'spikes only: one lane per channel, the stored waveforms drawn at their spike times on the own lanes'' scale');

fprintf('\n== 4. limits and input ==\n');
v.setSource(rec);
v.setLayers([]);
v.MaxReadSamples = nCh * Fs * 1;               % one second of every channel
v.setView(0, 3);
check(abs(v.TWidth - 1) < 1e-9, 'a view wider than MaxReadSamples lets one draw read is narrowed');
v.MaxReadSamples = 2^27;
v.setView(1, 1);
v.handleScroll(-1, string.empty, 1.5);
check(abs(v.TWidth - 0.8) < 1e-9 && abs(v.TStart - 1.1) < 1e-9, 'the wheel zooms time about the pointer');
s0 = v.Spacing;
v.handleScroll(1, "control", 1.5);
check(abs(v.Spacing - s0 * 1.25) < 1e-9, 'Ctrl+wheel scales the voltage');
tf = v.handleKey("rightarrow", string.empty);
check(tf && abs(v.TStart - 1.3) < 1e-9, 'right arrow pans a quarter window');
v.handleKey("home", string.empty);
check(v.TStart == 0 && ~v.handleKey("q", string.empty), 'Home goes to the start; other keys are not taken');
v.handleKey("n", string.empty);
tN = v.TStart;
v.handleKey("p", string.empty);
check(abs(tN - 0.8) < 1e-9 && v.TStart == 0 && ~v.handleKey("n", "control") && v.TStart == 0, ...
    'N / P step a window, as Page Down / Up; Ctrl+N is left to the menus');
fig.CurrentPoint = [500 300];
w0 = ax.InnerPosition(3);
v.beginDrag([500 300]);
v.dragTo([400 300]);
moved = v.endDrag();
check(moved && abs(v.TStart - 100 * 0.8 / w0) < 1e-9,'a drag to the left pans later in time by the pixels moved');
v.seekOverview(2);
vb = findall(ov, 'Tag', 'OverviewView');
check(abs(v.TStart + v.TWidth / 2 - 2) < 1e-9 && isscalar(vb) && abs(mean(vb.XData) - 2) < 1e-9 ...
    && isequal(ov.XLim, [0 v.TotalDuration]), ...
    'the overview centers the view on a time, and its strip boxes the view on the whole recording');

% The strip itself (EphysTraceOverview), as the app's Artifacts tab draws one of its own.
sax = uiaxes(fig, 'Position', [60 85 900 30]);
so = EphysTraceOverview(sax, Caption="strip");
so.setDuration(10);
so.setShading(struct('intervals', {[1 1.001; 4 5], zeros(0, 2)}, 'color', {[1 0 0], [0 0 1]}));
so.setView(2, 0.001);
red = findall(sax, 'Tag', 'OverviewShade', 'FaceColor', [1 0 0]);
sbox = findall(sax, 'Tag', 'OverviewView');
ssig = findall(sax, 'Tag', 'OverviewSignal');
scap = findall(sax, 'Tag', 'OverviewCaption');
check(isequal(sax.XLim, [0 10]) && numel(findall(sax, 'Tag', 'OverviewShade')) == 2 && isscalar(red) ...
    && size(red.XData, 2) == 2 && abs(red.XData(2, 1) - (1 + 10 / 1500)) < 1e-12 && red.XData(2, 2) == 5 ...
    && abs(diff(sbox.XData(1:2)) - 10 / 250) < 1e-12 && abs(mean(sbox.XData) - 2.0005) < 1e-12 ...
    && so.Caption == "strip" && strcmp(ssig.Visible, 'off'), ...
    'EphysTraceOverview: each set of periods in its color (a short one a pixel wide), a box on the view (at least 0.4% wide), no signal without an envelope');
so.setView([]);
so.Caption = "another";
check(strcmp(sbox.Visible, 'off') && isempty(so.View) && string(scap.String) == "another", ...
    'setView([]) hides the box; the caption can change');
sfr = findall(sax, 'Tag', 'OverviewFrame');
check(numel(sfr) == 2 && isequal(sortrows(vertcat(sfr.XData)), [0 10; 10 10]), ...
    'the strip''s frame follows its duration: the top edge over its whole width, the right edge at the recording''s end');
rateOn = @() findall(sax, 'Tag', 'OverviewRate', 'Visible', 'on');
so.setRate(struct('x', [0 5 10], 'y', [0.1 0.9 0.2]));
r1 = rateOn();
check(isscalar(r1) && isequal(r1.Color, [0.35 0.35 0.35]) && isequal(r1.YData, [0.1 0.9 0.2]) && string(r1.DisplayName) == "" ...
    && strcmp(r1.HitTest, 'off') && strcmp(r1.PickableParts, 'none'), ...
    'setRate with one line and no color: one dark gray line, as the spike density was drawn');
so.setRate(struct('x', {[0 10], [0 5 10]}, 'y', {[0.2 0.4], [0.9 0.1 0.3]}, ...
    'color', {[0.7 0.1 0.1], [0 0.55 0.5]}, 'name', {"removed", "component 2"}));
r2 = rateOn();
red2 = findall(sax, 'Tag', 'OverviewRate', 'DisplayName', 'removed');
teal2 = findall(sax, 'Tag', 'OverviewRate', 'DisplayName', 'component 2');
kids = sax.Children;
below = @(h) find(kids == h) > find(kids == sbox) && all(find(kids == h) > arrayfun(@(p) find(kids == p), ...
    reshape(findall(sax, 'Tag', 'OverviewShade'), 1, [])));
check(numel(r2) == 2 && isscalar(red2) && isscalar(teal2) && isequal(red2.Color, [0.7 0.1 0.1]) ...
    && isequal(teal2.Color, [0 0.55 0.5]) && isequal(teal2.YData, [0.9 0.1 0.3]) && below(red2) && below(teal2), ...
    'setRate with two lines: each in its color and named, both under the view box and the shading');
so.setRate([]);
check(isempty(rateOn()) && numel(findall(sax, 'Tag', 'OverviewRate')) == 2, 'setRate([]) hides the lines (kept for the next call)');
so.setRate(struct('x', [0 10], 'y', [0.5 0.5]));
r3 = rateOn();
check(isscalar(r3) && isequal(r3.Color, [0.35 0.35 0.35]) && string(r3.DisplayName) == "", ...
    'one line again: gray, the other hidden');
check(so.columns() == max(100, round(sax.InnerPosition(3))), 'columns: the strip''s width in pixel columns');
delete(sax);
check(~isvalid(so), 'the strip goes with its axes');

fprintf('\n== 5. events ==\n');
% TTL1 turns on at the spike's row: 0-based sample sp is row sp+1, at
% (sp+1)/Fs on the events' clock; it stays on through row 1.6*Fs.
ev = struct('TTL1', [(sp + 1) / Fs, 1.6; 2.0, 2.1], 'Stim', zeros(0, 2));
E = EphysTraceViewer.eventLines(ev, Fs);
check(isequal([E.name], ["TTL1" "Stim"]) && abs(E(1).on(1) - 1.5) < 1e-12 && E(1).off(1) == 1.6 ...
    && isempty(E(2).on) && all([E.show]), ...
    'eventLines: an onset at row/Fs moves to the trace clock, (row-1)/Fs; the offset is the first row after the last on row');
v.setSource(rec);
v.setVisibleLanes(8);
v.RemoveOffset = false;
v.setSpacing(1000);
v.setEvents(E);
v.EventOverlay = true;
v.EventStrip = false;
v.setView(1.5 - 5 / Fs, 10 / Fs);
[x, y] = lanePoints(traceLines(ax), 3);
[~, iPk] = max(y);
[mx, my, ms] = eventPoints(ax);
on = ms == "-";
check(any(on) && all(abs(mx(on) - 1.5) < 1e-12) && abs(x(iPk) - 1.5) < 1e-12 ...
    && min(my(on)) == ax.YLim(1) && max(my(on)) == 0.5 && ax.YLim(2) == 0.5, ...
    'over the traces: the onset marker sits on the spike''s own sample, across the lanes, and adds no rows');
v.setView(0, 3);
[mx, ~, ms] = eventPoints(ax);
on = sort(unique(mx(ms == "-"))).';
check(numel(on) == 2 && all(abs(on - [1.5, 2.0 - 1 / Fs]) < 1e-12) && isequal(sort(unique(mx(ms == ":"))).', [1.6 2.1]), ...
    'onsets solid, offsets dotted');
v.EventOverlay = false;
v.EventStrip = true;
v.render();
pp = ax.InnerPosition;
rowPx = (ax.YLim(2) - 0.5) / diff(ax.YLim) * pp(4) / 2;
[mx, my, ms] = eventPoints(ax);
hiY = max(my);
check(all(ms == "-") && abs(rowPx - v.EventRowPixels) < 0.5 && isequal(ax.YTickLabel(end - 1:end), {'Stim'; 'TTL1'}) ...
    && all(my > 0.5) && any(abs(mx - 1.5) < 1e-12 & my == hiY) && any(abs(mx - 1.6) < 1e-12 & my == hiY) ...
    && ~any(mx > 1.6 & mx < 1.99 & my == hiY), ...
    'above the traces: a TTL row per line (EventRowPixels tall, TTL1 on top), high from onset to offset');
v.setEventShow([true false]);
v.render();
check(ax.YTickLabel{end} == "TTL1" && ~any(strcmp(ax.YTickLabel, 'Stim')), 'a line not shown takes no row');
v.EventStrip = false;
v.render();
check(isempty(eventPoints(ax)) && ax.YLim(2) == 0.5, 'events off: nothing drawn, no rows');
on1 = E(1).on;   % TTL1: 1.5 and 2.0 - 1/Fs
v.setView(0, 0.4);
[t1, k1, n1] = v.jumpToEvent("TTL1", 1);
s1 = v.TStart;
[t2, k2] = v.jumpToEvent("TTL1", 1);
s2 = v.TStart;
[t3, k3] = v.jumpToEvent("TTL1", 1);
check(t1 == on1(1) && k1 == 1 && n1 == 2 && abs(s1 - (on1(1) - 0.1)) < 1e-12 ...
    && t2 == on1(2) && k2 == 2 && abs(s2 - (on1(2) - 0.1)) < 1e-12 && isempty(t3) && isempty(k3) && v.TStart == s2 ...
    && v.EventJump.index == 2 && v.TWidth == 0.4, ...
    'jumpToEvent: each next onset a quarter into the window, the width kept; past the last one the view stays');
[t4, k4] = v.jumpToEvent("TTL1", -1);
[t5, ~, n5] = v.jumpToEvent("Stim", 1);
check(t4 == on1(1) && k4 == 1 && abs(v.TStart - (on1(1) - 0.1)) < 1e-12 && isempty(t5) && n5 == 0 ...
    && isempty(v.jumpToEvent("nope", 1)), 'jumpToEvent: back to the previous onset; a line with no onsets, or no such line, stays');
v.setView(0, 3);   % the whole recording: every jump is held at the start
[t6, k6] = v.jumpToEvent("TTL1", 1);
[t7, k7] = v.jumpToEvent("TTL1", 1);
[t8, k8] = v.jumpToEvent("TTL1", -1);
check(t6 == on1(1) && k6 == 1 && t7 == on1(2) && k7 == 2 && t8 == on1(1) && k8 == 1 && v.TStart == 0, ...
    'a view held at the recording''s edge still steps one onset at a time, from the onset last jumped to');
v.setEvents(E);
check(isempty(v.EventJump), 'new events forget the last jump');

fprintf('\n== 5b. unit footprints, SVG export ==\n');
% Unit 1 (peak channel 3): peak to peak 70 on ch3, 25 on ch2 (above 25%),
% 15 on ch4 (below). Unit 2: ch5 only.
units2 = units;
units2.templateFull = zeros(3, nCh, 2);
units2.templateFull(:, 3, 1) = [0; -50; 20];
units2.templateFull(:, 2, 1) = [0; -20; 5];
units2.templateFull(:, 4, 1) = [0; -10; 5];
units2.templateFull(:, 5, 2) = [0; -10; 5];
units2.channelMap = (1:nCh).';
U2 = EphysTraceViewer.unitLayer(units2);
check(isequal(U2.footprint, {[3 2], 5}) && isequal(U.footprint, {3, 5}), ...
    'unitLayer: a unit''s footprint is its peak channel, then those its template reaches at 25% of the peak to peak (just the peak channel without templateFull)');
v.setSource(rec);
v.setVisibleLanes(8);
v.RemoveOffset = false;
v.setSpacing(1000);
v.setLayers(U2);
v.setLayerStyle("Sorted units", "waveforms");
v.EventOverlay = true;
v.EventStrip = true;
v.Shading = struct('intervals', {[1.495 1.5]}, 'color', {[0.95 0.6 0.1]}, 'alpha', {0.15});
v.setView(1.49, 0.02);
[~, sy] = spikePoints(ax);
check(any(abs(sy) < 1e-6) && ~any(sy > -1.5 & sy < -0.5), 'without UnitFootprint only the peak channel''s lane is recolored');
v.UnitFootprint = true;
v.render();
[sx, sy] = spikePoints(ax);
on2 = sy > -1.5 & sy < -0.5;
check(any(abs(sy) < 1e-6) && any(on2) && ~any(sy > -3.5 & sy < -2.5) ...
    && all(sx(on2) >= 1.5 + U2.winMs(1) / 1e3 - 1 / Fs & sx(on2) <= 1.5 + U2.winMs(2) / 1e3 + 1 / Fs), ...
    'UnitFootprint: the spike is recolored on every lane of the unit''s footprint (ch3, ch2), not beyond it (ch4)');
f2 = v.exportFigure();
ex = findall(f2, 'Type', 'axes');
tr = findall(ex, 'Tag', 'trace');
uw = findall(ex, 'Tag', 'units:waveforms');
allX = [tr.XData, uw.XData];
allX = allX(~isnan(allX));
[~, iU] = ismember(uw, ex.Children);
[~, iT] = ismember(tr, ex.Children);
check(isscalar(ex) && numel(tr) == nCh && isequal(sort(string(get(tr, 'DisplayName'))), sort("ch" + (1:nCh)).') ...
    && isscalar(uw) && uw.DisplayName == "su007" && numel(uw.YData(uw.YData > -1.5 & uw.YData < -0.5)) > 0 ...
    && max(iU) < min(iT) && isempty(findall(ex, 'Type', 'patch')) ...
    && ~isempty(findall(ex, 'Tag', 'EventMarks')) && ~isempty(findall(ex, 'Tag', 'EventTraces')) ...
    && isequal(ex.XLim, ax.XLim) && isequal(ex.YTickLabel, ax.YTickLabel) ...
    && all(allX >= ax.XLim(1) - 1e-12 & allX <= ax.XLim(2) + 1e-12), ...
    'exportFigure: a line per lane, the unit''s spikes (every footprint lane) on top, the events; no shading; cut at the window');
delete(f2);
U3 = EphysTraceViewer.unitLayer(units2, Palette=[0 0.45 0.74]);   % both units in one color
v.setLayers(U3);
v.setView(0, 3);
f2 = v.exportFigure();
ut = findall(f2, 'Tag', 'units:ticks');
check(numel(findall(ax, 'Tag', 'TickLines', 'Visible', 'on')) == 1 && numel(ut) == 2 ...
    && isequal(sort(string(get(ut, 'DisplayName'))), ["mua009"; "su007"]), ...
    'units sharing a color are one line on screen but one line each in the export');
delete(f2);
svg = string(fullfile(root, "view"));
out = v.exportSVG(svg);
txt = fileread(out);
check(out == svg + ".svg" && isfile(out) && contains(txt, "<svg") && count(txt, "<polyline") >= nCh + 2 ...
    && ~contains(txt, "<image"), ...
    'exportSVG writes the view as an SVG of vectors (".svg" added)');
v.UnitFootprint = false;
v.Shading = struct('intervals', {}, 'color', {}, 'alpha', {});
v.EventOverlay = false;
v.EventStrip = false;

fprintf('\n== 6. envelope: views wider than one read ==\n');
B = EphysTraceEnvelope.blockSizes(30000 * 7200, 64);       % 2 h of 64 channels at 30 kHz
check(isequal(B, 1024 * 4 .^ (0:3)) && ceil(30000 * 7200 / B(end)) <= 4096, ...
    'blockSizes: 2 h of 64 channels at 30 kHz: level 1 of 1024 samples (at most 2^24 blocks x channels), each level 4x coarser, the last of at most 4096 blocks');
check(isequal(EphysTraceEnvelope.blockSizes(nS, nCh), 16), 'a short source: blocks of 16 samples, so level 1 has at least 2048 blocks');
check(EphysTraceEnvelope.fileFor(bin) == fullfile(folder, name + "_envelope_bin.dat") ...
    && EphysTraceEnvelope.fileFor(rec) == fullfile(folder, name + "_envelope_recording.dat") ...
    && EphysTraceEnvelope.fileFor(L) == fullfile(folder, name + "_envelope_LFP.dat"), ...
    'one cache file per source, next to the dataset''s outputs');
eb = EphysTraceEnvelope(bin, Blocks=[16 64 256]);
check(eb.State == "missing" && isequal(eb.NumBlocks, ceil(nS ./ [16 64 256])), 'no cache file yet: the envelope is missing');
eb.build();
check(eb.State == "ready" && isfile(eb.File) && isempty(dir(eb.File + ".*.partial")), ...
    'build() writes the cache file (the partial file renamed)');
Xall = bin.read(0, nS);
same = true;
for lev = 1:3
    [m1, x1] = eb.read(lev, 0, eb.NumBlocks(lev), 1:nCh);
    [m2, x2] = EphysTraceSource.binMinMax(Xall, eb.Blocks(lev));
    same = same && isequal(size(m1), size(m2)) && max(abs(m1 - m2), [], 'all') < 1e-3 ...
        && max(abs(x1 - x2), [], 'all') < 1e-3;
end
[m1, x1] = eb.read(2, 10, 5, [2 5]);
[m2, x2] = EphysTraceSource.binMinMax(Xall(:, [2 5]), 64);
check(same && max(abs(m1 - m2(11:15, :)), [], 'all') < 1e-3 && max(abs(x1 - x2(11:15, :)), [], 'all') < 1e-3, ...
    'every level''s min / max equal those of the full-rate samples, block by block (the short last block too); a window of a level reads alone');
er = EphysTraceEnvelope(rec, Blocks=[16 64]);
er.build();
[m1, x1] = er.read(2, 0, er.NumBlocks(2), 1:nCh);
[m2, x2] = EphysTraceSource.binMinMax(rec.read(0, nS), 64);
check(isequal(m1, m2) && isequal(x1, x2), 'the recording''s envelope is exactly the min / max of what it reads');
check(EphysTraceEnvelope(rec, Blocks=[16 64]).State == "ready" && EphysTraceEnvelope(rec, Blocks=[16 64 256]).State == "missing", ...
    'the cache is found again, and other block sizes do not match its fingerprint');
aBack = d.ArtifactConfig;
aLn = EphysDataset.normalizeArtifactConfig(aBack);
aLn.LineNoise.Enabled = true;
d.ArtifactConfig = aLn;
lnFile = EphysTraceEnvelope.fileFor(rec);
rawFile = EphysTraceEnvelope.fileFor(EphysTraceSource.recording(d, Reference="none"));
aLn.Reference = "car";
d.ArtifactConfig = aLn;
lnCarFile = EphysTraceEnvelope.fileFor(rec);
d.ArtifactConfig = aBack;
check(lnFile == fullfile(folder, name + "_envelope_recording_ln.dat") ...
    && lnCarFile == fullfile(folder, name + "_envelope_recording_ln_car.dat") ...
    && rawFile == fullfile(folder, name + "_envelope_recording.dat"), ...
    'the recording with its line noise removed has a cache file of its own, apart from the recording as stored');
shared = fullfile(root, "shared_recording.dat");   % two envelopes of the recording that take the same file
e1 = EphysTraceEnvelope(rec, Blocks=[16 64], File=shared);
e1.build();
wasReady = e1.isReady();
e2 = EphysTraceEnvelope(rec, Blocks=[16 64 256], File=shared);
e2.build();                                   % writes over it
raw2 = raw;
raw2(101:200, 2) = 4000;                      % a new stretch in the .bin, written again
fid = fopen(d.BinFile, 'w');
fwrite(fid, int16(double(raw2) * scale).', 'int16');
fclose(fid);
setFileModifiedTime(d.BinFile, datetime('now') + seconds(10));
pause(1.05);                                  % isReady looks at the .bin at most once a second
eb2 = EphysTraceEnvelope(bin, Blocks=[16 64 256]);
check(~eb.isReady() && eb.State == "stale" && eb2.State == "missing", ...
    'a .bin written again: its envelope goes stale and the cache file no longer matches (never shown)');
check(wasReady && ~e1.isReady() && e1.State == "stale" && e2.isReady(), ...
    'a cache file another envelope was written over: the recording''s old one goes stale (never read from it), the new one is ready');
eb2.build();
[~, x1] = eb2.read(1, 6, 1, 2);
check(eb2.State == "ready" && abs(x1 - 4000) < 1e-3, 'it is built again from what the .bin holds now');

% In the background: on a thread (the recording), on a timer (a signal); cancel.
nDone = 0;
eg = EphysTraceEnvelope(rec, Blocks=[16 64], File=fullfile(root, "bg_recording.dat"));
eg.DoneFcn = @(e) countDone();
eg.start();
check(eg.State == "building" && eg.OnThreads, 'start() builds the recording''s envelope on a thread of backgroundPool');
waitUntil(@() eg.State ~= "building", 120);
[m1, x1] = eg.read(2, 0, eg.NumBlocks(2), 1:nCh);
[m2, x2] = er.read(2, 0, er.NumBlocks(2), 1:nCh);
check(eg.State == "ready" && nDone == 1 && isequal(m1, m2) && isequal(x1, x2), ...
    'the background build ends ready (DoneFcn once) with the same blocks as build()');
delete(er.File);                              % as Clean up's "envelope" kind would
pause(1.05);                                  % isReady looks at the cache file at most once a second
check(~er.isReady() && er.State == "stale", ...
    'a cache file removed: even the recording''s envelope goes stale (built again, never read)');
et = EphysTraceEnvelope(L, Blocks=[4 16]);
et.start();
check(et.State == "building" && ~et.OnThreads, 'a -v7.3 signal (h5read does not run on a thread) builds on a timer');
waitUntil(@() et.State ~= "building", 60);
[m1, x1] = et.read(2, 0, et.NumBlocks(2), 1:nCh);
[m2, x2] = EphysTraceSource.binMinMax(L.read(0, L.NumSamples), 16);
check(et.State == "ready" && isequal(m1, m2) && isequal(x1, x2), 'the timer build gives the min / max of the signal');
ec = EphysTraceEnvelope(rec, Blocks=[16 64], File=fullfile(root, "cancel_recording.dat"), UseThreads=false);
ec.start();
ec.cancel();
pause(0.2);
check(ec.State == "missing" && ec.Message == "canceled" && isempty(dir(fullfile(root, "cancel_recording.dat*"))), ...
    'cancel stops a build and deletes its partial file');
blocker = fullfile(root, "blocker.txt");      % a file where the folder should be: it cannot be made
writelines("x", blocker);
nDone = 0;
ef = EphysTraceEnvelope(rec, Blocks=[16 64], File=fullfile(blocker, "sub", "x.dat"));
ef.DoneFcn = @(e) countDone();
idStart = errorId(@() ef.start());
check(idStart == "" && ef.State == "failed" && ef.Message ~= "" && nDone == 1, ...
    'start() with a folder that cannot be made: no error, State "failed" with why (DoneFcn once)');

% The viewer: a whole-recording view from the envelope, the overview's signal.
v.setLayers([]);
v.setEvents([]);
v.Shading = struct('intervals', {}, 'color', {}, 'alpha', {});
v.RemoveOffset = false;
v.MaxReadSamples = nCh * muaFs * 0.5;         % one full-rate read of the MUA: at most 0.5 s
v.setSource(M);
v.setView(0, 3);
check(abs(v.TWidth - 0.5) < 1e-9 && v.maxWidth() == 0.5 && any(contains(v.LastRender.notes, "no envelope")) ...
    && v.envelopeNote() == "", 'BuildEnvelope off and no cache file: the view stays within one read, and says why');
nEnv = 0;
v.EnvelopeChangedFcn = @(~) countEnvelope();
v.BuildEnvelope = true;
v.setSource(M);
check(v.Envelope.State == "building" && startsWith(v.envelopeNote(), "building the envelope of MUA"), ...
    'BuildEnvelope on: the envelope is built in the background, and envelopeNote says so');
waitUntil(@() v.Envelope.State ~= "building", 60);
hs = findall(ov, 'Tag', 'OverviewSignal');
check(v.Envelope.State == "ready" && nEnv >= 1 && v.envelopeNote() == "" && v.maxWidth() == M.Duration ...
    && isscalar(hs) && strcmp(hs.Visible, 'on') && numel(hs.XData) > 100 && hs.XData(1) == 0 && max(hs.XData) < 3 ...
    && all(hs.YData >= 0.02 & hs.YData <= 0.98), ...
    'once built, EnvelopeChangedFcn heard it, views may span the recording, and the overview strip draws the signal');
v.BuildEnvelope = false;
eDef = EphysTraceEnvelope(rec);
eDef.build();
v.MaxReadSamples = nCh * Fs * 0.5;            % of the recording: at most 0.5 s
v.setSource(rec);
v.setVisibleLanes(8);
v.setSpacing(1000);
movefile(fullfile(folder, 'data.bin'), fullfile(folder, 'data.away'));   % nothing can be read at full rate
v.setView(0, 3);
movefile(fullfile(folder, 'data.away'), fullfile(folder, 'data.bin'));
[x, y] = lanePoints(traceLines(ax), 3);
[~, iPk] = max(y);
R = v.LastRender;
check(abs(v.TWidth - 3) < 1e-9 && R.error == "" && R.level == 1 && ~R.read && R.bin > 1 ...
    && any(contains(R.notes, "drawn from the envelope")), ...
    'with its envelope built, the whole recording is drawn from it, without a full-rate read');
check(abs(max(y) - (-2 + 2000 / 1000)) < 1e-6 && x(iPk) <= 1.5 && x(iPk) > 1.5 - R.bin / Fs, ...
    'the spike is in its block, drawn at the block''s first sample');
v.Filter = struct('type', "highpass", 'cutoff', 300, 'order', 4);
v.setView(0, 3);
check(abs(v.TWidth - 0.5) < 1e-9 && v.LastRender.level == 0 && any(contains(v.LastRender.notes, "display filter")), ...
    'a display filter keeps the view within one full-rate read, and says so');
v.Filter = struct('type', "", 'cutoff', [], 'order', 4);
v.setSource([]);
check(isempty(v.Envelope), 'no source, no envelope');

fprintf('\n== 6b. shank labels ==\n');
v.setSource(rec);
v.setVisibleLanes(8);
shk = [1 1 1 2 2 NaN 1 2];
two = [0 0 1; 0 0.5 0];
shkColors = repmat([0.5 0.5 0.5], 8, 1);
shkColors(~isnan(shk), :) = two(shk(~isnan(shk)), :);
v.setChannels(1:8, [], [], shk, shkColors);
v.setView(1, 0.5);
lb = flipud(findall(ax, 'Tag', 'shankLabel'));
br = findall(ax, 'Tag', 'shankBar');
yB = sortrows(cell2mat(arrayfun(@(h) [h.Position(2), h.Position(2) + h.Position(4)], br, 'UniformOutput', false)), 'descend');
lbY = arrayfun(@(h) h.Position(2), lb);
[lbTxt, iL] = sort(string({lb.String}));
check(isequal(lbTxt, ["Shank 1" "Shank 2"]) && isequal(lbY(iL).', [-1 -3.5]) && isequal(lb(iL(2)).Color, two(2, :)), ...
    'one label per shank, in its color, at the middle of its longest run of lanes');
check(isequal(size(yB), [4 2]) && max(abs(yB - [-2.42 0.42; -4.42 -2.58; -6.42 -5.58; -7.42 -6.58]), [], 'all') < 1e-9, ...
    'a bar spans each run of lanes on one shank; a channel on none has no bar');
v.setView(1.1, 0.5);                           % inside the margin: limits only
check(all(arrayfun(@(h) abs(h.Position(1) - 1.1) < 1e-9, br)) && all(arrayfun(@(h) h.Position(1) > 1.1 && h.Position(1) < 1.12, lb)), ...
    'the bars and labels stay at the left edge as the view pans');
f2 = v.exportFigure();
check(numel(findall(f2, 'Tag', 'shankLabel')) == 2 && numel(findall(f2, 'Tag', 'shankBar')) == 4, 'exportFigure draws them too');
delete(f2);
v.setVisibleLanes(3);
v.setFirstLane(4);
lb = findall(ax, 'Tag', 'shankLabel');
check(isscalar(lb) && string(lb.String) == "Shank 2" && lb.Position(2) == -3.5, 'scrolled, only the shanks of the lanes shown are labeled');
none = true;
for n = [8 1]                                  % as the app gives a dataset without a probe
    v.setChannels(1:n, [], [], NaN(1, n), repmat([0.5 0.5 0.5], n, 1));
    v.render();
    none = none && isempty(findall(ax, '-regexp', 'Tag', '^shank'));
end
check(none, 'lanes on no shank (no probe) have no bars or labels');
v.setChannels(1:8, [], [], shk, shkColors);
v.render();
had = ~isempty(findall(ax, 'Tag', 'shankLabel'));
v.setChannels(1:8);
v.render();
check(had && isempty(findall(ax, '-regexp', 'Tag', '^shank')), 'without shanks there are no bars or labels');
v.setFirstLane(1);
v.setSource([]);

fprintf('\n== 7. the CSD ==\n');
% Two 16-channel recordings on a two-shank probe (8 sites a shank), their CSD written by toMat
% (iCSD: no Python): "sites" in a -v7.3 file beside an LFP, "step" in a -v7 file.
v.MaxReadSamples = 2^27;
v.BuildEnvelope = false;
nCsd = 16; FsC = 10000; nSC = 3 * FsC;
probeC = makeSyntheticProbe(nCsd);
probeFile = fullfile(root, 'probe16.json');
writeJsonFile(probeFile, probeC);
dsSites = csdDataset(root, "csdSites_260101_120000", nCsd, FsC, nSC, probeC, probeFile);
dsStep  = csdDataset(root, "csdStep_260101_120000", nCsd, FsC, nSC, probeC, probeFile);
dsSites.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', ["LFP" "CSD"], ...
    'csd', struct('Method', "spline", 'Grid', "sites")));
dsStep.toMat(SeparateFiles=true, MatVersion="-v7", SignalOptions=struct('dataTypeOut', "CSD", ...
    'csd', struct('Method', "spline", 'Grid', "step", 'StepUm', 10)));
fSites = dsSites.outputs().signalFile("CSD");
fStep = dsStep.outputs().signalFile("CSD");
[sS, skipS] = EphysTraceSource.forDataset(dsSites);
[sT, skipT] = EphysTraceSource.forDataset(dsStep);
check(isequal([sS.Name], ["Recording" "LFP" "CSD"]) && isequal([sT.Name], ["Recording" "CSD"]) ...
    && isempty(skipS) && isempty(skipT) && isequal([sS(3).Kind sT(2).Kind], ["signal" "signal"]), ...
    'a dataset''s sources: its CSD file (DatasetOutputs.signalFile) is a source beside the other signals');
C = sS(3); C0 = sT(2);
IS = load(fSites); IT = load(fStep);
nPS = numel(IS.info.CSD.labels);
check(C.Fs == IS.info.CSD.Fs && C.NumSamples == size(IS.Y.CSD, 1) && C.NumSamples == IS.info.CSD.nSamples ...
    && C.NumChannels == nPS && nPS == 16 && C.Units == "uA/mm^3" && C.File == string(fSites), ...
    'the CSD source: its own rate and sample count, one column per point, in uA/mm^3 (a -v7.3 file, "sites" grid)');
check(isequal(C.ChannelNames, string(IS.info.CSD.labels(:)).') && numel(unique(C.ChannelNames)) == nPS, ...
    'its lanes are named by the CSD''s own labels (info.CSD.labels), not the amplifier''s');
pS = IS.info.CSD.points;
check(isequal(C.RecordingChannels, double(pS.channel(:)).') && all(isfinite(C.RecordingChannels)) ...
    && isequal(C.Geometry.shank, double(pS.shank(:)).') && isequal(C.Geometry.y_um, double(pS.y_um(:)).') ...
    && isequal(C.Geometry.x_um, double(pS.x_um(:)).') && isequal(C.Geometry.depth_mm, double(pS.depth_mm(:)).') ...
    && isequal(sort(unique(C.Geometry.shank)), [0 1]), ...
    '"sites" grid: the recording channel under each point, and the points'' own shank / place (Geometry)');
check(isequal(C.read(1000, 7), IS.Y.CSD(1001:1007, :)) && isa(C.read(0, 5), 'single') && C.stamp().hdf5 ...
    && contains(C.Note, "uA/mm^3") && contains(C.Note, "spline iCSD") && contains(C.Note, "at the electrode sites"), ...
    'a -v7.3 CSD reads a window of rows (h5read) in its unit, and says what it is');
nPT = numel(IT.info.CSD.labels);
pT = IT.info.CSD.points;
check(C0.Fs == IT.info.CSD.Fs && C0.NumSamples == size(IT.Y.CSD, 1) && C0.NumChannels == nPT && nPT > 16 ...
    && C0.Units == "uA/mm^3" && all(isnan(C0.RecordingChannels)) && numel(C0.RecordingChannels) == nPT ...
    && isequal(C0.ChannelNames, string(IT.info.CSD.labels(:)).') && numel(unique(C0.ChannelNames)) == nPT, ...
    '"step" grid in a -v7 file: its own rate, sample count and labels; no recording channel under any point');
check(isequal(C0.Geometry.shank, double(pT.shank(:)).') && isequal(C0.Geometry.y_um, double(pT.y_um(:)).') ...
    && all(isfinite(C0.Geometry.x_um)) && all(diff(C0.Geometry.y_um(C0.Geometry.shank == 0)) < 0) ...
    && isequal(C0.read(10, 3), IT.Y.CSD(11:13, :)) && ~C0.stamp().hdf5 && contains(C0.Note, "every 10 um"), ...
    'its points still have a shank and a place (top of the shank first); a -v7 CSD is loaded and indexed');
% Columns that used different steps: shank 0 at 25 um pitch, shank 1 at 10 um; the request is 20 um, so the
% columns used 20 and 10 (the smaller of the request and the column's spacing). The note says what was used.
probeMix = probeC;
probeMix.yc(9:16) = (0:7) * 10;
probeMixFile = fullfile(root, 'probe16_mix.json');
writeJsonFile(probeMixFile, probeMix);
dsMix = csdDataset(root, "csdMix_260101_120000", nCsd, FsC, nSC, probeMix, probeMixFile);
dsMix.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', "CSD", ...
    'csd', struct('Method', "spline", 'Grid', "step", 'StepUm', 20)));
IM = load(dsMix.outputs().signalFile("CSD"), 'info');
CM = EphysTraceSource.signal(dsMix.outputs().signalFile("CSD"), "CSD", Dataset=dsMix);
check(isequal(sort(unique([IM.info.CSD.columns.step_um])), [10 20]) && IM.info.CSD.options.StepUm == 20 ...
    && contains(CM.Note, "every 10 to 20 um") && ~contains(CM.Note, "every 20 um"), ...
    'the note gives the steps the columns used (10 to 20 um), not the 20 um requested');
check(contains(C0.Note, "every 10 um") && ~contains(C0.Note, " to 10 um"), ...
    'and one number when every column used the same step');
% Points estimated at bad channels' sites ("sites" grid): counted in the note; nothing without any, or in a file
% written before the columns had `bad`.
dsBad = csdDataset(root, "csdBad_260101_120000", nCsd, FsC, nSC, probeC, probeFile);
dsBad.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', "CSD", 'badChannels', [3 12], ...
    'csd', struct('Method', "spline", 'Grid', "sites")));
fBad = dsBad.outputs().signalFile("CSD");
IB = load(fBad, 'info');
CB = EphysTraceSource.signal(fBad, "CSD", Dataset=dsBad);
check(isequal(sort([IB.info.CSD.columns.bad]), [3 12]) && contains(CB.Note, "; 2 points estimated at bad channels' sites") ...
    && contains(CB.Note, "spline iCSD at the electrode sites"), ...
    'the note says how many of the CSD''s points are estimated at bad channels'' sites');
dsBad1 = csdDataset(root, "csdBad1_260101_120000", nCsd, FsC, nSC, probeC, probeFile);
dsBad1.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', "CSD", 'badChannels', 5, ...
    'csd', struct('Method', "spline", 'Grid', "sites")));
CB1 = EphysTraceSource.signal(dsBad1.outputs().signalFile("CSD"), "CSD", Dataset=dsBad1);
check(contains(CB1.Note, "; 1 point estimated at a bad channel's site") && ~contains(CB1.Note, "points estimated"), ...
    'one such point: "1 point estimated at a bad channel''s site"');
check(~contains(C.Note, "bad channel") && ~contains(C0.Note, "bad channel"), 'no bad channels: nothing is said (sites and step grids)');
SB = load(fBad);
SB.info.CSD.columns = rmfield(SB.info.CSD.columns, 'bad');
fOld = fullfile(root, "csdOld_extract_CSD.mat");
save(fOld, '-struct', 'SB', '-v7');
COld = EphysTraceSource.signal(fOld, "CSD");
check(~contains(COld.Note, "bad channel") && contains(COld.Note, "at the electrode sites") && COld.NumChannels == CB.NumChannels, ...
    'a file whose columns have no bad field (written before it): nothing is said, and it loads as before');
L0 = sS(2);
YL = load(char(dsSites.outputs().signalFile("LFP")), 'Y');
check(L0.Units == "uV" && isempty(L0.Geometry) && isequal(L0.RecordingChannels, 1:nCsd) && isempty(YL.Y.CSD) ...
    && isempty(srcs(3).Geometry) && srcs(3).Units == "uV" && isequal(srcs(3).RecordingChannels, nCh:-1:1), ...
    'the other signals are as before: microvolts, no geometry of their own (their file''s empty Y.CSD is not read)');
check(strcmp(errorId(@() EphysTraceSource.signal(fullfile(folder, name + "_extract_LFP.mat"), "CSD")), 'EphysTraceSource:NoSignal') ...
    && strcmp(errorId(@() EphysTraceSource.signal(dsSites.outputs().signalFile("LFP"), "CSD")), 'EphysTraceSource:NoSignal'), ...
    'an extract without Y.CSD (an old one, or an LFP file) holds no CSD signal, and its other sources still load');
v.setSource(C);
v.setVisibleLanes(nPS);
v.setSpacing(50);
v.setView(0, 1);
txt = textsOf(ax);
check(isequal(string(flipud(ax.YTickLabel(:))).', C.ChannelNames) && any(txt == "50 uA/mm^3") && ~any(contains(txt, "uV")), ...
    'the viewer: a lane per point named by its label, the scale bar in uA/mm^3 (never microvolts)');
v.setSpacing(2500);
v.render();
txt = textsOf(ax);
check(any(txt == "2.5e+03 uA/mm^3") && ~any(contains(txt, "mV")), ...
    'a large spacing stays in uA/mm^3 (the voltage''s mV conversion does not apply)');
v.Mode = "heatmap";
v.render();
txt = textsOf(ax);
check(any(contains(txt, "uA/mm^3")) && any(startsWith(txt, "color ")), 'the heatmap''s color scale is in uA/mm^3 too');
v.Mode = "traces";
v.RemoveOffset = true;
v.autoScale();
[xl, ~] = lanePoints(traceLines(ax), 1);
check(ismember(v.Spacing / 10 ^ floor(log10(v.Spacing)), [1 2 5]) && ~isempty(xl), ...
    'autoScale picks a round spacing from the CSD in view');
v.RemoveOffset = false;
v.setSource(L0);
v.setSpacing(1000);
v.render();
txt = textsOf(ax);
check(any(txt == "1 mV") && ~any(contains(txt, "uA")), 'a voltage source''s scale bar is still in microvolts / millivolts');
% The envelope: one cache file per source, named for the signal.
check(EphysTraceEnvelope.fileFor(C) == fullfile(dsSites.outputFolder(), dsSites.Name + "_envelope_CSD.dat") ...
    && EphysTraceEnvelope.fileFor(C0) == fullfile(dsStep.outputFolder(), dsStep.Name + "_envelope_CSD.dat"), ...
    'the CSD''s envelope cache file is <Name>_envelope_CSD.dat, next to the dataset''s outputs');
ec1 = EphysTraceEnvelope(C, Blocks=[4 16]);
check(ec1.State == "missing", 'no cache file yet: the CSD''s envelope is missing');
ec1.build();
[m1, x1] = ec1.read(2, 0, ec1.NumBlocks(2), 1:nPS);
[m2, x2] = EphysTraceSource.binMinMax(C.read(0, C.NumSamples), 16);
ec2 = EphysTraceEnvelope(C, Blocks=[4 16]);
check(ec1.State == "ready" && isfile(ec1.File) && isequal(m1, m2) && isequal(x1, x2) && ec2.State == "ready", ...
    'the CSD''s envelope (a -v7.3 file) is the min / max of its samples, cached and found again');
ec3 = EphysTraceEnvelope(C0, Blocks=[4 16]);
ec3.build();
[m1, x1] = ec3.read(1, 0, ec3.NumBlocks(1), 1:nPT);
[m2, x2] = EphysTraceSource.binMinMax(C0.read(0, C0.NumSamples), 4);
check(ec3.State == "ready" && isequal(m1, m2) && isequal(x1, x2), 'and that of a -v7 CSD on the "step" grid');
% The viewer draws a view wider than one read from it, in the CSD's unit.
v.MaxReadSamples = nPS * C.Fs * 0.5;
v.BuildEnvelope = true;
v.setSource(C);
waitUntil(@() v.Envelope.State ~= "building", 60);
v.setVisibleLanes(nPS);
v.setSpacing(50);
v.setView(0, 3);
check(v.TWidth > 2.9 && v.LastRender.error == "" && ~v.LastRender.read && v.LastRender.level >= 1 ...
    && any(contains(v.LastRender.notes, "drawn from the envelope")), ...
    'with its envelope built, the whole CSD is drawn from it, without a full-rate read');
hs = findall(ov, 'Tag', 'OverviewSignal');
check(isscalar(hs) && strcmp(hs.Visible, 'on') && numel(hs.XData) > 100 && all(hs.YData >= 0.02 & hs.YData <= 0.98), ...
    'and the overview strip draws it');
v.BuildEnvelope = false;
v.MaxReadSamples = 2^27;
v.setSource([]);
delete(string(fSites));
sNo = EphysTraceSource.forDataset(dsSites);
check(isequal([sNo.Name], ["Recording" "LFP"]), 'without its CSD file a dataset has no CSD source (and no error)');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
clear figCleanup cleanup
if nFail > 0
    error('test_EphysTraceViewer:Failures', '%d checks failed.', nFail);
end

    function countDone()
        nDone = nDone + 1;
    end

    function countEnvelope()
        nEnv = nEnv + 1;
    end
end


function waitUntil(cond, timeout)
% Let callbacks (timers, background futures) run until COND() or TIMEOUT s.
t = tic;
while ~cond() && toc(t) < timeout
    pause(0.05);
end
end


function h = traceLines(ax)
% The viewer's trace lines (width 0.5), in creation order.
h = flipud(findall(ax, 'Type', 'line', 'LineWidth', 0.5));
end


function [x, y] = lanePoints(h, lane)
% The points of the LANE-th lane shown: the lanes of one color are one
% line, in lane order, NaN between them.
x = []; y = [];
for i = 1:numel(h)
    if ~strcmp(h(i).Visible, 'on') || all(isnan(h(i).YData)); continue; end
    X = h(i).XData(:); Y = h(i).YData(:);
    seg = cumsum(isnan(Y)) + 1;
    in = seg == lane & ~isnan(Y);
    x = X(in); y = Y(in);
    return
end
end


function [x, y, style] = eventPoints(ax)
% Every data vertex of the viewer's event lines (width 1) and its line style.
h = findall(ax, 'Type', 'line', 'LineWidth', 1, 'Visible', 'on');
x = []; y = []; style = strings(0, 1);
for i = 1:numel(h)
    X = h(i).XData(:); Y = h(i).YData(:);
    k = ~isnan(X);
    x = [x; X(k)]; y = [y; Y(k)]; %#ok<AGROW>
    style = [style; repmat(string(h(i).LineStyle), nnz(k), 1)]; %#ok<AGROW>
end
end


function [x, y] = tickPoints(ax)
% Every vertex of the viewer's tick lines.
h = findall(ax, 'Tag', 'TickLines', 'Visible', 'on');
x = []; y = [];
for i = 1:numel(h)
    x = [x; h(i).XData(:)]; y = [y; h(i).YData(:)]; %#ok<AGROW>
end
end


function [x, y] = spikePoints(ax)
% Every vertex of the viewer's spike waveform lines (width 1.2).
h = findall(ax, 'Type', 'line', 'LineWidth', 1.2, 'Visible', 'on');
x = []; y = [];
for i = 1:numel(h)
    x = [x; h(i).XData(:)]; y = [y; h(i).YData(:)]; %#ok<AGROW>
end
end


function ds = csdDataset(root, name, nCh, Fs, nS, probe, probeFile)
% A float32 universal-format recording of NCH channels (a depth-dependent
% slow wave and noise) on PROBE, as an EphysDataset using PROBEFILE.
folder = fullfile(root, name);
mkdir(folder);
rng(4);
t = (0:nS - 1).' / Fs;
X = 30 * randn(nS, nCh) + 100 * sin(2 * pi * 7 * t) .* ((probe.yc - 87) / 50) .^ 2 ...
    + 40 * sin(2 * pi * 3 * t + 2) .* probe.kcoords;
fid = fopen(fullfile(folder, 'data.bin'), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
BinaryReader.writeDescriptor(folder, struct('data_file', "data.bin", 'dtype', "float32", ...
    'n_chan', nCh, 'fs', Fs, 'gain_to_uV', 1, 'name', name));
ds = EphysDataset(folder, ProbeFile=probeFile);
end


function id = errorId(f)
% The identifier of the error F() throws ("" when it throws none).
id = "";
try
    f();
catch ME
    id = string(ME.identifier);
end
end


function s = textsOf(ax)
% The strings of the axes' visible text objects (the scale bar, a message), one string each.
s = strings(0, 1);
for h = findall(ax, 'Type', 'text', 'Visible', 'on').'
    s = [s; reshape(string(h.String), [], 1)]; %#ok<AGROW>
end
end
