function O = responseOnset(R, opts)
%responseOnset  A unit's response onset from its PSTH by CUSUM: when its rate departs from the baseline and stays there.
%   O = responseOnset(R, Name=Value) finds, for every unit asked for, the
%   time its peri-event histogram departs from its baseline (upward, by
%   default; Direction): once over every epoch of R (the unit's onset) and
%   once over each trial group's epochs, and only for a unit that responds
%   at all (Gate). It reads R.raster (spikePSTH with Raster=true, or a
%   result merged across sessions by combineSessions), the spike times the
%   raster draws, relative to each epoch's event, so the onset and the
%   raster agree. Pure: no I/O, no graphics. A figure computes it once per
%   unit and alignment for every panel that draws it (figureLatencies,
%   from the figure's latency block, defaults("Latency")).
%
%   The histogram: the spikes counted in bins of BinSec on a grid through
%   the event (a bin edge at 0; a spike on an edge in the bin that starts
%   there, as binCounts), inside the raster's span R.edges([1 end]), as a
%   rate x_i over the epochs counted (spikes/s). Its baseline: the bins
%   inside the Baseline window (default: the part before the event), their
%   mean m and standard deviation s (a baseline without a spike has s = 0:
%   s is then the rate one spike in one bin makes, 1 / (nEpochs x BinSec)).
%   When the PSTH masks after the stop event (R.params.MaskAfterStop), each
%   bin is averaged over the epochs still going, as spikePSTH does, and a
%   bin over n epochs is measured against the SD such a bin has,
%   s x sqrt(n0 / n), n0 the epochs of the baseline's bins; from where no
%   epoch is left C is NaN. In a result merged across sessions the epochs
%   counted are those of the sessions that have the unit.
%   The cumulative sum (CUSUM) of the bins in the search window
%   [MinSec, MaxSec] is Page's one-sided form (Page 1954, Biometrika
%   41:100-115), as Ellaway (1978, Electroencephalogr Clin Neurophysiol
%   45:302-304) applied the cumulative sum to a PSTH: each bin adds its
%   departure from the baseline in baseline SDs less an allowance,
%   C_i = max(0, C_(i-1) + z_i - Drift), C_0 = 0, z_i = (x_i - m) / s
%   (Direction "down": (m - x_i) / s; "both": |x_i - m| / s), so it stays
%   near zero while the rate is the baseline's (Drift 0: the plain cumulative
%   excess over the baseline mean, floored at zero). It is computed as
%   Z = cumsum(z - Drift), C = Z - min(0, cummin(Z)). The onset is found
%   where C first reaches Threshold (in baseline SDs) and stays up and
%   rising: over the next SustainSec C never falls under Threshold and ends
%   higher than it was. A crossing that does not last is passed over, and
%   the scan goes on. The onset is then the start of the rise: the left
%   edge of the bin after the last bin before the crossing where C was 0
%   (Page's estimate of the change point; the search window's start when C
%   never was). No crossing that lasts: NaN.
%
%   The gate (Gate "evoked", the default): the CUSUM alone finds a
%   crossing in a unit that does not respond, most easily in a sparse one,
%   whose baseline SD s is tiny (a clustered pair of spontaneous spikes in
%   one epoch is then many SDs, though a single epoch shows no response).
%   A found onset is kept only when the unit responds, by the test of
%   responseStats' evoked response: across the epochs (every epoch of R for
%   the unit's onset, each group's for its onset), each epoch's rate in the
%   search window (up to its stop, when masked after it; an epoch with no
%   whole bin before it is left out) against its rate in the baseline
%   window, Wilcoxon's signed rank test (signrank, Statistics and Machine
%   Learning Toolbox), two-sided, p at most GateAlpha, the rate moving the
%   way Direction says (the median of the epochs' changes above 0 for "up", below for "down"). Otherwise the
%   onset is NaN (the curve C is still returned). p is not corrected for the
%   number of units asked for. Gate "none" gives the onset of the CUSUM
%   alone.
%
%   Options
%     Units       the raster's units (indices into R.raster), default every
%                 one
%     MinSec      the search window's start, s from the event (default 0)
%     MaxSec      its end, s (default Inf: the window's end); both clipped
%                 to the raster's span
%     Baseline    [] (default: before the event) or [lo hi] s, clipped to
%                 the raster's span; the bins wholly inside it are counted
%     BinSec      the histogram's bins, s (default 0.002)
%     Threshold   the CUSUM's threshold, baseline SDs (default 5)
%     Drift       the allowance taken from each bin, baseline SDs
%                 (default 1: on a synthetic Poisson baseline it keeps C at
%                 zero, where 0.5 lets it wander up and the onset comes
%                 early)
%     SustainSec  how long the CUSUM must stay over the threshold and
%                 rising, s (default 0.005; rounded to whole bins, 0 = the
%                 crossing alone)
%     Direction   "up" (default): the rate rises above the baseline |
%                 "down": it falls below it (a baseline rate near zero
%                 leaves no room to fall) | "both": either (the CUSUM of
%                 |x - m| / s, so it is the first departure either way)
%     Gate        "evoked" (default): keep an onset only for a unit that
%                 responds, by the signed rank test above | "none"
%     GateAlpha   the gate's p value (default 0.05)
%
%   O fields
%     onset          [1 x nUnits] the onset over every epoch, s from the
%                    event (NaN: none)
%     groupOnset     [nGroups x nUnits] the onset over each group's epochs
%                    (NaN: none, or a group without epochs)
%     t              [nBins x 1] the left edge of each bin searched, s
%     cusum          [nBins x nUnits] C over every epoch, in those bins
%     baselineMean   [1 x nUnits] m over every epoch, spikes/s
%     baselineSD     [1 x nUnits] s over every epoch, spikes/s
%     gateP          [1 x nUnits] the gate's p over every epoch; groupGateP
%                    [nGroups x nUnits] over each group's (NaN: Gate "none",
%                    or no onset to test, or a group without epochs)
%     window         [lo hi] the search window, after clipping
%     baseline       [lo hi] the baseline window, after clipping
%     settings       a struct of MinSec, MaxSec, Baseline, BinSec,
%                    Threshold, Drift, SustainSec, Direction, Gate and
%                    GateAlpha, as asked
%     units, labels, groups   as firstSpikeLatency's
%
%   Errors: responseOnset:NoRaster (R holds no raster rows),
%   responseOnset:BadWindow (MinSec > MaxSec, either not a number, or a
%   window that holds no whole bin), responseOnset:NoBaseline (no whole
%   bin inside the baseline window), responseOnset:BadUnit.
%
%   See also firstSpikeLatency, figureLatencies, spikePSTH, binCounts,
%   responseStats.

arguments
    R (1,1) struct
    opts.Units double = []
    opts.MinSec (1,1) double = 0
    opts.MaxSec (1,1) double = Inf
    opts.Baseline double = []
    opts.BinSec (1,1) double {mustBePositive, mustBeFinite} = 0.002
    opts.Threshold (1,1) double {mustBePositive} = 5
    opts.Drift (1,1) double {mustBeNonnegative} = 1
    opts.SustainSec (1,1) double {mustBeNonnegative} = 0.005
    opts.Direction (1,1) string {mustBeMember(opts.Direction, ["up" "down" "both"])} = "up"
    opts.Gate (1,1) string {mustBeMember(opts.Gate, ["evoked" "none"])} = "evoked"
    opts.GateAlpha (1,1) double {mustBePositive, mustBeLessThan(opts.GateAlpha, 1)} = 0.05
end

kept = isfield(R, 'raster') && isfield(R, 'epochGroup') && isfield(R, 'edges');
if kept && isfield(R, 'params') && isstruct(R.params) && isfield(R.params, 'Raster') && ~R.params.Raster
    kept = false;
end
if kept && isempty(R.raster) && isfield(R, 'rate') && size(R.rate, 2) > 0
    kept = false;
end
if ~kept
    error('responseOnset:NoRaster', 'The result holds no raster rows (R.raster): compute it with spikePSTH(..., Raster=true).');
end
nU0 = numel(R.raster);
units = reshape(opts.Units, 1, []);
if isempty(opts.Units); units = 1:nU0; end
if any(units < 1 | units > nU0 | units ~= round(units))
    error('responseOnset:BadUnit', 'Units must be indices of the raster''s %d units.', nU0);
end
tol = 1e-9;
W = R.edges([1 end]);
b = opts.BinSec;
edges = (ceil((W(1) - tol) / b):floor((W(2) + tol) / b)) * b;   % a grid through the event, inside the span
if numel(edges) < 2
    error('responseOnset:BadWindow', 'The raster''s span [%g %g] s holds no whole bin of %g s.', W(1), W(2), b);
end
left = edges(1:end-1).';
right = edges(2:end).';
lo = max(opts.MinSec, W(1));
hi = min(opts.MaxSec, W(2));
if isnan(opts.MinSec) || isnan(opts.MaxSec) || opts.MinSec > opts.MaxSec
    error('responseOnset:BadWindow', 'The onset window [%g %g] s needs MinSec <= MaxSec.', opts.MinSec, opts.MaxSec);
end
det = left >= lo - tol & right <= hi + tol;
if ~any(det)
    error('responseOnset:BadWindow', 'The onset window [%g %g] s holds no whole bin of %g s.', lo, hi, b);
end
B = opts.Baseline;
if isempty(B); B = [W(1) 0]; end
B = [max(B(1), W(1)) min(B(end), W(2))];
base = left >= B(1) - tol & right <= B(2) + tol;
if ~any(base)
    error('responseOnset:NoBaseline', 'The baseline window [%g %g] s holds no whole bin of %g s of the raster''s span.', ...
        B(1), B(2), b);
end
sustain = round(opts.SustainSec / b);

grp = double(R.epochGroup(:));
nE = numel(grp);
G = [];
if isfield(R, 'groups'); G = R.groups; end
nG = max([0; grp(isfinite(grp))]);
if istable(G); nG = max(nG, height(G)); end
nB = numel(left);
nU = numel(units);
onset = NaN(1, nU);
groupOnset = NaN(nG, nU);
cusum = NaN(nnz(det), nU);
mu = NaN(1, nU);
sd = NaN(1, nU);
gateP = NaN(1, nU);
groupGateP = NaN(nG, nU);
if opts.Gate == "evoked" && ~(license('test', 'Statistics_Toolbox') && exist('signrank', 'file') > 0)
    error('responseOnset:NoToolbox', 'Gate "evoked" needs the Statistics and Machine Learning Toolbox (signrank); Gate "none" does not.');
end
for k = 1:nU
    t = double(R.raster(units(k)).times(:));
    ep = double(R.raster(units(k)).epoch(:));
    bin = discretize(t + tol, edges);   % [a, b): a spike on an edge in the bin starting there
    ok = ~isnan(bin) & ep >= 1 & ep <= nE & ep == round(ep);
    C = accumarray([bin(ok) ep(ok)], 1, [nB max(nE, 1)]);
    [held, stop] = rasterEpochs(R, units(k));
    V = held.' & right <= stop.' + tol;   % [nB x nE] the bins counted: those of the unit's epochs before each one's stop, as spikePSTH
    C(~V) = 0;
    gate = [];
    if opts.Gate == "evoked"; gate = @() evokedGate(C, V, 1:nE, base, det, b, opts); end
    [onset(k), cusum(:, k), mu(k), sd(k), gateP(k)] = onsetOf(sum(C, 2), sum(V, 2), b, base, det, left, opts, sustain, gate);
    for g = 1:nG
        in = grp == g;
        if ~any(in); continue; end
        if opts.Gate == "evoked"; gate = @() evokedGate(C, V, find(in).', base, det, b, opts); end
        [groupOnset(g, k), ~, ~, ~, groupGateP(g, k)] = onsetOf(sum(C(:, in), 2), sum(V(:, in), 2), b, base, det, left, opts, sustain, gate);
    end
end
labels = strings(1, nU);
if isfield(R, 'labels') && numel(R.labels) >= max([units 0]); labels = reshape(string(R.labels(units)), 1, []); end
settings = struct('MinSec', opts.MinSec, 'MaxSec', opts.MaxSec, 'Baseline', opts.Baseline, 'BinSec', b, ...
    'Threshold', opts.Threshold, 'Drift', opts.Drift, 'SustainSec', opts.SustainSec, 'Direction', opts.Direction, ...
    'Gate', opts.Gate, 'GateAlpha', opts.GateAlpha);
O = struct('onset', onset, 'groupOnset', groupOnset, 't', left(det), 'cusum', cusum, 'baselineMean', mu, ...
    'baselineSD', sd, 'gateP', gateP, 'groupGateP', groupGateP, 'window', [lo hi], 'baseline', B, 'settings', settings, ...
    'units', units, 'labels', labels, 'groups', G);
end


function [onset, S, m, s, p] = onsetOf(counts, nEp, b, base, det, left, opts, sustain, gate)
%onsetOf  The CUSUM onset of one histogram (COUNTS per bin, over NEP epochs each: [nBins x 1]); S the CUSUM over the searched bins.
%   GATE (a function with no input, or []) gives the p of the evoked test and whether the unit passes; an onset it does not clear is NaN (P is its p).
onset = NaN;
p = NaN;
[S, m, s] = cusumCurve(counts, nEp, b, base, det, opts);
if ~any(nEp); return; end
n = numel(S);
t = left(det);
h = opts.Threshold;
for i = find(S >= h).'
    j = i + sustain;
    if j > n; break; end   % no room left to see it last
    if sustain > 0 && ~(all(S(i:j) >= h) && S(j) > S(i)); continue; end
    z0 = find(S(1:i-1) <= 1e-9, 1, 'last');   % the last bin at zero before the crossing: the rise starts after it
    if isempty(z0); z0 = 0; end
    onset = t(z0 + 1);
    break
end
if isnan(onset) || isempty(gate); return; end
[p, pass] = gate();
if ~pass; onset = NaN; end
end


function [S, m, s] = cusumCurve(counts, nEp, b, base, det, opts)
%cusumCurve  The CUSUM over the searched bins of the histogram COUNTS (over NEP epochs in each bin): S, with the baseline's mean M and SD S.
%   z = (x - m) / s (Direction "down": the negative; "both": its absolute value), C = max(0, C + z - Drift) as
%   Z = cumsum(z - Drift), C = Z - min(0, cummin(Z)). A bin over fewer epochs than the baseline's (the others stopped)
%   has the larger SD s sqrt(n0 / n), n0 the baseline's epochs; one over none is NaN, and so is S from there on.
x = counts ./ (max(nEp, 1) * b);   % spikes/s
x(nEp == 0) = NaN;
base = base & nEp > 0;
n0 = max([nEp(base); 1]);
m = mean(x(base), 1);
s = 0;
if nnz(base) > 1; s = std(x(base), 0, 1); end
if ~(s > 0); s = 1 / (n0 * b); end   % no spread in the baseline: the rate of one spike in one bin
z = (x(det) - m) ./ s .* sqrt(nEp(det) / n0);
switch opts.Direction
    case "down", z = -z;
    case "both", z = abs(z);
end
Z = cumsum(z - opts.Drift, 1);
S = Z - min(0, cummin(Z, 1));
end


function [p, pass] = evokedGate(C, V, cols, base, det, b, opts)
%evokedGate  The gate: do the epochs COLS (columns of the counts C [nBins x nEpochs]) respond? Signed rank test of rates, search window against baseline.
%   Each rate is over the epoch's own bins counted (V, sized as C: false from its stop on); an epoch with none in either window
%   is left out. P is signrank's two-sided p of the epochs' changes (1 when no epoch changes); PASS needs P <= GateAlpha and
%   the median of the changes to go the way Direction says.
cb = sum(C(base, cols), 1) ./ (sum(V(base, cols), 1) * b);   % each epoch's baseline rate (NaN: no bin counted)
cr = sum(C(det, cols), 1) ./ (sum(V(det, cols), 1) * b);     % and its rate in the search window
d = cr - cb;
d = d(isfinite(d) & d ~= 0);
p = 1;
pass = false;
if isempty(d); return; end
p = signrank(d);
switch opts.Direction
    case "up",   way = median(d) > 0;
    case "down", way = median(d) < 0;
    otherwise,   way = true;
end
pass = p <= opts.GateAlpha && way;
end
