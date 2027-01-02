function [ids, recorded] = vizChannelIds(src)
%vizChannelIds  The channel number of each column of trace source SRC, as the spectrum window names them.
%   The recording channels (RECORDED true); for a source whose columns are
%   not all channels (the AUX inputs, the CSD's points) the columns
%   themselves, 1 to its count (RECORDED false). [] without a source.
%
%   See also spectrumSignals, pickSpectrumChannel.
ids = zeros(1, 0);
recorded = false;
if isempty(src); return; end
ids = reshape(src.RecordingChannels, 1, []);
recorded = ~isempty(ids) && all(isfinite(ids));
if ~recorded; ids = 1:src.NumChannels; end
end
