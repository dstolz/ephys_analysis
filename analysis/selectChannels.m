function [Y, fs, meta] = selectChannels(src, signal, opts)
%selectChannels  One derived signal of a dataset, some or all of its channels.
%   [Y, FS, META] = selectChannels(SRC, SIGNAL, Channels=CH) loads SIGNAL
%   ("LFP" | "MUA" | "SPIKE" | "AUX" | "CSD") of the dataset SRC
%   (loadAnalysisSource) through SRC.outputs -- the extract file holding
%   it, cached when the outputs have CacheData -- and returns
%     Y      [nSamples x nChannels] single, microvolts (AUX: volts; CSD:
%            uA/mm^3, positive = source); row k is at t = (k-1)/FS
%     FS     its rate, Hz
%     META   table, one row per column of Y: label, channel (1-based column
%            of the signal), recordingChannel (the 1-based amplifier
%            channel the column records, recordingChannels; NaN when none),
%            shank, x, y (probe position of that amplifier channel, um; NaN
%            when unknown; AUX has none: shank 0), units ("uV" | "V" |
%            the CSD's "uA/mm^3")
%   CH lists 1-based columns of the signal ([] = all).
%
%   The CSD's columns are the points it was estimated at (the Signals
%   step's CSD, EphysDataset.deriveSignals), not channels. Their META
%   comes from the file's info.CSD: label its labels, shank, x and y the
%   point's own place on the probe (points.shank, x_um, y_um, the probe
%   map's frame) on every grid, units its units, and recordingChannel the
%   recording channel at the point when it was estimated at a site (grid
%   "sites"), NaN for a point between sites (grid "step") and wherever
%   the file does not say (recordingChannels(INFO, N, "CSD")). This is the
%   one rule for the CSD: whatever picks, names, matches, stars or
%   follows a column by its recording channel takes a point at a site as
%   that site's channel, and a point between sites as one without (as an
%   AUX channel); shank picks and probe order (shank, then y) work from
%   the points' own places on every grid.
%   The CSD's META has two more columns: profile, the vertical profile the
%   point lies on (a column of the CSD; within a 2-D column, each x), in
%   the order of the CSD's columns, which probeOrder puts first (every
%   profile one run from the top down, whatever the style); and
%   siteChannels, a cell of each point's recording channels: every channel
%   averaged into its site (its label "A+B"; recordingChannel is the
%   first), none between sites. A pick or a following layer finds a point
%   by any of them (signalColumns, figureLayerItems).
%
%   Rate=R (Hz; [] = the rate on file, the default) brings the columns to
%   the lower rate R first (DatasetOutputs.resampled: resampleSignal's
%   anti-aliasing low-pass, zero phase, so content up to 0.38 x FS passes
%   unchanged and nothing above the new Nyquist folds back into it); FS is
%   then the rate reached and Y a new array of those columns. With the
%   outputs' CacheData each column is resampled once and kept. R at or
%   above the rate on file changes nothing. The figures read their
%   signals so (EphysAnalysisConfig's Source.Downsample).
%
%   Filter=F (a SignalFilter, or a list applied in order; [] = none, the
%   default) filters each column over the whole recording, at the rate
%   read (after Rate), before anything is cut into epochs
%   (DatasetOutputs.prepared: SignalFilter.apply). Y is then a new array
%   of those columns; with the outputs' CacheData each column is filtered
%   once and kept. A filter that cannot run at that rate (a cutoff at or
%   above its Nyquist frequency) raises SignalFilter:Unusable. The
%   figures read their signals so (the config's Source.SignalFilter, then
%   a panel's options.filter).
%
%   The whole signal is read once per dataset (a MUA at 2 kHz x 64 channels
%   x 1 h is ~1.8 GB in single), so load one signal at a time and clear the
%   outputs' cache between datasets (EphysAnalysisRunner does). With every
%   channel in order (CH [] or 1:nChannels) Y is the cached signal itself,
%   not a copy; only a subset or a new order makes one.
%
%   Errors: selectChannels:NoSignal, selectChannels:BadChannels.
%
%   See also loadAnalysisSource, evokedPotential, DatasetOutputs, resampleSignal, SignalFilter.

arguments
    src (1,1) struct
    signal (1,1) string
    opts.Channels (1,:) double = []
    opts.Rate double {mustBeScalarOrEmpty, mustBePositive} = []
    opts.Filter = []
end

signal = upper(signal);
if ~ismember(signal, DatasetOutputs.SignalTypes)
    error('selectChannels:NoSignal', 'Unknown signal "%s" (expected %s).', signal, strjoin(DatasetOutputs.SignalTypes, ", "));
end
if ~src.signals.(signal)
    error('selectChannels:NoSignal', '%s has no %s extract.', src.name, signal);
end
S = src.outputs.load(signal);
Y = S.Y.(signal);
I = S.info.(signal);
fs = double(I.Fs);
nCh = size(Y, 2);
ch = opts.Channels;
if isempty(ch); ch = 1:nCh; end
if any(ch < 1 | ch > nCh | ch ~= round(ch))
    error('selectChannels:BadChannels', '%s %s has %d channel(s); Channels asks for %s.', ...
        src.name, signal, nCh, mat2str(ch));
end
if ~isempty(SignalFilter.chain(opts.Filter))   % filtered (after the rate), a column at a time, kept with CacheData
    [Y, fs] = src.outputs.prepared(signal, ch, Rate=opts.Rate, Filter=opts.Filter);
elseif ~isempty(opts.Rate) && opts.Rate < fs   % anti-aliased, a column at a time, kept with CacheData
    [Y, fs] = src.outputs.resampled(signal, opts.Rate, ch);
elseif ~isequal(ch, 1:nCh)
    Y = Y(:, ch);   % indexing copies: only for a real subset or reorder
end
if signal == "AUX"
    labels = strings(nCh, 1);
    if isfield(I, 'labels'); labels = reshape(string(I.labels), [], 1); end
    units = "V";
    shank = zeros(numel(ch), 1); x = NaN(numel(ch), 1); y = NaN(numel(ch), 1);
    recCh = NaN(numel(ch), 1);
elseif signal == "CSD"   % its points: their labels, unit and places from info.CSD
    [labels, units, rec, shank, x, y, profile, sites] = csdPoints(S.info, nCh);
    recCh = rec(ch);
    shank = shank(ch); x = x(ch); y = y(ch);
else
    labels = src.labels;
    if isfield(S, 'info') && isfield(S.info, 'labels'); labels = reshape(string(S.info.labels), [], 1); end
    units = "uV";
    rec = recordingChannels(S.info, nCh);
    recCh = rec(ch);
    [shank, x, y] = probeSites(src.probe, recCh);
end
if numel(labels) < nCh; labels(end+1:nCh, 1) = "ch" + (numel(labels)+1:nCh).'; end
label = labels(ch);
label(label == "") = "ch" + ch(label == "").';
channel = ch(:);
meta = table(label(:), channel, recCh(:), shank(:), x(:), y(:), repmat(units, numel(ch), 1), ...
    'VariableNames', {'label', 'channel', 'recordingChannel', 'shank', 'x', 'y', 'units'});
if signal == "CSD"   % where each point lies: its profile (the display order: probeOrder) and the channels at its site
    meta.profile = profile(ch);
    meta.siteChannels = reshape(sites(ch), [], 1);
end
end


function [labels, units, rec, shank, x, y, profile, sites] = csdPoints(info, n)
%csdPoints  The N columns of a CSD described from INFO.CSD: labels, unit, recording channel, shank, x and y (um), profile, site channels.
%   The recording channel is the site's for a point estimated at a site
%   (grid "sites"), NaN for one between sites (recordingChannels); shank, x
%   and y are the point's own place (info.CSD.points), NaN where unknown.
%   PROFILE numbers the vertical profiles the points lie on, in the order
%   of the CSD's columns: a 1-D column is one, a 2-D column one per x
%   (ones when the file does not say). SITES (a cell, [nCh x 1]) holds each
%   point's recording channels: every channel averaged into its site (grid
%   "sites"; the first is REC), none between sites.
I = info.CSD;
labels = strings(0, 1);
if isfield(I, 'labels') && numel(I.labels) == n; labels = reshape(string(I.labels), [], 1); end
units = "uA/mm^3";
if isfield(I, 'units') && isscalar(string(I.units)) && strtrim(string(I.units)) ~= ""; units = string(I.units); end
rec = recordingChannels(info, n, "CSD");
P = struct();
if isfield(I, 'points') && isstruct(I.points) && isscalar(I.points); P = I.points; end
shank = pointField(P, 'shank', n);
x = pointField(P, 'x_um', n);
y = pointField(P, 'y_um', n);
col = pointField(P, 'column', n);
C = struct([]);
if isfield(I, 'columns') && isstruct(I.columns); C = I.columns; end
dim = ones(n, 1);
ok = isfinite(col) & col >= 1 & col <= numel(C) & col == round(col);
if isfield(C, 'dim'); dim(ok) = arrayfun(@(c) double(C(c).dim), col(ok)); end
profile = ones(n, 1);
if any(ok)
    key = [col, zeros(n, 1)];
    two = dim == 2;
    key(two, 2) = round(x(two), 3);
    key(~ok, 1) = Inf;
    [~, ~, profile] = unique(key, 'rows');   % sorted: by column, then x
end
sites = num2cell(rec);
sites(~isfinite(rec)) = {zeros(1, 0)};
if any(isfinite(rec)) && isfield(C, 'channels') && isfield(C, 'depth_mm') && isfield(P, 'depth_mm')
    d = pointField(P, 'depth_mm', n);
    for k = reshape(find(isfinite(rec) & ok), 1, [])
        c = C(col(k));
        at = abs(double(c.depth_mm(:)) - d(k)) < 1e-3;   % the column's channels at the point's depth (within 1 um)
        if dim(k) == 2 && isfield(c, 'pos_mm') && size(c.pos_mm, 2) == 2   % and at its x
            xs = double(c.pos_mm(:, 1)) * 1000 + min(double(c.x_um));
            at = at & abs(xs - x(k)) < 1;
        end
        chs = double(c.channels(at));
        chs = reshape(chs(:), 1, []);
        if ~isempty(chs) && ismember(rec(k), chs)
            sites{k} = [rec(k) chs(chs ~= rec(k))];
        end
    end
end
end


function v = pointField(P, name, n)
%pointField  The column NAME of the CSD's points as [N x 1] double; NaN when it is missing or of another length.
v = NaN(n, 1);
if isfield(P, name) && numel(P.(name)) == n; v = double(P.(name)(:)); end
end
