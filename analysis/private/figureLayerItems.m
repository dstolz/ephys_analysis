function it = figureLayerItems(L, obs, observe, chanMeta)
%figureLayerItems  What a figure layer reads for one observation: its units or its extract's columns.
%   IT = figureLayerItems(L, OBS, OBSERVE, CHANMETA) resolves the binding of
%   the layer L (a layer of EphysAnalysisConfig.figureFor's spec: L.units a
%   complete UnitSelection) for the observation OBS (a figureObservations
%   row as a struct: kind, unitId, channel, column) of a figure observing
%   OBSERVE (spec.observe). CHANMETA is selectChannels' META of L's extract
%   over every column (selectChannels(src, L.source, Channels=[]), which
%   does not copy the cached signal); it is needed only by a continuous
%   layer that follows the observation ([] otherwise). Pure: no I/O.
%
%   A fixed layer reads what it names: L.units, or L.channels ([] = every
%   column). A layer following the observation reads
%     units / detected, under a unit observation
%       of the observed source (OBSERVE.data): that unit alone (a
%         UnitSelection of its id, every class, no quality or response
%         filter: the observed unit already passed OBSERVE.units; a
%         detected unit joined from several channels, OBSERVE.units.merge,
%         is joined again, so the layer holds every spike of it)
%       of the other spike source: L.units on the observed unit's
%         recording channel (units.channels = OBS.channel, ids = [])
%     units / detected, under a channel observation: L.units on the
%       observed channel's recording channel
%     LFP / MUA / SPIKE, under a unit observation: the column of the
%       extract whose recordingChannel is the unit's channel
%     a signal, under a channel observation: OBS.column when it is the
%       observed signal (OBSERVE.data), else the column of its own extract
%       that records the same channel
%   AUX records no amplifier channel, so an AUX layer can follow only an
%   observed AUX channel; a dataset observation has nothing to follow.
%   The CSD's columns are its points (selectChannels): a point estimated
%   at a site has that site's recording channel (any of the channels
%   averaged into the site: its siteChannels) and is followed, and
%   follows, by it; a point between sites (the CSD's "step" grid) has
%   none, so a CSD layer following anything else is skipped there ("the
%   CSD's points lie between the sites: ..."), as is a layer following
%   such a point.
%
%   IT fields
%     what     "units" | "channels" | "events"
%     units    the UnitSelection to pass to selectUnits / unitSummary
%              (what "units"; source = L.source)
%     columns  the extract's columns to read (what "channels"; [] = all)
%     follows  true when the layer follows the observation
%     skip     "" or why the layer cannot be resolved for OBS
%
%   See also figureObservations, EphysAnalysisRunner.computeFigure, selectUnits,
%   selectChannels.

arguments
    L (1,1) struct
    obs (1,1) struct
    observe (1,1) struct
    chanMeta = []
end

spike = ismember(L.source, EphysAnalysisConfig.SpikeSources);
signal = ismember(L.source, EphysAnalysisConfig.SignalSources);
it = struct('what', "units", 'units', L.units, 'columns', [], 'follows', false, 'skip', "");
if signal
    it.what = "channels";
    it.columns = L.channels;
elseif ~spike
    it.what = L.source;   % "events": always the line it names
    return
end
if L.binding ~= "observation"; return; end
it.follows = true;
it.columns = [];

if obs.kind == "dataset" || ~ismember(obs.kind, ["unit" "channel"])
    it.skip = "no unit or channel observed";
    return
end
auxMsg = "AUX has no recording channel: bind it to fixed channels";
rc = obs.channel;   % the observed recording channel (NaN: none, an AUX channel)

if spike
    u = L.units;
    if obs.kind == "unit" && L.source == observe.data
        u = EphysAnalysisConfig.defaults("UnitSelection");
        u.source = L.source;
        u.classes = string.empty(1, 0);   % the observed unit, whatever its class
        u.ids = obs.unitId;
        if L.source == "detected"; u.merge = observe.units.merge; end   % a joined unit's id is its largest channel's: without this, that channel's spikes alone
    else
        if ~isfinite(rc)
            it.skip = "the observed " + obs.kind + " has no recording channel";
            return
        end
        u.ids = [];
        u.channels = rc;
    end
    it.units = u;
    return
end

% a signal layer following the observation
if obs.kind == "channel" && L.source == observe.data
    it.columns = obs.column;
    return
end
if L.source == "AUX"
    it.skip = auxMsg;
    return
end
if ~isfinite(rc)
    if obs.kind == "channel" && observe.data == "AUX"
        it.skip = "the observed AUX channel has no recording channel for " + L.source + " to follow";
    elseif obs.kind == "channel" && observe.data == "CSD"
        it.skip = "the observed CSD point lies between sites: it has no recording channel for " + L.source + " to follow";
    else
        it.skip = "the observed " + obs.kind + " has no recording channel";
    end
    return
end
if ~istable(chanMeta) || ~ismember("recordingChannel", string(chanMeta.Properties.VariableNames))
    error('figureLayerItems:NoChannels', 'A %s layer following the observation needs its extract''s channel table.', L.source);
end
col = find(chanMeta.recordingChannel == rc, 1);
if isempty(col) && ismember("siteChannels", string(chanMeta.Properties.VariableNames))   % a CSD point averaged from several channels at its site
    col = find(cellfun(@(c) any(c == rc), chanMeta.siteChannels), 1);
end
if isempty(col)
    if L.source == "CSD" && ~any(isfinite(chanMeta.recordingChannel))
        it.skip = "the CSD's points lie between the sites (it was not estimated at them): none is at channel " + rc + ...
            "'s site; bind the layer to fixed points";
    else
        it.skip = sprintf("no %s column records channel %d", L.source, rc);
    end
    return
end
it.columns = double(chanMeta.channel(col));
end
