function E = csdEstimator(chan, o, opts)
%csdEstimator  A linear current source density estimator for every laminar column of a probe.
%   E = csdEstimator(CHAN, O) builds, for each column of the probe that
%   CHAN describes, the matrix that turns the column's potentials into its
%   current source density (CSD), with the options O (csdOptions: Method,
%   Layout, Columns, Grid, ...; missing fields take their defaults).
%   csdApply(E, POT) then applies them to a whole session at once.
%   E = csdEstimator(CHAN, O, Sample=X) passes the sample of potentials on
%   which kCSD's R and lambda are chosen (O.KSelect "cv" or "lcurve").
%
%   CHAN has one row per column of the potentials POT ([nSamples x nCols],
%   uV): channel (the recording channel), label, and x, y, shank (um, the
%   probe's coordinates as EphysDataset.channelLayout gives them; NaN off
%   the probe), and optionally bad (logical; absent = no channel bad). X is
%   [n x nCols] potentials in uV, the same columns; its samples with a NaN
%   in a column's good channels are left out of that column's choice, and
%   at most O.KSampleN samples, evenly spread, are used.
%
%   Bad channels. A bad channel's potentials (the Signals step replaces
%   them by a mean of the neighbors', which wrecks a second spatial
%   derivative) never enter the CSD: its column of W is all zero, and so
%   are its samples in X for kCSD's choice. A site is bad when every
%   channel at it is bad; a site with some good channels is the mean of the
%   good ones. On grid "sites" a bad site is still an output point (its
%   label, position and points.channel as for any site), its estimate the
%   method's model of the good sites evaluated there; on grid "step" the
%   points are the same as without bad channels. The spline iCSD and kCSD
%   do this (they take unequally spaced sites); the delta, step and
%   standard iCSD cannot leave a site out, and a column with a bad site is
%   an error for them (csdEstimator:BadChannel). A column left with fewer
%   than 3 good sites has no estimate: its channels are in E.skipped, as
%   for a column of fewer than 3 sites.
%
%   Columns. laminarColumns makes the columns: each shank's channels, top
%   down (O.Columns decides what a shank with several x positions makes);
%   a column needs 3 or more sites. With Layout "2d" (kCSD only) each shank
%   is one 2-D column, its sites at (x, depth); a shank whose sites share
%   one x has no second dimension and is estimated in 1-D. Channels that
%   share a site (one depth in 1-D, within 1 um; one x and depth in 2-D)
%   are averaged into that site. Channels off the probe (NaN x or y), and
%   those of a column with fewer than 3 sites, are in no column: they are
%   listed in E.skipped. A table without x and y, or without any column,
%   gives an E with no columns (E.columns and E.labels empty), not an
%   error.
%
%   Where the CSD is estimated (O.Grid):
%     "sites"  at the sites: one point per site, top down (2-D: top down,
%              then left to right). iCSD standard without Vaknin has no
%              value at the end sites: the inner sites only.
%     "step"   every S um along the column from its top site (depth 0),
%              down to its bottom site, S = O.StepUm, or the column's
%              channel spacing (laminarColumns' h_mm) when that is
%              smaller. kCSD with O.KExtMm > 0 extends the grid (and its
%              basis sources) that far past the end sites. 2-D: a regular
%              (x, depth) grid with step S on both axes, x from the
%              shank's leftmost site to its rightmost (and O.KExtMm past
%              them).
%
%   How each method makes its matrix. Every method is linear in the
%   potentials, so each column's estimator is the method applied to the
%   identity, followed by a linear interpolation to the points:
%     spline   icsdEstimate's cubic-spline iCSD on a grid of 1 um or finer
%              (at least 20 steps per spacing) from the surface to one
%              spacing below the bottom site; the grid is chosen so that
%              the points lie on it whenever the sites, the surface and
%              the step allow it (equally spaced sites with the surface a
%              whole number of grid steps, the default), so the estimate
%              there is the toolbox's own; elsewhere it is interpolated
%              from the two grid points around. Takes unequal spacing.
%     step     the step iCSD on its own fine grid: each site's interval
%              cut into parts of 1 um or less and sampled at their
%              centers, the number of parts odd so that the sites, and the
%              step points when the step allows, are grid points.
%     delta    the delta iCSD, at the sites; step points are interpolated
%              linearly between the two sites around.
%     standard the second spatial difference, at the sites (the inner
%              sites without Vaknin); step points as for delta.
%     kcsd     kCSD-python on a grid that holds every point when the
%              positions allow it (else 1 um, at most 5000 points, and
%              interpolated); the estimator is kCSD's own linear map with
%              the R and lambda chosen once per column (O.KSelect): "cv"
%              and "lcurve" choose them on the sample X over O.KRs (when
%              empty: 1, 2, 3, 4 and 6 times the column's channel spacing)
%              and O.KLambdas (when empty: kCSD's own); "fixed" uses O.KR
%              and O.KLambda. All the columns go to one Python run.
%   The delta, step and standard iCSD need equally spaced sites: a column
%   that is not (the probe's design, or a channel left out) is an error
%   (csdEstimator:NotUniform) that names the column; use the spline iCSD or
%   kCSD.
%
%   E (a plain struct, stored as part of a CSD file's info.CSD):
%     method, layout, grid   as run (O.Method, O.Layout, O.Grid)
%     units            "uA/mm^3", positive = source
%     potentialUnits   "uV"
%     options          O as run, the defaults filled in
%     labels           [nPoints x 1] cellstr, unique, one per column of the
%                      CSD: grid "sites", the channel's label (the labels
%                      of channels averaged into one site joined by "+");
%                      grid "step", "sh<shank> z<depth um>", with
%                      " x<x um>" after the shank when the shank has more
%                      than one column or the column is 2-D
%     points           struct of [nPoints x 1] columns: column (index into
%                      columns), shank, x_um, y_um (probe coordinates, the
%                      frame of channelLayout), depth_mm (below the
%                      column's top site; negative above it), channel (the
%                      recording channel at the site for grid "sites": the
%                      first, leftmost, of channels averaged into one; NaN
%                      for grid "step")
%     columns          [nColumns x 1] struct array:
%       shank, x_um    the shank and the column's x positions (um)
%       dim            1 (a depth profile) or 2 (x and depth)
%       cols           the columns of POT, top down (2-D: then left to
%                      right), as laminarColumns orders them
%       channels       their recording channels
%       depth_mm, pos_mm   their depths below the top site, and positions
%                      ([n x 1] depths, or [n x 2] (x from the leftmost
%                      site, depth), mm)
%       h_mm, uniform  the channel spacing (median step) and whether every
%                      step is within 1% of it
%       step_um        the step used (grid "step"), NaN for "sites"
%       points         the CSD columns (indices into labels / points) of
%                      this column's points
%       gridSize       [nz 1] for a 1-D column; for a 2-D column [nx nz]
%                      on grid "step" (the points run along x first, left
%                      to right, then depth, top down: reshape(Y(t,
%                      points), gridSize) is [nx x nz]), and [nPoints 1] on
%                      grid "sites" (the points are the sites, top down,
%                      then left to right)
%       W              [numel(points) x numel(cols)] double: the CSD in
%                      uA/mm^3 = W * POT(t, cols).' in uV; the columns of
%                      bad channels are zero
%       bad            the recording channels of cols left out as inputs
%                      (bad), [] for none
%       icsd           [] for kCSD, else what icsdEstimate was run with:
%                      options (its name-value arguments), depth_mm (the
%                      good sites' depths it took) and z_mm (its output grid)
%       kcsd           [] for iCSD, else select (O.KSelect), R (mm),
%                      lambd, cv (lambdas, Rs, errors [nRs x nLambdas],
%                      criterion; [] for "fixed"), params (kCSD's keyword
%                      arguments), pos_mm (the good sites' positions it took),
%                      grid (its x, and y in 2-D, mm), seconds, python
%     skipped          the recording channels of CHAN in no column
%
%   Errors: csdEstimator:NotUniform and csdEstimator:BadChannel (see
%   above), csdEstimator:NoSample
%   (kCSD with KSelect "cv" or "lcurve" and no Sample), csdEstimator:Sample
%   (a Sample whose columns are not CHAN's rows, or with no usable sample
%   for a column), and those of csdOptions, icsdEstimate and kcsdEstimate
%   (kcsdEstimate:NoPython: no Python with kCSD; this machine's kCSD-python
%   folder and Python are the AppPrefs group "CSD", KCSDFolder and
%   KCSDPython).
%
%   See also csdOptions, csdApply, laminarColumns, icsdEstimate,
%   kcsdEstimate, useICSD.

arguments
    chan table
    o = struct()
    opts.Sample = []
end
o = csdOptions(o);
nCol = height(chan);
vars = string(chan.Properties.VariableNames);
if ismember("channel", vars); channel = double(chan.channel(:)); else; channel = (1:nCol).'; end
if ismember("label", vars)
    label = string(chan.label(:));
    label(ismissing(label) | label == "") = "ch" + string(channel(ismissing(label) | label == ""));
else
    label = "ch" + string(channel);
end
bad = false(nCol, 1);
if ismember("bad", vars)
    b = chan.bad(:);
    if ~(islogical(b) || isnumeric(b))
        error('csdEstimator:Bad', 'CHAN''s bad must be logical (true for a bad channel), one per row.');
    end
    b = double(b);
    bad = ~isnan(b) & b ~= 0;
end

E = struct('method', o.Method, 'layout', o.Layout, 'grid', o.Grid, 'units', "uA/mm^3", ...
    'potentialUnits', "uV", 'options', o, 'labels', {cell(0, 1)}, 'points', pointsOf([]), ...
    'columns', emptyColumns(), 'skipped', channel);

isK = o.Method == "kcsd";
needSample = isK && o.KSelect ~= "fixed";
sample = opts.Sample;
if needSample && ~isempty(sample) && size(sample, 2) ~= nCol
    error('csdEstimator:Sample', 'The Sample has %d columns for %d channels (one per row of CHAN).', size(sample, 2), nCol);
end

% the columns
if ~all(ismember(["x" "y"], vars))
    return
end
if o.Layout == "2d"
    C = laminarColumns(chan, Columns="2d");
else
    C = laminarColumns(chan, Columns=o.Columns);
end
if isempty(C)
    return
end
if needSample && isempty(sample)
    error('csdEstimator:NoSample', ...
        'kCSD chooses R and lambda ("%s") on a sample of the potentials: pass Sample=, or set KSelect "fixed".', o.KSelect);
end
perShank = arrayfun(@(c) nnz([C.shank] == c.shank), C);

cols = cell(numel(C), 1);              % the columns kept, built
jobs = struct('k', {}, 'pos', {}, 'pots', {}, 'per', {}, 'targets', {});
for k = 1:numel(C)
    col = describeColumn(C(k), chan, channel, label, bad, o, perShank(k) > 1);
    if isempty(col); continue; end
    if isK
        [col, job] = kcsdJob(col, o, sample);
        job.k = k;
        jobs(end + 1) = job; %#ok<AGROW>
    else
        col = icsdColumn(col, o, k);
    end
    cols{k} = col;
end

% kCSD: every column in one Python run
if ~isempty(jobs)
    per = [jobs.per];
    [~, G, info] = kcsdEstimate({jobs.pos}, {jobs.pots}, PerProfile=per, Sigma=o.Cond, H=o.KH, ...
        NSources=o.KNSources, SrcType=o.KSrcType, CrossValidate=o.KSelect == "cv", LCurve=o.KSelect == "lcurve", ...
        Estimator=true);
    for i = 1:numel(jobs)
        k = jobs(i).k;
        col = cols{k};
        if col.dim == 1
            P = interpMatrix(G{i}.x, col.t);
        else
            P = interpMatrix2(G{i}.x, G{i}.y, col.t(:, 1), col.t(:, 2));
        end
        col.W = full(P * info{i}.estimator) * col.A(col.good, :) * 1e-6;   % per V -> per uV; bad channels' columns 0
        col.kcsd = struct('select', o.KSelect, 'R', info{i}.R, 'lambd', info{i}.lambd, 'cv', info{i}.cv, ...
            'params', info{i}.params, 'pos_mm', jobs(i).pos, 'grid', G{i}, 'seconds', info{i}.seconds, ...
            'python', info{i}.python);
        cols{k} = col;
    end
end

% E
kept = cols(~cellfun(@isempty, cols));
if isempty(kept)
    return
end
columns = emptyColumns();
labels = strings(0, 1);
pts = pointsOf([]);
inColumn = false(nCol, 1);
for k = 1:numel(kept)
    col = kept{k};
    n = numel(col.labels);
    idx = numel(labels) + (1:n).';
    labels = [labels; col.labels]; %#ok<AGROW>
    p = col.pts;
    p.column = repmat(k, n, 1);
    pts = appendPoints(pts, p);
    inColumn(col.rows) = true;
    columns(k, 1) = struct('shank', col.shank, 'x_um', col.x_um, 'dim', col.dim, 'cols', col.rows, ...
        'channels', channel(col.rows), 'depth_mm', col.depth_mm, 'pos_mm', col.pos_mm, 'h_mm', col.h_mm, ...
        'uniform', col.uniform, 'step_um', col.step_um, 'points', idx, 'gridSize', col.gridSize, ...
        'W', col.W, 'bad', col.bad, 'icsd', col.icsd, 'kcsd', col.kcsd);
end
if numel(unique(labels)) < numel(labels)
    labels = matlab.lang.makeUniqueStrings(labels);
end
E.labels = cellstr(labels);
E.points = pts;
E.columns = columns;
E.skipped = channel(~inColumn);
end


function col = describeColumn(c, chan, channel, label, bad, o, sharedShank)
%describeColumn  A column's sites (channels sharing a position averaged), its points and their labels; [] when too small.
%   A site is bad when every channel at it is bad; A, [nSite x nChan], averages each good site's good
%   channels (a bad site's row, and a bad channel's column, are 0). Fewer than 3 good sites: [].
col = [];
rows = c.rows;
x = double(chan.x(rows));
y = double(chan.y(rows));
dim = c.dim;
pos = c.pos_mm;
if dim == 2 && numel(c.x_um) < 2           % one x: no second dimension, a depth profile
    dim = 1;
    pos = c.depth_mm;
end
[site, ~, g] = uniquetol(pos, 1e-3, 'ByRows', true, 'DataScale', 1);   % within 1 um: one site
if dim == 2                                % top down, then left to right
    [~, ord] = sortrows(site(:, [2 1]));
    site = site(ord, :);
    newIndex = zeros(numel(ord), 1);
    newIndex(ord) = 1:numel(ord);
    g = newIndex(g);
end
nSite = size(site, 1);
n = numel(rows);
badRow = bad(rows);
good = accumarray(g(:), double(~badRow), [nSite 1]) > 0;   % a site with a good channel
if nSite < 3 || nnz(good) < 3
    return
end
depth = site(:, end);
gs = site(good, :);
if dim == 2 && (max(gs(:, 2)) - min(gs(:, 2)) <= 0 || max(gs(:, 1)) - min(gs(:, 1)) <= 0)
    return                                 % no extent along one axis
end
A = full(sparse(g, 1:n, double(~badRow), nSite, n));
A(good, :) = A(good, :) ./ sum(A(good, :), 2);
badCh = channel(rows(badRow));
if isempty(badCh); badCh = []; end

col = struct('shank', c.shank, 'x_um', c.x_um, 'dim', dim, 'rows', rows, 'depth_mm', c.depth_mm, ...
    'pos_mm', pos, 'h_mm', c.h_mm, 'uniform', c.uniform, 'site', site, 'A', A, 'good', good, 'bad', badCh, ...
    'step_um', NaN, 'name', columnName(c), 'W', [], 'icsd', [], 'kcsd', []);
yTop = c.y_um(1);
xLeft = min(x);

% the points
if o.Grid == "sites"
    keep = (1:nSite).';
    if o.Method == "standard" && ~o.Vaknin
        keep = (2:nSite - 1).';            % the inner sites only
    end
    col.t = site(keep, :);
    members = arrayfun(@(s) find(g == s), keep, 'UniformOutput', false);
    pts.shank = repmat(c.shank, numel(keep), 1);
    pts.x_um = cellfun(@(m) mean(x(m)), members);
    pts.y_um = cellfun(@(m) mean(y(m)), members);
    pts.depth_mm = site(keep, end);
    pts.channel = cellfun(@(m) channel(rows(m(1))), members);
    col.labels = cellfun(@(m) strjoin(label(rows(m)), "+"), members);
    col.gridSize = [numel(keep) 1];
else
    col.step_um = min(o.StepUm, round(c.h_mm * 1000, 6));   % um (the spacing to 1e-6 um: 25, not 25.000000000000004)
    S = col.step_um / 1000;                                 % mm
    ext = 0;
    if o.Method == "kcsd"; ext = o.KExtMm; end
    zLo = min(depth) - ext;
    zHi = max(depth) + ext;
    if o.Method == "standard" && ~o.Vaknin
        zLo = depth(2); zHi = depth(end - 1);
    end
    tz = stepPoints(zLo, zHi, S);
    if dim == 1
        col.t = tz;
        pts.x_um = repmat(mean(x), numel(tz), 1);
        pts.depth_mm = tz;
        col.gridSize = [numel(tz) 1];
    else
        tx = stepPoints(min(site(:, 1)) - ext, max(site(:, 1)) + ext, S);
        [TX, TZ] = ndgrid(tx, tz);                     % x first, then depth
        col.t = [TX(:) TZ(:)];
        pts.x_um = xLeft + TX(:) * 1000;
        pts.depth_mm = TZ(:);
        col.gridSize = [numel(tx) numel(tz)];
    end
    m = size(col.t, 1);
    pts.shank = repmat(c.shank, m, 1);
    pts.y_um = yTop - pts.depth_mm * 1000;
    pts.channel = NaN(m, 1);
    base = sprintf('sh%s', num(c.shank));
    if dim == 2 || sharedShank
        if dim == 1
            xl = " x" + num(round(mean(x), 1));
        else
            xl = " x" + arrayfun(@(v) num(round(v, 3)), pts.x_um);
        end
    else
        xl = "";
    end
    col.labels = base + xl + " z" + arrayfun(@(v) num(round(v * 1000, 3)), pts.depth_mm);
end
col.labels = string(col.labels(:));
col.pts = pts;
end


function col = icsdColumn(col, o, k)
%icsdColumn  The iCSD estimator of a 1-D column: icsdEstimate on the identity, interpolated to the points.
site = col.site;
anyBad = ~all(col.good);
if any(o.Method == ["delta" "step" "standard"]) && anyBad
    error('csdEstimator:BadChannel', ...
        ['Column %d (%s) has bad channel(s) %s, whose potentials must not enter a CSD, and the %s iCSD cannot ' ...
         'leave a site out. Use Method "spline" or "kcsd": they estimate the bad sites from the good ones.'], ...
        k, col.name, strjoin(string(col.bad(:).'), ", "), o.Method);
end
if any(o.Method == ["delta" "step" "standard"]) && ~col.uniform
    steps = diff(site) * 1000;
    error('csdEstimator:NotUniform', ...
        ['Column %d (%s) is not equally spaced (steps of %.4g to %.4g um), and the %s iCSD needs equal spacing. ' ...
         'Use Method "spline" or "kcsd".'], ...
        k, col.name, min(steps), max(steps), o.Method);
end
a = struct('Method', o.Method, 'Cond', o.Cond, 'CondTop', [], 'Diam', o.DiamMm * 1e-3, ...
    'GaussSigma', o.SmoothMm * 1e-3, 'B0', 0.54, 'B1', 0.23 * o.ThreePoint, 'Vaknin', o.Vaknin, 'Surface', []);
if isfinite(o.CondTop); a.CondTop = o.CondTop; end
surface = median(diff(site));                          % icsdEstimate's default: one spacing (of every site)
if isfinite(o.SurfaceMm); a.Surface = o.SurfaceMm; surface = o.SurfaceMm; end
if anyBad; a.Surface = surface; end                   % the good sites' own spacing could differ
t = col.t;
d = min(1e-3, median(diff(site)) / 20);               % the fine grid's step, mm
site = site(col.good);                                % the estimate's inputs: the good sites
nSite = numel(site);
inside = true(size(t));
switch o.Method
    case "spline"     % linspace(-surface, bottom + mean spacing, NumOut)
        lo = -surface;
        hi = site(end) + mean(diff(site));
        inside = t >= lo - 1e-9 & t <= hi + 1e-9;    % a bad bottom site can lie past the good sites' model
        nMin = ceil((hi - lo) / d) + 1;
        steps = multipleFor((t(inside) - lo) / (hi - lo), nMin - 1, 4 * (nMin - 1));
        if isnan(steps); steps = nMin - 1; end
        a.NumOut = steps + 1;
    case "step"       % each site's interval in m parts, sampled at their centers: site - h/2 + (j - 1/2) h/m
        h = site(2) - site(1);
        mMin = ceil(h / d);
        m = stepParts((t - site(1)) / h + 0.5, mMin, 4 * mMin);
        if isnan(m); m = mMin + 1 - mod(mMin, 2); end  % odd: the sites at least on the grid
        a.ContPoints = nSite * m;
end
args = namedargs2cell(a);
[Wg, z] = icsdEstimate(eye(nSite), site, args{:});     % [nZ x nSite], uA/mm^3 per V
P = sparse(numel(t), numel(z));
P(inside, :) = interpMatrix(z, t(inside));             % outside the model (past a bad end site's good neighbor): 0
col.W = full(P * Wg) * col.A(col.good, :) * 1e-6;      % per V -> per uV; bad channels' columns 0
col.icsd = struct('options', a, 'depth_mm', site, 'z_mm', z);
end


function [col, job] = kcsdJob(col, o, sample)
%kcsdJob  A column's kCSD profile: its positions, the potentials R and lambda are chosen on, and its options.
pos = col.site(col.good, :);                          % the estimate's inputs: the good sites
allPos = col.site;                                     % the grid spans every site, bad ones too
nSite = size(pos, 1);
if o.KSelect == "fixed"
    pots = zeros(nSite, 1);
else
    goodCh = any(col.A(col.good, :) ~= 0, 1);          % the good channels only
    X = double(sample(:, col.rows(goodCh)));
    X = X(all(isfinite(X), 2), :);
    if isempty(X)
        error('csdEstimator:Sample', 'The Sample has no sample without NaN on the good channels of column %s.', col.name);
    end
    if size(X, 1) > o.KSampleN
        X = X(unique(round(linspace(1, size(X, 1), o.KSampleN))), :);
    end
    pots = col.A(col.good, goodCh) * X.' * 1e-6;      % uV -> V, one row per good site
end
per = struct('RInit', [], 'Lambda', [], 'Rs', [], 'Lambdas', [], 'XMin', [], 'XMax', [], 'Gdx', [], ...
    'YMin', [], 'YMax', [], 'Gdy', []);
switch o.KSelect
    case "fixed"
        per.RInit = o.KR;
        per.Lambda = o.KLambda;
    otherwise
        Rs = o.KRs;
        if isempty(Rs); Rs = col.h_mm * [1 2 3 4 6]; end
        per.Rs = Rs;
        per.RInit = Rs(1);
        per.Lambdas = o.KLambdas;
end
ext = 0;
if o.Grid == "step"; ext = o.KExtMm; end
cap = 5000;                                             % grid points at most
if col.dim == 1
    [lo, hi] = deal(min(allPos) - ext, max(allPos) + ext);
    n = multipleFor((col.t - lo) / (hi - lo), 1, cap - 1) + 1;
    if isnan(n); n = min(cap, ceil((hi - lo) / 1e-3) + 1); end
    [per.XMin, per.XMax, per.Gdx] = deal(lo, hi, (hi - lo) / (n - 1));
else
    [xlo, xhi] = deal(min(allPos(:, 1)) - ext, max(allPos(:, 1)) + ext);
    [zlo, zhi] = deal(min(allPos(:, 2)) - ext, max(allPos(:, 2)) + ext);
    nx = multipleFor((unique(col.t(:, 1)) - xlo) / (xhi - xlo), 1, cap - 1) + 1;
    nz = multipleFor((unique(col.t(:, 2)) - zlo) / (zhi - zlo), 1, cap - 1) + 1;
    if isnan(nx) || isnan(nz) || nx * nz > cap         % no small grid holds every point: a fine one
        s = max(1e-3, sqrt((xhi - xlo) * (zhi - zlo) / cap));
        nx = max(2, ceil((xhi - xlo) / s) + 1);
        nz = max(2, ceil((zhi - zlo) / s) + 1);
    end
    [per.XMin, per.XMax, per.Gdx] = deal(xlo, xhi, (xhi - xlo) / (nx - 1));
    [per.YMin, per.YMax, per.Gdy] = deal(zlo, zhi, (zhi - zlo) / (nz - 1));
end
job = struct('k', 0, 'pos', pos, 'pots', pots, 'per', per, 'targets', col.t);
end


function t = stepPoints(lo, hi, S)
%stepPoints  The multiples of S from LO to HI (a point within 1e-6 S of an end counts), as a column.
t = (ceil(lo / S - 1e-6):floor(hi / S + 1e-6)).' * S + 0;   % + 0: no -0
end


function m = multipleFor(r, mMin, mMax)
%multipleFor  The smallest multiple m >= mMin of the denominators of the ratios R (so every m*R is whole); NaN above mMax.
D = 1;
for v = reshape(r, 1, [])
    [~, d] = rat(v, 1e-9);
    D = lcm(D, abs(d));
    if D > mMax
        m = NaN;
        return
    end
end
m = max(1, ceil(mMin / D)) * D;
if m > mMax; m = NaN; end
end


function m = stepParts(r, mMin, mMax)
%stepParts  The fewest parts m (mMin to mMax) that put every ratio R on the step method's grid; NaN when none does.
%   R is a point's distance from the top of the top site's interval, in
%   spacings. The step iCSD samples each interval at the centers of its m
%   parts, (2k - 1) / (2m) spacings from its top: a point is on the grid
%   when 2 m R is an odd whole number. A site (R = i + 1/2) is when m is odd.
r = reshape(r, 1, []);
for m = mMin:mMax
    v = 2 * m * r;
    k = round(v);
    if all(abs(v - k) < 1e-6) && all(mod(k, 2) == 1)
        return
    end
end
m = NaN;
end


function [j, w] = segment(z, t)
%segment  For each T, the grid index J with z(J) <= T, and the weight W of z(J+1) in a linear interpolation.
z = z(:); t = t(:);
nz = numel(z);
if nz == 1
    j = ones(size(t)); w = zeros(size(t));
    return
end
tol = 1e-9 * max(abs(z(end) - z(1)), 1e-3);
j = sum(z.' <= t + tol, 2);
j = min(max(j, 1), nz - 1);
w = (t - z(j)) ./ (z(j + 1) - z(j));
w(abs(w) <= 1e-9) = 0;
w(abs(w - 1) <= 1e-9) = 1;
if any(w < -1e-6 | w > 1 + 1e-6)
    error('csdEstimator:Grid', 'A point lies outside the estimate''s grid (%.6g to %.6g mm).', z(1), z(end));
end
w = min(max(w, 0), 1);
end


function P = interpMatrix(z, t)
%interpMatrix  [numel(T) x numel(Z)] sparse: the linear interpolation from the grid Z to the points T (exact on the grid).
[j, w] = segment(z, t);
nt = numel(t); nz = numel(z);
P = sparse([1:nt, 1:nt].', [j; min(j + 1, nz)], [1 - w; w], nt, nz);
end


function P = interpMatrix2(zx, zy, tx, ty)
%interpMatrix2  Bilinear interpolation from the grid ZX x ZY (x first) to the points (TX, TY).
[jx, wx] = segment(zx, tx);
[jy, wy] = segment(zy, ty);
nx = numel(zx); ny = numel(zy); nt = numel(tx);
kx = min(jx + 1, nx); ky = min(jy + 1, ny);
rows = repmat((1:nt).', 4, 1);
cols = [jx + (jy - 1) * nx; kx + (jy - 1) * nx; jx + (ky - 1) * nx; kx + (ky - 1) * nx];
vals = [(1 - wx) .* (1 - wy); wx .* (1 - wy); (1 - wx) .* wy; wx .* wy];
P = sparse(rows, cols, vals, nt, nx * ny);
end


function s = columnName(c)
%columnName  "shank 1, x 0 um" for messages.
s = sprintf('shank %s, x %s um', num(c.shank), strjoin(arrayfun(@(v) num(v), c.x_um), " and "));
end


function s = num(v)
%num  A number as short text ("25", "12.5", "-20").
s = string(sprintf('%.10g', v + 0));                   % + 0: "0", not "-0"
end


function p = pointsOf(~)
%pointsOf  The points struct with no point.
p = struct('column', zeros(0, 1), 'shank', zeros(0, 1), 'x_um', zeros(0, 1), 'y_um', zeros(0, 1), ...
    'depth_mm', zeros(0, 1), 'channel', zeros(0, 1));
end


function p = appendPoints(p, q)
for f = string(fieldnames(p)).'
    p.(f) = [p.(f); double(q.(f)(:))];
end
end


function C = emptyColumns()
C = struct('shank', {}, 'x_um', {}, 'dim', {}, 'cols', {}, 'channels', {}, 'depth_mm', {}, 'pos_mm', {}, ...
    'h_mm', {}, 'uniform', {}, 'step_um', {}, 'points', {}, 'gridSize', {}, 'W', {}, 'bad', {}, 'icsd', {}, 'kcsd', {});
C = reshape(C, 0, 1);
end
