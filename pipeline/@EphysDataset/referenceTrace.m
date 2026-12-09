function r = referenceTrace(obj, X, opts)
%referenceTrace  The common reference of [nSamples x nChan] data, per sample.
%   R = ds.referenceTrace(X) returns the [nSamples x 1] reference that
%   applyReference subtracts from every channel of X (all of the recording's
%   amplifier channels, in recording order, microvolts), in X's class, as
%   ArtifactConfig.Reference says: the mean ("car") or median ("cmr") across
%   referenceChannels(). It is [] for "none" and for an empty X.
%   deriveSignals computes it once and subtracts it from the signals that
%   take it (referenceSignals) only.
%
%   R = ds.referenceTrace(X, Exclude=CH) also leaves the recording channels
%   CH out of the reference (referenceChannels(Exclude=CH)): deriveSignals
%   leaves out the channels it replaces by interpolation.
%
%   A reference channel beyond the columns of X is an error
%   (EphysDataset:applyReference:BadChannels): X must hold all of the
%   recording's amplifier channels, in recording order, as the channels
%   would otherwise be dropped from the reference without a word.
%
%   See also EphysDataset.applyReference, EphysDataset.referenceChannels.

arguments
    obj (1,1) EphysDataset
    X
    opts.Exclude (1,:) double = double.empty(1, 0)
end

r = [];
mode = obj.referenceMode();
if mode == "none" || isempty(X)
    return
end

ch = obj.referenceChannels(Exclude=opts.Exclude);
if any(ch > size(X, 2))
    error('EphysDataset:applyReference:BadChannels', ...
        ['The common reference of %s is taken over channel(s) %s, but the data has %d column(s); ' ...
         'it must hold all %d of the recording''s amplifier channels, in recording order.'], ...
        obj.Name, mat2str(ch(ch > size(X, 2))), size(X, 2), obj.NumChannels);
end
if isempty(ch)
    error('EphysDataset:applyReference:NoChannels', ...
        'Every channel of %s is left out of the common reference; include at least one.', obj.Name);
elseif isscalar(ch)
    error('EphysDataset:applyReference:TooFewChannels', ...
        ['The common reference of %s is taken over channel %d alone, which would subtract that ' ...
         'channel from itself (zeros) and mirror it onto the others; include at least two.'], obj.Name, ch);
end

switch mode
    case "car"
        r = mean(X(:, ch), 2);
    case "cmr"
        r = median(X(:, ch), 2);
    otherwise
        badReferenceMode(obj, mode);
end
end
