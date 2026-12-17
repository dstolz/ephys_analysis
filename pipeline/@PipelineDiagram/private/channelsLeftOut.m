function L = channelsLeftOut(cfg, d)
%channelsLeftOut  The channels every step leaves out, for the diagrams.
%   L = channelsLeftOut(CFG, D) mirrors EphysDataset.excludedChannels for
%   the pipeline config CFG and the dataset D (an EphysDataset, or [] for
%   none). The bad channels are always left out, as if not recorded; Find
%   bad channels automatically (Artifacts.ExcludeBadChannels) is read from
%   CFG, as the pipeline will run it, rather than from D's ArtifactConfig,
%   which the pipeline sets from CFG only when it runs.
%     on      Artifacts.ExcludeBadChannels: a run finds the bad channels of
%             a dataset whose list was never set (prepareBadChannels)
%     probe   D's ExcludeChannels (the Probe tab)
%     marked  D's BadChannels
%     bad     the same: the bad channels left out
%     source  D's BadChannelsSource: "suggested", "manual", or "" (never
%             set: with the box ticked the first read works them out)
%     all     probe and bad, sorted
%     text    a short label for the bad channels: "3, 7 (set by hand)",
%             "none (suggested)", "worked out at the first read", "each
%             dataset's own" (no D), or "" when there are none to tell of
%
%   See also EphysDataset.excludedChannels, EphysDataset.prepareBadChannels.

L = struct('on', logical(cfg.Artifacts.ExcludeBadChannels), ...
    'probe', double.empty(1, 0), 'marked', double.empty(1, 0), 'bad', double.empty(1, 0), ...
    'source', "", 'all', double.empty(1, 0), 'text', "");
if ~isempty(d)
    L.probe = unique(d.ExcludeChannels);
    L.marked = unique(d.BadChannels);
    L.source = string(d.BadChannelsSource);
end
if isempty(L.probe); L.probe = double.empty(1, 0); end
if isempty(L.marked); L.marked = double.empty(1, 0); end
L.bad = L.marked;
L.all = unique([L.probe, L.bad]);
if isempty(L.all); L.all = double.empty(1, 0); end

if isempty(d)
    if L.on; L.text = "each dataset's own"; end
elseif L.source == "" && L.on
    L.text = "worked out at the first read";
elseif L.source ~= "" || ~isempty(L.bad)
    list = "none";
    if ~isempty(L.bad); list = EphysDataset.formatChannelList(L.bad); end
    switch L.source
        case "manual", how = "set by hand";
        case "",       how = "set";
        otherwise,     how = L.source;
    end
    L.text = list + " (" + how + ")";
end
end
