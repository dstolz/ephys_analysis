function cols = signalColumns(meta, sig, data, name)
%signalColumns  The columns of a signal that the settings' signal.channels and signal.shanks keep (epochMatrix, sessionData).
%   COLS = signalColumns(META, SIG, DATA, NAME) for selectChannels' META of
%   the signal DATA ("LFP", "MUA", "SPIKE" or "CSD") of the dataset NAME
%   and epochMatrixSettings' SIG: the columns whose recordingChannel is in
%   SIG.channels and whose shank is in SIG.shanks ([] = any), a row in
%   order. The CSD's points follow selectChannels' rule: a point estimated
%   at a site is picked by that site's recording channel, and every point
%   by its shank (a point averaged from several channels at one site by
%   any of them: META.siteChannels); a point between sites (the CSD's
%   "step" grid) has no recording channel, so SIG.channels picks none of
%   those (pick them by shank alone). The CSD's columns come in its display
%   order (probeOrder: profile by profile, each from the top down; a 2-D
%   grid's points are filed x first); any other signal's as listed. AUX is not picked here: SIG.channels are its columns
%   (selectChannels' Channels), and it has no shank.
%
%   Error: epochMatrix:NoChannels when none is kept, saying why.
%
%   See also epochMatrix, sessionData, selectChannels, recordingChannels.
keep = true(height(meta), 1);
if ~isempty(sig.channels)
    if ismember("siteChannels", string(meta.Properties.VariableNames))   % the CSD: any channel averaged into the point's site
        keep = keep & cellfun(@(c) any(ismember(c, sig.channels)), meta.siteChannels);
    else
        keep = keep & ismember(meta.recordingChannel, sig.channels);
    end
end
if ~isempty(sig.shanks); keep = keep & ismember(meta.shank, sig.shanks); end
cols = reshape(find(keep), 1, []);
if ~isempty(cols)   % in display order: the CSD's profiles one after another, each from the top down (probeOrder); others as listed
    cols = cols(probeOrder(meta(cols, :), numel(cols), struct('SortShank', false, 'SortDepth', false)));
    return
end
if data == "CSD" && ~isempty(sig.channels) && height(meta) > 0 && ~any(isfinite(meta.recordingChannel))
    error('epochMatrix:NoChannels', ['%s: the CSD''s points lie between the sites (it was not estimated at the sites), ' ...
        'so none has a recording channel for signal.channels %s to pick: pick its points by shank alone ' ...
        '(signal.channels blank).'], name, listText(sig.channels));
end
error('epochMatrix:NoChannels', '%s: no %s channel is among recording channel(s) %s on shank(s) %s.', ...
    name, data, listText(sig.channels), listText(sig.shanks));
end


function s = listText(v)
%listText  A channel or shank list for a message: "(all)" when blank.
s = "(all)";
if ~isempty(v); s = mat2str(v); end
end
