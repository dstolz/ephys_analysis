function [lists, nTrim, note] = channelsByHardware(d, ch, targets, what)
%channelsByHardware  A channel list of one dataset at the rows of others, matched by hardware channel.
%   LISTS = channelsByHardware(D, CH, TARGETS, WHAT): CH holds channels
%   (1-based rows) of dataset D, and LISTS{k} the rows of TARGETS(k) that
%   recorded the same hardware channels (EphysPipeline.localReferenceKey),
%   ascending, so recordings with different channels disabled at
%   acquisition get the same electrodes. Where a recording's hardware
%   numbers are not known or repeat (an Intan recording from two or more
%   ports: EphysReader.checkChannelNumbers), its rows stand for them, and
%   NOTE does not say so. Channels a target did not record are left out of
%   its list.
%
%   [LISTS, NTRIM, NOTE] also gives how many channels of CH D itself does
%   not have (0 when D is no target), and what to add to the status bar:
%   on how many datasets the rows differ from CH, and which channels which
%   datasets did not record ("" when neither). WHAT is what those channels
%   then are not: "marked", "excluded".
%
%   See also onBadChannelsEdited, onApplyExclude, onAssignProbe.

if isempty(d); d = targets(1); end   % no active dataset
% Each channel of the list as its hardware number; a list past D's channels
% can only be read as rows (their numbers are not known).
src = hardwareNumbers(d, max([0, ch]));
if isequal(src, 0:numel(src) - 1)
    src = 0:max([numel(src), ch]) - 1;
end
known = ch(ch <= numel(src));
lists = cell(1, numel(targets));
nTrim = 0;
nMatched = 0;
missed = strings(1, 0);
for k = 1:numel(targets)
    t = targets(k);
    [rec, row] = ismember(src(known), hardwareNumbers(t, max([0, src(known) + 1])));
    keep = sort(row(rec));
    if t == d
        nTrim = numel(ch) - numel(keep);
    elseif ~all(rec) || numel(known) < numel(ch)
        missed(end + 1) = t.Name + " (ch " + EphysDataset.formatChannelList(setdiff(ch, known(rec))) + ")"; %#ok<AGROW>
    end
    nMatched = nMatched + ~isequal(keep, known(rec));
    lists{k} = reshape(keep, 1, []);
end
note = "";
if nMatched > 0
    note = note + sprintf(" On %d dataset(s) with other channels disabled at acquisition the list was matched by hardware channel.", nMatched);
end
if ~isempty(missed)
    note = note + " Not recorded there, so not " + what + " (channels as numbered in " + d.Name + "): " + strjoin(missed, ", ") + ".";
end
end


function hw = hardwareNumbers(d, top)
% The 0-based hardware number of each channel of D: its ChannelNumbers when
% there is one per channel, else its rows (0..TOP-1 without a channel count).
% No probe is asked: a list is matched to a probe of exactly these numbers.
hw = EphysPipeline.localReferenceKey(d, struct('chanMap', d.ChannelNumbers), top);
end
