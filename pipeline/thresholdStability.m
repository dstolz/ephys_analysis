function [T, meta] = thresholdStability(source, opts)
%thresholdStability  How steady each channel's detection threshold, noise and event rate were over a recording.
%   T = thresholdStability(SOURCE) summarizes, one row per channel, what
%   EphysDataset.detectSpikes measured in each chunk of a recording
%   (info.chunkThreshold). A threshold or noise level that drifts or steps,
%   or a rate that collapses in some chunks, means that the detected spikes
%   are not comparable over time. SOURCE is
%     - the path of a <Name>_spikes.mat (EphysDataset.spikesToMat), or
%     - the INFO struct of a whole-recording detectSpikes, or
%     - its chunkThreshold struct
%   Nothing is written and nothing is drawn; plotThresholdStability draws it.
%
%   Every statistic is over chunks, each chunk counted once whatever its
%   length. The chunks where a channel was degenerate (no usable threshold:
%   a flat or empty signal, or one erased whole as an artifact) are left out
%   of all of that channel's statistics, its rates included, and counted.
%
%   Columns of T
%     Channel            1-based recording channel (1, 2, ... for a bare
%                        chunkThreshold struct)
%     Name               channel name ("ch<Channel>" when not known)
%     ThresholdMedian, ThresholdMin, ThresholdMax
%                        the threshold applied, uV (a magnitude)
%     ThresholdRelRange  (ThresholdMax - ThresholdMin) / ThresholdMedian
%     NoiseMedian, NoiseMin, NoiseMax, NoiseRelRange
%                        the same of the noise estimate, uV (NaN for the
%                        methods that measure none: "percentile", "absolute")
%     RateMedian, RateMin, RateMax
%                        events kept per second of a chunk, Hz. The seconds
%                        are the chunk's whole duration, erased artifact
%                        periods included, so a chunk with much of it erased
%                        reads low.
%     NumChunks          chunks in the recording
%     NumDegenerate      of them, those where the channel was degenerate; a
%                        channel with all of them has NaN statistics
%     Flagged            ThresholdRelRange is above MaxRelativeRange
%
%   With ThresholdScope "recording", and with the method "absolute", a
%   channel has one threshold for the whole recording, so ThresholdRelRange
%   is 0 by construction and nothing is flagged: that says nothing about how
%   steady the recording was. The rate columns still do.
%
%   Options
%     MaxRelativeRange  flag a channel above this ThresholdRelRange (default
%                       0.5: its largest and smallest thresholds differ by
%                       more than half the median one). A screening aid to
%                       find the channels to look at, not a criterion from
%                       the literature; the range also grows with the number
%                       of chunks and as they get shorter.
%     Channels          channel numbers to use instead of SOURCE's
%     ChannelNames      channel names to use instead of SOURCE's
%
%   [T, META] = ... also returns what plotThresholdStability needs: chunks
%   (the chunkThreshold struct), scope ("chunk", "recording" or "" when not
%   known), method (the threshold method, "" when not known),
%   maxRelativeRange and summary (string lines that say what T shows).
%
%   Examples
%     T = thresholdStability("D:\out\subj1_day1\subj1_day1_spikes.mat");
%     T(T.Flagged, :)
%     [~, ~, info] = ds.detectSpikes();
%     T = thresholdStability(info, MaxRelativeRange=0.3);
%
%   See also plotThresholdStability, EphysDataset.detectSpikes,
%   EphysDataset.spikesToMat.

arguments
    source
    opts.MaxRelativeRange (1,1) double {mustBeNonnegative} = 0.5
    opts.Channels (1,:) double {mustBeInteger, mustBePositive} = []
    opts.ChannelNames (1,:) string = string.empty(1, 0)
end

S = readSource(source);
c = S.chunks;
[nChunks, nChan] = size(c.threshold);
if nChunks == 0
    error('thresholdStability:NoChunks', 'chunkThreshold holds no chunk.');
end
if ~isequal(size(c.noise), [nChunks nChan]) || ~isequal(size(c.rate), [nChunks nChan]) ...
        || ~isequal(size(c.degenerate), [nChunks nChan]) ...
        || numel(c.startSec) ~= nChunks || numel(c.durationSec) ~= nChunks
    error('thresholdStability:Size', ...
        'chunkThreshold''s fields do not have one row per chunk and one column per channel.');
end

channels = S.channels;
if ~isempty(opts.Channels); channels = opts.Channels; end
if isempty(channels); channels = 1:nChan; end
names = S.names;
if ~isempty(opts.ChannelNames); names = opts.ChannelNames; end
if isempty(names); names = strings(1, nChan); end
if numel(channels) ~= nChan || numel(names) ~= nChan
    error('thresholdStability:Channels', ...
        'There are %d channels, but %d channel numbers and %d names.', nChan, numel(channels), numel(names));
end
unnamed = ismissing(names) | names == "";
names(unnamed) = "ch" + string(channels(unnamed));

bad = logical(c.degenerate) | ~isfinite(c.threshold);
[tMed, tMin, tMax, tRel] = overChunks(c.threshold, bad);
[nMed, nMin, nMax, nRel] = overChunks(c.noise, bad);
[rMed, rMin, rMax] = overChunks(c.rate, bad);

T = table(channels(:), names(:), tMed, tMin, tMax, tRel, nMed, nMin, nMax, nRel, rMed, rMin, rMax, ...
    repmat(nChunks, nChan, 1), sum(bad, 1).', tRel > opts.MaxRelativeRange, ...
    'VariableNames', {'Channel', 'Name', 'ThresholdMedian', 'ThresholdMin', 'ThresholdMax', 'ThresholdRelRange', ...
    'NoiseMedian', 'NoiseMin', 'NoiseMax', 'NoiseRelRange', 'RateMedian', 'RateMin', 'RateMax', ...
    'NumChunks', 'NumDegenerate', 'Flagged'});
T.Properties.VariableUnits = {'', '', 'uV', 'uV', 'uV', '', 'uV', 'uV', 'uV', '', 'Hz', 'Hz', 'Hz', '', '', ''};

meta = struct();
meta.chunks           = c;
meta.scope            = S.scope;
meta.method           = S.method;
meta.maxRelativeRange = opts.MaxRelativeRange;
meta.summary          = summaryLines(T, c, S, opts.MaxRelativeRange);
T.Properties.Description = char(strjoin(meta.summary, " "));
end


function [med, lo, hi, rel] = overChunks(X, bad)
%overChunks  Each column's median, smallest, largest and relative range over the rows not BAD, as columns.
%   NaN where no row is left (or, for the relative range, the median is 0).
X = double(X);
X(bad) = NaN;
med = median(X, 1, 'omitnan').';
lo  = min(X, [], 1).';
hi  = max(X, [], 1).';
rel = (hi - lo) ./ med;
rel(med == 0) = NaN;
end


function S = readSource(source)
%readSource  The chunkThreshold struct of SOURCE and what is known of its channels.
S = struct('chunks', [], 'channels', zeros(1, 0), 'names', string.empty(1, 0), 'scope', "", 'method', "");
fields = ["startSec" "durationSec" "threshold" "noise" "degenerate" "count" "rate"];
where = "The struct";
if ischar(source) || (isstring(source) && isscalar(source))
    file = string(source);
    if ~isfile(file)
        error('thresholdStability:NoFile', 'There is no file %s.', file);
    end
    where = file;
    D = struct();
    if ismember('detected', who('-file', file))
        L = load(file, 'detected');
        D = L.detected;
    end
    if ~isstruct(D) || ~isfield(D, 'info')
        error('thresholdStability:NotSpikes', ...
            '%s is not a spikes file (it holds no detected.info; see EphysDataset.spikesToMat).', file);
    end
    info = D.info;
    if isfield(D, 'channels'); S.channels = reshape(double(D.channels), 1, []); end
    if isfield(D, 'channelNames'); S.names = reshape(string(D.channelNames), 1, []); end
elseif isstruct(source) && isscalar(source)
    if all(isfield(source, fields))
        S.chunks = source;
        return
    end
    info = source;
else
    error('thresholdStability:Source', ...
        'Give a spikes file, the info struct of detectSpikes, or its chunkThreshold struct.');
end
if ~isfield(info, 'chunkThreshold') || ~all(isfield(info.chunkThreshold, fields))
    error('thresholdStability:NoChunkThreshold', ...
        ['%s holds no thresholds per chunk (info.chunkThreshold): it was detected on one block of data, or ' ...
         'by a version that did not keep them. Detect on the whole recording again (the Spikes step).'], where);
end
S.chunks = info.chunkThreshold;
nChan = size(S.chunks.threshold, 2);
if isempty(S.channels) && isfield(info, 'options') && isfield(info.options, 'ChannelOrder') ...
        && numel(info.options.ChannelOrder) == nChan
    S.channels = reshape(double(info.options.ChannelOrder), 1, []);
end
if isempty(S.names) && isfield(info, 'channelNames') && numel(info.channelNames) == nChan
    S.names = reshape(string(info.channelNames), 1, []);
end
if isfield(info, 'thresholdScope');  S.scope  = string(info.thresholdScope); end
if isfield(info, 'thresholdMethod'); S.method = string(info.thresholdMethod); end
end


function L = summaryLines(T, c, S, limit)
%summaryLines  What T shows, in plain words: what was read, the verdict, the degenerate chunks.
nChan = height(T);
nChunks = numel(c.startSec);
d = sprintf("%.4g", min(c.durationSec));
if max(c.durationSec) > min(c.durationSec); d = d + sprintf(" to %.4g", max(c.durationSec)); end
L = counted(nChan, "channel") + ", " + counted(nChunks, "chunk") + " of " + d + " s.";

pct = sprintf("%g%%", 100 * limit);
nFlag = nnz(T.Flagged);
if ~any(T.NumDegenerate < nChunks)
    L(end+1, 1) = "No channel had a usable threshold.";
elseif nChunks == 1
    L(end+1, 1) = "The recording is one chunk, so there is nothing to compare over time.";
elseif S.method == "absolute"
    L(end+1, 1) = "The threshold is a fixed value (absolute), so its range is 0 by construction; look at the event rate.";
elseif S.scope == "recording"
    L(end+1, 1) = "Each channel has one threshold for the whole recording, so its range is 0 by construction; look at the event rate.";
elseif nFlag > 0
    L(end+1, 1) = sprintf("%d of %d channels flagged: the threshold's range (max - min) is above %s of its median.", ...
        nFlag, nChan, pct);
else
    L(end+1, 1) = "No channel flagged: no threshold's range (max - min) is above " + pct + " of its median.";
end
nAll = nnz(T.NumDegenerate == nChunks);
nSome = nnz(T.NumDegenerate > 0) - nAll;
if nAll + nSome > 0
    L(end+1, 1) = sprintf("No usable threshold (flat, empty or erased signal): %s in every chunk, %s in some; those chunks are left out.", ...
        counted(nAll, "channel"), counted(nSome, "channel"));
end
end


function t = counted(n, noun)
t = sprintf("%d %s", n, noun);
if n ~= 1; t = t + "s"; end
end
