function measureArtifactSelection(obj)
%measureArtifactSelection  Score the stretch selected on the Artifacts plot with every method.
%   obj.measureArtifactSelection() fills the Artifacts tab's Selection tab
%   (right column) for ArtView.sel, the stretch dragged over the plot with
%   Measure on (onArtViewInput): EphysDataset.measureArtifacts scores it
%   with each detection method (running RMS, MAD, absolute microvolts,
%   common mode) against the window drawn, as the signal is shown (the
%   filter the viewer read it with, referenced as every step reads it),
%   the baselines taken over that whole window as detection takes them over
%   its chunk. So it tells how far a stretch stands from each method's
%   threshold before a Detect / Preview over the recording. When Detection
%   is not after every denoising step that is on (the Denoise order), the
%   detection reads less than the plot shows: the window is then read again
%   as the detection reads it (readWindowUV, Until="Detection"), filtered
%   as the plot is, kept with the selection, and scored instead; the
%   summary says what it read.
%
%   The method chosen on the left is held to its Threshold, the others to
%   their defaults; Min channels and the RMS window are the left's too, and
%   the dataset's ExcludeChannels take no part. Common mode is scored on
%   the signal as recorded, as its detector reads it: read again
%   unreferenced when the dataset has a common or a local reference (kept with the
%   selection), and left out when its reader cannot read a window.
%
%   Two tables: one row per method (its peak, threshold, channels over it,
%   share of the selection flagged; shaded when it would flag), and one per
%   channel (RMS z, MAD z, peak, RMS and peak-to-peak microvolts; sortable,
%   the channels over the chosen method's threshold shaded), sorted by the
%   chosen method, or as the remembered header click sorts it (tableSort
%   "ArtSelection"; kept for every selection and the next session). Without
%   a selection it says how to make one. Display
%   only: nothing is written. Called after a selection, and when the
%   detection controls change (onArtifactControlsChanged).
%
%   See also EphysDataset.measureArtifacts, onArtViewInput, drawArtifactView.

lab = obj.ArtSelectionLabel;
if isempty(lab) || ~isvalid(lab); return; end
mt = obj.ArtSelectionMethodTable;
ct = obj.ArtSelectionTable;
removeStyle(mt);
removeStyle(ct);
mCols = {'Method', 'Peak', 'Threshold', 'Over', 'Flags'};
cCols = {'Channel', 'RMS z', 'MAD z', 'Peak (uV)', 'RMS (uV)', 'P-P (uV)'};

S = obj.ArtView.sel;
w = obj.ArtView.win;
d = obj.currentDataset();
if isempty(S) || isempty(w) || isfield(w, 'error') || isempty(d)
    lab.Text = "Turn Measure on (beside Shade artifacts, or M over the plot) and drag over " + ...
        "the plot to score that stretch with every detection method: running RMS, MAD, " + ...
        "absolute microvolts and common mode.";
    mt.Data = cell2table(cell(0, 5), 'VariableNames', mCols);
    ct.Data = cell2table(cell(0, 6), 'VariableNames', cCols);
    obj.ArtSelectionTab.Title = "Selection";
    return
end

% --- the rows selected: half-open [t0, t1) on the window's sample clock ---------
[m, nCh] = size(w.X);
t = (w.s0 + (0:m - 1)') / w.Fs;
rows = t >= S.span(1) & t < S.span(2);
if ~any(rows)
    [~, i] = min(abs(t - mean(S.span)));
    rows(i) = true;
end

% --- the settings: the left's controls as they are now --------------------------
try
    cur = EphysDataset.normalizeArtifactConfig(EphysPipelineConfig.artifactConfig( ...
        obj.gatherArtifactsSection(), obj.gatherReferenceSection(), obj.gatherICASection(), ...
        obj.gatherLineNoiseSection(), obj.gatherDenoiseSection()));
catch
    cur = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
end
names = ["rms", "mad", "microvolts", "commonmode"];
chosen = find(names == string(cur.Method), 1);
thr = NaN(1, 4);
if ~isempty(chosen)
    thr(chosen) = cur.Threshold;
end
ch = 1:nCh;
if nCh == d.NumChannels
    ch = setdiff(ch, d.excludedChannels());
end

% --- the window as the detection reads it, and common mode as recorded ------------
[X, detNote, S] = asDetected(obj, d, w, S);
[cmX, cmNote] = unreferenced(obj, d, w, S);
M = d.measureArtifacts(X, rows, Fs=w.Fs, Thresholds=thr, RmsWindowMs=cur.RmsWindowMs, ...
    MinChannels=cur.MinChannels, Channels=ch, CommonModeX=cmX, CommonMode=cmNote == "");

% --- the summary ---------------------------------------------------------------
nDet = numel(ch);
excl = "";
if nDet < nCh
    excl = sprintf(" (%d excluded)", nCh - nDet);
end
lines = [
    sprintf("%.4f to %.4f s: %s, %d samples, %d channels%s.", t(find(rows, 1)), ...
        t(find(rows, 1, 'last')) + 1 / w.Fs, durationText(M.durationSec), M.nSamples, nCh, excl)
    windowLine(m / w.Fs, w.view, detNote, cur.MinChannels)];
flagged = [M.methods.flags];
if any(flagged)
    lines(end+1) = "Would flag: " + strjoin([M.methods(flagged).label], ", ") + ".";
else
    lines(end+1) = "No method would flag it at these thresholds.";
end
if cmNote ~= ""
    lines(end+1) = "Common mode: " + cmNote + ".";
end
lab.Text = strjoin(lines, newline);
obj.ArtSelectionTab.Title = "Selection" + ifelse(any(flagged), " (flagged)", "");

% --- per method --------------------------------------------------------------
mRows = cell(4, 5);
for i = 1:4
    e = M.methods(i);
    name = e.label;
    if e.method == "rms" && isfinite(e.rmsWindowMs)
        name = sprintf("%s (%.3g ms)", name, e.rmsWindowMs);
    end
    th = valueText(e.threshold, e.unit);
    if i == chosen
        th = th + " (set)";
    end
    if isnan(e.peak)
        over = "-";
        fl = "n/a";
    else
        if e.method == "commonmode"
            over = ifelse(e.channelsOver > 0, "mean", "-");
        else
            over = sprintf("%d of %d", e.channelsOver, nDet);
        end
        fl = ifelse(e.flags, sprintf("yes, %.3g%%", 100 * e.fraction), "no");
    end
    mRows(i, :) = {char(name), char(valueText(e.peak, e.unit)), char(th), char(over), char(fl)};
end
mt.Data = cell2table(mRows, 'VariableNames', mCols);
mt.ColumnWidth = {'auto', 'auto', 'auto', 'auto', 'auto'};
if any(flagged)
    addStyle(mt, uistyle("BackgroundColor", [1 0.9 0.75]), "row", find(flagged));
end
if ~isempty(chosen)
    addStyle(mt, uistyle("FontWeight", "bold"), "row", chosen);
end

% --- per channel ---------------------------------------------------------------
rmsZ = M.methods(1).channelPeak;
madZ = M.methods(2).channelPeak;
cNames = string(w.names(:));
off = setdiff(1:nCh, ch);
cNames(off) = cNames(off) + " (excluded)";
C = table(cNames, round(rmsZ(:), 2), round(madZ(:), 2), round(M.peakUV(:), 1), ...
    round(M.rmsUV(:), 1), round(M.p2pUV(:), 1), 'VariableNames', cCols);
switch string(cur.Method)
    case "rms",        key = rmsZ;
    case "mad",        key = madZ;
    case "microvolts", key = M.peakUV;
    otherwise,         key = [];
end
over = false(height(C), 1);              % the rows over the chosen method's threshold
if ~isempty(key)
    k = key;
    k(off) = -Inf;                       % excluded channels last
    [~, order] = sort(k, 'descend', 'MissingPlacement', 'last');
    C = C(order, :);
    over = reshape(key(order) > thr(chosen) & ~ismember(order, off), [], 1);
end
[C, ord] = TableSort.apply(C, obj.tableSort("ArtSelection"));   % a header click's sort, when one is kept
over = over(ord);
ct.Data = C;
if any(over)
    addStyle(ct, uistyle("BackgroundColor", [1 0.9 0.75]), "row", find(over).');
end
end


function [X, note] = unreferenced(obj, d, w, S)
% The window as recorded, for the common-mode score: [] (X itself) without a
% common reference; read again otherwise, filtered as the window was, and
% kept with the selection. NOTE says why it is left out, "" when it is not.
X = [];
note = "";
acfg = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig);
if string(acfg.Reference) == "none" && ~acfg.LocalReference   % the local reference alone references the plot too
    return
end
if isfield(S, 'cmX') && ~isempty(S.cmX)
    X = S.cmX;
    return
end
if ~d.supportsRandomAccess()
    note = "left out (the plot is common-referenced and this recording's reader cannot " + ...
        "read the window again as recorded)";
    return
end
try
    X = readAgain(d, w, Reference=false);
catch ME
    X = [];
    note = "left out (" + string(ME.message) + ")";
    return
end
S.cmX = X;
obj.ArtView.sel = S;
end


function [X, note, S] = asDetected(obj, d, w, S)
% The window as the automatic detection reads it: the denoising steps placed
% before Detection in the Denoise order (readWindowUV, Until="Detection"),
% filtered as the window was. The window itself (NOTE "") while those are
% every step the plot takes (the default order); read again otherwise, and
% kept with the selection (S, the selection as kept). NOTE names what the
% detection reads, or says the window shown is scored and why.
X = w.X;
note = "";
pre = d.denoiseSteps(Until="Detection");
if isequal(pre, d.denoiseSteps())
    return
end
words = ["line noise removed" "ICA" "referenced"];   % as EphysDataset.DenoiseSteps
[~, at] = ismember(pre, EphysDataset.DenoiseSteps);
if isempty(at)
    note = "as the detection reads it: as recorded";
else
    note = "as the detection reads it: " + strjoin(words(at), ", then ");
end
key = string(jsonencode(struct('steps', {cellstr(pre)}, 's0', w.s0, 'm', size(w.X, 1), 'view', w.view)));
if isfield(S, 'detX') && ~isempty(S.detX) && isfield(S, 'detKey') && S.detKey == key   % read for these steps and this window
    X = S.detX;
    return
end
if ~d.supportsRandomAccess()
    note = "the window shown: this recording's reader cannot read it again as the detection does";
    return
end
try
    X = readAgain(d, w, Until="Detection");
catch ME
    X = w.X;
    note = "the window shown: it could not be read as the detection does (" + string(ME.message) + ")";
    return
end
S.detX = X;
S.detKey = key;
obj.ArtView.sel = S;
end


function X = readAgain(d, w, varargin)
% The window W's rows read again (readWindowUV with VARARGIN), filtered as
% the window was, with a margin for the filter's edges.
m = size(w.X, 1);
f = w.acfg;
pad = 0;
if f.Filter
    pad = round(max(0.05, 10 / min(f.FilterCutoff)) * w.Fs);
end
a = max(0, w.s0 - pad);
b = w.s0 + m - 1 + pad;
if isfinite(d.NumSamples)
    b = min(b, d.NumSamples - 1);
end
R = d.readWindowUV(a, b - a + 1, varargin{:});
if f.Filter && size(R, 1) > 6 * f.FilterOrder
    R = d.filterContinuous(R, Type=f.FilterType, Cutoff=f.FilterCutoff, ...
        Order=f.FilterOrder, Fs=w.Fs);
end
X = R(w.s0 - a + (1:m), :);
end


function s = windowLine(sec, viewText, detNote, minCh)
% The line that says what the selection is scored against.
if detNote == ""
    s = sprintf("Against the %s window shown (%s), Min channels %d.", durationText(sec), viewText, minCh);
elseif startsWith(detNote, "as the detection")
    s = sprintf("Against the %s window %s (%s), Min channels %d.", durationText(sec), detNote, viewText, minCh);
else
    s = sprintf("Against %s (%s), Min channels %d.", detNote, viewText, minCh);
end
end


function s = valueText(v, unit)
% "14.2 SD", "1834 uV", "-" for NaN.
if isnan(v)
    s = "-";
elseif v >= 100
    s = sprintf("%.0f %s", v, unit);
else
    s = sprintf("%.3g %s", v, unit);
end
end


function s = durationText(sec)
% "5.63 ms" or "1.25 s".
if sec < 1
    s = sprintf('%.3g ms', sec * 1e3);
else
    s = sprintf('%.3g s', sec);
end
end


function v = ifelse(c, a, b)
if c; v = a; else; v = b; end
end
