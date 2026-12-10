function rec = recordingChannels(info, nCol, signal)
%recordingChannels  1-based amplifier channel of each extract column.
%   REC = recordingChannels(INFO, NCOL) with INFO the extract's info (toMat)
%   and NCOL its signal's column count: column c is
%   keepAmpChannels(channelRemap(c)), deriveSignals' order of operations;
%   without either option (or when they do not fit NCOL) it is channel c.
%   REC is [NCOL x 1].
%
%   REC = recordingChannels(INFO, NCOL, "CSD") is that of the CSD's columns,
%   its points, which are no amplifier columns: the recording channel at
%   each point estimated at a site (INFO.CSD.points.channel, grid "sites"),
%   NaN for a point between sites (grid "step") and for every column when
%   INFO holds no CSD that fits NCOL. Any other SIGNAL ("" by default, "LFP",
%   "MUA", "SPIKE") is the amplifier columns' rule above.
%
%   See also EphysDataset.deriveSignals, selectChannels.
if nargin > 2 && upper(string(signal)) == "CSD"
    rec = NaN(nCol, 1);
    if isfield(info, 'CSD') && isstruct(info.CSD) && isfield(info.CSD, 'points') ...
            && isstruct(info.CSD.points) && isfield(info.CSD.points, 'channel') ...
            && numel(info.CSD.points.channel) == nCol
        rec = double(info.CSD.points.channel(:));
    end
    return
end
rec = (1:nCol).';
if ~isfield(info, 'importOptions') || ~isstruct(info.importOptions); return; end
o = info.importOptions;
k = []; r = [];
if isfield(o, 'keepAmpChannels'); k = double(o.keepAmpChannels(:)); end
if isfield(o, 'channelRemap');    r = double(o.channelRemap(:)); end
if isempty(k); k = (1:max([nCol; r])).'; end
if isempty(r); r = (1:numel(k)).'; end
if numel(r) == nCol && all(r >= 1 & r <= numel(k))
    rec = k(r);
end
end
