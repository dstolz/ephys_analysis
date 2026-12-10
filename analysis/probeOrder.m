function order = probeOrder(meta, n, style)
%probeOrder  Row order of N units or channels from the probe: shank, then depth.
%   ORDER = probeOrder(META, N, STYLE) sorts by shank (ascending) when
%   STYLE.SortShank, then, within a shank, top of the probe first (y
%   descending) when STYLE.SortDepth, then by channel. With neither, or
%   without the column a key needs (shank, y), ORDER is 1..N as listed; so it
%   is when META is no table of N rows.
%
%   The CSD's points (selectChannels' META of the CSD: its profile column)
%   are always in its display order, whatever STYLE says: profile by
%   profile (a column of the CSD, and within a 2-D column each x: in the
%   order of the file's columns, shank first), each from the top of the
%   probe down (y descending), then by column of the CSD. So a heat map,
%   a stack or a list of the CSD's points shows each profile as one
%   contiguous run from the top down, the profiles never interleaved.
order = (1:n).';
if ~istable(meta) || height(meta) ~= n; return; end
vars = string(meta.Properties.VariableNames);
ch = (1:n).';
if ismember("channel", vars); ch = double(meta.channel); end
if ismember("profile", vars)   % the CSD's points: profile by profile, each from the top down
    y = -Inf(n, 1);
    if ismember("y", vars); y = double(meta.y(:)); y(~isfinite(y)) = -Inf; end
    p = double(meta.profile(:));
    p(~isfinite(p)) = Inf;
    [~, order] = sortrows([p -y ch (1:n).']);
    return
end
keys = zeros(n, 0);
if style.SortShank && ismember("shank", vars)
    keys = [keys double(meta.shank(:))];
end
if style.SortDepth && ismember("y", vars) && any(isfinite(meta.y))
    y = double(meta.y(:));
    y(~isfinite(y)) = -Inf;
    keys = [keys -y];
end
if isempty(keys); return; end
[~, order] = sortrows([keys ch (1:n).']);
end
